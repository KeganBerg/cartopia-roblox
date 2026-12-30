--!strict
-- Side Quests on this player's screen (the quests are shared/SideQuests; server/SideQuests moves
-- them on and pays): the quest givers standing at their farms and downtown, a ❗ over each one with
-- a quest to give (a ✔ once it's done), a glowing column where each started quest wants you next,
-- a little sparkle at a secret quest's clues (its first one always, later ones only close up), a
-- banner with each new line of a quest, and a tracker with the latest quest's next step.
--
-- It reads the player's "SideQuests" and "SideQuestNote" attributes (server/SideQuests). Everything
-- is drawn locally and only near the player (givers under GIVER_DRAW studs; markers out to the
-- terrain's streaming radius).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local TextService = game:GetService("TextService")
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion)
local Juice = require(script.Parent.Juice)
local RewardPic = require(script.Parent.RewardPic) :: any
local RaceLock = require(script.Parent.RaceLock)
local Notices = require(script.Parent.Notices)
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local Dogs = require(script.Parent.Dogs)
local QuestProps = require(Shared:WaitForChild("QuestProps")) :: any
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local PastCase = require(Shared:WaitForChild("PastCase")) :: any
local StoryData = require(Shared:WaitForChild("Story")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local TownTrees = require(script.Parent.TownTrees) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local store = require(Game:WaitForChild("store")) :: any

-- The player's level now (what a finished quest pays by: shared/SideQuests.reward).
local function levelNow(): number
	local ok, lv = pcall(function()
		return store.useGame.getState().level
	end)
	return if ok and type(lv) == "number" then lv else 1
end

-- A timed step's clock (server/SideQuests "QuestLeg": "fares=3:1234.5,..."): the seconds left on
-- quest id's step, or nil (none going: run out, or never started).
local function legLeft(player: Player, id: string, step: number): number?
	local raw = player:GetAttribute("QuestLeg")
	if type(raw) ~= "string" then
		return nil
	end
	for qid, s, ends in string.gmatch(raw, "([%w_]+)=(%d+):([%d%.%-]+)") do
		if qid == id and tonumber(s) == step then
			local left = (tonumber(ends) :: number) - workspace:GetServerTimeNow()
			return if left >= 0 then left else nil
		end
	end
	return nil
end

-- "0:42"
local function clockText(secs: number): string
	local n = math.ceil(secs)
	return string.format("%d:%02d", n // 60, n % 60)
end

local SideQuests = {}
-- (Set once started, for tools/emulate/clicks.luau: re-read the note / the progress.)
SideQuests._note = nil :: (() -> ())?
SideQuests._read = nil :: (() -> ())?
-- Shows what a quest's giver says, in the quest's banner (a giver you talk to with E: Old Silas,
-- client/Catacombs). Set once this has started.
SideQuests.say = function(_id: string, _text: string) end

local GIVER_DRAW = 700
local MARKER_DRAW = 1000
local CLUE_NEAR = 120
local CLUE_ON = 14 -- standing this close to a clue's spot, it isn't drawn
-- The quests' things (shared/QuestProps) are built within PROP_DRAW studs of the camera; the people
-- pose every frame within FOLK_POSE.
local PROP_DRAW = 420
local FOLK_POSE = 160

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: string, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(colour)
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- The ❗ (or ? or ✔) over a quest giver, and their name over their head (both on the folk's head:
-- client/QuestFolk). `mark`: whether they give a quest (the mayor and Dex's customers don't).
local function signs(m: Model, head: BasePart, name: string, mark: boolean): TextLabel?
	local label: TextLabel? = nil
	if mark then
		local sign = Instance.new("BillboardGui")
		sign.Name = "Sign"
		sign.Size = UDim2.fromScale(4, 4)
		sign.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
		sign.LightInfluence = 0
		sign.MaxDistance = GIVER_DRAW
		sign.Adornee = head
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.FontFace = Ui.TITLE
		text.TextScaled = true
		text.Text = "!"
		text.TextColor3 = Color3.fromHex("#ffd23f")
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.fromHex("#7a4a00")
		stroke.Parent = text
		text.Parent = sign
		sign.Parent = m
		label = text
	end
	if name == "" then
		-- (Nameless: the Midnight Museum's sleeping guard.)
		return label
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(10, 1.2)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 90
	tag.Adornee = head
	local words = Instance.new("TextLabel")
	words.BackgroundTransparency = 1
	words.Size = UDim2.fromScale(1, 1)
	words.FontFace = Ui.HEAVY
	words.TextScaled = true
	words.Text = name
	words.TextColor3 = Color3.new(1, 1, 1)
	local s2 = Instance.new("UIStroke")
	s2.Thickness = 2
	s2.Parent = words
	words.Parent = tag
	tag.Parent = m
	return label
end

-- A name over a thing (a runaway cow's), up close.
local function nameTag(m: Instance, adornee: BasePart, name: string, high: number)
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(8, 1.4)
	tag.StudsOffsetWorldSpace = Vector3.new(0, high, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 80
	tag.Adornee = adornee
	local words = Instance.new("TextLabel")
	words.BackgroundTransparency = 1
	words.Size = UDim2.fromScale(1, 1)
	words.FontFace = Ui.HEAVY
	words.TextScaled = true
	words.Text = name
	words.TextColor3 = Color3.fromHex("#ffe07a")
	local s2 = Instance.new("UIStroke")
	s2.Thickness = 2
	s2.Parent = words
	words.Parent = tag
	tag.Parent = m
end

local function prompt(parent: BasePart, action: string, object: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- A glowing column where a started quest wants you next.
local function column(parent: Instance): Part
	local p = part(parent, "QuestMarker", Vector3.new(160, 10, 10), CFrame.identity, "#ffd23f", Enum.PartType.Cylinder, Enum.Material.Neon)
	p.Transparency = 0.55
	return p
end

-- A secret clue's sparkle: a small glint and a few motes.
-- (Kegan, 2026-12-21: calmer. The white neon ball bloomed into a glaring blob in the dim secret
-- areas; then a small, half-clear, cooler neon glint still bloomed into a pale ball on a phone in
-- the Catacombs (Studio check), so now no neon at all: a plain soft glint, the motes carrying the
-- sparkle.)
local function sparkle(parent: Instance): Part
	local p = part(parent, "Clue", Vector3.new(0.5, 0.5, 0.5), CFrame.identity, "#8ccfe0", Enum.PartType.Ball, Enum.Material.SmoothPlastic)
	p.Transparency = 0.35
	local e = Instance.new("ParticleEmitter")
	e.Rate = 4
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission = 0.3
	e.Color = ColorSequence.new(Color3.fromHex("#bfefff"))
	e.Parent = p
	return p
end

-- ---------- The banner and the tracker, on the HUD ----------
-- Both sit in the HUD's own frame (so they scale with it on a phone) in the top-centre stack under
-- the town name and goal tracker; client/RacewayHud.layout puts them in order with the race cards
-- and the Grand Prix banner, so nothing up there overlaps. In a race (client/RaceLock) both stay
-- hidden: the race's own cards hold the top then (the server's toast still says a quest's pay).

local CARD_W = 400 -- the tracker
-- Quests whose finish has its own prize card, so the banner stays away then.
local OWN_PRIZE: { [string]: boolean } = { sewer = true, cata1 = true, cata2 = true, cata3 = true, cata4 = true, rooftop = true, skyclimb = true }
local BANNER_W = 470 -- a quest's banner
local PAD = 14

local function hudRoot(player: Player): Frame
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("Cartopia")
	return hud:WaitForChild("Root") :: Frame
end

-- How tall `text` wraps at `width` (TextService; 1 line where there's none).
local function wrapHeight(text: string, size: number, font: Enum.Font, width: number): number
	local ok, v = pcall(function()
		return TextService:GetTextSize(Ui.translate(text), size, font, Vector2.new(width, 2000)).Y
	end)
	-- (Never under a rough count of its lines: where measuring fails or comes back one line short,
	-- the words would spill over the card's next row.)
	local rough = math.ceil(utf8.len(text) or #text) * size * 0.5 / width
	local guess = math.max(1, math.ceil(rough)) * math.ceil(size * 1.25)
	return math.max(if ok and v and v > 0 then v else 0, guess)
end

local function layout()
	RacewayHud.layout()
end

local tracker: Frame? = nil
local banner: Frame? = nil

-- The tracker: the quest's name in gold over its next step for a few seconds (when its step
-- changes, or when tapped), then just a one-line pill with the name; tap it to see the step again.
-- Only near where the quest's next step is (Kegan, 2026-12-14: not out in the farmland for a quest
-- under Velora), never with a menu open or in a race.
local TRACK_NEAR = 900 -- studs (flat) from the next spot that the tracker shows within
local OPEN_SECS = 8
local shownKey = ""
local function showTracker(root: Frame, name: string?, text: string?, compact: boolean?, onTap: (() -> ())?)
	local key = if name and text then `{name}|{text}|{compact}` else ""
	if key == shownKey and (tracker ~= nil) == (key ~= "") then
		return
	end
	shownKey = key
	if tracker then
		tracker:Destroy()
		tracker = nil
	end
	if not name or not text or RaceLock.active() or (banner and banner.Parent) then
		shownKey = ""
		layout()
		return
	end
	local shadow, face
	if compact then
		local words = `📜 {name}`
		local w = math.min(CARD_W, Ui.textWidth(words, 17) + PAD * 2 + 6)
		shadow, face = Ui.shadowed({ Name = "SideQuestTracker", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(w, 36), Parent = root }, { radius = 18, stroke = 2.5, drop = 3, colors = "navy", class = "TextButton" })
		Ui.text({ Text = words, TextSize = 17, Position = UDim2.fromOffset(PAD, 0), Size = UDim2.new(1, -PAD * 2, 1, -3), TextColor3 = Color3.fromHex("#ffd23f"), TextTruncate = Enum.TextTruncate.AtEnd, Shadow = 2, ZIndex = 21, Parent = face })
	else
		local inner = CARD_W - PAD * 2
		local bodyH = wrapHeight(text, 15, Ui.BODY_ENUM, inner)
		local h = 33 + bodyH + 10
		shadow, face = Ui.shadowed({ Name = "SideQuestTracker", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(CARD_W, h), Parent = root }, { radius = 14, stroke = 2.5, drop = 3, colors = "navy", class = "TextButton" })
		Ui.text({ Text = `📜 {name}`, TextSize = 17, Position = UDim2.fromOffset(PAD, 7), Size = UDim2.new(1, -PAD * 2, 0, 22), TextColor3 = Color3.fromHex("#ffd23f"), TextTruncate = Enum.TextTruncate.AtEnd, Shadow = 2, ZIndex = 21, Parent = face })
		Ui.text({ Text = text, TextSize = 15, Body = true, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(PAD, 33), Size = UDim2.new(1, -PAD * 2, 0, bodyH), ZIndex = 21, Parent = face })
	end
	if face:IsA("GuiButton") then
		face.AutoButtonColor = false
		face.Text = ""
		face.Activated:Connect(function()
			if onTap then
				onTap()
			end
		end)
	end
	tracker = shadow
	layout()
end

-- One reward on the banner: the game's own picture of it and the amount, as one centred group.
local function rewardChip(parent: Instance, kind: string, amount: number, order: number)
	local words = Ui.commas(amount)
	local w = 34 + 6 + Ui.textWidth(words, 24) + 6
	local chip = Ui.new("Frame", { Name = `Reward{kind}`, BackgroundTransparency = 1, Size = UDim2.fromOffset(w, 36), LayoutOrder = order, ZIndex = 22, Parent = parent })
	RewardPic.draw(kind, "", chip, 34, UDim2.fromOffset(17, 18), 23)
	Ui.text({ Text = words, TextSize = 24, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -40, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Shadow = 2, ZIndex = 23, Parent = chip })
	return chip
end

local shown = 0
-- A quest's banner (start, a step, or done with what it paid), in the stack's top slot for a few
-- seconds; the tracker waits under it.
local function drawBanner(root: Frame, q: any, event: string, text: string, onGone: () -> ()): Frame?
	if banner then
		banner:Destroy()
		banner = nil
	end
	if RaceLock.active() then
		onGone()
		return nil
	end
	shown += 1
	local mine = shown
	local finish = event == "finish"
	local reward = if finish then Quests.reward(q, levelNow()) else nil
	local head = if finish then (if q.secret then `🔍 {q.name}` else `✅ {q.name}`) elseif event == "start" then `📜 {q.name}` else q.name
	local body = (if q.giver and event == "start" then `{q.giver.name}: ` else "") .. text
	local inner = BANNER_W - PAD * 2
	local bodyH = wrapHeight(body, 16, Ui.BODY_ENUM, inner)
	local h = 46 + bodyH + 12
	local rewardsY = h - 4
	if reward then
		h += 44
	end
	local titleY = h - 4
	if finish and q.title then
		h += 34
	end
	local shadow, face = Ui.shadowed({ Name = "SideQuestBanner", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(BANNER_W, h), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	Ui.text({ Text = head, TextSize = 26, Position = UDim2.fromOffset(PAD, 8), Size = UDim2.new(1, -PAD * 2, 0, 32), TextColor3 = Color3.fromHex("#ffd23f"), TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	Ui.text({ Text = body, TextSize = 16, Body = true, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(PAD, 46), Size = UDim2.new(1, -PAD * 2, 0, bodyH), ZIndex = 21, Parent = face })
	local row: Frame? = nil
	if reward then
		-- The exact pay (shared/SideQuests.reward): coins, and gems for a secret one.
		row = Ui.new("Frame", { Name = "Rewards", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, rewardsY), Size = UDim2.new(1, 0, 0, 38), ZIndex = 22, Parent = face }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 22), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		rewardChip(row :: Frame, "coin", reward.coins, 1)
		if reward.bucks then
			rewardChip(row :: Frame, "bucks", reward.bucks, 2)
		end
	end
	if finish and q.title then
		-- The title it earns, as it shows over the player's head.
		local words = `New title: {q.title}`
		local tw = Ui.textWidth(words, 17) + 28
		local pill = Ui.new("Frame", { Name = "Title", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, titleY), Size = UDim2.fromOffset(tw, 28), BackgroundColor3 = Color3.fromHex("#ffd23f"), ZIndex = 22, Parent = face }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
		Ui.text({ Text = words, TextSize = 17, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.INK, ZIndex = 23, Parent = pill })
	end
	banner = shadow
	if tracker then
		tracker:Destroy()
		tracker = nil
	end
	layout()
	Motion.pop(shadow)
	if finish then
		Sfx.reward()
		Juice.celebrate(if q.secret then 2 else 1)
		Juice.sparkles(face, { count = 14 })
	end
	task.delay(if finish then 7 else 6, function()
		if shown == mine and banner == shadow then
			banner = nil
			-- (Renamed first, so the stack lays out without it while it shrinks away.)
			shadow.Name = "SideQuestBannerOut"
			Motion.out(shadow)
			onGone()
		end
	end)
	return shadow
end

-- The banner takes its turn in the main screen's one spot (client/Notices): with a storm
-- warning, a new page and the Hub's news all at once they used to stack down the screen.
local function showBanner(root: Frame, q: any, event: string, text: string, onGone: () -> ())
	if RaceLock.active() then
		onGone()
		return
	end
	Notices.card(`quest:{q.id}`, function(): GuiObject?
		return drawBanner(root, q, event, text, onGone)
	end, { rank = 1 })
end

function SideQuests.start()
	local player = Players.LocalPlayer
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "SideQuests"
		folder.Parent = workspace
		local root = hudRoot(player)
		local progress: { [string]: number } = {}
		local latest: string? = nil
		local markers: { [string]: Part } = {}
		local clues: { [string]: Part } = {}
		-- The quests' people and things (shared/QuestProps), built near the camera while their
		-- quest's step shows them. (A secret quest's giver is drawn by its own place: Old Silas by
		-- client/Catacombs.)
		local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
		type Placed = { g: any, model: Model?, folk: any?, dog: any?, dogAt: CFrame?, mark: TextLabel?, blinks: { BasePart }, at: Vector3, giver: boolean, redo: boolean?, redoAt: number? }
		local placed: { Placed } = {}
		for _, g in QuestProps.build(Catalog.SEASON) do
			table.insert(placed, { g = g, model = nil, folk = nil, mark = nil, blinks = {}, at = Vector3.new(g.x, g.y, g.z), giver = string.sub(g.id, 1, 6) == "giver:" })
		end
		local function frameOf(g: any): CFrame
			return CFrame.new(g.x, g.y, g.z) * CFrame.Angles(0, g.yaw, 0)
		end
		local talk: (q: any) -> ()
		local function build(pl: Placed)
			local g = pl.g
			local m = Instance.new("Model")
			m.Name = g.id
			local frame = frameOf(g)
			pl.redo = false
			for _, p in g.pieces do
				if p.s == "Model" then
					-- One of the towns' trees (client/TownTrees: the camps' own pines round the
					-- lost hikers); built again once its meshes are in, if they aren't yet.
					local tree = TownTrees.build(p.tree, p.sc, { solid = p.solid, shadow = true })
					if tree then
						tree:PivotTo(frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0))
						tree.Parent = m
					else
						pl.redo = true
					end
					continue
				end
				local part = Farmland.make(p, frame)
				if p.light then
					local l = Instance.new("PointLight")
					l.Color = Color3.fromHex(p.light.colour)
					l.Range = p.light.range
					l.Brightness = p.light.brightness
					l.Shadows = false
					l.Parent = part
				end
				if p.n == "Blink" then
					table.insert(pl.blinks, part)
				end
				part.Parent = m
			end
			m.Parent = folder
			pl.model = m
			if g.folk then
				local f = QuestFolk.build(g.id, g.folk, frame, m)
				pl.folk = f
				local q = Quests.byId[g.quest]
				pl.mark = signs(m, f.head, g.name or "", pl.giver)
				if pl.giver and q then
					local p = prompt(f.head, "Talk", q.giver.name)
					p.Triggered:Connect(function()
						talk(q)
					end)
				end
				QuestFolk.update(f, os.clock(), nil)
			elseif g.dog then
				-- Biscuit, wagging (client/Dogs), his name over him.
				local d = g.dog
				local at = frame * CFrame.new(d.u, 0, d.v) * CFrame.Angles(0, d.turn, 0)
				pl.dog, pl.dogAt = Dogs.new(m, d.breed, d.coat, d.collar, d.k), at
				local hold = Instance.new("Part")
				hold.Name = "DogName"
				hold.Size = Vector3.one
				hold.CFrame = at * CFrame.new(0, 1.2, 0)
				hold.Transparency = 1
				hold.Anchored = true
				hold.CanCollide = false
				hold.CanTouch = false
				hold.CanQuery = false
				hold.Parent = m
				if g.name then
					nameTag(m, hold, g.name, 4)
				end
			elseif g.name then
				-- A runaway cow's name, over its back.
				local first = m:FindFirstChildWhichIsA("BasePart")
				if first then
					nameTag(m, first, g.name, 4)
				end
			end
		end
		local function unbuild(pl: Placed)
			if pl.model then
				pl.model:Destroy()
			end
			pl.model, pl.folk, pl.mark = nil, nil, nil
			pl.dog, pl.dogAt = nil, nil
			pl.blinks = {}
		end

		local openUntil = 0
		local openKey = ""
		local refreshTracker: () -> ()
		local function tapped()
			openUntil = os.clock() + OPEN_SECS
			refreshTracker()
		end
		-- (The HUD's menus put their overlay, "Panel", in its Root: Ui.panel; a few in the ScreenGui.)
		local hudGui = root:FindFirstAncestorOfClass("ScreenGui")
		refreshTracker = function()
			-- (In 1955 it's the mystery's next step, wherever in town they are: shared/PastCase.)
			if player:GetAttribute("InPast") == true then
				local line = PastCase.nextLine(PastCase.decode(player:GetAttribute("PastCase") :: string?))
				if line and `1955|{line}` ~= openKey then
					openKey = `1955|{line}`
					openUntil = os.clock() + OPEN_SECS
				end
				local menuUp = root:FindFirstChild("Panel") ~= nil or (hudGui ~= nil and hudGui:FindFirstChild("Panel") ~= nil)
				-- (Racing the Tomorrow to the square: the time left in its title, client/PastRun.)
				local left = player:GetAttribute("PastClock") :: string?
				showTracker(root, if line and not menuUp then (if left then `{PastCase.NAME}  ⏱ {left}` else PastCase.NAME) else nil, line, os.clock() > openUntil, tapped)
				return
			end
			-- (Down in Fathom, what's left to find there: shared/Fathom.)
			if player:GetAttribute("InFathom") == true then
				local line = Fathom.nextLine(Fathom.decode(player:GetAttribute("FathomState")))
				if line and `fathom|{line}` ~= openKey then
					openKey = `fathom|{line}`
					openUntil = os.clock() + OPEN_SECS
				end
				local menuUp = root:FindFirstChild("Panel") ~= nil or (hudGui ~= nil and hudGui:FindFirstChild("Panel") ~= nil)
				showTracker(root, if line and not menuUp then "Fathom" else nil, line, os.clock() > openUntil, tapped)
				return
			end
			local q = latest and Quests.byId[latest]
			local step = q and progress[q.id] or 0
			local text = q and Quests.hint(q, step)
			local now = q and q.steps[step]
			-- (The bone finder's or the snowplough's own card says where: client/DesertQuests, SnowQuests.)
			if not q or not text or (now and now.finder) then
				showTracker(root, nil, nil)
				return
			end
			-- Near its next spot (or giver) only.
			local spot = if step <= #q.steps then q.steps[step] else q.giver
			-- A timed step: the time left in the tracker's title (the card, or the pill); run out,
			-- what to do about it, near where the run starts again.
			local st = q.steps[step]
			local name = q.name
			local running = false -- (a timed step's clock going: the time left shows wherever you are)
			if st and st.timed then
				local left = legLeft(player, q.id, step)
				running = left ~= nil
				if left then
					name = `{q.name}  ⏱ {clockText(left)}`
				else
					text = `⏱ {st.late or "Out of time! Go back and try again."}`
					local rx, ry, rz = Quests.restartAt(q, step)
					if rx then
						spot = { x = rx, y = ry, z = rz }
					end
				end
			end
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local near = false
			-- (Never down in the Endless Depths: a run's own card has the top, and what's near is far
			-- overhead.)
			local inDepths = player:GetAttribute("DepthsRun") ~= nil
			if spot and hrp and not inDepths then
				near = running or Vector2.new(hrp.Position.X - spot.x, hrp.Position.Z - spot.z).Magnitude < (if st and st.track and (player:GetAttribute("InDesert") or player:GetAttribute("InSnowcrest")) then st.track else TRACK_NEAR)
			end
			local menu = root:FindFirstChild("Panel") ~= nil or (hudGui ~= nil and hudGui:FindFirstChild("Panel") ~= nil)
			if not near or menu then
				-- (Coming back near it, or out of the menu, opens it again.)
				if not near then
					openKey = ""
				end
				showTracker(root, nil, nil)
				return
			end
			-- A new step (or coming near it) opens it for a few seconds.
			local k = `{q.id}|{step}`
			if k ~= openKey then
				openKey = k
				openUntil = os.clock() + OPEN_SECS
			end
			showTracker(root, name, text, os.clock() > openUntil, tapped)
		end
		-- Coming and going (near it, a menu, the open card shrinking): looked at twice a second.
		task.spawn(function()
			while true do
				task.wait(0.25)
				refreshTracker()
			end
		end)

		local function read()
			progress = Quests.decode(player:GetAttribute("SideQuests") :: string?)
			-- With nothing newer, track the first quest under way.
			if not latest or (progress[latest] or 0) >= Quests.DONE then
				latest = nil
				for _, q in Quests.LIST do
					local s = progress[q.id] or 0
					if s > 0 and s < Quests.DONE then
						latest = q.id
						break
					end
				end
			end
			for _, pl in placed do
				local q = Quests.byId[pl.g.quest]
				local s = progress[pl.g.quest] or 0
				if pl.mark and q then
					pl.mark.Text = if s >= Quests.DONE then "✔" elseif s == 0 or s > #q.steps then "!" else "?"
					pl.mark.TextColor3 = Color3.fromHex(if s >= Quests.DONE then "#7cf29c" elseif s == 0 or s > #q.steps then "#ffd23f" else "#cfd8dc")
				end
				if pl.folk then
					-- What they hold now: a giver their quest's thing until they've handed it on
					-- (Gran Otto's pie until it's delivered), the mayor and Dex's customers once it's come.
					local hold = pl.g.folk.hold
					if pl.g.hold then
						hold = if s >= pl.g.hold.lo and s <= pl.g.hold.hi then pl.g.hold.what else nil
					elseif pl.giver and hold == "pie" and s >= 2 then
						hold = nil
					end
					QuestFolk.setHold(pl.folk, hold)
					-- Waving you over: a giver with a quest to give or to finish.
					pl.folk.waving = pl.giver and q ~= nil and (s == 0 or (s > #q.steps and s < Quests.DONE))
						or (not pl.giver and pl.g.hold ~= nil and s < pl.g.hold.lo)
						or pl.g.wave == true
						or (pl.g.waveTill ~= nil and s < pl.g.waveTill)
				end
			end
			refreshTracker()
		end

		local function note()
			local raw = player:GetAttribute("SideQuestNote")
			if type(raw) ~= "string" then
				return
			end
			local _, id, event, text = string.match(raw, "^(%d+)|([^|]*)|([^|]*)|(.*)$")
			local q = id and Quests.byId[id]
			if not q then
				return
			end
			-- (A prize bundle paid late: only its card, Popups/SecretPrize.)
			if event == "bundle" then
				return
			end
			latest = if event == "finish" then nil else id
			read()
			-- A story mission (shared/Story): its people say their lines on the talk card first
			-- (client/StoryTalk); then the first step, or what it paid. A chapter's last mission
			-- has its own prize card (client/Popups/Story).
			if q.story and q.talk and (event == "start" or event == "finish") and player:GetAttribute("DepthsRun") == nil then
				local StoryTalk = require(script.Parent.StoryTalk) :: any
				StoryTalk.play(q.talk[event], function()
					if event == "finish" then
						if not q.story.chapter then
							showBanner(root, q, "finish", q.finish, refreshTracker)
						else
							refreshTracker()
						end
					else
						local hint = Quests.hint(q, progress[q.id] or 1)
						if hint then
							showBanner(root, q, "step", hint, refreshTracker)
						end
					end
				end)
				return
			end
			-- (The Breakaway's sightings and links have a banner and a card of their own: client/Breakaway.)
			if q.roams then
				refreshTracker()
				return
			end
			-- (A quest with its own prize card shows its pay there: the sewer's Popups/SewerPrize.)
			if player:GetAttribute("DepthsRun") ~= nil or (event == "finish" and (OWN_PRIZE[q.id] or (q.prize and q.prize.aura))) then
				refreshTracker()
				return
			end
			showBanner(root, q, event, text or "", refreshTracker)
		end

		-- (tools/emulate/clicks.luau's TOP_SHOTS: its attributes don't signal.)
		SideQuests._note, SideQuests._read = note, read
		SideQuests.say = function(id: string, text: string)
			local q = Quests.byId[id]
			if q then
				showBanner(root, q, "start", text, refreshTracker)
			end
		end
		-- Talking to a giver (E): what they'd say now. Before it's begun, the quest (walking up to
		-- them starts it too: server/SideQuests); on the way, the next step; done, their thanks.
		talk = function(q: any)
			local step = progress[q.id] or 0
			local text
			if step >= Quests.DONE then
				text = q.giver.thanks or q.finish
			elseif step == 0 then
				text = q.giver.say
			else
				text = Quests.hint(q, step) or q.giver.say
			end
			Sfx.click()
			showBanner(root, q, "start", text, refreshTracker)
		end
		-- A race starting or ending hides or brings back the tracker.
		RaceLock.onChange(refreshTracker)
		player:GetAttributeChangedSignal("SideQuests"):Connect(read)
		player:GetAttributeChangedSignal("SideQuestNote"):Connect(note)
		player:GetAttributeChangedSignal("QuestLeg"):Connect(function()
			refreshTracker()
		end)
		read()

		local wait = 0
		local spin = 0
		RunService.RenderStepped:Connect(function(dt)
			spin += dt
			wait -= dt
			local cam0 = workspace.CurrentCamera
			local eye0 = cam0 and cam0.CFrame.Position
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local me = if hrp then hrp.Position else eye0
			for _, pl in placed do
				if pl.folk and eye0 and (pl.at - eye0).Magnitude < FOLK_POSE then
					QuestFolk.update(pl.folk, spin, me)
				end
				if pl.dog and pl.dogAt and eye0 then
					local list, cfs = {}, {}
					Dogs.pose(pl.dog, pl.dogAt, spin, eye0, nil, list, cfs, pl.g.dog.doing)
					workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
				end
				for _, b in pl.blinks do
					b.Transparency = if (spin * 1.6) % 1 < 0.5 then 0 else 0.85
				end
			end
			if wait > 0 then
				-- Markers bob and clues glint between checks.
				for _, m in markers do
					m.Transparency = 0.5 + 0.12 * math.sin(spin * 3)
				end
				return
			end
			wait = 0.5
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local eye = cam.CFrame.Position
			local function far(x: number, z: number): number
				return Vector2.new(x - eye.X, z - eye.Z).Magnitude
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local feet = root and root.Position
			-- The quests' people and things: built near (givers from further: their ❗ shows far),
			-- while their step shows them. One that goes as you reach it (a cow found, a hat picked
			-- up) goes in a puff of sparkles.
			local built = false
			-- (The town clock's night, for what shows only after dark: the survey's comets.)
			local night = clock.isNight(DateTime.now().UnixTimestampMillis)
			-- (A story mission's giver standing in for a townsperson: theirs is left out meanwhile.)
			local covered = StoryData.covered(progress)
			for _, pl in placed do
				local g = pl.g
				local step = progress[g.quest] or 0
				local reach = if pl.giver then GIVER_DRAW else PROP_DRAW
				local shows = QuestProps.shows(g, step) and (not g.night or night) and not (pl.giver and covered[g.quest])
				local want = shows and far(g.x, g.z) < reach
				if want and pl.model and pl.redo and os.clock() > (pl.redoAt or 0) then
					-- (A tree whose meshes weren't in yet: again, every 2 s till they are.)
					pl.redoAt = os.clock() + 2
					unbuild(pl)
				end
				if want and not pl.model then
					build(pl)
					built = true
				elseif not want and pl.model then
					if not QuestProps.shows(g, step) and far(g.x, g.z) < 120 then
						Juice.world(pl.at + Vector3.new(0, 3, 0), { size = 10 })
					end
					unbuild(pl)
				end
			end
			if built then
				read()
			end
			-- Markers for started quests (not secret ones: those you find by their clues).
			for _, q in Quests.LIST do
				local step = progress[q.id] or 0
				local x, y, z = Quests.target(q, step)
				-- (A timed step run out: where its run starts again.)
				local ts = q.steps[step]
				if ts and ts.timed and not legLeft(player, q.id, step) then
					x, y, z = Quests.restartAt(q, step)
				end
				local want = x ~= nil and not q.secret and not (ts and ts.quiet) and far(x :: number, z :: number) < MARKER_DRAW
				local m = markers[q.id]
				if want then
					if not m then
						m = column(folder)
						markers[q.id] = m
					end
					;(m :: Part).CFrame = CFrame.new(x :: number, (y :: number) + 78, z :: number) * CFrame.Angles(0, 0, math.pi / 2)
				elseif m then
					m:Destroy()
					markers[q.id] = nil
				end
				-- A secret quest's clue: its first spot always, later ones only close up.
				local c = clues[q.id]
				local cx, cy, cz
				-- (Not before a giver's started it; a hidden spot only right by it.)
				if q.secret and not q.roams and step < Quests.DONE and not (q.giver and step == 0) then
					local s = q.steps[math.max(1, step)]
					local close = s ~= nil and far(s.x, s.z) < CLUE_NEAR
					-- (Not on a spot you're standing on, like a Catacombs level's arrival: it only
					-- hung over your head there.)
					local onIt = s ~= nil and feet ~= nil and Vector2.new(s.x - feet.X, s.z - feet.Z).Magnitude < CLUE_ON and math.abs(s.y - feet.Y) < 12
					if s and not onIt and (close or (step <= 1 and not s.hidden)) and far(s.x, s.z) < MARKER_DRAW then
						cx, cy, cz = s.x, s.y, s.z
					end
				end
				if cx then
					if not c then
						c = sparkle(folder)
						clues[q.id] = c
					end
					;(c :: Part).CFrame = CFrame.new(cx, cy + 2.5 + 0.4 * math.sin(spin * 2), cz)
				elseif c then
					c:Destroy()
					clues[q.id] = nil
				end
			end
		end)
	end)
end

return SideQuests
