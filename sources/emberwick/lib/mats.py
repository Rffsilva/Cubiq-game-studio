"""The shared colours of the island (see DESIGN.md). from mats import *"""
from canvas import mat
_T = '''grass_a #3d5c3a|grass_b #46683f|grass_c #35523a|grass_d #547548|dirt_a #5b4937|dirt_b #6a5641|path_a #857058|path_b #937d62|path_c #766350
sand_a #b7a37c|sand_b #a8956f|sand_c #c4b28c|rock_a #636a70|rock_b #555c63|rock_c #727980|rock_d #4a5158|rock_moss #51624a
stone_a #7d8184|stone_b #6e7377|stone_c #8b8e8e|stone_gap #3c4146|wood_a #6d4f38|wood_b #5d432f|wood_c #7c5c42|wood_dark #35281f|wood_wet #42382f
plaster_a #cfc3a8|plaster_b #bfb296|thatch_a #9b8350|thatch_b #87713f|slate_a #46525e|slate_b #526070|slate_c #3b4650|rust #7a4630|rope #b8a27a
canvas_red #8f3a30|canvas_blue #3b5a78|canvas_cream #d8cbaa|leaf_a #2f5138|leaf_b #3b6342|leaf_c #274533|bark_a #4b3b30|bark_b #594738|cracked_rock #8a6a52'''
for _l in _T.replace('\n', '|').split('|'):
    _n, _c = _l.split(); globals()[_n] = mat(_n, _c, .55 if _n.startswith('slate') else .9)
iron = mat('iron', '#34383d', .5, metal=True); brass = mat('brass', '#b08a45', .35, metal=True)
window_glow = mat('window_glow', '#ffb765', .8, glow=.55, var=.06); lamp_glow = mat('lamp_glow', '#ffcf86', .8, glow=.95, var=.04)
gloom_glow = mat('gloom_glow', '#3be0c8', .8, glow=.6, var=.05); crystal_blue = mat('crystal_blue', '#6fd0ff', .3, glow=.5, var=.08)
water = mat('water', '#2b5d74', .1, liquid=True)
GRASS = [grass_a, grass_b, grass_c, grass_d]; ROCK = [rock_a, rock_b, rock_c, rock_d]; STONE = [stone_a, stone_b, stone_c]; WOOD = [wood_a, wood_b, wood_c]
PLASTER = [plaster_a, plaster_b]; THATCH = [thatch_a, thatch_b]; SLATE = [slate_a, slate_b, slate_c]; PATH = [path_a, path_b, path_c]; SAND = [sand_a, sand_b, sand_c]; DIRT = [dirt_a, dirt_b]; LEAF = [leaf_a, leaf_b, leaf_c]; BARK = [bark_a, bark_b]
