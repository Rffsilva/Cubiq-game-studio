"""Fine surfaces for the island's materials: textures and real grass, leaves and ivy. python3 surface.py PROJECT"""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
from mcp import Mcp
TEXTURE = {
    'turf': 'grass_* wind_grass', 'foliage': 'leaf_* ivy_*', 'soil': 'dirt_* path_* minefloor_* silt ochre_*', 'sand': 'sand_*',
    'rock': 'rock_a rock_b rock_c rock_d stone_* deep_* coal_a coal_b coal_c coal burnt_* cracked_rock wind_rock_* wet_stone* hearthstone_* soot_stone slate_* wet_slate',
    'mossy_rock': 'rock_moss', 'concrete': 'plaster_* lime_* tower_* wet_plaster* whale_bone_* grime brick_* old_tile_* barnacle_* mosaic_*',
    'bark': 'bark_* root_bark ghost_bark_* nest_twig', 'planks': 'wood_* board_pale paint_*', 'fur': 'thatch_* feather_white',
    'cloth': 'canvas_* curtain linen flag_* moth_silk_* rope net', 'worn_metal': 'iron brass rust rust_light copper_old verdigris_*'}
STRANDS = [('grass_* weed_*', dict(kind='grass', length=.15)), ('wind_grass', dict(kind='grass', length=.22, bend=.8)), ('reed', dict(kind='grass', length=.2)),
           ('leaf_* ivy_*', dict(kind='leaves'))]
def main(proj):
    m = Mcp(proj); have = [x['name'] for x in m.call('material_list')['materials']]
    import fnmatch
    names = lambda w: [n for n in have if any(fnmatch.fnmatch(n, p) for p in w.split())]
    for t, w in TEXTURE.items(): m.call('material_texture', materials=names(w), texture=t)
    for w, s in STRANDS:
        for n in names(w): m.call('material_strands', material=n, strands=s)
    m.close()
if __name__ == '__main__': main(sys.argv[1])
