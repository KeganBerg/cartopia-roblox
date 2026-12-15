--!nocheck
-- GPS round Meridian City (shared/CityRoute, client/CityGps, the full map's places).
return function(test)
	local CityRoute = require("../src/shared/CityRoute")
	local Metro = require("../src/shared/Metro")
	local Raceway = require("../src/shared/Raceway")

	-- (Metro.closed also shuts the race's boulevard on Park Street to the city's own traffic, but
	-- players drive it: only the Raceway's streets are out of the GPS's way.)
	local R = Metro.RACE
	local function shut(u, v)
		local race = math.abs(v - R.v) < 1 and u > R.u0 + 1 and u < R.u1 - 1
		return (Metro.closed("x", v, u) and not race) or Metro.closed("z", u, v)
	end

	local function onOpenStreet(u, v)
		local s = CityRoute.snap(u, v)
		return s and s.d < 0.5
	end

	test("cityroute: every place stops on an open street, with a name and an icon", function()
		local places = CityRoute.places()
		assert(#places >= 15, `only {#places} places`)
		local ids = {}
		for _, p in places do
			assert(not ids[p.id], `two places called {p.id}`)
			ids[p.id] = true
			assert(p.name ~= "" and p.icon ~= "", p.id)
			assert(onOpenStreet(p.u, p.v), `{p.id}'s stop isn't on a street`)
			assert(not shut(p.u, p.v), `{p.id} stops in the Raceway`)
		end
		assert(ids.raceway and ids.cityhall and ids.hospital and ids.firehouse, "the Raceway and the services")
		-- The Raceway's stop is outside its gate in the far wall.
		local r = CityRoute.get("raceway")
		assert(math.abs(r.v - Raceway.ARENA.v1) < 0.5, "the Raceway stops on the street past its far wall")
	end)

	local function walk(pts)
		-- Every leg runs along an open street (or the highway in), square to the grid.
		for k = 2, #pts do
			local a, b = pts[k - 1], pts[k]
			assert(math.abs(a[1] - b[1]) < 0.01 or math.abs(a[2] - b[2]) < 0.01, "a leg off the grid")
			for f = 0.05, 0.95, 0.1 do
				local u, v = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
				assert(not shut(u, v), `through the Raceway at {u},{v}`)
			end
		end
	end

	test("cityroute: finds a way from every corner of the city to every place, round the Raceway", function()
		local froms = { { Metro.U0, Metro.V0 }, { Metro.U1, Metro.V1 }, { 1520, 10370 }, { -380, 11700 }, { 0, Metro.V0 - 300 } }
		for _, f in froms do
			for _, p in CityRoute.places() do
				local pts = CityRoute.find(f[1], f[2], nil, nil, p)
				assert(pts and #pts >= 2, `no way from {f[1]},{f[2]} to {p.id}`)
				walk(pts)
				local last = pts[#pts]
				assert(math.abs(last[1] - p.u) < 0.01 and math.abs(last[2] - p.v) < 0.01, "ends at the stop")
				-- Never longer than going round the whole city.
				assert(CityRoute.length(pts) < (Metro.U1 - Metro.U0) + (Metro.V1 - Metro.V0) * 2 + 2000, "a long way round")
			end
		end
	end)

	test("cityroute: starts off the way you face unless turning round is much shorter", function()
		local p = CityRoute.get("raceway")
		-- On an avenue well left of the stadium, between two streets.
		local u, v = -1520, 10300
		local ahead = CityRoute.find(u, v, 0, 1, p)
		local back = CityRoute.find(u, v, 0, -1, p)
		assert(ahead[2][2] > v, "facing up the avenue: goes on up it")
		assert(back[2][2] < v, "facing down it: goes on down it")
	end)

	test("cityroute: off the streets and outside the city there is no route", function()
		assert(CityRoute.snap(Metro.U1 + 600, 10000) == nil)
		assert(CityRoute.find(0, Metro.HIGHWAY_FROM - 400, nil, nil, CityRoute.places()[1]) == nil)
	end)

	test("cityroute: the line keeps to the right-hand lane and rounds its corners", function()
		local pts = { { 0, 9800 }, { 0, 10180 }, { -380, 10180 } }
		local line = CityRoute.lane(pts)
		assert(#line > 3)
		-- First point: right of the way up the avenue (+v) is -u.
		local u, v = Metro.toCity(line[1][1], line[1][3])
		assert(math.abs(u + CityRoute.LANE) < 0.01 and math.abs(v - 9800) < 0.01, `{u},{v}`)
		-- Never a sharp turn between two pieces.
		for k = 3, #line do
			local a, b, c = line[k - 2], line[k - 1], line[k]
			local d1 = { b[1] - a[1], b[3] - a[3] }
			local d2 = { c[1] - b[1], c[3] - b[3] }
			local l1, l2 = math.sqrt(d1[1] ^ 2 + d1[2] ^ 2), math.sqrt(d2[1] ^ 2 + d2[2] ^ 2)
			local cos = (d1[1] * d2[1] + d1[2] * d2[2]) / (l1 * l2)
			assert(cos > 0.9, `a sharp bend at {k}`)
		end
		for _, p in line do
			assert(math.abs(p[2] - Metro.Y) < 0.01, "on the street's top")
		end
		local s, d = CityRoute.along(line, line[#line][1], line[#line][3])
		assert(d < 0.01 and math.abs(s - CityRoute.length(line)) < 0.01)
	end)
end
