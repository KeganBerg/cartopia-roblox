--!strict
-- Mango Key's coast spots along the Coast Road (step 1b of the island plan): Palm Beach, Turtle
-- Beach, the Sea Stacks, Lighthouse Point, Snapper Bay (the fishing village), the Coral Sands Resort
-- and Surf Point. Each one sits on the road's sea side, a name arch over the way in from the road and
-- a boardwalk down to the sand. As spots for client/Farmland: { x, y, z, yaw, make } whose pieces are
-- in shared/FarmProps' shape.
--
-- Each spot's frame: its middle on the road's middle line, u along the road, v out to sea (the road's
-- edge at v = ROAD_HALF, the grass to about v 95, the sand to the water's edge at about v 158, the
-- lagoon's shallows past that). Pieces carry their real heights (the frame sits at y = 0).
-- Plain arithmetic, so the tests and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Animals = shared("Animals")

local Spots = {}

type Piece = { [string]: any }
type Out = { Piece }

local SINK = 0.6
local HALF_PI = math.pi / 2
local WATER = Island.WATER
local hash = Kit.hash

-- ---- Where they are ----------------------------------------------------------------------------

-- f: how far round the road from Port Sol's middle (a fraction of its length, either way round);
-- half: the spot's half length along the road; reach: how far out to sea its things go.
export type Def = { id: string, name: string, sub: string, icon: string, f: number, half: number, reach: number, arch: string }
Spots.LIST = {
	{ id = "palmbeach", name = "Palm Beach", sub = "Umbrellas, volleyball and the Coconut Shack", icon = "🏖️", f = 0.07, half = 88, reach = 215, arch = "PALM BEACH" },
	{ id = "turtlebeach", name = "Turtle Beach", sub = "Sea turtles nest in the dunes here", icon = "🐢", f = 0.135, half = 72, reach = 200, arch = "TURTLE BEACH" },
	{ id = "seastacks", name = "The Sea Stacks", sub = "Rock towers out in the lagoon", icon = "🪨", f = 0.25, half = 84, reach = 300, arch = "SEA STACKS" },
	{ id = "lighthousepoint", name = "Lighthouse Point", sub = "The old light on the rocks", icon = "🗼", f = 0.33, half = 60, reach = 215, arch = "LIGHTHOUSE POINT" },
	{ id = "snapperbay", name = "Snapper Bay", sub = "Fishing huts on stilts over the water", icon = "🎣", f = 0.41, half = 80, reach = 280, arch = "SNAPPER BAY" },
	{ id = "coralsands", name = "Coral Sands Resort", sub = "The pool, the cabanas and the beach", icon = "🏨", f = -0.085, half = 96, reach = 165, arch = "CORAL SANDS" },
	{ id = "surfpoint", name = "Surf Point", sub = "The Surf Club and the lifeguard tower", icon = "🏄", f = -0.25, half = 70, reach = 175, arch = "SURF POINT" },
} :: { Def }

local BY_ID: { [string]: Def } = {}
for _, d in Spots.LIST do
	BY_ID[d.id] = d
end
function Spots.get(id: string): Def?
	return BY_ID[id]
end

export type Frame = { x: number, z: number, y: number, yaw: number, c: number, s: number }
local frames: { [string]: Frame } = {}

-- A spot's frame: its middle on the road's middle line, its +z out to sea.
function Spots.frame(id: string): Frame
	local cached = frames[id]
	if cached then
		return cached
	end
	local d = BY_ID[id]
	assert(d, `no island spot {id}`)
	local x, z, y, _, _, nx, nz = Island.alongRoad(d.f * Island.ROAD_LENGTH, 0)
	local yaw = math.atan2(nx, nz)
	local F = { x = x, z = z, y = y, yaw = yaw, c = math.cos(yaw), s = math.sin(yaw) }
	frames[id] = F
	return F
end

-- (u, v) in a frame to the world's (x, z), and back. (CFrame.Angles(0, yaw, 0): its x axis is
-- (cos, -sin), its z axis (sin, cos).)
local function toWorld(F: Frame, u: number, v: number): (number, number)
	return F.x + u * F.c + v * F.s, F.z - u * F.s + v * F.c
end
local function toLocal(F: Frame, x: number, z: number): (number, number)
	local dx, dz = x - F.x, z - F.z
	return dx * F.c - dz * F.s, dx * F.s + dz * F.c
end
Spots.toWorld, Spots.toLocal = toWorld, toLocal

-- Is (x, z) on spot `id` (from the road's edge out to its reach), `margin` studs further out?
function Spots.inside(id: string, x: number, z: number, margin: number?): boolean
	local d = BY_ID[id]
	if not d then
		return false
	end
	local F = Spots.frame(id)
	local m = margin or 0
	if math.abs(x - F.x) > d.half + d.reach + m or math.abs(z - F.z) > d.half + d.reach + m then
		return false
	end
	local u, v = toLocal(F, x, z)
	return math.abs(u) <= d.half + m and v >= Island.ROAD_HALF + 2 - m and v <= d.reach + m
end

-- The spot (x, z) is on, if any.
function Spots.at(x: number, z: number, margin: number?): Def?
	for _, d in Spots.LIST do
		if Spots.inside(d.id, x, z, margin) then
			return d
		end
	end
	return nil
end

-- The ground's height under (u, v) in frame F (the sea floor out in the water).
local function ground(F: Frame, u: number, v: number): number
	local x, z = toWorld(F, u, v)
	return Island.sample(x, z).h
end
Spots.ground = ground

-- ---- Building bits ------------------------------------------------------------------------------

local WOOD = "#a77b4f"
local WOOD_DARK = "#7c5a39"
local PILE = "#6b4d31"
local THATCH = "#c9a45f"
local THATCH_DARK = "#a9823f"
local ROPE = "#d8c08a"
local WHITE = "#f4f1ea"

-- A pile from below the ground under (u, v) up to `top`.
local function pile(out: Out, F: Frame, u: number, v: number, top: number, dia: number?)
	local g = ground(F, u, v) - 1.5
	if top - g > 0.4 then
		Kit.post(out, "DeckPile", u, g, v, top - g, dia or 1.1, PILE, "Wood", { lod = "near", solid = true })
	end
end

-- A timber deck w (along u) by d (along v), its top at `top`, on piles down to the ground.
local function deck(out: Out, F: Frame, u: number, v: number, w: number, d: number, top: number, col: string?)
	Kit.box(out, "Deck", "Block", u, top - 0.35, v, w, 0.7, d, col or WOOD, "WoodPlanks", { lod = "both", solid = true })
	Kit.box(out, "DeckEdge", "Block", u, top - 0.85, v, w + 0.2, 0.5, d + 0.2, WOOD_DARK, "Wood", { lod = "near" })
	local nu, nd = math.max(1, math.ceil(w / 8)), math.max(1, math.ceil(d / 8))
	for i = 0, nu do
		for j = 0, nd do
			pile(out, F, u - w / 2 + 0.7 + i * (w - 1.4) / nu, v - d / 2 + 0.7 + j * (d - 1.4) / nd, top - 0.9)
		end
	end
end

-- The highest ground under a rectangle (sampled on a grid).
local function highest(F: Frame, u: number, v: number, w: number, d: number): number
	local h = -math.huge
	for i = 0, 4 do
		for j = 0, 4 do
			h = math.max(h, ground(F, u - w / 2 + i * w / 4, v - d / 2 + j * d / 4))
		end
	end
	return h
end
local function lowest(F: Frame, u: number, v: number, w: number, d: number): number
	local h = math.huge
	for i = 0, 4 do
		for j = 0, 4 do
			h = math.min(h, ground(F, u - w / 2 + i * w / 4, v - d / 2 + j * d / 4))
		end
	end
	return h
end

-- A rail from a to b ({ u, y, v }, y = the walking level): posts every 3 studs, a top and a mid rail.
local function rail(out: Out, a: { number }, b: { number }, col: string?)
	local c = col or WOOD_DARK
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
	local n = math.max(1, math.ceil(len / 3))
	for i = 0, n do
		local t = i / n
		Kit.box(out, "RailPost", "Block", a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t + 1.6, a[3] + (b[3] - a[3]) * t, 0.35, 3.2, 0.35, c, "Wood", { lod = "fine" })
	end
	Kit.span(out, "Rail", "Block", { a[1], a[2] + 3.2, a[3] }, { b[1], b[2] + 3.2, b[3] }, 0.4, 0.3, c, "Wood", { lod = "near" })
	Kit.span(out, "Rail", "Block", { a[1], a[2] + 1.7, a[3] }, { b[1], b[2] + 1.7, b[3] }, 0.25, 0.25, c, "Wood", { lod = "fine" })
end

-- A boardwalk along the points `pts` ({ u, v } each), w wide, its top `lift` over the ground (and
-- never under `floor`), on piles; railings either side where it's 2.5 or more off the ground (not
-- with `open`: the jetties, where huts and boats come off their sides).
local function boardwalk(out: Out, F: Frame, pts: { { number } }, w: number, lift: number, floor: number?, open: boolean?)
	local function top(u: number, v: number): number
		return math.max(ground(F, u, v) + lift, floor or -math.huge)
	end
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local n = math.max(1, math.ceil(len / 6))
		local au, av = (b[1] - a[1]) / len, (b[2] - a[2]) / len
		local cu, cv = av, -au -- across
		local prev = { a[1], top(a[1], a[2]), a[2] }
		for i = 1, n do
			local t = i / n
			local u, v = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
			local q = { u, top(u, v), v }
			Kit.span(out, "Boardwalk", "Block", { prev[1], prev[2] - 0.3, prev[3] }, { q[1], q[2] - 0.3, q[3] }, w, 0.6, WOOD, "WoodPlanks", { lod = "both", solid = true }).d += 0.4
			for _, e in { -1, 1 } do
				local pu, pv = prev[1] + cu * e * (w / 2 - 0.5), prev[3] + cv * e * (w / 2 - 0.5)
				pile(out, F, pu, pv, prev[2] - 0.6, 0.8)
				if not open and prev[2] - ground(F, prev[1], prev[3]) >= 2.5 then
					rail(out, { pu + cu * e * 0.2, prev[2], pv + cv * e * 0.2 }, { q[1] + cu * e * (w / 2 - 0.3), q[2], q[3] + cv * e * (w / 2 - 0.3) })
				end
			end
			prev = q
		end
	end
end

-- The name arch over the way in from the road: two thick posts, a crossbeam, the name board (both
-- faces), a little thatched hood, tiki torches each side.
local function arch(out: Out, F: Frame, v: number, w: number, text: string)
	w = math.max(w, #text * 1.2 + 3) -- (room for its name)
	local g = math.min(ground(F, -w / 2, v), ground(F, w / 2, v))
	for _, e in { -1, 1 } do
		local u = e * w / 2
		Kit.post(out, "ArchPost", u, g - 1, v, 15, 1.5, "#8a6a48", "Wood", { lod = "both", solid = true })
		for k = 1, 4 do
			Kit.post(out, "ArchBand", u, g + k * 2.8, v, 0.3, 1.7, "#5a3f22", "Wood", { lod = "fine" })
		end
		Kit.torch(out, u + e * 3, ground(F, u + e * 3, v), v - 1)
	end
	Kit.box(out, "ArchBeam", "Block", 0, g + 13.4, v, w + 4, 1, 1.2, "#8a6a48", "Wood", { lod = "both" })
	local bw = math.max(14, #text * 1.55 + 4)
	local b = Kit.box(out, "ArchSign", "Block", 0, g + 11.4, v, math.min(bw, w - 1.6), 2.8, 0.4, "#f1dfb8", "Wood", { lod = "both" })
	b.text, b.tc, b.ts, b.font, b.both = text, "#6b3f1d", "none", "LuckiestGuy", true
	-- The hood: thatch sloping both ways over the beam.
	for _, e in { -1, 1 } do
		local p = Kit.box(out, "ArchThatch", "Block", 0, g + 13.95, v + e * 1.1, w + 6, 0.5, 2.8, THATCH, "Grass", { lod = "near" })
		p.rx = e * 0.45
	end
end

-- A gable roof over a box: the ridge along v, eave height `eave` (absolute), w (along u) by d, the
-- slopes `col`, gables `wall`. Thatch (fringe along the eaves) or tin.
local function roof(out: Out, u: number, v: number, w: number, d: number, eave: number, col: string, wall: string, thatch: boolean)
	local pitch = if thatch then 0.62 else 0.42
	local over = if thatch then 1.6 else 1.0
	local run = w / 2 + over
	local rise = (w / 2) * math.tan(pitch)
	local top = eave + rise
	local mat = if thatch then "Grass" else "CorrugatedPlate"
	for _, sx in { -1, 1 } do
		local len = run / math.cos(pitch)
		Kit.box(out, "Roof", "Block", u + sx * run / 2, top - run * math.tan(pitch) / 2 + 0.3, v, len + 0.4, if thatch then 0.9 else 0.4, d + over * 2, col, mat, { lod = "both", rz = -sx * pitch })
		local g1 = Kit.box(out, "Gable", "Wedge", u - sx * (w / 4), eave + rise / 2, v - d / 2 + 0.2, 0.4, rise, w / 2, wall, "WoodPlanks", { lod = "near" })
		g1.ry = sx * HALF_PI
		local g2 = Kit.box(out, "Gable", "Wedge", u - sx * (w / 4), eave + rise / 2, v + d / 2 - 0.2, 0.4, rise, w / 2, wall, "WoodPlanks", { lod = "near" })
		g2.ry = sx * HALF_PI
		if thatch then
			-- The ragged fringe along the eave.
			Kit.box(out, "ThatchFringe", "Block", u + sx * (run - 0.2), eave - over * math.tan(pitch) - 0.2, v, 0.5, 1.1, d + over * 2, THATCH_DARK, "Grass", { lod = "fine" })
		end
	end
	Kit.box(out, "RoofRidge", "Block", u, top + 0.55, v, if thatch then 1.6 else 0.8, 0.6, d + over * 2 + 0.2, if thatch then THATCH_DARK else col, mat, { lod = "near" })
end

-- A hut: four plank walls on a floor at y (absolute), a door (8 high) in the -v or +v wall, a window
-- each side, and its roof. w along u, d along v.
local function hut(out: Out, u: number, v: number, w: number, d: number, y: number, wall: string, trim: string, roofCol: string, thatch: boolean, doorSide: number, name: string?)
	local H = 10
	local DOOR = 4.4
	local dv = v + doorSide * d / 2
	-- The door wall in two pieces either side of the door, a lintel over it.
	local side = (w - DOOR) / 2
	for _, e in { -1, 1 } do
		Kit.box(out, "HutWall", "Block", u + e * (DOOR / 2 + side / 2), y + H / 2, dv - doorSide * 0.3, side, H, 0.6, wall, "WoodPlanks", { lod = "both", solid = true })
	end
	Kit.box(out, "HutWall", "Block", u, y + 9.1, dv - doorSide * 0.3, DOOR, 1.8, 0.6, wall, "WoodPlanks", { lod = "both" })
	-- The frame round the doorway (two jambs and a head), the door's two leaves: one shut, one
	-- standing open onto the hut's dark inside.
	for _, e in { -1, 1 } do
		Kit.box(out, "HutDoorFrame", "Block", u + e * (DOOR / 2 + 0.2), y + 4.15, dv + doorSide * 0.05, 0.5, 8.3, 0.4, trim, "Wood", { lod = "near" })
	end
	Kit.box(out, "HutDoorFrame", "Block", u, y + 8.3, dv + doorSide * 0.05, DOOR + 0.9, 0.5, 0.4, trim, "Wood", { lod = "near" })
	Kit.box(out, "HutDoor", "Block", u - DOOR / 4, y + 4, dv - doorSide * 0.05, DOOR / 2, 8, 0.25, "#3b2a1c", "WoodPlanks", { lod = "near" })
	Kit.box(out, "HutInside", "Block", u + DOOR / 4 - 0.15, y + 4, dv - doorSide * 0.45, DOOR / 2 - 0.3, 8, 0.1, "#2a2420", "SmoothPlastic", { lod = "near" })
	local leaf = Kit.box(out, "HutDoorOpen", "Block", u + DOOR / 2 - 0.15, y + 4, dv - doorSide * (DOOR / 4 + 0.4), 0.25, 8, DOOR / 2, "#3b2a1c", "WoodPlanks", { lod = "near" })
	leaf.n = "HutDoorOpen"
	-- The rest of the hut: one block from just behind the open door to the back (nobody can go in:
	-- client/WindowRooms cuts a room in behind each side window), the sides' last bit by the door.
	local gap = 2.8
	Kit.box(out, "HutWall", "Block", u, y + H / 2, v - doorSide * gap / 2, w, H, d - gap, wall, "WoodPlanks", { lod = "both", solid = true })
	for _, e in { -1, 1 } do
		Kit.box(out, "HutWall", "Block", u + e * (w / 2 - 0.3), y + H / 2, dv - doorSide * (gap + 0.6) / 2, 0.6, H, gap - 0.6, wall, "WoodPlanks", { lod = "both", solid = true })
		-- A shuttered window.
		Kit.box(out, "HutWindow", "Block", u + e * (w / 2 + 0.02), y + 5.6, v, 0.2, 3, 3.4, "#1e2a33", "Glass", { lod = "near", room = if name == "FISH MARKET" then "shop" else "home" })
		Kit.box(out, "HutWindowFrame", "Block", u + e * (w / 2 - 0.05), y + 5.6, v, 0.3, 3.6, 4, trim, "Wood", { lod = "near" })
		for _, s in { -1, 1 } do
			Kit.box(out, "HutShutter", "Block", u + e * (w / 2 + 0.1), y + 5.6, v + s * 2.9, 0.2, 3.6, 1.6, trim, "WoodPlanks", { lod = "fine" })
		end
	end
	-- Corner posts.
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			Kit.box(out, "HutCorner", "Block", u + a * (w / 2 - 0.1), y + H / 2 + 0.025, v + b * (d / 2 - 0.1), 0.9, H + 0.15, 0.9, trim, "Wood", { lod = "near" })
		end
	end
	roof(out, u, v, w + 0.4, d + 0.4, y + H, roofCol, wall, thatch)
	if name then
		local s = Kit.box(out, "HutSign", "Block", u, y + 11.2, dv + doorSide * 0.5, math.min(w - 1, #name * 1.2 + 3), 1.9, 0.3, "#f1dfb8", "Wood", { lod = "near" })
		s.text, s.tc, s.ts, s.font = name, "#6b3f1d", "none", "LuckiestGuy"
		if doorSide > 0 then
			s.ry = math.pi -- (its words face out of the +v side)
		end
	end
end

-- An animal of shared/Animals standing at (u, y, v) facing `face`.
local function animal(out: Out, kind: string, u: number, y: number, v: number, face: number, o: { [string]: any })
	local c, s = math.cos(face), math.sin(face)
	o.turn = true
	for _, p in Animals.pieces(kind, nil, o) do
		p.u, p.v = u + p.u * c + p.v * s, v - p.u * s + p.v * c
		p.y += y
		p.ry = face + math.pi
		table.insert(out, p)
	end
end

-- A gull standing at (u, y, v) facing `face`.
local function gull(out: Out, u: number, y: number, v: number, face: number)
	animal(out, "gull", u, y, v, face, { lod = "fine", idle = true })
end

-- Dune grass: a tuft of thin blades leaning about.
local function tuft(out: Out, u: number, y: number, v: number, seed: number)
	for i = 0, 4 do
		local a = seed + i * 1.3
		local lean = 0.25 + 0.2 * hash(seed, i)
		local h = 2 + 1.4 * hash(seed, i + 9)
		local p = Kit.box(out, "DuneGrass", "Block", u + math.sin(a) * 0.4, y + h / 2 - 0.2, v + math.cos(a) * 0.4, 0.18, h, 0.5, if i % 2 == 0 then "#8fae4a" else "#a8b860", "Grass", { lod = "fine", ry = a })
		p.rz = lean
	end
end

-- A sea turtle at (u, y, v) heading `face`: its domed shell with lighter scutes, head, flippers.
local function turtle(out: Out, u: number, y: number, v: number, face: number, k: number)
	animal(out, "turtle", u, y, v, face, { k = k, idle = true })
end

-- A rock pile: blocks turned every which way, shrinking as they stack, from below the ground at
-- (u, v) up to about `height` over it.
local ROCK = { "#8a7f72", "#9c9080", "#7a6f63", "#a39788" }
local function rocks(out: Out, F: Frame, u: number, v: number, height: number, base: number, seed: number, solid: boolean)
	local g = ground(F, u, v) - 2
	local y = g
	local n = math.max(2, math.floor(height / 7) + 1)
	local topY = ground(F, u, v) + height
	local step = (topY - g) / n
	for i = 0, n - 1 do
		local t = i / math.max(1, n - 1)
		local size = base * (1 - 0.45 * t) * (0.9 + 0.2 * hash(seed, i))
		local ou, ov = (hash(seed, i + 20) - 0.5) * base * 0.15, (hash(seed, i + 40) - 0.5) * base * 0.15
		local p = Kit.box(out, "Rock", "Block", u + ou, y + step / 2 + 0.6, v + ov, size, step + 1.2, size * (0.75 + 0.3 * hash(seed, i + 60)), ROCK[(seed + i) % #ROCK + 1], "Slate", { lod = "both", solid = solid })
		p.ry = hash(seed, i + 80) * math.pi
		p.rz = (hash(seed, i + 100) - 0.5) * 0.12
		p.rx = (hash(seed, i + 120) - 0.5) * 0.12
		-- A lump on its side, so each layer isn't a plain block.
		local a = hash(seed, i + 140) * math.pi * 2
		local lump = Kit.box(out, "RockLump", "Block", u + ou + math.sin(a) * size * 0.42, y + step * 0.45, v + ov + math.cos(a) * size * 0.42, size * 0.45, step * 0.8, size * 0.4, ROCK[(seed + i + 1) % #ROCK + 1], "Slate", { lod = "near" })
		lump.ry = a + 0.4
		lump.rz = (hash(seed, i + 160) - 0.5) * 0.4
		y += step
	end
	return topY
end

-- A small fishing boat floating at (u, v), its bow toward `face`, `col` its hull's band.
local function boat(out: Out, u: number, v: number, face: number, col: string, seed: number, mast: boolean)
	local fu, fv = math.sin(face), math.cos(face)
	local su, sv = fv, -fu
	local L, B = 14, 5
	local y = WATER
	Kit.box(out, "BoatBottom", "Block", u, y - 0.6, v, B - 1.2, 0.5, L - 3, WHITE, "SmoothPlastic", { lod = "both", ry = face })
	for _, e in { -1, 1 } do
		-- The sides: planks leaning out, a coloured band and the gunwale.
		local p = Kit.box(out, "BoatSide", "Block", u + su * e * (B / 2 - 0.45), y + 0.2, v + sv * e * (B / 2 - 0.45), 0.35, 2.1, L - 3, WHITE, "WoodPlanks", { lod = "both", ry = face })
		p.rz = -e * 0.22
		Kit.box(out, "BoatBand", "Block", u + su * e * (B / 2 - 0.2), y + 0.6, v + sv * e * (B / 2 - 0.2), 0.12, 0.5, L - 3.2, col, "SmoothPlastic", { lod = "near", ry = face })
		Kit.box(out, "BoatGunwale", "Block", u + su * e * (B / 2 - 0.25), y + 1.3, v + sv * e * (B / 2 - 0.25), 0.5, 0.3, L - 3, WOOD, "Wood", { lod = "near", ry = face })
		-- The bow: two panels meeting at the stem.
		local bx, bz = u + fu * (L / 2 - 1.5) + su * e * (B / 4 - 0.2), v + fv * (L / 2 - 1.5) + sv * e * (B / 4 - 0.2)
		local bow = Kit.box(out, "BoatBow", "Block", bx, y + 0.25, bz, 0.35, 2.2, 3.4, WHITE, "WoodPlanks", { lod = "both" })
		bow.ry = face + e * 0.62
	end
	Kit.box(out, "BoatStem", "Block", u + fu * (L / 2 - 0.1), y + 0.4, v + fv * (L / 2 - 0.1), 0.5, 2.4, 0.5, col, "Wood", { lod = "near", ry = face })
	Kit.box(out, "BoatTransom", "Block", u - fu * (L / 2 - 1.45), y + 0.3, v - fv * (L / 2 - 1.45), B - 0.4, 2.1, 0.35, WHITE, "WoodPlanks", { lod = "both", ry = face })
	-- Thwarts, the outboard, a net heap, a float.
	for _, t in { -2.5, 1.5 } do
		Kit.box(out, "BoatSeat", "Block", u + fu * t, y + 0.75, v + fv * t, B - 0.9, 0.3, 1.1, WOOD, "Wood", { lod = "near", ry = face })
	end
	Kit.box(out, "Outboard", "Block", u - fu * (L / 2 - 0.9), y + 1.4, v - fv * (L / 2 - 0.9), 1.2, 1.6, 1.4, "#2b2f33", "Metal", { lod = "near", ry = face })
	Kit.box(out, "OutboardLeg", "Block", u - fu * (L / 2 - 0.7), y - 0.2, v - fv * (L / 2 - 0.7), 0.4, 2, 0.5, "#2b2f33", "Metal", { lod = "fine", ry = face })
	Kit.box(out, "BoatNet", "Ball", u + fu * 3.6, y + 0.9, v + fv * 3.6, 2.4, 0.9, 2, "#3f6b5a", "Fabric", { lod = "fine" })
	Kit.box(out, "BoatFloat", "Ball", u - fu * 1, y + 0.95, v - fv * 1 + 0.6, 0.8, 0.8, 0.8, "#ff7a1a", "SmoothPlastic", { lod = "fine" })
	if mast then
		Kit.post(out, "BoatMast", u + fu * 2.4, y - 0.4, v + fv * 2.4, 11, 0.4, WOOD_DARK, "Wood", { lod = "near" })
		Kit.span(out, "BoatBoom", "Block", { u + fu * 2.4, y + 2.6, v + fv * 2.4 }, { u - fu * 3, y + 2.4, v - fv * 3 }, 0.3, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
		Kit.box(out, "BoatFlag", "Block", u + fu * 2.4 + su * 0.8, y + 10, v + fv * 2.4 + sv * 0.8, 0.05, 0.8, 1.4, col, "Fabric", { lod = "fine", ry = face + HALF_PI })
	end
end

-- A surfboard: long, thin, rounded ends, a stripe; standing from (u, y, v) leaning `lean` toward
-- `face` (0 lean: upright), turned to face `face`.
local BOARDS = { { "#ff7043", "#fff3e0" }, { "#29b6f6", "#ffffff" }, { "#ffca28", "#e53935" }, { "#66bb6a", "#fff8e7" }, { "#ab47bc", "#ffd54f" }, { "#ef5350", "#ffffff" } }
local function surfboard(out: Out, u: number, y: number, v: number, face: number, lean: number, seed: number)
	local cols = BOARDS[seed % #BOARDS + 1]
	local L = 6.6
	local fu, fv = math.sin(face), math.cos(face)
	local cl, sl = math.cos(lean), math.sin(lean)
	-- Its axes: X across the board, Y along it (up, leaning toward face), Z through it.
	local Y = { fu * sl, cl, fv * sl }
	local Z = { fu * cl, -sl, fv * cl }
	local X = { Y[2] * Z[3] - Y[3] * Z[2], Y[3] * Z[1] - Y[1] * Z[3], Y[1] * Z[2] - Y[2] * Z[1] }
	local function at(t: number): (number, number, number)
		return u + Y[1] * t, y + Y[2] * t, v + Y[3] * t
	end
	local cu, cy, cv = at(L / 2)
	Kit.orient(Kit.box(out, "Surfboard", "Block", cu, cy, cv, 1.6, L - 1.6, 0.3, cols[1], "SmoothPlastic", { lod = "near" }), X, Y, Z)
	for _, t in { 0.85, L - 0.85 } do
		local tu, ty, tv = at(t)
		Kit.orient(Kit.box(out, "SurfboardTip", "Ball", tu, ty, tv, 1.6, 2, 0.3, cols[1], "SmoothPlastic", { lod = "fine" }), X, Y, Z)
	end
	local su, sy, sv = at(L / 2)
	Kit.orient(Kit.box(out, "SurfboardStripe", "Block", su + Z[1] * 0.03, sy + Z[2] * 0.03, sv + Z[3] * 0.03, 0.35, L - 2, 0.3, cols[2], "SmoothPlastic", { lod = "fine" }), X, Y, Z)
end

-- ---- Palm Beach ---------------------------------------------------------------------------------

local function palmBeach(F: Frame): Out
	local out: Out = {}
	arch(out, F, 22, 12, "PALM BEACH")
	boardwalk(out, F, { { 0, 17 }, { 0, 112 } }, 6, 0.9)
	-- The Coconut Shack: a thatched beach bar on a deck, its counter to the sea.
	do
		local bu, bv = -36, 102
		local top = highest(F, bu, bv, 22, 16) + 1.4
		deck(out, F, bu, bv, 22, 16, top)
		boardwalk(out, F, { { -3, 102 }, { bu + 11, 102 } }, 4, 0.9)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				Kit.post(out, "BarPost", bu + a * 9.5, top, bv + b * 6.5, 10.5, 1.2, "#c9a46a", "Wood", { lod = "both", solid = true })
			end
		end
		-- The counter: a bamboo front, a polished top, stools out front.
		Kit.box(out, "BarCounter", "Block", bu, top + 1.9, bv + 4.2, 16, 3.8, 1.6, "#d8b878", "Wood", { lod = "both", solid = true })
		for i = 0, 10 do
			Kit.post(out, "BarBamboo", bu - 7.5 + i * 1.5, top, bv + 5.05, 3.7, 0.45, "#c9a46a", "Wood", { lod = "fine" })
		end
		Kit.box(out, "BarTop", "Block", bu, top + 3.95, bv + 4.3, 17, 0.3, 2.4, "#8a5a30", "Wood", { lod = "near" })
		for i = 0, 4 do
			local su = bu - 6 + i * 3
			Kit.post(out, "Stool", su, top, bv + 6.6, 2.6, 0.3, "#5a3f22", "Metal", { lod = "fine" })
			Kit.box(out, "StoolSeat", "Cylinder", su, top + 2.7, bv + 6.6, 0.4, 1.6, 1.6, "#e53935", "SmoothPlastic", { lod = "near", rz = HALF_PI })
		end
		-- The back bar: shelves of bottles, a blender, a coconut pyramid, the menu board.
		Kit.box(out, "BackBar", "Block", bu, top + 2.5, bv - 5.5, 16, 5, 1.6, "#8a5a30", "WoodPlanks", { lod = "near", solid = true })
		local BOTTLE = { "#2e7d32", "#ffb300", "#8e24aa", "#e53935", "#29b6f6", "#f5f5f5" }
		for row = 0, 1 do
			for i = 0, 9 do
				Kit.post(out, "Bottle", bu - 6.8 + i * 1.5, top + 5.1 + row * 1.6, bv - 5.4, 1.2, 0.45, BOTTLE[(i + row * 3) % #BOTTLE + 1], "Glass", { lod = "fine", t = 0.15 })
			end
			Kit.box(out, "BarShelf", "Block", bu, top + 5 + row * 1.6, bv - 5.4, 16, 0.2, 1, "#5a3f22", "Wood", { lod = "fine" })
		end
		Kit.box(out, "Blender", "Block", bu + 5, top + 4.6, bv + 3.9, 0.8, 1.4, 0.8, "#cfe8f2", "Glass", { lod = "fine", t = 0.2 })
		for i = 0, 2 do
			Kit.box(out, "BarCoconut", "Ball", bu - 5 + i * 0.9, top + 4.5, bv + 4.3, 0.9, 0.9, 0.9, "#5a3f22", "SmoothPlastic", { lod = "fine" })
		end
		local menu = Kit.box(out, "BarMenu", "Block", bu + 9.6, top + 5.5, bv + 6.8, 0.3, 3, 2.4, "#2b2f33", "Slate", { lod = "fine" })
		menu.ry = 0
		-- Beams along the post tops carry the roof's gable ends.
		for _, b in { -1, 1 } do
			Kit.box(out, "BarBeam", "Block", bu, top + 10.05, bv + b * 7.3, 20.4, 1, 1.4, "#a8844e", "Wood", { lod = "near" })
		end
		roof(out, bu, bv, 22, 16, top + 10.5, THATCH, "#c9a46a", true)
		local sign = Kit.box(out, "BarSign", "Block", bu, top + 9.4, bv + 8.4, 13, 2, 0.3, "#3a8f5a", "Wood", { lod = "near" })
		sign.text, sign.tc, sign.ts, sign.font = "COCONUT SHACK", "#fff3c4", "none", "LuckiestGuy"
		sign.ry = math.pi -- (facing the sea)
		Kit.lights(out, { bu - 10, top + 9, bv + 8 }, { bu + 10, top + 9, bv + 8 }, 0.8, 3)
		Kit.palm(out, bu - 17, ground(F, bu - 17, bv + 2), bv + 2, 9101, -HALF_PI)
		Kit.palm(out, bu + 13, ground(F, bu + 13, bv - 12), bv - 12, 9102, 0.9)
	end
	-- Umbrellas in three rows down the sand (west of the volleyball court).
	local k = 0
	for row = 0, 2 do
		local v = 124 + row * 13
		for u = -76, 16, 15 do
			local uu = u + row * 7
			Kit.umbrella(out, uu, ground(F, uu, v), v, 0, 7 + k)
			k += 1
		end
	end
	-- The volleyball court: rope lines on the sand, the net between two posts, a ball.
	do
		local cu, cv = 50, 134
		local L, W = 30, 15
		local g = ground(F, cu, cv)
		for _, e in { -1, 1 } do
			Kit.box(out, "CourtLine", "Block", cu, ground(F, cu, cv + e * W / 2) + 0.05, cv + e * W / 2, L, 0.1, 0.35, "#1e88e5", "Fabric", { lod = "fine" })
			Kit.box(out, "CourtLine", "Block", cu + e * L / 2, g + 0.05, cv, 0.35, 0.1, W, "#1e88e5", "Fabric", { lod = "fine" })
			Kit.post(out, "NetPost", cu, ground(F, cu, cv + e * (W / 2 + 1)) - 1, cv + e * (W / 2 + 1), 9.5, 0.45, WHITE, "Metal", { lod = "near", solid = true })
		end
		Kit.box(out, "Net", "Block", cu, g + 6.3, cv, 0.1, 2.8, W + 2, "#f4f4f4", "Fabric", { lod = "near", t = 0.45 })
		Kit.box(out, "NetBand", "Block", cu, g + 7.75, cv, 0.15, 0.35, W + 2, WHITE, "Fabric", { lod = "near" })
		Kit.box(out, "Volleyball", "Ball", cu + 6, ground(F, cu + 6, cv + 3) + 0.6, cv + 3, 1.2, 1.2, 1.2, "#ffd54f", "SmoothPlastic", { lod = "fine" })
	end
	-- Kayaks on a rack, a beach shower, bins, a sandcastle, towels and a cooler.
	do
		local ku, kv = -68, 110
		local g = ground(F, ku, kv)
		for _, e in { -1, 1 } do
			Kit.post(out, "RackPost", ku + e * 5, g - 0.5, kv, 5.5, 0.5, WOOD_DARK, "Wood", { lod = "near" })
		end
		local KAYAK = { "#ff7043", "#29b6f6", "#ffca28" }
		for i = 0, 2 do
			Kit.box(out, "RackBar", "Block", ku, g + 1.2 + i * 1.5, kv, 10.6, 0.3, 0.4, WOOD_DARK, "Wood", { lod = "fine" })
			Kit.box(out, "Kayak", "Ball", ku, g + 1.75 + i * 1.5, kv, 11, 0.8, 2, KAYAK[i + 1], "SmoothPlastic", { lod = "near" })
		end
		local shu, shv = 4, 116
		local sg = ground(F, shu, shv)
		Kit.post(out, "ShowerPost", shu, sg - 0.5, shv, 9, 0.5, "#cfd6dc", "Metal", { lod = "near" })
		Kit.box(out, "ShowerArm", "Block", shu, sg + 8.3, shv + 1, 0.3, 0.3, 2, "#cfd6dc", "Metal", { lod = "fine" })
		Kit.box(out, "ShowerHead", "Cylinder", shu, sg + 8, shv + 1.9, 0.4, 1.2, 1.2, "#cfd6dc", "Metal", { lod = "fine", rz = HALF_PI })
		Kit.box(out, "ShowerGrate", "Block", shu, sg + 0.1, shv + 1.6, 3, 0.2, 3, "#a77b4f", "WoodPlanks", { lod = "fine" })
		local cu, cv = -62, 157
		local cg = ground(F, cu, cv)
		Kit.box(out, "Sandcastle", "Block", cu, cg + 0.7, cv, 4, 1.4, 4, "#e8d3a0", "Sand", { lod = "near" })
		for _, a in { { -1.6, -1.6 }, { 1.6, -1.6 }, { -1.6, 1.6 }, { 1.6, 1.6 } } do
			Kit.post(out, "CastleTower", cu + a[1], cg + 1.2, cv + a[2], 1.6, 1.1, "#e8d3a0", "Sand", { lod = "fine" })
		end
		Kit.post(out, "CastleKeep", cu, cg + 1.2, cv, 2.4, 1.6, "#e8d3a0", "Sand", { lod = "fine" })
		Kit.box(out, "CastleFlag", "Block", cu + 0.4, cg + 4.2, cv, 0.05, 0.6, 0.8, "#e53935", "Fabric", { lod = "fine" })
		Kit.box(out, "Bucket", "Cylinder", cu + 3, cg + 0.6, cv + 1, 1.2, 1.1, 1.1, "#29b6f6", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		Kit.box(out, "Cooler", "Block", 11, ground(F, 11, 120) + 0.8, 120, 2.2, 1.6, 1.4, "#1e88e5", "SmoothPlastic", { lod = "fine" })
		Kit.box(out, "CoolerLid", "Block", 11, ground(F, 11, 120) + 1.7, 120, 2.3, 0.25, 1.5, WHITE, "SmoothPlastic", { lod = "fine" })
		for _, b in { { -8, 112 }, { 12, 104 } } do
			local bg = ground(F, b[1], b[2])
			Kit.box(out, "Bin", "Cylinder", b[1], bg + 1.5, b[2], 3, 2, 2, "#2f8f5a", "SmoothPlastic", { lod = "near", rz = HALF_PI, solid = true })
		end
	end
	-- Out on the water: a swimming raft with a diving board and a ladder, pedal boats pulled up on
	-- the sand, an inflatable ring and a flamingo float.
	do
		local ru, rv = -22, 192
		local top = WATER + 1.6
		Kit.box(out, "Raft", "Block", ru, top - 0.3, rv, 14, 0.6, 12, WOOD, "WoodPlanks", { lod = "both", solid = true })
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				Kit.box(out, "RaftDrum", "Cylinder", ru + a * 4.6, WATER + 0.3, rv + b * 3.8, 3.4, 2.4, 2.4, "#1e88e5", "SmoothPlastic", { lod = "near" })
			end
		end
		Kit.box(out, "DivingBoardBase", "Block", ru + 4.5, top + 0.6, rv, 2.4, 1.2, 2.4, WHITE, "SmoothPlastic", { lod = "near", solid = true })
		Kit.box(out, "DivingBoard", "Block", ru + 8.5, top + 1.3, rv, 8, 0.35, 1.8, "#29b6f6", "SmoothPlastic", { lod = "near", solid = true })
		for r = 0, 2 do
			Kit.box(out, "RaftLadderRung", "Block", ru - 7.2, top - 0.9 - r * 0.8, rv, 0.25, 0.2, 1.6, "#cfd6dc", "Metal", { lod = "fine" })
		end
		for _, e in { -1, 1 } do
			Kit.box(out, "RaftLadder", "Block", ru - 7.2, top - 0.6, rv + e * 0.9, 0.2, 3.6, 0.2, "#cfd6dc", "Metal", { lod = "fine" })
		end
		local PEDAL = { "#ff7043", "#29b6f6", "#ffca28" }
		for i = 0, 2 do
			local pu, pv = 34 + i * 8, 156
			local pg = math.max(ground(F, pu, pv), WATER - 0.2)
			Kit.box(out, "PedalBoatHull", "Ball", pu, pg + 0.6, pv, 4.4, 1.6, 7, PEDAL[i + 1], "SmoothPlastic", { lod = "near" })
			Kit.box(out, "PedalBoatSeat", "Block", pu, pg + 1.6, pv - 0.6, 3.2, 0.5, 2, WHITE, "SmoothPlastic", { lod = "near" })
			Kit.box(out, "PedalBoatBack", "Block", pu, pg + 2.5, pv - 1.6, 3.2, 1.8, 0.4, WHITE, "SmoothPlastic", { lod = "fine" })
			Kit.box(out, "PedalBoatWheel", "Cylinder", pu + 2.2, pg + 1, pv - 1, 0.5, 2, 2, WHITE, "SmoothPlastic", { lod = "fine" })
		end
		Kit.box(out, "SwimRing", "Cylinder", 8, WATER + 0.1, 182, 0.7, 3.2, 3.2, "#ff5252", "SmoothPlastic", { lod = "near", rz = HALF_PI })
		Kit.box(out, "SwimRingHole", "Cylinder", 8, WATER + 0.12, 182, 0.72, 1.6, 1.6, "#3fb5c8", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		local fu, fv = -48, 176
		Kit.box(out, "FlamingoFloat", "Cylinder", fu, WATER + 0.15, fv, 0.9, 5, 5, "#f48fb1", "SmoothPlastic", { lod = "near", rz = HALF_PI })
		Kit.rod(out, "FlamingoNeck", { fu, WATER + 0.5, fv + 2.2 }, { fu, WATER + 4.2, fv + 2.9 }, 0.7, "#f48fb1", "SmoothPlastic", { lod = "near" })
		Kit.box(out, "FlamingoHead", "Ball", fu, WATER + 4.5, fv + 3.3, 1.2, 1, 1.6, "#f48fb1", "SmoothPlastic", { lod = "near" })
		Kit.box(out, "FlamingoBeak", "Block", fu, WATER + 4.2, fv + 4.2, 0.4, 0.4, 0.9, "#2b2b2b", "SmoothPlastic", { lod = "fine" })
	end
	-- Swim buoys bobbing on a line across the bathing water.
	for i = 0, 13 do
		local u = -74 + i * 10
		Kit.box(out, "SwimBuoy", "Ball", u, WATER + 0.2, 212, 1.3, 1.3, 1.3, if i % 2 == 0 then "#e53935" else WHITE, "SmoothPlastic", { lod = "near" })
		if i < 13 then
			Kit.span(out, "BuoyLine", "Block", { u, WATER + 0.15, 212 }, { u + 10, WATER + 0.15, 212 }, 0.12, 0.12, ROPE, "Fabric", { lod = "fine" })
		end
	end
	return out
end

-- ---- Turtle Beach -------------------------------------------------------------------------------

-- Turtle Beach's nests, (u, v) in its frame (shared/IslandQuests: Turtle Night hatches three).
Spots.NESTS = { { -44, 124 }, { -26, 136 }, { 20, 128 }, { 38, 140 }, { -60, 142 }, { 58, 124 } }

local function turtleBeach(F: Frame): Out
	local out: Out = {}
	arch(out, F, 22, 12, "TURTLE BEACH")
	-- A raised boardwalk out over the dunes (so nobody tramples the nests) to a viewing deck.
	boardwalk(out, F, { { 0, 17 }, { 0, 97.5 } }, 6, 1.2)
	boardwalk(out, F, { { -56, 100 }, { 56, 100 } }, 5, 1.2)
	local top = ground(F, 0, 100) + 1.2
	deck(out, F, 0, 110, 18, 16, top)
	for _, e in { -1, 1 } do
		rail(out, { e * 9, top, 103 }, { e * 9, top, 118 })
	end
	rail(out, { -9, top, 118 }, { 9, top, 118 })
	Kit.bench(out, -4, top, 115, math.pi)
	Kit.bench(out, 4, top, 115, math.pi)
	-- The board: a painted turtle under the beach's name.
	do
		local g = top
		Kit.post(out, "BoardPost", -8, g, 106, 6.5, 0.5, WOOD_DARK, "Wood", { lod = "near" })
		Kit.post(out, "BoardPost", -3, g, 106, 6.5, 0.5, WOOD_DARK, "Wood", { lod = "near" })
		local b = Kit.box(out, "TurtleBoard", "Block", -5.5, g + 5.2, 106, 6.4, 3.2, 0.3, "#f1dfb8", "Wood", { lod = "near" })
		b.text, b.tc, b.ts, b.font, b.both = "🐢", "#5b6e34", "none", "LuckiestGuy", true
	end
	-- Coin binoculars at the rail.
	do
		local bu, bv = 5, 117
		Kit.post(out, "ScopePost", bu, top, bv, 3.6, 0.5, "#2b6f5a", "Metal", { lod = "near" })
		Kit.box(out, "ScopeBody", "Block", bu, top + 4, bv, 1.8, 1.1, 1.4, "#2b6f5a", "Metal", { lod = "near" })
		for _, e in { -0.45, 0.45 } do
			Kit.box(out, "ScopeEye", "Cylinder", bu + e, top + 4.1, bv + 0.9, 0.8, 0.6, 0.6, "#1e2a33", "Metal", { lod = "fine", ry = HALF_PI })
		end
	end
	-- The nests: a mound each, roped off with stakes, a few eggs showing.
	local NESTS = Spots.NESTS
	for i, n in NESTS do
		local u, v = n[1], n[2]
		local g = ground(F, u, v)
		Kit.box(out, "NestMound", "Ball", u, g, v, 4.4, 1.6, 4.4, "#e2cc96", "Sand", { lod = "near" })
		for e = 0, 2 do
			Kit.box(out, "TurtleEgg", "Ball", u + (e - 1) * 0.6, g + 0.75, v + (e % 2) * 0.4, 0.55, 0.65, 0.55, "#f7f1e1", "SmoothPlastic", { lod = "fine" })
		end
		local corners = { { -3.5, -3.5 }, { 3.5, -3.5 }, { 3.5, 3.5 }, { -3.5, 3.5 } }
		for c = 1, 4 do
			local a, b = corners[c], corners[c % 4 + 1]
			Kit.post(out, "NestStake", u + a[1], ground(F, u + a[1], v + a[2]) - 0.6, v + a[2], 3.2, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
			Kit.span(out, "NestRope", "Block", { u + a[1], g + 2.2, v + a[2] }, { u + b[1], g + 2.2, v + b[2] }, 0.12, 0.12, "#ff7043", "Fabric", { lod = "fine" })
		end
		if i % 2 == 0 then
			local t = Kit.box(out, "NestTag", "Block", u + 3.5, g + 2.8, v - 3.5, 1.4, 1, 0.1, "#ffd54f", "SmoothPlastic", { lod = "fine" })
			t.ry = 0.3
		end
	end
	-- Turtles on the sand heading for the sea, little ones scurrying after, two out in the shallows.
	local T = { { -12, 146, 3.2 }, { 30, 152, 2.9 }, { -38, 156, 3.0 } }
	for i, t in ipairs(T) do
		turtle(out, t[1], ground(F, t[1], t[2]), t[2], (hash(i, 3) - 0.5) * 0.5, 1)
		-- Its flipper tracks back up the sand.
		for s = 1, 5 do
			-- (The shell's drag mark down the middle, between the flipper marks.)
			Kit.box(out, "TurtleTrack", "Block", t[1], ground(F, t[1], t[2] - s * 2.2) + 0.025, t[2] - s * 2.2, 2.1, 0.03, 2.2, "#dcc690", "Sand", { lod = "fine" })
			for _, e in { -1, 1 } do
				Kit.box(out, "TurtleTrack", "Block", t[1] + e * 1.4, ground(F, t[1], t[2] - s * 2.2) + 0.03, t[2] - s * 2.2, 0.8, 0.06, 1.1, "#d7bf86", "Sand", { lod = "fine" })
			end
		end
	end
	for i = 0, 6 do
		local u, v = 6 + i * 3.2, 150 + (i % 3) * 2.5
		turtle(out, u, ground(F, u, v), v, (hash(i, 5) - 0.5) * 0.8, 0.28)
	end
	turtle(out, -20, WATER - 0.9, 190, 0.6, 1.1)
	turtle(out, 26, WATER - 1.1, 205, -0.4, 1.0)
	-- Dune grass along the top of the sand, driftwood.
	for i = 0, 34 do
		local u = -68 + i * 4 + (hash(i, 11) - 0.5) * 3
		local v = 100 + hash(i, 12) * 20
		if math.abs(u) > 4 and not (v > 97 and v < 103.5) then
			tuft(out, u, ground(F, u, v), v, i * 13 + 5)
		end
	end
	for i, d in { { -52, 118, 0.4 }, { 46, 112, 1.9 }, { 8, 132, 2.6 } } do
		Kit.rod(out, "Driftwood", { d[1], ground(F, d[1], d[2]) + 0.5, d[2] }, { d[1] + math.sin(d[3]) * 7, ground(F, d[1] + math.sin(d[3]) * 7, d[2] + math.cos(d[3]) * 7) + 0.5, d[2] + math.cos(d[3]) * 7 }, 1.1, "#b8a48a", "Wood", { lod = "near" })
		Kit.rod(out, "DriftBranch", { d[1] + math.sin(d[3]) * 3, ground(F, d[1], d[2]) + 0.6, d[2] + math.cos(d[3]) * 3 }, { d[1] + math.sin(d[3] + 0.7) * 6, ground(F, d[1], d[2]) + 1.2, d[2] + math.cos(d[3] + 0.7) * 6 }, 0.5, "#b8a48a", "Wood", { lod = "fine" })
		local _ = i
	end
	-- The Turtle Rescue hut up on the grass: a little green hut, its name over the door, a tank of
	-- baby turtles by it and a turtle-shaped sign.
	do
		local hu, hv = 40, 62
		local top = highest(F, hu, hv, 18, 16) + 1
		deck(out, F, hu, hv, 18, 16, top)
		hut(out, hu, hv, 14, 10, top, "#5aa07a", WHITE, THATCH, true, 1, "TURTLE RESCUE")
		boardwalk(out, F, { { 3, 60 }, { hu - 9, 60 } }, 4, 0.9)
		local tu, tv = hu - 4, hv + 7
		Kit.box(out, "TankStand", "Block", tu, top + 1.2, tv, 6, 2.4, 2.6, WOOD_DARK, "Wood", { lod = "near", solid = true })
		Kit.box(out, "Tank", "Block", tu, top + 3.6, tv, 5.6, 2.4, 2.2, "#bfe9f2", "Glass", { lod = "near", t = 0.45 })
		Kit.box(out, "TankWater", "Block", tu, top + 3.3, tv, 5.4, 1.7, 2, "#3fb5c8", "SmoothPlastic", { lod = "fine", t = 0.35 })
		for i = 0, 3 do
			turtle(out, tu - 1.8 + i * 1.2, top + 3.1, tv + (i % 2) * 0.5 - 0.25, i * 1.4, 0.22)
		end
		Kit.box(out, "TankRim", "Block", tu, top + 4.85, tv, 5.8, 0.2, 2.4, WHITE, "SmoothPlastic", { lod = "fine" })
		Kit.crates(out, hu + 4, top, hv + 6.5, 2, 77)
	end
	-- Two grown turtles basking up by the boardwalk.
	turtle(out, -30, ground(F, -30, 112), 112, 2.4, 1.3)
	turtle(out, 34, ground(F, 34, 116), 116, -2.2, 1.25)
	Kit.palm(out, -14, ground(F, -14, 92), 92, 9201, 0.3)
	Kit.palm(out, 14, ground(F, 14, 90), 90, 9202, -0.4)
	return out
end

-- ---- The Sea Stacks ------------------------------------------------------------------------------

local function seaStacks(F: Frame): Out
	local out: Out = {}
	arch(out, F, 22, 12, "SEA STACKS")
	boardwalk(out, F, { { 0, 17 }, { 0, 100 } }, 6, 0.9)
	-- The lookout deck at the top of the sand, with coin binoculars and benches.
	local top = ground(F, 0, 100) + 0.9
	deck(out, F, 0, 108, 26, 16, top)
	for _, e in { -1, 1 } do
		rail(out, { e * 13, top, 100.5 }, { e * 13, top, 116 })
	end
	rail(out, { -13, top, 116 }, { 13, top, 116 })
	for _, e in { -1, 1 } do
		local bu, bv = e * 5, 115
		Kit.post(out, "ScopePost", bu, top, bv, 3.6, 0.5, "#2b6f5a", "Metal", { lod = "near" })
		Kit.box(out, "ScopeBody", "Block", bu, top + 4, bv, 1.8, 1.1, 1.4, "#2b6f5a", "Metal", { lod = "near" })
		for _, s in { -0.45, 0.45 } do
			Kit.box(out, "ScopeEye", "Cylinder", bu + s, top + 4.1, bv + 0.9, 0.8, 0.6, 0.6, "#1e2a33", "Metal", { lod = "fine", ry = HALF_PI })
		end
		Kit.bench(out, e * 9, top, 106, 0)
	end
	-- The stacks out in the lagoon: towers of rock, grass and a palm or two on top, gulls.
	-- { u, v, its rock's top (world y), base }
	local STACKS = { { -52, 215, 32.8, 22 }, { -14, 252, 47.6, 28 }, { 30, 226, 26.2, 18 }, { 66, 268, 37.8, 22 }, { 6, 290, 19.6, 16 } }
	for i, s in STACKS do
		local topY = rocks(out, F, s[1], s[2], s[3] - ground(F, s[1], s[2]), s[4], 500 + i * 17, true)
		local w = s[4] * 0.55
		Kit.box(out, "StackGrass", "Block", s[1], topY + 0.6, s[2], w, 1.2, w * 0.9, "#5f9e3a", "Grass", { lod = "both", ry = hash(i, 900) * math.pi })
		Kit.palm(out, s[1] + 1, topY + 1, s[2] - 1, 9300 + i, hash(i, 2) * 6, 0.7)
		if i % 2 == 1 then
			Kit.palm(out, s[1] - 2.5, topY + 1, s[2] + 2, 9310 + i, hash(i, 3) * 6, 0.55)
		end
		for b = 0, 3 do
			tuft(out, s[1] + (hash(i, b) - 0.5) * w * 0.8, topY + 1.1, s[2] + (hash(i, b + 4) - 0.5) * w * 0.7, i * 40 + b)
		end
		gull(out, s[1] + w * 0.3, topY + 1.2, s[2] + w * 0.2, hash(i, 7) * 6)
		gull(out, s[1] - w * 0.25, topY + 1.2, s[2] - w * 0.1, hash(i, 8) * 6)
		-- Boulders round its foot, white water breaking on them.
		for b = 0, 4 do
			local a = b / 5 * math.pi * 2 + hash(i, b + 20)
			local r = s[4] * 0.62
			local bu, bv = s[1] + math.sin(a) * r, s[2] + math.cos(a) * r
			local p = Kit.box(out, "RockBoulder", "Block", bu, ground(F, bu, bv) + 2.8, bv, 5 + 3 * hash(i, b), 6.6 + 5 * hash(i, b + 30), 4 + 3 * hash(i, b + 40), ROCK[(i + b) % #ROCK + 1], "Slate", { lod = "near" })
			p.ry = a
			p.rz = (hash(i, b + 50) - 0.5) * 0.5
		end
		Kit.box(out, "Surf", "Cylinder", s[1], WATER + 0.05, s[2], 0.2, s[4] * 1.15, s[4] * 1.05, "#f4fbfb", "SmoothPlastic", { lod = "near", rz = HALF_PI, t = 0.35 })
	end
	-- A natural arch between two of them.
	do
		local a1 = rocks(out, F, 44, 296, 24, 12, 777, true)
		local a2 = rocks(out, F, 74, 300, 22, 12, 778, true)
		local y = math.min(a1, a2) - 3
		local p = Kit.box(out, "ArchRock", "Block", 59, y, 298, 36, 7, 10, ROCK[2], "Slate", { lod = "both", solid = true })
		p.rz = 0.04
		Kit.box(out, "ArchRockTop", "Block", 59, y + 4, 298, 28, 2.4, 8, ROCK[3], "Slate", { lod = "near", ry = 0.08 })
		Kit.box(out, "ArchGrass", "Block", 59, y + 5.4, 298, 22, 0.8, 6, "#5f9e3a", "Grass", { lod = "near", ry = 0.08 })
		gull(out, 57, y + 5.8, 298, 1.2)
	end
	return out
end

-- ---- Lighthouse Point ----------------------------------------------------------------------------

local LIGHT_U, LIGHT_V = 6, 180 -- the light on the headland
local HEAD_R = 30 -- the headland's flat top's radius
local function lighthousePoint(F: Frame): Out
	local out: Out = {}
	arch(out, F, 22, 14, "LIGHTHOUSE POINT")
	boardwalk(out, F, { { 0, 17 }, { 0, 126 } }, 6, 0.9)
	-- The headland: a rock mound out at the water's edge, its flat top ringed with boulders.
	local cu, cv = 0, 176
	local T = 14
	local g = lowest(F, cu, cv, HEAD_R * 2, HEAD_R * 2) - 2
	-- (A plain core under it all, hidden by the rocks heaped round and over its edge.)
	Kit.box(out, "Headland", "Cylinder", cu, (T - 0.6 + g) / 2, cv, T - 0.6 - g, HEAD_R * 2 - 4, HEAD_R * 2 - 4, ROCK[1], "Slate", { lod = "both", rz = HALF_PI, solid = true })
	Kit.box(out, "HeadlandTop", "Cylinder", cu, T - 0.3, cv, 0.6, HEAD_R * 2 - 6, HEAD_R * 2 - 6, "#6fa648", "Grass", { lod = "both", rz = HALF_PI, solid = true })
	-- Big rocks round its edge, uneven, some standing proud of the top, some slumped lower...
	for i = 0, 21 do
		local a = i / 22 * math.pi * 2 + (hash(i, 36) - 0.5) * 0.15
		if math.abs(a - math.pi) < 0.32 then
			continue -- (the steps come up here)
		end
		local r = HEAD_R - 3 + 4 * hash(i, 30)
		local bu, bv = cu + math.sin(a) * r, cv + math.cos(a) * r
		local bg = ground(F, bu, bv) - 1.5
		local up = if i % 3 == 0 then 1.6 * hash(i, 31) else -3.5 * hash(i, 31)
		local h = T + up - bg
		local w = 10 + 7 * hash(i, 32)
		local p = Kit.box(out, "HeadlandRock", "Block", bu, bg + h / 2, bv, w, h, 7 + 5 * hash(i, 33), ROCK[i % #ROCK + 1], "Slate", { lod = "both", solid = true })
		p.ry = a + (hash(i, 34) - 0.5) * 0.9
		p.rz = (hash(i, 35) - 0.5) * 0.22
		p.rx = (hash(i, 37) - 0.5) * 0.18
	end
	-- ... and a lower apron of boulders on its sea side, stepping down into the water.
	for i = 0, 13 do
		local a = -1.6 + i / 13 * 3.2 + (hash(i, 40) - 0.5) * 0.2
		local r = HEAD_R + 4 + 6 * hash(i, 41)
		local bu, bv = cu + math.sin(a) * r, cv + math.cos(a) * r
		local bg = ground(F, bu, bv) - 1.5
		local h = 4 + 7 * hash(i, 42) + math.max(-2.6 - bg, 0) -- (from the lagoon's floor, their tops well out of it)
		local p = Kit.box(out, "HeadlandBoulder", "Block", bu, bg + h / 2, bv, 6 + 6 * hash(i, 43), h, 5 + 5 * hash(i, 44), ROCK[(i + 2) % #ROCK + 1], "Slate", { lod = "both" })
		p.ry = a + hash(i, 45)
		p.rz = (hash(i, 46) - 0.5) * 0.4
		Kit.box(out, "Foam", "Cylinder", bu, WATER + 0.05, bv, 0.2, 9, 8, "#f4fbfb", "SmoothPlastic", { lod = "near", rz = HALF_PI, t = 0.4 })
	end
	-- Stone steps up its land side from the boardwalk's end.
	local s0 = 126
	local foot = ground(F, 0, s0)
	local n = math.ceil((T - foot) / 1)
	local rise = (T - foot) / n
	for i = 0, n - 1 do
		local v = s0 + i * 1.4
		local y = foot + (i + 1) * rise
		Kit.box(out, "HeadlandStep", "Block", 0, (y + foot - 1) / 2, v + 0.7, 6, y - foot + 1, 1.4, "#a39788", "Slate", { lod = "both", solid = true })
	end
	local stepEnd = s0 + n * 1.4
	for _, e in { -1, 1 } do
		rail(out, { e * 3.3, foot + rise, s0 + 0.4 }, { e * 3.3, T, stepEnd }, "#2b2f33")
	end
	-- A path across the grass to the light, a white picket fence round the top (a gap at the steps).
	Kit.box(out, "LightPath", "Block", 0, T + 0.45, (stepEnd + LIGHT_V) / 2, 4, 0.2, LIGHT_V - stepEnd - 6, "#c9b99a", "Slate", { lod = "near" })
	for i = 0, 35 do
		local a0, a1 = i / 36 * math.pi * 2, (i + 1) / 36 * math.pi * 2
		local mid = (a0 + a1) / 2
		local bw = math.abs(((mid + math.pi) % (2 * math.pi)) - math.pi)
		if bw > math.pi - 0.22 then
			continue -- (the steps' gap, toward the land)
		end
		local r = HEAD_R - 5
		local p0 = { cu + math.sin(a0) * r, T + 0.4, cv + math.cos(a0) * r }
		local p1 = { cu + math.sin(a1) * r, T + 0.4, cv + math.cos(a1) * r }
		Kit.box(out, "Picket", "Block", p0[1], T + 1.6, p0[3], 0.35, 2.6, 0.35, WHITE, "Wood", { lod = "fine" })
		Kit.span(out, "PicketRail", "Block", { p0[1], T + 2.4, p0[3] }, { p1[1], T + 2.4, p1[3] }, 0.3, 0.25, WHITE, "Wood", { lod = "near" })
	end
	-- The lighthouse: a stone base, a tall white tower with a red band at the top, little windows
	-- up it, the black gallery and lantern, a red dome.
	do
		local lu, lv = LIGHT_U, LIGHT_V
		Kit.box(out, "LightBase", "Cylinder", lu, T + 1.8, lv, 3.6, 18, 18, "#b5ab9b", "Slate", { lod = "both", rz = HALF_PI, solid = true })
		Kit.box(out, "LightBaseLip", "Cylinder", lu, T + 3.8, lv, 0.4, 18.6, 18.6, "#8a8276", "Slate", { lod = "near", rz = HALF_PI })
		local y = T + 4
		local BANDS, BH = 10, 7
		local dia0, dia1 = 14, 9
		for k = 0, BANDS - 1 do
			local dia = dia0 + (dia1 - dia0) * k / (BANDS - 1)
			local col = if k >= BANDS - 2 then "#d32f2f" else "#f7f5ef"
			Kit.box(out, "LightTower", "Cylinder", lu, y + BH / 2, lv, BH, dia, dia, col, "SmoothPlastic", { lod = "both", rz = HALF_PI, solid = true })
			Kit.box(out, "LightTrim", "Cylinder", lu, y + BH - 0.1, lv, 0.3, dia + 0.3, dia + 0.3, "#d9d4c8", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
			if k >= 1 and k <= BANDS - 3 and k % 2 == 1 then
				local r = dia / 2
				local a = if k % 4 == 1 then 0 else math.pi
				Kit.box(out, "LightWindow", "Block", lu + math.sin(a) * (r + 0.05), y + BH / 2, lv + math.cos(a) * (r + 0.05), 1.6, 2.6, 0.3, "#1e2a33", "Glass", { lod = "near", ry = a })
			end
			y += BH
		end
		-- The door, toward the land.
		Kit.box(out, "LightDoorFrame", "Block", lu, T + 4 + 4.3, lv - 7.05, 5, 8.6, 0.3, "#d32f2f", "Wood", { lod = "near" })
		Kit.box(out, "LightDoor", "Block", lu, T + 4 + 4, lv - 7.2, 4, 8, 0.3, "#1d3346", "WoodPlanks", { lod = "near" })
		Kit.box(out, "LightGallery", "Cylinder", lu, y + 0.4, lv, 0.8, 13, 13, "#2b2f33", "Metal", { lod = "both", rz = HALF_PI, solid = true })
		local prev
		for k = 0, 18 do
			local a = k / 18 * math.pi * 2
			local pu, pv = lu + math.sin(a) * 6.1, lv + math.cos(a) * 6.1
			if k < 18 then
				Kit.post(out, "GalleryPost", pu, y + 0.8, pv, 2.8, 0.22, "#2b2f33", "Metal", { lod = "fine" })
			end
			local q = { pu, y + 3.6, pv }
			if prev then
				Kit.rod(out, "GalleryRail", prev, q, 0.25, "#2b2f33", "Metal", { lod = "near" })
			end
			prev = q
		end
		local l0 = y + 0.8
		Kit.box(out, "LightWatch", "Cylinder", lu, l0 + 1.5, lv, 3, 8, 8, "#2b2f33", "Metal", { lod = "both", rz = HALF_PI })
		local g0 = l0 + 3
		Kit.box(out, "LightLantern", "Cylinder", lu, g0 + 3, lv, 6, 7, 7, "#fff2c2", "Glass", { lod = "both", rz = HALF_PI, lamp = "#ffe39a", t = 0.3 })
		Kit.box(out, "LightLamp", "Ball", lu, g0 + 3, lv, 3, 3, 3, "#fff1b8", "SmoothPlastic", { lod = "near" })
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			Kit.post(out, "LanternBar", lu + math.sin(a) * 3.5, g0, lv + math.cos(a) * 3.5, 6, 0.28, "#2b2f33", "Metal", { lod = "fine" })
		end
		local dy = g0 + 6
		for k, dia in { 8.4, 7, 5.4, 3.8 } do
			Kit.box(out, "LightDome", "Cylinder", lu, dy + 0.45, lv, 0.9, dia, dia, "#d32f2f", "Metal", { lod = if k == 1 then "both" else "near", rz = HALF_PI })
			dy += 0.9
		end
		Kit.box(out, "LightDomeTop", "Ball", lu, dy, lv, 3.2, 2.2, 3.2, "#d32f2f", "Metal", { lod = "near" })
		Kit.box(out, "LightFinial", "Ball", lu, dy + 1.5, lv, 1, 1, 1, "#2b2f33", "Metal", { lod = "near" })
		Kit.post(out, "LightVane", lu, dy + 1.9, lv, 3, 0.2, "#2b2f33", "Metal", { lod = "fine" })
	end
	-- The keeper's cottage beside it: white walls, a red roof, a chimney, a bench by the door.
	do
		local hu, hv = -14, 170
		hut(out, hu, hv, 12, 12, T + 0.4, "#f7f5ef", "#d32f2f", "#c0392b", false, -1, nil)
		Kit.box(out, "Chimney", "Block", hu + 3, T + 12.4, hv + 3, 1.8, 5, 1.8, "#a39788", "Slate", { lod = "near" })
		Kit.bench(out, hu + 4.6, T, hv - 7.6, math.pi)
		Kit.barrel(out, hu - 7.5, T + 0.4, hv - 4, "#2f6fb5")
		Kit.box(out, "Mailbox", "Block", hu - 2, T + 3.8, hv - 9, 1.2, 1, 1.8, "#d32f2f", "Metal", { lod = "fine" })
		Kit.post(out, "MailPost", hu - 2, T, hv - 9, 3.7, 0.3, WHITE, "Wood", { lod = "fine" })
	end
	-- On the top: the keeper's garden (rows of greens inside a little fence), a washing line, a flag,
	-- an old anchor, benches facing the sea, lanterns along the path.
	do
		local gu, gv = -14, 188
		for r = 0, 4 do
			Kit.box(out, "GardenRow", "Block", gu, T + 0.25, gv - 3.2 + r * 1.6, 9, 0.4, 0.9, "#5a4330", "Ground", { lod = "fine" })
			for c = 0, 5 do
				Kit.box(out, "Greens", "Ball", gu - 3.8 + c * 1.5, T + 0.8, gv - 3.2 + r * 1.6, 1.1, 0.9, 1, if r % 2 == 0 then "#4caf50" else "#7cb342", "Grass", { lod = "fine" })
			end
		end
		local corners = { { -5.5, -4.6 }, { 5.5, -4.6 }, { 5.5, 4.6 }, { -5.5, 4.6 } }
		for c = 1, 4 do
			local a, b = corners[c], corners[c % 4 + 1]
			Kit.box(out, "GardenPost", "Block", gu + a[1], T + 1, gv + a[2], 0.3, 2, 0.3, WHITE, "Wood", { lod = "fine" })
			Kit.span(out, "GardenRail", "Block", { gu + a[1], T + 1.6, gv + a[2] }, { gu + b[1], T + 1.6, gv + b[2] }, 0.2, 0.2, WHITE, "Wood", { lod = "fine" })
		end
		-- The washing line from the cottage's corner to a pole, things pegged on it.
		local p0, p1 = { -8, T + 6.5, 176 }, { 6, T + 6.5, 162 }
		Kit.post(out, "LinePole", p1[1], T, p1[3], 6.8, 0.3, WOOD_DARK, "Wood", { lod = "near" })
		Kit.span(out, "WashingLine", "Block", p0, p1, 0.08, 0.08, WHITE, "Fabric", { lod = "fine" })
		local CLOTHES = { "#e53935", "#1e88e5", WHITE, "#fdd835", "#43a047" }
		for k = 1, 5 do
			local t = k / 6
			local cu2, cv2 = p0[1] + (p1[1] - p0[1]) * t, p0[3] + (p1[3] - p0[3]) * t
			local c = Kit.box(out, "Laundry", "Block", cu2, T + 5.6 - 0.25 * math.sin(t * math.pi), cv2, 1.6, 1.8, 0.1, CLOTHES[k], "Fabric", { lod = "fine" })
			c.ry = math.atan2(p1[1] - p0[1], p1[3] - p0[3]) + HALF_PI
		end
		Kit.post(out, "FlagPole", 20, T, 172, 16, 0.4, WHITE, "Metal", { lod = "near" })
		Kit.box(out, "IslandFlag", "Block", 21.8, T + 14.8, 172, 3.6, 2.2, 0.05, "#ffb300", "Fabric", { lod = "near", ry = HALF_PI })
		Kit.box(out, "FlagSun", "Cylinder", 21.8, T + 14.8, 172, 0.07, 1.2, 1.2, "#e53935", "Fabric", { lod = "fine", ry = HALF_PI })
		-- The anchor on the grass by the steps.
		local au, av = 10, 158
		Kit.box(out, "AnchorShank", "Block", au, T + 2.4, av, 0.6, 4.4, 0.6, "#2b2f33", "Metal", { lod = "near" })
		Kit.box(out, "AnchorStock", "Block", au, T + 4.2, av, 3.4, 0.5, 0.5, "#2b2f33", "Metal", { lod = "near" })
		Kit.box(out, "AnchorRing", "Cylinder", au, T + 4.9, av, 0.25, 1.2, 1.2, "#2b2f33", "Metal", { lod = "fine", ry = HALF_PI })
		for _, e in { -1, 1 } do
			local arm = Kit.box(out, "AnchorArm", "Block", au + e * 1.2, T + 0.9, av, 2.6, 0.55, 0.55, "#2b2f33", "Metal", { lod = "near" })
			arm.rz = e * 0.6
			Kit.box(out, "AnchorFluke", "Wedge", au + e * 2.3, T + 1.6, av, 0.6, 1.2, 1, "#2b2f33", "Metal", { lod = "fine" })
		end
		Kit.box(out, "AnchorPlinth", "Block", au, T + 0.3, av, 4.6, 0.6, 2, "#a39788", "Slate", { lod = "near" })
		for _, b in { { 18, 192, 0.6 }, { 0, 200, 0 }, { -18, 196, -0.5 } } do
			Kit.bench(out, b[1], T, b[2], b[3])
		end
		for k = 0, 2 do
			local lv = 152 + k * 8
			Kit.torch(out, -3, T, lv)
		end
	end
	-- The keeper's rowing boat out on its mooring buoy off the headland, lobster pots by the cottage.
	do
		boat(out, 50, 178, 0.3, "#2f6fb5", 9, false)
		Kit.box(out, "MooringBuoy", "Ball", 54, WATER + 0.3, 188, 1.6, 1.6, 1.6, "#ff7a1a", "SmoothPlastic", { lod = "near" })
		Kit.span(out, "MooringLine", "Block", { 54, WATER + 0.5, 187 }, { 52, WATER + 1, 183.5 }, 0.12, 0.12, ROPE, "Fabric", { lod = "fine" })
		for p = 0, 3 do
			Kit.box(out, "LobsterPot", "Block", -23 + (p % 2) * 2.2, T + 0.8 + math.floor(p / 2) * 1.6, 163, 2, 1.6, 1.6, "#a88a5a", "WoodPlanks", { lod = "near" })
		end
	end
	gull(out, 12, T, 160, 2)
	gull(out, -6, T, 192, -1)
	gull(out, 49, WATER + 1.6, 172, 0.5)
	return out
end

-- ---- Snapper Bay (the fishing village) ----------------------------------------------------------

local JETTY = WATER + 2.4 -- the jetty's and the huts' floor
local function snapperBay(F: Frame): Out
	local out: Out = {}
	arch(out, F, 22, 12, "SNAPPER BAY")
	boardwalk(out, F, { { 0, 17 }, { 0, 140 } }, 6, 0.9)
	-- The jetty straight out over the water, two walks across it, the fish market at its end.
	boardwalk(out, F, { { 0, 140 }, { 0, 257 } }, 6, 0.9, JETTY, true)
	boardwalk(out, F, { { -58, 186 }, { 58, 186 } }, 5, 0.9, JETTY, true)
	boardwalk(out, F, { { -58, 226 }, { 58, 226 } }, 5, 0.9, JETTY, true)
	-- The huts, each on its own deck against one of the walks, its door toward it.
	local HUTS = {
		{ -42, 196.5, "#4f8fb0" }, { -16, 196.5, "#e0b04a" }, { 18, 215.5, "#c8665a" }, { 44, 215.5, "#5aa07a" },
		{ -44, 175.5, "#e08a4a" }, { 42, 236.5, "#7a8fc8" },
	}
	for i, h in HUTS do
		local u, v, col = h[1], h[2], h[3]
		local doorSide = if v < 186 then 1 elseif v < 206 then -1 elseif v < 226 then 1 else -1
		deck(out, F, u, v, 16, 16, JETTY)
		hut(out, u, v, 12, 11, JETTY, col, WHITE, if i % 2 == 0 then THATCH else "#8d969c", i % 2 == 0, doorSide, nil)
		-- A net hung on its wall, lobster pots, a ladder down to the water.
		local net = Kit.box(out, "HangingNet", "Block", u + 6.35, JETTY + 4.5, v - doorSide * 2.5, 0.1, 5, 4, "#3f6b5a", "Fabric", { lod = "near", t = 0.35 })
		net.n = "HangingNet"
		Kit.box(out, "NetFloat", "Ball", u + 6.45, JETTY + 6.9, v - doorSide * 2.5, 0.7, 0.7, 0.7, "#ff7a1a", "SmoothPlastic", { lod = "fine" })
		for p = 0, 2 do
			local pu, pv = u - 6.5 + (p % 2) * 2.2, v + doorSide * 6.3
			Kit.box(out, "LobsterPot", "Block", pu, JETTY + 0.8 + math.floor(p / 2) * 1.6, pv, 2, 1.6, 1.6, "#a88a5a", "WoodPlanks", { lod = "near", t = 0.15 })
			Kit.box(out, "PotMesh", "Block", pu, JETTY + 0.8 + math.floor(p / 2) * 1.6, pv, 1.6, 1.2, 1.7, "#3a3028", "Fabric", { lod = "fine" })
		end
		for r = 0, 4 do
			Kit.box(out, "LadderRung", "Block", u + 7.7, JETTY - 0.8 - r * 0.9, v - doorSide * 5, 0.25, 0.25, 1.8, WOOD_DARK, "Wood", { lod = "fine" })
		end
		for _, e in { -1, 1 } do
			Kit.box(out, "LadderSide", "Block", u + 7.7, JETTY - 2.6, v - doorSide * 5 + e * 1, 0.3, 5, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
		end
	end
	-- The fish market at the jetty's end: a bigger hut, an open front with the day's catch on ice.
	do
		local mu, mv = 0, 266
		deck(out, F, mu, mv, 30, 22, JETTY)
		hut(out, mu, mv + 3, 22, 12, JETTY, "#2f7fa8", WHITE, "#d9dde0", false, -1, "FISH MARKET")
		Kit.box(out, "MarketAwning", "Block", mu, JETTY + 8.6, mv - 5.8, 22, 0.3, 4.6, "#e53935", "Fabric", { lod = "near", rx = 0.25 })
		for i = 0, 5 do
			Kit.box(out, "AwningStripe", "Block", mu - 9.2 + i * 3.7, JETTY + 8.65, mv - 5.8, 1.85, 0.32, 4.6, WHITE, "Fabric", { lod = "fine", rx = 0.25 })
		end
		for _, e in { -1, 1 } do
			local su = mu + e * 6
			Kit.box(out, "FishStall", "Block", su, JETTY + 1.6, mv - 6.5, 8, 3.2, 3, "#8a5a30", "WoodPlanks", { lod = "near", solid = true })
			Kit.box(out, "Ice", "Block", su, JETTY + 3.3, mv - 6.5, 7.4, 0.3, 2.6, "#e8f6fb", "Ice", { lod = "near" })
			local FISH = { "#9fb4c0", "#e0806a", "#c0c9a0", "#7f9fb8" }
			for f = 0, 5 do
				local fish = Kit.box(out, "Fish", "Ball", su - 2.8 + f * 1.1, JETTY + 3.6, mv - 6.5 + (f % 2) * 0.6 - 0.3, 0.6, 0.4, 1.8, FISH[(f + e + 2) % #FISH + 1], "SmoothPlastic", { lod = "fine" })
				fish.ry = 0.3 * (f % 3 - 1)
			end
		end
		local scale = Kit.box(out, "FishScale", "Block", mu, JETTY + 3.6, mv - 6.8, 1.2, 1.2, 1, "#cfd6dc", "Metal", { lod = "fine" })
		scale.n = "FishScale"
		Kit.post(out, "FishScaleStand", mu, JETTY, mv - 6.8, 3.05, 0.4, "#8a8f94", "Metal", { lod = "fine" })
		Kit.crates(out, mu + 11, JETTY, mv + 1, 3, 41)
		Kit.barrel(out, mu - 12, JETTY, mv - 2, "#5a7a5a")
		Kit.barrel(out, mu - 12, JETTY, mv + 1.5, nil)
		Kit.lamp(out, -3.6, JETTY, 248, 0)
		gull(out, mu, JETTY + 15.8, mv + 6, 1) -- (on the roof's ridge)
	end
	-- Boats tied up along the jetty and the walks.
	boat(out, 9, 160, 0.05, "#e53935", 1, true)
	boat(out, -9.5, 168, math.pi + 0.05, "#1e88e5", 2, false)
	boat(out, 30, 196, HALF_PI + 0.05, "#fdd835", 3, false)
	boat(out, -30, 236, -HALF_PI + 0.04, "#43a047", 4, true)
	boat(out, 18, 246, 0.02, "#fb8c00", 5, false)
	-- Mooring posts by the boats.
	for _, p in { { 3.6, 158 }, { 3.6, 165 }, { -3.6, 168 }, { 30, 190.6 }, { -30, 230.6 }, { 3.6, 246 } } do
		Kit.post(out, "MooringPost", p[1], ground(F, p[1], p[2]) - 1.5, p[2], JETTY + 1.6 - (ground(F, p[1], p[2]) - 1.5), 0.9, PILE, "Wood", { lod = "near" })
		Kit.box(out, "MooringRope", "Cylinder", p[1], JETTY + 1.2, p[2], 0.4, 1.2, 1.2, ROPE, "Fabric", { lod = "fine", rz = HALF_PI })
	end
	-- Up on the sand: an upturned boat, net frames, a fish-drying rack, a fire pit, crates.
	do
		local ug = ground(F, -34, 132)
		local hull = Kit.box(out, "UpturnedHull", "Ball", -34, ug + 0.6, 132, 4.4, 2.2, 13, "#2f6fb5", "SmoothPlastic", { lod = "near" })
		hull.ry = 0.4
		for i = 0, 1 do
			local fu = 28 + i * 14
			local fg = ground(F, fu, 128)
			for _, e in { -1, 1 } do
				Kit.post(out, "NetFramePost", fu + e * 5, fg - 0.5, 128, 8, 0.45, WOOD_DARK, "Wood", { lod = "near" })
			end
			Kit.box(out, "NetFrameBar", "Block", fu, fg + 7.2, 128, 11, 0.4, 0.4, WOOD_DARK, "Wood", { lod = "near" })
			Kit.box(out, "DryingNet", "Block", fu, fg + 4.4, 128, 9.6, 5.4, 0.1, "#3f6b5a", "Fabric", { lod = "near", t = 0.4 })
		end
		local ru, rv = -14, 118
		local rg = ground(F, ru, rv)
		for _, e in { -1, 1 } do
			Kit.post(out, "RackPole", ru + e * 4, rg - 0.5, rv, 6, 0.4, WOOD_DARK, "Wood", { lod = "near" })
		end
		Kit.box(out, "RackLine", "Block", ru, rg + 5, rv, 8.4, 0.15, 0.15, ROPE, "Fabric", { lod = "fine" })
		for f = 0, 5 do
			Kit.box(out, "FishString", "Block", ru - 3 + f * 1.2, rg + 4.6, rv, 0.06, 0.7, 0.06, ROPE, "Fabric", { lod = "fine" })
			Kit.box(out, "DryingFish", "Ball", ru - 3 + f * 1.2, rg + 4.1, rv, 0.4, 1.6, 0.7, "#c9b48a", "SmoothPlastic", { lod = "fine" })
		end
		local pu, pv = 16, 112
		local pg = ground(F, pu, pv)
		-- A bed of ash the ring of stones sits in.
		Kit.box(out, "PitAsh", "Cylinder", pu, pg + 0.05, pv, 0.1, 5, 5, "#4a4440", "Slate", { lod = "fine", rz = HALF_PI })
		for s = 0, 7 do
			local a = s / 8 * math.pi * 2
			Kit.box(out, "PitStone", "Ball", pu + math.sin(a) * 2.2, pg + 0.3, pv + math.cos(a) * 2.2, 1.3, 0.9, 1.1, ROCK[s % #ROCK + 1], "Slate", { lod = "fine" })
		end
		for s = 0, 2 do
			local a = s * 2.1
			Kit.rod(out, "FireLog", { pu + math.sin(a) * 1.4, pg + 0.3, pv + math.cos(a) * 1.4 }, { pu - math.sin(a) * 0.2, pg + 1.1, pv - math.cos(a) * 0.2 }, 0.5, "#5a3f22", "Wood", { lod = "fine" })
		end
		for _, l in { { pu - 5, pv, 0 }, { pu + 5, pv, 0 }, { pu, pv + 5, HALF_PI } } do
			local lg = ground(F, l[1], l[2])
			Kit.rod(out, "LogSeat", { l[1] - math.cos(l[3]) * 2.6, lg + 0.7, l[2] + math.sin(l[3]) * 2.6 }, { l[1] + math.cos(l[3]) * 2.6, lg + 0.7, l[2] - math.sin(l[3]) * 2.6 }, 1.4, "#7a5a3a", "Wood", { lod = "near" })
		end
		Kit.crates(out, 8, ground(F, 8, 138), 138, 3, 17)
		Kit.barrel(out, -8, ground(F, -8, 134), 134, nil)
	end
	Kit.palm(out, -24, ground(F, -24, 104), 104, 9401, 0.5)
	Kit.palm(out, 34, ground(F, 34, 106), 106, 9402, -0.2)
	return out
end

-- ---- The Coral Sands Resort ----------------------------------------------------------------------

local HOTEL_V0, HOTEL_D, HOTEL_L = 34, 30, 136 -- its land-side wall, depth (v), length (u)
local STOREY, FLOORS = 12, 3
local function coralSands(F: Frame): Out
	local out: Out = {}
	local CORAL, CORAL_DARK, TRIM = "#f2a497", "#e0857a", "#fbf6ee"
	-- The floor level: over the highest ground under the hotel and its terrace.
	local floor = highest(F, 0, HOTEL_V0 + HOTEL_D / 2, HOTEL_L, HOTEL_D) + 0.6
	local low = lowest(F, 0, HOTEL_V0 + 40, HOTEL_L, 80) - 1
	local vF = HOTEL_V0 + HOTEL_D -- its sea face
	-- The plinth under the hotel and its terrace out to the pool's far side (a stone retaining wall
	-- to the sand, steps down the middle).
	local TERR = 122 -- the terrace's sea edge
	Kit.box(out, "Plinth", "Block", 0, (floor + low) / 2, (HOTEL_V0 + TERR) / 2, HOTEL_L + 8, floor - low, TERR - HOTEL_V0, "#d8cbb4", "Slate", { lod = "both", solid = true })
	Kit.box(out, "Terrace", "Block", 0, floor + 0.1, (vF + TERR) / 2, HOTEL_L + 8, 0.2, TERR - vF, "#efe6d6", "Slate", { lod = "both" })
	Kit.box(out, "TerraceCap", "Block", 0, floor + 0.35, TERR - 0.4, HOTEL_L + 8.4, 0.5, 1, TRIM, "Concrete", { lod = "near" })
	-- The hotel: three storeys, a balcony to each room on the sea side, windows on the land side.
	local H = STOREY * FLOORS
	local cv = HOTEL_V0 + HOTEL_D / 2
	local BAYS = 13
	local bw = HOTEL_L / BAYS
	-- (In five blocks, the lobby's bays the middle one: client/WindowRooms cuts the rooms in behind
	-- the windows a block at a time, as you come near it.) A pilaster covers each joint.
	for _, q in { { 0, 3 }, { 3, 5 }, { 5, 8 }, { 8, 10 }, { 10, 13 } } do
		-- (The lobby a block of its own: it has its own furniture.)
		local foot = if q[1] == 5 then STOREY else 0
		if foot > 0 then
			Kit.box(out, "Hotel", "Block", 0, floor + foot / 2, cv, bw * 3, foot, HOTEL_D, CORAL, "Concrete", { lod = "both", solid = true })
		end
		Kit.box(out, "Hotel", "Block", -HOTEL_L / 2 + bw * (q[1] + q[2]) / 2, floor + (H + foot) / 2, cv, bw * (q[2] - q[1]), H - foot, HOTEL_D, CORAL, "Concrete", { lod = "both", solid = true })
		if q[1] > 0 then
			Kit.box(out, "HotelPilaster", "Block", -HOTEL_L / 2 + bw * q[1], floor + H / 2 + 0.05, HOTEL_V0 - 0.14, 1.2, H - 0.1, 0.5, TRIM, "Concrete", { lod = "near" })
		end
	end
	Kit.box(out, "HotelParapet", "Block", 0, floor + H + 1, cv, HOTEL_L + 1, 2, HOTEL_D + 1, TRIM, "Concrete", { lod = "both" })
	Kit.box(out, "HotelRoof", "Block", 0, floor + H + 0.6, cv, HOTEL_L - 1, 1, HOTEL_D - 1, "#c9c2b6", "Concrete", { lod = "near" })
	-- A darker foot round it, stopping at the lobby's glass and the garden rooms' doors.
	for _, e in { -1, 1 } do
		Kit.box(out, "HotelBase", "Block", e * (HOTEL_L / 2 + 0.15), floor + 1.2, cv, 0.3, 2.4, HOTEL_D + 0.6, CORAL_DARK, "Concrete", { lod = "near" })
		Kit.box(out, "HotelBase", "Block", e * (HOTEL_L / 2 + bw * 1.5) / 2, floor + 1.2, HOTEL_V0 - 0.15, HOTEL_L / 2 - bw * 1.5, 2.4, 0.3, CORAL_DARK, "Concrete", { lod = "near" })
	end
	for b = 0, BAYS do
		if b ~= 6 and b ~= 7 then
			local half = if b == 0 or b == BAYS then 0.5 else 1
			Kit.box(out, "HotelBase", "Block", -HOTEL_L / 2 + bw * b + (if b == 0 then 0.6 elseif b == BAYS then -0.6 else 0), floor + 1.2, vF + 0.15, 2.4 * half, 2.4, 0.3, CORAL_DARK, "Concrete", { lod = "near" })
		end
	end
	for f = 0, FLOORS - 1 do
		local y0 = floor + f * STOREY
		-- A band between the storeys.
		if f > 0 then
			Kit.box(out, "FloorBand", "Block", 0, y0, cv, HOTEL_L + 0.4, 0.8, HOTEL_D + 0.4, TRIM, "Concrete", { lod = "near" })
		end
		for b = 0, BAYS - 1 do
			local u = -HOTEL_L / 2 + bw * (b + 0.5)
			local lobby = f == 0 and (b == 6 or b == 5 or b == 7)
			-- Sea side: a sliding door onto a balcony with a glass rail, two chairs, a divider.
			if f > 0 or not lobby then
				Kit.box(out, "RoomDoor", "Block", u, y0 + 4.6, vF + 0.05, bw - 3, 7.6, 0.2, "#3f6f86", "Glass", { lod = "near", t = 0.15, room = "hotel" })
				-- (Proud of the glass, or client/WindowRooms would take it for a frame plate and cut it away.)
				Kit.box(out, "RoomDoorBar", "Block", u, y0 + 4.6, vF + 0.2, 0.3, 7.6, 0.1, TRIM, "Metal", { lod = "fine" })
				Kit.box(out, "RoomDoorFrame", "Block", u, y0 + 4.6, vF + 0.02, bw - 2.4, 8.2, 0.2, TRIM, "Concrete", { lod = "fine" })
			end
			if f > 0 then
				Kit.box(out, "Balcony", "Block", u, y0 + 0.2, vF + 2.2, bw - 0.4, 0.4, 4.4, TRIM, "Concrete", { lod = "both" })
				Kit.box(out, "BalconyGlass", "Block", u, y0 + 2, vF + 4.3, bw - 0.6, 3.2, 0.15, "#bfe3ee", "Glass", { lod = "near", t = 0.45 })
				Kit.box(out, "BalconyRail", "Block", u, y0 + 3.7, vF + 4.3, bw - 0.4, 0.3, 0.35, TRIM, "Metal", { lod = "near" })
				Kit.box(out, "BalconyWall", "Block", u - bw / 2 + 0.2, y0 + 2.2, vF + 2.2, 0.3, 4, 4.4, CORAL_DARK, "Concrete", { lod = "fine" })
				for _, e in { -1, 1 } do
					local c = if (b + f) % 2 == 0 then "#29b6f6" else "#ffca28"
					Kit.box(out, "BalconyChair", "Block", u + e * 2, y0 + 1.15, vF + 2.7, 1.5, 0.3, 1.6, c, "Fabric", { lod = "fine" })
					Kit.box(out, "BalconyChair", "Block", u + e * 2, y0 + 2.05, vF + 1.8, 1.5, 1.8, 0.25, c, "Fabric", { lod = "fine", rx = -0.25 })
					Kit.box(out, "BalconyChairFrame", "Block", u + e * 2, y0 + 0.7, vF + 2.6, 1.2, 0.6, 1.2, WHITE, "Metal", { lod = "fine" })
				end
			end
			-- Land side: a window each room (the lobby's glass front in the middle, ground floor).
			if not lobby then
				Kit.box(out, "RoomWindow", "Block", u, y0 + 6, HOTEL_V0 - 0.05, bw - 4, 4.4, 0.2, "#3f6f86", "Glass", { lod = "near", t = 0.15, room = "hotel" })
				Kit.box(out, "RoomWindowBar", "Block", u, y0 + 6, HOTEL_V0 - 0.2, 0.25, 4.4, 0.1, TRIM, "Metal", { lod = "fine" })
				Kit.box(out, "WindowSill", "Block", u, y0 + 3.6, HOTEL_V0 - 0.3, bw - 3.4, 0.4, 0.6, TRIM, "Concrete", { lod = "fine" })
			end
		end
		-- The ends: a window each storey.
		for _, e in { -1, 1 } do
			Kit.box(out, "EndWindow", "Block", e * (HOTEL_L / 2 + 0.05), y0 + 6, cv, 0.2, 4.4, 8, "#3f6f86", "Glass", { lod = "near", t = 0.15, room = "hotel" })
		end
	end
	-- The lobby: glass fronts on both sides of the middle bays, a porte-cochère toward the road.
	do
		local lw = bw * 3
		for _, side in { -1, 1 } do
			local v = if side < 0 then HOTEL_V0 - 0.05 else vF + 0.05
			for k = -1, 1 do
				Kit.box(out, "LobbyGlass", "Block", k * (lw - 1) / 3, floor + 5, v, (lw - 1) / 3 - 0.4, 9, 0.2, "#3f6f86", "Glass", { lod = "near", t = 0.15, room = "lobby" })
			end
			for k = 0, 6 do
				Kit.box(out, "LobbyMullion", "Block", -lw / 2 + 0.5 + k * (lw - 1) / 6, floor + 5, v + side * 0.2, if k % 2 == 0 then 0.5 else 0.3, 9, 0.2, TRIM, "Metal", { lod = "fine" })
			end
		end
		Kit.box(out, "PorteCochere", "Block", 0, floor + 10.4, HOTEL_V0 - 7, 26, 1, 14, TRIM, "Concrete", { lod = "both" })
		for _, e in { -1, 1 } do
			Kit.post(out, "CocherePillar", e * 11.5, floor, HOTEL_V0 - 12.5, 10.4, 1.6, TRIM, "Concrete", { lod = "both", solid = true })
		end
		local sign = Kit.box(out, "HotelSign", "Block", 0, floor + 12.4, HOTEL_V0 - 13.9, 22, 3, 0.4, CORAL_DARK, "Concrete", { lod = "both" })
		sign.text, sign.tc, sign.ts, sign.font, sign.glow = "CORAL SANDS", "#fff6e0", "none", "LuckiestGuy", true
		-- The big name along the roof, facing the sea.
		local roofSign = Kit.box(out, "HotelRoofSign", "Block", 0, floor + H + 4.6, vF - 2, 44, 5.2, 0.5, TRIM, "Concrete", { lod = "both" })
		roofSign.text, roofSign.tc, roofSign.ts, roofSign.font, roofSign.both = "CORAL SANDS", CORAL_DARK, "none", "LuckiestGuy", true
		for _, e in { -1, 1 } do
			Kit.box(out, "RoofSignLeg", "Block", e * 18, floor + H + 2.2, vF - 2, 0.5, 2.6, 0.5, TRIM, "Metal", { lod = "near" })
		end
	end
	-- The drive in from the road: paving up to the porte-cochère, planters each side.
	do
		local v0, v1 = Island.ROAD_HALF, HOTEL_V0
		local g0 = ground(F, 0, v0)
		local p = Kit.span(out, "Drive", "Block", { 0, g0 + 0.1, v0 }, { 0, floor - 0.3, v1 }, 22, 0.8, "#cdbfa6", "Slate", { lod = "both", solid = true, road = true })
		p.d += 0.5
		for _, e in { -1, 1 } do
			Kit.planter(out, e * 14, ground(F, e * 14, 24), 24, 5 + (e + 1))
			Kit.lamp(out, e * 13.5, ground(F, e * 13.5, 30), 30, if e < 0 then HALF_PI else -HALF_PI)
		end
		-- The low name wall at the road.
		local wg = ground(F, -24, 20)
		local wall = Kit.box(out, "ResortWall", "Block", -24, wg + 1.6, 20, 16, 3.2, 1.4, CORAL, "Concrete", { lod = "both", solid = true })
		wall.text, wall.tc, wall.ts, wall.font = "CORAL SANDS RESORT", "#fff6e0", "none", "LuckiestGuy"
		Kit.box(out, "ResortWallCap", "Block", -24, wg + 3.35, 20, 16.6, 0.3, 1.8, TRIM, "Concrete", { lod = "near" })
	end
	-- The pool: tiled coping, blue water, steps in, a ladder; loungers and umbrellas all round.
	do
		local pv, PL, PW = 96, 56, 16
		local y = floor + 0.2
		for _, e in { -1, 1 } do
			Kit.box(out, "PoolCoping", "Block", 0, y + 0.3, pv + e * (PW / 2 + 0.7), PL + 2.8, 0.6, 1.4, TRIM, "Concrete", { lod = "both" })
			Kit.box(out, "PoolCoping", "Block", e * (PL / 2 + 0.7), y + 0.3, pv, 1.4, 0.6, PW, TRIM, "Concrete", { lod = "both" })
		end
		Kit.box(out, "PoolWater", "Block", 0, y + 0.35, pv, PL, 0.3, PW, "#3fc6e0", "Glass", { lod = "both", t = 0.15 })
		Kit.box(out, "PoolFloor", "Block", 0, y + 0.12, pv, PL, 0.1, PW, "#1e88b5", "SmoothPlastic", { lod = "near" })
		Kit.box(out, "PoolLane", "Block", 0, y + 0.2, pv, PL - 4, 0.05, 0.6, "#0d5f86", "SmoothPlastic", { lod = "fine" })
		for _, e in { -1, 1 } do
			Kit.box(out, "LadderRail", "Block", 20, y + 1.3, pv + e * (PW / 2) - e * 0.3, 0.2, 2, 0.2, "#cfd6dc", "Metal", { lod = "fine" })
		end
		for k = 0, 5 do
			for _, e in { -1, 1 } do
				local u = -24 + k * 9.6
				local v = pv + e * (PW / 2 + 5.5)
				Kit.umbrella(out, u, floor + 0.2, v, if e > 0 then 0 else math.pi, 30 + k * 2 + (e + 1))
			end
		end
		for _, e in { -1, 1 } do
			Kit.planter(out, e * (PL / 2 + 6), floor + 0.2, pv - 6, 2 + (e + 1))
			Kit.planter(out, e * (PL / 2 + 6), floor + 0.2, pv + 6, 1 + (e + 1))
			Kit.palm(out, e * (HOTEL_L / 2 - 2), floor + 0.2, pv + 2, 9500 + e, e * 0.4)
			Kit.palm(out, e * 44, floor + 0.2, TERR - 6, 9510 + e, e * 0.4 + 0.3)
		end
		-- The pool bar at the terrace's east end: a round counter under a thatched roof.
		do
			local bu, bv = 54, 82
			Kit.box(out, "PoolBar", "Cylinder", bu, floor + 2, bv, 3.6, 10, 10, "#c9a46a", "Wood", { lod = "both", rz = HALF_PI, solid = true })
			Kit.box(out, "PoolBarTop", "Cylinder", bu, floor + 3.9, bv, 0.3, 11, 11, "#8a5a30", "Wood", { lod = "near", rz = HALF_PI })
			Kit.post(out, "PoolBarPole", bu, floor + 3.9, bv, 6.5, 1, "#c9a46a", "Wood", { lod = "near" })
			for k, dia in { 15, 12, 8.5, 4.5 } do
				Kit.box(out, "PoolBarThatch", "Cylinder", bu, floor + 10.2 + k * 0.9, bv, 1, dia, dia, if k % 2 == 0 then THATCH_DARK else THATCH, "Grass", { lod = if k == 1 then "both" else "near", rz = HALF_PI })
			end
			for s = 0, 5 do
				local a = s / 6 * math.pi * 2
				local su, sv = bu + math.sin(a) * 7.2, bv + math.cos(a) * 7.2
				Kit.post(out, "BarStool", su, floor + 0.2, sv, 2.6, 0.3, "#5a3f22", "Metal", { lod = "fine" })
				Kit.box(out, "BarStoolSeat", "Cylinder", su, floor + 2.9, sv, 0.4, 1.6, 1.6, "#29b6f6", "SmoothPlastic", { lod = "near", rz = HALF_PI })
			end
		end
		-- Lamps along the terrace's edge.
		for k = 0, 4 do
			Kit.lamp(out, -56 + k * 28, floor + 0.2, TERR - 2, 0)
		end
	end
	-- Steps down from the terrace to the sand, then the cabanas along the beach.
	do
		local foot = ground(F, 0, TERR + 8)
		local n = math.max(1, math.ceil(floor - foot))
		local rise = (floor - foot) / n
		for i = 0, n - 1 do
			local y = floor - (i + 1) * rise
			Kit.box(out, "TerraceStep", "Block", 0, (y + foot - 1.5) / 2 + 0.1, TERR + 0.7 + i * 1.4, 14, y - foot + 1.7, 1.4, "#efe6d6", "Slate", { lod = "both", solid = true })
		end
		for k = 0, 3 do
			local u = -48 + k * 32
			if k == 2 then
				u = 34
			end
			local v = 140
			local g = ground(F, u, v)
			for _, a in { -1, 1 } do
				for _, b in { -1, 1 } do
					Kit.post(out, "CabanaPost", u + a * 4.5, g - 0.5, v + b * 4.5, 9.5, 0.5, WHITE, "Wood", { lod = "near" })
				end
			end
			Kit.box(out, "CabanaTop", "Block", u, g + 9.2, v, 10.4, 0.5, 10.4, WHITE, "Fabric", { lod = "both" })
			Kit.box(out, "CabanaValance", "Block", u, g + 8.5, v, 10.6, 1, 10.6, "#29b6f6", "Fabric", { lod = "near", t = 0 })
			for _, e in { -1, 1 } do
				Kit.box(out, "CabanaCurtain", "Block", u + e * 4.5, g + 4.4, v - 3.2, 0.15, 8, 2.6, WHITE, "Fabric", { lod = "near", t = 0.15 })
			end
			Kit.box(out, "DayBed", "Block", u, g + 1, v + 0.5, 7, 1.4, 6, "#f4efe6", "Fabric", { lod = "near" })
			Kit.box(out, "DayBedFrame", "Block", u, g + 0.4, v + 0.5, 7.6, 0.8, 6.6, WOOD, "Wood", { lod = "near" })
			for _, e in { -1, 1 } do
				Kit.box(out, "Cushion", "Block", u + e * 2, g + 2.1, v + 2.6, 2.4, 1.2, 0.8, if k % 2 == 0 then "#ff8a65" else "#4dd0e1", "Fabric", { lod = "fine" })
			end
		end
	end
	return out
end

-- ---- Surf Point -------------------------------------------------------------------------------------

local function surfPoint(F: Frame): Out
	local out: Out = {}
	arch(out, F, 22, 12, "SURF POINT")
	boardwalk(out, F, { { 0, 17 }, { 0, 110 } }, 6, 0.9)
	-- The Surf Club: a teal shack on a deck, its name over a wide front, board racks outside.
	do
		local su, sv = -32, 104
		local top = highest(F, su, sv, 24, 18) + 1.4
		deck(out, F, su, sv, 24, 18, top)
		boardwalk(out, F, { { -3, 104 }, { su + 12, 104 } }, 4, 0.9)
		hut(out, su, sv - 2, 18, 11, top, "#2a9d8f", WHITE, "#e9c46a", false, 1, "SURF CLUB")
		-- Board racks along the deck's front with boards stood in them.
		for r = 0, 1 do
			local ru = su - 7 + r * 14
			local rv = sv + 6.5
			Kit.box(out, "BoardRack", "Block", ru, top + 1.3, rv, 9, 0.4, 1.6, WOOD_DARK, "Wood", { lod = "near" })
			Kit.box(out, "BoardRackTop", "Block", ru, top + 4.4, rv - 0.6, 9, 0.4, 0.4, WOOD_DARK, "Wood", { lod = "near" })
			for _, e in { -1, 1 } do
				Kit.post(out, "BoardRackPost", ru + e * 4.3, top, rv - 0.4, 4.6, 0.5, WOOD_DARK, "Wood", { lod = "near" })
			end
			for e = 0, 3 do
				surfboard(out, ru - 3.3 + e * 2.2, top + 0.2, rv, 0, -0.12, r * 5 + e)
			end
		end
		Kit.bench(out, su + 10, top, sv - 6.5, -HALF_PI)
		Kit.lights(out, { su - 11, top + 9.4, sv + 8.5 }, { su + 11, top + 9.4, sv + 8.5 }, 0.7, 7)
		Kit.palm(out, su - 15, ground(F, su - 15, sv - 2), sv - 2, 9601, 0.7)
	end
	-- The lifeguard tower: four legs, a red and white hut up top, a ramp down, a flag.
	do
		local lu, lv = 30, 136
		local g = ground(F, lu, lv)
		local top = g + 9
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				Kit.rod(out, "TowerLeg", { lu + a * 4.6, g - 1, lv + b * 4.6 }, { lu + a * 3.6, top, lv + b * 3.6 }, 0.7, WHITE, "Wood", { lod = "both", solid = true })
			end
			Kit.span(out, "TowerBrace", "Block", { lu + a * 4.3, g + 1, lv - 4.3 }, { lu + a * 3.8, top - 1, lv + 3.8 }, 0.35, 0.35, WHITE, "Wood", { lod = "fine" })
		end
		Kit.box(out, "TowerDeck", "Block", lu, top + 0.3, lv, 11, 0.6, 11, "#e9e4da", "WoodPlanks", { lod = "both", solid = true })
		Kit.box(out, "TowerHut", "Block", lu, top + 3.6, lv - 1, 7.6, 6, 6.6, "#e53935", "WoodPlanks", { lod = "both", solid = true })
		Kit.box(out, "TowerBand", "Block", lu, top + 4.4, lv - 1, 7.7, 1.8, 6.7, WHITE, "WoodPlanks", { lod = "near" })
		Kit.box(out, "TowerWindow", "Block", lu, top + 4.4, lv + 2.37, 6, 1.6, 0.1, "#1e2a33", "Glass", { lod = "near" })
		Kit.box(out, "TowerRoof", "Block", lu, top + 7, lv - 1, 9.4, 0.5, 8.6, "#f4f1ea", "SmoothPlastic", { lod = "both" })
		for _, e in { -1, 1 } do
			rail(out, { lu + e * 5.3, top + 0.6, lv - 5.2 }, { lu + e * 5.3, top + 0.6, lv + 5.2 }, WHITE)
		end
		rail(out, { lu - 5.3, top + 0.6, lv + 5.2 }, { lu + 5.3, top + 0.6, lv + 5.2 }, WHITE)
		-- The ramp down the land side.
		local foot = { lu, ground(F, lu, lv - 22) + 0.3, lv - 22 }
		Kit.span(out, "TowerRamp", "Block", foot, { lu, top + 0.3, lv - 5.4 }, 3.6, 0.5, "#e9e4da", "WoodPlanks", { lod = "both", solid = true })
		for r = 0, 8 do
			local t = r / 8
			Kit.box(out, "RampCleat", "Block", lu, foot[2] + (top - foot[2]) * t + 0.35, foot[3] + (lv - 5.4 - foot[3]) * t, 3.4, 0.2, 0.3, "#c9c0b0", "Wood", { lod = "fine" })
		end
		Kit.post(out, "FlagPole", lu + 4.6, top + 0.6, lv + 4.6, 12, 0.3, WHITE, "Metal", { lod = "near" })
		Kit.box(out, "LifeguardFlag", "Block", lu + 4.6 + 1.5, top + 11.2, lv + 4.6, 3, 1, 0.05, "#e53935", "Fabric", { lod = "near" })
		Kit.box(out, "LifeguardFlag", "Block", lu + 4.6 + 1.5, top + 10.2, lv + 4.6, 3, 1, 0.05, "#fdd835", "Fabric", { lod = "near" })
		Kit.box(out, "RescueCan", "Block", lu - 3.6, top + 3, lv + 2.4, 0.6, 1, 3, "#ff7a1a", "SmoothPlastic", { lod = "fine" })
	end
	-- Boards stuck in the sand down by the water, a bonfire with log seats and tiki torches.
	for i = 0, 5 do
		local u, v = -20 + i * 6.5, 146 + (i % 2) * 3
		surfboard(out, u, ground(F, u, v) - 1.5, v, (hash(i, 61) - 0.5) * 0.6, 0.15 * (hash(i, 62) - 0.5), 20 + i)
	end
	do
		local pu, pv = 0, 124
		local pg = ground(F, pu, pv)
		Kit.box(out, "PitAsh", "Cylinder", pu, pg + 0.05, pv, 0.1, 5.8, 5.8, "#4a4440", "Slate", { lod = "fine", rz = HALF_PI })
		for s = 0, 9 do
			local a = s / 10 * math.pi * 2
			Kit.box(out, "PitStone", "Ball", pu + math.sin(a) * 2.6, pg + 0.3, pv + math.cos(a) * 2.6, 1.4, 1, 1.2, ROCK[s % #ROCK + 1], "Slate", { lod = "fine" })
		end
		for s = 0, 3 do
			local a = s * 1.6
			Kit.rod(out, "FireLog", { pu + math.sin(a) * 1.6, pg + 0.3, pv + math.cos(a) * 1.6 }, { pu - math.sin(a) * 0.2, pg + 1.3, pv - math.cos(a) * 0.2 }, 0.5, "#5a3f22", "Wood", { lod = "fine" })
		end
		Kit.box(out, "Embers", "Ball", pu, pg + 0.3, pv, 2, 0.6, 2, "#ff7043", "Neon", { lod = "fine", lamp = "#ff9a4a", t = 0.2, heat = true })
		for s = 0, 3 do
			local a = s / 4 * math.pi * 2 + 0.4
			local lu, lv = pu + math.sin(a) * 6, pv + math.cos(a) * 6
			local lg = ground(F, lu, lv)
			Kit.rod(out, "LogSeat", { lu - math.cos(a) * 2.6, lg + 0.7, lv + math.sin(a) * 2.6 }, { lu + math.cos(a) * 2.6, lg + 0.7, lv - math.sin(a) * 2.6 }, 1.4, "#7a5a3a", "Wood", { lod = "near" })
			Kit.torch(out, pu + math.sin(a + 0.8) * 9, ground(F, pu + math.sin(a + 0.8) * 9, pv + math.cos(a + 0.8) * 9), pv + math.cos(a + 0.8) * 9)
		end
	end
	-- Surf lessons on the sand: soft boards laid in a row, the coach's sign, a hammock between two
	-- palms, an outdoor shower.
	do
		for i = 0, 4 do
			local u, v = -54 + i * 4, 130
			local g = ground(F, u, v)
			Kit.box(out, "SoftBoard", "Block", u, g + 0.2, v, 2.2, 0.4, 7.4, if i % 2 == 0 then "#4fc3f7" else "#ffb74d", "SmoothPlastic", { lod = "near" })
			Kit.box(out, "SoftBoardStripe", "Block", u, g + 0.42, v, 0.4, 0.05, 7, WHITE, "SmoothPlastic", { lod = "fine" })
		end
		local lg = ground(F, -62, 124)
		Kit.post(out, "LessonPost", -62, lg - 0.5, 124, 6.5, 0.4, WOOD_DARK, "Wood", { lod = "near" })
		local ls = Kit.box(out, "LessonSign", "Block", -62, lg + 5, 124, 5.6, 1.8, 0.3, "#ffd54f", "Wood", { lod = "near" })
		ls.text, ls.tc, ls.ts, ls.font = "LESSONS", "#1d3346", "none", "LuckiestGuy"
		local h0, h1 = { 40, 0, 96 }, { 54, 0, 100 }
		Kit.palm(out, h0[1], ground(F, h0[1], h0[3]), h0[3], 9604, -1.2)
		Kit.palm(out, h1[1], ground(F, h1[1], h1[3]), h1[3], 9605, 1.9)
		local ya, yb = ground(F, h0[1], h0[3]) + 4, ground(F, h1[1], h1[3]) + 4
		local prev = { h0[1], ya, h0[3] }
		for k = 1, 6 do
			local t = k / 6
			local q = { h0[1] + (h1[1] - h0[1]) * t, ya + (yb - ya) * t - 2.2 * 4 * t * (1 - t), h0[3] + (h1[3] - h0[3]) * t }
			Kit.span(out, "Hammock", "Block", prev, q, 3, 0.2, if k % 2 == 0 then "#ef5350" else "#ffca28", "Fabric", { lod = "near" })
			prev = q
		end
		local sg = ground(F, 12, 112)
		Kit.post(out, "ShowerPost", 12, sg - 0.5, 112, 9, 0.5, "#cfd6dc", "Metal", { lod = "near" })
		Kit.box(out, "ShowerHead", "Cylinder", 12, sg + 8, 113, 0.4, 1.2, 1.2, "#cfd6dc", "Metal", { lod = "fine", rz = HALF_PI })
		Kit.box(out, "ShowerGrate", "Block", 12, sg + 0.1, 113, 3, 0.2, 3, WOOD, "WoodPlanks", { lod = "fine" })
	end
	Kit.palm(out, 14, ground(F, 14, 96), 96, 9602, -0.5)
	return out
end

-- ---- Spots ------------------------------------------------------------------------------------------

local BUILD: { [string]: (F: Frame) -> Out } = {
	palmbeach = palmBeach,
	turtlebeach = turtleBeach,
	seastacks = seaStacks,
	lighthousepoint = lighthousePoint,
	snapperbay = snapperBay,
	coralsands = coralSands,
	surfpoint = surfPoint,
}
Spots.BUILD = BUILD

-- A spot's pieces (made fresh each call; nothing kept).
function Spots.pieces(id: string): Out
	return BUILD[id](Spots.frame(id))
end

-- Every coast spot for client/Farmland, made when the camera comes near.
function Spots.spots(): { { [string]: any } }
	local out = {}
	for _, d in Spots.LIST do
		local F = Spots.frame(d.id)
		-- (The frame's middle in the spot's own middle, so its distance is measured from there.)
		local mu, mv = 0, (Island.ROAD_HALF + d.reach) / 2
		local x, z = toWorld(F, mu, mv)
		local id = d.id
		table.insert(out, {
			x = x,
			y = SINK,
			z = z,
			yaw = F.yaw,
			kind = id,
			make = function()
				local pieces = BUILD[id](F)
				for _, p in pieces do
					p.v -= mv
				end
				return pieces
			end,
		})
	end
	return Kit.dressSpots(out)
end

-- Coast dressing keeps off the spots (shared/IslandCoast: palms, walls).
function Spots.covers(x: number, z: number, margin: number?): boolean
	return Spots.at(x, z, margin) ~= nil
end

-- Lighthouse Point's light (tests, the far view).
function Spots.light(): (number, number)
	return toWorld(Spots.frame("lighthousepoint"), LIGHT_U, LIGHT_V)
end

-- A small fishing boat on its own (bow toward +z, at 0, 0), its waterline at Spots.BOAT_WATER: the
-- race venues sail them across their bays (client/VenueDress).
function Spots.boat(out: Out, col: string, seed: number, mast: boolean)
	boat(out, 0, 0, 0, col, seed, mast)
end
Spots.BOAT_WATER = WATER

return Spots
