--!strict
-- Car of the Night at the meet on this player's screen (shared/CarOfTheNight; server/CarOfTheNight
-- counts the 🔥 and pays; client/Popups/CarOfTheNight draws the cards):
--   - The turntable by each meet (shared/AfterDark's stand) has a prompt: driving, stopped on it,
--     G (gamepad: d-pad up) puts your car on show; otherwise G opens the Car of the Night card
--     (tonight's cars and their 🔥, how to show yours, what the winner gets). Not E: E gets you
--     out of the car.
--   - On show: your car turns slowly on the turntable for 20 seconds, the camera swinging round to
--     watch it from in front, while the crowd round it cheers (cameras up and flashing) and ON SHOW
--     floats over it. Everyone at the meet sees it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local COTN = require(Shared:WaitForChild("CarOfTheNight")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any

local CarOfTheNight = {}

-- What the remote's "no" means, for the toast.
CarOfTheNight.WHY = {
	closed = "The meet's over for tonight.",
	car = "Drive your car onto the turntable first.",
	stand = "Park in the middle of the turntable.",
	moving = "Stop on the turntable first.",
	busy = "Another car's on show. Wait for it to finish.",
	again = "Give the others a turn first!",
	own = "You can't vote for your own car.",
	voted = "You've already given your 🔥 tonight.",
	shown = "That car hasn't been on show tonight.",
}

-- The cards (Popups/CarOfTheNight sets these).
CarOfTheNight.onCard = nil :: (() -> ())?
CarOfTheNight.onWon = nil :: ((e: any) -> ())?
CarOfTheNight.onPaid = nil :: ((e: any) -> ())?
CarOfTheNight.onVoted = nil :: ((uid: number) -> ())?

local player = Players.LocalPlayer
local remote: RemoteEvent? = nil

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

function CarOfTheNight.toast(text: string)
	local root = hudRoot()
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

function CarOfTheNight.send(op: string, arg: any?)
	if remote then
		remote:FireServer(op, arg)
	end
end

-- Tonight's board (server/CarOfTheNight's workspace attribute), or an empty one.
local boardRaw: any, boardNow: { [string]: any } = nil, { rows = {} }
function CarOfTheNight.board(): { [string]: any }
	local raw = workspace:GetAttribute("CarOfNight")
	if raw == boardRaw then
		return boardNow
	end
	boardRaw = raw
	boardNow = CarOfTheNight.decode(raw)
	return boardNow
end
function CarOfTheNight.decode(raw: any): { [string]: any }
	if type(raw) == "string" then
		local ok, b = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(b) == "table" then
			b.rows = if type(b.rows) == "table" then b.rows else {}
			return b
		end
	end
	return { rows = {} }
end

-- How far round the turntable is t seconds into a show (eased in and out: it starts and stops
-- gently).
function CarOfTheNight.turnAt(t: number): number
	local k = math.clamp(t / COTN.SPIN, 0, 1)
	local e = k * k * (3 - 2 * k)
	return e * COTN.TURN * math.pi * 2
end

-- ---- The stand ---------------------------------------------------------------------------------

type Stand = {
	meet: any,
	spot: any,
	frame: CFrame, -- its middle on its top, turned as its sub-frame (+z toward the sign)
	prompt: ProximityPrompt,
	spokes: { { part: BasePart, rel: CFrame } },
	tag: BillboardGui,
	tagName: TextLabel,
}
local stand: Stand? = nil

local function meetModule(): any
	return require(script.Parent.AfterDark) :: any
end

local function driving(): (boolean, Model?, BasePart?)
	local character = player.Character
	local car = character and character:FindFirstChild("Car") :: Model?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return player:GetAttribute("Driving") == true and car ~= nil, car, root
end

local function onIt(spot: any, root: BasePart?): boolean
	if not root then
		return false
	end
	return COTN.onStand(spot, AD.layout(spot), root.Position.X, root.Position.Z)
end

local function buildStand(meet: any, spot: any): Stand
	local lay = AD.layout(spot)
	local st = lay.stand
	local x, z, y = COTN.standAt(spot, lay)
	local frame = CFrame.new(x, y, z) * CFrame.Angles(0, spot.yaw + st.turn, 0)
	local anchor = Instance.new("Part")
	anchor.Name = "CarOfNightPrompt"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = frame * CFrame.new(0, 3, 0)
	anchor.Parent = meet.model
	local p = Instance.new("ProximityPrompt")
	p.ObjectText = COTN.NAME
	p.ActionText = "Look"
	p.KeyboardKeyCode = Enum.KeyCode.G
	p.GamepadKeyCode = Enum.KeyCode.DPadUp
	p.HoldDuration = 0
	p.MaxActivationDistance = st.r + 7
	p.RequiresLineOfSight = false
	p.Parent = anchor
	p.Triggered:Connect(function()
		local on, _, root = driving()
		if on and onIt(spot, root) then
			CarOfTheNight.send("show")
		elseif CarOfTheNight.onCard then
			CarOfTheNight.onCard()
		end
	end)
	-- ON SHOW over the turntable while a car's on it.
	local tag = Instance.new("BillboardGui")
	tag.Name = "OnShow"
	tag.Size = UDim2.fromScale(12, 3.4)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 160
	tag.Enabled = false
	tag.Adornee = anchor
	local big = Instance.new("TextLabel")
	big.Name = "Big"
	big.BackgroundTransparency = 1
	big.Size = UDim2.fromScale(1, 0.62)
	big.Font = Enum.Font.LuckiestGuy
	big.TextScaled = true
	big.Text = "ON SHOW"
	big.TextColor3 = Color3.fromHex(AD.PINK)
	big.TextStrokeColor3 = Color3.fromHex("#2a0632")
	big.TextStrokeTransparency = 0
	big.Parent = tag
	local name = Instance.new("TextLabel")
	name.Name = "Who"
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromScale(0, 0.62)
	name.Size = UDim2.fromScale(1, 0.38)
	name.Font = Enum.Font.BuilderSansBold
	name.TextScaled = true
	name.Text = ""
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeColor3 = Color3.fromHex("#0b0f1c")
	name.TextStrokeTransparency = 0
	name.Parent = tag
	tag.Parent = anchor
	-- The turntable's spokes, which turn with a car on show.
	local spokes = {}
	local props = meet.model:FindFirstChild("Props")
	for _, k in (if props then props:GetChildren() else {}) do
		if k:IsA("BasePart") and k.Name == "OwlStandSpoke" then
			table.insert(spokes, { part = k, rel = frame:ToObjectSpace(k.CFrame) })
		end
	end
	return { meet = meet, spot = spot, frame = frame, prompt = p, spokes = spokes, tag = tag, tagName = name }
end

-- ---- A show -------------------------------------------------------------------------------------

-- This player's own show: { ends, yaw0, centre }.
local mine: { ends: number, yaw0: number, frame: CFrame }? = nil
local flashes = 0
local cheered = false

local function stopMine()
	if not mine then
		return
	end
	mine = nil
	local CarDrive = require(script.Parent.CarDrive) :: any
	CarDrive.held = false
	CarDrive.spinYaw = nil
	CarDrive.showBlend = 0
	CarDrive.showCam = nil
end

local function startMine(e: any)
	local on, _, root = driving()
	local s = stand
	if not on or not root or not s then
		return
	end
	local CarDrive = require(script.Parent.CarDrive) :: any
	local look = root.CFrame.LookVector
	local yaw0 = math.atan2(-look.X, -look.Z)
	local at = Vector3.new(tonumber(e.x) or root.Position.X, root.Position.Y, tonumber(e.z) or root.Position.Z)
	-- (On its middle, as it was facing.)
	CarDrive.place(CFrame.new(at) * CFrame.Angles(0, yaw0, 0))
	CarDrive.held = true
	CarDrive.spinYaw = yaw0
	mine = { ends = tonumber(e.ends) or workspace:GetServerTimeNow() + COTN.SPIN, yaw0 = yaw0, frame = s.frame }
end

-- A camera's flash among the crowd round the turntable: a soft white light for a blink.
local function flash(s: Stand)
	-- (None with Settings > Reduce flashing on.)
	if Motion.calmFlash() then
		return
	end
	local a = math.random() * math.pi * 2
	local r = AD.STAND_R + 3 + math.random() * 3
	local p = Instance.new("Part")
	p.Name = "CameraFlash"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#fff8ec")
	p.Size = Vector3.new(0.35, 0.35, 0.35)
	p.CFrame = s.frame * CFrame.new(math.sin(a) * r, 5 + math.random() * 1.2, math.cos(a) * r)
	local l = Instance.new("PointLight")
	l.Color = p.Color
	-- (Soft and short, kept off the car: a bright one washed its paint out.)
	l.Range = 9
	l.Brightness = 0
	l.Shadows = false
	l.Parent = p
	p.Parent = s.meet.model
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.32 do
			local k = (os.clock() - t0) / 0.32
			-- (Up fast, down soft: a flash, never a hard blink.)
			local b = if k < 0.2 then k / 0.2 else (1 - (k - 0.2) / 0.8) ^ 2
			l.Brightness = 1.1 * b
			p.Transparency = 1 - b
			RunService.Heartbeat:Wait()
		end
		p:Destroy()
	end)
end

local function stepShow(dt: number)
	local s = stand
	local now = workspace:GetServerTimeNow()
	local b = CarOfTheNight.board()
	local sh = b.showing
	local live = s ~= nil and type(sh) == "table" and type(sh.ends) == "number" and sh.ends > now
	if mine and now > mine.ends then
		stopMine()
	end
	if mine then
		local on = driving()
		if not on then
			stopMine()
		end
	end
	if not s then
		return
	end
	-- The prompt's words: put on show when you can, else the card.
	local on, _, root = driving()
	local canShow = on and not live and mine == nil and onIt(s.spot, root)
	s.prompt.ActionText = if canShow then "Put on show" else "Car of the Night"
	s.prompt.Enabled = mine == nil
	-- (Not on your own screen: the show camera looks up at the car and it sat over the top of the
	-- screen, under the quest pills; play-test 2026-12-25. Everyone else sees it.)
	s.tag.Enabled = live and mine == nil and not (type(sh) == "table" and sh.uid == player.UserId)
	if live then
		local t = COTN.SPIN - (sh.ends - now)
		local turn = CarOfTheNight.turnAt(t)
		s.tagName.Text = tostring(sh.name or "")
		for _, k in s.spokes do
			k.part.CFrame = s.frame * CFrame.Angles(0, turn, 0) * k.rel
		end
		-- The crowd round it cheers, at the car.
		local at = s.frame.Position + Vector3.new(0, 2.5, 0)
		for _, f in s.meet.folk do
			local d = (f.base.Position - s.frame.Position)
			if Vector2.new(d.X, d.Z).Magnitude < AD.STAND_R + 14 then
				f.cheer = at
			end
		end
		if not cheered then
			cheered = true
			pcall(function()
				(require(script.Parent.PlaceSounds) :: any).call("cheer", at, 0.7)
			end)
		end
		flashes -= dt
		if flashes <= 0 and t > 0.6 and sh.ends - now > 0.6 then
			flashes = 0.35 + math.random() * 0.9
			flash(s)
		end
	else
		if cheered then
			cheered = false
			for _, f in s.meet.folk do
				f.cheer = nil
			end
			for _, k in s.spokes do
				k.part.CFrame = s.frame * k.rel
			end
		end
	end
	-- Your own show: the car turning with the turntable, the camera round in front watching it.
	local m = mine
	if m then
		local CarDrive = require(script.Parent.CarDrive) :: any
		local t = COTN.SPIN - (m.ends - now)
		CarDrive.spinYaw = m.yaw0 + CarOfTheNight.turnAt(t)
		local left = m.ends - now
		local blend = math.clamp(math.min(t / 1.2, left / 1.2), 0, 1)
		CarDrive.showBlend = blend * blend * (3 - 2 * blend)
		-- (From the open side, away from the sign, drifting a little way round and in.)
		local k = math.clamp(t / COTN.SPIN, 0, 1)
		local a = math.pi + (k - 0.5) * 0.9
		local dist = 19 - 3 * k
		local eye = m.frame * Vector3.new(math.sin(a) * dist, 6.5 - k, math.cos(a) * dist)
		CarDrive.showCam = CFrame.lookAt(eye, m.frame.Position + Vector3.new(0, 2, 0))
	end
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "go" then
		startMine(e)
	elseif e.op == "no" then
		CarOfTheNight.toast(CarOfTheNight.WHY[e.why] or "Not now.")
	elseif e.op == "paid" then
		if CarOfTheNight.onPaid then
			CarOfTheNight.onPaid(e)
		end
	elseif e.op == "voted" then
		if CarOfTheNight.onVoted then
			CarOfTheNight.onVoted(tonumber(e.uid) or 0)
		end
	elseif e.op == "won" then
		if CarOfTheNight.onWon then
			CarOfTheNight.onWon(e)
		end
	end
end

-- Whether this player's car is on show now (other cards wait).
function CarOfTheNight.active(): boolean
	return mine ~= nil
end

function CarOfTheNight.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local rem = remotes:WaitForChild("CarOfTheNight", 60) :: RemoteEvent?
		if not rem then
			return
		end
		remote = rem
		rem.OnClientEvent:Connect(function(e: any)
			local ok, err = pcall(onEvent, e)
			if not ok then
				warn("Car of the Night:", err)
			end
		end)
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local meet = meetModule().current()
		if stand and (not meet or stand.meet ~= meet or not stand.meet.model.Parent) then
			stand = nil
			stopMine()
		end
		if meet and not stand then
			local ok, s = pcall(buildStand, meet, meet.spot)
			if ok then
				stand = s
			else
				warn("Car of the Night stand:", s)
			end
		end
		local ok, err = pcall(stepShow, dt)
		if not ok then
			warn("Car of the Night:", err)
		end
	end)
end

-- (tools/emulate: a stand on a meet built for a preview, and a show frozen t seconds in.)
CarOfTheNight._stand = function(meet: any)
	stand = buildStand(meet, meet.spot)
	return stand
end
CarOfTheNight._step = stepShow

return CarOfTheNight
