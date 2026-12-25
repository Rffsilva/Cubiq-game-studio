#!/usr/bin/env python3
"""sources/moonlit-blade/moves.py [CLIP...]: puts the Kata moves of the game on its fighters.

For every move in the anime style and every fighter: the engine turns assets/motions/<kata>.kata into
a clip of the body, and this adds what the engine leaves to us: the sword in the hand, and the robe,
the sleeves and the hair, which follow the body as hanging cloth does. The clips go into the
fighters' rigs, and what the script needs (when a move hits, how far it goes, where the blade is)
into scripts/moves.luau. The older moves keep the clips they have.

Needs numpy and the engine ($CUBIQ, or tools/cubiq finds it)."""
import hashlib, json, os, pickle, re, shutil, subprocess, sys, tempfile, tomllib
from concurrent.futures import ThreadPoolExecutor
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GAME = f"{ROOT}/games/moonlit-blade"
RIGS, KATA = f"{GAME}/assets/rigs", f"{GAME}/assets/motions"
CACHE = f"{ROOT}/workshop/moonlit-moves"
STYLES = ("water", "iai", "wind", "stone")
ALL = STYLES + ("fire", "storm")
FIGHTERS = {"samurai": STYLES, "ronin": STYLES, "master": ("stone",), "akari": ("fire",), "toru": ("storm",)}
WHOLE = ("akari", "toru")               # these have no clips from before: they get every move, the old ones too
OLDER = ("bow", "dead", "fall")
OWN = ("1", "2", "3", "special", "walk", "guard")        # one per style: <style>_<clip>.kata
SHARED = ("hurt", "hurt2", "knock", "launched", "slammed", "getup", "kneel", "guard", "parry", "dash", "flip", "side_l", "side_r", "arrive", "power")
FPS = 60

# ---------------------------------------------------------------- turns, as the engine makes them
def quat(rot):                          # degrees about x, y, z -> x, y, z, w
    x, y, z = np.radians(rot) / 2
    (sx, cx), (sy, cy), (sz, cz) = ((np.sin(a), np.cos(a)) for a in (x, y, z))
    return np.array([sx*cy*cz - cx*sy*sz, cx*sy*cz + sx*cy*sz, cx*cy*sz - sx*sy*cz, cx*cy*cz + sx*sy*sz])
def mat(q):
    x, y, z, w = q
    return np.array([[1-2*(y*y+z*z), 2*(x*y-w*z), 2*(x*z+w*y)], [2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x)], [2*(x*z-w*y), 2*(y*z+w*x), 1-2*(x*x+y*y)]])
def angles(m):
    y = np.arcsin(np.clip(-m[2, 0], -1, 1))
    return [round(float(np.degrees(a)), 1) + 0.0 for a in (np.arctan2(m[2, 1], m[2, 2]), y, np.arctan2(m[1, 0], m[0, 0]))]
def between(a, b):                      # the shortest turn that takes direction a to b
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    if c < -0.9999: return mat(np.array([1.0, 0, 0, 0]))
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)

class Track:
    """One part's keys; between them a smooth curve through the keys."""
    def __init__(s, keys, length, loop):
        s.t = np.array([k["t"] for k in keys]); s.q = np.array([quat(k.get("rot", (0, 0, 0))) for k in keys]); s.p = np.array([k.get("pos", (0, 0, 0)) for k in keys], float)
        for i in range(1, len(s.q)):
            if s.q[i] @ s.q[i-1] < 0: s.q[i] *= -1
        if loop and len(keys) > 1:
            sign = 1 if s.q[-1] @ s.q[0] >= 0 else -1
            s.t = np.concatenate([[s.t[-1] - length], s.t, [s.t[0] + length]])
            s.q = np.concatenate([[sign * s.q[-1]], s.q, [sign * s.q[0]]]); s.p = np.concatenate([[s.p[-1]], s.p, [s.p[0]]])
    def at(s, t):
        n = len(s.t)
        if n == 1 or t <= s.t[0]: return s.q[0], s.p[0]
        if t >= s.t[-1]: return s.q[-1], s.p[-1]
        i = int(np.searchsorted(s.t, t, "right")) - 1; h = s.t[i+1] - s.t[i]; u = (t - s.t[i]) / h
        def curve(v):
            def slope(j): return (v[j+1] - v[j-1]) / (s.t[j+1] - s.t[j-1]) if 0 < j < n-1 else (v[min(j+1, n-1)] - v[max(j-1, 0)]) / h
            a, b = slope(i) * h, slope(i+1) * h
            return v[i]*(1+2*u)*(1-u)**2 + a*u*(1-u)**2 + v[i+1]*u*u*(3-2*u) + b*u*u*(u-1)
        q = curve(s.q)
        return q / np.linalg.norm(q), curve(s.p)

class Body:
    def __init__(s, rig):
        s.parts = rig["parts"]; s.up = {p["name"]: p.get("parent") for p in s.parts}; s.pivot = {p["name"]: np.array(p["pivot"], float) for p in s.parts}
        s.order = [p["name"] for p in s.parts]
    def pose(s, tracks, t, root=None):
        out = {}
        for n in s.order:
            q, p = tracks[n].at(t) if n in tracks else (np.array([0., 0, 0, 1]), np.zeros(3))
            if n == "hips" and root is not None: p = p + root
            r, o = out[s.up[n]] if s.up[n] else (np.eye(3), np.zeros(3))
            out[n] = (r @ mat(q), o + r @ (s.pivot[n] + p))
        return out

# ---------------------------------------------------------------- cloth and hair
GORES = "abcdefghij"
def push_out(x, a, b, r, out):          # points x out of the capsule a-b; `out`: which way is outside
    d = b - a; u = np.clip((x - a) @ d / (d @ d), 0, 1); near = a + u[:, None] * d
    v = x - near; l = np.linalg.norm(v, axis=1); inside = l < r
    if inside.any():
        n = v / np.maximum(l, 1e-6)[:, None]
        n = np.where((np.einsum("ij,ij->i", n, out) < 0.0)[:, None], out, n)     # never through the leg
        x = np.where(inside[:, None], near + n * r, x)
    return x

def hang(body, tracks, length, loop, wind):
    """Robe, sleeves and hair for a clip: keys 30 times a second."""
    # the engine team's fighters wear clothes that go with the legs by themselves: only the horsetail hangs
    robe = "skirta" in body.pivot; strand = "mane" if "mane" in body.pivot else "tail" if "tail" in body.pivot else None
    if not robe: return tail(body, tracks, length, loop, wind) if strand else {}
    g = [f"skirt{c}" for c in GORES if f"skirt{c}" in body.pivot]; h = [f"hem{c}" for c in GORES if f"hem{c}" in body.pivot]
    n = len(g); top = np.array([body.pivot[x] for x in g]); a0 = np.array([body.pivot[x] for x in h])
    La = np.linalg.norm(a0, axis=1); b0 = a0 / La[:, None] * 0.385; Lb = np.full(n, 0.385)
    out0 = top * [1, 0, 1]; out0 /= np.linalg.norm(out0, axis=1)[:, None]
    ring = [np.linalg.norm(top + a0 - np.roll(top + a0, -1, 0), axis=1) * 1.12, np.linalg.norm(top + a0 + b0 - np.roll(top + a0 + b0, -1, 0), axis=1) * 1.12]
    sub = 2; dt = 1 / (FPS * sub); frames = int(round(length * FPS)); K = E = None; hair = None; sleeve = {}; keys = {}
    laps = 3 if loop else 1; warm = 0 if loop else FPS // 2
    steps = [(-1, 0.0)] * warm + [(lap, min(length, f / FPS)) for lap in range(laps) for f in range(frames + (0 if loop else 1))]
    air = np.array([-0.035 * 60 * 0.7 * wind, 0, 0]) * dt * dt       # a runner is baked on the spot, in the wind of the run
    last = None
    for lap, t in steps:
        now = body.pose(tracks, t)
        # a step of the clip in small steps: hips and legs go evenly from one to the next
        before = last or now; last = now
        for k in range(1, sub + 1):
            u = k / sub
            def mix(part): return before[part][0] * (1-u) + now[part][0] * u, before[part][1] * (1-u) + now[part][1] * u
            R, o = mix("hips"); H = o + top @ R.T; A = a0 @ R.T; B = b0 @ R.T; out = out0 @ R.T
            if K is None: K = H + A; E = K + B; K1, E1 = K.copy(), E.copy()
            drag = 0.965
            kv, ev = np.clip((K - K1) * drag, -0.09, 0.09), np.clip((E - E1) * drag, -0.09, 0.09); K1, E1 = K.copy(), E.copy()
            K = K + kv + [0, -9.8 * dt * dt * 1.4, 0] + air; E = E + ev + [0, -9.8 * dt * dt * 1.4, 0] + air
            down = np.array([0., -1, 0])
            K += (H + A - K) * 0.045; E += (K + B * 0.5 + down * Lb[:, None] * 0.5 - E) * 0.02
            legs = [(mix(f"leg_{s}")[1], mix(f"knee_{s}")[1], mix(f"foot_{s}")[1]) for s in "lr"]
            for _ in range(5):
                for x, rest, r in ((K, ring[0], 0), (E, ring[1], 1)):       # neighbours hold each other
                    d = np.roll(x, -1, 0) - x; l = np.linalg.norm(d, axis=1); c = np.where(l > rest, (l - rest) / np.maximum(l, 1e-6) * 0.42, 0)[:, None] * d
                    x += c; x -= np.roll(c, 1, 0)
                side = np.roll(K, -1, 0) - np.roll(K, 1, 0); side /= np.maximum(np.linalg.norm(side, axis=1), 1e-6)[:, None]
                for hip, knee, foot in legs:
                    for w in (0, -0.06, 0.06):
                        s = side * w
                        K = push_out(K + s, hip, knee, 0.105, out) - s; K = push_out(K + s, knee, foot, 0.085, out) - s
                        m = (K + H) / 2; K += (push_out(m + s, hip, knee, 0.105, out) - s - m) * 1.2
                        m = (K + E) / 2; d = push_out(push_out(m + s, hip, knee, 0.10, out), knee, foot, 0.085, out) - s - m; K += d * 0.8; E += d * 0.9
                        E = push_out(E + s, knee, foot, 0.08, out) - s
                E[:, 1] = np.maximum(E[:, 1], 0.03); K[:, 1] = np.maximum(K[:, 1], 0.06)
                d = K - H; K = H + d * (La / np.maximum(np.linalg.norm(d, axis=1), 1e-6))[:, None]
                d = E - K; E = K + d * (Lb / np.maximum(np.linalg.norm(d, axis=1), 1e-6))[:, None]
            # hair: one strand from the back of the head
            Rh, oh = mix("head"); at = oh + Rh @ body.pivot["mane"]; L = 0.34
            if hair is None: hair = at + np.array([0, -L, 0]); hair1 = hair.copy()
            v = np.clip((hair - hair1) * 0.955, -0.07, 0.07); hair1 = hair.copy(); hair = hair + v + [0, -9.8 * dt * dt * 1.5, 0] + air
            for _ in range(3):
                for c, r in ((oh + Rh @ np.array([-0.01, 0.10, 0]), 0.115), (now["chest"][1] + now["chest"][0] @ np.array([0.02, 0.10, 0]), 0.15), (now["neck"][1], 0.09)):
                    v = hair - c; l = np.linalg.norm(v)
                    if l < r: hair = c + v / max(l, 1e-6) * r
                v = hair - at; hair = at + v * L / max(np.linalg.norm(v), 1e-6)
                w = Rh.T @ (hair - at)                      # behind the face, never standing up
                if w[0] > 0.06 or w[1] > -0.02: w = np.array([min(w[0], 0.06), min(w[1], -0.02), w[2]]); hair = at + Rh @ (w * L / np.linalg.norm(w))
            # sleeves: the wide end turns about the forearm to hang down
            for s in "rl":
                Rf, of = mix(f"elbow_{s}"); hand = of + Rf @ np.array([0, -0.2, 0]); vel = np.zeros(3)
                a, w, old = sleeve.get(s, (0.0, 0.0, hand)); vel = (hand - old) / dt
                pull = Rf.T @ (np.array([0, -9.8, 0]) - vel * 2.2); f = np.hypot(pull[0], pull[2])
                want = np.arctan2(pull[2], -pull[0]); turn = (want - a + np.pi) % (2 * np.pi) - np.pi
                w += (turn * min(f, 25) * 9 - w * 13) * dt; w = np.clip(w, -28, 28); sleeve[s] = (a + w * dt, w, hand)
        if lap == laps - 1:
            f = int(round(t * FPS))
            if f % 2 == 0 or t >= length:
                R, _ = now["hips"]
                for i in range(n):
                    r = between(a0[i], R.T @ (K[i] - (now["hips"][1] + R @ top[i]))); keys.setdefault(g[i], []).append((t, r))
                    keys.setdefault(h[i], []).append((t, between(b0[i], (R @ r).T @ (E[i] - K[i]))))
                Rh = now["head"][0]; keys.setdefault("mane", []).append((t, between(np.array([0., -1, 0]), Rh.T @ (hair - now["head"][1] - Rh @ body.pivot["mane"]))))
                for s in "rl":
                    a = sleeve[s][0]; keys.setdefault(f"sleeve_{s}_{s}", []).append((t, np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])))
    if loop:                                # the last keys lead back into the first
        for ks in keys.values(): ks.append((length, ks[0][1]))
    return {k: thin(v) for k, v in keys.items() if k in body.pivot}

TAIL, TAIL_LONG = np.array([-0.62, -0.78, 0.0]), 0.42      # where Akari's horsetail points in her model, and how far
def tail(body, tracks, length, loop, wind):
    sub = 4; dt = 1 / (FPS * sub); frames = int(round(length * FPS)); at = old = None; keys = []
    steps = [(-1, 0.0)] * (0 if loop else FPS // 2) + [(lap, min(length, f / FPS)) for lap in range(3 if loop else 1) for f in range(frames + (0 if loop else 1))]
    rest = TAIL / np.linalg.norm(TAIL); last = None
    for lap, t in steps:
        now = body.pose(tracks, t); before = last or now; last = now
        for k in range(1, sub + 1):
            u = k / sub; R = now["head"][0]; root = lambda p: p["head"][1] + p["head"][0] @ body.pivot["tail"]
            o = root(before) * (1 - u) + root(now) * u; aim = o + R @ rest * TAIL_LONG
            if at is None: at = aim.copy(); old = at.copy()
            v = np.clip((at - old) * 0.975, -0.05, 0.05); old = at.copy()
            at = at + v + (aim - at) * 0.012 + np.array([-1.2 * wind, -9.8, 0]) * dt * dt
            d = at - o; at = o + d * TAIL_LONG / max(np.linalg.norm(d), 1e-6)
            w = R.T @ (at - o) / TAIL_LONG                       # behind the head, not through it and not on end
            w = np.array([min(w[0], -0.18), min(w[1], 0.45), w[2]]); at = o + R @ (w / np.linalg.norm(w)) * TAIL_LONG
        f = int(round(t * FPS))
        if lap == (2 if loop else 0) and (f % 2 == 0 or t >= length): keys.append((t, between(rest, now["head"][0].T @ (at - o))))
    if loop: keys.append((length, keys[0][1]))
    return {"tail": thin(keys)}

def thin(keys, most=1.6):                   # leave out the keys the line between their neighbours already gives
    q = []
    for _, m in keys:
        v = np.array([m[2, 1]-m[1, 2], m[0, 2]-m[2, 0], m[1, 0]-m[0, 1]]); s = np.linalg.norm(v); a = np.arctan2(s, np.trace(m) - 1); q.append(v / max(s, 1e-9) * a)
    q = np.degrees(np.array(q)); t = np.array([k[0] for k in keys]); keep = [0, len(keys) - 1]
    def split(i, j):
        if j - i < 2: return
        u = ((t[i+1:j] - t[i]) / (t[j] - t[i]))[:, None]; e = np.linalg.norm(q[i+1:j] - (q[i] * (1-u) + q[j] * u), axis=1); k = int(np.argmax(e))
        if e[k] > most: keep.append(i+1+k); split(i, i+1+k); split(i+1+k, j)
    split(0, len(keys) - 1)
    return [{"t": round(float(t[i]), 3), "rot": angles(keys[i][1]), "ease": "linear"} for i in sorted(set(keep))]

# ---------------------------------------------------------------- one move on one fighter
GRIP = [0.0, 0.0, -105.0]                   # how a sword lies in the hand of a Kata `hold`
def bake(who, kata, engine_clip):
    rig = tomllib.load(open(f"{RIGS}/{who}_{FIGHTERS[who][0]}.toml", "rb")); body = Body(rig)
    c = engine_clip; loop = c["looping"]; tracks = {k: Track(v, c["length"], loop) for k, v in c["tracks"].items() if k in body.pivot}
    hips = tracks["hips"]; ts = np.arange(0, c["length"] + 1e-6, 1 / 120); way = np.array([hips.at(t)[1] * [1, 0, 1] for t in ts])
    end = way[-1] - way[0]; total = np.linalg.norm(end); move = total / c["length"] if loop else 0.0
    if loop:                                # on the spot: the way comes out before the cloth hangs
        tracks["hips"] = Track([{**k, "pos": [0.0, k["pos"][1], 0.0]} for k in c["tracks"]["hips"]], c["length"], loop)
    cloth = hang(body, tracks, c["length"], loop, move)
    out = {k: [dict(x) for x in v] for k, v in c["tracks"].items() if k in body.pivot}
    for x in out["hips"]: x["pos"] = [0.0, round(x["pos"][1], 4), 0.0]
    out.update(cloth)
    if "blade_r" in body.pivot: out["blade_r"] = [{"t": 0.0, "rot": GRIP, "ease": "linear"}]
    clip = {"length": round(c["length"], 3), "looping": loop, "tracks": out, "events": [{k: v for k, v in e.items() if k != "line"} for e in c.get("events", [])]}
    if c.get("speed"): clip["speed"] = c["speed"]
    # when it goes where: the stretch in which nine tenths of the way are made
    go = [0.0, 0.03, 0.0]
    if total > 0.05:
        s = (way - way[0]) @ end / total; a = float(ts[np.argmax(s > total * 0.05)]); b = float(ts[np.argmax(s > total * 0.93)]); go = [round(a, 2), round(max(0.05, b - a), 2), round(float(end[0]), 2)]
    # where the blade is, 30 times a second; for a kick the lower leg
    hits = [e for e in c.get("events", []) if e["name"] in ("hit", "heavy_hit", "launch")]
    armed = "blade_r" in body.pivot or "sword" in body.pivot       # then a hand that hits is the sword it holds
    limb = lambda e: str(e.get("part", "")).startswith(("foot", "knee") if armed else ("foot", "knee", "hand"))
    foot = bool(hits) and limb(hits[0]); still = {k: Track(v, c["length"], loop) for k, v in out.items()}
    path = []; count = int(c["length"] * 30)
    for f in range(count + 1):
        p = body.pose({k: v for k, v in still.items() if not k.startswith(("skirt", "hem"))}, f / 30)
        if foot or "blade_r" not in p and "sword" not in p:
            now = min(hits, key=lambda e: abs(e["t"] - f / 30))["part"] if foot else "hand_r"      # with several blows: the hand whose turn it is
            before = body.up[now]; o, q = p[now][1], p[before][1]; line = (q, o + (o - q) * 0.45)
        else:
            r, o = p["blade_r"] if "blade_r" in p else p["sword"]
            if "sword" in p: r = r @ mat(quat(GRIP))
            line = (o + r @ np.array([0, 0.08, 0]), o + r @ np.array([-0.04, 0.8, 0]))
        path += [round(float(v), 2) + 0.0 for x in line for v in x]
    return clip, {"len": c["length"], "hit": [round(e["t"], 2) for e in hits], "go": go, "n": count, "path": path, "foot": bool(foot)}

def cubiq():
    for c in (os.environ.get("CUBIQ"), f"{ROOT}/workshop/engine/target/release/cubiq", os.path.expanduser("~/.voxel/bin/cubiq"), shutil.which("cubiq")):
        if c and os.access(c, os.X_OK): return c
    sys.exit("the Cubiq engine is not installed (see tools/cubiq)")

def written(who, names):
    """The engine's own clips of these moves: {kata: clip}; what it says about them goes to CACHE."""
    os.makedirs(CACHE, exist_ok=True); made = {}; todo = []
    base = open(f"{RIGS}/{who}_{FIGHTERS[who][0]}.toml").read().split("[clips")[0]
    for n in names:
        src = open(f"{KATA}/{n}.kata").read(); f = f"{CACHE}/{who}-{hashlib.sha1((base + src).encode()).hexdigest()[:16]}.pickle"
        if os.path.exists(f): made[n] = pickle.load(open(f, "rb"))
        else: todo.append((n, src, f))
    if not todo: return made
    with tempfile.TemporaryDirectory() as d:
        for x in ("voxel.project.toml", "materials.toml"): shutil.copy(f"{GAME}/{x}", d)
        shutil.copytree(f"{GAME}/worlds", d + "/worlds"); os.makedirs(d + "/assets/rigs")
        for x in ("prefabs", "models"): os.symlink(f"{GAME}/assets/{x}", f"{d}/assets/{x}")
        plain = re.sub(r"^smooth = .*\n", "", base, flags=re.M)
        open(f"{d}/assets/rigs/{who}.toml", "w").write(plain + '[clips."rest"]\nlength = 1.0\nlooping = true\n[clips."rest".tracks]\n')
        p = subprocess.Popen([cubiq(), "mcp", "--project", d], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        def ask(i, method, params):
            p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": i, "method": method, "params": params}) + "\n"); p.stdin.flush()
            while True:
                line = p.stdout.readline()
                if not line: sys.exit("the engine stopped")
                a = json.loads(line)
                if a.get("id") == i: return a["result"]
        ask(0, "initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "moves", "version": "1"}})
        for i, (n, src, f) in enumerate(todo, 1):
            r = ask(i, "tools/call", {"name": "motion_write", "arguments": {"name": n.replace("_", "-"), "rig": who, "source": src, "travel": True, "overwrite": True}})
            text = r["content"][0]["text"]
            if r.get("isError"): sys.exit(f"{who} {n}: {text[:1500]}")
            seen = json.loads(text).get("seen", {}); print(f"{who:8} {n:14} {seen.get('verdict', '')[:230]}", flush=True)
            made[n] = tomllib.load(open(f"{d}/assets/rigs/{who}.toml", "rb"))["clips"][n.replace("_", "-")]
            pickle.dump(made[n], open(f, "wb"))
        p.stdin.close(); p.wait()
    return made

def value(v):
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, str): return json.dumps(v)
    if isinstance(v, (int, float)): return repr(round(v, 4) + 0.0) if isinstance(v, float) else str(v)
    if isinstance(v, dict): return "{" + ",".join(f"{k}={value(x)}" for k, x in v.items()) + "}"
    return "[" + ",".join(value(x) for x in v) + "]"
def lua(m): return "{len=%.2f, %shit={%s}, go={%s}, n=%d, path={%s}}" % (m["len"], "foot=true, " if m["foot"] else "", ",".join(f"{h:.2f}" for h in m["hit"]), ",".join(f"{g:.2f}" for g in m["go"]), m["n"], ",".join(f"{v:g}" for v in m["path"]))

def one(job):
    who, n, clip = job; f = f"{CACHE}/baked-{hashlib.sha1(pickle.dumps((who, clip)) + open(__file__, 'rb').read()).hexdigest()[:16]}.pickle"
    if not os.path.exists(f): pickle.dump(bake(who, n, clip), open(f, "wb"))
    return (who, n), pickle.load(open(f, "rb"))

def main():
    from multiprocessing import Pool
    only = sys.argv[1:]; have = lambda n: os.path.exists(f"{KATA}/{n}.kata") and (not only or n in only)
    is_anime = lambda n: "style anime" in open(f"{KATA}/{n}.kata").read()      # the older moves keep the clips they have
    def wanted(who, styles):
        takes = lambda n: have(n) and (who in WHOLE or is_anime(n))
        own = [f"{st}_{c}" for st in styles for c in OWN + ("idle", "run") if takes(f"{st}_{c}")]
        return own + [n for n in SHARED + (OLDER if who in WHOLE else ()) if takes(n) and f"{styles[0]}_{n}" not in own]
    names = {who: wanted(who, styles) for who, styles in FIGHTERS.items()}
    with ThreadPoolExecutor(3) as pool: clips = dict(zip(FIGHTERS, pool.map(lambda w: written(w, names[w]), FIGHTERS)))
    with Pool() as pool: baked = dict(pool.map(one, [(w, n, c) for w in FIGHTERS for n, c in clips[w].items()], 1))
    for who, styles in FIGHTERS.items():
        for st in styles:
            f = f"{RIGS}/{who}_{st}.toml"; text = open(f).read()
            for (w, n), (clip, _) in baked.items():
                if w != who or n.split("_")[0] in ALL and not n.startswith(st + "_"): continue
                name = n[len(st) + 1:] if n.startswith(st + "_") else n
                for name in ("run", "sprint") if name == "run" else (name,):
                    text = re.sub(rf'\[clips\."{re.escape(name)}"\]\n.*?(?=\[clips\."[^"]*"\]\n|\Z)', "", text, flags=re.S)
                    head = "".join(f"{k} = {value(v)}\n" for k, v in clip.items() if k not in ("tracks",) and v != [])
                    text = text.rstrip("\n") + f'\n[clips."{name}"]\n{head}[clips."{name}".tracks]\n' + "".join(f"{k} = {value(v)}\n" for k, v in clip["tracks"].items())
            open(f, "w").write(text)
    f = f"{GAME}/scripts/moves.luau"; text = open(f).read()
    for (w, n), (_, m) in baked.items():
        if w != ("akari" if n.startswith("fire_") else "toru" if n.startswith("storm_") else "samurai"): continue
        text = re.sub(rf"^  {n} = .*\n", "", text, flags=re.M); text = text.rstrip().removesuffix("}") + f"  {n} = {lua(m)},\n}}\n"
    open(f, "w").write(text)
    print(f"{len(baked)} clips on {sum(map(len, FIGHTERS.values()))} rigs")
if __name__ == "__main__": main()
