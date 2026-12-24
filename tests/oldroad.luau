--!nocheck
-- The Old Meridian Road and the Hollow Peak Tunnel (shared/Landscape.OLD_ROAD / TUNNEL, shared/
-- OldRoad): a scripted drive from the ring road's -x/-z crossroads to the Farm Loop's corner by
-- Downtown Highvale, checking the surface under the car all the way, the room round it, the
-- tunnel's cover, and that nothing else in the world lands on it.
local Landscape = require("../src/shared/Landscape")
local OldRoad = require("../src/shared/OldRoad")
local Places = require("../src/shared/Places")
local GoldenKeys = require("../src/shared/GoldenKeys")
local SideQuests = require("../src/shared/SideQuests")
local Signposts = require("../src/shared/Signposts")
local FarmProps = require("../src/shared/FarmProps")
local FarTunnel = require("../tools/landfar/tunnel")

return function(test)
	local T = Landscape.TUNNEL
	local total = OldRoad.length()
	local sW, sE = OldRoad.portalsAlong()

	-- The drivable surface at (x, z) for a car on the old road: the tunnel's road between the
	-- portals, the land everywhere else.
	local function surface(x: number, z: number): number
		local s, c = Landscape.tunnelFrame(x, z)
		if s >= 0 and s <= T.len and math.abs(c) <= T.ROAD then
			return Landscape.tunnelTop(s)
		end
		return Landscape.sample(x, z).h
	end

	-- How far (x, z) is from the old road's middle.
	local pts = Landscape.OLD_ROAD
	local function fromRoad(x: number, z: number): number
		local best = math.huge
		for i = 2, #pts do
			local a, b = pts[i - 1], pts[i]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local l2 = dx * dx + dz * dz
			local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / l2, 0, 1)
			best = math.min(best, math.sqrt((a[1] + dx * t - x) ^ 2 + (a[2] + dz * t - z) ^ 2))
		end
		return best
	end

	test("oldroad: runs from the ring road's -x/-z crossroads to the Farm Loop's corner by Highvale", function()
		local first, last = pts[1], pts[#pts]
		assert(math.abs(first[1] + 3500) < 0.5 and math.abs(first[2] + (Landscape.INNER - 4)) < 0.5, `starts at {first[1]},{first[2]}`)
		assert(math.abs(first[3] - -0.6) < 0.05, `starts at top {first[3]}`)
		local loop = Landscape.ROADS[Landscape.FARM_ROAD]
		local near = math.huge
		for _, q in loop do
			near = math.min(near, math.sqrt((q[1] - last[1]) ^ 2 + (q[2] - last[2]) ^ 2))
		end
		assert(near < 0.5, `ends {near} off the Farm Loop`)
		-- Downtown Highvale's corner crossing is in sight just past it.
		local hv = Landscape.CITY_LINES[1]
		local d = math.sqrt((last[1] - hv) ^ 2 + (last[2] - hv) ^ 2)
		assert(d < 200, `Highvale's first crossing is {d} past the end`)
		assert(sW > 0 and sE > sW and math.abs(sE - sW - T.len) < 1, `portals at {sW}, {sE}`)
		assert(total > 2000 and total < 3200, `{total} long`)
	end)

	test("oldroad: a scripted drive end to end, the surface smooth and level across under the car", function()
		local s, lastY = 0, nil
		local steps, maxStep, maxCross, maxGrade = 0, 0, 0, 0
		while s <= total do
			local r = OldRoad.roadAt(s)
			local x, z, dx, dz = r[1], r[2], r[4], r[5]
			local y = surface(x, z)
			assert(math.abs(y - r[3]) < 0.35, `at {math.floor(s)} along the ground is {y}, the road's top {r[3]}`)
			-- Across the car's width and a little more (the asphalt's half width).
			for _, off in { -9, -5, 5, 9 } do
				local cy = surface(x - dz * off, z + dx * off)
				maxCross = math.max(maxCross, math.abs(cy - y))
			end
			if lastY then
				maxStep = math.max(maxStep, math.abs(y - lastY))
				maxGrade = math.max(maxGrade, math.abs(y - lastY) / 2)
			end
			lastY = y
			steps += 1
			s += 2
		end
		assert(steps > 1000, `{steps} steps`)
		assert(maxStep < 0.3, `a {maxStep} stud bump`)
		assert(maxCross < 0.6, `{maxCross} studs out of level across the road`)
		assert(maxGrade < 0.1, `grade {maxGrade}`)
	end)

	test("oldroad: grades gentle and bends wide enough to drive at speed", function()
		local minR = math.huge
		for i = 2, #pts - 1 do
			local a, b, c = pts[i - 1], pts[i], pts[i + 1]
			local ax, az, bx, bz = b[1] - a[1], b[2] - a[2], c[1] - b[1], c[2] - b[2]
			local la, lb = math.sqrt(ax * ax + az * az), math.sqrt(bx * bx + bz * bz)
			assert(math.abs(b[3] - a[3]) / la < 0.08, `grade {(b[3] - a[3]) / la} at {i}`)
			local ang = math.abs(math.atan2(ax * bz - az * bx, ax * bx + az * bz))
			if ang > 1e-5 then
				minR = math.min(minR, (la + lb) / 2 / ang)
			end
		end
		assert(minR > 120, `a bend of radius {minR}`)
	end)

	test("oldroad: nothing stands in the car's way, and the tunnel's roof is high over it", function()
		local pieces = OldRoad.pieces("winter")
		-- Every piece as an oriented box: centre, axes, half sizes.
		local function inside(p, x: number, y: number, z: number, grow: number): boolean
			local r = p.r
			local dx, dy, dz = x - p.x, y - p.y, z - p.z
			local lx = dx * r[1] + dy * r[4] + dz * r[7]
			local ly = dx * r[2] + dy * r[5] + dz * r[8]
			local lz = dx * r[3] + dy * r[6] + dz * r[9]
			return math.abs(lx) < p.w / 2 + grow and math.abs(ly) < p.h / 2 + grow and math.abs(lz) < p.d / 2 + grow
		end
		local s = 0
		while s <= total do
			local r = OldRoad.roadAt(s)
			local x, z, dx, dz = r[1], r[2], r[4], r[5]
			local y = surface(x, z)
			for _, off in { -9.5, -6, -3, 0, 3, 6, 9.5 } do
				local px, pz = x - dz * off, z + dx * off
				for _, up in { 0.6, 2.5, 5, 7.5 } do
					for _, p in pieces do
						assert(not inside(p, px, y + up, pz, 0.2), `{p.n} in the way at {math.floor(s)} along, {off} across, {up} up`)
					end
				end
			end
			s += 4
		end
		-- The roof: over the road the crown's underside, everywhere at least 13 (the walls').
		assert(T.CROWN >= 19 and T.WALL >= 12, "tunnel too low")
	end)

	test("oldroad: the tunnel lies deep in the mountain, the land over it whole", function()
		local s = 6
		local thinnest = math.huge
		while s < T.len - 6 do
			for c = -T.BORE, T.BORE, 4 do
				local x, z = Landscape.tunnelPoint(s, c)
				local g = Landscape.sample(x, z).h
				thinnest = math.min(thinnest, g - (Landscape.tunnelTop(s) + T.ROOF))
				-- (Not cut down: no road's levelling over it.)
				assert(Landscape.sample(x, z).road > 1000, `the land over the tunnel is levelled at {s},{c}`)
			end
			s += 3
		end
		assert(thinnest > 4, `only {thinnest} studs of rock over the bore`)
		-- The headwalls stand into the mountain past where the cut stops.
		assert(Landscape.PORTAL_IN < 6, "portal cut reaches past the headwall")
		-- The bore: carved between the road and the roof, only round the tunnel.
		local x, z = Landscape.tunnelPoint(T.len / 2, 0)
		local f, roof = Landscape.bore(x, z)
		assert(f and roof and math.abs(f - Landscape.tunnelTop(T.len / 2)) < 0.01 and roof - f == T.ROOF, "bore")
		x, z = Landscape.tunnelPoint(T.len / 2, T.BORE + 2)
		assert(Landscape.bore(x, z) == nil, "bore too wide")
		x, z = Landscape.tunnelPoint(-5, 0)
		assert(Landscape.bore(x, z) == nil, "bore out past the portal")
	end)

	test("oldroad: inside the tunnel isn't a fall, and counts as finding it", function()
		local mid = T.len / 2
		local x, z = Landscape.tunnelPoint(mid, 3)
		local y = Landscape.tunnelTop(mid)
		assert(Landscape.inTunnel(x, y + 0.5, z), "in the tunnel")
		local down = Landscape.fallen(x, y + 0.5, z)
		assert(not down, "driving in the tunnel counted as falling under the mountain")
		assert(Places.entered("tunnel", x, y + 3, z), "found")
		-- Up on the mountain over it: not in it.
		assert(not Landscape.inTunnel(x, Landscape.sample(x, z).h + 1, z), "on the mountain")
		-- At the mouth, not yet.
		x, z = Landscape.tunnelPoint(5, 0)
		assert(not Places.entered("tunnel", x, Landscape.tunnelTop(5) + 3, z), "found at the mouth")
	end)

	test("oldroad: out of the rim's rock, trees and other things kept off it", function()
		for _, p in pts do
			assert(not Landscape.inRock(p[1], p[2], 30), `road in the rim's rock at {p[1]},{p[2]}`)
		end
		for _, season in { "winter", "summer" } do
			for _, t in Landscape.trees(season) do
				local reach = Landscape.SHOULDER + Landscape.CROWN * t[5]
				assert(fromRoad(t[1], t[2]) > reach, `a {t[4]} on the old road at {t[1]},{t[2]}`)
			end
		end
		local function off(what: string, x: number, z: number, d: number)
			assert(fromRoad(x, z) > d, `{what} on the old road at {x},{z}`)
		end
		for _, k in GoldenKeys.LIST do
			local x, _, z = GoldenKeys.at(k)
			off("golden key", x, z, 18)
		end
		for _, q in SideQuests.LIST do
			-- (The Midnight Run's own steps are on the old road and its verges: tests/midnightrun.)
			-- (Nor a story race's start box, Jett's on the road itself: tests/story.)
			if q.id == "midnight" or q.race then
				continue
			end
			for i = 1, #q.steps do
				local x, _, z = SideQuests.target(q, i)
				if x then
					off(`side quest {q.id} step {i}`, x, z, 18)
				end
			end
		end
		for _, s in Signposts.all() do
			-- (Its post: the panel hangs high over the road it's for.)
			local px, pz = Signposts.frame(s)
			off("signpost", px, pz, 16)
		end
		for _, p in FarmProps.poles(Landscape) do
			off("farm pole", p.x, p.z, 15)
		end
		for _, c in Landscape.CAMPS do
			off("camp", c.x, c.z, 200)
		end
		for _, f in Landscape.FARMS do
			off("farm", f.x, f.z, 120)
		end
	end)

	test("oldroad: a secret: a rumour, no pin, no sign; found, the Warp menu drives you back", function()
		local rumour = false
		for _, r in Places.RUMOURS do
			rumour = rumour or r.id == "tunnel"
		end
		assert(rumour, "no rumour")
		for _, p in Places.LIST do
			assert(p.id ~= "tunnel", "a pin or row for the secret")
		end
		for _, s in Signposts.all() do
			for _, line in s.lines or {} do
				assert(not string.find(string.lower(tostring(line.name or line)), "tunnel"), "a road sign gives it away")
			end
		end
		assert(Places.FINDABLE.tunnel, "not findable")
		local spot = Places.secretSpot("tunnel")
		assert(spot and spot.drive == 1, "no drive-in spot")
		-- On the road, facing the west portal, a little way short of it.
		local d = fromRoad(spot.x, spot.z)
		assert(d < 1, `spot {d} off the road`)
		local s = Landscape.tunnelFrame(spot.x, spot.z)
		assert(s < -40 and s > -120, `spot {s} from the portal`)
		local fx, fz = spot.x + spot.dx * 10, spot.z + spot.dz * 10
		assert(Landscape.tunnelFrame(fx, fz) > s, "spot faces away from the tunnel")
		assert(math.abs(spot.y - Landscape.sample(spot.x, spot.z).h) < 0.5, "spot off the ground")
	end)

	test("oldroad: lettering, lamps and part count", function()
		for _, season in { "winter", "summer" } do
			local pieces = OldRoad.pieces(season)
			assert(#pieces > 400 and #pieces < 1200, `{#pieces} pieces`)
			local lights, names = 0, {}
			for _, p in pieces do
				if p.light then
					lights += 1
				end
				if p.text then
					names[p.text] = true
				end
				local r = p.r
				local function dot(i: number, j: number): number
					return r[i] * r[j] + r[i + 3] * r[j + 3] + r[i + 6] * r[j + 6]
				end
				assert(math.abs(dot(1, 1) - 1) < 1e-6 and math.abs(dot(2, 2) - 1) < 1e-6 and math.abs(dot(3, 3) - 1) < 1e-6, `{p.n} axes not unit`)
				assert(math.abs(dot(1, 2)) < 1e-6 and math.abs(dot(2, 3)) < 1e-6 and math.abs(dot(1, 3)) < 1e-6, `{p.n} axes not square`)
				assert(p.w > 0 and p.h > 0 and p.d > 0 and p.w <= 2048 and p.d <= 2048, `{p.n} size`)
			end
			assert(lights >= 8 and lights <= 16, `{lights} lights`)
			assert(names[string.upper(OldRoad.NAME)] and names["ROAD CLOSED"] and names["TO HIGHVALE"], "lettering")
		end
	end)
	test("oldroad: the far land's copy keeps out of the tunnel, the mountain drawn whole over it", function()
		-- The far copy's grid round the tunnel as tools/landfar/dump.luau makes it: every 40 studs
		-- on the same lattice, steep points taking the lowest ground near them.
		local STEP, G0 = 40, -6300
		local x0 = G0 + STEP * 37
		local n = 24
		local N = n + 1
		local h = {}
		for j = 0, n do
			for i = 0, n do
				h[j * N + i + 1] = math.floor(Landscape.sample(x0 + i * STEP, x0 + j * STEP).h * 10 + 0.5) / 10
			end
		end
		local low = table.clone(h)
		for j = 0, n do
			for i = 0, n do
				local k = j * N + i + 1
				local steep = false
				for dj = -1, 1 do
					for di = -1, 1 do
						local ii, jj = i + di, j + dj
						if ii >= 0 and ii <= n and jj >= 0 and jj <= n and math.abs(h[jj * N + ii + 1] - h[k]) > 10 then
							steep = true
						end
					end
				end
				if steep then
					local m = h[k]
					for a = -STEP, STEP, 8 do
						for b = -STEP, STEP, 8 do
							m = math.min(m, Landscape.sample(x0 + i * STEP + a, x0 + j * STEP + b).h)
						end
					end
					low[k] = math.floor(m * 10 + 0.5) / 10
				end
			end
		end
		local function at(hs, k)
			local q = k - 1
			return { x0 + (q % N) * STEP, hs[k] - FarTunnel.SINK, x0 + (q // N) * STEP }
		end
		local function crossing(hs)
			local count = 0
			for j = 0, n - 1 do
				for i = 0, n - 1 do
					local a, b, c, e = j * N + i + 1, j * N + i + 2, (j + 1) * N + i + 1, (j + 1) * N + i + 2
					for _, t in FarTunnel.split(hs, a, b, c, e) do
						if FarTunnel.crosses(at(hs, t[1]), at(hs, t[2]), at(hs, t[3])) then
							count += 1
						end
					end
				end
			end
			return count
		end
		-- (As it was: facets ran through the tunnel by both portals.)
		assert(crossing(low) > 0, "the check finds nothing in the tunnel before the fit")
		local before = table.clone(low)
		local lid = FarTunnel.fit(low, n, x0, STEP)
		assert(crossing(low) == 0, `{crossing(low)} far-land facets still in the tunnel`)
		assert(#lid > 40, `{#lid} lid facets`)
		local over = 0
		for _, f in lid do
			assert(not FarTunnel.crosses(at(before, f[1] + 1), at(before, f[2] + 1), at(before, f[3] + 1)), "a lid facet in the tunnel")
			assert(f[4] == before[f[1] + 1] and f[5] == before[f[2] + 1] and f[6] == before[f[3] + 1], "lid at the mountain's own heights")
			-- (Over the middle of the tunnel the lid is the mountain, high over its roof.)
			local p = at(before, f[1] + 1)
			local s, c = Landscape.tunnelFrame(p[1], p[3])
			if s > 150 and s < T.len - 150 and math.abs(c) < 30 then
				over += 1
				assert(p[2] > Landscape.tunnelTop(s) + T.ROOF + 20, `lid only {p[2]} over the tunnel at {s}`)
			end
		end
		assert(over > 0, "no lid over the middle of the tunnel")
		-- Lowered points sit under the tunnel's road, near it only.
		for k, v in low do
			if v ~= before[k] then
				local p = at(low, k)
				local s, c = Landscape.tunnelFrame(p[1], p[3])
				assert(math.abs(c) < 100 and s > -60 and s < T.len + 60, `lowered at {s},{c}`)
				assert(p[2] < Landscape.tunnelTop(s) - 1, "lowered under the road")
			end
		end
	end)
end
