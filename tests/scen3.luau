-- plain Leave then later dressing; then Leave and dress
local dt = 1 / 60
local active = 0x11111111
local handles = { [0xE2C176D8] = 500 } -- bathrobe slot holds list 500
local released = {}
local swaps = 0
local function freed(h) return table.find(released, h) ~= nil end
local next_list = 900
outfit = nil
N["PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH"] = function() return active end
N["PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT"] = function(_, slot) return handles[slot] or -1 end
N["PERSCHAR::_SET_HANDLE_OF_PERSCHAR_OUTFIT"] = function(_, h, slot)
	assert(active ~= slot or h == 777, "slot changed while worn") handles[slot] = h swaps += 1 return true end
N["MISC::_REQUEST_OUTFIT_COLLECTION"] = function() next_list += 1 return next_list end
N["MISC::_COPY_PED_OUTFIT_TO_COLLECTION"] = function() return true end
N["MISC::_RELEASE_OUTFIT_COLLECTION"] = function(h) table.insert(released, h) end
local function run(to, slot_at)
	while T < to do T += dt active = slot_at(T) tick_fn(dt) end
end
T = 0
-- 1: dressed, wash 1..6 s, plain leave (robe) 6..10 s, wardrobe 10 s on
run(12, function(t) return if t < 1 then 0x11111111 elseif t < 6 then 0xA714BF1A elseif t < 10 then 0xE2C176D8 else 0x22222222 end)
print("robe slot after:", handles[0xE2C176D8], "released:", table.concat(released, ","))
assert(handles[0xE2C176D8] == 500 and freed(901), "robe not restored / ours not released")
-- 2: wash again 12..17, leave and dress back to 0x22222222
run(20, function(t) return if t < 17 then 0xA714BF1A else 0x22222222 end)
print("robe slot after leave-and-dress:", handles[0xE2C176D8], "released:", table.concat(released, ","))
assert(handles[0xE2C176D8] == 500 and swaps == 4)
-- 3: a second wash after plain Leave: prepared as well, the same bathrobe comes back
run(22, function() return 0xE2C176D8 end)
local before = swaps
run(27, function() return 0xA714BF1A end)
assert(swaps == before + 1, "second wash not prepared")
run(29, function() return 0xE2C176D8 end)
run(30, function() return 0x22222222 end)
assert(handles[0xE2C176D8] == 500 and not freed(500), "bathrobe")
for _, l in logs do if string.find(l, "bathrobe") then print(l) end end
print("ROBE CHECKS PASSED")
-- 4: a new bathrobe saved while swapped: it stays, old list released
run(31, function() return 0x22222222 end)
run(35, function() return 0xA714BF1A end) -- swap happens
handles[0xE2C176D8] = 777 -- Outfit Slots saves a new bathrobe
run(37, function() return 0x22222222 end)
assert(handles[0xE2C176D8] == 777 and freed(500), "new bathrobe lost")
print("NEW-ROBE CHECK PASSED")
