--!strict
-- Grimsworth Manor on the player's screen (shared/Mansion has the grounds and the house's outside,
-- shared/MansionRooms the rooms and where everything is, shared/MansionPuzzles the rules;
-- server/Mansion checks every answer). Draws it all near (the outline from far off, the grounds and
-- the house within reach, the rooms once inside the fence, the cellar and the garage once down
-- there), shows each puzzle as the player's progress stands (doors, candles, books, the ghosts at
-- table, the seeds, the blooms, the hatch, the cabinet, the car under its sheet), and runs what
-- moves: Old Mortimer with his lantern, the snapping plants, the cook's ghost in the dark cellar
-- maze, the attic's rotten boards, the music box, the flickering nursery, the turntable. The
-- prompts ask the server (the "Mansion" remote) and open the puzzle cards (Popups/Mansion).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Mansion = require(Shared:WaitForChild("Mansion")) :: any
local Rooms = require(Shared:WaitForChild("MansionRooms")) :: any
local P = require(Shared:WaitForChild("MansionPuzzles")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Detail = require(script.Parent.Detail) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any

local ClientMansion = {}

local BUDGET = 200 -- parts built a frame
local DROP = 160 -- studs past a reach before what it built is cleared again
local CAUGHT = 4.5 -- studs from the cook's ghost that she catches you
local COOK_SPEED = 7 -- studs a second (you walk 16: she can be outrun, not outwaited)

local player = Players.LocalPlayer
local PL = Mansion.PLAN
local WINTER = Catalog.SEASON == "winter"

-- The house's rooms: candlelit, dim and warm, the old wallpaper's colours kept.
local HOUSE_LIGHT = {
	ambient = Color3.fromHex("#6a5a4c"),
	brightness = 0,
	exposure = -0.1,
	bloom = 0.3,
	threshold = 1.5,
	saturation = 0,
	contrast = 0.08,
	fog = Color3.fromHex("#1a1410"),
	fogStart = 80,
	fogEnd = 260,
}
-- The greenhouse: moonlight through the glass, cool and green.
local GLASS_LIGHT = {
	ambient = Color3.fromHex("#5a6a62"),
	brightness = 0.6,
	exposure = -0.05,
	bloom = 0.3,
	threshold = 1.5,
	saturation = 0.05,
	contrast = 0.08,
	fog = Color3.fromHex("#18221e"),
	fogStart = 80,
	fogEnd = 300,
}
-- The cellar: near black. Your lantern and the cook's do the lighting.
local CELLAR_LIGHT = {
	ambient = Color3.fromHex("#262028"),
	brightness = 0,
	exposure = -0.05,
	bloom = 0.4,
	threshold = 1.3,
	saturation = -0.1,
	contrast = 0.1,
	fog = Color3.fromHex("#0a080c"),
	fogStart = 30,
	fogEnd = 120,
}
-- The attic and the tower: dark under the slates, lanterns between.
local ATTIC_LIGHT = {
	ambient = Color3.fromHex("#4e4236"),
	brightness = 0,
	exposure = -0.05,
	bloom = 0.35,
	threshold = 1.4,
	saturation = -0.05,
	contrast = 0.1,
	fog = Color3.fromHex("#0e0a08"),
	fogStart = 40,
	fogEnd = 160,
}
local SEANCE_LIGHT = {
	ambient = Color3.fromHex("#4a3a5a"),
	brightness = 0,
	exposure = -0.1,
	bloom = 0.4,
	threshold = 1.4,
	saturation = 0.05,
	contrast = 0.1,
	fog = Color3.fromHex("#120c1a"),
	fogStart = 40,
	fogEnd = 160,
}
-- The garage: show lights on the car, brick and iron round it.
local GARAGE_LIGHT = {
	ambient = Color3.fromHex("#6a625c"),
	brightness = 0,
	exposure = 0,
	bloom = 0.3,
	threshold = 1.5,
	saturation = 0.05,
	contrast = 0.06,
	fog = Color3.fromHex("#16120e"),
	fogStart = 120,
	fogEnd = 360,
}
local LIGHTS = {
	GREENHOUSE = GLASS_LIGHT,
	CELLAR = CELLAR_LIGHT,
	ATTIC = ATTIC_LIGHT,
	SEANCE = SEANCE_LIGHT,
	GARAGE = GARAGE_LIGHT,
}
-- Each room's arrival banner (once a visit).
local BANNERS = {
	FOYER = { "The Foyer", "Grimsworth Manor", "🕰️" },
	LIBRARY = { "The Library", "Grimsworth Manor", "📚" },
	PASSAGE = { "Servants' Passage", "Grimsworth Manor", "🕯️" },
	DINING = { "The Dining Hall", "Grimsworth Manor", "🍷" },
	GREENHOUSE = { "The Greenhouse", "Grimsworth Manor", "🌿" },
	KITCHEN = { "The Kitchen", "Grimsworth Manor", "🍳" },
	CELLAR = { "The Wine Cellar", "Under Grimsworth Manor", "🍾" },
	MUSIC = { "The Music Room", "Grimsworth Manor", "🎹" },
	NURSERY = { "The Nursery", "Grimsworth Manor", "🧸" },
	ATTIC = { "The Attic", "Grimsworth Manor", "🕸️" },
	SEANCE = { "The Seance Room", "Grimsworth Manor", "🔮" },
	GARAGE = { "The Secret Garage", "Under the hill", "🚗" },
}

local NOTE_SEMI = { C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11, C2 = 12 }

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(5, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local f: any = Sfx
		for part in string.gmatch(name, "[^%.]+") do
			f = if type(f) == "table" then f[part] else nil
		end
		if type(f) == "function" then
			f()
		end
	end)
end

-- A soft note (the music box, the organ): the arcade's ding, pitched.
local function note(name: string, volume: number?)
	pcall(function()
		Sfx.play("arcade-ding", { speed = 0.7 * 2 ^ ((NOTE_SEMI[name] or 0) / 12), volume = volume or 0.45 })
	end)
end

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

local IDENTITY = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
-- A piece (shared/Mansion's shape, in the world) as a part.
local function make(p: any): BasePart
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	elseif p.s == "Truss" then
		local t = Instance.new("TrussPart")
		t.Style = Enum.Style.AlternatingSupports
		part = t
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" then
			if math.abs(p.w - p.h) < 0.01 and math.abs(p.w - p.d) < 0.01 then
				q.Shape = Enum.PartType.Ball
			else
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = q
			end
		end
		part = q
	end
	part.Name = p.n
	part.Anchored = true
	part.Size = Vector3.new(math.max(p.w, 0.05), math.max(p.h, 0.05), math.max(p.d, 0.05))
	local r = p.r or IDENTITY
	part.CFrame = CFrame.new(p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
	part.Color = Color3.fromHex(p.c or "#999999")
	part.Material = material(p.m)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	part.CanQuery = p.solid == true
	part.CanTouch = false
	part.CastShadow = p.far == true or (p.solid == true and p.w * p.h * p.d > 40)
	if p.t then
		part.Transparency = p.t
	end
	if p.refl then
		part.Reflectance = p.refl
	end
	if p.text then
		local gui = Instance.new("SurfaceGui")
		gui.Face = (Enum.NormalId :: any)[p.textFace or "Front"]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.6
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = p.text
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
		-- (Carved and engraved words in an old serif; notes left about in a hand.)
		label.FontFace = Font.fromEnum(if p.font == "serif" then Enum.Font.Fondamento elseif p.font == "hand" then Enum.Font.PermanentMarker else Enum.Font.LuckiestGuy)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.06, 0)
		pad.PaddingRight = UDim.new(0.06, 0)
		pad.PaddingTop = UDim.new(0.06, 0)
		pad.PaddingBottom = UDim.new(0.06, 0)
		pad.Parent = label
		SignText.mark(label)
		label.Parent = gui
		gui.Parent = part
	end
	if p.light then
		local l = Instance.new("PointLight")
		l.Range = p.light.range
		l.Brightness = p.light.brightness * 0.6
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l.Parent = part
	end
	return part
end

local function anchor(parent: Instance, name: string, x: number, y: number, z: number): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.CFrame = CFrame.new(x, y, z)
	a.Parent = parent
	return a
end

local function prompt(parent: BasePart, action: string, object: string, distance: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 8
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function flash(colour: string?, fade: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MansionFlash"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour or "#0a0810")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(fade or 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
local function unflash(f: Frame?)
	if not f then
		return
	end
	local t = TweenService:Create(f, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		if f.Parent then
			(f.Parent :: Instance):Destroy()
		end
	end)
	t:Play()
end

local function nameTag(parent: Instance, adornee: BasePart, name: string)
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(10, 1.2)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 90
	tag.Adornee = adornee
	local label = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Ui.HEAVY
	label.TextScaled = true
	label.Text = name
	label.TextColor3 = Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = label
	label.Parent = tag
	tag.Parent = parent
end

local function popups(): any
	local folder = script.Parent:FindFirstChild("Popups")
	local m = folder and folder:FindFirstChild("Mansion")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok then mod else nil
end

-- A built group of pieces: its model, and its tagged parts (each with how it was drawn).
type Tagged = { part: BasePart, t: number, cf: CFrame, solid: boolean }
type Group = { model: Model, tags: { [string]: { Tagged } }, done: boolean }

function ClientMansion.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("Mansion", 60) :: RemoteEvent?

		local groups: { [string]: Group } = {}
		local building: { [string]: boolean } = {}
		local prompts: { [string]: ProximityPrompt } = {}
		local promptFolder: Folder? = nil
		local mortimer: any = nil
		local car: Model? = nil
		local cook: { parts: { BasePart }, at: number, path: { Vector3 } }? = nil
		local refresh: () -> ()

		-- ---- The player's progress ----------------------------------------------------------------

		local function att(): any
			return P.decodeAttr(player:GetAttribute("Mansion") :: string?)
		end
		local function questStep(): number
			return Quests.decode(player:GetAttribute("SideQuests") :: string?)[P.QUEST] or 0
		end
		local function finished(): boolean
			return questStep() >= Quests.DONE
		end
		-- Whether a puzzle's done (the ORDER index reached, or the whole quest).
		local function isDone(a: any, id: string): boolean
			return finished() or a.reached >= (table.find(P.ORDER, id) or 99)
		end
		local function isReady(a: any, id: string): boolean
			return finished() or a.reached >= (table.find(P.ORDER, id) or 99) - 1
		end

		-- ---- Building ----------------------------------------------------------------------------

		local function each(group: Group, tag: string, fn: (Tagged) -> ())
			for _, t in (group.tags[tag] or {}) :: { Tagged } do
				fn(t)
			end
		end
		-- Turns a tag's parts together round the upright through their middle (each part keeps its
		-- place on the whole: turning each round its own axis stood the turntable's disc on edge,
		-- Studio check 2026-12-25).
		local axes: { [any]: Vector3 } = {}
		local function spinAbout(group: Group, tag: string, a: number)
			local list = (group.tags[tag] or {}) :: { Tagged }
			if #list == 0 then
				return
			end
			local key = list[1].part
			local mid = axes[key]
			if not mid then
				local sum = Vector3.zero
				for _, t in list do
					sum += t.cf.Position
				end
				mid = sum / #list
				axes[key] = mid
			end
			local turn = CFrame.new(mid) * CFrame.Angles(0, a, 0) * CFrame.new(-mid)
			for _, t in list do
				t.part.CFrame = turn * t.cf
			end
		end
		-- Shows or hides a tag's parts in every built group.
		local function show(tag: string, on: boolean)
			for _, g in groups do
				each(g, tag, function(t)
					t.part.Transparency = if on then t.t else 1
					t.part.CanCollide = on and t.solid
					local gui = t.part:FindFirstChildOfClass("SurfaceGui")
					if gui then
						gui.Enabled = on
					end
					local l = t.part:FindFirstChildOfClass("PointLight")
					if l then
						l.Enabled = on
					end
				end)
			end
		end

		local function build(name: string, list: { any }, parent: Instance?)
			if building[name] or groups[name] then
				return
			end
			building[name] = true
			local m = Instance.new("Model")
			m.Name = `Grimsworth_{name}`
			local g: Group = { model = m, tags = {}, done = false }
			local low = Detail.low()
			local n = 0
			for _, p in list do
				if p.fine and low then
					continue
				end
				local part = make(p)
				part.Parent = m
				if p.tag then
					local l = g.tags[p.tag]
					if not l then
						l = {}
						g.tags[p.tag] = l
					end
					table.insert(l, { part = part, t = part.Transparency, cf = part.CFrame, solid = part.CanCollide })
				end
				n += 1
				if n % BUDGET == 0 then
					task.wait()
				end
			end
			m.Parent = parent or workspace
			groups[name] = g
			building[name] = nil
			g.done = true
			refresh()
		end
		local function clear(name: string)
			local g = groups[name]
			if g then
				g.model:Destroy()
				groups[name] = nil
			end
		end

		-- ---- Moving between rooms ------------------------------------------------------------------

		local moving = false
		local function warp(to: any, ensure: (() -> ())?, words: string?, colour: string?)
			if moving then
				return
			end
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (character and humanoid) then
				return
			end
			if player:GetAttribute("Driving") == true or humanoid.SeatPart then
				toast("Hop out of the car first 🚶")
				return
			end
			moving = true
			local f = flash(colour)
			sfx("step")
			task.wait(0.4)
			if character.Parent then
				CheckpointWarp.place(character, CFrame.new(to.x, to.y + 3, to.z) * CFrame.Angles(0, to.yaw or 0, 0), ensure)
			end
			task.wait(0.2)
			unflash(f)
			moving = false
			if words then
				toast(words)
			end
		end
		local function buildDeep()
			if not groups.deep then
				build("deep", Rooms.deepPieces())
			end
			while building.deep do
				task.wait()
			end
		end

		-- ---- The prompts -------------------------------------------------------------------------

		local function fire(action: string, a: any?, b: any?)
			if event then
				event:FireServer(action, a, b)
			end
		end

		local function makePrompts(parent: Instance)
			local folder = Instance.new("Folder")
			folder.Name = "Prompts"
			folder.Parent = parent
			promptFolder = folder
			local function at(id: string, sp: any, action: string, object: string, dist: number?, up: number?): ProximityPrompt
				local pp = prompt(anchor(folder, id, sp.x, sp.y + (up or 3), sp.z), action, object, dist)
				prompts[id] = pp
				return pp
			end
			-- The headstones: read and search each.
			for k, g in Mansion.GRAVES do
				at(`grave:{k}`, Mansion.graveAt(k), "Search", g[3], 7).Triggered:Connect(function()
					fire("search", k)
				end)
			end
			-- The crypt's candles.
			for k = 1, 4 do
				local crest = Mansion.CRESTS[k]
				at(`candle:{k}`, Mansion.candleAt(k), "Light", `The {crest} candle`, 6, 1).Triggered:Connect(function()
					fire("candle", k)
				end)
			end
			-- The front door.
			at("door", Rooms.SPOT.door, "Unlock", "Front door", 9).Triggered:Connect(function()
				local a = att()
				if not isReady(a, "door") then
					toast("Locked tight. There's a big old keyhole... 🗝️")
					sfx("error")
					return
				end
				fire("door")
			end)
			-- The foyer clock.
			at("clock", Rooms.SPOT.clock, "Set the hands", "Grandfather clock", 8).Triggered:Connect(function()
				local a = att()
				if isDone(a, "clock") then
					toast("Tick... tock. It keeps the family's hour now.")
					return
				end
				local pop = popups()
				if pop then
					pop.clock(event)
				end
			end)
			-- The library's books.
			for _, b in P.BOOKS do
				local sp = Rooms.BOOK_AT[b.id]
				at(`book:{b.id}`, sp, "Pull", b.title, 5, 0).Triggered:Connect(function()
					fire("book", b.id)
				end)
			end
			-- The dinner table.
			at("dinner", Rooms.SPOT.dinner, "Seat the guests", "Dinner for six", 10).Triggered:Connect(function()
				local a = att()
				if isDone(a, "dinner") then
					toast("The ghosts are at dinner. Best not to interrupt 🍷")
					return
				end
				local pop = popups()
				if pop then
					pop.seating(event)
				end
			end)
			-- The seeds, and the sundial.
			for _, colour in P.SEEDS do
				at(`seed:{colour}`, Rooms.SEED_AT[colour], "Take", P.SEED_NAMES[colour], 6, 2).Triggered:Connect(function()
					fire("seed", colour)
				end)
			end
			at("sundial", Rooms.SPOT.sundial, "Plant seeds", "Sundial", 8).Triggered:Connect(function()
				local a = att()
				if isDone(a, "seeds") then
					toast("The sundial's flowers are in full bloom 🌸")
					return
				end
				local pop = popups()
				if pop then
					pop.sundial(event)
				end
			end)
			-- The wine cellar's bottles and rack.
			for _, bt in P.BOTTLES do
				local sp = Rooms.BOTTLE_AT[bt.id]
				at(`bottle:{bt.id}`, sp, "Read", "Dusty bottle", 6, 2).Triggered:Connect(function()
					local pop = popups()
					if pop then
						pop.note("A dusty bottle", (string.gsub(bt.label, "\n", ", ")))
					end
					sfx("click")
				end)
			end
			if Rooms.SPOT.rack then
				at("rack", Rooms.SPOT.rack, "Turn the dials", "Wine rack", 8).Triggered:Connect(function()
					local a = att()
					if isDone(a, "cellar") then
						toast("The rack stands open on the servants' stair.")
						return
					end
					local pop = popups()
					if pop then
						pop.code(event)
					end
				end)
			end
			-- The music box and the organ, the torn sheet music.
			at("musicbox", Rooms.SPOT.musicbox, "Wind it", "Music box", 7).Triggered:Connect(function()
				local a = att()
				if not isReady(a, "organ") then
					toast("It's stuck. Locked rooms first...")
					return
				end
				fire("box")
			end)
			at("organ", Rooms.SPOT.organ, "Play", "Pipe organ", 8).Triggered:Connect(function()
				local a = att()
				if isDone(a, "organ") then
					toast("The organ hums softly, satisfied 🎶")
					return
				end
				if #a.tune == 0 then
					toast("Wind the music box first: the organ needs a tune to play 🎵")
					sfx("error")
					return
				end
				local pop = popups()
				if pop then
					pop.organ(event, a.tune)
				end
			end)
			for k, sp in Rooms.SHEET_AT do
				local pair = P.SHEET_PIECES[k]
				at(`sheet:{k}`, sp, "Read", "Torn sheet music", 6, 0.5).Triggered:Connect(function()
					local pop = popups()
					if pop then
						pop.note("Torn sheet music", `{P.SYMBOL_ICONS[pair[1]]} plays {P.NOTE_NAMES[P.SHEET[pair[1]]]}\n{P.SYMBOL_ICONS[pair[2]]} plays {P.NOTE_NAMES[P.SHEET[pair[2]]]}`)
					end
				end)
			end
			-- The torn photo.
			at("photo", Rooms.SPOT.photo, "Mend it", "Torn photograph", 8).Triggered:Connect(function()
				local a = att()
				if isDone(a, "photo") then
					toast("The family, whole again. Rose is smiling 📷")
					return
				end
				local pop = popups()
				if pop then
					pop.photo(event)
				end
			end)
			-- The seance table.
			at("seance", Rooms.SPOT.seance, "Sit down", "Talking board", 9).Triggered:Connect(function()
				local a = att()
				if isDone(a, "seance") then
					toast("The candles burn steady. The Lord is at peace 🕯️")
					return
				end
				local pop = popups()
				if pop then
					pop.board(event)
				end
			end)
			-- The diary's pages, and the notes left about.
			for k = 1, #Rooms.DIARY do
				local sp = Rooms.diaryAt(k)
				at(`page:{k}`, sp, "Read", "A diary page", 6, 1).Triggered:Connect(function()
					local pop = popups()
					if pop then
						pop.page(k)
					end
					sfx("click")
				end)
			end
			-- The ways through.
			for id, mv in Rooms.MOVES do
				at(`move:{id}`, mv.from, mv.action, mv.object, 8).Triggered:Connect(function()
					local a = att()
					if mv.needs and not isDone(a, mv.needs) then
						toast(mv.locked or "Locked.")
						sfx("error")
						return
					end
					local deepTo = Rooms.deep(mv.to.x, mv.to.y, mv.to.z)
					if id == "seanceIn" and not isDone(a, "attic") then
						fire("attic")
					end
					task.spawn(warp, mv.to, if deepTo then buildDeep else nil, mv.words)
				end)
			end
		end

		-- ---- Mortimer, the car ---------------------------------------------------------------------

		local function addMortimer(parent: Instance)
			pcall(function()
				local m = Mansion.MORTIMER
				local f = QuestFolk.build("mortimer", Quests.LOOKS.mortimer, CFrame.new(m.x, m.y, m.z) * CFrame.Angles(0, math.pi / 2, 0), parent)
				-- (QuestFolk's front is +z: turned a quarter, he faces +x, down the drive to whoever
				-- comes up it, not the gate behind him.)
				mortimer = f
				nameTag(parent, f.head, "Old Mortimer")
				local talk = prompt(f.head, "Talk", "Old Mortimer", 10)
				talk.Triggered:Connect(function()
					local q = Quests.byId[P.QUEST]
					local step = questStep()
					local text = if step >= Quests.DONE then "\"You found the master's motor car! Well I never. Mind how you drive her.\""
						elseif step >= 2 and q then (Quests.hint(q, step) or q.steps[1].text)
						else q.steps[1].text
					toast(text)
				end)
			end)
		end

		local function showCar(parent: Instance)
			local ok = pcall(function()
				local Kit = require(script.Parent.ArcadeKit) :: any
				local m = Kit.car({ model = "phantasm", color = "#f2efe6" }, 2.4, 1.15, parent)
				-- (Until the car's model is in the game, ArcadeKit draws a plain box: show nothing instead.)
				local n = 0
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						n += 1
					end
				end
				if n < 3 then
					m:Destroy()
					return
				end
				local c = Rooms.SPOT.car
				m:PivotTo(CFrame.new(c.x, c.y + 0.6, c.z))
				car = m
			end)
			if not ok then
				warn("Mansion: couldn't put the Phantasm on show")
			end
		end

		-- ---- The cook's ghost (the cellar maze) ------------------------------------------------------

		local function cookPath(): { Vector3 }
			local out = {}
			local route = Rooms.COOK_ROUTE
			for k = 1, #route do
				local a, b = route[k], route[k % #route + 1]
				local cells = Rooms.mazePath(a, b)
				for i, cell in cells do
					if i > 1 or k == 1 then
						local lx, lz = Rooms.cellAt(cell)
						local wx, wy, wz = Mansion.W(lx, Rooms.DEEP, lz)
						table.insert(out, Vector3.new(wx, wy, wz))
					end
				end
			end
			return out
		end
		local function addCook(parent: Instance)
			local parts = {}
			local function ball(size: Vector3, colour: string, t: number, material: Enum.Material?): Part
				local p = Instance.new("Part")
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Size = size
				p.Color = Color3.fromHex(colour)
				p.Material = material or Enum.Material.Neon
				p.Transparency = t
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = p
				p.Parent = parent
				table.insert(parts, p)
				return p
			end
			-- Her head under a mob cap, her body and apron trailing away to a wisp; her lantern.
			ball(Vector3.new(1.3, 1.5, 1.3), "#cfe6ee", 0.5)
			ball(Vector3.new(1.6, 0.6, 1.6), "#eef6f8", 0.45)
			ball(Vector3.new(2.2, 2.8, 1.6), "#bcd8e2", 0.55)
			ball(Vector3.new(1.4, 1.8, 0.4), "#eef6f8", 0.5)
			ball(Vector3.new(1.4, 2.0, 1.1), "#bcd8e2", 0.7)
			local lamp = ball(Vector3.new(0.5, 0.7, 0.5), "#ffcf7a", 0.1)
			local light = Instance.new("PointLight")
			light.Color = Color3.fromHex("#ffb35c")
			light.Range = 16
			light.Brightness = 1.4
			light.Shadows = false
			light.Parent = lamp
			cook = { parts = parts, at = 1, path = cookPath() }
		end
		-- Her pieces about her middle facing her way.
		local OFFS = {
			CFrame.new(0, 4.6, 0),
			CFrame.new(0, 5.3, 0),
			CFrame.new(0, 3.0, 0),
			CFrame.new(0, 2.9, -0.75),
			CFrame.new(0, 1.2, 0.2),
			CFrame.new(1.3, 2.8, -0.6),
		}

		-- ---- Showing their progress ------------------------------------------------------------------

		refresh = function()
			local a = att()
			local done = finished()
			local night = clock.isNight() == true
			show("night", night)
			show("flicker", night)
			show("winter", WINTER)
			-- Gates (open once the house is yours), crypt, front door.
			show("gateShut", not done)
			show("gateOpen", done)
			local lever = isDone(a, "lever")
			show("cryptShut", not lever)
			show("cryptOpen", lever)
			local key = isDone(a, "key")
			for i, k in Mansion.CRYPT_ORDER do
				show(`candle:{k}`, key or i <= a.candles)
			end
			show("keyBox", not key)
			local door = isDone(a, "door")
			show("doorShut", not door)
			show("doorOpen", door)
			-- Inside.
			show("libraryDoor", not isDone(a, "clock"))
			show("secretOpen", isDone(a, "books"))
			show("ghostsSeated", isDone(a, "dinner"))
			show("diningDoor", not isDone(a, "dinner"))
			show("greenDoor", not isDone(a, "dinner"))
			local seeds = isDone(a, "seeds")
			for _, c in P.SEEDS do
				local placed = false
				for _, pc in a.planted do
					if pc == c then
						placed = true
					end
				end
				show(`seed:{c}`, not seeds and not a.seeds[c] and not placed)
			end
			for _, d in P.DIRS do
				for _, c in P.SEEDS do
					show(`dial:{d}:{c}`, a.planted[d] == c or (seeds and P.SUNDIAL[d] == c))
				end
			end
			show("bloom", seeds)
			show("kitchenDoor", not seeds)
			local cellar = isDone(a, "cellar")
			show("rackShut", not cellar)
			show("rackOpen", cellar)
			show("galleryGate", not cellar)
			show("nurseryDoor", not isDone(a, "organ"))
			local photo = isDone(a, "photo")
			show("hatchShut", not photo)
			show("hatchOpen", photo)
			local seance = isDone(a, "seance")
			show("lordGhost", isDone(a, "attic") and not seance)
			show("cabinetShut", not seance)
			show("cabinetOpen", seance)
			show("carSheet", not done)
			show("jack", false)
			-- The books pulled so far stand out from their shelves.
			for i, id in P.BOOK_ORDER do
				local out = isDone(a, "books") or i <= a.books
				for _, g in groups do
					each(g, `book:{id}`, function(t)
						t.part.CFrame = if out then t.cf * CFrame.new(-0.45, 0, 0) else t.cf
					end)
				end
			end
			-- Prompts that only make sense once or until.
			for k = 1, 4 do
				local pp = prompts[`candle:{k}`]
				if pp then
					pp.Enabled = lever and not key
				end
			end
			for _, c in P.SEEDS do
				local pp = prompts[`seed:{c}`]
				if pp then
					pp.Enabled = isReady(a, "seeds") and not seeds and not a.seeds[c]
				end
			end
			for _, b in P.BOOKS do
				local pp = prompts[`book:{b.id}`]
				if pp then
					pp.Enabled = isReady(a, "books") and not isDone(a, "books")
				end
			end
			local dp = prompts.door
			if dp then
				dp.Enabled = not door
			end
			if car then
				car.Parent = if done and groups.deep then groups.deep.model else nil
			end
		end

		-- ---- What the server says --------------------------------------------------------------------

		local function playTune(text: string)
			task.spawn(function()
				local syms = {}
				for s in string.gmatch(text, "%a+") do
					table.insert(syms, s)
				end
				for _, s in syms do
					for _, g in groups do
						each(g, `box:{s}`, function(t)
							t.part.Transparency = 0
						end)
					end
					note(P.SHEET[s], 0.4)
					task.wait(0.55)
					for _, g in groups do
						each(g, `box:{s}`, function(t)
							t.part.Transparency = t.t
						end)
					end
					task.wait(0.1)
				end
				toast("The tune fades... play it back on the organ 🎹")
			end)
		end

		if event then
			event.OnClientEvent:Connect(function(action: string, a: any, result: string, extra: any)
				if action == "search" then
					local g = Mansion.GRAVES[tonumber(a) or 0]
					if result == "lever" then
						toast("Click! A lever under Little Rose's stone. Somewhere, a crypt door grinds open...")
						sfx("unlock")
					elseif g then
						toast(`{g[3]}, {g[4]}: "{g[5]}". Nothing hidden here.`)
						sfx("click")
					end
				elseif action == "candle" then
					if result == "lit" then
						sfx("sparkle")
					elseif result == "out" then
						toast("A cold draught... every candle gutters out. Wrong order 🕯️")
						sfx("error")
					elseif result == "done" then
						toast("All four burn bright! A little box on the Rose's coffin clicks open: the Front Door Key 🗝️")
						sfx("key")
					end
				elseif action == "door" then
					if result == "midnight" then
						local now = DateTime.now().UnixTimestampMillis
						local ok, at = pcall(clock.nextPhaseAt, P.MID_FROM, now)
						local mins = if ok and type(at) == "number" then math.max(1, math.ceil((at - now) / 60000)) else nil
						toast(if mins then `The key turns, but the door won't budge. It opens only at midnight: about {mins} min 🕛` else "The key turns, but the door won't budge. It opens only at midnight 🕛")
						sfx("error")
					elseif result == "open" then
						toast("Midnight. The great door creaks open... 🚪")
						sfx("unlock")
					end
				elseif action == "book" then
					local b = P.book(a)
					if result == "pulled" then
						toast(`"{if b then b.title else "A book"}" slides out with a click.`)
						sfx("click")
					elseif result == "wrong" then
						toast("Clunk. The pulled books slide back. Read the poem again 📜")
						sfx("error")
					elseif result == "done" then
						toast("The last book clicks... the whole bookcase swings aside! 📚")
						sfx("unlock")
					end
				elseif action == "seed" then
					if result == "took" then
						toast(`{P.SEED_NAMES[a] or "A seed"}, in your pocket 🌱`)
						sfx("sparkle")
					elseif result == "snapped" then
						toast("CHOMP! The plant bit you and your seeds went flying. Wait till its jaws are open 🌿")
						sfx("error")
					end
				elseif action == "box" and result == "tune" and type(extra) == "string" then
					playTune(extra)
				elseif action == "attic" and result == "across" then
					sfx("unlock")
				end
				refresh()
			end)
		end
		player:GetAttributeChangedSignal("Mansion"):Connect(refresh)
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)

		-- ---- Each frame: what moves ------------------------------------------------------------------

		local spin = 0
		local flickerAt = 0
		local crumbling: { [number]: number } = {}
		local SHAKE, GONE, BACK = 0.6, 1.1, 4.5
		RunService.Heartbeat:Connect(function(dt)
			spin += dt
			if mortimer then
				local ch = player.Character
				local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
				-- (He turns his head to whoever's near.)
				pcall(QuestFolk.update, mortimer, spin, if hrp then hrp.Position else nil)
			end
			local inn = groups["in"]
			local deep = groups.deep
			local now = workspace:GetServerTimeNow()
			if inn then
				-- The snapping plants: a lunge forward on the beat (the server's clock decides).
				for k, sn in Rooms.SNAPPERS do
					local biting = P.snapping(k, now)
					local phase = (now + k * 0.83) % P.SNAP_CYCLE
					local push = 0
					if biting then
						local t = (phase - (P.SNAP_CYCLE - P.SNAP_BITE)) / P.SNAP_BITE
						push = math.sin(t * math.pi) * 1.8
					end
					local off = Vector3.new(sn.fx, 0, sn.fz) * push
					each(inn, `snap:{k}`, function(t)
						t.part.CFrame = t.cf + off
					end)
				end
				-- The music box's dancer turns, the cradle rocks, the bells now and then.
				spinAbout(inn, "dancer", spin * 2)
				each(inn, "cradle", function(t)
					t.part.CFrame = t.cf * CFrame.Angles(0, 0, math.sin(spin * 1.4) * 0.08)
				end)
				each(inn, "bellSwing", function(t)
					t.part.CFrame = t.cf * CFrame.Angles(math.sin(spin * 5) * 0.25 * math.max(0, math.sin(spin * 0.3)), 0, 0)
				end)
				each(inn, "pendulum", function(t)
					t.part.CFrame = t.cf * CFrame.Angles(0, 0, math.sin(spin * 2.2) * 0.12)
				end)
			end
			if deep then
				spinAbout(deep, "turntable", spin * 0.15)
				spinAbout(deep, "carSheet", spin * 0.15)
				if car and car.Parent then
					local c = Rooms.SPOT.car
					car:PivotTo(CFrame.new(c.x, c.y + 0.6, c.z) * CFrame.Angles(0, spin * 0.15, 0))
				end
			end
			-- The flicker: the nursery's lights dip and the toys stir (the jack springs up).
			if inn and now - flickerAt > P.FLICKER then
				flickerAt = now
				task.spawn(function()
					show("jack", true)
					for _ = 1, 3 do
						each(inn, "flicker", function(t)
							local l = t.part:FindFirstChildOfClass("PointLight")
							if l then
								l.Brightness *= 0.2
							end
						end)
						task.wait(0.08)
						each(inn, "flicker", function(t)
							local l = t.part:FindFirstChildOfClass("PointLight")
							if l then
								l.Brightness *= 5
							end
						end)
						task.wait(0.12)
					end
					task.wait(2.5)
					show("jack", false)
				end)
			end
			-- The attic's rotten boards: shake, drop away, come back.
			if inn then
				for i, t0 in crumbling do
					local before = t0
					local t = t0 + dt
					crumbling[i] = t
					local list = (inn.tags[`rot:{i}`] or {}) :: { Tagged }
					if t < SHAKE then
						local j = 0.06 + t * 0.2
						for _, q in list do
							q.part.CFrame = q.cf * CFrame.new((math.random() - 0.5) * j, 0, (math.random() - 0.5) * j)
						end
					elseif t < GONE then
						if before < SHAKE then
							for _, q in list do
								q.part.CanCollide = false
							end
						end
						local k = (t - SHAKE) / (GONE - SHAKE)
						for _, q in list do
							q.part.CFrame = q.cf * CFrame.new(0, -k * k * 8, 0) * CFrame.Angles(k * 0.4, 0, k * 0.25)
							q.part.Transparency = q.t + (1 - q.t) * k
						end
					elseif t >= BACK then
						for _, q in list do
							q.part.CFrame = q.cf
							q.part.Transparency = q.t
							q.part.CanCollide = q.solid
						end
						crumbling[i] = nil
					end
				end
			end
			-- The cook walks her round.
			if cook and deep then
				local c = cook
				local path = c.path
				if #path > 1 then
					local target = path[c.at]
					local first = c.parts[3]
					local pos = first.CFrame.Position - OFFS[3].Position
					if pos.Magnitude < 1 or (pos - target).Magnitude > 200 then
						pos = path[1]
					end
					local to = target - pos
					local step = COOK_SPEED * dt
					local look = if to.Magnitude > 0.01 then to.Unit else Vector3.new(0, 0, 1)
					if to.Magnitude <= step then
						pos = target
						c.at = c.at % #path + 1
					else
						pos += look * step
					end
					local bob = math.sin(spin * 2) * 0.25
					local frame = CFrame.lookAt(pos, pos + Vector3.new(look.X, 0, look.Z)) * CFrame.new(0, bob, 0)
					for i, p in c.parts do
						p.CFrame = frame * OFFS[i]
					end
				end
			end
		end)

		-- The player's lantern in the cellar; the cook catching you; falls in the attic; the plants'
		-- bites; standing on a rotten board.
		local lantern: PointLight? = nil
		local falling = false
		local function sendBack(to: any, words: string, colour: string?)
			if falling then
				return
			end
			falling = true
			task.spawn(function()
				local character = player.Character
				local f = flash(colour or "#0a0810", 0.25)
				task.wait(0.3)
				if character and character.Parent then
					CheckpointWarp.place(character, CFrame.new(to.x, to.y + 3, to.z) * CFrame.Angles(0, to.yaw or 0, 0))
				end
				toast(words)
				task.wait(0.3)
				unflash(f)
				falling = false
			end)
		end
		local bitAt = 0
		RunService.Heartbeat:Connect(function()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (root and humanoid) or humanoid.Health <= 0 or falling or moving then
				return
			end
			local p = root.Position
			local room = Rooms.roomAt(p.X, p.Y, p.Z)
			-- The lantern.
			-- (In the cellar and the attic: the walk showed both too dark to see the way ahead.)
			if room == "CELLAR" or room == "ATTIC" then
				if not lantern or lantern.Parent ~= root then
					local l = Instance.new("PointLight")
					l.Name = "MansionLantern"
					l.Color = Color3.fromHex("#ffcf8a")
					l.Range = 26
					l.Brightness = 1.6
					l.Shadows = true
					l.Parent = root
					lantern = l
				end
			elseif lantern then
				lantern:Destroy()
				lantern = nil
			end
			-- The cook.
			if room == "CELLAR" and cook then
				local c = cook.parts[3].Position
				if (Vector3.new(c.X, p.Y, c.Z) - p).Magnitude < CAUGHT and math.abs(c.Y - p.Y) < 8 then
					sfx("error")
					local start = Rooms.MOVES.cellarIn.to
					sendBack(start, "The cook's cold hand on your shoulder... you're back at the cellar stairs! 👻")
					return
				end
			end
			-- The attic.
			if room == "ATTIC" then
				local _, ly = Mansion.toLocal(p.X, p.Y, p.Z)
				if ly < Rooms.ATTIC_FALL then
					sfx("error")
					sendBack(Rooms.MOVES.atticIn.to, "CRACK! Down through the lath... back to the hatch 🪵")
					return
				end
				local lx, _, lz = Mansion.toLocal(p.X, p.Y, p.Z)
				for i, b in Rooms.ATTIC_COURSE do
					if b.kind == "rot" and not crumbling[i] and math.abs(lx - b.x) < b.w / 2 + 0.6 and math.abs(lz - b.z) < b.d / 2 + 0.6 and ly > Rooms.ATTIC.y0 - 0.5 and ly < Rooms.ATTIC.y0 + 5 then
						crumbling[i] = 0
						sfx("step")
					end
				end
			end
			-- The plants' bites (a shove back to the aisle).
			if room == "GREENHOUSE" and os.clock() - bitAt > 1.2 then
				local now = workspace:GetServerTimeNow()
				for k, sn in Rooms.SNAPPERS do
					if P.snapping(k, now) then
						local hx, hy, hz = Mansion.W(sn.x + sn.fx * 2.6, PL.FL0 + 7, sn.z + sn.fz * 2.6)
						local d = (Vector3.new(hx, p.Y, hz) - p).Magnitude
						if d < Rooms.SNAP_REACH and p.Y < hy + 3 then
							bitAt = os.clock()
							sfx("error")
							toast("CHOMP! 🌿")
							root.AssemblyLinearVelocity = Vector3.new(sn.fx, 0, sn.fz) * 60 + Vector3.new(0, 25, 0)
							break
						end
					end
				end
			end
		end)
		player.CharacterAdded:Connect(function()
			falling = false
			lantern = nil
		end)

		-- ---- Near enough: build; inside: the light, the banners ---------------------------------------

		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			local ok, mod = pcall(require, placeBanner :: any)
			banner = if ok then mod else nil
		end
		local where: string? = nil
		local greeted: { [string]: boolean } = {}
		local outer: Model? = nil
		local wait = 0
		local nightWas: boolean? = nil
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.3
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local p = if root then root.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			-- The grounds and the house's outside; the outline from far off.
			if Mansion.near(p.X, p.Z) then
				if not groups.out and not building.out then
					task.spawn(function()
						build("out", Mansion.outside())
						local g = groups.out
						if g then
							outer = g.model
							addMortimer(g.model)
							makePrompts(g.model)
							refresh()
						end
					end)
				end
				clear("far")
			elseif not Mansion.near(p.X, p.Z, Mansion.NEAR + DROP) and groups.out then
				clear("out")
				outer, mortimer, promptFolder = nil, nil, nil
				table.clear(prompts)
			end
			if Mansion.near(p.X, p.Z, Mansion.FAR) and not Mansion.near(p.X, p.Z, Mansion.NEAR) then
				if not groups.far and not building.far then
					task.spawn(build, "far", Mansion.farPieces())
				end
			elseif not Mansion.near(p.X, p.Z, Mansion.FAR + DROP) then
				clear("far")
			end
			-- The rooms, once inside the fence (or on its way in).
			local inFence = Mansion.inside(p.X, p.Z, 12)
			-- (Exploring a secret: the town's buttons and "MY TOWN" step aside, as in the sewer.)
			if (player:GetAttribute("ExploringManor") == true) ~= inFence then
				player:SetAttribute("ExploringManor", inFence or nil)
			end
			if inFence then
				if not groups["in"] and not building["in"] then
					task.spawn(build, "in", Rooms.pieces())
				end
			elseif not Mansion.inside(p.X, p.Z, 60) then
				clear("in")
			end
			-- The cellar and garage, while down there.
			local isDeep = Rooms.deep(p.X, p.Y, p.Z)
			if isDeep then
				if not groups.deep and not building.deep then
					task.spawn(build, "deep", Rooms.deepPieces())
				end
				if groups.deep and not cook then
					addCook(groups.deep.model)
					showCar(groups.deep.model)
					refresh()
				end
			elseif groups.deep and not inFence then
				clear("deep")
				cook, car = nil, nil
			end
			-- Night falling or lifting: the windows' glow.
			local night = clock.isNight() == true
			if night ~= nightWas then
				nightWas = night
				refresh()
			end
			-- The light and the banners.
			local room = Rooms.roomAt(p.X, p.Y, p.Z)
			-- (Indoors, client/Horizon takes the far land away: its flat frame lies through the
			-- house's floors out here by the world's edge, Studio check 2026-12-25.)
			local indoors = room ~= nil or isDeep
			if (player:GetAttribute("ManorIndoors") == true) ~= indoors then
				player:SetAttribute("ManorIndoors", indoors or nil)
			end
			if room ~= where then
				where = room
				DayNight.setIndoor(if room then (LIGHTS[room] or HOUSE_LIGHT) else nil)
				local b = room and BANNERS[room]
				if b and not greeted[room :: string] and banner and type(banner.show) == "function" then
					greeted[room :: string] = true
					pcall(banner.show, b[1], b[2], b[3], true)
				end
			end
			if inFence and not greeted.grounds and banner and type(banner.show) == "function" then
				greeted.grounds = true
				pcall(banner.show, "Grimsworth Manor", "The house on the hill", "🏚️", true)
			end
			local _ = outer
			local _pf = promptFolder
		end)
	end)
end

return ClientMansion
