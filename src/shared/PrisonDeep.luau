--!strict
-- The hidden places under Blackgull (shared/Prison has the rules), each a hollow of its own far under
-- the island, stepped into behind a fade: client/PrisonDeep builds one as you go in and clears it once
-- you've gone. A room is a frame { x, y, z }, z running from the way in to the way out; its pieces are
-- in shared/IslandKit's shape (u = x, v = z).
--
--   walls     the gap between the cell block's walls: three climbs of ledges and pipes, a plug of
--             rubble over each, dug out under the foghorn
--   lockdown  the long corridor off the control room: four gates on timers, barriers between them
--   horn      the foghorn's stairs, up to its deck
--   garage    Vane's garage under the coal store, where the six parts go on
-- Plain arithmetic, for the tests and previews too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Gull = shared("Blackgull")
local Kit = shared("PrisonKit")
local Prison = shared("Prison")
local Rooms = shared("PrisonRooms")
local Fit = shared("PrisonFittings")

local Deep = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod, span, hash = Kit.box, Kit.post, Kit.rod, Kit.span, Kit.hash
local HALF_PI = math.pi / 2
local IRON, STEEL, CREAM = Kit.IRON, Kit.STEEL, Kit.CREAM
local BRICKS = { "#7d6558", "#8b7061", "#6f5a4e", "#94786a" }
local WOOD, WOOD_D = "#8a6440", "#5f452e"

-- The plan pinned over the bench: the car from the side, its measure and its name, middle (u, y).
local PLAN_BODY = {
	{ -5.4, -0.9 }, { -5.5, 0.1 }, { -4.9, 0.75 }, { -3.2, 0.95 }, { -1.5, 2.15 }, { 0.9, 2.2 }, { 2.7, 1.05 },
	{ 4.9, 0.55 }, { 5.5, -0.1 }, { 5.4, -0.9 },
}
local function carPlan(out: Out, u: number, y: number, v: number)
	local function line(a: { number }, b: { number }, thick: number)
		span(out, "PlanLine", "Block", { u + a[1], y + a[2], v }, { u + b[1], y + b[2], v }, thick, 0.05, "#dfeffc", "SmoothPlastic", { lod = "near" })
	end
	local lift = 0.75
	for i = 2, #PLAN_BODY do
		local a, b = PLAN_BODY[i - 1], PLAN_BODY[i]
		line({ a[1], a[2] + lift }, { b[1], b[2] + lift }, 0.14)
	end
	-- The sills between its wheels, the side window and the door.
	for _, q in { { -5.4, -4.5 }, { -2.3, 2.3 }, { 4.5, 5.4 } } do
		line({ q[1], -0.9 + lift }, { q[2], -0.9 + lift }, 0.14)
	end
	line({ -2.6, 1 + lift }, { 2.2, 1 + lift }, 0.1)
	line({ -0.4, 2.1 + lift }, { -0.4, -0.8 + lift }, 0.1)
	for _, s in { -1, 1 } do
		for k = 0, 11 do
			local a, b = k / 12 * math.pi * 2, (k + 1) / 12 * math.pi * 2
			line({ s * 3.4 + math.cos(a) * 0.95, -0.9 + lift + math.sin(a) * 0.95 }, { s * 3.4 + math.cos(b) * 0.95, -0.9 + lift + math.sin(b) * 0.95 }, 0.12)
		end
		box(out, "PlanHub", "Block", u + s * 3.4, y - 0.9 + lift, v, 0.4, 0.4, 0.05, "#dfeffc", "SmoothPlastic", { lod = "near", rz = math.pi / 4 })
	end
	box(out, "PlanName", "Block", u, y - 2.75, v, 9, 1.4, 0.05, "#2a5a86", "SmoothPlastic", { lod = "near", t = 1, ry = math.pi, text = "CONTRABAND", tc = "#dfeffc", ts = "none", pad = 0.04, noFrame = true, dressed = true })
end

export type Room = { x: number, y: number, z: number, half: number, z0: number, z1: number, low: number, high: number }
Deep.ROOMS = {
	walls = { x = Gull.X - 160, y = -320, z = Gull.Z - 60, half = 30, z0 = -14, z1 = 26, low = -10, high = 140 },
	lockdown = { x = Gull.X, y = -200, z = Gull.Z - 180, half = 34, z0 = -30, z1 = 420, low = -10, high = 40 },
	horn = { x = Gull.X - 160, y = -320, z = Gull.Z + 120, half = 16, z0 = -16, z1 = 16, low = -10, high = 112 },
	garage = { x = Gull.X + 160, y = -200, z = Gull.Z - 60, half = 60, z0 = -10, z1 = 110, low = -10, high = 50 },
} :: { [string]: Room }

function Deep.where(x: number, y: number, z: number): string?
	if y > -60 then
		return nil
	end
	for id, r in Deep.ROOMS do
		if math.abs(x - r.x) <= r.half and z >= r.z + r.z0 and z <= r.z + r.z1 and y >= r.y + r.low and y <= r.y + r.high then
			return id
		end
	end
	return nil
end
-- Whether the way from a to b (both in a box's own frame, `half` its half size) goes through it, or
-- within `near` of it.
function Deep.between(half: any, a: any, b: any, near: number): boolean
	local from, to = 0, 1
	for _, k in { "X", "Y", "Z" } do
		local h, p, d = half[k] + near, a[k], b[k] - a[k]
		if math.abs(d) < 1e-6 then
			if math.abs(p) > h then
				return false
			end
		else
			local s, e = (-h - p) / d, (h - p) / d
			if s > e then
				s, e = e, s
			end
			from, to = math.max(from, s), math.min(to, e)
			if from > to then
				return false
			end
		end
	end
	-- (Not what they stand on or touch: it's between only if it's met before their end of it.)
	return from < 0.8
end
function Deep.at(id: string, u: number, y: number, v: number): { x: number, y: number, z: number }
	local r = Deep.ROOMS[id]
	return { x = r.x + u, y = r.y + y, z = r.z + v }
end
-- Where you stand on the way in, and the way out (a prompt), of each.
Deep.IN = { walls = { u = -14, y = 0, v = 6 }, lockdown = { u = 0, y = 0, v = -20 }, garage = { u = -30, y = 0, v = 4 }, horn = { u = 0, y = 0, v = 9 } } :: { [string]: { u: number, y: number, v: number } }

-- ---- Between the walls ----------------------------------------------------------------------------------------

Deep.LIFT = 38 -- floor to floor of the three climbs
Deep.HALF, Deep.DEEP = 19, 12 -- half its width; how deep the gap is
-- The hole in each climb's ceiling (its middle, along u); the ledges up to it: { u, y, how wide, kind }.
-- (Every jump, at a walk, has 3 studs or more of ledge to go from without a bumped head or a miss:
-- tests/prison.)
Deep.CLIMBS = {
	{ hole = 13, ledges = { { -3, 5.4, 8, "beam" }, { 7, 10.3, 8, "brick" }, { -5, 15.3, 7, "pipe" }, { -13, 20.5, 8, "brick" }, { -1.5, 24.7, 7, "beam" }, { 10, 29, 12, "beam" } } },
	{ hole = -13, ledges = { { 3, 4.5, 7, "pipe" }, { -8, 9.7, 8, "beam" }, { -14.5, 14.9, 6, "brick" }, { -3, 19.1, 7, "pipe" }, { 5.5, 23.4, 8, "brick" }, { -5.5, 27, 6, "beam" }, { -11, 29, 10, "beam" } } },
	{ hole = 12, ledges = { { -2.5, 5.1, 6, "brick" }, { 8, 10, 6, "pipe" }, { 13.5, 14, 6, "beam" }, { 3, 18.7, 6, "brick" }, { -4.5, 23.2, 6, "pipe" }, { 5.5, 27, 6, "beam" }, { 11, 29, 10, "beam" } } },
} :: { { hole: number, ledges: { { any } } } }
Deep.HOLE = 7 -- how wide the holes are
Deep.TOP = Deep.LIFT * 3
Deep.WALLS_OUT = { u = -12, y = Deep.TOP, v = 6 }
-- What Vane saw through the vents: { u, y, which wall (1 the far one), what }.
Deep.VENTS = { { -10, 6, 1, "canteen" }, { 9, 44 + 4, 1, "library" }, { -9, 76 + 8, 1, "office" } } :: { { any } }

-- Which climb feet at height y are on (1 to 3; 4 the top).
function Deep.climb(y: number): number
	return math.clamp(math.floor((y + 1.5) / Deep.LIFT) + 1, 1, 4)
end

local function vista(out: Out, kind: string, u: number, y: number, v: number)
	-- A little lit scene behind a vent, 9 wide, 6 high, 7 deep, going away from the gap (+v).
	box(out, "VistaBack", "Block", u, y, v + 7, 10.9, 8, 0.4, if kind == "office" then "#a8894f" else "#8fa395", "Concrete")
	box(out, "VistaFloor", "Block", u, y - 3.4, v + 3.6, 11, 0.4, 7, "#6d7374", "Concrete")
	box(out, "VistaTop", "Block", u, y + 3.4, v + 3.6, 11, 0.4, 7, "#5b5f58", "Concrete")
	for _, s in { -1, 1 } do
		box(out, "VistaSide", "Block", u + s * 5.4, y, v + 3.6, 0.4, 7, 7, "#7e8f83", "Concrete")
	end
	box(out, "VistaLamp", "Block", u, y + 2.9, v + 3.6, 2.4, 0.4, 1.2, "#ffe2a8", "Neon", { light = { colour = "#ffd79a", range = 18, brightness = 1.4 } })
	if kind == "canteen" then
		box(out, "VistaTable", "Block", u, y - 1.4, v + 4.4, 8, 0.3, 2.2, WOOD, "Wood")
		for _, s in { -1, 1 } do
			box(out, "VistaLeg", "Block", u + s * 3.4, y - 2.4, v + 4.4, 0.3, 1.8, 1.8, IRON, "Metal")
			box(out, "VistaTray", "Block", u + s * 2, y - 1.15, v + 4.4, 2, 0.14, 1.4, "#b9c4cb", "Metal")
			box(out, "VistaLoaf", "Egg", u + s * 2.3, y - 0.8, v + 4.4, 1, 0.6, 0.7, "#c98a4a", "SmoothPlastic")
			post(out, "VistaMug", u + s * 1.4, y - 1.1, v + 4.5, 0.6, 0.5, "#e8e4d6", "Metal")
		end
	elseif kind == "library" then
		for k = 0, 2 do
			box(out, "VistaShelf", "Block", u, y - 2 + k * 1.9, v + 6, 9.4, 0.24, 1.4, WOOD, "Wood")
			for q = 0, 10 do
				local h = 1 + hash(k * 11 + q, 3) * 0.5
				box(out, "VistaBook", "Block", u - 4.2 + q * 0.82, y - 1.9 + k * 1.9 + h / 2, v + 6, 0.6, h, 1, ({ "#a8432f", "#3f6f8f", "#4f8a5a", "#c9a24a", "#6d4f7a" })[(k + q) % 5 + 1], "Fabric")
			end
		end
	else
		box(out, "VistaDesk", "Block", u, y - 1.3, v + 4.2, 6.4, 0.4, 2.4, WOOD_D, "Wood")
		box(out, "VistaDeskFront", "Block", u, y - 2.4, v + 3.4, 6, 1.9, 0.3, WOOD, "Wood")
		box(out, "VistaRadio", "Block", u - 1.8, y - 0.4, v + 4.4, 1.8, 1.3, 0.8, "#a8432f", "SmoothPlastic")
		box(out, "VistaRadioDial", "Block", u - 1.5, y - 0.2, v + 3.96, 0.9, 0.4, 0.06, "#ffe2a0", "Neon")
		post(out, "VistaMug", u + 0.4, y - 1.1, v + 4, 0.7, 0.6, "#e8e4d6", "Metal")
		-- Hargreave's cap on its hook.
		box(out, "VistaCap", "Egg", u + 2.6, y + 1.2, v + 6.5, 1.9, 0.9, 1.4, "#26313d", "Fabric")
		box(out, "VistaPeak", "Block", u + 2.6, y + 0.9, v + 5.9, 1.4, 0.14, 0.7, "#17130f", "SmoothPlastic")
	end
end

function Deep.wallsPieces(): Out
	local out: Out = {}
	local H, D = Deep.HALF, Deep.DEEP
	local high = Deep.TOP + 18
	-- The two long walls, coursed, and the ends.
	for _, v in { -1, D + 1 } do
		-- (The far wall is left open where a vent looks through.)
		local far = v > 0
		local cuts = {}
		for _, q in Deep.VENTS do
			if far then
				table.insert(cuts, q)
			end
		end
		table.sort(cuts, function(a, b)
			return a[2] < b[2]
		end)
		local from = -4
		for _, q in cuts do
			local y0, y1 = q[2] - 1.6, q[2] + 1.6
			box(out, "GapWall", "Block", 0, (from + y0) / 2, v, H * 2 + 4, y0 - from, 2, BRICKS[1], "Brick", { solid = true })
			box(out, "GapWall", "Block", (-H - 2 + q[1] - 2.6) / 2, q[2], v, q[1] - 2.6 + H + 2, 3.2, 2, BRICKS[1], "Brick", { solid = true })
			box(out, "GapWall", "Block", (H + 2 + q[1] + 2.6) / 2, q[2], v, H + 2 - q[1] - 2.6, 3.2, 2, BRICKS[1], "Brick", { solid = true })
			from = y1
		end
		box(out, "GapWall", "Block", 0, (from + high) / 2, v, H * 2 + 4, high - from, 2, BRICKS[1], "Brick", { solid = true })
		local inner = if far then D - 0.05 else 0.05
		for k = 1, 150 do
			local u, y = (hash(k, if far then 71 else 72) - 0.5) * (H * 2 - 4), hash(k, 73) * high
			local clear = true
			for _, q in cuts do
				if math.abs(u - q[1]) < 5 and math.abs(y - q[2]) < 3 then
					clear = false
				end
			end
			if clear then
				box(out, "OldBrick", "Block", u, y, inner, 2.4, 1.1, 0.24 + hash(k, 74) * 0.3, BRICKS[k % 4 + 1], "Concrete", { lod = "fine" })
			end
		end
	end
	for _, s in { -1, 1 } do
		box(out, "GapEnd", "Block", s * (H + 1), high / 2 - 2, D / 2, 2, high + 4, D + 4, BRICKS[3], "Brick", { solid = true })
		-- Old pipes up the ends.
		for k = 0, 1 do
			post(out, "GapPipe", s * (H - 0.9), 0, 2.4 + k * 2.2, high - 2, 1.2 - k * 0.3, if k == 0 then "#8a4a38" else STEEL, "Metal")
			for y = 6, high - 6, 13 do
				box(out, "PipeClamp", "Block", s * (H - 0.8), y + k * 3, 2.4 + k * 2.2, 1.8, 0.5, 1.7, IRON, "Metal", { lod = "fine" })
			end
		end
	end
	box(out, "GapFloor", "Block", 0, -1, D / 2, H * 2, 2, D, "#5d564e", "Concrete", { solid = true })
	box(out, "GapTop", "Block", 0, high + 1, D / 2, H * 2 + 4, 2, D + 4, "#3a3632", "Concrete", { solid = true })
	for k = 0, 16 do
		box(out, "GapRubble", "Block", (hash(k, 81) - 0.5) * 34, 0.3, 1 + hash(k, 82) * (D - 2), 1 + hash(k, 83) * 1.4, 0.8, 1.2, BRICKS[k % 4 + 1], "Concrete", { lod = "fine", ry = hash(k, 84) * 3 })
	end
	for i, C in Deep.CLIMBS do
		local y0 = (i - 1) * Deep.LIFT
		-- The floor over this climb, with its hole.
		local top = y0 + Deep.LIFT
		local a, b = C.hole - Deep.HOLE / 2, C.hole + Deep.HOLE / 2
		box(out, "GapSlab", "Block", (-H + a) / 2, top - 1.5, D / 2, a + H, 3, D, "#5d564e", "Concrete", { solid = true })
		box(out, "GapSlab", "Block", (H + b) / 2, top - 1.5, D / 2, H - b, 3, D, "#5d564e", "Concrete", { solid = true })
		box(out, "GapSlab", "Block", C.hole, top - 1.5, 1.25, Deep.HOLE, 3, 2.5, "#5d564e", "Concrete", { solid = true })
		box(out, "GapSlab", "Block", C.hole, top - 1.5, D - 1.25, Deep.HOLE, 3, 2.5, "#5d564e", "Concrete", { solid = true })
		for _, q in { a, b } do
			box(out, "HoleBeam", "Block", q, top - 3.4, D / 2, 0.8, 0.8, D, WOOD_D, "Wood", { lod = "near" })
		end
		-- A ladder up through it from the last ledge, against the near side of the hole.
		local L = C.ledges[#C.ledges]
		local foot = y0 + L[2]
		box(out, "GapLadder", "Truss", C.hole, (foot + top + 0.5) / 2, 3.5, 2, top + 0.5 - foot, 2, STEEL, "Metal", { solid = true, t = 1 })
		for _, s in { -1, 1 } do
			box(out, "LadderSide", "Block", C.hole + s * 1.1, (foot + top + 3) / 2, 3.5, 0.35, top + 3 - foot, 0.5, STEEL, "Metal")
		end
		for y = foot + 1, top + 2, 1.5 do
			rod(out, "LadderRung", { C.hole - 1.1, y, 3.5 }, { C.hole + 1.1, y, 3.5 }, 0.32, STEEL, "Metal")
		end
		for k, l in C.ledges do
			local u, y, w = l[1], y0 + l[2], l[3]
			if l[4] == "beam" then
				-- Two floor joists with a board over them.
				box(out, "Ledge", "Block", u, y - 0.35, D / 2, w, 0.7, 7, WOOD, "WoodPlanks", { solid = true })
				for _, s in { -1, 1 } do
					box(out, "Joist", "Block", u + s * (w / 2 - 0.8), y - 1.3, D / 2, 1, 1.2, D, WOOD_D, "Wood")
				end
			elseif l[4] == "brick" then
				-- A shelf of brick stepping out of the wall.
				box(out, "Ledge", "Block", u, y - 0.7, D - 3.5, w, 1.4, 7, BRICKS[2], "Brick", { solid = true })
				box(out, "LedgeStep", "Block", u, y - 1.9, D - 2.4, w - 1.2, 1.1, 4.8, BRICKS[3], "Brick")
				box(out, "LedgeStep", "Block", u, y - 2.9, D - 1.4, w - 2.4, 1, 2.8, BRICKS[1], "Brick")
			else
				-- Three fat pipes side by side, lagged.
				for q = 0, 2 do
					box(out, "LedgePipe", "Cylinder", u, y - 0.8, 3.4 + q * 2.1, w, 1.9, 1.9, if q == 1 then "#c9c3b0" else "#8a4a38", if q == 1 then "Fabric" else "Metal")
					for _, s in { -1, 1 } do
						box(out, "PipeFlange", "Cylinder", u + s * (w / 2 - 0.5), y - 0.8, 3.4 + q * 2.1, 0.5, 2.3, 2.3, IRON, "Metal")
					end
				end
				box(out, "Ledge", "Block", u, y - 0.4, 5.5, w, 0.8, 6.4, IRON, "Metal", { solid = true, t = 1 })
			end
			if k % 2 == 1 then
				-- (A caged bulb by every other one, on a cable: they flicker before the horn.)
				box(out, "GapBulb", "Ball", u + w / 2 - 1, y + 6, 0.7, 1, 1, 1, "#ffd79a", "Neon", { tag = "bulb", light = { colour = "#ffcf8a", range = 24, brightness = 1.3 } })
				box(out, "BulbBase", "Block", u + w / 2 - 1, y + 6.9, 0.5, 0.8, 0.8, 0.9, IRON, "Metal")
				box(out, "BulbCable", "Block", u + w / 2 - 1, y + 9.5, 0.2, 0.18, 5, 0.18, "#1d2530", "SmoothPlastic")
			end
			-- Vane's chalk arrows to the next.
			local n = C.ledges[k + 1]
			if n then
				local s = if n[1] > u then 1 else -1
				for q, r in { 0.7, -0.7 } do
					box(out, "ChalkArrow", "Block", u + s * 1.6, y + 3.4 + (if q == 1 then 0.42 else -0.42), D - 0.36, 1.5, 0.26, 0.1, CREAM, "SmoothPlastic", { rz = -s * r, lod = "near" })
				end
			end
		end
		if i < 3 then
			box(out, "GapBulb", "Ball", 0, top + 9, 0.7, 1, 1, 1, "#ffd79a", "Neon", { tag = "bulb", light = { colour = "#ffcf8a", range = 26, brightness = 1.3 } })
		end
	end
	-- The vents and what's through them.
	for _, q in Deep.VENTS do
		vista(out, q[4], q[1], q[2], D + 2)
		for k = -3, 3 do
			box(out, "VentBar", "Block", q[1] + k * 0.72, q[2], D + 0.2, 0.16, 3.2, 0.2, STEEL, "Metal")
		end
		for _, s in { -1, 1 } do
			box(out, "VentFrame", "Block", q[1], q[2] + s * 1.7, D + 0.1, 5.8, 0.4, 0.5, IRON, "Metal")
			box(out, "VentFrame", "Block", q[1] + s * 2.7, q[2], D + 0.1, 0.4, 3.8, 0.5, IRON, "Metal")
		end
	end
	-- The top: Vane's camp, his spoons, and the grating into the plate shop.
	local t = Deep.TOP
	box(out, "CampBlanket", "Block", 2, t + 0.12, 8, 7, 0.24, 4, "#7d8a94", "Fabric")
	box(out, "CampPillow", "Egg", 4.6, t + 0.6, 8, 1.6, 0.8, 2.6, "#ddd8c6", "Fabric")
	post(out, "CampCandle", -1.6, t, 9.6, 1, 0.6, CREAM, "SmoothPlastic")
	box(out, "CampFlame", "Egg", -1.6, t + 1.4, 9.6, 0.4, 0.8, 0.4, "#ffb347", "Neon", { light = { colour = "#ffb347", range = 20, brightness = 1.6 } })
	for k = 0, 8 do
		-- (Worn-down digging spoons, one after another along the wall.)
		box(out, "SpoonHandle", "Block", -5 + k * 1.1, t + 4 - k * 0.1, D - 0.3, 0.22, 2.2 - k * 0.12, 0.14, STEEL, "Metal")
		box(out, "SpoonBowl", "Egg", -5 + k * 1.1, t + 2.6 + k * 0.04, D - 0.35, 0.8, 1.1 - k * 0.07, 0.24, STEEL, "Metal")
	end
	local note = box(out, "CampWords", "Block", 0, t + 7.6, D - 0.42, 20, 2.4, 0.1, BRICKS[1], "Concrete", { t = 1, text = "NINE SPOONS. FOUR YEARS.", tc = CREAM, ts = "none", noFrame = true, dressed = true })
	note.ry = 0
	local G = Deep.WALLS_OUT
	box(out, "GratingGlow", "Block", G.u, t + 5, 0.1, 6, 8, 0.2, "#ffd08a", "Neon", { t = 0.2, light = { colour = "#ffd08a", range = 18, brightness = 1.4 } })
	for k = -3, 3 do
		box(out, "GratingBar", "Block", G.u + k * 0.9, t + 5, 0.4, 0.3, 8, 0.3, IRON, "Metal")
	end
	for _, s in { -1, 1 } do
		box(out, "GratingFrame", "Block", G.u, t + 5 + s * 4.1, 0.4, 7, 0.6, 0.6, IRON, "Metal")
		box(out, "GratingFrame", "Block", G.u + s * 3.3, t + 5, 0.4, 0.6, 8.6, 0.6, IRON, "Metal")
	end
	return out
end
-- The rubble plugging hole i, about the hole's middle at the slab: `left` of the DIG.swings still to go.
function Deep.plug(i: number, left: number): Out
	local out: Out = {}
	local n = math.ceil(18 * left / Prison.DIG.swings)
	for k = 1, n do
		box(out, "Rubble", "Block", (hash(k + i * 40, 91) - 0.5) * 5.4, -1.6 + (hash(k + i * 40, 92) - 0.5) * 2, (hash(k + i * 40, 93) - 0.5) * 5.6, 2 + hash(k, 94), 1.5, 2 + hash(k, 95), BRICKS[k % 4 + 1], "Brick", { ry = hash(k, 96) * 3, rz = (hash(k, 97) - 0.5) * 0.7 })
	end
	if left > 0 then
		box(out, "RubbleBlock", "Block", 0, -1.5, 0, Deep.HOLE, 2.6, Deep.HOLE, BRICKS[1], "Brick", { t = 1, solid = true })
	end
	return out
end

-- ---- Lockdown -----------------------------------------------------------------------------------------------------

Deep.CORRIDOR = 13 -- half its width
Deep.CEILING = 20
-- A player's corridor: where each gate stands (v), each barrier { v, the side that's open }, and its end.
function Deep.corridor(userId: number): { gates: { number }, bars: { { v: number, open: number } }, finish: number }
	local gates, bars = {}, {}
	local v = 10
	for i, rows in Prison.lockdown(userId) do
		for _, open in rows do
			table.insert(bars, { v = v + Prison.LOCK_CELL / 2, open = open })
			v += Prison.LOCK_CELL
		end
		gates[i] = v
	end
	return { gates = gates, bars = bars, finish = v + 14 }
end
Deep.LEVER = { u = 7, y = 0, v = -4 }
Deep.DIALS = { u = -7.4, y = 0, v = -4 }

function Deep.lockPieces(userId: number): Out
	local out: Out = {}
	local C = Deep.corridor(userId)
	local W, H = Deep.CORRIDOR, Deep.CEILING
	local z0, z1 = -28, C.finish + 16
	local mid, long = (z0 + z1) / 2, z1 - z0
	box(out, "LockFloor", "Block", 0, -1, mid, W * 2 + 2, 2, long, "#6f7678", "Concrete", { solid = true })
	box(out, "LockCeiling", "Block", 0, H + 1, mid, W * 2 + 2, 2, long, "#565f66", "Concrete", { solid = true })
	for _, s in { -1, 1 } do
		box(out, "LockWall", "Block", s * (W + 1), H / 2, mid, 2, H, long, "#cfc8b2", "Concrete", { solid = true })
		box(out, "LockWallLow", "Block", s * (W - 0.05), 2.9, mid, 0.2, 5.8, long, "#5d7a6b", "Concrete")
		box(out, "LockWallLine", "Block", s * (W - 0.1), 5.9, mid, 0.24, 0.3, long, "#3f574c", "SmoothPlastic")
		box(out, "LockPipe", "Block", s * (W - 1), H - 1.6, mid, 0.9, 0.9, long, if s < 0 then "#8a4a38" else STEEL, "Metal")
	end
	for _, v in { z0 - 1, z1 + 1 } do
		box(out, "LockEnd", "Block", 0, H / 2, v, W * 2 + 4, H, 2, "#cfc8b2", "Concrete", { solid = true })
	end
	for k = 0, math.floor(long / 24) do
		local v = z0 + 12 + k * 24
		if v < z1 - 2 then
			box(out, "LockLamp", "Block", 0, H - 0.4, v, 6, 0.5, 1.6, "#ffe2a8", "Neon", { tag = "lamp", light = { colour = "#ffd79a", range = 34, brightness = 1.1 } })
			box(out, "LampCage", "Block", 0, H - 0.2, v, 6.6, 0.6, 2.2, IRON, "Metal")
			box(out, "LockRib", "Block", 0, H - 0.5, v + 12, W * 2, 1, 1.4, "#454d54", "Metal")
		end
	end
	-- Down both walls, all of it flat against them: shut doors with a hatch and a number, a red lamp over
	-- each, vents between.
	for k = 0, math.floor(long / 24) - 1 do
		local v = z0 + 24 + k * 24
		local s = if k % 2 == 0 then -1 else 1
		local clear = v < z1 - 8
		for _, g in C.gates do
			if math.abs(v - g) < 7 then
				clear = false
			end
		end
		if clear then
			box(out, "SideDoorFrame", "Block", s * (W - 0.2), 5.2, v, 0.4, 10.6, 7.6, "#3d5663", "Metal")
			box(out, "SideDoor", "Block", s * (W - 0.34), 5, v, 0.4, 9.8, 6.4, "#6b7f8a", "Metal")
			box(out, "SideDoorHatch", "Block", s * (W - 0.58), 7.4, v, 0.14, 1.2, 2.4, "#1b262e", "SmoothPlastic")
			box(out, "SideDoorShelf", "Block", s * (W - 0.66), 6.6, v, 0.3, 0.2, 2.8, STEEL, "Metal")
			for _, h in { 1.6, 8.8 } do
				box(out, "SideDoorBand", "Block", s * (W - 0.58), h, v, 0.12, 0.6, 6.2, "#54666f", "Metal")
			end
			box(out, "SideDoorBolt", "Block", s * (W - 0.66), 4.6, v + 2.3, 0.3, 0.5, 1.6, "#d9b23a", "Metal")
			local plate = box(out, "SideDoorNumber", "Block", s * (W - 0.12), 11.7, v, 3, 1.5, 0.2, "#39434d", "Metal", { text = `L{k + 1}`, tc = CREAM, ts = "none", pad = 0.1, noFrame = true, dressed = true })
			plate.ry = s * HALF_PI
			box(out, "SideDoorLamp", "Ball", s * (W - 0.3), 13.4, v, 0.9, 0.9, 0.9, "#ff5a4a", "Neon")
			box(out, "WallVentRim", "Block", -s * (W - 0.1), 10, v, 0.24, 3, 5, "#6b7f8a", "Metal")
			for q = 0, 3 do
				box(out, "WallVentSlat", "Block", -s * (W - 0.24), 9.05 + q * 0.64, v, 0.12, 0.3, 4.4, IRON, "Metal")
			end
		end
	end
	-- The barriers: upturned tables, lockers and mattresses across all but one side.
	for i, b in C.bars do
		local w = W * 2 - 8.6
		local u = -b.open * (W - w / 2)
		local kind = i % 3
		box(out, "BarrierBlock", "Block", u, 6, b.v, w, 12, 2.4, IRON, "Metal", { t = 1, solid = true })
		if kind == 0 then
			for k = 0, 3 do
				local a = u - w / 2 + w * (k + 0.5) / 4
				local list = Rooms.locker()
				Kit.place(out, list, a, b.v, if k % 2 == 0 then math.pi else 0)
			end
		elseif kind == 1 then
			for k = 0, 1 do
				local a = u - w / 4 + k * w / 2
				box(out, "TipTable", "Block", a, 3.4, b.v, w / 2 - 0.4, 6.6, 0.5, WOOD, "WoodPlanks", { rz = (k - 0.5) * 0.05 })
				for _, s in { -1, 1 } do
					for _, h in { 1.4, 5.4 } do
						rod(out, "TipLeg", { a + s * (w / 4 - 1.2), h, b.v }, { a + s * (w / 4 - 1.2), h, b.v + 3 }, 0.5, IRON, "Metal")
					end
				end
			end
		else
			for k = 0, 4 do
				box(out, "StackMattress", "Block", u + (hash(i * 7 + k, 5) - 0.5) * 0.8, 0.7 + k * 1.35, b.v, w - 0.6, 1.25, 3.6, if k % 2 == 0 then "#b9b5a4" else "#8d9aa2", "Fabric", { ry = (hash(i * 7 + k, 6) - 0.5) * 0.06 })
			end
		end
		-- (An arrow of paint on the floor through the gap.)
		for _, s in { -1, 1 } do
			box(out, "FloorArrow", "Block", b.open * (W - 4.3) + s * 0.9, 0.06, b.v - 5, 0.6, 0.12, 3, "#d9b23a", "SmoothPlastic", { ry = -s * 0.7 })
		end
	end
	-- Each gate's frame, its number and its clock.
	for i, v in C.gates do
		for _, s in { -1, 1 } do
			box(out, "GateFrame", "Block", s * (W - 0.9), H / 2, v, 1.8, H, 2.4, "#3d5663", "Metal", { solid = true })
			for k = 0, 5 do
				box(out, "GateHazard", "Block", s * (W - 1.85), 1.6 + k * 2.4, v - 1.1, 0.2, 1.2, 0.5, "#d9b23a", "Metal", { rx = 0.5 })
			end
		end
		box(out, "GateHead", "Block", 0, H - 2.6, v, W * 2, 5.2, 2.6, "#3d5663", "Metal", { solid = true })
		local sign = box(out, "GateSign", "Block", 0, H - 2.6, v - 1.4, 8, 3.4, 0.2, "#39434d", "Metal", { text = `GATE {i}`, tc = CREAM, ts = "none", pad = 0.1 })
		sign.ry = 0
	end
	-- The start: a line on the floor, the lever, and the four dials.
	box(out, "StartLine", "Block", 0, 0.07, 2, W * 2, 0.14, 1.52, "#e8e4d6", "SmoothPlastic")
	for k = 0, 12 do
		box(out, "StartCheck", "Block", -12 + k * 2, 0.1, 2 + (k % 2 - 0.5) * 0.7, 1, 0.14, 0.7, "#1d2530", "SmoothPlastic")
	end
	local L = Deep.LEVER
	box(out, "LeverPost", "Block", L.u, 1.6, L.v, 2.4, 3.2, 2.4, "#3f5866", "Metal", { solid = true })
	box(out, "LeverPlate", "Block", L.u, 3.3, L.v, 3, 0.3, 3, "#d9b23a", "DiamondPlate")
	local D = Deep.DIALS
	box(out, "DialDesk", "Block", D.u, 1.8, D.v, 10, 3.6, 3.4, "#3f5866", "Metal", { solid = true })
	local face = box(out, "DialFace", "Block", D.u, 5, D.v + 0.9, 9.88, 3.6, 0.5, "#4d6a78", "Metal")
	face.rx = 0.2
	for i = 1, 4 do
		local u = D.u + 6 - i * 2.4
		box(out, "DialRim", "Cylinder", u, 5, D.v + 0.5, 0.3, 2.1, 2.1, IRON, "Metal", { ry = HALF_PI })
		box(out, "DialPlate", "Cylinder", u, 5, D.v + 0.4, 0.3, 1.8, 1.8, CREAM, "SmoothPlastic", { ry = HALF_PI })
		box(out, "DialNeedle", "Block", u, 5.3, D.v + 0.22, 0.14, 0.8, 0.08, "#c43f3a", "SmoothPlastic", { rz = i * 0.6 })
	end
	local big = box(out, "LockWords", "Block", 0, 13, z0 + 0.2, 22, 4, 0.2, "#39434d", "Metal", { text = "LOCKDOWN", tc = "#ff8a6a", ts = "none", pad = 0.1 })
	big.ry = math.pi
	-- The far end: the last door, and "WORKSHOP" chalked over it.
	local e = C.finish + 15.7
	box(out, "LastDoor", "Block", 0, 6, e, 9, 12, 0.6, "#5d4632", "WoodPlanks")
	for _, h in { 2, 10 } do
		box(out, "LastDoorBand", "Block", 0, h, e - 0.4, 9, 0.9, 0.2, IRON, "Metal")
	end
	box(out, "LastDoorRing", "Cylinder", 3, 6, e - 0.6, 0.3, 1.2, 1.2, "#d9b23a", "Metal", { ry = HALF_PI })
	box(out, "LastLamp", "Ball", 0, 14.4, e - 0.8, 1.4, 1.4, 1.4, "#57d16b", "Neon", { light = { colour = "#8ff0a8", range = 24, brightness = 1.4 } })
	return out
end
-- One of the four gates' shutters, about its middle at the floor (shut; it lifts 15).
function Deep.lockGate(): Out
	local out: Out = {}
	for k = 0, 8 do
		box(out, "LockRibbon", "Block", 0, 0.9 + k * 1.66, 0, Deep.CORRIDOR * 2 - 3.4, 1.56, 1, if k % 2 == 0 then "#8f3f38" else "#a04a40", "Metal", { solid = true })
	end
	box(out, "LockStripe", "Block", 0, 5, -0.56, Deep.CORRIDOR * 2 - 4, 1.6, 0.14, "#d9b23a", "Metal")
	return out
end

-- ---- The foghorn's stairs ------------------------------------------------------------------------------------------

Deep.HORN_TOP = 90
Deep.HORN_DOOR = { u = 0, y = 0, v = 11 } -- the way back out
Deep.HORN_STASH = { u = -7, y = 90, v = 1 }
Deep.HORN_OUT = { u = 6, y = 90, v = 6 } -- the door to the deck
function Deep.hornPieces(): Out
	local out: Out = {}
	local R, top = 13, Deep.HORN_TOP
	local high = top + 16
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		local s, c = math.sin(a), math.cos(a)
		box(out, "HornWall", "Block", s * (R + 0.9), high / 2, c * (R + 0.9), 5.6, high, 1.8, "#d9d5c8", "Concrete", { solid = true, ry = a })
		for h = 0, 6 do
			-- (Red bands, as outside.)
			box(out, "HornBand", "Block", s * (R - 0.05), 6 + h * 14, c * (R - 0.05), 5.2, 5.06, 0.2, "#b8434a", "Concrete", { ry = a })
		end
	end
	post(out, "HornFloor", 0, -1, 0, 1, 27, "#6d757a", "Slate", { solid = true })
	post(out, "HornCeiling", 0, high, 0, 1, 29, "#36424f", "Metal", { solid = true })
	post(out, "HornCore", 0, 0, 0, top + 0.4, 5, "#c9a24a", "Metal", { solid = true })
	for y = 4, top - 4, 8 do
		post(out, "CoreRing", 0, y, 0, 0.8, 5.6, "#a07f34", "Metal")
	end
	-- The stairs, round and round (a tread each 0.75 studs up).
	local rise, turn = 0.75, 0.27
	local n = math.floor(top / rise) - 1
	local first = math.pi * 0.35
	for k = 0, n do
		local a = first + k * turn
		local y = (k + 1) * rise
		local s, c = math.sin(a), math.cos(a)
		box(out, "HornStep", "Block", s * 7.7, y - 0.35, c * 7.7, 3.6, 0.7, 10.4, IRON, "DiamondPlate", { solid = true, ry = a })
		box(out, "StepEdge", "Block", s * 7.7 - c * 1.6, y + 0.03, c * 7.7 + s * 1.6, 0.46, 0.12, 10.5, "#d9b23a", "Metal", { ry = a, lod = "near" })
		if k % 3 == 0 then
			local b = a + turn * 3
			post(out, "HornPost", s * 12.4, y, c * 12.4, 4, 0.3, STEEL, "Metal")
			rod(out, "HornRail", { s * 12.4, y + 4, c * 12.4 }, { math.sin(b) * 12.4, y + 4 + rise * 3, math.cos(b) * 12.4 }, 0.36, STEEL, "Metal")
		end
		if k % 14 == 7 then
			box(out, "HornLamp", "Ball", s * 12.2, y + 7, c * 12.2, 1.2, 1.2, 1.2, "#ffd79a", "Neon", { light = { colour = "#ffcf8a", range = 26, brightness = 1.3 } })
			box(out, "HornLampBase", "Block", s * 12.7, y + 7, c * 12.7, 1.6, 1.6, 0.6, IRON, "Metal", { ry = a })
		end
	end
	-- The landing at the top: three quarters of a round, open where the last flight comes up.
	local last = first + n * turn
	for k = 1, 16 do
		local a = last + 0.2 + (k - 0.5) * 0.27
		box(out, "HornLanding", "Block", math.sin(a) * 7.4, top - 0.4, math.cos(a) * 7.4, 3.9, 0.8, 11, IRON, "DiamondPlate", { solid = true, ry = a })
	end
	-- The horn's works up there: a brass boiler on the core, a wheel, a gauge.
	post(out, "HornBoiler", 0, top + 0.2, 0, 8, 4.6, "#c9a24a", "Metal", { solid = true })
	box(out, "HornBoilerTop", "Egg", 0, top + 8.2, 0, 4.6, 2.4, 4.6, "#c9a24a", "Metal")
	rod(out, "HornPipe", { 0, top + 9, 0 }, { 0, high, 0 }, 1.8, "#b8923f", "Metal")
	for k = 0, 2 do
		post(out, "BoilerBand", 0, top + 1 + k * 3, 0, 0.5, 4.9, "#a07f34", "Metal")
	end
	local O = Deep.HORN_OUT
	local a = math.atan2(O.u, O.v)
	local s, c = math.sin(a), math.cos(a)
	box(out, "DeckDoor", "Block", s * (R - 0.3), top + 4.6, c * (R - 0.3), 4.6, 9, 0.5, "#2e4a6b", "WoodPlanks", { ry = a })
	box(out, "DeckDoorGlass", "Cylinder", s * (R - 0.7), top + 6.4, c * (R - 0.7), 0.2, 2, 2, "#cfe6f0", "Neon", { ry = a + HALF_PI })
	box(out, "FootDoor", "Block", 0, 4.6, R - 0.3, 5, 9, 0.5, "#2e4a6b", "WoodPlanks")
	for _, h in { 2, 7 } do
		box(out, "FootDoorStrap", "Block", 0, h, R - 0.65, 4.8, 0.7, 0.2, IRON, "Metal")
	end
	return out
end

-- ---- Vane's garage ------------------------------------------------------------------------------------------------

Deep.CAR = { u = 0, y = 0.8, v = 58, yaw = 0 } -- the car's middle on its lift; it faces out (+v)
Deep.GARAGE_DOOR = { u = 0, y = 0, v = 100 }
-- The six parts on their stands, in the order they were won: { u, v, yaw }.
Deep.STANDS = { { -34, 34 }, { -34, 52 }, { -34, 70 }, { 34, 34 }, { 34, 52 }, { 34, 70 } } :: { { number } }

function Deep.garagePieces(): Out
	local out: Out = {}
	local W, H, Z = 46, 26, 104
	box(out, "GarageFloor", "Block", 0, -1, Z / 2 - 2, W * 2, 2, Z + 4, "#6a6862", "Concrete", { solid = true })
	for _, s in { -1, 1 } do
		box(out, "GarageWall", "Block", s * (W + 1), H / 2, Z / 2 - 2, 2, H, Z + 4, BRICKS[1], "Brick", { solid = true })
		for k = 0, 6 do
			box(out, "GaragePier", "Block", s * (W - 0.8), H / 2, 4 + k * 16, 1.6, H, 2.6, BRICKS[3], "Brick")
		end
	end
	for _, v in { -5, Z + 1 } do
		box(out, "GarageEnd", "Block", 0, H / 2, v, W * 2 + 4, H, 2, BRICKS[1], "Brick", { solid = true })
	end
	box(out, "GarageRoof", "Block", 0, H + 1, Z / 2 - 2, W * 2 + 4, 2, Z + 4, "#4a4038", "WoodPlanks", { solid = true })
	for k = 0, 6 do
		box(out, "GarageBeam", "Block", 0, H - 0.8, 4 + k * 16, W * 2, 1.6, 1.4, WOOD_D, "Wood")
	end
	-- Lamps on chains over the car.
	for _, u in { -14, 14 } do
		for _, v in { 44, 72 } do
			rod(out, "LampChain", { u, H - 1, v }, { u, 17, v }, 0.2, IRON, "Metal")
			post(out, "GarageShade", u, 16, v, 1.2, 5, "#2f4a40", "Metal")
			box(out, "GarageBulb", "Ball", u, 15.9, v, 1.8, 1.8, 1.8, "#ffe2a8", "Neon", { light = { colour = "#ffd79a", range = 44, brightness = 0.4 } })
		end
	end
	-- The platform the car stands on: a low round of checker plate, hazard striped.
	post(out, "CarPlinth", 0, 0, 58, 0.8, 30, "#4d6a78", "DiamondPlate", { solid = true })
	for k = 0, 23 do
		local a, b = k / 24 * math.pi * 2, (k + 0.5) / 24 * math.pi * 2
		span(out, "PlinthStripe", "Block", { math.cos(a) * 14.4, 0.84, 58 + math.sin(a) * 14.4 }, { math.cos(b) * 14.4, 0.84, 58 + math.sin(b) * 14.4 }, 0.9, 0.12, "#d9b23a", "SmoothPlastic")
	end
	-- The big doors to the coal ramp.
	for _, s in { -1, 1 } do
		box(out, "RampDoor", "Block", s * 9, 8, Z - 0.4, 17.6, 16, 0.8, "#5d4632", "WoodPlanks")
		for _, h in { 2.4, 13.6 } do
			box(out, "RampDoorBand", "Block", s * 9, h, Z - 0.9, 17, 1, 0.3, IRON, "Metal")
		end
		span(out, "RampDoorBrace", "Block", { s * 1.4, 3, Z - 0.95 }, { s * 16.6, 13, Z - 0.95 }, 0.3, 1, WOOD, "Wood")
	end
	box(out, "RampLintel", "Block", 0, 17, Z - 0.8, 40, 2, 2, WOOD_D, "Wood")
	-- Vane's bench along the way in: tools on a board, a vice, tins, his plan pinned up.
	box(out, "BenchTop", "Block", 8, 3.6, 0, 44, 0.7, 6, WOOD, "WoodPlanks", { solid = true })
	for k = 0, 4 do
		box(out, "BenchLeg", "Block", -12 + k * 10, 1.6, 0, 0.9, 3.4, 5, WOOD_D, "Wood")
	end
	box(out, "ToolBoard", "Block", 6, 10, -3.7, 30, 9, 0.4, "#6d7f6a", "Wood")
	for k = 0, 9 do
		local u = -7 + k * 2.9
		if k % 3 == 0 then
			box(out, "Spanner", "Block", u, 9.8, -3.4, 0.5, 3.4 + (k % 2), 0.2, STEEL, "Metal")
			box(out, "SpannerJaw", "Cylinder", u, 11.8 + (k % 2) / 2, -3.4, 0.24, 1.2, 1.2, STEEL, "Metal", { ry = HALF_PI })
		elseif k % 3 == 1 then
			box(out, "HammerShaft", "Block", u, 9.6, -3.4, 0.36, 3.4, 0.3, WOOD, "Wood")
			box(out, "HammerHead", "Block", u, 11.4, -3.3, 1.9, 0.9, 0.7, IRON, "Metal")
		else
			box(out, "SawBlade", "Wedge", u, 9.8, -3.4, 0.12, 3.4, 1.5, STEEL, "Metal", { ry = HALF_PI })
			box(out, "SawGrip", "Block", u, 7.8, -3.3, 1.3, 1, 0.5, "#c43f3a", "Wood")
		end
	end
	box(out, "Vice", "Block", 24, 4.8, 1.6, 2, 1.7, 2.4, "#3a6c8a", "Metal")
	rod(out, "ViceBar", { 22.6, 4.4, 3 }, { 25.4, 4.4, 3 }, 0.24, STEEL, "Metal")
	for k = 0, 4 do
		post(out, "PaintTin", -11 + k * 2, 3.95, -1.6 + (k % 2), 1.6, 1.4, ({ "#e8e4d6", "#1d2530", "#c43f3a", "#d9b23a", "#3f8fd0" })[k + 1], "Metal")
	end
	local plan = box(out, "CarPlan", "Block", -20, 10, -3.8, 14, 8, 0.2, "#2a5a86", "SmoothPlastic")
	plan.ry = math.pi
	carPlan(out, -20, 10, -3.68)
	-- The six stands, a crate each with a cloth on it.
	for i, q in Deep.STANDS do
		box(out, "PartStand", "Block", q[1], 1.8, q[2], 8, 3.6, 8, WOOD, "WoodPlanks", { solid = true })
		for _, s in { -1, 1 } do
			box(out, "StandRail", "Block", q[1], 1.8, q[2] + s * 3.8, 8.3, 3.8, 0.6, WOOD_D, "Wood")
		end
		box(out, "StandCloth", "Block", q[1], 3.7, q[2], 7.2, 0.2, 7.2, "#8a3a36", "Fabric")
		local name = box(out, "StandName", "Block", q[1] - (if q[1] < 0 then -4.3 else 4.3), 1.8, q[2], 6.6, 1.9, 0.2, "#39434d", "Metal", { text = string.upper(Prison.STAGES[i].partName), tc = CREAM, ts = "none", pad = 0.08, noFrame = true, dressed = true })
		name.ry = if q[1] < 0 then -HALF_PI else HALF_PI
	end
	-- The ladder up to the coal store.
	for _, q in { -1, 1 } do
		box(out, "GarageLadder", "Block", -30 + q * 1.3, H / 2, -3.2, 0.5, H, 0.5, WOOD, "Wood")
	end
	for k = 0, 12 do
		box(out, "GarageRung", "Block", -30, 1.4 + k * 2, -3.1, 2.6, 0.4, 0.5, WOOD, "Wood")
	end
	-- Tyres, oil drums, a bed in the corner: he lived here.
	for k = 0, 3 do
		Fit.tyre(out, 38 + (hash(k, 3) - 0.5) * 0.6, 0.8 + k * 1.5, 90 + (hash(k, 4) - 0.5) * 0.6, 5, 1.45)
	end
	Fit.tyre(out, 41.6, 2.4, 84, 4.8, 1.4, 0.25)
	for _, q in { { 30, 92, "#3a6c8a" }, { 33, 96, "#8a4a38" } } do
		post(out, "GarageDrum", q[1], 0, q[2], 4, 2.8, q[3], "Metal", { solid = true })
		for _, h in { 0.1, 1.3, 2.6, 3.8 } do
			post(out, "DrumRib", q[1], h, q[2], 0.22, 2.98, IRON, "Metal")
		end
	end
	-- His walls: shelves of tins and boxes between the piers, plates he pressed, a tool chest, and by the
	-- bed a rug, a crate with a lamp on it and the island drawn out in chalk.
	for _, s in { -1, 1 } do
		for _, h in { 5, 8.6 } do
			box(out, "WallShelf", "Block", s * (W - 1.4), h, 28, 2.6, 0.4, 11, WOOD, "Wood")
			for _, q in { -4.4, 4.4 } do
				box(out, "ShelfBracket", "Block", s * (W - 1), h - 0.8, 28 + q, 1.6, 1.2, 0.3, IRON, "Metal")
			end
			for k = 0, 5 do
				local v = 23.6 + k * 1.75
				if hash(k + h * 3, 21 + s) > 0.45 then
					local tall = 1.3 + hash(k, 22 + s) * 0.7
					post(out, "ShelfTin", s * (W - 1.4), h + 0.2, v, tall, 1.3, ({ "#c43f3a", "#d9b23a", "#3f8fd0", "#5f9a6a", "#c4b793" })[(k + math.floor(h)) % 5 + 1], "Metal")
					post(out, "ShelfTinLid", s * (W - 1.4), h + 0.2 + tall, v, 0.14, 1.44, STEEL, "Metal")
				else
					box(out, "ShelfBox", "Block", s * (W - 1.4), h + 0.9, v, 1.8, 1.4, 1.5, if k % 2 == 0 then "#8a6440" else "#7a5a3a", "WoodPlanks", { ry = (hash(k, 23) - 0.5) * 0.3 })
				end
			end
		end
	end
	for i, q in { { -1, 44, "FREE 1" }, { -1, 60, "GULL 7" }, { -1, 76, "SEA U" }, { 1, 44, "BG 313" }, { 1, 60, "GO GO GO" }, { 1, 76, "VANE 1" } } do
		local s = q[1] :: number
		for k = 0, 1 do
			local dark = (i + k) % 3 == 0
			local text = if k == 0 then q[3] :: string else ({ "HI MOM", "FOG 40", "TIDE 3", "HORN 22", "BG 1021", "WAVE 9" })[i]
			local p = box(out, "WallPlate", "Block", s * (W - 0.14), 14.6 - k * 3.6, (q[2] :: number), 6.6, 3, 0.2, if dark then "#d9b23a" else "#ddd6c2", "Metal", { text = text, tc = "#1d2530", ts = "none", pad = 0.12, noFrame = true, dressed = true })
			p.ry = s * HALF_PI
		end
	end
	do
		local list: Out = {}
		box(list, "ToolChest", "Block", 0, 2.7, 0, 6, 4.4, 3, "#b23a34", "Metal", { solid = true })
		box(list, "ToolChestTop", "Block", 0, 5, 0, 6.2, 0.3, 3.2, IRON, "Metal")
		for k = 0, 3 do
			box(list, "ChestDrawer", "Block", 0, 1.1 + k * 1.04, 1.54, 5.5, 0.9, 0.12, "#c4463f", "Metal")
			box(list, "ChestPull", "Block", 0, 1.3 + k * 1.04, 1.66, 4.6, 0.16, 0.16, STEEL, "Metal")
		end
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(list, "ChestCastor", "Cylinder", a * 2.4, 0.3, b * 1.1, 0.3, 0.6, 0.6, "#1f2326", "SmoothPlastic")
			end
		end
		rod(list, "ChestSpanner", { -2, 5.26, 0.3 }, { 0.6, 5.26, -0.5 }, 0.2, STEEL, "Metal")
		post(list, "ChestCan", 2, 5.15, 0, 1.4, 0.9, "#d9b23a", "Metal")
		Kit.place(out, list, W - 2.8, 5, -HALF_PI)
	end
	box(out, "BedRug", "Block", -31.6, 0.06, 91, 6.4, 0.12, 9, "#6b3f3a", "Fabric")
	box(out, "BedRugInner", "Block", -31.6, 0.09, 91, 5.4, 0.12, 8, "#c9a24a", "Fabric")
	box(out, "BedRugInner", "Block", -31.6, 0.12, 91, 5, 0.12, 7.6, "#6b3f3a", "Fabric")
	box(out, "BedCrate", "Block", -39.4, 1.4, 83.4, 3, 2.8, 3, WOOD, "WoodPlanks", { solid = true })
	post(out, "BedLampFoot", -39.4, 2.8, 83.4, 0.24, 1.3, "#c9a24a", "Metal")
	post(out, "BedLampStem", -39.4, 3, 83.4, 1.5, 0.2, "#c9a24a", "Metal")
	post(out, "BedLampShade", -39.4, 4.3, 83.4, 1.3, 1.8, "#d9a35a", "Fabric", { light = { colour = "#ffc98a", range = 14, brightness = 0.6 } })
	box(out, "BedBlanket", "Block", -38, 2.12, 90, 5.2, 0.24, 6.6, "#8a7a5c", "Fabric")
	box(out, "CampBed", "Block", -38, 1.8, 92, 5, 0.5, 11, "#6d7f6a", "Fabric", { solid = true })
	box(out, "CampBedPillow", "Egg", -38, 2.5, 96, 3.4, 1, 2, "#ddd8c6", "Fabric")
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "CampBedLeg", "Block", -38 + a * 2.2, 0.8, 92 + b * 4.8, 0.4, 1.6, 0.4, STEEL, "Metal")
		end
	end
	return out
end
-- The bare car on the platform, about the platform's top, its nose to +v; and where each part goes on
-- it: { u, y, v, turn, how big }.
Deep.FITS = {
	headlights = { 0, 0.6, 7.4, 0, 1 },
	grille = { 0, 0.8, 8.2, 0, 0.8 },
	seats = { 0, 1.1, -0.6, 0, 1 },
	exhaust = { 0, 0.4, -7, HALF_PI, 0.8 },
	panels = { 0, 0, 0, 0, 1 },
	engine = { 0, 1.2, 4.6, 0, 0.8 },
} :: { [string]: { number } }
-- The panels come apart on the way over: a door each side and 313 across the tail. Each one's
-- { u, y, v, turn, tip } on the car.
Deep.PANELS = {
	{ 2.95, 2.9, -0.9, math.pi + HALF_PI, 0 },
	{ -2.95, 2.9, -0.9, HALF_PI, 0 },
	{ 0, 3.2, -4.7, 0, 1 },
} :: { { number } }
function Deep.chassis(): Out
	local out: Out = {}
	for _, s in { -1, 1 } do
		box(out, "ChassisRail", "Block", s * 2.6, 1.1, 0, 0.7, 0.7, 15, "#4b5863", "Metal")
		for _, v in { -5, 5 } do
			box(out, "ChassisTyre", "Cylinder", s * 4, 1.6, v, 1.5, 3.2, 3.2, "#202427", "SmoothPlastic")
			box(out, "ChassisRim", "Cylinder", s * 4.1, 1.6, v, 1.5, 2, 2, "#ece8dc", "Metal")
			box(out, "ChassisHub", "Ball", s * 4.85, 1.6, v, 0.5, 0.7, 0.7, "#c9a24a", "Metal")
		end
		rod(out, "ChassisHoop", { s * 2.6, 1.2, -2.4 }, { s * 2, 5.4, -2 }, 0.4, STEEL, "Metal")
		rod(out, "ChassisHoop", { s * 2.6, 1.2, 2.4 }, { s * 2, 5.4, 0.6 }, 0.4, STEEL, "Metal")
		rod(out, "ChassisHoop", { s * 2, 5.4, -2 }, { s * 2, 5.4, 0.6 }, 0.4, STEEL, "Metal")
	end
	for _, v in { -7, -3, 1, 5, 7 } do
		box(out, "ChassisCross", "Block", 0, 1.1, v, 5.4, 0.5, 0.6, "#4b5863", "Metal")
	end
	for _, v in { -5, 5 } do
		rod(out, "ChassisAxle", { -4, 1.6, v }, { 4, 1.6, v }, 0.45, STEEL, "Metal")
	end
	rod(out, "ChassisHoop", { -2, 5.4, -2 }, { 2, 5.4, -2 }, 0.4, STEEL, "Metal")
	rod(out, "ChassisHoop", { -2, 5.4, 0.6 }, { 2, 5.4, 0.6 }, 0.4, STEEL, "Metal")
	rod(out, "ChassisColumn", { -1.7, 1.6, 2.4 }, { -1.7, 3.4, 1.2 }, 0.3, STEEL, "Metal")
	box(out, "ChassisWheel", "Cylinder", -1.7, 3.5, 1.1, 0.24, 1.9, 1.9, "#202427", "SmoothPlastic", { ry = HALF_PI, rz = 0.4 })
	return out
end
-- One of the six parts as it lies on its stand, about the stand's top (the car's own shapes, simply).
function Deep.part(id: string): Out
	local out: Out = {}
	local BLACK, WHITE = "#22262b", "#ece8dc"
	if id == "headlights" then
		for _, s in { -1, 1 } do
			box(out, "PartLamp", "Cylinder", s * 1.7, 1.6, 0, 1.6, 2.6, 2.6, STEEL, "Metal", { ry = HALF_PI })
			box(out, "PartLampGlass", "Cylinder", s * 1.7, 1.6, 0.8, 0.3, 2.2, 2.2, "#fff1c8", "Neon", { ry = HALF_PI })
			for k = -1, 1 do
				box(out, "PartLampBar", "Block", s * 1.7 + k * 0.6, 1.6, 1, 0.16, 2.2, 0.16, IRON, "Metal")
			end
			box(out, "PartLampFoot", "Block", s * 1.7, 0.2, 0, 1.4, 0.4, 1.4, IRON, "Metal")
		end
	elseif id == "grille" then
		for _, h in { 0.4, 2.8 } do
			box(out, "PartGrilleRail", "Block", 0, h, 0, 6, 0.6, 0.6, STEEL, "Metal")
		end
		for k = 0, 8 do
			box(out, "PartGrilleBar", "Block", -2.8 + k * 0.7, 1.6, 0, 0.3, 2.6, 0.3, STEEL, "Metal")
		end
	elseif id == "seats" then
		for _, s in { -1, 1 } do
			box(out, "PartSeat", "Block", s * 1.7, 0.7, 0.3, 2.6, 1, 2.6, WHITE, "Leather")
			local back = box(out, "PartSeatBack", "Block", s * 1.7, 2.4, -1, 2.6, 3, 0.8, WHITE, "Leather")
			back.rx = -0.15
			for k = 0, 2 do
				box(out, "PartSeatStripe", "Block", s * 1.7, 1.5 + k * 0.8, -0.58, 2.64, 0.34, 0.12, BLACK, "Leather", { rx = -0.15 })
			end
		end
	elseif id == "exhaust" then
		for k = 0, 3 do
			rod(out, "PartPipe", { -2.8, 0.8 + (k % 2) * 1.1, -1 + k * 0.7 }, { 1.4, 0.8 + (k % 2) * 1.1, -0.6 + k * 0.4 }, 0.6, STEEL, "Metal")
		end
		rod(out, "PartSilencer", { 1.2, 1.3, 0 }, { 3.2, 1.3, 0 }, 1.9, "#c9a24a", "Metal")
	elseif id == "panels" then
		for k, t in { "BG 1021", "HI MOM", "313" } do
			local p = box(out, "PartPanel", "Block", (k - 2) * 0.5, 1.8, -1.4 + k * 0.8, 5.4 - k * 0.5, 3, 0.2, if k == 2 then BLACK else WHITE, "Metal", { text = t, tc = if k == 2 then WHITE else BLACK, ts = "none", pad = 0.14, noFrame = true, dressed = true })
			p.ry = math.pi
			p.rx = 0.2
		end
	else
		box(out, "PartEngine", "Block", 0, 1.5, 0, 3.6, 2.4, 3, "#8f9aa6", "Metal")
		for _, s in { -1, 1 } do
			local h = box(out, "PartHead", "Block", s * 1.5, 3, 0, 1.6, 1.4, 3.2, "#c43f3a", "Metal")
			h.rz = -s * 0.5
			for k = -1, 1 do
				rod(out, "PartHeader", { s * 2.2, 2.4, k * 0.9 }, { s * 2.8, 1, k * 0.9 }, 0.4, "#c9a24a", "Metal")
			end
		end
		post(out, "PartIntake", 0, 3.2, 0, 1.2, 1.7, STEEL, "Metal")
		box(out, "PartPulley", "Cylinder", 0, 1.4, 1.7, 0.4, 1.8, 1.8, IRON, "Metal", { ry = HALF_PI })
	end
	return out
end

Deep.PIECES = { walls = Deep.wallsPieces, horn = Deep.hornPieces, garage = Deep.garagePieces } :: { [string]: () -> Out }

return Deep
