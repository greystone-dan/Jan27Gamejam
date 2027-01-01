'use strict';
const Roll = {
  pxBeat: 96, rowH: 18, sx: 0, sy: null, snap: 0.25, len: 0.5, tool: 'draw', ghost: true, scaleShow: true, stepEntry: false, cursor: 0,
  KEY: 60, RULER: 20, VEL: 76, canvas: null, drag: null, clip: [],
  notes() { return notesOf(curPattern(), App.ch); },
  mount(host) {
    const sel = (opts, val, fn, title) => h('select', { title, onchange: e => { fn(e.target.value); this.draw(); e.target.blur(); } }, opts.map(([v, l]) => h('option', { value: v, selected: String(v) === String(val) }, l)));
    const tgl = (label, get, set, title) => { const b = h('button', { class: get() ? 'on' : '', title, onclick: () => { set(!get()); b.classList.toggle('on', get()); this.draw(); } }, label); return b; };
    this.toolButtons = ['draw', 'select'].map(t => h('button', { class: this.tool === t ? 'on' : '', onclick: () => { this.tool = t; this.toolButtons.forEach(b => b.classList.toggle('on', b.textContent.toLowerCase() === t)); } }, t === 'draw' ? 'Draw' : 'Select'));
    this.title = h('b');
    const bar = h('div', { class: 'subbar' }, this.title, this.toolButtons,
      h('label', null, 'Snap ', sel([[1, '1/4'], [0.5, '1/8'], [0.25, '1/16'], [0.125, '1/32'], [1 / 3, '1/8 triplet'], [1 / 6, '1/16 triplet'], [0, 'off']], this.snap, v => this.snap = +v, 'Grid snap')),
      h('button', { title: 'Snap selected (or all) notes to the grid (Alt+Q)', onclick: () => this.quantize() }, 'Quantize'),
      h('button', { title: 'Small random timing and loudness changes', onclick: () => this.humanize() }, 'Humanize'),
      h('button', { title: 'Copy the selection after itself (Ctrl+D)', onclick: () => this.duplicate() }, 'Duplicate'),
      h('button', { title: 'Down an octave (Shift+Down)', onclick: () => this.nudge(0, -12) }, 'Oct −'),
      h('button', { title: 'Up an octave (Shift+Up)', onclick: () => this.nudge(0, 12) }, 'Oct +'),
      sel([['', 'Chord stamp…'], ['', 'single note'], ['0,4,7', 'major'], ['0,3,7', 'minor'], ['0,3,6', 'diminished'], ['0,5,7', 'sus4'], ['0,7,12', 'power'], ['0,4,7,11', 'maj7'], ['0,3,7,10', 'min7'], ['0,4,7,10', 'dom7'], ['0,12', 'octave']], '', v => this.chord = v ? v.split(',').map(Number) : null, 'Draw whole chords'),
      tgl('Ghost notes', () => this.ghost, v => this.ghost = v, 'Show other instruments faintly'),
      tgl('Scale', () => this.scaleShow, v => this.scaleShow = v, 'Shade the notes outside the song key'),
      tgl('Step entry', () => this.stepEntry, v => this.stepEntry = v, 'While stopped, keys you play are written at the cursor'),
      h('span', { class: 'hint' }, 'Click to add · drag to move · drag an end to resize · right-click to erase · Shift+drag to box select'));
    this.canvas = h('canvas', { class: 'grid' });
    host.append(bar, h('div', { class: 'canvaswrap' }, this.canvas));
    const c = this.canvas;
    c.addEventListener('pointerdown', e => this.down(e));
    c.addEventListener('pointermove', e => this.move(e));
    c.addEventListener('pointerup', e => this.up(e));
    c.addEventListener('pointercancel', e => this.up(e));
    c.addEventListener('contextmenu', e => e.preventDefault());
    c.addEventListener('dblclick', e => { const n = this.hit(this.pos(e)); if (n && this.dblTarget === n.note) this.erase([n.note]); });
    c.addEventListener('wheel', e => this.wheel(e), { passive: false });
  },
  pos(e) { const r = this.canvas.getBoundingClientRect(); return { x: e.clientX - r.left, y: e.clientY - r.top }; },
  get W() { return this.canvas.clientWidth; }, get H() { return this.canvas.clientHeight; },
  beatAt(x) { return (x - this.KEY + this.sx) / this.pxBeat; },
  xAt(b) { return this.KEY + b * this.pxBeat - this.sx; },
  pitchAt(y) { return 127 - Math.floor((y - this.RULER + this.sy) / this.rowH); },
  yAt(p) { return this.RULER + (127 - p) * this.rowH - this.sy; },
  snapDown(b) { return this.snap ? Math.floor(b / this.snap + 1e-6) * this.snap : b; },
  snapNear(b) { return this.snap ? Math.round(b / this.snap) * this.snap : b; },
  patBeats() { return curPattern().bars * beatsPerBar(); },
  clampScroll() {
    this.sy = clamp(this.sy, 0, Math.max(0, 128 * this.rowH - (this.H - this.RULER - this.VEL)));
    this.sx = clamp(this.sx, 0, Math.max(0, this.patBeats() * this.pxBeat - (this.W - this.KEY) + 200));
  },
  // centre the view on this channel's notes (or its playable range)
  focus() {
    this.fit = false;
    const ch = curChannel(); if (!ch) return;
    const ns = this.notes(), pads = Instruments.pads(ch.inst);
    let mid;
    if (ns.length) mid = ns.reduce((s, n) => s + n[2], 0) / ns.length;
    else if (pads) { const k = Object.keys(pads).map(Number); mid = (Math.min(...k) + Math.max(...k)) / 2; }
    else { const [lo, hi] = Instruments.range(ch.inst); mid = clamp(66, lo + 8, hi - 8); }
    this.sy = (127 - mid) * this.rowH - (this.H - this.RULER - this.VEL) / 2;
    this.sx = 0;
  },
  hit(p) {
    if (p.x < this.KEY || p.y < this.RULER || p.y > this.H - this.VEL) return null;
    const beat = this.beatAt(p.x), pitch = this.pitchAt(p.y), ns = this.notes(), drum = Instruments.isDrum(curChannel().inst);
    for (let i = ns.length - 1; i >= 0; i--) {
      const n = ns[i]; if (n[2] !== pitch || beat < n[0] - 2 / this.pxBeat || beat > n[0] + n[1] + 2 / this.pxBeat) continue;
      const w = n[1] * this.pxBeat, edge = Math.min(8, w / 3), dx = (beat - n[0]) * this.pxBeat;
      return { note: n, part: drum ? 'body' : dx > w - edge ? 'right' : dx < edge ? 'left' : 'body' };
    }
    return null;
  },
  down(e) {
    if (!App.ch) return;
    this.canvas.setPointerCapture(e.pointerId);
    document.activeElement?.blur();
    const p = this.pos(e), beat = this.beatAt(p.x), pitch = clamp(this.pitchAt(p.y), 0, 127);
    if (p.y < this.RULER) { this.cursor = Math.max(0, this.snapNear(beat)); if (!Engine.playing && Engine.mode === 'pattern') Engine.startBeat = this.cursor; this.drag = { type: 'ruler' }; return this.draw(); }
    if (p.x < this.KEY) { if (p.y < this.H - this.VEL) { this.drag = { type: 'keys', voice: Engine.audition(App.ch, pitch, 100, 4), pitch }; } return; }
    if (p.y > this.H - this.VEL) { checkpoint(); this.drag = { type: 'vel' }; return this.setVel(p); }
    const hit = this.hit(p);
    this.dblTarget = hit?.note;
    if (e.button === 2) { checkpoint(); this.drag = { type: 'erase' }; if (hit) this.erase([hit.note], true); return; }
    if (e.button === 1) { this.drag = { type: 'pan', x: p.x, y: p.y, sx: this.sx, sy: this.sy }; return; }
    if (!hit && (this.tool === 'select' || e.shiftKey)) {
      if (!e.ctrlKey) App.sel.clear();
      this.drag = { type: 'box', x: p.x, y: p.y, x2: p.x, y2: p.y, base: new Set(App.sel) };
      return this.draw();
    }
    checkpoint();
    if (hit) {
      if (e.shiftKey) { App.sel.has(hit.note) ? App.sel.delete(hit.note) : App.sel.add(hit.note); return this.draw(); }
      if (!App.sel.has(hit.note)) { App.sel.clear(); App.sel.add(hit.note); }
      if (e.ctrlKey || e.metaKey) {
        const copies = [...App.sel].map(n => n.slice()), main = copies[[...App.sel].indexOf(hit.note)];
        this.notes().push(...copies); App.sel = new Set(copies); hit.note = main;
      }
      this.len = hit.note[1];
      this.drag = { type: hit.part, beat, pitch, main: hit.note, orig: new Map([...App.sel].map(n => [n, n.slice()])), moved: false };
      Engine.audition(App.ch, hit.note[2], hit.note[3], 0.3);
    } else {
      if (beat >= this.patBeats()) this.growTo(beat + this.len);
      const start = Math.max(0, this.snapDown(beat));
      const drum = Instruments.isDrum(curChannel().inst), len = drum ? 0.25 : this.len;
      const made = (this.chord && !drum ? this.chord : [0]).map(i => [start, len, clamp(pitch + i, 0, 127), 96]);
      this.notes().push(...made); App.sel = new Set(made);
      this.drag = { type: drum ? 'body' : 'new', beat, pitch, main: made[0], orig: new Map(made.map(n => [n, n.slice()])), moved: false };
      made.forEach(n => Engine.audition(App.ch, n[2], 96, 0.3));
      changed('notes');
    }
    this.draw();
  },
  move(e) {
    const p = this.pos(e), d = this.drag;
    if (!d) {
      const hit = this.hit(p);
      this.canvas.style.cursor = !hit ? 'crosshair' : hit.part === 'body' ? 'move' : 'ew-resize';
      return;
    }
    if (d.type === 'pan') { this.sx = d.sx - (p.x - d.x); this.sy = d.sy - (p.y - d.y); this.clampScroll(); return this.draw(); }
    if (d.type === 'vel') return this.setVel(p);
    if (d.type === 'erase') { const hit = this.hit(p); if (hit) this.erase([hit.note], true); return; }
    if (d.type === 'ruler') { this.cursor = Math.max(0, this.snapNear(this.beatAt(p.x))); if (Engine.mode === 'pattern' && !Engine.playing) Engine.startBeat = this.cursor; return this.draw(); }
    if (d.type === 'keys') { const pitch = clamp(this.pitchAt(p.y), 0, 127); if (pitch !== d.pitch) { d.voice?.stop(Engine.ctx.currentTime); d.pitch = pitch; d.voice = Engine.audition(App.ch, pitch, 100, 4); } return; }
    if (d.type === 'box') {
      d.x2 = p.x; d.y2 = p.y;
      const b1 = this.beatAt(Math.min(d.x, p.x)), b2 = this.beatAt(Math.max(d.x, p.x)), hi = this.pitchAt(Math.min(d.y, p.y)), lo = this.pitchAt(Math.max(d.y, p.y));
      App.sel = new Set([...d.base, ...this.notes().filter(n => n[0] < b2 && n[0] + n[1] > b1 && n[2] <= hi && n[2] >= lo)]);
      return this.draw();
    }
    // edge scroll while dragging notes
    if (p.x > this.W - 20) this.sx += 12; if (p.x < this.KEY + 10) this.sx -= 12;
    if (p.y < this.RULER + 10) this.sy -= 8; if (p.y > this.H - this.VEL - 10) this.sy += 8;
    this.clampScroll();
    let db = this.beatAt(p.x) - d.beat; const dp = this.pitchAt(p.y) - d.pitch, orig = d.orig, main = orig.get(d.main);
    const min = this.snap || 0.0625, alt = e.altKey, near = b => alt ? b : this.snapNear(b);
    if (d.type === 'body') {
      let ds = near(main[0] + db) - main[0];
      ds = Math.max(ds, -Math.min(...[...orig.values()].map(o => o[0])));
      const dp2 = clamp(dp, -Math.min(...[...orig.values()].map(o => o[2])), 127 - Math.max(...[...orig.values()].map(o => o[2])));
      if (main[2] + dp2 !== d.main[2]) Engine.audition(App.ch, main[2] + dp2, main[3], 0.2);
      for (const [n, o] of orig) { n[0] = o[0] + ds; n[2] = o[2] + dp2; }
    } else if (d.type === 'right' || d.type === 'new') {
      if (d.type === 'new' && Math.abs(this.beatAt(p.x) - d.beat) * this.pxBeat < 6) return;
      let end = main[0] + main[1] + db;
      if (d.type === 'new') end = this.beatAt(p.x);
      const dl = (alt ? end : d.type === 'new' && this.snap ? Math.ceil(end / this.snap) * this.snap : this.snapNear(end)) - (main[0] + main[1]);
      for (const [n, o] of orig) n[1] = Math.max(min, o[1] + dl);
      this.len = d.main[1];
    } else {
      const ds = near(main[0] + db) - main[0];
      for (const [n, o] of orig) { const s = clamp(o[0] + ds, 0, o[0] + o[1] - min); n[0] = s; n[1] = o[0] + o[1] - s; }
    }
    d.moved = true;
    const end = Math.max(...[...orig.keys()].map(n => n[0] + n[1]));
    if (end > this.patBeats()) this.growTo(end);
    changed('notes');
  },
  up() {
    const d = this.drag; this.drag = null;
    if (!d) return;
    if (d.type === 'keys') d.voice?.stop(Engine.ctx.currentTime);
    this.draw(); changed('commit');
  },
  growTo(beat) {
    const p = curPattern(), bars = Math.ceil(beat / beatsPerBar() - 1e-6);
    if (bars <= p.bars) return;
    for (const c of App.song.arrangement) if (c.pat === p.id && c.bars === p.bars) c.bars = bars;
    p.bars = bars; changed('patterns');
  },
  setVel(p) {
    const beat = this.beatAt(p.x), v = clamp(Math.round((this.H - 6 - p.y) / (this.VEL - 14) * 127), 1, 127);
    const near = this.notes().filter(n => Math.abs(n[0] - beat) * this.pxBeat < 7), sel = near.filter(n => App.sel.has(n));
    const list = sel.length ? [...App.sel] : near;
    for (const n of list) n[3] = v;
    changed('notes'); this.draw();
  },
  erase(list, noCheckpoint) {
    if (!noCheckpoint) checkpoint();
    const p = curPattern(), gone = new Set(list);
    p.notes[App.ch] = this.notes().filter(n => !gone.has(n));
    list.forEach(n => App.sel.delete(n));
    changed('notes'); this.draw();
  },
  targets() { return App.sel.size ? [...App.sel] : this.notes(); },
  quantize() { if (!this.snap) return toast('Pick a snap value first'); edit(() => this.targets().forEach(n => { n[0] = this.snapNear(n[0]); n[1] = Math.max(this.snap, this.snapNear(n[1])); }), 'notes'); },
  humanize() { edit(() => this.targets().forEach(n => { n[0] = Math.max(0, n[0] + (Math.random() - 0.5) * 0.04); n[3] = clamp(Math.round(n[3] + (Math.random() - 0.5) * 18), 1, 127); }), 'notes'); },
  nudge(db, dp) { if (!App.ch) return; edit(() => this.targets().forEach(n => { n[0] = Math.max(0, n[0] + db); n[2] = clamp(n[2] + dp, 0, 127); }), 'notes'); },
  copy() { const s = this.targets(); if (!s.length) return; const t = Math.min(...s.map(n => n[0])); this.clip = s.map(n => [n[0] - t, n[1], n[2], n[3]]); toast(s.length + ' notes copied'); },
  paste() {
    if (!this.clip.length || !App.ch) return;
    const at = this.cursor;
    edit(() => { const made = this.clip.map(n => [n[0] + at, n[1], n[2], n[3]]); this.notes().push(...made); App.sel = new Set(made); this.growTo(Math.max(...made.map(n => n[0] + n[1]))); }, 'notes');
  },
  duplicate() {
    const s = this.targets(); if (!s.length) return;
    const a = Math.min(...s.map(n => n[0])), b = Math.max(...s.map(n => n[0] + n[1]));
    const span = Math.max(1, Math.ceil((b - a) - 1e-6));
    edit(() => { const made = s.map(n => [n[0] + span, n[1], n[2], n[3]]); this.notes().push(...made); App.sel = new Set(made); this.growTo(b + span); }, 'notes');
  },
  wheel(e) {
    e.preventDefault();
    const p = this.pos(e);
    if (e.ctrlKey || e.metaKey) { const b = this.beatAt(p.x); this.pxBeat = clamp(this.pxBeat * Math.exp(-e.deltaY / 300), 12, 600); this.sx = b * this.pxBeat - (p.x - this.KEY); }
    else if (e.altKey) { const q = (p.y - this.RULER + this.sy) / this.rowH; this.rowH = clamp(this.rowH * Math.exp(-e.deltaY / 500), 8, 36); this.sy = q * this.rowH - (p.y - this.RULER); }
    else if (e.shiftKey) this.sx += e.deltaY || e.deltaX;
    else { this.sy += e.deltaY; this.sx += e.deltaX; }
    this.clampScroll(); this.draw();
  },
  draw() {
    const c = this.canvas; if (!c || !c.offsetParent) return;
    const dpr = devicePixelRatio || 1, W = this.W, H = this.H;
    if (c.width !== Math.round(W * dpr) || c.height !== Math.round(H * dpr)) { c.width = W * dpr; c.height = H * dpr; }
    const g = c.getContext('2d'); g.setTransform(dpr, 0, 0, dpr, 0, 0);
    const ch = curChannel(), pat = curPattern(); if (!ch) { g.clearRect(0, 0, W, H); g.fillStyle = '#8b93a1'; g.fillText('Add an instrument first', 20, 30); return; }
    if (this.sy === null || this.fit) this.focus();
    this.title.textContent = ch.name + ' · ' + pat.name;
    this.clampScroll();
    const gridBottom = H - this.VEL, key = App.song.key, scale = SCALES[key.scale] || SCALES.chromatic, pads = Instruments.pads(ch.inst), [lo, hi] = Instruments.range(ch.inst);
    g.fillStyle = '#1b1e25'; g.fillRect(0, 0, W, H);
    for (let p = this.pitchAt(this.RULER); p >= this.pitchAt(gridBottom) - 1; p--) {
      if (p < 0 || p > 127) continue;
      const y = this.yAt(p), inScale = scale.includes((p - key.root + 120) % 12), black = [1, 3, 6, 8, 10].includes(p % 12);
      g.fillStyle = pads ? (pads[p] ? '#262a33' : '#1a1d23') : p < lo || p > hi ? '#191b20' : (this.scaleShow ? !inScale : black) ? '#20232b' : '#282c36';
      g.fillRect(this.KEY, y, W, this.rowH - 1);
      if (!pads && p % 12 === 0) { g.fillStyle = '#3d4352'; g.fillRect(this.KEY, y + this.rowH - 1, W, 1); }
    }
    const bpb = beatsPerBar(), step = this.pxBeat >= 60 ? 0.25 : this.pxBeat >= 28 ? 0.5 : 1;
    for (let b = Math.floor(this.beatAt(this.KEY) / step) * step; this.xAt(b) < W; b += step) {
      if (b < 0) continue;
      const bar = Math.abs(b / bpb - Math.round(b / bpb)) < 1e-6, beat = Math.abs(b - Math.round(b)) < 1e-6;
      g.fillStyle = bar ? '#6a7285' : beat ? '#41475a' : '#2f3440'; g.fillRect(Math.round(this.xAt(b)), this.RULER, 1, H);
    }
    const drawNote = (n, color, alpha, selected) => {
      const x = this.xAt(n[0]), y = this.yAt(n[2]), w = Math.max(3, n[1] * this.pxBeat - 1);
      if (x > W || x + w < this.KEY || y > gridBottom || y < this.RULER - this.rowH) return;
      g.globalAlpha = alpha; g.fillStyle = selected ? '#fff2cc' : color; g.fillRect(x, y + 1, w, this.rowH - 3);
      g.globalAlpha = 1;
      if (alpha > 0.5) {
        g.strokeStyle = selected ? '#ffb000' : '#0008'; g.strokeRect(x + 0.5, y + 1.5, w - 1, this.rowH - 4);
        if (w > 30 && this.rowH > 11) { g.fillStyle = '#16181d'; g.font = '10px system-ui'; g.fillText(pads ? '' : noteName(n[2]), x + 4, y + this.rowH - 5); }
      }
    };
    g.save(); g.beginPath(); g.rect(this.KEY, this.RULER, W, gridBottom - this.RULER); g.clip();
    if (this.ghost && !pads) for (const o of App.song.channels) if (o.id !== ch.id && !Instruments.isDrum(o.inst)) for (const n of pat.notes[o.id] || []) drawNote(n, o.color, 0.18, false);
    for (const n of this.notes()) drawNote(n, ch.color, 0.55 + n[3] / 127 * 0.45, App.sel.has(n));
    if (this.drag?.type === 'box') { const d = this.drag; g.strokeStyle = '#ffb000'; g.fillStyle = '#ffb00022'; g.fillRect(d.x, d.y, d.x2 - d.x, d.y2 - d.y); g.strokeRect(d.x, d.y, d.x2 - d.x, d.y2 - d.y); }
    g.restore();
    // pattern end shade
    const ex = this.xAt(this.patBeats()); if (ex < W) { g.fillStyle = '#0006'; g.fillRect(Math.max(this.KEY, ex), this.RULER, W, H); }
    // velocity lane
    g.fillStyle = '#15171c'; g.fillRect(this.KEY, gridBottom, W, this.VEL); g.fillStyle = '#3d4352'; g.fillRect(0, gridBottom, W, 1);
    for (const n of this.notes()) { const x = this.xAt(n[0]); if (x < this.KEY || x > W) continue; const hh = n[3] / 127 * (this.VEL - 14); g.fillStyle = App.sel.has(n) ? '#ffb000' : ch.color; g.fillRect(x, H - 4 - hh, 3, hh); g.fillRect(x - 1, H - 5 - hh, 5, 4); }
    // keys
    g.fillStyle = '#15171c'; g.fillRect(0, this.RULER, this.KEY, H);
    g.font = '10px system-ui';
    for (let p = this.pitchAt(this.RULER); p >= this.pitchAt(gridBottom - 1); p--) {
      if (p < 0 || p > 127) continue;
      const y = this.yAt(p), black = [1, 3, 6, 8, 10].includes(p % 12);
      if (pads) { g.fillStyle = pads[p] ? '#30343f' : '#1a1d23'; g.fillRect(0, y, this.KEY - 1, this.rowH - 1); if (pads[p]) { g.fillStyle = '#d8dce6'; g.fillText(pads[p], 3, y + this.rowH - 5, this.KEY - 5); } }
      else { g.fillStyle = black ? '#2b2e37' : '#d8dce6'; g.fillRect(0, y, black ? this.KEY * 0.65 : this.KEY - 1, this.rowH - 1); if (p % 12 === 0) { g.fillStyle = '#222'; g.fillText(noteName(p), this.KEY - 26, y + this.rowH - 5); } }
    }
    g.fillStyle = '#15171c'; g.fillRect(0, gridBottom, this.KEY, this.VEL); g.fillStyle = '#8b93a1'; g.fillText('Loudness', 6, gridBottom + 16);
    // ruler
    g.fillStyle = '#121418'; g.fillRect(0, 0, W, this.RULER); g.fillStyle = '#8b93a1';
    for (let b = 0; b <= this.patBeats(); b += bpb) { const x = this.xAt(b); if (x >= this.KEY - 1 && x < W) g.fillText(String(b / bpb + 1), x + 3, 13); }
    const cx = this.xAt(this.cursor); if (cx >= this.KEY) { g.fillStyle = '#5fb3d9'; g.beginPath(); g.moveTo(cx - 5, 12); g.lineTo(cx + 5, 12); g.lineTo(cx, 20); g.fill(); }
    if (Engine.playing) {
      let at = Engine.position();
      if (Engine.mode === 'song') {
        const bpb2 = beatsPerBar(), clip = App.song.arrangement.find(c => c.pat === pat.id && at >= c.bar * bpb2 && at < (c.bar + c.bars) * bpb2);
        at = clip ? (at - clip.bar * bpb2) % this.patBeats() : null;
      }
      const x = at == null ? -1 : this.xAt(at); if (x >= this.KEY) { g.fillStyle = '#ffb000'; g.fillRect(x, 0, 2, H); }
    }
  },
};
