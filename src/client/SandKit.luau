--!strict
-- What client/Sandglass (the desert's half of the secret) and client/SandglassCity (the city under
-- the sand) both use: a toast, a sound, the fade while you're moved, prompts, pieces as parts, and
-- a fall's soft landing back at a checkpoint.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Farmland = require(script.Parent.Farmland) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any

local SandKit = {}

local player = Players.LocalPlayer

export type At = { x: number, y: number, z: number, yaw: number? }

function SandKit.hud(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

-- (Returns it, for one whose moment can pass early.)
function SandKit.toast(text: string): GuiObject?
	local root = SandKit.hud()
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return nil
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4.5, function()
		Motion.out(t)
	end)
	return t
end

-- A sound by its Sfx name ("sparkle", "rescue.rumble").
function SandKit.sfx(name: string, a: any?)
	pcall(function()
		local f: any = Sfx
		for part in string.gmatch(name, "[^%.]+") do
			f = if type(f) == "table" then f[part] else nil
		end
		if type(f) == "function" then
			f(a)
		end
	end)
end
-- A recording at a pitch and loudness of its own.
function SandKit.play(name: string, speed: number, volume: number)
	pcall(function()
		Sfx.play(name, { speed = speed, volume = volume })
	end)
end

-- A soft fade to a colour over the whole screen, and back.
function SandKit.flash(colour: string?, fade: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SandFade"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour or "#2a1a0c")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(fade or 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
function SandKit.unflash(f: Frame?)
	if not f then
		return
	end
	local t = TweenService:Create(f, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		if f.Parent then
			(f.Parent :: Instance):Destroy()
		end
	end)
	t:Play()
end

function SandKit.body(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end

-- Whether they're out of the car (and told to hop out if not).
function SandKit.afoot(): boolean
	local _, _, humanoid = SandKit.body()
	if not humanoid then
		return false
	end
	if player:GetAttribute("Driving") == true or humanoid.SeatPart then
		SandKit.toast("Hop out of the car first 🚶")
		return false
	end
	return true
end

-- Moves the player to a spot behind a fade: `ensure` builds what's there first (it may yield),
-- `after` runs once they're down. One move at a time; false if one's already going.
SandKit.moving = false
function SandKit.move(to: At, opts: { colour: string?, fade: number?, words: string?, ensure: (() -> ())?, after: (() -> ())?, face: boolean? }?): boolean
	if SandKit.moving then
		return false
	end
	local character = SandKit.body()
	if not character then
		return false
	end
	local o = opts or {}
	SandKit.moving = true
	task.spawn(function()
		local f = SandKit.flash(o.colour, o.fade)
		task.wait((o.fade or 0.35) + 0.05)
		local ok, err = pcall(function()
			if character.Parent then
				CheckpointWarp.place(character, CFrame.new(to.x, to.y + 3, to.z) * CFrame.Angles(0, to.yaw or 0, 0), o.ensure)
			end
		end)
		if not ok then
			warn("Sandglass: moving:", err)
		end
		if o.face then
			-- (The camera behind you, looking where you do: it kept the last place's way, at a wall or a prop.)
			local cam = workspace.CurrentCamera
			if cam and cam.CameraType == Enum.CameraType.Custom then
				local at = CFrame.new(to.x, to.y + 4.5, to.z) * CFrame.Angles(0, to.yaw or 0, 0)
				cam.CFrame = CFrame.lookAt((at * CFrame.new(0, 3.5, 12)).Position, at.Position)
			end
		end
		task.wait(0.15)
		SandKit.unflash(f)
		SandKit.moving = false
		if o.after then
			o.after()
		end
		if o.words then
			SandKit.toast(o.words)
		end
	end)
	return true
end

function SandKit.prompt(parent: Instance, action: string, object: string, distance: number?, hold: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

function SandKit.anchor(parent: Instance, name: string, x: number, y: number, z: number): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(2, 2, 2)
	a.CFrame = CFrame.new(x, y, z)
	a.Parent = parent
	return a
end

function SandKit.frame(at: any): CFrame
	return CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw or 0, 0)
end

-- Pieces (shared/IslandKit's shape) as parts at a frame: the parts, and each one's place in it. A
-- piece's tag is kept as the attribute "Tag". every: how many between breaths (nil: all at once).
export type Built = { part: BasePart, rest: CFrame, tag: string?, t: number, solid: boolean }
function SandKit.parts(list: { any }, frame: CFrame, parent: Instance, every: number?): { Built }
	local out: { Built } = {}
	local low = (require(script.Parent.Detail) :: any).low()
	for i, p in list do
		if low and p.lod == "fine" then
			continue
		end
		local part = Farmland.make(p, frame) :: BasePart
		part.CastShadow = false
		part.Parent = parent
		table.insert(out, { part = part, rest = frame:ToObjectSpace(part.CFrame), tag = p.tag, t = part.Transparency, solid = part.CanCollide })
		if every and i % every == 0 then
			task.wait()
			if not parent.Parent then
				break
			end
		end
	end
	return out
end
-- Moves built pieces to a new frame together.
function SandKit.shift(list: { Built }, frame: CFrame)
	local parts, cfs = {}, {}
	for i, b in list do
		parts[i], cfs[i] = b.part, frame * b.rest
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function SandKit.sparkle(part: BasePart, colour: string, rate: number?)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex(colour))
	e.LightEmission = 1
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(0.6, 0)
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Rate = rate or 6
	e.Speed = NumberRange.new(0.5, 1.8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = part
	return e
end
function SandKit.glow(part: BasePart, colour: string, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = Color3.fromHex(colour)
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
	return l
end

function SandKit.nameTag(parent: Instance, adornee: BasePart, name: string)
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(10, 1.2)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 90
	tag.Adornee = adornee
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Ui.HEAVY
	label.TextScaled = true
	label.Text = name
	label.TextColor3 = Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = label
	label.Parent = tag
	tag.Parent = parent
end

-- Stones that give way once stood on: they shake for `hold` seconds, drop, and come back.
local SHAKE_DROP = 0.55
export type Loose = { list: { Built }, frame: CFrame, hold: number, back: number, drop: number, t: number? }
function SandKit.loose(list: { Built }, frame: CFrame, hold: number, back: number, drop: number): Loose
	return { list = list, frame = frame, hold = hold, back = back, drop = drop, t = nil }
end
function SandKit.stepLoose(l: Loose, dt: number)
	local t = l.t
	if not t then
		return
	end
	local before = t
	local now = t + dt
	l.t = now
	if now < l.hold then
		local j = 0.05 + 0.16 * now / l.hold
		SandKit.shift(l.list, l.frame * CFrame.new((math.random() - 0.5) * j, -0.25 * now / l.hold, (math.random() - 0.5) * j))
	elseif now < l.hold + SHAKE_DROP then
		if before < l.hold then
			for _, b in l.list do
				b.part.CanCollide = false
			end
		end
		local k = (now - l.hold) / SHAKE_DROP
		SandKit.shift(l.list, l.frame * CFrame.new(0, -0.25 - k * k * l.drop, 0) * CFrame.Angles(k * 0.22, 0, k * 0.14))
		for _, b in l.list do
			b.part.Transparency = b.t + (1 - b.t) * k * k
		end
	elseif now >= l.hold + l.back then
		-- (Risen again, over half a second.)
		local k = math.min(1, (now - l.hold - l.back) / 0.5)
		local e = 1 - (1 - k) ^ 3
		SandKit.shift(l.list, l.frame * CFrame.new(0, -3 * (1 - e), 0))
		for _, b in l.list do
			b.part.Transparency = 1 + (b.t - 1) * e
		end
		if k >= 1 then
			for _, b in l.list do
				b.part.CanCollide = b.solid
				b.part.Transparency = b.t
			end
			l.t = nil
		end
	end
end
-- Whether a point (feet a little over it) stands on a pad { x, y (its top), z, yaw, w, d }.
function SandKit.over(h: any, p: Vector3, margin: number): boolean
	local up = p.Y - h.y
	if up <= 0 or up >= 5.5 then
		return false
	end
	local dx, dz = p.X - h.x, p.Z - h.z
	local c, s = math.cos(h.yaw or 0), math.sin(h.yaw or 0)
	local lx, lz = c * dx - s * dz, s * dx + c * dz
	return math.abs(lx) < h.w / 2 + margin and math.abs(lz) < h.d / 2 + margin
end

return SandKit
