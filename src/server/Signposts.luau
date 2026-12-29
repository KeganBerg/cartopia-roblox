--!strict
-- Builds the road signs that point the way to the new places (shared/Signposts says where they
-- stand and what each says): a galvanised post on the right of the road on a concrete footing,
-- two arms and a brace reaching out over the lanes, and the green panel hung from them, its words
-- drawn on a SurfaceGui (white border, rounded corners, each place's picture in a white tile and
-- a rounded arrow), the way motorway signs look.
--
-- Built once at start into World.Signposts. ~14 parts a sign; nothing collides except the post.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local S = require(Shared:WaitForChild("Signposts")) :: any

local Signposts = {}

local PPS = 20 -- the panel's SurfaceGui pixels per stud
local GREEN_TOP, GREEN_BOTTOM = Color3.fromHex("#13894c"), Color3.fromHex("#0b6a39")
local BLUE_TOP, BLUE_BOTTOM = Color3.fromHex("#1f74c9"), Color3.fromHex("#114c90") -- (the Mango Key ferry's)
local STEEL = Color3.fromHex("#a3abb3")
local STEEL_DARK = Color3.fromHex("#7d868f")
local CONCRETE = Color3.fromHex("#b9b4aa")

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- A round pipe from a to b (a Cylinder runs along its X).
local function pipe(parent: Instance, name: string, a: Vector3, b: Vector3, d: number, color: Color3): Part
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	return part(parent, name, Vector3.new(len, d, d), cf, color, Enum.Material.Metal, Enum.PartType.Cylinder)
end

local function ui(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

-- A rounded arrow in a `size` px box, pointing `deg` clockwise from up.
local function arrow(parent: Instance, size: number, deg: number, x: number, y: number)
	local box = ui("Frame", { Name = "Arrow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), Rotation = deg }, parent)
	local w = math.floor(size * 0.17)
	local function bar(name: string, cx: number, cy: number, h: number, rot: number)
		local b = ui("Frame", { Name = name, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(w, h), Rotation = rot }, box)
		ui("UICorner", { CornerRadius = UDim.new(0.5, 0) }, b)
	end
	local tipY = size * 0.1
	local head = size * 0.48
	local o = head / 2 * math.sqrt(0.5)
	bar("Shaft", size / 2, (tipY + w * 0.3 + size * 0.95) / 2, size * 0.95 - tipY - w * 0.3, 0)
	bar("HeadL", size / 2 - o + w * 0.18, tipY + o + w * 0.18, head, 45)
	bar("HeadR", size / 2 + o - w * 0.18, tipY + o + w * 0.18, head, -45)
end

-- The panel's face: rows of { picture, name, arrow }.
function Signposts.face(panel: BasePart, rows: { any }, w: number, h: number, blue: boolean?): SurfaceGui
	local gui = ui("SurfaceGui", {
		Name = "Face",
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = PPS,
		LightInfluence = 0.45,
		Brightness = 1.2,
		MaxDistance = 900,
		ClipsDescendants = true,
	}, panel)
	local W, H = w * PPS, h * PPS
	local inset = 6
	local board = ui("Frame", { Name = "Board", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Position = UDim2.fromOffset(inset, inset), Size = UDim2.fromOffset(W - inset * 2, H - inset * 2) }, gui)
	ui("UICorner", { CornerRadius = UDim.new(0, 30) }, board)
	ui("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, if blue then BLUE_TOP else GREEN_TOP), ColorSequenceKeypoint.new(1, if blue then BLUE_BOTTOM else GREEN_BOTTOM) }) }, board)
	-- The white border, just inside the edge.
	local rim = ui("Frame", { Name = "Rim", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24) }, board)
	ui("UICorner", { CornerRadius = UDim.new(0, 20) }, rim)
	ui("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, rim)
	local rowH = S.ROW * PPS
	local top = (H - inset * 2 - rowH * #rows) / 2
	local padX = 34
	local tile = math.floor(rowH * 0.64)
	local arrowBox = math.floor(rowH * 0.78)
	local inner = W - inset * 2
	-- One column for the pictures and names: past the left arrows' room when any row turns left.
	-- (And the names run on to the right edge when no row's arrow is on the right.)
	local anyLeft, anyRight = false, false
	for _, r in rows do
		if r.arrow < 0 then
			anyLeft = true
		else
			anyRight = true
		end
	end
	-- Each row's picture and name together sit in the middle of the room between the arrows.
	local x0 = padX + (if anyLeft then arrowBox + 16 else 0)
	local gapX = 18
	local roomW = inner - padX - (if anyRight then arrowBox + 16 else 0) - x0
	local textW = roomW - tile - gapX
	-- One size for every name on the sign: as big as the row allows, smaller only when the longest
	-- name needs it (Builder Sans ExtraBold runs about 0.55 of its size a letter).
	local size = math.floor(rowH * 0.5)
	for _, r in rows do
		size = math.min(size, math.floor(textW / math.max(1, #r.text * 0.55)))
	end
	for i, r in rows do
		local y = top + (i - 1) * rowH
		local row = ui("Frame", { Name = `Row{i}`, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, rowH) }, board)
		local group = ui("Frame", { Name = "Group", BackgroundTransparency = 1, Position = UDim2.fromOffset(x0, 0), Size = UDim2.new(0, roomW, 1, 0) }, row)
		ui("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gapX),
		}, group)
		local chip = ui("Frame", { Name = "Tile", LayoutOrder = 1, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.fromOffset(tile, tile) }, group)
		ui("UICorner", { CornerRadius = UDim.new(0, 14) }, chip)
		ui("TextLabel", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = r.icon, TextSize = math.floor(tile * 0.68), FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold) }, chip)
		local name = ui("TextLabel", {
			Name = "Name",
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 0, rowH),
			Text = r.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = size,
			FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold),
		}, group)
		-- (Builder Sans's capitals sit a touch high in their line: 2 px down.)
		ui("UIPadding", { PaddingTop = UDim.new(0, 4) }, name)
		ui("UISizeConstraint", { MaxSize = Vector2.new(textW, math.huge) }, name)
		-- Left arrows go on the left, the rest on the right, as on real signs.
		local ax = if r.arrow < 0 then padX + arrowBox / 2 else inner - padX - arrowBox / 2
		arrow(row, arrowBox, r.arrow, ax, rowH / 2)
	end
	return gui
end

-- One sign.
function Signposts.build(parent: Instance, s: any, i: number): Model
	local m = Instance.new("Model")
	m.Name = `Signpost{i}`
	local px, pz, mx, mz = S.frame(s)
	local W = S.WIDTH
	-- (The ferry's blue ones are one row high.)
	local H = math.max(if s.blue then 1 else 2, #s.rows) * S.ROW + 2.4
	local y0 = s.y
	local bottom = y0 + S.CLEAR
	local topY = bottom + H
	-- The panel faces the drivers who read it (towards -(dx, dz)).
	local face = Vector3.new(-s.dx, 0, -s.dz)
	local mid = Vector3.new(mx, bottom + H / 2, mz)
	local panelCf = CFrame.lookAt(mid, mid + face)
	local back = -face -- behind the panel, away from the drivers
	-- The post: on a concrete footing, down into the ground (the verge may dip), up past the panel.
	local postTop = topY + 1.2
	local base = Vector3.new(px, y0, pz)
	-- (Beside the highway's raised deck there's no verge at its level: the post runs on down.)
	if not s.deck then
		part(m, "Footing", Vector3.new(3.4, 1.4, 3.4), CFrame.lookAt(base + Vector3.new(0, -0.3, 0), base + Vector3.new(0, -0.3, 0) + face), CONCRETE, Enum.Material.Concrete)
	end
	local post = pipe(m, "Post", base + Vector3.new(0, if s.deck then -45 else -30, 0), Vector3.new(px, postTop, pz), 1.5, STEEL)
	post.CanCollide = true
	part(m, "Cap", Vector3.new(0.5, 1.9, 1.9), CFrame.new(px, postTop + 0.2, pz) * CFrame.Angles(0, 0, math.pi / 2), STEEL_DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
	-- Collar where the arms meet the post.
	for _, yy in { topY - 1.2, bottom + 1.2 } do
		part(m, "Collar", Vector3.new(0.9, 2.1, 2.1), CFrame.new(px, yy, pz) * CFrame.Angles(0, 0, math.pi / 2), STEEL_DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- Two arms behind the panel, out from the post to its far edge.
	local right = Vector3.new(-s.dz, 0, s.dx) -- the drivers' right
	local farEdge = Vector3.new(mx, 0, mz) - right * (W / 2 - 1.5)
	local behind = back * 0.9
	for k, yy in { topY - 1.2, bottom + 1.2 } do
		pipe(m, `Arm{k}`, Vector3.new(px, yy, pz), Vector3.new(farEdge.X, yy, farEdge.Z) + behind, 0.7, STEEL)
	end
	-- A brace from low on the post up to the top arm, and an end tie between the arms.
	local braceTo = Vector3.new(px, topY - 1.2, pz) - right * 9 + behind * 0.6
	pipe(m, "Brace", Vector3.new(px, bottom - 4, pz), braceTo, 0.5, STEEL)
	pipe(m, "Tie", Vector3.new(farEdge.X, topY - 1.2, farEdge.Z) + behind, Vector3.new(farEdge.X, bottom + 1.2, farEdge.Z) + behind, 0.5, STEEL)
	-- Clamps holding the panel to the arms.
	for _, f in { -0.42, -0.12, 0.18, 0.42 } do
		local at = Vector3.new(mx, 0, mz) + right * (W * f)
		for _, yy in { topY - 1.2, bottom + 1.2 } do
			part(m, "Clamp", Vector3.new(0.9, 1.1, 0.7), CFrame.lookAt(Vector3.new(at.X, yy, at.Z) + back * 0.55, Vector3.new(at.X, yy, at.Z) + back * 0.55 + face), STEEL_DARK, Enum.Material.Metal)
		end
	end
	-- The panel: a galvanised back (inside the face's rounded corners, so none pokes out) and the
	-- face in front.
	part(m, "Back", Vector3.new(W - 3, H - 3, 0.3), panelCf * CFrame.new(0, 0, 0.25), STEEL_DARK, Enum.Material.Metal)
	local panel = part(m, "Panel", Vector3.new(W, H, 0.2), panelCf, if s.blue then BLUE_BOTTOM else GREEN_BOTTOM)
	panel.Transparency = 1
	panel.CastShadow = false
	Signposts.face(panel, s.rows, W, H, s.blue)
	m.PrimaryPart = post
	m.Parent = parent
	return m
end

-- One crossroads sign (shared/Signposts.grid): a post just past the kerb on a footing, the panel
-- beside it reaching out over the verge, its back galvanised. Five parts.
function Signposts.buildSmall(parent: Instance, s: any, i: number, top: number): Model
	local m = Instance.new("Model")
	m.Name = `Crossroads{i}`
	local px, pz, mx, mz = S.smallFrame(s)
	local W = S.SMALL_WIDTH
	local H = S.ROW + 2.4
	local bottom = top + S.SMALL_LOW
	local face = Vector3.new(-s.dx, 0, -s.dz)
	local mid = Vector3.new(mx, bottom + H / 2, mz)
	local panelCf = CFrame.lookAt(mid, mid + face)
	local base = Vector3.new(px, top, pz)
	part(m, "Footing", Vector3.new(2.6, 1.2, 2.6), CFrame.lookAt(base + Vector3.new(0, -0.3, 0), base + Vector3.new(0, -0.3, 0) + face), CONCRETE, Enum.Material.Concrete)
	local postTop = bottom + H + 0.8
	local post = pipe(m, "Post", base + Vector3.new(0, -20, 0), Vector3.new(px, postTop, pz), 1.1, STEEL)
	post.CanCollide = true
	part(m, "Cap", Vector3.new(0.4, 1.4, 1.4), CFrame.new(px, postTop + 0.15, pz) * CFrame.Angles(0, 0, math.pi / 2), STEEL_DARK, Enum.Material.Metal, Enum.PartType.Cylinder)
	part(m, "Back", Vector3.new(W - 3, H - 3, 0.3), panelCf * CFrame.new(0, 0, 0.25), STEEL_DARK, Enum.Material.Metal)
	local panel = part(m, "Panel", Vector3.new(W, H, 0.2), panelCf, GREEN_BOTTOM)
	panel.Transparency = 1
	panel.CastShadow = false
	local gui = Signposts.face(panel, s.rows, W, H)
	gui.MaxDistance = 400
	m.PrimaryPart = post
	m.Parent = parent
	return m
end

function Signposts.start(world: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Signposts"
	for i, s in S.all() do
		local ok, err = pcall(Signposts.build, folder, s, i)
		if not ok then
			warn(`[Cartopia] signpost {i}: {err}`)
		end
	end
	-- The blue ones through Velora City to the Mango Key ferry.
	for i, s in S.ferry() do
		local ok, err = pcall(function()
			Signposts.build(folder, s, i).Name = `FerrySign{i}`
		end)
		if not ok then
			warn(`[Cartopia] ferry sign {i}: {err}`)
		end
	end
	-- The crossroads signs between the towns, on the grid's road top.
	local top = world:GetAttribute("RoadTop")
	local y = if type(top) == "number" then top else -0.5
	for i, s in S.grid() do
		local ok, err = pcall(Signposts.buildSmall, folder, s, i, y)
		if not ok then
			warn(`[Cartopia] crossroads sign {i}: {err}`)
		end
	end
	folder.Parent = world
	return folder
end

return Signposts
