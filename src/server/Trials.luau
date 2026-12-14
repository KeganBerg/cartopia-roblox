--!strict
-- Time trials on the shared world's roads. Each route (shared/TrialRoutes) has a start gate; a
-- player who stops their car under it gets a 3-2-1 countdown, then drives through the glowing
-- checkpoints in order to the finish. Times are score only: they win no money, gems or XP.
--
-- The server keeps the time, from where it sees each car (tick, ten times a second), so a time
-- can't be made up on the client. A checkpoint counts when the car's path since the last tick
-- passes within TrialRoutes.RADIUS of it, and the finish time is placed where along that step the
-- car crossed it, so times aren't rounded to the tick.
--
-- Boards: each route's best times this server (memory) and all time (an OrderedDataStore
-- "TrialBest_v1_<route>", ms, lowest first; names in "TrialNames_v1"). Without DataStores (the
-- tests) everything lives in memory.
--
-- Remote (in ReplicatedStorage.Cartopia; Trials.start):
--   Trial  RemoteEvent  server -> client: (event) with event.op one of
--            "count" { route, goAt, points }   the countdown started (goAt: server time, s)
--            "go"    { route, startAt, n }     the clock is running
--            "cp"    { route, i, n, ms }       checkpoint i of n passed, ms into the run
--            "done"  { route, ms, best, pb, place, server, all }   finished (rows: { name, ms, place, me })
--            "cancel" { route, why }           "false" (left before GO), "car", "lost", "warp", "quit"
--          client -> server: ("quit")

local TrialRoutes = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrialRoutes"))
	else (require :: any)("../shared/TrialRoutes")) :: any

local Trials = {}
Trials.__index = Trials

Trials.COUNT = 3 -- seconds of countdown
Trials.STOP = 10 -- a car going slower than this (studs a second) under a gate starts the countdown
Trials.LOST = 60 -- seconds without reaching the next checkpoint: the run is called off
Trials.JUMP = 400 -- studs in one tick: a warp or respawn, not driving
Trials.FASTEST = 105 * 1.15 -- studs a second no car can average (CarFeel top speed x boost, and some)
Trials.TOP = 10 -- rows on a board
local FRESH = 60

export type Backend = { ordered: (name: string) -> any, plain: (name: string) -> any }
export type Row = { id: number, name: string, ms: number, place: number }
type Run = {
	route: string,
	phase: string, -- "count" or "run"
	goAt: number,
	next: number,
	lastAt: number,
	points: { any },
}
type Racer = { x: number?, z: number?, at: number?, run: Run?, clear: { [string]: boolean } }

export type Trials = typeof(setmetatable(
	{} :: {
		backend: Backend?,
		pitch: number,
		gates: { [string]: any },
		points: { [string]: { any } },
		players: { [number]: Racer },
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
	local self = setmetatable({ backend = backend, pitch = pitch, gates = {}, points = {}, players = {}, best = {}, mem = {}, names = {}, pbs = {}, cache = {} }, Trials)
	for _, r in TrialRoutes.LIST do
		self.gates[r.id] = TrialRoutes.start(r, pitch)
		self.points[r.id] = TrialRoutes.checkpoints(r, pitch)
		self.best[r.id] = {}
	end
	return self
end

-- Sets each checkpoint's height (the ground under it), so the clients draw the rings on hills.
function Trials.setHeights(self: Trials, heightAt: (x: number, z: number) -> number)
	for _, list in self.points do
		for _, p in list do
			p.y = heightAt(p.x, p.z)
		end
	end
	for _, g in self.gates do
		g.y = heightAt(g.x, g.z)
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

function Trials.running(self: Trials, userId: number): string?
	local p = self.players[userId]
	return if p and p.run then p.run.route else nil
end

local function cancel(p: Racer, why: string, out: { any })
	local run = p.run
	if run then
		p.run = nil
		p.clear[run.route] = true -- leave the gate before it can start again
		table.insert(out, { op = "cancel", route = run.route, why = why })
	end
end

-- One look at a player's car: where it is (x, z), how fast it's going (studs a second), whether
-- they're driving, and the server's time (s). Returns the events to send them, in order; a
-- finish comes back as { op = "finish", route, ms } for Trials:finish to record and turn into "done".
function Trials.tick(self: Trials, userId: number, x: number, z: number, speed: number, driving: boolean, now: number): { any }
	local p = self:_player(userId)
	local out: { any } = {}
	local px, pz, pat = p.x, p.z, p.at
	p.x, p.z, p.at = x, z, now
	if not driving then
		cancel(p, "car", out)
		return out
	end
	local run = p.run
	-- Gates left behind can start again.
	for id, _ in p.clear do
		local g = self.gates[id]
		if (x - g.x) ^ 2 + (z - g.z) ^ 2 > (TrialRoutes.START_RADIUS + 20) ^ 2 then
			p.clear[id] = nil
		end
	end
	if run and px and pz and pat and (x - px) ^ 2 + (z - pz) ^ 2 > Trials.JUMP ^ 2 then
		cancel(p, "warp", out)
		return out
	end
	if run and run.phase == "count" then
		local g = self.gates[run.route]
		if now < run.goAt then
			if (x - g.x) ^ 2 + (z - g.z) ^ 2 > (TrialRoutes.START_RADIUS + 10) ^ 2 then
				cancel(p, "false", out)
			end
			return out
		end
		run.phase = "run"
		run.lastAt = run.goAt
		table.insert(out, { op = "go", route = run.route, startAt = run.goAt, n = #run.points })
	end
	if run and run.phase == "run" then
		if not (px and pz and pat) then
			return out
		end
		-- Every checkpoint passed this step (more than one on a short gap at speed).
		while run.next <= #run.points do
			local c = run.points[run.next]
			if not TrialRoutes.passed(px, pz, x, z, c.x, c.z, TrialRoutes.RADIUS) then
				break
			end
			-- When along this step the car came closest to it.
			local vx, vz = x - px, z - pz
			local len2 = vx * vx + vz * vz
			local f = if len2 > 1e-9 then math.clamp(((c.x - px) * vx + (c.z - pz) * vz) / len2, 0, 1) else 1
			local at = math.max(pat, run.goAt) + (now - math.max(pat, run.goAt)) * f
			local ms = math.floor((at - run.goAt) * 1000 + 0.5)
			run.lastAt = now
			if run.next == #run.points then
				p.run = nil
				p.clear[run.route] = true
				local route = TrialRoutes.get(run.route)
				local fastest = TrialRoutes.length(route, self.pitch) / Trials.FASTEST * 1000
				if ms < fastest then
					table.insert(out, { op = "cancel", route = run.route, why = "warp" })
				else
					table.insert(out, { op = "finish", route = run.route, ms = ms })
				end
				return out
			end
			table.insert(out, { op = "cp", route = run.route, i = run.next, n = #run.points, ms = ms })
			run.next += 1
		end
		if now - run.lastAt > Trials.LOST then
			cancel(p, "lost", out)
		end
		return out
	end
	-- Not in a run: a car stopped under a gate starts the countdown.
	if speed <= Trials.STOP then
		for id, g in self.gates do
			if not p.clear[id] and (x - g.x) ^ 2 + (z - g.z) ^ 2 <= TrialRoutes.START_RADIUS ^ 2 then
				p.run = { route = id, phase = "count", goAt = now + Trials.COUNT, next = 1, lastAt = now, points = self.points[id] }
				local pts = {}
				for _, c in self.points[id] do
					table.insert(pts, { c.x, c.y or 0, c.z, c.dx, c.dz })
				end
				table.insert(out, { op = "count", route = id, goAt = now + Trials.COUNT, points = pts })
				break
			end
		end
	end
	return out
end

-- The player pressed quit.
function Trials.quit(self: Trials, userId: number): { any }
	local out = {}
	local p = self.players[userId]
	if p then
		cancel(p, "quit", out)
	end
	return out
end

function Trials.leave(self: Trials, userId: number)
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

-- ---------- In Roblox ----------

-- Builds the start gates and boards, and runs the trials for every player in the server. remotes:
-- ReplicatedStorage.Cartopia; world: Workspace.World (server/World), for the ground's height.
function Trials.start(remotes: Instance, world: Instance, pitch: number)
	local Players = game:GetService("Players")
	local DataStoreService = game:GetService("DataStoreService")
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
				-- ...and for the player's crew, as a race.
				QuestHooks.crewAct(player.UserId, "trial")
				task.spawn(function()
					local done = self:finish(player.UserId, player.DisplayName, e.route, e.ms, os.clock())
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

	remote.OnServerEvent:Connect(function(player: Player, op: any)
		if op == "quit" then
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
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local driving = player:GetAttribute("Driving") == true
			if not root then
				if self.players[player.UserId] then
					send(player, self:tick(player.UserId, 0, 0, 0, false, now))
				end
				continue
			end
			local p = root.Position
			local v = root.AssemblyLinearVelocity
			local events = self:tick(player.UserId, p.X, p.Z, Vector3.new(v.X, 0, v.Z).Magnitude, driving, now)
			if #events > 0 then
				send(player, events)
			end
		end
	end)
	return self
end

return Trials
