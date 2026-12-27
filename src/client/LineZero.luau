--!strict
-- The Citywide Mystery in the world on this player's screen (rules in shared/LineZero, the cards
-- Popups/LineZero, the drawings client/LineZeroArt):
--   - Detective Quill by her case board in Velora Square, a 🔍 over her head while there's a clue
--     to solve; the photos, string and countdown on the board's cork
--   - the subway map inside each station's way in, its rubbed-out line and the thirteenth dot
--   - in the lost carriage behind Wildflower Farm: who has each seat, whose each suitcase is, the
--     stickers, and the floor hatch, shut or open
--   - LineZero.guide("carriage"): a tall green light over the carriage, once Nora's found it
-- What's written on any of it is this player's own ("LineZero", server/LineZero), so none of it is
-- built with the city or the farm: it's put there when the player comes near.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("LineZero")) :: any
local CaseBoard = require(Shared:WaitForChild("CaseBoard")) :: any
local LostCarriage = require(Shared:WaitForChild("LostCarriage")) :: any
local Looks = (require(Shared:WaitForChild("SideQuests")) :: any).LOOKS
local Ui = require(script.Parent.Ui) :: any
local Art = require(script.Parent.LineZeroArt) :: any
local Farmland = require(script.Parent.Farmland) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any

local LineZero = {}

local BOARD_DRAW = 320 -- the board's papers and Nora are there within this of the camera
local POSE = 150 -- and she moves within this
local MAP_DRAW = 70 -- a station's map
local TAGS_DRAW = 170 -- what's in the carriage
local GUIDE_DONE = 50 -- the light over the carriage goes out this near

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
		local t = Instance.new("TextLabel")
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

-- ---- The light over the carriage -------------------------------------------------------------------

local folder: Folder? = nil
local light: { part: Part, dist: TextLabel }? = nil

local function lightOff()
	if light then
		light.part:Destroy()
		light = nil
	end
end

function LineZero.guide(what: string)
	if what ~= "carriage" or light or not folder then
		return
	end
	local c = Rules.places().carriage
	local p = sheet(folder, "CarriageLight", Vector3.one, CFrame.new(c.x, c.y + 14, c.z))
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
	local gui = Instance.new("BillboardGui")
	gui.Name = "CarriageMarker"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Size = UDim2.fromOffset(110, 104)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 14, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = math.huge
	gui.Adornee = p
	gui.Parent = p
	local tile = Ui.new("Frame", { Name = "Tile", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = Ui.WHITE, Parent = gui }, {
		Ui.corner(18),
		Ui.stroke(4, Ui.LINE),
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(LINE:Lerp(Color3.new(1, 1, 1), 0.35), LINE) }),
	})
	Ui.text({ Text = "🚃", TextSize = 36, Size = UDim2.fromScale(1, 1), Parent = tile })
	local dist = Ui.text({ Name = "Distance", Text = "", TextSize = 26, TextColor3 = Ui.WHITE, Stroke = 3, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 34), Parent = gui })
	light = { part = p, dist = dist }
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
		local key = raw .. table.concat(solves, ",")
		if b.key ~= key then
			b.key = key
			local old = b.face:FindFirstChild("Face")
			local g = face(b.face, Art.BOARD.w, Art.BOARD.h, Enum.NormalId.Front, 200)
			b.tick = Art.board(g, { view = Cases.view(), now = Cases.now(), solves = solves })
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
		local ghost = if view.solved[1] then "on" elseif view.live >= 1 then "flicker" else "off"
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
		if light then
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local from = if hrp then hrp.Position else eye
			local d = (Vector3.new(P.carriage.x, from.Y, P.carriage.z) - from).Magnitude
			if d < GUIDE_DONE or view.solved[2] then
				lightOff()
			else
				light.dist.Text = `{math.floor(d / 10 + 0.5) * 10}m`
			end
		end
	end
	task.spawn(function()
		while true do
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
	end)
end

return LineZero
