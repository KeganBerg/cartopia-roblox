--!nocheck
-- Tests for shared/TownLink: every town's spur meets its land and the world road beside its town
-- square, and the lane in finds the town's roads round its buildings.

local World = require("../src/server/World")
local TownSquare = require("../src/shared/TownSquare")
local TownLink = require("../src/shared/TownLink")

local function overlaps(a0, a1, b0, b1)
	return a0 < b1 and b0 < a1
end

-- The starting town's roads: a ring round tiles 2..21 (as the web game's START_ROADS lay them out
-- near enough for these tests).
local function ring(lo, hi)
	local out = {}
	for i = lo, hi do
		table.insert(out, `{i},{lo}`)
		table.insert(out, `{i},{hi}`)
		if i > lo and i < hi then
			table.insert(out, `{lo},{i}`)
			table.insert(out, `{hi},{i}`)
		end
	end
	return out
end

local function at(k)
	local x, z = string.match(k, "^(-?%d+),(-?%d+)$")
	return tonumber(x), tonumber(z)
end

return function(test)
	test("townlink: each spur runs from the town's land to its road, beside the square", function()
		for i = 0, World.COUNT - 1 do
			local ox, oz = World.originXZ(i)
			local x0, x1, z0, z1 = TownLink.rectXZ(ox, oz)
			local sx0, sx1, sz0, sz1 = TownSquare.rectXZ(ox, oz)
			assert(not (overlaps(x0, x1, sx0, sx1) and overlaps(z0, z1, sz0, sz1)), `spur {i} runs over its square`)
			local ax, az, bx, bz, dx, dz = TownLink.spurXZ(ox, oz)
			-- Starts on the land's edge, ends on the road (World.gate's road, toward the hub).
			local near = (ax - ox) * dx + (az - oz) * dz
			assert(math.abs(near - 560) < 0.01, `spur {i} misses the land`)
			local along = (bx - ox) * dx + (bz - oz) * dz
			assert(math.abs(along - (World.PITCH / 2 - World.ROAD_W / 2)) < 0.01, `spur {i} misses the road`)
			assert(TownLink.covers((ax + bx) / 2, (az + bz) / 2), `spur {i} not covered`)
			-- The entry tile is a land tile on the spur's line.
			local entry = TownLink.entry(ox, oz)
			local ex, ez = at(entry)
			assert(ex >= TownLink.LO and ex <= TownLink.HI and ez >= TownLink.LO and ez <= TownLink.HI, `entry {i} off the land`)
			local cx, cz = (ex - 11.5) * 20 + ox, (ez - 11.5) * 20 + oz
			assert(math.abs((cx - ax) * dx + (cz - az) * dz + 10) < 0.01, `entry {i} not at the land's edge`)
			assert(math.abs((cx - ax) * dz - (cz - az) * dx) < 0.01, `entry {i} off the spur's line`)
		end
	end)

	test("townlink: the lane joins the town's nearest road, straight where it can", function()
		for i = 0, World.COUNT - 1 do
			local ox, oz = World.originXZ(i)
			local roads = ring(2, 21)
			local lane = TownLink.tiles(ox, oz, roads, {})
			assert(#lane > 0, `town {i}: no lane`)
			local entry = TownLink.entry(ox, oz)
			assert(lane[1] == entry, `town {i}: lane starts at {lane[1]}, not {entry}`)
			-- Each step one tile on, ending next to a road.
			for j = 2, #lane do
				local ax, az = at(lane[j - 1])
				local bx, bz = at(lane[j])
				assert(math.abs(ax - bx) + math.abs(az - bz) == 1, `town {i}: lane jumps`)
			end
			local lx, lz = at(lane[#lane])
			local set = {}
			for _, k in roads do
				set[k] = true
			end
			local next = set[`{lx + 1},{lz}`] or set[`{lx - 1},{lz}`] or set[`{lx},{lz + 1}`] or set[`{lx},{lz - 1}`]
			assert(next, `town {i}: lane ends away from the roads`)
			-- Straight in: a starting ring needs one line of tiles, no bends.
			local fx, fz = at(lane[1])
			assert(fx == lx or fz == lz, `town {i}: lane bends with nothing in its way`)
		end
	end)

	test("townlink: the lane goes round buildings, and stops when the town's road meets the spur", function()
		local ox, oz = World.originXZ(0)
		local roads = ring(2, 21)
		local straight = TownLink.tiles(ox, oz, roads, {})
		-- A building on the straight way in.
		local blocked = { [straight[3]] = true }
		local round = TownLink.tiles(ox, oz, roads, blocked)
		assert(#round > 0, "no way round")
		for _, k in round do
			assert(not blocked[k], "lane over a building")
		end
		-- The town's own road out to the spur: nothing to add.
		local more = table.clone(roads)
		for _, k in straight do
			table.insert(more, k)
		end
		local expectEmpty = TownLink.tiles(ox, oz, more, {})
		assert(#expectEmpty == 0, "lane drawn over the town's own road")
		assert(#TownLink.tiles(ox, oz, {}, {}) == 0, "lane with no roads to join")
		-- Walled in: no lane.
		local entry = TownLink.entry(ox, oz)
		assert(#TownLink.tiles(ox, oz, roads, { [entry] = true }) == 0, "lane through a building")
	end)

	test("townlink: blockedOf turns buildings and skips stored ones", function()
		local defs = { shop = { w = 2, h = 1 } }
		local b = TownLink.blockedOf({ { def = "shop", x = 3, z = 4, rot = 1 }, { def = "shop", x = 9, z = 9, stored = true } }, function(d)
			return defs[d]
		end)
		assert(b["3,4"] and b["3,5"] and not b["4,4"], "turned footprint")
		assert(not b["9,9"], "stored building blocks")
	end)
end
