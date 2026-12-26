--!strict
-- The Sundown Badlands' everyday quests on this player's screen (shared/DesertQuests,
-- shared/SideQuests "fossils" and "losthiker"):
--   - Dr. Flint's bone finder: while a bone's still to be dug up, a card in the top-centre stack
--     (client/RacewayHud) with how many you have, where the next one is, and five bars that fill as
--     you near it; it beeps softly, quicker the closer you are, and right on the spot you hold E
--     (or the button on a phone) to dig (server/DesertQuests decides);
--   - the lost hiker's flashlight after dark: a beam up out of Rattlesnake Canyon, three flashes
--     and a pause, seen from across the desert.
-- People, holes and bones are shared/QuestProps' (client/SideQuests draws them).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local DQ = require(Shared:WaitForChild("DesertQuests")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any

local DesertQuests = {}

local W, H = 330, 64
local BARS = 5
local HOT = { Color3.fromHex("#6fd3ff"), Color3.fromHex("#7be08a"), Color3.fromHex("#ffd84d"), Color3.fromHex("#ffa53a"), Color3.fromHex("#ff5f4a") }
local COLD = Color3.fromHex("#5b6f9e")

type Card = { holder: Frame, count: TextLabel, place: TextLabel, bars: { Frame } }
local card: Card? = nil

local function root(): Instance?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function layout()
	(require(script.Parent.RacewayHud) :: any).layout()
end

-- How many of the finder's bars a signal lights.
local function lit(signal: number): number
	return if signal <= 0 then 0 else math.clamp(math.ceil(signal * BARS), 1, BARS)
end

local function hideCard()
	if card then
		card.holder:Destroy()
		card = nil
		layout()
	end
end

-- The finder's card for bone k at a signal (0..1).
local function showCard(k: number, signal: number)
	local c = card
	if not c then
		local parent = root()
		if not parent then
			return
		end
		local shadow, face = Ui.shadowed({ Name = "BoneFinder", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = parent }, { radius = 16, stroke = 2.5, drop = 3, colors = "navy" })
		Ui.emojiIcon({ Text = "🦴", TextSize = 30, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(38, H - 3), ZIndex = 21, Parent = face })
		local count = Ui.text({ Name = "Count", Text = "", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("#ffd23f"), Position = UDim2.fromOffset(56, 6), Size = UDim2.fromOffset(120, 28), Stroke = 2, ZIndex = 21, Parent = face })
		local place = Ui.text({ Name = "Place", Text = "", TextSize = 16, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 35), Size = UDim2.new(1, -68, 0, 21), ZIndex = 21, Parent = face })
		local bars = {}
		for i = 1, BARS do
			local h = 8 + i * 4
			table.insert(bars, Ui.new("Frame", { Name = `Bar{i}`, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(1, -14 - (BARS - i + 1) * 15, 0, 34), Size = UDim2.fromOffset(11, h), BackgroundColor3 = COLD, BorderSizePixel = 0, ZIndex = 21, Parent = face }, { Ui.corner(4) }))
		end
		c = { holder = shadow, count = count, place = place, bars = bars }
		card = c
		pcall(Motion.pop, shadow)
		layout()
	end
	local cc = c :: Card
	Ui.setText(cc.count, `{k - 1} / {#DQ.BONES}`)
	local n = lit(signal)
	Ui.setText(cc.place, if n >= BARS then (if Players.LocalPlayer:GetAttribute("Driving") == true then "Right here! Get out and dig!" else "Right here! Dig!") else DQ.BONES[k].short)
	for i, b in cc.bars do
		b.BackgroundColor3 = if i <= n then HOT[n] else COLD
	end
end

-- For the previews (tools/emulate/desertquests.luau).
DesertQuests._card = showCard
DesertQuests._hide = hideCard

function DesertQuests.start()
	local player = Players.LocalPlayer
	local RaceLock = require(script.Parent.RaceLock) :: any
	local Sfx = require(script.Parent.Sounds.Sfx) :: any
	local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
	local bones = DQ.fossils().bones
	local progress: { [string]: number } = {}
	local function read()
		progress = Quests.decode(player:GetAttribute("SideQuests") :: string?)
	end
	player:GetAttributeChangedSignal("SideQuests"):Connect(read)
	read()

	local function menuOpen(): boolean
		local r = root()
		return r ~= nil and (r:FindFirstChild("Panel") ~= nil or (r.Parent :: Instance):FindFirstChild("Panel") ~= nil)
	end

	-- ---- The bone finder ----------------------------------------------------------------------------
	local spot: Part? = nil -- the bone's prompt hangs on this
	local spotFor = 0
	local sent = 0
	local function clearSpot()
		if spot then
			spot:Destroy()
			spot = nil
		end
		spotFor = 0
	end
	local function setSpot(k: number)
		if spotFor == k then
			return
		end
		clearSpot()
		spotFor = k
		local b = bones[k]
		local p = Instance.new("Part")
		p.Name = "LostBone"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one
		p.CFrame = CFrame.new(b.x, b.y + 2, b.z)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Dig"
		prompt.ObjectText = "Lost bone"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 1.2
		prompt.MaxActivationDistance = DQ.DIG_REACH
		prompt.RequiresLineOfSight = false
		prompt.Parent = p
		prompt.Triggered:Connect(function()
			-- (Once a second at most: the quest moves on a moment after the server's marked it.)
			if os.clock() - sent < 1 then
				return
			end
			sent = os.clock()
			local remotes = ReplicatedStorage:WaitForChild("Cartopia")
			local dig = remotes:FindFirstChild("DesertDig") :: RemoteEvent?
			if dig then
				Sfx.bulldoze(false)
				dig:FireServer(k)
			end
		end)
		p.Parent = workspace
		spot = p
	end

	task.spawn(function()
		local nextBeep = 0
		while true do
			task.wait(0.1)
			local k = progress.fossils or 0
			if not bones[k] or player:GetAttribute("InDesert") ~= true then
				hideCard()
				clearSpot()
				continue
			end
			-- (You dig on foot: no prompt from the car, the card says to get out.)
			if player:GetAttribute("Driving") == true then
				clearSpot()
			else
				setSpot(k)
			end
			if RaceLock.active() == true or menuOpen() then
				hideCard()
				continue
			end
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hrp then
				continue
			end
			local b = bones[k]
			local signal = DQ.signal(Vector2.new(hrp.Position.X - b.x, hrp.Position.Z - b.z).Magnitude)
			showCard(k, signal)
			local every = DQ.beepEvery(signal)
			local now = os.clock()
			if every and now >= nextBeep then
				nextBeep = now + every
				-- (A soft tick, a little higher and clearer as you close in.)
				Sfx.play("tab", { volume = 0.28 + 0.22 * signal, speed = 1.15 + 0.5 * signal })
				local c = card
				local last = c and c.bars[lit(signal)]
				if last then
					last.BackgroundColor3 = Ui.WHITE
				end
			end
		end
	end)

	-- ---- The hiker's flashlight ---------------------------------------------------------------------
	local H = DQ.hiker()
	local rig: { part: Part, beam: Beam, light: SpotLight }? = nil
	local function makeRig()
		local p = Instance.new("Part")
		p.Name = "HikerSignal"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one
		p.CFrame = CFrame.new(H.hiker.x, H.hiker.y + 5, H.hiker.z)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		b.Position = Vector3.new(6, DQ.SIGNAL_UP, 4)
		a.Parent, b.Parent = p, p
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Width0, beam.Width1 = 1.2, 22
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(Color3.fromHex("#fff4cf"))
		beam.Parent = p
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Top
		light.Angle = 50
		light.Range = 40
		light.Color = Color3.fromHex("#fff1c4")
		light.Shadows = false
		light.Parent = p
		p.Parent = workspace
		rig = { part = p, beam = beam, light = light }
	end
	RunService.Heartbeat:Connect(function()
		local on = progress.losthiker == 1 and player:GetAttribute("InDesert") == true and clock.isNight(DateTime.now().UnixTimestampMillis)
		if not on then
			if rig then
				rig.part:Destroy()
				rig = nil
			end
			return
		end
		if not rig then
			makeRig()
		end
		local r = rig :: any
		local k = DQ.flash(os.clock())
		r.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.75 * k), NumberSequenceKeypoint.new(0.6, 1 - 0.4 * k), NumberSequenceKeypoint.new(1, 1) })
		r.light.Brightness = 4 * k
	end)
end

return DesertQuests
