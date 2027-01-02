-- shared/StreetLight: how the cities' streets are lit after dark.
return function(test)
	local StreetLight = require("../src/shared/StreetLight")
	local Metro = require("../src/shared/Metro") :: any
	local Interiors = require("../src/shared/Interiors") :: any

	test("streetlight: the road between two lamps is dimmer than under one, never black", function()
		-- (client/Reflections.STREET's height and reach; lamps 84 studs apart along the kerb.)
		local under = StreetLight.ground(15, 0, 74) + 2 * StreetLight.ground(15, 84, 74)
		local between = 2 * StreetLight.ground(15, 42, 74)
		assert(under / between > 3 and under / between < 8, `{under / between}`)
	end)

	test("streetlight: a pool gives way to the lamp's own light, and is gone at its reach", function()
		local P = StreetLight.POOL
		assert(StreetLight.pool(120, 1) < 0.28 and StreetLight.pool(120, 0) > 0.3)
		assert(StreetLight.pool(P.reach, 0) == 0 and StreetLight.pool(P.reach * 2, 0) == 0)
		local last = math.huge
		for d = 0, P.reach, 10 do
			local a = StreetLight.pool(d, 0)
			assert(a <= last, `brighter further off at {d}`)
			last = a
		end
	end)

	test("streetlight: street lamps go before small ones, and both end at the same reach", function()
		assert(StreetLight.far(90, 160, true) < StreetLight.far(80, 160, false))
		assert(StreetLight.far(160, 160, true) == 160)
	end)

	test("streetlight: every street lamp post has its part of town's colour, and mixed blocks have both kinds", function()
		local seen = {}
		for _, p in Metro.props() do
			if p.name == "prop:lamp" and p.light then
				seen[p.light] = (seen[p.light] or 0) + 1
			end
		end
		for _, c in { StreetLight.SODIUM, StreetLight.WARM, StreetLight.NEUTRAL } do
			assert((seen[c] or 0) > 20, `{c}: {seen[c]}`)
		end
	end)

	test("streetlight: lamps slide over the car one after another", function()
		assert(StreetLight.sweep(0, 0) == 1 and StreetLight.sweep(0, 30) > 0.7)
		-- (Lamps 84 studs apart along the kerb: half way between two the paint is nearly dark.)
		assert(StreetLight.sweep(42, 0) < 0.06 and StreetLight.sweep(42, 24) < 0.06 and StreetLight.sweep(-48, 0) == 0 and StreetLight.sweep(0, 500) == 0)
	end)

	test("streetlight: a traffic light colours the road only for those in front of it", function()
		local function v(x, y, z): any
			return { X = x, Y = y, Z = z }
		end
		local out = v(1, 0, 0)
		assert(StreetLight.facing(out, v(80, 9, 20)) == 1)
		assert(StreetLight.facing(out, v(0, 0, 50)) == 0 and StreetLight.facing(out, v(-60, 0, 0)) == 0)
	end)

	test("streetlight: a shop's light is a white, never a strong colour", function()
		for kind in Interiors.KINDS do
			local hex = StreetLight.shop(kind)
			assert(string.match(hex, "^#%x%x%x%x%x%x$"), kind)
			for i = 2, 6, 2 do
				assert(tonumber(string.sub(hex, i, i + 1), 16) >= 150, kind)
			end
		end
	end)
end
