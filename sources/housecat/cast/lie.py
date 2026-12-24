"""The cat's two lying poses, joint by joint. Kata keeps the feet planted and lifts the body off the floor to do so,
which makes a squat of them. Here the legs fold: thigh forward, shin back; upper arm back, forearm flat to the front."""
FOLD = dict(leg=75, knee=-95, foot=20, arm=-60, elbow=140, hand=-80)
LOW = -0.60                                                                # hips from 0.93 down to 0.33

def clip(length, still, breath):
    """still: joint to rotation; breath: joint to what is added halfway"""
    t = {f'{j}_{s}': [dict(t=0, rot=[0, 0, a])] for j, a in FOLD.items() for s in 'lr'}
    t['hips'] = [dict(t=0, rot=still.pop('hips', [0, 0, 0]), pos=[0, LOW, 0])]
    for j, r in still.items():
        b = breath.get(j)
        t[j] = [dict(t=0, rot=r)] + ([dict(t=length/2, rot=[x+y for x, y in zip(r, b)]), dict(t=length, rot=r)] if b else [])
    return dict(length=length, looping=True, tracks=t)

CLIPS = dict(
    loaf=clip(4, dict(chest=[0, 0, 0], neck=[0, 0, -8], head=[0, 0, 4], tail=[0, 50, 38], tail2=[0, 60, 22], tail3=[0, 40, 20]), dict(chest=[0, 0, 1.6], neck=[0, 0, -4], tail2=[0, 8, 0])),
    curl=clip(3.6, dict(spine=[0, -44, 0], chest=[0, -46, 0], neck=[0, -40, -34], head=[10, -24, -4], tail=[0, 58, 40], tail2=[0, 56, 22], tail3=[0, 40, 20]), dict(chest=[0, 0, 2], neck=[0, 0, -2])))
