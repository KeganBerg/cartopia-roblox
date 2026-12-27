--!strict
-- The rooms of 1955 Velora where the mystery's clues are (shared/PastCase has the rules): Dottie
-- Quill's workshop with the empty stand and the tyre marks, the Bijou's projector room up on its
-- roof, the Velora Herald's front office and darkroom, and the Telephone Exchange's switchboards.
-- (The Starlight Diner's is one of shared/PastRooms'.) Each is drawn in its building's own frame by
-- shared/PastPlaces: u across the front, v in from the street, y up from the sidewalk.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Cannery = shared("PastCannery")
local Case = shared("PastCase")
local Kit = shared("PastKit")
local Manor = shared("PastManor")
local Props = shared("IslandKit")

local Clues = {}

type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local HALF_PI = math.pi / 2
local box, post, rod, shade = Props.box, Props.post, Props.rod, Props.shade
local CHROME, IRON = Kit.CHROME, Kit.IRON
local WARM = "#ffdca0"

local function maker(out: Out, y0: number?): (string, number, number, number, number, number, number, string, string?, Extra?) -> Piece
	local up = y0 or 0
	return function(n, u, y, v, w, h, d, c, m, e)
		return box(out, n, "Block", u, y + up, v, w, h, d, c, m, e)
	end
end
local function lod(name: string, e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = name
	return x
end
local function NEAR(e: Extra?): Extra
	return lod("near", e)
end
local function FINE(e: Extra?): Extra
	return lod("fine", e)
end
local function SOLID(e: Extra?): Extra
	local x = lod("near", e)
	x.solid = true
	return x
end
local function words(e: Extra): Extra
	e.noFrame, e.dressed = true, true
	e.ts = "none"
	e.font = e.font or "LuckiestGuy"
	e.lod = "near"
	return e
end

-- A lamp on a cord: an enamel shade with its bulb under, from `top` down to y.
local function hanging(out: Out, u: number, y: number, v: number, top: number, c: string, light: Extra?)
	post(out, "LampCord", u, y + 0.8, v, top - y - 0.8, 0.12, "#1d1d1f", "Fabric", NEAR())
	post(out, "LampShade", u, y + 0.2, v, 0.7, 2.6, c, "Metal", NEAR())
	post(out, "LampNeck", u, y + 0.85, v, 0.5, 0.8, c, "Metal", FINE())
	box(out, "LampBulb", "Ball", u, y + 0.15, v, 0.9, 0.9, 0.9, "#fff1cf", "Neon", NEAR({ lamp = "#ffe0a4", light = light }))
end

-- A wooden stool or swivel chair, its seat at `h`.
local function stool(out: Out, u: number, y: number, v: number, h: number, c: string)
	post(out, "StoolSeat", u, y + h - 0.3, v, 0.35, 1.9, c, "Fabric", NEAR())
	post(out, "StoolStem", u, y + 0.2, v, h - 0.5, 0.3, CHROME, "Metal", NEAR())
	post(out, "StoolFoot", u, y, v, 0.22, 1.7, CHROME, "Metal", NEAR())
end

-- A round clock on a wall whose face looks along -v (dir 1) or +v (-1), its hands at h:m.
local function clock(out: Out, u: number, y: number, v: number, dir: number, h: number, m: number, size: number)
	local rim = box(out, "ClockRim", "Cylinder", u, y, v, 0.25, size, size, "#3a2a1e", "Wood", NEAR())
	rim.ry = HALF_PI
	local face = box(out, "ClockFace", "Cylinder", u, y, v - dir * 0.06, 0.25, size * 0.86, size * 0.86, "#fbf6e6", "SmoothPlastic", NEAR())
	face.ry = HALF_PI
	for i, q in { { (h % 12 + m / 60) / 12, 0.24, 0.14 }, { m / 60, 0.36, 0.09 } } do
		local an = q[1] * math.pi * 2 * -dir
		local l = size * q[2]
		local p = box(out, "ClockHand", "Block", u - math.sin(an) * l / 2, y + math.cos(an) * l / 2, v - dir * (0.2 + i * 0.03), q[3], l, 0.04, "#1d1d1f", "SmoothPlastic", FINE())
		p.rz = an
	end
end

-- ---- Quill Motor Works --------------------------------------------------------------------------

-- Where things are, in the building's frame: { u, y, v }.
Clues.SPOTS = {
	dottie = { -14.6, 0.12, 8.5 },
	marks = { -23.8, 0.12, 8 },
	stand = { -23.8, 0.12, 23.5 },
	reel = { 7.2, 37.4, 35.5 },
	darkroom = { -14.8, 1.2, 25 },
	switchboard = { 6, 1.2, 24 },
	-- (In the Starlight Diner: shared/PastRooms' jukebox, and the spike by the till.)
	jukebox = { -18, 0.1, 14 },
	slips = { -11.7, 0.1, 19.4 },
	-- (Station VLRA: the top of its mast, where its cable comes down, and the studio.)
	aerial = { 1.8, 141.4, 41.4 },
	land = { -34, 1.4, -13 },
	tape = { -8.4, 1.8, 11 },
	lou = { 3.4, 1.8, 15.6 },
	-- (Steele Mansion: shared/PastManor.)
	safe = Manor.SPOTS.safe,
	-- (The cannery: shared/PastCannery.)
	gate = Cannery.SPOTS.gate,
	tomorrow = Cannery.SPOTS.tomorrow,
} :: { [string]: { number } }

-- How close (studs, on the flat) counts as being at one.
Clues.REACH = 11
-- (Further off for what's done from a car: following the truck, the end of the race.)
Clues.WIDE = { gates = 210, gate = 24, tomorrow = 20, square = 45, stage = 20, start = 20 }

-- One tread's marks on the floor from v0 to v1, its middle at u: the pieces of shared/PastCase's
-- pattern, `wide` across, a piece gone from one edge every so often.
function Clues.tread(out: Out, mark: any, u: number, y: number, v0: number, v1: number)
	local W = 0.7 + mark.wide * 0.45
	local INK = "#2b2624"
	local step = 1.05
	local n = math.floor((v1 - v0) / step)
	local function dab(du: number, v: number, w: number, d: number, turn: number)
		local p = box(out, "TreadMark", "Block", u + du, y + 0.02, v, w, 0.05, d, INK, "SmoothPlastic", FINE())
		p.ry = turn
	end
	for k = 0, n - 1 do
		local v = v0 + (k + 0.5) * step
		for _, s in { -1, 1 } do
			local gone = mark.nick == (if s < 0 then "left" else "right") and k % 3 == 1
			if mark.tread == "zigzag" then
				dab(s * W / 4 * (if gone then 0.5 else 1), v, W / 2 * (if gone then 0.45 else 1), 0.34, s * 0.6)
			elseif mark.tread == "blocks" then
				if not gone then
					dab(s * W / 4, v, W * 0.38, 0.6, 0)
				end
			elseif mark.tread == "bars" then
				dab(s * W / 4 * (if gone then 0.5 else 1), v, W / 2 * (if gone then 0.45 else 1), 0.4, 0)
			elseif not gone then
				dab(s * W / 2.6, v, W * 0.16, step, 0)
				if s > 0 then
					dab(0, v, W * 0.16, step, 0)
				end
			end
		end
	end
end

function Clues.works(out: Out)
	local put = maker(out)
	local GR, WOOD, BR = "#2f5a50", "#8a5a34", "#d9b45a"
	-- Bay 1's door, rolled up under the roof on its rails.
	for r = 0, 4 do
		put("RolledDoor", -23.8, 16.6, 2 + r * 2.6, 18.6, 0.4, 2.5, GR, "Wood", NEAR())
	end
	for _, s in { -1, 1 } do
		put("DoorTrack", -23.8 + s * 9.5, 16.3, 8, 0.35, 0.35, 15, "#8d979d", "Metal", NEAR())
		put("DoorTrack", -23.8 + s * 9.5, 8, 0.7, 0.35, 16, 0.35, "#8d979d", "Metal", NEAR())
	end
	-- (Bay 2's door from inside: its boards' backs and a brace.)
	put("DoorBack", -3, 7.85, 0.5, 18.6, 15.6, 0.3, shade(GR, 0.85), "Wood", NEAR())
	for _, y in { 2.4, 7.8, 13.2 } do
		put("DoorBrace", -3, y, 0.75, 18.2, 0.7, 0.25, GR, "Wood", NEAR())
	end
	-- The office's side walls and back as the shop sees them: boards below, a pane, a door, notices.
	put("OfficeBoards", 17.2, 2.1, 9.35, 19.3, 4, 0.2, GR, "Wood", NEAR())
	put("OfficeBoards", 7.45, 2.1, 5, 0.2, 4, 8.7, GR, "Wood", NEAR())
	put("OfficeBoards", 26.95, 2.1, 5, 0.2, 4, 8.7, GR, "Wood", NEAR())
	put("OfficeRailing", 17.2, 4.25, 9.4, 19.4, 0.3, 0.3, "#d9b45a", "Wood", FINE())
	put("OfficeInner", 23, 5.2, 9.5, 5, 10.2, 0.2, shade(GR, 0.8), "Wood", NEAR())
	put("OfficeInnerGlass", 23, 7.2, 9.62, 3.4, 4.6, 0.08, "#ffdf9e", "Glass", NEAR({ lamp = "#ffcf7a", t = 0.1 }))
	box(out, "OfficeInnerKnob", "Ball", 21, 5, 9.8, 0.45, 0.45, 0.45, "#d9b45a", "Metal", FINE())
	local office = put("OfficeName", 23, 11.4, 9.4, 4.4, 1.3, 0.15, "#24302c", "Metal", words({ text = "OFFICE", tc = "#ffe2a0", pad = 0.12 }))
	office.ry = math.pi
	local bill = put("ShowBill", 14, 8.4, 9.36, 5, 6.2, 0.1, "#24506b", "SmoothPlastic", words({ text = "1955\nVELORA\nMOTOR\nSHOW", tc = "#ffe07a", pad = 0.1 }))
	bill.ry = math.pi
	-- The marks a truck left, in from the street to the stand.
	for _, s in { -1, 1 } do
		Clues.tread(out, Case.MARKS, -23.8 + s * 2.7, 0.11, 1.6, 15)
	end
	-- The stand the Tomorrow stood on: a round of chrome and cream, a rope fallen down, a dust sheet
	-- left in a heap, spotlights on nothing.
	local S = Clues.SPOTS.stand
	post(out, "StandFoot", S[1], 0.11, S[3], 0.5, 16, "#efe3c8", "SmoothPlastic", SOLID())
	post(out, "StandBand", S[1], 0.16, S[3], 0.3, 16.3, CHROME, "Metal", NEAR())
	post(out, "StandTop", S[1], 0.61, S[3], 0.12, 14.6, "#9c2b3a", "Fabric", NEAR())
	for k = 0, 5 do
		local an = (k + 0.5) / 6 * math.pi * 2
		local u, v = S[1] + math.sin(an) * 9.2, S[3] + math.cos(an) * 9.2
		-- (The two by the way out are knocked over.)
		if math.cos(an) > -0.8 then
			post(out, "RopePost", u, 0.11, v, 3.2, 0.3, BR, "Metal", NEAR())
			post(out, "RopeFoot", u, 0.11, v, 0.2, 1.4, BR, "Metal", NEAR())
			box(out, "RopeKnob", "Ball", u, 3.4, v, 0.55, 0.55, 0.55, BR, "Metal", FINE())
		end
	end
	for _, k in { 0, 1, 3, 4 } do
		if k ~= 3 then
			local a0, a1 = (k + 0.5) / 6 * math.pi * 2, (k + 1.5) / 6 * math.pi * 2
			local p0 = { S[1] + math.sin(a0) * 9.2, 3, S[3] + math.cos(a0) * 9.2 }
			local p1 = { S[1] + math.sin(a1) * 9.2, 3, S[3] + math.cos(a1) * 9.2 }
			local mid = { (p0[1] + p1[1]) / 2, 2.1, (p0[3] + p1[3]) / 2 }
			if math.cos(a0) > -0.8 and math.cos(a1) > -0.8 then
				rod(out, "Rope", p0, mid, 0.24, "#a3283a", "Fabric", NEAR())
				rod(out, "Rope", mid, p1, 0.24, "#a3283a", "Fabric", NEAR())
			end
		end
	end
	rod(out, "FallenPost", { -30.4, 0.3, 13.2 }, { -28.2, 0.3, 15.6 }, 0.3, BR, "Metal", NEAR())
	for i, q in { { -27.6, 21, 3.4, 0.5, 2.6, 0.4 }, { -26.6, 22.4, 2.6, 0.8, 2.2, -0.5 }, { -28.2, 22.8, 2, 0.6, 1.8, 0.9 } } do
		local p = put("DustSheet", q[1], 0.72 + q[4] / 2, q[2], q[3], q[4], q[5], if i == 2 then "#e6e0d2" else "#f3eee2", "Fabric", NEAR())
		p.ry = q[6]
	end
	-- Behind it on the back wall: her drawing of the car, and its name.
	put("NameBoard", -23.8, 13.4, 34.7, 17, 2.8, 0.3, "#24302c", "Metal", words({ text = "THE TOMORROW", tc = "#ffe2a0", glow = true, pad = 0.1 }))
	Kit.neonFrame(out, -23.8, 13.4, 34.45, 17.6, 3.4, "#6dffe0")
	put("PlanBoard", -23.8, 8, 34.75, 13, 6.4, 0.3, WOOD, "Wood", NEAR())
	put("Plan", -23.8, 8, 34.55, 12.2, 5.6, 0.1, "#2f5f9a", "SmoothPlastic", NEAR())
	-- (A long low car in white line: sill, tail, roof, two wheels, a fin.)
	for _, q in { { 0, -1.3, 9.4, 0.12, 0 }, { -3.6, -0.1, 3.2, 0.12, 0.12 }, { 0.2, 0.9, 3, 0.12, 0 }, { -1.7, 0.45, 1.4, 0.12, 0.72 }, { 2.4, 0.45, 1.7, 0.12, -0.58 }, { 4.1, 0.35, 1.9, 0.12, 0.35 }, { 4.85, -0.35, 0.12, 1.9, 0 }, { -5.1, -0.8, 0.12, 1, 0 } } do
		local p = put("PlanLine", -23.8 + q[1], 8 + q[2], 34.47, q[3], q[4], 0.05, "#e6f2ff", "SmoothPlastic", FINE())
		p.rz = q[5]
	end
	for _, e in { -3.1, 3.1 } do
		for i, d in { 1.9, 1.5 } do
			local w = box(out, "PlanWheel", "Cylinder", -23.8 + e, 6.7, 34.48 - i * 0.02, 0.06, d, d, if i == 1 then "#e6f2ff" else "#2f5f9a", "SmoothPlastic", FINE())
			w.ry = HALF_PI
		end
	end
	-- The long bench under the back wall, all of its tools on the board over it.
	put("BenchTop", 8, 3.6, 32.4, 32, 0.5, 4, WOOD, "Wood", SOLID())
	for k = 0, 4 do
		put("BenchLeg", -6.6 + k * 7.3, 1.73, 32.4, 0.7, 3.25, 3.4, shade(WOOD, 0.85), "Wood", NEAR())
	end
	put("BenchShelf", 8, 1.1, 32.6, 29.6, 0.25, 3, shade(WOOD, 0.9), "Wood", NEAR())
	for k = 0, 7 do
		put("ToolBox", -4.6 + k * 3.5, 1.72, 32.5, 1.9, 1, 1.4, ({ "#9c2b3a", "#2f5a50", "#3a5a8c", "#d59a2f" })[k % 4 + 1], "Metal", FINE())
	end
	put("PegBoard", 8, 8.6, 34.8, 30, 6, 0.25, "#c9a878", "Wood", NEAR())
	for k = 0, 12 do
		local u, kind = -5.4 + k * 2.2, k % 4
		if kind == 0 then
			-- (A spanner: a shank and a jaw each end.)
			put("SpannerShank", u, 8.6, 34.6, 0.3, 2.6 + (k % 3) * 0.5, 0.12, CHROME, "Metal", FINE())
			for _, s in { -1, 1 } do
				put("SpannerJaw", u, 8.6 + s * (1.4 + (k % 3) * 0.25), 34.6, 0.75, 0.5, 0.14, CHROME, "Metal", FINE())
			end
		elseif kind == 1 then
			put("HammerShaft", u, 8.3, 34.6, 0.26, 2.8, 0.16, WOOD, "Wood", FINE())
			put("HammerHead", u, 9.8, 34.56, 1.3, 0.6, 0.24, "#5f666b", "Metal", FINE())
		elseif kind == 2 then
			put("SawBlade", u, 8.4, 34.62, 0.9, 3, 0.08, CHROME, "Metal", FINE())
			put("SawGrip", u, 10.2, 34.58, 1.1, 0.8, 0.16, WOOD, "Wood", FINE())
		else
			local r = box(out, "HoseCoil", "Cylinder", u, 8.8, 34.6, 0.16, 1.9, 1.9, "#1f1d1c", "Rubber", FINE())
			r.ry = HALF_PI
			local r2 = box(out, "HoseHole", "Cylinder", u, 8.8, 34.58, 0.17, 1.1, 1.1, "#c9a878", "Wood", FINE())
			r2.ry = HALF_PI
		end
	end
	-- On the bench: a vice, a radio valve set in bits, oil cans, a gearbox laid open.
	put("ViceBody", -4, 4.4, 31.4, 1, 1.1, 1.6, "#3a5a8c", "Metal", NEAR())
	put("ViceJaw", -4, 4.8, 30.3, 1.3, 0.8, 0.4, "#5f666b", "Metal", FINE())
	rod(out, "ViceScrew", { -4, 4.4, 30.6 }, { -4, 4.4, 29.4 }, 0.25, CHROME, "Metal", FINE())
	for k = 0, 2 do
		post(out, "OilCan", 1 + k * 1.2, 3.86, 32.6, 0.9, 0.9, ({ "#9c2b3a", "#d59a2f", "#2f5a50" })[k + 1], "Metal", NEAR())
		rod(out, "OilSpout", { 1 + k * 1.2, 4.7, 32.6 }, { 1.5 + k * 1.2, 5.6, 32.6 }, 0.14, CHROME, "Metal", FINE())
	end
	put("GearCase", 9, 4.5, 32.2, 3.4, 1.3, 2, "#5f666b", "Metal", NEAR())
	for k = 0, 2 do
		local g = box(out, "GearWheel", "Cylinder", 8 + k * 1, 5.2, 32.2, 0.4, 1.6 - k * 0.25, 1.6 - k * 0.25, BR, "Metal", FINE())
		g.ry = 0
	end
	for k = 0, 3 do
		post(out, "Valve", 14 + k * 0.9, 3.86, 32, 1, 0.5, "#cfe6ea", "Glass", FINE({ lamp = "#ffb84d" }))
	end
	-- An engine up on a chain hoist in the second bay, a car's frame on trestles under way.
	put("HoistBeam", -1.5, 17, 20, 13, 0.7, 0.7, "#d59a2f", "Metal", NEAR())
	for _, s in { -1, 1 } do
		put("HoistLeg", -1.5 + s * 6.2, 8.4, 20, 0.6, 16.6, 0.6, "#d59a2f", "Metal", SOLID())
		put("HoistFoot", -1.5 + s * 6.2, 0.35, 20, 0.8, 0.5, 5, "#d59a2f", "Metal", NEAR())
	end
	put("HoistTrolley", -1.5, 16.4, 20, 1.4, 0.8, 1.2, IRON, "Metal", NEAR())
	post(out, "HoistChain", -1.5, 8.4, 20, 7.7, 0.2, "#8d979d", "Metal", NEAR())
	put("EngineBlock", -1.5, 6.6, 20, 2.6, 2.4, 4.4, "#5f666b", "Metal", NEAR())
	put("EngineHead", -1.5, 8.05, 20, 1.7, 0.6, 4, "#2f8f6a", "Metal", NEAR())
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			rod(out, "EnginePipe", { -1.5 + s * 1.3, 7.2, 18.6 + k * 0.95 }, { -1.5 + s * 2.1, 6, 18.6 + k * 0.95 }, 0.4, CHROME, "Metal", FINE())
		end
	end
	local fan = box(out, "EngineFan", "Cylinder", -1.5, 6.9, 17.6, 0.25, 2, 2, CHROME, "Metal", NEAR())
	fan.ry = HALF_PI
	put("DripTray", -1.5, 0.25, 20, 4, 0.26, 5, "#3a3f42", "Metal", FINE())
	-- Tyres racked down the right-hand wall, drums and a trolley jack.
	for _, y in { 1, 5.6 } do
		for _, e in { -1.3, 1.3 } do
			put("RackRail", 31.4 + e * 0.9, y, 22, 0.3, 0.3, 17, IRON, "Metal", NEAR())
		end
		for k = 0, 7 do
			local t = box(out, "RackTyre", "Cylinder", 31.4, y + 2, 14.9 + k * 2, 1.3, 4, 4, "#1f1d1c", "Rubber", NEAR())
			t.ry = HALF_PI
			local w = box(out, "RackTyreWall", "Cylinder", 31.4, y + 2, 14.9 + k * 2, 1.34, 2.9, 2.9, "#f3efe4", "Rubber", FINE())
			w.ry = HALF_PI
			local h = box(out, "RackTyreWell", "Cylinder", 31.4, y + 2, 14.9 + k * 2, 1.38, 2.3, 2.3, "#2a2827", "Rubber", FINE())
			h.ry = HALF_PI
		end
	end
	for _, v in { 13.4, 22, 30.6 } do
		for _, e in { -2, 2 } do
			put("RackPost", 31.4 + e, 5, v, 0.35, 9.8, 0.35, IRON, "Metal", NEAR())
		end
	end
	for k = 0, 2 do
		Props.barrel(out, 14 + k * 2.7, 0.11, 26.6 - (k % 2) * 1.2, ({ "#9c2b3a", "#2f5a50", "#d59a2f" })[k + 1])
	end
	-- Lamps down the shop, off the roof's ties.
	for _, v in { 12, 25 } do
		put("RoofTie", 0, 19.7, v, 68, 0.8, 0.6, "#6b4a30", "Wood", NEAR())
	end
	for _, u in { -23.8, -1.5, 20 } do
		for _, v in { 12, 25 } do
			if not (u == -1.5 and v == 25) and not (u == 20 and v == 12) then
				hanging(out, u, 14.6, v, 19.4, "#2f5a50", if v == 25 or u == -1.5 then { range = 26, brightness = 0.8, colour = WARM } else nil)
			end
		end
	end
	clock(out, -10.8, 14.4, 34.75, 1, 9, 5, 2.6)
end

-- ---- The Bijou's projector room -----------------------------------------------------------------

-- Up on the roof: u 1 to 25, v 28 to 43, its floor the roof's top at Y.
Clues.BOOTH = { u0 = 1, u1 = 25, v0 = 27, v1 = 42.6, y = 36.6, h = 10 }
function Clues.booth(out: Out)
	local B = Clues.BOOTH
	local put = maker(out, B.y)
	local BR, CR, RO, TR = "#a5654f", "#e6d6b4", "#8a2f3f", "#d8cdb6"
	local cu, cv, w, d, H = (B.u0 + B.u1) / 2, (B.v0 + B.v1) / 2, B.u1 - B.u0, B.v1 - B.v0, B.h
	local function shell(n: string, u: number, y: number, v: number, pw: number, h: number, pd: number)
		put(n, u, y, v, pw, h, pd, BR, "Brick", { lod = "both", solid = true })
	end
	shell("BoothFront", cu, H / 2, B.v0 + 0.5, w, H, 1)
	for _, s in { -1, 1 } do
		shell("BoothSide", cu + s * (w / 2 - 0.5), H / 2, cv, 1, H, d - 2)
	end
	-- (The back wall, its door standing open on to the roof's edge by the ladder.)
	local D0, D1 = B.u0 + 3, B.u0 + 7.4
	shell("BoothBack", (B.u0 + D0) / 2, H / 2, B.v1 - 0.5, D0 - B.u0, H, 1)
	shell("BoothBack", (D1 + B.u1) / 2, H / 2, B.v1 - 0.5, B.u1 - D1, H, 1)
	shell("BoothBack", (D0 + D1) / 2, (7.6 + H) / 2, B.v1 - 0.5, D1 - D0, H - 7.6, 1)
	put("BoothRoof", cu, H + 0.3, cv, w + 1, 0.6, d + 1, "#55504e", "Slate", { lod = "both", solid = true })
	local leaf = put("BoothDoor", D1 + 2.3, 3.75, B.v1 + 0.2, 4.3, 7.4, 0.3, RO, "Metal", { lod = "both" })
	leaf.ry = 0
	put("BoothDoorBar", D1 + 3.8, 3.6, B.v1 + 0.45, 0.3, 1.4, 0.3, "#d9b45a", "Metal", FINE())
	put("BoothWindow", 19, 6, B.v1 + 0.04, 3, 2.6, 0.12, "#ffe3b0", "Glass", { lod = "both", lamp = "#ffd890" })
	put("BoothDoorLampArm", (D0 + D1) / 2, 8.8, B.v1 + 0.5, 0.25, 0.25, 1.1, IRON, "Metal", NEAR())
	box(out, "BoothDoorLamp", "Ball", (D0 + D1) / 2, B.y + 8.5, B.v1 + 1.1, 0.9, 0.9, 0.9, "#fff1cf", "Neon", NEAR({ lamp = "#ffe0a4", light = { range = 14, brightness = 0.7, colour = WARM } }))
	-- Inside: painted walls, boards, a tin ceiling.
	local i0, i1, j0, j1 = B.u0 + 1, B.u1 - 1, B.v0 + 1, B.v1 - 1
	put("BoothFloor", cu, 0.06, cv, w - 2, 0.12, d - 2, "#7a5a40", "WoodPlanks", NEAR())
	put("BoothPaint", cu, 5, j0 + 0.05, w - 2, 9.9, 0.1, CR, "SmoothPlastic", NEAR())
	for _, q in { { i0 + 0.05, 1 }, { i1 - 0.05, 1 } } do
		put("BoothPaint", q[1], 5, cv, 0.1, 9.9, d - 2.2, CR, "SmoothPlastic", NEAR())
	end
	put("BoothPaint", (D1 + i1) / 2, 5, j1 - 0.05, i1 - D1, 9.9, 0.1, CR, "SmoothPlastic", NEAR())
	put("BoothWains", cu, 1.6, j0 + 0.15, w - 2.3, 3, 0.12, RO, "Wood", NEAR())
	put("BoothWains", i0 + 0.16, 1.6, cv, 0.12, 3, d - 2.6, RO, "Wood", NEAR())
	put("BoothWains", i1 - 0.16, 1.6, cv, 0.12, 3, d - 2.6, RO, "Wood", NEAR())
	-- Two projectors at their ports, lamphouses glowing, reels fore and aft.
	for k = 0, 1 do
		local u = 13 + k * 7
		put("PortFrame", u, 5.6, j0 + 0.2, 2.2, 1.8, 0.2, IRON, "Metal", NEAR())
		put("PortGlass", u, 5.6, j0 + 0.33, 1.6, 1.2, 0.08, "#dfeeff", "Neon", NEAR({ lamp = "#dfeeff" }))
		post(out, "ProjectorFoot", u, B.y + 0.12, 32.4, 0.4, 3.4, IRON, "Metal", NEAR())
		post(out, "ProjectorPost", u, B.y + 0.5, 32.4, 3.4, 1.1, IRON, "Metal", SOLID())
		put("ProjectorBed", u, 4, 32.2, 1.5, 0.4, 5.6, IRON, "Metal", NEAR())
		put("ProjectorBody", u, 5.3, 31.2, 1.3, 2.2, 1.8, "#4a5358", "Metal", NEAR())
		put("LampHouse", u, 5.4, 33.6, 1.8, 2.3, 2.6, "#3a4247", "Metal", SOLID())
		post(out, "LampFlue", u, B.y + 6.5, 33.6, 3.4, 0.7, "#8d979d", "Metal", NEAR())
		put("LampSlot", u + 0.93, 5.5, 33.6, 0.06, 0.5, 1.4, "#ffcf7a", "Neon", NEAR({ lamp = "#ffcf7a" }))
		local lens = box(out, "ProjectorLens", "Cylinder", u, B.y + 5.6, 29.7, 1.5, 0.9, 0.9, "#d9b45a", "Metal", NEAR())
		lens.ry = HALF_PI
		for _, r in { { 7.6, 30.6 }, { 2.9, 31.4 } } do
			local disc = box(out, "ReelDisc", "Cylinder", u, B.y + r[1], r[2], 0.5, 2.6, 2.6, "#26221f", "SmoothPlastic", NEAR())
			disc.ry = 0
			for _, s in { -1, 1 } do
				local side = box(out, "ReelSide", "Cylinder", u + s * 0.3, B.y + r[1], r[2], 0.1, 3, 3, CHROME, "Metal", NEAR())
				side.ry = 0
				local hub = box(out, "ReelHub", "Cylinder", u + s * 0.36, B.y + r[1], r[2], 0.1, 0.9, 0.9, RO, "Metal", FINE())
				hub.ry = 0
			end
			rod(out, "ReelArm", { u + 0.75, B.y + r[1], r[2] }, { u + 0.75, B.y + (if r[1] > 5 then 6 else 4), 31.4 }, 0.25, IRON, "Metal", FINE())
			rod(out, "ReelPin", { u + 0.85, B.y + r[1], r[2] }, { u + 0.3, B.y + r[1], r[2] }, 0.2, IRON, "Metal", FINE())
		end
	end
	-- The splicing bench on the left: a lit glass top, a strip of film across it, winders each end.
	local S = Clues.SPOTS.reel
	put("SpliceTop", 3.4, 3.4, S[3], 2.7, 0.4, 8.4, "#8a5a34", "Wood", SOLID())
	for _, e in { -3.8, 3.8 } do
		put("SpliceLeg", 3.4, 1.66, S[3] + e, 2.3, 3.1, 0.4, "#7a4d2c", "Wood", NEAR())
	end
	put("SpliceLight", 3.6, 3.63, S[3], 1.6, 0.08, 3.4, "#fff6df", "Neon", NEAR({ lamp = "#fff0c8" }))
	put("SpliceFilm", 3.6, 3.7, S[3], 0.7, 0.05, 6.2, "#26221f", "SmoothPlastic", FINE())
	for k = 0, 5 do
		put("FilmFrame", 3.6, 3.74, S[3] - 2 + k * 0.8, 0.46, 0.04, 0.56, "#cbbfa4", "SmoothPlastic", FINE())
	end
	for _, s in { -1, 1 } do
		put("WinderPost", 3.6, 4.4, S[3] + s * 3.4, 0.3, 1.6, 0.3, IRON, "Metal", NEAR())
		local r = box(out, "WinderReel", "Cylinder", 3.2, B.y + 5, S[3] + s * 3.4, 0.3, 2, 2, CHROME, "Metal", NEAR())
		r.ry = 0
	end
	stool(out, 6.2, B.y + 0.12, S[3] - 1.6, 2.4, RO)
	hanging(out, 3.8, B.y + 7.4, S[3], B.y + H, "#8a2f3f", { range = 16, brightness = 0.8, colour = WARM })
	-- Shelves of film cans down the right-hand wall, a bill for tonight's picture, a fire bucket.
	for r = 0, 3 do
		put("CanShelf", 22.7, 2.2 + r * 1.9, 36, 2, 0.2, 9.6, "#8a5a34", "Wood", NEAR())
		for k = 0, 3 do
			local n = 1 + (r * 3 + k * 2) % 3
			for j = 0, n - 1 do
				post(out, "FilmCan", 22.7, B.y + 2.3 + r * 1.9 + j * 0.42, 32.4 + k * 2.4, 0.4, 1.8, if (r + k + j) % 3 == 0 then "#c9b48a" else "#b9c4ca", "Metal", FINE())
			end
		end
	end
	for _, e in { -4.7, 4.7 } do
		put("ShelfEnd", 22.7, 4.6, 36 + e, 2, 8.9, 0.2, "#8a5a34", "Wood", NEAR())
	end
	put("BoothBill", 14.6, 5.8, j1 - 0.16, 4, 5.4, 0.1, "#1b2a4a", "SmoothPlastic", words({ text = "MOON\nOVER\nVELORA", tc = "#ffe07a", pad = 0.12 }))
	post(out, "FireBucket", 11, B.y + 0.12, 40.4, 1.3, 1.3, "#c8372d", "Metal", NEAR())
	hanging(out, 16.6, B.y + 8, 36.6, B.y + H, "#8a2f3f", { range = 20, brightness = 0.7, colour = WARM })
	-- The iron ladder up the back of the house, from the lot to the roof's edge.
	local LU, LV = (D0 + D1) / 2, 46.9
	local climb = box(out, "LadderClimb", "Truss", LU, 19, LV, 2, 38, 2, IRON, "Metal", { lod = "both", solid = true })
	climb.t = 1
	for _, s in { -1, 1 } do
		put("LadderRail", LU + s * 1.05, 20.2 - B.y, LV, 0.3, 40.4, 0.3, IRON, "Metal", { lod = "both" })
		rod(out, "LadderHoop", { LU + s * 1.05, B.y + 3.6, LV }, { LU + s * 1.05, B.y + 0.2, LV - 2.6 }, 0.25, IRON, "Metal", NEAR())
		for _, y in { 6, 16, 26 } do
			put("LadderStay", LU + s * 1.05, y - B.y, 46.4, 0.25, 0.25, 0.9, IRON, "Metal", NEAR())
		end
	end
	for k = 0, 24 do
		put("LadderRung", LU, 1 + k * 1.5 - B.y, LV, 2, 0.2, 0.2, IRON, "Metal", if k % 2 == 0 then NEAR() else FINE())
	end
	local sign = put("LadderSign", LU + 3.2, 6 - B.y, 46.2, 3.4, 2, 0.12, TR, "Metal", words({ text = "PROJECTOR\nROOM", tc = "#8a2f3f", pad = 0.1 }))
	sign.ry = math.pi
end

-- ---- The Velora Herald --------------------------------------------------------------------------

-- Its front office and darkroom: u -21.6 to -7.4, v 1.4 to 31, floor at 1.2.
function Clues.herald(out: Out)
	local Y = 1.2
	local put = maker(out, Y)
	local CREAM, NAVY, WOOD = "#e6dcc4", "#26344a", "#7a4d2c"
	local u0, u1, v0, v1, H = -22, -7.25, 1.4, 31, 14.6
	local cu, w = (u0 + u1) / 2, u1 - u0
	box(out, "HeraldFloor", "Block", cu, Y / 2, (v0 + v1) / 2, w, Y, v1 - v0, "#8a6a48", "WoodPlanks", SOLID())
	put("HeraldCeiling", cu, H - 0.1, (v0 + v1) / 2, w, 0.2, v1 - v0, "#efe6d2", "SmoothPlastic", NEAR())
	put("HeraldWall", u0 + 0.05, H / 2, 8, 0.1, H, 13.2, CREAM, "SmoothPlastic", NEAR())
	put("HeraldDado", u0 + 0.16, 1.8, 8, 0.14, 3.6, 13, NAVY, "Wood", NEAR())
	put("HeraldDado", u1 - 0.08, 1.8, 8, 0.14, 3.6, 13, NAVY, "Wood", NEAR())
	-- The front office: the editor's desk under a green lamp, a typewriter, files, front pages framed.
	put("EditorDesk", -19.2, 2.9, 7.6, 3.6, 0.35, 6.6, WOOD, "Wood", SOLID())
	for _, e in { -2.2, 2.2 } do
		put("DeskDrawers", -19.2, 1.4, 7.6 + e, 3.2, 2.7, 1.7, shade(WOOD, 0.88), "Wood", NEAR())
		for k = 0, 2 do
			put("DrawerPull", -17.5, 0.6 + k * 0.85, 7.6 + e, 0.12, 0.16, 0.7, "#d9b45a", "Metal", FINE())
		end
	end
	put("TypeBody", -19, 3.4, 7.6, 1.5, 0.65, 1.9, "#26221f", "Metal", NEAR())
	put("TypeKeys", -17.9, 3.25, 7.6, 0.8, 0.3, 1.7, "#3a3f42", "Metal", FINE())
	local roll = box(out, "TypeRoll", "Cylinder", -19.4, Y + 3.95, 7.6, 2.3, 0.45, 0.45, "#1d1d1f", "Rubber", FINE())
	roll.ry = HALF_PI
	local page = put("TypePage", -19.6, 4.5, 7.6, 0.06, 1.3, 1.3, "#fbf6e6", "SmoothPlastic", FINE())
	page.rz = 0.2
	post(out, "DeskLampStem", -19.6, Y + 3.07, 5.2, 1.5, 0.16, "#d9b45a", "Metal", NEAR())
	put("DeskLampShade", -19.4, 4.7, 5.2, 0.9, 0.5, 1.9, "#2f8f6a", "Glass", NEAR({ lamp = "#9fe0b8" }))
	for k = 0, 3 do
		put("PaperPile", -19.4 + (k % 2) * 0.1, 3.16 + k * 0.14, 9.9, 1.6, 0.13, 1.2, if k % 2 == 0 then "#f6f0df" else "#e8dfc8", "SmoothPlastic", FINE())
	end
	stool(out, -16.2, Y, 7.6, 2.2, "#9c2b3a")
	for k = 0, 2 do
		put("FileCabinet", -8.7, 2.7, 4 + k * 2.1, 2.4, 5.4, 2, "#5f6f66", "Metal", SOLID())
		for r = 0, 3 do
			put("FileDrawer", -9.95, 0.8 + r * 1.28, 4 + k * 2.1, 0.08, 1.1, 1.8, "#6f8076", "Metal", FINE())
			put("FilePull", -10.03, 0.95 + r * 1.28, 4 + k * 2.1, 0.12, 0.16, 0.6, CHROME, "Metal", FINE())
		end
	end
	for i, t in { "MOTOR SHOW\nTONIGHT", "FAIR WEATHER\nFOR VELORA" } do
		local v = 4.4 + (i - 1) * 6
		local f = put("PageFrame", u0 + 0.25, 8.6, v, 3.6, 4.6, 0.2, "#3a2a1e", "Wood", NEAR())
		f.ry = -HALF_PI
		local p = put("FrontPage", u0 + 0.4, 9.4, v, 3, 1.9, 0.1, "#f6f0df", "SmoothPlastic", words({ text = t, tc = "#1d1d1f", pad = 0.06 }))
		p.ry = -HALF_PI
		for r = 0, 3 do
			put("PageLines", u0 + 0.38, 8 - r * 0.42, v, 0.06, 0.14, 2.7, "#8f8a7c", "SmoothPlastic", FINE())
		end
	end
	hanging(out, cu, Y + 10.4, 8, Y + H - 0.2, NAVY, { range = 20, brightness = 0.9, colour = WARM })
	-- The wall between, a black curtain pulled half back, a red lamp over: somebody's developing.
	put("DarkWall", (u0 - 17.4) / 2, H / 2, 15, -17.4 - u0, H - 0.2, 0.6, CREAM, "SmoothPlastic", SOLID())
	put("DarkWall", (-12.2 + u1) / 2, H / 2, 15, u1 + 12.2, H - 0.2, 0.6, CREAM, "SmoothPlastic", SOLID())
	put("DarkWall", -14.8, (9 + H - 0.1) / 2, 15, 5.2, H - 9.1, 0.6, CREAM, "SmoothPlastic", SOLID())
	put("CurtainRail", -14.8, 8.8, 14.5, 5.8, 0.2, 0.2, "#d9b45a", "Metal", NEAR())
	for k = 0, 3 do
		post(out, "CurtainFold", -17.1 + k * 0.42, Y + 0.1, 14.5 + (k % 2) * 0.14, 8.6, 0.5, "#241d22", "Fabric", NEAR())
	end
	put("DarkSign", -14.8, 10.6, 14.6, 4.6, 1.5, 0.2, "#241d22", "Metal", words({ text = "DARKROOM", tc = "#ff8a7a", glow = true, pad = 0.12 }))
	box(out, "DarkLamp", "Ball", -14.8, Y + 12.2, 14.5, 0.9, 0.9, 0.9, "#ff4a3a", "Neon", NEAR({ lamp = "#ff4a3a" }))
	-- The darkroom: dark walls, one red safelight.
	local RED = "#5a2a2c"
	for _, q in { { u0 + 0.05, 23.2, 0.1, 15.6 }, { u1 - 0.05, 23.2, 0.1, 15.6 } } do
		put("DarkPaint", q[1], H / 2 - 0.05, q[2], q[3], H - 0.3, q[4], RED, "SmoothPlastic", NEAR())
	end
	put("DarkPaint", cu, H / 2 - 0.05, v1 - 0.06, w - 0.2, H - 0.3, 0.1, RED, "SmoothPlastic", NEAR())
	local B = 29
	put("WetBench", cu, 2.9, B, w - 0.4, 0.4, 3.4, "#4a4f52", "Metal", SOLID())
	put("WetFront", cu, 1.35, B + 0.3, w - 0.6, 2.7, 2.6, "#3a2a26", "Wood", NEAR())
	-- Three trays: developer, stop, fix, a print in each, tongs over the edge.
	for k = 0, 2 do
		local u = -19 + k * 3.6
		put("TrayRim", u, 3.3, B - 0.2, 3, 0.4, 2.3, ({ "#e8e2d2", "#c8372d", "#3a5a8c" })[k + 1], "SmoothPlastic", NEAR())
		put("TrayWater", u, 3.46, B - 0.2, 2.6, 0.12, 1.9, "#8fa7ad", "Glass", NEAR())
		put("TrayPrint", u, 3.54, B - 0.2, 1.7, 0.05, 1.3, ({ "#d9d2c2", "#b9b2a4", "#8f897e" })[k + 1], "SmoothPlastic", FINE())
		rod(out, "Tongs", { u + 1, Y + 3.6, B - 0.6 }, { u + 1.9, Y + 3.9, B - 1.4 }, 0.12, CHROME, "Metal", FINE())
	end
	-- The enlarger on the right, bottles on the shelf over.
	put("EnlargerBase", -9.4, 3.2, B - 0.1, 2.4, 0.25, 2.4, "#3a3f42", "Metal", NEAR())
	put("EnlargerPost", -9.4, 5.6, B + 0.9, 0.35, 4.8, 0.35, CHROME, "Metal", NEAR())
	put("EnlargerArm", -9.4, 6.6, B + 0.4, 0.4, 0.4, 1.2, CHROME, "Metal", FINE())
	post(out, "EnlargerHead", -9.4, Y + 6, B - 0.3, 1.8, 1.4, "#26221f", "Metal", NEAR())
	post(out, "EnlargerLens", -9.4, Y + 5.4, B - 0.3, 0.65, 0.7, CHROME, "Metal", FINE())
	put("BottleShelf", -16.6, 7, v1 - 0.8, 9.4, 0.25, 1.3, WOOD, "Wood", NEAR())
	for k = 0, 8 do
		post(out, "ChemBottle", -20.6 + k, Y + 7.13, v1 - 0.8, 1.2 + (k % 3) * 0.3, 0.75, ({ "#6b3a22", "#2f5a50", "#8a7a5a" })[k % 3 + 1], "Glass", FINE())
	end
	-- Prints pegged up to dry on a line across the room.
	rod(out, "DryLine", { u0 + 0.1, Y + 9.4, 24 }, { u1 - 0.1, Y + 9.4, 24 }, 0.08, "#d8cdb4", "Fabric", NEAR())
	for k = 0, 5 do
		local u = -20 + k * 2.1
		put("DryPrint", u, 8.35, 24, 1.5, 1.9, 0.06, "#f1ead8", "SmoothPlastic", NEAR())
		put("DryPicture", u, 8.45, 23.95, 1.2, 1.3, 0.05, ({ "#6f6a60", "#8f897e", "#5a564e" })[k % 3 + 1], "SmoothPlastic", FINE())
		put("DryPeg", u, 9.4, 24, 0.18, 0.5, 0.2, "#c9a878", "Wood", FINE())
	end
	hanging(out, cu, Y + 11, 24.6, Y + H - 0.2, "#26221f", nil)
	out[#out].c, out[#out].lamp = "#ff5a48", "#ff5a48"
	out[#out].light = { range = 22, brightness = 1.2, colour = "#ff6a58" }
end

-- ---- The Telephone Exchange ---------------------------------------------------------------------

-- Its switchboard room: u -25 to 25, v 1 to 31, floor at 1.2, 15.4 high. Four positions along the
-- back; the third one's operator has gone home, and that chair's yours.
Clues.POSITIONS = { -18, -6, 6, 18 }
function Clues.exchange(out: Out)
	local Y = 1.2
	local put = maker(out, Y)
	local CREAM, GREEN, OAK = "#ece2c8", "#2f4f3f", "#8a5a34"
	local H = 15.4
	box(out, "RoomFloor", "Block", 0, Y / 2 - 0.02, 16, 50, Y - 0.04, 30, "#3a3f42", "Concrete", SOLID())
	for i = 0, 9 do
		for j = 0, 5 do
			if (i + j) % 2 == 0 then
				put("RoomTile", -22.5 + i * 5, 0.02, 3.5 + j * 5, 5, 0.08, 5, "#e8dfc8", "SmoothPlastic", NEAR())
			else
				put("RoomTile", -22.5 + i * 5, 0.02, 3.5 + j * 5, 5, 0.08, 5, "#5f7a6a", "SmoothPlastic", NEAR())
			end
		end
	end
	put("RoomCeiling", 0, H - 0.1, 16, 50, 0.2, 30, "#f6efdc", "SmoothPlastic", NEAR())
	for _, s in { -1, 1 } do
		put("RoomPaint", s * 24.95, H / 2, 16, 0.1, H - 0.2, 29.8, CREAM, "SmoothPlastic", NEAR())
		put("RoomDado", s * 24.82, 1.9, 16, 0.16, 3.8, 29.6, GREEN, "Wood", NEAR())
		put("RoomRail", s * 24.76, 3.9, 16, 0.3, 0.3, 29.6, OAK, "Wood", FINE())
		-- (The front wall, either side of the door.)
		put("RoomPaint", s * 14.4, H / 2, 1.05, 21, H - 0.2, 0.1, CREAM, "SmoothPlastic", NEAR())
		put("RoomDado", s * 14.4, 1.9, 1.18, 21, 3.8, 0.16, GREEN, "Wood", NEAR())
	end
	put("RoomPaint", 0, H / 2, 30.95, 49.8, H - 0.2, 0.1, CREAM, "SmoothPlastic", NEAR())
	-- The boards: an oak cabinet each, a wall of jacks and little lamps, a desk of plugs and keys.
	for k, u in Clues.POSITIONS do
		put("BoardCase", u, 5, 29.2, 11.4, 9.8, 3, OAK, "Wood", SOLID())
		put("BoardCrown", u, 10.1, 29.1, 11.9, 0.5, 3.4, shade(OAK, 0.8), "Wood", NEAR())
		put("BoardFace", u, 6.8, 27.65, 10.4, 5.4, 0.16, "#1f2422", "SmoothPlastic", NEAR())
		put("BoardNumber", u, 9.8, 27.5, 1.6, 0.6, 0.1, "#d9b45a", "Metal", words({ text = tostring(k), tc = "#1f2422", pad = 0.02 }))
		put("BoardDesk", u, 3.3, 26.6, 11.4, 0.4, 2.8, OAK, "Wood", SOLID())
		put("BoardKnee", u, 1.6, 27.4, 11, 3.1, 0.3, shade(OAK, 0.85), "Wood", NEAR())
		for r = 0, 3 do
			for c = 0, 9 do
				local x = u - 4.5 + c * 1
				local j = box(out, "Jack", "Cylinder", x, Y + 5 + r * 1.1, 27.55, 0.1, 0.42, 0.42, "#d9b45a", "Metal", FINE())
				j.ry = HALF_PI
				if (r + c + k) % 3 == 0 then
					box(out, "JackLamp", "Ball", x, Y + 5.45 + r * 1.1, 27.52, 0.24, 0.24, 0.24, if (r * c + k) % 2 == 0 then "#ffcf7a" else "#8fe0b0", "Neon", FINE({ lamp = "#ffcf7a" }))
				end
			end
		end
		for c = 0, 7 do
			post(out, "PlugBase", u - 4.2 + c * 1.2, Y + 3.5, 27, 0.6, 0.3, if c % 2 == 0 then "#c8372d" else "#d9b45a", "Metal", FINE())
			put("KeySwitch", u - 4.2 + c * 1.2, 3.62, 26.2, 0.2, 0.35, 0.4, "#f3efe4", "SmoothPlastic", FINE())
			if (c + k) % 3 == 0 and k ~= 3 then
				local top = { u - 4.5 + (c * 3 + k) % 10, Y + 5 + (c + k) % 4 * 1.1, 27.4 }
				local low = { (u - 4.2 + c * 1.2 + top[1]) / 2, Y + 4.4, 26.4 }
				rod(out, "Cord", { u - 4.2 + c * 1.2, Y + 4.1, 27 }, low, 0.12, "#c8372d", "Fabric", FINE())
				rod(out, "Cord", low, top, 0.12, "#c8372d", "Fabric", FINE())
			end
		end
		stool(out, u, Y + 0.06, 23.8, 2.4, if k == 3 then "#9c2b3a" else GREEN)
		put("StoolBack", u, 3.6, 22.95, 1.7, 1.2, 0.2, if k == 3 then "#9c2b3a" else GREEN, "Fabric", NEAR())
		rod(out, "StoolBackPost", { u, Y + 2.2, 23.2 }, { u, Y + 3.4, 22.95 }, 0.2, CHROME, "Metal", FINE())
	end
	-- (Yours: the headset left on the desk.)
	local P = Clues.SPOTS.switchboard
	local band = box(out, "HeadsetPad", "Cylinder", P[1] - 1, Y + 3.62, 25.8, 0.25, 0.8, 0.8, "#1d1d1f", "Rubber", NEAR())
	band.rz = HALF_PI
	rod(out, "HeadsetBand", { P[1] - 1, Y + 3.6, 25.8 }, { P[1] + 0.4, Y + 3.6, 26.3 }, 0.16, CHROME, "Metal", FINE())
	-- Over them, what every operator says first; a clock; the town's lines on a map.
	put("SayBoard", 0, 12.8, 30.75, 22, 2.4, 0.3, GREEN, "Wood", words({ text = "NUMBER, PLEASE", tc = "#fff1c9", pad = 0.14 }))
	clock(out, 15, 12.8, 30.8, 1, 9, 20, 2.6)
	local map = put("LineMap", -24.6, 9, 17, 11, 7, 0.2, "#f1e6c8", "SmoothPlastic", NEAR())
	map.ry = -HALF_PI
	for i, q in { { 0, 0, 10, 0.16 }, { 0, 0, 0.16, 6.2 }, { 0, 2.4, 8, 0.12 }, { 0, -2.4, 8, 0.12 }, { 4, 0, 0.12, 4.9 }, { -4, 0, 0.12, 4.9 } } do
		put("MapLine", -24.46, 9 + q[2], 17 + q[1], 0.06, q[4], q[3], if i <= 2 then "#c8372d" else "#5f7a6a", "SmoothPlastic", FINE())
	end
	-- The supervisor's desk by the door, a bench to wait on, a palm.
	put("ChiefDesk", 15.6, 2.9, 9, 7, 0.4, 3.6, OAK, "Wood", SOLID())
	for _, e in { -2.7, 2.7 } do
		put("ChiefDrawers", 15.6 + e, 1.4, 9, 1.5, 2.7, 3.1, shade(OAK, 0.85), "Wood", NEAR())
	end
	put("ChiefPhone", 14, 3.4, 9, 1.1, 0.6, 1.1, "#1d1d1f", "SmoothPlastic", NEAR())
	put("ChiefReceiver", 14, 3.9, 9, 1.7, 0.35, 0.4, "#1d1d1f", "SmoothPlastic", FINE())
	put("ChiefBook", 16.8, 3.24, 9, 1.8, 0.26, 1.4, "#9c2b3a", "SmoothPlastic", FINE())
	put("WaitBench", -17, 2.1, 4, 9, 0.35, 2.2, OAK, "Wood", SOLID())
	put("WaitBack", -17, 3.7, 3.1, 9, 2.6, 0.3, OAK, "Wood", NEAR())
	for _, e in { -4, 4 } do
		put("WaitLeg", -17 + e, 1, 4, 0.4, 1.9, 1.9, shade(OAK, 0.85), "Wood", NEAR())
	end
	for _, u in { -15, 0, 15 } do
		post(out, "GlobeStem", u, Y + 11.6, 14, 3.6, 0.2, "#d9b45a", "Metal", NEAR())
		box(out, "GlobeLamp", "Ball", u, Y + 10.8, 14, 2, 2, 2, "#f4e2b8", "Neon", NEAR({ lamp = "#ffe0a4", light = if u == 0 then { range = 34, brightness = 0.8, colour = WARM } else { range = 22, brightness = 0.6, colour = WARM } }))
	end
end

-- ---- Station VLRA --------------------------------------------------------------------------------

-- Its mast (feet at y on the rise, `foot` out from its middle, closing to `tip` at the top) and the
-- way up: a ladder on alternate faces to each deck, the next one starting from that deck's far side,
-- so whoever loses their grip comes down on the deck they climbed from.
Clues.MAST = { v = 44, y = 1.4, h = 150, foot = 7, tip = 0.9, decks = { 36, 72, 108, 140 } }
function Clues.mastHalf(h: number): number
	local M = Clues.MAST
	return M.foot + (M.tip - M.foot) * h / M.h
end
-- Ladder k: which face it's on (-1 the station's side), how far out, and from and to what heights.
function Clues.ladder(k: number): { side: number, out: number, from: number, to: number }
	local M = Clues.MAST
	local from = M.decks[k - 1] or 0
	return { side = if k % 2 == 1 then -1 else 1, out = Clues.mastHalf(from) + 1.3, from = from, to = M.decks[k] }
end
-- Deck k: from v0 to v1 out from the mast's middle, `half` to either side.
function Clues.deck(k: number): { v0: number, v1: number, half: number, y: number }
	local M = Clues.MAST
	local up = Clues.ladder(k)
	local near = up.side * (up.out - 1)
	local far = -up.side * (if M.decks[k + 1] then Clues.ladder(k + 1).out + 6 else 5)
	return { v0 = math.min(near, far), v1 = math.max(near, far), half = if k <= 2 then 8.4 else 6.6, y = M.decks[k] }
end
function Clues.mast(out: Out)
	local M = Clues.MAST
	local put = maker(out, M.y)
	local GREY, RED, WHITE = "#8b9298", "#c8372d", "#f3efe4"
	for k = 1, #M.decks do
		local L, D = Clues.ladder(k), Clues.deck(k)
		local long, mid = D.v1 - D.v0, (D.v0 + D.v1) / 2
		-- The ladder: an unseen truss to climb inside rails and rungs.
		local lv = M.v + L.side * L.out
		-- (TrussParts are 2 by 2 and a whole number of 2s high.)
		box(out, "MastClimb", "Truss", 0, M.y + (L.from + L.to) / 2, lv, 2, L.to - L.from, 2, GREY, "Metal", { lod = "both", solid = true, t = 1 })
		for _, s in { -1, 1 } do
			put("LadderRail", s * 0.95, (L.from + L.to) / 2 + 0.05, lv, 0.24, L.to - L.from, 0.34, "#e8bd3a", "Metal", { lod = "both" })
		end
		for r = 1, L.to - L.from - 1 do
			local bar = box(out, "LadderRung", "Cylinder", 0, M.y + L.from + r, lv, 1.8, 0.2, 0.2, "#e8bd3a", "Metal", if r % 2 == 0 then NEAR() else FINE())
			bar.solid = nil
		end
		for q = 1, 4 do
			-- (Stays from the ladder to the mast's face.)
			local h = L.from + (L.to - L.from) * (q - 0.5) / 4
			for _, s in { -1, 1 } do
				rod(out, "LadderStay", { s * 0.95, M.y + h, lv }, { s * Clues.mastHalf(h) * 0.9, M.y + h, M.v + L.side * Clues.mastHalf(h) }, 0.2, GREY, "Metal", NEAR())
			end
		end
		-- The deck: planks on a frame, a kick board, two rails with a gap for the ladder.
		put("MastDeck", 0, D.y - 0.25, M.v + mid, D.half * 2, 0.5, long, "#7d6a52", "WoodPlanks", { lod = "both", solid = true })
		for _, s in { -1, 1 } do
			put("DeckBeam", s * (D.half - 0.2), D.y - 0.6, M.v + mid, 0.5, 0.9, long + 0.3, GREY, "Metal", NEAR())
			put("DeckBeam", 0, D.y - 0.6, M.v + (if s < 0 then D.v0 else D.v1), D.half * 2, 0.9, 0.4, GREY, "Metal", NEAR())
			for _, h in { 1.9, 3.6 } do
				put("DeckRail", s * (D.half - 0.15), D.y + h, M.v + mid, 0.24, 0.24, long, if h > 2 then RED else WHITE, "Metal", NEAR())
			end
			local wall = put("DeckGuard", s * (D.half - 0.15), D.y + 2.4, M.v + mid, 0.3, 4.8, long, GREY, "SmoothPlastic", SOLID({ t = 1 }))
			wall.lod = "both"
			local n = math.max(2, math.floor(long / 4))
			for i = 0, n do
				post(out, "DeckPost", s * (D.half - 0.15), M.y + D.y, M.v + D.v0 + 0.15 + (long - 0.3) * i / n, 3.7, 0.3, WHITE, "Metal", NEAR())
			end
			-- The two ends: the ladder comes up through the middle of one.
			local v = M.v + (if s < 0 then D.v0 + 0.15 else D.v1 - 0.15)
			local gap = if s == L.side then 1.7 else 0
			for _, e in { -1, 1 } do
				local w = D.half - gap
				for _, h in { 1.9, 3.6 } do
					put("DeckRail", e * (gap + w / 2), D.y + h, v, w, 0.24, 0.24, if h > 2 then RED else WHITE, "Metal", NEAR())
				end
				local g = put("DeckGuard", e * (gap + w / 2), D.y + 2.4, v, w, 4.8, 0.3, GREY, "SmoothPlastic", SOLID({ t = 1 }))
				g.lod = "both"
				post(out, "DeckPost", e * math.max(gap, 0.01), M.y + D.y, v, 3.7, 0.3, WHITE, "Metal", NEAR())
				-- Struts under the overhang, back to the legs.
				local h = D.y - 7
				if (math.abs(if s < 0 then D.v0 else D.v1)) > Clues.mastHalf(D.y) + 2 then
					rod(out, "DeckStrut", { e * (D.half - 0.6), M.y + D.y - 0.8, v }, { e * Clues.mastHalf(h), M.y + h, M.v + s * Clues.mastHalf(h) }, 0.34, GREY, "Metal", NEAR())
				end
			end
		end
		-- A windsock on its corner, blowing the way the wind goes.
		local far = if L.side < 0 then D.v1 - 0.15 else D.v0 + 0.15
		post(out, "SockPole", D.half - 0.15, M.y + D.y, M.v + far, 8, 0.22, WHITE, "Metal", NEAR())
		for i = 0, 3 do
			local s0 = box(out, "Windsock", "Cylinder", D.half + 0.7 + i * 1.05, M.y + D.y + 7.6 - i * 0.12, M.v + far, 1.08, 1.5 - i * 0.22, 1.5 - i * 0.22, if i % 2 == 0 then "#e8642e" else WHITE, "Fabric", NEAR())
			s0.rz = -0.11
		end
	end
	-- The top deck: the aerial's box with its door hanging open, the loose cable, a work lamp.
	local top = M.decks[#M.decks]
	local P = Clues.SPOTS.aerial
	put("AerialBox", P[1], top + 3.3, M.v - 0.9, 2.2, 3, 1, "#2f7d8c", "Metal", SOLID())
	put("AerialPanel", P[1], top + 3.3, M.v - 1.44, 1.8, 2.6, 0.08, "#1f2422", "Metal", NEAR())
	put("AerialDoor", P[1] + 1.45, top + 3.3, M.v - 2.2, 0.14, 2.8, 1.9, "#2f7d8c", "Metal", NEAR()).ry = -0.4
	for _, h in { 2.3, 4.3 } do
		put("AerialHinge", P[1] + 1.12, top + h, M.v - 1.4, 0.3, 0.3, 0.3, GREY, "Metal", FINE())
	end
	post(out, "AerialStand", P[1], M.y + top, M.v - 0.9, 1.8, 0.4, GREY, "Metal", NEAR())
	for i = 0, 2 do
		local d = box(out, "AerialDial", "Cylinder", P[1] - 0.55 + i * 0.55, M.y + top + 4.1, M.v - 1.5, 0.12, 0.42, 0.42, "#f4e2b8", "SmoothPlastic", FINE())
		d.ry = HALF_PI
		box(out, "AerialSocket", "Cylinder", P[1] - 0.55 + i * 0.55, M.y + top + 2.8, M.v - 1.5, 0.12, 0.34, 0.34, "#d9b45a", "Metal", FINE()).ry = HALF_PI
	end
	local prev = { P[1] - 0.6, M.y + top + 6.4, M.v - 0.6 }
	for i, q in { { -0.9, 4.2, -2 }, { -1.5, 1.6, -2.3 }, { -0.6, 0.25, -2.6 }, { 0.6, 0.2, -2.9 } } do
		local here = { P[1] + q[1], M.y + top + q[2], M.v + q[3] }
		rod(out, "LooseCable", prev, here, 0.26, "#1d1d1f", "Rubber", NEAR())
		prev = here
		if i == 4 then
			box(out, "CablePlug", "Cylinder", here[1] + 0.3, here[2], here[3], 0.7, 0.42, 0.42, "#d9b45a", "Metal", NEAR())
		end
	end
	box(out, "DeckLamp", "Ball", -1.6, M.y + top + 6, M.v - 0.8, 0.9, 0.9, 0.9, "#fff1cf", "Neon", NEAR({ lamp = "#ffe0a4", light = { range = 18, brightness = 0.9, colour = WARM } }))
	-- The quick way down: a cable to a post on the lawn before the door.
	local Z = Clues.zip()
	rod(out, "SlideCable", Z.from, Z.to, 0.22, "#2b2f33", "Metal", { lod = "both" })
	post(out, "SlidePost", Z.to[1], M.y, Z.to[3], Z.to[2] - M.y + 0.6, 0.9, "#5a4a3a", "Wood", { lod = "both", solid = true })
	post(out, "SlideCollar", Z.to[1], Z.to[2] - 0.3, Z.to[3], 0.6, 1.2, "#e8bd3a", "Metal", NEAR())
end
-- The slide's two ends, in the station's frame.
function Clues.zip(): { from: { number }, to: { number } }
	local M = Clues.MAST
	return { from = { -4, M.y + 148, M.v - 3 }, to = { -38, M.y + 9, -14 } }
end

-- Its studio, in through the front door: u -12.5 to 12.5, v -3 to 19, floor 0.4 over the rise.
function Clues.studio(out: Out)
	local Y = Clues.MAST.y + 0.4
	local put = maker(out, Y)
	local CREAM, TEAL, OAK, RED = "#ece2c8", "#2f7d8c", "#8a5a34", "#c8372d"
	local H = 12.8
	put("StudioFloor", 0, -0.21, 8, 25, 0.42, 22, OAK, "WoodPlanks", SOLID())
	put("StudioSill", 0, -0.21, -4.9, 5.6, 0.42, 3.8, "#d9cfb8", "Limestone", SOLID())
	put("StudioCeiling", 0, H - 0.1, 8, 25, 0.2, 22, "#f6efdc", "SmoothPlastic", NEAR())
	put("StudioRug", 0, 0.04, 7.4, 13, 0.08, 9, RED, "Fabric", NEAR())
	put("StudioRug", 0, 0.06, 7.4, 11.6, 0.08, 7.6, "#e8dcc4", "Fabric", NEAR())
	put("StudioRug", 0, 0.08, 7.4, 10.8, 0.08, 6.8, TEAL, "Fabric", NEAR())
	for _, s in { -1, 1 } do
		put("StudioPaint", s * 12.45, H / 2, 8, 0.1, H, 22, CREAM, "SmoothPlastic", NEAR())
		put("StudioDado", s * 12.34, 1.9, 8, 0.16, 3.8, 21.8, TEAL, "Wood", NEAR())
		put("StudioPaint", s * 7.68, H / 2, -2.95, 9.44, H, 0.1, CREAM, "SmoothPlastic", NEAR())
		put("StudioDado", s * 7.68, 1.9, -2.84, 9.44, 3.8, 0.16, TEAL, "Wood", NEAR())
	end
	-- The back wall in soft padded squares, so a voice sounds close.
	for i = 0, 9 do
		for j = 0, 4 do
			put("StudioPad", -11.25 + i * 2.5, 1.3 + j * 2.56, 18.85, 2.36, 2.42, 0.3, if (i + j) % 2 == 0 then "#d9c9a4" else "#c9b48a", "Fabric", NEAR())
		end
	end
	put("OnAir", 0, 10.6, 18.5, 7.4, 2.2, 0.5, "#3a1614", "SmoothPlastic", words({ text = "ON AIR", tc = "#ff6a5a", glow = true, pad = 0.14 }))
	for _, s in { -1, 1 } do
		put("OnAirEdge", 0, 10.6 + s * 1.2, 18.45, 7.8, 0.24, 0.7, CHROME, "Metal", NEAR())
		put("OnAirEdge", s * 3.8, 10.6, 18.45, 0.24, 2.6, 0.7, CHROME, "Metal", NEAR())
	end
	-- Lou's desk: two turntables, the mixer between them, his microphone on its arm.
	local dv = 12.4
	put("AirDesk", 3.4, 3.1, dv, 12, 0.4, 4, OAK, "Wood", SOLID())
	put("AirDeskFront", 3.4, 1.5, dv - 1.8, 11.6, 2.9, 0.3, TEAL, "Wood", NEAR())
	for k = 0, 5 do
		put("AirDeskSlat", -1.8 + k * 2.08, 1.5, dv - 2, 0.24, 2.7, 0.16, CHROME, "Metal", FINE())
	end
	for _, s in { -1, 1 } do
		put("AirDeskEnd", 3.4 + s * 5.8, 1.5, dv, 0.3, 2.9, 3.8, shade(OAK, 0.85), "Wood", NEAR())
		local u = 3.4 + s * 3.7
		put("DeckCase", u, 3.6, dv, 3.4, 0.6, 3, "#3a3f42", "Metal", NEAR())
		post(out, "Platter", u - 0.2, Y + 3.9, dv, 0.16, 2.6, CHROME, "Metal", NEAR())
		post(out, "Record", u - 0.2, Y + 4.06, dv, 0.08, 2.4, "#161616", "SmoothPlastic", NEAR())
		post(out, "RecordLabel", u - 0.2, Y + 4.1, dv, 0.08, 0.8, if s < 0 then RED else "#e8bd3a", "SmoothPlastic", FINE())
		rod(out, "ToneArm", { u + 1.4, Y + 4.4, dv + 1 }, { u + 0.6, Y + 4.25, dv - 0.5 }, 0.14, CHROME, "Metal", FINE())
		post(out, "ToneArmFoot", u + 1.4, Y + 3.9, dv + 1, 0.6, 0.4, CHROME, "Metal", FINE())
	end
	put("Mixer", 3.4, 3.75, dv + 0.2, 3.2, 0.9, 2.4, TEAL, "Metal", NEAR()).rx = 0.12
	for i = 0, 3 do
		post(out, "MixerKnob", 2.3 + i * 0.74, Y + 4.2, dv + 0.8, 0.2, 0.4, "#f3efe4", "SmoothPlastic", FINE())
		put("MixerMeter", 2.3 + i * 0.74, 4.28, dv - 0.2, 0.55, 0.06, 0.5, "#ffe7b0", "Neon", FINE({ lamp = "#ffd890" }))
	end
	rod(out, "MicArm", { 6.2, Y + 3.3, dv + 1.6 }, { 5.6, Y + 6.6, dv + 0.9 }, 0.18, CHROME, "Metal", NEAR())
	rod(out, "MicArm", { 5.6, Y + 6.6, dv + 0.9 }, { 4.9, Y + 6, dv + 1.4 }, 0.18, CHROME, "Metal", NEAR())
	local mic = post(out, "MicHead", 4.8, Y + 5.1, dv + 1.4, 1.1, 0.75, "#c9d0d4", "Metal", NEAR())
	mic.solid = nil
	for i = 0, 2 do
		post(out, "MicBand", 4.8, Y + 5.3 + i * 0.3, dv + 1.4, 0.1, 0.82, "#3a3f42", "Metal", FINE())
	end
	stool(out, 3.4, Y, 15.6, 2.4, RED)
	-- The tape machine against the left wall: two tall racks of reels and the bench to cut on.
	for k = 0, 1 do
		local v = 7.4 + k * 7.2
		put("TapeRack", -11.2, 4.2, v, 2, 8.4, 4.2, "#8b9298", "Metal", SOLID())
		put("TapeFace", -10.16, 4.4, v, 0.1, 7.6, 3.8, "#2b2f33", "Metal", NEAR())
		for _, s in { -1, 1 } do
			local c = { -10.02, Y + 6.5, v + s * 0.98 }
			box(out, "Reel", "Cylinder", c[1], c[2], c[3], 0.16, 1.8, 1.8, "#c9d0d4", "Metal", NEAR())
			box(out, "ReelTape", "Cylinder", c[1] + 0.05, c[2], c[3], 0.16, 1.35, 1.35, "#5a3a26", "SmoothPlastic", NEAR())
			box(out, "ReelHub", "Cylinder", c[1] + 0.1, c[2], c[3], 0.16, 0.5, 0.5, "#f3efe4", "SmoothPlastic", FINE())
			for i = 0, 2 do
				local an = i * math.pi * 2 / 3 + k
				box(out, "ReelHole", "Cylinder", c[1] + 0.02, c[2] + math.cos(an) * 0.72, c[3] + math.sin(an) * 0.72, 0.16, 0.24, 0.24, "#2b2f33", "SmoothPlastic", FINE())
			end
		end
		put("TapeHead", -9.95, 4.9, v, 0.4, 0.7, 1.4, CHROME, "Metal", NEAR())
		rod(out, "TapeRun", { -9.9, Y + 5.8, v - 1.7 }, { -9.8, Y + 4.9, v - 0.6 }, 0.1, "#5a3a26", "SmoothPlastic", FINE())
		rod(out, "TapeRun", { -9.8, Y + 4.9, v + 0.6 }, { -9.9, Y + 5.8, v + 1.7 }, 0.1, "#5a3a26", "SmoothPlastic", FINE())
		for i = 0, 2 do
			box(out, "RackKnob", "Cylinder", -10, Y + 3.3, v - 1 + i, 0.24, 0.5, 0.5, "#f3efe4", "SmoothPlastic", FINE())
			box(out, "RackLamp", "Ball", -10.05, Y + 2.3, v - 1 + i, 0.26, 0.26, 0.26, if i == 1 then "#ff8a5a" else "#8fe0b0", "Neon", FINE({ lamp = "#8fe0b0" }))
		end
	end
	put("CutBench", -10.7, 2.9, 11, 3, 0.4, 2.9, OAK, "Wood", SOLID())
	put("CutBenchDoor", -10.7, 1.4, 11, 2.7, 2.7, 2.7, shade(OAK, 0.85), "Wood", NEAR())
	put("CutBlock", -10.3, 3.2, 11, 0.7, 0.24, 2, CHROME, "Metal", NEAR())
	put("CutTape", -10.3, 3.34, 11, 0.24, 0.05, 2.5, "#5a3a26", "SmoothPlastic", FINE())
	put("CutBlade", -9.8, 3.18, 10.2, 0.18, 0.06, 0.8, "#e6ebee", "Metal", FINE()).ry = 0.5
	-- The right wall: a tall shelf of records, a bench to wait on.
	put("RecordShelf", 11.5, 4.4, 4.6, 1.7, 8.8, 8, OAK, "Wood", SOLID())
	local SPINES = { "#c8372d", "#2f7d8c", "#e8bd3a", "#5f7a6a", "#d98a3d", "#6a4a7a", "#f3efe4" }
	for r = 0, 3 do
		put("ShelfDark", 10.62, 1.4 + r * 2.1, 4.6, 0.06, 1.8, 7.5, "#4a2f1c", "Wood", NEAR())
		for i = 0, 17 do
			local h = 1.45 + ((i * 7 + r * 3) % 4) * 0.07
			put("RecordSleeve", 10.56, 0.56 + r * 2.1 + h / 2, 1.05 + i * 0.415, 0.12, h, 0.3 + (i * 5 + r) % 3 * 0.03, SPINES[(i * 3 + r * 5) % 7 + 1], "SmoothPlastic", if i % 2 == 0 then NEAR() else FINE())
		end
	end
	put("StudioBench", 7.4, 1.7, -1.4, 7.6, 0.6, 2.2, RED, "Fabric", SOLID())
	put("StudioBenchBack", 7.4, 3, -2.5, 7.6, 2, 0.4, RED, "Fabric", NEAR())
	for _, e in { -3.4, 3.4 } do
		post(out, "StudioBenchLeg", 7.4 + e, Y, -1.4, 1.4, 0.3, CHROME, "Metal", NEAR())
	end
	clock(out, -7.4, 8.6, -2.8, -1, 9, 40, 2.8)

	for _, u in { -6, 6 } do
		hanging(out, u, Y + 9.4, 7.4, Y + H, TEAL, { range = 26, brightness = 0.8, colour = WARM })
	end
end

return Clues
