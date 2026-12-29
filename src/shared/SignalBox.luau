--!strict
-- Line Zero's signal box (the Citywide Mystery's fourth clue, shared/LineZero): an old two-storey
-- box beside the highway just outside Velora, dark since 1978. A brick base with boarded windows, a
-- timber cabin on top glazed along the front, a slate roof with a chimney, wooden steps up one end.
-- In front a last stretch of rusty rail runs up to its buffers, and a semaphore signal stands with
-- its arm at danger. Upstairs: five coloured levers in their frame with the track board over them, a
-- stove, a desk, a clock stopped at midnight. The track board's lamps, the lit windows and the
-- lever frame's prompt are each player's own: client/LineZero draws them at the places given here.
--
-- Pieces in shared/FarmProps' form (u along the box, its steps at +u; -v its front, to the
-- highway), y = 0 the ground's highest point under it. Drawn by client/Farmland.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local SignalBox = {}

export type Piece = { [string]: any }

-- Where it stands, in the city's frame: open ground between the suburb street and the city, on the
-- left as the highway comes in. tests/linezero checks the ground and what's near.
SignalBox.AT = { u = -70, v = 9296 }

local L, W = 20, 12 -- outside, along u and v
SignalBox.L, SignalBox.W = L, W
SignalBox.FLOOR = 8.4 -- the cabin floor's top
local F = SignalBox.FLOOR
local SILL, HEAD, H = 2.7, 6.9, 8.4 -- the windows and the eaves, over the floor
local RISE = 3.9 -- the roof's, eaves to ridge
local T = 0.5
SignalBox.SILL, SignalBox.HEAD = SILL, HEAD

local BRICK, BRICK_DARK, STONE = "#8f4a35", "#743a2a", "#b9b2a2"
local CREAM, GREEN, GREEN_DARK = "#e6dcc0", "#2f6f4c", "#24573b"
local SLATE, SLATE_DARK = "#4b535c", "#3c434b"
local WOOD, WOOD_DARK, GREY_WOOD = "#7a5636", "#5b3f28", "#8c8272"
local IRON, RUST, BRASS = "#33393b", "#8a4b2a", "#c9a227"
local GLASS = "#9fc0c4"
local HALF_PI = math.pi / 2

-- The front windows: middles along u, and how wide.
SignalBox.WINDOWS = { -7.6, -3.8, 0, 3.8, 7.6 }
SignalBox.PANE = 3.3
-- The levers' frame, against the back wall under the track board: its middle (where the prompt is).
SignalBox.LEVERS = { u = -1, v = 3.6, gap = 1.7 }
-- The track board's face, on the back wall over them, to the room.
SignalBox.BOARD = { u = -1, y = F + 5.75, v = W / 2 - T - 0.34, w = 10.6, h = 3.3 }

-- The lamp by the door and the signal's lens, for client/LineZero to light.
SignalBox.DOOR_LAMP = -0.2
SignalBox.LENS = { u = -15.1, y = 16.2, v = -W / 2 - 5.62 }

local where: { x: number, y: number, z: number, yaw: number }? = nil
-- Where it stands in the world.
function SignalBox.site(): { x: number, y: number, z: number, yaw: number }
	if where then
		return where
	end
	local Metro, MetroEdge = shared("Metro"), shared("MetroEdge")
	local A = SignalBox.AT
	local x, z = Metro.toWorld(A.u, A.v)
	-- (Its front, -v, to the highway: toward the city frame's +u.)
	local fx, fz = Metro.toWorld(A.u + 1, A.v)
	local yaw = math.atan2(x - fx, z - fz)
	local c, s = math.cos(yaw), math.sin(yaw)
	local top = -math.huge
	for u = -L / 2, L / 2 + 5, 5 do
		for v = -W / 2, W / 2, 3 do
			top = math.max(top, MetroEdge.sample(x + u * c + v * s, z - u * s + v * c).h)
		end
	end
	local got = { x = x, y = top, z = z, yaw = yaw }
	where = got
	return got
end

local function hash(a: number, b: number): number
	local h = math.sin(a * 91.3 + b * 47.9) * 24634.6345
	return h - math.floor(h)
end

-- season: Catalog.SEASON (snow in winter). ground(u, v): the land's height there against y = 0 (0
-- or under), so what stands on it does.
function SignalBox.pieces(season: string?, ground: ((u: number, v: number) -> number)?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	local function add(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
		local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = "near" }
		if o then
			for k, x in o do
				p[k] = x
			end
		end
		table.insert(out, p)
	end
	local function g(u: number, v: number): number
		return if ground then math.min(0, ground(u, v)) else 0
	end
	local hl, hw = L / 2, W / 2
	local eaves = F + H
	local half = hw + 1.1 -- the roof's reach each side
	local tilt = math.atan2(RISE, half)
	local slope = math.sqrt(half * half + RISE * RISE)

	-- From far off: brick, cabin, roof.
	add("BoxBase", "Block", 0, F / 2 - 1, 0, L, F + 2, W, BRICK, { lod = "mid", m = "Brick", solid = true })
	add("BoxCabin", "Block", 0, F + H / 2, 0, L, H, W, CREAM, { lod = "mid", solid = true })
	add("BoxGlass", "Block", 0, F + (SILL + HEAD) / 2, 0, L - 1, HEAD - SILL, W + 0.1, "#2f3a40", { lod = "mid" })
	for _, s in { -1, 1 } do
		add("BoxRoof", "Block", 0, eaves + RISE / 2, s * half / 2, L + 2, 0.4, slope, if winter then "#eef2f5" else SLATE, { lod = "mid", rx = s * tilt })
	end

	-- ---- The brick base ----------------------------------------------------------------------------
	add("Plinth", "Block", 0, -0.7, 0, L + 0.8, 3, W + 0.8, STONE, { m = "Concrete", solid = true, shadow = true })
	add("BaseWall", "Block", 0, F / 2 + 0.1, 0, L, F - 1, W, BRICK, { m = "Brick", solid = true, shadow = true })
	for _, u in { -hl, hl } do
		for _, v in { -hw, hw } do
			-- Corner piers, a shade darker, a stone cap on each.
			add("Pier", "Block", u, F / 2 + 0.1, v, 1.3, F - 1, 1.3, BRICK_DARK, { m = "Brick" })
			add("PierCap", "Block", u, F - 0.48, v, 1.6, 0.3, 1.6, STONE, { m = "Concrete" })
		end
	end
	-- (Three windows along the front, boarded up; one at the back.)
	for _, w in { { -6, -1 }, { 0, -1 }, { 6, -1 }, { 3, 1 } } do
		local u, side = w[1], w[2]
		local at = side * (hw + 0.02)
		add("LowSill", "Block", u, 1.95, side * (hw + 0.18), 3.6, 0.3, 0.6, STONE, { m = "Concrete" })
		add("LowLintel", "Block", u, 6.05, side * (hw + 0.06), 3.8, 0.55, 0.3, STONE, { m = "Concrete" })
		add("LowDark", "Block", u, 4, at, 3, 3.7, 0.12, "#1c1f21", {})
		for k = 0, 4 do
			add("LowBoard", "Block", u, 2.45 + k * 0.76, side * (hw + 0.14), 3.4, 0.6, 0.12, if k % 2 == 0 then GREY_WOOD else "#7b7263", { m = "WoodPlanks", rz = (hash(u, k) - 0.5) * 0.09 })
			for _, e in { -1.4, 1.4 } do
				add("Nail", "Ball", u + e, 2.45 + k * 0.76, side * (hw + 0.21), 0.1, 0.1, 0.1, IRON, { lod = "fine" })
			end
		end
	end
	-- The band between the storeys and the name board across it.
	add("Band", "Block", 0, F - 0.36, 0, L + 0.5, 0.5, W + 0.5, GREEN_DARK, { m = "WoodPlanks", solid = true })
	add("NameRim", "Block", 0, F + 1.3, -hw - 0.2, 10.4, 1.7, 0.16, GREEN_DARK, { m = "SmoothPlastic" })
	add("NameBoard", "Block", 0, F + 1.3, -hw - 0.3, 10, 1.36, 0.1, "#f3ead2", { text = "LINE ZERO", font = "Oswald", tc = "#24573b", ts = "none", pad = 0.06, px = 50 })

	-- ---- The cabin -----------------------------------------------------------------------------------
	add("CabinFloor", "Block", 0, F - 0.1, 0, L - 0.2, 0.2, W - 0.2, "#7b6248", { m = "WoodPlanks", solid = true })
	-- A stretch of timber wall, cream boards outside, green inside to the sill and cream over it.
	local function wallU(side: number, u0: number, u1: number, y0: number, y1: number)
		local u, w = (u0 + u1) / 2, u1 - u0
		add("CabinWall", "Block", u, F + (y0 + y1) / 2, side * (hw - T / 2), w, y1 - y0, T, if y1 <= SILL then GREEN else CREAM, { m = "WoodPlanks", solid = true, shadow = true })
	end
	local function wallV(side: number, v0: number, v1: number, y0: number, y1: number)
		local v, d = (v0 + v1) / 2, v1 - v0
		add("CabinWall", "Block", side * (hl - T / 2), F + (y0 + y1) / 2, v, T, y1 - y0, d, if y1 <= SILL then GREEN else CREAM, { m = "WoodPlanks", solid = true, shadow = true })
	end
	local P = SignalBox.PANE
	wallU(-1, -hl, hl, -0.2, SILL)
	wallU(-1, -hl, hl, HEAD, H)
	wallU(1, -hl, hl, -0.2, SILL)
	wallU(1, -hl, hl, SILL, H)
	local at = -hl
	for _, u in SignalBox.WINDOWS do
		wallU(-1, at, u - P / 2, SILL, HEAD)
		at = u + P / 2
	end
	wallU(-1, at, hl, SILL, HEAD)
	-- One window's frame, bars and glass; along u on the front, along v on the ends.
	local function window(n: number, mid: number, wide: number, side: number, onEnd: boolean)
		local face = if onEnd then side * (hl - T / 2) else side * (hw - T / 2)
		local function bar(name: string, a: number, y: number, w: number, h: number, d: number, c: string, o: { [string]: any }?)
			if onEnd then
				add(name, "Block", face, y, mid + a, d, h, w, c, o)
			else
				add(name, "Block", mid + a, y, face, w, h, d, c, o)
			end
		end
		local my, tall = F + (SILL + HEAD) / 2, HEAD - SILL
		for _, e in { -1, 1 } do
			bar("SashSide", e * (wide / 2 - 0.1), my, 0.24, tall, T + 0.2, "#f4efe0", { m = "Wood" })
			bar("SashRail", 0, my + e * (tall / 2 - 0.1), wide, 0.24, T + 0.2, "#f4efe0", { m = "Wood" })
		end
		bar("SashMid", 0, my, wide, 0.2, T, "#f4efe0", { m = "Wood" })
		bar("SashBar", 0, my, 0.14, tall, T - 0.1, "#f4efe0", { m = "Wood" })
		-- (Two of the panes are out, only shards left in the corner.)
		if n % 4 == 2 then
			bar("WindowGlass", 0, my - tall / 4, wide - 0.4, tall / 2 - 0.2, 0.1, GLASS, { m = "Glass", t = 0.6 })
			bar("WindowShard", -wide / 2 + 0.6, my + 0.55, 0.8, 0.7, 0.08, GLASS, { m = "Glass", t = 0.5, lod = "fine" })
			-- (Solid all the same: nobody climbs out of it.)
			bar("WindowGap", 0, my, wide, tall, 0.1, GLASS, { t = 1, solid = true })
		else
			bar("WindowGlass", 0, my, wide - 0.3, tall - 0.3, 0.1, GLASS, { m = "Glass", t = 0.6, solid = true })
		end
		bar("SillBoard", 0, F + SILL - 0.06, wide + 0.4, 0.2, T + 0.7, "#f4efe0", { m = "Wood" })
	end
	for i, u in SignalBox.WINDOWS do
		window(i, u, P, -1, false)
	end
	-- The far end: one window. The steps' end: the door by the back, a window beside it.
	wallV(-1, -hw + T, hw - T, -0.2, SILL)
	wallV(-1, -hw + T, hw - T, HEAD, H)
	wallV(-1, -hw + T, -3.4, SILL, HEAD)
	wallV(-1, 1.2, hw - T, SILL, HEAD)
	window(6, -1.1, 4.6, -1, true)
	local D0, D1 = 0.6, 4 -- the doorway, along v
	wallV(1, -hw + T, D0, -0.2, SILL)
	wallV(1, D1, hw - T, -0.2, HEAD)
	wallV(1, -hw + T, hw - T, HEAD, H)
	wallV(1, -hw + T, -4.4, SILL, HEAD)
	wallV(1, -0.6, D0, SILL, HEAD)
	window(7, -2.5, 3.8, 1, true)
	for _, v in { D0 - 0.1, D1 + 0.1 } do
		add("DoorPost", "Block", hl - T / 2, F + HEAD / 2 - 0.15, v, T + 0.3, HEAD + 0.3, 0.3, "#f4efe0", { m = "Wood" })
	end
	add("DoorHead", "Block", hl - T / 2, F + HEAD + 0.05, (D0 + D1) / 2, T + 0.3, 0.3, D1 - D0 + 0.5, "#f4efe0", { m = "Wood" })
	-- (The door, swung right open against the outside.)
	add("BoxDoor", "Block", hl + 0.22, F + HEAD / 2 - 0.05, D1 + 1.62, 0.2, HEAD - 0.3, 3.2, GREEN, { m = "WoodPlanks" })
	for _, y in { 1.7, 5 } do
		add("DoorPanel", "Block", hl + 0.34, F + y, D1 + 1.62, 0.06, if y < 2 then 2.2 else 2.6, 2.3, GREEN_DARK, { m = "Wood", lod = "fine" })
	end
	add("DoorKnob", "Ball", hl + 0.42, F + 3.1, D1 + 2.95, 0.3, 0.3, 0.3, BRASS, { m = "Metal" })
	-- White corner boards and the eaves board.
	for _, u in { -hl, hl } do
		for _, v in { -hw, hw } do
			add("CornerBoard", "Block", u, F + H / 2 - 0.13, v, 0.7, H + 0.26, 0.7, "#f4efe0", { m = "Wood" })
		end
	end
	for _, s in { -1, 1 } do
		add("EavesBoard", "Block", 0, eaves - 0.2, s * (hw + 0.12), L + 0.6, 0.55, 0.24, GREEN, { m = "Wood" })
	end

	-- ---- The roof --------------------------------------------------------------------------------------
	add("Ceiling", "Block", 0, eaves + 0.1, 0, L - 0.2, 0.24, W - 0.2, "#efe7d0", { m = "WoodPlanks" })
	for _, s in { -1, 1 } do
		add("Slates", "Block", 0, eaves + RISE / 2 + 0.05, s * half / 2, L + 2, 0.34, slope + 0.2, SLATE, { m = "Slate", rx = s * tilt, solid = true, shadow = true })
		-- (Its courses, each lapped over the next; a few slates slipped.)
		for k = 0, 4 do
			local a = (k + 0.5) / 5
			add("SlateCourse", "Block", 0, eaves + RISE * (1 - a) + 0.27, s * half * a, L + 2.06, 0.12, 0.26, if k % 2 == 0 then SLATE_DARK else "#5a636d", { m = "Slate", rx = s * tilt })
		end
		for k = 1, if winter then 0 else 3 do
			local a = 0.2 + hash(k, s) * 0.6
			add("SlippedSlate", "Block", (hash(s, k) - 0.5) * L * 0.85, eaves + RISE * (1 - a) + 0.36, s * half * a, 0.9, 0.1, 1.3, "#66707a", { m = "Slate", rx = s * tilt, ry = (hash(k, 9) - 0.5) * 0.5, lod = "fine" })
		end
		if winter then
			add("RoofSnow", "Block", 0, eaves + RISE / 2 + 0.42, s * half / 2, L + 1.8, 0.36, slope - 0.3, "#f3f6f8", { m = "Snow", rx = s * tilt })
		end
		for _, e in { -1, 1 } do
			-- The gable: two boarded wedges, the bargeboards over them, a finial at the top.
			add("Gable", "Wedge", e * (hl - T / 2), eaves + RISE / 2, s * hw / 2, T, RISE, hw, CREAM, { m = "WoodPlanks", ry = if s > 0 then math.pi else 0, solid = true })
			add("Bargeboard", "Block", e * (hl + 1.05), eaves + RISE / 2 - 0.05, s * half / 2, 0.22, 0.8, slope + 0.3, "#f4efe0", { m = "Wood", rx = s * tilt })
		end
		-- Gutter and downpipe.
		add("Gutter", "Cylinder", 0, eaves - 0.05, s * (half + 0.12), L + 2, 0.45, 0.45, IRON, { m = "Metal" })
	end
	add("Ridge", "Cylinder", 0, eaves + RISE + 0.2, 0, L + 2.1, 0.55, 0.55, if winter then "#f3f6f8" else "#7c4636", { m = if winter then "Snow" else "Brick" })
	for _, e in { -1, 1 } do
		add("Finial", "Block", e * (hl + 1.05), eaves + RISE + 0.9, 0, 0.3, 1.8, 0.3, "#f4efe0", { m = "Wood" })
		add("FinialBall", "Ball", e * (hl + 1.05), eaves + RISE + 1.95, 0, 0.5, 0.5, 0.5, "#f4efe0", {})
		add("GableVent", "Cylinder", e * (hl + 0.03), eaves + 1.7, 0, 0.12, 1.3, 1.3, GREEN, { m = "Wood" })
		add("GableVentRing", "Cylinder", e * (hl + 0.1), eaves + 1.7, 0, 0.1, 0.9, 0.9, "#20262a", { lod = "fine" })
	end
	add("Downpipe", "Cylinder", -hl + 0.4, eaves / 2, -hw - 0.35, eaves - 0.4, 0.36, 0.36, IRON, { m = "Metal", rz = HALF_PI })
	add("Chimney", "Block", -6.6, eaves + RISE / 2 + 2, 3.2, 1.9, RISE + 3.6, 1.9, BRICK, { m = "Brick", shadow = true })
	add("ChimneyCap", "Block", -6.6, eaves + RISE + 3.9, 3.2, 2.4, 0.45, 2.4, STONE, { m = "Concrete" })
	add("ChimneyPot", "Cylinder", -6.6, eaves + RISE + 4.75, 3.2, 1.3, 0.95, 0.95, "#a8583c", { m = "Concrete", rz = HALF_PI })

	-- ---- The steps -----------------------------------------------------------------------------------------
	-- A landing outside the door, a flight down toward the front.
	local LU, LW = hl + 2.35, 4.2 -- the landing's middle along u, and its width
	local V0, V1 = -0.4, 5.4 -- the landing, along v
	add("Landing", "Block", LU, F - 0.2, (V0 + V1) / 2, LW, 0.4, V1 - V0, GREY_WOOD, { m = "WoodPlanks", solid = true, shadow = true })
	local n = 12
	local down = -g(LU, V0 - 14)
	local rise = (F + down) / n
	for k = 1, n - 1 do
		local v = V0 - (k - 0.5) * 1.12
		add("Step", "Block", LU, F - k * rise - 0.1, v, LW - 0.5, 0.2, 1.22, if k % 3 == 0 then "#7b7263" else GREY_WOOD, { m = "WoodPlanks" })
	end
	-- (An unseen ramp to walk on, the strings each side.)
	local run = (n - 0.4) * 1.12
	local ramp, long = math.atan2(F + down, run), math.sqrt((F + down) ^ 2 + run * run)
	local my, mv = (F - down) / 2, V0 - run / 2
	add("StepsRamp", "Block", LU, my - 0.2, mv, LW - 0.4, 0.4, long, GREY_WOOD, { t = 1, solid = true, rx = -ramp })
	for _, e in { -1, 1 } do
		add("StepString", "Block", LU + e * (LW / 2 - 0.12), my - 0.25, mv, 0.26, 0.95, long, WOOD_DARK, { m = "Wood", rx = -ramp, shadow = true })
		add("StairRail", "Block", LU + e * (LW / 2 - 0.12), my + 3, mv, 0.24, 0.28, long, "#f4efe0", { m = "Wood", rx = -ramp })
		-- (An unseen wall by each rail, so nobody steps off the side.)
		add("StairGuard", "Block", LU + e * (LW / 2 - 0.12), my + 1.5, mv, 0.2, 3.2, long, WOOD, { t = 1, solid = true, rx = -ramp })
		for k = 0, 4 do
			local a = k / 4
			local v = V0 - run * a
			add("StairPost", "Block", LU + e * (LW / 2 - 0.12), F - (F + down) * a + 1.5, v, 0.34, 3.2, 0.34, "#f4efe0", { m = "Wood" })
		end
	end
	-- The landing's rail, outside and back.
	add("LandingRail", "Block", LU + LW / 2 - 0.12, F + 3, (V0 + V1) / 2, 0.24, 0.28, V1 - V0, "#f4efe0", { m = "Wood" })
	add("LandingRail", "Block", LU, F + 3, V1 - 0.12, LW, 0.28, 0.24, "#f4efe0", { m = "Wood" })
	add("LandingGuard", "Block", LU + LW / 2 - 0.12, F + 1.5, (V0 + V1) / 2, 0.2, 3.2, V1 - V0, WOOD, { t = 1, solid = true })
	add("LandingGuard", "Block", LU, F + 1.5, V1 - 0.12, LW, 3.2, 0.2, WOOD, { t = 1, solid = true })
	for k = 0, 5 do
		add("LandingBar", "Block", LU + LW / 2 - 0.12, F + 1.5, V0 + 0.5 + k * (V1 - V0 - 0.8) / 5, 0.16, 3, 0.16, "#f4efe0", { m = "Wood" })
	end
	for k = 0, 3 do
		add("LandingBar", "Block", LU - LW / 2 + 0.4 + k * 1.1, F + 1.5, V1 - 0.12, 0.16, 3, 0.16, "#f4efe0", { m = "Wood" })
	end
	for _, v in { V0 + 0.4, V1 - 0.4 } do
		local foot = g(LU + 1.6, v) - 0.5
		add("LandingLeg", "Block", LU + LW / 2 - 0.4, (F - 0.4 + foot) / 2, v, 0.5, F - 0.4 - foot, 0.5, WOOD_DARK, { m = "Wood", solid = true })
	end
	add("LandingBrace", "Block", LU + LW / 2 - 0.4, F / 2, (V0 + V1) / 2, 0.3, 8.2, 0.3, WOOD_DARK, { m = "Wood", rx = 0.62 })
	-- A lamp on a bracket by the door (client/LineZero lights it once the power's back).
	add("DoorLampArm", "Block", hl + 0.7, F + HEAD + 0.75, SignalBox.DOOR_LAMP, 1.2, 0.14, 0.14, IRON, { m = "Metal" })
	add("DoorLampShade", "Cylinder", hl + 1.2, F + HEAD + 0.55, SignalBox.DOOR_LAMP, 0.3, 1.2, 1.2, GREEN_DARK, { m = "Metal", rz = HALF_PI })

	-- ---- Inside ---------------------------------------------------------------------------------------------
	local X = SignalBox.LEVERS
	-- The lever frame: an iron bed with a slot for each lever, a brass plate with its letter.
	add("LeverBed", "Block", X.u, F + 0.55, X.v + 0.5, X.gap * 5 + 1, 1.1, 1.9, IRON, { m = "Metal", solid = true })
	add("LeverBedTop", "Block", X.u, F + 1.14, X.v + 0.5, X.gap * 5 + 1.2, 0.12, 2.1, "#4a5256", { m = "Metal" })
	local LineZero = shared("LineZero")
	for i, l in LineZero.LEVERS do
		-- (Left to right as you stand at them, facing the board: from +u.)
		local u = X.u - (i - 3) * X.gap
		local lean = if i % 2 == 0 then -0.2 else 0.16
		add("LeverSlot", "Block", u, F + 1.22, X.v + 0.5, 0.34, 0.06, 1.6, "#15181a", {})
		local function on(y: number): (number, number)
			return F + 1.1 + y * math.cos(lean), X.v + 0.5 + y * math.sin(lean)
		end
		local y1, v1 = on(1)
		add("Lever", "Block", u, y1, v1, 0.28, 2.2, 0.34, l.colour, { rx = lean, m = "Metal" })
		local y2, v2 = on(2.55)
		add("LeverGrip", "Cylinder", u, y2, v2, 0.95, 0.34, 0.34, "#d9dee0", { rz = HALF_PI, m = "Metal", ry = 0, rx = 0 })
		add("LeverPlate", "Block", u, F + 0.62, X.v - 0.48, 0.9, 0.8, 0.06, BRASS, { m = "Metal" })
		add("LeverLetter", "Block", u, F + 0.62, X.v - 0.53, 0.8, 0.72, 0.03, "#e9cf73", { text = l.letter, font = "Oswald", tc = "#2a1d08", ts = "none", pad = 0.03, px = 90 })
	end
	-- The track board's case on the back wall (its face is client/LineZero's).
	local B = SignalBox.BOARD
	add("BoardCase", "Block", B.u, B.y, B.v + 0.2, B.w + 0.7, B.h + 0.7, 0.36, WOOD_DARK, { m = "Wood" })
	add("BoardFace", "Block", B.u, B.y, B.v + 0.02, B.w, B.h, 0.06, "#16241c", { m = "SmoothPlastic" })
	-- The stove in the corner, its pipe up to the chimney.
	add("StoveFoot", "Block", -7.7, F + 0.15, 3.7, 2.6, 0.3, 2.6, "#5b5f61", { m = "Slate" })
	add("Stove", "Cylinder", -7.7, F + 1.6, 3.7, 2.5, 1.9, 1.9, "#23282a", { rz = HALF_PI, m = "Metal", solid = true })
	add("StoveTop", "Cylinder", -7.7, F + 2.9, 3.7, 0.2, 2.2, 2.2, "#2f3538", { rz = HALF_PI, m = "Metal" })
	add("StoveDoor", "Block", -7.7, F + 1.5, 2.72, 0.9, 0.8, 0.12, "#3b4245", { m = "Metal" })
	add("StovePipe", "Cylinder", -7.7, F + 5.7, 4.1, H - 2.9, 0.6, 0.6, "#2a2f31", { rz = HALF_PI, m = "Metal" })
	add("Kettle", "Ball", -7.4, F + 3.35, 3.4, 0.8, 0.8, 0.8, "#3f6fa3", { m = "Metal", lod = "fine" })
	add("KettleSpout", "Cylinder", -7, F + 3.45, 3.1, 0.6, 0.16, 0.16, "#3f6fa3", { m = "Metal", ry = 0.6, rz = 0.5, lod = "fine" })
	-- The desk under the far window: a ledger, a lamp, a telephone; its chair.
	add("DeskTop", "Block", -8.3, F + 2.4, -1.4, 2.4, 0.24, 4.6, WOOD, { m = "Wood", solid = true })
	for _, v in { -3.3, 0.5 } do
		add("DeskSide", "Block", -8.3, F + 1.15, v, 2.1, 2.3, 0.4, WOOD_DARK, { m = "Wood" })
	end
	add("Ledger", "Block", -8, F + 2.58, -1.4, 1, 0.12, 1.5, "#efe4c8", { ry = 0.2 })
	add("LedgerSpine", "Block", -8, F + 2.6, -1.4, 1.02, 0.13, 0.08, "#8c1c1c", { ry = 0.2, lod = "fine" })
	add("DeskPhone", "Block", -8.6, F + 2.72, -3, 0.8, 0.4, 0.8, "#1d1f21", {})
	add("DeskPhoneTop", "Block", -8.6, F + 3.02, -3, 0.3, 0.22, 1.1, "#2b2e31", { lod = "fine" })
	add("DeskLampFoot", "Cylinder", -8.7, F + 2.6, 0.2, 0.14, 0.8, 0.8, BRASS, { rz = HALF_PI, m = "Metal" })
	add("DeskLampStem", "Cylinder", -8.7, F + 3.1, 0.2, 1, 0.12, 0.12, BRASS, { rz = HALF_PI, m = "Metal" })
	add("DeskLampShade", "Block", -8.6, F + 3.7, 0.2, 0.6, 0.4, 1.2, GREEN, {})
	add("ChairSeat", "Block", -5.9, F + 1.5, -1.6, 1.6, 0.2, 1.6, WOOD, { m = "Wood", ry = 0.3 })
	add("ChairBack", "Block", -5.2, F + 2.6, -1.8, 0.18, 1.6, 1.5, WOOD, { m = "Wood", ry = 0.3 })
	for _, a in { -0.6, 0.6 } do
		for _, b in { -0.6, 0.6 } do
			add("ChairLeg", "Block", -5.9 + a, F + 0.72, -1.6 + b, 0.18, 1.44, 0.18, WOOD_DARK, { m = "Wood", lod = "fine" })
		end
	end
	-- The clock over the far window, stopped at midnight.
	add("ClockRim", "Cylinder", -hl + T + 0.1, F + HEAD + 0.72, -1.1, 0.24, 1.34, 1.34, WOOD_DARK, { m = "Wood" })
	add("ClockFace", "Cylinder", -hl + T + 0.24, F + HEAD + 0.72, -1.1, 0.06, 1.1, 1.1, "#f6f1e0", {})
	add("ClockHand", "Block", -hl + T + 0.29, F + HEAD + 0.92, -1.1, 0.04, 0.42, 0.07, "#1b1b1b", {})
	add("ClockHand", "Block", -hl + T + 0.31, F + HEAD + 0.9, -1.09, 0.04, 0.3, 0.1, "#1b1b1b", {})
	-- By the door: hooks, the signalman's coat and cap.
	add("HookRail", "Block", 6.2, F + 5.4, hw - T - 0.1, 2.6, 0.3, 0.14, WOOD_DARK, { m = "Wood" })
	add("OldCoat", "Block", 5.8, F + 3.9, hw - T - 0.32, 1.3, 2.7, 0.4, "#2b3a55", { m = "Fabric" })
	add("OldCap", "Cylinder", 7, F + 5.55, hw - T - 0.5, 0.34, 0.9, 0.9, "#2b3a55", { m = "Fabric", rz = HALF_PI, rx = 0.25, lod = "fine" })
	add("OldCapPeak", "Block", 7, F + 5.42, hw - T - 0.98, 0.7, 0.06, 0.4, "#15181a", { rx = 0.3, lod = "fine" })
	-- A rug, dead leaves blown in, cobwebs in two corners.
	add("Rug", "Block", 1.4, F + 0.04, -1.6, 7, 0.06, 3.6, "#7c2f2a", { m = "Fabric" })
	add("RugMiddle", "Block", 1.4, F + 0.07, -1.6, 6, 0.04, 2.7, "#a8653f", { m = "Fabric" })
	for k = 1, 9 do
		add("DryLeaf", "Block", 8.6 - hash(k, 2) * 7, F + 0.12, 3.2 - hash(k, 5) * 7.4, 0.42, 0.03, 0.28, ({ "#a5682a", "#8a5a2b", "#b98a35" })[k % 3 + 1], { ry = hash(k, 7) * 6, m = "Grass", lod = "fine" })
	end
	for _, e in { -1, 1 } do
		add("Cobweb", "Wedge", e * (hl - T - 0.85), F + H - 0.8, -hw + T + 0.1, 0.03, 1.5, 1.5, "#e9ecef", { t = 0.55, ry = e * HALF_PI, rx = math.pi, lod = "fine" })
	end

	-- ---- Outside: the last of the line ------------------------------------------------------------------------
	-- Two rusty rails on sleepers along the front, to the buffers at the far end.
	local TV = -hw - 14.4
	local railBase = math.min(g(-17, TV), g(14, TV))
	for k = -6, 5 do
		local u = k * 2.9
		-- (Never up level with the rails' feet, whose top is at railBase + 0.48: the two flickered.)
		add("Sleeper", "Block", u, math.min(g(u, TV), railBase + 0.05) + 0.12, TV, 1.1, 0.5, 8.4, "#5b4a3a", { m = "Wood", ry = (hash(k, 3) - 0.5) * 0.08 })
	end
	for _, s in { -1, 1 } do
		local base = railBase
		add("OldRail", "Block", -1.5, base + 0.62, TV + s * 2.7, 34, 0.34, 0.36, RUST, { m = "CorrodedMetal" })
		add("OldRailFoot", "Block", -1.5, base + 0.42, TV + s * 2.7, 34, 0.12, 0.8, "#6f3d23", { m = "CorrodedMetal", lod = "fine" })
		add("BufferPost", "Block", -17, base + 1.7, TV + s * 2.7, 0.8, 3.4, 0.8, WOOD_DARK, { m = "Wood", solid = true })
		add("BufferBrace", "Block", -18.3, base + 1.4, TV + s * 2.7, 0.5, 3.6, 0.5, WOOD_DARK, { m = "Wood", rz = -0.7 })
		add("BufferPad", "Cylinder", -16.3, base + 2.7, TV + s * 1.7, 0.6, 1.1, 1.1, IRON, { m = "Metal" })
	end
	do
		local base = math.min(g(-17, TV), g(14, TV))
		add("BufferBeam", "Block", -16.8, base + 2.7, TV, 0.7, 1.1, 7.4, "#b03028", { m = "WoodPlanks", solid = true, shadow = true })
		for _, s in { -1, 0, 1 } do
			add("BufferStripe", "Block", -16.42, base + 2.7, TV + s * 2.9, 0.06, 1.1, 0.7, "#f1ece0", { m = "SmoothPlastic", lod = "fine" })
		end
	end
	-- The semaphore: a white post with a black foot, a red arm out at danger, a ladder and a lamp.
	local SU, SV = -14.4, -hw - 5
	local sy = SignalBox.LENS.y - 16.6
	add("SignalPost", "Block", SU, sy + 9.5, SV, 0.7, 19.4, 0.7, "#eeeae0", { m = "Wood", solid = true, shadow = true })
	add("SignalFoot", "Block", SU, sy + 1.2, SV, 0.84, 3, 0.84, "#22272a", { m = "Wood" })
	add("SignalCap", "Block", SU, sy + 19.5, SV, 1, 0.3, 1, "#b03028", { m = "Metal" })
	add("SignalFinial", "Block", SU, sy + 20.2, SV, 0.3, 1.2, 0.3, "#b03028", { m = "Metal", ry = math.pi / 4 })
	add("SignalArm", "Block", SU + 2.6, sy + 16.6, SV - 0.5, 5, 1.1, 0.16, "#c8322a", { m = "Metal" })
	add("SignalArmBand", "Block", SU + 4.1, sy + 16.6, SV - 0.5, 0.6, 1.12, 0.18, "#f4f1e6", { m = "Metal" })
	add("SignalSpectacle", "Cylinder", SU - 0.7, sy + 16.6, SV - 0.5, 0.2, 1.4, 1.4, "#22272a", { m = "Metal", ry = HALF_PI })
	add("SignalLens", "Cylinder", SU - 0.7, sy + 16.6, SV - 0.62, 0.1, 0.95, 0.95, "#8e2a24", { ry = HALF_PI })
	add("SignalLamp", "Block", SU - 0.7, sy + 16.6, SV + 0.3, 0.8, 1.2, 0.8, "#22272a", { m = "Metal" })
	for _, e in { -0.45, 0.45 } do
		add("SignalLadder", "Block", SU + e, sy + 7.8, SV + 0.95, 0.12, 15.6, 0.12, IRON, { m = "Metal" })
	end
	for k = 0, 11 do
		add("SignalRung", "Block", SU, sy + 0.9 + k * 1.3, SV + 0.95, 0.9, 0.1, 0.12, IRON, { m = "Metal", lod = "fine" })
	end
	-- A platform trolley left by the wall, a stack of spare sleepers at the back.
	for k = 0, 2 do
		for j = 0, 2 - k do
			add("SpareSleeper", "Block", -4, g(-4, hw + 3) + 0.4 + k * 0.72, hw + 2.6 + (j + k / 2) * 1.2, 8, 0.7, 1.05, if (k + j) % 2 == 0 then "#5b4a3a" else "#66543f", { m = "Wood", solid = true })
		end
	end
	-- Ivy up the back corner, long grass round the foot of it all (snow banked up in winter).
	for k = 1, 16 do
		local a, b = hash(k, 31), hash(k, 37)
		add("Ivy", "Ball", -hl + 1.1 + a * 4.6, 0.6 + b * 7 * (1 - a * 0.7), -hw - 0.05, 1.5 + b * 0.9, 1.5, 0.9, if k % 3 == 0 then "#3f6b3a" else "#4c7a43", { m = "Grass", lod = if k % 2 == 0 then "near" else "fine" })
	end
	for k = 1, 34 do
		local front = k % 2 == 0
		local u = (hash(k, 11) - 0.5) * (L + 14)
		local v = if front then TV + (hash(k, 13) - 0.5) * 9 else hw + 1.2 + hash(k, 17) * 1.4
		if not (front and u > hl - 1 and v > TV + 3) then
			for b = -1, 1 do
				local h = 1 + hash(k + b, 23) * 1.2
				add("TallGrass", "Wedge", u + b * 0.3, g(u, v) + h / 2, v, 0.12, h, 0.5, if winter then "#b9a878" else "#6f9440", { ry = hash(k, 50 + b) * 6, m = "Grass", lod = "fine" })
			end
		end
	end
	if winter then
		for _, s in { { -4, -hw - 0.9, 15, 1.7 }, { 0, hw + 0.9, 18, 1.6 } } do
			add("SnowBank", "Egg", s[1], g(s[1], s[2]) + 0.1, s[2], s[3], 1.3, s[4], "#f3f6f8", { m = "Snow" })
		end
		add("LandingSnow", "Block", LU + 1.2, F + 0.1, 2.5, 1.4, 0.2, 5, "#f3f6f8", { m = "Snow" })
		add("ChimneySnow", "Block", -6.6, eaves + RISE + 4.18, 3.2, 2.3, 0.16, 2.3, "#f3f6f8", { m = "Snow" })
	end
	return out
end

return SignalBox
