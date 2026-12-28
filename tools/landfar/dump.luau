--!strict
-- Dumps the countryside's far copy as a height and colour grid, for tools/models (the far land,
-- "horizon:landscape") and the preview tools:
--   luau tools/landfar/dump.luau -a <season> <meadow hex> > build/landfar.json
-- Every STEP studs over the band past the ring road (shared/Landscape, INNER to REACH): the
-- ground's height, and its colour averaged over the cell round the point (the ploughed rows'
-- stripes, roads and verges blend as they would seen from afar), in server/Landscape's terrain
-- colours. Also the countryside's trees, for their far copies.

local Landscape = require("../../src/shared/Landscape")
local MetroEdge = require("../../src/shared/MetroEdge")
local Desert = require("../../src/shared/Desert")
local Snowcrest = require("../../src/shared/Snowcrest")
local Valley = require("../../src/shared/LostValley")
local Gull = require("../../src/shared/Blackgull")
local SnowWoods = require("../../src/shared/SnowWoods")
local GroundBlend = require("../../src/shared/GroundBlend")
local Metro = require("../../src/shared/Metro")
local FarmProps = require("../../src/shared/FarmProps")
local Tunnel = require("./tunnel")
local RoadLook = require("../../src/shared/RoadLook")

local args = { ... }
local season = args[1] or "summer"
local meadowHex = args[2] or "#a9b793"
local STEP = 40

local function hex(h: string): { number }
	h = string.gsub(h, "#", "")
	return { tonumber(string.sub(h, 1, 2), 16) :: number, tonumber(string.sub(h, 3, 4), 16) :: number, tonumber(string.sub(h, 5, 6), 16) :: number }
end
local function mix(a: { number }, b: { number }, t: number): { number }
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
local meadow = hex(meadowHex)
-- server/Landscape colours(): keep in step.
local CROP = { spring = "#9ccc65", summer = "#d8bd62", fall = "#c99a4c", winter = "#c9b98a" }
local COLOURS: { [string]: { number } } = {
	Grass = meadow,
	Ground = if season == "winter" then hex("#85786a") else mix(meadow, hex("#6d5a45"), 0.55),
	Asphalt = hex(RoadLook.TERRAIN_HEX), -- (the Terrain's own road colour: it was #8a9097 here, darker than the roads)
	Pavement = hex("#d6d2c8"),
	Rock = hex(if season == "winter" then "#a4a6ab" else "#8a8580"),
	Slate = hex(if season == "winter" then "#b2b6bc" else "#9a948b"),
	LeafyGrass = hex(CROP[season] or CROP.summer),
	Mud = hex("#6b5038"),
	Sand = hex("#d9c9a0"),
	Snow = hex("#f4f7fa"),
	Sandstone = hex(Desert.COLOURS.Sandstone),
	Limestone = hex(Desert.COLOURS.Limestone),
	Salt = hex(Desert.COLOURS.Salt),
	Ice = hex(Snowcrest.COLOURS.Ice),
	Glacier = hex(Snowcrest.COLOURS.Glacier),
}
-- How each Terrain material LOOKS from afar, not the colour it's set to. Terrain draws its textures
-- over its colour and stays crisp and saturated at a distance, while this copy's plain parts are
-- washed pale by the Atmosphere (Studio, 2026-12-25: textured grey rock beside nearly white far
-- mountains; the desert's red ridge pastel where the far copy took over; a calibration row of
-- terrain patches beside same-colour plain slabs showed the slabs far paler, most of all the dark
-- and saturated ones). So the copy's colours are darkened and saturated: { value, saturation }.
local LOOK_FAR: { [string]: { number } } = {
	Rock = { 0.62, 1 },
	Slate = { 0.62, 1 },
	Asphalt = { 0.85, 1 },
	Ground = { 0.75, 1.15 },
	Mud = { 0.75, 1.15 },
	Grass = { 0.95, 1.1 },
	LeafyGrass = { 0.85, 1.2 },
	Pavement = { 0.95, 1 },
	Sand = { 1, 1.25 },
	Sandstone = { 0.82, 1.3 },
	Limestone = { 0.97, 1.2 },
}
for name, k in LOOK_FAR do
	local c = COLOURS[name]
	if c then
		local grey = (c[1] + c[2] + c[3]) / 3
		local out = {}
		for i = 1, 3 do
			out[i] = math.clamp((grey + (c[i] - grey) * k[2]) * k[1], 0, 255)
		end
		COLOURS[name] = out
	end
end

-- The Lost Valley's own colours (shared/LostValley: green whatever the season), the same way.
local LOST: { [string]: { number } } = table.clone(COLOURS)
for name, h in Valley.GROUND do
	local c, k = hex(h), LOOK_FAR[name] or { 1, 1 }
	local grey = (c[1] + c[2] + c[3]) / 3
	local out = {}
	for i = 1, 3 do
		out[i] = math.clamp((grey + (c[i] - grey) * k[2]) * k[1], 0, 255)
	end
	LOST[name] = out
end

-- The lake: open water, or in winter the ice server/Landscape lays over it (its Ice colour), so
-- past the Terrain's streaming the far copy doesn't show open blue water beyond the ice in a
-- straight line (Studio, 2026-12-21).
local WATER = hex(if season == "winter" then "#8fc8e8" else "#2f8fb5")

local R = Landscape.REACH
local INNER = Landscape.INNER
local n = math.ceil(R * 2 / STEP)
local x0 = -n * STEP / 2

-- The world's ground, the Lost Valley's near end included (shared/LostValley: the cliffs round it stand
-- a little inside the -x/+z corner).
local function lostAt(x: number, z: number): boolean
	return Valley.OPEN and Valley.near(x, z)
end
local function landAt(x: number, z: number): any
	return if lostAt(x, z) then Valley.sample(x, z) else Landscape.sample(x, z)
end
local function landMaterial(x: number, z: number, s: any, slope: number): string
	return if lostAt(x, z) then Valley.material(x, z, s, slope, season) else Landscape.material(x, z, s, slope, season)
end

local heights: { number } = {}
local colours: { number } = {}
-- Height and colour on a coarse grid; colour averaged over a 4 by 4 grid of samples in the cell.
local SUB = 4
for j = 0, n do
	local z = x0 + j * STEP
	for i = 0, n do
		local x = x0 + i * STEP
		local m = math.max(math.abs(x), math.abs(z))
		if m < INNER - STEP * 2 then
			table.insert(heights, -9999)
			table.insert(colours, 0)
			continue
		end
		local s = landAt(x, z)
		local dx = landAt(x + 6, z).h - landAt(x - 6, z).h
		local dz = landAt(x, z + 6).h - landAt(x, z - 6).h
		local slope = math.sqrt(dx * dx + dz * dz) / 12
		local sum = { 0, 0, 0 }
		for a = 0, SUB - 1 do
			for b = 0, SUB - 1 do
				local px = x + (a + 0.5) * STEP / SUB - STEP / 2
				local pz = z + (b + 0.5) * STEP / SUB - STEP / 2
				local ps = landAt(px, pz)
				local c: { number }
				if ps.h < Landscape.WATER - 0.5 and ps.lake < 1.25 then
					c = WATER
				else
					c = COLOURS[landMaterial(px, pz, ps, slope)] or meadow
				end
				sum[1] += c[1]
				sum[2] += c[2]
				sum[3] += c[3]
			end
		end
		local k = SUB * SUB
		local r, g, bl = math.floor(sum[1] / k + 0.5), math.floor(sum[2] / k + 0.5), math.floor(sum[3] / k + 0.5)
		table.insert(heights, math.floor(math.max(s.h, Landscape.WATER - 0.5) * 10 + 0.5) / 10)
		table.insert(colours, r * 65536 + g * 256 + bl)
	end
end

-- Kept under the real ground where the land is steep: the copy's facets run straight between
-- points STEP apart, so in front of a sheer cliff (the rim, the quarry's cut) a facet from the
-- cliff's foot to its top stood out of the ground as a pale sheet hiding the real rock (Kegan,
-- 2026-12-18: "Mine entrance is hidden by the snow"). Where a point's neighbours differ from it
-- by more than STEEP, it takes the lowest ground in the square STEP round it (sampled FINE
-- apart): every facet then lies under the ground it covers.
do
	local N = n + 1
	local STEEP, FINE = 10, 8
	local low = table.clone(heights)
	for j = 0, n do
		for i = 0, n do
			local k = j * N + i + 1
			local h = heights[k]
			if h == -9999 then
				continue
			end
			local steep = false
			for dj = -1, 1 do
				for di = -1, 1 do
					local ii, jj = i + di, j + dj
					if ii >= 0 and ii <= n and jj >= 0 and jj <= n then
						local q = heights[jj * N + ii + 1]
						if q ~= -9999 and math.abs(q - h) > STEEP then
							steep = true
						end
					end
				end
			end
			if steep then
				local x, z = x0 + i * STEP, x0 + j * STEP
				local m = h
				for a = -STEP, STEP, FINE do
					for b = -STEP, STEP, FINE do
						local ps = landAt(x + a, z + b)
						m = math.min(m, math.max(ps.h, Landscape.WATER - 0.5))
					end
				end
				low[k] = math.floor(m * 10 + 0.5) / 10
			end
		end
	end
	heights = low
end

-- Kept out of the Hollow Peak Tunnel (tools/landfar/tunnel.luau): the grid lowered under its road
-- along it, and the true mountain over it drawn again as a lid.
local lid = Tunnel.fit(heights, n, x0, STEP)

-- Kept out of the Lost Valley's tunnel too: where a facet of the copy would hang inside it (from the
-- low ground at the cliffs' foot up to their tops), that facet's corners drop under its floor. hs: a
-- grid's heights, false where it has none.
local function clearBore(at: any, hs: { any }, gx: number, gz: number, nx: number, nz: number, step: number)
	local T = at.TUNNEL
	for s = 0, T.len, 6 do
		local x, z, tx, tz = at.at(T, s)
		for _, side in { -20, 0, 20 } do
			local floor, roof = at.bore(x, z)
			local px, pz = x - tz * side, z + tx * side
			local i, j = math.floor((px - gx) / step), math.floor((pz - gz) / step)
			if not floor or not roof or i < 0 or j < 0 or i >= nx or j >= nz then
				continue
			end
			local W = nx + 1
			local ks = { j * W + i + 1, j * W + i + 2, (j + 1) * W + i + 1, (j + 1) * W + i + 2 }
			local lo, hi, whole = math.huge, -math.huge, true
			for _, k in ks do
				local h = hs[k]
				if not h or h == -9999 then
					whole = false
				else
					lo, hi = math.min(lo, h), math.max(hi, h)
				end
			end
			if whole and lo < roof + 4 and hi > floor - 6 then
				for _, k in ks do
					hs[k] = math.min(hs[k], math.floor(floor - 6))
				end
			end
		end
	end
end
-- (And out of the old prison road's, through the north cliffs: shared/Blackgull.)
local function clearTunnel(hs: { any }, gx: number, gz: number, nx: number, nz: number, step: number)
	if Valley.OPEN then
		clearBore(Valley, hs, gx, gz, nx, nz, step)
	end
	if Gull.OPEN then
		clearBore(Gull, hs, gx, gz, nx, nz, step)
	end
end
clearTunnel(heights, x0, x0, n, n, STEP)
-- And out of the way into the cliff lab (Landscape.LAB): facets from the cliff's foot to its top hung
-- across its tunnel, a pale sheet hiding the steel doors once the rock had opened.
do
	local L = Landscape.LAB
	local W = n + 1
	for j = 0, n - 1 do
		for i = 0, n - 1 do
			local x, z = x0 + i * STEP, x0 + j * STEP
			if x < L.x + L.HALF + 4 and x + STEP > L.x - L.HALF - 4 and z < L.back + 2 and z + STEP > L.face - 4 then
				for _, k in { j * W + i + 1, j * W + i + 2, (j + 1) * W + i + 1, (j + 1) * W + i + 2 } do
					if heights[k] ~= -9999 then
						heights[k] = math.min(heights[k], L.floor - 6)
					end
				end
			end
		end
	end
end

-- Softened: each point's colour blended with its neighbours' (a 3 by 3 weighted blur), so the
-- facets of a slope change colour gradually rather than in patches (rock, snow and grass meeting).
do
	local N = n + 1
	local out = table.clone(colours)
	for j = 1, n - 1 do
		for i = 1, n - 1 do
			local k = j * N + i + 1
			if heights[k] == -9999 then
				continue
			end
			local r, g, b, w = 0, 0, 0, 0
			for dj = -1, 1 do
				for di = -1, 1 do
					local q = (j + dj) * N + (i + di) + 1
					if heights[q] ~= -9999 then
						local c = colours[q]
						local wt = if di == 0 and dj == 0 then 4 elseif di == 0 or dj == 0 then 2 else 1
						r += (c // 65536) * wt
						g += ((c // 256) % 256) * wt
						b += (c % 256) * wt
						w += wt
					end
				end
			end
			out[k] = math.floor(r / w + 0.5) * 65536 + math.floor(g / w + 0.5) * 256 + math.floor(b / w + 0.5)
		end
	end
	colours = out
end

-- Velora City's outskirts past the world's edge (shared/MetroEdge), on a grid of their own
-- (world-aligned, ESTEP apart over their bounds): heights and colours as above, null away from
-- them; reaching a little under the city's ground and over the world's edge so no gap shows.
local ESTEP = 60
local edge = {}
do
	local B = MetroEdge.BOX
	local xs, zs = {}, {}
	for _, c in { { B.u0 - MetroEdge.OUT, B.v0 - MetroEdge.OUT }, { B.u1 + MetroEdge.OUT, B.v0 - MetroEdge.OUT }, { B.u0 - MetroEdge.OUT, B.v1 + MetroEdge.OUT }, { B.u1 + MetroEdge.OUT, B.v1 + MetroEdge.OUT } } do
		local wx, wz = Metro.toWorld(c[1], c[2])
		table.insert(xs, wx)
		table.insert(zs, wz)
	end
	local ex0 = math.floor(math.min(table.unpack(xs)) / ESTEP) * ESTEP
	local ez0 = math.floor(math.min(table.unpack(zs)) / ESTEP) * ESTEP
	local nx = math.ceil((math.max(table.unpack(xs)) - ex0) / ESTEP)
	local nz = math.ceil((math.max(table.unpack(zs)) - ez0) / ESTEP)
	local B2 = MetroEdge.BOX
	local function wanted(x: number, z: number): boolean
		if math.max(math.abs(x), math.abs(z)) < Landscape.REACH - 30 then
			return false
		end
		local u, v = Metro.toCity(x, z)
		local d = MetroEdge.boxDist(u, v)
		if d >= MetroEdge.OUT + ESTEP then
			return false
		end
		if d <= 0 then
			-- Inside the city's ground: only near its edge (under the ground, out of sight).
			local inset = math.min(u - B2.u0, B2.u1 - u, v - B2.v0, B2.v1 - v)
			return inset < ESTEP * 2
		end
		return true
	end
	-- Each point's height is the LOWEST ground within ESTEP of it (sampled every LOW_STEP, cached on
	-- that lattice), so every triangle between points lies under the real ground all across it: a
	-- point's own height let the coarse grid bridge over the roadside shops' pads, the frontage roads
	-- and the slip roads, and the far copy stood up through them in pale shards up close.
	local LOW_STEP = 10
	local lattice: { [number]: number } = {}
	local function groundAt(gx: number, gz: number): number
		local key = gx * 100003 + gz
		local h = lattice[key]
		if not h then
			h = MetroEdge.sample(gx * LOW_STEP, gz * LOW_STEP).h
			lattice[key] = h
		end
		return h
	end
	local function lowest(x: number, z: number): number
		local r = ESTEP // LOW_STEP
		local gx, gz = x // LOW_STEP, z // LOW_STEP
		local low = math.huge
		for a = -r, r + 1 do
			for b = -r, r + 1 do
				low = math.min(low, groundAt(gx + a, gz + b))
			end
		end
		return low
	end
	local eh, ec = {}, {}
	for j = 0, nz do
		local z = ez0 + j * ESTEP
		for i = 0, nx do
			local x = ex0 + i * ESTEP
			if not wanted(x, z) then
				table.insert(eh, "null")
				table.insert(ec, "0")
				continue
			end
			local s = MetroEdge.sample(x, z)
			local dx = MetroEdge.sample(x + 6, z).h - MetroEdge.sample(x - 6, z).h
			local dz = MetroEdge.sample(x, z + 6).h - MetroEdge.sample(x, z - 6).h
			local slope = math.sqrt(dx * dx + dz * dz) / 12
			local sum = { 0, 0, 0 }
			local k = 0
			for a = 0, 2 do
				for b = 0, 2 do
					local px = x + (a - 1) * ESTEP / 3
					local pz = z + (b - 1) * ESTEP / 3
					local ps = MetroEdge.sample(px, pz)
					local c = COLOURS[MetroEdge.material(px, pz, ps, slope, season)] or meadow
					sum[1] += c[1]
					sum[2] += c[2]
					sum[3] += c[3]
					k += 1
				end
			end
			table.insert(eh, tostring(math.floor(math.min(s.h, lowest(x, z)) * 10) / 10))
			table.insert(ec, tostring(math.floor(sum[1] / k + 0.5) * 65536 + math.floor(sum[2] / k + 0.5) * 256 + math.floor(sum[3] / k + 0.5)))
		end
	end
	local lots = {}
	for _, l in MetroEdge.lots() do
		-- (Its main walls, a little inside the real ones, and a low roof for a house.)
		local c = l.core
		local roof = if l.shop then 0 else math.max(0, (l.top - c[5]) * 0.3)
		table.insert(lots, string.format("[%.1f,%.1f,%.1f,%.4f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%d]", l.x, l.z, l.y, l.yaw, c[1], c[2], c[3] * 0.47, c[4] * 0.47, c[5] * 0.97, roof, if l.shop then 1 else 0))
	end
	local look = {}
	for kind, c in MetroEdge.FAR_LOOK do
		table.insert(look, string.format('"%s":["%s","%s"]', kind, c[1], c[2]))
	end
	table.insert(edge, string.format('"edge":{"step":%d,"x0":%d,"z0":%d,"nx":%d,"nz":%d,"h":[%s],"c":[%s],"lots":[%s],"look":{%s}}', ESTEP, ex0, ez0, nx, nz, table.concat(eh, ","), table.concat(ec, ","), table.concat(lots, ","), table.concat(look, ",")))
end

-- The Sundown Badlands past the +x/+z corner (shared/Desert), on a grid of their own the same way
-- (world-aligned, DSTEP apart over their box), null away from them and inside the world. Seen from
-- the desert's floor its far end is far past the Terrain's streaming: this is what shows there.
local DSTEP = 60
local desert = {}
do
	local B = Desert.BOX
	local xs, zs = {}, {}
	for _, c in { { B.u0, B.v0 }, { B.u1, B.v0 }, { B.u0, B.v1 }, { B.u1, B.v1 } } do
		local wx, wz = Desert.toWorld(c[1], c[2])
		table.insert(xs, wx)
		table.insert(zs, wz)
	end
	local dx0 = math.floor(math.min(table.unpack(xs)) / DSTEP) * DSTEP
	local dz0 = math.floor(math.min(table.unpack(zs)) / DSTEP) * DSTEP
	local nx = math.ceil((math.max(table.unpack(xs)) - dx0) / DSTEP)
	local nz = math.ceil((math.max(table.unpack(zs)) - dz0) / DSTEP)
	local dh, dc = {}, {}
	for j = 0, nz do
		local z = dz0 + j * DSTEP
		for i = 0, nx do
			local x = dx0 + i * DSTEP
			-- (From a little inside the world's edge, so no gap shows where the two grids meet.)
			if math.max(x, z) < Landscape.REACH - 30 or not Desert.near(x, z, DSTEP) then
				table.insert(dh, "null")
				table.insert(dc, "0")
				continue
			end
			local function at(px: number, pz: number): any
				-- (Just outside the box too, wherever it's past the world's edge: Landscape.sample out
				-- there still gives its rim's cliffs, 340 up, and the grid's outermost points stood
				-- as a row of thin red spikes along the desert's skyline, Studio 2026-12-26.)
				return if math.max(px, pz) > Landscape.REACH or Desert.near(px, pz, 0) then Desert.sample(px, pz, true) else Landscape.sample(px, pz)
			end
			local s = at(x, z)
			local ddx = at(x + 6, z).h - at(x - 6, z).h
			local ddz = at(x, z + 6).h - at(x, z - 6).h
			local slope = math.sqrt(ddx * ddx + ddz * ddz) / 12
			local sum = { 0, 0, 0 }
			local k = 0
			-- (Never over the real ground round it: the lowest of the cell's samples. Its colour is
			-- theirs averaged over the whole cell, so a lone patch of sand on a ledge doesn't show as a
			-- pale diamond on the far cliffs, Studio 2026-12-26.)
			local low = s.h
			for a = 0, 4 do
				for b = 0, 4 do
					local px = x + (a - 2) * DSTEP / 4
					local pz = z + (b - 2) * DSTEP / 4
					local ps = at(px, pz)
					low = math.min(low, ps.h)
					local mat = if Desert.inside(px, pz) then GroundBlend.desert(px, pz, ps, slope, season) else Landscape.material(px, pz, ps, slope, season)
					local c = COLOURS[mat] or meadow
					sum[1] += c[1]
					sum[2] += c[2]
					sum[3] += c[3]
					k += 1
				end
			end
			table.insert(dh, tostring(math.floor(low * 10) / 10))
			table.insert(dc, tostring(math.floor(sum[1] / k + 0.5) * 65536 + math.floor(sum[2] / k + 0.5) * 256 + math.floor(sum[3] / k + 0.5)))
		end
	end
	table.insert(desert, string.format('"desert":{"step":%d,"x0":%d,"z0":%d,"nx":%d,"nz":%d,"h":[%s],"c":[%s]}', DSTEP, dx0, dz0, nx, nz, table.concat(dh, ","), table.concat(dc, ",")))
end

-- Snowcrest Peaks past the +x/-z corner (shared/Snowcrest), on a grid of its own the same way.
local snow = {}
do
	local B = Snowcrest.BOX
	local xs, zs = {}, {}
	for _, c in { { B.u0, B.v0 }, { B.u1, B.v0 }, { B.u0, B.v1 }, { B.u1, B.v1 } } do
		local wx, wz = Snowcrest.toWorld(c[1], c[2])
		table.insert(xs, wx)
		table.insert(zs, wz)
	end
	local dx0 = math.floor(math.min(table.unpack(xs)) / DSTEP) * DSTEP
	local dz0 = math.floor(math.min(table.unpack(zs)) / DSTEP) * DSTEP
	local nx = math.ceil((math.max(table.unpack(xs)) - dx0) / DSTEP)
	local nz = math.ceil((math.max(table.unpack(zs)) - dz0) / DSTEP)
	local dh, dc = {}, {}
	for j = 0, nz do
		local z = dz0 + j * DSTEP
		for i = 0, nx do
			local x = dx0 + i * DSTEP
			-- (From a little inside the world's edge, so no gap shows where the two grids meet.)
			if math.max(x, -z) < Landscape.REACH - 30 or not Snowcrest.near(x, z, DSTEP) then
				table.insert(dh, "null")
				table.insert(dc, "0")
				continue
			end
			local function at(px: number, pz: number): any
				-- (Just outside the box too, as the desert's.)
				return if math.max(px, -pz) > Landscape.REACH or Snowcrest.near(px, pz, 0) then Snowcrest.sample(px, pz) else Landscape.sample(px, pz)
			end
			local s = at(x, z)
			local ddx = at(x + 6, z).h - at(x - 6, z).h
			local ddz = at(x, z + 6).h - at(x, z - 6).h
			local slope = math.sqrt(ddx * ddx + ddz * ddz) / 12
			local sum = { 0, 0, 0 }
			local k = 0
			-- (Never over the real ground round it: the lowest ground within a whole step, since each
			-- facet runs a full step to the next point; on the mountains' steep faces the lowest of the
			-- point's own cell still stood 40 studs proud, Studio 2026-12-26.)
			local low = s.h
			for a = -4, 4 do
				for b = -4, 4 do
					low = math.min(low, at(x + a * DSTEP / 4, z + b * DSTEP / 4).h)
				end
			end
			for a = 0, 2 do
				for b = 0, 2 do
					local px = x + (a - 1) * DSTEP / 3
					local pz = z + (b - 1) * DSTEP / 3
					local ps = at(px, pz)
					local mat = if Snowcrest.inside(px, pz) then Snowcrest.material(px, pz, ps, slope, season) else Landscape.material(px, pz, ps, slope, season)
					local c = COLOURS[mat] or meadow
					sum[1] += c[1]
					sum[2] += c[2]
					sum[3] += c[3]
					k += 1
				end
			end
			table.insert(dh, tostring(math.floor(low * 10) / 10))
			table.insert(dc, tostring(math.floor(sum[1] / k + 0.5) * 65536 + math.floor(sum[2] / k + 0.5) * 256 + math.floor(sum[3] / k + 0.5)))
		end
	end
	table.insert(snow, string.format('"snow":{"step":%d,"x0":%d,"z0":%d,"nx":%d,"nz":%d,"h":[%s],"c":[%s]}', DSTEP, dx0, dz0, nx, nz, table.concat(dh, ","), table.concat(dc, ",")))
end

-- The Lost Valley behind the -x/+z corner's cliffs (shared/LostValley), on a grid of its own the same
-- way, once it's open.
local lost = {}
if Valley.OPEN then
	local W = Valley.R + Valley.OUT + 110
	local dx0 = math.floor((Valley.X - W) / DSTEP) * DSTEP
	local dz0 = math.floor((Valley.Z - W) / DSTEP) * DSTEP
	local nx = math.ceil((Valley.X + W - dx0) / DSTEP)
	local nz = math.ceil((Valley.Z + W - dz0) / DSTEP)
	local dh: { any }, dc = {}, {}
	for j = 0, nz do
		local z = dz0 + j * DSTEP
		for i = 0, nx do
			local x = dx0 + i * DSTEP
			-- (Past the world's own grid, from a little inside its edge; the ring's round.)
			if math.max(-x, z) < Landscape.REACH - 30 or not Valley.near(x, z, DSTEP) then
				table.insert(dh, false)
				table.insert(dc, "0")
				continue
			end
			local s = Valley.sample(x, z)
			local ddx = Valley.sample(x + 6, z).h - Valley.sample(x - 6, z).h
			local ddz = Valley.sample(x, z + 6).h - Valley.sample(x, z - 6).h
			local slope = math.sqrt(ddx * ddx + ddz * ddz) / 12
			local low = s.h
			for a = -4, 4 do
				for b = -4, 4 do
					low = math.min(low, Valley.sample(x + a * DSTEP / 4, z + b * DSTEP / 4).h)
				end
			end
			local c = (if Valley.inward(x, z) > -120 then LOST else COLOURS)[Valley.material(x, z, s, slope, season)] or meadow
			table.insert(dh, math.floor(low * 10) / 10)
			table.insert(dc, tostring(math.floor(c[1] + 0.5) * 65536 + math.floor(c[2] + 0.5) * 256 + math.floor(c[3] + 0.5)))
		end
	end
	clearTunnel(dh, dx0, dz0, nx, nz, DSTEP)
	for k, h in dh do
		dh[k] = if h then tostring(h) else "null"
	end
	table.insert(lost, string.format('"lost":{"step":%d,"x0":%d,"z0":%d,"nx":%d,"nz":%d,"h":[%s],"c":[%s]},', DSTEP, dx0, dz0, nx, nz, table.concat(dh, ","), table.concat(dc, ",")))
end

local trees = {}
-- server/Landscape stands each real tree 1.5 studs into its slope, and the export sinks every far
-- tree 6 with the land: raised by the difference, a far copy sits exactly inside its real tree (4.5
-- lower, its narrower lowest tier showed as a dark cone under the real boughs up close).
local REAL_BASE = 4.5
-- No far copy of a tree that players can drive up to (the suburbs, the roadside stop, the highway
-- past the world's edge, within CLOSE): up close the far copy showed through or round the real tree
-- (and alone, before the server had built the real ones) as pale shards. Seen from afar those trees
-- are the real ones by then (they're inside the streaming radius whenever the view is close).
local CLOSE = 150
local function closeBy(x: number, z: number): boolean
	local u, v = Metro.toCity(x, z)
	if math.abs(u) < Metro.HIGHWAY_HALF + CLOSE + 60 and v > Metro.HIGHWAY_FROM - CLOSE and v < Metro.V0 then
		return true
	end
	for a = 0, 8 do
		local r = if a == 0 then 0 else CLOSE
		local px, pz = x + r * math.cos(a * math.pi / 4), z + r * math.sin(a * math.pi / 4)
		if MetroEdge.reachable(px, pz) then
			return true
		end
	end
	return false
end
for _, t in MetroEdge.trees(season) do
	if closeBy(t[1], t[2]) then
		continue
	end
	table.insert(trees, string.format("[%d,%d,%.1f,\"%s\",%.2f]", math.floor(t[1]), math.floor(t[2]), t[3] + REAL_BASE, t[4], t[5]))
end
-- Snowcrest Peaks' pinewoods (shared/SnowWoods: client/Farmland stands them in the snow), raised
-- by the 6 studs the export sinks every far tree, like the fields' trees below.
for _, t in SnowWoods.trees() do
	table.insert(trees, string.format("[%d,%d,%.1f,\"pine\",%.2f]", math.floor(t[1]), math.floor(t[2]), t[3] + 6, t[4] / 17.5))
end
for _, t in Landscape.trees(season) do
	table.insert(trees, string.format("[%d,%d,%.1f,\"%s\",%.2f]", math.floor(t[1]), math.floor(t[2]), t[3] + REAL_BASE, t[4], t[5]))
end
-- The fields' hedgerow, copse and knoll trees (FarmProps.cell; client/Farmland draws them only
-- within about 1,000 studs), so they don't pop in either. They're the towns' own pine and oak
-- (client/TownTrees), like the countryside's, so their far copies are drawn the same way: at
-- their foot, the towns' size times sc. (Client/Farmland stands them right on the ground, so
-- raised by the 6 studs the export sinks every far tree: exactly inside the real one.)
do
	local SUNK = 6
	local CELL = FarmProps.CELL
	local n = math.ceil(R / CELL)
	for ix = -n, n - 1 do
		for iz = -n, n - 1 do
			local m = math.max(math.abs((ix + 0.5) * CELL), math.abs((iz + 0.5) * CELL))
			if m < INNER - CELL or m > R + CELL then
				continue
			end
			for _, p in FarmProps.cell(Landscape, ix, iz, season) do
				if p.lod == "both" and p.s == "Model" then
					table.insert(trees, string.format("[%d,%d,%.1f,\"%s\",%.2f]", math.floor(p.u), math.floor(p.v), p.y + SUNK, p.tree, p.sc))
				end
			end
		end
	end
end

local hs = {}
for i, h in heights do
	hs[i] = if h == -9999 then "null" else tostring(h)
end
local cs = {}
for i, c in colours do
	cs[i] = tostring(c)
end
-- The pure colours (each material's, and the water's), for the export to snap each facet to the
-- nearest of them or of an even mix of two (so mixed slopes don't come out pink or olive).
local pure = {}
for name, c in COLOURS do
	table.insert(pure, string.format('"%s":%d', name, math.floor(c[1] + 0.5) * 65536 + math.floor(c[2] + 0.5) * 256 + math.floor(c[3] + 0.5)))
end
table.insert(pure, string.format('"Water":%d', WATER[1] * 65536 + WATER[2] * 256 + WATER[3]))
local lids = {}
for _, f in lid do
	table.insert(lids, string.format("[%d,%d,%d,%.1f,%.1f,%.1f]", f[1], f[2], f[3], f[4], f[5], f[6]))
end
local B = Tunnel.BARE
local bare = string.format('{"x0":%.3f,"z0":%.3f,"ax":%.6f,"az":%.6f,"cx":%.6f,"cz":%.6f,"s0":%.1f,"s1":%.1f,"c":%.1f}', B.x0, B.z0, B.ax, B.az, B.cx, B.cz, B.s0, B.s1, B.c)
print(string.format('{%s,%s,%s,%s"step":%d,"x0":%d,"n":%d,"inner":%d,"reach":%d,"season":"%s","pure":{%s},"h":[%s],"c":[%s],"lid":[%s],"bare":%s,"trees":[%s]}', edge[1], desert[1], snow[1], lost[1] or "", STEP, x0, n, INNER, R, season, table.concat(pure, ","), table.concat(hs, ","), table.concat(cs, ","), table.concat(lids, ","), bare, table.concat(trees, ",")))
