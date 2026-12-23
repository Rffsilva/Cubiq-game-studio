-- world: none
-- Made by sources/kingdom-fighters/data/convert.py. Do not edit.
return {
["fighters/brigand"]={display_name="Brigand",max_health=120,move_speed=207,body_radius=25,weapon="@weapons/club/club",dodge="@actions/dodge",ai="@ai/brigand",supers={"@supers/super_fireball","@supers/barrage"},helm="@armor/leather/helm",gloves="@armor/leather/gloves",chest="@armor/leather/chest",pants="@armor/leather/pants",refill_on_ko=false,_class="FighterStats"},
["fighters/dummy"]={display_name="Training Dummy",max_health=200,move_speed=0,body_radius=26,weapon="@weapons/training_dummy/training_dummy",ai_attack_interval=120,_class="FighterStats"},
["fighters/player"]={display_name="Player",max_health=200,health_regen=true,dodge="@actions/dodge",specials={"@specials/fireball","@specials/lightning_dash","@specials/dragon_punch"},supers={"@supers/super_fireball","@supers/barrage"},_class="FighterStats"}
}
