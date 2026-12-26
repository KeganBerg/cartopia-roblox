--!strict
-- Mango Key's Temple of the Sun on the player's screen (shared/IslandTemple has the places and the
-- rules, server/IslandTemple keeps the masks, client/Farmland draws the still pieces): Old Kimo on
-- the pier, the four masks (each turning over its stand until taken), the prompts (step behind
-- Emerald Falls, climb Lighthouse Point, the Sun Altar, the Sun Door, out of the vault), the
-- altar's pedestals filling, the door's sun seal, the Ember Shaft's crumbling ledges, checkpoints and
-- soft falls, the vault's chest and the prize car on its plinth. Built only near (or inside).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Temple = require(Shared:WaitForChild("IslandTemple")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any

local ClientTemple = {}

local NEAR = 420 -- studs from a temple spot inside which it's built
local DROP = 160 -- studs further before it's cleared again
local FALL = 18 -- a drop this far in the shaft is a fall: back to the checkpoint

local player = Players.LocalPlayer

-- Inside the mountain: warm, dim, the lava and lanterns doing the lighting.
local CAVE_LIGHT = {
	ambient = Color3.fromHex("#4a4038"),
	brightness = 0,
	exposure = 0,
	bloom = 0.35,
	threshold = 1.4,
	saturation = 0.1,
	contrast = 0.08,
	fog = Color3.fromHex("#120d0a"),
	fogStart = 60,
	fogEnd = 260,
}
local SHAFT_LIGHT = {
	ambient = Color3.fromHex("#b07050"),
	brightness = 0,
	exposure = 0.35,
	bloom = 0.45,
	threshold = 1.3,
	saturation = 0.1,
	contrast = 0.08,
	fog = Color3.fromHex("#3a1a0e"),
	fogStart = 120,
	fogEnd = 420,
}
-- The vault: gold lit, warm but not red.
local VAULT_LIGHT = {
	ambient = Color3.fromHex("#9a8466"),
	brightness = 0,
	exposure = -0.15, -- (its sun, sconces and gold glare white any brighter: Studio, 2026-12-25)
	bloom = 0.25,
	threshold = 1.5,
	saturation = 0.1,
	contrast = 0.06,
	fog = Color3.fromHex("#2a2014"),
	fogStart = 120,
	fogEnd = 400,
}

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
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

-- A soft flash over the screen while the player steps through.
local function flash(colour: string?, fade: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TempleFlash"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour or "#e8f6fb")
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

local function prompt(parent: BasePart, action: string, object: string, distance: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function anchor(parent: Instance, name: string, x: number, y: number, z: number): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(2, 2, 2)
	a.CFrame = CFrame.new(x, y, z)
	a.Parent = parent
	return a
end

-- Pieces (shared/IslandKit's shape, round (0, 0, 0)) as parts at frame.
local function parts(list: { any }, frame: CFrame, parent: Instance): { BasePart }
	local out = {}
	for _, p in list do
		local part = Farmland.make(p, frame) :: BasePart
		part.CastShadow = false
		part.Parent = parent
		table.insert(out, part)
	end
	return out
end

local function sparkle(part: BasePart, colour: string)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex(colour))
	e.LightEmission = 1
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(0.6, 0)
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Rate = 5
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = part
end

local function nameTag(parent: Instance, adornee: BasePart, name: string)
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(10, 1.2)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 90
	tag.Adornee = adornee
	local label = Instance.new("TextLabel")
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

function ClientTemple.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("IslandTemple", 60) :: RemoteEvent?

		local folder: Model? = nil
		local built = false
		local building = false
		local masks: { [string]: { model: Model, base: CFrame, parts: { BasePart } } } = {}
		local pedestals: { { BasePart } } = {}
		local prompts: { [string]: ProximityPrompt } = {}
		local seal: { BasePart } = {}
		local doorGlow: { BasePart } = {}
		local chest: { shut: { BasePart }, open: { BasePart } } = { shut = {}, open = {} }
		local crumbleParts: { [number]: { { part: BasePart, cf: CFrame, t: number, solid: boolean } } } = {}
		local kimo: any = nil
		local car: Model? = nil

		local function state(): (any, boolean, number)
			local s = Temple.decode(player:GetAttribute("Temple") :: string?)
			local step = Quests.decode(player:GetAttribute("SideQuests") :: string?)[Temple.QUEST] or 0
			return s, step >= Quests.DONE, step
		end

		-- Shows each piece as the player's progress stands.
		local function refresh()
			if not built then
				return
			end
			local s, done = state()
			for id, m in masks do
				local have = s.have[id] or done
				m.model.Parent = if have then nil else folder
				local take = prompts[`take:{id}`]
				if take then
					take.Enabled = not have
				end
			end
			local open = s.open or done
			local n = if open then 4 else #s.set
			for k, list in pedestals do
				for _, part in list do
					part.Transparency = if k <= n then 0 else 1
				end
			end
			for _, part in seal do
				part.Parent = if open then nil else folder
			end
			for _, part in doorGlow do
				part.Parent = if open then folder else nil
			end
			for _, part in chest.shut do
				part.Parent = if done then nil else folder
			end
			for _, part in chest.open do
				part.Parent = if done then folder else nil
			end
			local door = prompts.door
			if door then
				door.ActionText = if open then "Enter the temple" else "Sealed"
			end
			local altar = prompts.altar
			if altar then
				altar.Enabled = not open
				altar.ActionText = if Temple.count(s) > 0 then "Set the masks" else "Look at the pedestals"
			end
		end

		local function showCar(parent: Instance)
			local ok, err = pcall(function()
				local Kit = require(script.Parent.ArcadeKit) :: any
				local c = Temple.CAR
				local m = Kit.car({ model = "sunscale", color = "#e8a917" }, 1.4, 0.65, parent)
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
				m:PivotTo(CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw, 0))
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
					end
				end
				car = m
			end)
			if not ok then
				warn("Temple: the Sunscale on show:", err)
			end
		end

		-- Stepping through (behind the falls, up and down the light, into and out of the mountain).
		local moving = false
		local function move(to: { x: number, y: number, z: number, yaw: number }, colour: string?, words: string?)
			if moving then
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (character and root and humanoid) then
				return
			end
			if player:GetAttribute("Driving") == true or humanoid.SeatPart then
				toast("Hop out of the car first 🚶")
				return
			end
			moving = true
			local f = flash(colour)
			sfx("sparkle")
			task.wait(0.4)
			if character.Parent then
				CheckpointWarp.place(character, CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw, 0))
			end
			task.wait(0.2)
			unflash(f)
			moving = false
			if words then
				toast(words)
			end
		end

		local function build()
			if building or built then
				return
			end
			building = true
			local m = Instance.new("Model")
			m.Name = "TempleOfTheSun"
			m.Parent = workspace
			folder = m
			-- Old Kimo.
			pcall(function()
				local K = Temple.KIMO
				local look = Quests.LOOKS.kimo
				local f = QuestFolk.build("kimo", look, CFrame.new(K.x, K.y, K.z) * CFrame.Angles(0, K.yaw, 0), m)
				kimo = f
				nameTag(m, f.head, "Old Kimo")
				local talk = prompt(f.head, "Talk", "Old Kimo", 10)
				talk.Triggered:Connect(function()
					local _, done, step = state()
					local q = Quests.byId[Temple.QUEST]
					local text = if done then "\"The sun's own car! I knew that temple was real.\""
						elseif step >= 1 and q then (Quests.hint(q, step) or q.steps[1].text)
						else q.steps[1].text
					toast(text)
				end)
			end)
			-- The masks, turning over their stands.
			for _, id in Temple.IDS do
				local at = Temple.SPOTS[id]
				local mm = Instance.new("Model")
				mm.Name = `Mask_{id}`
				local base = CFrame.new(at.x, at.y + 1.2, at.z) -- (clear of its stand's plate as it bobs)
				local list = parts(Temple.maskPieces(id), base, mm)
				sparkle(list[1], Temple.MASKS[id].colour)
				mm.Parent = m
				masks[id] = { model = mm, base = base, parts = list }
				local p = prompt(anchor(m, "MaskSpot", at.x, at.y, at.z), "Take the mask", Temple.MASKS[id].name, 9)
				p.Triggered:Connect(function()
					if event then
						event:FireServer("take", id)
					end
				end)
				prompts[`take:{id}`] = p
			end
			-- Behind the falls, and back out.
			local fp = Temple.FALLS_PROMPT
			prompt(anchor(m, "FallsWay", fp.x, fp.y, fp.z), "Step behind the falls", "Waterfall", 12).Triggered:Connect(function()
				move(Temple.CAVE_ARRIVE, "#e8f6fb")
			end)
			local ce = Temple.CAVE_EXIT
			prompt(anchor(m, "CaveWay", ce.x, ce.y, ce.z), "Step out", "Waterfall", 12).Triggered:Connect(function()
				move(Temple.FALLS_OUT, "#e8f6fb")
			end)
			-- Lighthouse Point: up to the gallery and back down.
			local ld = Temple.LIGHT_DOOR
			prompt(anchor(m, "LightDoor", ld.x, ld.y, ld.z), "Climb up", "Lighthouse", 10).Triggered:Connect(function()
				move(Temple.LIGHT_TOP, "#000000", "Up the spiral stairs... what a view! 🗼")
			end)
			local lt = Temple.LIGHT_DOWN
			prompt(anchor(m, "LightDown", lt.x, lt.y, lt.z), "Climb down", "Lighthouse", 8).Triggered:Connect(function()
				move(Temple.LIGHT_FOOT, "#000000")
			end)
			-- Old Margaret's wreck: row out from the beach, and back.
			local rb = Temple.ROW_BEACH
			prompt(anchor(m, "RowOut", rb.x, rb.y + 1.5, rb.z), "Row out", "Old Margaret's wreck", 10).Triggered:Connect(function()
				move(Temple.ROW_ARRIVE, "#e8f6fb", "Row, row... aboard Old Margaret! 🚣")
			end)
			local rk = Temple.ROW_BACK
			prompt(anchor(m, "RowBack", rk.x, rk.y, rk.z), "Row back", "Rowboat", 9).Triggered:Connect(function()
				move(Temple.ROW_SHORE, "#e8f6fb")
			end)
			-- The altar: its pedestals' masks (shown as they're set), and its prompt.
			local A = Temple.ALTAR
			local c, sn = math.cos(A.yaw), math.sin(A.yaw)
			for k, id in Temple.ORDER do
				local u, v = -4.5 + (k - 1) * 3, -1.4
				local x, z = A.x + u * c + v * sn, A.z - u * sn + v * c
				local frame = CFrame.new(x, A.y + 2.1 + 2.5 + 1.5, z) * CFrame.Angles(0, A.yaw, 0)
				local list = parts(Temple.maskPieces(id), frame, m)
				for _, part in list do
					part.Transparency = 1
				end
				pedestals[k] = list
			end
			local ap = prompt(anchor(m, "Altar", A.x, A.y + 4, A.z), "Set the masks", "Sun Altar", 12)
			ap.Triggered:Connect(function()
				local s = state()
				if Temple.count(s) == 0 then
					toast("Four pedestals, each the size of a face. Masks? 🗿")
					sfx("error")
					return
				end
				local popups = script.Parent:FindFirstChild("Popups")
				local card = popups and popups:FindFirstChild("TempleAltar")
				if card then
					(require(card :: any) :: any).open(event)
				end
			end)
			prompts.altar = ap
			-- The Sun Door: the gold seal over it, the glow once it's open, and its prompt.
			local D = Temple.DOOR
			local dframe = CFrame.new(D.x, D.y, D.z) * CFrame.Angles(0, D.yaw, 0)
			local sealPieces = {
				{ n = "Seal", s = "Cylinder", u = 0, y = 3.6, v = 4.3, w = 0.5, h = 6.2, d = 6.2, c = "#e0a92a", m = "Metal", ry = math.pi / 2 },
				{ n = "SealFace", s = "Cylinder", u = 0, y = 3.6, v = 4.6, w = 0.2, h = 3.6, d = 3.6, c = "#ffd84a", m = "Neon", ry = math.pi / 2 },
			}
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				table.insert(sealPieces, { n = "SealRay", s = "Block", u = math.sin(a) * 2.4, y = 3.6 + math.cos(a) * 2.4, v = 4.6, w = 0.4, h = 1, d = 0.2, c = "#b07e14", m = "Metal", rz = -a })
			end
			seal = parts(sealPieces, dframe, m)
			for _, part in seal do
				part.CanCollide = true
			end
			doorGlow = parts({
				{ n = "DoorGlow", s = "Cylinder", u = 0, y = 3.6, v = 3.6, w = 0.2, h = 5.6, d = 5.6, c = "#ff8a2f", m = "Neon", ry = math.pi / 2, t = 0.25, light = { range = 18, brightness = 2, colour = "#ff8a2f" } },
			}, dframe, m)
			local dp = Temple.DOOR_PROMPT
			local doorP = prompt(anchor(m, "SunDoor", dp.x, dp.y, dp.z), "Sealed", "Sun Door", 12)
			doorP.Triggered:Connect(function()
				local s, done = state()
				if s.open or done then
					move(Temple.backTo(1), "#2a0f06", "Down into Mount Ember... mind the lava! 🌋")
				else
					toast("Sealed by a golden sun. The altar up on the rim must open it ☀️")
					sfx("error")
				end
			end)
			prompts.door = doorP
			-- Out of the vault, back up on the rim.
			local ve = Temple.VAULT_EXIT
			prompt(anchor(m, "VaultWay", ve.x, ve.y, ve.z), "Climb out", "Sun Vault", 10).Triggered:Connect(function()
				move(Temple.RIM_OUT, "#2a0f06")
			end)
			-- The shaft's crumbling ledges.
			for i, h in Temple.COURSE do
				if h.kind == "crumble" then
					local list: { any } = {}
					Temple.hopPieces(list, 0, 0, h, i)
					local made = {}
					for _, part in parts(list, CFrame.identity, m) do
						table.insert(made, { part = part, cf = part.CFrame, t = part.Transparency, solid = part.CanCollide })
					end
					crumbleParts[i] = made
				end
			end
			-- The vault's chest, shut and open.
			local C = Temple.CHEST
			local W = Temple.VAULT
			local cframe = CFrame.new(C.x, W.y + 0.8, C.z) * CFrame.Angles(0, W.yaw, 0)
			chest.shut = parts({
				{ n = "Chest", s = "Block", u = 0, y = 0.9, v = 0, w = 3.4, h = 1.8, d = 2.2, c = "#7a4a22", m = "WoodPlanks" },
				{ n = "ChestLid", s = "Block", u = 0, y = 2.05, v = 0, w = 3.5, h = 0.6, d = 2.3, c = "#8a5a2a", m = "WoodPlanks" },
				{ n = "ChestBand", s = "Block", u = 0, y = 1.2, v = 0, w = 3.6, h = 0.3, d = 2.4, c = "#e0a92a", m = "Metal" },
				{ n = "ChestLock", s = "Block", u = 0, y = 1.6, v = -1.2, w = 0.6, h = 0.7, d = 0.2, c = "#ffd84a", m = "Metal" },
			}, cframe, m)
			chest.open = parts({
				{ n = "Chest", s = "Block", u = 0, y = 0.9, v = 0, w = 3.4, h = 1.8, d = 2.2, c = "#7a4a22", m = "WoodPlanks" },
				{ n = "ChestGold", s = "Egg", u = 0, y = 1.9, v = 0, w = 3, h = 0.9, d = 1.8, c = "#ffd84a", m = "Neon", light = { range = 14, brightness = 2, colour = "#ffcf6e" } },
				{ n = "ChestLid", s = "Block", u = 0, y = 2.6, v = 1.2, w = 3.5, h = 2.3, d = 0.6, c = "#8a5a2a", m = "WoodPlanks", rx = -0.3 },
			}, cframe, m)
			showCar(m)
			built = true
			building = false
			refresh()
		end

		local function clear()
			if folder then
				folder:Destroy()
			end
			folder, built, car, kimo = nil, false, nil, nil
			table.clear(masks)
			table.clear(pedestals)
			table.clear(prompts)
			table.clear(crumbleParts)
			seal, doorGlow = {}, {}
			chest = { shut = {}, open = {} }
		end

		if event then
			event.OnClientEvent:Connect(function(action: string, id: string, result: string)
				if action == "take" and result == "took" then
					local s = state()
					local mask = Temple.MASKS[id]
					toast(`The {mask.name}! {mask.icon} ({Temple.count(s)}/4)`)
					sfx("sparkle")
					-- (Up off its stand in a little flourish before it goes.)
					local mm = masks[id]
					if mm then
						for _, part in mm.parts do
							TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Transparency = 1, CFrame = part.CFrame + Vector3.new(0, 3, 0) }):Play()
						end
					end
					task.delay(0.55, refresh)
					return
				elseif action == "place" and result == "open" then
					toast("The Sun Door below has opened! ☀️")
				end
				refresh()
			end)
		end
		player:GetAttributeChangedSignal("Temple"):Connect(refresh)
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)

		-- Each frame: the masks turn and bob, Kimo breathes, the crumbling ledges do their thing.
		local SHAKE, GONE, BACK = 0.8, 1.3, 4.5
		local crumbling: { [number]: number } = {}
		local spin = 0
		RunService.Heartbeat:Connect(function(dt)
			if not built then
				return
			end
			spin += dt
			for id, mm in masks do
				if mm.model.Parent then
					local face = Temple.SPOTS[id].face
					local turn = if face then face + math.sin(spin * 0.8) * 0.35 else spin * 0.9
					local cf = mm.base * CFrame.new(0, math.sin(spin * 1.6 + #id) * 0.25, 0) * CFrame.Angles(0, turn, 0)
					mm.model:PivotTo(cf)
				end
			end
			if kimo then
				pcall(QuestFolk.update, kimo, spin, nil)
			end
			for i, t in crumbling do
				local before = t
				t += dt
				crumbling[i] = t
				local list = crumbleParts[i] or {}
				if t < SHAKE then
					local j = 0.08 + t * 0.2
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
						q.part.CFrame = q.cf * CFrame.new(0, -k * k * 12, 0) * CFrame.Angles(k * 0.3, 0, k * 0.2)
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
		end)

		-- The shaft: checkpoints, a ledge starting to crumble when stood on, and soft falls.
		local check = 1
		local falling = false
		local airTop: number? = nil
		local function over(h: any, p: Vector3, margin: number): boolean
			local up = p.Y - h.y
			if up <= 0 or up >= 5.5 then
				return false
			end
			local dx, dz = p.X - h.x, p.Z - h.z
			local c, s = math.cos(h.yaw), math.sin(h.yaw)
			local lx, lz = c * dx - s * dz, s * dx + c * dz
			return math.abs(lx) < h.w / 2 + margin and math.abs(lz) < h.d / 2 + margin
		end
		local function fallBack(words: string)
			local character = player.Character
			if falling or not character then
				return
			end
			falling = true
			airTop = nil
			task.spawn(function()
				local f = flash("#2a0f06", 0.25)
				task.wait(0.3)
				local to = Temple.backTo(check)
				if character.Parent then
					CheckpointWarp.place(character, CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw, 0))
				end
				toast(words)
				task.wait(0.3)
				unflash(f)
				falling = false
			end)
		end
		RunService.Heartbeat:Connect(function()
			if not built or falling then
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (root and humanoid) or humanoid.Health <= 0 then
				return
			end
			local p = root.Position
			if not Temple.inShaft(p.X, p.Y, p.Z) then
				airTop = nil
				return
			end
			if Temple.inLava(p.X, p.Y, p.Z) then
				sfx("error")
				fallBack(if check > 1 then "Too hot! Back to the checkpoint 🔥" else "Too hot! Back to the top 🔥")
				return
			end
			local inAir = humanoid.FloorMaterial == Enum.Material.Air
			if inAir then
				airTop = math.max(airTop or p.Y, p.Y)
			elseif airTop then
				local drop = airTop - p.Y
				airTop = nil
				if drop > FALL then
					sfx("error")
					fallBack(if check > 1 then "Whoa! Back to the checkpoint" else "Whoa! Back to the top")
					return
				end
			end
			for i, h in Temple.COURSE do
				if h.kind == "check" and i > check and over(h, p, 0.5) then
					check = i
					toast("Checkpoint! ✓")
					sfx("sparkle")
				elseif h.kind == "crumble" and not crumbling[i] and over(h, p, 0.8) then
					crumbling[i] = 0
					sfx("step")
				end
			end
		end)
		player.CharacterAdded:Connect(function()
			falling = false
			airTop = nil
		end)

		-- Near enough: build (and clear well away); indoors: the light, the banners.
		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local where: string? = nil
		-- The shaft's lava and lit cracks shine through the vault's walls (these lights cast no
		-- shadows) and turned it all yellow: turned down while you're in there.
		local SHAFT_LIT = { ShaftLava = true, WallCrack = true, Lavafall = true, CheckGlyph = true }
		local dimmed = false
		local function setLight(l: PointLight, to: number)
			if math.abs(l.Brightness - to) > 0.02 then
				TweenService:Create(l, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { Brightness = to }):Play()
			end
		end
		-- (Asked again all the while you're there: the shaft streams in through client/Farmland, and
		-- client/FadeIn brings its lights up to full over a second.)
		local function setShaft(share: number)
			for _, d in CollectionService:GetTagged("PlaceLight") do
				local at = d.Parent
				local full = d:GetAttribute("Full")
				if d:IsA("PointLight") and at and SHAFT_LIT[at.Name] and typeof(full) == "number" then
					setLight(d, full * share)
				end
			end
		end
		local greeted: { [string]: boolean } = {}
		local wait = 0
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
			local inside = Temple.inside(p.X, p.Y, p.Z)
			if inside or Temple.near(p.X, p.Z, NEAR) then
				if not built and not building then
					task.spawn(build)
				end
			elseif folder and not Temple.near(p.X, p.Z, NEAR + DROP) then
				clear()
			end
			local now = if Temple.inCave(p.X, p.Y, p.Z) then "cave" elseif Temple.inVault(p.X, p.Y, p.Z) then "vault" elseif Temple.inShaft(p.X, p.Y, p.Z) then "shaft" else nil
			if now == "vault" then
				dimmed = true
				setShaft(0.12)
			elseif dimmed then
				dimmed = false
				setShaft(1)
			end
			if now ~= where then
				where = now
				DayNight.setIndoor(if now == "cave" then CAVE_LIGHT elseif now == "vault" then VAULT_LIGHT elseif now then SHAFT_LIGHT else nil)
				-- (Left the shaft: the climb starts over next time.)
				if now == nil and not falling then
					check = 1
				end
				if now and not greeted[now] and banner and type(banner.show) == "function" then
					greeted[now] = true
					if now == "cave" then
						pcall(banner.show, "Smugglers' Cave", "Behind Emerald Falls", "🏴‍☠️", true)
					elseif now == "shaft" then
						pcall(banner.show, "The Ember Shaft", "Inside Mount Ember", "🌋", true)
					else
						pcall(banner.show, "The Sun Vault", "The Temple of the Sun", "☀️", true)
					end
				end
			end
		end)
	end)
end

return ClientTemple
