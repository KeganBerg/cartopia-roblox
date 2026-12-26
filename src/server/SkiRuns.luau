--!strict
-- Snowcrest Peaks' skis and timed runs on the server (shared/SkiRaces has the medals and prizes,
-- shared/SnowRuns the runs; client/Skiing moves the skier, client/SkiRuns shows the race).
--
-- What someone has on their feet is their "Ski" attribute ("ski", "board" or nil), so every screen
-- draws it. Free, only up here, never in a car.
--
-- A run: START at a run's gate puts them on the start line (their own screen moves them there), a
-- short countdown, then the server keeps the time from where it sees them (ten times a second), as
-- server/IslandRaces does. Each gate counts when their path crosses its line: between its poles
-- it's made, outside them it's missed and costs two seconds. Medals and best times are saved with
-- the side quests; the all-time boards are OrderedDataStores.
--
--   SkiRun  RemoteEvent  client -> server: ("gear", "ski" | "board" | nil), ("start", id, gear), ("quit")
--                        server -> client: { op = "count", id, goAt }
--                                          { op = "gate", i, made }   gate i passed
--                                          { op = "done", id, ms, missed, medal?, best, pb, first?,
--                                            firstGold?, allGold?, place? }
--                                          { op = "cancel", why }  "false", "off", "lost", "warp", "quit"
--                                          { op = "no", why }      "far", "race", "car"
-- Boards: ReplicatedStorage.SkiRunBoards.<id> (StringValue, JSON rows { name, ms }), and each
-- player's medals and best times as their SkiMedals attribute.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Races = shared("SkiRaces")
local Runs = shared("SnowRuns")
local Snow = shared("Snowcrest")

local Server = {}
Server.__index = Server

export type Skier = { x: number, z: number, gear: string? }
type Run = { id: string, goAt: number, next: number, missed: number, x: number, z: number, lastAt: number, lastSeen: number? }

function Server.new()
	return setmetatable({ runs = {} :: { [number]: Run } }, Server)
end

function Server.racing(self: any, uid: number): boolean
	return self.runs[uid] ~= nil
end

function Server.begin(self: any, uid: number, id: string, now: number): { [string]: any }
	local goAt = now + Races.COUNT
	local x, _, z = Races.start(id)
	self.runs[uid] = { id = id, goAt = goAt, next = 1, missed = 0, x = x, z = z, lastAt = goAt }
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

-- Whether the way from a to b crosses a mark's line going down the run: how far along that way
-- (0..1) and how far to the side of its middle, or nil.
local function crosses(m: any, au: number, av: number, bu: number, bv: number): (number?, number)
	local a = (au - m.u) * m.du + (av - m.v) * m.dv
	local b = (bu - m.u) * m.du + (bv - m.v) * m.dv
	if a >= 0 or b < 0 then
		return nil, 0
	end
	local f = a / (a - b)
	local cu, cv = au + (bu - au) * f, av + (bv - av) * f
	local side = math.abs(-(cu - m.u) * m.dv + (cv - m.v) * m.du)
	if side > Races.WIDE then
		return nil, 0
	end
	return f, side
end

-- One look at every runner (nil: no character). Returns each runner's events and the finishes as
-- { uid, id, ms, missed }.
function Server.step(self: any, skiers: { [number]: Skier? }, now: number): ({ [number]: { any } }, { { any } })
	local out: { [number]: { any } } = {}
	local done: { { any } } = {}
	local function send(uid: number, e: { [string]: any })
		out[uid] = out[uid] or {}
		table.insert(out[uid], e)
	end
	local function off(uid: number, why: string)
		self.runs[uid] = nil
		send(uid, { op = "cancel", why = why })
	end
	for uid, run in self.runs do
		local p = skiers[uid]
		if not p or not p.gear then
			off(uid, "off")
			continue
		end
		if now < run.goAt then
			continue
		end
		if run.lastSeen == nil then
			-- (GO: on the line? Their own screen put them there during the countdown.)
			local sx, _, sz = Races.start(run.id)
			if (p.x - sx) ^ 2 + (p.z - sz) ^ 2 > 16 * 16 then
				off(uid, "false")
				continue
			end
		elseif (p.x - run.x) ^ 2 + (p.z - run.z) ^ 2 > Races.JUMP * Races.JUMP then
			off(uid, "warp")
			continue
		end
		local marks = Races.marks(run.id)
		local prevAt = run.lastSeen or run.goAt
		local au, av = Snow.frame(run.x, run.z)
		local bu, bv = Snow.frame(p.x, p.z)
		local finished: number? = nil
		-- (Going right round the back of a gate doesn't leave you stuck: the one after it counts too,
		-- and the one gone round is a miss.)
		local again = true
		while again and run.next <= #marks do
			again = false
			for i = run.next, math.min(run.next + 1, #marks) do
				local f, side = crosses(marks[i], au, av, bu, bv)
				if f and (i == run.next or side <= marks[i].half) then
					for k = run.next, i do
						if k < #marks then
							local made = k == i and side <= marks[k].half
							if not made then
								run.missed += 1
							end
							send(uid, { op = "gate", i = k, made = made })
						end
					end
					run.next = i + 1
					run.lastAt = now
					again = true
					if i == #marks then
						finished = prevAt + (now - prevAt) * f - run.goAt
					end
					break
				end
			end
		end
		run.x, run.z, run.lastSeen = p.x, p.z, now
		if finished then
			self.runs[uid] = nil
			if finished < Runs.line(run.id).len / Races.FASTEST then
				send(uid, { op = "cancel", why = "warp" })
			else
				table.insert(done, { uid, run.id, math.floor((finished + run.missed * Races.MISS) * 1000 + 0.5), run.missed })
			end
		elseif now - run.lastAt > Races.LOST then
			off(uid, "lost")
		end
	end
	return out, done
end

-- What a finish earns, from the player's saved state (st: their side-quest state). Returns the
-- "done" event and the marks to save as { key, value }.
function Server.result(st: { [string]: number }, id: string, ms: number, missed: number): ({ [string]: any }, { { any } })
	local race = assert(Races.get(id))
	local marks: { { any } } = {}
	local medal = Races.medal(race, ms / 1000)
	local prev = st[Races.bestKey(id)]
	local best = if prev then -prev else nil
	local pb = best == nil or ms < best
	if pb then
		table.insert(marks, { Races.bestKey(id), -ms })
	end
	local rank = if medal then Races.RANK[medal] else 0
	local oldRank = st[Races.medalKey(id)] or 0
	if rank > oldRank then
		table.insert(marks, { Races.medalKey(id), rank })
	end
	-- Gold on all three, the first time.
	local allGold = rank == 3 and (st[Races.ALL_KEY] or 0) < 1
	for _, r in Races.LIST do
		if r.id ~= id and (st[Races.medalKey(r.id)] or 0) < 3 then
			allGold = false
		end
	end
	if allGold then
		table.insert(marks, { Races.ALL_KEY, 1 })
	end
	return {
		op = "done",
		id = id,
		ms = ms,
		missed = missed,
		medal = medal,
		best = if pb then ms else best,
		pb = pb and best ~= nil,
		first = best == nil,
		firstGold = rank == 3 and oldRank < 3,
		allGold = allGold,
	}, marks
end

-- The player's medals and best times as an attribute (shared/SkiRaces.decode reads it).
function Server.medals(st: { [string]: number }?): string
	local parts = {}
	for _, r in Races.LIST do
		local best = st and st[Races.bestKey(r.id)]
		table.insert(parts, `{r.id}={(st and st[Races.medalKey(r.id)]) or 0}:{if best then -best else 0}`)
	end
	return table.concat(parts, ",")
end

-- ---- In Roblox ------------------------------------------------------------------------------------

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	pay: (userId: number, coins: number) -> boolean,
	giveTitle: (userId: number, title: string) -> boolean,
	busy: (player: Player) -> boolean, -- in another race
}

local BOARD_TOP = 8
local FRESH = 60
local GEAR = { ski = true, board = true }

function Server.start(remotes: Instance, opts: Opts)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("StormFakeStore")) :: any)
	local HttpService = game:GetService("HttpService")

	local self = Server.new()
	local event = Instance.new("RemoteEvent")
	event.Name = "SkiRun"
	event.Parent = remotes
	local sq = opts.sideQuests

	-- The boards.
	local folder = Instance.new("Folder")
	folder.Name = "SkiRunBoards"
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
		for i = 1, math.min(BOARD_TOP, #rows[id]) do
			table.insert(list, { name = rows[id][i].name, ms = rows[id][i].ms })
		end
		values[id].Value = HttpService:JSONEncode(list)
	end
	local names: { [number]: string } = {}
	local function ordered(id: string): any
		return DataStoreService:GetOrderedDataStore(`SkiBest_v1_{id}`)
	end
	local function refresh(id: string)
		local ok, page = pcall(function()
			return ordered(id):GetSortedAsync(true, BOARD_TOP):GetCurrentPage()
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
					name = if okN and type(got) == "string" then got else "Skier"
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
		for i = #list, 1, -1 do
			if list[i].id == uid then
				if list[i].ms <= ms then
					return
				end
				table.remove(list, i)
			end
		end
		table.insert(list, { id = uid, name = player.DisplayName, ms = ms })
		table.sort(list, function(a, b)
			return a.ms < b.ms
		end)
		show(id)
		task.spawn(function()
			pcall(function()
				ordered(id):UpdateAsync(tostring(uid), function(old: any): number?
					if type(old) == "number" and old > 0 and old <= ms then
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

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function setGear(player: Player, gear: string?)
		if player:GetAttribute("Ski") ~= gear then
			player:SetAttribute("Ski", gear)
		end
	end
	-- Whether they could have skis on where they are: in the resort, on foot.
	local function canSki(player: Player): boolean
		local root = rootOf(player)
		return root ~= nil and player:GetAttribute("Driving") ~= true and Snow.near(root.Position.X, root.Position.Z)
	end

	local last: { [number]: number } = {}
	event.OnServerEvent:Connect(function(player: Player, op: any, a: any, b: any)
		local uid = player.UserId
		if op == "quit" then
			local e = self:quit(uid)
			if e then
				event:FireClient(player, e)
			end
			return
		end
		if op == "gear" and a == nil then
			setGear(player, nil)
			return
		end
		local t = os.clock()
		if t - (last[uid] or 0) < 0.4 then
			return
		end
		last[uid] = t
		if op == "gear" then
			if GEAR[a] and canSki(player) and not self:racing(uid) and not opts.busy(player) then
				setGear(player, a)
			end
			return
		end
		if op ~= "start" then
			return
		end
		local race = Races.get(a)
		local root = rootOf(player)
		if not race or not root or not GEAR[b] or not sq.loaded[uid] or not canSki(player) then
			event:FireClient(player, { op = "no", why = "car" })
			return
		end
		if self:racing(uid) or opts.busy(player) then
			event:FireClient(player, { op = "no", why = "race" })
			return
		end
		local x, _, z = Races.start(race.id)
		local p = root.Position
		if (p.X - x) ^ 2 + (p.Z - z) ^ 2 > (Races.REACH + 20) ^ 2 then
			event:FireClient(player, { op = "no", why = "far" })
			return
		end
		setGear(player, b)
		event:FireClient(player, self:begin(uid, race.id, workspace:GetServerTimeNow()))
	end)

	local function finish(player: Player, id: string, ms: number, missed: number)
		local uid = player.UserId
		local st = sq.state[uid] or {}
		local e, marks = Server.result(st, id, ms, missed)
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
		for i, row in rows[id] do
			if row.id == uid then
				e.place = i
			end
		end
		player:SetAttribute("SkiMedals", Server.medals(sq.state[uid]))
		event:FireClient(player, e)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		self:leave(player.UserId)
		last[player.UserId] = nil
	end)
	-- Each player's medals for their screen, once their side quests are in; and skis come off
	-- anyone who has left the resort or got into a car.
	task.spawn(function()
		while true do
			task.wait(3)
			for _, player in Players:GetPlayers() do
				local uid = player.UserId
				if sq.loaded[uid] then
					local m = Server.medals(sq.state[uid])
					if player:GetAttribute("SkiMedals") ~= m then
						player:SetAttribute("SkiMedals", m)
					end
				end
				if player:GetAttribute("Ski") ~= nil and not canSki(player) then
					setGear(player, nil)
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
		local skiers: { [number]: Skier? } = {}
		for uid in self.runs do
			local player = Players:GetPlayerByUserId(uid)
			local root = player and rootOf(player)
			if player and root then
				skiers[uid] = { x = root.Position.X, z = root.Position.Z, gear = if player:GetAttribute("Driving") == true then nil else player:GetAttribute("Ski") :: string? }
			end
		end
		local out, done = self:step(skiers, workspace:GetServerTimeNow())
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
				local ok, err = pcall(finish, player, d[2], d[3], d[4])
				if not ok then
					warn("SkiRuns finish:", err)
				end
			end
		end
	end)
	return self
end

return Server
