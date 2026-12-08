--!strict
-- The Hall of Fame (Rate My Town, server/Ratings): a plaza in one corner of the hub's square where
-- last week's three best-rated towns stand on a podium, each with its owner's car on show turning
-- on a plinth and a board with the town's name, owner and stars. The server keeps the winners in
-- the Cartopia folder's HallOfFame attribute (JSON: { week, towns = { id, name, town, level, car,
-- avg, n, place } }); the plaza redraws when it changes. Empty plinths invite players to rate towns.
--
-- Drawn on each client (it needs the shared car meshes, Builder.useLibrary), in the corner whose
-- trees WorldLife leaves out (HallOfFame.CORNER).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Thumb = require(script.Parent:WaitForChild("Thumb"))
local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any

local HallOfFame = {}

-- The corner of the hub's square it stands in (x, z signs), and its middle there.
HallOfFame.CORNER = Vector3.new(1, 0, 1)
local MIDDLE = 168
local PAD = 62 -- the plaza's radius
local CAR_SCALE = 1.25 -- the cars on show, against their town size
local SPIN = math.rad(14) -- turntables, per second
local SPIN_NEAR = 700 -- turntables only turn with the camera this near

local GOLD, SILVER, BRONZE = Color3.fromHex("#f5b400"), Color3.fromHex("#b8c3cf"), Color3.fromHex("#c97c3d")
-- Place: its colour, height and where it stands along the podium (studs across the plaza).
local STEPS = {
	{ color = GOLD, h = 10, along = 0, medal = "🥇" },
	{ color = SILVER, h = 7, along = -32, medal = "🥈" },
	{ color = BRONZE, h = 5, along = 32, medal = "🥉" },
}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		(t :: any)[k] = v
	end
	t.Parent = parent
	return t
end

-- The winners now on show, from the Cartopia folder's attribute.
function HallOfFame.read(raw: any): { any }
	if type(raw) ~= "string" then
		return {}
	end
	local ok, v = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(v) ~= "table" or type(v.towns) ~= "table" then
		return {}
	end
	return v.towns
end

-- Builds the plaza on the hub's square (top: the square's top, y) and keeps it up to date.
function HallOfFame.attach(top: number): Model
	local m = Instance.new("Model")
	m.Name = "HallOfFame"
	local middle = Vector3.new(HallOfFame.CORNER.X * MIDDLE, top, HallOfFame.CORNER.Z * MIDDLE)
	-- Facing the fountain, with "across" running along the podium.
	local face = CFrame.lookAt(middle, Vector3.new(0, top, 0))
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	local paving = part(m, "Plaza", Vector3.new(0.4, PAD * 2, PAD * 2), CFrame.new(middle + Vector3.new(0, 0.1, 0)) * flat, Color3.fromHex("#e9dcc0"))
	paving.Shape = Enum.PartType.Cylinder
	local ring = part(m, "Ring", Vector3.new(0.3, PAD * 2 + 6, PAD * 2 + 6), CFrame.new(middle + Vector3.new(0, 0.05, 0)) * flat, Color3.fromHex("#c9a227"))
	ring.Shape = Enum.PartType.Cylinder
	ring.CanCollide = false

	-- The sign behind the podium.
	local back = face * CFrame.new(0, 0, 30)
	for _, x in { -43, 43 } do
		part(m, "Post", Vector3.new(6, 38, 6), back * CFrame.new(x, 19, 0), Color3.fromHex("#4a148c"))
		part(m, "PostCap", Vector3.new(8, 3, 8), back * CFrame.new(x, 39.5, 0), GOLD)
	end
	-- (Turned round so its Back face, which carries the words, looks at the fountain.)
	local board = part(m, "Sign", Vector3.new(86, 22, 2), back * CFrame.new(0, 28, 0) * CFrame.Angles(0, math.pi, 0), Color3.fromHex("#6a1b9a"))
	local trim = part(m, "SignTrim", Vector3.new(90, 26, 1.6), back * CFrame.new(0, 28, 0.4), GOLD)
	trim.CanCollide = false
	-- The sign's other side (seen from the roads) says what the plaza is too.
	local backGui = Instance.new("SurfaceGui")
	backGui.Face = Enum.NormalId.Back
	backGui.CanvasSize = Vector2.new(450, 130)
	backGui.LightInfluence = 0
	backGui.Parent = trim
	local backBoard = Instance.new("Frame")
	backBoard.Size = UDim2.new(1, -24, 1, -24)
	backBoard.Position = UDim2.fromOffset(12, 12)
	backBoard.BackgroundColor3 = Color3.fromHex("#6a1b9a")
	backBoard.BorderSizePixel = 0
	backBoard.Parent = backGui
	label(backBoard, { Text = "🏆 HALL OF FAME", Size = UDim2.new(1, -20, 0.62, 0), Position = UDim2.new(0, 10, 0.06, 0), TextColor3 = Color3.fromHex("#ffe082") })
	label(backBoard, { Text = "Top rated towns this week", Size = UDim2.new(1, -40, 0.24, 0), Position = UDim2.new(0, 20, 0.7, 0) })
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Back
	signGui.CanvasSize = Vector2.new(430, 110)
	signGui.LightInfluence = 0
	signGui.Parent = board
	label(signGui, { Name = "Title", Text = "🏆 HALL OF FAME", Size = UDim2.new(1, -20, 0.6, 0), Position = UDim2.new(0, 10, 0.06, 0), TextColor3 = Color3.fromHex("#ffe082") })
	local sub = label(signGui, { Name = "Sub", Text = "", Size = UDim2.new(1, -30, 0.26, 0), Position = UDim2.new(0, 15, 0.68, 0) })

	-- The podium: a plinth for each place, a turntable on top, a board over it.
	type Spot = { plinth: Part, table: Part, at: CFrame, car: Model?, gui: BillboardGui, title: TextLabel, line: TextLabel, pic: ImageLabel, id: number? }
	local spots: { Spot } = {}
	for i, st in STEPS do
		local base = face * CFrame.new(st.along, 0, 0) * CFrame.Angles(0, math.pi, 0)
		local plinth = part(m, `Plinth{i}`, Vector3.new(26, st.h, 20), base * CFrame.new(0, st.h / 2, 0), Color3.fromHex("#f5f1e8"), Enum.Material.Marble)
		local band = part(m, `Band{i}`, Vector3.new(26.4, 1.2, 20.4), base * CFrame.new(0, st.h - 0.8, 0), st.color, Enum.Material.Metal)
		band.CanCollide = false
		local numGui = Instance.new("SurfaceGui")
		numGui.Face = Enum.NormalId.Back
		numGui.CanvasSize = Vector2.new(120, 60)
		numGui.LightInfluence = 0
		numGui.Parent = plinth
		label(numGui, { Text = tostring(i), Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0, 0.1), TextColor3 = st.color })
		local turn = part(m, `Turntable{i}`, Vector3.new(0.6, 18, 18), base * CFrame.new(0, st.h + 0.3, 0) * flat, Color3.fromHex("#37474f"), Enum.Material.Metal)
		turn.Shape = Enum.PartType.Cylinder
		turn.CanCollide = false
		local gui = Instance.new("BillboardGui")
		gui.Name = "Board"
		gui.Adornee = plinth
		gui.Size = UDim2.new(30, 0, 11, 0)
		gui.StudsOffsetWorldSpace = Vector3.new(0, st.h / 2 + 16, 0)
		gui.MaxDistance = 600
		gui.LightInfluence = 0
		gui.Parent = plinth
		local card = Instance.new("Frame")
		card.Size = UDim2.fromScale(1, 1)
		card.BackgroundColor3 = Color3.new(1, 1, 1)
		card.BackgroundTransparency = 0.08
		card.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.18, 0)
		corner.Parent = card
		local stroke = Instance.new("UIStroke")
		stroke.Color = st.color
		stroke.Thickness = 3
		stroke.Parent = card
		local pic = Instance.new("ImageLabel")
		pic.Name = "Face"
		pic.BackgroundColor3 = st.color
		pic.Size = UDim2.fromScale(0.26, 0.78)
		pic.Position = UDim2.fromScale(0.03, 0.11)
		pic.Parent = card
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = pic
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.Parent = pic
		local title = label(card, { Name = "Town", Text = "", TextColor3 = Color3.fromHex("#263238"), TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(0.66, 0.46), Position = UDim2.fromScale(0.32, 0.08) })
		local line = label(card, { Name = "Line", Text = "", TextColor3 = Color3.fromHex("#6d4c41"), TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(0.66, 0.34), Position = UDim2.fromScale(0.32, 0.56) })
		spots[i] = { plinth = plinth, table = turn, at = base * CFrame.new(0, st.h + 0.6, 0), gui = gui, title = title, line = line, pic = pic }
	end

	-- The car in its owner's look (the model library's copy), or plainly painted until that arrives.
	local function carOf(c: any): Model?
		local job = { color = c.color, finish = c.finish, stripe = c.stripe }
		local ok, car = pcall(Thumb.carModel, c.model, job :: any, c.hat, c.mods, c.skin, c.modSkin)
		if ok and car then
			return car
		end
		local built, plain = pcall(Builder.build, c.model)
		if built and plain then
			pcall(Paint.apply, plain, Paint.jobOf(c))
			return plain
		end
		return nil
	end

	local function draw()
		local towns = HallOfFame.read(ReplicatedStorage:FindFirstChild("Cartopia") and (ReplicatedStorage :: any).Cartopia:GetAttribute("HallOfFame"))
		local filled = 0
		for i, spot in spots do
			local t: any = nil
			for _, x in towns do
				if x.place == i then
					t = x
				end
			end
			if spot.car then
				spot.car:Destroy()
				spot.car = nil
			end
			spot.id = if t then t.id else nil
			if not t then
				spot.title.Text = `{STEPS[i].medal} Your town?`
				spot.line.Text = "Rate towns to get here!"
				spot.pic.Image = ""
				continue
			end
			filled += 1
			spot.title.Text = `{STEPS[i].medal} {t.town}`
			spot.line.Text = `{t.name} · ⭐ {string.format("%.1f", tonumber(t.avg) or 0)} ({t.n})`
			spot.pic.Image = `rbxthumb://type=AvatarHeadShot&id={t.id}&w=150&h=150`
			local c = t.car
			if type(c) == "table" and type(c.model) == "string" then
				local car = carOf(c)
				if car then
					for _, d in car:GetDescendants() do
						if d:IsA("BasePart") then
							d.Anchored = true
							d.CanCollide = false
							d.CanTouch = false
							d.CanQuery = false
						end
					end
					car:ScaleTo(car:GetScale() * CAR_SCALE)
					-- Stand it on the turntable: its lowest point on the top.
					car:PivotTo(spot.at)
					local cf, size = car:GetBoundingBox()
					car:PivotTo(spot.at * CFrame.new(0, spot.at.Position.Y - (cf.Position.Y - size.Y / 2), 0))
					car.Name = "Car"
					car.Parent = m
					spot.car = car
				end
			end
		end
		sub.Text = if filled > 0 then "Last week's best-rated towns · rate towns to get here!" else "Visit towns and rate them! Top 3 go up every Monday"
	end

	m.Parent = workspace
	draw()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", 60)
		if remotes then
			remotes:GetAttributeChangedSignal("HallOfFame"):Connect(draw)
			draw()
		end
		-- The cars come with the model library.
		local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 120)
		if lib then
			lib:WaitForChild("Cars", 120)
			if lib:GetAttribute("Ready") ~= true then
				lib:GetAttributeChangedSignal("Ready"):Wait()
			end
			draw()
		end
	end)

	-- Turn the cars on show while the camera is near enough to see them.
	local angle = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam or (cam.CFrame.Position - middle).Magnitude > SPIN_NEAR then
			return
		end
		angle = (angle + SPIN * dt) % (2 * math.pi)
		for _, spot in spots do
			local car = spot.car
			if car then
				local p = car:GetPivot()
				car:PivotTo(CFrame.new(p.Position) * spot.at.Rotation * CFrame.Angles(0, angle, 0))
			end
		end
	end)
	return m
end

return HallOfFame
