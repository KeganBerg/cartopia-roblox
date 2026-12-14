--!nocheck
-- Tests for server/AwayTowns (friends' towns shown while they're away) and Saves.peek, which reads
-- a save for them without taking its lock.

local AwayTowns = require("../src/server/AwayTowns")
local Saves = require("../src/server/Saves")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

return function(test)
	test("awaytowns: far free plots first, players' plots skipped, oldest evicted when full", function()
		local clock = 0
		local a = AwayTowns.new(function() return clock end)
		local owned = { [23] = true, [0] = true }
		local function isOwned(i) return owned[i] == true end
		local i, evict = a:pick(24, isOwned)
		expectEq(i, 22, "first away plot")
		expectEq(evict, nil, "nothing to evict")
		a:add(101, i)
		expectEq(a:at(22), 101, "on plot 22")
		expectEq(a:of(101).plot, 22, "found by user")
		for n = 2, AwayTowns.MAX do
			clock += 1
			local p = a:pick(24, isOwned)
			a:add(100 + n, p)
		end
		expectEq(a:count(), AwayTowns.MAX, "full")
		-- Every one of them looked at just now: none is cleared for a new one.
		clock += 1
		local none, noEvict = a:pick(24, isOwned)
		expectEq(none, nil, "all in use: no plot")
		expectEq(noEvict, nil, "all in use: nothing cleared")
		clock += AwayTowns.BUSY
		a:touch(22) -- the first one was just visited: the second is the oldest now
		local p, e = a:pick(24, isOwned)
		expectEq(e.userId, 102, "evicts the one left alone longest")
		expectEq(p, e.plot, "on its plot")
	end)

	test("awaytowns: idle towns go, visited ones stay", function()
		local clock = 0
		local a = AwayTowns.new(function() return clock end)
		a:add(1, 5)
		a:add(2, 6)
		clock = AwayTowns.IDLE - 1
		a:touch(6)
		clock = AwayTowns.IDLE
		local idle = a:idle()
		expectEq(#idle, 1, "one idle")
		expectEq(idle[1].userId, 1, "the unvisited one")
		a:remove(5)
		expectEq(a:at(5), nil, "removed")
		expectEq(a:of(1), nil, "gone by user too")
	end)

	test("saves: peek reads a save without its lock, and nil for a new player", function()
		local data = {}
		local store = {
			UpdateAsync = function(_, key, fn)
				local new = fn(data[key])
				if new ~= nil then
					data[key] = new
				end
			end,
		}
		local a = Saves.new({ store = store, job = "a", now = function() return 1 end, wait = function() end })
		a:load(7)
		a:write(7, { townName = "Pinewood" })
		local b = Saves.new({ store = store, job = "b", now = function() return 2 end, wait = function() end })
		expectEq(b:peek(7).townName, "Pinewood", "peeked")
		expectEq(b:holds(7), false, "no lock taken")
		expectEq(data.town_7.lock.job, "a", "lock untouched")
		expectEq(b:write(7, { townName = "X" }), false, "can't write a peeked save")
		expectEq(b:peek(8), nil, "new player")
		store.GetAsync = function(_, key) return data[key] end
		expectEq(b:peek(7).townName, "Pinewood", "with GetAsync")
	end)
end
