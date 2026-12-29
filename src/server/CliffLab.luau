--!strict
-- Halloran's Lab on the server (shared/CliffLab has the rules; client/CliffLab draws the rooms, runs
-- the experiments and asks). It checks they're where they say, times the experiments and the last
-- run on its own clock, keeps what they've done with their side quests (keys "lab.*"; the quest
-- "clifflab" pays the prize), pays the gold times and keeps the best-times boards.
--
--   CliffLab  RemoteEvent  client -> server: ("signal", "SLSSL") | ("enter", id) | ("go", id) |
--                          ("core", ms) | ("quit") | ("set", id) | ("run") | ("up") | ("take")
--                          server -> client: (action, id, result, extra)
--   Player attributes: CliffLab (shared/CliffLab.encode), LabRun (the server time the last run's up
--   at), Rental = "upside" (the sixth car, lent for the way out)
-- Boards: ReplicatedStorage.CliffLabBoards.<id> (StringValue, JSON rows { name, ms }).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Lab = shared("CliffLab")
local Rooms = shared("LabRooms")
local Quests = shared("SideQuests")

local Server = {}
Server.__index = Server

local LATE = 1.5 -- seconds past the run's end, for the network and the last fade
Server.RIDE = { id = Lab.CAR, model = Lab.CAR, name = "THE UPSIDE", color = "#f4f1e8" }

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	nowMs: () -> number, -- unix time in ms (which night it is)
}
type Try = { id: string, at: number?, check: number }

function Server.new(opts: Opts)
	return setmetatable({
		opts = opts,
		tries = {} :: { [number]: Try }, -- the experiment they're in
		sets = {} :: { [number]: { string } }, -- cores in the wheel so far
		waits = {} :: { [number]: number }, -- when the wheel's ready again, after a wrong order
		runs = {} :: { [number]: { ends: number, far: number } }, -- the last run
	}, Server)
end

-- A player's state (nil until their side quests have loaded).
function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Lab.fromState(sq.state[userId])
end

local function near(p: any, x: number, y: number, z: number, reach: number): boolean
	return (x - p.x) ^ 2 + (y - p.y) ^ 2 + (z - p.z) ^ 2 < reach * reach
end

-- An action by a player whose middle is at (x, y, z), at time `now` (seconds): its result and more
-- about it, nil when it's ignored. driving: in a car.
function Server.act(self: any, userId: number, action: string, id: string, x: number, y: number, z: number, now: number, driving: boolean): (string?, any)
	local s = self:state(userId)
	if not s then
		return nil, nil
	end
	local sq = self.opts.sideQuests
	if action == "signal" then
		if s.door then
			return "open", nil
		elseif not driving or not near(Lab.SPOT, x, y, z, Lab.SPOT_REACH + 8) then
			return "far", nil
		elseif id ~= Lab.pattern(Quests.nightId(self.opts.nowMs())) then
			return "wrong", nil
		end
		sq:mark(userId, Lab.DOOR_KEY, 1)
		return "open", nil
	elseif not s.door then
		return nil, nil
	elseif action == "enter" then
		-- (At its gate, in a car: the room's being built.)
		if not table.find(Lab.ORDER, id) or not driving or self.runs[userId] then
			return nil, nil
		elseif not Lab.inHall(x, y, z) and Rooms.where(x, y, z) == nil then
			return "far", nil
		end
		self.tries[userId] = { id = id, at = nil, check = 0 }
		return "in", nil
	elseif action == "go" then
		-- (Rolling: the clock starts. Again after going back to the start.)
		local t = self.tries[userId]
		if not t or t.id ~= id or Rooms.where(x, y, z) ~= id then
			return nil, nil
		end
		t.at, t.check = now, 0
		return "go", nil
	elseif action == "quit" then
		self.tries[userId] = nil
		if self.runs[userId] then
			self.runs[userId].ends = -math.huge
		end
		return nil, nil
	elseif action == "core" then
		local t = self.tries[userId]
		if not t or not t.at then
			return nil, nil
		end
		self:watch(userId, x, y, z)
		local r = Rooms.ROOMS[t.id]
		if not Rooms.atCore(t.id, x - r.x, y - r.y, z - r.z, 20) or t.check < #Rooms.CHECKS[t.id] then
			return "far", nil
		end
		local took = now - (t.at :: number)
		if took < Lab.FASTEST[t.id] then
			return "far", nil
		end
		-- (Their own clock, when it agrees with this one but for the network.)
		local said = tonumber(id)
		local ms = math.floor(took * 1000 + 0.5)
		if said and said == said and math.abs(said / 1000 - took) < 0.8 and said / 1000 >= Lab.FASTEST[t.id] then
			ms = math.floor(said + 0.5)
		end
		self.tries[userId] = nil
		local best = s.best[t.id]
		local first = not s.cores[t.id]
		sq:mark(userId, Lab.coreKey(t.id), 1)
		sq:mark(userId, Lab.bestKey(t.id), -ms)
		if Lab.count(Lab.fromState(sq.state[userId])) == #Lab.ORDER then
			sq:mark(userId, Lab.CORES_KEY, 1)
		end
		return "core", {
			id = t.id,
			ms = ms,
			first = first,
			pb = best ~= nil and ms < best,
			best = if best then math.min(best, ms) else ms,
			gold = ms <= Lab.GOLD[t.id] * 1000,
			newGold = ms <= Lab.GOLD[t.id] * 1000 and not s.gold[t.id],
		}
	elseif action == "set" then
		if s.wheel or Lab.count(s) < #Lab.ORDER or not table.find(Lab.ORDER, id) then
			return nil, nil
		elseif not near(Lab.DESK, x, y, z, 26) then
			return "far", nil
		elseif now < (self.waits[userId] or 0) then
			return "wait", self.waits[userId] - now
		end
		local set = self.sets[userId] or {}
		if table.find(set, id) then
			return nil, nil
		end
		table.insert(set, id)
		self.sets[userId] = set
		if #set < #Lab.ORDER then
			return "set", table.concat(set, ",")
		end
		self.sets[userId] = nil
		for i, q in Lab.wheelOrder(userId) do
			if set[i] ~= q then
				self.waits[userId] = now + Lab.WHEEL_WAIT
				return "wrong", Lab.WHEEL_WAIT
			end
		end
		sq:mark(userId, Lab.WHEEL_KEY, 1)
		return "open", nil
	elseif action == "clear" then
		self.sets[userId] = nil
		return nil, nil
	elseif action == "run" then
		if not s.wheel or s.up then
			return nil, nil
		elseif not driving then
			return "car", nil
		elseif not Lab.inHall(x, y, z) then
			return "far", nil
		end
		self.tries[userId] = nil
		self.runs[userId] = { ends = now + Lab.RUN_TIME + 2, far = 0 }
		return "go", self.runs[userId].ends
	elseif action == "up" then
		-- At the sixth car, off the end of the run.
		local run = self.runs[userId]
		if not run or run.far < Rooms.LEGS[5].v - 60 or not near(Lab.UPSIDE, x, y, z, 30) then
			return "far", nil
		end
		self.runs[userId] = nil
		sq:mark(userId, Lab.UP_KEY, 1)
		return "up", nil
	elseif action == "take" then
		if not s.up or s.out then
			return nil, nil
		elseif not near(Lab.DOWN, x, y, z, 30) then
			return "far", nil
		end
		return "take", nil
	end
	return nil, nil
end

-- Where they are now, each look: checkpoints passed in an experiment, how far down the last run.
function Server.watch(self: any, userId: number, x: number, y: number, z: number)
	local t = self.tries[userId]
	if t and t.at then
		local r = Rooms.ROOMS[t.id]
		t.check = Rooms.passed(t.id, x - r.x, y - r.y, z - r.z, t.check, true)
	end
	local run = self.runs[userId]
	if run and Rooms.where(x, y, z) == "run" then
		local v = z - Rooms.ROOMS.run.z
		-- (Along it, not jumped to the end of it.)
		if v > run.far and v < run.far + 260 then
			run.far = v
		end
	end
end

-- Whether the last run is over by time: "late", once.
function Server.over(self: any, userId: number, now: number): string?
	local run = self.runs[userId]
	if run and now > run.ends + LATE then
		self.runs[userId] = nil
		return if run.ends == -math.huge then "quit" else "late"
	end
	return nil
end

-- The sixth car's way out: driven clear of the rock.
function Server.drivenOut(self: any, userId: number, x: number, y: number, z: number, riding: boolean): boolean
	local s = self:state(userId)
	if not s or not s.up or s.out or not riding then
		return false
	end
	if z < Lab.OUTSIDE.z + 12 and near(Lab.OUTSIDE, x, y, z, 70) then
		self.opts.sideQuests:mark(userId, Lab.OUT_KEY, 1)
		return true
	end
	return false
end

function Server.busy(self: any, userId: number): boolean
	return self.runs[userId] ~= nil or self.tries[userId] ~= nil
end

function Server.forget(self: any, userId: number)
	self.tries[userId] = nil
	self.sets[userId] = nil
	self.waits[userId] = nil
	self.runs[userId] = nil
end

-- A gold: its pay, and all five's (pay and mark: true once it's in). Marked only when it's been
-- paid, so a town that isn't open yet is paid next time.
function Server.golds(self: any, userId: number, pay: (coins: number, gems: number) -> boolean, title: (string) -> ()): { [string]: any }?
	local s = self:state(userId)
	if not s then
		return nil
	end
	local sq = self.opts.sideQuests
	local out: { [string]: any } = { coins = 0 }
	local all = true
	for _, id in Lab.ORDER do
		if not s.gold[id] then
			if s.best[id] and s.best[id] <= Lab.GOLD[id] * 1000 and pay(Lab.GOLD_PAY, 0) then
				sq:mark(userId, Lab.goldKey(id), 1)
				out.coins += Lab.GOLD_PAY
			else
				all = false
			end
		end
	end
	if all and not s.allGold and pay(Lab.ALL_GOLD.coins, Lab.ALL_GOLD.gems) then
		sq:mark(userId, Lab.ALL_KEY, 1)
		title(Lab.ALL_GOLD.title)
		out.all = true
	end
	return if out.coins > 0 or out.all then out else nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

export type LiveOpts = {
	sideQuests: any,
	pay: (userId: number, coins: number, gems: number) -> boolean,
	giveTitle: (userId: number, title: string) -> boolean,
	rentals: any, -- server/IslandRentals: give, giveBack, driven
	rentalOpts: any,
}

local BOARD_TOP = 5
local FRESH = 60

function Server.start(remotes: Instance, opts: LiveOpts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local DataStoreService = (require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore")) :: any)
	local HttpService = game:GetService("HttpService")
	local self = Server.new({
		sideQuests = opts.sideQuests,
		nowMs = function(): number
			return DateTime.now().UnixTimestampMillis
		end,
	})
	local rentals = opts.rentals
	local event = Instance.new("RemoteEvent")
	event.Name = "CliffLab"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function show(player: Player)
		local s = self:state(player.UserId)
		if s then
			local text = Lab.encode(s)
			if shown[player.UserId] ~= text then
				shown[player.UserId] = text
				player:SetAttribute("CliffLab", text)
			end
		end
	end

	-- The boards.
	local folder = Instance.new("Folder")
	folder.Name = "CliffLabBoards"
	folder.Parent = ReplicatedStorage
	local values: { [string]: StringValue } = {}
	local rows: { [string]: { { id: number, name: string, ms: number } } } = {}
	local names: { [number]: string } = {}
	for _, id in Lab.ORDER do
		local v = Instance.new("StringValue")
		v.Name = id
		v.Value = "[]"
		v.Parent = folder
		values[id] = v
		rows[id] = {}
	end
	local function draw(id: string)
		local list = {}
		for i = 1, math.min(BOARD_TOP, #rows[id]) do
			table.insert(list, { name = rows[id][i].name, ms = rows[id][i].ms })
		end
		values[id].Value = HttpService:JSONEncode(list)
	end
	local function ordered(id: string): any
		return DataStoreService:GetOrderedDataStore(`LabBest_v1_{id}`)
	end
	local function refresh(id: string)
		local ok, page = pcall(function()
			return ordered(id):GetSortedAsync(true, BOARD_TOP):GetCurrentPage()
		end)
		if not ok or not page then
			return
		end
		local list = {}
		for _, e in page do
			local uid = tonumber(e.key)
			if uid and type(e.value) == "number" and e.value > 0 then
				local name = names[uid]
				if not name then
					local okN, got = pcall(function()
						return DataStoreService:GetDataStore("TrialNames_v1"):GetAsync(tostring(uid))
					end)
					name = if okN and type(got) == "string" then got else "Driver"
					names[uid] = name
				end
				table.insert(list, { id = uid, name = name :: string, ms = e.value })
			end
		end
		rows[id] = list
		draw(id)
	end
	task.spawn(function()
		-- (Only while somebody's in the lab to read them.)
		while true do
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root and Lab.inside(root.Position.X, root.Position.Y, root.Position.Z) then
					for _, id in Lab.ORDER do
						refresh(id)
					end
					task.wait(FRESH)
					break
				end
			end
			task.wait(3)
		end
	end)
	local function record(player: Player, id: string, ms: number)
		local uid = player.UserId
		local list = rows[id]
		for i = #list, 1, -1 do
			if list[i].id == uid then
				if list[i].ms <= ms then
					return
				end
				table.remove(list, i)
			end
		end
		table.insert(list, { id = uid, name = player.DisplayName, ms = ms })
		table.sort(list, function(a, b)
			return a.ms < b.ms
		end)
		draw(id)
		task.spawn(function()
			pcall(function()
				ordered(id):UpdateAsync(tostring(uid), function(old: any): number?
					if type(old) == "number" and old > 0 and old <= ms then
						return nil
					end
					return ms
				end)
			end)
			pcall(function()
				DataStoreService:GetDataStore("TrialNames_v1"):SetAsync(tostring(uid), player.DisplayName)
			end)
		end)
	end
	local paying: { [number]: boolean } = {}
	local function golds(player: Player)
		local uid = player.UserId
		if paying[uid] then
			return
		end
		paying[uid] = true
		local ok, got = pcall(self.golds, self, uid, function(coins: number, gems: number): boolean
			return opts.pay(uid, coins, gems)
		end, function(title: string)
			opts.giveTitle(uid, title)
		end)
		paying[uid] = nil
		if ok and got then
			show(player)
			event:FireClient(player, "gold", "", "paid", got)
		elseif not ok then
			warn(`Cliff lab golds: {got}`)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if type(action) ~= "string" or (id ~= nil and type(id) ~= "string") or #(id or "") > 12 then
			return
		end
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.08 then
			return
		end
		last[player.UserId] = now
		local root = rootOf(player)
		if not root then
			return
		end
		local driving = player:GetAttribute("Driving") == true
		if action == "run" and opts.rentalOpts.racing(player) and not self:busy(player.UserId) then
			return
		end
		local p = root.Position
		local ok, result, more = pcall(self.act, self, player.UserId, action, id or "", p.X, p.Y, p.Z, workspace:GetServerTimeNow(), driving)
		if not ok then
			warn(`Cliff lab: {result}`)
			return
		elseif result == nil then
			return
		end
		if action == "run" and result == "go" then
			player:SetAttribute("LabRun", more)
		elseif action == "up" and result == "up" then
			player:SetAttribute("LabRun", nil)
		elseif action == "take" and result == "take" then
			local D = Lab.DOWN
			local at = Vector3.new(D.x, D.y + 0.2, D.z)
			-- (Nose to the tunnel.)
			if not rentals.give(player, Server.RIDE, CFrame.lookAt(at, at - Vector3.zAxis), opts.rentalOpts) then
				event:FireClient(player, "take", "", "far")
				return
			end
		elseif action == "core" and result == "core" then
			record(player, more.id, more.ms)
		end
		show(player)
		event:FireClient(player, action, id or "", result, more)
		if action == "core" and result == "core" then
			golds(player)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			local uid = player.UserId
			if not shown[uid] then
				show(player)
				if shown[uid] then
					-- (A gold not paid for want of their town, last time.)
					task.delay(8, golds, player)
				end
			end
			local root = rootOf(player)
			if not root then
				continue
			end
			local p = root.Position
			if self:busy(uid) then
				self:watch(uid, p.X, p.Y, p.Z)
				local why = self:over(uid, workspace:GetServerTimeNow())
				if why then
					player:SetAttribute("LabRun", nil)
					event:FireClient(player, "run", "", why)
				end
			end
			if player:GetAttribute("Rental") == Server.RIDE.id then
				if self:drivenOut(uid, p.X, p.Y, p.Z, rentals.driven(player) == Server.RIDE.id) then
					show(player)
					event:FireClient(player, "out", "", "out")
				elseif math.abs(p.X - Lab.OUTSIDE.x) > 700 or p.Z < Lab.OUTSIDE.z - 800 then
					pcall(rentals.giveBack, player, opts.rentalOpts)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		shown[player.UserId] = nil
		self:forget(player.UserId)
	end)
	return self
end

return Server
