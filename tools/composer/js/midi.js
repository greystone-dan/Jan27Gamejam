'use strict';
// MIDI files in and out, and live playing from a MIDI or computer keyboard.
const GM = { violins: 48, violins_stac: 48, violins_pizz: 45, violins_trem: 44, violas: 48, violas_stac: 48, violas_pizz: 45, cellos: 42, cellos_stac: 42, cellos_pizz: 45, cellos_trem: 44,
  basses: 43, basses_stac: 43, basses_pizz: 45, violin_solo: 40, harp: 46, horns: 60, horns_stac: 60, trumpet: 56, trumpet_stac: 56, trombone: 57, trombone_stac: 57, tuba: 58, tuba_stac: 58,
  piccolo: 72, flute: 73, flute_stac: 73, oboe: 68, clarinet: 71, clarinet_stac: 71, bassoon: 70, piano: 0, organ: 19, timpani: 47, glock: 9, marimba: 12, xylophone: 13 };
const GM_SYNTH = { Bass: 38, Lead: 81, Pad: 89, Keys: 4, Effects: 99 };
const programOf = inst => { const [t, id] = inst.split(':'); return t === 'sample' ? GM[id] ?? 0 : GM_SYNTH[SYNTHS[id]?.[0]] ?? 80; };
function instForProgram(p) {
  if (p < 8) return p >= 4 && p < 6 ? 'synth:epiano' : 'sample:piano';
  const exact = { 9: 'sample:glock', 12: 'sample:marimba', 13: 'sample:xylophone', 40: 'sample:violin_solo', 41: 'sample:violas', 42: 'sample:cellos', 43: 'sample:basses', 44: 'sample:violins_trem', 45: 'sample:violins_pizz', 46: 'sample:harp', 47: 'sample:timpani', 56: 'sample:trumpet', 57: 'sample:trombone', 58: 'sample:tuba', 60: 'sample:horns', 68: 'sample:oboe', 70: 'sample:bassoon', 71: 'sample:clarinet', 72: 'sample:piccolo', 73: 'sample:flute' };
  if (exact[p]) return exact[p];
  if (p < 16) return 'synth:fm_bell'; if (p < 24) return 'sample:organ'; if (p < 32) return 'synth:pluck'; if (p < 40) return 'synth:saw_bass';
  if (p < 56) return 'sample:violins'; if (p < 64) return 'sample:horns'; if (p < 80) return 'sample:flute'; if (p < 88) return 'synth:saw_lead'; if (p < 96) return 'synth:warm_pad';
  return 'synth:drone';
}
const Midi = {
  write(mode) {
    const s = App.song, { ev } = compile({ ...s, loop: null }, mode, App.pat), PPQ = 480;
    const vlq = n => { const b = [n & 127]; while (n >>= 7) b.unshift(n & 127 | 128); return b; };
    const text = (type, t) => { const b = [...new TextEncoder().encode(t)]; return [0, 0xff, type, ...vlq(b.length), ...b]; };
    const track = bytes => [77, 84, 114, 107, ...[24, 16, 8, 0].map(k => (bytes.length + 4) >> k & 255), ...bytes, 0, 0xff, 0x2f, 0];
    const us = Math.round(6e7 / s.bpm);
    const tracks = [track([...text(3, s.name), 0, 0xff, 0x51, 3, us >> 16 & 255, us >> 8 & 255, us & 255, 0, 0xff, 0x58, 4, s.sig[0], Math.log2(s.sig[1]), 24, 8])];
    let next = 0;
    for (const ch of s.channels) {
      const notes = ev.filter(e => e.ch.id === ch.id); if (!notes.length) continue;
      const drum = Instruments.isDrum(ch.inst);
      const port = drum ? 9 : next === 9 ? ++next : next; if (!drum) next = (next + 1) % 16;
      const msgs = [];
      for (const e of notes) msgs.push([Math.round(e.beat * PPQ), 1, 0x90 | port, e.pitch, e.vel], [Math.round((e.beat + e.len) * PPQ), 0, 0x80 | port, e.pitch, 0]);
      msgs.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
      const bytes = [...text(3, ch.name)];
      if (!drum) bytes.push(0, 0xc0 | port, programOf(ch.inst));
      let last = 0; for (const [t, , ...m] of msgs) { bytes.push(...vlq(t - last), ...m); last = t; }
      tracks.push(track(bytes));
    }
    return new Uint8Array([77, 84, 104, 100, 0, 0, 0, 6, 0, 1, 0, tracks.length, PPQ >> 8, PPQ & 255, ...tracks.flat()]);
  },
  read(buf) {
    const d = new Uint8Array(buf); let p = 0;
    const u = n => { let v = 0; while (n--) v = v * 256 + d[p++]; return v; };
    const vlq = () => { let v = 0, b; do { b = d[p++]; v = v * 128 + (b & 127); } while (b & 128); return v; };
    if (u(4) !== 0x4d546864) throw new Error('Not a MIDI file');
    const hl = u(4); u(2); const ntr = u(2), div = u(2); p += hl - 6;
    if (div & 0x8000) throw new Error('SMPTE-timed MIDI files are not supported');
    const parts = new Map(); let bpm = null, sig = null;
    for (let t = 0; t < ntr && p < d.length; t++) {
      u(4); const end = u(4) + p; let time = 0, status = 0, name = '';
      const program = Array(16).fill(0), open = new Map();
      while (p < end) {
        time += vlq(); let b = d[p];
        if (b & 128) p++; else b = status;
        if (b === 0xff) { const type = d[p++], len = vlq(), data = d.subarray(p, p + len); p += len;
          if (type === 3) name = new TextDecoder().decode(data);
          if (type === 0x51 && !bpm) bpm = Math.round(6e7 / (data[0] * 65536 + data[1] * 256 + data[2]) * 10) / 10;
          if (type === 0x58 && !sig) sig = [data[0], 2 ** data[1]];
          continue; }
        if (b === 0xf0 || b === 0xf7) { p += vlq(); continue; }
        status = b; const cmd = b >> 4, c = b & 15, a = d[p++], v = cmd === 12 || cmd === 13 ? 0 : d[p++];
        if (cmd === 12) program[c] = a;
        else if (cmd === 9 || cmd === 8) {
          const key = c * 128 + a;
          if (cmd === 9 && v) { if (!open.has(key)) open.set(key, []); open.get(key).push([time, v]); }
          else { const on = open.get(key)?.shift(); if (!on) continue;
            const id = t + ':' + c;
            if (!parts.has(id)) parts.set(id, { name: name || (c === 9 ? 'Drums' : ''), inst: c === 9 ? 'kit:kit_studio' : instForProgram(program[c]), notes: [] });
            parts.get(id).notes.push([on[0] / div, Math.max(0.0625, (time - on[0]) / div), a, on[1]]); }
        }
      }
      p = end;
    }
    return { bpm, sig, parts: [...parts.values()] };
  },
  // Adds the file as a new pattern with one instrument per track.
  importFile(buf, filename) {
    const m = this.read(buf); if (!m.parts.length) return toast('No notes in that file');
    edit(() => {
      const s = App.song, empty = !s.channels.length && !s.arrangement.length;
      if (empty) { if (m.bpm) s.bpm = m.bpm; if (m.sig) s.sig = m.sig; }
      const end = Math.max(...m.parts.flatMap(p => p.notes.map(n => n[0] + n[1])));
      const pat = newPattern(filename.replace(/\.midi?$/i, ''), clamp(Math.ceil(end / beatsPerBar() - 1e-6), 1, 128));
      for (const part of m.parts) { const ch = newChannel(part.inst, part.name || Instruments.label(part.inst)); s.channels.push(ch); pat.notes[ch.id] = part.notes; App.ch = ch.id; }
      s.patterns.push(pat); App.pat = pat.id;
      s.arrangement.push({ id: uid(), pat: pat.id, row: s.arrangement.reduce((r, c) => Math.max(r, c.row + 1), 0), bar: 0, bars: pat.bars });
    });
    toast('Imported ' + m.parts.length + ' tracks');
  },
};

const Live = {
  held: new Map(), typing: true, octave: 4, record: false,
  keys: { z: 0, s: 1, x: 2, d: 3, c: 4, v: 5, g: 6, b: 7, h: 8, n: 9, j: 10, m: 11, ',': 12, q: 12, 2: 13, w: 14, 3: 15, e: 16, r: 17, 5: 18, t: 19, 6: 20, y: 21, 7: 22, u: 23, i: 24, 9: 25, o: 26, 0: 27, p: 28 },
  pitchFor(code) { const k = this.keys[code]; if (k === undefined) return null; const ch = curChannel(); return clamp((Instruments.isDrum(ch.inst) ? 36 : 12 * (this.octave + 1)) + k, 0, 127); },
  down(pitch, vel = 100) {
    if (!App.ch || this.held.has(pitch)) return;
    const voice = Engine.audition(App.ch, pitch, vel, Instruments.isDrum(curChannel().inst) ? 0.5 : 30);
    const rec = this.record && Engine.playing;
    this.held.set(pitch, { voice, vel, ch: App.ch, at: rec ? Engine.position() : null });
    if (!Engine.playing && Roll.stepEntry && App.tab === 'roll') {
      const len = Roll.snap || 0.25, first = [...this.held.values()].length === 1;
      if (first) checkpoint();
      const n = [Roll.cursor, len, pitch, vel]; notesOf(curPattern(), App.ch).push(n); this.held.get(pitch).step = true; Roll.growTo(n[0] + len); changed('notes');
    }
  },
  up(pitch) {
    const k = this.held.get(pitch); if (!k) return;
    this.held.delete(pitch);
    if (k.voice && Engine.ctx) k.voice.stop(Engine.ctx.currentTime + 0.02);
    if (k.step && !this.held.size) { Roll.cursor += Roll.snap || 0.25; changed('notes'); }
    if (k.at != null && Engine.playing) this.write(pitch, k);
  },
  write(pitch, k) {
    const bpb = beatsPerBar(), snap = Roll.snap || 0.0625;
    let pat = curPattern(), start = k.at, end = Engine.position();
    if (Engine.mode === 'song') {                       // find the clip under the playhead
      const clip = App.song.arrangement.find(c => c.pat === pat.id && start >= c.bar * bpb && start < (c.bar + c.bars) * bpb);
      if (!clip) return toast('Recording in song mode needs the current pattern on the timeline there');
      start -= clip.bar * bpb; end -= clip.bar * bpb;
    }
    const len = pat.bars * bpb;
    let at = (Math.round(start / snap) * snap) % len, dur = end - start;
    if (dur <= 0) dur += len;
    checkpoint();
    notesOf(pat, k.ch).push([at, Math.max(snap, Math.round(dur / snap) * snap), pitch, k.vel]);
    changed('notes'); changed('commit');
  },
  async connectMidi() {
    if (!navigator.requestMIDIAccess) return toast('This browser has no MIDI support. Chrome and Edge do.');
    try {
      const access = await navigator.requestMIDIAccess();
      const hook = () => { let n = 0; for (const input of access.inputs.values()) { n++; input.onmidimessage = e => {
        const [st, a, b] = e.data, cmd = st >> 4;
        if (cmd === 9 && b) this.down(a, b); else if (cmd === 8 || cmd === 9) this.up(a);
      }; } return n; };
      access.onstatechange = hook;
      const n = hook();
      toast(n ? 'MIDI keyboard connected' : 'No MIDI keyboard found yet. Plug one in.');
    } catch { toast('MIDI keyboards are blocked in this view. Use the PC-link version for that (see Help).'); }
  },
};
