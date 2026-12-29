-- scen6: Lucia's lines. Many showers with a made-up speech system: every rule is checked on what was said.
math.randomseed(SEED or 7)
local ctx, ctx_until, mood, mood_sets, mood_clears = 0, 0, 0, 0, 0
local answer, delay, length = "asked", 0.3, 2.0
local said: { any } = {}
local hand_z, slow_ok = 1.2, true
N["AUDIO::_GET_PLAYING_SPEECH_CONTEXT"] = function() return if ctx ~= 0 and T >= ctx_until - length and T < ctx_until then ctx else 0 end
N["PED::_SET_PLAYER_FACIAL_MOOD"] = function(_, m, p) assert(p == 6) mood = m mood_sets += 1 end
N["PED::_CLEAR_PLAYER_FACIAL_MOOD"] = function() mood = 0 mood_clears += 1 end
local bones = N["PED::GET_PED_BONE_COORDS"]
N["PED::GET_PED_BONE_COORDS"] = function(p, b)
	if b == 0x34C53E77 or b == to_i32_check(0x8133DE19) then return bones(p, b) end
	return 0.1, 0.1, hand_z
end
local pending: { any } = {}
vise.events.emit = function(n, p)
	if n == "immersive_undress.bare" then return end
	assert(n == "immersive_showers.say")
	table.insert(said, { line = p.line, t = T, moment = "?" })
	if answer == "none" then return end
	table.insert(pending, { line = p.line, result = answer })
	if answer == "asked" then ctx = 1 ctx_until = T + delay + length end
end
local dt = 1 / 30
local function run(s: number, each: (() -> ())?)
	local to = T + s
	while T < to do
		T += dt
		for _, p in pending do handlers["immersive_showers.said"](p) end
		pending = {}
		if each then each() end
		tick_fn(dt)
		if ctx ~= 0 and T >= ctx_until - length + 0.1 and T < ctx_until then assert(mood ~= 0, "no expression while she speaks") end
	end
end
local ENTER = { ["B11C8A99:1"] = true, ["9A013044:3"] = true }
local EXIT = { ["B11C8A99:1"] = true, ["0BCA4A40:2"] = true, ["7171C2B2:2"] = true, ["3EA74E61:1"] = true, ["7A36F551:1"] = true }
local ONLY_EXIT = { ["7171C2B2:2"] = true, ["3EA74E61:1"] = true, ["7A36F551:1"] = true }
r3_at = {}
outfit = 0x1234
run(2)
local silent, entries, exits, during, seen, max_in_one = 0, 0, 0, 0, {}, 0
local SHOWERS = 150
for n = 1, SHOWERS do
	said = {}
	local long = if n % 3 == 0 then 120 elseif n % 3 == 1 then 40 else 3
	local begin = T
	outfit = 0xA714BF1A
	run(long, function() hand_z = if (T - begin) % 16 < 8 then 1.2 else 1.7 end)
	local fin = T
	outfit = 0x1234
	run(30)
	assert(mood == 0, "expression left on")
	local once, last = {}, -100
	local en, ex = 0, 0
	for _, s in said do
		assert(not once[s.line], "a line twice in one shower: " .. s.line)
		once[s.line] = true
		seen[s.line] = (seen[s.line] or 0) + 1
		assert(s.t - last >= 10.0 + delay + length - 0.1, "too soon after the last line")
		last = s.t
		if s.t - begin < 5.3 and s.t < fin then
			assert(ENTER[s.line], "not an entry line: " .. s.line) en += 1
		elseif s.t >= fin + 0.35 then
			assert(EXIT[s.line], "not an exit line: " .. s.line) ex += 1
			assert(long > 5, "exit line after a short shower")
			assert(s.t - fin < 5)
		else
			assert(not ONLY_EXIT[s.line] and s.line ~= "9A013044:3", "not a line for the shower: " .. s.line) during += 1
			assert(s.t - begin >= 9.9)
		end
	end
	assert(en <= 1 and ex <= 1, "more than one entry or exit line")
	entries += en exits += ex
	if #said == 0 then silent += 1 end
	max_in_one = math.max(max_in_one, #said)
end
local kinds_said = 0
for _ in seen do kinds_said += 1 end
print("showers", SHOWERS, "silent", silent, "entry", entries, "during", during, "exit", exits, "different lines", kinds_said, "most in one", max_in_one)
assert(silent > 0 and entries > 30 and entries < 120 and exits > 10 and during > 100 and max_in_one >= 4)
assert(kinds_said == 23, "some line is never said")
assert(mood_sets > 0)

-- the longest quiet without any chance is 20 s: with every chance taken, lines come 10 to 20 s apart (part changes included)
local roll = math.random
math.random = function(a) return if a then roll(a) else roll() * 0.49 end
said = {}
outfit = 0xA714BF1A
run(150)
outfit = 0x1234 run(30)
assert(#said >= 7, "fewer lines than expected: " .. #said)
for i = 2, #said - 1 do
	local gap = said[i].t - said[i - 1].t - delay - length
	assert(gap >= 9.9 and gap <= 20.4, "gap " .. gap)
end
-- came in without clothes: nothing about clothes
outfit = 0xE2C176D8 run(5)
for _ = 1, 40 do
	said = {}
	outfit = 0xA714BF1A run(6) outfit = 0xE2C176D8 run(24)
	for _, s in said do assert(s.line ~= "9A013044:3", "clothes line without clothes") end
end
outfit = 0x1234 run(5)
-- back under the water within 20 s = the same shower: no second entry line
said = {}
outfit = 0xA714BF1A run(4) outfit = 0x1234 run(15) outfit = 0xA714BF1A run(4)
local n_enter = 0
for _, s in said do if ENTER[s.line] then n_enter += 1 end end
assert(n_enter == 1, "entry lines: " .. n_enter)
outfit = 0x1234 run(30)
-- another voice is on already: she waits
said = {} ctx = 5 ctx_until = T + 8 length = 8 mood = 1
outfit = 0xA714BF1A run(5) assert(#said == 0, "spoke over another line") mood = 0 length = 2 ctx = 0
outfit = 0x1234 run(30)
-- a recording that is not there, then one that never starts, then a plugin that does not answer
answer = "no recording" said = {} outfit = 0xA714BF1A run(40) outfit = 0x1234 run(30)
assert(#said >= 2 and mood == 0, "one missing recording ended all lines")
answer = "none" said = {} outfit = 0xA714BF1A run(60) outfit = 0x1234 run(30)
assert(#said == 1, "asked again without a plugin")
local told = false
for _, l in logs do if l:find("does not answer") then told = true end end
assert(told and mood == 0)
math.random = roll
print("scen6: ALL CHECKS PASSED")
