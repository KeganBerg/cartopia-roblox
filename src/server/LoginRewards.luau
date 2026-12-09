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
	changed: ((userId: number) -> ())?,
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

-- Claims today's gift: returns { step, run, gift }, or nil and why ("slow down", "busy",
-- "claimed", "town not loaded").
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
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local rec = Shared.clean(old)
		seen = rec
		local step, run = Shared.nextOf(rec, today)
		if step == nil then
			got = nil
			return nil
		end
		got = { day = today, step = step, run = run, total = rec.total + 1 }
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
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return { step = got.step, run = got.run, gift = gift }, nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

function Login.roblox(pay: (userId: number, gift: any, step: number, day: number) -> boolean, ready: (userId: number) -> boolean): Login
	local Players = game:GetService("Players")
	local DataStoreService = game:GetService("DataStoreService")
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Login.STORE)
	end)
	local memory: { [string]: any } = {}
	local self: Login
	local function show(player: Player)
		local rec = self:record(player.UserId)
		if rec then
			player:SetAttribute("Login", Shared.encode(rec))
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
		changed = function(userId: number)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				show(player)
			end
		end,
	})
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
