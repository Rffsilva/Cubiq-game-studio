"""Writes the game's sounds as Hum text from models of how each one is made:

    python3 make.py [names]          then  python3 build.py PROJECT [names]

build.py then sets each sound's gain, from LOUD there."""
import os
import sys
import numpy as np
from humlib import Sound, path, bump, mix

HERE = os.path.dirname(os.path.abspath(__file__))
MADE = {}
# Chance decides how these drift; the seeds were picked by ear.py, a listener that names what it hears.
PURR_SEED, FLY_SEED, WASP_SEED = 17, 18, 2


def made(*names):
    def keep(fn):
        for i, name in enumerate(names):
            MADE[name] = (fn, i)
        return fn
    return keep


def takes(name, n):
    return [name] + [f"{name}_{i}" for i in range(1, n)]


# ---------------------------------------------------------------- the cat

# length, highest pitch, when it peaks, when the mouth is widest (parts of the length), last pitch,
# throat resonances, how sharp they are, and the seed
MEOWS = [(0.88, 539, 0.40, 0.58, 0.73, 1930, 2500, 5690, 0.16, 13), (1.11, 572, 0.35, 0.45, 0.64, 1670, 2340, 5610, 0.14, 27),
         (1.03, 589, 0.31, 0.50, 0.65, 1776, 2190, 5840, 0.12, 8), (0.93, 543, 0.35, 0.52, 0.56, 1856, 2300, 5530, 0.19, 14)]


@made(*takes("meow", 4))
def meow(i):
    n, high, peak, widest, last, r1, r2, r3, sharp, seed = MEOWS[i]
    s = Sound("cat meowing", n + 0.3, reverb=0.04, seed=20 + seed)
    f0 = path((0, high * 0.72), (n * peak * 0.4, high * 0.9), (n * peak, high), (n * 0.7, high * 0.88), (n, high * last))
    wide = path((0, 0), (n * 0.12, 0.1), (n * widest, 1), (n * 0.72, 0.6), (n, 0.05))
    loud = path((0, -45), (0.05, -12), (n * 0.3, -2), (n * 0.5, 0), (n * 0.75, -8), (n * 0.9, -24), (n, -60))

    def throat(t):  # "m", then "ee", then "ah", then closing to "oo"
        o, front = wide(t), np.exp(-((t / n - 0.2) / 0.13) ** 2)
        return [(r1 * (0.45 + 0.55 * o), sharp * r1), (r2 * (0.7 + 0.3 * o) + 900 * front, sharp * r1 * 1.3), (r3, 500), (r3 * 1.6, 800)]
    s.voice(n, f0, throat, lambda t: loud(t) - 28, tilt=-4, jitter=0.009, shimmer=1.9, top=11000, corner=600)
    s.air(n, lambda t, hz: mix(*(bump(hz, c, 0.5, loud(t) - 50 - 3 * k) for k, (c, _) in enumerate(throat(t)))),
          hop=0.012, lo=400, hi=12000, bands=24)
    return s


@made("purr")
def purr(i):
    """The voice box opens and closes 25 times a second while air goes out, then in: a throat like
    any other, only so slow that its pulses are heard one by one."""
    length, out = 2.42, 1.36
    s = Sound("cat purr", length, loop=True, seed=PURR_SEED, eq="low=-4 mid=+2 high=+4")
    for start, n, rate, db in ((0, out, 26.0, 0), (out, 1.06, 28.3, -1.5)):
        loud = path((0, -16.6), (0.1, -4.3), (n * 0.45, 0), (n - 0.1, -4.3), (n, -16.6))
        s.voice(n - 0.005, lambda t: rate, lambda t: [(441, 335), (537, 408), (2217, 1685)], lambda t: loud(t) + db - 30,
                at=start, tilt=-3.8, step=0.02, jitter=0.03, shimmer=1.4, top=1735, corner=75, floor=-90)
        s.air(n, lambda t, hz: bump(hz, 1560, 1.6, loud(t) + db - 32.5 + 7 * np.cos(2 * np.pi * rate * t)), at=start,
              hop=0.008, lo=90, hi=7000, bands=18)
    return s


@made(*takes("hiss", 2))
def hiss(i):
    """Air forced past a curled tongue."""
    n = [0.9, 1.1][i]
    s = Sound("cat hissing", n + 0.05, seed=60 + i, lift=6)
    loud = path((0, -40), (0.05, 0), (n * 0.5, -3), (n * 0.85, -14), (n, -45))
    s.air(n, lambda t, hz: mix(bump(hz, 2800 - 150 * i, 0.63, loud(t) - 22), bump(hz, 3900 * (1 - 0.15 * t / n), 1.4, loud(t) - 31),
                               bump(hz, 8000, 1, loud(t) - 40)), hop=0.02, lo=300, hi=15000, bands=30)
    return s


def paw(s, t, db, body, tick, soft=0.012):
    """A cat's paw: a soft pad pressing down, the floor answering, now and then a claw."""
    press = path((0, -25), (soft, 0), (soft * 3, -12), (0.06, -30), (0.1, -60))
    s.air(0.11, lambda x, hz: mix(bump(hz, 850, 1.3, db - 25 + press(x)), bump(hz, 3300, 1.2, db - 32 + press(x))),
          at=t, hop=0.004, lo=90, hi=8000, bands=18)
    s.strike(t + soft * 0.5, body, db, deg=60)
    if tick:
        s.strike(t + soft + 0.002, tick, db, spread=0.12, deg=30)


WOOD = [(168, -21, 44), (281, -19, 36), (454, -19, 29), (690, -20, 23), (1090, -22, 17), (1750, -26, 11)]
TILE = [(230, -21, 34), (560, -21, 26), (1180, -24, 18), (2300, -29, 12)]
CLAW = [(2900, -37, 6), (4700, -38, 5), (7100, -43, 4)]


@made(*takes("step_wood", 5))
def step_wood(i):
    s = Sound("footstep", 0.24, seed=80 + i)
    paw(s, 0.002, -i % 3, WOOD, CLAW if i in (1, 4) else None)
    return s


@made(*takes("step_stone", 5))
def step_stone(i):
    s = Sound("footstep", 0.2, seed=90 + i, lift=5)
    paw(s, 0.002, -i % 3, TILE, CLAW if i in (0, 2, 3) else None, soft=0.009)
    return s


@made(*takes("step_shoe", 4))
def step_shoe(i):
    """Him, in slippers: the heel, then the sole laid down after it."""
    s = Sound("footstep len=0.05-0.4", 0.34, reverb=0.04, seed=95 + i, lift=8)
    for t, db, soft in ((0.002, 0, 0.008), (0.07 + 0.006 * i, -6, 0.014)):
        press = path((0, -25), (soft, 0), (soft * 3, -12), (0.06, -30), (0.1, -60))
        s.air(0.11, lambda x, hz: mix(bump(hz, 590, 1.4, db - 12 + press(x)), bump(hz, 2350, 1.2, db - 22 + press(x))),
              at=t, hop=0.004, lo=90, hi=8000, bands=18)
        s.strike(t + soft * 0.5, [(100, -23, 44), (171, -25, 34), (292, -27, 26), (463, -29, 20), (704, -31, 16)], db, spread=0.05, deg=60)
    return s


@made(*takes("jump", 3))
def jump(i):
    """Back paws pushing off: claws catch, fur rustles, the boards give a little."""
    s = Sound("jump: paws push off", 0.34, seed=100 + i, lift=8)
    push = path((0, -30), (0.035, -4), (0.07, 0), (0.12, -12), (0.26, -34), (0.3, -60))
    s.air(0.3, lambda t, hz: mix(bump(hz, 480 + 1500 * t, 1.0, push(t) - 34), bump(hz, 2600, 0.8, push(t) - 46)) + s.rng.normal(0, 2),
          hop=0.004, lo=120, hi=9000)
    s.strike(0.045, WOOD, -11)
    for k in range(5):
        s.strike(0.03 + 0.012 * k + s.rng.uniform(0, 0.006), CLAW, -6, spread=0.15, deg=30)
    return s


@made(*takes("land", 3))
def land(i):
    s = Sound("landing", 0.32, seed=110 + i)
    deep = [(118, -17, 55), (204, -15, 48), (330, -16, 38), (560, -18, 27), (900, -21, 18), (1500, -25, 12)]
    paw(s, 0.002, -4, deep, None, soft=0.01)
    paw(s, 0.05 + 0.012 * i, 0, deep, CLAW, soft=0.01)
    s.air(0.2, lambda t, hz: bump(hz, 1500, 1.4, -40 - 90 * abs(t - 0.05)), at=0.03, hop=0.005, lo=150, hi=6000, bands=16)
    return s


def moving_air(s, n, peak, low, rise, top, at=0.0):
    """Something passing through air: the faster it goes, the higher and louder the air."""
    speed = path((0, 0.12), (n * peak, 1), (n * min(peak + 0.2, 0.9), 0.75), (n, 0.06))
    s.air(n, lambda t, hz: mix(bump(hz, low + rise * speed(t) ** 1.3, 1.5, -22 + 50 * np.log10(speed(t))),
                               bump(hz, (low + rise * speed(t)) * 3, 1, -22 - top + 50 * np.log10(speed(t)))),
          at=at, hop=0.01, lo=100, hi=12000, bands=24)


@made(*takes("swipe", 4))
def swipe(i):
    s = Sound("quick swipe through air", 0.4, seed=120 + i, lift=6)
    moving_air(s, [0.30, 0.26, 0.34, 0.28][i], 0.58, 400 + 40 * i, 600 + 90 * i, 2.5)
    return s


@made(*takes("whoosh", 3))
def whoosh(i):
    """The zoomies: a whole cat going past."""
    s = Sound("rush of air", 0.85, seed=130 + i, lift=4)
    moving_air(s, [0.7, 0.6, 0.76][i], [0.52, 0.5, 0.44][i], 385 - 50 * i, 763, 3.2)
    return s


@made(*takes("eat", 4))
def eat(i):
    """Crunching: a bite is dozens of small cracks bunched together, heard through the cheeks."""
    s = Sound("crunching food", 0.62, seed=140 + i, lift=4)
    for t0, hard in ((0.01, 0), (0.30 + 0.015 * i, -4)):
        n = int(s.rng.integers(20, 28))
        for k in range(n):
            u, size = k / n, s.rng.uniform(0.7, 1.4)
            s.strike(t0 + 0.2 * u ** 1.2 + s.rng.uniform(0, 0.01), [(1400 * size * q, -14 - 2.4 * j, 20 / q ** 0.7) for j, q in enumerate((1, 1.9, 3.1, 5.2))],
                     hard - 15 * u + s.rng.normal(0, 2.5), spread=0.1, deg=s.rng.uniform(0, 360))
        jaw = path((0, -20), (0.012, 0), (0.13, -7), (0.3, -40))
        s.air(0.3, lambda x, hz: mix(bump(hz, 1550, 1.2, hard - 30 + jaw(x)), bump(hz, 300, 1, hard - 32 + jaw(x))), at=t0,
              hop=0.008, lo=120, hi=9000, bands=18)
    return s


@made(*takes("catch", 2))
def catch(i):
    """Both front paws come down on something small."""
    s = Sound("pounce lands", 0.4, seed=150 + i)
    paw(s, 0.004, 0, [(130, -17, 50), (225, -16, 42), (380, -17, 32), (640, -19, 22), (1080, -22, 15)], CLAW)
    paw(s, 0.035, -4, WOOD, CLAW)
    s.air(0.22, lambda t, hz: bump(hz, 2400, 1.2, -36 - 130 * abs(t - 0.05)) + s.rng.normal(0, 3), at=0.03, hop=0.006, lo=300, hi=9000)
    return s


# ---------------------------------------------------------------- small creatures

def wings(s, beat, body, tilt, drift, slow, near, rough, rasp, hiss_at, hiss_db):
    """A wing beat is a voice with no throat: a buzz whose pitch and loudness never hold still."""
    n, step = s.length, 0.012
    turn, close, flutter = (s.wander(int(n / step) + 3, w, True) for w in (slow, int(slow * 1.3), 1))
    s.voice(n, lambda t: beat * (1 + drift * turn[int(t / step)]), lambda t: body,
            lambda t: -26 + near * close[int(t / step)] + 2.6 * flutter[int(t / step)], tilt=tilt, step=step, jitter=rough,
            shimmer=rasp, top=7500, corner=beat * 1.6, periodic=True)
    s.air(n, lambda t, hz: bump(hz, hiss_at, 1.6, hiss_db + near * close[int(t / step)]), hop=0.02, lo=200, hi=8000, bands=14)
    return s


@made("fly_buzz")
def fly_buzz(i):
    s = Sound("fly buzzing", 3.0, loop=True, seed=FLY_SEED)
    return wings(s, 230, [(827, 422), (3000, 2700)], -3.9, 0.064, 5, 5, 0.04, 2.3, 4085, -51.7)


@made("wasp_buzz")
def wasp_buzz(i):
    s = Sound("angry wasp buzzing", 3.0, loop=True, seed=WASP_SEED)
    return wings(s, 232, [(938, 647), (3136, 2822)], -5.7, 0.08, 21, 4.4, 0.049, 3.0, 4171, -47.8)


@made(*takes("squeak", 4))
def squeak(i):
    """A mouse: a few very short cries, each jumping up in pitch and falling."""
    cries, seed = [(2, 561), (2, 541), (3, 548), (3, 587)][i]
    s = Sound("mouse squeaking", 0.62, seed=seed)
    t = 0.006
    for k in range(cries):
        n, top = 0.076 * s.rng.uniform(0.7, 1.3), 2260 * s.rng.uniform(0.9, 1.1)
        f0, loud = path((0, top * 0.85), (n * 0.35, top), (n, top * 0.65)), path((0, -40), (n * 0.2, -2), (n * 0.6, 0), (n, -45))
        s.voice(n, f0, lambda x: [(4050, 1620), (8100, 2430)], lambda x: loud(x) - 24, at=t, tilt=-4, step=0.004, jitter=0.008,
                shimmer=1.7, top=12000, corner=2260)
        s.air(n, lambda x, hz: bump(hz, 4050, 1, loud(x) - 37), at=t, hop=0.008, lo=800, hi=12000, bands=14)
        t += n + 0.061 * s.rng.uniform(0.6, 1.5)
    return s


def bird(s, t, kind, db, far):
    """One phrase; far 0..1 dulls the top, as a garden does."""
    r = s.rng

    def note(at, n, lo, hi, d, shape=(0, 0.35, 1), trill=0):
        k = max(int(n / 0.004), 3)
        pts = [(at - 0.004, lo, -95)] if at > 0.01 else []
        for j in range(k + 1):
            u = j / k
            f = np.interp(u, [0, shape[1], 1], [lo, hi, lo * (1.12 if shape[0] else 0.9)])
            f *= 1 + (0.05 * np.sin(2 * np.pi * trill * u * n) if trill else 0)
            pts.append((at + u * n, f, d - 45 * abs(2 * u - 0.9) ** 4 - 0.0009 * far * max(f - 2500, 0)))
        s.tone(pts)
        if far < 0.6:
            s.tone([(a, f * 2, x - 27) for a, f, x in pts])
        for echo in (0.043, 0.071, 0.116):  # walls and hedges answer
            s.tone([(a + echo, f, x - 15 - 80 * echo - 6 * (1 - far)) for a, f, x in pts])
        return at + n
    if kind == "tit":  # tea-cher, tea-cher
        a, b = r.uniform(4700, 5300), r.uniform(3500, 3900)
        for _ in range(int(r.integers(3, 6))):
            t = note(t, 0.075, a * 0.96, a, db) + 0.035
            t = note(t, 0.11, b, b * 1.04, db - 2) + 0.07
    elif kind == "sparrow":
        for _ in range(int(r.integers(2, 5))):
            t = note(t, r.uniform(0.07, 0.11), r.uniform(2600, 3100), r.uniform(4300, 5200), db + r.normal(0, 2), (0, r.uniform(0.25, 0.6), 1)) + r.uniform(0.12, 0.26)
    elif kind == "blackbird":  # slow, fluting, with a scratchy end
        for _ in range(int(r.integers(4, 7))):
            t = note(t, r.uniform(0.11, 0.24), r.uniform(1700, 2300), r.uniform(2000, 2900), db, (int(r.integers(0, 2)), r.uniform(0.3, 0.7), 1), trill=r.choice([0, 0, 26])) + r.uniform(0.02, 0.07)
        for _ in range(5):
            t = note(t, 0.03, r.uniform(4000, 5000), r.uniform(5500, 6800), db - 9) + 0.016
    elif kind == "robin":
        for _ in range(int(r.integers(9, 15))):
            t = note(t, r.uniform(0.03, 0.09), r.uniform(3000, 6000), r.uniform(3300, 6800), db + r.normal(0, 3), (0, r.uniform(0.2, 0.8), 1)) + r.uniform(0.012, 0.05)


@made("birds")
def birds(i):
    """A garden through the window: birds near and far, a little air."""
    s = Sound("birdsong in a garden", 19.6, loop=True, seed=220)
    for t, kind, db, far in [(0.6, "sparrow", -30, 0.3), (2.3, "blackbird", -27, 0.4), (5.1, "tit", -33, 0.7),
                             (5.9, "sparrow", -36, 0.8), (7.6, "robin", -31, 0.5), (9.4, "blackbird", -36, 0.9),
                             (11.6, "tit", -29, 0.4), (13.4, "sparrow", -32, 0.5), (14.2, "robin", -38, 0.9),
                             (15.6, "blackbird", -29, 0.5), (17.4, "sparrow", -38, 0.9)]:
        bird(s, t, kind, db, far)
    gust = s.wander(500, 24, True)
    s.air(19.6, lambda t, hz: mix(bump(hz, 260, 1.8, -63 + 2 * gust[int(t / 0.04)]), bump(hz, 3000, 1.4, -74 + 3 * gust[int(t / 0.04)])),
          hop=0.04, lo=80, hi=9000, bands=16)
    return s


@made("crickets")
def crickets(i):
    """Field crickets: one scrape of the wings is a 16 ms pulse near 4.5 kHz, three or four to a chirp."""
    s = Sound("crickets on a summer night", 12.0, loop=True, seed=230, lift=12)
    for hz, db, pulses, every in [(4480, -29, 4, 0.60), (4230, -37, 3, 0.4615), (4710, -41, 4, 0.75), (4050, -45, 3, 0.5455)]:
        for c in range(int(round(12 / every))):
            t0 = c * every + 0.05 + s.rng.uniform(0, 0.03) * (1 if every > 0.5 else 0.5)
            if s.rng.random() < 0.06:
                continue
            for p in range(pulses):
                t, d = t0 + p * 0.031, db + [-7, -2, 0, -1][p] + s.rng.normal(0, 0.8)
                f = hz * (1 + s.rng.normal(0, 0.003))
                for h, off in ((1, 0), (2, -24), (3, -33)):
                    s.tone([(t, f * h * 1.012, -90), (t + 0.004, f * h * 1.008, d + off - 6), (t + 0.010, f * h, d + off), (t + 0.017, f * h * 0.985, d + off - 9), (t + 0.021, f * h * 0.98, -90)])
                s.tone([(t + 0.05, f, -90), (t + 0.056, f, d - 19), (t + 0.066, f, d - 19), (t + 0.09, f * 0.99, -90)])
    drift = s.wander(300, 12, True)
    s.air(12.0, lambda t, hz: mix(bump(hz, 5200, 0.22, -61 + drift[int(t / 0.04)]), bump(hz, 7600, 0.3, -66), bump(hz, 220, 1.8, -64)),
          hop=0.04, lo=80, hi=12000, bands=24)
    return s


# ---------------------------------------------------------------- the house

BOWL = [(1130, -20, 120), (2480, -13, 150), (4120, -15, 110), (6230, -20, 70), (8900, -27, 45)]


@made("pour")
def pour(i):
    """Dry food out of a box: every piece is one knock, first on the bare bowl, then on other pieces."""
    s = Sound("dry cat food pouring into a bowl", 1.9, reverb=0.04, seed=240)
    t = 0.05
    while t < 1.55:
        u = t / 1.55
        db = -9 - 12 * abs(u - 0.4) ** 2 * 2 + s.rng.normal(0, 3.5) - (8 if t < 0.12 else 0)
        bare = max(0.0, 1 - u * 1.9)
        if s.rng.random() < 0.25 + 0.7 * bare:
            s.strike(t, BOWL, db - 5 - 7 * (1 - bare), spread=0.012, deg=40)
        f = s.rng.uniform(1300, 2700)
        s.strike(t, [(f, -14, 12), (f * 1.83, -16, 8), (f * 2.9, -21, 6), (f * 0.45, -20, 16)], db, spread=0.08, deg=30)
        t += s.rng.exponential(0.011 + 0.03 * max(0, u - 0.75) * 4)
    for k in range(5):
        s.strike(1.58 + 0.05 * k + s.rng.uniform(0, 0.03), BOWL, -20 - 3 * k, spread=0.012, deg=40)
    s.air(1.6, lambda t, hz: mix(bump(hz, 2600, 1.1, -48 - 14 * abs(t / 1.6 - 0.45) ** 2 * 3), bump(hz, 700, 1, -54)) + s.rng.normal(0, 2)
          - (25 * max(0, 0.08 - t) / 0.08) - 60 * max(0, t - 1.35), hop=0.008, lo=200, hi=11000)
    return s


@made(*takes("smash", 3))
def smash(i):
    """A mug on the floor: the knock, the burst, then every piece rings its own note as it hops and settles."""
    s = Sound("mug breaks on the floor", 1.25, reverb=0.05, seed=250 + i)
    s.strike(0.002, [(118, -8, 60), (236, -10, 45), (640, -9, 40), (1420, -9, 32), (2350, -10, 26)], 0, deg=20)
    burst = path((0, -10), (0.004, 0), (0.03, -9), (0.12, -28), (0.2, -60))
    s.air(0.2, lambda t, hz: mix(bump(hz, 4200, 1.2, burst(t) - 29), bump(hz, 1100, 1, burst(t) - 35)), hop=0.002, lo=200, hi=16000)
    for piece in range(17 + 2 * i):
        size = s.rng.uniform(0, 1) ** 1.5  # 0 a splinter, 1 the handle
        f = 5200 * (1 - 0.72 * size) * s.rng.uniform(0.85, 1.2)
        notes = [(f, 0, 50 + 70 * size), (f * 1.58, -3, 42 + 40 * size), (f * 2.31, -6, 32), (f * 3.17, -11, 22)]
        t, db, gap = 0.004 + s.rng.exponential(0.03), -15 - 6 * (1 - size) + s.rng.normal(0, 2), s.rng.uniform(0.07, 0.2)
        while gap > 0.008 and t < 1.15 and db > -52:
            s.strike(t, notes, db, spread=0.004, deg=30)
            t += gap
            gap *= s.rng.uniform(0.5, 0.72)
            db -= s.rng.uniform(3, 6)
    return s


@made("door_creak")
def door_creak(i):
    """A hinge that sticks and slips: each slip is a click, and the whole door rings with it."""
    s = Sound("wooden door creaks open", 1.5, reverb=0.08, seed=260)
    s.strike(0.01, [(1900, -20, 18), (3100, -22, 14), (640, -20, 25), (240, -18, 40)], 0, deg=30)  # the latch
    s.strike(0.07, [(1500, -24, 16), (2700, -26, 12), (420, -24, 25)], 0, deg=30)
    rate, loud = path((0.2, 66), (0.5, 255), (0.75, 205), (1.0, 330), (1.3, 90)), path((0.2, -14), (0.5, -2), (0.8, -5), (1.02, 0), (1.32, -20))
    t = 0.2
    while t < 1.33:
        s.strike(t, [(710, -21, 26), (1290, -15, 20), (2480, -19, 16), (4900, -25, 12)],
                 loud(t) - 5, spread=0.032, deg=25)
        t += 1 / rate(t) * (1 + s.rng.normal(0, 0.1))
    s.air(1.2, lambda x, hz: bump(hz, 1200, 1.6, -52 - 8 * abs(x - 0.6)), at=0.15, hop=0.02, lo=100, hi=5000, bands=14)
    return s


@made("knock")
def knock(i):
    s = Sound("knuckles knock on a door", 0.95, reverb=0.1, seed=270)
    for t, db in ((0.005, -1), (0.21, 0), (0.41, -2)):
        s.strike(t, [(100, -17, 55), (190, -13, 50), (310, -11, 42), (500, -12, 34), (830, -13, 25), (1400, -15, 17)], db, spread=0.012, deg=60)
        s.air(0.03, lambda x, hz: bump(hz, 2580, 1.4, -19 - 700 * x), at=t, hop=0.004, lo=300, hi=8000, bands=14)
    return s


@made("ui_click")
def ui_click(i):
    s = Sound("ui click len=0.01-0.2", 0.12, seed=280)
    s.strike(0.002, [(620, -10, 34), (1540, -14, 20), (2900, -20, 12), (5200, -28, 6)], 0, spread=0, deg=60)
    return s


@made("crate_hum")
def crate_hum(i):
    """A machine asleep in a wooden box: mains hum with its overtones, a slow beat, a coil that whispers."""
    s = Sound("machine humming inside a crate ambience noise=0-1", 8.0, loop=True, seed=290)
    slow = s.wander(401, 24, True)
    for hz, db in [(50, -34), (100, -24), (150, -33), (200, -25), (300, -28), (400, -31), (500, -34), (600, -35), (800, -38), (1100, -42)]:
        s.tone([(t, hz, db + 1.6 * slow[int(t / 0.02) % 401] + 1.5 * np.cos(2 * np.pi * (t / 4 + hz / 170)))
                for t in np.arange(0, 8.001, 0.25)] + [(8.0085, hz, db + 1.6 * slow[0] + 1.5 * np.cos(2 * np.pi * hz / 170))])
    whisper = [(t, 1187 + 24 * np.sin(2 * np.pi * t / 8) + 9 * np.sin(2 * np.pi * t / 2), -47 + 7 * np.sin(2 * np.pi * t / 4)) for t in np.arange(0, 8.001, 0.1)]
    s.tone(whisper + [(8.0085, whisper[0][1], whisper[0][2])])
    s.air(8.0, lambda t, hz: mix(bump(hz, 420, 1.3, -47 + slow[int(t / 0.02)]), bump(hz, 1190, 0.25, -64 + 5 * np.sin(2 * np.pi * t / 4))),
          hop=0.04, lo=60, hi=5000, bands=18)
    return s


# ---------------------------------------------------------------- him

VOWELS = dict(a=(700, 1180, 2500), o=(470, 880, 2400), e=(460, 1750, 2500), i=(310, 2150, 2800), u=(340, 900, 2250),
              x=(520, 1420, 2450), m=(270, 1050, 2150))
# (vowel, seconds, loudness, pitch); m is a hummed one, s a soft breath between, _ a pause
LINES = ["m.14-4+4 x.11-2+6 e.12.0+9 s.05-9+0 o.13-1+5 m.09-5+2 a.17-1+1 u.16-5-4",
         "a.13-1+8 m.08-5+6 o.15.0+7 _.05-60+0 x.09-4+2 e.13-1+4 s.06-9+0 i.12-3+1 x.18-5-5",
         "m.26-3+2 _.10-60+0 u.11-3+3 a.15.0+8 m.10-5+3 o.22-4-4",
         "o.10-3+3 i.12-1+7 x.09-3+4 m.09-5+3 a.14.0+6 s.05-9+0 e.11-3+2 m.24-6-5"]


@made(*takes("him_talk", 4))
def him_talk(i):
    """A tired man talking to himself with his mouth half shut."""
    import re
    marks, t = [], 0.03
    for v, n, db, st in re.findall(r"([a-z_])(\.\d+)([-.]\d+)([+-]\d+)", LINES[i]):
        marks.append((t, float(n), v, float(db) if db != ".0" else 0.0, float(st)))
        t += float(n)
    end = t
    s = Sound("man mumbling", end + 0.15, reverb=0.025, seed=300 + i)
    sung = [m for m in marks if m[2] not in "s_"]
    f0 = path((0, 104 * 2 ** (sung[0][4] / 12)), *((a + n * 0.5, (104 - 7 * a) * 2 ** (st / 12)) for a, n, _, _, st in sung), (end, 72))
    tracks = [path(*((a + n * w, VOWELS[v][k]) for a, n, v, _, _ in sung for w in (0.3, 0.7))) for k in range(3)]
    pts = [(0, -60)]
    for a, n, v, db, _ in marks:
        if v in "s_":
            pts += [(a + n * 0.4, -48)]
        else:  # each syllable swells and closes again
            pts += [(a + 0.004, max(pts[-1][1], -60) if pts[-1][1] < -30 else -13), (a + n * 0.4, db), (a + n * 0.75, db - 2)]
    level = path(*pts, (end, -58))
    s.voice(end, f0, lambda t: [(tracks[0](t), 90), (tracks[1](t), 130), (tracks[2](t), 190), (3500, 300)],
            lambda t: level(t) - 20, tilt=-7, step=0.01, jitter=0.011, shimmer=1.3, top=6500, corner=260)
    s.air(end, lambda t, hz: mix(bump(hz, tracks[1](t), 0.5, level(t) - 55), bump(hz, 3000, 0.7, level(t) - 56)), hop=0.01, lo=300, hi=7000, bands=18)
    for a, n, v, db, _ in marks:
        if v == "s":
            s.air(n + 0.04, lambda x, hz, n=n: bump(hz, 5200, 0.6, -40 - 14 * (2 * x / (n + 0.04) - 1) ** 2), at=a - 0.02, hop=0.006, lo=1500, hi=11000, bands=14)
    return s


# ---------------------------------------------------------------- focus and story

def heart(s, t, db):
    for hz, level, ms in [(52, -3, 110), (78, -2, 95), (118, -5, 70), (176, -10, 50), (270, -17, 32), (420, -25, 20)]:
        s.ring(t, hz * (1 + s.rng.normal(0, 0.01)), db + level, ms, 90)


@made("focus_in")
def focus_in(i):
    """The room is pulled away: air rushes down in pitch, the ears close, one heartbeat."""
    s = Sound("rush of air sucked away", 1.3, reverb=0.06, seed=310, lift=6)
    s.air(1.1, lambda t, hz: mix(bump(hz, 3400 * 2 ** (-5.2 * min(t / 0.6, 1)) + 90, 0.8, -29 - 18 * max(0, t - 0.25)),
                                 bump(hz, 170, 0.8, -42 - 20 * abs(t - 0.4))) - 25 * max(0, 0.05 - t) / 0.05 - 45 * max(0, t - 0.7),
          hop=0.006, lo=50, hi=12000, bands=36)
    heart(s, 0.52, -20)
    heart(s, 0.80, -25)
    return s


@made("focus_out")
def focus_out(i):
    s = Sound("rush of air comes back", 0.75, reverb=0.05, seed=311, lift=12)
    s.air(0.62, lambda t, hz: bump(hz, 160 * 2 ** (4.6 * min(t / 0.42, 1) ** 1.4), 0.9, -48 + 21 * min(t / 0.4, 1) - 170 * max(0, t - 0.42)),
          hop=0.005, lo=70, hi=12000, bands=36)
    return s


@made("focus_loop")
def focus_loop(i):
    """Your own heart, and the room from under water."""
    s = Sound("slow heartbeat", 4.4, loop=True, seed=312)
    for k in range(4):
        heart(s, 0.06 + 1.1 * k, -10)
        heart(s, 0.06 + 1.1 * k + 0.3, -14.5)
    drift = s.wander(111, 8, True)
    s.air(4.4, lambda t, hz: mix(bump(hz, 300, 0.8, -58 + 1.5 * drift[int(t / 0.04)]), bump(hz, 900 + 100 * drift[int(t / 0.04)], 0.25, -62)),
          hop=0.04, lo=50, hi=3000, bands=20)
    return s


@made("done_chime")
def done_chime(i):
    """Two notes on a kalimba: a thumb on a metal tongue over a wooden box."""
    s = Sound("task done", 1.7, reverb=0.12, seed=320)
    for t, hz, db in ((0.005, 698.46, -12), (0.15, 1046.5, -11)):
        for ratio, level, ms in [(1, 0, 1100), (1.002, -9, 800), (2.0, -25, 300), (5.4, -20, 90), (6.27, -24, 70), (9.1, -31, 35)]:
            s.ring(t, hz * ratio, db + level, ms, 90)
        s.strike(t, [(210, -16, 60), (430, -20, 40), (1900, -30, 10)], db, deg=60)
    return s


@made("odd_chord")
def odd_chord(i):
    """Something under the house that is not a pipe: bowed metal, far away."""
    s = Sound("suspense drone", 6.0, reverb=0.2, seed=330)
    swell = path((0, -60), (1.4, -8), (2.6, 0), (4.2, -12), (5.8, -60))
    for hz, db in [(73.4, -30), (110, -29), (146.8, -25), (155.6, -27), (233.1, -31), (311.1, -29), (415.3, -32), (622.3, -35), (987, -39), (1480, -45)]:
        w1, w2 = s.wander(61, 3), s.wander(61, 4)
        s.tone([(t, hz * (1 + 0.0025 * w1[k]), db + swell(t) + 2.5 * w2[k] - 8 * max(0, hz / 1000 - t / 5)) for k, t in enumerate(np.arange(0, 6.01, 0.1))])
    s.air(6.0, lambda t, hz: mix(bump(hz, 146, 0.5, swell(t) - 47), bump(hz, 1500, 0.8, swell(t) - 64)), hop=0.04, lo=60, hi=6000, bands=18)
    return s


# ---------------------------------------------------------------- music: real strings, not a synth

NOTE = {n: i for i, n in enumerate("C . D . E F . G . A . B".split()) if n != "."}


def hertz(name):
    step = NOTE[name[0]] + (1 if "#" in name else -1 if "b" in name[1:] else 0)
    return 440 * 2 ** ((step + 12 * (int(name[-1]) + 1) - 69) / 12)


def guitar(s, t, hz, vel):
    """A nylon string: it holds each overtone by where it was pulled, high ones die first, the wooden
    body answers and the fingertip scrapes. Each overtone swings two ways, a hair apart."""
    pull = 0.17 + s.rng.normal(0, 0.01)
    for k in range(1, 28):
        f = hz * k * np.sqrt(1 + 3e-5 * k * k)
        if f > 7000:
            break
        body = 1 + 0.25 * (np.exp(-((f - 105) / 22) ** 2) + np.exp(-((f - 205) / 35) ** 2) + 0.5 * np.exp(-((f - 410) / 70) ** 2))
        db = 20 * np.log10(abs(np.sin(np.pi * k * pull)) / k ** 0.95 * body + 1e-6) + 20 * np.log10(vel)
        db -= 5 * max(0, np.log2(196 / f))  # a small guitar has little to say down low
        if db < -52:
            continue
        ms = 2300 / (1 + (f / 2600) ** 1.3)
        s.ring(t, f, db - 19, ms, 90)
        s.ring(t, f * (1 + 0.0009 / k ** 0.5), db - 27, ms * 1.7, 90)
    s.strike(t, [(207, -43, 60), (395, -43, 40), (1250, -44, 14)], 14 * (vel - 0.7), deg=50)
    s.air(0.03, lambda x, h: bump(h, 3400, 1.2, -40 - 900 * x + 14 * (vel - 0.7)), at=t, hop=0.004, lo=400, hi=9000, bands=12)


def piano(s, t, hz, vel):
    """An old piano with felt on the hammers: two strings a note, a dull knock, the sound falls fast, then lingers."""
    for k in range(1, 18):
        f = hz * k * np.sqrt(1 + 3.2e-4 * k * k)
        if f > 6000:
            break
        db = -3.4 * np.log2(k) - (f / 1000) ** 1.1 * (5.5 - 3 * vel) - 4.5 * max(0, np.log2(220 / f)) + 20 * np.log10(vel) + 2 * np.cos(k * 2.4 + hz)
        ms = 4000 / (1 + (f / 900) ** 0.95)
        if db < -52:
            continue
        s.ring(t, f, db - 18, ms * 0.42, 90)
        s.ring(t, f * 1.0005, db - 27, ms * 1.25, 90)
    s.strike(t, [(155, -46, 50), (320, -47, 34), (1100, -49, 12)], 10 * (vel - 0.6), deg=70)


def play(s, voice, bars, bar, beats, late=0.006):
    """bars: strings of "beat:note[:vel]", beat counted from 0."""
    for b, text in enumerate(bars):
        for item in text.split():
            beat, note, *vel = item.split(":")
            t = (b + float(beat) / beats) * bar + abs(s.rng.normal(0, late)) + 0.004
            voice(s, t, hertz(note), min(1, max(0.25, float(vel[0]) if vel else 0.6) * s.rng.uniform(0.92, 1.08)))


@made("music_day")
def music_day(i):
    """A lazy waltz on one guitar."""
    s = Sound("calm lazy morning at home", 19.2, loop=True, reverb=0.05, seed=400, eq="low=-4 high=+4")
    play(s, guitar, [
        "0:F2:.75 1:A3:.4 1:C4:.4 2:A3:.34 2:C4:.34 0:A4:.8 1.5:G4:.55 2:F4:.6",
        "0:C3:.7 1:G3:.4 1:E4:.4 2:G3:.34 0:G4:.75 2:C4:.5",
        "0:D3:.72 1:A3:.4 1:F4:.4 2:A3:.34 0.5:D4:.5 2:F4:.6 2.5:A4:.65",
        "0:Bb2:.72 1:F3:.4 1:D4:.4 2:F3:.34 0:Bb4:.8 1.5:A4:.55 2:G4:.55",
        "0:F2:.72 1:A3:.4 1:C4:.4 2:A3:.34 0:A4:.75 1.5:C5:.7",
        "0:A2:.7 1:G3:.4 1:C#4:.4 2:G3:.34 0:E4:.6 1.5:G4:.55 2:A4:.6",
        "0:Bb2:.72 1:D4:.4 1:F3:.4 2:F3:.34 0:F4:.7 1:G4:.5 2:D4:.55",
        "0:C3:.72 1:G3:.4 1:Bb3:.4 2:G3:.34 0:E4:.65 1.5:G4:.5 2.5:C4:.4"], 2.4, 3)
    return s


@made("music_night")
def music_night(i):
    """The same house at night, on a felt piano."""
    s = Sound("lullaby at night", 19.6, loop=True, reverb=0.08, seed=410, eq="low=-4 high=+4")
    play(s, piano, [
        "0:D3:.6 0.5:A3:.35 1:F4:.4 2:A4:.62 3:E4:.4",
        "0:Bb2:.6 0.5:F3:.35 1:D4:.4 2:F4:.55",
        "0:F3:.55 0.5:C4:.35 1:A3:.35 2:C5:.62 3:A4:.45",
        "0:C3:.58 0.5:G3:.35 1:E4:.4 2:G4:.52",
        "0:G2:.58 0.5:D3:.35 1:Bb3:.4 2:D5:.6 3:Bb4:.42",
        "0:D3:.55 0.5:A3:.35 1:F4:.4 2:A4:.5",
        "0:A2:.58 0.5:E3:.35 1:C#4:.4 2:E4:.5 3:G4:.4"], 2.8, 4, late=0.012)
    return s


if __name__ == "__main__":
    only = sys.argv[1].split(",") if len(sys.argv) > 1 else None
    for name, (fn, i) in MADE.items():
        if not only or name in only or name.rsplit("_", 1)[0] in only:
            with open(f"{HERE}/hum/{name}.hum", "w") as f:
                f.write(fn(i).text())
