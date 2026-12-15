--!strict
-- The street race's arches (server/Trials): a chunky start arch over the road in the route's
-- colour with its name on both sides, a sign floating over it that shows from far off, the
-- all-time best times on a board on top, the start box painted behind it, and a finish arch at the
-- far end. Nothing collides, so cars drive straight through.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrialRoutes = require(Shared:WaitForChild("TrialRoutes")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any

local TrialGates = {}

local INK = Color3.fromHex("#14213d")
local WHITE = Color3.new(1, 1, 1)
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

-- An arch over the road at `at` (its middle on the road's top), facing `dir` (the way through
-- it): posts on chunky feet with gold caps and white bands, a beam with `title` on both faces, a
-- lit strip, a chequered strip and marquee bulbs under it. Returns the beam.
local function arch(m: Model, at: Vector3, dir: Vector3, span: number, title: string, color: Color3, dark: Color3): Part
	local face = CFrame.lookAt(at, at + dir)
	local right = face.RightVector
	for _, side in { -1, 1 } do
		local base = at + right * side * span / 2
		part(m, "Foot", Vector3.new(8, 3, 8), face.Rotation + base + Vector3.new(0, 1.5, 0), INK)
		part(m, "Post", Vector3.new(5, HIGH, 5), face.Rotation + base + Vector3.new(0, HIGH / 2 + 3, 0), color)
		part(m, "Band", Vector3.new(5.4, 2, 5.4), face.Rotation + base + Vector3.new(0, HIGH - 2, 0), WHITE, Enum.Material.Neon)
	end
	-- The beam over the road, its title on both faces.
	local beam = part(m, "Beam", Vector3.new(span + 8, 9, 3), face + Vector3.new(0, HIGH + 7.5, 0), dark)
	part(m, "Glow", Vector3.new(span + 8, 1.2, 3.4), face + Vector3.new(0, HIGH + 2.6, 0), color, Enum.Material.Neon)
	for _, side in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local g = surface(beam, side, 12)
		label(g, title, 76, WHITE, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	end
	-- Polish (2026-12-08): gold caps on the posts, a chequered strip under the beam with marquee
	-- bulbs, and a gold trim along the beam's top.
	local GOLD = Color3.fromHex("#ffc531")
	for _, side in { -1, 1 } do
		local base = at + right * side * span / 2
		part(m, "Cap", Vector3.new(6.6, 2, 6.6), face.Rotation + base + Vector3.new(0, HIGH + 3.4, 0), GOLD, Enum.Material.Metal)
	end
	part(m, "BeamTrim", Vector3.new(span + 9, 1.2, 3.6), face + Vector3.new(0, HIGH + 12.6, 0), GOLD, Enum.Material.Metal)
	local CHECKS = 16
	local w = (span - 6) / CHECKS
	for k = 0, CHECKS - 1 do
		for row = 0, 1 do
			local x = -(span - 6) / 2 + (k + 0.5) * w
			part(m, "Check", Vector3.new(w, 1.6, 2.6), face * CFrame.new(x, HIGH + 1.2 - row * 1.6, 0), if (k + row) % 2 == 0 then WHITE else INK)
		end
	end
	for k = 0, 9 do
		local x = -(span - 4) / 2 + k * (span - 4) / 9
		local bulb = part(m, "Bulb", Vector3.new(1.4, 1.4, 1.4), face * CFrame.new(x, HIGH - 1.4, 0), Color3.fromHex("#fff4cc"), Enum.Material.Neon)
		bulb.Shape = Enum.PartType.Ball
	end
	-- A chequered line painted across the road under it.
	local LINE = 18
	local lw = (span - 12) / LINE
	for k = 0, LINE - 1 do
		for row = 0, 1 do
			local x = -(span - 12) / 2 + (k + 0.5) * lw
			part(m, "Line", Vector3.new(lw, 0.1, 2.2), face * CFrame.new(x, 0.06, (row - 0.5) * 2.2), if (k + row) % 2 == 0 then WHITE else INK)
		end
	end
	return beam
end

-- Words painted flat on the road at `cf` (its top face), `w` by `d` studs.
local function painted(m: Model, cf: CFrame, w: number, d: number, text: string, size: number, color: Color3)
	local p = part(m, "Paint", Vector3.new(w, 0.1, d), cf, INK)
	p.Transparency = 1
	local g = surface(p, Enum.NormalId.Top, 10)
	g.MaxDistance = 400
	label(g, text, size, color, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
end

-- Builds a route's start and finish: the start arch at `gate` ({ x, y, z, dx, dz }: where it
-- stands and the way out of it) with the best-times board on top of it facing the start box, the
-- start box painted on the road behind it (its outline, a grid of slots, "2 DRIVERS TO START"),
-- and the finish arch at the route's last corner. Returns its board, for show.
function TrialGates.build(parent: Instance, route: any, gate: any, _pitch: number): any
	local color = Color3.fromHex(route.color)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.35)
	local y = gate.y or -0.5
	local at = Vector3.new(gate.x, y, gate.z)
	local dir = Vector3.new(gate.dx, 0, gate.dz).Unit
	local face = CFrame.lookAt(at, at + dir)
	local SPAN = TrialGates.span(route)

	local m = Instance.new("Model")
	m.Name = `Trial_{route.id}`
	m:SetAttribute("Route", route.id)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local beam = arch(m, at, dir, SPAN, `⏱ {string.upper(route.name)}`, color, dark)
	-- "Stop here" over the arch, readable from down the street.
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(300, 70)
	sign.StudsOffsetWorldSpace = Vector3.new(0, HIGH + 46, 0)
	sign.MaxDistance = 900
	sign.LightInfluence = 0
	sign.AlwaysOnTop = false
	sign.Adornee = beam
	label(sign, `STREET RACE {route.miles} MILES`, 30, color, UDim2.fromScale(0, 0), UDim2.new(1, 0, 0, 36))
	label(sign, `{route.need} drivers: stop in the start box`, 18, WHITE, UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 24))
	sign.Parent = beam

	-- The board, standing on the beam on two struts, facing the start box behind the arch (the
	-- drivers waiting there look straight at it); its back says what the arch is.
	local boardCf = face * CFrame.new(0, HIGH + 13.2 + 13, 0) * CFrame.Angles(0, math.pi, 0)
	for _, s in { -1, 1 } do
		part(m, "Strut", Vector3.new(2, 3, 2), face * CFrame.new(s * 10, HIGH + 14.7, 0), INK)
	end
	local panel = part(m, "Board", Vector3.new(30, 22, 1.5), boardCf, Color3.fromHex("#1b2a4a"))
	part(m, "Frame", Vector3.new(32.4, 24.4, 1.2), boardCf * CFrame.new(0, 0, 0.5), dark)
	part(m, "Trim", Vector3.new(33, 1.6, 2.4), boardCf * CFrame.new(0, 12.4, 0), color, Enum.Material.Neon)
	local g = surface(panel, Enum.NormalId.Front, 16)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundTransparency = 1
	bg.Parent = g
	label(bg, string.upper(route.name), 46, color, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 52))
	label(bg, `{route.need} drivers stop in the box to start`, 20, WHITE, UDim2.fromOffset(16, 58), UDim2.new(1, -32, 0, 26))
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
	local back = surface(panel, Enum.NormalId.Back, 16)
	label(back, "STREET RACE", 40, color, UDim2.fromOffset(0, 70), UDim2.new(1, 0, 0, 50))
	label(back, `{route.miles} MILES`, 64, WHITE, UDim2.fromOffset(0, 130), UDim2.new(1, 0, 0, 80))

	-- The start box behind the arch: its outline, four grid slots (two by two) and the words.
	local B = TrialRoutes.BOX_BACK
	local W = SPAN - 16 -- across, kerb to kerb less a little
	local function flat(name: string, size: Vector3, cf: CFrame, c: Color3)
		part(m, name, size, cf, c)
	end
	local box = face * CFrame.new(0, 0.06, B / 2 + 1.1)
	for _, s in { -1, 1 } do
		flat("Box", Vector3.new(0.8, 0.1, B), box * CFrame.new(s * W / 2, 0, 0), WHITE)
	end
	flat("Box", Vector3.new(W, 0.1, 0.8), box * CFrame.new(0, 0, B / 2), WHITE)
	for row = 0, 1 do
		for col = 0, 1 do
			-- A slot: a bracket open toward the arch, staggered like a real grid.
			local sx = (col - 0.5) * W / 2
			local sz = 14 + row * 30 + col * 8
			local slot = face * CFrame.new(sx, 0.07, sz)
			flat("Slot", Vector3.new(12, 0.1, 0.6), slot * CFrame.new(0, 0, 8), color)
			for _, e in { -1, 1 } do
				flat("Slot", Vector3.new(0.6, 0.1, 8), slot * CFrame.new(e * 6, 0, 4), color)
			end
		end
	end
	painted(m, face * CFrame.new(0, 0.12, B - 6) * CFrame.Angles(0, math.pi, 0), W - 6, 9, `{route.need} DRIVERS TO START`, 70, WHITE)

	-- The finish arch at the last corner, facing on the same way.
	local cs = TrialRoutes.corners(route)
	local last = cs[#cs]
	local fin = Vector3.new(last[1], y, last[2])
	arch(m, fin, dir, SPAN, "🏁 FINISH", color, dark)
	painted(m, CFrame.lookAt(fin, fin + dir) * CFrame.new(0, 0.12, 16) * CFrame.Angles(0, math.pi, 0), W - 6, 9, "FINISH", 80, WHITE)

	m.Parent = parent
	return { rows = rows, empty = empty }
end

-- Between the arch's posts' middles: on the sidewalk either side of a street race's road (its
-- furniture line, which shared/Metro keeps clear round them), else over a world road and its kerbs.
function TrialGates.span(route: any): number
	if route.race then
		return (Metro.RACE.half + 6) * 2
	end
	return 64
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
