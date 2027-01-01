'use strict';
// Saving, the shared live copy that Claude can read and edit, and file export.
const Sync = {
  db: null, sample: null, saved: {}, list: [], unsub: [], timer: null, writing: Promise.resolve(), status: 'this browser only', ready: false,
  local() { try { return JSON.parse(localStorage.getItem('composer.songs') || '{}'); } catch { return {}; } },
  saveLocal() { try { const all = this.local(); all[App.songId] = App.song; localStorage.setItem('composer.songs', JSON.stringify(all)); localStorage.setItem('composer.last', App.songId); } catch {} },
  setStatus(t) { this.status = t; const e = $('#status'); if (e) e.textContent = t; },
  // Splits a song into its shared documents: one for the settings, one per pattern.
  docs(song, id) {
    const { patterns, ...meta } = song;
    const out = { ['songs/' + id]: { ...meta, patternOrder: patterns.map(p => p.id) } };
    for (const p of patterns) out['songs/' + id + '/patterns/' + p.id] = p;
    return out;
  },
  touch() { if (this.ready) this.provisional = false; clearTimeout(this.timer); this.timer = setTimeout(() => this.flush(), 900); },
  flush() {
    clearTimeout(this.timer); this.timer = null;
    if (!App.songId) return;
    this.saveLocal();
    if (!this.db || !this.ready) return;
    const docs = this.docs(App.song, App.songId), jobs = [];
    for (const [path, body] of Object.entries(docs)) { const s = stable(body); if (this.saved[path] !== s) { this.saved[path] = s; jobs.push(['set', path, JSON.parse(s)]); } }
    for (const path of Object.keys(this.saved)) if (path.startsWith('songs/' + App.songId + '/') && !docs[path]) { delete this.saved[path]; jobs.push(['delete', path]); }
    if (!jobs.length) return;
    this.setStatus('saving…');
    this.writing = this.writing.then(async () => {
      for (const [op, path, body] of jobs) {
        try { await this.db.doc(path)[op](body); }
        catch (e) { delete this.saved[path]; console.warn('save failed', path, e); this.setStatus('not saved online: ' + e.code); return; }
      }
      this.setStatus('saved · Claude can see it');
    });
  },
  viewTimer: null, lastView: '',
  // What is on screen right now, so Claude can tell what "this bar" or "these notes" means.
  shareView() {
    if (!this.db || !this.ready) return;
    clearTimeout(this.viewTimer);
    this.viewTimer = setTimeout(() => {
      const view = { song: App.songId, songName: App.song.name, tab: App.tab, pattern: App.pat, patternName: curPattern().name, channel: App.ch, channelName: curChannel()?.name || null,
        selectedNotes: [...App.sel].slice(0, 200), cursorBeat: Roll.cursor };
      const s = stable(view);
      if (s !== this.lastView) { this.lastView = s; this.db.doc('view/now').set(view).catch(() => {}); }
    }, 2000);
  },
  async init() {
    const all = this.local(), last = localStorage_get('composer.last');
    if (all[last]) this.load(last, all[last]);
    if (!window.claude?.use) return this.finishInit();
    this.setStatus('connecting…');
    // if the online copy is slow to answer, show the demo meanwhile
    setTimeout(() => { if (!App.song) { this.finishInit(); this.provisional = true; } }, 6000);
    claude.use('sample').then(s => { this.sample = s; ClaudePanel.render(); });
    claude.use('downloads').then(d => this.downloads = d);
    const db = await claude.use('db');
    if (!db) { this.setStatus('saved in this browser only'); return this.finishInit(); }
    this.db = db;
    const timeout = setTimeout(() => this.setStatus('cannot reach online save yet'), 10000);
    db.collection('songs').onSnapshot(snap => {
      if (snap.metadata.fromCache) return;
      clearTimeout(timeout);
      this.list = snap.docs.map(d => ({ id: d.id, name: d.data().name }));
      if (!this.ready) {
        if (this.opening) return;
        if (this.provisional && this.list.length) App.songId = null;
        this.provisional = false;
        const want = this.list.find(x => x.id === App.songId) ? App.songId : this.list.find(x => x.id === last)?.id || this.list[0]?.id;
        const done = () => { this.ready = true; this.opening = false; this.setStatus('saved · Claude can see it'); };
        if (want && !(App.songId && !this.list.some(x => x.id === App.songId) && App.song.channels.length)) { this.opening = true; this.open(want).then(done); }
        else { this.finishInit(); done(); this.watch(); this.flush(); }
      } else {
        const meta = snap.docs.find(d => d.id === App.songId);
        if (meta && !meta.metadata.hasPendingWrites) this.remote('songs/' + App.songId, meta.data());
      }
    }, e => { clearTimeout(timeout); this.setStatus('online save unavailable: ' + e.code); this.finishInit(); });
  },
  finishInit() { if (!App.song) { const s = demoSong(); this.load(uid(), s); } },
  load(id, song) {
    App.songId = id; App.song = normalizeSong(JSON.parse(JSON.stringify(song)));
    App.undoStack = []; App.redoStack = []; App.sel.clear();
    const weight = p => Object.values(p.notes).reduce((n, l) => n + l.length, 0);
    App.pat = [...App.song.patterns].sort((a, b) => weight(b) - weight(a))[0].id; App.ch = App.song.channels[0]?.id || null;
    Roll.sy = null; Roll.cursor = 0; Engine.startBeat = 0; Engine.mode = App.song.arrangement.length ? 'song' : 'pattern';
    App.emit('all'); App.emit('loaded');
  },
  async open(id) {
    if (Engine.playing) Engine.stop();
    this.unsub.forEach(f => f()); this.unsub = [];
    if (this.db) {
      try {
        const meta = await this.db.doc('songs/' + id).get();
        if (meta.exists) {
          const pats = await this.db.collection('songs/' + id + '/patterns').get();
          const song = assemble(meta.data(), pats.docs.map(d => d.data()));
          this.load(id, song);
          this.saved = {}; for (const [p, b] of Object.entries(this.docs(App.song, id))) this.saved[p] = stable(b);
          return this.watch();
        }
      } catch (e) { console.warn(e); toast('Could not open that song online'); }
    }
    const s = this.local()[id]; if (s) { this.load(id, s); this.watch(); this.flush(); }
  },
  watch() {
    if (!this.db) return;
    this.unsub.forEach(f => f());
    const id = App.songId, col = 'songs/' + id + '/patterns';
    this.unsub = [this.db.collection(col).onSnapshot(snap => {
      if (snap.metadata.fromCache || id !== App.songId) return;
      for (const ch of snap.docChanges()) {
        if (ch.doc.metadata.hasPendingWrites) continue;
        this.remote(col + '/' + ch.doc.id, ch.type === 'removed' ? null : ch.doc.data());
      }
    }, e => console.warn(e))];
  },
  // A change made elsewhere (by Claude, or another tab) arrives.
  remote(path, data) {
    const known = this.saved[path];
    if (data && known === stable(data)) return;
    if (!data && known === undefined) return;
    if (data && known !== undefined) {               // keep local edits that are still unsaved
      const mine = this.docs(App.song, App.songId)[path];
      if (mine && stable(mine) !== known) return;
    }
    checkpoint();
    const s = App.song, parts = path.split('/');
    if (parts.length === 2) {
      const { patternOrder, ...meta } = JSON.parse(JSON.stringify(data));
      Object.assign(s, meta);
      if (patternOrder) s.patterns.sort((a, b) => patternOrder.indexOf(a.id) - patternOrder.indexOf(b.id));
    } else {
      const i = s.patterns.findIndex(p => p.id === parts[3]);
      if (!data) { if (i >= 0) s.patterns.splice(i, 1); }
      else if (i >= 0) s.patterns[i] = JSON.parse(JSON.stringify(data));
      else s.patterns.push(JSON.parse(JSON.stringify(data)));
    }
    normalizeSong(s);
    if (data) this.saved[path] = stable(data); else delete this.saved[path];
    App.sel.clear(); fixSelection(); changed('remote'); toast('Updated live from outside this window (Undo to revert)');
  },
  newSong(song) { this.flush(); const id = uid(); this.load(id, song); this.saved = {}; this.flush(); this.watch(); this.list.push({ id, name: song.name }); },
  async remove() {
    const id = App.songId, all = this.local(); delete all[id]; try { localStorage.setItem('composer.songs', JSON.stringify(all)); } catch {}
    this.unsub.forEach(f => f()); this.unsub = [];
    if (this.db) { for (const p of App.song.patterns) await this.db.doc('songs/' + id + '/patterns/' + p.id).delete().catch(() => {}); await this.db.doc('songs/' + id).delete().catch(() => {}); }
    this.saved = {}; this.list = this.list.filter(x => x.id !== id);
    App.songId = null; const next = this.songs()[0];
    if (next) this.open(next.id); else this.newSong(blankSong('New song'));
  },
  songs() {
    const map = new Map(Object.entries(this.local()).map(([id, s]) => [id, s.name]));
    for (const x of this.list) map.set(x.id, x.name);
    if (App.songId) map.set(App.songId, App.song.name);
    return [...map].map(([id, name]) => ({ id, name }));
  },
};
function localStorage_get(k) { try { return localStorage.getItem(k); } catch { return null; } }
// JSON with sorted keys, so two copies of the same data compare equal.
const stable = v => JSON.stringify(v, (k, x) => x && typeof x === 'object' && !Array.isArray(x) ? Object.fromEntries(Object.keys(x).sort().map(n => [n, x[n]])) : x);
function assemble(meta, patterns) {
  const { patternOrder = [], ...rest } = JSON.parse(JSON.stringify(meta));
  const rank = p => { const i = patternOrder.indexOf(p.id); return i < 0 ? 1e9 : i; };
  return { ...rest, patterns: JSON.parse(JSON.stringify(patterns)).sort((a, b) => rank(a) - rank(b)) };
}

// ---- asking Claude from inside the tool ----
const ClaudePanel = {
  log: [], busy: false,
  mount(host) { this.host = host; this.render(); },
  render() {
    if (!this.host) return;
    const input = this.input || (this.input = h('textarea', { rows: 3, placeholder: 'e.g. "Write an 8 bar boss fight drum part", "Make the cellos answer the horns", "This pattern feels empty, add something"' }));
    this.host.replaceChildren(h('div', { class: 'claude' },
      h('h3', null, 'Ask Claude to edit this song'),
      h('p', { class: 'hint' }, 'You can also just message Claude in the jam project chat: it can read this song as you have it (including what you are looking at) and change it while you watch.'),
      ...this.log.map(m => h('div', { class: 'msg ' + m.who }, m.text)),
      Sync.sample ? [input, h('button', { class: 'primary', disabled: this.busy, onclick: () => this.send() }, this.busy ? 'Claude is writing…' : 'Send')]
        : h('p', { class: 'hint' }, 'The in-tool box only works on the claude.ai link.')));
  },
  async send() {
    const ask = this.input.value.trim(); if (!ask || this.busy) return;
    this.busy = true; this.input.value = ''; this.log.push({ who: 'you', text: ask }); this.render();
    const s = App.song;
    const prompt = `You edit a song inside a music tool for a video game. Reply with ONLY a JSON object.
Notes are [startBeat, lengthBeats, midiPitch, velocity1to127]; beats are quarter notes from the start of the pattern. Bars have ${beatsPerBar()} beats.
Drum instruments (inst starting "kit:" or "drum:") use the pad numbers listed for them.
JSON shape (every field except "reply" is optional):
{"reply":"one or two plain sentences on what you changed",
 "song":{"bpm":n,"sig":[n,d],"key":{"root":0-11,"scale":"..."},"swing":0-60,"name":"..."},
 "addChannels":[{"id":"newid","name":"...","inst":"one of the instrument ids"}],
 "channels":[{"id":"existing","vol":0-1,"pan":-1..1,"rev":0-1,"dly":0-1,"inst":"...","mute":bool}],
 "patterns":[{"id":"existing or new id","name":"...","bars":n,"notes":{"channelId":[[..]]}}],
 "arrangement":[{"pat":"patternId","row":n,"bar":n,"bars":n}]}
Each channel list in "patterns[].notes" REPLACES that channel's notes in that pattern; channels you leave out are kept. "arrangement", if given, replaces the whole timeline.
Instrument ids: ${Instruments.list().map(i => i.id + ' (' + i.name + ')').join(', ')}
Drum pads: ${s.channels.filter(c => Instruments.isDrum(c.inst)).map(c => c.id + ': ' + JSON.stringify(Instruments.pads(c.inst))).join('; ') || 'machine kits: ' + JSON.stringify(DRUM_PADS)}
Current song: ${JSON.stringify({ name: s.name, bpm: s.bpm, sig: s.sig, key: { ...s.key, rootName: NAMES[s.key.root] }, swing: s.swing, channels: s.channels.map(({ id, name, inst }) => ({ id, name, inst })), patterns: s.patterns, arrangement: s.arrangement })}
The user is looking at pattern ${App.pat}, channel ${App.ch}, view "${App.tab}"${App.sel.size ? ', selected notes ' + JSON.stringify([...App.sel].slice(0, 200)) : ''}.
Request: ${ask}`;
    try {
      const out = await Sync.sample.json(prompt, { modelTier: 'complex', cache: false });
      edit(() => applyClaude(out));
      this.log.push({ who: 'claude', text: String(out.reply || 'Done.') });
    } catch (e) { this.log.push({ who: 'claude', text: 'That did not work (' + (e.code || e.message) + '). Try a smaller request.' }); }
    this.busy = false; this.render();
  },
};
function applyClaude(out) {
  const s = App.song;
  if (out.song) for (const k of ['bpm', 'sig', 'key', 'swing', 'name']) if (out.song[k] !== undefined) s[k] = out.song[k];
  for (const c of out.addChannels || []) if (c.inst && !s.channels.some(x => x.id === c.id)) s.channels.push({ ...newChannel(String(c.inst), c.name && String(c.name)), id: String(c.id || uid()) });
  for (const c of out.channels || []) { const t = s.channels.find(x => x.id === c.id); if (t) for (const k of ['vol', 'pan', 'rev', 'dly', 'inst', 'mute', 'name']) if (c[k] !== undefined) t[k] = c[k]; }
  for (const p of out.patterns || []) {
    let t = s.patterns.find(x => x.id === p.id);
    if (!t) s.patterns.push(t = { ...newPattern(p.name || 'Claude pattern', p.bars || 2), id: String(p.id || uid()) });
    if (p.name) t.name = String(p.name); if (p.bars) t.bars = p.bars;
    for (const [ch, notes] of Object.entries(p.notes || {})) t.notes[ch] = notes;
  }
  if (out.arrangement) s.arrangement = out.arrangement.map(c => ({ ...c, id: uid() }));
  normalizeSong(s); App.sel.clear(); fixSelection();
}

// ---- files ----
const Files = {
  safe: () => (App.song.name || 'song').replace(/[^\w\- ]+/g, '').trim().replace(/ +/g, '_') || 'song',
  async save(name, bytes) {
    const ext = name.split('.').pop();
    if (Sync.downloads) {
      // The claude.ai viewer only allows some file types, so the others go in a zip.
      if (!['zip', 'json', 'svg', 'mp3'].includes(ext)) { bytes = zip([[name, bytes]]); name = name.replace(/\.\w+$/, '') + '_' + ext + '.zip'; }
      try { await Sync.downloads.save({ filename: name, data: new Blob([bytes]) }); } catch (e) { if (e.code !== 'declined') toast('Download failed: ' + e.code); }
      return;
    }
    const a = h('a', { href: URL.createObjectURL(new Blob([bytes])), download: name }); a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 5000);
  },
  async wav(kind) {
    const mode = kind === 'pattern' ? 'pattern' : App.song.arrangement.length ? 'song' : 'pattern';
    toast('Rendering audio…');
    try {
      if (kind === 'stems') {
        const files = [];
        for (const c of App.song.channels) {
          const used = compile(App.song, mode, App.pat).ev.some(e => e.ch.id === c.id); if (!used) continue;
          toast('Rendering ' + c.name + '…');
          files.push([this.safe() + '_' + c.name.replace(/[^\w]+/g, '_') + '.wav', wavBytes(await Engine.render({ mode, only: c.id, seamless: true }), 44100, true)]);
        }
        return this.save(this.safe() + '_stems.zip', zip(files));
      }
      const seamless = kind === 'loop' || kind === 'pattern';
      await this.save(this.safe() + (seamless ? '_loop' : '') + '.wav', wavBytes(await Engine.render({ mode, seamless }), 44100, seamless));
    } catch (e) { console.error(e); toast('Render failed: ' + e.message); }
  },
  midi() { this.save(this.safe() + '.mid', Midi.write(App.song.arrangement.length ? 'song' : 'pattern')); },
  json() { this.save(this.safe() + '.json', new TextEncoder().encode(JSON.stringify(App.song))); },
  exportMusicXML() { this.save(this.safe() + '.musicxml', new TextEncoder().encode(Score.musicXML())); },
  exportScoreSvg() {
    const svg = $('.paper svg'); if (!svg) return;
    const c = svg.cloneNode(true); c.setAttribute('xmlns', 'http://www.w3.org/2000/svg'); c.style.background = '#fff';
    this.save(this.safe() + '_score.svg', new TextEncoder().encode(c.outerHTML));
  },
  open() {
    const i = h('input', { type: 'file', accept: '.mid,.midi,.json', onchange: async () => {
      const f = i.files[0]; if (!f) return;
      try {
        if (/\.json$/i.test(f.name)) { const s = JSON.parse(await f.text()); if (!Array.isArray(s.channels) || !Array.isArray(s.patterns)) throw new Error('not a song file'); Sync.newSong(normalizeSong(s)); }
        else Midi.importFile(await f.arrayBuffer(), f.name);
      } catch (e) { toast('Could not open it: ' + e.message); }
    } });
    i.click();
  },
};
// A zip with no compression.
function zip(files) {
  const table = zip.t || (zip.t = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; }));
  const crc = d => { let c = -1; for (let i = 0; i < d.length; i++) c = table[(c ^ d[i]) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
  const le = (n, len) => Array.from({ length: len }, (_, i) => n >>> (8 * i) & 255);
  const parts = [], central = []; let off = 0;
  for (const [name, data] of files) {
    const nm = new TextEncoder().encode(name), c = crc(data), common = [...le(20, 2), ...le(0x800, 2), ...le(0, 2), ...le(0, 4), ...le(c, 4), ...le(data.length, 4), ...le(data.length, 4), ...le(nm.length, 2), ...le(0, 2)];
    const head = new Uint8Array([...le(0x04034b50, 4), ...common]);
    parts.push(head, nm, data);
    central.push(new Uint8Array([...le(0x02014b50, 4), ...le(20, 2), ...common, ...le(0, 2), ...le(0, 2), ...le(0, 2), ...le(0, 4), ...le(off, 4)]), nm);
    off += head.length + nm.length + data.length;
  }
  const size = central.reduce((s, p) => s + p.length, 0);
  const end = new Uint8Array([...le(0x06054b50, 4), ...le(0, 4), ...le(files.length, 2), ...le(files.length, 2), ...le(size, 4), ...le(off, 4), ...le(0, 2)]);
  const all = [...parts, ...central, end], out = new Uint8Array(all.reduce((s, p) => s + p.length, 0));
  let p = 0; for (const a of all) { out.set(a, p); p += a.length; }
  return out;
}
