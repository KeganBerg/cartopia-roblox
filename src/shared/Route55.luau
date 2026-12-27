--!strict
-- Route 55: the road that was never finished, in a canyon through the hills on Velora's far side
-- (shared/MetroEdge's +u side), behind the suburb's back yards. A gap in a broken fence, a bend, then
-- a dead straight run to a rock wall. Reach the line at 155 on the speedometer and the wall opens onto
-- Velora in 1955 (shared/Past); any slower and the sand past the line stops the car.
--
--   Route55.point(s)          s studs along it: (u, v) in the city's frame and its heading there
--   Route55.where(u, v)       the nearest place on it: how far along, how far off its middle
--   Route55.carve(u, v, h)    the hills' height with the canyon cut through them (MetroEdge.sample)
--   Route55.spots()           its pieces, for client/Farmland
--   Route55.walls()           the unseen walls along its sides (MetroEdge.fixed)
--   Route55.passed(...)       whether a car crossed the line, and whether fast enough
--
-- Nothing of it shows until the whole secret's ready (Past.OPEN): no canyon, no gap in the fence.
-- Plain arithmetic; it asks nothing of MetroEdge, which reads it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Past = shared("Past")
local Props = shared("IslandKit")
local Kit = shared("PastKit")
local RoadLook = shared("RoadLook")

local Route55 = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod = Props.box, Props.post, Props.rod
local HALF_PI = math.pi / 2

-- ---- The line it takes ----------------------------------------------------------------------------

Route55.Y = Metro.Y - 0.5 -- the suburbs' level (MetroEdge.Y): flat all the way
Route55.HALF = 14 -- the road each side of its middle
Route55.FLOOR = 30 -- the canyon's floor each side
Route55.WALL = 27 -- the unseen walls along it
-- From the suburb street's kerb, out between two back yards, round a bend and straight on.
local U_IN, V_IN = Metro.U1 + Metro.EDGE + 161, 12498
local BEND, RUN_U = 90, 3970
local L1 = RUN_U - BEND - U_IN
local L2 = BEND * HALF_PI
Route55.STRAIGHT = L1 + L2 -- where the straight begins
Route55.LENGTH = Route55.STRAIGHT + 2520
Route55.SIGN = Route55.STRAIGHT + 1600 -- YOUR SPEED
Route55.LINE = Route55.STRAIGHT + 2300
Route55.RING = Route55.STRAIGHT + 2482 -- where the wall opens
Route55.SAND = Route55.LINE + 26 -- the soft sand from here on
Route55.HOUSE_WALL = 86 -- where the back yards end (MetroEdge.WALL): the gap in the fence

-- The speedometer reads studs a second times MPH (shared/DesertSpeed's); 155 opens the wall.
Route55.MPH = 1.5
Route55.NEED = 155

function Route55.point(s: number): (number, number, number, number)
	if s < L1 then
		return U_IN + s, V_IN, 1, 0
	elseif s < L1 + L2 then
		local a = (s - L1) / BEND
		return RUN_U - BEND + BEND * math.sin(a), V_IN - BEND + BEND * math.cos(a), math.cos(a), -math.sin(a)
	end
	return RUN_U, V_IN - BEND - (s - L1 - L2), 0, -1
end

-- The nearest place on it: how far along (0 to LENGTH), how far off its middle, and which side
-- (over 0: to the right of someone driving in).
function Route55.where(u: number, v: number): (number, number, number)
	-- (Straight in, the bend, the straight: the nearest of the three.)
	local best, off, side = 0, math.huge, 0
	local function try(s: number)
		local pu, pv, tu, tv = Route55.point(s)
		local du, dv = u - pu, v - pv
		local d = math.sqrt(du * du + dv * dv)
		if d < off then
			best, off, side = s, d, du * tv - dv * tu
		end
	end
	try(math.clamp(u - U_IN, 0, L1))
	try(L1 + math.clamp(math.atan2(u - (RUN_U - BEND), v - (V_IN - BEND)), 0, HALF_PI) * BEND)
	try(L1 + L2 + math.clamp(V_IN - BEND - v, 0, Route55.LENGTH - L1 - L2))
	return best, off, side
end

-- Whether (u, v) is on its floor (where players can go).
function Route55.inside(u: number, v: number, out: number?): boolean
	if not Past.OPEN or u < U_IN or u > RUN_U + 80 then
		return false
	end
	local _, off = Route55.where(u, v)
	return off < Route55.WALL + (out or 0)
end

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local REACH = 200 -- how far from the road's middle its slopes run (their foot and 150 more)

-- The hills with the canyon through them. Its sides rise sheer from the floor in two or three broken
-- steps, in and out as they go, and close round the end.
function Route55.carve(u: number, v: number, h: number): number
	-- (REACH is past the last of its slopes, so the hills are whole again before the cut-off: any
	-- closer and it shows as a sheer step.)
	if not Past.OPEN or u < U_IN + 80 or u > RUN_U + REACH or v < V_IN - BEND - 2520 - REACH or v > V_IN + REACH then
		return h
	end
	local s, off, side = Route55.where(u, v)
	-- (Which side: 1 to 2, running smoothly from one to the other round the end.)
	local k = 1.5 - 0.5 * math.clamp(side / math.max(off, 1), -1, 1)
	local wander = 5 * math.sin(s / 47 + k * 2.1) + 3.5 * math.sin(s / 19 + k) + 2 * math.sin(s / 8.3 + k * 5)
	local foot = Route55.FLOOR + 3 + math.max(0, wander)
	if off <= foot then
		-- (A little rubble banked up along the foot of the wall.)
		return math.min(h, Route55.Y - 0.7 + 2.2 * smooth(Route55.FLOOR - 4, foot, off))
	end
	local floor = Route55.Y + 1.5
	if h <= floor then
		return h
	end
	-- (A sheer face, a ledge, another, and then back in broken slopes to the hills' own height: open
	-- enough overhead for the sky and the light to get in.)
	local e = off - foot
	local a = 34 + 12 * math.sin(s / 71 + k * 3) + 7 * math.sin(s / 23 + k)
	local b = 30 + 12 * math.sin(s / 97 + k * 1.3)
	local ledge = 13 + 5 * math.sin(s / 39 + k * 4)
	local cut = a * smooth(0, 11, e) ^ 0.8 + b * smooth(ledge + 4, ledge + 17, e) ^ 0.9 + 0.35 * math.max(0, e - 11)
	local back = smooth(ledge + 22, 150, e)
	return math.min(h, floor + cut + math.max(0, h - floor - cut) * back)
end

-- Too near the canyon for a tree to stand (its floor, its faces).
function Route55.bare(u: number, v: number): boolean
	if not Past.OPEN or u < U_IN or u > RUN_U + 200 then
		return false
	end
	local _, off = Route55.where(u, v)
	return off < Route55.FLOOR + 48
end

-- The unseen walls along both sides and across the end: { ua, va, ub, vb } in the city's frame.
function Route55.walls(): { { number } }
	local out = {}
	local w = Route55.WALL + 5 -- (they're 10 thick)
	for _, side in { -1, 1 } do
		local pu, pv
		local s = Route55.HOUSE_WALL
		while true do
			local u, v, tu, tv = Route55.point(s)
			local qu, qv = u + tv * side * w, v - tu * side * w
			if pu then
				table.insert(out, { pu, pv, qu, qv })
			end
			pu, pv = qu, qv
			if s >= Route55.LENGTH then
				break
			end
			-- (Short pieces round the bend, one long one down the straight.)
			s = if s < L1 then L1 elseif s < L1 + L2 - 0.1 then math.min(s + L2 / 6, L1 + L2) else Route55.LENGTH
		end
	end
	local u, v, tu, tv = Route55.point(Route55.LENGTH)
	table.insert(out, { u - tv * w, v + tu * w, u + tv * w, v - tu * w })
	return out
end

-- ---- The run --------------------------------------------------------------------------------------

-- Someone went from s0 to s1 along it (this frame and last) at `speed` studs a second: nil unless
-- that crossed the line, else whether it was fast enough, and what the speedometer said.
function Route55.passed(s0: number, s1: number, speed: number): (boolean?, number)
	local mph = math.floor(speed * Route55.MPH + 0.5)
	if s0 < Route55.LINE and s1 >= Route55.LINE then
		return mph >= Route55.NEED, mph
	end
	return nil, mph
end

-- In the sand, how much of its speed a car keeps each second at s (1 on the road).
function Route55.drag(s: number): number
	return if s > Route55.SAND then 0.12 else 1
end

-- ---- What's along it ------------------------------------------------------------------------------

local ROAD, SAND, DUST = RoadLook.HEX or "#9ba1a8", "#c8ab7c", "#b39a72"
local RUST, OLDWOOD, ROCK = "#8a4b2c", "#8b7355", "#8a8178"

local function rnd(a: number, b: number): number
	local x = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
	return x - math.floor(x)
end

local function near(e: { [string]: any }?): { [string]: any }
	local x: { [string]: any } = e or {}
	x.lod = x.lod or "near"
	return x
end
local function words(text: string, tc: string, pad: number?, font: string?): { [string]: any }
	return { text = text, tc = tc, pad = pad or 0.1, font = font or "LuckiestGuy", ts = "none", noFrame = true, dressed = true, lod = "both" }
end

-- A boulder: a big stone leaning on two smaller, all half in the ground.
local function boulder(out: Out, u: number, v: number, r: number, k: number)
	for j = 0, 2 do
		local an = rnd(k, j) * 6.28
		local q = if j == 0 then r else r * (0.35 + 0.25 * rnd(k, j + 9))
		local o = if j == 0 then 0 else r * 0.62
		local p = box(out, "Boulder", "Block", u + math.sin(an) * o, q * 0.28, v + math.cos(an) * o, q * 1.15, q * 0.95, q, if (k + j) % 3 == 0 then "#9a9088" else ROCK, "Slate", near({ solid = j == 0 or nil, lod = if j == 0 then "both" else "near" }))
		p.ry, p.rz, p.rx = an, 0.35 * (rnd(k, j + 3) - 0.5), 0.5 * (rnd(k, j + 5) - 0.5)
		local cap = box(out, "BoulderCap", "Block", p.u, q * 0.62, p.v, q * 0.8, q * 0.6, q * 0.72, p.c, "Slate", near())
		cap.ry, cap.rz, cap.rx = an + 0.6, p.rz + 0.2, p.rx - 0.15
	end
end

-- Dry grass in a tuft, and a round tumbleweed.
local function tuft(out: Out, u: number, v: number, k: number)
	for j = 0, 4 do
		local an = j * 1.26 + k
		local p = box(out, "DryGrass", "Wedge", u + math.sin(an) * 0.35, 0.9, v + math.cos(an) * 0.35, 0.16, 1.5 + rnd(k, j) * 1.2, 0.5, if j % 2 == 0 then "#c2a862" else "#a8924f", "Grass", near({ lod = "fine" }))
		p.ry, p.rx = an, 0.3
	end
end
local function tumbleweed(out: Out, u: number, v: number, r: number)
	for j = 0, 4 do
		local p = box(out, "Tumbleweed", "Cylinder", u, r * 0.92, v, 0.18, r * 2, r * 2, if j % 2 == 0 then "#a98a55" else "#8f7343", "Fabric", near({ t = 0.35 }))
		p.ry, p.rz = j * 0.63, j * 0.5
	end
end

-- A leaning fence post with what's left of its wire.
local function fence(out: Out, side: number, v0: number, v1: number, k: number)
	local n = math.floor((v1 - v0) / 11)
	for j = 0, n do
		local v = v0 + j * 11
		if rnd(k, j) > 0.18 then
			local p = post(out, "FencePost", side * 21.5, -0.4, v, 4.4, 0.55, OLDWOOD, "Wood", near())
			p.rz += (rnd(k, j + 20) - 0.5) * 0.3
		end
	end
	for y = 1.6, 3.4, 0.9 do
		rod(out, "FenceWire", { side * 21.5, y, v0 }, { side * 21.5, y - 0.1, v1 }, 0.07, "#6d5a4a", "Metal", near({ lod = "fine" }))
	end
end

-- A small red roadside sign on a post, one of a string that make a rhyme.
local function verse(out: Out, side: number, v: number, text: string)
	post(out, "VersePost", side * 19, -0.4, v, 6.4, 0.5, OLDWOOD, "Wood", near({ lod = "both", solid = true }))
	local b = box(out, "VerseBoard", "Block", side * 19, 6.6, v - 0.3, 11, 3, 0.4, "#a8332a", "WoodPlanks", words(text, "#fbf0d6", 0.12))
	b.ry = side * 0.12
	local e = box(out, "VerseRim", "Block", side * 19, 6.6, v - 0.05, 11.5, 3.5, 0.24, "#e9dcc0", "Wood", near({ lod = "both" }))
	e.ry = side * 0.12
end

-- A billboard on timber legs, sun-faded: (title, line under it, colours).
local function billboard(out: Out, side: number, v: number, a: string, b: string, c: string, tc: string, accent: string)
	local u = side * 23
	local turn = side * 0.3
	local function at(o: number, f: number): (number, number)
		return u + math.cos(turn) * o + math.sin(turn) * f, v - math.sin(turn) * o + math.cos(turn) * f
	end
	for _, o in { -8.6, 0, 8.6 } do
		local pu, pv = at(o, 0.6)
		post(out, "BillboardLeg", pu, -0.4, pv, 17, 0.9, OLDWOOD, "Wood", near({ lod = "both", solid = true }))
		local bu, bv = at(o, 5)
		rod(out, "BillboardBrace", { pu, 12, pv }, { bu, 0, bv }, 0.5, OLDWOOD, "Wood", near())
	end
	local pu, pv = at(0, 0)
	local rim = box(out, "BillboardRim", "Block", pu, 12, pv + 0.15, 25, 11.6, 0.5, "#6b5540", "Wood", near({ lod = "both", solid = true }))
	local face = box(out, "BillboardFace", "Block", pu, 12, pv - 0.1, 24, 10.6, 0.4, c, "WoodPlanks", near({ lod = "both" }))
	local fu, fv = at(0, -0.42)
	local t1 = box(out, "BillboardTitle", "Block", fu, 13.7, fv, 22.6, 4.6, 0.12, c, "WoodPlanks", words(a, tc, 0.06))
	local t2 = box(out, "BillboardLine", "Block", fu, 9.4, fv, 20, 2.6, 0.12, accent, "WoodPlanks", words(b, "#fbf0d6", 0.14))
	for _, p in { rim, face, t1, t2 } do
		p.ry = turn
	end
	-- (A plank hanging loose, and one gone.)
	local lu, lv = at(-9.4, -0.5)
	local loose = box(out, "LoosePlank", "Block", lu, 7.4, lv, 5.4, 0.9, 0.2, "#a08c6c", "Wood", near())
	loose.ry, loose.rz = turn, 0.24
end

-- The road for a stretch `len` long, middle at the frame's origin: old asphalt, patched and cracked,
-- sand blown over its edges, what's left of a yellow line.
local function road(out: Out, len: number, k: number)
	box(out, "Route55", "Block", 0, -0.35, 0, Route55.HALF * 2, 0.8, len + 0.4, ROAD, "Asphalt", { lod = "both", solid = true })
	for _, s in { -1, 1 } do
		box(out, "SandEdge", "Block", s * (Route55.HALF + 4), -0.42, 0, 9, 0.8, len + 0.4, DUST, "Ground", { lod = "both", solid = true })
		for j = 0, 2 do
			local p = box(out, "SandDrift", "Cylinder", s * (Route55.HALF - 0.5 + rnd(k, j) * 1.5), 0.02, (rnd(k + s, j) - 0.5) * len, 0.12, 5 + 5 * rnd(k, j + 4), 5 + 5 * rnd(k, j + 4), SAND, "Sand", near())
			p.rz = HALF_PI
		end
	end
	local n = math.floor(len / 16)
	for j = 0, n - 1 do
		if rnd(k, j + 30) > 0.16 then
			box(out, "CentreDash", "Block", 0, 0.07, -len / 2 + (j + 0.5) * len / n, 0.5, 0.04, 7 - 2.5 * rnd(k, j), "#c9a53f", "SmoothPlastic", near({ lod = "both", t = 0.15 }))
		end
	end
	for j = 0, 1 do
		local v = (rnd(k, j + 40) - 0.5) * len * 0.8
		box(out, "RoadPatch", "Block", (rnd(k, j + 41) - 0.5) * 18, 0.07, v, 4 + 4 * rnd(k, j + 42), 0.04, 5 + 6 * rnd(k, j + 43), "#7d838a", "Asphalt", near())
		-- (A crack: a run of thin dark slips, each turned a little from the last.)
		local cu, cv, an = (rnd(k, j + 50) - 0.5) * 16, v - 8, rnd(k, j + 51) - 0.5
		for i = 0, 4 do
			an += (rnd(k + i, j + 52) - 0.5) * 1.1
			local p = box(out, "RoadCrack", "Block", cu + math.sin(an) * 1.6, 0.075, cv + math.cos(an) * 1.6, 0.16, 0.03, 3.4, "#5c6066", "SmoothPlastic", near({ lod = "fine" }))
			p.ry = an
			cu += math.sin(an) * 3.2
			cv += math.cos(an) * 3.2
		end
	end
end

-- The board that reads your speed: YOUR SPEED over three big lit figures, and what the road wants
-- under them. (client/Past writes the figures; "SpeedFigures" is the part.)
local function speedSign(out: Out)
	local U = 24.6
	for _, s in { -1, 1 } do
		post(out, "SpeedLeg", U + s * 6.6, -0.4, 1.4, 21, 1.1, "#5f6a6e", "Metal", near({ lod = "both", solid = true }))
	end
	local function plate(n: string, y: number, v: number, w: number, h: number, d: number, c: string, m: string, e: { [string]: any })
		return box(out, n, "Block", U, y, v, w, h, d, c, m, e)
	end
	plate("SpeedRim", 14, 0.5, 19, 15, 0.8, "#c8b078", "Metal", near({ lod = "both", solid = true }))
	plate("SpeedBack", 14, 0.1, 18, 14, 0.5, "#1f2a2c", "Metal", near({ lod = "both" }))
	plate("SpeedTitle", 19, -0.24, 16.6, 2.8, 0.14, "#1f2a2c", "SmoothPlastic", words("YOUR SPEED", "#fbf0d6", 0.06))
	plate("SpeedWindow", 13.9, -0.2, 14, 6.6, 0.2, "#0f1416", "SmoothPlastic", near({ lod = "both" }))
	local f = words("0", "#ffcf6a", 0.04)
	f.tag = "SpeedFigures"
	plate("SpeedFigures", 13.9, -0.34, 13.4, 6, 0.1, "#0f1416", "SmoothPlastic", f)
	plate("SpeedWants", 8.9, -0.24, 16.6, 2.4, 0.14, "#a8332a", "SmoothPlastic", words("THE WALL OPENS AT 155", "#fbf0d6", 0.12))
	-- Bulbs round three sides.
	Kit.bulbs(out, { U - 9, 22.2, 0 }, { U + 9, 22.2, 0 }, 1.5, "#ffcf6a", 0.6)
	for _, s in { -1, 1 } do
		Kit.bulbs(out, { U + s * 9.2, 7.4, 0 }, { U + s * 9.2, 20.8, 0 }, 1.5, "#ffcf6a", 0.6)
	end
end

-- The line across the road: a white band, a post with a red lamp each side, 1955 painted before it.
local function line(out: Out)
	box(out, "TheLine", "Block", 0, 0.08, 0, Route55.HALF * 2, 0.05, 2.4, "#f2ead6", "SmoothPlastic", { lod = "both" })
	for k = 0, 13 do
		box(out, "LineCheck", "Block", -Route55.HALF + 1 + k * 2, 0.1, if k % 2 == 0 then -0.6 else 0.6, 2, 0.05, 1.2, "#2a2d30", "SmoothPlastic", near({ lod = "both" }))
	end
	local yr = box(out, "RoadYear", "Block", 0, 0.05, -16, 20, 9, 0.06, ROAD, "Asphalt", words("1955", "#f2ead6", 0.02))
	-- (Laid flat, read by someone driving over it.)
	yr.rx = HALF_PI
	for _, s in { -1, 1 } do
		post(out, "LinePost", s * 17, -0.4, 0, 11, 0.9, "#e9e2d0", "Metal", near({ lod = "both", solid = true }))
		for j = 0, 2 do
			post(out, "LineBand", s * 17, 1.4 + j * 3, 0, 1.4, 0.98, "#a8332a", "Metal", near({ lod = "both" }))
		end
		box(out, "LineHood", "Cylinder", s * 17, 11.4, 0, 1.2, 2.6, 2.6, "#2a2d30", "Metal", near({ lod = "both" })).ry = HALF_PI
		box(out, "LineLamp", "Ball", s * 17, 11.4, -0.5, 1.9, 1.9, 1.9, "#ff5a45", "Neon", near({ lod = "both", lamp = "#ff5a45" }))
	end
end

-- The end: deep soft sand, tyre ruts and the skeletons of old barricades, a board by the rock.
local function sand(out: Out, len: number)
	box(out, "SandBed", "Block", 0, -0.2, 0, 52, 0.8, len, SAND, "Sand", { lod = "both", solid = true })
	for k = 0, 12 do
		local p = box(out, "SandHump", "Egg", (rnd(k, 1) - 0.5) * 44, 0.1, (rnd(k, 2) - 0.5) * len * 0.94, 10 + 7 * rnd(k, 3), 1 + rnd(k, 4), 7 + 5 * rnd(k, 5), if k % 2 == 0 then SAND else "#d3b98c", "Sand", near({ lod = "both" }))
		p.ry = rnd(k, 6) * 3
	end
	for _, s in { -1, 1 } do
		box(out, "OldRut", "Block", s * 3, 0.22, -len / 4, 1.5, 0.04, len / 2, "#b59867", "Sand", near())
	end
end
local function barricade(out: Out, u: number, v: number, turn: number, lean: number)
	for _, y in { 2.2, 4 } do
		for j = 0, 3 do
			local o = (j - 1.5) * 2.4
			local p = box(out, "BarricadeBar", "Block", u + math.cos(turn) * o, y + math.sin(lean) * o, v - math.sin(turn) * o, 2.4, 1.1, 0.3, if j % 2 == 0 then "#d8cdb4" else "#a8332a", "Wood", near({ lod = "both", solid = true }))
			p.ry, p.rz = turn, lean
		end
	end
	for _, o in { -3.6, 3.6 } do
		for _, q in { -1, 1 } do
			local p = box(out, "BarricadeLeg", "Block", u + math.cos(turn) * o + math.sin(turn) * q * 0.9, 2.3 + math.sin(lean) * o, v - math.sin(turn) * o + math.cos(turn) * q * 0.9, 0.4, 5.2, 0.4, OLDWOOD, "Wood", near())
			p.ry, p.rx = turn, -q * 0.32
		end
	end
end
local function finish(out: Out)
	barricade(out, -15, -6, 0.4, 0.05)
	barricade(out, 14, -2, -0.5, -0.12)
	for _, s in { -1, 1 } do
		post(out, "EndPost", 20 + s * 5.4, -0.4, 6, 12, 0.8, OLDWOOD, "Wood", near({ lod = "both", solid = true }))
	end
	box(out, "EndRim", "Block", 20, 8.6, 5.4, 15, 6.6, 0.5, "#e9dcc0", "Wood", near({ lod = "both", solid = true }))
	box(out, "EndBoard", "Block", 20, 8.6, 5.1, 14.2, 5.8, 0.3, "#3f5a3c", "WoodPlanks", words("WORK STOPS HERE\nNOVEMBER 1955", "#fbf0d6", 0.12))
	for k, p in { { -22, 14, 9 }, { 24, 18, 8 }, { -12, 24, 7 }, { 9, 27, 8 }, { -26, -16, 5 } } do
		boulder(out, p[1], p[2], p[3], 70 + k)
	end
	-- A steam shovel's bucket, left where it bit.
	box(out, "Bucket", "Block", 3, 2, 20, 5, 3.6, 4, RUST, "CorrodedMetal", near({ lod = "both", solid = true })).rx = 0.3
	for j = 0, 3 do
		local p = box(out, "BucketTooth", "Wedge", 1.2 + j * 1.2, 0.6, 17.3, 0.6, 0.5, 1.8, "#6d3c26", "CorrodedMetal", near())
		p.rx = 0.4
	end
	rod(out, "BucketArm", { 3, 3.4, 21 }, { 7, 11, 34 }, 1.2, RUST, "CorrodedMetal", near({ lod = "both" }))
end

-- The gap in the back yards' fence, planks kicked down, a crooked board nobody can quite read.
local function mouth(out: Out)
	for _, s in { -1, 1 } do
		for j = 0, 13 do
			local u = s * (13 + j * 1.5)
			local broken = j < 2
			local p = box(out, "YardPlank", "Block", u, if broken then 1.6 else 3.2, 0, 1.36, if broken then 3.4 - j else 7 + 0.5 * rnd(j, s), 0.3, if (j + s) % 3 == 0 then "#9c8464" else OLDWOOD, "Wood", near({ lod = "both", solid = true }))
			p.rz = if broken then s * -0.3 * (2 - j) else (rnd(j, s + 3) - 0.5) * 0.06
		end
		for _, y in { 1.6, 5 } do
			box(out, "YardRail", "Block", s * 24, y, 0.3, 21, 0.5, 0.3, "#7a6348", "Wood", near({ lod = "both" }))
		end
		tuft(out, s * 12.4, -1.6, 3 + s)
		tuft(out, s * 17, -1.2, 8 + s)
	end
	for j = 0, 3 do
		local p = box(out, "FallenPlank", "Block", -8 + j * 3.4, 0.12 + (j % 2) * 0.16, 2 + (j % 3) * 1.6, 1.36, 0.2, 6.6, OLDWOOD, "Wood", near())
		p.ry = 0.5 + j * 0.7
	end
	local b = box(out, "RouteShield", "Block", -16.5, 4.8, -0.4, 5.4, 5.2, 0.2, "#f2ead6", "Metal", words("55", "#2a2d30", 0.08))
	b.rz = 0.12
	local r = box(out, "RouteBack", "Block", -16.5, 4.8, -0.26, 6, 5.8, 0.14, "#2a2d30", "Metal", near({ lod = "both" }))
	r.rz = 0.12
	local c = box(out, "ClosedBoard", "Block", 16.5, 4.6, -0.4, 8, 2.4, 0.2, "#d8cdb4", "Wood", words("ROAD CLOSED", "#8a2f26", 0.12))
	c.rz = -0.09
end

-- A pump and the frame of the stand that served it, long shut.
local function ruin(out: Out)
	local u = -22
	box(out, "StandBase", "Block", u, 0.2, 4, 9, 0.6, 14, "#a9a294", "Concrete", near({ lod = "both", solid = true }))
	for _, a in { -3.6, 3.6 } do
		for _, b in { -2, 10 } do
			post(out, "StandPost", u + a, 0.4, b, 9, 0.7, OLDWOOD, "Wood", near({ lod = "both", solid = true }))
		end
	end
	local roof = box(out, "StandRoof", "Block", u + 0.4, 9.8, 5, 10, 0.4, 13, RUST, "CorrodedMetal", near({ lod = "both" }))
	roof.rz, roof.rx = -0.2, 0.05
	box(out, "StandWall", "Block", u - 3.4, 3.4, 4, 0.4, 6, 12, "#a08c6c", "WoodPlanks", near({ lod = "both", solid = true }))
	box(out, "StandCounter", "Block", u + 2.4, 2, 6, 1.6, 3.4, 7, "#8d7a5c", "WoodPlanks", near({ lod = "both", solid = true }))
	local b = box(out, "StandBoard", "Block", u + 4.4, 8, 4, 8, 2, 0.3, "#e4d2a4", "WoodPlanks", words("COLD SODA", "#a8332a", 0.12))
	b.ry, b.rx = -HALF_PI, 0
	-- The pump: rust-red body, a cracked globe, its hose on the ground.
	box(out, "OldPumpFoot", "Block", u + 5.4, 0.4, -5, 3, 0.6, 2.4, "#a9a294", "Concrete", near({ solid = true }))
	box(out, "OldPump", "Block", u + 5.4, 3.6, -5, 2.2, 6, 1.6, RUST, "CorrodedMetal", near({ lod = "both", solid = true }))
	box(out, "OldPumpFace", "Block", u + 5.4, 5, -5.86, 1.6, 1.6, 0.1, "#d8cdb4", "Metal", near())
	box(out, "OldPumpTop", "Cylinder", u + 5.4, 6.7, -5, 2.2, 1.6, 1.6, RUST, "CorrodedMetal", near())
	box(out, "OldGlobe", "Ball", u + 5.4, 8.1, -5, 1.8, 1.8, 1.8, "#e6dcc4", "Glass", near({ lod = "both", t = 0.2 }))
	rod(out, "OldHose", { u + 6.6, 4.4, -5 }, { u + 7.6, 0.2, -7.6 }, 0.24, "#2a2320", "Rubber", near())
	rod(out, "OldHose", { u + 7.6, 0.2, -7.6 }, { u + 5.8, 0.2, -10 }, 0.24, "#2a2320", "Rubber", near())
end

local VERSES: { { any } } = {
	{ 330, "THE OLD TOWN'S STILL" },
	{ 470, "ALIVE, ALIVE" },
	{ 610, "FOR ANYONE WHO" },
	{ 750, "DOES ONE FIFTY-FIVE" },
}
local BOARDS: { { any } } = {
	{ 180, 1, "VELORA MOTOR SHOW", "MIDNIGHT IN THE SQUARE", "#d9c79c", "#8a2f26", "#35506b" },
	{ 1040, -1, "STARLIGHT DINER", "PIE 15 CENTS", "#a9cfc9", "#7a2a3a", "#a8332a" },
	{ 1400, 1, "VELORA THIS WAY", "POPULATION 8,214", "#c9c39a", "#35506b", "#3f6b4a" },
}

local spotList: { { [string]: any } }? = nil
-- { x, y, z, yaw, kind, make, close }, for client/Farmland (nothing until it's open).
function Route55.spots(): { { [string]: any } }
	if not Past.OPEN then
		return {}
	end
	if spotList then
		return spotList
	end
	local out = {}
	-- (Frame: +v on along the road, +u to the right of someone driving in... as Roblox has it, the
	-- left; every sign's front, -v, faces them.)
	local function add(kind: string, s: number, make: (Out) -> (), wide: boolean?)
		local u, v, tu, tv = Route55.point(s)
		local x, z = Metro.toWorld(u, v)
		local x2, z2 = Metro.toWorld(u + tu, v + tv)
		table.insert(out, {
			x = x,
			y = Route55.Y + 0.6,
			z = z,
			yaw = math.atan2(x2 - x, z2 - z),
			kind = kind,
			wide = wide,
			make = function(): Out
				local list: Out = {}
				make(list)
				return list
			end,
		})
	end
	-- The road in: from the suburb street to the bend, round it in short pieces, then the straight.
	local function stretch(s0: number, s1: number, k: number, dress: boolean)
		local len = s1 - s0
		add("route", (s0 + s1) / 2, function(list)
			road(list, len, k)
			if not dress then
				return
			end
			for _, side in { -1, 1 } do
				fence(list, side, -len / 2 + 4, len / 2 - 6, k * 2 + side)
				for j = 0, 2 do
					boulder(list, side * (24.5 + 3 * rnd(k, j)), (rnd(k + side, j + 7) - 0.5) * len, 3 + 5 * rnd(k, j + side * 3 + 5), k * 5 + j + side)
				end
				for j = 0, 5 do
					tuft(list, side * (15.5 + 8 * rnd(k, j + 60 + side)), (rnd(k + side, j + 70) - 0.5) * len, k * 7 + j)
				end
			end
			if k % 3 == 0 then
				tumbleweed(list, (if k % 2 == 0 then 1 else -1) * 17.4, 20, 1.5)
			end
			-- Telephone poles down the left, their wire mostly still up.
			Kit.pole(list, 18.4, 0, -len / 4, 0)
			if k % 5 ~= 4 then
				Kit.wires(list, { 18.4, 0, -len / 4 }, { 18.4, 0, -len / 4 + len }, 0)
			end
		end)
	end
	-- (From the street there's nothing to see of it but a few slabs of old asphalt in the grass, and
	-- the gap in the fence.)
	add("route", 42, function(list)
		for j = 0, 10 do
			local side = if j % 2 == 0 then -1 else 1
			local p = box(list, "OldSlab", "Block", side * (2 + 7 * rnd(j, 91)), -0.32, -36 + j * 7.4, 5 + 5 * rnd(j, 92), 0.8, 4 + 4 * rnd(j, 93), if j % 3 == 0 then "#868c93" else ROAD, "Asphalt", near({ lod = "both", solid = true }))
			p.ry = (rnd(j, 94) - 0.5) * 0.9
			tuft(list, side * (6 + 7 * rnd(j, 95)), -34 + j * 7.2, j)
		end
	end)
	stretch(84, 175, 2, false)
	stretch(175, L1, 3, false)
	for j = 0, 5 do
		-- (Chords round the bend, long enough to close at its outside.)
		add("route", L1 + (j + 0.5) * L2 / 6, function(list)
			road(list, L2 / 6 + 8, 10 + j)
		end)
	end
	local S0 = Route55.STRAIGHT
	local each = 105
	local n = math.ceil((Route55.LINE + 26 - S0) / each)
	each = (Route55.LINE + 26 - S0) / n
	for j = 0, n - 1 do
		stretch(S0 + j * each, S0 + (j + 1) * each, 20 + j, true)
	end
	add("mouth", Route55.HOUSE_WALL, mouth, true)
	for k, l in VERSES do
		add("verse", S0 + l[1], function(list)
			verse(list, -1, 0, l[2])
		end, true)
	end
	for _, l in BOARDS do
		add("billboard", S0 + l[1], function(list)
			billboard(list, l[2], 0, l[3], l[4], l[5], l[6], l[7])
		end, true)
	end
	add("ruin", S0 + 890, ruin, true)
	add("speedsign", Route55.SIGN, speedSign, true)
	out[#out].tag = "route55:speed" -- (client/Past writes its figures.)
	add("line", Route55.LINE, line, true)
	add("sandbed", (Route55.SAND + Route55.LENGTH) / 2, function(list)
		sand(list, Route55.LENGTH - Route55.SAND)
	end, true)
	add("roadend", Route55.LENGTH - 24, finish, true)
	spotList = out
	return out
end

return Route55
