'use strict';
const $ = (s, el = document) => el.querySelector(s);
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const uid = () => Math.random().toString(36).slice(2, 9);
const NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
const noteName = p => NAMES[p % 12] + (Math.floor(p / 12) - 1);
const SCALES = { major: [0,2,4,5,7,9,11], minor: [0,2,3,5,7,8,10], 'harmonic minor': [0,2,3,5,7,8,11], dorian: [0,2,3,5,7,9,10],
  phrygian: [0,1,3,5,7,8,10], lydian: [0,2,4,6,7,9,11], mixolydian: [0,2,4,5,7,9,10], 'minor pentatonic': [0,3,5,7,10], blues: [0,3,5,6,7,10], chromatic: [0,1,2,3,4,5,6,7,8,9,10,11] };
const COLORS = ['#e8a23a', '#5fb3d9', '#c9637a', '#8fbf5a', '#a88be0', '#d9c75f', '#5fd0a8', '#e0785a', '#7f9bd9', '#c98bc0'];

const App = {
  song: null, songId: null,
  pat: null, ch: null,           // selected pattern and channel ids
  tab: 'steps',
  undoStack: [], redoStack: [],
  listeners: [],
  sel: new Set(),                // selected notes (array references) in the piano roll
  on(fn) { this.listeners.push(fn); },
  emit(what) { for (const f of this.listeners) f(what); },
};

const h = (tag, props = {}, ...kids) => {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (k === 'class') e.className = v;
    else if (k === 'style') e.style.cssText = v;
    else if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (k in e && k !== 'list') e[k] = v;
    else e.setAttribute(k, v);
  }
  for (const c of kids.flat()) if (c != null && c !== false) e.append(c.nodeType ? c : document.createTextNode(c));
  return e;
};

const curPattern = () => App.song.patterns.find(p => p.id === App.pat) || App.song.patterns[0];
const curChannel = () => App.song.channels.find(c => c.id === App.ch) || App.song.channels[0];
const notesOf = (pat, chId) => pat.notes[chId] || (pat.notes[chId] = []);
const beatsPerBar = (s = App.song) => s.sig[0] * 4 / s.sig[1];
const songBars = (s = App.song) => s.arrangement.reduce((m, c) => Math.max(m, c.bar + c.bars), 0);

function newChannel(inst, name) {
  const n = App.song ? App.song.channels.length : 0;
  return { id: uid(), name: name || Instruments.label(inst), inst, color: COLORS[n % COLORS.length], vol: 0.8, pan: 0, mute: false, solo: false,
    rev: inst.startsWith('sample:') ? 0.25 : 0.05, dly: 0, fx: [], synth: {} };
}
const newPattern = (name, bars = 2) => ({ id: uid(), name, bars, notes: {} });

function blankSong(name) {
  return { name, bpm: 110, sig: [4, 4], key: { root: 0, scale: 'minor' }, swing: 0, channels: [], patterns: [newPattern('Pattern 1')],
    arrangement: [], auto: [], loop: null, master: { vol: 0.85, fx: [] } };
}

// Fills in anything missing, so hand-written or Claude-written songs load safely.
function normalizeSong(s) {
  const b = blankSong('Untitled');
  for (const k in b) if (s[k] === undefined || s[k] === null && k !== 'loop') s[k] = b[k];
  if (!Array.isArray(s.sig)) s.sig = [4, 4];
  s.bpm = clamp(+s.bpm || 110, 20, 400);
  for (const c of s.channels) {
    c.id = c.id || uid(); c.inst = c.inst || 'synth:saw_lead';
    const d = { name: c.inst, color: COLORS[0], vol: 0.8, pan: 0, mute: false, solo: false, rev: 0.15, dly: 0, fx: [], synth: {} };
    for (const k in d) if (c[k] === undefined) c[k] = d[k];
  }
  if (!s.patterns.length) s.patterns = [newPattern('Pattern 1')];
  for (const p of s.patterns) {
    p.id = p.id || uid(); p.name = p.name || 'Pattern'; p.bars = clamp(Math.round(p.bars || 2), 1, 128); p.notes = p.notes || {};
    for (const k in p.notes) p.notes[k] = (p.notes[k] || []).filter(n => Array.isArray(n) && n.length >= 3 && n.every(Number.isFinite))
      .map(n => [Math.max(0, n[0]), Math.max(0.0625, n[1]), clamp(Math.round(n[2]), 0, 127), clamp(Math.round(n[3] ?? 96), 1, 127)]);
  }
  for (const c of s.arrangement) { c.id = c.id || uid(); c.row = c.row | 0; c.bar = Math.max(0, +c.bar || 0); c.bars = Math.max(0.25, +c.bars || 1); }
  return s;
}

// Undo works on whole-song snapshots: call checkpoint() before changing, changed() after.
function checkpoint() {
  const s = JSON.stringify(App.song);
  if (App.undoStack[App.undoStack.length - 1] !== s) App.undoStack.push(s);
  if (App.undoStack.length > 200) App.undoStack.shift();
  App.redoStack.length = 0;
}
function changed(what = 'notes') { App.emit(what); }
function edit(fn, what = 'all') { checkpoint(); fn(); changed(what); }
function restore(from, to) {
  if (!from.length) return;
  to.push(JSON.stringify(App.song));
  App.song = JSON.parse(from.pop());
  App.sel.clear();
  fixSelection(); changed('all');
}
const undo = () => restore(App.undoStack, App.redoStack);
const redo = () => restore(App.redoStack, App.undoStack);
function fixSelection() {
  if (!App.song.patterns.some(p => p.id === App.pat)) App.pat = App.song.patterns[0].id;
  if (!App.song.channels.some(c => c.id === App.ch)) App.ch = App.song.channels[0]?.id || null;
}
function toast(msg) {
  const t = $('#toast'); t.textContent = msg; t.classList.add('show');
  clearTimeout(t._h); t._h = setTimeout(() => t.classList.remove('show'), 3500);
}
