--!strict
-- The taxi ranks (shared/Jobs.ranks): where a shift starts (the START SHIFT prompt at the rank's
-- sign post by the kerb) and the weekly TOP CABBIE board, standing against the shop's front
-- beside the rank's bench. Meridian's rank is Sal's from the Rush Hour Fares quest (its sign,
-- bench and luggage are the quest's props, shared/QuestProps "taxiRank"); Highvale's gets the same
-- sign, bench and luggage here, built to the same measure, so both ranks look alike.
--
--   TaxiRank.build(rank, parent)   -> { board (the board's face part), prompt }
--   TaxiRank.drawBoard(face, rows) the week's rows on the board
--   TaxiRank.roofSign(car, root, gold) the TAXI light on a driver's roof while on shift

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Jobs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Jobs")) :: any

local TaxiRank = {}

local INK = "#1b1b1b"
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
	l.Parent = parent
	return l
end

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
local function board(m: Model, frame: CFrame, name: string): BasePart
	local W, H, LIFT = 6.4, 4.4, 1.6
	-- (Turned to face the street: a part's front is its -Z, the frame's street is +Z.)
	local base = frame * CFrame.new(Jobs.BOARD_U, 0, Jobs.BOARD_V) * CFrame.Angles(0, math.pi, 0)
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
	-- The checker band along the top, inside the frame.
	local n = 14
	local cw = (W - 0.3) / n
	for k = 0, n - 1 do
		local c = part(m, "BoardCheck", Vector3.new(cw, 0.36, 0.06), at(-W / 2 + 0.15 + cw * (k + 0.5), mid + H / 2 - 0.3, -0.1), if k % 2 == 0 then INK else YELLOW)
		c.CastShadow = false
	end
	local face = part(m, "Board", Vector3.new(W - 0.3, H - 0.78, 0.06), at(0, mid - 0.24, -0.1), "#20262f")
	face.CastShadow = false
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

function TaxiRank.drawBoard(face: BasePart, rows: { { id: number, name: string, stars: number } })
	local gui = face:FindFirstChild("Rows") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Rows"
		g.Face = Enum.NormalId.Front
		g.CanvasSize = Vector2.new(560, 320)
		g.LightInfluence = 0
		g.MaxDistance = 220
		g.Parent = face
		label(g, "Title", "TOP CABBIE", UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 54), "#ffd54a", "#2a1a00", true)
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
				row.Text = "Be the first! 🚕"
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
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	spot.Parent = m
	return { board = face, prompt = prompt }
end

return TaxiRank
