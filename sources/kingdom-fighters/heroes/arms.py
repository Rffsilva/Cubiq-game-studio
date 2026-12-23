"""What people hold, from the original's models: +x is the way it points, its edge -y, the hand closes at the middle."""
import numpy as np, re, os
import forge as F
from forge import W, KF
import dress as D
K = .0145
TWO = set('greatmaul stonehead_maul clawband_maul jotun_rune_maul dawnbreaker squire_morning_star lionheart_morning_star falling_star gloamfrost_spellblade cutpurse_blade frostfang_spellblade black_ice_spellblade windreaper novice_scythe lotus_blade ascended_reaper warcleaver orc_greataxe troll_treetrunk throks_bloodmaul twin_cleavers wardens_chainhook'.split())
POLE = set('elderthorn_spear sharpened_branch thornwarden_spear world_tree_spear colosseum_halberd pit_halberd myrmidon_halberd eagle_standard bone_halberd demon_glaive drake_wyrmspear kingdom_halberd spear farmer_pitchfork keeper_pike warden_halberd gravedigger_spade skullbanner_pole'.split())
STAVES = set('staff birch_staff archmage_staff sunspire_staff last_rite_sceptre acolyte_staff solar_disc_sceptre sun_pontiff_sceptre timekeeper_staff baron_scepter flamecaller_staff'.split())
CHAINS = dict(censer_flail=26, squire_flail=24, lionheart_censer=28, seraph_censer=30, penitent_lash=62, rope_scourge=56, hierophant_scourge=64, pontiff_sunlash=68)
SHIELD = {s: i for i, s in enumerate(W.SHIELDS)}
SEALS = ('wooden_ankh', 'sunward_seal', 'hierophant_seal', 'blazing_ankh', 'seal_of_winter'); ORBS = ('cracked_crystal', 'catalyst', 'caged_crystal', 'starheart_catalyst', 'hexmasters_focus')
def chain(name, n):
    """A flail's or whip's chain and head, straight out from the handle; the clips do the swinging."""
    lo = -15; m = F.Mesh(); whip = n > 40; col = dict(rope_scourge=W.ROPE if hasattr(W, 'ROPE') else '#b08a5a', hierophant_scourge='#e0b050', pontiff_sunlash='#ffd47a', penitent_lash='#7a4a2c').get(name, '#8d939e')
    step = 4.2 if whip else 3.4; pts = np.arange(lo, lo-n, -step)
    for i, z in enumerate(pts):
        r = 1.9-(1.0*i/len(pts) if whip else 0); m += F.box((np.sin(i*.55)*(2.6 if whip else 0), 0, z), (r*(1.1 if i % 2 else 2), r*(2 if i % 2 else 1.1), step*1.05), col)
    if name not in W.HEADS: return m
    h = W.HEADS[name][0]()
    return m+h.move(0, 0, lo-n-(0 if whip else 5))
def held(name):
    """-> (mesh in metres, how it is carried)"""
    m = D.clean(W.WEAPONS[name][0]())
    if name in W.SHIELDS:                            # on the left forearm, its face to the outside
        k = .0115; return m.apply(lambda p: np.stack([p[:, 0], p[:, 2], -p[:, 1]-3], 1)*k), 'shield'
    if name in ORBS or name in SEALS: return m.apply(lambda p: np.stack([-p[:, 2]-(4 if name in ORBS else 0), -p[:, 0], p[:, 1]], 1)*.0125), 'left'
    if name in W.BOOKS: return m.apply(lambda p: np.stack([p[:, 2]+5, p[:, 1], p[:, 0]], 1)*.0135), 'book'
    if W.WEAPONS[name][2]: return m.apply(lambda p: np.stack([p[:, 2], p[:, 0], p[:, 1]], 1)*K), 'bow'
    if name in CHAINS: m = m+chain(name, CHAINS[name])
    sh = 24 if name in TWO else 48 if name in POLE else 42 if name in STAVES else 5
    return m.apply(lambda p: np.stack([-p[:, 2]-sh, -p[:, 0], p[:, 1]], 1)*K), 'two' if name in TWO else 'pole' if name in POLE else 'staff' if name in STAVES else 'one'
def shots():
    """What flies: along +x."""
    out = {}
    def arrow(tip, wood='#8a5a34', feather='#ece4d0', n=30): 
        m = F.tube([(0, 0, 0), (n, 0, 0)], [.9, .9], 5, wood)+F.cone((n-1, 0, 0), (n+7, 0, 0), 2.6, 4, tip)
        for a in (0, 120, 240): m += F.box((3, 0, 2.2), (6, .8, 3.2), feather).rot('x', a)
        return m
    out['arrow'] = arrow('#c4cad4'); out['bolt'] = arrow('#5a5f6a', '#5e3c22', '#a8242f', 18)
    for n, w in dict(knife='kestrel_knives', axe='bloodsand_axe', spear='elderthorn_spear', halberd='colosseum_halberd').items(): out[n] = D.clean(W.WEAPONS[w][0]()).apply(lambda p: np.stack([-p[:, 2]-55*(n in ('spear', 'halberd'))-25*(n in ('knife', 'axe')), -p[:, 0], p[:, 1]], 1))
    return {k: m.apply(lambda p: p*K) for k, m in out.items()}
