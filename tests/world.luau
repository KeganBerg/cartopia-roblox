--!nocheck
-- Tests for server/World's plot layout: plots never overlap, the nearest come first, and every
-- position is found on the right plot.

local World = require("../src/server/World")
local TownSquare = require("../src/shared/TownSquare")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

return function(test)
	test("world: plots ring the hub, nearest first, far enough apart for a whole town", function()
		expectEq(World.COUNT, 20, "plots")
		local seen = {}
		for i = 0, World.COUNT - 1 do
			local x, z = World.originXZ(i)
			local key = `{x},{z}`
			assert(not seen[key], `plot {i} repeats {key}`)
			seen[key] = true
			assert(x ~= 0 or z ~= 0, "a plot on the hub")
			-- A full town reaches 560 studs from its middle: with a road between, no overlap.
			for j = 0, i - 1 do
				local px, pz = World.originXZ(j)
				assert(math.max(math.abs(x - px), math.abs(z - pz)) >= 1120 + World.ROAD_W, `plots {i} and {j} overlap`)
			end
		end
		local x0, z0 = World.originXZ(0)
		expectEq(math.abs(x0) + math.abs(z0), World.PITCH, "first plot is beside the hub")
		local x4, z4 = World.originXZ(4)
		expectEq(math.max(math.abs(x4), math.abs(z4)), 2 * World.PITCH, "fifth plot starts the second ring")
		for _, c in World.SPARE do
			expectEq(World.plotAtXZ(c[1] * World.PITCH, c[2] * World.PITCH), nil, "a spare cell by the hub")
			assert(not TownSquare.covers(c[1] * World.PITCH, c[2] * World.PITCH - 620), "no square on a spare cell")
		end
	end)

	test("world: a position is on the plot it's in", function()
		for i = 0, World.COUNT - 1 do
			local x, z = World.originXZ(i)
			expectEq(World.plotAtXZ(x + 500, z - 500), i, `plot {i}`)
		end
		expectEq(World.plotAtXZ(0, 0), nil, "the hub")
		expectEq(World.plotAtXZ(4000, 0), nil, "past the last ring")
	end)

	test("world: every town square sits between its town and the road, on the hub side", function()
		local verge = World.PITCH / 2 - (World.ROAD_W / 2 + 3)
		for i = 0, World.COUNT - 1 do
			local ox, oz = World.originXZ(i)
			local x0, x1, z0, z1 = TownSquare.rectXZ(ox, oz)
			local dx, dz = TownSquare.toHubXZ(ox, oz)
			-- Toward the hub: the gate's road (World.gate picks the same way).
			assert(math.abs(dx) + math.abs(dz) == 1, `square {i}: no way to the hub`)
			assert(math.abs(ox + dx * World.PITCH) + math.abs(oz + dz * World.PITCH) < math.abs(ox) + math.abs(oz), `square {i} faces away from the hub`)
			-- Outside the town's furthest land (+-560), inside the road's kerb.
			local lo, hi = if dx ~= 0 then x0 - ox else z0 - oz, if dx ~= 0 then x1 - ox else z1 - oz
			local near, far = math.min(math.abs(lo), math.abs(hi)), math.max(math.abs(lo), math.abs(hi))
			assert(near > 560, `square {i} reaches into its town`)
			assert(far <= verge + 0.01, `square {i} runs onto the road`)
			local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
			assert(TownSquare.covers(mx, mz), `square {i} not covered`)
			expectEq(World.plotAtXZ(mx, mz), i, `square {i}'s plot`)
		end
		assert(not TownSquare.covers(0, 0), "the hub")
		assert(not TownSquare.covers(World.PITCH, 0), "a town's middle")
	end)
end
