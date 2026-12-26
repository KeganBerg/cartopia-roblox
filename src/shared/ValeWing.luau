--!strict
-- Hollowmere Lodge's east wing, as it was left on New Year's Eve 1931 (shared/ValeCaves' "ball" and
-- "cellar" rooms): the ballroom, its tables half cleared and half under dust sheets, a champagne
-- tower frozen as it poured, the clocks all stopped at two minutes to midnight, snow through the
-- broken windows, the grand piano up on the bandstand; and under it the wine cellar, whose old cage
-- lift goes down into the glacier. Pieces in shared/IslandKit's shape round each room's frame
-- (u = x, v = z, the way in at v = 0). What changes (the cellar's door, the piano's glow) is
-- client/Vale's.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")
local Caves = shared("ValeCaves")

local Wing = {}

type Piece = { [string]: any }
type Out = { Piece }

local HALF_PI = math.pi / 2
local hash = Kit.hash
local box, post, rod = Kit.box, Kit.post, Kit.rod

local CREAM, CREAM_D = "#d9cfb8", "#bfb296"
local GREEN, GREEN_D = "#2f5148", "#223c36"
local GOLD, BRASS = "#d8b25a", "#a88445"
local SHEET, SHEET_D = "#e9e6dc", "#cfcabd"
local WALNUT, WALNUT_D = "#5a3a24", "#3d2616"
local BLACK = "#17181c"
local SNOW, ICE = "#edf4f9", "#bfe6f7"
local MOON = "#a9cdf0"

-- ---- The ballroom ------------------------------------------------------------------------------------

local HALF, LEN, HIGH = 34, 64, 26
Wing.PIANO = { u = 4, y = 1.8, v = 56 } -- its middle, at the floor; the keys toward -v
Wing.BALL_IN = Caves.at("ball", 0, 3, 5)
Wing.BALL_YAW = math.pi
Wing.BALL_EXIT = Caves.at("ball", 0, 3.4, 1.4)
Wing.PIANO_PROMPT = Caves.at("ball", 4, 4.6, 51.4)
Wing.CELLAR_DOOR = Caves.at("ball", -23, 3.4, 61.6)
Wing.CELLAR_BACK = { x = Wing.CELLAR_DOOR.x, y = Caves.ROOMS.ball.y + 3, z = Wing.CELLAR_DOOR.z - 6, yaw = 0 }

-- A round table for two with a cloth to the floor, set as they left it (or under a sheet).
local function chair(out: Out, u: number, y: number, v: number, ry: number)
	local c, s = math.cos(ry), math.sin(ry)
	local function b(n: string, sh: string, a: number, h: number, q: number, w: number, t: number, d: number, col: string, m: string, lod: string?)
		box(out, n, sh, u + a * c + q * s, y + h, v - a * s + q * c, w, t, d, col, m, { ry = ry, lod = lod or "near" })
	end
	for _, a in { -0.8, 0.8 } do
		b("ChairLeg", "Block", a, 1.05, -0.8, 0.22, 2.1, 0.22, GOLD, "Metal")
		b("ChairLeg", "Block", a, 2.5, 0.8, 0.22, 5, 0.22, GOLD, "Metal")
	end
	b("ChairSeat", "Block", 0, 2.2, 0, 2, 0.3, 2, GOLD, "Metal")
	b("ChairCushion", "Block", 0, 2.45, 0, 1.8, 0.3, 1.8, "#7a2430", "Fabric")
	b("ChairRail", "Block", 0, 4.8, 0.8, 1.9, 0.4, 0.24, GOLD, "Metal")
	b("ChairRail", "Block", 0, 3.4, 0.8, 1.6, 0.2, 0.2, GOLD, "Metal")
	for k = -1, 1 do
		b("ChairSpindle", "Block", k * 0.45, 4, 0.8, 0.12, 1.5, 0.12, GOLD, "Metal", "fine")
	end
end
local function tableSet(out: Out, u: number, v: number, seed: number, sheeted: boolean)
	if sheeted then
		-- Under a dust sheet, chairs tucked in: a lumpy tent with folds to the floor.
		post(out, "DustSheet", u, 0, v, 3.3, 6.6, SHEET, "Fabric", { lod = "both", solid = true })
		box(out, "SheetTop", "Ball", u, 3.3, v, 6.4, 0.9, 6.4, SHEET, "Fabric", { lod = "near" })
		for k = 0, 9 do
			local a = k / 10 * 6.28 + seed
			box(out, "SheetFold", "Wedge", u + math.cos(a) * 3.35, 1.4, v + math.sin(a) * 3.35, 0.9, 2.8, 0.8, if k % 2 == 0 then SHEET_D else SHEET, "Fabric", { lod = "near", ry = HALF_PI - a + math.pi })
		end
		for k = 0, 2 do
			local a = k / 3 * 6.28 + seed
			box(out, "SheetLump", "Ball", u + math.cos(a) * 2.4, 3.5, v + math.sin(a) * 2.4, 2.4, 2.2, 1.4, SHEET, "Fabric", { lod = "near", ry = HALF_PI - a })
		end
		box(out, "SheetSnow", "Ball", u, 3.7, v, 4, 0.4, 4, SNOW, "Snow", { lod = "fine" })
		return
	end
	post(out, "ClothFall", u, 0.15, v, 2.9, 5.2, "#cdc2a8", "Fabric", { lod = "both", solid = true })
	post(out, "ClothTop", u, 3.05, v, 0.14, 5.5, "#d8cdb4", "Fabric", { lod = "both" })
	post(out, "ClothTrim", u, 0.16, v, 0.24, 5.32, GOLD, "Fabric", { lod = "fine" })
	for k = 0, 11 do
		local a = k / 12 * 6.28
		box(out, "ClothFold", "Block", u + math.cos(a) * 2.6, 1.6, v + math.sin(a) * 2.6, 0.36, 2.8, 0.36, "#bfb399", "Fabric", { lod = "fine", ry = -a })
	end
	for k = 0, 2 do
		local a = k / 3 * 6.28 + seed
		local cu, cv = math.cos(a), math.sin(a)
		-- (One chair in three pushed back, as someone stood up.)
		local r = if k == seed % 3 then 5.4 else 4.2
		chair(out, u + cu * r, 0, v + cv * r, math.atan2(cu, cv))
		post(out, "Plate", u + cu * 1.75, 3.19, v + cv * 1.75, 0.08, 1.4, "#f4f2ec", "SmoothPlastic", { lod = "near" })
		post(out, "PlateRim", u + cu * 1.75, 3.2, v + cv * 1.75, 0.04, 1.52, GOLD, "Metal", { lod = "fine" })
		local gu, gv = u + math.cos(a + 0.55) * 1.7, v + math.sin(a + 0.55) * 1.7
		post(out, "GlassFoot", gu, 3.19, gv, 0.05, 0.42, "#dff2fb", "Glass", { lod = "fine", t = 0.3 })
		post(out, "GlassStem", gu, 3.2, gv, 0.45, 0.08, "#dff2fb", "Glass", { lod = "fine", t = 0.3 })
		box(out, "GlassBowl", "Ball", gu, 3.95, gv, 0.42, 0.7, 0.42, "#f2d58a", "Glass", { lod = "near", t = 0.25 })
		if k == 0 then
			-- A paper hat, a mask, streamers.
			box(out, "PartyHat", "Wedge", u + cu * 0.7 + 0.3, 3.7, v + cv * 0.7, 0.8, 1.1, 0.5, ({ "#7a2430", GREEN, GOLD })[seed % 3 + 1], "SmoothPlastic", { lod = "near", ry = a })
		end
	end
	-- The candlestick, its candles burned halfway.
	post(out, "StickFoot", u, 3.19, v, 0.14, 0.9, GOLD, "Metal", { lod = "near" })
	post(out, "StickStem", u, 3.3, v, 1.5, 0.18, GOLD, "Metal", { lod = "near" })
	for k = -1, 1 do
		post(out, "Candle", u + k * 0.6, 4.7 - math.abs(k) * 0.3, v, 0.6 + 0.2 * hash(seed, k + 5), 0.24, "#f3ead2", "SmoothPlastic", { lod = "near" })
		if k ~= 0 then
			rod(out, "StickArm", { u, 4.1, v }, { u + k * 0.6, 4.45, v }, 0.12, GOLD, "Metal", { lod = "fine" })
		end
	end
end

-- A tall boarded window in a side wall (side e): planks nailed across, moonlight between them, a
-- broken pane and the snow that's blown in under it.
local function window(out: Out, e: number, v: number, seed: number)
	local u = e * (HALF - 0.3)
	box(out, "WindowGlow", "Block", u, 11.5, v, 0.2, 15, 6.4, MOON, "Neon", { lod = "near", t = 0.5, light = if seed % 2 == 0 then { range = 26, brightness = 1.1, colour = MOON } else nil })
	box(out, "WindowArch", "Cylinder", u, 19, v, 0.2, 6.4, 6.4, MOON, "Neon", { lod = "near", t = 0.5 })
	for _, q in { -3.4, 3.4 } do
		box(out, "WindowJamb", "Block", u - e * 0.2, 11.4, v + q, 0.9, 15.6, 0.7, CREAM_D, "Wood", { lod = "near" })
	end
	box(out, "WindowSill", "Block", u - e * 0.5, 3.6, v, 1.5, 0.5, 8, CREAM_D, "Wood", { lod = "near" })
	for _, h in { 7, 11, 15 } do
		box(out, "WindowBar", "Block", u - e * 0.1, h, v, 0.4, 0.3, 6.4, CREAM_D, "Wood", { lod = "near" })
	end
	box(out, "WindowBar", "Block", u - e * 0.1, 12, v, 0.4, 16, 0.3, CREAM_D, "Wood", { lod = "near" })
	for k = 0, 5 do
		if (k + seed) % 6 ~= 4 then
			box(out, "WindowBoard", "Block", u - e * 0.55, 5 + k * 2.7, v + (hash(seed, k) - 0.5) * 0.6, 0.3, 1.5, 7.6, if k % 2 == 0 then "#7d6a52" else "#6a5842", "WoodPlanks", { lod = "near", rx = (hash(seed, k + 9) - 0.5) * 0.24 })
		end
	end
	-- Velvet curtains, one half off its rail.
	for _, q in { -1, 1 } do
		local torn = q == (if seed % 2 == 0 then 1 else -1) and seed % 3 == 0
		for j = 0, 2 do
			box(out, "Curtain", "Block", u - e * (0.9 + (j % 2) * 0.25), if torn then 8.5 else 11.4, v + q * (4 + j * 0.75), 0.5, if torn then 12 else 17.4, 0.8, if j % 2 == 0 then "#6b1f2b" else "#571822", "Fabric", { lod = "near", rx = if torn then q * 0.12 else 0 })
		end
		box(out, "CurtainTie", "Block", u - e * 1.05, 7, v + q * 4.75, 0.7, 0.4, 2.5, GOLD, "Fabric", { lod = "fine" })
	end
	rod(out, "CurtainRail", { u - e * 1, 20.6, v - 6.2 }, { u - e * 1, 20.6, v + 6.2 }, 0.3, BRASS, "Metal", { lod = "near" })
	for _, q in { -6.3, 6.3 } do
		box(out, "RailKnob", "Ball", u - e * 1, 20.6, v + q, 0.7, 0.7, 0.7, BRASS, "Metal", { lod = "fine" })
	end
	if seed % 2 == 0 then
		box(out, "SnowDrift", "Ball", u - e * 2, 0, v, 7, 2.6, 9, SNOW, "Snow", { lod = "near" })
		box(out, "SnowDrift", "Ball", u - e * 4.6, 0, v + 2, 6, 1, 6, SNOW, "Snow", { lod = "near" })
		box(out, "SillSnow", "Ball", u - e * 0.7, 3.95, v, 1.5, 0.7, 6.6, SNOW, "Snow", { lod = "near" })
	end
end

-- A big wall clock, stopped at two minutes to midnight. It faces -v.
local function stopped(out: Out, u: number, y: number, v: number, r: number)
	box(out, "ClockRim", "Cylinder", u, y, v, 0.7, r * 2.24, r * 2.24, GOLD, "Metal", { lod = "near", ry = HALF_PI })
	box(out, "ClockFace", "Cylinder", u, y, v - 0.2, 0.5, r * 2, r * 2, "#f4ecd6", "SmoothPlastic", { lod = "near", ry = HALF_PI })
	for k = 0, 11 do
		local a = k / 12 * 6.28318
		box(out, "ClockMark", "Block", u - math.sin(a) * r * 0.84, y + math.cos(a) * r * 0.84, v - 0.48, if k % 3 == 0 then 0.26 else 0.14, r * 0.16, 0.05, BLACK, "SmoothPlastic", { lod = "near", rz = a })
	end
	for _, q in { { -0.017, 0.5, 0.28 }, { -0.209, 0.76, 0.18 } } do
		-- (It faces you across -v: turning left on the dial is +u.)
		local a = -q[1]
		box(out, "ClockHand", "Block", u + math.sin(a) * r * q[2] / 2, y + math.cos(a) * r * q[2] / 2, v - 0.52, q[3], r * q[2], 0.06, BLACK, "Metal", { lod = "near", rz = -a })
	end
	box(out, "ClockBoss", "Cylinder", u, y, v - 0.56, 0.12, 0.5, 0.5, GOLD, "Metal", { lod = "near", ry = HALF_PI })
end

function Wing.ball(): Out
	local out: Out = {}
	-- Shell.
	box(out, "BallFloor", "Block", 0, -1, LEN / 2, HALF * 2 + 4, 2, LEN + 4, "#7a5230", "WoodPlanks", { lod = "both", solid = true })
	box(out, "BallCeiling", "Block", 0, HIGH + 1, LEN / 2, HALF * 2 + 4, 2, LEN + 4, "#9a8f77", "SmoothPlastic", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "BallWall", "Block", e * (HALF + 1), HIGH / 2, LEN / 2, 2, HIGH, LEN + 4, GREEN, "SmoothPlastic", { lod = "both", solid = true })
	end
	box(out, "BallWall", "Block", 0, HIGH / 2, LEN + 1, HALF * 2, HIGH, 2, GREEN, "SmoothPlastic", { lod = "both", solid = true })
	box(out, "BallWall", "Block", 0, HIGH / 2, -1, HALF * 2, HIGH, 2, GREEN, "SmoothPlastic", { lod = "both", solid = true })
	-- The dance floor: a sunburst of pale and dark wood in a brass ring, scuffed and frosted.
	post(out, "DanceRing", 0, 0, 26, 0.06, 37, BRASS, "Metal", { lod = "near" })
	post(out, "DanceFloor", 0, 0, 26, 0.09, 36, "#9b6f42", "WoodPlanks", { lod = "near" })
	for k = 0, 15 do
		local a = k / 16 * 6.28318
		if k % 2 == 0 then
			box(out, "DanceRay", "Block", math.cos(a) * 11.4, 0.1, 26 + math.sin(a) * 11.4, 12, 0.05, 2.6, "#5f3d22", "WoodPlanks", { lod = "near", ry = -a })
		else
			box(out, "DanceRay", "Block", math.cos(a) * 11.4, 0.1, 26 + math.sin(a) * 11.4, 12, 0.05, 0.4, BRASS, "Metal", { lod = "near", ry = -a })
		end
	end
	post(out, "DanceStar", 0, 0.06, 26, 0.08, 8.4, "#5f3d22", "WoodPlanks", { lod = "near" })
	post(out, "DanceStarRim", 0, 0.05, 26, 0.08, 9, BRASS, "Metal", { lod = "near" })
	for k = 0, 8 do
		box(out, "FloorFrost", "Ball", (hash(k, 3) - 0.5) * 52, 0.04, 6 + hash(k, 5) * 42, 5 + 5 * hash(k, 7), 0.14, 4 + 4 * hash(k, 9), "#dcecf5", "Snow", { lod = "fine", t = 0.25, ry = k })
	end
	-- Panelling: a dark dado, gold mouldings, cream pilasters with stepped deco tops, a cornice.
	for _, e in { -1, 1 } do
		box(out, "Dado", "Block", e * (HALF - 0.15), 1.7, LEN / 2, 0.5, 3.4, LEN, GREEN_D, "Wood", { lod = "near" })
		box(out, "DadoRail", "Block", e * (HALF - 0.3), 3.45, LEN / 2, 0.7, 0.3, LEN, GOLD, "Metal", { lod = "near" })
		box(out, "Cornice", "Block", e * (HALF - 0.7), HIGH - 0.7, LEN / 2, 1.6, 1.4, LEN, CREAM, "SmoothPlastic", { lod = "near" })
		box(out, "CorniceGold", "Block", e * (HALF - 1), HIGH - 1.6, LEN / 2, 1, 0.3, LEN, GOLD, "Metal", { lod = "near" })
		for k = 0, 4 do
			local v = 1.8 + k * 15.1
			box(out, "Pilaster", "Block", e * (HALF - 0.7), HIGH / 2 - 0.7, v, 1.4, HIGH - 1.4, 2.6, CREAM, "Marble", { lod = "near", solid = true })
			box(out, "PilasterFoot", "Block", e * (HALF - 0.8), 0.7, v, 1.9, 1.4, 3.2, CREAM_D, "Marble", { lod = "near" })
			for q = 0, 2 do
				box(out, "PilasterCap", "Block", e * (HALF - 0.95 - q * 0.2), HIGH - 4.6 + q * 0.9, v, 1.9 + q * 0.4, 0.8, 3 + q * 0.6, if q == 1 then GOLD else CREAM, if q == 1 then "Metal" else "Marble", { lod = "near" })
			end
			-- A sconce: a gold fan of glass, dark but for the odd one still flickering.
			local lit = k == 1 or k == 3
			for q = -2, 2 do
				box(out, "SconceBlade", "Block", e * (HALF - 1.6), 14.4 - math.abs(q) * 0.3, v + q * 0.42, 0.2, 2.6 - math.abs(q) * 0.5, 0.38, if lit then "#ffd9a0" else "#b9ad92", if lit then "Neon" else "Glass", { lod = "near", rx = -q * 0.14, t = if lit then 0.05 else 0.15, light = if lit and q == 0 then { range = 22, brightness = 1.3, colour = "#ffc98a" } else nil })
			end
			box(out, "SconceCup", "Block", e * (HALF - 1.6), 12.9, v, 0.5, 0.5, 1.7, GOLD, "Metal", { lod = "near" })
		end
		for k = 0, 3 do
			window(out, e, 9.4 + k * 15.1, k + (if e > 0 then 4 else 1))
		end
	end
	for _, w in { { 0.15, 1 }, { LEN - 0.15, -1 } } do
		-- (Either side of the doorway in it: the way you came in, and the cellar's.)
		local door, wide = if w[2] > 0 then 0 else -23, if w[2] > 0 then 5.5 else 4.1
		for _, q in { { -HALF + 0.5, door - wide }, { door + wide, HALF - 0.5 } } do
			local m, l = (q[1] + q[2]) / 2, q[2] - q[1]
			box(out, "Dado", "Block", m, 1.7, w[1], l, 3.4, 0.5, GREEN_D, "Wood", { lod = "near" })
			box(out, "DadoRail", "Block", m, 3.45, w[1] + w[2] * 0.15, l, 0.3, 0.7, GOLD, "Metal", { lod = "near" })
		end
		box(out, "Cornice", "Block", 0, HIGH - 0.72, w[1] + w[2] * 0.55, HALF * 2 - 1, 1.4, 1.6, CREAM, "SmoothPlastic", { lod = "near" })
	end
	-- Coffers in the ceiling, gold edged.
	for a = -2, 2 do
		box(out, "CeilingBeam", "Block", a * 13.4, HIGH - 0.45, LEN / 2, 1.2, 0.9, LEN - 1, CREAM, "SmoothPlastic", { lod = "near" })
	end
	for b = 0, 4 do
		box(out, "CeilingBeam", "Block", 0, HIGH - 0.4, 6 + b * 13, HALF * 2 - 1, 0.75, 1.1, CREAM, "SmoothPlastic", { lod = "near" })
	end
	-- The doors you came through, and the chandelier: down on one chain, half its lamps alight.
	for _, e in { -1, 1 } do
		box(out, "BallDoor", "Block", e * 2.3, 5, 0.3, 4.4, 10, 0.5, WALNUT, "Wood", { lod = "near" })
		for _, h in { 2.8, 7.2 } do
			box(out, "DoorPanel", "Block", e * 2.3, h, 0.6, 3.2, 3.4, 0.16, WALNUT_D, "Wood", { lod = "near" })
		end
		box(out, "DoorHandle", "Block", e * 0.5, 4.8, 0.75, 0.25, 1.4, 0.3, GOLD, "Metal", { lod = "near" })
		box(out, "DoorPost", "Block", e * 5, 5.4, 0.4, 1, 10.8, 0.9, CREAM, "Marble", { lod = "near" })
	end
	box(out, "DoorHead", "Block", 0, 11.2, 0.4, 12, 1.4, 1, CREAM, "Marble", { lod = "near" })
	box(out, "DoorHeadGold", "Block", 0, 12.1, 0.4, 9, 0.5, 0.9, GOLD, "Metal", { lod = "near" })
	stopped(out, 0, 18, LEN - 0.5, 3.6)
	do
		local cu, cy, cv = 0, 20.6, 26
		rod(out, "ChandelierChain", { cu + 0.6, HIGH, cv }, { cu + 0.2, cy + 1, cv }, 0.24, BRASS, "Metal", { lod = "near" })
		for t = 0, 2 do
			local r, y = 5.6 - t * 1.7, cy + t * 1.1
			local n = 16 - t * 4
			for k = 0, n - 1 do
				local a = k / n * 6.28318
				-- (Leaning over: one side hangs lower.)
				local dy = -math.cos(a) * r * 0.14
				local pu, pv = cu + math.cos(a) * r, cv + math.sin(a) * r
				local b = (k + 1) / n * 6.28318
				rod(out, "ChandelierRing", { pu, y + dy, pv }, { cu + math.cos(b) * r, y - math.cos(b) * r * 0.14, cv + math.sin(b) * r }, 0.26, GOLD, "Metal", { lod = "near" })
				for j = 0, 2 do
					box(out, "ChandelierDrop", "Ball", pu, y + dy - 0.6 - j * 0.55, pv, 0.34 - j * 0.05, 0.56, 0.34 - j * 0.05, "#e8f4ff", "Glass", { lod = if j == 0 then "near" else "fine", t = 0.2 })
				end
				if k % 2 == 0 then
					local on = t == 0 and k % 4 == 0
					box(out, "ChandelierLamp", "Ball", pu, y + dy + 0.55, pv, 0.6, 0.9, 0.6, if on then "#ffe0aa" else "#cbbf9f", if on then "Neon" else "Glass", { lod = "near", light = if k == 0 and t == 0 then { range = 44, brightness = 1.5, colour = "#ffcf94" } else nil })
				end
			end
		end
		box(out, "ChandelierBoss", "Ball", cu + 0.1, cy + 0.2, cv, 1.6, 2, 1.6, GOLD, "Metal", { lod = "near" })
	end
	-- The banner, one end down.
	box(out, "BallBanner", "Block", 0, 22.6, 48, 26, 2.8, 0.2, "#7a2430", "Fabric", { lod = "near", text = "HAPPY NEW YEAR 1932", tc = "#ffe2a0", font = "LuckiestGuy" })
	for _, e in { -1, 1 } do
		rod(out, "BannerRope", { e * 13, 23.4, 48 }, { e * 15, HIGH, 48 }, 0.14, BRASS, "Fabric", { lod = "near" })
	end
	-- Tables round the dance floor.
	local at = { { -25, 12 }, { -26, 27 }, { -25, 42 }, { 25, 12 }, { 26, 27 }, { 25, 42 }, { -12, 6.6 }, { 13, 6.6 } }
	for k, q in at do
		tableSet(out, q[1], q[2], k, k % 3 == 2 or k == 7)
	end
	-- The champagne tower, frozen mid-pour, the bottle hanging in its own ice.
	do
		local cu, cv = 21, 52.5
		box(out, "TowerTable", "Block", cu, 1.7, cv, 7, 3.4, 5, "#cdc2a8", "Fabric", { lod = "both", solid = true })
		box(out, "TowerCloth", "Block", cu, 3.45, cv, 7.4, 0.14, 5.4, "#d8cdb4", "Fabric", { lod = "near" })
		box(out, "TowerTrim", "Block", cu, 0.3, cv, 7.1, 0.3, 5.1, GOLD, "Fabric", { lod = "near" })
		for t = 0, 3 do
			local n = 4 - t
			for a = 0, n - 1 do
				for b = 0, n - 1 do
					local gu, gv = cu + (a - (n - 1) / 2) * 0.95, cv + (b - (n - 1) / 2) * 0.95
					local y = 3.52 + t * 1.15
					local edge = a == 0 or b == 0 or a == n - 1 or b == n - 1
					post(out, "TowerFoot", gu, y, gv, 0.06, 0.5, "#e4f3fb", "Glass", { lod = "fine", t = 0.25 })
					post(out, "TowerStem", gu, y, gv, 0.6, 0.1, "#e4f3fb", "Glass", { lod = "fine", t = 0.25 })
					post(out, "TowerCoupe", gu, y + 0.6, gv, 0.5, 0.86, if edge then "#f0d48c" else "#e4f3fb", "Glass", { lod = "near", t = 0.2 })
				end
			end
		end
		for k = 0, 9 do
			local a = k * 0.8
			Caves.spike(out, "TowerIce", cu + math.cos(a) * (0.6 + 0.16 * k), 7.6 - k * 0.42, cv + math.sin(a) * (0.6 + 0.16 * k), 1 + hash(k, 3), 0.36, false, "#f3e2b0", "near")
		end
		rod(out, "FrozenPour", { cu + 0.1, 8.2, cv }, { cu + 1.2, 9.7, cv }, 0.34, "#f3dc98", "Glass", { lod = "near", t = 0.15 })
		rod(out, "Bottle", { cu + 1.5, 10, cv }, { cu + 3.4, 11, cv }, 0.95, "#23432f", "Glass", { lod = "near", t = 0.05 })
		rod(out, "BottleNeck", { cu + 1, 9.72, cv }, { cu + 1.7, 10.1, cv }, 0.4, "#23432f", "Glass", { lod = "near" })
		rod(out, "BottleLabel", { cu + 2.1, 10.32, cv }, { cu + 2.9, 10.74, cv }, 1, "#efe6d2", "SmoothPlastic", { lod = "near" })
		box(out, "BottleIce", "Ball", cu + 2.6, 10.4, cv, 3.2, 2.2, 1.7, ICE, "Glass", { lod = "near", t = 0.6 })
		-- (The ice it hangs by: a column down behind the glasses.)
		rod(out, "BottleColumn", { cu + 3.2, 3.5, cv + 1 }, { cu + 3, 10.2, cv + 0.3 }, 0.9, ICE, "Glass", { lod = "near", t = 0.35 })
	end
	-- The bandstand: two curved steps, brass rail, music stands, a drum kit and a double bass left leaning.
	box(out, "StageTop", "Block", 0, 0.9, 57, 34, 1.8, 14, WALNUT, "WoodPlanks", { lod = "both", solid = true })
	box(out, "StageEdge", "Block", 0, 1.72, 50, 34.2, 0.3, 0.4, GOLD, "Metal", { lod = "near" })
	box(out, "StageStep", "Block", 0, 0.45, 48.8, 14, 0.9, 2.4, WALNUT_D, "WoodPlanks", { lod = "near", solid = true })
	for k = 0, 10 do
		box(out, "StageFront", "Block", -15.6 + k * 3.12, 0.85, 49.9, 2.4, 1.1, 0.14, if k % 2 == 0 then GREEN else GOLD, if k % 2 == 0 then "Wood" else "Metal", { lod = "near" })
	end
	for _, s in { { -12, 53 }, { -9, 55.4 }, { 13, 54 } } do
		post(out, "MusicPole", s[1], 1.8, s[2], 3.6, 0.16, BRASS, "Metal", { lod = "near" })
		post(out, "MusicFoot", s[1], 1.8, s[2], 0.14, 1.5, BRASS, "Metal", { lod = "near" })
		box(out, "MusicDesk", "Block", s[1], 5.6, s[2], 2, 1.5, 0.12, GREEN_D, "Wood", { lod = "near", rx = 0.35 })
		box(out, "MusicSheet", "Block", s[1], 5.66, s[2] + 0.1, 1.4, 1.1, 0.06, "#efe6d2", "SmoothPlastic", { lod = "near", rx = 0.35 })
	end
	do
		local u, v = -12.4, 60
		box(out, "BassDrum", "Cylinder", u, 3.9, v, 1.8, 4, 4, "#7a2430", "SmoothPlastic", { lod = "near", ry = HALF_PI })
		for _, e in { -1, 1 } do
			box(out, "DrumHoop", "Cylinder", u, 3.9, v + e * 0.88, 0.2, 4.2, 4.2, GOLD, "Metal", { lod = "near", ry = HALF_PI })
		end
		box(out, "DrumHead", "Cylinder", u, 3.9, v - 0.93, 0.16, 3.7, 3.7, "#f4ecd6", "SmoothPlastic", { lod = "near", ry = HALF_PI })
		box(out, "DrumName", "Block", u, 3.9, v - 1.05, 3, 1.1, 0.06, "#f4ecd6", "SmoothPlastic", { lod = "near", text = "THE VALE BAND", tc = "#5c1a24", ts = "none", font = "LuckiestGuy", noFrame = true, dressed = true })
		for _, q in { { -3, 3.6, -0.4 }, { 3, 4, 0 } } do
			post(out, "SnareDrum", u + q[1], q[2], v + q[3], 0.9, 2, "#7a2430", "SmoothPlastic", { lod = "near" })
			post(out, "SnareHead", u + q[1], q[2] + 0.88, v + q[3], 0.08, 1.9, "#f4ecd6", "SmoothPlastic", { lod = "near" })
			post(out, "SnareStand", u + q[1], 1.8, v + q[3], q[2] - 1.8, 0.2, BRASS, "Metal", { lod = "near" })
		end
		post(out, "CymbalStand", u + 2.6, 1.8, v + 1.6, 5.4, 0.16, BRASS, "Metal", { lod = "near" })
		post(out, "Cymbal", u + 2.6, 7.1, v + 1.6, 0.1, 2.6, GOLD, "Metal", { lod = "near" })
		-- The double bass against the wall.
		local bu, bv = 14.6, 61.8
		box(out, "BassLower", "Ball", bu, 4, bv, 3.4, 4, 1.3, "#7d4322", "Wood", { lod = "near" })
		box(out, "BassUpper", "Ball", bu, 6.5, bv, 2.5, 3, 1.2, "#7d4322", "Wood", { lod = "near" })
		box(out, "BassNeck", "Block", bu, 9.4, bv, 0.4, 5, 0.4, WALNUT_D, "Wood", { lod = "near" })
		box(out, "BassScroll", "Ball", bu, 12, bv, 0.7, 0.9, 0.8, WALNUT_D, "Wood", { lod = "near" })
		for k = -1, 1 do
			box(out, "BassString", "Block", bu + k * 0.12, 7.6, bv - 0.76, 0.04, 8, 0.04, "#e6dfce", "Metal", { lod = "fine" })
		end
		box(out, "BassBridge", "Block", bu, 4.6, bv - 0.72, 0.9, 0.5, 0.2, "#c8a070", "Wood", { lod = "near" })
		rod(out, "BassPin", { bu, 1.8, bv }, { bu, 2.3, bv }, 0.14, BRASS, "Metal", { lod = "fine" })
	end
	-- The grand piano, black lacquer under a skin of frost, its lid up, one candle on it still lit.
	do
		local P = Wing.PIANO
		local u, y, v = P.u, P.y, P.v
		box(out, "PianoBody", "Block", u - 0.2, y + 3.3, v - 1.2, 6, 1.4, 4.4, BLACK, "SmoothPlastic", { lod = "both", solid = true, refl = 0.1 })
		box(out, "PianoTail", "Block", u - 1.2, y + 3.3, v + 2.4, 4, 1.4, 3.4, BLACK, "SmoothPlastic", { lod = "both", solid = true })
		post(out, "PianoRound", u - 1.2, y + 2.6, v + 4, 1.4, 4, BLACK, "SmoothPlastic", { lod = "near" })
		post(out, "PianoBent", u + 0.8, y + 2.61, v + 0.9, 1.38, 4, BLACK, "SmoothPlastic", { lod = "near" })
		box(out, "PianoStrings", "Block", u - 0.8, y + 4.04, v + 0.4, 4.4, 0.06, 6, GOLD, "Metal", { lod = "near" })
		for k = 0, 9 do
			box(out, "PianoString", "Block", u - 2.6 + k * 0.4, y + 4.1, v + 0.6, 0.05, 0.05, 6 - k * 0.3, "#e6dfce", "Metal", { lod = "fine" })
		end
		box(out, "PianoLid", "Block", u - 2, y + 6.3, v + 1, 6, 0.2, 7, BLACK, "SmoothPlastic", { lod = "near", rz = -0.85 })
		rod(out, "PianoProp", { u + 1.6, y + 4, v }, { u - 0.4, y + 7.5, v }, 0.16, WALNUT, "Wood", { lod = "near" })
		box(out, "PianoKeyBed", "Block", u - 0.2, y + 2.9, v - 4, 6, 0.6, 1.6, BLACK, "SmoothPlastic", { lod = "near" })
		for _, e in { -1, 1 } do
			box(out, "PianoCheek", "Block", u - 0.2 + e * 2.85, y + 3.4, v - 4, 0.3, 0.8, 1.6, BLACK, "SmoothPlastic", { lod = "near" })
		end
		box(out, "PianoKeys", "Block", u - 0.2, y + 3.26, v - 4.05, 5.3, 0.14, 1.3, "#f4f0e4", "SmoothPlastic", { lod = "near" })
		for k = 0, 15 do
			box(out, "PianoGap", "Block", u - 2.68 + k * 0.33, y + 3.335, v - 4.05, 0.03, 0.02, 1.3, "#8d8778", "SmoothPlastic", { lod = "fine" })
			if k % 7 ~= 2 and k % 7 ~= 6 then
				box(out, "PianoSharp", "Block", u - 2.52 + k * 0.33, y + 3.4, v - 3.8, 0.17, 0.16, 0.8, BLACK, "SmoothPlastic", { lod = "near" })
			end
		end
		box(out, "PianoDesk", "Block", u - 0.2, y + 4.9, v - 2.6, 3.4, 1.7, 0.16, BLACK, "SmoothPlastic", { lod = "near", rx = 0.2 })
		box(out, "PianoMusic", "Block", u - 0.2, y + 4.95, v - 2.78, 2.6, 1.4, 0.06, "#efe6d2", "SmoothPlastic", { lod = "near", rx = 0.2, text = "SIX WINTERS\nIN ORDER", tc = "#3a2a1a", ts = "none", font = "PermanentMarker", dressed = true })
		for _, l in { { -2.7, -2.8 }, { 2.4, -2.8 }, { -1.2, 3.6 } } do
			post(out, "PianoLeg", u + l[1], y, v + l[2], 2.7, 0.6, BLACK, "SmoothPlastic", { lod = "near" })
			post(out, "PianoCastor", u + l[1], y, v + l[2], 0.3, 0.8, GOLD, "Metal", { lod = "near" })
		end
		box(out, "PianoPedals", "Block", u - 0.2, y + 0.6, v - 2.6, 1.2, 1.2, 0.3, BLACK, "SmoothPlastic", { lod = "near" })
		for k = -1, 1 do
			box(out, "PianoPedal", "Block", u - 0.2 + k * 0.35, y + 0.2, v - 2.9, 0.2, 0.1, 0.6, GOLD, "Metal", { lod = "fine" })
		end
		box(out, "PianoFrost", "Ball", u + 1.4, y + 4, v - 2, 2.2, 0.16, 1.6, "#e6f2f8", "Snow", { lod = "fine", t = 0.15 })
		-- The stool, tufted, and the candle.
		box(out, "StoolTop", "Block", u - 0.2, y + 2, v - 6.4, 3, 0.7, 1.6, "#7a2430", "Fabric", { lod = "near" })
		box(out, "StoolRim", "Block", u - 0.2, y + 1.6, v - 6.4, 3.1, 0.3, 1.7, BLACK, "SmoothPlastic", { lod = "near" })
		for _, a in { -1.3, 1.3 } do
			for _, b in { -0.6, 0.6 } do
				box(out, "StoolLeg", "Block", u - 0.2 + a, y + 0.75, v - 6.4 + b, 0.24, 1.5, 0.24, BLACK, "SmoothPlastic", { lod = "near" })
			end
		end
		post(out, "CandleDish", u + 2.4, y + 4, v - 2.8, 0.12, 0.9, GOLD, "Metal", { lod = "near" })
		post(out, "Candle", u + 2.4, y + 4.1, v - 2.8, 0.9, 0.3, "#f3ead2", "SmoothPlastic", { lod = "near" })
		box(out, "CandleFlame", "Ball", u + 2.4, y + 5.2, v - 2.8, 0.22, 0.5, 0.22, "#ffb04a", "Neon", { lod = "near", light = { range = 18, brightness = 1.6, colour = "#ffc27a" } })
	end
	-- Augustin Vale's portrait beside the bandstand, the cup under his arm; the cellar door's frame.
	do
		local u, v = 24.5, LEN - 0.4
		box(out, "PortraitFrame", "Block", u, 12.4, v, 8.4, 10.6, 0.5, GOLD, "Metal", { lod = "near" })
		box(out, "PortraitBack", "Block", u, 12.4, v - 0.24, 7.2, 9.4, 0.2, "#2a3b44", "SmoothPlastic", { lod = "near" })
		box(out, "PortraitPeak", "Wedge", u + 1.6, 11.4, v - 0.36, 0.06, 5, 3.4, "#8fb3c7", "SmoothPlastic", { lod = "near", ry = HALF_PI })
		box(out, "PortraitPeak", "Wedge", u - 1.8, 10.9, v - 0.36, 0.06, 4, 3.4, "#7ba0b5", "SmoothPlastic", { lod = "near", ry = -HALF_PI })
		box(out, "PortraitCoat", "Ball", u, 9.4, v - 0.42, 5, 5, 0.24, "#3c2a1c", "SmoothPlastic", { lod = "near" })
		box(out, "PortraitScarf", "Ball", u, 11.7, v - 0.52, 2, 0.8, 0.2, "#e6dcc2", "SmoothPlastic", { lod = "near" })
		box(out, "PortraitFace", "Ball", u, 13.2, v - 0.5, 2.1, 2.7, 0.24, "#e0b896", "SmoothPlastic", { lod = "near" })
		box(out, "PortraitCap", "Ball", u, 14.2, v - 0.54, 2.4, 1.6, 0.24, "#5a3a24", "SmoothPlastic", { lod = "near" })
		for _, e in { -1, 1 } do
			box(out, "PortraitGoggle", "Ball", u + e * 0.5, 14.1, v - 0.68, 0.8, 0.7, 0.12, "#bcd6e2", "Glass", { lod = "near" })
			box(out, "PortraitEye", "Ball", u + e * 0.42, 13.3, v - 0.64, 0.2, 0.24, 0.06, BLACK, "SmoothPlastic", { lod = "near" })
		end
		box(out, "PortraitMoustache", "Ball", u, 12.6, v - 0.64, 1.1, 0.28, 0.08, "#4a2f1c", "SmoothPlastic", { lod = "near" })
		box(out, "PortraitCup", "Ball", u - 1.9, 9.5, v - 0.6, 1.3, 1.7, 0.2, "#ffd96e", "Metal", { lod = "near" })
		box(out, "PortraitCupFoot", "Block", u - 1.9, 8.4, v - 0.6, 0.9, 0.5, 0.2, "#ffd96e", "Metal", { lod = "near" })
		box(out, "PortraitPlate", "Block", u, 6.4, v - 0.3, 6, 1.1, 0.16, BRASS, "Metal", { lod = "near", text = "AUGUSTIN VALE", tc = "#2a1c10", ts = "none", font = "LuckiestGuy" })
	end
	do
		local u, v = -23, LEN - 0.3
		for _, e in { -1, 1 } do
			box(out, "CellarPost", "Block", u + e * 3.6, 4.8, v, 1, 9.6, 0.9, CREAM, "Marble", { lod = "near" })
		end
		box(out, "CellarHead", "Block", u, 10, v, 8.4, 1.2, 1, CREAM, "Marble", { lod = "near" })
		box(out, "CellarSign", "Block", u, 11.6, v, 6.4, 1.6, 0.3, WALNUT_D, "Wood", { lod = "near", text = "WINE CELLAR", tc = "#ffe2a0", font = "LuckiestGuy" })
		box(out, "CellarDark", "Block", u, 4.8, v + 0.1, 6.2, 9.6, 0.2, "#0c0b0a", "SmoothPlastic", { lod = "near" })
	end
	return out
end

-- ---- The cellar --------------------------------------------------------------------------------------

Wing.CELLAR_IN = { x = Caves.ROOMS.cellar.x, y = Caves.ROOMS.cellar.y + 3, z = Caves.ROOMS.cellar.z + 5, yaw = math.pi }
Wing.CELLAR_EXIT = Caves.at("cellar", 0, 3.4, 1.4)
Wing.CAGE = Caves.at("cellar", 0, 3.4, 33.4)

local BRICK, BRICK_D = "#7b5647", "#5e4238"

local function rack(out: Out, u: number, v: number, ry: number, seed: number)
	-- A wall rack of bottles lying down, five shelves of diamonds, dust and frost over all.
	local c, s = math.cos(ry), math.sin(ry)
	local function b(n: string, sh: string, a: number, y: number, q: number, w: number, h: number, d: number, col: string, m: string, extra: any?)
		local p = box(out, n, sh, u + a * c + q * s, y, v - a * s + q * c, w, h, d, col, m, extra)
		p.ry = ry + (p.ry or 0)
		p.lod = p.lod or "near"
	end
	for _, e in { -1, 1 } do
		b("RackSide", "Block", e * 3.4, 4, 0, 0.3, 8, 1.6, WALNUT_D, "Wood", { solid = true })
	end
	b("RackBack", "Block", 0, 4, 0.72, 6.6, 8, 0.12, "#2c1c12", "Wood")
	for k = 0, 5 do
		b("RackShelf", "Block", 0, 0.3 + k * 1.52, 0, 6.6, 0.18, 1.5, WALNUT, "Wood")
	end
	for r = 0, 4 do
		for k = 0, 6 do
			if hash(seed, r * 7 + k) < 0.82 then
				local col = ({ "#23432f", "#2f4f38", "#4a2320", "#3b3222" })[math.floor(hash(seed + 3, r * 7 + k) * 4) + 1]
				-- (Lying end on: the neck and its wax toward you.)
				b("WineBottle", "Cylinder", -2.7 + k * 0.9, 0.78 + r * 1.52, 0.1, 1, 0.66, 0.66, col, "Glass", { ry = HALF_PI, t = 0.05 })
				b("WineNeck", "Cylinder", -2.7 + k * 0.9, 0.78 + r * 1.52, -0.66, 0.6, 0.26, 0.26, col, "Glass", { ry = HALF_PI, lod = "fine" })
				b("WineWax", "Cylinder", -2.7 + k * 0.9, 0.78 + r * 1.52, -0.94, 0.14, 0.3, 0.3, "#8c2f2a", "SmoothPlastic", { ry = HALF_PI, lod = "fine" })
			end
		end
	end
	b("RackTop", "Block", 0, 8.1, 0, 7.2, 0.3, 1.9, WALNUT, "Wood")
	b("RackSnow", "Ball", 0.6, 8.3, 0, 4.6, 0.4, 1.4, SNOW, "Snow", { lod = "fine" })
end

local function barrel(out: Out, u: number, y: number, v: number, r: number, len: number, name: string?)
	-- Lying on its side, its end toward the room (-v).
	box(out, "Barrel", "Cylinder", u, y + r, v, len, r * 1.86, r * 1.86, "#7a4f2c", "WoodPlanks", { lod = "both", ry = HALF_PI, solid = true })
	box(out, "BarrelBelly", "Cylinder", u, y + r, v, len * 0.56, r * 2, r * 2, "#855932", "WoodPlanks", { lod = "near", ry = HALF_PI })
	for _, q in { -0.46, -0.24, 0.24, 0.46 } do
		box(out, "BarrelHoop", "Cylinder", u, y + r, v + q * len, 0.3, r * (if math.abs(q) > 0.3 then 1.93 else 2.07), r * (if math.abs(q) > 0.3 then 1.93 else 2.07), "#3a3532", "Metal", { lod = "near", ry = HALF_PI })
	end
	box(out, "BarrelHead", "Cylinder", u, y + r, v - len / 2 - 0.02, 0.06, r * 1.7, r * 1.7, "#946539", "WoodPlanks", { lod = "near", ry = HALF_PI })
	if name then
		box(out, "BarrelName", "Block", u, y + r + 0.3, v - len / 2 - 0.1, r * 1.3, r * 0.5, 0.06, "#946539", "Wood", { lod = "near", text = name, tc = "#2a170c", ts = "none", font = "LuckiestGuy", noFrame = true, dressed = true })
	end
	box(out, "BarrelTap", "Cylinder", u, y + r * 0.42, v - len / 2 - 0.35, 0.7, 0.26, 0.26, BRASS, "Metal", { lod = "near", ry = HALF_PI })
	box(out, "BarrelTapKey", "Block", u, y + r * 0.42 + 0.3, v - len / 2 - 0.5, 0.5, 0.3, 0.1, BRASS, "Metal", { lod = "fine" })
	for _, e in { -1, 1 } do
		box(out, "BarrelCradle", "Wedge", u + e * r * 0.75, y + 0.4, v, len * 0.8, 0.9, 0.9, WALNUT_D, "Wood", { lod = "near", ry = -e * HALF_PI })
	end
end

function Wing.cellar(): Out
	local out: Out = {}
	local H, L, T = 20, 36, 13
	box(out, "CellarFloor", "Block", 0, -1, L / 2, H * 2 + 4, 2, L + 8, "#5d5650", "Cobblestone", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "CellarWall", "Block", e * (H + 1), T / 2, L / 2, 2, T, L + 8, BRICK, "Brick", { lod = "both", solid = true })
	end
	box(out, "CellarWall", "Block", 0, T / 2, -1, H * 2, T, 2, BRICK, "Brick", { lod = "both", solid = true })
	-- (The back wall has the lift's shaft in it.)
	for _, e in { -1, 1 } do
		box(out, "CellarWall", "Block", e * 12, T / 2, L + 1, 16, T, 2, BRICK, "Brick", { lod = "both", solid = true })
	end
	box(out, "ShaftHead", "Block", 0, 11.4, L + 1, 8, 3.4, 2, BRICK_D, "Brick", { lod = "both", solid = true })
	box(out, "ShaftBack", "Block", 0, 6, L + 7.4, 9, 26, 1, "#2f3c46", "Slate", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "ShaftSide", "Block", e * 4.5, 6, L + 4.6, 1, 26, 5.4, "#3a4852", "Slate", { lod = "both", solid = true })
	end
	box(out, "ShaftGlow", "Block", 0, -0.02, L + 4.4, 7.6, 0.1, 5.2, "#4fb4e6", "Neon", { lod = "near", t = 0.2, light = { range = 18, brightness = 1.4, colour = "#7fdcff" } })
	-- A vaulted ceiling: brick ribs springing off piers.
	box(out, "CellarCeiling", "Block", 0, T + 1, L / 2, H * 2 + 4, 2, L + 8, BRICK_D, "Brick", { lod = "both", solid = true })
	for k = 0, 3 do
		local v = 2 + k * 10.7
		for _, e in { -1, 1 } do
			box(out, "Pier", "Block", e * (H - 0.8), 4, v, 1.8, 8, 2.2, BRICK_D, "Brick", { lod = "near", solid = true })
			box(out, "PierCap", "Block", e * (H - 0.9), 8.2, v, 2.2, 0.6, 2.6, "#8b8278", "Slate", { lod = "near" })
			Kit.span(out, "VaultRib", "Block", { e * (H - 0.8), 8.3, v }, { e * 11, 12, v }, 1.6, 1.2, BRICK_D, "Brick", { lod = "near" })
			Kit.span(out, "VaultRib", "Block", { e * 11.4, 11.8, v }, { 0, 13, v }, 1.6, 1, BRICK_D, "Brick", { lod = "near" })
		end
	end
	-- Racks down both sides, great barrels at the back, one stood on end as a table.
	for k = 0, 2 do
		rack(out, -(H - 1.2), 7.6 + k * 10.6, -HALF_PI, k * 3 + 1)
		rack(out, H - 1.2, 7.6 + k * 10.6, HALF_PI, k * 3 + 2)
	end
	barrel(out, -12.4, 0.3, L - 4.2, 2.8, 6.4, "1928")
	barrel(out, 12.4, 0.3, L - 4.2, 2.8, 6.4, "1931")
	post(out, "TableBarrel", 9.6, 0, 15, 3.6, 3, "#7a4f2c", "WoodPlanks", { lod = "near", solid = true })
	for _, h in { 0.3, 1.7, 3.1 } do
		post(out, "TableHoop", 9.6, h, 15, 0.24, 3.12, "#3a3532", "Metal", { lod = "near" })
	end
	Caves.lantern(out, 9.6, 3.6, 15, 1.2, false, { range = 26, brightness = 1.6, colour = "#ffc27a" })
	box(out, "TastingGlass", "Ball", 10.5, 4.1, 14.3, 0.5, 0.7, 0.5, "#8c2f3a", "Glass", { lod = "fine", t = 0.2 })
	post(out, "TastingStem", 10.5, 3.6, 14.3, 0.3, 0.1, "#e4f3fb", "Glass", { lod = "fine", t = 0.2 })
	Kit.crates(out, -9.4, 0, 14, 3, 5)
	Caves.lantern(out, -7, 0, L - 2.4, 1.2, false, { range = 22, brightness = 1.4, colour = "#ffc27a" })
	-- The stairs' foot and door you came by.
	for _, e in { -1, 1 } do
		box(out, "CellarDoorPost", "Block", e * 3.4, 4.8, 0.3, 1, 9.6, 0.8, WALNUT_D, "Wood", { lod = "near" })
	end
	box(out, "CellarDoorHead", "Block", 0, 9.8, 0.3, 7.8, 0.8, 0.9, WALNUT_D, "Wood", { lod = "near" })
	box(out, "CellarDoor", "Block", 0, 4.6, 0.15, 5.8, 9.2, 0.3, WALNUT, "WoodPlanks", { lod = "near" })
	for _, h in { 2, 7 } do
		box(out, "DoorStrap", "Block", 0, h, 0.36, 5.6, 0.5, 0.12, "#33383e", "Metal", { lod = "near" })
	end
	-- Frost creeping out of the shaft, icicles off its head.
	for k = 0, 5 do
		box(out, "ShaftFrost", "Ball", (hash(k, 3) - 0.5) * 12, 0, L - 3 + hash(k, 5) * 3, 4, 0.5, 3, SNOW, "Snow", { lod = "near", ry = k })
		Caves.spike(out, "ShaftIcicle", -3.2 + k * 1.28, 9.8, L - 0.3, 1 + 1.4 * hash(k, 7), 0.5, false, nil, "near")
	end
	box(out, "LiftSign", "Block", 0, 11.4, L - 0.15, 7, 1.6, 0.3, "#6e2323", "Wood", { lod = "near", text = "SERVICE LIFT", tc = "#ffe9b0", font = "LuckiestGuy" })
	-- (The cage waits in the shaft, its gate toward you: turned about.)
	local cage: Out = {}
	Caves.cage(cage, 0, 0, 0)
	for _, p in cage do
		if p.n == "CageRope" then
			p.w, p.y = 8, 12.4
		end
		p.u, p.v = -p.u, L + 4.3 - p.v
		p.ry = (p.ry or 0) + math.pi
		table.insert(out, p)
	end
	return out
end

return Wing
