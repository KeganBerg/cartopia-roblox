-- shared/SnowPlaces: Snowcrest Peaks' places round the valley (Hollowmere Lodge, Steamvale, the
-- Glassmere Hut and fishing huts, the Snowcat Depot, the Old Line, Rescue Hut 7) and their trails.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local SnowPlaces = require("../src/shared/SnowPlaces")
	local SnowWoods = require("../src/shared/SnowWoods")
	local Landscape = require("../src/shared/Landscape")
	local Interiors = require("../src/shared/Interiors")
	local Places = require("../src/shared/Places")
	local SINK = 0.6

	local cached = nil
	local function allPieces()
		if cached then
			return cached
		end
		local o = {}
		for i, sp in SnowPlaces.spots() do
			local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
			for _, p in sp.make() do
				local x, z = sp.x + p.u * c + p.v * s, sp.z - p.u * s + p.v * c
				local upright = p.rz and math.abs(math.abs(p.rz) - math.pi / 2) < 0.05
				local tall = if upright then p.w else p.h
				local y = sp.y - SINK + p.y
				local u, v = Snow.frame(x, z)
				-- (Points across it: a long wall or beam is only in the road where it reaches it.)
				local pc, ps = math.cos(sp.yaw + (p.ry or 0)), math.sin(sp.yaw + (p.ry or 0))
				local function at(a, b)
					return { x + a * pc + b * ps, z - a * ps + b * pc }
				end
				local hw, hd = (if upright then p.h else p.w) / 2, p.d / 2
				local pts = {}
				for k = 0, 4 do
					local a = -hw + k * hw / 2
					table.insert(pts, at(a, -hd))
					table.insert(pts, at(a, hd))
				end
				table.insert(o, { pts = pts, spot = i, kind = sp.kind, p = p, x = x, z = z, u = u, v = v, y = y - tall / 2, top = y + tall / 2 })
			end
		end
		cached = o
		return o
	end

	test("snowplaces: every walk-in is furnished and stands level on its pad", function()
		local units = SnowPlaces.units()
		assert(#units == 6, `{#units} walk-ins`)
		for _, u in units do
			assert(table.find(Interiors.ALL, u.kind), `{u.kind} isn't furnished`)
			local pieces, spots = Interiors.unit(u.kind, u.w, u.seed)
			assert(#pieces > 150, `{u.name} is bare inside: {#pieces}`)
			assert(spots and #spots > 0, `nobody can stand in {u.name}`)
			for _, b in { 0, Interiors.DEPTH } do
				for _, a in { -u.w / 2, u.w / 2 } do
					local x = u.x + math.cos(u.yaw) * a + math.sin(u.yaw) * b
					local z = u.z - math.sin(u.yaw) * a + math.cos(u.yaw) * b
					local g = Snow.sample(x, z).h
					assert(math.abs(g - (u.y - 0.6)) < 0.3, `{u.name}: ground {g} under its floor {u.y}`)
				end
			end
		end
	end)

	test("snowplaces: nothing stands in a road or a pine, nothing floats", function()
		local list = allPieces()
		assert(#list > 3500 and #list < 12000, `{#list} pieces (detailed but lean)`)
		local low = {}
		for _, q in list do
			local g = Snow.sample(q.x, q.z).h
			low[q.spot] = math.min(low[q.spot] or math.huge, q.y - g)
			-- (The courts and the depot's drive are laid level with the road's end, to drive onto.)
			if q.p.solid and q.top > g + 1.6 and q.y < g + 14 and q.kind ~= "fountain" and q.kind ~= "pylon" then
				for _, at in q.pts do
					assert(Landscape.road(at[1], at[2]) > Landscape.ROAD_HALF, `{q.kind} {q.p.n} in the road at ({q.u}, {q.v})`)
				end
			end
		end
		for i, sp in SnowPlaces.spots() do
			if sp.kind ~= "oldcable" and sp.kind ~= "oldcabin" then
				-- (The sleigh stands on the court, the snowcat on its apron.)
				assert(low[i] < (if sp.kind == "sleigh" or sp.kind == "snowcat" then 0.75 else 0.35), `{sp.kind} floats {low[i]} over the snow`)
			end
		end
		for _, t in SnowWoods.trees() do
			local u, v = Snow.frame(t[1], t[2])
			for _, pad in Snow.PADS do
				assert(math.abs(u - pad.u) > pad.hu - 20 or math.abs(v - pad.v) > pad.hv - 20, `a pine on a place's pad at ({u}, {v})`)
			end
		end
	end)

	test("snowplaces: the trails climb gently enough to walk or drive, and end at their places", function()
		for name, pts in Snow.TRAILS do
			local last = nil
			for i = 1, #pts - 1 do
				local a, b = pts[i], pts[i + 1]
				local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
				for k = 0, math.floor(len / 12) do
					local t = k * 12 / len
					local x, z = Snow.toWorld(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)
					local h = Snow.sample(x, z).h
					if last then
						local d = math.sqrt((x - last[1]) ^ 2 + (z - last[2]) ^ 2)
						assert(d < 1 or math.abs(h - last[3]) / d < 0.34, `the {name} trail climbs {math.abs(h - last[3]) / d} at ({a[1]}, {a[2]})`)
					end
					last = { x, z, h }
				end
			end
			local pad = Snow.PADS[name]
			local e = pts[#pts]
			assert(math.sqrt((e[1] - pad.u) ^ 2 + (e[2] - pad.v) ^ 2) < 75, `the {name} trail stops short`)
			assert(#SnowPlaces.trailPoles(name) > 10, `the {name} trail has no poles`)
		end
	end)

	test("snowplaces: each place has its banner and its Explorer's Book page", function()
		local Book = require("../src/shared/ExplorerBook")
		for id, key in { hollowmere = "lodge", steamvale = "steamvale", oldline = "oldline", rescuehut = "hut", snowcatdepot = "depot" } do
			local f = SnowPlaces.FRAMES[key]
			local x, z = SnowPlaces.toWorld(f, 0, -8)
			local at = Places.at(x, z)
			assert(at and at.id == id, `{id}'s banner is {at and at.id or "nothing"}`)
			local found = false
			for _, pg in Book.PAGES do
				found = found or pg.id == "place:" .. id
			end
			assert(found, `{id} has no Explorer's Book page`)
		end
	end)

	test("snowplaces: every sign has its words", function()
		local words = {}
		for _, q in allPieces() do
			local says = q.p.text or q.p.says -- (says: in raised letters, shared/ShopSigns)
			if says then
				words[says] = true
				assert(not string.find(says, "\u{00B7}"), `"{says}" has a middle dot`)
			end
		end
		for _, w in { "HOLLOWMERE LODGE", "THE DINING ROOM", "THE LIBRARY", "CLOSED SINCE 1931", "AUGUSTIN VALE 1931", "STEAMVALE", "HOT SPRINGS", "GLASSMERE HUT", "SNOWCAT DEPOT", "HALVARD CABLE LINE 1931", "RESCUE HUT 7", "OLD CABLE LINE" } do
			assert(words[w], `no "{w}" sign`)
		end
	end)

	test("snowplaces: the shops have a back door, and porches carry the building's name", function()
		local doors, names = 0, 0
		for _, q in allPieces() do
			doors += if q.p.n == "BackDoor" then 1 else 0
			names += if q.p.n == "SignBoard" and q.p.says == "HOLLOWMERE LODGE" then 1 else 0
		end
		assert(doors >= 7, `{doors} back doors`)
		assert(names >= 1, `{names} names on porches`)
	end)

	test("snowplaces: the east wing stays dark and shut", function()
		local boards, doors = 0, 0
		for _, q in allPieces() do
			if q.kind == "eastwing" then
				assert(not q.p.lamp, `a light in the east wing: {q.p.n}`)
				boards += if q.p.n == "NailedBoard" then 1 else 0
				doors += if q.p.n == "SealedDoor" and q.p.solid then 1 else 0
			end
		end
		assert(boards > 20 and doors == 2, `{boards} boards, {doors} door leaves`)
	end)
end
