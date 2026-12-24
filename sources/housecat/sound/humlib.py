"""Physics to Hum: helpers that write Hum's exact lines (tone paths, struck modes, shaped noise)
from models of how a sound is made: a throat, a struck object, moving air, a plucked string."""
import math
import numpy as np


class Sound:
    def __init__(self, meant, length, loop=False, gain=0.0, reverb=0.0, seed=1, lift=0.0, eq=""):
        self.lift = lift  # dB on every line: Hum's own gain stops at 12
        self.length, self.loop = length, loop
        self.rng = np.random.default_rng(seed)
        self.head = [f"meant {meant}", f"length {length:g}"] + (["loop"] if loop else [])
        self.head += ([f"gain {gain:g}"] if gain else []) + ([f"reverb {reverb:g}"] if reverb else []) + ([f"eq {eq}"] if eq else [])
        self.body, self.rings = [], []

    # ---- struck modes
    def ring(self, t, hz, db, ms, deg=90):
        """One mode. deg=90 starts from rest (soft); 0 starts at full (a crack)."""
        db += self.lift
        if self.loop:  # what is still ringing when the loop comes round
            left = self.length - t
            low = db - 60 * left * 1000 / ms
            if low > -75:
                self.rings.append(f"0:{hz:.2f}:{low:.1f}:{ms:.0f}:{(deg + 360 * hz * left) % 360:.0f}")
        if 0 <= t < self.length and db > -80 and 25 < hz < 18000:
            self.rings.append(f"{t:.4f}:{hz:.2f}:{db:.1f}:{ms:.0f}:{deg % 360:.0f}")

    def strike(self, t, modes, db=0.0, spread=0.03, deg=90):
        """A hit on an object: modes are (hz, db, ms); every hit lands a little differently."""
        for hz, level, ms in modes:
            self.ring(t, hz * (1 + self.rng.normal(0, spread)), db + level + self.rng.normal(0, 1.5),
                      ms * self.rng.uniform(0.8, 1.2), deg)

    # ---- air
    def air(self, dur, level, at=0.0, hop=0.005, lo=80, hi=14000, bands=28):
        """Noise. level(t, hz array) gives dB per band; t counts from `at`."""
        hz = np.geomspace(lo, hi, bands * 2 + 1)[1::2]
        rows, last, same = [], None, 0
        for i in range(int(round(dur / hop))):
            row = " ".join(str(int(round(v))) for v in np.clip(level(i * hop, hz) + self.lift, -99, 0))
            if row == last:
                same += 1
                continue
            if same:
                rows.append(f"~= {same}")
            rows.append("~ " + row)
            last, same = row, 0
        if same:
            rows.append(f"~= {same}")
        self.body += [f"shape hop={hop * 1000:g}ms lo={lo} hi={hi} bands={bands} at={at:g}"] + rows

    # ---- a throat: harmonics of f0 through moving formants
    def voice(self, dur, f0, formants, level, at=0.0, tilt=-9.0, step=0.01, jitter=0.006, shimmer=1.0,
              top=9000, corner=250.0, periodic=False, floor=-72):
        """f0(t) Hz, formants(t) [(hz, bandwidth)...], level(t) dB. tilt is dB per octave above corner."""
        n = int(round(dur / step)) + 1
        t = np.arange(n) * step
        f = np.array([f0(x) for x in t], float)
        f *= 1 + self.wander(n, 3, periodic) * jitter + self.wander(n, 1, periodic) * jitter * 0.4
        if periodic:  # a whole number of cycles, so the loop joins
            cycles = np.sum((f[1:] + f[:-1]) / 2) * step
            f *= round(cycles) / cycles
        lv = np.array([level(x) for x in t], float)
        form = np.array([formants(x) for x in t], float)
        for k in range(1, int(top / f.min()) + 1):
            hz = f * k
            resp = np.ones(n, complex)
            for j in range(form.shape[1]):
                c, b = form[:, j, 0], form[:, j, 1]
                resp *= c * c / (c * c - hz * hz + 1j * b * hz)
            db = self.lift + lv + 20 * np.log10(np.abs(resp) + 1e-9) + tilt * np.log2(np.maximum(hz / corner, 1))
            db = db + self.wander(n, 2, periodic) * shimmer * min(1 + k / 8, 3)
            db = np.where(hz > top, -95, db)
            if db.max() < floor:
                continue
            phase = np.unwrap(np.angle(resp))
            path = hz + (0 if periodic else np.gradient(phase, step) / (2 * math.pi))
            lead = f"{at:.3f}:{hz[0]:.1f}:-95 " if not periodic else ""
            self.body.append("tone: " + lead + " ".join(
                f"{at + (0.004 if lead and i == 0 else 0) + x:.3f}:{max(h, 20):.1f}:{max(d, -95):.1f}"
                for i, (x, h, d) in enumerate(zip(t, path, db)))
                # a tone fades over its last 8 ms: past the end, so that it folds into the start
                + (f" {dur + 0.0085:.4f}:{path[0]:.1f}:{max(db[0], -95):.1f}" if periodic else ""))

    def tone(self, points):
        self.body.append("tone: " + " ".join(f"{t:.4f}:{h:.1f}:{d + self.lift:.1f}" for t, h, d in points))

    def wander(self, n, smooth, periodic=False):
        """Slow random drift, about -1..1: nothing alive holds still."""
        x = self.rng.normal(0, 1, n + (0 if periodic else 40))
        width = smooth * 2 + 1
        kernel = np.hanning(width + 2)[1:-1]
        kernel /= math.sqrt((kernel ** 2).sum())
        if periodic:
            y = np.convolve(np.concatenate([x[:-1]] * 3), kernel, "same")[n - 1:2 * n - 2]
            return np.append(y, y[0])
        return np.convolve(x, kernel, "same")[20:20 + n]

    def text(self):
        lines = self.head + self.body
        for i in range(0, len(self.rings), 12):
            lines.append("ring: " + " ".join(self.rings[i:i + 12]))
        return "// Written by sound/make.py: change the model there, not this text.\n" + "\n".join(lines) + "\n"


def path(*points):
    """A smooth curve through (time, value) points."""
    ts, vs = zip(*points)

    def at(t):
        if t <= ts[0]:
            return vs[0]
        for i in range(1, len(ts)):
            if t <= ts[i]:
                u = (t - ts[i - 1]) / (ts[i] - ts[i - 1])
                u = u * u * (3 - 2 * u)
                return vs[i - 1] + (vs[i] - vs[i - 1]) * u
        return vs[-1]
    return at


def bump(hz, centre, width, db):
    """A soft peak in the spectrum: db at centre, falling 12 dB one width (octaves) away."""
    return db - 12 * (np.log2(hz / centre) / width) ** 2


def mix(*levels):
    return 10 * np.log10(sum(10 ** (np.asarray(v) / 10) for v in levels) + 1e-10)
