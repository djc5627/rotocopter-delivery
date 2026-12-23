# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Find sounds in a library, cut and level them, and build a page for picking them by ear.

  uv run sounds.py find  <library> <query>... [--not REGEX] [--max N] [--measure]
  uv run sounds.py build <library> <round folder>
  uv run sounds.py next  <round folder> <picks.txt> <new round folder>

Needs ffmpeg on the PATH. SKILL.md explains the round.json that build reads.
"""
import argparse, base64, json, os, re, shutil, subprocess, sys, wave
from concurrent.futures import ThreadPoolExecutor
import numpy as np

SR = 44100
LEVEL = -20    # every clip's loudest 100 ms, in A-weighted dBFS
CEILING = .89  # highest peak, as a fraction of full scale
AUDIO = (".wav", ".aif", ".aiff", ".flac", ".ogg", ".mp3")
LAYER_KEYS = {"path", "start", "length", "at", "db", "tempo", "pitch", "lowpass", "swell"}


def decode(path, start=0, length=None, filters=""):
    """Stereo samples, as an array of shape (n, 2)."""
    cut = ["-ss", str(start)] + (["-t", str(length)] if length else [])
    r = subprocess.run(["ffmpeg", "-v", "error", "-nostdin", *cut, "-i", path, "-af", "aformat=channel_layouts=stereo" + filters,
        "-ar", str(SR), "-f", "f32le", "-"], capture_output=True)
    s = np.frombuffer(r.stdout, np.float32).reshape(-1, 2).astype(float)
    if len(s) < 200:
        raise SystemExit(f"No sound at {start} s in {path}\n{r.stderr.decode(errors='replace')[:300]}")
    return s


def to_mono(s):
    x = s.mean(1)
    power = (s ** 2).mean(0)
    if (x ** 2).mean() < .3 * power.max():  # the channels cancel out: use the louder one
        x = s[:, int(power[1] > power[0])].copy()
    return x


# ---- find

def takes(x):
    """(start, end) of each separate sound in a file, in seconds."""
    h = SR // 100; m = len(x) // h
    if m < 2: return []
    db = 20 * np.log10(np.sqrt((x[:m * h].reshape(m, h) ** 2).mean(1) + 1e-12))
    out, first, last = [], None, 0
    for i in np.flatnonzero(db > db.max() - 38):
        if first is None: first = i
        elif i - last > 18: out.append((first, last + 1)); first = i
        last = i
    if first is not None: out.append((first, last + 1))
    return [(a / 100, b / 100) for a, b in out if b - a >= 3]


def describe(path):
    try: x = to_mono(decode(path, 0, 40))
    except SystemExit: return "unreadable"
    s = np.abs(np.fft.rfft(x[:SR * 5])); f = np.fft.rfftfreq(len(x[:SR * 5]), 1 / SR)
    t = takes(x)
    more = f" +{len(t) - 7} more" if len(t) > 7 else ""
    return f"{len(x) / SR:.2f}s, brightness {int((s * f).sum() / (s.sum() + 1e-9))} Hz, sounds at " + " ".join(f"{a:.2f}-{b:.2f}" for a, b in t[:7]) + more


def find(a):
    files = []
    for folder, _, names in os.walk(a.library):
        files += [os.path.relpath(os.path.join(folder, n), a.library).replace("\\", "/") for n in names
            if n.lower().endswith(AUDIO) and not n.startswith("._")]
    files.sort()
    if not files: raise SystemExit(f"No sound files in {a.library}")
    print(len(files), "files in the library")
    for q in a.query:
        words = [re.compile(w, re.I) for w in q.split()]
        hits = [f for f in files if all(w.search(f) for w in words) and not (a.exclude and re.search(a.exclude, f, re.I))]
        shown = hits[:a.max]
        print(f"\n## {q}: {len(hits)} found" + (f", first {a.max} shown" if len(hits) > a.max else ""))
        with ThreadPoolExecutor(6) as ex:
            notes = ex.map(lambda f: describe(os.path.join(a.library, f)), shown) if a.measure else [""] * len(shown)
            for f, note in zip(shown, notes): print(f + (f"\n    {note}" if note else ""))


# ---- build

def loudness(x):
    """Loudest 100 ms, A-weighted, in dBFS."""
    n = SR // 10; x = np.pad(x, (0, n))
    f2 = np.fft.rfftfreq(len(x), 1 / SR) ** 2
    w = 12194**2 * f2**2 / ((f2 + 20.6**2) * np.sqrt((f2 + 107.7**2) * (f2 + 737.9**2)) * (f2 + 12194**2) + 1e-9) * 1.2589
    c = np.cumsum(np.concatenate(([0], np.fft.irfft(np.fft.rfft(x) * w, len(x)) ** 2)))
    return 10 * np.log10(max((c[n:] - c[:-n]).max() / n, 1e-12))


def cut_layer(library, l):
    filters = f",atempo={l['tempo']}" if "tempo" in l else ""
    if "pitch" in l: filters += f",aresample=48000,asetrate={int(48000 * l['pitch'])}"
    if "lowpass" in l: filters += f",lowpass=f={l['lowpass']}"
    x = to_mono(decode(os.path.join(library, l["path"]), l.get("start", 0), l["length"], filters))
    x -= x.mean()
    if l.get("swell"): x *= np.linspace(.25, 1, len(x)) ** 1.5
    i, k = int(.003 * SR), int(min(.12, len(x) / SR * .3) * SR)  # short fades, so cuts don't click
    x[:i] *= np.linspace(0, 1, i); x[-k:] *= np.linspace(1, 0, k) ** 1.5
    x *= 10 ** ((LEVEL - loudness(x) + l.get("db", 0)) / 20)
    return np.concatenate((np.zeros(int(l.get("at", 0) * SR)), x))


def make_clip(library, wav, option):
    """The wav is always at LEVEL. The option's own db is only heard on the page: the game sets it when it plays the wav."""
    layers = [cut_layer(library, l) for l in option["layers"]]
    x = np.zeros(max(map(len, layers)))
    for l in layers: x[:len(l)] += l
    x *= 10 ** ((LEVEL - loudness(x)) / 20)
    limited = np.abs(x).max() > CEILING
    if limited:  # squash only what sticks out, so short hits keep their loudness
        a = np.abs(x); t = .6; over = a > t
        x[over] = np.sign(x[over]) * (t + (CEILING - t) * np.tanh((a[over] - t) / (CEILING - t)))
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    mp3 = subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-i", wav, "-af", f"volume={option.get('db', 0)}dB", "-b:a", "128k", "-f", "mp3", "-"], capture_output=True).stdout
    if not mp3: raise SystemExit(f"ffmpeg made no mp3 for {wav}")
    return dict(letter=option.get("letter", ""), label=option["label"], kept=bool(option.get("kept")), secs=round(len(x) / SR, 2),
        mp3=base64.b64encode(mp3).decode()), limited, loudness(x)


def check_round(r, library):
    """Stop on mistakes in round.json before cutting anything."""
    bad, ids = [], [e["id"] for e in r["events"]]
    for i in sorted({i for i in ids if ids.count(i) > 1}): bad.append(f"{i}: used twice")
    for e in r["events"]:
        if not re.fullmatch(r"[a-z0-9_]+", e["id"]): bad.append(f"{e['id']}: ids are snake_case")
        letters = [o.get("letter", "") for o in e["options"]]
        if e.get("locked") and len(letters) != 1: bad.append(f"{e['id']}: a locked event has exactly one option")
        if not e.get("locked"):
            if not letters: bad.append(f"{e['id']}: no options yet")
            if len(set(letters)) != len(letters) or not all(re.fullmatch("[A-Z]", l) for l in letters): bad.append(f"{e['id']}: options need different letters, A to Z")
            if e.get("preset") and e["preset"] not in letters: bad.append(f"{e['id']}: preset {e['preset']} isn't an option")
        for o in e["options"]:
            if not o.get("layers"): bad.append(f"{e['id']} {o['label']}: no layers")
            for l in o.get("layers", []):
                if set(l) - LAYER_KEYS: bad.append(f"{e['id']} {o['label']}: unknown {sorted(set(l) - LAYER_KEYS)}")
                if not l.get("length"): bad.append(f"{e['id']} {o['label']}: a layer has no length")
                if not os.path.isfile(os.path.join(library, l["path"])): bad.append(f"{e['id']} {o['label']}: no file {l['path']}")
    if bad: raise SystemExit("Fix round.json:\n  " + "\n  ".join(bad))


def build(a):
    r = json.load(open(os.path.join(a.folder, "round.json"), encoding="utf-8"))
    check_round(r, a.library)
    wavs = os.path.join(a.folder, "wav")
    shutil.rmtree(wavs, ignore_errors=True); os.makedirs(wavs)
    jobs = [(e, o, e["id"] if e.get("locked") else f"{e['id']}_{o['letter']}") for e in r["events"] for o in e["options"]]
    with ThreadPoolExecutor(6) as ex:
        clips = list(ex.map(lambda j: make_clip(a.library, os.path.join(wavs, j[2] + ".wav"), j[1]), jobs))
    events = {e["id"]: dict(id=e["id"], name=e["name"], note=e.get("note", ""), locked=bool(e.get("locked")), preset=e.get("preset", ""),
        repeat=e.get("repeat", 1), every=e.get("every", 1), options=[]) for e in r["events"]}
    for (e, o, name), (clip, limited, loud) in zip(jobs, clips):
        events[e["id"]]["options"].append(clip)
        warn = " (peaks squashed)" if limited else ""
        if abs(loud - LEVEL) > 1: warn += f"  <-- QUIETER OR LOUDER THAN THE REST: {loud:.1f} dB"
        if o.get("db"): warn += f"  {o['db']:+} dB on the page"
        if "max" in e and clip["secs"] > e["max"]: warn += f"  <-- LONGER THAN {e['max']} s"
        print(f"{name:28} {clip['secs']:5.2f}s  {clip['label']}{warn}")
    data = dict(title=r["title"], intro=r.get("intro", ""), key=f"pick-sounds/{r['title']}", events=list(events.values()))
    page = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "page.html"), encoding="utf-8").read()
    out = os.path.join(a.folder, "pick_sounds.html")
    open(out, "w", encoding="utf-8").write(page.replace("/*DATA*/null", json.dumps(data).replace("</", "<\\/")))
    print(f"\n{len(clips)} clips, page {os.path.getsize(out) // 1024} KB: {out}")


# ---- next

def next_round(a):
    r = json.load(open(os.path.join(a.folder, "round.json"), encoding="utf-8"))
    out = os.path.join(a.new_folder, "round.json")
    if os.path.exists(out): raise SystemExit(f"{out} is already there")
    events = {e["id"]: e for e in r["events"]}
    seen, todo = set(), []
    for e in r["events"]: e.pop("notes", None)  # the last round's
    for line in open(a.picks, encoding="utf-8-sig").read().splitlines():
        m = re.match(r"\s*([a-z0-9_]+) NOTE:\s*(.*)", line)
        if m:
            if m[1] not in events: raise SystemExit(f"{m[1]} isn't an event in this round")
            events[m[1]]["notes"] = m[2]
            print(f"{m[1]}: USER'S NOTE: {m[2]}")
            continue
        m = re.match(r"\s*([a-z0-9_]+):\s*(PICK|KEEP|REPLACE ALL|-)(.*)", line)
        if not m:
            if line.strip(): print("NOTE, read this yourself:", line.strip())
            continue
        e, what, rest = events.get(m[1]), m[2], m[3]
        if not e or e.get("locked"): raise SystemExit(f"{m[1]} isn't an open event in this round")
        seen.add(e["id"]); e.pop("preset", None)
        # Labels can hold anything, so take each "X (label)" out by its exact text. What's left is the user's note.
        chosen = []
        for o in e["options"]:
            text = f"{o['letter']} ({o['label']})"
            if what in ("PICK", "KEEP") and text in rest: chosen.append(o); rest = rest.replace(text, "", 1)
        note = re.sub(r";\s*REPLACE\s+(nothing|[A-Z](,\s*[A-Z])*)(?![A-Za-z])", "", rest).strip(" ,;")
        if what in ("PICK", "KEEP") and not chosen or what == "PICK" and len(chosen) != 1: raise SystemExit(f"Can't read this line: {line}")
        if what == "PICK":
            o = {k: v for k, v in chosen[0].items() if k not in ("letter", "kept")}
            e.update(locked=True, options=[o])
        elif what != "-":
            free = "".join(o["letter"] for o in e["options"] if o not in chosen)
            for o in chosen: o["kept"] = True
            e["options"] = chosen
            if free or not chosen: todo.append(f"{e['id']}: add options {', '.join(free)}")
        print(f"{e['id']}: {what} {', '.join(o['label'] for o in chosen)}" + (f"  NOTE, read this yourself: {note}" if note else ""))
    for i in events:
        if not events[i].get("locked") and i not in seen: print(f"{i}: not in the picks, left as it was")
    r["events"].sort(key=lambda e: not e.get("locked"))
    n = re.search(r"round (\d+)$", r["title"])
    r["title"] = r["title"][:n.start()] + f"round {int(n[1]) + 1}" if n else r["title"] + ", round 2"
    r["intro"] = ""
    os.makedirs(a.new_folder, exist_ok=True)
    json.dump(r, open(out, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print(f"\nWrote {out}\n" + ("\n".join(todo) or "Nothing left to replace."))


sys.stdout.reconfigure(encoding="utf-8")
p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
s = p.add_subparsers(required=True)
c = s.add_parser("find"); c.set_defaults(run=find)
c.add_argument("library"); c.add_argument("query", nargs="+", help="regexes separated by spaces; a path must match them all")
c.add_argument("--not", dest="exclude"); c.add_argument("--max", type=int, default=40); c.add_argument("--measure", action="store_true")
c = s.add_parser("build"); c.set_defaults(run=build); c.add_argument("library"); c.add_argument("folder")
c = s.add_parser("next"); c.set_defaults(run=next_round); c.add_argument("folder"); c.add_argument("picks"); c.add_argument("new_folder")
a = p.parse_args(); a.run(a)
