--!nocheck
-- Tests for shared/TownNeeds: which models a town's save says it's drawn with, and that the starter
-- town named there is the one new players really get.

local TownNeeds = require("../src/shared/TownNeeds")
local Js = require("../src/shared/Game/__js")

local function level(b)
	return b.level or 1
end
local function set(list)
	local s = {}
	for _, x in list do
		s[x] = true
	end
	return s
end

return function(test)
	test("townneeds: buildings to their level, cars with their stripe, nothing stored", function()
		local want = set(TownNeeds.names({
			buildings = { { def = "pizza", level = 3 }, { def = "gas", stored = true }, { def = "house", level = 10 } },
			cars = { { model = "pip" }, { model = "civic", hat = { id = "crown" } } },
		}, level))
		for _, name in { "pizza@1", "pizza@3", "pizza@3/2x1x1", "house@10", "landmark:globe", "pip", "stripe:civic", "hat:crown|#fff", "walk:n:open:open", "curb:n", "heap" } do
			assert(TownNeeds.has(want, name), `{name} is wanted`)
		end
		for _, name in { "pizza@4", "pizza@10", "gas@1", "house@11", "mod:pip:rims", "pippin", "stripe:other", "rescue:pip", "animals:cow" } do
			assert(not TownNeeds.has(want, name), `{name} isn't`)
		end
	end)

	test("townneeds: no hats, landmarks or save, nothing extra", function()
		local want = set(TownNeeds.names({ buildings = { { def = "house", level = 9 } }, cars = { { model = "pip" } } }, level))
		assert(not TownNeeds.has(want, "hat:crown|#fff") and not TownNeeds.has(want, "landmark:globe"), "nothing extra")
		assert(TownNeeds.has(set(TownNeeds.names(nil, level)), "tuft:1"), "the streets and lawn at least")
	end)

	test("townneeds: the starter town is the one a new player gets", function()
		local store = require("../src/shared/Game/store")
		local save = store.useGame.getState()
		local want = set(TownNeeds.names(TownNeeds.STARTER, level))
		local n = 0
		for _, b in save.buildings do
			n += 1
			assert(TownNeeds.has(want, `{b.def}@1`), `{b.def} is in TownNeeds.STARTER`)
		end
		for _, c in save.cars do
			assert(TownNeeds.has(want, c.model), `{c.model} is in TownNeeds.STARTER`)
		end
		assert(n > 10 and Js ~= nil, "a real town")
	end)
end
