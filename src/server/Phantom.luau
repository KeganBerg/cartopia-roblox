--!strict
-- The Phantom of the Highway's races on the server (shared/Phantom; client/Phantom draws the pale
-- car, the rings and the cards). At midnight, on one of the secret's race steps, a player stopped
-- in their car in the start box by Danny's memorial flashes their lights: the countdown starts,
-- then the race. The server keeps the clock from where it sees the car (ten times a second, as
-- server/Trials): a checkpoint counts when the car's path since the last look passes within
-- Phantom.RADIUS of it, and the finish time is placed where along that step it crossed. Beat the
-- Phantom's time (Phantom.ROUTES[k].time) and the race is won: its key and tonight's night are
-- marked in the quest's state (server/SideQuests mark: saved with their quests), which lets the
-- step finish. One win a night; a lost race can be flashed for again till dawn.
--
--   Phantom  RemoteEvent  client -> server: ("flash") or ("quit")
--                         server -> client: { op = "count", k, goAt } the countdown started
--                                           { op = "cp", i }           checkpoint i passed
--                                           { op = "won", k, ms, ghost } beat it (ms: your time)
--                                           { op = "lost", k, ms?, ghost } it finished first
--                                           { op = "cancel", why }      "false" (left the box
--                                              before GO), "car", "lost", "warp", "quit"
--                                           { op = "no", why }          a flash that can't start
--                                              one: "night" (not midnight), "won" (won tonight),
--                                              "box" (not stopped in the box), "car" (on foot)

local env = (getfenv(1) :: any)
local Phantom = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Phantom"))
	else (require :: any)("../shared/Phantom")) :: any
local RacePasses = (if env.game then require((script :: any).Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

local Server = {}
Server.__index = Server

export type Car = { id: number, x: number, z: number, speed: number, driving: boolean }
export type Ctx = { step: number, midnight: boolean, night: number, wonNight: number?, car: Car? }
type Race = { k: number, goAt: number, next: number, x: number?, z: number?, lastAt: number, lastSeen: number? }

function Server.new()
	return setmetatable({ races = {} :: { [number]: Race } }, Server)
end

-- A checkpoint the player's device says it drove through (server/RacePasses).
function Server.pass(self: any, uid: number, i: any, at: any, now: number)
	local race = self.races[uid]
	if race then
		RacePasses.report(race, Phantom.ROUTES[race.k].cps, Phantom.RADIUS, i, at, now)
	end
end

-- A flash from a player: starts their race, or says why not. Returns the event for them.
function Server.flash(self: any, uid: number, now: number, ctx: Ctx): { [string]: any }?
	if self.races[uid] then
		return nil
	end
	local k = Phantom.raceFor(ctx.step)
	if not k then
		return nil
	end
	if not ctx.midnight then
		return { op = "no", why = "night" }
	end
	if ctx.wonNight and ctx.wonNight >= ctx.night then
		return { op = "no", why = "won" }
	end
	local car = ctx.car
	if not car or not car.driving then
		return { op = "no", why = "car" }
	end
	if not Phantom.inBox(car.x, car.z) or car.speed > Phantom.STOP then
		return { op = "no", why = "box" }
	end
	local goAt = now + Phantom.COUNT
	self.races[uid] = { k = k, goAt = goAt, next = 1, x = car.x, z = car.z, lastAt = goAt }
	return { op = "count", k = k, goAt = goAt }
end

function Server.quit(self: any, uid: number): { [string]: any }?
	if self.races[uid] then
		self.races[uid] = nil
		return { op = "cancel", why = "quit" }
	end
	return nil
end

function Server.leave(self: any, uid: number)
	self.races[uid] = nil
end

function Server.racing(self: any, uid: number): boolean
	return self.races[uid] ~= nil
end

-- Where along the step a -> b the car passed nearest point p (0..1), and how near.
local function pass(ax: number, az: number, bx: number, bz: number, px: number, pz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local f = if len2 < 1e-9 then 0 else math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1)
	local cx, cz = ax + dx * f, az + dz * f
	return f, math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
end

-- One look at every racer's car (cars by uid; nil: no character). Returns each racer's events,
-- and the wins as { uid, k } (the caller marks them).
function Server.step(self: any, cars: { [number]: Car? }, now: number): ({ [number]: { any } }, { { number } })
	local out: { [number]: { any } } = {}
	local wins: { { number } } = {}
	local function send(uid: number, e: { [string]: any })
		out[uid] = out[uid] or {}
		table.insert(out[uid], e)
	end
	for uid, race in self.races do
		local car = cars[uid]
		local route = Phantom.ROUTES[race.k]
		if not car or not car.driving then
			self.races[uid] = nil
			send(uid, { op = "cancel", why = "car" })
			continue
		end
		if now < race.goAt then
			-- (The countdown: stay in the box.)
			if not Phantom.inBox(car.x, car.z) then
				self.races[uid] = nil
				send(uid, { op = "cancel", why = "false" })
			else
				race.x, race.z = car.x, car.z
			end
			continue
		end
		local px, pz = race.x or car.x, race.z or car.z
		if RacePasses.warped(race, car.x, car.z, now, Phantom.JUMP) then
			self.races[uid] = nil
			send(uid, { op = "cancel", why = "warp" })
			continue
		end
		-- (This look's step from where the car was: the checkpoints it passed on the way.)
		local prevAt = race.lastSeen or race.goAt
		local finished: number? = nil
		while race.next <= #route.cps do
			local cp = route.cps[race.next]
			local f, d = pass(px, pz, car.x, car.z, cp[1], cp[3])
			if d > Phantom.RADIUS then
				break
			end
			race.lastAt = now
			if race.next == #route.cps then
				finished = prevAt + (now - prevAt) * f - race.goAt
				race.next += 1
				break
			end
			send(uid, { op = "cp", i = race.next })
			race.next += 1
		end
		-- (And the ones the player's own device reported.)
		while race.next < RacePasses.reached(race, route.cps) do
			race.lastAt = now
			send(uid, { op = "cp", i = race.next })
			race.next += 1
		end
		race.x, race.z, race.lastSeen = car.x, car.z, now
		finished = RacePasses.finish(race, route.cps, car.x, car.z, now, finished)
		if finished then
			self.races[uid] = nil
			local ms = math.floor(finished * 1000 + 0.5)
			if finished <= route.time then
				send(uid, { op = "won", k = race.k, ms = ms, ghost = math.floor(route.time * 1000 + 0.5) })
				table.insert(wins, { uid, race.k })
			else
				send(uid, { op = "lost", k = race.k, ms = ms, ghost = math.floor(route.time * 1000 + 0.5) })
			end
			continue
		end
		-- The Phantom's across the line first (a moment's grace for the look's gap): lost.
		if RacePasses.pending(race, route.cps, now) then
			continue
		end
		if now - race.goAt > route.time + RacePasses.grace(race, now) then
			self.races[uid] = nil
			send(uid, { op = "lost", k = race.k, ghost = math.floor(route.time * 1000 + 0.5) })
			continue
		end
		if now - race.lastAt > Phantom.LOST then
			self.races[uid] = nil
			send(uid, { op = "cancel", why = "lost" })
		end
	end
	return out, wins
end

function Server.start(remotes: Instance, sideQuests: any)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Quests = require(Shared:WaitForChild("SideQuests")) :: any
	local Lantern = require(Shared:WaitForChild("Lantern")) :: any
	local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any

	local self = Server.new()
	local event = Instance.new("RemoteEvent")
	event.Name = "Phantom"
	event.Parent = remotes
	local last: { [number]: number } = {}

	local function carOf(player: Player): Car?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local p = root.Position
		local v = root.AssemblyLinearVelocity
		return { id = player.UserId, x = p.X, z = p.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude, driving = player:GetAttribute("Driving") == true }
	end

	event.OnServerEvent:Connect(function(player: Player, op: any, i: any, at: any)
		local uid = player.UserId
		if op == "pass" then
			self:pass(uid, i, at, workspace:GetServerTimeNow())
			return
		end
		local t = os.clock()
		if t - (last[uid] or 0) < 0.5 then
			return
		end
		last[uid] = t
		if op == "quit" then
			local e = self:quit(uid)
			if e then
				event:FireClient(player, e)
			end
			return
		end
		if op ~= "flash" then
			return
		end
		local p = sideQuests.progress[uid]
		local st = sideQuests.state[uid] or {}
		if not p then
			return
		end
		local ms = DateTime.now().UnixTimestampMillis
		local e = self:flash(uid, workspace:GetServerTimeNow(), {
			step = p.phantom or 0,
			midnight = clock.isNight(ms) and Lantern.midnight(clock.dayPhase(ms)),
			night = Quests.nightId(ms),
			wonNight = st[Phantom.NIGHT_KEY],
			car = carOf(player),
		})
		if e then
			event:FireClient(player, e)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self:leave(player.UserId)
		last[player.UserId] = nil
	end)

	-- The night of each player's last win, for their screen (client/Phantom: no waiting car
	-- once it's beaten tonight).
	task.spawn(function()
		while true do
			task.wait(3)
			for _, player in Players:GetPlayers() do
				local st = sideQuests.state[player.UserId]
				local n = st and st[Phantom.NIGHT_KEY]
				if player:GetAttribute("PhantomNight") ~= n then
					player:SetAttribute("PhantomNight", n)
				end
			end
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 or next(self.races) == nil then
			return
		end
		acc = 0
		local cars: { [number]: Car? } = {}
		for uid in self.races do
			local player = Players:GetPlayerByUserId(uid)
			cars[uid] = if player then carOf(player) else nil
		end
		local out, wins = self:step(cars, workspace:GetServerTimeNow())
		local night = Quests.nightId(DateTime.now().UnixTimestampMillis)
		for _, w in wins do
			sideQuests:mark(w[1], Phantom.KEYS[w[2]], 1)
			sideQuests:mark(w[1], Phantom.NIGHT_KEY, night)
		end
		for uid, events in out do
			local player = Players:GetPlayerByUserId(uid)
			if player then
				for _, e in events do
					event:FireClient(player, e)
				end
			end
		end
	end)
	return self
end

return Server
