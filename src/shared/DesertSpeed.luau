--!strict
-- The Speed Trap on the Bonewhite Salt Flats (desert step 3 of Kegan's approved plan, 2026-12-25):
-- a free top-speed run straight across the pan. Drive under the SPEED TRAP arch by the Salt Road,
-- hold it flat out down the blue lines, and go through the two timing gates: the time between them
-- gives your speed. Each week's best speeds go on the big board by the start; the week's top three
-- wear the title Salt Flat Legend for as long as they're up there. Nothing to pay, no coins to win,
-- and no prompt to press: every pass through both gates, the right way, counts.
--
--   client/DesertSpeed  times the run as the driver sees it and shows the speed (card, gate screen)
--   server/DesertSpeed  checks it against what it saw itself and the car's own top speed, keeps the
--                       week's list, the board and the title
--
-- Everything here is in the lane's own frame: `s` studs down the run from the arch, `o` studs to
-- the right of its middle. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Kit = shared("IslandKit")
local CarFeel = shared("CarFeel")

type Piece = { [string]: any }

local Trap = {}

-- The run: from (U0, V) on the pan's town side toward -u, dead straight.
Trap.U0 = -650
Trap.V = Desert.SALT.v
Trap.HALF = 24 -- the lane's half width, between its lines
Trap.GATES = { 450, 570 } -- the two timing gates, studs down the run
Trap.LENGTH = 730 -- the lines carry on past the second gate to brake along
Trap.TITLE = "Salt Flat Legend"
Trap.TOP = 3 -- places that wear it
Trap.MPH = 1.5 -- a stud a second on the board's scale (a PI 100 car boosting reads about 200)
Trap.BOARD = { w = 30, h = 17, up = 13.5 }

local R2 = math.sqrt(0.5)
Trap.DX, Trap.DZ = -R2, R2 -- the way it runs, in the world
Trap.YAW = math.atan2(Trap.DX, Trap.DZ) -- a thing facing down the run: its +z that way, its +x to the right
local FLOOR = Desert.SALT.y

-- (s, o) of a place in the world, and back.
function Trap.lane(x: number, z: number): (number, number)
	local u, v = Desert.frame(x, z)
	return Trap.U0 - u, v - Trap.V
end
function Trap.world(s: number, o: number): (number, number)
	return Desert.toWorld(Trap.U0 - s, Trap.V + o)
end

-- Where along a -> b (both { s, o }) the car crosses the line at `at`, 0..1, if it does so going
-- down the run and between the gate's posts.
function Trap.crossing(as: number, ao: number, bs: number, bo: number, at: number): number?
	if as >= at or bs < at then
		return nil
	end
	local f = (at - as) / (bs - as)
	if math.abs(ao + (bo - ao) * f) > Trap.HALF then
		return nil
	end
	return f
end

-- One car's timer: step(s, o, now) each look; returns the speed (studs a second) as it passes the
-- second gate. Going back, leaving the lane or a jump (a warp) between the gates loses the run.
local JUMP = 60
export type Timer = { s: number?, o: number, t: number, inAt: number? }
function Trap.timer(): Timer
	return { s = nil, o = 0, t = 0, inAt = nil }
end
function Trap.step(m: Timer, s: number, o: number, now: number): number?
	local ps, po, pt = m.s, m.o, m.t
	m.s, m.o, m.t = s, o, now
	if not ps or now <= pt then
		return nil
	end
	if math.abs(s - ps) > JUMP or math.abs(o) > Trap.HALF + 6 or s < Trap.GATES[1] - 4 then
		m.inAt = nil
	end
	if math.abs(s - ps) > JUMP then
		return nil
	end
	local f = Trap.crossing(ps, po, s, o, Trap.GATES[1])
	if f then
		m.inAt = pt + (now - pt) * f
	end
	local g = Trap.crossing(ps, po, s, o, Trap.GATES[2])
	if g then
		local inAt = m.inAt
		m.inAt = nil
		if inAt then
			local secs = pt + (now - pt) * g - inAt
			if secs > 0.05 then
				return (Trap.GATES[2] - Trap.GATES[1]) / secs
			end
		end
	end
	return nil
end

-- The fastest a car of this PI can go, boosting (studs a second).
function Trap.limit(pi: number?): number
	return CarFeel.tune(pi).top * CarFeel.BOOST
end

-- What a run counts for: the driver's own reading (smoother than what the server sees, whose
-- positions come in steps), as long as the server saw about that speed too and the car can do it.
-- nil: it doesn't count.
function Trap.judge(claimed: any, seen: number?, pi: number?): number?
	if type(claimed) ~= "number" or claimed ~= claimed or claimed <= 0 or not seen then
		return nil
	end
	if claimed > seen * 1.15 + 3 or claimed < seen * 0.8 - 3 then
		return nil
	end
	return math.min(claimed, Trap.limit(pi) * 1.01)
end

-- The board keeps tenths of a mile an hour, as whole numbers.
function Trap.score(speed: number): number
	return math.floor(speed * Trap.MPH * 10 + 0.5)
end
function Trap.words(score: number): string
	return string.format("%.1f", score / 10)
end
Trap.MAX = Trap.score(CarFeel.TOP_MAX * CarFeel.BOOST * 1.01) -- no run scores more

-- The big board: to the right of the start, turned to the cars lining up (world x, y of its face's
-- middle, z, yaw; its face toward local -z).
Trap.BOARD_S, Trap.BOARD_O, Trap.BOARD_TURN = 46, 50, 0.45
function Trap.board(): (number, number, number, number)
	local x, z = Trap.world(Trap.BOARD_S, Trap.BOARD_O)
	return x, FLOOR + Trap.BOARD.up, z, Trap.YAW + Trap.BOARD_TURN
end

-- The second gate's screen (world x, y, z of its middle; faces both ways along the run).
Trap.SCREEN = { w = 20, h = 5, up = 18.2 }
function Trap.screen(): (number, number, number)
	local x, z = Trap.world(Trap.GATES[2], 0)
	return x, FLOOR + Trap.SCREEN.up, z
end

-- ---- What stands there ------------------------------------------------------------------------

local HALF_PI = math.pi / 2
local WHITE, RED, DARK, STEEL = "#f6f3ec", "#e23b2e", "#23282e", "#aab2b8"
local BLUE, CYAN, GOLD = "#1f63d6", "#35d6ff", "#ffc531"
local box, post, span = Kit.box, Kit.post, Kit.span

-- A pole in red and white bands.
local function barber(out: { Piece }, u: number, v: number, h: number, dia: number)
	local n = math.floor(h / 2.4)
	for k = 0, n - 1 do
		post(out, "ArchPole", u, k * h / n, v, h / n, dia, if k % 2 == 0 then RED else WHITE, "Metal", { lod = "both", solid = true })
	end
end

-- The start arch: two banded poles on concrete feet, a big marquee board between them with bulbs
-- round it, an arrow pointing the cars on, guy wires, pennants.
local function archPieces(): { Piece }
	local out: { Piece } = {}
	local X, H = Trap.HALF + 3, 27
	for _, sd in { -1, 1 } do
		box(out, "ArchFoot", "Block", sd * X, 0.5, 0, 4.4, 2.2, 4.4, "#b9b3a8", "Concrete", { lod = "both", solid = true })
		barber(out, sd * X, 0, H, 1.5)
		box(out, "ArchBall", "Ball", sd * X, H + 0.7, 0, 2, 2, 2, GOLD, "Metal", { lod = "near" })
		for _, f in { -1, 1 } do
			span(out, "GuyWire", "Block", { sd * X, H - 2, 0 }, { sd * (X + 9), 0.1, f * 8 }, 0.12, 0.12, "#5c6468", "Metal", { lod = "fine" })
			box(out, "GuyPeg", "Block", sd * (X + 9), 0.3, f * 8, 0.5, 1.2, 0.5, "#5c6468", "Metal", { lod = "fine" })
		end
	end
	-- The beam and the board.
	for _, y in { 15.2, 23.4 } do
		box(out, "ArchBeam", "Block", 0, y, 0, X * 2 - 1.2, 0.6, 0.6, STEEL, "Metal", { lod = "both" })
	end
	local W, B, Y = 36, 6.6, 19.3
	for i, f in { -1, 1 } do
		box(out, "ArchSign", "Block", 0, Y, f * 0.75, W, B, 0.5, BLUE, "Metal", {
			lod = if i == 1 then "both" else "near",
			text = "SPEED TRAP",
			font = "LuckiestGuy",
			tc = "#ffffff",
			ry = if f > 0 then math.pi else 0,
		})
		-- Bulbs round its edge.
		for k = 0, 17 do
			for _, sy in { -1, 1 } do
				box(out, "ArchBulb", "Ball", -W / 2 + (k + 0.5) * W / 18, Y + sy * (B / 2 + 0.36), f * 0.82, 0.55, 0.55, 0.55, if k % 2 == 0 then "#ffe9a8" else GOLD, "Neon", { lod = "fine" })
			end
		end
	end
	for _, sy in { -1, 1 } do
		box(out, "ArchTrim", "Block", 0, Y + sy * (B / 2 + 0.36), 0, W + 1, 0.5, 1.6, RED, "Metal", { lod = "near" })
	end
	-- What to do, hung under it.
	for _, u in { -13, 13 } do
		span(out, "SignChain", "Block", { u, 15, -0.2 }, { u, 13.9, -0.2 }, 0.14, 0.14, "#5c6468", "Metal", { lod = "fine" })
	end
	box(out, "ArchTip", "Block", 0, 12.6, -0.2, 30, 2.6, 0.35, "#14202c", "Metal", {
		lod = "near",
		text = "FLAT OUT THROUGH BOTH GATES!",
		font = "LuckiestGuy",
		tc = GOLD,
	})
	Kit.bunting(out, { -X, H - 0.4, 0 }, { X, H - 0.4, 0 }, 0.7, 3)
	-- The start line on the salt.
	local cols = 24
	local w = Trap.HALF * 2 / cols
	for row = 0, 1 do
		for k = 0, cols - 1 do
			box(out, "StartLine", "Block", -Trap.HALF + (k + 0.5) * w, 0.03, 1 - row * 2, w, 0.1, 2, if (k + row) % 2 == 0 then "#15181c" else "#ffffff", "SmoothPlastic", { lod = "near" })
		end
	end
	return Kit.dressSigns(out)
end

-- A stretch of the lane, `len` long from its middle: the two blue edge lines and the black one the
-- driver holds to, scuffed tyre tracks beside it, cones and a pennant pole at its start.
local function lanePieces(len: number, k: number): { Piece }
	local out: { Piece } = {}
	for _, sd in { -1, 1 } do
		box(out, "SaltLine", "Block", sd * Trap.HALF, 0.02, 0, 1, 0.1, len, BLUE, "SmoothPlastic", { lod = "both" })
		box(out, "TyreTrack", "Block", sd * 3.4, 0.0, 0, 0.9, 0.08, len, "#cfc6b6", "SmoothPlastic", { lod = "fine", t = 0.35 })
	end
	box(out, "SaltLine", "Block", 0, 0.02, 0, 1.4, 0.1, len, "#1b2026", "SmoothPlastic", { lod = "both" })
	for _, sd in { -1, 1 } do
		-- Cones outside the lines.
		for _, z in { -len / 4, len / 4 } do
			local u = sd * (Trap.HALF + 3)
			box(out, "ConeFoot", "Block", u, 0.12, z, 1.6, 0.24, 1.6, "#2b2b2b", "Rubber", { lod = "near" })
			for q = 0, 3 do
				box(out, "Cone", "Cylinder", u, 0.5 + q * 0.55, z, 0.56, 1.25 - q * 0.28, 1.25 - q * 0.28, if q == 2 then "#ffffff" else "#ff6a1f", "SmoothPlastic", { lod = "near", rz = HALF_PI })
			end
		end
		-- A pennant on a pole.
		local u = sd * (Trap.HALF + 6)
		post(out, "PennantPole", u, -0.4, -len / 2, 9, 0.24, WHITE, "Metal", { lod = "near" })
		box(out, "PennantFoot", "Block", u, 0.2, -len / 2, 1.3, 0.5, 1.3, "#5c6468", "Metal", { lod = "fine" })
		-- (A wedge tapering away from the pole.)
		box(out, "Pennant", "Wedge", u, 7.7, -len / 2 + 1.85, 0.06, 1.7, 3.5, if k % 2 == 0 then RED else BLUE, "Fabric", { lod = "near", ry = math.pi })
	end
	return out
end

-- A timing gate: two slim dark towers with a cyan light curtain down their inside edge, a beam
-- across, the light eyes that time the cars, a battery box and its cable. The second carries the
-- screen (client/DesertSpeed draws the last speed on it).
local function gatePieces(k: number): { Piece }
	local out: { Piece } = {}
	local X = Trap.HALF + 2.2
	local last = k == 2
	local H = if last then 22 else 17
	for _, sd in { -1, 1 } do
		local u = sd * X
		box(out, "GateFoot", "Block", u, 0.45, 0, 4.2, 1.7, 5.4, "#b9b3a8", "Concrete", { lod = "both", solid = true })
		box(out, "GateTower", "Block", u, (H + 1.3) / 2, 0, 1.9, H - 1.3, 2.3, DARK, "Metal", { lod = "both", solid = true })
		box(out, "GateSide", "Block", u + sd * 1.05, (H + 1.3) / 2, 0, 0.3, H - 3, 1.3, if last then RED else GOLD, "Metal", { lod = "near" })
		box(out, "GateLight", "Block", u - sd * 1.02, H / 2 + 1, 0, 0.18, H - 4.5, 0.5, CYAN, "Neon", { lod = "both" })
		for q = 0, 3 do
			box(out, "GateBand", "Block", u, 3.4 + q * (H - 5) / 3.4, 0, 2.2, 0.35, 2.6, STEEL, "Metal", { lod = "fine" })
		end
		-- The light eye at bumper height, and the box that runs it.
		box(out, "LightEye", "Block", u - sd * 1.3, 2.3, -1.5, 1, 0.9, 0.9, "#e9ecee", "SmoothPlastic", { lod = "near" })
		box(out, "EyeLens", "Cylinder", u - sd * 1.85, 2.3, -1.5, 0.14, 0.5, 0.5, "#ff3b2f", "Neon", { lod = "fine" })
		box(out, "BatteryBox", "Block", u + sd * 3.4, 0.75, 0.6, 1.8, 1.5, 1.3, "#f0a01e", "Metal", { lod = "near" })
		box(out, "BatteryLid", "Block", u + sd * 3.4, 1.56, 0.6, 1.95, 0.16, 1.45, DARK, "Metal", { lod = "fine" })
		span(out, "GateCable", "Block", { u + sd * 2.5, 0.1, 0.6 }, { u + sd * 2, 0.1, 0.2 }, 0.2, 0.2, "#15181c", "Rubber", { lod = "fine" })
	end
	-- Across the top: two chords and their lacing.
	local y0 = H - 2.6
	for _, y in { y0, H - 0.3 } do
		box(out, "GateBeam", "Block", 0, y, 0, X * 2 - 1.9, 0.5, 1.2, DARK, "Metal", { lod = "both" })
	end
	local n = 14
	for q = 0, n - 1 do
		local a = -X + 1 + q * (X * 2 - 2) / n
		local b = a + (X * 2 - 2) / n
		span(out, "GateLace", "Block", { a, if q % 2 == 0 then y0 else H - 0.3, 0 }, { b, if q % 2 == 0 then H - 0.3 else y0, 0 }, 0.24, 0.24, STEEL, "Metal", { lod = "fine" })
	end
	box(out, "GateGlow", "Block", 0, y0 - 0.34, 0, X * 2 - 2.4, 0.18, 0.5, CYAN, "Neon", { lod = "both" })
	if last then
		local S = Trap.SCREEN
		box(out, "ScreenCase", "Block", 0, S.up, 0, S.w + 1.2, S.h + 1.2, 1.7, "#14181d", "Metal", { lod = "both", noFrame = true })
		for _, f in { -1, 1 } do
			for _, sy in { -1, 1 } do
				box(out, "ScreenTrim", "Block", 0, S.up + sy * (S.h / 2 + 0.45), f * 0.9, S.w + 1.34, 0.36, 0.2, RED, "Metal", { lod = "near" })
			end
		end
	else
		for _, f in { -1, 1 } do
			box(out, "GateSign", "Block", 0, H - 1.45, f * 0.95, 22, 3, 0.3, "#14202c", "Metal", {
				lod = if f < 0 then "both" else "near",
				text = "KEEP IT PINNED!",
				font = "LuckiestGuy",
				tc = "#ffffff",
				ry = if f > 0 then math.pi else 0,
			})
		end
	end
	-- The line it times at.
	box(out, "GateLine", "Block", 0, 0.05, 0, Trap.HALF * 2 - 1, 0.1, 1.2, if last then RED else GOLD, "SmoothPlastic", { lod = "near" })
	return Kit.dressSigns(out)
end

-- The big board on its two lattice legs (its face toward -z; client/DesertSpeed writes on it).
local function boardPieces(): { Piece }
	local out: { Piece } = {}
	local B = Trap.BOARD
	local y = B.up
	for _, sd in { -1, 1 } do
		local u = sd * (B.w / 2 - 3)
		box(out, "BoardFoot", "Block", u, 0.4, 1.6, 4.6, 1.6, 5.6, "#b9b3a8", "Concrete", { lod = "both", solid = true })
		for _, cu in { -1, 1 } do
			for _, cv in { -1, 1 } do
				box(out, "BoardLeg", "Block", u + cu * 1.1, 11.4, 1.8 + cv * 1, 0.4, 21, 0.4, STEEL, "Metal", { lod = "both", solid = true })
			end
		end
		for q = 0, 4 do
			local y0 = 1.2 + q * 4
			for _, cv in { -1, 1 } do
				span(out, "BoardLace", "Block", { u - 1.1, y0, 1.8 + cv }, { u + 1.1, y0 + 4, 1.8 + cv }, 0.2, 0.2, "#8b9499", "Metal", { lod = "fine" })
			end
			box(out, "BoardBatten", "Block", u, y0 + 4, 1.8, 2.5, 0.25, 2.3, "#8b9499", "Metal", { lod = "near" })
		end
	end
	box(out, "BoardPanel", "Block", 0, y, 0.3, B.w, B.h, 0.7, "#0f1c2b", "SmoothPlastic", { lod = "both", solid = true, noFrame = true })
	for _, sd in { -1, 1 } do
		box(out, "BoardFrame", "Block", sd * (B.w / 2 + 0.4), y, 0.3, 0.8, B.h + 1.6, 1.3, RED, "Metal", { lod = "near" })
		box(out, "BoardFrame", "Block", 0, y + sd * (B.h / 2 + 0.4), 0.3, B.w, 0.8, 1.3, RED, "Metal", { lod = "near" })
	end
	-- Its name, on a raised board with bulbs along it.
	local hy = y + B.h / 2 + 3
	box(out, "BoardHead", "Block", 0, hy, 0.2, 26, 4, 0.7, BLUE, "Metal", { lod = "both", text = "FASTEST THIS WEEK", font = "LuckiestGuy", tc = "#ffffff" })
	for k = 0, 12 do
		box(out, "BoardBulb", "Ball", -12 + k * 2, hy + 2.35, 0, 0.6, 0.6, 0.6, if k % 2 == 0 then "#ffe9a8" else GOLD, "Neon", { lod = "fine" })
	end
	box(out, "BoardBulbRail", "Block", 0, hy + 2.15, 0.2, 26, 0.3, 0.7, RED, "Metal", { lod = "near" })
	-- The back: ribs across the panel.
	for q = -2, 2 do
		box(out, "BoardRib", "Block", q * 6.4, y, 0.78, 0.5, B.h, 0.3, "#24364a", "Metal", { lod = "fine" })
	end
	-- Floodlights on arms over the top.
	for _, u in { -8, 0, 8 } do
		span(out, "FloodArm", "Block", { u, hy + 2.1, 0.5 }, { u, hy + 3.4, -3 }, 0.2, 0.2, "#5c6468", "Metal", { lod = "fine" })
		box(out, "Flood", "Block", u, hy + 3.3, -3.2, 1.8, 0.6, 1, DARK, "Metal", { lod = "near", rx = 0.5 })
	end
	return Kit.dressSigns(out)
end

-- The timekeepers' camp by the second gate: a striped shade on four poles over a table with the
-- clocks, stools, a cooler, fuel drums, and the watch tower with its loudhailers.
local function campPieces(): { Piece }
	local out: { Piece } = {}
	-- The shade (12 by 10), striped, with a scalloped edge.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			post(out, "ShadePole", sx * 6, -0.4, sz * 5, 8.4, 0.36, WHITE, "Metal", { lod = "near", solid = true })
			box(out, "ShadeFoot", "Block", sx * 6, 0.2, sz * 5, 1.4, 0.5, 1.4, "#5c6468", "Metal", { lod = "fine" })
		end
	end
	for k = 0, 7 do
		local u = -6.4 + (k + 0.5) * 1.6
		for _, sz in { -1, 1 } do
			span(out, "Shade", "Block", { u, 10.2, 0 }, { u, 7.9, sz * 5.6 }, 1.6, 0.18, if k % 2 == 0 then RED else WHITE, "Fabric", { lod = "both" })
			box(out, "ShadeFringe", "Block", u, 7.45, sz * 5.62, 1.5, 0.95, 0.1, if k % 2 == 0 then WHITE else RED, "Fabric", { lod = "fine" })
		end
	end
	box(out, "ShadeRidge", "Block", 0, 10.25, 0, 13, 0.3, 0.4, STEEL, "Metal", { lod = "near" })
	-- The table, its clocks, papers and a cup.
	box(out, "TableTop", "Block", 0, 3.1, 0, 8, 0.24, 2.8, "#c79a5b", "WoodPlanks", { lod = "near", solid = true })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			span(out, "TableLeg", "Block", { sx * 3.4, 0, sz * 1.2 }, { sx * 3.4, 3, -sz * 1.0 }, 0.22, 0.22, "#5c6468", "Metal", { lod = "fine" })
		end
	end
	for q, u in { -2.6, -0.9 } do
		box(out, "ClockBox", "Block", u, 3.77, 0.3, 1.5, 1.1, 0.8, if q == 1 then "#d8dcdf" else "#f0a01e", "Metal", { lod = "near" })
		box(out, "ClockGlass", "Block", u, 3.85, -0.12, 1.2, 0.55, 0.06, "#ff5a3c", "Neon", { lod = "fine" })
	end
	box(out, "Papers", "Block", 1.4, 3.25, -0.2, 1.1, 0.06, 1.5, "#fbf8f0", "SmoothPlastic", { lod = "fine", ry = 0.3 })
	box(out, "Cup", "Cylinder", 2.9, 3.5, 0.4, 0.55, 0.42, 0.42, RED, "SmoothPlastic", { lod = "fine", rz = HALF_PI })
	for _, u in { -2, 1.6 } do
		box(out, "StoolSeat", "Cylinder", u, 2, 3, 0.25, 1.6, 1.6, BLUE, "Leather", { lod = "near", rz = HALF_PI })
		post(out, "StoolLeg", u, 0, 3, 1.9, 0.3, STEEL, "Metal", { lod = "fine" })
		box(out, "StoolFoot", "Cylinder", u, 0.1, 3, 0.16, 1.2, 1.2, STEEL, "Metal", { lod = "fine", rz = HALF_PI })
	end
	box(out, "Cooler", "Block", 4.3, 0.9, 3.4, 2.4, 1.5, 1.5, "#2a7de1", "SmoothPlastic", { lod = "near", solid = true })
	box(out, "CoolerLid", "Block", 4.3, 1.77, 3.4, 2.5, 0.28, 1.6, "#ffffff", "SmoothPlastic", { lod = "near" })
	-- The camp's sign, over the table's front.
	box(out, "CampSign", "Block", 0, 5.95, -5.75, 9.4, 1.7, 0.25, "#14202c", "Metal", { lod = "near", text = "TIMEKEEPERS", font = "LuckiestGuy", tc = GOLD })
	for _, u in { -4, 4 } do
		span(out, "CampSignRope", "Block", { u, 6.8, -5.75 }, { u, 8, -5.72 }, 0.1, 0.1, "#5c6468", "Fabric", { lod = "fine" })
	end
	-- Fuel drums by the side.
	for q, p in { { 9.4, 1.5 }, { 9.8, 4.2 }, { 11.9, 2.6 } } do
		local c = ({ RED, BLUE, "#f0a01e" })[q]
		box(out, "FuelDrum", "Cylinder", p[1], 1.6, p[2], 3.2, 2.2, 2.2, c, "Metal", { lod = "near", rz = HALF_PI, solid = true })
		for _, h in { 0.12, 1.1, 2.1, 3.1 } do
			box(out, "DrumRing", "Cylinder", p[1], h, p[2], 0.16, 2.34, 2.34, Kit.shade(c, 0.75), "Metal", { lod = "fine", rz = HALF_PI })
		end
	end
	-- The watch tower: four raked legs, a railed deck, a tin roof, a ladder.
	local T, D = -15, 11
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			span(out, "TowerLeg", "Block", { T + sx * 3.4, -0.3, sz * 3.4 }, { T + sx * 2.4, D, sz * 2.4 }, 0.5, 0.5, "#8a5a34", "Wood", { lod = "both", solid = true })
			post(out, "TowerPost", T + sx * 2.6, D, sz * 2.6, 6.2, 0.35, "#8a5a34", "Wood", { lod = "near" })
		end
		span(out, "TowerBrace", "Block", { T + sx * 3.2, 1.6, -3.1 }, { T + sx * 2.5, 9.6, 2.5 }, 0.3, 0.3, "#6e4527", "Wood", { lod = "near" })
		span(out, "TowerBrace", "Block", { T + sx * 3.2, 1.6, 3.1 }, { T + sx * 2.5, 9.6, -2.5 }, 0.3, 0.3, "#6e4527", "Wood", { lod = "near" })
	end
	box(out, "TowerDeck", "Block", T, D + 0.1, 0, 6.6, 0.4, 6.6, "#b07a48", "WoodPlanks", { lod = "both", solid = true })
	for _, h in { 1.6, 3 } do
		for _, s in { -1, 1 } do
			box(out, "TowerRail", "Block", T, D + h, s * 2.9, 6.2, 0.22, 0.2, WHITE, "Wood", { lod = "near" })
			box(out, "TowerRail", "Block", T + s * 2.9, D + h, 0, 0.2, 0.22, 5.6, WHITE, "Wood", { lod = "near" })
		end
	end
	for _, s in { -1, 1 } do
		span(out, "TowerRoof", "Block", { T, D + 7.7, 0 }, { T, D + 6, s * 4 }, 8, 0.22, RED, "CorrodedMetal", { lod = "both" })
		for q = -3, 3 do
			span(out, "TowerRoofRib", "Block", { T + q * 1.2, D + 7.82, 0 }, { T + q * 1.2, D + 6.12, s * 4 }, 0.18, 0.2, "#b82c22", "CorrodedMetal", { lod = "fine" })
		end
		-- A loudhailer each side of the roof's front.
		span(out, "HailerArm", "Block", { T + s * 2.6, D + 5.6, -2.6 }, { T + s * 2.6, D + 5.6, -3.9 }, 0.2, 0.2, "#5c6468", "Metal", { lod = "fine" })
		for q = 0, 2 do
			box(out, "Hailer", "Cylinder", T + s * 2.6, D + 5.6, -4 - q * 0.42, 0.45, 0.7 + q * 0.45, 0.7 + q * 0.45, "#d8dcdf", "Metal", { lod = "near", ry = HALF_PI })
		end
	end
	for _, s in { -1, 1 } do
		span(out, "Ladder", "Block", { T + s * 0.8, 0, 5.2 }, { T + s * 0.8, D + 0.2, 3.2 }, 0.22, 0.22, "#6e4527", "Wood", { lod = "near" })
	end
	for q = 1, 8 do
		local f = q / 9
		box(out, "LadderRung", "Block", T, f * (D + 0.2), 5.2 - f * 2, 1.5, 0.2, 0.2, "#6e4527", "Wood", { lod = "fine" })
	end
	return Kit.dressSigns(out)
end

-- Everything there, as spots for client/Farmland and the checks.
function Trap.spots(_season: string?): { { [string]: any } }
	local out = {}
	local function add(kind: string, s: number, o: number, turn: number, make: () -> { Piece })
		local x, z = Trap.world(s, o)
		table.insert(out, { x = x, y = FLOOR + 0.6, z = z, yaw = Trap.YAW + turn, kind = kind, make = make })
	end
	add("saltarch", 0, 0, 0, archPieces)
	add("saltboard", Trap.BOARD_S, Trap.BOARD_O, Trap.BOARD_TURN, boardPieces)
	for k, s in Trap.GATES do
		add("saltgate", s, 0, 0, function()
			return gatePieces(k)
		end)
	end
	add("saltcamp", (Trap.GATES[1] + Trap.GATES[2]) / 2, -(Trap.HALF + 26), -HALF_PI, campPieces)
	local len = Trap.LENGTH / 12
	for k = 0, 11 do
		add("saltlane", (k + 0.5) * len, 0, 0, function()
			return lanePieces(len, k)
		end)
	end
	return out
end

return Trap
