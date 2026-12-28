--!strict
-- Scrapyard Bowl: the demolition derby in the spare land off the hub's -x, -z corner (grid cell
-- -1, -1: shared/TownSquare.SPARE), past Motor Row. Kegan approved the plan on 2026-12-25 ("Build
-- it as shown"). It takes the cell's outer (-x) half; the hub-ward half is kept free.
--
-- From the ring road (z = -700) a drive runs in (-z) past the car park and the PITSTOP DOGS food
-- truck to the pits: two corrugated sheds, the DERBY ENTRY arch over the glowing join pad, the
-- tow truck, ambulance and water truck. Past the pits is the bowl itself: a mud arena with rounded
-- corners inside red and white concrete barriers and a catch fence, a roofed grandstand on its -x
-- side (the announcer's booth on top), an open stand on its +x side, four lattice floodlights, the
-- big screen and start lights at the far (-z) end, and past that the scrapyard (crushed-car
-- stacks, the magnet crane, the car crusher, tyre piles) inside a chain fence.
--
-- Positions in the bowl's own frame: u across (world +x) and v along (world +z, toward the pits
-- and the ring road), (0, 0) the arena's middle. Plain numbers, so plain Luau (tests, server
-- matches, preview tools) can read the layout; parts are made only in build.

-- (Roblox's `game`, looked up so plain Luau (the tests) can load this too.)
local FlatPaint = (function(): any
	local env = (getfenv(1) :: any)
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FlatPaint")) :: any
		else (require :: any)("./FlatPaint")
end)()
-- The game's own cars, standing about as scenery. (Only build uses it, so only in Roblox.)
local RealCar: any = nil
-- Which of the game's own cars lie about the yard and stand in the shed.
local WRECKS = { "civic", "salon", "woodie", "cruiser", "hauler", "bandit", "sprint" }
local PROJECT_CAR = "bandit"

local Derby = {}

Derby.NAME = "Scrapyard Bowl"
Derby.CX = -1720 -- the arena's middle, world x
Derby.CZ = -1180 -- and world z
Derby.TOP = -0.5 -- the ground's top (the world roads' top, server/World RoadTop)

-- The arena inside its barriers: half its width (u) and length (v), the corners' radius.
Derby.AU = 80
Derby.AV = 130
Derby.R = 36
Derby.WALLAT = 1.4 -- the barrier's middle, out past the arena's edge
-- The mud wallow in the middle: it slows cars down (half its width, half its length).
Derby.WALLOW = { u = 26, v = 20 }
Derby.WALLOW_SPEED = 0.62 -- the top speed's share in it

-- The gate in the pits' end of the barrier (closed: you join on the pad in front of it).
Derby.GATE = { half = 16, v = 130 }
-- The glowing join pad in front of the gate, in the pits: drive (or walk) onto it to join.
Derby.PAD = { half = 13, v0 = 142, v1 = 170 }
Derby.STANDS = {
	west = { u0 = -94, u1 = -146, v0 = -112, v1 = 112, tiers = 8, roof = true },
	east = { u0 = 94, u1 = 134, v0 = -100, v1 = 100, tiers = 6, roof = false },
}
Derby.RISE = 2.6 -- each tier's rise
Derby.SEAT_UP = 1.1 -- a seat's top over its tier
Derby.SCREEN = { u = 0, v = -162 } -- the big screen, facing the arena (+v)
Derby.LIGHTS = { { -118, -148 }, { 118, -148 }, { -118, 148 }, { 118, 148 } }
Derby.YARD = { u0 = -150, u1 = 150, v0 = -330, v1 = -182 } -- the scrapyard inside its chain fence
Derby.PITS = { u0 = -124, u1 = 124, v0 = 136, v1 = 240 }
Derby.PARK = { u0 = -112, u1 = 112, v0 = 252, v1 = 430 } -- the car park, either side of the drive
Derby.DRIVE = 15 -- the drive's half width (u = 0, from the ring road to the pits)
Derby.FOOD = { u = 142, v = 318 } -- the PITSTOP DOGS truck, its hatch toward -u
Derby.ROAD_LINE = -700 -- the ring road the drive leaves (along x)
Derby.ROAD_KERB = -725 -- its -z kerb's edge
Derby.CELL = { x0 = -2075, x1 = -1380, z0 = -2075, z1 = -725 } -- the derby's share of the cell
-- The crew's vehicles in the pits: { kind, u, v, yaw } (nose toward +Z at yaw 0).
Derby.TRUCKS = {
	{ kind = "tow", u = -46, v = 214, yaw = math.pi },
	{ kind = "ambulance", u = 48, v = 210, yaw = math.pi },
	{ kind = "water", u = -104, v = 222, yaw = math.pi / 2 },
}
-- Crash Callahan, the promoter, by the arch (facing the drive: +v).
Derby.NPC = { u = 24, v = 176 }
-- The weekly MOST WRECKS board, across the drive from him (facing the drive in: +v).
Derby.BOARD = { u = -28, v = 184 }

-- Frame (u, v) -> world (x, z), and back.
function Derby.toWorld(u: number, v: number): (number, number)
	return Derby.CX + u, Derby.CZ + v
end
function Derby.toLocal(x: number, z: number): (number, number)
	return x - Derby.CX, z - Derby.CZ
end

-- How far (u, v) is inside the arena's rounded edge (negative: outside it).
function Derby.inset(u: number, v: number): number
	local A, B, R = Derby.AU, Derby.AV, Derby.R
	local qu, qv = math.abs(u) - (A - R), math.abs(v) - (B - R)
	if qu > 0 and qv > 0 then
		return R - math.sqrt(qu * qu + qv * qv)
	end
	return math.min(A - math.abs(u), B - math.abs(v))
end

-- Whether world (x, z) is inside the arena (margin studs further in).
function Derby.inArena(x: number, z: number, margin: number?): boolean
	local u, v = Derby.toLocal(x, z)
	return Derby.inset(u, v) >= (margin or 0)
end

-- The way back in from (u, v) (unit, toward the arena), for pushing things off the barrier.
function Derby.inward(u: number, v: number): (number, number)
	local A, B, R = Derby.AU, Derby.AV, Derby.R
	local qu, qv = math.abs(u) - (A - R), math.abs(v) - (B - R)
	local su, sv = if u < 0 then -1 else 1, if v < 0 then -1 else 1
	if qu > 0 and qv > 0 then
		local l = math.sqrt(qu * qu + qv * qv)
		return -su * qu / l, -sv * qv / l
	end
	if A - math.abs(u) < B - math.abs(v) then
		return -su, 0
	end
	return 0, -sv
end

-- Whether world (x, z) is in the mud wallow.
function Derby.inWallow(x: number, z: number): boolean
	local u, v = Derby.toLocal(x, z)
	local W = Derby.WALLOW
	return (u / W.u) ^ 2 + (v / W.v) ^ 2 <= 1
end

-- Whether world (x, z) is on the join pad.
function Derby.onPad(x: number, z: number): boolean
	local u, v = Derby.toLocal(x, z)
	local P = Derby.PAD
	return math.abs(u) <= P.half and v >= P.v0 and v <= P.v1
end

-- The eight starting spots round the arena, nose toward its middle: { x, z, fx, fz }.
function Derby.slots(): { { number } }
	local out = {}
	for _, s in { { -56, -84 }, { 56, 84 }, { 56, -84 }, { -56, 84 }, { -60, -28 }, { 60, 28 }, { 60, -28 }, { -60, 28 } } do
		local u, v = s[1], s[2]
		local l = math.sqrt(u * u + v * v)
		local x, z = Derby.toWorld(u, v)
		table.insert(out, { x, z, -u / l, -v / l })
	end
	return out
end

-- Where a player comes out after a match (or LEAVE): on the drive past the pad, facing the car
-- park (+v), one spot along per player so cars don't land on each other.
function Derby.exitSpot(k: number): (number, number, number, number)
	local lane = (k - 1) % 2
	local row = math.floor((k - 1) / 2) % 4
	local x, z = Derby.toWorld(if lane == 0 then -7 else 7, 196 + row * 13)
	return x, z, 0, 1
end

-- The Warp menu's spot: on the drive in from the ring road, facing the pits.
function Derby.warpSpot(): { x: number, y: number, z: number, dx: number, dz: number }
	local x, z = Derby.toWorld(-7, 300)
	return { x = x, y = Derby.TOP, z = z, dx = 0, dz = -1 }
end

-- The rectangles (u0, u1, v0, v1) the bowl paves or builds on (the meadow's cut away under them).
local function rects(): { { number } }
	local kerbV = Derby.ROAD_KERB - Derby.CZ
	return {
		-- The arena, its barriers, the stands and the walks round them.
		{ -152, 140, -176, 136 },
		-- The scrapyard.
		{ Derby.YARD.u0 - 4, Derby.YARD.u1 + 4, Derby.YARD.v0 - 4, -176 },
		-- The pits.
		{ Derby.PITS.u0, Derby.PITS.u1, Derby.PITS.v0, Derby.PITS.v1 },
		-- The car park and the drive out to the ring road's kerb.
		{ Derby.PARK.u0, Derby.PARK.u1, Derby.PARK.v0 - 12, Derby.PARK.v1 },
		{ -Derby.DRIVE - 2, Derby.DRIVE + 2, Derby.PARK.v1, kerbV },
		-- The food truck's patch.
		{ Derby.FOOD.u - 20, Derby.FOOD.u + 26, Derby.FOOD.v - 34, Derby.FOOD.v + 34 },
	}
end
Derby.rects = rects

-- The same rectangles in world x0, x1, z0, z1 (for the meadow's holes, server/World).
local holeCache: { { number } }? = nil
function Derby.holes(): { { number } }
	if holeCache then
		return holeCache
	end
	local out = {}
	for _, r in rects() do
		local xa, za = Derby.toWorld(r[1], r[3])
		local xb, zb = Derby.toWorld(r[2], r[4])
		table.insert(out, { math.min(xa, xb), math.max(xa, xb), math.min(za, zb), math.max(za, zb) })
	end
	holeCache = out
	return out
end

-- Whether world (x, z) is anywhere the bowl uses, or within margin studs of it: world scenery
-- (trees, lamps, meadow props and paths) keeps off.
function Derby.covers(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	for _, h in Derby.holes() do
		if x >= h[1] - m and x <= h[2] + m and z >= h[3] - m and z <= h[4] + m then
			return true
		end
	end
	return false
end

-- The opening the drive needs in the ring road's -z kerb: { side, x0, x1 } (server/World road()).
function Derby.kerbGaps(): { { number } }
	local x0, x1 = Derby.toWorld(-Derby.DRIVE - 2, 0), Derby.toWorld(Derby.DRIVE + 2, 0)
	return { { -1, x0, x1 } }
end

-- Whether world (x, z) is in the derby's share of the cell (its woods are its own).
function Derby.inCell(x: number, z: number, margin: number?): boolean
	local C, m = Derby.CELL, margin or 0
	return x >= C.x0 - m and x <= C.x1 + m and z >= C.z0 - m and z <= C.z1 + m
end

-- The floodlights' feet, kept clear of trees.
local function nearLight(x: number, z: number, r: number): boolean
	for _, l in Derby.LIGHTS do
		local lx, lz = Derby.toWorld(l[1], l[2])
		if (x - lx) ^ 2 + (z - lz) ^ 2 < (r + 12) ^ 2 then
			return true
		end
	end
	return false
end

-- Whether (x, z) is clear for a tree reaching r: in the derby's share of the cell, off everything
-- it paves or builds (with room round it), and off the pylon by the drive in.
function Derby.treeClear(x: number, z: number, r: number): boolean
	local C = Derby.CELL
	if x < C.x0 + r + 4 or x > C.x1 - r - 4 or z < C.z0 + r + 4 or z > C.z1 - r - 4 then
		return false
	end
	if Derby.covers(x, z, r + 10) or nearLight(x, z, r) then
		return false
	end
	local pu, pv = Derby.toLocal(x, z)
	if math.abs(pu - 30) < r + 12 and math.abs(pv - 436) < r + 12 then
		return false
	end
	return true
end

-- The woods round the bowl (client/DerbyLife plants them, the towns' own pine and oak): rows along
-- the edges and clumps on the open land. { x, z, kind, scale }. Seeded: the same every time.
local treeCache: { { any } }? = nil
function Derby.trees(): { { any } }
	if treeCache then
		return treeCache
	end
	local out = {}
	local seed = 4049
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local C = Derby.CELL
	local function add(x: number, z: number, lo: number, hi: number, pine: number)
		local sc = lo + rnd() * (hi - lo)
		if Derby.treeClear(x, z, 6.6 * sc) then
			table.insert(out, { x, z, if rnd() < pine then "pine" else "oak", sc })
		end
	end
	for _, row in { { 22, 16, 2.3, 3.1, 0.85 }, { 42, 19, 1.7, 2.4, 0.75 }, { 62, 26, 1.2, 1.8, 0.6 } } do
		local inset, step, lo, hi, pine = row[1], row[2], row[3], row[4], row[5]
		for a = C.x0 + 16, C.x1 - 16, step do
			add(a + (rnd() - 0.5) * 8, C.z0 + inset + (rnd() - 0.5) * 6, lo, hi, pine)
			add(a + (rnd() - 0.5) * 8, C.z1 - inset + (rnd() - 0.5) * 6, lo, hi, pine)
		end
		for a = C.z0 + 16, C.z1 - 16, step do
			add(C.x0 + inset + (rnd() - 0.5) * 6, a + (rnd() - 0.5) * 8, lo, hi, pine)
		end
	end
	for gx = C.x0 + 90, C.x1 - 60, 60 do
		for gz = C.z0 + 90, C.z1 - 90, 60 do
			if rnd() < 0.62 then
				local n = 3 + math.floor(rnd() * 4)
				for _ = 1, n do
					add(gx + (rnd() - 0.5) * 50, gz + (rnd() - 0.5) * 50, 1.0, 2.0, 0.75)
				end
			end
		end
	end
	treeCache = out
	return out
end

-- The stands' tiers: depth of each.
local function tierDepth(st: any): number
	return (math.abs(st.u1 - st.u0) - 10) / st.tiers
end
Derby.tierDepth = tierDepth

-- Every seat a fan may sit on (client/DerbyLife seats its crowd): { x, y over TOP, z, face x,
-- face z, tier }. The fans face the arena.
function Derby.seats(every: number?): { { number } }
	local e = every or 2.6
	local out = {}
	for _, st in { Derby.STANDS.west, Derby.STANDS.east } do
		local dir = if st.u1 > st.u0 then 1 else -1
		local depth = tierDepth(st)
		local len = st.v1 - st.v0
		for t = 0, st.tiers - 1 do
			local u = st.u0 + dir * (t * depth + depth * 0.4)
			local y = (t + 1) * Derby.RISE + Derby.SEAT_UP
			for a = 0, 3 do
				local v = st.v0 + a * len / 4 + 5
				local v1 = st.v0 + (a + 1) * len / 4 - 5
				while v <= v1 do
					local x, z = Derby.toWorld(u, v)
					table.insert(out, { x, y, z, -dir, 0, t })
					v += e
				end
			end
		end
	end
	return out
end

-- The car park's bays (client/DerbyLife parks fans' cars in some): { x, z, yaw }, nose to the aisle.
function Derby.parkBays(): { { number } }
	local K = Derby.PARK
	local out = {}
	for _, au in { -78, 78 } do
		for _, side in { -1, 1 } do
			local mu = au + side * 20
			for v0 = K.v0 + 6, K.v1 - 17, 11 do
				local x, z = Derby.toWorld(mu, v0 + 5.5)
				table.insert(out, { x, z, if side > 0 then -math.pi / 2 else math.pi / 2 })
			end
		end
	end
	return out
end

-- Where the marshals stand with their flags (client/DerbyLife): on the platforms at the arena's
-- four corners, outside the barrier, facing in. { x, y, z, face x, face z }.
function Derby.marshals(): { { number } }
	local out = {}
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local d = Derby.R * 0.29 + 8
		local u = c[1] * (Derby.AU - Derby.R * 0.29 + d * 0.707)
		local v = c[2] * (Derby.AV - Derby.R * 0.29 + d * 0.707)
		local x, z = Derby.toWorld(u, v)
		table.insert(out, { x, 2.2, z, -c[1] * 0.707, -c[2] * 0.707 })
	end
	return out
end

-- The pits' people: the crew round the sheds and trucks, fans at the food truck (client/DerbyLife).
-- { x, y, z, face x, face z, kind }.
function Derby.pitFolk(): { { any } }
	local out = {}
	local function add(u: number, v: number, fu: number, fv: number, kind: string)
		local x, z = Derby.toWorld(u, v)
		table.insert(out, { x, 0, z, fu, fv, kind })
	end
	-- At the sheds' benches.
	add(-82, 160, -1, 0, "stand")
	add(-76, 182, 0, -1, "point")
	add(84, 166, 1, 0, "phone")
	add(78, 186, 0, -1, "stand")
	-- By the trucks.
	add(-34, 204, 1, 0, "stand")
	add(60, 200, -1, 0, "clap")
	-- The queue at PITSTOP DOGS.
	local F = Derby.FOOD
	for q = 0, 3 do
		add(F.u - 12 - q * 3.2, F.v - 2 + (q % 2) * 1.4, 1, 0, if q == 0 then "point" elseif q == 1 then "phone" else "stand")
	end
	for _, t in Derby.picnic() do
		add(t[1] - 4.4, t[2] - 1, 1, 0, "sit")
		add(t[1] + 4.4, t[2] + 1, -1, 0, "sit")
	end
	return out
end

-- The picnic tables by the food truck: { u, v }.
function Derby.picnic(): { { number } }
	local F = Derby.FOOD
	return { { F.u - 4, F.v - 26 }, { F.u - 4, F.v + 24 } }
end

-- ---------------------------------------------------------------------------------------------
-- Building it (Roblox only).

function Derby.build(parent: Instance): Model
	RealCar = RealCar or require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RealCar"))
	local S = Derby
	local m = Instance.new("Model")
	m.Name = "Derby"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = parent
	-- The smaller dressing streams in and out like the rest of the world.
	local detail = Instance.new("Model")
	detail.Name = "DerbyDetail"
	detail.Parent = parent
	local M = Enum.Material
	local function hexc(h: string): Color3
		return Color3.fromHex(h)
	end
	local MUD = hexc("#6b5038")
	local MUD_DARK = hexc("#4b3726")
	local MUD_WET = hexc("#3c2c1f")
	local CONCRETE = hexc("#c9c6bd")
	local CONCRETE_DARK = hexc("#a9a59b")
	local ASPHALT = hexc("#3a3d42")
	local WHITE = hexc("#f4f4ef")
	local RED = hexc("#e0302b")
	local YELLOW = hexc("#f6c21c")
	local NAVY = hexc("#13213d")
	local STEEL = hexc("#5d6670")
	local GALV = hexc("#9aa3ab")
	local DARK = hexc("#22262b")
	local RUST = hexc("#9a4a24")
	local RUST_DARK = hexc("#6e3419")
	local ORANGE = hexc("#ff7a1a")
	local SEAT_A = hexc("#e2453c")
	local SEAT_B = hexc("#f2b632")
	local TYRE = hexc("#1f2023")
	local GLASS = hexc("#9fc6dc")
	local Y = S.TOP

	local function part(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = M.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if opts then
			for k, v in opts do
				(p :: any)[k] = v
			end
		end
		p.Parent = into
		return p
	end
	local function wedge(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): BasePart
		local p = Instance.new("WedgePart")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = M.SmoothPlastic
		if opts then
			for k, v in opts do
				(p :: any)[k] = v
			end
		end
		p.Parent = into
		return p
	end
	-- A CFrame at (u, y over the ground, v), turned by yaw about up.
	local function at(u: number, y: number, v: number, yaw: number?): CFrame
		return CFrame.new(S.CX + u, Y + y, S.CZ + v) * CFrame.Angles(0, yaw or 0, 0)
	end
	-- A box from (u0, v0) to (u1, v1), y0 to y1 over the ground.
	local function slab(into: Instance, name: string, u0: number, u1: number, v0: number, v1: number, y0: number, y1: number, color: Color3, opts: { [string]: any }?): BasePart?
		if u0 > u1 then
			u0, u1 = u1, u0
		end
		if v0 > v1 then
			v0, v1 = v1, v0
		end
		if u1 - u0 < 0.05 or v1 - v0 < 0.05 or y1 - y0 < 0.01 then
			return nil
		end
		local made = part(into, name, Vector3.new(u1 - u0, y1 - y0, v1 - v0), at((u0 + u1) / 2, (y0 + y1) / 2, (v0 + v1) / 2), color, opts)
		-- (Paint: on the ground, a hair thick. Flush with it up close.)
		if y0 == 0 and y1 <= 0.13 and opts and opts.CanCollide == false then
			FlatPaint.mark(made, y1, y1 / 3)
		end
		return made
	end
	-- A beam from a to b (world points), w thick.
	local function beam(into: Instance, name: string, a: Vector3, b: Vector3, w: number, color: Color3, opts: { [string]: any }?): BasePart
		local d = b - a
		return part(into, name, Vector3.new(w, w, d.Magnitude), CFrame.lookAt((a + b) / 2, b), color, opts)
	end
	local function W(u: number, y: number, v: number): Vector3
		return Vector3.new(S.CX + u, Y + y, S.CZ + v)
	end
	local SignText = require(script.Parent:WaitForChild("SignText")) :: any
	local StandBack = require(script.Parent:WaitForChild("StandBack")) :: any
	local function sign(board: BasePart, face: Enum.NormalId, text: string, canvas: Vector2, colour: Color3?, stroke: boolean?): SurfaceGui
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = canvas
		gui.LightInfluence = 0
		gui.Parent = board
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.Size = UDim2.fromScale(0.9, 0.78)
		t.Position = UDim2.fromScale(0.05, 0.11)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = colour or WHITE
		if stroke then
			t.TextStrokeTransparency = 0.25
			t.TextStrokeColor3 = DARK
		end
		SignText.mark(t, "LuckiestGuy")
		t.Parent = gui
		return gui
	end
	local function cyl(into: Instance, name: string, len: number, dia: number, cf: CFrame, color: Color3, opts: { [string]: any }?): BasePart
		local p = part(into, name, Vector3.new(len, dia, dia), cf, color, opts)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	-- A tyre lying flat (its axle up) at (u, y, v).
	local function flatTyre(into: Instance, u: number, y: number, v: number, dia: number?)
		local d = dia or 3.4
		cyl(into, "Tyre", 1.3, d, at(u, y + 0.65, v) * CFrame.Angles(0, 0, math.pi / 2), TYRE, { Material = M.Rubber })
		cyl(into, "TyreHole", 1.34, d * 0.52, at(u, y + 0.65, v) * CFrame.Angles(0, 0, math.pi / 2), hexc("#0e0f11"), { Material = M.Rubber, CanCollide = false })
	end
	local function drum(into: Instance, u: number, v: number, colour: Color3, tipped: boolean?)
		local cf = if tipped then at(u, 1.15, v) * CFrame.Angles(0, 0.4, 0) else at(u, 1.75, v) * CFrame.Angles(0, 0, math.pi / 2)
		cyl(into, "Drum", 3.5, 2.3, cf, colour, { Material = M.Metal })
		for _, k in { -0.9, 0.9 } do
			cyl(into, "DrumBand", 0.22, 2.4, cf * CFrame.new(k, 0, 0), colour:Lerp(DARK, 0.35), { Material = M.Metal, CanCollide = false })
		end
		cyl(into, "DrumLid", 0.06, 2.1, cf * CFrame.new(1.76, 0, 0), colour:Lerp(WHITE, 0.2), { Material = M.Metal, CanCollide = false })
	end

	-- ── The ground: the mud arena, the walks round it ──────────────────────────────────────────
	local bowl = Instance.new("Model")
	bowl.Name = "Bowl"
	bowl.Parent = m
	local T = 1
	-- Concrete walks under the whole bowl, the mud laid on top inside the barriers.
	slab(bowl, "Walk", -152, 140, -176, 136, -T, 0, CONCRETE_DARK, { Material = M.Concrete })
	-- The arena's mud, as strips that follow the rounded corners (a stud over the walk).
	do
		local A, B, R = S.AU + S.WALLAT, S.AV + S.WALLAT, S.R
		local n = 10
		slab(bowl, "Mud", -A, A, -(B - R), B - R, 0, 0.2, MUD, { Material = M.Mud })
		for _, sv in { -1, 1 } do
			for k = 0, n - 1 do
				local a0 = (k / n) * math.pi / 2
				local a1 = ((k + 1) / n) * math.pi / 2
				local h0 = (B - R) + R * math.sin(a0)
				local h1 = (B - R) + R * math.sin(a1)
				local half = (A - R) + R * math.cos(a1)
				slab(bowl, "Mud", -half, half, sv * h0, sv * h1, 0, 0.2, MUD, { Material = M.Mud })
			end
		end
	end
	-- Darker churned patches and the tyre ruts (paint: never collides).
	local P = 0.24
	-- (Soft ovals, not boxes: no hard edges on the mud. A wide faint one under a smaller darker one.)
	local function patch(name: string, u: number, v: number, w: number, l: number, yaw: number, colour: Color3, tr: number)
		for k, grow in { 1, 0.62 } do
			local d = cyl(bowl, name, 0.04, 2, at(u, P + k * 0.01, v, yaw) * CFrame.Angles(0, 0, math.pi / 2), colour, { Material = M.Mud, CanCollide = false, CanQuery = false, Transparency = math.min(0.92, tr + (if k == 1 then 0.25 else 0)) })
			d.Size = Vector3.new(0.04, l * grow, w * grow)
		end
	end
	do
		local seed = 77
		local function rnd(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		for _ = 1, 26 do
			local u, v = (rnd() - 0.5) * 130, (rnd() - 0.5) * 220
			if S.inset(u, v) > 10 then
				patch("Churn", u, v, 8 + rnd() * 14, 10 + rnd() * 20, rnd() * math.pi, MUD_DARK, 0.25 + rnd() * 0.3)
			end
		end
		-- Ruts: loops of tyre tracks round the arena (two lines each).
		for ring = 0, 2 do
			local ru, rv = 52 - ring * 15, 98 - ring * 26
			local steps = 40
			for i = 0, steps - 1 do
				local a0, a1 = i / steps * math.pi * 2, (i + 1) / steps * math.pi * 2
				local u0, v0 = math.cos(a0) * ru, math.sin(a0) * rv
				local u1, v1 = math.cos(a1) * ru, math.sin(a1) * rv
				local du, dv = u1 - u0, v1 - v0
				local len = math.sqrt(du * du + dv * dv)
				local yaw = math.atan2(du, dv)
				local nu, nv = dv / len, -du / len
				for _, side in { -3.4, 3.4 } do
					if (i + ring) % 7 ~= 0 then
						part(bowl, "Rut", Vector3.new(1.4, 0.04, len + 0.4), at((u0 + u1) / 2 + nu * side, P + 0.075 + 0.017 * ring, (v0 + v1) / 2 + nv * side, yaw), MUD_WET, { Material = M.Mud, CanCollide = false, CanQuery = false, Transparency = 0.35 })
					end
				end
			end
		end
	end
	-- The mud wallow in the middle: a wet dip (slows cars: server/Derby, client/Derby).
	do
		local Wl = S.WALLOW
		local disc = cyl(bowl, "Wallow", 0.06, 2, at(0, 0.27, 0) * CFrame.Angles(0, 0, math.pi / 2), MUD_WET, { Material = M.Mud, CanCollide = false, CanQuery = false, Reflectance = 0.06 })
		disc.Size = Vector3.new(0.06, Wl.v * 2, Wl.u * 2)
		disc.CFrame = at(0, 0.27, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local rim = cyl(bowl, "WallowRim", 0.05, 2, disc.CFrame * CFrame.new(-0.01, 0, 0), MUD_DARK, { Material = M.Mud, CanCollide = false, CanQuery = false })
		rim.Size = Vector3.new(0.05, Wl.v * 2 + 6, Wl.u * 2 + 6)
		-- Puddles in it that catch the light.
		for _, p in { { -8, 4, 9, 6 }, { 9, -5, 7, 5 }, { 2, 10, 5, 4 } } do
			local pd = cyl(bowl, "Puddle", 0.04, 2, at(p[1], 0.31, p[2]) * CFrame.Angles(0, 0, math.pi / 2), hexc("#5d4a3a"), { Material = M.Glass, CanCollide = false, CanQuery = false, Reflectance = 0.25, Transparency = 0.15 })
			pd.Size = Vector3.new(0.04, p[3], p[4])
		end
	end

	-- ── The barriers: red and white concrete round the rounded rectangle, catch fence on top ───
	local walls = Instance.new("Model")
	walls.Name = "Walls"
	walls.Parent = m
	-- The barrier's path: straight runs and the four corners' arcs, as pieces (u, v, yaw, len).
	local pieces: { { number } } = {}
	do
		local A, B, R = S.AU + S.WALLAT, S.AV + S.WALLAT, S.R + S.WALLAT
		local cu, cv = S.AU - S.R, S.AV - S.R
		local function run(u0: number, v0: number, u1: number, v1: number, step: number)
			local du, dv = u1 - u0, v1 - v0
			local len = math.sqrt(du * du + dv * dv)
			local n = math.max(1, math.floor(len / step + 0.5))
			for i = 0, n - 1 do
				local f0, f1 = i / n, (i + 1) / n
				local mu, mv = u0 + du * (f0 + f1) / 2, v0 + dv * (f0 + f1) / 2
				table.insert(pieces, { mu, mv, math.atan2(du, dv), len / n })
			end
		end
		-- Long sides (u = ±A), the far end (v = -B), the pits' end either side of the gate.
		run(-A, -cv, -A, cv, 8)
		run(A, -cv, A, cv, 8)
		run(-cu, -B, cu, -B, 8)
		run(-cu, B, -S.GATE.half, B, 8)
		run(S.GATE.half, B, cu, B, 8)
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local n = 8
			for i = 0, n - 1 do
				local a0, a1 = i / n * math.pi / 2, (i + 1) / n * math.pi / 2
				local u0, v0 = c[1] * (cu + R * math.cos(a0)), c[2] * (cv + R * math.sin(a0))
				local u1, v1 = c[1] * (cu + R * math.cos(a1)), c[2] * (cv + R * math.sin(a1))
				local du, dv = u1 - u0, v1 - v0
				table.insert(pieces, { (u0 + u1) / 2, (v0 + v1) / 2, math.atan2(du, dv), math.sqrt(du * du + dv * dv) + 0.5 })
			end
		end
		_ = A
	end
	for i, pc in pieces do
		local u, v, yaw, len = pc[1], pc[2], pc[3], pc[4]
		local base = at(u, 0, v, yaw)
		local colour = if i % 2 == 0 then RED else WHITE
		part(walls, "BarrierFoot", Vector3.new(3.2, 1.4, len), base * CFrame.new(0, 0.9, 0), CONCRETE, { Material = M.Concrete })
		part(walls, "Barrier", Vector3.new(1.8, 2.8, len), base * CFrame.new(0, 3.0, 0), colour, { Material = M.Concrete })
		part(walls, "BarrierCap", Vector3.new(2.1, 0.4, len), base * CFrame.new(0, 4.6, 0), CONCRETE, { Material = M.Concrete })
		-- Scuffs on the inner faces where cars have hit (dark smears).
		if i % 3 == 1 then
			local inU, inV = S.inward(u, v)
			local side = if inU * math.cos(yaw) - inV * math.sin(yaw) > 0 then 1 else -1
			part(walls, "Scuff", Vector3.new(0.05, 1.1, len * 0.55), base * CFrame.new(side * 0.93, 2.4, 0.4), hexc("#3a3330"), { CanCollide = false, CanQuery = false, Transparency = 0.45 })
		end
		-- The catch fence.
		part(walls, "FencePost", Vector3.new(0.5, 10, 0.5), base * CFrame.new(0, 9.6, len / 2), GALV, { Material = M.Metal })
		part(walls, "FenceMesh", Vector3.new(0.15, 9.2, len), base * CFrame.new(0, 9.4, 0), hexc("#b0bec5"), { Material = M.ForceField, Transparency = 0.55, CanCollide = false, CanQuery = false })
		part(walls, "FenceRail", Vector3.new(0.4, 0.4, len), base * CFrame.new(0, 14.2, 0), GALV, { Material = M.Metal })
		-- The tyre wall: half a stack of old tyres along the inside foot.
		local inU, inV = S.inward(u, v)
		for k = -1, 1, 2 do
			local tu = u + inU * 2.6 + math.sin(yaw) * k * len / 4
			local tv = v + inV * 2.6 + math.cos(yaw) * k * len / 4
			cyl(walls, "WallTyre", 1.3, 3.2, at(tu, 0.85, tv) * CFrame.Angles(0, 0, math.pi / 2), TYRE, { Material = M.Rubber, CanCollide = false })
		end
	end
	-- The gate: a red and white boom across the opening, on its post (client/Derby lifts it while
	-- the lobby's open), with a solid (unseen) wall in the gap: you join on the pad.
	do
		local G = S.GATE
		local gv = S.AV + S.WALLAT
		part(walls, "GateWall", Vector3.new(G.half * 2, 8, 2), at(0, 4, gv), WHITE, { Transparency = 1, CanQuery = false })
		part(walls, "GatePost", Vector3.new(2.2, 6, 2.2), at(-G.half - 1.4, 3, gv), YELLOW, { Material = M.Metal })
		part(walls, "GatePost", Vector3.new(1.4, 3.6, 1.4), at(G.half + 1.4, 1.8, gv), YELLOW, { Material = M.Metal })
		local boom = Instance.new("Model")
		boom.Name = "GateBoom"
		boom.Parent = walls
		local n = 8
		local seg = (G.half * 2 + 1) / n
		for k = 0, n - 1 do
			part(boom, "Boom", Vector3.new(seg, 0.9, 0.7), at(-G.half + (k + 0.5) * seg, 4.6, gv), if k % 2 == 0 then RED else WHITE, { CanCollide = false })
		end
		boom.WorldPivot = at(-G.half - 1.4, 4.6, gv)
		-- Chequered kerb on the pad's side of the gap.
		for k = 0, 7 do
			slab(walls, "GateKerb", -G.half + k * G.half / 4, -G.half + (k + 1) * G.half / 4, gv + 1.2, gv + 3.2, 0, 0.3, if k % 2 == 0 then DARK else WHITE)
		end
	end
	-- Marshal platforms at the four corners, outside the barrier: steps, rail, flag box.
	for _, mk in S.marshals() do
		local u, v = S.toLocal(mk[1], mk[3])
		local yaw = math.atan2(mk[4], mk[5])
		local base = at(u, 0, v, yaw)
		part(walls, "Platform", Vector3.new(6, 2.2, 6), base * CFrame.new(0, 1.1, 0), CONCRETE, { Material = M.Concrete })
		part(walls, "PlatformRail", Vector3.new(6, 0.3, 0.3), base * CFrame.new(0, 5.4, 2.85), YELLOW, { Material = M.Metal })
		for _, k in { -2.85, 2.85 } do
			part(walls, "PlatformRail", Vector3.new(0.3, 0.3, 6), base * CFrame.new(k, 5.4, 0), YELLOW, { Material = M.Metal })
			part(walls, "PlatformPost", Vector3.new(0.3, 3.2, 0.3), base * CFrame.new(k, 3.8, 2.85), YELLOW, { Material = M.Metal })
		end
		part(walls, "FlagBox", Vector3.new(1.6, 1.4, 1), base * CFrame.new(2, 2.9, -2.2), hexc("#2e7d32"), { Material = M.Metal })
		-- Spare flags in the box: green, yellow, red, chequered.
		for k, col in { hexc("#2ecc40"), YELLOW, RED } do
			part(walls, "FlagStick", Vector3.new(0.15, 2.2, 0.15), base * CFrame.new(1.5 + k * 0.3, 4.1, -2.2), hexc("#d7ccc8"))
			part(walls, "Flag", Vector3.new(0.05, 0.8, 1.1), base * CFrame.new(1.5 + k * 0.3, 4.8, -1.6), col, { CanCollide = false })
		end
	end

	-- ── The stands ─────────────────────────────────────────────────────────────────────────────
	local stands = Instance.new("Model")
	stands.Name = "Stands"
	stands.Parent = m
	local function buildStand(st: any, roofed: boolean)
		local dir = if st.u1 > st.u0 then 1 else -1
		local depth = tierDepth(st)
		local len = st.v1 - st.v0
		local tiers = st.tiers
		local rise = S.RISE
		for t = 0, tiers - 1 do
			local ua = st.u0 + dir * t * depth
			local ub = ua + dir * depth
			local y = (t + 1) * rise
			slab(stands, "Tier", ua, ub, st.v0, st.v1, 0, y, CONCRETE, { Material = M.Concrete })
			slab(stands, "TierLip", ua, ua + dir * 0.4, st.v0, st.v1, y - 0.3, y + 0.05, CONCRETE_DARK, { Material = M.Concrete })
			for a = 0, 3 do
				local v0 = st.v0 + a * len / 4 + 3.6
				local v1 = st.v0 + (a + 1) * len / 4 - 3.6
				local colour = if (t + a) % 2 == 0 then SEAT_A else SEAT_B
				slab(stands, "Bench", ua + dir * depth * 0.25, ua + dir * depth * 0.55, v0, v1, y, y + 1.1, colour)
				slab(stands, "BenchBack", ua + dir * depth * 0.55, ua + dir * depth * 0.62, v0, v1, y, y + 2.4, colour:Lerp(DARK, 0.15))
			end
		end
		-- Aisles and handrails.
		for a = 1, 3 do
			local v = st.v0 + a * len / 4
			for t = 0, tiers - 1 do
				local ua = st.u0 + dir * t * depth
				slab(stands, "Step", ua, ua + dir * depth / 2, v - 3, v + 3, (t + 1) * rise - 0.01, (t + 1) * rise + rise / 2, CONCRETE_DARK, { Material = M.Concrete })
			end
			local top = tiers * rise
			local run = tiers * depth
			local h = math.sqrt(run * run + top * top)
			local mid = st.u0 + dir * run / 2
			part(stands, "Handrail", Vector3.new(h, 0.3, 0.3), at(mid, top / 2 + 3.2, v + 3.4) * CFrame.Angles(0, 0, dir * math.atan2(top, run)), GALV, { Material = M.Metal })
		end
		-- The front rail, the back walk and back wall.
		slab(stands, "FrontWall", st.u0 - dir * 0.6, st.u0, st.v0, st.v1, 0, 3.2, CONCRETE_DARK, { Material = M.Concrete })
		slab(stands, "FrontRail", st.u0 - dir * 0.4, st.u0 - dir * 0.2, st.v0, st.v1, 3.2, 4.6, GALV, { Material = M.Metal })
		local backU = st.u0 + dir * tiers * depth
		local topY = tiers * rise
		slab(stands, "BackWalk", backU, st.u1, st.v0, st.v1, 0, topY, CONCRETE, { Material = M.Concrete })
		slab(stands, "BackWall", st.u1 - dir * 1.4, st.u1, st.v0, st.v1, topY, topY + 4.4, CONCRETE_DARK, { Material = M.Concrete })
		-- Its outside, toward the roads.
		StandBack.dress(detail, at(st.u1, 0, (st.v0 + st.v1) / 2, dir * math.pi / 2), len, topY + 4.4, {
			colour = RED,
			trim = YELLOW,
			wall = CONCRETE,
			names = { { a = 0, w = 62, text = "SCRAPYARD BOWL" } },
		})
		-- The stand's ends: concrete cheeks.
		for _, v in { st.v0, st.v1 } do
			local sv = if v == st.v0 then -1 else 1
			for t = 0, tiers - 1 do
				local ua = st.u0 + dir * t * depth
				slab(stands, "Cheek", ua, ua + dir * depth, v, v + sv * 1.4, 0, (t + 1) * rise + 1.6, CONCRETE_DARK, { Material = M.Concrete })
			end
		end
		-- Stairs up the stand's back at each end (a way up from the walk).
		for _, v in { st.v0 - 6, st.v1 + 6 } do
			local n = tiers * 2
			for k = 0, n - 1 do
				local h = (k + 1) * topY / n
				slab(stands, "BackStair", st.u1 - dir * (6 + k * 1.3), st.u1 - dir * (6 + (k + 1) * 1.3), v - 3, v + 3, 0, h, CONCRETE_DARK, { Material = M.Concrete })
			end
		end
		if not roofed then
			-- Flag poles along the back with the bowl's colours.
			for k = 0, 4 do
				local v = st.v0 + k * len / 4
				part(stands, "FlagPole", Vector3.new(0.5, 14, 0.5), at(st.u1 - dir * 0.7, topY + 7, v), GALV, { Material = M.Metal })
				part(stands, "BackFlag", Vector3.new(0.08, 3, 4.6), at(st.u1 - dir * 0.7, topY + 12.4, v + 2.5), if k % 2 == 0 then RED else YELLOW, { CanCollide = false })
			end
			-- A banner on the arena fence, just over the barrier's cap, facing the cars (down at the
			-- stand's own front wall the barrier hid it from everyone).
			-- Three lengths with gaps, each canvas the banner's own shape so the words aren't stretched.
			local fu = dir * (S.AU + S.WALLAT)
			local bv0, bv1, gap = st.v0 + 20, st.v1 - 20, 8
			local seg = (bv1 - bv0 - 2 * gap) / 3
			for k = 0, 2 do
				local s0 = bv0 + k * (seg + gap)
				local b = slab(stands, "StandBanner", fu - dir * 0.36, fu - dir * 0.26, s0, s0 + seg, 4.85, 7.45, NAVY) :: BasePart
				for _, yy in { 4.95, 7.35 } do
					slab(stands, "StandBannerHem", fu - dir * 0.4, fu - dir * 0.22, s0, s0 + seg, yy - 0.12, yy + 0.12, YELLOW)
				end
				sign(b, if dir > 0 then Enum.NormalId.Left else Enum.NormalId.Right, "LAST CAR RUNNING WINS", Vector2.new(math.floor(seg / 2.6 * 64), 64), YELLOW)
			end
			return
		end
		-- The roof on its columns, cantilevered out over the seats; the fascia with the name.
		local roofY = topY + 20
		for k = 0, 8 do
			local v = st.v0 + k * len / 8
			part(stands, "RoofColumn", Vector3.new(1.4, roofY, 1.4), at(st.u1 - dir * 2.5, roofY / 2, v), STEEL, { Material = M.Metal, CastShadow = true })
			part(stands, "RoofBeam", Vector3.new(math.abs(st.u1 - st.u0) + 8, 1.4, 1.2), at((st.u0 + st.u1) / 2 - dir * 4, roofY, v), STEEL, { Material = M.Metal })
			-- A diagonal brace from the column to the beam.
			beam(stands, "RoofBrace", W(st.u1 - dir * 2.5, roofY - 12, v), W(st.u1 - dir * 18, roofY - 0.6, v), 0.8, STEEL, { Material = M.Metal })
		end
		slab(stands, "Roof", st.u0 - dir * 8, st.u1, st.v0 - 2, st.v1 + 2, roofY + 0.7, roofY + 1.9, GALV, { Material = M.Metal, CastShadow = true })
		slab(stands, "RoofEdge", st.u0 - dir * 7, st.u0 - dir * 9, st.v0 - 2.2, st.v1 + 2.2, roofY - 4, roofY + 2, NAVY, { Material = M.Metal })
		for k = 0, 1 do
			local v0 = st.v0 + 8 + k * (len / 2)
			local b = part(stands, "Fascia", Vector3.new(0.4, 4.4, len / 2 - 16), at(st.u0 - dir * 9.25, roofY - 1, v0 + (len / 2 - 16) / 2), NAVY)
			sign(b, if dir > 0 then Enum.NormalId.Left else Enum.NormalId.Right, if k == 0 then "SCRAPYARD BOWL" else "DEMOLITION DERBY", Vector2.new(math.floor((len / 2 - 16) / 4.4 * 72), 72), YELLOW)
		end
		-- The announcer's booth on the back walk's middle: glass front, desk, the PA horns.
		do
			local bu0 = st.u1 - dir * 2
			local bu1 = st.u1 - dir * 15
			local by = topY
			slab(stands, "BoothFloor", bu0, bu1, -10, 10, by, by + 0.6, CONCRETE_DARK, { Material = M.Concrete })
			slab(stands, "BoothBack", bu0, bu0 - dir * 0.8, -10, 10, by + 0.6, by + 10, hexc("#2c3e50"))
			for _, v in { -10, 10 } do
				slab(stands, "BoothSide", bu0, bu1, v - 0.4, v + 0.4, by + 0.6, by + 10, hexc("#2c3e50"))
			end
			slab(stands, "BoothSill", bu1, bu1 + dir * 0.8, -10, 10, by + 0.6, by + 3.6, hexc("#2c3e50"))
			slab(stands, "BoothGlass", bu1 + dir * 0.2, bu1 + dir * 0.5, -9.6, 9.6, by + 3.6, by + 9.4, GLASS, { Material = M.Glass, Transparency = 0.55 })
			slab(stands, "BoothRoof", bu0 + dir * 0.6, bu1 - dir * 1.4, -11, 11, by + 10, by + 10.8, NAVY, { Material = M.Metal })
			slab(stands, "BoothDesk", bu1 + dir * 1, bu1 + dir * 3.4, -8, 8, by + 3.2, by + 3.6, hexc("#795548"))
			for _, v in { -5, 0, 5 } do
				part(stands, "BoothMic", Vector3.new(0.2, 1.2, 0.2), at(bu1 + dir * 2.4, by + 4.2, v), DARK)
				part(stands, "BoothMicHead", Vector3.new(0.5, 0.5, 0.5), at(bu1 + dir * 2.4, by + 4.9, v), DARK, { Shape = Enum.PartType.Ball })
			end
			local plate = part(stands, "BoothSign", Vector3.new(0.3, 2.2, 14), at(bu1 - dir * 1.55, by + 12, 0), RED, { Material = M.Metal })
			sign(plate, if dir > 0 then Enum.NormalId.Left else Enum.NormalId.Right, "ANNOUNCER", Vector2.new(420, 66), WHITE)
			-- PA horns on the roof, pointing at the arena.
			for _, v in { -7, 7 } do
				local hc = at(bu1 - dir * 0.5, by + 12.6, v) * CFrame.Angles(0, if dir > 0 then math.pi / 2 else -math.pi / 2, 0)
				part(stands, "Horn", Vector3.new(1.6, 1.2, 2.6), hc * CFrame.new(0, 0, -1.3), GALV, { Material = M.Metal })
				part(stands, "HornMouth", Vector3.new(2.4, 1.8, 0.4), hc * CFrame.new(0, 0, -2.6), GALV, { Material = M.Metal })
			end
		end
	end
	buildStand(S.STANDS.west, true)
	buildStand(S.STANDS.east, false)

	-- ── The floodlights: lattice towers at the four corners, their heads turned at the arena ───
	local lights = Instance.new("Model")
	lights.Name = "Floodlights"
	lights.Parent = m
	for _, l in S.LIGHTS do
		local u, v = l[1], l[2]
		local H = 64
		local yaw = math.atan2(-u, -v) -- face the arena's middle
		local base = at(u, 0, v, yaw)
		part(lights, "TowerFoot", Vector3.new(7, 1.4, 7), base * CFrame.new(0, 0.7, 0), CONCRETE, { Material = M.Concrete })
		-- Four legs leaning in, cross braces between them every few studs.
		local bot, topw = 2.6, 1.1
		local legs = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
		local function legAt(k: { number }, h: number): Vector3
			local w = bot + (topw - bot) * h / H
			return (base * CFrame.new(k[1] * w, h + 1.4, k[2] * w)).Position
		end
		for _, k in legs do
			beam(lights, "TowerLeg", legAt(k, 0), legAt(k, H), 0.55, GALV, { Material = M.Metal, CastShadow = true })
		end
		for h = 0, H - 6, 6 do
			for i = 1, 4 do
				local a, b = legs[i], legs[i % 4 + 1]
				beam(lights, "TowerBrace", legAt(a, h), legAt(b, h + 6), 0.22, GALV, { Material = M.Metal })
				beam(lights, "TowerRing", legAt(a, h + 6), legAt(b, h + 6), 0.25, GALV, { Material = M.Metal })
			end
		end
		-- A ladder up one side and the head frame: 3 rows of 4 lamps facing in.
		part(lights, "Ladder", Vector3.new(1.2, H, 0.2), base * CFrame.new(0, H / 2 + 1.4, bot + 0.3), GALV, { Material = M.Metal })
		local head = base * CFrame.new(0, H + 5, -1) * CFrame.Angles(math.rad(-18), 0, 0)
		part(lights, "HeadFrame", Vector3.new(12, 8, 0.8), head, DARK, { Material = M.Metal, CastShadow = true })
		part(lights, "HeadWalk", Vector3.new(13, 0.4, 3), base * CFrame.new(0, H + 0.6, 0), GALV, { Material = M.DiamondPlate })
		for r = 0, 2 do
			for c = 0, 3 do
				local lc = head * CFrame.new(-4.5 + c * 3, -2.5 + r * 2.5, -0.7)
				part(lights, "LampHood", Vector3.new(2.6, 2.1, 1.1), lc * CFrame.new(0, 0, 0.1), STEEL, { Material = M.Metal })
				part(lights, "Lamp", Vector3.new(2.1, 1.6, 0.2), lc * CFrame.new(0, 0, -0.5), hexc("#fffbe6"), { Material = M.Neon, CanCollide = false })
			end
		end
	end
	-- Bunting: strings of little flags from each floodlight to the stands' corners.
	do
		local cols = { RED, YELLOW, hexc("#1e88e5"), WHITE, hexc("#43a047") }
		local function bunting(a: Vector3, b: Vector3, sag: number)
			local n = math.floor((b - a).Magnitude / 3.2)
			for i = 0, n do
				local f = i / n
				local p = a:Lerp(b, f) - Vector3.new(0, sag * 4 * f * (1 - f), 0)
				if i < n then
					local q = a:Lerp(b, (i + 1) / n) - Vector3.new(0, sag * 4 * ((i + 1) / n) * (1 - (i + 1) / n), 0)
					beam(lights, "BuntingLine", p, q, 0.08, DARK, { CanCollide = false, CanQuery = false })
				end
				local look = (b - a).Unit
				local cf = CFrame.lookAt(p, p + look) * CFrame.new(0, -0.9, 0)
				wedge(lights, "Bunting", Vector3.new(0.05, 1.6, 1.4), cf * CFrame.Angles(math.pi, 0, 0), cols[i % #cols + 1], { CanCollide = false, CanQuery = false })
			end
		end
		local west, east = S.STANDS.west, S.STANDS.east
		local wTop = west.tiers * S.RISE + 21
		local eTop = east.tiers * S.RISE + 13
		for _, l in S.LIGHTS do
			local u, v = l[1], l[2]
			local from = W(u * 0.98, 40, v * 0.98)
			local st = if u < 0 then west else east
			local corner = W(st.u0 + (st.u1 - st.u0) * 0.5, if u < 0 then wTop else eTop, if v < 0 then st.v0 else st.v1)
			bunting(from, corner, 4)
		end
	end

	-- ── The big screen and the start lights at the far end ─────────────────────────────────────
	local screen = Instance.new("Model")
	screen.Name = "BigScreen"
	screen.Parent = m
	do
		local su, sv = S.SCREEN.u, S.SCREEN.v
		local Hs = 18 -- the screen's bottom over the ground
		local SW, SH = 44, 22
		for _, k in { -1, 1 } do
			part(screen, "ScreenLeg", Vector3.new(2.4, Hs + SH, 2.4), at(su + k * (SW / 2 - 4), (Hs + SH) / 2, sv - 2), STEEL, { Material = M.Metal, CastShadow = true })
			part(screen, "ScreenFoot", Vector3.new(5, 1.2, 5), at(su + k * (SW / 2 - 4), 0.6, sv - 2), CONCRETE, { Material = M.Concrete })
			beam(screen, "ScreenBrace", W(su + k * (SW / 2 - 4), 2, sv - 9), W(su + k * (SW / 2 - 4), Hs, sv - 2.5), 0.9, STEEL, { Material = M.Metal })
		end
		part(screen, "ScreenBox", Vector3.new(SW + 2.4, SH + 2.4, 2.6), at(su, Hs + SH / 2, sv - 1.2), DARK, { Material = M.Metal, CastShadow = true })
		local face = part(screen, "Screen", Vector3.new(SW, SH, 0.3), at(su, Hs + SH / 2, sv + 0.2), hexc("#0b0f1a"), { Material = M.SmoothPlastic, CanCollide = false })
		face:SetAttribute("DerbyScreen", true)
		local top = part(screen, "ScreenTop", Vector3.new(SW + 3, 3.6, 2.8), at(su, Hs + SH + 3, sv - 1.2), RED, { Material = M.Metal })
		sign(top, Enum.NormalId.Back, "SCRAPYARD BOWL", Vector2.new(900, 72), WHITE)
		-- Speaker stacks either side.
		for _, k in { -1, 1 } do
			for r = 0, 2 do
				local cf = at(su + k * (SW / 2 + 5), Hs + 3 + r * 5.6, sv)
				part(screen, "Speaker", Vector3.new(5, 5.6, 4), cf, DARK, { Material = M.Metal })
				-- (Hung off the screen's box on a bracket.)
				part(screen, "SpeakerArm", Vector3.new(1.6, 0.8, 1.2), at(su + k * (SW / 2 + 1.85), Hs + 3 + r * 5.6 + 1.6, sv - 0.4), STEEL, { Material = M.Metal })
				cyl(screen, "Cone", 0.2, 3.4, cf * CFrame.new(0, 0, 2.05) * CFrame.Angles(0, math.pi / 2, 0), hexc("#3d4249"), { CanCollide = false })
			end
		end
		-- The start lights on their own post, to the screen's left: red, red, green (client/Derby).
		local lu = su - SW / 2 - 14
		part(screen, "LightPost", Vector3.new(1.4, 20, 1.4), at(lu, 10, sv), STEEL, { Material = M.Metal })
		part(screen, "LightBox", Vector3.new(4, 11, 2), at(lu, 24.5, sv), DARK, { Material = M.Metal })
		part(screen, "LightVisor", Vector3.new(4.4, 0.3, 1.6), at(lu, 30.2, sv + 0.9), DARK, { Material = M.Metal })
		for k, nm in { "Red1", "Red2", "Green" } do
			local col = if nm == "Green" then hexc("#34e36a") else hexc("#ff3b30")
			local b = cyl(screen, nm, 0.4, 2.6, at(lu, 28 - (k - 1) * 3.3, sv + 1.05) * CFrame.Angles(0, math.pi / 2, 0), col:Lerp(DARK, 0.7), { Material = M.SmoothPlastic, CanCollide = false })
			b:SetAttribute("On", col:ToHex())
			b:SetAttribute("Off", col:Lerp(DARK, 0.7):ToHex())
		end
	end

	-- ── The pits: paving, two corrugated sheds, the arch over the join pad ─────────────────────
	local pits = Instance.new("Model")
	pits.Name = "Pits"
	pits.Parent = m
	local PT = S.PITS
	slab(pits, "PitPaving", PT.u0, PT.u1, PT.v0, PT.v1, -T, 0, CONCRETE, { Material = M.Concrete })
	-- Oil stains and painted bays.
	for _, s in { { -60, 170, 6 }, { 58, 182, 5 }, { -20, 214, 4 }, { 92, 222, 5 } } do
		local st = cyl(pits, "Stain", 0.04, s[3], at(s[1], 0.03, s[2]) * CFrame.Angles(0, 0, math.pi / 2), hexc("#6d6a63"), { CanCollide = false, CanQuery = false, Transparency = 0.4 })
		st.Size = Vector3.new(0.04, s[3], s[3] * 1.4)
	end
	-- The join pad: glowing, chequered edges, arrows pointing at the gate.
	do
		local Pd = S.PAD
		local pad = slab(pits, "JoinPad", -Pd.half, Pd.half, Pd.v0, Pd.v1, 0, 0.08, hexc("#ffb300"), { Material = M.Neon, Transparency = 0.55, CanCollide = false, CanQuery = false }) :: BasePart
		pad:SetAttribute("DerbyPad", true)
		for k = 0, 12 do
			local u0 = -Pd.half + k * (Pd.half * 2 / 13)
			slab(pits, "PadCheck", u0, u0 + Pd.half * 2 / 13, Pd.v1, Pd.v1 + 1.6, 0, 0.1, if k % 2 == 0 then DARK else WHITE, { CanCollide = false, CanQuery = false })
			slab(pits, "PadCheck", u0, u0 + Pd.half * 2 / 13, Pd.v0 - 1.6, Pd.v0, 0, 0.1, if k % 2 == 0 then WHITE else DARK, { CanCollide = false, CanQuery = false })
		end
		for _, v in { 150, 162 } do
			for _, side in { -1, 1 } do
				local arm = part(pits, "PadArrow", Vector3.new(0.6, 0.06, 6), at(side * 2, 0.1, v, side * math.rad(40)), WHITE, { CanCollide = false, CanQuery = false })
				_ = arm
			end
		end
	end
	-- The DERBY ENTRY arch over the pad: two lattice posts, a truss, the sign, chequered flags.
	do
		local av = 156
		local half = S.PAD.half + 4
		local H = 22
		for _, side in { -1, 1 } do
			local u = side * half
			part(pits, "ArchFoot", Vector3.new(4, 1, 4), at(u, 0.5, av), CONCRETE, { Material = M.Concrete })
			for _, k in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
				part(pits, "ArchLeg", Vector3.new(0.4, H + 2.4, 0.4), at(u + k[1] * 1.1, (H + 2.4) / 2 + 1, av + k[2] * 1.1), RED, { Material = M.Metal })
			end
			for h = 1, H - 3, 3 do
				beam(pits, "ArchBrace", W(u - 1.1, h, av - 1.1), W(u + 1.1, h + 3, av - 1.1), 0.18, RED, { Material = M.Metal })
				beam(pits, "ArchBrace", W(u - 1.1, h, av + 1.1), W(u + 1.1, h + 3, av + 1.1), 0.18, RED, { Material = M.Metal })
			end
			-- A tyre stack at each foot.
			for k = 0, 3 do
				flatTyre(pits, u + side * 4.4, k * 1.3, av, 3.6)
			end
		end
		for _, dy in { 0, 3 } do
			for _, dv in { -1.1, 1.1 } do
				part(pits, "ArchTruss", Vector3.new(half * 2 + 2.6, 0.4, 0.4), at(0, H + dy, av + dv), RED, { Material = M.Metal })
			end
		end
		local board = part(pits, "ArchSign", Vector3.new(half * 2 - 4, 5.6, 0.6), at(0, H - 2.4, av + 1.6), YELLOW, { Material = M.Metal })
		sign(board, Enum.NormalId.Back, "DERBY ENTRY", Vector2.new(640, 112), DARK)
		local board2 = part(pits, "ArchSign", Vector3.new(half * 2 - 4, 5.6, 0.6), at(0, H - 2.4, av - 1.6), YELLOW, { Material = M.Metal })
		sign(board2, Enum.NormalId.Front, "GOOD LUCK", Vector2.new(640, 112), DARK)
		-- (Lit from in front, or its dark letters were lost on the dark board at night.)
		for b, z in { [board] = 5, [board2] = -5 } do
			local spot = Instance.new("Attachment")
			spot.Name = "SignLight"
			spot.Position = Vector3.new(0, 1, z)
			local l = Instance.new("PointLight")
			l.Color = hexc("#fff1c4")
			l.Range = 16
			l.Brightness = 1.2
			l.Shadows = false
			l.Parent = spot
			spot.Parent = b
		end
		part(pits, "ArchTrim", Vector3.new(half * 2 - 3, 0.5, 1.6), at(0, H + 0.6, av + 1.6), DARK, { Material = M.Metal })
		-- Chequered flags crossed on top.
		for _, side in { -1, 1 } do
			local pole = at(side * 3, H + 5, av) * CFrame.Angles(0, 0, side * math.rad(-25))
			part(pits, "ArchFlagPole", Vector3.new(0.3, 8, 0.3), pole, GALV, { Material = M.Metal })
			for r = 0, 2 do
				for c = 0, 3 do
					part(pits, "ArchFlag", Vector3.new(0.9, 0.9, 0.08), pole * CFrame.new(side * (0.6 + c * 0.9), 3.4 - r * 0.9, 0), if (r + c) % 2 == 0 then DARK else WHITE, { CanCollide = false })
				end
			end
		end
	end
	-- The MOST WRECKS board by the pits (this week's top wreckers, client/Derby writes the rows on
	-- its "WreckRows" face): a riveted steel board on two I-beam legs, a red header, a crushed hubcap
	-- and two lamp hoods over it, facing the drive in (+v).
	do
		local bu, bv = S.BOARD.u, S.BOARD.v
		local BW, BH, by = 15, 11, 9.5
		for _, side in { -1, 1 } do
			local lu = bu + side * (BW / 2 - 1.2)
			part(pits, "BoardFoot", Vector3.new(2.6, 0.8, 2.6), at(lu, 0.4, bv), CONCRETE, { Material = M.Concrete })
			part(pits, "BoardLeg", Vector3.new(0.9, by + BH / 2, 0.35), at(lu, (by + BH / 2) / 2 + 0.8, bv - 0.2), STEEL, { Material = M.Metal })
			for _, dz in { -0.5, 0.1 } do
				part(pits, "BoardFlange", Vector3.new(1.3, by + BH / 2, 0.14), at(lu, (by + BH / 2) / 2 + 0.8, bv + dz), STEEL, { Material = M.Metal })
			end
			-- A lamp hood over each top corner, bent out on an arm.
			local arm = part(pits, "BoardLampArm", Vector3.new(0.2, 0.2, 2), at(lu, by + BH / 2 + 1.2, bv + 0.9), DARK, { Material = M.Metal })
			_ = arm
			part(pits, "BoardLampHood", Vector3.new(1.4, 0.5, 0.9), at(lu, by + BH / 2 + 1.0, bv + 1.9, 0) * CFrame.Angles(math.rad(-25), 0, 0), DARK, { Material = M.Metal })
			part(pits, "BoardLamp", Vector3.new(1.1, 0.1, 0.6), at(lu, by + BH / 2 + 0.72, bv + 2.0, 0) * CFrame.Angles(math.rad(-25), 0, 0), hexc("#fff1c4"), { Material = M.Neon, CanCollide = false })
		end
		local back = part(pits, "BoardBack", Vector3.new(BW, BH, 0.4), at(bu, by, bv + 0.3), hexc("#2b2f36"), { Material = M.Metal })
		_ = back
		local face = part(pits, "WreckRows", Vector3.new(BW - 1, BH - 3.2, 0.12), at(bu, by - 1.2, bv + 0.56), hexc("#101317"), { Material = M.SmoothPlastic })
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Rows"
		gui.Face = Enum.NormalId.Back
		gui.CanvasSize = Vector2.new(560, 300)
		gui.LightInfluence = 0
		gui.Parent = face
		local header = part(pits, "BoardHeader", Vector3.new(BW - 0.6, 2.4, 0.3), at(bu, by + BH / 2 - 1.5, bv + 0.6), RED, { Material = M.Metal })
		sign(header, Enum.NormalId.Back, "MOST WRECKS THIS WEEK", Vector2.new(620, 100), WHITE, true)
		part(pits, "BoardTrim", Vector3.new(BW + 0.4, 0.5, 1.0), at(bu, by + BH / 2 + 0.1, bv + 0.3), DARK, { Material = M.Metal })
		part(pits, "BoardTrim", Vector3.new(BW + 0.4, 0.5, 1.0), at(bu, by - BH / 2 - 0.1, bv + 0.3), DARK, { Material = M.Metal })
		-- Rivets round the edge.
		for k = 0, 14 do
			local uu = bu - BW / 2 + 0.5 + k * ((BW - 1) / 14)
			for _, yy in { by + BH / 2 - 0.35, by - BH / 2 + 0.35 } do
				part(pits, "BoardRivet", Vector3.new(0.18, 0.18, 0.1), at(uu, yy, bv + 0.55), GALV, { Material = M.Metal, CanCollide = false })
			end
		end
		-- A crushed hubcap bolted on top in the middle, the bowl's badge.
		cyl(pits, "BoardHubcap", 0.3, 2.4, at(bu, by + BH / 2 + 1.5, bv + 0.4) * CFrame.Angles(0, math.rad(90), math.rad(8)), hexc("#c9ced6"), { Material = M.Metal })
		cyl(pits, "BoardHubcapNut", 0.36, 0.7, at(bu, by + BH / 2 + 1.5, bv + 0.42) * CFrame.Angles(0, math.rad(90), math.rad(8)), DARK, { Material = M.Metal })
	end
	-- The two sheds: corrugated walls, open fronts toward the drive, a workbench, tools, tyres.
	local function shed(cu: number, cv: number, dir: number, name: string, colour: Color3)
		-- dir: +1 opens toward +u (the shed on the -u side), -1 toward -u.
		local w, d, h = 40, 34, 16 -- along v, across u, high
		local back = cu - dir * d / 2
		local front = cu + dir * d / 2
		slab(pits, "ShedFloor", back, front, cv - w / 2, cv + w / 2, 0, 0.3, CONCRETE_DARK, { Material = M.Concrete })
		slab(pits, "ShedBack", back, back + dir * 0.8, cv - w / 2, cv + w / 2, 0, h, colour, { Material = M.Metal })
		for _, sv in { -1, 1 } do
			slab(pits, "ShedSide", back, front, cv + sv * w / 2 - 0.4, cv + sv * w / 2 + 0.4, 0, h, colour, { Material = M.Metal })
		end
		-- The pitched roof: two wedges meeting at the ridge (along u).
		local mid = (back + front) / 2
		for _, sv in { -1, 1 } do
			local wc = at(mid, h + 2.2, cv + sv * w / 4) * CFrame.Angles(0, if sv > 0 then math.pi else 0, 0)
			wedge(pits, "ShedRoof", Vector3.new(d + 2, 4.4, w / 2 + 1), wc, GALV, { Material = M.Metal })
		end
		-- The front's header with its name, and the rolled-up door.
		local hdr = slab(pits, "ShedHeader", front - dir * 0.5, front, cv - w / 2, cv + w / 2, h - 3.4, h, colour:Lerp(DARK, 0.25), { Material = M.Metal }) :: BasePart
		sign(hdr, if dir > 0 then Enum.NormalId.Right else Enum.NormalId.Left, name, Vector2.new(720, 64), WHITE, true)
		cyl(pits, "DoorRoll", w - 2, 1.6, at(front - dir * 1.2, h - 4.4, cv) * CFrame.Angles(0, math.pi / 2, 0), GALV, { Material = M.Metal })
		-- Inside: a workbench along the back, a tool board, a hoist, tyres stacked, a rolling jack.
		slab(pits, "Bench", back + dir * 0.8, back + dir * 4, cv - 12, cv + 12, 3.2, 3.8, hexc("#8d6e63"), { Material = M.WoodPlanks })
		slab(pits, "BenchFoot", back + dir * 0.8, back + dir * 4, cv - 12, cv + 12, 0.3, 3.2, hexc("#455a64"), { Material = M.Metal })
		local board = slab(pits, "ToolBoard", back + dir * 0.85, back + dir * 1.05, cv - 10, cv + 10, 5.6, 11.6, hexc("#eceff1")) :: BasePart
		_ = board
		for k = 0, 9 do
			local tv = cv - 9 + k * 2
			part(pits, "Tool", Vector3.new(0.2, 1.6 + (k % 3) * 0.6, 0.3), at(back + dir * 1.15, 8.6, tv), if k % 2 == 0 then RED else STEEL, { Material = M.Metal, CanCollide = false })
		end
		-- A derby car on stands in the shed (a project: hood up, wheel off).
		do
			local cc = at(cu + dir * 3, 2.6, cv, math.pi / 2)
			local blocks = {}
			local solid = part(pits, "ProjectBody", Vector3.new(6, 2.6, 13.4), cc, hexc("#1e88e5"), { Material = M.Metal })
			blocks[1] = part(pits, "ProjectCab", Vector3.new(6.2, 2.4, 6.6), cc * CFrame.new(0, 2.5, -0.6), hexc("#1e88e5"), { Material = M.Metal })
			blocks[2] = part(pits, "ProjectGlass", Vector3.new(6.3, 1.8, 6.4), cc * CFrame.new(0, 2.6, -0.6), DARK, { Material = M.Glass, Transparency = 0.2 })
			blocks[3] = part(pits, "ProjectHood", Vector3.new(6.4, 0.3, 4.8), cc * CFrame.new(0, 3.4, 5.2) * CFrame.Angles(math.rad(-55), 0, 0) * CFrame.new(0, 0, -2.2), hexc("#1565c0"), { Material = M.Metal })
			blocks[4] = part(pits, "ProjectNumber", Vector3.new(6.06, 1.8, 1.8), cc * CFrame.new(0, 0.2, -0.5), WHITE, { CanCollide = false })
			for _, k in { { -1, -1 }, { 1, -1 }, { -1, 1 } } do
				blocks[#blocks + 1] = cyl(pits, "ProjectWheel", 1.6, 4, cc * CFrame.new(k[1] * 3.4, -0.9, k[2] * 4.8), TYRE, { Material = M.Rubber })
			end
			for _, k in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				part(pits, "JackStand", Vector3.new(1, 1.9, 1), cc * CFrame.new(k[1] * 2.1, -1.65, k[2] * 2.6), RED, { Material = M.Metal })
			end
			RealCar.stand(detail, { model = PROJECT_CAR, color = hexc("#1e88e5"), cf = cc * CFrame.new(0, -1.9, 0), scale = 0.9, name = "ProjectCar" }, blocks, { solid })
			flatTyre(pits, cu + dir * 9, 0.3, cv + 7, 4)
		end
		for k = 0, 4 do
			flatTyre(pits, back + dir * 6, 0.3 + k * 1.3, cv + 15)
		end
		for k = 0, 2 do
			flatTyre(pits, back + dir * 10, 0.3 + k * 1.3, cv + 16)
		end
		-- A strip light under the roof.
		part(pits, "ShedLamp", Vector3.new(d - 6, 0.3, 0.8), at(mid, h - 0.8, cv), hexc("#fffbe6"), { Material = M.Neon, CanCollide = false })
		-- Fuel drums and a sign out front.
		drum(pits, front + dir * 3, cv - w / 2 + 2, RED)
		drum(pits, front + dir * 3, cv - w / 2 + 4.6, hexc("#1e88e5"))
		drum(pits, front + dir * 5.4, cv - w / 2 + 3.2, YELLOW, true)
	end
	shed(-84, 176, 1, "CRASH CREW", hexc("#b71c1c"))
	shed(84, 176, -1, "SCRAP CREW", hexc("#455a64"))
	-- Hay bales and tyre stacks along the pits' edge by the barrier.
	for k = 0, 9 do
		local u = -110 + k * 24
		if math.abs(u) < 30 then
			continue
		end
		slab(pits, "HayBale", u - 3, u + 3, 138, 141.6, 0, 3, hexc("#d4b86a"), { Material = M.Grass })
	end

	-- The crew's vehicles in the pits: the tow truck, the ambulance and the water truck.
	local function vehicle(into: Instance, kind: string, u: number, v: number, yaw: number)
		local base = at(u, 0, v, yaw)
		local body = if kind == "tow" then YELLOW elseif kind == "ambulance" then WHITE else hexc("#1565c0")
		local cab = if kind == "water" then WHITE else body
		local L = if kind == "water" then 30 else 26
		local half = 4.4
		local rideY = 1.4
		-- The chassis rails, the wheels (3 axles on the water truck).
		part(into, "Chassis", Vector3.new(half * 1.4, 1, L - 2), base * CFrame.new(0, rideY + 0.9, 0), DARK, { Material = M.Metal })
		local axles = if kind == "water" then { L / 2 - 5, -L / 2 + 8, -L / 2 + 4 } else { L / 2 - 5, -L / 2 + 5 }
		for _, z in axles do
			for _, sx in { -1, 1 } do
				local wc = base * CFrame.new(sx * (half - 0.6), 2.1, z)
				cyl(into, "Wheel", 1.6, 4.2, wc, TYRE, { Material = M.Rubber })
				cyl(into, "Hub", 1.66, 2.2, wc, GALV, { Material = M.Metal, CanCollide = false })
			end
		end
		-- The cab at the front (+Z): body, windscreen, side windows, grille, lamps.
		local cz = L / 2 - 4.5
		part(into, "Cab", Vector3.new(half * 2, 6.2, 8), base * CFrame.new(0, rideY + 4.6, cz), cab, { Material = M.Metal })
		part(into, "CabRoof", Vector3.new(half * 2 - 0.4, 0.4, 7.4), base * CFrame.new(0, rideY + 7.9, cz - 0.2), cab:Lerp(DARK, 0.1), { Material = M.Metal })
		part(into, "Windscreen", Vector3.new(half * 2 - 1, 2.6, 0.2), base * CFrame.new(0, rideY + 5.9, cz + 4.02), DARK, { Material = M.Glass, Transparency = 0.15, CanCollide = false })
		for _, sx in { -1, 1 } do
			part(into, "SideWindow", Vector3.new(0.2, 2.2, 3.4), base * CFrame.new(sx * (half + 0.02), rideY + 6, cz + 1.4), DARK, { Material = M.Glass, Transparency = 0.15, CanCollide = false })
			part(into, "Mirror", Vector3.new(0.3, 1.4, 0.8), base * CFrame.new(sx * (half + 0.9), rideY + 5.4, cz + 3.2), DARK)
			part(into, "MirrorArm", Vector3.new(0.95, 0.2, 0.2), base * CFrame.new(sx * (half + 0.42), rideY + 5.4, cz + 3.2), GALV, { Material = M.Metal })
			part(into, "Headlight", Vector3.new(1.4, 1, 0.2), base * CFrame.new(sx * (half - 1.4), rideY + 2.6, cz + 4.04), hexc("#fff8e1"), { Material = M.Neon, CanCollide = false })
			part(into, "Step", Vector3.new(0.9, 0.3, 2), base * CFrame.new(sx * (half + 0.3), rideY + 1.4, cz + 1), GALV, { Material = M.DiamondPlate })
		end
		part(into, "Grille", Vector3.new(half * 2 - 3.4, 1.8, 0.2), base * CFrame.new(0, rideY + 2.6, cz + 4.04), GALV, { Material = M.Metal, CanCollide = false })
		part(into, "Bumper", Vector3.new(half * 2 + 0.4, 1, 0.8), base * CFrame.new(0, rideY + 1.2, cz + 4.3), GALV, { Material = M.Metal })
		local back = -L / 2
		if kind == "tow" then
			-- The flat bed behind the cab, the red boom and its hook, the light bar.
			part(into, "TowBed", Vector3.new(half * 2, 1.2, L - 9.5), base * CFrame.new(0, rideY + 2.4, (back + cz - 4) / 2), body:Lerp(DARK, 0.15), { Material = M.DiamondPlate })
			local boomBase = base * CFrame.new(0, rideY + 3.4, back + 4)
			part(into, "BoomTurret", Vector3.new(3, 2, 3), boomBase, RED, { Material = M.Metal })
			local boom = boomBase * CFrame.new(0, 1, 0) * CFrame.Angles(math.rad(32), 0, 0)
			part(into, "Boom", Vector3.new(1.6, 1.6, 12), boom * CFrame.new(0, 0, -5.6), RED, { Material = M.Metal })
			part(into, "BoomTip", Vector3.new(1.2, 1.2, 1.2), boom * CFrame.new(0, 0, -11.8), DARK, { Material = M.Metal })
			local tip = (boom * CFrame.new(0, 0, -11.8)).Position
			local hookAt = tip - Vector3.new(0, 4.8, 0)
			beam(into, "Cable", tip, hookAt, 0.15, DARK, { CanCollide = false })
			part(into, "Hook", Vector3.new(0.5, 1.2, 0.9), CFrame.new(hookAt) * CFrame.new(0, -0.5, 0), GALV, { Material = M.Metal, CanCollide = false })
			part(into, "LightBar", Vector3.new(half * 2 - 1.6, 0.5, 1), base * CFrame.new(0, rideY + 8.4, cz - 0.5), ORANGE, { Material = M.Neon, CanCollide = false })
			local door = part(into, "DoorText", Vector3.new(0.1, 1.6, 4.4), base * CFrame.new(half + 0.06, rideY + 3.6, cz - 1), body, { CanCollide = false })
			sign(door, Enum.NormalId.Right, "TOW", Vector2.new(220, 80), DARK)
		elseif kind == "ambulance" then
			-- The box behind the cab: red stripe, back doors, blue lights.
			local bl = L - 8.5
			local bz = back + bl / 2
			part(into, "Box", Vector3.new(half * 2 + 0.6, 8, bl), base * CFrame.new(0, rideY + 5.4, bz), WHITE, { Material = M.SmoothPlastic })
			for _, sx in { -1, 1 } do
				part(into, "Stripe", Vector3.new(0.1, 1.2, bl), base * CFrame.new(sx * (half + 0.36), rideY + 4.2, bz), RED, { CanCollide = false })
				local panel = part(into, "Cross", Vector3.new(0.1, 2.8, 2.8), base * CFrame.new(sx * (half + 0.36), rideY + 6.2, bz), WHITE, { CanCollide = false })
				part(into, "CrossA", Vector3.new(0.06, 2.3, 0.8), panel.CFrame * CFrame.new(sx * 0.08, 0, 0), RED, { CanCollide = false })
				part(into, "CrossB", Vector3.new(0.06, 0.8, 2.3), panel.CFrame * CFrame.new(sx * 0.085, 0, 0), RED, { CanCollide = false })
			end
			for _, sx in { -1, 1 } do
				part(into, "Beacon", Vector3.new(1, 0.7, 1), base * CFrame.new(sx * (half - 0.6), rideY + 9.75, back + bl - 0.8), hexc("#2979ff"), { Material = M.Neon, CanCollide = false })
				part(into, "Beacon", Vector3.new(1, 0.7, 1), base * CFrame.new(sx * (half - 0.6), rideY + 9.75, back + 0.8), RED, { Material = M.Neon, CanCollide = false })
			end
			part(into, "BackDoorLine", Vector3.new(0.12, 6.6, 0.1), base * CFrame.new(0, rideY + 5.2, back - 0.02), hexc("#9e9e9e"), { CanCollide = false })
			part(into, "LightBar", Vector3.new(half * 2 - 1.6, 0.5, 1), base * CFrame.new(0, rideY + 8.4, cz - 0.5), hexc("#2979ff"), { Material = M.Neon, CanCollide = false })
			local tag = part(into, "BoxSign", Vector3.new(0.1, 1.6, 9), base * CFrame.new(half + 0.37, rideY + 8.4, bz), WHITE, { CanCollide = false })
			sign(tag, Enum.NormalId.Right, "AMBULANCE", Vector2.new(440, 72), RED)
		else
			-- The water tank: a long cylinder in its cradle, the spray bar at the back.
			local tl = L - 10
			local tz = back + 1 + tl / 2
			cyl(into, "Tank", tl, 7.6, base * CFrame.new(0, rideY + 6, tz) * CFrame.Angles(0, math.pi / 2, 0), body, { Material = M.Metal })
			for k = 0, 3 do
				cyl(into, "TankBand", 0.4, 7.8, base * CFrame.new(0, rideY + 6, back + 2 + k * (tl - 2) / 3) * CFrame.Angles(0, math.pi / 2, 0), GALV, { Material = M.Metal, CanCollide = false })
			end
			part(into, "SprayBar", Vector3.new(half * 2 + 1, 0.5, 0.5), base * CFrame.new(0, rideY + 2.2, back - 0.6), GALV, { Material = M.Metal })
			for _, sx in { -1, 1 } do
				part(into, "SprayArm", Vector3.new(0.4, 0.4, 2.4), base * CFrame.new(sx * 2.4, rideY + 2.4, back + 0.4), GALV, { Material = M.Metal })
			end
			for k = -3, 3 do
				part(into, "Nozzle", Vector3.new(0.3, 0.5, 0.3), base * CFrame.new(k * 1.3, rideY + 1.8, back - 0.6), DARK, { CanCollide = false })
			end
			part(into, "Ladder", Vector3.new(1, 6, 0.2), base * CFrame.new(half - 1.6, rideY + 5.6, back + 0.9), GALV, { Material = M.Metal })
			local tag = part(into, "TankSign", Vector3.new(0.1, 1.6, 10), base * CFrame.new(3.85, rideY + 6, tz), body, { CanCollide = false })
			sign(tag, Enum.NormalId.Right, "WATER", Vector2.new(400, 64), WHITE)
		end
	end
	for _, t in S.TRUCKS do
		vehicle(pits, t.kind, t.u, t.v, t.yaw)
	end

	-- ── The drive, the car park, the pylon and the lamps ───────────────────────────────────────
	local park = Instance.new("Model")
	park.Name = "CarPark"
	park.Parent = m
	local K = S.PARK
	local kerbV = S.ROAD_KERB - S.CZ
	slab(park, "Drive", -S.DRIVE, S.DRIVE, K.v1, kerbV + 0.2, -T, 0, ASPHALT, { Material = M.Asphalt })
	slab(park, "ParkAsphalt", K.u0, K.u1, K.v0 - 12, K.v1, -T, 0, ASPHALT, { Material = M.Asphalt })
	for _, side in { -1, 1 } do
		slab(park, "DriveKerb", side * S.DRIVE, side * (S.DRIVE + 1.4), K.v1, kerbV, 0, 0.4, CONCRETE, { Material = M.Concrete })
	end
	-- The middle line down the drive and the bays' lines.
	for v = K.v0, kerbV - 8, 10 do
		slab(park, "DriveLine", -0.3, 0.3, v, v + 5, 0, 0.06, YELLOW, { CanCollide = false, CanQuery = false })
	end
	for _, au in { -78, 78 } do
		for _, side in { -1, 1 } do
			local outer = au + side * 29
			for v0 = K.v0 + 6, K.v1 - 6, 11 do
				slab(park, "BayLine", au + side * 11, outer, v0 - 0.2, v0 + 0.2, 0, 0.06, WHITE, { CanCollide = false, CanQuery = false })
			end
			-- A kerb and a bed at the bays' ends.
			slab(park, "ParkKerb", outer, outer + side * 1.2, K.v0, K.v1 - 4, 0, 0.5, CONCRETE, { Material = M.Concrete })
		end
	end
	-- Lamp posts along the drive.
	for v = K.v0 + 20, kerbV - 20, 46 do
		for _, side in { -1, 1 } do
			local u = side * (S.DRIVE + 3)
			part(park, "LampPost", Vector3.new(0.8, 18, 0.8), at(u, 9, v), DARK, { Material = M.Metal })
			part(park, "LampArm", Vector3.new(4.4, 0.5, 0.6), at(u - side * 2, 18, v), DARK, { Material = M.Metal })
			part(park, "LampHead", Vector3.new(2.4, 0.8, 1.6), at(u - side * 4, 17.8, v), DARK, { Material = M.Metal })
			part(park, "LampGlow", Vector3.new(1.8, 0.2, 1.1), at(u - side * 4, 17.3, v), hexc("#fff1c4"), { Material = M.Neon, CanCollide = false })
		end
	end
	-- The pylon by the drive in: a tall sign on two legs, a crushed car on top.
	do
		local pu, pv = 30, 436
		for _, k in { -1, 1 } do
			-- (Out past the boards' ends, so neither face has a leg across its words.)
			part(park, "PylonLeg", Vector3.new(1.6, 30, 1.6), at(pu + k * 10.9, 15, pv), STEEL, { Material = M.Metal })
		end
		part(park, "PylonFoot", Vector3.new(25, 1.4, 5), at(pu, 0.7, pv), CONCRETE, { Material = M.Concrete })
		local face = part(park, "PylonBoard", Vector3.new(20, 10, 1.2), at(pu, 23, pv), RED, { Material = M.Metal })
		sign(face, Enum.NormalId.Back, "SCRAPYARD\nBOWL", Vector2.new(620, 300), WHITE, true)
		local face2 = part(park, "PylonBoard", Vector3.new(20, 10, 1.2), at(pu, 23, pv - 0.01), RED, { Material = M.Metal })
		_ = face2
		sign(face2, Enum.NormalId.Front, "SCRAPYARD\nBOWL", Vector2.new(620, 300), WHITE, true)
		local sub = part(park, "PylonSub", Vector3.new(20, 4, 1.0), at(pu, 15.8, pv), YELLOW, { Material = M.Metal })
		sign(sub, Enum.NormalId.Back, "DEMOLITION DERBY", Vector2.new(620, 124), DARK)
		sign(sub, Enum.NormalId.Front, "DEMOLITION DERBY", Vector2.new(620, 124), DARK)
		part(park, "PylonTrim", Vector3.new(24.2, 0.6, 1.8), at(pu, 28.2, pv), DARK, { Material = M.Metal })
		-- Brackets bolting each board's ends to the legs.
		for _, k in { -1, 1 } do
			for _, y in { 19.5, 26.5, 15.8 } do
				part(park, "PylonBracket", Vector3.new(1.4, 0.5, 0.5), at(pu + k * 10.4, y, pv), GALV, { Material = M.Metal })
			end
		end
		-- The crushed car on top (flattened, tilted).
		local cc = at(pu, 30.4, pv) * CFrame.Angles(0, 0.2, math.rad(-6))
		local blocks = {}
		blocks[1] = part(park, "PylonCar", Vector3.new(14, 2.6, 6.4), cc, hexc("#2e7d32"), { Material = M.Metal })
		blocks[2] = part(park, "PylonCarTop", Vector3.new(7, 1.2, 5.6), cc * CFrame.new(-0.5, 1.7, 0), hexc("#2e7d32"), { Material = M.Metal })
		blocks[3] = part(park, "PylonCarGlass", Vector3.new(7.1, 0.7, 5.7), cc * CFrame.new(-0.5, 1.8, 0), DARK, { Material = M.Glass })
		for _, k in { -4.6, 4.6 } do
			blocks[#blocks + 1] = cyl(park, "PylonWheel", 1.2, 3, cc * CFrame.new(k, -1.2, 3) * CFrame.Angles(0, math.pi / 2, 0), TYRE, { Material = M.Rubber })
		end
		RealCar.stand(detail, { model = "stallion", color = hexc("#2e7d32"), cf = cc * CFrame.new(0, -1.3, 0) * CFrame.Angles(0, math.pi / 2, 0), scale = 1.05, flat = 0.72, name = "PylonCar" }, blocks)
	end

	-- ── PITSTOP DOGS food truck and its picnic tables (dressing) ───────────────────────────────
	do
		local F = S.FOOD
		slab(detail, "FoodPaving", F.u - 20, F.u + 26, F.v - 34, F.v + 34, -T, 0, hexc("#c9b48e"), { Material = M.Pavement })
		local base = at(F.u, 0, F.v)
		local BODY, TRIM = hexc("#d32f2f"), hexc("#ffeb3b")
		part(detail, "TruckBody", Vector3.new(9, 9, 24), base * CFrame.new(0, 6, 0), BODY, { Material = M.Metal })
		part(detail, "TruckCab", Vector3.new(9, 6.4, 6), base * CFrame.new(0, 4.6, 15), BODY, { Material = M.Metal })
		part(detail, "TruckGlass", Vector3.new(8, 2.6, 0.2), base * CFrame.new(0, 6.4, 18.02), DARK, { Material = M.Glass, CanCollide = false })
		part(detail, "TruckStripe", Vector3.new(9.06, 1.2, 24.06), base * CFrame.new(0, 3.2, 0), TRIM, { CanCollide = false })
		for _, z in { -8, 8, 15 } do
			for _, sx in { -1, 1 } do
				cyl(detail, "TruckWheel", 1.4, 3.6, base * CFrame.new(sx * 4, 1.8, z), TYRE, { Material = M.Rubber })
			end
		end
		-- The hatch on its -u side, the counter, the awning and the menu.
		part(detail, "Hatch", Vector3.new(0.2, 4, 12), base * CFrame.new(-4.52, 7, 0), hexc("#263238"), { CanCollide = false })
		part(detail, "Counter", Vector3.new(2, 0.4, 12.6), base * CFrame.new(-5.4, 5, 0), GALV, { Material = M.Metal })
		local aw = base * CFrame.new(-7.2, 9.5, 0) * CFrame.Angles(0, 0, math.rad(-18))
		for k = 0, 5 do
			part(detail, "Awning", Vector3.new(6, 0.2, 2.2), aw * CFrame.new(0, 0, -5.5 + k * 2.2), if k % 2 == 0 then TRIM else WHITE, { Material = M.Fabric, CanCollide = false })
		end
		local menu = part(detail, "Menu", Vector3.new(0.2, 3, 4.6), base * CFrame.new(-4.56, 7.4, -8.6), hexc("#212121"), { CanCollide = false })
		sign(menu, Enum.NormalId.Left, "HOT\nDOGS", Vector2.new(260, 170), TRIM)
		part(detail, "MenuFrame", Vector3.new(0.2, 3.3, 4.9), base * CFrame.new(-4.48, 7.4, -8.6), TRIM, { CanCollide = false })
		local nameBoard = part(detail, "TruckName", Vector3.new(0.2, 2.6, 20), base * CFrame.new(-4.56, 11.8, 0), BODY, { CanCollide = false })
		sign(nameBoard, Enum.NormalId.Left, "PITSTOP DOGS", Vector2.new(800, 104), TRIM, true)
		-- The big hot dog on the roof.
		cyl(detail, "Bun", 11, 3.4, base * CFrame.new(0, 12.2, 0) * CFrame.Angles(0, math.pi / 2, 0), hexc("#e0a85a"), { CanCollide = false })
		cyl(detail, "Sausage", 13, 2.2, base * CFrame.new(0, 13.6, 0) * CFrame.Angles(0, math.pi / 2, 0), hexc("#b5462b"), { CanCollide = false })
		for k = -2, 2 do
			part(detail, "Mustard", Vector3.new(1.2, 0.2, 0.5), base * CFrame.new(0, 14.75, k * 2.2) * CFrame.Angles(0, (k % 2) * 0.5 - 0.25, 0), YELLOW, { CanCollide = false })
		end
		for _, t in S.picnic() do
			local tc = at(t[1], 0, t[2])
			part(detail, "TableTop", Vector3.new(5, 0.4, 9), tc * CFrame.new(0, 3.2, 0), hexc("#8d6e63"), { Material = M.WoodPlanks })
			for _, sx in { -1, 1 } do
				part(detail, "TableSeat", Vector3.new(1.6, 0.3, 9), tc * CFrame.new(sx * 4.2, 1.9, 0), hexc("#8d6e63"), { Material = M.WoodPlanks })
				for _, sz in { -3.6, 3.6 } do
					part(detail, "SeatLeg", Vector3.new(0.35, 1.75, 0.35), tc * CFrame.new(sx * 4.2, 0.875, sz), hexc("#5d4037"))
				end
				part(detail, "TableLeg", Vector3.new(0.4, 3, 0.4), tc * CFrame.new(sx * 1.6, 1.5, 3.6), hexc("#5d4037"))
				part(detail, "TableLeg", Vector3.new(0.4, 3, 0.4), tc * CFrame.new(sx * 1.6, 1.5, -3.6), hexc("#5d4037"))
			end
			-- A parasol.
			part(detail, "Parasol", Vector3.new(0.3, 7, 0.3), tc * CFrame.new(0, 4, 0), WHITE)
			cyl(detail, "ParasolTop", 0.6, 9, tc * CFrame.new(0, 7.6, 0) * CFrame.Angles(0, 0, math.pi / 2), RED, { Material = M.Fabric, CanCollide = false })
		end
	end

	-- ── The scrapyard (dressing): chain fence, crushed-car stacks, magnet crane, crusher ───────
	local yard = Instance.new("Model")
	yard.Name = "Scrapyard"
	yard.Parent = detail
	local YD = S.YARD
	slab(yard, "YardDirt", YD.u0, YD.u1, YD.v0, YD.v1, -T, 0.05, hexc("#7a6650"), { Material = M.Ground })
	-- The chain fence round it, a gate on the arena's side.
	do
		local function fence(u0: number, v0: number, u1: number, v1: number)
			local du, dv = u1 - u0, v1 - v0
			local len = math.sqrt(du * du + dv * dv)
			local n = math.max(1, math.floor(len / 10))
			for i = 0, n do
				local f = i / n
				part(yard, "YardPost", Vector3.new(0.45, 11, 0.45), at(u0 + du * f, 5.5, v0 + dv * f), GALV, { Material = M.Metal })
			end
			part(yard, "YardMesh", Vector3.new(0.12, 10, len), at((u0 + u1) / 2, 5.4, (v0 + v1) / 2, math.atan2(du, dv)), hexc("#b0bec5"), { Material = M.ForceField, Transparency = 0.5, CanCollide = true })
			part(yard, "YardRail", Vector3.new(0.3, 0.3, len), at((u0 + u1) / 2, 10.6, (v0 + v1) / 2, math.atan2(du, dv)), GALV, { Material = M.Metal })
		end
		fence(YD.u0, YD.v0, YD.u1, YD.v0)
		fence(YD.u0, YD.v0, YD.u0, YD.v1)
		fence(YD.u1, YD.v0, YD.u1, YD.v1)
		fence(YD.u0, YD.v1, -60, YD.v1)
		fence(60, YD.v1, YD.u1, YD.v1)
		-- The gateway's sign.
		for _, k in { -1, 1 } do
			part(yard, "GatePillar", Vector3.new(2, 14, 2), at(k * 61, 7, YD.v1), RUST, { Material = M.CorrodedMetal })
		end
		-- A beam across the pillars' tops, the sign hung under it.
		part(yard, "GateBeam", Vector3.new(124, 1, 1), at(0, 14.5, YD.v1), RUST, { Material = M.CorrodedMetal })
		local sb = part(yard, "YardSign", Vector3.new(30, 4, 0.5), at(0, 12, YD.v1 - 0.6), RUST_DARK, { Material = M.CorrodedMetal })
		_ = sb
	end
	-- Crushed-car stacks: flattened car blocks, each a body, a darker window band and wheel stubs.
	local carCols = { hexc("#c62828"), hexc("#1565c0"), hexc("#2e7d32"), hexc("#f9a825"), hexc("#6d4c41"), hexc("#546e7a"), hexc("#ad1457"), hexc("#00838f"), hexc("#ef6c00"), hexc("#eceff1") }
	-- (Each stack's top one a real car pressed flat; the ones under it are bales by now.)
	local function crushed(cf: CFrame, k: number, top: boolean)
		local paint = carCols[k % #carCols + 1]
		local col = paint:Lerp(RUST, 0.25 + (k % 3) * 0.1)
		local solid = part(yard, "Crushed", Vector3.new(7.2, 2.4, 15), cf, col, { Material = M.CorrodedMetal })
		local blocks = {
			part(yard, "CrushedGlass", Vector3.new(7.26, 0.7, 6), cf * CFrame.new(0, 0.6, -0.8), hexc("#30383f"), { CanCollide = false }),
			part(yard, "CrushedRust", Vector3.new(7.28, 0.6, 3.8), cf * CFrame.new(0, -0.7, 4.4), RUST_DARK, { Material = M.CorrodedMetal, CanCollide = false }),
		}
		for _, z in { -5, 5 } do
			table.insert(blocks, part(yard, "CrushedWheel", Vector3.new(7.3, 1.2, 2.2), cf * CFrame.new(0, -0.75, z), TYRE, { Material = M.Rubber, CanCollide = false }))
		end
		if top then
			RealCar.stand(detail, { model = WRECKS[k % #WRECKS + 1], color = paint, cf = cf * CFrame.new(0, -1.3, 0), scale = 1, rust = RUST, wheels = false, flat = 0.5, name = "CrushedCar" }, blocks, { solid })
		end
	end
	do
		local seed = 313
		local function rnd(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local spots = { { -120, -300 }, { -96, -300 }, { -120, -268 }, { 104, -300 }, { 126, -300 }, { 126, -262 }, { -126, -222 }, { 20, -306 }, { 44, -306 } }
		local k = 0
		for _, s in spots do
			local h = 3 + math.floor(rnd() * 4)
			for lvl = 0, h - 1 do
				k += 1
				local cf = at(s[1] + (rnd() - 0.5) * 1.4, 1.25 + lvl * 2.45, s[2] + (rnd() - 0.5) * 1.6, (rnd() - 0.5) * 0.25 + (if lvl % 2 == 0 then 0 else math.pi))
				crushed(cf, k, lvl == h - 1)
			end
		end
		-- Loose wrecks lying about, uncrushed but stripped: bodies on their roofs, a few on their side.
		for i = 1, 6 do
			local u = -90 + i * 28 + (rnd() - 0.5) * 10
			local v = -240 + (rnd() - 0.5) * 30
			local cf = at(u, 2.2, v, rnd() * math.pi) * CFrame.Angles(0, 0, if i % 3 == 0 then math.pi / 2 else math.pi)
			local paint = carCols[(i * 3) % #carCols + 1]
			local col = paint:Lerp(RUST, 0.35)
			local solid = part(yard, "Wreck", Vector3.new(6, 3, 13), cf, col, { Material = M.CorrodedMetal })
			local blocks = {}
			blocks[1] = part(yard, "WreckCab", Vector3.new(6.2, 2.4, 6.6), cf * CFrame.new(0, 2.6, -0.6), col, { Material = M.CorrodedMetal })
			blocks[2] = part(yard, "WreckGlass", Vector3.new(6.3, 1.6, 6.4), cf * CFrame.new(0, 2.6, -0.6), hexc("#2b3238"), { CanCollide = false })
			-- (On its roof its wheels are in the air; on its side it lies on its doors.)
			local lie = if i % 3 == 0 then cf * CFrame.new(-2, 0, 0) else cf * CFrame.new(0, -2.6, 0)
			RealCar.stand(detail, { model = WRECKS[i % #WRECKS + 1], color = paint, cf = lie, scale = 0.9, rust = RUST, wheels = i % 2 == 0, name = "WreckedCar" }, blocks, { solid })
		end
	end
	-- Tyre piles.
	for _, tp in { { -40, -300 }, { 80, -272 }, { -60, -206 } } do
		for r = 0, 3 do
			local n = 6 - r
			for i = 0, n - 1 do
				local ang = i / n * math.pi * 2
				local rad = (4 - r) * 1.1
				cyl(yard, "PileTyre", 1.3, 3.4, at(tp[1] + math.cos(ang) * rad, 0.7 + r * 1.2, tp[2] + math.sin(ang) * rad) * CFrame.Angles(ang, 0, math.pi / 2 - 0.35), TYRE, { Material = M.Rubber })
			end
		end
	end
	-- The magnet crane: tracked base, cab, a lattice boom out over the stacks, the magnet holding a car.
	do
		local cu, cv = -60, -262
		local base = at(cu, 0, cv, math.rad(35))
		for _, sx in { -1, 1 } do
			part(yard, "Track", Vector3.new(3, 3, 16), base * CFrame.new(sx * 5, 1.5, 0), DARK, { Material = M.Metal })
			for z = -6, 6, 3 do
				cyl(yard, "TrackWheel", 3.06, 2.4, base * CFrame.new(sx * 5, 1.4, z), STEEL, { Material = M.Metal, CanCollide = false })
			end
		end
		part(yard, "Turntable", Vector3.new(10, 1.4, 10), base * CFrame.new(0, 3.7, 0), DARK, { Material = M.Metal })
		part(yard, "CraneBody", Vector3.new(10, 5, 12), base * CFrame.new(0, 6.9, -1.5), YELLOW, { Material = M.Metal })
		part(yard, "CraneCab", Vector3.new(4.4, 5.4, 5), base * CFrame.new(-2.6, 11.6, 2.6), YELLOW, { Material = M.Metal })
		part(yard, "CraneGlass", Vector3.new(4.5, 3.2, 5.1), base * CFrame.new(-2.6, 12.2, 2.6), DARK, { Material = M.Glass, Transparency = 0.2, CanCollide = false })
		part(yard, "Counterweight", Vector3.new(10.4, 4, 3), base * CFrame.new(0, 7.4, -9), DARK, { Material = M.Metal })
		local boomFoot = base * CFrame.new(2, 8.6, 4)
		local boomDir = CFrame.Angles(math.rad(42), 0, 0)
		local BL = 40
		local b0 = boomFoot * boomDir
		for _, k in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local a = (b0 * CFrame.new(k[1] * 1.2, k[2] * 1.2, 0)).Position
			local b = (b0 * CFrame.new(k[1] * 0.6, k[2] * 0.6, BL)).Position
			beam(yard, "BoomChord", a, b, 0.4, YELLOW, { Material = M.Metal })
		end
		for z = 0, BL - 4, 4 do
			local w0 = 1.2 - 0.6 * z / BL
			local w1 = 1.2 - 0.6 * (z + 4) / BL
			beam(yard, "BoomLace", (b0 * CFrame.new(-w0, w0, z)).Position, (b0 * CFrame.new(w1, w1, z + 4)).Position, 0.18, YELLOW, { Material = M.Metal })
			beam(yard, "BoomLace", (b0 * CFrame.new(-w0, -w0, z)).Position, (b0 * CFrame.new(w1, -w1, z + 4)).Position, 0.18, YELLOW, { Material = M.Metal })
		end
		local tip = (b0 * CFrame.new(0, 0, BL)).Position
		local mag = Vector3.new(tip.X, Y + 14, tip.Z)
		beam(yard, "MagnetCable", tip, mag + Vector3.new(0, 1, 0), 0.25, DARK, { CanCollide = false })
		cyl(yard, "Magnet", 1.4, 7, CFrame.new(mag) * CFrame.Angles(0, 0, math.pi / 2), DARK, { Material = M.Metal })
		cyl(yard, "MagnetRim", 0.4, 7.4, CFrame.new(mag - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), YELLOW, { Material = M.Metal })
		-- The car it's lifting.
		local held = CFrame.new(mag - Vector3.new(0, 2.8, 0)) * CFrame.Angles(math.rad(8), 0.6, math.rad(-5))
		local blocks = {}
		blocks[1] = part(yard, "HeldCar", Vector3.new(7, 2.6, 15), held, hexc("#00838f"):Lerp(RUST, 0.3), { Material = M.CorrodedMetal })
		blocks[2] = part(yard, "HeldCab", Vector3.new(6.2, 2.2, 6.4), held * CFrame.new(0, 2.3, -0.6), hexc("#00838f"):Lerp(RUST, 0.3), { Material = M.CorrodedMetal })
		blocks[3] = part(yard, "HeldGlass", Vector3.new(6.3, 1.5, 6.2), held * CFrame.new(0, 2.3, -0.6), hexc("#2b3238"), { CanCollide = false })
		for _, k in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			blocks[#blocks + 1] = cyl(yard, "HeldWheel", 1.2, 3.2, held * CFrame.new(k[1] * 3.2, -1.4, k[2] * 4.8), TYRE, { Material = M.Rubber, CanCollide = false })
		end
		RealCar.stand(detail, { model = "salon", color = hexc("#00838f"), cf = held * CFrame.new(0, -1.7, 0), scale = 0.9, rust = RUST, name = "HeldCar" }, blocks)
	end
	-- The car crusher: a heavy frame with a top plate coming down on a car.
	do
		local cu, cv = 70, -226
		local base = at(cu, 0, cv, math.rad(-10))
		part(yard, "CrusherBed", Vector3.new(12, 2.4, 22), base * CFrame.new(0, 1.2, 0), DARK, { Material = M.Metal })
		for _, k in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			part(yard, "CrusherPillar", Vector3.new(1.8, 18, 1.8), base * CFrame.new(k[1] * 6.6, 9, k[2] * 10), YELLOW, { Material = M.Metal })
		end
		part(yard, "CrusherHead", Vector3.new(15, 2.4, 23), base * CFrame.new(0, 18.6, 0), YELLOW, { Material = M.Metal })
		part(yard, "CrusherPlate", Vector3.new(11, 1.6, 20), base * CFrame.new(0, 8.4, 0), STEEL, { Material = M.DiamondPlate })
		for _, z in { -6, 6 } do
			cyl(yard, "Ram", 9.4, 1.6, base * CFrame.new(0, 13.4, z) * CFrame.Angles(0, 0, math.pi / 2), GALV, { Material = M.Metal })
		end
		-- Hazard stripes along the head's front.
		for k = 0, 7 do
			part(yard, "Hazard", Vector3.new(1.8, 2.42, 0.1), base * CFrame.new(-6.3 + k * 1.8, 18.6, 11.52) * CFrame.Angles(0, 0, math.rad(35)), if k % 2 == 0 then DARK else YELLOW, { CanCollide = false })
		end
		-- The half-crushed car under the plate.
		local cc = base * CFrame.new(0, 3.6, 0)
		local solid = part(yard, "CrushCar", Vector3.new(7, 2.4, 15), cc, hexc("#c62828"):Lerp(RUST, 0.2), { Material = M.CorrodedMetal })
		local cab = part(yard, "CrushCab", Vector3.new(6.4, 1.2, 6.6), cc * CFrame.new(0, 1.8, -0.6), hexc("#c62828"):Lerp(RUST, 0.2), { Material = M.CorrodedMetal })
		RealCar.stand(detail, { model = "cruiser", color = hexc("#c62828"), cf = cc * CFrame.new(0, -1.2, 0), scale = 1, rust = RUST, flat = 0.8, name = "CrusherCar" }, { cab }, { solid })
		part(yard, "ControlBox", Vector3.new(2.6, 4, 1.6), base * CFrame.new(9.4, 2, 6), hexc("#455a64"), { Material = M.Metal })
		part(yard, "ControlButton", Vector3.new(0.6, 0.6, 0.2), base * CFrame.new(9.4, 3, 6.82), RED, { Material = M.Neon, CanCollide = false })
	end
	-- The scrap office: a shack by the gateway.
	do
		local su, sv = 106, -200
		slab(yard, "OfficeFloor", su - 9, su + 9, sv - 6, sv + 6, 0, 0.8, hexc("#8d6e63"), { Material = M.WoodPlanks })
		slab(yard, "Office", su - 9, su + 9, sv - 6, sv + 6, 0.8, 9, hexc("#a1887f"), { Material = M.Metal })
		slab(yard, "OfficeRoof", su - 10, su + 10, sv - 7, sv + 7, 9, 9.6, RUST, { Material = M.Metal })
		slab(yard, "OfficeDoor", su - 2, su + 2, sv + 6, sv + 6.2, 0.8, 7.4, hexc("#5d4037"))
		slab(yard, "OfficeWindow", su + 4, su + 8, sv + 6, sv + 6.15, 3.4, 6.4, GLASS, { Material = M.Glass, Transparency = 0.3 })
		local plate = slab(yard, "OfficeSign", su - 7, su + 7, sv + 6.2, sv + 6.4, 9.8, 12, YELLOW) :: BasePart
		sign(plate, Enum.NormalId.Back, "SCRAP OFFICE", Vector2.new(500, 80), DARK)
	end
	-- Fill the scrapyard gateway sign now the plate exists.
	do
		local sb = yard:FindFirstChild("YardSign") :: BasePart?
		if sb then
			sign(sb, Enum.NormalId.Back, "SCRAPYARD", Vector2.new(600, 80), YELLOW, true)
		end
	end

	return m
end

return Derby
