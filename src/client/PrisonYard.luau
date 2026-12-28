--!strict
-- The first of Blackgull's challenges on this player's client (shared/Prison has the rules, client/
-- Prison steps this): the yard's two sweeping lights, which put you back at the gate, and the third
-- lamp on its platform, which you take hold of and turn until its light has rested on the red sensor
-- over the cell block's door. The door is a shutter that stays up once that's done.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Prison = require(Shared:WaitForChild("Prison")) :: any
local Places = require(Shared:WaitForChild("PrisonPlaces")) :: any
local Rooms = require(Shared:WaitForChild("PrisonRooms")) :: any
local Beams = require(script.Parent.Blackgull) :: any -- (its searchlights' soft light)
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Yard = {}

local INK = Color3.fromHex("#1b222a")
local GREEN = Color3.fromHex("#57d16b")

local ask: (string, string?) -> () = function() end
local state: () -> any = function() end
local model: Model? = nil
local shutter: { any } = {}
local up = 0
local eye: Part? = nil
local eyeLight: PointLight? = nil
local prompt: ProximityPrompt? = nil

-- (u, v) of the island's own frame, y the world's.
local function world(u: number, y: number, v: number): Vector3
	local x, z = Gull.fromIsland(u, v)
	return Vector3.new(x, y, z)
end
Yard.world = world

-- ---- Holding the lamp ----------------------------------------------------------------------------------------

type Hold = { yaw: number, pitch: number, t: number, sent: boolean, gui: Frame, bar: Frame, word: TextLabel, beam: Beam, ends: { Part }, head: Part, links: { RBXScriptConnection }, was: Enum.CameraType, asked: number }
local hold: Hold? = nil

local function letGo()
	local h = hold
	if not h then
		return
	end
	hold = nil
	Players.LocalPlayer:SetAttribute("AimingLamp", nil)
	for _, l in h.links do
		l:Disconnect()
	end
	h.gui:Destroy()
	for _, p in h.ends do
		p:Destroy()
	end
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local _, root = SandKit.body()
	if root then
		root.Anchored = false
	end
	if prompt then
		prompt.Enabled = state().done == 0
	end
end
Yard.letGo = letGo

local SENSOR: Vector3
local LAMP: Vector3
local function takeHold()
	local root0 = SandKit.hud()
	local _, root = SandKit.body()
	local m = model
	if hold or not root0 or not root or not m or not SandKit.afoot() or SandKit.moving then
		return
	end
	if prompt then
		prompt.Enabled = false
	end
	root.Anchored = true
	local function part(name: string, size: Vector3, colour: string, neon: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = false
		p.Size = size
		p.Color = Color3.fromHex(colour)
		p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Parent = m
		return p
	end
	local head = part("AimLamp", Vector3.new(0.4, 3.4, 3.4), "#fff6dc", true)
	head.Shape = Enum.PartType.Cylinder
	local far = part("AimEnd", Vector3.new(1, 1, 1), "#ffffff", false)
	far.Transparency = 1
	local pool = part("AimPool", Vector3.new(0.12, 9, 9), "#fff1c8", true)
	pool.Shape = Enum.PartType.Cylinder
	pool.Transparency = 0.55
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = head, far
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1 = 2.6, 9
	beam.FaceCamera = true
	beam.LightEmission = 0.9
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(Color3.fromHex("#fff1c8"))
	beam.Transparency = NumberSequence.new(0.55, 0.82)
	Beams.soften(beam)
	beam.Parent = head
	SandKit.glow(far, "#fff1c8", 22, 2)
	-- A bar that fills while the light's on the sensor, and a way to let go.
	local gui = Ui.new("Frame", { Name = "LampAim", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(340, 124), ZIndex = 20, Parent = root0 })
	local word = Ui.text({ Name = "Word", Text = "Shine it on the red sensor", TextSize = 24, Stroke = 3, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 30), Parent = gui })
	local track = Ui.new("Frame", { Name = "Track", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(280, 22), BackgroundColor3 = INK, Parent = gui }, { Ui.corner(11), Ui.stroke(2.5, INK) })
	local bar = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, Parent = track }, { Ui.corner(11) }), 22)
	local off = Ui.new("TextButton", { Name = "LetGo", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68), Size = UDim2.fromOffset(150, 50), BackgroundColor3 = Color3.fromHex("#e0574f"), Parent = gui }, { Ui.corner(14), Ui.stroke(2.5, INK) })
	Ui.text({ Text = "LET GO", TextSize = 24, Size = UDim2.fromScale(1, 1), Parent = off });
	(off :: TextButton).Activated:Connect(letGo)
	local from = LAMP
	local toDoor = SENSOR - from
	local h: Hold = {
		-- (On the wall beside the door to begin with, the sensor in view.)
		yaw = math.atan2(-toDoor.X, -toDoor.Z) + 0.4,
		pitch = math.asin(toDoor.Unit.Y) + 0.06,
		t = 0,
		sent = false,
		gui = gui :: Frame,
		bar = bar :: Frame,
		word = word :: TextLabel,
		beam = beam,
		head = head,
		ends = { head, far, pool },
		links = {},
		was = Enum.CameraType.Custom,
		asked = 0,
	}
	hold = h
	Players.LocalPlayer:SetAttribute("AimingLamp", true)
	local fingers: { [InputObject]: Vector3 } = {}
	local mouse: Vector3? = nil
	local function turn(dx: number, dy: number, k: number)
		h.yaw -= dx * k
		h.pitch = math.clamp(h.pitch - dy * k, -0.75, 0.35)
	end
	table.insert(h.links, UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			-- (Delta is only told while the mouse is held still in the middle; let free, it's how far it went.)
			local d, last = input.Delta, mouse
			mouse = input.Position
			if d.X == 0 and d.Y == 0 and last then
				d = input.Position - last
			end
			turn(d.X, d.Y, 0.0022)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local last = fingers[input]
			if last then
				turn(input.Position.X - last.X, input.Position.Y - last.Y, 0.0034)
				fingers[input] = input.Position
			end
		end
	end))
	table.insert(h.links, UserInputService.InputBegan:Connect(function(input: InputObject, used: boolean)
		if input.UserInputType == Enum.UserInputType.Touch and not used then
			fingers[input] = input.Position
		elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Space then
			if not used and os.clock() - h.asked > 0.4 then
				letGo()
			end
		end
	end))
	table.insert(h.links, UserInputService.InputEnded:Connect(function(input: InputObject)
		fingers[input] = nil
	end))
	h.asked = os.clock()
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	SandKit.play("rescue-clunk", 1.3, 0.4)
end

local function stepHold(h: Hold, dt: number, now: number, caught: (string) -> ())
	local cam = workspace.CurrentCamera
	local _, root = SandKit.body()
	if not cam or not root then
		letGo()
		return
	end
	if UserInputService.MouseEnabled and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
		-- (The mouse turns the lamp; the LET GO button's key is E.)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	pcall(function()
		for _, s in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if (s.KeyCode == Enum.KeyCode.Thumbstick2 or s.KeyCode == Enum.KeyCode.Thumbstick1) and s.Position.Magnitude > 0.15 then
				h.yaw -= s.Position.X * dt * 1.1
				h.pitch = math.clamp(h.pitch + s.Position.Y * dt * 0.8, -0.75, 0.35)
			end
		end
	end)
	-- (And the keys they walk with.)
	local function held(a: Enum.KeyCode, b: Enum.KeyCode): number
		return if UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b) then 1 else 0
	end
	local K = Enum.KeyCode
	h.yaw += (held(K.A, K.Left) - held(K.D, K.Right)) * dt * 0.5
	h.pitch = math.clamp(h.pitch + (held(K.W, K.Up) - held(K.S, K.Down)) * dt * 0.35, -0.75, 0.35)
	local dir = (CFrame.Angles(0, h.yaw, 0) * CFrame.Angles(h.pitch, 0, 0)).LookVector
	-- Where the light falls: the cell block's front wall, or the ground, or a long way off.
	local wall = world(0, 0, 28).Z
	local reach = 420
	if dir.Z < -0.02 then
		local d = (wall - LAMP.Z) / dir.Z
		local at = LAMP + dir * d
		local u = Gull.toIsland(at.X, at.Z)
		if u > -40 and u < 164 and at.Y > Gull.TOP and at.Y < Gull.TOP + 60 then
			reach = d
		end
	end
	local onWall = reach < 420
	if dir.Y < -0.02 then
		local d = (Gull.TOP + 0.4 - LAMP.Y) / dir.Y
		if d < reach then
			reach, onWall = d, false
		end
	end
	local at = LAMP + dir * reach
	local head, far, pool = h.ends[1], h.ends[2], h.ends[3]
	head.CFrame = CFrame.lookAt(LAMP + dir * 1.6, LAMP + dir * 5) * CFrame.Angles(0, math.pi / 2, 0)
	far.CFrame = CFrame.new(at)
	pool.CFrame = if onWall then CFrame.new(at + Vector3.new(0, 0, 0.5)) * CFrame.Angles(0, math.pi / 2, 0) else CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	cam.CameraType = Enum.CameraType.Scriptable
	local side = dir:Cross(Vector3.yAxis).Unit
	cam.CFrame = CFrame.lookAt(LAMP - dir * 11 + side * 3.4 + Vector3.new(0, 4.4, 0), LAMP + dir * 60)
	local A = Prison.AIM
	local on = onWall and (at - SENSOR).Magnitude < A.near
	h.t = math.clamp(h.t + (if on then dt else -dt * A.fade), 0, A.hold)
	h.bar.Size = UDim2.fromScale(h.t / A.hold, 1)
	local soon = Prison.deckLit(now, 1.6)
	h.word.Text = if soon then "Light coming! Let go!" elseif on then "Hold it there..." else "Shine it on the red sensor"
	h.word.TextColor3 = if soon then Color3.fromHex("#ff8a6a") elseif on then GREEN else Color3.new(1, 1, 1)
	local e = eye
	if e then
		e.Color = Color3.fromHex("#ff3b30"):Lerp(GREEN, h.t / A.hold)
	end
	if h.t >= A.hold and not h.sent then
		h.sent = true
		ask("yard")
		task.delay(1.5, function()
			-- (Never heard back: they may try again.)
			if hold == h then
				h.sent, h.t = false, 0
			end
		end)
	elseif Prison.deckLit(now) and not h.sent then
		letGo()
		caught("The light swept over the platform! Let go when it comes 🔦")
	end
end

-- ---- The yard itself -------------------------------------------------------------------------------------------

local function shutterAt(k: number): CFrame
	local S = Rooms.SHUTTER
	local e = k * k * (3 - 2 * k)
	return CFrame.new(world(S.u, S.y + S.up * e, S.v))
end

function Yard.build(parent: Instance, api: any)
	ask, state = api.ask, api.state
	SENSOR = world(Rooms.SENSOR.u, Rooms.SENSOR.y, Rooms.SENSOR.v)
	LAMP = world(Places.LAMP.u, Places.LAMP.y, Places.LAMP.v)
	local m = Instance.new("Model")
	m.Name = "PrisonYard"
	m.Parent = parent
	model = m
	up = if state().done >= 1 then 1 else 0
	shutter = SandKit.parts(Rooms.shutter(), shutterAt(up), m)
	-- (Rolled up it's inside the wall; and never in anyone's way there.)
	local e = Instance.new("Part")
	e.Name = "SensorEye"
	e.Shape = Enum.PartType.Ball
	e.Anchored = true
	e.CanCollide, e.CanTouch, e.CanQuery = false, false, false
	e.CastShadow = false
	e.Material = Enum.Material.Neon
	e.Color = if up == 1 then GREEN else Color3.fromHex("#ff3b30")
	e.Size = Vector3.new(4.4, 4.4, 4.4)
	e.CFrame = CFrame.new(SENSOR + Vector3.new(0, 0, -0.6))
	e.Parent = m
	eye = e
	eyeLight = SandKit.glow(e, if up == 1 then "#57d16b" else "#ff3b30", 20, 1.6)
	local p = SandKit.prompt(SandKit.anchor(m, "LampSpot", LAMP.X, LAMP.Y - 1.6, LAMP.Z), "Take hold of the lamp", "Searchlight 3", 13)
	p.Enabled = up == 0
	p.Triggered:Connect(takeHold)
	prompt = p
end
function Yard.clear()
	letGo()
	if model then
		model:Destroy()
	end
	model, eye, eyeLight, prompt = nil, nil, nil, nil
	shutter = {}
end
function Yard.opened()
	letGo()
	SandKit.play("rescue-clunk", 0.6, 0.8)
	SandKit.sfx("unlock")
end

local seen = 0
local told = false
-- p: where they are; u, v the same in the island's frame.
function Yard.step(dt: number, now: number, p: Vector3, u: number, v: number, feet: number)
	if not model then
		return
	end
	local done = state().done >= 1
	if done and up < 1 then
		up = math.min(1, up + dt / 2.4)
		SandKit.shift(shutter, shutterAt(up))
		if eye and eyeLight then
			eye.Color, eyeLight.Color = GREEN, GREEN
		end
		if prompt then
			prompt.Enabled = false
		end
	elseif not done and eye and not hold then
		-- (It winks, so it's noticed.)
		eye.Transparency = if now % 1.6 < 0.25 then 0.5 else 0
	end
	local function caught(words: string)
		if SandKit.moving then
			return
		end
		seen = 0
		SandKit.sfx("error")
		local x, z = Gull.fromIsland(0, 190)
		SandKit.move({ x = x, y = Gull.TOP + 0.4, z = z, yaw = 0 }, { colour = "#fff1c8", fade = 0.2, words = words })
	end
	local h = hold
	if h then
		stepHold(h, dt, now, caught)
		return
	end
	if done or SandKit.moving or feet > Gull.TOP + 9 or feet < Gull.TOP - 3 then
		return
	end
	-- (Only for someone on foot inside the walls, short of the block's door.)
	local inside = Gull.inPrison(u, v) > 0 and v > 34 and v < 206
	if inside and not told then
		told = true
		SandKit.toast("Keep out of the moving lights. Hide behind the crates 🔦")
	end
	if inside and Prison.spotted(u, v, now) then
		seen += dt
		if seen > 0.3 then
			caught("The light found you! Watch how it moves, then run 🔦")
		end
	else
		seen = 0
	end
end

RunService.Heartbeat:Connect(function()
	-- (A body that's gone or moved elsewhere has let go of the lamp.)
	if hold and SandKit.moving then
		letGo()
	end
end)

return Yard
