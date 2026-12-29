--!strict
-- Coast to Coast on this player's screen (shared/CoastRace lays it out, server/CoastRace keeps the
-- clock and pays):
--   - the way in: a prompt at the start arch (F from a car, E on foot) and the Race menu's card
--     (Popups/CoastMenu); either puts the player and their car on the line from wherever they are;
--   - the line: the car held in its grid box, the other places filled as players come, the countdown;
--   - the race: computer drivers drawn here only, each where its worked-out drive has it, moving over
--     for each other and for the player; other players see-through (nobody bumps); the stages' weather
--     and time of day (client/CoastSky); the boost tank running down as it's used; how the tyres hold
--     the road under them; each turn called before it comes (client/PaceNotes), arrows along the road;
--     traffic kept off it;
--   - the pit stops: roll into the yellow box and the car stops itself; tap in the green;
--   - the end: the car filmed, every driver's place, the medal and exactly what it paid, then any
--     prizes (Popups/Coast).
-- LEAVE RACE ends it at any time, keeping what the stages have paid.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("CoastRace")) :: any
local RivalDriver = require(Shared:WaitForChild("RivalDriver"))
local CarFeel = require(Shared:WaitForChild("CarFeel")) :: any
local Trap = require(Shared:WaitForChild("DesertSpeed")) :: any
local Models = Shared:WaitForChild("Models")
local Paint = require(Models:WaitForChild("Paint")) :: any
local Wheels = require(Models:WaitForChild("Wheels")) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local RaceLock = require(script.Parent.RaceLock)
local CarDrive = require(script.Parent.CarDrive) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local WinScreen = require(script.Parent.WinScreen) :: any
local Kit = require(script.Parent.Popups.Kit) :: any
local LapRun = require(script.Parent.LapRun) :: any
local Trials = require(script.Parent.Trials) :: any
local PaceNotes = require(script.Parent.PaceNotes) :: any
local HeadTitles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadTitles")) :: any
local CoastSky = require(script.Parent.CoastSky) :: any
local CoastHud = require(script.Parent.CoastHud) :: any

local CoastRace = {}

local player = Players.LocalPlayer

local FLIP = CFrame.Angles(0, math.pi, 0) -- car models face +Z, CFrame.lookAt -Z
local GHOST = 0.65 -- how see-through other players are
local SEEN = 900 -- a computer driver's car is drawn within this of the player,
local FLOOR = 260 -- and stood on the real road (not only the way's height) within this
local ROLL_IN = 45 -- studs a second: slower than this in a pit's box and the car stops itself
local ARROW_GAP = 46 -- studs between the arrows on the road
local ARROWS = 9
local CALL = 430 -- a turn is called this far before it
local STUCK = 4 -- seconds hardly moving before BACK TO THE ROAD shows

local remote: RemoteEvent? = nil
local ctx: any = nil -- the HUD's (Popups/Coast hands it over)
local current: any = nil

function CoastRace.setCtx(c: any)
	ctx = c
end

local function toast(text: string)
	if ctx then
		ctx.toast(text)
	end
end

local function hrpOf(): (BasePart?, Humanoid?)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?, character and character:FindFirstChildOfClass("Humanoid")
end

local function hudRoot(): GuiObject?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root") :: GuiObject?
end

local function colorOf(c: any): Color3
	local ok, col = pcall(Paint.color, c)
	return if ok and typeof(col) == "Color3" then col else Color3.fromHex("#9e9e9e")
end

-- ---- Asking for a place on the line ------------------------------------------------------------------

local asked = -math.huge

function CoastRace.join()
	if current or not remote or os.clock() - asked < 1.5 then
		return
	end
	if RaceLock.active() then
		toast("🏁 Finish your race first")
		return
	end
	asked = os.clock()
	remote:FireServer("join")
end

function CoastRace.running(): boolean
	return current ~= nil
end

-- ---- The arrows on the road ------------------------------------------------------------------------

-- White arrows lying on the way ahead, in the stage's colour: which road at every crossroads.
local function newArrows(parent: Instance): any
	local list: { { parts: { BasePart }, at: number } } = {}
	for _ = 1, ARROWS do
		local a = { parts = {} :: { BasePart }, at = -1 }
		for _ = 1, 2 do
			local p = Instance.new("Part")
			p.Name = "CoastArrow"
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Material = Enum.Material.SmoothPlastic
			p.Size = Vector3.new(1, 0.08, 5.6)
			p.Transparency = 1
			p.Parent = parent
			table.insert(a.parts, p)
		end
		table.insert(list, a)
	end
	local self = {}
	function self.step(s: number, params: RaycastParams)
		local first = math.floor(s / ARROW_GAP) + 1
		for k = 0, ARROWS - 1 do
			local n = first + k
			local a = list[n % ARROWS + 1]
			local at = n * ARROW_GAP
			local shown = at > C.START + 30 and at < C.finish() - 10
			if a.at ~= at then
				a.at = at
				local x, y, z, dx, dz, climb = C.at(at)
				local hit = workspace:Raycast(Vector3.new(x, y + 8, z), Vector3.new(0, -16, 0), params)
				local stand = Vector3.new(x, (if hit then hit.Position.Y else y) + 0.16, z)
				local base = CFrame.lookAt(stand, stand + Vector3.new(dx, climb, dz))
				local color = Color3.fromHex(C.stages()[C.stageAt(at)].color):Lerp(Color3.new(1, 1, 1), 0.45)
				for i, p in a.parts do
					local side = if i == 1 then -1 else 1
					p.CFrame = base * CFrame.new(side * 1.5, 0, 0) * CFrame.Angles(0, side * math.rad(35), 0)
					p.Color = color
				end
			end
			-- (Coming in out of the distance, not popping up.)
			local t = if shown then math.clamp((at - s) / (ARROW_GAP * ARROWS) * 1.15 - 0.3, 0.1, 1) else 1
			for _, p in a.parts do
				if math.abs(p.Transparency - t) > 0.03 then
					p.Transparency = t
				end
			end
		end
	end
	return self
end

-- ---- The race ----------------------------------------------------------------------------------------

type Driver = {
	bot: any,
	run: any, -- its worked-out drive (shared/RivalDriver), once it's been worked out
	model: Model?,
	building: boolean?,
	rig: any,
	tag: BillboardGui?,
	color: Color3,
	s: number, -- studs along the way
	body: any,
	car: any, -- (shared/RivalDriver.space)
	y: number?,
	gone: boolean?, -- over the finish and away
}

local function begin(e: any)
	local root = hudRoot()
	if current or not root or not ctx then
		return
	end
	ctx.close()
	if not TownCamera.isWalking() then
		TownCamera.setWalking(true)
	end
	local touch = UserInputService.TouchEnabled
	local f = C.forecastOf(e.week)
	local slotS, slotR = C.slot(e.grid)
	local run: any = { goAt = e.goAt, grid = e.grid, pi = e.pi, s = slotS, right = slotR, passed = 0, tank = C.TANK, tyre = C.startTyre(f), pits = {}, humans = {}, coins = 0 }
	current = run
	Kit.lap = true
	local hud: any = nil
	local stopped = false
	local conns: { RBXScriptConnection } = {}

	local folder = Instance.new("Folder")
	folder.Name = "CoastRaceCars"
	folder.Parent = workspace
	local arrows = newArrows(folder)
	local notes = PaceNotes.new(C.calls(), {}, CALL)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local lookedFor = -math.huge
	-- (Everyone in the server, so a car's never stood on another's roof.)
	local function refilter()
		local list: { Instance } = { folder }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(list, p.Character)
			end
		end
		params.FilterDescendantsInstances = list
	end
	refilter()

	-- The car onto the road at `s`, `right` of the way, stopped and facing along it.
	local function put(s: number, right: number)
		local hrp, humanoid = hrpOf()
		if not hrp or not humanoid then
			return
		end
		local x, y, z, dx, dz = C.at(s, right)
		refilter()
		local hit = workspace:Raycast(Vector3.new(x, y + 12, z), Vector3.new(0, -30, 0), params)
		local at = Vector3.new(x, (if hit then hit.Position.Y else y) + humanoid.HipHeight + hrp.Size.Y / 2 + 0.5, z)
		CarDrive.place(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
		run.s, run.right = s, right
		run.wasX, run.wasZ = nil, nil
	end

	-- ---- The computer drivers ----
	local drivers: { [string]: Driver } = {}
	local function sameBot(a: any, b: any): boolean
		return a.grid == b.grid and a.model == b.model and a.secs == b.secs and a.name == b.name
	end
	local function setBots(bots: { any }, pi: number)
		local keep: { [string]: boolean } = {}
		for _, b in bots do
			keep[b.name] = true
			local d = drivers[b.name]
			if d and sameBot(d.bot, b) and run.pi == pi then
				continue
			end
			if d and d.bot.model ~= b.model and d.model then
				d.model:Destroy()
				d.model, d.rig, d.tag = nil, nil, nil
			end
			local s, r = C.slot(b.grid)
			drivers[b.name] = {
				bot = b,
				run = nil,
				model = d and d.model,
				rig = d and d.rig,
				tag = d and d.tag,
				color = colorOf(b.color),
				s = s,
				body = { pitch = 0, roll = 0 },
				car = { prog = s, speed = 0, line = r + C.LANE, drift = 0, hl = 10, hw = 3.8, half = C.HALF - 4, lane = r + C.LANE, side = 0, hold = 0 },
			}
		end
		for name, d in drivers do
			if not keep[name] then
				if d.model then
					d.model:Destroy()
				end
				drivers[name] = nil
			end
		end
		run.pi = pi
	end
	-- Their drives and their cars, a piece at a time while the line waits (each takes a few milliseconds).
	local function work()
		for _, d in drivers do
			if not d.run then
				d.run = C.drive(d.bot, run.pi)
				return
			end
		end
		for _, d in drivers do
			if not d.model and not d.building and math.abs(d.s - run.s) < SEEN then
				d.building = true
				local m, hl, hw = LapRun.car({ model = d.bot.model, color = d.bot.color })
				d.building = nil
				if m then
					m.Name = "CoastCar"
					LapRun.tag(m, d.bot.name)
					d.tag = m:FindFirstChild("RivalTag") :: BillboardGui?
					if d.tag then
						d.tag.Enabled = false
					end
					d.car.hl, d.car.hw = hl, hw
					d.model = m
					d.rig = nil
				end
				return
			end
		end
	end

	local function draw(d: Driver, dt: number, speed: number, pull: number)
		local m = d.model
		if not m then
			return
		end
		local near = math.abs(d.s - run.s)
		if near > SEEN or d.gone then
			if m.Parent then
				m.Parent = nil
			end
			return
		end
		local at = d.s - d.car.hold
		local x, y, z, dx, dz, climb = C.at(at, d.car.lane - C.LANE)
		local want = y
		if near < FLOOR then
			local hit = workspace:Raycast(Vector3.new(x, y + 5, z), Vector3.new(0, -12, 0), params)
			if hit then
				want = hit.Position.Y
			end
		end
		-- (Over a kerb or a seam in the road smoothly.)
		local old = d.y
		d.y = if old and math.abs(old - want) < 4 then old + climb * speed * dt + (want - old - climb * speed * dt) * (1 - math.exp(-14 * dt)) else want
		local stand = Vector3.new(x, d.y :: number, z)
		local across = math.clamp(d.car.side / math.max(speed, 20), -0.3, 0.3)
		local fwd = Vector3.new(dx - dz * across, climb, dz + dx * across)
		local flatCf = CFrame.lookAt(stand, stand + fwd) * FLIP
		RivalDriver.lean(d.body, math.atan2(fwd.Z, fwd.X), speed, pull, dt)
		local cf = CFrame.lookAt(stand, stand + fwd) * CFrame.Angles(d.body.pitch, 0, d.body.roll) * FLIP
		m:PivotTo(cf)
		if not m.Parent then
			m.Parent = folder
		end
		if not d.rig then
			m:PivotTo(flatCf)
			d.rig = Wheels.rig(m, d.bot.model, m:GetPivot())
			m:PivotTo(cf)
		end
		if d.rig then
			Wheels.follow(d.rig, m, flatCf, dt)
		end
	end

	-- ---- Other players: see-through while it runs ----
	local ghosted: { [BasePart]: boolean } = {}
	local function ghostAll()
		for _, p in Players:GetPlayers() do
			if p ~= player and p.Character then
				for _, d in p.Character:GetDescendants() do
					if d:IsA("BasePart") and not ghosted[d] then
						ghosted[d] = true
						d.LocalTransparencyModifier = GHOST
					end
				end
			end
		end
	end

	-- ---- Back to the road ----
	local backButton: any = nil
	local function showBack(on: boolean)
		if on == (backButton ~= nil) then
			return
		end
		if on then
			backButton = Ui.button({ Name = "CoastBack", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(250, 52), ZIndex = 41, Parent = root }, "blue", function()
				if remote then
					remote:FireServer("back")
				end
				showBack(false)
				run.slowAt = nil
			end, { text = "BACK TO THE ROAD", textSize = 20, stroke = 3, drop = 5 })
		else
			backButton:Destroy()
			backButton = nil
		end
	end

	-- ---- Ending ----
	local function clearRace()
		if run.cleared then
			return
		end
		run.cleared = true
		showBack(false)
		if hud then
			hud:destroy()
		end
		notes.stop()
		CarDrive.held = false
		CarDrive.noBoost = false
		CarDrive.raceGrip = nil
		RaceLock.set("coast", nil)
		Trials.clearRoads(nil, nil)
		for p in ghosted do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
		table.clear(ghosted)
	end
	local function stop()
		if stopped then
			return
		end
		stopped = true
		clearRace()
		CoastSky.stop()
		if run.staged then
			run.staged.unfilm()
			run.staged.gui:Destroy()
			run.staged = nil
		end
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		folder:Destroy()
		CarDrive.held = false
		if current == run then
			current = nil
			Kit.lap = false
		end
	end
	run.stop = stop

	RaceLock.set("coast", function()
		if remote then
			remote:FireServer("quit")
		end
	end)

	-- ---- The line ----
	put(slotS, slotR)
	CarDrive.held = true
	hud = CoastHud.new(root, f, touch, function()
		if run.pit and not run.pit.tapped then
			run.pit.tapped = true
			if remote then
				remote:FireServer("tap", workspace:GetServerTimeNow())
			end
		end
	end)
	run.hud = hud
	hud:line()
	CoastSky.start(f)
	CoastSky.step(C.START)
	local function setHumans(list: { any })
		local keep = {}
		for _, h in list do
			local s = C.slot(h.grid)
			keep[h.id] = run.humans[h.id] or { name = h.name, s = s, color = Color3.fromHex("#2a5bd7") }
		end
		run.humans = keep
	end
	setHumans(e.humans or {})
	setBots(e.bots or {}, e.pi)
	run.colour = Color3.fromHex("#2a5bd7")
	pcall(function()
		local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
		local st = store.useGame.getState()
		local name = CarDrive.engine().model
		for _, car in st.cars or {} do
			if car.model == name then
				run.colour = colorOf(car.color)
				if car.uid == st.raceCar then
					break
				end
			end
		end
	end)

	-- ---- What the server says ----
	function run.event(m: any)
		if stopped then
			return
		end
		if m.op == "field" then
			run.goAt = m.goAt
			setHumans(m.humans)
			setBots(m.bots, m.pi)
		elseif m.op == "cp" then
			run.passed = math.max(run.passed, m.i)
		elseif m.op == "stage" then
			run.coins += m.coins
			local st = C.stages()[m.i]
			toast(`🏁 {st.name} done   +🪙 {Ui.commas(m.coins)}`)
			Sfx.coin()
		elseif m.op == "at" then
			for _, r in m.list do
				local h = run.humans[r[1]]
				if h then
					h.s = r[2]
				end
			end
		elseif m.op == "in" then
			local h = run.humans[m.id]
			if h then
				h.ms = m.ms
			end
		elseif m.op == "pit" then
			run.pit = { k = m.k, at = m.at }
			run.rolled = nil
			CarDrive.held = true
			hud:pit(m.k, C.pitTyre(f, m.k))
		elseif m.op == "pitdone" then
			local pit = run.pit or { k = m.k }
			pit.till, pit.from, pit.start = m.till, run.tank, workspace:GetServerTimeNow()
			run.pit = pit
			run.pits[m.k] = true
			run.tyre = C.pitTyre(f, m.k)
			hud:judged(m.ok)
			if m.ok then
				Sfx.win()
			else
				Sfx.lose()
			end
		elseif m.op == "back" then
			run.passed = m.i
			local cp = C.checkpoints()[m.i]
			if cp then
				put(cp[6], 0)
			else
				put(slotS, slotR)
			end
			if run.pit then
				run.pit = nil
				hud:pitDone()
			end
			CarDrive.held = false
			run.rolled = nil
			if m.why ~= "again" then
				toast("↩️ Back on the road")
			end
		elseif m.op == "cancel" then
			local coins = m.coins or 0
			stop()
			local kept = if coins > 0 then `You keep 🪙 {Ui.commas(coins)}` else ""
			local why = if m.why == "car" then "🏁 Race over: you left your car. " elseif m.why == "quit" then "🏁 You left the race. " else "🏁 Race over: time's up. "
			toast(why .. kept)
		elseif m.op == "done" then
			run.finish(m)
		end
	end

	-- ---- Everyone in order ----
	local pace = C.length() / C.times(run.pi).gold
	local function field(t: number): ({ any }, number)
		local fin = C.finish()
		local all: { any } = {}
		for _, d in drivers do
			local secs = d.bot.secs
			table.insert(all, { name = d.bot.name, color = d.color, s = d.s, ms = if t > secs then secs * 1000 else nil, d = d })
		end
		for id, h in run.humans do
			if id ~= player.UserId then
				table.insert(all, { name = h.name, color = h.color, s = h.s, ms = h.ms })
			end
		end
		table.insert(all, { name = player.DisplayName, color = run.colour, s = run.s, ms = run.ms, me = true })
		table.sort(all, function(a, b)
			if a.ms or b.ms then
				return (a.ms or math.huge) < (b.ms or math.huge)
			end
			return a.s > b.s
		end)
		local me = 1
		local lead = all[1]
		for i, o in all do
			o.place = i
			if o.me then
				me = i
			end
			local gap = if o.ms then (o.ms - lead.ms) / 1000 elseif lead.ms then t - lead.ms / 1000 + (fin - o.s) / pace else (lead.s - o.s) / pace
			o.gap = if gap >= 99.95 then `+{C.short(gap)}` else string.format("+%.1f", math.max(gap, 0))
		end
		return all, me
	end

	-- ---- The finish ----
	function run.finish(m: any)
		run.ms = m.ms
		run.over = true
		local t = m.ms / 1000
		clearRace()
		local pg = player:FindFirstChild("PlayerGui")
		local scale = root:FindFirstChildOfClass("UIScale")
		local gui = Ui.new("ScreenGui", { Name = "CoastWin", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
		local screen = Ui.new("Frame", { Name = "WinRoot", Size = root.Size, BackgroundTransparency = 1, Parent = gui })
		Ui.new("UIScale", { Scale = if scale then scale.Scale else 1, Parent = screen })
		-- (Your titles would hang across the heading: aside till it closes.)
		local character = player.Character
		if character then
			character:SetAttribute(HeadTitles.ASIDE, true)
		end
		local unfilm = LapRun.film(root, folder)
		run.staged = {
			gui = gui,
			unfilm = function()
				unfilm()
				if character then
					character:SetAttribute(HeadTitles.ASIDE, nil)
				end
			end,
		}
		local all = field(t)
		local Coast = require(script.Parent.Popups.Coast) :: any
		Coast.finish({
			parent = screen,
			size = Vector2.new(root.Size.X.Offset, root.Size.Y.Offset),
			result = m,
			all = all,
			again = function()
				stop()
				asked = -math.huge
				CoastRace.join()
			end,
			close = stop,
		})
		if m.place == 1 or m.medal then
			Sfx.win()
		else
			Sfx.lose()
		end
	end

	-- ---- Every frame ----
	local cps = C.checkpoints()
	local flow = RivalDriver.clock()
	local lastCount, lastGhost, lastCard, lastRoads, lastWork = -1, -math.huge, -math.huge, -math.huge, 0
	local went = false
	local top = CarFeel.tune(run.pi).top * CarFeel.BOOST * Trap.MPH * 1.02

	local function watch(x: number, z: number, now: number)
		local ax, az = run.wasX, run.wasZ
		run.wasX, run.wasZ = x, z
		if not ax then
			return
		end
		while run.passed < #cps do
			local hit: number? = nil
			for i = run.passed + 1, math.min(run.passed + 2, #cps) do
				local cp = cps[i]
				local dx, dz = x - ax, z - az
				local l2 = dx * dx + dz * dz
				local k = if l2 < 1e-9 then 0 else math.clamp(((cp[1] - ax) * dx + (cp[3] - az) * dz) / l2, 0, 1)
				local d2 = (cp[1] - ax - dx * k) ^ 2 + (cp[3] - az - dz * k) ^ 2
				if d2 <= C.RADIUS ^ 2 then
					-- (The finish is a line to cross, not a ring to come near.)
					if i < #cps or (x - cp[1]) * cp[4] + (z - cp[3]) * cp[5] >= 0 then
						hit = i
						break
					end
				end
			end
			if not hit then
				return
			end
			run.passed = hit
			if remote then
				remote:FireServer("pass", hit, now)
			end
		end
	end

	local function step(dt: number)
		local now = workspace:GetServerTimeNow()
		if os.clock() - lastWork > 0.06 then
			lastWork = os.clock()
			work()
		end
		if os.clock() - lookedFor > 2 then
			lookedFor = os.clock()
			refilter()
		end
		local t = flow(now - run.goAt, dt)
		-- The computer drivers.
		local list: { any } = {}
		local moves: { any } = {}
		for _, d in drivers do
			local speed, pull = 0, 0
			local s0 = C.slot(d.bot.grid)
			if d.run and t > 0 then
				local prog, v, a = RivalDriver.at(d.run, t)
				d.s, speed, pull = s0 + prog, v, a
				d.gone = t > d.bot.secs + 1.2
			else
				d.s = s0
			end
			local c = d.car
			local line = C.lineOf(d.bot, d.s) + C.LANE
			c.prog, c.speed = d.s, speed
			c.drift = if t > 0 and dt > 0 then math.clamp((line - c.line) / dt, -40, 40) else 0
			c.line = line
			table.insert(moves, { d, speed, pull })
			if t > 0 and not d.gone and math.abs(d.s - run.s) < SEEN then
				-- (Off the road into a pit: straight to their line, no road's edge to keep to.)
				if line < -(C.HALF - 4) then
					c.lane, c.side, c.hold = line, c.drift, 0
				else
					table.insert(list, c)
				end
			else
				c.lane, c.side, c.hold = line, 0, 0
			end
		end
		if not run.over then
			-- Me.
			local hrp = hrpOf()
			local speed = CarDrive.speed()
			if hrp then
				local p = hrp.CFrame.Position
				if t > 0 then
					watch(p.X, p.Z, now)
				end
				local s, right, off = C.locate(p.X, p.Z, run.s, 200, 900)
				if off < C.OFF then
					run.s, run.right = s, right
				end
				if t > 0 then
					notes.step(p, run.s)
				end
			end
			if #list > 0 then
				RivalDriver.space(list, if t > 0 then { prog = run.s, lane = run.right + C.LANE, speed = speed, hl = 10, hw = 3.8 } else nil, math.min(dt, 0.1))
			end
			CoastSky.step(math.max(run.s, C.START))
			if t >= 0 then
				arrows.step(run.s, params)
			end
			if os.clock() - lastGhost > 0.5 then
				lastGhost = os.clock()
				ghostAll()
			end
			-- Traffic off the road for the next stretch.
			if os.clock() - lastRoads > 1.5 then
				lastRoads = os.clock()
				local from = Vector3.new(C.at(math.max(run.s - 250, 0)))
				local pts = {}
				for k = 0, 15 do
					local x, y, z = C.at(math.min(run.s - 150 + k * 110, C.finish()))
					table.insert(pts, { x, y, z })
				end
				Trials.clearRoads(from, pts)
			end
			if t < 0 then
				hud:tick(-t)
				local n = math.ceil(-t)
				if n ~= lastCount and n <= 3 then
					Sfx.countdown(false)
				end
				lastCount = n
			else
				if not went then
					went = true
					CarDrive.held = false
					Sfx.countdown(true)
					hud:race()
					hud:boost(1)
				end
				-- The road under the tyres, and the boost in the tank.
				CarDrive.raceGrip = C.grip(run.tyre, C.road(f, C.stageAt(run.s)))
				if CarDrive.engine().boost and speed > 5 and not CarDrive.held then
					run.tank = math.max(0, run.tank - speed * dt)
				end
				CarDrive.noBoost = run.tank <= 0
				hud:speed(speed * Trap.MPH, top)
				-- Into a pit: the car stops itself in the box, once.
				local pit = run.pit
				if pit then
					if pit.till then
						local k = math.clamp((now - pit.start) / math.max(pit.till - pit.start, 0.1), 0, 1)
						run.tank = math.max(run.tank, pit.from + (C.TANK - pit.from) * k)
						if now >= pit.till then
							run.pit = nil
							run.tank = C.TANK
							CarDrive.held = false
							hud:pitDone()
						end
					else
						hud:mark(now - pit.at)
					end
				elseif run.rolled then
					-- (Nothing heard about it: never left standing there.)
					if os.clock() - run.rolled > 2.5 then
						run.rolled = nil
						CarDrive.held = false
						run.skip = os.clock()
					end
				elseif hrp and speed < ROLL_IN and os.clock() - (run.skip or -math.huge) > 5 then
					local k = C.pitAt(hrp.CFrame.Position.X, hrp.CFrame.Position.Z, run.s)
					if k and not run.pits[k] then
						run.rolled = os.clock()
						CarDrive.held = true
					end
				end
				hud:boost(run.tank / C.TANK)
				-- Not getting anywhere: a way back.
				if speed > 6 or run.pit or run.rolled or t < 6 then
					run.slowAt = nil
					showBack(false)
				else
					run.slowAt = run.slowAt or os.clock()
					if os.clock() - run.slowAt > STUCK then
						showBack(true)
					end
				end
				if os.clock() - lastCard > 0.1 then
					lastCard = os.clock()
					local all, me = field(t)
					hud:order(all, me)
					hud:show(me, run.s, t)
					-- The name over the car to catch.
					local ahead = all[me - 1]
					for _, d in drivers do
						if d.tag then
							local on = ahead ~= nil and ahead.d == d and d.s - run.s < 420
							if d.tag.Enabled ~= on then
								d.tag.Enabled = on
							end
						end
					end
				end
			end
		elseif #list > 0 then
			RivalDriver.space(list, nil, math.min(dt, 0.1))
		end
		for _, mv in moves do
			draw(mv[1], dt, mv[2], mv[3])
		end
	end
	run.step = step
	table.insert(conns, RunService.Heartbeat:Connect(function(dt)
		if stopped then
			return
		end
		local ok, err = pcall(step, dt)
		if not ok and not run.warned then
			run.warned = true
			warn("Coast to Coast:", err)
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		local key = input.KeyCode
		if run.pit and (key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA) then
			hud.onTap()
		elseif not processed and key == Enum.KeyCode.R and backButton and remote then
			remote:FireServer("back")
		end
	end))
end

-- ---- What the server says ------------------------------------------------------------------------------

local WHY_NO = {
	car = "🏁 Can't put your car on the line right now",
	race = "🏁 Finish your race first",
	load = "🏁 Your save is still loading, try again in a moment",
}

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "line" then
		begin(e)
		if not current and remote then
			remote:FireServer("quit") -- (no screen to race on: not left standing on the line)
		end
	elseif e.op == "no" then
		toast((WHY_NO :: any)[e.why] or WHY_NO.car)
		Sfx.error()
	elseif e.op == "week" then
		(require(script.Parent.Popups.Coast) :: any).week(e)
	elseif current then
		current.event(e)
	end
end

-- ---- The arch's prompts -----------------------------------------------------------------------------------

local function prompts(folder: Instance): { ProximityPrompt }
	local out = {}
	local x, y, z = C.at(C.START - 6, -C.LANE)
	for _, o in { { key = Enum.KeyCode.F, reach = 34, car = true }, { key = Enum.KeyCode.E, reach = 16, car = false } } do
		local p = Instance.new("Part")
		p.Name = "CoastPrompt"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Transparency = 1
		p.Size = Vector3.one
		p.CFrame = CFrame.new(x, y + 4, z)
		p.Parent = folder
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Race"
		prompt.ObjectText = C.NAME
		prompt.KeyboardKeyCode = o.key
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = o.reach
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("InCar", o.car)
		prompt.Triggered:Connect(function()
			if ctx and not current then
				ctx.open("race", "coast")
			end
		end)
		prompt.Parent = p
		table.insert(out, prompt)
	end
	return out
end

function CoastRace.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		remote = remotes:WaitForChild("CoastRace", 60) :: RemoteEvent?
		if not remote then
			return
		end
		remote.OnClientEvent:Connect(onEvent)
		local folder = Instance.new("Folder")
		folder.Name = "CoastRace"
		folder.Parent = workspace
		local list = prompts(folder)
		while true do
			local driving = player:GetAttribute("Driving") == true
			for _, p in list do
				local on = p:GetAttribute("InCar") == driving and current == nil
				if p.Enabled ~= on then
					p.Enabled = on
				end
			end
			task.wait(0.25)
		end
	end)
end

-- (Previews.)
CoastRace._event = onEvent
CoastRace._remote = function(r: any)
	remote = r
end
CoastRace._current = function(): any
	return current
end

return CoastRace
