--!nocheck
-- Drives every connecting road's lanes over the ground and the solid floors tools/check/roadblocks.luau
-- found (run by tools/check/roadblocks.mjs), and writes every ledge a car would hit and every hole it
-- would fall through:
--
--   lune run tools/check/roadfloors.luau segs.json out.json a.json.floors b.json.floors ...
--
-- (Two roads that met at different heights left ledges up to 1.7 studs across the asphalt until
-- 2026-12-28; Landscape.road eases them into each other.)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Route = require("../../src/shared/WorldRoute")
local Land = require("../../src/shared/Landscape")
local Metro = require("../../src/shared/Metro")
local Edge = require("../../src/shared/MetroEdge")
local Gull = require("../../src/shared/Blackgull")

local CELL = 40
local STEP = 2 -- studs between looks
local LEDGE = 0.8 -- a rise or drop over STEP that jolts a car (the steepest road climbs 0.5 over it)
local HOLE = 2.2 -- the floor this far under the road
local CLIMB = 1.3 -- a floor up to this far over the road is driven onto; higher is a wall or a roof

local segs = serde.decode("json", fs.readFile(process.args[1]))
-- Each floor: { x, y, z, right xyz, up xyz, look xyz, w, h, d }.
local grid = {}
local count = 0
for i = 3, #process.args do
	for _, b in serde.decode("json", fs.readFile(process.args[i])) do
		count += 1
		local w, h, d = b[13] / 2, b[14] / 2, b[15] / 2
		local rx = math.abs(b[4]) * w + math.abs(b[7]) * h + math.abs(b[10]) * d
		local rz = math.abs(b[6]) * w + math.abs(b[9]) * h + math.abs(b[12]) * d
		for cx = math.floor((b[1] - rx) / CELL), math.floor((b[1] + rx) / CELL) do
			for cz = math.floor((b[3] - rz) / CELL), math.floor((b[3] + rz) / CELL) do
				local k = cx * 100000 + cz
				grid[k] = grid[k] or {}
				table.insert(grid[k], b)
			end
		end
	end
end

-- The top of a box straight up from (x, z), or nil beside it.
local function topOf(b, x: number, z: number): number?
	local lo, hi = -math.huge, math.huge
	for a = 0, 2 do
		local ux, uy, uz, half = b[4 + a * 3], b[5 + a * 3], b[6 + a * 3], b[13 + a] / 2
		local o = (x - b[1]) * ux + (z - b[3]) * uz
		if math.abs(uy) < 1e-6 then
			if math.abs(o) > half + 0.01 then
				return nil
			end
		else
			local p, q = (-half - o) / uy, (half - o) / uy
			lo, hi = math.max(lo, math.min(p, q)), math.min(hi, math.max(p, q))
		end
	end
	return if lo > hi then nil else hi + b[2]
end

-- What a car on the road (at y there) stands on.
local function floorAt(road: string, x: number, z: number, y: number): number
	local best = -math.huge
	if math.max(math.abs(x), math.abs(z)) > Land.INNER and not Metro.inside(x, z) and not Edge.solid(x, z, 3) then
		local g = if road == "blackgull road" then Gull.sample(x, z).h else Route.ground(x, z)
		if g < y + 3 then
			best = g
		end
		local bore = Land.bore(x, z)
		if bore and bore > best and bore < y + 3 then
			best = bore
		end
	end
	for _, b in grid[math.floor(x / CELL) * 100000 + math.floor(z / CELL)] or {} do
		local t = topOf(b, x, z)
		if t and t > best and t < y + CLIMB then
			best = t
		end
	end
	return best
end

local found = {} -- the worst of each kind in each 100-stud square of each road
local function add(kind: string, road: string, v: number, x: number, z: number)
	local key = `{kind} {road} {math.floor(x / 100)},{math.floor(z / 100)}`
	if not found[key] or math.abs(found[key].by) < math.abs(v) then
		found[key] = { kind = kind, road = road, by = v, x = x, z = z }
	end
end
for _, s in segs do
	local dx, dy, dz = s[4] - s[1], s[5] - s[2], s[6] - s[3]
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 0.1 then
		continue
	end
	for _, o in { -0.75, -0.35, 0.35, 0.75 } do
		local last = nil
		for k = 0, math.floor(len / STEP) do
			local f = math.min(1, k * STEP / len)
			local x = s[1] + dx * f - dz / len * o * s[7]
			local z = s[3] + dz * f + dx / len * o * s[7]
			local y = s[2] + dy * f
			local h = floorAt(s[8], x, z, y)
			if h < y - HOLE then
				add("hole", s[8], math.max(h - y, -999), x, z)
				last = nil
			else
				if last and math.abs(h - last) > LEDGE then
					add("ledge", s[8], h - last, x, z)
				end
				last = h
			end
		end
	end
end
local out = {}
for _, f in found do
	table.insert(out, f)
end
fs.writeFile(process.args[2], serde.encode("json", out))
print(`{#segs} pieces of road over {count} floors: {#out} ledges and holes`)
