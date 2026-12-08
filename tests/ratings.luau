--!nocheck
-- Tests for server/Ratings (Rate My Town): stars once a week per town, changeable, a weighted
-- ranking, and last week's top three for the Hall of Fame.

local Ratings = require("../src/server/Ratings")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

local function info(name)
	return { name = name, town = name .. "ville", level = 3, car = { uid = "c", model = "pip", color = "#ff0000" } }
end

return function(test)
	test("ratings: 1 to 5 stars, never your own town", function()
		local r = Ratings.new(nil, function()
			return 0
		end)
		expectEq(r:rate("w1", 1, 1, 5, info("A")), "self", "own town")
		expectEq(r:rate("w1", 1, 2, 0, info("B")), "bad", "zero stars")
		expectEq(r:rate("w1", 1, 2, 6, info("B")), "bad", "six stars")
		expectEq(r:rate("w1", 1, 2, 2.5, info("B")), "bad", "half stars")
		expectEq(r:rate("w1", 1, 2, 4, info("B")), "rated", "four stars")
		local s = r:stars("w1", 1, 2)
		expectEq(s.n, 1, "one vote")
		expectEq(s.avg, 4, "average")
		expectEq(s.mine, 4, "mine")
		expectEq(r:stars("w1", 3, 2).mine, nil, "someone else's")
	end)

	test("ratings: changing your stars replaces them, a new week starts fresh", function()
		local r = Ratings.new(nil, function()
			return 0
		end)
		r:rate("w1", 1, 2, 2, info("B"))
		r:rate("w1", 1, 2, 5, info("B"))
		r:rate("w1", 3, 2, 3, info("B"))
		local s = r:stars("w1", 1, 2)
		expectEq(s.n, 2, "still two votes")
		expectEq(s.avg, 4, "(5 + 3) / 2")
		expectEq(r:stars("w2", 1, 2).n, 0, "next week")
	end)

	test("ratings: a handful of votes can't beat many good ones", function()
		local now = 0
		local r = Ratings.new(nil, function()
			return now
		end)
		r:rate("w1", 100, 2, 5, info("Lucky"))
		for v = 1, 20 do
			r:rate("w1", v + 10, 3, if v % 4 == 0 then 4 else 5, info("Loved"))
		end
		r:rate("w1", 101, 4, 1, info("Meh"))
		local top = r:top("w1")
		expectEq(#top, 3, "three towns")
		expectEq(top[1].id, 3, "the loved town first")
		expectEq(top[2].id, 2, "then one five")
		expectEq(top[3].id, 4, "then one star")
		expectEq(top[1].place, 1, "place")
		expectEq(top[1].town, "Lovedville", "details")
		expectEq(top[1].car.model, "pip", "car on show")
		expectEq(top[1].n, 20, "votes")
		expectEq(#r:hall("w1"), 3, "hall")
		expectEq(#r:top("w1", 2), 2, "top two")
	end)

	test("ratings: the board is cached for a minute", function()
		local now = 0
		local r = Ratings.new(nil, function()
			return now
		end)
		r:rate("w1", 1, 2, 5, info("B"))
		expectEq(#r:top("w1"), 1, "one town")
		r.memOrdered.TownStars_w1["9"] = 4000
		r.mem.TownRateInfo_v1["9"] = info("Z")
		r.mem.TownRates_w1 = r.mem.TownRates_w1 or {}
		r.mem.TownRates_w1["9"] = { sum = 4, n = 1, by = {} }
		expectEq(#r:top("w1"), 1, "cached")
		now = 61
		expectEq(#r:top("w1"), 2, "fresh")
		r:rate("w1", 1, 5, 5, info("E"))
		expectEq(#r:top("w1"), 3, "a new rating clears the cache")
	end)

	test("ratings: at most PER_WEEK towns a week", function()
		local r = Ratings.new(nil, function()
			return 0
		end)
		for o = 1, Ratings.PER_WEEK do
			expectEq(r:rate("w1", 999, o, 3, info("T")), "rated", `town {o}`)
		end
		expectEq(r:rate("w1", 999, 5000, 3, info("T")), "limit", "one too many")
		expectEq(r:rate("w1", 999, 1, 5, info("T")), "rated", "changing stars is fine")
		expectEq(r:rate("w2", 999, 5000, 3, info("T")), "rated", "next week")
	end)
	test("ratings: hall of fame prizes are paid once a week", function()
		local r = Ratings.new(nil, function()
			return 0
		end)
		expectEq(r:claimPrize("w1", 5, 1), 100, "first")
		expectEq(r:claimPrize("w1", 5, 1), 0, "only once")
		expectEq(r:claimPrize("w2", 5, 3), 30, "third, next week")
		expectEq(r:claimPrize("w2", 6, 2), 60, "second")
		expectEq(r:claimPrize("w2", 7, 4), 0, "fourth gets nothing")
	end)
end
