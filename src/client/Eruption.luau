--!strict
-- Mount Ember's weekend eruptions on this player's screen (shared/Eruption has the clock and the rules,
-- server/Eruption the runs, client/EruptionShow draws the lava, the rocks and the smoke):
--   - at the start gate a prompt (F from a car, E on foot) opens the Lava Run's card (Popups/LavaCards);
--     down for a wave, a plate at the top counts to it, then the grid, 3 2 1 GO and the drive down with
--     how far ahead of the lava they are;
--   - the lava, a tongue still on fire or a rock out of the sky: told to the server, or a hard knock;
--   - the ground shaking through the week, with a soft rumble;
--   - the two countdown boards, the one at the top with the week's best;
--   - Tavi at the Observatory, and the needle drawing the mountain's beat.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Eruption = require(Shared:WaitForChild("Eruption")) :: any
local EK = require(Shared:WaitForChild("EruptionKit")) :: any
local HeadTitles = require(Shared:WaitForChild("HeadTitles")) :: any
local Island = require(Shared:WaitForChild("Island")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Ash = require(script.Parent.EruptionAsh) :: any
local Motion = require(script.Parent.Motion) :: any
local Notices = require(script.Parent.Notices) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Show = require(script.Parent.EruptionShow) :: any
local Ui = require(script.Parent.Ui) :: any
local Cards = require(script.Parent:WaitForChild("Popups"):WaitForChild("LavaCards")) :: any
local Call = require(script.Parent:WaitForChild("Popups"):WaitForChild("EruptionCall")) :: any

local Client = {}

local player = Players.LocalPlayer
local V = Island.VOLCANO
local GOLD, HOT, PALE = Color3.fromHex("#ffd35c"), Color3.fromHex("#ff8a3c"), Color3.fromHex("#ffe3c4")

local remote: RemoteEvent? = nil
local function send(...: any)
	if remote then
		remote:FireServer(...)
	end
end
local clock = function(): number
	return workspace:GetServerTimeNow()
end
local function now(): number
	return clock()
end
-- (For tools/emulate: another clock.)
function Client._clock(fn: () -> number)
	clock = fn
end
function Client.kept(): any
	return Eruption.decode(player:GetAttribute(Eruption.ATTR), Eruption.week(now()))
end
local function best(): number
	local b = player:GetAttribute("LavaBest")
	return if type(b) == "number" then b else 0
end

-- ---- The plate at the top, and the big words ---------------------------------------------------------------

-- { left, right?, bar? (0 to 1), hot? }: down for a wave, or on the way down.
type Pill = { left: string, right: string?, bar: number?, hot: boolean? }
local pill: { f: Frame, key: string, right: TextLabel?, bar: Frame?, edge: UIStroke }? = nil
function Client.pill(o: Pill?)
	if not o then
		if pill then
			pill.f:Destroy()
			pill = nil
			RacewayHud.layout()
		end
		return
	end
	local root = SandKit.hud()
	if not root then
		return
	end
	local key = `{o.left}|{o.right ~= nil}|{o.bar ~= nil}`
	local p = pill
	if not p or p.key ~= key or not p.f.Parent then
		if p then
			p.f:Destroy()
		end
		local wide = Ui.textWidth(Ui.translate(o.left), 25)
		local W = 40 + wide + (if o.right then 118 else 0)
		local edge = Ui.stroke(2.5, HOT)
		local f = Ui.new("Frame", { Name = "LavaPill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(W, if o.bar then 60 else 46), BackgroundColor3 = Color3.fromHex("#2a1512"), BackgroundTransparency = 0.08, ZIndex = 20, Parent = root }, { Ui.corner(16), edge })
		Ui.text({ Name = "Left", Text = o.left, TextSize = 25, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(20, 0), Size = UDim2.fromOffset(wide + 12, 46), ZIndex = 21, Parent = f })
		local made: any = { f = f, key = key, edge = edge }
		if o.right then
			made.right = Ui.text({ Name = "Right", Text = o.right, TextSize = 25, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 0), Size = UDim2.fromOffset(104, 46), ZIndex = 21, Parent = f })
		end
		if o.bar then
			local track = Ui.new("Frame", { Name = "Way", Position = UDim2.new(0, 18, 1, -18), Size = UDim2.new(1, -36, 0, 9), BackgroundColor3 = Color3.fromHex("#140908"), ZIndex = 21, Parent = f }, { Ui.corner(5) })
			made.bar = Ui.new("Frame", { Name = "Done", Size = UDim2.fromScale(0, 1), BackgroundColor3 = HOT, ZIndex = 22, Parent = track }, { Ui.corner(5) })
		end
		pill, p = made, made
		-- (In the stack at the top, under whatever quest card is up: it covered "The Ember Forge" there.)
		RacewayHud.layout()
	end
	local q = p :: any
	if q.right and o.right and q.right.Text ~= o.right then
		q.right.Text = o.right
	end
	if q.right then
		q.right.TextColor3 = if o.hot then Color3.fromHex("#ff6b4a") else GOLD
	end
	if q.bar and o.bar then
		q.bar.Size = UDim2.fromScale(math.clamp(o.bar, 0, 1), 1)
	end
end

local big: TextLabel? = nil
-- line: on the start line, between the gate's sign and your own car, covering neither.
local function bigText(text: string, colour: Color3?, size: number?, line: boolean?)
	local root = SandKit.hud()
	if not root then
		return
	end
	if big then
		big:Destroy()
	end
	local l = Ui.text({ Name = "LavaBig", Text = text, TextSize = size or 120, ZIndex = 45, AnchorPoint = Vector2.new(0.5, if line then 0.5 else 0), Position = if line then UDim2.fromScale(0.5, 0.445) else UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(640, 140), TextColor3 = colour or Ui.WHITE, Stroke = 4, Shadow = 8, Parent = root })
	if not Motion.reduced() then
		local scale = Ui.new("UIScale", { Scale = 1.5, Parent = l })
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	big = l
	task.delay(0.9, function()
		if big == l then
			l:Destroy()
			big = nil
		end
	end)
end

-- ---- The run --------------------------------------------------------------------------------------------------

type Run = { go: number, next: number, x: number, z: number, at: number, said: number, ended: boolean, hit: { [number]: boolean }, tight: boolean, look: boolean }
local down: number? = nil -- when the wave they're down for goes
local run: Run? = nil

local function carRoot(): BasePart?
	local _, root = SandKit.body()
	return if root and player:GetAttribute("Driving") == true then root else nil
end
-- How far the driven car's nose is ahead of its middle, and how long it is.
local function carNose(): (number, number?)
	local root = carRoot()
	local car = workspace:FindFirstChild("DrivenCar")
	local nose, tail = 0, 0
	if root and car then
		for _, p in car:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local cf, h = root.CFrame:ToObjectSpace(p.CFrame), p.Size / 2
				local reach = math.abs(cf.RightVector.Z) * h.X + math.abs(cf.UpVector.Z) * h.Y + math.abs(cf.LookVector.Z) * h.Z
				nose, tail = math.max(nose, reach - cf.Position.Z), math.max(tail, reach + cf.Position.Z)
			end
		end
	end
	if nose > 2 and nose < 14 then
		return nose, nose + tail
	end
	return 7.7, nil
end
Client._nose = carNose

-- While they count down the view's round in front of the car, looking back over it at the lake coming up
-- over the rim behind them; then it swings round to the chase view before "GO!".
local LOOK_TILL, SWING = -2, 1.7 -- seconds before it's let go that it's round; how long the swing takes
local function stepLook(r: Run, t: number)
	if not r.look then
		return
	end
	local root = carRoot()
	if t >= LOOK_TILL or not root then
		r.look = false
		CarDrive.showCam, CarDrive.showBlend = nil, 0
		return
	end
	local k = math.clamp((t - LOOK_TILL + SWING) / SWING, 0, 1)
	k = k * k * k * (k * (6 * k - 15) + 10)
	local p = root.CFrame.Position
	local way = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	way = if way.Magnitude > 0.01 then way.Unit else Vector3.zAxis
	local side = Vector3.new(-way.Z, 0, way.X)
	-- (Round the outside of the road, and high enough to see the rim over the boards by the line.)
	local a = -(0.62 - 0.03 * t) * (1 - k) - math.pi * k
	local far, up = 15 + 2 * k, 12 - 5.6 * k + 1.5 * math.sin(math.pi * k)
	local from = p + (way * math.cos(a) + side * math.sin(a)) * far + Vector3.new(0, up, 0)
	local to = (Show.RIM :: Vector3):Lerp(p + way * 26 + Vector3.new(0, 3, 0), k)
	CarDrive.showCam = CFrame.lookAt(from, to)
	CarDrive.showBlend = 1 - math.clamp((k - 0.7) / 0.3, 0, 1)
end

local function finish()
	if run and run.look then
		CarDrive.showCam, CarDrive.showBlend = nil, 0
	end
	run = nil
	CarDrive.held = false
	CarDrive.medium = nil
	RaceLock.set("lavarun", nil)
	Client.pill(nil)
end
local function join()
	send("join", (select(2, carNose())))
end
Client.join = join
local function openCard()
	if not run then
		Cards.run(Client.kept(), now, join)
	end
end

local WHY_NO = {
	far = "🌋 Drive up to the start gate",
	race = "🏁 Finish your race first",
	calm = "🌋 Mount Ember is still asleep",
	late = "🌋 You left the start gate",
	car = "🌋 Can't start the run here",
}
-- How long till the eruption after this one.
local function nextOne(): string
	return Cards.clock(Eruption.after(now()) - now())
end
local WHY_OVER = { car = "🌋 Run over: you left your car", off = "🌋 Run over: stay on the mountain road", warp = "🌋 Run over" }

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "down" then
		down = e.go
	elseif e.op == "no" then
		down = nil
		if not run then
			Client.pill(nil)
		end
		-- (Gone off somewhere else, or down in the forge: they know they've left.)
		if e.why ~= "late" or player:GetAttribute("OnIsland") == true then
			SandKit.toast(if e.why == "full" then `🌋 This eruption's full! Next one in {nextOne()}` else WHY_NO[e.why] or WHY_NO.car)
		end
	elseif e.op == "moved" then
		-- (Somebody who hasn't had a go yet has their place.)
		down = e.go
		if e.go then
			SandKit.toast(`🌋 First-timers go first! Your next go is in {Cards.clock(e.go - now())}`)
		else
			Client.pill(nil)
			SandKit.toast(`🌋 First-timers go first! Next eruption in {nextOne()}`)
		end
	elseif e.op == "grid" then
		down = nil
		Cards.tried = Eruption.next(e.go)
		Cards.close()
		local d, u = Eruption.slot(e.slot)
		-- (Its nose at the front of its box, however long it is.)
		d -= Eruption.BOX.nose + carNose()
		local x, y, z = Eruption.beside(d, u)
		local _, _, _, dx, dz = Eruption.at(d)
		CarDrive.held = true
		CarDrive.medium = Eruption.MEDIUM
		CarDrive.place(CFrame.lookAt(Vector3.new(x, y + 4, z), Vector3.new(x + dx, y + 4, z + dz)))
		run = { go = e.go, next = 1, x = x, z = z, at = now(), said = 4, ended = false, hit = {}, tight = false, look = not Motion.reduced() and now() < e.go + LOOK_TILL - SWING - 0.6 }
		RaceLock.set("lavarun", function()
			send("quit")
		end, true, "LEAVE RUN")
	elseif e.op == "caught" then
		finish()
		CarDrive.setSpeed(0)
		SandKit.unflash(SandKit.flash("#ff6a1c", 0.05))
		SandKit.sfx("nope")
		if e.go then
			down = e.go
			bigText("CAUGHT!", HOT, 92)
			SandKit.toast(`🌋 The lava got you! Your next go is in {Cards.clock(e.go - now())}`)
		else
			bigText("CAUGHT!", HOT, 92)
			SandKit.toast(`🌋 The lava got you! Next eruption in {nextOne()}`)
		end
	elseif e.op == "home" then
		finish()
		bigText("SAFE!", Color3.fromHex("#7CFC6A"))
		pcall(Sfx.win)
		task.delay(1.1, function()
			Cards.home(e, if Eruption.nextWave(now()) - now() < 1500 then join else nil)
		end)
	elseif e.op == "over" then
		finish()
		SandKit.toast(WHY_OVER[e.why] or WHY_OVER.warp)
	elseif e.op == "quit" then
		down = nil
		finish()
	end
end
Client._event = onEvent

-- One frame of it.
local function stepRun(r: Run, unix: number)
	local t = unix - r.go
	stepLook(r, t)
	if t < 0 then
		local n = math.ceil(-t)
		if n <= 3 and n < r.said then
			r.said = n
			bigText(tostring(n), nil, 92, true)
			pcall(Sfx.countdown, false)
		end
		Client.pill({ left = "Lava Run", right = `{n}` })
		return
	end
	if r.said > 0 then
		r.said = 0
		CarDrive.held = false
		bigText("GO!", Color3.fromHex("#7CFC6A"), 92, true)
		pcall(Sfx.countdown, true)
	end
	local root = carRoot()
	if not root then
		return
	end
	local p = root.CFrame.Position
	-- The gates, as this screen saw them.
	while r.next <= #Eruption.GATES do
		local g = Eruption.GATES[r.next]
		local dx, dz = p.X - r.x, p.Z - r.z
		local len = dx * dx + dz * dz
		local f = if len < 1e-9 then 0 else math.clamp(((g[1] - r.x) * dx + (g[3] - r.z) * dz) / len, 0, 1)
		if math.sqrt((g[1] - r.x - dx * f) ^ 2 + (g[3] - r.z - dz * f) ^ 2) > Eruption.RADIUS then
			break
		end
		send("pass", r.next, r.at + (unix - r.at) * f)
		r.next += 1
	end
	r.x, r.z, r.at = p.X, p.Z, unix
	if r.ended or r.next > #Eruption.GATES then
		return
	end
	local d, _, off = Eruption.where(p.X, p.Y, p.Z)
	-- How long till it's here.
	local lead = Eruption.reaches(d + Eruption.TOUCH) - t
	Client.pill({ left = "Lava behind", right = string.format("%.1f s", math.max(0, lead)), bar = d / Eruption.FINISH, hot = lead < 5 })
	if lead < 3 and not r.tight then
		r.tight = true
		bigText("FASTER!", HOT, 92)
	elseif lead > 7 then
		r.tight = false
	end
	local c = Eruption.onChute(p.X, p.Y, p.Z)
	if (c and Eruption.chute(c, t) == "fire") or (not c and Eruption.caught(d, off, t)) then
		r.ended = true
		send("caught")
		return
	end
	-- The rocks: one lying there stops the car like a wall, one coming down on it throws it.
	for i, q in Eruption.rocks(r.go) do
		local how, k = Eruption.rock(q, t)
		if how == "down" or (how == "falling" and k > 0.9) then
			local x, y, z = Eruption.beside(q.d, q.u)
			local dx, dz = p.X - x, p.Z - z
			local away = math.sqrt(dx * dx + dz * dz)
			local reach = q.r * 0.75 + 4.2
			if away < reach and math.abs(p.Y - y) < 12 then
				local ux, uz = if away > 0.1 then dx / away else 1, if away > 0.1 then dz / away else 0
				CarDrive.nudge(ux * (reach - away + 0.2), uz * (reach - away + 0.2))
				if not r.hit[i] then
					r.hit[i] = true
					CarDrive.setSpeed(CarDrive.speed() * -0.25)
					CarDrive.shake(0.7)
					SandKit.play("mine-crash", 1, 0.22)
					task.delay(1, function()
						r.hit[i] = nil :: any
					end)
				end
			end
		end
	end
end

-- Not on a run, and stood in its way: up to the car park.
local hotAt = 0
local function stepHot(unix: number, t: number?)
	if not t or unix - hotAt < 2.5 then
		return
	end
	local _, root = SandKit.body()
	if not root then
		return
	end
	local p = root.CFrame.Position
	local d, _, off = Eruption.where(p.X, p.Y, p.Z)
	local _, roadY = Eruption.at(d)
	local c = Eruption.onChute(p.X, p.Y, p.Z)
	if (c and Eruption.chute(c, t) == "fire") or (Eruption.caught(d, off, t) and math.abs(p.Y - roadY) < 10) then
		hotAt = unix
		SandKit.toast("🌋 Too hot! Watch from the car park")
		if player:GetAttribute("Driving") == true then
			CarDrive.setSpeed(0)
			send("hot")
		else
			local P = Island.EMBER_PARK
			SandKit.move({ x = P.x, y = P.y, z = P.z, yaw = P.yaw } :: any, { colour = "#ff6a1c", fade = 0.15 })
		end
	end
end

-- ---- The shakes ------------------------------------------------------------------------------------------------

local rumbled, blew, offset = 0, 0, false
-- How much of it's felt at (x, z): all of it on the mountain, less by the sea.
local function felt(x: number, z: number): number
	local d = math.sqrt((x - V.x) ^ 2 + (z - V.z) ^ 2)
	return 1 - 0.75 * math.clamp((d - 500) / 1500, 0, 1)
end
local function stepShake(unix: number, st: any, p: Vector3)
	local near = felt(p.X, p.Z)
	local hard = Eruption.shaking(unix) * near
	if hard > 0.03 and unix - rumbled > 5 then
		rumbled = unix
		SandKit.play(if st.phase == "on" then "rescue-rumble" else "mine-rumble", 0.8, 0.12 + 0.2 * hard)
	end
	if st.phase == "on" then
		for _, w in Eruption.WAVES do
			if st.t >= w and st.t - w < 1 and blew ~= st.at + w then
				blew = st.at + w
				SandKit.play("thunder-far", 0.7, 0.4 * near)
			end
		end
	end
	local _, _, humanoid = SandKit.body()
	if player:GetAttribute("Driving") == true then
		if hard > 0.05 then
			CarDrive.shake(hard * 0.55)
		end
	elseif humanoid and not Motion.reduced() then
		-- (On foot: the view moves, not the legs.)
		if hard > 0.05 then
			local a = hard * 0.22
			offset = true
			humanoid.CameraOffset = Vector3.new(math.noise(unix * 11, 1) * a, math.noise(unix * 13, 2) * a, 0)
		elseif offset then
			offset = false
			humanoid.CameraOffset = Vector3.zero
		end
	end
end
Show.landed = function(at: Vector3, r: number)
	local _, root = SandKit.body()
	if root then
		local d = (root.CFrame.Position - at).Magnitude
		if d < 160 then
			SandKit.play("mine-crash", 0.75, 0.2 * (1 - d / 160) * r / 3.5)
			CarDrive.shake(0.35 * (1 - d / 160))
		end
	end
end

-- ---- The countdown boards ----------------------------------------------------------------------------------------

local PPS = 40
local ROWS = 5
-- What the mountain's doing, for a board: a heading, the clock, and a line under it.
function Client.words(unix: number): (string, string, string)
	local st = Eruption.state(unix)
	if st.phase == "on" then
		local go, wave = Eruption.nextWave(unix)
		if go - st.at < Eruption.OVER then
			return "ERUPTING NOW!", Cards.clock(go - unix), `Wave {wave} of 3`
		end
		return "ERUPTING NOW!", Cards.clock(go - unix), "Next eruption"
	end
	return "ERUPTS IN", Cards.clock(st.at - unix), Cards.when(st.at)
end
-- top: the one at the gate, with the week's best beside the clock.
function Client.board(face: Instance, unix: number, top: boolean, rows: { any }, mine: number)
	face:ClearAllChildren()
	local W, H = EK.BOARD.w * PPS, EK.BOARD.h * PPS
	local w = if top then W * 0.47 else W
	local head, clock, under = Client.words(unix)
	local function words(name: string, text: string, y: number, h: number, size: number, c: Color3)
		return Ui.text({ Name = name, Text = text, TextSize = Ui.fitSize(text, size, w - 24), TextColor3 = c, Stroke = 3, Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(w - 24, h), Parent = face })
	end
	if top then
		words("Head", head, 26, 40, 34, HOT)
		words("Clock", clock, 72, 82, 74, GOLD)
		words("Under", under, 158, 34, 24, Ui.WHITE)
		words("Best", if mine > 0 then `Your best {Cards.lead(mine)}` else "No escape yet", 214, 36, 26, PALE)
		Ui.new("Frame", { Name = "Rule", Position = UDim2.fromOffset(w, 18), Size = UDim2.fromOffset(3, H - 36), BackgroundColor3 = Color3.fromHex("#7a3a22"), Parent = face }, { Ui.round() })
		local x, rw = w + 14, W - w - 28
		Ui.text({ Name = "Top", Text = "THIS WEEK", TextSize = 28, TextColor3 = HOT, Stroke = 3, Position = UDim2.fromOffset(x, 10), Size = UDim2.fromOffset(rw, 34), Parent = face })
		for i = 1, ROWS do
			local r = rows[i]
			local row = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(x, 48 + (i - 1) * 44), Size = UDim2.fromOffset(rw, 39), BackgroundColor3 = Color3.fromHex(if i % 2 == 1 then "#4a2a22" else "#3a201b"), Parent = face }, { Ui.corner(9) })
			Ui.text({ Name = "Place", Text = if i == 1 then "👑" else `{i}`, TextSize = 23, TextColor3 = GOLD, Stroke = 2, Size = UDim2.new(0, 36, 1, 0), Parent = row })
			local who = if r then tostring(r.name) elseif i == 1 then "Be the first!" else ""
			Ui.text({ Name = "Who", Text = who, TextSize = Ui.fitSize(who, 22, rw - 122, 11), TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -118, 1, 0), Parent = row })
			if r then
				Ui.text({ Name = "Lead", Text = Cards.lead(tonumber(r.score) or 0), TextSize = 22, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Stroke = 2, Position = UDim2.new(1, -84, 0, 0), Size = UDim2.new(0, 74, 1, 0), Parent = row })
			end
		end
	else
		words("Name", "LAVA RUN", 14, 58, 52, HOT)
		words("Head", head, 76, 34, 28, Ui.WHITE)
		words("Clock", clock, 108, 84, 82, GOLD)
		words("Under", under, 194, 34, 27, Ui.WHITE)
		words("Where", "Start gate at the top of the road", 234, 34, 24, PALE)
	end
end

local function rowsNow(): (string, { any })
	local value = ReplicatedStorage:FindFirstChild("LavaRunBoard") :: StringValue?
	local text = if value then value.Value else "[]"
	local ok, rows = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	return text, if ok and type(rows) == "table" then rows else {}
end
local function face(folder: Instance, i: number): (BasePart, Frame)
	local f, B = EK.boards[i], EK.BOARD
	local p = SandKit.anchor(folder, `LavaBoard{i}`, f.x, f.y, f.z)
	p.Size = Vector3.new(B.w, B.h, 0.05)
	p.CFrame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0) * CFrame.new(0, B.y, -0.36)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = p
	return p, Ui.new("Frame", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
end

-- ---- Tavi and the needle ---------------------------------------------------------------------------------------------

local TAVI = { skin = "#a1665e", shirt = "#c0441c", pants = "#4d5a3a", top = "jacket", coat = "#d8a24a", hair = "curly", hairColour = "#2b1d17", hat = "sun", hatColour = "#cdb27c", glasses = true, hold = "clipboard", pose = "wave" }
function Client.taviSays(unix: number): string
	local st = Eruption.state(unix)
	if st.phase == "on" then
		return "Tavi: \"There it goes! Get to the start gate!\""
	elseif st.phase == "warn" then
		return "Tavi: \"The needle's jumping off the paper! Any second now!\""
	end
	local level = Eruption.level(unix)
	if level >= 1 then
		return `Tavi: "Next one in {Cards.clock(st.at - unix)}. Race the lava to the Coast Road!"`
	elseif level > 0.6 then
		return "Tavi: \"The lake's rising and the shakes won't stop. It blows this weekend!\""
	end
	return `Tavi: "This needle draws the mountain's heartbeat. She wakes {Cards.when(st.at)}."`
end

local PAPER_PPS = 100
local BEAT_W = 62 -- pixels a kick takes on the paper
local HEIGHT = { 16, 34, 58 }
-- The sheet: their own beat this week in ink, over and over, twice as long as the paper so it can run on.
function Client.paper(parent: Instance, beat: { number }): Frame
	local W, H = EK.PAPER.w * PAPER_PPS, EK.PAPER.h * PAPER_PPS
	local clip = Ui.new("Frame", { Name = "Paper", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#eef3f6"), ClipsDescendants = true, Parent = parent })
	for i = 1, 4 do
		Ui.new("Frame", { Name = "Ruled", Position = UDim2.new(0, 0, i / 5, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.fromHex("#b9d2e0"), BorderSizePixel = 0, Parent = clip })
	end
	local long = (#beat + 1) * BEAT_W -- (a gap after the last kick: where it starts again)
	local strip = Ui.new("Frame", { Name = "Ink", BackgroundTransparency = 1, Size = UDim2.fromOffset(W + long, H), Parent = clip })
	local mid = H / 2
	local lx, ly = 0, mid
	local function to(x: number, y: number)
		local dx, dy = x - lx, y - ly
		Ui.new("Frame", { Name = "Line", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x + lx) / 2, (y + ly) / 2), Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 2, 3.5), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = Color3.fromHex("#a3261a"), BorderSizePixel = 0, Parent = strip }, { Ui.corner(2) })
		lx, ly = x, y
	end
	local x = 0
	while x < W + long do
		for _, k in beat do
			local h = HEIGHT[k]
			to(x + 14, mid)
			to(x + 23, mid - h)
			to(x + 35, mid + h * 0.8)
			to(x + 44, mid - h * 0.35)
			to(x + 50, mid)
			x += BEAT_W
		end
		x += BEAT_W
		to(x, mid)
	end
	strip:SetAttribute("Long", long)
	return strip
end
-- How high the ink is under the needle, -1 to 1, `along` pixels into the pattern.
function Client.inkAt(beat: { number }, along: number): number
	local i = math.floor(along / BEAT_W) + 1
	local k = beat[i]
	if not k then
		return 0
	end
	local x, h = along % BEAT_W, HEIGHT[k] / HEIGHT[3]
	local pts = { { 0, 0 }, { 14, 0 }, { 23, h }, { 35, -h * 0.8 }, { 44, h * 0.35 }, { 50, 0 }, { BEAT_W, 0 } }
	for n = 2, #pts do
		if x <= pts[n][1] then
			local a, b = pts[n - 1], pts[n]
			return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
		end
	end
	return 0
end

local desk: { folk: any, strip: Frame, gui: Instance, week: number, arm: BasePart, sheet: CFrame, at: Vector3 }? = nil
local function buildDesk(folder: Instance)
	local park = CFrame.new(EK.PARK.x, EK.PARK.y, EK.PARK.z) * CFrame.Angles(0, EK.PARK.yaw, 0)
	local T, P = EK.TAVI, EK.PAPER
	local m = Instance.new("Model")
	m.Name = "Tavi"
	m.Parent = folder
	local folk = QuestFolk.build("tavi", TAVI, park * CFrame.new(T.u, 0, T.v) * CFrame.Angles(0, T.yaw, 0), m)
	SandKit.nameTag(m, folk.head, "Tavi")
	SandKit.prompt(folk.head, "Talk", "Tavi", 10).Triggered:Connect(function()
		SandKit.toast(Client.taviSays(now()))
	end)
	-- The sheet lies back on its bed, its foot toward the car park: x along the desk, y up the slope.
	local sheet = park * CFrame.new(P.u, P.y, P.v) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(math.pi / 2 - P.tilt, 0, 0)
	local paper = SandKit.anchor(m, "NeedlePaper", 0, 0, 0)
	paper.Size = Vector3.new(P.w, P.h, 0.04)
	paper.CFrame = sheet
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PAPER_PPS
	gui.LightInfluence = 0.6
	gui.MaxDistance = 90
	gui.Parent = paper
	local arm = SandKit.anchor(m, "Needle", 0, 0, 0)
	arm.Transparency = 0
	arm.Size = Vector3.new(0.05, 0.9, 0.05)
	arm.Color = Color3.fromHex("#2b2b2b")
	arm.Material = Enum.Material.Metal
	local week = Eruption.week(now())
	desk = { folk = folk, strip = Client.paper(gui, Eruption.beat(player.UserId, week)), gui = gui, week = week, arm = arm, sheet = sheet, at = sheet.Position }
end
local function stepDesk(unix: number, eye: Vector3)
	local d = desk
	if not d or (eye - d.at).Magnitude > 140 then
		return
	end
	local week = Eruption.week(unix)
	if week ~= d.week then
		d.week = week
		local old = d.strip.Parent :: Instance
		old:Destroy()
		d.strip = Client.paper(d.gui, Eruption.beat(player.UserId, week))
	end
	QuestFolk.update(d.folk, os.clock(), eye)
	local long = d.strip:GetAttribute("Long") :: number
	-- (The ink runs out from under the needle, off to the left.)
	local along = (unix * 55) % long
	d.strip.Position = UDim2.fromOffset(-along, 0)
	local W = EK.PAPER.w * PAPER_PPS
	local at = (along + W * 0.86) % long
	local y = Client.inkAt(Eruption.beat(player.UserId, week), at) * HEIGHT[3] / PAPER_PPS
	-- (Seen from its front the sheet's left is its +x.)
	d.arm.CFrame = d.sheet * CFrame.new(-EK.PAPER.w * 0.36, y + 0.42, -0.08) * CFrame.Angles(0.12, 0, 0)
end

-- ---- All of it ----------------------------------------------------------------------------------------------------------

local folder: Folder? = nil
local faces: { { part: BasePart, face: Frame, was: string } } = {}
local bare: Model? = nil
local prompts: { ProximityPrompt } = {} -- at the start gate: in the car, and on foot
local function build()
	local f = Instance.new("Folder")
	f.Name = "LavaRun"
	f.Parent = workspace
	folder = f
	local lx, ly, lz = Eruption.at(-10)
	local spot = SandKit.anchor(f, "LavaGate", lx, ly + 3, lz)
	local drive = SandKit.prompt(spot, "Race the lava", Eruption.NAME, 44)
	drive.KeyboardKeyCode = Enum.KeyCode.F
	drive:SetAttribute("InCar", true)
	drive.Triggered:Connect(openCard)
	local walk = SandKit.prompt(SandKit.anchor(f, "LavaGateWalk", lx, ly + 3, lz), "Race the lava", Eruption.NAME, 18)
	walk:SetAttribute("InCar", false)
	prompts = { drive, walk }
	walk.Triggered:Connect(openCard)
	for i = 1, #EK.boards do
		local p, fr = face(f, i)
		table.insert(faces, { part = p, face = fr, was = "" })
	end
	buildDesk(f)
end

local function slow(unix: number, eye: Vector3)
	local text, rows = "", nil :: { any }?
	local reading = false
	for i, b in faces do
		local far = (eye - b.part.CFrame.Position).Magnitude
		if far < 260 then
			if not rows then
				text, rows = rowsNow()
			end
			local h, c, u = Client.words(unix)
			local key = `{h}|{c}|{u}|{if i == 2 then `{text}|{best()}` else ""}`
			if key ~= b.was then
				b.was = key
				Client.board(b.face, unix, i == 2, rows or {}, best())
			end
			reading = reading or far < 30
		end
	end
	-- (Their own titles would hang in front of the writing.)
	local character = player.Character
	if bare and (not reading or bare ~= character) then
		bare:SetAttribute(HeadTitles.ASIDE, nil)
		bare = nil
	end
	if reading and character and not bare then
		bare = character
		character:SetAttribute(HeadTitles.ASIDE, true)
	end
end

-- The first eruption of a weekend they're about for: a card from the minute before, its GO straight up
-- there (Popups/EruptionCall). Once: busy through one, they're asked at the next.
local told, asked = 0, 0
local began = os.clock()
local function tell(unix: number, st: any, at: Vector3)
	local week = Eruption.week(unix)
	if told == week or asked == st.at or not Eruption.calls(unix) then
		return
	end
	if run or down or os.clock() - began < 45 or player:GetAttribute("NeedsPlot") == true or RaceLock.active() or player:GetAttribute("Racing") == true then
		return
	end
	-- (Up there already, they can see for themselves.)
	if (Vector2.new(at.X, at.Z) - Vector2.new(V.x, V.z)).Magnitude < 620 then
		return
	end
	asked = st.at
	Notices.card("eruption", function(): GuiObject?
		local root = SandKit.hud()
		if not root or not Eruption.calls(now()) then
			return nil
		end
		told = week
		return Call.card(root, now)
	end, { rank = 2 })
end

local acc, lazy = 0, 0
function Client.step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local unix = now()
	local eye = cam.CFrame.Position
	local near = player:GetAttribute("OnIsland") == true
	if not near then
		-- (From the mainland: only the mountain's smoke and glow, now and then.)
		Ash.step(unix, false)
		lazy += dt
		if lazy < 0.5 then
			return
		end
		lazy = 0
		if down and not run then
			-- (Off the mountain, or in the forge under it, with a wave asked for: that wave's let go.)
			down = nil
			Client.pill(nil)
		end
		Show.step(unix, eye, false)
		tell(unix, Eruption.state(unix), eye)
		return
	end
	Show.step(unix, eye, true)
	Ash.step(unix, true)
	local st = Eruption.state(unix)
	stepShake(unix, st, eye)
	stepDesk(unix, eye)
	local r = run
	if r then
		stepRun(r, unix)
	else
		stepHot(unix, Show.running(st))
	end
	acc += dt
	if acc > 0.2 then
		acc = 0
		for _, p in prompts do
			-- (The one for how they're there, and neither with a run on or a wave asked for.)
			p.Enabled = run == nil and down == nil and p:GetAttribute("InCar") == (player:GetAttribute("Driving") == true)
		end
		slow(unix, eye)
		tell(unix, st, eye)
		if down and not run then
			if unix > down + 2 then
				down = nil
				Client.pill(nil)
			else
				Client.pill({ left = "Next wave", right = Cards.clock(down - unix) })
			end
		end
	end
end

function Client.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local e = remotes:WaitForChild("LavaRun", 60) :: RemoteEvent?
		if e then
			remote = e
			e.OnClientEvent:Connect(onEvent)
		end
	end)
	build()
	Show.build(workspace)
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(Client.step, dt)
		if not ok and not Client._warned then
			Client._warned = true
			warn("Eruption:", err)
		end
	end)
end
Client._warned = false
Client._build = build
Client._stepDesk = stepDesk
function Client._wire(e: RemoteEvent)
	remote = e
end

return Client
