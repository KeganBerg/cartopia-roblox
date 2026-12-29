--!strict
-- The Breakaway on the server (shared/Breakaway has its rules and its ways; client/Breakaway draws
-- it). One car for everyone here: it roams a place for ten minutes and drives on to the next, bolts
-- from whoever gets near, and each driver keeping up runs its tank dry for themselves.
--
--   ReplicatedStorage "Breakaway" folder, its attributes: where it was last seen (the maps, the trail)
--     Place, S, Dir, Lo, Hi (how much of its way has its marks), Mode, At (when), Next (when it moves
--     on), From (on the road: where it left the last place's way)
--   BreakawayPose  UnreliableRemoteEvent  server -> clients near it, ten times a second:
--                  (at, place, s, speed, dir, mode, from)
--   Breakaway      RemoteEvent  client -> server: ("leap")
--                               server -> client: { op = "start", what, k } it's bolted from you
--                                 { op = "run", fuel, far, dry } how you're doing (0 to 1 each)
--                                 { op = "spin" } it's doubling back
--                                 { op = "dry" } the last chase's tank is empty: leap in
--                                 { op = "fuel" } you took too long: it's caught its breath
--                                 { op = "away" } it got away  { op = "off" } (you got out, or a race)
--                                 { op = "link", k, n } a link of its chain  { op = "again" } caught again
--                                 { op = "no", why, k } it isn't yours to chase now: "today", "have", "again"
--                                 { op = "hold", x, y, z, ... } you're in its seat
--                                 { op = "held", t, bad } how long you've held it
--                                 { op = "thrown" } it threw you  { op = "won", first } it's yours

local env = (getfenv(1) :: any)
local B = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Breakaway"))
	else (require :: any)("../shared/Breakaway")) :: any

local Server = {}
Server.__index = Server

Server.SEE = 170 -- a player this near it has seen it
Server.TALL = 45 -- further above or below it than this isn't near (tunnels, rooftops)
Server.TELL = 90 -- seconds between two words on why it isn't theirs to chase
Server.CLOSE_TANK = 40 -- the tank it's back to after the last chase's leap ran out of time
Server.KEPT = 300 -- how long a chase cut short by someone else's leap is kept for
Server.SPIN = 1.3 -- seconds it takes to spin round
Server.SPIN_EVERY = 19
Server.SPIN_ROOM = 45 -- it never spins with a car nearer than this: it has to get past it after
-- Pulling over for a car in its way: how far ahead it looks, the room it leaves (middle to middle), how
-- fast it moves over, and how far off its line it may go in each place.
Server.LOOK, Server.PASS, Server.PULL = 130, 11, 26
Server.ROOM = { country = 13, farms = 13, velora = 7, snowcrest = 11, badlands = 11 }

export type Car = { x: number, y: number, z: number, vx: number?, vz: number?, speed: number, driving: boolean, busy: boolean?, riding: boolean? }
type Chase = { what: string, fuel: number, far: number, dry: number?, gap: number }
type State = { [string]: number }

function Server.new(now: number)
	local k, untilAt = B.due(now)
	return setmetatable({
		k = k,
		s = 0,
		v = B.CRUISE,
		dir = 1,
		mode = "roam", -- "roam" | "bolt" | "travel" | "held" | "gone"
		next = untilAt,
		lo = 0,
		hi = 0,
		from = 0, -- (travelling: where along place k's way it left)
		spin = 0, -- when its spin's over
		spunAt = 0,
		back = 0, -- (gone: when it breaks loose again)
		hold = nil :: any, -- { uid, t, bad, at, first }
		chases = {} :: { [number]: Chase },
		side = 0, -- how far it's pulled over for a car coming at it
		rest = {} :: { [number]: number },
		kept = {} :: { [number]: { fuel: number, what: string, at: number } },
		told = {} :: { [number]: number },
	}, Server)
end

function Server.way(self: any): any
	return if self.mode == "travel" then B.road(self.k, self.from) else B.way(self.k)
end

-- Where it is now: x, y, z and which way it's pointing (dx, dz).
function Server.where(self: any): (number, number, number, number, number)
	local w = self:way()
	local x, y, z, dx, dz = B.at(w, self.s)
	if self.mode ~= "travel" then
		local side = B.weave(self.k, w, self.s) + self.side
		x, z = x - dz * side, z + dx * side
	end
	return x, y, z, dx * self.dir, dz * self.dir
end

local function arrive(self: any, k: number, now: number)
	self.k, self.s, self.dir, self.mode = k, 0, 1, "roam"
	self.lo, self.hi = 0, 0
	-- (On to the next with everyone else's; held up by a long chase, it only looks in here.)
	local due, untilAt = B.due(now)
	self.next = if due == k then untilAt else math.min(untilAt, now + 120)
end

local function finish(self: any, uid: number, now: number)
	self.chases[uid] = nil
	self.rest[uid] = now + B.REST
end

-- How fast it goes, being chased: a good drive in the car the place takes keeps up. It eases off a
-- little from a driver who's dropping back and pulls away from one on its bumper.
function Server.pace(self: any): number
	local near, final, dry = math.huge, true, false
	for _, c in self.chases do
		near = math.min(near, c.gap)
		if c.what ~= "final" then
			final = false
		end
		if c.dry then
			dry = true
		end
	end
	local limit = B.limitAt(B.way(self.k), self.s, if final then B.FINAL_PI else B.PLACES[self.k].pi)
	if dry then
		return math.min(limit, B.LEAP_PACE)
	end
	local share = if near < 30 then 1.05 elseif near < 60 then 1 elseif near < 130 then 1 - 0.12 * (near - 60) / 70 else 0.88
	return limit * share
end

-- How far over it should be after dt: past any car it's coming up on or that's coming at it (it doubles
-- back on the Country Loop), and back to its own line after. Never where it has a leap to line up for.
function Server.pull(self: any, dt: number, cars: { [number]: Car }): number
	local want, room = 0, Server.ROOM[B.PLACES[self.k].id] or 0
	local w = self:way()
	local clear = self.mode ~= "travel" and room > 0
	for _, m in if clear then w.marks else {} do
		if m.what == "leap" or m.what == "jump" then
			clear = clear and math.abs((self.s - m.s + w.len / 2) % w.len - w.len / 2) > 260
		end
	end
	if clear then
		local x, _, z, dx, dz = B.at(w, self.s)
		local weave, near = B.weave(self.k, w, self.s), Server.LOOK
		for _, car in cars do
			local ax, az = car.x - x, car.z - z
			local along = (ax * dx + az * dz) * self.dir
			local across = az * dx - ax * dz - weave
			local closing = self.v - ((car.vx or 0) * dx + (car.vz or 0) * dz) * self.dir
			if car.driving and along > -Server.PASS and along < near and math.abs(across) < Server.PASS + 2 and closing > 10 then
				near = along
				local a, b = across + Server.PASS, across - Server.PASS
				-- (The side it's already on, unless that's off the road.)
				want = if math.abs(a - self.side) <= math.abs(b - self.side) then a else b
				if math.abs(want) > room then
					want = if math.abs(a) < math.abs(b) then a else b
				end
				want = math.clamp(want, -room, room)
			end
		end
	end
	return self.side + math.clamp(want - self.side, -Server.PULL * dt, Server.PULL * dt)
end

-- One moment: cars by user id, their saved states, the day. Returns { uid, event } in order.
function Server.step(self: any, dt: number, now: number, cars: { [number]: Car }, states: { [number]: State }, day: number): { { any } }
	local out: { { any } } = {}
	local function send(uid: number, e: any)
		table.insert(out, { uid, e })
	end
	if self.mode == "gone" then
		if now < self.back then
			return out
		end
		self.mode, self.v = "roam", B.CRUISE
	end
	-- In somebody's hands.
	local h = self.hold
	if h then
		local car = cars[h.uid]
		if not car or not car.riding then
			-- (Got out, left, or never sat down: it's off again.)
			if not car or now - h.at > 3 then
				self.hold, self.mode = nil, "bolt"
				if car then
					finish(self, h.uid, now)
					send(h.uid, { op = "off" })
				else
					self.chases[h.uid] = nil
				end
			end
			return out
		end
		local w = B.way(self.k)
		local d, s = B.nearest(w, car.x, car.z, self.s, 260)
		if d < 200 then
			self.s = s
		end
		local good = (d <= B.HOLD_WIDE or B.onRoad(car.x, car.z)) and car.speed >= B.HOLD_SLOW
		if good then
			h.t += dt
			h.bad = math.max(0, h.bad - dt * 2)
		elseif now - h.at > 3 then
			h.bad += dt
		end
		if h.t >= B.HOLD then
			self.hold, self.mode, self.back = nil, "gone", now + B.GONE
			finish(self, h.uid, now)
			for uid, c in self.chases do
				self.kept[uid] = { fuel = c.fuel, what = c.what, at = now }
				finish(self, uid, now)
				send(uid, { op = "off", why = "caught" })
			end
			send(h.uid, { op = "won" })
		elseif h.bad >= B.HOLD_GRACE then
			self.hold, self.mode, self.v = nil, "bolt", B.LEAP_PACE
			local c = self.chases[h.uid]
			if c then
				c.dry, c.far, c.gap = B.LEAP_TIME, 0, 10
			end
			send(h.uid, { op = "thrown" })
		else
			send(h.uid, { op = "held", t = h.t / B.HOLD, bad = h.bad > 0.15 })
		end
		return out
	end

	local w = self:way()
	local x, y, z = self:where()
	-- Those near it, and those after it.
	for uid, car in cars do
		local c = self.chases[uid]
		local d = math.sqrt((car.x - x) ^ 2 + (car.z - z) ^ 2)
		local level = math.abs(car.y - y) < Server.TALL
		if d < Server.SEE and level and states[uid] and not states[uid][B.SEEN_KEY] then
			send(uid, { op = "seen" })
		end
		if c then
			c.gap = d
			if not car.driving or car.busy then
				finish(self, uid, now)
				send(uid, { op = "off" })
				continue
			end
			if d > B.KEEP or not level then
				c.far += dt
				if c.far >= B.LOSE then
					finish(self, uid, now)
					send(uid, { op = "away" })
					continue
				end
			else
				c.far = math.max(0, c.far - dt * 2)
				if c.dry then
					c.dry -= dt
					if c.dry <= 0 then
						c.dry, c.fuel = nil, B.TANK - Server.CLOSE_TANK
						send(uid, { op = "fuel" })
					end
				else
					c.fuel += dt
				end
			end
			if c.fuel >= B.TANK and not c.dry then
				if c.what == "link" then
					finish(self, uid, now)
					send(uid, { op = "link", k = self.k })
				else
					c.fuel, c.dry = B.TANK, B.LEAP_TIME
					send(uid, { op = "dry" })
				end
			end
		elseif self.mode ~= "travel" and states[uid] and car.driving and not car.busy and car.speed > 8 and level and d < B.NOTICE and now >= (self.rest[uid] or 0) then
			local what, why = B.chaseFor(states[uid], self.k, day)
			if what then
				local kept = self.kept[uid]
				self.kept[uid] = nil
				local fuel = if kept and kept.what == what and now - kept.at < Server.KEPT then kept.fuel else 0
				if next(self.chases) == nil then
					self.spunAt = now - Server.SPIN_EVERY + 13 -- (its first spin a little way in)
				end
				self.chases[uid] = { what = what, fuel = fuel, far = 0, gap = d }
				send(uid, { op = "start", what = what, k = self.k })
			elseif now - (self.told[uid] or -math.huge) > Server.TELL then
				self.told[uid] = now
				send(uid, { op = "no", why = why, k = self.k })
			end
		end
	end
	for uid in self.chases do
		if not cars[uid] then
			self.chases[uid] = nil
		end
	end

	-- What it does.
	local chased = next(self.chases) ~= nil
	if self.mode ~= "travel" then
		self.mode = if chased then "bolt" else "roam"
	end
	if self.mode == "roam" and now >= self.next then
		local due, untilAt = B.due(now)
		if due == self.k then
			self.next = untilAt
		else
			self.from = math.floor(self.s + 0.5) % math.ceil(w.len)
			self.mode, self.s, self.dir = "travel", 0, 1
			w = self:way()
		end
	end
	local want: number
	if self.mode == "travel" then
		want = B.TRAVEL
	elseif chased then
		want = self:pace()
	else
		want = math.min(B.CRUISE, B.limitAt(w, self.s, 50))
	end
	-- (On the Country Loop: a spin, and off back past you.)
	if self.mode == "bolt" and B.PLACES[self.k].id == "country" and now > self.spin and now - self.spunAt > Server.SPIN_EVERY then
		local gap, dry = math.huge, false
		for _, c in self.chases do
			gap = math.min(gap, c.gap)
			dry = dry or c.dry ~= nil
		end
		if gap < 120 and gap > Server.SPIN_ROOM and not dry then
			self.spin, self.spunAt = now + Server.SPIN, now
			self.dir = -self.dir
			self.v *= 0.35
			for uid in self.chases do
				send(uid, { op = "spin" })
			end
		end
	end
	if now < self.spin then
		want = 12
	end
	local change = want - self.v
	self.v += math.clamp(change, -130 * dt, (if self.mode == "travel" then 45 else 52) * dt)
	self.s += self.v * self.dir * dt
	self.side = self:pull(dt, cars)
	self.lo, self.hi = math.min(self.lo, self.s), math.max(self.hi, self.s)
	if self.mode == "travel" and self.s >= w.len then
		-- (It goes on round the places in order; if a long chase held it up, it's soon off again.)
		arrive(self, self.k % #B.PLACES + 1, now)
	end
	return out
end

-- A leap for its seat. Whether they're in.
function Server.leap(self: any, uid: number, car: Car?, now: number): boolean
	local c = self.chases[uid]
	if not car or not c or not c.dry or self.hold or self.mode ~= "bolt" or not car.driving or car.busy then
		return false
	end
	local x, y, z = self:where()
	-- (A little further than their screen says: it's a moment behind.)
	if (car.x - x) ^ 2 + (car.z - z) ^ 2 > (B.LEAP + 16) ^ 2 or math.abs(car.y - y) > 20 then
		return false
	end
	self.hold = { uid = uid, t = 0, bad = 0, at = now }
	self.mode = "held"
	return true
end

function Server.leave(self: any, uid: number)
	self.chases[uid] = nil
	self.rest[uid] = nil
	self.kept[uid] = nil
	self.told[uid] = nil
end

-- Whether they're after it, or in its seat.
function Server.chasing(self: any, uid: number): boolean
	return self.chases[uid] ~= nil
end
function Server.holding(self: any, uid: number): boolean
	return self.hold ~= nil and self.hold.uid == uid
end

-- ---- On the server ----------------------------------------------------------------------------------

export type Opts = {
	sideQuests: any,
	pay: (userId: number, coins: number, gems: number) -> boolean,
	open: (userId: number) -> boolean, -- their town's loaded, so they can be paid
	rentals: any, -- server/IslandRentals: give, giveBack, driven
	rentalOpts: any,
	own: (player: Player) -> Model?, -- their own Breakaway, built to drive (nil: not in their garage yet)
	drive: (player: Player, model: Model) -> (), -- server/Drive.set
}

Server.RIDE = { id = "breakaway", model = B.CAR, color = "#a3170e", pi = 145 }

function Server.start(remotes: Instance, opts: Opts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local quests, rentals = opts.sideQuests, opts.rentals

	local info = Instance.new("Folder")
	info.Name = "Breakaway"
	local event = Instance.new("RemoteEvent")
	event.Name = "Breakaway"
	event.Parent = remotes
	local pose = Instance.new("UnreliableRemoteEvent")
	pose.Name = "BreakawayPose"
	pose.Parent = remotes

	local self = Server.new(workspace:GetServerTimeNow())
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local busy: { [number]: boolean } = {} -- (being paid)

	local function clock(): number
		return workspace:GetServerTimeNow()
	end
	local function carOf(player: Player): Car?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local p, v = root.Position, root.AssemblyLinearVelocity
		return {
			x = p.X,
			y = p.Y - 3,
			z = p.Z,
			speed = Vector3.new(v.X, 0, v.Z).Magnitude,
			vx = v.X,
			vz = v.Z,
			driving = player:GetAttribute("Driving") == true,
			busy = opts.rentalOpts.racing(player) or player:GetAttribute("RaceGhost") == true,
			riding = rentals.driven(player) == Server.RIDE.id,
		}
	end
	local function show(player: Player)
		local st = quests.state[player.UserId]
		if not st or not quests.loaded[player.UserId] then
			return
		end
		local text = B.encode(st)
		if shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("Breakaway", text)
		end
	end
	local function today(): number
		return B.day(DateTime.now().UnixTimestampMillis)
	end

	local function giveBack(player: Player)
		if rentals.driven(player) == Server.RIDE.id then
			pcall(rentals.giveBack, player, opts.rentalOpts)
		end
	end
	-- A link: paid, then theirs (so a pay that can't go in loses nothing: tried again for a while).
	local function link(player: Player, k: number)
		local uid = player.UserId
		if busy[uid] then
			return
		end
		busy[uid] = true
		for _ = 1, 10 do
			local st = quests.state[uid]
			if not player.Parent or not st or st[B.linkKey(k)] then
				break
			end
			if quests.loaded[uid] and opts.open(uid) and opts.pay(uid, B.LINK_PAY.coins, B.LINK_PAY.gems) then
				-- (The state's all set before the one write that saves it.)
				st[B.DAY_KEY] = today()
				st[B.linkKey(k)] = 1
				local n = B.links(st)
				quests:mark(uid, B.countKey(n), 1)
				show(player)
				event:FireClient(player, { op = "link", k = k, n = n })
				break
			end
			task.wait(2)
		end
		busy[uid] = nil
	end
	-- Caught: the quest's prize the first time (server/SideQuests pays it), a little once a day after.
	local function won(player: Player)
		local uid = player.UserId
		local st = quests.state[uid]
		if not st then
			giveBack(player)
			return
		end
		local first = not st[B.WON_KEY]
		st[B.AGAIN_KEY] = today()
		if first then
			quests:mark(uid, B.WON_KEY, 1)
		else
			quests:write(uid)
			opts.pay(uid, B.AGAIN_PAY.coins, B.AGAIN_PAY.gems)
		end
		show(player)
		event:FireClient(player, { op = "won", first = first })
		-- (Its seat's their own Breakaway's as soon as it's in their garage.)
		task.spawn(function()
			for _ = 1, 20 do
				if rentals.driven(player) ~= Server.RIDE.id then
					return
				end
				local ok, m = pcall(opts.own, player)
				if ok and m then
					player:SetAttribute("Rental", nil)
					opts.drive(player, m)
					return
				end
				task.wait(0.5)
			end
			giveBack(player)
		end)
	end

	local function tell()
		info:SetAttribute("Place", self.k)
		info:SetAttribute("S", math.floor(self.s))
		info:SetAttribute("Dir", self.dir)
		info:SetAttribute("Lo", math.floor(self.lo))
		info:SetAttribute("Hi", math.floor(self.hi))
		info:SetAttribute("From", self.from)
		info:SetAttribute("Next", self.next)
		info:SetAttribute("Back", self.back)
		info:SetAttribute("Mode", self.mode)
		info:SetAttribute("At", clock())
	end

	event.OnServerEvent:Connect(function(player: Player, op: any)
		local t = os.clock()
		if op ~= "leap" or t - (last[player.UserId] or 0) < 0.4 then
			return
		end
		last[player.UserId] = t
		local uid = player.UserId
		if not self:leap(uid, carOf(player), clock()) then
			event:FireClient(player, { op = "miss" })
			return
		end
		local x, _, z, dx, dz = self:where()
		local w = B.way(self.k)
		local _, y = B.at(w, self.s)
		y += (B.hop(w, self.s, self.dir))
		tell()
		event:FireClient(player, { op = "leap", x = x, y = y, z = z, dx = dx, dz = dz })
		-- (The leap itself takes a moment on their screen; the car's rolled on by then.)
		task.wait(0.55)
		if not self:holding(uid) then
			return
		end
		self.s += B.LEAP_PACE * 0.5 * self.dir
		x, _, z, dx, dz = self:where()
		_, y = B.at(w, self.s)
		y += (B.hop(w, self.s, self.dir))
		local at = Vector3.new(x, y + 0.5, z)
		if rentals.give(player, Server.RIDE, CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)), opts.rentalOpts) then
			self.hold.at = clock()
			event:FireClient(player, { op = "hold", dx = dx, dz = dz })
		else
			self.hold, self.mode = nil, "bolt"
			event:FireClient(player, { op = "miss" })
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		local uid = player.UserId
		self:leave(uid)
		last[uid], shown[uid], busy[uid] = nil, nil, nil
	end)

	tell()
	info.Parent = ReplicatedStorage
	local acc, slow, told = 0, 0, ""
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		local step = math.min(acc, 0.5)
		acc = 0
		slow += step
		local now = clock()
		local cars: { [number]: Car } = {}
		local list = Players:GetPlayers()
		for _, player in list do
			cars[player.UserId] = carOf(player) :: any
		end
		local ok, out = pcall(self.step, self, step, now, cars, quests.state, today())
		if not ok then
			warn(`[Breakaway] {out}`)
			return
		end
		for _, o in out :: { any } do
			local player = Players:GetPlayerByUserId(o[1])
			local e = o[2]
			if not player then
				continue
			end
			if e.op == "link" then
				task.spawn(link, player, e.k)
			elseif e.op == "won" then
				task.spawn(won, player)
			elseif e.op == "seen" then
				if quests.loaded[o[1]] then
					quests:mark(o[1], B.SEEN_KEY, 1)
					show(player)
				end
			else
				if e.op == "thrown" or e.op == "off" then
					giveBack(player)
				end
				event:FireClient(player, e)
			end
		end
		-- How each chase is going, five times a second.
		if slow >= 0.2 then
			slow = 0
			for uid, c in self.chases do
				local player = Players:GetPlayerByUserId(uid)
				if player and not self:holding(uid) then
					event:FireClient(player, { op = "run", what = c.what, fuel = c.fuel / B.TANK, far = c.far / B.LOSE, dry = if c.dry then c.dry / B.LEAP_TIME else nil })
				end
			end
			for _, player in list do
				show(player)
			end
		end
		local x, _, z = self:where()
		for _, player in list do
			local car = cars[player.UserId]
			if car and (car.x - x) ^ 2 + (car.z - z) ^ 2 < 2600 * 2600 then
				pose:FireClient(player, now, self.k, self.s, self.v, self.dir, self.mode, self.from, self.side)
			end
		end
		-- (Where it is, for everyone: as it changes, and every few seconds.)
		local key = `{self.k}{self.mode}{self.dir}`
		if key ~= told or now - (info:GetAttribute("At") :: number) > 5 then
			told = key
			tell()
		end
	end)
	return self
end

return Server
