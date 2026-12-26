--!strict
-- Work that many events can ask for at once, done once: each item waits at most once, and the
-- whole wait takes a single deferred call however many items join it. (A menu closing resizes
-- hundreds of labels in one go. One task.defer for each made Roblox log "Exponential deferred
-- event growth detected".)
--
--   OneQueue.new(run, soon, later)   soon(f) runs f at the end of this turn (task.defer), later(f)
--                                    in the next frame
--
-- Only the first round of a frame goes through `soon`; whatever is asked for after it waits for the
-- next frame. Roblox stops deferred calls that lead to more deferred calls 80 deep ("Maximum
-- re-entrancy depth"), and task.defer then throws. Should `soon` throw all the same (asked from deep
-- in some other chain), the round goes to the next frame: it used to be lost with the queue still
-- marked as waiting, so nothing was ever run again.
local OneQueue = {}

function OneQueue.new<T>(run: (T) -> (), soon: (() -> ()) -> (), later: (() -> ()) -> ()): (T) -> ()
	local waiting: { [T]: boolean } = {}
	local order: { T } = {}
	local booked = false -- a round is on its way
	local spent = false -- this frame has had its round
	local asking = false -- inside soon(): a round run there and then (the previews have no frames)
	local function flush()
		booked = false
		if not spent and not asking then
			spent = true
			later(function()
				spent = false
			end)
		end
		-- Items that join while these run wait for the next round.
		local now = order
		order, waiting = {}, {}
		for _, item in now do
			run(item)
		end
	end
	return function(item: T)
		if waiting[item] then
			return
		end
		waiting[item] = true
		table.insert(order, item)
		if booked then
			return
		end
		booked = true
		if spent then
			later(flush)
			return
		end
		asking = true
		local ok = pcall(soon, flush)
		asking = false
		if not ok then
			booked = true
			later(flush)
		end
	end
end

return OneQueue
