--!strict
-- Daily Rewards on the server (gifts and rules in shared/LoginRewards; the menu is
-- client/Panels/Login). Each player's streak is kept in the "LoginRewards_v1" DataStore under
-- "u_<user id>" ({ day, step, run, total }) and is moved on with UpdateAsync BEFORE the gift is
-- paid, so two servers (or two quick taps) can never pay the same day twice. The streak reaches
-- the player's client in their "Login" attribute ("day,step,run"; set once loaded). Its own store:
-- the town save (Saves/Towns) is not touched. Without DataStores (tests, the emulator) it all
-- lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Shared = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LoginRewards"))
		else (require :: any)("../shared/LoginRewards")
) :: any

local Login = {}
Login.__index = Login

Login.STORE = "LoginRewards_v1"
-- Seconds between two claims by one player.
Login.GAP = 1

export type Mods = {
	now: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so the gift can be paid)
	pay: (userId: number, gift: any, step: number, day: number) -> boolean,
	-- Pays a streak prize (shared/LoginRewards.MILESTONES[i]): its crate and aura (titles show
	-- from the record by themselves).
	milestone: ((userId: number, i: number, m: any) -> ())?,
	changed: ((userId: number) -> ())?,
	claimed: ((userId: number, run: number) -> ())?,
}

export type Login = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
	},
	Login
))

function Login.new(mods: Mods): Login
	return setmetatable({ mods = mods, recs = {}, last = {} }, Login)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- Reads the player's streak (once per visit). Returns false if the store failed.
function Login.load(self: Login, userId: number): boolean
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

function Login.loaded(self: Login, userId: number): boolean
	return self.recs[userId] ~= nil
end

function Login.record(self: Login, userId: number): any
	return self.recs[userId]
end

function Login.forget(self: Login, userId: number)
	self.recs[userId] = nil
	self.last[userId] = nil
end

-- Claims today's gift: returns { step, run, gift, saved, milestones }, or nil and why ("slow
-- down", "busy", "claimed", "town not loaded"). saved: the week's Streak Shield covered a missed
-- day; milestones: the streak prizes won by this claim (indexes into Shared.MILESTONES).
function Login.claim(self: Login, userId: number): (any, string?)
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Login.GAP then
		return nil, "slow down"
	end
	self.last[userId] = t
	if not self:load(userId) then
		return nil, "busy"
	end
	local today = Shared.dayOf(t)
	if Shared.nextOf(self.recs[userId], today) == nil then
		return nil, "claimed"
	end
	if not self.mods.ready(userId) then
		return nil, "town not loaded"
	end
	-- Move the streak on first (from the stored copy): if another server already did today,
	-- nothing is paid here.
	local got: any = nil
	local seen: any = nil
	local saved, won = false, {}
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local rec = Shared.clean(old)
		seen = rec
		local step, run, shielded = Shared.nextOf(rec, today)
		if step == nil then
			got = nil
			return nil
		end
		local new, ms = Shared.newMilestones(rec, run)
		saved, won = shielded, new
		got = {
			day = today,
			step = step,
			run = run,
			total = rec.total + 1,
			best = math.max(rec.best, run),
			ms = ms,
			shield = if shielded then Shared.weekOf(today) else rec.shield,
		}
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
		return nil, "claimed"
	end
	self.recs[userId] = got
	local gift = Shared.GIFTS[got.step]
	self.mods.pay(userId, gift, got.step, today)
	if self.mods.milestone then
		for _, i in won do
			self.mods.milestone(userId, i, Shared.MILESTONES[i])
		end
	end
	if self.mods.changed then
		self.mods.changed(userId)
	end
	if self.mods.claimed then
		self.mods.claimed(userId, got.run)
	end
	return { step = got.step, run = got.run, gift = gift, saved = saved, milestones = won }, nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

-- The streak title over the player's head (shared/HeadTitles "StreakTitle"): the best one won.
local function title(character: Model, text: string)
	local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 10)
	if not head then
		return
	end
	local gui = head:FindFirstChild("StreakTitle") :: BillboardGui?
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "StreakTitle"
		-- Size, height and distance come from HeadTitles.stack below.
		g.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Text = ""
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextColor3 = Color3.fromHex("#ffb03a")
		label.TextStrokeColor3 = Color3.fromHex("#5a1a00")
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
		gui = g
	end
	local label = (gui :: any):FindFirstChild("Text") :: TextLabel?
	if label then
		label.Text = text
	end
	local ok, HeadTitles = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HeadTitles")) :: any
	end)
	if ok then
		HeadTitles.stack(head)
	end
end

function Login.roblox(pay: (userId: number, gift: any, step: number, day: number) -> boolean, ready: (userId: number) -> boolean, milestone: ((userId: number, i: number, m: any) -> ())?): Login
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Login.STORE)
	end)
	local memory: { [string]: any } = {}
	local reminders = require(script.Parent:WaitForChild("Reminders")).roblox()
	local self: Login
	local function show(player: Player)
		local rec = self:record(player.UserId)
		if rec then
			player:SetAttribute("Login", Shared.encode(rec))
			local t = Shared.titleOf(rec)
			if t and player.Character then
				task.spawn(title, player.Character, Shared.TITLES[t])
			end
		end
	end
	self = Login.new({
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
		ready = ready,
		pay = pay,
		milestone = milestone,
		claimed = reminders.claimed,
		changed = function(userId: number)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				show(player)
			end
		end,
	})
	local function join(player: Player)
		-- A new character (respawn) gets its title back.
		player.CharacterAdded:Connect(function(character)
			local rec = self:record(player.UserId)
			local t = rec and Shared.titleOf(rec)
			if t then
				task.spawn(title, character, Shared.TITLES[t])
			end
		end)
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
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		self:forget(player.UserId)
	end)
	return self
end

return Login
