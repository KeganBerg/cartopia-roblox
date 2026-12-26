--!strict
-- Barn finds on the server (rules, this week's barns and Kegan's prizes in shared/BarnFinds; the
-- doors, tarp and tow are drawn by client/BarnFinds, the cards by client/Popups/BarnFinds).
--
-- Each player's record is kept in the "BarnFinds_v1" DataStore under "u_<user id>" and is moved on
-- with UpdateAsync BEFORE anything is paid, so two servers (or two quick deliveries) can never pay
-- the same find twice. It reaches the player's client in their "Barn" attribute
-- (shared/BarnFinds.encode).
--
-- The tarp is a ProximityPrompt (hold E for BarnFinds.HOLD) on a still, unseen part at each of the
-- week's six cars, moved when the week turns: the server checks the player is on foot, close, hasn't
-- towed that one home this week, isn't towing another and has room on Rusty's lot, then starts the
-- tow (only in memory: leave the game and the car is back in its barn). The tow shows to everyone in
-- the player's "BarnTow" attribute. Twice a second each tow is looked at: warped (a jump no car can
-- drive), or in a different car than it was hooked to, and it's let go ("dropped"); driving into the
-- player's own town delivers it: the record moved on, then the car onto Rusty's lot with its pay
-- (and the full week's prize, and any milestone). Without DataStores (tests, the emulator) it all
-- lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Shared = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BarnFinds"))
		else (require :: any)("../shared/BarnFinds")
) :: any

local Server = {}
Server.__index = Server

Server.STORE = "BarnFinds_v1"
Server.REMOTE = "BarnFinds"
Server.PROMPT = "BarnTarp"
-- Seconds between two pulls by one player.
Server.GAP = 1
-- A tow is let go if the player moves more than this many studs in one look (twice a second): a
-- warp (the fastest car, boosting, covers under 90).
Server.JUMP = 200

export type Tow = { week: number, slot: number, model: string, rarity: string, car: string? }

export type Mods = {
	now: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so the car can go onto its lot)
	room: (userId: number) -> boolean, -- Rusty's lot has a free space
	-- Puts slot's car on the player's lot and pays pay (and, the week finished, FULL_WEEK).
	pay: (userId: number, slot: any, pay: any, full: boolean) -> boolean,
	-- Hands over every milestone prize the record has reached and the player hasn't got yet
	-- (titles, the aura, the car: each checked, so it's safe to call again).
	catchup: ((userId: number, rec: any) -> ())?,
	changed: ((userId: number) -> ())?,
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
		tows: { [number]: Tow },
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, last = {}, tows = {} }, Server)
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

function Server.tow(self: Server, userId: number): Tow?
	local t = self.tows[userId]
	if t and t.week ~= Shared.weekOf(self.mods.now()) then
		-- (The week turned: that barn's car isn't there any more.)
		self.tows[userId] = nil
		return nil
	end
	return t
end

function Server.forget(self: Server, userId: number)
	self.recs[userId] = nil
	self.last[userId] = nil
	self.tows[userId] = nil
end

local function tooSoon(self: Server, userId: number): boolean
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Server.GAP then
		return true
	end
	self.last[userId] = t
	return false
end

-- Pulls the tarp off this week's find `slot`: feet at (x, y, z), seated = in a car or seat.
-- Returns the tow, or nil and why ("slow down", "seated", "busy", "gone", "far", "got", "towing",
-- "full", "town not loaded").
function Server.pull(self: Server, userId: number, slot: number, x: number, y: number, z: number, seated: boolean): (Tow?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	if seated then
		return nil, "seated"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	local week = Shared.weekOf(self.mods.now())
	local s = Shared.slot(week, slot)
	if not s then
		return nil, "gone"
	end
	if not Shared.canPull(s, x, y, z) then
		return nil, "far"
	end
	if Shared.has(self.recs[userId], week, slot) then
		return nil, "got"
	end
	local now = self:tow(userId)
	if now then
		return nil, if now.slot == slot then "towing" else "towing other"
	end
	if not self.mods.ready(userId) then
		return nil, "town not loaded"
	end
	if not self.mods.room(userId) then
		return nil, "full"
	end
	local t: Tow = { week = week, slot = slot, model = s.model, rarity = s.rarity }
	self.tows[userId] = t
	return t, nil
end

-- Lets the tow go (it's back in its barn). Returns whether there was one.
function Server.drop(self: Server, userId: number): boolean
	local had = self.tows[userId] ~= nil
	self.tows[userId] = nil
	return had
end

-- The tow has rolled into the player's town. Returns { slot, model, rarity, kind, pay, full,
-- total, milestones }, or nil and why ("none", "busy", "full", "town not loaded", "got").
function Server.deliver(self: Server, userId: number): (any, string?)
	local t = self:tow(userId)
	if not t then
		return nil, "none"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	if not self.mods.ready(userId) then
		return nil, "town not loaded"
	end
	if not self.mods.room(userId) then
		return nil, "full"
	end
	local s = Shared.slot(t.week, t.slot)
	if not s then
		self.tows[userId] = nil
		return nil, "none"
	end
	-- Move the record on first (from the stored copy): if another server already took this find
	-- home, nothing is paid here.
	local got: any, seen: any, full, won = nil, nil, false, {}
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local rec = Shared.clean(old)
		seen = rec
		local new, f, w = Shared.deliver(rec, t.week, t.slot)
		got, full, won = new, f, w
		return new
	end)
	if not ok then
		return nil, "busy"
	end
	self.tows[userId] = nil
	if not got then
		if seen then
			self.recs[userId] = seen
		end
		if self.mods.changed then
			self.mods.changed(userId)
		end
		return nil, "got"
	end
	self.recs[userId] = got
	local pay = Shared.payFor(s)
	self.mods.pay(userId, s, pay, full)
	if self.mods.catchup then
		self.mods.catchup(userId, got)
	end
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return { slot = t.slot, model = s.model, rarity = s.rarity, kind = s.kind, pay = pay, full = full, total = got.total, milestones = won }, nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

export type RobloxMods = {
	ready: (userId: number) -> boolean,
	room: (userId: number) -> boolean,
	pay: (userId: number, slot: any, pay: any, full: boolean) -> boolean,
	catchup: (userId: number, rec: any) -> (),
	home: (player: Player, at: Vector3) -> boolean, -- (x, z) is on the player's own town
}

function Server.roblox(mods: RobloxMods): Server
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
	local self: Server
	local function show(player: Player)
		local rec = self:record(player.UserId)
		if rec then
			player:SetAttribute("Barn", Shared.encode(rec))
		end
	end
	self = Server.new({
		now = os.time,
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
		room = mods.room,
		pay = mods.pay,
		catchup = mods.catchup,
		changed = function(userId: number)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				show(player)
			end
		end,
	})

	-- The six tarps: still, unseen parts at this week's cars (client/BarnFinds draws the tarp and
	-- the car, and shows a prompt only to a player who's opened the doors and hasn't got that one).
	local folder = Instance.new("Folder")
	folder.Name = "BarnFinds"
	local prompts: { [ProximityPrompt]: number } = {}
	local spots: { BasePart } = {}
	for i = 1, Shared.SLOTS do
		local part = Instance.new("Part")
		part.Name = `BarnFind{i}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.new(2, 2, 2)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = Server.PROMPT
		prompt.ActionText = "Pull tarp"
		prompt.ObjectText = "Barn find"
		prompt.HoldDuration = Shared.HOLD
		prompt.MaxActivationDistance = Shared.REACH
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = part
		part.Parent = folder
		prompts[prompt] = i
		spots[i] = part
	end
	local placedWeek = -1
	local function place()
		local week = Shared.weekOf(os.time())
		if week == placedWeek then
			return
		end
		placedWeek = week
		for i, s in Shared.slots(week) do
			spots[i].CFrame = CFrame.new(s.x, s.y + 3, s.z)
		end
		folder:SetAttribute("Week", week)
		-- (Any tow from last week is let go.)
		for _, player in Players:GetPlayers() do
			if not self:tow(player.UserId) and player:GetAttribute("BarnTow") ~= nil then
				player:SetAttribute("BarnTow", nil)
			end
		end
	end
	place()
	folder.Parent = workspace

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
	-- The car the player is driving now (its model id), or nil on foot.
	local function carOf(player: Player): string?
		if player:GetAttribute("Driving") ~= true then
			return nil
		end
		local car = player.Character and player.Character:FindFirstChild("Car")
		local m = car and car:GetAttribute("Model")
		return if type(m) == "string" then m else nil
	end
	local lastAt: { [Player]: Vector3 } = {}
	local function setTow(player: Player, t: Tow?)
		player:SetAttribute("BarnTow", if t then Shared.towTag(t.week, t.slot, t.model) else nil)
	end

	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt, player: Player)
		local slot = prompts[p]
		if not slot then
			return
		end
		local pos, seated = feet(player)
		if not pos then
			return
		end
		local t, why = self:pull(player.UserId, slot, pos.X, pos.Y, pos.Z, seated)
		if t then
			lastAt[player] = pos
			setTow(player, t)
			local s = Shared.slot(t.week, t.slot)
			remote:FireClient(player, "found", HttpService:JSONEncode({ slot = t.slot, model = t.model, rarity = t.rarity, kind = s and s.kind }))
		elseif why then
			remote:FireClient(player, "no", why)
		end
	end)
	remote.OnServerEvent:Connect(function(player: Player, op: any)
		-- (The player let the car go themselves: client/BarnFinds' LET GO.)
		if op == "drop" and self:drop(player.UserId) then
			setTow(player, nil)
			remote:FireClient(player, "dropped", "let go")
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
		lastAt[player] = nil
	end)

	-- Twice a second: the week's tarps move when it turns; each tow is let go if warped or swapped
	-- to another car, and delivered once it's driven into the player's own town.
	local warned: { [Player]: number } = {}
	task.spawn(function()
		local TICK = 0.5
		while true do
			task.wait(TICK)
			place()
			for _, player in Players:GetPlayers() do
				local t = self:tow(player.UserId)
				if not t then
					if player:GetAttribute("BarnTow") ~= nil then
						setTow(player, nil)
					end
					lastAt[player] = nil
					continue
				end
				local pos = feet(player)
				if not pos then
					continue
				end
				local was = lastAt[player]
				lastAt[player] = pos
				local car = carOf(player)
				if was and (pos - was).Magnitude > Server.JUMP then
					self:drop(player.UserId)
					setTow(player, nil)
					remote:FireClient(player, "dropped", "warp")
					continue
				end
				if car then
					if t.car == nil then
						t.car = car
					elseif t.car ~= car then
						self:drop(player.UserId)
						setTow(player, nil)
						remote:FireClient(player, "dropped", "car")
						continue
					end
				end
				if car and mods.home(player, pos) then
					local result, why = self:deliver(player.UserId)
					if result then
						setTow(player, nil)
						remote:FireClient(player, "home", HttpService:JSONEncode(result))
					elseif why == "full" or why == "town not loaded" or why == "busy" then
						-- (Kept hooked on: say so now and then, not every look.)
						if os.clock() - (warned[player] or 0) > 20 then
							warned[player] = os.clock()
							remote:FireClient(player, "no", why)
						end
					else
						setTow(player, nil)
					end
				end
			end
		end
	end)
	return self
end

return Server
