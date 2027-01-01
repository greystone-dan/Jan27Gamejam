'use strict';
// Synth presets, the synth voice, and drum kits made entirely from code.
const SYNTH_DEFAULT = { o1: 'sawtooth', o2: 'sawtooth', mix: 0.5, oct2: 0, det: 8, uni: 1, spread: 14, sub: 0, noise: 0, fm: 0, fmRatio: 2, fmDecay: 0.4,
  cutoff: 4000, res: 1, env: 0, fa: 0.005, fd: 0.3, fs: 0.2, a: 0.005, d: 0.2, s: 0.7, r: 0.2, lfoRate: 5, lfoPitch: 0, lfoCut: 0, penv: 0, pdec: 0.1, drive: 0, gain: 0.5 };
const SYNTHS = {
  sub_bass: ['Bass', 'Sub bass', { o1: 'sine', o2: 'triangle', mix: 0.15, cutoff: 600, s: 0.9, r: 0.08, gain: 0.8 }],
  saw_bass: ['Bass', 'Saw bass', { o2: 'square', oct2: -1, cutoff: 350, env: 1800, fd: 0.18, res: 4, sub: 0.3, r: 0.08 }],
  reese_bass: ['Bass', 'Reese bass', { det: 22, uni: 3, spread: 18, cutoff: 700, res: 2, sub: 0.5, lfoCut: 200, lfoRate: 0.4, drive: 0.25 }],
  acid_bass: ['Bass', 'Acid bass', { mix: 0, cutoff: 280, res: 14, env: 3200, fd: 0.16, fs: 0, s: 0.6, r: 0.05, drive: 0.4 }],
  fm_bass: ['Bass', 'FM bass', { o1: 'sine', mix: 0, fm: 3.5, fmRatio: 1, fmDecay: 0.18, cutoff: 3000, s: 0.6, r: 0.08, gain: 0.7 }],
  wobble_bass: ['Bass', 'Wobble bass', { o2: 'square', det: 14, cutoff: 900, res: 8, lfoRate: 3, lfoCut: 800, sub: 0.4, drive: 0.3, s: 1 }],
  saw_lead: ['Lead', 'Saw lead', { det: 10, cutoff: 5000, env: 1500, lfoPitch: 6, s: 0.75 }],
  square_lead: ['Lead', 'Square lead', { o1: 'square', o2: 'square', det: 6, cutoff: 3500, lfoPitch: 8, gain: 0.35 }],
  supersaw: ['Lead', 'Supersaw', { uni: 7, spread: 28, det: 12, cutoff: 7000, a: 0.01, r: 0.35, gain: 0.45 }],
  chip_pulse: ['Lead', 'Chip pulse', { o1: 'pulse25', mix: 0, cutoff: 12000, d: 0.05, s: 0.8, r: 0.03, gain: 0.3 }],
  chip_square: ['Lead', 'Chip square', { o1: 'square', mix: 0, cutoff: 12000, r: 0.03, gain: 0.28 }],
  chip_triangle: ['Lead', 'Chip triangle', { o1: 'triangle', mix: 0, cutoff: 12000, s: 1, r: 0.03, gain: 0.6 }],
  screech: ['Lead', 'Screech lead', { o2: 'square', oct2: 1, cutoff: 900, env: 5000, res: 9, drive: 0.6, lfoPitch: 12, gain: 0.35 }],
  warm_pad: ['Pad', 'Warm pad', { uni: 4, spread: 16, cutoff: 1800, a: 0.6, d: 1, s: 0.8, r: 1.4, lfoCut: 300, lfoRate: 0.2, gain: 0.35 }],
  dark_pad: ['Pad', 'Dark pad', { o2: 'square', oct2: -1, uni: 4, spread: 20, cutoff: 600, res: 2, a: 1.2, s: 0.85, r: 2, lfoCut: 250, lfoRate: 0.12, noise: 0.03, gain: 0.35 }],
  choir_pad: ['Pad', 'Voice pad', { o1: 'triangle', uni: 5, spread: 18, cutoff: 1100, res: 5, a: 0.5, s: 0.9, r: 1, lfoPitch: 7, lfoRate: 5.2, noise: 0.04, gain: 0.5 }],
  string_synth: ['Pad', 'Synth strings', { uni: 5, spread: 20, cutoff: 4200, a: 0.25, s: 0.9, r: 0.6, lfoPitch: 5, gain: 0.3 }],
  pluck: ['Keys', 'Pluck', { o2: 'square', cutoff: 500, env: 4500, fd: 0.12, fs: 0, d: 0.35, s: 0, r: 0.25, gain: 0.45 }],
  epiano: ['Keys', 'Electric piano', { o1: 'sine', mix: 0, fm: 1.4, fmRatio: 1, fmDecay: 0.9, d: 1.8, s: 0.15, r: 0.3, cutoff: 5000, gain: 0.6 }],
  fm_bell: ['Keys', 'FM bell', { o1: 'sine', mix: 0, fm: 3, fmRatio: 3.5, fmDecay: 1.6, d: 2.5, s: 0, r: 1.8, cutoff: 12000, gain: 0.4 }],
  music_box: ['Keys', 'Music box', { o1: 'sine', o2: 'sine', oct2: 2, mix: 0.25, fm: 0.4, fmRatio: 5, d: 1.2, s: 0, r: 1, cutoff: 12000, gain: 0.5 }],
  synth_brass: ['Keys', 'Synth brass', { uni: 3, spread: 10, cutoff: 700, env: 3000, fa: 0.08, fd: 0.5, fs: 0.5, a: 0.05, r: 0.2, gain: 0.4 }],
  organ_synth: ['Keys', 'Drawbar organ', { o1: 'organ', mix: 0, cutoff: 9000, s: 1, r: 0.05, lfoPitch: 4, lfoRate: 6.5, gain: 0.4 }],
  drone: ['Effects', 'Drone', { o2: 'square', oct2: -1, uni: 5, spread: 40, cutoff: 350, res: 7, a: 2, s: 1, r: 3, lfoCut: 250, lfoRate: 0.08, sub: 0.5, noise: 0.06, gain: 0.35 }],
  riser: ['Effects', 'Riser', { noise: 1, mix: 0.5, uni: 3, spread: 30, cutoff: 200, env: 9000, fa: 4, fs: 1, a: 3, s: 1, r: 0.1, penv: -24, pdec: 4, gain: 0.3 }],
  laser: ['Effects', 'Laser zap', { o1: 'square', mix: 0, penv: 36, pdec: 0.12, d: 0.25, s: 0, r: 0.05, cutoff: 9000, gain: 0.35 }],
  wind: ['Effects', 'Wind noise', { noise: 1, o1: 'sine', mix: 0, gain: 0.5, cutoff: 700, res: 6, lfoCut: 400, lfoRate: 0.15, a: 1.5, s: 1, r: 2, oscOff: 1 }],
};

const midiHz = m => 440 * Math.pow(2, (m - 69) / 12);
const waveCache = new WeakMap();
function periodic(ctx, kind) {
  let m = waveCache.get(ctx); if (!m) waveCache.set(ctx, m = {});
  if (m[kind]) return m[kind];
  const n = 64, re = new Float32Array(n), im = new Float32Array(n);
  if (kind === 'pulse25') for (let k = 1; k < n; k++) { re[k] = Math.sin(2 * Math.PI * k * 0.25) / k; im[k] = (1 - Math.cos(2 * Math.PI * k * 0.25)) / k; }
  else [[1, 1], [2, .7], [3, .5], [4, .35], [6, .25], [8, .2], [10, .1], [12, .08], [16, .12]].forEach(([k, a]) => im[k] = a);
  return m[kind] = ctx.createPeriodicWave(re, im);
}
const noiseCache = new WeakMap();
function noiseBuffer(ctx) {
  let b = noiseCache.get(ctx);
  if (!b) {
    b = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
    const d = b.getChannelData(0); let x = 12345;
    for (let i = 0; i < d.length; i++) { x = (x * 1103515245 + 12345) & 0x7fffffff; d[i] = x / 0x3fffffff - 1; }
    noiseCache.set(ctx, b);
  }
  return b;
}
const driveCurves = {};
function driveCurve(amount) {
  const key = Math.round(amount * 100);
  if (driveCurves[key]) return driveCurves[key];
  const c = new Float32Array(1025), k = 1 + amount * 30;
  for (let i = 0; i <= 1024; i++) { const x = i / 512 - 1; c[i] = Math.tanh(k * x) / Math.tanh(k); }
  return driveCurves[key] = c;
}

// Plays one synth note. Returns {stop(time)} to cut it short.
function synthNote(ctx, out, p, pitch, vel, t, dur) {
  const f = midiHz(pitch), v = Math.pow(vel / 127, 1.4);
  const end = t + Math.max(dur, 0.02), stopAt = end + p.r * 1.5 + 0.05;
  const filt = ctx.createBiquadFilter(), amp = ctx.createGain(), sources = [];
  filt.type = 'lowpass'; filt.Q.value = p.res;
  const base = clamp(p.cutoff, 20, 20000), peak = clamp(p.cutoff + p.env * (0.4 + 0.6 * v), 20, 20000);
  filt.frequency.setValueAtTime(base, t);
  if (p.env) {
    filt.frequency.linearRampToValueAtTime(peak, t + p.fa);
    filt.frequency.setTargetAtTime(base + (peak - base) * p.fs, t + p.fa, Math.max(p.fd / 3, 0.005));
  }
  const level = p.gain * v, a = Math.max(p.a, 0.002);
  amp.gain.setValueAtTime(0, t);
  if (dur < a) { amp.gain.linearRampToValueAtTime(level * dur / a, end); amp.gain.setTargetAtTime(0, end, Math.max(p.r / 4, 0.008)); }
  else {
    amp.gain.linearRampToValueAtTime(level, t + a);
    amp.gain.setTargetAtTime(level * p.s, t + a, Math.max(p.d / 3, 0.005));
    amp.gain.setTargetAtTime(0, Math.max(end, t + a + 0.001), Math.max(p.r / 4, 0.008));
  }
  let head = filt;
  if (p.drive > 0) { const sh = ctx.createWaveShaper(); sh.curve = driveCurve(p.drive); filt.connect(sh); head = sh; }
  head.connect(amp); amp.connect(out);
  const lfo = ctx.createOscillator(); lfo.frequency.value = p.lfoRate; sources.push(lfo);
  if (p.lfoCut) { const g = ctx.createGain(); g.gain.value = p.lfoCut; lfo.connect(g); g.connect(filt.frequency); }
  let vib = null;
  if (p.lfoPitch) { vib = ctx.createGain(); vib.gain.value = p.lfoPitch; lfo.connect(vib); }
  const osc = (type, freq, gain, cents) => {
    const o = ctx.createOscillator(), g = ctx.createGain();
    if (type === 'pulse25' || type === 'organ') o.setPeriodicWave(periodic(ctx, type)); else o.type = type;
    o.frequency.value = freq; o.detune.value = cents;
    if (p.penv) { o.frequency.setValueAtTime(freq * Math.pow(2, p.penv / 12), t); o.frequency.exponentialRampToValueAtTime(freq, t + Math.max(p.pdec, 0.005)); }
    g.gain.value = gain; o.connect(g); g.connect(filt); sources.push(o);
    if (vib) vib.connect(o.detune);
    return o;
  };
  if (!p.oscOff) {
    const uni = Math.max(1, Math.round(p.uni)), ug = 1 / Math.sqrt(uni);
    for (let i = 0; i < uni; i++) {
      const spread = uni === 1 ? 0 : (i / (uni - 1) * 2 - 1) * p.spread;
      const o1 = osc(p.o1, f, (1 - p.mix) * ug, spread);
      if (p.mix > 0) osc(p.o2, f * Math.pow(2, p.oct2), p.mix * ug, spread + p.det);
      if (p.fm > 0 && i === 0) {
        const m = ctx.createOscillator(), mg = ctx.createGain();
        m.frequency.value = f * p.fmRatio; mg.gain.setValueAtTime(p.fm * f, t);
        mg.gain.setTargetAtTime(p.fm * f * 0.15, t, p.fmDecay / 3);
        m.connect(mg); mg.connect(o1.frequency); sources.push(m);
      }
    }
    if (p.sub > 0) osc('sine', f / 2, p.sub, 0);
  }
  if (p.noise > 0) {
    const n = ctx.createBufferSource(), g = ctx.createGain(); n.buffer = noiseBuffer(ctx); n.loop = true; g.gain.value = p.noise;
    n.connect(g); g.connect(filt); sources.push(n);
  }
  for (const s of sources) { s.start(t); s.stop(stopAt); }
  sources[0].onended = () => amp.disconnect();
  return { end: stopAt, stop(at) { amp.gain.cancelScheduledValues(at); amp.gain.setTargetAtTime(0, at, 0.01); for (const s of sources) try { s.stop(at + 0.1); } catch {} } };
}

// ---- drum machines made from code ----
const SYNTH_KITS = {
  '808': '808 machine', '909': '909 machine', industrial: 'Industrial machine', chip: 'Chiptune drums' };
const DRUM_PADS = { 36: 'Kick', 37: 'Rim', 38: 'Snare', 39: 'Clap', 40: 'Snare 2', 41: 'Low tom', 42: 'Closed hat', 44: 'Pedal hat', 45: 'Mid tom',
  46: 'Open hat', 48: 'High tom', 49: 'Crash', 51: 'Ride', 54: 'Shaker', 56: 'Cowbell', 58: 'Metal hit', 60: 'Zap', 62: 'Boom' };
const drumCache = {};
function makeDrum(kit, name, sr = 44100) {
  const key = kit + name; if (drumCache[key]) return drumCache[key];
  let seed = 7 + name.length * 31 + name.charCodeAt(0);
  const rnd = () => (seed = (seed * 16807) % 2147483647) / 1073741823.5 - 1;
  const gen = (secs, fn) => { const d = new Float32Array(Math.ceil(secs * sr)); for (let i = 0; i < d.length; i++) d[i] = fn(i / sr, i); return d; };
  const hp = (d, fc) => { const a = Math.exp(-2 * Math.PI * fc / sr); let y = 0, px = 0; for (let i = 0; i < d.length; i++) { y = a * (y + d[i] - px); px = d[i]; d[i] = y; } return d; };
  const lp = (d, fc) => { const a = 1 - Math.exp(-2 * Math.PI * fc / sr); let y = 0; for (let i = 0; i < d.length; i++) { y += a * (d[i] - y); d[i] = y; } return d; };
  const sweep = (secs, f0, f1, pd, decay) => { let ph = 0; return gen(secs, t => { ph += 2 * Math.PI * (f1 + (f0 - f1) * Math.exp(-t / pd)) / sr; return Math.sin(ph) * Math.exp(-t / decay); }); };
  const noise = (secs, decay) => gen(secs, t => rnd() * Math.exp(-t / decay));
  const metal = (secs, decay, base) => gen(secs, t => { let s = 0; for (const r of [1, 1.342, 1.2312, 1.6532, 1.9523, 2.1523]) s += Math.sign(Math.sin(2 * Math.PI * base * r * t)); return (s / 6 * 0.7 + rnd() * 0.3) * Math.exp(-t / decay); });
  const add = (a, b, g = 1) => { const d = new Float32Array(Math.max(a.length, b.length)); d.set(a); for (let i = 0; i < b.length; i++) d[i] += b[i] * g; return d; };
  const e = kit === '808', ind = kit === 'industrial', chip = kit === 'chip';
  let d;
  switch (name) {
    case 'Kick': d = e ? sweep(1.1, 130, 46, 0.035, 0.38) : add(sweep(0.5, 220, 52, 0.025, 0.14), hp(noise(0.02, 0.004), 1500), 0.4); break;
    case 'Rim': d = add(sweep(0.08, 1700, 1600, 0.01, 0.012), hp(noise(0.03, 0.005), 3000), 0.6); break;
    case 'Snare': d = add(sweep(0.3, 260, e ? 175 : 190, 0.02, 0.07), hp(noise(0.4, e ? 0.09 : 0.13), e ? 1800 : 900), 0.8); break;
    case 'Snare 2': d = add(sweep(0.25, 380, 260, 0.02, 0.04), hp(noise(0.25, 0.06), 2500), 0.9); break;
    case 'Clap': d = hp(lp(gen(0.35, t => rnd() * (t < 0.03 ? Math.exp(-(t % 0.01) / 0.003) : Math.exp(-(t - 0.03) / 0.08))), 5000), 900); break;
    case 'Closed hat': d = hp(metal(0.12, 0.022, e ? 400 : 540), 7000); break;
    case 'Pedal hat': d = hp(metal(0.15, 0.035, 480), 6000); break;
    case 'Open hat': d = hp(metal(0.6, 0.18, e ? 400 : 540), 6500); break;
    case 'Low tom': d = sweep(0.6, 150, 80, 0.06, 0.18); break;
    case 'Mid tom': d = sweep(0.5, 200, 120, 0.05, 0.15); break;
    case 'High tom': d = sweep(0.45, 280, 170, 0.04, 0.12); break;
    case 'Crash': d = hp(add(metal(2.2, 0.6, 320), noise(2.2, 0.5), 0.8), 4000); break;
    case 'Ride': d = add(hp(metal(1.2, 0.4, 700), 5000), sweep(1, 3100, 3100, 1, 0.25), 0.12); break;
    case 'Shaker': d = hp(gen(0.14, t => rnd() * Math.sin(Math.PI * Math.min(t / 0.12, 1))), 6000); break;
    case 'Cowbell': d = lp(hp(gen(0.4, t => (Math.sign(Math.sin(2 * Math.PI * 540 * t)) + Math.sign(Math.sin(2 * Math.PI * 800 * t))) * 0.5 * Math.exp(-t / 0.09)), 400), 4000); break;
    case 'Metal hit': d = gen(0.9, t => [211, 367, 523, 761, 1147].reduce((s, f, i) => s + Math.sin(2 * Math.PI * f * t + Math.sin(2 * Math.PI * f * 1.41 * t) * 3), 0) / 5 * Math.exp(-t / 0.2)); break;
    case 'Zap': d = sweep(0.25, 2200, 90, 0.04, 0.09); break;
    default: d = add(sweep(2, 90, 30, 0.12, 0.7), lp(noise(2, 0.4), 300), 0.8);
  }
  if (ind) { for (let i = 0; i < d.length; i++) d[i] = Math.tanh(d[i] * 4) * 0.8; if (name === 'Kick' || name === 'Boom') lp(d, 3000); }
  if (chip) { let hold = 0; for (let i = 0; i < d.length; i++) { if (i % 6 === 0) hold = Math.round(d[i] * 6) / 6; d[i] = hold; } }
  let m = 0; for (const x of d) m = Math.max(m, Math.abs(x));
  const g = (/hat|Shaker|Ride/.test(name) ? 0.45 : 0.85) / (m || 1);
  for (let i = 0; i < d.length; i++) d[i] *= g;
  for (let i = 0, n = Math.min(200, d.length); i < n; i++) d[d.length - 1 - i] *= i / n;
  const buf = new AudioBuffer({ length: d.length, sampleRate: sr, numberOfChannels: 1 });
  buf.copyToChannel(d, 0);
  return drumCache[key] = buf;
}
