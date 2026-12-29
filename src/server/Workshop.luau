--!strict
-- Sparkplug Customs on the server (rules and Kegan's prices in shared/Workshop; client/Workshop is
-- the builder). Everything that costs is decided here, never on a screen.
--
-- Each player's record lives in the "Workshop_v1" DataStore: their shelf (every part bought, free
-- to fit again), build slots, the bodies they've built, and each build (by its number), which is
-- what a custom car is. The car itself sits in their garage like any other ({ model = "cw:<n>" }),
-- so upgrades, paint, mods and racing work on it as on any car. Car numbers come from one counter
-- for every server ("WorkshopSerial_v1"), so no two builds share one.
--
-- Remote (ReplicatedStorage.Cartopia.Workshop, a RemoteFunction):
--   ("view")                       -> { shelf, slots, built, cars = { { uid, model, build } }, level }
--   ("build", build, uid?)         a new build (uid nil: needs a free slot) or a refit of the car
--                                  uid; pays for parts not on the shelf (and a rename) -> { model, uid, spent }
--   ("scrap", uid)                 takes a build apart (its parts stay on the shelf) -> true
--   ("slot")                       opens the next build slot (coins, then gems) -> slots
-- Every reply is { ok, data, why }. why: "busy", "slow down", "far", "level", "slots", "name",
-- "filter", "coins", "gems", "none", "build", and NameWait's "name wait <seconds>".

local env = (getfenv(1) :: any)
local W = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Workshop"))
	else (require :: any)("../shared/Workshop")) :: any
local NameWait = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("NameWait"))
	else (require :: any)("../shared/NameWait")) :: any
local Guard = (if env.game then (require :: any)((script :: any).Parent.Guard) else (require :: any)("./Guard")) :: any

local Server = {}
Server.__index = Server

Server.GAP = 0.4 -- seconds between paid requests

export type Mods = {
	now: () -> number,
	read: (key: string) -> any, -- false: the store failed
	update: (key: string, fn: (any) -> any) -> boolean,
	serial: () -> number?, -- the next car number, or nil (try again)
	ready: (userId: number) -> boolean,
	level: (userId: number) -> number,
	spend: (userId: number, coins: number, what: string) -> boolean,
	spendGems: (userId: number, gems: number, what: string) -> boolean,
	refund: (userId: number, coins: number, gems: number) -> (),
	-- The garage: a new car (its uid), a car taken out, the player's custom cars.
	-- (Each custom car carries its build, so it's drawn the moment the town opens: CustomCars.fromSave.)
	addCar: (userId: number, model: string, color: string, build: any) -> string?,
	setBuild: (userId: number, uid: string, build: any) -> boolean,
	dropCar: (userId: number, uid: string) -> boolean,
	cars: (userId: number) -> { any },
	near: (userId: number) -> boolean, -- at Sparkplug Customs
	filter: ((userId: number, text: string) -> string?)?,
	share: (build: any) -> (), -- registered as its own car, for every screen
	changed: ((userId: number) -> ())?,
}

function Server.new(mods: Mods)
	return setmetatable({ mods = mods, recs = {} :: { [number]: any }, last = {} :: { [number]: number }, typed = Guard.typed() }, Server)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- A record as the store holds it: the cleaned record plus its builds by number.
local function decode(raw: any): any
	local r = W.cleanRecord(raw)
	r.cars = {}
	if type(raw) == "table" and type(raw.cars) == "table" then
		for k, b in raw.cars do
			local c = W.clean(b)
			if c and c.serial > 0 and tostring(c.serial) == tostring(k) then
				r.cars[tostring(c.serial)] = c
			end
		end
	end
	return r
end

-- Loads a player's record (once) and shares their builds. false: the store failed.
function Server.load(self: any, userId: number): boolean
	if self.recs[userId] then
		return true
	end
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	local r = decode(raw)
	self.recs[userId] = r
	for _, b in r.cars do
		self.mods.share(b)
	end
	return true
end

function Server.forget(self: any, userId: number)
	self.recs[userId] = nil
	self.last[userId] = nil
end

local function tooSoon(self: any, userId: number): boolean
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Server.GAP then
		return true
	end
	self.last[userId] = t
	return false
end

-- Saves a change: fn edits the stored record (false: no change). The server's copy follows.
local function change(self: any, userId: number, fn: (r: any) -> boolean): boolean
	local got: any = nil
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local r = decode(old)
		if not fn(r) then
			return nil
		end
		got = r
		return r
	end)
	if ok and got then
		self.recs[userId] = got
		return true
	end
	return false
end

-- The player's custom cars in their garage, each with its build.
function Server.mine(self: any, userId: number): { any }
	local r = self.recs[userId]
	local out = {}
	for _, c in self.mods.cars(userId) do
		local serial = tonumber(string.match(tostring(c.model), "^cw:(%d+)$"))
		-- (The car's own copy of its build, else the record's.)
		local b = serial and (W.clean(c.build) or (r and r.cars[tostring(serial)]))
		if b and b.serial == serial then
			table.insert(out, { uid = c.uid, model = c.model, build = b, mods = if type(c.mods) == "table" then c.mods else nil })
		end
	end
	table.sort(out, function(a, b)
		return a.build.serial < b.build.serial
	end)
	return out
end

function Server.view(self: any, userId: number): any?
	if not self:load(userId) then
		return nil
	end
	local r = self.recs[userId]
	return { shelf = r.shelf, slots = r.slots, built = r.built, cars = self:mine(userId), level = self.mods.level(userId) }
end

-- A new build (uid nil) or a refit of one. Returns { model, uid, spent } or nil and why.
function Server.build(self: any, userId: number, raw: any, uid: any): (any?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	if not self.mods.ready(userId) or not self:load(userId) then
		return nil, "busy"
	end
	if not self.mods.near(userId) then
		return nil, "far"
	end
	local b = W.clean(raw)
	if not b then
		return nil, "build"
	end
	local level = self.mods.level(userId)
	if W.reach(b, level) then
		return nil, "level"
	end
	local r = self.recs[userId]
	local mine = self:mine(userId)
	local old: any = nil
	if uid ~= nil then
		for _, c in mine do
			if c.uid == uid then
				old = c
			end
		end
		if not old then
			return nil, "none"
		end
	elseif #mine >= r.slots then
		return nil, "slots"
	end
	-- A spoiler fitted in the garage and a ducktail, light bar or wing on the back don't go together.
	if old and b.back ~= "clean" and W.spoilered(old.mods) then
		return nil, "spoiler"
	end
	-- (Nor a hood mod and a new hood: the mod covers it.)
	if old and W.hoodOf(b) ~= W.hoodOf(old.build) and W.hooded(old.mods) then
		return nil, "hood"
	end
	-- The name: typed for a new build, kept on a refit unless changed (a rename costs).
	local name = W.cleanName(b.name)
	local renamed = old == nil or name ~= old.build.name
	if not name then
		return nil, "name"
	end
	if renamed and self.mods.filter then
		-- One new name a minute (Guard.typed).
		local left = self.typed.take(userId, "car", name, self.mods.now())
		if left > 0 then
			return nil, NameWait.why(left)
		end
		local f = self.mods.filter(userId, name)
		-- (Roblox blanks out what it won't allow with #: that won't do on a car's name.)
		if not f or string.find(f, "#") then
			return nil, "filter"
		end
		name = f
	end
	b.name = name
	-- (On a refit, the parts already on the car are free as well as the shelf's.)
	local shelf = table.clone(r.shelf)
	if old then
		for _, k in W.parts(old.build) do
			shelf[k] = true
		end
	end
	local cost = W.cost(b, shelf) + (if old and renamed then W.RENAME else 0)
	-- A new build's number first (nothing paid if there's none to be had).
	local serial = if old then old.build.serial else self.mods.serial()
	if not serial then
		return nil, "busy"
	end
	b.serial = serial
	if old then
		b.color = old.build.color or b.color
	end
	if cost > 0 and not self.mods.spend(userId, cost, "New parts") then
		return nil, "coins"
	end
	local saved = change(self, userId, function(rec: any): boolean
		for _, k in W.parts(b) do
			if not W.free(k) then
				rec.shelf[k] = true
			end
		end
		rec.built[b.body] = true
		rec.cars[tostring(serial)] = b
		return true
	end)
	if not saved then
		if cost > 0 then
			self.mods.refund(userId, cost, 0)
		end
		return nil, "busy"
	end
	local model = W.model(serial)
	-- Shared before it's in the garage, so every screen knows the car when it arrives.
	self.mods.share(b)
	local carUid: string? = nil
	if old then
		carUid = if self.mods.setBuild(userId, old.uid, b) then old.uid else nil
	else
		carUid = self.mods.addCar(userId, model, b.color or W.COLORS[1], b)
	end
	if not carUid then
		-- (The garage wouldn't take it: the build stays on the record and comes back on "view".)
		return nil, "busy"
	end
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return { model = model, uid = carUid, spent = cost }, nil
end

-- Takes a build apart: its car leaves the garage, its parts stay on the shelf.
function Server.scrap(self: any, userId: number, uid: any): (boolean?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	if not self.mods.ready(userId) or not self:load(userId) then
		return nil, "busy"
	end
	local found: any = nil
	for _, c in self:mine(userId) do
		if c.uid == uid then
			found = c
		end
	end
	if not found then
		return nil, "none"
	end
	if not self.mods.dropCar(userId, found.uid) then
		return nil, "busy"
	end
	change(self, userId, function(rec: any): boolean
		rec.cars[tostring(found.build.serial)] = nil
		return true
	end)
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return true, nil
end

-- Opens the next build slot. Returns the slots now open.
function Server.slot(self: any, userId: number): (number?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	if not self.mods.ready(userId) or not self:load(userId) then
		return nil, "busy"
	end
	local r = self.recs[userId]
	local price = W.nextSlot(r.slots)
	if not price then
		return nil, "slots"
	end
	if price.coins and not self.mods.spend(userId, price.coins, "Build slot") then
		return nil, "coins"
	end
	if price.gems and not self.mods.spendGems(userId, price.gems, "Build slot") then
		return nil, "gems"
	end
	local want = r.slots + 1
	local ok = change(self, userId, function(rec: any): boolean
		if rec.slots >= want then
			return false
		end
		rec.slots = want
		return true
	end)
	if not ok then
		self.mods.refund(userId, price.coins or 0, price.gems or 0)
		return nil, "busy"
	end
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return want, nil
end

-- Roblox wiring: the stores, the remote and the shared car list.
function Server.roblox(remotes: Instance, mods: any): any
	local DataStoreService = (require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore")) :: any)
	local TextService = game:GetService("TextService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local CustomCars = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomCars")) :: any
	local folder = ReplicatedStorage:FindFirstChild(CustomCars.FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = CustomCars.FOLDER
		folder.Parent = ReplicatedStorage
	end
	local store: any, serials: any = nil, nil
	pcall(function()
		store = DataStoreService:GetDataStore(W.STORE)
		serials = DataStoreService:GetDataStore(W.SERIALS)
	end)
	local memory: { [string]: any } = {}
	local memSerial = 0
	local remote = Instance.new("RemoteFunction")
	remote.Name = W.REMOTE
	remote.Parent = remotes
	local self: any
	self = Server.new({
		now = os.clock,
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
		serial = function(): number?
			if not serials then
				memSerial += 1
				return memSerial
			end
			local got: number? = nil
			local ok = pcall(function()
				serials:UpdateAsync("next", function(old: any): any
					local n = math.max(1, math.floor(tonumber(old) or 1))
					got = n
					return n + 1
				end)
			end)
			return if ok then got else nil
		end,
		ready = mods.ready,
		level = mods.level,
		spend = mods.spend,
		spendGems = mods.spendGems,
		refund = mods.refund,
		addCar = mods.addCar,
		setBuild = mods.setBuild,
		dropCar = mods.dropCar,
		cars = mods.cars,
		near = mods.near,
		changed = mods.changed,
		filter = function(userId: number, text: string): string?
			local ok, out = pcall(function()
				local r = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
				return r:GetNonChatStringForBroadcastAsync()
			end)
			return if ok and type(out) == "string" then out else nil
		end,
		share = function(b: any)
			CustomCars.share(b)
		end,
	})
	remote.OnServerInvoke = function(p: Player, op: any, a: any, b: any): any
		local id = p.UserId
		local result: any, why: string? = nil, nil
		if op == "view" then
			result = self:view(id)
			why = if result == nil then "busy" else nil
		elseif op == "build" then
			result, why = self:build(id, a, b)
		elseif op == "scrap" then
			result, why = self:scrap(id, a)
		elseif op == "slot" then
			result, why = self:slot(id)
		end
		return { ok = result ~= nil, data = result, why = why }
	end
	-- Each player's builds come into play as their town opens (so their cars draw for everyone).
	local function join(p: Player)
		task.spawn(function()
			for _ = 1, 120 do
				if not p.Parent then
					return
				end
				if mods.ready(p.UserId) then
					self:load(p.UserId)
					return
				end
				task.wait(1)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		self:forget(p.UserId)
	end)
	return self
end

return Server
