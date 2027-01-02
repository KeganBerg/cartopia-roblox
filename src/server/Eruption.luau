--!strict
-- The Lava Run on the server (shared/Eruption has the rules, client/Eruption drives and draws it).
-- A player puts their name down by the gate; as the next wave's count begins their car's put on the
-- grid; from then on the server watches it down the road, through every gate in order, ahead of the
-- lava. How far ahead they get out is what counts: medals pay once a week, the week's best goes on the
-- board (server/Stunts, "LavaRun_<week>") and whoever's top wears the title. Caught, the car's put back
-- at the top, unharmed, and down for the next wave.
--
-- ReplicatedStorage.LavaRunBoard (StringValue): JSON rows { name, score }, best first (score: hundredths
-- of a second ahead). Player attributes: EmberRun (Eruption.encode), LavaBest (this week's), LavaTitle.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Eruption = shared("Eruption")
local Island = shared("Island")
local Stunts = (if roblox then require(script.Parent.Stunts) else (require :: any)("./Stunts")) :: any
local RacePasses = (if roblox then require(script.Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

local Server = {}
Server.__index = Server

Server.ROWS = 5 -- on the board
Server.MOST = math.floor((Eruption.REACH - Eruption.LEAST) * 100) -- nobody's further ahead than this
Server.NEAR = 260 -- studs from the line they've to be, to go down for a wave and when it's called
Server.SLOW = 2.5 -- seconds the server's sight of a car may lag before the lava has it
Server.OFF = 60 -- studs off the road's middle
Server.STRAY = 5 -- seconds off it before the run's over
Server.JUMP = 90 -- studs between two looks: moved by something else

export type Car = { x: number, y: number, z: number, driving: boolean }
type Run = { goAt: number, next: number, x: number, z: number, lastSeen: number, stray: number, passes: any? }

-- opts: { sideQuests, pay(userId, coins, gems), backend, time }.
function Server.new(opts: any): any
	local clock: () -> number = opts.time or os.time
	return setmetatable({
		opts = opts,
		clock = clock,
		stunts = Stunts.new(opts.backend, os.clock, function(): string
			return tostring(Eruption.week(clock()))
		end, Server.MOST, "LavaRun"),
		down = {} :: { [number]: number }, -- by when their wave goes
		tried = {} :: { [number]: number }, -- the eruption they last had a go in
		long = {} :: { [number]: number }, -- how long their car is
		runs = {} :: { [number]: Run },
	}, Server)
end

function Server.kept(self: any, userId: number): any
	return Eruption.kept(self.opts.sideQuests.state[userId], Eruption.week(self.clock()))
end
function Server.racing(self: any, userId: number): boolean
	return self.runs[userId] ~= nil
end
local function far(x: number, z: number): number
	local lx, _, lz = Eruption.at(0)
	return math.sqrt((x - lx) ^ 2 + (z - lz) ^ 2)
end
function Server.near(x: number, y: number, z: number): boolean
	local _, ly = Eruption.at(0)
	return far(x, z) < Server.NEAR and math.abs(y - ly) < 45
end

-- Down for the next wave with a box free: when it goes. Nil if every one left this eruption's full.
-- Somebody who hasn't had a go this eruption comes before anyone who has: they take the box of one of
-- those, who's moved to a later wave if there's room (the second and third results: who, and when they go
-- now, if they still do).
function Server.join(self: any, userId: number, now: number): (number?, number?, number?)
	local first = Eruption.nextWave(now)
	local this = Eruption.next(now)
	local go = first
	while go - first < 300 do
		local n = 0
		local again: number? = nil
		for uid, at in self.down do
			if at == go and uid ~= userId then
				n += 1
				if self.tried[uid] == this and (again == nil or uid < again) then
					again = uid
				end
			end
		end
		if n < Eruption.SLOTS then
			self.down[userId] = go
			return go
		elseif again and self.tried[userId] ~= this then
			self.down[userId] = go
			self.down[again] = nil
			return go, again, (self:join(again, now))
		end
		go = Eruption.nextWave(go)
	end
	return nil
end
-- Who's down for what, for every screen (shared/Eruption.free).
function Server.places(self: any, now: number): string
	local this = Eruption.next(now)
	local waves: { [number]: { number } } = {}
	for uid, go in self.down do
		local w = waves[go] or { 0, 0 }
		w[1] += 1
		w[2] += if self.tried[uid] == this then 1 else 0
		waves[go] = w
	end
	local out = {}
	for go, w in waves do
		table.insert(out, `{math.floor(go + 0.5)}:{w[1]}:{w[2]}`)
	end
	table.sort(out)
	return table.concat(out, ",")
end
-- Caught: down for the next wave with room, if there's another this eruption.
function Server.again(self: any, userId: number, now: number): number?
	local go = Eruption.nextWave(now)
	return if go - now < 200 then (self:join(userId, now)) else nil
end
-- Everyone whose wave's count has come, off the list.
function Server.called(self: any, now: number): { { number } }
	local out = {}
	for uid, go in self.down do
		if now >= go - Eruption.COUNT then
			self.down[uid] = nil
			if now < go + 1 then
				table.insert(out, { uid, go })
			end
		end
	end
	-- (The longest at the back: nobody's waiting behind them.)
	local long = self.long
	table.sort(out, function(a, b)
		local p, q = long[a[1]] or 15, long[b[1]] or 15
		return if p ~= q then p < q else a[1] < b[1]
	end)
	return out
end
function Server.begin(self: any, userId: number, go: number, x: number, z: number)
	self.tried[userId] = Eruption.next(go)
	self.runs[userId] = { goAt = go, next = 1, x = x, z = z, lastSeen = go, stray = 0 }
end
function Server.leave(self: any, userId: number)
	self.runs[userId] = nil
	self.down[userId] = nil
end
function Server.forget(self: any, userId: number)
	self:leave(userId)
	self.long[userId] = nil
	self.tried[userId] = nil
	self.stunts.bests[userId] = nil
	self.stunts.lastRun[userId] = nil
end

-- A gate the player's own device says it drove through (server/RacePasses).
function Server.pass(self: any, userId: number, i: any, at: any, now: number)
	local run = self.runs[userId]
	if run then
		RacePasses.report(run, Eruption.GATES, Eruption.RADIUS, i, at, now)
	end
end

-- One look at every runner's car (nil: no character). What's become of each it's over for:
-- { userId, "caught" | "car" | "off" | "warp" } or { userId, "home", secs }.
function Server.step(self: any, cars: { [number]: Car? }, now: number): { { any } }
	local out: { { any } } = {}
	for uid, run: Run in self.runs do
		local car = cars[uid]
		local function over(why: string, secs: number?)
			self.runs[uid] = nil
			table.insert(out, { uid, why, secs })
		end
		if not car or not car.driving then
			if now > run.goAt - 2 then
				over("car")
			end
			continue
		end
		if now < run.goAt then
			run.x, run.z, run.lastSeen = car.x, car.z, now
			continue
		end
		if RacePasses.warped(run, car.x, car.z, now, Server.JUMP) then
			over("warp")
			continue
		end
		local px, pz, was = run.x, run.z, math.max(run.lastSeen, run.goAt)
		local finished: number? = nil
		while run.next <= #Eruption.GATES do
			local g = Eruption.GATES[run.next]
			local dx, dz = car.x - px, car.z - pz
			local len = dx * dx + dz * dz
			local f = if len < 1e-9 then 0 else math.clamp(((g[1] - px) * dx + (g[3] - pz) * dz) / len, 0, 1)
			if math.sqrt((g[1] - px - dx * f) ^ 2 + (g[3] - pz - dz * f) ^ 2) > Eruption.RADIUS then
				break
			end
			if run.next == #Eruption.GATES then
				finished = was + (now - was) * f - run.goAt
			end
			run.next += 1
		end
		run.next = math.max(run.next, RacePasses.reached(run, Eruption.GATES))
		finished = RacePasses.finish(run, Eruption.GATES, car.x, car.z, now, finished)
		run.x, run.z = car.x, car.z
		if finished then
			over(if finished < Eruption.LEAST then "warp" elseif finished >= Eruption.REACH then "caught" else "home", finished)
			continue
		end
		local d, _, off = Eruption.where(car.x, car.y, car.z)
		local waiting = RacePasses.pending(run, Eruption.GATES, now)
		if off > Server.OFF then
			run.stray += now - run.lastSeen
			if run.stray > Server.STRAY and not waiting then
				run.lastSeen = now
				over("off")
				continue
			end
		else
			run.stray = 0
		end
		run.lastSeen = now
		if not waiting and now - run.goAt - Server.SLOW > Eruption.reaches(d + Eruption.TOUCH) then
			over("caught")
		end
	end
	return out
end

export type Result = { op: string, lead: number, medal: number, coins: number, gems: number, first: boolean, out: boolean, best: number, beat: boolean, place: number?, week: number }
-- Out ahead of it: this week's medals paid (each once), the score on the board, the forge's door open.
function Server.finish(self: any, userId: number, name: string, secs: number): Result
	local sq = self.opts.sideQuests
	local week = Eruption.week(self.clock())
	local lead = Eruption.lead(secs)
	local medal = Eruption.medal(lead)
	local had = Eruption.kept(sq.state[userId], week)
	local coins, gems = 0, 0
	for i = had.medal + 1, medal do
		coins += Eruption.PAY[i].coins
		gems += Eruption.PAY[i].gems
	end
	if coins > 0 then
		-- (Paid, then marked: if it couldn't be paid it can still be won.)
		if self.opts.pay(userId, coins, gems) then
			sq:mark(userId, Eruption.MEDAL_KEY, week * 4 + medal)
		else
			coins, gems = 0, 0
		end
	end
	local first = medal >= 3 and sq:mark(userId, Eruption.GOLD_KEY, 1)
	local out = sq:mark(userId, Eruption.OUT_KEY, 1)
	local score = math.clamp(math.floor(lead * 100), 1, Server.MOST)
	sq:mark(userId, Eruption.BEST_KEY, score)
	local best, beat = self.stunts:submit(userId, name, score)
	return { op = "home", lead = score, medal = medal, coins = coins, gems = gems, first = first == true, out = out == true, best = best, beat = beat, place = self.stunts:placeOf(userId), week = week }
end
function Server.legend(self: any, userId: number): boolean
	return self.stunts:placeOf(userId) == 1
end

-- ---- In Roblox ---------------------------------------------------------------------------------------

-- opts also: place(player, cframe) puts their car (them in it) there; busy(player): racing elsewhere.
function Server.start(remotes: Instance, opts: any): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	opts.time = function(): number
		return workspace:GetServerTimeNow()
	end
	local self = Server.new(opts)
	local event = Instance.new("RemoteEvent")
	event.Name = "LavaRun"
	event.Parent = remotes
	local board = Instance.new("StringValue")
	board.Name = "LavaRunBoard"
	board.Value = "[]"
	board.Parent = game:GetService("ReplicatedStorage")
	local refresh = (require(script.Parent.WeeklyBoard) :: any).start(self, board, {
		attr = "LavaTitle",
		best = "LavaBest",
		title = Eruption.TITLE,
		icon = "🌋",
		color = "#ffb347",
		stroke = "#5a1606",
		rows = Server.ROWS,
		label = Eruption.NAME,
	})
	local sq = opts.sideQuests

	local function carOf(player: Player): Car?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local p = root.Position
		return { x = p.X, y = p.Y, z = p.Z, driving = player:GetAttribute("Driving") == true }
	end
	local function show(player: Player)
		if sq.loaded[player.UserId] then
			local now = Eruption.encode(self:kept(player.UserId), Eruption.week(self.clock()))
			if player:GetAttribute(Eruption.ATTR) ~= now then
				player:SetAttribute(Eruption.ATTR, now)
			end
		end
	end
	local function slot(i: number): CFrame
		local d, u = Eruption.slot(i)
		d -= 9 -- (a car's middle: its own screen sets its nose to the line)
		local x, y, z = Eruption.beside(d, u)
		local _, _, _, dx, dz = Eruption.at(d)
		return CFrame.lookAt(Vector3.new(x, y + 1, z), Vector3.new(x + dx, y + 1, z + dz))
	end
	-- The car park, in from the road: out of the lava's way.
	-- Each car in a space of its own there (several come at once: the card's GO, or all caught together).
	local given: { { x: number, z: number, t: number, uid: number } } = {}
	local function safe(player: Player): CFrame
		local cars: { { x: number, z: number } } = {}
		for _, other in Players:GetPlayers() do
			local c = other ~= player and carOf(other)
			if c then
				table.insert(cars, c)
			end
		end
		for k = #given, 1, -1 do
			if os.clock() - given[k].t > 4 or given[k].uid == player.UserId then
				table.remove(given, k)
			else
				table.insert(cars, given[k])
			end
		end
		local x, y, z, dx, dz = Eruption.parking(Eruption.parkAt(cars))
		table.insert(given, { x = x, z = z, t = os.clock(), uid = player.UserId })
		return CFrame.lookAt(Vector3.new(x, y + 1, z), Vector3.new(x + dx, y + 1, z + dz))
	end
	self.safe = safe
	-- How it goes, in Roblox's own analytics (as server/FrameStats): "LavaRun" by what happened.
	local function tell(player: Player, what: string)
		task.spawn(pcall, function()
			local key = (Enum.AnalyticsCustomFieldKeys :: any).CustomField01.Name
			game:GetService("AnalyticsService"):LogCustomEvent(player, "LavaRun", 1, { [key] = what })
		end)
	end
	self.tell = tell

	local last: { [number]: number } = {}
	event.OnServerEvent:Connect(function(player: Player, op: any, a: any, b: any)
		local uid = player.UserId
		local now = workspace:GetServerTimeNow()
		if op == "pass" then
			self:pass(uid, a, b, now)
			return
		end
		if now - (last[uid] or 0) < 0.5 then
			return
		end
		last[uid] = now
		local car = carOf(player)
		if op == "join" then
			if not car or not sq.loaded[uid] or not Server.near(car.x, car.y, car.z) then
				event:FireClient(player, { op = "no", why = "far" })
			elseif opts.busy(player) then
				event:FireClient(player, { op = "no", why = "race" })
			elseif Eruption.nextWave(now) - now > 1500 then
				event:FireClient(player, { op = "no", why = "calm" })
			else
				-- (a: how long their car is, as their screen measured it: only for who waits where.)
				self.long[uid] = if type(a) == "number" and a > 4 and a < 30 then a else nil
				local go, moved, to = self:join(uid, now)
				local other = moved and Players:GetPlayerByUserId(moved)
				if other then
					event:FireClient(other, { op = "moved", go = to })
				end
				event:FireClient(player, if go then { op = "down", go = go } else { op = "no", why = "full" })
			end
		elseif op == "quit" then
			self:leave(uid)
			event:FireClient(player, { op = "quit" })
		elseif op == "caught" and self.runs[uid] then
			-- (Their own screen says so first: nobody claims it who isn't.)
			self.runs[uid] = nil
			opts.place(player, safe(player))
			tell(player, "caught")
			event:FireClient(player, { op = "caught", go = self:again(uid, now) })
		elseif op == "hot" and car and not self.runs[uid] then
			-- Somebody else's car standing in its way: up to the car park, if the lava's near them.
			local st = Eruption.state(now)
			local d, _, off = Eruption.where(car.x, car.y, car.z)
			if st.phase == "on" and off < 40 and car.driving then
				local _ = d
				opts.place(player, safe(player))
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		self:forget(player.UserId)
		last[player.UserId] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(3)
			for _, player in Players:GetPlayers() do
				show(player)
			end
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local places = if next(self.down) == nil then "" else self:places(workspace:GetServerTimeNow())
		if board:GetAttribute("Places") ~= places then
			board:SetAttribute("Places", places)
		end
		if next(self.runs) == nil and next(self.down) == nil then
			return
		end
		local now = workspace:GetServerTimeNow()
		for i, c in self:called(now) do
			local player = Players:GetPlayerByUserId(c[1])
			local car = player and carOf(player)
			if player and car then
				if not Server.near(car.x, car.y, car.z) then
					event:FireClient(player, { op = "no", why = "late" })
				elseif opts.busy(player) then
					event:FireClient(player, { op = "no", why = "race" })
				else
					local at = slot(i)
					-- (On the list before the car's moved: whoever asks now is told they're racing. Each on their
					-- own: the ground may still be on its way to one of them.)
					self:begin(c[1], c[2], at.X, at.Z)
					task.spawn(function()
						if opts.place(player, at) then
							tell(player, "raced")
							event:FireClient(player, { op = "grid", go = c[2], slot = i })
						else
							self.runs[c[1]] = nil
							event:FireClient(player, { op = "no", why = "car" })
						end
					end)
				end
			end
		end
		local cars: { [number]: Car? } = {}
		for uid in self.runs do
			local player = Players:GetPlayerByUserId(uid)
			cars[uid] = if player then carOf(player) else nil
		end
		for _, r in self:step(cars, now) do
			local player = Players:GetPlayerByUserId(r[1])
			if not player then
				continue
			end
			if r[2] == "home" then
				local ok, e = pcall(self.finish, self, r[1], player.DisplayName, r[3])
				if ok then
					show(player)
					tell(player, string.lower(Eruption.MEDALS[e.medal] or "home"))
					event:FireClient(player, e)
					task.spawn(function()
						pcall(refresh)
					end)
				else
					warn("Lava Run finish:", e)
					event:FireClient(player, { op = "over", why = "warp" })
				end
			elseif r[2] == "caught" then
				opts.place(player, safe(player))
				tell(player, "caught")
				event:FireClient(player, { op = "caught", go = self:again(r[1], now) })
			else
				event:FireClient(player, { op = "over", why = r[2] })
			end
		end
	end)
	return self
end

return Server
