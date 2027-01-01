--!strict
-- Mango Key's races on the server (shared/IslandRaces has the routes, medal times and prizes;
-- client/IslandRaces the arches' prompts, the start card and the result card; client/Trials draws
-- the rings, the timer and the route guide).
--
-- A player at a start arch presses GO: their car (on foot: their own; the dunes: a rental buggy)
-- is put on the start line, a short countdown runs, then the server keeps the time from where it
-- sees the car (ten times a second), as server/Phantom does: a checkpoint counts when the car's
-- path since the last look passes within the race's radius of it, in order, and the finish time is
-- placed where along that step it crossed. Medals and best times are saved with the player's side
-- quests (server/SideQuests mark); the all-time boards are OrderedDataStores.
--
--   IslandRace  RemoteEvent  client -> server: ("start", id) or ("quit")
--                            server -> client: { op = "count", id, goAt }   on the line, counting down
--                                              { op = "cp", i }             checkpoint i passed
--                                              { op = "done", id, ms, medal?, best, pb, first?,
--                                                firstGold?, allGold?, place? } finished
--                                              { op = "cancel", why }  "false" (drove off before
--                                                 GO), "car", "lost", "warp", "quit"
--                                              { op = "leg", id, ms, medal, i, of }  a leg of a race
--                                                 of legs done, the next one's "count" to come
--                                              { op = "no", why }      "far", "race", "car", "busy"
-- Boards: ReplicatedStorage.IslandRaceBoards.<id> (StringValue, JSON rows { name, ms }), and each
-- player's medals and best times as their IslandMedals attribute (Server.medals).

-- The Sundown Badlands' canyon rally runs on the same code (server/DesertRally builds it with
-- IslandRaces.build(shared/DesertRally, its names)): a course module gives the races, routes, medal
-- times and prizes; cfg the remote's, boards', attribute's and stores' names.
-- Snowcrest Peaks' ice races too (server/IceRaces), with two kinds of their own: a race scored in
-- points for so many seconds (race.points, race.secs: the client sends ("score", n) as it ends, held
-- to what the server saw the car do), kept where the others keep milliseconds, more being better;
-- and a race of legs run one after the other (race.legs), its medal the lowest won on the way.

local env = (getfenv(1) :: any)
local function sharedModule(name: string): any
	return (if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)(`../shared/{name}`)) :: any
end

local RacePasses = (if env.game then require(env.script.Parent.RacePasses) else (require :: any)("./RacePasses")) :: any

export type Cfg = { event: string, boards: string, attr: string, store: string, label: string }
export type Car = { x: number, z: number, driving: boolean }
type Run = { id: string, goAt: number, next: number, x: number?, z: number?, sx: number, sz: number, lastAt: number, lastSeen: number?, seen: number?, claim: number?, legs: Legs? }
-- (A race of legs, shared/IceRaces' Championship: which race, the leg it's on, its time and lowest
-- medal so far, and when the next leg is set up.)
type Legs = { id: string, i: number, ms: number, rank: number, at: number? }
export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	place: (player: Player, cf: CFrame) -> boolean, -- in their car (on foot: their own) at cf
	rentBuggy: (player: Player, cf: CFrame) -> boolean, -- in a rental buggy at cf
	pay: (userId: number, coins: number) -> boolean,
	giveTitle: (userId: number, title: string) -> boolean,
	giveCar: (userId: number, id: string, name: string) -> boolean,
	busy: (player: Player) -> boolean, -- in another race
}
local ISLAND: Cfg = { event = "IslandRace", boards = "IslandRaceBoards", attr = "IslandMedals", store = "IslandBest_v1_", label = "IslandRaces" }

local function build(Races: any, cfg: Cfg): any
	local Server = {}
	Server.__index = Server

	Server.WAIT = 2.5 -- seconds a scored run waits for its player's score
	Server.FASTEST = 200 -- studs a second no car averages over a whole route (top speed x boost, and some)

	function Server.new()
		return setmetatable({ runs = {} :: { [number]: Run } }, Server)
	end

	function Server.racing(self: any, uid: number): boolean
		return self.runs[uid] ~= nil
	end

	-- A run on the line: the car at (x, z), GO at goAt.
	function Server.begin(self: any, uid: number, id: string, now: number, x: number, z: number): { [string]: any }
		local goAt = now + Races.COUNT
		self.runs[uid] = { id = id, goAt = goAt, next = 1, x = x, z = z, sx = x, sz = z, lastAt = goAt }
		return { op = "count", id = id, goAt = goAt }
	end

	function Server.quit(self: any, uid: number): { [string]: any }?
		if self.runs[uid] then
			self.runs[uid] = nil
			return { op = "cancel", why = "quit" }
		end
		return nil
	end

	function Server.leave(self: any, uid: number)
		self.runs[uid] = nil
	end

	-- Where along a -> b the car passed nearest p (0..1), and how near.
	local function pass(ax: number, az: number, bx: number, bz: number, px: number, pz: number): (number, number)
		local dx, dz = bx - ax, bz - az
		local len2 = dx * dx + dz * dz
		local f = if len2 < 1e-9 then 0 else math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1)
		local cx, cz = ax + dx * f, az + dz * f
		return f, math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
	end

	-- One look at every runner's car (nil: no character). Returns each runner's events and the
	-- finishes as { uid, id, ms }.
	function Server.step(self: any, cars: { [number]: Car? }, now: number): ({ [number]: { any } }, { { any } })
		local out: { [number]: { any } } = {}
		local done: { { any } } = {}
		local function send(uid: number, e: { [string]: any })
			out[uid] = out[uid] or {}
			table.insert(out[uid], e)
		end
		for uid, run in self.runs do
			local car = cars[uid]
			local race = Races.get(run.id)
			if run.legs and run.legs.at then
				continue -- (between two legs: Server.start puts them on the next line)
			end
			if not car or not car.driving or not race then
				self.runs[uid] = nil
				send(uid, { op = "cancel", why = "car" })
				continue
			end
			if now < run.goAt then
				-- (The countdown: stay on the line.)
				if (car.x - run.sx) ^ 2 + (car.z - run.sz) ^ 2 > 12 * 12 then
					self.runs[uid] = nil
					send(uid, { op = "cancel", why = "false" })
				else
					run.x, run.z = car.x, car.z
				end
				continue
			end
			local px, pz = run.x or car.x, run.z or car.z
			if RacePasses.warped(run, car.x, car.z, now, Races.JUMP) then
				self.runs[uid] = nil
				send(uid, { op = "cancel", why = "warp" })
				continue
			end
			local prevAt = run.lastSeen or run.goAt
			if race.points then
				-- (What the car could have scored at the speeds it was seen at, with a little over for
				-- what falls between two looks.)
				local dt = math.max(now - prevAt, 0)
				local moved = math.sqrt((car.x - px) ^ 2 + (car.z - pz) ^ 2)
				if dt > 0 then
					run.seen = (run.seen or 0) + Races.seenPoints(dt, car.x, car.z, moved / dt)
				end
				run.x, run.z, run.lastSeen = car.x, car.z, now
				local over = now - run.goAt - race.secs
				if over >= 0 and (run.claim or over > Server.WAIT) then
					self.runs[uid] = nil
					table.insert(done, { uid, run.id, math.floor(math.clamp(run.claim or 0, 0, run.seen or 0)), run.legs })
				end
				continue
			end
			local cps = Races.checkpoints(race)
			local finished: number? = nil
			while run.next <= #cps do
				local cp = cps[run.next]
				local f, d = pass(px, pz, car.x, car.z, cp[1], cp[3])
				if d > race.radius then
					break
				end
				run.lastAt = now
				if run.next == #cps then
					finished = prevAt + (now - prevAt) * f - run.goAt
					run.next += 1
					break
				end
				send(uid, { op = "cp", i = run.next })
				run.next += 1
			end
			-- (And the ones the player's own device reported.)
			while run.next < RacePasses.reached(run, cps) do
				run.lastAt = now
				send(uid, { op = "cp", i = run.next })
				run.next += 1
			end
			run.x, run.z, run.lastSeen = car.x, car.z, now
			finished = RacePasses.finish(run, cps, car.x, car.z, now, finished)
			if finished then
				self.runs[uid] = nil
				if finished < Races.length(race) / Server.FASTEST then
					send(uid, { op = "cancel", why = "warp" })
				else
					table.insert(done, { uid, run.id, math.floor(finished * 1000 + 0.5), run.legs })
				end
				continue
			end
			if now - run.lastAt > Races.LOST and not RacePasses.pending(run, cps, now) then
				self.runs[uid] = nil
				send(uid, { op = "cancel", why = "lost" })
			end
		end
		return out, done
	end

	-- A checkpoint the player's device says it drove through (server/RacePasses).
	function Server.pass(self: any, uid: number, i: any, at: any, now: number)
		local run = self.runs[uid]
		local race = run and Races.get(run.id)
		if race and not race.points and not (run.legs and run.legs.at) then
			RacePasses.report(run, Races.checkpoints(race), race.radius, i, at, now)
		end
	end

	-- A scored run's points, as its player's screen counted them.
	function Server.score(self: any, uid: number, n: any)
		local run = self.runs[uid]
		local race = run and Races.get(run.id)
		if race and race.points and type(n) == "number" and n == n then
			run.claim = n
		end
	end

	-- A leg of a race of legs done (`legs`: the state it was run with). Returns its event, and the
	-- whole race's result once it's over as { id, ms, medal } (no medal in a leg ends it there).
	function Server.leg(legs: Legs, id: string, ms: number): ({ [string]: any }, { any }?)
		local whole = assert(Races.get(legs.id))
		local race = assert(Races.get(id))
		local medal = Races.medal(race, ms / 1000)
		legs.rank = math.min(legs.rank, if medal then Races.RANK[medal] else 0)
		-- (The scored leg's points are no part of the time.)
		legs.ms += if race.points then 0 else ms
		local e = { op = "leg", id = id, ms = ms, medal = medal, i = legs.i, of = #whole.legs }
		if medal == nil or legs.i >= #whole.legs then
			return e, { legs.id, legs.ms, Races.medalOf(legs.rank) }
		end
		legs.i += 1
		return e, nil
	end

	-- What a finish earns, from the player's saved state (st: their side-quest state). Returns the
	-- "done" event and the marks to save as { key, value }.
	-- (won: the medal of a race of legs, which its time alone doesn't give.)
	function Server.result(st: { [string]: number }, id: string, ms: number, won: string?): ({ [string]: any }, { { any } })
		local race = assert(Races.get(id))
		local marks: { { any } } = {}
		local medal = if race.legs then won else Races.medal(race, ms / 1000)
		local prevBest = st[Races.bestKey(id)]
		-- (Saved so that more is better: times negative, points as they are.)
		local sign = if race.points then 1 else -1
		local best = if prevBest then sign * prevBest else nil
		local pb = best == nil or sign * ms > sign * best
		if race.legs and not medal or race.points and ms <= 0 then
			pb = false -- (not run to its end, or nothing scored)
		end
		if pb then
			table.insert(marks, { Races.bestKey(id), sign * ms })
		end
		local rank = if medal then Races.RANK[medal] else 0
		local oldRank = st[Races.medalKey(id)] or 0
		if rank > oldRank then
			table.insert(marks, { Races.medalKey(id), rank })
		end
		local firstGold = rank == 3 and oldRank < 3
		-- Gold on all three, the first time.
		local allGold = false
		if rank == 3 and (st[Races.ALL_KEY] or 0) < 1 then
			allGold = true
			for _, r in Races.LIST do
				if r.id ~= id and (st[Races.medalKey(r.id)] or 0) < 3 then
					allGold = false
				end
			end
			if allGold then
				table.insert(marks, { Races.ALL_KEY, 1 })
			end
		end
		return {
			op = "done",
			id = id,
			ms = ms,
			medal = medal,
			best = if pb then ms else best,
			pb = pb and best ~= nil,
			first = best == nil and pb,
			firstGold = firstGold,
			allGold = allGold,
		}, marks
	end

	-- The player's medals and best times as an attribute ("coast=3:41230,ember=0:0,dunes=1:25800";
	-- shared/IslandRaces.decode reads it).
	function Server.medals(st: { [string]: number }?): string
		local parts = {}
		for _, r in Races.LIST do
			local best = st and st[Races.bestKey(r.id)]
			parts[#parts + 1] = `{r.id}={(st and st[Races.medalKey(r.id)]) or 0}:{if best then math.abs(best) else 0}`
		end
		return table.concat(parts, ",")
	end

	-- ---- In Roblox ------------------------------------------------------------------------------------


	local BOARD_TOP = 8
	local FRESH = 60

	function Server.start(remotes: Instance, opts: Opts)
		local Players = game:GetService("Players")
		local RunService = game:GetService("RunService")
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local DataStoreService = game:GetService("DataStoreService")
		local HttpService = game:GetService("HttpService")

		local self = Server.new()
		local event = Instance.new("RemoteEvent")
		event.Name = cfg.event
		event.Parent = remotes
		local sq = opts.sideQuests

		-- The boards.
		local folder = Instance.new("Folder")
		folder.Name = cfg.boards
		folder.Parent = ReplicatedStorage
		local values: { [string]: StringValue } = {}
		local rows: { [string]: { { id: number, name: string, ms: number } } } = {}
		for _, r in Races.LIST do
			local v = Instance.new("StringValue")
			v.Name = r.id
			v.Value = "[]"
			v.Parent = folder
			values[r.id] = v
			rows[r.id] = {}
		end
		local function show(id: string)
			local list = {}
			for i, row in rows[id] do
				if i > BOARD_TOP then
					break
				end
				table.insert(list, { name = row.name, ms = row.ms })
			end
			values[id].Value = HttpService:JSONEncode(list)
		end
		local names: { [number]: string } = {}
		local function ordered(id: string): any
			return DataStoreService:GetOrderedDataStore(`{cfg.store}{id}`)
		end
		local function refresh(id: string)
			local ok, page = pcall(function()
				return ordered(id):GetSortedAsync(not Races.get(id).points, BOARD_TOP):GetCurrentPage()
			end)
			if not ok or not page then
				return
			end
			local list = {}
			for _, e in page do
				local uid = tonumber(e.key)
				if uid and type(e.value) == "number" and e.value > 0 then
					local name = names[uid]
					if not name then
						local okN, got = pcall(function()
							return DataStoreService:GetDataStore("TrialNames_v1"):GetAsync(tostring(uid))
						end)
						name = if okN and type(got) == "string" then got else "Driver"
						names[uid] = name
					end
					table.insert(list, { id = uid, name = name :: string, ms = e.value })
				end
			end
			rows[id] = list
			show(id)
		end
		task.spawn(function()
			while true do
				for _, r in Races.LIST do
					refresh(r.id)
				end
				task.wait(FRESH)
			end
		end)
		-- A new best on the board: in at once, saved in the background.
		local function record(player: Player, id: string, ms: number)
			local uid = player.UserId
			local list = rows[id]
			local more = Races.get(id).points == true
			local function beats(a: number, b: number): boolean
				return if more then a > b else a < b
			end
			for i = #list, 1, -1 do
				if list[i].id == uid then
					if not beats(ms, list[i].ms) then
						return
					end
					table.remove(list, i)
				end
			end
			table.insert(list, { id = uid, name = player.DisplayName, ms = ms })
			table.sort(list, function(a, b)
				return beats(a.ms, b.ms)
			end)
			show(id)
			task.spawn(function()
				pcall(function()
					ordered(id):UpdateAsync(tostring(uid), function(old: any): number?
						if type(old) == "number" and old > 0 and not beats(ms, old) then
							return nil
						end
						return ms
					end)
				end)
				pcall(function()
					DataStoreService:GetDataStore("TrialNames_v1"):SetAsync(tostring(uid), player.DisplayName)
				end)
			end)
		end

		-- The Dune Runner, until it's in their garage (it can't be given before the game's cars
		-- know it, so it's tried again whenever they finish a race or join).
		local function catchup(userId: number)
			local st = sq.state[userId]
			if st and (st[Races.ALL_KEY] or 0) >= 1 and (st[Races.CAR_KEY] or 0) < 1 then
				if opts.giveCar(userId, Races.ALL_GOLD.car, Races.ALL_GOLD.carName) then
					sq:mark(userId, Races.CAR_KEY, 1)
				end
			end
		end

		local function carOf(player: Player): Car?
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return nil
			end
			local p = root.Position
			return { x = p.X, z = p.Z, driving = player:GetAttribute("Driving") == true }
		end

		-- Their car on a race's start line and the countdown on: the event to send (nil: no car).
		local function line(player: Player, race: any): { [string]: any }?
			local x, y, z, dx, dz = Races.startSpot(race)
			local at = Vector3.new(x, y, z)
			local cf = CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
			local ok = if race.rental then opts.rentBuggy(player, cf) else opts.place(player, cf)
			if not ok then
				return nil
			end
			local c = carOf(player)
			return self:begin(player.UserId, race.id, workspace:GetServerTimeNow(), if c then c.x else x, if c then c.z else z)
		end

		local last: { [number]: number } = {}
		event.OnServerEvent:Connect(function(player: Player, op: any, id: any, at: any)
			local uid = player.UserId
			if op == "pass" then
				self:pass(uid, id, at, workspace:GetServerTimeNow())
				return
			end
			if op == "score" then
				self:score(uid, id)
				return
			end
			local t = os.clock()
			if t - (last[uid] or 0) < 0.8 then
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
			if op ~= "start" then
				return
			end
			local race = Races.get(id)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not race or not root or not sq.loaded[uid] then
				event:FireClient(player, { op = "no", why = "car" })
				return
			end
			if self:racing(uid) or opts.busy(player) then
				event:FireClient(player, { op = "no", why = "race" })
				return
			end
			-- (Mount Ember's road while it erupts: shared/IslandRaces.)
			if Races.shut and Races.shut(race, workspace:GetServerTimeNow()) then
				event:FireClient(player, { op = "no", why = "lava" })
				return
			end
			-- (A race opened by medals elsewhere: the rally's Championship, by Silver on every stage.)
			if Races.locked then
				local st = sq.state[uid] or {}
				local ranks = {}
				for _, r in Races.LIST do
					ranks[r.id] = st[Races.medalKey(r.id)] or 0
				end
				if Races.locked(race, ranks) then
					event:FireClient(player, { op = "no", why = "locked" })
					return
				end
			end
			local ax, _, az = Races.arch(race)
			local sx0, _, sz0 = Races.startSpot(race)
			local p = root.Position
			local near = math.min((p.X - ax) ^ 2 + (p.Z - az) ^ 2, (p.X - sx0) ^ 2 + (p.Z - sz0) ^ 2)
			if Races.desk then
				local dx, _, dz = Races.desk(race)
				if dx then
					near = math.min(near, (p.X - dx) ^ 2 + (p.Z - dz) ^ 2)
				end
			end
			if near > (Races.REACH + 20) ^ 2 then
				event:FireClient(player, { op = "no", why = "far" })
				return
			end
			local first = if race.legs then Races.get(race.legs[1]) else race
			local e = line(player, first)
			if not e then
				event:FireClient(player, { op = "no", why = "car" })
				return
			end
			if race.legs then
				self.runs[uid].legs = { id = race.id, i = 1, ms = 0, rank = 3 }
				e.leg, e.of = 1, #race.legs
			end
			event:FireClient(player, e)
		end)

		local function finish(player: Player, id: string, ms: number, won: string?)
			local uid = player.UserId
			local st = sq.state[uid] or {}
			local e, marks = Server.result(st, id, ms, won)
			for _, m in marks do
				sq:mark(uid, m[1], m[2])
			end
			if e.pb or e.first then
				record(player, id, ms)
			end
			if e.firstGold then
				opts.pay(uid, Races.FIRST_GOLD)
			end
			if e.allGold then
				opts.pay(uid, Races.ALL_GOLD.coins)
				opts.giveTitle(uid, Races.ALL_GOLD.title)
			end
			catchup(uid)
			-- Their place on the board.
			for i, row in rows[id] do
				if row.id == uid then
					e.place = i
				end
			end
			player:SetAttribute(cfg.attr, Server.medals(sq.state[uid]))
			event:FireClient(player, e)
		end

		-- A leg done: the next one's line after a breath, or the whole race's result.
		local function finishLeg(player: Player, id: string, ms: number, legs: Legs)
			local uid = player.UserId
			local e, over = Server.leg(legs, id, ms)
			event:FireClient(player, e)
			if over then
				finish(player, over[1], over[2], over[3])
				return
			end
			local wait: Run = { id = id, goAt = 0, next = 1, sx = 0, sz = 0, lastAt = 0, legs = legs }
			legs.at = os.clock() + Races.BREAK
			self.runs[uid] = wait
			task.delay(Races.BREAK, function()
				-- (Left, or quit, meanwhile.)
				if self.runs[uid] ~= wait or not player.Parent then
					return
				end
				legs.at = nil
				local whole = Races.get(legs.id)
				local go = line(player, Races.get(whole.legs[legs.i]))
				if not go then
					self.runs[uid] = nil
					event:FireClient(player, { op = "cancel", why = "car" })
					return
				end
				self.runs[uid].legs = legs
				go.leg, go.of = legs.i, #whole.legs
				event:FireClient(player, go)
			end)
		end

		Players.PlayerRemoving:Connect(function(player: Player)
			self:leave(player.UserId)
			last[player.UserId] = nil
		end)
		-- Each player's medals for their screen, once their side quests are in; the car's catch-up.
		task.spawn(function()
			local seen: { [number]: boolean } = {}
			while true do
				task.wait(3)
				for _, player in Players:GetPlayers() do
					local uid = player.UserId
					if sq.loaded[uid] then
						local m = Server.medals(sq.state[uid])
						if player:GetAttribute(cfg.attr) ~= m then
							player:SetAttribute(cfg.attr, m)
						end
						if not seen[uid] then
							seen[uid] = true
							pcall(catchup, uid)
						end
					end
				end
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
			local out, done = self:step(cars, workspace:GetServerTimeNow())
			for uid, events in out do
				local player = Players:GetPlayerByUserId(uid)
				if player then
					for _, e in events do
						event:FireClient(player, e)
					end
				end
			end
			for _, d in done do
				local player = Players:GetPlayerByUserId(d[1])
				if player then
					local ok, err
					if d[4] then
						ok, err = pcall(finishLeg, player, d[2], d[3], d[4])
					else
						ok, err = pcall(finish, player, d[2], d[3])
					end
					if not ok then
						warn(`{cfg.label} finish:`, err)
					end
				end
			end
		end)
		return self
	end

	return Server
end

local Island = build(sharedModule("IslandRaces"), ISLAND)
Island.build = build
return Island
