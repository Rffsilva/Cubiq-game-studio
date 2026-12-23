"""Signal helpers for build.py: reading the original's files, cutting clean loops, even loudness, 8 bit files with shaped noise."""
import struct, subprocess, wave
import numpy as np
from scipy import signal
ENGINE = 48000


def read_bank(path):
    """The original's sfx.bank: {name: samples}, rate (scripts/game/sound_bank.gd)."""
    b = open(path, 'rb').read(); version, rate, count = struct.unpack_from('<HIH', b, 4)
    if b[:4] != b'KFSB' or version != 2: raise ValueError('not a version 2 sound bank: '+path)
    at, out = 12, {}
    for _ in range(count):
        k = b[at]; name = b[at+1:at+1+k].decode(); off, size = struct.unpack_from('<II', b, at+1+k); at += 9+k; out[name] = (off, size)
    return {n: np.frombuffer(b, '<i2', s//2, at+o)/32768.0 for n, (o, s) in out.items()}, rate


def read_ogg(path, rate=32000):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(rate), '-f', 'f32le', '-'], check=True, capture_output=True).stdout
    return np.frombuffer(raw, '<f4').astype(float)


def loudness(x, rate, wrap=False):
    """Loudness in LUFS (BS.1770: weighted, 400 ms blocks, gated)."""
    f0, g, q = 1681.974, 3.99984, 0.70718; k = np.tan(np.pi*f0/rate); vh = 10**(g/20); vb = vh**0.49967; a0 = 1+k/q+k*k
    y = signal.lfilter([(vh+vb*k/q+k*k)/a0, 2*(k*k-vh)/a0, (vh-vb*k/q+k*k)/a0], [1, 2*(k*k-1)/a0, (1-k/q+k*k)/a0], x)
    k = np.tan(np.pi*38.1355/rate); q = 0.50033; a0 = 1+k/q+k*k; y = signal.lfilter([1, -2, 1], [1, 2*(k*k-1)/a0, (1-k/q+k*k)/a0], y)
    n, h = int(0.4*rate), int(0.1*rate)
    if len(y) < n: y = np.pad(y, (0, n-len(y)))
    c = np.concatenate([[0], np.cumsum(y*y)]); at = np.arange(0, len(y)-n+1, h); p = (c[at+n]-c[at])/n+1e-12; db = -0.691+10*np.log10(p)
    keep = db > -70
    if not keep.any(): return -70.0
    keep &= db > -0.691+10*np.log10(p[keep].mean())-10
    return float(-0.691+10*np.log10(p[keep].mean()))


def limit(x, rate, ceiling=0.9, wrap=False):
    """Peaks held under the ceiling by turning the moment down, not by clipping."""
    n = max(3, int(rate*0.004)) | 1; mode = 'wrap' if wrap else 'nearest'
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    need = np.minimum(1, ceiling/np.maximum(np.abs(x), 1e-9)); hold = -maximum_filter1d(-need, 2*n+1, mode=mode)
    return np.clip(x*uniform_filter1d(hold, n, mode=mode), -ceiling, ceiling)


_filters = {}
def _shaper(rate):
    """Noise goes where the ear is dull: a filter shaped like the threshold of hearing."""
    if rate not in _filters:
        n = 2048; f = np.maximum(np.arange(n//2+1)*rate/n, 60)/1000
        ath = 3.64*f**-0.8-6.5*np.exp(-0.6*(f-3.3)**2)+1e-3*f**4
        ath[f < 3] = np.minimum(ath[f < 3], 0)
        lg = np.clip(ath, -8, 34)*0.8*np.log(10)/20; lg -= np.concatenate([lg, lg[-2:0:-1]]).mean()
        c = np.fft.irfft(lg); w = np.zeros(n); w[0] = 1; w[1:n//2] = 2; w[n//2] = 1
        _filters[rate] = np.fft.irfft(np.exp(np.fft.rfft(c*w)))[1:13]
    return _filters[rate]


def write8(path, x, rate):
    """An 8 bit mono WAV, dithered; long files run as many short pieces side by side."""
    h = _shaper(rate); rng = np.random.default_rng(1); step = 1024; n = len(x); m = -(-n//step)
    xs = np.pad(x*127, (0, m*step-n)).reshape(m, step); d = rng.random((m, step))+rng.random((m, step))-1; out = np.empty_like(xs); e = np.zeros((m, len(h)))
    for i in range(step):
        want = xs[:, i]+e@h; q = np.clip(np.round(want+d[:, i]*0.5), -127, 127); out[:, i] = q
        e[:, 1:] = e[:, :-1].copy(); e[:, 0] = np.clip(want-q, -1.5, 1.5)*-1
        # the error taken off is put back through the filter: noise = e * (1 + h)
    data = (out.reshape(-1)[:n]+128).astype(np.uint8)
    with wave.open(path, 'wb') as w: w.setnchannels(1); w.setsampwidth(1); w.setframerate(rate); w.writeframes(data.tobytes())


def read8(path):
    with wave.open(path) as w: return (np.frombuffer(w.readframes(w.getnframes()), np.uint8).astype(float)-128)/128, w.getframerate()


def engine_samples(x, rate):
    """What the engine plays: its own resampling to 48 kHz (voxel-audio resample), ends included."""
    if rate == ENGINE: return x
    n = len(x)*ENGINE//rate; k = rate/ENGINE; cut = 0.95; reach = int(np.ceil(16/cut)); out = np.empty(n)
    for a in range(0, n, 1 << 16):
        p = np.arange(a, min(n, a+(1 << 16)))*k; c = np.floor(p).astype(int); acc = np.zeros(len(p)); ws = np.zeros(len(p))
        for j in range(-reach+1, reach+1):
            u = (p-(c+j))*cut; g = np.where(np.abs(u) < 16, np.sinc(u)*(0.5+0.5*np.cos(np.pi*u/16)), 0); ws += g; i = c+j; ok = (i >= 0) & (i < len(x)); acc += np.where(ok, g*x[np.clip(i, 0, len(x)-1)], 0)
        out[a:a+len(p)] = acc/ws
    return out


def close_ends(x, rate):
    """The engine's resampling takes everything beyond a file's ends for silence, a dip of a millisecond at the turn. The outer samples of a
    loop (whose last sample is its first again) are set so that what it plays runs on as if the loop went round inside it."""
    n = len(x)*ENGINE//rate; k = rate/ENGINE; loop = x[:-1]; m = 24; x = x.copy()
    for at, own in ((np.arange(0, 60), np.arange(0, m)), (np.arange(n-60, n), np.arange(len(x)-m, len(x)))):
        p = at*k; j = np.arange(int(p[0])-20, int(p[-1])+21); u = (p[:, None]-j)*0.95; g = np.where(np.abs(u) < 16, np.sinc(u)*(0.5+0.5*np.cos(np.pi*u/16)), 0); g /= g.sum(1)[:, None]
        inside = (j >= 0) & (j < len(x)); miss = g@loop[j % len(loop)]-g[:, inside]@x[j[inside]]; a = g[:, own-j[0]]
        x[own] += np.linalg.solve(a.T@a+0.003*np.eye(m), a.T@miss)
    return np.clip(x, -0.98, 0.98)


def _bands(x, rate):
    """Loudness in 40 bands and the 12 notes, for a window: how a moment sounds."""
    n = 8192; w = np.hanning(n); hop = n//2; k = max(1, (len(x)-n)//hop+1); s = np.mean([np.abs(np.fft.rfft(np.pad(x[i*hop:i*hop+n], (0, max(0, n-len(x[i*hop:i*hop+n]))))*w))**2 for i in range(k)], 0)
    f = np.fft.rfftfreq(n, 1/rate); edges = np.geomspace(50, 9000, 41); b = np.array([s[(f >= a) & (f < z)].sum() for a, z in zip(edges, edges[1:])])
    ok = (f > 60) & (f < 2000); note = np.round(12*np.log2(f[ok]/440)).astype(int) % 12; c = np.bincount(note, s[ok], 12)
    return 10*np.log10(b+1e-9), c/(np.linalg.norm(c)+1e-12)


def cut_loop(x, rate, bar, bars, want_s, step=1):
    """The best loop of about want_s seconds out of a whole track that itself loops: whole phrases, starting on a bar where the
    music before and after sounds as it does at the end, about as loud as the whole. Returns samples, its first bar and its bars."""
    total = len(x); xx = np.concatenate([x, x, x]); lens = [n for n in range(4, bars, 4)] or [bars]
    if bars*bar <= want_s*1.25: return x.copy(), 0, bars
    near = min(abs(n*bar-want_s) for n in lens); lens = [n for n in lens if abs(n*bar-want_s) <= near+1e-6]
    at = lambda b: total+int(round(b*bar*rate)); w = int(rate*min(1.5, bar)); full = np.sqrt((x*x).mean()); memo = {}
    def side(b):
        b %= bars
        if b not in memo: memo[b] = (_bands(xx[at(b)-w:at(b)], rate), _bands(xx[at(b):at(b)+w], rate))
        return memo[b]
    best = None
    for n in lens:
        for s in range(0, bars, step):
            cost = 0
            for (b1, c1), (b2, c2) in zip(side(s), side(s+n)): cost += np.abs(b1-b2).mean()/3+4*(1-c1@c2)
            piece = xx[at(s):at(s+n)]; cost += abs(20*np.log10(np.sqrt((piece*piece).mean())/full))*0.8
            if s % 4: cost += 0.7
            if best is None or cost < best[0]: best = (cost, s, n)
    _, s, n = best; a, z = at(s), at(s+n); out = xx[a:z].copy(); f = int(rate*min(0.35, bar/4)); t = np.linspace(0, np.pi/2, f)
    # the last moment becomes what came before the first bar, so the end runs into the start
    out[-f:] = out[-f:]*np.cos(t)**2+xx[a-f:a]*np.sin(t)**2
    return out, s, n


def loop_to(x, rate_from, rate_to, length=None):
    """A loop at another rate; the turn is moved to the quietest instant just before the first beat, and the first sample is said again at
    the end (the engine goes round from the last sample to the second)."""
    y = signal.resample(x, length or int(round(len(x)*rate_to/rate_from))); r = int(rate_to*0.2); e = np.convolve(np.concatenate([y[-r-20:], y[:20]])**2, np.ones(33), 'same')[20:20+r]
    y = np.roll(y, r-int(np.argmin(e)))
    return y


def seam(x):
    """How much the turn of a loop jumps, against the 99.9th percentile jump anywhere in it (1 or less: nothing to hear)."""
    y = np.concatenate([x[-4000:], x[1:4000]]); d = np.abs(np.diff(y, 2)); usual = np.percentile(np.abs(np.diff(x, 2)), 99.9); return float(d[3960:4040].max()/max(usual, 1e-6))
