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
		for _, m in { "Snow", "Grass", "Earth", "Ice", "Path" } do
			assert(seen.winter[m], `winter has no {m}`)
		end
		assert(not seen.summer.Snow and not seen.summer.Ice, "snow out of winter")
	end)

	test("meadow: no drift piles up against things standing on it", function()
		for x = -3000, 3000, 101 do
			for z = -3000, 3000, 97 do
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
end
