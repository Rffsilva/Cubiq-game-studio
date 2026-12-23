-- world: none
-- Every cue other parts may call: Snd.cue(name, where, volume). name = {file, volume}. Any file of the bank works by its own name as well
-- (ui_select, gate_open, jingle_fight, windup_l, amb_forge ...); a name nobody knows is silent.
return {
-- Menus (where = the player)
ui_click = {"ui_select", 1}, ui_confirm = {"ui_select", 1}, ui_hover = {"ui_move", 1}, ui_back = {"ui_back", 1}, ui_tab = {"ui_tab", 1}, ui_open = {"ui_open", 1}, ui_close = {"ui_close", 1},
ui_error = {"ui_error", 1}, ui_slider = {"ui_slider", 1}, ui_start = {"ui_start", 1}, talk = {"ui_open", 0.8}, book = {"book_open", 1}, page = {"book_page", 1}, tree_pick = {"ui_select", 1}, save_point = {"area_clock", 0.8},
-- Growing (where = the player)
levelup = {"jingle_levelup", 1}, quest_step = {"quest_done", 0.6}, jingle_quest_step = {"quest_done", 0.6}, level_up = {"jingle_levelup", 1}, skill_level = {"skill_level_up", 1}, skill_learned = {"skill_learned", 1}, quest_done = {"quest_done", 1}, quest_new = {"bounty_take", 1}, quest_claim = {"bounty_paid", 1},
bounty_take = {"bounty_take", 1}, bounty_paid = {"bounty_paid", 1}, kingdom_level = {"jingle_levelup", 1},
-- Loot and gear (coins lift their pitch when they come one after the other)
gold = {"gold_pickup", 0.8}, coins = {"gold_pickup", 0.8}, gold_drop = {"gold_drop", 0.9}, potion = {"potion_pickup", 0.8}, pickup = {"potion_pickup", 0.8}, chest = {"chest_open", 1},
drop_normal = {"sting_normal", 1}, drop_uncommon = {"sting_uncommon", 1}, drop_rare = {"sting_rare", 1}, drop_unique = {"sting_unique", 1}, equip = {"weapon_equip", 1}, swap = {"swap", 1},
gem_upgrade = {"gem_upgrade", 1}, gem_enchant = {"gem_upgrade", 1}, gem_prime = {"gem_upgrade", 1}, gem_fail = {"gem_upgrade_fail", 1}, gem_destroyed = {"gem_destroyed", 1}, jewel_shuffle = {"jewel_shuffle", 1}, gear_upgrade = {"gem_upgrade", 1}, sell = {"gold_pickup", 0.8}, restock = {"quartermaster", 1},
-- Kingdom
castle_build = {"castle_build_stone", 1}, build_wood = {"castle_build_wood", 1}, build_stone = {"castle_build_stone", 1}, build_iron = {"castle_build_iron", 1}, build_order = {"castle_goods", 1}, goods = {"castle_goods", 1},
passive = {"castle_oath", 1}, door = {"castle_door", 1}, gate = {"gate_open", 1}, work_farm = {"castle_goods", 0.7}, work_lumber = {"castle_build_wood", 0.7}, work_quarry = {"castle_build_stone", 0.7}, work_smith = {"castle_build_iron", 0.7},
realm_open = {"realm_open", 1}, realm_move = {"realm_move", 1}, realm_march = {"realm_march", 1}, realm_raid = {"realm_raid", 1}, realm_beaten = {"realm_beaten", 1}, realm_collect = {"realm_collect", 1},
-- Outings
fight = {"jingle_fight", 1}, camp_woke = {"jingle_fight", 1}, patrol_spotted = {"jingle_fight", 1}, ambush = {"jingle_fight", 1}, camp_cleared = {"jingle_round_win", 1}, round_win = {"jingle_round_win", 1}, wave = {"jingle_fight", 1},
hard_wave = {"jingle_hard_wave", 1}, victory = {"jingle_victory", 1}, defeat = {"jingle_defeat", 1}, room_cleared = {"gate_open", 1}, boss_warn = {"boss_warn", 1}, tombstone = {"tombstone_fall", 1}, revive = {"tombstone_revive", 1},
-- Battles
horn = {"siege_horn", 1}, hit_heavy = {"siege_gate_hit", 1}, impact_heavy = {"attack_ram", 1}, siege_start = {"siege_horn", 1}, attack_start = {"attack_march", 1}, siege_wave = {"siege_wave", 1}, enemy_horn = {"siege_horn_enemy", 1}, gate_hit = {"siege_gate_hit", 1}, ram = {"attack_ram", 1}, gate_weak = {"siege_gate_weak", 0.9},
gate_break = {"siege_gate_break", 1}, ally_down = {"siege_ally_down", 0.5}, final_push = {"siege_final_push", 1}, siege_won = {"siege_won", 1}, siege_lost = {"siege_lost", 1}, attack_won = {"attack_taken", 1}, attack_lost = {"attack_repelled", 1},
order_push = {"siege_order_push", 1}, order_hold = {"siege_order_hold", 1}, order_fall = {"siege_order_fall", 1}, hire = {"siege_hire", 1},
-- What bosses and gods warn with and do (the events of boss.luau; from the original's WorldCues)
burrow_start = {"cue_earth", 1}, burrow_bell = {"cue_bell", 0.9}, burrow_erupt = {"strike_thorns", 0.9}, plate = {"cue_plate", 0.9}, charge_aim = {"cue_timber", 1}, charge_end = {"ground_fissure", 0.8}, jam = {"cue_timber", 0.7},
fire_out = {"cue_snuff", 0.9}, fires_out = {"cue_snuff", 1}, fire_relit = {"cue_flame", 0.7}, song_melee = {"cue_song_melee", 0.9}, song_ranged = {"cue_song_ranged", 0.9}, song_magic = {"cue_song_magic", 0.9}, song_holy = {"cue_song_holy", 0.9},
wrong_note = {"cue_song_wrong", 0.7}, grave_dug = {"cue_grave_open", 0.9}, grave_stir = {"cue_grave_stir", 0.8}, grave_filled = {"cue_grave_filled", 0.8}, grave_bell = {"cue_grave_rise", 1}, plume = {"cue_plume_arm", 0.9}, riposte = {"cue_plume_riposte", 1},
ink_warn = {"cue_ink_light", 0.9}, ink_flip = {"cue_ink_burn", 0.8}, hour = {"cue_morwen_clock", 0.7}, court_raised = {"cue_morwen_court", 0.9}, veil = {"cue_morwen_veil", 1}, rain = {"cue_morwen_weep", 0.6}, crown = {"cue_morwen_crown", 1},
bones_turn = {"deflect", 0.5}, chant_slam_start = {"cue_drum", 1}, chant_beat = {"cue_drum", 0.5}, bond_start = {"cue_breath", 0.8}, contract_named = {"cue_gavel", 0.9}, tide_warn = {"cue_flame", 1}, verdict_read = {"cue_gavel", 1},
anvil_rings = {"cue_bell", 0.9}, drake_rise = {"cue_breath", 1}, shadows = {"cue_earth", 0.8}, breath_aim = {"cue_breath", 1}, egg_hatch = {"cue_earth", 0.6}, cavein_warn = {"cue_earth", 1}, vent = {"cue_flame", 0.6}, heat_vent = {"cue_flame", 0.6},
boulder_land = {"ground_fissure", 0.7}, geyser = {"cue_flame", 0.8}, beam = {"shot_beam", 0.9}, blink = {"strike_flames", 0.8}, mirror = {"cue_ink_light", 0.8}, shatter = {"barrier_break", 1}, ice_shatter = {"barrier_break", 1},
frozen = {"area_frost", 0.8}, ice_wall = {"area_frost", 1}, plague = {"strike_thorns", 0.6}, larva_burst = {"strike_thorns", 0.8}, larva_broken = {"bones_broken", 0.6}, plate_broken = {"armor_clang", 1}, banner_bearer = {"siege_horn_enemy", 0.6},
cart_in = {"cue_timber", 0.5}, cart_eaten = {"castle_goods", 1}, cart_broken = {"siege_gate_hit", 0.8}, coin = {"gold_drop", 1}, hunted = {"windup_s", 0.9}, raise_fallen = {"bones_rise", 0.9}, sacrifice = {"bones_rise", 0.8},
molt = {"area_roar", 0.7}, boss_ramp = {"area_roar", 0.6}, boss_phase = {"area_roar_low", 1}, floor_start = {"area_roar_low", 1}, ring_start = {"strike_flames", 1}, phase_start = {"jingle_fight", 1}, phase_done = {"gate_open", 0.8},
-- A god's marked blows land (their warning is played with the mark on the ground)
strike_slam = {"area_quake", 1}, strike_sweep = {"area_sweep", 1}, strike_clap = {"strike_clap", 1}, strike_hunt = {"area_shockwave", 0.9}, strike_hand = {"area_shockwave", 0.9}, strike_rain = {"strike_rune", 0.6}, strike_pike = {"shot_spear", 1},
strike_boulder = {"ground_fissure", 0.8}, strike_quake = {"area_quake", 1}, strike_fall = {"ground_fissure", 0.8}, strike_bolt = {"strike_lightning", 0.9}, strike_meteor = {"strike_meteor", 0.9}, strike_geyser = {"strike_flames", 0.9},
shadow_land = {"ground_fissure", 0.8}, drake_dive = {"windup_l", 1}, drake_crash = {"area_quake", 1}, breath = {"area_flames", 1}, egg_laid = {"cue_grave_stir", 0.6}, egg_broken = {"bones_broken", 0.8}, ice_crack = {"cue_plate", 1},
arcs = {"area_sky_bolts", 0.7}, arc_strike = {"strike_lightning", 0.8}, gust_warn = {"cue_breath", 1}, beam_flip = {"shot_beam", 0.8}, tide_flood = {"area_flames", 1}, tide_ebb = {"cue_snuff", 0.8}, verdict_guilty = {"cue_gavel", 1}, verdict_overruled = {"parry_ok_plain", 0.8},
reforged = {"castle_build_iron", 0.8}, armor_doubled = {"cue_bell", 0.9}, clause_broken = {"barrier_break", 1}, lanes = {"windup_m", 1}, lane_struck = {"cue_gavel", 0.9}, hand_burn = {"strike_flames", 0.7}, collector_in = {"cue_bell", 0.7}, collector_broken = {"gold_drop", 1},
collected = {"hit_taken", 0.9}, pylon_cut = {"cue_snuff", 0.9}, rule_read = {"cue_gavel", 1}, banner_up = {"siege_horn_enemy", 0.6}, banner_cut = {"siege_gate_hit", 0.8}, drum_broken = {"bones_broken", 0.9}, drum_raised = {"cue_drum", 0.9}, chant_slam = {"area_quake", 1},
bond_cut = {"barrier_break", 0.8}, bond_revive = {"area_roar", 0.8}, rage = {"area_roar", 0.7}, formation_in = {"attack_march", 0.8}, window_open = {"parry_ok_flash", 0.8}, window_closed = {"guard_raise", 1}, formation_broken = {"siege_gate_hit", 1}, formation_locked = {"cue_timber", 0.8},
pikes = {"shot_spear", 1}, boulders = {"ground_fissure", 0.9}, rider_aim = {"windup_m", 1}, rider_end = {"ground_stampede", 0.8}, tide_crush = {"area_quake", 1}, song = {"cue_song_magic", 0.9}, song_warn = {"cue_bell", 0.5}, moss_grew = {"area_bloom", 0.5}, moss_cut = {"swing_nature_m", 0.8},
moss_heal = {"heal", 0.6}, boulder_broken = {"ground_fissure", 0.6}, boulder_home = {"area_quake", 0.8}, volley = {"windup_s", 0.9}, boil_over = {"strike_thorns", 0.9}, cavein = {"area_quake", 0.9}, heave_warn = {"cue_earth", 1}, heave = {"area_quake", 1}, spray = {"shot_boulder", 0.9},
quake_line = {"ground_fissure", 0.8}, crush = {"hit_blunt_h", 1}, slope_warn = {"cue_timber", 1}, slope_turn = {"cue_earth", 1}, quarters_warn = {"cue_earth", 1}, quarters_flip = {"ground_fissure", 1}, phase_rest = {"gate_open", 0.8}, bones = {"bones_rise", 0.9},
hand_strike = {"area_quake", 1}, summon = {"area_roar", 0.7},
burst = {"strike_flames", 1}, heal_wave = {"area_holy_light", 0.55}, dash_attack = {"dash", 0.7},
}
