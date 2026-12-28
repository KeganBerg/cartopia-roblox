-- shared/WildAirLook: what drifts through the open country's air, and how little of it.
return function(test)
	local Look = require("../src/shared/WildAirLook")

	test("wild air: every season has something by day, and only what belongs at night", function()
		for _, s in { "winter", "spring", "summer", "fall" } do
			local day = Look.kind(s, 0)
			assert(day and Look.KINDS[day], `{s} has nothing in the air`)
		end
		assert(Look.kind("summer", 1) == "firefly" and Look.kind("winter", 1) == "snow")
		assert(Look.kind("spring", 1) == nil and Look.kind("fall", 1) == nil)
	end)

	test("wild air: a couple of dozen specks at most, fewer on phones, none in rain or falling snow", function()
		for name, k in Look.KINDS do
			assert(k.rate * k.life <= 100 and k.low * 2 <= k.rate and k.low > 0, `{name}: {k.rate * k.life} in the air`)
			assert(k.size <= 0.6, `{name} is big enough to hide the road`)
		end
		assert(Look.amount(0, 0, 0) == 1 and Look.amount(0.5, 0, 0) == 0 and Look.amount(0, 0.5, 0) == 0)
		for t = 0, 200, 3 do
			local g = Look.gust(t, 0)
			assert(g > 0.25 and g < 1.6 and Look.gust(t, 1) > g)
		end
	end)
end
