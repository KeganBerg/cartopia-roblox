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
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Game = Shared:WaitForChild("Game")
local store = require(Game:WaitForChild("store")) :: any

-- The player's level now (what a finished quest pays by: shared/SideQuests.reward).
local function levelNow(): number
	local ok, lv = pcall(function()
		return store.useGame.getState().level
	end)
	return if ok and type(lv) == "number" then lv else 1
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
local SKIN = { "#f1c27d", "#c68642", "#8d5524", "#e0ac69", "#ffdbac" }
local SHIRTS = { "#c62828", "#2e7d32", "#1565c0", "#6a1b9a", "#ef6c00", "#00838f" }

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

-- A quest giver: a person at the townspeople's size, facing the way (dx, dz), with a sign over them.
local function giver(parent: Instance, q: any, k: number): (Model, TextLabel)
	local g = q.giver
	local m = Instance.new("Model")
	m.Name = g.name
	local at = Vector3.new(g.x, g.y, g.z)
	local face = CFrame.lookAt(at, at + Vector3.new(-g.x, 0, -g.z).Unit * Vector3.new(1, 0, 1))
	local skin = SKIN[1 + (k * 3) % #SKIN]
	local shirt = SHIRTS[1 + (k * 5) % #SHIRTS]
	part(m, "Legs", Vector3.new(1.6, 2.4, 0.8), face * CFrame.new(0, 1.2, 0), "#37474f")
	part(m, "Torso", Vector3.new(2, 2, 1), face * CFrame.new(0, 3.4, 0), shirt)
	for _, side in { -1, 1 } do
		part(m, "Arm", Vector3.new(0.6, 2, 0.6), face * CFrame.new(side * 1.3, 3.4, 0), skin)
	end
	part(m, "Head", Vector3.new(1.3, 1.3, 1.3), face * CFrame.new(0, 5.1, 0), skin, Enum.PartType.Ball)
	part(m, "Hat", Vector3.new(1.9, 0.25, 1.9), face * CFrame.new(0, 5.75, 0), "#8d6e63")
	part(m, "Crown", Vector3.new(1.2, 0.7, 1.2), face * CFrame.new(0, 6.1, 0), "#8d6e63")
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromScale(4, 4)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	sign.LightInfluence = 0
	sign.MaxDistance = GIVER_DRAW
	sign.Adornee = m:FindFirstChild("Head") :: BasePart
	local mark = Instance.new("TextLabel")
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.fromScale(1, 1)
	mark.FontFace = Ui.TITLE
	mark.TextScaled = true
	mark.Text = "!"
	mark.TextColor3 = Color3.fromHex("#ffd23f")
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromHex("#7a4a00")
	stroke.Parent = mark
	mark.Parent = sign
	sign.Parent = m
	local name = Instance.new("BillboardGui")
	name.Name = "Name"
	name.Size = UDim2.fromScale(10, 1.2)
	name.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	name.LightInfluence = 0
	name.MaxDistance = 90
	name.Adornee = m:FindFirstChild("Head") :: BasePart
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Ui.HEAVY
	label.TextScaled = true
	label.Text = g.name
	label.TextColor3 = Color3.new(1, 1, 1)
	local s2 = Instance.new("UIStroke")
	s2.Thickness = 2
	s2.Parent = label
	label.Parent = name
	name.Parent = m
	m.Parent = parent
	return m, mark
end

-- A glowing column where a started quest wants you next.
local function column(parent: Instance): Part
	local p = part(parent, "QuestMarker", Vector3.new(160, 10, 10), CFrame.identity, "#ffd23f", Enum.PartType.Cylinder, Enum.Material.Neon)
	p.Transparency = 0.55
	return p
end

-- A secret clue's sparkle: a small glint and a few motes.
local function sparkle(parent: Instance): Part
	local p = part(parent, "Clue", Vector3.new(1.2, 1.2, 1.2), CFrame.identity, "#bfefff", Enum.PartType.Ball, Enum.Material.Neon)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 6
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission = 1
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
local OWN_PRIZE: { [string]: boolean } = { sewer = true, cata1 = true, cata2 = true, cata3 = true, cata4 = true }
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
-- under Meridian), never with a menu open or in a race.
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
local function showBanner(root: Frame, q: any, event: string, text: string, onGone: () -> ())
	if banner then
		banner:Destroy()
		banner = nil
	end
	if RaceLock.active() then
		onGone()
		return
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
		local givers: { [string]: { model: Model?, mark: TextLabel?, k: number } } = {}
		local markers: { [string]: Part } = {}
		local clues: { [string]: Part } = {}
		for k, q in Quests.LIST do
			-- (A secret quest's giver is drawn by its own place: Old Silas by client/Catacombs.)
			if q.giver and not q.secret then
				givers[q.id] = { k = k }
			end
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
			local q = latest and Quests.byId[latest]
			local step = q and progress[q.id] or 0
			local text = q and Quests.hint(q, step)
			if not q or not text then
				showTracker(root, nil, nil)
				return
			end
			-- Near its next spot (or giver) only.
			local spot = if step <= #q.steps then q.steps[step] else q.giver
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local near = false
			if spot and hrp then
				near = Vector2.new(hrp.Position.X - spot.x, hrp.Position.Z - spot.z).Magnitude < TRACK_NEAR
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
			showTracker(root, q.name, text, os.clock() > openUntil, tapped)
		end
		-- Coming and going (near it, a menu, the open card shrinking): looked at twice a second.
		task.spawn(function()
			while true do
				task.wait(0.5)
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
			for id, g in givers do
				if g.mark then
					local s = progress[id] or 0
					local q = Quests.byId[id]
					g.mark.Text = if s >= Quests.DONE then "✔" elseif s == 0 or s > #q.steps then "!" else "?"
					g.mark.TextColor3 = Color3.fromHex(if s >= Quests.DONE then "#7cf29c" elseif s == 0 or s > #q.steps then "#ffd23f" else "#cfd8dc")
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
			latest = if event == "finish" then nil else id
			read()
			-- (A quest with its own prize card shows its pay there: the sewer's Popups/SewerPrize.)
			if event == "finish" and OWN_PRIZE[q.id] then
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
		-- A race starting or ending hides or brings back the tracker.
		RaceLock.onChange(refreshTracker)
		player:GetAttributeChangedSignal("SideQuests"):Connect(read)
		player:GetAttributeChangedSignal("SideQuestNote"):Connect(note)
		read()

		local wait = 0
		local spin = 0
		RunService.RenderStepped:Connect(function(dt)
			spin += dt
			wait -= dt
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
			-- Givers.
			for id, g in givers do
				local q = Quests.byId[id]
				local want = far(q.giver.x, q.giver.z) < GIVER_DRAW
				if want and not g.model then
					g.model, g.mark = giver(folder, q, g.k)
					read()
				elseif not want and g.model then
					(g.model :: Model):Destroy()
					g.model, g.mark = nil, nil
				end
			end
			-- Markers for started quests (not secret ones: those you find by their clues).
			for _, q in Quests.LIST do
				local step = progress[q.id] or 0
				local x, y, z = Quests.target(q, step)
				local want = x ~= nil and not q.secret and far(x :: number, z :: number) < MARKER_DRAW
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
				if q.secret and step < Quests.DONE and not (q.giver and step == 0) then
					local s = q.steps[math.max(1, step)]
					local close = s ~= nil and far(s.x, s.z) < CLUE_NEAR
					if s and (close or (step <= 1 and not s.hidden)) and far(s.x, s.z) < MARKER_DRAW then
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
