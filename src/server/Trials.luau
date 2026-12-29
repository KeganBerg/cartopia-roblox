--!strict
-- The time trial: a half-mile street race down Park Street in downtown Velora (shared/
-- TrialRoutes, shared/Metro.RACE). Drivers stop their cars in the start box behind the start arch;
-- once two are in it (Kegan, 2026-12-15), or one has waited there alone for the route's `solo`
-- seconds, a countdown begins (others stopping in the box before GO join, up to the route's `most`),
-- then they race through the glowing checkpoints to the finish arch. Places go by who crosses the finish first; every finisher's time goes on the all-time
-- board. Score only: no money, gems or XP.
--
-- The server keeps the time, from where it sees each car (ten times a second), so a time can't be
-- made up on the client. A checkpoint counts when the car's path since the last look passes within
-- TrialRoutes.RADIUS of it, and the finish time is placed where along that step the car crossed
-- it, so times aren't rounded to the tick.
--
-- Boards: each route's best times this server (memory) and all time (an OrderedDataStore
-- "TrialBest_v1_<route>", ms, lowest first; names in "TrialNames_v1"). Without DataStores (the
-- tests) everything lives in memory.
--
-- Remote (in ReplicatedStorage.Cartopia; Trials.start):
--   Trial  RemoteEvent  server -> client: (event) with event.op one of
--            "wait"  { route, have, need, soloAt } in the start box, waiting for more drivers (soloAt:
--                                      server time, s, a lone driver's own countdown starts)
--            "unwait" { route }                   left the start box
--            "count" { route, goAt, points, of }  the countdown started (goAt: server time, s)
--            "go"    { route, startAt, n }        the clock is running
--            "cp"    { route, i, n, ms }          checkpoint i of n passed, ms into the run
--            "done"  { route, race, ms, place, of, best, pb, first, allPlace, allTime, server, all }
--                    finished (place of `of` in this race; server: this race's finishers, all:
--                    the all-time board; rows { name, ms, place, me })
--            "cancel" { route, why }   "false" (left the box before GO), "car", "lost", "warp",
--                                      "quit", "few" (the other driver left before GO)
--          client -> server: ("quit") or ("pass", i, at): drove through checkpoint i at server time
--                            `at` (server/RacePasses)

local TrialRoutes = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrialRoutes"))
	else (require :: any)("../shared/TrialRoutes")) :: any
local RacePasses = (if (getfenv(1) :: any).game then require((script :: any).Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

local Trials = {}
Trials.__index = Trials

Trials.COUNT = 5 -- seconds of countdown (the last three are the big 3-2-1)
Trials.STOP = 10 -- a car going slower than this (studs a second) in the start box is waiting in it
Trials.LOST = 60 -- seconds without reaching the next checkpoint: the run is called off
Trials.JUMP = 400 -- studs in one look: a warp or respawn, not driving
Trials.FASTEST = 105 * 1.15 -- studs a second no car can average (CarFeel top speed x boost, and some)
Trials.TOP = 10 -- rows on a board
local FRESH = 60

export type Backend = { ordered: (name: string) -> any, plain: (name: string) -> any }
export type Row = { id: number, name: string, ms: number, place: number }
-- One car as the server sees it this look.
export type Car = { id: number, name: string, x: number, z: number, speed: number, driving: boolean }
type Heat = {
	route: string,
	goAt: number,
	racers: { [number]: Run },
	finished: { { id: number, name: string, ms: number, place: number } },
	of: number, -- how many started (at GO) or are counting down
	need: number, -- how many the countdown needs (1: a driver racing the clock)
}
type Run = { phase: string, next: number, lastAt: number, goAt: number?, x: number?, z: number? }
type Racer = { x: number?, z: number?, at: number?, heat: Heat?, waiting: string?, have: number?, since: number?, clear: { [string]: boolean } }

export type Trials = typeof(setmetatable(
	{} :: {
		backend: Backend?,
		pitch: number,
		gates: { [string]: any },
		points: { [string]: { any } },
		lists: { [string]: { any } }, -- the same, as server/RacePasses reads them
		players: { [number]: Racer },
		heats: { Heat },
		best: { [string]: { [number]: { name: string, ms: number } } }, -- this server
		mem: { [string]: { [number]: number } }, -- all time, without DataStores
		names: { [number]: string },
		pbs: { [string]: number },
		cache: { [string]: { at: number, rows: { Row } } },
	},
	Trials
))

-- backend: DataStores, or nil for memory; pitch: World.PITCH.
function Trials.new(backend: Backend?, pitch: number): Trials
	local self = setmetatable({ backend = backend, pitch = pitch, gates = {}, points = {}, lists = {}, players = {}, heats = {}, best = {}, mem = {}, names = {}, pbs = {}, cache = {} }, Trials)
	for _, r in TrialRoutes.LIST do
		self.gates[r.id] = TrialRoutes.start(r, pitch)
		self.points[r.id] = TrialRoutes.checkpoints(r, pitch)
		self.best[r.id] = {}
	end
	self:setHeights(function(_x: number, _z: number): number
		return 0
	end)
	return self
end

-- Sets each checkpoint's height: the route's road top where it has one (the city's streets are
-- built on the clients, so a ray from the server wouldn't find them), else the ground under it.
function Trials.setHeights(self: Trials, heightAt: (x: number, z: number) -> number)
	for id, list in self.points do
		local route = TrialRoutes.get(id)
		local y = route and route.y
		for _, p in list do
			p.y = y or heightAt(p.x, p.z)
		end
		local g = self.gates[id]
		g.y = y or heightAt(g.x, g.z)
	end
end

function Trials._player(self: Trials, userId: number): Racer
	local p = self.players[userId]
	if not p then
		p = { clear = {} }
		self.players[userId] = p
	end
	return p
end

-- The route a player is racing (or counting down to), if any.
function Trials.running(self: Trials, userId: number): string?
	local p = self.players[userId]
	return if p and p.heat then p.heat.route else nil
end

local function push(out: { [number]: { any } }, id: number, e: any)
	local list = out[id]
	if not list then
		list = {}
		out[id] = list
	end
	table.insert(list, e)
end

local function count(t: { [number]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- Takes a player out of their heat (why: the cancel's reason). They can't start again till they've
-- left the start box.
function Trials._drop(self: Trials, userId: number, why: string, out: { [number]: { any } })
	local p = self.players[userId]
	local heat = p and p.heat
	if not p or not heat then
		return
	end
	heat.racers[userId] = nil
	p.heat = nil
	p.clear[heat.route] = true
	push(out, userId, { op = "cancel", route = heat.route, why = why })
end

local function inRun(points: { any }, run: Run, px: number, pz: number, pat: number, x: number, z: number, now: number, goAt: number): (string?, number?)
	-- Every checkpoint passed this step (more than one on a short gap at speed): "cp" or "finish",
	-- with when (ms after GO), placed where along the step the car came closest.
	while run.next <= #points do
		local c = points[run.next]
		if not TrialRoutes.passed(px, pz, x, z, c.x, c.z, TrialRoutes.RADIUS) then
			break
		end
		local vx, vz = x - px, z - pz
		local len2 = vx * vx + vz * vz
		local f = if len2 > 1e-9 then math.clamp(((c.x - px) * vx + (c.z - pz) * vz) / len2, 0, 1) else 1
		local at = math.max(pat, goAt) + (now - math.max(pat, goAt)) * f
		local ms = math.floor((at - goAt) * 1000 + 0.5)
		run.lastAt = now
		if run.next == #points then
			return "finish", ms
		end
		run.next += 1
		return "cp", ms
	end
	return nil, nil
end

-- A route's checkpoints as server/RacePasses reads them.
function Trials._cps(self: Trials, route: string): { any }
	local out = self.lists[route]
	if not out then
		out = {}
		for _, c in self.points[route] do
			table.insert(out, { c.x, 0, c.z })
		end
		self.lists[route] = out
	end
	return out
end

-- A checkpoint the player's device says it drove through (server/RacePasses).
function Trials.pass(self: Trials, userId: number, i: any, at: any, now: number)
	local p = self.players[userId]
	local heat = p and p.heat
	local run = heat and heat.racers[userId]
	if heat and run and run.phase == "run" then
		RacePasses.report(run, self:_cps(heat.route), TrialRoutes.RADIUS, i, at, now)
	end
end

-- One look at every car in the server (Car: where it is, how fast, whether they're driving) at
-- server time `now` (s). Returns the events to send, by player; a finish comes as { op = "finish",
-- route, ms, place, of, rows } for Trials:finish to record and turn into "done".
function Trials.step(self: Trials, cars: { Car }, now: number): { [number]: { any } }
	local out: { [number]: { any } } = {}
	-- First the racers.
	for _, car in cars do
		local p = self:_player(car.id)
		local px, pz, pat = p.x, p.z, p.at
		p.x, p.z, p.at = car.x, car.z, now
		local heat = p.heat
		if not heat then
			continue
		end
		local route = TrialRoutes.get(heat.route)
		local run = heat.racers[car.id]
		if not car.driving then
			self:_drop(car.id, "car", out)
			continue
		end
		local warped = if run.phase == "run"
			then RacePasses.warped(run, car.x, car.z, now, Trials.JUMP)
			else px ~= nil and pz ~= nil and (car.x - px) ^ 2 + (car.z - pz) ^ 2 > Trials.JUMP ^ 2
		run.x, run.z = car.x, car.z
		if warped then
			self:_drop(car.id, "warp", out)
			continue
		end
		if run.phase == "count" then
			if now < heat.goAt then
				if not TrialRoutes.inBox(route, car.x, car.z) then
					self:_drop(car.id, "false", out)
				end
				continue
			end
			run.phase = "run"
			run.lastAt = heat.goAt
			run.goAt = heat.goAt
			push(out, car.id, { op = "go", route = heat.route, startAt = heat.goAt, n = #self.points[heat.route] })
		end
		if not (px and pz and pat) then
			continue
		end
		local points = self.points[heat.route]
		local cps = self:_cps(heat.route)
		local seen: number? = nil
		while true do
			local what, ms = inRun(points, run, px :: number, pz :: number, pat :: number, car.x, car.z, now, heat.goAt)
			if not what then
				break
			end
			if what == "finish" then
				seen = (ms :: number) / 1000
				break
			end
			push(out, car.id, { op = "cp", route = heat.route, i = run.next - 1, n = #points, ms = ms })
		end
		-- (And the ones the player's own device reported: server/RacePasses.)
		while run.next < RacePasses.reached(run, cps) do
			run.lastAt = now
			run.next += 1
			push(out, car.id, { op = "cp", route = heat.route, i = run.next - 1, n = #points, ms = math.floor((now - heat.goAt) * 1000 + 0.5) })
		end
		local secs = RacePasses.finish(run, cps, car.x, car.z, now, seen)
		if secs then
			local ms = math.floor(secs * 1000 + 0.5)
			heat.racers[car.id] = nil
			p.heat = nil
			p.clear[heat.route] = true
			local fastest = TrialRoutes.length(route, self.pitch) / Trials.FASTEST * 1000
			if ms < fastest then
				push(out, car.id, { op = "cancel", route = heat.route, why = "warp" })
			else
				local place = RacePasses.rank(heat.finished, { id = car.id, name = car.name, ms = ms, place = 0 })
				local rows = {}
				for _, f in heat.finished do
					table.insert(rows, { name = f.name, ms = f.ms, place = f.place, me = f.id == car.id })
				end
				push(out, car.id, { op = "finish", route = heat.route, ms = ms, place = place, of = heat.of, rows = rows })
			end
		end
		if p.heat and now - run.lastAt > Trials.LOST and not RacePasses.pending(run, cps, now) then
			self:_drop(car.id, "lost", out)
		end
	end

	-- A countdown left with too few drivers stops: the rest wait again.
	for _, heat in self.heats do
		local left = count(heat.racers)
		if now < heat.goAt and left < heat.need then
			for id, _ in heat.racers do
				heat.racers[id] = nil
				local p = self.players[id]
				if p then
					p.heat = nil
					p.waiting, p.since = nil, nil
				end
				push(out, id, { op = "cancel", route = heat.route, why = "few" })
			end
		elseif now < heat.goAt then
			heat.of = left -- (one who left before GO wasn't in the race)
		end
	end
	for k = #self.heats, 1, -1 do
		if next(self.heats[k].racers) == nil then
			table.remove(self.heats, k)
		end
	end

	-- Then the start boxes: who's stopped in one, waiting.
	for _, route in TrialRoutes.LIST do
		local waiting: { Car } = {}
		for _, car in cars do
			local p = self.players[car.id]
			if not p or p.heat then
				continue
			end
			local inside = TrialRoutes.inBox(route, car.x, car.z)
			if p.clear[route.id] and not inside then
				p.clear[route.id] = nil -- (left the box: can start again)
			end
			if inside and car.driving and car.speed <= Trials.STOP and not p.clear[route.id] then
				table.insert(waiting, car)
			elseif p.waiting == route.id then
				p.waiting, p.have, p.since = nil, nil, nil
				push(out, car.id, { op = "unwait", route = route.id })
			end
		end
		table.sort(waiting, function(a, b)
			return a.id < b.id
		end)
		-- Join a countdown that's still a second or more from GO, while it has room.
		local open: Heat? = nil
		for _, heat in self.heats do
			if heat.route == route.id and now < heat.goAt - 1 and count(heat.racers) < route.most then
				open = heat
			end
		end
		-- (Nobody else came: a driver alone in the box long enough races the clock.)
		local since = if #waiting == 1 then (self.players[waiting[1].id] :: Racer).since else nil
		local solo = since ~= nil and now - since >= route.solo
		if not open and (#waiting >= route.need or solo) then
			local fresh: Heat = { route = route.id, goAt = now + Trials.COUNT, racers = {}, finished = {}, of = 0, need = if solo then 1 else route.need }
			table.insert(self.heats, fresh)
			open = fresh
		end
		local heat = open
		local pts = {}
		for _, c in self.points[route.id] do
			table.insert(pts, { c.x, c.y or 0, c.z, c.dx, c.dz })
		end
		local joined: { number } = {}
		for _, car in waiting do
			local p = self.players[car.id] :: Racer
			if heat and count(heat.racers) < route.most then
				heat.racers[car.id] = { phase = "count", next = 1, lastAt = now }
				p.heat = heat
				p.waiting, p.have, p.since = nil, nil, nil
				table.insert(joined, car.id)
			end
		end
		if heat then
			heat.of = math.max(heat.of, count(heat.racers))
			for _, id in joined do
				push(out, id, { op = "count", route = route.id, goAt = heat.goAt, points = pts, of = heat.of })
			end
		end
		-- The rest wait (told again whenever how many are waiting changes).
		local still = 0
		for _, car in waiting do
			if not (self.players[car.id] :: Racer).heat then
				still += 1
			end
		end
		for _, car in waiting do
			local p = self.players[car.id] :: Racer
			if not p.heat and (p.waiting ~= route.id or p.have ~= still) then
				p.waiting, p.have = route.id, still
				p.since = p.since or now
				local soloAt = if still == 1 then (p.since :: number) + route.solo else nil
				push(out, car.id, { op = "wait", route = route.id, have = still, need = route.need, soloAt = soloAt })
			end
		end
	end
	return out
end

-- The player pressed quit (or LEAVE RACE).
function Trials.quit(self: Trials, userId: number): { any }
	local out: { [number]: { any } } = {}
	self:_drop(userId, "quit", out)
	return out[userId] or {}
end

function Trials.leave(self: Trials, userId: number)
	local p = self.players[userId]
	if p and p.heat then
		p.heat.racers[userId] = nil
	end
	self.players[userId] = nil
end

function Trials._board(route: string): string
	return `TrialBest_v1_{route}`
end

-- A player's all-time best on a route (ms), or nil.
function Trials.pb(self: Trials, userId: number, route: string): number?
	local key = `{route}:{userId}`
	if self.pbs[key] then
		return self.pbs[key]
	end
	local b = self.backend
	local v: any = nil
	if not b then
		v = (self.mem[route] or {})[userId]
	else
		local ok, got = pcall(function()
			return b.ordered(Trials._board(route)):GetAsync(tostring(userId))
		end)
		v = if ok then got else nil
	end
	if type(v) == "number" and v > 0 then
		self.pbs[key] = v
		return v
	end
	return nil
end

-- The top rows of a route's all-time board, fastest first (cached a minute).
function Trials.allTime(self: Trials, route: string, now: number): { Row }
	local c = self.cache[route]
	if c and now - c.at < FRESH then
		return c.rows
	end
	local entries: { { id: number, ms: number } } = {}
	local b = self.backend
	if not b then
		for id, ms in (self.mem[route] or {}) :: { [number]: number } do
			table.insert(entries, { id = id, ms = ms })
		end
		table.sort(entries, function(a, d)
			if a.ms ~= d.ms then
				return a.ms < d.ms
			end
			return a.id < d.id
		end)
	else
		local ok, page = pcall(function()
			return b.ordered(Trials._board(route)):GetSortedAsync(true, Trials.TOP):GetCurrentPage()
		end)
		if ok and page then
			for _, e in page do
				local id = tonumber(e.key)
				if id and type(e.value) == "number" and e.value > 0 then
					table.insert(entries, { id = id, ms = e.value })
				end
			end
		end
	end
	local rows: { Row } = {}
	for i, e in entries do
		if i > Trials.TOP then
			break
		end
		local name: string? = self.names[e.id]
		if not name and b then
			local ok, got = pcall(function()
				return b.plain("TrialNames_v1"):GetAsync(tostring(e.id))
			end)
			name = if ok and type(got) == "string" then got else nil
			if name then
				self.names[e.id] = name
			end
		end
		table.insert(rows, { id = e.id, name = name or "Driver", ms = e.ms, place = i })
	end
	self.cache[route] = { at = now, rows = rows }
	return rows
end

-- This server's board for a route, fastest first.
function Trials.serverBoard(self: Trials, route: string): { Row }
	local rows: { Row } = {}
	for id, e in (self.best[route] or {}) :: { [number]: { name: string, ms: number } } do
		table.insert(rows, { id = id, name = e.name, ms = e.ms, place = 0 })
	end
	table.sort(rows, function(a, d)
		if a.ms ~= d.ms then
			return a.ms < d.ms
		end
		return a.id < d.id
	end)
	while #rows > Trials.TOP do
		table.remove(rows)
	end
	for i, r in rows do
		r.place = i
	end
	return rows
end

-- Records a finished run and returns the "done" event: the time, the player's best, whether it's a
-- new best, and both boards.
function Trials.finish(self: Trials, userId: number, name: string, route: string, ms: number, now: number): any
	local mine = self.best[route][userId]
	if not mine or ms < mine.ms then
		self.best[route][userId] = { name = name, ms = ms }
	end
	local prev = self:pb(userId, route)
	local pb = prev == nil or ms < prev
	if pb then
		self.pbs[`{route}:{userId}`] = ms
		self.names[userId] = name
		local b = self.backend
		if not b then
			self.mem[route] = self.mem[route] or {}
			self.mem[route][userId] = ms
		else
			pcall(function()
				b.ordered(Trials._board(route)):UpdateAsync(tostring(userId), function(old: any): number?
					if type(old) == "number" and old > 0 and old <= ms then
						return nil
					end
					return ms
				end)
			end)
			pcall(function()
				b.plain("TrialNames_v1"):SetAsync(tostring(userId), name)
			end)
		end
		-- The asker sees their own new time on the board at once.
		local c = self.cache[route]
		if c then
			local rows = table.clone(c.rows)
			for i = #rows, 1, -1 do
				if rows[i].id == userId then
					table.remove(rows, i)
				end
			end
			table.insert(rows, { id = userId, name = name, ms = ms, place = 0 })
			table.sort(rows, function(a, d)
				return a.ms < d.ms
			end)
			while #rows > Trials.TOP do
				table.remove(rows)
			end
			for i, r in rows do
				r.place = i
			end
			self.cache[route] = { at = c.at, rows = rows }
		end
	end
	local function view(rows: { Row }): ({ any }, number?)
		local out: { any }, place: number? = {}, nil
		for _, r in rows do
			table.insert(out, { name = r.name, ms = r.ms, place = r.place, me = r.id == userId })
			if r.id == userId then
				place = r.place
			end
		end
		return out, place
	end
	local server = view(self:serverBoard(route))
	local all, place = view(self:allTime(route, now))
	return {
		op = "done",
		route = route,
		ms = ms,
		best = if pb then ms else prev,
		pb = pb,
		first = prev == nil,
		place = place,
		server = server,
		all = all,
	}
end

-- A race's "done" event: Trials:finish's record (the player's best, the all-time board) with the
-- race's own place, how many raced and this race's finishers (e: the step's "finish").
function Trials.raceDone(done: any, e: any): any
	done.allPlace = done.place
	done.place = e.place
	done.of = e.of
	done.server = e.rows
	done.race = true
	done.allTime = true
	return done
end

-- ---------- In Roblox ----------

-- Builds the start gates and boards, and runs the trials for every player in the server. remotes:
-- ReplicatedStorage.Cartopia; world: Workspace.World (server/World), for the ground's height.
function Trials.start(remotes: Instance, world: Instance, pitch: number)
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore")) :: any)
	local RunService = game:GetService("RunService")
	local Gates = require(script.Parent.TrialGates) :: any
	local QuestHooks = require(script.Parent.QuestHooks) :: any

	local self = Trials.new({
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
	}, pitch)

	local roadTop = world:GetAttribute("RoadTop")
	local base = if type(roadTop) == "number" then roadTop else -0.5
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { world, workspace.Terrain }
	self:setHeights(function(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -1200, 0), params)
		return if hit then hit.Position.Y else base
	end)

	local remote = Instance.new("RemoteEvent")
	remote.Name = "Trial"
	remote.Parent = remotes

	local folder = Instance.new("Folder")
	folder.Name = "Trials"
	folder.Parent = workspace
	local boards: { [string]: any } = {}
	for _, r in TrialRoutes.LIST do
		boards[r.id] = Gates.build(folder, r, self.gates[r.id], pitch)
	end
	-- The gates' boards: the all-time top times, refreshed every minute.
	task.spawn(function()
		while true do
			for _, r in TrialRoutes.LIST do
				local ok, rows = pcall(function()
					return self:allTime(r.id, os.clock())
				end)
				if ok then
					Gates.show(boards[r.id], rows)
				end
			end
			task.wait(FRESH)
		end
	end)

	local function send(player: Player, events: { any })
		for _, e in events do
			if e.op == "finish" then
				-- The DataStore calls yield; the next tick carries on meanwhile.
				-- A finished trial counts for the world quests (shared/WorldQuests).
				QuestHooks.count(player.UserId, "trialsDone", 1)
				-- ...and, against other drivers, for the player's crew, as a race.
				if e.of > 1 then
					QuestHooks.crewAct(player.UserId, "trial")
				end
				task.spawn(function()
					local done = Trials.raceDone(self:finish(player.UserId, player.DisplayName, e.route, e.ms, os.clock()), e)
					if player.Parent then
						remote:FireClient(player, done)
					end
					Gates.show(boards[e.route], self:allTime(e.route, os.clock()))
				end)
			else
				remote:FireClient(player, e)
			end
		end
	end

	remote.OnServerEvent:Connect(function(player: Player, op: any, i: any, at: any)
		if op == "pass" then
			self:pass(player.UserId, i, at, workspace:GetServerTimeNow())
		elseif op == "quit" then
			send(player, self:quit(player.UserId))
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		self:leave(player.UserId)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = workspace:GetServerTimeNow()
		local cars: { Car } = {}
		local byId: { [number]: Player } = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			byId[player.UserId] = player
			if not root then
				if self.players[player.UserId] then
					table.insert(cars, { id = player.UserId, name = player.DisplayName, x = 0, z = 0, speed = 0, driving = false })
				end
				continue
			end
			local p = root.Position
			local v = root.AssemblyLinearVelocity
			local driving = player:GetAttribute("Driving") == true
			table.insert(cars, { id = player.UserId, name = player.DisplayName, x = p.X, z = p.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude, driving = driving })
		end
		for id, events in self:step(cars, now) do
			local player = byId[id]
			if player then
				send(player, events)
			end
		end
	end)
	return self
end

return Trials
