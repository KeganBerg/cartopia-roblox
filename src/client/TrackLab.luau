--!strict
-- The Track Lab's builder screen and test drives (Kegan's pick, 2026-12-24: "Build it as shown").
-- The pieces and the lap are shared/TrackKit, the 3D track shared/TrackStage, the Lab building
-- shared/TrackLab, the saving and lap timing server/TrackLab.
--
-- Press E at the Lab's blueprint table: the screen goes over to your own stage far off the map,
-- seen from above, with the HUD put away:
--   - the tray down the left: a 3D picture of every piece, no words;
--   - tap a square: the picked piece goes down there, turned to join the most road; tap a piece
--     to pick it up; ROTATE turns it through every way it fits, UNDO, BIN;
--   - road ends glow green where they join and red where they're open; the chip over TEST says
--     what's left to do in a few words;
--   - the name (two word wheels, nothing typed), the look (four worlds) and the three slots at the
--     top; every change is kept a moment later;
--   - drag to look round, pinch or scroll to zoom; R / Z / Delete on a keyboard.
-- TEST puts you in your own car on the grid: the HUD comes back with a card of lap times, the
-- loop carries the car round, jumps throw it over the gap, boost pads push it on. LEAVE RACE (or
-- driving a clean lap and pressing it) brings you back to the builder.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrackKit = require(Shared:WaitForChild("TrackKit")) :: any
local TrackStage = require(Shared:WaitForChild("TrackStage")) :: any
local Lab = require(Shared:WaitForChild("TrackLab")) :: any
local TrialRoutes = require(Shared:WaitForChild("TrialRoutes")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local DayNight = require(script.Parent.DayNight) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local TownTrees = require(script.Parent.TownTrees) :: any

local TrackLab = {}

local player = Players.LocalPlayer
local T = TrackKit.TILE
local SIZE = TrackKit.GRID * T
local REF_W, REF_H = 1280, 800
local GOLD = Color3.fromHex("#ffd84a")
local SOFT = Color3.fromHex("#c9d6ee")
local GREEN = Color3.fromHex("#4cd964")
local RED = Color3.fromHex("#ff4d4d")
local PICK = Color3.fromHex("#ffd84a")

-- The camera over the stage: pitch down, how far back (zoomed), the least and most.
local PITCH = math.rad(56)
local DIST_MIN, DIST_MAX = 260, 1500

local THEME_PIC: { [string]: { icon: string, a: string, b: string } } = {
	raceway = { icon = "🏁", a = "#7cc35a", b = "#3d7d34" },
	snow = { icon = "❄️", a = "#f4f8fc", b = "#8fb3d8" },
	desert = { icon = "🌵", a = "#f0c27a", b = "#c97a42" },
	neon = { icon = "🌃", a = "#ff4fd8", b = "#2a1b54" },
}
local NOW_WHY: { [string]: string } = {
	start = "ADD A START",
	open = "JOIN THE RED ENDS",
	height = "RAMPS DON'T MEET",
	loose = "PUT EVERY ROAD ON THE LAP",
	wrongway = "A PIECE FACES BACK",
	self = "ROAD RUNS INTO ITSELF",
}
local NO_WHY: { [string]: string } = {
	store = "Your tracks didn't load. Try again in a moment",
	stage = "The Lab is full right now. Try again soon",
	busy = "Finish your race first",
	far = "Walk up to the table",
	open = "Join every road into one lap first",
	car = "Couldn't get your car out. Try again",
	driving = "Stop driving first",
	lap = "Drive a clean lap first",
	empty = "Build a track first",
	have = "You have every slot already",
}

-- ── State ──────────────────────────────────────────────────────────────────────────────────

local remote: RemoteEvent? = nil
local isOpen = false -- the builder screen is up
local asked = false -- pressed E at the table, waiting for the record
local testing = false -- driving the track
local racing = false -- racing a shared track (client/LapRun: TrackLab.raceStage)
local rec: any = nil -- the record the server sent (Server.view)
local stage = 0
local slot = 1
local pieces: { any } = {}
local nameA, nameB = 1, 1
local theme = "raceway"
local history: { string } = {}
local brush: string? = "straight" -- the tray's picked piece
local picked: number? = nil -- a piece picked up on the track
local pickedCell: { number }? = nil -- the square it was tapped on (its turns go round this)
local turnList: { any } = {}
local turnAt = 0
local dirty = false
local dirtyAt = 0
local savedAt = -math.huge
local walk: any = nil

-- Built things.
local gui: ScreenGui? = nil
local root: Frame? = nil
local scale: UIScale? = nil
local folder: Folder? = nil
local land: Model? = nil
local landKey = ""
local built: { [string]: Model } = {}
local marks: Folder? = nil
local glow: SelectionBox? = nil

local focusX, focusZ, dist = SIZE / 2, SIZE / 2, 900
local hudGui: ScreenGui? = nil
local controlsOff = false

local function origin(): Vector3
	local x, y, z = TrackKit.stage(math.max(stage, 1))
	return Vector3.new(x, y, z)
end

local function send(...: any)
	if remote then
		remote:FireServer(...)
	end
end

-- ── The stage ──────────────────────────────────────────────────────────────────────────────

local refreshUi: () -> () = function() end

local function opts(): any
	return {
		origin = origin(),
		theme = theme,
		name = string.upper(TrackKit.name(nameA, nameB)),
		building = not testing and not racing,
		trees = if TownTrees.ready() then TownTrees else nil,
		parent = folder,
	}
end

-- Draws what changed since last time: each piece's model is kept while nothing it depends on has
-- changed (TrackStage.pieceKey), so a tap rebuilds one or two pieces, not the whole track.
local function redraw()
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "TrackLabStage"
		f.Parent = workspace
		folder = f
	end
	walk = TrackKit.walk(pieces)
	local o = opts()
	local lk = `{theme}|{stage}|{o.building}`
	if lk ~= landKey then
		if land then
			land:Destroy()
		end
		land = TrackStage.land(o)
		landKey = lk
	end
	local want: { [string]: number } = {}
	for i in pieces do
		want[`{stage}|` .. TrackStage.pieceKey(i, pieces, walk, o)] = i
	end
	-- (Pieces are named by index in their model: a kept model may now be another index, which is
	-- fine; it's only ever found again by its key.)
	for key, m in built do
		if not want[key] then
			m:Destroy()
			built[key] = nil
		end
	end
	for key, i in want do
		if not built[key] then
			local m = TrackStage.piece(i, pieces, walk, o)
			if m then
				built[key] = m
			end
		end
	end
	-- The ends: green where they join, red where open.
	if marks then
		marks:Destroy()
	end
	local mf = Instance.new("Folder")
	mf.Name = "Ends"
	mf.Parent = folder
	marks = mf
	if not testing then
		local open: { [string]: boolean } = {}
		for _, e in TrackKit.openEnds(pieces) do
			open[`{e[1]},{e[2]},{e[3]}`] = true
		end
		local base = origin()
		for i, p in pieces do
			local kind = TrackKit.BY_ID[p.k]
			if not kind or kind.scenery then
				continue
			end
			local level = (walk.levels[i] or 0) * TrackKit.LEVEL
			for _, e in TrackKit.pieceEnds(p) do
				local isOpen = open[`{e[1]},{e[2]},{e[3]}`] == true
				local d = TrackKit.DIR[e[3]]
				local mx, mz = TrackKit.middle(e[1], e[2])
				local at = base + Vector3.new(mx + d[1] * (T / 2 - 3), level + 0.7, mz + d[2] * (T / 2 - 3))
				local m = Instance.new("Part")
				m.Name = if isOpen then "OpenEnd" else "JoinedEnd"
				m.Anchored = true
				m.CanCollide = false
				m.CanQuery = false
				m.CanTouch = false
				m.CastShadow = false
				m.Material = Enum.Material.Neon
				m.Color = if isOpen then RED else GREEN
				m.Transparency = if isOpen then 0 else 0.45
				-- A bar across the road's end: a low glowing wall where it's open.
				local h = if isOpen then 3 else 0.5
				m.Size = Vector3.new(TrackKit.HALF * 2 - 4, h, if isOpen then 2.4 else 1.6)
				m.CFrame = CFrame.lookAt(at, at + Vector3.new(d[1], 0, d[2])) + Vector3.new(0, h / 2 - 0.25, 0)
				m.Parent = mf
			end
		end
	end
	-- The picked piece outlined.
	if glow then
		glow.Visible = false
	end
	if picked and not testing then
		for key, m in built do
			if want[key] == picked then
				if not glow then
					local g = Instance.new("SelectionBox")
					g.Name = "TrackLabPick"
					g.LineThickness = 0.8
					g.Color3 = PICK
					g.SurfaceColor3 = PICK
					g.SurfaceTransparency = 0.85
					g.Parent = workspace
					glow = g
				end
				(glow :: SelectionBox).Adornee = m;
				(glow :: SelectionBox).Visible = true
				break
			end
		end
	end
	refreshUi()
end

local function clearStage()
	if folder then
		folder:Destroy()
		folder = nil
	end
	land, landKey, marks = nil, "", nil
	table.clear(built)
	if glow then
		glow:Destroy()
		glow = nil
	end
end

-- ── Editing ────────────────────────────────────────────────────────────────────────────────

local function encoded(): string
	return TrackKit.encode(pieces)
end

local function markDirty()
	dirty = true
	dirtyAt = os.clock()
end

local function save()
	if not dirty or #pieces == 0 then
		return
	end
	dirty = false
	savedAt = os.clock()
	send("save", slot, encoded(), nameA, nameB, theme)
end

local function remember()
	table.insert(history, encoded())
	if #history > 60 then
		table.remove(history, 1)
	end
end

local function unpick()
	picked, pickedCell = nil, nil
	turnList, turnAt = {}, 0
end

local function pickPiece(i: number, x: number, z: number)
	picked = i
	pickedCell = { x, z }
	local p = pieces[i]
	turnList = TrackKit.placements(pieces, p.k, x, z, i)
	turnAt = 0
	for n, o in turnList do
		if o.piece.x == p.x and o.piece.z == p.z and o.piece.r == p.r then
			turnAt = n
			break
		end
	end
end

-- Puts the tray's piece down on square (x, z), or picks up the piece already there.
local function tapSquare(x: number, z: number)
	if x < 0 or z < 0 or x >= TrackKit.GRID or z >= TrackKit.GRID then
		unpick()
		redraw()
		return
	end
	local occupied = TrackKit.occupancy(pieces)
	local there = occupied[x * 64 + z]
	if there then
		if picked == there then
			unpick()
		else
			pickPiece(there, x, z)
			Sfx.click()
		end
		redraw()
		return
	end
	if not brush then
		unpick()
		redraw()
		return
	end
	if #pieces >= TrackKit.MAX_PIECES then
		TrackLab.say("That's every piece a track can have")
		return
	end
	local list = TrackKit.placements(pieces, brush, x, z)
	if #list == 0 then
		Sfx.error()
		return
	end
	remember()
	-- (One start a track: putting another down moves it.)
	if brush == "start" then
		for i = #pieces, 1, -1 do
			if pieces[i].k == "start" then
				table.remove(pieces, i)
			end
		end
		list = TrackKit.placements(pieces, brush, x, z)
		if #list == 0 then
			table.remove(history)
			return
		end
	end
	table.insert(pieces, list[1].piece)
	pickPiece(#pieces, x, z)
	Sfx.step()
	markDirty()
	redraw()
end

local function rotate()
	if not picked or #turnList < 2 then
		Sfx.error()
		return
	end
	remember()
	turnAt = turnAt % #turnList + 1
	pieces[picked :: number] = turnList[turnAt].piece
	Sfx.click()
	markDirty()
	redraw()
end

local function undo()
	local last = table.remove(history)
	if not last then
		Sfx.error()
		return
	end
	pieces = TrackKit.decode(last) or pieces
	unpick()
	Sfx.click()
	markDirty()
	redraw()
end

local function bin()
	if not picked then
		Sfx.error()
		return
	end
	remember()
	table.remove(pieces, picked :: number)
	unpick()
	Sfx.click()
	markDirty()
	redraw()
end

local fitView: () -> () = function() end
local fitStep: (cam: Camera) -> boolean = function(_cam)
	return true
end
local fitting = 0

-- Loads slot i (a new slot starts from the sample oval with a random name).
local function loadSlot(i: number)
	save()
	local was = theme
	slot = i
	history = {}
	unpick()
	local s = rec and rec.slots[tostring(i)]
	if s then
		pieces = TrackKit.decode(s.p) or TrackKit.sample()
		nameA, nameB, theme = s.a, s.b, s.th
	else
		pieces = TrackKit.sample()
		nameA = math.random(1, #TrackKit.WORDS_A)
		nameB = math.random(1, #TrackKit.WORDS_B)
		theme = "raceway"
		markDirty()
		save()
	end
	fitView()
	if theme ~= was then
		TrackLab.themed()
	end
	redraw()
end

-- ── The camera and taps on the track ───────────────────────────────────────────────────────

local function camStep()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local o = origin()
	focusX = math.clamp(focusX, 0, SIZE)
	focusZ = math.clamp(focusZ, 0, SIZE)
	local at = o + Vector3.new(focusX, 0, focusZ)
	local from = at + Vector3.new(0, math.sin(PITCH) * dist, -math.cos(PITCH) * dist)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	cam.CFrame = CFrame.lookAt(from, at)
	-- (Roblox lights lamps near the camera's focus: on the stage, not back at the Lab.)
	cam.Focus = CFrame.new(at)
	if fitting > 0 then
		fitting -= 1
		if fitStep(cam) then
			fitting = 0
		end
	end
end

-- The square under a point on the screen, on the stage's ground.
local function squareAt(px: number, py: number): (number, number)
	local cam = workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(px, py)
	local o = origin()
	local t = (o.Y - ray.Origin.Y) / ray.Direction.Y
	local hit = ray.Origin + ray.Direction * t - o
	return math.floor(hit.X / T), math.floor(hit.Z / T)
end

-- Studs on the ground per pixel at the focus (for dragging).
local function studsPerPixel(): number
	local cam = workspace.CurrentCamera
	return 2 * dist * math.tan(math.rad(cam.FieldOfView / 2)) / math.max(cam.ViewportSize.Y, 1)
end

local function pan(dx: number, dy: number)
	fitting = 0 -- (the player took over the camera)
	local k = studsPerPixel()
	-- (Looking toward +z: right on the screen is -x, up is +z.)
	focusX += dx * k
	focusZ += dy * k / math.sin(PITCH)
end

-- Frames the whole track (the middle of its squares, far enough back to see them all).
-- A first guess here, then a few frames of camStep measure where the track's corners land on the
-- screen and move it into the open space between the name pill, the tray, the round buttons and
-- the TEST column (Studio play-test 2026-12-24: on a phone the top row hid under the name pill).
local fitBox: { number }? = nil
fitStep = function(cam: Camera): boolean
	local box = fitBox
	local r = root
	if not box or not r then
		return false
	end
	local pill = r:FindFirstChild("NamePill") :: GuiObject?
	local tray = r:FindFirstChild("Tray") :: GuiObject?
	local undoB = r:FindFirstChild("Undo") :: GuiObject?
	local chip = r:FindFirstChild("Chip") :: GuiObject?
	if not (pill and tray and undoB and chip) or pill.AbsoluteSize.Y < 1 or tray.AbsoluteSize.X < 1 then
		r:SetAttribute("FitWhy", `wait {pill ~= nil} {tray ~= nil} {undoB ~= nil} {chip ~= nil}`)
		return false -- (not laid out yet: try again next frame)
	end
	local vp = cam.ViewportSize
	local gap = 12
	-- (GUI positions count from under Roblox's top bar even with IgnoreGuiInset, but the camera's
	-- WorldToViewportPoint counts from the top of the screen: Studio check 2026-12-24 found the
	-- open space 58 px too high, so the top row sat under the name pill.)
	local inset = GuiService:GetGuiInset()
	local top = pill.AbsolutePosition.Y + pill.AbsoluteSize.Y + gap + inset.Y
	local bottom = undoB.AbsolutePosition.Y - gap + inset.Y
	local left = tray.AbsolutePosition.X + tray.AbsoluteSize.X + gap + inset.X
	local right = math.min(chip.AbsolutePosition.X + inset.X, vp.X) - gap
	if bottom - top < 40 or right - left < 40 then
		r:SetAttribute("FitWhy", `small {math.round(top)} {math.round(bottom)} {math.round(left)} {math.round(right)}`)
		return false
	end
	local o = origin()
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	-- (The corners at the ground and at the top of the tallest piece: a loop's hoop and the fences
	-- stand up off the ground and must clear the name pill too.)
	for _, c in { { box[1], box[3] }, { box[2], box[3] }, { box[1], box[4] }, { box[2], box[4] } } do
		for _, y in { 0, box[5] or 6 } do
			local p = cam:WorldToViewportPoint(o + Vector3.new(c[1], y, c[2]))
			x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
			y0, y1 = math.min(y0, p.Y), math.max(y1, p.Y)
		end
	end
	-- Zoom so it fits, then slide its middle onto the open space's middle.
	local need = math.max((x1 - x0) / (right - left), (y1 - y0) / (bottom - top))
	local k = studsPerPixel()
	focusX += ((right + left) / 2 - (x0 + x1) / 2) * k
	focusZ += ((top + bottom) / 2 - (y0 + y1) / 2) * k / math.sin(PITCH)
	local dx, dy = (right + left) / 2 - (x0 + x1) / 2, (top + bottom) / 2 - (y0 + y1) / 2
	dist = math.clamp(dist * math.clamp(need, 0.6, 1.6), DIST_MIN, DIST_MAX)
	-- (What the framing last saw, for a check in Studio: the open space and the track on screen.)
	r:SetAttribute("FitWhy", `fit {fitting} need {string.format("%.3f", need)} space {math.round(left)},{math.round(top)}-{math.round(right)},{math.round(bottom)} track {math.round(x0)},{math.round(y0)}-{math.round(x1)},{math.round(y1)} dist {math.round(dist)}`)
	return math.abs(need - 1) < 0.02 and math.abs(dx) < 3 and math.abs(dy) < 3
end

fitView = function()
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in pieces do
		for _, c in TrackKit.cells(p) do
			x0, x1 = math.min(x0, c[1]), math.max(x1, c[1] + 1)
			z0, z1 = math.min(z0, c[2]), math.max(z1, c[2] + 1)
		end
	end
	if x0 == math.huge then
		focusX, focusZ, dist = SIZE / 2, SIZE / 2, 900
		return
	end
	focusX, focusZ = (x0 + x1) / 2 * T, (z0 + z1) / 2 * T
	local span = math.max((x1 - x0) * T * 0.75, (z1 - z0) * T)
	dist = math.clamp(span * 1.45, DIST_MIN, DIST_MAX)
	local tall = 8
	for _, p in pieces do
		if p.k == "loop" then
			tall = 2 * TrackKit.LOOP_R + 6
		end
	end
	fitBox = { x0 * T, x1 * T, z0 * T, z1 * T, tall }
	-- (Until it settles, at most two seconds' worth of frames.)
	fitting = 120
end

local function zoom(f: number)
	fitting = 0
	dist = math.clamp(dist * f, DIST_MIN, DIST_MAX)
end

-- ── The screen ─────────────────────────────────────────────────────────────────────────────

local trayTiles: { [string]: { face: GuiObject, ring: Frame } } = {}
local status: { chip: Frame?, text: TextLabel?, test: GuiObject?, testFace: GuiButton?, name: TextLabel?, best: TextLabel?, slots: { GuiObject }, theme: TextLabel?, rotate: GuiObject?, bin: GuiObject?, plus: GuiObject? } = { slots = {} }
local popup: GuiObject? = nil
local tray: ScrollingFrame? = nil
local toastLabel: TextLabel? = nil

function TrackLab.say(text: string)
	local l = toastLabel
	if not l then
		return
	end
	local parent = l.Parent :: GuiObject
	l.Text = text
	parent.Visible = true
	Motion.pop(parent)
	local at = os.clock()
	parent:SetAttribute("At", at)
	task.delay(2.6, function()
		if parent:GetAttribute("At") == at then
			parent.Visible = false
		end
	end)
end

local function closePopup()
	if popup then
		popup:Destroy()
		popup = nil
	end
end

local function fit()
	if not (gui and root and scale) then
		return
	end
	local view = gui.AbsoluteSize
	if view.X < 2 or view.Y < 2 then
		local cam = workspace.CurrentCamera
		view = if cam then cam.ViewportSize else Vector2.new(REF_W, REF_H)
	end
	local s = math.clamp(math.min(view.X / REF_W, view.Y / REF_H), 0.66, 1.3)
	scale.Scale = s
	root.Size = UDim2.fromOffset(view.X / s, view.Y / s)
end

-- A tray tile's 3D picture of a piece.
local function picture(parent: GuiObject, kindId: string)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Picture"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.new(1, -8, 1, -8)
	vp.Position = UDim2.fromOffset(4, 4)
	vp.Ambient = Color3.fromRGB(190, 190, 190)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-0.4, -1, 0.5)
	vp.Parent = parent
	local ok, m = pcall(TrackStage.preview, kindId, theme, if TownTrees.ready() then TownTrees else nil)
	if not ok or not m then
		return
	end
	m.Parent = vp
	local size = TrackStage.previewSize(kindId)
	local pv = m.WorldPivot.Position
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(Vector3.new(pv.X + size * 0.6, size * 0.85, pv.Z - size * 0.8), pv + Vector3.new(0, -size * 0.04, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
end

local function paintTray()
	for id, t in trayTiles do
		local on = brush == id
		t.ring.Visible = on
	end
end

local function buildTray(into: Frame)
	local TILE = 100
	local sf = Instance.new("ScrollingFrame")
	sf.Name = "Tray"
	sf.BackgroundColor3 = Color3.fromHex("#14213d")
	sf.BackgroundTransparency = 0.25
	sf.BorderSizePixel = 0
	sf.Position = UDim2.fromOffset(14, 92)
	sf.Size = UDim2.new(0, TILE + 24, 1, -106)
	sf.ScrollBarThickness = 0
	sf.ScrollingDirection = Enum.ScrollingDirection.Y
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new()
	sf.Parent = into
	Ui.corner(18).Parent = sf
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 12), UDim.new(0, 12)
	pad.Parent = sf
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 10)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = sf
	for n, id in TrackKit.TRAY do
		local kind = TrackKit.BY_ID[id]
		-- (A thin gap between the road pieces and the scenery.)
		local tile = Instance.new("TextButton")
		tile.Name = `Tile_{id}`
		tile.Text = ""
		tile.AutoButtonColor = false
		tile.LayoutOrder = n
		tile.Size = UDim2.fromOffset(TILE, TILE)
		tile.BackgroundColor3 = if kind and kind.scenery then Color3.fromHex("#2c4a39") else Color3.fromHex("#24345c")
		tile.Parent = sf
		Ui.corner(14).Parent = tile
		Ui.gradient(if kind and kind.scenery then "#3c6a4f" else "#34507f", if kind and kind.scenery then "#1f3a2b" else "#1f3358").Parent = tile
		picture(tile, id)
		local ring = Instance.new("Frame")
		ring.Name = "Ring"
		ring.BackgroundTransparency = 1
		ring.Size = UDim2.fromScale(1, 1)
		ring.Visible = false
		ring.Parent = tile
		Ui.corner(14).Parent = ring
		Ui.stroke(4, PICK).Parent = ring
		Ui.onTap(tile, function()
			brush = if brush == id then nil else id
			unpick()
			Sfx.tab()
			paintTray()
			redraw()
		end)
		trayTiles[id] = { face = tile, ring = ring }
	end
	tray = sf
	paintTray()
end

-- A round icon button with one word under its icon.
local function roundButton(into: Instance, name: string, icon: string, word: string, colors: string, pos: UDim2, size: number, fn: () -> ()): (GuiObject, GuiButton)
	local shadow, face = Ui.button({ Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = pos, Size = UDim2.fromOffset(size, size), Parent = into }, colors, fn, { radius = size / 2, drop = 4 })
	Ui.emojiIcon({ Name = "Icon", Text = icon, TextSize = math.floor(size * 0.4), Position = UDim2.new(0, 0, 0, size * 0.12), Size = UDim2.new(1, 0, 0, size * 0.48), Parent = face })
	Ui.text({ Name = "Word", Text = word, TextSize = math.floor(size * 0.19), Position = UDim2.new(0, 0, 0, size * 0.6), Size = UDim2.new(1, 0, 0, size * 0.24), Stroke = 1.5, Parent = face })
	return shadow, face
end

local function namePopup()
	closePopup()
	if not root then
		return
	end
	local shade = Instance.new("TextButton")
	shade.Name = "NamePopup"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 50
	shade.Parent = root
	popup = shade
	Ui.onTap(shade, closePopup)
	local W, H = 560, 330
	local card, face = Ui.shadowed({ Name = "Card", ZIndex = 51, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = shade }, { radius = 22, stroke = 3, drop = 5, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	Motion.pop(card)
	local preview = Ui.text({ Name = "Name", ZIndex = 52, Text = string.upper(TrackKit.name(nameA, nameB)), TextSize = 40, Position = UDim2.fromOffset(20, 18), Size = UDim2.new(1, -40, 0, 52), TextColor3 = GOLD, Stroke = 2.5, Parent = face })
	local function wheel(row: number, words: { string }, get: () -> number, set: (number) -> ())
		local y = 90 + row * 84
		local label = Ui.text({ Name = `Word{row}`, ZIndex = 52, Text = string.upper(words[get()]), TextSize = 34, Position = UDim2.fromOffset(110, y), Size = UDim2.fromOffset(W - 220, 66), Stroke = 2, Parent = face })
		local function step(by: number)
			set((get() - 1 + by) % #words + 1)
			label.Text = string.upper(words[get()])
			preview.Text = string.upper(TrackKit.name(nameA, nameB))
			Sfx.tab()
		end
		Ui.button({ Name = `Back{row}`, ZIndex = 52, Position = UDim2.fromOffset(24, y + 3), Size = UDim2.fromOffset(72, 60), Parent = face }, "navy", function()
			step(-1)
		end, { radius = 16, text = "◀", textSize = 30 })
		Ui.button({ Name = `On{row}`, ZIndex = 52, Position = UDim2.fromOffset(W - 96, y + 3), Size = UDim2.fromOffset(72, 60), Parent = face }, "navy", function()
			step(1)
		end, { radius = 16, text = "▶", textSize = 30 })
	end
	wheel(0, TrackKit.WORDS_A, function()
		return nameA
	end, function(v)
		nameA = v
	end)
	wheel(1, TrackKit.WORDS_B, function()
		return nameB
	end, function(v)
		nameB = v
	end)
	Ui.buy({ Name = "Done", ZIndex = 52, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(200, 56), Parent = face }, "OK", "green", function()
		closePopup()
		markDirty()
		redraw()
	end, 26)
end

local function themePopup()
	closePopup()
	if not root then
		return
	end
	local shade = Instance.new("TextButton")
	shade.Name = "ThemePopup"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 50
	shade.Parent = root
	popup = shade
	Ui.onTap(shade, closePopup)
	local TILE, GAP = 150, 18
	local W = 4 * TILE + 5 * GAP
	local card, face = Ui.shadowed({ Name = "Card", ZIndex = 51, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, TILE + 2 * GAP), Parent = shade }, { radius = 22, stroke = 3, drop = 5, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	Motion.pop(card)
	for n, th in TrackKit.THEMES do
		local pic = THEME_PIC[th]
		local tile = Instance.new("TextButton")
		tile.Name = `Theme_{th}`
		tile.Text = ""
		tile.AutoButtonColor = false
		tile.ZIndex = 52
		tile.Position = UDim2.fromOffset(GAP + (n - 1) * (TILE + GAP), GAP)
		tile.Size = UDim2.fromOffset(TILE, TILE)
		tile.BackgroundColor3 = Ui.WHITE
		tile.Parent = face
		Ui.corner(18).Parent = tile
		Ui.gradient(pic.a, pic.b).Parent = tile
		Ui.emojiIcon({ Name = "Icon", ZIndex = 53, Text = pic.icon, TextSize = 70, Size = UDim2.fromScale(1, 1), Parent = tile })
		if th == theme then
			Ui.stroke(5, PICK).Parent = tile
		else
			Ui.stroke(2, Ui.LINE).Parent = tile
		end
		Ui.onTap(tile, function()
			closePopup()
			if theme ~= th then
				theme = th
				markDirty()
				TrackLab.themed()
				redraw()
			end
		end)
	end
end

-- The look changed: the tray's pictures and (for Neon Night) the light.
function TrackLab.themed()
	TrackLab.rebuildTray()
	if isOpen and not testing then
		DayNight.setIndoor(if theme == "neon" then TrackStage.NEON_AIR else nil)
	end
end

function TrackLab.rebuildTray()
	if tray then
		for id, t in trayTiles do
			local old = t.face:FindFirstChild("Picture")
			if old then
				old:Destroy()
			end
			picture(t.face, id)
		end
	end
end

local function buildGui()
	local pg = player:WaitForChild("PlayerGui")
	local g = Instance.new("ScreenGui")
	g.Name = "TrackLab"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 40
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Enabled = false
	g.Parent = pg
	gui = g
	Motion.bindAll(g)
	local r = Instance.new("Frame")
	r.Name = "Root"
	r.BackgroundTransparency = 1
	r.Size = UDim2.fromOffset(REF_W, REF_H)
	r.Parent = g
	root = r
	local s = Instance.new("UIScale")
	s.Parent = r
	scale = s
	fit()
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	Ui.crisp(r, s)
	local _, topInset = Ui.topbarInset()
	local top = 14 + (if topInset > 0 then topInset / s.Scale - 4 else 0)

	-- Top left: the slots. (Below Roblox's own buttons in the top bar.)
	local slotRow = Instance.new("Frame")
	slotRow.Name = "Slots"
	slotRow.BackgroundTransparency = 1
	slotRow.Position = UDim2.fromOffset(14, top)
	slotRow.Size = UDim2.fromOffset(3 * 70, 64)
	slotRow.Parent = r
	for i = 1, TrackKit.SLOTS + TrackKit.EXTRA_SLOTS do
		local shadow, face = Ui.button({ Name = `Slot{i}`, Position = UDim2.fromOffset((i - 1) * 70, 0), Size = UDim2.fromOffset(60, 60), Parent = slotRow }, "navy", function()
			if i ~= slot then
				Sfx.tab()
				loadSlot(i)
			end
		end, { radius = 14, text = tostring(i), textSize = 28, textStroke = 1.5 })
		shadow.Visible = i <= TrackKit.SLOTS
		local star = Ui.text({ Name = "Clean", Text = "★", TextSize = 18, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(18, 18), TextColor3 = GOLD, Stroke = 1.5, Visible = false, Parent = face })
		local _ = star
		status.slots[i] = shadow
	end
	-- After the three: + for three more slots (TrackLab.slotsPopup), until they're bought.
	local plusShadow = Ui.button({ Name = "SlotPlus", Position = UDim2.fromOffset(TrackKit.SLOTS * 70, 0), Size = UDim2.fromOffset(60, 60), Parent = slotRow }, "edit", function()
		Sfx.tab()
		TrackLab.slotsPopup()
	end, { radius = 14, text = "+", textSize = 34, textStroke = 1.5 })
	status.plus = plusShadow
	-- (The tray sits under the slots.)
	buildTray(r)
	local trayFrame = tray :: ScrollingFrame
	trayFrame.Position = UDim2.fromOffset(14, top + 76)
	trayFrame.Size = UDim2.new(0, 124, 1, -(top + 90))

	-- Top middle: the name (tap for the word wheels).
	local _, nameFace = Ui.button({ Name = "NamePill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top), Size = UDim2.fromOffset(440, 60), Parent = r }, "navy", namePopup, { radius = 30 })
	status.name = Ui.text({ Name = "Name", Text = "", TextSize = 30, Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -40, 1, 0), TextColor3 = GOLD, Stroke = 2, TextTruncate = Enum.TextTruncate.AtEnd, Parent = nameFace })
	-- A short note under it (a nudge, or why something didn't happen).
	local toast = Instance.new("Frame")
	toast.Name = "Note"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, top + 74)
	toast.Size = UDim2.fromOffset(520, 44)
	toast.BackgroundColor3 = Color3.fromHex("#14213d")
	toast.BackgroundTransparency = 0.15
	toast.Visible = false
	toast.Parent = r
	Ui.corner(22).Parent = toast
	toastLabel = Ui.text({ Name = "Text", Text = "", Body = true, Weight = "heavy", TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = toast })

	-- Top right: the look, then close.
	-- (The game's own close button: its X is a drawn icon; Luckiest Guy has no ✕ letter.)
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, top), Size = UDim2.fromOffset(60, 60), Parent = r }, function()
		TrackLab.close()
	end)
	local _, themeFace = Ui.button({ Name = "Theme", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -88, 0, top), Size = UDim2.fromOffset(60, 60), Parent = r }, "white", themePopup, { radius = 30 })
	status.theme = Ui.emojiIcon({ Name = "Icon", Text = THEME_PIC[theme].icon, TextSize = 30, Size = UDim2.fromScale(1, 1), Parent = themeFace })

	-- Bottom middle: ROTATE, UNDO, BIN.
	local B = 96
	status.rotate = roundButton(r, "Rotate", "🔄", "ROTATE", "garage", UDim2.new(0.5, -(B + 22), 1, -18), B, rotate)
	roundButton(r, "Undo", "↩️", "UNDO", "navy", UDim2.new(0.5, 0, 1, -18), B, undo)
	status.bin = roundButton(r, "Bin", "🗑️", "BIN", "red", UDim2.new(0.5, B + 22, 1, -18), B, bin)

	-- Bottom right: what's left to do (or the best lap), and TEST.
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.AnchorPoint = Vector2.new(1, 1)
	chip.Position = UDim2.new(1, -14, 1, -104)
	chip.Size = UDim2.fromOffset(250, 44)
	chip.BackgroundColor3 = Color3.fromHex("#14213d")
	chip.BackgroundTransparency = 0.1
	chip.Parent = r
	Ui.corner(22).Parent = chip
	status.chip = chip
	status.text = Ui.text({ Name = "Text", Text = "", Body = true, Weight = "heavy", TextSize = 17, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), TextScaled = false, Parent = chip })
	local testShadow, testFace = Ui.button({ Name = "Test", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -18), Size = UDim2.fromOffset(250, 76), Parent = r }, "green", function()
		TrackLab.test()
	end, { radius = 22, drop = 5 })
	Ui.text({ Name = "Label", Text = "TEST", TextSize = 38, Position = UDim2.fromOffset(70, 0), Size = UDim2.new(1, -86, 1, 0), Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Parent = testFace })
	Ui.emojiIcon({ Name = "Icon", Text = "🏎️", TextSize = 38, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0, 52, 1, 0), Parent = testFace })
	status.test, status.testFace = testShadow, testFace

	-- Over them: SHARE once this exact track has a clean lap (then its 5-letter code, which
	-- anyone can type in the Race menu's PLAYER TRACKS; tapping it again shares the changes).
	local shareShadow, shareFace = Ui.button({ Name = "Share", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -158), Size = UDim2.fromOffset(250, 52), Parent = r }, "edit", function()
		TrackLab.share()
	end, { radius = 18, drop = 4 })
	status.shareText = Ui.text({ Name = "Label", Text = "SHARE", TextSize = 26, Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -70, 1, 0), Stroke = 2, TextXAlignment = Enum.TextXAlignment.Left, Parent = shareFace })
	Ui.emojiIcon({ Name = "Icon", Text = "📤", TextSize = 28, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 42, 1, 0), Parent = shareFace })
	status.share = shareShadow
end

refreshUi = function()
	if not (gui and walk) then
		return
	end
	if status.name then
		status.name.Text = string.upper(TrackKit.name(nameA, nameB))
	end
	if status.theme then
		status.theme.Text = THEME_PIC[theme].icon
	end
	local count = if rec then rec.count else TrackKit.SLOTS
	-- (Six slots sit closer and a little smaller, clear of the name pill.)
	local step, size = if count > TrackKit.SLOTS then 56 else 70, if count > TrackKit.SLOTS then 50 else 60
	if status.plus then
		status.plus.Visible = rec ~= nil and count <= TrackKit.SLOTS
	end
	for i, s in status.slots do
		s.Visible = i <= count
		s.Position = UDim2.fromOffset((i - 1) * step, 0)
		s.Size = UDim2.fromOffset(size, size)
		local face = s:FindFirstChildWhichIsA("TextButton", true)
		if face then
			-- The slot you're on is gold; a slot with a clean lap shows a star.
			local grad = face:FindFirstChildOfClass("UIGradient")
			if grad then
				grad.Color = if i == slot then Ui.seq("#ffe066", "#f0a400") else Ui.seq("#34507f", "#1f3358")
			end
			local star = face:FindFirstChild("Clean") :: GuiObject?
			local sv = rec and rec.slots[tostring(i)]
			if star then
				star.Visible = sv ~= nil and sv.ok == true
			end
		end
	end
	local ok = walk.closed and walk.problem == nil
	local chipText: string
	local s = rec and rec.slots[tostring(slot)]
	if ok then
		chipText = if s and s.best and s.p == encoded() then `⏱️ BEST {TrialRoutes.format(s.best)}` else "✅ LAP READY"
	else
		chipText = "⚠️ " .. (NOW_WHY[walk.problem or "open"] or NOW_WHY.open)
	end
	if status.text then
		status.text.Text = chipText
		status.text.TextColor3 = if ok then GREEN else Color3.fromHex("#ffb3b3")
	end
	if status.share then
		-- (Only a saved track with a clean lap on exactly these pieces.)
		local clean = ok and s ~= nil and s.ok == true and s.p == encoded()
		status.share.Visible = clean
		if status.shareText then
			status.shareText.Text = if s and s.code then `CODE {s.code}` else "SHARE"
		end
	end
	if status.testFace then
		local grad = status.testFace:FindFirstChildOfClass("UIGradient")
		if grad then
			grad.Color = if ok then Ui.seq("#8ef05c", "#2fae35") else Ui.seq("#9aa7b8", "#5d6b7e")
		end
	end
	for _, b in { status.rotate, status.bin } do
		if b then
			b.Visible = picked ~= nil
		end
	end
end

-- ── Open, close, test ──────────────────────────────────────────────────────────────────────

local function hideHud(on: boolean)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia") :: ScreenGui?
	if hud then
		hudGui = hud
		hud.Enabled = not on
	elseif hudGui then
		hudGui.Enabled = not on
	end
end

local function setControls(on: boolean)
	local c = TownCamera.controls()
	if not c then
		return
	end
	if on and controlsOff then
		controlsOff = false
		if TownCamera.isWalking() then
			c:Enable()
		end
	elseif not on and not controlsOff then
		controlsOff = true
		c:Disable()
	end
end

local function showBuilder(on: boolean)
	if gui then
		gui.Enabled = on
	end
	hideHud(on)
	-- (The phone's SPRINT button steps aside too, client/GetIn: it sat over TEST.)
	Players.LocalPlayer:SetAttribute("FullScreenUi", if on then true else nil)
	setControls(not on)
	if on then
		TownCamera.setPaused(true)
		DayNight.setIndoor(if theme == "neon" then TrackStage.NEON_AIR else nil)
		RunService:BindToRenderStep("TrackLabCam", Enum.RenderPriority.Camera.Value + 3, camStep)
	else
		RunService:UnbindFromRenderStep("TrackLabCam")
		DayNight.setIndoor(nil)
		TownCamera.setPaused(false)
		TownCamera.follow()
	end
end

function TrackLab.open()
	if isOpen or testing then
		return
	end
	asked = true
	send("open")
	-- (No answer: E works again in a moment.)
	task.delay(8, function()
		asked = false
	end)
end

function TrackLab.close()
	save()
	closePopup()
	if testing then
		testing = false
		RaceLock.set("tracktest", nil)
		Players.LocalPlayer:SetAttribute("TrackTesting", nil)
		CarDrive.hooks = nil
	end
	isOpen = false
	showBuilder(false)
	clearStage()
	send("close")
end

-- ── Test drives: the loop, jumps and boost pads ────────────────────────────────────────────

local card: GuiObject? = nil
local cardLabels: { [string]: TextLabel } = {}
local lapStart: number? = nil
local riding: { t: number, speed: number, foot: { number }, back: boolean, off: number, i: number }? = nil
local thrown = false
local flight: Vector3? = nil -- a jump's throw across the ground, held till it lands
local boostedAt: { [number]: number } = {}

local function hudRoot(): Frame?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root") :: Frame?
end

local function showCard()
	if card then
		card:Destroy()
	end
	local parent = hudRoot()
	if not parent then
		return
	end
	local s = rec and rec.slots[tostring(slot)]
	local hasBest = s ~= nil and s.best ~= nil and s.p == encoded()
	local shadow, f = Ui.shadowed({ Name = "TrackTestCard", ZIndex = 40, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 136), Size = UDim2.fromOffset(340, 100), Parent = parent }, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = f
	card = shadow
	table.clear(cardLabels)
	cardLabels.name = Ui.text({ Name = "Track", Text = string.upper(TrackKit.name(nameA, nameB)), TextSize = 16, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 20), TextColor3 = SOFT, TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	cardLabels.clock = Ui.text({ Name = "Clock", Text = "CROSS THE LINE", TextSize = 30, Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -20, 0, 34), Stroke = 2, Parent = f })
	cardLabels.best = Ui.text({ Name = "Best", Text = if hasBest and s then `⏱️ BEST {TrialRoutes.format(s.best)}` else "⏱️ DRIVE A CLEAN LAP", Body = true, Weight = "heavy", TextSize = 16, Position = UDim2.fromOffset(10, 70), Size = UDim2.new(1, -20, 0, 20), TextColor3 = GOLD, Parent = f })
	Motion.pop(shadow)
	RacewayHud.layout()
end

local function dropCard()
	if card then
		card:Destroy()
		card = nil
	end
	RacewayHud.layout()
end

local function carParts(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local r = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid, r
end

local function lift(r: BasePart, humanoid: Humanoid): number
	return r.Size.Y / 2 + humanoid.HipHeight
end

-- The piece under grid studs (x, z), its index.
local function pieceAt(x: number, z: number): (any, number?)
	local occupied = TrackKit.occupancy(pieces)
	local i = occupied[math.floor(x / T) * 64 + math.floor(z / T)]
	return if i then pieces[i] else nil, i
end

local LOOP_SPEED = 62
local loopOut: number? = nil -- the loop the car just came out of

local function ride(dt: number, r: BasePart, humanoid: Humanoid): boolean
	local up = lift(r, humanoid)
	local o = origin()
	local rd = riding
	if rd then
		local f = rd.foot
		local dir = if rd.back then -1 else 1
		rd.t += dir * rd.speed / TrackKit.LOOP_R * dt
		local done = if rd.back then rd.t <= 0 else rd.t >= 2 * math.pi
		if done then
			local feet, tangent = TrackKit.loopPoint(f[1], f[2], f[3], f[4], f[5], f[6], f[7], if rd.back then 0 else 2 * math.pi)
			local fwd = Vector3.new(tangent[1], 0, tangent[3]).Unit * dir
			local at = o + Vector3.new(feet[1] + f[6] * rd.off, feet[2] + up, feet[3] + f[7] * rd.off)
			r.CFrame = CFrame.lookAt(at, at + fwd)
			r.AssemblyLinearVelocity = fwd * rd.speed
			humanoid.PlatformStand = false
			CarDrive.setSpeed(rd.speed)
			-- (It comes out on the loop's own piece, facing on and inside the way-in window:
			-- not picked up again until it has driven off this piece. Studio re-check
			-- 2026-12-24: it looped forever.)
			loopOut = rd.i
			riding = nil
			Sfx.stunt.perfect()
			return false
		end
		local feet, tangent, inward = TrackKit.loopPoint(f[1], f[2], f[3], f[4], f[5], f[6], f[7], rd.t)
		local tv = Vector3.new(tangent[1], tangent[2], tangent[3]) * dir
		local iv = Vector3.new(inward[1], inward[2], inward[3])
		local at = o + Vector3.new(feet[1] + f[6] * rd.off, feet[2], feet[3] + f[7] * rd.off) + iv * up
		r.CFrame = CFrame.lookAt(at, at + tv, iv)
		r.AssemblyLinearVelocity = tv * rd.speed
		r.AssemblyAngularVelocity = Vector3.zero
		return true
	end
	if humanoid.FloorMaterial == Enum.Material.Air then
		return false
	end
	-- Into a loop: at its foot (either end), nose the way in, fast enough.
	local feet = r.Position - Vector3.new(0, up, 0) - o
	local p, i = pieceAt(feet.X, feet.Z)
	if i ~= loopOut then
		loopOut = nil
	end
	if not (p and p.k == "loop" and i) or i == loopOut then
		return false
	end
	local level = walk and walk.levels[i] or 0
	local fx, fy, fz, hx, hz, sx, sz = TrackKit.loopFoot(p, level)
	local foot = { fx, fy, fz, hx, hz, sx, sz }
	local look = r.CFrame.LookVector
	for _, back in { false, true } do
		-- (The way in is the left lane's point, the road's middle half a shift to its right.)
		local entry = if back then TrackKit.loopPoint(fx, fy, fz, hx, hz, sx, sz, 2 * math.pi) else { fx, fy, fz }
		local into = if back then Vector3.new(-hx, 0, -hz) else Vector3.new(hx, 0, hz)
		local rel = Vector3.new(feet.X - entry[1], 0, feet.Z - entry[3])
		local along = rel:Dot(into)
		-- Across the road from the lane's point, along the loop's sideways (sx, sz).
		local across = rel:Dot(Vector3.new(sx, 0, sz))
		local mid = if back then -TrackKit.LOOP_SHIFT / 2 else TrackKit.LOOP_SHIFT / 2
		-- (A long window, so a quick frame can't step over it, and any car on the road nosing in
		-- takes the loop: a slow one is carried round at the loop's speed rather than driving
		-- through the hoop, which has no walls to stop it.)
		if along > -12 and along < 4 and math.abs(across - mid) < TrackKit.HALF and look:Dot(into) > 0.5 then
			local speed = CarDrive.speed()
			-- Round it in the line the car came in on (up to a car's width off the lane).
			riding = { t = if back then 2 * math.pi else 0, speed = math.max(speed, LOOP_SPEED), foot = foot, back = back, off = math.clamp(across, -8, 8), i = i }
			humanoid.PlatformStand = true
			Sfx.arcade.air()
			return ride(dt, r, humanoid)
		end
	end
	return false
end

local function air(_dt: number, _throttle: number, _steer: number): number
	if thrown then
		-- Off a jump: hold its speed across the ground all the way over, so it lands where it was
		-- thrown to (Studio re-check 2026-12-24: a slow car lost a fifth of it and landed short).
		local fl = flight
		local _, r = carParts()
		if fl and r then
			local v = r.AssemblyLinearVelocity
			r.AssemblyLinearVelocity = Vector3.new(fl.X, v.Y, fl.Z)
		end
		return 0
	end
	flight = nil
	thrown = true
	local humanoid, r = carParts()
	if not (humanoid and r) then
		return 0
	end
	-- Off a jump's lip: thrown to land on the far ramp.
	local feet = r.Position - Vector3.new(0, lift(r, humanoid), 0) - origin()
	local p, i = pieceAt(feet.X, feet.Z)
	if not (p and p.k == "jump" and i) then
		return 0
	end
	local kind = TrackKit.BY_ID.jump
	local segs = TrackKit.placedPath(p, kind.passes[1], false)
	local s1 = segs[1]
	local ax, az, bx, bz = s1[2], s1[3], s1[4], s1[5]
	local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local dx, dz = (bx - ax) / len, (bz - az) / len
	local along = (feet.X - ax) * dx + (feet.Z - az) * dz
	local J = TrackKit.JUMP
	if along < J.lip0 or along > J.gap then
		return 0
	end
	local v = r.AssemblyLinearVelocity
	local way = Vector3.new(dx, 0, dz)
	if Vector3.new(v.X, 0, v.Z):Dot(way) < 10 then
		return 0
	end
	local speed = math.clamp(Vector3.new(v.X, 0, v.Z).Magnitude, TrackKit.JUMP_SPEED[1], TrackKit.JUMP_SPEED[2])
	-- (From where it actually left the lip.)
	local up = TrackKit.jumpThrow(speed, workspace.Gravity, along)
	r.AssemblyLinearVelocity = way * speed + Vector3.new(0, up, 0)
	flight = way * speed
	CarDrive.setSpeed(speed)
	Sfx.arcade.air()
	return 0
end

local function ground(_dt: number, _throttle: number, _steer: number, speed: number): number
	if thrown then
		thrown = false
		flight = nil
		Sfx.arcade.land()
	end
	local humanoid, r = carParts()
	if not (humanoid and r) then
		return 0
	end
	local feet = r.Position - Vector3.new(0, lift(r, humanoid), 0) - origin()
	local p, i = pieceAt(feet.X, feet.Z)
	if p and p.k == "boost" and i then
		local now = os.clock()
		if now - (boostedAt[i] or 0) > 1.2 then
			boostedAt[i] = now
			local top = CarDrive.engine().top
			CarDrive.setSpeed(math.max(speed, top * 1.35))
			Sfx.boost()
		end
	end
	return 0
end

local hooks = {
	ride = ride,
	air = air,
	ground = ground,
	pose = function(): CFrame?
		return nil
	end,
}

-- A race on a shared track (client/LapRun, a Modes/Track race): its stage drawn, and its loops,
-- jumps and boost pads working for the car, until the handle's stop(). custom: the race spec's
-- { p, stage, th, a, b }.
function TrackLab.raceStage(custom: any): any
	if isOpen or testing then
		TrackLab.close()
	end
	local list = if type(custom) == "table" then TrackKit.decode(custom.p) else nil
	if not list then
		return nil
	end
	clearStage()
	pieces = list
	stage = custom.stage
	theme = if table.find(TrackKit.THEMES, custom.th) then custom.th else "raceway"
	nameA, nameB = custom.a or 1, custom.b or 1
	racing = true
	redraw()
	riding, thrown = nil, false
	boostedAt = {}
	CarDrive.hooks = hooks
	DayNight.setIndoor(if theme == "neon" then TrackStage.NEON_AIR else nil)
	local handle = {}
	function handle.stop()
		if not racing then
			return
		end
		racing = false
		if CarDrive.hooks == hooks then
			CarDrive.hooks = nil
		end
		riding = nil
		loopOut = nil
		local humanoid = carParts()
		if humanoid then
			humanoid.PlatformStand = false
		end
		DayNight.setIndoor(nil)
		clearStage()
	end
	return handle
end

function TrackLab.test()
	if testing then
		return
	end
	if not (walk and walk.closed and walk.problem == nil) then
		Sfx.error()
		TrackLab.say(NO_WHY.open)
		return
	end
	-- (Kept first, and a moment apart: the server takes one save at a time.)
	local wait = math.max(0, 0.5 - (os.clock() - savedAt))
	task.delay(wait, function()
		dirty = true
		save()
		task.delay(0.15, function()
			send("test", slot)
		end)
	end)
end

-- Shares the slot (it needs a clean lap on exactly these pieces): the server answers with its code.
-- Three more slots for 💎 100: the slots you'd get and the price, one button.
function TrackLab.slotsPopup()
	closePopup()
	if not root then
		return
	end
	local shade = Instance.new("TextButton")
	shade.Name = "SlotsPopup"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 50
	shade.Parent = root
	popup = shade
	Ui.onTap(shade, closePopup)
	local W, H = 420, 300
	local card, face = Ui.shadowed({ Name = "Card", ZIndex = 51, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = shade }, { radius = 22, stroke = 3, drop = 5, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	Motion.pop(card)
	Ui.text({ Name = "Title", Text = "+3 SLOTS", TextSize = 40, Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 46), Stroke = 2.5, Shadow = 3, ZIndex = 52, Parent = face })
	-- The three new slots, as they'll look in the row.
	for n = 1, TrackKit.EXTRA_SLOTS do
		local tile = Ui.new("Frame", { Name = `New{n}`, ZIndex = 52, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (n - 2) * 92, 0, 84), Size = UDim2.fromOffset(76, 76), BackgroundColor3 = Ui.WHITE, Parent = face }, { Ui.corner(16), Ui.stroke(2.5, Ui.LINE) })
		Ui.gradient("#34507f", "#1f3358").Parent = tile
		Ui.text({ Name = "N", Text = tostring(TrackKit.SLOTS + n), TextSize = 38, Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 53, Parent = tile })
	end
	Ui.button({ Name = "Buy", ZIndex = 52, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(240, 64), Parent = face }, "green", function()
		closePopup()
		send("slots")
	end, { radius = 18, text = "💎 100", textSize = 32, textStroke = 2 })
end

function TrackLab.share()
	local s = rec and rec.slots[tostring(slot)]
	if not (s and s.ok and s.p == encoded()) then
		Sfx.error()
		TrackLab.say(NO_WHY.lap)
		return
	end
	send("share", slot)
end

local function startTest()
	testing = true
	unpick()
	closePopup()
	showBuilder(false)
	redraw() -- (without the grid lines and end marks)
	lapStart = nil
	riding, thrown = nil, false
	boostedAt = {}
	CarDrive.hooks = hooks
	showCard()
	-- (The town's buttons step aside, client/Hud's exploring rule.)
	Players.LocalPlayer:SetAttribute("TrackTesting", true)
	-- (A test drive loses nothing, so LEAVE RACE goes straight back to the builder.)
	RaceLock.set("tracktest", function()
		send("stop")
	end, true)
end

local function endTest()
	if not testing then
		return
	end
	testing = false
	CarDrive.hooks = nil
	riding = nil
	loopOut = nil
	flight = nil
	local humanoid = carParts()
	if humanoid then
		humanoid.PlatformStand = false
	end
	RaceLock.set("tracktest", nil)
	Players.LocalPlayer:SetAttribute("TrackTesting", nil)
	dropCard()
	if isOpen then
		showBuilder(true)
		redraw()
	end
end

-- ── Messages from the server ───────────────────────────────────────────────────────────────

-- A toast over the town HUD (when the builder isn't up).
local function hudToast(text: string)
	if isOpen then
		TrackLab.say(text)
		return
	end
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local r = hud and hud:FindFirstChild("Root")
	local list = r and r:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(5, function()
		Motion.out(t)
	end)
end

local function onMessage(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.op == "rec" then
		rec = msg.rec
		local first = not isOpen and asked
		if not isOpen and not asked then
			-- (A late answer to a save made as the builder shut.)
			return
		end
		asked = false
		if msg.stage then
			stage = msg.stage
		end
		if first and not testing then
			isOpen = true
			if not gui then
				buildGui()
			end
			-- Start on the newest slot that has a track, else slot 1.
			local best, bestT = 1, -1
			for k, s in rec.slots do
				if (s.t or 0) > bestT then
					best, bestT = tonumber(k) or 1, s.t or 0
				end
			end
			showBuilder(true)
			loadSlot(best)
			TrackLab.rebuildTray()
		else
			refreshUi()
		end
		if testing and not msg.driving then
			-- (After STOP: back at the table, the builder up again.)
			endTest()
		end
	elseif msg.op == "no" then
		asked = false
		local why = NO_WHY[msg.why]
		if why then
			if isOpen then
				TrackLab.say(why)
			elseif msg.why ~= "far" then
				-- (Pressed E but the builder couldn't open: say why over the HUD.)
				local Hud = require(script.Parent.Hud) :: any
				if Hud.toast then
					Hud.toast(why)
				end
			end
		end
	elseif msg.op == "drive" then
		startTest()
	elseif msg.op == "line" then
		lapStart = os.clock()
	elseif msg.op == "lap" then
		lapStart = os.clock()
		Sfx.stunt.perfect()
		if cardLabels.best then
			cardLabels.best.Text = `⏱️ BEST {TrialRoutes.format(msg.best or msg.ms)}`
		end
		if cardLabels.name then
			cardLabels.name.Text = `LAP {TrialRoutes.format(msg.ms)}`
		end
	elseif msg.op == "slots" then
		Sfx.stunt.perfect()
		TrackLab.say("+3 SLOTS: 4, 5 and 6 are yours")
	elseif msg.op == "earned" then
		-- What your shared tracks earned while others raced them (server/TrackLab claim).
		local bits = {}
		if (msg.coins or 0) > 0 then
			table.insert(bits, `💰 {Ui.commas(msg.coins)}`)
		end
		if (msg.gems or 0) > 0 then
			table.insert(bits, `💎 {msg.gems}`)
		end
		if #bits > 0 then
			Sfx.stunt.perfect()
			hudToast(`🛠️ YOUR TRACKS EARNED {table.concat(bits, "  ")}`)
		end
	elseif msg.op == "wrap" and type(msg.skin) == "string" then
		-- 1,000 races on your tracks: the Blueprint wrap, its own swatch on the badge card
		-- (server/TrackLab claim), now in the garage's Paint tab.
		TrackLab.showWrap(msg.skin)
	elseif msg.op == "shared" then
		Sfx.stunt.perfect()
		TrackLab.say(`📤 CODE {msg.code}: anyone can race it now`)
	elseif msg.op == "closed" then
		isOpen = false
	end
end

-- The Blueprint wrap card (Popups/RankUp's badge card, the track theme), over the HUD.
function TrackLab.showWrap(skin: string)
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	if not hud then
		return
	end
	local RankUp = require(script.Parent.Popups.RankUp) :: any
	RankUp.show({ gui = hud }, {
		head = "WRAP UNLOCKED!",
		theme = "track",
		big = "1,000",
		ribbon = "RACES ON YOUR TRACKS",
		skin = skin,
	}, function() end)
end

-- For the preview harness (tools/emulate/tracklab-builder.luau): a server message, the camera step,
-- a tap on a square, picking a tray piece.
TrackLab._message = onMessage
TrackLab._camStep = camStep
TrackLab._tap = tapSquare
TrackLab._card = function(clock: string?)
	showCard()
	if clock and cardLabels.clock then
		cardLabels.clock.Text = clock
	end
end
function TrackLab._brush(id: string?)
	brush = id
	paintTray()
end
function TrackLab._view(x: number, z: number, d: number)
	focusX, focusZ, dist = x, z, d
end

function TrackLab.start()
	local remotes = ReplicatedStorage:WaitForChild("Cartopia")
	remote = remotes:WaitForChild("TrackLab", 60) :: RemoteEvent?
	if not remote then
		return
	end
	(remote :: RemoteEvent).OnClientEvent:Connect(onMessage)
	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt)
		if p.Name == Lab.PROMPT then
			TrackLab.open()
		end
	end)

	-- Taps, drags, pinches and the wheel over the track (not over the screen's buttons).
	local downAt: Vector2? = nil
	local moved = false
	local touches: { [InputObject]: Vector2 } = {}
	local pinchFrom = 0
	local function overUi(p: Vector2): boolean
		if not gui then
			return false
		end
		local list = (player:FindFirstChildOfClass("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(p.X, p.Y)
		for _, o in list do
			if o:IsDescendantOf(gui) and o.Visible and (o:IsA("GuiButton") or o:IsA("ScrollingFrame")) then
				return true
			end
		end
		return false
	end
	local inset = function(): Vector2
		return GuiService:GetGuiInset()
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not isOpen or testing then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if processed or popup or overUi(p) then
				return
			end
			if input.UserInputType == Enum.UserInputType.Touch then
				touches[input] = p
				local n = 0
				for _ in touches do
					n += 1
				end
				if n >= 2 then
					downAt = nil
					local a, b = nil :: Vector2?, nil :: Vector2?
					for _, v in touches do
						if not a then
							a = v
						elseif not b then
							b = v
						end
					end
					pinchFrom = if a and b then (a - b).Magnitude else 0
					return
				end
			end
			downAt = p
			moved = false
		elseif input.KeyCode == Enum.KeyCode.R then
			rotate()
		elseif input.KeyCode == Enum.KeyCode.Z then
			undo()
		elseif input.KeyCode == Enum.KeyCode.Delete or input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.X then
			bin()
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if not isOpen or testing or popup then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			zoom(if input.Position.Z > 0 then 0.88 else 1 / 0.88)
		elseif input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if input.UserInputType == Enum.UserInputType.Touch and touches[input] then
				local was = touches[input]
				touches[input] = p
				local n = 0
				for _ in touches do
					n += 1
				end
				if n >= 2 then
					local a, b = nil :: Vector2?, nil :: Vector2?
					for _, v in touches do
						if not a then
							a = v
						elseif not b then
							b = v
						end
					end
					if a and b and pinchFrom > 0 then
						local d = (a - b).Magnitude
						zoom(pinchFrom / math.max(d, 1))
						pinchFrom = d
					end
					return
				end
				if downAt then
					local delta = p - was
					if (p - (downAt :: Vector2)).Magnitude > 10 then
						moved = true
					end
					if moved then
						pan(delta.X, delta.Y)
					end
				end
				return
			end
			if downAt and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				local delta = input.Delta
				if (p - (downAt :: Vector2)).Magnitude > 8 then
					moved = true
				end
				if moved then
					pan(delta.X, delta.Y)
				end
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			touches[input] = nil
		end
		if not isOpen or testing then
			downAt = nil
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if downAt and not moved and not popup then
				-- (Input positions skip the top bar; the camera's ray wants the whole screen.)
				local p = downAt :: Vector2
				local off = inset()
				local x, z = squareAt(p.X + off.X, p.Y + off.Y)
				tapSquare(x, z)
			end
			downAt = nil
		end
	end)

	-- Twice a second: keep changes, and a test drive's clock; a drive that left the stage ends.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if testing and card and cardLabels.clock then
			cardLabels.clock.Text = if lapStart then TrialRoutes.format((os.clock() - lapStart) * 1000) else "CROSS THE LINE"
		end
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		if dirty and isOpen and not testing and os.clock() - dirtyAt > 1.2 then
			save()
		end
		if racing then
			-- Fell off a bridge or a loop in a race: back on the road where it fell.
			local humanoid, r = carParts()
			local o = origin()
			if r and humanoid and r.Position.Y < o.Y - 40 then
				local line = TrackKit.line(pieces, walk)
				local _, s = TrackKit.nearest(line, r.Position.X - o.X, nil, r.Position.Z - o.Z)
				local x, y, z, dx, dz = TrackKit.at(line, s or 0)
				local at = o + Vector3.new(x, y + lift(r, humanoid) + 1, z)
				riding = nil
				loopOut = nil
				humanoid.PlatformStand = false
				r.CFrame = CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
				r.AssemblyLinearVelocity = Vector3.zero
				CarDrive.setSpeed(0)
			end
		end
		if testing then
			local humanoid, r = carParts()
			local o = origin()
			if r and humanoid then
				local p = r.Position
				-- Off the stage altogether (warped away): the drive and the builder end.
				if not TrackKit.onStages(p.X, p.Z) then
					testing = false
					CarDrive.hooks = nil
					RaceLock.set("tracktest", nil)
					Players.LocalPlayer:SetAttribute("TrackTesting", nil)
					dropCard()
					isOpen = false
					clearStage()
					send("gone")
				elseif p.Y < o.Y - 40 then
					-- Fell off somewhere: back on the grid.
					local line = TrackKit.line(pieces, walk)
					local g = TrackKit.grid(line)[1]
					local at = o + Vector3.new(g.x, g.y + lift(r, humanoid) + 1, g.z)
					r.CFrame = CFrame.lookAt(at, at + Vector3.new(g.dx, 0, g.dz))
					r.AssemblyLinearVelocity = Vector3.zero
					CarDrive.setSpeed(0)
				end
			end
		end
	end)
	player.CharacterRemoving:Connect(function()
		if isOpen or testing then
			TrackLab.close()
		end
	end)
end

return TrackLab
