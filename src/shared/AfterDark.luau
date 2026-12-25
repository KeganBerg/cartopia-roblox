--!strict
-- After Dark: the night street scene (Kegan's approved plan, 2026-12-24: "Build it as shown").
--
-- When night falls on the game's clock (shared/Game/clock: the city's night is 8 real minutes in
-- every 20), a secret street meet opens somewhere in or by Meridian, the same spot in every
-- server. The Night Owls run it: a crew who only come out after dark, with their leader Nova.
-- It moves each night between three spots, so players have to find out where it is tonight:
--   roof   THE ROOFTOP  the top deck of a Meridian multi-storey car park (drive up the ramps)
--   docks  THE DOCKS    the Seaport's container yard, under the harbour cranes
--   diner  THE DINER    the roadside diner's car park off the highway (the plan's underpass: the
--                       highway runs at ground level, so there's nothing to meet under; the
--                       coordinator picked the diner instead, 2026-12-24)
-- The meet packs up at dawn, the police raiding it in its last minute (client/AfterDarkRaid).
-- Found by the AFTER DARK card (GO: GPS line or warp), the 🌙 on the maps, the flyer walls by each
-- spot (client/AfterDarkFlyers) and the arrival banner. From its drift box: drift battles (client/
-- AfterDarkBattle) and races against the five Night Owls, then Nova (shared/AfterDarkRace).
--
-- Each spot is dressed in its own frame (u across, v along, y up from the meet's ground): neon
-- strips, light towers, a banner gantry with the Night Owls' sign, a DJ's camper with its speaker
-- stacks and decks, string lights, chairs and a cooler, the show cars (the game's own car models,
-- each in its paint with an underglow) and the crowd standing round them (client/AfterDark draws
-- them all; client/QuestFolk the people).
--
-- Plain arithmetic: the client, the server, the tests and the preview tools share it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local MetroEdge = shared("MetroEdge")
local Garage = shared("Garage")
local Harbour = shared("Harbour")

local AfterDark = {}

local HALF_PI = math.pi / 2
local SINK = 0.6 -- shared/Metro's: the frame's y of the street's top

AfterDark.NAME = "AFTER DARK"
AfterDark.CREW = "NIGHT OWLS"
-- The Night Owls' colours (not the Chrome Kings' purple, shared/Story.KINGS): cyan neon, the
-- owl's amber eyes, a hot pink accent, on a deep navy.
AfterDark.CYAN = "#29d8ff"
AfterDark.AMBER = "#ffb020"
AfterDark.PINK = "#ff4fd8"
AfterDark.INK = "#0f1424"

AfterDark.DAY_MS = 20 * 60 * 1000 -- shared/Game/clock.DAY_MS
AfterDark.RAID = 60 -- seconds before dawn: the meet's last minute
AfterDark.DRAW = 520 -- studs: the meet is built on a client within this of it
AfterDark.NEAR = 160 -- and its crowd and lights within this

-- ---- When -------------------------------------------------------------------------------------
-- The game's night: phase 0.3 to 0.7 of its 20-minute day (shared/Game/clock.isNight). Plain
-- arithmetic here so the tests can step the clock; the server and client pass the clock module's
-- own answers in (night = clock.isNight(now), dawn = clock.nextPhaseAt(0.7, now)).

-- Which spot is tonight's: the night's number is the day its dawn falls in. The spots take turns
-- in this order (no spot two nights running, each equally often).
local ORDER = { 1, 2, 3, 2, 3, 1, 3, 1, 2 }
function AfterDark.nightOf(dawnMs: number): number
	return math.floor(dawnMs / AfterDark.DAY_MS)
end
function AfterDark.spotFor(night: number): any
	return AfterDark.SPOTS[ORDER[night % #ORDER + 1]]
end

-- The meet now: whether it's on, tonight's spot, whether the cops are coming, and seconds to dawn.
-- night: the game's clock says night; dawnMs: when this night ends (ms).
function AfterDark.now(nowMs: number, night: boolean, dawnMs: number): (boolean, any, boolean, number)
	local left = (dawnMs - nowMs) / 1000
	local spot = AfterDark.spotFor(AfterDark.nightOf(dawnMs))
	if not night then
		return false, spot, false, left
	end
	return true, spot, left <= AfterDark.RAID, left
end

-- ---- Where ------------------------------------------------------------------------------------
export type Spot = {
	id: string,
	name: string, -- on the cards and the arrival title
	where: string, -- the words after "tonight at" ("the rooftop car park")
	x: number, -- the frame: the meet's middle in the world, its ground's top
	y: number,
	z: number,
	yaw: number, -- the frame turned so its +v is "into the meet" from where cars arrive
	reach: number, -- studs round the middle that count as at the meet
	stop: { x: number, z: number }, -- the GPS's stop: the street by its way in
	arrive: { x: number, z: number }, -- where the way in is (the GPS beacon's spot)
	warp: { x: number, y: number, z: number, dx: number, dz: number }, -- GO from afar: in your car here
}

-- World point of (u, v) in a spot's frame, and the frame as numbers (client builds CFrames).
function AfterDark.toWorld(s: Spot, u: number, v: number): (number, number)
	local c, n = math.cos(s.yaw), math.sin(s.yaw)
	-- (A turn by yaw about up takes x to (cos, -sin) and z to (sin, cos), as CFrame.Angles.)
	return s.x + u * c + v * n, s.z - u * n + v * c
end
function AfterDark.toLocal(s: Spot, x: number, z: number): (number, number)
	local c, n = math.cos(s.yaw), math.sin(s.yaw)
	local dx, dz = x - s.x, z - s.z
	return dx * c - dz * n, dx * n + dz * c
end
function AfterDark.at(s: Spot, x: number, z: number, margin: number?): boolean
	local r = s.reach + (margin or 0)
	return (x - s.x) ^ 2 + (z - s.z) ^ 2 < r * r
end

-- The rooftop: the car park nearest the city's middle (shared/Metro picks the car parks' lots),
-- its roof deck. The parked cars stand down its long sides on the half by the ramp's top (shared/
-- Garage.cars stops 6 bays in); the meet takes the other half, round the stair core.
local function roofSpot(): Spot
	local best, bd = nil, math.huge
	local mu = 0
	local mv = (Metro.V_LINES[1] + Metro.V_LINES[#Metro.V_LINES]) / 2
	for _, g in Metro.garages() do
		local d = (g[1] - mu) ^ 2 + (g[2] - mv) ^ 2
		if d < bd then
			best, bd = g, d
		end
	end
	local g = best :: { number }
	local lu, lv, w, d, fu, fv = g[1], g[2], g[3], g[4], g[5], g[6]
	-- (The roof deck's top: the ground floor's top (the sidewalk's, Metro.Y + 0.4) and four storeys.)
	local top = Metro.Y + 0.4 + Garage.DECKS * Garage.STOREY
	-- The meet's middle: on the half away from the entrance (fv: the entrance faces -v, so +v),
	-- its frame's +v pointing away from the ramp's top toward the far parapet.
	local away = if fv ~= 0 then -fv else 1
	local cu, cv = lu, lv + away * d * 0.26
	local x, z = Metro.toWorld(cu, cv)
	local yaw = Metro.YAW + (if away > 0 then 0 else math.pi)
	-- The GPS's stop: out of the entrance, across the sidewalk. The Warp (GO from afar) leaves you
	-- in your car in the street's near lane, facing the entrance.
	local sx, sz = Metro.toWorld(lu + fu * (w / 2 + 16), lv + fv * (d / 2 + 16))
	local ax, az = Metro.toWorld(lu + fu * (w / 2 + 2), lv + fv * (d / 2 + 2))
	local wx, wz = Metro.toWorld(lu + fu * (w / 2 + 22), lv + fv * (d / 2 + 22))
	local tx, tz = Metro.toWorld(lu, lv)
	return {
		id = "roof",
		name = "THE ROOFTOP",
		where = "the rooftop car park",
		x = x,
		y = top,
		z = z,
		yaw = yaw,
		reach = 70,
		stop = { x = sx, z = sz },
		arrive = { x = ax, z = az },
		warp = { x = wx, y = Metro.Y, z = wz, dx = tx - wx, dz = tz - wz },
		lot = { u = lu, v = lv, w = w, d = d, fu = fu, fv = fv },
	} :: any
end

-- The docks: the Seaport's south quay between the container stacks and the water, under the two
-- ship-to-shore cranes (shared/Harbour). The way in off the street is along this apron from the
-- block's west side (under the PORT OF MERIDIAN sign), so the frame's +v runs east along it.
AfterDark.DOCKS = { u = -8, v = -71 } -- the meet's middle in the harbour block's frame
local function docksSpot(): Spot
	local hu, hv = Metro.harbourBlock()
	local D = AfterDark.DOCKS
	local x, z = Metro.toWorld(hu + D.u, hv + D.v)
	-- (The frame's +v along the block's +u: a quarter turn from the city's.)
	local yaw = Metro.YAW + HALF_PI
	local sx, sz = Metro.toWorld(hu - Metro.STEP / 2 - 6, hv - 80)
	local ax, az = Metro.toWorld(hu - 172, hv - 80)
	-- (The Warp: in the street by the harbour's way in, facing in under its sign.)
	local wx, wz = Metro.toWorld(hu - Metro.STEP / 2 + 6, hv - 80)
	local tx, tz = Metro.toWorld(hu - Metro.STEP / 2 + 60, hv - 80)
	return {
		id = "docks",
		name = "THE DOCKS",
		where = "the Seaport docks",
		x = x,
		y = Metro.Y - SINK + Harbour.G,
		z = z,
		yaw = yaw,
		reach = 80,
		stop = { x = sx, z = sz },
		arrive = { x = ax, z = az },
		warp = { x = wx, y = Metro.Y, z = wz, dx = tx - wx, dz = tz - wz },
	} :: any
end

-- The diner: the roadside stop's diner (shared/MetroEdge), its car park out front between the
-- customers' cars and the frontage road. The frame: +v out of the diner's front toward the highway.
local function dinerSpot(): Spot
	local lot: any = nil
	for _, l in MetroEdge.lots() do
		if l.kind == "diner" then
			lot = l
			break
		end
	end
	assert(lot, "AfterDark: no roadside diner")
	-- (b: out of the front. The forecourt's paved to deep + 70 but flat only to about deep + 46,
	-- past which it falls away toward the frontage road; the customers' two rows of cars (deep + 14
	-- and deep + 32) make way for the meet at night, client/CityProps.)
	local b = lot.deep + 24
	local function city(a: number, bb: number): (number, number)
		-- (a along the front: (fv, -fu); b out of it: (fu, fv), as MetroEdge.props.)
		return lot.u + lot.fv * a + lot.fu * bb, lot.v - lot.fu * a + lot.fv * bb
	end
	local cu, cv = city(0, b)
	local x, z = Metro.toWorld(cu, cv)
	-- (+v along (fu, fv) in the city's frame; the city's own +v is a turn of 0, its +u a quarter.)
	local yaw = Metro.YAW + math.atan2(lot.fu, lot.fv)
	local su, sv = city(0, lot.deep + 120)
	local sx, sz = Metro.toWorld(su, sv)
	local au, av = city(0, lot.deep + 70)
	local ax, az = Metro.toWorld(au, av)
	-- (The Warp: on the frontage road in front of it, facing the diner.)
	local fu0 = MetroEdge.FRONTAGE * (if lot.fu > 0 then -1 else 1)
	local wx, wz = Metro.toWorld(fu0, lot.v)
	local wy = MetroEdge.sample(wx, wz).h
	return {
		id = "diner",
		name = "THE DINER",
		where = "the diner off the highway",
		x = x,
		y = lot.y,
		z = z,
		yaw = yaw,
		reach = 60,
		stop = { x = sx, z = sz },
		arrive = { x = ax, z = az },
		warp = { x = wx, y = wy, z = wz, dx = x - wx, dz = z - wz },
		lot = lot,
	} :: any
end

AfterDark.SPOTS = { roofSpot(), docksSpot(), dinerSpot() } :: { Spot }
AfterDark.byId = {} :: { [string]: Spot }
for _, s in AfterDark.SPOTS do
	AfterDark.byId[s.id] = s
end

-- ---- How it looks -----------------------------------------------------------------------------
-- Each spot's dressing in its frame: the meet's own props as pieces (shared/FarmProps' shape: n,
-- s, u, y, v, w, h, d, ry, rz, c, m, ... as client/Farmland.make draws them; y over the meet's
-- ground), the show cars, the crowd and Nova.
type Piece = { [string]: any }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- A piece at (u, v) turned ry, given in a sub-frame (ou, ov, turn) of the spot's.
local function placer(out: { Piece }, ou: number, ov: number, turn: number)
	local c, n = math.cos(turn), math.sin(turn)
	return function(p: Piece, u: number, v: number)
		p.u = ou + u * c + v * n
		p.v = ov - u * n + v * c
		p.ry = (p.ry or 0) + turn
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
end

-- A light tower: a square truss of four steel legs with rungs, a bar on top with three lamp heads
-- that tilt toward the meet (their lights: `spot`, client/AfterDark lights them and sweeps them).
local function lightTower(out: { Piece }, u: number, v: number, turn: number, h: number, colours: { string })
	local put = placer(out, u, v, turn)
	local s = 0.9
	for _, c in { { -s, -s }, { s, -s }, { -s, s }, { s, s } } do
		put({ n = "OwlTruss", s = "Cylinder", y = h / 2, w = h, h = 0.22, d = 0.22, rz = HALF_PI, c = "#c9ced4", m = "Metal" }, c[1], c[2])
	end
	-- (Rungs every 1.8 studs up two faces, a zig-zag of braces up the other two.)
	local k = 0
	local y = 1
	while y < h - 1 do
		k += 1
		for _, sd in { -1, 1 } do
			put({ n = "OwlTrussRung", s = "Block", y = y, w = 2 * s, h = 0.14, d = 0.14, c = "#b8bec5", m = "Metal", lod = "fine" }, 0, sd * s)
			put({ n = "OwlTrussRung", s = "Block", y = y + 0.9, w = 0.14, h = 0.14, d = 2 * s, c = "#b8bec5", m = "Metal", lod = "fine" }, sd * s, 0)
		end
		y += 1.8
	end
	put({ n = "OwlTowerFoot", s = "Block", y = 0.15, w = 3.2, h = 0.3, d = 3.2, c = "#3a3f47", m = "Metal", solid = true }, 0, 0)
	-- (A sandbag on each foot.)
	for _, c in { { -1.4, 0 }, { 1.4, 0 } } do
		put({ n = "OwlSandbag", s = "Block", y = 0.55, w = 0.9, h = 0.5, d = 1.6, c = "#6d6a4f", m = "Fabric", lod = "fine" }, c[1], c[2])
	end
	put({ n = "OwlTowerBar", s = "Block", y = h + 0.2, w = 5.4, h = 0.4, d = 0.6, c = "#2b2f36", m = "Metal" }, 0, 0)
	for i, col in colours do
		local a = (i - 2) * 2
		put({ n = "OwlLampYoke", s = "Block", y = h - 0.3, w = 0.18, h = 0.9, d = 1.3, c = "#2b2f36", m = "Metal", lod = "fine" }, a, 0)
		put({ n = "OwlLampCan", s = "Cylinder", y = h - 0.7, w = 1.5, h = 1.1, d = 1.1, ry = -HALF_PI, rz = -0.4, c = "#1c1f24", m = "Metal" }, a, 0.4)
		-- The lens faces the sub-frame's +v (turn the tower toward the meet), tipped down a little;
		-- its light shines that way (client/AfterDark).
		put({ n = "OwlLampLens", s = "Cylinder", y = h - 1.0, w = 0.12, h = 0.95, d = 0.95, ry = -HALF_PI, rz = -0.4, c = col, m = "Neon", spot = col }, a, 1.1)
	end
end

-- A neon strip from (u0, v0) to (u1, v1) at height y: a glass tube on small stand-off clips.
local function neon(out: { Piece }, u0: number, v0: number, u1: number, v1: number, y: number, colour: string)
	local du, dv = u1 - u0, v1 - v0
	local len = math.sqrt(du * du + dv * dv)
	local turn = math.atan2(du, dv)
	local put = placer(out, (u0 + u1) / 2, (v0 + v1) / 2, turn)
	put({ n = "OwlNeon", s = "Block", y = y, w = 0.28, h = 0.28, d = len, c = colour, m = "Neon", glow = colour }, 0, 0)
	local k = 0
	local a = -len / 2 + 1
	while a < len / 2 - 0.5 do
		k += 1
		put({ n = "OwlNeonClip", s = "Block", y = y - 0.24, w = 0.34, h = 0.2, d = 0.3, c = "#2b2f36", m = "Metal", lod = "fine" }, 0, a)
		a += 4
	end
end

-- The banner gantry over the way in: two towers, a truss beam across, the AFTER DARK sign with the
-- owl's eyes and the crew's name, neon along its edges.
local function gantry(out: { Piece }, u: number, v: number, turn: number, span: number)
	local put = placer(out, u, v, turn)
	-- (High enough that the sign's bottom clears a driving camera behind a car: play-preview.)
	local h = 14.5
	for _, sd in { -1, 1 } do
		local tu = sd * span / 2
		for _, c in { { -0.8, -0.8 }, { 0.8, -0.8 }, { -0.8, 0.8 }, { 0.8, 0.8 } } do
			put({ n = "OwlGantryLeg", s = "Cylinder", y = h / 2, w = h, h = 0.24, d = 0.24, rz = HALF_PI, c = "#c9ced4", m = "Metal", solid = true }, tu + c[1], c[2])
		end
		local y = 1.2
		while y < h - 0.8 do
			put({ n = "OwlGantryRung", s = "Block", y = y, w = 1.6, h = 0.14, d = 0.14, c = "#b8bec5", m = "Metal", lod = "fine" }, tu, -0.8)
			put({ n = "OwlGantryRung", s = "Block", y = y, w = 1.6, h = 0.14, d = 0.14, c = "#b8bec5", m = "Metal", lod = "fine" }, tu, 0.8)
			y += 1.8
		end
		put({ n = "OwlGantryFoot", s = "Block", y = 0.2, w = 2.8, h = 0.4, d = 2.8, c = "#3a3f47", m = "Metal", solid = true }, tu, 0)
		-- A stack of old tyres beside each tower, a neon ring glowing in the top one.
		for k = 0, 2 do
			put({ n = "OwlTyre", s = "Cylinder", y = 0.37 + k * 0.74, w = 0.72, h = 2.3, d = 2.3, rz = HALF_PI, c = "#16171b", m = "Rubber", solid = k == 0 }, tu + sd * 3.3, 0)
		end
		put({ n = "OwlTyreNeon", s = "Cylinder", y = 2.23, w = 0.06, h = 1.5, d = 1.5, rz = HALF_PI, c = if sd > 0 then AfterDark.CYAN else AfterDark.PINK, m = "Neon" }, tu + sd * 3.3, 0)
		put({ n = "OwlTyreHole", s = "Cylinder", y = 2.26, w = 0.06, h = 1.2, d = 1.2, rz = HALF_PI, c = "#08080a", m = "SmoothPlastic", lod = "fine" }, tu + sd * 3.3, 0)
	end
	-- The beam: a box truss across the top.
	for _, c in { { -0.7, h }, { 0.7, h }, { -0.7, h + 1.4 }, { 0.7, h + 1.4 } } do
		put({ n = "OwlGantryChord", s = "Cylinder", y = c[2], w = span + 1.6, h = 0.22, d = 0.22, c = "#c9ced4", m = "Metal" }, 0, c[1])
	end
	local a = -span / 2
	while a < span / 2 do
		put({ n = "OwlGantryBrace", s = "Block", y = h + 0.7, w = 0.14, h = 1.4, d = 1.4, c = "#b8bec5", m = "Metal", lod = "fine" }, a, 0)
		a += 2
	end
	-- The sign hung under the beam on both faces: navy board, the words, the owl's eyes.
	local sw, sh = math.min(span - 3, 26), 4.6
	put({ n = "OwlSignBoard", s = "Block", y = h - 2.6, w = sw, h = sh, d = 0.5, c = AfterDark.INK, m = "SmoothPlastic" }, 0, 0)
	put({ n = "OwlSign", s = "Block", y = h - 2.25, w = sw - 7.2, h = 2.9, d = 0.56, c = AfterDark.INK, m = "SmoothPlastic", text = AfterDark.NAME, font = "LuckiestGuy", tc = "#ffffff", ts = AfterDark.CYAN, tw = 3, glow = true, both = true, pad = 0.08 }, 1.6, 0)
	put({ n = "OwlSignCrew", s = "Block", y = h - 4.25, w = sw - 7.2, h = 0.95, d = 0.56, c = AfterDark.INK, m = "SmoothPlastic", text = AfterDark.CREW, font = "GothamBold", tc = AfterDark.AMBER, ts = "none", glow = true, both = true, pad = 0.06 }, 1.6, 0)
	-- (The owl at the sign's left end: a face of two amber eyes with dark pupils and a beak.)
	local ou = -sw / 2 + 2.6
	for _, face in { -1, 1 } do
		local f = face * 0.3
		put({ n = "OwlFace", s = "Cylinder", y = h - 2.6, w = 0.08, h = 3.6, d = 3.6, ry = HALF_PI, c = "#1f2a44", m = "SmoothPlastic" }, ou, f)
		for _, sd in { -1, 1 } do
			put({ n = "OwlEye", s = "Cylinder", y = h - 2.25, w = 0.1, h = 1.35, d = 1.35, ry = HALF_PI, c = AfterDark.AMBER, m = "Neon" }, ou + sd * 0.78, f * 1.12)
			put({ n = "OwlPupil", s = "Cylinder", y = h - 2.25, w = 0.12, h = 0.55, d = 0.55, ry = HALF_PI, c = "#0b0b10", m = "SmoothPlastic" }, ou + sd * 0.78, f * 1.2)
			-- (Ear tufts.)
			put({ n = "OwlEar", s = "Wedge", y = h - 0.95, w = 0.1, h = 0.8, d = 0.7, ry = HALF_PI + (if sd > 0 then math.pi else 0), c = "#1f2a44", m = "SmoothPlastic", lod = "fine" }, ou + sd * 1.15, f)
		end
		put({ n = "OwlBeak", s = "Wedge", y = h - 3.15, w = 0.5, h = 0.6, d = 0.12, rx = math.pi, c = AfterDark.AMBER, m = "SmoothPlastic", lod = "fine" }, ou, f * 1.15)
	end
	-- Neon round the board's edge, front and back.
	for _, face in { -1, 1 } do
		local f = face * 0.3
		neon(out, u - (sw / 2) * math.cos(turn) + f * math.sin(turn), v + (sw / 2) * math.sin(turn) + f * math.cos(turn), u + (sw / 2) * math.cos(turn) + f * math.sin(turn), v - (sw / 2) * math.sin(turn) + f * math.cos(turn), h - 2.6 + sh / 2 + 0.1, AfterDark.CYAN)
		neon(out, u - (sw / 2) * math.cos(turn) + f * math.sin(turn), v + (sw / 2) * math.sin(turn) + f * math.cos(turn), u + (sw / 2) * math.cos(turn) + f * math.sin(turn), v - (sw / 2) * math.sin(turn) + f * math.cos(turn), h - 2.6 - sh / 2 - 0.1, AfterDark.PINK)
	end
	-- (Chains from the beam to the board's top corners.)
	for _, sd in { -1, 1 } do
		put({ n = "OwlSignChain", s = "Block", y = h - 2.6 + sh / 2 + (h - (h - 2.6 + sh / 2)) / 2, w = 0.12, h = h - (h - 2.6 + sh / 2), d = 0.12, c = "#8a9096", m = "Metal", lod = "fine" }, sd * (sw / 2 - 1), 0)
	end
end

-- The DJ's corner: speaker stacks either side of a folding table with the decks and a laptop, a
-- canopy over it, cables and a crate of records. Faces the sub-frame's -v (the crowd).
local function djBooth(out: { Piece }, u: number, v: number, turn: number)
	local put = placer(out, u, v, turn)
	-- The canopy: four poles, a black top with a cyan valance.
	for _, c in { { -3.6, -2.4 }, { 3.6, -2.4 }, { -3.6, 2.4 }, { 3.6, 2.4 } } do
		put({ n = "OwlCanopyPole", s = "Cylinder", y = 4.1, w = 8.2, h = 0.2, d = 0.2, rz = HALF_PI, c = "#9aa1a8", m = "Metal" }, c[1], c[2])
	end
	put({ n = "OwlCanopy", s = "Block", y = 8.3, w = 7.8, h = 0.25, d = 5.4, c = "#16161c", m = "Fabric" }, 0, 0)
	-- (Neon along the canopy's front edge and low across the table's cloth.)
	put({ n = "OwlCanopyNeon", s = "Block", y = 7.5, w = 7.6, h = 0.16, d = 0.16, c = AfterDark.PINK, m = "Neon" }, 0, -2.82)
	put({ n = "OwlDjNeon", s = "Block", y = 0.35, w = 5.0, h = 0.14, d = 0.14, c = AfterDark.CYAN, m = "Neon" }, 0, -1.72)
	put({ n = "OwlCanopyValance", s = "Block", y = 7.9, w = 7.8, h = 0.7, d = 0.08, c = AfterDark.CYAN, m = "Fabric", text = AfterDark.CREW, font = "GothamBold", tc = AfterDark.INK, ts = "none", pad = 0.12 }, 0, -2.73)
	-- The table and its cloth.
	put({ n = "OwlDjTable", s = "Block", y = 3.0, w = 5.2, h = 0.2, d = 2, c = "#2b2f36", m = "Metal", solid = true }, 0, -0.6)
	put({ n = "OwlDjCloth", s = "Block", y = 1.5, w = 5.25, h = 2.8, d = 0.06, c = "#121218", m = "Fabric" }, 0, -1.62)
	for _, sd in { -1, 1 } do
		put({ n = "OwlDjTableLeg", s = "Block", y = 1.45, w = 0.14, h = 2.9, d = 1.8, c = "#3a3f47", m = "Metal", lod = "fine" }, sd * 2.4, -0.6)
		-- A deck each side: the platter, its label, the tone arm.
		put({ n = "OwlDeck", s = "Block", y = 3.25, w = 1.7, h = 0.3, d = 1.4, c = "#202227", m = "Metal" }, sd * 1.55, -0.6)
		put({ n = "OwlPlatter", s = "Cylinder", y = 3.44, w = 0.08, h = 1.15, d = 1.15, rz = HALF_PI, c = "#0c0c0e", m = "SmoothPlastic" }, sd * 1.5, -0.6)
		put({ n = "OwlRecordLabel", s = "Cylinder", y = 3.49, w = 0.04, h = 0.38, d = 0.38, rz = HALF_PI, c = if sd < 0 then AfterDark.PINK else AfterDark.AMBER, m = "SmoothPlastic", lod = "fine" }, sd * 1.5, -0.6)
		put({ n = "OwlToneArm", s = "Block", y = 3.5, w = 0.08, h = 0.06, d = 0.9, ry = 0.5, c = "#c9ced4", m = "Metal", lod = "fine" }, sd * 1.5 + 0.55, -0.35)
	end
	put({ n = "OwlMixer", s = "Block", y = 3.3, w = 1.0, h = 0.4, d = 1.2, c = "#2a2d33", m = "Metal" }, 0, -0.6)
	for k = -1, 1 do
		put({ n = "OwlFader", s = "Block", y = 3.53, w = 0.08, h = 0.06, d = 0.5, c = if k == 0 then AfterDark.CYAN else "#e0e0e0", m = "Neon", lod = "fine" }, k * 0.28, -0.6)
	end
	-- (A laptop open on a stand behind the mixer, its screen lit.)
	put({ n = "OwlLaptopBase", s = "Block", y = 3.55, w = 1.3, h = 0.06, d = 0.9, rx = 0.25, c = "#b0b6bd", m = "Metal", lod = "fine" }, 0, 0.1)
	put({ n = "OwlLaptopScreen", s = "Block", y = 4.05, w = 1.3, h = 0.85, d = 0.05, rx = -0.25, c = "#1d6bff", m = "Neon", lod = "fine" }, 0, 0.55)
	-- Speaker stacks: a bass bin with two cones under a top box with a cone and a horn.
	for _, sd in { -1, 1 } do
		local su = sd * 5.4
		put({ n = "OwlSpeakerBin", s = "Block", y = 1.9, w = 2.6, h = 3.8, d = 2.4, c = "#141418", m = "SmoothPlastic", solid = true }, su, -0.2)
		for _, cy in { 1.05, 2.75 } do
			put({ n = "OwlWoofer", s = "Cylinder", y = cy, w = 0.12, h = 1.5, d = 1.5, ry = HALF_PI, c = "#2a2a30", m = "Fabric" }, su, -1.42)
			put({ n = "OwlWooferCap", s = "Cylinder", y = cy, w = 0.14, h = 0.45, d = 0.45, ry = HALF_PI, c = "#3c3c44", m = "SmoothPlastic", lod = "fine" }, su, -1.46)
		end
		put({ n = "OwlSpeakerTop", s = "Block", y = 5.0, w = 2.2, h = 2.4, d = 2.0, c = "#17171c", m = "SmoothPlastic" }, su, -0.2)
		put({ n = "OwlTweeter", s = "Cylinder", y = 4.55, w = 0.12, h = 1.1, d = 1.1, ry = HALF_PI, c = "#2a2a30", m = "Fabric", lod = "fine" }, su, -1.22)
		put({ n = "OwlHorn", s = "Block", y = 5.7, w = 1.4, h = 0.6, d = 0.12, c = "#26262c", m = "SmoothPlastic", lod = "fine" }, su, -1.22)
		-- (A thin cyan ring of light round the bass bin's front.)
		put({ n = "OwlSpeakerGlow", s = "Block", y = 3.86, w = 2.62, h = 0.1, d = 2.42, c = AfterDark.CYAN, m = "Neon", lod = "fine" }, su, -0.2)
	end
	-- A crate of records, a cable run to the camper.
	put({ n = "OwlRecordCrate", s = "Block", y = 0.6, w = 1.4, h = 1.2, d = 1.4, c = "#7a5a3a", m = "WoodPlanks", lod = "fine" }, -2.6, 1.6)
	for k = 0, 4 do
		put({ n = "OwlRecordSleeve", s = "Block", y = 1.25, w = 1.2, h = 1.2, d = 0.05, rx = -0.25, c = ({ AfterDark.PINK, "#f4f1ea", AfterDark.AMBER, "#1d6bff", "#222222" })[k + 1], m = "SmoothPlastic", lod = "fine" }, -2.6, 1.1 + k * 0.22)
	end
	put({ n = "OwlCable", s = "Block", y = 0.05, w = 0.2, h = 0.1, d = 6, c = "#111111", m = "Rubber", lod = "fine" }, 1.2, 3.8)
end

-- Car of the Night's show stand (shared/CarOfTheNight, client/CarOfTheNight): a low round
-- turntable of dark plate, neon round its rim and in a ring on top, and behind it (the sub-frame's
-- +v) a CAR OF THE NIGHT sign on two posts with a spotlight at each top corner shining down on the
-- turntable. Drive onto it, put your car on show, and it turns there under the lights.
AfterDark.STAND_R = 9 -- the turntable's radius (a show car is about 13 long)
local WATCH = { { math.pi - 0.9, "owlH" }, { math.pi + 0.9, "owlB" }, { 2.05, "owlI" }, { -2.05, "owlD" } }
local function stand(out: { Piece }, people: { { any } }, u: number, v: number, turn: number, lift: number?)
	local put = placer(out, u, v, turn)
	-- (Four watching round it, two with cameras up, a gap in front to drive on: they cheer a car on
	-- show, client/CarOfTheNight.)
	for _, w in WATCH do
		local a, wr = w[1], AfterDark.STAND_R + 3.4
		local lu, lv = math.sin(a) * wr, math.cos(a) * wr
		local c, n = math.cos(turn), math.sin(turn)
		table.insert(people, { u + lu * c + lv * n, v - lu * n + lv * c, a + turn + math.pi, w[2] })
	end
	local r = AfterDark.STAND_R
	-- (lift: a deck's snow it stands up out of (the rooftop's in winter: shared/Garage), so the
	-- turntable's a little higher there, its base reaching down to the deck.)
	local up = lift or 0
	-- (Solid: a car drives up onto it and stands on its top. Lifted, the rim is a step half way
	-- up, so it's two kerb-high steps, not one tall one; play-test 2026-12-25: the car sank in.)
	local rimH = 0.14 + up * 0.5
	put({ n = "OwlStandRim", s = "Cylinder", y = rimH / 2, w = rimH, h = 2 * r + 0.8, d = 2 * r + 0.8, rz = HALF_PI, c = AfterDark.CYAN, m = "Neon", solid = true }, 0, 0)
	put({ n = "OwlStand", s = "Cylinder", y = (0.26 + up) / 2 + 0.005, w = 0.26 + up, h = 2 * r, d = 2 * r, rz = HALF_PI, c = "#16171d", m = "DiamondPlate", solid = true }, 0, 0)
	-- (The turntable's spokes and its pink ring, lying flat on top.)
	for i = 0, 5 do
		put({ n = "OwlStandSpoke", s = "Block", y = up + 0.27, w = 0.35, h = 0.02, d = 2 * r - 1.2, ry = i * math.pi / 6, c = "#2a2d38", m = "Metal", lod = "fine" }, 0, 0)
	end
	put({ n = "OwlStandRing", s = "Cylinder", y = up + 0.285, w = 0.03, h = r * 1.15, d = r * 1.15, rz = HALF_PI, c = AfterDark.PINK, m = "Neon" }, 0, 0)
	put({ n = "OwlStandHub", s = "Cylinder", y = up + 0.3, w = 0.03, h = r * 1.15 - 0.9, d = r * 1.15 - 0.9, rz = HALF_PI, c = "#16171d", m = "DiamondPlate" }, 0, 0)
	-- The sign behind it.
	local sv = r + 2.2
	local sw, sh, sy = 14, 3, 7.5
	for _, sd in { -1, 1 } do
		put({ n = "OwlStandPost", s = "Cylinder", y = (sy + sh / 2) / 2, w = sy + sh / 2, h = 0.4, d = 0.4, rz = HALF_PI, c = "#2b2f36", m = "Metal", solid = true }, sd * (sw / 2 - 1), sv)
		put({ n = "OwlStandPostFoot", s = "Block", y = 0.15, w = 1.4, h = 0.3, d = 1.4, c = "#3a3f47", m = "Metal" }, sd * (sw / 2 - 1), sv)
	end
	put({ n = "OwlStandBoard", s = "Block", y = sy, w = sw, h = sh, d = 0.45, c = AfterDark.INK, m = "SmoothPlastic" }, 0, sv)
	put({ n = "OwlStandSign", s = "Block", y = sy + 0.1, w = sw - 1.2, h = 2.3, d = 0.5, c = AfterDark.INK, m = "SmoothPlastic", text = "CAR OF THE NIGHT", font = "LuckiestGuy", tc = "#ffffff", ts = AfterDark.PINK, tw = 3, glow = true, both = true, pad = 0.08 }, 0, sv)
	put({ n = "OwlStandNeon", s = "Block", y = sy + sh / 2 + 0.1, w = sw + 0.3, h = 0.2, d = 0.2, c = AfterDark.CYAN, m = "Neon" }, 0, sv)
	put({ n = "OwlStandNeon", s = "Block", y = sy - sh / 2 - 0.1, w = sw + 0.3, h = 0.2, d = 0.2, c = AfterDark.PINK, m = "Neon" }, 0, sv)
	-- (Two lamps on the board's top corners, turned in and tipped down onto the turntable.)
	for _, sd in { -1, 1 } do
		local lu = sd * (sw / 2 - 0.8)
		put({ n = "OwlLampYoke", s = "Block", y = sy + sh / 2 + 0.55, w = 0.18, h = 0.9, d = 1.0, c = "#2b2f36", m = "Metal", lod = "fine" }, lu, sv)
		put({ n = "OwlLampCan", s = "Cylinder", y = sy + sh / 2 + 0.9, w = 1.4, h = 1.0, d = 1.0, ry = HALF_PI + sd * 0.4, rz = -0.6, c = "#1c1f24", m = "Metal" }, lu, sv - 0.3)
		put({ n = "OwlLampLens", s = "Cylinder", y = sy + sh / 2 + 0.55, w = 0.12, h = 0.85, d = 0.85, ry = HALF_PI + sd * 0.4, rz = -0.6, c = "#fff4d8", m = "Neon", spot = "#fff4d8", soft = true }, lu - sd * 0.25, sv - 0.95)
	end
end

-- Folding chairs and a cooler where the crowd hangs out.
local function hangout(out: { Piece }, u: number, v: number, turn: number, seed: number)
	local put = placer(out, u, v, turn)
	local colours = { AfterDark.PINK, "#2e7d32", "#1565c0", "#ef6c00" }
	for k = 0, 1 do
		local cu = (k - 0.5) * 2.6
		local col = colours[1 + math.floor(hash(seed, k) * #colours)]
		put({ n = "OwlChairSeat", s = "Block", y = 1.5, w = 1.6, h = 0.12, d = 1.5, c = col, m = "Fabric" }, cu, 0)
		put({ n = "OwlChairBack", s = "Block", y = 2.5, w = 1.6, h = 1.8, d = 0.1, rx = -0.18, c = col, m = "Fabric" }, cu, 0.78)
		for _, a in { -0.72, 0.72 } do
			put({ n = "OwlChairLeg", s = "Block", y = 0.75, w = 0.1, h = 1.6, d = 0.1, rx = 0.35, c = "#b8bec5", m = "Metal", lod = "fine" }, cu + a, -0.3)
			put({ n = "OwlChairLeg", s = "Block", y = 0.75, w = 0.1, h = 1.6, d = 0.1, rx = -0.35, c = "#b8bec5", m = "Metal", lod = "fine" }, cu + a, 0.3)
			put({ n = "OwlChairArm", s = "Block", y = 2.05, w = 0.12, h = 0.12, d = 1.3, c = "#b8bec5", m = "Metal", lod = "fine" }, cu + a * 1.06, 0)
		end
	end
	put({ n = "OwlCooler", s = "Block", y = 0.75, w = 2.0, h = 1.5, d = 1.3, c = "#1e88e5", m = "SmoothPlastic", solid = true }, 0, -2.0)
	put({ n = "OwlCoolerLid", s = "Block", y = 1.6, w = 2.1, h = 0.22, d = 1.4, c = "#f4f4f2", m = "SmoothPlastic" }, 0, -2.0)
	put({ n = "OwlCoolerHandle", s = "Block", y = 1.85, w = 1.0, h = 0.12, d = 0.18, c = "#f4f4f2", m = "SmoothPlastic", lod = "fine" }, 0, -2.0)
	-- (Two cans on the lid.)
	for _, a in { -0.5, 0.35 } do
		put({ n = "OwlCan", s = "Cylinder", y = 1.98, w = 0.5, h = 0.32, d = 0.32, rz = HALF_PI, c = if a < 0 then "#e53935" else "#c0ca33", m = "Metal", lod = "fine" }, a, -2.0)
	end
end

-- String lights between two points (a sag in the middle): a dark wire with warm bulbs along it.
local function stringLights(out: { Piece }, u0: number, v0: number, y0: number, u1: number, v1: number, y1: number, seed: number)
	local n = math.max(4, math.floor(math.sqrt((u1 - u0) ^ 2 + (v1 - v0) ^ 2) / 1.6))
	local cols = { "#fff1c4", AfterDark.AMBER, "#ffd9f3", "#c9f6ff" }
	local last: { number }? = nil
	for i = 0, n do
		local t = i / n
		local u, v = u0 + (u1 - u0) * t, v0 + (v1 - v0) * t
		local y = y0 + (y1 - y0) * t - 1.6 * 4 * t * (1 - t)
		if last then
			local du, dv, dy = u - last[1], v - last[2], y - last[3]
			local len = math.sqrt(du * du + dv * dv + dy * dy)
			local flat = math.sqrt(du * du + dv * dv)
			table.insert(out, { n = "OwlLightWire", s = "Block", u = (u + last[1]) / 2, y = (y + last[3]) / 2, v = (v + last[2]) / 2, w = 0.06, h = 0.06, d = len, ry = math.atan2(du, dv), rx = -math.atan2(dy, flat), c = "#1b1b1f", m = "SmoothPlastic", lod = "fine" })
		end
		if i > 0 and i < n then
			table.insert(out, { n = "OwlBulb", s = "Ball", u = u, y = y - 0.25, v = v, w = 0.36, h = 0.36, d = 0.36, c = cols[1 + (i + seed) % #cols], m = "Neon", lod = "near" })
		end
		last = { u, v, y }
	end
end

-- ---- Each spot's layout ------------------------------------------------------------------------
-- Show cars: { u, v, turn, car (data.CARS id), paint, glow }, turn the way its nose points in the
-- spot's frame (0: toward +v). People: { u, v, turn, look }. Nova: { u, v, turn }.
export type Layout = {
	pieces: { Piece },
	cars: { { any } },
	people: { { any } },
	nova: { u: number, v: number, turn: number },
	towers: { { number } }, -- where the light towers stand (their tops' lights: client)
	music: { number }, -- { u, y, v } where the beat comes from (the speakers)
	stand: { u: number, v: number, turn: number, lift: number?, r: number }, -- Car of the Night's turntable (its middle)
}

-- The show cars' models and paints: tuners, muscle and a lowrider, each in a bold street paint and
-- an underglow from the crew's colours.
local SHOW = {
	{ "gtr", "#1e88e5", AfterDark.CYAN },
	{ "kitsune", "#f4f4f2", AfterDark.PINK },
	{ "miata", "#e53935", AfterDark.AMBER },
	{ "hayate", "#212121", AfterDark.CYAN },
	{ "charger", "#ff9800", AfterDark.AMBER },
	{ "raiden", "#7cb342", AfterDark.CYAN },
	{ "lowrider", "#00897b", AfterDark.PINK },
	{ "nightfall", "#263238", AfterDark.CYAN },
	{ "vette", "#fdd835", AfterDark.PINK },
	{ "kaze", "#d81b60", AfterDark.CYAN },
	{ "rally", "#1565c0", AfterDark.AMBER },
	{ "hellcat", "#37474f", AfterDark.PINK },
}

-- The crowd's looks (client/QuestFolk's townsfolk): street-meet clothes, hoodies and jackets.
AfterDark.LOOKS = {
	nova = { skin = "#8d5524", shirt = "#0f1424", pants = "#1c1c24", top = "jacket", coat = "#29d8ff", hair = "ponytail", hairColour = "#ff4fd8", glasses = true, pose = "hold" },
	owlA = { skin = "#f1c27d", shirt = "#212121", pants = "#263238", top = "hoodie", coat = "#29d8ff", hair = "short", hairColour = "#1b1b1b", pose = "hold" },
	owlB = { skin = "#c68642", shirt = "#ff4fd8", pants = "#1c1c24", top = "jacket", coat = "#1c1c24", hair = "bun", hairColour = "#2b1d17", pose = "hold" },
	owlC = { skin = "#e0ac69", shirt = "#ffb020", pants = "#37474f", top = "tee", hair = "cap", hairColour = "#3e2723", hatColour = "#0f1424", pose = "hold" },
	owlD = { skin = "#ffdbac", shirt = "#1565c0", pants = "#212121", top = "hoodie", coat = "#0f1424", hair = "curly", hairColour = "#c0392b", pose = "hold" },
	owlE = { skin = "#8d5524", shirt = "#f4f4f2", pants = "#1c1c24", top = "jacket", coat = "#263238", hair = "buzz", hairColour = "#111111", glasses = true, pose = "hold" },
	owlF = { skin = "#f1c27d", shirt = "#2e7d32", pants = "#3e4a59", top = "hoodie", coat = "#ff4fd8", hair = "long", hairColour = "#ffb020", pose = "hold" },
	owlG = { skin = "#c68642", shirt = "#0f1424", pants = "#455a64", top = "jacket", coat = "#ffb020", hair = "short", hairColour = "#1b1b1b", beard = "#1b1b1b", pose = "hold" },
	owlH = { skin = "#e0ac69", shirt = "#d81b60", pants = "#263238", top = "tee", hair = "ponytail", hairColour = "#4e342e", hold = "camera", pose = "hold" },
	owlI = { skin = "#8d5524", shirt = "#29d8ff", pants = "#263238", top = "tee", hair = "curly", hairColour = "#4e342e", hold = "camera", pose = "hold" },
}
-- Nova on the story's talk card (client/StoryTalk: a face, a name, one short line).
AfterDark.CAST = {
	nova = { name = "Nova", colour = AfterDark.CYAN, look = "nova" },
	blitz = { name = "Blitz", colour = AfterDark.CYAN, look = "owlA" },
	vex = { name = "Vex", colour = AfterDark.PINK, look = "owlB" },
	echo = { name = "Echo", colour = AfterDark.CYAN, look = "owlD" },
	talon = { name = "Talon", colour = AfterDark.AMBER, look = "owlG" },
	shade = { name = "Shade", colour = AfterDark.PINK, look = "owlE" },
}

-- What Nova says the first time you roll into a meet: who they are, what to do, what you win.
AfterDark.HELLO = {
	{ who = "nova", line = "Welcome to After Dark. I'm Nova. We're the Night Owls." },
	{ who = "nova", line = "We meet somewhere new every night. Find us after dark." },
	{ who = "nova", line = "Stop in the box out front. Outdrift my crew, or race them through the city." },
	{ who = "nova", line = "Beat all five Owls and I'll race you myself. Win, and my Nocturne is yours." },
	{ who = "nova", line = "Earn Rep to rank up. Every rank pays: gems, a title, glow, paint, an aura." },
}

local CROWD = { "owlA", "owlB", "owlC", "owlD", "owlE", "owlF", "owlG", "owlH" }

local function car(list: { { any } }, k: number, u: number, v: number, turn: number)
	local s = SHOW[(k - 1) % #SHOW + 1]
	table.insert(list, { u, v, turn, s[1], s[2], s[3] })
end

-- Three people in a ring round (u, v), facing in (one with a camera now and then).
local function group(list: { { any } }, u: number, v: number, seed: number, n: number?)
	local count = n or 3
	for k = 1, count do
		local a = (k / count) * math.pi * 2 + hash(seed, 1) * math.pi
		local r = 1.9 + hash(seed, k + 4) * 0.4
		local pu, pv = u + math.sin(a) * r, v + math.cos(a) * r
		table.insert(list, { pu, pv, a + math.pi, CROWD[1 + math.floor(hash(seed, k + 10) * #CROWD)] })
	end
end

local layouts: { [string]: Layout } = {}

-- THE ROOFTOP (frame: the roof deck's half away from the ramp, +v toward its far parapet; the
-- deck reaches about ±w/2 across and to +0.24 d past the middle).
local function roofLayout(s: any): Layout
	local L = s.lot
	local W, D = L.w, L.d
	local out: { Piece } = {}
	local cars, people = {}, {}
	-- (The deck's far parapet at v = D/2 - 0.26 D·... : the frame's middle sits 0.26 D off the lot's.)
	local farV = D / 2 - D * 0.26 - 1.2
	local nearV = -D * 0.26 + 8 -- just past the ramp's top hole (it ends 8 past the lot's middle)
	local edge = W / 2 - 1.2
	-- Show cars down both sides, noses to the parapets, a gap by the stair core (the corner away
	-- from the entrance: +u, far end; shared/Garage.core).
	local k = 0
	local v = nearV + 6
	while v < farV - 6 do
		-- (Short of the roof's lamp post in the far -u corner: shared/Garage, W/2 - 6 in, D/2 - 6 up.)
		if v < farV - 14 then
			k += 1
			car(cars, k, -(edge - 7), v, -HALF_PI)
		end
		if v < farV - 20 then
			k += 1
			car(cars, k, edge - 7, v, HALF_PI)
		end
		v += 11
	end
	-- The DJ's corner at the far end, its back to the parapet, the camper beside it.
	djBooth(out, -6, farV - 6, 0)
	table.insert(cars, { -18, farV - 7, HALF_PI, "camper", "#f4f1ea", AfterDark.CYAN, true })
	-- Light towers at the far corners and by the gantry.
	lightTower(out, -(edge - 3), farV - 3, math.pi - 0.6, 14, { AfterDark.CYAN, AfterDark.PINK, AfterDark.CYAN })
	lightTower(out, edge - 16, farV - 3, math.pi + 0.6, 14, { AfterDark.PINK, AfterDark.AMBER, AfterDark.PINK })
	-- The banner gantry over the way in from the ramp's top.
	gantry(out, 0, nearV, 0, math.min(W - 30, 40))
	-- Neon along the parapets' tops round the meet's half.
	local py = 3.4
	neon(out, -edge + 0.4, nearV - 4, -edge + 0.4, farV + 0.8, py, AfterDark.CYAN)
	neon(out, edge - 0.4, nearV - 4, edge - 0.4, farV - 20, py, AfterDark.PINK)
	neon(out, -edge + 0.4, farV + 0.8, edge - 14, farV + 0.8, py, AfterDark.CYAN)
	-- String lights from the gantry to the towers.
	stringLights(out, -18, nearV, 14, -(edge - 3), farV - 3, 13, 1)
	stringLights(out, 18, nearV, 14, edge - 16, farV - 3, 13, 2)
	-- Hangouts and the crowd.
	hangout(out, 14, farV - 14, math.pi + 0.3, 3)
	hangout(out, -24, nearV + 16, 0.4, 4)
	group(people, -26, nearV + 10, 11)
	group(people, 22, nearV + 20, 12)
	group(people, -26, farV - 22, 13, 2)
	group(people, 4, farV - 18, 14, 4)
	group(people, 22, farV - 30, 15, 2)
	-- Car of the Night's stand in the middle of the deck, its sign toward the far end.
	stand(out, people, 0, -6, 0, 0.6)
	return {
		pieces = out,
		cars = cars,
		people = people,
		nova = { u = 6, v = farV - 11, turn = math.pi },
		towers = { { -(edge - 3), farV - 3 }, { edge - 16, farV - 3 } },
		music = { -6, 5, farV - 6 },
		stand = { u = 0, v = -6, turn = 0, lift = 0.6, r = AfterDark.STAND_R },
	}
end

-- THE DOCKS (frame: along the south quay's apron, +v east from the way in; -u toward the water).
-- In this frame the quay's rail runs along v at u = -25.2 (the water past it), the cranes' rails at
-- u = -21 and u = 11 with their legs (bogies 2.4 by 4.4) at v = -19, -1, 17 and 35 on both, and
-- the floodlight masts stand at (25, -69) and (25, 33). So: a row of show cars along the water
-- inside the cranes' legs, three more past the landward legs, the crowd in the aisle between, the
-- DJ at the east end facing the way in and the gantry over the way in at the west end.
local function docksLayout(_s: Spot): Layout
	local out: { Piece } = {}
	local cars, people = {}, {}
	local k = 0
	-- Along the water (cars about 25 long, 11 wide at the size they're driven).
	for _, v in { -50, -24, 2, 28 } do
		k += 1
		car(cars, k, -13.5, v, if k % 2 == 0 then math.pi else 0)
	end
	-- Past the landward legs, clear of the masts.
	for _, v in { -46, -18 } do
		k += 1
		car(cars, k, 18.5, v, if k % 2 == 0 then math.pi else 0)
	end
	-- The DJ at the east end facing the way in (its front: the frame's -v), the camper parked on the
	-- landward side past the mast.
	djBooth(out, -4, 66, 0)
	table.insert(cars, { 18.5, 10, 0, "camper", "#f4f1ea", AfterDark.PINK, true })
	-- Car of the Night's stand on the landward side past the cranes' legs, its sign at its east end.
	stand(out, people, 19, 53, 0)
	lightTower(out, -16, 58, math.pi - 0.6, 14, { AfterDark.CYAN, AfterDark.PINK, AfterDark.CYAN })
	lightTower(out, 8, 60, math.pi + 0.6, 14, { AfterDark.AMBER, AfterDark.PINK, AfterDark.AMBER })
	gantry(out, -4, -62, 0, 30)
	stringLights(out, -19, -62, 14, -16, 58, 13, 3)
	stringLights(out, 11, -62, 14, 8, 60, 13, 4)
	-- Low barriers along the water's edge (just inside the cranes' water-side legs), neon along
	-- their tops.
	for i = 0, 8 do
		local v = -54 + i * 14
		table.insert(out, { n = "OwlBarrier", s = "Block", u = -23.4, y = 0.55, v = v, w = 0.8, h = 1.1, d = 14, c = "#f4f1ea", m = "Concrete", lod = "near", solid = true })
		table.insert(out, { n = "OwlBarrierStripe", s = "Block", u = -23.4, y = 0.75, v = v, w = 0.84, h = 0.25, d = 14.02, c = "#e53935", m = "SmoothPlastic", lod = "fine" })
	end
	neon(out, -23.4, -60, -23.4, 60, 1.3, AfterDark.CYAN)
	hangout(out, 2, 40, math.pi, 5)
	hangout(out, 0, -36, 0.2, 6)
	group(people, -3, -24, 21)
	group(people, 1, 6, 22, 4)
	group(people, -5, 22, 23, 2)
	group(people, 3, -8, 24, 3)
	group(people, -4, -48, 25, 2)
	group(people, 4, 24, 26, 2)
	group(people, -2, 52, 27, 3)
	return {
		pieces = out,
		cars = cars,
		people = people,
		nova = { u = 3, v = 54, turn = math.pi },
		towers = { { -16, 58 }, { 8, 60 } },
		music = { -4, 5, 66 },
		stand = { u = 19, v = 53, turn = 0, r = AfterDark.STAND_R },
	}
end

-- THE DINER (frame: out of the diner's front toward the highway, +v; the diner's front wall is at
-- v = -24, the flat forecourt reaches v = 22 and the paving |u| < 33.6; the forecourt's lamps
-- stand at (±31.6, 20)). The customers' cars are away for the night: the Night Owls' show cars
-- park nose in to the diner, the crowd in the aisle behind them, the DJ and the camper on the
-- left, the gantry over the way in from the frontage road.
local function dinerLayout(_s: Spot): Layout
	local out: { Piece } = {}
	local cars, people = {}, {}
	local k = 0
	for _, u in { -14, -2 } do
		k += 1
		car(cars, k, u, -10, math.pi)
	end
	-- Car of the Night's stand where two more show cars would park, its sign at the paving's
	-- east edge.
	stand(out, people, 16, -10, HALF_PI)
	-- The DJ facing into the lot (its front: +u), the camper parked behind it along the paving's
	-- edge.
	djBooth(out, -26, 9, -HALF_PI)
	table.insert(cars, { -29, -10, 0, "camper", "#f4f1ea", AfterDark.CYAN, true })
	-- Light towers by the gantry, lamps toward the diner; posts by the diner's corners for the
	-- string lights.
	lightTower(out, -24, 20, math.pi - 0.6, 14, { AfterDark.CYAN, AfterDark.PINK, AfterDark.CYAN })
	lightTower(out, 26, 18, math.pi + 0.6, 14, { AfterDark.AMBER, AfterDark.PINK, AfterDark.AMBER })
	for _, sd in { -1, 1 } do
		local pu = sd * 31
		table.insert(out, { n = "OwlPost", s = "Cylinder", u = pu, y = 5, v = -20, w = 10, h = 0.35, d = 0.35, rz = HALF_PI, c = "#2b2f36", m = "Metal", solid = true })
		table.insert(out, { n = "OwlPostFoot", s = "Block", u = pu, y = 0.15, v = -20, w = 1.6, h = 0.3, d = 1.6, c = "#3a3f47", m = "Metal" })
	end
	stringLights(out, -24, 20, 13, 31, -20, 10, 5)
	stringLights(out, 26, 18, 13, -31, -20, 10, 6)
	gantry(out, 0, 27, math.pi, 32)
	hangout(out, 14, 10, math.pi + 0.3, 7)
	group(people, -8, 6, 31)
	group(people, 4, 8, 32, 4)
	group(people, 24, 7, 33, 2)
	group(people, -2, 17, 34, 2)
	return {
		pieces = out,
		cars = cars,
		people = people,
		nova = { u = -16, v = 12, turn = 0.4 },
		towers = { { -24, 20 }, { 26, 18 } },
		music = { -26, 5, 9 },
		stand = { u = 16, v = -10, turn = HALF_PI, r = AfterDark.STAND_R },
	}
end

-- A spot's layout (built once, kept: a few hundred small tables).
function AfterDark.layout(s: Spot): Layout
	local got = layouts[s.id]
	if got then
		return got
	end
	local l = if s.id == "roof" then roofLayout(s) elseif s.id == "docks" then docksLayout(s) else dinerLayout(s)
	layouts[s.id] = l
	return l
end

-- ---- The drift box ----------------------------------------------------------------------------
-- Each spot's drift box: a marked bay in the street by the meet's way in, along the street, where
-- a Night Owl waits in their car. Stop in it and press DRIFT BATTLE: 3, 2, 1, then 30 seconds of
-- drifting anywhere with the Night Owl on your tail. Its sign beside it shows tonight's best.
--   box = { x, z (its middle), dx, dz (the way it points, flat, unit), sx, sz (its sign), y }
AfterDark.BOX_LONG = 26 -- studs along the street
AfterDark.BOX_WIDE = 12 -- and across
local function cityBox(cu: number, cv: number, du: number, dv: number, side: number, y: number): any
	local x, z = Metro.toWorld(cu, cv)
	local ax, az = Metro.toWorld(cu + du, cv + dv)
	local dx, dz = ax - x, az - z
	local l = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / l, dz / l
	-- (The sign: off the box's side (side +1: to the box's right, as you face along it), on the
	-- sidewalk past the kerb.)
	local rx, rz = -dz, dx
	return { x = x, z = z, dx = dx, dz = dz, sx = x + rx * side, sz = z + rz * side, y = y }
end
local function boxFor(s: any): any
	if s.id == "roof" then
		-- The street the car park's entrance opens on, its lane by the car park, past the entrance.
		local L = s.lot
		local edge = L.v + L.fv * L.d / 2
		local line, bd = edge, math.huge
		for _, v in Metro.V_LINES do
			if math.abs(v - edge) < bd then
				line, bd = v, math.abs(v - edge)
			end
		end
		local toLot = if L.v > line then 1 else -1
		local b = cityBox(L.u + 40, line + toLot * 6, 1, 0, 1, Metro.Y)
		-- (Which side's the car park's: the sign goes there, on its sidewalk.)
		local px, pz = Metro.toWorld(L.u + 40, line + toLot * (Metro.KERB + 4))
		b.sx, b.sz = px, pz
		return b
	elseif s.id == "docks" then
		-- The avenue past the harbour's way in, its lane by the harbour, north of the sign.
		local hu, hv = Metro.harbourBlock()
		local line = hu - Metro.STEP / 2
		local b = cityBox(line + 6, hv - 30, 0, 1, 1, Metro.Y)
		local px, pz = Metro.toWorld(line + Metro.KERB + 4, hv - 30)
		b.sx, b.sz = px, pz
		return b
	end
	-- The diner's frontage road, in front of the diner, the sign on its verge on the diner's side.
	local lot = s.lot
	local fu0 = MetroEdge.FRONTAGE * (if lot.fu > 0 then -1 else 1)
	local toLot = if lot.u < fu0 then -1 else 1
	local b = cityBox(fu0, lot.v + 34, 0, 1, 1, s.warp.y)
	local px, pz = Metro.toWorld(fu0 + toLot * (MetroEdge.STREET_HALF + 4), lot.v + 34)
	b.sx, b.sz = px, pz
	b.y = MetroEdge.sample(b.x, b.z).h
	return b
end
for _, sp in AfterDark.SPOTS do
	(sp :: any).box = boxFor(sp)
end

-- ---- The flyers ---------------------------------------------------------------------------------
-- Two fly-posting walls by each spot's drift box, on its sign's side of the street at the back of
-- the sidewalk (the diner's: on the frontage road's verge), facing the street; client/
-- AfterDarkFlyers pastes the flyers on them. FLYERS: how far along the street from the box's
-- middle (the way it points), clear of the car park's entrance, the harbour's gate and the
-- suburb street.
AfterDark.FLYERS = { roof = { 62, 112 }, docks = { 58, 98 }, diner = { -50, 62 } }
AfterDark.FLYER_BACK = 23 -- city: street middle to the wall's middle (the lots start at 27)
AfterDark.FLYER_VERGE = 19 -- the diner: frontage road middle to the wall's middle
-- { { x, y, z, nx, nz } }: each wall's foot (its middle) and the way its face looks.
function AfterDark.flyers(s: any): { { number } }
	local b = s.box
	local out = {}
	-- (The sign's side: from the box's middle toward its sign, square to the street.)
	local rx, rz = -b.dz, b.dx
	local side = if (b.sx - b.x) * rx + (b.sz - b.z) * rz > 0 then 1 else -1
	rx, rz = rx * side, rz * side
	for _, along in AfterDark.FLYERS[s.id] do
		local cx, cz = b.x + b.dx * along, b.z + b.dz * along
		local x, z, y
		if s.id == "diner" then
			x, z = cx + rx * AfterDark.FLYER_VERGE, cz + rz * AfterDark.FLYER_VERGE
			y = MetroEdge.sample(x, z).h
		else
			-- (The box's middle is 6 off the street's middle, toward the sign.)
			local off = AfterDark.FLYER_BACK - 6
			x, z = cx + rx * off, cz + rz * off
			y = Metro.Y + 0.3
		end
		table.insert(out, { x, y, z, -rx, -rz })
	end
	return out
end

-- Whether (x, z) is in a spot's drift box (a little slack round its lines).
function AfterDark.inBox(s: any, x: number, z: number): boolean
	local b = s.box
	local rx, rz = x - b.x, z - b.z
	local along = rx * b.dx + rz * b.dz
	local across = -rx * b.dz + rz * b.dx
	return math.abs(along) <= AfterDark.BOX_LONG / 2 + 3 and math.abs(across) <= AfterDark.BOX_WIDE / 2 + 3
end

-- ---- Drift battles ----------------------------------------------------------------------------
-- 30 seconds; points for every stud slid (a drift: going at least DRIFT_SPEED with the car's way
-- of going at least DRIFT_SLIP off its nose, as the story's drift duel, shared/StoryRace). Beat
-- the Night Owl's score to win. Your first battle each night is against Blitz; each win brings the
-- next, harder, Night Owl, up to Shade.
AfterDark.BATTLE = 30
AfterDark.COUNT = 3
AfterDark.STOP = 6 -- studs/s: stopped in the box
AfterDark.DRIFT_SPEED = 22
AfterDark.DRIFT_SLIP = math.rad(9)
AfterDark.POINTS = 2.5 -- points per stud slid
AfterDark.OWLS = {
	{ id = "blitz", name = "Blitz", look = "owlA", car = "kaze", paint = "#1e88e5", glow = AfterDark.CYAN, target = 400 },
	{ id = "vex", name = "Vex", look = "owlB", car = "miata", paint = "#ff4fd8", glow = AfterDark.PINK, target = 550 },
	{ id = "echo", name = "Echo", look = "owlD", car = "hayate", paint = "#f4f4f2", glow = AfterDark.CYAN, target = 700 },
	{ id = "talon", name = "Talon", look = "owlG", car = "gtr", paint = "#ffb020", glow = AfterDark.AMBER, target = 850 },
	{ id = "shade", name = "Shade", look = "owlE", car = "nightfall", paint = "#151826", glow = AfterDark.PINK, target = 1000 },
}
-- Which Night Owl you face, with this many drift wins tonight.
function AfterDark.owlFor(wins: number): any
	return AfterDark.OWLS[math.clamp(wins + 1, 1, #AfterDark.OWLS)]
end
-- Points for sliding `studs` (rounded down).
function AfterDark.points(studs: number): number
	return math.floor(studs * AfterDark.POINTS)
end

-- ---- Prizes (Kegan's, 2026-12-24: "Build it as shown") -----------------------------------------
-- A drift battle won: 800 coins and 60 XP, for the first five each night (more battles are for
-- fun and the board). Street Rep comes with each paid win; each rank pays once.
AfterDark.DRIFT_PRIZE = { coins = 800, xp = 60 }
AfterDark.PAID_A_NIGHT = 5
AfterDark.REP = { drift = 10 }
AfterDark.GLOW = { id = "owlviolet", name = "Owl Violet", color = "#9b5cff" }
AfterDark.PAINT = "midnightchrome" -- shared/Story.PAINTS (the paint shop's own colours)
AfterDark.AURA = "owleyes" -- shared/RollOdds.SECRET_AURAS (x1.3)
AfterDark.TITLE = "Night Owl"
AfterDark.RANKS = {
	{ name = "Regular", rep = 30, prize = { gems = 100, title = AfterDark.TITLE } },
	{ name = "Known", rep = 100, prize = { gems = 250, glow = "owlviolet" } },
	{ name = "Respected", rep = 200, prize = { gems = 500, paint = "midnightchrome" } },
	{ name = "Feared", rep = 350, prize = { gems = 750, aura = "owleyes" } },
}
AfterDark.NO_RANK = "Newcomer"
-- The rank this much Rep makes (0: none yet), and the next rank's needs (nil at the top).
function AfterDark.rankOf(rep: number): (number, any?)
	local n = 0
	for i, r in AfterDark.RANKS do
		if rep >= r.rep then
			n = i
		end
	end
	return n, AfterDark.RANKS[n + 1]
end
function AfterDark.rankName(n: number): string
	local r = AfterDark.RANKS[n]
	return if r then r.name else AfterDark.NO_RANK
end
-- How far from this rank to the next (0..1; 1 at the top).
function AfterDark.rankFill(rep: number): number
	local n, nxt = AfterDark.rankOf(rep)
	if not nxt then
		return 1
	end
	local from = if n > 0 then AfterDark.RANKS[n].rep else 0
	return math.clamp((rep - from) / (nxt.rep - from), 0, 1)
end

-- A player's record (server/AfterDark keeps it): Nova's hello heard, Rep, ranks paid, tonight's
-- night number and drift wins in it, their best drift ever; the rival races (shared/
-- AfterDarkRace): Night Owls beaten (in order), Nova beaten and her prize paid, the Owls paid again
-- on night rnight (bits), the last rival raced.
function AfterDark.clean(raw: any): any
	local r = if type(raw) == "table" then raw else {}
	local function num(v: any): number
		return if type(v) == "number" and v == v and v >= 0 and v < 1e12 then math.floor(v) else 0
	end
	return {
		hello = r.hello == true,
		rep = num(r.rep),
		paid = math.min(num(r.paid), #AfterDark.RANKS),
		night = num(r.night),
		wins = num(r.wins),
		best = num(r.best),
		beat = math.min(num(r.beat), #AfterDark.OWLS),
		nova = r.nova == true,
		novaPaid = r.novaPaid == true,
		rnight = num(r.rnight),
		rpaid = num(r.rpaid) % 64,
		last = math.min(num(r.last), #AfterDark.OWLS + 1),
	}
end

return AfterDark
