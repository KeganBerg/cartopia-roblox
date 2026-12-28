--!strict
-- The rooms of Canary Deep (shared/Mine: where each is, and the rules): what stands in each, as pieces
-- in the room's own frame (u = x, v = z, y 0 its floor or its rails' foot), for client/Mine to build as
-- you go in and clear once you've gone. The rails come from shared/MineTrack; what moves (hammers, the
-- water wheel, bats, the falling roof) is the client's. Plain arithmetic, for the tests and previews.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("MineKit")
local Mine = shared("Mine")
local Track = shared("MineTrack")

local Rooms = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod, span, hash = Kit.box, Kit.post, Kit.rod, Kit.span, Kit.hash
local HALF_PI = math.pi / 2
local WARM = { "#7a6455", "#6d594c", "#85705f", "#746053" }

-- ---- What every gallery has -------------------------------------------------------------------------------------------

-- How each looks: its rock, its gems, where its trestles stand.
Rooms.LOOK = {
	violet = { rock = { "#6b4a94", "#5a3d80", "#7a57a6", "#634589" }, floor = "#2b1c42", hue = "violet", vein = "pink", seed = 3, cell = 25 },
	mill = { rock = { "#7a5844", "#6a4b3a", "#866350", "#735342" }, floor = "#4a382e", hue = "amber", vein = "amber", seed = 5, cell = 24 },
	sump = { rock = { "#466a63", "#3b5b55", "#527a71", "#41635d" }, floor = "#1f3a3a", hue = "green", vein = "green", seed = 7, cell = 24 },
	black = { rock = { "#3d4558", "#343b4c", "#475066", "#3a4153" }, floor = "#262b38", hue = "blue", vein = "blue", seed = 11, cell = 22 },
} :: { [string]: any }

-- Which side of a line has more room at s: 1 its right, -1 its left.
local function side(points: { { number } }, e: any, s: number, off: number): number
	local u, y, v, yaw = Track.at(e, s)
	local best, pick = -1, 1
	for _, a in { 1, -1 } do
		local d = math.huge
		for _, p in points do
			local du, dv = u + math.cos(yaw) * a * off - p[1], v - math.sin(yaw) * a * off - p[3]
			if math.abs(p[2] - y) < 16 then
				d = math.min(d, math.sqrt(du * du + dv * dv))
			end
		end
		if d > best + 0.5 then
			best, pick = d, a
		end
	end
	return pick
end
Rooms.side = side
-- A place beside a line: a to its right, up from the rails' foot, ahead along it.
local function beside(e: any, s: number, a: number, up: number, ahead: number?): (number, number, number, number)
	local u, y, v, yaw = Track.at(e, s)
	local f = ahead or 0
	return u + math.cos(yaw) * a - math.sin(yaw) * f, y + up, v - math.sin(yaw) * a - math.cos(yaw) * f, yaw
end
Rooms.beside = beside

-- How far along a line leaves (or, from its end, meets) another by `gap` studs.
local function apart(e: any, f: any, gap: number, fromEnd: boolean): number
	for d = 0, math.min(e.len, f.len) - 1 do
		local a = { Track.at(e, if fromEnd then e.len - d else d) }
		local b = { Track.at(f, if fromEnd then f.len - d else d) }
		if math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2) > gap then
			return d
		end
	end
	return 0
end

-- The rails of a gallery, its tunnels, lanterns, switches, veins, hammers' frames and its page.
local function lines(out: Out, id: string, ground: (number, number) -> number, o: { [string]: any }?): ({ { number } }, { { number } })
	local g = Track.GALLERIES[id]
	local look = Rooms.LOOK[id]
	local opt: { [string]: any } = o or {}
	local points = Kit.points(g, 5)
	local mouths = {}
	-- (Two posts under a little deck beside the rails, down into the Sump's water: it seemed to float on
	-- it. Elsewhere they'd come down on the lines below, or it's on the ground.)
	local function legs(list: Out, u: number, y: number, v: number, low: number)
		if id == "sump" then
			for _, a in { -1, 1 } do
				post(list, "DeckLeg", u + a * 1.2, low, v + a * 0.8, y - 0.3 - low, 0.7, Kit.WOOD2, "Wood", { lod = "near" })
			end
		end
	end
	for i, name in g.order do
		local e = g.edges[name]
		local lay: any = { ground = ground, points = points, seed = look.seed * 100 + i, rust = e.quiet, bents = opt.bents }
		-- (Two lines from one switch share its first rails: the default's are drawn, the other's leave them.)
		local from = if e.from then g.edges[e.from] else nil
		if from and from.L then
			local other = g.edges[if from.L == name then from.R else from.L]
			if (if from.def == "L" then from.L else from.R) ~= name then
				lay.from, lay.tieFrom, lay.sink = apart(e, other, 0.7, false), apart(e, other, 4.5, false), 0.05
			end
		end
		if e.next then
			for _, n in g.order do
				local f = g.edges[n]
				local at = table.find(g.order, n) :: number
				if f.next == e.next and at < i then
					lay.to, lay.tieTo, lay.sink = e.len - apart(e, f, 0.7, true), e.len - apart(e, f, 4.5, true), 0.05
				end
			end
		end
		if e.id == g.first then
			lay.from = -22
			local u, y, v, yaw = Track.at(e, 0)
			table.insert(mouths, { u, y, v, yaw + math.pi })
		elseif e.stop == "done" then
			lay.to = e.len + 22
			local u, y, v, yaw = Track.at(e, e.len)
			table.insert(mouths, { u, y, v, yaw })
		end
		Kit.rails(out, e, lay)
		for k, q in e.things do
			if q.k == "lamp" then
				local a = side(points, e, q.s, 6)
				local u, y, v, yaw = beside(e, q.s, a * 7.4, 0)
				Kit.lampPost(out, u, y, v, yaw + (if a > 0 then 0 else math.pi), Kit.LIGHT, 1.4)
				local bu, by, bv = beside(e, q.s, a * 5.8, -0.7)
				box(out, "LampDeck", "Block", bu, by, bv, 5, 0.8, 4, Kit.WOOD2, "WoodPlanks", { lod = "near", ry = yaw })
				legs(out, bu, by, bv, ground(bu, bv))
			elseif q.k == "vein" then
				local s = (q.s + q.e) / 2
				local a = side(points, e, s, 10)
				local u, y, v, yaw = beside(e, s, a * 7, 1)
				Kit.vein(out, u, y, v, { math.cos(yaw) * a, -math.sin(yaw) * a }, Kit.HUES[look.vein], look.seed * 50 + k + i, look.rock[1], `gem:{q.id}`, a)
				-- (Rock under it, down to the ground or into the dark.)
				local bu, by, bv = beside(e, s, a * 13, 0)
				local gy = math.max(ground(bu, bv), by - 34)
				box(out, "VeinPillar", "Block", bu, (by - 5 + gy) / 2, bv, 11, math.max(2, by - 5 - gy), 12, Kit.shade(look.rock[2], 0.9), "Slate", { lod = "both", ry = yaw + 0.2 })
			elseif q.k == "hammer" then
				local u, y, v, yaw = beside(e, q.s, 0, 0.3)
				Kit.stamp(out, u, y, v, yaw, `{name}{k}`, math.max(0, y - ground(u, v)))
			end
		end
		if e.L then
			-- (The switch's stand, just short of it.)
			local a = side(points, e, e.len - 16, 7)
			local u, y, v, yaw = beside(e, e.len - 16, a * 5.2, 0)
			box(out, "StandDeck", "Block", u, y - 0.7, v, 4.4, 0.8, 4, Kit.WOOD2, "WoodPlanks", { lod = "near", ry = yaw })
			legs(out, u, y - 0.7, v, ground(u, v))
			Kit.stand(out, u, y + 1, v, yaw)
		elseif e.stop == "dead" then
			-- The heading's end: a buffer of sleepers, the page by its lantern, the rock face behind.
			local u, y, v, yaw = beside(e, e.len, 0, 0, 6.5)
			local list: Out = {}
			local gy = math.max(ground(u, v), y - 40) - y
			box(list, "HeadingRock", "Block", 0, (gy - 1) / 2, -8, 26, -gy - 1, 24, Kit.shade(look.rock[2], 0.92), "Slate", { lod = "both", ry = 0.06 })
			box(list, "HeadingFloor", "Block", 0, -0.7, -5, 22, 1.4, 18, Kit.shade(look.rock[1], 0.85), "Slate", { lod = "both" })
			for k = 0, 6 do
				local q = look.seed * 60 + k
				Kit.boulder(list, -12 + k * 4 + hash(q, 1) * 2, 4 + 3 * hash(q, 2) - math.abs(k - 3) * 0.6, -17.5 - hash(q, 3) * 2, 7 + 3 * hash(q, 4), look.rock[k % #look.rock + 1], q)
			end
			for _, a in { -1, 1 } do
				Kit.boulder(list, a * 13.6, 2, -4, 5, look.rock[2], look.seed * 70 + a)
			end
			Kit.timber(list, 0, 0, -6.5, 0, 6.6, 12.5)
			for k = 0, 2 do
				box(list, "BufferTie", "Block", 0, 0.7 + k * 1.05, -1 + (k % 2) * 0.3, 6.6, 1, 1.3, if k == 1 then Kit.WOOD else Kit.WOOD2, "Wood", { lod = "near", ry = (k - 1) * 0.06 })
			end
			Kit.page(list, 1.2, 0, -5.4, 0, { range = 30, brightness = 1.6, colour = Kit.FLAME })
			Kit.pick(list, -4.6, 0, -4.8, 0.2)
			Kit.place(out, list, u, y, v, yaw)
			-- Her chalk bird, on a board by the switch that leads here.
			if from then
				local s = from.len - 34
				local a = if from.L == name then -1 else 1
				local bu, by, bv, byaw = beside(from, s, a * 6.4, 0)
				local mark: Out = {}
				post(mark, "ChalkPost", 0, -1.5, 0, 9, 0.7, Kit.WOOD2, "Wood", { lod = "near" })
				box(mark, "ChalkBoard", "Block", 0, 6, 0.5, 5.4, 3.6, 0.4, "#3b332c", "WoodPlanks", { lod = "near" })
				Kit.chalk(mark, 0, 6, 0.76, 0, 1.35)
				box(mark, "ChalkDeck", "Block", -a * 1.4, -0.7, 0, 5, 0.8, 3.4, Kit.WOOD2, "WoodPlanks", { lod = "near" })
				Kit.place(out, mark, bu, by, bv, byaw)
				legs(out, bu, by - 0.7, bv, ground(bu, bv))
			end
		end
	end
	for i, m in mouths do
		Kit.mouth(out, m[1], m[2], m[3], m[4], look.rock, look.seed * 5 + i)
	end
	return points, mouths
end

local function cave(out: Out, id: string, points: any, mouths: any, e: { [string]: any }?)
	local R, L = Mine.ROOMS[id], Rooms.LOOK[id]
	local c: any = { hu = R.hu, hv = R.hv, low = R.low, high = R.high, rock = L.rock, cell = L.cell, seed = L.seed, floor = L.floor }
	for k, q in (e or {}) :: { [string]: any } do
		c[k] = q
	end
	Kit.cave(out, c, points, mouths)
	return c
end
-- Crystals out of a cavern's wall `a` round it and `h` up it.
local function grown(out: Out, c: any, a: number, h: number, size: number, hue: any, seed: number, light: number?, points: any)
	local u, y, v = Kit.skin(c, a, h)
	local d = Kit.norm({ -u / c.hu, (if h > 0.7 then -1.4 else 0.25), -v / c.hv })
	if Kit.clear(points, u + d[1] * size, y + d[2] * size, v + d[3] * size) > size * 0.6 + 7 then
		Kit.crystals(out, u + d[1] * 3, y + d[2] * 3, v + d[3] * 3, d, size, hue, seed, 6, light, c.rock[2])
	end
end

local builders: { [string]: () -> Out } = {}

-- ---- The Lamp Room --------------------------------------------------------------------------------------------------------

Rooms.LAMP = {
	enter = { u = 24, y = 0, v = -4, yaw = HALF_PI }, -- facing -u, the way out's timbers behind the camera
	out = { u = 41, y = 0, v = 4 }, -- back up to the camp
	cart = { u = -2, y = 0, v = 4 }, -- facing -u
	bench = { u = -20, y = 0, v = 22 }, -- the canary's cage, before she's wound
	cage = { u = -20, y = 4.25, v = 24.5 },
	map = { u = 6.5, y = 10.5, v = 27 }, -- the mine's map (its lamps light as the galleries are done)
	best = { u = 30, y = 11, v = 26.8 },
}
builders.lamp = function()
	local out: Out = {}
	local R = Mine.ROOMS.lamp
	local L = Rooms.LAMP
	local line = { id = "lamp", len = 84, line = { { 42, 0, 4 }, { -42, 0, 4 } }, step = 84, things = {} }
	Kit.rails(out, line, { from = -20, to = 104, seed = 21, plain = true })
	-- (No rock standing out where things hang on the walls.)
	local against = {}
	for u = -40, 40, 8 do
		for _, v in { -25, 4, 25 } do
			table.insert(against, { u, 4, v })
		end
	end
	Kit.mouth(out, 45, 0, 4, -HALF_PI, WARM, 31)
	Kit.mouth(out, -45, 0, 4, HALF_PI, WARM, 32)
	Kit.cave(out, { hu = R.hu, hv = R.hv, low = 0, high = R.high, rock = WARM, cell = 15, seed = 2, floor = "#5e4c40", flat = true }, against, { { 46, 0, 4 }, { -46, 0, 4 } })
	-- (Its walls, for walking into.)
	for _, a in { -1, 1 } do
		box(out, "LampWall", "Block", 0, 12, a * 31, 100, 26, 2, "#5e4c40", "Slate", { lod = "both", solid = true, t = 1 })
		box(out, "LampWall", "Block", a * 47, 12, 0, 2, 26, 70, "#5e4c40", "Slate", { lod = "both", solid = true, t = 1 })
	end
	-- Timber sets down its length.
	for i, u in { -32, -8, 21, 39 } do
		Kit.timber(out, u, 0, 0, HALF_PI, 27, 19)
		for _, v in { -11, 14 } do
			local from = #out + 1
			Kit.lantern(out, u, 19.2, v, true, if (i + (if v > 0 then 1 else 0)) % 2 == 0 then { range = 40, brightness = 1.5, colour = Kit.FLAME } else nil, 1.15)
			-- (They swing a little: client/MineAir.)
			for k = from, #out do
				out[k].tag = `sway:{u},19.2,{v}`
			end
		end
	end
	-- Its floor: a walkway of boards either side of the rails, worn patches, stones.
	for i = 0, 15 do
		for _, a in { -1, 1 } do
			local q = 500 + i * 2 + a
			if hash(q, 1) > 0.12 then
				box(out, "WalkBoard", "Block", -37 + i * 4.9, 0.16, 4 + a * (6.6 + hash(q, 2) * 0.3), 4.7, 0.3, 2.9, if hash(q, 3) < 0.5 then Kit.WOOD2 else Kit.shade(Kit.WOOD, 0.86), "WoodPlanks", { lod = "near", ry = (hash(q, 4) - 0.5) * 0.07 })
			end
		end
	end
	Kit.strew(out, { hu = 40, hv = 19, seed = 61, floor = "#5e4c40", rock = WARM, patches = 14, stones = 16, boards = 3, free = function(u, v)
		-- (Clear of the rails, the walls and the rubble in the corner.)
		if u < -28 and v > 8 then
			return 0
		end
		return math.min(math.abs(v - 4) - 8.4, 20 - math.abs(v))
	end })
	-- The tally board: a brass tag for every miner, and one hook empty.
	box(out, "TallyBoard", "Block", 6.5, 8.6, -27.4, 25, 13, 0.7, Kit.WOOD2, "WoodPlanks", { lod = "both" })
	for _, a in { -1, 1 } do
		box(out, "TallyFrame", "Block", 6.5 + a * 12.7, 8.6, -27.2, 0.9, 14, 1.24, Kit.WOOD, "Wood", { lod = "near" })
		box(out, "TallyFrame", "Block", 6.5, 8.6 + a * 6.8, -27.2, 26.2, 0.9, 1.15, Kit.WOOD, "Wood", { lod = "near" })
		post(out, "TallyLeg", 6.5 + a * 12.7, 0, -27.3, 2.2, 0.9, Kit.WOOD, "Wood", { lod = "near" })
	end
	Kit.board(out, "ALL HANDS UP, 1928", 6.5, 17.2, -27, 15, 2.2, 0, nil, "#ffe7b0")
	for i = 0, 3 do
		for j = 0, 9 do
			local a, y = 6.5 - 10.6 + j * 2.35, 13.2 - i * 2.9
			rod(out, "TallyHook", { a, y + 0.75, -27 }, { a, y + 0.75, -26.4 }, 0.2, Kit.STEEL, "Metal", { lod = "fine" })
			if not (i == 2 and j == 6) then
				rod(out, "TallyTag", { a, y, -26.75 }, { a, y, -26.6 }, 1.5, Kit.BRASS, "Metal", { lod = "near" })
			end
		end
	end
	-- Lockers, one open with a coat in it.
	for i = 0, 4 do
		local a = 23.8 + i * 3.65
		local c = if i % 2 == 0 then "#4d6b62" else "#58776d"
		box(out, "Locker", "Block", a, 5.4, -26.4, 3.6, 10.8, 3, if i == 3 then "#26332f" else c, "Metal", { lod = "both", solid = true })
		local d = box(out, "LockerDoor", "Block", a, 5.4, -24.8, 3.3, 10.3, 0.25, c, "Metal", { lod = "near" })
		if i == 3 then
			d.u, d.v, d.ry = a - 1.7, -23.3, HALF_PI + 0.25
			box(out, "Coat", "Block", a + 0.2, 6, -24.9, 1.9, 4.6, 0.7, "#c9782e", "Fabric", { lod = "near" })
			box(out, "CoatSleeve", "Block", a - 0.95, 6.2, -24.8, 0.6, 3.6, 0.6, "#b56a26", "Fabric", { lod = "near", rz = -0.1 })
			box(out, "Helmet", "Ball", a + 0.2, 9.4, -24.9, 1.6, 1.6, 1.6, "#ffc531", "SmoothPlastic", { lod = "near" })
		else
			for k = 0, 2 do
				box(out, "LockerSlot", "Block", a, 9.4 - k * 0.5, -24.64, 1.9, 0.16, 0.08, "#1c2624", "Metal", { lod = "fine" })
			end
			box(out, "LockerKnob", "Ball", a + 1.15, 5.6, -24.55, 0.36, 0.36, 0.36, Kit.BRASS, "Metal", { lod = "near" })
		end
	end
	-- The lamp bench: a row of lanterns, still burning.
	box(out, "LampBench", "Block", -20, 3.4, -25.6, 18, 0.7, 4.2, Kit.WOOD3, "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "BenchLeg", "Block", -20 + a * 8.2, 1.5, -25.6 + b * 1.5, 0.8, 3.1, 0.8, Kit.WOOD2, "Wood", { lod = "near" })
		end
	end
	for k = 0, 4 do
		Kit.lantern(out, -27 + k * 3.5, 3.75, -25.8, false, if k == 2 then Kit.LIGHT else nil, 0.95)
	end
	Kit.board(out, "TAKE A LAMP", -20, 10.6, -27.4, 11, 2, 0)
	-- Birdie's bench over the way: her tools, the cage (the client's), a drawing of a car on the wall.
	box(out, "WorkBench", "Block", L.bench.u, 3.7, 25, 15, 0.8, 4.6, Kit.WOOD3, "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		box(out, "BenchSide", "Block", L.bench.u + a * 6.7, 1.7, 25, 0.8, 3.4, 4, Kit.WOOD2, "WoodPlanks", { lod = "near", solid = true })
	end
	box(out, "BenchShelf", "Block", L.bench.u, 1.1, 25.2, 12.8, 0.3, 3.4, Kit.WOOD2, "WoodPlanks", { lod = "near" })
	for k = 0, 2 do
		Kit.crate(out, L.bench.u - 4 + k * 3.8, 1.25, 25.2, 1.7, k * 0.3)
	end
	box(out, "Anvil", "Block", L.bench.u + 5, 4.7, 24.8, 2.4, 0.7, 1.1, Kit.IRON, "Metal", { lod = "near" })
	box(out, "AnvilFoot", "Block", L.bench.u + 5, 4.3, 24.8, 1.3, 0.8, 0.9, Kit.IRON, "Metal", { lod = "near" })
	rod(out, "Spanner", { L.bench.u - 6, 4.2, 24 }, { L.bench.u - 3.9, 4.2, 25 }, 0.26, Kit.STEEL, "Metal", { lod = "near" })
	rod(out, "OilCan", { L.bench.u - 5.4, 4.1, 26 }, { L.bench.u - 5.4, 5.1, 26 }, 0.9, "#a4562c", "Metal", { lod = "near" })
	box(out, "Drawing", "Block", L.bench.u, 10, 27.6, 9.5, 5.6, 0.2, "#e9d9b2", "SmoothPlastic", { lod = "near" })
	do
		-- (The car, in her pencil, nose to the left as you see it: the long body and its bands, the
		-- fenders, wire wheels, pipes, the bubble over the seat, the crystals out of her back.)
		local U, Y = L.bench.u, 9.9
		local INKED = "#5b4632"
		-- (Seen from -v, its left is +u.)
		local function line(pts: { { number } }, c: string?, w: number?)
			for i = 1, #pts - 1 do
				local p, q = pts[i], pts[i + 1]
				local dx, dy = q[1] - p[1], q[2] - p[2]
				local t = w or 0.13
				box(out, "Pencil", "Block", U - (p[1] + q[1]) / 2, Y + (p[2] + q[2]) / 2, 27.46, math.sqrt(dx * dx + dy * dy) + t * 0.7, t, 0.06, c or INKED, "SmoothPlastic", { lod = "near", rz = math.atan2(-dy, dx) })
			end
		end
		local function arc(x: number, y: number, r: number, from: number, to: number, n: number, c: string?, w: number?)
			local pts = {}
			for i = 0, n do
				local t = from + (to - from) * i / n
				pts[i + 1] = { x + math.cos(t) * r, y + math.sin(t) * r }
			end
			line(pts, c, w)
		end
		line({ { -3.9, -0.95 }, { -4.05, -0.3 }, { -3.85, 0.25 }, { -3.2, 0.5 }, { -1.8, 0.64 }, { -0.2, 0.72 }, { 1.2, 0.68 }, { 2.4, 0.42 }, { 3.4, -0.02 }, { 4.15, -0.45 }, { 3.3, -0.85 }, { 2.6, -1 } })
		line({ { -1.6, -1.1 }, { 1.4, -1.1 } })
		for _, x in { -2.7, -1.1 } do
			line({ { x, -0.2 }, { x + 0.06, 0.52 } }, nil, 0.1)
		end
		arc(0.55, 0.66, 0.72, 0.1, math.pi - 0.1, 7, "#6f8fa8", 0.1)
		for _, x in { -2.6, 2.15 } do
			arc(x, -1.15, 0.78, 0, math.pi * 2, 14)
			arc(x, -1.15, 0.2, 0, math.pi * 2, 6, nil, 0.1)
			for i = 0, 5 do
				local t = i / 6 * math.pi * 2 + 0.3
				line({ { x + math.cos(t) * 0.24, -1.15 + math.sin(t) * 0.24 }, { x + math.cos(t) * 0.72, -1.15 + math.sin(t) * 0.72 } }, nil, 0.07)
			end
			arc(x, -1.15, 1.04, 0.35, math.pi - 0.2, 9)
		end
		for i = 0, 5 do
			line({ { -1.35 + i * 0.36, 0 }, { -1.1 + i * 0.36, -0.55 } }, "#a8773c", 0.12)
		end
		line({ { -1.15, -0.62 }, { 1.05, -0.62 } }, "#a8773c", 0.14)
		for _, q in { { 1.9, 0.5, 2.15, 1.75, 0.22 }, { 2.4, 0.35, 3, 1.35, 0.2 }, { 1.5, 0.62, 1.42, 1.35, 0.16 }, { 2.9, 0.15, 3.6, 0.72, 0.16 } } do
			local x0, y0, x1, y1, w = q[1], q[2], q[3], q[4], q[5]
			local d = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
			local nx, ny = -(y1 - y0) / d * w, (x1 - x0) / d * w
			local mx, my = x0 + (x1 - x0) * 0.72, y0 + (y1 - y0) * 0.72
			line({ { x0 + nx, y0 + ny }, { mx + nx, my + ny }, { x1, y1 }, { mx - nx, my - ny }, { x0 - nx, y0 - ny } }, "#d24fb0", 0.09)
		end
		-- (Its measure, along the foot.)
		line({ { -4.05, -2.3 }, { 4.15, -2.3 } }, "#a08a68", 0.06)
		for _, x in { -4.05, 4.15 } do
			line({ { x, -2.12 }, { x, -2.48 } }, "#a08a68", 0.06)
		end
	end
	-- The mine's map: its lines painted on boards, a lamp at each gallery (tagged "map:<room>").
	local M = L.map
	box(out, "MapBoard", "Block", M.u, M.y, M.v + 0.5, 21, 12.6, 0.6, "#3d3128", "WoodPlanks", { lod = "both" })
	for _, a in { -1, 1 } do
		box(out, "MapFrame", "Block", M.u + a * 10.8, M.y, M.v + 0.3, 0.9, 13.6, 1.1, Kit.WOOD, "Wood", { lod = "near" })
		box(out, "MapFrame", "Block", M.u, M.y + a * 6.6, M.v + 0.3, 22.4, 0.9, 1.15, Kit.WOOD, "Wood", { lod = "near" })
		post(out, "MapLeg", M.u + a * 10.8, 0, M.v + 0.3, 4, 0.9, Kit.WOOD, "Wood", { lod = "near" })
	end
	-- { its lamp, its name's middle }, both from the board's, the way you see it.
	local at = { { -8.6, 4.4, -3.4 }, { 1.2, 2.6, 6.3 }, { -6.9, 0.6, -1.4 }, { 0.4, -1.4, 5.5 }, { -7.6, -3, -1.3 }, { 1.4, -4.8, 6 } }
	local names = { "VIOLET CUT", "STAMP MILL", "THE SUMP", "BLACKDAMP", "DEEP LINE", "WORKSHOP" }
	for i, q in at do
		local id = Mine.LINE[i]
		if i > 1 then
			local p = at[i - 1]
			-- (Seen from -v, its left is +u.)
			span(out, "MapLine", "Block", { M.u - p[1], M.y + p[2], M.v + 0.16 }, { M.u - q[1], M.y + q[2], M.v + 0.16 }, 0.36, 0.12, "#8f7a5a", "SmoothPlastic", { lod = "near" })
		end
		rod(out, "MapLamp", { M.u - q[1], M.y + q[2], M.v + 0.2 }, { M.u - q[1], M.y + q[2], M.v - 0.35 }, 1.4, "#57493d", "SmoothPlastic", { lod = "near", tag = `map:{id}` })
		box(out, "MapName", "Block", M.u - q[3], M.y + q[2] + 0.1, M.v + 0.1, 8.4, 1.7, 0.1, "#3d3128", "SmoothPlastic", { lod = "near", t = 1, text = names[i], tc = "#ffe7b0", ts = "none", px = 40 })
	end
	-- The best climb out, on a slate (the client writes the time).
	local B = L.best
	box(out, "TimeSlate", "Block", B.u, B.y, B.v + 0.3, 11, 6, 0.4, "#2b3236", "Slate", { lod = "near" })
	box(out, "TimeFrame", "Block", B.u, B.y, B.v + 0.55, 12, 7, 0.4, Kit.WOOD, "Wood", { lod = "near" })
	box(out, "TimeHead", "Block", B.u, B.y + 1.8, B.v + 0.06, 10, 1.5, 0.08, "#2b3236", "SmoothPlastic", { lod = "near", t = 1, text = "BEST RUN OUT", tc = "#ffe7b0", ts = "none", px = 40 })
	box(out, "TimeWords", "Block", B.u, B.y - 0.8, B.v + 0.06, 10, 2.8, 0.08, "#2b3236", "SmoothPlastic", { lod = "near", t = 1, text = "NO TIME YET", tc = "#ffffff", ts = "none", px = 40, tag = "best" })
	-- What's been left lying about.
	Kit.crate(out, 25.6, 0, 22.4, 4, 0.2, "FUSE")
	Kit.crate(out, 30.4, 0, 23.4, 3.4, -0.3, "LAMPS")
	Kit.crate(out, 26, 4, 22.6, 2.8, 0.7)
	Kit.barrel(out, 35, 0, 22.8, 1.1)
	Kit.barrel(out, 36.4, 0, 19.4, 1)
	Kit.barrel(out, -39, 0, -19, 1.1)
	Kit.pick(out, 37.4, 0, -22, 0)
	Kit.pick(out, 39, 0, -21.6, 0.3)
	for k = 0, 4 do
		Kit.boulder(out, -40 + hash(k, 1) * 5, 0.6, 17 + k * 2.4, 2.4 + 2 * hash(k, 2), WARM[k % 4 + 1], 300 + k, true)
	end
	Kit.board(out, "WAY OUT", 40, 17.5, 4, 8, 2, -HALF_PI, "#2f6b4d", "#ffffff")
	Kit.board(out, "TO THE GALLERIES", -40, 17.5, 4, 13, 2, HALF_PI, nil, "#ffe7b0")
	return out
end

-- ---- Violet Cut --------------------------------------------------------------------------------------------------------------

builders.violet = function()
	local out: Out = {}
	local low = Mine.ROOMS.violet.low
	local points, mouths = lines(out, "violet", function()
		return low + 3
	end)
	local c = cave(out, "violet", points, mouths)
	local H = Kit.HUES
	-- Crystals out of the walls and roof, and great ones standing up out of the dark.
	for i = 0, 25 do
		local a = i / 26 + hash(i, 5) * 0.02
		local h = 0.16 + 0.5 * hash(i, 6)
		grown(out, c, a, h, 13 + 11 * hash(i, 7), if i % 3 == 0 then H.pink else H.violet, 400 + i, if i % 2 == 0 then 60 else nil, points)
	end
	for i = 0, 9 do
		grown(out, c, i / 10 + 0.03, 0.78 + 0.14 * hash(i, 8), 14 + 8 * hash(i, 9), if i % 2 == 0 then H.pink else H.violet, 440 + i, if i % 3 == 0 then 50 else nil, points)
	end
	for i = 0, 15 do
		local u, v = (hash(i, 21) - 0.5) * 210, (hash(i, 22) - 0.5) * 270
		local size = 30 + 26 * hash(i, 23)
		if Kit.clear(points, u, low + size, v) > size * 0.45 + 9 and Kit.clear(points, u, low + size * 0.6, v) > size * 0.45 + 9 then
			Kit.crystals(out, u, low, v, { (hash(i, 24) - 0.5) * 0.5, 1, (hash(i, 25) - 0.5) * 0.5 }, size, if i % 3 == 0 then H.pink else H.violet, 470 + i, 5, 60, c.rock[2])
		end
	end
	return out
end

-- ---- Stamp Mill --------------------------------------------------------------------------------------------------------------

-- A trough of molten metal along the floor from a to b.
local function molten(out: Out, a: { number }, b: { number }, w: number, light: boolean?)
	local p = span(out, "Molten", "Block", { a[1], 0.7, a[2] }, { b[1], 0.7, b[2] }, w, 0.8, "#ff8a2a", "Neon", { lod = "both" })
	span(out, "MoltenCore", "Block", { a[1], 0.8, a[2] }, { b[1], 0.8, b[2] }, w * 0.4, 0.8, "#ffd27a", "Neon", { lod = "near" })
	local du, dv = b[1] - a[1], b[2] - a[2]
	local l = math.sqrt(du * du + dv * dv)
	local nu, nv = dv / l * (w / 2 + 0.7), -du / l * (w / 2 + 0.7)
	for _, k in { -1, 1 } do
		span(out, "TroughWall", "Block", { a[1] + nu * k, 0.9, a[2] + nv * k }, { b[1] + nu * k, 0.9, b[2] + nv * k }, 1.5, 2.2, "#3a302b", "Slate", { lod = "both" })
	end
	if light then
		p.light = { range = 50, brightness = 1.6, colour = "#ff9b3d" }
	end
end
-- A furnace: a brick stack with a glowing mouth, hoops, a flue up into the roof. It faces +v.
local function furnace(out: Out, u: number, v: number, yaw: number, high: number)
	local list: Out = {}
	box(list, "Furnace", "Block", 0, 11, 0, 22, 22, 18, "#6b4334", "Brick", { lod = "both" })
	box(list, "FurnaceTop", "Block", 0, 24, 0, 18, 5, 14, "#5b382b", "Brick", { lod = "both" })
	post(list, "Flue", 0, 26, 0, high - 26, 9, "#4a332a", "Brick", { lod = "both" })
	for _, y in { 5, 18 } do
		box(list, "FurnaceBand", "Block", 0, y, 0, 22.8, 1.2, 18.8, Kit.IRON, "Metal", { lod = "near" })
	end
	box(list, "FurnaceMouth", "Block", 0, 8, 9.2, 10, 9, 0.6, "#ff9b3d", "Neon", { lod = "both", light = { range = 60, brightness = 2.2, colour = "#ff8a2a" } })
	box(list, "FurnaceCore", "Block", 0, 6.6, 9.36, 6.4, 5, 0.6, "#ffdf9a", "Neon", { lod = "near" })
	for _, a in { -1, 1 } do
		box(list, "FurnaceJamb", "Block", a * 6, 8, 9.6, 2, 11, 1.8, Kit.IRON, "Metal", { lod = "near" })
	end
	box(list, "FurnaceLintel", "Block", 0, 13.6, 9.6, 14, 2, 1.9, Kit.IRON, "Metal", { lod = "near" })
	for k = -2, 2 do
		box(list, "FurnaceGrate", "Block", k * 2, 5, 9.9, 0.4, 3.6, 0.4, "#2a1d18", "Metal", { lod = "near" })
	end
	box(list, "FurnaceSill", "Block", 0, 2.4, 10.4, 13, 1.6, 4, "#4a3a32", "Slate", { lod = "near" })
	Kit.place(out, list, u, 0, v, yaw)
end
-- A crucible of molten metal hanging in its yoke from the roof.
local function crucible(out: Out, u: number, y: number, v: number, top: number)
	post(out, "Crucible", u, y, v, 7, 8, "#4b4f55", "Metal", { lod = "both" })
	post(out, "CrucibleLip", u, y + 6.8, v, 0.9, 8.8, Kit.IRON, "Metal", { lod = "near" })
	post(out, "CrucibleMetal", u, y + 7.5, v, 0.3, 7, "#ffb04a", "Neon", { lod = "both", light = { range = 44, brightness = 1.5, colour = "#ff9b3d" } })
	post(out, "CrucibleFoot", u, y - 0.8, v, 1, 5, Kit.IRON, "Metal", { lod = "near" })
	for _, a in { -1, 1 } do
		box(out, "Yoke", "Block", u + a * 4.8, y + 8, v, 0.8, 9, 1.2, Kit.IRON, "Metal", { lod = "near" })
		rod(out, "CrucibleChain", { u + a * 4.8, y + 12.4, v }, { u, y + 18, v }, 0.5, Kit.IRON, "Metal", { lod = "near" })
	end
	rod(out, "CrucibleChain", { u, y + 18, v }, { u, top, v }, 0.6, Kit.IRON, "Metal", { lod = "both" })
end
-- An ore bin on legs with a chute, heaped with rock and glints of amber.
local function bin(out: Out, u: number, v: number, yaw: number, seed: number)
	local list: Out = {}
	box(list, "OreBin", "Block", 0, 15, 0, 16, 11, 12, Kit.WOOD2, "WoodPlanks", { lod = "both" })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(list, "BinLeg", "Block", a * 7.4, 8.2, b * 5.4, 1.4, 25.4, 1.4, Kit.WOOD, "Wood", { lod = "both" })
		end
		box(list, "BinRail", "Block", 0, 19.6, a * 6.2, 17, 1, 0.8, Kit.WOOD, "Wood", { lod = "near" })
		span(list, "BinBrace", "Block", { -7.4, 1, a * 5.4 }, { 7.4, 9, a * 5.4 }, 0.6, 0.8, Kit.WOOD3, "Wood", { lod = "near" })
	end
	box(list, "BinChute", "Block", 0, 7.4, 8, 5, 0.6, 9, Kit.IRON, "Metal", { lod = "near", rx = 0.7 })
	for k = 0, 4 do
		Kit.boulder(list, -5 + k * 2.6, 20.5 + hash(seed, k), (hash(seed, k + 9) - 0.5) * 5, 3.4, "#6e6158", seed + k)
	end
	Kit.crystals(list, 2, 21, 0, { 0.2, 1, 0.1 }, 4, Kit.HUES.amber, seed + 20, 4)
	Kit.place(out, list, u, 0, v, yaw)
end

builders.mill = function()
	local out: Out = {}
	local points, mouths = lines(out, "mill", function()
		return 0
	end)
	local c = cave(out, "mill", points, mouths, { low = 0, flat = true })
	local H = Kit.HUES
	-- The metal's way: out of the furnaces, across the floor under the rails.
	molten(out, { -30, -84 }, { -30, 12 }, 6)
	molten(out, { -30, 12 }, { 40, 12 }, 6, true)
	molten(out, { 40, 12 }, { 40, 84 }, 6)
	molten(out, { 112, -84 }, { 112, 2 }, 6, true)
	molten(out, { 112, 2 }, { 40, 12 }, 5)
	molten(out, { -132, -10 }, { -132, 40 }, 6, true)
	molten(out, { -132, 40 }, { -30, 12 }, 5)
	furnace(out, -30, -86, 0, 46)
	furnace(out, 112, -86, 0, 46)
	furnace(out, 40, 92, math.pi, 44)
	furnace(out, -146, -14, HALF_PI, 46)
	crucible(out, 8, 24, -2, 58)
	crucible(out, 100, 27, 8, 58)
	crucible(out, -46, 27, 60, 56)
	bin(out, 60, -84, 0, 700)
	bin(out, 0, 89, math.pi, 720)
	bin(out, 150, 50, -HALF_PI, 740)
	-- The line shaft that worked it all: along the roof on hangers, its pulleys and belts.
	rod(out, "LineShaft", { -150, 44, -10 }, { 150, 44, -10 }, 1.6, Kit.STEEL, "Metal", { lod = "both" })
	for k = 0, 6 do
		local u = -138 + k * 46
		box(out, "ShaftHanger", "Block", u, 50, -10, 1.6, 14, 1.6, Kit.IRON, "Metal", { lod = "near" })
		rod(out, "Pulley", { u + 5, 44, -10 }, { u + 7.4, 44, -10 }, 11, "#5d4334", "Metal", { lod = "both" })
		rod(out, "PulleyHub", { u + 4.6, 44, -10 }, { u + 7.8, 44, -10 }, 3, Kit.BRASS, "Metal", { lod = "near" })
	end
	-- Cinders and slag on the floor, clear of the troughs.
	local troughs = { { -30, -84, -30, 12 }, { -30, 12, 40, 12 }, { 40, 12, 40, 84 }, { 112, -84, 112, 2 }, { 112, 2, 40, 12 }, { -132, -10, -132, 40 }, { -132, 40, -30, 12 } }
	Kit.strew(out, { hu = 160, hv = 78, seed = 62, floor = "#4a382e", rock = { "#2c2523", "#3a2f2a", "#6a4b3a", "#4d3a30" }, patches = 44, stones = 60, boards = 12, free = function(u, v)
		local best = Kit.clear(points, u, 5, v) - 4
		for _, q in troughs do
			local du, dv = q[3] - q[1], q[4] - q[2]
			local t = math.clamp(((u - q[1]) * du + (v - q[2]) * dv) / (du * du + dv * dv), 0, 1)
			best = math.min(best, math.sqrt((u - q[1] - du * t) ^ 2 + (v - q[2] - dv * t) ^ 2) - 5)
		end
		-- (Nor under the boulders below.)
		for i = 0, 11 do
			best = math.min(best, math.sqrt((u - (hash(i, 51) - 0.5) * 320) ^ 2 + (v - (hash(i, 52) - 0.5) * 160) ^ 2) - 6)
		end
		return best
	end })
	for _, k in { -1, 1 } do
		post(out, "SignPost", -112.4, 0, -34 + k * 10, 30.4, 1.2, Kit.WOOD2, "Wood", { lod = "both" })
	end
	Kit.board(out, "STAMP MILL", -112, 27, -34, 22, 4.4, -HALF_PI, "#5a3a28", "#ffcf8a")
	for i = 0, 15 do
		grown(out, c, i / 16 + 0.02, 0.3 + 0.45 * hash(i, 31), 9 + 7 * hash(i, 32), H.amber, 760 + i, if i % 4 == 0 then 44 else nil, points)
	end
	for i = 0, 11 do
		local u, v = (hash(i, 51) - 0.5) * 320, (hash(i, 52) - 0.5) * 160
		if Kit.clear(points, u, 5, v) > 12 then
			Kit.boulder(out, u, 1, v, 4 + 4 * hash(i, 53), Rooms.LOOK.mill.rock[i % 4 + 1], 800 + i)
		end
	end
	return out
end

-- ---- The Sump ----------------------------------------------------------------------------------------------------------------------

Rooms.WATER = 0 -- the sump's water, in its frame
-- Where the water wheel stands: its axle runs along the rails, beside them, its paddles come down
-- through the gap.
do
	local e = Track.GALLERIES.sump.edges.on
	for _, q in e.things do
		if q.k == "wheel" then
			local a = side(Kit.points(Track.GALLERIES.sump, 5), e, q.s, 14)
			local u, y, v, yaw = beside(e, q.s, a * 14, 5)
			Rooms.WHEEL = { u = u, y = y, v = v, yaw = yaw, side = a, thing = q }
		end
	end
end
-- A fall of water down the wall: sheets of it, foam at its foot.
local function falls(out: Out, c: any, a: number, seed: number)
	local u, _, v = Kit.skin(c, a, 0.2)
	local u2, _, v2 = Kit.skin(c, a + 0.004, 0.2)
	local yaw = math.atan2(-(v2 - v), u2 - u)
	local list: Out = {}
	for k = 0, 2 do
		box(list, "Fall", "Block", (k - 1) * 4.4, 17, -8 + hash(seed, k) * 1.4, 5, 36 - k * 3, 0.8, if k == 1 then "#bfeeea" else "#8fd8d2", "Glass", { lod = "both", t = 0.35, tag = "fall" })
	end
	for k = 0, 4 do
		box(list, "Foam", "Ball", (k - 2) * 3.2, 0.2, -6 + hash(seed, 10 + k) * 3, 5, 2, 4.4, "#dff7f3", "SmoothPlastic", { lod = "near", t = 0.25 })
	end
	-- (Facing in: the wall's own way round may run either way.)
	local c1, s1 = math.cos(yaw), math.sin(yaw)
	if (-8 * s1) * u + (-8 * c1) * v > 0 then
		yaw += math.pi
	end
	Kit.place(out, list, u, 0, v, yaw)
end
builders.sump = function()
	local out: Out = {}
	local low = Mine.ROOMS.sump.low
	local points, mouths = lines(out, "sump", function()
		return low
	end)
	local c = cave(out, "sump", points, mouths)
	local R = Mine.ROOMS.sump
	local H = Kit.HUES
	box(out, "SumpWater", "Block", 0, -0.6, 0, R.hu * 2 + 4, 1.2, R.hv * 2 + 4, "#1f8f86", "Glass", { lod = "both", t = 0.3, tag = "water" })
	box(out, "SumpDeep", "Block", 0, -5, 0, R.hu * 2 + 4, 0.6, R.hv * 2 + 4, "#0f4a4c", "SmoothPlastic", { lod = "both", t = 0.35 })
	-- Crystals glowing up through it.
	for i = 0, 22 do
		local u, v = (hash(i, 61) - 0.5) * 200, (hash(i, 62) - 0.5) * 290
		local size = 9 + 9 * hash(i, 63)
		if Kit.clear(points, u, 6, v) > size * 0.6 + 6 then
			Kit.crystals(out, u, -7, v, { (hash(i, 64) - 0.5) * 0.7, 1, (hash(i, 65) - 0.5) * 0.7 }, size + 5, H.green, 600 + i, 5, if i % 2 == 0 then 46 else nil, c.rock[2])
		end
	end
	for i = 0, 17 do
		grown(out, c, i / 18 + 0.01, 0.3 + 0.5 * hash(i, 71), 8 + 7 * hash(i, 72), H.green, 640 + i, if i % 3 == 0 then 44 else nil, points)
	end
	for i, a in { 0.04, 0.3, 0.52, 0.71 } do
		falls(out, c, a, 660 + i)
	end
	-- What the water took: props sticking up, a cart on its nose, crates and barrels adrift.
	for i = 0, 13 do
		local u, v = (hash(i, 81) - 0.5) * 200, (hash(i, 82) - 0.5) * 290
		if Kit.clear(points, u, 6, v) > 11 then
			span(out, "DrownedProp", "Block", { u, -9, v }, { u + (hash(i, 83) - 0.5) * 8, 6 + 9 * hash(i, 84), v + (hash(i, 85) - 0.5) * 8 }, 1.5, 1.5, Kit.shade(Kit.WOOD2, 0.85), "Wood", { lod = "near" })
		end
	end
	for i = 0, 7 do
		local u, v = (hash(i, 91) - 0.5) * 190, (hash(i, 92) - 0.5) * 270
		if Kit.clear(points, u, 4, v) > 9 then
			if i % 2 == 0 then
				Kit.crate(out, u, -1.6, v, 3.6, i)
			else
				Kit.barrel(out, u, -1.4, v, 1.1)
			end
		end
	end
	local sunk = Kit.cart("#6f5a44")
	for _, p in sunk do
		p.light = nil
	end
	Kit.place(out, sunk, 14, -2.6, 62, 0.7)
	-- The old pumps, their rising main up the wall.
	for i, q in { { 60, 104 }, { 72, 104 } } do
		box(out, "PumpBed", "Block", q[1], -1, q[2], 9, 6, 9, "#59655f", "Concrete", { lod = "both" })
		post(out, "PumpBody", q[1], 2, q[2], 8, 5, "#2f7c66", "Metal", { lod = "both" })
		post(out, "PumpFlange", q[1], 9.6, q[2], 0.9, 6.2, Kit.IRON, "Metal", { lod = "near" })
		post(out, "PumpRiser", q[1], 10, q[2], 44, 2.2, "#7a5a3c", "Metal", { lod = "both" })
		for k = 0, 2 do
			post(out, "RiserJoint", q[1], 18 + k * 12, q[2], 1.2, 3.1, Kit.IRON, "Metal", { lod = "near" })
		end
		rod(out, "PumpWheel", { q[1] - 3.1, 6, q[2] }, { q[1] - 3.7, 6, q[2] }, 4.4, "#c8452f", "Metal", { lod = "near" })
		if i == 1 then
			rod(out, "PumpPipe", { q[1] + 2, 4, q[2] }, { q[1] + 10, 4, q[2] }, 1.8, "#7a5a3c", "Metal", { lod = "near" })
		end
	end
	-- The water wheel's bearings: a frame either side of it.
	local W = Rooms.WHEEL
	local list: Out = {}
	for _, b in { -1, 1 } do
		for _, a in { -1, 1 } do
			span(list, "WheelLeg", "Block", { a * 7, -20, b * 5.4 }, { 0, 1.6, b * 5.4 }, 1.6, 1.6, Kit.WOOD2, "Wood", { lod = "both" })
		end
		box(list, "WheelBearing", "Block", 0, 0, b * 5.4, 3, 3, 2, Kit.IRON, "Metal", { lod = "near" })
		box(list, "WheelTie", "Block", 0, -9, b * 5.4, 9, 1, 1, Kit.WOOD, "Wood", { lod = "near" })
	end
	for _, b in { -1, 1 } do
		box(list, "FlumeLeg", "Block", W.side * 21, -1, b * 3, 1.3, 40, 1.3, Kit.WOOD2, "Wood", { lod = "both" })
	end
	-- (Its flume, spilling onto the paddles.)
	box(list, "Flume", "Block", W.side * 12, 19, 0, 22, 0.8, 6, Kit.WOOD, "WoodPlanks", { lod = "near", rz = -W.side * -0.08 })
	for _, b in { -1, 1 } do
		box(list, "FlumeSide", "Block", W.side * 12, 20, b * 3, 22, 2.6, 0.6, Kit.WOOD2, "WoodPlanks", { lod = "near", rz = -W.side * -0.08 })
	end
	box(list, "FlumeWater", "Block", W.side * 12, 19.9, 0, 22, 0.6, 5, "#8fd8d2", "Glass", { lod = "near", t = 0.25, rz = -W.side * -0.08 })
	Kit.place(out, list, W.u, W.y, W.v, W.yaw)
	do
		-- Its signal lamps, on the rails' far side.
		local e = Track.GALLERIES.sump.edges.on
		for _, a in { -1, 1 } do
			local u, y, v, yaw = beside(e, W.thing.s - 9, a * 5.6, 0)
			post(out, "SignalPost", u, y - 1.5, v, 9.4, 0.8, Kit.WOOD2, "Wood", { lod = "near" })
			local x, z = u + math.sin(yaw) * 0.7, v + math.cos(yaw) * 0.7
			box(out, "SignalLamp", "Ball", x, y + 7.6, z, 1.5, 1.5, 1.5, "#ff4a3a", "Neon", { lod = "both", tag = "red:wheel", light = if a > 0 then { range = 20, brightness = 1.2, colour = "#ff6a4a" } else nil })
			box(out, "SignalLamp", "Ball", x, y + 5.7, z, 1.5, 1.5, 1.5, "#46e07a", "Neon", { lod = "both", tag = "green:wheel" })
		end
	end
	return out
end
-- The wheel itself, turning about v through (0, 0, 0): four paddles on arms, a rim.
function Rooms.wheel(): Out
	local out: Out = {}
	for k = 0, 3 do
		local a = k * HALF_PI
		local c, s = math.cos(a), math.sin(a)
		for _, b in { -1, 1 } do
			span(out, "WheelArm", "Block", { c * 1.5, s * 1.5, b * 3 }, { c * 17, s * 17, b * 3 }, 0.9, 1.2, Kit.WOOD2, "Wood", { lod = "both" })
		end
		local p = box(out, "Paddle", "Block", c * 13.4, s * 13.4, 0, 8.6, 0.9, 7, Kit.WOOD3, "WoodPlanks", { lod = "both" })
		p.rz = a
		for _, q in { 9.6, 17.2 } do
			local r = box(out, "PaddleIron", "Block", c * q, s * q, 0, 0.7, 1.3, 7.3, Kit.IRON, "Metal", { lod = "near" })
			r.rz = a
		end
	end
	for k = 0, 15 do
		local a = (k + 0.5) * math.pi / 8
		local p = box(out, "WheelRim", "Block", math.cos(a) * 9, math.sin(a) * 9, 0, 1, 3.7, 1.2, Kit.WOOD, "Wood", { lod = "both" })
		p.rz = a
	end
	rod(out, "WheelAxle", { 0, 0, -6.4 }, { 0, 0, 6.4 }, 2.2, Kit.IRON, "Metal", { lod = "both" })
	rod(out, "WheelHub", { 0, 0, -3.6 }, { 0, 0, 3.6 }, 4, Kit.WOOD2, "Wood", { lod = "near" })
	return out
end

-- ---- Blackdamp -------------------------------------------------------------------------------------------------------------------------

-- A spike of rock down from the roof, or up from the floor.
local function spike(out: Out, u: number, y: number, v: number, len: number, w: number, up: boolean, c: string, seed: number)
	local k = if up then 1 else -1
	for i = 0, 2 do
		local q = 1 - i * 0.3
		box(out, "Stalactite", "Block", u + (hash(seed, i) - 0.5) * w * 0.2, y + k * len * (0.17 + i * 0.3), v + (hash(seed, i + 5) - 0.5) * w * 0.2, w * q, len * 0.36, w * q, Kit.shade(c, 0.9 + 0.12 * i), "Slate", { lod = if i == 0 then "both" else "near", ry = hash(seed, i + 9) * 3, rz = (hash(seed, i + 12) - 0.5) * 0.12 })
	end
end
builders.black = function()
	local out: Out = {}
	local R = Mine.ROOMS.black
	local points, mouths = lines(out, "black", function()
		return 0
	end, { bents = 26 })
	local c = cave(out, "black", points, mouths, { low = -1 })
	local H = Kit.HUES
	for i = 0, 45 do
		local u, v = (hash(i, 101) - 0.5) * R.hu * 1.85, (hash(i, 102) - 0.5) * R.hv * 1.7
		local up = i % 2 == 0
		local len = 9 + 14 * hash(i, 103)
		if up then
			if Kit.clear(points, u, 5, v) > 10 then
				spike(out, u, 0, v, len, 4 + 3 * hash(i, 104), true, c.rock[i % 4 + 1], 900 + i)
			end
		elseif Kit.clear(points, u, R.high - 6 - len, v) > 9 then
			spike(out, u, R.high - 5, v, len * 1.3, 5 + 3 * hash(i, 104), false, c.rock[i % 4 + 1], 900 + i)
		end
	end
	for i = 0, 13 do
		grown(out, c, i / 14 + 0.02, 0.2 + 0.4 * hash(i, 111), 6 + 5 * hash(i, 112), H.blue, 940 + i, if i % 3 == 0 then 30 else nil, points)
	end
	-- The roof fall at the end of the wrong line.
	do
		local e = Track.GALLERIES.black.edges.bad
		local u, y, v, yaw = beside(e, e.len, 0, 0)
		local list: Out = {}
		for i = 0, 15 do
			local a, up = (hash(i, 121) - 0.5) * 26, hash(i, 122) * 15
			Kit.boulder(list, a, up * (1 - math.abs(a) / 26) - 5, -1 - hash(i, 123) * 7, 5 + 4 * hash(i, 124), c.rock[i % 4 + 1], 960 + i)
		end
		for i = 0, 4 do
			span(list, "FallenProp", "Block", { -8 + i * 4, -4, 3 - hash(i, 126) * 3 }, { -10 + i * 5 + hash(i, 127) * 6, 5 + 6 * hash(i, 128), -3 }, 1.3, 1.3, if i % 2 == 0 then Kit.WOOD else Kit.WOOD2, "Wood", { lod = "near" })
		end
		Kit.place(out, list, u, y, v, yaw)
	end
	-- Old sets over the lines, and warnings nobody took down.
	for _, q in ({ { "in", 0.35 }, { "one", 0.25 }, { "two", 0.4 }, { "on", 0.65 }, { "far", 0.2 }, { "round", 0.25 }, { "three", 0.4 } } :: { { any } }) do
		local e = Track.GALLERIES.black.edges[q[1]]
		local u, y, v, yaw = beside(e, e.len * q[2], 0, 0)
		Kit.timber(out, u, y - 7, v, yaw, 6.6, 21)
	end
	do
		local e = Track.GALLERIES.black.edges["in"]
		local u, y, v, yaw = beside(e, 24, 7, 0)
		post(out, "WarnPost", u, y - 7, v, 14, 0.9, Kit.WOOD2, "Wood", { lod = "near" })
		Kit.board(out, "BAD AIR", u + math.sin(yaw) * 0.8, y + 6, v + math.cos(yaw) * 0.8, 8, 2.6, yaw, "#c8452f", "#fff3e0")
	end
	return out
end

-- (Each room's pieces are worked out as they're asked for and not kept: they're only needed once.)
function Rooms.pieces(id: string): Out
	local b = builders[id]
	return Kit.backed(if b then b() else shared("MineDeep").pieces(id))
end

return Rooms
