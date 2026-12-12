#!/usr/bin/env python3
"""Installs and levels the Dec 13 playtest audio pack (veyra-playtest-audio.zip).

    python3 tools/once/install_playtest_audio.py <unzipped pack folder> <keys.tsv> [--dry-run]

keys.tsv: `godot --headless --path . -s res://tools/dump_sound_keys.gd | grep ^KEY`.
- Only keys SoundCatalog knows are installed; files the game already ships are never
  overwritten (they are levelled with SfxDef / MusicTrackDef volumes instead).
- Sound effects: mono, 16-bit, 44.1 kHz; leading silence trimmed; cut to 3 s with a
  fade (roars 6 s, mastered 5 s, stings longer); levelled to -16 LUFS (UI -19), true
  peak at most -1 dBTP (the gain is lowered rather than limited when a peak would pass).
- Music -20 LUFS, ambience -26 LUFS, OGG Vorbis q6, 44.1 kHz stereo; loops get the
  last second(s) crossfaded into their start so the loop point has no click.
- Stings (music_sting_*) become the world_act_complete / world_party_wipe sounds.
Needs ffmpeg, numpy, soundfile, pyloudnorm, scipy. Prints a CSV report.
"""
import csv, os, re, subprocess, sys, tempfile
import numpy as np, soundfile as sf, pyloudnorm as pyln
from scipy.signal import resample_poly

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SR = 44100

# Pack music / ambience file -> (destination under audio/, kind)
MAP = {
    "audio/music/music_explore_generic.ogg": ("music/music_explore_generic.ogg", "music"),
    "audio/music/music_combat_generic.ogg": ("music/music_combat_generic.ogg", "music"),
    "audio/music/music_town_deepcut.ogg": ("music/music_town_deepcut.ogg", "music"),
    "audio/music/music_boss_golem.ogg": ("music/music_boss_golem.ogg", "music"),
    "audio/music/music_dungeon_drowneddig.ogg": ("music/music_dungeon_drowneddig.ogg", "music"),
    "audio/music/music_boss_riverwyrm.ogg": ("music/music_boss_riverwyrm.ogg", "music"),
    "audio/music/music_sting_victory.ogg": ("sfx/world/world_act_complete.wav", "sting:20"),
    "audio/music/music_sting_defeat.ogg": ("sfx/world/world_party_wipe.wav", "sting:12"),
    "audio/ambience/ambience_deepcut.ogg": ("ambience/ambience_deepcut.ogg", "ambience"),
    "audio/ambience/ambience_windsteppe.ogg": ("ambience/ambience_windsteppe.ogg", "ambience"),
    "audio/ambience/ambience_lowlands.ogg": ("ambience/ambience_river_lowlands.ogg", "ambience"),
    "audio/ambience/ambience_greenfields.ogg": ("ambience/ambience_greenfields.ogg", "ambience"),
    "audio/ambience/ambience_town.ogg": ("ambience/ambience_town.ogg", "ambience"),
    # "Loopable Dungeon Ambience": the testing grounds are retired; it fills the Silent Shaft.
    "audio/ambience/ambience_enemy_testing.ogg": ("ambience/ambience_silent_shaft.ogg", "ambience"),
}
TARGET = {"sfx": -16.0, "ui": -19.0, "music": -20.0, "ambience": -26.0, "sting": -16.0}
PEAK = {"sfx": -1.0, "ui": -1.0, "music": -1.0, "ambience": -3.0, "sting": -1.0}


def decode(path):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as t:
        tmp = t.name
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-ar", str(SR), "-c:a", "pcm_f32le", tmp], check=True)
    data, sr = sf.read(tmp, always_2d=True, dtype="float32")
    os.unlink(tmp)
    return data


def loudness(x):
    meter = pyln.Meter(SR)
    y = x
    while y.shape[0] < SR:  # short one-shots: measured as if repeated (gating needs 0.4 s blocks)
        y = np.concatenate([y, x])
    with np.errstate(divide="ignore"):
        return meter.integrated_loudness(y)


def true_peak_db(x):
    up = resample_poly(x, 4, 1, axis=0)
    p = float(np.max(np.abs(up))) if up.size else 0.0
    return 20 * np.log10(max(p, 1e-9))


def trim_lead(x, thresh_db=-50.0):
    mono = np.max(np.abs(x), axis=1)
    idx = np.nonzero(mono > 10 ** (thresh_db / 20))[0]
    if idx.size == 0:
        return x
    start = max(int(idx[0]) - int(0.002 * SR), 0)  # keep 2 ms before the onset
    return x[start:]


def trim_tail(x, thresh_db=-60.0):
    mono = np.max(np.abs(x), axis=1)
    idx = np.nonzero(mono > 10 ** (thresh_db / 20))[0]
    return x if idx.size == 0 else x[: int(idx[-1]) + 1]


def fade(x, fin=0.0, fout=0.0):
    x = x.copy()
    n = int(fin * SR)
    if n:
        x[:n] *= np.linspace(0, 1, n)[:, None]
    n = min(int(fout * SR), x.shape[0])
    if n:
        x[-n:] *= np.linspace(1, 0, n)[:, None]
    return x


def loop_crossfade(x, seconds):
    """The last `seconds` faded into the start (equal power) and dropped: seamless loop."""
    n = min(int(seconds * SR), x.shape[0] // 4)
    head, body, tail = x[:n], x[n:-n], x[-n:]
    t = np.linspace(0, np.pi / 2, n)[:, None]
    blended = head * np.sin(t) + tail * np.cos(t)
    return np.concatenate([blended, body])


def limit(x, ceiling_db, release=0.05, lookahead=0.003):
    """A lookahead peak limiter: gain follows the peaks with instant attack (ahead of
    them) and a smooth release, so transients are held under `ceiling_db`."""
    ceil = 10 ** (ceiling_db / 20)
    peak = np.max(np.abs(x), axis=1)
    need = np.minimum(1.0, ceil / np.maximum(peak, 1e-9))
    la = max(int(lookahead * SR), 1)
    # The lowest gain needed within the lookahead window ahead of each sample.
    padded = np.concatenate([need, np.ones(la)])
    ahead = np.lib.stride_tricks.sliding_window_view(padded, la + 1).min(axis=1)[: need.size]
    g = np.empty_like(ahead)
    coef = np.exp(-1.0 / (release * SR))
    cur = 1.0
    for i, a in enumerate(ahead):  # attack at once, release smoothly
        cur = a if a < cur else a + (cur - a) * coef
        g[i] = cur
    return x * g[:, None]


MAX_LIMIT_DB = 8.0  # never squash a sound by more than this to reach the target


def level(x, kind):
    """Gain to the bus target; peaks that would pass the ceiling are limited (at most
    MAX_LIMIT_DB of gain reduction), then the whole is checked again (true peak)."""
    lufs = loudness(x)
    ceiling = PEAK[kind]
    gain = TARGET[kind] - lufs
    headroom = ceiling - 0.5 - 20 * np.log10(max(float(np.max(np.abs(x))), 1e-9))
    gain = min(gain, headroom + MAX_LIMIT_DB)
    y = x * (10 ** (gain / 20))
    for _ in range(3):
        y = limit(y, ceiling - 0.5)
        tp = true_peak_db(y)
        if tp > ceiling:
            y *= 10 ** ((ceiling - tp) / 20)
        now = loudness(y)
        if abs(now - TARGET[kind]) < 0.5 or now > TARGET[kind]:
            break
        extra = min(TARGET[kind] - now, 3.0)
        y *= 10 ** (extra / 20)
        gain += extra
    tp = true_peak_db(y)
    if tp > ceiling:
        y *= 10 ** ((ceiling - tp) / 20)
    return y, lufs, gain


def max_len(key):
    if key.startswith("music_sting"):
        return None
    if re.search(r"_(aggro|enrage|wake|roar)$", key):
        return 6.0
    if key in ("world_mastered", "world_level_up", "world_act_complete", "world_party_wipe"):
        return 5.0
    return 3.0


def write_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sf.write(path, np.clip(x, -1, 1), SR, subtype="PCM_16")


def write_ogg(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as t:
        tmp = t.name
    sf.write(tmp, np.clip(x, -1, 1), SR, subtype="PCM_24")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "6", path], check=True)
    os.unlink(tmp)


BASE = "origin/feature/act1-rework-tidereach"  # what the game shipped before this pack


def shipped(dest):
    rel = "audio/" + dest
    if subprocess.run(["git", "-C", REPO, "cat-file", "-e", "%s:%s" % (BASE, rel)], capture_output=True).returncode == 0:
        return True
    stem, ext = os.path.splitext(rel)  # numbered takes count too
    return subprocess.run(["git", "-C", REPO, "cat-file", "-e", "%s:%s_1%s" % (BASE, stem, ext)], capture_output=True).returncode == 0


def main():
    pack, keys_tsv = sys.argv[1], sys.argv[2]
    dry = "--dry-run" in sys.argv
    keys = {}
    for line in open(keys_tsv):
        parts = line.rstrip("\n").split("\t")
        if len(parts) >= 3:
            keys[parts[1]] = parts[2].replace("res://", "")
    rows = list(csv.DictReader(open(os.path.join(pack, "MANIFEST.csv"))))
    out = csv.writer(sys.stdout)
    out.writerow(["pack_file", "installed_as", "status", "lufs_in", "gain_db", "seconds"])
    for r in rows:
        f = r["file"]
        src = os.path.join(pack, f)
        if f in MAP:
            dest, kind = MAP[f]
        else:
            key = os.path.splitext(os.path.basename(f))[0]
            base = re.sub(r"_\d$", "", key)
            if key not in keys and base not in keys:
                out.writerow([f, "", "no catalog key", "", "", ""])
                continue
            dest = f.replace("audio/", "", 1)
            kind = "ui" if key.startswith("ui_") else "sfx"
        dest_path = os.path.join(REPO, "audio", dest)
        key = os.path.splitext(os.path.basename(dest))[0]
        if shipped(dest):
            out.writerow([f, dest, "already shipped: kept", "", "", ""])
            continue
        x = decode(src)
        if kind in ("sfx", "ui") or kind.startswith("sting"):
            sting_len = float(kind.split(":")[1]) if kind.startswith("sting") else None
            if kind.startswith("sting"):
                kind = "sting"
            else:
                x = x.mean(axis=1, keepdims=True)  # mono
            x = trim_tail(trim_lead(x))
            limit = sting_len if sting_len else max_len(key)
            if limit and x.shape[0] > limit * SR:
                x = fade(x[: int(limit * SR)], fout=2.5 if sting_len else 0.15)
            else:
                x = fade(x, fout=min(0.02, x.shape[0] / SR / 4))
            x, lufs, gain = level(x, kind)
            if not dry:
                write_wav(dest_path, x)
        else:
            x = trim_tail(trim_lead(x, -60.0), -70.0)
            x = loop_crossfade(x, 2.0 if kind == "ambience" else 1.0)
            x, lufs, gain = level(x, kind)
            if not dry:
                write_ogg(dest_path, x)
        out.writerow([f, dest, "installed", round(lufs, 1), round(gain, 1), round(x.shape[0] / SR, 2)])


if __name__ == "__main__":
    main()
