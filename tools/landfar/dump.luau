--!strict
-- Dumps the countryside's far copy as a height and colour grid, for tools/models (the far land,
-- "horizon:landscape") and the preview tools:
--   luau tools/landfar/dump.luau -a <season> <meadow hex> > build/landfar.json
-- Every STEP studs over the band past the ring road (shared/Landscape, INNER to REACH): the
-- ground's height, and its colour averaged over the cell round the point (the ploughed rows'
-- stripes, roads and verges blend as they would seen from afar), in server/Landscape's terrain
-- colours. Also the countryside's trees, for their far copies.

local Landscape = require("../../src/shared/Landscape")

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
	Ground = mix(meadow, hex("#6d5a45"), 0.55),
	Asphalt = hex("#8a9097"),
	Pavement = hex("#d6d2c8"),
	Rock = hex("#8a8580"),
	LeafyGrass = hex(CROP[season] or CROP.summer),
	Mud = hex("#6b5038"),
	Sand = hex("#d9c9a0"),
	Snow = hex("#f4f7fa"),
}
local WATER = hex("#2f8fb5")

local R = Landscape.REACH
local INNER = Landscape.INNER
local n = math.ceil(R * 2 / STEP)
local x0 = -n * STEP / 2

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
		local s = Landscape.sample(x, z)
		local dx = Landscape.sample(x + 6, z).h - Landscape.sample(x - 6, z).h
		local dz = Landscape.sample(x, z + 6).h - Landscape.sample(x, z - 6).h
		local slope = math.sqrt(dx * dx + dz * dz) / 12
		local sum = { 0, 0, 0 }
		for a = 0, SUB - 1 do
			for b = 0, SUB - 1 do
				local px = x + (a + 0.5) * STEP / SUB - STEP / 2
				local pz = z + (b + 0.5) * STEP / SUB - STEP / 2
				local ps = Landscape.sample(px, pz)
				local c: { number }
				if ps.h < Landscape.WATER - 0.5 and ps.lake < 1.25 then
					c = WATER
				else
					c = COLOURS[Landscape.material(px, pz, ps, slope, season)] or meadow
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

local trees = {}
for _, t in Landscape.trees(season) do
	table.insert(trees, string.format("[%d,%d,%.1f,\"%s\",%.2f]", math.floor(t[1]), math.floor(t[2]), t[3], t[4], t[5]))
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
print(string.format('{"step":%d,"x0":%d,"n":%d,"inner":%d,"reach":%d,"season":"%s","pure":{%s},"h":[%s],"c":[%s],"trees":[%s]}', STEP, x0, n, INNER, R, season, table.concat(pure, ","), table.concat(hs, ","), table.concat(cs, ","), table.concat(trees, ",")))
