--!strict
-- The story's street races on the server (shared/StoryRace; client/StoryRace draws the rival's
-- car, the rings and the cards). On a race's mission step (shared/Story: "Stop in the box by Jett's
-- car and press RACE"), a player stopped in their car in the start box presses RACE: the countdown
-- starts, then the race. The server keeps the clock from where it sees the car (ten times a second,
-- as server/Phantom): a checkpoint counts when the car's path since the last look passes within
-- StoryRace.RADIUS of it, and the finish time is placed where along that look it crossed. Beat the
-- rival's time and the race is won: its key is marked in the quest state (server/SideQuests mark),
-- which is the flag the step needs, so the mission finishes. A lost race can be raced again at once.
--
--   StoryRace  RemoteEvent  client -> server: ("race", id), ("quit") or ("pass", i, at): drove
--                           through checkpoint i at server time `at` (server/RacePasses)
--                           server -> client: { op = "count", id, goAt } the countdown started
--                                             { op = "cp", i }            checkpoint i passed
--                                             { op = "won", id, ms, rival } beat them (ms: your time)
--                                             { op = "lost", id, ms?, rival } they finished first
--                                             { op = "drift", secs }     a drift duel's drifting so far
--                                             { op = "cancel", why }      "false" (left the box
--                                                before GO), "car", "lost", "warp", "quit"
--                                             { op = "no", why }          RACE that can't start one:
--                                                "box" (not stopped in the box), "car" (on foot)

local env = (getfenv(1) :: any)
local StoryRace = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StoryRace"))
	else (require :: any)("../shared/StoryRace")) :: any
local RacePasses = (if env.game then require((script :: any).Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

local Server = {}
Server.__index = Server

-- How many checkpoints on a racer may be caught up from: a wide corner or a hitch in what the
-- server sees misses one, and the next one passed counts it too. (A checkpoint is at most 280
-- studs on, so nothing's won by it: skipping two is off the course.)
Server.CATCH_UP = 1

-- (fx, fz: the way the car's nose points, flat; vx, vz: the way it's going.)
export type Car = { id: number, x: number, z: number, speed: number, driving: boolean, fx: number?, fz: number?, vx: number?, vz: number? }
type Run = { id: string, goAt: number, next: number, x: number?, z: number?, lastAt: number, lastSeen: number?, drift: number?, told: number? }

-- (byId: the races it runs by id; the story's by default. server/AfterDark runs its rival races
-- with it too.)
function Server.new(byId: { [string]: any }?)
	return setmetatable({ races = {} :: { [number]: Run }, byId = byId or StoryRace.byId }, Server)
end

-- Whether a player is on a race's step: the mission's begun and its step is the one that needs
-- the race's win (progress: quest id -> step).
function Server.onStep(id: string, progress: { [string]: number }, quests: { [string]: any }): boolean
	local r = StoryRace.byId[id]
	if not r then
		return false
	end
	local q = quests[r.quest]
	local p = progress[r.quest] or 0
	local st = q and q.steps[p]
	return st ~= nil and st.needs == StoryRace.key(r)
end

-- RACE from a player (onStep: they're on its step): starts their race, or says why not.
function Server.race(self: any, uid: number, id: string, now: number, onStep: boolean, car: Car?, night: boolean?): { [string]: any }?
	local r = self.byId[id]
	if self.races[uid] or not r or not onStep then
		return nil
	end
	-- (The final race: only after dark, the game's clock.)
	if r.night and not night then
		return { op = "no", why = "night" }
	end
	if not car or not car.driving then
		return { op = "no", why = "car" }
	end
	if not StoryRace.inBox(r, car.x, car.z) or car.speed > StoryRace.STOP then
		return { op = "no", why = "box" }
	end
	local goAt = now + StoryRace.COUNT
	self.races[uid] = { id = id, goAt = goAt, next = 1, x = car.x, z = car.z, lastAt = goAt }
	return { op = "count", id = id, goAt = goAt }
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

-- A checkpoint the player's device says it drove through (server/RacePasses).
function Server.pass(self: any, uid: number, i: any, at: any, now: number)
	local run = self.races[uid]
	local r = run and self.byId[run.id]
	if r and r.kind ~= "drift" then
		RacePasses.report(run, r.cps, StoryRace.RADIUS, i, at, now)
	end
end

-- Where along the look a -> b the car passed nearest point p (0..1), and how near.
local function pass(ax: number, az: number, bx: number, bz: number, px: number, pz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local f = if len2 < 1e-9 then 0 else math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1)
	local cx, cz = ax + dx * f, az + dz * f
	return f, math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
end

-- Whether a car's sliding: going fast enough, and its way of going at least DRIFT_SLIP off its nose.
function Server.sliding(car: Car): boolean
	if car.speed < StoryRace.DRIFT_SPEED or not car.fx or not car.vx then
		return false
	end
	local fl = math.sqrt((car.fx :: number) ^ 2 + (car.fz :: number) ^ 2)
	local vl = math.sqrt((car.vx :: number) ^ 2 + (car.vz :: number) ^ 2)
	if fl < 1e-6 or vl < 1e-6 then
		return false
	end
	local dot = ((car.fx :: number) * (car.vx :: number) + (car.fz :: number) * (car.vz :: number)) / (fl * vl)
	-- (Going forward: a car backing up isn't drifting.)
	return dot > 0 and dot < math.cos(StoryRace.DRIFT_SLIP)
end

-- One look at every racer's car (cars by uid; nil: no character). Returns each racer's events,
-- and the wins as { uid, race id } (the caller marks them).
function Server.step(self: any, cars: { [number]: Car? }, now: number): ({ [number]: { any } }, { { any } })
	local out: { [number]: { any } } = {}
	local wins: { { any } } = {}
	local function send(uid: number, e: { [string]: any })
		out[uid] = out[uid] or {}
		table.insert(out[uid], e)
	end
	for uid, run in self.races do
		local car = cars[uid]
		local r = self.byId[run.id]
		local rival = math.floor(r.time * 1000 + 0.5)
		if not car or not car.driving then
			self.races[uid] = nil
			send(uid, { op = "cancel", why = "car" })
			continue
		end
		if now < run.goAt then
			-- (The countdown: stay in the box.)
			if not StoryRace.inBox(r, car.x, car.z) then
				self.races[uid] = nil
				send(uid, { op = "cancel", why = "false" })
			else
				run.x, run.z = car.x, car.z
			end
			continue
		end
		local px, pz = run.x or car.x, run.z or car.z
		if RacePasses.warped(run, car.x, car.z, now, StoryRace.JUMP) then
			self.races[uid] = nil
			send(uid, { op = "cancel", why = "warp" })
			continue
		end
		-- A drift duel: the seconds the server sees the car sliding, from GO, against the clock.
		if r.kind == "drift" then
			local dt = now - (run.lastSeen or run.goAt)
			if Server.sliding(car) then
				run.drift = (run.drift or 0) + math.min(dt, 0.5)
			end
			run.x, run.z, run.lastSeen = car.x, car.z, now
			local secs = run.drift or 0
			local target = r.target :: number
			if secs >= target then
				self.races[uid] = nil
				send(uid, { op = "won", id = run.id, ms = math.floor(secs * 1000 + 0.5), rival = math.floor(target * 1000 + 0.5) })
				table.insert(wins, { uid, run.id })
			elseif now - run.goAt >= (r.duration :: number) then
				self.races[uid] = nil
				send(uid, { op = "lost", id = run.id, ms = math.floor(secs * 1000 + 0.5), rival = math.floor(target * 1000 + 0.5) })
			elseif now - (run.told or 0) >= 0.5 then
				run.told = now
				send(uid, { op = "drift", secs = math.floor(secs * 10) / 10 })
			end
			continue
		end
		local prevAt = run.lastSeen or run.goAt
		local finished: number? = nil
		while run.next <= #r.cps do
			local f, i = 0, nil :: number?
			for k = run.next, math.min(run.next + Server.CATCH_UP, #r.cps) do
				local cp = r.cps[k]
				local along, d = pass(px, pz, car.x, car.z, cp[1], cp[3])
				-- (Made up only by one driven through the way the course goes: where it comes back down
				-- the same road, the one across from you isn't the next.)
				local onward = k == run.next or (car.x - px) * cp[4] + (car.z - pz) * cp[5] > 0
				if d <= StoryRace.RADIUS and onward then
					f, i = along, k
					break
				end
			end
			if not i then
				break
			end
			run.next = i
			run.lastAt = now
			if run.next == #r.cps then
				finished = prevAt + (now - prevAt) * f - run.goAt
				run.next += 1
				break
			end
			send(uid, { op = "cp", i = run.next })
			run.next += 1
		end
		-- (And the ones the player's own device reported.)
		while run.next < RacePasses.reached(run, r.cps) do
			run.lastAt = now
			send(uid, { op = "cp", i = run.next })
			run.next += 1
		end
		run.x, run.z, run.lastSeen = car.x, car.z, now
		finished = RacePasses.finish(run, r.cps, car.x, car.z, now, finished)
		if finished then
			self.races[uid] = nil
			local ms = math.floor(finished * 1000 + 0.5)
			if finished <= r.time then
				send(uid, { op = "won", id = run.id, ms = ms, rival = rival })
				table.insert(wins, { uid, run.id })
			else
				send(uid, { op = "lost", id = run.id, ms = ms, rival = rival })
			end
			continue
		end
		-- The rival's across the line first (a moment's grace for the look's gap): lost.
		if RacePasses.pending(run, r.cps, now) then
			continue
		end
		if now - run.goAt > r.time + RacePasses.grace(run, now) then
			self.races[uid] = nil
			send(uid, { op = "lost", id = run.id, rival = rival })
			continue
		end
		if now - run.lastAt > StoryRace.LOST then
			self.races[uid] = nil
			send(uid, { op = "cancel", why = "lost" })
		end
	end
	return out, wins
end

function Server.start(remotes: Instance, sideQuests: any)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Quests = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SideQuests")) :: any

	local self = Server.new()
	local event = Instance.new("RemoteEvent")
	event.Name = "StoryRace"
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
		local look = root.CFrame.LookVector
		return { id = player.UserId, x = p.X, z = p.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude, driving = player:GetAttribute("Driving") == true, fx = look.X, fz = look.Z, vx = v.X, vz = v.Z }
	end

	event.OnServerEvent:Connect(function(player: Player, op: any, id: any, at: any)
		local uid = player.UserId
		if op == "pass" then
			self:pass(uid, id, at, workspace:GetServerTimeNow())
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
		if op ~= "race" or type(id) ~= "string" then
			return
		end
		local p = sideQuests.progress[uid]
		if not p then
			return
		end
		local night = false
		pcall(function()
			local clock = require(game:GetService("ReplicatedStorage").Shared.Game.clock) :: any
			night = clock.isNight(DateTime.now().UnixTimestampMillis) == true
		end)
		local e = self:race(uid, id, workspace:GetServerTimeNow(), Server.onStep(id, p, Quests.byId), carOf(player), night)
		if e then
			event:FireClient(player, e)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self:leave(player.UserId)
		last[player.UserId] = nil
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
		for _, w in wins do
			local r = StoryRace.byId[w[2]]
			sideQuests:mark(w[1], StoryRace.key(r), 1)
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
