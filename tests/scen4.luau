-- Put On Towel: Leave And Dress ends in one of the four towels; plain Leave, Jason and other outfits are left alone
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
T = 0
local function run(seconds, slot, wears)
	local to = T + seconds
	if slot then active = slot end
	if wears then on_ped = wears end
	while T < to do T += dt tick_fn(dt) end
end
local function towel()
	local n, t = 0, nil
	for _, p in on_ped do if TOWELS[p] then n += 1 t = p end end
	return n == 1 and not table.find(on_ped, SHIRT) and t or nil
end
run(1)
assert(texts[0xD0B32304] == "Put On Towel", "prompt text")
-- 1: at once
run(4, WASH, { HAIR })
assert(applies == 0, "nothing while she washes")
active, on_ped = OWN, { HAIR, SHIRT }
T += dt tick_fn(dt)
assert(#on_ped == 1 and not towel(), "bare on the very tick the game dresses her")
run(3.2) assert(not towel(), "not before the buff") run(1.2) assert(towel(), "towel")
-- 2: the game's clothes come late, twice
run(0.5) on_ped = { HAIR, SHIRT } run(0.4) assert(towel(), "late clothes 1")
table.insert(on_ped, SHIRT) run(0.4) assert(towel(), "clothes over the towel")
run(6) assert(applies == 4 and open == 0, "done, lists let go: " .. applies .. " " .. open)
-- 3: dressed later by hand: stays
run(2, SAVED, { HAIR, SHIRT }) assert(not towel() and applies == 4, "own clothes stay")
-- 4: another outfit chosen within the five seconds
run(4, WASH, { HAIR }) run(4.8, OWN, { HAIR, SHIRT }) assert(towel()) local a = applies
run(4, SAVED, { HAIR, SHIRT }) assert(applies == a and open == 0, "the chosen outfit stays")
-- 5: plain Leave
run(4, WASH, { HAIR }) run(3, ROBE) assert(applies == a and not towel(), "plain Leave: no towel")
run(1, OWN, { HAIR, SHIRT }) assert(applies == a and open <= 1)
-- 6: a towel that loads late
load_after = 7 run(4, WASH, { HAIR }) run(6, OWN, { HAIR, SHIRT }) assert(towel(), "late load") load_after = 0.5 run(4)
-- 7: something that always dresses her: given up
run(4, WASH, { HAIR }) a = applies
active = OWN for _ = 1, 1200 do T += dt on_ped = { HAIR, SHIRT } tick_fn(dt) end
assert(applies - a <= 17 and open == 0, "gives up")
-- 8: a cutscene in between is no leaving
run(4, WASH, { HAIR }) a = applies
N["ANIMSCENE::_IS_CUTSCENE_PLAYING"] = function() return true end run(1, OWN, { HAIR, SHIRT })
N["ANIMSCENE::_IS_CUTSCENE_PLAYING"] = function() return false end run(6)
assert(applies == a and open == 0, "cutscene")
-- 9: all four turn up
local seen, n = {}, 0
for _ = 1, 80 do
	run(2.2, WASH, { HAIR }) run(4.8, OWN, { HAIR, SHIRT }) local t = towel() assert(t)
	if not seen[t] then seen[t] = true n += 1 end
	run(5.2)
end
assert(n == 4, "four towels, saw " .. n)
-- 10: Jason keeps the game's prompt and clothes
who = JASON a = applies run(1, OWN, { HAIR, SHIRT })
assert(texts[0xD0B32304] == nil, "Jason's prompt")
run(4, WASH, { HAIR }) run(6, OWN, { HAIR, SHIRT })
assert(applies == a and table.find(on_ped, SHIRT), "Jason dresses")
for _, l in logs do if string.find(l, "warn:") or string.find(l, "error") then error(l) end end
for i = 1, #logs do if string.find(logs[i], "towel") and i < 40 then print(logs[i]) end end
print("TOWEL CHECKS PASSED")
