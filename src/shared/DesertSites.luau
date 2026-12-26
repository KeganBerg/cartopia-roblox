--!strict
-- The Sundown Badlands' places out on the open desert (desert step 2b; shared/Desert has the ground,
-- shared/DesertTown Cactus Junction): the Hoodoo Road's bridge over the Coyote gorge, the old
-- railway from the Lucky Strike Mine across the Coyote Trestle (a rusty steam train stuck on it),
-- and on the far side of the gorge the rest (see Sites.spots).
--
-- Spots as client/Farmland draws them (FarmProps' shape: pieces in a frame at x, y, z turned yaw,
-- +z along the yaw, each piece's y its middle).

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Landscape = shared("Landscape")
local Kit = shared("IslandKit")
local RoadLook = shared("RoadLook")

local Sites = {}

type Piece = { [string]: any }
type Spot = { [string]: any }

local HALF_PI = math.pi / 2
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod
local R2 = math.sqrt(0.5)

-- The ground's top at world (x, z), as the server writes it (the world's inside its edge).
local function ground(x: number, z: number): number
	if math.max(math.abs(x), math.abs(z)) > Landscape.REACH then
		return Desert.sample(x, z).h
	end
	return Landscape.sample(x, z).h
end
Sites.ground = ground

local function at(u: number, v: number): (number, number)
	return Desert.toWorld(u, v)
end

-- A world-space line of points { x, z } every `step` studs along a Catmull-Rom curve through the
-- (u, v) control points (the first and last only steer it).
local function curve(ctrl: { { number } }, step: number): { { number } }
	local pts: { { number } } = {}
	for i = 2, #ctrl - 2 do
		local p0, p1, p2, p3 = ctrl[i - 1], ctrl[i], ctrl[i + 1], ctrl[i + 2]
		local seg = math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
		local n = math.max(1, math.ceil(seg / step))
		for k = 0, (if i == #ctrl - 2 then n else n - 1) do
			local t = k / n
			local t2, t3 = t * t, t * t * t
			local function cr(a: number, b: number, c: number, d: number): number
				return 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
			end
			local u, v = cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2])
			local x, z = at(u, v)
			table.insert(pts, { x, z })
		end
	end
	return pts
end

-- ---- The Hoodoo Road's bridge over the Coyote gorge ---------------------------------------------

-- Where the Hoodoo Road crosses the gorge: its point there and its way ({ x, z, dx, dz }).
local function crossing(): { number }
	local road = Landscape.DESERT_ROADS.hoodoo
	local best, bi = math.huge, 1
	for i, p in road do
		local u, v = Desert.frame(p[1], p[2])
		local d = Desert.alongLine(Desert.COYOTE, u, v)
		if d < best then
			best, bi = d, i
		end
	end
	local a, b = road[math.max(1, bi - 2)], road[math.min(#road, bi + 2)]
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = math.sqrt(dx * dx + dz * dz)
	return { road[bi][1], road[bi][2], dx / l, dz / l }
end
local BRIDGE = crossing()
Sites.BRIDGE = { x = BRIDGE[1], z = BRIDGE[2], dx = BRIDGE[3], dz = BRIDGE[4] }
-- Its deck: this long (the gorge's top width and its abutments), the road's width and kerbs.
Sites.BRIDGE_LEN = 2 * (Desert.GORGE_FLOOR + Desert.GORGE_WALL) + 30
Sites.BRIDGE_TOP = 5 + 0.2 -- the deck's top (the desert's roads' top, a hair over)
local DECK_W = Landscape.ROAD_HALF * 2 + 4

local RUST = "#9c4127"
local RUST_DARK = "#6e2c1a"
local CONCRETE = "#c9bfae"

local function bridgePieces(): { Piece }
	local out: { Piece } = {}
	local L, W, T = Sites.BRIDGE_LEN, DECK_W, Sites.BRIDGE_TOP - 5 -- (local y: the spot stands on the road's top)
	-- The deck: the one asphalt look, kerbs and a walkway edge each side.
	box(out, "BridgeDeck", "Block", 0, T - 1, 0, W - 3, 2, L, RoadLook.HEX, RoadLook.MATERIAL, { lod = "both", solid = true, road = true })
	for _, sx in { -1, 1 } do
		box(out, "BridgeKerb", "Block", sx * (W / 2 - 0.75), T - 0.6, 0, 1.5, 2.8, L, CONCRETE, "Concrete", { lod = "both", solid = true })
		-- The deck girders under it, rust-red steel, on their bearings at the abutments.
		box(out, "BridgeGirder", "Block", sx * (W / 2 - 5), T - 4.5, 0, 1.4, 5, L - 4, RUST_DARK, "Metal", { lod = "both" })
		box(out, "BridgeFlange", "Block", sx * (W / 2 - 5), T - 7.1, 0, 3, 0.4, L - 4, RUST_DARK, "Metal", { lod = "near" })
	end
	for z = -L / 2 + 14, L / 2 - 14, 8 do
		box(out, "BridgeFloorBeam", "Block", 0, T - 3.6, z, W - 10, 1.2, 1, RUST_DARK, "Metal", { lod = "near" })
	end
	-- The through truss each side: top chord, posts, diagonals, the portals' slanted end posts.
	local H = 13
	local panels = 8
	local half = L / 2 - 4
	local pw = 2 * half / panels
	for _, sx in { -1, 1 } do
		local x = sx * (W / 2 + 0.2)
		box(out, "TrussChord", "Block", x, T + H, 0, 1.4, 1.4, 2 * half - 2 * pw + 1.4, RUST, "Metal", { lod = "both" })
		box(out, "TrussBottom", "Block", x, T + 0.9, 0, 1.2, 1.4, 2 * half, RUST, "Metal", { lod = "both" })
		for k = 1, panels - 1 do
			local z = -half + k * pw
			box(out, "TrussPost", "Block", x, T + H / 2 + 0.9, z, 1, H - 1.2, 1, RUST, "Metal", { lod = "both" })
		end
		for _, e in { -1, 1 } do
			span(out, "TrussEndPost", "Block", { x, T + 0.9, e * half }, { x, T + H, e * (half - pw) }, 1.4, 1.4, RUST, "Metal", { lod = "both" })
		end
		for k = 1, panels - 2 do
			local z0, z1 = -half + k * pw, -half + (k + 1) * pw
			-- (Pratt: the diagonals lean in toward the middle.)
			if z1 <= 0 then
				span(out, "TrussDiagonal", "Block", { x, T + H, z0 }, { x, T + 1.5, z1 }, 0.7, 0.7, RUST, "Metal", { lod = "near" })
			else
				span(out, "TrussDiagonal", "Block", { x, T + 1.5, z0 }, { x, T + H, z1 }, 0.7, 0.7, RUST, "Metal", { lod = "near" })
			end
		end
		-- Rivet plates where the posts meet the chords.
		for k = 1, panels - 1 do
			box(out, "TrussGusset", "Block", x - sx * 0.75, T + H - 0.6, -half + k * pw, 0.15, 1.8, 2.2, RUST_DARK, "Metal", { lod = "fine" })
		end
		-- A guard rail along the kerb inside the truss.
		box(out, "BridgeRail", "Block", sx * (W / 2 - 1.2), T + 2.2, 0, 0.4, 0.6, L - 2, "#b9b2a6", "Metal", { lod = "near" })
		for z = -L / 2 + 4, L / 2 - 4, 8 do
			box(out, "RailPost", "Block", sx * (W / 2 - 1.2), T + 1.35, z, 0.35, 1.1, 0.35, "#b9b2a6", "Metal", { lod = "fine" })
		end
	end
	-- Lateral struts across the top, and the portals' bracing with their names.
	for k = 1, panels - 1 do
		local z = -half + k * pw
		box(out, "TrussStrut", "Block", 0, T + H, z, W + 1.8, 0.9, 0.9, RUST, "Metal", { lod = "both" })
	end
	for k = 1, panels - 2 do
		local z0, z1 = -half + k * pw, -half + (k + 1) * pw
		span(out, "TrussBrace", "Block", { -W / 2, T + H + 0.2, z0 }, { W / 2, T + H + 0.2, z1 }, 0.4, 0.4, RUST_DARK, "Metal", { lod = "fine" })
	end
	for _, e in { -1, 1 } do
		local z = e * (half - pw)
		local p = box(out, "BridgeName", "Block", 0, T + H - 2.6, z - e * 0.7, 18, 2.6, 0.3, "#2b1d14", "Wood", { lod = "near", text = "COYOTE GORGE", tc = "#f3d27a", font = "LuckiestGuy" })
		if e > 0 then
			p.ry = math.pi -- (its words face the drivers coming from this end)
		end
		box(out, "BridgeNameBar", "Block", 0, T + H - 1.05, z - e * 0.7, W + 0.4, 0.5, 0.5, RUST_DARK, "Metal", { lod = "near" })
		-- The abutment: a concrete block in the gorge's lip, wing walls out along its edge.
		box(out, "Abutment", "Block", 0, T - 6.1, e * (L / 2 - 5.9), W + 2, 12, 12, CONCRETE, "Concrete", { lod = "both", solid = true })
		for _, sx in { -1, 1 } do
			box(out, "WingWall", "Block", sx * (W / 2 + 1.5), T - 2, e * (L / 2 - 3), 3, 5, 18, CONCRETE, "Concrete", { lod = "near", solid = true })
		end
	end
	return out
end

-- ---- The old railway --------------------------------------------------------------------------

-- From the Lucky Strike Mine's yard, round across the Coyote Trestle, east past the salt flats into
-- the far cliffs. (u, v) control points (the first and last only steer).
Sites.RAIL_WAY = {
	{ 1466, 11405 }, { 1452, 11401 }, { 1437, 11397 }, { 1400, 11387 }, { 1340, 11372 }, { 1140, 11350 }, { 800, 11290 }, { 440, 11170 }, { 300, 11070 },
	{ 300, 10985 }, { 310, 10900 }, { 100, 10875 }, { -300, 10860 }, { -700, 10880 }, { -1200, 10820 },
	{ -1600, 10765 }, { -1700, 10752 },
}
local RAIL_STEP = 10
Sites.RAIL = curve(Sites.RAIL_WAY, RAIL_STEP)
local GAUGE = 5 -- between the rails' middles
local RAIL_UP = 1.2 -- the rails' tops over the ground (ballast, ties)
-- The trestle: where the line crosses the gorge (point indexes in Sites.RAIL), its top.
local TRESTLE_TOP = Desert.FLOOR_Y + RAIL_UP
do
	local lo, hi = nil, nil
	for i, p in Sites.RAIL do
		local u, v = Desert.frame(p[1], p[2])
		local d, depth = Desert.gorge(u, v)
		if depth > 4 and d < Desert.GORGE_FLOOR + Desert.GORGE_WALL + 10 then
			lo = lo or i
			hi = i
		end
	end
	Sites.TRESTLE = { from = (lo :: number) - 1, to = (hi :: number) + 1 }
end

-- The rails' top at point i (the ground's, or the trestle's level over the gorge).
local function railTop(i: number): number
	local T = Sites.TRESTLE
	if i >= T.from and i <= T.to then
		return TRESTLE_TOP
	end
	local p = Sites.RAIL[i]
	-- (Flush with a road, or the rally's dirt track, where it crosses one: a level crossing.)
	local d = Landscape.road(p[1], p[2])
	local u, v = Desert.frame(p[1], p[2])
	local td = Desert.track(u, v) + Landscape.SHOULDER - Desert.TRACK_HALF
	return ground(p[1], p[2]) + 0.25 + (RAIL_UP - 0.25) * math.clamp((math.min(d, td) - Landscape.SHOULDER - 2) / 24, 0, 1)
end
-- Whether point i is on a road or the rally's track (a level crossing: no ballast or ties showing,
-- planks instead).
local function onRoad(i: number): boolean
	local p = Sites.RAIL[i]
	if Landscape.road(p[1], p[2]) < Landscape.SHOULDER + 2 then
		return true
	end
	local u, v = Desert.frame(p[1], p[2])
	return Desert.track(u, v) < Desert.TRACK_HALF + 4
end
Sites.railTop = railTop

local RUN = 10 -- points per spot along the line
local function railSpots(out: { Spot })
	local pts = Sites.RAIL
	local T = Sites.TRESTLE
	local i0 = 1
	while i0 < #pts do
		local i1 = math.min(i0 + RUN, #pts)
		local a, b = pts[i0], pts[i1]
		local ox, oz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local oy = math.min(railTop(i0), railTop(i1)) - RAIL_UP
		local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local from, to = i0, i1
		table.insert(out, { x = ox, y = oy + SINK, z = oz, yaw = yaw, kind = "rail", make = function()
			local list: { Piece } = {}
			local function loc(x: number, z: number): (number, number)
				local wx, wz = x - ox, z - oz
				return wx * cy - wz * sy, wx * sy + wz * cy
			end
			for k = from, to - 1 do
				local p, q = pts[k], pts[k + 1]
				local dx, dz = q[1] - p[1], q[2] - p[2]
				local len = math.sqrt(dx * dx + dz * dz)
				local nx, nz = dz / len, -dx / len
				local ty0, ty1 = railTop(k) - oy, railTop(k + 1) - oy
				local on = k >= T.from and k < T.to
				-- The rails: steel, one piece a stretch each, pitched with the ground.
				for _, s in { -1, 1 } do
					local a0x, a0z = loc(p[1] + nx * s * GAUGE / 2, p[2] + nz * s * GAUGE / 2)
					local a1x, a1z = loc(q[1] + nx * s * GAUGE / 2, q[2] + nz * s * GAUGE / 2)
					span(list, "Rail", "Block", { a0x, ty0 - 0.3, a0z }, { a1x, ty1 - 0.3, a1z }, 0.45, 0.6, "#6d5f55", "Metal", { lod = "both" })
				end
				local crossing = onRoad(k) or onRoad(k + 1)
				-- The ties: weathered timber every 2.5 studs (off the trestle, on a bed of ballast).
				for t = 0, if crossing then -1 else 3 do
					local f = (t + 0.5) / 4
					local cx, cz = loc(p[1] + dx * f, p[2] + dz * f)
					local y = ty0 + (ty1 - ty0) * f
					local tie = box(list, "RailTie", "Block", cx, y - 0.85, cz, GAUGE + 3, 0.5, 1.1, if (k + t) % 5 == 0 then "#5a4632" else "#6b543d", "Wood", { lod = if t % 2 == 0 then "near" else "fine" })
					tie.ry = math.atan2(dx, dz) - yaw
				end
				if crossing then
					-- The level crossing's planks between and beside the rails, flush with the road.
					local y = (ty0 + ty1) / 2
					-- (Three strips: between the rails and outside each, the rails' heads just proud.)
					local ux, uz = dz / len, -dx / len
					for _, off in { { 0, GAUGE - 1 }, { -(GAUGE / 2 + 1.25), 1.5 }, { GAUGE / 2 + 1.25, 1.5 } } do
						local px, pz = loc((p[1] + q[1]) / 2 + ux * off[1], (p[2] + q[2]) / 2 + uz * off[1])
						local plank = box(list, "CrossingPlank", "Block", px, y - 0.36, pz, off[2], 0.6, len + 0.2, "#7a6650", "WoodPlanks", { lod = "near" })
						plank.ry = math.atan2(dx, dz) - yaw
					end
				elseif not on then
					local cx, cz = loc((p[1] + q[1]) / 2, (p[2] + q[2]) / 2)
					local y = (ty0 + ty1) / 2
					local bed = box(list, "Ballast", "Block", cx, y - 1.45, cz, GAUGE + 5, 0.9, len + 0.2, "#8b7b6a", "Slate", { lod = "both" })
					bed.ry = math.atan2(dx, dz) - yaw
					bed.rx = -math.atan2(ty1 - ty0, len)
				end
			end
			return list
		end })
		i0 = i1
	end
end

-- The Coyote Trestle: timber bents down to the gorge's floor every 10 studs (each four battered
-- posts, a cap, cross bracing in storeys), stringers along under the ties, a walkway with a rail.
local function trestlePieces(): { Piece }
	local out: { Piece } = {}
	local T = Sites.TRESTLE
	local a, b = Sites.RAIL[T.from], Sites.RAIL[T.to]
	local L = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	local mx, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
	local dx, dz = (b[1] - a[1]) / L, (b[2] - a[2]) / L
	local top = TRESTLE_TOP - RAIL_UP -- (local y 0: the spot stands at the desert floor's level)
	local WOOD, WOOD_DARK = "#6f5640", "#54402e"
	-- Stringers and a deck of planks under the ties, the walkway and its handrail one side.
	for _, s in { -1.6, 1.6 } do
		box(out, "TrestleStringer", "Block", s, top + 0.1, 0, 1.2, 1.4, L + 4, WOOD_DARK, "Wood", { lod = "both" })
	end
	box(out, "TrestleWalk", "Block", 5.2, top + 0.55, 0, 3, 0.3, L + 2, WOOD, "WoodPlanks", { lod = "near", solid = true })
	for z = -L / 2, L / 2, 6 do
		box(out, "TrestleRailPost", "Block", 6.6, top + 2.1, z, 0.3, 3, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
	end
	box(out, "TrestleHandrail", "Block", 6.6, top + 3.6, 0, 0.3, 0.3, L, WOOD, "Wood", { lod = "near" })
	local n = math.floor(L / 10)
	for k = 0, n do
		local z = -L / 2 + k * L / n
		local nx, nz = dz, -dx -- (across the line)
		local function footAt(xo: number): number
			local wx, wz = mx + dx * z + nx * xo, mz + dz * z + nz * xo
			return ground(wx, wz) - Desert.FLOOR_Y - 1.2
		end
		local foot = footAt(0)
		local hgt = top - 0.6 - foot
		if hgt < 1 then
			continue
		end
		-- The cap across the posts' heads.
		box(out, "TrestleCap", "Block", 0, top - 1.1, z, 11, 1, 1.4, WOOD_DARK, "Wood", { lod = "both" })
		-- Four posts: the inner pair plumb, the outer pair battered out toward their feet, each down
		-- to the ground under it (the gorge's wall slopes under the bents near its lips), a concrete
		-- footing under each.
		for _, xo in { -1.4, 1.4, -4.4, 4.4 } do
			local outer = math.abs(xo) > 2
			local fx = if outer then xo + math.sign(xo) * hgt * 0.12 else xo
			local f = footAt(fx)
			if top - 1.6 - f < 0.5 then
				continue
			end
			span(out, "TrestlePost", "Block", { xo, top - 1.6, z }, { fx, f, z }, 1.1, 1.1, WOOD, "Wood", { lod = "both" })
			box(out, "TrestleFooting", "Block", fx, f - 0.1, z, 2.4, 1.4, 2.4, "#a89c8a", "Concrete", { lod = "near" })
		end
		-- Cross bracing in storeys of 12 studs, a sill at each storey.
		local y = top - 1.6
		local storey = 0
		while y - 12 > foot - 0.5 do
			local y1 = y - 12
			local w0, w1 = 4.4 + (top - 1.6 - y) * 0.12, 4.4 + (top - 1.6 - y1) * 0.12
			span(out, "TrestleBrace", "Block", { -w0, y, z + 0.7 }, { w1, y1, z + 0.7 }, 0.5, 0.7, WOOD_DARK, "Wood", { lod = if storey % 2 == 0 then "near" else "fine" })
			span(out, "TrestleBrace", "Block", { w0, y, z - 0.7 }, { -w1, y1, z - 0.7 }, 0.5, 0.7, WOOD_DARK, "Wood", { lod = if storey % 2 == 0 then "near" else "fine" })
			box(out, "TrestleSill", "Block", 0, y1, z, w1 * 2 + 1.2, 0.8, 1.2, WOOD_DARK, "Wood", { lod = "near" })
			y = y1
			storey += 1
		end
	end
	return out
end

-- The stuck train on the trestle: a rusty old steam engine, its tender and two boxcars, the engine
-- halfway over the gorge.
local IRON, IRON_DARK, BRASS = "#3b3532", "#2a2523", "#b08d3c"
local function locomotive(out: { Piece }, z0: number, y0: number)
	-- (z0: the engine's back, y0: the rails' top; it faces +z.)
	local R = 3.2
	local by = y0 + 3.8 + R -- the boiler's middle
	-- Frame and running board.
	box(out, "LocoFrame", "Block", 0, y0 + 2.6, z0 + 13, 5.6, 1.2, 26, IRON_DARK, "Metal", { lod = "both", solid = true })
	for _, s in { -1, 1 } do
		box(out, "LocoRunBoard", "Block", s * 3.6, y0 + 3.9, z0 + 15, 1.6, 0.25, 18, IRON, "DiamondPlate", { lod = "near" })
	end
	-- The boiler, its bands, the smokebox and its door, the stack, the domes, the headlamp, the bell.
	box(out, "LocoBoiler", "Cylinder", 0, by, z0 + 16, 18, R * 2, R * 2, "#4a3b33", "Metal", { lod = "both", ry = HALF_PI })
	for k = 0, 3 do
		box(out, "LocoBand", "Cylinder", 0, by, z0 + 9 + k * 4.4, 0.35, R * 2 + 0.15, R * 2 + 0.15, BRASS, "Metal", { lod = "fine", ry = HALF_PI })
	end
	box(out, "LocoSmokebox", "Cylinder", 0, by, z0 + 26.2, 2.6, R * 2 + 0.3, R * 2 + 0.3, IRON_DARK, "Metal", { lod = "both", ry = HALF_PI })
	box(out, "LocoSmokeDoor", "Cylinder", 0, by, z0 + 27.6, 0.3, R * 1.6, R * 1.6, "#24201e", "Metal", { lod = "near", ry = HALF_PI })
	post(out, "LocoStack", 0, by + R - 0.2, z0 + 25.4, 3.4, 1.6, IRON_DARK, "Metal", { lod = "both" })
	post(out, "LocoStackTop", 0, by + R + 3, z0 + 25.4, 1, 2.6, IRON_DARK, "Metal", { lod = "near" })
	post(out, "LocoDome", 0, by + R - 0.4, z0 + 18, 1.8, 2.2, BRASS, "Metal", { lod = "near" })
	post(out, "LocoDome", 0, by + R - 0.4, z0 + 12.5, 1.6, 2, "#4a3b33", "Metal", { lod = "near" })
	post(out, "LocoBell", 0, by + R - 0.2, z0 + 21.5, 1.2, 1, BRASS, "Metal", { lod = "fine" })
	box(out, "LocoLamp", "Block", 0, by + R + 0.6, z0 + 27, 1.6, 1.6, 1.6, "#2b2523", "Metal", { lod = "near" })
	box(out, "LocoLampGlass", "Cylinder", 0, by + R + 0.6, z0 + 27.85, 0.15, 1.1, 1.1, "#ffe7a8", "Neon", { lod = "fine", ry = HALF_PI })
	-- The cowcatcher: slats in a wedge at the front.
	for k = -2, 2 do
		span(out, "LocoPilot", "Block", { k * 1.1, y0 + 2.2, z0 + 27.4 }, { k * 0.5, y0 + 0.3, z0 + 29.6 }, 0.35, 0.35, RUST, "Metal", { lod = "near" })
	end
	box(out, "LocoBeam", "Block", 0, y0 + 2.3, z0 + 27, 5.8, 0.8, 0.8, "#7a2018", "Metal", { lod = "near" })
	-- The cab, its roof, windows.
	box(out, "LocoCab", "Block", 0, y0 + 7.2, z0 + 3.6, 7.2, 8, 7, "#5a2a1f", "Metal", { lod = "both", solid = true })
	box(out, "LocoCabRoof", "Block", 0, y0 + 11.5, z0 + 3.6, 8.2, 0.6, 8.4, IRON_DARK, "Metal", { lod = "both" })
	for _, s in { -1, 1 } do
		box(out, "LocoCabWindow", "Block", s * 3.62, y0 + 8.4, z0 + 4, 0.05, 2.2, 2.6, "#1d1a19", "Glass", { lod = "near" })
	end
	-- The drivers: three big wheels each side with their rods, a pair of small leading wheels.
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			local wz = z0 + 7 + k * 5
			box(out, "LocoWheel", "Cylinder", s * 2.7, y0 + 2.2, wz, 0.6, 4.4, 4.4, "#2b2523", "Metal", { lod = "both" })
			box(out, "LocoHub", "Cylinder", s * 3.05, y0 + 2.2, wz, 0.25, 1.2, 1.2, "#8c2a1e", "Metal", { lod = "fine" })
		end
		box(out, "LocoRod", "Block", s * 3.3, y0 + 2.2, z0 + 12, 0.3, 0.5, 11, "#9a9088", "Metal", { lod = "near" })
		box(out, "LocoCylinder", "Cylinder", s * 3, y0 + 3, z0 + 22.5, 3.4, 1.8, 1.8, IRON_DARK, "Metal", { lod = "near", ry = HALF_PI })
		box(out, "LocoPony", "Cylinder", s * 2.6, y0 + 1.2, z0 + 24.5, 0.5, 2.4, 2.4, "#2b2523", "Metal", { lod = "near" })
	end
end

local function tender(out: { Piece }, z0: number, y0: number)
	box(out, "TenderFrame", "Block", 0, y0 + 2.4, z0 + 6, 6, 1, 12, IRON_DARK, "Metal", { lod = "both", solid = true })
	box(out, "TenderTank", "Block", 0, y0 + 5.8, z0 + 6, 7, 5.8, 11.6, "#4a2a20", "Metal", { lod = "both", solid = true })
	box(out, "TenderCoal", "Block", 0, y0 + 9.0, z0 + 7.5, 6.2, 0.6, 7, "#1b1918", "Slate", { lod = "near" })
	box(out, "TenderLip", "Block", 0, y0 + 8.9, z0 + 6, 7.2, 0.4, 11.8, IRON_DARK, "Metal", { lod = "near" })
	for _, s in { -1, 1 } do
		for _, wz in { z0 + 2.5, z0 + 4.8, z0 + 7.2, z0 + 9.5 } do
			box(out, "TenderWheel", "Cylinder", s * 2.6, y0 + 1.3, wz, 0.5, 2.6, 2.6, "#2b2523", "Metal", { lod = "near" })
		end
		box(out, "TenderTruck", "Block", s * 2.9, y0 + 1.6, z0 + 6, 0.4, 1, 9, IRON, "Metal", { lod = "near" })
	end
end

local function boxcar(out: { Piece }, z0: number, y0: number, paint: string, word: string?)
	box(out, "BoxcarFrame", "Block", 0, y0 + 2.4, z0 + 9, 6.4, 1, 18, IRON_DARK, "Metal", { lod = "both", solid = true })
	box(out, "BoxcarBody", "Block", 0, y0 + 6.6, z0 + 9, 7.4, 7.4, 17.4, paint, "WoodPlanks", { lod = "both", solid = true })
	box(out, "BoxcarRoof", "Block", 0, y0 + 10.5, z0 + 9, 7.8, 0.5, 18, "#4b3b33", "CorrugatedPlate", { lod = "both" })
	box(out, "BoxcarWalk", "Block", 0, y0 + 10.9, z0 + 9, 1.6, 0.3, 17.6, "#5a4632", "WoodPlanks", { lod = "fine" })
	for _, s in { -1, 1 } do
		-- The sliding door on its track, half open on one side, the car's name.
		box(out, "BoxcarDoor", "Block", s * 3.75, y0 + 6.2, z0 + 9 + (if s > 0 then 2.5 else 0), 0.2, 6.4, 5, "#6b3a2a", "WoodPlanks", { lod = "near" })
		box(out, "BoxcarTrack", "Block", s * 3.85, y0 + 9.6, z0 + 9, 0.2, 0.3, 12, IRON, "Metal", { lod = "fine" })
		for k = -1, 1, 2 do
			box(out, "BoxcarRib", "Block", s * 3.75, y0 + 6.6, z0 + 9 + k * 6.5, 0.15, 7.4, 0.4, "#3b2a22", "Metal", { lod = "fine" })
		end
		if word then
			-- (Facing out, over the rib behind it.)
			local p = box(out, "BoxcarName", "Block", s * 3.86, y0 + 8.6, z0 + 3.4, 0.1, 1.4, 5.6, paint, "SmoothPlastic", { lod = "near", text = word, tc = "#efe3c4", font = "LuckiestGuy", noFrame = true })
			p.ry = -s * HALF_PI
		end
		for _, wz in { z0 + 2.6, z0 + 4.9, z0 + 13.1, z0 + 15.4 } do
			box(out, "BoxcarWheel", "Cylinder", s * 2.6, y0 + 1.3, wz, 0.5, 2.6, 2.6, "#2b2523", "Metal", { lod = "near" })
		end
	end
	box(out, "BoxcarCoupler", "Block", 0, y0 + 2.4, z0 - 0.6, 0.8, 0.8, 1.4, IRON, "Metal", { lod = "fine" })
end

local function trainPieces(): { Piece }
	local out: { Piece } = {}
	local y0 = 0 -- (the spot stands at the rails' top)
	-- From the back: two boxcars, the tender, the engine (its front out over the gorge's far side).
	boxcar(out, -48, y0, "#8a3b2a", "SUNDOWN LINE")
	boxcar(out, -29, y0, "#6e5a3a", "LUCKY STRIKE")
	tender(out, -10.5, y0)
	locomotive(out, 2, y0)
	return out
end

-- A freight on the move for the race venues (client/VenueDress): the engine at the front (facing
-- +z, its front near z 30), its tender, and `cars` boxcars behind, rails'
-- top at y 0. Its length, front to back, comes back with it.
local FREIGHT = { { "#8a3b2a", "SUNDOWN LINE" }, { "#6e5a3a", "LUCKY STRIKE" }, { "#3f5a6e", nil }, { "#7a2f2f", nil }, { "#5a6e3f", "SUNDOWN LINE" } }
function Sites.freight(cars: number): ({ Piece }, number)
	local out: { Piece } = {}
	locomotive(out, 2, 0)
	tender(out, -10.5, 0)
	for k = 1, cars do
		local f = FREIGHT[(k - 1) % #FREIGHT + 1]
		boxcar(out, -10.5 - k * 19, 0, f[1], f[2])
	end
	return out, 32 + 10.5 + cars * 19
end

-- ---- The Lucky Strike Mine ---------------------------------------------------------------------

-- Its yard on a level pad at the railway's end (Desert.PADS.mine), the portal in the hill's face
-- behind: found by walking from the yard toward the hill until the ground climbs.
Sites.MINE = Desert.mineCut() :: { number }

local function minePieces(): { Piece }
	local out: { Piece } = {}
	-- (+z into the hill; local 0 at the foot of its face, on the yard's level. The adit's timber
	-- sets stand out from the face toward the yard, -z, so it reads from the road.)
	local WOOD, WOOD_DARK, WOOD_OLD = "#6f5640", "#4c3a2a", "#8a7256"
	local ROCK = "#9a5a3a"
	-- The black mouth running into the hill.
	-- (Hollow, so the rails and the buffer stop show going in: dark walls, roof and back.)
	box(out, "MineMouth", "Block", 0, 5.6, 16.2, 9.6, 11.2, 0.4, "#0b0908", "SmoothPlastic", { lod = "both" })
	for _, sx in { -1, 1 } do
		box(out, "MineMouthSide", "Block", sx * 4.6, 5.6, 7, 0.4, 11.2, 18, "#120f0d", "SmoothPlastic", { lod = "both" })
	end
	box(out, "MineMouthRoof", "Block", 0, 11, 7, 9.6, 0.4, 18, "#120f0d", "SmoothPlastic", { lod = "both" })
	-- (Its outside skinned in rock: where the hill's ground falls away from it, no black shows.)
	for _, sx in { -1, 1 } do
		box(out, "MineShell", "Block", sx * 5.1, 5.7, 8.3, 0.7, 11.6, 16.6, ROCK, "Slate", { lod = "both" })
	end
	box(out, "MineShell", "Block", 0, 11.6, 8.3, 10.9, 0.9, 16.6, ROCK, "Slate", { lod = "both" })
	box(out, "MineShell", "Block", 0, 5.7, 16.8, 10.9, 11.6, 0.8, ROCK, "Slate", { lod = "both" })
	-- Three timber sets, each two posts, a cap and knee braces; plank lagging over and between.
	for k, z in { -1, -5.5, -10 } do
		local c = if k == 3 then WOOD else WOOD_DARK
		for _, sx in { -1, 1 } do
			box(out, "MinePost", "Block", sx * 5.6, 6, z, 1.6, 12, 1.6, c, "Wood", { lod = "both", solid = true })
			span(out, "MineBrace", "Block", { sx * 5.6, 9.2, z }, { sx * 3.6, 11.9, z }, 0.7, 0.7, c, "Wood", { lod = "near" })
			box(out, "PostFoot", "Block", sx * 5.6, 0.3, z, 2.2, 0.6, 2.2, "#6e665c", "Slate", { lod = "fine" })
		end
		box(out, "MineCap", "Block", 0, 12.8, z, 13.4, 1.6, 1.8, c, "Wood", { lod = "both", solid = true })
	end
	box(out, "MineLagging", "Block", 0, 13.85, -5.5, 13.2, 0.5, 10.4, WOOD_OLD, "WoodPlanks", { lod = "both" })
	for _, sx in { -1, 1 } do
		for k = 0, 3 do
			box(out, "SideLagging", "Block", sx * 6.25, 1.6 + k * 3, -5.5, 0.4, 2.4, 9, if k % 2 == 0 then WOOD_OLD else "#7d654b", "WoodPlanks", { lod = if k % 2 == 0 then "near" else "fine" })
		end
	end
	-- Rocks heaped round the adit where it meets the cliff.
	for k, r in { { -8.6, 2.4, -1, 5 }, { 8.4, 2, -2, 4.4 }, { -9.4, 5.6, 1.4, 4 }, { 9.2, 6, 1.2, 4.6 }, { -7, 1.2, -7, 2.6 }, { 7.4, 1, -9, 2.2 }, { 0, 15.4, 0.6, 4.4 } } do
		box(out, "MineRock", "Ball", r[1], r[2], r[3], r[4], r[4], r[4], if k % 2 == 0 then ROCK else "#8a4f33", "Slate", { lod = if k < 5 then "both" else "near", solid = true })
	end
	-- Its name board over the front set on two short posts, a lantern each side of the mouth, a
	-- string of lamps across it.
	for _, sx in { -1, 1 } do
		post(out, "MineSignPost", sx * 4.4, 13.6, -10.2, 3.4, 0.5, WOOD_DARK, "Wood", { lod = "near" })
		box(out, "MineLanternArm", "Block", sx * 6.6, 10, -10.6, 1.4, 0.3, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
		box(out, "MineLanternCap", "Block", sx * 7.1, 9.6, -10.6, 0.9, 0.25, 0.9, "#2b2b2b", "Metal", { lod = "fine" })
		box(out, "MineLantern", "Block", sx * 7.1, 8.9, -10.6, 0.7, 1.1, 0.7, "#ffcf6e", "Neon", { lod = "near", glow = true })
	end
	box(out, "MineSign", "Block", 0, 16.1, -10.4, 14, 3, 0.4, "#2b1d14", "Wood", { lod = "near", text = "LUCKY STRIKE MINE", tc = "#f3d27a", font = "LuckiestGuy", frameEnds = false })
	rod(out, "LampLine", { -5.2, 11.6, -10.9 }, { 5.2, 11.6, -10.9 }, 0.08, "#2b2b2b", "Metal", { lod = "fine" })
	for k = -1, 1 do
		box(out, "LineLamp", "Ball", k * 3, 11.1, -10.9, 0.6, 0.6, 0.6, "#ffd27a", "Neon", { lod = "fine" })
	end
	-- (The railway itself runs in out of the mouth: Sites.RAIL ends in here.) A buffer stop
	-- deep inside, just seen in the dark.
	box(out, "BufferStop", "Block", 0, 1.6, 15.5, GAUGE + 2, 1.4, 1, "#8a2a1e", "Wood", { lod = "near" })
	-- The ore cart on them, heaped with ore and one gold nugget, and the points lever beside.
	local cz = -15
	box(out, "OreCart", "Block", 0, 3.1, cz, 5, 3, 6, "#5d4a3a", "Metal", { lod = "both", solid = true })
	box(out, "OreCartRim", "Block", 0, 4.7, cz, 5.4, 0.3, 6.4, "#3b2f26", "Metal", { lod = "near" })
	for _, sz in { -1, 1 } do
		box(out, "OreCartBand", "Block", 0, 3.1, cz + sz * 1.6, 5.1, 3.1, 0.3, "#3b2f26", "Metal", { lod = "fine" })
	end
	box(out, "Ore", "Block", 0, 4.6, cz, 4.4, 0.6, 5.4, "#7d6a5a", "Slate", { lod = "near" })
	for k = 0, 5 do
		box(out, "OreLump", "Ball", -1.6 + (k % 3) * 1.6, 5.1, cz - 1.2 + math.floor(k / 3) * 2.4, 1.1, 1.1, 1.1, if k == 4 then "#d8b04a" else "#6e5d50", if k == 4 then "Metal" else "Slate", { lod = "fine" })
	end
	for _, sx in { -1, 1 } do
		for _, wz in { cz - 2, cz + 2 } do
			box(out, "OreCartWheel", "Cylinder", sx * GAUGE / 2, 1.1, wz, 0.4, 1.8, 1.8, "#2b2523", "Metal", { lod = "near" })
		end
	end
	box(out, "LeverBase", "Block", GAUGE / 2 + 3, 0.5, -21, 1.6, 1, 1.6, "#4a4542", "Metal", { lod = "near", solid = true })
	span(out, "Lever", "Block", { GAUGE / 2 + 3, 1, -21 }, { GAUGE / 2 + 3.8, 4.4, -21.6 }, 0.35, 0.35, "#8a2a1e", "Metal", { lod = "near" })
	box(out, "LeverGrip", "Ball", GAUGE / 2 + 3.85, 4.6, -21.65, 0.7, 0.7, 0.7, "#2b2523", "Rubber", { lod = "fine" })
	-- The ore bin on its trestle: four posts, the hopper, a chute sloping down to a cart's height.
	local bx, bz = 15, -9
	for _, a in { -2.6, 2.6 } do
		for _, b in { -2.6, 2.6 } do
			box(out, "BinPost", "Block", bx + a, 4.5, bz + b, 0.9, 9, 0.9, WOOD_DARK, "Wood", { lod = "near", solid = true })
		end
		span(out, "BinBrace", "Block", { bx + a, 0.6, bz - 2.6 }, { bx + a, 8, bz + 2.6 }, 0.4, 0.4, WOOD_DARK, "Wood", { lod = "fine" })
	end
	box(out, "OreBin", "Block", bx, 11, bz, 6.4, 4, 6.4, WOOD_OLD, "WoodPlanks", { lod = "both", solid = true })
	box(out, "BinRim", "Block", bx, 13.1, bz, 6.8, 0.3, 6.8, WOOD_DARK, "Wood", { lod = "fine" })
	box(out, "BinOre", "Block", bx, 12.9, bz, 6, 0.3, 6, "#7d6a5a", "Slate", { lod = "fine" })
	span(out, "Chute", "Block", { bx - 3.2, 9.4, bz }, { bx - 7.4, 6.4, bz - 3 }, 2.4, 0.3, WOOD_OLD, "WoodPlanks", { lod = "near" })
	for k = 0, 3 do
		box(out, "SpoilRock", "Ball", bx - 1 + k * 1.3, 0.8, bz - 6 + (k % 2), 1.6 + (k % 2) * 0.6, 1.6 + (k % 2) * 0.6, 1.6 + (k % 2) * 0.6, "#7d6a5a", "Slate", { lod = "fine" })
	end
	-- The tin shack: plank walls on a sill, a sloped tin roof with eaves, a framed door, a window
	-- with shutters, a stovepipe with its cap, a bench by the door.
	local sx0, sz0 = -16, -14
	box(out, "ShackSill", "Block", sx0, 0.3, sz0, 9, 0.6, 10, WOOD_DARK, "Wood", { lod = "near", solid = true })
	box(out, "Shack", "Block", sx0, 4.3, sz0, 8, 7.4, 9, "#7d6a55", "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "ShackCorner", "Block", sx0 + a * 4, 4.3, sz0 + b * 4.5, 0.5, 7.4, 0.5, WOOD_DARK, "Wood", { lod = "fine" })
		end
	end
	box(out, "ShackRoof", "Block", sx0, 8.6, sz0, 10, 0.4, 11, "#7a5a44", "CorrugatedPlate", { lod = "both", rz = 0.12 })
	box(out, "ShackDoor", "Block", sx0 + 4.06, 3.6, sz0 - 2, 0.12, 6.2, 3, "#4c3a2a", "WoodPlanks", { lod = "near" })
	box(out, "DoorFrame", "Block", sx0 + 4.1, 6.85, sz0 - 2, 0.2, 0.4, 3.6, WOOD_DARK, "Wood", { lod = "fine" })
	box(out, "DoorKnob", "Ball", sx0 + 4.2, 3.6, sz0 - 0.9, 0.3, 0.3, 0.3, "#b08d3c", "Metal", { lod = "fine" })
	box(out, "ShackWindow", "Block", sx0 + 4.04, 5, sz0 + 2.2, 0.06, 2, 2.4, "#1d1814", "Glass", { lod = "near" })
	for _, b in { -1, 1 } do
		box(out, "Shutter", "Block", sx0 + 4.12, 5, sz0 + 2.2 + b * 1.9, 0.12, 2.2, 1.2, "#5e6e4a", "WoodPlanks", { lod = "fine" })
	end
	post(out, "Stovepipe", sx0 - 2.4, 8.6, sz0 + 2, 3, 0.7, "#3a3a3a", "Metal", { lod = "near" })
	box(out, "PipeCap", "Block", sx0 - 2.4, 11.8, sz0 + 2, 1.2, 0.2, 1.2, "#2b2b2b", "Metal", { lod = "fine" })
	box(out, "ShackBench", "Block", sx0 + 5.2, 1.4, sz0 + 1.6, 1.4, 0.3, 3.6, WOOD_OLD, "Wood", { lod = "fine" })
	for _, dz in { -1.4, 1.4 } do
		box(out, "ShackBenchLeg", "Block", sx0 + 5.2, 0.625, sz0 + 1.6 + dz, 1.1, 1.25, 0.3, WOOD_OLD, "Wood", { lod = "fine" })
	end
	for _, b in { -1.4, 1.4 } do
		box(out, "BenchLeg", "Block", sx0 + 5.2, 0.6, sz0 + 1.6 + b, 1.2, 1.2, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
	end
	-- Crates of dynamite, a barrel of water, a wheelbarrow, picks and a shovel against the shack.
	for k = 0, 1 do
		box(out, "DynamiteCrate", "Block", 9 + k * 0.2, 1 + k * 2, -15, 3, 2, 2.2, "#a8834f", "WoodPlanks", { lod = "near", solid = true, text = if k == 1 then "TNT" else nil, tc = "#b8322a", font = "LuckiestGuy", noFrame = true })
	end
	box(out, "WaterBarrel", "Cylinder", -9, 1.8, -24, 3.6, 2.6, 2.6, "#6b543d", "WoodPlanks", { lod = "near", rz = HALF_PI, solid = true })
	for _, y in { 0.6, 3 } do
		box(out, "BarrelHoop", "Cylinder", -9, y, -24, 0.25, 2.7, 2.7, "#3a3a3a", "Metal", { lod = "fine", rz = HALF_PI })
	end
	box(out, "Barrow", "Block", 9.5, 1.6, -22, 2.6, 1.2, 3.4, "#5d6b74", "Metal", { lod = "near", rx = 0.12 })
	box(out, "BarrowWheel", "Cylinder", 9.5, 0.8, -24, 0.4, 1.6, 1.6, "#2b2523", "Rubber", { lod = "fine" })
	for _, a in { -0.9, 0.9 } do
		span(out, "BarrowHandle", "Block", { 9.5 + a, 1.8, -20.4 }, { 9.5 + a, 1.4, -18.4 }, 0.25, 0.25, WOOD, "Wood", { lod = "fine" })
	end
	for k = 0, 1 do
		span(out, "PickHandle", "Block", { sx0 + 4.4 + k * 0.1, 0.1, sz0 - 5 + k * 1.4 }, { sx0 + 4.3, 4.6, sz0 - 5.3 + k * 1.4 }, 0.3, 0.3, "#8b6a45", "Wood", { lod = "fine" })
		box(out, "PickHead", "Block", sx0 + 4.55, 4.6, sz0 - 5.3 + k * 1.4, 0.3, 0.3, 2.2, "#4a4542", "Metal", { lod = "fine" })
	end
	return out
end

-- ---- Signposts at the desert roads' forks --------------------------------------------------------

-- Each: where it stands (u, v), and its arms: words and the (u, v) they point toward.
Sites.FINGERPOSTS = {
	{ u = -26, v = 9850, arms = { { name = "GULCH CITY", u = 240, v = 10330 }, { name = "SALT FLATS", u = -560, v = 10080 }, { name = "RALLY HQ", u = 420, v = 9930 } } },
	{ u = 196, v = 10350, arms = { { name = "GULCH CITY", u = 700, v = 10580 }, { name = "HOODOO VALLEY", u = 150, v = 10850 }, { name = "CACTUS JUNCTION", u = 0, v = 9900 } } },
	{ u = -600, v = 10140, arms = { { name = "BONE RIDGE", u = -1240, v = 11180 }, { name = "CACTUS JUNCTION", u = 0, v = 9890 } } },
}
local function fingerpostPieces(fp: { [string]: any }, yaw: number): { Piece }
	local out: { Piece } = {}
	local WOOD = "#6b5238"
	post(out, "FingerPost", 0, -1, 0, 4 + #fp.arms * 2.6 + 2.4, 0.9, WOOD, "Wood", { lod = "both", solid = true })
	box(out, "FingerCap", "Block", 0, 4 + #fp.arms * 2.6 + 1.6, 0, 1.4, 0.4, 1.4, "#4c3a2a", "Wood", { lod = "near" })
	-- A cairn of red stones round its foot.
	for k = 0, 4 do
		local ang = k * 1.26
		local r = 1.3 + (k % 2) * 0.5
		box(out, "CairnStone", "Ball", math.sin(ang) * 1.1, 0.3 + (k % 2) * 0.2, math.cos(ang) * 1.1, r, r, r, if k % 2 == 0 then "#9a5a3a" else "#b07048", "Slate", { lod = if k < 3 then "near" else "fine" })
	end
	box(out, "CairnTop", "Ball", 0.3, 1.2, -0.2, 1.1, 1.1, 1.1, "#8a4f33", "Slate", { lod = "fine" })
	for k, arm in fp.arms do
		local x, z = at(fp.u, fp.v)
		local tx, tz = at(arm.u, arm.v)
		-- (The arm's way in the spot's frame: world angle less the spot's turn.)
		local a = math.atan2(tx - x, tz - z) - yaw
		local y = 4 + (k - 1) * 2.6
		local len = 5 + #arm.name * 0.62
		local ca, sa = math.cos(a), math.sin(a)
		-- (Its length along the way it points: local +x of the board turned to (sin a, cos a).)
		local mid = len / 2 + 0.5
		local board = box(out, "FingerBoard", "Block", sa * mid, y, ca * mid, len, 1.9, 0.35, "#7a4a2a", "Wood", { lod = "near", text = arm.name, tc = "#fff3c4", font = "LuckiestGuy", frameEnds = false })
		board.ry = a - HALF_PI
		-- The pointed end, and the words again on the back.
		local tip = box(out, "FingerTip", "Block", sa * (len + 0.5), y, ca * (len + 0.5), 1.35, 1.35, 0.35, "#7a4a2a", "Wood", { lod = "near" })
		tip.ry = a - HALF_PI
		tip.rz = math.pi / 4
		local back = box(out, "FingerBoard", "Block", sa * mid - ca * 0.36, y, ca * mid + sa * 0.36, len, 1.9, 0.35, "#7a4a2a", "Wood", { lod = "near", text = arm.name, tc = "#fff3c4", font = "LuckiestGuy", frameEnds = false })
		back.ry = a + HALF_PI
	end
	return out
end

-- ---- The spots --------------------------------------------------------------------------------

function Sites.spots(): { Spot }
	local out: { Spot } = {}
	-- The bridge, its frame along the road (+z the road's way), standing on the road's top.
	local B = Sites.BRIDGE
	table.insert(out, { x = B.x, y = 5 + SINK, z = B.z, yaw = math.atan2(B.dx, B.dz), kind = "bridge", make = bridgePieces })
	-- The railway, the trestle, the stuck train.
	railSpots(out)
	do
		local T = Sites.TRESTLE
		local a, b = Sites.RAIL[T.from], Sites.RAIL[T.to]
		local mx, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
		table.insert(out, { x = mx, y = Desert.FLOOR_Y + SINK, z = mz, yaw = yaw, kind = "trestle", make = trestlePieces })
		table.insert(out, { x = mx, y = TRESTLE_TOP + SINK, z = mz, yaw = yaw, kind = "train", make = trainPieces })
	end
	-- The Lucky Strike Mine's portal, yard and shack, facing out of its hill.
	do
		local M = Sites.MINE
		local x, z = at(M[1], M[2])
		local yaw = math.atan2((M[3] + M[4]) * R2, (M[4] - M[3]) * R2)
		table.insert(out, { x = x, y = Desert.PAD_Y + SINK, z = z, yaw = yaw, kind = "mine", make = minePieces })
	end
	-- The fork signposts.
	for _, fp in Sites.FINGERPOSTS do
		local x, z = at(fp.u, fp.v)
		table.insert(out, { x = x, y = ground(x, z) + SINK, z = z, yaw = 0, kind = "fingerpost", make = function()
			return fingerpostPieces(fp, 0)
		end })
	end
	return Kit.dressSpots(out)
end

return Sites
