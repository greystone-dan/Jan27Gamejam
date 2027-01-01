'use strict';
// Instruments, effects, the mixer graph, playback and rendering to audio.
const Instruments = {
  buffers: new Map(),
  list() {
    const out = [];
    const S = window.SAMPLE_INDEX;
    for (const [id, i] of Object.entries(S.melodic)) out.push({ id: 'sample:' + id, name: i.name, family: i.family });
    for (const [id, k] of Object.entries(S.kits)) out.push({ id: 'kit:' + id, name: k.name, family: 'Drums (recorded)' });
    for (const [id, n] of Object.entries(SYNTH_KITS)) out.push({ id: 'drum:' + id, name: n, family: 'Drums (machines)' });
    for (const [id, [fam, n]] of Object.entries(SYNTHS)) out.push({ id: 'synth:' + id, name: n, family: 'Synth ' + fam.toLowerCase() });
    return out;
  },
  label(inst) { return this.list().find(i => i.id === inst)?.name || inst; },
  isDrum: inst => inst.startsWith('kit:') || inst.startsWith('drum:'),
  pads(inst) {
    const [type, id] = inst.split(':');
    if (type === 'drum') return Object.fromEntries(Object.entries(DRUM_PADS));
    if (type === 'kit') return Object.fromEntries(Object.entries(SAMPLE_INDEX.kits[id]?.pads || {}).map(([p, v]) => [p, v[0]]));
    return null;
  },
  range(inst) {
    const [type, id] = inst.split(':');
    const m = type === 'sample' && SAMPLE_INDEX.melodic[id];
    return m ? [m.lo, m.hi] : [0, 127];
  },
  urls(inst) {
    const [type, id] = inst.split(':');
    if (type === 'sample') return (SAMPLE_INDEX.melodic[id]?.zones || []).map(z => z[1]);
    if (type === 'kit') return Object.values(SAMPLE_INDEX.kits[id]?.pads || {}).map(p => p[1]).filter(p => !p.startsWith('synth:'));
    return [];
  },
  packs: new Map(),
  // each instrument's recordings come in one file
  pack(group) {
    let p = this.packs.get(group);
    if (!p) {
      p = fetch('samples/' + group + '.mp3').then(r => { if (!r.ok) throw new Error(r.status); return r.arrayBuffer(); });
      p.catch(() => this.packs.delete(group));
      this.packs.set(group, p);
    }
    return p;
  },
  load(inst) {
    return Promise.all(this.urls(inst).map(u => {
      let b = this.buffers.get(u);
      if (!b) {
        b = { buf: null };
        const [group] = u.split('/'), [off, len] = SAMPLE_INDEX.files[u];
        b.promise = this.pack(group).then(all => Engine.decoder().decodeAudioData(all.slice(off, off + len))).then(x => b.buf = x)
          .catch(e => { this.buffers.delete(u); toast('Could not load a sound: ' + u); console.warn(u, e); });
        this.buffers.set(u, b);
      }
      return b.promise;
    }));
  },
  // Starts one note on ctx; returns {stop(time), end}.
  play(ctx, out, ch, pitch, vel, t, dur) {
    const [type, id] = ch.inst.split(':');
    if (type === 'synth') return synthNote(ctx, out, { ...SYNTH_DEFAULT, ...(SYNTHS[id] || SYNTHS.saw_lead)[2], ...ch.synth }, pitch, vel, t, dur);
    let buf, rate = 1, loop = null, oneShot = false;
    const v = Math.pow(vel / 127, 1.5);
    if (type === 'drum') { const n = DRUM_PADS[pitch]; if (!n) return null; buf = makeDrum(id, n); oneShot = true; }
    else if (type === 'kit') {
      const pad = SAMPLE_INDEX.kits[id]?.pads[pitch]; if (!pad) return null;
      if (pad[1].startsWith('synth:')) buf = makeDrum('909', { 'synth:chat': 'Closed hat', 'synth:phat': 'Pedal hat', 'synth:ohat': 'Open hat' }[pad[1]]);
      else buf = this.buffers.get(pad[1])?.buf;
      oneShot = true;
    } else {
      const zones = SAMPLE_INDEX.melodic[id]?.zones; if (!zones) return null;
      let z = zones[0]; for (const c of zones) if (Math.abs(c[0] - pitch) < Math.abs(z[0] - pitch)) z = c;
      buf = this.buffers.get(z[1])?.buf; rate = Math.pow(2, (pitch - z[0]) / 12);
      if (z.length > 3) loop = [z[2], z[3]];
    }
    if (!buf) return null;
    const src = ctx.createBufferSource(), g = ctx.createGain();
    src.buffer = buf; src.playbackRate.value = rate;
    if (loop) { src.loop = true; src.loopStart = loop[0]; src.loopEnd = loop[1]; }
    const p = ch.synth || {};
    const a = p.a ?? (loop ? 0.02 : 0.002), r = p.r ?? (loop ? 0.25 : /piano|harp|glock|marimba|xylo|timpani|pizz/.test(id) ? 0.4 : 0.12);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + Math.min(a, Math.max(dur, 0.01)));
    let end;
    if (oneShot) { g.gain.setValueAtTime(v, t); end = t + buf.duration / rate; }
    else { const off = t + Math.max(dur, 0.03); g.gain.setTargetAtTime(0, off, r / 3); end = off + r * 2; if (!loop) end = Math.min(end, t + buf.duration / rate); }
    src.connect(g); g.connect(out); src.start(t); src.stop(end + 0.01);
    src.onended = () => g.disconnect();
    return { end, stop(at) { g.gain.cancelScheduledValues(at); g.gain.setTargetAtTime(0, at, 0.015); try { src.stop(at + 0.1); } catch {} } };
  },
};

// ---- effects ----
// Each entry: label, parameters [key, label, min, max, default], and a builder returning {in, out}.
const FX = {
  eq: { label: 'Equaliser', params: [['low', 'Low dB', -18, 18, 0], ['mid', 'Mid dB', -18, 18, 0], ['freq', 'Mid Hz', 200, 6000, 1000], ['high', 'High dB', -18, 18, 0]],
    make(c, p) { const a = c.createBiquadFilter(), b = c.createBiquadFilter(), d = c.createBiquadFilter();
      a.type = 'lowshelf'; a.frequency.value = 200; a.gain.value = p.low; b.type = 'peaking'; b.frequency.value = p.freq; b.Q.value = 0.8; b.gain.value = p.mid;
      d.type = 'highshelf'; d.frequency.value = 5000; d.gain.value = p.high; a.connect(b); b.connect(d); return { in: a, out: d }; } },
  filter: { label: 'Filter', params: [['type', 'Type (0 low, 1 high, 2 band)', 0, 2, 0], ['freq', 'Cutoff Hz', 40, 16000, 2000], ['res', 'Resonance', 0.1, 20, 1]],
    make(c, p) { const f = c.createBiquadFilter(); f.type = ['lowpass', 'highpass', 'bandpass'][Math.round(p.type)]; f.frequency.value = p.freq; f.Q.value = p.res; return { in: f, out: f }; } },
  comp: { label: 'Compressor', params: [['thresh', 'Threshold dB', -60, 0, -20], ['ratio', 'Ratio', 1, 20, 4], ['attack', 'Attack s', 0, 0.2, 0.01], ['release', 'Release s', 0.02, 1, 0.2], ['makeup', 'Makeup dB', 0, 24, 3]],
    make(c, p) { const k = c.createDynamicsCompressor(), g = c.createGain(); k.threshold.value = p.thresh; k.ratio.value = p.ratio; k.attack.value = p.attack; k.release.value = p.release;
      g.gain.value = Math.pow(10, p.makeup / 20); k.connect(g); return { in: k, out: g }; } },
  dist: { label: 'Distortion', params: [['drive', 'Drive', 0, 1, 0.4], ['tone', 'Tone Hz', 500, 16000, 6000], ['mix', 'Mix', 0, 1, 1]],
    make(c, p) { const s = c.createWaveShaper(), f = c.createBiquadFilter(); s.curve = driveCurve(p.drive); s.oversample = '2x'; f.frequency.value = p.tone; s.connect(f);
      return wetDry(c, s, f, p.mix); } },
  crush: { label: 'Bit crusher', params: [['bits', 'Bits', 2, 12, 5], ['mix', 'Mix', 0, 1, 1]],
    make(c, p) { const s = c.createWaveShaper(), n = 4096, curve = new Float32Array(n), steps = Math.pow(2, Math.round(p.bits) - 1);
      for (let i = 0; i < n; i++) curve[i] = Math.round((i / (n - 1) * 2 - 1) * steps) / steps; s.curve = curve; return wetDry(c, s, s, p.mix); } },
  chorus: { label: 'Chorus', params: [['rate', 'Rate Hz', 0.05, 6, 0.8], ['depth', 'Depth ms', 0.5, 12, 4], ['mix', 'Mix', 0, 1, 0.5]],
    make(c, p) { const d = c.createDelay(0.1), l = c.createOscillator(), g = c.createGain(); d.delayTime.value = 0.022; l.frequency.value = p.rate; g.gain.value = p.depth / 1000;
      l.connect(g); g.connect(d.delayTime); l.start(); return wetDry(c, d, d, p.mix, [l]); } },
  phaser: { label: 'Phaser', params: [['rate', 'Rate Hz', 0.05, 5, 0.4], ['depth', 'Depth Hz', 100, 2000, 900], ['mix', 'Mix', 0, 1, 0.5]],
    make(c, p) { const l = c.createOscillator(), g = c.createGain(); l.frequency.value = p.rate; g.gain.value = p.depth; l.connect(g); l.start();
      const f = [0, 1, 2, 3].map(i => { const a = c.createBiquadFilter(); a.type = 'allpass'; a.frequency.value = 400 + p.depth + i * 300; g.connect(a.frequency); return a; });
      f.reduce((a, b) => (a.connect(b), b)); return wetDry(c, f[0], f[3], p.mix, [l]); } },
  trem: { label: 'Tremolo', params: [['rate', 'Rate Hz', 0.5, 20, 6], ['depth', 'Depth', 0, 1, 0.6]],
    make(c, p) { const v = c.createGain(), l = c.createOscillator(), g = c.createGain(); v.gain.value = 1 - p.depth / 2; g.gain.value = p.depth / 2; l.frequency.value = p.rate;
      l.connect(g); g.connect(v.gain); l.start(); return { in: v, out: v, osc: [l] }; } },
  delay: { label: 'Echo', params: [['beats', 'Time (beats)', 0.125, 2, 0.75], ['fb', 'Feedback', 0, 0.9, 0.35], ['mix', 'Mix', 0, 1, 0.3]],
    make(c, p, bpm) { const d = c.createDelay(8), fb = c.createGain(); d.delayTime.value = p.beats * 60 / bpm; fb.gain.value = p.fb; d.connect(fb); fb.connect(d);
      return wetDry(c, d, d, p.mix); } },
  reverb: { label: 'Reverb', params: [['size', 'Size s', 0.2, 8, 2], ['mix', 'Mix', 0, 1, 0.35]],
    make(c, p) { const v = c.createConvolver(); v.buffer = impulse(c, p.size); return wetDry(c, v, v, p.mix); } },
  gain: { label: 'Gain', params: [['db', 'Gain dB', -24, 24, 0]], make(c, p) { const g = c.createGain(); g.gain.value = Math.pow(10, p.db / 20); return { in: g, out: g }; } },
};
const fxParams = f => Object.fromEntries((FX[f.type]?.params || []).map(([k, , , , d]) => [k, f.p?.[k] ?? d]));
function wetDry(c, wetIn, wetOut, mix, osc) {
  const i = c.createGain(), o = c.createGain(), w = c.createGain(), d = c.createGain();
  w.gain.value = mix; d.gain.value = 1 - mix * 0.7; i.connect(d); d.connect(o); i.connect(wetIn); wetOut.connect(w); w.connect(o);
  return { in: i, out: o, osc };
}
const irCache = new Map();
function impulse(c, secs) {
  const key = c.sampleRate + ':' + secs.toFixed(2);
  if (irCache.has(key)) return irCache.get(key);
  const b = c.createBuffer(2, Math.ceil(c.sampleRate * secs), c.sampleRate);
  for (let ch = 0; ch < 2; ch++) {
    const d = b.getChannelData(ch); let x = 1000 + ch * 77, y = 0;
    for (let i = 0; i < d.length; i++) {
      x = (x * 16807) % 2147483647; const t = i / d.length;
      y += ((x / 1073741823.5 - 1) - y) * (0.8 - 0.65 * t);       // tail gets darker
      d[i] = y * Math.pow(1 - t, 3.2);
    }
  }
  irCache.set(key, b); return b;
}

const audible = (s, c) => !c.mute && (c.solo || !s.channels.some(x => x.solo));

// Builds master bus, shared reverb and echo, and one strip per channel.
function buildGraph(ctx, song) {
  const g = { ctx, ch: {}, osc: [] };
  const chain = (from, list, to) => {
    let at = from;
    for (const f of list) {
      if (f.on === false || !FX[f.type]) continue;
      const n = FX[f.type].make(ctx, fxParams(f), song.bpm); at.connect(n.in); at = n.out; if (n.osc) g.osc.push(...n.osc);
    }
    at.connect(to);
  };
  g.master = ctx.createGain(); g.masterVol = ctx.createGain(); g.masterVol.gain.value = song.master.vol;
  const lim = ctx.createDynamicsCompressor();
  lim.threshold.value = -4; lim.knee.value = 2; lim.ratio.value = 20; lim.attack.value = 0.002; lim.release.value = 0.15;
  chain(g.master, song.master.fx, g.masterVol); g.masterVol.connect(lim); lim.connect(ctx.destination);
  g.analyser = ctx.createAnalyser(); g.analyser.fftSize = 1024; lim.connect(g.analyser);
  const rev = ctx.createConvolver(); rev.buffer = impulse(ctx, 2.6); g.revBus = ctx.createGain(); g.revBus.connect(rev); rev.connect(g.master);
  g.dlyBus = ctx.createGain(); const d = ctx.createDelay(4), fb = ctx.createGain(), tone = ctx.createBiquadFilter();
  d.delayTime.value = Math.min(4, 0.75 * 60 / song.bpm); fb.gain.value = 0.4; tone.frequency.value = 3500;
  g.dlyBus.connect(d); d.connect(tone); tone.connect(fb); fb.connect(d); tone.connect(g.master);
  for (const c of song.channels) {
    const s = { input: ctx.createGain(), cut: ctx.createBiquadFilter(), fader: ctx.createGain(), pan: ctx.createStereoPanner(), rev: ctx.createGain(), dly: ctx.createGain() };
    s.cut.type = 'lowpass'; s.cut.frequency.value = 20000; s.cut.Q.value = 0.7;
    chain(s.input, c.fx, s.cut); s.cut.connect(s.fader); s.fader.connect(s.pan); s.pan.connect(g.master);
    s.pan.connect(s.rev); s.rev.connect(g.revBus); s.pan.connect(s.dly); s.dly.connect(g.dlyBus);
    g.ch[c.id] = s;
  }
  mixLevels(g, song);
  return g;
}
function mixLevels(g, song) {
  const t = g.ctx.currentTime;
  g.masterVol.gain.setTargetAtTime(song.master.vol, t, 0.01);
  for (const c of song.channels) {
    const s = g.ch[c.id]; if (!s) continue;
    if (!song.auto.some(a => a.ch === c.id && a.param === 'vol' && a.pts.length)) s.fader.gain.setTargetAtTime(audible(song, c) ? c.vol : 0, t, 0.01);
    if (!song.auto.some(a => a.ch === c.id && a.param === 'pan' && a.pts.length)) s.pan.pan.setTargetAtTime(c.pan, t, 0.01);
    s.rev.gain.setTargetAtTime(c.rev, t, 0.01); s.dly.gain.setTargetAtTime(c.dly, t, 0.01);
  }
}
const graphSignature = s => JSON.stringify([s.bpm, s.master.fx, s.channels.map(c => [c.id, c.fx])]);

const AUTO = { vol: { label: 'Volume', min: 0, max: 1, node: s => s.fader.gain }, pan: { label: 'Pan', min: -1, max: 1, node: s => s.pan.pan },
  cutoff: { label: 'Filter cutoff', min: 0, max: 1, node: s => s.cut.frequency, map: v => 80 * Math.pow(250, v) } };
function autoValue(pts, beat) {
  if (beat <= pts[0][0]) return pts[0][1];
  for (let i = 1; i < pts.length; i++) if (beat <= pts[i][0]) {
    const [a, va] = pts[i - 1], [b, vb] = pts[i]; return va + (vb - va) * (beat - a) / (b - a || 1);
  }
  return pts[pts.length - 1][1];
}
function applyAuto(g, song, beat, t, glide) {
  for (const a of song.auto) {
    const s = g.ch[a.ch], d = AUTO[a.param]; if (!s || !d || !a.pts.length) continue;
    let v = autoValue(a.pts, beat); if (d.map) v = d.map(v);
    if (a.param === 'vol' && !audible(song, song.channels.find(c => c.id === a.ch))) v = 0;
    if (glide === 'set') d.node(s).setValueAtTime(v, t); else d.node(s).setTargetAtTime(v, t, 0.02);
  }
}

// All notes of the song (or one pattern) as {beat, len, pitch, vel, ch}.
function compile(song, mode, patId) {
  const ev = [], bpb = beatsPerBar(song), chans = new Map(song.channels.map(c => [c.id, c]));
  const swing = b => song.swing && Math.abs((b * 4) % 2 - 1) < 0.05 ? song.swing / 100 * 0.125 : 0;
  const add = (pat, from, until, offset) => {
    for (const [id, notes] of Object.entries(pat.notes)) {
      const ch = chans.get(id); if (!ch) continue;
      for (const n of notes) if (n[0] < until - from && n[0] < pat.bars * bpb)
        ev.push({ beat: from + offset + n[0] + swing(n[0]), len: Math.min(n[1], until - from - n[0]), pitch: n[2], vel: n[3], ch });
    }
  };
  if (mode === 'pattern') {
    const p = song.patterns.find(x => x.id === patId) || song.patterns[0];
    add(p, 0, p.bars * bpb, 0);
    return { ev: ev.sort((a, b) => a.beat - b.beat), from: 0, to: p.bars * bpb };
  }
  for (const clip of song.arrangement) {
    const p = song.patterns.find(x => x.id === clip.pat); if (!p) continue;
    const start = clip.bar * bpb, end = start + clip.bars * bpb, len = p.bars * bpb;
    for (let at = start; at < end - 1e-6; at += len) add(p, at, Math.min(end, at + len), 0);
  }
  ev.sort((a, b) => a.beat - b.beat);
  const loop = song.loop;
  return { ev, from: loop ? loop[0] * bpb : 0, to: loop ? loop[1] * bpb : Math.max(songBars(song), 1) * bpb };
}

const Engine = {
  ctx: null, graph: null, sig: '', playing: false, mode: 'pattern', loopOn: true, metro: false,
  startBeat: 0, anchorBeat: 0, anchorTime: 0, nextBeat: 0, voices: new Set(), compiled: null, dirty: true, history: [],
  decoder() { return this._dec || (this._dec = new OfflineAudioContext(2, 2, 44100)); },
  ensure() {
    if (!this.ctx) this.ctx = new AudioContext({ latencyHint: 'interactive' });
    if (this.ctx.state === 'suspended') this.ctx.resume();
    const sig = graphSignature(App.song);
    if (!this.graph || sig !== this.sig) {
      if (this.graph) { const old = this.graph; old.masterVol.gain.setTargetAtTime(0, this.ctx.currentTime, 0.02); setTimeout(() => { old.osc.forEach(o => o.stop()); old.masterVol.disconnect(); old.master.disconnect(); }, 200); this.voices.clear(); }
      this.graph = buildGraph(this.ctx, App.song); this.sig = sig;
    }
    return this.ctx;
  },
  refresh() { this.dirty = true; if (this.ctx && this.graph) { this.ensure(); mixLevels(this.graph, App.song); } },
  // sound a single note now (keys, clicking in the editor)
  audition(chId, pitch, vel = 100, dur = 0.5) {
    const ch = App.song.channels.find(c => c.id === chId); if (!ch) return null;
    this.ensure();
    const go = () => Instruments.play(this.ctx, this.graph.ch[ch.id].input, ch, pitch, vel, this.ctx.currentTime + 0.005, dur);
    const loading = Instruments.urls(ch.inst).some(u => !Instruments.buffers.get(u)?.buf);
    if (loading) { Instruments.load(ch.inst).then(go); return null; }
    return go();
  },
  spb() { return 60 / App.song.bpm; },
  position() {
    if (!this.playing) return this.startBeat;
    const now = this.ctx.currentTime;
    let h = this.history[0];
    for (const x of this.history) if (x.time <= now) h = x;
    return h ? h.beat + Math.max(0, now - h.time) / h.spb : this.anchorBeat;
  },
  async play() {
    this.ensure();
    await Promise.all(App.song.channels.map(c => Instruments.load(c.inst)));
    if (this.playing) return;
    this.dirty = true; this.recompile();
    let b = this.startBeat;
    if (b < this.compiled.from || b >= this.compiled.to) b = this.compiled.from;
    this.playing = true; this.anchorBeat = b; this.anchorTime = this.ctx.currentTime + 0.08; this.nextBeat = b;
    this.history = [{ time: this.anchorTime, beat: b, spb: this.spb() }];
    this.bpm = App.song.bpm;
    this.timer = setInterval(() => this.tick(), 25); this.tick();
    App.emit('transport');
  },
  recompile() { if (this.dirty) { this.compiled = compile(App.song, this.mode, App.pat); this.dirty = false; } },
  tick() {
    if (!this.playing) return;
    this.recompile();
    const ahead = this.ctx.currentTime + 0.14;
    if (this.bpm !== App.song.bpm) {                 // tempo changed while playing
      const spbOld = 60 / this.bpm;
      this.anchorTime += (this.nextBeat - this.anchorBeat) * spbOld; this.anchorBeat = this.nextBeat; this.bpm = App.song.bpm;
      this.history.push({ time: this.anchorTime, beat: this.anchorBeat, spb: this.spb() });
    }
    const spb = this.spb(), { ev, from, to } = this.compiled;
    for (let guard = 0; guard < 8; guard++) {
      const tNext = this.anchorTime + (this.nextBeat - this.anchorBeat) * spb;
      if (tNext >= ahead) break;
      const until = Math.min(to, this.anchorBeat + (ahead - this.anchorTime) / spb);
      for (const e of ev) {
        if (e.beat < this.nextBeat - 1e-9) continue;
        if (e.beat >= until - 1e-9) break;
        const s = this.graph.ch[e.ch.id]; if (!s || !audible(App.song, e.ch)) continue;
        const t = this.anchorTime + (e.beat - this.anchorBeat) * spb;
        const v = Instruments.play(this.ctx, s.input, e.ch, e.pitch, e.vel, Math.max(t, this.ctx.currentTime), e.len * spb);
        if (v) this.voices.add(v);
      }
      if (this.metro) for (let b = Math.ceil(this.nextBeat - 1e-9); b < until - 1e-9; b++) this.click(this.anchorTime + (b - this.anchorBeat) * spb, b % beatsPerBar() === 0);
      if (this.mode === 'song') applyAuto(this.graph, App.song, this.nextBeat, Math.max(tNext, this.ctx.currentTime));
      this.nextBeat = Math.max(this.nextBeat, until);
      if (this.nextBeat >= to - 1e-9) {
        const tEnd = this.anchorTime + (to - this.anchorBeat) * spb;
        if (!this.loopOn) { if (this.ctx.currentTime > tEnd + 0.05) this.stop(); break; }
        this.anchorTime = tEnd; this.anchorBeat = from; this.nextBeat = from;
        this.history.push({ time: tEnd, beat: from, spb });
      }
    }
    while (this.history.length > 1 && this.history[1].time < this.ctx.currentTime) this.history.shift();
    const now = this.ctx.currentTime;
    for (const v of this.voices) if (v.end < now) this.voices.delete(v);
  },
  click(t, accent) {
    const o = this.ctx.createOscillator(), g = this.ctx.createGain();
    o.frequency.value = accent ? 1800 : 1200; g.gain.setValueAtTime(0.25, t); g.gain.exponentialRampToValueAtTime(0.001, t + 0.05);
    o.connect(g); g.connect(this.ctx.destination); o.start(t); o.stop(t + 0.06);
  },
  stop() {
    if (this.playing) {
      this.playing = false; clearInterval(this.timer);
      for (const v of this.voices) v.stop(this.ctx.currentTime);
      this.voices.clear(); this.sig = ''; this.ensure();   // fresh graph cuts effect tails
    } else this.startBeat = 0;
    App.emit('transport');
  },
  // Offline render. opts: mode, only (channel id for a stem), seamless (wrap the tail onto the start).
  async render({ mode = 'song', only = null, seamless = false } = {}) {
    const song = JSON.parse(JSON.stringify(App.song));
    if (only) for (const c of song.channels) { c.solo = c.id === only; if (c.id === only) c.mute = false; }
    await Promise.all(song.channels.map(c => Instruments.load(c.inst)));
    const { ev, from, to } = compile(song, mode, App.pat), spb = 60 / song.bpm, sr = 44100;
    const body = Math.round((to - from) * spb * sr), tail = Math.round(4 * sr);
    const ctx = new OfflineAudioContext(2, body + tail, sr);
    const g = buildGraph(ctx, song);
    for (const e of ev) {
      if (e.beat < from || e.beat >= to || !audible(song, e.ch)) continue;
      Instruments.play(ctx, g.ch[e.ch.id].input, e.ch, e.pitch, e.vel, (e.beat - from) * spb, Math.min(e.len, to - e.beat) * spb);
    }
    if (mode === 'song') for (let b = from; b < to; b += 0.25) applyAuto(g, song, b, (b - from) * spb, b === from ? 'set' : '');
    const out = await ctx.startRendering();
    const chans = [0, 1].map(i => {
      const d = out.getChannelData(i), r = d.slice(0, seamless ? body : body + tail);
      if (seamless) for (let k = 0; k < tail && k < body; k++) r[k] += d[body + k];
      return r;
    });
    if (!seamless) {                                     // trim trailing silence
      let end = chans[0].length; while (end > body && Math.abs(chans[0][end - 1]) < 0.001 && Math.abs(chans[1][end - 1]) < 0.001) end--;
      return chans.map(c => c.subarray(0, end));
    }
    return chans;
  },
};

// 16-bit WAV. With loop=true adds a "smpl" chunk, which Godot and most tools read as a loop.
function wavBytes([l, r], sr = 44100, loop = false) {
  const n = l.length, size = 44 + n * 4 + (loop ? 68 : 0), b = new ArrayBuffer(size), v = new DataView(b);
  const str = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
  str(0, 'RIFF'); v.setUint32(4, size - 8, true); str(8, 'WAVE'); str(12, 'fmt '); v.setUint32(16, 16, true);
  v.setUint16(20, 1, true); v.setUint16(22, 2, true); v.setUint32(24, sr, true); v.setUint32(28, sr * 4, true); v.setUint16(32, 4, true); v.setUint16(34, 16, true);
  str(36, 'data'); v.setUint32(40, n * 4, true);
  let o = 44;
  for (let i = 0; i < n; i++) { v.setInt16(o, clamp(l[i], -1, 1) * 32767, true); v.setInt16(o + 2, clamp(r[i], -1, 1) * 32767, true); o += 4; }
  if (loop) {
    str(o, 'smpl'); v.setUint32(o + 4, 60, true); v.setUint32(o + 16, Math.round(1e9 / sr), true); v.setUint32(o + 20, 60, true);
    v.setUint32(o + 36, 1, true); v.setUint32(o + 56, n - 1, true);
  }
  return new Uint8Array(b);
}
