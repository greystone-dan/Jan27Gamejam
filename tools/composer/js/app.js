'use strict';
function demoSong() {
  const s = blankSong('Demo: Boiler Room');
  s.bpm = 128; s.key = { root: 2, scale: 'minor' };
  const ch = (id, inst, name, extra) => { s.channels.push({ id, name, inst, color: COLORS[s.channels.length % COLORS.length], vol: 0.8, pan: 0, mute: false, solo: false, rev: 0.15, dly: 0, fx: [], synth: {}, ...extra }); };
  ch('drums', 'drum:industrial', 'Machine drums', { vol: 0.7, rev: 0.08 });
  ch('bass', 'synth:reese_bass', 'Reese bass', { vol: 0.7, rev: 0.02 });
  ch('celli', 'sample:cellos_stac', 'Cello ostinato', { pan: 0.2, rev: 0.3 });
  ch('horns', 'sample:horns', 'Horns', { pan: -0.25, rev: 0.45, vol: 0.75 });
  ch('strings', 'sample:violins_trem', 'Tremolo strings', { pan: -0.1, rev: 0.5, vol: 0.45 });
  ch('war', 'kit:kit_cinematic', 'War drums', { rev: 0.4, vol: 0.75 });
  const a = { id: 'intro', name: 'Intro', bars: 4, notes: {} }, b = { id: 'loop', name: 'Fight loop', bars: 4, notes: {} };
  const add = (p, c, ...n) => (p.notes[c] = p.notes[c] || []).push(...n);
  const roots = [38, 38, 34, 36];
  roots.forEach((r, bar) => {
    const t = bar * 4;
    for (const p of [a, b]) {
      [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5].forEach((o, i) => add(p, 'celli', [t + o, 0.25, r + (i % 4 === 2 ? 12 : i === 7 ? 15 : i % 2 ? 7 : 0), i % 2 ? 80 : 108]));
      add(p, 'strings', [t, 4, r + 36, 60], [t, 4, r + (bar > 1 ? 40 : 39), 55]);
    }
    add(a, 'war', [t, 1, 36, 110]); if (bar === 3) add(a, 'war', [t + 2, 0.5, 38, 100], [t + 2.5, 0.5, 38, 105], [t + 3, 0.5, 38, 115], [t + 3.5, 0.5, 38, 125]);
    add(b, 'war', [t, 1, 36, 115], [t + 2.5, 0.5, 38, 90]);
    for (const o of [0, 0.75, 2, 2.5]) add(b, 'drums', [t + o, 0.25, 36, 115]);
    add(b, 'drums', [t + 1, 0.25, 38, 110], [t + 3, 0.25, 38, 110]);
    for (let i = 0; i < 16; i++) add(b, 'drums', [t + i / 4, 0.25, i === 14 ? 46 : 42, i % 4 === 0 ? 85 : 55]);
    add(b, 'bass', [t, 0.75, r, 110], [t + 0.75, 0.25, r, 90], [t + 1.5, 0.5, r + 12, 95], [t + 2, 1.5, r, 105], [t + 3.5, 0.5, r + 3, 90]);
  });
  add(b, 'horns', [0, 1.5, 50, 100], [1.5, 0.5, 53, 95], [2, 2, 57, 105], [4, 3, 55, 100], [7, 1, 53, 90], [8, 2, 53, 105], [10, 2, 58, 100], [12, 2, 60, 110], [14, 2, 57, 100]);
  s.patterns = [a, b];
  s.arrangement = [{ id: 'c1', pat: 'intro', row: 0, bar: 0, bars: 4 }, { id: 'c2', pat: 'loop', row: 0, bar: 4, bars: 8 }];
  return s;
}

function renderAll(what) {
  if (!App.song) return;
  if (['notes', 'channels', 'patterns', 'arrangement', 'settings', 'all', 'remote', 'select', 'mix'].includes(what)) Engine.dirty = true;
  Top.render();
  const structural = what !== 'notes' && what !== 'commit';
  if (structural || what === 'commit') Channels.render();
  if (App.tab === 'steps' && (what !== 'notes' || !Steps.paint)) Steps.render();
  if (App.tab === 'roll') Roll.draw();
  if (App.tab === 'playlist') Playlist.draw();
  if (App.tab === 'mixer' && !(what === 'mix' && document.activeElement?.type === 'range') && what !== 'notes' && what !== 'commit') Mixer.render();
  if (App.tab === 'sound' && !(document.activeElement?.type === 'range') && what !== 'notes') Sound.render();
  if (App.tab === 'score' && what !== 'notes') Score.render();
  if (['mix', 'channels', 'settings', 'all', 'remote', 'commit', 'arrangement'].includes(what) && Engine.ctx) Engine.refresh();
}

function boot() {
  Top.mount($('#top'));
  Channels.mount($('#side'));
  $('#tabs').append(...TABS.map(([id, label]) => h('button', { 'data-tab': id, onclick: () => showTab(id) }, label)));
  for (const [id] of TABS) { views[id] = h('section', { id: 'v-' + id, hidden: true }); $('#views').append(views[id]); }
  Steps.mount(views.steps); Roll.mount(views.roll); Playlist.mount(views.playlist); Mixer.mount(views.mixer); Sound.mount(views.sound); Score.mount(views.score); ClaudePanel.mount(views.claude);
  views.help.innerHTML = Help;
  $('#midiBtn').onclick = () => Live.connectMidi();
  App.on(renderAll);
  App.on(what => {
    if (what === 'remote') App.song.channels.forEach(c => Instruments.load(c.inst));
    if (what === 'loaded') { App.song.channels.forEach(c => Instruments.load(c.inst)); return; }
    if (['notes', 'channels', 'patterns', 'arrangement', 'settings', 'all', 'mix', 'commit'].includes(what)) { if (!Roll.drag && !Playlist.drag) Sync.touch(); }
    if (what !== 'transport') Sync.shareView();
  });
  showTab('steps');
  Sync.init();
  new ResizeObserver(() => renderAll('tab')).observe($('#views'));

  addEventListener('keydown', e => {
    if (!App.song || /INPUT|TEXTAREA|SELECT/.test(e.target.tagName) && e.target.type !== 'range') return;
    const k = e.key.toLowerCase(), mod = e.ctrlKey || e.metaKey;
    if (k === ' ') { e.preventDefault(); return Engine.playing ? pause() : Engine.play(); }
    if (mod && k === 'z') { e.preventDefault(); return e.shiftKey ? redo() : undo(); }
    if (mod && k === 'y') { e.preventDefault(); return redo(); }
    if (mod && k === 's') { e.preventDefault(); Sync.flush(); return toast('Saved'); }
    if (e.key === 'Escape') { Menu.close(); document.querySelector('.modal')?.remove(); App.sel.clear(); return changed('select'); }
    if (App.tab === 'roll' && App.ch) {
      if (mod && k === 'a') { e.preventDefault(); App.sel = new Set(Roll.notes()); return Roll.draw(); }
      if (mod && k === 'c') { e.preventDefault(); return Roll.copy(); }
      if (mod && k === 'x') { e.preventDefault(); const s = [...App.sel]; if (s.length) { Roll.copy(); Roll.erase(s); changed('commit'); } return; }
      if (mod && k === 'v') { e.preventDefault(); return Roll.paste(); }
      if (mod && k === 'd') { e.preventDefault(); return Roll.duplicate(); }
      if (e.altKey && e.code === 'KeyQ') { e.preventDefault(); return Roll.quantize(); }
      if ((k === 'delete' || k === 'backspace') && App.sel.size) { e.preventDefault(); Roll.erase([...App.sel]); return changed('commit'); }
      if (k.startsWith('arrow') && App.sel.size) {
        e.preventDefault(); const step = Roll.snap || 0.25;
        return Roll.nudge(k === 'arrowleft' ? -step : k === 'arrowright' ? step : 0, k === 'arrowup' ? (e.shiftKey ? 12 : 1) : k === 'arrowdown' ? (e.shiftKey ? -12 : -1) : 0);
      }
    }
    if (mod || e.altKey) return;
    if (k === '[') Live.octave = Math.max(0, Live.octave - 1);
    else if (k === ']') Live.octave = Math.min(8, Live.octave + 1);
    else if (App.ch) { const p = Live.pitchFor(k); if (p != null && !e.repeat) { e.preventDefault(); Live.down(p); } }
  });
  addEventListener('keyup', e => { if (App.song && App.ch) { const p = Live.pitchFor(e.key.toLowerCase()); if (p != null) Live.up(p); } });
  addEventListener('blur', () => { for (const p of [...Live.held.keys()]) Live.up(p); });
  addEventListener('beforeunload', () => { if (Sync.timer) Sync.flush(); });

  const frame = () => {
    requestAnimationFrame(frame);
    if (!App.song) return;
    const pos = Engine.position(), bpb = beatsPerBar();
    $('#clock').textContent = (Math.floor(pos / bpb) + 1) + '.' + (Math.floor(pos % bpb) + 1);
    if (Engine.playing) { if (App.tab === 'roll') Roll.draw(); if (App.tab === 'playlist') Playlist.draw(); }
    Steps.playhead();
  };
  frame();
}
boot();
