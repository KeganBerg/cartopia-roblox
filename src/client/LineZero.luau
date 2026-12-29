--!strict
-- The Citywide Mystery in the world on this player's screen (rules in shared/LineZero, the cards
-- Popups/LineZero, the drawings client/LineZeroArt):
--   - Detective Quill by her case board in Velora Square, a 🔍 over her head while there's a clue
--     to solve; the photos, string and countdown on the board's cork
--   - the subway map inside each station's way in, its rubbed-out line and the thirteenth dot
--   - in the lost carriage behind Wildflower Farm: who has each seat, whose each suitcase is, the
--     stickers, and the floor hatch, shut or open
--   - the payphones after dark: the first one ringing, then the next with its seconds counting down
--   - in the signal box by the highway: the track board, its lamps, the levers, the lights once it's on
--   - LineZero.guide("carriage" or "signal"): a tall green light over it, once Nora's found it
-- What's written on any of it is this player's own ("LineZero", server/LineZero), so none of it is
-- built with the city or the farm: it's put there when the player comes near.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("LineZero")) :: any
local CaseBoard = require(Shared:WaitForChild("CaseBoard")) :: any
local LostCarriage = require(Shared:WaitForChild("LostCarriage")) :: any
local SignalBox = require(Shared:WaitForChild("SignalBox")) :: any
local Looks = (require(Shared:WaitForChild("SideQuests")) :: any).LOOKS
local Jobs = require(Shared:WaitForChild("Jobs")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Art = require(script.Parent.LineZeroArt) :: any
local Farmland = require(script.Parent.Farmland) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local LineZero = {}

local BOARD_DRAW = 320 -- the board's papers and Nora are there within this of the camera
local POSE = 150 -- and she moves within this
local MAP_DRAW = 70 -- a station's map
local TAGS_DRAW = 170 -- what's in the carriage
local BOX_DRAW = 420 -- the signal box's lights and board (lit windows show from the highway)
local PHONE_DRAW = 700 -- the first phone, ringing
local HUSH = 14 -- how near a phone a FOR LEASE hoop has to be to step aside for it
local RING_GAP = 2.6 -- seconds between two rings
local GUIDE_DONE = 50 -- the light over the carriage (or the signal box) goes out this near

local LINE = Color3.fromHex("#37d67a")
local HALF_PI = math.pi / 2

local player = Players.LocalPlayer

type Piece = { [string]: any }

-- ---- What stands in the carriage for them ------------------------------------------------------

-- In the carriage's own frame, like shared/LostCarriage.pieces: the reserved cards, the suitcases'
-- stickers and name tags (once clue 2 is out), and the hatch.
function LineZero.carriage(view: any): { Piece }
	local out: { Piece } = {}
	local F = LostCarriage.FLOOR
	local function add(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: Piece?)
		local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c }
		for k, x in o or {} do
			p[k] = x
		end
		table.insert(out, p)
	end
	local l = view.luggage
	if l then
		-- Who has each seat, by its number.
		local C = LostCarriage.CARD
		for i, who in l.seats do
			local u, y, v, ry = LostCarriage.cardAt(i)
			local inward = if ry == 0 then -1 else 1
			add("SeatCard", "Block", u, y, v, C.w, C.h, 0.06, "#f6f1e4", {})
			add("SeatCardBand", "Block", u, y + C.h / 2 - 0.15, v + inward * 0.04, C.w, 0.3, 0.03, "#8c1c1c", { ry = ry, text = "RESERVED", font = "Oswald", tc = "#fff4da", ts = "none", pad = 0.04, px = 90 })
			add("SeatCardName", "Block", u, y - 0.15, v + inward * 0.04, C.w - 0.1, C.h - 0.36, 0.03, "#f6f1e4", { ry = ry, text = Rules.PEOPLE[who], font = "Oswald", tc = "#1b1b1b", ts = "none", pad = 0.03, px = 90 })
		end
		-- Each suitcase: its owner's tag tied to the handle, its sticker under it.
		local K = LostCarriage.CASE
		for i, c in LostCarriage.CASES do
			local ca, sa = math.cos(c.turn), math.sin(c.turn)
			local function on(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, hex: string, o: Piece?)
				local q = o or {}
				q.ry = c.turn + (q.ry or 0)
				add(n, s, c.u + a * ca + b * sa, c.y + y, c.v - a * sa + b * ca, w, h, d, hex, q)
			end
			local front = -K.d / 2
			on("CaseTagString", "Block", 0, K.h + 0.12, front - 0.05, 0.05, 0.5, 0.05, "#e9dfc6", { rx = -0.12 })
			on("CaseTagRim", "Block", 0, K.h - 0.24, front - 0.09, 1.86, 0.62, 0.05, "#7a5230", {})
			on("CaseTag", "Block", 0, K.h - 0.24, front - 0.125, 1.76, 0.52, 0.03, "#f6ead0", { text = Rules.PEOPLE[l.owners[i]], font = "Oswald", tc = "#1b1b1b", ts = "none", pad = 0.03, px = 90 })
			on("CaseSticker", "Cylinder", 0, 0.72, front - 0.06, 0.05, 1.12, 1.12, "#ffffff", { ry = HALF_PI })
			on("CaseStickerPic", "Block", 0, 0.72, front - 0.1, 0.92, 0.92, 0.02, "#ffffff", { t = 1, text = Rules.CASES[i].sticker, ts = "none", pad = 0.02, px = 90 })
		end
	end

	-- The hatch by the cab: oak boards, iron straps, a ring to lift it by, its four stickers and dials.
	local X = LostCarriage.HATCH
	if view.solved[2] then
		-- Open: the lid stood up against the cab's wall, the logbook on its cloth in the well.
		for k = -1, 1 do
			add("HatchLid", "Block", X.u + X.w / 2 + 0.24, F + 1.72, k * 1.12, 0.16, 3.3, 1.08, if k == 0 then "#8a6440" else "#7a5230", { rz = -0.07, m = "WoodPlanks" })
		end
		for _, s in { -1, 1 } do
			add("HatchStrap", "Block", X.u + X.w / 2 + 0.14, F + 1.72 + s * 1.05, 0, 0.06, 0.22, 3.3, "#3a3f42", { rz = -0.07, m = "Metal" })
		end
		-- (The well: dark boards inside an oak rim.)
		add("HatchWell", "Block", X.u, F + 0.03, 0, X.w - 0.2, 0.05, X.d - 0.2, "#17110d", { m = "WoodPlanks" })
		for _, e in { -1, 1 } do
			add("HatchRim", "Block", X.u, F + 0.1, e * (X.d / 2 - 0.08), X.w, 0.2, 0.18, "#5b3b22", { m = "Wood" })
			add("HatchRim", "Block", X.u + e * (X.w / 2 - 0.08), F + 0.1, 0, 0.18, 0.2, X.d - 0.36, "#5b3b22", { m = "Wood" })
		end
		add("HatchCloth", "Block", X.u, F + 0.08, 0, 2.3, 0.05, 1.9, "#7c2f2a", { ry = 0.16, m = "Fabric" })
		add("LogbookPages", "Block", X.u, F + 0.2, 0, 1.06, 0.16, 1.46, "#efe4c8", { ry = 0.16 })
		add("LogbookCover", "Block", X.u, F + 0.3, 0, 1.16, 0.06, 1.56, "#4a2f1c", { ry = 0.16, m = "Leather" })
		add("LogbookWords", "Block", X.u, F + 0.345, 0, 1.3, 0.5, 0.02, "#4a2f1c", { ry = HALF_PI + 0.16, rx = HALF_PI, t = 1, px = 90, text = "LINE ZERO", font = "Oswald", tc = "#e9c767", ts = "none", pad = 0.08 })
		return out
	end
	for k = -1, 1 do
		add("HatchLid", "Block", X.u, F + 0.13, k * 1.13, X.w, 0.18, 1.1, if k == 0 then "#8a6440" else "#7a5230", { m = "WoodPlanks" })
	end
	for _, s in { -1, 1 } do
		add("HatchStrap", "Block", X.u + s * 1.35, F + 0.24, 0, 0.3, 0.06, X.d, "#3a3f42", { m = "Metal" })
		for _, t in { -1.4, 0, 1.4 } do
			add("HatchBolt", "Cylinder", X.u + s * 1.35, F + 0.29, t, 0.07, 0.16, 0.16, "#8d9498", { rz = HALF_PI, m = "Metal" })
		end
	end
	-- (Its ring, folded flat toward the cab.)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		add("HatchRing", "Block", X.u + 0.86 + math.cos(a) * 0.3, F + 0.27, math.sin(a) * 0.3, 0.09, 0.09, 0.22, "#c9a227", { ry = -a, m = "Metal" })
	end
	if l then
		-- Left to right as you stand in the carriage facing the cab: a sticker, its dial under it.
		for i, mark in l.marks do
			local v = (i - 2.5) * 0.82
			add("HatchSticker", "Cylinder", X.u + 0.1, F + 0.24, v, 0.05, 0.72, 0.72, "#ffffff", { rz = HALF_PI })
			add("HatchStickerPic", "Block", X.u + 0.1, F + 0.28, v, 0.6, 0.6, 0.02, "#ffffff", { ry = HALF_PI, rx = HALF_PI, t = 1, text = Rules.CASES[mark].sticker, ts = "none", pad = 0.02, px = 90 })
			add("HatchDial", "Block", X.u - 0.62, F + 0.26, v, 0.5, 0.12, 0.56, "#c9a227", { m = "Metal" })
			add("HatchDialNumber", "Block", X.u - 0.62, F + 0.325, v, 0.44, 0.4, 0.02, "#f2dc86", { ry = HALF_PI, rx = HALF_PI, text = "1", font = "Oswald", tc = "#2a1d08", ts = "none", pad = 0.04, px = 90 })
		end
	end
	return out
end

-- ---- What stands in the signal box for them ---------------------------------------------------

-- In the box's own frame: a lamp over the track board for each board done, and once the power's
-- back, light in the windows, over the door and on the signal.
function LineZero.signal(view: any): { Piece }
	local out: { Piece } = {}
	local F, B = SignalBox.FLOOR, SignalBox.BOARD
	local function add(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: Piece?)
		local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c }
		for k, x in o or {} do
			p[k] = x
		end
		table.insert(out, p)
	end
	local done, on = view.boards or 0, view.solved[4] == true
	for i = 1, #Rules.BOARDS do
		-- (Left to right as you face the board: from +u.)
		local u, y = B.u - (i - 2) * 1.3, B.y + B.h / 2 + 0.68
		local lit = on or i <= done
		add("BoardLampRim", "Cylinder", u, y, B.v + 0.1, 0.2, 0.66, 0.66, "#c9a227", { ry = HALF_PI, m = "Metal" })
		add("BoardLamp", "Ball", u, y, B.v, 0.5, 0.5, 0.5, if lit then "#5dff9a" else "#3a4440", { m = if lit then "Neon" else "Glass" })
	end
	if on then
		local mid = F + (SignalBox.SILL + SignalBox.HEAD) / 2
		for _, u in SignalBox.WINDOWS do
			add("WindowGlow", "Block", u, mid, -SignalBox.W / 2 + 0.1, SignalBox.PANE - 0.4, SignalBox.HEAD - SignalBox.SILL - 0.4, 0.04, "#ffd98a", { m = "Neon", t = 0.72 })
		end
		add("Bulb", "Ball", 0, F + SignalBox.HEAD + 0.75, 0, 0.6, 0.6, 0.6, "#fff0c4", { m = "Neon", light = { range = 26, brightness = 1.3, colour = "#ffd9a0" } })
		add("BulbCord", "Cylinder", 0, F + SignalBox.HEAD + 1.25, 0, 0.6, 0.06, 0.06, "#1d1f21", { rz = HALF_PI })
		add("DoorBulb", "Ball", SignalBox.L / 2 + 1.2, F + SignalBox.HEAD + 0.35, SignalBox.DOOR_LAMP, 0.5, 0.5, 0.5, "#fff0c4", { m = "Neon", light = { range = 18, brightness = 1.1, colour = "#ffd9a0" } })
		local S = SignalBox.LENS
		add("SignalGreen", "Cylinder", S.u, S.y, S.v - 0.08, 0.1, 1, 1, "#4dff8c", { ry = HALF_PI, m = "Neon", light = { range = 16, brightness = 1, colour = "#4dff8c" } })
	end
	return out
end

-- ---- Parts, prompts, signs -----------------------------------------------------------------------

local function sheet(parent: Instance, name: string, size: Vector3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Transparency = 1
	p.Size = size
	p.CFrame = at
	p.Parent = parent
	return p
end

local function face(part: BasePart, w: number, h: number, side: Enum.NormalId, reach: number): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "Face"
	g.Face = side
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(w, h)
	-- (A SurfaceGui made in a script otherwise draws by ZIndex alone, a picture's card over the picture.)
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.LightInfluence = 0.35
	g.MaxDistance = reach
	g.ClipsDescendants = true
	g.Parent = part
	return g
end

local function prompt(parent: Instance, action: string, object: string, reach: number, second: boolean?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	-- (A station's map is beside its ride, which has E.)
	p.KeyboardKeyCode = if second then Enum.KeyCode.F else Enum.KeyCode.E
	p.GamepadKeyCode = if second then Enum.KeyCode.ButtonY else Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = reach
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function at(s: any): CFrame
	return CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
end

-- Her name, and the 🔍 over it while there's a clue to solve.
local function signs(m: Model, head: BasePart): BillboardGui
	local function board(name: string, w: number, h: number, up: number, reach: number, text: string, font: Font, outline: number): BillboardGui
		local g = Instance.new("BillboardGui")
		g.Name = name
		g.Size = UDim2.fromScale(w, h)
		g.StudsOffsetWorldSpace = Vector3.new(0, up, 0)
		g.LightInfluence = 0
		g.MaxDistance = reach
		g.Adornee = head
		local t = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.FontFace = font
		t.TextScaled = true
		t.Text = text
		t.TextColor3 = Color3.new(1, 1, 1)
		if outline > 0 then
			local s = Instance.new("UIStroke")
			s.Thickness = outline
			s.Parent = t
		end
		t.Parent = g
		g.Parent = m
		return g
	end
	board("Name", 10, 1.2, 2, 90, Rules.CAST.nora.name, Ui.HEAVY, 2)
	return board("Sign", 3.4, 3.4, 4.6, BOARD_DRAW, "🔍", Ui.TITLE, 0)
end

-- ---- Lights to follow ------------------------------------------------------------------------------

local folder: Folder? = nil

-- A tall green light over a place, a tile with its picture and a line of words under it.
type Light = { part: Part, tile: Frame, words: TextLabel }
local function lightOn(name: string, x: number, y: number, z: number, icon: string, beamed: boolean, reach: number): Light
	local p = sheet(folder :: Folder, name, Vector3.one, CFrame.new(x, y, z))
	if beamed then
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent = p
		a1.Position = Vector3.new(0, 260, 0)
		a1.Parent = p
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = 7, 3
		beam.FaceCamera = true
		beam.LightEmission, beam.LightInfluence = 0.6, 0
		beam.Segments = 1
		beam.Color = ColorSequence.new(LINE)
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.75), NumberSequenceKeypoint.new(1, 1) })
		beam.Parent = p
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Marker"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Size = UDim2.fromOffset(130, 112)
	gui.StudsOffsetWorldSpace = Vector3.new(0, if beamed then 14 else 5, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = reach
	gui.Adornee = p
	gui.Parent = p
	local tile = Ui.new("Frame", { Name = "Tile", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 38), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = Ui.WHITE, Parent = gui }, {
		Ui.corner(18),
		Ui.stroke(4, Ui.LINE),
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(LINE:Lerp(Color3.new(1, 1, 1), 0.35), LINE) }),
	})
	Ui.text({ Text = icon, TextSize = 36, Size = UDim2.fromScale(1, 1), Parent = tile })
	local words = Ui.text({ Name = "Distance", Text = "", TextSize = 26, TextColor3 = Ui.WHITE, Stroke = 3, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 34), Parent = gui })
	return { part = p, tile = tile, words = words }
end

-- The lights Nora's hints put up: over the carriage, over the signal box.
local GUIDES = {
	carriage = { k = 2, icon = "🚃" },
	signal = { k = 4, icon = "🚦" },
}
local lights: { [string]: Light } = {}

function LineZero.guide(what: string)
	local g = GUIDES[what]
	if not g or lights[what] or not folder then
		return
	end
	local s = Rules.places()[what]
	lights[what] = lightOn("GuideLight", s.x, s.y + 14, s.z, g.icon, true, math.huge)
end

-- The phone's bell: two soft notes, trilled.
local function ring(from: BasePart)
	for k = 0, 5 do
		task.delay(k * 0.075 + (if k > 2 then 0.22 else 0), function()
			if from.Parent then
				pcall(function()
					Sfx.play("arcade-ding", { speed = if k % 2 == 0 then 1.05 else 1.25, volume = 0.3, length = 0.4, at = from })
				end)
			end
		end)
	end
end

-- ---- All of it, as the player comes and goes -------------------------------------------------------

function LineZero.start()
	local Cases = require(script.Parent.Popups.LineZero) :: any
	local root = Instance.new("Folder")
	root.Name = "LineZero"
	root.Parent = workspace
	folder = root
	local P = Rules.places()

	-- The board in the square and Nora beside it.
	local board: { folder: Folder, face: Part, folk: any, sign: BillboardGui, key: string?, tick: ((now: number) -> ())? }? = nil
	local function boardOn()
		local f = Instance.new("Folder")
		f.Name = "CaseBoard"
		f.Parent = root
		local size = CaseBoard.FACE
		local cork = sheet(f, "Cork", Vector3.new(size.w, size.h, 0.04), at(P.board) * CFrame.new(0, size.y, size.b - 0.02))
		local see = prompt(sheet(f, "BoardPrompt", Vector3.one, at(P.board) * CFrame.new(0, 1.2, -3)), "Look", "Case Board", Rules.BOARD_REACH)
		-- (Down off the clues' captions, which a phone's bigger button reached from a few steps back.)
		see.UIOffset = Vector2.new(0, -40)
		see.Triggered:Connect(function()
			Cases.board()
		end)
		local look = Looks.noraquill
		-- (Townsfolk face +z, the board -z.)
		local folk = QuestFolk.build("case:nora", look, at(P.nora) * CFrame.Angles(0, math.pi, 0), f)
		QuestFolk.setHold(folk, look.hold)
		local sign = signs(folk.model, folk.head)
		prompt(sheet(f, "NoraPrompt", Vector3.one, at(P.nora) * CFrame.new(0, 4, -1)), "Talk", Rules.CAST.nora.name, Rules.BOARD_REACH).Triggered:Connect(function()
			Cases.board()
		end)
		board = { folder = f, face = cork, folk = folk, sign = sign, key = nil, tick = nil }
	end

	local function boardDraw(b: any, raw: string)
		local solves = {}
		for k = 1, #Rules.CLUES do
			solves[k] = Cases.solves(k)
		end
		local power = Cases.power()
		local key = raw .. table.concat(solves, ",") .. (if power then `{power.n},{power.target}` else "")
		if b.key ~= key then
			b.key = key
			local old = b.face:FindFirstChild("Face")
			local g = face(b.face, Art.BOARD.w, Art.BOARD.h, Enum.NormalId.Front, 200)
			b.tick = Art.board(g, { view = Cases.view(), now = Cases.now(), solves = solves, power = power })
			if old then
				old:Destroy()
			end
			b.sign.Enabled = Rules.current(Cases.view()) ~= nil
		end
		if b.tick then
			b.tick(Cases.now())
		end
	end

	-- The stations' maps.
	type Map = { part: Part, key: string, ticks: { (t: number) -> () }, read: ProximityPrompt }
	local maps: { [number]: Map } = {}
	local function mapOn(i: number, view: any)
		local ghost = if view.solved[1] or Rules.opened(Cases.now()) then "on" elseif view.live >= 1 then "flicker" else "off"
		local m = maps[i]
		if m and m.key == ghost then
			return
		end
		if m then
			m.part:Destroy()
		end
		-- (Just proud of the board on the glass, drawn on both its sides.)
		local part = sheet(root, "StationMap", Vector3.new(4.4, 3.4, 0.26), at(P.maps[i]))
		local ticks = {}
		for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
			table.insert(ticks, Art.map(face(part, Art.MAP.w, Art.MAP.h, side, MAP_DRAW), { here = i, ghost = ghost }))
		end
		local read = prompt(sheet(part, "MapPrompt", Vector3.one, at(P.maps[i]) * CFrame.new(0, -1.5, -1.5)), "Look closer", "Subway Map", Rules.MAP_REACH, true)
		-- (Lifted clear of the ride's prompt beside it, which on a phone reached into it.)
		-- (A prompt's offset counts upward.)
		read.UIOffset = Vector2.new(0, 60)
		read.Enabled = ghost == "flicker"
		read.Triggered:Connect(function()
			Cases.map(i)
		end)
		maps[i] = { part = part, key = ghost, ticks = ticks, read = read }
	end

	-- The carriage's cards, tags and hatch, once the carriage itself is up.
	local tags: { folder: Folder, key: string }? = nil
	local function tagsOff()
		if tags then
			tags.folder:Destroy()
			tags = nil
		end
	end
	local function tagsOn(view: any, frame: CFrame)
		local key = `{view.luggage ~= nil}:{view.solved[2] == true}`
		if tags and tags.key == key then
			return
		end
		tagsOff()
		local f = Instance.new("Folder")
		f.Name = "Carriage"
		f.Parent = root
		for _, p in LineZero.carriage(view) do
			local part = Farmland.makePart(p, frame) :: BasePart
			part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
			part.Parent = f
		end
		local solved = view.solved[2] == true
		local h = LostCarriage.HATCH
		local spot = sheet(f, "HatchPrompt", Vector3.one, frame * CFrame.new(h.u, LostCarriage.FLOOR + 1.5, h.v))
		prompt(spot, if solved then "Read" elseif view.luggage then "Open" else "Try", if solved then "Driver's Logbook" else "Floor Hatch", Rules.HATCH_REACH).Triggered:Connect(function()
			local v = Cases.view()
			if v.solved[2] then
				Cases.evidence(2)
			elseif v.luggage then
				Cases.hatch()
			else
				Cases.say("🔒 Locked tight. Someone wanted this kept shut.")
			end
		end)
		tags = { folder = f, key = key }
	end

	-- The signal box: the track board, its lamps, the levers' prompt, the lights once it's solved.
	local box: { folder: Folder, key: string }? = nil
	local function boxOff()
		if box then
			box.folder:Destroy()
			box = nil
		end
	end
	local function boxOn(view: any, frame: CFrame)
		local solved = view.solved[4] == true
		local key = `{view.live >= 4}:{view.boards or 0}:{solved}`
		if box and box.key == key then
			return
		end
		boxOff()
		local f = Instance.new("Folder")
		f.Name = "SignalBox"
		f.Parent = root
		for _, p in LineZero.signal(view) do
			local part = Farmland.makePart(p, frame) :: BasePart
			part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
			part.Parent = f
		end
		local B = SignalBox.BOARD
		local g = face(sheet(f, "TrackBoard", Vector3.new(B.w, B.h, 0.04), frame * CFrame.new(B.u, B.y, B.v - 0.05)), 1060, 330, Enum.NormalId.Front, 90)
		if solved then
			Art.power(g, 1060, 330)
			g.LightInfluence = 0
		elseif view.track then
			Art.track(g, 1060, 330, view.track)
		end
		local L = SignalBox.LEVERS
		local spot = sheet(f, "LeversPrompt", Vector3.one, frame * CFrame.new(L.u, SignalBox.FLOOR + 3.4, L.v - 0.8))
		prompt(spot, if solved then "Look" elseif view.track then "Pull" else "Try", if solved then "Brass Key" else "Signal Levers", Rules.LEVER_REACH).Triggered:Connect(function()
			local v = Cases.view()
			if v.solved[4] then
				Cases.evidence(4)
			elseif v.track then
				Cases.track()
			else
				Cases.say("⚡ Dead. The levers won't budge without power.")
			end
		end)
		box = { folder = f, key = key }
	end

	-- The payphones. While clue 3's open to them: the first one ringing after dark, then the next one
	-- with its seconds counting down, then the last one waiting for the tune.
	local phone: { key: string, light: Light, prompt: ProximityPrompt, ringing: boolean, spot: any }? = nil
	local rang = 0
	-- The second phone shares its bit of sidewalk with a cafe's FOR LEASE hoop, whose E would answer
	-- before the phone's: while a phone here's waiting for them, the hoop's sign and prompt step aside.
	local hushed: { Instance } = {}
	local hidden: { BasePart } = {}
	local function unhush()
		for _, d in hushed do
			(d :: any).Enabled = true
		end
		table.clear(hushed)
		for _, p in hidden do
			p.LocalTransparencyModifier = 0
		end
		table.clear(hidden)
	end
	local function hush(spot: any)
		local shops = workspace:FindFirstChild("Businesses")
		if not shops then
			return
		end
		for _, m in shops:GetChildren() do
			local close = false
			for _, name in { "PromptAnchor", "SignAnchor" } do
				local a = m:FindFirstChild(name)
				if a and a:IsA("BasePart") and (Vector3.new(spot.x, a.Position.Y, spot.z) - a.Position).Magnitude < HUSH then
					close = true
					for _, d in a:GetChildren() do
						if (d:IsA("ProximityPrompt") or d:IsA("BillboardGui")) and d.Enabled then
							d.Enabled = false
							table.insert(hushed, d)
						end
					end
				end
			end
			if close then
				-- (And its mat and sandwich board, in the phone's way.)
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and (p.Name == "DoorMat" or string.sub(p.Name, 1, 5) == "Board") and p.LocalTransparencyModifier == 0 then
						p.LocalTransparencyModifier = 1
						table.insert(hidden, p)
					end
				end
			end
		end
	end
	local function phoneOff()
		unhush()
		if phone then
			phone.light.part:Destroy()
			phone = nil
		end
	end
	local function phoneLook(view: any, eye: Vector3)
		local run = Cases.run
		if run and os.clock() > run.till + 1 then
			-- (Too late for that one.)
			Cases.run = nil
			run = nil
			Cases.say("📞 It stopped ringing. Back to the first phone!")
			Cases.wayToPhone(1)
		end
		local n, kind = 0, ""
		if view.live >= 3 and not view.solved[3] then
			if view.tune then
				n, kind = #P.phones, "tune"
			elseif run then
				n, kind = run.n + 1, "run"
			else
				n, kind = 1, if Cases.night() then "first" else "day"
			end
		end
		local s = P.phones[n]
		if not s or (kind ~= "run" and (Vector3.new(s.x, s.y, s.z) - eye).Magnitude > PHONE_DRAW) then
			phoneOff()
			return
		end
		local key = kind .. n
		if not phone or phone.key ~= key then
			phoneOff()
			local l = lightOn("PhoneLight", s.x, s.y + 6, s.z, if kind == "tune" then "🎵" else "📞", kind == "run", if kind == "run" then math.huge else PHONE_DRAW)
			;(l.part:FindFirstChild("Marker") :: BillboardGui).Enabled = kind ~= "day"
			if kind ~= "day" then
				-- (A warm light in its hood.)
				local glow = Instance.new("PointLight")
				glow.Color = Color3.fromHex("#ffd36b")
				glow.Range, glow.Brightness = 22, 1.6
				glow.Shadows = false
				glow.Parent = sheet(l.part :: any, "PhoneGlow", Vector3.one, at(s) * CFrame.new(0, 4.6, -1.4))
			end
			local ask = prompt(sheet(l.part :: any, "PhonePrompt", Vector3.one, at(s) * CFrame.new(0, 3, -1)), if kind == "tune" then "Play the tune" elseif kind == "day" then "Listen" else "Answer", "Payphone", Rules.PHONE_REACH)
			ask.Triggered:Connect(function()
				if kind == "tune" then
					Cases.phone()
				elseif kind == "day" then
					Cases.say("🌙 Silent. It only rings after dark.")
				else
					Cases.answer(n)
				end
			end)
			phone = { key = key, light = l, prompt = ask, ringing = kind == "run" or kind == "first", spot = s }
		end
		local now = phone :: any
		if kind ~= "day" then
			hush(s)
		end
		if kind == "run" and run then
			now.light.words.Text = `{math.max(0, math.ceil(run.till - os.clock()))}s`
		end
	end

	-- The moment Station 13 opens, for whoever's in the game: its lights dip three times across Velora,
	-- a train rolls by far below and its horn calls, low and soft.
	local was = Rules.opened(Cases.now())
	local function opening()
		local open = Rules.opened(Cases.now())
		if open == was then
			return
		end
		was = open
		if not open then
			return -- (a test moving the calendar back)
		end
		task.spawn(function()
			local play = (require(script.Parent.SandKit) :: any).play
			play("rescue-rumble", 0.7, 0.35)
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local at = if hrp then hrp.Position else Vector3.new(0, 0, 1e5)
			if Jobs.cityAt(at.X, at.Z) == "meridian" and not Motion.reduced() then
				local dim = Instance.new("ColorCorrectionEffect")
				dim.Name = "LineZeroFlicker"
				dim.Parent = game:GetService("Lighting")
				for _, q in { { -0.16, 0.25 }, { 0, 0.45 }, { -0.24, 0.25 }, { -0.04, 0.5 }, { -0.3, 0.35 }, { 0, 1.4 } } do
					TweenService:Create(dim, TweenInfo.new(q[2], Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Brightness = q[1] }):Play()
					task.wait(q[2])
				end
				dim:Destroy()
			else
				task.wait(2.4)
			end
			play("horn", 0.42, 0.22)
			task.wait(1.1)
			play("horn", 0.36, 0.26)
		end)
	end

	-- A look round four times a second: what's near enough to be there.
	local function look()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		local function far(s: any): number
			return (Vector3.new(s.x, s.y, s.z) - eye).Magnitude
		end
		local raw = player:GetAttribute("LineZero")
		local view = Cases.view()
		local bd = far(P.board)
		if bd < BOARD_DRAW and not board then
			boardOn()
		elseif bd > BOARD_DRAW + 40 and board then
			board.folder:Destroy()
			board = nil
		end
		if board then
			boardDraw(board, if type(raw) == "string" then raw else "")
		end
		for i, s in P.maps do
			local d = far(s)
			if d < MAP_DRAW then
				mapOn(i, view)
			elseif d > MAP_DRAW + 20 and maps[i] then
				maps[i].part:Destroy()
				maps[i] = nil
			end
		end
		local cd = far(P.carriage)
		local live = Farmland.live.lostcarriage
		if cd < TAGS_DRAW and live and live.near and live.near.Parent then
			tagsOn(view, live.frame)
		elseif tags then
			tagsOff()
		end
		local bx = far(P.signal)
		local boxLive = Farmland.live.signalbox
		if bx < BOX_DRAW and boxLive and boxLive.near and boxLive.near.Parent then
			boxOn(view, boxLive.frame)
		elseif box then
			boxOff()
		end
		phoneLook(view, eye)
		for what, light in lights do
			local spot = P[what]
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local from = if hrp then hrp.Position else eye
			local d = (Vector3.new(spot.x, from.Y, spot.z) - from).Magnitude
			if d < GUIDE_DONE or view.solved[GUIDES[what].k] then
				light.part:Destroy()
				lights[what] = nil
			else
				light.words.Text = `{math.floor(d / 10 + 0.5) * 10}m`
			end
		end
	end
	task.spawn(function()
		while true do
			pcall(opening)
			local ok, err = pcall(look)
			if not ok then
				warn("Line Zero:", err)
			end
			task.wait(0.25)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock()
		if board and (cam.CFrame.Position - board.face.Position).Magnitude < POSE then
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			QuestFolk.update(board.folk, t, if hrp then hrp.Position else nil)
		end
		for _, m in maps do
			for _, tick in m.ticks do
				tick(t)
			end
		end
		if phone and phone.ringing then
			-- Two short rings, then quiet: its tile shakes with them, the bell from the phone itself.
			local beat = t % RING_GAP
			phone.light.tile.Rotation = if beat < 0.9 then math.sin(t * 42) * 9 * (1 - beat / 0.9) else 0
			local k = math.floor(t / RING_GAP)
			if k ~= rang then
				rang = k
				ring(phone.light.part)
			end
		end
	end)
end

return LineZero
