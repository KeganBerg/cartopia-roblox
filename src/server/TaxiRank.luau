--!strict
-- The taxi ranks (shared/Jobs.ranks): where a shift starts (the START SHIFT prompt at the rank's
-- sign post by the kerb) and the weekly TOP CABBIE board, standing against the shop's front
-- beside the rank's bench. Velora's rank is Sal's from the Rush Hour Fares quest (its sign,
-- bench and luggage are the quest's props, shared/QuestProps "taxiRank"); Highvale's gets the same
-- sign, bench and luggage here, built to the same measure, so both ranks look alike.
--
--   TaxiRank.build(rank, parent)   -> { board (the board's face part), prompt }
--   TaxiRank.drawBoard(face, rows) the week's rows on the board
--   TaxiRank.roofSign(car, root, gold) the TAXI light on a driver's roof while on shift
--
-- And the couriers' depots (shared/Courier.depots, jobs build 2): Velora Parcel Co. on the post
-- office's forecourt, Highvale Parcel Co. on its square, each with a red PARCEL sign post (the
-- START SHIFT prompt), a postbox, a roll cage of parcels and a stack by the door, and the weekly
-- TOP COURIER board.
--
--   TaxiRank.buildDepot(depot, parent) -> { board, prompt }
--   TaxiRank.roofRack(car, root, gold)  the parcel rack on a courier's roof while on shift

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Jobs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Jobs")) :: any

local TaxiRank = {}

local INK = "#1b1b1b"
local RED = "#c62828"
local CARD = "#c8995a" -- cardboard
local TAPE = "#e8d6a8"
local YELLOW = "#fdd835"
local STEEL = "#263238"
local STEEL_2 = "#37474f"
local BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: string, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function label(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: string, stroke: string?, display: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	if display then
		l.Font = Enum.Font.LuckiestGuy
	else
		l.FontFace = BOLD
	end
	l.TextScaled = true
	l.TextColor3 = Color3.fromHex(color)
	l.Text = text
	if stroke then
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = Color3.fromHex(stroke)
	end
	if display then
		local SignText = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) :: any
		SignText.mark(l, "LuckiestGuy")
	end
	l.Parent = parent
	return l
end

-- A cardboard parcel: the box, a tape strip over its top and down both ends, and a white address
-- label on its front. cf is its middle; its front looks along cf's -Z.
local function box(m: Instance, cf: CFrame, size: Vector3, color: string?): Part
	local b = part(m, "Parcel", size, cf, color or CARD, Enum.Material.Cardboard)
	local t = math.min(size.X, size.Z) * 0.22
	part(m, "Tape", Vector3.new(t, size.Y + 0.04, size.Z + 0.04), cf, TAPE, Enum.Material.SmoothPlastic).CastShadow = false
	local lw, lh = math.min(size.X * 0.34, 1.2), math.min(size.Y * 0.32, 0.7)
	part(m, "Label", Vector3.new(lw, lh, 0.04), cf * CFrame.new(size.X * 0.24, -size.Y * 0.12, -size.Z / 2 - 0.02), "#f5f5f5").CastShadow = false
	return b
end
TaxiRank.box = box

-- Highvale's rank sign, bench and luggage, as the quest's at Sal's (same spots and sizes).
local function furniture(m: Model, frame: CFrame)
	local function at(u: number, y: number, v: number): CFrame
		return frame * CFrame.new(u, y, v)
	end
	local ku, kv = Jobs.POST_U, Jobs.POST_V
	local up = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up
	part(m, "RankPost", Vector3.new(5, 0.36, 0.36), at(ku, 2.5, kv) * up, STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
	part(m, "RankBase", Vector3.new(0.24, 1.2, 1.2), at(ku, 0.12, kv) * up, STEEL_2, Enum.Material.Metal, Enum.PartType.Cylinder)
	-- The sign, read along the street both ways: TAXI in black on yellow, a checker band under it.
	local sign = part(m, "RankSign", Vector3.new(0.2, 1.5, 3.4), at(ku, 6.2, kv), YELLOW)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Taxi"
		g.Face = face
		g.CanvasSize = Vector2.new(340, 150)
		g.LightInfluence = 0.4
		g.MaxDistance = 400
		g.Parent = sign
		label(g, "Word", "TAXI", UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, 126), INK, nil, true)
	end
	for k = 0, 7 do
		part(m, "Check", Vector3.new(0.24, 0.43, 0.43), at(ku, 5.23, kv - 1.5 + k * 0.43), if k % 2 == 0 then INK else "#fafafa")
	end
	part(m, "RankRoof", Vector3.new(0.5, 0.2, 3.6), at(ku, 7.05, kv), STEEL, Enum.Material.Metal)
	-- The bench against the shop's front, facing the street.
	local bu, bv = -5, -1.6
	part(m, "BenchSeat", Vector3.new(4.2, 0.3, 1.3), at(bu, 1.5, bv), "#6d4c33", Enum.Material.WoodPlanks)
	part(m, "BenchBack", Vector3.new(4.2, 1.4, 0.2), at(bu, 2.5, bv - 0.6), "#6d4c33", Enum.Material.WoodPlanks)
	for _, e in { -1, 1 } do
		part(m, "BenchLeg", Vector3.new(0.25, 1.5, 1.2), at(bu + e * 1.8, 0.75, bv), STEEL, Enum.Material.Metal)
	end
	part(m, "Suitcase", Vector3.new(1.6, 2.4, 0.8), at(bu - 3, 1.2, bv), "#8e2b2b", Enum.Material.Leather)
	part(m, "SuitcaseHandle", Vector3.new(0.7, 0.3, 0.2), at(bu - 3, 2.55, bv), INK, Enum.Material.Rubber)
	part(m, "Suitcase", Vector3.new(1.4, 1.4, 0.9), at(bu - 3.2, 0.7, bv + 1.2), "#2e5e8e", Enum.Material.Leather)
end

-- The TOP CABBIE board: a framed board on two posts with feet, a yellow and black checker band
-- along its top, a lit roof sign (a taxi's own TAXI light) on it, and a plaque under it saying how
-- to start a shift. Its face looks out at the street.
local function board(m: Model, frame: CFrame, name: string, courier: boolean?, at: number?): BasePart
	local W, H, LIFT = 6.4, 4.4, 1.6
	-- (Turned to face the street: a part's front is its -Z, the frame's street is +Z.)
	local base = frame * CFrame.new(at or Jobs.BOARD_U, 0, Jobs.BOARD_V) * CFrame.Angles(0, math.pi, 0)
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	for _, sx in { -1, 1 } do
		local px = sx * (W / 2 + 0.2)
		part(m, "BoardFoot", Vector3.new(1.1, 0.25, 1.1), at(px, 0.125, 0), "#9a9890", Enum.Material.Concrete)
		part(m, "BoardPost", Vector3.new(0.32, LIFT + H + 0.3, 0.32), at(px, 0.25 + (LIFT + H + 0.3) / 2, 0), STEEL, Enum.Material.Metal)
		part(m, "BoardCap", Vector3.new(0.46, 0.16, 0.46), at(px, 0.25 + LIFT + H + 0.38, 0), INK, Enum.Material.Metal)
	end
	local mid = 0.25 + LIFT + H / 2
	part(m, "BoardBack", Vector3.new(W, H, 0.24), at(0, mid, 0.08), STEEL, Enum.Material.Metal)
	part(m, "BoardRailTop", Vector3.new(W + 0.3, 0.22, 0.4), at(0, mid + H / 2, 0), STEEL_2, Enum.Material.Metal)
	part(m, "BoardRailFoot", Vector3.new(W + 0.3, 0.22, 0.4), at(0, mid - H / 2, 0), STEEL_2, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		part(m, "BoardRailSide", Vector3.new(0.22, H, 0.4), at(sx * W / 2, mid, 0), STEEL_2, Enum.Material.Metal)
	end
	-- The checker band along the top, inside the frame (a courier's: red and white post stripes).
	local n = 14
	local cw = (W - 0.3) / n
	for k = 0, n - 1 do
		local a, b = INK, YELLOW
		if courier then
			a, b = RED, "#fafafa"
		end
		local c = part(m, "BoardCheck", Vector3.new(cw, 0.36, 0.06), at(-W / 2 + 0.15 + cw * (k + 0.5), mid + H / 2 - 0.3, -0.1), if k % 2 == 0 then a else b)
		c.CastShadow = false
	end
	local face = part(m, "Board", Vector3.new(W - 0.3, H - 0.78, 0.06), at(0, mid - 0.24, -0.1), "#20262f")
	face.CastShadow = false
	if courier then
		-- A parcel on top, taped and labelled, instead of the taxi light.
		local top = mid + H / 2 + 0.11
		part(m, "BoxBase", Vector3.new(1.9, 0.16, 0.7), at(0, top + 0.08, 0), INK, Enum.Material.Metal)
		box(m, at(0, top + 0.16 + 0.5, 0), Vector3.new(1.5, 1, 0.9), CARD)
		local plaque = part(m, "Plaque", Vector3.new(W - 0.4, LIFT - 0.5, 0.12), at(0, 0.25 + 0.3 + (LIFT - 0.5) / 2, -0.02), RED)
		plaque.CastShadow = false
		local pg = Instance.new("SurfaceGui")
		pg.Name = "Start"
		pg.Face = Enum.NormalId.Front
		pg.CanvasSize = Vector2.new(560, 96)
		pg.LightInfluence = 0.3
		pg.MaxDistance = 200
		pg.Parent = plaque
		label(pg, "Head", `📦 {string.upper(name)}`, UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 46), "#ffffff", nil, true)
		label(pg, "Sub", "Start a shift at the PARCEL sign", UDim2.fromOffset(0, 54), UDim2.new(1, 0, 0, 34), "#ffffff")
		return face
	end
	-- A taxi's roof light on top: TAXI lit in yellow, on a little black base.
	part(m, "LightBase", Vector3.new(1.9, 0.16, 0.7), at(0, mid + H / 2 + 0.19, 0), INK, Enum.Material.Metal)
	local lamp = part(m, "Light", Vector3.new(1.6, 0.55, 0.5), at(0, mid + H / 2 + 0.545, 0), "#ffe36b", Enum.Material.Neon)
	lamp.CastShadow = false
	for _, faceId in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Taxi"
		g.Face = faceId
		g.CanvasSize = Vector2.new(160, 55)
		g.LightInfluence = 0
		g.MaxDistance = 300
		g.Parent = lamp
		label(g, "Word", "TAXI", UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 47), INK, nil, true)
	end
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromHex("#ffd54a")
	glow.Range = 9
	glow.Brightness = 0.6
	glow.Parent = lamp
	-- The plaque between the posts under the board: what the rank is and how to start.
	local plaque = part(m, "Plaque", Vector3.new(W - 0.4, LIFT - 0.5, 0.12), at(0, 0.25 + 0.3 + (LIFT - 0.5) / 2, -0.02), YELLOW)
	plaque.CastShadow = false
	local pg = Instance.new("SurfaceGui")
	pg.Name = "Start"
	pg.Face = Enum.NormalId.Front
	pg.CanvasSize = Vector2.new(560, 96)
	pg.LightInfluence = 0.3
	pg.MaxDistance = 200
	pg.Parent = plaque
	label(pg, "Head", `🚕 {string.upper(name)}`, UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 46), INK, nil, true)
	label(pg, "Sub", "Start a shift at the TAXI sign", UDim2.fromOffset(0, 54), UDim2.new(1, 0, 0, 34), INK)
	return face
end

function TaxiRank.drawBoard(face: BasePart, rows: { { id: number, name: string, stars: number } }, courier: boolean?)
	local gui = face:FindFirstChild("Rows") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Rows"
		g.Face = Enum.NormalId.Front
		g.CanvasSize = Vector2.new(560, 320)
		g.LightInfluence = 0
		g.MaxDistance = 220
		g.Parent = face
		label(g, "Title", if courier then "TOP COURIER" else "TOP CABBIE", UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 54), if courier then "#ff8a80" else "#ffd54a", if courier then "#3a0000" else "#2a1a00", true)
		label(g, "Sub", "Most ★ this week", UDim2.fromOffset(0, 64), UDim2.new(1, 0, 0, 26), "#e8ecf2")
		for i = 1, Jobs.BOARD_TOP do
			local row = Instance.new("TextLabel")
			row.Name = `Row{i}`
			row.BackgroundColor3 = if i % 2 == 0 then Color3.fromHex("#2b333f") else Color3.fromHex("#343e4c")
			row.BorderSizePixel = 0
			local col = (i - 1) // 5
			local line = (i - 1) % 5
			row.Position = UDim2.fromOffset(14 + col * 272, 100 + line * 42)
			row.Size = UDim2.fromOffset(260, 36)
			row.FontFace = BOLD
			row.TextScaled = true
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = Color3.new(1, 1, 1)
			row.Text = ""
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 10)
			pad.PaddingRight = UDim.new(0, 10)
			pad.PaddingTop = UDim.new(0, 5)
			pad.PaddingBottom = UDim.new(0, 5)
			pad.Parent = row
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = row
			row.Parent = g
		end
		gui = g
	end
	local medals = { "🥇", "🥈", "🥉" }
	for i = 1, Jobs.BOARD_TOP do
		local row = (gui :: SurfaceGui):FindFirstChild(`Row{i}`) :: TextLabel?
		if row then
			local r = rows[i]
			if r then
				local name = if #r.name > 13 then r.name:sub(1, 12) .. "…" else r.name
				row.Text = `{medals[i] or `{i}.`}  {name}   ★ {r.stars}`
				row.TextColor3 = if i == 1 then Color3.fromHex("#ffe17a") else Color3.new(1, 1, 1)
			elseif i == 1 then
				row.Text = if courier then "Be the first! 📦" else "Be the first! 🚕"
				row.TextColor3 = Color3.fromHex("#ffe17a")
			else
				row.Text = `{i}.  —`
				row.TextColor3 = Color3.fromHex("#8e9aab")
			end
		end
	end
end

-- The cab's roof light, on a driver's car while they're on shift (everyone sees who's a taxi):
-- a yellow sign with TAXI both ways on a chrome foot, a checker band round its bottom, lit from
-- inside; gold, glowing brighter, from rank 5 (shared/Jobs.TAXI_PRIZES). Welded to the avatar's
-- root like the car's own parts (server/Drive), weightless and not solid.
function TaxiRank.roofSign(car: Model, root: BasePart, gold: boolean): Model
	local cf, size = car:GetBoundingBox()
	-- (The car's own size: the sign is a fifth of its width, on the roof's middle.)
	local w = math.clamp(math.min(size.X, size.Z) * 0.36, 2.2, 4.2)
	local top = cf * CFrame.new(0, size.Y / 2, 0)
	local m = Instance.new("Model")
	m.Name = "TaxiSign"
	local color = if gold then "#ffc928" else YELLOW
	local foot = part(m, "Foot", Vector3.new(w * 0.9, 0.16, w * 0.32), top * CFrame.new(0, 0.08, 0), "#cfd8dc", Enum.Material.Metal)
	local body = part(m, "Body", Vector3.new(w, w * 0.34, w * 0.26), top * CFrame.new(0, 0.16 + w * 0.17, 0), color, if gold then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	local band = part(m, "Band", Vector3.new(w + 0.02, w * 0.07, w * 0.26 + 0.02), top * CFrame.new(0, 0.16 + w * 0.035, 0), "#ffffff")
	local cap = part(m, "Cap", Vector3.new(w * 0.94, 0.08, w * 0.2), top * CFrame.new(0, 0.2 + w * 0.34, 0), if gold then "#fff3b0" else "#fff59d", Enum.Material.Neon)
	-- The checker band: black squares on white, both long sides.
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Checker"
		g.Face = face
		g.CanvasSize = Vector2.new(320, 22)
		g.LightInfluence = 0
		for i = 0, 15 do
			for j = 0, 1 do
				if (i + j) % 2 == 0 then
					local sq = Instance.new("Frame")
					sq.BorderSizePixel = 0
					sq.BackgroundColor3 = Color3.fromHex(INK)
					sq.Position = UDim2.fromScale(i / 16, j / 2)
					sq.Size = UDim2.fromScale(1 / 16, 1 / 2)
					sq.Parent = g
				end
			end
		end
		g.Parent = band
	end
	-- TAXI, both ways (front and back of the car).
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Taxi"
		g.Face = face
		g.CanvasSize = Vector2.new(300, 102)
		g.LightInfluence = 0
		label(g, "Words", if gold then "★ TAXI ★" else "TAXI", UDim2.fromScale(0.06, 0.08), UDim2.fromScale(0.88, 0.84), INK, nil, true)
		g.Parent = body
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex(if gold then "#ffd54f" else "#fff3b0")
	light.Range = if gold then 12 else 8
	light.Brightness = if gold then 1.2 else 0.6
	light.Shadows = false
	light.Parent = body
	for _, p in { foot, body, band, cap } do
		p.Anchored = false
		p.Massless = true
		p.CastShadow = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	m:SetAttribute("Gold", gold)
	m.Parent = car
	return m
end

-- Builds a rank (shared/Jobs.ranks' Rank) in `parent`.
function TaxiRank.build(r: any, parent: Instance): { board: BasePart?, prompt: ProximityPrompt? }
	local frame = CFrame.new(r.x, r.y, r.z) * CFrame.Angles(0, r.yaw, 0)
	local m = Instance.new("Model")
	m.Name = `TaxiRank_{r.id}`
	if r.city ~= "meridian" then
		furniture(m, frame)
	end
	local face = board(m, frame, r.name)
	m.Parent = parent
	-- START SHIFT: a prompt at the rank's sign post (on foot: E on a keyboard, a tap on phones).
	local spot = Instance.new("Part")
	spot.Name = "TaxiShift"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.new(1, 1, 1)
	spot.CFrame = frame * CFrame.new(Jobs.POST_U, 3, Jobs.POST_V - 1.5)
	spot:SetAttribute("City", r.city)
	-- (client/Taxi finds the prompts by this tag: off while driving, END SHIFT on a shift.)
	spot:AddTag("TaxiShift")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Shift"
	prompt.ActionText = "Start taxi shift"
	prompt.ObjectText = r.name
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 26 -- (from the kerb in a car; client/Taxi keeps it to 12 on foot)
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	spot.Parent = m
	return { board = face, prompt = prompt }
end

---------------------------------------------------------------------------------------------------
-- The depots (jobs build 2).

-- The parcel rack on a courier's roof while they're on shift: two rails on four feet with cross
-- bars, and a load of taped parcels held down by orange straps; gold rails and gold-wrapped parcels
-- with red ribbon from courier rank 5 (shared/Jobs.COURIER_PRIZES). Welded to the avatar's root
-- like the taxi light, weightless and not solid.
function TaxiRank.roofRack(car: Model, root: BasePart, gold: boolean): Model
	local cf, size = car:GetBoundingBox()
	local w = math.clamp(math.min(size.X, size.Z) * 0.5, 2.6, 4.6)
	local l = math.clamp(math.max(size.X, size.Z) * 0.32, 3, 6)
	-- (Along the car: the bounding box's longer side.)
	local turn = if size.X > size.Z then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new()
	local top = cf * CFrame.new(0, size.Y / 2, 0) * turn
	local m = Instance.new("Model")
	m.Name = "CourierRack"
	local rail = if gold then "#ffc928" else "#2b2f33"
	local mat = if gold then Enum.Material.Neon else Enum.Material.Metal
	local parts: { BasePart } = {}
	local function add(p: BasePart)
		table.insert(parts, p)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			add(part(m, "Foot", Vector3.new(0.3, 0.3, 0.5), top * CFrame.new(sx * w / 2, 0.15, sz * (l / 2 - 0.4)), "#1b1b1b", Enum.Material.Rubber))
		end
		add(part(m, "Rail", Vector3.new(0.18, 0.18, l), top * CFrame.new(sx * w / 2, 0.39, 0), rail, mat))
	end
	for _, sz in { -1, 0, 1 } do
		add(part(m, "Bar", Vector3.new(w, 0.14, 0.18), top * CFrame.new(0, 0.37, sz * (l / 2 - 0.5)), rail, mat))
	end
	-- The load: a big box at the back, two smaller in front, one on top.
	local load = {
		{ 0, 0.44 + 0.55, -l * 0.18, Vector3.new(w * 0.7, 1.1, l * 0.42) },
		{ -w * 0.18, 0.44 + 0.4, l * 0.24, Vector3.new(w * 0.36, 0.8, l * 0.3) },
		{ w * 0.2, 0.44 + 0.35, l * 0.26, Vector3.new(w * 0.32, 0.7, l * 0.26) },
		{ w * 0.04, 0.44 + 1.1 + 0.3, -l * 0.2, Vector3.new(w * 0.42, 0.6, l * 0.26) },
	}
	for _, e in load do
		local b = box(m, top * CFrame.new(e[1], e[2], e[3]), e[4], if gold then "#ffcf40" else CARD)
		if gold then
			b.Material = Enum.Material.Foil
		end
	end
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "Foot" and d.Name ~= "Rail" and d.Name ~= "Bar" then
			if gold and d.Name == "Tape" then
				d.Color = Color3.fromHex("#d32f2f")
			end
			add(d)
		end
	end
	-- Two straps over the load, down to the rails.
	for _, sz in { -0.3, 0.3 } do
		add(part(m, "Strap", Vector3.new(w + 0.06, 0.06, 0.22), top * CFrame.new(0, 0.44 + 1.13, sz * l * 0.5 - l * 0.05), "#ff7a00", Enum.Material.Fabric))
	end
	if gold then
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromHex("#ffd54f")
		glow.Range = 10
		glow.Brightness = 0.8
		glow.Shadows = false
		glow.Parent = parts[1]
	end
	for _, p in parts do
		p.Anchored = false
		p.Massless = true
		p.CastShadow = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	m:SetAttribute("Gold", gold)
	m.Parent = car
	return m
end

-- A depot's furniture (where along its front: the depot's layout): the PARCEL sign post (where the
-- prompt is), a blue mailbox (Highvale's; the post office has its own), a roll cage of parcels and a
-- stack against the front.
local function depotFurniture(m: Model, frame: CFrame, layout: any)
	local function at(u: number, y: number, v: number): CFrame
		return frame * CFrame.new(u, y, v)
	end
	local ku, kv = layout.post, Jobs.POST_V
	local up = CFrame.Angles(0, 0, math.pi / 2)
	part(m, "DepotPost", Vector3.new(5, 0.36, 0.36), at(ku, 2.5, kv) * up, STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
	part(m, "DepotBase", Vector3.new(0.24, 1.2, 1.2), at(ku, 0.12, kv) * up, STEEL_2, Enum.Material.Metal, Enum.PartType.Cylinder)
	local sign = part(m, "DepotSign", Vector3.new(0.2, 1.5, 3.6), at(ku, 6.2, kv), RED)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Parcel"
		g.Face = face
		g.CanvasSize = Vector2.new(360, 150)
		g.LightInfluence = 0.4
		g.MaxDistance = 400
		g.Parent = sign
		label(g, "Word", "PARCEL", UDim2.fromOffset(0, 16), UDim2.new(1, 0, 0, 118), "#ffffff", nil, true)
	end
	for k = 0, 7 do
		part(m, "Stripe", Vector3.new(0.24, 0.45, 0.45), at(ku, 5.21, kv - 1.575 + k * 0.45), if k % 2 == 0 then RED else "#fafafa")
	end
	part(m, "DepotRoof", Vector3.new(0.5, 0.2, 3.8), at(ku, 7.05, kv), STEEL, Enum.Material.Metal)
	-- The mailbox: the city's blue kind (as the post office's), on four legs, a rounded top and a
	-- pull-down slot.
	if layout.postbox then
		local pu, pv = layout.postbox, 5.2
		local BLUE = "#1f4fa8"
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(m, "MailboxLeg", Vector3.new(0.18, 0.9, 0.18), at(pu + sx * 0.75, 0.45, pv + sz * 0.55), INK, Enum.Material.Metal)
			end
		end
		part(m, "Mailbox", Vector3.new(1.8, 2.6, 1.4), at(pu, 0.9 + 1.3, pv), BLUE, Enum.Material.SmoothPlastic)
		part(m, "MailboxTop", Vector3.new(1.4, 1.8, 1.8), at(pu, 3.5, pv) * CFrame.Angles(0, 0, math.pi / 2), BLUE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		part(m, "MailboxSlot", Vector3.new(1.3, 0.34, 0.1), at(pu, 3.2, pv + 0.72), "#163a7d", Enum.Material.Metal).CastShadow = false
		part(m, "MailboxPlate", Vector3.new(0.9, 0.5, 0.06), at(pu, 2.2, pv + 0.72), "#f5f5f5").CastShadow = false
	end
	-- The roll cage against the front: a steel base on castors, mesh sides, parcels inside.
	local cu, cv = layout.cage, -1.4
	part(m, "CageBase", Vector3.new(3, 0.2, 2.2), at(cu, 0.55, cv), STEEL_2, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, "Castor", Vector3.new(0.4, 0.4, 0.2), at(cu + sx * 1.3, 0.2, cv + sz * 0.9) * CFrame.Angles(0, math.pi / 2, 0), INK, Enum.Material.Rubber, Enum.PartType.Cylinder)
			part(m, "CagePost", Vector3.new(0.12, 4, 0.12), at(cu + sx * 1.45, 2.65, cv + sz * 1.05), "#b0bec5", Enum.Material.Metal)
		end
	end
	for _, y in { 1.6, 2.7, 3.8, 4.6 } do
		for _, sz in { -1, 1 } do
			part(m, "CageBar", Vector3.new(2.9, 0.08, 0.08), at(cu, y, cv + sz * 1.05), "#b0bec5", Enum.Material.Metal)
		end
		part(m, "CageBar", Vector3.new(0.08, 0.08, 2.1), at(cu - 1.45, y, cv), "#b0bec5", Enum.Material.Metal)
	end
	box(m, at(cu - 0.6, 0.65 + 0.6, cv), Vector3.new(1.4, 1.2, 1.6))
	box(m, at(cu + 0.7, 0.65 + 0.45, cv - 0.2), Vector3.new(1.1, 0.9, 1.3), "#b98a4e")
	box(m, at(cu + 0.1, 0.65 + 1.2 + 0.4, cv + 0.1), Vector3.new(1.6, 0.8, 1.2), "#d2a868")
	box(m, at(cu + 0.8, 0.65 + 0.9 + 0.3, cv - 0.1), Vector3.new(0.8, 0.6, 0.8), "#c08f55")
	-- A stack of parcels against the front.
	local su, sv = layout.stack, -1.6
	box(m, at(su, 0.7, sv), Vector3.new(1.8, 1.4, 1.5))
	box(m, at(su + 1.7, 0.5, sv + 0.1), Vector3.new(1.3, 1, 1.2), "#b98a4e")
	box(m, at(su + 0.2, 1.4 + 0.45, sv) * CFrame.Angles(0, 0.25, 0), Vector3.new(1.3, 0.9, 1.1), "#d2a868")
end

-- Builds a depot (shared/Courier.depots) in `parent`.
function TaxiRank.buildDepot(d: any, parent: Instance): { board: BasePart?, prompt: ProximityPrompt? }
	local frame = CFrame.new(d.x, d.y, d.z) * CFrame.Angles(0, d.yaw, 0)
	local m = Instance.new("Model")
	m.Name = `Depot_{d.id}`
	local layout = d.layout or { post = Jobs.POST_U, board = Jobs.BOARD_U, cage = -9.5, stack = -13.6, postbox = 2.2 }
	depotFurniture(m, frame, layout)
	local face = board(m, frame, d.name, true, layout.board)
	m.Parent = parent
	local spot = Instance.new("Part")
	spot.Name = "CourierShift"
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Size = Vector3.new(1, 1, 1)
	spot.CFrame = frame * CFrame.new(layout.post, 3, Jobs.POST_V - 1.5)
	spot:SetAttribute("City", d.city)
	spot:AddTag("CourierShift")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Shift"
	prompt.ActionText = "Start courier shift"
	prompt.ObjectText = d.name
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 26 -- (from the kerb in a car; client/Taxi keeps it to 12 on foot)
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	spot.Parent = m
	return { board = face, prompt = prompt }
end

return TaxiRank
