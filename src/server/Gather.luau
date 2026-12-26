--!strict
-- Reads a list of things from the DataStores side by side instead of one after another, so a board
-- of fifty rows takes about as long as a few reads (server/Leaders and server/Meet). At most
-- `width` run at once, to stay clear of Roblox's request queue. Without Roblox's task library
-- (the tests) they run in order.

local Gather = {}

Gather.WIDTH = 10

-- { [item] = read(item) } for every item in the list; an item whose read fails is left out.
function Gather.all(items: { any }, read: (any) -> any, width: number?): { [any]: any }
	local out: { [any]: any } = {}
	local at = 0
	local function work()
		while at < #items do
			at += 1
			local item = items[at]
			local ok, v = pcall(read, item)
			if ok then
				out[item] = v
			end
		end
	end
	local lib = task :: any
	if not lib then
		work()
		return out
	end
	local running = math.min(width or Gather.WIDTH, #items)
	for _ = 1, running do
		lib.spawn(function()
			work()
			running -= 1
		end)
	end
	while running > 0 do
		lib.wait()
	end
	return out
end

return Gather
