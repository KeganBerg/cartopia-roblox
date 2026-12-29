--!strict
-- The Hall of Fame (Top Towns, server/Ratings): a plaza in one corner of the hub's square where
-- last week's three best towns (most Town Points gained) stand on a podium, each with its owner's
-- car on show turning on a plinth and a board with the town's name, owner and points. The server
-- keeps the winners in the Cartopia folder's HallOfFame attribute (JSON: { week, towns = { id,
-- name, town, level, car, points, place } }); the plaza redraws when it changes. Empty plinths
-- invite players to grow their towns.
--
-- Drawn on each client (it needs the shared car meshes, Builder.useLibrary), in the corner whose
-- trees WorldLife leaves out (HallOfFame.CORNER).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SignText = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SignText")) :: any
local RunService = game:GetService("RunService")

local Thumb = require(script.Parent:WaitForChild("Thumb"))
local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any

local HallOfFame = {}

-- The corner of the hub's square it stands in (x, z signs), and its middle there.
HallOfFame.CORNER = Vector3.new(1, 0, 1)
local MIDDLE = 112
local PAD = 50 -- the plaza's radius
local SIGN_Y = 50 -- the sign's middle, over the podium's cards
local CAR_SCALE = 1.25 -- the cars on show, against their town size (before SIZE)
-- The whole plaza, cars and all, is built at full size and then shrunk to this, so it fits the
-- hub's corner since the square shrank to 320 across (2026-12-09).
local SIZE = 0.8
local SPIN = math.rad(14) -- turntables, per second
local SPIN_NEAR = 700 -- turntables only turn with the camera this near

local GOLD, SILVER, BRONZE = Color3.fromHex("#f5b400"), Color3.fromHex("#b8c3cf"), Color3.fromHex("#c97c3d")
-- Place: its colour, height and where it stands along the podium (studs across the plaza).
local STEPS = {
	{ color = GOLD, h = 13, along = 0, medal = "🥇" },
	{ color = SILVER, h = 10, along = -32, medal = "🥈" },
	{ color = BRONZE, h = 8, along = 32, medal = "🥉" },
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

-- 12480 -> "12,480".
local function commas(n: number): string
	local s = tostring(n)
	local out = s
	repeat
		local k
		out, k = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return out
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text = ""
	t.Font = Enum.Font.LuckiestGuy
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		(t :: any)[k] = v
	end
	SignText.mark(t, "LuckiestGuy")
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
	-- (High enough that the podium's name cards, under it, never cover its words.)
	for _, x in { -43, 43 } do
		part(m, "Post", Vector3.new(6, SIGN_Y + 12, 6), back * CFrame.new(x, (SIGN_Y + 12) / 2, 0), Color3.fromHex("#4a148c"))
		part(m, "PostCap", Vector3.new(8, 3, 8), back * CFrame.new(x, SIGN_Y + 13.5, 0), GOLD)
	end
	-- (Turned round so its Back face, which carries the words, looks at the fountain.)
	local board = part(m, "Sign", Vector3.new(86, 22, 2), back * CFrame.new(0, SIGN_Y, 0) * CFrame.Angles(0, math.pi, 0), Color3.fromHex("#6a1b9a"))
	local trim = part(m, "SignTrim", Vector3.new(90, 26, 1.6), back * CFrame.new(0, SIGN_Y, 0.4), GOLD)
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
	label(backBoard, { Text = "Last week's top towns", Size = UDim2.new(1, -40, 0.24, 0), Position = UDim2.new(0, 20, 0.7, 0) })
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Back
	signGui.CanvasSize = Vector2.new(430, 110)
	signGui.LightInfluence = 0
	signGui.Parent = board
	label(signGui, { Name = "Title", Text = "🏆 HALL OF FAME", Size = UDim2.new(1, -20, 0.6, 0), Position = UDim2.new(0, 10, 0.06, 0), TextColor3 = Color3.fromHex("#ffe082") })
	local sub = label(signGui, { Name = "Sub", Text = "", Size = UDim2.new(1, -30, 0.26, 0), Position = UDim2.new(0, 15, 0.68, 0) })

	-- A red carpet from the plaza's edge up to the podium, between velvet ropes on gold posts.
	local carpet = part(m, "Carpet", Vector3.new(16, 0.2, 46), face * CFrame.new(0, 0.4, -36), Color3.fromHex("#c62828"), Enum.Material.Fabric)
	carpet.CanCollide = false
	for _, sx in { -1, 1 } do
		part(m, "CarpetEdge", Vector3.new(0.8, 0.22, 46), face * CFrame.new(sx * 8.4, 0.41, -36), GOLD, Enum.Material.Fabric).CanCollide = false
		local last: Vector3? = nil
		for _, z in { -14, -27, -40, -53 } do
			local foot = (face * CFrame.new(sx * 11, 0, z)).Position
			local post = part(m, "RopePost", Vector3.new(5, 1.2, 1.2), CFrame.new(foot + Vector3.new(0, 2.8, 0)) * flat, GOLD, Enum.Material.Metal)
			post.Shape = Enum.PartType.Cylinder
			local base = part(m, "RopeFoot", Vector3.new(0.6, 3, 3), CFrame.new(foot + Vector3.new(0, 0.6, 0)) * flat, GOLD, Enum.Material.Metal)
			base.Shape = Enum.PartType.Cylinder
			local knob = part(m, "RopeKnob", Vector3.new(1.8, 1.8, 1.8), CFrame.new(foot + Vector3.new(0, 5.6, 0)), GOLD, Enum.Material.Metal)
			knob.Shape = Enum.PartType.Ball
			local hook = foot + Vector3.new(0, 4.8, 0)
			if last then
				-- The rope dips between posts: two pieces down to a low middle.
				local low = (last + hook) / 2 - Vector3.new(0, 1.6, 0)
				for _, pair in { { last, low }, { low, hook } } do
					local a, b = pair[1], pair[2]
					local rope = part(m, "Rope", Vector3.new(0.5, 0.5, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), Color3.fromHex("#8e0000"), Enum.Material.Fabric)
					rope.CanCollide = false
				end
			end
			last = hook
		end
	end

	-- The podium: a plinth for each place, a turntable on top, a board over it.
	type Spot = { plinth: Part, table: Part, at: CFrame, car: Model?, gui: BillboardGui, title: TextLabel, line: TextLabel, pic: ImageLabel, id: number? }
	local spots: { Spot } = {}
	for i, st in STEPS do
		local base = face * CFrame.new(st.along, 0, 0) * CFrame.Angles(0, math.pi, 0)
		-- A darker stone step under each plinth, and gold edging down its front corners.
		part(m, `Step{i}`, Vector3.new(30, 1.2, 24), base * CFrame.new(0, 0.6, 0), Color3.fromHex("#b9b2a6"), Enum.Material.Slate)
		local plinth = part(m, `Plinth{i}`, Vector3.new(26, st.h, 20), base * CFrame.new(0, st.h / 2 + 1.2, 0), Color3.fromHex("#f5f1e8"), Enum.Material.Marble)
		for _, sx in { -1, 1 } do
			local edge = part(m, `Edge{i}`, Vector3.new(1, st.h, 1), base * CFrame.new(sx * 13, st.h / 2 + 1.2, 10), st.color, Enum.Material.Metal)
			edge.CanCollide = false
		end
		local band = part(m, `Band{i}`, Vector3.new(26.4, 1.2, 20.4), base * CFrame.new(0, st.h + 0.4, 0), st.color, Enum.Material.Metal)
		band.CanCollide = false
		-- A number plaque on the plinth's front (its Back face, towards the fountain): the same size
		-- on every plinth, so the digits match, in the place's metal with a dark frame. (Drawn on the
		-- plinth's face, the digit stretched with the face and was tiny on the short ones.)
		local PH = 6.4
		local plaqueAt = base * CFrame.new(0, 1.2 + st.h / 2, 10)
		part(m, `PlaqueFrame{i}`, Vector3.new(10.6, PH + 1.2, 0.4), plaqueAt * CFrame.new(0, 0, 0.2), st.color, Enum.Material.Metal).CanCollide = false
		local plaque = part(m, `Plaque{i}`, Vector3.new(9.4, PH, 0.6), plaqueAt * CFrame.new(0, 0, 0.45), Color3.fromHex("#1a2340"), Enum.Material.SmoothPlastic)
		plaque.CanCollide = false
		local numGui = Instance.new("SurfaceGui")
		numGui.Face = Enum.NormalId.Back
		numGui.CanvasSize = Vector2.new(188, 128) -- the plaque's shape (9.4 by 6.4)
		numGui.LightInfluence = 0
		numGui.Parent = plaque
		local num = label(numGui, { Text = tostring(i), Size = UDim2.fromScale(1, 0.92), Position = UDim2.fromScale(0, 0.04), TextColor3 = st.color:Lerp(Color3.new(1, 1, 1), 0.25) })
		local outline = Instance.new("UIStroke")
		outline.Color = Color3.fromHex("#0b1020")
		outline.Thickness = 2
		outline.Parent = num
		local turn = part(m, `Turntable{i}`, Vector3.new(0.6, 18, 18), base * CFrame.new(0, st.h + 1.5, 0) * flat, Color3.fromHex("#37474f"), Enum.Material.Metal)
		turn.Shape = Enum.PartType.Cylinder
		turn.CanCollide = false
		local gui = Instance.new("BillboardGui")
		gui.Name = "Board"
		gui.Adornee = plinth
		gui.Size = UDim2.new(24, 0, 7.5, 0)
		gui.StudsOffsetWorldSpace = Vector3.new(0, st.h / 2 + 15, 0)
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
		spots[i] = { plinth = plinth, table = turn, at = base * CFrame.new(0, st.h + 1.8, 0), gui = gui, title = title, line = line, pic = pic }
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
				spot.line.Text = "Grow your town to get here!"
				spot.pic.Image = ""
				-- No face yet: the words take the whole card rather than sit by an empty circle.
				spot.pic.Visible = false
				SignText.move(spot.title, UDim2.fromScale(0.05, 0.08))
				SignText.move(spot.line, UDim2.fromScale(0.05, 0.56))
				spot.title.Size = UDim2.fromScale(0.9, 0.46)
				spot.line.Size = UDim2.fromScale(0.9, 0.34)
				spot.title.TextXAlignment = Enum.TextXAlignment.Center
				spot.line.TextXAlignment = Enum.TextXAlignment.Center
				continue
			end
			filled += 1
			spot.title.Text = `{STEPS[i].medal} {t.town}`
			spot.line.Text = `{t.name}   {commas(math.floor(tonumber(t.points) or 0))} pts`
			spot.pic.Image = `rbxthumb://type=AvatarHeadShot&id={t.id}&w=150&h=150`
			spot.pic.Visible = true
			SignText.move(spot.title, UDim2.fromScale(0.32, 0.08))
			SignText.move(spot.line, UDim2.fromScale(0.32, 0.56))
			spot.title.Size = UDim2.fromScale(0.66, 0.46)
			spot.line.Size = UDim2.fromScale(0.66, 0.34)
			spot.title.TextXAlignment = Enum.TextXAlignment.Left
			spot.line.TextXAlignment = Enum.TextXAlignment.Left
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
					car:ScaleTo(car:GetScale() * CAR_SCALE * SIZE)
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
		sub.Text = if filled > 0 then "Grow your town to get here!" else "Top 3 towns go up every Monday"
	end

	-- Shrink it all toward the middle (parts, and the boards' heights over the plinths).
	local function smaller(cf: CFrame): CFrame
		return (cf - cf.Position) + middle + (cf.Position - middle) * SIZE
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local cf = d.CFrame
			d.Size *= SIZE
			d.CFrame = smaller(cf)
		elseif d:IsA("BillboardGui") then
			d.StudsOffsetWorldSpace *= SIZE
		end
	end
	for _, spot in spots do
		spot.at = smaller(spot.at)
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
