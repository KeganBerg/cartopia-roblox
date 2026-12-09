--!strict
-- The time trials' start gates (server/Trials): a chunky arch over the road in the route's colour
-- with its name on both sides, a "stop here" sign floating over it that shows from far off, and a
-- board beside the road with the route's all-time best times. A handful of parts each; nothing
-- collides, so traffic and players drive straight through.

local TrialRoutes = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrialRoutes")) :: any

local TrialGates = {}

local INK = Color3.fromHex("#14213d")
local WHITE = Color3.new(1, 1, 1)
local SPAN = 64 -- between the posts' middles (the road is 44 wide, plus its kerbs)
local HIGH = 30
local ROWS = 5

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function label(parent: Instance, text: string, size: number, color: Color3, pos: UDim2, sz: UDim2, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	l.Position = pos
	l.Size = sz
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.TextScaled = false
	l.TextStrokeTransparency = 1
	local s = Instance.new("UIStroke")
	s.Thickness = math.max(2, size / 14)
	s.Color = INK
	s.Parent = l
	l.Parent = parent
	return l
end

local function surface(p: BasePart, face: Enum.NormalId, pps: number): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = 0
	g.MaxDistance = 700
	g.Parent = p
	return g
end

-- Builds route's gate at `gate` ({ x, y, z, dx, dz }: where it stands and the way out of it).
-- Returns its board, for show.
function TrialGates.build(parent: Instance, route: any, gate: any, _pitch: number): any
	local color = Color3.fromHex(route.color)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.35)
	local y = gate.y or -0.5
	local at = Vector3.new(gate.x, y, gate.z)
	local dir = Vector3.new(gate.dx, 0, gate.dz).Unit
	local face = CFrame.lookAt(at, at + dir)
	local right = face.RightVector

	local m = Instance.new("Model")
	m.Name = `Trial_{route.id}`
	m:SetAttribute("Route", route.id)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	-- Posts, with a white band near the top, on chunky feet.
	for _, side in { -1, 1 } do
		local base = at + right * side * SPAN / 2
		part(m, "Foot", Vector3.new(8, 3, 8), face.Rotation + base + Vector3.new(0, 1.5, 0), INK)
		part(m, "Post", Vector3.new(5, HIGH, 5), face.Rotation + base + Vector3.new(0, HIGH / 2 + 3, 0), color)
		part(m, "Band", Vector3.new(5.4, 2, 5.4), face.Rotation + base + Vector3.new(0, HIGH - 2, 0), WHITE, Enum.Material.Neon)
	end
	-- The beam over the road, its name on both faces.
	local beam = part(m, "Beam", Vector3.new(SPAN + 8, 9, 3), face + Vector3.new(0, HIGH + 7.5, 0), dark)
	part(m, "Glow", Vector3.new(SPAN + 8, 1.2, 3.4), face + Vector3.new(0, HIGH + 2.6, 0), color, Enum.Material.Neon)
	for _, side in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local g = surface(beam, side, 12)
		label(g, `⏱ {string.upper(route.name)}`, 76, WHITE, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	end
	-- Polish (2026-12-08): gold caps on the posts, a chequered start strip under the beam with
	-- marquee bulbs, and a gold trim along the beam's top.
	local GOLD = Color3.fromHex("#ffc531")
	for _, side in { -1, 1 } do
		local base = at + right * side * SPAN / 2
		part(m, "Cap", Vector3.new(6.6, 2, 6.6), face.Rotation + base + Vector3.new(0, HIGH + 3.4, 0), GOLD, Enum.Material.Metal)
	end
	part(m, "BeamTrim", Vector3.new(SPAN + 9, 1.2, 3.6), face + Vector3.new(0, HIGH + 12.6, 0), GOLD, Enum.Material.Metal)
	local CHECKS = 16
	local w = (SPAN - 6) / CHECKS
	for k = 0, CHECKS - 1 do
		for row = 0, 1 do
			local x = -(SPAN - 6) / 2 + (k + 0.5) * w
			part(m, "Check", Vector3.new(w, 1.6, 2.6), face * CFrame.new(x, HIGH + 1.2 - row * 1.6, 0), if (k + row) % 2 == 0 then WHITE else INK)
		end
	end
	for k = 0, 9 do
		local x = -(SPAN - 4) / 2 + k * (SPAN - 4) / 9
		local bulb = part(m, "Bulb", Vector3.new(1.4, 1.4, 1.4), face * CFrame.new(x, HIGH - 1.4, 0), Color3.fromHex("#fff4cc"), Enum.Material.Neon)
		bulb.Shape = Enum.PartType.Ball
	end
	-- "Stop here" over the gate, readable from down the road.
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(240, 70)
	sign.StudsOffsetWorldSpace = Vector3.new(0, HIGH + 22, 0)
	sign.MaxDistance = 900
	sign.LightInfluence = 0
	sign.AlwaysOnTop = false
	sign.Adornee = beam
	label(sign, "TIME TRIAL", 30, color, UDim2.fromScale(0, 0), UDim2.new(1, 0, 0, 36))
	label(sign, "Stop under the arch to start", 18, WHITE, UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 24))
	sign.Parent = beam

	-- The board, beside the road just before the gate, facing the cars coming up to it.
	local spot = at + right * (SPAN / 2 + 26) - dir * 24
	local boardCf = CFrame.lookAt(spot, spot - dir)
	for _, s in { -1, 1 } do
		part(m, "Leg", Vector3.new(2.2, 13, 2.2), boardCf * CFrame.new(s * 11, 6.5, 0.6), INK)
		part(m, "LegFoot", Vector3.new(4, 1.2, 4), boardCf * CFrame.new(s * 11, 0.6, 0.6), dark)
	end
	local panel = part(m, "Board", Vector3.new(30, 22, 1.5), boardCf + Vector3.new(0, 12 + 11, 0), Color3.fromHex("#1b2a4a"))
	-- A frame in the route's colour round the board, and a lit strip on top.
	part(m, "Frame", Vector3.new(32.4, 24.4, 1.2), boardCf * CFrame.new(0, 12 + 11, 0.9), dark)
	part(m, "Trim", Vector3.new(33, 1.6, 2.4), boardCf + Vector3.new(0, 12 + 23, 0), color, Enum.Material.Neon)
	local g = surface(panel, Enum.NormalId.Front, 16)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundTransparency = 1
	bg.Parent = g
	label(bg, string.upper(route.name), 46, color, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 52))
	label(bg, route.blurb, 20, WHITE, UDim2.fromOffset(16, 58), UDim2.new(1, -32, 0, 26))
	label(bg, "🏆 BEST TIMES", 24, Color3.fromHex("#ffd23f"), UDim2.fromOffset(0, 96), UDim2.new(1, 0, 0, 30))
	local rows: { { TextLabel } } = {}
	for i = 1, ROWS do
		local top = 130 + (i - 1) * 36
		local name = label(bg, "", 26, WHITE, UDim2.fromOffset(28, top), UDim2.new(0.62, -28, 0, 34), Enum.TextXAlignment.Left)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local time = label(bg, "", 26, WHITE, UDim2.new(0.62, 0, 0, top), UDim2.new(0.38, -28, 0, 34), Enum.TextXAlignment.Right)
		table.insert(rows, { name, time })
	end
	local empty = label(bg, "No times yet. Be the first!", 24, Color3.fromHex("#c6d7ee"), UDim2.fromOffset(0, 150), UDim2.new(1, 0, 0, 30))
	m.Parent = parent
	return { rows = rows, empty = empty }
end

-- Shows a route's best times (Trials:allTime rows) on its board.
function TrialGates.show(board: any, rows: { any })
	if not board then
		return
	end
	local medal = { "🥇", "🥈", "🥉" }
	for i, r in board.rows do
		local row = rows[i]
		r[1].Text = if row then `{medal[i] or tostring(i) .. "."} {row.name}` else ""
		r[2].Text = if row then TrialRoutes.format(row.ms) else ""
	end
	board.empty.Visible = #rows == 0
end

return TrialGates
