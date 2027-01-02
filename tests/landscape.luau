--!nocheck
-- Tests for shared/Landscape, the countryside past the last ring road: it fits server/World, it
-- leaves the ring road and the world's edge level, and its roads are gentle enough to drive.

local World = require("../src/server/World")
local Landscape = require("../src/shared/Landscape")

return function(test)
	test("landscape: in step with the world's plots, roads and edge", function()
		assert(Landscape.PITCH == World.PITCH, "pitch")
		assert(Landscape.OUTSKIRTS == World.OUTSKIRTS, "outskirts")
		assert(Landscape.FARMLAND == World.FARMLAND, "farmland")
		local _, gz = World.originXZ(World.COUNT - 1)
		local ring = math.max(math.abs(gz), math.abs(select(1, World.originXZ(World.COUNT - 1)))) + World.PITCH / 2
		assert(Landscape.INNER == ring + World.ROAD_W / 2 + 3, `band starts at {Landscape.INNER}, ring kerb at {ring + World.ROAD_W / 2 + 3}`)
	end)

	test("landscape: the track into the south cliffs is gentle, and ends at sheer rock", function()
		local L = Landscape.LAB
		local last = nil
		for z = L.z0 + 4, L.face - 1, 4 do
			local x = Landscape.labTrackX(z)
			local mid = Landscape.sample(x, z).h
			for _, q in { -6, 6 } do
				assert(math.abs(Landscape.sample(x + q, z).h - mid) < 1.2, `level across at z {z}`)
			end
			assert(last == nil or math.abs(mid - last) < 4 * 0.27, `too steep at z {z}: {mid - (last or 0)}`)
			last = mid
			assert(z < 5430 or Landscape.material(x, z, Landscape.sample(x, z), 0.1, "winter") == "Ground", `earth at z {z}`)
		end
		assert(math.abs(last - L.floor) < 0.3, `at the rock {last}`)
		-- Rock enough over the mouth, and over every room behind it.
		for x = L.x - L.HALF - 6, L.x + L.HALF + 6, 5 do
			assert(Landscape.sample(x, L.face + 16).h > L.floor + L.ROOF + 40, `rock over the mouth at {x}`)
		end
		assert(Landscape.clearing(Landscape.labTrackX(5600), 5600), "nothing grows on it")
	end)

	test("landscape: the rim's hidden wall is open at the lab's mouth, and nowhere else", function()
		local L = Landscape.LAB
		local crossed, whole, left = 0, 0, 0
		for _, w in Landscape.rimWall() do
			local long = math.sqrt((w[3] - w[1]) ^ 2 + (w[4] - w[2]) ^ 2)
			whole += long
			for _, c in Landscape.labOpened(w) do
				left += math.sqrt((c[3] - c[1]) ^ 2 + (c[4] - c[2]) ^ 2)
				if c[2] > 5700 and math.min(c[1], c[3]) < L.x + L.HALF and math.max(c[1], c[3]) > L.x - L.HALF then
					crossed += 1
				end
			end
		end
		assert(crossed == 0, "the way in is walled up")
		assert(math.abs(whole - left - 2 * (L.HALF + 4)) < 3, `{whole - left} studs open`)
		-- And the rock itself stands there until it's opened.
		assert(Landscape.labBore(L.x, L.face + 4) == nil and Landscape.labSkin(L.x, L.face + 4), "solid at the face")
		assert(Landscape.labBore(L.x, L.face + 14) == L.floor - 1, "hollow behind it")
	end)

	test("landscape: level beside the ring road and at the world's edge", function()
		for k = 0, 199 do
			local a = k / 200 * 2 * math.pi
			local dx, dz = math.cos(a), math.sin(a)
			local m = math.max(math.abs(dx), math.abs(dz))
			-- Just past the ring road's kerb, off the roads in: flat, just under the kerb's top.
			local x, z = dx / m * (Landscape.INNER + 10), dz / m * (Landscape.INNER + 10)
			local s = Landscape.sample(x, z)
			if s.road > 40 then
				assert(math.abs(s.h - -1.2) < 0.01, `verge at {x},{z} is {s.h}`)
			end
			-- At the edge, down where the far land carries on.
			local ex, ez = dx / m * (Landscape.REACH - 1), dz / m * (Landscape.REACH - 1)
			local e = Landscape.sample(ex, ez)
			-- (Except where Velora's outskirts lie past the edge: the rim's cliffs run on into theirs.
			-- So too by the +x/+z corner, into the Sundown Badlands' high ground, shared/Desert.)
			-- (And by the +x/-z corner, into Snowcrest Peaks' mountains, shared/Snowcrest.)
			if Landscape.cornerAlong(ex, ez) > Landscape.LOBE_END and Landscape.sundownAlong(ex, ez) > Landscape.DESERT_END and Landscape.whitepineAlong(ex, ez) > Landscape.DESERT_END then
				assert(e.h < 2 and e.h > -20, `edge at {ex},{ez} is {e.h}`)
			end
		end
	end)

	test("landscape: roads climb gently and stay inside the band", function()
		for r, road in Landscape.ROADS do
			for i = 1, #road - 1 do
				local a, b = road[i], road[i + 1]
				local run = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
				if run > 1 then
					local grade = math.abs(b[3] - a[3]) / run
					assert(grade < 0.11, `road {r} point {i}: grade {grade}`)
				end
				local m = math.max(math.abs(a[1]), math.abs(a[2]))
				assert(m >= Landscape.INNER - 5 and m < Landscape.REACH - 60, `road {r} point {i} at {m}`)
			end
		end
		-- Each road in starts level with the ring road.
		for r = 2, Landscape.FARM_ROAD - 1 do
			assert(math.abs(Landscape.ROADS[r][1][3] - -0.6) < 0.01, `road {r} starts at {Landscape.ROADS[r][1][3]}`)
		end
	end)

	test("landscape: the ground under a road is the road's top", function()
		for _, road in Landscape.ROADS do
			for i = 1, #road, 7 do
				local p = road[i]
				if not Landscape.underBridge(p[1], p[2]) then
					local s = Landscape.sample(p[1], p[2])
					assert(math.abs(s.h - p[3]) < 0.5, `road at {p[1]},{p[2]}: ground {s.h}, road {p[3]}`)
				end
			end
		end
	end)

	test("landscape: the lake is shallow over Horizon's apron and the bridge spans it", function()
		local b = Landscape.BRIDGE
		for z = b.z0, b.z1, 20 do
			for x = b.x - 500, b.x + 500, 20 do
				local s = Landscape.sample(x, z)
				assert(s.h > -20, `lake bed at {x},{z} is {s.h}`)
			end
		end
		-- The loop crosses where the water is, and lands on dry ground at both ends.
		assert(Landscape.lakeQ(b.x, (b.z0 + b.z1) / 2) < 1, "no water under the bridge's middle")
		assert(Landscape.lakeQ(b.x, b.z0 - 30) > 1 and Landscape.lakeQ(b.x, b.z1 + 30) > 1, "a bridge end in the water")
	end)

	test("landscape: trees stand clear of roads, water and each other's spot", function()
		local trees = Landscape.trees("winter")
		-- (Up to ~170 of them are the thick pines round Hollow Pines Funland; the west hills and the
		-- pass got more clumps on 2026-12-18.)
		assert(#trees > 250 and #trees < 900, `{#trees} trees`)
		for _, t in trees do
			local d = Landscape.road(t[1], t[2])
			assert(d > 30, `tree on a road at {t[1]},{t[2]}`)
			assert(Landscape.lakeQ(t[1], t[2]) > 1.3, "tree in the lake")
			assert(Landscape.inside(t[1], t[2]), "tree outside the band")
		end
	end)

	test("landscape: farmland past the mountains, with farms on level yards off the Farm Loop", function()
		assert(Landscape.CITY_STREET == Landscape.FARM_ROAD + 5, `downtown's streets start at road {Landscape.CITY_STREET}`)
		-- Each gorge road joins the Country Loop to the Farm Loop.
		for r = Landscape.FARM_ROAD + 1, Landscape.FARM_ROAD + 4 do
			local g = Landscape.ROADS[r]
			local a, b = g[1], g[#g]
			assert(math.max(math.abs(a[1]), math.abs(a[2])) < Landscape.COUNTRY - 400, `gorge {r} starts at {a[1]},{a[2]}`)
			assert(math.max(math.abs(b[1]), math.abs(b[2])) > Landscape.COUNTRY + 400, `gorge {r} ends at {b[1]},{b[2]}`)
		end
		-- Fields lie low: no mountains past the foot, only knolls (Landscape.KNOLL) between the roads.
		for k = 0, 99 do
			local a = k / 100 * 2 * math.pi
			local dx, dz = math.cos(a), math.sin(a)
			local m = math.max(math.abs(dx), math.abs(dz))
			for _, out in { 300, 800, 1300 } do
				local x, z = dx / m * (Landscape.COUNTRY + out), dz / m * (Landscape.COUNTRY + out)
				local s = Landscape.sample(x, z)
				-- (The rim's mountains at the edge are their own: tests/rim.)
				if Landscape.rim(x, z) <= 0 then
					assert(s.h > -4 and s.h < 40 + Landscape.KNOLL, `field at {x},{z} is {s.h}`)
				end
			end
		end
		local farms = Landscape.FARMS
		assert(#farms > 40 and #farms < 90, `{#farms} farms`)
		local kinds = {}
		for _, f in farms do
			kinds[f.kind] = true
			-- The yard is level at the road's top, clear of the roads, inside the farmland.
			for _, c in { { 0, 0 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
				local x = f.x + f.ax * c[1] * (Landscape.YARD_W / 2 - 2) + f.ox * c[2] * (Landscape.YARD_D / 2 - 2)
				local z = f.z + f.az * c[1] * (Landscape.YARD_W / 2 - 2) + f.oz * c[2] * (Landscape.YARD_D / 2 - 2)
				local s = Landscape.sample(x, z)
				assert(math.abs(s.h - f.y) < 0.5, `farm {f.seed} yard at {x},{z}: {s.h} vs {f.y}`)
				assert(s.road > Landscape.SHOULDER, `farm {f.seed} yard on a road`)
				local m = math.max(math.abs(x), math.abs(z))
				assert(m > Landscape.COUNTRY + 100 and m < Landscape.REACH - 60, `farm {f.seed} at {m}`)
			end
		end
		for _, k in { "barn", "dairy", "windmill", "orchard", "hay" } do
			assert(kinds[k], `no {k} farm`)
		end
		-- Two farms never share ground.
		for i = 1, #farms do
			for j = i + 1, #farms do
				local d = math.sqrt((farms[i].x - farms[j].x) ^ 2 + (farms[i].z - farms[j].z) ^ 2)
				assert(d > Landscape.YARD_W + 30, `farms {i} and {j} overlap`)
			end
		end
	end)

	test("landscape: each farm's pieces stand in its yard, with a simple far shape and few parts", function()
		local FarmProps = require("../src/shared/FarmProps")
		for _, kind in { "barn", "dairy", "windmill", "orchard", "hay" } do
			for _, season in { "winter", "summer" } do
				local near, mid, fine = 0, 0, 0
				for _, p in FarmProps.pieces(kind, 7, season) do
					assert(p.w > 0 and p.h > 0 and p.d > 0, `{kind} {p.n} has no size`)
					assert(math.abs(p.u) < Landscape.YARD_W / 2 + 5, `{kind} {p.n} off the yard at u {p.u}`)
					assert(p.v > -(Landscape.YARD_GAP + Landscape.YARD_D / 2) + Landscape.SHOULDER and p.v < Landscape.YARD_D / 2 + 5, `{kind} {p.n} off the yard at v {p.v}`)
					if p.lod == "fine" then
						fine += 1
					elseif p.lod ~= "mid" then
						near += 1
					end
					if p.lod == "mid" or p.lod == "both" then
						mid += 1
					end
					if p.s == "Ball" then
						assert(p.w == p.h and p.h == p.d, `{kind} {p.n}: Roblox balls are round`)
					elseif p.s == "Cylinder" then
						assert(math.abs(p.h - p.d) < 1e-6, `{kind} {p.n}: Roblox cylinders are round`)
					end
				end
				-- (The gate's giant figure is up to about 40 of them: FarmProps.look.)
				-- (With the see-through rooms and the sculpted animals a dairy farm comes to about 340.)
				assert(near > 120 and near < 350, `{kind}: {near} near parts`)
				-- (Close-up parts are drawn within 170 studs only; the house and barn insides, their see-through windows and the upstairs rooms are most of them.)
				assert(fine < 620, `{kind}: {fine} close-up parts`)
				-- (A windmill: tower, cap, axle, hub and four spars with their sails, 18; the giant
				-- figure's body up to 6 more.)
				assert(mid >= 3 and mid < 26, `{kind}: {mid} far parts`)
			end
		end
	end)

	test("landscape: every farm has its own name and look, its giant figure clear of the yard's things", function()
		local FarmProps = require("../src/shared/FarmProps")
		local names, looks = {}, {}
		for i, f in Landscape.FARMS do
			local l = FarmProps.look(f.kind, f.seed)
			-- (Not even their first words: "Quill Field Farm" and "Quill Field Dairy" read as one.)
			local first = string.gsub(l.name, " [%u]+$", "")
			assert(not names[first], `two farms called {first}`)
			names[first] = true
			local key = l.paint.word .. " " .. l.figure.id
			assert(not looks[key], `two farms with a {key}`)
			looks[key] = true
			-- Next-door farms differ in both paint and figure.
			local g = Landscape.FARMS[i + 1]
			if g then
				local m = FarmProps.look(g.kind, g.seed)
				assert(m.paint ~= l.paint and m.figure ~= l.figure, `{l.name} and {m.name} look alike`)
			end
			-- The figure's footprint (and its plinth) never meets anything else standing in the yard.
			local list = FarmProps.pieces(f.kind, f.seed, "summer")
			local function box(p: any): (number, number, number, number)
				local c, s = math.abs(math.cos(p.ry or 0)), math.abs(math.sin(p.ry or 0))
				local hu, hv = (p.w * c + p.d * s) / 2, (p.w * s + p.d * c) / 2
				return p.u - hu, p.u + hu, p.v - hv, p.v + hv
			end
			local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
			local count = 0
			for _, p in list do
				if p.figure then
					count += 1
					if p.y - p.h / 2 < 3 then
						local a, b, c, d = box(p)
						u0, u1, v0, v1 = math.min(u0, a), math.max(u1, b), math.min(v0, c), math.max(v1, d)
					end
				end
			end
			assert(count > 10, `{l.name}: no giant figure`)
			for _, p in list do
				if not p.figure and p.lod ~= "mid" and p.y - p.h / 2 < 3 and p.y + p.h / 2 > 0.3 then
					local a, b, c, d = box(p)
					assert(b <= u0 or a >= u1 or d <= v0 or c >= v1, `{l.name}: its {l.figure.id} meets the {p.n} at {p.u}, {p.v}`)
				end
			end
		end
	end)

	test("landscape: quests that send you to a farm name it and say how to know it", function()
		local FarmProps = require("../src/shared/FarmProps")
		local SideQuests = require("../src/shared/SideQuests")
		local Catacombs = require("../src/shared/Catacombs")
		assert(string.find(Catacombs.SHACK_WAY, "barn, giant", 1, true) or string.find(Catacombs.SHACK_WAY, "barn, water", 1, true), Catacombs.SHACK_WAY)
		for _, q in SideQuests.LIST do
			if q.id == "hay" then
				for _, st in q.steps do
					local f = (st :: any).farm
					assert(string.find(st.text, FarmProps.words(f.kind, f.seed), 1, true), `hay step doesn't name its farm: {st.text}`)
				end
			end
		end
		-- No quest still says "a farm" or "the next farm" without naming it.
		for _, q in SideQuests.LIST do
			for _, st in q.steps do
				assert(not string.find(st.text, "a far farm", 1, true) and not string.find(st.text, "to the next farm", 1, true), `{q.id}: {st.text}`)
			end
		end
	end)

	test("landscape: farm vehicles and animals stand on the ground, not in it or over it", function()
		local FarmProps = require("../src/shared/FarmProps")
		-- How low a piece reaches (its corners turned as Roblox turns them).
		local function bottom(p: any): number
			local hw, hh, hd = p.w / 2, p.h / 2, p.d / 2
			if p.s == "Cylinder" then
				hh, hd = p.h / 2, p.h / 2
			end
			local lo = math.huge
			for _, cx in { -hw, hw } do
				for _, cy in { -hh, hh } do
					for _, cz in { -hd, hd } do
						-- rz about v, then rx about u (ry doesn't change height).
						local cz_, sz_ = math.cos(p.rz or 0), math.sin(p.rz or 0)
						local y1 = cx * sz_ + cy * cz_
						local cxr, sxr = math.cos(p.rx or 0), math.sin(p.rx or 0)
						local y2 = y1 * cxr - cz * sxr
						lo = math.min(lo, p.y + y2)
					end
				end
			end
			return lo
		end
		for _, kind in { "tractor", "wagon", "cow", "sheep", "horse", "deer", "pig", "hen", "scarecrow", "bale", "mailbox" } do
			local lo = math.huge
			for _, p in FarmProps.gallery(kind, "summer") do
				if p.s ~= "Ball" then
					lo = math.min(lo, bottom(p))
				else
					lo = math.min(lo, p.y - p.h / 2)
				end
			end
			assert(lo > -0.35 and lo < 0.15, `{kind} stands at {lo}`)
		end
		-- In a yard (sunk SINK into the ground) the tractor is lifted back up by SINK.
		for _, p in FarmProps.pieces("barn", 7, "summer") do
			if p.n == "Tyre" then
				assert(p.y - p.h / 2 > FarmProps.SINK - 0.1, `tractor tyre at {p.y - p.h / 2}`)
			end
		end
	end)

	test("landscape: crops stand in the row fields' green stripes, on the ground, a few parts a cell", function()
		local FarmProps = require("../src/shared/FarmProps")
		local any = 0
		for _, season in { "summer", "fall", "spring", "winter" } do
			for ix = -60, 59, 5 do
				for _, iz in { -58, -52, 45, 52 } do
					local drawn = 0
					for _, p in FarmProps.crops(Landscape, ix, iz, season) do
						assert(season ~= "winter", "crops in winter")
						if p.lod ~= "fine" then
							drawn += 1
						end
						assert(Landscape.fieldKind(p.u, p.v) == "rows", `{p.n} off a row field at {p.u},{p.v}`)
						assert(Landscape.road(p.u, p.v) > Landscape.SHOULDER, `{p.n} on a road`)
						if p.n == "Crop" then
							any += 1
							local g = Landscape.sample(p.u, p.v).h
							assert(math.abs(p.y - p.h / 2 - (g - 0.4)) < 1, `crop row at {p.y - p.h / 2} on ground {g}`)
						end
					end
					assert(drawn < 260, `crop cell {ix},{iz}: {drawn} parts`)
				end
			end
		end
		assert(any > 50, `only {any} crop rows`)
	end)

	test("landscape: the fields' trees and animals stay off the roads, with a sane part count", function()
		local FarmProps = require("../src/shared/FarmProps")
		local C = FarmProps.CELL
		local total, animals, cells = 0, 0, 0
		for ix = -16, 15 do
			for _, iz in { -15, -14, -13, -11, 10, 12, 13, 14 } do
				local pieces, herd = FarmProps.cell(Landscape, ix, iz, "summer")
				cells += 1
				for _, p in pieces do
					total += if p.lod == "fine" then 0 else 1
				end
				animals += #herd
				local drawn = 0
				for _, p in pieces do
					if p.lod ~= "fine" then
						drawn += 1
					end
				end
				assert(drawn < 260, `cell {ix},{iz}: {drawn} pieces`)
				for _, p in pieces do
					if p.n == "Pole" or p.n == "Crossarm" then
						-- Telephone poles stand on the verge, just off the road.
						assert(Landscape.road(p.u, p.v) > Landscape.SHOULDER + 1, `{p.n} on a road at {p.u},{p.v}`)
					elseif p.n == "Insulator" or p.n == "ArmBrace" then
						-- (Up on the crossarm, its road end over the verge, never over the asphalt.)
						assert(Landscape.road(p.u, p.v) > Landscape.ROAD_HALF + 2, `{p.n} over a road at {p.u},{p.v}`)
					elseif p.n ~= "Wire" and not p.a then
						assert(Landscape.road(p.u, p.v) > 24, `{p.n} on a road at {p.u},{p.v}`)
					end
				end
				for _, a in herd do
					assert(Landscape.road(a.x, a.z) > 30, `{a.kind} on a road`)
				end
			end
		end
		assert(animals > cells / 2, `only {animals} animals in {cells} cells`)
		assert(total / cells < 110, `{total / cells} pieces a cell`)
	end)

	test("landscape: downtown's streets lie level and its avenues reach the Farm Loop", function()
		local y = Landscape.CITY_Y
		assert(y > -2 and y < 30, `downtown at {y}`)
		for r = Landscape.CITY_STREET, #Landscape.ROADS - 2 do
			for _, p in Landscape.ROADS[r] do
				assert(math.abs(p[3] - y) < 0.01, `street {r} at {p[3]}`)
				assert(Landscape.cityDistance(p[1], p[2]) <= 0, `street {r} leaves downtown`)
			end
		end
		local loop = Landscape.ROADS[Landscape.FARM_ROAD]
		for r = #Landscape.ROADS - 1, #Landscape.ROADS do
			local e = Landscape.ROADS[r][#Landscape.ROADS[r]]
			local hit = false
			for _, q in loop do
				if q[1] == e[1] and q[2] == e[2] then
					hit = true
				end
			end
			assert(hit, `avenue {r} doesn't end on the Farm Loop`)
		end
		-- No farm in or next to downtown, and the ground there is level.
		for _, f in Landscape.FARMS do
			assert(Landscape.cityDistance(f.x, f.z) > 250, `farm {f.seed} by downtown`)
		end
		for x = Landscape.CITY_LO, Landscape.CITY_HI, 37 do
			for z = Landscape.CITY_LO, Landscape.CITY_HI, 41 do
				assert(math.abs(Landscape.sample(x, z).h - y) < 0.3, `downtown ground at {x},{z}`)
			end
		end
	end)

	test("landscape: downtown's buildings stand on their blocks, clear of the streets", function()
		local Downtown = require("../src/shared/Downtown")
		local spots = Downtown.spots(Landscape, "winter")
		local towers, parts = 0, 0
		for _, s in spots do
			for _, p in s.pieces do
				-- (Close-up trims, "fine", are drawn within 170 studs only.)
				if p.lod ~= "fine" then
					parts += 1
				end
				if p.n == "Tower" or p.n == "Base" then
					-- Every corner of its footprint is off the street and its pavement.
					for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
						local x, z = s.x + p.u + c[1] * p.w / 2, s.z + p.v + c[2] * p.d / 2
						assert(Landscape.road(x, z) > Landscape.SHOULDER + 2, `{p.n} on a street at {x},{z}`)
						assert(Landscape.cityDistance(x, z) <= 0, `{p.n} outside downtown`)
					end
				end
				if p.n == "Tower" then
					towers += 1
				end
			end
		end
		for _, q in Downtown.props(Landscape) do
			if q.name == "car" then
				-- Parked at a kerb, in the street's outer lane, clear of the crossings.
				local x, z = q.x, q.z
				local r = Landscape.road(x, z)
				assert(r > Landscape.ROAD_HALF - 7 and r < Landscape.ROAD_HALF - 2, `car at {x},{z} {r} from the street's middle`)
				for _, a in Landscape.CITY_LINES do
					for _, b in Landscape.CITY_LINES do
						assert(math.max(math.abs(x - a), math.abs(z - b)) > Landscape.ROAD_HALF + 12, `car in the crossing at {a},{b}`)
					end
				end
			end
		end
		assert(towers >= 25, `{towers} towers`)
		-- (Walk-in shopfronts on every street side since 2026-12-14, each its own style with its own
		-- signs, and cast-iron lanterns with the town's banners; drawn only near, by distance. Round
		-- any one crossing is far fewer: tests/metro's budget is the one per view.)
		-- (5,400 since its 60 corners became shops of their own, 2027-01-01: the street's whole part count
		-- rose 6% on a PC and 2% on a phone, tools/perf/citycensus.)
		-- (6,500 since the low blocks are rows of separate buildings on paved, kerbed walks, 2027-01-02: the
		-- street's whole part count rose 3% on a PC and 7% on a phone.)
		-- (6,700 since the crossings' stripes run curb to curb, 2027-01-02. The new trees are four pieces
		-- each in place of up to twenty five.)
		assert(parts < 6700, `{parts} pieces downtown`)
	end)

	test("landscape: Highvale's street floors are walk-in shops, its streets dressed with real models", function()
		local Downtown = require("../src/shared/Downtown")
		local units = Downtown.units(Landscape)
		assert(#units >= 40, `{#units} shops in Highvale`)
		local lobbies = 0
		for _, u in units do
			if u.kind == "lobby" then
				lobbies += 1
			end
			assert(u.w >= 22, "a shop too narrow")
			assert(u.y > Landscape.CITY_Y and u.y < Landscape.CITY_Y + 1, "the shop's floor just over the street")
			-- Its door faces a street.
			local dx, dz = -math.sin(u.yaw), -math.cos(u.yaw)
			assert(Landscape.road(u.x + dx * 20, u.z + dz * 20) < Landscape.road(u.x, u.z), "a shop facing away from its street")
		end
		assert(lobbies >= 3, `only {lobbies} tower lobbies in Highvale`)
		-- (Its lamps are shared/StreetKit's cast-iron lanterns since 2026-12-14: each a plinth, post,
		-- rings, a four-paned lantern with its frame, cap and finial, and the town's banner.)
		local lanterns, frames, banners = 0, 0, 0
		for _, s in Downtown.spots(Landscape, "summer") do
			for _, p in s.pieces do
				assert(p.n ~= "Car" and p.n ~= "Leaves" and p.n ~= "Trunk" and p.n ~= "LampPost", `a stand-in {p.n} in Highvale`)
				if p.n == "LanternGlass" then
					lanterns += 1
					assert(p.lamp, "a lantern that won't light at night")
				elseif p.n == "LanternFrame" then
					frames += 1
				elseif p.n == "Banner" then
					banners += 1
					assert(p.text == "HIGH\nVALE", "Highvale's banner")
				end
			end
		end
		assert(lanterns >= 40 and frames == lanterns * 4 and banners == lanterns - 8, -- (the eight round the square's fountain hang none)
			 `{lanterns} lanterns, {frames} frames, {banners} banners`)
		local cars, trees = 0, 0
		for _, q in Downtown.props(Landscape) do
			if q.name == "car" then
				cars += 1
			elseif q.name == "tree@1" or q.name == "pine@1" then
				trees += 1
			end
		end
		assert(cars >= 10 and trees >= 30, `{cars} cars, {trees} trees`)
	end)

	test("landscape: Highvale's crossings line up: stripes, stop lines, yellow lines, curb plates and the brick strip", function()
		local Downtown = require("../src/shared/Downtown")
		local lines = Landscape.CITY_LINES
		-- How far a place is from the nearest street's middle.
		local function off(a: number): number
			local best = math.huge
			for _, l in lines do
				best = math.min(best, math.abs(a - l))
			end
			return best
		end
		local stops, plates = 0, 0
		for _, s in Downtown.spots(Landscape, "summer") do
			local ends, stop, zebra = {}, {}, {}
			for _, p in s.pieces do
				if p.n == "StopLine" then
					stops += 1
					local alongU = p.w < p.d
					table.insert(stop, { near = math.abs(if alongU then p.u else p.v) - math.min(p.w, p.d) / 2, inner = math.abs(if alongU then p.v else p.u) - math.max(p.w, p.d) / 2, outer = math.abs(if alongU then p.v else p.u) + math.max(p.w, p.d) / 2 })
				elseif p.n == "Centre" then
					table.insert(ends, { at = math.max(p.u, p.v) - math.max(p.w, p.d) / 2, half = math.abs(math.min(p.u, p.v)) + math.min(p.w, p.d) / 2 })
				elseif p.n == "Zebra" then
					table.insert(zebra, { mid = math.abs(if p.w > p.d then p.u else p.v), edge = math.abs(if p.w > p.d then p.v else p.u) + math.min(p.w, p.d) / 2, far = math.abs(if p.w > p.d then p.u else p.v) + math.max(p.w, p.d) / 2 })
				elseif p.n == "TreeGrateRim" then
					local d = math.min(off(s.x + p.u) + p.w / 2, off(s.z + p.v) + p.d / 2)
					assert(d <= 22.2, `a tree grate {d} out runs over the edge of the bricks`)
				elseif p.n == "LanternFoot" and off(s.x + p.u) < 24 or p.n == "LanternFoot" and off(s.z + p.v) < 24 then
					local d = math.min(off(s.x + p.u), off(s.z + p.v))
					assert(math.abs(d - Downtown.FURNITURE) < 0.01, `a lantern {d} from the street's middle`)
				end
			end
			local widest = 0
			for _, z in zebra do
				widest = math.max(widest, z.edge)
			end
			for _, q in stop do
				assert(math.abs(q.outer - widest) < 0.01, `a stop line ends at {q.outer}, the stripes at {widest}`)
				assert(q.near > zebra[1].far + 0.5, "a stop line on the stripes")
				for _, e in ends do
					assert(math.abs(e.at - q.near) < 0.01 and q.inner >= 0.7 - 0.01, `the yellow lines end at {e.at}, the stop line starts at {q.near}`)
				end
			end
			for _, p in s.pieces do
				if p.n == "KerbPlate" then
					plates += 1
					assert(math.abs(math.max(math.abs(p.u), math.abs(p.v)) - zebra[1].mid) < 0.01, "a curb plate off its crossing")
				end
			end
		end
		assert(stops >= 60 and plates >= 100, `{stops} stop lines, {plates} plates`)
	end)

	test("landscape: no tree, lamp or parked thing stands in a Highvale shop's doorway, and the trees keep between the signs", function()
		local Downtown = require("../src/shared/Downtown")
		local doors = {}
		for _, list in { Downtown.units(Landscape), Downtown.corners(Landscape) } do
			for _, u in list do
				table.insert(doors, u)
			end
		end
		-- How far along the street from the nearest door it stands in front of.
		local function toDoor(x: number, z: number): number
			local best = math.huge
			for _, u in doors do
				local dx, dz = x - u.x, z - u.z
				local along = dx * math.cos(u.yaw) - dz * math.sin(u.yaw)
				local out = math.sqrt(math.max(0, dx * dx + dz * dz - along * along))
				if out < 30 then
					best = math.min(best, math.abs(along))
				end
			end
			return best
		end
		local trees = 0
		for _, q in Downtown.props(Landscape) do
			if q.slim then
				trees += 1
				assert(toDoor(q.x, q.z) >= 4.5, `a tree {toDoor(q.x, q.z)} from the middle of a doorway at {q.x}, {q.z}`)
			end
		end
		assert(trees >= 20, `{trees} street trees`)
		for _, s in Downtown.spots(Landscape, "summer") do
			for _, p in s.pieces do
				if p.n == "LanternFoot" then
					assert(toDoor(s.x + p.u, s.z + p.v) >= 4, `a lantern in a doorway at {s.x + p.u}, {s.z + p.v}`)
				end
			end
		end
	end)

	test("landscape: nothing stands on the paths of Highvale Square", function()
		local Downtown = require("../src/shared/Downtown")
		local mid = (Landscape.CITY_LINES[1] + Landscape.CITY_LINES[2]) / 2
		local trees = 0
		for _, q in Downtown.props(Landscape) do
			local u, v = math.abs(q.x - mid), math.abs(q.z - mid)
			if u < 78 and v < 78 then
				trees += 1
				assert(math.min(u, v) > 8, `{q.name} on a path at {q.x}, {q.z}`)
			end
		end
		assert(trees == 8, `{trees} trees in the square`)
		-- The picnics and the flower patches: off the paths, and clear of the trees, each other and what
		-- the quests stand on the lawn.
		local taken: { { any } } = {}
		for _, q in Downtown.props(Landscape) do
			table.insert(taken, { q.x - mid, q.z - mid, 2, q.name })
		end
		for _, g in require("../src/shared/QuestProps").build("summer") do
			table.insert(taken, { g.x - mid, g.z - mid, 3, g.id })
		end
		for _, set in { { Downtown.PICNICS, 5.9, "picnic" }, { Downtown.PATCHES, 4, "flowers" } } :: { { any } } do
			for _, q in set[1] do
				assert(math.min(math.abs(q[1]), math.abs(q[2])) > 6 + set[2], `{set[3]} on a path at {q[1]}, {q[2]}`)
				assert(math.max(math.abs(q[1]), math.abs(q[2])) + set[2] < 77, `{set[3]} over the lawn's edge at {q[1]}, {q[2]}`)
				for _, o in taken do
					assert(math.sqrt((q[1] - o[1]) ^ 2 + (q[2] - o[2]) ^ 2) > set[2] + o[3], `{set[3]} at {q[1]}, {q[2]} on {o[4]}`)
				end
				table.insert(taken, { q[1], q[2], set[2], set[3] })
			end
		end
	end)

	test("landscape: Highvale's low blocks are rows of buildings, nothing hangs over the lanterns or stands twice", function()
		local Downtown = require("../src/shared/Downtown")
		local seen, kerbs, rows, signs = {}, 0, 0, {}
		local reach = (Landscape.CITY_LINES[1] - Landscape.CITY_LINES[2]) / 2 - Downtown.FURNITURE -- (the lanterns' line, from a block's middle)
		for _, s in Downtown.spots(Landscape, "winter") do
			for _, p in s.pieces do
				local key = `{p.n} {s.x + p.u} {p.y} {s.z + p.v} {p.w} {p.h} {p.d} {p.ry} {p.rx} {p.rz}`
				if p.n == "Dumpster" or p.n == "Kerb" or p.n == "EscapeLanding" then
					assert(not seen[key], `two of {key}`)
					seen[key] = true
				end
				kerbs += if p.n == "Kerb" then 1 else 0
				rows += if p.n == "RowCornice" then 1 else 0
				if p.n == "StreetSign" then
					signs[p.text] = true
				elseif p.n == "Tower" and p.y - p.h / 2 < 30 then
					local block = (Landscape.CITY_LINES[1] + Landscape.CITY_LINES[2]) / 2
					local step = math.abs(Landscape.CITY_LINES[1] - Landscape.CITY_LINES[2])
					for _, q in { { s.x + p.u, p.w }, { s.z + p.v, p.d } } do
						local off = (q[1] - block) % step
						off = if off > step / 2 then step - off else off
						assert(off + q[2] / 2 + 3 < math.abs(reach), `{p.n} hangs over the lanterns at {s.x + p.u}, {s.z + p.v}`)
					end
				end
				assert(p.art ~= "mural-greetings", "Velora's postcard in Highvale")
			end
		end
		assert(kerbs == 64, `{kerbs} kerbs`)
		assert(rows >= 60, `{rows} row buildings`)
		for _, n in { "ORCHARD AVE", "CHAPEL AVE", "GRANARY AVE", "MEADOW ST", "BRIDGE ST", "HARVEST ST" } do
			assert(signs[n], `no sign for {n}`)
		end
		-- (Its street names are its own, none of Velora's.)
		local Metro = require("../src/shared/Metro")
		for _, list in { Metro.AVENUES, Metro.STREETS } do
			for _, n in list do
				assert(not table.find(Downtown.AVENUES, n) and not table.find(Downtown.STREETS, n), `{n} is Velora's`)
			end
		end
	end)

	test("landscape: roads meet level: no ledge across the asphalt where one joins or crosses another", function()
		-- (Kegan, 2026-12-28. Until then each spot took the nearest road's height, and two roads at
		-- different heights left a ledge between them: 1.7 studs by the south road and the Country Loop.)
		for _, p in { { -2100, 3977 }, { -2088, 5531 }, { -5165, -5357 } } do
			for a = -30, 30, 2 do
				for b = -30, 30, 2 do
					local x, z = p[1] + a, p[2] + b
					local h = Landscape.sample(x, z).h
					for _, q in { { x + 2, z }, { x, z + 2 } } do
						if Landscape.road(x, z) < Landscape.ROAD_HALF and Landscape.road(q[1], q[2]) < Landscape.ROAD_HALF then
							local step = math.abs(Landscape.sample(q[1], q[2]).h - h)
							assert(step < 0.7, `a ledge of {step} at {x}, {z}`)
						end
					end
				end
			end
		end
	end)

	test("landscape: the camps' tracks keep out of the farms' yards, and the old park's climbs evenly", function()
		for _, c in Landscape.CAMPS do
			local t = c.track
			assert(t, `{c.kind} has no track`)
			for k = 0, 60 do
				local d = Landscape.yard(t[1] + (t[3] - t[1]) * k / 60, t[2] + (t[4] - t[2]) * k / 60)
				assert(d > 12, `{c.kind}'s track runs {d} from a farm's yard`)
			end
		end
		local t = Landscape.PARK.track
		for z = t[2], t[4] - 4, 4 do
			local climb = (Landscape.sample(t[1], z + 4).h - Landscape.sample(t[1], z).h) / 4
			assert(climb > -0.15 and climb < 0.2, `the park's track climbs {climb} at {z}`)
		end
	end)
end
