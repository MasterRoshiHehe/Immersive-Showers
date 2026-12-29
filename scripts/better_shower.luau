-- better_shower.luau  (Immersive Showers 0.5.1)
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
-- The game's own opening shot (her hand turns the water on) plays to its end before one of these cameras takes over.
-- "Leave And Dress" is "Put On Towel" for Lucia: she leaves in one of her four bath towels, picked at random.
-- With Immersive Undress installed she puts it on with an animation (its jacket clip backwards, then its bra clip) and
-- can walk meanwhile. Without clothes near a towel or a towel rack, indoors or at a Homestead home, a prompt offers one too.
-- Now and then Lucia says one of her own lines on the way in, while washing or on the way out (needs
-- plugins\immersive_showers_voice.asi; without it she stays silent).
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
	voice = true, -- Lucia's spoken lines
	voice_enter = 0.5, -- how likely she says something on the way in, 0 to 1
	voice_exit = 0.5, -- on the way out
	voice_time = 0.6, -- each time 10 to 20 seconds have passed
	voice_part = 0.5, -- when she begins to wash another part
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
local ROBE_LOOK = 1.0 -- seconds between looks whether the game put the real bathrobe back into the slot
local ROBE_AFTER = 1.5 -- seconds in the washing outfit before her look is taken (the game undresses her first)
local LEAVE_AND_DRESS = 0xD0B32304 -- the game's text of that prompt
local TOWEL_TEXT = "Put On Towel"
local BASE_VARIANT = "0x44e21c90"
local TOWELS = { "affeb862", "8198a85b", "9ffb4e19", "2d540ef6" } -- Lucia's Bath Towels in the wardrobe
local TOWEL_WATCH = 5.0 -- seconds after leaving in which the game's own clothes are swapped for the towel again
local TOWEL_SETTLE = 1.5 -- the game may go through more than one outfit slot while it dresses her
local TOWEL_CHECK = 0.25
local TOWEL_TRIES = 8
local TOWEL_SLOT = 0x93D8D754
-- Putting it on
local TOWEL_CLIP = { dict = "showers@towel_on", clip = "towel_on" } -- Immersive Undress' shirt_off backwards, made by build/reverse_clip.py
-- After the shower the game walks her a few steps and then gives the shower's buff. There is no known sign for the buff
-- itself, so: this long after the last thing the game did with her.
local FREE_S = 3.5
local FREE_MOST_S = 25.0 -- not free by then: the towel goes on all the same
local OWN_STEP = 0.25 -- metres per second; faster than this without the player's stick or keys = the game walks her
local MOVE_LR, MOVE_UD = 0x4D8FB4C1, 0xFDA83190 -- INPUT_MOVE_LR, INPUT_MOVE_UD
local WATCH_S = 30.0 -- what the game does with her is written to the log this long after leaving
local LOAD_MOST_S = 6.0
local START_S = 2.5 -- a clip that has not begun by then is left out
local END_S = 0.2 -- it blends out from this long before its end
-- Towels in reach
local REACH = 1.4 -- metres from her to the towel, level
local REACH_UP = 1.3
local HOME_REACH = 60.0
local LOOK_S = 1.0 -- seconds between looks at what she wears
local CONTEXT_Y = 0xD51B784F -- INPUT_CONTEXT_Y, Triangle
local LABEL = 0x494D5431
-- Kinds of clothes that mean the game (or another mod) dressed her over the towel. No underwear, no jewelry.
local CLOTHES: { [number]: boolean } = {}
for _, kind in {
	0xB7174333, 0x3F50F104, 0x1B3E549C, 0x70D4BE6A, 0xB82D0DBA, 0xAC641C9A, 0x690FFEE0, 0x96B79275, 0xE067789F,
	0xAC82AD6B, 0xA2926F9B, 0x80247D56, 0xA90AE93C, 0xBCFEAD6C, 0xF2A85059, 0xE06D30CE, 0x485EE834, 0x1F46FAEE,
	0x1D4C528A, 0x917311A8, 0xA0E3AB7F, 0xD7C6BADD, 0x777EC6EF, 0x7B420F92,
} do
	CLOTHES[kind] = true
end
-- Underwear and swimwear: with any of it on she is not nude.
local UNDERWEAR: { [number]: boolean } = {}
for _, kind in {
	0xA997270C, 0x34596CE1, 0xB4489362, 0xB26E035D, 0x768BC00A, 0xF6D4976D, 0xF408B0AA, 0x4E347DC1, 0x1FA32872,
} do
	UNDERWEAR[kind] = true
end
-- The game's towel and towel rack models (what Homestead 0.5.3 lists as Towel, Towels and Towel rack). Homestead places
-- the same models.
local TOWEL_MODELS = {
	"0x1c1845359fd7148a", "0x1d458285771b6659", "0x1f56405584bbdd6a", "0x20adf4997f9dc044", "0x2540582c70cd0cfa",
	"0x26304c22cbe156c5", "0x349a1dbc3146f0c7", "0x35a26a20f942b37e", "0x37f2855dba947cec", "0x3acf2aac34596c66",
	"0x45df2366563410b1", "0x472dac93db15cf07", "0x4960adfa70927f74", "0x49917c0e62ce40bc", "0x4cefb7ed38b58d16",
	"0x5195a42fa6b6a86f", "0x52ccd43fa0b032b3", "0x54bb0857215c9560", "0x55a108a272ca0509", "0x5d919cd13c522306",
	"0x60dbed9cfd797449", "0x61dcbcf5c99ac884", "0x6b6529851f2942c7", "0x6e7b85b3a072ff97", "0x7366fd5fbc3a87bd",
	"0x7675c63213c4abbe", "0x806fa560c832f6ea", "0x8e1c8d48f4d0c6f5", "0x8faf8bb70e77c6ab", "0x920f81d22d610e45",
	"0x9478c8efd10566f6", "0x94dc7b2a1b59f5e3", "0x9dffe2932aa0f21d", "0xad2ddef20306c031", "0xb07406724b67d3fd",
	"0xb49c3c7b4180839a", "0xb63cbae9a60b66c5", "0xc7c22c5547896942", "0xcb54a1fd88952134", "0xcc8333502c16e7ca",
	"0xcd50cdcb1393ec92", "0xce57312d5859a5f8", "0xd31b43ee2b9fc5ab", "0xdec67c39107735d9", "0xdf8c0a818b4ca8b8",
	"0xf862dfc9452ec119", "0xf8efd86e79dd33ae", "0xfe26695ae6f8ab31",
	-- not in Homestead's list: wall racks and hung towels that belong to one interior, or to a few
	"0xd6cceeea3eceec54", "0x98ed8bd195a92322", "0x8bd9f1b7832c0149", "0x5a820bce447390fa", "0x7fe980c1f9337e11",
	"0xb4b1ab0945116bc5", "0x150110d2eebc45bd", "0xdbc6fdc727e92b9a", "0xc0515e495d575f52", "0x3d0e379ce12d8dbe",
	"0x8cf2c670fbd2fddc", "0xb01172d6a87f0ed3", "0xb4f5670e5c543763", "0x38b1c68a215206ce",
}
-- Homestead's homes, for towels outside: x, y
local HOMES = {
	{ -1001.5, 1070.5 }, { -778.7, 1470.7 }, { -6661.0, -263.7 }, { 595.1, 378.9 }, { 537.4, 2288.2 },
	{ -1444.0, 2986.4 }, { -15.9, 3507.9 }, { -1355.2, -727.7 }, { -2668.8, -3226.7 }, { -1958.5, 7047.4 },
	{ -4578.9, -2939.8 }, { -2585.3, 4244.0 }, { -1874.5, -2074.7 }, { 497.0, 1214.0 }, { -780.2, -1972.6 },
	{ -916.5, 4019.7 }, { 1484.2, 1173.3 }, { -7075.5, 442.5 },
}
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
-- The game's opening shot is over when its camera jumps to the next one, or when the normal camera is back.
local SHOT_MIN = 0.4 -- a jump in the first moment is the shot itself coming on
local SHOT_JUMP, SHOT_TURN = 0.3, 20.0 -- metres and degrees within one frame = a cut
local SHOT_GAMEPLAY = 1.5 -- the normal camera from the start for this long: there was no shot
local SHOT_MOST = 9.0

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
local robe = { who = 0, old = nil :: number?, ours = -1, since = 0.0, look_at = 0.0 }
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
	on_at = nil :: number?, -- `left` when it went on; nil while the animation runs
	bare = nil :: number?, -- her washing look without a towel, for the time until it goes on
	bare_look = nil :: any,
	from_robe = false, -- she came to this wash in the bathrobe slot
}
-- The button of each of the two leave prompts, learned from the washes where the outfit slot tells them apart.
local FACE_BUTTONS = { "CROSS", "CIRCLE", "SQUARE", "TRIANGLE" }
local pressed: string? = nil
local dress_button: string? = nil
local leave_button: string? = nil
type Shot = { t: number, cut_off: boolean, at: { number }?, dir: { number }? }
local opening: Shot? = nil -- the game's opening shot, while it is waited for
type Put = {
	rack: boolean, -- from a towel in reach; else from the shower
	phase: string, -- "free": until she stands free, "on": towel_on plays, "close": bra_on plays
	t: number, -- seconds in this phase
	free: number,
	begun: boolean,
	at: number, -- seconds into the clip
	applied: boolean,
	bares: number, -- how often her bare look was put on again
	next_look: number,
	animate: boolean,
}
local watch: number? = nil -- seconds since she left the shower
local watched = ""
local put: Put? = nil
local clips = nil :: any -- Immersive Undress' list, when it is installed
local fast = false -- its setting
local undress_busy = false -- one of its pieces is coming off or on
local on_tile = false -- its buttons are shown in the wheel, Triangle among them
local near = nil :: any -- the towel in reach: { h, x, y, z }
local prompt: number? = nil
local model_at = 0
local next_look = 0.0
local nude = false
local rack_check: number? = nil
local kinds: { [string]: number } = {}
local voice_left = "" -- why the last wash ended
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

-- Whether the game's opening shot is over.
local function shot_over(ped: string, o: Shot, dt: number): boolean
	o.t += dt
	local function done(how: string): boolean
		local cx, cy, cz = chest(ped)
		local far = if o.at then math.sqrt((o.at[1] - cx) ^ 2 + (o.at[2] - cy) ^ 2 + (o.at[3] - cz) ^ 2) else -1
		log(string.format("opening shot over after %.1f s (%s), the camera is %.2f m from her", o.t, how, far))
		return true
	end
	local normal = yes("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b")
	local ok, x, y, z = call("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
	local ok_r, rx, _, rz = call("CAMERA::GET_FINAL_RENDERED_CAM_ROT", "i32->v3", 2)
	local moved, turned = 0.0, 0.0
	if ok and finite(x) then
		if o.at then
			moved = math.sqrt((x - o.at[1]) ^ 2 + (y - o.at[2]) ^ 2 + (z - o.at[3]) ^ 2)
		end
		o.at = { x, y, z }
	end
	if ok_r and finite(rx) and finite(rz) then
		local dir = { direction(math.deg(rz), math.deg(rx)) } -- radians in 1.0.2.1
		if o.dir then
			local dot = dir[1] * o.dir[1] + dir[2] * o.dir[2] + dir[3] * o.dir[3]
			turned = math.deg(math.acos(clamp(dot, -1.0, 1.0)))
		end
		o.dir = dir
	end
	if not normal then
		o.cut_off = true
	elseif o.cut_off then
		return done("the normal camera is back")
	elseif o.t >= SHOT_GAMEPLAY then
		return done("there was none")
	end
	if o.t >= SHOT_MIN and (moved > SHOT_JUMP or turned > SHOT_TURN) then
		return done(string.format("cut, %.2f m and %.0f degrees", moved, turned))
	end
	return o.t >= SHOT_MOST and done("waited long enough")
end

local towel_end: (natives: boolean) -> ()
local function stop(reason: string, natives: boolean)
	if reason ~= "busy" and reason ~= "done washing" then
		last_slot = 0 -- what she wears afterwards was not chosen at the shower
		towel_end(natives)
	end
	if washing then
		voice_left = reason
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
	opening = nil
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
local function towel_drop(natives: boolean?)
	for _, list in { towel.list or -1, towel.bare or -1 } do
		if list ~= -1 and natives ~= false then
			call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", list)
		end
	end
	towel.list, towel.look, towel.loaded, towel.left = nil, nil, false, nil
	towel.bare, towel.bare_look, towel.on_at = nil, nil, nil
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

type Worn = { towel: boolean, clothes: boolean, underwear: boolean }
-- What is in a list of clothes, by kind.
local function list_wears(list: number): Worn?
	local out, read = { towel = false, clothes = false, underwear = false }, 0
	for i = 0, 255 do
		local ok_p, piece = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", list, i)
		if not ok_p or type(piece) ~= "string" then
			return nil
		end
		if piece == NULL_U64 then
			break
		end
		read += 1
		local item = string.lower(string.sub(piece, -8))
		local kind = kinds[item]
		if kind == nil then
			local _, k = call("MISC::_GET_KIT_CATEGORY", "u32->u32", tonumber(item, 16))
			if finite(k) then
				kind = k
				kinds[item] = k
			end
		end
		if kind == TOWEL_SLOT or table.find(TOWELS, item) then
			out.towel = true
		elseif kind ~= nil then
			out.clothes = out.clothes or CLOTHES[kind] == true
			out.underwear = out.underwear or UNDERWEAR[kind] == true
		end
	end
	return if read == 0 then nil else out
end

-- What she wears, by kind.
local function wears(ped: string): Worn?
	local ok, list = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if not ok or not finite(list) or list % 65536 == 65535 then
		return nil
	end
	local out: Worn? = nil
	if yes("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, list) then
		out = list_wears(list)
	end
	call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", list)
	return out
end

-- A list of what she wears now, with one more piece if given, asked to load.
local function make_list(ped: string, piece: string?): number?
	local ok, list = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if not ok or not finite(list) or list % 65536 == 65535 then
		log("no list for the towel")
		return nil
	end
	if yes("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, list)
		and (piece == nil or yes("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", list, piece))
		and yes("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", list)
	then
		return list
	end
	call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", list)
	log("the game did not take " .. (piece or "her washing look"))
	return nil
end

local function towel_prepare(ped: string)
	towel.piece = BASE_VARIANT .. TOWELS[math.random(#TOWELS)]
	towel.list = make_list(ped, towel.piece)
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

local function put_look(ped: string, look: any)
	call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", ped, look, false)
end

-- ============================================================================
-- The animation: Immersive Undress' clips on her upper body, so she can walk
-- ============================================================================
local function anim(what: string, ...: any): any
	local ok, v = pcall((vise :: any).anim[what], ...)
	return if ok then v else nil
end

local function can_animate(): boolean
	return clips ~= nil and anim("dict_exists", TOWEL_CLIP.dict) == true and anim("dict_exists", clips.bra_on.dict) == true
end

local function can_move(ped: string): boolean
	return not yes("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false)
		and not yes("PED::IS_PED_SWIMMING", "h->b", ped)
		and not yes("PED::IS_PED_RAGDOLL", "h->b", ped)
		and not yes("PED::IS_PED_FALLING", "h->b", ped)
end

-- The game walks her: she moves, and the player does not ask for it.
local function is_walked(ped: string): boolean
	local _, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", ped)
	if not finite(speed) or speed < OWN_STEP then
		return false
	end
	local _, x = call("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, MOVE_LR)
	local _, y = call("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, MOVE_UD)
	return finite(x) and finite(y) and math.abs(x) < 0.1 and math.abs(y) < 0.1
end

local function stands_free(ped: string): boolean
	return can_move(ped)
		and not is_walked(ped)
		and yes("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b")
		and not yes("PED::IS_PED_USING_ANY_SCENARIO", "h,b->b", ped, true)
		and not yes("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", ped)
		and not yes("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h,b->b", ped, false)
		and not yes("CAMERA::IS_SCREEN_FADED_OUT", "->b")
end

-- For the log only: every change in what the game does with her after the shower, to find the buff's own sign.
local function watch_tick(ped: string, dt: number)
	if watch == nil then
		return
	end
	watch += dt
	if watch > WATCH_S then
		watch = nil
		return
	end
	local function flag(name: string, sig: string, ...: any): string
		return if yes(name, sig, ...) then "1" else "0"
	end
	local function value(name: string): string
		local _, v = call(name, "h->f32", ped)
		return if finite(v) then string.format("%.2f", v) else "?"
	end
	local now = "scenario " .. flag("PED::IS_PED_USING_ANY_SCENARIO", "h,b->b", ped, true)
		.. ", scenario task " .. flag("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", ped)
		.. ", interaction " .. flag("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION", "h,b->b", ped, false)
		.. ", game camera " .. flag("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b")
		.. ", walked " .. (if is_walked(ped) then "1" else "0")
		.. ", free " .. flag("PLAYER::IS_PLAYER_FREE_FOR_AMBIENT_TASK", "i32->b", 0)
		.. ", stamina use " .. value("PED::_GET_STAMINA_DEPLETION_MULTIPLIER")
		.. ", stamina back " .. value("PED::_GET_STAMINA_RECHARGE_MULTIPLIER")
	if now ~= watched then
		watched = now
		log(string.format("%.1f s after the shower: %s", watch, now))
	end
end

local function clip_of(p: Put): (string, string, number, number)
	local c = if p.phase == "close" then clips.bra_on else clips.shirt_off
	local rate = if fast then 1.0 else c.normal or 1.0
	if p.phase == "close" then
		return c.dict, c.clip, c.seconds, rate
	end
	return TOWEL_CLIP.dict, TOWEL_CLIP.clip, c.seconds, rate
end

local function play(ped: string, p: Put)
	p.t, p.at, p.begun = 0.0, 0.0, false
	local dict, clip, _, rate = clip_of(p)
	-- The game's own way for the player: secondary slot and upper body bone filter. Her legs stay hers.
	anim("play", ped, dict, clip, {
		secondary_flags = 1, filter = "upperbody_filter", blend_in = 0.2, blend_out = 0.25, timeout = START_S, rate = rate,
	})
end

-- Moves the clip's clock on. True when it is over, or never began.
local function clip_over(ped: string, p: Put, dt: number): boolean
	local dict, clip, seconds, rate = clip_of(p)
	if anim("is_playing", ped, dict, clip) == true then
		p.begun = true
		local _, phase = call("ENTITY::GET_ENTITY_ANIM_CURRENT_TIME", "h,u32,u32->f32", ped, vise.joaat(dict), vise.joaat(clip))
		if finite(phase) and phase > 0.0 and phase <= 1.0 then
			p.at = math.max(p.at, phase * seconds)
		else
			p.at += rate * dt
		end
		return p.at >= seconds - END_S * rate
	end
	if not p.begun and p.t >= START_S then
		log("clip " .. clip .. " did not start")
		return true
	end
	return p.begun
end

local function put_end(ped: string?)
	local p = put
	put = nil
	if p and ped and clips and p.phase ~= "free" then
		local dict, clip = clip_of(p)
		if anim("is_playing", ped, dict, clip) == true then
			anim("stop", ped, dict, clip, 0.2)
		end
	end
end

local function put_start(rack: boolean): Put
	local p: Put = {
		rack = rack, phase = "free", t = 0.0, free = 0.0, begun = false, at = 0.0, applied = false, bares = 0, next_look = 0.0,
		animate = can_animate(),
	}
	put = p
	if p.animate then
		anim("request_dict", TOWEL_CLIP.dict)
		anim("request_dict", clips.bra_on.dict)
	end
	return p
end

local function towel_on(ped: string)
	towel.tries += 1
	put_look(ped, towel.look)
	towel.on_at = towel.left
	towel.next_check = (towel.left or 0.0) + TOWEL_CHECK
	if put then
		put.applied = true
	end
end

-- From the shower, until the towel goes on: she stays bare, whatever the game or vi_body puts on.
local function keep_bare(ped: string, p: Put): boolean
	pcall(vise.events.emit, "immersive_undress.bare", {}) -- its plugin tells vi_body that bare is meant
	if p.t < p.next_look then
		return true
	end
	p.next_look = p.t + 0.05
	local w = if p.bares == 0 then nil else wears(ped)
	if p.bares > 0 and (w == nil or not (w.clothes or w.underwear)) then
		return true
	end
	if p.bares >= TOWEL_TRIES then
		return false
	end
	p.bares += 1
	p.next_look = p.t + TOWEL_CHECK
	put_look(ped, towel.bare_look)
	return true
end

-- One tick of putting it on. The towel is always on at the end, with the animation or without.
local waited = 0.0
local function put_tick(ped: string, p: Put, dt: number)
	p.t += dt
	towel_load()
	if not p.applied then
		waited += dt
		if not towel.loaded and waited > FREE_MOST_S + LOAD_MOST_S then
			log("the towel did not load in time")
			put_end(ped)
			towel_drop()
			return
		end
		local bare = p.rack or keep_bare(ped, p)
		if (not bare or (p.phase ~= "free" and not can_move(ped))) and towel.loaded then
			log("the towel goes on without the animation: " .. (if bare then "she can't now" else "she is being dressed"))
			towel_on(ped)
			put_end(ped)
			return
		end
	elseif not can_move(ped) then
		put_end(ped)
		return
	end
	if p.phase == "free" then
		p.free = if stands_free(ped) and not undress_busy then p.free + dt else 0.0
		local ready = p.free > 0.0 and (p.rack or p.free >= FREE_S)
		if ready and p.animate then
			log(string.format("she is free, the animation starts %.1f s after leaving", p.t))
			p.phase = "on"
			play(ped, p)
		elseif (ready or p.t >= FREE_MOST_S) and towel.loaded then
			log(string.format("the towel goes on at once, %.1f s after leaving (%s)", p.t, if ready then "no clips" else "she did not get free"))
			towel_on(ped)
			put_end(ped)
		end
		return
	end
	local over = clip_over(ped, p, dt)
	if p.phase == "on" then
		local moment = clips.shirt_off.seconds - clips.shirt_off.change -- her hands are at her shoulders
		if not p.applied and towel.loaded and (over or p.at >= moment) then
			log(string.format("towel %s on at %.2f s of towel_on (meant %.2f)", towel.piece, p.at, moment))
			towel_on(ped)
		end
		if over and p.applied then
			p.phase = "close"
			play(ped, p)
		end
	elseif over then
		log("towel put on, animation done")
		put = nil
	end
end

towel_end = function(natives: boolean)
	local ped: string? = nil
	if natives then
		local ok, h = call("PLAYER::PLAYER_PED_ID", "->h")
		ped = if ok and h ~= nil then h else nil
		if prompt then
			call("HUD::_UI_PROMPT_DELETE", "i32->", prompt)
		end
	end
	if put or towel.left then
		log("the towel is left out: a cutscene, a load or another character came in between")
	end
	watch = nil
	prompt, near, nude, rack_check = nil, nil, false, nil
	put_end(ped)
	towel_drop(natives)
end

-- ============================================================================
-- Leaving the shower. `was`: the outfit slot of the tick before.
-- ============================================================================
-- Which prompt she left with. Plain Leave puts the bathrobe slot on. Coming in with that slot on (a second shower after
-- plain Leave), "Put On Towel" gives the same slot back, so then the button tells; unknown = the towel.
local function wants_towel(slot: number): boolean
	local button = pressed
	if not towel.from_robe or slot ~= ROBE_OUTFIT then
		local dress = slot ~= ROBE_OUTFIT
		if button then
			if dress then dress_button = button else leave_button = button end
		end
		log((if dress then "left with Put On Towel" else "left with plain Leave") .. ", last button " .. (button or "none"))
		return dress
	end
	local plain = button ~= nil and button == leave_button and button ~= dress_button
	log(string.format("left from the bathrobe slot into it again, last button %s: taken as %s", button or "none",
		if plain then "plain Leave" else "Put On Towel"))
	return not plain
end

local function note_buttons()
	for _, name in FACE_BUTTONS do
		local ok, down = pcall(vise.input.pad_just_pressed, name)
		-- once both are known, other buttons say nothing about leaving
		if ok and down == true and (dress_button == nil or leave_button == nil or name == dress_button or name == leave_button) then
			pressed = name
		end
	end
end

local function towel_tick(ped: string, was: number, slot: number, dt: number)
	if slot == SHOWER_OUTFIT then
		if was ~= SHOWER_OUTFIT then
			put_end(ped)
			towel_drop()
			towel.tried, towel.washed = false, 0.0
			towel.from_robe = was == ROBE_OUTFIT
			pressed = nil
			watch = nil
		end
		note_buttons()
		towel.washed += dt
		if not towel.tried and towel.washed >= ROBE_AFTER then
			towel.tried = true
			towel_prepare(ped)
			if towel.list then
				towel.bare = make_list(ped, nil)
			end
		end
		towel_load()
		if towel.bare and towel.bare_look == nil then
			local _, look = call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", towel.bare)
			towel.bare_look = look
		end
		return
	end
	if was == SHOWER_OUTFIT then
		watch, watched = 0.0, ""
		if not wants_towel(slot) or towel.list == nil then
			towel_drop() -- plain Leave
			return
		end
		log(string.format("she leaves to put on towel %s (the game dresses her in slot 0x%08X)", towel.piece, slot))
		towel.left, towel.next_check, towel.tries, towel.on_at = 0.0, 0.0, 0, nil
		if towel.bare_look ~= nil and yes("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", towel.bare_look) then
			waited = 0.0
			put_start(false)
		end
	end
	local p = put
	if towel.left == nil then
		if p and p.rack then
			put_tick(ped, p, dt)
			if put == nil then
				towel_drop()
				rack_check = 1.0
			end
		end
		return
	end
	towel.left += dt
	if was ~= slot and was ~= SHOWER_OUTFIT and towel.left > TOWEL_SETTLE and not (p and p.phase == "free") then
		put_end(ped)
		towel_drop() -- another outfit was chosen: that one stays
		return
	end
	if p then
		put_tick(ped, p, dt)
		if towel.on_at == nil then
			return
		end
	end
	towel_load()
	if put == nil and undress_busy then
		towel_drop() -- she takes it off again, or puts something on
		return
	end
	if towel.left > (towel.on_at or 0.0) + TOWEL_WATCH then
		if put == nil then
			log(if towel.tries > 0 then "towel done, put on " .. towel.tries .. " time(s)" else "the towel did not load in time")
			towel_drop()
		end
		return
	end
	if not towel.loaded or towel.left < towel.next_check then
		return
	end
	towel.next_check = towel.left + TOWEL_CHECK
	local w = if towel.tries == 0 then nil else wears(ped)
	if towel.tries == 0 or (w ~= nil and (w.clothes or not w.towel)) then
		if towel.tries >= TOWEL_TRIES then
			log("the towel does not stay on, given up")
			put_end(ped)
			towel_drop()
			return
		end
		local at = towel.on_at
		towel_on(ped)
		towel.on_at = at or towel.on_at
	end
end

-- ============================================================================
-- Towels and towel racks in reach, when she wears nothing
-- ============================================================================
local function prompt_show(on: boolean)
	if on and prompt == nil then
		local ok_t, done = pcall(function(): any
			return (vise :: any).gameui.text_set(LABEL, TOWEL_TEXT)
		end)
		local ok, id = call("HUD::_UI_PROMPT_REGISTER_BEGIN", "->i32")
		if not ok_t or done == false or not ok or not finite(id) or id == 0 then
			prompt = 0
			log("the game made no prompt for the towel")
			return
		end
		for _, t in { 7, 17, 18 } do
			call("HUD::_UI_PROMPT_SET_TYPE", "i32,i32->", id, t)
		end
		call("HUD::_UI_PROMPT_SET_CONTROL_ACTION", "i32,u32->i32", id, CONTEXT_Y)
		call("HUD::_UI_PROMPT_SET_STANDARD_MODE", "i32,i32->", id, 0)
		call("HUD::UI_PROMPT_SET_TEXT", "i32,u32->", id, LABEL)
		for _, a in { 14, 17, 18 } do
			call("HUD::_UI_PROMPT_SET_ATTRIBUTE", "i32,i32,b->", id, a, true)
		end
		call("HUD::_UI_PROMPT_SET_VISIBLE", "i32,b->", id, true)
		call("HUD::_UI_PROMPT_SET_ENABLED", "i32,b->", id, true)
		call("HUD::_UI_PROMPT_END_REGISTRATION", "i32->", id)
		prompt = id
	elseif not on and prompt ~= nil then
		if prompt ~= 0 then
			call("HUD::_UI_PROMPT_DELETE", "i32->", prompt)
		end
		prompt = nil
	end
end

local function in_reach(px, py, pz, x, y, z): boolean
	return (x - px) ^ 2 + (y - py) ^ 2 <= REACH * REACH and math.abs(z - pz) <= REACH_UP
end

-- One model a tick, by the game's own search for a single model: asking it for every object around can use up its handles.
local function look_for_towel(px, py, pz): any
	model_at = model_at % #TOWEL_MODELS + 1
	local model = TOWEL_MODELS[model_at]
	for _, mission in { false, true } do
		local ok, h = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", px, py, pz, REACH + 0.5, model, 0, mission)
		if ok and h ~= nil then
			local ok_v, valid = pcall(vise.native.handle_valid, h)
			if ok_v and valid == true and yes("ENTITY::DOES_ENTITY_EXIST", "h->b", h) and yes("ENTITY::IS_ENTITY_VISIBLE", "h->b", h) then
				local ok_c, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
				if ok_c and finite(x) and in_reach(px, py, pz, x, y, z) then
					return { h = h, x = x, y = y, z = z, model = model }
				end
			end
		end
	end
	return nil
end

-- Some racks are part of the room and not found by the search above. What stands in front of her is, if the game gives
-- it a handle. Every model is written to the log once, so a rack that is missing here can be named.
local faced: { [string]: boolean } = {}
local function look_ahead(ped: string): any
	local cx, cy, cz = chest(ped)
	local dx, dy = direction(heading_deg(ped), 0.0)
	for _, up in { 0.0, 0.35, -0.35 } do
		buffer.fill(ent_buf, 0, 0)
		local z = cz + up
		if ray(ped, cx, cy, z, cx + dx * REACH, cy + dy * REACH, z, dx, dy, 0.0) then
			local h = buffer.readstring(ent_buf, 0, 16) -- a handle is these 16 bytes
			local ok_v, valid = pcall(vise.native.handle_valid, h)
			if ok_v and valid == true and yes("ENTITY::DOES_ENTITY_EXIST", "h->b", h) then
				local ok, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
				if ok and type(model) == "string" then
					model = string.lower(model)
					if table.find(TOWEL_MODELS, model) then
						return { h = h, x = cx + dx * 0.7, y = cy + dy * 0.7, z = cz, model = model }
					end
					if not faced[model] then
						faced[model] = true
						log("no towel, she faces model " .. model)
					end
				end
			end
		end
	end
	return nil
end

local function racks_tick(ped: string, slot: number, dt: number)
	watch_tick(ped, dt)
	if rack_check then
		rack_check -= dt
		if rack_check <= 0.0 then
			rack_check = nil
			local w = wears(ped)
			log(if w and w.towel then "she wears the towel" else "the towel did not stay on")
		end
	end
	if put or towel.left or slot == SHOWER_OUTFIT or washing or undress_busy or on_tile or not can_move(ped) then
		near, nude, next_look = nil, false, clock + 0.5
		prompt_show(false)
		return
	end
	local ok, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if not ok or not finite(px) then
		return
	end
	local looked = clock >= next_look
	if looked then
		next_look = clock + LOOK_S
		local _, interior = call("INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", ped)
		local home = finite(interior) and interior ~= 0
		for _, at in HOMES do
			home = home or (at[1] - px) ^ 2 + (at[2] - py) ^ 2 <= HOME_REACH * HOME_REACH
		end
		local w = if home then wears(ped) else nil
		nude = w ~= nil and not (w.towel or w.clothes or w.underwear)
		if near and not (yes("ENTITY::DOES_ENTITY_EXIST", "h->b", near.h) and yes("ENTITY::IS_ENTITY_VISIBLE", "h->b", near.h)) then
			near = nil
		end
	end
	if near and not in_reach(px, py, pz, near.x, near.y, near.z) then
		near = nil
	end
	if nude and near == nil then
		near = look_for_towel(px, py, pz)
		if near == nil and looked then
			near = look_ahead(ped)
		end
		if near then
			log(string.format("towel in reach: model %s at %.2f, %.2f, %.2f", near.model, near.x, near.y, near.z))
		end
	end
	prompt_show(nude and near ~= nil)
	if prompt == nil or prompt == 0 or not yes("HUD::_UI_PROMPT_IS_JUST_PRESSED", "i32->b", prompt) then
		return
	end
	prompt_show(false)
	near, nude = nil, false
	towel_drop()
	towel.tries, waited = 0, 0.0
	towel_prepare(ped)
	if towel.list == nil then
		return
	end
	log("she takes towel " .. towel.piece)
	put_start(true)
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

-- ============================================================================
-- Lucia's spoken lines in the shower. The recordings, the words and the lips are the game's own; the plugin
-- immersive_showers_voice.asi asks the game for them. This part decides which line and when, and gives her one of her
-- own facial expressions with it.
-- ============================================================================
type Line = { key: string, enter: boolean?, during: boolean?, exit: boolean?, face: number, clothes: boolean? }
-- Her own expressions (face@face_human@lucia@moods@base) by the ids the game's scripts give _SET_PLAYER_FACIAL_MOOD.
local FACE_APPROVING, FACE_CONTENTED, FACE_ANNOYED = 0xE95852A1, 0xA13FA7CF, 0x15F998DB
-- key = the recording: context and take. The number after it is the key of its subtitle in the game's text.
local LINES: { Line } = {
	{ key = "B11C8A99:1", enter = true, during = true, exit = true, face = FACE_CONTENTED }, -- 9DC143A7 the hot shower
	{ key = "9A013044:3", enter = true, face = FACE_ANNOYED, clothes = true }, -- C08B572A out of these clothes
	{ key = "0BCA4A40:2", during = true, exit = true, face = FACE_CONTENTED }, -- A2351805 needed this
	{ key = "7171C2B2:2", exit = true, face = FACE_CONTENTED }, -- 739B9EE5
	{ key = "3EA74E61:1", exit = true, face = FACE_CONTENTED }, -- 10779FE9 phew
	{ key = "7A36F551:1", exit = true, face = FACE_CONTENTED }, -- 436C8899 phew
}
for _, key in {
	"6959D1DE:4", "1C8D3A86:1", "5D3F8015:3", "24EFA754:1", "09DFFAF9:2", "92DDDB67:2", "BE1AA69D:2", "E2BDA173:1",
	"6D4A492B:1", "2FF818AB:4", "D4955187:3", "90B48E2D:1", "B9608E8F:1", "29CA6734:1", "E4F5A24F:3", "E2BDAD42:2",
	"BD88F645:1",
} do
	table.insert(LINES, { key = key, during = true, face = FACE_APPROVING })
end
local QUIET_MIN, QUIET_MAX = 10.0, 20.0 -- seconds without a line after a line
local SAME_SHOWER = 20.0 -- back under the water within this long = still the same shower
local EXIT_AFTER = 5.0 -- shorter showers have no line on the way out
local EXIT_WAIT = 4.0 -- a line on the way out comes within this long, or not at all
type Talk = { line: Line, asked: number, heard: number?, result: string? }
local voice = {
	off = false,
	inside = false,
	since = 0.0, -- when this shower began
	left = -1e9,
	said = {} :: { [string]: boolean },
	entered = false, -- the way in had its chance
	due = nil :: number?, -- a line on the way in or out
	due_until = 0.0,
	moment = "enter",
	next_at = 0.0, -- the next chance by time
	quiet_until = -1e9,
	talk = nil :: Talk?,
	face_off = nil :: number?,
	look_at = 0.0,
	hand = nil :: number?, -- where her hands are, slowly: 0 = hips, 1 = head
	part = "",
	part_new = "",
	part_since = 0.0,
}

local function between(a: number, b: number): number
	return a + (b - a) * math.random()
end

local function voice_face(ped: string, face: number?)
	if face then
		call("PED::_SET_PLAYER_FACIAL_MOOD", "h,u32,i32->", ped, face, 6)
	else
		call("PED::_CLEAR_PLAYER_FACIAL_MOOD", "h->", ped)
	end
	voice.face_off = nil
end

local function speaking(ped: string): boolean
	local ok, context = call("AUDIO::_GET_PLAYING_SPEECH_CONTEXT", "h->u32", ped)
	return ok and finite(context) and context ~= 0
end

local function voice_say(ped: string, moment: string): boolean
	if speaking(ped) then
		return false
	end
	local bare_already = towel.from_robe or nude
	local fits: { Line } = {}
	for _, l in LINES do
		if (l :: any)[moment] and not voice.said[l.key] and not (l.clothes and bare_already) then
			table.insert(fits, l)
		end
	end
	if #fits == 0 then
		return false
	end
	local line = fits[math.random(#fits)]
	voice.said[line.key] = true
	voice.talk = { line = line, asked = clock, heard = nil, result = nil }
	log("voice (" .. moment .. "): " .. line.key .. " asked")
	if not pcall(vise.events.emit, "immersive_showers.say", { line = line.key }) then
		voice.off, voice.talk = true, nil
		log("voice: this VISE has no events, no lines")
		return false
	end
	return true
end

local function voice_over(ped: string, text: string)
	local t = voice.talk :: Talk
	log("voice: " .. t.line.key .. " " .. text)
	voice.talk = nil
	if t.heard then
		voice.face_off = clock + 0.4
		voice.quiet_until = clock + QUIET_MIN
	end
	voice.next_at = clock + between(QUIET_MIN, QUIET_MAX)
end

local function voice_talk(ped: string, t: Talk)
	if not t.heard then
		if t.result and t.result ~= "asked" then
			voice_over(ped, "not said: " .. t.result)
			voice.off = voice.off or t.result == "off"
		elseif not t.result and clock - t.asked > 1.5 then
			voice.off = true
			voice_over(ped, "not said: plugins\\immersive_showers_voice.asi does not answer, no lines")
		elseif speaking(ped) then
			t.heard = clock
			voice_face(ped, t.line.face)
			log(string.format("voice: %s heard after %.2f s", t.line.key, clock - t.asked))
		elseif clock - t.asked > 2.5 then
			voice_over(ped, "did not start")
		end
	elseif not speaking(ped) then
		voice_over(ped, string.format("said, took %.1f s", clock - (t.heard :: number)))
	elseif clock - (t.heard :: number) > 12.0 then
		voice_over(ped, "still speaking after 12 s, let go")
	end
end

-- Whether she has just begun to wash another part of herself, told from the height of her hands.
local function other_part(ped: string): boolean
	if clock < voice.look_at then
		return false
	end
	voice.look_at = clock + 0.1
	local ok_h, _, _, top = bone(ped, BONE_HEAD)
	local ok_p, _, _, low = bone(ped, BONE_PELVIS)
	if not ok_h or not ok_p or top - low < 0.2 then
		return false
	end
	local _, _, z = hands(ped, 0, 0, (top + low) * 0.5)
	local h = (z - low) / (top - low)
	voice.hand = if voice.hand then voice.hand + (h - voice.hand) * 0.15 else h
	local at = voice.hand :: number
	local part = if at > 0.85 then "hair and face" elseif at > 0.25 then "upper body" else "lower body"
	if part ~= voice.part_new then
		voice.part_new, voice.part_since = part, clock
	end
	if part == voice.part or clock - voice.part_since < 1.0 then
		return false
	end
	local first = voice.part == ""
	voice.part = part
	if not first then
		log("voice: she washes another part (" .. part .. ")")
	end
	return not first
end

local function voice_tick(ped: string)
	if voice.face_off and clock >= voice.face_off then
		voice_face(ped, nil)
	end
	if voice.talk then
		voice_talk(ped, voice.talk)
	end
	if voice.off or not S.voice then
		return
	end
	if washing and not voice.inside then
		voice.inside, voice.due = true, nil
		voice.hand, voice.part, voice.part_new = nil, "", ""
		if clock - voice.left > SAME_SHOWER then
			voice.said, voice.entered, voice.since = {}, false, clock
		end
		if not voice.entered then
			voice.entered = true
			if math.random() < S.voice_enter then
				voice.due, voice.moment = clock + between(0.3, 1.2), "enter"
				voice.due_until = clock + EXIT_WAIT
			end
		end
		voice.next_at = math.max(clock, voice.quiet_until - QUIET_MIN) + between(QUIET_MIN, QUIET_MAX)
	elseif not washing and voice.inside then
		voice.inside, voice.left, voice.due = false, clock, nil
		if voice_left == "done washing" and clock - voice.since >= EXIT_AFTER and math.random() < S.voice_exit then
			voice.due, voice.moment = clock + between(0.2, 0.8), "exit"
			voice.due_until = clock + EXIT_WAIT
		end
	end
	local part = voice.inside and other_part(ped)
	if voice.talk or clock < voice.quiet_until then
		return
	end
	if voice.due then
		if clock > voice.due_until then
			voice.due = nil
		elseif clock >= voice.due and voice_say(ped, voice.moment) then
			voice.due = nil
		end
	elseif voice.inside and wash_until - clock > END_GRACE * 0.5 then -- not while she is already leaving
		local by_time = clock >= voice.next_at
		if by_time or (part and clock - voice.since >= QUIET_MIN) then
			if math.random() < (if by_time then S.voice_time else S.voice_part) then
				voice_say(ped, "during")
			end
			voice.next_at = clock + between(QUIET_MIN, QUIET_MAX)
		end
	end
end

local function voice_end(ped: string?)
	if ped and (voice.face_off or (voice.talk and voice.talk.heard)) then
		voice_face(ped, nil)
	end
	voice.talk, voice.face_off, voice.due = nil, nil, nil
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
		racks_tick(ped, slot, dt)
		voice_tick(ped)
	elseif last_slot ~= 0 then
		voice_end(nil)
		towel_end(true)
		last_slot = 0
	end
	if slot ~= SHOWER_OUTFIT then
		robe.since, robe.look_at = 0.0, 0.0
		if robe.old ~= nil and slot ~= ROBE_OUTFIT then
			robe_back(who) -- dressed in another slot (Leave and dress, wardrobe, a mission): the slot isn't worn
		end
		return
	end
	robe.since += dt
	if robe.since < ROBE_AFTER or clock < robe.look_at then
		return
	end
	robe.look_at = clock + ROBE_LOOK
	local ok_h, held = call("PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT", "u32,u32->i32", who, ROBE_OUTFIT)
	if not ok_h or not finite(held) then
		robe.since = -1e9 -- not this wash
		return
	end
	if robe.old ~= nil and held == robe.ours then
		-- Still our list, but before the next shower the game fills the slot with the real bathrobe again.
		local w = list_wears(held)
		if w == nil or not w.clothes then
			return
		end
		local her = wears(ped)
		if her == nil or her.clothes then
			return
		end
	end
	local ok_l, list = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if not ok_l or not finite(list) or list % 65536 == 65535 then
		robe.since = -1e9
		return
	end
	if yes("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, list)
		and yes("PERSCHAR::_SET_HANDLE_OF_PERSCHAR_OUTFIT", "u32,i32,u32->b", who, list, ROBE_OUTFIT)
	then
		if robe.old == nil then
			robe.old = held
			log("bathrobe slot holds the washing look until she wears another slot")
		elseif held == robe.ours then
			call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", held)
			log("the game had put the bathrobe back into its slot: washing look again")
		else
			call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", robe.old) -- the newer bathrobe is the one to give back
			robe.old = held
			log("the game had made a new bathrobe slot: washing look again")
		end
		robe.who, robe.ours = who, list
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
	if yes("ENTITY::IS_ENTITY_DEAD", "h->b", ped) then
		towel_end(true)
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
			if why == "washing outfit" then
				opening = { t = 0.0, cut_off = false }
			end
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
		opening = nil
		return
	end
	if fp_aside and clock - fp_off_since < FP_RETURN_DELAY then
		return
	end
	fp_aside = false

	if opening then
		if not shot_over(ped, opening, dt) then
			return
		end
		opening = nil
	end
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
	if reason ~= "shutdown" then
		local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
		pcall(voice_end, if ok then ped else nil)
	end
	if robe.old ~= nil and reason ~= "shutdown" then
		local _, slot = call("PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,b->u32", robe.who, false)
		if slot ~= ROBE_OUTFIT then
			pcall(robe_back, robe.who)
		end
	end
end)

do
	local ok, list = pcall(require, "immersive_undress_clips")
	if ok and type(list) == "table" and type(list.shirt_off) == "table" and type(list.bra_on) == "table" then
		clips = list
		local found, settings = pcall(require, "immersive_undress_settings")
		fast = found and type(settings) == "table" and settings.fast_animations == true
		pcall(function()
			vise.events.on("immersive_undress.prompts", function(payload: any)
				undress_busy = type(payload) == "table" and payload.busy == true
			end)
			vise.events.on("immersive_undress.focus", function(payload: any)
				on_tile = type(payload) == "table" and payload.on == true
			end)
		end)
	end
end
pcall(function()
	vise.events.on("immersive_showers.said", function(payload: any)
		local t = voice.talk
		if t and type(payload) == "table" and payload.line == t.line.key and type(payload.result) == "string" then
			t.result = payload.result
		end
	end)
end)
log(if clips then "Immersive Undress found: the towel goes on with its animation" else "no Immersive Undress: the towel goes on at once")
log("loaded 0.5.1 (R3 switches free / cinematic; plain Leave keeps her bare; Put On Towel)")
