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
		expectEq(JoinSample.check({ device = "gone", total = 3 }).device, "pc", "a client can't count as gone")
		expectEq(JoinSample.check({ total = 3, shapes = 2, fresh = 1 }).steps.fresh, 1, "server's age kept")
	end)

	test("joinsample: a player who left early is kept under its own key", function()
		assert(table.find(JoinSample.KEYS, "gone"), "gone is a key")
		for device in JoinSample.DEVICES do
			assert(table.find(JoinSample.KEYS, device), `{device} is read back`)
		end
		local t = JoinSample.add(nil, { device = "gone", steps = { total = 21 } })
		expectEq(t.n, 1, "counted")
		expectEq(t.hist[5], 1, "20-25 s bin")
	end)

	test("joinsample: the server's own steps are read from its notes", function()
		local s = JoinSample.server("server 71s old · save 0.4s (1 tries) · open 0.5s · car mods 0.3s · town 1.9s (claim 1.2s)")
		expectEq(s.save, 0.4, "save")
		expectEq(s.mods, 0.3, "mods")
		expectEq(s.claim, 1.2, "claim")
		expectEq(JoinSample.server("server 3s old · save 2.0s (2 tries)").claim, nil, "not noted")
		expectEq(next(JoinSample.server(nil)), nil, "no notes at all")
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
