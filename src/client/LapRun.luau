--!strict
-- A lap race on this player's screen (shared/LapRace works out the race, server/LapRaces times
-- the player round the track; Kegan's pick, 2026-12-22): the player is put in their own car at
-- the back of the grid on the Hub Circuit or the Cartopia Raceway, five AI drivers ahead of them.
--   - The AI cars: drawn here only, each moved every frame to where its worked-out race has it
--     (LapRace.move), on the racing line as its driver takes it, moving over to get past a car
--     ahead or to leave the player room, leaning into it, nose down on the brakes, wheels
--     turning. Cars pass through each other in a race (client/Crashes, server/RaceGhost).
--   - Other players on the track are see-through ghosts to the racer, and nobody bumps them.
--   - The race card (top-centre stack, client/RacewayHud): the countdown, what 1st wins, the laps
--     and the grid spot; then the place, the lap, the clock and the gap to the named rival, whose
--     car has a red name tag. On a laptop, the standings down the left.
--   - The result card: the place, every driver's time, exactly what the race paid, and the next
--     race (the mode's own buttons, client/RaceMenu extrasFor).
--   - The track's moments round it (client/TrackMoments): start lights, grid crews, the starter,
--     the chequered flag, confetti for a top 3, corner marshals' yellow flags, the race order on
--     the big board, the FINAL LAP board; a top 3 sees the podium (client/Podium) before the card.
-- No EXIT mid-race: LEAVE RACE ends it (client/RaceLock).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LapRace = require(Shared:WaitForChild("LapRace")) :: any
local LapCount = require(Shared:WaitForChild("LapCount")) :: any
local RivalDriver = require(Shared:WaitForChild("RivalDriver"))
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any
local Wheels = require(Models:WaitForChild("Wheels")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local RaceLock = require(script.Parent.RaceLock)
local RacewayHud = require(script.Parent.RacewayHud) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Mastery = require(script.Parent.Mastery) :: any
local Kit = require(script.Parent.Popups.Kit) :: any
local TrackMoments = require(script.Parent.TrackMoments) :: any
local WinScreen = require(script.Parent.WinScreen) :: any
local Juice = require(script.Parent.Juice)
local Podium = require(script.Parent.Podium) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local store = require(Shared:WaitForChild("Game").store) :: any

local LapRun = {}

local player = Players.LocalPlayer

local CAR_SCALE = 0.8 -- the size cars are driven at (server/Drive.SCALE)
local FLIP = CFrame.Angles(0, math.pi, 0) -- car models face +Z, CFrame.lookAt -Z
local GHOST = 0.65 -- how see-through other players are to the racer

local GOLD = Color3.fromHex("#ffd23f")
local RED = Color3.fromHex("#ff5c6c")
local GREEN = Color3.fromHex("#7dff9a")
local SOFT = Color3.fromHex("#c6d7ee")
local ME_ROW = Color3.fromHex("#ff8a00")

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function money(n: number): string
	return `🪙 {Ui.commas(n)}`
end

-- ── The AI cars ─────────────────────────────────────────────────────────────────────────────

-- (shared/LapRace's Racer: plan, prog, lane, way, speed, pull, hold, hl, hw; and what's drawn.)
type Ai = {
	car: any, -- the field's entry: slot, name, model, color, rival?
	plan: any,
	model: Model?,
	rig: any,
	hl: number,
	hw: number,
	lane: number, -- studs right of the middle
	way: number, -- turned across the track
	prog: number, -- studs on from the line (negative: still behind it, on the grid)
	hold: number, -- studs dropped back behind a car in the way
	speed: number,
	pull: number, -- studs a second each second, braking negative
	pivot: CFrame?,
	heading: number?, -- the last frame's
	pitch: number,
	roll: number,
}

local function carModel(car: any): (Model?, number, number)
	local ok, m = pcall(Builder.build, car.model)
	if not ok or not m then
		return nil, 6, 3
	end
	local model = m :: Model
	pcall(Paint.apply, model, Paint.jobOf({ color = car.color }))
	if math.abs(model:GetScale() - CAR_SCALE) > 1e-3 then
		model:ScaleTo(CAR_SCALE)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	local size = model:GetExtentsSize()
	return model, size.Z / 2 * 0.92, size.X / 2 * 0.92
end

-- The rival's red name tag over their car.
local function tag(model: Model, name: string)
	local at = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not at then
		return
	end
	local b = Instance.new("BillboardGui")
	b.Name = "RivalTag"
	b.Adornee = at
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.MaxDistance = 420
	b.Size = UDim2.fromOffset(190, 34)
	b.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	b.Parent = model
	local pill = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Color3.fromHex("#e53935"), Parent = b }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.WHITE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
	})
	Ui.text({ Name = "Name", Text = string.upper(name), TextSize = 18, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Stroke = 1.5, Parent = pill })
end

LapRun.car = carModel
LapRun.tag = tag

-- ── The race ────────────────────────────────────────────────────────────────────────────────

local current: any = nil

-- An AI car's pivot s studs on, `lane` studs right of the middle, turned `across` into a lane
-- change: flat on the Hub Circuit and the Raceway, riding the ramps, jumps and loops of a
-- player's track (its pose). pitch and roll: the body's lean, nose up and to the left.
local function poseAt(track: any, s: number, lane: number, across: number, pitch: number?, roll: number?): CFrame
	local lean = CFrame.Angles(pitch or 0, 0, roll or 0)
	if track.pose then
		local feet, fwd, up = track.pose(s, lane)
		local side = fwd:Cross(up)
		local f = (fwd + side * across).Unit
		return CFrame.lookAt(feet, feet + f, up) * lean * FLIP
	end
	local x, z, dx, dz = track.at(s)
	local at = Vector3.new(x - dz * lane, track.y, z + dx * lane)
	local fx, fz = dx - dz * across, dz + dx * across
	return CFrame.lookAt(at, at + Vector3.new(fx, 0, fz)) * lean * FLIP
end

-- The town's screen and the driving buttons step aside, the car is held where it stopped, and the
-- camera cuts to a slow turn round its front corner, on whichever side has the more open view.
-- gui: the HUD's Root; ignore: what the camera may look through. (Coast to Coast's finish too.)
function LapRun.film(gui: any, ignore: Instance): () -> ()
	local pg = player:FindFirstChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	for _, name in { "Cartopia", "GetIn" } do
		local g = pg and pg:FindFirstChild(name)
		if g and g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	CarDrive.held = true
	-- (The race is over, but E and EXIT stay off until this closes.)
	RaceLock.set("lapwin", function() end, true)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { player.Character :: any, ignore }
	local side: number? = nil
	local clock = 0
	local far = 18
	local film = RunService.Heartbeat:Connect(function(dt)
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = workspace.CurrentCamera
		if not (hrp and cam) then
			return
		end
		clock += if Motion.reduced() then 0 else dt
		local settle = if Motion.reduced() then 1 else WinScreen.quint(math.min(1, clock / 3.2))
		local angle = math.rad(58 - 22 * settle + 5 * (1 - math.cos(math.max(0, clock - 3.2) * 0.35)))
		local at = hrp.CFrame.Position
		local look = hrp.CFrame.LookVector
		local ahead = Vector3.new(look.X, 0, look.Z).Unit
		local right = Vector3.new(-ahead.Z, 0, ahead.X)
		local function spot(s: number): Vector3
			return ahead * math.cos(angle) * 18 + right * (s * math.sin(angle) * 18) + Vector3.new(0, 3, 0)
		end
		local from = at + Vector3.new(0, 2, 0)
		local function open(s: number): number
			local hit = workspace:Raycast(from, spot(s), params)
			return if hit then (hit.Position - from).Magnitude - 1 else 18
		end
		if not side then
			side = if open(1) >= open(-1) then 1 else -1
		end
		-- (In front of a wall at once, back out gently.)
		local room = math.max(9, open(side :: number))
		far = if room < far then room else far + (room - far) * (1 - math.exp(-2 * dt))
		local vp = cam.ViewportSize
		local place = WinScreen.layout(Vector2.new(gui.Size.X.Offset, gui.Size.Y.Offset))
		CarDrive.showCam = WinScreen.frame(from + spot(side :: number) * (far / 18), at - Vector3.new(0, 1.2, 0), cam.FieldOfView, vp.X / math.max(1, vp.Y), place.carX, place.carY)
		CarDrive.showBlend = 1
	end)
	return function()
		film:Disconnect()
		CarDrive.showCam, CarDrive.showBlend = nil, 0
		RaceLock.set("lapwin", nil)
		for _, g in hidden do
			g.Enabled = true
		end
	end
end

-- Starts the race screen for a lap race Remote.race("start") answered (res.lap: the field, the
-- track, the laps, GO's server time). onExit: back to the race menu. extras: the mode's title,
-- heading, rival's words and result buttons (client/RaceMenu extrasFor).
function LapRun.run(ctx: any, res: any, car: any, onExit: () -> (), extras: any?)
	if current then
		current.stop()
	end
	local ex = extras or {}
	local spec = res.lap
	-- A player's track (Modes/Track): registered from the spec, its stage drawn with its loops,
	-- jumps and boost pads working (client/TrackLab), the maker's ghost lapping it.
	local stageHandle: any = nil
	if spec.custom then
		LapRace.custom(spec.track, spec.custom)
		local okS, h = pcall(function()
			return (require(script.Parent.TrackLab) :: any).raceStage(spec.custom)
		end)
		stageHandle = if okS then h else nil
	end
	local track = LapRace.track(spec.track)
	local plans = LapRace.plans(spec)
	local goAt: number = spec.goAt or (workspace:GetServerTimeNow() + LapRace.COUNT)
	local laps: number = spec.laps
	local per = #track.checkpoints(1)
	local myBack = LapRace.back(track, spec.me)
	local rivalName = (res.rival and res.rival.name) or spec.field[1].name
	local prize = spec.prize or (res.rival and res.rival.prize)
	local touch = UserInputService.TouchEnabled
	local conns: { RBXScriptConnection } = {}
	local run: any = { passed = 0, over = false, place = LapRace.FIELD, myProg = nil }
	current = run
	Kit.lap = true

	-- The AI cars on their grid slots.
	local folder = Instance.new("Folder")
	folder.Name = "LapRaceCars"
	folder.Parent = workspace
	local ais: { Ai } = {}
	for i, c in spec.field do
		local plan = plans[i]
		local model, hl, hw = carModel(c)
		local a: Ai = LapRace.racer(track, plan, hl, hw)
		a.car, a.model, a.pitch, a.roll = c, model, 0, 0
		if model then
			model:PivotTo(poseAt(track, a.prog, a.lane, 0))
			model.Name = `Racer{c.slot}`
			a.rig = Wheels.rig(model, c.model, model:GetPivot())
			if c.rival then
				tag(model, c.name)
			end
			model.Parent = folder
		end
		table.insert(ais, a)
	end

	-- The player's car's own half length and width, so the others leave it room.
	local myHalf, myWide = 11, 4
	if ais[1] then
		myHalf, myWide = ais[1].hl, ais[1].hw
	end

	-- ── The maker's ghost on a player's track: their best clean lap, see-through, lap after lap ──
	local makerGhost: any = nil
	if spec.custom and spec.custom.g then
		local TrackKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackKit")) :: any
		local g = TrackKit.ghostRead(spec.custom.g, 0.3)
		local ghostCar = (car and car.model) or spec.field[1].model
		local model = if g then carModel({ model = ghostCar, color = "#9fd8ff" }) else nil
		if g and model then
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Transparency = math.max(d.Transparency, 0.6)
					d.CastShadow = false
				end
			end
			model.Name = "MakerGhost"
			model.Parent = folder
			local ox, oy, oz = TrackKit.stage(spec.custom.stage)
			makerGhost = { g = g, model = model, car = ghostCar, o = Vector3.new(ox, oy, oz), lap = g.ms / 1000 }
			model:PivotTo(CFrame.new(makerGhost.o + Vector3.new(g.points[1][1], g.points[1][2] - 50, g.points[1][3])))
		end
	end
	local function stepGhost(t: number, dt: number)
		local mg = makerGhost
		if not mg then
			return
		end
		-- (It sets off from the line a moment after GO, about when the grid gets there.)
		local into = t - 1
		if into < 0 then
			return
		end
		local TrackKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackKit")) :: any
		local p, d = TrackKit.ghostAt(mg.g, into % mg.lap)
		local at = mg.o + Vector3.new(p[1], p[2] + 0.5, p[3])
		local dir = Vector3.new(d[1], d[2], d[3])
		if math.abs(dir.Y) > 0.95 then
			dir = Vector3.new(d[1], 0.95 * math.sign(d[2]), d[3]).Unit
		end
		local stand = CFrame.lookAt(at, at + dir) * FLIP
		mg.model:PivotTo(stand)
		Wheels.roll(mg.model, mg.car, stand, dt)
	end

	-- ── The track's moments: lights, grid crews, flags, confetti (never in the race's way) ──
	local moments: any = nil
	do
		local grid = {}
		local function slotAt(back: number, side: number, color: Color3)
			local x, z, dx, dz = track.at(-back)
			table.insert(grid, { at = Vector3.new(x - dz * side, track.y, z + dx * side), look = Vector3.new(dx, 0, dz), lane = side, color = color })
		end
		for i, c in spec.field do
			local okc, col = pcall(Paint.color, c.color)
			slotAt(plans[i].back, LapRace.side(track, c.slot), if okc and typeof(col) == "Color3" then col else Color3.fromHex("#9e9e9e"))
		end
		local okm, mine = pcall(Paint.color, car and car.color or "blue")
		local myColour = if okm and typeof(mine) == "Color3" then mine else Color3.fromHex("#2a5bd7")
		run.colour = myColour
		slotAt(myBack, LapRace.side(track, spec.me), myColour)
		-- (A player's track has none of the Hub Circuit's or the Raceway's crews and boards.)
		local ok, m = true, nil
		if not track.custom then
			ok, m = pcall(TrackMoments.start, track, grid, myColour, laps)
		end
		if ok then
			moments = m
		else
			warn("TrackMoments:", m)
		end
	end

	-- ── Other players: ghosts while the race runs ──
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

	-- ── The race card ──
	local card: Frame? = nil
	local face: any = nil
	local labels: { [string]: TextLabel } = {}
	local standings: Frame? = nil
	local rows: { { pos: TextLabel, name: TextLabel, gap: TextLabel, bg: Frame } } = {}
	local phase = ""

	local function clearCard()
		if card then
			card:Destroy()
			card = nil
			table.clear(labels)
		end
	end
	local function newCard(h: number)
		clearCard()
		local parent = root()
		if not parent then
			return
		end
		local shadow, f = Ui.shadowed({
			Name = "LapRaceCard",
			ZIndex = 40,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 136),
			Size = UDim2.fromOffset(340, h),
			Parent = parent,
		}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
		Ui.gradient("#24345c", "#14213d").Parent = f
		card, face = shadow, f
		Motion.pop(shadow)
		RacewayHud.layout()
	end
	local function label(name: string, props: { [string]: any }): TextLabel
		props.Name = name
		props.Parent = face
		local l = Ui.text(props)
		labels[name] = l
		return l
	end

	-- Before GO: the countdown, the prize for 1st, the laps and where you start.
	local function showStart()
		phase = "start"
		newCard(118)
		if not face then
			return
		end
		label("Track", { Text = string.upper(track.name), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -120, 0, 20), TextColor3 = SOFT, TextTruncate = Enum.TextTruncate.AtEnd })
		label("Laps", { Text = `{laps} {if laps == 1 then "LAP" else "LAPS"}`, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(100, 20), TextColor3 = SOFT })
		label("Count", { Text = "", TextSize = 44, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 46), Stroke = 2.5, Shadow = 2 })
		local line = if prize and prize > 0 then `🏆 1ST WINS {money(prize)}   START {string.upper(LapRace.ordinal(spec.me))}` else `START {string.upper(LapRace.ordinal(spec.me))}`
		label("Do", { Text = line, Body = true, Weight = "heavy", TextSize = 16, Position = UDim2.fromOffset(10, 86), Size = UDim2.new(1, -20, 0, 20), TextColor3 = GOLD })
	end

	-- After GO: the place, the lap, the clock, the gap to the rival.
	local function showRace()
		phase = "race"
		newCard(104)
		if not face then
			return
		end
		label("Place", { Text = "6TH", TextSize = 38, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(100, 42), Stroke = 2.5, Shadow = 2 })
		label("Of", { Text = `/{LapRace.FIELD}`, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(98, 26), Size = UDim2.fromOffset(40, 22), TextColor3 = SOFT })
		label("Lap", { Text = `LAP 1/{laps}`, TextSize = 20, Position = UDim2.new(0.5, -50, 0, 18), Size = UDim2.fromOffset(100, 24), TextColor3 = GOLD, Stroke = 1.5 })
		label("Clock", { Text = "0.00", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 16), Size = UDim2.fromOffset(110, 28), Stroke = 2 })
		label("Gap", { Text = "", Body = true, Weight = "heavy", TextSize = 16, Position = UDim2.fromOffset(10, 62), Size = UDim2.new(1, -20, 0, 22), TextColor3 = SOFT, TextTruncate = Enum.TextTruncate.AtEnd })
		-- The standings down the left, on a laptop (a phone's race screen stays clear).
		if not touch then
			local parent = root()
			if parent then
				local sh, f = Ui.shadowed({
					Name = "LapStandings",
					ZIndex = 40,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 14, 0.5, 0),
					Size = UDim2.fromOffset(230, 16 + LapRace.FIELD * 30),
					Parent = parent,
				}, { radius = 14, stroke = 2, drop = 3, dark = 0.3, color = Ui.WHITE })
				Ui.gradient("#24345c", "#14213d").Parent = f
				f.BackgroundTransparency = 0.08
				for i = 1, LapRace.FIELD do
					local bg = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(8, 8 + (i - 1) * 30), Size = UDim2.new(1, -16, 0, 28), BackgroundColor3 = ME_ROW, BackgroundTransparency = 1, Parent = f }, { Ui.corner(8) })
					local pos = Ui.text({ Name = "Pos", Text = tostring(i), TextSize = 18, Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(24, 28), Parent = bg })
					local nm = Ui.text({ Name = "Driver", Text = "", Body = true, Weight = "heavy", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -100, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = bg })
					local gp = Ui.text({ Name = "Gap", Text = "", Body = true, Weight = "heavy", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.fromOffset(64, 28), TextColor3 = SOFT, Parent = bg })
					rows[i] = { pos = pos, name = nm, gap = gp, bg = bg }
				end
				standings = sh
				Motion.pop(sh)
			end
		end
	end

	local function clearStandings()
		if standings then
			standings:Destroy()
			standings = nil
			table.clear(rows)
		end
	end

	-- ── Ending ──
	local stopped = false
	local function stop()
		if stopped then
			return
		end
		stopped = true
		Juice.releaseMoney()
		if current == run then
			current = nil
			Kit.lap = false
		end
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		CarDrive.held = false
		if run.staged then
			run.staged.unfilm()
			run.staged.gui:Destroy()
			run.staged = nil
		end
		if run.podium then
			local skip = run.podium
			run.podium = nil
			pcall(skip)
		end
		RaceLock.set("lap", nil)
		for p in ghosted do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
		table.clear(ghosted)
		folder:Destroy()
		if moments then
			pcall(moments.stop)
		end
		if stageHandle then
			pcall(stageHandle.stop)
			stageHandle = nil
		end
		clearCard()
		clearStandings()
		RacewayHud.layout()
	end
	run.stop = stop

	local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
	local ev = remotes and remotes:FindFirstChild("LapRace") :: RemoteEvent?

	local function leave()
		if ev then
			ev:FireServer("leave")
		end
		stop()
		ctx.toast("Race left: no prize this time")
		LapRun.homeIfNew()
	end
	-- No EXIT mid-race: LEAVE RACE ends it (client/GetIn).
	RaceLock.set("lap", leave)
	-- (The prize's coins wait for the win screen: flying in at the top left, they gave it away.)
	Juice.holdMoney()
	CarDrive.held = true

	-- ── The win screen (client/WinScreen) ──
	local function result(r: any)
		run.over = true
		local won = r.won == true
		local hud: any = ctx.gui
		local hudScale = hud:FindFirstChildOfClass("UIScale")
		local pg = player:FindFirstChild("PlayerGui")
		local gui = Ui.new("ScreenGui", { Name = "LapWin", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
		local screen = Ui.new("Frame", { Name = "WinRoot", Size = hud.Size, BackgroundTransparency = 1, Parent = gui })
		Ui.new("UIScale", { Scale = if hudScale then hudScale.Scale else 1, Parent = screen })
		run.staged = { gui = gui, unfilm = LapRun.film(ctx.gui, folder) }
		local place: number = r.place or LapRace.FIELD
		local winner = r.places and r.places[1]
		local s = WinScreen.open({
			parent = screen,
			size = Vector2.new(hud.Size.X.Offset, hud.Size.Y.Offset),
			name = "LapResult",
			won = won,
			heading = (ex.heading and ex.heading(r)) or (if won then "1ST PLACE!" else `{string.upper(LapRace.ordinal(place))} PLACE`),
			sub = if won then `You beat {rivalName} and the field` elseif winner then `{winner.name} won it` else nil,
			stars = if won and type(r.stars) == "number" then r.stars else nil,
		})
		-- Every driver over the line, in order, with their time.
		local rows = {}
		for i, row in r.places or {} do
			table.insert(rows, { place = tostring(i), name = if row.me then "You" else row.name, time = LapRace.clock(row.time), me = row.me, rival = row.rival, color = row.color })
		end
		if #rows > 0 then
			s:places(rows)
		end
		local quote = ex.quote and ex.quote(r)
		if quote then
			s:quote(quote)
		end
		-- Exactly what the race paid.
		s:loot({
			{ pic = "coin", value = r.coins or 0 },
			{ pic = "bucks", value = r.bucks or 0 },
			{ pic = "trophy", icon = "🏆", value = r.trophies or 0 },
			{ pic = "xp", icon = "⭐", value = r.xp or 0, words = " XP" },
		})
		if r.mastery then
			s:custom("Mastery", function(f, y)
				return Mastery.prize(f, r.mastery, y)
			end)
		end
		local rival = res.rival
		-- (What would have helped most: the boost, if they hardly held it.)
		local driven = run.driven or 0
		if not won and driven > 10 and (run.boosted or 0) < driven * 0.15 then
			s:hint(if touch then "Hold BOOST on the straights to go faster." else "Hold SHIFT on the straights to go faster.")
		elseif not won and rival and type(rival.pi) == "number" and rival.pi > spec.myPi then
			s:hint(`Your PI {spec.myPi} < their PI {rival.pi}. Upgrade your car in the Garage.`)
		end
		local buttons = {}
		for _, b in (ex.buttons and ex.buttons(r)) or { { text = "Back" } } do
			table.insert(buttons, {
				text = b.text,
				kind = b.kind,
				go = function()
					stop()
					if b.go then
						b.go()
					else
						onExit()
					end
				end,
			})
		end
		s:buttons(buttons)
		s:play()
		if won then
			Sfx.win()
		else
			Sfx.lose()
		end
	end

	local function failed(why: string)
		stop()
		if why == "Race left" then
			return
		end
		Sfx.lose()
		local overlay = Kit.overlay(ctx, false)
		local shadow, f = Ui.shadowed({ Name = "LapResult", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(380, 210), ZIndex = 2, Parent = overlay }, {
			radius = 22,
			stroke = 4,
			drop = 0,
			dark = 0.25,
			color = Kit.PANEL,
			strokeColor = Color3.fromHex("#90a4c3"),
			class = "TextButton",
		})
		f.Selectable = false
		Kit.popIn(shadow)
		Ui.text({ Name = "Title", Text = "NO RESULT", TextSize = 34, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 40), TextColor3 = Ui.INK, Parent = f })
		Ui.text({ Name = "Why", Text = `{why}. No fuel or prize this time.`, Body = true, Weight = "heavy", TextSize = 17, Position = UDim2.fromOffset(20, 72), Size = UDim2.new(1, -40, 0, 48), TextWrapped = true, TextColor3 = Ui.MUTED, Parent = f })
		Kit.buttons(f, 136, {
			{ text = "Back", go = function()
				Kit.dismiss(overlay)
				onExit()
			end },
		})
	end

	local function setPassed(n: number)
		local before = run.passed
		run.passed = math.max(before, n)
		-- The last lap starting.
		if laps > 1 and before < per * (laps - 1) and n >= per * (laps - 1) then
			ctx.toast("🏁 Final lap!")
		end
	end

	-- The checkpoints as this car drives over them, frame by frame, each reported to the server: it
	-- may see the car late (server/LapPasses). Counted as shared/LapCount does.
	local points = track.checkpoints(laps)
	local wasX: number?, wasZ: number? = nil, nil
	local function watch(x: number, z: number, now: number)
		local ax, az = wasX, wasZ
		wasX, wasZ = x, z
		if not ax or not az or now < goAt then
			return
		end
		while run.passed < #points do
			local i = run.passed + 1
			local c = points[i]
			local hit = LapCount.crossed(ax, az, x, z, c, track.reach or LapCount.REACH)
			if not hit and i % per ~= 0 then
				hit = LapCount.near(ax, az, x, z, c, track.radius)
			end
			if not hit then
				return
			end
			setPassed(i)
			if ev then
				ev:FireServer("pass", i, now)
			end
		end
	end

	local function onEvent(e: any)
		if type(e) ~= "table" or stopped then
			return
		end
		if e.op == "cp" and type(e.n) == "number" then
			setPassed(e.n)
		elseif e.op == "back" and typeof(e.cf) == "CFrame" then
			-- Cut the track or wedged off it: back at the last checkpoint passed (the server waits for the car there).
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if hrp and humanoid then
				run.passed = if type(e.n) == "number" then e.n else run.passed
				wasX, wasZ = nil, nil
				CarDrive.place(e.cf + Vector3.new(0, humanoid.HipHeight + hrp.Size.Y / 2 + 0.6, 0))
				ctx.toast(if e.why == "stuck" then "↩️ You got stuck! Back on the track" else "↩️ You missed a corner! Back to where you left the track")
			end
		elseif e.op == "done" and type(e.result) == "table" then
			clearCard()
			clearStandings()
			RacewayHud.layout()
			CarDrive.held = false
			RaceLock.set("lap", nil)
			local place = if type(e.result.place) == "number" then e.result.place else LapRace.FIELD
			if moments then
				pcall(moments.finish, place)
			end
			-- A top-3 finish: the podium first (client/Podium; SKIP or a few seconds), car held.
			local places = e.result.places
			if place <= 3 and type(places) == "table" and #places >= 3 and not track.custom then
				CarDrive.held = true
				local ok, skip = pcall(Podium.show, track.id, places, run.colour or Color3.fromHex("#2a5bd7"), ctx.gui, function()
					run.podium = nil
					if stopped then
						return
					end
					CarDrive.held = false
					result(e.result)
				end)
				if ok then
					run.podium = skip
				else
					warn("Podium:", skip)
					CarDrive.held = false
					result(e.result)
				end
			else
				result(e.result)
			end
		elseif e.op == "cancel" then
			failed(if type(e.why) == "string" then e.why else "Race called off")
		end
	end
	run.event = onEvent
	if ev then
		table.insert(conns, ev.OnClientEvent:Connect(onEvent))
	end

	-- ── Every frame: the AI cars, the card ──
	showStart()
	local lastCount = -1
	local lastGhost = -math.huge
	local lastCard = 0
	local flow = RivalDriver.clock()
	local function step(dt: number)
		if stopped then
			return
		end
		local now = workspace:GetServerTimeNow()
		local t = flow(now - goAt, dt)
		stepGhost(t, dt)
		-- Other players, see-through (and anyone who turns up later).
		if os.clock() - lastGhost > 0.5 then
			lastGhost = os.clock()
			ghostAll()
		end
		-- Me: how far round, from where the car is and the checkpoints passed.
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local myProg: number? = nil
		local myLane = 0
		if hrp then
			local p = hrp.CFrame.Position
			if not run.over then
				watch(p.X, p.Z, now)
			end
			local d = LapRace.myDist(track, myBack, per, run.passed, p.X, p.Z)
			if d then
				myProg = d - myBack
				local x, z, dx, dz = track.at(myProg)
				myLane = (p.X - x) * -dz + (p.Z - z) * dx
			end
		end
		if t < 0 then
			myProg = -myBack
		end
		run.myProg = myProg
		-- The AI cars: where their race has them, round each other and round me (shared/LapRace.move).
		LapRace.move(track, ais, if myProg then { prog = myProg, lane = myLane, speed = CarDrive.speed(), hl = myHalf, hw = myWide } else nil, t, math.min(dt, 0.1))
		for _, a in ais do
			local at = a.prog - a.hold
			local flat = poseAt(track, at, a.lane, a.way)
			-- Leaning out of the bends, nose down on the brakes (as client/CarDrive leans the player's).
			local look = flat.LookVector
			RivalDriver.lean(a, math.atan2(look.Z, look.X), a.speed, a.pull, dt)
			local cf = poseAt(track, at, a.lane, a.way, a.pitch, a.roll)
			a.pivot = cf
			local m = a.model
			if m then
				m:PivotTo(cf)
				if a.rig then
					-- (The body leans over its wheels: they stay flat on the track.)
					Wheels.follow(a.rig, m, flat, dt)
				end
			end
		end
		if moments then
			local leaderDone = run.over
			for _, a in ais do
				if t > a.plan.finish then
					leaderDone = true
				end
			end
			moments.step(t, leaderDone, { prog = myProg, lane = myLane })
		end
		-- The countdown, then GO.
		if t < 0 then
			local n = math.ceil(-t)
			if n ~= lastCount and n <= 3 then
				lastCount = n
				Sfx.countdown(false)
			end
			local count = labels.Count
			if count then
				Ui.setText(count, if n <= 3 then tostring(n) else "GET READY")
				count.TextColor3 = if n <= 3 then GOLD else Ui.WHITE
			end
			return
		end
		if phase == "start" then
			CarDrive.held = false
			Sfx.countdown(true)
			showRace()
		end
		if run.over then
			return
		end
		run.driven = (run.driven or 0) + dt
		if CarDrive.engine().boost then
			run.boosted = (run.boosted or 0) + dt
		end
		-- The card, ten times a second.
		if os.clock() - lastCard < 0.1 then
			local clock = labels.Clock
			if clock then
				Ui.setText(clock, LapRace.clock(t))
			end
			return
		end
		lastCard = os.clock()
		-- Places: everyone further round than me is ahead.
		local order: { { name: string, prog: number, me: boolean?, rival: boolean?, done: boolean } } = {}
		for _, a in ais do
			table.insert(order, { name = a.car.name, prog = if t > a.plan.finish then 1e9 - a.plan.finish else a.prog, rival = a.car.rival == true, done = t > a.plan.finish })
		end
		table.insert(order, { name = "You", prog = myProg or -math.huge, me = true, done = false })
		table.sort(order, function(p: any, q: any): boolean
			return p.prog > q.prog
		end)
		-- The same order on the track's big board: the leader's lap, then each car's gap to them.
		if moments and moments.board then
			local pace = math.max(track.length / (if ais[1] then ais[1].plan.finish / laps else 60), 30)
			local lead = order[1]
			local board = {}
			for i, o in order do
				local time = ""
				if o.done then
					time = "🏁"
				elseif i == 1 or lead.done then
					if o.prog > -math.huge then
						time = `LAP {math.clamp(o.prog // track.length + 1, 1, laps)}/{laps}`
					end
				elseif o.prog > -math.huge then
					time = string.format("+%.1fs", math.max(0, (lead.prog - o.prog) / pace))
				end
				table.insert(board, { name = o.name, time = time, me = o.me })
			end
			pcall(moments.board, board)
		end
		local place = LapRace.FIELD
		for i, o in order do
			if o.me then
				place = i
			end
		end
		run.place = place
		local pl = labels.Place
		if pl then
			local word = string.upper(LapRace.ordinal(place))
			Ui.setText(pl, word)
			pl.TextColor3 = if place == 1 then GOLD else Ui.WHITE
			-- "/6" just after it, whatever its width.
			local of = labels.Of
			if of then
				of.Position = UDim2.fromOffset(14 + math.ceil(Ui.textWidth(word, 38)) + 6, 26)
			end
		end
		local lapL = labels.Lap
		if lapL then
			Ui.setText(lapL, `LAP {math.clamp(run.passed // per + 1, 1, laps)}/{laps}`)
		end
		local clock = labels.Clock
		if clock then
			Ui.setText(clock, LapRace.clock(t))
		end
		-- The gap to the named rival: when they were (or will be) where I am now.
		local gapL = labels.Gap
		local rplan = ais[1] and ais[1].plan
		if gapL and rplan and myProg then
			local theirs = LapRace.timeAt(rplan, myProg + rplan.back)
			local gap = t - theirs
			if gap > 0 then
				Ui.setText(gapL, `{rivalName} is {string.format("%.1f", gap)}s ahead`)
				gapL.TextColor3 = RED
			else
				Ui.setText(gapL, `You lead {rivalName} by {string.format("%.1f", -gap)}s`)
				gapL.TextColor3 = GREEN
			end
		end
		-- The standings: each driver's gap to me.
		for i, o in order do
			local row = rows[i]
			if row then
				Ui.setText(row.name, o.name)
				row.name.TextColor3 = if o.rival then RED else Ui.WHITE
				row.bg.BackgroundTransparency = if o.me then 0.15 else 1
				-- How far ahead (red) or behind (green) of me, in seconds at the race's pace.
				local gapText = ""
				if o.done then
					gapText = "🏁"
					row.gap.TextColor3 = SOFT
				elseif not o.me and myProg and o.prog > -math.huge then
					local diff = (o.prog - myProg) / math.max(track.length / (if rplan then rplan.finish / laps else 60), 30)
					gapText = string.format("%.1fs", math.abs(diff))
					row.gap.TextColor3 = if diff >= 0 then RED else GREEN
				end
				Ui.setText(row.gap, gapText)
			end
		end
	end
	run.step = step
	table.insert(conns, RunService.Heartbeat:Connect(step))
	return run
end

-- A new player's first race over (or left): back over their own town, where the tutorial goes on.
-- They were left on the track, no card and no keys to say what next (phone play-through 2026-12-26).
-- True when it took them.
function LapRun.homeIfNew(): boolean
	if (store.useGame.getState().tutorial or 99) >= 99 then
		return false
	end
	TownCamera.setWalking(false)
	return true
end

-- The race on now (for the previews, tools/emulate/winscreens).
function LapRun._current(): any
	return current
end

-- Whether a lap race is on this screen right now.
function LapRun.running(): boolean
	return current ~= nil
end

return LapRun
