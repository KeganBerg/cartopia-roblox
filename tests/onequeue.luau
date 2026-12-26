--!nocheck
-- Tests for shared/OneQueue: the one deferred call behind the phone's small-text sizing.

local OneQueue = require("../src/shared/OneQueue")

return function(test)
	test("one queue: many asks make one deferred call, and each item runs once, in order", function()
		local calls, ran = {}, {}
		local add = OneQueue.new(function(x)
			table.insert(ran, x)
		end, function(f)
			table.insert(calls, f)
		end)
		for _ = 1, 3 do
			for i = 1, 100 do
				add(i)
			end
		end
		assert(#calls == 1, `{#calls} deferred calls`)
		calls[1]()
		assert(#ran == 100 and ran[1] == 1 and ran[100] == 100, `{#ran} runs`)
	end)

	test("one queue: an item that asks again while it runs waits for the next turn", function()
		local calls, ran, add = {}, 0, nil
		add = OneQueue.new(function(x)
			ran += 1
			if ran <= 2 then
				add(x)
				add(x)
			end
		end, function(f)
			table.insert(calls, f)
		end)
		add("a")
		calls[1]()
		assert(ran == 1 and #calls == 2, `ran {ran}, {#calls} calls`)
		calls[2]()
		calls[3]()
		assert(ran == 3 and #calls == 3, `ran {ran}, {#calls} calls`)
	end)
end
