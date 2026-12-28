--!nocheck
-- Anti-exploit checks (server/Guard): game passes only once Roblox says they're owned, spam
-- limits, drift seconds held to real time.
local Guard = require("../src/server/Guard")
local NameWait = require("../src/shared/NameWait")

return function(test)
	test("guard: a pass Roblox says they own is paid straight away", function()
		local asks, waited = 0, 0
		assert(Guard.ownsPass(function()
			asks += 1
			return true, true
		end, function(s)
			waited += s
		end) == true)
		assert(asks == 1 and waited == 0)
	end)
	test("guard: a faked buy (Roblox says not owned) gives nothing", function()
		local asks = 0
		assert(Guard.ownsPass(function()
			asks += 1
			return true, false
		end, function() end) == false)
		assert(asks == #Guard.PASS_WAITS + 1)
		-- Errors from Roblox never count as owned.
		assert(Guard.ownsPass(function()
			return false, "HTTP 500"
		end, function() end) == false)
		assert(Guard.ownsPass(function()
			return true, "yes"
		end, function() end) == false)
	end)
	test("guard: a real buy Roblox is slow to see still pays", function()
		local asks = 0
		assert(Guard.ownsPass(function()
			asks += 1
			return true, asks >= 3
		end, function() end) == true)
		assert(asks == 3)
	end)
	test("guard: bucket lets a burst through, then its rate", function()
		local b = Guard.bucket(3, 6)
		local n = 0
		for _ = 1, 100 do
			if b.allow("p", 10) then
				n += 1
			end
		end
		assert(n == 6, n)
		assert(not b.allow("p", 10.1))
		assert(b.allow("p", 10.4))
		-- Others have their own bucket.
		assert(b.allow("q", 10.4))
		b.forget("p")
		assert(b.allow("p", 10.4))
	end)
	test("guard: drift reported every 10 s counts in full", function()
		local st, total = nil, 0
		for i = 1, 30 do
			local ok
			ok, st = Guard.drift(st, 10, i * 10)
			total += ok
		end
		assert(total == 300, total)
	end)
	test("guard: drift spam counts no more than real time", function()
		local st, total = nil, 0
		-- 60 reports a second for 60 seconds, each claiming 30 s of drifting.
		for i = 1, 3600 do
			local ok
			ok, st = Guard.drift(st, 30, i / 60)
			total += ok
		end
		assert(total <= 60 + Guard.DRIFT_START, total)
		-- Junk counts nothing.
		local ok = Guard.drift(nil, 0 / 0, 0)
		assert(ok == 0)
		ok = Guard.drift(nil, -5, 0)
		assert(ok == 0)
	end)
	test("guard: one new typed name a minute, for each thing a player names", function()
		local typed = Guard.typed()
		assert(typed.take(1, "town", "Pine Bay", 100) == 0, "the first goes through")
		assert(typed.take(1, "town", "Oak Bay", 100.5) == 60, "the next waits")
		assert(typed.take(1, "town", "Oak Bay", 159.5) == 1, "never 0 seconds while it waits")
		assert(typed.take(1, "town", "Pine Bay", 130) == 0, "the same words can be sent again")
		assert(typed.take(1, "town", "Oak Bay", 140) == 20, "which doesn't start the minute over")
		assert(typed.take(1, "plate", "RUSTY1", 130) == 0, "a plate has its own minute")
		assert(typed.take(2, "town", "Oak Bay", 130) == 0, "and so does everyone else")
		assert(typed.take(1, "town", "Oak Bay", 160) == 0, "a minute on")
		assert(typed.take(1, "town", "Elm Bay", 161) == 59, "and it starts again")
	end)
	test("guard: what a player reads while they wait", function()
		assert(NameWait.words(NameWait.why(42)) == "One change a minute. Try again in 42s.")
		assert(NameWait.words("wait") == nil and NameWait.words("filter") == nil and NameWait.words(nil) == nil and NameWait.words(true) == nil)
	end)
end
