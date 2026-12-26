--!strict
-- Scrapyard Bowl's matches (shared/Derby, shared/DerbyRules; Kegan approved the plan on
-- 2026-12-25). Back-to-back matches of 8 cars: players drive (or walk) onto the glowing pad in
-- the pits to join; the first one starts a 30 second countdown (at once with 8 players); the
-- Scrap Crew fill the empty spots; red, red, green; the last car running wins (or the most health
-- after 3 minutes).
--
-- Each player drives a loaner derby car (their own car's paint, their number, the kind they
-- picked on Crash Callahan's card): to server/Drive it's an unseen box the size of a car (its
-- looks are drawn on every screen by client/DerbyCars), so players bump each other with the
-- game's own crashes (client/Crashes). Their own car is never touched: it's given back at the
-- end, on the drive out of the pits.
--
-- The server decides everything that counts: it watches every car (the players' avatars and its
-- own Scrap Crew, which it drives here), finds every hit between two cars, works out where each
-- was hit and how hard (shared/DerbyRules.damage: closing speed, the doors take the most),
-- ignores speeds a derby car can't reach, and keeps each car's health and hurt sides on the cars'
-- Configurations (ReplicatedStorage.DerbyMatch.Cars) for every screen to draw. It pays at the end.
--
-- Remote "Derby" (RemoteEvent), client -> server: { op = "join" } (the card's JOIN or AGAIN),
-- { op = "leave" }, { op = "pick", number, kind, seen } (Callahan's card; seen: the rules
-- card was shown).
-- Server -> client: { op = "joined", x, z, fx, fz } (your starting spot: held there till GO),
-- { op = "go" }, { op = "hit", a, b, za, zb, da, db, ca, cb, x, z }, { op = "wreck", id, by },
-- { op = "left" } (you're out of the match: back in your car), { op = "result", order, pay,
-- place, wrecks }, { op = "why", why } (a join that couldn't happen).
-- UnreliableRemoteEvent "DerbyPose": (serverTime, { { id, x, z, yaw, speed } }) the Scrap Crew.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Derby = require(Shared:WaitForChild("Derby")) :: any
local Rules = require(Shared:WaitForChild("DerbyRules")) :: any
local Crash = require(Shared:WaitForChild("Crash")) :: any

local Server = {}

Server.HL = 13.1 -- a car's box: half its length and width as client/Crashes measures the loaner
Server.HW = 5.8
Server.TICK = 1 / 20
Server.NEAR = 600 -- a JOIN from further than this from the pad isn't taken

export type Opts = {
	ownCar: (player: Player, uid: string?) -> Model?,
	drive: (player: Player, model: Model | false) -> (),
	forget: (player: Player) -> (),
	driven: (player: Player) -> string?,
	busy: (player: Player) -> boolean, -- in a race, a job, a story mission or a chase
	colour: (player: Player) -> string,
	pay: (userId: number, p: { coins: number, xp: number, gems: number }) -> boolean,
	store: any?, -- a DataStore for picks and the rules card (number, kind, seen)
	-- Their 2x Coins / 2x XP boost (server/Boosts doubles what pay lands), so the result card
	-- shows what they really got.
	boost: ((userId: number, kind: string) -> number)?,
	-- Career milestones (shared/DerbyRules.MILESTONES): a title into the events' list (and whether
	-- they have it), an aura (and whether they have it: nil, not known yet), a car into their garage
	-- (true once they own it). The weekly Most Wrecks board's stores and week.
	title: ((userId: number, title: string) -> ())?,
	hasTitle: ((userId: number, title: string) -> boolean)?,
	aura: ((userId: number, id: string) -> boolean)?,
	hasAura: ((userId: number, id: string) -> boolean?)?,
	car: ((userId: number, id: string) -> boolean)?,
	week: (() -> string)?,
	boardStore: ((week: string) -> any)?, -- an OrderedDataStore of this week's wrecks
	names: any?, -- a DataStore of board names ("<week>_<userId>")
}

type Car = {
	id: string,
	player: Player?,
	name: string,
	kind: string,
	color: string,
	number: number,
	temper: string,
	cfg: Configuration,
	-- Where it is (x, z), its nose (fx, fz), its speed along the ground (vx, vz).
	x: number,
	z: number,
	yaw: number,
	vx: number,
	vz: number,
	speed: number,
	health: number,
	hurt: { front: number, rear: number, left: number, right: number },
	dents: { { number } }?,
	lastBy: string?,
	lastAt: number,
	lastHit: number, -- the damage it did in its last hit (two wrecked at once: the bigger hit wins)
	quietFrom: number,
	wrecks: number,
	wrecked: { string },
	dealt: number,
	out: number?,
	left: boolean,
	target: string?,
	stuck: number,
	backing: number,
	swerve: number,
	ownUid: string?,
}

local state = {
	phase = "idle", -- idle | lobby | lights | match | results
	untilAt = 0,
	startedAt = 0,
	cars = {} :: { [string]: Car },
	order = {} :: { string },
	pairs = {} :: { [string]: number },
	versus = false,
	seq = 0,
}
Server._state = state

local folder: Folder
local carsFolder: Folder
local event: RemoteEvent
local poseEvent: UnreliableRemoteEvent
local opts: Opts
local picks: { [number]: { number: number?, kind: string?, seen: boolean? } } = {}
local paidFor: { [string]: number } = {}
local lastPos: { [string]: Vector3 } = {} -- "killer:victim" -> when a player wreck was last paid

local careers: { [number]: any } = {} -- userId -> Rules.Career (as last loaded or saved)

local function now(): number
	return workspace:GetServerTimeNow()
end

local function setPhase(phase: string, untilAt: number)
	state.phase = phase
	state.untilAt = untilAt
	folder:SetAttribute("Phase", phase)
	folder:SetAttribute("Until", untilAt)
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function players(): { Car }
	local out = {}
	for _, id in state.order do
		local c = state.cars[id]
		if c and c.player and not c.left then
			table.insert(out, c)
		end
	end
	return out
end

local function carOf(player: Player): Car?
	for _, c in state.cars do
		if c.player == player and not c.left then
			return c
		end
	end
	return nil
end

function Server.inMatch(player: Player): boolean
	return carOf(player) ~= nil
end

local function sync(c: Car)
	local g = c.cfg
	g:SetAttribute("Health", math.max(0, math.floor(c.health * 10 + 0.5) / 10))
	g:SetAttribute("Front", math.floor(c.hurt.front * 100) / 100)
	g:SetAttribute("Rear", math.floor(c.hurt.rear * 100) / 100)
	g:SetAttribute("Left", math.floor(c.hurt.left * 100) / 100)
	g:SetAttribute("Right", math.floor(c.hurt.right * 100) / 100)
	g:SetAttribute("Dents", Rules.encodeDents(c.dents or {}))
	g:SetAttribute("Wrecks", c.wrecks)
	g:SetAttribute("Out", c.out ~= nil)
end

local function newCar(id: string, spec: any, player: Player?): Car
	local cfg = Instance.new("Configuration")
	cfg.Name = id
	cfg:SetAttribute("Id", id)
	cfg:SetAttribute("Player", if player then player.UserId else 0)
	cfg:SetAttribute("Name", spec.name)
	cfg:SetAttribute("Kind", spec.kind)
	cfg:SetAttribute("Color", spec.color)
	cfg:SetAttribute("Number", spec.number)
	cfg:SetAttribute("Suit", spec.suit or "#263238")
	local c: Car = {
		id = id,
		player = player,
		name = spec.name,
		kind = spec.kind,
		color = spec.color,
		number = spec.number,
		temper = spec.temper or "steady",
		cfg = cfg,
		x = 0,
		z = 0,
		yaw = 0,
		vx = 0,
		vz = 0,
		speed = 0,
		health = 100,
		hurt = { front = 0, rear = 0, left = 0, right = 0 },
		dents = {},
		lastBy = nil,
		lastAt = -math.huge,
		lastHit = 0,
		quietFrom = 0,
		wrecks = 0,
		wrecked = {},
		dealt = 0,
		out = nil,
		left = false,
		target = nil,
		stuck = 0,
		backing = 0,
		swerve = 0,
		ownUid = nil,
	}
	sync(c)
	cfg.Parent = carsFolder
	state.cars[id] = c
	table.insert(state.order, id)
	return c
end

local function slotFor(k: number): { number }
	local s = Derby.slots()
	return s[((k - 1) % #s) + 1]
end

-- The loaner: an unseen box the size of a car (server/Drive scales it to the town's car size).
local function loaner(): Model
	local m = Instance.new("Model")
	m.Name = "Car"
	local box = Instance.new("Part")
	box.Name = "DerbyBox"
	box.Size = Vector3.new(16, 6, 34)
	box.CFrame = CFrame.new(0, 3, 0)
	box.Transparency = 1
	box:SetAttribute("CrashBox", true)
	box.Parent = m
	m.WorldPivot = CFrame.new()
	m:SetAttribute("PI", Rules.PI)
	m:SetAttribute("Derby", true)
	return m
end

local function pickOf(player: Player): (number, string)
	local p = picks[player.UserId] or {}
	local n = if Rules.validNumber(p.number) then p.number :: number else Rules.defaultNumber(player.UserId)
	local k = if Rules.validKind(p.kind) then p.kind :: string else Rules.defaultKind(player.UserId)
	return n, k
end

-- Puts a player at a spot in their car (own or loaner), facing (fx, fz).
local function putAt(player: Player, x: number, z: number, fx: number, fz: number)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = rootOf(player)
	if not (character and hum and root) then
		return
	end
	local up = hum.HipHeight + root.Size.Y / 2
	local at = Vector3.new(x, Derby.TOP + up + 0.4, z)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt(at, at + Vector3.new(fx, 0, fz)))
end

local exitCount = 0
-- Out of the match: their own car back, on the drive out of the pits.
local function giveBack(c: Car)
	local player = c.player
	if not player or not player.Parent then
		return
	end
	player:SetAttribute("Derby", nil)
	local character = player.Character
	local car = character and character:FindFirstChild("Car")
	if not (car and car:GetAttribute("Derby")) then
		-- (Already out of the loaner: warped away in their own car, say. Nothing to hand back.)
		event:FireClient(player, { op = "left" })
		return
	end
	local root = rootOf(player)
	local near = root ~= nil and Derby.covers(root.Position.X, root.Position.Z, 60)
	if near then
		-- On the drive out of the pits; somewhere else (moved off by something), right there.
		exitCount += 1
		local x, z, fx, fz = Derby.exitSpot(exitCount)
		pcall(putAt, player, x, z, fx, fz)
	end
	local own = nil
	pcall(function()
		own = opts.ownCar(player, c.ownUid)
	end)
	pcall(opts.drive, player, own or false)
	event:FireClient(player, { op = "left" })
end

-- ── Joining ─────────────────────────────────────────────────────────────────────────────────────

local whyAt: { [Player]: number } = {}
local function why(player: Player, w: string)
	-- (Once every few seconds: standing on the pad asks again and again.)
	local t = os.clock()
	if t - (whyAt[player] or -math.huge) < 4 then
		return
	end
	whyAt[player] = t
	event:FireClient(player, { op = "why", why = w })
end

function Server.join(player: Player): (boolean, string?)
	if carOf(player) then
		return false, "in"
	end
	if state.phase ~= "idle" and state.phase ~= "lobby" and state.phase ~= "results" then
		return false, "running"
	end
	if #players() >= Rules.CARS then
		return false, "full"
	end
	local character = player.Character
	local root = rootOf(player)
	if not character or not root then
		return false, "car"
	end
	if opts.busy(player) then
		return false, "busy"
	end
	local number, kind = pickOf(player)
	-- (Two players with one number: the second gets the next free one.)
	local taken = {}
	for _, c in state.cars do
		taken[c.number] = true
	end
	while taken[number] do
		number = number % 99 + 1
	end
	state.seq += 1
	local c = newCar(`p{player.UserId}_{state.seq}`, { name = player.DisplayName, kind = kind, color = opts.colour(player), number = number, suit = opts.colour(player) }, player)
	pcall(function()
		c.ownUid = opts.driven(player)
	end)
	local k = #players()
	local s = slotFor(k)
	c.x, c.z = s[1], s[2]
	c.yaw = math.atan2(s[3], s[4])
	putAt(player, s[1], s[2], s[3], s[4])
	pcall(opts.forget, player)
	opts.drive(player, loaner())
	player:SetAttribute("Derby", c.id)
	event:FireClient(player, { op = "joined", x = s[1], z = s[2], fx = s[3], fz = s[4], id = c.id })
	if state.phase == "idle" or state.phase == "results" then
		setPhase("lobby", now() + Rules.LOBBY)
	elseif #players() >= Rules.CARS then
		setPhase("lobby", math.min(state.untilAt, now() + 3))
	end
	return true, nil
end

-- A player leaves (LEAVE, warped away, out of their car, gone): a car in a running match counts
-- as wrecked (the last car to hurt it within 5 s gets the credit), wrecks they made are kept.
local function wreck(c: Car, t: number)
	if c.out then
		return
	end
	c.out = t
	c.health = 0
	local by = if c.lastBy and t - c.lastAt <= Rules.CREDIT then state.cars[c.lastBy] else nil
	if by and by ~= c then
		by.wrecks += 1
		table.insert(by.wrecked, c.id)
		sync(by)
	end
	sync(c)
	event:FireAllClients({ op = "wreck", id = c.id, by = by and by.id, name = c.name, byName = by and by.name })
end

local function payWrecks(c: Car): (number, number)
	-- Players wrecked (each once in 10 minutes) and Scrap Crew wrecked.
	local pl, crew = 0, 0
	local t = os.time()
	for _, id in c.wrecked do
		local v = state.cars[id]
		if v and v.player then
			local key = `{c.player and c.player.UserId}:{v.player.UserId}`
			if t - (paidFor[key] or -math.huge) >= Rules.REPAY then
				paidFor[key] = t
				pl += 1
			end
		elseif v then
			crew += 1
		end
	end
	return pl, crew
end

-- ── Career (wins, wrecks, milestones) and the weekly board ────────────────────────────────────

local function showCareer(player: Player)
	local c = careers[player.UserId]
	if c then
		player:SetAttribute("DerbyWins", c.wins)
		player:SetAttribute("DerbyWrecks", c.wrecks)
		player:SetAttribute("DerbyMs", c.ms)
	end
end

-- Gives what milestones won (indexes in MILESTONES): their gems, titles, aura and car, and a card
-- for each.
local function award(player: Player, won: { number })
	if #won == 0 then
		return
	end
	local userId = player.UserId
	local gems = 0
	for _, k in won do
		gems += Rules.MILESTONES[k].gems
	end
	if gems > 0 then
		task.spawn(function()
			for _ = 1, 3 do
				if opts.pay(userId, { coins = 0, xp = 0, gems = gems }) then
					return
				end
				task.wait(2)
			end
		end)
	end
	for _, k in won do
		local m = Rules.MILESTONES[k]
		if m.title and opts.title then
			pcall(opts.title, userId, m.title)
		end
		if m.aura and opts.aura then
			pcall(opts.aura, userId, m.aura)
		end
		if m.car and opts.car then
			pcall(opts.car, userId, m.car)
		end
		if player.Parent then
			event:FireClient(player, { op = "milestone", key = m.key })
		end
	end
end
Server._award = award

-- Hands over what milestones marked in their career didn't manage to give (a title before the
-- events loaded, the aura, the Ironjaw before a publish put it in the game data).
local function catchup(player: Player)
	local c = careers[player.UserId]
	if not c then
		return
	end
	local userId = player.UserId
	for _, m in Rules.MILESTONES do
		if bit32.band(c.ms, m.bit) == 0 then
			continue
		end
		if m.title and opts.title and opts.hasTitle and not opts.hasTitle(userId, m.title) then
			pcall(opts.title, userId, m.title)
		end
		if m.aura and opts.aura and opts.hasAura and opts.hasAura(userId, m.aura) == false then
			pcall(opts.aura, userId, m.aura)
		end
		if m.car and opts.car then
			pcall(opts.car, userId, m.car)
		end
	end
end

local function loadCareer(player: Player)
	local s = opts.store
	local raw: any = nil
	if s then
		for _ = 1, 3 do
			local ok, v = pcall(function()
				return s:GetAsync(`c{player.UserId}`)
			end)
			if ok then
				raw = v
				break
			end
			task.wait(3)
		end
	end
	careers[player.UserId] = Rules.career(raw)
	showCareer(player)
	task.delay(10, function()
		if player.Parent then
			catchup(player)
		end
	end)
end

-- This week's wrecks onto the Most Wrecks board.
local function brag(player: Player, wrecks: number)
	if wrecks <= 0 or not opts.boardStore or not opts.week then
		return
	end
	local week = opts.week()
	task.spawn(function()
		pcall(function()
			opts.boardStore(week):IncrementAsync(tostring(player.UserId), wrecks)
		end)
		if opts.names then
			pcall(function()
				opts.names:SetAsync(`{week}_{player.UserId}`, player.DisplayName)
			end)
		end
	end)
end

-- A match done (or left) with `wrecks` paid wrecks, won or not: counted into their career, and
-- any milestone it reaches marked in the same save and handed over.
local function record(player: Player, won: boolean, wrecks: number)
	if not won and wrecks <= 0 then
		return
	end
	brag(player, wrecks)
	local userId = player.UserId
	task.spawn(function()
		local reached: { number } = {}
		local saved: any = nil
		local function move(old: any): any
			local c = Rules.career(old)
			c.wins += if won then 1 else 0
			c.wrecks += wrecks
			reached = Rules.due(c)
			for _, k in reached do
				c.ms = bit32.bor(c.ms, Rules.MILESTONES[k].bit)
			end
			saved = c
			return c
		end
		local s = opts.store
		if s then
			local ok = false
			for _ = 1, 3 do
				ok = pcall(function()
					s:UpdateAsync(`c{userId}`, move)
				end)
				if ok then
					break
				end
				task.wait(2)
			end
			if not ok then
				return
			end
		else
			-- (No store, as in a test: this server's own count.)
			careers[userId] = move(careers[userId])
		end
		careers[userId] = saved
		if player.Parent then
			showCareer(player)
			award(player, reached)
		end
	end)
end
Server._record = record

function Server.leave(player: Player, reason: string?)
	local c = carOf(player)
	if not c then
		return
	end
	if state.phase == "match" then
		wreck(c, now())
		-- Their wrecks so far are paid now.
		local pl, crew = payWrecks(c)
		local pay = Rules.payFor(false, pl, crew, false, false)
		if pay.coins > 0 then
			task.spawn(opts.pay, player.UserId, pay)
		end
		record(player, false, pl + crew)
	end
	c.left = true
	if state.phase == "lobby" or state.phase == "lights" or state.phase == "idle" then
		-- Not started: their spot's simply free again.
		c.cfg:Destroy()
		state.cars[c.id] = nil
		local i = table.find(state.order, c.id)
		if i then
			table.remove(state.order, i)
		end
		if #players() == 0 and (state.phase == "lobby" or state.phase == "lights") then
			-- Nobody left to play: the Scrap Crew go home too.
			for _, other in state.cars do
				other.cfg:Destroy()
			end
			state.cars = {}
			state.order = {}
			setPhase("idle", 0)
		end
	end
	if reason ~= "gone" then
		giveBack(c)
	end
	player:SetAttribute("Derby", nil)
end

-- ── The Scrap Crew ─────────────────────────────────────────────────────────────────────────────

local function fillCrew()
	local used = {}
	for _, c in state.cars do
		used[c.number] = true
	end
	local k = #players()
	for _, crew in Rules.CREW do
		if k >= Rules.CARS then
			break
		end
		if used[crew.number] then
			continue
		end
		k += 1
		local c = newCar(`c{crew.number}`, { name = crew.name, kind = crew.kind, color = crew.color, number = crew.number, temper = crew.temper, suit = "#37474f" }, nil)
		local s = slotFor(k)
		c.x, c.z = s[1], s[2]
		c.yaw = math.atan2(s[3], s[4])
	end
end

local function alive(c: Car): boolean
	return c.out == nil and not c.left
end

-- Picks who a Scrap Crew car goes for: never more than CHASERS on one car.
local function pickTarget(me: Car)
	local chasing: { [string]: number } = {}
	for _, o in state.cars do
		if o ~= me and o.target and alive(o) and o.player == nil then
			chasing[o.target] = (chasing[o.target] or 0) + 1
		end
	end
	local best, bestScore = nil, math.huge
	for _, o in state.cars do
		if o ~= me and alive(o) and (chasing[o.id] or 0) < Rules.CHASERS then
			local d = math.sqrt((o.x - me.x) ^ 2 + (o.z - me.z) ^ 2)
			local score = d
			if me.temper == "bully" then
				score = d - o.health * 2.2
			elseif me.temper == "wild" then
				score = math.random() * 200
			elseif me.temper == "sneak" then
				-- Someone facing away: a rear hit's waiting.
				local fx, fz = math.sin(o.yaw), math.cos(o.yaw)
				local away = ((me.x - o.x) * fx + (me.z - o.z) * fz) / math.max(1, d)
				score = d + away * 80
			end
			if score < bestScore then
				best, bestScore = o, score
			end
		end
	end
	me.target = best and best.id
end

local function wrapAngle(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

local function driveCrew(c: Car, dt: number, t: number)
	if not alive(c) then
		c.speed *= math.exp(-3 * dt)
		c.vx *= math.exp(-3 * dt)
		c.vz *= math.exp(-3 * dt)
		c.x += c.vx * dt
		c.z += c.vz * dt
		return
	end
	if not c.target or not state.cars[c.target] or not alive(state.cars[c.target]) or math.random() < dt * 0.15 then
		pickTarget(c)
	end
	local tgt = c.target and state.cars[c.target]
	local power = Rules.power(c.hurt.front)
	local top = Rules.TOP * 0.92 * power * (if Derby.inWallow(c.x, c.z) then Derby.WALLOW_SPEED else 1)
	local aimX, aimZ = 0, 0
	if tgt then
		-- Lead the target a little; sneaks aim behind it.
		local lead = 0.5
		aimX, aimZ = tgt.x + tgt.vx * lead, tgt.z + tgt.vz * lead
		if c.temper == "sneak" then
			aimX -= math.sin(tgt.yaw) * 10
			aimZ -= math.cos(tgt.yaw) * 10
		end
	else
		aimX, aimZ = Derby.CX, Derby.CZ
	end
	-- Off the barrier: turn back in when near it.
	local u, v = Derby.toLocal(c.x, c.z)
	local inset = Derby.inset(u, v)
	if inset < 22 then
		local iu, iv = Derby.inward(u, v)
		local w = (22 - inset) / 22
		aimX += iu * 60 * w
		aimZ += iv * 60 * w
	end
	local want = math.atan2(aimX - c.x, aimZ - c.z)
	c.swerve += (math.random() - 0.5) * dt * (if c.temper == "wild" then 3 else 1)
	c.swerve *= math.exp(-dt)
	local diff = wrapAngle(want - c.yaw + c.swerve * 0.3)
	-- Stuck (on a wreck, in a corner): back up turning for a moment.
	if c.backing > 0 then
		c.backing -= dt
		c.speed += (-18 - c.speed) * math.min(1, dt * 3)
		c.yaw = wrapAngle(c.yaw - diff * math.min(1, dt * 1.5))
	else
		local throttle = if math.abs(diff) > 1.6 then 0.45 else 1
		c.speed += (top * throttle - c.speed) * math.min(1, dt * 0.9)
		local turn = math.clamp(diff * 2.2, -1, 1)
		local rate = math.min(math.abs(c.speed) / 14, 1.35)
		c.yaw = wrapAngle(c.yaw + turn * rate * dt)
	end
	-- Pull from a crumpled front.
	c.yaw = wrapAngle(c.yaw + Rules.pull(c.hurt.front, c.hurt.left, c.hurt.right) * dt)
	-- Velocity eases toward the heading (grip), so a hit's shove dies away.
	local fx, fz = math.sin(c.yaw), math.cos(c.yaw)
	local grip = 1 - math.exp(-dt * 3.2)
	c.vx += (fx * c.speed - c.vx) * grip
	c.vz += (fz * c.speed - c.vz) * grip
	local before = Vector3.new(c.x, 0, c.z)
	c.x += c.vx * dt
	c.z += c.vz * dt
	-- Never through the barrier.
	u, v = Derby.toLocal(c.x, c.z)
	inset = Derby.inset(u, v)
	local edge = Server.HW + 0.5
	if inset < edge then
		local iu, iv = Derby.inward(u, v)
		c.x += iu * (edge - inset)
		c.z += iv * (edge - inset)
		local into = c.vx * -iu + c.vz * -iv
		if into > 0 then
			c.vx += iu * into * 1.3
			c.vz += iv * into * 1.3
			c.speed *= 0.5
		end
	end
	local moved = (Vector3.new(c.x, 0, c.z) - before).Magnitude
	if moved < 2 * dt and c.backing <= 0 and t - state.startedAt > 3 then
		c.stuck += dt
		if c.stuck > 2.5 then
			c.stuck = 0
			c.backing = 1.4
		end
	else
		c.stuck = 0
	end
end

-- ── Hits ────────────────────────────────────────────────────────────────────────────────────────

local function hurtSide(c: Car, zone: string, dmg: number)
	local h = c.hurt :: any
	h[zone] = math.min(1, (h[zone] or 0) + dmg / 45)
end

local function collide(a: Car, b: Car, t: number)
	-- (Two players: their screens push them apart as they touch, so the server, a moment behind,
	-- may never see their boxes cross; a little slack round each catches the touch.)
	local slack = if a.player and b.player then 0.8 else 0
	local ba = Crash.box(a.x, a.z, math.sin(a.yaw), math.cos(a.yaw), Server.HL + slack, Server.HW + slack)
	local bb = Crash.box(b.x, b.z, math.sin(b.yaw), math.cos(b.yaw), Server.HL + slack, Server.HW + slack)
	local hit = Crash.hit(ba, bb)
	if not hit then
		return
	end
	local ma = Crash.mass(Server.HL, Server.HW)
	local bodyA = { vx = a.vx, vz = a.vz, w = 0, m = if a.player then math.huge else ma, i = math.huge }
	local bodyB = { vx = b.vx, vz = b.vz, w = 0, m = if b.player then math.huge else ma, i = math.huge }
	-- (The closing speed from both cars as they were.)
	local rx, rz = a.vx - b.vx, a.vz - b.vz
	local closing = rx * hit.nx + rz * hit.nz
	if not (a.player and b.player) then
		Crash.bump(ba, bodyA, bb, bodyB, hit)
		local back, on = Crash.apart(bodyA.m, bodyB.m, hit.depth)
		if not a.player then
			a.vx, a.vz = bodyA.vx, bodyA.vz
			a.x -= hit.nx * back
			a.z -= hit.nz * back
			a.speed *= 0.7
		end
		if not b.player then
			b.vx, b.vz = bodyB.vx, bodyB.vz
			b.x += hit.nx * on
			b.z += hit.nz * on
			b.speed *= 0.7
		end
		-- (Two players: their own screens bump them: client/Crashes.)
	end
	if state.phase ~= "match" or t - state.startedAt < Rules.GRACE then
		return
	end
	local key = if a.id < b.id then `{a.id}|{b.id}` else `{b.id}|{a.id}`
	if t - (state.pairs[key] or -math.huge) < Rules.PAIR_GAP then
		return
	end
	if closing <= Rules.NUDGE then
		return
	end
	state.pairs[key] = t
	local za = Rules.zone(a.x, a.z, math.sin(a.yaw), math.cos(a.yaw), Server.HL, Server.HW, hit.px, hit.pz)
	local zb = Rules.zone(b.x, b.z, math.sin(b.yaw), math.cos(b.yaw), Server.HL, Server.HW, hit.px, hit.pz)
	-- A hulk takes no more (it's out) but still hurts whoever hits it.
	local da = if alive(a) then Rules.damage(closing, za) else 0
	local db = if alive(b) then Rules.damage(closing, zb) else 0
	if da <= 0 and db <= 0 then
		return
	end
	-- Where on each car the hit landed (its own frame), for the dents.
	local ax, az = Rules.spot(a.x, a.z, math.sin(a.yaw), math.cos(a.yaw), Server.HL, Server.HW, hit.px, hit.pz)
	local bx, bz = Rules.spot(b.x, b.z, math.sin(b.yaw), math.cos(b.yaw), Server.HL, Server.HW, hit.px, hit.pz)
	local function take(c: Car, by: Car, d: number, zone: string, lx: number, lz: number)
		if d <= 0 then
			return
		end
		c.health -= d
		hurtSide(c, zone, d)
		c.dents = c.dents or {}
		Rules.addDent(c.dents, lx, lz, d)
		c.quietFrom = t
		if alive(by) then
			c.lastBy = by.id
			c.lastAt = t
			by.dealt += d
			by.lastHit = d
			by.quietFrom = t
		end
	end
	take(a, b, da, za, ax, az)
	take(b, a, db, zb, bx, bz)
	sync(a)
	sync(b)
	event:FireAllClients({ op = "hit", a = a.id, b = b.id, za = za, zb = zb, da = math.floor(da), db = math.floor(db), ca = a.color, cb = b.color, x = hit.px, z = hit.pz, ua = ax, va = az, ub = bx, vb = bz })
	for _, c in { a, b } do
		if alive(c) and c.health <= 0 then
			wreck(c, t)
		end
	end
end

-- ── The match ──────────────────────────────────────────────────────────────────────────────────

local function lastPlayers(): number
	local n = 0
	for _, c in state.cars do
		if c.player and not c.left then
			n += 1
		end
	end
	return n
end

local function finish()
	local t = now()
	local list = {}
	for _, id in state.order do
		local c = state.cars[id]
		if c then
			table.insert(list, { id = c.id, health = if c.out then 0 else c.health, wrecks = c.wrecks, dealt = c.dealt, out = c.out, lastHit = c.lastHit, car = c })
		end
	end
	local order = Rules.order(list)
	local winner = order[1] and order[1].car
	local top = {}
	for i = 1, math.min(3, #order) do
		local c = order[i].car
		table.insert(top, { name = c.name, number = c.number, color = c.color, kind = c.kind, crew = c.player == nil, wrecks = c.wrecks })
	end
	for place, e in order do
		local c = e.car
		local player = c.player
		if player and not c.left and player.Parent then
			local pl, crew = payWrecks(c)
			local won = c == winner
			local pay = Rules.payFor(true, pl, crew, won, state.versus)
			task.spawn(function()
				local ok = false
				for _ = 1, 3 do
					ok = opts.pay(player.UserId, pay)
					if ok then
						break
					end
					task.wait(2)
				end
			end)
			local shown = { coins = pay.coins, xp = pay.xp, gems = pay.gems }
			if opts.boost then
				shown.coins = math.floor(pay.coins * opts.boost(player.UserId, "coins"))
				shown.xp = math.floor(pay.xp * opts.boost(player.UserId, "xp"))
			end
			event:FireClient(player, { op = "result", order = top, place = place, cars = #order, won = won, wrecks = c.wrecks, pay = shown, versus = state.versus })
			-- (After the result, so its milestone cards come behind the result card.)
			task.delay(0.6, function()
				record(player, won, pl + crew)
			end)
		end
	end
	setPhase("results", t + Rules.RESULTS)
	-- Everyone out, back in their own cars; the cars go (fully mended for the next match).
	for _, id in state.order do
		local c = state.cars[id]
		if c and c.player and not c.left then
			c.left = true
			pcall(giveBack, c)
		end
	end
	-- (Cleared now, so AGAIN during the results starts the next lobby clean; the old cars'
	-- Configurations go a moment later, once every screen has the result.)
	local old = {}
	for _, c in state.cars do
		table.insert(old, c.cfg)
	end
	state.cars = {}
	state.order = {}
	state.pairs = {}
	table.clear(lastPos)
	task.delay(1.2, function()
		for _, cfg in old do
			cfg:Destroy()
		end
	end)
end

local function startMatch()
	fillCrew()
	local real = lastPlayers()
	state.versus = real >= 2
	setPhase("lights", now() + Rules.LIGHTS)
	folder:SetAttribute("Cars", #state.order)
end

local function go()
	local t = now()
	state.startedAt = t
	for _, c in state.cars do
		c.quietFrom = t
	end
	setPhase("match", t + Rules.MATCH)
	event:FireAllClients({ op = "go" })
end

local function tick(dt: number)
	local t = now()
	-- Players' cars: where they are, from their avatars; gone, out of their car or out of the
	-- arena (warped away) and they've left.
	for _, c in players() do
		local player = c.player :: Player
		local root = rootOf(player)
		local character = player.Character
		local car = character and character:FindFirstChild("Car")
		if not player.Parent or not root or not character or not car or not car:GetAttribute("Derby") then
			Server.leave(player, if player.Parent then nil else "gone")
			continue
		end
		local p = root.Position
		if state.phase == "match" or state.phase == "lights" then
			if not Derby.inArena(p.X, p.Z, -12) then
				Server.leave(player)
				continue
			end
		end
		local prev = lastPos[c.id]
		if prev and dt > 0 then
			local vx, vz = (p.X - prev.X) / dt, (p.Z - prev.Z) / dt
			-- (A jump in position isn't speed: a teleport.)
			if vx * vx + vz * vz < (Rules.FAST * 1.5) ^ 2 then
				c.vx = c.vx + (vx - c.vx) * 0.6
				c.vz = c.vz + (vz - c.vz) * 0.6
			end
		end
		lastPos[c.id] = p
		c.x, c.z = p.X, p.Z
		local look = root.CFrame.LookVector
		c.yaw = math.atan2(look.X, look.Z)
	end
	if state.phase == "lobby" then
		if #players() == 0 then
			setPhase("idle", 0)
		elseif t >= state.untilAt then
			startMatch()
		end
		return
	elseif state.phase == "lights" then
		-- (The Scrap Crew on their spots, for every screen to draw while the lights count down.)
		local poses = {}
		for _, id in state.order do
			local c = state.cars[id]
			if c and not c.player then
				table.insert(poses, { id, math.floor(c.x * 10) / 10, math.floor(c.z * 10) / 10, math.floor(c.yaw * 1000) / 1000, 0 })
			end
		end
		poseEvent:FireAllClients(t, poses)
		if t >= state.untilAt then
			go()
		end
		return
	elseif state.phase == "results" then
		if t >= state.untilAt then
			setPhase("idle", 0)
		end
		return
	elseif state.phase ~= "match" then
		return
	end
	-- The Scrap Crew drive.
	local poses = {}
	for _, id in state.order do
		local c = state.cars[id]
		if c and not c.player then
			driveCrew(c, dt, t)
			table.insert(poses, { id, math.floor(c.x * 10) / 10, math.floor(c.z * 10) / 10, math.floor(c.yaw * 1000) / 1000, math.floor(c.speed) })
		end
	end
	poseEvent:FireAllClients(t, poses)
	-- Every pair of cars.
	local list = {}
	for _, id in state.order do
		local c = state.cars[id]
		if c and not c.left then
			table.insert(list, c)
		end
	end
	for i = 1, #list - 1 do
		for j = i + 1, #list do
			local a, b = list[i], list[j]
			if (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 < 40 * 40 then
				collide(a, b, t)
			end
		end
	end
	-- Quiet too long: smoking, losing health (no credit).
	for _, c in list do
		if alive(c) and t - c.quietFrom > Rules.QUIET then
			c.health -= Rules.DRAIN * dt
			c.cfg:SetAttribute("Smoking", true)
			if c.health <= 0 then
				c.lastBy = nil
				wreck(c, t)
			end
			sync(c)
		elseif c.cfg:GetAttribute("Smoking") then
			c.cfg:SetAttribute("Smoking", nil)
		end
	end
	-- The end: one car (or none) left running, time up, or no players left.
	local running = 0
	for _, c in list do
		if alive(c) then
			running += 1
		end
	end
	if running <= 1 or t >= state.untilAt or lastPlayers() == 0 then
		finish()
	end
end

-- ── Picks (Callahan's card) ─────────────────────────────────────────────────────────────────────

local function loadPicks(player: Player)
	local s = opts.store
	if not s then
		return
	end
	local ok, v = pcall(function()
		return s:GetAsync(`u{player.UserId}`)
	end)
	if ok and type(v) == "table" then
		picks[player.UserId] = { number = v.number, kind = v.kind, seen = v.seen == true }
	else
		picks[player.UserId] = picks[player.UserId] or {}
	end
	local p = picks[player.UserId]
	local n, k = pickOf(player)
	player:SetAttribute("DerbyNumber", n)
	player:SetAttribute("DerbyKind", k)
	player:SetAttribute("DerbySeen", p.seen == true)
end

local function savePicks(player: Player)
	local s = opts.store
	local p = picks[player.UserId]
	if not s or not p then
		return
	end
	task.spawn(function()
		pcall(function()
			s:SetAsync(`u{player.UserId}`, { number = p.number, kind = p.kind, seen = p.seen })
		end)
	end)
end

function Server.start(remotes: Instance, o: Opts)
	opts = o
	folder = Instance.new("Folder")
	folder.Name = "DerbyMatch"
	carsFolder = Instance.new("Folder")
	carsFolder.Name = "Cars"
	carsFolder.Parent = folder
	folder.Parent = ReplicatedStorage
	setPhase("idle", 0)
	event = Instance.new("RemoteEvent")
	event.Name = "Derby"
	event.Parent = remotes
	poseEvent = Instance.new("UnreliableRemoteEvent")
	poseEvent.Name = "DerbyPose"
	poseEvent.Parent = remotes
	local lastAsk: { [Player]: number } = {}
	event.OnServerEvent:Connect(function(player: Player, msg: any)
		if type(msg) ~= "table" then
			return
		end
		local t = os.clock()
		if t - (lastAsk[player] or 0) < 0.4 then
			return
		end
		lastAsk[player] = t
		if msg.op == "join" then
			local root = rootOf(player)
			local px, pz = Derby.toWorld(0, Derby.PAD.v0)
			if not root or (root.Position - Vector3.new(px, root.Position.Y, pz)).Magnitude > Server.NEAR then
				why(player, "far")
				return
			end
			local ok, w = Server.join(player)
			if not ok and w then
				why(player, w)
			end
		elseif msg.op == "leave" then
			Server.leave(player)
		elseif msg.op == "pick" then
			local p = picks[player.UserId] or {}
			if Rules.validNumber(msg.number) then
				p.number = msg.number
			end
			if Rules.validKind(msg.kind) then
				p.kind = msg.kind
			end
			-- (Closing the rules card the first time says so in the same message: a second one
			-- right behind this fell to the rate limit above, so the card came back every visit.)
			if msg.seen == true then
				p.seen = true
				player:SetAttribute("DerbySeen", true)
			end
			picks[player.UserId] = p
			local n, k = pickOf(player)
			player:SetAttribute("DerbyNumber", n)
			player:SetAttribute("DerbyKind", k)
			savePicks(player)
		end
	end)
	Players.PlayerAdded:Connect(function(p)
		task.spawn(loadPicks, p)
		task.spawn(loadCareer, p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(loadPicks, p)
		task.spawn(loadCareer, p)
	end
	-- The Most Wrecks board's rows for every client (client/Derby writes them on the board), looked
	-- up each minute.
	if opts.boardStore and opts.week then
		task.spawn(function()
			local HttpService = game:GetService("HttpService")
			while true do
				local week = opts.week()
				local ok, page = pcall(function()
					return opts.boardStore(week):GetSortedAsync(false, Rules.BOARD_TOP):GetCurrentPage()
				end)
				if ok and type(page) == "table" then
					local rows = {}
					for _, e in page do
						local id = tonumber(e.key)
						if id and type(e.value) == "number" and e.value > 0 then
							local name: any = nil
							local p = Players:GetPlayerByUserId(id)
							if p then
								name = p.DisplayName
							elseif opts.names then
								pcall(function()
									name = opts.names:GetAsync(`{week}_{id}`)
								end)
							end
							table.insert(rows, { n = if type(name) == "string" then name else "Driver", w = e.value })
						end
					end
					pcall(function()
						event.Parent:SetAttribute(Rules.BOARD_ATTR, HttpService:JSONEncode(rows))
					end)
				end
				task.wait(60)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		Server.leave(p, "gone")
		picks[p.UserId] = nil
		careers[p.UserId] = nil
		lastAsk[p] = nil
		whyAt[p] = nil
	end)
	-- The pad: drive (or walk) onto it to join.
	local padCheck = 0
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		padCheck += dt
		if padCheck >= 0.25 then
			padCheck = 0
			if state.phase == "idle" or state.phase == "lobby" then
				for _, p in Players:GetPlayers() do
					local root = rootOf(p)
					if root and Derby.onPad(root.Position.X, root.Position.Z) and not carOf(p) then
						local ok, w = Server.join(p)
						if not ok and w and w ~= "in" then
							why(p, w)
						end
					end
				end
			end
		end
		acc += dt
		if acc >= Server.TICK then
			local step = acc
			acc = 0
			local ok, err = pcall(tick, step)
			if not ok then
				warn("Derby:", err)
			end
		end
	end)
end

return Server
