--!nocheck
-- The Sundown Badlands (shared/Desert) and the Sundown Gap road out to them (shared/Landscape
-- SUNDOWN_ROAD): a drive from the Farm Loop's corner through the rim's canyon to Cactus Junction,
-- the canyon's walls, the invisible walls round it all, and the desert's ground.
local Landscape = require("../src/shared/Landscape")
local Desert = require("../src/shared/Desert")
local Sites = require("../src/shared/DesertSites")

return function(test)
	local R = Landscape.REACH
	-- The ground under a car anywhere on the way: the world's inside it, the desert's past its edge.
	local function ground(x: number, z: number): number
		if Desert.inside(x, z) then
			return Desert.sample(x, z).h
		end
		return Landscape.sample(x, z).h
	end
	local pts = Landscape.SUNDOWN_ROAD

	test("desert: the Sundown Gap road runs from the Farm Loop's corner past the world's corner to Cactus Junction", function()
		local first, last = pts[1], pts[#pts]
		local d, _, kind = Landscape.road(first[1], first[2])
		assert(d < 1, "starts on a road")
		-- (The Farm Loop's corner: the first point is the loop's own.)
		local farm = Landscape.ROADS[Landscape.FARM_ROAD]
		local onLoop = false
		for _, q in farm do
			if q[1] == first[1] and q[2] == first[2] then
				onLoop = true
			end
		end
		assert(onLoop, "starts on the Farm Loop")
		local lu, lv = Desert.frame(last[1], last[2])
		assert(math.abs(lu) < 1 and math.abs(lv - Landscape.SUNDOWN_END) < 1, "ends at Cactus Junction")
		assert(Desert.junction(last[1], last[2]) == 0, "in Cactus Junction")
		-- Through the world's corner (where the edge walls leave a gap for it).
		local best = math.huge
		for _, p in pts do
			best = math.min(best, math.abs(p[1] - R) + math.abs(p[2] - R))
		end
		assert(best < 8, `passes the world's corner ({best})`)
		local _, _, k2 = Landscape.road(R + 200, R + 200)
		assert(k2 == Landscape.SUNDOWN and kind ~= nil, "found as the Sundown road past the edge")
	end)

	test("desert: the road is smooth to drive: level across, gentle along, the ground at its top all the way", function()
		local worst, steep, tilt = 0, 0, 0
		for i = 2, #pts do
			local a, b = pts[i - 1], pts[i]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			steep = math.max(steep, math.abs(b[3] - a[3]) / len)
			local g = ground(b[1], b[2])
			worst = math.max(worst, math.abs(g - b[3]))
			-- Across: the asphalt's edges level with its middle.
			local nx, nz = -dz / len, dx / len
			local l, r = ground(b[1] + nx * 12, b[2] + nz * 12), ground(b[1] - nx * 12, b[2] - nz * 12)
			tilt = math.max(tilt, math.abs(l - r) / 24)
		end
		assert(worst < 0.8, `the ground strays {worst} from the road's top`)
		assert(steep < 0.05, `too steep along ({steep})`)
		assert(tilt < 0.04, `tilted across ({tilt})`)
	end)

	test("desert: through the rim it's a canyon: a level floor, sheer walls high over it each side", function()
		local tall, floorOff, n = math.huge, 0, 0
		for i = 1, #pts, 2 do
			local p = pts[i]
			local m = (p[1] + p[2]) / 2
			-- (Inside the rim's cliffs, out to the desert's own near cliffs.)
			local _, v = Desert.frame(p[1], p[2])
			if m < 5800 or v > Desert.V_TOP - 60 then
				continue
			end
			local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local nx, nz = -dz / len, dx / len
			for _, side in { -1, 1 } do
				local wall = ground(p[1] + nx * side * 220, p[2] + nz * side * 220)
				tall = math.min(tall, wall - p[3])
				local floor = ground(p[1] + nx * side * (Landscape.SUNDOWN_CANYON - 14), p[2] + nz * side * (Landscape.SUNDOWN_CANYON - 14))
				floorOff = math.max(floorOff, math.abs(floor - p[3]))
			end
			n += 1
		end
		assert(n > 30, `checked the canyon ({n})`)
		assert(tall > 90, `a canyon wall only {tall} over the road`)
		assert(floorOff < 4, `the canyon's floor strays {floorOff} from the road`)
	end)

	test("desert: its ground meets the world's at the world's edge", function()
		local worst = 0
		for s = 0, 3000, 25 do
			for _, side in { 0, 1 } do
				-- Along the x = R edge (side 0) and the z = R edge (side 1), s from the corner.
				local x, z = if side == 0 then R else R - s, if side == 0 then R - s else R
				local ix, iz = if side == 0 then x - 0.5 else x, if side == 0 then z else z - 0.5
				local ox, oz = if side == 0 then x + 0.5 else x, if side == 0 then z else z + 0.5
				if not Desert.inside(ox, oz) then
					continue
				end
				worst = math.max(worst, math.abs(Desert.sample(ox, oz).h - Landscape.sample(ix, iz).h))
			end
		end
		assert(worst < 6, `a step of {worst} at the world's edge`)
	end)

	-- Whether the segment p-q crosses a wall segment.
	local function crosses(px, pz, qx, qz, w)
		local function side(ax, az, bx, bz, cx, cz)
			return (bx - ax) * (cz - az) - (bz - az) * (cx - ax)
		end
		local d1, d2 = side(w[1], w[2], w[3], w[4], px, pz), side(w[1], w[2], w[3], w[4], qx, qz)
		local d3, d4 = side(px, pz, qx, qz, w[1], w[2]), side(px, pz, qx, qz, w[3], w[4])
		return (d1 > 0) ~= (d2 > 0) and (d3 > 0) ~= (d4 > 0)
	end
	-- A wall's segments, each made a little longer at both ends (the parts are THICK longer).
	local function grown(list, by)
		local out = {}
		for _, w in list do
			local dx, dz = w[3] - w[1], w[4] - w[2]
			local len = math.sqrt(dx * dx + dz * dz)
			if len > 0.01 then
				local ux, uz = dx / len * by, dz / len * by
				table.insert(out, { w[1] - ux, w[2] - uz, w[3] + ux, w[4] + uz })
			end
		end
		return out
	end
	local walls = grown(Desert.walls(), 3)
	for _, w in grown(Landscape.rimWall(), 4) do
		table.insert(walls, w)
	end

	test("desert: walled all round: no way out of the open desert but back up the canyon", function()
		local J = Desert.JUNCTION
		local jx, jz = Desert.toWorld(J.u, J.v)
		local cx, cz = R, R -- the canyon's way out, toward the world's corner
		local toCanyon = math.atan2(cz - jz, cx - jx)
		local leaks = 0
		for a = 0, 719 do
			local ang = a / 720 * 2 * math.pi
			local off = math.abs(((ang - toCanyon + math.pi) % (2 * math.pi)) - math.pi)
			if off < math.rad(4) then
				continue
			end
			local qx, qz = jx + math.cos(ang) * 9000, jz + math.sin(ang) * 9000
			local hit = false
			for _, w in walls do
				if crosses(jx, jz, qx, qz, w) then
					hit = true
					break
				end
			end
			if not hit then
				leaks += 1
			end
		end
		assert(leaks == 0, `{leaks} ways out of the desert with no wall`)
	end)

	test("desert: the canyon's sides are walled from the rim's wall to the desert's", function()
		local leaks, n = {}, 0
		for i = 1, #pts, 2 do
			local p = pts[i]
			local m = (p[1] + p[2]) / 2
			local _, v = Desert.frame(p[1], p[2])
			-- (From inside the rim's wall, to the desert's.)
			if m < 5860 or v > Desert.V_TOP + 20 then
				continue
			end
			local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local nx, nz = -dz / len, dx / len
			for _, side in { -1, 1 } do
				local qx, qz = p[1] + nx * side * 400, p[2] + nz * side * 400
				local hit = false
				for _, w in walls do
					if crosses(p[1], p[2], qx, qz, w) then
						hit = true
						break
					end
				end
				if not hit then
					table.insert(leaks, string.format("(%d, %d)", p[1], p[2]))
				end
			end
			n += 1
		end
		assert(n > 30, "checked the canyon")
		assert(#leaks == 0, "the canyon's side is open at " .. table.concat(leaks, " "))
	end)

	test("desert: the road through the canyon is clear of every wall", function()
		for i = 2, #pts do
			local a, b = pts[i - 1], pts[i]
			for _, w in walls do
				assert(not crosses(a[1], a[2], b[1], b[2], w), `a wall across the road at ({a[1]}, {a[2]})`)
			end
		end
	end)

	test("desert: the floor is open, drivable ground; Cactus Junction's pad is level", function()
		local steep, n = 0, 0
		for u = -Desert.U_HALF, Desert.U_HALF, 60 do
			for v = Desert.V_TOP, Desert.V_END, 60 do
				local x, z = Desert.toWorld(u, v)
				if Desert.inward(x, z) < Desert.CLIFF_RUN + Desert.APRON + 20 then
					continue
				end
				-- (Not on the landforms: the mesas, the dunes, the canyon have their own test.)
				local cd, cdepth = Desert.canyon(u, v)
				local gd, gdepth = Desert.gorge(u, v)
				if Desert.mesa(x, z, u, v) > 0.5 or Desert.dune(x, z, u, v) > 0.5 or (cdepth > 0 and cd < Desert.CANYON_FLOOR + Desert.CANYON_WALL + 8) or (gdepth > 0 and gd < Desert.GORGE_FLOOR + Desert.GORGE_WALL + 8) then
					continue
				end
				-- (Nor a pad up on its rise, the church's.)
				local lifted = false
				for _, pad in Desert.PADS do
					if pad.lift and (u - pad.u) ^ 2 + (v - pad.v) ^ 2 < (pad.r + pad.ease + 4) ^ 2 then
						lifted = true
					end
				end
				if lifted then
					continue
				end
				local h = Desert.sample(x, z).h
				local s = math.max(math.abs(Desert.sample(x + 4, z).h - h), math.abs(Desert.sample(x, z + 4).h - h)) / 4
				n += 1
				if s > 0.3 then
					steep += 1
				end
				assert(h > Desert.FLOOR_Y - 6 and h < Desert.FLOOR_Y + 8, `the floor at {h}`)
				assert(Desert.reachable(x, z), "the floor can be reached")
			end
		end
		assert(n > 1500, "checked the floor")
		assert(steep / n < 0.02, `{steep} of {n} too steep`)
		local J = Desert.JUNCTION
		for du = -J.hu, J.hu, 30 do
			for dv = -J.hv, J.hv, 30 do
				local x, z = Desert.toWorld(J.u + du, J.v + dv)
				assert(math.abs(Desert.sample(x, z).h - J.y) < 0.05, "the pad is level")
			end
		end
	end)

	test("desert: the mesas stand tall, the salt pan lies flat, the canyon cuts deep, the dunes roll", function()
		for _, m in Desert.MESAS do
			local x, z = Desert.toWorld(m.u, m.v)
			local h = Desert.sample(x, z).h
			assert(h > Desert.FLOOR_Y + m.h * 0.85, `mesa at ({m.u}, {m.v}) only {h} tall`)
			-- Its foot is open floor again a little way out.
			local fx, fz = Desert.toWorld(m.u - m.r * 1.12 - 90, m.v)
			local fh = Desert.sample(fx, fz).h
			assert(fh < Desert.FLOOR_Y + 8, `open floor past its scree ({fh} at {m.u}, {m.v})`)
		end
		local S = Desert.SALT
		for _, o in { { 0, 0 }, { 0.5, 0 }, { 0, 0.5 }, { -0.5, -0.3 } } do
			local x, z = Desert.toWorld(S.u + o[1] * S.ru, S.v + o[2] * S.rv)
			local smp = Desert.sample(x, z)
			if smp.road > Landscape.SHOULDER + 30 then
				assert(math.abs(smp.h - S.y) < 0.3, `the pan at {smp.h}`)
				assert(Desert.material(x, z, smp, 0, nil) == "Salt", "salt on the pan")
			end
		end
		-- The canyon: deep in its middle, open at its two ends (ramps), its walls red rock.
		local c = Desert.RATTLESNAKE
		local mid = c[2]
		local x, z = Desert.toWorld(mid[1], mid[2])
		assert(Desert.sample(x, z).h < Desert.FLOOR_Y - Desert.CANYON_DEPTH * 0.85, "the canyon is deep")
		for _, e in { c[1], c[#c] } do
			local ex, ez = Desert.toWorld(e[1], e[2])
			assert(Desert.sample(ex, ez).h > Desert.FLOOR_Y - 8, "its ends ramp up to the floor")
		end
		-- Down its middle, a car can drive it (no step steeper than a ramp).
		local prev = nil
		for t = 0, Desert.CANYON_LEN, 8 do
			local run, at = 0, nil
			for i = 1, #c - 1 do
				local len = math.sqrt((c[i + 1][1] - c[i][1]) ^ 2 + (c[i + 1][2] - c[i][2]) ^ 2)
				if t <= run + len then
					local f = (t - run) / len
					at = { c[i][1] + (c[i + 1][1] - c[i][1]) * f, c[i][2] + (c[i + 1][2] - c[i][2]) * f }
					break
				end
				run += len
			end
			if at then
				local px, pz = Desert.toWorld(at[1], at[2])
				local h = Desert.sample(px, pz).h
				if prev then
					assert(math.abs(h - prev) / 8 < 0.45, `a step of {h - prev} down the canyon at {t}`)
				end
				prev = h
			end
		end
		-- The dunes: crests and troughs.
		local lo, hi = math.huge, -math.huge
		for v = Desert.DUNES_V + 300, Desert.DUNES_V + 800, 10 do
			local dx, dz = Desert.toWorld(0, v)
			local h = Desert.sample(dx, dz).h
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
		assert(hi - lo > 8, `dunes only {hi - lo} high`)
	end)

	test("desert: its roads run from town to each place, level, off the mesas", function()
		for name, road in Landscape.DESERT_ROADS do
			assert(#road > 20, `{name} road too short`)
			for i = 1, #road, 5 do
				local p = road[i]
				local d, top, kind = Landscape.road(p[1], p[2])
				assert(d < 1 and top and (kind == Landscape.DESERT or kind == Landscape.SUNDOWN), `{name} found as a road`)
				local smp = Desert.sample(p[1], p[2])
				local u, v = Desert.frame(p[1], p[2])
				local gd, gdepth = Desert.gorge(u, v)
				if gdepth > 0 and gd < Desert.GORGE_FLOOR + Desert.GORGE_WALL + 4 then
					-- (Over the Coyote gorge: on the bridge's deck, shared/DesertSites.)
					local B = Sites.BRIDGE
					local along = (p[1] - B.x) * B.dx + (p[2] - B.z) * B.dz
					assert(name == "hoodoo" and math.abs(along) < Sites.BRIDGE_LEN / 2 - 4, `{name} road drops into the gorge`)
					continue
				end
				assert(math.abs(smp.h - top) < 0.6, `{name} road ground {smp.h} vs its top {top}`)
				assert(Desert.reachable(p[1], p[2]), `{name} road out of reach at {i}`)
				assert(Desert.mesa(p[1], p[2], u, v) < 0.5, `{name} road climbs a mesa`)
			end
			-- Each starts in or by town (joined to the others).
			local u0, v0 = Desert.frame(road[1][1], road[1][2])
			local d0 = Landscape.road(road[1][1], road[1][2])
			assert(d0 < 1, "joined")
			assert(Desert.junction(road[1][1], road[1][2]) < 1 or v0 > Desert.JUNCTION.v, `{name} starts at ({u0}, {v0})`)
		end
	end)

	test("desert: the high ground round it is out of reach, and falls caught on the floor", function()
		local x, z = Desert.toWorld(0, Desert.V_END + 120)
		assert(not Desert.reachable(x, z), "behind the far cliffs")
		local cx, cz = Desert.toWorld(Desert.U_HALF + 150, 10500)
		assert(not Desert.reachable(cx, cz), "behind the side cliffs")
		local J = Desert.JUNCTION
		local jx, jz = Desert.toWorld(J.u + 100, J.v)
		local down, g = Desert.fallen(jx, J.y - 30, jz)
		assert(down and math.abs(g - J.y) < 0.1, "fallen through: back on the pad")
		assert(not Desert.fallen(jx, J.y + 1, jz), "standing on it")
		-- In the canyon past the world's edge: caught too.
		local kx, kz = Desert.toWorld(0, Desert.CORNER_V + 60)
		assert(Desert.reachable(kx, kz), "in the canyon")
		assert(Desert.fallen(kx, -40, kz), "fallen through in the canyon")
	end)

	test("desert: red rock by the +x/+z corner, its own materials past the edge", function()
		-- The rim's cliffs by the corner: red sandstone, never snow.
		local snow, red = 0, 0
		for s = 300, 2000, 50 do
			local x, z = R - 300, R - s
			local h = Landscape.sample(x, z)
			local m = Landscape.material(x, z, h, 1.5, "winter")
			if m == "Snow" then
				snow += 1
			end
			if m == "Sandstone" or m == "Limestone" then
				red += 1
			end
		end
		assert(snow == 0 and red > 10, `snow {snow}, red rock {red}`)
		local J = Desert.JUNCTION
		local x, z = Desert.toWorld(J.u + 200, J.v + 200)
		local m = Desert.material(x, z, Desert.sample(x, z), 0.02)
		assert(m == "Sand" or m == "Limestone", `the floor is {m}`)
	end)

	-- ---- Cactus Junction (shared/DesertTown) ------------------------------------------------------

	local Town = require("../src/shared/DesertTown")
	local Interiors = require("../src/shared/Interiors")
	local Places = require("../src/shared/Places")
	local SINK = 0.6
	-- Every piece of every spot in the desert's frame: { u, v, y (its bottom, world), top, p }.
	local function allPieces()
		local out = {}
		for _, sp in Town.spots("winter") do
			local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
			for _, p in (if sp.make then sp.make() else sp.pieces) do
				local x = sp.x + p.u * c + p.v * s
				local z = sp.z - p.u * s + p.v * c
				local u, v = Desert.frame(x, z)
				-- (Across the ground: a standing cylinder's length is up.)
				local upright = p.rz and math.abs(math.abs(p.rz) - math.pi / 2) < 0.05
				local w = if upright then p.h else p.w
				local th = sp.yaw + (p.ry or 0)
				local r2 = math.sqrt(0.5)
				local flat = w / 2 * math.abs(r2 * (math.cos(th) + math.sin(th))) + p.d / 2 * math.abs(r2 * (math.sin(th) - math.cos(th)))
				local y = sp.y - SINK + p.y
				local up = (if upright then p.w else p.h) / 2
				table.insert(out, { u = u, v = v, x = x, z = z, y = y - up, top = y + up, half = flat, p = p, kind = sp.kind })
			end
		end
		return out
	end

	test("desert: Cactus Junction's three walk-in shops are furnished, face the road and stand on the pad", function()
		local units = Town.units()
		assert(#units == 3, `{#units} walk-ins`)
		local kinds = {}
		for _, u in units do
			kinds[u.kind] = true
			assert(Interiors.KINDS[u.kind] and table.find(Interiors.ALL, u.kind), `{u.kind} isn't furnished`)
			assert(#Interiors.unit(u.kind, u.w, u.seed) > 60, `{u.kind} is bare inside`)
			-- Its front (-z in its frame) looks at the road: a step out of the door is nearer u = 0.
			local du, _ = Desert.frame(u.x - math.sin(u.yaw) * 10, u.z - math.cos(u.yaw) * 10)
			local u0, _ = Desert.frame(u.x, u.z)
			assert(math.abs(du) < math.abs(u0), `{u.name} turns its back on the road`)
			-- The room's floor and its depth all on Cactus Junction's level pad.
			for _, b in { 0, Interiors.DEPTH } do
				for _, a in { -u.w / 2, u.w / 2 } do
					local x = u.x + math.cos(u.yaw) * a + math.sin(u.yaw) * b
					local z = u.z - math.sin(u.yaw) * a + math.cos(u.yaw) * b
					local g = Desert.sample(x, z).h
					assert(math.abs(g - (u.y - 0.6)) < 0.3, `{u.name}: ground {g} under its floor {u.y}`)
				end
			end
		end
		assert(kinds.gasshop and kinds.diner and kinds.general, "the mini mart, the diner and the store")
	end)

	test("desert: nothing of Cactus Junction stands in the road or floats over the sand", function()
		local list = allPieces()
		assert(#list > 1500 and #list < 6000, `{#list} pieces (detailed but lean)`)
		local J = Desert.JUNCTION
		for _, q in list do
			local p = q.p
			-- The road's asphalt and shoulders are clear up to a truck's height (the arch's beams and
			-- board are well over it).
			if p.solid and q.v > Desert.V_TOP and q.v < Landscape.SUNDOWN_END then
				assert(math.abs(q.u) - q.half > Landscape.SHOULDER or q.y > J.y + 16, `{q.kind} {p.n} in the road at u {q.u}`)
			end
			-- (And off the desert's own roads out of town.)
			if p.solid and q.y < J.y + 16 then
				local d, _, kind = Landscape.road(q.x, q.z)
				assert(kind ~= Landscape.DESERT or d - q.half > Landscape.SHOULDER, `{q.kind} {p.n} in a desert road at ({q.u}, {q.v})`)
			end
		end
		-- Every building's foot is on the ground (no gap under a wall).
		for _, sp in Town.spots("winter") do
			if sp.kind ~= "cacti" and sp.kind ~= "roadpaint" then
				local g = Desert.sample(sp.x, sp.z).h
				assert(sp.y - SINK <= g + 0.75, `{sp.kind} floats {sp.y - SINK - g} over the ground`)
				assert(sp.y - SINK >= g - 1.5, `{sp.kind} is sunk {g - sp.y + SINK} into the ground`)
			end
		end
	end)

	test("desert: the Sundown Gap road is painted, the lines on its asphalt the whole way", function()
		local n, edges, centres = 0, 0, 0
		local reach = 0
		for _, q in allPieces() do
			if q.kind == "roadpaint" then
				n += 1
				local p = q.p
				if p.n == "RoadEdgeLine" then
					edges += 1
				elseif p.n == "RoadCentreLine" then
					centres += 1
				end
				local d, _, kind = Landscape.road(q.x, q.z)
				assert(kind == Landscape.SUNDOWN or kind == Landscape.DESERT, `{p.n} off the desert's roads`)
				assert(d < Landscape.ROAD_HALF, `{p.n} off the asphalt ({d})`)
				-- (The ground as the server writes it: the world's inside its edge, the desert's past it.)
				local g = if math.max(math.abs(q.x), math.abs(q.z)) > R then Desert.sample(q.x, q.z).h else Landscape.sample(q.x, q.z).h
				if g < 0 then
					g = Sites.BRIDGE_TOP -- (on the bridge's deck over the gorge)
				end
				assert(q.top > g + 0.1 and q.top < g + 0.45, `{p.n} top {q.top - g} over the road`)
				assert(not p.solid, "paint never blocks a car")
				local _, v = Desert.frame(q.x, q.z)
				reach = math.max(reach, v)
			end
		end
		assert(edges > 300 and centres > 80 and n == edges + centres, `{edges} edge and {centres} middle pieces`)
		assert(reach > Desert.JUNCTION.v, "painted on into town")
	end)

	test("desert: every Cactus Junction sign has its words, the arch reads both ways", function()
		local words = {}
		for _, q in allPieces() do
			local says = q.p.text or q.p.says -- (says: in raised letters, shared/ShopSigns)
			if says then
				words[says] = true
			end
		end
		for _, w in { "SUNDOWN BADLANDS", "BACK TO THE FARMS", "LAST CHANCE GAS", "MINI MART", "THE RUSTY SPUR", "PRICKLY PETE'S", "STARLITE", "VACANCY", "CACTUS JUNCTION" } do
			assert(words[w], `no "{w}" sign`)
		end
		for w in words do
			assert(not string.find(w, "\u{00B7}"), `"{w}" has a middle dot`)
		end
	end)

	test("desert: the Sundown Badlands are on the map, in the Warp menu once found, and banner as you arrive", function()
		local sd, cj = Places.get("sundown"), Places.get("cactusjunction")
		assert(sd and sd.pin and sd.warp and Places.FINDABLE.sundown, "a pin and a Warp row once found")
		assert(cj, "Cactus Junction has its banner")
		-- The pin sits on the world map (it ends at the world's edge), on the way there.
		assert(math.max(math.abs(sd.pinX), math.abs(sd.pinZ)) < R, "the pin is on the map")
		local x, z = Desert.toWorld(0, Desert.JUNCTION.v)
		local at = Places.at(x, z)
		assert(at and at.id == "cactusjunction", `the town's banner is {at and at.id or "nothing"}`)
		local x2, z2 = Desert.toWorld(-250, 10400)
		local at2 = Places.at(x2, z2)
		assert(at2 and at2.id == "sundown", `the open desert's banner is {at2 and at2.id or "nothing"}`)
		-- Each of the desert's places banners at its own middle, and has its Explorer's Book page.
		local Book = require("../src/shared/ExplorerBook")
		for _, id in { "gulchcity", "luckystrike", "hoodoovalley", "boneridge", "coyotegorge", "rattlesnake", "saltflats", "redrockmesas", "dunesea" } do
			local p = Places.get(id)
			assert(p and not p.warp and not p.pin, `{id}: a banner only`)
			local here = Places.at(p.x, p.z)
			assert(here and here.id == id, `{id}'s middle banners as {here and here.id or "nothing"}`)
			local found = false
			for _, pg in Book.PAGES do
				found = found or pg.id == "place:" .. id
			end
			assert(found, `{id} has no Explorer's Book page`)
		end
		-- The Warp menu sets you down on the road, heading into town.
		local s = Places.spot("sundown")
		local d = Landscape.road(s.x, s.z)
		assert(d < Landscape.ROAD_HALF, "on the road")
		local ahead = Places.at(s.x + s.dx * 150, s.z + s.dz * 150)
		assert(ahead and ahead.id == "cactusjunction", `150 on is {ahead and ahead.id or "nowhere"}`)
		-- The Farm Loop's signs point the way at its corner, both ways round.
		local Signposts = require("../src/shared/Signposts")
		local n = 0
		for _, sg in Signposts.all() do
			for _, r in sg.rows do
				if r.text == "Sundown Badlands" then
					n += 1
				end
			end
		end
		assert(n >= 2, `{n} signs point to the desert`)
	end)
end
