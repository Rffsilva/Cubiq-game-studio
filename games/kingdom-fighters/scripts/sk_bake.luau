-- world: none
-- Made by sources/kingdom-fighters/skills/bake.py from the original's skill_upgrades.gd. Do not edit.
-- Skills are copied with everything they refer to already looked up, so a baked Skill holds tables, never "@paths".
local DB = require("db")
local B = {}
local DATA = DB.json("skill_trees")
local CFG = DB.get("sim_config")
local live, metas = {}, {}
local function resolve(v)
	local out = table.clone(v)
	for k, x in v do
		if type(x) == "string" and string.sub(x, 1, 1) == "@" then out[k] = B.live(string.sub(x, 2))
		elseif type(x) == "table" and k ~= "form_moves" then out[k] = resolve(x) end
	end
	return setmetatable(out, getmetatable(v))
end
-- The resource at a path of the data with its references followed; the same table every time.
function B.live(path)
	local have = live[path]
	if have then return have end
	local v = DB.get(path)
	if type(v) ~= "table" then return nil end
	local out = setmetatable(table.clone(v), getmetatable(v))
	live[path] = out
	for k, x in v do
		if type(x) == "string" and string.sub(x, 1, 1) == "@" then out[k] = B.live(string.sub(x, 2))
		elseif type(x) == "table" then out[k] = resolve(x) end
	end
	out._path = path
	return out
end
local function LOAD(path) return B.live((string.gsub(string.gsub(path, "^res://data/", ""), "%.tres$", ""))) end
local SAMPLE = {ActionData = "specials/fireball", ProjectileData = "specials/fireball_projectile", BuffData = "statuses/burning"}
local function NEW(class) return setmetatable({_class = class}, getmetatable(DB.get(SAMPLE[class]))) end
local function DUP(x) return setmetatable(table.clone(x), getmetatable(x)) end
local function PATH(a) return a.baked_from or (a._path and "res://data/" .. a._path .. ".tres") or "" end
local function DIV(a, b) local q = a / b return q < 0 and math.ceil(q) or math.floor(q) end
local function GET(t, k, d) local v = t[k] if v == nil then return d end return v end
local function INT(v) if v == nil or v == false then return 0 elseif v == true then return 1 end return DIV(tonumber(v) or 0, 1) end
local function BOOL(v) return v ~= nil and v ~= false and v ~= 0 end
local function STR(v) return v == nil and "" or tostring(v) end
local function CLAMP(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function IN(x, t) if #t > 0 then return table.find(t, x) ~= nil end return t[x] ~= nil end
local function AT(t, k) if type(k) == "number" then return t[k < 0 and #t + 1 + k or k + 1] end return t[k] end
-- What GDScript goes through: a number's 0 to n - 1, a list's values, a dictionary's keys.
local function SET(t, k, v) t[k] = v end
local function EACH(x)
	local out = {}
	if type(x) == "number" then for k = 0, x - 1 do table.insert(out, k) end return out end
	if #x > 0 then return x end
	for k in x do table.insert(out, k) end
	return out
end
local function PURPOSE(a)
	local id = GET(DATA.purpose_status, GET(DB.json("skill_purposes").skills, PATH(a), ""), DATA.default_status)
	return B.live("statuses/" .. id)
end
function B.nodes(skill) local t = DATA.trees[PATH(skill)] return t and t.nodes or {} end
function B.has_tree(skill) return DATA.trees[PATH(skill)] ~= nil end
function B.max_level() return DATA.max_level end
function B.path(a) return PATH(a) end
function B.from_fx(skill, fx, picks)
	local copy = B._copy(skill, fx, true)
	copy.baked_from = PATH(skill)
	copy.baked_nodes = picks or {}
	copy.baked_fx = table.clone(fx)
	return copy
end
function B.bake(skill, picks)
	local fx = B.fx_of(skill, picks)
	if next(fx) == nil then return skill end
	return B.from_fx(skill, fx, picks)
end
B.CHAIN_FX = {"damage", "area", "status", "add_status", "heal", "span", "knock", "set_status", "pull", "mark", "hyperarmor"}
B.STATUS_DIR = "res://data/statuses/"
B.MARK_FRAMES = 300
B.MAX_BARS = 3
function B.xp_to_next(level)
	do return INT(GET(DATA, "xp_per_level", 1000)) * math.max(level, 1) end
end
function B.xp_at(level)
	local total = 0
	for l = 1, CLAMP(level, 1, B.max_level()) - 1 do
		total += B.xp_to_next(l)
	end
	do return total end
end
function B.level_of(xp)
	local level = 1
	local left = math.max(xp, 0)
	while (level < B.max_level()) and (left >= B.xp_to_next(level)) do
		left -= B.xp_to_next(level)
		level += 1
	end
	do return level end
end
function B.points_at(level)
	do return CLAMP(level, 1, B.max_level()) - 1 end
end
function B.level_for_character(char_level, max_char_level)
	if max_char_level == nil then max_char_level = 30 end
	do return 1 + DIV((((CLAMP(char_level, 1, max_char_level) - 1)) * ((B.max_level() - 1))), math.max((max_char_level - 1), 1)) end
end
function B.node(skill, id)
	for _, n in EACH(B.nodes(skill)) do
		if n.id == id then
			do return n end
		end
	end
	do return {} end
end
function B.max_rank(skill, id)
	do return INT(GET(B.node(skill, id), "ranks", 0)) end
end
function B.rank_of(picks, id)
	local n = 0
	for _, p in EACH(picks) do
		if STR(p) == id then
			n += 1
		end
	end
	do return n end
end
function B.choices(skill, picks)
	local out = {}
	local capstone_open = (#picks >= B.capstone_points()) and (not B.capstone_taken(skill, picks))
	for _, n in EACH(B.nodes(skill)) do
		if B.is_capstone(n) and (not capstone_open) then
			continue
		end
		local ex = STR(GET(n, "excludes", ""))
		if (ex ~= "") and (B.rank_of(picks, ex) > 0) then
			continue
		end
		if (B.rank_of(picks, n.id) < INT(n.ranks)) and (((n.parent == "") or (B.rank_of(picks, n.parent) > 0))) then
			table.insert(out, n.id)
		end
	end
	do return out end
end
function B.capstone_points()
	do return INT(GET(DATA, "capstone_points", 6)) end
end
function B.is_capstone(n)
	do return BOOL(GET(n, "capstone", false)) end
end
function B.capstone_taken(skill, picks)
	for _, n in EACH(B.nodes(skill)) do
		if B.is_capstone(n) and (B.rank_of(picks, STR(n.id)) > 0) then
			do return true end
		end
	end
	do return false end
end
function B.finished(skill, picks)
	do return next(B.choices(skill, picks)) == nil end
end
function B.valid(skill, picks)
	local so_far = {}
	for _, id in EACH(picks) do
		if not IN(STR(id), B.choices(skill, so_far)) then
			do return false end
		end
		table.insert(so_far, STR(id))
	end
	do return true end
end
function B.default_capstone(skill)
	do return STR(GET(GET(GET(DATA, "trees", {}), PATH(skill), {}), "default_capstone", "")) end
end
function B.default_picks(skill)
	local out = {}
	local cap = B.default_capstone(skill)
	local order = GET(GET(GET(DATA, "trees", {}), PATH(skill), {}), "default", {})
	for _, id in EACH(order) do
		if B.is_capstone(B.node(skill, STR(id))) then
			continue
		end
		for _, r in EACH(B.max_rank(skill, STR(id))) do
			if (cap ~= "") and (#out == B.capstone_points()) then
				table.insert(out, cap)
			end
			table.insert(out, STR(id))
		end
	end
	if ((cap ~= "") and (#out >= B.capstone_points())) and (not IN(cap, out)) then
		table.insert(out, cap)
	end
	do return out end
end
function B.effective(skill, picks, level)
	local points = B.points_at(level)
	local cap = B.default_capstone(skill)
	local out = {}
	for _, id in EACH(picks) do
		if (#out < points) and IN(STR(id), B.choices(skill, out)) then
			table.insert(out, STR(id))
		end
	end
	for _, id in EACH(B.default_picks(skill)) do
		if #out >= points then
			break
		end
		if (cap ~= "") and IN(cap, B.choices(skill, out)) then
			table.insert(out, cap)
			if #out >= points then
				break
			end
		end
		if IN(STR(id), B.choices(skill, out)) then
			table.insert(out, STR(id))
		end
	end
	if ((cap ~= "") and (#out < points)) and IN(cap, B.choices(skill, out)) then
		table.insert(out, cap)
	end
	do return out end
end
function B.fx_of(skill, picks)
	local out = {}
	for _, id in EACH(picks) do
		B.add_fx(out, GET(B.node(skill, STR(id)), "fx", {}))
	end
	do return out end
end
function B.add_fx(into, fx)
	for _, key in EACH(fx) do
		if type(AT(fx, key)) == "boolean" then
			into[key] = GET(into, key, false) or AT(fx, key)
		elseif (type(AT(fx, key)) == "string") or (type(AT(fx, key)) == "string") then
			into[key] = STR(AT(fx, key))
		else
			into[key] = INT(GET(into, key, 0)) + INT(AT(fx, key))
		end
	end
end
function B.node_cost()
	do return INT(GET(DATA, "node_cost", 8)) end
end
function B.nodes_paid(budget)
	do return DIV(math.max(budget, 0), math.max(B.node_cost(), 1)) end
end
function B._copy(skill, fx, head, depth)
	if depth == nil then depth = 0 end
	local a = DUP(skill)
	B.apply_fx(a, fx, head, skill)
	if (skill.next_action ~= nil) and (depth < 4) then
		local chain = {}
		for _, key in EACH(B.CHAIN_FX) do
			if IN(key, fx) then
				chain[key] = AT(fx, key)
			end
		end
		a.next_action = B._copy(skill.next_action, chain, false, (depth + 1))
	end
	if depth == 0 then
		B._druid_chain(a, fx)
		B._clr_chain(a, fx)
	end
	if depth == 0 then
		B._crusader_chain(a, fx)
		B._glad_chain(a, fx)
	end
	if depth == 0 then
		B._monk_chain(a, fx)
	end
	if (depth == 0) and (INT(GET(fx, "aftershock", 0)) > 0) then
		B._append_aftershock(a, INT(fx.aftershock))
	end
	if (depth == 0) and (INT(GET(fx, "again", 0)) > 0) then
		a.next_action = B._again(a, fx)
	end
	if (((depth == 0) and (INT(GET(fx, "waves", 0)) > 0)) and (a.projectile ~= nil)) and (a.projectile.speed > 0) then
		local tail = a
		for _, _k in EACH(INT(fx.waves)) do
			local nx = B._extra_wave(tail)
			tail.next_action = nx
			tail = nx
		end
	end
	if (((depth == 0) and GET(fx, "wave", false)) and (a.projectile ~= nil)) and (a.projectile.speed > 0) then
		a.next_action = B._extra_wave(a)
	end
	if depth == 0 then
		B._apply_ranger_chain_fx(a, fx)
		B._apply_assassin_chain_fx(a, fx, skill)
	end
	do return a end
end
function B._extra_wave(a)
	local w = DUP(a)
	w.startup = math.max(2, DIV(a.startup, 3))
	w.super_cost = 0
	w.next_action = a.next_action
	w.damage = B._pct(w.damage, (B.WAVE_DAMAGE_PERCENT - 100))
	w.damage_percent = B._pct(w.damage_percent, (B.WAVE_DAMAGE_PERCENT - 100))
	do return w end
end
function B._append_aftershock(head, percent)
	local tail = head
	local depth = 0
	local strongest_percent = if head.no_hitbox then 0 else head.damage_percent
	local strongest = head.damage
	while (tail.next_action ~= nil) and (depth < 6) do
		tail = tail.next_action
		depth += 1
		strongest = math.max(strongest, tail.damage)
		if not tail.no_hitbox then
			strongest_percent = math.max(strongest_percent, tail.damage_percent)
		end
	end
	local s = DUP(tail)
	s.id = STR((STR(head.id) .. "_aftershock"))
	s.display_name = head.display_name .. " Aftershock"
	s.startup = B.AFTERSHOCK_STARTUP
	s.active = B.AFTERSHOCK_ACTIVE
	s.recovery = B.AFTERSHOCK_RECOVERY
	s.super_cost = 0
	s.projectile = nil
	s.trail_action = nil
	s.self_buff = nil
	s.contact_buff = nil
	s.move_distance = 0
	s.heal = 0
	s.heal_radius = 0
	s.hyperarmor_percent = 0
	s.mark_percent = 0
	s.mark_frames = 0
	s.no_hitbox = false
	s.next_action = nil
	s.area_radius = math.max(B.AFTERSHOCK_RADIUS, tail.area_radius)
	s.reach = 0
	s.half_width = 0
	s.rehit_interval = 0
	s.push_distance = B.AFTERSHOCK_PUSH
	s.push_frames = B.AFTERSHOCK_PUSH_FRAMES
	if s.hit_status == nil then
		s.hit_status = LOAD((B.STATUS_DIR .. "staggered.tres"))
	end
	if (head.required_class == 1) or (head.required_class == 4) then
		s.damage_percent = if (strongest_percent > 0) then math.max(1, DIV((strongest_percent * percent), 100)) else DIV((B.AFTERSHOCK_BASE_DAMAGE * percent), 100)
	else
		s.damage = if (strongest > 0) then math.max(1, DIV((strongest * percent), 100)) else DIV((B.AFTERSHOCK_BASE_DAMAGE * percent), 100)
	end
	tail.next_action = s
end
B.AFTERSHOCK_STARTUP = 4
B.AFTERSHOCK_ACTIVE = 6
B.AFTERSHOCK_RECOVERY = 10
B.AFTERSHOCK_RADIUS = 120
B.AFTERSHOCK_PUSH = 90
B.AFTERSHOCK_PUSH_FRAMES = 10
B.AFTERSHOCK_BASE_DAMAGE = 150
function B.apply_fx(a, fx, head, source)
	local damage = INT(GET(fx, "damage", 0))
	if damage ~= 0 then
		if (a.required_class == 1) or (a.required_class == 4) then
			a.damage_percent = B._pct(a.damage_percent, damage)
		else
			a.damage = B._pct_more(a.damage, damage)
		end
		B._damage_other_parts(a, damage, fx, source)
	end
	if head then
		a.startup = math.max(1, (a.startup + INT(GET(fx, "startup", 0))))
		if a.cast_shape == 1 then
			if GET(fx, "instant", false) then
				a.cast_shape = 0
				a.startup = math.min(a.startup, INT(GET(DATA, "cast_snap_startup", 10)))
			else
				a.startup = math.max(1, B._pct(a.startup, INT(GET(fx, "cast_time", 0))))
			end
		end
		a.recovery = math.max(0, (a.recovery + INT(GET(fx, "recovery", 0))))
		local cost = INT(GET(fx, "cost", 0))
		if cost ~= 0 then
			if a.is_gauge_move then
				a.super_cost_percent = math.max(25, B._pct(a.super_cost_percent, cost))
			else
				a.mana_cost = B._pct(a.mana_cost, cost)
			end
		end
		local invuln = INT(GET(fx, "invuln", 0))
		if invuln > 0 then
			if a.invulnerable_frames <= 0 then
				a.invulnerable_from = 0
				a.invulnerable_frames = invuln
			else
				a.invulnerable_frames += invuln
			end
		end
		local poise = INT(GET(fx, "poise", 0))
		if poise > 0 then
			a.poise = math.min((INT(a.poise) + poise), INT(3))
		end
		a.move_distance = B._pct(a.move_distance, INT(GET(fx, "move", 0)))
		a.self_buff = B._buff_longer(a.self_buff, INT(GET(fx, "buff", 0)))
		a.contact_buff = B._buff_longer(a.contact_buff, INT(GET(fx, "buff", 0)))
		local power = INT(GET(fx, "buff_power", 0))
		local refill = INT(GET(fx, "refill", 0))
		local poise_up = INT(GET(fx, "buff_poise", 0))
		if ((power ~= 0) or (refill ~= 0)) or (poise_up ~= 0) then
			a.self_buff = B._buff_stronger(a.self_buff, power, refill, poise_up)
			a.contact_buff = B._buff_stronger(a.contact_buff, power, refill, poise_up)
		end
	end
	a.heal = B._pct(a.heal, INT(GET(fx, "heal", 0)))
	local heal_up = INT(GET(fx, "heal", 0))
	if ((((heal_up ~= 0) and (a.heal <= 0)) and (a.after_zone ~= nil)) and (a.after_zone.projectile ~= nil)) and (a.after_zone.projectile.heal_pulse > 0) then
		local bell = DUP(a.after_zone)
		local bell_shot = DUP(bell.projectile)
		bell_shot.heal_pulse = B._pct_more(bell_shot.heal_pulse, heal_up)
		bell.projectile = bell_shot
		a.after_zone = bell
	end
	local area = INT(GET(fx, "area", 0))
	if area ~= 0 then
		a.area_radius = B._pct(a.area_radius, area)
		a.reach = B._pct(a.reach, area)
		if a.projectile ~= nil then
			local p = DUP(a.projectile)
			p.speed = B._pct(p.speed, area)
			p.lifetime = B._pct(p.lifetime, area)
			p.radius = B._pct(p.radius, area)
			a.projectile = p
		end
	end
	local span = INT(GET(fx, "span", 0))
	if span ~= 0 then
		a.area_radius = B._pct(a.area_radius, span)
		a.half_width = B._pct(a.half_width, span)
		if a.projectile ~= nil then
			local p = DUP(a.projectile)
			p.radius = B._pct(p.radius, span)
			p.burst_radius = B._pct(p.burst_radius, span)
			a.projectile = p
		end
	end
	local knock = INT(GET(fx, "knock", 0))
	if knock ~= 0 then
		a.push_distance = B._pct(a.push_distance, knock)
	end
	if head then
		local rng = INT(GET(fx, "range", 0))
		a.reach = B._pct(a.reach, rng)
		a.move_distance = B._pct(a.move_distance, rng)
		local dur = INT(GET(fx, "duration", 0))
		if (((rng ~= 0) or (dur ~= 0))) and (a.projectile ~= nil) then
			local p2 = DUP(a.projectile)
			p2.speed = B._pct(p2.speed, rng)
			p2.seek_range = B._pct(p2.seek_range, rng)
			p2.lifetime = B._pct(p2.lifetime, dur)
			a.projectile = p2
		end
		a.hit_status = B._buff_longer(a.hit_status, dur)
	end
	B._apply_super_fx(a, fx, head)
	if head then
		B._apply_heal_fx(a, fx)
		B._apply_zone_fx(a, fx, source)
		B._apply_wizard_fx(a, fx, source)
		B._apply_druid_fx(a, fx, source)
		B._apply_barbarian_fx(a, fx, source)
		B._apply_crusader_fx(a, fx, source)
		B._apply_gladiator_fx(a, fx, source)
		B._apply_scholar_fx(a, fx, source)
		B._apply_cleric_fx(a, fx, source)
		B._apply_assassin_fx(a, fx, source)
		B._apply_monk_fx(a, fx, source)
		B._apply_monk_super_fx(a, fx, source)
	end
	if a.hit_status ~= nil then
		a.hit_status = B._buff_longer(a.hit_status, INT(GET(fx, "status", 0)))
	elseif GET(fx, "add_status", false) and ((((a.damage > 0) or (a.damage_percent > 0)) or (a.projectile ~= nil))) then
		local status = PURPOSE(source)
		if status ~= nil then
			a.hit_status = status
		end
	end
	if head then
		B._apply_ranger_fx(a, fx, source)
	end
end
function B._damage_other_parts(a, percent, fx, source)
	if a.part2 ~= nil then
		local part = DUP(a.part2)
		B._grow_damage(part, percent)
		a.part2 = part
	end
	if (a.trail_action ~= nil) and (((a.trail_action.damage > 0) or (a.trail_action.damage_percent > 0))) then
		local tile = DUP(a.trail_action)
		B._grow_damage(tile, percent)
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
end
function B._grow_damage(a, percent)
	if (a.required_class == 1) or (a.required_class == 4) then
		a.damage_percent = B._pct(a.damage_percent, percent)
	else
		a.damage = B._pct_more(a.damage, percent)
	end
end
function B._apply_super_fx(a, fx, head)
	local bars = INT(GET(fx, "bars", 0))
	if (head and (bars > 0)) and (a.super_cost > 0) then
		a.super_cost = math.min(B.MAX_BARS, (a.super_cost + bars))
	end
	if (GET(fx, "seek", false) and (a.projectile ~= nil)) and (a.projectile.motion == 0) then
		local p = DUP(a.projectile)
		p.motion = 2
		a.projectile = p
	end
	local hits = (not a.no_hitbox) and ((((a.damage > 0) or (a.damage_percent > 0)) or (a.projectile ~= nil)))
	local status = STR(GET(fx, "set_status", ""))
	if ((status ~= "") and (a.hit_status == nil)) and hits then
		local path = (B.STATUS_DIR .. status) .. ".tres"
		if LOAD(path) ~= nil then
			a.hit_status = LOAD(path)
		end
	end
	if GET(fx, "pull", false) and (a.push_distance > 4) then
		a.push_distance = -math.max(15, DIV(a.push_distance, 2))
	end
	if (((((GET(fx, "follow", false) and (a.projectile ~= nil)) and (a.projectile.speed == 0)) and (a.projectile.max_hits > 1)) and (a.projectile.burst_radius == 0)) and (a.projectile.motion == 0)) and (not a.projectile.familiar) then
		local z = DUP(a.projectile)
		z.motion = 1
		z.orbit_radius = 0
		z.orbit_turn = 0
		z.orbit_count = 1
		z.pierce = true
		a.projectile = z
	end
	if (((GET(fx, "familiar", false) and (a.projectile ~= nil)) and (not a.projectile.familiar)) and (a.projectile.motion == 0)) and (a.projectile.speed > 0) then
		local fam = DUP(a.projectile)
		fam.motion = 2
		fam.familiar = true
		fam.orbit_radius = 70
		fam.orbit_turn = 3
		fam.lifetime = math.max(fam.lifetime, 300)
		fam.pierce = false
		fam.max_hits = math.max(fam.max_hits, 6)
		fam.familiar_look = "wisp"
		fam.hit_interval = math.max(fam.hit_interval, 30)
		a.projectile = fam
	end
	local lasting = INT(GET(fx, "lasting", 0))
	if (head and (lasting ~= 0)) and (a.active > 1) then
		a.active = B._pct(a.active, lasting)
	end
	local armor = INT(GET(fx, "hyperarmor", 0))
	if armor > a.hyperarmor_percent then
		a.hyperarmor_percent = armor
	end
	local mark = INT(GET(fx, "mark", 0))
	if (mark > 0) and hits then
		a.mark_percent = math.max(a.mark_percent, mark)
		a.mark_frames = math.max(a.mark_frames, B.MARK_FRAMES)
	end
	local mend = INT(GET(fx, "mend", 0))
	if head and (mend > 0) then
		a.heal = if (a.heal <= 0) then (a.heal + mend) else B._pct(a.heal, 40)
	end
end
function B._apply_heal_fx(a, fx)
	if IN("cooldown", fx) then
		a.cooldown_ticks = math.max(a.cooldown_ticks, INT(fx.cooldown))
	end
	if IN("cooldown_cut", fx) then
		a.cooldown_ticks = B._pct(a.cooldown_ticks, -INT(fx.cooldown_cut))
	end
	a.mana_cost = math.max(0, (a.mana_cost + INT(GET(fx, "mana_add", 0))))
	a.heal_range_percent += INT(GET(fx, "heal_range", 0))
	if a.heal_radius > 0 then
		a.heal_radius = B._pct(a.heal_radius, INT(GET(fx, "heal_radius", 0)))
	elseif INT(GET(fx, "heal_radius_set", 0)) > 0 then
		a.heal_radius = INT(fx.heal_radius_set)
	end
	if GET(fx, "heal_radius_from_area", false) then
		a.heal_radius = math.max(a.heal_radius, a.area_radius)
	end
	if INT(GET(fx, "heal_chain", 0)) > 0 then
		a.heal_chain = INT(fx.heal_chain)
		a.heal_chain_falloff = CLAMP(INT(GET(fx, "heal_chain_falloff", 0)), 0, 100)
	end
	if INT(GET(fx, "heal_burn", 0)) > 0 then
		a.heal_burn_percent = INT(fx.heal_burn)
		a.heal_burn_status = LOAD((B.STATUS_DIR .. "burning.tres"))
	end
	if GET(fx, "heal_lowest", false) then
		a.heal_lowest = true
	end
	a.low_heal_bonus_percent += INT(GET(fx, "low_heal_bonus", 0))
	if INT(GET(fx, "health_cost", 0)) > 0 then
		a.health_cost_percent = INT(fx.health_cost)
		a.mana_cost = 0
	end
	if GET(fx, "heal_others_only", false) then
		a.heal_others_only = true
	end
	if (INT(GET(fx, "buff_radius", 0)) > 0) and (a.self_buff ~= nil) then
		a.buff_radius = INT(fx.buff_radius)
	end
	local thorns = STR(GET(fx, "buff_thorns", ""))
	if ((thorns ~= "") and (a.self_buff ~= nil)) and (LOAD(((B.STATUS_DIR .. thorns) .. ".tres")) ~= nil) then
		local b = DUP(a.self_buff)
		b.thorns_status = LOAD(((B.STATUS_DIR .. thorns) .. ".tres"))
		a.self_buff = b
	end
	local ally_buff = STR(GET(fx, "area_ally_buff", ""))
	if (ally_buff ~= "") and (LOAD(((B.STATUS_DIR .. ally_buff) .. ".tres")) ~= nil) then
		a.area_ally_buff = LOAD(((B.STATUS_DIR .. ally_buff) .. ".tres"))
	end
	if GET(fx, "at_ally", false) then
		a.at_ally = true
	end
	if (INT(GET(fx, "channel_heal", 0)) > 0) and (a.heal > 0) then
		a.channel_heal_percent = INT(fx.channel_heal)
		a.channel_mana = INT(GET(fx, "channel_mana", 0))
		a.cast_shape = 2
		a.active = math.max(a.active, 2)
	end
end
function B._apply_zone_fx(a, fx, source)
	local planted = (a.projectile ~= nil) and (a.projectile.speed == 0)
	if (INT(GET(fx, "shots", 0)) > 1) and (a.projectile ~= nil) then
		a.shots = INT(fx.shots)
		a.shot_percent = INT(GET(fx, "shot_percent", 100))
		a.shot_fan = BOOL(GET(fx, "shot_fan", false))
		if a.projectile.familiar and (a.projectile.motion ~= 0) then
			local more = DUP(a.projectile)
			more.orbit_count = math.max(more.orbit_count, a.shots)
			a.projectile = more
		end
	end
	if INT(GET(fx, "status_burst", 0)) > 0 then
		a.status_burst_percent = INT(fx.status_burst)
	end
	if (INT(GET(fx, "ally_heal_percent", 0)) > 0) and (a.projectile ~= nil) then
		a.ally_heal_percent = INT(fx.ally_heal_percent)
	end
	if (INT(GET(fx, "zone_heal", 0)) > 0) and planted then
		local z = DUP(a.projectile)
		z.heal_pulse = math.max(z.heal_pulse, INT(fx.zone_heal))
		a.projectile = z
	end
	if (INT(GET(fx, "expire_burst", 0)) > 0) and planted then
		a.expire_burst_percent = INT(fx.expire_burst)
		local status = STR(GET(fx, "expire_status", ""))
		if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
			a.expire_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
		end
	end
	if (INT(GET(fx, "zone_seconds", 0)) > 0) and planted then
		local cfg = CFG
		local seconds = INT(fx.zone_seconds)
		local s = DUP(a.projectile)
		s.lifetime = math.max(s.lifetime, (seconds * 60))
		s.max_hits = seconds + 1
		s.hit_interval = cfg.zone_tick_ticks
		s.pierce = false
		a.projectile = s
		a.zone_seconds = seconds
	end
	if ((INT(GET(fx, "trail_heal", 0)) > 0) and (a.trail_action ~= nil)) and (a.trail_action.projectile ~= nil) then
		local tile = DUP(a.trail_action)
		tile.damage = 0
		tile.damage_percent = 0
		tile.hit_status = nil
		local tp = DUP(tile.projectile)
		tp.heal_pulse = INT(fx.trail_heal)
		tile.projectile = tp
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if INT(GET(fx, "charges", 0)) > 1 then
		a.charges = INT(fx.charges)
	end
	if (INT(GET(fx, "land_burst", 0)) > 0) and (a.move_distance > 0) then
		a.land_burst_percent = INT(fx.land_burst)
	end
	if INT(GET(fx, "pulses", 0)) > 0 then
		a.pulses = INT(fx.pulses)
		a.pulse_percent = INT(GET(fx, "pulse_percent", 100))
		a.pulse_interval = INT(GET(fx, "pulse_interval", 60))
	end
	if INT(GET(fx, "after_zone_heal", 0)) > 0 then
		local tile = NEW("ActionData")
		tile.id = STR((STR(a.id) .. "_zone"))
		tile.display_name = a.display_name
		tile.required_class = a.required_class
		tile.requires_strength = a.requires_strength
		tile.requires_intelligence = a.requires_intelligence
		tile.requires_dexterity = a.requires_dexterity
		tile.requires_spirit = a.requires_spirit
		tile.no_hitbox = true
		local zp = NEW("ProjectileData")
		zp.speed = 0
		zp.spawn_distance = 0
		zp.max_hits = 1
		zp.lifetime = math.max(1, INT(GET(fx, "after_zone_seconds", 1))) * 60
		zp.radius = if (a.heal_radius > 0) then a.heal_radius else ((if (a.area_radius > 0) then a.area_radius else CFG.after_zone_radius_px))
		zp.heal_pulse = INT(fx.after_zone_heal)
		tile.projectile = zp
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
	end
end
function B._apply_wizard_fx(a, fx, source)
	local p = a.projectile
	local planted = (p ~= nil) and (p.speed == 0)
	if GET(fx, "pierce", false) and (p ~= nil) then
		local z = DUP(p)
		z.pierce = true
		z.once_each = true
		z.max_hits = math.max(z.max_hits, 12)
		z.hit_interval = 0
		a.projectile = z
	end
	if GET(fx, "single", false) and (p ~= nil) then
		local z = DUP(p)
		z.pierce = false
		z.once_each = false
		z.max_hits = 1
		a.projectile = z
	end
	if ((INT(GET(fx, "end_burst", 0)) > 0) and (p ~= nil)) and (not planted) then
		a.expire_burst_percent = INT(fx.end_burst)
		a.end_burst_radius = INT(GET(fx, "end_radius", 80))
	end
	if (GET(fx, "launch", false) and (p ~= nil)) and (p.motion == 1) then
		local z = DUP(p)
		z.motion = 2
		z.familiar = false
		z.speed = 420
		z.lifetime = 120
		z.max_hits = 1
		z.hit_interval = 0
		z.seek_range = 420
		a.projectile = z
	end
	if (GET(fx, "hunt", false) and (p ~= nil)) and (p.motion == 1) then
		local z = DUP(p)
		z.motion = 2
		z.familiar = true
		z.familiar_look = "wisp"
		z.speed = 260
		z.seek_range = 360
		z.max_hits = INT(GET(fx, "hunt_hits", 10))
		z.hit_interval = 30
		a.projectile = z
	end
	if GET(fx, "shield_burn", false) then
		local b = DUP(LOAD((B.STATUS_DIR .. "fire_shield.tres")))
		b.thorns_status = LOAD((B.STATUS_DIR .. "burning.tres"))
		a.self_buff = b
	end
	if ((INT(GET(fx, "owl_guard", 0)) > 0) and (p ~= nil)) and (p.motion == 2) then
		local z = DUP(p)
		z.seek_range = INT(fx.owl_guard)
		z.hit_interval = math.max(1, (z.hit_interval - 10))
		a.projectile = z
	end
	if ((INT(GET(fx, "count", 0)) > 0) and (p ~= nil)) and (p.motion ~= 0) then
		local z = DUP(p)
		z.orbit_count = INT(fx.count)
		a.projectile = z
		a.damage = B._pct(a.damage, (INT(GET(fx, "count_percent", 100)) - 100))
	end
	local swap = STR(GET(fx, "swap_status", ""))
	if (swap ~= "") and (LOAD(((B.STATUS_DIR .. swap) .. ".tres")) ~= nil) then
		a.hit_status = LOAD(((B.STATUS_DIR .. swap) .. ".tres"))
	end
	if (INT(GET(fx, "zone_long", 0)) > 0) and planted then
		local z = DUP(p)
		z.lifetime = B._pct(z.lifetime, INT(fx.zone_long))
		z.max_hits = B._pct(z.max_hits, INT(fx.zone_long))
		a.projectile = z
	end
	if GET(fx, "no_trail", false) then
		a.trail_action = nil
		a.trail_interval = 0
	end
	if ((a.trail_action ~= nil) and (a.trail_action.projectile ~= nil)) and ((((IN("trail_damage", fx) or IN("trail_span", fx)) or IN("trail_seconds", fx)) or IN("trail_grow_px", fx))) then
		local tile = DUP(a.trail_action)
		tile.damage = B._pct(tile.damage, INT(GET(fx, "trail_damage", 0)))
		local tp = DUP(tile.projectile)
		tp.radius = B._pct(tp.radius, INT(GET(fx, "trail_span", 0)))
		tp.lifetime = B._pct(tp.lifetime, INT(GET(fx, "trail_seconds", 0)))
		tp.max_hits = B._pct(tp.max_hits, INT(GET(fx, "trail_seconds", 0)))
		tp.grow_px_per_second += INT(GET(fx, "trail_grow_px", 0))
		tile.projectile = tp
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if GET(fx, "companion", false) then
		a.companion = B._companion_tile(a, fx, source)
		a.companion_at_end = BOOL(GET(fx, "companion_at_end", false))
		B._name_tile(a.companion, "companion", fx, source)
	end
	if INT(GET(fx, "chain_jump", 0)) > 0 then
		a.chain_jump = INT(fx.chain_jump)
		a.chain_falloff = CLAMP(INT(GET(fx, "chain_falloff", 0)), 0, 100)
		if p ~= nil then
			local z = DUP(a.projectile)
			z.pierce = false
			z.once_each = false
			z.max_hits = 1
			a.projectile = z
		end
	end
	if INT(GET(fx, "line_zone", 0)) > 0 then
		local tile = B._zone_tile(a, "_line", INT(GET(fx, "line_damage", 0)), INT(GET(fx, "line_radius", 50)), INT(GET(fx, "line_seconds", 3)), STR(GET(fx, "line_status", "slowed")))
		a.line_zone = tile
		a.line_zone_count = INT(fx.line_zone)
		a.line_zone_spacing = INT(GET(fx, "line_spacing", 100))
		B._name_tile(tile, "line", fx, source)
	end
	if INT(GET(fx, "around", 0)) > 0 then
		a.projectile = nil
		a.area_radius = INT(fx.around)
		a.reach = 0
		a.half_width = 0
		a.no_hitbox = false
	end
	if (INT(GET(fx, "wall", 0)) > 0) and (p ~= nil) then
		local z = DUP(a.projectile)
		z.rolls = true
		z.rubble_px = INT(fx.wall)
		z.rubble_seconds = INT(GET(fx, "wall_seconds", 4))
		z.rubble_max = 4
		a.projectile = z
	end
	if INT(GET(fx, "start_burst", 0)) > 0 then
		a.start_burst_percent = INT(fx.start_burst)
	end
	if INT(GET(fx, "mirror", 0)) > 0 then
		a.mirror_ticks = INT(fx.mirror) * 60
	end
	if (INT(GET(fx, "core_radius", 0)) > 0) and planted then
		local z = DUP(a.projectile)
		z.core_radius = INT(fx.core_radius)
		z.core_status = LOAD(((B.STATUS_DIR .. STR(GET(fx, "core_status", "rooted"))) .. ".tres"))
		a.projectile = z
	end
	if (INT(GET(fx, "drift", 0)) > 0) and planted then
		local z = DUP(a.projectile)
		z.drift = INT(fx.drift)
		z.seek_range = INT(GET(fx, "drift_range", 400))
		a.projectile = z
	end
	local self_status = STR(GET(fx, "self_status", ""))
	if (self_status ~= "") and (LOAD(((B.STATUS_DIR .. self_status) .. ".tres")) ~= nil) then
		a.self_buff = LOAD(((B.STATUS_DIR .. self_status) .. ".tres"))
	end
	if INT(GET(fx, "ring", 0)) > 0 then
		a.ring_px = INT(fx.ring)
		a.ring_seconds = INT(GET(fx, "ring_seconds", 4))
	end
	if (INT(GET(fx, "hail", 0)) > 0) and planted then
		a.hail_percent = INT(fx.hail)
		a.hail_interval = INT(GET(fx, "hail_interval", 30))
		a.hail_radius = INT(GET(fx, "hail_radius", 60))
	end
	if INT(GET(fx, "split", 0)) > 0 then
		a.split_percent = INT(fx.split)
	end
	if INT(GET(fx, "twin", 0)) > 0 then
		a.twin_px = INT(fx.twin)
		a.twin_percent = INT(GET(fx, "twin_percent", 100))
	end
	if GET(fx, "dive", false) and (p ~= nil) then
		local z = DUP(p)
		z.motion = 0
		z.familiar = false
		z.speed = 0
		z.lifetime = 45
		z.max_hits = 1
		z.hit_interval = 0
		z.radius = 24
		z.burst_radius = INT(GET(fx, "dive_radius", 90))
		z.rain_count = INT(GET(fx, "dive_count", 7))
		z.rain_radius = INT(GET(fx, "dive_spread", 420))
		a.projectile = z
	end
end
function B._companion_tile(a, fx, source)
	local t = B._plain_tile(a, "_companion")
	t.damage = INT(GET(fx, "companion_damage", 10))
	t.hitstop = 8
	local zp = NEW("ProjectileData")
	zp.motion = 2
	zp.familiar = true
	zp.familiar_look = STR(STR(GET(fx, "companion_look", "wisp")))
	zp.speed = INT(GET(fx, "companion_speed", 240))
	zp.lifetime = INT(GET(fx, "companion_seconds", 6)) * 60
	zp.radius = INT(GET(fx, "companion_radius", 16))
	zp.max_hits = INT(GET(fx, "companion_hits", 8))
	zp.hit_interval = 36
	zp.seek_range = 420
	zp.orbit_radius = 50
	zp.orbit_turn = 1
	zp.orbit_count = INT(GET(fx, "companion_count", 1))
	zp.spawn_distance = 0
	t.projectile = zp
	local status = STR(GET(fx, "companion_status", ""))
	if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
		t.hit_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
	end
	do return t end
end
function B._zone_tile(a, tag, percent, radius, seconds, status)
	local t = B._plain_tile(a, tag)
	t.damage = B._pct(a.damage, (percent - 100))
	local zp = NEW("ProjectileData")
	zp.speed = 0
	zp.spawn_distance = 0
	zp.radius = radius
	zp.lifetime = seconds * 60
	zp.max_hits = seconds * 2
	zp.hit_interval = 30
	t.projectile = zp
	if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
		t.hit_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
	end
	do return t end
end
function B._plain_tile(a, tag)
	local t = NEW("ActionData")
	t.id = STR((STR(a.id) .. tag))
	t.display_name = a.display_name
	t.required_class = a.required_class
	t.requires_strength = a.requires_strength
	t.requires_intelligence = a.requires_intelligence
	t.requires_dexterity = a.requires_dexterity
	t.requires_spirit = a.requires_spirit
	t.startup = 0
	t.active = 1
	t.recovery = 0
	do return t end
end
function B._apply_barbarian_fx(a, fx, source)
	local tps = 60
	if INT(GET(fx, "taunt", 0)) > 0 then
		a.taunt_ticks = math.max(a.taunt_ticks, (INT(fx.taunt) * tps))
	end
	local swap = STR(GET(fx, "swap_status", ""))
	if (swap ~= "") and (LOAD(((B.STATUS_DIR .. swap) .. ".tres")) ~= nil) then
		a.hit_status = LOAD(((B.STATUS_DIR .. swap) .. ".tres"))
	end
	local less = INT(GET(fx, "take_less", 0))
	if less > 0 then
		local b = if (a.self_buff ~= nil) then DUP(a.self_buff) else NEW("BuffData")
		if a.self_buff == nil then
			b.id = STR((STR(a.id) .. "_guard"))
			b.display_name = a.display_name
			b.duration = INT(GET(fx, "take_less_seconds", 4)) * tps
		end
		b.damage_taken_percent = math.max(10, DIV((b.damage_taken_percent * ((100 - less))), 100))
		a.self_buff = b
	end
	if (INT(GET(fx, "take_more", 0)) > 0) and (a.self_buff ~= nil) then
		local m = DUP(a.self_buff)
		m.damage_taken_percent = DIV((m.damage_taken_percent * ((100 + INT(fx.take_more)))), 100)
		a.self_buff = m
	end
	if ((((INT(GET(fx, "buff_health", 0)) > 0) or (INT(GET(fx, "absorb", 0)) > 0)) or (INT(GET(fx, "buff_burst", 0)) > 0))) and (a.self_buff ~= nil) then
		local g = DUP(a.self_buff)
		g.max_health_percent += INT(GET(fx, "buff_health", 0))
		g.absorb_percent += INT(GET(fx, "absorb", 0))
		g.burst_percent += INT(GET(fx, "buff_burst", 0))
		a.self_buff = g
	end
	if GET(fx, "no_bonus", false) and (a.self_buff ~= nil) then
		local n = DUP(a.self_buff)
		n.hit_bonus_damage = 0
		n.damage_dealt_percent = 100
		a.self_buff = n
	end
	if (INT(GET(fx, "ally_radius", 0)) > 0) and (a.self_buff ~= nil) then
		a.buff_radius = INT(fx.ally_radius)
		local share = INT(GET(fx, "ally_share", 100))
		if share < 100 then
			local w = DUP(a.self_buff)
			w.damage_taken_percent = 100 - DIV((((100 - w.damage_taken_percent)) * share), 100)
			w.hit_bonus_damage = DIV((w.hit_bonus_damage * share), 100)
			w.damage_dealt_percent = 100 + DIV((((w.damage_dealt_percent - 100)) * share), 100)
			w.absorb_percent = DIV((w.absorb_percent * share), 100)
			a.ally_buff = w
		end
	end
	if INT(GET(fx, "splash", 0)) > 0 then
		a.splash_count = INT(fx.splash)
		a.splash_percent = INT(GET(fx, "splash_percent", 100))
	end
	if (INT(GET(fx, "carry", 0)) > 0) and (a.move_distance > 0) then
		a.carry_count = math.max(a.carry_count, INT(fx.carry))
	end
	if (a.carry_count > 0) and (INT(GET(fx, "carry_throw", 0)) > 0) then
		a.carry_throw_px = INT(fx.carry_throw)
		local cs = STR(GET(fx, "carry_status", ""))
		if (cs ~= "") and (LOAD(((B.STATUS_DIR .. cs) .. ".tres")) ~= nil) then
			a.carry_status = LOAD(((B.STATUS_DIR .. cs) .. ".tres"))
		end
	end
	if GET(fx, "pass_through", false) and (a.move_distance > 0) then
		a.pass_through = true
	end
	if GET(fx, "shove", false) then
		a.shoves = true
	end
	if INT(GET(fx, "cast", 0)) > 0 then
		a.cast_shape = 1
		a.startup = INT(fx.cast)
	end
	if INT(GET(fx, "area_set", 0)) > 0 then
		a.area_radius = INT(fx.area_set)
		a.reach = 0
		a.half_width = 0
	end
	if INT(GET(fx, "line_count", 0)) > 0 then
		a.line_offset_px = INT(GET(fx, "line_offset", 0))
		a.line_count = INT(fx.line_count)
		a.line_spacing = INT(GET(fx, "line_spacing", 60))
		a.line_dirs = INT(GET(fx, "line_dirs", 1))
		a.line_tile = B._barb_zone_tile(a, "line", fx, source, "line_")
	end
	if ((a.trail_action ~= nil) and (a.trail_action.projectile ~= nil)) and ((((STR(GET(fx, "trail_status", "")) ~= "") or (INT(GET(fx, "trail_taunt", 0)) > 0)) or (INT(GET(fx, "trail_burst", 0)) > 0))) then
		local tile = DUP(a.trail_action)
		local ts = STR(GET(fx, "trail_status", ""))
		if (ts ~= "") and (LOAD(((B.STATUS_DIR .. ts) .. ".tres")) ~= nil) then
			tile.hit_status = LOAD(((B.STATUS_DIR .. ts) .. ".tres"))
		end
		tile.taunt_ticks = math.max(tile.taunt_ticks, (INT(GET(fx, "trail_taunt", 0)) * tps))
		if INT(GET(fx, "trail_burst", 0)) > 0 then
			tile.expire_burst_percent = INT(fx.trail_burst)
		end
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if INT(GET(fx, "taunt_all", 0)) > 0 then
		a.taunt_all_ticks = INT(fx.taunt_all) * tps
	end
	if INT(GET(fx, "flank", 0)) > 0 then
		a.flank_px = INT(fx.flank)
		a.flank_percent = INT(GET(fx, "flank_percent", 100))
		if a.flank_projectile ~= nil then
			a.projectile = a.flank_projectile
		end
	end
	if INT(GET(fx, "kill_heal", 0)) > 0 then
		a.kill_heal_percent += INT(fx.kill_heal)
	end
	if (INT(GET(fx, "rift_time", 0)) ~= 0) and (a.rift_px > 0) then
		a.rift_ticks = B._pct(a.rift_ticks, INT(fx.rift_time))
	end
	if GET(fx, "rift_ring", false) and (a.rift_px > 0) then
		a.rift_ring = true
		a.rift_px = INT(GET(fx, "rift_ring_px", 110))
	end
	if INT(GET(fx, "bleed_mana", 0)) > 0 then
		a.bleed_mana = INT(fx.bleed_mana)
	end
	if INT(GET(fx, "walk", 0)) > 0 then
		a.walk_percent = INT(fx.walk)
	end
	if (INT(GET(fx, "leap_ally", 0)) > 0) and (a.move_distance > 0) then
		a.leap_ally_px = INT(fx.leap_ally)
	end
	if INT(GET(fx, "stagger_bonus", 0)) > 0 then
		a.stagger_bonus_percent += INT(fx.stagger_bonus)
	end
end
function B._barb_zone_tile(a, part, fx, source, prefix)
	local tile = NEW("ActionData")
	tile.id = STR(((STR(a.id) .. "_") .. part))
	tile.display_name = a.display_name
	tile.required_class = a.required_class
	tile.requires_strength = a.requires_strength
	tile.requires_intelligence = a.requires_intelligence
	tile.requires_dexterity = a.requires_dexterity
	tile.requires_spirit = a.requires_spirit
	tile.own_scaling = a.own_scaling
	tile.kind = 0
	tile.startup = 0
	tile.active = 1
	tile.recovery = 0
	local percent = INT(GET(fx, (prefix .. "percent"), 0))
	tile.damage = if ((a.damage > 0) and (percent > 0)) then B._pct(a.damage, (percent - 100)) else 0
	tile.damage_percent = if ((a.damage_percent > 0) and (percent > 0)) then B._pct(a.damage_percent, (percent - 100)) else 0
	local status = STR(GET(fx, (prefix .. "status"), ""))
	if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
		tile.hit_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
	end
	tile.taunt_ticks = INT(GET(fx, (prefix .. "taunt"), 0)) * 60
	tile.expire_burst_percent = INT(GET(fx, (prefix .. "burst"), 0))
	tile.blocks_shots = BOOL(GET(fx, (prefix .. "blocks"), false))
	local seconds = math.max(1, INT(GET(fx, (prefix .. "seconds"), 4)))
	local zp = NEW("ProjectileData")
	zp.speed = 0
	zp.spawn_distance = 0
	zp.radius = INT(GET(fx, (prefix .. "radius"), 40))
	zp.lifetime = seconds * 60
	zp.max_hits = seconds + 1
	zp.hit_interval = CFG.zone_tick_ticks
	tile.projectile = zp
	B._name_tile(tile, part, fx, source)
	do return tile end
end
function B._again(a, fx)
	local w = DUP(a)
	w.startup = math.max(2, DIV(a.startup, 3))
	w.mana_cost = 0
	w.cooldown_ticks = 0
	w.next_action = a.next_action
	w.line_count = 0
	w.line_tile = nil
	w.damage = B._pct(w.damage, (INT(fx.again) - 100))
	w.damage_percent = B._pct(w.damage_percent, (INT(fx.again) - 100))
	w.face_back = a.face_back ~= BOOL(GET(fx, "again_back", false))
	do return w end
end
function B._apply_ranger_fx(a, fx, source)
	if (INT(GET(fx, "mark_strength", 0)) ~= 0) and (a.mark_percent > 0) then
		a.mark_percent = B._pct(a.mark_percent, INT(fx.mark_strength))
	end
	if (INT(GET(fx, "mark_time", 0)) ~= 0) and (a.mark_frames > 0) then
		a.mark_frames = B._pct(a.mark_frames, INT(fx.mark_time))
	end
	if GET(fx, "mark_single", false) then
		a.mark_single = true
	end
	a.mark_spread = math.max(a.mark_spread, INT(GET(fx, "mark_spread", 0)))
	if GET(fx, "mark_jump", false) then
		a.mark_jump = true
	end
	a.mark_deepen = math.max(a.mark_deepen, INT(GET(fx, "mark_deepen", 0)))
	local swap = STR(GET(fx, "swap_status", ""))
	if (swap ~= "") and (LOAD(((B.STATUS_DIR .. swap) .. ".tres")) ~= nil) then
		a.hit_status = LOAD(((B.STATUS_DIR .. swap) .. ".tres"))
	end
	if INT(GET(fx, "hobble", 0)) > 0 then
		local slow = DUP(LOAD((B.STATUS_DIR .. "slowed.tres")))
		slow.move_speed_percent = INT(GET(fx, "hobble_move", 40))
		slow.action_speed_percent = INT(GET(fx, "hobble_action", 70))
		slow.duration = INT(fx.hobble)
		a.hit_status = slow
	end
	local dot = STR(GET(fx, "status_dot", ""))
	if ((dot ~= "") and (a.hit_status ~= nil)) and (LOAD(((B.STATUS_DIR .. dot) .. ".tres")) ~= nil) then
		local src = LOAD(((B.STATUS_DIR .. dot) .. ".tres"))
		local both = DUP(a.hit_status)
		both.dot_damage = src.dot_damage
		both.dot_interval = src.dot_interval
		a.hit_status = both
	end
	if ((INT(GET(fx, "marked_dot", 0)) > 1) and (a.hit_status ~= nil)) and (a.hit_status.dot_damage > 0) then
		local deep = DUP(a.hit_status)
		deep.dot_damage = a.hit_status.dot_damage * INT(fx.marked_dot)
		a.marked_status = deep
	end
	if (INT(GET(fx, "status_splash", 0)) > 0) and (a.hit_status ~= nil) then
		a.splash_status = B._buff_longer(a.hit_status, (INT(GET(fx, "status_splash_percent", 100)) - 100))
		a.splash_radius = INT(fx.status_splash)
	end
	local first = STR(GET(fx, "first_status", ""))
	if (first ~= "") and (LOAD(((B.STATUS_DIR .. first) .. ".tres")) ~= nil) then
		a.first_status = LOAD(((B.STATUS_DIR .. first) .. ".tres"))
	end
	local last = STR(GET(fx, "last_status", ""))
	if (last ~= "") and (LOAD(((B.STATUS_DIR .. last) .. ".tres")) ~= nil) then
		a.last_status = LOAD(((B.STATUS_DIR .. last) .. ".tres"))
	end
	if INT(GET(fx, "ramp", 0)) > 0 then
		a.ramp_percent = INT(fx.ramp)
		a.ramp_marked = BOOL(GET(fx, "ramp_marked", false))
	end
	a.bounce = math.max(a.bounce, INT(GET(fx, "bounce", 0)))
	a.split = math.max(a.split, INT(GET(fx, "shot_split", 0)))
	if GET(fx, "shot_ring", false) then
		a.shot_ring = true
	end
	a.fell_percent = math.max(a.fell_percent, INT(GET(fx, "fell_marked", 0)))
	if a.projectile ~= nil then
		local p = DUP(a.projectile)
		local changed = false
		if INT(GET(fx, "wall_bounce", 0)) > 0 then
			a.wall_bounce = INT(fx.wall_bounce)
			p.lifetime = p.lifetime * ((1 + a.wall_bounce))
			changed = true
		end
		if GET(fx, "returning", false) then
			p.returns = true
			p.lifetime = p.lifetime * 2
			p.max_hits = p.max_hits * 3
			changed = true
		end
		if INT(GET(fx, "focus_hits", 0)) > 0 then
			p.max_hits = INT(fx.focus_hits)
			p.pierce = false
			p.hit_interval = if (p.max_hits > 1) then 2 else 0
			p.radius = math.min(p.radius, 24)
			changed = true
		end
		if GET(fx, "pierce_all", false) then
			p.pierce = true
			changed = true
		end
		if INT(GET(fx, "extra_hits", 0)) > 0 then
			p.max_hits += INT(fx.extra_hits)
			changed = true
		end
		if INT(GET(fx, "wolves", 0)) > 0 then
			p.orbit_count = INT(fx.wolves)
			changed = true
		end
		if GET(fx, "hunt_spread", false) then
			p.hunt_spread = true
			changed = true
		end
		if (INT(GET(fx, "circle", 0)) > 0) and (p.motion ~= 0) then
			p.motion = 1
			p.lifetime = INT(fx.circle) * 60
			p.orbit_radius = INT(GET(fx, "circle_radius", 90))
			p.max_hits = INT(GET(fx, "circle_hits", 40))
			p.hit_interval = 20
			changed = true
		end
		if changed then
			a.projectile = p
		end
	end
	if GET(fx, "mark_renew", false) then
		a.mark_renew = true
	end
	if (INT(GET(fx, "share_buff", 0)) > 0) and (a.contact_buff ~= nil) then
		if a.self_buff == nil then
			a.self_buff = a.contact_buff
		end
		a.buff_radius = INT(fx.share_buff)
	end
	if INT(GET(fx, "blur", 0)) > 0 then
		for _, key in EACH({"contact_buff", "self_buff"}) do
			local b = GET(a, key)
			if b ~= nil then
				local blurred = DUP(b)
				blurred.combo_shots = INT(fx.blur)
				SET(a, key, blurred)
			end
		end
		local shot = NEW("ActionData")
		shot.id = STR((STR(a.id) .. "_blur"))
		shot.display_name = a.display_name
		shot.required_class = a.required_class
		shot.requires_strength = a.requires_strength
		shot.requires_intelligence = a.requires_intelligence
		shot.requires_dexterity = a.requires_dexterity
		shot.requires_spirit = a.requires_spirit
		shot.damage_percent = INT(GET(fx, "blur_percent", 60))
		shot.damage = INT(GET(fx, "blur_flat", 8))
		local arrow = NEW("ProjectileData")
		arrow.speed = 620
		arrow.lifetime = 40
		arrow.radius = 10
		arrow.spawn_distance = 28
		shot.projectile = arrow
		B._name_tile(shot, "blur", fx, source)
		a.blur_shot = shot
	end
	local base_percent = a.damage_percent
	if INT(GET(fx, "path_hit", 0)) > 0 then
		if (a.required_class == 1) or (a.required_class == 4) then
			if a.no_hitbox then
				a.damage_percent = INT(GET(fx, "path_damage", 40))
			end
		elseif a.damage <= 0 then
			a.damage = INT(GET(fx, "path_flat", 12))
		end
		a.path_hit_percent = INT(fx.path_hit)
	end
	a.step_back_seconds = math.max(a.step_back_seconds, INT(GET(fx, "step_back", 0)))
	if GET(fx, "chain_dash", false) then
		a.chain_dash = true
	end
	if GET(fx, "spread_strikes", false) then
		a.spread_strikes = true
	end
	a.strike_echo_percent += INT(GET(fx, "echo", 0))
	a.stalk_percent = math.max(a.stalk_percent, INT(GET(fx, "stalk", 0)))
	a.hold_percent += INT(GET(fx, "hold_boost", 0))
	if GET(fx, "no_cooldown", false) or (a.cooldown_ticks < 0) then
		a.cooldown_ticks = 0
	end
	if INT(GET(fx, "trap_seconds", 0)) > 0 then
		B._make_trap(a, fx, source, base_percent)
	end
end
function B._apply_ranger_chain_fx(a, fx)
	if GET(fx, "net_kick", false) and (a.next_action ~= nil) then
		local kick = a.next_action
		kick.hit_status = LOAD((B.STATUS_DIR .. "rooted.tres"))
		kick.splash_status = kick.hit_status
		kick.splash_radius = INT(GET(fx, "net_radius", 100))
	end
	if GET(fx, "six_sides", false) and (a.next_action ~= nil) then
		B._double_chain(a)
	end
	if GET(fx, "spread_strikes", false) then
		local link = a.next_action
		local depth = 0
		while (link ~= nil) and (depth < 12) do
			link.spread_strikes = true
			link = link.next_action
			depth += 1
		end
	end
	if INT(GET(fx, "unseen", 0)) > 0 then
		local tail = a
		local steps = 0
		while (tail.next_action ~= nil) and (steps < 12) do
			tail = tail.next_action
			steps += 1
		end
		tail.unseen_seconds = INT(fx.unseen)
	end
end
function B._double_chain(a)
	local chain = {}
	local link = a
	while (link ~= nil) and (#chain < 8) do
		table.insert(chain, link)
		link = link.next_action
	end
	local again = nil
	for k = (#chain - 1), -1 + 1, -1 do
		local c = DUP(AT(chain, k))
		c.id = STR((STR(AT(chain, k).id) .. "_again"))
		c.startup = math.min(c.startup, 2)
		c.home_strike = true
		c.super_cost = 0
		c.next_action = again
		again = c
	end
	AT(chain, -1).next_action = again
end
function B._make_trap(a, fx, source, base_percent)
	local tile = NEW("ActionData")
	tile.id = STR((STR(a.id) .. "_trap"))
	tile.display_name = a.display_name
	tile.required_class = a.required_class
	tile.requires_strength = a.requires_strength
	tile.requires_intelligence = a.requires_intelligence
	tile.requires_dexterity = a.requires_dexterity
	tile.requires_spirit = a.requires_spirit
	tile.is_special = a.is_special
	tile.is_gauge_move = a.is_gauge_move
	tile.poise = 0
	local share = math.max(10, INT(GET(fx, "trap_percent", 25)))
	if (a.required_class == 1) or (a.required_class == 4) then
		tile.damage_percent = math.max(1, DIV((((if (base_percent > 0) then base_percent else 100)) * share), 100))
	else
		tile.damage = math.max(1, DIV((((if (a.damage > 0) then a.damage else 12)) * share), 100))
	end
	local status = STR(GET(fx, "trap_status", ""))
	if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
		tile.hit_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
	end
	tile.pull_to_centre = INT(GET(fx, "trap_pull", 0))
	local z = NEW("ProjectileData")
	z.speed = 0
	z.spawn_distance = INT(GET(fx, "trap_ahead", 0))
	z.radius = INT(GET(fx, "trap_radius", CFG.ranger_trap_radius_px))
	z.lifetime = INT(fx.trap_seconds) * 60
	z.max_hits = INT(GET(fx, "trap_hits", 1))
	z.hit_interval = if (z.max_hits > 1) then INT(GET(fx, "trap_interval", 60)) else 0
	tile.projectile = z
	B._name_tile(tile, "after", fx, source)
	a.after_zone = tile
	a.trap_at_end = BOOL(GET(fx, "trap_at_end", false))
	if GET(fx, "trap_only", false) then
		a.projectile = nil
		a.no_hitbox = true
	end
end
function B._name_tile(tile, part, fx, source)
	tile.baked_from = PATH(source)
	tile.baked_fx = DUP(fx)
	tile.baked_tile = part
end
B.WAVE_DAMAGE_PERCENT = 60
function B._pct(value, percent)
	do return if (percent ~= 0) then DIV((((value * ((100 + percent))) + 50)), 100) else value end
end
function B._pct_more(value, percent)
	local out = B._pct(value, percent)
	do return if (((percent > 0) and (value > 0)) and (out <= value)) then (out + 1) else out end
end
function B._buff_longer(b, percent)
	if (b == nil) or (percent == 0) then
		do return b end
	end
	local longer = DUP(b)
	longer.duration = B._pct(b.duration, percent)
	do return longer end
end
function B._buff_stronger(b, percent, refill, poise)
	if (b == nil) or (b.form_moves ~= nil) then
		do return b end
	end
	local s = DUP(b)
	if percent ~= 0 then
		if s.move_speed_percent ~= 100 then
			s.move_speed_percent = 100 + B._pct((s.move_speed_percent - 100), percent)
		end
		if s.action_speed_percent ~= 100 then
			s.action_speed_percent = 100 + B._pct((s.action_speed_percent - 100), percent)
		end
		s.hit_bonus_damage = B._pct(s.hit_bonus_damage, percent)
		s.damage_dealt_percent = 100 + B._pct((s.damage_dealt_percent - 100), percent)
		s.refill_dodge_percent = math.min(100, B._pct(s.refill_dodge_percent, percent))
	end
	if refill > 0 then
		s.refill_dodge_percent = math.min(100, (s.refill_dodge_percent + refill))
	end
	s.poise_bonus += poise
	do return s end
end
B.ROOTS_TREE_RANGE = 320
B.ROOTS_TREE_SHRINK = 45
B.ROOTS_TREE_PERCENT = 40
B.RERUN_STARTUP = 24
B.FAMILIARS = {["wolf"] = "res://data/specials/wolf_companion_projectile.tres", ["grizzly"] = "res://data/specials/grizzly_familiar_projectile.tres", ["pack"] = "res://data/supers/call_of_the_pack_projectile.tres"}
function B._apply_druid_fx(a, fx, source)
	if INT(GET(fx, "taunt", 0)) > 0 then
		a.taunt_ticks = math.max(a.taunt_ticks, (INT(fx.taunt) * 60))
	end
	if GET(fx, "no_roots", false) then
		a.part2 = nil
		a.hit_status = nil
	end
	if INT(GET(fx, "held_bonus", 0)) > 0 then
		a.held_bonus_percent = INT(fx.held_bonus)
	end
	if (INT(GET(fx, "spread", 0)) > 0) and (a.hit_status ~= nil) then
		a.spread_radius = INT(fx.spread)
		a.spread_percent = INT(GET(fx, "spread_percent", 100))
	end
	if INT(GET(fx, "echo_seconds", 0)) > 0 then
		a.echo_seconds = INT(fx.echo_seconds)
		a.echo_percent = INT(GET(fx, "echo_percent", 0))
		a.echo_hit_percent = INT(GET(fx, "echo_hit_percent", 0))
		a.echo_need = STR(STR(GET(fx, "echo_need", "")))
		a.echo_hits = INT(GET(fx, "echo_hits", 0))
	end
	if INT(GET(fx, "echo_more", 0)) > 0 then
		a.echo_percent = B._pct(a.echo_percent, INT(fx.echo_more))
	end
	if INT(GET(fx, "echo_splash", 0)) > 0 then
		a.echo_splash = INT(fx.echo_splash)
	end
	if GET(fx, "no_herd", false) then
		a.projectile = nil
	end
	if INT(GET(fx, "trample_damage", 0)) > 0 then
		a.trample_damage_percent = INT(fx.trample_damage)
	end
	if ((INT(GET(fx, "pack_size", 0)) > 0) and (a.projectile ~= nil)) and a.projectile.familiar then
		local pack = DUP(a.projectile)
		pack.orbit_count = INT(fx.pack_size)
		a.projectile = pack
	end
	if (INT(GET(fx, "zone_guard", 0)) > 0) and (a.projectile ~= nil) then
		local canopy = DUP(a.projectile)
		canopy.hyperarmor_percent = INT(fx.zone_guard)
		a.projectile = canopy
	end
	if INT(GET(fx, "self_root", 0)) > 0 then
		local root = DUP((LOAD((B.STATUS_DIR .. "rooted.tres"))))
		root.duration = INT(fx.self_root) * 60
		a.self_status = root
	end
	if INT(GET(fx, "haste", 0)) > 0 then
		local run = NEW("BuffData")
		run.id = STR((STR(a.id) .. "_haste"))
		run.display_name = "Haste"
		run.duration = INT(GET(fx, "haste_seconds", 6)) * 60
		run.move_speed_percent = 100 + INT(fx.haste)
		run.action_speed_percent = 100 + INT(fx.haste)
		if a.self_buff ~= nil then
			run.duration = math.max(run.duration, a.self_buff.duration)
		end
		a.self_buff = run
		a.buff_radius = INT(GET(fx, "haste_radius", 0))
	end
	if GET(fx, "chimera", false) and (a.self_buff ~= nil) then
		local beast = DUP(a.self_buff)
		beast.hit_status = nil
		beast.chimera = true
		a.self_buff = beast
	end
	if (INT(GET(fx, "buff_taunt", 0)) > 0) and (a.self_buff ~= nil) then
		local bear = DUP(a.self_buff)
		bear.hit_taunt_ticks = INT(fx.buff_taunt) * 60
		a.self_buff = bear
	end
	if GET(fx, "pass_through", false) then
		a.pass_through = true
	end
	if INT(GET(fx, "venom", 0)) > 0 then
		a.venom_percent = INT(fx.venom)
		a.venom_seconds = INT(GET(fx, "venom_seconds", 5))
	end
	if INT(GET(fx, "snap_next", 0)) > 0 then
		a.snap_next_seconds = INT(fx.snap_next)
	end
	if (INT(GET(fx, "rehit_ramp", 0)) > 0) and (a.rehit_interval > 0) then
		a.rehit_ramp = INT(fx.rehit_ramp)
	end
	if INT(GET(fx, "familiar_boost", 0)) > 0 then
		a.familiar_boost_percent = INT(fx.familiar_boost)
		a.familiar_boost_seconds = INT(GET(fx, "familiar_boost_seconds", 5))
	end
	if INT(GET(fx, "guard", 0)) > 0 then
		local guard = if (a.self_buff ~= nil) then DUP(a.self_buff) else NEW("BuffData")
		local ticks = INT(GET(fx, "guard_seconds", 5)) * 60
		if a.self_buff == nil then
			guard.id = STR((STR(a.id) .. "_guard"))
			guard.display_name = "Guard"
			guard.duration = ticks
		else
			guard.duration = math.max(guard.duration, ticks)
		end
		guard.damage_taken_percent = math.min(guard.damage_taken_percent, (100 - INT(fx.guard)))
		a.self_buff = guard
	end
	if IN(STR(GET(fx, "with_familiar", "")), B.FAMILIARS) then
		local fam = DUP((LOAD(AT(B.FAMILIARS, STR(fx.with_familiar)))))
		fam.lifetime = INT(GET(fx, "familiar_seconds", 7)) * 60
		a.projectile = fam
	end
	if (a.self_buff ~= nil) and ((((STR(GET(fx, "buff_hit_status", "")) ~= "") or (INT(GET(fx, "buff_spell_cost", 0)) > 0)) or GET(fx, "buff_ally_half", false))) then
		local b = DUP(a.self_buff)
		local status = STR(GET(fx, "buff_hit_status", ""))
		if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
			b.hit_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
		end
		if INT(GET(fx, "buff_spell_cost", 0)) > 0 then
			b.spell_cost_percent = INT(fx.buff_spell_cost)
		end
		a.self_buff = b
		if GET(fx, "buff_ally_half", false) then
			local half = DUP(b)
			half.move_speed_percent = 100 + DIV(((b.move_speed_percent - 100)), 2)
			half.action_speed_percent = 100 + DIV(((b.action_speed_percent - 100)), 2)
			half.max_health_percent = 100 + DIV(((b.max_health_percent - 100)), 2)
			half.hit_bonus_damage = 0
			half.hit_status = nil
			half.spell_cost_percent = 100
			a.buff_ally = half
		end
	end
	if GET(fx, "no_trail", false) then
		a.trail_action = nil
	end
	if ((a.trail_action ~= nil) and (a.trail_action.projectile ~= nil)) and ((((INT(GET(fx, "trail_lasting", 0)) ~= 0) or (INT(GET(fx, "trail_wider", 0)) ~= 0)) or (STR(GET(fx, "trail_status", "")) ~= ""))) then
		local tile = DUP(a.trail_action)
		local tp = DUP(tile.projectile)
		tp.lifetime = B._pct(tp.lifetime, INT(GET(fx, "trail_lasting", 0)))
		tp.radius = B._pct(tp.radius, INT(GET(fx, "trail_wider", 0)))
		tile.projectile = tp
		local status = STR(GET(fx, "trail_status", ""))
		if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
			tile.hit_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
		end
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if (INT(GET(fx, "trail_grow", 0)) > 0) and (a.trail_action ~= nil) then
		a.trail_grow_percent = INT(fx.trail_grow)
	end
	if (((a.projectile ~= nil) and (a.projectile.motion == 1)) and (not a.projectile.familiar)) and (((INT(GET(fx, "swarm_count", 0)) > 0) or GET(fx, "swarm_sent", false))) then
		local swarm = DUP(a.projectile)
		if INT(GET(fx, "swarm_count", 0)) > 0 then
			swarm.orbit_count = INT(fx.swarm_count)
		end
		if GET(fx, "swarm_sent", false) then
			swarm.motion = 2
			swarm.seek_range = math.max(swarm.seek_range, 380)
			swarm.familiar = true
			swarm.familiar_look = ""
			swarm.orbit_radius = 20
			swarm.pierce = false
		end
		a.projectile = swarm
	end
end
function B._apply_gladiator_fx(a, fx, source)
	local p = a.projectile
	if INT(GET(fx, "hop", 0)) > 0 then
		a.hop_px = INT(fx.hop)
	end
	if INT(GET(fx, "opening", 0)) > 0 then
		a.opening_seconds = INT(fx.opening)
		a.opening_percent = INT(GET(fx, "opening_percent", 70))
	end
	if GET(fx, "no_part2", false) then
		a.part2 = nil
	end
	if INT(GET(fx, "lift", 0)) ~= 0 then
		a.lift_frames = B._pct(a.lift_frames, INT(fx.lift))
	end
	if INT(GET(fx, "juggle", 0)) > 0 then
		a.juggle_frames = INT(fx.juggle)
	end
	if INT(GET(fx, "volley", 0)) > 0 then
		a.volley_count = INT(fx.volley)
		a.volley_percent = INT(GET(fx, "volley_percent", 25))
	end
	if INT(GET(fx, "drag", 0)) > 0 then
		a.drag_px = INT(fx.drag)
	end
	if INT(GET(fx, "soften", 0)) > 0 then
		a.soften_percent = INT(fx.soften)
		a.soften_seconds = INT(GET(fx, "soften_seconds", 6))
	end
	if INT(GET(fx, "glad_mark_spread", 0)) > 0 then
		a.mark_spread_px = INT(fx.glad_mark_spread)
	end
	if INT(GET(fx, "thumbs", 0)) > 0 then
		a.thumbs_seconds = INT(fx.thumbs)
	end
	if ((INT(GET(fx, "floor", 0)) > 0) and (p ~= nil)) and (p.speed == 0) then
		a.floor_percent = INT(fx.floor)
	end
	if (INT(GET(fx, "encore", 0)) > 0) and (a.rehit_interval > 0) then
		a.encore_frames = if (INT(fx.encore) > 1) then INT(fx.encore) else a.rehit_interval
		a.encore_max = INT(GET(fx, "encore_max", 4))
	end
	if INT(GET(fx, "along", 0)) > 0 then
		a.along_count = INT(fx.along)
		a.along_percent = INT(GET(fx, "along_percent", 30))
		a.along_radius = INT(GET(fx, "along_radius", 60))
	end
	if INT(GET(fx, "mercy", 0)) > 0 then
		a.mercy_px = INT(fx.mercy)
	end
	if ((INT(GET(fx, "place", 0)) > 0) and (p ~= nil)) and (p.speed == 0) then
		local z = DUP(p)
		z.spawn_distance = INT(fx.place)
		a.projectile = z
	end
	if ((INT(GET(fx, "skewer", 0)) > 0) and (p ~= nil)) and (p.speed > 0) then
		local z = DUP(p)
		z.pierce = true
		z.once_each = true
		z.max_hits = INT(fx.skewer)
		z.hit_interval = 0
		a.projectile = z
	end
	if (INT(GET(fx, "part2_more", 0)) > 0) and (a.part2 ~= nil) then
		local part = DUP(a.part2)
		B._grow_damage(part, INT(fx.part2_more))
		a.part2 = part
	end
	if (GET(fx, "returns", false) and (p ~= nil)) and (p.speed > 0) then
		local z = DUP(p)
		z.returns = true
		z.lifetime = DIV((p.lifetime * 3), 2)
		z.max_hits = math.max(2, p.max_hits)
		z.hit_interval = math.max(p.hit_interval, 20)
		a.projectile = z
	end
	if INT(GET(fx, "leap_to", 0)) > 0 then
		local leap = NEW("ActionData")
		leap.id = STR((STR(a.id) .. "_recast"))
		leap.display_name = a.display_name .. " Leap"
		leap.required_class = 1
		leap.startup = 6
		leap.active = 6
		leap.recovery = 14
		leap.damage_percent = INT(GET(fx, "leap_percent", 90))
		leap.poise = 1
		leap.hitstop = 8
		leap.area_radius = 70
		leap.push_distance = 30
		leap.push_frames = 8
		leap.is_special = true
		leap.leap_to = true
		B._name_tile(leap, "recast", fx, source)
		a.recast = leap
		a.recast_seconds = INT(fx.leap_to)
	end
	if (INT(GET(fx, "pen", 0)) > 0) and (p ~= nil) then
		a.pen_px = INT(fx.pen)
		a.pen_seconds = INT(GET(fx, "pen_seconds", 8))
	end
	if INT(GET(fx, "giant", 0)) > 0 then
		a.giant_percent = INT(fx.giant)
	end
	if GET(fx, "no_projectile", false) then
		a.projectile = nil
		a.recast = nil
		a.zone_seconds = 0
	end
	if INT(GET(fx, "dance", 0)) > 0 then
		a.dance_count = INT(fx.dance)
		a.dance_percent = INT(GET(fx, "dance_percent", 70))
	end
	if (INT(GET(fx, "sand", 0)) > 0) and (a.arena_px > 0) then
		a.sand_percent = INT(fx.sand)
	end
	if (INT(GET(fx, "games", 0)) > 0) and (a.arena_px > 0) then
		a.games_percent = INT(fx.games)
	end
	if (INT(GET(fx, "pit", 0)) > 0) and (a.arena_px > 0) then
		a.pit_percent = INT(fx.pit)
	end
	if (INT(GET(fx, "arena_long", 0)) ~= 0) and (a.arena_seconds > 0) then
		a.arena_seconds = B._pct(a.arena_seconds, INT(fx.arena_long))
	end
	if (a.self_buff ~= nil) and (((INT(GET(fx, "buff_health", 0)) > 0) or (INT(GET(fx, "kill_extend", 0)) > 0))) then
		local titan = DUP(a.self_buff)
		titan.glad_kill_seconds = INT(GET(fx, "kill_extend", 0))
		a.self_buff = titan
	end
	if (INT(GET(fx, "legion", 0)) > 0) and (p ~= nil) then
		a.companion = B._legion_tile(a, fx)
		a.companion_at_end = false
		B._name_tile(a.companion, "companion", fx, source)
	end
	if (a.self_buff ~= nil) and (((GET(fx, "no_bonus", false) or (INT(GET(fx, "wind", 0)) > 0)) or (INT(GET(fx, "roar", 0)) > 0))) then
		local b = DUP(a.self_buff)
		if GET(fx, "no_bonus", false) then
			b.hit_bonus_damage = 0
		end
		if INT(GET(fx, "wind", 0)) > 0 then
			b.poise_bonus = 0
			b.move_speed_percent += INT(fx.wind)
			b.action_speed_percent += INT(fx.wind)
			b.refill_dodge_percent = 100
		end
		a.self_buff = b
		if INT(GET(fx, "roar", 0)) > 0 then
			local half = DUP(b)
			half.poise_bonus = DIV(b.poise_bonus, 2)
			half.hit_bonus_damage = DIV(b.hit_bonus_damage, 2)
			half.move_speed_percent = 100 + DIV(((b.move_speed_percent - 100)), 2)
			half.action_speed_percent = 100 + DIV(((b.action_speed_percent - 100)), 2)
			a.buff_radius = INT(fx.roar)
			a.buff_ally = half
		end
	end
end
function B._legion_tile(a, fx)
	local t = B._plain_tile(a, "_legion")
	t.damage_percent = INT(GET(fx, "legion_percent", 40))
	t.hitstop = 8
	local zp = NEW("ProjectileData")
	zp.motion = 2
	zp.familiar = true
	zp.familiar_look = "wisp"
	zp.speed = 260
	zp.lifetime = INT(GET(fx, "legion_seconds", 10)) * 60
	zp.radius = 18
	zp.max_hits = 12
	zp.hit_interval = 36
	zp.seek_range = 420
	zp.orbit_radius = 60
	zp.orbit_turn = 1
	zp.orbit_count = INT(fx.legion)
	zp.spawn_distance = 0
	t.projectile = zp
	do return t end
end
function B._glad_chain(a, fx)
	if not ((GET(fx, "fell", false) or (INT(GET(fx, "dash_along", 0)) > 0))) then
		do return end
	end
	local node = a
	local tail = a
	local dash = nil
	local depth = 0
	while (node.next_action ~= nil) and (depth < 4) do
		node = node.next_action
		depth += 1
		tail = node
		if ((dash == nil) and (node.move_frames > 0)) and (node.move_distance > 0) then
			dash = node
		end
	end
	if GET(fx, "fell", false) and (tail ~= a) then
		tail.fell = true
	end
	if (INT(GET(fx, "dash_along", 0)) > 0) and (dash ~= nil) then
		dash.along_count = INT(fx.dash_along)
		dash.along_percent = INT(GET(fx, "dash_along_percent", 30))
		dash.along_radius = INT(GET(fx, "dash_along_radius", 70))
	end
end
function B._druid_chain(a, fx)
	local tail = a
	local depth = 0
	while (tail.next_action ~= nil) and (depth < 4) do
		tail = tail.next_action
		depth += 1
	end
	if ((tail ~= a) and (tail.projectile ~= nil)) and (((INT(GET(fx, "tree_lasting", 0)) ~= 0) or (INT(GET(fx, "roots_trees", 0)) > 1))) then
		local grove = DUP(tail.projectile)
		grove.lifetime = B._pct(grove.lifetime, INT(GET(fx, "tree_lasting", 0)))
		if INT(GET(fx, "roots_trees", 0)) > 1 then
			grove.spawn_distance = math.max(grove.spawn_distance, B.ROOTS_TREE_RANGE)
			grove.radius = B._pct(grove.radius, -B.ROOTS_TREE_SHRINK)
			tail.shots = INT(fx.roots_trees)
			tail.shot_percent = B.ROOTS_TREE_PERCENT
		end
		tail.projectile = grove
	end
	if (INT(GET(fx, "reruns", 0)) > 0) and (a.projectile ~= nil) then
		local from = a
		a.rerun_mark = true
		for _, k in EACH(INT(fx.reruns)) do
			local run = DUP(a)
			run.rerun_mark = false
			run.rerun_replay = true
			run.id = STR(((STR(a.id) .. "_run") .. STR((k + 1))))
			run.startup = B.RERUN_STARTUP
			run.active = 2
			run.recovery = 0
			run.move_distance = 0
			run.move_start = 0
			run.move_frames = 0
			run.reach = 0
			run.half_width = 0
			run.rehit_interval = 0
			run.no_hitbox = true
			run.super_cost = 0
			run.invulnerable_frames = 0
			run.self_buff = nil
			run.next_action = nil
			run.damage_percent = math.max(1, DIV((a.damage_percent * INT(GET(fx, "rerun_percent", 50))), 100))
			from.next_action = run
			from = run
		end
	end
	if INT(GET(fx, "finish_bites", 0)) <= 1 then
		do return end
	end
	if (tail ~= a) and (tail.part2 ~= nil) then
		local bite = DUP(tail.part2)
		bite.damage *= INT(fx.finish_bites)
		tail.part2 = bite
	end
end
function B._apply_crusader_fx(a, fx, source)
	if INT(GET(fx, "max_targets", 0)) > 0 then
		a.max_targets = INT(fx.max_targets)
	end
	if GET(fx, "no_yank", false) then
		a.yank_px = 0
	end
	if INT(GET(fx, "hit_heal", 0)) > 0 then
		a.hit_heal = INT(fx.hit_heal)
	end
	if INT(GET(fx, "blow_heal", 0)) > 0 then
		a.blow_heal = INT(fx.blow_heal)
	end
	if INT(GET(fx, "blow_more", 0)) > 0 then
		a.blow_more_percent = INT(fx.blow_more)
		a.blow_more_seconds = INT(GET(fx, "blow_more_seconds", 8))
	end
	if INT(GET(fx, "kindle", 0)) > 0 then
		a.kindle_px = INT(fx.kindle)
		a.kindle_seconds = INT(GET(fx, "kindle_seconds", 8))
	end
	if INT(GET(fx, "crush_heal", 0)) > 0 then
		a.heal_per_hit = INT(fx.crush_heal)
	end
	if GET(fx, "charge_back", false) and (a.move_frames > 1) then
		a.charge_back = true
		a.move_frames *= 2
		a.active *= 2
	end
	if GET(fx, "cru_leap_ally", false) and (a.move_frames > 0) then
		a.leap_ally = true
	end
	if INT(GET(fx, "reckon", 0)) > 0 then
		a.reckon_percent = INT(fx.reckon)
	end
	if INT(GET(fx, "pyre", 0)) > 0 then
		a.pyre_percent = INT(fx.pyre)
		a.pyre_heal = INT(GET(fx, "pyre_heal", 0))
	end
	if INT(GET(fx, "loop_mana", 0)) > 0 then
		a.loop_mana = INT(fx.loop_mana)
	end
	if INT(GET(fx, "martyr", 0)) > 0 then
		a.martyr_seconds = INT(fx.martyr)
	end
	if INT(GET(fx, "ring_zone", 0)) > 0 then
		a.ring_zone_px = INT(fx.ring_zone)
		a.ring_zone_seconds = INT(GET(fx, "ring_zone_seconds", 6))
	end
	if GET(fx, "no_damage", false) then
		a.damage = 0
		a.damage_percent = 0
		a.hit_status = nil
	end
	if (INT(GET(fx, "rehit_cut", 0)) > 0) and (a.rehit_interval > 0) then
		a.rehit_interval = math.max(2, B._pct(a.rehit_interval, -INT(fx.rehit_cut)))
	end
	if INT(GET(fx, "pass_heal", 0)) > 0 then
		a.pass_heal = true
		a.heal = math.max(a.heal, INT(fx.pass_heal))
		a.heal_others_only = true
	end
	if INT(GET(fx, "shield", 0)) > 0 then
		local b = if (a.self_buff ~= nil) then DUP(a.self_buff) else NEW("BuffData")
		if a.self_buff == nil then
			b.id = "crusader_shield"
			b.display_name = "Shield Wall"
			b.duration = INT(GET(fx, "shield_seconds", 3)) * 60
		end
		b.damage_taken_percent = math.min(b.damage_taken_percent, (100 - INT(fx.shield)))
		a.self_buff = b
	end
	if ((INT(GET(fx, "cru_zone_guard", 0)) > 0) and (a.projectile ~= nil)) and (a.projectile.speed == 0) then
		local guard = NEW("BuffData")
		guard.id = "zone_guard"
		guard.display_name = "Bastion"
		guard.duration = 90
		guard.damage_taken_percent = 100 - INT(fx.cru_zone_guard)
		local z = DUP(a.projectile)
		z.pulse_buff = guard
		z.pulse_who = 0
		a.projectile = z
	end
	local ally_status = STR(GET(fx, "trail_ally_buff", ""))
	if (((ally_status ~= "") and (a.trail_action ~= nil)) and (a.trail_action.projectile ~= nil)) and (LOAD(((B.STATUS_DIR .. ally_status) .. ".tres")) ~= nil) then
		local tile = DUP(a.trail_action)
		local tp = DUP(tile.projectile)
		tp.pulse_status = LOAD(((B.STATUS_DIR .. ally_status) .. ".tres"))
		tp.pulse_who = 1
		tile.projectile = tp
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if (INT(GET(fx, "trail_hit_heal", 0)) > 0) and (a.trail_action ~= nil) then
		local tile = DUP(a.trail_action)
		tile.hit_heal = INT(fx.trail_hit_heal)
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if GET(fx, "zone_at_end", false) and (a.after_zone ~= nil) then
		a.after_zone_at_end = true
	end
	if (GET(fx, "after_zone_follow", false) and (a.after_zone ~= nil)) and (a.after_zone.projectile ~= nil) then
		local tile = DUP(a.after_zone)
		local zp = DUP(tile.projectile)
		zp.follows_ally = true
		zp.follow_range = 700
		tile.projectile = zp
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
	end
	if INT(GET(fx, "banner", 0)) > 0 then
		local tile = B._plain_tile(a, "_banner")
		tile.no_hitbox = true
		local zp = NEW("ProjectileData")
		zp.speed = 0
		zp.spawn_distance = 0
		zp.max_hits = 1
		zp.lifetime = INT(GET(fx, "banner_seconds", 8)) * 60
		zp.radius = INT(GET(fx, "banner_radius", 150))
		zp.heal_pulse = INT(fx.banner)
		zp.pulse_buff = LOAD((B.STATUS_DIR .. "banner_blessing.tres"))
		zp.pulse_who = 1
		tile.projectile = zp
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
		a.after_zone_at_end = a.move_frames > 0
	end
end
function B._crusader_chain(a, fx)
	if INT(GET(fx, "tether", 0)) <= 0 then
		do return end
	end
	local tail = a
	local depth = 0
	while (tail.next_action ~= nil) and (depth < 4) do
		tail = tail.next_action
		depth += 1
	end
	tail.tether_seconds = INT(fx.tether)
end
function B._apply_scholar_fx(a, fx, source)
	local p = a.projectile
	if GET(fx, "sch_no_mend", false) then
		a.part2 = nil
	end
	if GET(fx, "sch_no_status", false) then
		a.hit_status = nil
	end
	if (GET(fx, "sch_jury", false) and (p ~= nil)) and (p.motion == 2) then
		local z = DUP(p)
		z.sch_jury = true
		a.projectile = z
		p = z
	end
	if IN("sch_mend_who", fx) and (a.part2 ~= nil) then
		local part = DUP(a.part2)
		part.sch_mend_who = INT(fx.sch_mend_who)
		a.part2 = part
	end
	if INT(GET(fx, "sch_mend_hit", 0)) > 0 then
		a.sch_mend_hit_percent = INT(fx.sch_mend_hit)
	end
	if (INT(GET(fx, "sch_tile_mend", 0)) > 0) and (a.trail_action ~= nil) then
		local tile = DUP(a.trail_action)
		tile.sch_mend_hit_percent = INT(fx.sch_tile_mend)
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if (p ~= nil) and p.familiar then
		if INT(GET(fx, "sch_nurse", 0)) > 0 then
			local z = DUP(a.projectile)
			z.motion = 1
			z.follows_ally = true
			z.follow_range = 500
			z.heal_pulse = INT(fx.sch_nurse)
			z.heal_interval = 60
			a.projectile = z
		end
		if GET(fx, "sch_war", false) then
			local z = DUP(a.projectile)
			z.motion = 2
			z.follows_ally = false
			z.heal_pulse = 0
			z.speed = 260
			z.seek_range = 360
			z.max_hits = math.max(z.max_hits, 10)
			z.hit_interval = 30
			a.projectile = z
		end
		if IN("sch_pulse", fx) and (a.projectile.heal_pulse > 0) then
			local z = DUP(a.projectile)
			z.heal_pulse = B._pct(z.heal_pulse, INT(fx.sch_pulse))
			a.projectile = z
		end
		if INT(GET(fx, "sch_orbit", 0)) ~= 0 then
			local z = DUP(a.projectile)
			z.orbit_radius = B._pct(z.orbit_radius, INT(fx.sch_orbit))
			a.projectile = z
		end
	end
	if ((INT(GET(fx, "sch_wander", 0)) > 0) and (p ~= nil)) and (p.motion == 1) then
		local z = DUP(p)
		z.motion = 0
		z.familiar = false
		z.speed = 0
		z.spawn_distance = 180
		z.radius = 90
		z.lifetime = 300
		z.max_hits = 12
		z.hit_interval = 25
		z.orbit_count = 1
		z.steer_speed = INT(fx.sch_wander)
		a.projectile = z
	end
	if ((INT(GET(fx, "sch_fire_trail", 0)) > 0) and (p ~= nil)) and p.familiar then
		local tile = B._zone_tile(a, "_fire", INT(fx.sch_fire_trail), 36, INT(GET(fx, "sch_fire_seconds", 3)), "burning")
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
		a.trail_interval = 0
		a.sch_trail_every = 20
	end
	if ((INT(GET(fx, "sch_twin", 0)) > 0) and (p ~= nil)) and p.familiar then
		local t = B._plain_tile(a, "_twin")
		t.no_hitbox = true
		local zp = NEW("ProjectileData")
		zp.motion = 1
		zp.familiar = true
		zp.familiar_look = "wisp"
		zp.follows_ally = true
		zp.follow_range = 500
		zp.heal_pulse = INT(fx.sch_twin)
		zp.heal_interval = 60
		zp.orbit_radius = 60
		zp.orbit_turn = 2
		zp.orbit_count = 1
		zp.speed = 300
		zp.lifetime = math.max(p.lifetime, 300)
		zp.max_hits = 1
		zp.spawn_distance = 0
		t.projectile = zp
		B._name_tile(t, "companion", fx, source)
		a.companion = t
		a.companion_at_end = false
	end
	if ((INT(GET(fx, "sch_shelter", 0)) > 0) and (p ~= nil)) and (p.speed == 0) then
		local z = DUP(p)
		z.shelters_allies = true
		z.hyperarmor_percent = CLAMP(INT(fx.sch_shelter), 0, 100)
		a.projectile = z
	end
	if INT(GET(fx, "sch_exorcism", 0)) > 0 then
		a.sch_weak_percent = INT(fx.sch_exorcism)
	end
	if INT(GET(fx, "sch_verses_add", 0)) ~= 0 then
		a.sch_verses = math.max(0, (a.sch_verses + INT(fx.sch_verses_add)))
	end
	if INT(GET(fx, "sch_verse_grow_add", 0)) ~= 0 then
		a.sch_verse_grow += INT(fx.sch_verse_grow_add)
	end
	if INT(GET(fx, "sch_verse_percent", 0)) ~= 0 then
		a.sch_verse_percent = B._pct(a.sch_verse_percent, INT(fx.sch_verse_percent))
	end
	if INT(GET(fx, "sch_canon", 0)) > 0 then
		a.sch_canon_percent = INT(fx.sch_canon)
	end
	if INT(GET(fx, "sch_book_burn", 0)) > 0 then
		a.sch_book_burn_percent = INT(fx.sch_book_burn)
	end
	if GET(fx, "sch_unwritten", false) then
		a.sch_unwritten = true
	end
	if ((INT(GET(fx, "sch_rise", 0)) > 0) and (a.projectile ~= nil)) and (a.projectile.speed == 0) then
		a.sch_rise = true
		a.line_tile = B._spirit_tile(a, INT(fx.sch_rise), fx, source)
	end
	if ((INT(GET(fx, "sch_vigil", 0)) > 0) and (a.heal > 0)) and (a.projectile ~= nil) then
		a.channel_heal_percent = INT(fx.sch_vigil)
		a.channel_mana = INT(GET(fx, "channel_mana", 0))
		a.cast_shape = 2
		a.active = math.max(a.active, 2)
		a.sch_refire = true
	end
end
function B._spirit_tile(a, seconds, fx, source)
	local t = B._plain_tile(a, "_spirit")
	t.damage = math.max(8, DIV(a.damage, 3))
	local zp = NEW("ProjectileData")
	zp.motion = 2
	zp.familiar = true
	zp.familiar_look = "wisp"
	zp.speed = 280
	zp.lifetime = seconds * 60
	zp.radius = 16
	zp.max_hits = seconds * 2
	zp.hit_interval = 30
	zp.seek_range = 420
	zp.orbit_radius = 50
	zp.orbit_turn = 1
	zp.orbit_count = 1
	zp.spawn_distance = 0
	t.projectile = zp
	B._name_tile(t, "line", fx, source)
	do return t end
end
function B._apply_assassin_fx(a, fx, source)
	B._asn_apply(a, fx, source)
end
function B._apply_assassin_chain_fx(a, fx, source)
	local tail_fx = {}
	local link_fx = {}
	for _, key in EACH(fx) do
		local k = STR(key)
		if string.sub(k, 1, #"asn_tail_") == "asn_tail_" then
			tail_fx["asn_" .. string.sub(k, 9 + 1)] = AT(fx, key)
		elseif string.sub(k, 1, #"asn_links_") == "asn_links_" then
			link_fx["asn_" .. string.sub(k, 10 + 1)] = AT(fx, key)
		end
	end
	if (next(tail_fx) == nil) and (next(link_fx) == nil) then
		do return end
	end
	local links = {a}
	local depth = 0
	while (AT(links, -1).next_action ~= nil) and (depth < 8) do
		table.insert(links, AT(links, -1).next_action)
		depth += 1
	end
	local tile = nil
	if not (next(link_fx) == nil) then
		for _, link in EACH(links) do
			B._asn_apply(link, link_fx, source)
			tile = if (link.companion ~= nil) then link.companion else tile
		end
		for _, link in EACH(links) do
			if link.companion ~= nil then
				link.companion = tile
			end
		end
	end
	if not (next(tail_fx) == nil) then
		local tail = AT(links, -1)
		B._asn_apply(tail, tail_fx, source)
		if (tail ~= a) and (tail.companion ~= nil) then
			a.companion = tail.companion
		end
	end
end
function B._asn_apply(a, fx, source)
	local p = a.projectile
	if GET(fx, "asn_no_part2", false) then
		a.part2 = nil
	end
	if INT(GET(fx, "asn_shade", 0)) > 0 then
		a.companion = B._asn_shade_tile(a, fx, source)
		B._asn_place(a, fx)
	elseif INT(GET(fx, "asn_zone", 0)) > 0 then
		a.companion = B._asn_zone_tile(a, fx, source)
		B._asn_place(a, fx)
	end
	if INT(GET(fx, "asn_cut", 0)) > 0 then
		a.asn_cut_percent = INT(fx.asn_cut)
		a.asn_cut_radius = INT(GET(fx, "asn_cut_radius", math.max(a.area_radius, 70)))
		a.asn_cut_count = INT(GET(fx, "asn_cut_count", 0))
	end
	a.asn_blade_percent = math.max(a.asn_blade_percent, INT(GET(fx, "asn_blade", 0)))
	a.asn_prey_percent = math.max(a.asn_prey_percent, INT(GET(fx, "asn_prey", 0)))
	a.asn_beast_percent = math.max(a.asn_beast_percent, INT(GET(fx, "asn_beast", 0)))
	a.asn_blood_percent = math.max(a.asn_blood_percent, INT(GET(fx, "asn_blood", 0)))
	a.asn_finale_percent = math.max(a.asn_finale_percent, INT(GET(fx, "asn_finale", 0)))
	a.asn_contract_seconds = math.max(a.asn_contract_seconds, INT(GET(fx, "asn_contract", 0)))
	a.asn_contract_pass = math.max(a.asn_contract_pass, INT(GET(fx, "asn_pass", 0)))
	a.asn_steal_percent = math.max(a.asn_steal_percent, INT(GET(fx, "asn_steal", 0)))
	if INT(GET(fx, "asn_copy", 0)) > 0 then
		a.asn_copy_seconds = INT(fx.asn_copy)
		a.asn_copy_percent = INT(GET(fx, "asn_copy_percent", 50))
	end
	if GET(fx, "asn_swap", false) then
		a.asn_swap = true
	end
	local link_status = STR(GET(fx, "asn_status", ""))
	if (link_status ~= "") and (LOAD(((B.STATUS_DIR .. link_status) .. ".tres")) ~= nil) then
		a.hit_status = LOAD(((B.STATUS_DIR .. link_status) .. ".tres"))
	end
	if GET(fx, "asn_no_status", false) then
		a.hit_status = nil
	end
	if (p ~= nil) and (((GET(fx, "asn_hunt", false) or GET(fx, "asn_stay", false)) or (INT(GET(fx, "asn_lasting", 0)) ~= 0))) then
		local z = DUP(p)
		if GET(fx, "asn_hunt", false) then
			z.asn_prey = true
		end
		if GET(fx, "asn_stay", false) then
			z.seek_range = 0
		end
		z.lifetime = B._pct(z.lifetime, INT(GET(fx, "asn_lasting", 0)))
		z.max_hits = B._pct(z.max_hits, INT(GET(fx, "asn_lasting", 0)))
		a.projectile = z
	end
	if (INT(GET(fx, "asn_rehit", 0)) > 0) and (a.rehit_interval > 0) then
		a.rehit_interval = math.max(1, DIV((a.rehit_interval * 100), ((100 + INT(fx.asn_rehit)))))
	end
	if INT(GET(fx, "asn_ride", 0)) > 0 then
		a.projectile = nil
		a.move_distance = INT(fx.asn_ride)
		a.move_start = 4
		a.move_frames = 16
		a.active = math.max(a.active, 16)
		a.pass_through = true
		a.land_burst_percent = INT(GET(fx, "asn_ride_burst", 600))
	end
	if INT(GET(fx, "asn_focus", 0)) > 0 then
		a.area_radius = INT(GET(fx, "asn_focus_radius", 60))
		a.damage_percent = B._pct(a.damage_percent, INT(fx.asn_focus))
		a.damage = B._pct(a.damage, INT(fx.asn_focus))
	end
	if (STR(GET(fx, "asn_buff", "")) ~= "") and (LOAD(((B.STATUS_DIR .. STR(fx.asn_buff)) .. ".tres")) ~= nil) then
		a.self_buff = LOAD(((B.STATUS_DIR .. STR(fx.asn_buff)) .. ".tres"))
	end
end
function B._asn_place(a, fx)
		if STR(GET(fx, "asn_at", "launch")) == "start" then
			a.asn_where = 1
		elseif STR(GET(fx, "asn_at", "launch")) == "end" then
			a.asn_where = 2
		elseif STR(GET(fx, "asn_at", "launch")) == "move_end" then
			a.companion_at_end = true
		end
end
function B._asn_shade_tile(a, fx, source)
	local t = B._plain_tile(a, "_asn_shade")
	t.required_class = 2
	t.requires_intelligence = math.max(a.requires_intelligence, 6)
	t.damage = INT(GET(fx, "asn_shade_damage", 8))
	t.hitstop = 8
	local zp = DUP((LOAD("res://data/specials/shadow_clones_projectile.tres")))
	zp.lifetime = INT(fx.asn_shade) * 60
	zp.orbit_count = INT(GET(fx, "asn_shade_count", 1))
	zp.max_hits = math.max(2, (INT(fx.asn_shade) * 2))
	zp.seek_range = INT(GET(fx, "asn_shade_range", 320))
	if STR(GET(fx, "asn_look", "")) ~= "" then
		zp.shade = false
		zp.familiar = true
		zp.familiar_look = STR(STR(fx.asn_look))
		zp.seek_range = INT(GET(fx, "asn_shade_range", 380))
	end
	local status = STR(GET(fx, "asn_shade_status", ""))
	if (status ~= "") and (LOAD(((B.STATUS_DIR .. status) .. ".tres")) ~= nil) then
		t.hit_status = LOAD(((B.STATUS_DIR .. status) .. ".tres"))
	end
	t.projectile = zp
	B._name_tile(t, "companion", fx, source)
	do return t end
end
function B._asn_zone_tile(a, fx, source)
	local t = B._zone_tile(a, "_asn_zone", 100, INT(GET(fx, "asn_zone_radius", 70)), INT(fx.asn_zone), STR(GET(fx, "asn_zone_status", "slowed")))
	t.required_class = 2
	t.requires_intelligence = math.max(a.requires_intelligence, 6)
	t.damage = INT(GET(fx, "asn_zone_damage", 4))
	local core = STR(GET(fx, "asn_zone_core", ""))
	if (core ~= "") and (LOAD(((B.STATUS_DIR .. core) .. ".tres")) ~= nil) then
		local zp = t.projectile
		zp.core_radius = zp.radius
		zp.core_status = LOAD(((B.STATUS_DIR .. core) .. ".tres"))
	end
	B._name_tile(t, "companion", fx, source)
	do return t end
end
function B._apply_monk_fx(a, fx, source)
	local hits = (not a.no_hitbox) and ((((a.damage > 0) or (a.damage_percent > 0)) or (a.projectile ~= nil)))
	if (INT(GET(fx, "mnk_life", 0)) > 0) and hits then
		a.mark_heal_percent = INT(fx.mnk_life)
		if a.mark_percent <= 0 then
			a.mark_percent = 5
		end
		a.mark_frames = math.max(a.mark_frames, 300)
	end
	if GET(fx, "mnk_full", false) and (a.mark_heal_percent > 0) then
		a.mark_heal_percent *= 2
		a.mark_frames *= 2
	end
	if GET(fx, "mnk_no_life", false) then
		a.mark_heal_percent = 0
	end
	if GET(fx, "mnk_no_part2", false) then
		a.part2 = nil
	end
	if GET(fx, "mnk_no_zone", false) then
		a.after_zone = nil
		a.mnk_ahead_px = 0
	end
	if GET(fx, "mnk_no_drag", false) then
		a.push_distance = 0
	end
	if GET(fx, "mnk_no_status", false) then
		a.hit_status = nil
	end
	if ((INT(GET(fx, "mnk_zone_longer", 0)) > 0) and (a.after_zone ~= nil)) and (a.after_zone.projectile ~= nil) then
		local tile = DUP(a.after_zone)
		local zp = DUP(tile.projectile)
		zp.lifetime = B._pct(zp.lifetime, INT(fx.mnk_zone_longer))
		tile.projectile = zp
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
	end
	if INT(GET(fx, "mnk_window", 0)) > 0 then
		a.mnk_window_mode = INT(fx.mnk_window)
		a.mnk_window_seconds = INT(GET(fx, "mnk_window_seconds", 5))
		a.mnk_window_amount = INT(GET(fx, "mnk_window_amount", 0))
	end
	if GET(fx, "mnk_twice_marked", false) then
		a.mnk_twice_marked = true
	end
	if GET(fx, "mnk_ally_pull", false) then
		a.mnk_ally_pull = true
	end
	if INT(GET(fx, "mnk_wheel", 0)) > 0 then
		a.mnk_wheel = INT(fx.mnk_wheel)
	end
	if INT(GET(fx, "mnk_flame", 0)) > 0 then
		local tile = B._zone_tile(a, "_flame", 40, 70, INT(fx.mnk_flame), "burning")
		tile.damage = math.max(1, DIV(a.damage, 3))
		tile.projectile.spawn_distance = 140
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
	end
	if INT(GET(fx, "mnk_carried", 0)) > 0 then
		local tile = B._plain_tile(a, "_carried")
		tile.no_hitbox = true
		local zp = NEW("ProjectileData")
		zp.speed = 0
		zp.spawn_distance = 0
		zp.max_hits = 1
		zp.motion = 1
		zp.orbit_radius = 0
		zp.orbit_turn = 0
		zp.orbit_count = 1
		zp.lifetime = INT(fx.mnk_carried) * 60
		zp.radius = 90
		zp.heal_pulse = math.max(2, DIV(a.heal, 2))
		tile.projectile = zp
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
		a.after_zone_at_end = false
	end
	if ((INT(GET(fx, "mnk_vault_more", 0)) > 0) and (a.after_zone ~= nil)) and (a.after_zone.projectile ~= nil) then
		local tile = DUP(a.after_zone)
		local zp = DUP(tile.projectile)
		local blessing = DUP(LOAD((B.STATUS_DIR .. "monk_vault_blessing.tres")))
		blessing.mnk_marked_more_percent = INT(fx.mnk_vault_more)
		zp.pulse_buff = blessing
		zp.pulse_who = 1
		zp.lifetime = math.max(zp.lifetime, (4 * 60))
		tile.projectile = zp
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
	end
end
function B._apply_monk_super_fx(a, fx, source)
	if INT(GET(fx, "mnk_tide", 0)) > 0 then
		a.mnk_tide_px = INT(fx.mnk_tide)
	end
	if (INT(GET(fx, "mnk_orbit", 0)) > 0) and (a.projectile ~= nil) then
		local p = DUP(a.projectile)
		p.returns = false
		p.motion = 1
		p.orbit_radius = 130
		p.orbit_turn = 4
		p.orbit_count = 1
		p.speed = 300
		p.spawn_distance = 0
		p.lifetime = INT(fx.mnk_orbit) * 60
		p.max_hits = INT(fx.mnk_orbit) * 3
		p.hit_interval = 20
		a.projectile = p
	end
	if (INT(GET(fx, "mnk_dojo", 0)) > 0) and (a.projectile ~= nil) then
		local buff = DUP(LOAD((B.STATUS_DIR .. "monk_dojo.tres")))
		buff.action_speed_percent = INT(fx.mnk_dojo)
		local z = DUP(a.projectile)
		z.pulse_buff = buff
		z.pulse_who = 1
		z.heal_interval = 60
		a.projectile = z
	end
	if INT(GET(fx, "mnk_gate", 0)) > 0 then
		a.mnk_gate = INT(fx.mnk_gate)
	end
	if GET(fx, "mnk_dragon", false) and (a.projectile ~= nil) then
		local d = DUP(a.projectile)
		d.motion = 2
		d.speed = 260
		d.steer_speed = 0
		d.seek_range = 600
		d.orbit_radius = 90
		d.orbit_turn = 3
		d.orbit_count = 1
		d.radius = 70
		d.spawn_distance = 100
		d.lifetime = 300
		d.max_hits = 16
		d.hit_interval = 15
		d.pierce = false
		a.projectile = d
	end
	if GET(fx, "mnk_step", false) then
		a.mnk_step = true
	end
	if INT(GET(fx, "mnk_rain", 0)) > 0 then
		a.mnk_rain = INT(fx.mnk_rain)
	end
	if GET(fx, "mnk_rebirth", false) then
		a.mnk_rebirth = true
	end
	if INT(GET(fx, "mnk_karma", 0)) > 0 then
		a.mnk_karma = INT(fx.mnk_karma)
	end
	if GET(fx, "mnk_nirvana", false) then
		a.mnk_nirvana = true
	end
end
function B._monk_chain(a, fx)
	if ((INT(GET(fx, "mnk_grow", 0)) <= 0) and (INT(GET(fx, "mnk_chain_heal", 0)) <= 0)) and (INT(GET(fx, "mnk_lock", 0)) <= 0) then
		do return end
	end
	local tail = a
	local depth = 0
	while (tail.next_action ~= nil) and (depth < 4) do
		tail = tail.next_action
		depth += 1
	end
	if (tail == a) or (tail.projectile == nil) then
		do return end
	end
	if INT(GET(fx, "mnk_grow", 0)) > 0 then
		local p = DUP(tail.projectile)
		p.grow_px_per_second = INT(fx.mnk_grow)
		tail.projectile = p
		tail.expire_burst_percent = INT(GET(fx, "mnk_fall", 1200))
	end
	if INT(GET(fx, "mnk_chain_heal", 0)) > 0 then
		tail.ally_heal_percent = INT(fx.mnk_chain_heal)
	end
	if INT(GET(fx, "mnk_lock", 0)) > 0 then
		tail.mnk_tide_px = INT(fx.mnk_lock)
		tail.mnk_tide_mark = true
		tail.mark_heal_percent = 30
	end
end
function B._apply_cleric_fx(a, fx, source)
	if GET(fx, "clr_unplant", false) then
		a.trap_at_end = false
		a.after_zone = nil
	end
	if ((INT(GET(fx, "clr_daybreak", 0)) > 0) and (a.after_zone ~= nil)) and (a.after_zone.projectile ~= nil) then
		local tile = DUP(a.after_zone)
		local zp = DUP(tile.projectile)
		local seconds = INT(fx.clr_daybreak)
		zp.lifetime = seconds * 60
		zp.max_hits = seconds + 1
		zp.hit_interval = 60
		zp.heal_pulse = B._pct(zp.heal_pulse, INT(GET(fx, "clr_daybreak_heal", 0)))
		tile.projectile = zp
		tile.no_hitbox = false
		tile.damage = math.max(1, B._pct(a.damage, (-100 + INT(GET(fx, "clr_daybreak_percent", 30)))))
		tile.hit_status = LOAD((B.STATUS_DIR .. "burning.tres"))
		tile.poise = 0
		B._name_tile(tile, "after", fx, source)
		a.after_zone = tile
	end
	if (INT(GET(fx, "clr_feathers", 0)) > 0) and a.clr_hover then
		local tile = B._plain_tile(a, "_feather")
		tile.damage = math.max(1, B._pct(a.damage, (-100 + INT(fx.clr_feathers))))
		tile.poise = 0
		tile.hit_status = LOAD((B.STATUS_DIR .. "burning.tres"))
		local zp = NEW("ProjectileData")
		zp.speed = 0
		zp.spawn_distance = 0
		zp.max_hits = 1
		zp.radius = INT(GET(fx, "clr_feather_radius", 70))
		zp.lifetime = 40
		tile.projectile = zp
		B._name_tile(tile, "trail", fx, source)
		a.trail_action = tile
	end
	if INT(GET(fx, "clr_carry", 0)) > 0 then
		a.clr_carry_percent = INT(fx.clr_carry)
		a.clr_carry_buff = LOAD((B.STATUS_DIR .. "carried_ward.tres"))
	end
	if GET(fx, "clr_angel", false) then
		a.clr_angel_buff = LOAD((B.STATUS_DIR .. "guardian_angel.tres"))
	end
	if (INT(GET(fx, "clr_seals", 0)) > 0) and (a.projectile ~= nil) then
		local seconds = INT(GET(fx, "clr_seals_seconds", 6))
		local z = DUP(a.projectile)
		z.speed = 0
		z.radius = INT(GET(fx, "clr_seals_radius", 240))
		z.lifetime = seconds * 60
		z.max_hits = seconds + 1
		z.hit_interval = 60
		z.pierce = false
		z.steer_speed = INT(GET(fx, "clr_seals_steer", 70))
		a.projectile = z
		a.zone_seconds = seconds
		a.hail_percent = INT(GET(fx, "clr_seals_percent", 100))
		a.hail_interval = math.max(1, DIV((seconds * 60), INT(fx.clr_seals)))
		a.hail_radius = INT(GET(fx, "clr_seals_pillar", 80))
	end
	if INT(GET(fx, "clr_verdict", 0)) > 0 then
		a.clr_verdict_percent = INT(fx.clr_verdict)
	end
	if (INT(GET(fx, "clr_absolve", 0)) > 0) and (a.hit_status ~= nil) then
		local b = DUP(a.hit_status)
		b.clr_absolve_percent = INT(fx.clr_absolve)
		a.hit_status = b
	end
	if GET(fx, "clr_wall", false) then
		a.clr_shot_wall = true
	end
	if (GET(fx, "clr_ward", false) and (a.projectile ~= nil)) and (a.projectile.speed == 0) then
		local z = DUP(a.projectile)
		z.pulse_buff = LOAD((B.STATUS_DIR .. "sanctuary_ward.tres"))
		z.pulse_who = 1
		a.projectile = z
	end
	if INT(GET(fx, "clr_life", 0)) > 0 then
		a.clr_life_seconds = INT(fx.clr_life)
	end
	if GET(fx, "clr_no_rise", false) then
		a.clr_rise_percent = 0
	end
	if GET(fx, "clr_gift", false) then
		a.clr_gift = true
	end
end
function B._clr_chain(a, fx)
	if (INT(GET(fx, "clr_seals", 0)) > 0) or (INT(GET(fx, "clr_verdict", 0)) > 0) then
		a.next_action = nil
	end
end
return B
