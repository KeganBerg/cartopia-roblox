--!nocheck
-- Tests for server/Emotes (what's passed on of players' waves, cheers and sitting down) and shared/AvatarEmote
-- (how each one comes and goes).

local AvatarEmote = require("../src/shared/AvatarEmote")
local Emotes = require("../src/server/Emotes")

return function(test)
	test("emotes: the three, and getting up, are passed on", function()
		for what in Emotes.KNOWN do
			assert(AvatarEmote.known(what))
		end
		for _, what in AvatarEmote.LIST do
			assert(Emotes.take(Emotes.purse(0), 0, what, 12) == `{what}#12`)
		end
		assert(Emotes.take(Emotes.purse(0), 0, "", nil) == "")
	end)
	test("emotes: nothing else is", function()
		for _, bad in { { "dance", 1 }, { 5, 1 }, { nil, 1 }, { "wave", nil }, { "wave", "1" }, { "wave", 0 / 0 }, { "wave", 1e9 }, { "wave", -1 } } do
			assert(Emotes.take(Emotes.purse(0), 0, bad[1], bad[2]) == nil)
		end
	end)
	test("emotes: a flood is cut off, and comes back", function()
		local p, n = Emotes.purse(0), 0
		for i = 1, 600 do
			n += if Emotes.take(p, i / 60, "wave", i) then 1 else 0
		end
		assert(n >= 20 and n <= 26, `{n} in ten seconds`)
		assert(Emotes.take(p, 30, "sit", 1) == "sit#1")
	end)
	test("emotes: a wave ends by itself, sitting only when they get up", function()
		for _, what in AvatarEmote.LIST do
			local s = AvatarEmote.new()
			AvatarEmote.begin(s, what)
			local last, top, jump = 0, 0, 0
			for _ = 1, 60 * 5 do
				AvatarEmote.step(s, 1 / 60)
				local k = AvatarEmote.on(s)
				top, jump, last = math.max(top, k), math.max(jump, math.abs(k - last)), k
			end
			assert(top > 0.99 and jump < 0.15, `{what} eases in and out ({jump})`)
			assert((s.what ~= nil) == (what == "sit"), what)
			AvatarEmote.stop(s)
			for _ = 1, 60 do
				AvatarEmote.step(s, 1 / 60)
			end
			assert(s.what == nil and AvatarEmote.on(s) == 0)
		end
	end)
end
