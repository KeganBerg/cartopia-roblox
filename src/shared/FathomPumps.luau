--!strict
-- Rising Roads (shared/Fathom): the high road to the big wheel at the funfair, its middle in six
-- pieces, each on a ram that stands at one of three heights. Five brass pumps each lift some of the
-- pieces a step (the top step sinks back to the bottom); eight pumps of pressure, then they all
-- settle where they were. Level with the road at both ends, it can be driven to the brass gear.
-- client/FathomPumps runs it. Town frame (a east, b south, y over the roads); plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local F = shared("FathomKit")
local Kit = shared("IslandKit")
local Places = shared("FathomPlaces")

local Pumps = {}

type Out = { { [string]: any } }
local PI, HALF_PI = math.pi, math.pi / 2
local box, rod, post, hash = Kit.box, Kit.rod, Kit.post, Kit.hash

-- ---- The puzzle ---------------------------------------------------------------------------------

Pumps.PIECES, Pumps.LEVELS, Pumps.PRESSURE = 6, 3, 8
Pumps.RIGHT = 2 -- the height (1 to 3) that's level with the road
-- Which pieces each pump lifts.
Pumps.LIFTS = { { 1, 2 }, { 2, 3, 5 }, { 3, 4 }, { 4, 5, 6 }, { 1, 6 } }
Pumps.LEAST, Pumps.MOST = 4, 6 -- how many pumps the shortest way takes

local function press(at: { number }, pump: number, by: number): { number }
	local out = table.clone(at)
	for _, p in Pumps.LIFTS[pump] do
		out[p] = (out[p] - 1 + by) % Pumps.LEVELS + 1
	end
	return out
end
-- Pump `pump` worked once.
function Pumps.press(at: { number }, pump: number): { number }
	return press(at, pump, 1)
end
function Pumps.level(at: { number }): boolean
	for _, h in at do
		if h ~= Pumps.RIGHT then
			return false
		end
	end
	return true
end
-- Where a player's own pieces stand to begin with: the level road, with a few pumps taken back.
function Pumps.start(userId: number): ({ number }, { number })
	local seed = userId % 99991
	for try = 0, 200 do
		local need, sum = {}, 0
		for k = 1, #Pumps.LIFTS do
			need[k] = math.floor(hash(seed + try * 77, k * 5 + 3) * 3) % 3
			sum += need[k]
		end
		if sum >= Pumps.LEAST and sum <= Pumps.MOST then
			local at = table.create(Pumps.PIECES, Pumps.RIGHT)
			for k, n in need do
				at = press(at, k, -n)
			end
			-- (Something to see wrong: no more than two already level.)
			local right = 0
			for _, h in at do
				right += if h == Pumps.RIGHT then 1 else 0
			end
			if right <= 2 then
				return at, need
			end
		end
	end
	return press(press(table.create(Pumps.PIECES, Pumps.RIGHT), 2, -2), 4, -2), { 0, 2, 0, 2, 0 }
end

-- ---- The layout ---------------------------------------------------------------------------------

Pumps.B, Pumps.HALF = 214, 9 -- the high road's middle, half its width
Pumps.LONG = 22 -- a piece
Pumps.Y = { 5, 14, 23 } -- the three heights
Pumps.HIGH = 40 -- the platform by the wheel
Pumps.A0, Pumps.A1 = 229, 275 -- the ramp up
Pumps.A2 = Pumps.A1 + Pumps.PIECES * Pumps.LONG -- the last piece's end
Pumps.A3 = 487 -- the top of the rise
Pumps.DECK = { a0 = 487, a1 = 513, b0 = 166, b1 = 223 }
Pumps.GEAR = { a = 500, b = 172, y = Pumps.HIGH + 5.6 }
Pumps.HOME = { a = 337, b = 262, yaw = 0 } -- set down in the pump yard
Pumps.YARD = { a0 = 266, a1 = 408, b0 = 230, b1 = 272 }
function Pumps.pieceAt(i: number): number
	return Pumps.A1 + (i - 0.5) * Pumps.LONG
end
function Pumps.pumpAt(k: number): (number, number)
	return 285 + (k - 1) * 26, 237
end
-- The road's height at (a, b), with the pieces at `at` (nil off it).
function Pumps.roadY(a: number, b: number, at: { number }): number?
	local D = Pumps.DECK
	if a >= D.a0 and a <= D.a1 and b >= D.b0 and b <= D.b1 then
		return Pumps.HIGH
	elseif math.abs(b - Pumps.B) > Pumps.HALF or a < Pumps.A0 or a > D.a1 then
		return nil
	elseif a < Pumps.A1 then
		return Pumps.Y[2] * (a - Pumps.A0) / (Pumps.A1 - Pumps.A0)
	elseif a < Pumps.A2 then
		return Pumps.Y[at[math.floor((a - Pumps.A1) / Pumps.LONG) + 1]]
	end
	return Pumps.Y[2] + (Pumps.HIGH - Pumps.Y[2]) * (a - Pumps.A2) / (Pumps.A3 - Pumps.A2)
end
-- Whether something `reach` across at (a, b) would stand in its way.
function Pumps.near(a: number, b: number, reach: number): boolean
	local Y = Pumps.YARD
	if a > Y.a0 - 10 - reach and a < Y.a1 + 10 + reach and b > 196 - reach and b < Y.b1 + 34 + reach then
		return true -- (room behind for the camera, too)
	end
	return a > Pumps.A0 - 12 - reach and a < Pumps.DECK.a1 + 8 + reach and b > 196 - reach and b < 238 + reach
end

-- ---- What it's built from -----------------------------------------------------------------------

local ROAD, KERB = "#4c636d", "#c9d6d2"

-- A length of high road along u from (u0, y0) to (u1, y1): deck, girders, kerbs, a rail each side.
local function deck(out: Out, u0: number, y0: number, u1: number, y1: number)
	local len = math.sqrt((u1 - u0) ^ 2 + (y1 - y0) ^ 2)
	local rz = math.atan2(y1 - y0, u1 - u0)
	local mu, my = (u0 + u1) / 2, (y0 + y1) / 2
	local su, cu = math.sin(rz), math.cos(rz)
	local function put(n: string, up: number, v: number, h: number, d: number, c: string, m: string, more: any)
		local p = box(out, n, "Block", mu - su * up, my + cu * up, v, len, h, d, c, m, more)
		p.rz = rz
	end
	put("HighRoad", -0.5, 0, 1, Pumps.HALF * 2, ROAD, "Asphalt", { lod = "both", solid = true })
	for s = -1, 1, 2 do
		put("HighGirder", -1.9, s * 7, 1.8, 1, F.VERDIGRIS, "Metal", { lod = "both" })
		put("HighKerb", 0.3, s * (Pumps.HALF - 0.45), 0.6, 0.9, KERB, "Concrete", { lod = "both", solid = true })
		put("HighRail", 3, s * (Pumps.HALF - 0.45), 0.4, 0.4, F.BRASS, "Metal", { lod = "both", solid = true })
	end
	local n = math.max(1, math.floor(len / 11 + 0.5))
	for i = 0, n do
		local u = u0 + (u1 - u0) * (0.02 + 0.96 * i / n)
		local y = y0 + (y1 - y0) * (0.02 + 0.96 * i / n)
		for s = -1, 1, 2 do
			post(out, "HighPost", u, y, s * (Pumps.HALF - 0.45), 3, 0.5, F.VERDIGRIS, "Metal", { lod = "near" })
		end
	end
	for i = 0, math.floor(len / 9) - 1 do
		local t = (i + 0.5) * 9 / len
		local p = box(out, "HighDash", "Block", u0 + (u1 - u0) * t, y0 + (y1 - y0) * t + 0.03, 0, 4.6, 0.1, 0.6, "#e6ecea", "SmoothPlastic", { lod = "near" })
		p.rz = rz
	end
end
-- A trestle from the ground to `y`, across the road at u.
local function trestle(out: Out, u: number, y: number, half: number)
	for s = -1, 1, 2 do
		rod(out, "TrestleLeg", { u, 0, s * (half + 1.6) }, { u, y, s * (half - 2) }, 1.4, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
		box(out, "TrestleFoot", "Block", u, 0.5, s * (half + 1.6), 3.4, 1.2, 3.4, "#8b9ea0", "Concrete", { lod = "near", solid = true })
	end
	if y > 9 then
		rod(out, "TrestleBrace", { u, 1.5, -half - 1.2 }, { u, y - 1, half - 2 }, 0.6, F.BRASS_DARK, "Metal", { lod = "near" })
		rod(out, "TrestleBrace", { u + 0.1, 1.5, half + 1.2 }, { u + 0.1, y - 1, -half + 2 }, 0.6, F.BRASS_DARK, "Metal", { lod = "near" })
	end
end

-- The ramp, the rise and the platform, in a frame at (0, B).
function Pumps.fixed(): Out
	local out: Out = {}
	local Y, D = Pumps.Y[2], Pumps.DECK
	deck(out, Pumps.A0, 0.06, Pumps.A1 - 0.1, Y)
	deck(out, Pumps.A2 + 0.1, Y, Pumps.A3, Pumps.HIGH)
	for _, a in { 252, 272 } do
		trestle(out, a, Pumps.roadY(a, Pumps.B, {}) :: number - 2.6, Pumps.HALF)
	end
	for _, a in { Pumps.A2 + 4, 434, 460, 484 } do
		trestle(out, a, Pumps.Y[2] + (Pumps.HIGH - Y) * (a - Pumps.A2) / (Pumps.A3 - Pumps.A2) - 2.6, Pumps.HALF)
	end
	-- The platform, down past the wheel's middle.
	local ma, w = (D.a0 + D.a1) / 2, D.a1 - D.a0
	local mv, d = (D.b0 + D.b1) / 2 - Pumps.B, D.b1 - D.b0
	box(out, "HighDeck", "Block", ma, Pumps.HIGH - 0.5, mv, w + 0.06, 1, d + 0.06, "#8f7556", "WoodPlanks", { lod = "both", solid = true })
	for k = 1, math.floor(d / 3) - 1 do
		box(out, "DeckGap", "Block", ma, Pumps.HIGH + 0.02, D.b0 - Pumps.B + k * 3, w - 1, 0.06, 0.16, "#5f4a34", "SmoothPlastic", { lod = "fine" })
	end
	for s = -1, 1, 2 do
		box(out, "DeckGirder", "Block", ma + s * 11, Pumps.HIGH - 2, mv, 1.2, 2, d - 1, F.VERDIGRIS, "Metal", { lod = "both" })
	end
	for _, v in { D.b0 - Pumps.B + 4, D.b1 - Pumps.B - 4 } do
		for s = -1, 1, 2 do
			post(out, "DeckLeg", ma + s * 11, 0, v, Pumps.HIGH - 3, 1.8, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
			box(out, "DeckFoot", "Block", ma + s * 11, 0.6, v, 4, 1.4, 4, "#8b9ea0", "Concrete", { lod = "near", solid = true })
		end
		rod(out, "DeckBrace", { ma - 11, 3, v }, { ma + 11, Pumps.HIGH - 5, v }, 0.7, F.BRASS_DARK, "Metal", { lod = "near" })
		rod(out, "DeckBrace", { ma + 11, 3, v + 0.1 }, { ma - 11, Pumps.HIGH - 5, v + 0.1 }, 0.7, F.BRASS_DARK, "Metal", { lod = "near" })
	end
	local y = Pumps.HIGH
	F.rail(out, { D.a1 - 0.4, y, D.b0 - Pumps.B }, { D.a1 - 0.4, y, D.b1 - Pumps.B }, true)
	F.rail(out, { D.a0 + 0.4, y, D.b0 - Pumps.B }, { D.a0 + 0.4, y, -Pumps.HALF - 0.2 }, true)
	F.rail(out, { D.a0 + 0.4, y, D.b1 - Pumps.B - 0.4 }, { D.a1 - 0.4, y, D.b1 - Pumps.B - 0.4 }, true)
	F.rail(out, { D.a0 + 0.4, y, D.b0 - Pumps.B + 0.4 }, { D.a1 - 0.4, y, D.b0 - Pumps.B + 0.4 }, true)
	-- The gear's stand, and lamps either side of it.
	local gu, gv = Pumps.GEAR.a, Pumps.GEAR.b - Pumps.B
	post(out, "GearPlinth", gu, y, gv, 2, 6, "#a5b4b1", "Limestone", { lod = "both", solid = true })
	post(out, "GearPlinthLip", gu, y + 2, gv, 0.4, 6.6, F.BRASS, "Metal", { lod = "near" })
	for s = -1, 1, 2 do
		F.lantern(out, gu + s * 9, y, gv, 0, s == 1)
	end
	-- The way up's name, over the foot of the ramp.
	for s = -1, 1, 2 do
		post(out, "HighArchPost", Pumps.A0 - 3, 0, s * (Pumps.HALF + 2.4), 15, 1.2, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
		box(out, "HighArchLamp", "Ball", Pumps.A0 - 3, 15.8, s * (Pumps.HALF + 2.4), 2, 2, 2, F.WARM, "Neon", { lod = "both", light = { range = 24, brightness = 0.9, colour = F.WARM } })
	end
	box(out, "HighArchBar", "Block", Pumps.A0 - 3, 14.8, 0, 0.7, 0.7, Pumps.HALF * 2 + 4.8, F.VERDIGRIS, "Metal", { lod = "near" })
	Places.board(out, Pumps.A0 - 3.4, 12.4, 0, 20, 3.4, "RISING ROADS", HALF_PI)
	return out
end

-- One of the six pieces, its road at y = 0, on its ram; its number on both sides.
function Pumps.piece(i: number): Out
	local out: Out = {}
	local L, H = Pumps.LONG, Pumps.HALF
	deck(out, -L / 2 + 0.15, 0, L / 2 - 0.15, 0)
	box(out, "RamHead", "Block", 0, -3.3, 0, 12, 1.2, 12, F.BRASS_DARK, "Metal", { lod = "both" })
	post(out, "Ram", 0, -30, 0, 26.6, 5, "#b9c8c6", "Metal", { lod = "both", solid = true })
	for s = -1, 1, 2 do
		Places.board(out, 0, -0.9, s * (H + 0.3), 6, 4.6, tostring(i), if s > 0 then PI else 0)
	end
	return out
end
-- The light on it that says it's level: over its number's side.
function Pumps.lamp(): Out
	local out: Out = {}
	for s = -1, 1, 2 do
		box(out, "LevelLamp", "Ball", s * 5, -0.9, Pumps.HALF + 0.7, 1.7, 1.7, 1.7, "#ff7a5c", "Neon", { lod = "both" })
	end
	return out
end
-- What each ram stands in.
function Pumps.sleeve(): Out
	local out: Out = {}
	post(out, "RamSleeve", 0, 0, 0, 1.3, 8.4, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
	post(out, "RamCollar", 0, 1.3, 0, 0.5, 6.6, F.BRASS, "Metal", { lod = "near" })
	return out
end

-- A pump at (0, 0), worked from +v: a brass barrel, a gauge, and the pieces it lifts on its board.
function Pumps.pump(k: number): Out
	local out: Out = {}
	post(out, "PumpFoot", 0, 0, 0, 0.8, 8, "#8b9ea0", "Limestone", { lod = "both", solid = true })
	post(out, "PumpBarrel", 0, 0.8, 0, 4.4, 3.6, F.BRASS, "Metal", { lod = "both", solid = true })
	for _, y in { 1.3, 4.5 } do
		post(out, "PumpBand", 0, y, 0, 0.5, 4, F.BRASS_DARK, "Metal", { lod = "near" })
	end
	box(out, "PumpDome", "Egg", 0, 5.2, 0, 3.6, 2, 3.6, F.BRASS_DARK, "Metal", { lod = "near" })
	rod(out, "PumpPipe", { 0, 1.6, -1.6 }, { 0, 1.6, -5 }, 1.1, F.VERDIGRIS, "Metal", { lod = "near" })
	rod(out, "PumpPipe", { 0, 1.6, -5 }, { 0, -0.4, -5 }, 1.1, F.VERDIGRIS, "Metal", { lod = "near" })
	for s = -1, 1, 2 do
		post(out, "PumpBoardPost", s * 5.6, 0, -1.2, 11.4, 0.5, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
	end
	-- (A plate for each piece it lifts, like the ones on the pieces.)
	local lifts = Pumps.LIFTS[k]
	box(out, "PumpBoardBar", "Block", 0, 11.6, -1.2, 11.8, 0.5, 0.5, F.VERDIGRIS, "Metal", { lod = "near" })
	for i, n in lifts do
		Places.board(out, ((i - (#lifts + 1) / 2)) * 3.7, 9.4, -0.8, 3.3, 3.6, tostring(n), PI)
	end
	return out
end
-- Its handle, turning on the barrel's front (client/FathomPumps works it): middle at (0, 0, 0).
function Pumps.handle(): Out
	local out: Out = {}
	for k = 0, 7 do
		local a0, a1 = k * PI / 4, (k + 1) * PI / 4
		rod(out, "HandleRim", { math.sin(a0) * 1.7, math.cos(a0) * 1.7, 0 }, { math.sin(a1) * 1.7, math.cos(a1) * 1.7, 0 }, 0.4, "#e5654b", "Metal", { lod = "both" })
		if k % 2 == 0 then
			rod(out, "HandleSpoke", { 0, 0, 0 }, { math.sin(a0) * 1.7, math.cos(a0) * 1.7, 0 }, 0.26, "#e5654b", "Metal", { lod = "near" })
		end
	end
	box(out, "HandleBoss", "Cylinder", 0, 0, 0, 0.9, 0.9, 0.9, F.BRASS, "Metal", { lod = "near", ry = HALF_PI })
	return out
end
-- The pressure board's eight lamps (client/FathomPumps lights what's left): where each is.
Pumps.BOARD = { a = 337, b = 231, y = 21 }
function Pumps.bulb(i: number): (number, number)
	return (i - 4.5) * 2.9, -1.9
end

-- Everything that stands still, for shared/FathomTown's list.
function Pumps.spots(add: (kind: string, a: number, b: number, yaw: number, close: number?, make: () -> Out, y: number?) -> any)
	local mid = (Pumps.A0 + Pumps.DECK.a1) / 2
	add("highroad", mid, Pumps.B, 0, 260, function()
		local out = Pumps.fixed()
		for _, p in out do
			p.u -= mid
		end
		return out
	end, 0).wide = true
	for i = 1, Pumps.PIECES do
		add("ram", Pumps.pieceAt(i), Pumps.B, 0, 240, Pumps.sleeve)
	end
	local Y = Pumps.YARD
	add("pumpyard", (Y.a0 + Y.a1) / 2, (Y.b0 + Y.b1) / 2, 0, 230, function()
		local out: Out = {}
		local u, v = (Y.a1 - Y.a0) / 2, (Y.b1 - Y.b0) / 2
		F.slab(out, "YardFloor", -u, u, -v, v, 0, 1.4, "#7d959a", "Cobblestone")
		for s = -1, 1, 2 do
			F.slab(out, "YardEdge", s * u, s * (u + 1), -v - 1, v + 1, 0.24, 1.6, "#a5b4b1", "Limestone")
		end
		F.slab(out, "YardEdge", -u, u, -v - 1, -v, 0.24, 1.6, "#a5b4b1", "Limestone")
		-- The pressure board, over the middle pump.
		local bu, bv = Pumps.BOARD.a - (Y.a0 + Y.a1) / 2, Pumps.BOARD.b - (Y.b0 + Y.b1) / 2
		for s = -1, 1, 2 do
			post(out, "PressurePost", bu + s * 13.4, 0, bv, Pumps.BOARD.y + 3.4, 1, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
			box(out, "PressureBall", "Ball", bu + s * 13.4, Pumps.BOARD.y + 4.2, bv, 2.2, 2.2, 2.2, F.WARM, "Neon", { lod = "both", light = { range = 44, brightness = 1, colour = F.WARM } })
		end
		Places.board(out, bu, Pumps.BOARD.y + 1.2, bv + 0.4, 25, 3.2, "LEVEL THE ROAD", PI)
		box(out, "PressurePlate", "Block", bu, Pumps.BOARD.y - 1.9, bv + 0.2, 25, 2.4, 0.5, "#123039", "Metal", { lod = "both" })
		F.lantern(out, -u + 3, 0, v - 3, 0, true)
		F.lantern(out, u - 3, 0, v - 3, 0, true)
		F.reef(out, -u + 5, 0, -v + 5, 1910, 3, 3, 1.1)
		F.reef(out, u - 5, 0, -v + 5, 1920, 3, 3, 1.1)
		return out
	end, 0.02).wide = true
	for k = 1, #Pumps.LIFTS do
		local a, b = Pumps.pumpAt(k)
		add("pump", a, b, 0, 200, function()
			return Pumps.pump(k)
		end, 0.03)
	end
end

return Pumps
