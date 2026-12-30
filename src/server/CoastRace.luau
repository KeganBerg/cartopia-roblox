--!strict
-- Coast to Coast on the server (shared/CoastRace has the race; client/CoastRace draws it). RACE puts a
-- player and their own car on the line behind the start arch, from anywhere; the line waits a little for
-- others, computer drivers take the empty places, and everyone starts together. The server keeps the
-- clock from where it sees each car, with each player's own reports for a car it sees late
-- (server/RacePasses); pays each stage as it's finished; puts a car that's lost or stuck back on the road
-- at its last checkpoint; judges the pit stops' tap; and pays Kegan's prizes at the finish and to the
-- week's best three.
--
--   CoastRace   RemoteEvent
--     client -> server  ("join") | ("quit") | ("back") | ("pass", i, at) | ("tap", at)
--     server -> client  { op = "line", goAt, grid, week, pi, humans, bots }   on the line
--                       { op = "field", goAt, pi, humans, bots }   somebody came or left the line
--                       { op = "cp", i }
--                       { op = "stage", i, coins }                 a stage finished, and paid
--                       { op = "at", list = { { id, s, ms? } } }   where the players are along the way
--                       { op = "pit", k, at }                      stopped in pit k's box: its bar runs
--                       { op = "pitdone", k, ok, till }            the tap judged; go at `till`
--                       { op = "back", i, why }                    put the car at checkpoint i (0: the line)
--                       { op = "done", ms, place, medal, coins, finish, pb, best, firstGold, allGold, golds, rank }
--                       { op = "cancel", why }                     "quit" "car" "idle" "time"
--                       { op = "no", why }                         "car" "race" "load"
--   CoastBoard  StringValue  the week's best, best first: [{ name, score }] (score: Server.CAP - ms)
--   CoastKings  StringValue  last week's best three: [{ name }]
--   Player attributes: CoastMedals ("3,0,2,0", by forecast), CoastBests (ms, by forecast), CoastWeek (the
--   week's best score), KingTitle (the title, for the week it's theirs)
--
-- The race itself (new ... step) is plain Luau: tests/coastrace.luau runs it.

local game_ = (getfenv(1) :: any).game
local C = (if game_
	then require(game_:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CoastRace"))
	else (require :: any)("../shared/CoastRace")) :: any
local RacePasses = (if game_ then require((script :: any).Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

local Server = {}
Server.__index = Server

Server.CAP = 3600000 -- a board score is this less the time (ms): more is better
Server.OUT = 4 -- seconds out of the car that's out of the race
Server.CATCH_UP = 1 -- checkpoints in a row that may be missed (server/StoryRace)
Server.TELL = 0.4 -- seconds between looks at where everyone is
Server.BACK_WAIT = 3 -- seconds a car sent back has to be there before it's sent again
Server.BACK_EVERY = 4 -- and between the times a player may ask to be

export type Car = { x: number, z: number, speed: number, driving: boolean }
export type Human = { id: number, name: string, grid: number, model: string?, pi: number }
type Run = {
	heat: any,
	me: Human,
	goAt: number,
	next: number,
	x: number?,
	z: number?,
	s: number, -- studs along the way
	lastSeen: number?,
	lastAt: number, -- when the last checkpoint was passed
	stage: number, -- stages finished
	coins: number,
	outAt: number?, -- when they were first seen out of the car
	offAt: number?, -- ... far off the way
	backAt: number?, -- when they were last sent back
	landed: boolean?, -- ... and whether they've been seen there
	pits: { [number]: boolean },
	pit: { k: number, at: number }?, -- stopped, the bar running
}
export type Heat = {
	goAt: number,
	week: number,
	seed: number,
	pi: number,
	closed: boolean, -- the countdown's on: nobody more
	humans: { [number]: Human },
	bots: { any },
	finished: { any }, -- the players in, by time: { id, name, ms, place }
	toldAt: number,
}

-- cars(pi, seed): what computer drivers drive against a car of that PI, { model, color } each.
function Server.new(cars: (number, number) -> { any })
	return setmetatable({ runs = {} :: { [number]: Run }, line = nil :: Heat?, heats = {} :: { Heat }, cars = cars, seed = 0 }, Server)
end

local function field(heat: Heat): { [string]: any }
	local humans: { any } = {}
	for _, h in heat.humans do
		table.insert(humans, { id = h.id, name = h.name, grid = h.grid })
	end
	table.sort(humans, function(a, b)
		return a.grid < b.grid
	end)
	return { op = "field", goAt = heat.goAt, pi = heat.pi, humans = humans, bots = heat.bots }
end

-- The computer drivers for the places left, matched to the players' cars (their average).
local function fill(self: any, heat: Heat)
	local sum, n = 0, 0
	local taken: { [number]: boolean } = {}
	for _, h in heat.humans do
		sum += h.pi
		n += 1
		taken[h.grid] = true
	end
	if n > 0 then
		heat.pi = math.floor(sum / n + 0.5)
	end
	heat.bots = C.bots(heat.seed, heat.pi, taken, self.cars(heat.pi, heat.seed))
end

function Server.racing(self: any, uid: number): boolean
	return self.runs[uid] ~= nil
end

-- Onto the line (a new one, if there's none waiting). Returns their event, and everyone's else on it.
-- week: C.week now.
function Server.join(self: any, uid: number, name: string, pi: number, now: number, week: number): ({ [string]: any }?, { [number]: { any } })
	local out: { [number]: { any } } = {}
	if self.runs[uid] then
		return nil, out
	end
	local heat: Heat? = self.line
	if not heat or heat.closed or now > heat.goAt - C.COUNT - 1 or heat.week ~= week then
		self.seed = (self.seed * 31 + math.floor(now * 10) + uid) % 1000003
		heat = { goAt = now + C.WAIT + C.COUNT, week = week, seed = self.seed, pi = pi, closed = false, humans = {}, bots = {}, finished = {}, toldAt = 0 }
		self.line = heat
		table.insert(self.heats, heat)
	end
	local h = heat :: Heat
	local used: { [number]: boolean } = {}
	for _, o in h.humans do
		used[o.grid] = true
	end
	local grid = 1
	for _, g in C.TAKE do
		if not used[g] then
			grid = g
			break
		end
	end
	local me: Human = { id = uid, name = name, grid = grid, pi = pi }
	h.humans[uid] = me
	fill(self, h)
	local s, r = C.slot(grid)
	local x, _, z = C.at(s, r)
	self.runs[uid] = { heat = h, me = me, goAt = h.goAt, next = 1, x = x, z = z, s = s, lastAt = h.goAt, stage = 0, coins = 0, pits = {} }
	-- (A full line goes straight into its countdown.)
	local n = 0
	for _ in h.humans do
		n += 1
	end
	if n >= C.FIELD then
		h.closed = true
		self.line = nil
		h.goAt = math.min(h.goAt, now + C.COUNT + 1)
		for id in h.humans do
			self.runs[id].goAt = h.goAt
			self.runs[id].lastAt = h.goAt
		end
	end
	local f = field(h)
	for id in h.humans do
		if id ~= uid then
			out[id] = { f }
		end
	end
	local e = table.clone(f)
	e.op, e.grid, e.week = "line", grid, week
	return e, out
end

-- Out of the race, whatever the reason. Before GO their place goes to a computer driver.
local function drop(self: any, uid: number, out: { [number]: { any } }, now: number)
	local run: Run? = self.runs[uid]
	if not run then
		return
	end
	self.runs[uid] = nil
	local heat: Heat = run.heat
	heat.humans[uid] = nil
	if next(heat.humans) == nil then
		if self.line == heat then
			self.line = nil
		end
		local i = table.find(self.heats, heat)
		if i then
			table.remove(self.heats, i)
		end
		return
	end
	if now < heat.goAt then
		fill(self, heat)
		local f = field(heat)
		for id in heat.humans do
			out[id] = out[id] or {}
			table.insert(out[id], f)
		end
	end
end

function Server.quit(self: any, uid: number, now: number): { [number]: { any } }
	local out: { [number]: { any } } = {}
	local run = self.runs[uid]
	if run then
		out[uid] = { { op = "cancel", why = "quit", coins = run.coins } }
		drop(self, uid, out, now)
	end
	return out
end

function Server.pass(self: any, uid: number, i: any, at: any, now: number)
	local run = self.runs[uid]
	if run and not run.backAt then
		RacePasses.report(run, C.checkpoints(), C.RADIUS, i, at, now)
	end
end

-- Send a car back to its last checkpoint.
local function back(run: Run, why: string, now: number): { [string]: any }
	local cps = C.checkpoints()
	local c = cps[run.next - 1]
	if c then
		run.x, run.z, run.s = c[1], c[3], c[6]
	else
		local s, r = C.slot(run.me.grid)
		local x, _, z = C.at(s, r)
		run.x, run.z, run.s = x, z, s
	end
	run.backAt, run.landed, run.offAt = now, false, nil
	run.pit = nil
	RacePasses.back(run, now)
	return { op = "back", i = run.next - 1, why = why }
end

-- The player asked for it (R, or the button on the screen).
function Server.reset(self: any, uid: number, now: number): { [string]: any }?
	local run: Run? = self.runs[uid]
	if not run or now < run.goAt or (run.backAt and now - run.backAt < Server.BACK_EVERY) or run.pit then
		return nil
	end
	return back(run, "asked", now)
end

-- The tap in a pit stop, at server time `at` by the player's own clock. The bar began when the server
-- saw them stop, so only the last moment's delay is taken on trust.
function Server.tap(self: any, uid: number, at: any, now: number): { [string]: any }?
	local run: Run? = self.runs[uid]
	local pit = run and run.pit
	if not run or not pit or type(at) ~= "number" or at ~= at or at > now + 0.3 or at < now - 1.5 or at < pit.at then
		return nil
	end
	run.pit = nil
	run.pits[pit.k] = true
	local ok = C.tap(at - pit.at)
	run.lastAt = now
	return { op = "pitdone", k = pit.k, ok = ok, till = math.max(pit.at + (if ok then C.PIT_PERFECT else C.PIT_MISS), at + 0.5) }
end

-- Where along the look a -> b the car passed nearest p (0..1), and how near.
local function pass(ax: number, az: number, bx: number, bz: number, px: number, pz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local f = if len2 < 1e-9 then 0 else math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1)
	return f, math.sqrt((px - ax - dx * f) ^ 2 + (pz - az - dz * f) ^ 2)
end

-- One look at every racer's car. Returns each racer's events, what to pay ({ uid, coins }) and the
-- finishes ({ uid, ms, place, week, pi, coins }): the caller pays, saves and sends "done".
function Server.step(self: any, cars: { [number]: Car? }, now: number): ({ [number]: { any } }, { { any } }, { any })
	local out: { [number]: { any } } = {}
	local pay: { { any } } = {}
	local done: { any } = {}
	local function send(uid: number, e: { [string]: any })
		out[uid] = out[uid] or {}
		table.insert(out[uid], e)
	end
	local cps = C.checkpoints()
	local stages = C.stages()
	-- (A list of who's in first: racers drop out as it goes.)
	local ids = {}
	for uid in self.runs do
		table.insert(ids, uid)
	end
	for _, uid in ids do
		local run: Run = self.runs[uid]
		local car = cars[uid]
		local function leave(why: string)
			send(uid, { op = "cancel", why = why, coins = run.coins })
			drop(self, uid, out, now)
		end
		if not car or not car.driving then
			run.outAt = run.outAt or now
			if now - (run.outAt :: number) > (if now < run.goAt then C.WAIT else Server.OUT) then
				leave("car")
			end
			continue
		end
		run.outAt = nil
		if now < run.goAt then
			continue -- (held on the line by their own screen)
		end
		if run.backAt then
			-- (Sent back: nothing counts till they're there.)
			if (car.x - (run.x :: number)) ^ 2 + (car.z - (run.z :: number)) ^ 2 < 70 * 70 then
				run.landed = true
				run.backAt = nil
				run.x, run.z = car.x, car.z
				run.lastSeen = now
				run.lastAt = now
			elseif now - run.backAt > Server.BACK_WAIT then
				send(uid, back(run, "again", now))
			end
			continue
		end
		if RacePasses.warped(run, car.x, car.z, now, C.JUMP) then
			send(uid, back(run, "warp", now))
			continue
		end
		local px, pz = run.x :: number, run.z :: number
		local prevAt = run.lastSeen or run.goAt
		local finished: number? = nil
		local before = run.next
		while run.next <= #cps do
			local f, i = 0, nil :: number?
			for k = run.next, math.min(run.next + Server.CATCH_UP, #cps) do
				local cp = cps[k]
				local along, d = pass(px, pz, car.x, car.z, cp[1], cp[3])
				local onward = k == run.next or (car.x - px) * cp[4] + (car.z - pz) * cp[5] > 0
				if d <= C.RADIUS and onward then
					f, i = along, k
					break
				end
			end
			if not i then
				break
			end
			run.next = i
			if i == #cps then
				finished = prevAt + (now - prevAt) * f - run.goAt
				run.next += 1
				break
			end
			run.next += 1
		end
		while run.next < RacePasses.reached(run, cps) do
			run.next += 1
		end
		if run.next > before then
			run.lastAt = now
			send(uid, { op = "cp", i = math.min(run.next, #cps) - 1 })
		end
		local s, _, off = C.locate(car.x, car.z, run.s, 200, 900)
		run.x, run.z, run.lastSeen = car.x, car.z, now
		if off < C.OFF then
			run.s = s
			run.offAt = nil
		end
		-- Stages behind them, paid there and then.
		local passed = if run.next > 1 then cps[math.min(run.next, #cps + 1) - 1][6] else 0
		finished = RacePasses.finish(run, cps, car.x, car.z, now, finished)
		while stages[run.stage + 1] and (if run.stage + 1 == #stages then finished ~= nil else passed >= stages[run.stage + 1].to - 0.01) do
			run.stage += 1
			run.coins += C.STAGE_COINS
			table.insert(pay, { uid, C.STAGE_COINS })
			send(uid, { op = "stage", i = run.stage, coins = C.STAGE_COINS })
		end
		if finished then
			local heat: Heat = run.heat
			local ms = math.floor(finished * 1000 + 0.5)
			local me = { id = uid, name = run.me.name, ms = ms, place = 0 }
			local place = RacePasses.rank(heat.finished, me)
			for _, b in heat.bots do
				if b.secs * 1000 < ms then
					place += 1
				end
			end
			for id in heat.humans do
				send(id, { op = "in", id = uid, ms = ms })
			end
			table.insert(done, { uid = uid, ms = ms, place = math.min(place, C.FIELD), week = heat.week, pi = run.me.pi, stageCoins = run.coins })
			drop(self, uid, out, now)
			continue
		end
		if RacePasses.pending(run, cps, now) then
			continue
		end
		-- A pit stop: stopped in a box not used yet.
		if not run.pit then
			local k = if car.speed < C.PIT_STOP then C.pitAt(car.x, car.z, run.s) else nil
			if k and not run.pits[k] then
				run.pit = { k = k, at = now }
				send(uid, { op = "pit", k = k, at = now })
			end
		elseif now - run.pit.at > C.PIT_MISS + 1.5 then
			-- (No tap: a slow stop, but the tank's full and the tyres are on.)
			local pit = run.pit :: any
			run.pit = nil
			run.pits[pit.k] = true
			run.lastAt = now
			send(uid, { op = "pitdone", k = pit.k, ok = false, till = now })
		end
		if off >= C.OFF then
			run.offAt = run.offAt or now
			if now - (run.offAt :: number) > C.LOST then
				send(uid, back(run, "off", now))
				continue
			end
		end
		if now - run.goAt > C.LIMIT then
			leave("time")
		elseif now - run.lastAt > C.IDLE then
			leave("idle")
		end
	end
	for _, heat in self.heats do
		-- The line closes when the countdown starts.
		if not heat.closed and now >= heat.goAt - C.COUNT then
			heat.closed = true
			if self.line == heat then
				self.line = nil
			end
		end
		if now >= heat.goAt and now - heat.toldAt >= Server.TELL then
			heat.toldAt = now
			local list, n = {}, 0
			for id in heat.humans do
				table.insert(list, { id, math.floor(self.runs[id].s) })
				n += 1
			end
			if n > 1 then
				for id in heat.humans do
					send(id, { op = "at", list = list })
				end
			end
		end
	end
	return out, pay, done
end

-- ---- The week's prizes --------------------------------------------------------------------------------

-- The weeks (before `week`) whose board this player finished in the top three of and hasn't been paid
-- for, oldest first: { week, place }. tops: week -> its best three, { id } each.
function Server.unpaid(st: { [string]: number }, uid: number, week: number, tops: { [number]: { any } }): { { number } }
	local out: { { number } } = {}
	for w = week - Server.WEEKS_BACK, week - 1 do
		if w > (st[C.WEEK_KEY] or 0) then
			for place, r in tops[w] or {} do
				if r.id == uid and C.WEEKLY[place] then
					table.insert(out, { w, place })
				end
			end
		end
	end
	return out
end
Server.WEEKS_BACK = 4 -- a week's prize waits this long for its winner to come back

-- ---- In the game -----------------------------------------------------------------------------------------

-- opts: sideQuests, place(player, cf), pay(uid, coins, gems), giveTitle(uid, title), giveCar(uid, id, name),
-- grantSkin(uid, id), busy(player), pool(pi, seed): computer drivers' cars, backend (server/Stunts).
function Server.start(remotes: Instance, opts: any): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local Stunts = require(script.Parent.Stunts) :: any
	local WeeklyBoard = require(script.Parent.WeeklyBoard) :: any

	local self: any = Server.new(opts.pool)
	local sq = opts.sideQuests
	local event = Instance.new("RemoteEvent")
	event.Name = "CoastRace"
	event.Parent = remotes
	local board = Instance.new("StringValue")
	board.Name = "CoastBoard"
	board.Value = "[]"
	board.Parent = remotes
	local kings = Instance.new("StringValue")
	kings.Name = "CoastKings"
	kings.Value = "[]"
	kings.Parent = remotes

	local function week(): number
		return C.week(os.time())
	end
	self.stunts = Stunts.new(opts.backend, os.clock, function(): string
		return tostring(week())
	end, Server.CAP, "CoastRuns")

	-- Past weeks' best three, read once each (they can't change: a race started before Monday counts for
	-- neither week).
	local tops: { [number]: { any } } = {}
	local triedAt: { [number]: number } = {}
	local function top3(w: number): { any }?
		if tops[w] or os.clock() - (triedAt[w] or -math.huge) < 60 then
			return tops[w]
		end
		triedAt[w] = os.clock()
		local ok, page = pcall(function()
			return opts.backend.ordered(`CoastRuns_{w}`):GetSortedAsync(false, 3):GetCurrentPage()
		end)
		if not ok or type(page) ~= "table" then
			return nil
		end
		local list = {}
		for _, e in page do
			local name = "Driver"
			pcall(function()
				local got = opts.backend.plain("StuntNames_v1"):GetAsync(e.key)
				name = if type(got) == "string" then got else name
			end)
			table.insert(list, { id = tonumber(e.key), name = name, points = e.value })
		end
		tops[w] = list
		return list
	end

	-- The title over last week's best three.
	function self.legend(me: any, uid: number): boolean
		for _, r in tops[week() - 1] or {} do
			if r.id == uid then
				return true
			end
		end
		return false
	end
	local refresh = WeeklyBoard.start(self, board, {
		attr = "KingTitle",
		best = "CoastWeek",
		title = C.WEEKLY_TITLE,
		icon = "👑",
		color = "#ffd23f",
		stroke = "#7a2e00",
		rows = 10,
		label = "Coast to Coast",
	})

	-- The arches, the pit stops and the two boards of the week's best (server/CoastSites).
	local Sites = require(script.Parent.CoastSites) :: any
	local boards = Sites.build(workspace)
	local function best()
		local ok, list = pcall(function()
			return HttpService:JSONDecode(board.Value)
		end)
		local rows = {}
		for _, r in if ok and type(list) == "table" then list else {} do
			table.insert(rows, { name = tostring(r.name), ms = Server.CAP - (tonumber(r.score) or 0) })
		end
		Sites.show(boards, rows)
	end
	board:GetPropertyChangedSignal("Value"):Connect(best)
	best()

	local function show(player: Player)
		local st = sq.state[player.UserId] or {}
		local m, b = {}, {}
		for _, f in C.FORECASTS do
			table.insert(m, tostring(st[C.medalKey(f.id)] or 0))
			table.insert(b, tostring(-(st[C.bestKey(f.id)] or 0)))
		end
		player:SetAttribute("CoastMedals", table.concat(m, ","))
		player:SetAttribute("CoastBests", table.concat(b, ","))
	end

	-- Everything they've won and haven't been given yet: each is marked only once it's in their hands, and
	-- tried again when they finish another race or come back.
	local settling: { [number]: boolean } = {}
	local function settle(uid: number)
		if settling[uid] or not sq.loaded[uid] then
			return
		end
		settling[uid] = true
		local ok, err = pcall(function()
			local st = sq.state[uid]
			local first, all = C.owed(st)
			if first and opts.pay(uid, C.FIRST_GOLD.coins, 0) then
				sq:mark(uid, C.GOLD_KEY, 1)
				opts.giveTitle(uid, C.FIRST_GOLD.title)
			end
			if (st[C.GOLD_KEY] or 0) >= 1 and (st[C.CAR_KEY] or 0) < 1 and opts.giveCar(uid, C.FIRST_GOLD.car, C.FIRST_GOLD.carName) then
				sq:mark(uid, C.CAR_KEY, 1)
			end
			if all and opts.grantSkin(uid, C.ALL_GOLD.paint) and opts.pay(uid, C.ALL_GOLD.coins, C.ALL_GOLD.gems) then
				sq:mark(uid, C.ALL_KEY, 1)
			end
			for _, w in Server.unpaid(st, uid, week(), tops) do
				local prize = C.WEEKLY[w[2]]
				if opts.pay(uid, prize.coins, prize.gems) then
					sq:mark(uid, C.WEEK_KEY, w[1])
					local player = Players:GetPlayerByUserId(uid)
					if player then
						event:FireClient(player, { op = "week", place = w[2], coins = prize.coins, gems = prize.gems })
					end
				else
					break -- (in order: a later week's mark would hide this one)
				end
			end
		end)
		settling[uid] = nil
		if not ok then
			warn(`Coast to Coast prizes: {err}`)
		end
	end

	local function carOf(player: Player): Car?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local p, v = root.Position, root.AssemblyLinearVelocity
		return { x = p.X, z = p.Z, speed = math.sqrt(v.X * v.X + v.Z * v.Z), driving = player:GetAttribute("Driving") == true }
	end
	local function send(out: { [number]: { any } })
		for uid, events in out do
			local player = Players:GetPlayerByUserId(uid)
			if player then
				for _, e in events do
					event:FireClient(player, e)
				end
			end
		end
	end

	local joining: { [number]: boolean } = {}
	local function join(player: Player)
		local uid = player.UserId
		if joining[uid] or self:racing(uid) then
			return
		end
		if not sq.loaded[uid] then
			event:FireClient(player, { op = "no", why = "load" })
			return
		end
		if opts.busy(player) then
			event:FireClient(player, { op = "no", why = "race" })
			return
		end
		joining[uid] = true
		-- Into their car by the line first (it can take a moment to load), then onto it.
		local function spot(g: number): CFrame
			local s, r = C.slot(g)
			local x, y, z, dx, dz = C.at(s, r)
			local at = Vector3.new(x, y, z)
			return CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
		end
		local okP, placed = pcall(opts.place, player, spot(C.TAKE[1]))
		local car = player.Character and player.Character:FindFirstChild("Car")
		local waited = 0
		while okP and placed and not car and waited < 3 do
			waited += task.wait(0.1)
			car = player.Character and player.Character:FindFirstChild("Car")
		end
		joining[uid] = nil
		if not player.Parent then
			return
		end
		if not okP or not placed or not car then
			event:FireClient(player, { op = "no", why = "car" })
			return
		end
		local pi = car:GetAttribute("PI")
		local e, out = self:join(uid, player.DisplayName, if type(pi) == "number" then pi else 60, workspace:GetServerTimeNow(), week())
		if not e then
			return
		end
		player.Character:PivotTo(spot(e.grid) + Vector3.new(0, 4, 0))
		event:FireClient(player, e)
		send(out)
	end

	local last: { [number]: number } = {}
	event.OnServerEvent:Connect(function(player: Player, op: any, a: any, b: any)
		local uid = player.UserId
		local now = workspace:GetServerTimeNow()
		if op == "pass" then
			self:pass(uid, a, b, now)
			return
		elseif op == "tap" then
			local e = self:tap(uid, a, now)
			if e then
				event:FireClient(player, e)
			end
			return
		elseif op == "quit" then
			send(self:quit(uid, now))
			return
		end
		local t = os.clock()
		if t - (last[uid] or 0) < 0.8 then
			return
		end
		last[uid] = t
		if op == "join" then
			join(player)
		elseif op == "back" then
			local e = self:reset(uid, now)
			if e then
				event:FireClient(player, e)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		local uid = player.UserId
		send(self:quit(uid, workspace:GetServerTimeNow()))
		last[uid], joining[uid] = nil, nil
	end)

	-- Past weeks' boards, everyone's medals for their screens, and prizes still owed.
	task.spawn(function()
		local seen: { [number]: number } = {} -- the week they were last looked at in
		local shown: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
		while true do
			local w = week()
			for i = w - Server.WEEKS_BACK, w - 1 do
				top3(i)
			end
			local names = {}
			for _, r in tops[w - 1] or {} do
				table.insert(names, { name = r.name, score = r.points })
			end
			kings.Value = HttpService:JSONEncode(names)
			for _, player in Players:GetPlayers() do
				local uid = player.UserId
				if not sq.loaded[uid] then
					seen[uid] = nil
					continue
				end
				if not shown[player] then
					shown[player] = true
					show(player)
					settle(uid)
				end
				if seen[uid] ~= w and tops[w - 1] then
					seen[uid] = w
					settle(uid)
				end
			end
			task.wait(5)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 or next(self.runs) == nil then
			return
		end
		acc = 0
		local cars: { [number]: Car? } = {}
		for uid in self.runs do
			local player = Players:GetPlayerByUserId(uid)
			cars[uid] = if player then carOf(player) else nil
		end
		local out, pay, done = self:step(cars, workspace:GetServerTimeNow())
		send(out)
		for _, p in pay do
			task.spawn(opts.pay, p[1], p[2], 0)
		end
		for _, d in done do
			local player = Players:GetPlayerByUserId(d.uid)
			if not player then
				continue
			end
			task.spawn(function()
				local f = C.forecastOf(d.week)
				local finish = C.PLACE_COINS[d.place]
				opts.pay(d.uid, finish, 0)
				-- (Quicker than the car can be driven: paid for the drive, but no medal and no board.)
				local fair = d.ms >= C.perfect(d.pi) * 1000 * Server.FAIR
				local e: any, marks = C.earned(sq.state[d.uid] or {}, f.id, d.pi, if fair then d.ms else 3600000)
				if fair then
					for _, m in marks do
						sq:mark(d.uid, m[1], m[2])
					end
					if d.week == week() then
						self.stunts:submit(d.uid, player.DisplayName, Server.CAP - d.ms)
						refresh()
					end
				end
				e.op, e.ms, e.place, e.finish, e.coins, e.pi = "done", d.ms, d.place, finish, finish + d.stageCoins, d.pi
				e.rank = self.stunts:placeOf(d.uid)
				event:FireClient(player, e)
				show(player)
				settle(d.uid)
			end)
		end
	end)
	return self
end
Server.FAIR = 0.88

return Server
