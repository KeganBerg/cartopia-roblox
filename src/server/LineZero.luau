--!strict
-- The Citywide Mystery on the server (rules, calendar and prizes in shared/LineZero; the case
-- board, the maps and the carriage's tags are client/LineZero, the cards client/Popups/LineZero).
--
-- Each player's record is kept in the "LineZero_v1" DataStore under "u_<user id>": the random seed
-- their puzzles come from (made here on their first visit and never sent), the maps they've read
-- and the clues they've solved. Every answer is checked here, where the player stands included. A
-- solved clue is written down with UpdateAsync BEFORE it's paid, so two servers can't pay it twice;
-- if the pay then fails it's taken back, so they can solve it again. What their screen may know
-- reaches it in their "LineZero" attribute (JSON, LineZero.view).
--
-- How many players in the whole game have solved each clue is counted under "solves_<clue>" and
-- read every couple of minutes into workspace attribute "LineZeroSolves" ("12,3").
-- Without DataStores (tests, the emulator) it all lives in memory.
--
-- "LineZero" RemoteEvent, from the player: "look" station, "word" {stations}, "hatch" {digits},
-- "seen" clue. To them: "read" station; "solved" clue; "no" what, why, seconds.

local roblox: any = (getfenv(1) :: any).game
local Shared = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LineZero"))
		else (require :: any)("../shared/LineZero")
) :: any

local Server = {}
Server.__index = Server

Server.STORE = "LineZero_v1"
Server.REMOTE = "LineZero"
Server.GAP = 0.25 -- seconds between two asks by one player
-- How far from each place an answer still counts (its prompt's reach, and some to spare).
Server.NEAR = { map = 34, board = 34, hatch = 18 }

export type Mods = {
	now: () -> number,
	seed: () -> number, -- a new player's seed (1 to 2^31 - 2)
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so a clue can be paid)
	pay: (userId: number, k: number) -> boolean,
	-- Solved clue k: its Explorer's Book page, the game's count.
	solved: ((userId: number, k: number) -> ())?,
	changed: ((userId: number) -> ())?,
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
		jam: { [number]: { [number]: number } },
		busy: { [number]: boolean },
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, last = {}, jam = {}, busy = {} }, Server)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- Changes the stored record: fn(rec) edits it in place and returns whether to keep the change.
-- Returns whether it was kept.
local function change(self: Server, userId: number, fn: (rec: any) -> boolean): boolean
	local kept, seen = false, nil :: any
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local rec = Shared.clean(old)
		kept = fn(rec)
		seen = rec
		return if kept then rec else nil
	end)
	if not ok or not seen then
		return false
	end
	self.recs[userId] = seen
	return kept
end

-- Reads the player's record (once per visit), making their seed the first time. Returns false if
-- the store failed.
function Server.load(self: Server, userId: number): boolean
	if self.recs[userId] then
		return true
	end
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	local rec = Shared.clean(raw)
	if rec.seed == 0 then
		local seed = self.mods.seed()
		change(self, userId, function(r: any): boolean
			if r.seed ~= 0 then
				return false -- (another server got there first)
			end
			r.seed = seed
			return true
		end)
		return self.recs[userId] ~= nil and self.recs[userId].seed ~= 0
	end
	self.recs[userId] = rec
	return true
end

function Server.record(self: Server, userId: number): any
	return self.recs[userId]
end

function Server.forget(self: Server, userId: number)
	self.recs[userId] = nil
	self.last[userId] = nil
	self.jam[userId] = nil
	self.busy[userId] = nil
end

function Server.view(self: Server, userId: number): any
	local rec = self.recs[userId]
	return if rec then Shared.view(rec, self.mods.now()) else nil
end

local function changed(self: Server, userId: number)
	if self.mods.changed then
		self.mods.changed(userId)
	end
end

local function near(p: { x: number, y: number, z: number }, spot: any, reach: number): boolean
	return (p.x - spot.x) ^ 2 + (p.y - spot.y) ^ 2 + (p.z - spot.z) ^ 2 <= reach * reach
end

export type At = { x: number, y: number, z: number }

-- The player reads station k's map. Returns whether it's new to them, or nil and why.
function Server.look(self: Server, userId: number, k: any, at: At): (boolean?, string?)
	if type(k) ~= "number" or k ~= math.floor(k) or k < 1 or k > Shared.STATIONS then
		return nil, "bad"
	end
	if Shared.live(self.mods.now()) < 1 then
		return nil, "early"
	end
	if not near(at, Shared.places().maps[k], Server.NEAR.map) then
		return nil, "far"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	if self.recs[userId].read[k] then
		return false, nil
	end
	local kept = change(self, userId, function(rec: any): boolean
		local new = not rec.read[k]
		rec.read[k] = true
		return new
	end)
	changed(self, userId)
	if not kept and not self.recs[userId].read[k] then
		return nil, "busy"
	end
	return kept, nil
end

-- Marks clue k solved, then pays it.
local function solve(self: Server, userId: number, k: number): (boolean, string?)
	if self.busy[userId] then
		return false, "busy"
	end
	if not self.mods.ready(userId) then
		return false, "town"
	end
	self.busy[userId] = true
	local now = self.mods.now()
	local kept = change(self, userId, function(rec: any): boolean
		if rec.solved[k] > 0 then
			return false
		end
		rec.solved[k] = now
		return true
	end)
	local why: string? = nil
	if not kept then
		why = if self.recs[userId].solved[k] > 0 then "done" else "busy"
	elseif not self.mods.pay(userId, k) then
		-- (Not paid: taken back, so they can solve it again.)
		change(self, userId, function(rec: any): boolean
			rec.solved[k] = 0
			return true
		end)
		why = "town"
	end
	self.busy[userId] = nil
	changed(self, userId)
	if why then
		return false, why
	end
	if self.mods.solved then
		self.mods.solved(userId, k)
	end
	return true, nil
end

-- An answer to clue k's puzzle: right(rec) is asked once everything else is in order. Returns true,
-- or false, why, and for a wrong one (or one too soon after it) the seconds to wait.
local function answer(self: Server, userId: number, k: number, spot: any, reach: number, at: At, right: (rec: any) -> boolean): (boolean, string?, number?)
	local now = self.mods.now()
	if Shared.live(now) < k then
		return false, "early", nil
	end
	if not near(at, spot, reach) then
		return false, "far", nil
	end
	if not self:load(userId) then
		return false, "busy", nil
	end
	local rec = self.recs[userId]
	if rec.solved[k] > 0 then
		return false, "done", nil
	end
	local jams = self.jam[userId] or {}
	self.jam[userId] = jams
	if jams[k] and now < jams[k] then
		return false, "jam", jams[k] - now
	end
	if not right(rec) then
		jams[k] = now + Shared.JAM[k]
		return false, "wrong", Shared.JAM[k]
	end
	local ok, why = solve(self, userId, k)
	return ok, why, nil
end

-- Clue 1: the seven stations, in order, at the case board.
function Server.word(self: Server, userId: number, picked: any, at: At): (boolean, string?, number?)
	return answer(self, userId, 1, Shared.places().board, Server.NEAR.board, at, function(rec: any): boolean
		if not Shared.spells(rec.seed, picked) then
			return false
		end
		-- (They can only have a letter from a map they've read.)
		for _, st in picked do
			if not rec.read[st] then
				return false
			end
		end
		return true
	end)
end

-- Clue 2: the carriage hatch's four dials.
function Server.hatch(self: Server, userId: number, digits: any, at: At): (boolean, string?, number?)
	return answer(self, userId, 2, Shared.places().hatch, Server.NEAR.hatch, at, function(rec: any): boolean
		return Shared.opensHatch(rec.seed, digits)
	end)
end

-- They've had clue k's NEW CLUE card.
function Server.seen(self: Server, userId: number, k: any): boolean
	if type(k) ~= "number" or k ~= math.floor(k) or k < 1 or k > Shared.live(self.mods.now()) then
		return false
	end
	if not self:load(userId) or self.recs[userId].seen >= k then
		return false
	end
	local kept = change(self, userId, function(rec: any): boolean
		if rec.seen >= k then
			return false
		end
		rec.seen = k
		return true
	end)
	changed(self, userId)
	return kept
end

-- Whether the player may ask again yet.
function Server.asks(self: Server, userId: number, clock: number): boolean
	if self.last[userId] and clock - self.last[userId] < Server.GAP then
		return false
	end
	self.last[userId] = clock
	return true
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

function Server.roblox(mods: { ready: (userId: number) -> boolean, pay: (userId: number, coins: number, gems: number) -> boolean, page: (userId: number, key: string) -> () }): Server
	local Players = game:GetService("Players")
	local DataStoreService = game:GetService("DataStoreService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local HttpService = game:GetService("HttpService")
	local RunService = game:GetService("RunService")
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Server.STORE)
	end)
	local memory: { [string]: any } = {}
	local remote = Instance.new("RemoteEvent")
	remote.Name = Server.REMOTE
	remote.Parent = ReplicatedStorage
	local rng = Random.new()
	local studio = RunService:IsStudio()
	-- (Studio tests move the calendar with workspace attribute "LineZeroShift", in seconds; the
	-- live game never looks at it here.)
	local function now(): number
		local shift = if studio then workspace:GetAttribute("LineZeroShift") else nil
		return os.time() + (if type(shift) == "number" then shift else 0)
	end
	local self: Server
	local function show(player: Player)
		local v = self:view(player.UserId)
		if v then
			player:SetAttribute("LineZero", HttpService:JSONEncode(v))
		end
	end
	-- The whole game's solves, by clue.
	local solves: { number } = table.create(#Shared.CLUES, 0)
	local function showSolves()
		workspace:SetAttribute("LineZeroSolves", table.concat(solves, ","))
	end
	self = Server.new({
		now = now,
		seed = function(): number
			return rng:NextInteger(1, 2147483646)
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
		pay = function(userId: number, _k: number): boolean
			return mods.pay(userId, Shared.PAY.coins, Shared.PAY.gems)
		end,
		solved = function(userId: number, k: number)
			mods.page(userId, Shared.CLUES[k].flag)
			solves[k] += 1
			showSolves()
			if store then
				task.spawn(pcall, function()
					store:IncrementAsync(`solves_{k}`, 1)
				end)
			end
		end,
		changed = function(userId: number)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				show(player)
			end
		end,
	})

	local function where(player: Player): At?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		return if root then { x = root.Position.X, y = root.Position.Y, z = root.Position.Z } else nil
	end
	remote.OnServerEvent:Connect(function(player: Player, op: any, what: any)
		local id = player.UserId
		if op == "seen" then
			self:seen(id, what)
			return
		end
		local at = where(player)
		if not at or not self:asks(id, os.clock()) then
			return
		end
		if op == "look" then
			local new, why = self:look(id, what, at)
			if new ~= nil then
				remote:FireClient(player, "read", what)
			else
				remote:FireClient(player, "no", "look", why)
			end
		elseif op == "word" or op == "hatch" then
			local k = if op == "word" then 1 else 2
			local ok, why, wait
			if k == 1 then
				ok, why, wait = self:word(id, what, at)
			else
				ok, why, wait = self:hatch(id, what, at)
			end
			if ok then
				remote:FireClient(player, "solved", k)
			else
				remote:FireClient(player, "no", op, why, wait)
			end
		end
	end)

	local function join(player: Player)
		task.spawn(function()
			for _ = 1, 4 do
				if self:load(player.UserId) then
					break
				end
				task.wait(5)
			end
			if not player.Parent then
				return
			end
			show(player)
			-- Pages of the Explorer's Book for clues solved before (once the book has loaded).
			for _ = 1, 4 do
				task.wait(20)
				local rec = self:record(player.UserId)
				if not player.Parent or not rec then
					return
				end
				for k, at in rec.solved do
					if at > 0 then
						mods.page(player.UserId, Shared.CLUES[k].flag)
					end
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		self:forget(player.UserId)
	end)

	-- Monday midnight UTC: everyone in the game gets the new clue there and then.
	task.spawn(function()
		local was = Shared.live(now())
		while true do
			task.wait(2)
			local live = Shared.live(now())
			if live ~= was then
				was = live
				for _, p in Players:GetPlayers() do
					show(p)
				end
			end
		end
	end)
	-- The game's counts, every two minutes.
	showSolves()
	task.spawn(function()
		while store do
			for k = 1, Shared.live(now()) do
				local ok, n = pcall(function()
					return store:GetAsync(`solves_{k}`)
				end)
				if ok and type(n) == "number" then
					solves[k] = math.max(solves[k], n)
				end
			end
			showSolves()
			task.wait(120)
		end
	end)
	return self
end

return Server
