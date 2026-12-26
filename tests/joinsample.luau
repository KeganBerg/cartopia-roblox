--!nocheck
-- Tests for shared/JoinSample: checking a join's timings from a client and adding them to a day's
-- totals (server/JoinStats).

local JoinSample = require("../src/shared/JoinSample")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

return function(test)
	test("joinsample: bad payloads dropped, steps clamped, unknown device counts as pc", function()
		expectEq(JoinSample.check(nil), nil, "nil")
		expectEq(JoinSample.check({ total = "12" }), nil, "string total")
		expectEq(JoinSample.check({ total = 0 / 0 }), nil, "NaN total")
		expectEq(JoinSample.check({ total = -1 }), nil, "negative total")
		local s = JoinSample.check({ device = "toaster", total = 999, place = 5.5, town = -2, stream = "x" })
		expectEq(s.device, "pc", "unknown device")
		expectEq(s.steps.total, JoinSample.MAX, "clamped")
		expectEq(s.steps.place, 5.5, "place kept")
		expectEq(s.steps.town, nil, "negative dropped")
		expectEq(s.steps.stream, nil, "string dropped")
		expectEq(JoinSample.check({ device = "phone", total = 3 }).device, "phone", "phone kept")
	end)

	test("joinsample: totals add up, histogram bins, junk old entry starts over", function()
		local a = JoinSample.add(nil, JoinSample.check({ device = "phone", total = 17.04, place = 6 }))
		expectEq(a.n, 1, "one")
		expectEq(a.sum.total, 17, "rounded to 0.1")
		expectEq(a.hist[4], 1, "15-20 s bin")
		local b = JoinSample.add(a, JoinSample.check({ device = "phone", total = 75 }))
		expectEq(b.n, 2, "two")
		expectEq(b.sum.place, 6, "missing step adds nothing")
		expectEq(b.hist[JoinSample.BINS], 1, "60+ bin")
		local c = JoinSample.add("junk", JoinSample.check({ total = 2 }))
		expectEq(c.n, 1, "junk replaced")
		expectEq(JoinSample.key("phone", 1798243200), "phone:2026-12-26", "key by UTC day")
	end)
end
