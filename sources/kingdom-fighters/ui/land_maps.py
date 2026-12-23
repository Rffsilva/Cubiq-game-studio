"""The map of each of the six lands (M out there): its picture in nine pieces (lands/build.py makes them), fog, marks where the layout puts them, and lines that cross where you stand."""
import importlib.util, os
from kit import *
HERE = os.path.dirname(os.path.abspath(__file__))
def _layout(): s = importlib.util.spec_from_file_location('lands_layout', HERE+'/../lands/layout.py'); m = importlib.util.module_from_spec(s); s.loader.exec_module(m); return m
L = _layout()
S, X0, Y0, FOG, LINES = 740, 30, 102, 14, 40      # the map's side and corner in the window; scripts/menu_gates.luau knows FOG and LINES too
def screens(window):
    out = []
    for i, name in enumerate(L.IDS):
        d = L.land(i); N = d['nodes']; s = Screen('map_'+name, 'the map of a land'); window(s, tabs=False); at = lambda x, z: (X0+(x+100)/200*S, Y0+(z+100)/200*S)
        s.panel('mp_e', X0-3, Y0-3, S+6, S+6, GOLD_D); s.panel('mp_b', X0, Y0, S, S, INK)
        t = S/3; e = t*90/88/.94                   # a picture keeps 6 of 100 free at its rim, and each piece shows one voxel of its neighbours
        for k in range(9): s.icon(f'mp{k+1}', round(X0+(k % 3+.5)*t-e/2, 1), round(Y0+(k//3+.5)*t-e/2, 1), round(e, 1), f'ld_map_{name}_{k+1}')
        f = S/FOG
        for k in range(FOG*FOG): s.panel(f'f{k+1}', round(X0+k % FOG*f, 1), round(Y0+k//FOG*f, 1), round(f+.6, 1), round(f+.6, 1), '#1B1620E4', f'f{k+1}')
        q = S/LINES
        for k in range(LINES): s.panel(f'x{k+1}', round(X0+(k+.5)*q-1.5, 1), Y0, 3, S, '#FFF4D0A0', f'x{k+1}'); s.panel(f'y{k+1}', X0, round(Y0+(k+.5)*q-1.5, 1), S, 3, '#FFF4D0A0', f'y{k+1}')
        def mark(id, x, z, w, text=None):
            x, y = at(x, z); x = min(max(x, X0+w/2+2), X0+S-w/2-2); y = min(max(y, Y0+w/2+2), Y0+S-w/2-2)
            s.slot(id, round(x-w/2, 1), round(y-w/2, 1), w, bg=f'{{{id}b}}', show=id+'b', text=text, color='#FFFFFF')
        for k, c in enumerate(d['camps']): mark(f'c{k+1}', c['x'], c['z'], 32, str(k+1))
        for k, y in enumerate(d['yards']): mark(f'b{k+1}', y['x'], y['z'], 50)
        for id, x, z in (('gate', *N['gate'][:2]), ('shop', N['out'][0]+9, N['out'][1]-4), ('board', N['out'][0]-9, N['out'][1]-4), ('god', N['hub'][0], N['hub'][1]-8), *((n, *N[n][:2]) for n in ('spring', 'mast', 'mouth'))): mark(id, x, z, 46 if id == 'god' else 36)
        x = X0+S+26; w = W-30-x; s.text('m_sub', x, 100, w, 30, '{m_sub}', BODY, GOLD)
        for k in range(1, 5): y = 138+(k-1)*56; s.slot(f'y_{k}', x, y, 48, value=f'm_b{k}', bg=STONE_D, click=False, show=f'm_b{k}'); s.text(f'm_n{k}', x+60, y, 300, 48, f'{{m_n{k}}}', BODY, BONE); s.text(f'm_s{k}', x+360, y, w-360, 48, f'{{m_s{k}}}', SMALL, f'{{m_c{k}}}', 'right')
        s.text('m_ct', x, 372, w, 28, 'Camps', SMALL, HEAD); s.text('m_ck', x, 402, 340, 220, '{m_ck}', SMALL, BONE); s.text('m_cs', x+340, 402, w-340, 220, '{m_cs}', SMALL, MUTED, 'right')
        s.text('m_jt', x, 636, w, 28, '{m_jt}', SMALL, HEAD); s.text('m_j', x, 664, w, 104, '{m_j}', SMALL, BONE); s.text('m_f', x, 776, w, 60, '{m_f}', SMALL, '#8FB8F0', show='m_f'); out.append(s)
    return out
W = 1400
