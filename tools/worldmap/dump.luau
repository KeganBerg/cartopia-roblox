--!strict
-- Samples the whole world for the Warp menu's map picture (tools/worldmap/build.mjs):
--   luau tools/worldmap/dump.luau -a <width> <height> <ext_x> <cx> > build/worldmap/dump.json
-- The picture is drawn turned as the map is (shared/Places.mapXY: Velora to the right), so each
-- pixel's (across, up) is turned back into the world's (x, z) and sampled there: the ground's
-- height and what it's made of (shared/Landscape, shared/MetroEdge), the city's blocks and streets
-- (shared/Metro), Downtown Highvale's square. Also the things drawn over it as shapes: the roads,
-- the trees, the farmsteads, and Velora's streets and parks.

local Landscape = require("../../src/shared/Landscape")
local MetroEdge = require("../../src/shared/MetroEdge")
local Metro = require("../../src/shared/Metro")
local TownSquare = require("../../src/shared/TownSquare")
local Dragway = require("../../src/shared/Dragway")
local HubCircuit = require("../../src/shared/HubCircuit")
local StuntPark = require("../../src/shared/StuntPark")
local SoccerField = require("../../src/shared/SoccerField")

local args = { ... }
local W = tonumber(args[1]) or 1024
local H = tonumber(args[2]) or 820
local EXT_X = tonumber(args[3]) or 22600
local CX = tonumber(args[4]) or 2150
local EXT_Y = EXT_X * H / W

-- shared/Places.mapXY, and back.
local R2 = math.sqrt(0.5)
local function toMap(x: number, z: number): (number, number)
	return -R2 * x - R2 * z, -R2 * x + R2 * z
end
local function toWorld(a: number, u: number): (number, number)
	return -R2 * a - R2 * u, -R2 * a + R2 * u
end
-- World (x, z) -> picture pixel (px, py), fractional.
local function pix(x: number, z: number): (number, number)
	local a, u = toMap(x, z)
	return (a - CX + EXT_X / 2) / EXT_X * W, (EXT_Y / 2 - u) / EXT_Y * H
end
local function r1(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

-- What each pixel is (build.mjs colours them).
local CODES = {
	Out = 0,
	Towns = 1,
	Water = 2,
	Asphalt = 3,
	Pavement = 4,
	Rock = 5,
	Slate = 6,
	Snow = 7,
	Sand = 8,
	Ground = 9,
	Grass = 10,
	LeafyGrass = 11,
	Mud = 12,
	City = 13,
	CityStreet = 14,
	Highvale = 15,
	Concrete = 16,
	Brick = 17,
}

local REACH, INNER = Landscape.REACH, Landscape.INNER
local heights = table.create(W * H, 0)
local kinds = table.create(W * H, 0)
local fields = table.create(W * H, 0) -- a farm field's id (its tint), 0 elsewhere
local where = table.create(W * H, 0) -- 1 Landscape, 2 MetroEdge, 0 neither

-- Pass 1: heights.
for j = 0, H - 1 do
	for i = 0, W - 1 do
		local a = CX - EXT_X / 2 + (i + 0.5) / W * EXT_X
		local u = EXT_Y / 2 - (j + 0.5) / H * EXT_Y
		local x, z = toWorld(a, u)
		local k = j * W + i + 1
		local m = math.max(math.abs(x), math.abs(z))
		if Metro.inside(x, z) then
			heights[k] = Metro.Y
			local cu, cv = Metro.toCity(x, z)
			local street = false
			for _, l in Metro.U_LINES do
				if math.abs(cu - l) < 15 then
					street = true
				end
			end
			for _, l in Metro.V_LINES do
				if math.abs(cv - l) < 15 then
					street = true
				end
			end
			if math.abs(cu) <= Metro.HIGHWAY_HALF and cv < Metro.V0 then
				street = true
			end
			kinds[k] = if street then CODES.CityStreet else CODES.City
			-- (The block, for its own shade.)
			fields[k] = (math.floor((cu + 100000) / Metro.STEP) * 7919 + math.floor((cv + 100000) / Metro.STEP) * 104729) % 9973 + 1
		elseif MetroEdge.inside(x, z) then
			where[k] = 2
			heights[k] = MetroEdge.sample(x, z).h
		elseif m <= REACH then
			if m < INNER then
				kinds[k] = CODES.Towns
				heights[k] = 0
			else
				where[k] = 1
				heights[k] = Landscape.sample(x, z).h
			end
		else
			kinds[k] = CODES.Out
			heights[k] = -9999
		end
	end
end

local function m2(x: number, z: number): number
	return math.max(math.abs(x), math.abs(z))
end

-- Pass 2: what the ground is made of (a slope from the neighbouring pixels).
local step = EXT_X / W
for j = 0, H - 1 do
	for i = 0, W - 1 do
		local k = j * W + i + 1
		local w = where[k]
		if w == 0 then
			continue
		end
		local a = CX - EXT_X / 2 + (i + 0.5) / W * EXT_X
		local u = EXT_Y / 2 - (j + 0.5) / H * EXT_Y
		local x, z = toWorld(a, u)
		local function hAt(di: number, dj: number): number
			local ii, jj = math.clamp(i + di, 0, W - 1), math.clamp(j + dj, 0, H - 1)
			local h = heights[jj * W + ii + 1]
			return if h == -9999 then heights[k] else h
		end
		local dx = (hAt(1, 0) - hAt(-1, 0)) / (2 * step)
		local dy = (hAt(0, 1) - hAt(0, -1)) / (2 * step)
		local slope = math.sqrt(dx * dx + dy * dy)
		local mat: string
		if w == 2 then
			local s = MetroEdge.sample(x, z)
			mat = MetroEdge.material(x, z, s, slope, "summer")
		else
			local s = Landscape.sample(x, z)
			if s.h < Landscape.WATER - 0.5 and s.lake < 1.25 then
				mat = "Water"
			elseif x > Landscape.CITY_LO and x < Landscape.CITY_HI and z > Landscape.CITY_LO and z < Landscape.CITY_HI then
				mat = "Highvale"
			else
				mat = Landscape.material(x, z, s, slope, "summer")
				-- The farmland's fields as whole patches (their 8-stud rows are finer than a pixel).
				if mat == "LeafyGrass" or mat == "Mud" or mat == "Ground" or mat == "Grass" then
					local fk, ix, iz = Landscape.fieldKind(x, z)
					if m2(x, z) > Landscape.COUNTRY + 40 and s.road > Landscape.SHOULDER + 4 and (s.yard or 999) > 4 and fk ~= "margin" then
						mat = if fk == "pasture" then "Grass" elseif fk == "crop" then "LeafyGrass" elseif fk == "plough" then "Mud" else "LeafyGrass"
						fields[k] = ((ix * 7919 + iz * 104729) % 9973 + 9973) % 9973 + 1
					end
				end
			end
		end
		kinds[k] = CODES[mat] or CODES.Grass
	end
end

-- The roads as lines of pixels: Landscape's (the loops, the roads out, Highvale's streets and the
-- camps' tracks are drawn by the ground's own colours), each { width studs, points }.
local roads = {}
-- (And the two ways out: the Sundown Gap's road and Whitepine Pass.)
local lines = table.clone(Landscape.ROADS)
table.insert(lines, Landscape.SUNDOWN_ROAD)
table.insert(lines, Landscape.WHITEPINE_ROAD)
for _, road in lines do
	local pts = {}
	for _, p in road do
		local px, py = pix(p[1], p[2])
		table.insert(pts, `{r1(px)},{r1(py)}`)
	end
	table.insert(roads, `[{table.concat(pts, ",")}]`)
end

-- The trees: { px, py, radius px, kind 0 pine / 1 oak }.
local trees = {}
local function addTrees(list: { { any } })
	for _, t in list do
		local px, py = pix(t[1], t[2])
		if px > -4 and px < W + 4 and py > -4 and py < H + 4 then
			local r = Landscape.CROWN * ((t[5] :: number?) or 1) / step
			table.insert(trees, `{r1(px)},{r1(py)},{r1(r)},{if t[4] == "oak" then 1 else 0}`)
		end
	end
end
addTrees(Landscape.trees("summer"))
pcall(function()
	addTrees(MetroEdge.trees("summer"))
end)

-- The farmsteads: the yard's middle, and its frame (along, toward the road).
local farms = {}
for _, f in Landscape.FARMS do
	local px, py = pix(f.x, f.z)
	local ax, ay = toMap(f.ax, f.az)
	table.insert(farms, `{r1(px)},{r1(py)},{r1(ax)},{r1(-ay)}`)
end

-- The towns' plain: ring roads (squares round the hub) and each plot's middle.
local rings = {}
for r = 0, Landscape.RINGS do
	local h = (r + 0.5) * Landscape.PITCH
	local pts = {}
	for _, c in { { -h, -h }, { h, -h }, { h, h }, { -h, h } } do
		local px, py = pix(c[1], c[2])
		table.insert(pts, `{r1(px)},{r1(py)}`)
	end
	table.insert(rings, `[{table.concat(pts, ",")}]`)
end
local plots = {}
for gx = -Landscape.RINGS, Landscape.RINGS do
	for gz = -Landscape.RINGS, Landscape.RINGS do
		-- (Not the hub, nor the spare cells beside it that aren't plots: shared/TownSquare.SPARE.)
		if (gx ~= 0 or gz ~= 0) and not TownSquare.spare(gx, gz) then
			local px, py = pix(gx * Landscape.PITCH, gz * Landscape.PITCH)
			table.insert(plots, `{r1(px)},{r1(py)}`)
		end
	end
end
-- (The straight roads between the plots: the ring roads' sides carried right across.)
local grid = {}
local hr = (Landscape.RINGS + 0.5) * Landscape.PITCH
for r = -Landscape.RINGS - 1, Landscape.RINGS do
	local h = (r + 0.5) * Landscape.PITCH
	local ax, ay = pix(h, -hr)
	local bx, by = pix(h, hr)
	table.insert(grid, `[{r1(ax)},{r1(ay)},{r1(bx)},{r1(by)}]`)
	ax, ay = pix(-hr, h)
	bx, by = pix(hr, h)
	table.insert(grid, `[{r1(ax)},{r1(ay)},{r1(bx)},{r1(by)}]`)
end

-- Velora: each building's footprint (four corners, its height, its colour), the parks, the
-- Raceway's arena (the blocks it takes, as one box) and the harbour's basin.
local function quad(u0: number, v0: number, u1: number, v1: number): string
	local pts = {}
	for _, c in { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } } do
		local wx, wz = Metro.toWorld(c[1], c[2])
		local px, py = pix(wx, wz)
		table.insert(pts, `{r1(px)},{r1(py)}`)
	end
	return table.concat(pts, ",")
end
local parks, lots = {}, {}
local arena = { math.huge, math.huge, -math.huge, -math.huge }
local U, V = Metro.U_LINES, Metro.V_LINES
for _, b in Metro.mapBlocks() do
	local u0, u1, v0, v1 = U[b.i], U[b.i + 1], V[b.j], V[b.j + 1]
	if b.park then
		table.insert(parks, `[{quad(u0 + 16, v0 + 16, u1 - 16, v1 - 16)}]`)
	end
	if b.arena then
		arena = { math.min(arena[1], u0), math.min(arena[2], v0), math.max(arena[3], u1), math.max(arena[4], v1) }
	end
	for _, l in b.lots do
		table.insert(lots, `[{quad(l.u - l.w / 2, l.v - l.d / 2, l.u + l.w / 2, l.v + l.d / 2)},{math.floor(l.h)},"{l.hex}","{b.district}"]`)
	end
end
local arenaQ = if arena[1] < math.huge then quad(arena[1] + 16, arena[2] + 16, arena[3] - 16, arena[4] - 16) else ""
local basin = Metro.harbourBasin()
local basinQ = quad(basin.u0, basin.v0, basin.u1, basin.v1)
-- (Which way the city's u and v run on the picture, for the buildings' shadows.)
local ox, oy = pix(Metro.toWorld(0, 0))
local ux, uy = pix(Metro.toWorld(100, 0))
local vx, vy = pix(Metro.toWorld(0, 100))
-- The highway from Downtown Highvale's corner out to Velora (drawn as the Warp map always has).
local hwy = {}
do
	local lines = Landscape.CITY_LINES
	local lo = math.min(lines[1], lines[#lines])
	local x0, z0 = Metro.toWorld(0, Metro.HIGHWAY_FROM)
	local x1, z1 = Metro.toWorld(0, Metro.V0)
	for _, c in { { lo, lo }, { x0, z0 }, { x1, z1 } } do
		local px, py = pix(c[1], c[2])
		table.insert(hwy, `{r1(px)},{r1(py)}`)
	end
end
local cityAxes = `{r1(ux - ox)},{r1(uy - oy)},{r1(vx - ox)},{r1(vy - oy)}`


-- The Hub's venues and the corner cells beside it (Kegan, 2026-12-21: the maps showed them as bare
-- grass): the Dragway's strip and grandstand, the Hub Circuit's lap, the stunt park and the soccer
-- pitch. Each a world box turned to pixels as four corners, the lap as a line.
local function box(x0: number, z0: number, x1: number, z1: number): string
	local pts = {}
	for _, c in { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } } do
		local px, py = pix(c[1], c[2])
		table.insert(pts, `{r1(px)},{r1(py)}`)
	end
	return `[{table.concat(pts, ",")}]`
end
-- (The Dragway's frame: +u = world -x, s runs toward world -z from the start line.)
local function dw(u0: number, u1: number, s0: number, s1: number): string
	return box(Dragway.SX - u0, Dragway.SZ - s0, Dragway.SX - u1, Dragway.SZ - s1)
end
local venues = {
	`"dragStrip":{dw(-Dragway.WALL, Dragway.WALL, -Dragway.PAD * 0.4, Dragway.END)}`,
	`"dragPad":{dw(-Dragway.WALL, Dragway.WALL, -130, Dragway.PAD)}`,
	`"dragStand":{dw(Dragway.GRAND.u0, Dragway.GRAND.u1, Dragway.GRAND.s0, Dragway.GRAND.s1)}`,
	`"dragPark":{dw(Dragway.PARK.u0, Dragway.PARK.u1, Dragway.PARK.s0, Dragway.PARK.s1)}`,
	`"dragPits":{dw(Dragway.PADDOCK.u0, Dragway.PADDOCK.u1, Dragway.PADDOCK.s0, Dragway.PADDOCK.s1)}`,
	`"dragLine":{dw(-Dragway.WALL, Dragway.WALL, -4, 4)}`,
	`"stunt":{box(StuntPark.CX - StuntPark.HALF, StuntPark.CZ - StuntPark.HALF, StuntPark.CX + StuntPark.HALF, StuntPark.CZ + StuntPark.HALF)}`,
	`"soccer":{box(SoccerField.CX - SoccerField.LEN / 2, SoccerField.CZ - SoccerField.WID / 2, SoccerField.CX + SoccerField.LEN / 2, SoccerField.CZ + SoccerField.WID / 2)}`,
}
do
	local lapPts = {}
	for _, q in HubCircuit.outline(4) do
		local px, py = pix(q[1], q[2])
		table.insert(lapPts, `{r1(px)},{r1(py)}`)
	end
	table.insert(venues, `"lap":[{table.concat(lapPts, ",")}]`)
	local ax, ay = pix(HubCircuit.START.x, HubCircuit.START.z - HubCircuit.EDGE)
	local bx, by = pix(HubCircuit.START.x, HubCircuit.START.z + HubCircuit.EDGE)
	table.insert(venues, `"lapStart":[{r1(ax)},{r1(ay)},{r1(bx)},{r1(by)}]`)
	table.insert(venues, `"lapHalf":{r1(HubCircuit.HALF / step)}`)
end

local out = {
	`\{"w":{W},"h":{H},"step":{r1(step)},`,
	`"pitch":{r1(Landscape.PITCH / step)},"hub":{r1(320 / step)},`,
	`"heights":[`,
}
local hs = table.create(#heights)
for k, h in heights do
	hs[k] = if h == -9999 then "null" else tostring(math.floor(h + 0.5))
end
table.insert(out, table.concat(hs, ","))
table.insert(out, `],"kinds":[{table.concat(kinds, ",")}],"fields":[{table.concat(fields, ",")}],`)
table.insert(out, `"roads":[{table.concat(roads, ",")}],"trees":[{table.concat(trees, ",")}],"farms":[{table.concat(farms, ",")}],`)
table.insert(out, `"rings":[{table.concat(rings, ",")}],"plots":[{table.concat(plots, ",")}],"grid":[{table.concat(grid, ",")}],"parks":[{table.concat(parks, ",")}],"lots":[{table.concat(lots, ",")}],"arena":[{arenaQ}],"basin":[{basinQ}],"cityAxes":[{cityAxes}],"highway":[{table.concat(hwy, ",")}],"venues":\{{table.concat(venues, ",")}}}`)
print(table.concat(out))
