-- The towel goes on with the clips of Immersive Undress, from the shower and from towels in reach
local dt = 1 / 60
local LUCIA, JASON = 0xD058819F, 0x072B3FF4
local WASH, ROBE, OWN, SAVED = 0xA714BF1A, 0xE2C176D8, 0x11111111, 0x22222222
local SHIRT, HAIR = "0x44e21c9000000007", "0x44e21c9000000009"
local TOWELS = { ["0x44e21c90affeb862"] = true, ["0x44e21c908198a85b"] = true, ["0x44e21c909ffb4e19"] = true, ["0x44e21c902d540ef6"] = true }
local who, active, on_ped = LUCIA, OWN, { HAIR, SHIRT }
local lists, open, next_list, applies, load_after, asked = {}, 0, 900, 0, 0.5, {}
local texts = {}
vise.gameui = {
	text_override = function(h, t) texts[h] = t return true end,
	text_clear = function(h) texts[h] = nil return true end,
}
N["PLAYER::_GET_PLAYER_CHARACTER_HASH"] = function() return who end
N["PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH"] = function() return active end
local robe_list = 500
N["PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT"] = function() return robe_list end
N["PERSCHAR::_SET_HANDLE_OF_PERSCHAR_OUTFIT"] = function(_, h) robe_list = h return true end
N["MISC::_REQUEST_OUTFIT_COLLECTION"] = function() next_list += 1 open += 1 lists[next_list] = {} return next_list end
N["MISC::_RELEASE_OUTFIT_COLLECTION"] = function(h) if h ~= 500 then assert(lists[h], "released twice") lists[h] = nil open -= 1 end end
N["MISC::_COPY_PED_OUTFIT_TO_COLLECTION"] = function(_, l) lists[l] = table.clone(on_ped) return true end
N["MISC::_INSERT_OUTFIT_COLLECTION_ITEM"] = function(l, p) table.insert(lists[l], p) return true end
N["VISE::_LOAD_OUTFIT_COLLECTION"] = function(l) asked[l] = T return true end
N["VISE::_GET_OUTFIT_COLLECTION_ITEM"] = function(l, i) return lists[l][i + 1] or "0x0000000000000000" end
N["MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION"] = function(l) return "L" .. l end
N["MISC::_HAS_OUTFIT_REQUEST_LOADED"] = function(h) return T - asked[tonumber(string.sub(h, 2))] >= load_after end
N["MISC::_GET_KIT_CATEGORY"] = function(i) return if i == 7 then 0xB7174333 else 0x12345678 end
N["INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED"] = function(_, look) applies += 1 on_ped = table.clone(lists[tonumber(string.sub(look, 2))]) return true end

-- clips on a clock of their own
local playing, plays, stops, starts_ok, scenario = nil, {}, 0, true, false
local SECONDS = { towel_on = 2.158, bra_on = 1.357 }
vise.joaat = function(s) return s end
vise.anim = {
	dict_exists = function(d) return d == "showers@towel_on" or d == "undress@bra_on" end,
	request_dict = function() end,
	play = function(_, d, c, o)
		assert(o.secondary_flags == 1 and o.filter == "upperbody_filter" and not o.upper_body, "walkable")
		assert(o.rate >= 0.05, "VISE has no backwards")
		table.insert(plays, c)
		if starts_ok then playing = { d = d, c = c, t0 = T, rate = o.rate } end
	end,
	is_playing = function(_, d, c) return playing ~= nil and playing.d == d and playing.c == c and (T - playing.t0) * playing.rate < SECONDS[c] end,
	stop = function() stops += 1 playing = nil end,
}
N["ENTITY::GET_ENTITY_ANIM_CURRENT_TIME"] = function(_, _, c) return (T - playing.t0) * playing.rate / SECONDS[c] end
N["PED::IS_PED_USING_ANY_SCENARIO"] = function() return scenario end
local label, deleted, shown, press = nil, 0, false, false
vise.gameui.text_set = function(_, t) label = t return true end
N["HUD::_UI_PROMPT_REGISTER_BEGIN"] = function() assert(not shown, "two prompts") shown = true return 7 end
N["HUD::_UI_PROMPT_DELETE"] = function(i) assert(i == 7 and shown) shown = false deleted += 1 end
N["HUD::_UI_PROMPT_IS_JUST_PRESSED"] = function() local p = press press = false return p end
for _, n in { "_UI_PROMPT_SET_TYPE", "_UI_PROMPT_SET_CONTROL_ACTION", "_UI_PROMPT_SET_STANDARD_MODE", "UI_PROMPT_SET_TEXT",
	"_UI_PROMPT_SET_ATTRIBUTE", "_UI_PROMPT_SET_VISIBLE", "_UI_PROMPT_SET_ENABLED", "_UI_PROMPT_END_REGISTRATION" } do
	N["HUD::" .. n] = function() end
end
local interior, rack = 77, nil
N["INTERIOR::GET_INTERIOR_FROM_ENTITY"] = function() return interior end
N["ENTITY::IS_ENTITY_VISIBLE"] = function() return true end
N["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"] = function(_, _, _, r, m) return if rack and m == "0x20adf4997f9dc044" then "RACK" else nil end
N["ENTITY::GET_ENTITY_COORDS"] = function(h) if h == "RACK" then return rack[1], rack[2], rack[3] end return ped[1], ped[2], ped[3] end
T = 0
local function run(seconds, slot, wears)
	local to = T + seconds
	if slot then active = slot end
	if wears then on_ped = wears end
	while T < to do T += dt tick_fn(dt) end
end
local function towel()
	local n = 0
	for _, p in on_ped do if TOWELS[p] then n += 1 end end
	return n == 1 and not table.find(on_ped, SHIRT)
end
local function has(p) return table.find(on_ped, p) ~= nil end
local function until_towel(most) local t = T while not towel() and T - t < most do T += dt tick_fn(dt) end return T - t end
run(1)
-- 1: from the shower: bare on the first tick, waits for the shower to let her go, clip, towel at its moment, bra clip
run(4, WASH, { HAIR }) scenario = true
active, on_ped = OWN, { HAIR, SHIRT }
T += dt tick_fn(dt)
assert(not has(SHIRT) and not towel(), "bare at once")
run(1) assert(#plays == 0 and not towel(), "waits")
on_ped = { HAIR, SHIRT } run(0.4) assert(not has(SHIRT), "bare again")
scenario = false
-- the game walks her a few steps, then the buff: nothing before that is over
N["ENTITY::GET_ENTITY_SPEED"] = function() return 1.2 end
run(3) assert(#plays == 0 and not towel(), "walked by the game")
N["ENTITY::GET_ENTITY_SPEED"] = function() return 0 end
run(3.3) assert(#plays == 0 and not towel(), "the buff")
-- the player's own steps don't hold it up
N["ENTITY::GET_ENTITY_SPEED"] = function() return 1.2 end N["PAD::GET_CONTROL_NORMAL"] = function() return 0.8 end
local s = 3.3 + until_towel(9)
N["ENTITY::GET_ENTITY_SPEED"] = function() return 0 end N["PAD::GET_CONTROL_NORMAL"] = function() return 0 end
print(string.format("towel after %.2f s", s))
assert(math.abs(s - (3.5 + 1.228 / 0.568)) < 0.1 and #plays == 1, "at the hands' moment: " .. s)
local b = bares assert(b > 60)
run(5) assert(plays[2] == "bra_on" and #plays == 2 and towel() and bares == b, "bra clip, then nothing more") run(6)
assert(open == 0, "lists let go") assert(applies == 3, applies)
-- 2: the clip does not start: the towel is on all the same
starts_ok = false run(4, WASH, { HAIR }) active, on_ped = OWN, { HAIR, SHIRT }
assert(until_towel(9) < 7) run(9) assert(towel() and open == 0) starts_ok = true
-- 3: never free: towel without
run(4, WASH, { HAIR }) scenario = true active, on_ped = OWN, { HAIR, SHIRT } plays = {}
s = until_towel(30) assert(s > 24.5 and s < 25.5 and #plays == 0, s) scenario = false run(6)
-- 4: something dresses her on every tick: gives up being bare, ends within its tries
run(4, WASH, { HAIR }) active = OWN local a = applies
for _ = 1, 900 do T += dt on_ped = { HAIR, SHIRT } tick_fn(dt) end
assert(applies - a <= 17 and open == 0, applies - a)
-- 5: into a car half way
run(4, WASH, { HAIR }) active, on_ped = OWN, { HAIR, SHIRT } run(5) assert(not towel() and playing)
N["PED::IS_PED_IN_ANY_VEHICLE"] = function() return true end run(0.1) assert(towel() and playing == nil, "car")
N["PED::IS_PED_IN_ANY_VEHICLE"] = function() return false end run(6) assert(open == 0)
-- 6: another outfit half way
run(4, WASH, { HAIR }) active, on_ped = OWN, { HAIR, SHIRT } run(5) assert(not towel() and playing)
run(3, SAVED, { HAIR, SHIRT }) assert(has(SHIRT) and playing == nil and open == 0, "chosen outfit stays")
-- 7: a cutscene half way
run(4, WASH, { HAIR }) active, on_ped = OWN, { HAIR, SHIRT } run(5) assert(playing)
N["ANIMSCENE::_IS_CUTSCENE_PLAYING"] = function() return true end run(1)
N["ANIMSCENE::_IS_CUTSCENE_PLAYING"] = function() return false end run(5) assert(not towel() and open == 0 and playing == nil, "cutscene")
-- 8: taken off in the wheel right after: stays off
run(4, WASH, { HAIR }) active, on_ped = OWN, { HAIR, SHIRT } until_towel(9) run(3)
handlers["immersive_undress.prompts"]({ busy = true }) run(0.5) on_ped = { HAIR } run(1)
handlers["immersive_undress.prompts"]({ busy = false }) a = applies run(8) assert(not towel() and applies == a and open == 0, "taken off")
-- 9: racks. Dressed: no prompt. Nude: prompt, press, animation, towel
rack = { 0.5, 0.5, 1.4 } on_ped = { HAIR, SHIRT } run(4) assert(not shown, "dressed")
on_ped = { HAIR } plays = {} run(3) assert(shown and label == "Put On Towel", "prompt")
ped[1] = 3 run(0.2) assert(not shown, "out of reach") ped[1] = 0 run(3) assert(shown)
handlers["immersive_undress.focus"]({ on = true }) run(0.1) assert(not shown, "wheel") handlers["immersive_undress.focus"]({ on = false }) run(3)
interior = 0 run(3) assert(not shown, "outdoors") ped[1], ped[2] = -1001, 1070 rack = { -1001, 1070.5, 1.4 } run(3) assert(shown, "Homestead home")
press = true a = applies s = until_towel(9) assert(math.abs(s - 1.228 / 0.568) < 0.2, s) assert(not shown)
run(5) assert(#plays == 2 and applies == a + 1 and open == 0, "once") run(4) assert(not shown, "no second towel")
on_ped = { HAIR, SHIRT } run(6) assert(applies == a + 1 and has(SHIRT), "dressing later stays")
rack[3] = 4 on_ped = { HAIR } run(3) assert(not shown, "a floor up") rack[3] = 1
run(3) assert(shown) who = JASON run(0.5) assert(not shown, "Jason") who = LUCIA run(3) assert(shown)
unload_fn("reload") assert(not shown and open == 0, "unload")
for _, l in logs do if string.find(l, "warn:") or string.find(l, "error") then error(l) end end
print("ANIMATION AND RACK CHECKS PASSED")
