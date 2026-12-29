--!strict
-- The story's talk card (shared/Story "Velora Nights"): who's talking (their face, drawn live
-- from their figure, on their colour), their name and one short line, and NEXT. It sits in the
-- top-centre stack ("StoryTalk", client/RacewayHud.layout) like a Side Quest's banner, so it never
-- covers the drive buttons or another card. Lines go on by themselves after a few seconds too, so
-- a driver needn't tap. In a race (client/RaceLock) nothing shows: the lines are skipped.
--
--   StoryTalk.play(lines, done)  lines: { { who, line } } (Story.CAST ids); done once the last goes
--   StoryTalk.portrait(who, parent, size)  a cast member's face in a frame (the story's cards)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Story = require(Shared:WaitForChild("Story")) :: any
-- (After Dark's Nova talks on the same card: shared/AfterDark.CAST.)
local AfterDarkData = require(Shared:WaitForChild("AfterDark")) :: any
-- (And storm chasing's Dr. Rae: shared/Storms.CAST; Detective Quill: shared/LineZero.CAST;
-- Marge at the motor museum: shared/MotorMuseum.CAST.)
local StormData = require(Shared:WaitForChild("Storms")) :: any
local CaseData = require(Shared:WaitForChild("LineZero")) :: any
local MotorMuseum = require(Shared:WaitForChild("MotorMuseum")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Thumb = require(script.Parent.Thumb) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local StoryTalk = {}

StoryTalk.W = 470
StoryTalk.FACE = 84
StoryTalk.LINE_SECS = 6 -- a line goes on by itself after this
local PAD = 14

local function lighten(hex: string, k: number): Color3
	local c = Color3.fromHex(hex)
	return Color3.new(c.R + (1 - c.R) * k, c.G + (1 - c.G) * k, c.B + (1 - c.B) * k)
end

local function wrapHeight(text: string, size: number, width: number): number
	local ok, v = pcall(function()
		return TextService:GetTextSize(Ui.translate(text), size, Ui.BODY_ENUM, Vector2.new(width, 2000)).Y
	end)
	local rough = math.ceil(utf8.len(text) or #text) * size * 0.5 / width
	local guess = math.max(1, math.ceil(rough)) * math.ceil(size * 1.25)
	return math.max(if ok and v and v > 0 then v else 0, guess)
end

local function hudRoot(): Frame?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root") :: Frame?
end

-- Where the camera stands for a head-and-shoulders picture (square, on that side of them): the head
-- with its hair and hat in the middle, clear of the picture's top and sides, whatever they wear.
-- chin: the bottom of the head; everything that reaches over it is what must fit.
function StoryTalk.bust(world: Instance, chin: Vector3, side: Vector3, fov: number): CFrame
	local pts: { Vector3 } = {}
	for _, p in world:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and p.CFrame.Position.Y > chin.Y + 0.15 then
			local s = p.Size / 2
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						table.insert(pts, p.CFrame * Vector3.new(s.X * x, s.Y * y, s.Z * z))
					end
				end
			end
		end
	end
	table.insert(pts, chin)
	local f = -side.Unit
	local right = f:Cross(Vector3.yAxis).Unit
	local up = right:Cross(f).Unit
	local tv = math.tan(math.rad(fov / 2))
	local from = chin + side
	for _ = 1, 6 do
		-- What the head takes of the picture from here (-1 to 1 across and up).
		local x0, x1, y1 = math.huge, -math.huge, -math.huge
		local depth = (chin - from):Dot(f)
		for _, p in pts do
			local v = p - from
			local z = v:Dot(f) * tv
			x0, x1, y1 = math.min(x0, v:Dot(right) / z), math.max(x1, v:Dot(right) / z), math.max(y1, v:Dot(up) / z)
		end
		local y0 = (chin - from):Dot(up) / (depth * tv)
		-- As big as fits: 0.72 of its width, and its height from the top's margin down to the chin.
		local k = math.max((x1 - x0) / 1.44, (y1 - y0) / 1.2)
		from += right * ((x0 + x1) / 2 * depth * tv) + up * ((y1 - 0.86 * k) * depth * tv)
		from += f * (depth * (1 - k))
	end
	return CFrame.lookAt(from, from + f)
end

-- A cast member's face: their figure (client/QuestFolk, as they stand in the city) in a
-- ViewportFrame, the camera on their head and shoulders, on a soft wash of their colour.
function StoryTalk.portrait(who: string, parent: Instance, size: number, at: UDim2?, z: number?): Frame
	local cast = Story.CAST[who] or AfterDarkData.CAST[who] or StormData.CAST[who] or CaseData.CAST[who] or MotorMuseum.CAST[who] or Story.CAST.maya
	local zi = z or 21
	-- (Roblox cuts a picture square, never round, so its corners stuck out past the frame's. The white
	-- frame is a ring drawn over the picture's edge, wider than a square corner pokes past the ring's own
	-- rounding (0.41 of it): client/SceneCard does the same.)
	local inset = math.max(1, math.floor(size * 0.024 + 0.5))
	local r = math.max(5, math.floor(size * 0.125))
	local tile = Ui.new("Frame", { Name = "Face", Position = at or UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = zi, Parent = parent })
	local pic = Ui.new("Frame", { Name = "Picture", Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, ZIndex = zi, Parent = tile }, {
		Ui.corner(r),
		Ui.gradient(lighten(cast.colour, 0.72):ToHex(), lighten(cast.colour, 0.3):ToHex()),
	})
	Ui.new("Frame", { Name = "Ring", Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2), BackgroundTransparency = 1, ZIndex = zi + 2, Parent = tile }, {
		Ui.corner(r),
		Ui.stroke(r * 0.45, Ui.WHITE),
	})
	local ok, err = pcall(function()
		if cast.model then
			-- (One of the motor museum's, on the slant, in the middle of the picture: all of it, or the
			-- part of it its face is on.)
			local world, face = require(script.Parent.MotorKit).face(cast)
			local vp = Instance.new("ViewportFrame")
			vp.Name = "Figure"
			vp.BackgroundTransparency = 1
			vp.Size = UDim2.fromScale(1, 1)
			vp.ZIndex = zi + 1
			vp.Ambient = Color3.fromRGB(190, 190, 200)
			vp.LightColor = Color3.fromRGB(255, 244, 230)
			vp.LightDirection = Vector3.new(-0.6, -0.8, 1)
			world.Parent = vp
			vp.Parent = pic
			Thumb.pose(vp, face or world, { yaw = cast.yaw, pitch = cast.pitch, aspect = 1, fill = 0.9, middle = true })
			return
		end
		local QuestFolk = require(script.Parent.QuestFolk) :: any
		local look = Quests.LOOKS[cast.look] or Story.LOOKS[cast.look] or AfterDarkData.LOOKS[cast.look] or StormData.LOOKS[cast.look]
		local vp = Instance.new("ViewportFrame")
		vp.Name = "Figure"
		vp.BackgroundTransparency = 1
		vp.Size = UDim2.fromScale(1, 1)
		vp.ZIndex = zi + 1
		vp.Ambient = Color3.fromRGB(190, 190, 200)
		vp.LightColor = Color3.fromRGB(255, 244, 230)
		vp.LightDirection = Vector3.new(-0.6, -0.8, -1)
		vp.Parent = pic
		local world = Instance.new("WorldModel")
		world.Parent = vp
		local f = QuestFolk.build(`face:{who}`, look, CFrame.new(0, 0, 0), world)
		QuestFolk.setHold(f, nil)
		QuestFolk.update(f, 0, Vector3.new(0, 5, 12))
		local cam = Instance.new("Camera")
		cam.FieldOfView = 24
		-- (Their front is +z: TownLife's figures face it. Head and shoulders, a touch from the side.)
		cam.CFrame = StoryTalk.bust(world, f.head.CFrame.Position - Vector3.new(0, 1.35, 0), Vector3.new(1.15, 0.35, 5.4), cam.FieldOfView)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end)
	if not ok then
		-- (No figure: their initial, big, on their colour.)
		warn("StoryTalk: face:", err)
		Ui.text({ Text = string.sub(cast.name, 1, 1), TextSize = math.floor(size * 0.6), Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = zi + 1, Parent = pic })
	end
	return tile
end

local card: Frame? = nil
local queue: { { who: string, line: string } } = {}
local after: { () -> () } = {}
local shown = 0

local function finish()
	if card then
		local c = card
		card = nil
		-- (Renamed first, so the stack lays out without it while it shrinks away.)
		c.Name = "StoryTalkOut"
		Motion.out(c)
		RacewayHud.layout()
	end
	local fns = after
	after = {}
	for _, fn in fns do
		task.spawn(fn)
	end
end

local showNext: () -> ()

local function draw(t: { who: string, line: string }, last: boolean)
	local root = hudRoot()
	if not root then
		return
	end
	if card then
		card:Destroy()
		card = nil
	end
	shown += 1
	local mine = shown
	local cast = Story.CAST[t.who] or AfterDarkData.CAST[t.who] or StormData.CAST[t.who] or CaseData.CAST[t.who] or MotorMuseum.CAST[t.who] or Story.CAST.maya
	local W, F = StoryTalk.W, StoryTalk.FACE
	local x = PAD + F + 14
	local inner = W - x - PAD
	local lineH = wrapHeight(t.line, 19, inner)
	local h = math.max(F + PAD * 2, 44 + lineH + 10 + 38 + PAD)
	local shadow, face = Ui.shadowed({ Name = "StoryTalk", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, h), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	StoryTalk.portrait(t.who, face, F, UDim2.fromOffset(PAD, PAD), 21)
	Ui.text({ Text = cast.name, TextSize = 24, TextColor3 = lighten(cast.colour, 0.3), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 10), Size = UDim2.new(1, -x - PAD, 0, 30), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	Ui.text({ Text = t.line, TextSize = 19, Body = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(x, 44), Size = UDim2.new(1, -x - PAD, 0, lineH), ZIndex = 21, Parent = face })
	Ui.buy({ Name = "Next", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -PAD, 1, -PAD), Size = UDim2.fromOffset(118, 38), ZIndex = 22, Parent = face }, if last then "OK" else "NEXT", "green", function()
		if shown == mine then
			pcall(Sfx.click)
			showNext()
		end
	end, 20)
	card = shadow
	RacewayHud.layout()
	Motion.pop(shadow)
	task.delay(StoryTalk.LINE_SECS, function()
		if shown == mine and card == shadow then
			showNext()
		end
	end)
end

showNext = function()
	local t = table.remove(queue, 1)
	if not t or RaceLock.active() then
		queue = {}
		finish()
		return
	end
	draw(t, #queue == 0)
end

-- Plays the lines (after any still showing), then done.
function StoryTalk.play(lines: { any }, done: (() -> ())?)
	local busy = card ~= nil
	for _, l in lines or {} do
		table.insert(queue, { who = l.who, line = l.line })
	end
	if done then
		table.insert(after, done)
	end
	if not busy then
		if #queue == 0 then
			finish()
		else
			pcall(Sfx.notify)
			showNext()
		end
	end
end

-- Whether a talk card is up.
function StoryTalk.showing(): boolean
	return card ~= nil
end

-- (tools/emulate: draw one line as it shows.)
StoryTalk._draw = draw

return StoryTalk
