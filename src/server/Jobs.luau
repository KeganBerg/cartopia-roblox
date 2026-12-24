--!strict
-- Taxi shifts on the server (shared/Jobs has the rules; client/Taxi draws them). The server hands
-- out every fare, watches each driver's car five times a second (it sees every player's car: they're
-- avatars) and decides the pickups, the drop-offs, the bumps, the meter running out and losing the
-- car you're following, so nothing a client says can pay it. It pays each fare (Kegan's pay,
-- 2026-12-23), keeps each driver's record in the "Jobs_v1" DataStore (fares, ranks and their
-- prizes, rides with each regular), shows the rank's title over their head, and keeps this week's
-- TOP CABBIE board (stars earned) on its sign at Sal's Cabs.
--
-- Player attributes for the client:
--   TaxiShift   the city of the shift ("meridian" / "highvale"), nil off shift
--   TaxiJob     the fare now, JSON (see Server.view), nil between fares
--   TaxiPrize   "<n>|<json>" after a paid fare (Server.finish's Paid) for the prize card
--   TaxiNote    "<n>|<what>" for the card's messages: "late" (the meter ran out), "lost" (lost the
--               car you were following), "left" (left the city: shift over), "foot" (out of the car
--               too long: shift over), "bump", "snap" (a paparazzo's photo), "saw" (a tourist saw
--               their landmark), "picked", "stop:<k>" (a group's drop-off), "rank:<n>" (new
--               rank), "gone" (the rider got tired of waiting), "nopay", "wanted" (rider got out)
--   TaxiRank    the taxi rank (1-10) and TaxiLight (rank 5's gold roof light earned)
-- Remote (ReplicatedStorage.Cartopia.Taxi, a RemoteEvent), client -> server: ("end") ends the
-- shift; ("skip") hands the fare back (the streak resets); ("snap") a paparazzo got their photo
-- (celebrity fares; it only ever costs the driver a star); ("wanted") the police are after the
-- driver with a rider aboard: the rider gets out unpaid.
--
-- Courier shifts (build 2, shared/Courier) run the same way: JobKind "courier" on the player, the
-- job's `kind` "courier", a parcel rack on the roof (CourierRack: rank 5's gold one), CourierRank /
-- CourierDone, the TOP COURIER board at the depots. The pickup is a drive-through; a parcel route's
-- drops go in any order (`done`); a fragile load breaks at its third bump ("broke"); a route that
-- runs out of time pays the drops made (no on-time bonus).

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Jobs = (if Shared then require(Shared:WaitForChild("Jobs")) else (require :: any)("../shared/Jobs")) :: any
local CityStreets = (if Shared then require(Shared:WaitForChild("CityStreets")) else (require :: any)("../shared/CityStreets")) :: any
local Courier = (if Shared then require(Shared:WaitForChild("Courier")) else (require :: any)("../shared/Courier")) :: any

local Server = {}

Server.STORE = "Jobs_v1"
Server.LEAVE = 450 -- studs past a city's outer streets: further and the shift ends (after LEAVE_TIME)
Server.LEAVE_TIME = 8
Server.FOOT_TIME = 25 -- seconds out of the car before the shift ends
Server.BUMP_DROP = 30 -- studs a second lost in one look (0.2 s): a crash, not the brakes
Server.BUMP_FROM = 24 -- only from faster than this
Server.BUMP_GAP = 1.5 -- seconds: knocks closer than this are one
Server.SNAPS = 3 -- paparazzi photos that count, at most
Server.NEXT_AFTER = 2.5 -- seconds from one fare's end to the next
Server.PICK_WAIT = 150 -- seconds a rider waits; then they take another cab and a new fare comes
Server.BOARD_FRESH = 30
Server.GRAB_SPEED = 70 -- a courier's pickup: through the spot slower than this (studs a second)

export type Deps = {
	towns: any,
	data: any,
	-- Pays coins, XP and gems (and a car or a skin, once) into the player's town; true if it went in.
	pay: (userId: number, p: { coins: number, xp: number, gems: number, car: string?, skin: string? }) -> boolean,
	-- Whether the game has this car / skin yet (rank 7's skin and rank 10's car come later).
	has: (kind: string, id: string) -> boolean,
	week: () -> string,
	day: () -> number,
	night: () -> boolean,
	rand: (n: number) -> number,
	clock: () -> number,
	plain: ((name: string) -> any)?,
	ordered: ((name: string) -> any)?,
}

export type Shift = {
	city: string, -- where it started (the city the fares are picked round)
	kind: string, -- "taxi" | "courier"
	done: { [number]: boolean }, -- a parcel route's drops made
	job: any?,
	phase: string, -- "pickup" | "ride" | "wait"
	k: number, -- the drop-off being driven to (index into job.to)
	held: number, -- seconds stopped by the kerb so far
	rideAt: number, -- when the rider got in (the meter's start)
	bumps: number,
	snaps: number,
	saw: boolean,
	streak: number, -- fares in a row this shift
	count: number, -- fares handed out this shift (the job ids)
	waitUntil: number, -- the next fare comes at
	offeredAt: number, -- when this fare was handed out
	lastSpeed: number,
	bumpAt: number,
	lostFor: number,
	footFor: number,
	awayFor: number,
	path: { { number } }?, -- the car to follow's way
	lastRider: string?,
}

export type State = {
	deps: Deps,
	shifts: { [number]: Shift },
	records: { [number]: any },
	mem: { [string]: { [number]: number } },
	names: { [number]: string },
	cache: { [string]: { at: number, week: string, rows: { { id: number, name: string, stars: number } } } },
	notes: number,
}

function Server.new(deps: Deps): State
	return { deps = deps, shifts = {}, records = {}, mem = {}, names = {}, cache = {}, notes = 0 }
end

local function key(userId: number): string
	return `u_{userId}`
end

function Server.record(self: State, userId: number): any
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
	r = Jobs.clean(raw)
	self.records[userId] = r
	return r
end

local function write(self: State, userId: number, r: any)
	self.records[userId] = r
	local plain = self.deps.plain
	if not plain then
		return
	end
	pcall(function()
		plain(Server.STORE):UpdateAsync(key(userId), function(old: any): any
			return Jobs.merge(Jobs.clean(old), r)
		end)
	end)
end

---------------------------------------------------------------------------------------------------
-- The shift.

-- Starts a shift in `city` (kind "taxi", the default, or "courier"). False if one's already on.
function Server.start(self: State, userId: number, city: string, kind: string?): boolean
	if self.shifts[userId] then
		return false
	end
	self.shifts[userId] = {
		city = city,
		kind = if kind == "courier" then "courier" else "taxi",
		done = {},
		job = nil,
		phase = "wait",
		k = 1,
		held = 0,
		rideAt = 0,
		bumps = 0,
		snaps = 0,
		saw = false,
		streak = 0,
		count = 0,
		waitUntil = self.deps.clock(),
		offeredAt = 0,
		lastSpeed = 0,
		bumpAt = -math.huge,
		lostFor = 0,
		footFor = 0,
		awayFor = 0,
		path = nil,
		lastRider = nil,
	}
	return true
end

function Server.stop(self: State, userId: number)
	self.shifts[userId] = nil
end

function Server.forget(self: State, userId: number)
	self.shifts[userId] = nil
	self.records[userId] = nil
end

-- Hands out the next fare to a driver at world (x, z).
function Server.offer(self: State, userId: number, x: number, z: number): any?
	local s = self.shifts[userId]
	if not s then
		return nil
	end
	-- (Round the city they're in, or the shift's if they're between.)
	local d = CityStreets.at(x, z, Server.LEAVE)
	local city = if d then d.name else s.city
	local lx, lz = CityStreets.toLocal(Jobs.districtOf(city), x, z)
	s.count += 1
	local job
	if s.kind == "courier" then
		job = Courier.make(self.deps.rand, s.count, city, lx, lz, Courier.dayType(self.deps.day()), s.lastRider)
	else
		job = Jobs.make(self.deps.rand, s.count, city, lx, lz, self.deps.night(), Jobs.dayTwist(self.deps.day()), s.lastRider)
	end
	s.job = job
	s.done = {}
	s.phase = "pickup"
	s.k = 1
	s.held = 0
	s.bumps = 0
	s.snaps = 0
	s.saw = false
	s.lostFor = 0
	s.path = nil
	s.offeredAt = self.deps.clock()
	s.lastRider = if s.kind == "courier" then job.twist else job.rider
	return job
end

-- What the client is told of the fare now (the TaxiJob attribute).
function Server.view(self: State, userId: number): any?
	local s = self.shifts[userId]
	if not s or not s.job then
		return nil
	end
	local j = s.job
	local done = {}
	for i in s.done do
		table.insert(done, i)
	end
	table.sort(done)
	return {
		id = j.id,
		kind = s.kind,
		item = j.item,
		any = j.any,
		done = if #done > 0 then done else nil,
		twist = j.twist,
		rider = j.rider,
		from = j.from,
		to = j.to,
		dist = j.dist,
		limit = j.limit,
		landmark = j.landmark,
		daily = j.daily,
		phase = s.phase,
		k = s.k,
		rideAt = s.rideAt,
		streak = s.streak,
		bumps = s.bumps + s.snaps,
		saw = s.saw,
	}
end

export type Car = { x: number, z: number, speed: number }
export type Event = { what: string, k: number? }

-- Where the fare is going now: the stop (the pickup, or the drop-off being driven to), and for a
-- delivery the drop's index. A parcel route: the nearest drop still to make.
local function target(s: Shift, car: Car?): (any?, number?)
	local j = s.job
	if not j then
		return nil
	end
	if s.kind == "courier" then
		return Courier.next(j, s.phase, if car then car.x else 0, if car then car.z else 0, s.done)
	end
	if s.phase == "pickup" then
		return Jobs.stop(j.from)
	elseif s.phase == "ride" then
		return Jobs.stop(j.to[s.k])
	end
	return nil
end

-- One look at a driver: their car (nil when they're not at the wheel) or just where they stand
-- (`at`), `dt` seconds after the last. Returns what happened, in order:
--   offer (a new fare), picked, stop (a group drop-off, k), done (the last drop-off: Server.finish
--   pays it), late (the meter ran out), lost (lost the car to follow), bump, saw, left, foot,
--   gone (the rider waited too long: a new fare's coming).
function Server.step(self: State, userId: number, car: Car?, at: Vector3?, dt: number): { Event }
	local s = self.shifts[userId]
	local out: { Event } = {}
	if not s then
		return out
	end
	local now = self.deps.clock()
	local px = if car then car.x elseif at then at.X else nil
	local pz = if car then car.z elseif at then at.Z else nil
	-- Left the cities (and the highway between them): the shift's over after LEAVE_TIME.
	if px and pz and not CityStreets.at(px, pz, Server.LEAVE) and Jobs.cityAt(px, pz) == nil then
		s.awayFor += dt
		if s.awayFor >= Server.LEAVE_TIME then
			self.shifts[userId] = nil
			table.insert(out, { what = "left" })
			return out
		end
	else
		s.awayFor = 0
	end
	if not car then
		s.footFor += dt
		if s.footFor >= Server.FOOT_TIME then
			self.shifts[userId] = nil
			table.insert(out, { what = "foot" })
		end
		return out
	end
	s.footFor = 0
	-- Between fares: the next once it's time.
	if s.phase == "wait" then
		if now >= s.waitUntil then
			Server.offer(self, userId, car.x, car.z)
			table.insert(out, { what = "offer" })
		end
		s.lastSpeed = car.speed
		return out
	end
	local j = s.job
	-- Bumps: a hard knock is a sudden loss of speed far quicker than the brakes can.
	if s.lastSpeed >= Server.BUMP_FROM and s.lastSpeed - car.speed >= Server.BUMP_DROP * math.max(1, dt / 0.2) then
		if now - s.bumpAt >= Server.BUMP_GAP and s.phase == "ride" then
			s.bumpAt = now
			s.bumps += 1
			table.insert(out, { what = "bump" })
			-- (A fragile load: three cracks and it's broken.)
			if s.kind == "courier" and j.twist == "fragile" and s.bumps >= Courier.CRACKS then
				table.insert(out, { what = "broke" })
				Server.fail(self, userId)
				return out
			end
		end
	end
	s.lastSpeed = car.speed
	if s.phase == "pickup" and s.kind ~= "courier" and now - s.offeredAt >= Server.PICK_WAIT then
		-- (They gave up waiting and took another cab: no harm done, here's another fare.)
		s.phase = "wait"
		s.job = nil
		s.waitUntil = now + Server.NEXT_AFTER
		table.insert(out, { what = "gone" })
		return out
	end
	if s.phase == "ride" then
		local took = now - s.rideAt
		if took > j.limit then
			-- (A parcel route that's made some drops: paid for those, Server.finish.)
			local made = 0
			for _ in s.done do
				made += 1
			end
			if s.kind == "courier" and j.any and made > 0 then
				table.insert(out, { what = "done" })
				return out
			end
			table.insert(out, { what = "late" })
			Server.fail(self, userId)
			return out
		end
		-- A tourist's landmark on the way.
		if j.twist == "tourist" and not s.saw then
			local m = Jobs.landmark(j.landmark)
			if m and (m.x - car.x) ^ 2 + (m.z - car.z) ^ 2 <= Jobs.SEE * Jobs.SEE then
				s.saw = true
				table.insert(out, { what = "saw" })
			end
		end
		-- Following: keep the car in sight.
		if j.twist == "follow" then
			local path = s.path
			if not path then
				path = Jobs.leadPath(j)
				s.path = path
			end
			if #(path :: any) > 1 then
				local lx, _, lz = Jobs.leadAt(path :: any, took)
				local d = math.sqrt((lx - car.x) ^ 2 + (lz - car.z) ^ 2)
				if d > Jobs.LEAD_LOSE then
					s.lostFor += dt
					if s.lostFor >= Jobs.LEAD_LOSE_TIME then
						table.insert(out, { what = "lost" })
						Server.fail(self, userId)
						return out
					end
				else
					s.lostFor = 0
				end
			end
		end
	end
	-- At the kerb, slow, for a moment: the pickup or a drop-off. (A courier's pickup: just drive
	-- through the spot.)
	local t, ti = target(s, car)
	if t then
		local d2 = (t.cx - car.x) ^ 2 + (t.cz - car.z) ^ 2
		local grab = s.kind == "courier" and s.phase == "pickup"
		if d2 <= Jobs.NEAR * Jobs.NEAR and car.speed <= (if grab then Server.GRAB_SPEED else Jobs.SLOW) then
			s.held += if grab then Jobs.HOLD else dt
		else
			s.held = 0
		end
		if s.held >= Jobs.HOLD and s.kind == "courier" and s.phase == "ride" then
			s.held = 0
			s.done[ti or 1] = true
			local made = 0
			for _ in s.done do
				made += 1
			end
			if made >= #j.to then
				table.insert(out, { what = "done" })
			else
				s.k = made + 1
				table.insert(out, { what = "stop", k = made })
			end
		elseif s.held >= Jobs.HOLD then
			s.held = 0
			if s.phase == "pickup" then
				s.phase = "ride"
				s.rideAt = now
				s.k = 1
				table.insert(out, { what = "picked" })
			elseif s.k < #j.to then
				s.k += 1
				table.insert(out, { what = "stop", k = s.k - 1 })
			else
				table.insert(out, { what = "done" })
			end
		end
	end
	return out
end

-- The fare failed (late, lost): no pay, the streak's gone, the next fare soon.
function Server.fail(self: State, userId: number)
	local s = self.shifts[userId]
	if not s then
		return
	end
	s.streak = 0
	s.phase = "wait"
	s.job = nil
	s.path = nil
	s.waitUntil = self.deps.clock() + Server.NEXT_AFTER + 1
end

-- The driver handed the fare back: the streak's gone, the next fare soon.
function Server.skip(self: State, userId: number)
	Server.fail(self, userId)
end

-- A paparazzo's photo (celebrity fares; the client sees them, the server can't): a star off, up
-- to SNAPS of them.
function Server.snap(self: State, userId: number): boolean
	local s = self.shifts[userId]
	if not s or not s.job or s.job.twist ~= "celebrity" or s.phase ~= "ride" or s.snaps >= Server.SNAPS then
		return false
	end
	s.snaps += 1
	return true
end

export type Paid = {
	coins: number,
	xp: number,
	gems: number,
	tip: number,
	base: number,
	stars: number,
	streak: number,
	daily: boolean,
	twist: string,
	rider: string,
	story: string,
	saw: boolean,
	took: number,
	rank: number,
	ranked: number?, -- a new rank reached with this fare
	title: string?,
	light: boolean?,
	car: string?,
	skin: string?,
	rankGems: number?,
	done: number,
	nextAt: number?,
	-- Deliveries:
	kind: string?, -- "courier" (nil: a taxi fare)
	item: string?,
	drops: number?, -- a parcel route's drops made (of #to)
	of: number?,
	heat: number?, -- hot food's heat on arrival, 0..1
	cracks: number?,
	late: boolean?, -- a route that ran out of time (paid for the drops made)
}

-- The last drop-off: pays the fare (and any rank prizes now due). Nil if it isn't one the server
-- takes (too fast to be honest) or couldn't pay; the shift goes on to the next fare either way.
function Server.finish(self: State, userId: number, level: number, name: string?): Paid?
	local s = self.shifts[userId]
	if not s or not s.job or s.phase ~= "ride" then
		return nil
	end
	local j = s.job
	local now = self.deps.clock()
	local took = now - s.rideAt
	local courier = s.kind == "courier"
	local made = 0
	for _ in s.done do
		made += 1
	end
	local late = courier and took > j.limit
	s.phase = "wait"
	s.job = nil
	s.path = nil
	s.waitUntil = now + Server.NEXT_AFTER
	-- (Too fast to be honest: the drops made's share of the way, for a route that ran out.)
	local honest = if late then j.dist * made / math.max(1, #j.to) else j.dist
	if took < Jobs.soonest(honest) then
		s.streak = 0
		return nil
	end
	local stars = if late then 1 else Jobs.stars(took, j.limit, s.bumps + s.snaps)
	local daily = j.daily == true
	local heat = if courier and j.twist == "food" then Courier.heat(took, j.limit) else nil
	local pay
	if courier then
		pay = Courier.pay(j, stars, s.streak, level, daily, { drops = if j.any then made else #j.to, ontime = not late, heat = heat, cracks = s.bumps })
	else
		pay = Jobs.pay(j, stars, s.streak, level, daily, s.saw)
	end
	local f = Jobs.FIELDS[s.kind]
	local before = Server.record(self, userId)
	local rec = Jobs.clean(before)
	local rr = rec :: any
	rr[f.done] += 1
	rr[f.stars] += stars
	rr[f.best] = math.max(rr[f.best], s.streak + 1)
	if j.twist == "vip" then
		rec.vips += 1
	end
	if not courier then
		rec.visits[j.rider] = (rec.visits[j.rider] or 0) + 1
	end
	local oldRank = Jobs.rankOf((before :: any)[f.done])
	local rank = Jobs.rankOf(rr[f.done])
	-- The rank prizes due (gems, a title, the gold light; the skin and car once they're in the game).
	local gems = pay.gems
	local rankGems = 0
	local title: string? = nil
	local light: boolean? = nil
	local car: string? = nil
	local skin: string? = nil
	local topPaid = rr[f.paid]
	for _, d in Jobs.due(rec, self.deps.has, s.kind) do
		local p = d.prize
		rankGems += p.gems or 0
		title = p.title or title
		light = p.light or light
		car = p.car or car
		skin = p.skin or skin
		topPaid = math.max(topPaid, d.rank)
	end
	gems += rankGems
	if not self.deps.pay(userId, { coins = pay.coins, xp = pay.xp, gems = gems, car = car, skin = skin }) then
		-- (Not paid, so not counted; the streak stands.)
		return nil
	end
	rr[f.paid] = topPaid
	if car then
		rr[f.car] = true
	end
	if skin then
		rr[f.skin] = true
	end
	-- (A route that ran out of time keeps the streak going only if it was honest work: it doesn't.)
	s.streak = if late then 0 else s.streak + 1
	write(self, userId, rec)
	Server.submit(self, userId, name or "Driver", stars, s.kind)
	local rider = Jobs.BY_RIDER[j.rider]
	return {
		coins = pay.coins,
		xp = self.deps.data.xpGain(level, pay.xp),
		gems = gems,
		tip = pay.tip,
		base = pay.base,
		stars = stars,
		streak = s.streak,
		daily = daily,
		twist = j.twist,
		rider = j.rider,
		story = if rider and not courier then Jobs.storyLine(rider, rec.visits[j.rider]) else "",
		saw = s.saw,
		took = math.floor(took + 0.5),
		rank = rank,
		ranked = if rank > oldRank then rank else nil,
		title = title,
		light = light,
		car = car,
		skin = skin,
		rankGems = if rankGems > 0 then rankGems else nil,
		done = rr[f.done],
		nextAt = Jobs.nextAt(rank),
		kind = if courier then "courier" else nil,
		item = j.item,
		drops = if courier and j.any then made else nil,
		of = if courier and j.any then #j.to else nil,
		heat = heat,
		cracks = if courier and j.twist == "fragile" then s.bumps else nil,
		late = if late then true else nil,
	}
end

---------------------------------------------------------------------------------------------------
-- This week's TOP CABBIE board: stars earned this week.

-- (TOP COURIER: the same for deliveries.)
local function boardName(week: string, kind: string?): string
	return if kind == "courier" then `TopCourier_{week}` else `TopCabbie_{week}`
end

function Server.submit(self: State, userId: number, name: string, stars: number, kind: string?)
	local week = self.deps.week()
	self.names[userId] = name
	local ordered, plain = self.deps.ordered, self.deps.plain
	if ordered and plain then
		pcall(function()
			ordered(boardName(week, kind)):IncrementAsync(tostring(userId), stars)
		end)
		pcall(function()
			plain("TopCabbieNames_v1"):SetAsync(tostring(userId), name)
		end)
	else
		local mk = boardName(week, kind)
		self.mem[mk] = self.mem[mk] or {}
		local m = self.mem[mk]
		m[userId] = (m[userId] or 0) + stars
	end
	self.cache[kind or "taxi"] = nil
end

function Server.top(self: State, kind: string?): { { id: number, name: string, stars: number } }
	local week = self.deps.week()
	local ck = kind or "taxi"
	local c = self.cache[ck]
	if c and c.week == week and self.deps.clock() - c.at < Server.BOARD_FRESH then
		return c.rows
	end
	local list: { { id: number, stars: number } } = {}
	local ordered, plain = self.deps.ordered, self.deps.plain
	if ordered then
		local ok, page = pcall(function()
			return ordered(boardName(week, kind)):GetSortedAsync(false, Jobs.BOARD_TOP):GetCurrentPage()
		end)
		if ok and type(page) == "table" then
			for _, e in page do
				local id = tonumber(e.key)
				if id and type(e.value) == "number" then
					table.insert(list, { id = id, stars = e.value })
				end
			end
		end
	else
		for id, n in self.mem[boardName(week, kind)] or {} do
			table.insert(list, { id = id, stars = n })
		end
		table.sort(list, function(a, b)
			if a.stars ~= b.stars then
				return a.stars > b.stars
			end
			return a.id < b.id
		end)
	end
	local rows = {}
	for i, e in list do
		if i > Jobs.BOARD_TOP then
			break
		end
		local name = self.names[e.id]
		if not name and plain then
			pcall(function()
				local v = plain("TopCabbieNames_v1"):GetAsync(tostring(e.id))
				if type(v) == "string" then
					name = v
					self.names[e.id] = v
				end
			end)
		end
		table.insert(rows, { id = e.id, name = name or "Driver", stars = e.stars })
	end
	self.cache[ck] = { at = self.deps.clock(), week = week, rows = rows }
	return rows
end

---------------------------------------------------------------------------------------------------
-- Roblox only: the ranks (the stand, its sign and the board), the prompt, the watch loop, the
-- remote and the titles.

local TITLE_COLORS = {
	["City Cabbie"] = { "#ffd54a", "#3a2600" },
	["Cab Legend"] = { "#fff3b0", "#6b3f00" },
	["Parcel Pro"] = { "#ffab91", "#3a0d00" },
	["Courier King"] = { "#ffe0b2", "#6b2500" },
}

local function showTitle(player: Player, name: string?, courier: boolean?)
	player:SetAttribute("JobTitle", name)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("JobTitle") :: BillboardGui?
	if not name then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "JobTitle"
		g.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Text = ""
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
		gui = g
	end
	local label = (gui :: any):FindFirstChild("Text") :: TextLabel?
	if label then
		local c = TITLE_COLORS[name] or TITLE_COLORS["City Cabbie"]
		label.Text = `{if courier then "📦" else "🚕"} {string.upper(name)}`
		label.TextColor3 = Color3.fromHex(c[1])
		label.TextStrokeColor3 = Color3.fromHex(c[2])
	end
	pcall(function()
		(require(Shared:WaitForChild("HeadTitles")) :: any).stack(head)
	end)
end

function Server.attach(self: State, remotes: Instance, world: Instance?)
	local Players = game:GetService("Players")
	local HttpService = game:GetService("HttpService")
	local TaxiRank = require(script.Parent:WaitForChild("TaxiRank")) :: any
	local event = Instance.new("RemoteEvent")
	event.Name = "Taxi"
	event.Parent = remotes
	local function level(uid: number): number
		local lv = 1
		pcall(function()
			lv = tonumber(self.deps.towns:save(uid).level) or 1
		end)
		return lv
	end
	local function note(player: Player, what: string)
		self.notes += 1
		player:SetAttribute("TaxiNote", `{self.notes}|{what}`)
	end
	local function publish(player: Player)
		local v = Server.view(self, player.UserId)
		player:SetAttribute("TaxiJob", if v then HttpService:JSONEncode(v) else nil)
	end
	local function rankNow(player: Player)
		local r = self.records[player.UserId]
		if not r then
			return
		end
		local rank = Jobs.rankOf(r.taxi)
		player:SetAttribute("TaxiRank", rank)
		player:SetAttribute("TaxiDone", r.taxi)
		player:SetAttribute("TaxiLight", if rank >= 5 then true else nil)
		local crank = Jobs.rankOf(r.courier)
		player:SetAttribute("CourierRank", crank)
		player:SetAttribute("CourierDone", r.courier)
		player:SetAttribute("CourierRack", if crank >= 5 then true else nil)
		-- (One title over the head: the higher rank's, the taxi's on a tie.)
		local t, ct = Jobs.titleOf(rank), Jobs.titleOf(crank, "courier")
		if ct and (not t or crank > rank) then
			showTitle(player, ct, true)
		else
			showTitle(player, t)
		end
	end
	local function endShift(player: Player, why: string?)
		if not self.shifts[player.UserId] then
			return
		end
		Server.stop(self, player.UserId)
		local character = player.Character
		local carModel = character and character:FindFirstChild("Car")
		for _, n in { "TaxiSign", "CourierRack" } do
			local sign = carModel and carModel:FindFirstChild(n)
			if sign then
				sign:Destroy()
			end
		end
		player:SetAttribute("TaxiShift", nil)
		player:SetAttribute("JobKind", nil)
		player:SetAttribute("TaxiJob", nil)
		if why then
			note(player, why)
		end
	end
	-- The ranks: the stand with its sign, the TOP CABBIE board and the START SHIFT prompt.
	local boards: { BasePart } = {}
	for _, r in Jobs.ranks() do
		local ok, built = pcall(TaxiRank.build, r, world or workspace)
		if not ok then
			warn(`[Cartopia] taxi rank: {built}`)
			continue
		end
		if built.board then
			table.insert(boards, built.board)
		end
		local prompt = built.prompt :: ProximityPrompt?
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
				if GetIn.racing(player) then
					return
				end
				local uid = player.UserId
				if self.shifts[uid] then
					endShift(player, nil)
					return
				end
				if Server.start(self, uid, r.city) then
					player:SetAttribute("JobKind", "taxi")
					player:SetAttribute("TaxiShift", r.city)
					task.spawn(function()
						Server.record(self, uid)
						rankNow(player)
					end)
				end
			end)
		end
	end
	-- The depots: the PARCEL sign post (START SHIFT), the TOP COURIER board.
	local depotBoards: { BasePart } = {}
	for _, d in Courier.depots() do
		local ok, built = pcall(TaxiRank.buildDepot, d, world or workspace)
		if not ok then
			warn(`[Cartopia] parcel depot: {built}`)
			continue
		end
		if built.board then
			table.insert(depotBoards, built.board)
		end
		local prompt = built.prompt :: ProximityPrompt?
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
				if GetIn.racing(player) then
					return
				end
				local uid = player.UserId
				if self.shifts[uid] then
					endShift(player, nil)
					return
				end
				if Server.start(self, uid, d.city, "courier") then
					player:SetAttribute("JobKind", "courier")
					player:SetAttribute("TaxiShift", d.city)
					task.spawn(function()
						Server.record(self, uid)
						rankNow(player)
					end)
				end
			end)
		end
	end
	task.spawn(function()
		while true do
			local okRows, rows = pcall(Server.top, self)
			if okRows then
				for _, b in boards do
					pcall(TaxiRank.drawBoard, b, rows)
				end
			end
			local okC, crows = pcall(Server.top, self, "courier")
			if okC then
				for _, b in depotBoards do
					pcall(TaxiRank.drawBoard, b, crows, true)
				end
			end
			task.wait(Server.BOARD_FRESH + 1)
		end
	end)
	-- Every driver on shift, five times a second.
	task.spawn(function()
		while true do
			local dt = task.wait(0.2)
			for _, player in Players:GetPlayers() do
				local uid = player.UserId
				if not self.shifts[uid] then
					continue
				end
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local carModel = character and character:FindFirstChild("Car")
				local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
				if GetIn.racing(player) then
					endShift(player, nil)
					continue
				end
				-- The roof light (a courier's parcel rack) while they drive on shift (gold from rank 5).
				if root and carModel and carModel:IsA("Model") then
					local courier = self.shifts[uid].kind == "courier"
					local gold = player:GetAttribute(if courier then "CourierRack" else "TaxiLight") == true
					local name = if courier then "CourierRack" else "TaxiSign"
					local sign = carModel:FindFirstChild(name)
					if sign and sign:GetAttribute("Gold") ~= gold then
						sign:Destroy()
						sign = nil
					end
					if not sign then
						pcall(if courier then TaxiRank.roofRack else TaxiRank.roofSign, carModel, root, gold)
					end
				end
				local car: Car? = nil
				if root and carModel then
					local v = root.AssemblyLinearVelocity
					car = { x = root.Position.X, z = root.Position.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude }
				end
				local changed = false
				for _, e in Server.step(self, uid, car, if root then root.Position else nil, dt) do
					changed = true
					if e.what == "done" then
						local got = Server.finish(self, uid, level(uid), player.DisplayName)
						if got then
							self.notes += 1
							player:SetAttribute("TaxiPrize", `{self.notes}|{HttpService:JSONEncode(got)}`)
							-- (Daily and Weekly Goals' taxi fares and deliveries, shared/WorldQuests.)
							pcall(function()
								(require(script.Parent:WaitForChild("QuestHooks")) :: any).count(uid, if got.kind == "courier" then "deliveries" else "taxiFares", 1)
							end)
							rankNow(player)
							if got.ranked then
								note(player, `rank:{got.ranked}`)
							end
						else
							note(player, "nopay")
						end
					elseif e.what == "left" or e.what == "foot" then
						endShift(player, e.what)
					elseif e.what ~= "offer" then
						note(player, if e.what == "stop" then `stop:{e.k}` else e.what)
					end
				end
				if changed and self.shifts[uid] then
					publish(player)
				end
			end
		end
	end)
	event.OnServerEvent:Connect(function(player: Player, op: any)
		local uid = player.UserId
		if op == "end" then
			endShift(player, nil)
		elseif op == "skip" then
			if self.shifts[uid] and self.shifts[uid].job then
				Server.skip(self, uid)
				publish(player)
			end
		elseif op == "wanted" then
			-- (The police are after you with a rider aboard: they jump out at the next light, unpaid.
			-- The client sees the police, the server can't; it only ever costs the driver.)
			local sh = self.shifts[uid]
			if sh and sh.job and sh.phase == "ride" and sh.kind ~= "courier" then
				Server.fail(self, uid)
				note(player, "wanted")
				publish(player)
			end
		elseif op == "snap" then
			if Server.snap(self, uid) then
				note(player, "snap")
				publish(player)
			end
		end
	end)
	local function join(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				if self.records[player.UserId] and player.Parent then
					rankNow(player)
				end
			end)
		end)
		task.spawn(function()
			Server.record(self, player.UserId)
			if player.Parent then
				rankNow(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		Server.forget(self, player.UserId)
	end)
	return event
end

function Server.start_(remotes: Instance, world: Instance?, deps: Deps): State
	local self = Server.new(deps)
	Server.attach(self, remotes, world)
	return self
end

return Server
