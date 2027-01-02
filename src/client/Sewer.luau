--!strict
-- Under Velora on this player's screen (shared/Sewer has the layout, shared/SideQuests the
-- secret Side Quest "Down the Drain", server/SideQuests moves it on and pays it):
--
--   the drain on the city square's lawn (green mist, a rat, press E to climb down) and the manhole
--   lids over the ladders out;
--   down below: the dark rock round it all, the maze's cells near the player (built as you walk,
--   taken down behind you), its lamps, rats and chalk arrows, the three valves (turning as the
--   quest moves on), the ladders up, the flood gate and the lift in the heart, and Joe's Cistern
--   under it (client/RatJoe runs the fight there);
--   the light and echo of being underground (client/DayNight's indoor look, a sewer-pipe reverb).
--
-- Everything is built here, on this player's client, and only near them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Sewer")) :: any
local CaveShapes = require(Shared:WaitForChild("CaveShapes")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Ui = require(script.Parent.Ui) :: any
local DayNight = require(script.Parent.DayNight) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local RatJoe = require(script.Parent.RatJoe) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local BoneMeshes = require(script.Parent.BoneMeshes) :: any
local MineAir = require(script.Parent.MineAir) :: any
local Rats = require(script.Parent.Rats) :: any
local GusClient = require(script.Parent.GusPipes) :: any

local SewerClient = {}

local CELL_REACH = 100 -- studs: cells nearer than this are built (the fog closes in before it)
local BUILD_PER_TICK = 5 -- cells built a tick at most, so walking on never hitches
local SURFACE_REACH = 650 -- the drain and lids are drawn this near
local HALF_PI = math.pi / 2
local QUEST = "sewer"
-- The tunnels' brick roof is only ~8 studs over the walkways: up there the follow camera stays
-- this near (no squeezing against the roof), and a jump is this high (studs), enough to climb out
-- of the water channel (2.2) without the avatar's head banging the roof (Kegan, 2026-12-18).
local TUNNEL_CAM = 8
local TUNNEL_JUMP = 3
local NORMAL_JUMP_POWER = 50 -- server/Drive's on foot
local tunnelJumpPower = math.sqrt(2 * workspace.Gravity * TUNNEL_JUMP)
-- And the camera's tilt there: a steep look down lifted it into the roof, where Roblox's pop-in
-- pressed it right under the bricks behind the avatar's head (Studio check, 2026-12-18).
local TUNNEL_PITCH_DOWN, TUNNEL_PITCH_UP = math.rad(12), math.rad(20)
local ROOF_GAP = 1 -- studs the camera keeps under the roof
local inTunnels = false -- this player's avatar is up in the maze's tunnels (not the cistern)

-- Down there it's dark: a dim green-grey murk the lamps throw warm pools into, thick fog that
-- swallows the tunnel past a few cells. (setIndoor's exposure is in EV: below 0 is darker.)
local INDOOR = {
	ambient = Color3.fromHex("#2e3a35"),
	brightness = 0,
	exposure = -0.15,
	bloom = 0.75,
	-- (Over 1.35 it bloomed lamp-lit skin into glowing yellow hands and necks, Studio phone check
	-- 2026-12-21; neon bulbs and flames are far brighter and still glow. Roblox's default is 2.)
	threshold = 1.9,
	saturation = -0.08,
	contrast = 0.18,
	fog = Color3.fromHex("#08100c"),
	fogStart = 10,
	fogEnd = 88,
}
-- The lift room in the maze's heart is a big round hall: in the tunnels' thick fog its lift, ~46
-- studs from the door, stood black whatever the lamps did (2026-12-21 Studio check). The fog eases
-- back to this over the last HEART_EASE studs toward the room and in it.
local HEART_FOG_START, HEART_FOG_END = 40, 190
local HEART_EASE = 24
-- The tunnels' look as given to DayNight: INDOOR with its fog eased for the lift room.
local LOOK = table.clone(INDOOR)
-- Joe's Cistern: darker than before too, but the fight has to read: the big lamp and more air.
local ARENA_LIGHT = {
	ambient = Color3.fromHex("#2a3431"),
	brightness = 0,
	exposure = -0.05,
	bloom = 1.0,
	threshold = 1.7,
	saturation = 0,
	contrast = 0.15,
	fog = Color3.fromHex("#0a120f"),
	fogStart = 50,
	fogEnd = 260,
}

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

-- Lamps that flicker: { light, bulb, seed, base }.
local flickers: { { light: PointLight, bulb: BasePart, seed: number, base: number } } = {}
-- Scum floating down the channels: { part, middle, along (unit), len, l, spin }.
type Drifter = { part: BasePart, middle: Vector3, along: Vector3, len: number, l: number, turn: CFrame }
local drifters: { Drifter } = {}

-- Roblox's own particle pictures (no uploads needed).
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- Water dripping from the roof: a few thin drops falling from the part's volume.
local function drips(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Drips"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 1.6
	e.Lifetime = NumberRange.new(0.6, 0.62)
	e.Speed = NumberRange.new(0, 0)
	e.Acceleration = Vector3.new(0, -50, 0)
	e.Size = NumberSequence.new(0.09)
	e.Squash = NumberSequence.new(1.2)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.9, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#b9d3c6"))
	e.LightEmission = 0.4
	e.LightInfluence = 0.6
	e.Parent = part
end

-- Low mist hanging over the water: big, faint, slow puffs.
local function mist(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Mist"
	e.Texture = SMOKE
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 0.9
	e.Lifetime = NumberRange.new(7, 10)
	e.Speed = NumberRange.new(0.2, 0.5)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Drag = 0.6
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-8, 8)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(0.7, 0.88), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#5f7d6a"))
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Parent = part
end

-- A piece (shared/Sewer's world pieces) as a part in `parent`.
local function make(p: any, parent: Instance): BasePart
	-- A modelled skull or bone (client/BoneMeshes); a plain egg until its meshes are here.
	if p.s == "Mesh" then
		local m = BoneMeshes.make(p)
		if m then
			if CaveShapes.SHAPES[p.mesh] then
				m.Material = material(p.m)
			end
			m.Parent = parent
			return m
		end
	end
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" then
			q.Shape = Enum.PartType.Ball
		end
		part = q
	end
	part.Name = p.n or "Piece"
	part.Anchored = true
	part.Size = Vector3.new(p.w, p.h, p.d)
	part.CFrame = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	-- Walls the camera must stop at (so it never swings out through the rock).
	part.CanQuery = p.solid == true or p.wall == true
	part.CanTouch = false
	part.CastShadow = p.shadow == true
	if p.t then
		part.Transparency = p.t
	end
	-- (Bone ends and sculpted pieces whose meshes aren't here: nothing, never an egg.)
	if p.s == "Mesh" and (string.sub(p.mesh or "", 1, 4) == "bank" or CaveShapes.SHAPES[p.mesh] ~= nil) then
		part.Transparency = 1
	end
	if p.refl then
		part.Reflectance = p.refl
	end
	if p.s == "Egg" or p.s == "Mesh" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	if p.text then
		-- Spray paint, Gus's pages, the Water Works plates.
		local gui = Instance.new("SurfaceGui")
		gui.Face = (Enum.NormalId :: any)[p.textFace or "Front"]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.6
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = p.text
		label.TextScaled = true
		label.TextWrapped = true
		label.Rotation = p.textRot or 0
		label.TextColor3 = Color3.fromHex(p.tc or "#ffffff")
		-- (serif: the Catacombs' carved letters, as client/Catacombs FONTS.)
		label.FontFace = if p.font == "hand" then Font.fromEnum(Enum.Font.PermanentMarker) elseif p.font == "serif" then Font.fromEnum(Enum.Font.Fondamento) else Ui.TITLE
		-- A clear margin round the words for the face they're on, and the capitals in its middle
		-- (shared/SignText; tools/check/signtext.mjs lays every one out).
		local fw, fh = SignText.face(p.w, p.h, p.d, p.textFace)
		SignText.pad(label, fw * gui.PixelsPerStud, fh * gui.PixelsPerStud)
		label.Parent = gui
		gui.Parent = part
		SignText.centre(label)
	end
	if p.lamp then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromHex(p.lamp.colour)
		light.Range = p.lamp.range
		light.Brightness = p.lamp.brightness
		light.Shadows = false
		light.Parent = part
		if p.lamp.flicker then
			table.insert(flickers, { light = light, bulb = part, seed = math.random() * 100, base = p.lamp.brightness })
		end
	end
	if p.fx == "drip" then
		part.CanQuery = false
		drips(part)
	elseif p.fx == "mist" then
		part.CanQuery = false
		mist(part)
	end
	if p.drift then
		-- (Its l along the tunnel: the frame's l axis is the part's own z before its roll.)
		local along = (CFrame.Angles(0, p.ry or 0, 0) * Vector3.zAxis).Unit
		table.insert(drifters, {
			part = part,
			middle = part.CFrame.Position - along * p.drift.l,
			along = along,
			len = p.drift.len,
			l = p.drift.l,
			turn = part.CFrame - part.CFrame.Position,
		})
	end
	part.Parent = parent
	return part
end
SewerClient.make = make

-- A plain part (for the models built here), not solid unless asked.
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: string, mat: string?, shape: Enum.PartType?, solid: boolean?): Part
	local q = Instance.new("Part")
	q.Name = name
	q.Anchored = true
	q.Size = size
	q.CFrame = cf
	q.Color = Color3.fromHex(colour)
	q.Material = material(mat)
	q.TopSurface = Enum.SurfaceType.Smooth
	q.BottomSurface = Enum.SurfaceType.Smooth
	q.CanCollide = solid == true
	q.CanQuery = solid == true
	q.CanTouch = false
	q.CastShadow = false
	if shape then
		q.Shape = shape
	end
	q.Parent = parent
	return q
end
SewerClient.part = part

-- A caged wall lamp: an iron arm out of the wall at `cf` (+Z points back to the wall, `reach`
-- studs away), a hood, a frosted globe round a small glowing bulb, a cage banded round its
-- middle down to a foot. Returns the bulb (its light goes on it). Every piece rests on the next.
-- (Kegan, 2026-12-21: lamps were bare neon balls in mid-air, blowing out to glaring discs.)
local function cagedLamp(parent: Instance, cf: CFrame, colour: string, reach: number, scale: number?): Part
	local s = scale or 1
	local function v(x: number, y: number, z: number): Vector3
		return Vector3.new(x * s, y * s, z * s)
	end
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x * s, y * s, z * s)
	end
	local iron = "#2f3436"
	local up = CFrame.Angles(0, 0, math.pi / 2)
	part(parent, "LampArm", Vector3.new(0.3 * s, 0.3 * s, reach), cf * CFrame.new(0, 1.05 * s, reach / 2), iron, "Metal")
	part(parent, "LampPlate", v(0.9, 1.3, 0.2), cf * CFrame.new(0, 1.0 * s, reach - 0.1 * s), iron, "Metal")
	part(parent, "LampHood", v(0.24, 1.6, 1.6), at(0, 0.72, 0) * up, iron, "Metal", Enum.PartType.Cylinder)
	part(parent, "LampHoodTop", v(0.24, 1.0, 1.0), at(0, 0.94, 0) * up, iron, "Metal", Enum.PartType.Cylinder)
	local globe = part(parent, "LampGlobe", v(0.9, 0.9, 0.9), cf, colour, "Glass", Enum.PartType.Ball)
	globe.Transparency = 0.45
	local bulb = part(parent, "Bulb", v(0.4, 0.4, 0.4), at(0, 0.05, 0), colour, "Neon", Enum.PartType.Ball)
	local R = 0.66
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		part(parent, "LampGuard", v(0.1, 1.32, 0.1), at(math.cos(a) * R, -0.02, math.sin(a) * R), iron, "Metal")
		local b = k * math.pi / 2
		part(parent, "LampBand", v(0.08, 0.08, R * math.sqrt(2) + 0.1), cf * CFrame.Angles(0, b, 0) * CFrame.new(R / math.sqrt(2) * s, -0.05 * s, 0), iron, "Metal")
	end
	part(parent, "LampFoot", v(0.12, R * 2 + 0.12, R * 2 + 0.12), at(0, -0.7, 0) * up, iron, "Metal", Enum.PartType.Cylinder)
	return bulb
end
SewerClient.cagedLamp = cagedLamp

-- A sign's text on a part's front face.
local function sign(p: BasePart, text: string, colour: string?, face: Enum.NormalId?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.4
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex(colour or "#ffffff")
	label.FontFace = Ui.TITLE
	-- (The dark outline only round light letters: round dark ones, like the yellow FLOOD GATE
	-- plate's, it ran the letters together.)
	local c = label.TextColor3
	local fw, fh = SignText.face(p.Size.X, p.Size.Y, p.Size.Z, gui.Face.Name)
	fw, fh = fw * gui.PixelsPerStud, fh * gui.PixelsPerStud
	local line = 0
	if c.R * 0.3 + c.G * 0.59 + c.B * 0.11 > 0.35 then
		line = SignText.outline(fh, 4)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = line
		stroke.Color = Color3.fromHex("#0d1b2a")
		stroke.Parent = label
	end
	-- A clear margin round the words and their outline: without it GOING DOWN wrapped onto two
	-- lines that touched the board's top and bottom (tools/check/signtext.mjs lays them out).
	SignText.pad(label, fw, fh, nil, line)
	label.Parent = gui
	gui.Parent = p
	-- (Words centred on the plate: Luckiest Guy's line box sits them high. Kegan's rule.)
	SignText.centre(label)
	return label
end
SewerClient.sign = sign

-- City-frame CFrame at world (x, y, z) facing city yaw `turn` (0: +v).
local function at(x: number, y: number, z: number, ry: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, ry or 0, 0)
end

-- A prompt on a part: E (or a tap) on foot only.
local function prompt(parent: BasePart, action: string, object: string, onUse: () -> ()): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = object
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.HoldDuration = 0.25
	pr.MaxActivationDistance = 10
	pr.RequiresLineOfSight = false
	pr.Triggered:Connect(function()
		if CarDrive.isActive() then
			return
		end
		onUse()
	end)
	pr.Parent = parent
	return pr
end
SewerClient.prompt = prompt

-- ---- Screen: a fade for climbing, a hint line ----------------------------------------------------

local fade: Frame? = nil
local hint: TextLabel? = nil
local hintText = ""
local function screen()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Sewer"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	local f = Instance.new("Frame")
	f.Name = "Fade"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	fade = f
	local h = Ui.text({ Name = "Hint", Text = "", TextSize = 20, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(300, 40), BackgroundColor3 = Color3.fromHex("#13294b"), BackgroundTransparency = 0.12, Visible = false, Parent = gui })
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = h
	Ui.corner(20).Parent = h
	hint = h
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- Shows a short line low on the screen for a few seconds (the same line again just keeps it up).
local function say(text: string, secs: number?)
	local h = hint
	if not h then
		return
	end
	if hintText ~= text then
		hintText = text
		h.Text = text
		-- One line where it fits; a long one (Rat Joe's "Flooded out!...") wraps onto two lines
		-- rather than running out of the pill, kept clear of a phone's jump and drive buttons.
		local cam = workspace.CurrentCamera
		local screenW = if cam and cam.ViewportSize.X > 2 then cam.ViewportSize.X else 1280
		local maxW = math.max(math.min(560, screenW - 220), 240)
		local want = Ui.textWidth(text, 20) + 44
		h.Size = UDim2.fromOffset(math.min(want, maxW), if want > maxW then 64 else 40)
		h.Visible = true
	end
	local mine = os.clock()
	h:SetAttribute("Until", mine)
	task.delay(secs or 3, function()
		if h:GetAttribute("Until") == mine then
			h.Visible = false
			hintText = ""
		end
	end)
end
SewerClient.say = say

-- Fades to black, moves the character to `cf`, fades back.
local moving = false
local announced = false

local function travel(cf: CFrame, sound: string?)
	local player = Players.LocalPlayer
	local character = player.Character
	local f = fade
	if moving or not character or not f then
		return
	end
	moving = true
	TweenService:Create(f, TweenInfo.new(0.35), { BackgroundTransparency = 0 }):Play()
	if sound then
		Sfx.play(sound, { volume = 0.7 })
	end
	task.wait(0.4)
	character:PivotTo(cf + Vector3.new(0, 3, 0))
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
	task.wait(0.35)
	TweenService:Create(f, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	moving = false
end
SewerClient.travel = travel

-- ---- The quest's step ---------------------------------------------------------------------------

local step = 0 -- the "sewer" quest's step: 0 not found, 1 never (found starts at 2), 2..4 at valve
-- step - 1, 5 at the vault (all valves turned), 99 done
local listeners: { (number, number) -> () } = {}
local function readStep(): number
	local raw = Players.LocalPlayer:GetAttribute("SideQuests")
	local p = Quests.decode(if type(raw) == "string" then raw else nil)
	return p[QUEST] or 0
end
function SewerClient.step(): number
	return step
end
function SewerClient.onStep(fn: (number, number) -> ())
	table.insert(listeners, fn)
end
-- Valves turned so far (0..3).
local function turned(s: number): number
	if s >= Quests.DONE then
		return 3
	end
	return math.clamp(s - 2, 0, 3)
end
SewerClient.turned = turned

-- ---- The surface: the drain and the lids --------------------------------------------------------

local function drain(parent: Instance)
	local g = Layout.GRATE
	local base = at(g.x, g.y, g.z, Metro.YAW + math.pi / 4)
	local m = Instance.new("Model")
	m.Name = "Drain"
	-- Flush with the lawn (Kegan, 2026-12-14: it sat up above the ground): a low stone rim, and the
	-- dark hole, the glow and the grate laid just over the lawn's top, as the lawn is solid under it.
	for _, s in { { 0, 3.1, 6.8, 0.6 }, { 0, -3.1, 6.8, 0.6 }, { 3.1, 0, 0.6, 5.6 }, { -3.1, 0, 0.6, 5.6 } } do
		part(m, "Kerb", Vector3.new(s[3], 0.24, s[4]), base * CFrame.new(s[1], 0.12, s[2]), "#8d8a83", "Concrete")
	end
	part(m, "Stain", Vector3.new(7.6, 0.02, 7.6), base * CFrame.new(0, 0.01, 0), "#5b4a33", "Ground")
	part(m, "Pit", Vector3.new(5.6, 0.02, 5.6), base * CFrame.new(0, 0.04, 0), "#030505", "SmoothPlastic")
	part(m, "Frame", Vector3.new(5.8, 0.1, 0.4), base * CFrame.new(0, 0.1, 2.7), "#3b3631", "CorrodedMetal")
	part(m, "Frame", Vector3.new(5.8, 0.1, 0.4), base * CFrame.new(0, 0.1, -2.7), "#3b3631", "CorrodedMetal")
	for k = -2, 2 do
		part(m, "Bar", Vector3.new(0.32, 0.12, 5.2), base * CFrame.new(k * 1.1, 0.12, 0), "#4a403a", "CorrodedMetal")
	end
	-- One bar bent up: the way in.
	part(m, "BentBar", Vector3.new(0.32, 0.12, 3.0), base * CFrame.new(1.6, 0.6, 1.6) * CFrame.Angles(0.45, 0, 0.1), "#4a403a", "CorrodedMetal")
	-- Green mist rising and a faint glow from below.
	local glow = part(m, "Glow", Vector3.new(4, 0.02, 4), base * CFrame.new(0, 0.065, 0), "#3fe0a0", "Neon")
	glow.Transparency = 0.8
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#5fd6a6")
	light.Range = 14
	light.Brightness = 1.2
	light.Parent = glow
	local mist = Instance.new("ParticleEmitter")
	mist.Texture = SMOKE
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-15, 15)
	mist.Rate = 7
	mist.Lifetime = NumberRange.new(2.5, 4)
	mist.Speed = NumberRange.new(1.2, 2.4)
	mist.SpreadAngle = Vector2.new(18, 18)
	mist.EmissionDirection = Enum.NormalId.Top
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 5) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.4, 0.75), NumberSequenceKeypoint.new(1, 1) })
	mist.Color = ColorSequence.new(Color3.fromHex("#8fe8c0"))
	mist.LightEmission = 0.2
	mist.Drag = 1.5
	mist.Parent = glow
	local pr = prompt(glow, "Climb down", "Drain", function()
		local a = Layout.ARRIVE
		local look = Layout.ARRIVE_LOOK
		travel(CFrame.lookAt(Vector3.new(a.x, a.y, a.z), Vector3.new(look.x, a.y, look.z)), "arcade-splash")
		-- The first time down: the big arrival banner the cities get, in its secret look
		-- (client/PlaceBanner, from "Guide players to the new places"; skipped if it isn't there).
		if not announced then
			announced = true
			task.delay(1.2, function()
				local banner = script.Parent:FindFirstChild("PlaceBanner")
				if banner and banner:IsA("ModuleScript") then
					pcall(function()
						(require :: any)(banner).show("UNDER VELORA", "Find the three valves", nil, true)
					end)
				end
			end)
		end
	end)
	pr.MaxActivationDistance = 9
	m.Parent = parent
end

-- A manhole lid: iron, with a raised cross-hatch and a rim.
local function lid(parent: Instance, x: number, y: number, z: number)
	local base = at(x, y, z, Metro.YAW)
	-- Laid on the sidewalk (y: its top), a hair proud of it like a real one.
	part(parent, "Rim", Vector3.new(0.06, 4.0, 4.0), base * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, HALF_PI), "#5c5f62", "Metal", Enum.PartType.Cylinder)
	part(parent, "Lid", Vector3.new(0.08, 3.6, 3.6), base * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, HALF_PI), "#3a3d40", "Metal", Enum.PartType.Cylinder)
	for k = -1, 1 do
		part(parent, "Ridge", Vector3.new(0.2, 0.04, 2.8 - math.abs(k) * 0.8), base * CFrame.new(k * 0.8, 0.1, 0), "#4b4f53", "Metal")
		part(parent, "Ridge", Vector3.new(2.8 - math.abs(k) * 0.8, 0.04, 0.2), base * CFrame.new(0, 0.1, k * 0.8), "#4b4f53", "Metal")
	end
end

-- ---- Ladders ------------------------------------------------------------------------------------

-- An iron ladder up a wall from the floor to the roof, at (x, z) facing `ry`, with a manhole above.
local function ladder(parent: Instance, x: number, y: number, z: number, ry: number, top: number, label: string, onUse: () -> ())
	local base = at(x, y, z, ry)
	for _, s in { -0.9, 0.9 } do
		part(parent, "Rail", Vector3.new(0.22, top + 0.5, 0.22), base * CFrame.new(s, top / 2, 0), "#5a5048", "CorrodedMetal")
	end
	local n = math.floor(top / 1.1)
	for k = 1, n do
		part(parent, "Rung", Vector3.new(1.8, 0.14, 0.14), base * CFrame.new(0, k * 1.1 - 0.4, 0), "#6a5e55", "CorrodedMetal")
	end
	for _, h in { 2, top - 1.5 } do
		part(parent, "Bracket", Vector3.new(2.2, 0.2, 0.9), base * CFrame.new(0, h, -0.5), "#3b3631", "Metal")
	end
	-- Daylight through the lid's holes above.
	local hole = part(parent, "Shaft", Vector3.new(0.3, 3.4, 3.4), base * CFrame.new(0, top + 0.25, 0.3) * CFrame.Angles(0, 0, HALF_PI), "#0a0d0c", "SmoothPlastic", Enum.PartType.Cylinder)
	for k = -1, 1 do
		local slit = part(parent, "Light", Vector3.new(0.32, 0.25, 0.25), base * CFrame.new(k * 0.7, top + 0.22, 0.3), "#fff3c4", "Neon")
		slit.Transparency = 0.1
	end
	local beam = part(parent, "Beam", Vector3.new(2.6, top, 2.6), base * CFrame.new(0, top / 2, 0.6), "#fff3c4", "Neon")
	beam.Transparency = 0.94
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#ffe9b0")
	light.Range = 12
	light.Brightness = 0.8
	light.Parent = hole
	local grip = part(parent, "Grip", Vector3.new(2, 4, 0.6), base * CFrame.new(0, 3, 0.1), "#000000")
	grip.Transparency = 1
	prompt(grip, "Climb up", label, onUse)
end

-- ---- Valves -------------------------------------------------------------------------------------

type ValveModel = {
	wheel: { BasePart },
	offsets: { CFrame },
	hub: CFrame,
	lamp: BasePart,
	light: PointLight,
	needle: BasePart,
	dial: CFrame,
	spray: { ParticleEmitter },
	prompt: ProximityPrompt?,
	k: number,
	spin: number,
	turning: number,
	held: boolean,
	pressure: number,
	done: boolean,
}
local valves: { [number]: ValveModel } = {}

local NUMERALS = { "I", "II", "III" }
local turnValve: (number) -> () = function() end -- (asks the server; set in start)

-- A sculpted piece (shared/CaveShapes) at cf, its size w by h by d; nil until its mesh is here.
local function sculpted(parent: Instance, name: string, mesh: string, size: Vector3, cf: CFrame, colour: string, mat: string): BasePart?
	local m = BoneMeshes.make({ n = name, s = "Mesh", mesh = mesh, x = 0, y = 0, z = 0, w = size.X, h = size.Y, d = size.Z, c = colour }) :: BasePart?
	if m then
		m.CFrame = cf * m.CFrame
		m.Material = material(mat)
		m.Parent = parent
	end
	return m
end

-- A fine spray of water out of the part's front, off until `Enabled`.
local function spray(p: BasePart, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Spray"
	e.Texture = SMOKE
	e.Enabled = false
	e.Rate = rate
	e.EmissionDirection = Enum.NormalId.Back
	e.Lifetime = NumberRange.new(0.5, 0.8)
	e.Speed = NumberRange.new(7, 11)
	e.SpreadAngle = Vector2.new(16, 16)
	e.Acceleration = Vector3.new(0, -24, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.95) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#a9c9bf"))
	e.LightInfluence = 0.8
	e.Parent = p
	return e
end

-- Where a gauge's needle points: pressure 1 (in the red, top right) down to 0 (the green).
local function needleAt(vm: ValveModel): CFrame
	return vm.dial * CFrame.Angles(0, 0, math.rad(125 - 250 * vm.pressure)) * CFrame.new(0, 0.34, 0)
end

local function valve(parent: Instance, k: number, v: any)
	local face = at(v.wx, Layout.FLOOR, v.wz, v.ry)
	-- (face's +z points out of the wall into the room.)
	-- (The end wall's face is 1.1 behind this frame's origin.) A thick main along the wall, an
	-- iron valve body in it between bolted flanges, the stem out toward the room.
	local rust = "#7a4a2a"
	part(parent, "Main", Vector3.new(14.4, 1.8, 1.8), face * CFrame.new(0, 3.6, -0.15), rust, "CorrodedMetal", Enum.PartType.Cylinder)
	part(parent, "Body", Vector3.new(2.5, 2.7, 2.7), face * CFrame.new(0, 3.6, -0.15), "#8a3a2a", "Metal", Enum.PartType.Cylinder)
	part(parent, "Bonnet", Vector3.new(1.3, 1.7, 1.7), face * CFrame.new(0, 3.6, 1.2) * CFrame.Angles(0, HALF_PI, 0), "#6e2e22", "Metal", Enum.PartType.Cylinder)
	sculpted(parent, "Flange", "flange", Vector3.new(0.5, 2.2, 2.2), face * CFrame.new(0, 3.6, 1.55) * CFrame.Angles(0, HALF_PI, 0), "#5a3328", "Metal")
	for _, s in { -1, 1 } do
		local f = face * CFrame.new(s * 1.5, 3.6, -0.15)
		if not sculpted(parent, "Flange", "flange", Vector3.new(0.7, 3.1, 3.1), f, "#6b4032", "Metal") then
			part(parent, "Flange", Vector3.new(0.4, 3.0, 3.0), f, "#5a3328", "Metal", Enum.PartType.Cylinder)
		end
		-- Wall clamps holding the main.
		part(parent, "Clamp", Vector3.new(0.5, 2.2, 0.4), face * CFrame.new(s * 5.2, 3.6, 0.72), "#2f3436", "Metal")
		for _, e in { -1, 1 } do
			part(parent, "ClampEar", Vector3.new(0.5, 0.3, 1.7), face * CFrame.new(s * 5.2, 3.6 + e * 1.05, -0.1), "#2f3436", "Metal")
		end
	end
	part(parent, "Stem", Vector3.new(1.0, 0.5, 0.5), face * CFrame.new(0, 3.6, 2.1) * CFrame.Angles(0, HALF_PI, 0), "#6b6f72", "Metal", Enum.PartType.Cylinder)
	-- The wheel: a round handwheel on the stem (a ring of short bars until its mesh is here).
	local hub = face * CFrame.new(0, 3.6, 2.5)
	local wheel: { BasePart } = {}
	local offsets: { CFrame } = {}
	local colour = "#c0392b"
	local R = 1.9
	local about = CFrame.Angles(0, math.pi, 0)
	local round = sculpted(parent, "Wheel", "wheel", Vector3.new(R * 2.19, R * 2.17, 0.55), hub * about, colour, "Metal")
	if round then
		table.insert(wheel, round)
		table.insert(offsets, hub:Inverse() * round.CFrame)
	else
		for s = 0, 13 do
			local a = s / 14 * math.pi * 2
			local off = CFrame.Angles(0, 0, a) * CFrame.new(R, 0, 0)
			table.insert(wheel, part(parent, "Rim", Vector3.new(0.34, 2 * R * math.sin(math.pi / 14) + 0.22, 0.34), hub * off, colour, "Metal"))
			table.insert(offsets, off)
		end
		for s = 0, 2 do
			local off = CFrame.Angles(0, 0, s * math.pi / 3)
			table.insert(wheel, part(parent, "Spoke", Vector3.new(2 * R, 0.24, 0.24), hub * off, colour, "Metal"))
			table.insert(offsets, off)
		end
	end
	local cap = CFrame.new(0, 0, 0.16) * CFrame.Angles(0, HALF_PI, 0)
	table.insert(wheel, part(parent, "Hub", Vector3.new(0.5, 0.8, 0.8), hub * cap, "#e0b040", "Metal", Enum.PartType.Cylinder))
	table.insert(offsets, cap)
	-- A brass plate with its number, and a lamp: red until it's turned, then green.
	part(parent, "PlateBack", Vector3.new(4.0, 1.4, 0.12), face * CFrame.new(0.4, 6.95, -1.02), "#8a6a2c", "Metal")
	local plate = part(parent, "Plate", Vector3.new(3.7, 1.1, 0.15), face * CFrame.new(0.4, 6.95, -0.95), "#3a2a12", "Metal")
	sign(plate, `VALVE {NUMERALS[k]}`, "#ffe2a0", Enum.NormalId.Back)
	part(parent, "LampBase", Vector3.new(0.4, 1.1, 1.1), face * CFrame.new(-2.4, 7.25, -0.9) * CFrame.Angles(0, HALF_PI, 0), "#2f3436", "Metal", Enum.PartType.Cylinder)
	local lamp = part(parent, "Lamp", Vector3.new(0.7, 0.7, 0.7), face * CFrame.new(-2.4, 7.25, -0.6), "#ff3b30", "Neon", Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Range = 10
	light.Brightness = 1.2
	light.Color = Color3.fromHex("#ff3b30")
	light.Parent = lamp
	-- A pressure gauge on a short riser off the main: brass case, pale face, the red and green
	-- marks at either end of its swing, the needle.
	local gx, gy = -3.3, 5.7
	part(parent, "GaugeRiser", Vector3.new(1.0, 0.36, 0.36), face * CFrame.new(gx, 4.8, -0.1) * CFrame.Angles(0, 0, HALF_PI), "#8a6a2c", "Metal", Enum.PartType.Cylinder)
	part(parent, "GaugeCase", Vector3.new(0.5, 1.7, 1.7), face * CFrame.new(gx, gy, -0.1) * CFrame.Angles(0, HALF_PI, 0), "#a8843a", "Metal", Enum.PartType.Cylinder)
	part(parent, "GaugeFace", Vector3.new(0.06, 1.44, 1.44), face * CFrame.new(gx, gy, 0.16) * CFrame.Angles(0, HALF_PI, 0), "#d9d2b8", "SmoothPlastic", Enum.PartType.Cylinder)
	local dial = face * CFrame.new(gx, gy, 0.22)
	for q = 0, 6 do
		local p = part(parent, "GaugeMark", Vector3.new(0.09, 0.2, 0.03), dial * CFrame.Angles(0, 0, math.rad(125 - 250 * q / 6)) * CFrame.new(0, 0.56, -0.02), if q >= 5 then "#c0281c" elseif q <= 1 then "#2b8a46" else "#3a3428", "SmoothPlastic")
		p.CastShadow = false
	end
	local needle = part(parent, "GaugeNeedle", Vector3.new(0.08, 0.86, 0.04), dial, "#8e1a12", "SmoothPlastic")
	part(parent, "GaugePin", Vector3.new(0.1, 0.2, 0.2), dial * CFrame.new(0, 0, 0.02) * CFrame.Angles(0, HALF_PI, 0), "#2a2418", "Metal", Enum.PartType.Cylinder)
	-- An outlet low on the wall where the held-back water rushes away as the wheel turns.
	part(parent, "Outlet", Vector3.new(1.0, 1.2, 1.2), face * CFrame.new(3.4, 1.5, -0.7) * CFrame.Angles(0, HALF_PI, 0), rust, "CorrodedMetal", Enum.PartType.Cylinder)
	local mouth = part(parent, "OutletMouth", Vector3.new(0.9, 0.9, 0.1), face * CFrame.new(3.4, 1.5, -0.2), "#080a09", "SmoothPlastic")
	mouth.Shape = Enum.PartType.Ball
	mouth.Size = Vector3.new(0.9, 0.9, 0.9)
	mouth.CFrame = face * CFrame.new(3.4, 1.5, -0.55)
	part(parent, "OutletPipe", Vector3.new(1.4, 0.8, 0.8), face * CFrame.new(3.4, 2.5, -0.7) * CFrame.Angles(0, 0, HALF_PI), rust, "CorrodedMetal", Enum.PartType.Cylinder)
	local vm: ValveModel = {
		wheel = wheel,
		offsets = offsets,
		hub = hub,
		lamp = lamp,
		light = light,
		needle = needle,
		dial = dial,
		spray = { spray(mouth, 42) },
		prompt = nil,
		k = k,
		spin = 0,
		turning = 0,
		held = false,
		pressure = 1,
		done = false,
	}
	needle.CFrame = needleAt(vm)
	-- Hold E (or the button) and the wheel turns with you; let go and it slips back.
	local grip = part(parent, "WheelGrip", Vector3.new(3.6, 3.6, 0.6), hub, "#000000")
	grip.Transparency = 1
	local pr = prompt(grip, "Turn", `Valve {NUMERALS[k]}`, function()
		vm.held = false
		turnValve(k)
	end)
	pr.HoldDuration = 1.4
	pr.PromptButtonHoldBegan:Connect(function()
		vm.held = true
		Sfx.play("arcade-wrench", { volume = 0.35, speed = 0.8 })
	end)
	pr.PromptButtonHoldEnded:Connect(function()
		vm.held = false
	end)
	vm.prompt = pr
	valves[k] = vm
end

-- A valve as the quest stands: turned (green, gauge at rest), or waiting, and only the next one
-- in order has its "Turn" prompt.
local function showValve(vm: ValveModel, s: number)
	local done = turned(s) >= vm.k
	local c = Color3.fromHex(if done then "#3fe07a" else "#ff3b30")
	vm.lamp.Color = c
	vm.light.Color = c
	vm.done = done
	local pr = vm.prompt
	if pr then
		pr.Enabled = s < Quests.DONE and turned(s) + 1 == vm.k
	end
end

-- Each frame for a built valve: the wheel under the player's hands, the needle falling, the water.
local function stepValve(vm: ValveModel, dt: number)
	local rest = if vm.done then 0 else 1
	local goal = if vm.held then 0.35 else rest
	local was = vm.pressure
	vm.pressure += math.clamp(goal - vm.pressure, -dt * 0.55, dt * 0.9)
	if vm.pressure < 1 and vm.pressure > 0.02 and not vm.done then
		vm.spin += (was - vm.pressure) * 9
	end
	if vm.turning > 0 then
		vm.turning -= dt
		vm.spin += dt * 4.5 * math.clamp(vm.turning, 0, 1)
	end
	for _, e in vm.spray do
		e.Enabled = vm.held or vm.turning > 0
	end
	if was ~= vm.pressure or vm.turning > 0 then
		for k, p in vm.wheel do
			p.CFrame = vm.hub * CFrame.Angles(0, 0, vm.spin) * vm.offsets[k]
		end
		vm.needle.CFrame = needleAt(vm)
	end
end

-- ---- The heart: flood gate, lift room -----------------------------------------------------------

local gate: { bars: { BasePart }, home: { CFrame }, water: { BasePart }, wet: { CFrame }, lamps: { BasePart }, open: boolean }? = nil
local liftSign: TextLabel? = nil
local liftSignBack: TextLabel? = nil
local liftPrompt: ProximityPrompt? = nil

local function heart(parent: Instance)
	local c = Layout.LIFT
	local R = Layout.HEART_R
	local H = 22
	local base = at(c.x, Layout.FLOOR, c.z, Metro.YAW)
	-- (base's +z is city +v: the door from cell (5, 3) is that way.)
	part(parent, "Floor", Vector3.new(2.4, R * 2 + 2, R * 2 + 2), base * CFrame.new(0, -1.2, 0) * CFrame.Angles(0, 0, HALF_PI), "#4b5557", "Slate", Enum.PartType.Cylinder, true)
	local ceiling = part(parent, "Ceiling", Vector3.new(1.4, R * 2 + 2, R * 2 + 2), base * CFrame.new(0, H + 0.7, 0) * CFrame.Angles(0, 0, HALF_PI), "#4a3a30", "Brick", Enum.PartType.Cylinder, true)
	ceiling.CanQuery = true
	-- The round wall, open at the door.
	local n = 36
	local panel = 2 * (R + 0.6) * math.tan(math.pi / n) + 0.25
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi * 2
		local dx, dz = math.sin(a), math.cos(a)
		if dz > 0.985 then
			continue -- the door (city +v)
		end
		local p = part(parent, "Wall", Vector3.new(panel, H + 2.4, 1.2), base * CFrame.new(dx * (R + 0.6), H / 2 - 1.2, dz * (R + 0.6)) * CFrame.Angles(0, a, 0), if k % 2 == 0 then "#6e5a48" else "#66523f", "Brick", nil, true)
		p.CanQuery = true
		-- Stone ribs up the wall to the ceiling every third panel.
		if k % 3 == 0 then
			part(parent, "Rib", Vector3.new(1.4, H, 1.0), base * CFrame.new(dx * (R - 0.1), H / 2, dz * (R - 0.1)) * CFrame.Angles(0, a, 0), "#4b5557", "Slate")
			part(parent, "Beam", Vector3.new(1.2, 1.0, R), base * CFrame.new(dx * R / 2, H - 0.5, dz * R / 2) * CFrame.Angles(0, a, 0), "#4b5557", "Slate")
		end
	end
	-- A blind brick arch in each bay between the ribs (not over the door; deep, as the round wall
	-- comes in 1.3 studs by its feet).
	-- (Not the one beside the door: its foot stood in the doorway, Studio check 2027-01-02.)
	for k = 1, 10 do
		local a = math.rad(20 + k * 30)
		local wall = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, R - 0.1)
		sculpted(parent, "WallArch", "archring", Vector3.new(22.4, 11.1, 3.0), wall * CFrame.new(0, 6.5 + 5.6, -0.6), "#8a7058", "Brick")
		for _, e in { -1, 1 } do
			part(parent, "ArchFoot", Vector3.new(1.2, 6.6, 1.8), wall * CFrame.new(e * 10.7, 3.3, -1.3), "#7a624c", "Brick")
		end
	end
	-- The floor: a drain running round the room under grates, a paved middle with its joints running
	-- out from the lift, and puddles the flood left.
	local flat = CFrame.Angles(0, 0, HALF_PI)
	local function disc(name: string, wide: number, top: number, colour: string, material: string)
		part(parent, name, Vector3.new(0.3, wide * 2, wide * 2), base * CFrame.new(0, top - 0.15, 0) * flat, colour, material, Enum.PartType.Cylinder)
	end
	disc("Paving", R * 0.66 - 0.7, 0.12, "#565a54", "Cobblestone")
	-- (The drain in straight lengths of kerb and grate: as big discs its edges came out in a few
	-- flat sides, a rough black band. Every other length a hair lower, so their ends don't flicker.)
	local lengths = 24
	local chord = 2 * math.pi * (R * 0.66 - 1.3) / lengths
	for k = 0, lengths - 1 do
		local at = base * CFrame.Angles(0, k / lengths * math.pi * 2, 0) * CFrame.new(0, -(k % 2) * 0.015, R * 0.66 - 1.3)
		part(parent, "DrainKerb", Vector3.new(chord + 0.3, 0.3, 2.6), at * CFrame.new(0, 0.05, 0), "#6a6c66", "Concrete")
		part(parent, "DrainGrate", Vector3.new(chord - 0.25, 0.06, 1.4), at * CFrame.new(0, 0.21, 0), "#3d4447", "DiamondPlate")
	end
	for k = 0, 11 do
		local turn = base * CFrame.Angles(0, (k + 0.5) / 12 * math.pi * 2, 0)
		local from, to = 7.4, R * 0.66 - 2.65
		part(parent, "Joint", Vector3.new(0.3, 0.06, to - from), turn * CFrame.new(0, 0.12, (from + to) / 2), "#454944", "Slate")
	end
	for k, a in { 0.4, 1.7, 3.1, 4.5, 5.6 } do
		local wide = 4 + (k * 1.7) % 3
		part(parent, "Puddle", Vector3.new(0.06, wide, wide), base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.05, R * (if k % 2 == 0 then 0.78 else 0.8)) * flat, "#1d2b27", "Glass", Enum.PartType.Cylinder)
	end
	-- What floats in on a flood, left round the walls: oil drums, a tyre, fallen brick.
	for k, a in { 0.95, 2.5, 4.05, 5.1 } do
		local spot = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, R - 5.5) * CFrame.Angles(0, k * 1.3, 0)
		sculpted(parent, "Barrel", "drum", Vector3.new(2.6, 3.8, 2.6), spot * CFrame.new(0, 1.9, 0), if k % 2 == 0 then "#9a4431" else "#3a6b46", "CorrodedMetal")
		sculpted(parent, "Barrel", "drum", Vector3.new(2.5, 3.6, 2.5), spot * CFrame.new(0.4, 1.24, 2.7) * CFrame.Angles(0, 0.3, 0) * CFrame.Angles(0, 0, HALF_PI), if k % 2 == 0 then "#4a5a63" else "#9a6a2c", "CorrodedMetal")
		sculpted(parent, "Tyre", "tyre", Vector3.new(2.7, 0.76, 2.7), spot * CFrame.new(-2.9, 0.38, 0.8), "#1d1d1e", "Rubber")
		sculpted(parent, "Rubble", "rubbleA", Vector3.new(3.0, 1.2, 2.9), spot * CFrame.new(-1.6, 0.55, -2.4), "#7a5e48", "Brick")
	end
	-- The pump men's old machines, dead since the flood (Kegan, 2027-01-01: the room was bare round
	-- the lift): three pumps against the wall, each with its pipe up to the roof, one down into the
	-- floor and a gauge board, and the bench they were mended on.
	local function modelled(name: string, mesh: string, cf: CFrame, colour: string, mat: string)
		local sh = CaveShapes.SHAPES[mesh]
		sculpted(parent, name, mesh, Vector3.new(sh.size.x, sh.size.y, sh.size.z), cf * CFrame.new(sh.centre.x, sh.centre.y, sh.centre.z), colour, mat)
	end
	for k, deg in { 110, 170, 260 } do
		-- (Its front, -z, looks into the room.)
		local spot = base * CFrame.Angles(0, math.rad(deg), 0) * CFrame.new(0, 0, R - 5.2)
		modelled("Pump", "pumpcast", spot, if k == 2 then "#8a4a32" else "#3f6652", "Metal")
		modelled("PumpIron", "pumpiron", spot, "#40474a", "Metal")
		part(parent, "PumpBump", Vector3.new(9.6, 5, 3.9), spot * CFrame.new(0, 2.5, 0), "#40474a", "Metal", nil, true).Transparency = 1
		local function pipe(x: number, z: number, from: number, to: number, wide: number)
			part(parent, "PumpPipe", Vector3.new(to - from, wide, wide), spot * CFrame.new(x, (from + to) / 2, z) * flat, "#6b4032", "CorrodedMetal", Enum.PartType.Cylinder)
		end
		pipe(-2.5, 1.35, 5.7, H, 1.5)
		for _, y in { 11, 17 } do
			sculpted(parent, "Flange", "flange", Vector3.new(0.8, 2.3, 2.3), spot * CFrame.new(-2.5, y, 1.35) * flat, "#5a3328", "Metal")
		end
		-- The way in: an elbow at the casing's end and down through the floor.
		part(parent, "PumpPipe", Vector3.new(1.3, 1.8, 1.8), spot * CFrame.new(-4.75, 2.7, 0), "#6b4032", "CorrodedMetal", Enum.PartType.Cylinder)
		part(parent, "PumpElbow", Vector3.new(1.84, 1.84, 1.84), spot * CFrame.new(-5.4, 2.7, 0), "#6b4032", "CorrodedMetal", Enum.PartType.Ball)
		pipe(-5.4, 0, -0.2, 2.7, 1.8)
		sculpted(parent, "Flange", "flange", Vector3.new(0.5, 2.6, 2.6), spot * CFrame.new(-5.4, 0.3, 0) * flat, "#5a3328", "Metal")
		-- Its gauges, dropped to nothing, on a board beside the pipe; the pump's number under them.
		local gauges = spot * CFrame.new(2.2, 7.4, 2.6)
		part(parent, "GaugeBoard", Vector3.new(4.4, 2.5, 0.24), gauges, "#2c3538", "Metal")
		for _, x in { -1.7, 1.7 } do
			part(parent, "GaugePost", Vector3.new(0.26, 6.2, 0.26), spot * CFrame.new(2.2 + x, 3.1, 2.7), "#2f3436", "Metal")
		end
		for g = -1, 1 do
			local dial = gauges * CFrame.new(g * 1.35, 0.35, -0.16)
			part(parent, "GaugeRim", Vector3.new(0.16, 1.2, 1.2), dial * CFrame.Angles(0, HALF_PI, 0), "#a07a3a", "Metal", Enum.PartType.Cylinder)
			part(parent, "GaugeFace", Vector3.new(0.18, 1.0, 1.0), dial * CFrame.Angles(0, HALF_PI, 0), "#e4dcc4", "SmoothPlastic", Enum.PartType.Cylinder)
			part(parent, "GaugeNeedle", Vector3.new(0.07, 0.44, 0.03), dial * CFrame.Angles(0, 0, 2.3) * CFrame.new(0, 0.17, -0.11), "#b0392c", "SmoothPlastic")
		end
		local plate = part(parent, "PumpPlate", Vector3.new(2.6, 0.62, 0.08), gauges * CFrame.new(0, -0.78, -0.15), "#3a2a12", "Metal")
		sign(plate, `PUMP {k}`, "#ffe2a0", Enum.NormalId.Front)
	end
	do
		local spot = base * CFrame.Angles(0, math.rad(200), 0) * CFrame.new(0, 0, R - 4.6)
		modelled("Bench", "benchwood", spot, "#7a5636", "WoodPlanks")
		modelled("BenchIron", "benchiron", spot, "#555d61", "Metal")
		part(parent, "BenchBump", Vector3.new(8, 3.4, 2.8), spot * CFrame.new(0, 1.7, 0), "#7a5636", "Wood", nil, true).Transparency = 1
		-- On its shelf: a red toolbox, and a coil of hose.
		local box = spot * CFrame.new(-1.9, 1.24, -0.1)
		part(parent, "Toolbox", Vector3.new(2, 0.8, 1.0), box * CFrame.new(0, 0.4, 0), "#a5382c", "Metal")
		part(parent, "ToolboxLid", Vector3.new(2.08, 0.2, 1.08), box * CFrame.new(0, 0.88, 0), "#8a2c22", "Metal")
		part(parent, "ToolboxHandle", Vector3.new(0.9, 0.1, 0.14), box * CFrame.new(0, 1.16, 0), "#2f3436", "Metal")
		for _, x in { -0.4, 0.4 } do
			part(parent, "ToolboxHandle", Vector3.new(0.1, 0.2, 0.14), box * CFrame.new(x, 1.06, 0), "#2f3436", "Metal")
		end
		for h = 0, 2 do
			sculpted(parent, "Hose", "halo", Vector3.new(1.9 - h * 0.1, 1.9 - h * 0.1, 0.36), spot * CFrame.new(1.7 + h * 0.06, 1.4 + h * 0.28, 0) * CFrame.Angles(HALF_PI, 0, 0), "#2b3a30", "Rubber")
		end
	end
	-- Fill over the doorway's arch (the door is a tunnel's height; the room is taller).
	local door = base * CFrame.new(0, 0, R + 0.6)
	part(parent, "OverDoor", Vector3.new(16, H - Layout.CROWN + 1.6, 1.2), door * CFrame.new(0, (Layout.CROWN + H + 1.6) / 2, 0), "#6e5a48", "Brick", nil, true).CanQuery = true
	for _, s in { -1, 1 } do
		part(parent, "DoorSide", Vector3.new(1.2, Layout.CROWN + 2.4, 1.4), door * CFrame.new(s * 7.9, Layout.CROWN / 2 - 1.2, 0), "#4b5557", "Slate", nil, true)
	end
	-- Lamps on the ribs. (2026-12-21 Studio check: at 12 up with a 40-stud reach they blew the
	-- brick ceiling out to white and never reached the lift ~45 studs in, which stood near black:
	-- lower and softer now, and the lift gets its own lamp in the cage.)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.3
		-- (On an arm out of the wall: they hung in the air, 2026-12-21.)
		local b = cagedLamp(parent, base * CFrame.new(math.sin(a) * (R - 2), 9, math.cos(a) * (R - 2)) * CFrame.Angles(0, a, 0), "#ffc070", 2)
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex("#ffc070")
		l.Range = 32
		l.Brightness = 1.2
		l.Shadows = false
		l.Parent = b
	end
	-- The lift: a round iron platform in a cage, a control post with a sign.
	local lift = base * CFrame.new(0, 0, 0)
	part(parent, "Platform", Vector3.new(0.8, 13, 13), lift * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, HALF_PI), "#3b4246", "DiamondPlate", Enum.PartType.Cylinder, true)
	part(parent, "Ring", Vector3.new(0.4, 14.4, 14.4), lift * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, HALF_PI), "#d6a640", "Metal", Enum.PartType.Cylinder)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		if math.cos(a) > 0.8 then
			continue -- the cage's open side, toward the door
		end
		part(parent, "CageBar", Vector3.new(0.3, H, 0.3), lift * CFrame.new(math.sin(a) * 6.8, H / 2, math.cos(a) * 6.8), "#2f3436", "Metal")
		-- Rails from each bar to the next, and a brace across the lower bay.
		if k < 9 and math.cos((k + 1) / 10 * math.pi * 2) <= 0.8 then
			local mid = a + math.pi / 10
			local bay = lift * CFrame.new(math.sin(mid) * 6.47, 0, math.cos(mid) * 6.47) * CFrame.Angles(0, mid, 0)
			for _, y in { 1.6, 5.4, 12.5 } do
				part(parent, "CageRail", Vector3.new(4.2, 0.22, 0.22), bay * CFrame.new(0, y, 0), if y < 2 then "#b88a34" else "#3b4246", "Metal")
			end
			part(parent, "CageBrace", Vector3.new(5.6, 0.16, 0.16), bay * CFrame.new(0, 3.5, 0) * CFrame.Angles(0, 0, if k % 2 == 0 then 0.74 else -0.74), "#3b4246", "Metal")
		end
	end
	part(parent, "CageTop", Vector3.new(0.6, 14.4, 14.4), lift * CFrame.new(0, H - 1, 0) * CFrame.Angles(0, 0, HALF_PI), "#2f3436", "Metal", Enum.PartType.Cylinder)
	-- The lift's work lamp: a caged bulb hung on a short rod under the cage top, lighting the
	-- platform, the bars and the control post.
	part(parent, "LampRod", Vector3.new(0.2, 3.2, 0.2), lift * CFrame.new(0, H - 2.9, 0), "#2f3436", "Metal")
	part(parent, "LampShade", Vector3.new(0.5, 2.6, 2.6), lift * CFrame.new(0, H - 4.5, 0) * CFrame.Angles(0, 0, HALF_PI), "#2f3436", "Metal", Enum.PartType.Cylinder)
	local liftBulb = part(parent, "LiftBulb", Vector3.new(1.1, 1.1, 1.1), lift * CFrame.new(0, H - 5.2, 0), "#ffd08a", "Neon", Enum.PartType.Ball)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2
		part(parent, "LampGuard", Vector3.new(0.12, 1.4, 0.12), lift * CFrame.new(math.sin(a) * 0.75, H - 5.3, math.cos(a) * 0.75), "#2f3436", "Metal")
	end
	local ll = Instance.new("PointLight")
	ll.Color = Color3.fromHex("#ffcf8a")
	ll.Range = 28
	ll.Brightness = 1.7
	ll.Shadows = false
	ll.Parent = liftBulb
	local post = part(parent, "Post", Vector3.new(1.4, 4.2, 1.4), lift * CFrame.new(4.2, 2.4, 4.6), "#2f3436", "Metal", nil, true)
	local board = part(parent, "Board", Vector3.new(5.6, 2.2, 0.3), lift * CFrame.new(4.2, 5.6, 4.6) * CFrame.Angles(0, 0, 0), "#1b2a3a", "Metal")
	liftSign = sign(board, "NO POWER", "#ff6b4a", Enum.NormalId.Back)
	liftSignBack = sign(board, "NO POWER", "#ff6b4a", Enum.NormalId.Front)
	local lever = part(parent, "Lever", Vector3.new(0.3, 1.8, 0.3), lift * CFrame.new(4.2, 3.3, 5.4) * CFrame.Angles(0.5, 0, 0), "#c0392b", "Metal") -- (under the board: higher, it hid the sign's words)
	local p = prompt(post, "Ride down", "Lift", function()
		local s = step
		if s < 5 then
			say(`Turn all three valves first ({turned(s)}/3)`)
			return
		end
		local land = Layout.ARENA_LIFT
		travel(CFrame.lookAt(Vector3.new(land.x, land.y, land.z), Vector3.new(Layout.ARENA.x, land.y, Layout.ARENA.z)), "rescue-rumble")
	end)
	p.ObjectText = "Lift"
	liftPrompt = p
	lever:SetAttribute("Lever", true)

	-- The flood gate across the door, with dirty water held back behind it in the room.
	local g = Layout.GATE
	local gcf = at(g.x, Layout.FLOOR, g.z, Metro.YAW)
	local bars: { BasePart } = {}
	local home: { CFrame } = {}
	for k = -6, 6 do
		local cf = gcf * CFrame.new(k * 1.1, Layout.CROWN / 2 - 1, 0)
		table.insert(bars, part(parent, "GateBar", Vector3.new(0.4, Layout.CROWN + 2.4, 0.4), cf, "#5b6266", "Metal", nil, true))
		table.insert(home, cf)
	end
	for _, h in { 1.5, Layout.CROWN - 1 } do
		local cf = gcf * CFrame.new(0, h, 0)
		table.insert(bars, part(parent, "GateRail", Vector3.new(14.6, 0.6, 0.6), cf, "#3b4246", "Metal", nil, true))
		table.insert(home, cf)
	end
	-- What you see of it once its meshes are here: round bars with pointed feet, in three riveted
	-- straps gone to rust. It rides down with the plain bars (then unseen, still what stops you).
	local foot = -2.2
	local iron: { BasePart } = {}
	for mesh, look in { gatebars = { "#4d5458", "Metal" }, gateiron = { "#6b4032", "CorrodedMetal" } } do
		local sh = CaveShapes.SHAPES[mesh]
		local cf = gcf * CFrame.new(sh.centre.x, foot + sh.centre.y, sh.centre.z)
		local m = sculpted(parent, "GateIron", mesh, Vector3.new(sh.size.x, sh.size.y, sh.size.z), CFrame.identity, look[1], look[2])
		if m then
			m.CFrame = cf
			table.insert(iron, m)
		end
	end
	if #iron == 2 then
		for _, b in bars do
			b.Transparency = 1
		end
	end
	for _, m in iron do
		table.insert(bars, m)
		table.insert(home, m.CFrame)
	end
	-- The bolted channels it slides in, up each side wall.
	for _, side in { -1, 1 } do
		local sh = CaveShapes.SHAPES.gatetrack
		sculpted(parent, "GateTrack", "gatetrack", Vector3.new(sh.size.x, 4.2, sh.size.z), gcf * CFrame.new(side * 6.72, 2.05, 0.06) * CFrame.Angles(0, if side > 0 then 0 else math.pi, 0), "#3b4246", "Metal")
	end
	-- (Dark and murky, and a face of it standing at the bars: it was a pale green sheet with air under it.)
	local level = part(parent, "Flood", Vector3.new(0.4, R * 2, R * 2), base * CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, HALF_PI), "#274d40", "SmoothPlastic", Enum.PartType.Cylinder)
	level.Transparency = 0.06
	local front = part(parent, "FloodFace", Vector3.new(14.4, 5.9, 0.3), gcf * CFrame.new(0, 1.25, -0.9), "#18322b", "SmoothPlastic")
	front.Transparency = 0.1
	local scum = part(parent, "FloodScum", Vector3.new(14.4, 0.16, 0.5), gcf * CFrame.new(0, 4.24, -0.85), "#5d6b46", "Fabric")
	local water = { level, front, scum }
	local wet: { CFrame } = {}
	for k, w in water do
		wet[k] = w.CFrame
	end
	local warn = part(parent, "GateSign", Vector3.new(7, 1.4, 0.2), gcf * CFrame.new(0, Layout.CROWN - 1.6, 0.8), "#d6a640", "Metal")
	sign(warn, "FLOOD GATE", "#1b1b1b", Enum.NormalId.Back)
	-- A hooded strip lamp over the sign, so the gate reads from down the tunnel.
	part(parent, "SignHood", Vector3.new(5.4, 0.16, 1.0), gcf * CFrame.new(0, Layout.CROWN - 0.72, 1.2), "#2f3436", "Metal")
	local tube = part(parent, "SignTube", Vector3.new(4.6, 0.14, 0.2), gcf * CFrame.new(0, Layout.CROWN - 0.86, 1.35), "#ffd9a0", "Neon")
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromHex("#ffcf96")
	glow.Range = 17
	glow.Brightness = 0.35
	glow.Shadows = false
	glow.Parent = tube
	-- Under it a lamp for each valve, red till it's turned: how far you've got, and what's missing.
	local panel = part(parent, "GateLamps", Vector3.new(5.6, 1.5, 0.2), gcf * CFrame.new(0, Layout.CROWN - 3.1, 0.8), "#23292c", "Metal")
	local lamps: { BasePart } = {}
	for k = 1, 3 do
		-- (Seen from the tunnel, whose +x is on your left: I, II, III left to right.)
		local cf = panel.CFrame * CFrame.new((k - 2) * 1.8, 0, 0.1)
		local num = part(parent, "GateNumber", Vector3.new(1.3, 0.62, 0.06), cf * CFrame.new(0, -0.36, 0.02), "#3a2a12", "Metal")
		sign(num, NUMERALS[k], "#ffe2a0", Enum.NormalId.Back)
		part(parent, "GateLampRing", Vector3.new(0.14, 0.76, 0.76), cf * CFrame.new(0, 0.34, 0.03) * CFrame.Angles(0, HALF_PI, 0), "#4b5357", "Metal", Enum.PartType.Cylinder)
		table.insert(lamps, part(parent, "GateLamp", Vector3.new(0.5, 0.5, 0.5), cf * CFrame.new(0, 0.34, 0.1), "#ff3b30", "Neon", Enum.PartType.Ball))
	end
	-- Both hang from the arch on two rods, clear of the bars as they drop.
	for _, e in { -2.4, 2.4 } do
		part(parent, "SignRod", Vector3.new(0.16, 2.6, 0.16), gcf * CFrame.new(e, Layout.CROWN - 1.3, 0.62), "#2f3436", "Metal")
	end
	gate = { bars = bars, home = home, water = water, wet = wet, lamps = lamps, open = false }
end

-- Opens the flood gate (sliding the bars down into the floor, draining the water), or shuts it.
local function showGate(open: boolean, now: boolean?)
	local g = gate
	if not g or g.open == open then
		return
	end
	g.open = open
	local info = if now then TweenInfo.new(0) else TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	for k, b in g.bars do
		local cf = g.home[k] * (if open then CFrame.new(0, -(Layout.CROWN + 3), 0) else CFrame.identity)
		TweenService:Create(b, info, { CFrame = cf }):Play()
		b.CanCollide = not open and b.Name ~= "GateIron"
	end
	for k, w in g.water do
		TweenService:Create(w, info, { CFrame = g.wet[k] - Vector3.new(0, if open then 7 else 0, 0) }):Play()
	end
	if not now and open then
		Sfx.play("rescue-rumble", { volume = 0.8 })
	end
	for _, s in { liftSign, liftSignBack } do
		if s then
			s.Text = if open then "GOING DOWN" else "NO POWER"
			s.TextColor3 = Color3.fromHex(if open then "#7dff9a" else "#ff6b4a")
		end
	end
end

-- The gate's three lamps, one for each valve turned.
local function showGateLamps(s: number)
	local g = gate
	if g then
		for k, l in g.lamps do
			l.Color = Color3.fromHex(if turned(s) >= k then "#3fe07a" else "#ff3b30")
		end
	end
end

local rats: { [string]: any } = {} -- (client/Rats), by the cell each is in

-- ---- Chalk arrows -------------------------------------------------------------------------------

-- An arrow chalked on a chamber's floor, pointing city direction (du, dv).
local function arrow(parent: Instance, x: number, z: number, du: number, dv: number)
	local yaw = math.atan2(du, dv) + Metro.YAW
	local base = at(x, Layout.FLOOR + 0.03, z, yaw) * CFrame.new(-3.6, 0, 0)
	local chalk = "#efeadb"
	local s = part(parent, "Chalk", Vector3.new(0.35, 0.04, 3.4), base, chalk, "Concrete")
	s.Transparency = 0.25
	for _, side in { -1, 1 } do
		local h = part(parent, "Chalk", Vector3.new(0.35, 0.04, 1.6), base * CFrame.new(side * 0.5, 0, 1.25) * CFrame.Angles(0, side * 0.7, 0), chalk, "Concrete")
		h.Transparency = 0.25
	end
end

-- ---- Start --------------------------------------------------------------------------------------

function SewerClient.start()
	task.spawn(function()
		local player = Players.LocalPlayer
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		screen()
		-- Sound down here (client/PlaceSounds, from "Add sound to the city and new places": running
		-- water, drips, rats, the town's outdoor sounds faded out). Skipped if it isn't there.
		local sounds = script.Parent:FindFirstChild("PlaceSounds")
		if sounds and sounds:IsA("ModuleScript") then
			pcall(function()
				(require :: any)(sounds).place("sewer", function(p: Vector3): number
					if Layout.inside(p.X, p.Y, p.Z) then
						return 1
					end
					return if Layout.inside(p.X, p.Y, p.Z, 16) then 0.5 else 0
				end)
			end)
		end
		local folder = Instance.new("Folder")
		folder.Name = "Sewer"
		folder.Parent = workspace
		local surface: Folder? = nil
		local under: Folder? = nil
		local cells: { [string]: Folder } = {}
		local heartFolder: Folder? = nil
		local arenaFolder: Folder? = nil
		local inside, inArena = false, false
		local towardMap: { [string]: { number } } = {}
		local towardFor = -1
		local reverbKept: Enum.ReverbType? = nil

		-- Where the chalk arrows point: to the next valve, then to the heart's door.
		local function target(s: number): (number, number)
			local maze = Layout.maze()
			local t = turned(s)
			if t < 3 then
				local v = maze.valves[t + 1]
				return v[1], v[2]
			end
			return 5, 3
		end

		local function buildCell(i: number, j: number): Folder
			local f = Instance.new("Folder")
			f.Name = `{i},{j}`
			for _, p in Layout.cell(i, j) do
				make(p, f)
			end
			-- The way in's ladder (up to the drain).
			if i == 0 and j == 0 then
				local u, v = Layout.cellCity(0, 0)
				local lx, lz = Metro.toWorld(u + Layout.HALF + 0.1, v)
				ladder(f, lx, Layout.FLOOR, lz, Metro.YAW - HALF_PI, Layout.CROWN, "Drain", function()
					local g = Layout.GRATE
					local out = CFrame.new(g.x, g.y, g.z) * CFrame.Angles(0, Metro.YAW + math.pi / 4, 0) * CFrame.new(0, 0, -5.5)
					travel(out, "arcade-splash")
				end)
			end
			for _, e in Layout.exits() do
				if e.i == i and e.j == j then
					ladder(f, e.x, Layout.FLOOR, e.z, e.ry, Layout.CROWN, "Manhole", function()
						local t = e.top
						travel(CFrame.new(t.x, t.y, t.z) * CFrame.Angles(0, Metro.YAW, 0) * CFrame.new(0, 0, 2.6), "arcade-splash")
					end)
				end
			end
			for k, v in Layout.valves() do
				if v.i == i and v.j == j then
					valve(f, k, v)
					showValve(valves[k], step)
					valves[k].pressure = if valves[k].done then 0.001 else 0.999
				end
			end
			-- A chalk arrow toward the next target in about half the chambers (a hint, not a path).
			local opens = 0
			for _, d in Layout.DIRS do
				if Layout.isOpen(i, j, d[1], d[2]) then
					opens += 1
				end
			end
			local straight = opens == 2 and ((Layout.isOpen(i, j, 1, 0) and Layout.isOpen(i, j, -1, 0)) or (Layout.isOpen(i, j, 0, 1) and Layout.isOpen(i, j, 0, -1)))
			if opens >= 3 and Layout.hash(i * 13 + 5, j * 7 + 1) < 0.6 and step < Quests.DONE then
				local d = towardMap[`{i},{j}`]
				if d then
					local x, z = Layout.cellWorld(i, j)
					arrow(f, x, z, -d[1], -d[2])
				end
			end
			-- A rat on some straights, running up and down the walkway.
			if straight and Layout.hash(i * 3 + 11, j * 5 + 2) < 0.5 then
				local along = if Layout.isOpen(i, j, 1, 0) then { 1, 0 } else { 0, 1 }
				local side = if Layout.hash(i, j) < 0.5 then -1 else 1
				local u, v = Layout.cellCity(i, j)
				local au, av = along[2] * side * 4.6, along[1] * side * 4.6
				local ax, az = Metro.toWorld(u + au - along[1] * 13, v + av - along[2] * 13)
				local bx, bz = Metro.toWorld(u + au + along[1] * 13, v + av + along[2] * 13)
				local key = `{i},{j}`
				rats[key] = Rats.new(f, Vector3.new(ax, Layout.FLOOR, az), Vector3.new(bx, Layout.FLOOR, bz), i * 7 + j)
			end
			f.Parent = under
			return f
		end

		local function buildArena()
			local f = Instance.new("Folder")
			f.Name = "Cistern"
			f.Parent = under
			RatJoe.build(f, SewerClient)
			arenaFolder = f
		end

		local function setStep(s: number, quiet: boolean)
			local before = step
			step = s
			for k, vm in valves do
				showValve(vm, s)
				if not quiet and turned(before) < k and turned(s) >= k then
					vm.turning = 1.6
					Sfx.play("rescue-clunk", { volume = 0.5, speed = 0.85 })
					Sfx.play("arcade-splash", { volume = 0.22, speed = 0.7 })
				end
			end
			showGate(s >= 5, quiet)
			showGateLamps(s)
			for _, fn in listeners do
				task.spawn(fn, before, s)
			end
		end
		-- Turning a valve: the server checks you're at it and it's its turn (server/SewerValves).
		task.spawn(function()
			local remotes = ReplicatedStorage:WaitForChild("Cartopia", 60)
			local event = remotes and remotes:WaitForChild("SewerValves", 60)
			if event then
				turnValve = function(k: number)
					(event :: RemoteEvent):FireServer(k)
				end
			end
		end)
		setStep(readStep(), true)
		player:GetAttributeChangedSignal("SideQuests"):Connect(function()
			local s = readStep()
			if s ~= step then
				setStep(s, false)
			end
		end)

		local function leaveUnder()
			if under then
				RatJoe.leave()
				GusClient.leave()
				under:Destroy()
				under = nil
				cells = {}
				heartFolder = nil
				arenaFolder = nil
				gate = nil
				liftSign, liftSignBack = nil, nil
				liftPrompt = nil
				valves = {}
				rats = {}
				table.clear(flickers)
				table.clear(drifters)
			end
		end

		local wait = 0
		local clock = 0
		-- Rats move on the render step (every drawn frame), so they glide instead of stepping.
		RunService.RenderStepped:Connect(function(dt)
			if not under then
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local me = root.Position
			local now = os.clock()
			for _, r in rats do
				local mid = r.a:Lerp(r.b, 0.5)
				if (mid - me).Magnitude < 90 then
					Rats.step(r, math.min(dt, 0.1), now, me)
				end
			end
		end)
		-- In the tunnels, right after Roblox's camera (and TownCamera's lens) have placed the camera:
		-- keep its tilt gentle so it stays behind the avatar under the arch, and pull it in short
		-- of any brick between it and the avatar's head.
		local camRay = RaycastParams.new()
		camRay.FilterType = Enum.RaycastFilterType.Exclude
		RunService:BindToRenderStep("SewerCamera", Enum.RenderPriority.Camera.Value + 2, function()
			local cam = workspace.CurrentCamera
			local character = player.Character
			if not inTunnels or not character or cam.CameraType ~= Enum.CameraType.Custom then
				return
			end
			local focus = cam.Focus.Position
			local back = cam.CFrame.Position - focus
			local dist = back.Magnitude
			local flat = Vector3.new(back.X, 0, back.Z)
			if dist < 0.6 or flat.Magnitude < 0.01 then
				return
			end
			-- back points from the head out to the camera: up is looking down.
			local tilt = math.asin(math.clamp(back.Y / dist, -1, 1))
			local want = math.clamp(tilt, -TUNNEL_PITCH_UP, TUNNEL_PITCH_DOWN)
			camRay.FilterDescendantsInstances = { character }
			local at = cam.CFrame.Position
			if math.abs(want - tilt) >= 1e-3 then
				local dir = flat.Unit * math.cos(want) + Vector3.new(0, math.sin(want), 0)
				local hit = workspace:Raycast(focus, dir * (dist + 0.5), camRay)
				local reach = if hit then math.max(0.5, hit.Distance - 0.5) else dist
				at = focus + dir * math.min(dist, reach)
			end
			-- Never right under the bricks (a jump lifts it there): at least ROOF_GAP below the roof.
			local up = workspace:Raycast(at, Vector3.new(0, ROOF_GAP, 0), camRay)
			if up then
				at -= Vector3.new(0, ROOF_GAP - up.Distance, 0)
			elseif at == cam.CFrame.Position then
				return
			end
			cam.CFrame = CFrame.lookAt(at, focus)
		end)
		RunService.Heartbeat:Connect(function(dt)
			clock += dt
			-- Lamps flicker, valve wheels spin, rats run: every frame, only while down there.
			if under then
				-- Failing lamps: a nervous waver, and now and then they stutter out for a moment.
				for fi = #flickers, 1, -1 do
					local f = flickers[fi]
					if f.bulb.Parent == nil then
						table.remove(flickers, fi)
						continue
					end
					local n = math.noise(clock * 2.2, f.seed)
					local fast = math.noise(clock * 18, f.seed + 7)
					local out = n < -0.3 and fast < 0.1
					f.light.Brightness = if out then 0.05 else f.base * (0.8 + n * 0.25 + fast * 0.15)
					f.bulb.Transparency = if out then 0.7 else 0
				end
				for _, vm in valves do
					stepValve(vm, dt)
				end
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local me = if root then root.Position else Vector3.zero
				-- Scum drifting down the channels, fading in and out at its stretch's ends.
				local n = #drifters
				local k = 1
				while k <= n do
					local d = drifters[k]
					if d.part.Parent == nil then
						drifters[k] = drifters[n]
						drifters[n] = nil
						n -= 1
						continue
					end
					local half = d.len / 2
					d.l += dt * 1.1
					if d.l > half then
						d.l -= d.len
					end
					local edge = math.min(d.l + half, half - d.l)
					d.part.Transparency = 1 - math.clamp(edge / 2, 0, 1)
					d.part.CFrame = CFrame.new(d.middle + d.along * d.l) * CFrame.Angles(0, clock * 0.15 + k, 0) * d.turn
					k += 1
				end
			end
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.25
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local p = root.Position
			-- The drain and lids, near the square.
			local g = Layout.GRATE
			local nearSquare = (Vector2.new(p.X - g.x, p.Z - g.z)).Magnitude < SURFACE_REACH
			if nearSquare and not surface then
				local s = Instance.new("Folder")
				s.Name = "Surface"
				drain(s)
				for _, e in Layout.exits() do
					lid(s, e.top.x, e.top.y, e.top.z)
				end
				s.Parent = folder
				surface = s
			elseif not nearSquare and surface then
				surface:Destroy()
				surface = nil
			end
			-- Down below: while inside, or standing by the drain (built ahead, so the climb down lands
			-- on a floor).
			local down = Layout.inside(p.X, p.Y, p.Z, 30)
			local byDrain = (Vector2.new(p.X - g.x, p.Z - g.z)).Magnitude < 40 and p.Y > Metro.Y - 5
			if not (down or byDrain) then
				leaveUnder()
			else
				if not under then
					local u = Instance.new("Folder")
					u.Name = "Under"
					for _, piece in Layout.shell() do
						make(piece, u)
					end
					u.Parent = folder
					under = u
				end
				if towardFor ~= turned(step) then
					towardFor = turned(step)
					local ti, tj = target(step)
					towardMap = Layout.toward(ti, tj)
					-- The arrow at the door cell points in.
					towardMap["5,3"] = if towardFor >= 3 then { 0, 1 } else towardMap["5,3"]
				end
				-- Cells near: build the nearest missing first, take down the far ones.
				local want: { [string]: boolean } = {}
				local fromX, fromZ = (if byDrain and not down then Layout.ARRIVE.x else p.X), (if byDrain and not down then Layout.ARRIVE.z else p.Z)
				local list = Layout.cellsNear(fromX, fromZ, if p.Y < Layout.FLOOR - 10 then 0 else CELL_REACH)
				local fi, fj = Layout.toCell(fromX, fromZ)
				table.sort(list, function(a, b)
					return (a[1] - fi) ^ 2 + (a[2] - fj) ^ 2 < (b[1] - fi) ^ 2 + (b[2] - fj) ^ 2
				end)
				local built = 0
				for _, c in list do
					local k = `{c[1]},{c[2]}`
					want[k] = true
					if not cells[k] and built < BUILD_PER_TICK then
						cells[k] = buildCell(c[1], c[2])
						built += 1
					end
				end
				for k, f in cells do
					if not want[k] then
						f:Destroy()
						cells[k] = nil
						rats[k] = nil
						for vk, vm in valves do
							if vm.lamp.Parent == nil or vm.lamp:IsDescendantOf(f) then
								valves[vk] = nil
							end
						end
					end
				end
				-- Gus's pipes past the vent in the maze's south corner (client/GusPipes).
				GusClient.update(under, p, SewerClient)
				-- The heart, when near it (or below it, in the arena).
				local c = Layout.LIFT
				local toHeart = Vector2.new(p.X - c.x, p.Z - c.z).Magnitude
				local a = Layout.ARENA_LIFT
				local byArenaLift = Vector2.new(p.X - a.x, p.Z - a.z).Magnitude < 40 and Layout.inArena(p.X, p.Y, p.Z)
				local wantHeart = (toHeart < Layout.HEART_R + CELL_REACH and p.Y > Layout.FLOOR - 12) or byArenaLift
				if wantHeart and not heartFolder then
					local h = Instance.new("Folder")
					h.Name = "Heart"
					gate = nil
					heart(h)
					h.Parent = under
					heartFolder = h
					showGate(step >= 5, true)
					showGateLamps(step)
				elseif not wantHeart and heartFolder then
					heartFolder:Destroy()
					heartFolder = nil
					gate = nil
					liftSign, liftSignBack = nil, nil
					liftPrompt = nil
				end
				-- The arena: when down in it, or at the lift above it with the valves turned.
				local wantArena = Layout.inArena(p.X, p.Y, p.Z) or (toHeart < 30 and step >= 5)
				if wantArena and not arenaFolder then
					buildArena()
				elseif not wantArena and arenaFolder then
					RatJoe.leave()
					arenaFolder:Destroy()
					arenaFolder = nil
				end
			end
			-- A safety net: anyone who ever drops out of the tunnels (between the maze and the
			-- cistern, or under the cistern) is put back on their feet: in the cistern on its lift
			-- deck, up in the maze in the middle of the nearest tunnel.
			if Layout.inside(p.X, p.Y, p.Z, 8) and not GusClient.inside(p.X, p.Y, p.Z, 2) then
				local feet = p.Y - 3
				local underMaze = feet < Layout.FLOOR - 5 and feet > Layout.ARENA_Y + Layout.ARENA_H + 1
				local underArena = feet < Layout.ARENA_Y - 8
				if underMaze or underArena then
					local to: Vector3
					if underArena and step >= 5 then
						local d = Layout.ARENA_LIFT
						to = Vector3.new(d.x, d.y, d.z)
					else
						local fi, fj = Layout.toCell(p.X, p.Z)
						local ci = math.clamp(math.floor(fi + 0.5), 0, Layout.N - 1)
						local cj = math.clamp(math.floor(fj + 0.5), 0, Layout.N - 1)
						local hi = Layout.HEART
						if ci >= hi[1] and ci <= hi[2] and cj >= hi[1] and cj <= hi[2] then
							local a = Layout.ARRIVE
							to = Vector3.new(a.x, a.y, a.z)
						else
							local x, z = Layout.cellWorld(ci, cj)
							to = Vector3.new(x, Layout.FLOOR + 3, z)
						end
					end
					local character = player.Character
					if character then
						character:PivotTo(CFrame.new(to + Vector3.new(0, 3, 0)) * character:GetPivot().Rotation)
						root.AssemblyLinearVelocity = Vector3.zero
					end
				end
			end
			-- Light and echo underground.
			local nowInside = Layout.inside(p.X, p.Y, p.Z)
			local nowArena = nowInside and Layout.inArena(p.X, p.Y, p.Z)
			if nowInside ~= inside or nowArena ~= inArena then
				inside, inArena = nowInside, nowArena
				RacewayHud.setUnderground(inside)
				-- (The HUD's town buttons step aside while you explore: client/Hud EXPLORE_HIDE.)
				game:GetService("Players").LocalPlayer:SetAttribute("ExploringSewer", inside or nil)
				if inside then
					DayNight.setIndoor(if inArena then ARENA_LIGHT else LOOK)
					if reverbKept == nil then
						reverbKept = SoundService.AmbientReverb
					end
					SoundService.AmbientReverb = Enum.ReverbType.SewerPipe
					-- Dust and damp in the lamplight (not in the cistern: Joe's fight has its own air).
					if inArena then
						MineAir.stop()
					else
						MineAir.start("sewer", CFrame.new(p), {})
					end
				else
					MineAir.stop()
					if DayNight.indoor == LOOK or DayNight.indoor == ARENA_LIGHT then
						DayNight.setIndoor(nil)
					end
					if reverbKept ~= nil then
						SoundService.AmbientReverb = reverbKept
						reverbKept = nil
					end
				end
				if inArena then
					RatJoe.enter()
				end
			end
			-- The fog opening up toward and in the lift room (a few studs a check: no jump).
			if inside and not inArena then
				local c = Layout.LIFT
				local d = Vector2.new(p.X - c.x, p.Z - c.z).Magnitude
				local b = if p.Y > Layout.FLOOR - 12 then math.clamp((Layout.HEART_R + HEART_EASE - d) / HEART_EASE, 0, 1) else 0
				local fs = INDOOR.fogStart + (HEART_FOG_START - INDOOR.fogStart) * b
				local fe = INDOOR.fogEnd + (HEART_FOG_END - INDOOR.fogEnd) * b
				if math.abs(fe - LOOK.fogEnd) > 0.5 then
					LOOK.fogStart, LOOK.fogEnd = fs, fe
					if DayNight.indoor == LOOK then
						DayNight.setIndoor(LOOK)
					end
				end
			end
			-- Low roof in the maze: a nearer camera and a lower jump (not in the cistern: it's tall).
			inTunnels = inside and not inArena and p.Y > Layout.FLOOR - 10 and not CarDrive.isActive()
			TownCamera.setRoomCap(if inTunnels then TUNNEL_CAM else nil)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.UseJumpPower and humanoid.JumpPower > 0 then
				-- (0 is the car's seat, server/Drive: leave that alone.)
				local want = if inTunnels then tunnelJumpPower else NORMAL_JUMP_POWER
				if math.abs(humanoid.JumpPower - want) > 0.01 and (inTunnels or math.abs(humanoid.JumpPower - tunnelJumpPower) < 0.01) then
					humanoid.JumpPower = want
				end
			end
			-- A valve not yet turnable: say which comes first.
			if inside and not inArena then
				local t = turned(step)
				for k, v in Layout.valves() do
					if k > t + 1 and step < Quests.DONE and (Vector2.new(p.X - v.x, p.Z - v.z)).Magnitude < 12 then
						say(`Stuck fast! Turn valve {NUMERALS[t + 1]} first`)
					end
				end
				if step >= 2 and step < 5 and (Vector2.new(p.X - Layout.GATE.x, p.Z - Layout.GATE.z)).Magnitude < 14 then
					say(`The flood gate is shut: {turned(step)}/3 valves turned`)
				end
			end
		end)
	end)
end

return SewerClient
