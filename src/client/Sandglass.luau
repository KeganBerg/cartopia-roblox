--!strict
-- Sandglass City's desert half on the player's screen (shared/Sandglass has the places and the
-- rules, server/Sandglass checks and keeps everything, client/SandglassCity is the city itself):
-- Dusty Mae and her map, the five shards (the bank's safe and its three painted clues; the ore
-- cart down to the flooded shaft; Eagle Mesa's ledges; the midday mirage; the canyon's marks by
-- night), the sandstorms, the sun dial and its beam, and the gate the storms uncover.
--
-- Each place is only drawn while you're near it, the mine's deep level only while you're in it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sand = require(Shared:WaitForChild("Sandglass")) :: any
local Desert = require(Shared:WaitForChild("Desert")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local Kit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any

local Client = {}

local player = Players.LocalPlayer
local toast, sfx = Kit.toast, Kit.sfx

-- Down in the mine: dark, the lanterns and your own doing the lighting.
local MINE_LIGHT = {
	ambient = Color3.fromHex("#3c342e"),
	brightness = 0,
	exposure = 0.1,
	bloom = 0.35,
	threshold = 1.4,
	saturation = 0.08,
	contrast = 0.08,
	fog = Color3.fromHex("#0e0a08"),
	fogStart = 50,
	fogEnd = 210,
}

-- ---- What's known -----------------------------------------------------------------------------------

local S = Sand.decode(nil)
local loaded = false
local step = 0 -- the quest's
local function read()
	local text = player:GetAttribute("Sandglass") :: string?
	loaded = type(text) == "string"
	S = Sand.decode(text)
	step = Quests.decode(player:GetAttribute("SideQuests") :: string?)[Sand.QUEST] or 0
end
local function finished(): boolean
	return S.have.out or step >= Quests.DONE
end
function Client.state(): (any, number)
	return S, step
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end
local function phaseNow(): number
	return clock.dayPhase(DateTime.now().UnixTimestampMillis)
end

local event: RemoteEvent? = nil
local function ask(action: string, a: any?)
	if event then
		event:FireServer(action, a)
	end
end

local function popup(): any
	local popups = script.Parent:FindFirstChild("Popups")
	local card = popups and popups:FindFirstChild("Sandglass")
	return if card then (require(card :: any) :: any) else nil
end

-- ---- Places drawn while you're near --------------------------------------------------------------------

type Site = {
	id: string,
	at: Vector3,
	near: number,
	folder: Model?,
	building: boolean,
	build: (m: Model) -> (),
	refresh: (() -> ())?, -- shows it as the player's progress stands
	step: ((dt: number, p: Vector3) -> ())?, -- each frame, once built
	clear: (() -> ())?,
}
local sites: { Site } = {}
local function v3(s: any): Vector3
	return Vector3.new(s.x, s.y, s.z)
end

local function refresh()
	for _, s in sites do
		if s.folder and not s.building and s.refresh then
			local ok, err = pcall(s.refresh)
			if not ok then
				warn(`Sandglass {s.id}: {err}`)
			end
		end
	end
end
local function build(s: Site)
	local m = Instance.new("Model")
	m.Name = `Sandglass_{s.id}`
	m.Parent = workspace
	s.folder = m
	s.building = true
	task.spawn(function()
		local ok, err = pcall(s.build, m)
		if not ok then
			warn(`Sandglass {s.id}: {err}`)
		end
		s.building = false
		if s.folder == m and s.refresh then
			pcall(s.refresh)
		end
	end)
end
local function unbuild(s: Site)
	if s.folder then
		s.folder:Destroy()
		s.folder = nil
	end
	if s.clear then
		s.clear()
	end
end

-- A shard standing over a spot, turning, with its prompt: { model, prompt, take() }.
type Held = { list: { any }, at: Vector3, prompt: ProximityPrompt?, gone: number?, scale: number, folder: Model }
local function shardAt(parent: Instance, id: string, at: Vector3, scale: number): Held
	local m = Instance.new("Model")
	m.Name = `Shard_{id}`
	m.Parent = parent
	local list = Kit.parts(Sand.shardPieces(id, scale), CFrame.new(at), m)
	Kit.glow(list[1].part, Sand.SHARD[id].colour, 16 * math.min(scale, 1.6), 2)
	Kit.sparkle(list[1].part, Sand.SHARD[id].colour, 8)
	return { list = list, at = at, scale = scale, folder = m }
end
-- Each frame: turning and bobbing; once taken, up and away.
local function stepShard(h: Held, t: number, dt: number)
	local up, turn = math.sin(t * 1.5) * 0.25, t * 0.9
	local gone = h.gone
	if gone then
		gone += dt
		h.gone = gone
		up += gone * gone * 9
		turn += gone * gone * 14
		local k = math.clamp(gone / 0.8, 0, 1)
		for _, b in h.list do
			b.part.Transparency = b.t + (1 - b.t) * k
		end
	end
	Kit.shift(h.list, CFrame.new(h.at + Vector3.new(0, up, 0)) * CFrame.Angles(0, turn, 0))
end

-- ---- Dusty Mae ----------------------------------------------------------------------------------------

do
	local folk: any = nil
	table.insert(sites, {
		id = "mae",
		at = v3(Sand.MAE),
		near = 260,
		folder = nil,
		building = false,
		build = function(m)
			folk = QuestFolk.build("mae", Quests.LOOKS.mae, Kit.frame(Sand.MAE), m)
			Kit.nameTag(m, folk.head, "Dusty Mae")
			local talk = Kit.prompt(folk.head, "Talk", "Dusty Mae", 11)
			talk.Triggered:Connect(function()
				sfx("click")
				local card = popup()
				if card then
					card.map()
				end
			end)
		end,
		step = function(_dt, p)
			if folk then
				QuestFolk.update(folk, os.clock(), p)
			end
		end,
		clear = function()
			folk = nil
		end,
	} :: Site)
end

-- ---- The bank's safe and its clues --------------------------------------------------------------------

do
	local safeP: ProximityPrompt? = nil
	local shown: Held? = nil
	table.insert(sites, {
		id = "bank",
		at = v3(Sand.SAFE),
		near = 420,
		folder = nil,
		building = false,
		build = function(m)
			Kit.parts(Sand.platePieces(), Kit.frame(Sand.BANK), m)
			for k = 1, #Sand.CLUES do
				Kit.parts(Sand.cluePieces(k), Kit.frame(Sand.clueAt(k)), m)
			end
			local p = Kit.prompt(Kit.anchor(m, "Safe", Sand.SAFE.x, Sand.SAFE.y + 4, Sand.SAFE.z), "Turn the dials", "Bank Vault", 10)
			p.Triggered:Connect(function()
				local card = popup()
				if card then
					card.safe(event)
				end
			end)
			safeP = p
		end,
		refresh = function()
			if safeP then
				safeP.Enabled = not S.have.safe
			end
		end,
		step = function(dt)
			local h = shown
			if h then
				stepShard(h, os.clock(), dt)
				if (h.gone or 0) > 1.2 then
					h.folder:Destroy()
					shown = nil
				end
			end
		end,
		clear = function()
			safeP, shown = nil, nil
		end,
	} :: Site)
	-- (The shard out of the opened safe, before it's yours.)
	function Client._safeOpened()
		for _, s in sites do
			if s.id == "bank" and s.folder then
				local x, y, z = Sand.inFrame(Sand.BANK, 0, 5, -3)
				local h = shardAt(s.folder, "safe", Vector3.new(x, y, z), 1.2)
				shown = h
				task.delay(1.6, function()
					h.gone = 0
				end)
			end
		end
	end
end

-- ---- The mine --------------------------------------------------------------------------------------------

local deep: any = nil -- the deep level while you're in it
local riding = false
local lantern: PointLight? = nil

local function deepFrame(): CFrame
	return Kit.frame(Sand.DEEP)
end
local function setWater(level: number, now: boolean?)
	local d = deep
	if not d then
		return
	end
	if now then
		d.water = level
	end
	d.wantWater = level
end
local function drawWater()
	local d = deep
	local f = deepFrame()
	local y = Sand.waterY(d.water)
	d.surface.CFrame = f * CFrame.new(0, y - 6, 39.5)
	for i, r in d.rafts do
		local bob = math.sin(os.clock() * 1.1 + i * 1.7) * 0.12
		Kit.shift(r.list, f * CFrame.new(r.a, y + 0.9 + bob, r.b) * CFrame.Angles(math.sin(os.clock() * 0.9 + i) * 0.015, 0, math.sin(os.clock() * 0.7 + i * 2) * 0.02))
	end
	Kit.shift(d.float, f * CFrame.new(11, Sand.gaugeY(d.water), 18))
end
local function refreshDeep()
	local d = deep
	if not d then
		return
	end
	setWater(S.water)
	local have = S.have.mine
	d.wantCage = if S.cage or have then 1 else 0
	for _, p in d.levers do
		p.prompt.Enabled = not have and not S.cage
	end
	if d.shardPrompt then
		d.shardPrompt.Enabled = S.cage and not have
	end
	if have and d.shard and not d.shard.gone then
		d.shard.gone = 0
	end
end
local function leaveDeep(words: string?)
	Kit.move(Sand.MINE_OUT, {
		colour = "#0c0806",
		words = words,
		after = function()
			if deep then
				deep.model:Destroy()
				deep = nil
			end
		end,
	})
end
local function buildDeep()
	if deep then
		return
	end
	local m = Instance.new("Model")
	m.Name = "SandglassMine"
	m.Parent = workspace
	local f = deepFrame()
	local d: any = { model = m, rafts = {}, levers = {}, water = S.water, wantWater = S.water, cage = 0, wantCage = 0 }
	deep = d
	Kit.parts(Sand.deepPieces(), f, m, 120)
	d.cart = Kit.parts(Sand.cartPieces(), f * CFrame.new(0, Sand.railY(Sand.RIDE), Sand.RIDE), m)
	-- The water: a dark sheet filling the shaft, a little light in it.
	local w = Instance.new("Part")
	w.Name = "ShaftWater"
	w.Anchored, w.CanCollide, w.CanTouch, w.CanQuery = true, false, false, false
	w.Size = Vector3.new(52, 12, 40)
	w.Material = Enum.Material.Glass
	w.Color = Color3.fromHex("#2f7f86")
	w.Transparency = 0.25
	w.CastShadow = false
	w.Parent = m
	Kit.glow(w, "#4fc3c9", 40, 0.7)
	d.surface = w
	for i, q in Sand.RAFTS do
		table.insert(d.rafts, { a = q[1], b = q[2], list = Kit.parts(Sand.raftPieces(i), f, m) })
	end
	-- The gauge's float: a red ball on a rod.
	d.float = Kit.parts({
		{ n = "GaugeFloat", s = "Cylinder", u = 0, y = 0, v = 0, w = 1.6, h = 0.5, d = 0.5, c = "#f2ead8", m = "Metal" },
		{ n = "GaugeBall", s = "Ball", u = 0, y = 0, v = -0.1, w = 0.9, h = 0.9, d = 0.9, c = "#e23b2e", m = "SmoothPlastic" },
	}, f, m)
	for k, at in Sand.LEVER_AT do
		local frame = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, Sand.DEEP.yaw, 0)
		local list = Kit.parts(Sand.leverPieces(k), frame, m)
		local handle = {}
		for _, b in list do
			if b.tag == "handle" then
				table.insert(handle, b)
			end
		end
		local p = Kit.prompt(Kit.anchor(m, "Lever", at.x, at.y + 3, at.z), "Pull", Sand.LEVERS[k].name, 7)
		p.Triggered:Connect(function()
			ask("lever", k)
		end)
		table.insert(d.levers, { prompt = p, handle = handle, frame = frame, t = 0 })
	end
	local plinth = f * CFrame.new(0, 1.4, 72)
	d.cageAt = plinth
	d.cageList = Kit.parts(Sand.cagePieces(), plinth, m)
	if not S.have.mine then
		d.shard = shardAt(m, "mine", v3(Sand.MINE_SHARD) + Vector3.new(0, 1, 0), 1.3)
		local sp = Kit.prompt(Kit.anchor(m, "ShardSpot", Sand.MINE_SHARD.x, Sand.MINE_SHARD.y, Sand.MINE_SHARD.z), "Take the shard", "Sun-glass Shard", 10)
		sp.Triggered:Connect(function()
			ask("mine")
		end)
		d.shardPrompt = sp
	end
	Kit.prompt(Kit.anchor(m, "CartBack", Sand.CART_BACK.x, Sand.CART_BACK.y + 3, Sand.CART_BACK.z), "Ride back up", "Ore Cart", 11).Triggered:Connect(function()
		sfx("click")
		leaveDeep()
	end)
	d.ready = true
	refreshDeep()
	d.cage = d.wantCage
	drawWater()
end
-- The ride down: you sit in the cart, it runs down the rails to the landing.
local function ride()
	if riding or not Kit.afoot() then
		return
	end
	local character, root, humanoid = Kit.body()
	if not (character and root and humanoid) then
		return
	end
	riding = true
	task.spawn(function()
		local f = Kit.flash("#0c0806")
		task.wait(0.4)
		local ok, err = pcall(buildDeep)
		if not ok or not character.Parent then
			warn(`Sandglass mine: {err}`)
			Kit.unflash(f)
			riding = false
			return
		end
		root.Anchored = true
		humanoid.Sit = true
		local frame = deepFrame()
		-- (The rails lift the cart's seat: the player's middle that far over them.)
		local seat = CFrame.new(0, 2.15 + root.Size.Y / 2 + 0.35, -1.2) * CFrame.Angles(0, math.pi, 0)
		local function at(v: number): CFrame
			local a, b = Sand.railY(v - 2), Sand.railY(v + 2)
			return frame * CFrame.new(0, Sand.railY(v) + 0.2, v) * CFrame.Angles(-math.atan2(b - a, 4), 0, 0)
		end
		character:PivotTo(at(Sand.RIDE) * seat)
		local cam = workspace.CurrentCamera
		if cam then
			-- (Behind the cart, looking down the tunnel.)
			local c = at(Sand.RIDE)
			cam.CFrame = CFrame.lookAt((c * CFrame.new(0, 9, -13)).Position, (c * CFrame.new(0, 3, 20)).Position)
		end
		task.wait(0.3)
		Kit.unflash(f)
		local t0 = os.clock()
		local clack = 0
		while character.Parent and deep and humanoid.Health > 0 do
			local t = (os.clock() - t0) / Sand.RIDE_TIME
			if t >= 1 then
				break
			end
			-- (Away gently, quick down the middle, easing onto the landing.)
			local e = t * t * (3 - 2 * t)
			local v = Sand.RIDE * (1 - e)
			local c = at(v)
			Kit.shift(deep.cart, c)
			root.CFrame = c * seat * CFrame.new(math.sin(os.clock() * 17) * 0.03, math.sin(os.clock() * 23) * 0.04, 0)
			clack -= 1
			if math.floor(-v / 9) ~= clack then
				clack = math.floor(-v / 9)
				Kit.play("step", 0.7, 0.22)
			end
			RunService.Heartbeat:Wait()
		end
		if character.Parent and deep then
			Kit.shift(deep.cart, at(0))
			humanoid.Sit = false
			character:PivotTo(CFrame.new(Sand.CART_STOP.x, Sand.CART_STOP.y + humanoid.HipHeight + root.Size.Y / 2 + 0.3, Sand.CART_STOP.z) * CFrame.Angles(0, Sand.CART_STOP.yaw, 0))
			root.AssemblyLinearVelocity = Vector3.zero
		end
		root.Anchored = false
		riding = false
		if not S.have.mine then
			toast("Set the water on the red mark ⛏️")
		end
	end)
end
local function stepDeep(dt: number, p: Vector3)
	local d = deep
	if not d or not d.ready then
		return
	end
	d.water += (d.wantWater - d.water) * (1 - math.exp(-dt * 1.4))
	d.cage += (d.wantCage - d.cage) * (1 - math.exp(-dt * 1.1))
	drawWater()
	Kit.shift(d.cageList, d.cageAt * CFrame.new(0, d.cage * 11, 0))
	for _, l in d.levers do
		if l.t > 0 then
			l.t = math.max(0, l.t - dt)
			local k = math.sin(l.t / 0.7 * math.pi)
			Kit.shift(l.handle, l.frame * CFrame.new(0, 1.6, 0) * CFrame.Angles(-k * 0.9, 0, 0) * CFrame.new(0, -1.6, 0))
		end
	end
	if d.shard then
		stepShard(d.shard, os.clock(), dt)
	end
	-- In the water: back on the landing.
	if not riding and not Kit.moving and Sand.inDeep(p.X, p.Y, p.Z) and p.Y < Sand.DEEP.y + Sand.waterY(d.water) + 1.5 then
		sfx("putt")
		Kit.move(Sand.CART_STOP, { colour = "#123338", words = "Splash! Back on the landing 💦" })
	end
end

do
	local rideP: ProximityPrompt? = nil
	table.insert(sites, {
		id = "mine",
		at = v3(Sand.MINE_IN),
		near = 300,
		folder = nil,
		building = false,
		build = function(m)
			local p = Kit.prompt(Kit.anchor(m, "MineRide", Sand.MINE_IN.x, Sand.MINE_IN.y + 3, Sand.MINE_IN.z), "Ride the ore cart", "Lucky Strike Mine", 14)
			p.Triggered:Connect(ride)
			rideP = p
		end,
		refresh = function()
			if rideP then
				rideP.Enabled = not S.have.mine
			end
		end,
		clear = function()
			rideP = nil
		end,
	} :: Site)
end

-- ---- Eagle Mesa's climb ---------------------------------------------------------------------------------

do
	local loose: { [number]: any } = {}
	local shard: Held? = nil
	local camp = 0 -- the highest camp reached (this visit): its rope can be climbed from the foot
	local rope: ProximityPrompt? = nil
	local function setRope()
		if rope then
			rope.Enabled = camp > 0 and not S.have.mesa
			rope.ActionText = `Climb to camp {math.max(1, camp)}`
		end
	end
	table.insert(sites, {
		id = "mesa",
		at = v3(Sand.CLIMB[13]),
		near = 520,
		folder = nil,
		building = false,
		build = function(m)
			for i, l in Sand.CLIMB do
				local frame = Kit.frame(l)
				local list = Kit.parts(Sand.ledgePieces(l, i), frame, m)
				if l.kind == "crumble" then
					loose[i] = Kit.loose(list, frame, 1.1, 4, 16)
				end
				if i % 5 == 0 then
					task.wait()
				end
			end
			local F = Sand.MESA_FOOT
			local p = Kit.prompt(Kit.anchor(m, "MesaRope", F.x, F.y + 3, F.z), "Climb to camp 1", "Climber's Rope", 12)
			p.Triggered:Connect(function()
				local c = Sand.camps()[camp]
				if c and Kit.afoot() then
					Kit.move({ x = c.x, y = c.y, z = c.z, yaw = c.yaw }, { colour = "#7f3b23" })
				end
			end)
			rope = p
			Kit.parts(Sand.pedestalPieces(), Kit.frame(Sand.MESA_SHARD), m)
			if not S.have.mesa then
				shard = shardAt(m, "mesa", v3(Sand.MESA_SHARD) + Vector3.new(0, 0.6, 0), 1.2)
				local sp = Kit.prompt(Kit.anchor(m, "ShardSpot", Sand.MESA_SHARD.x, Sand.MESA_SHARD.y, Sand.MESA_SHARD.z), "Take the shard", "Sun-glass Shard", 10)
				sp.Triggered:Connect(function()
					ask("mesa")
				end)
				;(shard :: Held).prompt = sp
			end
			setRope()
		end,
		refresh = function()
			setRope()
			if shard and S.have.mesa and not shard.gone then
				shard.gone = 0
				if shard.prompt then
					shard.prompt.Enabled = false
				end
			end
		end,
		step = function(dt, p)
			for i, l in loose do
				if l.t then
					Kit.stepLoose(l, dt)
				elseif Kit.over(Sand.CLIMB[i], p, 0.8) then
					l.t = 0
					Kit.play("step", 0.6, 0.35)
				end
			end
			if shard then
				stepShard(shard, os.clock(), dt)
			end
			for k, c in Sand.camps() do
				if k > camp and Kit.over(c, p, 0.5) then
					camp = k
					setRope()
					toast(`Camp {k}! A rope hangs from here to the foot of the mesa ✓`)
					sfx("sparkle")
				end
			end
		end,
		clear = function()
			table.clear(loose)
			shard, rope = nil, nil
		end,
	} :: Site)
end

-- ---- The mirage -------------------------------------------------------------------------------------------

-- An oasis that isn't there: a pool, a rim of green, three leaning palms, the shard floating over it.
local function miragePieces(): { any }
	local out: { any } = {}
	local HALF = math.pi / 2
	table.insert(out, { n = "MiragePool", s = "Cylinder", u = 0, y = 0.12, v = 0, w = 0.2, h = 38, d = 38, c = "#8fdcff", m = "Glass", rz = HALF, t = 0.35 })
	table.insert(out, { n = "MirageShine", s = "Cylinder", u = 2, y = 0.2, v = -2, w = 0.2, h = 25, d = 25, c = "#d9f6ff", m = "Neon", rz = HALF, t = 0.72 })
	for k = 0, 13 do
		local a = k * math.pi / 7
		table.insert(out, { n = "MirageReeds", s = "Egg", u = math.sin(a) * 19, y = 0.6, v = math.cos(a) * 19, w = 7, h = 2 + k % 3, d = 4, c = if k % 2 == 0 then "#7fc98f" else "#a6dba0", m = "SmoothPlastic", ry = a, t = 0.45 })
	end
	for k = 0, 2 do
		local a = 0.7 + k * 2.1
		local bu, bv = math.sin(a) * 17, math.cos(a) * 17
		for q = 0, 3 do
			table.insert(out, { n = "MiragePalm", s = "Cylinder", u = bu + math.sin(a) * q * q * 0.35, y = 1.8 + q * 3.4, v = bv + math.cos(a) * q * q * 0.35, w = 3.6, h = 1.2 - q * 0.12, d = 1.2 - q * 0.12, c = "#b99a78", m = "SmoothPlastic", rz = HALF, t = 0.4 })
		end
		for q = 0, 6 do
			local b = q * math.pi * 2 / 7
			local tu, tv = bu + math.sin(a) * 3.4, bv + math.cos(a) * 3.4
			table.insert(out, { n = "MirageFrond", s = "Egg", u = tu + math.sin(b) * 3, y = 13.6, v = tv + math.cos(b) * 3, w = 1.7, h = 0.5, d = 7, c = "#7fc98f", m = "SmoothPlastic", ry = b, rx = 0.35, t = 0.42 })
		end
	end
	return out
end

local mirage: any = nil -- { i, model, list, shard, k (how much of it shows), melt }
local mirageAt = 1
local mirageWait = 0
local mirageAsked = 0
local function stepMirage(dt: number, p: Vector3, root: BasePart)
	local want = loaded and not S.have.salt and Sand.midday(phaseNow()) and Sand.onPan(p.X, p.Z)
	mirageWait -= dt
	local m = mirage
	if not m then
		if want and mirageWait <= 0 then
			-- (The one you've most room to run up to, of those not too near.)
			local best, far = nil, -1
			for i, sp in Sand.MIRAGES do
				local d = (Vector2.new(sp.x, sp.z) - Vector2.new(p.X, p.Z)).Magnitude
				if i ~= mirageAt and d > far and d > Sand.MIRAGE_NEAR * 1.6 then
					best, far = i, d
				end
			end
			if best then
				mirageAt = best
				local sp = Sand.MIRAGES[best]
				local model = Instance.new("Model")
				model.Name = "Sandglass_mirage"
				model.Parent = workspace
				mirage = { i = best, at = sp, model = model, k = 0, list = Kit.parts(miragePieces(), CFrame.new(sp.x, sp.y, sp.z), model), shard = shardAt(model, "salt", Vector3.new(sp.x, sp.y + 8, sp.z), 3), melt = false }
			end
		end
		return
	end
	if not want then
		m.melt = true
	end
	local d = (Vector2.new(m.at.x, m.at.z) - Vector2.new(p.X, p.Z)).Magnitude
	local driving = player:GetAttribute("Driving") == true
	local car = player.Character and player.Character:FindFirstChild("Car")
	local pi = car and car:GetAttribute("PI")
	local v = root.AssemblyLinearVelocity
	local speed = Vector2.new(v.X, v.Z).Magnitude
	local need = Sand.mirageSpeed(if type(pi) == "number" then pi else nil)
	if not m.melt and not m.took then
		if driving and speed >= need * 0.98 and d < Sand.MIRAGE_HIT + speed * 0.06 then
			if os.clock() - mirageAsked > 1 then
				mirageAsked = os.clock()
				ask("salt")
			end
		elseif d < Sand.MIRAGE_NEAR and (not driving or speed < need * 0.9) and os.clock() - mirageAsked > 1.5 then
			m.melt = true
			toast(if driving then "It melted away! Drive through it as fast as your car goes 🏁" else "It melted away! Only a car at full speed can catch it 🏁")
			Kit.play("sparkle", 0.6, 0.3)
		end
	end
	m.k = math.clamp(m.k + (if m.melt then -dt / 0.9 elseif d < Sand.MIRAGE_SEEN then dt / 2 else -dt / 2), 0, 1)
	-- (Heat shimmer: it sways and breathes, more the nearer it is to going.)
	local t = os.clock()
	local haze = 0.06 + 0.05 * math.sin(t * 2.3) + 0.25 * (1 - m.k)
	for _, b in m.list do
		b.part.Transparency = 1 - (1 - b.t) * m.k * (1 - haze)
	end
	Kit.shift(m.list, CFrame.new(m.at.x, m.at.y, m.at.z) * CFrame.new(math.sin(t * 1.7) * 0.5, 0, math.cos(t * 1.3) * 0.5))
	stepShard(m.shard, t, dt)
	if not m.shard.gone then
		for _, b in m.shard.list do
			b.part.Transparency = 1 - (1 - b.t) * m.k
		end
	end
	if (m.melt and m.k <= 0) or (m.took and (m.shard.gone or 0) > 1.4) then
		m.model:Destroy()
		mirage = nil
		mirageWait = 2.5
	elseif m.took then
		m.melt = true
	end
end
local function clearMirage()
	if mirage then
		mirage.model:Destroy()
		mirage = nil
	end
end

-- ---- Rattlesnake Canyon's marks ---------------------------------------------------------------------------

do
	local marks: { any } = {}
	local pebbles: { any } = {}
	local shard: Held? = nil
	local wasNight: boolean? = nil
	local function show()
		local night = Sand.night(phaseNow()) and not S.have.slot
		wasNight = Sand.night(phaseNow())
		for k, g in marks do
			local lit = S.have.slot or k <= S.glyphs
			g.prompt.Enabled = night and not lit
			for _, b in g.list do
				local n = b.part.Name
				if n == "GlyphRim" then
					b.part.Material = if night or lit then Enum.Material.Neon else Enum.Material.Slate
					b.part.Color = Color3.fromHex(if lit then "#ffd36b" elseif night then "#8f6ee0" else "#5b4668")
				elseif n == "GlyphPicture" then
					local gui = b.part:FindFirstChildWhichIsA("SurfaceGui")
					if gui then
						gui.Brightness = if night or lit then 2 else 1
						gui.LightInfluence = if night or lit then 0 else 1
					end
				end
			end
			g.light.Enabled = night or lit
			g.light.Color = Color3.fromHex(if lit then "#ffd36b" else "#b79bff")
			g.light.Brightness = if lit then 2.6 else 1.5
		end
		for _, p in pebbles do
			p.Material = if night then Enum.Material.Neon else Enum.Material.Slate
			p.Color = Color3.fromHex(if night then "#b79bff" else "#8d7f94")
		end
	end
	table.insert(sites, {
		id = "slot",
		at = v3(Sand.GLYPHS[5]),
		near = 460,
		folder = nil,
		building = false,
		build = function(m)
			for k, g in Sand.GLYPHS do
				local list = Kit.parts(Sand.glyphPieces(k), Kit.frame(g), m)
				local a = Kit.anchor(m, "Mark", g.x, g.y - 1.5, g.z)
				local p = Kit.prompt(a, "Touch", `{g.name} Mark`, 11)
				p.Triggered:Connect(function()
					ask("glyph", k)
				end)
				local front = Kit.frame(g) * CFrame.new(0, 0, -2.5)
				local l = Kit.glow(Kit.anchor(m, "MarkLight", front.X, front.Y, front.Z), "#b79bff", 22, 1.5)
				table.insert(marks, { list = list, prompt = p, light = l })
			end
			for i, q in Sand.PEBBLES do
				local p = Instance.new("Part")
				p.Name = "SongPebble"
				p.Shape = Enum.PartType.Ball
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
				p.CastShadow = false
				p.Size = Vector3.one * (0.9 + (i % 3) * 0.25)
				p.CFrame = CFrame.new(q.x, q.y + 0.2, q.z)
				p.Parent = m
				table.insert(pebbles, p)
			end
			Kit.parts(Sand.slabPieces(), Kit.frame(Sand.SLAB), m)
			Kit.prompt(Kit.anchor(m, "Song", Sand.SLAB.x, Sand.SLAB.y + 4, Sand.SLAB.z), "Read", "The Canyon's Song", 11).Triggered:Connect(function()
				local card = popup()
				if card then
					card.song()
				end
			end)
		end,
		refresh = show,
		step = function(dt)
			if Sand.night(phaseNow()) ~= wasNight then
				show()
			end
			if shard then
				stepShard(shard, os.clock(), dt)
			end
		end,
		clear = function()
			table.clear(marks)
			table.clear(pebbles)
			shard = nil
		end,
	} :: Site)
	-- (The shard out of the last mark's stone.)
	function Client._songDone()
		for _, s in sites do
			if s.id == "slot" and s.folder then
				local g = Sand.GLYPHS[#Sand.GLYPHS]
				local c = Kit.frame(g) * CFrame.new(0, 0, -4)
				local h = shardAt(s.folder, "slot", c.Position, 1.2)
				shard = h
				task.delay(1.6, function()
					h.gone = 0
				end)
			end
		end
	end
end

-- ---- The sun dial and its beam -----------------------------------------------------------------------------

local dialSpot = v3(Sand.DIAL)
do
	local prompt: ProximityPrompt? = nil
	local stand: { Held } = {}
	local parent: Model? = nil
	table.insert(sites, {
		id = "dial",
		at = dialSpot,
		near = 520,
		folder = nil,
		building = false,
		build = function(m)
			parent = m
			local p = Kit.prompt(Kit.anchor(m, "Dial", dialSpot.X, dialSpot.Y + 3, dialSpot.Z), "Set the shards", "Sun Dial", 16)
			p.Triggered:Connect(function()
				if S.have.shards then
					ask("dial")
				else
					toast(`Five empty sockets round the dial, each the shape of a shard ☀️ {Sand.shardsHeld(S)} / 5`)
					sfx("error")
				end
			end)
			prompt = p
		end,
		refresh = function()
			if prompt then
				prompt.Enabled = not S.have.dial
				prompt.ActionText = if S.have.shards then "Set the shards" else "Look closer"
			end
			if S.have.dial and #stand == 0 and parent then
				for k, id in Sand.SHARDS do
					local a = (k - 3) * 0.55
					local c = CFrame.new(dialSpot) * CFrame.Angles(0, Sand.GATE.yaw + a, 0) * CFrame.new(0, 4.4, -9.5)
					table.insert(stand, shardAt(parent, id, c.Position, 1.3))
				end
			end
		end,
		step = function(dt)
			for k, h in stand do
				stepShard(h, os.clock() + k * 1.1, dt)
			end
		end,
		clear = function()
			table.clear(stand)
			prompt, parent = nil, nil
		end,
	} :: Site)
end

-- The beam from the dial's tip to the gate, once the shards are set and until you're out again.
local beam: Part? = nil
local function setBeam(on: boolean)
	if on == (beam ~= nil) then
		return
	end
	if not on then
		(beam :: Part):Destroy()
		beam = nil
		return
	end
	local B = Sand.BEAM_FROM
	local p = Kit.anchor(workspace, "SandglassBeam", B.x, B.y, B.z)
	local to = Kit.anchor(p, "BeamEnd", Sand.GATE.x, Sand.GATE.y + 16, Sand.GATE.z)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = p, to
	-- (Four, each wider and fainter: a soft edge with no picture to load.)
	for k = 1, 4 do
		local q = Instance.new("Beam")
		q.Attachment0, q.Attachment1 = a, b
		q.Width0, q.Width1 = ({ 1.2, 2.6, 4.6, 7 })[k], ({ 2.4, 6, 11, 17 })[k]
		q.FaceCamera = true
		q.Segments = 1
		q.LightEmission = 1
		q.LightInfluence = 0
		q.Color = ColorSequence.new(Color3.fromHex(if k == 1 then "#fff6dc" else "#ffe9b8"))
		q.Transparency = NumberSequence.new(({ 0.2, 0.8, 0.89, 0.94 })[k])
		q.Parent = p
	end
	Kit.glow(p, "#ffd48a", 36, 1)
	Kit.sparkle(p, "#ffe2a0", 10)
	beam = p
end

-- ---- The gate ------------------------------------------------------------------------------------------------

local gateUp = 0 -- how far out of the sand it stands (0..1)
do
	local list: { any } = {}
	local prompt: ProximityPrompt? = nil
	local dust: ParticleEmitter? = nil
	local drawn = -1
	table.insert(sites, {
		id = "gate",
		at = v3(Sand.GATE),
		near = 620,
		folder = nil,
		building = false,
		build = function(m)
			drawn = -1
			list = Kit.parts(Sand.gatePieces(), Kit.frame(Sand.GATE) * CFrame.new(0, -Sand.GATE_BURIED, 0), m, 80)
			local x, y, z = Sand.inFrame(Sand.GATE, 0, 4, 1.5)
			local a = Kit.anchor(m, "GateWay", x, y, z)
			local p = Kit.prompt(a, "Enter", Sand.NAME, 13)
			p.Enabled = false
			p.Triggered:Connect(function()
				if Kit.afoot() then
					ask("gate")
				end
			end)
			prompt = p
			-- Sand pouring off it while it rises.
			local dx, dy, dz = Sand.inFrame(Sand.GATE, 0, 1, 4)
			local d = Kit.anchor(m, "GateDust", dx, dy, dz)
			d.Size = Vector3.new(30, 2, 14)
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromHex(Sand.C.sand))
			e.Size = NumberSequence.new(6, 12)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.5), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(2, 3.5)
			e.Speed = NumberRange.new(3, 7)
			e.Rate = 26
			e.Enabled = false
			e.Parent = d
			dust = e
		end,
		step = function(dt)
			-- (Uncovered by a storm; for good once you've been in.)
			local blowing = Sand.storm(serverNow())
			local want = if S.have.gate or blowing > 0.25 then 1 else 0
			local before = gateUp
			gateUp += math.clamp(want - gateUp, -dt / 9, dt / 9)
			local moving = gateUp ~= before
			if dust then
				dust.Enabled = moving
			end
			if prompt then
				prompt.Enabled = gateUp > 0.95
				prompt.ActionText = if S.have.dial then "Enter" else "Sealed"
			end
			if gateUp ~= drawn then
				drawn = gateUp
				local e = gateUp * gateUp * (3 - 2 * gateUp)
				Kit.shift(list, Kit.frame(Sand.GATE) * CFrame.new(if moving then (math.random() - 0.5) * 0.08 else 0, -Sand.GATE_BURIED * (1 - e), 0))
			end
		end,
		refresh = function()
			drawn = -1
			for _, b in list do
				if b.tag == "socket" then
					b.part.Material = if S.have.dial then Enum.Material.Neon else Enum.Material.Slate
				elseif b.tag == "open" then
					b.part.Transparency = if S.have.dial then b.t else 1
				end
			end
		end,
		clear = function()
			list, prompt, dust = {}, nil, nil
			gateUp = 0
		end,
	} :: Site)
end

-- ---- The sandstorms --------------------------------------------------------------------------------------------

-- Sheets of sand on the wind: one big part round the camera, its particles all blown one way.
local windPart: Part? = nil
local windEmit: { ParticleEmitter } = {}
local function windRig()
	local p = Kit.anchor(workspace, "Sandstorm", 0, 0, 0)
	p.Size = Vector3.new(150, 46, 150)
	local function emitter(texture: string, size: NumberSequence, clear: number, rate: number, speed: number)
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.Color = ColorSequence.new(Color3.fromHex("#e2b87c"), Color3.fromHex("#c9955a"))
		e.LightInfluence = 0.8
		e.Size = size
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, clear), NumberSequenceKeypoint.new(0.75, clear), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(1.4, 2.4)
		e.Speed = NumberRange.new(speed * 0.8, speed * 1.2)
		e.EmissionDirection = Enum.NormalId.Right
		e.SpreadAngle = Vector2.new(6, 6)
		e.RotSpeed = NumberRange.new(-30, 30)
		e.Rotation = NumberRange.new(0, 360)
		e.Rate = 0
		e:SetAttribute("Full", rate)
		e.Parent = p
		table.insert(windEmit, e)
	end
	-- Rolling dust, and quick bright grains.
	emitter("rbxasset://textures/particles/smoke_main.dds", NumberSequence.new(16, 30), 0.72, 34, 55)
	emitter("rbxasset://textures/particles/sparkles_main.dds", NumberSequence.new(0.35, 0.2), 0.25, 150, 85)
	windPart = p
end
local function clearWind()
	if windPart then
		windPart:Destroy()
		windPart = nil
		table.clear(windEmit)
	end
end

local stormK = 0 -- how hard it's blowing where you are (0..1)
function Client.stormHere(): number
	return stormK
end
local toldStorm = false
local function stepStorm(dt: number, p: Vector3, away: boolean)
	local k = 0
	local blowing = 0
	if not away and Desert.near(p.X, p.Z, 0) then
		blowing = Sand.storm(serverNow())
		local u, v = Desert.frame(p.X, p.Z)
		k = blowing * Sand.stormAt(u, v)
		-- (Never thick in a race: a rally has to be driven.)
		if player:GetAttribute("Racing") == true or (require(script.Parent.RaceLock) :: any).active() == true then
			k = math.min(k, 0.12)
		end
	end
	stormK += (k - stormK) * (1 - math.exp(-dt / 0.8))
	if stormK < 0.004 and k == 0 then
		stormK = 0
	end
	DayNight.storm = stormK
	if stormK > 0.02 then
		if not windPart then
			windRig()
		end
		local cam = workspace.CurrentCamera
		local eye = cam and cam.CFrame.Position or p
		;(windPart :: Part).CFrame = CFrame.new(eye) * CFrame.Angles(0, 0.7 + math.sin(os.clock() * 0.2) * 0.25, 0) * CFrame.new(-45, 0, 0)
		local low = (require(script.Parent.Detail) :: any).low()
		for _, e in windEmit do
			e.Rate = (e:GetAttribute("Full") :: number) * stormK * (if low then 0.5 else 1)
		end
	else
		clearWind()
	end
	if blowing > 0 and not toldStorm then
		toldStorm = true
		if loaded and not finished() then
			toast(if S.have.dial and not S.have.gate then "Sandstorm! The dunes are blowing off the city's gate 🌪️" else "A sandstorm sweeps over the desert 🌪️")
		end
	elseif blowing <= 0 then
		toldStorm = false
	end
end

-- Your shards' glow in the storm: five motes streaming ahead of you toward the gate.
local motes: { BasePart } = {}
local function stepGuide(p: Vector3, away: boolean)
	local to = v3(Sand.GATE)
	local flat = Vector3.new(to.X - p.X, 0, to.Z - p.Z)
	local _, v = Desert.frame(p.X, p.Z)
	local on = not away and S.have.dial and not S.have.gate and v > Desert.DUNES_V - 200 and flat.Magnitude > 34 and Sand.storm(serverNow()) > 0
	if not on then
		if #motes > 0 then
			for _, m in motes do
				m:Destroy()
			end
			table.clear(motes)
		end
		return
	end
	if #motes == 0 then
		for _, id in Sand.SHARDS do
			local m = Kit.anchor(workspace, "GuideMote", p.X, p.Y, p.Z)
			m.Size = Vector3.one * 0.8
			m.Transparency = 0
			m.Material = Enum.Material.Neon
			m.Color = Color3.fromHex(Sand.SHARD[id].colour)
			Kit.glow(m, Sand.SHARD[id].colour, 14, 2)
			Kit.sparkle(m, Sand.SHARD[id].colour, 16)
			table.insert(motes, m)
		end
	end
	local dir = flat.Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local t = os.clock()
	for i, m in motes do
		local s = (t * 0.35 + i / #motes) % 1
		local at = p + dir * (6 + s * 26) + side * math.sin(t * 1.6 + i * 1.9) * (2.4 - s * 1.6)
		m.CFrame = CFrame.new(at + Vector3.new(0, 1.5 + math.sin(t * 2.1 + i) * 0.6, 0))
		m.Transparency = math.clamp((s - 0.8) * 5, 0, 1)
	end
end

-- ---- The counter --------------------------------------------------------------------------------------------------

-- A small pill in the top-centre stack while you're in the desert with the city still to find: how
-- many shards you have, then what you're waiting for. Tapping it opens Mae's map.
local pill: any = nil
local function pillWords(): (string, string)
	if S.have.gate then
		return "⏳", "City"
	elseif S.have.dial then
		local k, left = Sand.storm(serverNow())
		return "🌪️", if k > 0 then "NOW!" else string.format("%d:%02d", left // 60, math.floor(left % 60))
	elseif S.have.shards then
		return "☀️", if Sand.sunset(phaseNow()) then "NOW!" else "Sunset"
	end
	return "⏳", `{Sand.shardsHeld(S)} / 5`
end
Client._pillWords = pillWords
local function setPill(on: boolean)
	local RacewayHud = require(script.Parent.RacewayHud) :: any
	if not on then
		if pill then
			pill.holder:Destroy()
			pill = nil
			RacewayHud.layout()
		end
		return
	end
	local icon, words = pillWords()
	if not pill then
		local parent = Kit.hud()
		if not parent then
			return
		end
		local holder, face = Ui.pill({ Name = "SandPill", ZIndex = 38, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 136), Size = UDim2.fromOffset(150, 44), Parent = parent }, 22)
		local pic = Ui.emojiIcon({ Text = icon, TextSize = 26, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(34, 44), Parent = face })
		local count = Ui.text({ Name = "Count", Text = words, TextSize = 24, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -54, 1, 0), Stroke = 2, Parent = face })
		local tap = Instance.new("TextButton")
		tap.Name = "Tap"
		tap.Text = ""
		tap.BackgroundTransparency = 1
		tap.Size = UDim2.fromScale(1, 1)
		tap.ZIndex = face.ZIndex + 5
		tap.Parent = face
		Ui.onTap(tap, function()
			local card = popup()
			if card then
				card.map()
			end
		end)
		pill = { holder = holder, count = count, pic = pic, icon = icon }
		pcall(Motion.pop, holder)
		RacewayHud.layout()
	end
	if pill.icon ~= icon then
		pill.icon = icon
		pill.pic.Text = icon
	end
	-- (As wide as its words, so the picture and the time sit in the middle.)
	pill.holder.Size = UDim2.fromOffset(53 + 14 * #words, 44)
	Ui.setText(pill.count, words)
	Ui.setColor(pill.count, if words == "NOW!" then Color3.fromHex("#ffd23f") else Ui.WHITE)
end
Client._pill = setPill

-- ---- What the server says --------------------------------------------------------------------------------------------

local function gotShard(id: string)
	local n = Sand.shardsHeld(S)
	local d = Sand.SHARD[id]
	toast(if n >= 5 then `The {d.name}! All five: take them to the sun dial at sunset ☀️` else `The {d.name}! {d.icon} {n} / 5`)
	sfx("reward")
end

local function answer(action: string, a: any, result: string)
	read()
	if action == "safe" and result == "right" then
		Client._safeOpened()
		task.delay(1.6, gotShard, "safe")
	elseif action == "lever" then
		local d = deep
		local l = d and d.levers[a]
		if l then
			l.t = 0.7
		end
		if result == "stuck" then
			toast(if a == 1 then "It would flood the landing. The pump won't move" else "Not enough water. It won't move")
			sfx("error")
		else
			Kit.play("putt", 0.6, 0.4)
			if result == "mark" then
				toast("Right on the mark! The cage is lifting ⛏️")
				sfx("unlock")
			end
		end
	elseif (action == "mine" or action == "mesa") and result == "took" then
		gotShard(action)
	elseif action == "salt" then
		if result == "took" then
			if mirage then
				mirage.took = true
				mirage.shard.gone = 0
			end
			gotShard("salt")
		elseif result == "slow" and mirage then
			mirage.melt = true
			toast("Not quite fast enough! It slipped away 🏁")
		end
	elseif action == "glyph" then
		if result == "lit" then
			Kit.play("arcade-ding", 0.6 * 2 ^ ((a - 1) * 2 / 12), 0.45)
		elseif result == "took" then
			Client._songDone()
			sfx("sparkle")
			task.delay(1.6, gotShard, "slot")
		elseif result == "out" then
			toast("The marks go dark. The song goes in another order 🌙")
			sfx("error")
		end
	elseif action == "dial" then
		if result == "set" then
			toast("The dial wakes! Follow the beam over the Dune Sea in a sandstorm 🌪️")
			sfx("unlock")
		elseif result == "early" then
			toast("The dial waits for the setting sun ☀️ Come back at sunset")
			sfx("error")
		end
	elseif action == "gate" then
		if result == "in" then
			local City = require(script.Parent.SandglassCity) :: any
			City.enter(event)
		elseif result == "sealed" then
			toast("Five dark sockets over the door. Wake the sun dial first ☀️")
			sfx("error")
		elseif result == "shut" then
			toast("The sand has covered it again. Wait for the next storm 🌪️")
		end
	end
	refresh()
	refreshDeep()
end

function Client.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		event = remotes:WaitForChild("Sandglass", 60) :: RemoteEvent?
		local City = require(script.Parent.SandglassCity) :: any
		read()
		player:GetAttributeChangedSignal("Sandglass"):Connect(function()
			read()
			refresh()
			refreshDeep()
			City.changed(S)
		end)
		player:GetAttributeChangedSignal("SideQuests"):Connect(function()
			local before = step
			read()
			-- (Mae's tale just told: her map, once.)
			if before == 0 and step == 1 and loaded then
				task.delay(3.5, function()
					local card = popup()
					if card and step == 1 and player:GetAttribute("Driving") ~= true then
						card.map()
					end
				end)
			end
			refresh()
		end)
		if event then
			event.OnClientEvent:Connect(function(action: string, a: any, result: string)
				local ok, err = pcall(answer, action, a, result)
				if not ok then
					warn(`Sandglass: {err}`)
				end
				City.answer(action, a, result, S)
			end)
		end
		pcall(function()
			local PlaceSounds = require(script.Parent.PlaceSounds) :: any
			PlaceSounds.place("sandstorm", function(_p: Vector3): number
				return stormK
			end)
		end)

		local slow = 0
		local inside = false
		local RaceLock = require(script.Parent.RaceLock) :: any
		RunService.Heartbeat:Connect(function(dt: number)
			local _, root = Kit.body()
			local cam = workspace.CurrentCamera
			local p = if root then root.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			local under = Sand.inDeep(p.X, p.Y, p.Z) or City.here()
			slow -= dt
			if slow <= 0 then
				slow = 0.3
				if under ~= inside then
					inside = under
					player:SetAttribute("ExploringSandglass", under or nil)
					if under then
						-- (Whatever card was up out in the desert goes.)
						pcall(function()
							(require(script.Parent.Notices) :: any).dropCard()
						end)
					end
				end
				local d = Sand.inDeep(p.X, p.Y, p.Z)
				if d and DayNight.indoor ~= MINE_LIGHT then
					DayNight.setIndoor(MINE_LIGHT)
				elseif not d and DayNight.indoor == MINE_LIGHT then
					DayNight.setIndoor(nil)
				end
				-- Your own lantern down there.
				if d and root and not (lantern and lantern.Parent == root) then
					lantern = Kit.glow(root, "#ffd9a0", 30, 1.3)
				elseif not d and lantern then
					lantern:Destroy()
					lantern = nil
				end
				-- (Left some other way, a reset or a warp: the deep level's let go.)
				if deep and deep.ready and not d and not riding and not Kit.moving then
					deep.model:Destroy()
					deep = nil
				end
				for _, s in sites do
					local far = (s.at - p).Magnitude
					if not s.folder and far < s.near and not under then
						build(s)
					elseif s.folder and not s.building and (far > s.near + 140 or under) then
						unbuild(s)
					end
				end
				setBeam(S.have.dial == true and not finished() and not under and (dialSpot - p).Magnitude < 2600)
				local want = loaded and step >= 1 and not finished() and not under and player:GetAttribute("InDesert") == true and RaceLock.active() ~= true
				pcall(setPill, want)
			end
			stepStorm(dt, p, under)
			stepGuide(p, under)
			if root and not under then
				stepMirage(dt, p, root)
			else
				clearMirage()
			end
			if deep then
				stepDeep(dt, p)
			end
			for _, s in sites do
				if s.folder and not s.building and s.step then
					s.step(dt, p)
				end
			end
		end)
	end)
end

-- For the previews.
Client._sites = sites
Client._miragePieces = miragePieces

return Client
