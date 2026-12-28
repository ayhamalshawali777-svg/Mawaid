#!/usr/bin/env python3
"""Makes every sound of the game except the music (needs numpy only).

    python3 tools/audio/make_sounds.py <folder>                      writes <folder>/*.wav
    godot --headless --path . -s tools/audio/pack_sounds.gd -- <folder>   stores them as res://audio/*.res

Ground rules, so that everything fits together:
  * all worksite sounds beat on the same half-second grid (audio.gd starts them on it as well), so they never stumble over each other
  * every note comes from G A B D E, which suits all three tunes
  * phone speakers play next to nothing below 250 Hz, so even deep sounds carry a body above that (see the last column of the table)
  * nothing is sharp: highs are rolled off, attacks are rounded, a short room blends things in
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 22050
AMB = 16000
rng = np.random.default_rng(7)

G4, A4, B4, D5, E5, G5, A5, B5, D6, E6, G6 = 392.0, 440.0, 493.9, 587.3, 659.3, 784.0, 880.0, 987.8, 1174.7, 1318.5, 1568.0
G3, D4, E4, B3, D3 = 196.0, 293.7, 329.6, 246.9, 146.8


# ---------------------------------------------------------------- building blocks
def silence(sec, sr=SR):
    return np.zeros(int(sec * sr))


def tt(sec, sr=SR):
    return np.arange(int(sec * sr)) / sr


def band(x, lo, hi, sr=SR, soft=0.35):
    """Smooth band-pass (periodic, so loops stay seamless)."""
    f = np.fft.rfftfreq(len(x), 1 / sr)
    lf = np.log2(np.maximum(f, 1.0))
    g = 1 / (1 + np.exp(-(lf - np.log2(max(lo, 1.0))) / (soft * 0.35)))
    g *= 1 / (1 + np.exp((lf - np.log2(hi)) / (soft * 0.35)))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def noise(sec, lo, hi, sr=SR, soft=0.35):
    x = band(rng.standard_normal(int(sec * sr)), lo, hi, sr, soft)
    return x / (np.std(x) + 1e-9) * 0.33


def add(buf, x, at, vol=1.0, sr=SR, wrap=False):
    i = int(at * sr)
    if wrap:
        idx = (i + np.arange(len(x))) % len(buf)
        np.add.at(buf, idx, x * vol)
        return
    n = min(len(x), len(buf) - i)
    if n > 0:
        buf[i:i + n] += x[:n] * vol


def modes(sec, partials, attack=0.0015):
    """A struck object: (frequency, level, decay per second)."""
    t = tt(sec)
    y = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-d * t) for f, a, d in partials)
    return y * np.minimum(1, t / attack)


def room(x, sec=0.22, wet=0.16, bright=2600, sr=SR):
    """A short, dark room."""
    n = int(sec * sr)
    ir = rng.standard_normal(n) * np.exp(-6.0 * np.arange(n) / n)
    ir = band(np.concatenate([ir, np.zeros(n)]), 150, bright, sr)[:n]
    ir /= np.sqrt(np.sum(ir ** 2))
    y = np.concatenate([x, np.zeros(n)])
    m = len(y) + n
    w = np.fft.irfft(np.fft.rfft(y, m) * np.fft.rfft(ir, m), m)[:len(y)]
    return y + w * wet


def finish(x, peak=0.5, top=5200, sr=SR, fade=0.03):
    x = band(np.concatenate([x, np.zeros(2048)]), 45, top, sr, 0.5)[:len(x)]
    e = np.ones(len(x))
    k = int(fade * sr)
    e[-k:] = np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    e[:40] = np.linspace(0, 1, 40)
    x = x * e
    return x / np.max(np.abs(x)) * peak


# ---------------------------------------------------------------- worksite: everything on the half-second grid
def knock(f, vol=1.0):
    """Hammer on a wooden beam: a hollow body, hardly any ring."""
    y = modes(0.22, [(f, 1.0, 34), (f * 2.3, 0.45, 52), (f * 3.9, 0.22, 75), (f * 0.5, 0.35, 30)])
    add(y, noise(0.02, 700, 3500) * np.exp(-tt(0.02) * 260), 0, 0.9)
    return y * vol


def hammer(k):
    b = silence(1.05)
    f = [372, 402, 351][k]
    for at, v in [[(0, 1.0), (0.25, 0.55), (0.5, 0.9)], [(0, 0.9), (0.5, 1.0), (0.75, 0.5)], [(0, 1.0), (0.5, 0.75)]][k]:
        add(b, knock(f * rng.uniform(0.97, 1.03), v), at + rng.uniform(0, 0.012))
    return finish(room(b), 0.5, 4200)


def saw():
    """A hand saw in wood: two long strokes, forward and back."""
    b = silence(1.1)
    for at, d, lo, hi, v in [(0, 0.42, 500, 2100, 1.0), (0.5, 0.42, 420, 1700, 0.8)]:
        t = tt(d)
        teeth = 0.72 + 0.28 * np.sin(2 * np.pi * (52 + 20 * np.sin(np.pi * t / d)) * t)
        add(b, noise(d, lo, hi) * np.sin(np.pi * t / d) ** 1.3 * teeth, at, v)
    return finish(room(b), 0.36, 3200)


def drill(k):
    """A cordless screwdriver: a soft whirr that slows down as the screw bites."""
    d = 0.62
    t = tt(d)
    f = [235, 262][k] * (0.75 + 0.45 * np.minimum(1, t / 0.12)) * (1 - 0.22 * (t / d) ** 3)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(ph) + 0.4 * np.sin(2 * ph + 0.6) + 0.18 * np.sin(3 * ph)
    y += noise(d, 600, 2200) * 0.5
    y *= np.minimum(1, t / 0.05) * np.minimum(1, (d - t) / 0.08)
    b = silence(0.75)
    add(b, y, 0)
    for q in (0.5, 0.56):                      # the clutch: two dull clicks
        add(b, knock(620, 0.5), q)
    return finish(room(b), 0.3, 2800)


def thump(f=58, vol=1.0, dirt=0.35, sec=0.55):
    t = tt(sec)
    fr = f * (1 + 0.9 * np.exp(-t * 32))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    y = 0.6 * np.sin(ph) * np.exp(-t * 8.5) + 0.5 * np.sin(4.1 * ph) * np.exp(-t * 14) + 0.35 * np.sin(6.3 * ph) * np.exp(-t * 20)
    return (y * np.minimum(1, t / 0.004) + noise(sec, 180, 950) * np.exp(-t * 15) * dirt * 3) * vol


def pile():
    """Driving a pile: one deep, soft blow with the frame rattling a little."""
    b = silence(1.05)
    add(b, thump(62, 1.0, 0.3, 0.8), 0)
    add(b, modes(0.5, [(318, 0.5, 10), (496, 0.3, 13), (742, 0.12, 18)]), 0.01)
    return finish(room(b, 0.35, 0.22, 1800), 0.52, 2300)


def pebbles(b, start, end, n, lo, hi, vol):
    for k in range(n):
        at = start + (end - start) * rng.random() ** 1.7
        f = rng.uniform(lo, hi)
        add(b, modes(0.07, [(f, 1, 85), (f * 1.7, 0.4, 110)]), at, vol * rng.uniform(0.3, 1.0) * (1 - 0.6 * (at - start) / (end - start)))


def demolish(k):
    """A wall comes down: a low thump, a slide of rubble, single bricks settling."""
    b = silence(1.9)
    add(b, thump([54, 60][k], 1.0, 0.5, 0.8), 0)
    d = 1.35
    t = tt(d)
    add(b, noise(d, 230, 1300) * np.exp(-t * 3.1) * np.minimum(1, t / 0.06) * (0.75 + 0.25 * np.sin(2 * np.pi * 7 * t)), 0.05, 1.2)
    pebbles(b, 0.15, 1.6, 26, 380, 1150, 0.4)
    return finish(room(b, 0.35, 0.2, 1900), 0.5, 2600)


def breaker():
    """A hydraulic breaker heard from a distance: eight even, dull blows."""
    b = silence(1.1)
    for k in range(8):
        add(b, modes(0.12, [(124, 0.7, 42), (310, 0.8, 52), (505, 0.5, 70)]), k * 0.125, 0.75 + 0.25 * (k % 2 == 0))
        add(b, noise(0.06, 300, 1700) * np.exp(-tt(0.06) * 70), k * 0.125, 0.9)
    return finish(room(b, 0.25, 0.2, 1700), 0.4, 2200)


def rock():
    """A rock gives in: three blows, a crack, stones rolling away."""
    b = silence(1.75)
    for k in range(3):
        add(b, modes(0.14, [(135, 0.7, 36), (355, 0.8, 50), (610, 0.3, 70)]), k * 0.25, 0.8)
        add(b, noise(0.05, 400, 1900) * np.exp(-tt(0.05) * 90), k * 0.25, 0.4)
    add(b, noise(0.16, 300, 2600) * np.exp(-tt(0.16) * 34), 0.75, 1.3)
    add(b, thump(70, 0.7, 0.3, 0.4), 0.75)
    pebbles(b, 0.8, 1.6, 18, 430, 1300, 0.45)
    return finish(room(b, 0.3, 0.18, 2200), 0.48, 3000)


def tree():
    """Felling a tree: two strokes of an axe, then the crown swishes down and lands."""
    b = silence(2.0)
    for at in (0, 0.5):
        add(b, knock(262, 1.0), at)
        add(b, noise(0.05, 900, 3000) * np.exp(-tt(0.05) * 80), at, 0.5)
    d = 0.85
    t = tt(d)
    add(b, noise(d, 700, 3800) * (t / d) ** 1.6 * np.exp(-np.maximum(0, t - 0.6) * 11), 0.85, 0.9)
    add(b, thump(66, 0.9, 0.3, 0.5), 1.5)
    add(b, noise(0.4, 900, 3600) * np.exp(-tt(0.4) * 9), 1.5, 0.6)
    return finish(room(b), 0.46, 4200)


def truck():
    """A lorry pulls past: a round diesel murmur that comes and goes."""
    d = 2.5
    t = tt(d)
    env = np.sin(np.pi * t / d) ** 1.5
    f = 47 + 9 * np.sin(np.pi * t / d)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(ph) + 0.7 * np.sin(2 * ph + 0.4) + 0.4 * np.sin(3 * ph + 1.1) + 0.2 * np.sin(4 * ph)
    y *= 0.82 + 0.18 * np.sin(ph / 2)
    y += 0.5 * np.sin(6 * ph + 0.5) + 0.35 * np.sin(8 * ph + 0.2) + noise(d, 220, 760) * 1.6
    return finish(y * env, 0.4, 1200, fade=0.1)


def brake():
    """Air brakes of a waiting lorry: psst."""
    d = 0.55
    t = tt(d)
    return finish(noise(d, 1100, 4200, soft=0.6) * np.minimum(1, t / 0.03) * np.exp(-t * 8), 0.22, 4200)


def horn(k):
    """A small car horn a few streets away: two short, round notes."""
    b = silence(0.75)
    f = [G4, E4][k]
    for at, d in [(0, 0.13), (0.25, 0.24)]:
        t = tt(d)
        y = sum(a * np.sin(2 * np.pi * f * m * t) for m, a in [(1, 1), (1.26, 0.8), (2, 0.25), (2.52, 0.18)])
        add(b, y * np.minimum(1, t / 0.02) * np.minimum(1, (d - t) / 0.05), at)
    return finish(room(b, 0.4, 0.4, 1500), 0.3, 1500)


# ---------------------------------------------------------------- the player's own sounds
def bell(f, sec=0.9, soft=1.0):
    """A felt mallet on a wooden bar."""
    return modes(sec, [(f, 1.0, 5.5 / soft), (f * 2.0, 0.16, 9), (f * 3.93, 0.12, 26)], 0.004)


def tune(notes, sec, wet=0.2, peak=0.4, top=4200):
    b = silence(sec)
    for at, f, v in notes:
        add(b, bell(f, min(1.1, sec - at)), at, v)
    return finish(room(b, 0.4, wet, 3000), peak, top)


def click():
    b = silence(0.07)
    add(b, modes(0.07, [(740, 1, 95), (1480, 0.25, 130)], 0.002), 0)
    return finish(b, 0.26, 3200, fade=0.01)


def place():
    """Something is set down: a soft wooden double tap."""
    b = silence(0.3)
    add(b, modes(0.2, [(G4, 1, 26), (G4 * 2.7, 0.2, 50)], 0.002), 0)
    add(b, modes(0.2, [(D5, 1, 24), (D5 * 2.7, 0.2, 50)], 0.002), 0.07, 0.9)
    return finish(room(b, 0.15, 0.12), 0.36, 3400)


def undo():
    b = silence(0.28)
    add(b, modes(0.2, [(D5, 1, 28)], 0.002), 0)
    add(b, modes(0.2, [(G4, 1, 26)], 0.002), 0.07, 0.9)
    return finish(room(b, 0.15, 0.12), 0.32, 3000)


def enter():
    """A car rolls into a bay: barely a tick."""
    return finish(modes(0.12, [(290, 1, 48), (640, 0.2, 80)], 0.003), 0.2, 1800)


def cash():
    """Paid: two small coins."""
    b = silence(0.4)
    for at, f, v in [(0, B5, 0.75), (0.075, E6, 1.0)]:
        add(b, modes(0.32, [(f, 1, 13), (f * 2.41, 0.22, 26), (f * 3.8, 0.08, 45)], 0.002), at, v)
    return finish(b, 0.15, 6000)


def crash():
    """Bump: a dull thud, bent metal, a little glass. Clear, but no explosion."""
    b = silence(0.85)
    add(b, thump(72, 1.0, 0.6, 0.5), 0)
    add(b, modes(0.5, [(311, 0.35, 11), (467, 0.28, 13), (742, 0.2, 17), (1105, 0.12, 22)]), 0.01)
    add(b, noise(0.25, 300, 2400) * np.exp(-tt(0.25) * 17), 0, 1.1)
    pebbles(b, 0.1, 0.6, 9, 1700, 3200, 0.16)
    return finish(room(b, 0.3, 0.2), 0.55, 4200)


def thunder():
    """Far away and round: a soft crack, then a rumble that rolls off in waves."""
    sec = 4.2
    t = tt(sec)
    b = noise(sec, 45, 420, soft=0.6) * np.exp(-t * 1.15) * (0.55 + 0.45 * np.sin(2 * np.pi * (0.9 * t + 0.18 * np.sin(2.3 * t))) ** 2) * np.minimum(1, t / 0.12)
    add(b, noise(0.5, 180, 1500) * np.exp(-tt(0.5) * 9) * np.minimum(1, tt(0.5) / 0.02), 0.03, 0.55)
    b *= np.minimum(1, (sec - t) / 0.8)
    return finish(room(b, 0.6, 0.35), 0.5, 1800)


def angry():
    """Somebody drives off annoyed: two low, muffled notes."""
    b = silence(0.42)
    for at, f in [(0, B3), (0.15, G3)]:
        add(b, modes(0.26, [(f, 1, 12), (f * 2, 0.45, 15), (f * 3, 0.2, 20)], 0.01), at)
    return finish(room(b, 0.2, 0.15, 1500), 0.4, 1500)


def error():
    b = silence(0.24)
    for at in (0, 0.09):
        add(b, modes(0.13, [(G3, 1, 28), (G3 * 2, 0.4, 36)], 0.004), at)
    return finish(b, 0.34, 1300)


def power(off):
    """The lights go out / come back: a hum that sinks / rises."""
    d = 0.95
    t = tt(d)
    u = t / d
    f = 210 * (1 - 0.72 * u ** 0.8) if off else 60 + 160 * u ** 0.7
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = (np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)) * np.minimum(1, t / 0.02) * (1 - u) ** (0.9 if off else 0.5)
    b = silence(1.2)
    add(b, y, 0)
    if off:
        add(b, knock(300, 0.7), 0)
    else:
        for at, n in [(0.5, D5), (0.62, G5)]:
            add(b, bell(n, 0.55), at, 0.6)
    return finish(room(b, 0.3, 0.2), 0.38, 2600)


# ---------------------------------------------------------------- tram, crane, ambulance, album
def crane():
    """An electric winch: a soft hum that climbs from D to G and stops with a small clack."""
    d = 1.35
    t = tt(d)
    f = D4 * (G4 / D4) ** np.clip(t / 0.5, 0, 1)
    f = np.where(t > 1.0, f * (1 - 0.35 * (t - 1.0) / 0.35), f)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = (np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.16 * np.sin(3 * ph)) * (1 + 0.12 * np.sin(2 * np.pi * 13 * t))
    y *= np.minimum(1, t / 0.12) * np.minimum(1, (d - t) / 0.25)
    b = silence(1.5)
    add(b, y, 0, 0.5)
    add(b, noise(d, 300, 1200) * np.minimum(1, t / 0.1) * np.minimum(1, (d - t) / 0.3), 0, 0.16)
    add(b, knock(420, 0.5), 1.2)
    return finish(room(b, 0.2, 0.14), 0.5, 2400)


def clank(k):
    """Steel laid on steel: rails and poles."""
    f = [B4, D5][k]
    b = silence(1.0)
    for at, v in [(0, 1.0), (0.13, 0.45), (0.5, 0.6)]:
        add(b, modes(0.4, [(f, 0.9, 11), (f * 2.41, 0.32, 16), (f * 3.9, 0.12, 24)], 0.002), at, v)
        add(b, knock(260, 0.5), at, v)
    return finish(room(b, 0.25, 0.2), 0.5, 3000)


def screw():
    """A ratchet turned twice."""
    b = silence(1.0)
    for s in (0, 0.5):
        for k in range(6):
            add(b, modes(0.05, [(G5, 0.6, 90), (G5 * 1.9, 0.25, 120)], 0.001), s + k * 0.045, 0.5 + 0.08 * k)
            add(b, noise(0.02, 900, 2600) * np.exp(-tt(0.02) * 150), s + k * 0.045, 0.35)
    return finish(room(b, 0.15, 0.14), 0.45, 3400)


def beep():
    """The lorry backs up: two round, quiet beeps on the beat."""
    b = silence(1.0)
    t = tt(0.24)
    y = (np.sin(2 * np.pi * B4 * t) + 0.2 * np.sin(4 * np.pi * B4 * t)) * np.minimum(1, t / 0.02) * np.minimum(1, (0.24 - t) / 0.06)
    add(b, y, 0)
    add(b, y, 0.5)
    return finish(room(b, 0.2, 0.15), 0.4, 1800)


def siren():
    """Four seconds of a far, soft two-tone siren (D and G); it loops without a seam."""
    n = 4 * AMB
    t = np.arange(n) / AMB
    s = 0.5 + 0.5 * np.tanh(6 * np.sin(2 * np.pi * t))              # one second per pair of notes
    f = G4 + (D5 - G4) * s
    f = f * 4 * np.round(np.mean(f)) / (4 * np.mean(f))              # whole number of periods: no click at the seam
    ph = 2 * np.pi * np.cumsum(f) / AMB
    y = np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
    y *= 0.75 + 0.25 * np.abs(np.sin(2 * np.pi * t))
    y = band(y, 300, 1700, AMB)
    return y / np.max(np.abs(y)) * 0.4


def siren_fire():
    """Four seconds of the deeper, slower horn of the fire engine (G and C below the ambulance); loops without a seam."""
    n = 4 * AMB
    t = np.arange(n) / AMB
    lo, hi = G4 * 0.75, G4
    s = 0.5 + 0.5 * np.tanh(9 * np.sin(2 * np.pi * t / 2))           # two seconds per pair of notes
    f = lo + (hi - lo) * s
    f = f * 4 * np.round(np.mean(f)) / (4 * np.mean(f))
    ph = 2 * np.pi * np.cumsum(f) / AMB
    y = np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.4 * np.sin(3 * ph) + 0.2 * np.sin(4 * ph) + 0.12 * np.sin(5 * ph)
    y = band(y, 260, 1900, AMB)
    return y / np.max(np.abs(y)) * 0.4


# ---------------------------------------------------------------- the city: long loops
def loop_level(n, cycles, lo=0.5, hi=1.0, phase=0.0):
    p = np.arange(n) / n
    s = 0.5 + 0.5 * np.sin(2 * np.pi * (cycles * p) + phase) * np.cos(2 * np.pi * ((cycles + 1) * p) + phase * 0.7)
    return lo + (hi - lo) * s


def car_pass(b, at, d, vol, sr=AMB):
    t = tt(d, sr)
    u = t / d
    y = noise(d, 160, 620, sr) * np.sin(np.pi * u) ** 3
    f = 68 * (1.12 - 0.24 / (1 + np.exp(-(u - 0.5) * 14)))
    y += np.sin(2 * np.pi * np.cumsum(f) / sr) * np.sin(np.pi * u) ** 3 * 0.22
    add(b, y, at, vol, sr, True)


def chirp(b, at, f, vol, sr=AMB):
    """One bird in a tree somewhere: a few short whistles."""
    for k in range(rng.integers(2, 5)):
        d = rng.uniform(0.06, 0.11)
        t = tt(d, sr)
        fr = f * (1 + 0.1 * np.sin(np.pi * t / d) * rng.choice([-1, 1]))
        add(b, np.sin(2 * np.pi * np.cumsum(fr) / sr) * np.sin(np.pi * t / d) ** 2, at + k * 0.17, vol * rng.uniform(0.6, 1), sr, True)


def city_day():
    n = 30 * AMB
    b = noise(30, 120, 560, AMB) * loop_level(n, 2, 0.6, 1.0) * 0.8                 # far streets
    b += noise(30, 500, 1900, AMB, 0.6) * loop_level(n, 3, 0.05, 1.0, 1.7) * 0.16      # leaves in the wind
    for at, d, v in [(2.5, 4.2, 0.55), (10.5, 5.0, 0.4), (17.0, 4.0, 0.5), (24.5, 4.8, 0.45)]:
        car_pass(b, at, d, v)
    for at, f in [(1.0, 2500), (7.6, 2950), (8.5, 2500), (15.2, 2700), (21.8, 3050), (27.4, 2600)]:
        chirp(b, at, f, 0.05)
    return b / np.max(np.abs(b)) * 0.5


def city_night():
    n = 24 * AMB
    b = noise(24, 110, 480, AMB) * loop_level(n, 2, 0.6, 1.0, 0.8) * 0.8
    t = np.arange(n) / AMB
    for f, rate, v, ph in [(3350, 2.0, 0.03, 0.0), (3050, 1.5, 0.022, 0.4)]:                # two crickets
        trill = np.maximum(0, np.sin(2 * np.pi * 26 * t)) * (((t * rate + ph) % 1.0) < 0.28)
        b += np.sin(2 * np.pi * f * t) * trill * v * loop_level(n, 3, 0.1, 1.0, ph * 9)
    for at, d, v in [(5.0, 5.0, 0.4), (16.0, 5.5, 0.35)]:
        car_pass(b, at, d, v)
    return b / np.max(np.abs(b)) * 0.5


def rain():
    n = 12 * AMB
    b = noise(12, 500, 3200, AMB, 0.8) * loop_level(n, 2, 0.8, 1.0) * 0.55 + noise(12, 120, 420, AMB) * 0.3
    for _ in range(260):
        f = rng.uniform(700, 2100)
        d = 0.03
        add(b, np.sin(2 * np.pi * f * tt(d, AMB)) * np.exp(-tt(d, AMB) * 130), rng.uniform(0, 12), rng.uniform(0.05, 0.22), AMB, True)
    return b / np.max(np.abs(b)) * 0.5


# ---------------------------------------------------------------- output
# how loud each worksite sound is on a phone speaker (dB of its part above 250 Hz): background, never foreground
LEVEL = {"hammer": -31, "saw": -34, "drill": -34, "pile": -31, "demolish": -29, "breaker": -33, "rock": -30, "tree": -31, "truck": -36, "brake": -39, "horn": -34,
         "crane": -33, "clank": -32, "screw": -34, "beep": -37}


def phone_db(x, sr=SR):
    sp = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / sr)
    return 20 * np.log10(np.sqrt(np.mean(x ** 2) * np.sum(sp * (f > 250)) / np.sum(sp)))


def level(x, db):
    return x * min(10 ** ((db - phone_db(x)) / 20), 0.75 / np.max(np.abs(x)))


def save(folder, name, x, sr=SR):
    with wave.open(str(folder / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    work = {"hammer0": hammer(0), "hammer1": hammer(1), "hammer2": hammer(2), "saw": saw(), "drill0": drill(0), "drill1": drill(1),
            "pile": pile(), "demolish0": demolish(0), "demolish1": demolish(1), "breaker": breaker(), "rock": rock(), "tree": tree(),
            "truck": truck(), "brake": brake(), "horn0": horn(0), "horn1": horn(1)}
    own = {"click": click(), "place": place(), "undo": undo(), "enter": enter(), "cash": cash(), "crash": crash(), "angry": angry(),
           "error": error(), "poweroff": power(True), "poweron": power(False),
           "ding": tune([(0, D5, 0.8), (0.12, G5, 1.0)], 0.8, 0.2, 0.32),
           "done": tune([(0, G4, 0.8), (0.12, B4, 0.8), (0.24, D5, 1.0)], 0.95, 0.2, 0.32),
           "perk": tune([(0, D5, 0.7), (0.12, E5, 0.8), (0.24, G5, 0.9), (0.36, B5, 0.8)], 1.3, 0.3, 0.36),
           "win": tune([(0, G4, 0.8), (0.25, B4, 0.8), (0.5, D5, 0.9), (0.75, G5, 1.0), (0.75, B4, 0.5), (1.25, D5, 0.6), (1.25, G5, 0.7), (1.25, B5, 0.6)], 2.4, 0.35, 0.42),
           "lose": tune([(0, E5, 0.8), (0.3, D5, 0.8), (0.6, B4, 0.8), (0.95, G4, 0.9)], 2.0, 0.35, 0.38, 2600)}
    for name, x in work.items():
        save(out, "w_" + name, level(x, LEVEL[name.rstrip("012")]))
    for name, x in own.items():
        save(out, name, x)
    for name, x in {"city_day": city_day(), "city_night": city_night(), "rain": rain()}.items():
        save(out, name, x, AMB)
    for name, x in {"crane": crane(), "clank0": clank(0), "clank1": clank(1), "screw": screw(), "beep": beep()}.items():
        save(out, "w_" + name, level(x, LEVEL[name.rstrip("012")]))
    save(out, "siren", siren(), AMB)
    save(out, "siren_fire", siren_fire(), AMB)
    more = {"amb_ok": tune([(0, G4, 0.7), (0.12, D5, 0.8), (0.24, G5, 0.9), (0.5, B5, 0.8), (0.5, D5, 0.5)], 1.4, 0.3, 0.36),
            "amb_late": tune([(0, D5, 0.8), (0.25, B4, 0.8), (0.5, G4, 0.9)], 1.4, 0.3, 0.34, 2200),
            "rush": tune([(0, D5, 0.8), (0.18, D5, 0.6), (0.5, A4, 0.8)], 1.2, 0.25, 0.3, 2800),
            "tram_bell": tune([(0, B5, 0.9), (0.16, B5, 0.7), (0.5, G5, 0.6)], 1.4, 0.3, 0.3),
            "challenge": tune([(0, G4, 0.7), (0.1, D5, 0.8), (0.2, G5, 0.9)], 0.9, 0.25, 0.34),
            "sticker": tune([(0, E5, 0.6), (0.09, G5, 0.7), (0.18, B5, 0.8), (0.27, D6, 0.7), (0.5, G5, 0.5), (0.5, B5, 0.6)], 1.5, 0.35, 0.36),
            "lesson": tune([(0, G5, 0.7), (0.16, D5, 0.6)], 1.0, 0.3, 0.28),
            "film": tune([(0, G4, 0.6), (0.25, D5, 0.6), (0.5, G5, 0.7), (0.75, A5, 0.6), (1.0, B5, 0.7), (1.0, D5, 0.5)], 2.0, 0.35, 0.34),
            "layer_on": tune([(0, D5, 0.6), (0.07, A5, 0.6)], 0.5, 0.2, 0.26),
            "layer_off": tune([(0, A5, 0.55), (0.07, D5, 0.55)], 0.5, 0.2, 0.24),
            "thunder": thunder()}
    for name, x in more.items():
        save(out, name, x)
    # a table instead of ears: length, peak, loudness, where the energy sits
    for p in sorted(out.glob("*.wav")):
        with wave.open(str(p)) as w:
            sr = w.getframerate()
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
        sp = np.abs(np.fft.rfft(x)) ** 2
        f = np.fft.rfftfreq(len(x), 1 / sr)
        c = np.cumsum(sp) / np.sum(sp)
        print(f"{p.stem:12s} {len(x) / sr:5.2f}s  peak {np.max(np.abs(x)):.2f}  rms {20 * np.log10(np.sqrt(np.mean(x ** 2))):6.1f} dB"
              f"  half below {f[np.searchsorted(c, 0.5)]:5.0f} Hz  95% below {f[np.searchsorted(c, 0.95)]:5.0f} Hz"
              f"  on a phone {phone_db(x, sr):6.1f} dB")


if __name__ == "__main__":
    main()
