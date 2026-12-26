-- shared/MeadowLand: the rolling meadow inside the ring road (server/MeadowGround lays it,
-- client/MeadowProps stands things on it).
return function(test)
	local M = require("../src/shared/MeadowLand")
	local RoadClear = require("../src/shared/RoadClear")
	local TownSquare = require("../src/shared/TownSquare")
	local TownLink = require("../src/shared/TownLink")

	test("meadow: the ground stays gentle, under the flat parts at its edges, in range", function()
		local seen = { winter = {}, summer = {} }
		local steep = 0
		for _, season in { "winter", "summer" } do
			for x = -3400, 3400, 37 do
				for z = -3400, 3400, 53 do
					if M.inSpot(x, z, 4) then
						continue -- (the fun spots' own shapes: tested below)
					end
					local top, mat = M.surface(x, z, season, 99, 99)
					seen[season][mat] = true
					assert(top > M.SINK - 0.01 and top < 7, `{season} top {top} at {x},{z}`)
					local edge = M.surface(x, z, season, 0, 99)
					assert(math.abs(edge - M.SINK) < 1e-6, `edge not sunk at {x},{z}: {edge}`)
					local next = M.surface(x + 4, z, season, 99, 99)
					if math.abs(next - top) > 1.6 then
						steep += 1
					end
				end
			end
		end
		assert(steep == 0, `{steep} steep steps`)
		for _, m in { "Snow", "Ice", "Path" } do
			assert(seen.winter[m], `winter has no {m}`)
		end
		-- (No bare-earth patches out in the winter snow: only the fire circles', left out here.)
		-- (Nor grass: from the town view its blots spoiled the snow.)
		assert(not seen.winter.Earth and not seen.winter.Grass, "bare earth or grass in the winter snow")
		assert(not seen.summer.Snow and not seen.summer.Ice, "snow out of winter")
	end)

	test("meadow: no drift piles up against things standing on it", function()
		for x = -3000, 3000, 101 do
			for z = -3000, 3000, 97 do
				if M.inSpot(x, z, 4) then
					continue
				end
				local flat = M.surface(x, z, "winter", 99, 0)
				assert(flat < 2.2, `drift against a post at {x},{z}: {flat}`)
			end
		end
	end)

	test("meadow: paths loop every town and the hub, and their spurs miss town squares", function()
		assert(#M.PATHS >= 25 + 24 * 3, `only {#M.PATHS} paths`)
		for gx = -2, 2 do
			for gz = -2, 2 do
				if gx == 0 and gz == 0 then
					continue
				end
				local cx, cz = gx * RoadClear.PITCH, gz * RoadClear.PITCH
				local sx0, sx1, sz0, sz1 = TownSquare.rectXZ(cx, cz)
				local lx0, lx1, lz0, lz1 = TownLink.rectXZ(cx, cz)
				for _, p in M.PATHS do
					if not M.SPOKES[p] then
						continue
					end
					for _, q in p do
						local x, z = q[1], q[2]
						assert(not (x > sx0 and x < sx1 and z > sz0 and z < sz1), `path through the town square at {x},{z}`)
						assert(not (x > lx0 and x < lx1 and z > lz0 and z < lz1), `path down the spur road at {x},{z}`)
					end
				end
			end
		end
		-- Nearest-path lookups agree with a brute-force search.
		for _, at in { { 900, -150 }, { 1400 - 470, 1400 }, { 0, -430 }, { 2100, 2100 } } do
			local best = math.huge
			for _, p in M.PATHS do
				for k = 1, #p - 1 do
					local a, b = p[k], p[k + 1]
					local vx, vz = b[1] - a[1], b[2] - a[2]
					local t = math.clamp(((at[1] - a[1]) * vx + (at[2] - a[2]) * vz) / (vx * vx + vz * vz), 0, 1)
					best = math.min(best, math.sqrt((a[1] + vx * t - at[1]) ^ 2 + (a[2] + vz * t - at[2]) ^ 2))
				end
			end
			assert(math.abs(M.pathDistance(at[1], at[2], 1e5) - math.min(best, 1e5)) < 1e-6, `pathDistance at {at[1]},{at[2]}`)
		end
	end)

	test("meadow: things stand off roads, paths and attractions, the same every time", function()
		local C = M.CELL
		local n, kinds = 0, {}
		local lim = math.floor(M.REACH / C)
		for ix = -lim, lim do
			for iz = -lim, lim do
				local a = M.cell(ix, iz, "winter")
				local b = M.cell(ix, iz, "winter")
				assert(#a == #b, "not the same twice")
				for i, p in a do
					assert(p.x == b[i].x and p.z == b[i].z and p.kind == b[i].kind, "not the same twice")
					assert(not RoadClear.blocked(p.x, p.z, 8), `{p.kind} on a road at {p.x},{p.z}`)
					assert(math.max(math.abs(p.x), math.abs(p.z)) < M.REACH, `{p.kind} past the ring road`)
					assert(M.pathDistance(p.x, p.z, 20) > M.PATH_HALF + 2.9, `{p.kind} on a path at {p.x},{p.z}`)
					n += 1
					kinds[p.kind] = (kinds[p.kind] or 0) + 1
				end
				for _, p in M.cell(ix, iz, "summer") do
					assert(p.kind ~= "snowman" and p.kind ~= "sled", `{p.kind} out of winter`)
				end
			end
		end
		for _, k in { "bench", "fence", "snowman", "sled", "rocks" } do
			assert((kinds[k] or 0) > 50, `only {kinds[k] or 0} {k}`)
		end
		assert(n < 6000, `{n} things: too many`)
	end)
	test("meadow: a sled hill, a campfire and a pond round every town and the hub, on open meadow", function()
		local count = {}
		for _, s in M.SPOTS do
			count[s.kind] = (count[s.kind] or 0) + 1
		end
		for _, kind in { "hill", "pond", "fire" } do
			assert(count[kind] == 24, `{count[kind] or 0} {kind}s (24 cells round the hub, less the Hub Circuit's, and the hub)`)
		end
		-- Each town has one of each, near it (in the frame round its land).
		for gx = -2, 2 do
			for gz = -2, 2 do
				local cx, cz = gx * RoadClear.PITCH, gz * RoadClear.PITCH
				-- (The Hub Circuit takes all of its cell: none there.)
				local circuit = gx == -1 and gz == 1
				local has = {}
				for _, s in M.SPOTS do
					if math.max(math.abs(s.x - cx), math.abs(s.z - cz)) < RoadClear.PITCH / 2 then
						has[s.kind] = (has[s.kind] or 0) + 1
					end
				end
				for _, kind in { "hill", "pond", "fire" } do
					assert(has[kind] == (if circuit then nil else 1), `plot {gx},{gz} has {has[kind] or 0} {kind}s`)
				end
			end
		end
		-- Their ground is off every road, path and attraction (checked finely, edge to edge).
		local H = M.HILL
		for _, s in M.SPOTS do
			local pts = {}
			if s.kind == "hill" then
				for a = H.BACK, H.RUN, 4 do
					for b = -H.FOOT, H.FOOT, 4 do
						table.insert(pts, { s.x + s.fx * a - s.fz * b, s.z + s.fz * a + s.fx * b })
					end
				end
			else
				local R = if s.kind == "pond" then M.POND_R + 4 else M.FIRE_R + 4
				for k = 0, 35 do
					local t = k / 36 * math.pi * 2
					table.insert(pts, { s.x + math.cos(t) * R, s.z + math.sin(t) * R })
				end
			end
			for _, q in pts do
				assert(M.open(q[1], q[2], 2), `{s.kind} {s.i} on a road or attraction at {q[1]},{q[2]}`)
				assert(M.pathDistance(q[1], q[2], 20) > M.PATH_HALF + 2, `{s.kind} {s.i} on a path at {q[1]},{q[2]}`)
			end
		end
		-- No ponds out of winter, and nothing in the meadow's props stands on a spot.
		for _, s in M.spots("summer") do
			assert(s.kind ~= "pond", "a pond out of winter")
		end
		for _, season in { "winter", "summer" } do
			for ix = -30, 29 do
				for iz = -30, 29 do
					for _, p in M.cell(ix, iz, season) do
						assert(not M.inSpot(p.x, p.z, 0), `a {p.kind} on a fun spot at {p.x},{p.z}`)
					end
				end
			end
		end
	end)

	test("meadow: the pond is level ice, the fire's circle flat, the hill a smooth run down", function()
		local H = M.HILL
		for _, s in M.SPOTS do
			if s.kind == "pond" then
				local base = M.surface(s.x, s.z, "winter", 99, 99)
				for r = 0, M.POND_R - 1, 3 do
					for k = 0, 7 do
						local t = k / 8 * math.pi * 2
						local top, mat = M.surface(s.x + math.cos(t) * r, s.z + math.sin(t) * r, "winter", 99, 99)
						assert(mat == "Pond" and math.abs(top - base) < 1e-6, `pond {s.i} not level ice at r {r}: {mat} {top}`)
					end
				end
				local _, summer = M.surface(s.x, s.z, "summer", 99, 99)
				assert(summer ~= "Ice" and summer ~= "Pond", "pond ice out of winter")
			elseif s.kind == "fire" then
				local _, mid = M.surface(s.x, s.z, "winter", 99, 99)
				assert(mid == "Earth", `fire {s.i} middle is {mid}`)
				local base = M.surface(s.x, s.z, "winter", 99, 99)
				for r = 0, M.FIRE_R - 1, 2 do
					local top = M.surface(s.x + r, s.z, "winter", 99, 99)
					assert(math.abs(top - base) < 1e-6, `fire {s.i} circle not flat`)
				end
			else
				for _, season in { "winter", "summer" } do
					local function at(a: number, b: number): (number, string)
						return M.surface(s.x + s.fx * a - s.fz * b, s.z + s.fz * a + s.fx * b, season, 99, 99)
					end
					local top = at(-7, 0)
					assert(top > H.H, `hill {s.i} only {top} high`)
					-- Down the run: never up, never steeper than a sled can take, then flat.
					local last = at(0, 0)
					for a = 2, H.SLOPE, 2 do
						local h = at(a, 0)
						assert(h <= last + 0.05, `hill {s.i} goes up at {a}`)
						assert(last - h < 0.6, `hill {s.i} too steep at {a}: {last - h}`)
						last = h
					end
					for a = H.SLOPE, H.RUN - 10, 4 do
						assert(math.abs(at(a, 0) - last) < 0.3, `hill {s.i} run-out not flat at {a}`)
					end
					if season == "winter" then
						local _, lane = at(30, 0)
						assert(lane == "Path", `hill {s.i} has no packed run ({lane})`)
					end
				end
			end
		end
	end)
end
