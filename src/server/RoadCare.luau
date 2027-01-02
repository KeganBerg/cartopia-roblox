--!strict
-- Keeps how old each stretch of a player's town roads is, and repaves them when they ask
-- (shared/RoadCare has the rules; client/RoadCare the bubble, the card and the road crew).
--
-- In a store of its own, "RoadCare_v1": nothing here reads or writes the town's save. A player whose
-- record couldn't be read has plain used roads this visit, and nothing is written over what's kept.

local env = (getfenv(1) :: any)
local Rules = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RoadCare"))
	else (require :: any)("../shared/RoadCare")) :: any

local RoadCare = {}
RoadCare.STORE = "RoadCare_v1"

local WRITE_GAP = 20 -- seconds a change waits for more before it's written

type Kept = { record: any, known: { [string]: boolean }?, dirty: boolean, waiting: boolean }
local kept: { [number]: Kept } = {}

-- What it needs of Roblox (tests/roadcare gives its own).
type Host = { now: () -> number, wait: (number) -> (), delay: (number, () -> ()) -> () }
local host: Host

local function today(): number
	return Rules.day(host.now())
end

-- For server/TownView, as it draws a town: each stretch's look.
function RoadCare.looks(userId: number, roads: { string }): ((string) -> (number, number))?
	local k = kept[userId]
	if not k then
		return nil
	end
	local now = today()
	local changed
	changed, k.known = Rules.sync(k.record, roads, k.known, now)
	if changed then
		k.dirty = true
	end
	return function(key: string): (number, number)
		return Rules.look(k.record, key, now)
	end
end

-- What keeps the records in `store`, apart from Roblox itself. viewOf(player): their town's view
-- (server/TownView), once there is one.
function RoadCare.keeper(store: any, viewOf: (any) -> any, with: Host)
	host = with
	table.clear(kept)
	local keeper = { writing = 0 }
	local function write(userId: number, k: Kept)
		k.dirty = false
		keeper.writing += 1
		local ok = pcall(store.SetAsync, store, tostring(userId), k.record)
		keeper.writing -= 1
		if not ok then
			k.dirty = true -- (Tried again on the next change, or on leaving.)
		end
	end
	local function writeSoon(userId: number, k: Kept)
		if k.waiting then
			return
		end
		k.waiting = true
		host.delay(WRITE_GAP, function()
			k.waiting = false
			if kept[userId] == k and k.dirty then
				write(userId, k)
			end
		end)
	end
	function keeper.join(player: any)
		local ok, raw = false, nil
		for try = 1, 3 do
			ok, raw = pcall(store.GetAsync, store, tostring(player.UserId))
			if ok or not player.Parent then
				break
			end
			host.wait(try * 2)
		end
		if not ok then
			return
		end
		-- (Their town first: whether it's a new one says how old its roads are.)
		while player.Parent and not (viewOf(player) and viewOf(player).last) do
			host.wait(0.5)
		end
		if not player.Parent or kept[player.UserId] then
			return
		end
		local record = Rules.clean(raw, today())
		local k: Kept = { record = record or Rules.start(tonumber(viewOf(player).last.level) or 1, today()), known = nil, dirty = record == nil, waiting = false }
		kept[player.UserId] = k
		viewOf(player):ageRoads()
		if k.dirty then
			writeSoon(player.UserId, k)
		end
	end
	function keeper.leave(player: any)
		local k = kept[player.UserId]
		kept[player.UserId] = nil
		if k and k.dirty then
			write(player.UserId, k)
		end
	end
	-- The server's closing: whatever hasn't been written yet.
	function keeper.close()
		for userId, k in kept do
			if k.dirty then
				write(userId, k)
			end
		end
	end
	-- Repaves one stretch ("x,z"), or every worn one (nothing). Gives back which were.
	local last: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
	function keeper.ask(player: any, key: any): any
		if key ~= nil and (type(key) ~= "string" or #key > 12) then
			return nil
		end
		local now = host.now()
		if last[player] and now - last[player] < 0.4 then
			return nil
		end
		last[player] = now
		local k, view = kept[player.UserId], viewOf(player)
		if not k or not view or not view.last then
			return nil
		end
		local done = Rules.repave(k.record, view.last.roads or {}, key, today())
		if #done > 0 then
			k.dirty = true
			writeSoon(player.UserId, k)
			view:ageRoads()
		end
		return done
	end
	return keeper
end

function RoadCare.start(remote: RemoteFunction, viewOf: (Player) -> any)
	local Players = game:GetService("Players")
	local found, store = pcall(function(): any
		return game:GetService("DataStoreService"):GetDataStore(RoadCare.STORE)
	end)
	if not found then
		-- (A place that isn't published has no stores: only for as long as the server's up.)
		local held = {}
		store = {
			GetAsync = function(_: any, id: string): any
				return held[id]
			end,
			SetAsync = function(_: any, id: string, v: any)
				held[id] = v
			end,
		}
	end
	local keeper = RoadCare.keeper(store, viewOf, {
		now = function(): number
			return workspace:GetServerTimeNow()
		end,
		wait = function(s: number)
			task.wait(s)
		end,
		delay = function(s: number, f: () -> ())
			task.delay(s, f)
		end,
	})
	Players.PlayerAdded:Connect(keeper.join)
	for _, p in Players:GetPlayers() do
		task.spawn(keeper.join, p)
	end
	Players.PlayerRemoving:Connect(keeper.leave)
	game:BindToClose(function()
		keeper.close()
		local deadline = os.clock() + 20
		while keeper.writing > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
	remote.OnServerInvoke = keeper.ask
end

return RoadCare
