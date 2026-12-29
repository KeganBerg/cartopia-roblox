--!strict
-- After Dark on the server (shared/AfterDark; client/AfterDark draws the meet, client/Popups/
-- AfterDark the cards). It keeps each player's record in the "AfterDark_v1" DataStore (Nova's
-- hello heard, Street Rep, the ranks paid, tonight's drift wins, their best drift), runs the drift
-- battles (it watches the car ten times a second, as server/StoryRace, and counts the studs slid),
-- pays the wins and the ranks (Kegan's prizes, 2026-12-24), and keeps tonight's best drifts on
-- this server for the boards by the drift boxes.
--
-- Remote (ReplicatedStorage.Cartopia.AfterDark, a RemoteEvent):
--   client -> server: ("hello")  Nova's hello heard (never again)
--                     ("battle") start a drift battle (stopped in tonight's drift box)
--                     ("quit")   give up the battle
--   server -> client: { op = "count", goAt, owl }        3, 2, 1 (owl: shared/AfterDark.OWLS index)
--                     { op = "drift", pts }              your points so far (twice a second)
--                     { op = "won", pts, target, owl, coins, xp, rep, best }
--                     { op = "lost", pts, target, owl, best }
--                     { op = "cancel", why }             "false" (left the box before GO), "car",
--                                                        "warp", "quit", "dawn"
--                     { op = "no", why }                 "closed", "box", "car", "busy"
--                     { op = "rank", n }                 a rank's prize went in (its card)
-- The rival races (shared/AfterDarkRace, run by server/StoryRace's runner) on their own remote,
-- ReplicatedStorage.Cartopia.AfterDarkRace:
--   client -> server: ("race") race the rival who's up (stopped in tonight's box), ("quit")
--   server -> client: server/StoryRace's { op = "count" | "cp" | "lost" | "cancel" | "no", ... }, and
--                     { op = "won", id, ms, rival, ix, coins, xp, rep, first, nova } (nova: her prize
--                     comes: the Nocturne, the title and the gems)
-- Player attributes: AfterDarkRep, AfterDarkRank (ranks paid), AfterDarkHello (heard), AfterDarkWins
-- (drift wins tonight), AfterDarkGlow (Owl Violet underglow won: server/GetIn colours it),
-- AfterDarkUp (the rival who's up: shared/AfterDarkRace.RIVALS index), AfterDarkBeat (Night Owls
-- beaten), AfterDarkNova (Nova beaten), AfterDarkRacing (a race is on: client/Police waits).
-- Workspace attribute AfterDarkBoard: tonight's best drifts here, JSON { night, rows = { { name, pts } } }.

local env = (getfenv(1) :: any)
local AD = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AfterDark"))
	else (require :: any)("../shared/AfterDark")) :: any
local ADR = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AfterDarkRace"))
	else (require :: any)("../shared/AfterDarkRace")) :: any
local RaceServer = (if env.game then require(script.Parent.StoryRace) else (require :: any)("./StoryRace")) :: any

local Server = {}
Server.__index = Server

Server.STORE = "AfterDark_v1"
Server.JUMP = 140 -- studs between two looks: warped, not driven
Server.TOP = 5

export type Deps = {
	-- DataStore by name, or nil (tests, the emulator: kept in memory).
	plain: ((name: string) -> any)?,
	-- Pays coins, XP and gems into the town; false if it's not open (tried again later).
	pay: (userId: number, p: { coins: number, xp: number, gems: number }) -> boolean,
	-- A rank's prize (its gems with its title, glow, paint or aura), or Nova's (gems, title and the
	-- Nocturne: shared/AfterDarkRace.NOVA_PRIZE); false: try again later.
	prize: (userId: number, p: any) -> boolean,
}

export type Car = { x: number, z: number, speed: number, driving: boolean, fx: number?, fz: number?, vx: number?, vz: number? }
type Battle = { goAt: number, owl: number, night: number, x: number, z: number, studs: number, lastSeen: number?, told: number? }

function Server.new(deps: Deps)
	return setmetatable({
		deps = deps,
		records = {} :: { [number]: any },
		battles = {} :: { [number]: Battle },
		owed = {} :: { [number]: { any } },
		board = { night = -1, best = {} :: { [number]: number }, names = {} :: { [number]: string } },
		racer = RaceServer.new(ADR.byId),
	}, Server)
end

local function key(userId: number): string
	return `u_{userId}`
end

function Server.record(self: any, userId: number): any
	local r = self.records[userId]
	if r then
		return r
	end
	local raw = nil
	local plain = self.deps.plain
	if plain then
		pcall(function()
			raw = plain(Server.STORE):GetAsync(key(userId))
		end)
	end
	r = AD.clean(raw)
	self.records[userId] = r
	return r
end

-- Writes a record: the bigger number of each wins (two servers never undo each other); tonight's
-- wins go with the newer night.
function Server.write(self: any, userId: number)
	local r = self.records[userId]
	local plain = self.deps.plain
	if not r or not plain then
		return
	end
	-- (In its own thread on Roblox; at once in the tests, which have no task library.)
	local spawn = if env.task then env.task.spawn else function(f: any, ...: any)
		f(...)
	end
	spawn(pcall, function()
		plain(Server.STORE):UpdateAsync(key(userId), function(old: any): any
			local o = AD.clean(old)
			local wins = if r.night > o.night then r.wins elseif o.night > r.night then o.wins else math.max(o.wins, r.wins)
			return {
				hello = o.hello or r.hello,
				rep = math.max(o.rep, r.rep),
				paid = math.max(o.paid, r.paid),
				night = math.max(o.night, r.night),
				wins = wins,
				best = math.max(o.best, r.best),
				beat = math.max(o.beat, r.beat),
				nova = o.nova or r.nova,
				novaPaid = o.novaPaid or r.novaPaid,
				rnight = math.max(o.rnight, r.rnight),
				rpaid = if r.rnight > o.rnight then r.rpaid elseif o.rnight > r.rnight then o.rpaid else bit32.bor(o.rpaid, r.rpaid),
				last = r.last,
			}
		end)
	end)
end

-- Tonight's drift wins (a new night starts them over).
local function winsTonight(r: any, night: number): number
	return if r.night == night then r.wins else 0
end

function Server.hello(self: any, userId: number): boolean
	local r = self:record(userId)
	if r.hello then
		return false
	end
	r.hello = true
	self:write(userId)
	return true
end

-- DRIFT BATTLE from a player: open: the meet's on; spot: tonight's; night: its number.
function Server.battle(self: any, userId: number, car: Car?, now: number, open: boolean, spot: any, night: number): { [string]: any }
	if self.battles[userId] or self.racer:racing(userId) then
		return { op = "no", why = "busy" }
	end
	if not open then
		return { op = "no", why = "closed" }
	end
	if not car or not car.driving then
		return { op = "no", why = "car" }
	end
	if not AD.inBox(spot, car.x, car.z) or car.speed > AD.STOP then
		return { op = "no", why = "box" }
	end
	local r = self:record(userId)
	local owl = math.clamp(winsTonight(r, night) + 1, 1, #AD.OWLS)
	local goAt = now + AD.COUNT
	self.battles[userId] = { goAt = goAt, owl = owl, night = night, x = car.x, z = car.z, studs = 0 }
	return { op = "count", goAt = goAt, owl = owl }
end

function Server.quit(self: any, userId: number): { [string]: any }?
	if self.battles[userId] then
		self.battles[userId] = nil
		return { op = "cancel", why = "quit" }
	end
	return nil
end

function Server.leave(self: any, userId: number)
	self.battles[userId] = nil
	self.racer:leave(userId)
	self.records[userId] = nil
	self.owed[userId] = nil
end

-- ---- Rival races --------------------------------------------------------------------------------

-- The Owls paid again tonight (a new night starts them over).
local function paidTonight(r: any, night: number): number
	return if r.rnight == night then r.rpaid else 0
end

-- The rival who's up for a player tonight (shared/AfterDarkRace.RIVALS index).
function Server.up(self: any, userId: number, night: number): number
	local r = self:record(userId)
	return ADR.up(r.beat, r.nova, paidTonight(r, night), r.last)
end

-- RACE from a player: the rival who's up, from tonight's box (server/StoryRace checks the box and
-- the car).
function Server.race(self: any, userId: number, car: any, now: number, open: boolean, spot: any, night: number): { [string]: any }?
	if self.battles[userId] or self.racer:racing(userId) then
		return { op = "no", why = "busy" }
	end
	if not open then
		return { op = "no", why = "closed" }
	end
	local ix = self:up(userId, night)
	return self.racer:race(userId, ADR.id(spot, ix), now, true, car, true)
end

function Server.quitRace(self: any, userId: number): { [string]: any }?
	return self.racer:quit(userId)
end

-- A race won: the rival's pay and Rep (shared/AfterDarkRace.pay). Returns what it paid
-- { coins, xp, rep, first, nova }.
function Server.raceWin(self: any, userId: number, ix: number, night: number): { [string]: any }
	local r = self:record(userId)
	if r.rnight ~= night then
		r.rnight, r.rpaid = night, 0
	end
	local isNova = ix == ADR.NOVA_IX
	local first = if isNova then not r.nova else ix > r.beat
	-- (Only the one who's up counts as a first win: the Owls go in order.)
	if not isNova and first and ix ~= r.beat + 1 then
		first = false
	end
	local bitK = if isNova then 0 else bit32.lshift(1, ix - 1)
	local got = ADR.pay(ix, first, isNova or bit32.band(r.rpaid, bitK) ~= 0)
	if isNova then
		if first then
			r.nova = true
		end
	elseif first then
		r.beat = ix
	elseif got.coins > 0 then
		r.rpaid = bit32.bor(r.rpaid, bitK)
	end
	r.last = ix
	r.rep += got.rep
	if got.coins > 0 or got.xp > 0 then
		self.owed[userId] = self.owed[userId] or {}
		table.insert(self.owed[userId], { coins = got.coins, xp = got.xp, gems = 0 })
	end
	self:write(userId)
	return { coins = got.coins, xp = got.xp, rep = got.rep, first = first, nova = got.nova }
end

-- Whether a car's sliding (shared/AfterDark.DRIFT_SPEED and DRIFT_SLIP; going forward).
function Server.sliding(car: Car): boolean
	if car.speed < AD.DRIFT_SPEED or not car.fx or not car.vx then
		return false
	end
	local fl = math.sqrt((car.fx :: number) ^ 2 + (car.fz :: number) ^ 2)
	local vl = math.sqrt((car.vx :: number) ^ 2 + (car.vz :: number) ^ 2)
	if fl < 1e-6 or vl < 1e-6 then
		return false
	end
	local dot = ((car.fx :: number) * (car.vx :: number) + (car.fz :: number) * (car.vz :: number)) / (fl * vl)
	return dot > 0 and dot < math.cos(AD.DRIFT_SLIP)
end

-- Tonight's board: a player's best drift tonight in, the night turned over if it's a new one.
function Server.submit(self: any, userId: number, name: string, pts: number, night: number)
	local b = self.board
	if b.night ~= night then
		b.night, b.best, b.names = night, {}, {}
	end
	if pts > (b.best[userId] or 0) then
		b.best[userId] = pts
		b.names[userId] = name
	end
end

-- Tonight's top drifts: { { name, pts } }, best first.
function Server.top(self: any, night: number): { { any } }
	local b = self.board
	local rows = {}
	if b.night ~= night then
		return rows
	end
	for id, pts in b.best do
		table.insert(rows, { b.names[id] or "?", pts })
	end
	table.sort(rows, function(a, c)
		return a[2] > c[2]
	end)
	while #rows > Server.TOP do
		table.remove(rows)
	end
	return rows
end

-- A won battle's pay and Rep (the first PAID_A_NIGHT wins tonight), and any rank it reaches.
-- Returns what it paid { coins, xp, rep }.
function Server.win(self: any, userId: number, night: number): { coins: number, xp: number, rep: number }
	local r = self:record(userId)
	if r.night ~= night then
		r.night, r.wins = night, 0
	end
	local paid = r.wins < AD.PAID_A_NIGHT
	r.wins += 1
	local got = { coins = 0, xp = 0, rep = 0 }
	if paid then
		got = { coins = AD.DRIFT_PRIZE.coins, xp = AD.DRIFT_PRIZE.xp, rep = AD.REP.drift }
		r.rep += got.rep
		self.owed[userId] = self.owed[userId] or {}
		table.insert(self.owed[userId], { coins = got.coins, xp = got.xp, gems = 0 })
	end
	self:write(userId)
	return got
end

-- Pays what's owed: drift pay, then each rank reached and not yet paid, in order. Returns the
-- ranks whose prizes went in now.
function Server.settle(self: any, userId: number): { number }
	local done = {}
	local list = self.owed[userId]
	if list then
		while #list > 0 do
			local p = list[1]
			if not self.deps.pay(userId, { coins = p.coins, xp = p.xp, gems = p.gems }) then
				break
			end
			table.remove(list, 1)
		end
		if #list == 0 then
			self.owed[userId] = nil
		end
	end
	local r = self.records[userId]
	if not r then
		return done
	end
	-- Nova's prize (once: the Nocturne is never given twice).
	if r.nova and not r.novaPaid and self.deps.prize(userId, ADR.NOVA_PRIZE) then
		r.novaPaid = true
		self:write(userId)
	end
	local rank = AD.rankOf(r.rep)
	while r.paid < rank do
		local n = r.paid + 1
		if not self.deps.prize(userId, AD.RANKS[n].prize) then
			break
		end
		r.paid = n
		table.insert(done, n)
		self:write(userId)
	end
	return done
end

-- One look at every battler's car (nil: no character). Returns each battler's events, and the
-- finished battles { userId, pts, won }.
function Server.step(self: any, cars: { [number]: Car? }, now: number, night: number): ({ [number]: { any } }, { { any } })
	local out: { [number]: { any } } = {}
	local done: { { any } } = {}
	local function send(uid: number, e: { [string]: any })
		out[uid] = out[uid] or {}
		table.insert(out[uid], e)
	end
	for uid, b in self.battles do
		local car = cars[uid]
		if not car or not car.driving then
			self.battles[uid] = nil
			send(uid, { op = "cancel", why = "car" })
			continue
		end
		if night ~= b.night then
			self.battles[uid] = nil
			send(uid, { op = "cancel", why = "dawn" })
			continue
		end
		if now < b.goAt then
			-- (The countdown: stay in the box; the spot was checked at the start.)
			if (car.x - b.x) ^ 2 + (car.z - b.z) ^ 2 > 16 * 16 then
				self.battles[uid] = nil
				send(uid, { op = "cancel", why = "false" })
			end
			continue
		end
		local step = math.sqrt((car.x - b.x) ^ 2 + (car.z - b.z) ^ 2)
		if step > Server.JUMP then
			self.battles[uid] = nil
			send(uid, { op = "cancel", why = "warp" })
			continue
		end
		if Server.sliding(car) then
			b.studs += step
		end
		b.x, b.z, b.lastSeen = car.x, car.z, now
		local pts = AD.points(b.studs)
		local owl = AD.OWLS[b.owl]
		if now - b.goAt >= AD.BATTLE then
			self.battles[uid] = nil
			table.insert(done, { uid, pts, pts > owl.target, b.owl })
		elseif now - (b.told or 0) >= 0.5 then
			b.told = now
			send(uid, { op = "drift", pts = pts })
		end
	end
	return out, done
end

-- ---- Roblox -------------------------------------------------------------------------------------

function Server.start(remotes: Instance, deps: Deps)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local clock = require(game:GetService("ReplicatedStorage").Shared.Game.clock) :: any

	local self = Server.new(deps)
	local event = Instance.new("RemoteEvent")
	event.Name = "AfterDark"
	event.Parent = remotes
	local raceEvent = Instance.new("RemoteEvent")
	raceEvent.Name = "AfterDarkRace"
	raceEvent.Parent = remotes
	local last: { [number]: number } = {}

	-- The meet now (the game's clock, as the clients see it).
	local function meet(): (boolean, any, number)
		local now = DateTime.now().UnixTimestampMillis
		local dawn = clock.nextPhaseAt(0.7, now)
		local open, spot = AD.now(now, clock.isNight(now) == true, dawn)
		return open, spot, AD.nightOf(dawn)
	end

	local function flag(player: Player)
		local r = self.records[player.UserId]
		if not r then
			return
		end
		local _, _, night = meet()
		player:SetAttribute("AfterDarkRep", r.rep)
		player:SetAttribute("AfterDarkRank", r.paid)
		player:SetAttribute("AfterDarkHello", r.hello)
		player:SetAttribute("AfterDarkWins", winsTonight(r, night))
		player:SetAttribute("AfterDarkGlow", r.paid >= 2)
		player:SetAttribute("AfterDarkUp", self:up(player.UserId, night))
		player:SetAttribute("AfterDarkBeat", r.beat)
		player:SetAttribute("AfterDarkNova", r.nova)
	end

	local function carOf(player: Player): Car?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local p = root.Position
		local v = root.AssemblyLinearVelocity
		local look = root.CFrame.LookVector
		return { id = player.UserId, x = p.X, z = p.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude, driving = player:GetAttribute("Driving") == true, fx = look.X, fz = look.Z, vx = v.X, vz = v.Z }
	end

	local function settle(player: Player)
		local ok, ranks = pcall(self.settle, self, player.UserId)
		if ok then
			for _, n in ranks do
				event:FireClient(player, { op = "rank", n = n })
			end
		end
		flag(player)
	end

	local function board(night: number)
		workspace:SetAttribute("AfterDarkBoard", HttpService:JSONEncode({ night = night, rows = self:top(night) }))
	end

	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(function()
			self:record(player.UserId)
			flag(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			self:record(player.UserId)
			flag(player)
		end)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		self:leave(player.UserId)
		last[player.UserId] = nil
	end)

	raceEvent.OnServerEvent:Connect(function(player: Player, op: any, i: any, at: any)
		local uid = player.UserId
		if op == "pass" then
			self.racer:pass(uid, i, at, workspace:GetServerTimeNow()) -- (server/RacePasses)
			return
		end
		local t = os.clock()
		if t - (last[uid] or 0) < 0.4 then
			return
		end
		last[uid] = t
		local e: any = nil
		if op == "quit" then
			e = self:quitRace(uid)
		elseif op == "race" then
			local open, spot, night = meet()
			e = self:race(uid, carOf(player), workspace:GetServerTimeNow(), open, spot, night)
			if e and e.op == "count" then
				player:SetAttribute("AfterDarkRacing", true)
			end
		end
		if e then
			if e.op == "cancel" then
				player:SetAttribute("AfterDarkRacing", nil)
			end
			raceEvent:FireClient(player, e)
		end
	end)

	-- One look at every racer's car: the checkpoints, the finish and the pay.
	local function raceStep()
		local cars: { [number]: Car? } = {}
		for uid in self.racer.races do
			local player = Players:GetPlayerByUserId(uid)
			cars[uid] = if player then carOf(player) else nil
		end
		local out, wins = self.racer:step(cars, workspace:GetServerTimeNow())
		local _, _, night = meet()
		local paid: { [number]: any } = {}
		for _, w in wins do
			local uid, id = w[1], w[2]
			local ix = ADR.rivalOf(id)
			if ix then
				paid[uid] = self:raceWin(uid, ix, night)
				paid[uid].ix = ix
			end
		end
		for uid, events in out do
			local player = Players:GetPlayerByUserId(uid)
			if not player then
				continue
			end
			for _, e in events do
				if e.op == "won" and paid[uid] then
					for k, v in paid[uid] do
						e[k] = v
					end
				elseif e.op == "lost" then
					e.ix = ADR.rivalOf(e.id or "")
				end
				if e.op == "won" or e.op == "lost" or e.op == "cancel" then
					player:SetAttribute("AfterDarkRacing", nil)
				end
				raceEvent:FireClient(player, e)
			end
			if paid[uid] then
				settle(player)
			end
		end
	end

	event.OnServerEvent:Connect(function(player: Player, op: any)
		local uid = player.UserId
		local t = os.clock()
		if t - (last[uid] or 0) < 0.4 then
			return
		end
		last[uid] = t
		if op == "hello" then
			self:hello(uid)
			flag(player)
		elseif op == "quit" then
			local e = self:quit(uid)
			if e then
				event:FireClient(player, e)
			end
		elseif op == "battle" then
			if self.racer:racing(uid) then
				event:FireClient(player, { op = "no", why = "busy" })
				return
			end
			local open, spot, night = meet()
			local e = self:battle(uid, carOf(player), workspace:GetServerTimeNow(), open, spot, night)
			event:FireClient(player, e)
		end
	end)

	local acc, slow = 0, 0
	local shownNight = -1
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		slow += dt
		if slow >= 10 then
			-- Owed pay and ranks (a town that wasn't open yet), and a new night's empty board.
			slow = 0
			for uid in self.records do
				local player = Players:GetPlayerByUserId(uid)
				local rec = self.records[uid]
				if player and (self.owed[uid] or AD.rankOf(rec.rep) > rec.paid or (rec.nova and not rec.novaPaid)) then
					settle(player)
				end
			end
			local _, _, night = meet()
			if night ~= shownNight then
				shownNight = night
				board(night)
				for _, player in Players:GetPlayers() do
					flag(player)
				end
			end
		end
		if acc < 0.1 or (next(self.battles) == nil and next(self.racer.races) == nil) then
			return
		end
		acc = 0
		if next(self.racer.races) ~= nil then
			raceStep()
		end
		if next(self.battles) == nil then
			return
		end
		local cars: { [number]: Car? } = {}
		for uid in self.battles do
			local player = Players:GetPlayerByUserId(uid)
			cars[uid] = if player then carOf(player) else nil
		end
		local _, _, night = meet()
		local out, done = self:step(cars, workspace:GetServerTimeNow(), night)
		for uid, events in out do
			local player = Players:GetPlayerByUserId(uid)
			if player then
				for _, e in events do
					event:FireClient(player, e)
				end
			end
		end
		for _, d in done do
			local uid, pts, won, owlIx = d[1], d[2], d[3], d[4]
			local player = Players:GetPlayerByUserId(uid)
			if not player then
				continue
			end
			local r = self:record(uid)
			local owl = AD.OWLS[owlIx]
			if pts > r.best then
				r.best = pts
				self:write(uid)
			end
			self:submit(uid, player.DisplayName, pts, night)
			board(night)
			if won then
				local got = self:win(uid, night)
				event:FireClient(player, { op = "won", pts = pts, target = owl.target, owl = owlIx, coins = got.coins, xp = got.xp, rep = got.rep, best = r.best })
				settle(player)
			else
				event:FireClient(player, { op = "lost", pts = pts, target = owl.target, owl = owlIx, best = r.best })
			end
			flag(player)
		end
	end)
	return self
end

return Server
