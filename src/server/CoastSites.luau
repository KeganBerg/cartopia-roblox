--!strict
-- The Coast to Coast race's places in the world (server/CoastRace, shared/CoastRace): the start arch by
-- Alpenglow Village with its grid painted behind it, the finish arch at the end of Hoodoo Road, a
-- board of the week's best times beside each, and the four pit stops off the road's left (concrete, a
-- lit canopy, a painted box, a fuel rig, tyres and tools).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local C = require(Shared:WaitForChild("CoastRace")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any

local CoastSites = {}

local NAVY = Color3.fromHex("#1c2f63")
local INK = Color3.fromHex("#14234f")
local GOLD = Color3.fromHex("#ffb52e")
local STEEL = Color3.fromHex("#c4ccd6")
local BASE = Color3.fromHex("#2b3038")
local BLACK = Color3.fromHex("#1b1f26")
local WHITE = Color3.fromHex("#f4f6fa")
local RED = Color3.fromHex("#d8362e")
local YELLOW = Color3.fromHex("#ffc53a")
local CONCRETE = Color3.fromHex("#8d949e")
local M = Enum.Material

CoastSites.CENTRE = -5.5 -- the road's middle, studs right of the way (which runs in the right-hand lane)
CoastSites.SPAN = 52 -- between an arch's legs' middles
CoastSites.HIGH = 24
CoastSites.BOARD = { side = -47.5, on = -4, w = 22, h = 15 } -- the best-times boards, from their arch
local ROWS = 5

type Look = { solid: boolean?, shape: Enum.PartType?, rx: number?, ry: number?, rz: number?, shadow: boolean? }
type Put = (name: string, sx: number, sy: number, sz: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?, look: Look?) -> Part

-- Lays parts in a frame: x to the right of the way in, y up, z back along it (so -z is onward).
local function putter(m: Model, frame: CFrame): Put
	return function(name, sx, sy, sz, x, y, z, color, material, look)
		local l: Look = look or {}
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = l.solid == true
		p.CanTouch = false
		p.CanQuery = l.solid == true
		p.CastShadow = l.shadow ~= false
		if l.shape then
			p.Shape = l.shape
		end
		p.Size = Vector3.new(sx, sy, sz)
		p.CFrame = frame * CFrame.new(x, y, z) * CFrame.Angles(l.rx or 0, l.ry or 0, l.rz or 0)
		p.Color = color
		p.Material = material or M.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
end

local UP = math.pi / 2 -- a Cylinder lies along its x: this stands it up (rz)

local function gui(p: BasePart, face: Enum.NormalId, pps: number): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = 0.15
	g.MaxDistance = 900
	g.Parent = p
	return g
end

local function words(parent: Instance, text: string, size: number, color: Color3, pos: UDim2, sz: UDim2, align: Enum.TextXAlignment?, line: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	l.Position = pos
	l.Size = sz
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.TextStrokeTransparency = 1
	if (line or 1) > 0 then
		local s = Instance.new("UIStroke")
		s.Thickness = line or math.max(2, size / 14)
		s.Color = INK
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = l
	end
	SignText.mark(l)
	l.Parent = parent
	return l
end

local function run(from: string, to: string): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex(from)), ColorSequenceKeypoint.new(1, Color3.fromHex(to)) })
end

-- Fills a face with a run of colour from one side to the other.
local function wash(g: SurfaceGui, from: string, to: string, turn: number?): Frame
	local f = Instance.new("Frame")
	f.Name = "Wash"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Size = UDim2.fromScale(1, 1)
	local gr = Instance.new("UIGradient")
	gr.Color = run(from, to)
	gr.Rotation = turn or 0
	gr.Parent = f
	f.Parent = g
	return f
end

local BACK, FRONT, TOP = Enum.NormalId.Back, Enum.NormalId.Front, Enum.NormalId.Top

-- A row of chequers w wide, two deep, each a flat part: `flat` on the road, else hanging.
local function chequers(put: Put, name: string, w: number, n: number, deep: number, y: number, flat: boolean)
	local each = w / n
	-- (One dark strip with the white squares on it: half the parts.)
	if flat then
		put(name, w, 0.1, deep, 0, y, 0, BLACK, nil, { shadow = false })
	else
		put(name, w, deep, 0.5, 0, y, 0, BLACK, nil, { shadow = false })
	end
	for k = 0, n - 1 do
		local x = -w / 2 + (k + 0.5) * each
		local off = (if k % 2 == 0 then 1 else -1) * deep / 4
		if flat then
			put(name, each, 0.1, deep / 2, x, y + 0.03, off, WHITE, nil, { shadow = false })
		else
			put(name, each, deep / 2, 0.6, x, y + off, 0, WHITE, nil, { shadow = false })
		end
	end
end

-- An arch over the road: two steel towers with banners, a long lit name on both sides, chequers under it
-- and across the road.
local function arch(m: Model, frame: CFrame, title: string, side: string, c1: string, c2: string)
	local put = putter(m, frame)
	local W, H = CoastSites.SPAN, CoastSites.HIGH
	for _, q in { -1, 1 } do
		local x = q * W / 2
		put("Foot", 6.4, 3.2, 6.4, x, 0.6, 0, BASE, M.Concrete, { solid = true })
		put("Plate", 5.6, 0.3, 5.6, x, 2.35, 0, STEEL, M.Metal)
		for _, i in { -1, 1 } do
			for _, j in { -1, 1 } do
				put("Leg", H, 0.7, 0.7, x + i * 1.6, H / 2 + 2, j * 1.6, STEEL, M.Metal, { shape = Enum.PartType.Cylinder, rz = UP })
			end
		end
		for k = 0, 5 do
			local y = 4 + k * (H - 4) / 6
			local lean = (if k % 2 == 1 then 1 else -1) * 0.8
			for _, j in { -1, 1 } do
				put("Brace", 3.2, 0.28, 0.28, x, y, j * 1.6, STEEL, M.Metal, { shadow = false })
				put("Brace", 4.4, 0.24, 0.24, x, y + 1.7, j * 1.6, STEEL, M.Metal, { rz = lean, shadow = false })
				put("Brace", 0.28, 0.28, 3.2, x + j * 1.6, y, 0, STEEL, M.Metal, { shadow = false })
			end
		end
		for _, j in { -1, 1 } do
			local banner = put("Banner", 4.2, H - 6, 0.3, x, H / 2 + 3, j * 2.2, NAVY)
			local g = gui(banner, if j == 1 then BACK else FRONT, 20)
			wash(g, c1, c2, 90)
			-- (Up the left one, down the right one, as you come to it from either way.)
			local l = words(g, side, 60, WHITE, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset((H - 6) * 20, 84), nil, 0)
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Rotation = if q * j == -1 then -90 else 90
		end
	end
	put("Beam", W + 9, 7.4, 4.6, 0, H + 3.2, 0, NAVY)
	put("Trim", W + 10, 0.6, 5.4, 0, H + 7.1, 0, GOLD)
	put("Trim", W + 10, 0.6, 5.4, 0, H - 0.7, 0, GOLD)
	for _, j in { -1, 1 } do
		local face = put("Name", W + 8.6, 6.6, 0.2, 0, H + 3.2, j * 2.4, NAVY, nil, { shadow = false })
		local g = gui(face, if j == 1 then BACK else FRONT, 16)
		wash(g, c1, c2)
		words(g, title, 84, WHITE, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), nil, 6)
	end
	chequers(put, "Valance", W - 7, 46, 2, H - 2.1, false)
	chequers(put, "Line", 28, 20, 2.8, 0.07, true)
end

-- The week's best, standing on the roadside facing the cars that come to it.
local function board(m: Model, frame: CFrame): any
	local put = putter(m, frame)
	local B = CoastSites.BOARD
	for _, q in { -1, 1 } do
		put("Post", 13, 0.9, 0.9, q * (B.w / 2 - 3), 4.5, -0.9, STEEL, M.Metal, { shape = Enum.PartType.Cylinder, rz = UP, solid = true })
		put("Foot", 2.6, 2.4, 2.6, q * (B.w / 2 - 3), 0, -0.9, BASE, M.Concrete)
	end
	local y = 5 + B.h / 2
	put("Case", B.w + 1.2, B.h + 1.2, 0.9, 0, y, -0.35, NAVY)
	put("Trim", B.w + 2, 0.6, 1.8, 0, y + B.h / 2 + 0.9, -0.2, GOLD)
	put("Trim", B.w + 2, 0.6, 1.8, 0, y - B.h / 2 - 0.9, -0.2, GOLD)
	local panel = put("Board", B.w, B.h, 0.3, 0, y, 0.2, INK, nil, { shadow = false })
	local g = gui(panel, BACK, 24)
	local bg = Instance.new("Frame")
	bg.Name = "Head"
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.Size = UDim2.new(1, 0, 0, 86)
	local gr = Instance.new("UIGradient")
	gr.Color = run("#3aa0ff", "#ff7a3c")
	gr.Parent = bg
	bg.Parent = g
	words(bg, "THIS WEEK'S BEST", 50, WHITE, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), nil, 4)
	local MEDAL = { Color3.fromHex("#ffd23f"), Color3.fromHex("#d5dde8"), Color3.fromHex("#f0a35e") }
	local rows = {}
	for i = 1, ROWS do
		local top = 98 + (i - 1) * 51
		local color = MEDAL[i] or WHITE
		local place = words(g, tostring(i), 36, color, UDim2.fromOffset(18, top), UDim2.fromOffset(44, 46), nil, 3)
		local name = words(g, "", 34, WHITE, UDim2.fromOffset(76, top), UDim2.new(1, -76 - 170, 0, 46), Enum.TextXAlignment.Left, 3)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local time = words(g, "", 34, color, UDim2.new(1, -168, 0, top), UDim2.fromOffset(148, 46), Enum.TextXAlignment.Right, 3)
		table.insert(rows, { place = place, name = name, time = time })
	end
	local empty = words(g, "No times yet. Be the first!", 34, WHITE, UDim2.fromOffset(0, 98), UDim2.new(1, 0, 1, -110), nil, 3)
	return { rows = rows, empty = empty }
end

-- PIT STOP on a navy board, lit, on the faces given.
local function pitSign(put: Put, w: number, h: number, x: number, y: number, z: number, ry: number, both: boolean?)
	put("SignCase", w + 0.8, h + 0.7, 0.8, x, y, z, NAVY, nil, { ry = ry })
	local face = put("Sign", w, h, 1, x, y, z, NAVY, nil, { ry = ry, shadow = false })
	for _, side in if both then { BACK, FRONT } else { BACK } do
		local g = gui(face, side, 16)
		wash(g, "#2f7fe0", "#ff7a3c")
		words(g, "PIT STOP", h * 13, WHITE, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), nil, 5)
	end
end

local function tyre(put: Put, x: number, y: number, z: number, look: Look)
	local lying = look.rz ~= nil
	look.shape = Enum.PartType.Cylinder
	put("Tyre", 0.96, 3.2, 3.2, x, y, z, BLACK, nil, look)
	local rim: Look = { shape = Enum.PartType.Cylinder, rz = look.rz, ry = look.ry, shadow = false }
	put("Rim", 1.04, 1.7, 1.7, x, y, z, STEEL, M.Metal, rim)
	put("Hub", 1.1, 0.7, 0.7, x, y, z, if lying then BASE else RED, nil, rim)
end

local function cone(put: Put, x: number, y: number, z: number)
	put("ConeFoot", 2.2, 0.25, 2.2, x, y + 0.12, z, BLACK, nil, { shadow = false })
	local ORANGE = Color3.fromHex("#ff7a1f")
	for k = 0, 5 do
		local d = 1.7 - k * 0.25
		put("Cone", 0.46, d, d, x, y + 0.45 + k * 0.42, z, if k == 2 or k == 3 then WHITE else ORANGE, nil, { shape = Enum.PartType.Cylinder, rz = UP, shadow = false })
	end
end

-- A pit stop, its frame's middle the painted box's (on the road's top beside it). The road is on its right.
local function pitStop(m: Model, frame: CFrame)
	local put = putter(m, frame)
	local PAD = C.PAD
	local T = PAD.top
	put("Pad", PAD.w, 1.2, PAD.l, 0, T - 0.6, 0, CONCRETE, M.Concrete, { solid = true, shadow = false })
	for _, q in { -1, 1 } do
		put("PadEnd", PAD.w, 1.18, 0.8, 0, T - 0.6, q * (PAD.l / 2 + 0.4), GOLD, nil, { solid = true, shadow = false })
	end
	-- Aprons sloping off it into the ground all round, so no edge of it is a step for a car.
	local fall, run = 1.7, 7
	local tilt = math.atan(fall / run)
	local slab = math.sqrt(fall * fall + run * run)
	local down = T - fall / 2 - math.cos(tilt) / 2
	for _, q in { -1, 1 } do
		put("Apron", PAD.w, 1, slab, 0, down, q * (PAD.l / 2 + 0.8 + run / 2 - math.sin(tilt) / 2), CONCRETE, M.Concrete, { rx = q * tilt, solid = true, shadow = false })
		put("Apron", slab, 1, PAD.l + 1.6, q * (PAD.w / 2 + run / 2 - math.sin(tilt) / 2), down, 0, CONCRETE, M.Concrete, { rz = -q * tilt, solid = true, shadow = false })
	end
	-- The box, and PIT on the way into it.
	local w, l = 15, 28
	for _, q in { -1, 1 } do
		put("Box", 0.7, 0.08, l, q * (w / 2 - 0.35), T + 0.02, 0, YELLOW, nil, { shadow = false })
		put("Box", w - 1.4, 0.08, 0.7, 0, T + 0.02, q * (l / 2 - 0.35), YELLOW, nil, { shadow = false })
	end
	local paint = put("Words", 14, 0.08, 9, 0, T + 0.02, 27, CONCRETE, nil, { shadow = false })
	paint.Transparency = 1
	-- (Roblox lays a Top face's words with their heads to the part's left: a quarter turn stands them up for
	-- a car coming in; Studio, 2026-12-29.)
	local word = words(gui(paint, TOP, 20), "PIT", 170, WHITE, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(280, 180), nil, 0)
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Rotation = 90
	-- The canopy, held up on the side away from the road.
	for _, z in { -17, 17 } do
		put("CanopyFoot", 2.6, 1.4, 2.6, -11, 0.9, z, BASE, M.Concrete, { solid = true })
		put("CanopyPost", 1.1, 17.6, 1.1, -11, 9, z, STEEL, M.Metal, { solid = true })
		put("CanopyBeam", 21, 0.8, 0.9, -1, 17.3, z, STEEL, M.Metal)
		put("CanopyStrut", 8, 0.5, 0.5, -7.6, 14.7, z, STEEL, M.Metal, { rz = 0.72 })
	end
	put("Canopy", 25, 1.3, 44, 0, 18.6, 0, NAVY)
	put("CanopyTrim", 25.4, 0.35, 44.4, 0, 17.8, 0, GOLD)
	for _, z in { -11, 0, 11 } do
		local lamp = put("Lamp", 12, 0.25, 1.1, 0, 17.55, z, Color3.fromHex("#fff3d2"), M.Neon, { shadow = false })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromHex("#ffe6b0")
		light.Range = 24
		light.Brightness = 0.9
		light.Shadows = false
		light.Parent = lamp
	end
	pitSign(put, 19.2, 4.7, 0, 21.6, 21, 0)
	pitSign(put, 19.2, 4.7, 0, 21.6, -21, math.pi)
	pitSign(put, 35, 4.3, 12.3, 21.4, 0, math.pi / 2)
	-- The fuel rig and its hose.
	put("Rig", 2.4, 5.7, 3, -9.4, T + 2.85, 7, RED, nil, { solid = true })
	put("RigPanel", 0.15, 1.8, 2.2, -8.15, 4.4, 7, BLACK, nil, { shadow = false })
	put("RigDial", 0.2, 0.5, 1.6, -8.12, 4.8, 7, Color3.fromHex("#7fd6ff"), nil, { shadow = false })
	put("RigTop", 2.7, 0.7, 3.3, -9.4, 6.4, 7, WHITE)
	put("RigCap", 0.9, 0.9, 0.9, -9.4, 7.2, 7, STEEL, M.Metal, { shape = Enum.PartType.Cylinder, rz = UP })
	local hose = { { -8.3, 5.4, 8 }, { -7.5, 5.9, 8 }, { -6.8, 5.5, 8.1 }, { -6.3, 4.5, 8.2 }, { -5.9, 3.5, 8.4 }, { -5.2, 3, 8.6 } }
	for i = 2, #hose do
		local a, b = Vector3.new(table.unpack(hose[i - 1])), Vector3.new(table.unpack(hose[i]))
		local p = put("Hose", (b - a).Magnitude + 0.12, 0.36, 0.36, 0, 0, 0, BLACK, nil, { shape = Enum.PartType.Cylinder, shadow = false })
		p.CFrame = frame * CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	end
	put("Nozzle", 1, 0.5, 0.4, -4.9, 2.9, 8.7, STEEL, M.Metal, { rz = 0.4, shadow = false })
	-- Tyres, stacked and one leaning ready.
	for i = 0, 3 do
		tyre(put, -9.4, T + 0.5 + i * 0.98, -8, { rz = UP })
	end
	for i = 0, 2 do
		tyre(put, -9.4, T + 0.5 + i * 0.98, -11.8, { rz = UP })
	end
	tyre(put, -8.4, T + 1.6, -4.6, { solid = true })
	-- (One solid piece for both stacks: tyre by tyre they'd be steps.)
	put("Stacks", 3.2, 4, 7, -9.4, T + 2, -9.9, BLACK, nil, { solid = true, shadow = false }).Transparency = 1
	-- The toolbox.
	put("Tools", 2, 3.2, 4, -9.4, T + 1.6, 0, RED, nil, { solid = true })
	put("ToolsTop", 2.2, 0.3, 4.2, -9.4, T + 3.3, 0, BLACK)
	for i = 0, 2 do
		put("Drawer", 0.12, 0.14, 2.8, -8.36, T + 0.9 + i * 0.9, 0, STEEL, M.Metal, { shadow = false })
	end
	for _, z in { -44, -34, 34, 44 } do
		cone(put, 11, T, z)
	end
end

-- Where `s` studs along is, `right` studs off the way, looking onward.
-- (sloped: lying along the road as it climbs.)
local function frameAt(s: number, right: number, sloped: boolean?): CFrame
	local x, y, z, dx, dz, climb = C.at(s, right)
	local at = Vector3.new(x, y, z)
	return CFrame.lookAt(at, at + Vector3.new(dx, if sloped then climb else 0, dz))
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	-- (Few parts, and a car at full boost would outrun them.)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = parent
	return m
end

-- Builds them all under `parent`. Returns the boards, for show.
function CoastSites.build(parent: Instance): { any }
	local folder = Instance.new("Folder")
	folder.Name = "CoastRace"
	local boards = {}
	local B = CoastSites.BOARD

	local start = model(folder, "CoastStart")
	local sf = frameAt(C.START, CoastSites.CENTRE)
	arch(start, sf, "COAST TO COAST", "START", "#3aa0ff", "#ff7a3c")
	-- The grid: a bracket for each car, open to the line.
	for g = 1, C.FIELD do
		local s, right = C.slot(g)
		local put = putter(start, frameAt(s, right))
		put("Slot", 8.4, 0.1, 0.5, 0, 0.07, -7.6, WHITE, nil, { shadow = false })
		for _, q in { -1, 1 } do
			put("Slot", 0.5, 0.1, 5, q * 3.95, 0.07, -5, WHITE, nil, { shadow = false })
		end
	end
	table.insert(boards, board(start, frameAt(C.START + B.on, B.side) * CFrame.Angles(0, -0.3, 0)))

	local finish = model(folder, "CoastFinish")
	arch(finish, frameAt(C.finish(), CoastSites.CENTRE), "FINISH", "SUNRISE", "#ff8a1f", "#ff3d8b")
	table.insert(boards, board(finish, frameAt(C.finish() + B.on, B.side) * CFrame.Angles(0, -0.3, 0)))

	for _, pit in C.PITS do
		local m = model(folder, `CoastPit_{pit.id}`)
		pitStop(m, frameAt(pit.s, pit.side, true))
	end
	folder.Parent = parent
	return boards
end

-- Shows the week's best ({ name, ms }, best first) on the boards.
function CoastSites.show(boards: { any }, best: { { name: string, ms: number } })
	for _, b in boards do
		for i, r in b.rows do
			local row = best[i]
			r.place.Visible = row ~= nil
			r.name.Text = if row then row.name else ""
			r.time.Text = if row then C.clock(row.ms) else ""
		end
		b.empty.Visible = #best == 0
	end
end

return CoastSites
