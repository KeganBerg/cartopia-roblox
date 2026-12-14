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
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Ui = require(script.Parent.Ui) :: any

local SideQuests = {}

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

-- The banner and tracker.
local function screen(player: Player): (TextLabel, TextLabel, Frame, TextLabel, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SideQuests"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 4
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, -140)
	banner.Size = UDim2.new(0, 420, 0, 0)
	banner.AutomaticSize = Enum.AutomaticSize.Y
	banner.BackgroundColor3 = Color3.fromHex("#13294b")
	banner.BackgroundTransparency = 0.08
	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 14)
	c1.Parent = banner
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 12)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 16), UDim.new(0, 16)
	pad.Parent = banner
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = banner
	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MaxSize = Vector2.new(420, math.huge)
	sizeCap.Parent = banner
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Text = ""
	title.Size = UDim2.new(1, 0, 0, 30)
	title.FontFace = Ui.TITLE
	title.TextSize = 26
	title.TextColor3 = Color3.fromHex("#ffd23f")
	title.Parent = banner
	local body = Instance.new("TextLabel")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Text = ""
	body.Size = UDim2.new(1, 0, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.FontFace = Ui.BODY
	body.TextSize = 19
	body.TextWrapped = true
	body.TextColor3 = Color3.new(1, 1, 1)
	body.Parent = banner
	banner.Parent = gui

	local tracker = Instance.new("Frame")
	tracker.Name = "Tracker"
	tracker.AnchorPoint = Vector2.new(0.5, 0)
	tracker.Position = UDim2.new(0.5, 0, 0, 62)
	tracker.Size = UDim2.new(0, 360, 0, 0)
	tracker.AutomaticSize = Enum.AutomaticSize.Y
	tracker.BackgroundColor3 = Color3.fromHex("#13294b")
	tracker.BackgroundTransparency = 0.25
	tracker.Visible = false
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0, 12)
	c2.Parent = tracker
	local pad2 = pad:Clone()
	pad2.PaddingTop, pad2.PaddingBottom = UDim.new(0, 6), UDim.new(0, 8)
	pad2.Parent = tracker
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.BackgroundTransparency = 1
	hint.Text = ""
	hint.Size = UDim2.new(1, 0, 0, 0)
	hint.AutomaticSize = Enum.AutomaticSize.Y
	hint.FontFace = Ui.BODY
	hint.TextSize = 17
	hint.TextWrapped = true
	hint.RichText = true
	hint.TextColor3 = Color3.new(1, 1, 1)
	hint.Parent = tracker
	tracker.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return title, body, banner, hint, tracker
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
		local title, body, banner, hint, tracker = screen(player)
		local progress: { [string]: number } = {}
		local latest: string? = nil
		local givers: { [string]: { model: Model?, mark: TextLabel?, k: number } } = {}
		local markers: { [string]: Part } = {}
		local clues: { [string]: Part } = {}
		for k, q in Quests.LIST do
			if q.giver then
				givers[q.id] = { k = k }
			end
		end

		local function refreshTracker()
			local q = latest and Quests.byId[latest]
			local step = q and progress[q.id] or 0
			local text = q and Quests.hint(q, step)
			if not q or not text then
				tracker.Visible = false
				return
			end
			hint.Text = `<font face="LuckiestGuy" color="#ffd23f">{q.name}</font>  {text}`
			tracker.Visible = true
		end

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

		local showing = 0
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
			title.Text = if event == "finish" then (if q.secret then `🔍 {q.name}` else `✅ {q.name}`) elseif event == "start" then `📜 {q.name}` else q.name
			if event == "finish" and q.title then
				body.Text = `{text}\nNew title: {q.title}`
			else
				body.Text = (if q.giver and event == "start" then `{q.giver.name}: ` else "") .. (text or "")
			end
			showing += 1
			local mine = showing
			local info = TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			TweenService:Create(banner, info, { Position = UDim2.new(0.5, 0, 0, 110) }):Play()
			task.delay(if event == "finish" then 7 else 6, function()
				if showing == mine then
					TweenService:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -140) }):Play()
				end
			end)
			read()
		end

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
				if q.secret and step < Quests.DONE then
					local s = q.steps[math.max(1, step)]
					if s and (step <= 1 or far(s.x, s.z) < CLUE_NEAR) and far(s.x, s.z) < MARKER_DRAW then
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
