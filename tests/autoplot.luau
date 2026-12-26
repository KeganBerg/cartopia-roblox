--!nocheck
-- Tests for server/AutoPlot: a returning player's plot picked as they join (no plot picker, no
-- second town load).

local AutoPlot = require("../src/server/AutoPlot")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

-- Stand-in for Roblox's Vector3 (only subtraction and Magnitude are used).
local V = {}
V.__index = V
local function v3(x, z)
	return setmetatable({ X = x, Z = z, Magnitude = math.sqrt(x * x + z * z) }, V)
end
V.__sub = function(a, b)
	return v3(a.X - b.X, a.Z - b.Z)
end

return function(test)
	test("autoplot: free plot beside a friend's town, else the claim's default", function()
		local lots = {
			{ i = 3, o = v3(4200, 0), free = true },
			{ i = 0, o = v3(0, 0), free = true },
			{ i = 1, o = v3(1400, 0), free = false, owner = 77 },
			{ i = 2, o = v3(2800, 0), free = true },
		}
		local asked = {}
		local function friendOf77(id)
			asked[id] = (asked[id] or 0) + 1
			return id == 77
		end
		expectEq(AutoPlot.nearFriend(lots, friendOf77), 0, "lowest free neighbour of the friend")
		expectEq(asked[77], 1, "each owner asked once")
		expectEq(AutoPlot.nearFriend(lots, function() return false end), nil, "no friends: default plot")
		-- Plot 3 is two pitches from the friend: not a neighbour.
		lots[2].free, lots[4].free = false, false
		expectEq(AutoPlot.nearFriend(lots, friendOf77), nil, "only far free plots: default plot")
	end)

	test("autoplot: claim falls back to the default plot and reports whether they got a town", function()
		local player = {}
		local calls = {}
		local function claim(_, want)
			table.insert(calls, want or "default")
			if want == 5 then return nil, "taken" end
			return 9
		end
		expectEq(AutoPlot.claimWith(claim, player, 5), true, "friend's plot taken: default works")
		expectEq(calls[1], 5, "tried the friend's plot first")
		expectEq(calls[2], "default", "then the default")
		expectEq(AutoPlot.claimWith(function() return nil, "full" end, player, nil), false, "server full: picker")
		expectEq(AutoPlot.claimWith(function() error("boom") end, player, nil), false, "claim error: picker")
	end)
end
