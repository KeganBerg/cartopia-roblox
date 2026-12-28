--!strict
-- What players really earn an hour at each level (Kegan, 2026-12-28: tune the pay with facts, not
-- estimates). Each server counts the coins its towns earn and spend and the time played, by level
-- (shared/PaySample), and adds them to one DataStore entry a day ("PayStats_v1", key "2026-12-28")
-- every few minutes and as it shuts down. No names or ids are kept, it never touches a player's
-- save, and admins aren't counted (they can give themselves coins). Read it with
-- tools/perf/paystats.luau.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local PaySample = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PaySample")) :: any

local PayStats = {}

PayStats.STORE = "PayStats_v1"
local EVERY = 300 -- seconds between saves
local STEP = 10 -- seconds between counts of the time played

local rows: { [string]: { [string]: number } } = {}
local paidAt: { [number]: number } = {}
local skip: (userId: number) -> boolean = function()
	return false
end

-- One change to a player's town (Towns.onChange).
function PayStats.changed(userId: number, before: any, after: any)
	if before.coins == after.coins and before.stats == after.stats then
		return
	end
	if skip(userId) then
		return
	end
	if PaySample.change(rows, before, after) then
		paidAt[userId] = os.clock()
	end
end

-- levels(): the level of every player whose town is open, by user id.
function PayStats.start(levels: () -> { [number]: number }, isAdmin: (userId: number) -> boolean)
	skip = isAdmin
	local store: DataStore? = nil
	if not RunService:IsStudio() then
		local ok, s = pcall(DataStoreService.GetDataStore, DataStoreService, PayStats.STORE)
		store = if ok then s else nil
	end
	local function keep()
		local mine = rows
		rows = {}
		local ds = store
		if not ds or next(mine) == nil then
			return
		end
		local ok, err = pcall(function()
			ds:UpdateAsync(PaySample.day(os.time()), function(old)
				return PaySample.merge(old, mine)
			end)
		end)
		if not ok then
			-- (Kept for the next time.)
			rows = PaySample.merge(rows, mine)
			warn(`[Cartopia] what players earned wasn't kept: {err}`)
		end
	end
	task.spawn(function()
		local last, saved = os.clock(), os.clock()
		while true do
			task.wait(STEP)
			local now = os.clock()
			local dt = math.min(now - last, 60)
			last = now
			local open = levels()
			for userId, level in open do
				local key = PaySample.key(level)
				if key and not skip(userId) then
					PaySample.put(rows, key, "seconds", dt)
					local at = paidAt[userId]
					if at and now - at < PaySample.BUSY then
						PaySample.put(rows, key, "busy", dt)
					end
				end
			end
			for userId in paidAt do
				if open[userId] == nil then
					paidAt[userId] = nil
				end
			end
			if now - saved >= EVERY then
				saved = now
				keep()
			end
		end
	end)
	game:BindToClose(keep)
end

return PayStats
