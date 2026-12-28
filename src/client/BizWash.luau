--!strict
-- The car wash business on Auto Row (shared/AutoRow, shared/Business "wash"), for client/Business.
--
-- In the world: the Bubble Car Spa's express tunnel and vacuum bays (client/Centres/CarSpa) on the
-- lot, its signs carrying the business's name (FOR LEASE while nobody has it). While its owner's
-- shift is open the tunnel is held: a car pulls up to the pay kiosk for each customer and waits
-- there until it's washed, then the gate lifts and it crawls through the brushes. Closed, no cars
-- come; the brushes idle.
--
-- On the screen, the shift's job (one car at a time): the customer's car on a card, dirt on it to
-- rub off (drag on a phone, hold the mouse and move it on a PC), then RINSE, then hold DRY. Then
-- it's served (client/Business sends the order).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Business")) :: any
local AutoRow = require(Shared:WaitForChild("AutoRow")) :: any

local Ui = require(script.Parent.Ui)
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local CarSpa = require(script.Parent:WaitForChild("Centres"):WaitForChild("CarSpa")) :: any

local BizWash = {}

local LEVEL = 9 -- the spa's look (CarSpa: its pylon's height, the roof flag)

-- ---- The world ---------------------------------------------------------------------------------

-- The signs' words and colours: the business's name in its sign colours, or FOR LEASE.
local function nameOf(info: any): { text: string, bg: string, fg: string, sub: string, stroke: string }
	if info then
		local c = Rules.COLORS[info.color] or Rules.COLORS[1]
		return { text = string.upper(info.name), bg = c.bg, fg = c.tc, sub = "CAR WASH", stroke = c.ts }
	end
	return { text = "FOR LEASE", bg = "#c62828", fg = "#ffd54f", sub = "CAR WASH", stroke = "#5a0f0f" }
end

-- Builds the spa on the lot (pl.frame) into `parent`.
-- The lot's own dressing round the spa: a raised planter along its back and down both sides
-- (kerb, soil, a clipped hedge in uneven lengths, flowers on top), stopping short of the front so
-- the way in from the street stays open.
local HEDGE = { "#2f6b2a", "#367a2f", "#2b6226" }
local BLOOM = { "#f06292", "#ffd54f", "#fafafa", "#ba68c8" }
local function dress(frame: CFrame, parent: Instance, small: boolean, seed: number)
	local m = Instance.new("Model")
	m.Name = "LotPlanters"
	local rng = Random.new(seed)
	local function piece(name: string, size: Vector3, at: CFrame, hex: string, mat: Enum.Material, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = at
		p.Color = Color3.fromHex(hex)
		p.Material = mat
		p.Anchored = true
		p.CanCollide = name == "PlanterKerb"
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = name ~= "Bloom"
		if shape then
			p.Shape = shape
		end
		p.Parent = m
		return p
	end
	-- (Each run: from (x0, z0) to (x1, z1) in the lot's frame, the planter 2.6 across.)
	local function run(x0: number, z0: number, x1: number, z1: number)
		local dx, dz = x1 - x0, z1 - z0
		local len = math.sqrt(dx * dx + dz * dz)
		local turn = CFrame.Angles(0, math.atan2(dx, dz), 0)
		local mid = frame * CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2) * turn
		piece("PlanterKerb", Vector3.new(2.6, 0.7, len + 2.6), mid * CFrame.new(0, 0.35, 0), "#bdb6aa", Enum.Material.Concrete)
		piece("PlanterSoil", Vector3.new(2.1, 0.1, len + 2.1), mid * CFrame.new(0, 0.72, 0), "#5b3d26", Enum.Material.Ground)
		local at = -len / 2
		local k = 0
		while at < len / 2 - 0.5 do
			local seg = math.min(len / 2 - at, 3.5 + rng:NextNumber() * 3)
			local h = 1.5 + rng:NextNumber() * 0.5
			local c = mid * CFrame.new(0, 0.77 + h / 2, at + seg / 2)
			k += 1
			piece("Hedge", Vector3.new(1.8, h, seg - 0.15), c, HEDGE[(k - 1) % #HEDGE + 1], Enum.Material.Grass)
			if not small then
				-- (Flowers along its top, a few to each length.)
				for _ = 1, math.floor(seg / 1.6) do
					local fz = (rng:NextNumber() - 0.5) * (seg - 0.8)
					local fx = (rng:NextNumber() - 0.5) * 1.2
					local d = 0.35 + rng:NextNumber() * 0.2
					piece("Bloom", Vector3.new(d, d, d), c * CFrame.new(fx, h / 2 + d * 0.25, fz), BLOOM[rng:NextInteger(1, #BLOOM)], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
				end
			end
			at += seg
		end
	end
	-- (The lot is paved 46 out to each side and 20 back from its middle; the spa takes 40 and 18.)
	run(-44.2, -19.2, 44.2, -19.2)
	run(-44.2, -16.5, -44.2, 6)
	run(44.2, -16.5, 44.2, 6)
	m.Parent = parent
end

function BizWash.build(pl: any, info: any, parent: Instance, small: boolean)
	pcall(dress, pl.frame, parent, small, pl.spot.seed or 1)
	local ok, spa = pcall(CarSpa.new, parent, pl.frame, AutoRow.WASH_SX, AutoRow.WASH_SZ, LEVEL, small, pl.spot.seed, nameOf(info))
	if ok then
		pl.spa = spa
		pl.washWaiting = 0
		CarSpa.hold(spa, true, false)
	else
		warn("[BizWash] " .. tostring(spa))
	end
end

-- The shift's state onto the tunnel: hold it, call a car up for an order, and let the car at the
-- kiosk go in once it's been served (the queue got shorter).
function BizWash.update(pl: any, info: any)
	local spa = pl.spa
	if not spa then
		return
	end
	local open = info ~= nil and info.open
	local waiting = if open then info.waiting else 0
	local want = open and #info.order > 0
	if waiting < (pl.washWaiting or 0) or (pl.washWant and not want) then
		CarSpa.release(spa)
	end
	pl.washWaiting, pl.washWant = waiting, want
	CarSpa.hold(spa, true, want)
end

function BizWash.step(pl: any, time: number, dt: number, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	if pl.spa then
		pl.spa:step(time, dt, eye, list, cfs)
	end
end

function BizWash.refresh(pl: any, eye: Vector3)
	if pl.spa then
		pcall(function()
			pl.spa:refresh(eye)
		end)
	end
end

-- The car waiting at the kiosk: its model, if it's there yet.
function BizWash.car(pl: any): Model?
	local c = pl and pl.spa and CarSpa.customer(pl.spa)
	return if c then c.model else nil
end

-- ---- The job on the screen ---------------------------------------------------------------------

BizWash.RUB = 170 -- pixels of rubbing to wipe one patch clean
BizWash.RINSE = 1.2 -- seconds of spray
BizWash.DRY = 1.6 -- seconds of holding DRY
-- The dirt: where each patch sits on the card (shares of it) and its size (pixels).
BizWash.PATCHES = { { 0.24, 0.62, 46 }, { 0.42, 0.42, 38 }, { 0.6, 0.66, 50 }, { 0.76, 0.46, 40 }, { 0.5, 0.78, 34 } }

local MUD = Color3.fromHex("#6b4a2b")
local WATER = Color3.fromHex("#8fdcff")

type Patch = { frame: Frame, rub: number, x: number, y: number, r: number }
type Job = {
	card: Frame,
	view: Frame,
	hint: TextLabel,
	rinse: { shadow: Frame, face: TextButton },
	dry: { shadow: Frame, face: TextButton, fill: Frame },
	patches: { Patch },
	phase: string, -- "rub", "rinse", "dry", "done"
	dried: number,
	holding: boolean,
	onDone: () -> (),
	conns: { RBXScriptConnection },
}
local job: Job? = nil

local function stopJob()
	local j = job
	job = nil
	if j then
		for _, c in j.conns do
			c:Disconnect()
		end
	end
end

local function setPhase(j: Job, phase: string)
	j.phase = phase
	Ui.setText(j.hint, if phase == "rub" then "Rub off the dirt!" elseif phase == "rinse" then "Now RINSE it!" elseif phase == "dry" then "Hold DRY!" else "Shining!")
	-- (The button for this step bright, the other dimmed under a soft shade.)
	for _, b in { { j.rinse.face, phase == "rinse" }, { j.dry.face, phase == "dry" } } do
		local face, on = b[1] :: TextButton, b[2] :: boolean
		local dim = face:FindFirstChild("Dim") :: Frame?
		if not dim then
			dim = Ui.new("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#14213d"), BackgroundTransparency = 0.45, ZIndex = face.ZIndex + 5, Parent = face }, { Ui.corner(20) })
		end
		(dim :: Frame).Visible = not on
	end
end

-- The car on the card: the customer's own model in a viewport, side on (or a car picture while
-- it's still pulling up).
local function showCar(view: Frame, model: Model?)
	for _, c in view:GetChildren() do
		if c:IsA("ViewportFrame") or c.Name == "Stand" then
			c:Destroy()
		end
	end
	local shown = false
	if model then
		shown = pcall(function()
			local vp = Instance.new("ViewportFrame")
			vp.Name = "Car"
			vp.BackgroundTransparency = 1
			vp.Size = UDim2.fromScale(1, 1)
			vp.Ambient = Color3.fromRGB(200, 200, 200)
			vp.LightColor = Color3.fromRGB(255, 255, 255)
			vp.ZIndex = view.ZIndex + 1
			local copy = model:Clone()
			for _, d in copy:GetDescendants() do
				if d:IsA("Script") or d:IsA("LocalScript") then
					d:Destroy()
				end
			end
			local cf, size = copy:GetBoundingBox()
			copy:PivotTo(copy:GetPivot() * cf:Inverse() * CFrame.new())
			copy.Parent = vp
			local cam = Instance.new("Camera")
			cam.FieldOfView = 30
			local long = math.max(size.X, size.Z)
			local dist = long / (2 * math.tan(math.rad(30) / 2)) * 1.05
			-- (Side on, a little from above and in front.)
			local side = if size.X >= size.Z then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
			local along = if size.X >= size.Z then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
			local eye = side * dist + Vector3.new(0, dist * 0.28, 0) + along * long * 0.12
			cam.CFrame = CFrame.lookAt(eye, Vector3.new(0, -size.Y * 0.05, 0))
			cam.Parent = vp
			vp.CurrentCamera = cam
			vp.Parent = view
		end)
	end
	if not shown then
		Ui.emojiIcon({ Name = "Stand", Text = "🚙", TextSize = 96, Size = UDim2.fromScale(1, 1), ZIndex = view.ZIndex + 1, Parent = view })
	end
end

-- Builds the job's card and its two buttons in `parent` (the shift panel): card at (x, y) w x h
-- pixels (from the panel's middle), the buttons in a column of width bw at bx.
function BizWash.panel(parent: Frame, x: number, y: number, w: number, h: number, bx: number, bw: number): (Frame, Frame)
	local card = Ui.new("Frame", { Name = "WashCard", AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, x, 0, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = parent }, { Ui.corner(22), Ui.stroke(3, Ui.LINE) })
	-- (The bay's floor under the car is part of the card's own colour: a strip of its own stuck
	-- square corners out of the card's round ones.)
	local floor = Color3.fromHex("#a9c2d3")
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#e9f7ff")),
		ColorSequenceKeypoint.new(0.755, Color3.fromHex("#c1e2f5")),
		ColorSequenceKeypoint.new(0.765, floor),
		ColorSequenceKeypoint.new(1, floor),
	}), Parent = card })
	local view = Ui.new("Frame", { Name = "View", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = card })
	-- (What's said in the card when there's no car: client/Business's waiting and restock lines.)
	local box = Ui.new("Frame", { Name = "Order", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = card })
	local buttons = Ui.new("Frame", { Name = "WashButtons", BackgroundTransparency = 1, Position = UDim2.new(0.5, bx, 0, y), Size = UDim2.fromOffset(bw, h), Parent = parent })
	local _ = view
	return card, buttons
end

-- A new car to wash: dirt on it, the buttons for each step. onDone: it's clean, dry and served.
function BizWash.start(card: Frame, buttons: Frame, model: Model?, kitchen: number, onDone: () -> ())
	stopJob()
	local view = card:FindFirstChild("View") :: Frame
	for _, c in view:GetChildren() do
		c:Destroy()
	end
	for _, c in buttons:GetChildren() do
		c:Destroy()
	end
	showCar(view, model)
	local hint = Ui.text({ Name = "Hint", Text = "", TextSize = 24, Stroke = 2.5, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 28), ZIndex = 5, Parent = view })
	local patches: { Patch } = {}
	for k, p in BizWash.PATCHES do
		-- A soft patch: a faint wide ring under a darker middle, a fleck or two on top.
		local f = Ui.new("Frame", { Name = `Dirt{k}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromOffset(p[3], p[3] * 0.8), BackgroundColor3 = MUD, BackgroundTransparency = 0.45, ZIndex = 4, Parent = view }, { Ui.round() })
		Ui.new("Frame", { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.52, 0.48), Size = UDim2.fromScale(0.66, 0.62), BackgroundColor3 = MUD, BackgroundTransparency = 0.1, ZIndex = 4, Parent = f }, { Ui.round() })
		Ui.new("Frame", { Name = "Fleck", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.12, 0.2), Size = UDim2.fromScale(0.2, 0.22), BackgroundColor3 = MUD, BackgroundTransparency = 0.3, ZIndex = 4, Parent = f }, { Ui.round() })
		table.insert(patches, { frame = f, rub = 0, x = p[1], y = p[2], r = p[3] * 0.62 })
	end
	local bh = buttons.Size.Y.Offset
	local half = (bh - 10) / 2
	local rS, rF = Ui.button({ Name = "Rinse", Size = UDim2.new(1, 0, 0, half), Parent = buttons }, "garage", nil, { radius = 20, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#123d8a"), text = "💦 RINSE", textSize = 24, textStroke = 2.5, textStrokeColor = Color3.fromHex("#0b2350") })
	local dS, dF = Ui.button({ Name = "Dry", Position = UDim2.new(0, 0, 0, half + 10), Size = UDim2.new(1, 0, 0, half), Parent = buttons }, "menu", nil, { radius = 20, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#9a5a00"), text = "🌬️ DRY", textSize = 24, textStroke = 2.5, textStrokeColor = Color3.fromHex("#5a3300") })
	local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.6, ZIndex = dF.ZIndex + 1, Parent = dF }, { Ui.corner(20) })
	local j: Job = {
		card = card,
		view = view,
		hint = hint,
		rinse = { shadow = rS, face = rF },
		dry = { shadow = dS, face = dF, fill = fill },
		patches = patches,
		phase = "rub",
		dried = 0,
		holding = false,
		onDone = onDone,
		conns = {},
	}
	job = j
	setPhase(j, "rub")
	local speed = 1 - 0.08 * math.clamp(kitchen or 0, 0, 5)
	-- Rubbing: a drag (or a held mouse) over a patch wears it away.
	local down = false
	local last: Vector2? = nil
	local function rubAt(at: Vector2)
		if j.phase ~= "rub" or job ~= j then
			return
		end
		local moved = if last then (at - (last :: Vector2)).Magnitude else 0
		last = at
		if moved <= 0 then
			return
		end
		local p0, sz = view.AbsolutePosition, view.AbsoluteSize
		local left = 0
		for _, p in patches do
			if p.rub < BizWash.RUB then
				local c = p0 + Vector2.new(p.x * sz.X, p.y * sz.Y)
				if (at - c).Magnitude < p.r + 14 then
					p.rub += moved / speed
					local k = math.clamp(p.rub / BizWash.RUB, 0, 1)
					p.frame.BackgroundTransparency = 0.45 + 0.55 * k
					for _, inner in p.frame:GetChildren() do
						if inner:IsA("Frame") then
							inner.BackgroundTransparency = math.min(1, (if inner.Name == "Core" then 0.1 else 0.3) + k)
						end
					end
					if p.rub >= BizWash.RUB then
						p.frame.Visible = false
						pcall(Sfx.click)
					end
				end
				if p.rub < BizWash.RUB then
					left += 1
				end
			end
		end
		if left == 0 then
			setPhase(j, "rinse")
		end
	end
	table.insert(j.conns, view.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			down = true
			last = Vector2.new(input.Position.X, input.Position.Y)
		end
	end))
	table.insert(j.conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			down = false
			last = nil
		end
	end))
	table.insert(j.conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		if down and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			rubAt(Vector2.new(input.Position.X, input.Position.Y))
		end
	end))
	view.Active = true
	-- RINSE: a spray of water over the card, then on to drying.
	Ui.onTap(rF, function()
		if j.phase ~= "rinse" or job ~= j then
			return
		end
		j.phase = "spray"
		pcall(Sfx.click)
		task.spawn(function()
			local t0 = os.clock()
			local drops = {}
			while os.clock() - t0 < BizWash.RINSE * speed and job == j do
				local d = Ui.new("Frame", { Name = "Drop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(math.random(), -0.05), Size = UDim2.fromOffset(8, 14), BackgroundColor3 = WATER, BackgroundTransparency = 0.25, ZIndex = 5, Parent = view }, { Ui.round() })
				table.insert(drops, { f = d, v = 0.9 + math.random() * 0.6 })
				for _, dr in drops do
					local p = dr.f.Position
					dr.f.Position = UDim2.fromScale(p.X.Scale, p.Y.Scale + dr.v * 0.05)
				end
				task.wait(0.03)
			end
			for _, dr in drops do
				dr.f:Destroy()
			end
			if job == j then
				setPhase(j, "dry")
			end
		end)
	end)
	-- DRY: hold it down until the bar's full.
	table.insert(j.conns, dF.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if j.phase ~= "dry" or job ~= j then
				return
			end
			j.holding = true
			task.spawn(function()
				local lastT = os.clock()
				while j.holding and job == j and j.phase == "dry" do
					local now = os.clock()
					j.dried = math.min(1, j.dried + (now - lastT) / (BizWash.DRY * speed))
					lastT = now
					fill.Size = UDim2.new(j.dried, 0, 1, 0)
					if j.dried >= 1 then
						setPhase(j, "done")
						pcall(Sfx.coin)
						task.delay(0.25, function()
							if job == j then
								stopJob()
								onDone()
							end
						end)
						break
					end
					task.wait()
				end
			end)
		end
	end))
	table.insert(j.conns, dF.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			j.holding = false
		end
	end))
end

-- Clears the card (no car now), leaving the buttons faded.
function BizWash.idle(card: Frame, buttons: Frame)
	stopJob()
	local view = card:FindFirstChild("View")
	if view then
		for _, c in view:GetChildren() do
			c:Destroy()
		end
	end
	for _, c in buttons:GetChildren() do
		c:Destroy()
	end
end

-- (The emulator's previews: rub the first n patches clean, and step to a phase.)
function BizWash._advance(n: number, phase: string?)
	local j = job
	if not j then
		return
	end
	for k = 1, math.min(n, #j.patches) do
		j.patches[k].rub = BizWash.RUB
		j.patches[k].frame.Visible = false
	end
	if phase then
		setPhase(j, phase)
		if phase == "dry" then
			j.dried = 0.55
			j.dry.fill.Size = UDim2.new(j.dried, 0, 1, 0)
		end
	end
end

BizWash.stop = stopJob

return BizWash
