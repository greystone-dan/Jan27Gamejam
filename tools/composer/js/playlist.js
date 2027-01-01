'use strict';
const Playlist = {
  pxBar: 60, ROW: 30, RULER: 22, HEAD: 0, AUTO: 110, rows: 10, sx: 0, drag: null, autoCh: null, autoParam: 'vol',
  mount(host) {
    this.chSel = h('select', { onchange: e => { this.autoCh = e.target.value; this.draw(); } });
    const param = h('select', { onchange: e => { this.autoParam = e.target.value; this.draw(); } }, Object.entries(AUTO).map(([k, v]) => h('option', { value: k }, v.label)));
    this.canvas = h('canvas', { class: 'grid' });
    host.append(h('div', { class: 'subbar' }, h('b', null, 'Song timeline'),
      h('span', { class: 'hint' }, 'Click to place the current pattern · drag to move · drag the right end to repeat it · right-click to remove · double-click to open · drag on the bar numbers to set a loop'),
      h('button', { onclick: () => edit(() => App.song.loop = null, 'arrangement') }, 'Clear loop'),
      h('label', null, 'Automation ', this.chSel, ' ', param),
      h('button', { onclick: () => edit(() => App.song.auto = App.song.auto.filter(a => !(a.ch === this.autoCh && a.param === this.autoParam)), 'arrangement') }, 'Clear line')),
      h('div', { class: 'canvaswrap' }, this.canvas));
    const c = this.canvas;
    c.addEventListener('pointerdown', e => this.down(e));
    c.addEventListener('pointermove', e => this.move(e));
    c.addEventListener('pointerup', () => { if (this.drag) { this.drag = null; changed('arrangement'); } });
    c.addEventListener('contextmenu', e => e.preventDefault());
    c.addEventListener('dblclick', e => { const hit = this.hit(this.pos(e)); if (hit) { App.pat = hit.clip.pat; showTab('roll'); changed('select'); } });
    c.addEventListener('wheel', e => {
      e.preventDefault();
      if (e.ctrlKey || e.metaKey) this.pxBar = clamp(this.pxBar * Math.exp(-e.deltaY / 300), 12, 300);
      else this.sx = Math.max(0, this.sx + (e.deltaX || e.deltaY));
      this.draw();
    }, { passive: false });
  },
  pos(e) { const r = this.canvas.getBoundingClientRect(); return { x: e.clientX - r.left, y: e.clientY - r.top }; },
  barAt(x) { return (x + this.sx) / this.pxBar; },
  xAt(b) { return b * this.pxBar - this.sx; },
  autoTop() { return this.canvas.clientHeight - this.AUTO; },
  hit(p) {
    const row = Math.floor((p.y - this.RULER) / this.ROW), bar = this.barAt(p.x);
    const clip = [...App.song.arrangement].reverse().find(c => c.row === row && bar >= c.bar && bar < c.bar + c.bars);
    return clip && p.y < this.autoTop() ? { clip, right: this.xAt(clip.bar + clip.bars) - p.x < 9 } : null;
  },
  lane(create) {
    let a = App.song.auto.find(x => x.ch === this.autoCh && x.param === this.autoParam);
    if (!a && create) App.song.auto.push(a = { ch: this.autoCh, param: this.autoParam, pts: [] });
    return a;
  },
  autoPoint(p) {
    const d = AUTO[this.autoParam], top = this.autoTop() + 8, hgt = this.AUTO - 16;
    return [Math.max(0, Math.round(this.barAt(p.x) * beatsPerBar() * 4) / 4), d.min + clamp(1 - (p.y - top) / hgt, 0, 1) * (d.max - d.min)];
  },
  down(e) {
    this.canvas.setPointerCapture(e.pointerId);
    const p = this.pos(e), bpb = beatsPerBar();
    if (p.y < this.RULER) {
      const b = Math.floor(this.barAt(p.x));
      this.drag = { type: 'loop', from: b, moved: false };
      Engine.startBeat = b * bpb; return this.draw();
    }
    if (p.y > this.autoTop()) {
      if (!this.autoCh) return;
      checkpoint();
      const a = this.lane(true), d = AUTO[this.autoParam];
      const yOf = v => this.autoTop() + 8 + (1 - (v - d.min) / (d.max - d.min)) * (this.AUTO - 16);
      let pt = a.pts.find(q => Math.hypot(this.xAt(q[0] / bpb) - p.x, yOf(q[1]) - p.y) < 8);
      if (e.button === 2) { a.pts = a.pts.filter(q => q !== pt); if (!a.pts.length) App.song.auto = App.song.auto.filter(x => x !== a); return changed('arrangement'); }
      if (!pt) { pt = this.autoPoint(p); a.pts.push(pt); a.pts.sort((x, y) => x[0] - y[0]); }
      this.drag = { type: 'auto', pt, a }; return changed('arrangement');
    }
    const hit = this.hit(p);
    checkpoint();
    if (e.button === 2) { if (hit) { App.song.arrangement = App.song.arrangement.filter(c => c !== hit.clip); changed('arrangement'); } return; }
    if (hit) { this.drag = { type: hit.right ? 'size' : 'move', clip: hit.clip, off: this.barAt(p.x) - hit.clip.bar }; App.pat = hit.clip.pat; changed('select'); }
    else {
      const pat = curPattern(), clip = { id: uid(), pat: pat.id, row: Math.floor((p.y - this.RULER) / this.ROW), bar: Math.floor(this.barAt(p.x)), bars: pat.bars };
      App.song.arrangement.push(clip); this.drag = { type: 'move', clip, off: this.barAt(p.x) - clip.bar }; changed('arrangement');
    }
  },
  move(e) {
    const d = this.drag, p = this.pos(e);
    if (!d) { const hit = this.hit(p); this.canvas.style.cursor = hit ? (hit.right ? 'ew-resize' : 'move') : 'pointer'; return; }
    if (d.type === 'loop') {
      const b = Math.floor(this.barAt(p.x));
      if (b !== d.from) { App.song.loop = [Math.max(0, Math.min(b, d.from)), Math.max(b, d.from) + 1]; Engine.startBeat = App.song.loop[0] * beatsPerBar(); changed('arrangement'); }
      return;
    }
    if (d.type === 'auto') { const q = this.autoPoint(p); d.pt[0] = q[0]; d.pt[1] = q[1]; d.a.pts.sort((x, y) => x[0] - y[0]); }
    else if (d.type === 'move') { d.clip.bar = Math.max(0, Math.round(this.barAt(p.x) - d.off)); d.clip.row = clamp(Math.floor((p.y - this.RULER) / this.ROW), 0, 31); }
    else d.clip.bars = Math.max(1, Math.round(this.barAt(p.x) - d.clip.bar));
    changed('arrangement');
  },
  draw() {
    const c = this.canvas; if (!c || !c.offsetParent) return;
    const dpr = devicePixelRatio || 1, W = c.clientWidth, H = c.clientHeight;
    if (c.width !== Math.round(W * dpr) || c.height !== Math.round(H * dpr)) { c.width = W * dpr; c.height = H * dpr; }
    const g = c.getContext('2d'); g.setTransform(dpr, 0, 0, dpr, 0, 0); g.font = '11px system-ui';
    const s = App.song, bpb = beatsPerBar(), at = this.autoTop();
    if (!s.channels.some(x => x.id === this.autoCh)) this.autoCh = s.channels[0]?.id || null;
    const opts = s.channels.map(x => x.id + ':' + x.name).join('|');
    if (opts !== this._opts) { this._opts = opts; this.chSel.replaceChildren(...s.channels.map(x => h('option', { value: x.id }, x.name))); }
    this.chSel.value = this.autoCh || '';
    g.fillStyle = '#1b1e25'; g.fillRect(0, 0, W, H);
    for (let r = 0; this.RULER + r * this.ROW < at; r++) { g.fillStyle = r % 2 ? '#22262f' : '#262a33'; g.fillRect(0, this.RULER + r * this.ROW, W, this.ROW - 1); }
    for (let b = Math.floor(this.barAt(0)); this.xAt(b) < W; b++) { g.fillStyle = b % 4 ? '#323846' : '#575f73'; g.fillRect(Math.round(this.xAt(b)), this.RULER, 1, H); }
    const colors = new Map(s.patterns.map((p, i) => [p.id, COLORS[i % COLORS.length]]));
    for (const clip of s.arrangement) {
      const pat = s.patterns.find(p => p.id === clip.pat); if (!pat) continue;
      const x = this.xAt(clip.bar), y = this.RULER + clip.row * this.ROW, w = clip.bars * this.pxBar - 1;
      if (y + this.ROW > at) continue;
      g.fillStyle = colors.get(pat.id); g.fillRect(x, y + 1, w, this.ROW - 3);
      g.save(); g.beginPath(); g.rect(x, y + 1, w, this.ROW - 3); g.clip();
      // tiny picture of the notes
      g.fillStyle = '#0007';
      for (let r = 0; r < clip.bars; r += pat.bars) {
        for (const ns of Object.values(pat.notes)) for (const n of ns) if (r + n[0] / bpb < clip.bars)
          g.fillRect(x + (r + n[0] / bpb) * this.pxBar, y + this.ROW - 5 - clamp((n[2] - 24) / 72, 0, 1) * 12, Math.max(1, n[1] / bpb * this.pxBar - 1), 2);
        if (r) g.fillRect(x + r * this.pxBar, y + 1, 1, this.ROW);
      }
      g.fillStyle = '#15171c'; g.fillText(pat.name, x + 4, y + 12); g.restore();
    }
    // automation lane
    g.fillStyle = '#15171c'; g.fillRect(0, at, W, this.AUTO); g.fillStyle = '#575f73'; g.fillRect(0, at, W, 1);
    const a = s.auto.find(x => x.ch === this.autoCh && x.param === this.autoParam), d = AUTO[this.autoParam];
    if (a?.pts.length) {
      const yOf = v => at + 8 + (1 - (v - d.min) / (d.max - d.min)) * (this.AUTO - 16), xOf = q => this.xAt(q / bpb);
      g.strokeStyle = '#5fb3d9'; g.lineWidth = 2; g.beginPath(); g.moveTo(0, yOf(a.pts[0][1]));
      for (const q of a.pts) g.lineTo(xOf(q[0]), yOf(q[1]));
      g.lineTo(W, yOf(a.pts[a.pts.length - 1][1])); g.stroke(); g.lineWidth = 1;
      g.fillStyle = '#5fb3d9'; for (const q of a.pts) { g.beginPath(); g.arc(xOf(q[0]), yOf(q[1]), 4, 0, 7); g.fill(); }
    } else { g.fillStyle = '#8b93a1'; g.fillText('Automation: pick an instrument and a setting above, then click here to draw how it changes over the song.', 10, at + 20); }
    g.fillStyle = '#121418'; g.fillRect(0, 0, W, this.RULER);
    if (s.loop) { g.fillStyle = '#5fb3d955'; g.fillRect(this.xAt(s.loop[0]), 0, (s.loop[1] - s.loop[0]) * this.pxBar, this.RULER); }
    g.fillStyle = '#8b93a1'; for (let b = Math.floor(this.barAt(0)); this.xAt(b) < W; b++) if (this.pxBar > 28 || b % 4 === 0) g.fillText(String(b + 1), this.xAt(b) + 3, 14);
    const pos = Engine.mode === 'song' ? Engine.position() / bpb : null;
    if (pos != null) { g.fillStyle = '#ffb000'; g.fillRect(this.xAt(pos), 0, 2, H); }
  },
};
