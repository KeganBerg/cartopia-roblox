--!strict
-- The night at the Velora Motor Museum on the server (shared/MotorNight has the rules, shared/MotorRing
-- the two drives; client/MotorNight draws and asks). It checks a player really is where a stop ends,
-- that it's taken as long as it must, and that their answer's right; picks which car is each player's
-- fake, telling a fact only once its hall is done; and saves each stop with their side quests
-- ("motor.*") at once.
--
--   MotorNight  RemoteEvent  client -> server:
--                 ("hide", "") hiding at closing time | ("closing", "") at the last place |
--                 ("door", "") Marge's side door | ("leave", "") out of the night |
--                 ("start", hall id) a go begun | ("lights", "2|3,0,5|0") a round's shadows right |
--                 ("engine", "") the spark lit | ("fuse", "") one more in the board |
--                 ("catch", "") Pip boxed in | ("pick", "7") that car's the fake |
--                 ("sunrise", "") the wheel of the real one | ("quit", "") out of a drive
--               server -> client: (action, what was asked, result[, more])
--                 and ("sunrise", "", "check" | "out" | "left"), ("gold", hall id, "paid", what)
--   Player attributes: MotorNight (shared/MotorNight encode); InMotorNight while it's night for them.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local M = shared("MotorMuseum")
local Halls = shared("MotorHalls")
local Night = shared("MotorNight")
local Ring = shared("MotorRing")

local Server = {}
Server.__index = Server

-- The museum's fire engine, lent for the chase; the Masquerade, only half awake, for the Sunrise Run.
Server.ENGINE = { id = "museumengine", model = "svc:fire34", name = "OLD NUMBER ONE", color = "#c62f2f", pi = 34 }
Server.MASQUERADE = { id = "masquerade", model = "masquerade", name = "MASQUERADE", color = "#3f1770", pi = 62 }
Server.EARLY = 45 -- seconds before dusk somebody can already be hiding

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	random: ((number) -> number)?, -- 1 .. n
}
type Run = { check: number, at: number }
type Go = { hall: string, at: number, round: number, fuses: number, last: number }

function Server.new(opts: Opts)
	return setmetatable({
		opts = opts,
		inside = {} :: { [number]: boolean }, -- it's night for them
		hiding = {} :: { [number]: number }, -- since when, at closing time
		goes = {} :: { [number]: Go },
		frozen = {} :: { [number]: number }, -- until when the cars won't talk
		runs = {} :: { [number]: Run },
		times = {} :: { [number]: { [string]: number } }, -- gold times won, not paid yet
	}, Server)
end

function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Night.fromState(sq.state[userId])
end

-- A car for them to look for: another than the last one, if there was one.
function Server.disguise(self: any, userId: number, tries: number)
	local sq = self.opts.sideQuests
	local was = Night.pickOf(sq.state[userId][Night.PICK_KEY])
	local random = self.opts.random or function(n: number): number
		return math.random(1, n)
	end
	local car = random(#M.EXHIBITS - (if was then 1 else 0))
	if was and car >= was then
		car += 1
	end
	sq:mark(userId, Night.PICK_KEY, tries * Night.PICK + car)
end

-- What the player asks, their middle at (x, y, z) at time t (seconds, never going back); night: it's
-- night in the city, or `soon`, seconds until it is; day: which day it is (shared/MotorMuseum.today).
-- Answers what the client's told, nil to ignore it.
function Server.act(self: any, userId: number, action: string, arg: string, x: number, y: number, z: number, t: number, sky: { night: boolean, soon: number, day: number }): string?
	local s = self:state(userId)
	if not s then
		return nil
	end
	local sq = self.opts.sideQuests
	local a, l = M.toBlock(x, z)
	local up = y - M.STREET_Y - M.F
	local function by(q: any, r: number): boolean
		return (a - q.a) ^ 2 + (l - q.l) ^ 2 < r * r
	end
	local within = M.inside(x, z, 2) and up > -6 and up < 80
	if action == "hide" then
		if s.closing or not within or not (sky.night or sky.soon < Server.EARLY) then
			return nil
		end
		self.hiding[userId] = t
		return "go"
	elseif action == "closing" then
		local from = self.hiding[userId]
		if s.closing or not from or not sky.night or t - from < Night.CLOSING_LEAST or not by(Night.HIDES[#Night.HIDES], 14) then
			return nil
		end
		self.hiding[userId] = nil
		sq:mark(userId, Night.CLOSING_KEY, 1)
		self:disguise(userId, 0)
		self.inside[userId] = true
		return "open"
	elseif action == "door" then
		-- (The side door, any night after the first; or still being in there as it gets dark.)
		if not s.closing or not sky.night or not (within or by(Night.DOOR, 16)) then
			return nil
		end
		if not Night.pickOf(sq.state[userId][Night.PICK_KEY]) then
			self:disguise(userId, 0)
		end
		self.inside[userId] = true
		return "open"
	elseif action == "leave" then
		self:left(userId)
		return "left"
	end
	if not self.inside[userId] or not within then
		return nil
	end
	local go: Go? = self.goes[userId]
	if action == "start" then
		local i = Night.INDEX[arg]
		-- (A hall that's done is played again only once the night's won: that's the rematch.)
		if not i or (s.done[i] and not s.out) or self.runs[userId] or not by(Night.MEET[arg], Night.MEET[arg].r + 8) then
			return nil
		end
		self.goes[userId] = { hall = arg, at = t, round = 0, fuses = 0, last = t }
		return "go"
	end
	-- (Won: the hall's done, or a rematch's time to weigh up.)
	local function won(g: Go): string
		self.goes[userId] = nil
		local i = Night.INDEX[g.hall]
		if s.out then
			local took = t - g.at
			if took <= Night.GOLD[g.hall] and not s.gold[i] then
				local times = self.times[userId] or {}
				self.times[userId] = times
				times[g.hall] = took
				return "gold"
			end
			return if took <= Night.GOLD[g.hall] then "again" else "slow"
		end
		sq:mark(userId, Night.key(g.hall), 1)
		return "open"
	end
	if action == "lights" and go and go.hall == "lights" then
		local round, turns, moves = Night.shadowAnswer(arg)
		if round ~= go.round + 1 or M.hallAt(a, l) ~= "lights" then
			return nil
		elseif round == 3 and math.abs(moves - (t - go.last) / Night.LIGHT_EVERY) > 1.6 then
			return nil
		elseif not Night.shadowRight(Night.shadowAt(userId, round, turns, moves)) then
			return "wrong"
		end
		go.round, go.last = round, t
		return if round == Night.ROUNDS then won(go) else "next"
	elseif action == "engine" and go and go.hall == "engine" then
		if t - go.at < Night.ENGINE_LEAST or not by(Night.SPARK, 13) or up < Night.HEAD_Y - 3 then
			return nil
		end
		return won(go)
	elseif action == "fuse" and go and go.hall == "crash" then
		if t - go.last < Night.CRASH_LEAST / 3 or not by(Halls.FUSE_BOARD, 13) then
			return nil
		end
		go.fuses, go.last = go.fuses + 1, t
		return if go.fuses == #Night.TRIPS then won(go) else "next"
	elseif action == "catch" and go and go.hall == "chase" then
		if t - go.last < Ring.CHASE_LEAST / 3 or M.hallAt(a, l) ~= "ring" then
			return nil
		end
		go.round, go.last = go.round + 1, t
		return if go.round == #Ring.CATCHES then won(go) else "next"
	elseif action == "pick" then
		local car = tonumber(string.match(arg, "^(%d%d?)$"))
		if s.fake or not Night.allDone(s) or not car or not M.EXHIBITS[car] then
			return nil
		elseif t < (self.frozen[userId] or -math.huge) then
			return "frozen"
		end
		local slot = table.find(M.arrangement(sky.day), car)
		if not slot or not by(M.SLOTS[slot], M.PLINTH_R + 14) then
			return nil
		end
		local fake, tries = Night.pickOf(sq.state[userId][Night.PICK_KEY])
		if car == fake then
			sq:mark(userId, Night.FAKE_KEY, 1)
			return "open"
		end
		self.frozen[userId] = t + Night.FREEZE
		self:disguise(userId, tries + 1)
		return "wrong"
	elseif action == "sunrise" then
		if not s.fake or self.runs[userId] or not by(M.PLINTH17, M.PLINTH17.r + 16) then
			return nil
		end
		self.goes[userId] = nil
		return "go"
	end
	return nil
end

-- The gold times they've won, paid (pay: true once it's in; marked only then).
function Server.golds(self: any, userId: number, pay: (coins: number, gems: number) -> boolean, title: (string) -> ()): { coins: number, all: boolean }?
	local s = self:state(userId)
	if not s then
		return nil
	end
	local sq = self.opts.sideQuests
	local times = self.times[userId] or {}
	local coins, all = 0, true
	for i, h in Night.HALLS do
		if s.gold[i] then
			continue
		elseif times[h.id] and pay(Night.GOLD_PAY, 0) then
			sq:mark(userId, Night.goldKey(h.id), 1)
			times[h.id] = nil
			coins += Night.GOLD_PAY
		else
			all = false
		end
	end
	local friend = false
	if all and (sq.state[userId][Night.FRIEND_KEY] or 0) < 1 and pay(Night.ALL_GOLD.coins, Night.ALL_GOLD.gems) then
		sq:mark(userId, Night.FRIEND_KEY, 1)
		title(Night.ALL_GOLD.title)
		friend = true
	end
	return if coins > 0 or friend then { coins = coins, all = friend } else nil
end

-- ---- The Sunrise Run --------------------------------------------------------------------------------

function Server.begin(self: any, userId: number, t: number)
	self.runs[userId] = { check = 1, at = t }
end
-- Whether they're at the wheel of something of the museum's.
function Server.driving(self: any, userId: number): boolean
	local go = self.goes[userId]
	return self.runs[userId] ~= nil or (go ~= nil and go.hall == "chase")
end
-- The driver at (x, z), still at its wheel or not: "check" at the next checkpoint, "out" over the
-- forecourt with them all behind them, "left" if they've got out.
function Server.drive(self: any, userId: number, x: number, z: number, atWheel: boolean, t: number): string?
	local run: Run? = self.runs[userId]
	if not run then
		return nil
	end
	local a, l = M.toBlock(x, z)
	if not atWheel or math.abs(a) > M.LOT + 20 or math.abs(l) > M.LOT + 20 then
		if t - run.at < 4 then
			return nil -- (still being put at the wheel)
		end
		self.runs[userId] = nil
		return "left"
	end
	if run.check < #Ring.CHECKS then
		local ca, cl = Ring.at(Ring.CHECKS[run.check + 1])
		if (a - ca) ^ 2 + (l - cl) ^ 2 < Ring.REACH ^ 2 then
			run.check += 1
			return "check"
		end
		return nil
	end
	local O = Ring.OUT
	if (a - O.a) ^ 2 + (l - O.l) ^ 2 > O.r * O.r or t - run.at < Ring.SUNRISE_LEAST then
		return nil
	end
	self.runs[userId] = nil
	self.inside[userId] = nil
	self.opts.sideQuests:mark(userId, Night.OUT_KEY, 1)
	return "out"
end

-- Out of the night: what they were in the middle of is dropped, what they've done is kept.
function Server.left(self: any, userId: number)
	self.inside[userId], self.hiding[userId], self.goes[userId], self.runs[userId] = nil, nil, nil, nil
end
function Server.forget(self: any, userId: number)
	self:left(userId)
	self.frozen[userId], self.times[userId] = nil, nil
end

-- ---- In Roblox --------------------------------------------------------------------------------------

export type LiveOpts = {
	sideQuests: any,
	rentals: any, -- server/IslandRentals: give, giveBack, driven
	rentalOpts: any,
	walk: (Player) -> (), -- out of the car, on foot
	pay: (userId: number, coins: number, gems: number) -> boolean,
	giveTitle: (userId: number, title: string) -> boolean,
	found: (Player) -> (), -- the way back in goes on their Warp map (server/Prefs)
}

function Server.start(remotes: Instance, opts: LiveOpts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local clock = require((game:GetService("ReplicatedStorage") :: any).Shared.Game.clock) :: any
	local self = Server.new(opts :: any)
	local rentals = opts.rentals
	local event = Instance.new("RemoteEvent")
	event.Name = "MotorNight"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local function show(player: Player)
		local uid = player.UserId
		local s = self:state(uid)
		local text = if s then Night.encode(s) else nil
		if text and shown[uid] ~= text then
			shown[uid] = text
			player:SetAttribute("MotorNight", text)
		end
		player:SetAttribute("InMotorNight", if self.inside[uid] then true else nil)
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
		if not ok then
			warn(`[MotorNight] golds: {got}`)
		elseif got then
			show(player)
			event:FireClient(player, "gold", "", "paid", got)
		end
	end
	-- Puts them at the wheel of one of the museum's, s along the Ring Gallery.
	local function lend(player: Player, ride: any, s: number): boolean
		local a, l, da, dl = Ring.at(s)
		local x, z = M.toWorld(a, l)
		local fx, fz = M.toWorld(a + da, l + dl)
		local at = Vector3.new(x, M.worldY(M.P) + 0.4, z)
		return rentals.give(player, ride, CFrame.lookAt(at, at + Vector3.new(fx - x, 0, fz - z)), opts.rentalOpts)
	end
	local function hand(player: Player)
		local id = player:GetAttribute("Rental")
		if id == Server.ENGINE.id or (id == Server.MASQUERADE.id and self.runs[player.UserId] == nil) then
			player:SetAttribute("Rental", nil)
			if player:GetAttribute("Driving") == true then
				opts.walk(player)
			end
		end
	end
	event.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" or type(arg) ~= "string" or #arg > 32 then
			return
		end
		local uid = player.UserId
		local now = os.clock()
		if now - (last[uid] or 0) < 0.12 then
			return
		end
		last[uid] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		if action == "quit" then
			-- (Out of a drive: back on foot.)
			if self:driving(uid) then
				self.goes[uid], self.runs[uid] = nil, nil
				hand(player)
				event:FireClient(player, "quit", "", "left")
			end
			return
		end
		local wheel = action == "sunrise" or (action == "start" and arg == "chase")
		if wheel and (player:GetAttribute("Driving") == true or opts.rentalOpts.racing(player)) then
			return
		end
		local p = root.Position
		local ms = DateTime.now().UnixTimestampMillis
		local sky = { night = clock.isNight(ms), soon = clock.msUntilNight(ms) / 1000, day = M.today(ms / 1000) }
		local ok, result = pcall(self.act, self, uid, action, arg, p.X, p.Y, p.Z, now, sky)
		if not ok then
			warn(`[MotorNight] {action}: {result}`)
			return
		elseif result == nil then
			return
		end
		if wheel and result == "go" then
			local s = if action == "sunrise" then Ring.CHECKS[1] else (Ring.near(Halls.PIP.a, Halls.PIP.l + 40))
			if not lend(player, if action == "sunrise" then Server.MASQUERADE else Server.ENGINE, s) then
				self.goes[uid] = nil
				event:FireClient(player, action, arg, "car")
				return
			elseif action == "sunrise" then
				self:begin(uid, now)
			end
		elseif action == "catch" and result ~= "next" then
			hand(player)
		elseif action == "leave" then
			hand(player)
		end
		show(player)
		if result == "open" and (action == "closing" or action == "door") then
			opts.found(player)
		end
		if action == "pick" and result == "wrong" then
			event:FireClient(player, action, arg, result, Night.FREEZE)
		else
			event:FireClient(player, action, arg, result)
		end
		if result == "gold" then
			golds(player)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		for uid in self.runs do
			local player = Players:GetPlayerByUserId(uid)
			if not player then
				self.runs[uid] = nil
				continue
			end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local p = if root then root.Position else Vector3.zero
			local over = self:drive(uid, p.X, p.Z, root ~= nil and rentals.driven(player) == Server.MASQUERADE.id, os.clock())
			if over then
				show(player)
				event:FireClient(player, "sunrise", "", over)
				if over == "left" then
					player:SetAttribute("Rental", nil)
				end
			end
		end
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			local uid = player.UserId
			if not shown[uid] then
				show(player)
			end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				continue
			end
			local p = root.Position
			-- (Walked out, warped away or driven off: their night's over.)
			if self.inside[uid] and not self.runs[uid] and not M.inside(p.X, p.Z, 14) then
				self:left(uid)
				show(player)
				event:FireClient(player, "leave", "", "left")
			end
			local id = player:GetAttribute("Rental")
			if id == Server.ENGINE.id and not self:driving(uid) then
				hand(player)
			elseif id == Server.MASQUERADE.id and not self.runs[uid] and not M.inside(p.X, p.Z, 140) then
				-- (Theirs is in their garage by now.)
				pcall(rentals.giveBack, player, opts.rentalOpts)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId], shown[player.UserId] = nil, nil
		self:forget(player.UserId)
	end)
	return self
end

return Server
