--!nocheck
-- Tests for the data baked when the game is published (shared/Baked, tools/bake).

local Write = require("../tools/bake/write")
local Baked = require("../src/shared/Baked")

local function back(v)
	return assert(loadstring("return " .. Write.source(v)))()()
end

return function(test)
	test("baked: data reads back the same, to the last bit", function()
		local far = { x = 0.1 + 0.2, y = -1 / 3, z = 1e300, big = math.huge }
		local v = {
			list = { 1, 2.5, "three", true, false, { "in\nside \"quotes\" \\ 🐚" } },
			[7] = "a number key",
			["end"] = far, -- a word Luau keeps for itself
			["with space"] = far, -- the same table twice
			empty = {},
			gap = { [1] = "a", [3] = "c" },
		}
		local got = back(v)
		local why = Write.differs(v, got, "v")
		assert(not why, why)
		assert(got["end"] == got["with space"], "the shared table came back as two")
		assert(Write.differs(v, back({ list = v.list }), "v"), "a difference wasn't seen")
	end)
	test("baked: what isn't plain data is refused", function()
		local loop = {}
		loop.me = loop
		for _, bad in { { fn = print }, loop, setmetatable({}, {}), { [true] = 1 } } do
			assert(not pcall(Write.source, bad), "it was written")
		end
	end)
	test("baked: without a baked value it's made, and kept as it was made", function()
		local told
		local old = Baked.onMake
		Baked.onMake = function(key, v)
			told = `{key} {v.n}`
		end
		local v = Baked.get("tests: not baked", function()
			return { n = 4 }
		end)
		Baked.onMake = old
		assert(v.n == 4 and told == "tests: not baked 4", told)
	end)
end
