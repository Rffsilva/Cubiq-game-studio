-- world: none
-- Made by sources/kingdom-fighters/data/convert.py. Do not edit.
return {
["capstone_points"]=6,
["styles"]={cleric={{id="shepherd",name="Shepherd",text="Heals the party."},{id="battle_priest",name="Battle priest",text="Heals by fighting."},{id="warden",name="Warden",text="Holds ground with zones and control."}},assassin={{id="blade",name="Blade",text="Agility: knives, cuts and one target."},{id="shadow",name="Shadow",text="Intelligence: shadow beasts and frost."},{id="phantom",name="Phantom",text="Fused: your Shades repeat your cuts."}},barbarian={{id="wall",name="Wall",text="Holds the enemy and takes less."},{id="reaver",name="Reaver",text="Bleeding and raw damage."},{id="quake",name="Quake",text="Ground and control."}},crusader={{id="templar",name="Templar",text="Strength: stand in front, hold the line."},{id="chaplain",name="Chaplain",text="Spirit: heals and holy fire."},{id="zeal",name="Zeal",text="Fused: your blows heal and your prayers strike."}},druid={{id="beast",name="Beast",text="Strength: tank and maul."},{id="grove",name="Grove",text="Intelligence: roots, thorns, familiars."},{id="wild",name="Wild",text="Fused: your blows and your nature feed each other."}},gladiator={{id="champion",name="Champion",text="Strength: tank and heavy blows."},{id="skirmisher",name="Skirmisher",text="Agility: thrown weapons, reach and Marks."},{id="showman",name="Showman",text="Fused: throw, then strike what you threw at."}},monk={{id="reaper",name="Reaper",text="Agility: scythe arcs and Marks."},{id="abbot",name="Abbot",text="Spirit: bells, prayers and heals."},{id="wheel",name="Wheel",text="Fused: the Mark of Life, your cuts mend the party."}},ranger={{id="hunter",name="Hunter",text="One prey, deep Marks."},{id="volley",name="Volley",text="Many shots, many targets."},{id="trapper",name="Trapper",text="Control and ground."}},scholar={{id="sage",name="Sage",text="Glyphs and familiars: Intelligence."},{id="cantor",name="Cantor",text="Psalms and mending: Spirit."},{id="illuminator",name="Illuminator",text="Familiars that heal, heals that burn."}},wizard={{id="fire",name="Fire",text="Burning and bursts."},{id="frost_force",name="Frost and force",text="Slows, Roots and shoves."},{id="summoner",name="Summoner",text="Familiars and things that stay."}}},
["xp_per_level"]=1000,
["max_level"]=20,
["node_cost"]=8,
["base_divisor"]=4,
["base_min"]=3,
["cast_snap_startup"]=10,
["purpose_status"]={control="rooted",zoning="slowed",mobility="slowed",starter="slowed",extender="slowed",displacement="slowed",crowd="burning",burst="staggered",finisher="staggered",reversal="staggered",poke="bleeding"},
["default_status"]="poisoned"
}
