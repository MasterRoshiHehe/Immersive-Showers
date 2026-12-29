-- better_shower.luau  (Immersive Showers 0.3.0)
-- While Lucia washes (shower, bathtub or any other washing spot), the game's camera locked
-- behind her is replaced by one of two cameras:
--   Free:      the right stick turns the camera around her.
--   Cinematic: slow camera shots that follow where her hands are.
-- R3 (right stick pressed in) switches between them. Both keep out of walls.
-- When first person is on (NativeFirstPerson or the game's own), this camera steps aside and
-- comes back when third person returns.
-- Plain "Leave" (not "Leave and dress"): she leaves without clothes and nothing is seen being put on. While she
-- washes, the game's bathrobe outfit slot gets her washing look (what she wears then: no clothes), so plain Leave,
-- which puts the bathrobe slot on, has nothing to show. The real bathrobe goes back into the slot as soon as she
-- wears another slot.
-- "Leave And Dress" is "Put On Towel" for Lucia: she leaves in one of her four bath towels, picked at random.
-- Apart from that, only the camera is touched.
--
-- Natives and signatures as used by other VISE scripts for Leonida 1.0.2.1 (shower_cam_unlock,
-- agiis_euphoria). Bone ids are joaat hashes of the bone names.

-- ============================================================================
-- Settings
-- ============================================================================
local S = {
	start_mode = "free", -- "free" or "cinematic": the camera a wash starts with
	switch_buttons = { "R3", "RS" }, -- VISE pad names for the right stick press (both spellings tried)
	free_distance = 1.40, -- metres from her chest
	free_fov = 50.0,
	free_yaw_speed = 140.0, -- degrees per second at full stick
	free_pitch_speed = 95.0,
	pitch_min = -60.0,
	pitch_max = 70.0,
	stick_deadzone = 0.12,
	cine_fov = 40.0,
	cine_shot_seconds = 7.0,
	cine_drift = 4.0, -- degrees per second each shot slowly circles
	cine_hand_share = 0.65, -- how much the aim follows the hands (rest is her chest)
	cine_follow = 3.0, -- how fast the aim catches up with the hands (per second)
	wall_padding = 0.14, -- metres kept free between camera and wall
	wall_min = 0.30, -- never closer to her chest than this
	wall_reextend = 2.8, -- metres per second back out once the wall is gone
}

local SHOWER_OUTFIT = 0xA714BF1A -- the game's washing outfit slot (Lucia and Jason)
local PERSCHAR_LUCIA = 0xD058819F
local PERSCHAR_JASON = 0x072B3FF4
local CAM_HASH = 0x019286A9 -- DEFAULT_SCRIPTED_CAMERA
local BONE_HEAD = 0x34C53E77
local BONE_PELVIS = 0x8133DE19
local BONE_L_HAND = 0xA49BBD43
local BONE_R_HAND = 0xB35ABA83
local NULL_U64 = "0x0000000000000000"
local ROBE_OUTFIT = 0xE2C176D8 -- the wardrobe's Bathrobe row slot (catalog_shop_sp), what plain Leave puts on
local ROBE_AFTER = 1.5 -- seconds in the washing outfit before her look is taken (the game undresses her first)
local LEAVE_AND_DRESS = 0xD0B32304 -- the game's text of that prompt
local TOWEL_TEXT = "Put On Towel"
local BASE_VARIANT = "0x44e21c90"
local TOWELS = { "affeb862", "8198a85b", "9ffb4e19", "2d540ef6" } -- Lucia's Bath Towels in the wardrobe
local TOWEL_WATCH = 5.0 -- seconds after leaving in which the game's own clothes are swapped for the towel again
local TOWEL_SETTLE = 1.5 -- the game may go through more than one outfit slot while it dresses her
local TOWEL_CHECK = 0.25
local TOWEL_TRIES = 8
-- Kinds of clothes that mean the game (or another mod) dressed her over the towel. No underwear, no jewelry.
local CLOTHES: { [number]: boolean } = {}
for _, kind in {
	0xB7174333, 0x3F50F104, 0x1B3E549C, 0x70D4BE6A, 0xB82D0DBA, 0xAC641C9A, 0x690FFEE0, 0x96B79275, 0xE067789F,
	0xAC82AD6B, 0xA2926F9B, 0x80247D56, 0xA90AE93C, 0xBCFEAD6C, 0xF2A85059, 0xE06D30CE, 0x485EE834, 0x1F46FAEE,
	0x1D4C528A, 0x917311A8, 0xA0E3AB7F, 0xD7C6BADD, 0x777EC6EF, 0x7B420F92,
} do
	CLOTHES[kind] = true
end
local RAY_FLAGS = 17 -- map collision (1) + objects (16)
local RAY_OPTIONS = 4 -- ignore things without collision

-- Washing, read the same way at every spot: she gets wetter while standing still in an
-- interaction indoors, or she wears the game's washing outfit.
local WET_MIN = 0.08
local WET_RISE = 0.005
local STILL_SPEED = 0.35
local LEAVE_SPEED = 0.85
local END_GRACE = 0.6 -- seconds without washing signs before the camera hands back
local FP_RETURN_DELAY = 0.25

-- Cinematic shots: yaw from her facing (0 = in front), pitch, distance.
local SHOTS = {
	{ yaw = 35, pitch = 8, dist = 1.30 },
	{ yaw = -35, pitch = 8, dist = 1.30 },
	{ yaw = 90, pitch = 2, dist = 1.15 },
	{ yaw = -90, pitch = 2, dist = 1.15 },
	{ yaw = 15, pitch = 30, dist = 1.10 },
	{ yaw = 150, pitch = 12, dist = 1.40 },
	{ yaw = -150, pitch = 12, dist = 1.40 },
	{ yaw = 60, pitch = -12, dist = 1.20 },
}

-- ============================================================================
-- State
-- ============================================================================
local clock = 0.0
local next_warn = 0.0
local cam: number? = nil
local mode = S.start_mode
local washing = false
local wash_until = 0.0
local last_wet = 0.0
local fp_aside = false
local fp_off_since = 0.0
local last_fp: boolean? = nil
local next_reassert = 0.0
local next_try = 0.0
local robe = { who = 0, old = nil :: number?, ours = -1, since = 0.0, before = 0 }
local towel = {
	list = nil :: number?, -- her washing look with a towel
	piece = "",
	look = nil :: any,
	loaded = false,
	washed = 0.0, -- seconds in the washing outfit
	tried = false, -- made (or given up) for this wash
	left = nil :: number?, -- seconds since she left the wash to put it on
	next_check = 0.0,
	tries = 0,
}
local last_slot = 0 -- Lucia's outfit slot on the last tick, 0 = not known
local text_for: boolean? = nil -- whether the prompt has our text now
local next_text = 0.0
local yaw, pitch = 0.0, 10.0
local eff_dist = S.free_distance
local shot = 1
local shot_ends = 0.0
local shot_drift = 0.0
local aim_x, aim_y, aim_z = 0.0, 0.0, 0.0
local aim_ready = false

local hit_buf = buffer.create(4)
local end_buf = buffer.create(16)
local norm_buf = buffer.create(16)
local ent_buf = buffer.create(16)

local function log(msg: string)
	vise.log("better_shower: " .. msg)
end

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function clamp(v: number, lo: number, hi: number): number
	return if v < lo then lo elseif v > hi then hi else v
end

local function call(name: string, sig: string, ...: any): (boolean, any, any, any)
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if not ok then
		if clock >= next_warn then
			next_warn = clock + 10.0
			log("warn: " .. name .. ": " .. tostring(a))
		end
		return false, nil, nil, nil
	end
	return true, a, b, c
end

local function yes(name: string, sig: string, ...: any): boolean
	local ok, v = call(name, sig, ...)
	return ok and v == true
end

local function to_i32(v: number): number
	return if v >= 0x80000000 then v - 0x100000000 else v
end

local function bone(ped: string, id: number): (boolean, number, number, number)
	local ok, x, y, z = call("PED::GET_PED_BONE_COORDS", "h,i32,v3->v3", ped, to_i32(id), 0.0, 0.0, 0.0)
	if ok and finite(x) and finite(y) and finite(z) and (x ~= 0 or y ~= 0) then
		return true, x, y, z
	end
	return false, 0, 0, 0
end

local function stick(axis: string): number
	local ok, v = pcall(vise.input.pad_axis, axis)
	if not ok or not finite(v) or math.abs(v) < S.stick_deadzone then
		return 0.0
	end
	return clamp(v, -1.0, 1.0)
end

local function switch_pressed(): boolean
	for _, name in S.switch_buttons do
		local ok, v = pcall(vise.input.pad_just_pressed, name)
		if ok and v == true then
			return true
		end
	end
	return false
end

local function first_person(): boolean
	return yes("CAMERA::IS_FIRST_PERSON_CAMERA_ACTIVE", "b,b,b->b", false, false, false)
		or yes("CAMERA::IS_FIRST_PERSON_CAMERA_ACTIVE", "b,b,b->b", true, true, true)
end

-- ============================================================================
-- Walls: distance the camera can go from (tx,ty,tz) along dir before a wall, minus padding
-- ============================================================================
local function ray(ped: string, sx, sy, sz, ex, ey, ez, dx, dy, dz): number?
	local ok, h = call(
		"SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
		"v3,v3,i32,h,i32->i32",
		sx, sy, sz, ex, ey, ez, RAY_FLAGS, ped, RAY_OPTIONS
	)
	if not ok or not finite(h) or h <= 0 then
		return nil
	end
	buffer.writei32(hit_buf, 0, 0)
	local ok2, status = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->i32",
		math.floor(h), hit_buf, end_buf, norm_buf, ent_buf, false)
	if not ok2 or status ~= 2 or buffer.readi32(hit_buf, 0) == 0 then
		return nil
	end
	local hx, hy, hz = buffer.readf32(end_buf, 0), buffer.readf32(end_buf, 4), buffer.readf32(end_buf, 8)
	local along = (hx - sx) * dx + (hy - sy) * dy + (hz - sz) * dz
	if not finite(along) or along <= 0.05 then
		return nil
	end
	return along
end

-- Centre ray plus four rays at the corners of the lens, so corners of a small bathroom don't clip.
local function clear_distance(ped: string, tx, ty, tz, dx, dy, dz, want: number, rays: number): number
	local len = want + S.wall_padding
	local ex, ey, ez = tx + dx * len, ty + dy * len, tz + dz * len
	local best: number? = ray(ped, tx, ty, tz, ex, ey, ez, dx, dy, dz)
	if rays > 1 then
		local hl = math.sqrt(dx * dx + dy * dy)
		local rx, ry = if hl > 0.001 then dy / hl else 1.0, if hl > 0.001 then -dx / hl else 0.0
		local w = 0.08
		local offs = { { rx * w, ry * w, 0 }, { -rx * w, -ry * w, 0 }, { 0, 0, w }, { 0, 0, -w } }
		for _, o in offs do
			local d = ray(ped, tx, ty, tz, ex + o[1], ey + o[2], ez + o[3], dx, dy, dz)
			if d ~= nil and (best == nil or d < best) then
				best = d
			end
		end
	end
	if best == nil then
		return want
	end
	return clamp(best - S.wall_padding, S.wall_min, want)
end

local function direction(yaw_deg: number, pitch_deg: number): (number, number, number)
	local y, p = math.rad(yaw_deg), math.rad(pitch_deg)
	return -math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p)
end

-- ============================================================================
-- Camera
-- ============================================================================
local function drop_camera(ease: boolean)
	if cam == nil then
		return
	end
	local c = cam
	cam = nil
	call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, ease, if ease then 250 else 0, true, false, 0)
	if yes("CAMERA::DOES_CAM_EXIST", "i32->b", c) then
		call("CAMERA::SET_CAM_ACTIVE", "i32,b->", c, false)
		call("CAMERA::DESTROY_CAM", "i32,b->", c, false)
	end
end

local function heading_deg(ped: string): number
	local ok, h = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
	return if ok and finite(h) then math.deg(h) else 0.0 -- radians in 1.0.2.1
end

local function chest(ped: string): (number, number, number)
	local okh, hx, hy, hz = bone(ped, BONE_HEAD)
	local okp, px, py, pz = bone(ped, BONE_PELVIS)
	if okh and okp then
		return px + (hx - px) * 0.6, py + (hy - py) * 0.6, pz + (hz - pz) * 0.6
	end
	local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if ok and finite(x) then
		return x, y, z + 0.30
	end
	return 0, 0, 0
end

local function hands(ped: string, cx, cy, cz): (number, number, number)
	local okl, lx, ly, lz = bone(ped, BONE_L_HAND)
	local okr, rx, ry, rz = bone(ped, BONE_R_HAND)
	if okl and okr then
		return (lx + rx) * 0.5, (ly + ry) * 0.5, (lz + rz) * 0.5
	elseif okl then
		return lx, ly, lz
	elseif okr then
		return rx, ry, rz
	end
	return cx, cy, cz
end

local function pick_shot(ped: string, face: number, cx, cy, cz)
	local best, best_score = shot, -1.0
	for i, s in SHOTS do
		if i ~= shot then
			local dx, dy, dz = direction(face + s.yaw, s.pitch)
			local score = clear_distance(ped, cx, cy, cz, dx, dy, dz, s.dist, 1) / s.dist
			score += math.random() * 0.2 -- some variety between shots that fit equally well
			if score > best_score then
				best, best_score = i, score
			end
		end
	end
	shot = best
	shot_ends = clock + S.cine_shot_seconds
	shot_drift = 0.0
	eff_dist = 0.0 -- new shot: start at the wall-checked distance, no slide out
end

local function place(ped: string, tx, ty, tz, dx, dy, dz, want: number, ax, ay, az, fov: number, dt: number)
	local clear = clear_distance(ped, tx, ty, tz, dx, dy, dz, want, 5)
	if clear <= eff_dist or eff_dist <= 0.0 then
		eff_dist = clear -- pull in at once: not one frame inside a wall
	else
		eff_dist = math.min(clear, eff_dist + S.wall_reextend * dt)
	end
	local c = cam :: number
	call("CAMERA::SET_CAM_COORD", "i32,v3,b->", c, tx + dx * eff_dist, ty + dy * eff_dist, tz + dz * eff_dist, false)
	call("CAMERA::POINT_CAM_AT_COORD", "i32,v3->", c, ax, ay, az)
	call("CAMERA::SET_CAM_FOV", "i32,f32->", c, fov)
end

local function update_camera(ped: string, dt: number, first: boolean)
	local cx, cy, cz = chest(ped)
	local face = heading_deg(ped)
	if first then
		yaw, pitch = face + 180.0, 10.0 -- starts where the game's camera was: behind her
		aim_ready = false
		eff_dist = 0.0
		if mode == "cinematic" then
			pick_shot(ped, face, cx, cy, cz)
		end
	end
	if switch_pressed() then
		if mode == "free" then
			mode = "cinematic"
			pick_shot(ped, face, cx, cy, cz)
		else
			mode = "free"
			local s = SHOTS[shot]
			yaw, pitch = face + s.yaw + shot_drift, clamp(s.pitch, S.pitch_min, S.pitch_max)
		end
		log("camera: " .. mode)
	end

	if mode == "free" then
		yaw = (yaw - stick("RX") * S.free_yaw_speed * dt) % 360.0
		pitch = clamp(pitch - stick("RY") * S.free_pitch_speed * dt, S.pitch_min, S.pitch_max)
		local dx, dy, dz = direction(yaw, pitch)
		place(ped, cx, cy, cz, dx, dy, dz, S.free_distance, cx, cy, cz, S.free_fov, dt)
	else
		local hx, hy, hz = hands(ped, cx, cy, cz)
		local k = S.cine_hand_share
		local tx, ty, tz = cx + (hx - cx) * k, cy + (hy - cy) * k, cz + (hz - cz) * k
		if not aim_ready then
			aim_x, aim_y, aim_z, aim_ready = tx, ty, tz, true
		else
			local a = 1.0 - math.exp(-S.cine_follow * dt)
			aim_x += (tx - aim_x) * a
			aim_y += (ty - aim_y) * a
			aim_z += (tz - aim_z) * a
		end
		if clock >= shot_ends then
			pick_shot(ped, face, cx, cy, cz)
		end
		shot_drift += S.cine_drift * dt
		local s = SHOTS[shot]
		local dx, dy, dz = direction(face + s.yaw + shot_drift, s.pitch)
		place(ped, cx, cy, cz, dx, dy, dz, s.dist, aim_x, aim_y, aim_z, S.cine_fov, dt)
	end
end

local function take_camera(ped: string): boolean
	call("CAMERA::_CAM_SET_VIEW_MODE_LOCKED", "b->", false)
	call("CAMERA::_CAM_SET_SCRIPTED_SCENE_MODE", "b->", false)
	local ok, c = call("CAMERA::CREATE_CAMERA", "u32,b->i32", CAM_HASH, false)
	if not ok or not finite(c) or c <= 0 then
		log("could not make a camera")
		return false
	end
	cam = math.floor(c)
	update_camera(ped, 0.0, true)
	call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
	call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, true, 220, true, false, 0)
	next_reassert = clock + 0.1
	return true
end

-- The game's washing camera keeps trying to come back: take the view again if it did.
local function keep_camera()
	if clock < next_reassert or cam == nil then
		return
	end
	next_reassert = clock + 0.1
	if not yes("CAMERA::DOES_CAM_EXIST", "i32->b", cam) then
		cam = nil
		return
	end
	if not yes("CAMERA::IS_CAM_RENDERING", "i32->b", cam) then
		call("CAMERA::_CAM_SET_VIEW_MODE_LOCKED", "b->", false)
		call("CAMERA::_CAM_SET_SCRIPTED_SCENE_MODE", "b->", false)
		call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
		call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
	end
end

local function stop(reason: string, natives: boolean)
	if reason ~= "busy" and reason ~= "done washing" then
		last_slot = 0 -- what she wears afterwards was not chosen at the shower
		if towel.list ~= nil then
			if natives then
				call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", towel.list)
			end
			towel.list, towel.look, towel.loaded, towel.left = nil, nil, false, nil
		end
	end
	if washing or cam ~= nil then
		log("handed back (" .. reason .. ")")
	end
	if natives then
		drop_camera(true)
	else
		cam = nil
	end
	washing = false
	fp_aside = false
	mode = S.start_mode
end

-- ============================================================================
-- Washing check
-- ============================================================================
local function washing_now(ped: string): (boolean, string)
	local ok_i, idx = call("PLAYER::GET_PLAYER_INDEX", "->i32")
	if ok_i and finite(idx) then
		local ok_w, who = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", idx)
		if ok_w and (who == PERSCHAR_LUCIA or who == PERSCHAR_JASON) then
			local ok_o, outfit = call("PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,b->u32", who, false)
			if ok_o and outfit == SHOWER_OUTFIT then
				return true, "washing outfit"
			end
		end
	end
	local ok_in, interior = call("INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", ped)
	if not ok_in or not finite(interior) or interior == 0 then
		return false, "outdoors"
	end
	local _, wa = call("PED::_GET_PED_WETNESS_AMOUNT", "h->f32", ped)
	local _, wl = call("PED::_GET_PED_WETNESS_LEVEL", "h->f32", ped)
	local wet = math.max(if finite(wa) then wa else 0.0, if finite(wl) then wl else 0.0)
	local rising = wet - last_wet >= WET_RISE
	last_wet = wet
	local _, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", ped)
	local still = finite(speed) and speed <= STILL_SPEED
	local busy = yes("PED::IS_PED_USING_ANY_SCENARIO", "h,b->b", ped, true)
		or yes("TASK::IS_PED_ACTIVE_IN_SCENARIO", "h,b->b", ped, false)
		or yes("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", ped)
		or yes("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h,b->b", ped, false)
	local game_cam_locked = cam == nil and not yes("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b")
	if wet >= WET_MIN and still and (busy or game_cam_locked) and (rising or busy) then
		return true, if busy then "wet in an interaction" else "getting wet, camera locked"
	end
	return false, "dry or moving"
end

-- ============================================================================
-- Put On Towel (the game's Leave And Dress)
-- ============================================================================
local function towel_drop()
	if towel.list ~= nil then
		call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", towel.list)
	end
	towel.list, towel.look, towel.loaded, towel.left = nil, nil, false, nil
end

-- The prompt's text. Only Lucia has these towels, so Jason keeps the game's own.
local function towel_text(on: boolean)
	if on == text_for or clock < next_text then
		return
	end
	local ok, done, why = pcall(function(): (any, any)
		local ui = (vise :: any).gameui
		if on then
			return ui.text_override(LEAVE_AND_DRESS, TOWEL_TEXT)
		end
		return ui.text_clear(LEAVE_AND_DRESS)
	end)
	if ok and (done ~= false or not on) then
		text_for = on
	else
		next_text = clock + 5.0
		log("prompt text not set yet: " .. tostring(if ok then why else done))
	end
end

-- While she washes: her washing look with a towel, loaded ahead so that it is there when she leaves.
local function towel_prepare(ped: string)
	towel.tried = true
	local ok, list = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if not ok or not finite(list) or list % 65536 == 65535 then
		log("no list for the towel")
		return
	end
	towel.list = list
	towel.piece = BASE_VARIANT .. TOWELS[math.random(#TOWELS)]
	if not (yes("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, list)
		and yes("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", list, towel.piece)
		and yes("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", list))
	then
		log("the game did not take towel " .. towel.piece)
		towel_drop()
	end
end

local function towel_load()
	if towel.list == nil or towel.loaded then
		return
	end
	if towel.look == nil then
		local _, look = call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", towel.list)
		towel.look = look
	end
	towel.loaded = towel.look ~= nil and yes("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", towel.look)
end

-- Whether she wears the towel and nothing over it. nil: could not be read.
local function towel_worn(ped: string): boolean?
	local ok, list = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if not ok or not finite(list) or list % 65536 == 65535 then
		return nil
	end
	local has, clothes, read = false, false, 0
	if yes("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, list) then
		for i = 0, 255 do
			local ok_p, piece = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", list, i)
			if not ok_p or type(piece) ~= "string" then
				read = 0
				break
			end
			if piece == NULL_U64 then
				break
			end
			read += 1
			local item = string.lower(string.sub(piece, -8))
			if item == string.sub(towel.piece, -8) then
				has = true
			else
				local _, kind = call("MISC::_GET_KIT_CATEGORY", "u32->u32", tonumber(item, 16))
				clothes = clothes or CLOTHES[kind] == true
			end
		end
	end
	call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", list)
	if read == 0 then
		return nil
	end
	return has and not clothes
end

-- `was`: the outfit slot of the tick before.
local function towel_tick(ped: string, was: number, slot: number, dt: number)
	if slot == SHOWER_OUTFIT then
		if was ~= SHOWER_OUTFIT then
			towel_drop()
			towel.tried, towel.washed = false, 0.0
		end
		towel.washed += dt
		if not towel.tried and towel.washed >= ROBE_AFTER then
			towel_prepare(ped)
		end
		towel_load()
		return
	end
	if was == SHOWER_OUTFIT then
		if slot == ROBE_OUTFIT or towel.list == nil then
			towel_drop() -- plain Leave
			return
		end
		log(string.format("she leaves to put on towel %s (the game dresses her in slot 0x%08X)", towel.piece, slot))
		towel.left, towel.next_check, towel.tries = 0.0, 0.0, 0
	end
	if towel.left == nil then
		return
	end
	towel.left += dt
	towel_load()
	if was ~= slot and was ~= SHOWER_OUTFIT and towel.left > TOWEL_SETTLE then
		towel_drop() -- another outfit was chosen: that one stays
		return
	end
	if towel.left > TOWEL_WATCH then
		log(if towel.tries > 0 then "towel done, put on " .. towel.tries .. " time(s)" else "the towel did not load in time")
		towel_drop()
		return
	end
	if not towel.loaded or towel.left < towel.next_check then
		return
	end
	towel.next_check = towel.left + TOWEL_CHECK
	if towel.tries == 0 or towel_worn(ped) == false then
		if towel.tries >= TOWEL_TRIES then
			log("the towel does not stay on, given up")
			towel_drop()
			return
		end
		towel.tries += 1
		call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", ped, towel.look, false)
	end
end

-- ============================================================================
-- Plain Leave: the bathrobe slot holds her washing look while she washes
-- ============================================================================
local function robe_back(who: number)
	local old = robe.old
	if old == nil then
		return
	end
	local _, ours = call("PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT", "u32,u32->i32", who, ROBE_OUTFIT)
	if finite(ours) and ours ~= robe.ours then
		-- A new bathrobe was saved into the slot meanwhile: that one stays, the old one is let go.
		call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", old)
		log("a new bathrobe was saved meanwhile, it stays")
		robe.old = nil
		return
	end
	if yes("PERSCHAR::_SET_HANDLE_OF_PERSCHAR_OUTFIT", "u32,i32,u32->b", who, old, ROBE_OUTFIT) then
		if finite(ours) and ours ~= -1 and ours ~= old then
			call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", ours)
		end
		log("bathrobe slot has the bathrobe again")
	else
		log("could not put the bathrobe back into its slot")
	end
	robe.old = nil
end

local function robe_tick(ped: string, dt: number)
	local ok_i, idx = call("PLAYER::GET_PLAYER_INDEX", "->i32")
	if not ok_i or not finite(idx) then
		return
	end
	local _, who = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", idx)
	if who ~= PERSCHAR_LUCIA and who ~= PERSCHAR_JASON then
		return
	end
	if robe.old ~= nil and robe.who ~= who then
		robe_back(robe.who) -- other character now: hers is not worn, safe to put back
	end
	towel_text(who == PERSCHAR_LUCIA)
	local ok_o, slot = call("PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,b->u32", who, false)
	if not ok_o or not finite(slot) or slot == 0 then
		return
	end
	if who == PERSCHAR_LUCIA then
		towel_tick(ped, last_slot, slot, dt)
		last_slot = slot
	elseif last_slot ~= 0 then
		towel_drop()
		last_slot = 0
	end
	if slot ~= SHOWER_OUTFIT then
		robe.since = 0.0
		if robe.old ~= nil and slot ~= ROBE_OUTFIT then
			robe_back(who) -- dressed in another slot (Leave and dress, wardrobe, a mission): the slot isn't worn
		end
		if robe.old == nil then
			robe.before = slot
		end
		return
	end
	robe.since += dt
	if robe.old ~= nil or robe.before == ROBE_OUTFIT or robe.since < ROBE_AFTER then
		return -- already done, or she came in wearing the bathrobe slot: leave it alone
	end
	local ok_h, old = call("PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT", "u32,u32->i32", who, ROBE_OUTFIT)
	local ok_l, list = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if not ok_h or not finite(old) or not ok_l or not finite(list) or list % 65536 == 65535 then
		robe.since = -1e9 -- not this wash
		return
	end
	if yes("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, list)
		and yes("PERSCHAR::_SET_HANDLE_OF_PERSCHAR_OUTFIT", "u32,i32,u32->b", who, list, ROBE_OUTFIT)
	then
		robe.old, robe.who, robe.ours = old, who, list
		log("bathrobe slot holds the washing look until she wears another slot")
	else
		call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", list)
		robe.since = -1e9
		log("could not prepare the bathrobe slot")
	end
end

-- ============================================================================
-- Tick
-- ============================================================================
local function tick(dt: number)
	dt = if finite(dt) and dt > 0 then math.min(dt, 0.25) else 1 / 60
	clock += dt

	if not finite(clock) or yes("DLC::GET_IS_LOADING_SCREEN_ACTIVE", "->b") then
		stop("loading", false)
		return
	end
	if yes("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") or yes("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") then
		stop("cutscene or switch", true)
		return
	end
	local ok_p, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	local ok_v, valid = pcall(vise.native.handle_valid, ped)
	if not ok_p or not ok_v or valid ~= true or not yes("ENTITY::DOES_ENTITY_EXIST", "h->b", ped) then
		stop("no player", true)
		return
	end
	robe_tick(ped, dt)
	if yes("ENTITY::IS_ENTITY_DEAD", "h->b", ped)
		or yes("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false)
		or yes("PED::IS_PED_IN_COMBAT", "h,u64,u64->b", ped, NULL_U64, NULL_U64)
		or yes("PED::IS_PED_RAGDOLL", "h->b", ped)
		or yes("PED::IS_PED_SWIMMING", "h->b", ped)
	then
		stop("busy", true)
		return
	end

	local now_washing, why = washing_now(ped)
	if now_washing then
		wash_until = clock + END_GRACE
		if not washing then
			washing = true
			log("washing (" .. why .. ")")
		end
	elseif washing then
		local _, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", ped)
		if clock > wash_until or (finite(speed) and speed >= LEAVE_SPEED) then
			stop("done washing", true)
			return
		end
	end
	if not washing then
		return
	end

	-- First person: step aside at once, come back a moment after third person returns.
	local fp = first_person()
	if fp ~= last_fp then
		last_fp = fp
		log("first person " .. (if fp then "on" else "off"))
	end
	if fp then
		if cam ~= nil then
			drop_camera(false)
		end
		fp_aside = true
		fp_off_since = clock
		return
	end
	if fp_aside and clock - fp_off_since < FP_RETURN_DELAY then
		return
	end
	fp_aside = false

	if cam == nil then
		if clock >= next_try and not take_camera(ped) then
			next_try = clock + 2.0 -- not every frame
		end
		return
	end
	keep_camera()
	if cam ~= nil then
		update_camera(ped, dt, false)
	end
end

vise.on_tick(function(dt: number)
	local ok, err = pcall(tick, dt)
	if not ok then
		log("error: " .. tostring(err))
		pcall(stop, "error", true)
	end
end)

vise.on_unload(function(reason: string)
	pcall(stop, "unload", reason ~= "shutdown")
	if robe.old ~= nil and reason ~= "shutdown" then
		local _, slot = call("PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,b->u32", robe.who, false)
		if slot ~= ROBE_OUTFIT then
			pcall(robe_back, robe.who)
		end
	end
end)

log("loaded 0.3.0 (R3 switches free / cinematic; plain Leave keeps her bare; Put On Towel)")
