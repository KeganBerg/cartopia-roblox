--!strict
-- The Sundown Badlands' open ground (shared/Desert): what grows and lies about between its places,
-- so no stretch of it is bare sand. Sagebrush and dry grass all over, Joshua trees, saguaros,
-- ocotillos, barrel cacti, prickly pears and yuccas on the floor, tumbled sandstone at the cliffs'
-- and mesas' feet and along the canyon's and gorge's rims, dune grass and bleached wood on the Dune
-- Sea; and now and then something left behind (a broken wagon, a steer's bones, rusty oil drums).
--
-- Off the roads, the rally's track, the railway, the places' pads, the salt pan and the slopes, and
-- clear of the running animals' paths (shared/DesertFolk). Cactus Junction's own scatter is
-- shared/DesertTown's. Spots are for client/Farmland, one per CELL square, each made only when the
-- camera comes near. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Desert = shared("Desert")
local Landscape = shared("Landscape")
local Kit = shared("IslandKit")
local Town = shared("DesertTown")
local Sites = shared("DesertSites")
local Places = shared("DesertPlaces")
local Folk = shared("DesertFolk")

local Cover = {}

type Piece = { [string]: any }
type Out = { Piece }
export type Spot = { x: number, y: number, z: number, yaw: number, make: () -> { Piece }, kind: string }

Cover.CELL = 96
local GRID = 6 -- a cell is GRID x GRID little squares, one thing at most in each
local STEP = Cover.CELL / GRID
local SINK = 0.6
local box, span, rod, blade, post = Kit.box, Kit.span, Kit.rod, Kit.blade, Kit.post

local SAGE = { "#8f9a72", "#9aa37c", "#7f8c66" }
local SAGE_DARK = "#6d7857"
local DRY = { "#cdb06a", "#bfa05a", "#d8bf80" }
local STONE = { "#b0683f", "#c07a4c", "#9a5636" }
local GREY_WOOD, GREY_DARK = "#a39480", "#857663"
local TAU = math.pi * 2

-- (kit hash with a cell and a use, 0..1)
local function rnd(seed: number, k: number): number
	return Kit.hash(seed, k)
end

-- ---- What stands there -------------------------------------------------------------------------
-- Each at (u, v) on ground y, its size and shape from its seed.

-- Dry grass: a tuft of blades leaning out.
function Cover.tuft(out: Out, u: number, y: number, v: number, seed: number, tall: number?)
	local h = (1.4 + 0.9 * rnd(seed, 1)) * (tall or 1)
	for k = 0, 5 do
		local a = k * TAU / 6 + rnd(seed, 2) * 6
		local lean = h * (0.35 + 0.3 * rnd(seed, 10 + k))
		blade(out, "DryGrass", { u + math.cos(a) * 0.15, y - 0.3, v + math.sin(a) * 0.15 }, { u + math.cos(a) * lean, y + h * (0.75 + 0.35 * rnd(seed, 20 + k)), v + math.sin(a) * lean }, 0.24, 0, 0, DRY[k % 3 + 1], "Grass", { lod = if k < 4 then "near" else "fine" })
	end
end

-- Sagebrush: a low ragged mound of many small grey-green clumps, lighter toward the top, on a few
-- woody stems, feathery sprigs poking out all round.
function Cover.sage(out: Out, u: number, y: number, v: number, seed: number)
	local s = 1.9 + 1.3 * rnd(seed, 1)
	local turn = rnd(seed, 3) * TAU
	for k = 0, 5 do
		local a = turn + k * TAU / 6
		local r = s * (0.46 + 0.16 * rnd(seed, 10 + k))
		local d = s * (0.5 + 0.22 * rnd(seed, 16 + k))
		box(out, "Sage", "Ball", u + math.cos(a) * r, y + d * 0.34, v + math.sin(a) * r, d * 1.15, d * 0.9, d, if k % 2 == 0 then SAGE_DARK else SAGE[3], "Grass", { lod = if k % 2 == 0 then "near" else "fine", ry = -a })
	end
	for k = 0, 2 do
		local a = turn + 0.5 + k * TAU / 3
		local d = s * (0.58 + 0.2 * rnd(seed, 24 + k))
		box(out, "Sage", "Ball", u + math.cos(a) * s * 0.24, y + s * (0.52 + 0.14 * rnd(seed, 27 + k)), v + math.sin(a) * s * 0.24, d, d * 0.82, d * 1.08, SAGE[(seed + k) % 2 + 1], "Grass", { lod = "near", ry = -a })
	end
	for k = 0, 8 do
		local a = turn + k * 2.4
		local e = 0.15 + 0.75 * k / 8 -- (from out to the side to nearly straight up)
		local ce, se = math.sqrt(1 - e * e), e
		local r0, r1 = s * 0.5, s * (0.98 + 0.2 * rnd(seed, 40 + k))
		blade(out, "SageSprig", { u + math.cos(a) * ce * r0, y + s * 0.2 + se * r0, v + math.sin(a) * ce * r0 }, { u + math.cos(a) * ce * r1, y + s * 0.2 + se * r1, v + math.sin(a) * ce * r1 }, s * 0.1, 0, 0, if k % 3 == 0 then "#b9b688" else SAGE[k % 2 + 1], "Grass", { lod = "fine" })
	end
end

-- A yucca: a rosette of stiff pointed leaves, on some a tall stalk of cream bells.
function Cover.yucca(out: Out, u: number, y: number, v: number, seed: number)
	local s = 2 + 1 * rnd(seed, 1)
	for ring = 0, 1 do
		local n = if ring == 0 then 9 else 6
		for k = 0, n - 1 do
			local a = (k + ring * 0.5) * TAU / n + rnd(seed, 2)
			local out_ = s * (if ring == 0 then 0.95 else 0.5)
			local up = s * (if ring == 0 then 0.55 else 1)
			blade(out, "YuccaLeaf", { u + math.cos(a) * 0.1, y - 0.1, v + math.sin(a) * 0.1 }, { u + math.cos(a) * out_, y + up, v + math.sin(a) * out_ }, 0.34, 0, 0, if (k + ring) % 2 == 0 then "#7d9a5a" else "#6b8a4d", "Grass", { lod = if ring == 0 and k % 3 == 2 then "fine" else "near" })
		end
	end
	if rnd(seed, 3) > 0.45 then
		local h = s * 2.6
		post(out, "YuccaStalk", u, y, v, h, 0.22, "#8a9a5c", "Wood", { lod = "near" })
		for k = 0, 6 do
			local a = k * 2.4
			local t = 0.55 + k * 0.07
			box(out, "YuccaBell", "Ball", u + math.cos(a) * 0.3, y + h * t, v + math.sin(a) * 0.3, 0.55, 0.7, 0.55, "#f3ead0", "SmoothPlastic", { lod = "fine" })
		end
	end
end

-- An ocotillo: long thorny canes fanning out of one root, a red bloom at each tip.
function Cover.ocotillo(out: Out, u: number, y: number, v: number, seed: number)
	local n = 7 + math.floor(rnd(seed, 1) * 3)
	local h = 10 + 4 * rnd(seed, 2)
	for k = 0, n - 1 do
		local a = k * TAU / n + 0.5 * rnd(seed, 10 + k)
		local r = h * (0.16 + 0.12 * rnd(seed, 20 + k))
		local hh = h * (0.8 + 0.25 * rnd(seed, 30 + k))
		local ca, sa = math.cos(a), math.sin(a)
		local mid = { u + ca * r * 0.65, y + hh * 0.5, v + sa * r * 0.65 }
		local tip = { u + ca * r * 1.5, y + hh, v + sa * r * 1.5 }
		rod(out, "OcotilloCane", { u + ca * 0.2, y - 0.4, v + sa * 0.2 }, mid, 0.34, "#7c8a5a", "Grass", { lod = "near" })
		rod(out, "OcotilloCane", mid, tip, 0.26, "#71804f", "Grass", { lod = "near" })
		box(out, "OcotilloBloom", "Ball", tip[1], tip[2] + 0.35, tip[3], 0.5, 1.3, 0.5, "#e0452f", "SmoothPlastic", { lod = "near" })
	end
end

-- A Joshua tree: a shaggy trunk forking into bent arms, each ending in a ball of green spikes.
function Cover.joshua(out: Out, u: number, y: number, v: number, seed: number)
	local k0 = 0.85 + 0.45 * rnd(seed, 1)
	local fork = y + 5.5 * k0
	local BARK, BARK2 = "#7a6248", "#8d7355"
	rod(out, "JoshuaTrunk", { u, y - 0.8, v }, { u + 0.4 * k0, fork, v }, 1.7 * k0, BARK, "Wood", { lod = "both", solid = true })
	for q = 0, 2 do
		post(out, "JoshuaShag", u + 0.4 * k0 * (q + 1) / 4, y + (0.9 + q * 1.5) * k0, v, 0.45 * k0, 1.95 * k0, BARK2, "Wood", { lod = "fine" })
	end
	local arms = 3 + math.floor(rnd(seed, 2) * 2)
	local function crown(cu: number, cy: number, cv: number, s: number, id: number)
		box(out, "JoshuaCrown", "Ball", cu, cy, cv, s, s, s, "#6b8450", "Grass", { lod = "both" })
		for j = 0, 9 do
			local a = j * 2.4 + id
			local e = -0.25 + 1.15 * (j + 0.5) / 10
			local ce, se = math.sqrt(1 - e * e), e
			local reach = s * 0.98
			blade(out, "JoshuaSpike", { cu + math.cos(a) * ce * s * 0.3, cy + se * s * 0.3, cv + math.sin(a) * ce * s * 0.3 }, { cu + math.cos(a) * ce * reach, cy + se * reach, cv + math.sin(a) * ce * reach }, 0.22 * k0, 0, 0, if j % 2 == 0 then "#86a062" else "#5c7543", "Grass", { lod = if j % 2 == 0 then "near" else "fine" })
		end
	end
	for q = 0, arms - 1 do
		local a = q * TAU / arms + 0.8 * rnd(seed, 10 + q)
		local ca, sa = math.cos(a), math.sin(a)
		local r = (2.2 + 1.2 * rnd(seed, 20 + q)) * k0
		local up = (1.6 + 1.2 * rnd(seed, 30 + q)) * k0
		local s = { u + 0.4 * k0, fork - 0.3 * k0, v }
		local elbow = { s[1] + ca * r, fork + up * 0.55, s[3] + sa * r }
		local tip = { elbow[1] + ca * r * 0.25, elbow[2] + up * 1.35, elbow[3] + sa * r * 0.25 }
		rod(out, "JoshuaArm", s, elbow, 1.15 * k0, BARK, "Wood", { lod = "both" })
		box(out, "JoshuaElbow", "Ball", elbow[1], elbow[2], elbow[3], 1.2 * k0, 1.2 * k0, 1.2 * k0, BARK, "Wood", { lod = "near" })
		rod(out, "JoshuaArm", elbow, tip, 1.05 * k0, BARK2, "Wood", { lod = "both" })
		crown(tip[1], tip[2] + 0.6 * k0, tip[3], 2.5 * k0, seed + q)
	end
end

-- Tumbled sandstone: a big rounded boulder, smaller ones against it, chips round its foot.
function Cover.rocks(out: Out, u: number, y: number, v: number, seed: number, big: number?)
	local s = (3 + 3 * rnd(seed, 1)) * (big or 1)
	local ry = rnd(seed, 2) * TAU
	box(out, "DesertRock", "Ball", u, y + s * 0.24, v, s * 1.45, s, s * 1.15, STONE[seed % 3 + 1], "Sandstone", { lod = "both", solid = true, ry = ry })
	-- A paler band of strata round it, and its flat cap.
	box(out, "DesertRockBand", "Ball", u, y + s * 0.3, v, s * 1.48, s * 0.26, s * 1.18, "#d69a6b", "Sandstone", { lod = "near", ry = ry })
	local n = 2 + math.floor(rnd(seed, 3) * 2)
	for k = 0, n - 1 do
		local a = k * TAU / n + rnd(seed, 4) * 6
		local d = s * (0.32 + 0.22 * rnd(seed, 10 + k))
		box(out, "DesertRock", "Ball", u + math.cos(a) * s * 0.85, y + d * 0.22, v + math.sin(a) * s * 0.85, d * 1.3, d, d * 1.1, STONE[(seed + k + 1) % 3 + 1], "Sandstone", { lod = "near", solid = d > 2.4, ry = a })
	end
	for k = 0, 3 do
		local a = k * 1.7 + seed
		local d = 0.45 + 0.4 * rnd(seed, 30 + k)
		local r = s * 1.08
		box(out, "DesertChip", "Block", u + math.cos(a) * r, y - d * 0.7, v + math.sin(a) * r, d * 1.5, d * 2.6, d, STONE[k % 3 + 1], "Sandstone", { lod = "fine", ry = a, rx = 0.2, rz = 0.15 })
	end
end

-- A dead tree fallen over, bleached grey.
function Cover.log(out: Out, u: number, y: number, v: number, seed: number)
	local a = rnd(seed, 1) * TAU
	local ca, sa = math.cos(a), math.sin(a)
	local L = 7 + 3 * rnd(seed, 2)
	local function p(t: number, up: number, side: number): { number }
		return { u + ca * L * (t - 0.5) - sa * side, y + up, v + sa * L * (t - 0.5) + ca * side }
	end
	rod(out, "DeadLog", p(0, 0.55, 0), p(0.55, 0.5, 0), 1.3, GREY_WOOD, "Wood", { lod = "near", solid = true })
	rod(out, "DeadLog", p(0.53, 0.5, 0), p(1, 0.9, 0.5), 0.85, GREY_WOOD, "Wood", { lod = "near" })
	rod(out, "DeadBranch", p(0.5, 0.7, 0), p(0.75, 3.2, 1.2), 0.42, GREY_DARK, "Wood", { lod = "near" })
	rod(out, "DeadBranch", p(0.3, 0.7, 0), p(0.2, 2.4, -1.5), 0.36, GREY_DARK, "Wood", { lod = "near" })
	rod(out, "DeadTwig", p(0.66, 2.3, 0.77), p(0.95, 3.3, 0.4), 0.2, GREY_DARK, "Wood", { lod = "fine" })
	rod(out, "DeadTwig", p(1, 0.9, 0.5), p(1.15, 1.7, 0.1), 0.24, GREY_DARK, "Wood", { lod = "fine" })
	for k = 0, 4 do
		local b = k * TAU / 5
		rod(out, "DeadRoot", p(0.02, 0.55, 0), { p(-0.1, 0, 0)[1] - sa * math.cos(b) * 1.1, y + 0.6 + math.sin(b) * 1, p(-0.1, 0, 0)[3] + ca * math.cos(b) * 1.1 }, 0.3, GREY_DARK, "Wood", { lod = "fine" })
	end
end

-- A steer's bones: the skull, the spine's line, ribs curving out of the sand.
function Cover.bones(out: Out, u: number, y: number, v: number, seed: number)
	local a = rnd(seed, 1) * TAU
	local ca, sa = math.cos(a), math.sin(a)
	local BONE = "#efe6d0"
	Town.skull(out, u + ca * 5, y, v + sa * 5, math.pi / 2 - a, 1)
	rod(out, "Spine", { u - ca * 3.2, y + 0.25, v - sa * 3.2 }, { u + ca * 3.4, y + 0.35, v + sa * 3.4 }, 0.6, BONE, "SmoothPlastic", { lod = "near" })
	for k = 0, 4 do
		local t = -2.4 + k * 1.25
		local h = 2 - 0.25 * math.abs(k - 2)
		for _, e in { -1, 1 } do
			local b = { u + ca * t, y + 0.3, v + sa * t }
			local m = { u + ca * t - sa * e * 1.3, y + h, v + sa * t + ca * e * 1.3 }
			local tip = { u + ca * (t + 0.2) - sa * e * 0.75, y + h + 1, v + sa * (t + 0.2) + ca * e * 0.75 }
			rod(out, "Rib", b, m, 0.3, BONE, "SmoothPlastic", { lod = "near" })
			rod(out, "Rib", m, tip, 0.24, "#e3d8bd", "SmoothPlastic", { lod = "fine" })
		end
	end
end

-- A pioneer's wagon, one side sunk in the sand, its cloth long gone from the hoops.
function Cover.wagon(out: Out, u: number, y: number, v: number, seed: number)
	local a = rnd(seed, 1) * TAU
	local ca, sa = math.cos(a), math.sin(a)
	-- (l along the wagon, s across it)
	local function p(l: number, up: number, s: number): { number }
		return { u + ca * l - sa * s, y + up - s * 0.16, v + sa * l + ca * s }
	end
	local PL, PD = "#7d654b", "#5b4632"
	for k = -2, 2 do
		span(out, "WagonBed", "Block", p(-5, 1.7, k * 1.05), p(5, 1.7, k * 1.05), 1.12, 0.3, if k % 2 == 0 then PL else "#8a7256", "WoodPlanks", { lod = if k == 0 then "both" else "near", solid = true })
	end
	for _, e in { -1, 1 } do
		span(out, "WagonSide", "Block", p(-5, 2.6, e * 2.7), p(5, 2.6, e * 2.7), 0.25, 1.5, PL, "WoodPlanks", { lod = "both", solid = true })
		span(out, "WagonRail", "Block", p(-5.2, 3.5, e * 2.7), p(5.2, 3.5, e * 2.7), 0.35, 0.3, PD, "Wood", { lod = "near" })
	end
	for k = 0, 3 do
		if k ~= 2 then
			local l = -4.4 + k * 2.9
			local last = p(l, 3.4, -2.7)
			for q = 1, 5 do
				local b = math.pi * q / 5
				local nxt = p(l, 3.4 + math.sin(b) * 3.6, -2.7 * math.cos(b))
				rod(out, "WagonHoop", last, nxt, 0.24, GREY_WOOD, "Wood", { lod = "near" })
				last = nxt
			end
		end
	end
	-- Its shaft down in the sand, two wheels still on, one lying by.
	span(out, "WagonShaft", "Block", p(4.8, 1.5, 0), p(10.5, 0.1, 0.8), 0.4, 0.4, PD, "Wood", { lod = "near" })
	for _, l in { -3.4, 3.4 } do
		local w = p(l, 0, -3.3)
		Town.wagonWheel(out, w[1], y - 0.2, w[3], math.atan2(sa, -ca))
	end
	local w = p(-1.5, 0, 5.6)
	for k = 0, 9 do
		local b0, b1 = k * TAU / 10, (k + 1) * TAU / 10
		span(out, "WheelRim", "Block", { w[1] + math.cos(b0) * 2.2, y + 0.15, w[3] + math.sin(b0) * 2.2 }, { w[1] + math.cos(b1) * 2.2, y + 0.15, w[3] + math.sin(b1) * 2.2 }, 0.42, 0.5, PD, "Wood", { lod = "near" })
		if k % 2 == 0 then
			span(out, "WheelSpoke", "Block", { w[1], y + 0.15, w[3] }, { w[1] + math.cos(b0) * 2.1, y + 0.15, w[3] + math.sin(b0) * 2.1 }, 0.24, 0.24, PL, "Wood", { lod = "fine" })
		end
	end
	post(out, "WheelHub", w[1], y - 0.15, w[3], 0.75, 0.9, PD, "Wood", { lod = "near" })
end

-- Two rusty oil drums, one on its side, a tyre and a bit of fence.
function Cover.drums(out: Out, u: number, y: number, v: number, seed: number)
	local function drum(a: { number }, b: { number }, c: string)
		rod(out, "OilDrum", a, b, 2.5, c, "CorrodedMetal", { lod = "near", solid = true })
		for _, t in { 0.04, 0.36, 0.68, 0.97 } do
			local e = 0.045
			local function at(k: number): { number }
				return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
			end
			rod(out, "DrumRing", at(t - e), at(t + e), 2.68, "#6b3a22", "CorrodedMetal", { lod = "fine" })
		end
	end
	drum({ u, y - 0.4, v }, { u, y + 3.3, v }, "#9a4f2c")
	local a = rnd(seed, 1) * TAU
	local ca, sa = math.cos(a), math.sin(a)
	drum({ u + ca * 2.9 - sa * 1.6, y + 0.95, v + sa * 2.9 + ca * 1.6 }, { u + ca * 2.9 + sa * 2, y + 0.95, v + sa * 2.9 - ca * 2 }, "#5f7280")
	for _, e in { 0, 1 } do
		post(out, "OldTyre", u - ca * 3 + e * 0.3, y - 0.15 + e * 0.75, v - sa * 3, 0.75, 2.8, "#242220", "SmoothPlastic", { lod = "near" })
		post(out, "OldTyreHole", u - ca * 3 + e * 0.3, y - 0.05 + e * 0.75, v - sa * 3, 0.7, 1.5, "#8c6a48", "Sand", { lod = "fine" })
	end
end

-- ---- Where -------------------------------------------------------------------------------------

-- The running animals' paths (world x, z on a grid): nothing to bump into on them.
local PATH = 12
local paths: { [number]: boolean }? = nil
local function key(x: number, z: number): number
	return (math.floor(x / PATH) + 4096) * 8192 + math.floor(z / PATH) + 4096
end
local function onPath(x: number, z: number): boolean
	local set = paths
	if not set then
		local made: { [number]: boolean } = {}
		for _, a in Folk.animals() do
			if a.kind ~= "soar" then
				for k = 0, 90 do
					local ax, _, az = Folk.pose(a, k * 1.3)
					for i = -1, 1 do
						for j = -1, 1 do
							made[key(ax + i * 6, az + j * 6)] = true
						end
					end
				end
			end
		end
		paths = made
		set = made
	end
	return (set :: { [number]: boolean })[key(x, z)] == true
end

local hoodoos: { { number } }? = nil
local function hoodooNear(u: number, v: number): boolean
	local list = hoodoos or Places.hoodooSpots()
	hoodoos = list
	for _, h in list :: { { number } } do
		if math.abs(h[1] - u) < 10 and math.abs(h[2] - v) < 10 then
			return true
		end
	end
	return false
end

-- Cactus Junction's own cacti and boulders (shared/DesertTown).
local scatter: { { number } }? = nil
local function scatterNear(u: number, v: number, m: number): boolean
	local list = scatter or Town.scatterPoints()
	scatter = list
	for _, p in list :: { { number } } do
		if math.abs(p[1] - u) < 5 + m and math.abs(p[2] - v) < 5 + m then
			return true
		end
	end
	return false
end

local function railNear(x: number, z: number, m: number): boolean
	for _, p in Sites.RAIL do
		if math.abs(p[1] - x) < m and math.abs(p[2] - z) < m then
			return true
		end
	end
	return false
end

-- Kept clear: where Sandglass City's gate comes up out of the dunes (shared/Sandglass GATE_UV).
Cover.KEEP = { { u = -440, v = 12140, r = 70 } }

-- And the Breakaway's way over open ground to the broken bridge and back (shared/Breakaway.badlands):
-- nothing grows where it drives. (u0, v0, u1, v1, half as wide as it's kept clear)
Cover.WAYS = { { 425, 11324, 378, 11338, 14 }, { 378, 11338, 370, 11220, 14 }, { 370, 11220, 370, 10760, 14 }, { 370, 10760, 352, 10570, 14 }, { 352, 10570, 330, 10395, 14 } }
local function onWay(u: number, v: number, m: number): boolean
	for _, w in Cover.WAYS do
		local du, dv = w[3] - w[1], w[4] - w[2]
		local t = math.clamp(((u - w[1]) * du + (v - w[2]) * dv) / (du * du + dv * dv), 0, 1)
		if (w[1] + du * t - u) ^ 2 + (w[2] + dv * t - v) ^ 2 < (w[5] + m) ^ 2 then
			return true
		end
	end
	return false
end

-- What the ground at (u, v) is, for something reaching m from its middle: "floor", "rim" (a mesa's,
-- cliff's, canyon's or gorge's edge), "dune", "hoodoo" or "town" (round Cactus Junction), its height; nil where nothing may stand.
function Cover.ground(u: number, v: number, m: number): (string?, number)
	local x, z = Desert.toWorld(u, v)
	if not Desert.inside(x, z) or Desert.inward(x, z) < Desert.CLIFF_RUN + 8 + m then
		return nil, 0
	end
	local d = Landscape.road(x, z)
	if d < Landscape.SHOULDER + 3 + m or Desert.track(u, v) < Desert.TRACK_HALF + 5 + m then
		return nil, 0
	end
	if not Town.clear(u, v, m) then
		return nil, 0
	end
	local town = Desert.junction(x, z) < 64 + m
	if Desert.junction(x, z) < 200 and scatterNear(u, v, m) then
		return nil, 0
	end
	for _, q in Cover.KEEP do
		if (u - q.u) ^ 2 + (v - q.v) ^ 2 < (q.r + m) ^ 2 then
			return nil, 0
		end
	end
	if onWay(u, v, m) then
		return nil, 0
	end
	for _, pad in Desert.PADS do
		local du, dv = u - pad.u, v - pad.v
		if math.sqrt(du * du + dv * dv) < pad.r + 8 + m then
			return nil, 0
		end
	end
	if Desert.salt(x, z, u, v) > -0.02 or railNear(x, z, 10 + m) or onPath(x, z) or hoodooNear(u, v) then
		return nil, 0
	end
	-- Level enough to stand on.
	local h = Desert.sample(x, z).h
	for _, o in { { 4, 0 }, { -4, 0 }, { 0, 4 }, { 0, -4 } } do
		if math.abs(Desert.sample(x + o[1], z + o[2]).h - h) > 1.3 then
			return nil, 0
		end
	end
	if town then
		return "town", h
	end
	local kind = "floor"
	local H = Places.HOODOO
	local cd, cdepth = Desert.canyon(u, v)
	local gd, gdepth = Desert.gorge(u, v)
	if Desert.dune(x, z, u, v) > 0.5 then
		kind = "dune"
	elseif ((u - H.u) / H.ru) ^ 2 + ((v - H.v) / H.rv) ^ 2 < 1 then
		kind = "hoodoo"
	elseif Desert.inward(x, z) < Desert.CLIFF_RUN + 70 or (cdepth > 0 and cd < Desert.CANYON_FLOOR + Desert.CANYON_WALL + 40) or (gdepth > 0 and gd < Desert.GORGE_FLOOR + Desert.GORGE_WALL + 30) then
		kind = "rim"
	else
		for _, mesa in Desert.MESAS do
			local du, dv = u - mesa.u, v - mesa.v
			if math.sqrt(du * du + dv * dv) < mesa.r + 60 then
				kind = "rim"
			end
		end
	end
	return kind, h
end

-- One thing at (u, v), by the ground's kind and a roll: its maker and its reach.
type Maker = (Out, number, number, number, number) -> ()
local BIG: { [string]: { { any } } } = {
	-- { up to this roll, maker, reach }
	floor = { { 0.24, Town.saguaro, 3.5 }, { 0.44, Cover.joshua, 5 }, { 0.6, Cover.ocotillo, 5 }, { 0.8, Cover.rocks, 7 }, { 0.88, Cover.log, 6 }, { 0.93, Cover.drums, 5 }, { 0.97, Cover.bones, 7 }, { 1, Cover.wagon, 11 } },
	rim = { { 0.7, Cover.rocks, 7 }, { 0.82, Cover.joshua, 5 }, { 0.92, Cover.ocotillo, 5 }, { 1, Cover.log, 6 } },
	dune = { { 0.5, Cover.log, 6 }, { 0.8, Cover.bones, 7 }, { 1, Cover.rocks, 7 } },
	hoodoo = { { 0.75, Cover.rocks, 7 }, { 1, Cover.ocotillo, 5 } },
}
local SMALL: { [string]: { { any } } } = {
	floor = { { 0.45, Cover.sage, 3 }, { 0.72, Cover.tuft, 1.5 }, { 0.82, Cover.yucca, 2.5 }, { 0.91, Town.barrelCactus, 1.5 }, { 1, Town.pricklyPear, 2 } },
	rim = { { 0.35, Cover.sage, 3 }, { 0.75, Cover.tuft, 1.5 }, { 0.9, Cover.yucca, 2.5 }, { 1, Town.barrelCactus, 1.5 } },
	dune = { { 1, Cover.tuft, 1.5 } },
	hoodoo = { { 0.6, Cover.tuft, 1.5 }, { 1, Cover.sage, 3 } },
	town = { { 0.5, Cover.sage, 3 }, { 0.9, Cover.tuft, 1.5 }, { 1, Cover.yucca, 2.5 } },
}
local FILL = { floor = 0.4, rim = 0.42, dune = 0.16, hoodoo = 0.3, town = 0.34 }

local function pick(list: { { any } }, r: number): (Maker, number)
	for _, e in list do
		if r <= e[1] then
			return e[2], e[3]
		end
	end
	local last = list[#list]
	return last[2], last[3]
end

-- Cell (i, j)'s things: { kind, u, v, y, maker, seed }.
function Cover.plan(i: number, j: number): { { any } }
	local list: { { any } } = {}
	local u0, v0 = i * Cover.CELL, j * Cover.CELL
	local base = (i + 200) * 977 + (j + 200) * 13
	-- One big thing in most cells, kept off the cell's edges so neighbours never meet.
	local bu, bv, br = 0, 0, -1
	for try = 0, 2 do
		local u = u0 + Cover.CELL * (0.18 + 0.64 * rnd(base, 1 + try * 3))
		local v = v0 + Cover.CELL * (0.18 + 0.64 * rnd(base, 2 + try * 3))
		local kind = Cover.ground(u, v, 5)
		if kind and kind ~= "town" and rnd(base, 90) < (if kind == "dune" then 0.35 else 0.85) then
			local maker, reach = pick(BIG[kind], rnd(base, 3))
			local ok, y = Cover.ground(u, v, reach)
			if ok and ok ~= "town" then
				bu, bv, br = u, v, reach
				table.insert(list, { "big", u, v, y, maker, base + 5 } :: { any })
				break
			end
		end
	end
	-- The small growth round it, thicker in some stretches than others.
	local lush = 0.55 + 0.9 * Desert.fbm((u0 + 40) / 210, (v0 + 40) / 210, 951, 2)
	for a = 0, GRID - 1 do
		for b = 0, GRID - 1 do
			local s = base * 41 + a * GRID + b
			local roll = rnd(s, 1)
			if roll < 0.42 * lush then
				local u = u0 + (a + 0.15 + 0.7 * rnd(s, 2)) * STEP
				local v = v0 + (b + 0.15 + 0.7 * rnd(s, 3)) * STEP
				local kind, y = Cover.ground(u, v, 3)
				if kind and roll < (FILL :: any)[kind] * lush then
					local maker, reach = pick(SMALL[kind], rnd(s, 4))
					if br < 0 or (u - bu) ^ 2 + (v - bv) ^ 2 > (br + reach) ^ 2 then
						table.insert(list, { "small", u, v, y, maker, s } :: { any })
					end
				end
			end
		end
	end
	return list
end

function Cover.spots(): { Spot }
	local out: { Spot } = {}
	local C = Cover.CELL
	local base = Desert.PAD_Y
	for i = math.floor(-2400 / C), math.ceil(2400 / C) do
		for j = math.floor(9000 / C), math.ceil(12400 / C) do
			local cu, cv = (i + 0.5) * C, (j + 0.5) * C
			local cx, cz = Desert.toWorld(cu, cv)
			if Desert.near(cx, cz, 0) and Desert.inward(cx, cz) > Desert.CLIFF_RUN - C * 0.5 then
				table.insert(out, {
					x = cx,
					y = base + SINK,
					z = cz,
					yaw = 0,
					kind = "cover",
					make = function()
						local list: Out = {}
						for _, t in Cover.plan(i, j) do
							local x, z = Desert.toWorld(t[2], t[3])
							t[5](list, x - cx, t[4] - base, z - cz, t[6])
						end
						return list
					end,
				})
			end
		end
	end
	return out
end

return Cover
