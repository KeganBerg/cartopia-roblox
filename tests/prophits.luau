--!nocheck
-- Tests for shared/PropHits, the hitboxes of the city's street models (client/CityProps): every
-- model the city, Downtown Highvale and the suburbs stand along their streets has fitted shapes
-- (or a solid box, or is a parked car, or is walked through on purpose), and no shape reaches
-- past the model you see (an invisible wall), nor floats clear of the ground.

local Metro = require("../src/shared/Metro")
local Downtown = require("../src/shared/Downtown")
local Landscape = require("../src/shared/Landscape")
local MetroEdge = require("../src/shared/MetroEdge")
local Catalog = require("../src/shared/Models/Catalog")
local PropHits = require("../src/shared/PropHits")

-- A model's bounds in its own frame: x0, x1, y0, y1, z0, z1 (every part's rotated box).
local function bounds(name)
	local m = Catalog.MODELS and Catalog.MODELS[name] or Catalog[name]
	assert(m, `no model {name}`)
	local b = { math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge }
	for _, p in m do
		if type(p) == "table" and type(p[2]) == "number" then
			local qx, qy, qz, qw = p[5], p[6], p[7], p[8]
			-- The rotation's rows, for the box's reach along each world axis.
			local r = {
				{ 1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy - qz * qw), 2 * (qx * qz + qy * qw) },
				{ 2 * (qx * qy + qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qx * qw) },
				{ 2 * (qx * qz - qy * qw), 2 * (qy * qz + qx * qw), 1 - 2 * (qx * qx + qy * qy) },
			}
			local half = { p[9] / 2, p[10] / 2, p[11] / 2 }
			local c = { p[2], p[3], p[4] }
			for a = 1, 3 do
				local e = math.abs(r[a][1]) * half[1] + math.abs(r[a][2]) * half[2] + math.abs(r[a][3]) * half[3]
				b[a * 2 - 1] = math.min(b[a * 2 - 1], c[a] - e)
				b[a * 2] = math.max(b[a * 2], c[a] + e)
			end
		end
	end
	return b
end

return function(test)
	test("prophits: every street model collides as fitted shapes, a box, or on purpose not at all", function()
		local all = Metro.props()
		for _, q in Downtown.props(Landscape) do
			table.insert(all, q)
		end
		for _, q in MetroEdge.props() do
			table.insert(all, q)
		end
		local missing = {}
		for _, p in all do
			if p.name ~= "car" and not p.box and not PropHits.HITS[p.name] and not PropHits.WALK[p.name] then
				missing[p.name] = true
			end
		end
		local list = {}
		for name in missing do
			table.insert(list, name)
		end
		table.sort(list)
		assert(#list == 0, `no hitbox for {table.concat(list, ", ")} (add it to shared/PropHits)`)
	end)

	test("prophits: no shape reaches past its model (no invisible walls) or hangs off the ground", function()
		local SLACK = 0.15
		for name in PropHits.HITS do
			local b = bounds(name)
			local foot = b[3]
			for i, h in PropHits.shapes(name, 1) do
				local x, y, z = h.at[1], h.at[2], h.at[3]
				local sx, sy, sz = h.size[1] / 2, h.size[2] / 2, h.size[3] / 2
				assert(x - sx >= b[1] - SLACK and x + sx <= b[2] + SLACK, `{name} shape {i} pokes out sideways (x {x - sx}..{x + sx} vs {b[1]}..{b[2]})`)
				assert(z - sz >= b[5] - SLACK and z + sz <= b[6] + SLACK, `{name} shape {i} pokes out front or back (z {z - sz}..{z + sz} vs {b[5]}..{b[6]})`)
				assert(y + sy <= b[4] + SLACK, `{name} shape {i} stands taller than the model`)
				assert(math.abs((y - sy) - foot) <= 0.85, `{name} shape {i} starts {y - sy}, the model's foot is {foot}`)
			end
		end
	end)

	test("prophits: every street model stands on the ground, none floats over the sidewalk", function()
		-- (The web's props stand on its 0.8-stud lot slab: set down by PropHits.FOOT.)
		local names = {}
		for _, list in { Metro.props(), Downtown.props(Landscape), MetroEdge.props() } do
			for _, p in list do
				if p.name ~= "car" then
					names[p.name] = true
				end
			end
		end
		for name in names do
			local m = Catalog.MODELS and Catalog.MODELS[name] or Catalog[name]
			if m then
				local foot = bounds(name)[3]
				local set = PropHits.FOOT[name] or 0
				assert(math.abs(math.max(foot, 0) - set) <= 0.05, `{name} stands {foot} over its origin but is set down {set} (shared/PropHits.FOOT)`)
			end
		end
	end)

	test("prophits: a lamp's pole collides, not the reach of its arm", function()
		-- (The mesh's box ran 3.6 studs out from the pole: an invisible wall over the kerb.)
		for _, h in PropHits.shapes("prop:lamp", 1) do
			assert(math.abs(h.at[3]) + h.size[3] / 2 <= 0.9, "lamp shape reaches out along the arm")
		end
	end)

	test("prophits: shapes scale with the prop", function()
		local one = PropHits.shapes("tree@1", 1)[1]
		local big = PropHits.shapes("tree@1", 1.5)[1]
		assert(math.abs(big.size[1] - one.size[1] * 1.5) < 1e-6 and math.abs(big.size[2] - one.size[2] * 1.5) < 1e-6, "tree trunk doesn't scale")
		assert(PropHits.shapes("car", 1) == nil, "cars keep their own parts")
	end)
end
