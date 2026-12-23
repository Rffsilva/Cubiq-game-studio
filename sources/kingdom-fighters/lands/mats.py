"""The colours of the lands: from the original's palettes (data/world/regions), a little lighter where a high camera must read them."""
from canvas import mat
STRANDS = {}
def g(n, c, length=0, tip=None, density=1, bend=.5, **k):
    i = mat('ld_'+n, c, **k)
    if length: STRANDS['ld_'+n] = dict(kind='grass', length=length, density=density, bend=bend, **(dict(tip_color=tip) if tip else {}))
    return i
wood = [g('wood_a', '#80593a'), g('wood_b', '#6d4a2d'), g('wood_c', '#543821')]; char = [g('char_a', '#2e2624'), g('char_b', '#40332e')]
iron, iron_b = g('iron', '#5c5c66', rough=.45, metal=True), g('iron_b', '#41414b', rough=.5, metal=True); rust, rust_b = g('rust', '#a85929'), g('rust_b', '#7a4022')
bone, bone_b = g('bone', '#e6dbbd'), g('bone_b', '#c4b592'); hide, hide_b = g('hide', '#9e7347'), g('hide_b', '#6b4a2e'); rope = g('rope', '#b59a68')
gold = g('gold', '#f0c040', rough=.35, metal=True, glow=.05); fire = g('fire', '#ffc04a', glow=.9); ember = g('ember', '#f2611f', glow=.75)
red, ochre, black, violet, teal = g('red', '#b82e26'), g('ochre', '#d99e2e'), g('black', '#1c181c'), g('violet', '#5e4a7c'), g('teal', '#3f8c80')
stone = [g('stone_a', '#85857a'), g('stone_b', '#73736a'), g('stone_c', '#5f5f58')]; blue = g('blue', '#8fe0f0', glow=.7); green = g('green', '#7ef0b0', glow=.6); white = g('white', '#f0ede4')
# Per land: gr = ground, four shades; mu = roads and camp floors; ro = rock; deep = the inside nobody sees; liq = its liquid; lf = leaves.
class P: pass
def land(k, gr, mu, ro, liq, lf, strands=None, liquid=True, glow=0, tip=None):
    p = P(); p.gr = [g(f'{k}_gr{i}', c, *( (strands[i], tip) if strands and strands[i] else ())) for i, c in enumerate(gr)]; p.mu = [g(f'{k}_mu{i}', c) for i, c in enumerate(mu)]
    p.ro = [g(f'{k}_ro{i}', c) for i, c in enumerate(ro)]; p.liq = g(f'{k}_liq', liq, rough=.15 if not glow else .6, glow=glow, liquid=liquid); p.lf = [g(f'{k}_lf{i}', c) for i, c in enumerate(lf)]; return p
L = dict(
    scrapmoor=land('sc', ['#5c7343', '#6b8248', '#4f6239', '#7a7d42'], ['#6b5038', '#7a5d40', '#5b4431'], ['#6f6a58', '#5e594c', '#7f7864'], '#3d656a', ['#6f8a45', '#5a733a', '#86984c'], (.16, .22, .3, .12)),
    barrowfields=land('ba', ['#4d5a50', '#5a655a', '#414c45', '#6a7066'], ['#665548', '#776452', '#4b413d'], ['#6a6a72', '#585860', '#7d7d84'], '#16222c', ['#4a5449', '#5a6455', '#3c463f'], (.13, .17, .22, 0), tip='#93a08e'),
    warcamp=land('wa', ['#7a6544', '#8a7248', '#69543a', '#94824f'], ['#77503d', '#85604a', '#643f30'], ['#8a4c38', '#74402f', '#a05c42'], '#5e1f22', ['#8f7a3e', '#776431', '#a58d48'], (.12, .2, 0, .26), tip='#c9b070'),
    deepmoss=land('de', ['#356549', '#427556', '#2a523c', '#4f7f4c'], ['#4a4038', '#574b40', '#3b342e'], ['#565b64', '#474b54', '#676d75'], '#1c3c4c', ['#2f6b50', '#3f8060', '#24553f'], (.1, .16, .1, .24), tip='#7fc08a'),
    ember_marches=land('em', ['#3f3639', '#4a4043', '#342c2f', '#544447'], ['#4d3a35', '#5a453d', '#3f2f2b'], ['#4c4852', '#3d3a43', '#5b5661'], '#e2491a', ['#5a2f26', '#7a3a28', '#40262a'], liquid=False, glow=.3),
    cinderspine=land('ci', ['#5b5b63', '#6a6a72', '#4d4c55', '#7c7c84'], ['#463f45', '#544c52', '#393439'], ['#6d6970', '#5a565e', '#85818a'], '#9cd0ea', ['#8f4526', '#a95a2e', '#6f3520'], liquid=False))
shroom, shroom_b, shroom_c = g('shroom', '#4a3f8c'), g('shroom_b', '#6353ad'), g('stem', '#cfc8b4'); snow, snow_b = g('snow', '#dfe6ee'), g('snow_b', '#c3cfdc'); ice = g('ice', '#8fc4e2', rough=.2); scale, scale_b = g('scale', '#4c9e8c'), g('scale_b', '#2e6b66'); ink = g('ink', '#241c36'); brass = g('brass', '#c08a3a', rough=.4, metal=True)
