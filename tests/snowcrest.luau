--!nocheck
-- Snowcrest Peaks (shared/Snowcrest) and Whitepine Pass up to it (shared/Landscape WHITEPINE_ROAD):
-- a drive from the Farm Loop's north-east corner through the rim's gorge to Alpenglow Village, the
-- gorge's walls, the invisible walls round it all, the valley's ground, the village (shared/SnowTown)
-- and its pinewoods (shared/SnowWoods).
local Landscape = require("../src/shared/Landscape")
local Snow = require("../src/shared/Snowcrest")

return function(test)
	local R = Landscape.REACH
	-- The ground under a car anywhere on the way: the world's inside it, the resort's past its edge.
	local function ground(x: number, z: number): number
		if Snow.inside(x, z) then
			return Snow.sample(x, z).h
		end
		return Landscape.sample(x, z).h
	end
	local pts = Landscape.WHITEPINE_ROAD
	-- How far out along the diagonal toward the +x/-z corner (R at the corner itself).
	local function out(x: number, z: number): number
		return (x - z) / 2
	end

	test("snowcrest: Whitepine Pass runs from the Farm Loop's corner past the world's corner to Alpenglow Village", function()
		local first, last = pts[1], pts[#pts]
		local d, _, kind = Landscape.road(first[1], first[2])
		assert(d < 1 and kind ~= nil, "starts on a road")
		local onLoop = false
		for _, q in Landscape.ROADS[Landscape.FARM_ROAD] do
			if q[1] == first[1] and q[2] == first[2] then
				onLoop = true
			end
		end
		assert(onLoop, "starts on the Farm Loop")
		assert(Snow.village(last[1], last[2]) == 0, "ends in Alpenglow Village")
		local best = math.huge
		for _, p in pts do
			best = math.min(best, math.abs(p[1] - R) + math.abs(p[2] + R))
		end
		assert(best < 8, `passes the world's corner ({best})`)
		local _, _, k2 = Landscape.road(R + 200, -R - 200)
		assert(k2 == Landscape.WHITEPINE, "found as Whitepine Pass past the edge")
	end)

	test("snowcrest: the pass is smooth to drive: level across, gentle along, the ground at its top all the way", function()
		local worst, steep, tilt = 0, 0, 0
		for i = 2, #pts do
			local a, b = pts[i - 1], pts[i]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			steep = math.max(steep, math.abs(b[3] - a[3]) / len)
			worst = math.max(worst, math.abs(ground(b[1], b[2]) - b[3]))
			local nx, nz = -dz / len, dx / len
			local l, r = ground(b[1] + nx * 12, b[2] + nz * 12), ground(b[1] - nx * 12, b[2] - nz * 12)
			tilt = math.max(tilt, math.abs(l - r) / 24)
		end
		assert(worst < 0.8, `the ground strays {worst} from the road's top`)
		assert(steep < 0.05, `too steep along ({steep})`)
		assert(tilt < 0.04, `tilted across ({tilt})`)
	end)

	test("snowcrest: through the rim it's a gorge: a level floor, sheer walls high over it each side", function()
		local tall, floorOff, n = math.huge, 0, 0
		for i = 1, #pts, 2 do
			local p = pts[i]
			local _, v = Snow.frame(p[1], p[2])
			if out(p[1], p[2]) < 5800 or v > Snow.V_TOP - 60 then
				continue
			end
			local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local nx, nz = -dz / len, dx / len
			for _, side in { -1, 1 } do
				tall = math.min(tall, ground(p[1] + nx * side * 220, p[2] + nz * side * 220) - p[3])
				local f = ground(p[1] + nx * side * (Landscape.WHITEPINE_GORGE - 14), p[2] + nz * side * (Landscape.WHITEPINE_GORGE - 14))
				floorOff = math.max(floorOff, math.abs(f - p[3]))
			end
			n += 1
		end
		assert(n > 30, `checked the gorge ({n})`)
		assert(tall > 90, `a gorge wall only {tall} over the road`)
		assert(floorOff < 4, `the gorge's floor strays {floorOff} from the road`)
	end)

	-- Roblox at times draws Terrain coarsely, and snow heaped by a road then spreads right over it, and
	-- over the cars on it (Kegan, 2026-12-28, in the avalanche gallery). Drawn that way here: the
	-- ground averaged over 32-stud blocks, smoothly joined. No snowy road may end up under it.
	test("snowcrest: its roads stay clear of the snow even where Roblox draws the ground coarsely", function()
		local C = 32
		local cells = {}
		local function cell(i: number, j: number): number
			local key = i * 100000 + j
			local h = cells[key]
			if not h then
				h = 0
				for a = 0, 3 do
					for b = 0, 3 do
						h += ground((i + (a + 0.5) / 4) * C, (j + (b + 0.5) / 4) * C) / 16
					end
				end
				cells[key] = h
			end
			return h
		end
		local function drawn(x: number, z: number): number
			local fu, fv = x / C - 0.5, z / C - 0.5
			local i, j = math.floor(fu), math.floor(fv)
			local tu, tv = fu - i, fv - j
			return (cell(i, j) * (1 - tu) + cell(i + 1, j) * tu) * (1 - tv) + (cell(i, j + 1) * (1 - tu) + cell(i + 1, j + 1) * tu) * tv
		end
		local roads = { pass = pts }
		for name, road in Landscape.SNOW_ROADS do
			roads[name] = road
		end
		for name, road in roads do
			for i = 2, #road - 1 do
				local a, p, b = road[i - 1], road[i], road[i + 1]
				local dx, dz = b[1] - a[1], b[2] - a[2]
				local len = math.sqrt(dx * dx + dz * dz)
				for s = -14, 14, 7 do
					local over = drawn(p[1] + dz / len * s, p[2] - dx / len * s) - p[3]
					assert(over < 1.5, `{name}: snow drawn {over} over the road at {p[1]}, {p[2]}`)
				end
			end
		end
	end)

	test("snowcrest: the avalanche gallery: snow banked to its roof behind it, nothing on its road", function()
		local found = nil
		for _, sp in require("../src/shared/SnowTown").spots("winter") do
			if sp.kind == "gallery" then
				found = sp
			end
		end
		assert(found, "a gallery")
		local banks = 0
		for _, p in found.make() do
			-- (The corners of each piece, turned as client/Farmland turns them: ry, rz, then rx.)
			local ry, rz, rx = p.ry or 0, p.rz or 0, p.rx or 0
			local u0, u1, y0 = math.huge, -math.huge, math.huge
			for _, a in { -0.5, 0.5 } do
				for _, b in { -0.5, 0.5 } do
					for _, c in { -0.5, 0.5 } do
						local x, y, z = p.w * a, p.h * b, p.d * c
						y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
						x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
						x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
						u0, u1, y0 = math.min(u0, p.u + x), math.max(u1, p.u + x), math.min(y0, p.y + y)
					end
				end
			end
			assert(u1 < -Landscape.SHOULDER or u0 > Landscape.SHOULDER or y0 > 10, `{p.n} stands on the gallery's road`)
			if p.n == "GalleryBank" then
				banks += 1
				assert(u0 < -70, "the bank reaches the mountain's side")
			end
		end
		assert(banks == 3, "banked behind it and past both portals")
	end)

	test("snowcrest: its ground meets the world's at the world's edge", function()
		local worst = 0
		for s = 0, 3000, 25 do
			for _, side in { 0, 1 } do
				-- Along the x = R edge (side 0) and the z = -R edge (side 1), s from the corner.
				local x, z = if side == 0 then R else R - s, if side == 0 then -R + s else -R
				local ix, iz = if side == 0 then x - 0.5 else x, if side == 0 then z else z + 0.5
				local ox, oz = if side == 0 then x + 0.5 else x, if side == 0 then z else z - 0.5
				if not Snow.inside(ox, oz) then
					continue
				end
				worst = math.max(worst, math.abs(Snow.sample(ox, oz).h - Landscape.sample(ix, iz).h))
			end
		end
		assert(worst < 6, `a step of {worst} at the world's edge`)
	end)

	local function crosses(px, pz, qx, qz, w)
		local function side(ax, az, bx, bz, cx, cz)
			return (bx - ax) * (cz - az) - (bz - az) * (cx - ax)
		end
		local d1, d2 = side(w[1], w[2], w[3], w[4], px, pz), side(w[1], w[2], w[3], w[4], qx, qz)
		local d3, d4 = side(px, pz, qx, qz, w[1], w[2]), side(px, pz, qx, qz, w[3], w[4])
		return (d1 > 0) ~= (d2 > 0) and (d3 > 0) ~= (d4 > 0)
	end
	local function grown(list, by)
		local o = {}
		for _, w in list do
			local dx, dz = w[3] - w[1], w[4] - w[2]
			local len = math.sqrt(dx * dx + dz * dz)
			if len > 0.01 then
				local ux, uz = dx / len * by, dz / len * by
				table.insert(o, { w[1] - ux, w[2] - uz, w[3] + ux, w[4] + uz })
			end
		end
		return o
	end
	local walls = grown(Snow.walls(), 3)
	for _, w in grown(Landscape.rimWall(), 4) do
		table.insert(walls, w)
	end

	test("snowcrest: walled all round: no way out of the valley but back down the pass", function()
		local V = Snow.VILLAGE
		local jx, jz = Snow.toWorld(V.u, V.v)
		local toGorge = math.atan2(-R - jz, R - jx)
		local leaks = 0
		for a = 0, 719 do
			local ang = a / 720 * 2 * math.pi
			local off = math.abs(((ang - toGorge + math.pi) % (2 * math.pi)) - math.pi)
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
		assert(leaks == 0, `{leaks} ways out of the valley with no wall`)
	end)

	test("snowcrest: the gorge's sides are walled from the rim's wall to the valley's", function()
		local leaks, n = {}, 0
		for i = 1, #pts, 2 do
			local p = pts[i]
			local _, v = Snow.frame(p[1], p[2])
			if out(p[1], p[2]) < 5860 or v > Snow.V_TOP + 20 then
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
		assert(n > 30, "checked the gorge")
		assert(#leaks == 0, "the gorge's side is open at " .. table.concat(leaks, " "))
	end)

	test("snowcrest: the roads are clear of every wall", function()
		for _, road in { pts, Landscape.SNOW_ROADS.lake } do
			for i = 2, #road do
				local a, b = road[i - 1], road[i]
				for _, w in walls do
					assert(not crosses(a[1], a[2], b[1], b[2], w), `a wall across the road at ({a[1]}, {a[2]})`)
				end
			end
		end
	end)

	test("snowcrest: the valley floor is drivable snow; the village's pad is level; the lake is ice", function()
		local steep, n = 0, 0
		for u = -Snow.U_HALF + 300, Snow.U_HALF - 300, 60 do
			for v = Snow.V_TOP + 200, 10600, 60 do
				local x, z = Snow.toWorld(u, v)
				if Snow.inward(x, z) < 260 or Snow.lake(x, z, u, v) > -0.3 then
					continue
				end
				local h = Snow.sample(x, z).h
				local s = math.max(math.abs(Snow.sample(x + 4, z).h - h), math.abs(Snow.sample(x, z + 4).h - h)) / 4
				n += 1
				if s > 0.45 then
					steep += 1
				end
				assert(Snow.reachable(x, z), `the floor at ({u}, {v}) can't be reached`)
			end
		end
		assert(n > 500, `checked the floor ({n})`)
		assert(steep / n < 0.05, `{steep} of {n} too steep`)
		local V = Snow.VILLAGE
		for du = -V.hu + 20, V.hu - 20, 30 do
			for dv = -V.hv + 20, V.hv - 20, 30 do
				local x, z = Snow.toWorld(V.u + du, V.v + dv)
				local smp = Snow.sample(x, z)
				if smp.road > Landscape.SHOULDER + 4 then
					assert(math.abs(smp.h - V.y) < 0.1, `the pad at {smp.h} ({du}, {dv})`)
				end
			end
		end
		local L = Snow.LAKE
		local lx, lz = Snow.toWorld(L.u, L.v)
		local ls = Snow.sample(lx, lz)
		assert(math.abs(ls.h - L.y) < 0.6, `the lake's ice at {ls.h}`)
		assert(Snow.material(lx, lz, ls, 0) == "Ice", "the lake is ice")
		local vx, vz = Snow.toWorld(V.u + 400, V.v + 400)
		assert(Snow.material(vx, vz, Snow.sample(vx, vz), 0.05) == "Snow", "the floor is snow")
	end)

	test("snowcrest: the mountains stand tall all round, out of reach, and falls are caught", function()
		local H = Snow.HALVARD
		local hx, hz = Snow.toWorld(H.u, H.v)
		assert(Snow.sample(hx, hz).h > Snow.FLOOR_Y + H.h * 0.7, "Mount Halvard stands tall")
		for _, c in { { 0, Snow.V_END + 150 }, { Snow.U_HALF + 200, 10400 }, { -Snow.U_HALF - 200, 10400 } } do
			local x, z = Snow.toWorld(c[1], c[2])
			assert(not Snow.reachable(x, z), `({c[1]}, {c[2]}) is out of reach`)
			assert(Snow.sample(x, z).h > Snow.FLOOR_Y + 150, `the mountains at ({c[1]}, {c[2]}) are low`)
		end
		local V = Snow.VILLAGE
		local jx, jz = Snow.toWorld(V.u, V.v + 100)
		local down, g = Snow.fallen(jx, V.y - 30, jz)
		assert(down and math.abs(g - V.y) < 0.5, "fallen through: back on the pad")
		assert(not Snow.fallen(jx, V.y + 1, jz), "standing on it")
		local kx, kz = Snow.toWorld(0, Snow.CORNER_V + 60)
		assert(Snow.reachable(kx, kz), "in the gorge")
		assert(Snow.fallen(kx, -60, kz), "fallen through in the gorge")
	end)

	test("snowcrest: the rim by the +x/-z corner is snow and rock, never the desert's", function()
		local snow = 0
		for s = 300, 2000, 50 do
			local x, z = R - 300, -R + s
			local h = Landscape.sample(x, z)
			local m = Landscape.material(x, z, h, 1.5, "summer")
			assert(m ~= "Sandstone" and m ~= "Limestone", "no red rock here")
			-- (Its gentler ground snowy, even in summer.)
			if Landscape.material(x, z, h, 0.3, "summer") == "Snow" then
				snow += 1
			end
		end
		assert(snow > 5, `only {snow} snowy patches on the rim even in summer`)
	end)

	-- ---- Alpenglow Village (shared/SnowTown) ------------------------------------------------------

	local Town = require("../src/shared/SnowTown")
	local Interiors = require("../src/shared/Interiors")
	local Places = require("../src/shared/Places")
	local SINK = 0.6
	local cachedPieces = nil
	local function allPieces()
		if cachedPieces then
			return cachedPieces
		end
		local o = {}
		for _, sp in Town.spots("winter") do
			local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
			for _, p in (if sp.make then sp.make() else sp.pieces) do
				local x = sp.x + p.u * c + p.v * s
				local z = sp.z - p.u * s + p.v * c
				local u, v = Snow.frame(x, z)
				local upright = p.rz and math.abs(math.abs(p.rz) - math.pi / 2) < 0.05
				local y = sp.y - SINK + p.y
				local up = (if upright then p.w else p.h) / 2
				local half = math.max(if upright then p.h else p.w, p.d) / 2
				table.insert(o, { u = u, v = v, x = x, z = z, y = y - up, top = y + up, half = half, p = p, kind = sp.kind })
			end
		end
		cachedPieces = o
		return o
	end

	test("snowcrest: Alpenglow's walk-in shops are furnished, face the plaza and stand on the pad", function()
		local units = Town.units()
		assert(#units == 7, `{#units} walk-ins`)
		local kinds = {}
		local V = Snow.VILLAGE
		local P = Town.PLAZA
		local pu, pv = V.u + (P.a0 + P.a1) / 2, V.v + (P.b0 + P.b1) / 2
		for _, u in units do
			kinds[u.kind] = true
			assert(Interiors.KINDS[u.kind] and table.find(Interiors.ALL, u.kind), `{u.kind} isn't furnished`)
			assert(#Interiors.unit(u.kind, u.w, u.seed) > 100, `{u.kind} is bare inside`)
			-- Its front (-z in its frame) looks out at the plaza (Peak Fuel's at the road).
			local u0, v0 = Snow.frame(u.x, u.z)
			local u1, v1 = Snow.frame(u.x - math.sin(u.yaw) * 10, u.z - math.cos(u.yaw) * 10)
			if u.kind ~= "snowmart" then
				assert((u1 - pu) ^ 2 + (v1 - pv) ^ 2 < (u0 - pu) ^ 2 + (v0 - pv) ^ 2, `{u.name} turns its back on the plaza`)
			else
				assert(Landscape.road(u.x - math.sin(u.yaw) * 30, u.z - math.cos(u.yaw) * 30) < Landscape.road(u.x, u.z), "Peak Fuel's mart faces the road")
			end
			for _, b in { 0, Interiors.DEPTH } do
				for _, a in { -u.w / 2, u.w / 2 } do
					local x = u.x + math.cos(u.yaw) * a + math.sin(u.yaw) * b
					local z = u.z - math.sin(u.yaw) * a + math.cos(u.yaw) * b
					local g = Snow.sample(x, z).h
					assert(math.abs(g - (u.y - 0.6)) < 0.3, `{u.name}: ground {g} under its floor {u.y}`)
				end
			end
		end
		for _, k in { "fondue", "skirent", "tickets", "gear", "bakery", "inn", "snowmart" } do
			assert(kinds[k], `no {k}`)
		end
	end)

	test("snowcrest: nothing of the village stands in a road or floats over the snow", function()
		local list = allPieces()
		assert(#list > 2500 and #list < 9000, `{#list} pieces (detailed but lean)`)
		local V = Snow.VILLAGE
		for _, q in list do
			local p = q.p
			-- (Not the forecourt's slab, flush with the road where cars drive onto it.)
			if p.solid and q.y < V.y + 16 and q.top > V.y + 1 and q.kind ~= "arch" and q.kind ~= "gallery" then
				local d = Landscape.road(q.x, q.z)
				assert(d - q.half > Landscape.ROAD_HALF, `{q.kind} {p.n} in the road at ({q.u}, {q.v})`)
			end
		end
		for _, sp in Town.spots("winter") do
			if sp.kind ~= "roadpaint" and sp.kind ~= "passedge" and sp.kind ~= "gallery" then
				local g = Snow.sample(sp.x, sp.z).h
				assert(sp.y - SINK <= g + 0.9, `{sp.kind} floats {sp.y - SINK - g} over the ground`)
				assert(sp.y - SINK >= g - 1.5, `{sp.kind} is sunk {g - sp.y + SINK} into the ground`)
			end
		end
	end)

	test("snowcrest: the pass and the lake road are painted, the lines on their asphalt", function()
		local edges, centres, reach = 0, 0, 0
		for _, q in allPieces() do
			if q.kind == "roadpaint" and q.p.n ~= "RoadDeck" then
				local p = q.p
				if p.n == "RoadEdgeLine" then
					edges += 1
				elseif p.n == "RoadCentreLine" then
					centres += 1
				end
				local d, _, kind = Landscape.road(q.x, q.z)
				assert(kind == Landscape.WHITEPINE or kind == Landscape.SNOWCREST, `{p.n} off the resort's roads`)
				assert(d < Landscape.ROAD_HALF, `{p.n} off the asphalt ({d})`)
				local g = ground(q.x, q.z)
				assert(q.top > g + 0.1 and q.top < g + 0.45, `{p.n} top {q.top - g} over the road`)
				assert(not p.solid, "paint never blocks a car")
				local _, v = Snow.frame(q.x, q.z)
				reach = math.max(reach, v)
			end
		end
		assert(edges > 200 and centres > 60, `{edges} edge and {centres} middle pieces`)
		assert(reach > Snow.VILLAGE.v - 200, "painted on up to the village")
	end)

	test("snowcrest: through the gorge the asphalt is parts, unbroken, just over the ground and under its lines", function()
		local decks = {}
		for _, sp in Town.spots("winter") do
			if sp.kind == "roadpaint" then
				for _, p in sp.make() do
					if p.n == "RoadDeck" then
						-- (Its top's way along and across, in the world.)
						local yaw = sp.yaw + p.ry
						local cy, sy = math.cos(sp.yaw), math.sin(sp.yaw)
						table.insert(decks, {
							x = sp.x + p.u * cy + p.v * sy,
							z = sp.z - p.u * sy + p.v * cy,
							y = sp.y - SINK + p.y + p.h / 2,
							p = p,
							ax = math.sin(yaw),
							az = math.cos(yaw),
						})
						assert(p.solid and p.coat and p.lod == "both", "driven on, weathered with the road, drawn at any distance")
					end
				end
			end
		end
		-- The top of the deck over a spot, nil where there is none.
		local function deckAt(x: number, z: number): number?
			local best: number? = nil
			for _, d in decks do
				local dx, dz = x - d.x, z - d.z
				local v, u = dx * d.ax + dz * d.az, dx * d.az - dz * d.ax
				if math.abs(u) <= d.p.w / 2 and math.abs(v) <= d.p.d / 2 + 0.02 then
					local y = d.y - math.tan(d.p.rx) * v
					best = math.max(best or -math.huge, y)
				end
			end
			return best
		end
		local seen, lo, hi = 0, math.huge, -math.huge
		for i = 2, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local _, v = Snow.frame(a[1], a[2])
			if v > 8230 and v < 9120 then
				local dx, dz = b[1] - a[1], b[2] - a[2]
				local len = math.sqrt(dx * dx + dz * dz)
				for _, t in { 0, 0.25, 0.5, 0.75 } do
					for _, off in { -16.5, -8, 0, 8, 16.5 } do
						local x, z = a[1] + dx * t + dz / len * off, a[2] + dz * t - dx / len * off
						local y = deckAt(x, z)
						assert(y, `a gap in the asphalt at {x}, {z}`)
						local over = y - ground(x, z)
						lo, hi = math.min(lo, over), math.max(hi, over)
						seen += 1
					end
				end
			end
		end
		assert(seen > 1000, `{seen} spots looked at`)
		assert(lo > 0.02 and hi < 0.22, `the asphalt lies {lo} to {hi} over the ground`)
	end)

	test("snowcrest: every village sign has its words, the arch reads both ways", function()
		local words = {}
		for _, q in allPieces() do
			if q.p.text then
				words[q.p.text] = true
			end
		end
		for _, w in { "SNOWCREST PEAKS", "BACK TO THE FARMS", "ALPENGLOW VILLAGE", "WHITEPINE PASS", "FONDUE & FIRESIDE", "POWDER HOUND", "TICKET HALL", "SUMMIT SUPPLY", "LITTLE STRUDEL", "SLEEPY MARMOT INN", "PEAK FUEL", "LAKE GLASSMERE", "HOT COCOA" } do
			assert(words[w], `no "{w}" sign`)
		end
		for w in words do
			assert(not string.find(w, "\u{00B7}"), `"{w}" has a middle dot`)
		end
	end)

	test("snowcrest: the pinewoods stand off every road, the village, the lake and the places to come", function()
		local Woods = require("../src/shared/SnowWoods")
		local trees = Woods.trees()
		assert(#trees > 1200 and #trees < 4000, `{#trees} pines`)
		for _, t in trees do
			local x, z, y = t[1], t[2], t[3]
			local u, v = Snow.frame(x, z)
			assert(Woods.clear(x, z, u, v), `a pine where it shouldn't be at ({u}, {v})`)
			assert(Landscape.road(x, z) > Landscape.SHOULDER + 10, "a pine on a road")
			local g = Snow.sample(x, z).h
			assert(y <= g + 0.2 and y > g - 4, `a pine's foot at {y - g} from the snow`)
		end
	end)

	test("snowcrest: Snowcrest Peaks is on the map, in the Warp menu once found, and banners as you arrive", function()
		local sc = Places.get("snowcrest")
		assert(sc and sc.pin and sc.warp and Places.FINDABLE.snowcrest, "a pin and a Warp row once found")
		assert(math.max(math.abs(sc.pinX), math.abs(sc.pinZ)) < R, "the pin is on the map")
		local V = Snow.VILLAGE
		local x, z = Snow.toWorld(V.u, V.v)
		local at = Places.at(x, z)
		assert(at and at.id == "alpenglow", `the village's banner is {at and at.id or "nothing"}`)
		local lx, lz = Snow.toWorld(Snow.LAKE.u, Snow.LAKE.v)
		local atL = Places.at(lx, lz)
		assert(atL and atL.id == "glassmere", `the lake's banner is {atL and atL.id or "nothing"}`)
		local gx, gz = Snow.toWorld(0, Snow.CORNER_V + 100)
		local atG = Places.at(gx, gz)
		assert(atG and atG.id == "whitepine", `the gorge's banner is {atG and atG.id or "nothing"}`)
		local ox, oz = Snow.toWorld(700, 10500)
		local atO = Places.at(ox, oz)
		assert(atO and atO.id == "snowcrest", `the open valley's banner is {atO and atO.id or "nothing"}`)
		local Book = require("../src/shared/ExplorerBook")
		for _, id in { "snowcrest", "whitepine", "alpenglow", "glassmere" } do
			local found = false
			for _, pg in Book.PAGES do
				found = found or pg.id == "place:" .. id
			end
			assert(found, `{id} has no Explorer's Book page`)
		end
		local s = Places.spot("snowcrest")
		assert(Landscape.road(s.x, s.z) < Landscape.ROAD_HALF, "set down on the road")
		local ahead = Places.at(s.x + s.dx * 150, s.z + s.dz * 150)
		assert(ahead and ahead.id == "alpenglow", `150 on is {ahead and ahead.id or "nowhere"}`)
		local Signposts = require("../src/shared/Signposts")
		local n = 0
		for _, sg in Signposts.all() do
			for _, r in sg.rows do
				if r.text == "Snowcrest Peaks" then
					n += 1
				end
			end
		end
		assert(n >= 2, `{n} signs point to Snowcrest Peaks`)
	end)
end
