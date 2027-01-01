'use strict';
// Sheet music from the notes: grouped into chords, snapped to 16ths, ties across bar lines.
const Score = {
  scope: 'channel',
  mount(host) {
    const scope = h('select', { onchange: e => { this.scope = e.target.value; this.render(); } }, h('option', { value: 'channel' }, 'Selected instrument'), h('option', { value: 'all' }, 'Full score'));
    this.what = h('select', { onchange: () => this.render() }, h('option', { value: 'pattern' }, 'Current pattern'), h('option', { value: 'song' }, 'Whole song'));
    this.out = h('div', { class: 'paper' });
    host.append(h('div', { class: 'subbar' }, h('b', null, 'Score'), scope, this.what,
      h('button', { onclick: () => Files.exportMusicXML() }, 'Export MusicXML'), h('button', { onclick: () => Files.exportScoreSvg() }, 'Export as picture'),
      h('span', { class: 'hint' }, 'Edit in the piano roll; the score follows. MusicXML opens in MuseScore.')), h('div', { class: 'scorewrap' }, this.out));
  },
  parts(all) {
    const s = App.song, what = this.what?.value || 'pattern', bpb = beatsPerBar(), comp = compile({ ...s, loop: null, swing: 0 }, what, App.pat);
    const chans = all ?? this.scope === 'all' ? s.channels : [curChannel()].filter(Boolean);
    const total = Math.round(bpb * 4), bars = Math.min(256, Math.ceil(comp.to / bpb - 1e-6) || 1);
    return { bars, total, parts: chans.map(ch => {
      const notes = comp.ev.filter(e => e.ch.id === ch.id).map(e => ({ at: Math.round(e.beat * 4), len: Math.max(1, Math.round(e.len * 4)), pitch: e.pitch }));
      const drum = Instruments.isDrum(ch.inst);
      const on = new Map(); for (const n of notes) { if (!on.has(n.at)) on.set(n.at, []); on.get(n.at).push(n); }
      const starts = [...on.keys()].sort((a, b) => a - b);
      const spans = starts.map((at, i) => {
        const next = starts[i + 1] ?? Infinity, g = on.get(at);
        let len = drum ? Math.min(next - at, total - at % total, 4) : Math.min(next - at, Math.max(...g.map(n => n.len)));
        // short gaps are written as a longer note, which reads far better than a string of tiny rests
        if (next - at <= 2 && next - at > len) len = next - at;
        return { at, len: Math.max(1, len), pitches: [...new Set(g.map(n => n.pitch))].sort((a, b) => a - b) };
      });
      const measures = [];
      for (let m = 0; m < bars; m++) {
        const lo = m * total, hi = lo + total, items = []; let pos = lo;
        const push = (from, len, pitches, tieIn, tieOut) => {
          const pieces = splitDur(len); let at = from;
          pieces.forEach((d, i) => { items.push({ at: at - lo, d, pitches, tie: pitches && (i < pieces.length - 1 || tieOut) }); at += d; });
        };
        for (const sp of spans) {
          const a = Math.max(sp.at, lo), b = Math.min(sp.at + sp.len, hi); if (b <= a) continue;
          if (a > pos) push(pos, a - pos, null);
          push(a, b - a, sp.pitches, sp.at < lo, sp.at + sp.len > hi); pos = b;
        }
        if (pos < hi) push(pos, hi - pos, null);
        measures.push(items);
      }
      const ps = notes.map(n => n.pitch).sort((a, b) => a - b), med = ps[ps.length >> 1] ?? 66;
      return { ch, drum, clef: drum ? 'percussion' : med < 55 ? 'bass' : 'treble', measures };
    }) };
  },
  keySpec() {
    const k = App.song.key, minor = /minor|dorian|phrygian|blues/.test(k.scale);
    const maj = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B'], min = ['Cm', 'C#m', 'Dm', 'Ebm', 'Em', 'Fm', 'F#m', 'Gm', 'G#m', 'Am', 'Bbm', 'Bm'];
    return k.scale === 'chromatic' ? 'C' : (minor ? min : maj)[k.root % 12];
  },
  vexKey(p, flats) {
    const names = flats ? ['c', 'db', 'd', 'eb', 'e', 'f', 'gb', 'g', 'ab', 'a', 'bb', 'b'] : ['c', 'c#', 'd', 'd#', 'e', 'f', 'f#', 'g', 'g#', 'a', 'a#', 'b'];
    return names[p % 12] + '/' + (Math.floor(p / 12) - 1);
  },
  drumKey(p) {
    if (p === 35 || p === 36) return 'f/4'; if ([37, 38, 39, 40].includes(p)) return 'c/5'; if ([42, 44, 46].includes(p)) return 'g/5/x2';
    if (p === 41 || p === 43) return 'a/4'; if (p === 45 || p === 47) return 'd/5'; if (p === 48 || p === 50) return 'e/5'; if (p >= 49 && p <= 57) return 'a/5/x2';
    return 'b/4/x2';
  },
  render() {
    if (!this.out || !this.out.offsetParent) return;
    this.out.replaceChildren();
    const V = window.Vex?.Flow; if (!V) return void (this.out.textContent = 'The notation library did not load.');
    const { parts, bars, total } = this.parts();
    if (!parts.length) return;
    const s = App.song, key = this.keySpec(), flats = /b|^F$|^(D|G|C|F)m$/.test(key);
    const busiest = Math.max(1, ...parts.flatMap(p => p.measures.map(m => m.length)));
    const width = Math.max(700, this.out.clientWidth - 20), perLine = Math.max(1, Math.floor((width - 100) / Math.max(230, busiest * 30 + 40))), lineH = parts.length * 90 + 40, lines = Math.ceil(bars / perLine);
    const r = new V.Renderer(this.out, V.Renderer.Backends.SVG);
    r.resize(width, lines * lineH + 30);
    const ctx = r.getContext();
    const codes = { 16: 'w', 12: 'hd', 8: 'h', 6: 'qd', 4: 'q', 3: '8d', 2: '8', 1: '16' };
    const mw = (width - 100) / perLine;
    for (let m = 0; m < bars; m++) {
      const line = Math.floor(m / perLine), col = m % perLine, y = line * lineH + 20;
      const staves = [], voices = [], ties = [], beams = [];
      parts.forEach((part, pi) => {
        const first = col === 0, x = 90 + col * mw - (first ? 70 : 0), stave = new V.Stave(x, y + pi * 90, mw + (first ? 70 : 0));
        if (first) { stave.addClef(part.clef); if (!part.drum) stave.addKeySignature(key); }
        if (m === 0) { stave.addTimeSignature(s.sig.join('/')); if (pi === 0) stave.setTempo({ duration: 'q', bpm: s.bpm }, -15); }
        if (first) { ctx.save(); ctx.setFont('Arial', 10); ctx.fillText((line ? '' : part.ch.name).slice(0, 14), 2, y + pi * 90 + 20); if (pi === 0) ctx.fillText(String(m + 1), x + 2, y + 16); ctx.restore(); }
        const prevTie = [];
        const notes = part.measures[m].map(it => {
          const rest = !it.pitches, dur = codes[it.d] + (rest ? 'r' : '');
          const keys = rest ? [part.clef === 'bass' ? 'd/3' : 'b/4'] : [...new Set(it.pitches.map(p => part.drum ? this.drumKey(p) : this.vexKey(p, flats)))];
          const n = new V.StaveNote({ keys, duration: dur, clef: part.clef === 'percussion' ? 'treble' : part.clef, auto_stem: !part.drum, align_center: rest && it.d === total });
          if (dur.includes('d')) V.Dot.buildAndAttach([n], { all: true });
          n.tie = it.tie; return n;
        });
        const voice = new V.Voice({ num_beats: total, beat_value: 16 }).setMode(V.Voice.Mode.SOFT).addTickables(notes);
        if (!part.drum) V.Accidental.applyAccidentals([voice], key);
        try { beams.push(...V.Beam.generateBeams(notes.filter(n => !n.isRest()).length > 1 ? notes : [], { beam_rests: false })); } catch {}
        notes.forEach((n, i) => { if (n.tie) { const next = notes[i + 1]; ties.push(new V.StaveTie({ first_note: n, last_note: next || null, first_indices: n.keys.map((_, k) => k), last_indices: n.keys.map((_, k) => k) })); } });
        staves.push(stave); voices.push(voice);
      });
      const start = Math.max(...staves.map(st => st.getNoteStartX()));
      staves.forEach(st => { st.setNoteStartX(start); st.setContext(ctx).draw(); });
      try {
        const f = new V.Formatter(); voices.forEach(v => f.joinVoices([v]));
        f.format(voices, Math.max(60, staves[0].getX() + staves[0].getWidth() - start - 14));
        voices.forEach((v, i) => v.draw(ctx, staves[i]));
        beams.forEach(b => b.setContext(ctx).draw()); ties.forEach(t => t.setContext(ctx).draw());
      } catch (err) { console.warn('score bar ' + (m + 1), err); }
      if (parts.length > 1 && col === 0) new V.StaveConnector(staves[0], staves[staves.length - 1]).setType('singleLeft').setContext(ctx).draw();
    }
  },
  musicXML() {
    const { parts, total } = this.parts(true), s = App.song;
    const esc = t => String(t).replace(/[&<>]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));
    const types = { 16: 'whole', 12: 'half', 8: 'half', 6: 'quarter', 4: 'quarter', 3: 'eighth', 2: 'eighth', 1: '16th' };
    const spec = this.keySpec(), fifths = { C: 0, G: 1, D: 2, A: 3, E: 4, B: 5, 'F#': 6, F: -1, Bb: -2, Eb: -3, Ab: -4, Db: -5, Am: 0, Em: 1, Bm: 2, 'F#m': 3, 'C#m': 4, 'G#m': 5, Dm: -1, Gm: -2, Cm: -3, Fm: -4, Bbm: -5, Ebm: -6 }[spec] || 0;
    const steps = fifths < 0 ? [['C', 0], ['D', -1], ['D', 0], ['E', -1], ['E', 0], ['F', 0], ['G', -1], ['G', 0], ['A', -1], ['A', 0], ['B', -1], ['B', 0]] : [['C', 0], ['C', 1], ['D', 0], ['D', 1], ['E', 0], ['F', 0], ['F', 1], ['G', 0], ['G', 1], ['A', 0], ['A', 1], ['B', 0]];
    const pitch = (p, drum) => { const [st, al] = steps[p % 12], oct = Math.floor(p / 12) - 1;
      if (drum) { const [a, o] = this.drumKey(p).split('/'); return `<unpitched><display-step>${a.toUpperCase()}</display-step><display-octave>${o}</display-octave></unpitched>`; }
      return `<pitch><step>${st}</step>${al ? `<alter>${al}</alter>` : ''}<octave>${oct}</octave></pitch>`; };
    let x = `<?xml version="1.0" encoding="UTF-8"?>\n<score-partwise version="3.1"><work><work-title>${esc(s.name)}</work-title></work><part-list>`;
    parts.forEach((p, i) => x += `<score-part id="P${i + 1}"><part-name>${esc(p.ch.name)}</part-name></score-part>`);
    x += '</part-list>';
    parts.forEach((p, i) => {
      x += `<part id="P${i + 1}">`;
      const tied = new Set();
      p.measures.forEach((items, m) => {
        x += `<measure number="${m + 1}">`;
        if (!m) x += `<attributes><divisions>4</divisions><key><fifths>${fifths}</fifths></key><time><beats>${s.sig[0]}</beats><beat-type>${s.sig[1]}</beat-type></time><clef><sign>${p.drum ? 'percussion' : p.clef === 'bass' ? 'F' : 'G'}</sign><line>${p.clef === 'bass' ? 4 : 2}</line></clef></attributes><direction><sound tempo="${s.bpm}"/></direction>`;
        for (const it of items) {
          const dot = [12, 6, 3].includes(it.d) ? '<dot/>' : '';
          if (!it.pitches) { x += `<note><rest/><duration>${it.d}</duration><voice>1</voice><type>${types[it.d]}</type>${dot}</note>`; continue; }
          it.pitches.forEach((pp, k) => {
            const stop = tied.has(pp), start = !!it.tie;
            x += `<note>${k ? '<chord/>' : ''}${pitch(pp, p.drum)}<duration>${it.d}</duration>${stop ? '<tie type="stop"/>' : ''}${start ? '<tie type="start"/>' : ''}<voice>1</voice><type>${types[it.d]}</type>${dot}${stop || start ? `<notations>${stop ? '<tied type="stop"/>' : ''}${start ? '<tied type="start"/>' : ''}</notations>` : ''}</note>`;
          });
          tied.clear(); if (it.tie) it.pitches.forEach(pp => tied.add(pp));
        }
        x += '</measure>';
      });
      x += '</part>';
    });
    return x + '</score-partwise>';
  },
};
function splitDur(len) {
  const out = [];
  for (const d of [16, 12, 8, 6, 4, 3, 2, 1]) while (len >= d) { out.push(d); len -= d; }
  return out;
}
