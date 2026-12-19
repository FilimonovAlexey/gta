"""Оригинальные партия синтезаторов, ударные и шумы Miami Brawl.

Для пересборки из корня проекта достаточно Python с numpy, scipy и soundfile.
В самой игре воспроизводятся готовые файлы, синтез в реальном времени не нужен.
"""
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

OUT = Path(__file__).resolve().parents[1] / "assets/audio"
SR = 32000
RNG = np.random.default_rng(81)
TAU = 2 * np.pi
sin = np.sin


def times(seconds):
    return np.arange(round(seconds * SR)) / SR


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def noise(t, lo, hi):
    filt = butter(3, [lo, hi], btype="bandpass", fs=SR, output="sos")
    n = sosfilt(filt, RNG.standard_normal(len(t)))
    return n / n.std()


def env(t, attack, decay, release=0.02):
    return np.minimum(t / attack, 1) * np.exp(-t / decay) * np.minimum((t[-1] - t) / release, 1)


def sweep(t, low, high, k):
    return sin(TAU * (low * t + (high - low) * k * (1 - np.exp(-t / k))))


def save(group, name, sig, peak=0.90):
    path = OUT / group
    path.mkdir(exist_ok=True)
    audio = sig - sig.mean(axis=0)
    audio *= peak / np.max(np.abs(audio))
    ext = ".wav" if group == "sfx" else ".ogg"
    with sf.SoundFile(path / (name + ext), "w", SR, 1 if audio.ndim == 1 else 2) as output:
        for start in range(0, len(audio), 8192):
            output.write(audio[start:start + 8192])
    assert sf.info(path / (name + ext)).frames == len(audio)
    print(name, len(audio), flush=True)


def place(buf, pos, clip, volume=1, pan=0):
    # Хвосты реверберации и нот переносятся через границу петли.
    start = round(pos * SR) % len(buf)
    n = min(len(clip), len(buf) - start)
    track = clip * volume
    if buf.ndim == 2:
        track = track[:, None] * np.sqrt([1 - pan, 1 + pan])
    buf[start:start + n] += track[:n]
    buf[:len(clip) - n] += track[n:]


def effects():
    t = times(0.68)
    for i, name in enumerate(["hit", "kick", "smash", "land", "step"]):
        w = [1, 1.25, 1.7, 1.36, 0.58][i]
        low = sweep(t, 51 / w, 236 / w, 0.029 * w) * env(t, 0.002, 0.063 * w)
        pop = noise(t, 980, 8200) * env(t, 0.0008, 0.013 * w) * (0.53 if i < 3 else 0.15)
        snap = noise(t, 112, 820) * env(t, 0.001, 0.056 * w)
        sig = np.tanh(1.35 * (low + pop + 0.38 * snap))
        if name == "smash":
            sig += 0.32 * np.roll(sig, int(0.072 * SR))
        save("sfx", name, sig)
    for name, f in [("shield", 610), ("steel", 359)]:
        chime = sum(sin(TAU * f * r * t) * env(t, 0.001, 0.29 / r) / r**0.5
                    for r in (1, 1.49, 2.37, 3.8, 6.52))
        save("sfx", name, np.tanh(0.43 * chime + noise(t, 170, 7600) * env(t, 0.001, 0.035)))
    crack = np.zeros_like(t)
    for i in range(14):
        place(crack, RNG.uniform(0, 0.24), (noise(t, 410, 3900) * 0.35 +
              sin(t * TAU * RNG.uniform(120, 560))) * env(t, 0.001, 0.048), 1 / (1 + 0.2 * i))
    save("sfx", "wood", np.tanh(crack))
    save("sfx", "swing", (noise(t, 340, 2300) + noise(t, 100, 530)) *
         np.exp(-((t - 0.068) / 0.039)**2) * env(t, 0.01, 0.21))
    t = times(1.48)
    gate = (noise(t, 170, 2170) * 0.13 + sin(TAU * (t * 382 + 4 * sin(8 * t))) * 0.09) * (
        sin(57 * t) * 0.25 + 0.9) * env(t, 0.14, 2, 0.37)
    for when in [0, 0.08, 1.08, 1.19]:
        place(gate, when, (noise(t, 200, 3200) + sweep(t, 95, 325, 0.041)) *
              env(t, 0.002, 0.061), 0.75)
    save("sfx", "gate", np.tanh(gate))
    pitch = TAU * (142 * t - 6 * np.log(np.cosh((t - 0.71) * 5)))
    engine = sum(sin(pitch * h) / h for h in range(1, 9))
    save("sfx", "pass", (engine + 0.25 * noise(t, 120, 1650)) *
         np.exp(-((t - 0.72) / 0.38)**2) * env(t, 0.18, 4, 0.14))
    for name, melody in {"cash": [88, 95], "health": [74, 81, 86], "move": [74],
                         "accept": [69, 74], "revive": [62, 69, 74, 77, 81],
                         "clear": [62, 65, 69, 74, 77, 81, 86], "ko": [57, 53, 50, 38]}.items():
        signal = np.zeros_like(t)
        for i, note in enumerate(melody):
            p = TAU * t * hz(note)
            voice = sin(p + 1.1 * np.exp(-18 * t) * sin(2 * p)) + 0.21 * sin(2.007 * p)
            place(signal, i * (0.16 if name == "ko" else 0.083), voice * env(t, 0.003,
                  0.034 if name == "move" else (0.27 if name == "ko" else 0.118)))
        save("sfx", name, signal)


def ambience():
    t = times(14)
    for stage in ("cellblock", "yard", "everglades", "ocean_drive", "port"):
        out = np.zeros((len(t), 2))
        for ch in range(2):
            air = noise(t, 55, 340) + noise(t, 410, 1900) * 0.17
            out[:, ch] = air * (0.37 + 0.13 * sin(TAU * t / 7 + ch)) * np.minimum(
                np.minimum(t, t[-1] - t) / 0.15, 1)
        if stage == "cellblock":
            out += (0.2 * sin(TAU * 60 * t) + 0.144 * sin(TAU * 120 * t))[:, None]
            for pos in [0.42, 2.9, 3.29, 6.3, 12.2]:
                d = times(1.2)
                drip = sweep(d, 1660, 790, 0.028) * env(d, 0.003, 0.052)
                for k in range(4):
                    place(out, pos + k * 0.128, drip, 0.42 * 0.5**k, (-1)**k * 0.52)
        if stage in ("yard", "ocean_drive"):
            siren = sin(TAU * (568 * t + 43 * sin(t * 2.15)))
            place(out, 1, siren * np.exp(-((t - 4.0) / 1.8)**2), 0.36, 0.47)
            for pos in [1.2, 6.9, 10.3]:
                d = times(3)
                place(out, pos, noise(d, 100, 850) * np.sin(np.pi * d / 3)**4, 0.38, -0.45)
        if stage == "everglades":
            for k in range(33):
                d = times(0.78)
                chirp = sin(TAU * RNG.uniform(2800, 4300) * d) * (0.5 + 0.5 * sin(TAU * 23 * d))**3
                place(out, RNG.uniform(0, 14), chirp * env(d, 0.05, 0.31), 0.74, RNG.uniform(-0.9, 0.9))
        if stage in ("port", "everglades"):
            for ch in range(2):
                out[:, ch] += noise(t, 190, 3900) * 0.55 * sin(np.pi * t / 3.5)**4
            if stage == "port":
                horn = sin(TAU * 116 * t) + 0.53 * sin(TAU * 174.3 * t)
                out += (0.74 * horn * np.exp(-((t - 4.1) / 0.75)**4))[:, None]
        save("ambience", stage, out, 0.69)


# Основной мотив и его ответы в полутонах от тоники. Ритм в шестнадцатых.
MELODY = [[(0, 12, 3), (6, 15, 2), (9, 19, 3), (14, 17, 2)],
          [(0, 15, 6), (9, 12, 2), (12, 10, 2)],
          [(0, 7, 2), (3, 10, 2), (6, 12, 5), (12, 14, 3)],
          [(0, 10, 4), (6, 7, 2), (11, 5, 3)]]
VOICINGS = {0: [0, 3, 7, 14], -4: [-4, 0, 3, 7], -2: [-2, 2, 5, 10],
            -5: [-5, 0, 3, 7], 3: [3, 7, 10, 12], -7: [-7, 0, 3, 5]}


def score(name, bpm, root, progression, mode):
    step = 15 / bpm
    out = np.zeros((round(SR * step * 256), 2))
    t = times(0.58)
    kick = np.tanh(1.6 * sweep(t, 48, 191, 0.022) * env(t, 0.001, 0.105) +
                   0.21 * noise(t, 800, 4700) * env(t, 0.0004, 0.008))
    snare = noise(t, 940, 8900) * env(t, 0.001, 0.109)
    snare = 0.49 * snare + np.roll(snare, 448) * 0.22 + sweep(t, 171, 307, 0.029) * env(t, 0.001, 0.064)
    hats = [noise(t, 6400, 12900) * env(t, 0.001, d) for d in (0.016, 0.065)]
    for bar in range(16):
        start = bar * 16
        chord = progression[bar % len(progression)]
        for k in range(16):
            pos = (start + k) * step
            if k in ([0, 6, 10] if mode == 2 else [0, 4, 8, 12]):
                place(out, pos, kick, 0.78)
            if k in (4, 12) or (bar % 8 == 7 and k in (14, 15)):
                place(out, pos, snare, 0.56 if k < 14 else 0.32, -0.07)
                place(out, pos + 0.08, snare, 0.09, 0.56)
            if k % 2 == 0 or (bar % 4 == 3):
                place(out, pos + 0.003 * (k % 2), hats[int(k % 4 == 2 and bar % 4 != 0)],
                      0.119 if k % 4 == 2 else 0.067, (-1)**(k // 2) * 0.36)
            if k in [0, 2, 3, 6, 8, 10, 12, 14]:
                f = hz(root + chord + (12 if k in (3, 10) else 0))
                d = times(step * (0.84 if k in (2, 3) else 1.88))
                p = TAU * f * d
                bass = np.tanh(1.05 * sin(p) + 0.32 * sin(2 * p) + 0.28 * sin(3 * p) * np.exp(-27 * d))
                place(out, pos, bass * env(d, 0.006, 0.24, 0.042), 0.35 if k % 4 == 0 else 0.63)
        d = times(19 * step)
        for i, note in enumerate(VOICINGS[chord]):
            f = hz(root + 24 + note)
            for side in [-1, 1]:
                p = TAU * f * d * (1 + side * 0.0025)
                pad = sum(sin(h * p) / h**1.65 for h in range(1, 6))
                place(out, start * step, pad * env(d, 0.19, 4, 0.56), 0.086, side * 0.76)
            if bar < 8 or bar > 11:
                d2 = times(0.59)
                arp = sin(TAU * d2 * f * 2 + np.exp(-19 * d2) * sin(TAU * d2 * f * 6))
                for k in [i * 2, 8 + i * 2]:
                    place(out, (start + k) * step, arp * env(d2, 0.002, 0.108), 0.13, i * 0.4 - 0.6)
        if bar >= 4 or mode == 0:
            for k, offset, length in MELODY[(bar + mode) % 4]:
                d = times(step * length + 0.22)
                note = root + 12 + offset + (12 if bar >= 12 else 0)
                f = hz(note)
                p = TAU * f * d + 0.075 * sin(32 * d) + 0.11 * sin(9 * d)
                lead = sin(p + 1.17 * np.exp(-7 * d) * sin(2 * p)) + 0.31 * sin(2.005 * p) + 0.18 * sin(3 * p)
                lead *= env(d, 0.023, 0.61, 0.22)
                for echo in range(4):
                    place(out, (start + k + echo * 3) * step, lead, 0.29 * 0.38**echo, [0, 0.65, -0.65, 0.2][echo])
    save("music", name, np.tanh(out * 0.86))


def campaign():
    """Двойной гудок, тревога, удар по причалу и две темы финала."""
    t = times(1.08)
    horn = (sin(388 * TAU * t) + 0.7 * sin(493 * TAU * t)) * env(t, 0.015, 0.32)
    save("sfx", "horn", horn + np.roll(horn, int(SR * 0.28)))
    alarm = sin(TAU * (614 * t + 31 * np.sin(13 * t)))
    save("sfx", "alert", alarm * env(t, 0.05, 0.48, 0.19))
    save("sfx", "quake", np.tanh(1.8 * sweep(t, 45, 204, 0.033) * env(t, 0.002, 0.19)
                                + 0.82 * noise(t, 67, 1500) * env(t, 0.001, 0.24)
                                + 0.41 * noise(t, 1500, 6720) * env(t, 0.002, 0.061)))
    score("showdown", 138, 36, [0, -5, 0, -4, 0, -7, -4, -2], 3)
    score("freedom", 96, 43, [3, -4, 0, -2, 3, -2, -4, 0], 0)


def impact_effects():
    # Короткий треск, затем россыпь звенящих осколков.
    rng = np.random.default_rng(394)
    t = times(.72)
    glass = np.diff(rng.standard_normal(len(t)), prepend=0) * env(t, .001, .035)
    for delay, freq in zip(rng.uniform(0, .42, 42), rng.uniform(1660, 9500, 42)):
        u = np.maximum(t - delay, 0)
        glass += sin(TAU * freq * u) * env(u, .002, .042) * (.55 - delay)
    save("sfx", "glass", glass)
    t = times(.62)
    bass = sweep(t, 48, 289, .044) * env(t, .003, .19)
    save("sfx", "finish", bass + .28 * sin(TAU * 95 * t) * env(t, .044, .17))


def specialist_effects():
    # Отдельная последовательность шума не меняет старые партии при пересборке.
    rng = np.random.default_rng(533)
    t = times(.38)
    spark = np.diff(rng.standard_normal(len(t)), prepend=0) * (.1 + .9 * (sin(TAU * 29 * t) > .6))
    save("sfx", "zap", (.3 * spark + sin(TAU * (124 * t + .25 * sin(TAU * 64 * t))))
         * env(t, .004, .18))
    t = times(.57)
    pop = (.8 * rng.standard_normal(len(t)) + sweep(t, 80, 620, .008)) * env(t, .0008, .042)
    save("sfx", "shot", pop + .41 * np.roll(pop, 3650) + .15 * np.roll(pop, 7920))
    t = times(.46)
    marker = sin(TAU * 1335 * t) * env(t, .004, .044)
    save("sfx", "scope", marker + np.roll(marker, 6120))
    t = times(.62)
    pulse = sweep(t, 96, 253, .06) + .54 * sweep(t, 189, 496, .06)
    bark = (np.tanh(pulse * 2.1) + .12 * rng.standard_normal(len(t))) * env(t, .012, .067)
    save("sfx", "bark", bark + .67 * np.roll(bark, 7560))
    t = times(.7)
    chime = sum(sin(TAU * f * t) * env(t, .004, .22) for f in (784, 1175, 1568, 2349))
    save("sfx", "parry", chime + rng.standard_normal(len(t)) * env(t, .002, .015))
    t = times(.83)
    base = np.tanh(2.9 * sweep(t, 39, 342, .027)) * env(t, .003, .21)
    crack = rng.standard_normal(len(t)) * env(t, .002, .098)
    save("sfx", "blast", base + .66 * crack + .45 * np.roll(crack, 4090))


if __name__ == "__main__":
    specialist_effects()
    impact_effects()
    effects()
    ambience()
    score("escape", 116, 38, [0, -4, -5, -2, 0, -4, -7, -2], 1)
    score("coast", 110, 41, [0, -2, -4, -5, 3, -2, -4, -2], 0)
    score("docks", 126, 40, [0, 0, -5, -4, 0, 3, -4, -2], 2)
    campaign()
