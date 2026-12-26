--!nocheck
-- Tests for shared/OneQueue: the one deferred call behind the phone's small-text sizing.

local OneQueue = require("../src/shared/OneQueue")

-- A queue with its deferred calls and next-frame calls kept in lists to run by hand.
local function kept(run, soon)
	local now, nextFrame = {}, {}
	local add = OneQueue.new(run, soon or function(f)
		table.insert(now, f)
	end, function(f)
		table.insert(nextFrame, f)
	end)
	local function frame()
		local list = nextFrame
		nextFrame = {}
		for _, f in list do
			f()
		end
	end
	return add, now, frame
end

return function(test)
	test("one queue: many asks make one deferred call, and each item runs once, in order", function()
		local ran = {}
		local add, now = kept(function(x)
			table.insert(ran, x)
		end)
		for _ = 1, 3 do
			for i = 1, 100 do
				add(i)
			end
		end
		assert(#now == 1, `{#now} deferred calls`)
		now[1]()
		assert(#ran == 100 and ran[1] == 1 and ran[100] == 100, `{#ran} runs`)
	end)

	test("one queue: an item that keeps asking runs once a frame, never as a chain of deferred calls", function()
		local ran, add, now, frame = 0, nil, nil, nil
		add, now, frame = kept(function(x)
			ran += 1
			if ran <= 200 then
				add(x)
				add(x)
			end
		end)
		add("a")
		now[1]()
		assert(ran == 1 and #now == 1, `ran {ran}, {#now} calls`)
		for _ = 1, 100 do
			frame()
		end
		assert(ran == 101, `ran {ran}`)
		assert(#now == 1, `{#now} deferred calls`)
		for _ = 1, 150 do
			frame()
		end
		assert(ran == 201, `ran {ran}`)
		-- At rest again, the next ask is prompt.
		add("b")
		assert(#now == 2, "not deferred once at rest")
		now[2]()
		assert(ran == 202, `ran {ran}`)
	end)

	test("one queue: a deferred call Roblox refuses (80 deep) loses nothing and the queue lives on", function()
		local ran, refuse, now = {}, true, {}
		local add, _, frame = kept(function(x)
			table.insert(ran, x)
		end, function(f)
			if refuse then
				error("Maximum re-entrancy depth (80) exceeded calling task.defer")
			end
			table.insert(now, f)
		end)
		add("a")
		add("b")
		assert(#ran == 0)
		frame()
		assert(#ran == 2 and ran[1] == "a" and ran[2] == "b", `{#ran} runs`)
		refuse = false
		frame()
		add("c")
		assert(#now == 1, "not deferred again")
		now[1]()
		assert(ran[3] == "c", "the queue died")
	end)
end
