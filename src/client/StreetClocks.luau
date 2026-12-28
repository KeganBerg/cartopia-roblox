--!strict
-- Street clocks (shared/DistrictKit.clock: the old town, the Financial District and Highvale).
-- client/Farmland tags each clock's face card "StreetClock" (an unseen block just proud of the
-- drum's two sides, with the district's trim colour in "ClockTrim"); this draws the round cream
-- dial on both sides, with its rim, hour marks and hands, and turns the hands to the game's
-- time of day (the town's own clock; Lighting.ClockTime only stands the sun), only for clocks near
-- the camera.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local clock = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift"))

local StreetClocks = {}

StreetClocks.REACH = 220 -- only clocks this near the camera move their hands
local STEP = 1 / 15 -- (a town day is 20 minutes, so the minute hand goes round in under one)

local DIAL = Color3.fromHex("#f4ecd8")
local INK = Color3.fromHex("#1b1d21")

local function round(g: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = g
end

local function hand(dial: Frame, name: string, length: number, width: number): Frame
	-- A GuiObject turns about its own middle, so each hand rides on a dial-sized holder that turns,
	-- the hand itself running from the centre up to 12.
	local arm = Instance.new("Frame")
	arm.Name = name
	arm.AnchorPoint = Vector2.new(0.5, 0.5)
	arm.Position = UDim2.fromScale(0.5, 0.5)
	arm.Size = UDim2.fromScale(1, 1)
	arm.BackgroundTransparency = 1
	arm.ZIndex = 4
	local h = Instance.new("Frame")
	h.Name = "Hand"
	h.AnchorPoint = Vector2.new(0.5, 1)
	h.Position = UDim2.fromScale(0.5, 0.5 + width / 2)
	h.Size = UDim2.fromScale(width, length + width / 2)
	h.BackgroundColor3 = INK
	h.BorderSizePixel = 0
	h.ZIndex = 4
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = h
	h.Parent = arm
	arm.Parent = dial
	return arm
end

local function face(part: BasePart, side: Enum.NormalId, trim: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Clock" .. side.Name
	gui.Face = side
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 64
	gui.LightInfluence = 0.7
	gui.Brightness = 1.2
	gui.MaxDistance = StreetClocks.REACH + 80
	gui.ResetOnSpawn = false
	-- The rim: the district's trim colour (gilt, brass), a soft dark edge outside it.
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.fromScale(1, 1)
	rim.BackgroundColor3 = trim
	rim.BorderSizePixel = 0
	round(rim)
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.Thickness = 1.5
	edge.Transparency = 0.4
	edge.Parent = rim
	rim.Parent = gui
	local dial = Instance.new("Frame")
	dial.Name = "Dial"
	dial.AnchorPoint = Vector2.new(0.5, 0.5)
	dial.Position = UDim2.fromScale(0.5, 0.5)
	dial.Size = UDim2.fromScale(0.86, 0.86)
	dial.BackgroundColor3 = DIAL
	dial.BorderSizePixel = 0
	dial.ZIndex = 2
	round(dial)
	-- A soft shade round the dial's edge, so it reads as glass in a bezel rather than a flat disc.
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#d9cfb8"))
	shade.Rotation = 90
	shade.Parent = dial
	dial.Parent = rim
	-- Hour marks: twelve, the quarters longer and in the trim colour.
	for i = 0, 11 do
		local arm = Instance.new("Frame")
		arm.Name = "Mark"
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = UDim2.fromScale(1, 1)
		arm.BackgroundTransparency = 1
		arm.Rotation = i * 30
		arm.ZIndex = 3
		local quarter = i % 3 == 0
		local m = Instance.new("Frame")
		m.AnchorPoint = Vector2.new(0.5, 0)
		m.Position = UDim2.fromScale(0.5, 0.05)
		m.Size = UDim2.fromScale(if quarter then 0.07 else 0.035, if quarter then 0.14 else 0.09)
		m.BackgroundColor3 = if quarter then trim else INK
		m.BorderSizePixel = 0
		m.ZIndex = 3
		local mc = Instance.new("UICorner")
		mc.CornerRadius = UDim.new(0.5, 0)
		mc.Parent = m
		m.Parent = arm
		arm.Parent = dial
	end
	hand(dial, "Hour", 0.27, 0.06)
	hand(dial, "Minute", 0.4, 0.035)
	local cap = Instance.new("Frame")
	cap.Name = "Cap"
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.5, 0.5)
	cap.Size = UDim2.fromScale(0.1, 0.1)
	cap.BackgroundColor3 = trim
	cap.BorderSizePixel = 0
	cap.ZIndex = 5
	round(cap)
	cap.Parent = dial
	gui.Parent = part
end

-- The hands' angles (degrees, clockwise from 12) for a time of day in hours.
-- The town's time in hours (12 at noon).
function StreetClocks.hour(): number
	return clock.townHour(ClockShift.now())
end

function StreetClocks.angles(hours: number): (number, number)
	local h = hours % 12
	return h * 30, (hours % 1) * 360
end

local function setTime(part: BasePart, hourAngle: number, minuteAngle: number)
	for _, gui in part:GetChildren() do
		if gui:IsA("SurfaceGui") then
			local dial = gui:FindFirstChild("Rim") and (gui :: any).Rim:FindFirstChild("Dial")
			if dial then
				local h = dial:FindFirstChild("Hour") :: GuiObject?
				local m = dial:FindFirstChild("Minute") :: GuiObject?
				if h and m then
					h.Rotation = hourAngle
					m.Rotation = minuteAngle
				end
			end
		end
	end
end

function StreetClocks.start()
	local parts: { [BasePart]: boolean } = {}
	local function add(p: Instance)
		if not p:IsA("BasePart") or parts[p] then
			return
		end
		local hex = p:GetAttribute("ClockTrim")
		local ok, trim = pcall(Color3.fromHex, if type(hex) == "string" then hex else "#c9a45c")
		local colour = if ok then trim else Color3.fromHex("#c9a45c")
		face(p, Enum.NormalId.Front, colour)
		face(p, Enum.NormalId.Back, colour)
		parts[p] = true
		local a, b = StreetClocks.angles(StreetClocks.hour())
		setTime(p, a, b)
	end
	local ok = pcall(function()
		for _, p in CollectionService:GetTagged("StreetClock") do
			add(p)
		end
		CollectionService:GetInstanceAddedSignal("StreetClock"):Connect(add)
		CollectionService:GetInstanceRemovedSignal("StreetClock"):Connect(function(p: Instance)
			parts[p :: BasePart] = nil
		end)
	end)
	if not ok then
		return
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		acc = 0
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local at = cam.CFrame.Position
		local a, b = StreetClocks.angles(StreetClocks.hour())
		for part in parts do
			if not part.Parent then
				parts[part] = nil
				continue
			end
			if (part.Position - at).Magnitude <= StreetClocks.REACH then
				setTime(part, a, b)
			end
		end
	end)
end

return StreetClocks
