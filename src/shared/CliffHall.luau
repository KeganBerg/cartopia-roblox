--!strict
-- The cliff lab's way in and great hall (Dr. Halloran's gravity works, shut since 1986): the tunnel
-- behind the rock door, the hall with its steel road running up a wall to the ceiling, the five
-- experiments' gates, the gravity wheel, and six rooms up on a gallery. Pieces in shared/IslandKit's
-- shape round Landscape.LAB: u = world x from the mouth's middle, y over its floor, v = world z in
-- from the rock's face (so facing in, +u is on the left). What moves is client/CliffLab's.
-- tag: a piece the client changes (a gate's film, the wheel's sockets); steel: magnet wheels hold.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")

local Hall = {}

type Piece = { [string]: any }
type Out = { Piece }

local PI = math.pi
local HALF_PI = PI / 2
local hash = Kit.hash
local box: (...any) -> any, post: (...any) -> any, rod: (...any) -> any = Kit.box, Kit.post, Kit.rod

local CONC, CONC_L, CONC_D = "#8d929a", "#9ba0a8", "#747a83"
local ROCK = { "#6f7079", "#64666f", "#7b7b83", "#5d5f69" }
local STEEL, STEEL_D, IRON = "#6d7683", "#414955", "#2a3039"
local YELLOW, RUST = "#f2c230", "#9a5a34"
local WARM, VIOLET, BLUE = "#ffdca8", "#b06bff", "#4fc3ff"
local SOLID = { solid = true }

-- The five experiments, in their gates' order along the wall.
Hall.GATES = {
	{ id = "feather", n = "1", name = "FEATHER FIELD", c = "#58c8ff" },
	{ id = "magnet", n = "2", name = "MAGNET MILE", c = "#ffd23f" },
	{ id = "bounce", n = "3", name = "BOUNCE SHAFT", c = "#5be584" },
	{ id = "phase", n = "4", name = "PHASE MAZE", c = "#ff5d73" },
	{ id = "flip", n = "5", name = "FLIP TUNNEL", c = "#b06bff" },
}
Hall.W, Hall.H = 75, 125 -- half its width, and its height
Hall.V0, Hall.V1 = 70, 290 -- from the tunnel's end to its back wall
Hall.TUNNEL_W, Hall.TUNNEL_H = 16, 26
Hall.GATE_V = { 100, 140, 180, 220, 260 }
Hall.DECK = 40 -- the gallery's floor
Hall.WHEEL = { u = 0, y = 30, v = 268, r = 24 }
Hall.ROAD = { v = 190, half = 12, side = 62, top = 104, r = 24, from = 8, to = -26 } -- the steel road
Hall.UPSIDE = { u = -10, y = 104, v = 190 } -- where the sixth car hangs, wheels up
Hall.ROOMS = { "reception", "office", "lockers", "control", "canteen", "workshop" }
Hall.ROOM_V0, Hall.ROOM_LEN, Hall.ROOM_DEEP, Hall.ROOM_H = 86, 32, 30, 15
function Hall.roomV(i: number): number
	return Hall.ROOM_V0 + (i - 0.5) * Hall.ROOM_LEN
end

local function text(out: Out, n: string, u: number, y: number, v: number, w: number, h: number, ry: number, words: string, colour: string, extra: { [string]: any }?): Piece
	local p = box(out, n, "Block", u, y, v, w, h, 0.1, "#000000", nil, { t = 1, text = words, tc = colour, ts = "none", ry = ry, font = "LuckiestGuy" })
	for k, x in extra or ({} :: { [string]: any }) do
		p[k] = x
	end
	return p
end
-- The words' way on a wall: read from inside the hall, facing +u or -v.
local FACE_PU, FACE_NV = -HALF_PI, 0

-- Rough rock: slabs of it leaning a little in and out, overlapping, so it's no flat wall.
-- axis "v": a wall at u = at, running along v from a to b; "u": at v = at, along u; "roof": at y = at,
-- u from a to b and v from c to d. way: which side is behind it (+1, -1).
local function rockWall(out: Out, axis: string, at: number, a: number, b: number, y0: number, y1: number, way: number, seed: number, holes: { { number } }?)
	local S = 21
	local nu, ny = math.ceil((b - a) / S), math.ceil((y1 - y0) / S)
	local du, dy = (b - a) / nu, (y1 - y0) / ny
	for i = 1, nu do
		for j = 1, ny do
			local e, y = a + (i - 0.5) * du, y0 + (j - 0.5) * dy
			local open = false
			for _, h in holes or ({} :: { { number } }) do
				if e + du / 2 > h[1] and e - du / 2 < h[2] and y + dy / 2 > h[3] and y - dy / 2 < h[4] then
					open = true
				end
			end
			if not open then
				local r1, r2, r3 = hash(seed + i, j * 7), hash(seed + i * 3, j), hash(j * 5, seed + i)
				local deep = 12
				local off = at + way * (deep / 2 + 0.5 + 3.4 * r1)
				local c = ROCK[math.floor(r2 * #ROCK) + 1]
				local p
				if axis == "v" then
					p = box(out, "Rock", "Block", off, y, e, deep, dy + 6, du + 6, c, "Slate", { solid = true })
					p.rz, p.ry = (r2 - 0.5) * 0.24, (r3 - 0.5) * 0.24
				else
					p = box(out, "Rock", "Block", e, y, off, du + 6, dy + 6, deep, c, "Slate", { solid = true })
					p.rx, p.ry = (r2 - 0.5) * 0.24, (r3 - 0.5) * 0.24
				end
			end
		end
	end
end

local function rockRoof(out: Out, y: number, u0: number, u1: number, v0: number, v1: number, seed: number)
	local S = 25
	local nu, nv = math.ceil((u1 - u0) / S), math.ceil((v1 - v0) / S)
	for i = 1, nu do
		for j = 1, nv do
			local r1, r2, r3 = hash(seed + i, j * 7), hash(seed + i * 3, j), hash(j * 5, seed + i)
			local p = box(out, "RockRoof", "Block", u0 + (i - 0.5) * (u1 - u0) / nu, y + 7 + 3 * r1, v0 + (j - 0.5) * (v1 - v0) / nv, S + 6, 12, S + 6, ROCK[math.floor(r2 * #ROCK) + 1], "Slate", SOLID)
			p.rx, p.rz = (r2 - 0.5) * 0.22, (r3 - 0.5) * 0.22
		end
	end
end

Hall.rockWall, Hall.rockRoof, Hall.text = rockWall, rockRoof, text

-- A tube lamp in its bracket on a rib, upright, facing +u (side -1) or -u.
local function tube(out: Out, u: number, y: number, v: number, side: number, light: number?)
	box(out, "LampPlate", "Block", u, y, v, 0.5, 13.6, 2.6, IRON, "Metal")
	local p = post(out, "LampTube", u + side * 0.75, y - 6, v, 12, 1, WARM, "Neon")
	if light then
		p.light = { range = light, brightness = 1.1, colour = WARM }
	end
	for _, q in { -6.4, 6.4 } do
		box(out, "LampCap", "Block", u + side * 0.75, y + q * 1.02, v, 1.4, 0.8, 1.4, STEEL_D, "Metal", { lod = "fine" })
	end
end

-- ---- The tunnel -------------------------------------------------------------------------------------

function Hall.tunnel(): Out
	local out: Out = {}
	local W, H = Hall.TUNNEL_W, Hall.TUNNEL_H
	local len = Hall.V0 + 2
	local IN = 5.6 -- how far in from the rock's foot its walls start
	-- Its floor starts at the frame, level with the track.
	for i = 0, 5 do
		box(out, "TunnelFloor", "Block", 0, -1, IN - 0.6 + (i + 0.5) * (len - IN + 0.6) / 6, 2 * W, 2, (len - IN + 0.6) / 6 - 0.12, if i % 2 == 0 then CONC else CONC_L, "Concrete", SOLID)
	end
	-- Two steel doors across its far end ("leaf:-1" and "leaf:1"), which slide into the walls.
	for _, q in { -1, 1 } do
		local tag = `leaf:{q}`
		local v = Hall.V0 - 6
		local mid = q * W / 2
		box(out, "Leaf", "Block", mid, H / 2, v, W - 0.1, H - 0.3, 1.4, IRON, "SmoothPlastic", { tag = tag })
		for i = 0, 3 do
			box(out, "LeafPanel", "Block", mid, 3.6 + i * 6.2, v - 0.8, W - 2.6, 5, 0.4, if i % 2 == 0 then "#3b4452" else "#323a46", "SmoothPlastic", { tag = tag })
		end
		box(out, "LeafEdge", "Block", q * 0.75, H / 2, v - 0.85, 1.1, H - 0.8, 0.5, YELLOW, "Metal", { tag = tag })
		box(out, "LeafLamp", "Block", q * 3.2, H / 2 + 9, v - 1.1, 2.2, 0.9, 0.3, BLUE, "Neon", { tag = tag })
	end
	box(out, "TunnelBed", "Block", 0, -2.6, (IN + len) / 2, 2 * W + 6, 1.1, len - IN, CONC_D, "Concrete", SOLID)
	for _, q in { -1, 1 } do
		for i = 0, 3 do
			box(out, "TunnelWall", "Block", q * (W + 1.5), H / 2, IN + (i + 0.5) * (len - IN) / 4, 3, H, (len - IN) / 4 - 0.1, if i % 2 == 0 then CONC_L else CONC, "Concrete", SOLID)
		end
		box(out, "Kerb", "Block", q * (W - 1), 0.5, (IN + len) / 2, 2, 1, len - IN, CONC_D, "Concrete", SOLID)
		box(out, "KerbLine", "Block", q * (W - 1), 1.04, (IN + len) / 2, 0.7, 0.08, len - IN, YELLOW)
		rod(out, "Pipe", { q * (W - 1), H - 5, IN + 1 }, { q * (W - 1), H - 5, len }, 1.3, if q < 0 then RUST else STEEL, "Metal")
		rod(out, "Pipe", { q * (W - 0.9), H - 7, IN + 1 }, { q * (W - 0.9), H - 7, len }, 0.7, STEEL_D, "Metal", { lod = "fine" })
		for i = 0, 3 do
			local v = 9 + i * 18
			box(out, "TunnelRib", "Block", q * (W - 0.6), H / 2, v, 1.8, H, 2.4, STEEL_D, "Metal")
			local l = box(out, "TunnelLamp", "Block", q * (W - 0.5), 13, v + 7, 0.6, 1, 6, WARM, "Neon")
			if q < 0 and i == 1 then
				-- (One, well short of the steel doors: lit, they looked white from outside.)
				l.light = { range = 24, brightness = 0.7, colour = WARM }
			end
			box(out, "TunnelLampBack", "Block", q * (W - 0.15), 13, v + 7, 0.3, 1.9, 7, IRON, "Metal")
		end
	end
	box(out, "TunnelRoof", "Block", 0, H + 1.5, (IN + len) / 2, 2 * W + 6, 3, len - IN, CONC_D, "Concrete", SOLID)
	for i = 0, 3 do
		box(out, "TunnelBeam", "Block", 0, H - 0.7, 9 + i * 18, 2 * W - 3, 1.6, 2.4, STEEL_D, "Metal")
	end
	for i = 0, 5 do
		box(out, "LaneDash", "Block", 0, 0.05, 9 + i * 12, 1, 0.1, 5, YELLOW)
	end
	-- Round the mouth: a pale concrete frame (at night a dark steel one, with the rock's ragged edge
	-- over it, looked like a hole), back where the rock over it is
	-- higher than it is (it leans away: in front of IN the frame's corners stuck out of the snow).
	for _, q in { -1, 1 } do
		box(out, "MouthPost", "Block", q * (W + 1.45), H / 2 + 0.5, IN + 1, 3.3, H + 1, 2.6, CONC_L, "Concrete", SOLID)
		box(out, "MouthEdge", "Block", q * (W - 0.02), H / 2, IN - 0.4, 0.8, H, 0.5, YELLOW, "Metal")
	end
	-- (Concrete behind the frame, out to where the rock's whole: the opened rock's ragged edge left dark
	-- gaps beside it.)
	for _, q in { -1, 1 } do
		box(out, "MouthPack", "Block", q * (W + 4.6), (H + 6) / 2, IN + 3.2, 6, H + 6, 1.4, CONC, "Concrete", SOLID)
	end
	box(out, "MouthPack", "Block", 0, H + 4.4, IN + 3.25, 2 * W + 6, 3.4, 1.2, CONC, "Concrete", SOLID)
	box(out, "MouthLintel", "Block", 0, H + 1.4, IN + 1.05, 2 * W + 6.3, 2.6, 2.8, CONC_L, "Concrete", SOLID)
	return out
end

-- ---- The hall ---------------------------------------------------------------------------------------

local function gate(out: Out, g: any, v: number)
	local u = -Hall.W + 6 -- the housing's front face
	local W, H = 11, 19
	for _, q in { -1, 1 } do
		box(out, "GatePier", "Block", u - 4, H / 2 + 1, v + q * (W + 2), 8, H + 2, 4, CONC_D, "Concrete", SOLID)
		box(out, "GateNeon", "Block", u + 0.2, H / 2, v + q * (W + 0.45), 0.8, H + 1, 1, g.c, "Neon")
		for j = 0, 4 do
			box(out, "GateBolt", "Cylinder", u + 0.2, 2 + j * 4, v + q * (W + 2.8), 0.5, 0.8, 0.8, STEEL, "Metal", { lod = "fine" })
		end
	end
	box(out, "GateHead", "Block", u - 4, H + 5, v, 8, 6, 2 * W + 8, CONC_D, "Concrete", SOLID)
	box(out, "GateNeon", "Block", u + 0.2, H + 0.5, v, 0.8, 1, 2 * W + 2, g.c, "Neon")
	-- Its name on an enamel plate over it.
	box(out, "GatePlate", "Block", u + 0.25, H + 5, v, 0.5, 4, 2 * W + 2, "#f1ead6", "Metal")
	box(out, "GatePlateLine", "Block", u + 0.52, H + 3.3, v, 0.06, 0.28, 2 * W + 0.8, g.c)
	text(out, "GateName", u + 0.62, H + 5.25, v, 2 * W, 3, FACE_PU, g.name, "#26303c")
	-- The film of light across it, and the dark way on behind.
	box(out, "GateBack", "Block", u - 5.2, H / 2, v, 0.6, H, 2 * W, "#0b0f16", "SmoothPlastic", SOLID)
	box(out, "GateSill", "Block", u - 3, 0.1, v, 6, 0.2, 2 * W, IRON, "DiamondPlate")
	box(out, "GateFilm", "Block", u - 1.2, H / 2, v, 0.2, H, 2 * W, g.c, "ForceField", { t = 0.35, tag = "film:" .. g.id })
	text(out, "GateNumber", u - 1.4, H / 2, v, 12, 12, FACE_PU, g.n, "#ffffff", { glow = true, tag = "number:" .. g.id })
	local l = box(out, "GateGlow", "Block", u + 4, 6, v, 0.2, 0.2, 0.2, g.c, nil, { t = 1 })
	l.light = { range = 26, brightness = 1.3, colour = g.c }
	-- Painted lines leading in.
	for _, q in { -1, 1 } do
		box(out, "GateLine", "Block", u + 11, 0.05, v + q * W, 20, 0.1, 0.8, g.c)
	end
end

local function crate(out: Out, u: number, v: number, s: number, ry: number, y: number?)
	local y0 = y or 0
	local c, sn = math.cos(ry), math.sin(ry)
	local function at(n: string, du: number, dy: number, dv: number, w: number, h: number, d: number, col: string, m: string, solid: boolean?)
		box(out, n, "Block", u + du * c + dv * sn, y0 + dy, v - du * sn + dv * c, w, h, d, col, m, { ry = ry, solid = solid, lod = if solid then nil else "fine" })
	end
	at("Crate", 0, s / 2, 0, s, s, s, "#a8743f", "WoodPlanks", true)
	for _, q in { -1, 1 } do
		at("CrateBand", 0, s / 2 + q * (s / 2 - 0.5), 0, s + 0.3, 0.9, s + 0.3, IRON, "Metal")
		at("CratePost", q * (s / 2 - 0.34), s / 2, s / 2, 0.8, s - 1.8, 0.4, "#8a5c30", "Wood")
		at("CratePost", q * (s / 2 - 0.34), s / 2, -s / 2, 0.8, s - 1.8, 0.4, "#8a5c30", "Wood")
	end
end

local function drum(out: Out, u: number, v: number, c: string, y0: number?)
	local at = y0 or 0
	post(out, "Drum", u, at, v, 6, 4, c, "Metal", SOLID)
	for _, y in { 0.2, 2.1, 3.9, 5.8 } do
		post(out, "DrumHoop", u, at + y - 0.15, v, 0.3, 4.2, STEEL, "Metal", { lod = "fine" })
	end
	post(out, "DrumCap", u + 1, at + 6, v, 0.25, 0.8, IRON, "Metal", { lod = "fine" })
end

local function reel(out: Out, u: number, v: number)
	for _, q in { -1.8, 1.8 } do
		local p = box(out, "Reel", "Cylinder", u, 3.5, v + q, 0.5, 7, 7, "#9a6b3c", "Wood", SOLID)
		p.ry = HALF_PI
	end
	for i, q in { -1.1, 0, 1.1 } do
		local p = box(out, "ReelCable", "Cylinder", u, 3.5, v + q, 1.1, 5.2 - i % 2 * 0.3, 5.2 - i % 2 * 0.3, "#1e252d")
		p.ry = HALF_PI
	end
end

function Hall.hall(): Out
	local out: Out = {}
	local W, H, V0, V1 = Hall.W, Hall.H, Hall.V0, Hall.V1
	-- Floor: poured slabs with dark joints.
	box(out, "HallBed", "Block", 0, -2.7, (V0 + V1) / 2, 2 * W + 24, 1.4, V1 - V0 + 20, IRON, "Concrete", SOLID)
	for i = 0, 5 do
		for j = 0, 7 do
			local du, dv = 2 * W / 6, (V1 - V0) / 8
			local c = ({ CONC, CONC_L, "#868b93" })[math.floor(hash(i + 3, j + 9) * 3) + 1]
			box(out, "HallFloor", "Block", -W + (i + 0.5) * du, -1, V0 + (j + 0.5) * dv, du - 0.25, 2, dv - 0.25, c, "Concrete", SOLID)
		end
	end
	-- Rock all round, the tunnel's end and the rooms' fronts let into it.
	rockWall(out, "v", W, V0 - 4, V1 + 4, 0, H, 1, 11)
	rockWall(out, "v", -W, V0 - 4, V1 + 4, Hall.DECK + Hall.ROOM_H + 11, H, -1, 23)
	rockWall(out, "u", V1, -W, W, 0, H, 1, 37)
	rockWall(out, "u", V0, -W, W, Hall.TUNNEL_H + 12, H, -1, 51)
	for _, q in { -1, 1 } do
		box(out, "EndWall", "Block", q * (Hall.TUNNEL_W + W) / 2 + q * 1.5, 19, V0 - 1.5, W - Hall.TUNNEL_W - 1, 38, 5, CONC_D, "Concrete", SOLID)
	end
	box(out, "EndWall", "Block", 0, (Hall.TUNNEL_H + 38) / 2, V0 - 1.5, 2 * Hall.TUNNEL_W + 4, 38 - Hall.TUNNEL_H, 5, CONC_D, "Concrete", SOLID)
	-- Behind the gates, under the gallery: plain concrete.
	box(out, "GateWall", "Block", -W - 1.4, Hall.DECK / 2 - 0.6, (V0 + V1) / 2, 4, Hall.DECK - 1.2, V1 - V0 + 6, "#7f858e", "Concrete", SOLID)
	rockRoof(out, H, -W - 6, W + 6, V0 - 6, V1 + 6, 71)
	-- Six concrete ribs, wall to roof to wall.
	for k = 0, 5 do
		local v = 80 + 40 * k
		for _, q in { -1, 1 } do
			if q > 0 then
				for j = 0, 4 do
					box(out, "Rib", "Block", W - 4, 12.5 + j * 25, v, 8, 25, 8, if (j + k) % 2 == 0 then CONC_L else CONC, "Concrete", SOLID)
				end
			else
				-- On the rooms' side it stops under the deck and starts again over them, so the walk is clear.
				local top = Hall.DECK + Hall.ROOM_H + 3
				box(out, "Rib", "Block", 4 - W, (Hall.DECK - 1) / 2, v, 8, Hall.DECK - 1, 8, CONC_L, "Concrete", SOLID)
				for j = 0, 2 do
					local tall = (H - top) / 3
					box(out, "Rib", "Block", 4 - W, top + (j + 0.5) * tall, v, 8, tall, 8, if (j + k) % 2 == 0 then CONC_L else CONC, "Concrete", SOLID)
				end
				box(out, "RibCorbel", "Block", 4.4 - W, top + 0.4, v, 9.6, 1.6, 9.6, CONC_D, "Concrete", SOLID)
			end
			box(out, "RibFoot", "Block", q * (W - 4.5), 1, v, 10.5, 2, 10.5, CONC_D, "Concrete", SOLID)
			local haunch = box(out, "RibHaunch", "Block", q * (W - 13), H - 12, v, 16, 5, 7.4, CONC, "Concrete")
			haunch.rz = -q * PI / 4
		end
		box(out, "RibBeam", "Block", 0, H - 3.4, v, 2 * W - 8, 7, 7.7, CONC, "Concrete", SOLID)
		tube(out, W - 8.3, 14, v, -1, 46)
		if k > 0 then
			tube(out, -W + 8.3, 30, v, 1)
		end
		-- High bay lamps hanging off each beam.
		for _, u in { -38, 38 } do
			if not (u > 0 and v == 200) then
				rod(out, "LampRod", { u, H - 7, v }, { u, H - 15, v }, 0.3, IRON, "Metal")
				post(out, "LampShade", u, H - 18, v, 3, 7, "#3f6b57", "Metal")
				local l = post(out, "LampBulb", u, H - 18.6, v, 0.8, 5.4, WARM, "Neon")
				if k % 2 == 0 then
					l.light = { range = 60, brightness = 1.2, colour = WARM }
				end
			end
		end
	end
	-- Lane paint: in from the tunnel to a turning circle.
	for i = 0, 5 do
		box(out, "LaneDash", "Block", 0, 0.05, V0 + 8 + i * 11, 1.2, 0.1, 6, YELLOW)
	end
	for i = 0, 27 do
		local a = i / 28 * 2 * PI
		local p = box(out, "TurnRing", "Block", 24 * math.sin(a), 0.05, 172 + 24 * math.cos(a), 2 * 24 * math.tan(PI / 28) + 0.1, 0.1, 0.9, YELLOW)
		p.ry = a
	end
	for i, g in Hall.GATES do
		gate(out, g, Hall.GATE_V[i])
	end
	-- The works' name, painted big and worn on the back wall's band.
	box(out, "NameBand", "Block", 0, 66, V1 - 1.6, 104, 13, 2, "#e8dfc8", "Concrete")
	box(out, "NameLine", "Block", 0, 60.6, V1 - 2.7, 100, 0.8, 0.3, VIOLET)
	box(out, "NameLine", "Block", 0, 71.4, V1 - 2.7, 100, 0.8, 0.3, "#ff8a3c")
	text(out, "WorksName", 0, 66, V1 - 2.75, 96, 8.5, FACE_NV, "HALLORAN GRAVITY WORKS", "#37404c")
	-- Stores along the left wall.
	crate(out, 57, 92, 9, 0.12)
	crate(out, 57, 103, 7, -0.2)
	crate(out, 56.6, 92.4, 6, 0.5, 9)
	crate(out, 46, 94, 6, 0.3)
	drum(out, 47, 102, "#2f7fb0")
	drum(out, 51.6, 104.6, "#2f7fb0")
	drum(out, 47.4, 107, "#c4542f")
	reel(out, 58, 118)
	reel(out, 57, 134)
	crate(out, 58, 146, 8, 0.05)
	drum(out, 57, 155, "#c4542f")
	-- Ducts and pipes up on the left wall, and a cable tray.
	local runs: { { any } } = { { 34, 3.4, STEEL }, { 39, 2.2, RUST }, { 42.5, 1.4, "#3f6b57" } }
	for _, d in runs do
		rod(out, "WallPipe", { W - 9.5, d[1], V0 + 2 }, { W - 9.5, d[1], Hall.ROAD.v - 15 }, d[2], d[3], "Metal")
		rod(out, "WallPipe", { W - 9.5, d[1], Hall.ROAD.v + 15 }, { W - 9.5, d[1], V1 - 1 }, d[2], d[3], "Metal")
		for _, v in { 100, 140, 220, 260 } do
			post(out, "PipeBand", W - 9.5, d[1] - 0.4, v, 0.8, d[2] + 0.6, STEEL_D, "Metal", { lod = "fine" }).ry = HALF_PI
			box(out, "PipeArm", "Block", W - 4.7, d[1], v, 9.6, 0.5, 0.5, STEEL_D, "Metal", { lod = "fine" })
		end
	end
	return out
end

-- The steel road: along the floor, up the left wall, over onto the ceiling, where the sixth car hangs.
-- Each piece's top (y) is the driving side.
function Hall.road(): Out
	local out: Out = {}
	local R = Hall.ROAD
	local function plate(x: number, y: number, len: number, a: number, k: number)
		local nx, ny = -math.sin(a), math.cos(a)
		local p = box(out, "SteelRoad", "Block", x - nx * 0.5, y - ny * 0.5, R.v, len, 1, 2 * R.half, "#223043", "DiamondPlate", { solid = true, steel = true })
		p.rz = a
		for _, q in { -1, 1 } do
			local e = box(out, "RoadEdge", "Block", x + nx * 0.04, y + ny * 0.04, R.v + q * (R.half - 0.7), len, 0.08, 0.9, BLUE, "Neon")
			e.rz = a
		end
		if k % 2 == 0 then
			local s = box(out, "RoadRung", "Block", x + nx * 0.03, y + ny * 0.03, R.v, 0.8, 0.06, 2 * R.half - 4, BLUE, "Neon")
			s.rz = a
		end
	end
	local k = 0
	local function straight(x0: number, y0: number, x1: number, y1: number)
		local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		local n = math.max(math.round(len / 7), 1)
		local a = math.atan2(y1 - y0, x1 - x0)
		for i = 1, n do
			k += 1
			local t = (i - 0.5) / n
			plate(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, len / n + 0.02, a, k)
		end
	end
	local function bend(cx: number, cy: number, from: number)
		local n = 12
		for i = 1, n do
			k += 1
			local a = from + (i - 0.5) / n * HALF_PI
			plate(cx + R.r * math.cos(a), cy + R.r * math.sin(a), 2 * R.r * math.tan(HALF_PI / n / 2) + 0.12, a + HALF_PI, if i % 3 == 0 then 0 else 1)
		end
	end
	straight(R.from, 0.25, R.side - R.r, 0.25)
	bend(R.side - R.r, R.r + 0.25, -HALF_PI)
	straight(R.side, R.r + 0.25, R.side, R.top - R.r)
	bend(R.side - R.r, R.top - R.r, 0)
	straight(R.side - R.r, R.top, R.to, R.top)
	-- Its two ends, finished: a striped ramp up onto it off the floor, and up on the ceiling a
	-- buffer with a lamp at each side.
	local on = box(out, "RoadRamp", "Wedge", R.from - 2.2, 0.12, R.v, 2 * R.half, 0.25, 4.4, YELLOW, "DiamondPlate")
	on.ry = HALF_PI
	box(out, "RoadBuffer", "Block", R.to - 0.9, R.top - 1.6, R.v, 1.8, 4.4, 2 * R.half + 1, YELLOW, "Metal")
	for _, q in { -1, 1 } do
		box(out, "RoadBufferPost", "Block", R.to - 0.6, R.top + 4, R.v + q * (R.half - 1), 1.6, 9, 1.6, STEEL_D, "Metal")
		box(out, "RoadBufferLamp", "Ball", R.to - 1, R.top - 4.6, R.v + q * (R.half - 1), 1.6, 1.6, 1.6, BLUE, "Neon")
	end
	-- What holds it: brackets to the wall, hangers from the roof.
	for _, y in { 32, 52, 72 } do
		for _, q in { -7, 7 } do
			rod(out, "RoadBracket", { R.side + 0.9, y, R.v + q }, { Hall.W + 2, y + 3, R.v + q }, 1, STEEL_D, "Metal")
		end
	end
	for _, u in { 30, 8, -16 } do
		for _, q in { -9, 9 } do
			rod(out, "RoadHanger", { u, R.top + 0.8, R.v + q }, { u, Hall.H + 3, R.v + q }, 0.9, STEEL_D, "Metal")
		end
		box(out, "RoadBeam", "Block", u, R.top + 1.7, R.v, 1.4, 1.4, 2 * R.half, STEEL_D, "Metal")
	end
	return out
end

-- The gravity wheel at the hall's back: two rings on a pedestal, five sockets round the outer one.
-- Sockets are tagged "socket:1" .. "socket:5", clockwise from the top.
function Hall.wheel(): Out
	local out: Out = {}
	local C = Hall.WHEEL
	local function ring(n: string, r: number, thick: number, deep: number, c: string, m: string, count: number, dv: number, tag: string?)
		for i = 0, count - 1 do
			local a = i / count * 2 * PI
			local p = box(out, n, "Block", C.u + r * math.sin(a), C.y + r * math.cos(a), C.v + dv, 2 * (r + thick / 2) * math.tan(PI / count) + 0.05, thick, deep, c, m, { tag = tag })
			p.rz = -a
		end
	end
	ring("WheelRim", C.r, 3, 4, STEEL_D, "Metal", 32, 0)
	ring("WheelGlow", C.r, 0.8, 0.4, VIOLET, "Neon", 32, -2.1, "glow")
	ring("WheelInner", C.r - 7, 1.8, 3, STEEL, "Metal", 28, 0)
	ring("WheelGlow", C.r - 7, 0.6, 0.4, VIOLET, "Neon", 28, -1.6, "glow")
	for i = 0, 9 do
		local a = (i + 0.5) / 10 * 2 * PI
		rod(out, "WheelSpoke", { C.u + (C.r - 6.4) * math.sin(a), C.y + (C.r - 6.4) * math.cos(a), C.v }, { C.u + (C.r - 1.4) * math.sin(a), C.y + (C.r - 1.4) * math.cos(a), C.v }, 0.9, STEEL, "Metal")
	end
	for i = 1, 5 do
		local a = (i - 1) / 5 * 2 * PI
		local u, y = C.u + C.r * math.sin(a), C.y + C.r * math.cos(a)
		local cup = box(out, "Socket", "Cylinder", u, y, C.v - 2.4, 2.4, 6, 6, IRON, "Metal")
		cup.ry = HALF_PI
		local lip = box(out, "SocketLip", "Cylinder", u, y, C.v - 3.5, 0.6, 5, 5, STEEL, "Metal")
		lip.ry = HALF_PI
		local eye = box(out, "SocketEye", "Cylinder", u, y, C.v - 3.8, 0.3, 3.8, 3.8, "#10151d", "SmoothPlastic", { tag = "socket:" .. i })
		eye.ry = HALF_PI
	end
	-- Two floodlights at its foot, on whether it's awake or not.
	for _, q in { -1, 1 } do
		box(out, "FloodBox", "Block", C.u + q * 18, 1.1, C.v - 9, 3.4, 2.2, 2.2, IRON, "Metal")
		local f = box(out, "FloodLamp", "Block", C.u + q * 18, 2.4, C.v - 9, 2.8, 0.4, 1.6, WARM, "Neon")
		f.light = { range = 60, brightness = 2.2, colour = WARM }
	end
	-- Its pedestal, with feet and hazard edges.
	box(out, "WheelFoot", "Block", C.u, 2, C.v, 26, 4, 14, CONC_D, "Concrete", SOLID)
	box(out, "WheelFootEdge", "Block", C.u, 4.05, C.v, 26.3, 0.5, 14.3, YELLOW, "Metal")
	for _, q in { -1, 1 } do
		local leg = box(out, "WheelLeg", "Block", C.u + q * 9.5, 7, C.v, 3, 9, 6, STEEL_D, "Metal", SOLID)
		leg.rz = q * 0.5
	end
	local l = box(out, "WheelLight", "Block", C.u, C.y, C.v - 6, 0.2, 0.2, 0.2, VIOLET, nil, { t = 1, tag = "wheelLight" })
	l.light = { range = 60, brightness = 1.4, colour = VIOLET }
	-- The desk in front where the cores go in.
	box(out, "Desk", "Block", C.u, 1.7, C.v - 18, 12, 3.4, 4, STEEL_D, "Metal", SOLID)
	local top = box(out, "DeskTop", "Block", C.u, 3.8, C.v - 18.4, 12.6, 0.5, 5, STEEL, "Metal")
	top.rx = -0.3
	for i = 1, 5 do
		local p = post(out, "DeskLamp", C.u - 5 + (i - 1) * 2.5, 4, C.v - 18.6, 0.3, 1.5, "#10151d", "SmoothPlastic", { tag = "desk:" .. i })
		p.rx = 0
	end
	return out
end

-- ---- The gallery and its six rooms --------------------------------------------------------------------

local function rail(out: Out, a: { number }, b: { number })
	for _, y in { 1.6, 3.2 } do
		rod(out, "Rail", { a[1], a[2] + y, a[3] }, { b[1], b[2] + y, b[3] }, if y > 3 then 0.4 else 0.25, YELLOW, "Metal")
	end
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	local n = math.max(math.round(len / 8), 1)
	for i = 0, n do
		local t = i / n
		post(out, "RailPost", a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, 3.3, 0.35, YELLOW, "Metal")
	end
end

function Hall.gallery(): Out
	local out: Out = {}
	local W, D, V0, V1 = Hall.W, Hall.DECK, Hall.V0, Hall.V1
	local edge = -W + 16 -- the deck's open edge
	-- The deck: grating panels along the rooms, and across the tunnel's end to the stairs.
	local n = 7
	for i = 1, n do
		local len = (V1 - V0) / n
		box(out, "Deck", "Block", (-W + 1 + edge) / 2, D - 0.5, V0 + (i - 0.5) * len, edge + W - 1, 1, len - 0.1, "#59626e", "DiamondPlate", SOLID)
	end
	local over = V0 + 8 -- how far the front walk stands out
	box(out, "Deck", "Block", (edge + 6) / 2, D - 0.5, (V0 + over) / 2 + 0.6, 6 - edge, 1, over - V0 - 1.2, "#59626e", "DiamondPlate", SOLID)
	box(out, "DeckEdge", "Block", edge + 0.2, D - 0.9, (over + V1) / 2, 0.5, 2, V1 - over, YELLOW, "Metal")
	for i, v in Hall.GATE_V do
		-- Brackets under it, between the gates.
		local b = v + 20
		if i < 5 then
			rod(out, "DeckBrace", { -W + 8, D - 12, b }, { edge - 1, D - 1.2, b }, 1.1, STEEL_D, "Metal")
		end
	end
	rail(out, { edge, D, over }, { edge, D, V1 - 3 })
	rail(out, { edge, D, over }, { 6, D, over })
	-- Stairs: 40 steps down the front wall, on the left of the way in.
	local steps, run = 40, 60
	for i = 1, steps do
		box(out, "Step", "Block", 6 + (i - 0.5) * run / steps, D - i * D / (steps + 1) - 0.25, V0 + 4.6, run / steps + 0.5, 0.5, 6.6, "#6a7482", "DiamondPlate")
	end
	-- (What feet walk on: one smooth ramp just under the treads.)
	local slope = math.atan2(D, run)
	local ramp = box(out, "StairRamp", "Block", 6 + run / 2 - 0.5 * math.sin(slope), D / 2 - 0.5 * math.cos(slope), V0 + 4.6, math.sqrt(D * D + run * run) + 1, 1, 6.6, STEEL_D, "Metal", { solid = true, t = 1 })
	ramp.rz = -slope
	for _, q in { 1.5, 7.7 } do
		local s = box(out, "Stringer", "Block", 6 + run / 2, D / 2 - 1.1, V0 + q, math.sqrt(D * D + run * run), 1.5, 0.5, STEEL_D, "Metal")
		s.rz = -slope
	end
	rail(out, { 6, D, over }, { 6 + run, 0, over })
	return out
end

-- One room's shell: floor, back and sides of plaster over concrete, a glazed front with a doorway.
local function shell(out: Out, i: number, wall: string, trim: string, floorC: string, floorM: string): (number, number, number)
	local D, L, deep, h = Hall.DECK, Hall.ROOM_LEN, Hall.ROOM_DEEP, Hall.ROOM_H
	local v = Hall.roomV(i)
	local front = -Hall.W
	local mid = front - deep / 2
	box(out, "RoomFloor", "Block", mid + 0.5, D - 0.5, v, deep + 1, 1, L - 0.05, floorC, floorM, SOLID)
	box(out, "RoomRoof", "Block", mid + 1, D + h + 0.5, v, deep + 4, 1, L, "#d9d5c8", "SmoothPlastic", SOLID)
	box(out, "RoomBack", "Block", front - deep - 0.5, D + h / 2, v, 1, h, L, wall, "SmoothPlastic", SOLID)
	for _, q in { -1, 1 } do
		box(out, "RoomSide", "Block", mid, D + h / 2, v + q * (L / 2 - 0.35), deep, h, 0.7, wall, "SmoothPlastic", SOLID)
		box(out, "RoomDado", "Block", mid, D + 1.9, v + q * (L / 2 - 0.8), deep - 0.4, 3.8, 0.2, trim, "SmoothPlastic")
	end
	box(out, "RoomDado", "Block", front - deep + 0.1, D + 1.9, v, 0.2, 3.8, L - 1.8, trim, "SmoothPlastic")
	-- The front: a doorway at the near end, then a sill and glass.
	local a, b = v - L / 2, v + L / 2
	local door = a + 7
	box(out, "FrontPost", "Block", front, D + h / 2, a + 0.9, 1.4, h, 1.8, STEEL_D, "Metal", SOLID)
	box(out, "FrontPost", "Block", front, D + h / 2, door + 0.6, 1.4, h, 1.2, STEEL_D, "Metal", SOLID)
	box(out, "FrontPost", "Block", front, D + h / 2, b - 0.9, 1.4, h, 1.8, STEEL_D, "Metal", SOLID)
	box(out, "FrontHead", "Block", front, D + h - 1.4, v, 1.2, 2.8, L - 3.6, STEEL_D, "Metal", SOLID)
	box(out, "FrontSill", "Block", front, D + 1.7, (door + b) / 2 - 0.15, 1.2, 3.4, b - door - 3.1, wall, "SmoothPlastic", SOLID)
	box(out, "FrontLedge", "Block", front, D + 3.55, (door + b) / 2 - 0.15, 1.8, 0.3, b - door - 3.1, STEEL, "Metal")
	box(out, "FrontGlass", "Block", front, D + 7.95, (door + b) / 2 - 0.15, 0.2, 8.5, b - door - 3.1, "#bfe4ef", "Glass", { t = 0.72, solid = true })
	for k = 1, 2 do
		box(out, "Mullion", "Block", front, D + 7.95, door + 1.2 + k * (b - door - 3) / 3, 0.5, 8.5, 0.5, STEEL_D, "Metal")
	end
	-- A rail along the dado, a radiator under the glass, a panelled ceiling.
	for _, q in { -1, 1 } do
		box(out, "DadoRail", "Block", mid, D + 3.9, v + q * (L / 2 - 0.85), deep - 0.4, 0.3, 0.35, "#e9e5da", "Wood")
	end
	box(out, "DadoRail", "Block", front - deep + 0.15, D + 3.9, v, 0.35, 0.3, L - 1.9, "#e9e5da", "Wood")
	for k = 0, 9 do
		box(out, "Radiator", "Block", front - 0.95, D + 1.6, v + 3 + k * 0.62, 0.55, 2.3, 0.46, "#e9e5da", "Metal", { lod = "fine" })
	end
	box(out, "RadiatorRail", "Block", front - 0.9, D + 1.6, v + 5.8, 0.3, 0.3, 6.6, "#d2cdbf", "Metal", { lod = "fine" })
	for k = 1, 3 do
		box(out, "CeilingBatten", "Block", mid, D + h - 0.12, v - L / 2 + k * L / 4, deep - 0.4, 0.24, 0.5, "#bcb7a8", "Wood", { lod = "fine" })
		box(out, "CeilingBatten", "Block", front - k * deep / 4, D + h - 0.1, v, 0.5, 0.2, L - 1.8, "#bcb7a8", "Wood", { lod = "fine" })
	end
	-- A strip lamp down the middle.
	box(out, "RoomLampBox", "Block", mid, D + h - 0.4, v, 2.2, 0.8, 16, "#e9e5da", "Metal")
	local l = box(out, "RoomLamp", "Block", mid, D + h - 0.9, v, 1.4, 0.3, 15, "#fff0d2", "Neon")
	l.light = { range = 26, brightness = 1.1, colour = "#ffe3b8" }
	return v, mid, front - deep
end

local function desk(out: Out, u: number, y: number, v: number, w: number, d: number, top: string)
	box(out, "DeskTop", "Block", u, y + 3.05, v, d, 0.35, w, top, "Wood", SOLID)
	for _, q in { -1, 1 } do
		box(out, "DeskDrawers", "Block", u, y + 1.45, v + q * (w / 2 - 1.1), d - 0.5, 2.85, 1.9, "#6b7480", "Metal", SOLID)
		for j = 0, 2 do
			box(out, "DrawerPull", "Block", u + d / 2 - 0.2, y + 0.7 + j * 0.85, v + q * (w / 2 - 1.1), 0.15, 0.15, 0.8, STEEL, "Metal", { lod = "fine" })
		end
	end
end

-- A swivel chair facing the way of angle ry (0: facing -v).
local function chair(out: Out, u: number, y: number, v: number, ry: number, c: string)
	post(out, "ChairStem", u, y + 0.3, v, 1.5, 0.35, STEEL_D, "Metal")
	post(out, "ChairFoot", u, y, v, 0.3, 2.2, IRON, "Metal")
	box(out, "ChairSeat", "Block", u, y + 1.95, v, 2, 0.4, 2, c, "Fabric", { ry = ry, solid = true })
	box(out, "ChairBack", "Block", u + 0.95 * math.sin(ry), y + 3.3, v + 0.95 * math.cos(ry), 1.8, 2, 0.35, c, "Fabric", { ry = ry })
end

local function computer(out: Out, u: number, y: number, v: number, glow: string)
	box(out, "Monitor", "Block", u, y + 1.15, v, 1.7, 1.8, 2.1, "#d8cfb4", "SmoothPlastic")
	box(out, "Screen", "Block", u + 0.87, y + 1.2, v, 0.08, 1.25, 1.6, "#0c1a14", "Glass")
	for j = 0, 2 do
		box(out, "ScreenLine", "Block", u + 0.93, y + 1.55 - j * 0.35, v - 0.2 + j % 2 * 0.15, 0.04, 0.1, 0.9 - j * 0.15, glow, "Neon", { lod = "fine" })
	end
	box(out, "Keyboard", "Block", u + 1.9, y + 0.12, v, 0.8, 0.22, 1.9, "#cfc6ab", "SmoothPlastic")
end

-- A cassette recorder on a table (what plays a night log), its two reels: tagged "log:<n>".
local function recorder(out: Out, u: number, y: number, v: number, n: number)
	box(out, "Recorder", "Block", u, y + 0.45, v, 1.7, 0.9, 2.6, "#3a424d", "Metal", { tag = "log:" .. n })
	box(out, "RecorderFace", "Block", u, y + 0.93, v, 1.3, 0.08, 2.2, "#c9c2ae", "Metal")
	for _, q in { -0.55, 0.55 } do
		post(out, "TapeReel", u - 0.1, y + 0.96, v + q, 0.1, 0.75, "#7c4a24", "SmoothPlastic", { lod = "fine" })
	end
	box(out, "RecorderLamp", "Block", u + 0.5, y + 1, v, 0.2, 0.1, 0.2, "#ff5a4e", "Neon", { tag = "logLamp:" .. n })
end

local function shelf(out: Out, u: number, y: number, v: number, w: number, seed: number, books: boolean)
	for _, q in { -1, 1 } do
		box(out, "ShelfSide", "Block", u, y + 4, v + q * w / 2, 1.8, 8, 0.25, "#5d6672", "Metal", SOLID)
	end
	local cols = { "#a8433a", "#3f6b8f", "#4f7d55", "#c09a3e", "#7a5a86", "#d8cfb4" }
	for j = 0, 3 do
		box(out, "Shelf", "Block", u, y + 0.5 + j * 2.4, v, 1.8, 0.2, w - 0.25, "#6b7480", "Metal")
		if j < 3 then
			local at = v - w / 2 + 0.6
			local k = 0
			while at < v + w / 2 - 0.9 do
				k += 1
				local r = hash(seed + j * 11, k)
				local wide = if books then 0.35 + 0.3 * r else 1 + 0.9 * r
				local tall = if books then 1.3 + 0.5 * hash(k, seed) else 0.9 + 0.8 * hash(k, seed)
				box(out, if books then "Book" else "PartBox", "Block", u, y + 0.6 + j * 2.4 + tall / 2, at + wide / 2, 1.2, tall, wide - 0.06, cols[math.floor(r * #cols) + 1], "SmoothPlastic", { lod = "fine" })
				at += wide + (if hash(k, seed + j) > 0.8 then 0.8 else 0.02)
			end
		end
	end
end

-- What's in each room; the doorway is at its near end, its glass over the hall.
local ROOMS: { [string]: (out: Out, i: number) -> () } = {}

-- A framed blueprint on the wall at the room's near end (it faces +v): white lines on blue.
local function blueprint(out: Out, u: number, y: number, v: number, w: number, h: number, kind: string)
	box(out, "PrintFrame", "Block", u, y, v, w, h, 0.25, "#3a2c20", "Wood")
	box(out, "Print", "Block", u, y, v + 0.14, w - 0.5, h - 0.5, 0.06, "#2c5c94", "SmoothPlastic")
	local z = v + 0.19
	local function line(du: number, dy: number, lw: number, lh: number, rz: number?)
		box(out, "PrintLine", "Block", u + du, y + dy, z, lw, lh, 0.04, "#dfeaf5", nil, { rz = rz, lod = "fine" })
	end
	if kind == "wheel" then
		for k = 0, 15 do
			local a = k / 16 * 2 * PI
			line(h * 0.32 * math.cos(a), h * 0.32 * math.sin(a), h * 0.13, 0.08, a + HALF_PI)
			line(h * 0.17 * math.cos(a), h * 0.17 * math.sin(a), h * 0.07, 0.06, a + HALF_PI)
		end
		line(0, 0, w - 1.2, 0.05)
		line(0, 0, 0.05, h - 1)
	else -- the wedge car from the side
		line(0, -h * 0.12, w * 0.66, 0.08)
		line(-w * 0.2, h * 0.02, w * 0.28, 0.08, 0.32)
		line(w * 0.08, h * 0.13, w * 0.34, 0.08, -0.06)
		line(w * 0.29, h * 0.03, 0.08, h * 0.2, 0.2)
		for _, q in { -w * 0.19, w * 0.2 } do
			for k = 0, 7 do
				local a = k / 8 * 2 * PI
				line(q + 0.42 * math.cos(a), -h * 0.14 + 0.42 * math.sin(a), 0.36, 0.07, a + HALF_PI)
			end
		end
		line(0, -h * 0.3, w * 0.66, 0.04)
	end
	for k = 0, 2 do
		line(w / 2 - 1.1, -h / 2 + 0.5 + k * 0.22, 1.2 - k * 0.25, 0.07)
	end
end

local function filing(out: Out, u: number, y: number, v: number)
	box(out, "Filing", "Block", u, y + 2.6, v, 2.6, 5.2, 2.4, "#6b7a6a", "Metal", SOLID)
	for j = 0, 3 do
		box(out, "FilingDrawer", "Block", u + 1.34, y + 0.75 + j * 1.25, v, 0.12, 1.12, 2.15, "#7d8d7b", "Metal")
		box(out, "FilingPull", "Block", u + 1.45, y + 0.95 + j * 1.25, v, 0.14, 0.16, 0.8, STEEL, "Metal", { lod = "fine" })
	end
end

function ROOMS.reception(out: Out, i: number)
	local v, mid, back = shell(out, i, "#d6cdb6", "#7a5b3c", "#7b4a3a", "Carpet")
	local D = Hall.DECK
	-- A curved-front counter, bell, visitor book, a dead plant and a waiting bench.
	box(out, "Counter", "Block", mid - 3, D + 2, v + 3, 3, 4, 14, "#7a5434", "Wood", SOLID)
	box(out, "CounterTop", "Block", mid - 2.8, D + 4.15, v + 3, 4, 0.35, 14.8, "#a87a4c", "Wood", SOLID)
	for k = 0, 4 do
		box(out, "CounterPanel", "Block", mid - 1.42, D + 2, v - 2.6 + k * 2.8, 0.2, 2.8, 2.2, "#8c6440", "Wood", { lod = "fine" })
	end
	post(out, "Bell", mid - 2, D + 4.33, v - 2, 0.4, 0.8, "#d9b04a", "Metal")
	box(out, "VisitorBook", "Block", mid - 2.4, D + 4.45, v + 2, 1.6, 0.2, 2.4, "#efe6cf", "SmoothPlastic", { tag = "book" })
	recorder(out, mid - 3, D + 4.33, v + 7, 1)
	chair(out, mid - 6.5, D, v + 3, -HALF_PI, "#7a3b34")
	box(out, "Bench", "Block", mid + 11.5, D + 1.7, v + 5, 2.4, 0.5, 11, "#3f6b57", "Fabric", SOLID)
	box(out, "BenchBack", "Block", mid + 12.6, D + 2.9, v + 5, 0.4, 0.9, 11, "#3f6b57", "Fabric")
	for _, q in { 0, 10 } do
		box(out, "BenchPost", "Block", mid + 12.65, D + 2.3, v + q, 0.25, 1.4, 0.3, STEEL_D, "Metal", { lod = "fine" })
		box(out, "BenchLeg", "Block", mid + 11.5, D + 0.75, v + q, 2, 1.5, 0.3, STEEL_D, "Metal")
	end
	post(out, "PlantPot", back + 2.6, D, v + 13, 2, 2.2, "#b0623c", "SmoothPlastic", SOLID)
	for k = 0, 6 do
		local a = k / 7 * 2 * PI
		rod(out, "DeadStem", { back + 2.6, D + 2, v + 13 }, { back + 2.6 + 1.1 * math.cos(a), D + 4.6 + hash(k, 2), v + 13 + 1.1 * math.sin(a) }, 0.14, "#7d6a44", "Wood", { lod = "fine" })
	end
	-- The works' roundel on the back wall.
	for j, c in { "#37404c", "#e8dfc8", VIOLET } do
		box(out, "Roundel", "Cylinder", back + 0.1 + j * 0.12, D + 9, v + 3, 0.2, 6.6 - j * 1.3, 6.6 - j * 1.3, c)
	end
	text(out, "RoundelG", back + 0.72, D + 9, v + 3, 2.6, 2.6, FACE_PU, "G", "#ffffff")
	blueprint(out, mid - 3, D + 8.4, v - Hall.ROOM_LEN / 2 + 0.95, 8, 5, "car")
	filing(out, back + 1.5, D, v - 11)
	filing(out, back + 1.5, D, v - 8.4)
	box(out, "Rug", "Block", mid + 5, D + 0.06, v + 1, 9, 0.12, 14, "#a8433a", "Fabric")
	box(out, "RugIn", "Block", mid + 5, D + 0.14, v + 1, 7.4, 0.06, 12.4, "#e3c9a0", "Fabric")
end

function ROOMS.office(out: Out, i: number)
	local v, mid, back = shell(out, i, "#b9c4b4", "#4d5f4c", "#6a4a34", "WoodPlanks")
	local D = Hall.DECK
	desk(out, mid - 5, D, v + 3, 10, 4.4, "#7a5434")
	chair(out, mid - 9, D, v + 3, HALF_PI + PI, "#5a3d2a")
	computer(out, mid - 5.6, D + 3.22, v + 0.6, "#5be584")
	recorder(out, mid - 5, D + 3.22, v + 5.6, 5)
	-- Her chalkboard: the sums, and a car the right way up on a ceiling.
	box(out, "BoardFrame", "Block", mid + 1, D + 7.6, v + Hall.ROOM_LEN / 2 - 0.9, 15, 7, 0.3, "#8a6238", "Wood")
	box(out, "Board", "Block", mid + 1, D + 7.6, v + Hall.ROOM_LEN / 2 - 1.1, 14, 6, 0.2, "#29473b", "SmoothPlastic")
	text(out, "Sums", mid - 2.5, D + 8.6, v + Hall.ROOM_LEN / 2 - 1.27, 6, 1.6, FACE_NV, "g = 0", "#e6efe6", { font = "IndieFlower" })
	text(out, "Sums", mid - 2.5, D + 6.6, v + Hall.ROOM_LEN / 2 - 1.27, 6, 1.4, FACE_NV, "up = down?", "#e6efe6", { font = "IndieFlower" })
	box(out, "ChalkLine", "Block", mid + 4.5, D + 9.6, v + Hall.ROOM_LEN / 2 - 1.24, 5, 0.12, 0.05, "#e6efe6")
	box(out, "ChalkCar", "Block", mid + 4.5, D + 8.9, v + Hall.ROOM_LEN / 2 - 1.24, 3.2, 0.12, 0.05, "#e6efe6")
	box(out, "ChalkCar", "Block", mid + 4.5, D + 8.2, v + Hall.ROOM_LEN / 2 - 1.24, 1.5, 0.1, 0.05, "#e6efe6")
	for _, q in { -1, 1 } do
		local pane = box(out, "ChalkCar", "Block", mid + 4.5 + q * 0.95, D + 8.55, v + Hall.ROOM_LEN / 2 - 1.24, 0.1, 0.78, 0.05, "#e6efe6")
		pane.rz = q * 0.55
		box(out, "ChalkWheel", "Cylinder", mid + 4.5 + q, D + 9.2, v + Hall.ROOM_LEN / 2 - 1.24, 0.05, 0.7, 0.7, "#e6efe6").ry = HALF_PI
	end
	box(out, "ChalkRail", "Block", mid + 1, D + 4, v + Hall.ROOM_LEN / 2 - 1.3, 14, 0.2, 0.7, "#8a6238", "Wood")
	-- The safe (its dial faces the room), and her books.
	box(out, "Safe", "Block", back + 2, D + 2.4, v - 9, 3.6, 4.8, 4.4, "#3a424d", "Metal", SOLID)
	box(out, "SafeDoor", "Block", back + 3.95, D + 2.4, v - 9, 0.4, 4, 3.6, "#4b5562", "Metal", { tag = "safe" })
	box(out, "SafeDial", "Cylinder", back + 4.3, D + 2.8, v - 9.2, 0.3, 1.2, 1.2, "#d9b04a", "Metal")
	rod(out, "SafeHandle", { back + 4.5, D + 1.4, v - 9.8 }, { back + 4.5, D + 1.4, v - 8.4 }, 0.3, STEEL, "Metal")
	shelf(out, back + 1.2, D, v + 1, 9, 5, true)
	box(out, "Rug", "Block", mid + 4, D + 0.06, v + 1, 12, 0.12, 14, "#7a3b34", "Fabric")
	box(out, "RugIn", "Block", mid + 4, D + 0.14, v + 1, 10, 0.06, 12, "#b0623c", "Fabric")
	blueprint(out, mid - 5, D + 8.2, v - Hall.ROOM_LEN / 2 + 0.95, 7, 5.4, "wheel")
	blueprint(out, mid + 4, D + 8.2, v - Hall.ROOM_LEN / 2 + 0.95, 8, 5, "car")
	filing(out, back + 1.5, D, v + 9)
end

function ROOMS.lockers(out: Out, i: number)
	local v, mid, back = shell(out, i, "#c4ccd2", "#5b7f95", "#8b959c", "Pavement")
	local D = Hall.DECK
	for k = 0, 8 do
		local w = v - 13 + k * 3 + 1
		box(out, "Locker", "Block", back + 1.7, D + 4, w, 3, 8, 2.9, if k == 5 then "#c4854a" else "#5b7f95", "Metal", SOLID)
		box(out, "LockerDoor", "Block", back + 3.28, D + 4, w, 0.16, 7.5, 2.5, if k == 5 then "#d79a5c" else "#6b91a8", "Metal", { tag = if k == 5 then "locker" else nil })
		for j = 0, 2 do
			box(out, "LockerVent", "Block", back + 3.39, D + 6.6 - j * 0.45, w, 0.06, 0.18, 1.5, IRON, nil, { lod = "fine" })
		end
		box(out, "LockerPull", "Block", back + 3.45, D + 4, w + 0.8, 0.2, 0.9, 0.25, STEEL, "Metal", { lod = "fine" })
	end
	for _, u in { mid - 1, mid + 6 } do
		box(out, "ChangeBench", "Block", u, D + 1.8, v + 2, 1.8, 0.4, 14, "#a87a4c", "Wood", SOLID)
		for _, q in { -5, 9 } do
			box(out, "BenchLeg", "Block", u, D + 0.8, v + q, 1.4, 1.6, 0.4, STEEL_D, "Metal")
		end
	end
	recorder(out, mid - 1, D + 2, v + 6, 2)
	-- Overalls on hooks, and hard hats over them.
	for k = 0, 3 do
		local u = mid - 9 + k * 4.4
		local at = v + Hall.ROOM_LEN / 2 - 1.2
		box(out, "Hook", "Block", u, D + 8, at + 0.2, 0.3, 0.5, 0.6, STEEL, "Metal")
		box(out, "Overalls", "Block", u, D + 6.6, at, 2, 2.6, 0.7, if k == 2 then "#c4542f" else "#d9812f", "Fabric")
		for _, q in { -1, 1 } do
			local arm = box(out, "OverallArm", "Block", u + q * 1.35, D + 6.5, at, 0.75, 2.7, 0.6, if k == 2 then "#c4542f" else "#d9812f", "Fabric")
			arm.rz = q * 0.16
			box(out, "HiVis", "Block", u + q * 0.55, D + 6.7, at - 0.37, 0.26, 2.3, 0.06, "#f4f0c0", "SmoothPlastic", { lod = "fine" })
		end
		box(out, "HiVis", "Block", u, D + 5.6, at - 0.37, 2.02, 0.26, 0.06, "#f4f0c0", "SmoothPlastic", { lod = "fine" })
		for _, q in { -0.55, 0.55 } do
			box(out, "OverallLeg", "Block", u + q, D + 4.1, at, 0.9, 2.6, 0.6, if k == 2 then "#c4542f" else "#d9812f", "Fabric")
		end
		box(out, "HardHat", "Egg", u, D + 9.2, at, 1.6, 1.1, 1.8, YELLOW, "SmoothPlastic")
		box(out, "HatBrim", "Cylinder", u, D + 8.95, at, 0.12, 2, 2, YELLOW, "SmoothPlastic").rz = HALF_PI
	end
	box(out, "Mirror", "Block", mid + 1, D + 7.6, v - Hall.ROOM_LEN / 2 + 0.95, 8, 5, 0.2, "#5d6672", "Metal")
	box(out, "MirrorGlass", "Block", mid + 1, D + 7.6, v - Hall.ROOM_LEN / 2 + 0.95 + 0.12, 7.5, 4.5, 0.06, "#c7dbe4", "Glass")
	for _, q in { -1.9, 1.9 } do
		box(out, "Basin", "Block", mid + 1 + q, D + 3.6, v - Hall.ROOM_LEN / 2 + 0.95 + 1.1, 2.6, 0.7, 2, "#eef1f2", "SmoothPlastic", SOLID)
		box(out, "BasinIn", "Block", mid + 1 + q, D + 3.92, v - Hall.ROOM_LEN / 2 + 0.95 + 1.2, 2, 0.1, 1.4, "#c3ccd1", "SmoothPlastic")
		post(out, "BasinPipe", mid + 1 + q, D, v - Hall.ROOM_LEN / 2 + 0.95 + 0.7, 3.3, 0.35, STEEL, "Metal")
		rod(out, "Tap", { mid + 1 + q, D + 4.6, v - Hall.ROOM_LEN / 2 + 0.95 }, { mid + 1 + q, D + 4.4, v - Hall.ROOM_LEN / 2 + 0.95 + 1 }, 0.22, STEEL, "Metal")
	end
end

function ROOMS.control(out: Out, i: number)
	local v, mid, back = shell(out, i, "#aeb7c4", "#46566b", "#4b535e", "DiamondPlate")
	local D = Hall.DECK
	-- The console under the window, over the whole hall.
	local u = -Hall.W - 3
	box(out, "Console", "Block", u, D + 1.5, v + 3.4, 3.6, 3, 20, "#4b5562", "Metal", SOLID)
	local top = box(out, "ConsoleTop", "Block", u - 0.2, D + 3.25, v + 3.4, 4, 0.4, 20.4, "#c9c2ae", "Metal")
	top.rz = -0.12
	local cols = { "#ff5a4e", YELLOW, "#5be584", BLUE }
	for k = 0, 17 do
		post(out, "Button", u - 1.3 + k % 2 * 0.9, D + 3.5, v - 5.6 + k * 1.05, 0.25, 0.55, cols[k * 7 % 4 + 1], if k % 3 == 0 then "Neon" else "SmoothPlastic", { lod = "fine" })
	end
	-- The big switch: gravity ON, and something wrote OFF under it.
	box(out, "SwitchBox", "Block", back + 0.6, D + 6, v + 13.6, 0.8, 6, 2.6, "#3a424d", "Metal")
	rod(out, "SwitchArm", { back + 1.1, D + 6, v + 13.6 }, { back + 3, D + 7.6, v + 13.6 }, 0.5, "#ff5a4e", "Metal")
	-- The core board: five lamps, one for each core brought back.
	box(out, "CoreBoard", "Block", back + 0.4, D + 8, v + 4.6, 0.7, 7, 15, "#1d2530", "Metal")
	for k, g in Hall.GATES do
		local w = v + 4.6 - 6 + (k - 1) * 3
		box(out, "CoreLampRim", "Cylinder", back + 0.85, D + 9, w, 0.3, 2.4, 2.4, STEEL, "Metal")
		box(out, "CoreLamp", "Cylinder", back + 1.02, D + 9, w, 0.2, 1.8, 1.8, "#2a323d", "SmoothPlastic", { tag = "core:" .. g.id })
		box(out, "CoreBar", "Block", back + 0.8, D + 6, w, 0.15, 0.5, 2.2, g.c)
	end
	for k = 0, 2 do
		local w = v - 13 + k * 4
		box(out, "Cabinet", "Block", back + 1.7, D + 4, w, 3, 8, 3.6, "#5d6672", "Metal", SOLID)
		for _, q in { -0.8, 0.8 } do
			box(out, "TapeDrive", "Cylinder", back + 3.25, D + 6, w + q, 0.15, 1.5, 1.5, "#d8cfb4", "SmoothPlastic", { lod = "fine" })
			box(out, "TapeHub", "Cylinder", back + 3.35, D + 6, w + q, 0.15, 0.6, 0.6, IRON, "Metal", { lod = "fine" })
		end
		box(out, "CabinetLamp", "Block", back + 3.25, D + 3.6, w, 0.1, 0.3, 2, if k == 1 then "#ff5a4e" else "#5be584", "Neon", { lod = "fine" })
	end
	recorder(out, u + 0.4, D + 3.4, v + 11.5, 4)
	chair(out, u - 5, D, v + 2, HALF_PI, "#2f3a48")
	chair(out, u - 5, D, v + 8, HALF_PI, "#2f3a48")
	blueprint(out, mid + 2, D + 8.4, v - Hall.ROOM_LEN / 2 + 0.95, 7, 5.4, "wheel")
end

function ROOMS.canteen(out: Out, i: number)
	local v, mid, back = shell(out, i, "#e3c9a0", "#b0623c", "#c9b48c", "Marble")
	local D = Hall.DECK
	-- Wendell's kitchen along the back: stove, kettle, sink, cupboards, a radio.
	box(out, "Units", "Block", back + 2, D + 1.7, v + 1, 3.4, 3.4, 18, "#e8dfc8", "Wood", SOLID)
	box(out, "Worktop", "Block", back + 2.1, D + 3.55, v + 1, 3.9, 0.35, 18.4, "#7a5434", "Wood")
	for k = 0, 5 do
		box(out, "UnitDoor", "Block", back + 3.78, D + 1.7, v - 6.5 + k * 3, 0.16, 2.8, 2.7, "#d79a5c", "Wood")
		box(out, "UnitPull", "Block", back + 3.95, D + 2.6, v - 5.6 + k * 3, 0.2, 0.2, 0.7, STEEL, "Metal", { lod = "fine" })
		box(out, "Cupboard", "Block", back + 1.05, D + 9.2, v - 6.5 + k * 3, 2, 3.4, 2.9, "#d79a5c", "Wood")
	end
	box(out, "Hob", "Block", back + 2.1, D + 3.8, v - 4, 2.8, 0.15, 3.6, "#20262e", "Metal")
	post(out, "Kettle", back + 2, D + 3.88, v - 4.7, 1.2, 1.4, "#c4542f", "Metal", { tag = "kettle" })
	rod(out, "KettleSpout", { back + 2, D + 4.5, v - 4.1 }, { back + 2, D + 5.1, v - 3.4 }, 0.3, "#c4542f", "Metal")
	box(out, "Radio", "Block", back + 1.8, D + 4.6, v + 7, 1.2, 1.7, 3, "#7a3b34", "Wood", { tag = "radio" })
	box(out, "RadioDial", "Block", back + 2.45, D + 4.9, v + 7.5, 0.08, 0.7, 1.4, "#ffe3a8", "Neon")
	box(out, "RadioCloth", "Block", back + 2.45, D + 4.5, v + 6.2, 0.08, 1.1, 1, "#c9a56b", "Fabric")
	for k, w in { v - 4, v + 6 } do
		post(out, "TableLeg", mid + 3, D, w, 2.9, 0.6, STEEL_D, "Metal", SOLID)
		post(out, "TableTop", mid + 3, D + 2.9, w, 0.3, 6, if k == 1 then "#c4542f" else "#3f8f86", "SmoothPlastic", SOLID)
		for q = 0, 3 do
			local a = q * HALF_PI + PI / 4
			post(out, "Stool", mid + 3 + 4 * math.cos(a), D, w + 4 * math.sin(a), 1.9, 1.7, "#e8dfc8", "SmoothPlastic", SOLID)
		end
		post(out, "Mug", mid + 2 + k, D + 3.2, w + 1, 0.7, 0.55, "#efe6cf", "SmoothPlastic", { lod = "fine" })
	end
	box(out, "Fridge", "Block", back + 2, D + 3.6, v - 12.2, 3.6, 7.2, 4, "#7fb8a8", "Metal", SOLID)
	box(out, "FridgeDoor", "Block", back + 3.9, D + 2.5, v - 12.2, 0.25, 4.7, 3.8, "#8cc6b6", "Metal")
	box(out, "FridgeDoor", "Block", back + 3.9, D + 6.05, v - 12.2, 0.25, 2.1, 3.8, "#8cc6b6", "Metal")
	for _, y in { 3.9, 5.7 } do
		box(out, "FridgePull", "Block", back + 4.15, D + y, v - 10.8, 0.25, 1.1, 0.25, STEEL, "Metal")
	end
	for k = 0, 11 do
		for j = 0, 1 do
			box(out, "Tile", "Block", back + 0.1, D + 4.5 + j * 1.5, v - 7.4 + k * 1.5, 0.16, 1.42, 1.42, if (k + j) % 2 == 0 then "#f3ead6" else "#3f8f86", "SmoothPlastic", { lod = "fine" })
		end
	end
end

function ROOMS.workshop(out: Out, i: number)
	local v, mid, back = shell(out, i, "#a9a294", "#5d5648", "#7f858e", "Concrete")
	local D = Hall.DECK
	-- The long bench: a magnet wheel in pieces, tools up on the board.
	box(out, "Workbench", "Block", back + 2.6, D + 3, v + 1, 4.6, 0.6, 20, "#8a6238", "Wood", SOLID)
	for _, q in { -8.5, 0, 8.5 } do
		box(out, "BenchFrame", "Block", back + 2.6, D + 1.35, v + 1 + q, 4, 2.7, 0.8, STEEL_D, "Metal", SOLID)
	end
	box(out, "ToolBoard", "Block", back + 0.2, D + 7.5, v + 1, 0.3, 6, 18, "#6f5a3e", "Wood")
	for k = 0, 8 do
		local w, long = v - 7 + k * 2, 1.6 + 1.4 * hash(k, 9)
		box(out, "Tool", "Block", back + 0.45, D + 8.4 - long / 2, w, 0.2, long, 0.35, if k % 2 == 0 then "#c4542f" else STEEL, "Metal", { lod = "fine" })
		box(out, "ToolHead", "Block", back + 0.45, D + 8.7, w, 0.25, 0.5, 1, STEEL, "Metal", { lod = "fine" })
	end
	-- Magnet wheels: one whole on the bench, one apart, one on the floor.
	local function wheel(u: number, y: number, w: number, tyre: boolean)
		if tyre then
			post(out, "MagTyre", u, y, w, 1.6, 4.6, "#1c2128", "SmoothPlastic")
		end
		post(out, "MagRim", u, y + 0.1, w, 1.6, 3.2, STEEL, "Metal")
		post(out, "MagGlow", u, y + 0.15, w, 1.62, 1.8, VIOLET, "Neon")
		post(out, "MagHub", u, y + 0.2, w, 1.7, 0.9, IRON, "Metal")
	end
	wheel(back + 2.6, D + 3.3, v - 5, true)
	wheel(back + 2.6, D + 3.3, v + 1, false)
	post(out, "MagTyre", back + 2.6, D + 3.3, v + 6.5, 1.2, 4.6, "#1c2128", "SmoothPlastic")
	post(out, "MagTyreHole", back + 2.6, D + 4.45, v + 6.5, 0.1, 3, "#8a6238", "Wood")
	recorder(out, back + 3.4, D + 3.3, v + 10, 3)
	wheel(mid + 9, D, v + 10, true)
	-- The crate from somewhere else.
	crate(out, mid + 7, v - 1, 6, 0.25, D)
	local a = 0.25
	text(out, "CrateStamp", mid + 7 + 3.28 * math.cos(a), D + 3, v - 1 - 3.28 * math.sin(a), 4, 1.6, -HALF_PI + a, "BUNKER 9", "#2c1b0f")
	drum(out, mid - 3, v + 13, "#2f7fb0", D)
	drum(out, mid - 7.6, v + 12.6, "#c4542f", D)
	blueprint(out, mid - 2, D + 8.4, v - Hall.ROOM_LEN / 2 + 0.95, 9, 6, "wheel")
end

function Hall.rooms(): Out
	local out: Out = {}
	for i, name in Hall.ROOMS do
		ROOMS[name](out, i)
	end
	-- The ends of the row, and rock behind it all.
	local D, h = Hall.DECK, Hall.ROOM_H
	local a, b = Hall.ROOM_V0, Hall.ROOM_V0 + #Hall.ROOMS * Hall.ROOM_LEN
	box(out, "RowEnd", "Block", -Hall.W - 1, D + h / 2 + 0.5, (Hall.V0 + a) / 2 - 1, 3, h + 1, a - Hall.V0 + 2, CONC_D, "Concrete", SOLID)
	box(out, "RowEnd", "Block", -Hall.W - 1, D + h / 2 + 0.5, (Hall.V1 + b) / 2 + 1, 3, h + 1, Hall.V1 - b + 2, CONC_D, "Concrete", SOLID)
	box(out, "RowHead", "Block", -Hall.W - 0.5, D + h + 7, (Hall.V0 + Hall.V1) / 2, 4, 12, Hall.V1 - Hall.V0, CONC, "Concrete", SOLID)
	return out
end

function Hall.all(): Out
	local out: Out = {}
	for _, list in { Hall.tunnel(), Hall.hall(), Hall.road(), Hall.wheel(), Hall.gallery(), Hall.rooms() } do
		for _, p in list do
			table.insert(out, p)
		end
	end
	return out
end

return Hall
