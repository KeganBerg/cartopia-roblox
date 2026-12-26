-- Every piece drawn at Snowcrest Peaks by where it stands, for tests/snowglobes and tests/snowquests:
-- around(x, z) the pieces near a spot, inside(b, x, z, pad) whether the spot is within one's plan.
local CELL = 16
local grid = {}
local function key(i, j)
	return i * 100000 + j
end
for _, name in { "SnowTown", "SnowPlaces", "SnowLifts", "SnowSlopes", "IceRaces", "SnowLake", "SnowLeapSite", "ValePlaces", "SnowWoods" } do
	for _, sp in require(`../src/shared/{name}`).spots("winter") do
		local c, sn = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
		for _, p in sp.pieces or sp.make() do
			if p.lod ~= "mid" and (p.t or 0) <= 0.9 and math.abs(p.rx or 0) <= 0.6 and (p.s == "Cylinder" or math.abs(p.rz or 0) <= 0.6) then
				local w, h, d = p.w or 1, p.h or 1, p.d or 1
				local circle = nil
				if p.s == "Cylinder" and math.abs(math.abs(p.rz or 0) - math.pi / 2) < 0.15 then
					h, circle = w, d / 2
				elseif p.s == "Ball" then
					circle = math.max(w, d) / 2
				end
				local x, z = sp.x + p.u * c + p.v * sn, sp.z - p.u * sn + p.v * c
				local y = sp.y - 0.6 + p.y
				local yaw = (sp.yaw or 0) + (p.ry or 0)
				local b = { x = x, z = z, lo = y - h / 2, hi = y + h / 2, c = math.cos(yaw), s = math.sin(yaw), hw = w / 2, hd = d / 2, circle = circle, n = p.n, solid = p.solid }
				local r = (circle or math.sqrt(w * w + d * d) / 2) + 2
				for i = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
					for j = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
						grid[key(i, j)] = grid[key(i, j)] or {}
						table.insert(grid[key(i, j)], b)
					end
				end
			end
		end
	end
end
local function around(x, z)
	return grid[key(math.floor(x / CELL), math.floor(z / CELL))] or {}
end
local function inside(b, x, z, pad)
	if b.circle then
		return (x - b.x) ^ 2 + (z - b.z) ^ 2 <= (b.circle + pad) ^ 2
	end
	local dx, dz = x - b.x, z - b.z
	return math.abs(dx * b.c - dz * b.s) <= b.hw + pad and math.abs(dx * b.s + dz * b.c) <= b.hd + pad
end

return { around = around, inside = inside }
