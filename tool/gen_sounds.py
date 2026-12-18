#!/usr/bin/env python3
"""Synthesizes Flaszki's sound effects (PRD §6) into assets/audio/*.ogg.

Own work, CC BY 4.0 (ADR 0003). Deterministic: fixed seeds; re-run after
changing a recipe and commit the OGGs.

Needs numpy and ffmpeg (Vorbis encoder). Usage: python3 tool/gen_sounds.py
[name ...] (default: all)
"""

import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")


def t_axis(dur):
    return np.arange(int(SR * dur)) / SR


def band(x, lo, hi):
    """Zero-phase FFT band-pass."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(spec, len(x))


def fade(x, ms=4):
    """Short fade-in/out so files start and end at zero."""
    n = min(len(x) // 2, int(SR * ms / 1000))
    ramp = np.linspace(0, 1, n)
    x = x.copy()
    x[:n] *= ramp
    x[-n:] *= ramp[::-1]
    return x


def norm(x, peak):
    return fade(x / np.max(np.abs(x)) * peak)


def bell(f0, dur, ratios, amps, decay, t0=0.0, total=None):
    t = t_axis(total or dur)
    x = np.zeros_like(t)
    tt = t - t0
    on = tt >= 0
    for r, a in zip(ratios, amps):
        x[on] += a * np.sin(2 * np.pi * f0 * r * tt[on]) * np.exp(-decay * r**0.5 * tt[on])
    return x


def clink(v):
    f0 = [2650, 2950, 3250][v]
    x = bell(f0, 0.35, [1, 2.76, 5.40], [1, 0.45, 0.2], 16)
    click = np.random.default_rng(10 + v).standard_normal(len(x)) * np.exp(-t_axis(0.35) * 900)
    return norm(x + 0.3 * band(click, 3000, 12000), 0.45)


def bubble(f0, dur, rise):
    t = t_axis(dur)
    phase = 2 * np.pi * np.cumsum(f0 * (1 + rise * t / dur)) / SR
    return np.sin(phase) * np.exp(-t * 22) * (1 - np.exp(-t * 600))


def glug(v):
    dur = 0.24
    f0 = [190, 225, 260][v]
    rng = np.random.default_rng(20 + v)
    x = bubble(f0, dur, 1.6)
    late = bubble(f0 * 1.35, dur - 0.06, 1.2)
    x[int(0.06 * SR) : int(0.06 * SR) + len(late)] += 0.6 * late
    splash = band(rng.standard_normal(len(x)), 900, 5000) * np.exp(-t_axis(dur) * 30)
    return norm(x + 0.12 * splash / np.max(np.abs(splash)), 0.6)


def invalid():
    t = t_axis(0.13)
    x = np.sin(2 * np.pi * 120 * t) * np.exp(-t * 45)
    noise = band(np.random.default_rng(30).standard_normal(len(t)), 80, 900) * np.exp(-t * 80)
    return norm(x + 0.4 * noise / np.max(np.abs(noise)), 0.5)


def cork_pop(v):
    dur = 0.16
    t = t_axis(dur)
    f0 = [560, 640, 720][v]
    f = f0 * (1 + 0.6 * np.exp(-t * 60))
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 55)
    burst = band(np.random.default_rng(40 + v).standard_normal(len(t)), 1500, 9000) * np.exp(-t * 400)
    return norm(tone + 0.5 * burst / np.max(np.abs(burst)), 0.6)


def orb_chime():
    x = bell(1046.5, 0.8, [1, 2.0, 3.01, 4.17], [1, 0.35, 0.18, 0.08], 4.5)
    return norm(x, 0.4)


def cork_squeak(v):
    dur = [0.2, 0.17, 0.23][v]
    t = t_axis(dur)
    f0, rise, wob = [(1350, 250, 38), (1500, 180, 44), (1220, 300, 33)][v]
    f = f0 + rise * t / dur + 120 * np.sin(2 * np.pi * wob * t)
    env = np.minimum(1, t / 0.03) * np.minimum(1, (dur - t) / 0.06)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * env
    x += 0.3 * np.sin(2 * np.pi * 2 * np.cumsum(f) / SR) * env
    return norm(x, 0.3)


def solved_arpeggio():
    total = 1.5
    notes = [523.25, 659.25, 783.99, 1046.5]  # C5 E5 G5 C6
    x = sum(
        bell(f, total, [1, 2.0, 3.01], [1, 0.3, 0.12], 3.2, t0=0.14 * i, total=total)
        for i, f in enumerate(notes)
    )
    return norm(x, 0.45)


def undo_swish():
    dur = 0.32
    t = t_axis(dur)
    rng = np.random.default_rng(60)
    noise = rng.standard_normal(len(t))
    # Sweep the band down over time: mix of high→low bands with moving weights.
    hi = band(noise, 2500, 7000)
    lo = band(noise, 500, 2500)
    w = t / dur
    x = (hi * (1 - w) + lo * w)
    env = (t / dur) ** 2.2  # reverse swell
    env[-int(0.03 * SR) :] *= np.linspace(1, 0, int(0.03 * SR))
    return norm(x * env, 0.35)


def glass_shimmer(v):
    """Hidden Layer reveal (PRD v1.1 §5): a soft glass shimmer, not a ping.

    A cluster of rubbed-glass partials (inharmonic wine-glass ratios), each a
    slightly detuned pair so it beats and shimmers, entering one after
    another on a rising sweep, over a breath of high band-passed air. Soft
    attack, ~0.7 s tail.
    """
    dur = 0.75
    t = t_axis(dur)
    rng = np.random.default_rng(70 + v)
    f0 = [1480, 1660, 1320][v]
    ratios = [1, 1.52, 2.27, 2.93, 3.81]
    x = np.zeros_like(t)
    for k, r in enumerate(ratios):
        on = 0.012 + k * 0.045 + rng.uniform(0, 0.015)
        tt = np.maximum(t - on, 0)
        env = (1 - np.exp(-tt / 0.018)) * np.exp(-tt * (5.5 + 1.8 * k)) * (t >= on)
        beat = 2.5 + 1.5 * k + rng.uniform(-0.5, 0.5)
        f = f0 * r
        pair = np.sin(2 * np.pi * f * tt) + np.sin(2 * np.pi * (f + beat) * tt + rng.uniform(0, 6.28))
        x += pair * env * (0.75 ** k)
    air = band(rng.standard_normal(len(t)), 5000, 12000)
    air_env = np.sin(np.pi * np.minimum(t / 0.35, 1)) ** 2
    x += 0.08 * air * air_env / np.max(np.abs(air))
    return norm(x, 0.3)


def ice_tick(v):
    """Obstacle warning (PRD v1.2 §7): an ice double tick, two short bright
    glassy ticks 0.1 s apart."""
    total = 0.26
    f0 = [1900, 2080][v]
    rng = np.random.default_rng(80 + v)
    x = np.zeros_like(t_axis(total))
    for i, t0 in enumerate([0.0, 0.1]):
        x += (0.85 if i else 1) * bell(f0 * (1 + 0.03 * i), total, [1, 2.41, 3.93], [1, 0.4, 0.2], 60, t0=t0, total=total)
        click = rng.standard_normal(len(x)) * np.exp(-np.maximum(t_axis(total) - t0, 0) * 1500) * (t_axis(total) >= t0)
        x += 0.25 * band(click, 4000, 14000)
    return norm(x, 0.4)


def ice_crack(v):
    """Frozen strike (PRD v1.2 §7): a sharp ice crack (a burst of crackles)
    and a high shimmer that sinks a little as it fades."""
    dur = 0.75
    t = t_axis(dur)
    rng = np.random.default_rng(90 + v)
    crack = np.zeros_like(t)
    for _ in range(9):
        t0 = rng.uniform(0, 0.07)
        tt = np.maximum(t - t0, 0)
        crack += rng.uniform(0.4, 1) * rng.standard_normal(len(t)) * np.exp(-tt * rng.uniform(120, 260)) * (t >= t0)
    crack = band(crack, 2200, 15000)
    shimmer = np.zeros_like(t)
    f0 = [2600, 2750, 2450][v]
    for k, r in enumerate([1, 1.21, 1.5]):
        on = 0.02 + 0.03 * k
        tt = np.maximum(t - on, 0)
        f = f0 * r * (1 - 0.15 * tt / dur)
        shimmer += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 6) * (1 - np.exp(-tt / 0.01)) * (t >= on)
    x = crack / np.max(np.abs(crack)) + 0.35 * shimmer / np.max(np.abs(shimmer))
    return norm(x, 0.5)


def drips(v):
    """Release (PRD v1.2 §7): three falling drips, each a short plink whose
    pitch rises (a water drop), lower each time."""
    total = 0.62
    t = t_axis(total)
    base = [[1700, 1420, 1180], [1600, 1350, 1120]][v]
    x = np.zeros_like(t)
    for i, f0 in enumerate(base):
        t0 = 0.14 * i + 0.01 * v
        tt = np.maximum(t - t0, 0)
        f = f0 * (1 + 0.5 * (1 - np.exp(-tt * 40)))
        ph = 2 * np.pi * np.cumsum(f * (t >= t0)) / SR
        x += np.sin(ph) * np.exp(-tt * 28) * (1 - np.exp(-tt / 0.002)) * (t >= t0) * (1 - 0.15 * i)
    return norm(x, 0.4)


def ice_clink(v):
    """Tap on something frozen (PRD v1.2 §5.6): a short ice clink, lower and
    drier than the Select clink."""
    dur = 0.18
    f0 = [1150, 1240, 1080][v]
    x = bell(f0, dur, [1, 1.5, 2.83], [1, 0.6, 0.25], 30)
    click = np.random.default_rng(100 + v).standard_normal(len(x)) * np.exp(-t_axis(dur) * 700)
    return norm(x + 0.35 * band(click, 3000, 12000), 0.45)


def whoosh(v):
    """Shuffle strike (PRD v1.2 §7): an airy whoosh over the ~0.8 s flight,
    its band sweeping up as the Flasks lift and back down as they land."""
    dur = 0.8
    t = t_axis(dur)
    rng = np.random.default_rng(110 + v)
    noise = rng.standard_normal(len(t))
    lo, mid, hi = band(noise, 250, 900), band(noise, 900, 2400), band(noise, 2400, 6000)
    arc = np.sin(np.pi * t / dur)  # 0 → 1 → 0 with the flight
    peak = [0.45, 0.5][v]
    up = np.clip(arc / peak, 0, 1) if v == 0 else arc
    x = lo * (1 - up) + mid * up + 0.5 * hi * up**3
    env = np.sin(np.pi * np.minimum(t / dur, 1)) ** 1.6
    return norm(x * env, 0.35)


SOUNDS = {
    "select_1": lambda: clink(0),
    "select_2": lambda: clink(1),
    "select_3": lambda: clink(2),
    "pour_1": lambda: glug(0),
    "pour_2": lambda: glug(1),
    "pour_3": lambda: glug(2),
    "invalid_1": invalid,
    "seal_1": lambda: cork_pop(0),
    "seal_2": lambda: cork_pop(1),
    "seal_3": lambda: cork_pop(2),
    "queueAdvance_1": orb_chime,
    "waitingCork_1": lambda: cork_squeak(0),
    "waitingCork_2": lambda: cork_squeak(1),
    "waitingCork_3": lambda: cork_squeak(2),
    "solved_1": solved_arpeggio,
    "undo_1": undo_swish,
    "reveal_1": lambda: glass_shimmer(0),
    "reveal_2": lambda: glass_shimmer(1),
    "reveal_3": lambda: glass_shimmer(2),
    "obstacleWarning_1": lambda: ice_tick(0),
    "obstacleWarning_2": lambda: ice_tick(1),
    "freeze_1": lambda: ice_crack(0),
    "freeze_2": lambda: ice_crack(1),
    "freeze_3": lambda: ice_crack(2),
    "thaw_1": lambda: drips(0),
    "thaw_2": lambda: drips(1),
    "frozenTap_1": lambda: ice_clink(0),
    "frozenTap_2": lambda: ice_clink(1),
    "frozenTap_3": lambda: ice_clink(2),
    "shuffle_1": lambda: whoosh(0),
    "shuffle_2": lambda: whoosh(1),
}


def write_ogg(name, x):
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    stereo = np.repeat(pcm[:, None], 2, axis=1)  # ffmpeg's vorbis encoder wants stereo
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "x.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(stereo.tobytes())
        out = os.path.join(OUT, name + ".ogg")
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-map_metadata", "-1",
             "-fflags", "+bitexact", "-flags:a", "+bitexact",
             "-c:a", "vorbis", "-strict", "-2", "-q:a", "6", out],
            check=True,
        )


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]  # optional: names to (re)generate, e.g. freeze_1
    for name, make in SOUNDS.items():
        if only and name not in only:
            continue
        write_ogg(name, make())
        print(name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
