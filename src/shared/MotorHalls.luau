--!strict
-- The Velora Motor Museum's pieces (shared/MotorMuseum has its plan): its cream and teal front with the
-- wheel window and the neon sign, the glass dome, the Ring Gallery, the Rotunda, the Hall of Lights, the
-- Engine Hall with Big Six asleep in it, and the Crash Lab. In block space, y over the street, the block's
-- middle at the origin and the front doors to +v; client/MotorMuseum builds them. A piece's tier says how
-- near you must be for it: "far" (its shape, right across the city), "near", "inside" (what's in the
-- halls), "fine".
--
-- The cars and the finer things are meshes (shared/MotorShapes, drawn by tools/models/props/motor);
-- MotorHalls.model puts one together. Plain arithmetic, so the tests can use it.

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local M = shared("MotorMuseum")
local Shapes = shared("MotorShapes")

local Halls = {}

export type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local PI, HALF_PI = math.pi, math.pi / 2
local P, F, CEIL, PLAZA = M.P, M.F, M.CEIL, M.PLAZA
local A, L0, L1, R = M.A, M.L0, M.L1, M.ROUND

local CREAM, CREAM_D = "#efe3cf", "#d8c8ae"
local TEAL = "#1f6f73"
local BRASS = "#d9a441"
local RED = "#8f1f38"
local DARK = "#2a1b34"
local INK = "#1a1024"
local GOLD = "#ffd97a"
-- Each room's wall: its panelling and the paint over it.
local PAPER = {
	ring = { "#e6d9c4", "#6b3b50" },
	rotunda = { "#4a3a5e", "#7a678c" },
	lights = { "#33233f", "#5b3a4e" },
	engine = { "#38222f", "#5a3b49" },
	crash = { "#2f4659", "#44627a" },
}

local function add(out: Out, n: string, s: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, o: Extra?): Piece
	local p: Piece = { n = n, s = s, u = a, y = y, v = l, w = w, h = h, d = d, c = c, m = "SmoothPlastic", tier = "near" }
	for k, x in (o or {}) :: Extra do
		p[k] = x
	end
	table.insert(out, p)
	return p
end
-- A block from corner to corner.
local function slab(out: Out, n: string, a0: number, a1: number, y0: number, y1: number, l0: number, l1: number, c: string, o: Extra?): Piece
	return add(out, n, "Block", (a0 + a1) / 2, (y0 + y1) / 2, (l0 + l1) / 2, a1 - a0, y1 - y0, l1 - l0, c, o)
end
-- A drum standing at (a, l), from y0 to y1.
local function drum(out: Out, n: string, a: number, l: number, r: number, y0: number, y1: number, c: string, o: Extra?): Piece
	local p = add(out, n, "Cylinder", a, (y0 + y1) / 2, l, y1 - y0, r * 2, r * 2, c, o)
	p.rz = HALF_PI
	return p
end
-- Words on nothing, facing (da, dl).
local function words(out: Out, text: string, a: number, y: number, l: number, da: number, dl: number, w: number, h: number, c: string, o: Extra?): Piece
	local p = add(out, "Lettering", "Block", a, y, l, w, h, 0.1, INK, { t = 1, text = text, tc = c, ts = INK, tier = "inside" })
	p.ry = math.atan2(-da, -dl)
	for k, x in (o or {}) :: Extra do
		p[k] = x
	end
	return p
end

export type Pose = {
	ry: number?, -- its turn (0: a car faces -v, a thing's front is to +v)
	k: number?, -- its size
	groups: { string }?, -- only these of its groups (a car: "body", "lamps", "eyes", "shut", "wheel1"...)
	flat: number?, -- squashed to this much of its width (a car painted on a picture)
	tier: string?,
	shadow: boolean?,
	tag: string?,
	c: string?,
}
-- One of shared/MotorShapes' models standing at (a, l), its foot at y.
function Halls.model(out: Out, name: string, a: number, y: number, l: number, pose: Pose?): { Piece }
	local o: Pose = pose or {}
	local ry, k, flat = o.ry or 0, o.k or 1, o.flat or 1
	local c, s = math.cos(ry), math.sin(ry)
	local made = {}
	for _, m in Shapes[name] do
		local group = m[1]
		if o.groups and not table.find(o.groups :: { string }, group) then
			continue
		end
		local x, z = m[3] * k * flat, m[5] * k
		local p: Piece = {
			n = "Motor" .. string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2),
			s = "Mesh",
			mesh = `motor:{name}:{group}:{m[2]}`,
			group = group,
			u = a + x * c + z * s,
			y = y + m[4] * k,
			v = l - x * s + z * c,
			w = math.max(0.02, m[6] * k * flat),
			h = m[7] * k,
			d = m[8] * k,
			ry = ry,
			c = "#" .. (o.c and string.sub(o.c, 2) or m[9]),
			m = m[10],
			refl = if m[11] > 0 then m[11] else nil,
			t = if m[12] > 0 then m[12] else nil,
			shadow = if o.shadow ~= nil then o.shadow else group == "body",
			tier = o.tier or "inside",
			tag = o.tag,
		}
		table.insert(out, p)
		table.insert(made, p)
	end
	return made
end
local model = Halls.model
-- The turn of a car heading (da, dl), and of a thing whose front looks that way.
function Halls.heading(da: number, dl: number): number
	return math.atan2(-da, -dl)
end
function Halls.facing(da: number, dl: number): number
	return math.atan2(da, dl)
end

-- ---------------------------------------------------------------------------------------------
-- Walls. A run along a ("a": at l = `at`, from a0 to a1) or along l, with openings in it.

export type Gap = { from: number, to: number, top: number, sill: number? }
type Run = { along: string, at: number, from: number, to: number, y0: number, y1: number, gaps: { Gap }? }

local function runBlock(out: Out, n: string, run: Run, from: number, to: number, y0: number, y1: number, off: number, thick: number, c: string, o: Extra?)
	if to - from < 0.01 or y1 - y0 < 0.01 then
		return
	end
	if run.along == "a" then
		add(out, n, "Block", (from + to) / 2, (y0 + y1) / 2, run.at + off, to - from, y1 - y0, thick, c, o)
	else
		add(out, n, "Block", run.at + off, (y0 + y1) / 2, (from + to) / 2, thick, y1 - y0, to - from, c, o)
	end
end
-- One layer of a wall, `thick` deep, its middle `off` from the run's line: solid between the gaps, over
-- them and (a window's) under their sills. Only what's between y0 and y1 of it.
local function layer(out: Out, n: string, run: Run, off: number, thick: number, y0: number, y1: number, c: string, o: Extra?)
	local gaps = table.clone(run.gaps or {})
	table.sort(gaps, function(x: Gap, y: Gap): boolean
		return x.from < y.from
	end)
	local at = run.from
	for _, g in gaps do
		runBlock(out, n, run, at, g.from, y0, y1, off, thick, c, o)
		runBlock(out, n, run, g.from, g.to, math.max(y0, g.top), y1, off, thick, c, o)
		if g.sill then
			runBlock(out, n, run, g.from, g.to, y0, math.min(y1, g.sill), off, thick, c, o)
		end
		at = g.to
	end
	runBlock(out, n, run, at, run.to, y0, y1, off, thick, c, o)
end
-- A room's side of a wall: panelling to PANEL up, a brass rail, paint over it. side: which way it looks
-- along the run's other axis (1 or -1); off: how far its face is from the run's line.
local PANEL = 9
local function lining(out: Out, run: Run, side: number, off: number, paper: { string })
	local solid = { solid = true, tier = "inside" }
	layer(out, "Wall", run, side * (off - 0.5), 1, P, CEIL, paper[2], solid)
	layer(out, "Panelling", run, side * (off + 0.15), 0.3, P, P + PANEL, paper[1], { tier = "inside" })
	layer(out, "PanelRail", run, side * (off + 0.25), 0.5, P + PANEL, P + PANEL + 0.5, BRASS, { m = "Metal", tier = "inside" })
	-- (Clear of the panelling's ends.)
	local short: { Gap } = {}
	for _, g in (run.gaps or {}) :: { Gap } do
		table.insert(short, { from = g.from - 0.05, to = g.to + 0.05, top = g.top, sill = g.sill })
	end
	layer(out, "Skirting", { along = run.along, at = run.at, from = run.from + 0.05, to = run.to - 0.05, y0 = 0, y1 = 0, gaps = short }, side * (off + 0.24), 0.5, P, P + 0.93, DARK, { tier = "inside" })
end

-- A tall round-topped window in a wall whose outside looks (da, dl): its brass, its glass, the wall's
-- corners over the arch, inside and out.
local WINDOW = { w = 14, sill = 4, straight = 19, top = 30 }
local function window(out: Out, a: number, l: number, da: number, dl: number, within: string)
	local ry = Halls.facing(da, dl)
	model(out, "archwindow", a, WINDOW.sill, l, { ry = ry, tier = "near", shadow = false })
	model(out, "spandrel", a + da * 0.5, WINDOW.sill + WINDOW.straight, l + dl * 0.5, { ry = ry, tier = "near", shadow = false, c = CREAM })
	model(out, "spandrel", a - da * 0.5, WINDOW.sill + WINDOW.straight, l - dl * 0.5, { ry = ry, tier = "near", shadow = false, c = within })
	-- (Its sill, a stone's width out.)
	add(out, "WindowSill", "Block", a, WINDOW.sill - 0.2, l, if da == 0 then WINDOW.w + 1.6 else 3, 0.6, if da == 0 then 3 else WINDOW.w + 1.6, CREAM_D, { solid = true })
end
local function windowGap(at: number): Gap
	return { from = at - WINDOW.w / 2, to = at + WINDOW.w / 2, top = WINDOW.top, sill = WINDOW.sill }
end

local FRONT_WINDOWS = { -104, -80, -54, 54, 80, 104 }
local EAST_WINDOWS = { -80, -45, -10, 25, 60 }
local WEST_WINDOWS = { -20, 20, 60 }
Halls.EAST_WINDOWS = EAST_WINDOWS
Halls.SIDE_DOOR = { a = -A, l = -60, w = 7, h = 11 } -- the side door, on the west
local TOWER = { a = 32, l1 = 115 }
Halls.DOOR = { w = 17, h = 20 } -- the front doors

local function outside(out: Out)
	-- The ground: the forecourt's paving to the street, lawns down the sides, the yard behind.
	slab(out, "Forecourt", -M.LOT, M.LOT, -0.6, PLAZA, 74, M.LOT, "#b9ad9c", { solid = true, tier = "far", m = "Pavement" })
	for _, q in { -1, 1 } do
		slab(out, "Lawn", if q < 0 then -M.LOT else 114, if q < 0 then -114 else M.LOT, -0.6, PLAZA, -94, 74, "#5f7f4f", { solid = true, tier = "far", m = "Grass" })
	end
	slab(out, "Yard", -M.LOT, M.LOT, -0.6, PLAZA, -M.LOT, -94, "#9c9184", { solid = true, tier = "far", m = "Pavement" })
	-- The floor everything stands on, its corners round like the walls'.
	local wood = { solid = true, tier = "far", m = "WoodPlanks" }
	slab(out, "Floor", -(A - R), A - R, 0, P, L0, L1, "#7c4a36", wood)
	for _, q in { -1, 1 } do
		slab(out, "Floor", if q < 0 then -A else A - R, if q < 0 then R - A else A, 0, P, L0 + R, L1 - R, "#7c4a36", wood)
		for _, l in { L0 + R, L1 - R } do
			drum(out, "Floor", q * (A - R), l, R - 0.5, 0, P - 0.02, "#7c4a36", wood)
		end
	end

	-- The outer walls, round at the corners. Outside they're cream; inside, the gallery's.
	local gaps: { Gap } = {}
	for _, a in FRONT_WINDOWS do
		table.insert(gaps, windowGap(a))
	end
	table.insert(gaps, { from = -Halls.DOOR.w / 2, to = Halls.DOOR.w / 2, top = P + Halls.DOOR.h })
	local east, west = {}, { { from = Halls.SIDE_DOOR.l - Halls.SIDE_DOOR.w / 2, to = Halls.SIDE_DOOR.l + Halls.SIDE_DOOR.w / 2, top = P + Halls.SIDE_DOOR.h } :: Gap }
	for _, l in EAST_WINDOWS do
		table.insert(east, windowGap(l))
	end
	for _, l in WEST_WINDOWS do
		table.insert(west, windowGap(l))
	end
	local runs: { { run: Run, side: number } } = {
		{ run = { along = "a", at = L1 - 1, from = -(A - R), to = A - R, y0 = 0, y1 = 0, gaps = gaps }, side = 1 },
		{ run = { along = "a", at = L0 + 1, from = -(A - R), to = A - R, y0 = 0, y1 = 0 }, side = -1 },
		{ run = { along = "l", at = A - 1, from = L0 + R, to = L1 - R, y0 = 0, y1 = 0, gaps = east }, side = 1 },
		{ run = { along = "l", at = 1 - A, from = L0 + R, to = L1 - R, y0 = 0, y1 = 0, gaps = west }, side = -1 },
	}
	for i, r in runs do
		layer(out, "OuterWall", r.run, r.side * 0.5, 1, 0, CEIL + 3, CREAM, { solid = true, tier = "far", shadow = true })
		lining(out, r.run, -r.side, 1, PAPER.ring)
		layer(out, "TealBand", r.run, r.side * 1.1, 0.5, 0, 2.2, TEAL, { tier = "far" })
		for _, y in { CEIL - 2.6, CEIL - 0.6 } do
			-- (Not behind the tower over the doors.)
			local halves: { { number } } = { { r.run.from, r.run.to } }
			if i == 1 then
				halves = { { R - A, -TOWER.a }, { TOWER.a, A - R } }
			end
			for _, half in halves do
				layer(out, "TealBand", { along = r.run.along, at = r.run.at, from = half[1], to = half[2], y0 = 0, y1 = 0 }, r.side * 1.1, 0.4, y, y + 0.9, TEAL, { tier = "far" })
			end
		end
		layer(out, "Cornice", r.run, r.side * 0.8, 3.4, CEIL + 3, CEIL + 4.4, CREAM_D, { tier = "far" })
	end
	-- (Each corner in six flats; inside, one smooth curve stands before them.)
	local N = 6
	for _, q in { -1, 1 } do
		for _, e in { -1, 1 } do
			local ca, cl = q * (A - R), if e < 0 then L0 + R else L1 - R
			model(out, "bend", ca, 0, cl, { ry = Halls.facing(q, e) - PI / 4, shadow = false })
			for i = 1, N do
				local th = (i - 0.5) / N * HALF_PI
				local da, dl = q * math.sin(th), e * math.cos(th)
				local ry = Halls.facing(da, dl)
				-- (Its seen face runs from corner to corner of the curve, so it meets the next flat and the
				-- straight walls edge to edge. A hair wider, or further out, and the joint shows as a pale line.)
				local function flat(n: string, r: number, thick: number, y0: number, y1: number, c: string, o: Extra)
					local face = if o.tier == "inside" then r - thick / 2 else r + thick / 2
					local half = HALF_PI / N / 2
					local wide = 2 * face * math.sin(half) + 0.01
					r -= face * (1 - math.cos(half))
					local p = add(out, n, "Block", ca + da * r, (y0 + y1) / 2, cl + dl * r, wide, y1 - y0, thick, c, o)
					p.ry = ry
				end
				flat("OuterWall", R - 0.5, 1, 0, CEIL + 3, CREAM, { solid = true, tier = "far", shadow = true })
				flat("Wall", R - 1.25, 0.5, P, CEIL, PAPER.ring[2], { solid = true, tier = "inside" })
				flat("TealBand", R + 0.1, 0.5, 0, 2.2, TEAL, { tier = "far" })
				for _, y in { CEIL - 2.6, CEIL - 0.6 } do
					flat("TealBand", R + 0.1, 0.4, y, y + 0.9, TEAL, { tier = "far" })
				end
				flat("Cornice", R - 0.2, 3.4, CEIL + 3, CEIL + 4.4, CREAM_D, { tier = "far" })
			end
		end
	end
	for _, a in FRONT_WINDOWS do
		window(out, a, L1 - 1, 0, 1, PAPER.ring[2])
	end
	for _, l in EAST_WINDOWS do
		window(out, A - 1, l, 1, 0, PAPER.ring[2])
	end
	for _, l in WEST_WINDOWS do
		window(out, 1 - A, l, -1, 0, PAPER.ring[2])
	end
	-- Fluted columns between the front's windows, brass letters on the blank back wall.
	for _, a in { -92, -67, -41, 41, 67, 92 } do
		model(out, "column", a, PLAZA, L1 + 2.2, { k = 1.32, tier = "near" })
	end
	for _, a in { -104, -56, -28, 28, 56, 104 } do
		slab(out, "Pilaster", a - 1.8, a + 1.8, 2.2, CEIL - 2.6, L0 - 0.9, L0 + 0.2, CREAM_D, { tier = "far" })
	end
	for _, l in { -62.5, -27.5, 7.5, 42.5 } do
		slab(out, "Pilaster", A - 0.2, A + 0.9, 2.2, CEIL - 2.6, l - 1.8, l + 1.8, CREAM_D, { tier = "far" })
	end
	for _, l in { -80, -40, 0, 40 } do
		slab(out, "Pilaster", -A - 0.9, 0.2 - A, 2.2, CEIL - 2.6, l - 1.8, l + 1.8, CREAM_D, { tier = "far" })
	end
	for _, a in { -80, 0, 80 } do
		model(out, "monogram", a, 20, L0 - 0.3, { ry = PI, k = 1.8, tier = "near" })
	end
	-- The side door.
	local D = Halls.SIDE_DOOR
	add(out, "SideDoor", "Block", -A + 1, P + D.h / 2, D.l, 0.8, D.h, D.w, TEAL, { solid = true, tag = "sidedoor", m = "Wood" })
	add(out, "SideDoorHandle", "Ball", -A + 0.3, P + 5, D.l + 2.4, 0.7, 0.7, 0.7, BRASS, { m = "Metal", tag = "sidedoor" })
	for _, q in { -1, 1 } do
		add(out, "SideDoorFrame", "Block", -A - 0.36, P + D.h / 2, D.l + q * (D.w / 2 + 0.35), 0.9, D.h + 0.8, 0.8, BRASS, { m = "Metal" })
	end
	add(out, "SideDoorFrame", "Block", -A - 0.36, P + D.h + 0.4, D.l, 0.9, 0.8, D.w + 1.6, BRASS, { m = "Metal" })
	add(out, "SideStep", "Block", -A - 2, PLAZA + 0.15, D.l, 4, 0.3, D.w + 3, CREAM_D, { solid = true })
	add(out, "SideLamp", "Block", -A - 0.6, P + D.h + 2.4, D.l, 0.9, 1.4, 2.2, "#ffdca0", { m = "Neon", light = { range = 18, brightness = 0.8, colour = "#ffd59a" } })

	-- The roofs, round the dome's square and Big Six's tall bay; the ceilings under them.
	local flats = {
		{ -A + 1, R - A, L0 + R, L1 - R },
		{ A - R, A - 1, L0 + R, L1 - R },
		{ R - A, A - R, L0 + 1, -97 },
		{ R - A, -62, -97, -50 },
		{ 62, A - R, -97, -50 },
		{ R - A, -46, -50, 74 },
		{ 46, A - R, -50, 74 },
		{ -46, 46, -50, -38 },
		{ -46, 46, 54, 74 },
		{ R - A, A - R, 74, L1 - 1 },
	}
	for _, r in flats do
		slab(out, "Ceiling", r[1], r[2], CEIL, CEIL + 0.6, r[3], r[4], "#e9dcc6", { tier = "inside" })
		slab(out, "Roof", r[1], r[2], CEIL + 0.6, CEIL + 1.8, r[3], r[4], "#a89b8b", { tier = "far", solid = true, shadow = true })
	end
	for _, q in { -1, 1 } do
		for _, l in { L0 + R, L1 - R } do
			drum(out, "Ceiling", q * (A - R), l, R - 1, CEIL + 0.03, CEIL + 0.6, "#e9dcc6", { tier = "inside" })
			drum(out, "Roof", q * (A - R), l, R - 1, CEIL + 0.6, CEIL + 1.77, "#a89b8b", { tier = "far", solid = true, shadow = true })
		end
	end
	model(out, "oculus", 0, CEIL, 8, { tier = "far", shadow = true })
	for _, p in model(out, "oculus", 0, CEIL + 0.4, 8, { tier = "far", shadow = false, c = "#a89b8b" }) do
		p.n = "RoofRing"
	end
	-- Skylights along the gallery's roof, and the fans and hatches a roof has.
	for _, q in { -1, 1 } do
		for _, l in { -70, -20, 30 } do
			slab(out, "SkylightKerb", q * 131 - 5, q * 131 + 5, CEIL + 1.8, CEIL + 2.8, l - 13, l + 13, CREAM_D, { tier = "far" })
			slab(out, "Skylight", q * 131 - 4.2, q * 131 + 4.2, CEIL + 2.8, CEIL + 3.5, l - 12.2, l + 12.2, "#8fb6c4", { tier = "far", refl = 0.25 })
			for i = -1, 1 do
				slab(out, "SkylightBar", q * 131 - 4.4, q * 131 + 4.4, CEIL + 2.8, CEIL + 3.8, l + i * 6.1 - 0.25, l + i * 6.1 + 0.25, BRASS, { m = "Metal" })
			end
		end
		slab(out, "RoofUnit", q * 86 - 7, q * 86 + 7, CEIL + 1.8, CEIL + 7, 28, 42, "#cfc4b2", { tier = "far", shadow = true })
		for _, e in { -3.4, 3.4 } do
			drum(out, "RoofFan", q * 86 + e, 35, 2.6, CEIL + 7, CEIL + 7.8, "#5d6670", { m = "Metal" })
		end
		slab(out, "RoofHatch", q * 80 - 3, q * 80 + 3, CEIL + 1.8, CEIL + 4, -23, -17, TEAL, { m = "Metal" })
	end
	model(out, "drum", 0, CEIL + 1, 8, { tier = "far", shadow = true })
	model(out, "dome", 0, CEIL + 28.4, 8, { tier = "far", shadow = false })
end

-- The tall bay over Big Six: its walls from the roof up, tall windows in them, a beamed roof.
local BAY = { a = 62, l0 = -97, l1 = -50, top = 74 }
local function bay(out: Out)
	local y0 = CEIL + 0.6
	local sides: { { run: Run, side: number } } = {
		{ run = { along = "a", at = BAY.l0, from = -BAY.a - 1, to = BAY.a + 1, y0 = 0, y1 = 0 }, side = -1 },
		{ run = { along = "a", at = BAY.l1, from = -BAY.a - 1, to = BAY.a + 1, y0 = 0, y1 = 0 }, side = 1 },
		{ run = { along = "l", at = BAY.a, from = BAY.l0, to = BAY.l1, y0 = 0, y1 = 0 }, side = 1 },
		{ run = { along = "l", at = -BAY.a, from = BAY.l0, to = BAY.l1, y0 = 0, y1 = 0 }, side = -1 },
	}
	local high = { -42, -14, 14, 42 }
	for i, r in sides do
		if i == 1 then
			local gaps: { Gap } = {}
			for _, a in high do
				table.insert(gaps, { from = a - 7, to = a + 7, top = 69, sill = 43 })
				model(out, "archwindow", a, 43, BAY.l0, { ry = PI, tier = "near", shadow = false })
				model(out, "spandrel", a, 62, BAY.l0 - 0.5, { ry = PI, tier = "near", shadow = false, c = CREAM })
				model(out, "spandrel", a, 62, BAY.l0 + 0.5, { ry = PI, tier = "near", shadow = false, c = PAPER.engine[2] })
			end
			r.run.gaps = gaps
		end
		layer(out, "BayWall", r.run, r.side * 0.5, 1, y0, BAY.top, CREAM, { tier = "far", solid = true, shadow = true })
		-- (The lining stops inside the corners, and the bands run past them to meet.)
		local inner, outer = table.clone(r.run), table.clone(r.run)
		if r.run.along == "a" then
			inner.from, inner.to = -BAY.a, BAY.a
			outer.from, outer.to = -BAY.a - 1.3, BAY.a + 1.3
		else
			outer.from, outer.to = BAY.l0 - 1, BAY.l1 + 1
		end
		layer(out, "BayLining", inner, -r.side * 0.5, 1, CEIL, BAY.top, PAPER.engine[2], { tier = "inside" })
		for _, y in { 39, 70 } do
			layer(out, "TealBand", outer, r.side * 1.1, 0.4, y, y + 0.9, TEAL, { tier = "far" })
		end
		layer(out, "Cornice", r.run, r.side * 0.8, 3, BAY.top, BAY.top + 1.4, CREAM_D, { tier = "far" })
	end
	slab(out, "BayRoof", -BAY.a - 1, BAY.a + 1, BAY.top, BAY.top + 1, BAY.l0 - 1, BAY.l1 + 1, "#a89b8b", { tier = "far", shadow = true })
	for _, a in { -40, 0, 40 } do
		for _, y in { BAY.top - 1.2, BAY.top - 6 } do
			slab(out, "BayBeam", a - 0.7, a + 0.7, y - 0.6, y + 0.6, BAY.l0 + 1, BAY.l1 - 1, "#7a4d58", { tier = "inside", m = "Metal" })
		end
		for i = 1, 6 do
			local p = add(out, "BayBrace", "Block", a, BAY.top - 3.6, BAY.l0 + 4 + (i - 0.5) * 6.6, 0.5, 6.6, 0.5, "#7a4d58", { tier = "fine", m = "Metal" })
			p.rx = if i % 2 == 0 then 0.8 else -0.8
		end
	end
end

-- The entrance: a stepped tower with the wheel window, the marquee, the doors, the red carpet.
local function entrance(out: Out)
	local half, top = Halls.DOOR.w / 2, P + Halls.DOOR.h
	local far = { tier = "far", solid = true, shadow = true }
	for _, q in { -1, 1 } do
		slab(out, "Tower", if q < 0 then -TOWER.a else half, if q < 0 then -half else TOWER.a, 0, 56, L1 - 0.5, TOWER.l1, CREAM, far)
		-- Fins at its corners, a lit slot in each.
		slab(out, "TowerFin", if q < 0 then -TOWER.a - 5 else TOWER.a, if q < 0 then -TOWER.a else TOWER.a + 5, 0, 48, L1 - 0.5, TOWER.l1 + 1.6, CREAM_D, far)
		slab(out, "FinLight", q * (TOWER.a + 2.5) - 0.7, q * (TOWER.a + 2.5) + 0.7, 8, 44, TOWER.l1 + 1.5, TOWER.l1 + 1.9, "#ffd28a", { tier = "far", m = "Neon" })
		for i = 0, 2 do
			local x = q * (17.5 + i * 4.6)
			slab(out, "TowerRib", x - 0.8, x + 0.8, 34, 56, TOWER.l1, TOWER.l1 + 0.7, CREAM_D, { tier = "near" })
		end
	end
	slab(out, "Tower", -half, half, top, 56, L1 - 0.5, TOWER.l1, CREAM, far)
	slab(out, "TowerStep", -24, 24, 56, 60, L1 - 0.5, TOWER.l1 - 1, CREAM, far)
	slab(out, "TowerStep", -14, 14, 60, 63, L1 - 0.5, TOWER.l1 - 2, CREAM, far)
	for _, r in { { 32.4, 55, 56.2, 0.4 }, { 24.4, 59, 60.2, -0.6 }, { 14.4, 62, 63.2, -1.6 } } do
		slab(out, "TealBand", -r[1], r[1], r[2], r[3], L1 - 0.6, TOWER.l1 + r[4], TEAL, { tier = "far" })
	end
	model(out, "wheelwindow", 0, 43.5, TOWER.l1 + 1, { tier = "far", shadow = false })
	-- The marquee over the doors, its sign in neon tubes, bulbs along its edge.
	slab(out, "Marquee", -36, 36, 23, 25.4, TOWER.l1, TOWER.l1 + 17, TEAL, { tier = "far", solid = true, shadow = true })
	slab(out, "MarqueeEdge", -36.4, 36.4, 22.6, 23.2, TOWER.l1, TOWER.l1 + 17.4, BRASS, { m = "Metal" })
	slab(out, "SignBoard", -36, 36, 25.4, 33, TOWER.l1 + 14.6, TOWER.l1 + 16.6, "#123c44", { tier = "far" })
	for _, y in { 25.7, 32.7 } do
		slab(out, "SignTube", -36.3, 36.3, y - 0.22, y + 0.22, TOWER.l1 + 16.4, TOWER.l1 + 17, "#4fe3e0", { tier = "far", m = "Neon" })
	end
	words(out, "VELORA MOTOR MUSEUM", 0, 29.2, TOWER.l1 + 16.75, 0, 1, 68, 5.4, "#ffffff", { tier = "far", glow = true, ts = "#0c2a30" })
	for i = -12, 12 do
		add(out, "MarqueeBulb", "Ball", i * 2.9, 22.6, TOWER.l1 + 17.5, 0.8, 0.8, 0.8, "#fff0c0", { m = "Neon", tier = "fine" })
	end
	for _, x in { -18, 0, 18 } do
		add(out, "MarqueeLamp", "Block", x, 22.5, TOWER.l1 + 9, 6, 0.3, 3, "#fff0cf", { m = "Neon", light = if x == 0 then { range = 34, brightness = 1, colour = "#ffe2ae" } else nil })
	end
	for _, q in { -1, 1 } do
		local x = q * 27
		drum(out, "MarqueePost", x, TOWER.l1 + 14, 0.9, PLAZA, 22.6, BRASS, { m = "Metal", solid = true, tier = "far" })
		drum(out, "PostFoot", x, TOWER.l1 + 14, 1.6, PLAZA, PLAZA + 1.2, BRASS, { m = "Metal" })
		-- The doors, standing open against the jambs.
		add(out, "FrontDoor", "Block", q * (half + 0.2), P + 9, TOWER.l1 + 5.2, 0.7, 18, 8.4, "#6b3b2a", { solid = true, m = "Wood" })
		add(out, "DoorPane", "Block", q * (half - 0.05), P + 11, TOWER.l1 + 5.2, 0.5, 11, 5.4, "#ffd590", { m = "Neon", t = 0.25 })
		for _, y in { 5.2, 11, 16.8 } do
			add(out, "DoorBar", "Block", q * (half - 0.2), P + y, TOWER.l1 + 5.2, 0.5, 0.5, 6, BRASS, { m = "Metal" })
		end
		add(out, "DoorPull", "Block", q * (half - 0.5), P + 7, TOWER.l1 + 8.4, 0.5, 3.4, 0.4, BRASS, { m = "Metal", tier = "fine" })
		-- A board by the doors.
		local bx = q * 21
		slab(out, "NoticeFrame", bx - 5.6, bx + 5.6, 4.6, 15.4, TOWER.l1, TOWER.l1 + 0.5, BRASS, { m = "Metal" })
		slab(out, "Notice", bx - 5, bx + 5, 5.2, 14.8, TOWER.l1 + 0.3, TOWER.l1 + 0.7, RED, {})
	end
	words(out, "FREE ENTRY", -21, 12, TOWER.l1 + 0.8, 0, 1, 8.8, 2.6, GOLD, { tier = "near" })
	words(out, "OPEN EVERY DAY", -21, 8.2, TOWER.l1 + 0.8, 0, 1, 8.8, 2, "#ffffff", { tier = "near" })
	words(out, "16 GREAT CARS", 21, 12, TOWER.l1 + 0.8, 0, 1, 8.8, 2.6, GOLD, { tier = "near" })
	words(out, "SIT IN THE OPEN ONES", 21, 8.2, TOWER.l1 + 0.8, 0, 1, 8.8, 2, "#ffffff", { tier = "near" })
	-- The way in: a ramp a car can take, red carpet over it and out to the street.
	slab(out, "Threshold", -half, half, 0, P, L1 - 1, TOWER.l1, CREAM_D, { solid = true, tier = "far" })
	add(out, "Ramp", "Wedge", 0, (PLAZA + P) / 2, TOWER.l1 + 3, half * 2, P - PLAZA, 6, CREAM_D, { solid = true, ry = PI })
	local carpet = { m = "Fabric", tier = "near" }
	slab(out, "Carpet", -5.5, 5.5, PLAZA, PLAZA + 0.1, TOWER.l1 + 6, 162, RED, carpet)
	slab(out, "Carpet", -5.5, 5.5, P, P + 0.08, 77.5, TOWER.l1, RED, carpet)
	local slope = add(out, "Carpet", "Block", 0, (PLAZA + P) / 2 + 0.06, TOWER.l1 + 3, 11, 0.1, 6.03, RED, carpet)
	slope.rx = math.atan2(P - PLAZA, 6)
	for _, q in { -1, 1 } do
		slab(out, "CarpetEdge", q * 5.2 - 0.25, q * 5.2 + 0.25, PLAZA, PLAZA + 0.14, TOWER.l1 + 6, 162, BRASS, { tier = "fine" })
		slab(out, "CarpetEdge", q * 5.2 - 0.25, q * 5.2 + 0.25, P, P + 0.12, 77.5, TOWER.l1, BRASS, { tier = "fine" })
		-- Tyre marks up the carpet, where someone drove out in a hurry.
		slab(out, "TyreMark", q * 2.4 - 0.4, q * 2.4 + 0.4, PLAZA, PLAZA + 0.13, TOWER.l1 + 9, 152, "#3a1420", { tier = "fine" })
	end
	-- Trees in tubs, beds, lamps, benches and the two flags.
	for _, q in { -1, 1 } do
		for _, x in { 13, 32 } do
			model(out, "topiary", q * x, PLAZA, 146, { tier = "near" })
			drum(out, "TubBlock", q * x, 146, 2.6, PLAZA, PLAZA + 3.6, TEAL, { solid = true, t = 1 })
		end
		for _, x in { 67, 105 } do
			model(out, "hedge", q * x, PLAZA, 122, { tier = "near", k = 1.25 })
			slab(out, "HedgeBlock", q * x - 10, q * x + 10, PLAZA, 3, 119.6, 124.4, CREAM, { solid = true, t = 1 })
		end
		model(out, "bench", q * 52, PLAZA, 146, { tier = "near" })
		slab(out, "BenchSeat", q * 52 - 4.5, q * 52 + 4.5, PLAZA, PLAZA + 2.4, 144.6, 147.4, "#7a4a2a", { solid = true, t = 1 })
		for _, x in { 48, 86, 124 } do
			drum(out, "LampPost", q * x, 134, 0.4, PLAZA, 17, "#1d2430", { m = "Metal", solid = true })
			drum(out, "LampFoot", q * x, 134, 1, PLAZA, 1.8, "#1d2430", { m = "Metal" })
			add(out, "LampGlobe", "Ball", q * x, 18.4, 134, 3.4, 3.4, 3.4, "#ffe2ae", { m = "Neon", lamp = "#ffe2ae" })
		end
		drum(out, "FlagPole", q * 43, 104, 0.4, CEIL + 4, 72, BRASS, { m = "Metal", tier = "far" })
		add(out, "FlagBall", "Ball", q * 43, 72.6, 104, 1.7, 1.7, 1.7, BRASS, { m = "Metal", tier = "far" })
		model(out, "flag", q * 43, 67, 104, { ry = if q < 0 then PI else 0, tier = "far", shadow = false })
	end
end

-- ---------------------------------------------------------------------------------------------
-- The walls inside, and the doors through them.

Halls.WAYS = {
	{ name = "THE ROTUNDA", along = "a", at = 76, from = -8.5, to = 8.5, top = P + 18, thick = 2 },
	{ name = "ENGINE HALL", along = "a", at = -50, from = -8, to = 8, top = P + 16, thick = 4 },
	{ name = "HALL OF LIGHTS", along = "l", at = -48, from = 0, to = 16, top = P + 16, thick = 4 },
	{ name = "CRASH LAB", along = "l", at = 48, from = 0, to = 16, top = P + 16, thick = 4 },
}
-- A doorway's brass surround, and its hall's name over it on the side you come from.
local function doorway(out: Out, w: any, side: number)
	local mid = (w.from + w.to) / 2
	local off = side * (w.thick / 2 + 0.3)
	local function put(n: string, along: number, y: number, long: number, h: number, thick: number, c: string, m: string?, more: number?)
		local o = off + side * (more or 0)
		if w.along == "a" then
			add(out, n, "Block", mid + along, y, w.at + o, long, h, thick, c, { m = m, tier = "inside" })
		else
			add(out, n, "Block", w.at + o, y, mid + along, thick, h, long, c, { m = m, tier = "inside" })
		end
	end
	local wide = w.to - w.from
	for _, q in { -1, 1 } do
		put("DoorJamb", q * (wide / 2 + 0.65), (P + w.top) / 2, 1.4, w.top - P, 1.24, BRASS, "Metal")
	end
	put("DoorHead", 0, w.top + 0.7, wide + 4, 1.4, 1.3, BRASS, "Metal")
	put("DoorBoard", 0, w.top + 3.6, wide + 6, 4.2, 0.8, DARK)
	put("DoorBoardEdge", 0, w.top + 5.9, wide + 6.6, 0.4, 1.1, BRASS, "Metal")
	local da, dl = if w.along == "a" then 0 else side, if w.along == "a" then side else 0
	local face = off + side * 0.5
	words(out, w.name, if w.along == "a" then mid else w.at + face, w.top + 3.6, if w.along == "a" then w.at + face else mid, da, dl, wide + 4, 3, GOLD)
end

local function partitions(out: Out)
	local W = Halls.WAYS
	local function gap(w: any): { Gap }
		return { { from = w.from, to = w.to, top = w.top } }
	end
	local ia, i0, i1 = M.IN_A, M.IN_L0, M.IN_L1
	local function run(along: string, at: number, from: number, to: number, gaps: { Gap }?): Run
		return { along = along, at = at, from = from, to = to, y0 = 0, y1 = 0, gaps = gaps }
	end
	-- Round the halls: the gallery's side, then each hall's own.
	lining(out, run("a", i1, -ia, ia, gap(W[1])), 1, 1, PAPER.ring)
	lining(out, run("a", i0, -ia, ia), -1, 1, PAPER.ring)
	lining(out, run("l", ia, i0, i1), 1, 1, PAPER.ring)
	lining(out, run("l", -ia, i0, i1), -1, 1, PAPER.ring)
	-- (Its corners are round, each layer as far out as `lining` has it.)
	for _, a in { -ia, ia } do
		for _, l in { i0, i1 } do
			local inside = { tier = "inside" }
			drum(out, "Wall", a, l, 1, P, CEIL, PAPER.ring[2], { solid = true, tier = "inside" })
			drum(out, "Panelling", a, l, 1.3, P, P + PANEL, PAPER.ring[1], inside)
			drum(out, "PanelRail", a, l, 1.5, P + PANEL, P + PANEL + 0.5, BRASS, { m = "Metal", tier = "inside" })
			drum(out, "Skirting", a, l, 1.49, P, P + 0.93, DARK, inside)
		end
	end
	lining(out, run("a", i1, -48, 48, gap(W[1])), -1, 1, PAPER.rotunda)
	lining(out, run("a", i1, -ia, -48), -1, 1, PAPER.lights)
	lining(out, run("a", i1, 48, ia), -1, 1, PAPER.crash)
	lining(out, run("l", -ia, -50, i1), 1, 1, PAPER.lights)
	lining(out, run("l", ia, -50, i1), -1, 1, PAPER.crash)
	lining(out, run("l", -ia, i0, -50), 1, 1, PAPER.engine)
	lining(out, run("l", ia, i0, -50), -1, 1, PAPER.engine)
	lining(out, run("a", i0, -ia, ia), 1, 1, PAPER.engine)
	-- Between them (4 thick).
	lining(out, run("a", -50, -ia, ia, gap(W[2])), -1, 2, PAPER.engine)
	lining(out, run("a", -50, -48, 48, gap(W[2])), 1, 2, PAPER.rotunda)
	lining(out, run("a", -50, -ia, -48), 1, 2, PAPER.lights)
	lining(out, run("a", -50, 48, ia), 1, 2, PAPER.crash)
	lining(out, run("l", -48, -50, i1, gap(W[3])), 1, 2, PAPER.rotunda)
	lining(out, run("l", 48, -50, i1, gap(W[4])), -1, 2, PAPER.rotunda)
	lining(out, run("l", -48, -50, i1, gap(W[3])), -1, 2, PAPER.lights)
	lining(out, run("l", 48, -50, i1, gap(W[4])), 1, 2, PAPER.crash)
	doorway(out, W[1], 1)
	doorway(out, W[2], 1)
	doorway(out, W[3], 1)
	doorway(out, W[4], -1)
	-- The wall's thickness in each doorway.
	for _, w in W do
		local mid = (w.from + w.to) / 2
		for _, q in { -1, 1 } do
			local x = mid + q * ((w.to - w.from) / 2 - 0.1)
			if w.along == "a" then
				add(out, "DoorReveal", "Block", x, (P + w.top) / 2, w.at, 0.3, w.top - P, w.thick + 0.1, CREAM_D, { tier = "inside" })
			else
				add(out, "DoorReveal", "Block", w.at, (P + w.top) / 2, x, w.thick + 0.1, w.top - P, 0.3, CREAM_D, { tier = "inside" })
			end
		end
		if w.along == "a" then
			add(out, "DoorReveal", "Block", mid, w.top - 0.1, w.at, w.to - w.from, 0.3, w.thick + 0.1, CREAM_D, { tier = "inside" })
		else
			add(out, "DoorReveal", "Block", w.at, w.top - 0.1, mid, w.thick + 0.1, 0.3, w.to - w.from, CREAM_D, { tier = "inside" })
		end
	end
	-- The halls' floors.
	local function floor(n: string, a0: number, a1: number, l0: number, l1: number, c: string, m: string)
		slab(out, n, a0, a1, P, F, l0, l1, c, { solid = true, tier = "near", m = m })
	end
	floor("RotundaFloor", -46, 46, -48, 75, "#6f6480", "Marble")
	floor("EngineFloor", -115, 115, -95, -52, "#8a5547", "Marble")
	floor("LightsFloor", -115, -50, -48, 75, "#5c3a28", "WoodPlanks")
	floor("CrashFloor", 50, 115, -48, 75, "#a5b3be", "Concrete")
	for _, w in Halls.WAYS do
		local mid, long = (w.from + w.to) / 2, w.to - w.from
		if w.along == "a" then
			add(out, "Threshold", "Block", mid, (P + F) / 2, w.at, long, F - P, w.thick, BRASS, { solid = true, m = "Metal", tier = "inside" })
		else
			add(out, "Threshold", "Block", w.at, (P + F) / 2, mid, w.thick, F - P, long, BRASS, { solid = true, m = "Metal", tier = "inside" })
		end
	end
	model(out, "checksrotunda", 0, F + 0.03, 13.5, { shadow = false })
	model(out, "checksengine", 0, F + 0.03, -73.5, { shadow = false })
	model(out, "checkscrash", 82.5, F + 0.03, 13.5, { shadow = false })
end

-- ---------------------------------------------------------------------------------------------
-- What's in them.

-- A lamp hanging from the ceiling (lit: it lights the room too).
local function pendant(out: Out, a: number, l: number, colour: string?, range: number?)
	model(out, "pendant", a, CEIL, l, { shadow = false })
	if colour then
		add(out, "LampLight", "Ball", a, CEIL - 10, l, 0.4, 0.4, 0.4, colour, { t = 1, tier = "inside", light = { range = range or 52, brightness = 1.1, colour = colour } })
	end
end
-- A picture on a wall that looks (da, dl): one of the exhibits, side on, in a gilt frame.
local SKY = { "#3f7fa0", "#c9803a", "#4f8a5e", "#8a4f7e", "#b8574a", "#4a5f9a" }
local function painting(out: Out, a: number, y: number, l: number, da: number, dl: number, car: number, k: number)
	local ry = Halls.facing(da, dl)
	local function canvas(n: string, up: number, h: number, off: number, c: string)
		local p = add(out, n, "Block", a + da * off, y + up * k, l + dl * off, 12.6 * k, h * k, 0.2, c, { tier = "inside" })
		p.ry = ry
	end
	canvas("Canvas", 0, 9.6, 0.1, SKY[(car - 1) % #SKY + 1])
	canvas("CanvasGround", -3.2, 3.2, 0.2, "#2c2038")
	model(out, "frame", a + da * 0.3, y, l + dl * 0.3, { ry = ry, k = k, shadow = false })
	model(out, `car{car}`, a + da * 0.45, y - 3.3 * k, l + dl * 0.45, { ry = ry + HALF_PI, k = 0.47 * k, flat = 0.03, groups = { "body", "lamps" }, tier = "fine", shadow = false })
end

local function plinth(out: Out, a: number, l: number, r: number, h: number, floor: number)
	drum(out, "Plinth", a, l, r, floor, floor + h, "#efe6d4", { solid = true, tier = "inside", m = "Marble", shadow = true })
end
-- A plaque on a stand, looking (da, dl): a title over a line or two.
local function plaque(out: Out, a: number, l: number, floor: number, da: number, dl: number, title: string, line: string, w: number?, tag: string?)
	local wide = w or 6
	drum(out, "LecternStand", a, l, 0.2, floor, floor + 3, BRASS, { m = "Metal", tier = "inside" })
	drum(out, "LecternFoot", a, l, 0.9, floor, floor + 0.2, BRASS, { m = "Metal", tier = "inside" })
	local ry = Halls.heading(da, dl)
	for _, b in { { "LecternEdge", wide + 0.4, 3, 0.2, BRASS, "Metal", 0 }, { "Lectern", wide, 2.6, 0.4, DARK, "SmoothPlastic", 0 } } :: { { any } } do
		local p = add(out, b[1], "Block", a + da * b[7], floor + 3.9, l + dl * b[7], b[2], b[3], b[4], b[5], { m = b[6], tier = "inside", rx = 0.5 })
		p.ry = ry
	end
	-- (Lying on its slope: up the board is up and back.)
	local function line1(text: string, up: number, h: number, c: string): any
		local out1, y = 0.27 * math.cos(0.5) - up * math.sin(0.5), floor + 3.9 + up * math.cos(0.5) + 0.27 * math.sin(0.5)
		local p = words(out, text, a + da * out1, y, l + dl * out1, da, dl, wide - 0.4, h, c, { ts = "none", px = 40, pad = 0.04 })
		p.rx = 0.5
		return p
	end
	line1(title, 0.5, 1.2, GOLD)
	line1(line, -0.62, 0.86, "#ffffff").tag = tag
end

-- An exhibit on its plinth, in slot `slot`, its number and its plaque.
function Halls.exhibit(out: Out, slot: number, car: number, groups: { string }?)
	local s, e = M.SLOTS[slot], M.EXHIBITS[car]
	local floor = F
	local len = math.sqrt(s.da * s.da + s.dl * s.dl)
	local da, dl = s.da / len, s.dl / len
	-- (Turned part side on to whoever's reading its plaque, some one way and some the other.)
	local turn = Halls.heading(da, dl) + (if slot % 2 == 0 then 0.95 else -0.95)
	local seat = e.seat
	for _, p in model(out, `car{car}`, s.a, floor + M.PLINTH_H, s.l, { ry = turn, groups = groups or { "body", "lamps" }, shadow = true }) do
		p.exhibit = car
	end
	-- (Solid up to its roof, or in an open one to just under whoever's sitting in it.)
	local tall = if seat then seat[2] - 1.3 else 6
	add(out, "ExhibitBlock", "Block", s.a, floor + M.PLINTH_H + tall / 2, s.l, 8.6, tall, 18, "#ffffff", { solid = true, t = 1, ry = turn, tier = "inside" })
	if seat then
		-- The driver's seat (client/MotorMuseum makes it one you can sit in): it faces the car's way.
		add(out, "DriverSeat", "Block", s.a, floor + M.PLINTH_H, s.l, 1.6, 0.2, 1.6, "#ffffff", { t = 1, ry = turn, tier = "inside", sit = { -1.45, seat[2], -seat[1] } })
	end
	plaque(out, s.a + da * (M.PLINTH_R + 1.9), s.l + dl * (M.PLINTH_R + 1.9), floor, da, dl, `{car}  {string.upper(e.name)}`, `{e.year}, {e.cylinders} CYLINDERS`)
end
-- Everything about the exhibits that changes with the day.
function Halls.exhibits(day: number): { Piece }
	local out: Out = {}
	for slot, car in M.arrangement(day) do
		Halls.exhibit(out, slot, car)
	end
	return out
end

local function rotunda(out: Out)
	model(out, "medallion", 0, F + 0.06, 8, { shadow = false })
	local p17 = M.PLINTH17
	drum(out, "Plinth17", p17.a, p17.l, p17.r, F, F + p17.h, "#efe6d4", { solid = true, tier = "inside", m = "Marble", shadow = true })
	drum(out, "Plinth17Top", p17.a, p17.l, p17.r - 1.4, F + p17.h, F + p17.h + 0.06, "#4a2a5e", { tier = "inside" })
	model(out, "plinthrim", p17.a, F, p17.l, { k = p17.r / 11.5, shadow = false })
	model(out, "ropes", p17.a, F, p17.l, { k = 1.24, shadow = false })
	plaque(out, p17.a, p17.l + p17.r + 5, F, 0, 1, "PLINTH 17", "EMPTY SINCE 1974", 7.4, "plinth17")
	for _, s in M.SLOTS do
		plinth(out, s.a, s.l, M.PLINTH_R, M.PLINTH_H, F)
		model(out, "plinthrim", s.a, F, s.l, { shadow = false })
		if s.hall == "rotunda" then
			-- (Roped off round the back; open to whoever's reading.)
			model(out, "ropes", s.a, F, s.l, { ry = Halls.facing(s.da, s.dl), shadow = false, tier = "fine" })
		end
	end
	-- Tall columns between the bays, and banners by the way in.
	for i = 0, 3 do
		for _, e in { -1, 1 } do
			local th = i * HALF_PI + e * math.rad(16)
			local a, l = math.sin(th) * 43, 8 + math.cos(th) * 43
			model(out, "column", a, F, l, { k = (CEIL - F) / 24, shadow = false })
			drum(out, "ColumnBlock", a, l, 2.7, F, CEIL, CREAM, { solid = true, t = 1, tier = "inside" })
		end
	end
	for _, q in { -1, 1 } do
		slab(out, "Banner", q * 25 - 3.4, q * 25 + 3.4, 15, 30, 74.4, 74.7, if q < 0 then "#7a1f34" else TEAL, { m = "Fabric", shade = true, tier = "inside" })
		slab(out, "BannerRod", q * 25 - 4, q * 25 + 4, 29.8, 30.5, 74, 74.6, BRASS, { m = "Metal", tier = "inside" })
		words(out, "17", q * 25, 23, 74.3, 0, -1, 6, 6, GOLD, { ts = "none" })
	end
	add(out, "DomeLight", "Ball", 0, 40, 8, 0.4, 0.4, 0.4, "#fff0d0", { t = 1, tier = "inside", light = { range = 60, brightness = 1.4, colour = "#fff0d0" } })
	-- Two dark lines of rubber off the plinth by the Hall of Lights, straight to the wall.
	for _, e in { -1.7, 1.7 } do
		local n = 7
		for i = 0, n - 1 do
			local t = (i + 0.5) / n
			local a, l = -22.5 - 21.5 * t, -20 + 6 * math.sin(t * 1.5) + e
			local p = add(out, "SkidMark", "Block", a, F + 0.08, l, 21.5 / n + 0.5, 0.06, 0.7, "#17121c", { tier = "fine" })
			p.ry = -math.atan2(6 * 1.5 * math.cos(t * 1.5), -21.5) + PI
		end
	end
end

-- The Hall of Lights: the big screen, three sculptures of car parts on turntables, the Duchess, whose
-- lamps throw their shadows on it.
Halls.SCREEN = { a = -114.4, l0 = -45, l1 = 13, y0 = 3, y1 = 31 }
Halls.SCULPTURES = { { a = -92, l = -35 }, { a = -92, l = -17 }, { a = -92, l = 1 } }
Halls.DUCHESS = { a = -65.5, l = -20 }
local function lights(out: Out)
	local S = Halls.SCREEN
	slab(out, "Screen", S.a - 0.2, S.a + 0.2, S.y0, S.y1, S.l0, S.l1, "#f2e2c0", { tier = "inside" })
	for _, y in { S.y0, S.y1 } do
		slab(out, "ScreenEdge", S.a - 0.3, S.a + 0.7, y - 0.5, y + 0.5, S.l0 - 0.6, S.l1 + 0.6, BRASS, { m = "Metal", tier = "inside" })
	end
	for _, l in { S.l0 + 2.6, S.l1 + 1.2 } do
		model(out, "curtain", S.a + 1.8, F, l, { ry = HALF_PI, k = 1.06, shadow = false })
	end
	for i = 0, 11 do
		drum(out, "Valance", S.a + 1.6, S.l0 + 1 + i * 5.1, 2.7, S.y1 - 1.4, CEIL, "#7a1f34", { tier = "inside", m = "Fabric" })
	end
	for i, s in Halls.SCULPTURES do
		drum(out, "Turntable", s.a, s.l, 5.6, F, F + 1.6, DARK, { solid = true, tier = "inside", shadow = true })
		drum(out, "TurntableEdge", s.a, s.l, 5.75, F + 1.3, F + 1.55, BRASS, { m = "Metal", tier = "inside" })
		model(out, `sculpture{i}`, s.a, F + 1.6, s.l, { ry = ({ 0.7, 2.1, 4.4 })[i], tag = `sculpture{i}`, shadow = true })
		drum(out, "SculptureBlock", s.a, s.l, 2.4, F + 1.6, F + 9, DARK, { solid = true, t = 1, tier = "inside" })
	end
	plaque(out, -82, -44.5, F, 0.5, 0.86, "SHADOW PIECES", "MADE FROM OLD CARS", 7)
	local D = Halls.DUCHESS
	model(out, "duchess", D.a, F, D.l, { ry = Halls.heading(-1, 0), groups = { "body", "lamps", "wheel1", "wheel2", "wheel3", "wheel4" }, tag = "duchess", shadow = true })
	add(out, "DuchessBlock", "Block", D.a, F + 6, D.l, 18, 12, 9, DARK, { solid = true, t = 1, tier = "inside" })
	plaque(out, -61, -33, F, 0, -1, "THE DUCHESS", "1911, OLDEST OF ALL", 7)
	-- The lighting rig overhead.
	for _, l in { -36, -16, 4 } do
		for _, y in { 30, 32.6 } do
			slab(out, "Truss", -112, -51, y - 0.25, y + 0.25, l - 0.25, l + 0.25, "#5a5470", { m = "Metal", tier = "inside" })
		end
		for i = 0, 11 do
			local p = add(out, "TrussWeb", "Block", -109 + i * 5.1, 31.3, l, 0.3, 4.6, 0.3, "#5a5470", { m = "Metal", tier = "fine" })
			p.rz = if i % 2 == 0 then 0.95 else -0.95
		end
		for _, a in { -100, -78, -58 } do
			model(out, "stagelamp", a, 28, l, { ry = Halls.facing(-1, 0), shadow = false })
		end
	end
	pendant(out, -82, 44.5, "#ffc98f", 50)
	add(out, "HallLight", "Ball", -84, 24, -16, 0.4, 0.4, 0.4, "#ffcf9a", { t = 1, tier = "inside", light = { range = 56, brightness = 1.2, colour = "#ffcf9a" } })
end

-- Big Six, made SIX of the size he's drawn at (tools/models/props/motor/things.mjs): his six bores'
-- places, and how far his pistons go up and down.
local SIX = 0.62
Halls.BIG_SIX = { a = 0, l = -80, k = SIX, step = 22 * SIX, first = -55 * SIX, crank = 20 * SIX, throw = 8 * SIX, rod = 24 * SIX, r = 9 * SIX, phase = { 0, 2.09, 4.19, 4.19, 2.09, 0 } }
-- Where bore i's crank pin, and its piston's top, are with the crank turned by `turn` (heights over his
-- foot, the pin's reach towards the front).
function Halls.stroke(i: number, turn: number): (number, number, number)
	local B = Halls.BIG_SIX
	local th = B.phase[i] + turn
	local py, pz = B.crank + math.cos(th) * B.throw, math.sin(th) * B.throw
	return py, pz, py + math.sqrt(B.rod * B.rod - pz * pz)
end
local function engine(out: Out)
	local B = Halls.BIG_SIX
	model(out, "bigsix", B.a, F, B.l, { groups = { "body" }, shadow = true, tier = "inside" })
	model(out, "bigsix", B.a, F, B.l, { groups = { "shut" }, shadow = false, tag = "bigsix:shut" })
	slab(out, "BigSixBlock", -42.2, 42.2, F, F + 5, B.l - 10.6, B.l + 10.6, DARK, { solid = true, t = 1, tier = "inside" })
	slab(out, "BigSixBlock", -42.2, 42.2, F, F + 42, B.l - 12.8, B.l - 9.4, DARK, { solid = true, t = 1, tier = "inside" })
	slab(out, "BigSixBlock", -44, 44, F + 42.6, F + 48.4, B.l - 10.5, B.l + 10.5, DARK, { solid = true, t = 1, tier = "inside" })
	for i = 1, 6 do
		local a = B.a + B.first + (i - 1) * B.step
		local _, pz, top = Halls.stroke(i, 0.55)
		model(out, "piston", a, F + top + 3 * SIX, B.l, { tag = `piston{i}`, shadow = false })
		model(out, "crank", a, F + B.crank, B.l, { tag = `crank{i}`, shadow = false })
		-- (The rod leans from the piston down to the pin: its own top is its small end.)
		for _, p in model(out, "conrod", a, F + top, B.l, { tag = `rod{i}`, shadow = false }) do
			local lean = math.asin(math.clamp(pz / B.rod, -1, 1))
			local down = p.y - (F + top)
			p.y = F + top + down * math.cos(lean)
			p.v = B.l - down * math.sin(lean)
			p.rx = -lean
		end
	end
	words(out, "BIG SIX", 0, F + 73 * SIX, B.l + 18.6 * SIX, 0, 1, 19, 3.2, GOLD, { ts = "none" })
	for _, a in { -20, 20 } do
		model(out, "gauge", a, F + 7.4, B.l + 11.4, { shadow = false })
	end
	plaque(out, 22, -61.5, F, 0, 1, "BIG SIX", "HE ONCE LIT THE CITY", 7)
	-- A brass rail before him.
	for i = 0, 8 do
		drum(out, "RailPost", -48 + i * 12, -64.5, 0.25, F, F + 3.4, BRASS, { m = "Metal", tier = "inside" })
	end
	slab(out, "Rail", -48, 48, F + 3.2, F + 3.6, -64.7, -64.3, BRASS, { m = "Metal", tier = "inside" })
	-- Great gears on the end walls, pipes round the room.
	for _, q in { -1, 1 } do
		model(out, "gear1", q * 113.9, 22, -80, { ry = -q * HALF_PI, tag = "gear1", shadow = false, k = 0.95 })
		model(out, "gear2", q * 113.7, 14.6, -66.4, { ry = -q * HALF_PI, tag = "gear2", shadow = false, k = 0.95 })
		for _, y in { 30, 31.6 } do
			slab(out, "Pipe", if q < 0 then -114 else 47, if q < 0 then -47 else 114, y - 0.4, y + 0.4, -94.6, -93.8, "#c77b45", { m = "Metal", tier = "inside" })
		end
		pendant(out, q * 82.5, -73, "#ffb870", 50)
	end
	add(out, "BayLight", "Ball", 0, 56, -58, 0.4, 0.4, 0.4, "#ffd9a0", { t = 1, tier = "inside", light = { range = 60, brightness = 1.4, colour = "#ffd9a0" } })
	add(out, "HallLight", "Ball", 0, 20, -58, 0.4, 0.4, 0.4, "#ffc98f", { t = 1, tier = "inside", light = { range = 50, brightness = 1, colour = "#ffc98f" } })
end

-- The Crash Lab: the sled's rails up to the barrier, the fuse board, the Bumps standing about.
Halls.FUSE_BOARD = { a = 114.2, l = -14 }
Halls.BUMPS = {
	{ a = 66, l = -33, pose = "wave", da = 0, dl = 1 },
	{ a = 100, l = -38, pose = "stand", da = -0.6, dl = 0.8 },
	{ a = 73, l = -9, pose = "reach", da = 0.4, dl = -0.9 },
	{ a = 94, l = -20, pose = "stand", da = -1, dl = 0.2 },
	{ a = 57, l = -18, pose = "creep", da = 1, dl = 0.1 },
	{ a = 104, l = 4, pose = "stand", da = -0.8, dl = -0.5 },
}
local function crash(out: Out)
	-- Rails and sleepers, the hazard lines each side, the barrier.
	for _, q in { -1, 1 } do
		slab(out, "SledRail", 82.5 + q * 2.6 - 0.3, 82.5 + q * 2.6 + 0.3, F, F + 0.25, -40, 13, "#c4ccd6", { m = "Metal", tier = "inside" })
		slab(out, "HazardLine", 82.5 + q * 9 - 0.9, 82.5 + q * 9 + 0.9, F, F + 0.06, -40, 13, "#f2c230", { tier = "inside" })
		for i = 0, 12 do
			local p = add(out, "HazardStripe", "Block", 82.5 + q * 9, F + 0.05, -38 + i * 4, 1.9, 0.07, 1.2, "#1b2028", { tier = "fine" })
			p.ry = 0.5
		end
	end
	for i = 0, 12 do
		slab(out, "Sleeper", 80, 85, F, F + 0.12, -38.6 + i * 4, -37.4 + i * 4, "#1b2028", { tier = "fine" })
	end
	slab(out, "Barrier", 73, 92, F, F + 11, -47.5, -42, "#e8e2d4", { solid = true, tier = "inside", m = "Concrete", shadow = true })
	for i = 0, 2 do
		slab(out, "BarrierStripe", 72.9, 92.1, F + 0.4 + i * 1.3, F + 1.7 + i * 1.3, -47.4, -41.9, if i % 2 == 0 then "#f2c230" else "#1b2028", { tier = "inside" })
	end
	words(out, "CRASH LAB", 82.5, F + 7.6, -41.85, 0, 1, 16, 4, "#14202c", { ts = "none" })
	-- The sled, a tyre stack on its nose.
	slab(out, "Sled", 79, 86, F + 0.3, F + 1.5, -6, 6, "#f2c230", { solid = true, m = "Metal", tier = "inside", shadow = true })
	slab(out, "SledFrame", 79.4, 85.6, F + 1.5, F + 4.4, 3.6, 4.6, "#33485a", { solid = true, m = "Metal", tier = "inside" })
	model(out, "dummystand", 82.5, F + 1.5, 0.6, { ry = Halls.facing(0, -1) })
	model(out, "tyres", 82.5, F + 1.5, -4, { k = 0.8 })
	-- The Bumps.
	for i, b in Halls.BUMPS do
		model(out, `dummy{b.pose}`, b.a, F, b.l, { ry = Halls.facing(b.da, b.dl), tag = `bump{i}` })
	end
	plaque(out, 54.6, -5, F, -1, 0, "THE BUMPS", "20,000 CRASHES EACH", 7)
	-- The fuse board on the wall, three slots in it.
	local B = Halls.FUSE_BOARD
	add(out, "FuseBoard", "Block", B.a, F + 9, B.l, 1, 10, 13, "#33485a", { tier = "inside", m = "Metal" })
	add(out, "FuseBoardEdge", "Block", B.a + 0.2, F + 9, B.l, 0.9, 10.8, 13.8, "#c4ccd6", { tier = "inside", m = "Metal" })
	for i = -1, 1 do
		add(out, "FuseSlot", "Block", B.a - 0.5, F + 8, B.l + i * 3.8, 0.4, 6, 2.6, "#1b2028", { tier = "inside" })
		add(out, "FuseLamp", "Ball", B.a - 0.6, F + 12.4, B.l + i * 3.8, 0.9, 0.9, 0.9, "#5ce39a", { tier = "inside", m = "Neon", tag = `fuselamp{i + 2}` })
		add(out, "Fuse", "Cylinder", B.a - 0.8, F + 8, B.l + i * 3.8, 3.8, 1.3, 1.3, "#7fe0ff", { tier = "inside", m = "Neon", rz = HALF_PI, tag = `fuse{i + 2}` })
		for _, e in { -1, 1 } do
			add(out, "FuseCap", "Cylinder", B.a - 0.8, F + 8 + e * 1.9, B.l + i * 3.8, 0.6, 1.6, 1.6, BRASS, { tier = "inside", m = "Metal", rz = HALF_PI, tag = `fuse{i + 2}` })
		end
	end
	words(out, "LAB POWER", B.a - 0.62, F + 15.4, B.l, -1, 0, 9, 1.8, "#ffffff")
	-- Screens and targets along the other walls, trusses over it all, cones and tyres.
	for _, l in { -34, 13 } do
		add(out, "Monitor", "Block", 114.6, 19, l, 0.8, 8, 12, "#1b2028", { tier = "inside" })
		add(out, "MonitorGlass", "Block", 114.1, 19, l, 0.3, 6.8, 10.8, "#1f5a74", { tier = "inside" })
		for i = 0, 8 do
			local h = if i == 4 then 4 elseif i == 5 then 2.6 else 0.5
			add(out, "MonitorTrace", "Block", 113.9, 19 + (if i == 5 then -0.8 else 0), l - 4.4 + i * 1.1, 0.1, h, 0.4, "#7fe0ff", { tier = "fine", m = "Neon" })
		end
	end
	for _, s in { { 57, -47.6 }, { 104, -47.6 } } do
		for i, r in { 4.6, 3.1, 1.6 } do
			local p = add(out, "Target", "Cylinder", s[1], 18, s[2] + i * 0.12, 0.2, r * 2, r * 2, if i % 2 == 1 then "#f2c230" else "#1b2028", { tier = "inside" })
			p.ry = HALF_PI
		end
	end
	for _, l in { -34, -12, 10 } do
		for _, y in { 30, 33 } do
			slab(out, "Truss", 51, 114.5, y - 0.3, y + 0.3, l - 0.3, l + 0.3, "#4a6478", { m = "Metal", tier = "inside" })
		end
		for i = 0, 11 do
			local p = add(out, "TrussWeb", "Block", 54 + i * 5.2, 31.5, l, 0.3, 5, 0.3, "#4a6478", { m = "Metal", tier = "fine" })
			p.rz = if i % 2 == 0 then 0.95 else -0.95
		end
		for _, a in { 66, 99 } do
			add(out, "LabLamp", "Block", a, 29.4, l, 7, 0.7, 2.2, "#dcefff", { m = "Neon", tier = "inside" })
		end
	end
	for _, c in { { 70, 9 }, { 95, 11 }, { 72, -39 }, { 93.5, -38 } } do
		model(out, "cone", c[1], F, c[2], {})
	end
	for _, c in { { 54, -44 }, { 58.6, -44.4 }, { 111, -45 } } do
		model(out, "tyres", c[1], F, c[2], {})
		drum(out, "TyreBlock", c[1], c[2], 2.3, F, F + 5.6, INK, { solid = true, t = 1, tier = "inside" })
	end
	pendant(out, 82.5, 44.5, "#d6ecff", 50)
	add(out, "HallLight", "Ball", 82.5, 24, -14, 0.4, 0.4, 0.4, "#d6ecff", { t = 1, tier = "inside", light = { range = 58, brightness = 1.2, colour = "#d6ecff" } })
end

-- The Ring Gallery: brass lines round its floor, pictures, lamps, benches, Pip on his stand.
Halls.PIP = { a = -131, l = -30 }
local function ring(out: Out)
	for _, off in { 119.5, 143 } do
		local l0, l1 = L0 + (A - off), L1 - (A - off)
		local straight = if off > 130 then R - 5 else 4
		for _, q in { -1, 1 } do
			slab(out, "FloorLine", q * off - 0.2, q * off + 0.2, P, P + 0.05, l0 + straight, l1 - straight, BRASS, { tier = "fine" })
		end
		for _, l in { l0, l1 } do
			slab(out, "FloorLine", straight - off, off - straight, P, P + 0.05, l - 0.2, l + 0.2, BRASS, { tier = "fine" })
			-- (Round each corner: the outer line's bend is a big one, the inner line's small.)
			for _, q in { -1, 1 } do
				model(out, if off > 130 then "linebend1" else "linebend2", q * (off - straight), P + 0.05, if l < 0 then l + straight else l - straight, { ry = Halls.facing(q, if l < 0 then -1 else 1) - PI / 4, shadow = false, tier = "fine" })
			end
		end
	end
	local n = 0
	local function hang(a: number, l: number, da: number, dl: number)
		n += 1
		painting(out, a, 20, l, da, dl, ({ 5, 9, 7, 13, 10, 1, 16, 3, 14, 11, 2, 15, 6, 4, 12, 8 })[(n - 1) % 16 + 1], 1.25)
	end
	for _, l in { -72, -36, 0, 36 } do
		hang(117.2, l, 1, 0)
	end
	for _, l in { 50, 14, -72 } do
		hang(-117.2, l, -1, 0)
	end
	for _, a in { -84, -42, 0, 42, 84 } do
		hang(a, -97.2, 0, -1)
	end
	for _, a in { -88, 66, 96 } do
		hang(a, 77.2, 0, 1)
	end
	for _, a in { -63, -21, 21, 63 } do
		hang(a, -125.8, 0, 1)
	end
	-- (Bigger ones in the halls, and lamps between them.)
	for i, h in { { -82.5, 74.8, 0, -1 }, { -114.8, 44.5, 1, 0 }, { 82.5, 74.8, 0, -1 }, { 114.8, 44.5, -1, 0 } } do
		painting(out, h[1], 21.5, h[2], h[3], h[4], ({ 6, 11, 14, 1 })[i], 1.6)
		for _, e in { -16, 16 } do
			local a, l = h[1] + (if h[3] == 0 then e else 0), h[2] + (if h[3] == 0 then 0 else e)
			model(out, "sconce", a + h[3] * 0.3, 16, l + h[4] * 0.3, { ry = Halls.facing(h[3], h[4]), shadow = false, tier = "fine" })
		end
	end
	-- Lamps down the middle of the drive, every other one lighting it.
	for i, s in { { -131, 60 }, { -131, 10 }, { -131, -30 }, { -131, -80 }, { -80, -111 }, { -27, -111 }, { 27, -111 }, { 80, -111 }, { 131, -80 }, { 131, -30 }, { 131, 20 }, { 131, 64 }, { 88, 91 }, { 44, 91 }, { -44, 91 }, { -88, 91 } } do
		pendant(out, s[1], s[2], if i % 2 == 0 then "#ffd9a8" else nil, 58)
	end
	for _, l in { -54, -18, 18 } do
		model(out, "sconce", 117.6, 16, l, { ry = HALF_PI, shadow = false, tier = "fine" })
	end
	for _, a in { -63, -21, 21, 63 } do
		model(out, "sconce", a, 16, -97.6, { ry = PI, shadow = false, tier = "fine" })
	end
	for _, b in M.BENCHES do
		model(out, "bench", b.a, P, b.l, { ry = Halls.facing(b.da, b.dl), shadow = false })
		add(out, "BenchSeat", "Block", b.a, P + M.BENCH_SEAT / 2, b.l, if b.da == 0 then 9 else 2.8, M.BENCH_SEAT, if b.da == 0 then 2.8 else 9, "#7a4a2a", { solid = true, t = 1, tier = "inside" })
	end
	-- Pip, on a low stand at the drive's edge.
	local q = Halls.PIP
	slab(out, "PipStand", q.a - 7, q.a + 7, P, P + 0.8, q.l - 11, q.l + 11, "#efe6d4", { solid = true, m = "Marble", tier = "inside", tag = "pipstand" })
	slab(out, "PipStandEdge", q.a - 7.2, q.a + 7.2, P, P + 0.3, q.l - 11.2, q.l + 11.2, BRASS, { m = "Metal", tier = "inside", tag = "pipstand" })
	model(out, "pip", q.a, P + 0.8, q.l, { groups = { "body", "lamps", "wheel1", "wheel2", "wheel3", "wheel4" }, tag = "pip", shadow = true })
	add(out, "PipBlock", "Block", q.a, P + 3.4, q.l, 8, 5, 17, INK, { solid = true, t = 1, tier = "inside", tag = "pipstand" })
	local from = #out
	plaque(out, q.a, q.l + 14, P, 0, 1, "7  PIP", "FASTEST IN VELORA, 1934", 7.4)
	for i = from + 1, #out do
		out[i].tag = "pipstand" -- (all of it away at night, when he's off it: client/MotorNight)
	end
end

-- The lobby inside the front doors: Marge's ticket desk, the clock, old petrol pumps.
Halls.PUMPS = { { a = -62, l = 84 }, { a = -67, l = 82 }, { a = -72, l = 84 } }
local function lobby(out: Out)
	local D = M.DESK
	slab(out, "TicketDesk", D.a - 11, D.a + 11, P, P + 2.8, D.l - 2, D.l + 2, "#6b3b2a", { solid = true, m = "Wood", tier = "inside", shadow = true })
	slab(out, "DeskTop", D.a - 11.6, D.a + 11.6, P + 2.8, P + 3.2, D.l - 2.6, D.l + 2.6, CREAM, { solid = true, m = "Marble", tier = "inside" })
	-- (Marge's step behind it.)
	slab(out, "DeskStep", D.a - 9, D.a + 9, P, P + M.MARGE.y, D.l - 6.4, D.l - 2, "#5c3a28", { m = "Wood", tier = "inside", solid = true })
	for i = -2, 2 do
		slab(out, "DeskPanel", D.a + i * 4.3 - 1.7, D.a + i * 4.3 + 1.7, P + 0.8, P + 2.4, D.l + 2, D.l + 2.25, "#7f4a34", { m = "Wood", tier = "inside" })
	end
	slab(out, "DeskFoot", D.a - 11.1, D.a + 11.1, P, P + 0.5, D.l + 1.9, D.l + 2.3, BRASS, { m = "Metal", tier = "inside" })
	model(out, "till", D.a + 6.6, P + 3.2, D.l, { shadow = false })
	model(out, "bell", D.a - 3.6, P + 3.2, D.l + 1, { shadow = false })
	model(out, "postcards", D.a - 8.4, P + 3.2, D.l, { shadow = false })
	for _, q in { -1, 1 } do
		drum(out, "SignPost", D.a + q * 9.6, D.l - 1.6, 0.25, P + 3.2, P + 12.4, BRASS, { m = "Metal", tier = "inside" })
	end
	slab(out, "DeskBoard", D.a - 10.4, D.a + 10.4, P + 10, P + 14.4, D.l - 1.9, D.l - 1.3, DARK, { tier = "inside" })
	slab(out, "DeskBoardEdge", D.a - 10.8, D.a + 10.8, P + 9.6, P + 14.8, D.l - 2, D.l - 1.5, BRASS, { m = "Metal", tier = "inside" })
	words(out, "TICKETS", D.a, P + 12.9, D.l - 1.2, 0, 1, 18, 2.4, GOLD)
	words(out, "FREE TODAY", D.a, P + 10.9, D.l - 1.2, 0, 1, 14, 1.4, "#ffffff")
	-- The clock over the doors; its hands are the client's to turn.
	local C = M.CLOCK
	model(out, "clock", C.a, C.y, C.l, { ry = PI, shadow = false })
	add(out, "HourHand", "Block", C.a, C.y, C.l - 0.8, 0.5, 2.2, 0.12, INK, { tier = "inside", tag = "hourhand" })
	add(out, "MinuteHand", "Block", C.a, C.y, C.l - 0.95, 0.32, 3.2, 0.12, INK, { tier = "inside", tag = "minutehand" })
	-- (The drive's wall over the front doors, inside the tower.)
	words(out, "THANK YOU FOR VISITING", 0, 23.1, 105.6, 0, -1, 24, 1.8, GOLD)
	for i, p in Halls.PUMPS do
		model(out, "pump", p.a, P, p.l, { k = 1.15, ry = (i - 2) * 0.25, shadow = true })
		add(out, "PumpBlock", "Block", p.a, P + 4.5, p.l, 3.6, 9, 3.2, RED, { solid = true, t = 1, tier = "inside" })
	end
	-- A round sofa to wait on.
	for _, s in { { 36, 84.5 } } do
		drum(out, "SofaSeat", s[1], s[2], 5.4, P, P + 2, RED, { solid = true, m = "Fabric", tier = "inside", shadow = true })
		drum(out, "SofaBack", s[1], s[2], 2.4, P + 2, P + 5, RED, { solid = true, m = "Fabric", tier = "inside" })
		drum(out, "SofaTrim", s[1], s[2], 5.5, P, P + 0.4, BRASS, { m = "Metal", tier = "inside" })
		drum(out, "SofaTrim", s[1], s[2], 2.5, P + 5, P + 5.3, BRASS, { m = "Metal", tier = "inside" })
	end
	for _, q in { -1, 1 } do
		model(out, "topiary", q * 13.5, P, 82, { k = 0.9, tag = "doortub" })
		drum(out, "TubBlock", q * 13.5, 82, 2.4, P, P + 3.2, TEAL, { solid = true, t = 1, tier = "inside", tag = "doortub" })
	end
end

-- The whole museum but its exhibits (Halls.exhibits: they move about from day to day). Laid out afresh
-- each time: whoever asks lets go of it once it's built.
function Halls.building(): { Piece }
	local out: Out = {}
	outside(out)
	bay(out)
	entrance(out)
	partitions(out)
	rotunda(out)
	lights(out)
	engine(out)
	crash(out)
	ring(out)
	lobby(out)
	return out
end

return Halls
