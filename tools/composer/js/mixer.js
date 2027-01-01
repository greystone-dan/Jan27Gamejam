'use strict';
const Mixer = {
  sel: 'master',
  mount(host) { this.strips = h('div', { class: 'strips' }); this.panel = h('div', { class: 'fxpanel' }); host.append(h('div', { class: 'mixer' }, this.strips, this.panel)); this.meters(); },
  slider(label, min, max, val, fn, fmt = v => v.toFixed(2), vertical) {
    const out = h('span', { class: 'val' }, fmt(val));
    let armed = false;
    return h('label', { class: vertical ? 'fader' : 'row' }, h('span', null, label),
      h('input', { type: 'range', min, max, step: (max - min) / 200, value: val,
        oninput: e => { if (!armed) { checkpoint(); armed = true; } const v = +e.target.value; out.textContent = fmt(v); fn(v); changed('mix'); },
        onchange: () => { armed = false; changed('commit'); } }), out);
  },
  render() {
    const s = App.song;
    if (this.sel !== 'master' && !s.channels.some(c => c.id === this.sel)) this.sel = 'master';
    const pick = id => () => { this.sel = id; if (id !== 'master') App.ch = id; this.render(); changed('select'); };
    this.strips.replaceChildren(
      h('div', { class: 'strip' + (this.sel === 'master' ? ' sel' : ''), onpointerdown: e => { if (e.target.tagName !== 'INPUT') pick('master')(); } },
        h('b', null, 'Master'), this.meter = h('canvas', { width: 120, height: 10 }),
        this.slider('Volume', 0, 1.2, s.master.vol, v => s.master.vol = v, undefined, true),
        h('small', null, s.master.fx.length + ' effects')),
      ...s.channels.map(c => h('div', { class: 'strip' + (this.sel === c.id ? ' sel' : ''), style: '--c:' + c.color, onpointerdown: e => { if (!['INPUT', 'BUTTON'].includes(e.target.tagName) && this.sel !== c.id) pick(c.id)(); } },
        h('b', { title: c.name }, c.name),
        this.slider('Volume', 0, 1.2, c.vol, v => c.vol = v, undefined, true),
        this.slider('Pan', -1, 1, c.pan, v => c.pan = v),
        this.slider('Reverb', 0, 1, c.rev, v => c.rev = v),
        this.slider('Echo', 0, 1, c.dly, v => c.dly = v),
        h('div', null,
          h('button', { class: c.mute ? 'on' : '', onclick: () => { edit(() => c.mute = !c.mute, 'mix'); this.render(); } }, 'M'),
          h('button', { class: c.solo ? 'on' : '', onclick: () => { edit(() => c.solo = !c.solo, 'mix'); this.render(); } }, 'S')),
        h('small', null, c.fx.length + ' effects'))));
    this.renderFx();
  },
  renderFx() {
    const s = App.song, c = s.channels.find(x => x.id === this.sel), list = c ? c.fx : s.master.fx;
    const add = h('select', { onchange: e => { const t = e.target.value; if (t) { edit(() => list.push({ type: t, on: true, p: {} }), 'mix'); this.render(); } } },
      h('option', { value: '' }, 'Add effect…'), Object.entries(FX).map(([k, f]) => h('option', { value: k }, f.label)));
    this.panel.replaceChildren(h('h3', null, (c ? c.name : 'Master') + ' effects'), add,
      ...list.map((f, i) => {
        const def = FX[f.type]; if (!def) return null;
        f.p = f.p || {};
        return h('div', { class: 'fx' + (f.on === false ? ' off' : '') },
          h('div', { class: 'fxhead' }, h('b', null, def.label),
            h('button', { onclick: () => { edit(() => f.on = f.on === false, 'mix'); this.render(); } }, f.on === false ? 'Off' : 'On'),
            h('button', { title: 'Move earlier', disabled: !i, onclick: () => { edit(() => list.splice(i - 1, 0, list.splice(i, 1)[0]), 'mix'); this.render(); } }, '↑'),
            h('button', { title: 'Remove', onclick: () => { edit(() => list.splice(i, 1), 'mix'); this.render(); } }, '✕')),
          def.params.map(([k, label, min, max, d]) => this.slider(label, min, max, f.p[k] ?? d, v => f.p[k] = v, v => max > 100 ? v.toFixed(0) : v.toFixed(2))));
      }), list.length ? null : h('p', { class: 'hint' }, 'Effects run top to bottom. Reverb and echo sends are on each strip.'));
  },
  meters() {
    const tick = () => {
      requestAnimationFrame(tick);
      const m = this.meter; if (!m || !m.offsetParent || !Engine.graph) return;
      const d = new Float32Array(1024); Engine.graph.analyser.getFloatTimeDomainData(d);
      let peak = 0; for (const x of d) peak = Math.max(peak, Math.abs(x));
      const g = m.getContext('2d'); g.clearRect(0, 0, 120, 10); g.fillStyle = peak > 0.9 ? '#e0533d' : '#8fbf5a'; g.fillRect(0, 0, 120 * Math.min(1, peak), 10);
    };
    tick();
  },
};
