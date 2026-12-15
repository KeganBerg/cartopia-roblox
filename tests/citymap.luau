--!nocheck
-- Meridian City's map (shared/CityMap: the minimap and the full map, client/Popups/CityMap).
return function(test)
	local CityMap = require("../src/shared/CityMap")
	local Metro = require("../src/shared/Metro")
	local Raceway = require("../src/shared/Raceway")
	local Sewer = require("../src/shared/Sewer")

	local function at(u, v, y)
		local x, z = Metro.toWorld(u, v)
		return CityMap.inLimits(x, y or Metro.Y + 3, z)
	end

	test("citymap: the minimap shows inside the city limits only", function()
		assert(at(1520, 10370), "on an avenue downtown")
		assert(at(500, 10500), "in the Raceway's stadium")
		assert(at(Metro.U0, Metro.V1), "on the far corner's streets")
		assert(at(0, Metro.V0 - 60), "just past the MERIDIAN CITY gantry")
		assert(not at(0, Metro.V0 - Metro.EDGE - 30 - 20), "before the gantry")
		assert(not at(0, Metro.HIGHWAY_FROM + 100), "on the highway out of town")
		assert(not at(Metro.U1 + 150, 10000), "in the suburbs past the wall")
		assert(not at(1520, 10370, Sewer.FLOOR), "down in the sewer")
	end)

	test("citymap: the map reads as the city from above (not mirrored), highway at the bottom", function()
		-- Facing up the avenues (+v) points up; turning right from there is -u.
		assert(math.abs(CityMap.heading(Metro.toWorld(0, 1))) < 1e-6)
		assert(math.abs(CityMap.heading(Metro.toWorld(-1, 0)) - 90) < 1e-6)
		local _, top = CityMap.fromCity(0, Metro.V1)
		local _, bottom = CityMap.fromCity(0, Metro.V0)
		assert(top < bottom, "the city's far end is at the top")
		local x, y = CityMap.fromWorld(Metro.toWorld(123, 10456))
		local x2, y2 = CityMap.fromCity(123, 10456)
		assert(math.abs(x - x2) < 1e-6 and math.abs(y - y2) < 1e-6)
	end)

	test("citymap: every shape and mark is on the map", function()
		for _, r in CityMap.rects() do
			assert(r.x >= -1 and r.y >= -1 and r.x + r.w <= CityMap.W + 1 and r.y + r.h <= CityMap.H + 1, `{r.kind} off the map`)
		end
		for _, m in CityMap.marks() do
			assert(m.x > 0 and m.y > 0 and m.x < CityMap.W and m.y < CityMap.H, `{m.kind} off the map`)
		end
	end)

	test("citymap: the square, the Raceway, every subway station and the parts of town are marked", function()
		local count = {}
		local names = {}
		for _, m in CityMap.marks() do
			count[m.kind] = (count[m.kind] or 0) + 1
			if m.kind == "district" then
				names[m.name] = true
			end
		end
		assert(count.station == #Metro.stations(), "a mark for each station")
		assert(count.square == 1 and count.raceway == 1)
		assert(names.DOWNTOWN and names.MARKET and names["OLD TOWN"], "the parts of town are named")
		local kinds = {}
		for _, r in CityMap.rects() do
			kinds[r.kind] = true
		end
		assert(kinds.arena and kinds.square and kinds.park and kinds.building and kinds.highway)
	end)

	test("citymap: the Raceway's lap is drawn inside its stadium", function()
		local A = Raceway.ARENA
		local x0, y0 = CityMap.fromCity(A.u1, A.v1)
		local x1, y1 = CityMap.fromCity(A.u0, A.v0)
		local pts = CityMap.track(40)
		assert(#pts > 40)
		for _, p in pts do
			assert(p[1] > x0 and p[1] < x1 and p[2] > y0 and p[2] < y1, "a lap point outside the stadium")
		end
	end)

	test("citymap: no secrets: nothing marks the sewer's grate", function()
		local gx, gy = CityMap.fromWorld(Sewer.GRATE.x, Sewer.GRATE.z)
		for _, m in CityMap.marks() do
			assert(m.kind == "station" or m.kind == "square" or m.kind == "raceway" or m.kind == "arena" or m.kind == "district", `unexpected mark {m.kind}`)
			local d = math.sqrt((m.x - gx) ^ 2 + (m.y - gy) ^ 2)
			assert(d > 60 or m.kind == "square", `{m.kind} {m.name} marks the sewer's grate`)
		end
	end)

	test("warp cities: found cities are kept, and only the server can add one", function()
		local Prefs = require("../src/server/Prefs")
		local p = Prefs.clean({ found = { "meridian", "meridian", "vault", 7, "highvale" } })
		assert(#p.found == 2 and p.found[1] == "meridian" and p.found[2] == "highvale", "only findable places, once each")
		local fresh = Prefs.clean(nil)
		assert(#fresh.found == 0, "nothing found at first")
		-- The client's settings changes keep what's found, and can't add to it.
		local a = Prefs.merge({ found = { "meridian" } }, { music = { on = false }, found = { "meridian", "highvale" } })
		assert(#a.found == 1 and a.found[1] == "meridian")
		local b = Prefs.merge({ found = {} }, { ui = { fps = true }, found = { "highvale" } })
		assert(#b.found == 0 and b.ui.fps == true)
	end)

	test("secret warps: found by getting inside, back to the way in on foot", function()
		local Places = require("../src/shared/Places")
		local Prefs = require("../src/server/Prefs")
		local IceCave = require("../src/shared/IceCave")
		for id in Places.FINDABLE do
			assert(Prefs.FINDABLE[id], `{id} can be found but isn't kept`)
		end
		for id in Prefs.FINDABLE do
			assert(Places.FINDABLE[id], `{id} is kept but can't be found`)
		end
		-- Inside counts; standing on the lawn by the grate or on the snow by the falls doesn't.
		assert(Places.entered("sewer", Sewer.ARRIVE.x, Sewer.ARRIVE.y, Sewer.ARRIVE.z))
		local o = IceCave.ORIGIN
		assert(Places.entered("icecave", o.x, o.y + 3, o.z))
		for _, sec in Places.SECRETS do
			local s = Places.secretSpot(sec.id)
			assert(s, `{sec.id} has no spot`)
			assert(not Places.entered(sec.id, s.x, s.y + 3, s.z), `{sec.id}'s spot is inside it`)
			local d = math.sqrt((s.x - s.lx) ^ 2 + (s.z - s.lz) ^ 2)
			assert(d > 4 and d < 24, `{sec.id}'s spot is {d} from its way in`)
		end
		-- Still no pin or warp row for a secret until it's found (the Warp menu's own rows).
		for _, p in Places.LIST do
			assert(p.id ~= "sewer" and p.id ~= "icecave")
		end
		local clean = Prefs.clean({ found = { "sewer", "icecave", "vault" } })
		assert(#clean.found == 2)
	end)
end
