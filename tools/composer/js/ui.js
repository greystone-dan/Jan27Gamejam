'use strict';
const TABS = [['steps', 'Steps'], ['roll', 'Piano roll'], ['playlist', 'Song'], ['mixer', 'Mixer'], ['sound', 'Sound'], ['score', 'Score'], ['claude', 'Claude'], ['help', 'Help']];
const views = {};
function showTab(t) {
  App.tab = t;
  for (const [id] of TABS) views[id].hidden = id !== t;
  document.querySelectorAll('#tabs button').forEach(b => b.classList.toggle('on', b.dataset.tab === t));
  App.emit('tab');
}
function setMode(m) { const was = Engine.playing; if (was) Engine.stop(); Engine.mode = m; Engine.startBeat = 0; Engine.dirty = true; if (was) Engine.play(); App.emit('transport'); }

const Top = {
  mount(el) {
    const b = (id, label, title, fn, cls = '') => h('button', { id, title, class: cls, onclick: e => { fn(); e.currentTarget.blur(); } }, label);
    const num = (id, min, max, fn) => h('input', { id, type: 'number', min, max, onchange: e => { const v = +e.target.value; if (v >= min && v <= max) edit(() => fn(v), 'settings'); e.target.blur(); } });
    el.append(
      h('div', { class: 'group' },
        b('play', '▶', 'Play / pause (Space)', () => Engine.playing ? pause() : Engine.play(), 'big'),
        b('stop', '■', 'Stop', () => Engine.stop(), 'big'),
        b('rec', '●', 'Record what you play while it is playing', () => { Live.record = !Live.record; Top.render(); if (Live.record) toast('Record armed: press play and play keys'); }, 'big rec'),
        b('mPat', 'Pattern', 'Play the current pattern', () => setMode('pattern')), b('mSong', 'Song', 'Play the song timeline', () => setMode('song')),
        b('loop', '⟲', 'Loop', () => { Engine.loopOn = !Engine.loopOn; Top.render(); }), b('metro', 'Click', 'Metronome', () => { Engine.metro = !Engine.metro; Top.render(); }),
        h('span', { id: 'clock' }, '1.1')),
      h('div', { class: 'group' },
        h('label', null, 'BPM ', num('bpm', 20, 400, v => App.song.bpm = v)),
        h('label', null, 'Time ', h('select', { id: 'sig', onchange: e => edit(() => App.song.sig = e.target.value.split('/').map(Number), 'settings') }, ['4/4', '3/4', '2/4', '5/4', '6/8', '7/8', '12/8'].map(v => h('option', { value: v }, v)))),
        h('label', null, 'Key ', h('select', { id: 'root', onchange: e => edit(() => App.song.key.root = +e.target.value, 'settings') }, NAMES.map((n, i) => h('option', { value: i }, n))),
          h('select', { id: 'scale', onchange: e => edit(() => App.song.key.scale = e.target.value, 'settings') }, Object.keys(SCALES).map(n => h('option', { value: n }, n)))),
        h('label', null, 'Swing ', num('swing', 0, 60, v => App.song.swing = v))),
      h('div', { class: 'group' },
        h('label', null, 'Pattern ', h('select', { id: 'pat', onchange: e => { App.pat = e.target.value; App.sel.clear(); Engine.dirty = true; changed('select'); e.target.blur(); } })),
        b('addPat', '+', 'New pattern', () => edit(() => { const p = newPattern('Pattern ' + (App.song.patterns.length + 1), curPattern().bars); App.song.patterns.push(p); App.pat = p.id; }, 'patterns')),
        b('dupPat', 'Copy', 'Duplicate this pattern', () => edit(() => { const p = JSON.parse(JSON.stringify(curPattern())); p.id = uid(); p.name += ' copy'; App.song.patterns.push(p); App.pat = p.id; }, 'patterns')),
        b('renPat', '✎', 'Rename this pattern', () => ask('Pattern name', curPattern().name, v => edit(() => curPattern().name = v, 'patterns'))),
        b('delPat', '✕', 'Delete this pattern', () => { if (App.song.patterns.length < 2) return toast('A song needs one pattern'); edit(() => { const id = App.pat; App.song.patterns = App.song.patterns.filter(p => p.id !== id); App.song.arrangement = App.song.arrangement.filter(c => c.pat !== id); fixSelection(); }, 'patterns'); toast('Pattern deleted (Undo brings it back)'); }),
        h('label', null, 'Bars ', num('bars', 1, 128, v => { const p = curPattern(); for (const c of App.song.arrangement) if (c.pat === p.id && c.bars === p.bars) c.bars = v; p.bars = v; }))),
      h('div', { class: 'group' },
        b('undo', '↶', 'Undo (Ctrl+Z)', undo), b('redo', '↷', 'Redo (Ctrl+Y)', redo),
        b('songs', 'Songs & files', 'New, open, import, export', () => Menu.toggle(), 'primary'),
        h('span', { id: 'status' }, '')));
  },
  render() {
    const s = App.song;
    const set = (id, v) => { const e = $('#' + id); if (e && document.activeElement !== e) e.value = v; };
    set('bpm', s.bpm); set('swing', s.swing); set('bars', curPattern().bars); set('sig', s.sig.join('/')); set('root', s.key.root); set('scale', s.key.scale);
    const names = s.patterns.map(p => p.id + p.name).join('|');
    if (names !== this._pats) { this._pats = names; $('#pat').replaceChildren(...s.patterns.map(p => h('option', { value: p.id }, p.name))); }
    $('#pat').value = App.pat;
    $('#play').textContent = Engine.playing ? '❚❚' : '▶';
    for (const [id, on] of [['rec', Live.record], ['loop', Engine.loopOn], ['metro', Engine.metro], ['mPat', Engine.mode === 'pattern'], ['mSong', Engine.mode === 'song']]) $('#' + id).classList.toggle('on', on);
  },
};
function pause() { const at = Engine.position(); Engine.stop(); Engine.startBeat = at; App.emit('transport'); }

// small in-page prompt (the browser's own prompt() is not available in the viewer)
function ask(label, value, fn) {
  const input = h('input', { value });
  const done = ok => { box.remove(); if (ok && input.value.trim()) fn(input.value.trim()); };
  const box = h('div', { class: 'modal', onpointerdown: e => e.target === box && done(false) }, h('form', { onsubmit: e => { e.preventDefault(); done(true); } }, h('label', null, label, input), h('button', { type: 'submit', class: 'primary' }, 'OK'), h('button', { type: 'button', onclick: () => done(false) }, 'Cancel')));
  document.body.append(box); input.select();
}

const Menu = {
  el: null,
  toggle() { if (this.el) return this.close(); this.render(); },
  close() { this.el?.remove(); this.el = null; },
  render() {
    const item = (label, fn, title) => h('button', { title, onclick: () => { this.close(); fn(); } }, label);
    let confirming = false;
    this.el = h('div', { class: 'modal', onpointerdown: e => e.target === this.el && this.close() }, h('div', { class: 'menu' },
      h('h3', null, 'Songs'),
      h('div', { class: 'songlist' }, Sync.songs().map(s => h('button', { class: s.id === App.songId ? 'on' : '', onclick: () => { this.close(); Sync.flush(); Sync.open(s.id); } }, s.name))),
      h('div', { class: 'row2' },
        item('New song', () => Sync.newSong(blankSong('New song'))), item('New from demo', () => Sync.newSong(demoSong())),
        item('Rename', () => ask('Song name', App.song.name, v => edit(() => App.song.name = v, 'settings'))),
        item('Duplicate', () => Sync.newSong({ ...JSON.parse(JSON.stringify(App.song)), name: App.song.name + ' copy' })),
        h('button', { onclick: e => { if (!confirming) { confirming = true; e.target.textContent = 'Really delete “' + App.song.name + '”?'; return; } this.close(); Sync.remove(); } }, 'Delete song')),
      h('h3', null, 'Import'),
      h('div', { class: 'row2' }, item('Open MIDI or song file', () => Files.open())),
      h('h3', null, 'Export for the game'),
      h('div', { class: 'row2' },
        item('Song as WAV', () => Files.wav('song')), item('Seamless loop WAV', () => Files.wav('loop'), 'The tail wraps round to the start, with loop points set'),
        item('Current pattern as loop', () => Files.wav('pattern')), item('Stems (one loop per instrument)', () => Files.wav('stems'), 'For music that adds layers as the fight heats up'),
        item('MIDI file', () => Files.midi()), item('Sheet music (MusicXML)', () => Files.exportMusicXML()), item('Song file (.json)', () => Files.json()))));
    document.body.append(this.el);
  },
};

const Channels = {
  mount(el) { this.list = h('div', { class: 'chlist' }); el.append(h('button', { class: 'primary', onclick: () => Browser.open() }, '+ Add instrument'), this.list); },
  render() {
    this.list.replaceChildren(...App.song.channels.map(c => h('div', { class: 'ch' + (c.id === App.ch ? ' sel' : ''), style: '--c:' + c.color, onclick: () => selectChannel(c.id, true) },
      h('span', { class: 'name', title: Instruments.label(c.inst) }, c.name),
      h('button', { class: c.mute ? 'on' : '', title: 'Mute', onclick: e => { e.stopPropagation(); edit(() => c.mute = !c.mute, 'mix'); } }, 'M'),
      h('button', { class: c.solo ? 'on' : '', title: 'Solo', onclick: e => { e.stopPropagation(); edit(() => c.solo = !c.solo, 'mix'); } }, 'S'))));
  },
};
function selectChannel(id, play) {
  if (App.ch !== id) { App.ch = id; App.sel.clear(); Roll.fit = true; Mixer.sel = id; }
  const c = curChannel();
  Instruments.load(c.inst);
  changed('select');
}

const Browser = {
  open(replace) {
    const list = h('div', { class: 'insts' });
    const filter = h('input', { placeholder: 'Search instruments…', oninput: () => fill(filter.value.toLowerCase()) });
    const close = () => box.remove();
    const fill = q => {
      const fams = new Map();
      for (const i of Instruments.list()) if (!q || (i.name + ' ' + i.family).toLowerCase().includes(q)) { if (!fams.has(i.family)) fams.set(i.family, []); fams.get(i.family).push(i); }
      list.replaceChildren(...[...fams].map(([fam, items]) => h('div', null, h('h4', null, fam), items.map(i => h('div', { class: 'inst' },
        h('button', { class: 'try', title: 'Hear it', onclick: () => tryOut(i.id) }, '▶'),
        h('button', { class: 'pick', onclick: () => { close(); replace ? this.swap(replace, i.id) : this.add(i.id); } }, i.name))))));
    };
    const box = h('div', { class: 'modal', onpointerdown: e => e.target === box && close() }, h('div', { class: 'menu wide' }, h('h3', null, replace ? 'Change instrument' : 'Add an instrument'), filter, list));
    document.body.append(box); fill('');
  },
  add(inst) {
    edit(() => { let name = Instruments.label(inst), n = 2; while (App.song.channels.some(c => c.name === name)) name = Instruments.label(inst) + ' ' + n++; const c = newChannel(inst, name); App.song.channels.push(c); App.ch = c.id; }, 'channels');
    Roll.fit = true; Instruments.load(inst); changed('select');
  },
  swap(ch, inst) { edit(() => { if (ch.name === Instruments.label(ch.inst)) ch.name = Instruments.label(inst); ch.inst = inst; ch.synth = {}; }, 'channels'); Instruments.load(inst); Roll.fit = true; changed('select'); },
};
async function tryOut(inst) {
  Engine.ensure(); await Instruments.load(inst);
  const ctx = Engine.ctx, out = Engine.graph.master, ch = { inst, synth: {} }, t = ctx.currentTime + 0.02;
  if (Instruments.isDrum(inst)) { const pads = Object.keys(Instruments.pads(inst)).map(Number); [pads[0], pads[Math.min(2, pads.length - 1)], pads[0], pads[Math.min(5, pads.length - 1)]].forEach((p, i) => Instruments.play(ctx, out, ch, p, 100, t + i * 0.25, 0.25)); return; }
  const [lo, hi] = Instruments.range(inst);
  let base = /bass|tuba|cello|bassoon|trombone|timpani/.test(inst) ? 43 : /piccolo|glock|xylo/.test(inst) ? 84 : 60;
  base = clamp(base, lo + 5, hi - 12);
  [0, 3, 7].forEach((iv, i) => Instruments.play(ctx, out, ch, base + iv, 100, t + i * 0.28, i === 2 ? 1.2 : 0.3));
}

// Step sequencer: one row per instrument, a button per 16th note.
const Steps = {
  mount(el) {
    this.grid = h('div', { class: 'steps' }); this.padSel = {};
    el.append(h('div', { class: 'subbar' }, h('b', null, 'Step sequencer'), h('span', { class: 'hint' }, 'Click squares to place hits (drag to paint). Drums show one row per sound; other instruments open in the piano roll.')), h('div', { class: 'stepwrap' }, this.grid));
    addEventListener('pointerup', () => { if (this.paint) { this.paint = null; changed('commit'); } });
  },
  rows() {
    const out = [], pat = curPattern();
    for (const c of App.song.channels) {
      if (!Instruments.isDrum(c.inst)) { out.push({ c, melodic: true }); continue; }
      const pads = Instruments.pads(c.inst), used = new Set((pat.notes[c.id] || []).map(n => n[2]));
      let list = Object.keys(pads).map(Number);
      if (c.id !== App.ch) { const base = list.filter(p => [36, 38, 42].includes(p)); list = list.filter(p => used.has(p) || base.includes(p)); if (!list.length) list = Object.keys(pads).map(Number).slice(0, 3); }
      for (const p of list) out.push({ c, pitch: p, label: pads[p] });
    }
    return out;
  },
  render() {
    if (!this.grid.offsetParent) return;
    const pat = curPattern(), total = Math.round(pat.bars * beatsPerBar() * 4), perBeat = Math.round(16 / App.song.sig[1]), perBar = Math.round(beatsPerBar() * 4);
    let last = null;
    this.grid.replaceChildren(...this.rows().map(r => {
      const head = h('button', { class: 'rowname', style: '--c:' + r.c.color, title: r.c.name, onclick: () => { selectChannel(r.c.id); if (r.melodic) showTab('roll'); else Engine.audition(r.c.id, r.pitch); } },
        r.melodic ? r.c.name : r.label);
      const first = last !== r.c.id; last = r.c.id;
      const ns = pat.notes[r.c.id] || [];
      let cells;
      if (r.melodic) {
        const ps = ns.map(n => n[2]), lo = Math.min(...ps, 60), hi = Math.max(...ps, 72);
        cells = [h('div', { class: 'mini', style: `width:${total * 24}px`, onclick: () => { selectChannel(r.c.id); showTab('roll'); } },
          ns.map(n => h('i', { style: `left:${n[0] * 96}px;width:${Math.max(3, n[1] * 96 - 2)}px;bottom:${(n[2] - lo) / (hi - lo || 1) * 18 + 2}px;background:${r.c.color}` })), ns.length ? null : h('span', null, 'empty: click to write in the piano roll'))];
      } else {
        const on = new Set(ns.filter(n => n[2] === r.pitch).map(n => Math.floor(n[0] * 4 + 1e-6)));
        cells = Array.from({ length: total }, (_, i) => h('button', { class: 'step' + (on.has(i) ? ' on' : '') + (Math.floor(i / perBeat) % 2 ? ' alt' : '') + (i % perBar === 0 ? ' bar' : ''), style: '--c:' + r.c.color, 'data-i': i,
          onpointerdown: e => { e.preventDefault(); checkpoint(); this.paint = { on: !e.currentTarget.classList.contains('on') }; this.set(r, i, e.currentTarget); },
          onpointerenter: e => { if (this.paint && e.buttons) this.set(r, i, e.currentTarget); } }));
      }
      return h('div', { class: 'srow' + (first ? ' first' : '') }, head, cells);
    }), App.song.channels.length ? '' : h('p', { class: 'hint' }, 'Add an instrument to start.'));
  },
  set(r, i, el) {
    const pat = curPattern(), ns = notesOf(pat, r.c.id), at = i / 4;
    const has = ns.filter(n => n[2] === r.pitch && n[0] >= at - 1e-6 && n[0] < at + 0.25 - 1e-6);
    if (this.paint.on && !has.length) { ns.push([at, 0.25, r.pitch, i % 4 === 0 ? 110 : 90]); if (!Engine.playing) Engine.audition(r.c.id, r.pitch); }
    if (!this.paint.on && has.length) pat.notes[r.c.id] = ns.filter(n => !has.includes(n));
    el.classList.toggle('on', this.paint.on); Engine.dirty = true; App.dirtySteps = true; Sync.touch();
  },
  playhead() {
    if (!this.grid.offsetParent) return;
    const i = Engine.playing && Engine.mode === 'pattern' ? Math.floor(Engine.position() * 4) : -1;
    if (i === this._i) return; this._i = i;
    this.grid.querySelectorAll('.step.now').forEach(e => e.classList.remove('now'));
    if (i >= 0) this.grid.querySelectorAll(`.step[data-i="${i}"]`).forEach(e => e.classList.add('now'));
  },
};

// The selected instrument's sound.
const Sound = {
  mount(el) { this.el = h('div', { class: 'sound' }); el.append(this.el); },
  render() {
    const c = curChannel();
    if (!c) return this.el.replaceChildren(h('p', { class: 'hint' }, 'Add an instrument first.'));
    const [type, id] = c.inst.split(':');
    const colors = h('div', { class: 'swatches' }, COLORS.map(col => h('button', { style: 'background:' + col, class: col === c.color ? 'on' : '', onclick: () => { edit(() => c.color = col, 'channels'); } })));
    const head = [h('h3', null, c.name), h('p', null, Instruments.label(c.inst)),
      h('div', { class: 'row2' }, h('button', { class: 'primary', onclick: () => Browser.open(c) }, 'Change instrument'), h('button', { onclick: () => tryOut(c.inst) }, 'Hear it'),
        h('button', { onclick: () => ask('Name', c.name, v => edit(() => c.name = v, 'channels')) }, 'Rename'),
        h('button', { onclick: () => edit(() => { const d = JSON.parse(JSON.stringify(c)); d.id = uid(); d.name += ' copy'; App.song.channels.push(d); for (const p of App.song.patterns) if (p.notes[c.id]) p.notes[d.id] = JSON.parse(JSON.stringify(p.notes[c.id])); App.ch = d.id; }, 'channels') }, 'Duplicate'),
        h('button', { onclick: () => { edit(() => { App.song.channels = App.song.channels.filter(x => x !== c); for (const p of App.song.patterns) delete p.notes[c.id]; App.song.auto = App.song.auto.filter(a => a.ch !== c.id); fixSelection(); }, 'channels'); toast('Instrument removed (Undo brings it back)'); } }, 'Remove')),
      colors];
    const fmt = v => v >= 100 ? v.toFixed(0) : v.toFixed(2);
    const knob = (k, label, min, max, def) => Mixer.slider(label, min, max, c.synth[k] ?? def, v => c.synth[k] = v, fmt);
    let body = [];
    if (type === 'synth') {
      const p = { ...SYNTH_DEFAULT, ...SYNTHS[id]?.[2], ...c.synth };
      const wave = (k, label) => h('label', { class: 'row' }, h('span', null, label), h('select', { onchange: e => edit(() => c.synth[k] = e.target.value, 'mix') }, ['sine', 'triangle', 'sawtooth', 'square', 'pulse25', 'organ'].map(w => h('option', { value: w, selected: p[k] === w }, w))));
      const g = (title, ...kids) => h('fieldset', null, h('legend', null, title), kids);
      body = [h('div', { class: 'knobs' },
        g('Oscillators', wave('o1', 'Wave 1'), wave('o2', 'Wave 2'), knob('mix', 'Blend', 0, 1, p.mix), knob('det', 'Detune', 0, 50, p.det), knob('oct2', 'Wave 2 octave', -2, 2, p.oct2), knob('uni', 'Unison voices', 1, 7, p.uni), knob('spread', 'Unison spread', 0, 60, p.spread), knob('sub', 'Sub', 0, 1, p.sub), knob('noise', 'Noise', 0, 1, p.noise), knob('fm', 'FM amount', 0, 8, p.fm), knob('fmRatio', 'FM ratio', 0.5, 12, p.fmRatio)),
        g('Filter', knob('cutoff', 'Cutoff Hz', 40, 12000, p.cutoff), knob('res', 'Resonance', 0.1, 20, p.res), knob('env', 'Envelope Hz', 0, 9000, p.env), knob('fa', 'Env attack', 0, 4, p.fa), knob('fd', 'Env decay', 0.01, 3, p.fd), knob('fs', 'Env sustain', 0, 1, p.fs), knob('drive', 'Drive', 0, 1, p.drive)),
        g('Volume shape', knob('a', 'Attack', 0, 4, p.a), knob('d', 'Decay', 0.01, 4, p.d), knob('s', 'Sustain', 0, 1, p.s), knob('r', 'Release', 0.01, 4, p.r), knob('gain', 'Level', 0, 1, p.gain)),
        g('Movement', knob('lfoRate', 'LFO speed', 0.05, 20, p.lfoRate), knob('lfoPitch', 'Vibrato', 0, 100, p.lfoPitch), knob('lfoCut', 'Filter wobble', 0, 3000, p.lfoCut), knob('penv', 'Pitch sweep', -48, 48, p.penv), knob('pdec', 'Sweep time', 0.01, 4, p.pdec))),
        h('button', { onclick: () => edit(() => c.synth = {}, 'channels') }, 'Reset to the preset')];
    } else if (type === 'sample') {
      const loop = SAMPLE_INDEX.melodic[id]?.zones.some(z => z.length > 3);
      body = [h('fieldset', null, h('legend', null, 'Shape'), knob('a', 'Attack s', 0, 2, loop ? 0.02 : 0.002), knob('r', 'Release s', 0.02, 4, loop ? 0.25 : 0.12)),
        h('p', { class: 'hint' }, 'Recorded instrument. Use spiccato, staccato, pizzicato and tremolo versions for other playing styles.')];
    } else {
      body = [h('div', { class: 'pads' }, Object.entries(Instruments.pads(c.inst)).map(([p, n]) => h('button', { onpointerdown: () => Engine.audition(c.id, +p) }, n)))];
    }
    this.el.replaceChildren(...head, ...body);
  },
};

const Help = `<div class="help"><h3>How it fits together</h3>
<p>An <b>instrument</b> makes sound. A <b>pattern</b> is a few bars of notes for any number of instruments. The <b>Song</b> tab lays patterns out in order. Build a loop in a pattern first, then arrange.</p>
<h3>Mouse in the piano roll</h3><ul><li>Click empty space to add a note; drag while adding to set its length</li><li>Drag a note to move it, drag either end to resize it</li><li>Right-click (or right-drag) to erase; double-click also erases</li><li>Shift+drag to box select; Ctrl+drag a note to copy it</li><li>Wheel scrolls, Shift+wheel scrolls sideways, Ctrl+wheel zooms time, Alt+wheel zooms pitch, middle-drag pans</li><li>Hold Alt while dragging to ignore the grid</li></ul>
<h3>Keys</h3><ul><li>Space play/pause · Ctrl+Z undo · Ctrl+Y redo</li><li>Ctrl+A, C, V, D, X: select all, copy, paste, duplicate, cut · Delete removes · arrows move notes (Shift+up/down for octaves)</li><li>Z to M and Q to P play the selected instrument like a piano; [ and ] change octave</li></ul>
<h3>MIDI keyboard</h3><p>Press <button id="midiBtn">Connect MIDI keyboard</button>. The claude.ai viewer may block it; the web link ending in <code>/composer/</code> allows it.</p>
<h3>For the game</h3><p>Export a <b>seamless loop WAV</b> for background music: in Godot, select the file, and the loop points come in with it. <b>Stems</b> give one loop per instrument, so the game can fade layers in during fights.</p>
<h3>Sounds</h3><p>Orchestra, piano, organ and acoustic drums: VSCO 2 Community Edition (public domain, CC0). Synths and drum machines are generated by this tool. Notation drawn with VexFlow (MIT).</p></div>`;
