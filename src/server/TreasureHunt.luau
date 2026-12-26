--!strict
-- The Daily Treasure Hunt on the server (rules, spots and prizes in shared/TreasureHunt; the map
-- is client/Panels/Hunt, the glint and the chest client/TreasureHunt).
--
-- Each player's hunt record is kept in the "TreasureHunt_v1" DataStore under "u_<user id>" and is
-- moved on with UpdateAsync BEFORE the chest is paid, so two servers (or two quick digs) can never
-- pay the same day twice. It reaches the player's client in their "Hunt" attribute (shared/
-- TreasureHunt.encode). The dig itself is a ProximityPrompt (hold E / DIG for 3 s) on a part at
-- today's spot, moved at midnight UTC: the server checks the player is on foot, close enough and
-- hasn't dug today, rolls the chest, pays it like a Daily Reward and tells their screen
-- ("TreasureHunt" remote "dug"). Time spent inside today's circle without digging is counted here,
-- and past HINT_AFTER the player's "HuntHint" attribute (today's day number) shows a smaller circle.
-- The first map opening of the day ("open") starts the Fastest Finders clock: the board is an
-- OrderedDataStore per day, read once a minute into workspace attribute "HuntBoard" (JSON).
-- Without DataStores (tests, the emulator) it all lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Shared = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TreasureHunt"))
		else (require :: any)("../shared/TreasureHunt")
) :: any

local Server = {}
Server.__index = Server

Server.STORE = "TreasureHunt_v1"
Server.REMOTE = "TreasureHunt"
Server.PROMPT = "TreasureDig"
-- Seconds between two digs or opens by one player.
Server.GAP = 1

export type Mods = {
	now: () -> number,
	random: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so the chest can be paid)
	pay: (userId: number, gift: any, tag: string, tier: any) -> boolean,
	-- Hands over every milestone prize the record has reached and the player hasn't got yet
	-- (titles, the aura, the car: each checked, so it's safe to call again, and a prize that
	-- couldn't be given, say the town wasn't open, is given next time).
	catchup: ((userId: number, rec: any) -> ())?,
	-- A Fastest Finders time (seconds from first opening today's map to digging).
	finished: ((userId: number, day: number, seconds: number) -> ())?,
	changed: ((userId: number) -> ())?,
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
		inArea: { [number]: { day: number, s: number } },
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, last = {}, inArea = {} }, Server)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- Reads the player's record (once per visit). Returns false if the store failed.
function Server.load(self: Server, userId: number): boolean
	if self.recs[userId] then
		return true
	end
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	self.recs[userId] = Shared.clean(raw)
	return true
end

function Server.record(self: Server, userId: number): any
	return self.recs[userId]
end

function Server.forget(self: Server, userId: number)
	self.recs[userId] = nil
	self.last[userId] = nil
	self.inArea[userId] = nil
end

local function tooSoon(self: Server, userId: number): boolean
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Server.GAP then
		return true
	end
	self.last[userId] = t
	return false
end

-- The player opened today's map: the first time today starts their Fastest Finders clock.
-- Returns true if it was the first time.
function Server.open(self: Server, userId: number): boolean
	if not self:load(userId) then
		return false
	end
	local t = self.mods.now()
	local today = Shared.dayOf(t)
	local rec = self.recs[userId]
	if rec.open == today or rec.day == today then
		return false
	end
	local got: any = nil
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local r = Shared.clean(old)
		if r.open == today then
			got = r
			return nil
		end
		r.open, r.openAt = today, t
		got = r
		return r
	end)
	if not ok or not got then
		return false
	end
	self.recs[userId] = got
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return true
end

-- Counts time inside today's circle (a player on the hunt, not yet dug): call every `dt` seconds
-- with where they are. Returns true the moment they've earned the smaller circle.
function Server.tick(self: Server, userId: number, x: number, z: number, dt: number): boolean
	local rec = self.recs[userId]
	if not rec then
		return false
	end
	local today = Shared.dayOf(self.mods.now())
	if rec.day == today or rec.open ~= today then
		return false
	end
	local a = self.inArea[userId]
	if not a or a.day ~= today then
		a = { day = today, s = 0 }
		self.inArea[userId] = a
	end
	if a.s >= Shared.HINT_AFTER or not Shared.inArea(today, x, z) then
		return false
	end
	a.s += dt
	return a.s >= Shared.HINT_AFTER
end

function Server.hinted(self: Server, userId: number): boolean
	local a = self.inArea[userId]
	return a ~= nil and a.day == Shared.dayOf(self.mods.now()) and a.s >= Shared.HINT_AFTER
end

-- Digs today's chest: feet at (x, y, z), seated = in a car or seat. Returns { tier, gift, run,
-- total, milestones, seconds? }, or nil and why ("slow down", "busy", "dug", "far", "seated",
-- "town not loaded").
function Server.dig(self: Server, userId: number, x: number, y: number, z: number, seated: boolean): (any, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	if seated then
		return nil, "seated"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	local t = self.mods.now()
	local today = Shared.dayOf(t)
	if not Shared.canToday(self.recs[userId], today) then
		return nil, "dug"
	end
	if not Shared.canDig(today, x, y, z) then
		return nil, "far"
	end
	if not self.mods.ready(userId) then
		return nil, "town not loaded"
	end
	-- Move the record on first (from the stored copy): if another server already paid today,
	-- nothing is paid here.
	local got: any, seen: any, won: { number } = nil, nil, {}
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local rec = Shared.clean(old)
		seen = rec
		local run = Shared.nextRun(rec, today)
		if run == nil then
			got = nil
			return nil
		end
		local total = rec.total + 1
		local new, ms = Shared.newMilestones(rec, total)
		won = new
		got = { day = today, run = run, best = math.max(rec.best, run), total = total, ms = ms, open = rec.open, openAt = rec.openAt }
		return got
	end)
	if not ok then
		return nil, "busy"
	end
	if not got then
		if seen then
			self.recs[userId] = seen
		end
		if self.mods.changed then
			self.mods.changed(userId)
		end
		return nil, "dug"
	end
	self.recs[userId] = got
	local tier = Shared.rollTier(self.mods.random(), got.run)
	self.mods.pay(userId, tier.gift, `{today}`, tier)
	if self.mods.catchup then
		self.mods.catchup(userId, got)
	end
	local seconds: number? = nil
	if got.open == today and got.openAt > 0 then
		seconds = math.max(1, t - got.openAt)
		if self.mods.finished then
			self.mods.finished(userId, today, seconds :: number)
		end
	end
	self.inArea[userId] = nil
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return { tier = tier.id, gift = tier.gift, run = got.run, total = got.total, milestones = won, seconds = seconds, streak = Shared.streakDay(got.run) }, nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

function Server.roblox(mods: { ready: (userId: number) -> boolean, pay: (userId: number, gift: any, tag: string, tier: any) -> boolean, catchup: (userId: number, rec: any) -> () }): Server
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ProximityPromptService = game:GetService("ProximityPromptService")
	local HttpService = game:GetService("HttpService")
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Server.STORE)
	end)
	local memory: { [string]: any } = {}
	local remote = Instance.new("RemoteEvent")
	remote.Name = Server.REMOTE
	remote.Parent = ReplicatedStorage
	local rng = Random.new()
	local self: Server
	local function show(player: Player)
		local rec = self:record(player.UserId)
		if rec then
			player:SetAttribute("Hunt", Shared.encode(rec))
		end
	end
	-- Today's Fastest Finders: an ordered store per day (seconds, lowest first).
	local function board(day: number): any
		local ok, b = pcall(function()
			return DataStoreService:GetOrderedDataStore(`HuntFast_{day}`)
		end)
		return if ok then b else nil
	end
	local names: { [number]: string } = {}
	local function nameOf(userId: number): string
		if names[userId] then
			return names[userId]
		end
		local p = Players:GetPlayerByUserId(userId)
		local n = if p then p.DisplayName else nil
		if not n then
			local ok, got = pcall(function()
				return Players:GetNameFromUserIdAsync(userId)
			end)
			n = if ok and type(got) == "string" then got else "Player"
		end
		names[userId] = n :: string
		return n :: string
	end
	local memBoard: { [number]: { [number]: number } } = {}
	self = Server.new({
		now = os.time,
		random = function(): number
			return rng:NextNumber()
		end,
		read = function(key: string): any
			if not store then
				return memory[key]
			end
			local ok, v = pcall(function()
				return store:GetAsync(key)
			end)
			if not ok then
				return false
			end
			return v
		end,
		update = function(key: string, fn: (any) -> any): boolean
			if not store then
				local v = fn(memory[key])
				if v ~= nil then
					memory[key] = v
				end
				return true
			end
			return (pcall(function()
				store:UpdateAsync(key, fn)
			end))
		end,
		ready = mods.ready,
		pay = mods.pay,
		catchup = mods.catchup,
		finished = function(userId: number, day: number, seconds: number)
			local b = if store then board(day) else nil
			if b then
				task.spawn(pcall, function()
					b:SetAsync(keyOf(userId), math.floor(seconds))
				end)
			else
				memBoard[day] = memBoard[day] or {}
				memBoard[day][userId] = math.floor(seconds)
			end
		end,
		changed = function(userId: number)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				show(player)
			end
		end,
	})

	-- The dig prompt: a still, unseen part at today's spot (client/TreasureHunt draws the glint and
	-- hides the prompt from anyone who's dug today or is driving).
	local spot = Instance.new("Part")
	spot.Name = "TreasureSpot"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.new(2, 2, 2)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Server.PROMPT
	prompt.ActionText = "Dig"
	prompt.ObjectText = "Treasure"
	prompt.HoldDuration = Shared.HOLD
	prompt.MaxActivationDistance = Shared.REACH + 2
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = spot
	local placedDay = -1
	local function place()
		local day = Shared.dayOf(os.time())
		if day == placedDay then
			return
		end
		placedDay = day
		local s = Shared.spotFor(day)
		spot.CFrame = CFrame.new(s.x, s.y + 2, s.z)
		spot:SetAttribute("Day", day)
	end
	place()
	spot.Parent = workspace

	local function feet(player: Player): (Vector3?, boolean)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not hum then
			return nil, false
		end
		local seated = hum.Sit or hum.SeatPart ~= nil or player:GetAttribute("Driving") == true
		return root.Position - Vector3.new(0, 3, 0), seated
	end

	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt, player: Player)
		if p ~= prompt then
			return
		end
		local pos, seated = feet(player)
		if not pos then
			return
		end
		local result, why = self:dig(player.UserId, pos.X, pos.Y, pos.Z, seated)
		if result then
			remote:FireClient(player, "dug", HttpService:JSONEncode(result))
		elseif why then
			remote:FireClient(player, "no", why)
		end
	end)
	remote.OnServerEvent:Connect(function(player: Player, op: any)
		if op == "open" then
			if not tooSoon(self, player.UserId) then
				self:open(player.UserId)
			end
		end
	end)

	local function join(player: Player)
		task.spawn(function()
			for _ = 1, 3 do
				if self:load(player.UserId) then
					break
				end
				task.wait(5)
			end
			if player.Parent then
				show(player)
			end
			-- Milestone prizes not handed over yet (once the town, Lucky Roll and titles have loaded).
			for _ = 1, 6 do
				task.wait(15)
				local rec = self:record(player.UserId)
				if not player.Parent or not rec then
					break
				end
				if rec.total >= Shared.MILESTONES[1].at and mods.ready(player.UserId) then
					pcall(mods.catchup, player.UserId, rec)
					break
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		self:forget(player.UserId)
		names[player.UserId] = nil
	end)

	-- Every 2 s: midnight moves the spot; time inside the circle earns the smaller one.
	task.spawn(function()
		local TICK = 2
		while true do
			task.wait(TICK)
			place()
			local today = Shared.dayOf(os.time())
			for _, player in Players:GetPlayers() do
				local pos = feet(player)
				if pos and self:tick(player.UserId, pos.X, pos.Z, TICK) then
					player:SetAttribute("HuntHint", today)
				elseif not self:hinted(player.UserId) and player:GetAttribute("HuntHint") ~= nil and player:GetAttribute("HuntHint") ~= today then
					player:SetAttribute("HuntHint", nil)
				end
			end
		end
	end)

	-- Today's board, once a minute.
	task.spawn(function()
		while true do
			local day = Shared.dayOf(os.time())
			local rows = {}
			if store then
				local b = board(day)
				local ok, pages = pcall(function()
					return b:GetSortedAsync(true, Shared.BOARD)
				end)
				if ok and pages then
					for _, e in pages:GetCurrentPage() do
						local uid = tonumber(string.match(e.key, "^u_(%d+)$"))
						if uid then
							table.insert(rows, { n = nameOf(uid), t = e.value })
						end
					end
				end
			else
				local list = {}
				for uid, s in memBoard[day] or {} do
					table.insert(list, { uid = uid, t = s })
				end
				table.sort(list, function(a, b)
					return a.t < b.t
				end)
				for i = 1, math.min(Shared.BOARD, #list) do
					table.insert(rows, { n = nameOf(list[i].uid), t = list[i].t })
				end
			end
			workspace:SetAttribute("HuntBoard", HttpService:JSONEncode({ day = day, rows = rows }))
			task.wait(if store then 60 else 10)
		end
	end)
	return self
end

return Server
