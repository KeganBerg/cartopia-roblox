--!nocheck
-- The Sundown Badlands (shared/Desert) and the Sundown Gap road out to them (shared/Landscape
-- SUNDOWN_ROAD): a drive from the Farm Loop's corner through the rim's canyon to Cactus Junction,
-- the canyon's walls, the invisible walls round it all, and the desert's ground.
local Landscape = require("../src/shared/Landscape")
local Desert = require("../src/shared/Desert")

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
end
