--!strict
-- Canary Deep on the server (shared/Mine has the rules, client/Mine draws and rides it). It checks a
-- player really is where something ends, that it took them as long as it takes, and that their answers
-- are their own puzzle's, and saves each step with their side quests ("mine.*") at once.
--
--   Mine  RemoteEvent  client -> server: ("push", "") the boards broken | ("bird", "") the canary wound |
--                      ("ride", "violet") setting off along a gallery | ("vein", "v1") | ("page", "violet") |
--                      ("done", "violet") out at its far end | ("deep", "") the Deep Line begun |
--                      ("fork", "3|1") fork 3 by track 1 | ("lift", "4") beam 4 off the car |
--                      ("climb", "") off in the car | ("out", "") through the air shaft |
--                      ("leave", "") back to the Lamp Room | ("seat", "1" or "") on or off the back seat |
--                      ("rush", "") off on a Gem Rush from its board at the quarry (server/GemRush), its back
--                      seat ("seat", "2") | ("gems", "mid|1101|o") a track of one behind them
--                      server -> client: (action, what was asked, result)
--                      and, to a friend in the back seat: ("mate", room, "go|<driver's id>" or "over")
--   MineRide  RemoteEvent  the driver's cart, about ten times a second, passed on to their friend.
--   Player attribute: CanaryDeep (shared/Mine encode); MineSeat while they wait on the back seat.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Mine = shared("Mine")
local Track = shared("MineTrack")
local Rooms = shared("MineRooms")
local Deep = shared("MineDeep")
local Veins = shared("MineVeins")
local Rush = shared("GemRush")
local Gate = shared("MineGate")
local GemRush = (if roblox then require(script.Parent.GemRush) else (require :: any)("./GemRush")) :: any
local Finds = (if roblox then require(script.Parent.Finds) else (require :: any)("./Finds")) :: any

local Server = {}
Server.__index = Server

Server.QUICKEST = 18 -- the least seconds a gallery takes anyone
Server.CLIMB = 45 -- and the ride out
Server.FORK = 1.6 -- between two forks

type Vec = { x: number, y: number, z: number }
export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	pay: (userId: number, coins: number, gems: number) -> boolean,
	giveTitle: (userId: number, title: string) -> boolean,
	grantSkin: (userId: number, skin: string) -> boolean,
	seed: (() -> number)?, -- for the tests
	backend: any?, -- server/Stunts', for Gem Rush's board
	time: (() -> number)?, -- unix seconds
}

function Server.new(opts: Opts)
	return setmetatable({
		opts = opts,
		veins = Finds.new(Veins, opts),
		rush = GemRush.new(opts),
		rides = {} :: { [number]: { room: string, at: number } },
		runs = {} :: { [number]: { at: number, done: string? } }, -- a run from the camp to the air shaft, timed
		deeps = {} :: { [number]: { n: number, seed: number, half: boolean, at: number } },
		piles = {} :: { [number]: { [number]: boolean } },
		climbs = {} :: { [number]: { at: number, seed: number } },
		waiting = {} :: { [number]: boolean }, -- on the back seat in the Lamp Room
		mates = {} :: { [number]: number }, -- a driver's friend
		drivers = {} :: { [number]: number }, -- and the other way round
	}, Server)
end

function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Mine.fromState(sq.state[userId])
end

local function near(room: string, x: number, y: number, z: number, u: number, h: number, v: number, r: number): boolean
	local at: Vec = Mine.at(room, u, h, v)
	return (x - at.x) ^ 2 + (y - at.y) ^ 2 + (z - at.z) ^ 2 < r * r
end
local function atEnd(room: string, g: any, name: string, x: number, y: number, z: number, r: number): boolean
	local e = g.edges[name]
	local u, h, v = Track.at(e, e.len)
	return near(room, x, y, z, u, h + 3, v, r)
end
-- By Gem Rush's board, at the quarry.
local function byBoard(x: number, y: number, z: number): boolean
	local u, v = Mine.intoCamp(x, z)
	return (u - Gate.RUSH.u) ^ 2 + (v - Gate.RUSH.v) ^ 2 < 26 ^ 2 and math.abs(y - Mine.CAMP.y) < 16
end
Server.byBoard = byBoard
local function fresh(self: any): number
	return if self.opts.seed then self.opts.seed() else math.random(1, 1000000)
end

-- What a player asks with their middle at (x, y, z): the answer, nil to ignore it.
function Server.act(self: any, userId: number, action: string, arg: string, x: number, y: number, z: number, now: number?, name: string?): string?
	local t = now or os.clock()
	local s = self:state(userId)
	if not s then
		return nil
	end
	local function mark(key: string, value: number?): boolean
		return self.opts.sideQuests:mark(userId, key, value or 1)
	end
	if action == "push" then
		local u, v = Mine.intoCamp(x, z)
		if s.door or math.abs(u) > 14 or v < 8 or v > 66 or math.abs(y - Mine.CAMP.y) > 16 then
			return nil
		end
		mark(Mine.DOOR_KEY)
		return "open"
	elseif action == "bird" then
		local C = Rooms.LAMP.bench
		if s.bird or not s.door or not near("lamp", x, y, z, C.u, 3, C.v, 20) then
			return nil
		end
		mark(Mine.BIRD_KEY)
		return "open"
	elseif action == "leave" then
		self:stop(userId)
		return nil
	elseif action == "rush" then
		if not s.out or not byBoard(x, y, z) then
			return nil
		end
		local l = self.rush:begin(userId, t)
		self.runs[userId] = nil
		self.rides[userId] = { room = l.gallery, at = t }
		return `go|{l.week}`
	elseif action == "seat" and arg == "2" then
		if not byBoard(x, y, z) then
			return nil
		end
		self.waiting[userId] = true
		return "on"
	end
	local where = Mine.where(x, y, z)
	if not where then
		return nil
	end
	if action == "ride" then
		if not Track.GALLERIES[arg] or not Mine.can(s, arg) then
			return nil
		end
		-- (Timed from Violet Cut on, as long as every room follows the last.)
		local run = self.runs[userId]
		if arg == "violet" then
			self.runs[userId] = { at = t }
		elseif run and run.done ~= Mine.LINE[(table.find(Mine.LINE, arg) :: number) - 1] then
			self.runs[userId] = nil
		end
		self.rides[userId] = { room = arg, at = t }
		return "go"
	elseif action == "vein" then
		local ride, q = self.rides[userId], Veins.byId[arg]
		if not ride or not q or q.area ~= ride.room or s.veins[arg] or (x - q.x) ^ 2 + (y - q.y) ^ 2 + (z - q.z) ^ 2 > 50 ^ 2 then
			return nil
		end
		return self:dig(userId, arg)
	elseif action == "page" then
		local ride = self.rides[userId]
		if not ride or ride.room ~= arg or not atEnd(arg, Track.GALLERIES[arg], "page", x, y, z, 50) then
			return nil
		end
		return if mark(Mine.pageKey(arg)) then "got" else "had"
	elseif action == "done" then
		local ride = self.rides[userId]
		if not ride or ride.room ~= arg or t - ride.at < Server.QUICKEST or not atEnd(arg, Track.GALLERIES[arg], "out", x, y, z, 70) then
			return nil
		end
		self.rides[userId] = nil
		self:passed(userId, arg)
		return if mark(Mine.key(arg)) then "open" else "again"
	elseif action == "gems" then
		local ride = self.rides[userId]
		if not ride or where ~= ride.room then
			return nil
		end
		local g = Track.GALLERIES[ride.room]
		local run = self.rush:take(userId, arg, function(edge: string): number
			local e = g.edges[edge]
			local u, h, v = Track.at(e, e.len)
			local at = Mine.at(ride.room, u, h + 3, v)
			return math.sqrt((x - at.x) ^ 2 + (y - at.y) ^ 2 + (z - at.z) ^ 2)
		end, t)
		if type(run) ~= "table" then
			return if run then "ok" else "lost"
		end
		self.rides[userId] = nil
		return GemRush.say(self.rush:finish(userId, name or "Driver", run))
	elseif action == "deep" then
		if not Mine.can(s, "deep") then
			return nil
		end
		local run = self.runs[userId]
		if run and run.done ~= "black" then
			self.runs[userId] = nil
		end
		-- (On from the lantern, if they'd got that far; a timed run rides all eight.)
		local half = s.half and not s.rooms.deep and not self.runs[userId]
		local d = { n = if half then Mine.HALF + 1 else 1, seed = fresh(self), half = half, at = t }
		self.deeps[userId] = d
		return `go|{d.seed}|{d.n}`
	elseif action == "fork" then
		local d = self.deeps[userId]
		local n, track = string.match(arg, "^([1-8])|([1-3])$")
		if not d or tonumber(n) ~= d.n or where ~= "deep" or t - d.at < Server.FORK then
			return nil
		end
		d.at = t
		if tonumber(track) == Mine.fork(userId, d.seed, d.n).good then
			if d.n >= Mine.FORKS then
				self.deeps[userId] = nil
				self:passed(userId, "deep")
				return if mark(Mine.key("deep")) then "open" else "again"
			end
			d.n += 1
			if d.n == Mine.HALF + 1 then
				d.half = true
				mark(Mine.HALF_KEY)
			end
			return "good"
		end
		d.seed, d.n = fresh(self), if d.half then Mine.HALF + 1 else 1
		return `bad|{d.seed}|{d.n}`
	elseif action == "lift" then
		local i = tonumber(string.match(arg, "^[1-7]$"))
		if not i or not Mine.can(s, "car") or s.rooms.car or not near("car", x, y, z, Deep.CAR.u, 3, Deep.CAR.v, 46) then
			return nil
		end
		local gone = self.piles[userId] or {}
		self.piles[userId] = gone
		if gone[i] then
			return nil
		elseif not Mine.free((Mine.pile(userId)), gone, i) then
			self.piles[userId] = {}
			return "drop"
		end
		gone[i] = true
		for k = 1, #Mine.BEAMS do
			if not gone[k] then
				return "up"
			end
		end
		self.piles[userId] = nil
		mark(Mine.key("car"))
		return "open"
	elseif action == "climb" then
		if not Mine.can(s, "climb") or (where ~= "car" and where ~= "climb") then
			return nil
		end
		local run = self.runs[userId]
		if where == "car" and run then
			if run.done ~= "deep" then
				self.runs[userId] = nil
			else
				run.done = "car"
			end
		end
		local c = { at = t, seed = fresh(self) }
		self.climbs[userId] = c
		return `go|{c.seed}`
	elseif action == "out" then
		local c = self.climbs[userId]
		if not c or t - c.at < Server.CLIMB or not atEnd("climb", Track.CLIMB, "up", x, y, z, 130) then
			return nil
		end
		self.climbs[userId] = nil
		mark(Mine.key("climb"))
		mark(Mine.OUT_KEY)
		local run = self.runs[userId]
		self.runs[userId] = nil
		if run and run.done == "car" then
			local ms = math.floor((t - run.at) * 1000)
			local best = mark(Mine.BEST_KEY, -ms)
			return `{if best then "best" else "open"}|{ms}`
		end
		return "open"
	elseif action == "seat" then
		local C = Rooms.LAMP.cart
		if arg == "" then
			self.waiting[userId] = nil
			return "off"
		elseif where ~= "lamp" or not s.door or not near("lamp", x, y, z, C.u, 3, C.v, 24) then
			return nil
		end
		self.waiting[userId] = true
		return "on"
	end
	return nil
end

-- A vein dug: theirs for good, and paid the first time.
function Server.dig(self: any, userId: number, id: string): string?
	if not self.opts.sideQuests:mark(userId, Mine.veinKey(id), 1) then
		return nil
	end
	self.opts.pay(userId, Mine.VEIN_PAY, 0)
	for _, e in self.veins:settle(userId) do
		if e.op == "prize" then
			return "all"
		end
	end
	return "got"
end
-- A room of a timed run behind them.
function Server.passed(self: any, userId: number, room: string)
	local run = self.runs[userId]
	if run then
		run.done = room
	end
end

-- ---- A friend in the back seat -------------------------------------------------------------------------------

-- Who rides along with a driver setting off from the Lamp Room: `here` is everyone standing by its cart.
function Server.pair(self: any, driver: number, here: { number }): number?
	if self.mates[driver] then
		return self.mates[driver]
	end
	self.waiting[driver] = nil
	for _, id in here do
		if id ~= driver and self.waiting[id] and not self.drivers[id] then
			self.waiting[id] = nil
			self.mates[driver], self.drivers[id] = id, driver
			return id
		end
	end
	return nil
end
-- What the driver just did, done for their friend too, as far as they've got themselves: what to tell
-- them, or nil. (Pages and veins are theirs whatever they've done; a room only counts in its turn.)
function Server.share(self: any, mate: number, action: string, arg: string, result: string): string?
	local s = self:state(mate)
	if not s then
		return nil
	end
	local sq = self.opts.sideQuests
	if action == "vein" then
		return self:dig(mate, arg)
	elseif action == "page" then
		return if sq:mark(mate, Mine.pageKey(arg), 1) then "got" else "had"
	elseif action == "done" or (action == "fork" and (result == "open" or result == "again")) then
		local room = if action == "done" then arg else "deep"
		if s.rooms[room] then
			return "again"
		elseif s.bird and Mine.can(s, room) then
			sq:mark(mate, Mine.key(room), 1)
			return "open"
		end
		return "ahead" -- (further than they've got by themselves)
	end
	return result
end
-- They've left (or gone): whoever rode with them is told.
function Server.stop(self: any, userId: number): number?
	self.rides[userId], self.runs[userId], self.deeps[userId], self.climbs[userId], self.waiting[userId] = nil, nil, nil, nil, nil
	self.rush:stop(userId)
	return self:part(userId)
end
function Server.part(self: any, userId: number): number?
	local other = self.mates[userId]
	if other then
		self.mates[userId], self.drivers[other] = nil, nil
		return other
	end
	local driver = self.drivers[userId]
	if driver then
		self.mates[driver], self.drivers[userId] = nil, nil
	end
	return nil
end
function Server.forget(self: any, userId: number): number?
	self.piles[userId] = nil
	self.rush:leave(userId)
	return self:stop(userId)
end

-- ---- In Roblox ------------------------------------------------------------------------------------

function Server.start(remotes: Instance, opts: Opts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = Server.new(opts)
	local event = Instance.new("RemoteEvent")
	event.Name = "Mine"
	event.Parent = remotes
	local stream = Instance.new("RemoteEvent")
	stream.Name = "MineRide"
	stream.Parent = remotes
	local board: () -> () = function() end
	local okB, errB = pcall(function()
		board = self.rush:start()
	end)
	if not okB then
		warn(`Gem Rush board: {errB}`)
	end
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local rushed: { [number]: string } = {}
	local function show(player: Player)
		local s = self:state(player.UserId)
		local text = if s then Mine.encode(s) else nil
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("CanaryDeep", text)
		end
		if s then
			local week = Rush.week(self.rush.clock())
			local kept = Rush.encode(self.rush:kept(player.UserId), week)
			if rushed[player.UserId] ~= kept then
				rushed[player.UserId] = kept
				player:SetAttribute(Rush.ATTR, kept)
			end
		end
	end
	local function middle(player: Player): Vector3?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		return if root then root.Position else nil
	end
	local function over(mate: number?)
		local p = if mate then Players:GetPlayerByUserId(mate) else nil
		if p then
			event:FireClient(p, "mate", "", "over")
		end
	end
	event.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" or type(arg) ~= "string" or #arg > (if action == "gems" then 64 else 16) then
			return
		end
		local id = player.UserId
		local now = os.clock()
		-- (A track's gems right behind something else still count: server/GemRush minds how quick they are.)
		if action ~= "gems" then
			if now - (last[id] or 0) < 0.05 then
				return
			end
			last[id] = now
		elseif not self.rush.runs[id] then
			return
		end
		local p = middle(player)
		if not p then
			return
		end
		if action == "leave" then
			over(self:stop(id))
			player:SetAttribute("MineSeat", nil)
			player:SetAttribute("MineRoom", nil)
			return
		end
		local ok, result = pcall(self.act, self, id, action, arg, p.X, p.Y, p.Z, now, player.DisplayName)
		if not ok then
			warn(`[Mine] {action}: {result}`)
			return
		elseif result == nil or result == "ok" then
			return
		end
		show(player)
		if action == "gems" then
			-- (A run's end, or one that couldn't be counted. Whoever rode behind gets off here too.)
			player:SetAttribute("MineRoom", nil)
			player:SetAttribute("MineMate", nil)
			event:FireClient(player, action, "", result)
			over(self:part(id))
			task.spawn(board)
			return
		end
		if action == "seat" then
			player:SetAttribute("MineSeat", (if result == "on" then true else nil) :: any)
		end
		-- (Which room they're riding through, for the others to see their cart there, and only there.)
		local rush = if action == "rush" then self.rides[id].room else nil
		if action == "ride" or action == "deep" or action == "climb" or rush then
			player:SetAttribute("MineRoom", if action == "ride" then arg else rush or action)
		elseif action == "out" or action == "push" or (action == "fork" and (result == "open" or result == "again")) then
			player:SetAttribute("MineRoom", nil)
		end
		event:FireClient(player, action, arg, result)
		-- And their friend.
		local mate: number? = self.mates[id]
		if action == "ride" or action == "deep" or rush then
			local here = {}
			for _, q in Players:GetPlayers() do
				local at = middle(q)
				if at and (if rush then byBoard(at.X, at.Y, at.Z) else Mine.where(at.X, at.Y, at.Z) == "lamp") then
					table.insert(here, q.UserId)
				end
			end
			mate = self:pair(id, here)
		end
		local friend = if mate then Players:GetPlayerByUserId(mate) else nil
		player:SetAttribute("MineMate", (if friend then mate else nil) :: any)
		if mate and friend then
			if action == "ride" or action == "deep" or rush then
				friend:SetAttribute("MineSeat", nil)
				friend:SetAttribute("MineRoom", if action == "ride" then arg else rush or "deep")
				event:FireClient(friend, "mate", if action == "ride" then arg elseif rush then "rush" else "deep", `go|{id}|{result}`)
			elseif not self.rush.runs[id] then
				local okS, told = pcall(self.share, self, mate, action, arg, result)
				if okS and told then
					show(friend)
					event:FireClient(friend, action, arg, told)
				end
				if action == "fork" and (result == "open" or result == "again") then
					player:SetAttribute("MineMate", nil)
					over(self:part(id)) -- (from here each lifts their own beams)
				end
			end
		end
	end)
	stream.OnServerEvent:Connect(function(player: Player, edge: any, s: any, v: any, h: any, t: any, pick: any, mode: any)
		local mate = self.mates[player.UserId]
		local friend = if mate then Players:GetPlayerByUserId(mate) else nil
		if friend and type(edge) == "string" and #edge < 12 and type(s) == "number" and type(v) == "number" and type(h) == "number" and type(t) == "number" and type(pick) == "string" and #pick < 3 and type(mode) == "string" and #mode < 8 then
			stream:FireClient(friend, edge, s, v, h, t, pick, mode)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			if not shown[player.UserId] then
				show(player)
				-- (The paint, if it couldn't be given when they earned it.)
				pcall(self.veins.settle, self.veins, player.UserId)
			end
			-- (Off the back seat, by walking away or leaving the mine.)
			if player:GetAttribute("MineSeat") == true then
				local p = middle(player)
				if not p or (Mine.where(p.X, p.Y, p.Z) ~= "lamp" and not byBoard(p.X, p.Y, p.Z)) then
					self.waiting[player.UserId] = nil
					player:SetAttribute("MineSeat", nil)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId], shown[player.UserId], rushed[player.UserId] = nil, nil, nil
		over(self:forget(player.UserId))
	end)
	return self
end

return Server
