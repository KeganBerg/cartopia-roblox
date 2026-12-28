--!strict
-- The Hub Grand Prix's races (server/HubEvents runs them; shared/HubEvents has the route and the
-- grid). While the event's on, the raceway's grid (shared/Raceway) waits for a car: the first one to
-- stop on it starts the countdown (Ev.COUNT s, others can join), then everyone on the grid starts
-- together and drives through the checkpoints in order; places go by who crosses the
-- finish first. When they're all in (or out), the grid waits again, so one player alone can race
-- straight away. Score only: no money, gems or XP.
--
-- The server keeps the time from where it sees each car (tick, ten times a second), as
-- server/Trials does, with each player's own reports for a car it sees late (server/RacePasses).
-- Racers see it through the same Trial events and client/Trials (rings, the
-- timer, the result card), with route "hubgp" and the route's look in `info`:
--   "count" { route, info, goAt, points }   joined the grid; GO at goAt (server time, s)
--   "go"    { route, startAt, n }
--   "cp"    { route, i, n, ms }
--   "done"  { route, info, race, ms, place, of, server (this race's finishers), all (today's best) }
--   "cancel" { route, why }   "false" (left the grid before GO), "car", "lost", "warp", "quit", "time"
-- Pure Luau, so the tests can run it.

local TrialRoutes = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrialRoutes"))
	else (require :: any)("../shared/TrialRoutes")) :: any

local LapCount = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LapCount"))
	else (require :: any)("../shared/LapCount")) :: any
local RacePasses = (if (getfenv(1) :: any).game then require((script :: any).Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

local HubRace = {}
HubRace.__index = HubRace

HubRace.STOP = 12 -- slower than this (studs a second) on the grid joins
HubRace.LOST = 60
HubRace.JUMP = 400
HubRace.FASTEST = 105 * 1.15
HubRace.TOP = 8

HubRace.COUNT = 15 -- the countdown the first car on the grid starts (s)
HubRace.RUN = 170 -- a race is called off this long after GO (s)

-- A heat: the grid opens at start; goAt and stop are set when the first car stops on it. No new
-- countdown starts after closeAt (the event's end).
export type Heat = { start: number, goAt: number?, stop: number?, closeAt: number? }

type Racer = { name: string, phase: string, next: number, lastAt: number, x: number?, z: number?, ms: number?, goAt: number? }

export type HubRace = typeof(setmetatable(
	{} :: {
		route: any,
		info: { name: string, color: string, laps: number?, circuit: string?, radius: number, lines: boolean },
		cps: { any }, -- the points as server/RacePasses reads them
		points: { any },
		onGrid: (x: number, z: number) -> boolean,
		heat: Heat?,
		racers: { [number]: Racer },
		finished: { { id: number, name: string, ms: number, place: number } },
		dnf: { [number]: boolean }, -- left this heat: can't join it again
		today: { [number]: { name: string, ms: number } },
		day: string,
		circuit: boolean, -- on a track of its own (not the world's roads)
		length: number,
		radius: number,
		run: number,
		fastest: number,
	},
	HubRace
))

-- route: shared/HubEvents.RACE; pitch: World.PITCH; onGrid: HubEvents.onGrid.
function HubRace.new(route: any, pitch: number, onGrid: (x: number, z: number) -> boolean): HubRace
	local points = if route.points then table.clone(route.points) else TrialRoutes.checkpoints(route, pitch)
	local cps = {}
	for _, p in points do
		table.insert(cps, { p.x, 0, p.z })
	end
	local radius = route.radius or TrialRoutes.RADIUS
	return setmetatable({
		route = route,
		-- (radius, lines: how a checkpoint counts, for client/Trials.watchGates.)
		info = { name = route.name, color = route.color, laps = route.laps, circuit = route.circuit, radius = radius, lines = route.points ~= nil },
		cps = cps,
		-- (A route on its own circuit, the raceway, brings its checkpoints, length, ring size, time
		-- limit and top speed; one on the world's roads has them worked out from its corners.)
		points = points,
		onGrid = onGrid,
		heat = nil,
		racers = {},
		finished = {},
		dnf = {},
		today = {},
		day = "",
		circuit = route.points ~= nil,
		length = route.length or TrialRoutes.length(route, pitch),
		radius = radius,
		run = route.run or HubRace.RUN,
		fastest = route.fastest or HubRace.FASTEST,
	}, HubRace)
end

function HubRace.setHeights(self: HubRace, heightAt: (x: number, z: number) -> number)
	for _, p in self.points do
		p.y = heightAt(p.x, p.z)
	end
end

-- The points as the client draws them ({ x, y, z, dx, dz }).
function HubRace.wire(self: HubRace): { any }
	local out = {}
	for _, p in self.points do
		table.insert(out, { p.x, p.y or -0.5, p.z, p.dx, p.dz })
	end
	return out
end

-- Opens the grid for a new heat; any racers of the last one still out are sent "cancel". (A heat
-- given its goAt counts down to it from the start.) Returns { [userId] = events }.
function HubRace.open(self: HubRace, heat: Heat): { [number]: { any } }
	local out = self:close("time")
	self.heat = heat
	self.racers = {}
	self.finished = {}
	self.dnf = {}
	return out
end

-- Ends the heat: everyone still racing is called off (why).
function HubRace.close(self: HubRace, why: string): { [number]: { any } }
	local out: { [number]: { any } } = {}
	for id, _ in self.racers do
		out[id] = { { op = "cancel", route = self.route.id, why = why } }
	end
	self.racers = {}
	self.heat = nil
	return out
end

-- Whether a car stopping on the grid now joins.
function HubRace.gridOpen(self: HubRace, now: number): boolean
	local heat = self.heat
	if not heat then
		return false
	end
	if heat.goAt then
		return now < heat.goAt
	end
	return heat.closeAt == nil or now + HubRace.COUNT <= heat.closeAt
end

-- Whether the heat's cars are off (GO has gone).
function HubRace.racing(self: HubRace, now: number): boolean
	local heat = self.heat
	return heat ~= nil and heat.goAt ~= nil and now >= heat.goAt
end

function HubRace.running(self: HubRace, userId: number): boolean
	return self.racers[userId] ~= nil
end

function HubRace.count(self: HubRace): number
	local n = 0
	for _ in self.racers do
		n += 1
	end
	return n + #self.finished
end

-- Rows for a result card: this race's finishers.
function HubRace.rows(self: HubRace, me: number): { any }
	local out = {}
	for _, f in self.finished do
		table.insert(out, { name = f.name, ms = f.ms, place = f.place, me = f.id == me })
	end
	return out
end

-- Today's best times (day: today's date key; a new day starts a new list).
function HubRace.best(self: HubRace, me: number): { any }
	local rows = {}
	for id, b in self.today do
		table.insert(rows, { id = id, name = b.name, ms = b.ms })
	end
	table.sort(rows, function(a, b)
		return a.ms < b.ms
	end)
	local out = {}
	for i, r in rows do
		if i > HubRace.TOP then
			break
		end
		table.insert(out, { name = r.name, ms = r.ms, place = i, me = r.id == me })
	end
	return out
end

local function cancel(self: HubRace, userId: number, why: string, out: { any })
	if self.racers[userId] then
		self.racers[userId] = nil
		self.dnf[userId] = true
		table.insert(out, { op = "cancel", route = self.route.id, why = why })
	end
end

-- One look at a player's car (as server/Trials.tick). day: today's date key. Returns the events
-- to send them.
function HubRace.tick(self: HubRace, userId: number, name: string, x: number, z: number, speed: number, driving: boolean, now: number, day: string): { any }
	local out: { any } = {}
	local heat = self.heat
	if not heat then
		return out
	end
	if day ~= self.day then
		self.day = day
		self.today = {}
	end
	local r = self.racers[userId]
	if not r then
		-- Joining: the grid's open, a car stopped on it, not out of this heat already. The first
		-- one starts the countdown.
		if self:gridOpen(now) and driving and speed < HubRace.STOP and self.onGrid(x, z) and not self.dnf[userId] then
			if not heat.goAt then
				heat.goAt = now + HubRace.COUNT
				heat.stop = now + HubRace.COUNT + self.run
			end
			self.racers[userId] = { name = name, phase = "count", next = 1, lastAt = now, x = x, z = z }
			table.insert(out, { op = "count", route = self.route.id, info = self.info, goAt = heat.goAt, points = self:wire() })
		end
		return out
	end
	if not driving then
		cancel(self, userId, "car", out)
		return out
	end
	local px, pz = r.x, r.z
	local warped = if r.phase == "run"
		then RacePasses.warped(r, x, z, now, HubRace.JUMP)
		else px ~= nil and pz ~= nil and (x - px) ^ 2 + (z - pz) ^ 2 > HubRace.JUMP ^ 2
	r.x, r.z = x, z
	if warped then
		cancel(self, userId, "warp", out)
		return out
	end
	local goAt = heat.goAt :: number
	local stop = heat.stop or goAt + self.run
	if r.phase == "count" then
		if now < goAt then
			-- Driving off the grid before GO: out (they can't rejoin this heat).
			if not self.onGrid(x, z) then
				cancel(self, userId, "false", out)
			end
			return out
		end
		r.phase = "run"
		r.lastAt = goAt
		r.goAt = goAt
		table.insert(out, { op = "go", route = self.route.id, startAt = goAt, n = #self.points })
	end
	local pending = RacePasses.pending(r, self.cps, now)
	if now >= stop and not pending then
		cancel(self, userId, "time", out)
		return out
	end
	if now - r.lastAt > HubRace.LOST and not pending then
		cancel(self, userId, "lost", out)
		return out
	end
	if not px or not pz then
		return out
	end
	-- Checkpoints passed since the last look (more than one only if they're close together).
	local seen: number? = nil
	while r.next <= #self.points do
		local p = self.points[r.next]
		-- (On a track: over its line, right across it, and the finish only there: shared/LapCount.)
		local hit = self.circuit and LapCount.crossed(px, pz, x, z, p, LapCount.REACH) ~= nil
		if not hit and not (self.circuit and r.next == #self.points) then
			hit = TrialRoutes.passed(px, pz, x, z, p.x, p.z, self.radius)
		end
		if not hit then
			break
		end
		r.lastAt = now
		if r.next == #self.points then
			seen = now - goAt
			r.next += 1
			break
		end
		table.insert(out, { op = "cp", route = self.route.id, i = r.next, n = #self.points, ms = (now - goAt) * 1000 })
		r.next += 1
	end
	-- (And the ones the player's own device reported: server/RacePasses.)
	while r.next < RacePasses.reached(r, self.cps) do
		r.lastAt = now
		table.insert(out, { op = "cp", route = self.route.id, i = r.next, n = #self.points, ms = (now - goAt) * 1000 })
		r.next += 1
	end
	local secs = RacePasses.finish(r, self.cps, x, z, now, seen)
	if not secs then
		return out
	end
	-- The finish: a time quicker than any car could drive doesn't count.
	if secs < self:minSeconds() then
		cancel(self, userId, "warp", out)
		return out
	end
	local ms = secs * 1000
	self.racers[userId] = nil
	local place = RacePasses.rank(self.finished, { id = userId, name = name, ms = ms, place = 0 })
	local old = self.today[userId]
	if not old or ms < old.ms then
		self.today[userId] = { name = name, ms = ms }
	end
	table.insert(out, {
		op = "done",
		route = self.route.id,
		info = self.info,
		race = true,
		ms = ms,
		place = place,
		of = self:count(),
		pb = old == nil or ms < old.ms,
		best = if old and old.ms < ms then old.ms else ms,
		server = self:rows(userId),
		all = self:best(userId),
	})
	return out
end

-- A checkpoint the player's device says it drove through. (On a track each one counts: missing one
-- is a cut, shared/LapCount.)
function HubRace.pass(self: HubRace, userId: number, i: any, at: any, now: number)
	local r = self.racers[userId]
	if r and r.phase == "run" then
		RacePasses.report(r, self.cps, if self.circuit then LapCount.REACH else self.radius, i, at, now, if self.circuit then 0 else nil)
	end
end

-- The quickest the route can be driven (s): its length at FASTEST.
function HubRace.minSeconds(self: HubRace): number
	return self.length / self.fastest
end

-- The player asked to stop.
function HubRace.quit(self: HubRace, userId: number): { any }
	local out = {}
	cancel(self, userId, "quit", out)
	return out
end

function HubRace.leave(self: HubRace, userId: number)
	self.racers[userId] = nil
end

return HubRace
