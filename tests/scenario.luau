-- scenario: 0-1 s dry; 1-14 s washing outfit; right stick held 1.5-2.5 s; R3 at 3 s and 9 s;
-- first person 5-6 s; game camera steals view at 7 s; outfit off at 14 s.
local dt = 1 / 60
local seen_cine, seen_free_after = false, false
local fp_cam_during = false
local back_after_fp = false
while T < 16 do
	T += dt
	outfit = if T >= 1 and T < 14 then 0xA714BF1A else 0
	rx = if T > 1.5 and T < 2.5 then 1.0 else 0.0
	fp = T >= 5 and T < 6
	if math.abs(T - 7) < dt / 2 then rendering = false end
	tick_fn(dt)
	if fp and cam_exists and T > 5.1 then fp_cam_during = true end
	if T > 6.5 and T < 6.6 and cam_exists and rendering then back_after_fp = true end
end
for _, l in logs do print(l) end
print("worst metres outside stall:", max_out)
print("camera left while first person:", fp_cam_during, " back after first person:", back_after_fp)
print("camera exists at end:", cam_exists, " rendering at end:", rendering)
assert(max_out <= 0.0001, "camera went through a wall")
assert(not fp_cam_during, "camera stayed in first person")
assert(back_after_fp, "camera did not come back after first person")
assert(not cam_exists and not rendering, "camera not handed back")
print("ALL CHECKS PASSED")
