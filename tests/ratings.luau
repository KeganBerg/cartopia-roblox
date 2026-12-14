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
	test("ratings: town points add up from the town's parts", function()
		local P = Ratings.POINTS
		expectEq(Ratings.townPoints({ level = 12, buildings = 148, cars = 3, carPoints = 200, keys = 7, quests = 4 }), 12 * P.level + 148 * P.building + 200 + 7 * P.key + 4 * P.quest, "sum")
		local rarity = { pip = nil, eclat = "Divine", orafo = "Legendary" }
		local n, pts = Ratings.carPoints({ "pip", "pip", "eclat", "orafo" }, function(m)
			return rarity[m]
		end)
		expectEq(n, 3, "each model once")
		expectEq(pts, Ratings.CAR_POINTS.Common + Ratings.CAR_POINTS.Divine + Ratings.CAR_POINTS.Legendary, "by rarity")
	end)

	test("ratings: the week ranks points gained, stars, visitors and towns rated", function()
		local now = 0
		local r = Ratings.new(nil, function()
			return now
		end)
		local P = Ratings.POINTS
		-- A big town that did nothing this week scores nothing; a small one that grew wins.
		r:progress("w1", 1, 50000, info("Big"))
		r:progress("w1", 2, 300, info("Small"))
		now += 61
		r:progress("w1", 1, 50000, info("Big"))
		r:progress("w1", 2, 900, info("Small"))
		expectEq(r:mine("w1", 2).points, 600, "gained")
		expectEq(r:mine("w1", 1).points, 0, "no gain")
		local top = r:top("w1")
		expectEq(#top, 1, "only towns with points")
		expectEq(top[1].id, 2, "the growing town")
		expectEq(top[1].town, "Smallville", "details")
		expectEq(top[1].points, 600, "points")
		-- Stars, visitors and rating count at once, even for a town not seen this week.
		expectEq(r:rate("w1", 1, 3, 5, info("Starry")), "rated", "five stars")
		expectEq(r:mine("w1", 3).points, 5 * P.star, "stars")
		expectEq(r:mine("w1", 1).points, P.rated, "rated a town")
		expectEq(r:visit("w1", 3, 1), true, "new visitor")
		expectEq(r:visit("w1", 3, 1), false, "same visitor")
		expectEq(r:visit("w1", 3, 3), false, "own town")
		expectEq(r:mine("w1", 3).visitors, 1, "one visitor")
		expectEq(r:mine("w1", 3).points, 5 * P.star + P.visitor, "stars + visitor")
		expectEq(r:place("w1", 2), 1, "first")
		expectEq(r:place("w1", 3), 2, "second")
		expectEq(r:place("w1", 99), nil, "not on the board")
		expectEq(#r:hall("w1"), 3, "hall")
		expectEq(r:mine("w2", 2).points, 0, "a new week starts fresh")
	end)

	test("ratings: a town's own points are written at most once a minute", function()
		local now = 0
		local r = Ratings.new(nil, function()
			return now
		end)
		r:progress("w1", 1, 100, info("A"))
		expectEq(r:progress("w1", 1, 200, info("A")), nil, "too soon")
		expectEq(r:mine("w1", 1).points, 0, "still the base")
		expectEq(r:progress("w1", 1, 200, info("A"), true) ~= nil, true, "forced")
		expectEq(r:mine("w1", 1).points, 100, "gained")
		now = 30
		expectEq(r:progress("w2", 1, 250, info("A")) ~= nil, true, "a new week writes at once")
	end)

	test("ratings: last week's prizes are paid once, top ten only", function()
		local r = Ratings.new(nil, function()
			return 0
		end)
		local first = r:claimPrize("w1", 5, 1)
		expectEq(first and first.bucks, 5000, "first: gems")
		expectEq(first and first.car, "singularity", "first: the car")
		expectEq(r:claimPrize("w1", 5, 1), nil, "only once")
		expectEq((r:claimPrize("w2", 5, 3) :: any).car, "orbita", "third: Orbita Comet")
		expectEq((r:claimPrize("w2", 6, 2) :: any).crates.diamond, 2, "second: two Diamond Crates")
		expectEq((r:claimPrize("w2", 7, 10) :: any).car, "hover", "tenth: Halcyon Hover")
		expectEq(r:claimPrize("w2", 8, 11), nil, "eleventh gets no place prize")
		Ratings.JOIN = { bucks = 100, crates = { gold = 1 } }
		expectEq((r:claimPrize("w2", 8, 0) :: any).crates.gold, 1, "taking part: a Gold Crate")
		expectEq(r:claimPrize("w2", 8, 0), nil, "taking part: once")
		Ratings.JOIN = nil
	end)
end
