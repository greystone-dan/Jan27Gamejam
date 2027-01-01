# Editing Daniel's songs from a chat

The claude.ai copy of the tool ("Game Music Machine") keeps songs in its artifact database. The page updates live
when they change, and Daniel can Undo.

- `view/now`: what is on screen (song id, tab, pattern, channel, selected notes, cursor beat). Read this first.
- `songs/<songId>`: name, bpm, sig, key `{root 0-11, scale}`, swing (0-60), channels, arrangement, auto, loop `[startBar,endBar]|null`, master, patternOrder.
- `songs/<songId>/patterns/<patternId>`: `{id, name, bars, notes: {channelId: [[startBeat, lengthBeats, midiPitch, velocity], ...]}}`.

Beats are quarter notes from the start of the pattern. Bars are counted from 0. Pattern id and document id must match.
A new pattern also goes in `patternOrder` (and in `arrangement` as `{id, pat, row, bar, bars}` to be heard in the song).

Channel: `{id, name, inst, color, vol 0-1.2, pan -1..1, mute, solo, rev, dly, fx: [{type, on, p:{}}], synth: {}}`.
Instrument ids: `sample:<id>` (orchestra, see `samples/index.js`), `kit:kit_studio|kit_orch|kit_cinematic|kit_world`,
`drum:808|909|industrial|chip`, `synth:<id>` (see `js/synth.js`). Drum pitches are pad numbers (`DRUM_PADS` in
`js/synth.js`, kit pads in `samples/index.js`). Effect types and parameters: `FX` in `js/engine.js`.
Automation: `{ch, param: "vol"|"pan"|"cutoff", pts: [[songBeat, value]]}`.

Write with `db_write` using `update` (or `set`) and the `ifVersion` from your read. Read the document just before
writing it, since the page may have saved in between.

The artifact: https://claude.ai/artifact/Jdrdj7ef9Wq1o1nTPALmLX (slug `8ed0b872-22be-4402-92c9-651612e89fe4`). After changing code in
this folder, publish the changed files to that artifact again (files under `samples/`, `js/`, `css/`, `vendor/`, `index.html`).
