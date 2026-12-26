--!strict
-- Work that many events can ask for at once, done once: each item waits at most once, and the
-- whole wait takes a single deferred call however many items join it. (A menu closing resizes
-- hundreds of labels in one go. One task.defer for each made Roblox log "Exponential deferred
-- event growth detected".)
local OneQueue = {}

function OneQueue.new<T>(run: (T) -> (), defer: (() -> ()) -> ()): (T) -> ()
	local waiting: { [T]: boolean } = {}
	local order: { T } = {}
	local function flush()
		-- Items that join while these run wait for the next turn.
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
		if #order == 1 then
			defer(flush)
		end
	end
end

return OneQueue
