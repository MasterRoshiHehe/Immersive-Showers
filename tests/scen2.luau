-- bathtub: no washing outfit; in a scenario 1-8 s with wetness rising; 7 s the game steals the view
local dt = 1 / 60
local wet = 0.0
local busy = false
N["PED::IS_PED_USING_ANY_SCENARIO"] = function() return busy end
N["PED::_GET_PED_WETNESS_AMOUNT"] = function() return wet end
local retaken = false
while T < 10 do
	T += dt
	busy = T >= 1 and T < 8
	if busy then wet = math.min(1, wet + 0.01) end
	if math.abs(T - 4) < dt / 2 then rendering = false end
	tick_fn(dt)
	if T > 4.2 and T < 4.3 and rendering then retaken = true end
end
for _, l in logs do print(l) end
print("worst metres outside:", max_out, "retaken:", retaken, "end cam:", cam_exists)
assert(retaken and max_out <= 0.0001 and not cam_exists)
print("BATH CHECKS PASSED")
