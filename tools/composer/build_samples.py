#!/usr/bin/env python3
"""Builds samples/ from VSCO 2 Community Edition (CC0, https://github.com/sgossner/VSCO-2-CE).
Usage: python3 build_samples.py <path to a git clone of VSCO-2-CE (a blobless, no-checkout clone is fine)>
Needs git, ffmpeg and numpy. Picks a few notes per instrument, trims them, bakes a
seamless loop into the sustains and writes small mp3 files plus samples/index.js."""
import json, os, re, shutil, subprocess, sys
import numpy as np

REPO = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "samples")
SR = 44100
FILES = subprocess.check_output(["git", "-C", REPO, "ls-tree", "-r", "-z", "--name-only", "HEAD"]).decode().split("\0")
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

# id, name, family, folder, mode (loop|one), max seconds, minimum note spacing
MELODIC = [
 ("violins", "Violins", "Strings", "Strings/Violin Section/susVib", "loop", 5, 4),
 ("violins_stac", "Violins spiccato", "Strings", "Strings/Violin Section/Spic", "one", 1.2, 4),
 ("violins_pizz", "Violins pizzicato", "Strings", "Strings/Violin Section/Pizz", "one", 1.5, 4),
 ("violins_trem", "Violins tremolo", "Strings", "Strings/Violin Section/Trem", "loop", 4, 5),
 ("violas", "Violas", "Strings", "Strings/Viola Section/susvib", "loop", 5, 4),
 ("violas_stac", "Violas spiccato", "Strings", "Strings/Viola Section/spic", "one", 1.2, 5),
 ("violas_pizz", "Violas pizzicato", "Strings", "Strings/Viola Section/pizz", "one", 1.5, 5),
 ("cellos", "Cellos", "Strings", "Strings/Cello Section/susvib", "loop", 5, 4),
 ("cellos_stac", "Cellos spiccato", "Strings", "Strings/Cello Section/spic", "one", 1.2, 4),
 ("cellos_pizz", "Cellos pizzicato", "Strings", "Strings/Cello Section/pizzT", "one", 2, 4),
 ("cellos_trem", "Cellos tremolo", "Strings", "Strings/Cello Section/trem", "loop", 4, 5),
 ("basses", "Double bass", "Strings", "Strings/Solo Contrabass/SusVib", "loop", 5, 4),
 ("basses_stac", "Double bass spiccato", "Strings", "Strings/Solo Contrabass/Spic", "one", 1.5, 4),
 ("basses_pizz", "Double bass pizzicato", "Strings", "Strings/Solo Contrabass/Pizz", "one", 2.5, 4),
 ("violin_solo", "Solo violin", "Strings", "Strings/Solo Violin/Arco Vib", "loop", 5, 4),
 ("harp", "Harp", "Strings", "Strings/Harp", "one", 5, 4),
 ("horns", "French horn", "Brass", "Brass/F Horn/sus", "loop", 5, 4),
 ("horns_stac", "French horn staccato", "Brass", "Brass/F Horn/stac", "one", 1.2, 5),
 ("trumpet", "Trumpet", "Brass", "Brass/Trumpet/susvib", "loop", 5, 4),
 ("trumpet_stac", "Trumpet staccato", "Brass", "Brass/Trumpet/stac", "one", 1.2, 5),
 ("trombone", "Trombone", "Brass", "Brass/Tenor Trombone/sus", "loop", 5, 4),
 ("trombone_stac", "Trombone staccato", "Brass", "Brass/Tenor Trombone/stac", "one", 1.2, 5),
 ("tuba", "Tuba", "Brass", "Brass/Tuba/sus", "loop", 5, 4),
 ("tuba_stac", "Tuba staccato", "Brass", "Brass/Tuba/stac", "one", 1.2, 5),
 ("piccolo", "Piccolo", "Woodwinds", "Woodwinds/Piccolo/Sus", "loop", 4, 4),
 ("flute", "Flute", "Woodwinds", "Woodwinds/Flute/susvib", "loop", 5, 4),
 ("flute_stac", "Flute staccato", "Woodwinds", "Woodwinds/Flute/stac", "one", 1, 5),
 ("oboe", "Oboe", "Woodwinds", "Woodwinds/Oboe/Sus", "loop", 5, 4),
 ("clarinet", "Clarinet", "Woodwinds", "Woodwinds/Clarinet/susLong", "loop", 5, 4),
 ("clarinet_stac", "Clarinet staccato", "Woodwinds", "Woodwinds/Clarinet/stac", "one", 1, 5),
 ("bassoon", "Bassoon", "Woodwinds", "Woodwinds/Bassoon/sus", "loop", 5, 4),
 ("piano", "Upright piano", "Keys", "Keys/Upright Nr1", "one", 6, 4),
 ("organ", "Pipe organ", "Keys", "Keys/Organ/Loud", "loop", 4, 5),
 ("timpani", "Timpani", "Tuned percussion", "Percussion/Timpani", "one", 3.5, 2),
 ("glock", "Glockenspiel", "Tuned percussion", "Percussion/Glock", "one", 3, 3),
 ("marimba", "Marimba", "Tuned percussion", "Percussion", "one", 3, 3),
 ("xylophone", "Xylophone", "Tuned percussion", "Percussion", "one", 2, 3),
]
PREFIX = {"marimba": "Marimba_hit", "xylophone": "Xylo_"}
FOLDER = {"marimba": "Percussion/Marimba", "xylophone": "Percussion/Xylo"}

P, V1 = "Percussion/", "VSCO 1 Percussion/"
D, M, W = V1 + "drums/", V1 + "varMetal/", V1 + "varWood/"
# drum kits: pitch -> (label, source file or synth name)
KITS = {
 "kit_studio": ("Studio drums (acoustic)", {36: ("Kick", D+"bass/bdrum_muted_fff_1.wav"), 37: ("Rim", D+"snare/OldSnare/snare_rim.wav"),
   38: ("Snare", D+"snare/drum1/snare1_ff_1.wav"), 40: ("Snare soft", D+"snare/drum1/snare1_mp_1.wav"),
   39: ("Snare march", D+"snare/drum3_marching/*f*"), 41: ("Floor tom", D+"tenor/tenor_lower/tenor_ff_1.wav"), 45: ("Low tom", D+"tenor/tenor_lower/tenor_f_1.wav"),
   48: ("High tom", D+"tenor/tenor_higher/tenorH_ff_1.wav"), 42: ("Closed hat", "synth:chat"), 44: ("Pedal hat", "synth:phat"), 46: ("Open hat", "synth:ohat"),
   49: ("Crash", P+"cymbal-crash1_ff_rr1.wav"), 51: ("Ride", P+"susCymb1-hitstick_mp_rr1.wav"), 53: ("Ride bell", P+"susCymb1-hit-bell_mf.wav"),
   56: ("Cowbell", P+"Cowbell1_Hit_v3_rr1_Sum.wav"), 70: ("Shaker", W+"Camo's Shaker/shake1.wav")}),
 "kit_orch": ("Orchestral percussion", {36: ("Bass drum", P+"BDrumNewhit_v5_rr1_Sum.wav"), 35: ("Bass drum soft", P+"BDrumNewhit_v2_rr1_Sum.wav"),
   38: ("Snare", P+"Snare2-HitSN_v7_rr1_Sum.wav"), 40: ("Snare soft", P+"Snare2-HitSN_v3_rr1_Sum.wav"), 39: ("Snare roll", P+"Snare2-rollSN_v5_rr1_Sum.wav"),
   37: ("Snare tap", P+"Snare2-taps_v3_rr1_Sum.wav"), 49: ("Clash cymbals", M+"Cymbals/clash/crash_hit_fff_loose.wav"),
   51: ("Suspended cymbal", P+"susCymb1-hit_f_rr1.wav"), 52: ("Cymbal swell", P+"susCymb1-cresc-Long_v1.wav"), 53: ("Cymbal swell short", P+"susCymb1-cresc-Short_v1.wav"),
   55: ("Gong", M+"Gong/gong_hit_ff.wav"), 54: ("Tambourine", P+"Tamb1-Hit_v2_rr1_Sum.wav"), 57: ("Tambourine roll", P+"Tamb1-Roll_v2_rr1_Sum.wav"),
   81: ("Triangle", P+"Triangle3-Hit_v2_rr1_Sum.wav"), 80: ("Triangle muted", P+"Triangle3-HitM_v2_rr1_Sum.wav"), 82: ("Sleigh bells", P+"Sleighbells_Hit_v1_rr1_Mid.wav"),
   84: ("Bell tree", P+"BellTree_Stroke1_v1_Sum.wav")}),
 "kit_cinematic": ("Cinematic and war drums", {36: ("Giant drum", D+"other/ethnic/giant/mallet/EthnicLargeMallet_hit_ff_1.wav"),
   38: ("Giant sticks", D+"other/ethnic/giant/sticks/EthnicLargeSticks_hit_fff_1.wav"), 37: ("Giant rim", D+"other/ethnic/giant/EthnicLargeStick_rimshot_1.wav"),
   40: ("Giant hand", D+"other/ethnic/giant/hand/EthnicLargeHand_hit_ff_1.wav"), 41: ("Big bass drum", P+"BDrumNewhit_v7_rr1_Sum.wav"),
   43: ("Bass drum roll", D+"bass/bdrum_roll_long1.wav"), 49: ("Anvil", P+"Anvil_Hit1_v3_Sum.wav"), 50: ("Brake drum", P+"BrakeDrum1_Hammer_v3_Sum.wav"),
   51: ("Cymbal scrape", P+"susCymb1-scrape1_v1.wav"), 52: ("Gong scrape", P+"gongscrape_mf.wav"), 55: ("Gong", P+"gongHit_fff.wav"),
   56: ("Drum rub", P+"bassdrum_rub1_v1.wav"), 60: ("Zap", P+"zap1_v1.wav"), 61: ("Alien", P+"alien1_ff.wav")}),
 "kit_world": ("World and hand percussion", {60: ("Bongo high", D+"other/Bongos/HighBongo1.wav"), 61: ("Bongo low", D+"other/Bongos/LowBongo1.wav"),
   62: ("Conga tap", P+"Conga-Tap1_v1_rr1_Sum.wav"), 63: ("Conga", P+"Conga-HitN_v3_rr1_Sum.wav"), 64: ("Tumba", P+"Tumba-HitN_v3_rr1_Sum.wav"),
   65: ("Quinto", P+"Quinto-HitN_v3_rr1_Sum.wav"), 66: ("Log drum high", P+"LogDrumHi_MedM_v3_rr1_Sum.wav"), 67: ("Log drum low", P+"LogDrumLo_MedM_v3_rr1_Sum.wav"),
   70: ("Shaker", W+"Camo's Shaker/shake3.wav"), 69: ("Cabasa", M+"various/cabasa_1.wav"), 73: ("Guiro short", P+"Guiro-Fast_v1_Sum.wav"),
   74: ("Guiro long", P+"Guiro-Slow_v1_Sum.wav"), 75: ("Claves", P+"Claves1_Hit_v2_rr1_Sum.wav"), 76: ("Ratchet", P+"Ratchet1-Fast_v1_rr1_Sum.wav")}),
}

def fetch(paths):
    for i in range(0, len(paths), 60):
        subprocess.check_call(["git", "-C", REPO, "checkout", "-q", "HEAD", "--"] + paths[i:i+60])

def decode(path):
    raw = subprocess.check_output(["ffmpeg", "-v", "error", "-i", os.path.join(REPO, path), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"])
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()

def trim(x):
    a = np.abs(x).max(axis=1)
    if not len(a) or a.max() == 0: return x
    on = np.argmax(a > a.max() * 0.02)
    return x[max(0, on - 100):]

def encode(x, path, q="6"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-i", "-", "-codec:a", "libmp3lame", "-q:a", q, path],
                   input=x.astype(np.float32).tobytes(), check=True)

def normalize(x, peak):
    m = np.abs(x).max()
    return x * (peak / m) if m > 0 else x

def make_loop(x, seconds):
    """Cut to length and crossfade the end into the region before loop start."""
    n = min(len(x), int(seconds * SR))
    start = min(int(1.4 * SR), n // 3)
    end = n - int(0.25 * SR) if n < len(x) + 1 else n
    fade = min(int(0.6 * SR), start, (end - start) // 2)
    y = x[:end].copy()
    t = np.linspace(0, 1, fade)[:, None]
    # equal-power crossfade of the tail with the audio just before the loop start
    y[end - fade:end] = x[end - fade:end] * np.cos(t * np.pi / 2) + x[start - fade:start] * np.sin(t * np.pi / 2)
    y = np.concatenate([y, y[start:start + 2048]])
    return y, start / SR, end / SR

def fade_out(x, seconds, fade=0.25):
    y = x[:int(seconds * SR)].copy()
    f = min(len(y), int(fade * SR))
    if f: y[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
    return y

def detect_midi(x):
    m = x.mean(axis=1)
    a = np.abs(m)
    on = np.argmax(a > a.max() * 0.25)
    seg = m[on + int(0.08 * SR): on + int(0.08 * SR) + 16384]
    if len(seg) < 4096: seg = m[on:on + 16384]
    seg = seg - seg.mean()
    n = len(seg)
    f = np.fft.rfft(seg, 2 * n)
    ac = np.fft.irfft(f * np.conj(f))[:n]
    ac = ac / (ac[0] + 1e-12)
    lo, hi = int(SR / 4200), min(n - 2, int(SR / 25))
    neg = np.argmax(ac[:hi] < 0)
    lo = max(lo, neg)
    peaks = [i for i in range(lo, hi) if ac[i] > ac[i-1] and ac[i] >= ac[i+1]]
    if not peaks: return None
    best = max(ac[i] for i in peaks)
    lag = next(i for i in peaks if ac[i] > 0.85 * best)
    return 69 + 12 * np.log2(SR / lag / 440)

def note_of(name):
    m = re.search(r"(?<![A-Za-z])([A-G])(#?)(-?\d)(?![0-9])", name)
    return None if not m else 12 * (int(m[3]) + 1) + NOTE[m[1]] + (1 if m[2] else 0)

def rank(name):
    n = name.lower()
    v = re.search(r"_v(\d)", n)
    score = abs(int(v[1]) - 2.5) if v else (0 if re.search(r"_(mf|f)(_|\.)", n) else 1)
    rr = re.search(r"rr(\d)|_(\d)\.wav", n)
    return (score, int(rr[1] or rr[2]) if rr else 1, n)

def pick(iid, folder, spacing):
    folder = FOLDER.get(iid, folder)
    files = [f for f in FILES if f.startswith(folder + "/") and "/" not in f[len(folder) + 1:] and f.endswith(".wav")
             and f.split("/")[-1].startswith(PREFIX.get(iid, ""))]
    by = {}
    for f in files:
        base = f.split("/")[-1]
        if iid == "organ":
            m = re.search(r"_(\d+)", base.replace("Man3", "Man"))
            key = int(m[1]) if m and "Man" in base else None
        elif iid == "timpani":
            m = re.match(r"Timpani(\d)_Hit_v(\d)", base)
            key = int(m[1]) if m else None
        elif iid == "piano":
            key = note_of(base.replace("UR1_", "UR "))
        else:
            key = note_of(base.replace("_", " "))
        if key is not None: by.setdefault(key, []).append(f)
    keys, out = sorted(by), []
    for k in keys:
        if not out or k - out[-1] >= (spacing if iid not in ("organ", "timpani") else 1) or k == keys[-1]: out.append(k)
    if iid == "organ": out = out[::2]
    return [(k, sorted(by[k], key=rank)[0]) for k in out]

# pitch heard on each of the five drums (its strongest low partial; autodetection is an octave off)
TIMPANI = {1: 41, 2: 47, 3: 50, 4: 52, 5: 55}

def build_melodic():
    index = {}
    for iid, name, fam, folder, mode, secs, spacing in MELODIC:
        chosen = pick(iid, folder, spacing)
        if not chosen: print("!! nothing for", iid); continue
        fetch([f for _, f in chosen])
        audio = [trim(decode(f)) for _, f in chosen]
        det = [detect_midi(a) for a in audio]
        if iid in ("timpani",):
            notes = [TIMPANI[k] for k, _ in chosen]
        elif iid == "organ":
            off = np.median([d - k for d, (k, _) in zip(det, chosen) if d]); notes = [k + int(round(off)) for k, _ in chosen]
        else:
            diffs = [d - k for d, (k, _) in zip(det, chosen) if d is not None]
            off = int(12 * round(float(np.median(diffs)) / 12))
            notes = [k + off for k, _ in chosen]
        peak = max(np.abs(a[:int(secs * SR)]).max() for a in audio)
        gain = 0.7 / peak
        zones = []
        for midi, a in sorted(zip(notes, audio), key=lambda p: p[0]):
            if zones and zones[-1][0] == midi: continue
            # even out the level between notes, keeping some natural difference
            g = (0.7 / max(np.abs(a[:int(secs * SR)]).max(), 1e-6)) ** 0.7 * gain ** 0.3
            a = a * g
            rel = f"{iid}/{midi}.mp3"
            if mode == "loop" and len(a) > 1.5 * SR:
                y, ls, le = make_loop(a, secs); zones.append([midi, rel, round(ls, 4), round(le, 4)])
            else:
                y = fade_out(a, secs); zones.append([midi, rel])
            encode(y, os.path.join(OUT, rel))
        index[iid] = {"name": name, "family": fam, "zones": zones, "lo": zones[0][0] - 5, "hi": zones[-1][0] + 5}
        print(iid, [z[0] for z in zones], "detected-offsets", sorted({int(round(d - k)) for d, (k, _) in zip(det, chosen) if d is not None}) if iid != "timpani" else "")
    return index

def build_kits():
    kits = {}
    for kid, (name, pads) in KITS.items():
        out = {}
        for pitch, (label, src) in sorted(pads.items()):
            if src.startswith("synth:"): out[pitch] = [label, src]; continue
            if "*" in src:
                folder = src.rsplit("/", 1)[0]
                src = sorted(f for f in FILES if f.startswith(folder + "/") and "f" in f.split("/")[-1] and f.endswith(".wav"))[0]
            if src not in FILES: print("!! missing", src); continue
            fetch([src])
            a = trim(decode(src))
            long = any(w in label.lower() for w in ("roll", "swell", "gong", "scrape", "crash", "clash", "cymbal", "ride", "tree"))
            y = fade_out(normalize(a, 0.85 if "soft" not in label else 0.45), 7 if long else 2.5, 0.6 if long else 0.2)
            rel = f"{kid}/{pitch}.mp3"
            encode(y, os.path.join(OUT, rel), "5")
            out[pitch] = [label, rel]
        kits[kid] = {"name": name, "pads": out}
    return kits

melodic = None
if "--kits-only" in sys.argv:
    with open(os.path.join(OUT, "index.js")) as f: previous = json.loads(f.read().split("= ", 1)[1].rstrip().rstrip(";"))
    melodic = previous["melodic"]
index = {"melodic": melodic or build_melodic(), "kits": build_kits(), "files": previous.get("files", {}) if melodic else {}}
def pack():
    """One file per instrument (its mp3s back to back), so the page loads a few dozen files, not hundreds."""
    old = index.get("files", {})
    files = {}
    for group in list(index["melodic"]) + list(index["kits"]):
        folder = os.path.join(OUT, group)
        if not os.path.isdir(folder):
            files.update({k: v for k, v in old.items() if k.startswith(group + "/")}); continue
        blob = b""
        for name in sorted(os.listdir(folder)):
            with open(os.path.join(folder, name), "rb") as fh: data = fh.read()
            files[group + "/" + name] = [len(blob), len(data)]
            blob += data
        with open(folder + ".mp3", "wb") as fh: fh.write(blob)
        shutil.rmtree(folder)
    index["files"] = files

pack()
with open(os.path.join(OUT, "index.js"), "w") as f:
    f.write("// Written by build_samples.py. Samples: VSCO 2 Community Edition, CC0.\nwindow.SAMPLE_INDEX = " + json.dumps(index, separators=(",", ":")) + ";\n")
