--!strict
-- Snowcrest Peaks' two lifts, free for everyone and always turning:
--   the Halfway Chair    red four-seat chairs from the village up to Halfway Station (Edelweiss Glide)
--   the Halvard Gondola  closed cabins from the village up to Mount Halvard's summit (the Summit
--                        Cafe, Devil's Drop)
--
-- Where everything on a lift is follows from the clock alone (Lifts.car): every player's screen
-- puts the same chair in the same place from the server's time, and nothing has to be sent.
-- client/SnowLifts draws the chairs and cabins and seats you on one; the towers, the cables and the
-- four stations are spots for client/Farmland.
--
-- A lift's own frame: s along the line from its bottom wheel (0) to its top wheel (len), w across
-- it. The up side runs at w = +gauge, the down side at w = -gauge, half circles round the wheels.
-- (Seen from the bottom looking up the hill the up side is on the left: +w is a frame's +x.)
--
-- Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Snow = shared("Snowcrest")
local Kit = shared("IslandKit")

local Lifts = {}

type Piece = { [string]: any }
type Out = { Piece }
type Spot = { x: number, y: number, z: number, yaw: number, make: (() -> { Piece })?, city: boolean?, wide: boolean?, kind: string }

local HALF_PI = math.pi / 2
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod

local SNOW, ICICLE = "#f4f7fa", "#cfeaf7"
local STEEL, STEEL_DARK, IRON = "#8f9aa3", "#59636b", "#2a3036"
local GALV = "#aab4bb"
local TIMBER, TIMBER_DARK, CREAM = "#7a4e2e", "#4d3221", "#f3ead8"
local STONE = "#8d8f94"
local SIGN, SIGN_TEXT = "#24452f", "#ffe9b0"

export type Lift = {
	key: string,
	name: string,
	top: string, -- where it takes you
	bottom: string,
	color: string,
	gauge: number, -- half the distance between its two sides
	hang: number, -- how far under the cable its floor (the chair's seat) hangs
	speed: number, -- studs a second out on the line
	slow: number, -- ... and through the stations
	gap: number, -- seconds between one chair and the next
	flat: number, -- the cable runs level this far out of each wheel
	towers: { { number } }, -- { s, the cable's height there }
	y0: number, -- the cable's height at the bottom wheel, at the top one
	y1: number,
}

-- (The towers were placed by a search over the slope: off the ski runs, the cable at least 24 studs
-- clear of the snow under a chair and 27 under a cabin; tests/snowlifts checks both.)
Lifts.LIST = {
	{
		key = "chair",
		name = "HALFWAY CHAIR",
		top = "HALFWAY STATION",
		bottom = "ALPENGLOW VILLAGE",
		color = "#c8322b",
		gauge = 7,
		hang = 9.4,
		speed = 21,
		slow = 4.5,
		gap = 5,
		flat = 14,
		towers = { { 90, 103.1 }, { 210, 110.5 }, { 340, 120.1 }, { 470, 155.7 }, { 580, 162.6 }, { 700, 313.6 } },
		y0 = 82,
		y1 = 298,
	},
	{
		key = "gondola",
		name = "HALVARD GONDOLA",
		top = "THE SUMMIT",
		bottom = "ALPENGLOW VILLAGE",
		color = "#1f5f8b",
		gauge = 9,
		hang = 13.4,
		speed = 22,
		slow = 3.6,
		gap = 9,
		flat = 18,
		towers = { { 160, 115.7 }, { 280, 125.2 }, { 430, 148.1 }, { 570, 194.7 }, { 670, 303.3 }, { 820, 469.9 }, { 1030, 758.9 } },
		y0 = 84.5,
		y1 = 752.5,
	},
} :: { Lift }
Lifts.BY_KEY = {} :: { [string]: Lift }
for _, l in Lifts.LIST do
	Lifts.BY_KEY[l.key] = l
end

-- ---- The line ------------------------------------------------------------------------------------

type Shape = {
	u0: number,
	v0: number,
	du: number,
	dv: number,
	len: number,
	loop: number, -- once round, in studs
	at: { { number } }, -- the cable's supports { s, y }, wheel to wheel
	times: { number }, -- seconds to each P_STEP studs round the loop
	round: number, -- once round, in seconds
	cars: number,
	gap: number, -- seconds between cars, evened out so a whole number fits
}
local P_STEP = 2
local EASE = 34 -- studs over which a chair speeds up out of a station
local shapes: { [string]: Shape } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function Lifts.shape(key: string): Shape
	local have = shapes[key]
	if have then
		return have
	end
	local l = Lifts.BY_KEY[key]
	local ends = Snow.LIFTS[key]
	local a, b = ends[1], ends[2]
	local du, dv = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(du * du + dv * dv)
	local at = { { 0, l.y0 }, { l.flat, l.y0 } }
	for _, t in l.towers do
		table.insert(at, t)
	end
	table.insert(at, { len - l.flat, l.y1 })
	table.insert(at, { len, l.y1 })
	local loop = 2 * len + 2 * math.pi * l.gauge
	-- How fast a chair goes, by how far it is from the nearer wheel.
	local function speedAt(p: number): number
		local arc = math.pi * l.gauge
		local s: number
		if p < len then
			s = p
		elseif p < len + arc then
			return l.slow
		elseif p < 2 * len + arc then
			s = 2 * len + arc - p
		else
			return l.slow
		end
		local d = math.min(s, len - s) - l.flat
		return l.slow + (l.speed - l.slow) * smooth(d / EASE)
	end
	local times = { 0 }
	local n = math.ceil(loop / P_STEP)
	for i = 1, n do
		local p = (i - 0.5) * loop / n
		times[i + 1] = times[i] + loop / n / speedAt(p)
	end
	local round = times[n + 1]
	local cars = math.max(1, math.floor(round / l.gap + 0.5))
	local s: Shape = { u0 = a[1], v0 = a[2], du = du / len, dv = dv / len, len = len, loop = loop, at = at, times = times, round = round, cars = cars, gap = round / cars }
	shapes[key] = s
	return s
end

-- The cable's height over s (0 .. len): level through the stations, a little slack between towers.
function Lifts.cable(key: string, s: number): number
	local at = Lifts.shape(key).at
	for i = 2, #at do
		local a, b = at[i - 1], at[i]
		if s <= b[1] or i == #at then
			local d = b[1] - a[1]
			local t = math.clamp((s - a[1]) / d, 0, 1)
			local sag = if d > 30 then d * 0.05 else 0
			return a[2] + (b[2] - a[2]) * t - sag * t * (1 - t)
		end
	end
	return at[#at][2]
end

-- World x, z of (s, w) in a lift's frame.
function Lifts.toWorld(key: string, s: number, w: number): (number, number)
	local g = Lifts.shape(key)
	return Snow.toWorld(g.u0 + g.du * s - g.dv * w, g.v0 + g.dv * s + g.du * w)
end

-- The place `p` studs round the loop (0: the up side over the bottom wheel): s, w, the cable's
-- height, and the way a chair there faces (its angle from straight up the line, toward +w).
function Lifts.round(key: string, p: number): (number, number, number, number)
	local g = Lifts.shape(key)
	local l = Lifts.BY_KEY[key]
	local r = l.gauge
	local arc = math.pi * r
	p %= g.loop
	if p < g.len then
		return p, r, Lifts.cable(key, p), 0
	elseif p < g.len + arc then
		local t = (p - g.len) / r
		return g.len + math.sin(t) * r, math.cos(t) * r, l.y1, -t
	elseif p < 2 * g.len + arc then
		local s = 2 * g.len + arc - p
		return s, -r, Lifts.cable(key, s), math.pi
	end
	local t = (p - 2 * g.len - arc) / r
	return -math.sin(t) * r, -math.cos(t) * r, l.y0, math.pi - t
end

-- How far round the loop a chair is that left the bottom wheel `t` seconds ago.
function Lifts.along(key: string, t: number): number
	local g = Lifts.shape(key)
	t %= g.round
	local lo, hi = 1, #g.times
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if g.times[mid] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local step = g.loop / (#g.times - 1)
	return (lo - 1 + (t - g.times[lo]) / (g.times[hi] - g.times[lo])) * step
end
-- ... and the seconds it takes to get `p` studs round.
function Lifts.timeTo(key: string, p: number): number
	local g = Lifts.shape(key)
	local n = #g.times - 1
	local q = (p % g.loop) / g.loop * n
	local i = math.min(math.floor(q), n - 1)
	return g.times[i + 1] + (g.times[i + 2] - g.times[i + 1]) * (q - i)
end

-- Chair k (1 .. cars) at the server's time `now`: world x, y (its grip on the cable), z, the way it
-- faces (yaw: its own +z), and how far round it is.
function Lifts.car(key: string, k: number, now: number): (number, number, number, number, number)
	local g = Lifts.shape(key)
	local p = Lifts.along(key, now + k * g.gap)
	local s, w, y, turn = Lifts.round(key, p)
	local x, z = Lifts.toWorld(key, s, w)
	return x, y, z, Lifts.yaw(key) + turn, p
end

-- A lift's yaw: +z up the line.
function Lifts.yaw(key: string): number
	local g = Lifts.shape(key)
	return Snow.yawOf(g.du, g.dv)
end

-- ---- Getting on and off --------------------------------------------------------------------------

Lifts.BOARD = 5 -- a chair is boarded this far past its wheel
Lifts.LEAVE = 4 -- ... and left this far short of the other

-- Each lift's two ends, "bottom" and "top": where round the loop you get on there, where riders
-- from the other end get off.
function Lifts.stops(key: string, at: string): (number, number)
	local g = Lifts.shape(key)
	local arc = math.pi * Lifts.BY_KEY[key].gauge
	if at == "bottom" then
		return Lifts.BOARD, 2 * g.len + arc - Lifts.LEAVE
	end
	return g.len + arc + Lifts.BOARD, g.len - Lifts.LEAVE
end

-- The next chair to reach the boarding point at `at`, and the seconds till it does.
function Lifts.nextCar(key: string, at: string, now: number): (number, number)
	local g = Lifts.shape(key)
	local board = Lifts.timeTo(key, (Lifts.stops(key, at)))
	local best, wait = 1, math.huge
	for k = 1, g.cars do
		local t = (board - (now + k * g.gap)) % g.round
		if t < wait then
			best, wait = k, t
		end
	end
	return best, wait
end
-- Seconds a ride takes, boarding to stepping off.
function Lifts.ride(key: string, at: string): number
	local g = Lifts.shape(key)
	local on = Lifts.stops(key, at)
	local _, off = Lifts.stops(key, if at == "bottom" then "top" else "bottom")
	return (Lifts.timeTo(key, off) - Lifts.timeTo(key, on)) % g.round
end

-- Where riders stand to get on at an end, and where they're set down there: s, w, and the way they
-- face (from straight up the line).
function Lifts.stand(key: string, at: string, off: boolean?): (number, number, number)
	local l = Lifts.BY_KEY[key]
	local g = Lifts.shape(key)
	local out = l.gauge + (if key == "chair" then 6.5 else 6.6)
	if at == "bottom" then
		return if off then 0 else Lifts.BOARD, if off then -out else out, if off then math.pi else 0
	end
	return if off then g.len else g.len - Lifts.BOARD, if off then out else -out, if off then 0 else math.pi
end

-- The floor of an end's station (world y).
Lifts.DECK = 0.5
function Lifts.floor(key: string, at: string): number
	if at == "bottom" then
		return Snow.VILLAGE.y + Lifts.DECK
	end
	return Snow.PADS[if key == "chair" then "halfway" else "summit"].y + Lifts.DECK
end

-- ---- The chairs and the cabins -------------------------------------------------------------------

-- Each drawn in its own frame: the grip on the cable at the middle, +z the way it goes. Seats:
-- { x, y (the seat's top), z, turn (0: facing the way it goes) }.
Lifts.SEATS = {
	chair = { { -3.15, -9.4, 0.2, 0 }, { -1.05, -9.4, 0.2, 0 }, { 1.05, -9.4, 0.2, 0 }, { 3.15, -9.4, 0.2, 0 } },
	gondola = { { -1.7, -11.2, -2.35, 0 }, { 0, -11.2, -2.35, 0 }, { 1.7, -11.2, -2.35, 0 }, { -1.7, -11.2, 2.35, math.pi }, { 0, -11.2, 2.35, math.pi }, { 1.7, -11.2, 2.35, math.pi } },
} :: { [string]: { { number } } }

local function chairPieces(num: number): { Piece }
	local out: Out = {}
	local red = "#c8322b"
	-- The grip and the arm, swept back behind the seat.
	box(out, "Grip", "Block", 0, -0.05, 0, 0.7, 0.7, 1.7, IRON, "Metal", { lod = "both" })
	box(out, "GripJaw", "Cylinder", 0, 0.25, 0, 0.5, 0.75, 0.75, STEEL, "Metal", { lod = "near" })
	rod(out, "Arm", { 0, -0.2, 0 }, { 0, -2.6, -1.9 }, 0.34, GALV, "Metal", { lod = "both" })
	rod(out, "Arm", { 0, -2.5, -1.85 }, { 0, -6.2, -1.9 }, 0.34, GALV, "Metal", { lod = "both" })
	rod(out, "TopBar", { -4.35, -6.2, -1.9 }, { 4.35, -6.2, -1.9 }, 0.36, GALV, "Metal", { lod = "both" })
	for _, e in { -1, 1 } do
		rod(out, "SideBar", { e * 4.35, -6.2, -1.9 }, { e * 4.35, -9.8, -1.05 }, 0.3, GALV, "Metal", { lod = "both" })
		rod(out, "SideBar", { e * 4.35, -9.8, -1.05 }, { e * 4.35, -9.8, 1.1 }, 0.3, GALV, "Metal", { lod = "near" })
		rod(out, "ArmRest", { e * 4.35, -8.3, -1.4 }, { e * 4.35, -8.3, 0.7 }, 0.26, IRON, "Metal", { lod = "near" })
		rod(out, "ArmPost", { e * 4.35, -8.3, 0.7 }, { e * 4.35, -9.8, 0.9 }, 0.2, GALV, "Metal", { lod = "fine" })
	end
	box(out, "SeatPan", "Block", 0, -9.86, 0, 8.6, 0.22, 2.2, IRON, "Metal", { lod = "both" })
	box(out, "BackPan", "Block", 0, -8.15, -1.36, 8.6, 2.5, 0.2, IRON, "Metal", { lod = "both", rx = -0.22 })
	for k = 0, 3 do
		local x = -3.15 + k * 2.1
		box(out, "SeatPad", "Block", x, -9.58, 0.05, 1.95, 0.36, 2.1, red, "Leather", { lod = "near" })
		box(out, "SeatRoll", "Cylinder", x, -9.6, 1.08, 1.95, 0.4, 0.4, red, "Leather", { lod = "near" })
		box(out, "BackPad", "Block", x, -8.1, -1.18, 1.95, 2.3, 0.26, red, "Leather", { lod = "near", rx = -0.22 })
	end
	-- The number on its back, and the safety bar swung up over the riders' heads.
	box(out, "ChairNumber", "Block", 0, -8.15, -1.52, 2.4, 1.5, 0.06, "#1d2b36", "Metal", { lod = "near", rx = -0.22, text = tostring(num), tc = "#ffffff", font = "LuckiestGuy" })
	rod(out, "SafetyBar", { -3.9, -5.4, 0.6 }, { 3.9, -5.4, 0.6 }, 0.22, "#f2c14e", "Metal", { lod = "near" })
	for _, e in { -1, 1 } do
		rod(out, "SafetyArm", { e * 3.9, -6.2, -1.9 }, { e * 3.9, -5.4, 0.6 }, 0.2, "#f2c14e", "Metal", { lod = "near" })
	end
	return out
end

Lifts.CABINS = { "#c8322b", "#1f5f8b", "#2f7d4f", "#e0a12c" }
local function cabinPieces(num: number): { Piece }
	local out: Out = {}
	local c = Lifts.CABINS[(num - 1) % #Lifts.CABINS + 1]
	local F, W, D = -13.4, 7, 7.4 -- the floor's top; across; along
	local top = F + 7.6
	box(out, "Grip", "Block", 0, -0.05, 0, 0.8, 0.8, 2.2, IRON, "Metal", { lod = "both" })
	for _, e in { -1, 1 } do
		box(out, "GripWheel", "Cylinder", 0, 0.45, e * 0.8, 0.4, 0.8, 0.8, STEEL, "Metal", { lod = "near" })
	end
	rod(out, "Hanger", { 0, -0.3, 0 }, { 0, top + 0.9, 0 }, 0.42, GALV, "Metal", { lod = "both" })
	box(out, "HangerFoot", "Block", 0, top + 0.95, 0, 1.4, 0.5, 4.4, STEEL_DARK, "Metal", { lod = "near" })
	-- The body: floor, sills, corner posts, big windows, a rounded roof.
	box(out, "CabinFloor", "Block", 0, F - 0.2, 0, W, 0.4, D, "#3a4148", "DiamondPlate", { lod = "both" })
	box(out, "CabinSkirt", "Block", 0, F - 0.5, 0, W - 1, 0.4, D - 1, IRON, "Metal", { lod = "near" })
	for _, e in { -1, 1 } do
		-- (Ends across, sides along; the sides split by the doors on the platform's side.)
		box(out, "CabinPanel", "Block", 0, F + 1.4, e * (D / 2 - 0.1), W, 2.8, 0.2, c, "SmoothPlastic", { lod = "both" })
		box(out, "CabinGlass", "Block", 0, F + 4.75, e * (D / 2 - 0.12), W - 0.6, 3.9, 0.12, "#a9cfe0", "Glass", { lod = "both", t = 0.62 })
		box(out, "CabinPanel", "Block", e * (W / 2 - 0.1), F + 1.4, 0, 0.2, 2.8, D - 0.4, c, "SmoothPlastic", { lod = "both" })
		box(out, "CabinGlass", "Block", e * (W / 2 - 0.12), F + 4.75, 0, 0.12, 3.9, D - 0.6, "#a9cfe0", "Glass", { lod = "both", t = 0.62 })
		box(out, "CabinStripe", "Block", e * (W / 2 + 0.02), F + 2.55, 0, 0.06, 0.34, D - 0.4, CREAM, "SmoothPlastic", { lod = "near" })
		box(out, "CabinStripe", "Block", 0, F + 2.55, e * (D / 2 + 0.02), W - 0.4, 0.34, 0.06, CREAM, "SmoothPlastic", { lod = "near" })
		box(out, "DoorSeam", "Block", e * (W / 2 + 0.02), F + 3.5, 0, 0.07, 6.6, 0.14, IRON, "SmoothPlastic", { lod = "near" })
		for _, f in { -1, 1 } do
			box(out, "DoorEdge", "Block", e * (W / 2 + 0.01), F + 3.5, f * 1.75, 0.05, 6.6, 0.12, STEEL_DARK, "SmoothPlastic", { lod = "fine" })
			post(out, "CabinPost", e * (W / 2 - 0.12), F, f * (D / 2 - 0.12), 7, 0.42, STEEL_DARK, "Metal", { lod = "near" })
			-- (Skis stand in the racks by each door.)
			box(out, "SkiRack", "Block", e * (W / 2 + 0.32), F + 1.5, f * 2.6, 0.5, 0.9, 1.3, IRON, "Metal", { lod = "near" })
		end
		-- The benches at each end, their pads.
		box(out, "Bench", "Block", 0, F + 1, e * 2.75, W - 0.8, 1.9, 1.5, STEEL_DARK, "Metal", { lod = "near" })
		box(out, "BenchPad", "Block", 0, F + 2.05, e * 2.65, W - 0.8, 0.3, 1.7, "#2c3e50", "Leather", { lod = "near" })
	end
	box(out, "CabinHead", "Block", 0, F + 6.85, 0, W, 0.5, D, c, "SmoothPlastic", { lod = "both" })
	box(out, "CabinRoof", "Block", 0, F + 7.3, 0, W - 0.7, 0.6, D - 0.7, CREAM, "SmoothPlastic", { lod = "both" })
	for _, e in { -1, 1 } do
		box(out, "RoofRound", "Cylinder", e * (W / 2 - 0.42), F + 7.12, 0, D - 0.4, 0.8, 0.8, CREAM, "SmoothPlastic", { lod = "near", ry = HALF_PI })
	end
	box(out, "CabinNumber", "Block", 0, F + 1.35, -(D / 2 + 0.04), 2.6, 1.7, 0.06, "#1d2b36", "SmoothPlastic", { lod = "near", text = tostring(num), tc = "#ffffff", font = "LuckiestGuy" })
	return out
end

-- One chair's or cabin's pieces (num: its number, on its back).
function Lifts.carPieces(key: string, num: number): { Piece }
	return if key == "chair" then chairPieces(num) else cabinPieces(num)
end

-- ---- The towers ----------------------------------------------------------------------------------

-- A tower in the line's frame at the ground, its cable h over it: a concrete foot, a round steel
-- mast, a crossarm with a train of wheels under each cable, a ladder and a catwalk, its number.
local function tower(l: Lift, h: number, num: number): { Piece }
	local out: Out = {}
	local g = l.gauge
	local wide = if l.key == "chair" then 2.6 else 3.4
	post(out, "TowerFoot", 0, -5, 0, 7.4, wide + 3, "#9a9da1", "Concrete", { lod = "both", solid = true })
	post(out, "TowerFootSnow", 0, 2.4, 0, 0.5, wide + 2.7, SNOW, "Snow", { lod = "near" })
	post(out, "TowerMast", 0, 2, 0, h - 1, wide, GALV, "Metal", { lod = "both", solid = true })
	for k = 1, math.floor(h / 13) do
		post(out, "TowerFlange", 0, k * 13, 0, 0.5, wide + 0.7, STEEL, "Metal", { lod = "near" })
	end
	for k = 0, 5 do
		local t = k / 6 * math.pi * 2
		post(out, "TowerBolt", math.sin(t) * (wide / 2 + 0.55), 2.9, math.cos(t) * (wide / 2 + 0.55), 0.4, 0.4, STEEL_DARK, "Metal", { lod = "fine" })
	end
	-- The arm, its brace, and snow along it.
	box(out, "TowerArm", "Block", 0, h + 1.5, 0, 2 * g + 3, 1.1, 1.5, l.color, "Metal", { lod = "both" })
	box(out, "TowerArmSnow", "Block", 0, h + 2.2, 0, 2 * g + 2.6, 0.35, 1.4, SNOW, "Snow", { lod = "near" })
	for _, e in { -1, 1 } do
		span(out, "TowerBrace", "Block", { e * wide * 0.4, h - 3.4, 0 }, { e * g * 0.72, h + 1.2, 0 }, 0.55, 0.55, l.color, "Metal", { lod = "near" })
		-- The wheel train: a beam on a hinge, six wheels, the cable over them.
		box(out, "WheelHinge", "Block", e * (g - 1), h + 0.5, 0, 0.9, 1.6, 1.1, IRON, "Metal", { lod = "near" })
		box(out, "WheelBeam", "Block", e * (g - 0.75), h - 0.55, 0, 0.35, 0.55, 8.6, STEEL_DARK, "Metal", { lod = "near" })
		for k = 0, 5 do
			local wheel = box(out, "LineWheel", "Cylinder", e * g, h - 0.6, -3.75 + k * 1.5, 0.45, 1.05, 1.05, IRON, "SmoothPlastic", { lod = "near" })
			wheel.ry = 0
			box(out, "LineWheelCap", "Cylinder", e * g, h - 0.6, -3.75 + k * 1.5, 0.52, 0.5, 0.5, l.color, "Metal", { lod = "fine" })
		end
		-- The catwalk outside each train.
		box(out, "Catwalk", "Block", e * (g - 2.1), h - 1.7, 0, 1.2, 0.16, 8.4, STEEL, "DiamondPlate", { lod = "near" })
		rod(out, "CatwalkRail", { e * (g - 2.7), h + 0.7, -4.1 }, { e * (g - 2.7), h + 0.7, 4.1 }, 0.14, "#f2c14e", "Metal", { lod = "fine" })
		for k = -1, 1 do
			post(out, "CatwalkPost", e * (g - 2.7), h - 1.7, k * 4, 2.4, 0.14, "#f2c14e", "Metal", { lod = "fine" })
		end
	end
	-- The ladder down its back.
	local lz = -(wide / 2 + 0.45)
	for _, e in { -1, 1 } do
		box(out, "LadderRail", "Block", e * 0.6, h / 2 + 1.2, lz, 0.14, h - 4, 0.14, STEEL_DARK, "Metal", { lod = "near" })
	end
	for k = 0, math.floor((h - 5) / 1.8) do
		box(out, "LadderRung", "Block", 0, 3.6 + k * 1.8, lz, 1.2, 0.12, 0.12, STEEL_DARK, "Metal", { lod = "fine" })
	end
	-- Its number, facing down the hill to the riders coming up.
	box(out, "TowerNumber", "Block", 0, math.min(h - 6, 17), -(wide / 2 + 0.85), 2.6, 2.6, 0.2, SIGN, "Metal", { lod = "near", text = tostring(num), tc = SIGN_TEXT, font = "LuckiestGuy" })
	-- A pad round the mast, for anyone who skis too close.
	post(out, "TowerPad", 0, 2.6, 0, 4.4, wide + 0.9, "#e0752c", "Fabric", { lod = "near" })
	post(out, "TowerPadBand", 0, 4.4, 0, 0.5, wide + 0.96, "#fbf5ea", "Fabric", { lod = "fine" })
	return out
end

-- ---- The stations --------------------------------------------------------------------------------

-- The big wheel the cable goes round, flat, its spokes; at the origin, its rim at height y.
local function bullwheel(out: Out, y: number, r: number, c: string)
	local n = 20
	for k = 0, n - 1 do
		local t = (k + 0.5) / n * math.pi * 2
		box(out, "BullRim", "Block", math.sin(t) * (r - 0.35), y, math.cos(t) * (r - 0.35), 2 * r * math.tan(math.pi / n) + 0.1, 0.7, 0.6, c, "Metal", { lod = "both", ry = t })
	end
	for k = 0, 7 do
		local t = k / 8 * math.pi * 2
		span(out, "BullSpoke", "Block", { math.sin(t) * 1.1, y, math.cos(t) * 1.1 }, { math.sin(t) * (r - 0.6), y, math.cos(t) * (r - 0.6) }, 0.5, 0.4, CREAM, "Metal", { lod = "near" })
	end
	post(out, "BullHub", 0, y - 0.8, 0, 1.6, 2.6, IRON, "Metal", { lod = "both" })
	post(out, "BullShaft", 0, y + 0.4, 0, 2.4, 1, STEEL, "Metal", { lod = "near" })
end

-- Rope posts along a -> b (x, z each).
local function ropeLine(out: Out, a: { number }, b: { number }, n: number)
	local prev: { number }? = nil
	for k = 0, n do
		local t = k / n
		local x, z = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
		post(out, "QueuePost", x, 0.4, z, 3.4, 0.3, IRON, "Metal", { lod = "near", solid = true })
		box(out, "QueueKnob", "Ball", x, 4, z, 0.5, 0.5, 0.5, "#f2c14e", "Metal", { lod = "fine" })
		if prev then
			local mx, mz = (prev[1] + x) / 2, (prev[2] + z) / 2
			rod(out, "QueueRope", { prev[1], 3.5, prev[2] }, { mx, 2.8, mz }, 0.18, "#c8322b", "Fabric", { lod = "near" })
			rod(out, "QueueRope", { mx, 2.8, mz }, { x, 3.5, z }, 0.18, "#c8322b", "Fabric", { lod = "near" })
		end
		prev = { x, z }
	end
end

-- A sign on two posts at (x, z), its face to -z (turned by `turn`): a heading and a line under it.
local function standSign(out: Out, x: number, z: number, turn: number, w: number, head: string, line: string, c: string)
	local ca, sa = math.cos(turn), math.sin(turn)
	local function put(n: string, lx: number, y: number, lz: number, pw: number, ph: number, pd: number, col: string, m: string, extra: any)
		local p = box(out, n, "Block", x + lx * ca + lz * sa, y, z - lx * sa + lz * ca, pw, ph, pd, col, m, extra)
		p.ry = turn
		return p
	end
	for _, e in { -1, 1 } do
		put("SignPost", e * (w / 2 + 0.3), 4.5, 0, 0.6, 9, 0.6, TIMBER, "Wood", { lod = "near", solid = true })
	end
	put("SignFrame", 0, 6.6, 0, w + 0.1, 4.6, 0.35, TIMBER_DARK, "Wood", { lod = "near" })
	-- (Read from both sides: you walk up to it from one and come off the lift on the other.)
	for _, f in { -1, 1 } do
		local head1 = put("SignHead", 0, 7.55, f * 0.22, w, 2.3, 0.14, c, "Wood", { lod = "near", text = head, tc = "#ffffff", font = "LuckiestGuy" })
		local line1 = put("SignLine", 0, 5.35, f * 0.22, w, 1.7, 0.14, "#1d2b36", "Wood", { lod = "near", text = line, tc = SIGN_TEXT, font = "LuckiestGuy" })
		if f == 1 then
			head1.ry, line1.ry = turn + math.pi, turn + math.pi
		end
	end
	put("SignSnow", 0, 9.1, 0, w + 1.5, 0.4, 0.9, SNOW, "Snow", { lod = "near" })
end

-- The operator's cabin beside a station, its window toward the line (toward -x * side).
local function operator(out: Out, x: number, z: number, side: number, c: string)
	box(out, "BoothFloor", "Block", x, 0.45, z, 8, 0.5, 9, STONE, "Slate", { lod = "near", solid = true })
	box(out, "BoothBase", "Block", x, 2.4, z, 7, 3.6, 8, TIMBER, "WoodPlanks", { lod = "both", solid = true })
	box(out, "BoothGlass", "Block", x, 6, z, 6.7, 3.7, 7.7, "#a9cfe0", "Glass", { lod = "both", t = 0.45 })
	for _, e in { -1, 1 } do
		for _, f in { -1, 1 } do
			box(out, "BoothPost", "Block", x + e * 3.3, 6, z + f * 3.8, 0.5, 3.8, 0.5, CREAM, "Wood", { lod = "near" })
		end
		box(out, "BoothSill", "Block", x + e * 3.5, 4.25, z, 0.4, 0.35, 8.3, CREAM, "Wood", { lod = "near" })
		box(out, "BoothSill", "Block", x, 4.25, z + e * 4, 7.3, 0.35, 0.4, CREAM, "Wood", { lod = "near" })
	end
	-- Inside: the desk, its lit buttons, a stool, a lamp.
	box(out, "BoothDesk", "Block", x - side * 2.2, 4.4, z, 1.8, 0.3, 6.4, TIMBER_DARK, "Wood", { lod = "near" })
	box(out, "BoothPanel", "Block", x - side * 2.6, 4.85, z, 0.7, 0.7, 3.4, "#394750", "Metal", { lod = "near", rz = side * 0.4 })
	for k, col in { "#ff5252", "#69f0ae", "#ffd54f" } do
		box(out, "PanelButton", "Ball", x - side * 2.35, 5.25, z - 1.8 + k * 0.9, 0.3, 0.3, 0.3, col, "Neon", { lod = "fine" })
	end
	box(out, "BoothRoof", "Block", x, 8.05, z, 8.6, 0.5, 9.8, c, "WoodPlanks", { lod = "both" })
	box(out, "BoothSnow", "Block", x, 8.65, z, 8.2, 0.8, 9.4, SNOW, "Snow", { lod = "both" })
	box(out, "BoothSnowRound", "Cylinder", x, 8.75, z - 4.6, 8.2, 0.8, 0.8, SNOW, "Snow", { lod = "near" })
	for k = 0, 4 do
		local ih = 0.6 + 0.8 * Kit.hash(k + 3, side + 5)
		box(out, "Icicle", "Wedge", x - 3.4 + k * 1.7, 7.8 - ih / 2, z - 4.8, 0.3, ih, 0.3, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
	end
end

-- The chairlift's end: a long rounded housing on two masts over the wheel, ramps under the chairs.
-- Frame: the wheel over the origin, +z out along the line. upX: which side goes up the hill.
Lifts.WORDS = {
	chair = { bottom = { "HALFWAY CHAIR", "FREE RIDE" }, top = { "HALFWAY STATION", "CHAIR TO VILLAGE" } },
	gondola = { bottom = { "HALVARD GONDOLA", "FREE TO THE SUMMIT" }, top = { "MOUNT HALVARD", "GONDOLA TO VILLAGE" } },
}
local function chairStation(l: Lift, at: string): { Piece }
	local out: Out = {}
	local g = l.gauge
	local Y = (if at == "bottom" then l.y0 - Snow.VILLAGE.y else l.y1 - Snow.PADS.halfway.y) -- the cable over the pad
	-- The deck: packed snow with rubber mats where people wait, a kerb round it.
	box(out, "StationDeck", "Block", 0, -0.6, 3, 2 * g + 20, 2.2, 38, "#d9e2e8", "Snow", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		box(out, "StationMat", "Block", e * g, 0.54, 4, 9.2, 0.1, 28, "#2f353b", "SmoothPlastic", { lod = "near" })
		box(out, "LoadLine", "Block", e * g, 0.6, if e == 1 then 8.6 else 1, 9.2, 0.06, 0.6, "#ffd23f", "SmoothPlastic", { lod = "near" })
		for _, f in { -1, 1 } do
			box(out, "MatEdge", "Block", e * g + f * 4.75, 0.6, 4, 0.3, 0.2, 28, "#e0752c", "SmoothPlastic", { lod = "near" })
		end
	end
	-- The masts and the housing they carry.
	for _, z in { -1.2, 14 } do
		box(out, "MastFoot", "Block", 0, 1, z, 4.6, 1.6, 4.6, "#9a9da1", "Concrete", { lod = "both", solid = true })
		box(out, "Mast", "Block", 0, (Y + 2) / 2 + 0.8, z, 2.2, Y + 0.6, 2.2, STEEL_DARK, "Metal", { lod = "both", solid = true })
	end
	bullwheel(out, Y, g, IRON)
	local HW, HL, hy = 2 * g + 1.6, 36, Y + 3.4
	box(out, "Housing", "Block", 0, hy, 5, HW, 3.4, HL, l.color, "SmoothPlastic", { lod = "both" })
	for _, e in { -1, 1 } do
		box(out, "HousingSide", "Cylinder", e * HW / 2, hy, 5, HL, 3.4, 3.4, l.color, "SmoothPlastic", { lod = "both", ry = HALF_PI })
		box(out, "HousingBand", "Block", e * (HW / 2 + 1.72), hy, 5, 0.1, 0.5, HL - 0.4, CREAM, "SmoothPlastic", { lod = "near" })
		for k = 0, 3 do
			box(out, "HousingVent", "Block", e * (HW / 2 + 1.3), hy + 1.05, -7 + k * 8, 0.9, 0.5, 4, "#8f211c", "Metal", { lod = "near" })
		end
	end
	-- (Its ends rounded: half a drum on each, the wheel's shape.)
	for _, f in { -1, 1 } do
		local z = 5 + f * HL / 2
		box(out, "HousingEnd", "Block", 0, hy, z + f * 0.5, HW, 3.2, 1.4, CREAM, "SmoothPlastic", { lod = "both" })
		box(out, "HousingEndRound", "Cylinder", 0, hy, z + f * 1.1, HW, 3.2, 3.2, CREAM, "SmoothPlastic", { lod = "near" })
	end
	box(out, "HousingSnow", "Block", 0, hy + 1.95, 5, HW + 1, 0.8, HL + 1.4, SNOW, "Snow", { lod = "both" })
	box(out, "HousingSnow", "Block", 0, hy + 2.45, 5.6, HW - 3, 0.7, HL - 4, SNOW, "Snow", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "HousingSnowEdge", "Cylinder", e * (HW / 2 + 0.5), hy + 1.95, 5, HL + 1.2, 0.8, 0.8, SNOW, "Snow", { lod = "near", ry = HALF_PI })
		-- (The guide rail each chair's arm runs along, under the housing.)
		box(out, "GuideRail", "Block", e * g, Y + 1.1, 6, 0.5, 0.5, 30, STEEL, "Metal", { lod = "near" })
		for k = 0, 7 do
			box(out, "GuideTyre", "Cylinder", e * (g - 0.9), Y + 0.9, -6 + k * 3.4, 0.5, 1.3, 1.3, IRON, "SmoothPlastic", { lod = "fine" })
		end
	end
	-- Lamps under it over the ramps.
	for _, e in { -1, 1 } do
		for k = 0, 1 do
			box(out, "HousingLamp", "Block", e * (g - 2.6), hy - 1.75, -1 + k * 11, 0.7, 0.16, 5, "#fff1d0", "SmoothPlastic", { lod = "near", lamp = "#ffe2a8" })
		end
	end
	-- Its name on the back of the housing (to people walking up) and over the line, words each way.
	local words = Lifts.WORDS.chair[at]
	local nameW = HW + 1.4
	box(out, "StationSignFrame", "Block", 0, hy + 4.6, 5 - HL / 2 - 1.6, nameW + 0.8, 4.4, 0.5, TIMBER_DARK, "Wood", { lod = "both" })
	box(out, "StationSign", "Block", 0, hy + 4.6, 5 - HL / 2 - 1.95, nameW, 3.7, 0.2, SIGN, "Wood", { lod = "both", text = words[1], tc = SIGN_TEXT, font = "LuckiestGuy" })
	local back = box(out, "StationSign", "Block", 0, hy + 4.6, 5 - HL / 2 - 1.25, nameW, 3.7, 0.2, SIGN, "Wood", { lod = "near", text = words[1], tc = SIGN_TEXT, font = "LuckiestGuy" })
	back.ry = math.pi
	box(out, "StationSignSnow", "Block", 0, hy + 7, 5 - HL / 2 - 1.6, nameW + 1.2, 0.5, 1, SNOW, "Snow", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "StationSignPost", "Block", e * (nameW / 2 - 1.6), hy + 2, 5 - HL / 2 - 1.6, 0.6, 1.6, 0.6, TIMBER_DARK, "Wood", { lod = "near" })
	end
	-- The operator on the boarding side, the queue behind it.
	local on = 1 -- (both ends board on +x of their own frame)
	operator(out, on * (g + 14.5), 9, on, l.color)
	ropeLine(out, { on * (g - 4.6), -12 }, { on * (g - 4.6), -26 }, 3)
	ropeLine(out, { on * (g + 4.6), -12 }, { on * (g + 4.6), -26 }, 3)
	standSign(out, on * (g + 11), -13, 0, 11, words[2], if at == "bottom" then "TO EDELWEISS GLIDE" else "OR SKI IT FROM HERE", l.color)
	return out
end

-- The gondola's end: a big timber hall, open at both gables, the wheel under its rafters.
-- (Same frame. The cabins come round inside it.)
local function gondolaHall(l: Lift, at: string): { Piece }
	local out: Out = {}
	local g = l.gauge
	local Y = (if at == "bottom" then l.y0 - Snow.VILLAGE.y else l.y1 - Snow.PADS.summit.y)
	local W, z0, z1, H = 2 * g + 26, -20, 24, 19
	local D, zc = z1 - z0, (z0 + z1) / 2
	box(out, "HallPlinth", "Block", 0, -1.1, zc, W + 3, 3, D + 3, STONE, "Cobblestone", { lod = "both", solid = true })
	-- The floor: planks, the cabins' loop let into it as a dark track.
	for k = 0, 10 do
		box(out, "HallFloor", "Block", 0, 0.5, z0 + (k + 0.5) * D / 11, W, 0.24, D / 11 - 0.08, if k % 2 == 0 then "#9b7a55" else "#a78560", "WoodPlanks", { lod = "near" })
	end
	for _, e in { -1, 1 } do
		box(out, "CabinTrack", "Block", e * g, 0.66, z1 / 2, 7.6, 0.1, z1, "#3a4046", "DiamondPlate", { lod = "near" })
		for _, f in { -1, 1 } do
			box(out, "TrackEdge", "Block", e * g + f * 3.95, 0.68, z1 / 2, 0.3, 0.14, z1, "#ffd23f", "SmoothPlastic", { lod = "near" })
		end
	end
	-- (Round the wheel: flat discs, each a hair over the last.)
	for k, d in { { 2 * g + 8.2, "#ffd23f", "SmoothPlastic" }, { 2 * g + 7.6, "#3a4046", "DiamondPlate" }, { 2 * g - 7.6, "#ffd23f", "SmoothPlastic" }, { 2 * g - 8.2, "#9b7a55", "WoodPlanks" } } :: { { any } } do
		post(out, "CabinRing", 0, 0.55 + k * 0.03, 0, 0.1, d[1], d[2], d[3], { lod = "near" })
	end
	-- Posts, beams and glass along both sides; stone up to the sill.
	local bays = 5
	for _, e in { -1, 1 } do
		local x = e * W / 2
		-- (On +x one bay is left open: the side door, to the cafe up on the summit.)
		for _, r in if e > 0 then { { z0, z0 + D / bays }, { z0 + 2 * D / bays, z1 } } else { { z0, z1 } } do
			local rm, rl = (r[1] + r[2]) / 2, r[2] - r[1]
			box(out, "HallSill", "Block", x, 2.1, rm, 1.2, 3.4, rl, STONE, "Cobblestone", { lod = "both", solid = true })
			box(out, "HallSillCap", "Block", x, 3.95, rm, 1.7, 0.35, rl + 0.4, "#5b5d61", "Slate", { lod = "near" })
			box(out, "HallGlass", "Block", x, 9.6, rm, 0.3, 11, rl - 0.6, "#a9cfe0", "Glass", { lod = "both", t = 0.55, solid = true })
		end
		box(out, "HallTransom", "Block", x, 10.2, zc, 0.6, 0.5, D, TIMBER, "Wood", { lod = "near" })
		box(out, "HallPlate", "Block", x, 16.6, zc, 1.6, 3.2, D + 2, TIMBER, "Wood", { lod = "both" })
		for k = 0, bays do
			local z = z0 + k * D / bays
			box(out, "HallPost", "Block", x, 9, z, 1.6, 17.6, 1.6, TIMBER, "Wood", { lod = "both", solid = true })
			box(out, "HallPostFoot", "Block", x, 1.4, z, 2.3, 2.2, 2.3, STONE, "Slate", { lod = "near" })
			-- (A knee brace up to its tie beam.)
			span(out, "HallKnee", "Block", { x - e * 0.6, 13, z }, { x - e * 5.4, 17.7, z }, 0.8, 0.8, TIMBER_DARK, "Wood", { lod = "near" })
			box(out, "HallTie", "Block", 0, 18.3, z, W, 1.2, 1.1, TIMBER, "Wood", { lod = "both" })
		end
	end
	-- The roof: a steep gable along the line, snow lying thick on it, rafters under.
	local half, rise = W / 2 + 4, 13
	local len, ang = math.sqrt(half * half + rise * rise), math.atan2(rise, half)
	local RL = D + 9
	for _, e in { -1, 1 } do
		box(out, "HallRoof", "Block", e * half / 2, H + rise / 2, zc, len + 0.4, 0.8, RL, "#3f4a45", "WoodPlanks", { lod = "both", rz = -e * ang })
		box(out, "HallRoofSnow", "Block", e * (half / 2 - 0.2), H + rise / 2 + 1, zc, len - 0.4, 1.2, RL - 0.6, SNOW, "Snow", { lod = "both", rz = -e * ang })
		box(out, "HallEaveSnow", "Cylinder", e * (half - 0.3), H + 0.75, zc, RL - 0.8, 1.4, 1.4, SNOW, "Snow", { lod = "near", ry = HALF_PI })
		for k = 0, 11 do
			local ih = 0.9 + 1.9 * Kit.hash(k + 21, e + 9)
			box(out, "Icicle", "Wedge", e * (half - 0.3), H + 0.1 - ih / 2, z0 - 3 + k * (RL - 3) / 11, 0.35, ih, 0.35, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
		end
		for k = 0, bays do
			-- (The end ones just inside the gables.)
			local z = math.clamp(z0 + k * D / bays, z0 + 1, z0 + D - 1)
			span(out, "HallRafter", "Block", { 0, H + rise - 0.9, z }, { e * (half - 1), H - 0.4, z }, 0.8, 1, TIMBER_DARK, "Wood", { lod = "near" })
		end
		-- Each gable: boards stepping up under the roof, bargeboards, the opening under it.
		local zg = if e < 0 then z0 else z1
		for k = 0, 5 do
			local gw = W * (1 - (k + 0.5) / 6.3)
			box(out, "HallGable", "Block", 0, H + 0.2 + (k + 0.5) * rise / 6.3, zg, gw, rise / 6.3, 0.8, if k % 2 == 0 then TIMBER else "#83563a", "WoodPlanks", { lod = "both" })
		end
		for _, f in { -1, 1 } do
			box(out, "HallBarge", "Block", f * half / 2, H + rise / 2 - 0.1, zc + e * (RL / 2 + 0.1), len + 0.3, 1.3, 0.5, CREAM, "Wood", { lod = "near", rz = -f * ang })
		end
	end
	box(out, "HallRidgeSnow", "Cylinder", 0, H + rise + 1.1, zc, RL - 0.6, 1.8, 1.8, SNOW, "Snow", { lod = "near", ry = HALF_PI })
	-- The wheel under the ties, on its frame, and the rails the cabins hang along.
	bullwheel(out, Y, g, IRON)
	post(out, "WheelMast", 0, 0.5, 0, Y - 1, 2.4, STEEL_DARK, "Metal", { lod = "both", solid = true })
	post(out, "WheelMastFoot", 0, 0.5, 0, 1.4, 5, "#9a9da1", "Concrete", { lod = "near", solid = true })
	box(out, "WheelFrame", "Block", 0, Y + 2.9, 0, 5, 1.2, 9, l.color, "Metal", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "GuideRail", "Block", e * g, Y + 1.3, z1 / 2, 0.7, 0.6, z1, l.color, "Metal", { lod = "near" })
		for k = 0, 5 do
			box(out, "GuideTyre", "Cylinder", e * (g - 1), Y + 0.9, 1.5 + k * 3.8, 0.5, 1.4, 1.4, IRON, "SmoothPlastic", { lod = "fine" })
			if k % 2 == 0 then
				box(out, "RailHanger", "Block", e * g, Y + 2.6, 2 + k * 3.8, 0.4, 2.4, 0.4, STEEL_DARK, "Metal", { lod = "near" })
			end
		end
		-- Lamps on chains over each platform.
		for k = 0, 2 do
			local lz = z0 + 6 + k * 15
			rod(out, "LampChain", { e * (g + 8), 17.8, lz }, { e * (g + 8), 14.4, lz }, 0.12, IRON, "Metal", { lod = "fine" })
			post(out, "HallLampShade", e * (g + 8), 13.6, lz, 0.9, 2.6, "#1f3b30", "Metal", { lod = "near" })
			post(out, "HallLamp", e * (g + 8), 13.3, lz, 0.4, 1.9, "#fff1d0", "SmoothPlastic", { lod = "near", lamp = "#ffd58a" })
		end
	end
	-- Benches down the outer walls, ski racks between them, the line's picture boards.
	for _, e in { -1, 1 } do
		local x = e * (W / 2 - 2.4)
		for k = 0, 1 do
			local z = z0 + 10 + k * 22
			box(out, "HallBench", "Block", x, 2.1, z, 2, 0.35, 8, "#a87b4f", "WoodPlanks", { lod = "near", solid = true })
			for _, f in { -3, 3 } do
				box(out, "HallBenchLeg", "Block", x, 1.3, z + f, 1.6, 1.4, 0.5, IRON, "Metal", { lod = "fine" })
			end
		end
	end
	-- The name across each gable (to the people walking up; to the riders coming in), a clock face
	-- over it, and the words on a hanging board under it.
	local words = Lifts.WORDS.gondola[at]
	for _, e in { -1, 1 } do
		local z = if e < 0 then z0 - 1.2 else z1 + 1.2
		box(out, "HallSignFrame", "Block", 0, H + 1.9, z, 31, 4.6, 0.6, TIMBER_DARK, "Wood", { lod = "both" })
		local s = box(out, "HallSign", "Block", 0, H + 1.9, z + e * 0.38, 30, 3.9, 0.2, SIGN, "Wood", { lod = "both", text = words[1], tc = SIGN_TEXT, font = "LuckiestGuy" })
		if e > 0 then
			s.ry = math.pi
		end
		post(out, "HallClockRim", 0, 0, 0, 0.5, 4.2, TIMBER_DARK, "Wood", { lod = "near" })
		local rim = out[#out]
		rim.v, rim.y, rim.rz, rim.ry = z, H + 7.2, 0, HALF_PI
		local face = box(out, "HallClockFace", "Cylinder", 0, H + 7.2, z + e * 0.3, 0.2, 3.5, 3.5, CREAM, "SmoothPlastic", { lod = "near" })
		face.ry = HALF_PI
		box(out, "HallClockHand", "Block", 0.4, H + 7.5, z + e * 0.45, 0.16, 1.2, 0.08, IRON, "Metal", { lod = "fine", rz = -0.9 })
		box(out, "HallClockHand", "Block", 0, H + 7.9, z + e * 0.45, 0.14, 1.5, 0.08, IRON, "Metal", { lod = "fine" })
	end
	box(out, "HallBoard", "Block", 0, 16, z0 - 0.9, 22, 2.4, 0.3, "#1d2b36", "Wood", { lod = "near", text = words[2], tc = "#ffffff", font = "LuckiestGuy" })
	for _, e in { -1, 1 } do
		span(out, "HallBoardChain", "Block", { e * 9.6, 17.2, z0 - 0.9 }, { e * 9.6, 18.6, z0 - 0.9 }, 0.18, 0.18, IRON, "Metal", { lod = "fine" })
	end
	-- Rails keep people off the tracks but for the gate where you get on.
	for _, e in { -1, 1 } do
		for _, r in { { -3, 1.5 }, { 9.5, 21 } } do
			rod(out, "HallRail", { e * (g + 4.6), 3.9, r[1] }, { e * (g + 4.6), 3.9, r[2] }, 0.3, "#f2c14e", "Metal", { lod = "near" })
			rod(out, "HallRail", { e * (g + 4.6), 2.4, r[1] }, { e * (g + 4.6), 2.4, r[2] }, 0.2, "#f2c14e", "Metal", { lod = "fine" })
			for k = 0, 2 do
				post(out, "HallRailPost", e * (g + 4.6), 0.6, r[1] + (r[2] - r[1]) * k / 2, 3.3, 0.3, "#f2c14e", "Metal", { lod = "near", solid = true })
			end
		end
	end
	return out
end

-- ---- Spots ---------------------------------------------------------------------------------------

function Lifts.groundAt(key: string, s: number): number
	local x, z = Lifts.toWorld(key, s, 0)
	return Snow.sample(x, z).h
end

function Lifts.spots(): { Spot }
	local out: { Spot } = {}
	for _, l in Lifts.LIST do
		local g = Lifts.shape(l.key)
		local yaw = Lifts.yaw(l.key)
		local function add(kind: string, s: number, y: number, turn: number, make: () -> { Piece }, city: boolean?, wide: boolean?)
			local x, z = Lifts.toWorld(l.key, s, 0)
			table.insert(out, { x = x, y = y + SINK, z = z, yaw = yaw + turn, kind = kind, city = city, wide = wide, make = make })
		end
		local make = if l.key == "chair" then chairStation else gondolaHall
		add(`{l.key}bottom`, 0, Lifts.floor(l.key, "bottom") - Lifts.DECK, 0, function()
			return make(l, "bottom")
		end, true)
		add(`{l.key}top`, g.len, Lifts.floor(l.key, "top") - Lifts.DECK, math.pi, function()
			return make(l, "top")
		end, true)
		for i, t in l.towers do
			local y = Lifts.groundAt(l.key, t[1])
			add("lifttower", t[1], y, 0, function()
				return tower(l, t[2] - y, i)
			end)
		end
		-- The cables, a spot to each stretch between supports, both sides.
		for i = 2, #g.at do
			local a, b = g.at[i - 1], g.at[i]
			local mid = (a[1] + b[1]) / 2
			local y0 = Lifts.cable(l.key, mid)
			add("liftcable", mid, y0 - SINK, 0, function()
				local pieces: Out = {}
				local n = math.max(1, math.ceil((b[1] - a[1]) / 32))
				for _, e in { -1, 1 } do
					local prev: { number }? = nil
					for k = 0, n do
						local s = a[1] + (b[1] - a[1]) * k / n
						local q = { e * l.gauge, Lifts.cable(l.key, s) - y0, s - mid }
						if prev then
							span(pieces, "LiftCable", "Block", prev, q, 0.3, 0.3, "#3b4248", "Metal", { lod = "both" })
						end
						prev = q
					end
				end
				return pieces
			end)
		end
	end
	return Kit.dressSpots(out)
end

return Lifts
