-- Fake VISE for better_shower.luau: a 1.6 m x 1.2 m shower stall around the ped, walls as planes.
local T = 0.0
local outfit = 0
local fp = false
local r3_at: { number } = { 3.0, 9.0 }
local rx = 0.0
local cam_exists = false
local rendering = false
local cam_pos = { 0, 0, 0 }
local max_out = 0.0 -- worst distance a camera got outside the stall
local logs: { string } = {}
local renders = 0
local ped = { 0.0, 0.0, 1.0 }
local WALL = { xmin = -0.8, xmax = 0.8, ymin = -0.6, ymax = 0.6, zmin = 0.0, zmax = 2.4 }
local last_hit: { number }? = nil

local function trace(sx, sy, sz, ex, ey, ez)
	-- first exit of the box along the segment
	local best = 2.0
	local function plane(a, b, lim)
		if b ~= a then
			local t = (lim - a) / (b - a)
			if t > 0 and t < best then best = t end
		end
	end
	plane(sx, ex, WALL.xmin) plane(sx, ex, WALL.xmax)
	plane(sy, ey, WALL.ymin) plane(sy, ey, WALL.ymax)
	plane(sz, ez, WALL.zmin) plane(sz, ez, WALL.zmax)
	if best <= 1.0 then
		return { sx + (ex - sx) * best, sy + (ey - sy) * best, sz + (ez - sz) * best }
	end
	return nil
end

local N = {}
N["DLC::GET_IS_LOADING_SCREEN_ACTIVE"] = function() return false end
N["STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS"] = function() return false end
N["ANIMSCENE::_IS_CUTSCENE_PLAYING"] = function() return false end
N["PLAYER::PLAYER_PED_ID"] = function() return "PED1" end
N["PLAYER::GET_PLAYER_INDEX"] = function() return 0 end
N["PLAYER::_GET_PLAYER_CHARACTER_HASH"] = function() return 0xD058819F end
N["PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH"] = function() return outfit end
N["ENTITY::DOES_ENTITY_EXIST"] = function() return true end
N["ENTITY::IS_ENTITY_DEAD"] = function() return false end
N["PED::IS_PED_IN_ANY_VEHICLE"] = function() return false end
N["PED::IS_PED_IN_COMBAT"] = function() return false end
N["PED::IS_PED_RAGDOLL"] = function() return false end
N["PED::IS_PED_FALLING"] = function() return false end
N["CAMERA::IS_SCREEN_FADED_OUT"] = function() return false end
N["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"] = function() return nil end
N["PAD::GET_CONTROL_NORMAL"] = function() return 0 end
N["PLAYER::IS_PLAYER_FREE_FOR_AMBIENT_TASK"] = function() return true end
N["PED::_GET_STAMINA_DEPLETION_MULTIPLIER"] = function() return 1 end
N["PED::_GET_STAMINA_RECHARGE_MULTIPLIER"] = function() return 1 end
N["AUDIO::_GET_PLAYING_SPEECH_CONTEXT"] = function() return 0 end
N["PED::IS_PED_SWIMMING"] = function() return false end
N["INTERIOR::GET_INTERIOR_FROM_ENTITY"] = function() return 77 end
N["PED::_GET_PED_WETNESS_AMOUNT"] = function() return 0 end
N["PED::_GET_PED_WETNESS_LEVEL"] = function() return 0 end
N["ENTITY::GET_ENTITY_SPEED"] = function() return 0 end
N["PED::IS_PED_USING_ANY_SCENARIO"] = function() return false end
N["TASK::IS_PED_ACTIVE_IN_SCENARIO"] = function() return false end
N["TASK::PED_HAS_USE_SCENARIO_TASK"] = function() return false end
N["TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION"] = function() return false end
N["CAMERA::IS_GAMEPLAY_CAM_RENDERING"] = function() return not rendering end
game_cam = { 0, -1.2, 1.4, 0 } -- where the game's own camera is, and its heading in radians
N["CAMERA::GET_FINAL_RENDERED_CAM_COORD"] = function() return game_cam[1], game_cam[2], game_cam[3] end
N["CAMERA::GET_FINAL_RENDERED_CAM_ROT"] = function() return 0, 0, game_cam[4] end
N["ENTITY::GET_ENTITY_MODEL"] = function() return "0x0000000000000001" end
N["CAMERA::IS_FIRST_PERSON_CAMERA_ACTIVE"] = function() return fp end
N["ENTITY::GET_ENTITY_HEADING"] = function() return math.rad(30) end
N["ENTITY::GET_ENTITY_COORDS"] = function() return ped[1], ped[2], ped[3] end
N["PED::GET_PED_BONE_COORDS"] = function(_, b)
	if b == 0x34C53E77 then return 0, 0, 1.65 end
	if b == to_i32_check(0x8133DE19) then return 0, 0, 1.0 end
	local s = math.sin(T * 2)
	return 0.25 * s, 0.1, 1.2 + 0.2 * s
end
N["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"] = function(sx, sy, sz, ex, ey, ez)
	last_hit = trace(sx, sy, sz, ex, ey, ez)
	return 5
end
N["SHAPETEST::GET_SHAPE_TEST_RESULT"] = function(_, hit, e, _, ent)
	if last_hit then
		buffer.writei32(hit, 0, 1)
		if hit_handle then buffer.writestring(ent, 0, hit_handle) end
		buffer.writef32(e, 0, last_hit[1]) buffer.writef32(e, 4, last_hit[2]) buffer.writef32(e, 8, last_hit[3])
	else
		buffer.writei32(hit, 0, 0)
	end
	return 2
end
N["CAMERA::_CAM_SET_VIEW_MODE_LOCKED"] = function() end
N["CAMERA::_CAM_SET_SCRIPTED_SCENE_MODE"] = function() end
N["CAMERA::CREATE_CAMERA"] = function() cam_exists = true return 9 end
N["CAMERA::DOES_CAM_EXIST"] = function() return cam_exists end
N["CAMERA::IS_CAM_RENDERING"] = function() return rendering end
N["CAMERA::SET_CAM_ACTIVE"] = function() end
N["CAMERA::DESTROY_CAM"] = function() cam_exists = false end
N["CAMERA::RENDER_SCRIPT_CAMS"] = function(on) rendering = on renders += 1 end
N["CAMERA::SET_CAM_COORD"] = function(_, x, y, z)
	cam_pos = { x, y, z }
	local out = math.max(x - WALL.xmax, WALL.xmin - x, y - WALL.ymax, WALL.ymin - y, z - WALL.zmax, WALL.zmin - z)
	if out > max_out then max_out = out end
end
N["CAMERA::POINT_CAM_AT_COORD"] = function() end
N["CAMERA::SET_CAM_FOV"] = function() end

function to_i32_check(v) return if v >= 0x80000000 then v - 0x100000000 else v end

local tick_fn, unload_fn
vise = {
	log = function(m) table.insert(logs, string.format("%5.2f %s", T, m)) end,
	native = {
		call = function(name, sig, ...)
			local f = N[name]
			if not f then error("no native " .. name) end
			return f(...)
		end,
		handle_valid = function(h) return h ~= nil and h ~= string.rep("\0", 16) end,
	},
	input = {
		pad_axis = function(a) return if a == "RX" then rx else 0 end,
		pad_just_pressed = function(b)
			if b == "CROSS" or b == "CIRCLE" or b == "SQUARE" or b == "TRIANGLE" then
				if button_now == b then button_now = nil return true end
				return false
			end
			if b ~= "R3" then error("unknown button " .. b) end
			for i, t in r3_at do
				if T >= t then table.remove(r3_at, i) return true end
			end
			return false
		end,
	},
	on_tick = function(f) tick_fn = f end,
	on_unload = function(f) unload_fn = f end,
}

-- Immersive Undress, there only in scen5
handlers, bares = {}, 0
vise.events = {
	on = function(n, f) handlers[n] = f end,
	emit = function(n)
		if n == "immersive_showers.say" then return end
		assert(n == "immersive_undress.bare") bares += 1
	end,
}
if WITH_UNDRESS then
	require = function(name)
		if name == "immersive_undress_clips" then
			return {
				shirt_off = { dict = "undress@shirt_off", clip = "shirt_off", seconds = 2.158, change = 0.93, normal = 0.568 },
				bra_on = { dict = "undress@bra_on", clip = "bra_on", seconds = 1.357, change = 0.98, normal = 0.617 },
			}
		end
		return { fast_animations = false }
	end
end
