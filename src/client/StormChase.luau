--!strict
-- Chasing the storm (rules and Kegan's approved pay in shared/Storms; the server checks and pays:
-- server/Storms; the storm itself: client/Storms; the cards: Popups/Storms):
--   * PROBE (G, a gamepad's L1, or the phone button by DRIFT) in a car within Storms.NEAR of the
--     funnel, or where it'll touch down: a pod is set down on the road for everyone to see. Its
--     red light blinks until the funnel passes: green for a hit, gold for a direct hit, off for a
--     miss. The pods left this storm show on the button.
--   * PHOTO (T, L1, or the phone button by SPRINT) on foot with the funnel down within
--     PHOTO_REACH: a flash, and the server scores it 1 to 3 stars from where the camera points.
--   * the radar card in the top-centre stack ("StormCard") once you're near: the funnel's blip
--     round you, its rating, what it's doing and the wind. (Far away the same slot holds the
--     STORM WARNING card: Popups/Storms.)
--   * the wind: near the funnel your car is pushed round it (Heavy Plating halves it); drive into
--     it (or walk) and you're lifted, spun up and set down EJECT studs away, unhurt, but swept away:
--     you're out of the chase for Storms.OUT seconds. Never in a race, a job, a heist or a story mission.
--   * Radar Lock: the way it's heading, a dotted line on the ground, for you alone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Storms")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local AvatarMotion = require(script.Parent.AvatarMotion) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local PlaceBanner = require(script.Parent.PlaceBanner) :: any

local Chase = {}

Chase.RADAR_NEAR = 1200 -- studs: nearer than this (storm on) the radar card shows
Chase.WIND = 120 -- studs past the funnel's edge the wind reaches
Chase.PUSH = 16 -- studs a second at the funnel's edge
Chase.LIFT_TIME = 2.6
Chase.LIFT_AGAIN = 8 -- seconds before it can lift you again
Chase.BUTTON = 72
Chase.CARD_W = 360
Chase.CARD_H = 96

-- Hooks for the cards (Popups/Storms): a probe's result (from the server), a photo's.
Chase.onNews = nil :: ((n: any) -> ())?
Chase.onPhoto = nil :: ((r: any) -> ())?
Chase.onWhy = nil :: ((text: string) -> ())?
-- Swept away by storm st (Rules.at), out of the chase until `out` (server time); and storm i has blown itself out.
Chase.onSwept = nil :: ((st: any, out: number) -> ())?
Chase.onOver = nil :: ((i: number) -> ())?

local player = Players.LocalPlayer
local INK = Color3.fromHex("#1b1f24")
local YELLOW = Color3.fromHex("#ffd23f")
local ORANGE = Color3.fromHex("#ff7a1a")

local function now(): number
	return workspace:GetServerTimeNow()
end

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Chase.record(): any
	return Rules.decode(player:GetAttribute("Storm"))
end

-- A race, a job shift, a heist, a story mission or a drift battle: no probes, no wind, no lift.
function Chase.busy(): boolean
	if RaceLock.active() or CarDrive.held then
		return true
	end
	for _, a in { "JobKind", "Heist", "AfterDarkBattle", "Racing" } do
		local v = player:GetAttribute(a)
		if v ~= nil and v ~= false then
			return true
		end
	end
	return false
end

local function remote(): RemoteFunction?
	local rem = ReplicatedStorage:FindFirstChild("Cartopia")
	return rem and rem:FindFirstChild("Storm") :: RemoteFunction?
end

local WHY = {
	["need a car"] = "🚗 Probes drop from a car",
	["on foot"] = "🚶 Step out of the car for a photo",
	["too far"] = "🌪️ Get closer to the storm",
	["no probes"] = "📡 No probes left this storm",
	["behind"] = "🌪️ It's heading away! Get in front of it",
	["no storm"] = "🌪️ The storm's gone",
	["no funnel"] = "🌪️ Wait for the funnel to touch down",
	out = "🌪️ Swept away! Your radar shows when you're back in",
	busy = "Finish what you're doing first",
}

local function why(w: string?)
	local text = w and WHY[w]
	if text and Chase.onWhy then
		Chase.onWhy(text)
	end
end

-- ---- The buttons ---------------------------------------------------------------------------------

type Btn = { frame: Frame, face: TextButton, icon: TextLabel, label: TextLabel, badge: Frame, count: TextLabel }

local gui: ScreenGui? = nil
local probeBtn: Btn? = nil
local photoBtn: Btn? = nil
local flash: Frame? = nil
local busyPress = false

local function makeButton(parent: Instance, name: string, icon: string, label: string, ring: Color3, onPress: () -> ()): Btn
	local S = Chase.BUTTON
	local b = Ui.new("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(S, S),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.25,
		Visible = false,
		Parent = parent,
	}, { Ui.round(), Ui.stroke(3, ring) })
	local ic = Ui.text({ Text = icon, TextSize = 26, Position = UDim2.new(0, 0, 0.5, -26), Size = UDim2.new(1, 0, 0, 32), Parent = b })
	local lb = Ui.text({ Text = label, TextSize = 12, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 16), Parent = b })
	-- The probes left: a round yellow count on the button's shoulder.
	local badge = Ui.new("Frame", { Name = "Left", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = YELLOW, Visible = false, ZIndex = 3, Parent = b }, { Ui.round(), Ui.stroke(2, INK) })
	local count = Ui.text({ Text = "3", TextSize = 16, Size = UDim2.fromScale(1, 1), TextColor3 = INK, ZIndex = 4, Parent = badge })
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			onPress()
		end
	end)
	-- A frame for the type: the button itself is the frame here.
	return { frame = b :: any, face = b, icon = ic, label = lb, badge = badge, count = count }
end

-- Where a button goes: on a phone, just left of the leftmost of BOOST/SPRINT and DRIFT, bottoms
-- level (client/GetIn's buttons); else BOOST's laptop spot (a laptop has no BOOST button).
local function place(b: Btn)
	local g = gui
	if not g then
		return
	end
	local pg = player:FindFirstChild("PlayerGui")
	local getIn = pg and pg:FindFirstChild("GetIn")
	local left: GuiObject? = nil
	if getIn and UserInputService.TouchEnabled then
		for _, n in { "Boost", "Drift" } do
			local o = getIn:FindFirstChild(n) :: GuiObject?
			if o and o:IsA("GuiObject") and o.Visible and (not left or o.AbsolutePosition.X < left.AbsolutePosition.X) then
				left = o
			end
		end
	end
	if left then
		local gx, gy = g.AbsolutePosition.X, g.AbsolutePosition.Y
		local right = left.AbsolutePosition.X - gx - 14
		local bottom = left.AbsolutePosition.Y + left.AbsoluteSize.Y - gy
		b.frame.Position = UDim2.fromOffset(math.floor(right + 0.5), math.floor(bottom + 0.5))
	else
		b.frame.Position = UDim2.new(1, -200, 1, -110)
	end
end

function Chase.probe()
	if busyPress then
		return
	end
	local r = remote()
	if not r then
		return
	end
	busyPress = true
	pcall(Sfx.click)
	task.spawn(function()
		local ok, res = pcall(function()
			return (r :: RemoteFunction):InvokeServer("probe")
		end)
		busyPress = false
		if ok and type(res) == "table" then
			if res.ok then
				pcall(Sfx.play, "rescue-clunk", { volume = 0.3 })
				if Chase.onWhy then
					Chase.onWhy(`📡 Probe down! {res.left or 0} left`)
				end
			else
				why(res.why)
			end
		end
	end)
end

local function flashNow()
	local f = flash
	if not f then
		return
	end
	f.BackgroundTransparency = 0.15
	task.spawn(function()
		for i = 1, 9 do
			task.wait(0.03)
			f.BackgroundTransparency = 0.15 + i * 0.095
		end
		f.BackgroundTransparency = 1
	end)
end

function Chase.photo()
	if busyPress then
		return
	end
	local r = remote()
	local cam = workspace.CurrentCamera
	if not r or not cam then
		return
	end
	busyPress = true
	flashNow()
	pcall(Sfx.click)
	local eye, look = cam.CFrame.Position, cam.CFrame.LookVector
	task.spawn(function()
		local ok, res = pcall(function()
			return (r :: RemoteFunction):InvokeServer("photo", eye, look)
		end)
		busyPress = false
		if ok and type(res) == "table" then
			if res.ok then
				if Chase.onPhoto then
					Chase.onPhoto(res)
				end
			else
				why(res.why)
			end
		end
	end)
end

-- ---- The radar card ------------------------------------------------------------------------------

type Radar = { card: Frame, face: Frame, disc: Frame, blip: Frame, ring: Frame, badge: Frame, rating: TextLabel, phase: TextLabel, dist: TextLabel, wind: Frame, windFill: Frame }
local radar: Radar? = nil

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function closeRadar()
	local r = radar
	if r then
		radar = nil
		r.card.Name = "StormCardOut"
		Motion.out(r.card)
		RacewayHud.layout()
	end
end

local function openRadar(root: Instance): Radar
	local W, H = Chase.CARD_W, Chase.CARD_H
	local shadow, face = Ui.shadowed({ Name = "StormCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	shadow:SetAttribute("Radar", true)
	-- The radar disc: green rings, you in the middle (pointing the way the camera looks), the
	-- funnel's blip where it is.
	local D = H - 20
	local disc = Ui.new("Frame", { Name = "Radar", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(D, D), BackgroundColor3 = Color3.fromHex("#0b2a1c"), ClipsDescendants = true, ZIndex = 21, Parent = face }, { Ui.round(), Ui.stroke(2.5, Color3.fromHex("#3ee08f")) })
	Ui.gradient("#13402a", "#071a10").Parent = disc
	for _, k in { 0.66, 0.33 } do
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(k, k), BackgroundTransparency = 1, ZIndex = 22, Parent = disc }, { Ui.round(), Ui.stroke(1.5, Color3.fromHex("#3ee08f"), 0.55) })
	end
	Ui.new("Frame", { Name = "Me", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Ui.WHITE, ZIndex = 24, Parent = disc }, { Ui.round(), Ui.stroke(1.5, INK) })
	local ring = Ui.new("Frame", { Name = "Reach", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, ZIndex = 23, Parent = disc }, { Ui.round(), Ui.stroke(2, Color3.fromHex("#ffd23f"), 0.2) })
	local blip = Ui.new("Frame", { Name = "Funnel", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromHex("#ff4d4d"), ZIndex = 25, Parent = disc }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	local x = D + 22
	-- The rating: a coloured badge with EF3 on it, then what it's doing and how far.
	local badge = Ui.new("Frame", { Name = "Rating", Position = UDim2.fromOffset(x, 12), Size = UDim2.fromOffset(64, 32), BackgroundColor3 = Ui.WHITE, ZIndex = 21, Parent = face }, { Ui.corner(10), Ui.stroke(2, INK) })
	local rating = Ui.text({ Text = "EF0", TextSize = 22, Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 22, Parent = badge })
	local phase = Ui.text({ Text = "", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x + 74, 14), Size = UDim2.new(1, -x - 84, 0, 28), Stroke = 2, ZIndex = 21, Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 13, Parent = phase })
	phase.TextScaled = true
	local dist = Ui.text({ Text = "", TextSize = 18, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 50), Size = UDim2.new(0, 110, 0, 30), TextColor3 = Color3.fromHex("#cfe0f0"), ZIndex = 21, Parent = face })
	-- The wind bar: fills as the pull gets stronger near the funnel.
	local wind = Ui.new("Frame", { Name = "Wind", Position = UDim2.fromOffset(x + 134, 56), Size = UDim2.new(1, -x - 148, 0, 18), BackgroundColor3 = Color3.fromHex("#0b1220"), ZIndex = 21, Parent = face }, { Ui.round(), Ui.stroke(1.5, Color3.fromHex("#8fb3d9"), 0.4) })
	Ui.text({ Text = "💨", TextSize = 16, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -4, 0.5, 0), Size = UDim2.fromOffset(20, 20), ZIndex = 22, Parent = wind })
	local windFill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Ui.WHITE, ZIndex = 22, Parent = wind }, { Ui.round() }), 18)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.fromHex("#9be7ff"), Color3.fromHex("#ff5a5a"))
	g.Parent = windFill
	local r = { card = shadow, face = face, disc = disc, blip = blip, ring = ring, badge = badge, rating = rating, phase = phase, dist = dist, wind = wind, windFill = windFill }
	radar = r
	RacewayHud.layout()
	Motion.pop(shadow)
	return r
end

-- core: seconds held in the core ring (nil: not in it). out: swept away, until then (server time).
local function drawRadar(r: Radar, st: any, at: Vector3, windK: number, core: number?, out: number?)
	local rt = st.storm.rating
	r.badge.BackgroundColor3 = Color3.fromHex(rt.color)
	r.rating.Text = rt.name
	local t = now()
	r.phase.TextColor3 = if out then ORANGE elseif core then YELLOW else Ui.WHITE
	if out then
		local again, same = Rules.chaseAgain(st.storm, out, t)
		r.phase.Text = `{if same then "BACK IN" else "NEXT CHASE"} {string.upper(Rules.clock(math.max(0, again - t)))}`
	elseif core then
		r.phase.Text = `CORE PUNCH {math.max(1, math.ceil(Rules.CORE_SECS - core))}`
	elseif st.phase == "form" then
		r.phase.Text = `TOUCHDOWN {Rules.clock(math.max(0, st.next - t))}`
	elseif st.phase == "tornado" then
		r.phase.Text = "ON THE GROUND"
	else
		r.phase.Text = "ROPING OUT"
	end
	local d = Vector2.new(st.x - at.X, st.z - at.Z)
	r.dist.Text = `{Ui.commas(math.floor(d.Magnitude / 10 + 0.5) * 10)} studs`
	-- Turned to the camera: up on the disc is the way you're looking.
	local cam = workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else Vector3.new(0, 0, -1)
	local yaw = math.atan2(-look.X, -look.Z)
	local c, s = math.cos(yaw), math.sin(yaw)
	local rx = d.X * c - d.Y * s
	local rz = d.X * s + d.Y * c
	local SPAN = Chase.RADAR_NEAR -- the disc's edge
	local k = math.min(1, d.Magnitude / SPAN)
	local m = math.max(d.Magnitude, 1)
	local px, pz = rx / m * k * 0.46, rz / m * k * 0.46
	r.blip.Position = UDim2.fromScale(0.5 + px, 0.5 + pz)
	-- The probe reach round the funnel, to scale.
	-- (Its drawn size in UI units: AbsoluteSize is screen pixels, off under the HUD's UIScale.)
	local D = r.disc.Size.X.Offset
	local reach = math.max(10, Rules.NEAR / SPAN * D * 0.92)
	r.ring.Position = r.blip.Position
	r.ring.Size = UDim2.fromOffset(reach, reach)
	r.ring.Visible = st.phase ~= "rope"
	r.windFill.Size = UDim2.new(math.clamp(windK, 0, 1), 0, 1, 0)
end

-- (The previews draw the radar card and the buttons on their own.)
function Chase._radar(root: Instance, st: any, at: Vector3, windK: number, core: number?, out: number?): any
	local r = openRadar(root)
	drawRadar(r, st, at, windK, core, out)
	return r
end
function Chase._buttons(parent: Instance): (any, any)
	local a = makeButton(parent, "Probe", "📡", "PROBE", YELLOW, function() end)
	local b = makeButton(parent, "Photo", "📸", "PHOTO", ORANGE, function() end)
	return a, b
end

-- ---- Pods ----------------------------------------------------------------------------------------

type Pod = { model: Model, cap: BasePart, light: BasePart, lamp: PointLight, base: CFrame, result: string? }
local pods: { [Instance]: Pod } = {}

local function part(model: Model, name: string, shape: Enum.PartType?, size: Vector3, cf: CFrame, color: string, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- The probe pod (the plan's picture): a yellow and black drum on three folding legs, a spinning
-- cup cap and an antenna on top, and a lamp that blinks red until the funnel's been by.
local function buildPod(at: Vector3, mine: boolean): Pod
	local model = Instance.new("Model")
	model.Name = "StormPod"
	local base = CFrame.new(at) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	local up = CFrame.Angles(0, 0, math.pi / 2)
	-- Legs: three struts out to feet pads.
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		local foot = base * CFrame.new(math.cos(a) * 1.9, 0.15, math.sin(a) * 1.9)
		local hip = base * CFrame.new(math.cos(a) * 0.7, 1.6, math.sin(a) * 0.7)
		local mid = hip.Position:Lerp(foot.Position, 0.5)
		local len = (hip.Position - foot.Position).Magnitude
		part(model, "Leg", nil, Vector3.new(0.22, len, 0.22), CFrame.lookAt(mid, foot.Position) * CFrame.Angles(math.pi / 2, 0, 0), "#2b2f36", Enum.Material.Metal)
		part(model, "Foot", Enum.PartType.Cylinder, Vector3.new(0.18, 0.7, 0.7), foot * up, "#1b1f24", Enum.Material.Metal)
		-- The fold hinge where the leg meets the drum.
		part(model, "Hinge", Enum.PartType.Cylinder, Vector3.new(0.35, 0.3, 0.3), hip * CFrame.Angles(0, -a, 0), "#8a9099", Enum.Material.Metal)
	end
	-- The drum: yellow with black hazard bands, a darker base ring and bolted lid.
	part(model, "Drum", Enum.PartType.Cylinder, Vector3.new(2.2, 1.8, 1.8), base * CFrame.new(0, 2.3, 0) * up, "#ffd23f")
	part(model, "Band", Enum.PartType.Cylinder, Vector3.new(0.3, 1.86, 1.86), base * CFrame.new(0, 1.65, 0) * up, "#1b1f24")
	part(model, "Band", Enum.PartType.Cylinder, Vector3.new(0.22, 1.86, 1.86), base * CFrame.new(0, 2.95, 0) * up, "#1b1f24")
	part(model, "Lid", Enum.PartType.Cylinder, Vector3.new(0.25, 1.95, 1.95), base * CFrame.new(0, 3.5, 0) * up, "#2b2f36", Enum.Material.Metal)
	part(model, "Sticker", nil, Vector3.new(0.05, 0.6, 0.9), base * CFrame.new(0.91, 2.3, 0), "#ff7a1a")
	-- The antenna (a whip off the lid's rim, under the cups' sweep) and its lamp.
	part(model, "Antenna", nil, Vector3.new(0.08, 1.1, 0.08), base * CFrame.new(0.72, 4.15, 0.3), "#c9ced6", Enum.Material.Metal)
	local light = part(model, "Lamp", Enum.PartType.Ball, Vector3.new(0.38, 0.38, 0.38), base * CFrame.new(0.72, 4.75, 0.3), "#ff3b3b", Enum.Material.Neon)
	local lamp = Instance.new("PointLight")
	lamp.Color = Color3.fromHex("#ff3b3b")
	lamp.Range = 10
	lamp.Brightness = 2
	lamp.Shadows = false
	lamp.Parent = light
	-- The cup cap (spins) on its mast up the middle: a hub, three arms and cups.
	part(model, "Mast", Enum.PartType.Cylinder, Vector3.new(1.6, 0.16, 0.16), base * CFrame.new(0, 4.4, 0) * up, "#8a9099", Enum.Material.Metal)
	local capCf = base * CFrame.new(0, 5.25, 0)
	local cap = part(model, "Cap", Enum.PartType.Cylinder, Vector3.new(0.5, 0.35, 0.35), capCf * up, "#2b2f36", Enum.Material.Metal)
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		local arm = part(model, "Arm", nil, Vector3.new(0.9, 0.08, 0.08), capCf * CFrame.Angles(0, a, 0) * CFrame.new(0.45, 0, 0), "#c9ced6", Enum.Material.Metal)
		local cup = part(model, "Cup", Enum.PartType.Ball, Vector3.new(0.38, 0.38, 0.38), capCf * CFrame.Angles(0, a, 0) * CFrame.new(0.9, 0, 0), "#f4f6f8")
		for _, p in { arm, cup } do
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = cap, p
			w.Parent = p
			-- (Carried by the anchored hub as it turns.)
			p.Anchored = false
		end
	end
	if mine then
		-- Yours: a tall yellow pennant beside it, so you can find it in the grass.
		part(model, "FlagPole", Enum.PartType.Cylinder, Vector3.new(7.2, 0.12, 0.12), base * CFrame.new(1.9, 3.6, 0) * up, "#dfe4e8", Enum.Material.Metal)
		part(model, "Flag", Enum.PartType.Block, Vector3.new(2, 1.1, 0.06), base * CFrame.new(2.95, 6.55, 0), "#ffd23f", Enum.Material.Fabric)
	end
	model.PrimaryPart = cap
	model.Parent = workspace
	return { model = model, cap = cap, light = light, lamp = lamp, base = capCf, result = nil }
end

Chase._pod = function(at: Vector3, mine: boolean): any
	return buildPod(at, mine)
end

local function podResult(pod: Pod, result: string?)
	if pod.result == result then
		return
	end
	pod.result = result
	if result == "hit" or result == "direct" then
		local c = if result == "direct" then "#ffd23f" else "#3ee08f"
		pod.light.Color = Color3.fromHex(c)
		pod.lamp.Color = Color3.fromHex(c)
	elseif result == "miss" then
		pod.light.Color = Color3.fromHex("#4a4f57")
		pod.light.Material = Enum.Material.SmoothPlastic
		pod.lamp.Enabled = false
	end
end

local function watchPods()
	local folder = workspace:WaitForChild("StormPods", math.huge)
	local function add(p: Instance)
		if not p:IsA("BasePart") or pods[p] then
			return
		end
		local pod = buildPod(p.Position, p:GetAttribute("Owner") == player.UserId)
		pods[p] = pod
		podResult(pod, p:GetAttribute("Result") :: string?)
		p:GetAttributeChangedSignal("Result"):Connect(function()
			podResult(pod, p:GetAttribute("Result") :: string?)
		end)
	end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(function(p: Instance)
		local pod = pods[p]
		if pod then
			pods[p] = nil
			pod.model:Destroy()
		end
	end)
	for _, p in folder:GetChildren() do
		add(p)
	end
end

local function stepPods(clock: number, dt: number)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	for _, pod in pods do
		if (pod.base.Position - eye).Magnitude > 400 then
			continue
		end
		-- The cups spin with the wind; the lamp blinks till it's decided, then glows.
		local spin = if pod.result then 4 else 9
		pod.cap.CFrame = pod.cap.CFrame * CFrame.Angles(spin * dt, 0, 0)
		if pod.result == nil then
			local on = (clock * 2) % 1 < 0.5
			pod.light.Transparency = if on then 0 else 0.7
			pod.lamp.Enabled = on
		elseif pod.result ~= "miss" then
			pod.light.Transparency = 0
			pod.lamp.Enabled = true
		end
	end
end

-- ---- Radar Lock: the way it's heading --------------------------------------------------------------

local dots: { BasePart } = {}
local DOTS = 14

local function groundY(x: number, z: number, near: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { workspace:FindFirstChild("StormFx") }
	if player.Character then
		table.insert(ex, player.Character)
	end
	params.FilterDescendantsInstances = ex :: { Instance }
	local hit = workspace:Raycast(Vector3.new(x, near + 200, z), Vector3.new(0, -500, 0), params)
	return if hit then hit.Position.Y else near
end

local function stepRadarLock(st: any, at: Vector3?, on: boolean)
	if not on or not at or st.phase == "calm" or st.phase == "rope" then
		for _, d in dots do
			d.Transparency = 1
		end
		return
	end
	if #dots == 0 then
		local folder = Instance.new("Folder")
		folder.Name = "StormRadarLock"
		folder.Parent = workspace
		for i = 1, DOTS do
			local p = Instance.new("Part")
			p.Name = "Way"
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(0.12, 3.2, 3.2)
			p.Color = Color3.fromHex("#ff5a5a")
			p.Material = Enum.Material.Neon
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Transparency = 1
			p.Parent = folder
			dots[i] = p
		end
	end
	local s = st.storm
	local t = now()
	-- The next 90 s of its path, from where it is (or will touch down).
	local from = math.max(t, s.touch)
	for i = 1, DOTS do
		local tt = math.min(s.lift, from + i * 90 / DOTS)
		local x, z = Rules.pathAt(s, Rules.progress(s, tt))
		local y = groundY(x, z, at.Y)
		local d = dots[i]
		d.CFrame = CFrame.new(x, y + 0.1, z) * CFrame.Angles(0, 0, math.pi / 2)
		d.Transparency = 0.25 + 0.5 * (i / DOTS)
	end
end

-- ---- The wind and the lift -------------------------------------------------------------------------

local lifting: { t0: number, from: Vector3, cx: number, cz: number, a0: number, r0: number, out: Vector3, yaw: number, prev: any, mine: any }? = nil
local liftedAt = -math.huge
-- (The storm that's swept you away, and till when: known here at once, before the server's word is
-- back.)
local sweptBy, sweptTill = -1, 0

-- Swept away by this storm: when you're back in (server time). nil: you're not out.
function Chase.out(st: any, rec: any): number?
	local till = math.max(if sweptBy == st.i then sweptTill else 0, if rec.storm == st.i then rec.out else 0)
	return if now() < till then till else nil
end

-- Caught: the server's told, and the card comes once you're down.
local function swept(st: any)
	if sweptBy == st.i and now() < sweptTill then
		return
	end
	local first = Chase.out(st, Chase.record()) == nil
	local till = Rules.outUntil(st.storm, now())
	if first then
		sweptBy, sweptTill = st.i, till
	end
	-- (No arrival title over it: one that's due waits, and then for the card.)
	PlaceBanner.yieldFor(Chase.LIFT_TIME + 1)
	if not first then
		return
	end
	task.spawn(function()
		local r = remote()
		if r then
			pcall(function()
				(r :: RemoteFunction):InvokeServer("swept")
			end)
		end
	end)
	task.delay(Chase.LIFT_TIME + 0.5, function()
		if Chase.onSwept then
			Chase.onSwept(st, till)
		end
	end)
end

-- Where the funnel carries you, k (0..1) of the way: up its side in a spiral (two turns), then out
-- and down to where you land.
local function liftPath(L: any, width: number, k: number): (Vector3, number)
	local up = math.sin(math.min(k / 0.75, 1) * math.pi * 0.5)
	local a = L.a0 - k * math.pi * 2.25 -- (anticlockwise from above, as it turns)
	local rr = L.r0 + (width * 0.4 - L.r0) * math.min(k * 2, 1)
	local high = 30 + width * 0.3
	local spiral = Vector3.new(L.cx + math.cos(a) * rr, L.from.Y + up * high, L.cz + math.sin(a) * rr)
	local out = math.clamp((k - 0.62) / 0.38, 0, 1)
	local e = out * out * (3 - 2 * out)
	return spiral:Lerp(L.out + Vector3.new(0, (1 - e) * high * (1 - e), 0), e), e
end

-- On foot: whirled up limp, tumbling, and set down on your feet.
local walking = false
local function liftOnFoot(root: BasePart, st: any)
	local hum = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if walking or not hum or hum.Health <= 0 then
		return
	end
	walking = true
	liftedAt = os.clock()
	swept(st)
	pcall(Sfx.play, "rescue-rumble", { volume = 0.3 })
	local p = root.Position
	local a0 = math.atan2(p.Z - st.z, p.X - st.x)
	local aOut = a0 - math.pi * 2.25
	local ox, oz = st.x + math.cos(aOut) * Rules.EJECT, st.z + math.sin(aOut) * Rules.EJECT
	local L = { from = p, cx = st.x, cz = st.z, a0 = a0, r0 = math.max(Vector2.new(p.X - st.x, p.Z - st.z).Magnitude, 4), out = Vector3.new(ox, groundY(ox, oz, p.Y) + 3.2, oz) }
	local width = st.width
	hum.PlatformStand = true
	task.spawn(function()
		local t0 = os.clock()
		while root.Parent and hum.Health > 0 do
			local k = (os.clock() - t0) / Chase.LIFT_TIME
			if k >= 1 then
				break
			end
			local pos, e = liftPath(L, width, k)
			local spin = (1 - e) * (1 - e)
			root.CFrame = CFrame.new(pos) * CFrame.Angles(math.sin(k * 11) * 1.2 * spin, k * 16, math.cos(k * 9) * 1.2 * spin)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			RunService.Heartbeat:Wait()
		end
		if root.Parent then
			root.CFrame = CFrame.new(L.out) * CFrame.Angles(0, aOut, 0)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		hum.PlatformStand = false
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
		walking = false
	end)
end

local function startLift(root: BasePart, st: any)
	local p = root.Position
	local a0 = math.atan2(p.Z - st.z, p.X - st.x)
	local r0 = Vector2.new(p.X - st.x, p.Z - st.z).Magnitude
	-- Set down EJECT studs out from the funnel, the way it carried you (a quarter turn on).
	local aOut = a0 - math.pi * 2.25
	local ox, oz = st.x + math.cos(aOut) * Rules.EJECT, st.z + math.sin(aOut) * Rules.EJECT
	local oy = groundY(ox, oz, p.Y)
	local prev = CarDrive.hooks
	local L = { t0 = os.clock(), from = p, cx = st.x, cz = st.z, a0 = a0, r0 = math.max(r0, 4), out = Vector3.new(ox, oy + 3.5, oz), yaw = 0, prev = prev, mine = nil :: any }
	lifting = L
	liftedAt = os.clock()
	swept(st)
	pcall(Sfx.play, "rescue-rumble", { volume = 0.3 })
	CarDrive.shake(1)
	local width = st.width
	local mine = {
		ride = function(dt: number, r: BasePart, _h: Humanoid): boolean
			local k = (os.clock() - L.t0) / Chase.LIFT_TIME
			if k >= 1 then
				return false
			end
			local pos, e = liftPath(L, width, k)
			L.yaw += dt * (9 - 7 * e)
			r.CFrame = CFrame.new(pos) * CFrame.Angles(0, L.yaw, 0)
			r.AssemblyLinearVelocity = Vector3.zero
			r.AssemblyAngularVelocity = Vector3.zero
			return true
		end,
		air = function(): number
			return 0
		end,
		ground = function(): number
			return 0
		end,
		pose = function(): CFrame?
			local k = math.clamp((os.clock() - L.t0) / Chase.LIFT_TIME, 0, 1)
			local roll = math.sin(k * math.pi) * 0.9
			return CFrame.Angles(roll * math.sin(k * 20), 0, roll * math.cos(k * 17))
		end,
	}
	L.mine = mine
	CarDrive.hooks = mine
end

local function stepLift(root: BasePart?)
	local L = lifting
	if not L then
		return
	end
	if os.clock() - L.t0 >= Chase.LIFT_TIME or not root or not CarDrive.isActive() then
		lifting = nil
		if CarDrive.hooks == L.mine then
			CarDrive.hooks = L.prev
		end
		if root and CarDrive.isActive() then
			local d = Vector3.new(L.out.X - L.cx, 0, L.out.Z - L.cz)
			local cf = CFrame.lookAt(L.out, L.out + (if d.Magnitude > 0.1 then Vector3.new(d.Z, 0, -d.X).Unit else Vector3.new(0, 0, -1)))
			CarDrive.place(cf)
			CarDrive.shake(0.6)
			pcall(Sfx.play, "rescue-land-car", { volume = 0.3 })
		end
	end
end

-- How strong the wind is where you are (0 out of reach .. 1 at the funnel's edge).
local function windAt(st: any, at: Vector3): (number, number)
	if st.phase ~= "tornado" and st.phase ~= "rope" then
		return 0, math.huge
	end
	local d = Vector2.new(at.X - st.x, at.Z - st.z).Magnitude
	local edge = st.width / 2
	return math.clamp(1 - (d - edge) / Chase.WIND, 0, 1), d
end

-- The same for anyone on foot at `at`, and the way to the funnel: none of it under the ground or up in the clouds.
local footAt, footSt = -1, nil :: any
function Chase.windOnFoot(at: Vector3): (number, Vector3)
	-- (One look at the storm a frame does for everyone.)
	local t = now()
	if math.abs(t - footAt) > 0.01 then
		footAt, footSt = t, Rules.at(t)
	end
	local st = footSt
	local k, d = windAt(st, at)
	if k <= 0 or d < 1 or math.abs(at.Y - Landscape.sample(at.X, at.Z).h) > 60 then
		return 0, Vector3.zero
	end
	return k, Vector3.new((st.x - at.X) / d, 0, (st.z - at.Z) / d)
end

-- ---- Each frame ----------------------------------------------------------------------------------

-- Seconds you've held the core ring (as server/Storms counts them), for the radar card.
local ringFor = 0
local lastStorm: number? = nil
local wasOut: number? = nil -- the storm you were out of a frame ago

local function step(dt: number)
	local st = Rules.at(now())
	local root = rootPart()
	local at = root and root.Position
	local inCar = CarDrive.isActive()
	local busy = Chase.busy()
	local rec = Chase.record()
	stepLift(root)
	local d = if at then Vector2.new(at.X - st.x, at.Z - st.z).Magnitude else math.huge
	local on = st.phase ~= "calm"
	local out = if on then Chase.out(st, rec) else nil
	-- (Back in, and you're told; never for a storm that ended first.)
	if out then
		wasOut = st.i
	elseif wasOut then
		if on and wasOut == st.i and Chase.onWhy then
			Chase.onWhy("🌪️ You're back in the chase!")
		end
		wasOut = nil
	end
	-- (A storm that's just blown itself out.)
	if on then
		lastStorm = st.i
	elseif lastStorm then
		local i = lastStorm
		lastStorm = nil
		if Chase.onOver then
			Chase.onOver(i)
		end
	end
	local coreLeft = not (rec.storm == st.i and rec.core)
	if st.phase == "tornado" and inCar and not busy and not out and coreLeft and not lifting and d >= st.width / 2 - 4 and d <= st.width / 2 + Rules.CORE_RING then
		ringFor += dt
	else
		ringFor = 0
	end
	-- The buttons.
	local menuOpen = false
	do
		-- (An open menu: client/Hud's "Panel", as Popups/Kit.menuOpen sees it.)
		local hr = hudRoot()
		menuOpen = hr ~= nil and hr:FindFirstChild("Panel") ~= nil
	end
	-- (Nor over a pop-up card.)
	local hudNow = hudRoot()
	local covered = menuOpen or (hudNow ~= nil and hudNow:FindFirstChild("Popup") ~= nil)
	local showProbe = on and not out and inCar and not busy and not covered and (st.phase == "form" or st.phase == "tornado") and d <= Rules.NEAR
	local showPhoto = on and not out and not inCar and not busy and not covered and (st.phase == "tornado" or st.phase == "rope") and st.width >= 1 and d <= Rules.PHOTO_REACH
	if probeBtn then
		probeBtn.frame.Visible = showProbe
		if showProbe then
			local left = Rules.probesFor(rec.kit) - (if rec.storm == st.i then rec.used else 0)
			probeBtn.badge.Visible = true
			probeBtn.count.Text = tostring(math.max(0, left))
			probeBtn.face.BackgroundTransparency = if left > 0 then 0.25 else 0.6
			place(probeBtn)
		end
	end
	if photoBtn then
		photoBtn.frame.Visible = showPhoto
		if showPhoto then
			place(photoBtn)
		end
	end
	-- The radar card.
	local wantRadar = on and at ~= nil and d <= Chase.RADAR_NEAR and not menuOpen
	local hud = hudRoot()
	if wantRadar and hud then
		-- (Popups/Storms' warning card gives the slot up once you're near.)
		local other = hud:FindFirstChild("StormCard")
		if other and not other:GetAttribute("Radar") then
			other.Name = "StormCardOut"
			Motion.out(other)
		end
		local r = radar or openRadar(hud)
		local k = if at then (windAt(st, at)) else 0
		drawRadar(r, st, at :: Vector3, k, if ringFor > 0 then ringFor else nil, out)
	elseif radar then
		closeRadar()
	end
	-- The wind and the lift (in your car, never in a race, job or mission).
	if at and root and inCar and not busy and not lifting then
		local k, dd = windAt(st, at)
		if k > 0 then
			local plating = Rules.hasKit(rec.kit, "plating")
			local push = Chase.PUSH * k * k * (if plating then 0.5 else 1) * dt
			local ox, oz = (at.X - st.x) / math.max(dd, 1), (at.Z - st.z) / math.max(dd, 1)
			-- Round it (anticlockwise, as it turns) and a little in.
			CarDrive.nudge((oz * 0.75 - ox * 0.35) * push, (-ox * 0.75 - oz * 0.35) * push)
			CarDrive.shake(k * 0.35)
			if Rules.caught(st, dd) and os.clock() - liftedAt > Chase.LIFT_AGAIN then
				startLift(root, st)
			end
		end
	end
	-- On foot, right in it (and standing on the ground out here, not in a tunnel under it).
	if at and root and not inCar and not busy and not walking and on and Rules.caught(st, d) and math.abs(at.Y - Landscape.sample(at.X, at.Z).h) < 60 and os.clock() - liftedAt > Chase.LIFT_AGAIN then
		liftOnFoot(root, st)
	end
	stepRadarLock(st, at, on and Rules.hasKit(rec.kit, "radar") and d <= Chase.RADAR_NEAR)
end

function Chase.start()
	AvatarMotion.wind = Chase.windOnFoot
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local g = Ui.new("ScreenGui", { Name = "StormChase", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 4, Parent = player:WaitForChild("PlayerGui") })
		gui = g
		probeBtn = makeButton(g, "Probe", "📡", "PROBE", YELLOW, Chase.probe)
		photoBtn = makeButton(g, "Photo", "📸", "PHOTO", ORANGE, Chase.photo)
		flash = Ui.new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Parent = g })
		-- Keys: G probe, T photo; a gamepad's L1 does whichever shows. (Not while typing.)
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or UserInputService:GetFocusedTextBox() then
				return
			end
			local probeOn = probeBtn ~= nil and probeBtn.frame.Visible
			local photoOn = photoBtn ~= nil and photoBtn.frame.Visible
			if input.KeyCode == Enum.KeyCode.G and probeOn then
				Chase.probe()
			elseif input.KeyCode == Enum.KeyCode.T and photoOn then
				Chase.photo()
			elseif input.KeyCode == Enum.KeyCode.ButtonL1 then
				if probeOn then
					Chase.probe()
				elseif photoOn then
					Chase.photo()
				end
			end
		end)
		-- The keyboard's letter on the laptop buttons.
		if not UserInputService.TouchEnabled then
			if probeBtn then
				probeBtn.label.Text = "PROBE (G)"
			end
			if photoBtn then
				photoBtn.label.Text = "PHOTO (T)"
			end
		end
		local rem = ReplicatedStorage:WaitForChild("Cartopia")
		local news = rem:WaitForChild("StormNews", math.huge) :: RemoteEvent
		news.OnClientEvent:Connect(function(n: any)
			if type(n) == "table" and Chase.onNews then
				Chase.onNews(n)
			end
		end)
		task.spawn(watchPods)
		RunService.Heartbeat:Connect(function(dt: number)
			local ok, err = pcall(step, math.min(dt, 0.1))
			if not ok then
				warn("StormChase:", err)
			end
			pcall(stepPods, os.clock(), dt)
		end)
	end)
end

return Chase
