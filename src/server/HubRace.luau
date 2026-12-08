--!strict
-- The Hub Grand Prix's races (server/HubEvents runs them; shared/HubEvents has the route, the grid
-- and the heats). A heat opens the grid behind the START arch; a player who stops their car on it
-- joins. At GO everyone on the grid starts together and drives through the glowing checkpoints in
-- order; places go by who crosses the finish first. Score only: no money, gems or XP.
--
-- The server keeps the time from where it sees each car (tick, ten times a second), as
-- server/Trials does. Racers see it through the same Trial events and client/Trials (rings, the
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

local HubRace = {}
HubRace.__index = HubRace

HubRace.STOP = 12 -- slower than this (studs a second) on the grid joins
HubRace.LOST = 60
HubRace.JUMP = 400
HubRace.FASTEST = 105 * 1.15
HubRace.TOP = 8

type Racer = { name: string, phase: string, next: number, lastAt: number, x: number?, z: number?, ms: number? }

export type HubRace = typeof(setmetatable(
	{} :: {
		route: any,
		info: { name: string, color: string },
		points: { any },
		onGrid: (x: number, z: number) -> boolean,
		heat: { start: number, goAt: number, stop: number }?,
		racers: { [number]: Racer },
		finished: { { id: number, name: string, ms: number, place: number } },
		dnf: { [number]: boolean }, -- left this heat: can't join it again
		today: { [number]: { name: string, ms: number } },
		day: string,
		length: number,
	},
	HubRace
))

-- route: shared/HubEvents.RACE; pitch: World.PITCH; onGrid: HubEvents.onGrid.
function HubRace.new(route: any, pitch: number, onGrid: (x: number, z: number) -> boolean): HubRace
	return setmetatable({
		route = route,
		info = { name = route.name, color = route.color },
		points = TrialRoutes.checkpoints(route, pitch),
		onGrid = onGrid,
		heat = nil,
		racers = {},
		finished = {},
		dnf = {},
		today = {},
		day = "",
		length = TrialRoutes.length(route, pitch),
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

-- Starts a heat (shared/HubEvents.heats); any racers of the last one still out are sent "cancel".
-- Returns { [userId] = events }.
function HubRace.open(self: HubRace, heat: { start: number, goAt: number, stop: number }): { [number]: { any } }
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
		-- Joining: the grid's open, a car stopped on it, not out of this heat already.
		if now < heat.goAt and driving and speed < HubRace.STOP and self.onGrid(x, z) and not self.dnf[userId] then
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
	r.x, r.z = x, z
	if px and pz and (x - px) ^ 2 + (z - pz) ^ 2 > HubRace.JUMP ^ 2 then
		cancel(self, userId, "warp", out)
		return out
	end
	if r.phase == "count" then
		if now < heat.goAt then
			-- Driving off the grid before GO: out (they can't rejoin this heat).
			if not self.onGrid(x, z) then
				cancel(self, userId, "false", out)
			end
			return out
		end
		r.phase = "run"
		r.lastAt = heat.goAt
		table.insert(out, { op = "go", route = self.route.id, startAt = heat.goAt, n = #self.points })
	end
	if now >= heat.stop then
		cancel(self, userId, "time", out)
		return out
	end
	if now - r.lastAt > HubRace.LOST then
		cancel(self, userId, "lost", out)
		return out
	end
	if not px or not pz then
		return out
	end
	-- Checkpoints passed since the last look (more than one only if they're close together).
	while r.next <= #self.points do
		local p = self.points[r.next]
		if not TrialRoutes.passed(px, pz, x, z, p.x, p.z, TrialRoutes.RADIUS) then
			break
		end
		local ms = (now - heat.goAt) * 1000
		r.lastAt = now
		if r.next == #self.points then
			-- The finish: a time quicker than any car could drive doesn't count.
			if ms / 1000 < self:minSeconds() then
				cancel(self, userId, "warp", out)
				return out
			end
			self.racers[userId] = nil
			local place = #self.finished + 1
			table.insert(self.finished, { id = userId, name = name, ms = ms, place = place })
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
		table.insert(out, { op = "cp", route = self.route.id, i = r.next, n = #self.points, ms = ms })
		r.next += 1
	end
	return out
end

-- The quickest the route can be driven (s): its length at FASTEST.
function HubRace.minSeconds(self: HubRace): number
	return self.length / HubRace.FASTEST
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
