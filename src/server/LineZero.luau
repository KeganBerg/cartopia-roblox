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
-- "call" phone, "tune" {keys}, "track" {board, {levers}}, "seen" clue. To them: "read" station;
-- "call" {n, notes, secs}; "track" board; "solved" clue; "bonus"; "no" what, why, seconds.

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
Server.NEAR = { map = 34, board = 34, hatch = 18, phone = 24, levers = 18 }
Server.LATE = 3 -- a phone answered this many seconds after its last ring still counts (the way here)

export type Mods = {
	now: () -> number,
	seed: () -> number, -- a new player's seed (1 to 2^31 - 2)
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so a clue can be paid)
	pay: (userId: number, k: number) -> boolean,
	night: () -> boolean, -- after dark in the game (the phones ring)
	-- Solved clue k: its Explorer's Book page, the game's count.
	solved: ((userId: number, k: number) -> ())?,
	title: ((userId: number, title: string) -> boolean)?, -- gives a title (once; true if they have it)
	potion: ((userId: number, id: string) -> boolean)?,
	changed: ((userId: number) -> ())?,
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
		jam: { [number]: { [number]: number } },
		busy: { [number]: boolean },
		calls: { [number]: { n: number, till: number } }, -- the phone they last answered, and how long the next rings
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, last = {}, jam = {}, busy = {}, calls = {} }, Server)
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
	self.calls[userId] = nil
end

function Server.view(self: Server, userId: number): any
	local rec = self.recs[userId]
	return if rec then Shared.view(rec, self.mods.now()) else nil
end

-- Whether Station 13 is open yet; and the seed of a player with all four clues solved, or nil.
function Server.opened(self: Server): boolean
	return Shared.opened(self.mods.now())
end
function Server.whole(self: Server, userId: number): number?
	local rec = self.recs[userId]
	return if rec and rec.seed > 0 and Shared.solvedCount(rec) == #Shared.CLUES then rec.seed else nil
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

-- "First Passenger", for all four solved before Station 13 opened: theirs already or given now.
function Server.first(self: Server, userId: number): boolean
	local rec = self.recs[userId]
	return rec ~= nil and Shared.early(rec, true) and self.mods.title ~= nil and self.mods.title(userId, Shared.FIRST_TITLE)
end

-- The full power meter's potion, once, for anyone who'd solved a clue by the opening. Written down
-- first, and taken back if it couldn't be given. Returns whether it was given now.
function Server.bonus(self: Server, userId: number): boolean
	local rec = self.recs[userId]
	local give = self.mods.potion
	if not rec or not give or rec.bonus or not self:opened() or not Shared.early(rec, false) then
		return false
	end
	if not change(self, userId, function(r: any): boolean
		local new = not r.bonus
		r.bonus = true
		return new
	end) then
		return false
	end
	if give(userId, Shared.POWER.potion) then
		return true
	end
	change(self, userId, function(r: any): boolean
		r.bonus = false
		return true
	end)
	return false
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

export type Call = { n: number, notes: { number }, secs: number? } -- secs: how long the next one rings

-- Clue 3: the player answers phone n. The first only rings after dark; each of the others for a
-- while after the one before it. Returns what it plays, or nil and why.
function Server.call(self: Server, userId: number, n: any, at: At): (Call?, string?)
	if type(n) ~= "number" or n ~= math.floor(n) or n < 1 or n > #Shared.PHONES then
		return nil, "bad"
	end
	local now = self.mods.now()
	if Shared.live(now) < 3 then
		return nil, "early"
	end
	if not near(at, Shared.places().phones[n], Server.NEAR.phone) then
		return nil, "far"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	local rec = self.recs[userId]
	if rec.solved[3] > 0 or rec.heard then
		return nil, "done"
	end
	if n == 1 then
		if not self.mods.night() then
			return nil, "day"
		end
	else
		local c = self.calls[userId]
		if not c or c.n ~= n - 1 then
			return nil, "quiet"
		end
		if now > c.till + Server.LATE then
			self.calls[userId] = nil
			return nil, "late"
		end
	end
	local tune = Shared.tune(rec.seed)
	local notes = {}
	for i = 1, Shared.NOTES do
		notes[i] = tune[(n - 1) * Shared.NOTES + i]
	end
	if n < #Shared.PHONES then
		local secs = Shared.ringFor(n + 1)
		self.calls[userId] = { n = n, till = now + secs }
		return { n = n, notes = notes, secs = secs }, nil
	end
	-- (The fifth: written down, so they can play it back whenever they like.)
	change(self, userId, function(r: any): boolean
		r.heard = true
		return true
	end)
	if not self.recs[userId].heard then
		return nil, "busy"
	end
	self.calls[userId] = nil
	changed(self, userId)
	return { n = n, notes = notes }, nil
end

-- Clue 3: the whole tune, played back on the last phone.
function Server.tune(self: Server, userId: number, keys: any, at: At): (boolean, string?, number?)
	return answer(self, userId, 3, Shared.places().phones[#Shared.PHONES], Server.NEAR.phone, at, function(rec: any): boolean
		return rec.heard and Shared.playsTune(rec.seed, keys)
	end)
end

-- Clue 4: the light sent over board n with these levers pulled. The third board solves it; for the
-- others it returns true and "next".
function Server.track(self: Server, userId: number, n: any, pulled: any, at: At): (boolean, string?, number?)
	if type(n) ~= "number" or type(pulled) ~= "table" then
		return false, "bad", nil
	end
	local moved = false
	local ok, why, wait = answer(self, userId, 4, Shared.places().levers, Server.NEAR.levers, at, function(rec: any): boolean
		if n ~= rec.boards + 1 then
			return false
		end
		local _, home = Shared.run(Shared.track(rec.seed, n), pulled)
		moved = home and n < #Shared.BOARDS
		return home and not moved
	end)
	if not moved then
		return ok, why, wait
	end
	-- (Home on one of the first two: no solve yet, and no wait either.)
	self.jam[userId][4] = nil
	local kept = change(self, userId, function(r: any): boolean
		if r.boards ~= n - 1 then
			return false
		end
		r.boards = n
		return true
	end)
	changed(self, userId)
	if not kept then
		return false, "busy", nil
	end
	return true, "next", nil
end

-- They've had clue k's NEW CLUE card.
function Server.seen(self: Server, userId: number, k: any): boolean
	if type(k) ~= "number" or k ~= math.floor(k) or k < 1 or k > Shared.live(self.mods.now()) + (if self:opened() then 1 else 0) then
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

function Server.roblox(mods: { ready: (userId: number) -> boolean, pay: (userId: number, coins: number, gems: number) -> boolean, page: (userId: number, key: string) -> (), title: (userId: number, title: string) -> boolean, potion: (userId: number, id: string) -> boolean }): Server
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore")) :: any)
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
	local clock = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("clock")) :: any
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
	-- The city's power: how many solves so far, how many fill it (0 until it's set), and whether it
	-- was full when Station 13 opened. ("LineZeroPower", "212,400,0")
	local target, full = 0, false
	local function showPower()
		local n = 0
		for _, k in solves do
			n += k
		end
		workspace:SetAttribute("LineZeroPower", `{n},{target},{if full then 1 else 0}`)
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
		title = mods.title,
		potion = mods.potion,
		night = function(): boolean
			-- (Studio tests hold it at night or day with workspace attribute "LineZeroNight".)
			local held = if studio then workspace:GetAttribute("LineZeroNight") else nil
			if type(held) == "boolean" then
				return held
			end
			return clock.isNight(DateTime.now().UnixTimestampMillis)
		end,
		pay = function(userId: number, _k: number): boolean
			return mods.pay(userId, Shared.PAY.coins, Shared.PAY.gems)
		end,
		solved = function(userId: number, k: number)
			mods.page(userId, Shared.CLUES[k].flag)
			solves[k] += 1
			showSolves()
			showPower()
			self:first(userId)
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
		elseif op == "call" then
			local call, why = self:call(id, what, at)
			if call then
				remote:FireClient(player, "call", call)
			else
				remote:FireClient(player, "no", "call", why)
			end
		elseif op == "word" or op == "hatch" or op == "tune" or op == "track" then
			local k, ok, why, wait
			if op == "word" then
				k = 1
				ok, why, wait = self:word(id, what, at)
			elseif op == "hatch" then
				k = 2
				ok, why, wait = self:hatch(id, what, at)
			elseif op == "tune" then
				k = 3
				ok, why, wait = self:tune(id, what, at)
			else
				k = 4
				local t: any = if type(what) == "table" then what else {}
				ok, why, wait = self:track(id, t[1], t[2], at)
			end
			if ok and why == "next" then
				remote:FireClient(player, "track", (what :: any)[1])
			elseif ok then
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
				self:first(player.UserId)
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
		-- (And Station 13 opening counts as one more.)
		local function count(): number
			return Shared.live(now()) + (if Shared.opened(now()) then 1 else 0)
		end
		local was = count()
		while true do
			task.wait(2)
			local live = count()
			if live ~= was then
				was = live
				for _, p in Players:GetPlayers() do
					show(p)
				end
			end
		end
	end)
	-- What's kept of the power meter: its target, set by whichever server gets there first, and that it
	-- was full before the opening.
	local function power()
		local t = now()
		if t < Shared.POWER.from then
			return
		end
		if target == 0 then
			local ask = Shared.powerTarget(solves[1])
			local ok, v = pcall(function()
				return store:UpdateAsync("power_target", function(old: any): any
					return if type(old) == "number" and old > 0 then old else ask
				end)
			end)
			if ok and type(v) == "number" then
				target = v
			end
		end
		if target > 0 and not full then
			local n = 0
			for _, k in solves do
				n += k
			end
			if n >= target and t < Shared.OPENING then
				full = pcall(function()
					store:SetAsync("power_full", true)
				end)
			elseif t >= Shared.OPENING then
				local ok, v = pcall(function()
					return store:GetAsync("power_full")
				end)
				full = ok and v == true
			end
		end
	end
	-- And the potion it gives, once the station's open.
	task.spawn(function()
		while true do
			task.wait(6)
			if full and self:opened() then
				for _, p in Players:GetPlayers() do
					if mods.ready(p.UserId) and self:bonus(p.UserId) then
						remote:FireClient(p, "bonus")
					end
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
			power()
			showPower()
			task.wait(120)
		end
	end)
	-- (server/StationThirteen asks it who's solved everything.)
	;(Server :: any).main = self
	return self
end

return Server
