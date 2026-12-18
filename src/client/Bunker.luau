--!strict
-- Bunker 9 on this player's screen (shared/Bunker lays it out; shared/SideQuests "bunker" is the
-- secret; server/Bunker checks everything done and pays). Built on this client only:
--
--   - the three radio masts on their hills: their plain shape from far off (a landmark), the
--     whole lattice, the hut and its loudspeaker close; the red warning lamps blinking; and on the
--     air at each one's hour, its code read out (a caption over the loudspeaker, soft pips);
--   - Gull Island: the boathouse, its hatch (open once the codes are in), the island's things;
--   - the bunker under it, near the island: three levels and the silo, their lamps (red while
--     the power's off, white once it's on: Level 3 and the silo once the wiring's fixed), the doors
--     opening as each is done, the generator turning, the silo's beacon, the Iron Curtain;
--   - the ladder down from the hatch and back up (a fade: the bunker is deep under the lake), the
--     fuel cans, the generator and the launch keys (prompts here; the code dials and the wiring
--     board are client/Popups/Bunker's cards);
--   - inside: the bunker's own dim light (DayNight's indoor light), the arrival banner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bk = require(Shared:WaitForChild("Bunker")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local TownTrees = require(script.Parent.TownTrees) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any
local DayNight = require(script.Parent.DayNight) :: any

local Bunker = {}

local BUDGET = 220 -- parts built a frame
local QUEST = "bunker"
local HALF_PI = math.pi / 2

-- The bunker's own light: before the power, dark with a red cast; after, cold and grey.
local DARK_LOOK = { ambient = Color3.fromHex("#2a1c1a"), brightness = 0, exposure = -0.25, bloom = 0.8, threshold = 1.2, saturation = -0.1, contrast = 0.2, fog = Color3.fromHex("#0a0606"), fogStart = 20, fogEnd = 120 }
local LIT_LOOK = { ambient = Color3.fromHex("#3a3f3c"), brightness = 0, exposure = -0.1, bloom = 0.6, threshold = 1.3, saturation = -0.12, contrast = 0.14, fog = Color3.fromHex("#0c0f0e"), fogStart = 40, fogEnd = 220 }

local player = Players.LocalPlayer

-- ---------------------------------------------------------------------------------------------
-- Little helpers.

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4.5, function()
		Motion.out(t)
	end)
end
Bunker._toast = toast

local function sfx(name: string, volume: number?)
	pcall(function()
		if volume then
			Sfx.play(name, { volume = volume })
		else
			local f = Sfx[name]
			if type(f) == "function" then
				f()
			end
		end
	end)
end

local function fade(time: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BunkerFade"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(time or 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
local function unfade(f: Frame?)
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

local function progress(): number
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)[QUEST] or 0
end
local function has(key: string): boolean
	return Bk.has(player:GetAttribute("Bunker"), key)
end

-- A prompt on an unseen anchor at world (x, y, z).
local function prompt(folder: Instance, name: string, at: Vector3, action: string, object: string, dist: number?): ProximityPrompt
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.Position = at
	a.Parent = folder
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = dist or 8
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = a
	return p
end

-- Parts built from pieces into a model, a budget a frame, remembering the tagged ones.
type Built = { model: Model, tagged: { [string]: { BasePart } }, base: { [BasePart]: CFrame }, redo: boolean, done: boolean }
local function builder(name: string, parent: Instance, frame: CFrame): Built
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return { model = m, tagged = {}, base = {}, redo = false, done = false }
end
local function make(b: Built, p: any, frame: CFrame)
	if p.s == "Model" then
		local tree = TownTrees.build(p.tree, p.sc, { solid = true, shadow = true })
		if tree then
			tree:PivotTo(frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0))
			tree.Parent = b.model
		else
			b.redo = true
		end
		return
	end
	local part = Farmland.make(p, frame) :: BasePart
	if p.light then
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex(p.light.colour)
		l.Range = p.light.range
		l.Brightness = p.light.brightness
		l.Shadows = false
		l.Parent = part
	end
	if p.tag then
		b.tagged[p.tag] = b.tagged[p.tag] or {}
		table.insert(b.tagged[p.tag], part)
		b.base[part] = part.CFrame
	end
	part.Parent = b.model
end
local function fill(b: Built, list: { any }, frame: CFrame, still: () -> boolean): boolean
	for i, p in list do
		if not still() then
			return false
		end
		make(b, p, frame)
		if i % BUDGET == 0 then
			task.wait()
		end
	end
	b.done = true
	return true
end

-- ---------------------------------------------------------------------------------------------

function Bunker.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local low = Detail.low()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", math.huge)
		local event = remotes:WaitForChild("Bunker", math.huge) :: RemoteEvent

		local root = Instance.new("Folder")
		root.Name = "Bunker9"
		root.Parent = workspace
		local prompts = Instance.new("Folder")
		prompts.Name = "BunkerPrompts"
		prompts.Parent = workspace
		local IX, IZ = Bk.ISLAND.x, Bk.ISLAND.z
		local frame = CFrame.new(IX, 0, IZ)

		-- ---- The masts ------------------------------------------------------------------------
		type MastState = { k: number, spot: any, frame: CFrame, far: Built?, near: Built?, fine: Built?, pieces: { any }?, caption: BillboardGui?, airShown: boolean }
		local masts: { MastState } = {}
		for k, s in Bk.mastSpots() do
			local f = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
			table.insert(masts, { k = k, spot = s, frame = f, airShown = false })
		end
		local function mastPieces(ms: MastState): { any }
			if not ms.pieces then
				-- (Its things stand on the hill's own ground: heights over the spot.)
				local f = ms.frame
				ms.pieces = Bk.mastPieces(ms.k, function(u: number, v: number): number
					local w = f * CFrame.new(u, 0, v)
					return Landscape.sample(w.X, w.Z).h - ms.spot.y
				end)
			end
			return ms.pieces :: { any }
		end
		local function mastTier(ms: MastState, tier: string, on: boolean)
			local key = if tier == "far" then "far" elseif tier == "near" then "near" else "fine"
			local cur = (ms :: any)[key] :: Built?
			if on and not cur then
				local b = builder(`Mast{ms.k}_{tier}`, root, ms.frame)
				;(ms :: any)[key] = b
				local list = {}
				for _, p in mastPieces(ms) do
					-- (far: the plain shapes, "far" ones and the stand-ins only seen from afar, "faronly";
					-- near: everything but the fine detail and those stand-ins.)
					if (tier == "far" and (p.tier == "far" or p.tier == "faronly")) or (tier == "near" and p.tier ~= "fine" and p.tier ~= "faronly") or (tier == "fine" and p.tier == "fine") then
						table.insert(list, p)
					end
				end
				task.spawn(fill, b, list, ms.frame, function()
					return (ms :: any)[key] == b
				end)
			elseif not on and cur then
				cur.model:Destroy()
				;(ms :: any)[key] = nil
				if tier == "near" and ms.caption then
					ms.caption:Destroy()
					ms.caption = nil
				end
			end
		end

		-- The broadcast's caption over a mast's loudspeaker.
		local function caption(ms: MastState, on: boolean, text: string?)
			if on and not ms.caption and ms.near and ms.near.done then
				local horn = (ms.near.tagged.horn or {})[1]
				if not horn then
					return
				end
				local b = Instance.new("BillboardGui")
				b.Name = "Broadcast"
				b.Size = UDim2.fromOffset(330, 70)
				b.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
				b.MaxDistance = 160
				b.LightInfluence = 0
				b.AlwaysOnTop = false
				b.Adornee = horn
				b.Parent = horn
				Ui.text({ Name = "Words", Text = "", TextSize = 30, Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromHex("#9dffb0"), Stroke = 3, StrokeColor = Color3.fromHex("#06130a"), Parent = b })
				ms.caption = b
			elseif not on and ms.caption then
				ms.caption:Destroy()
				ms.caption = nil
			end
			if ms.caption and text then
				local l = ms.caption:FindFirstChild("Words") :: TextLabel?
				if l then
					l.Text = text
				end
			end
		end

		-- ---- The island and the bunker -------------------------------------------------------
		local islandList, islandFine = {}, {}
		for _, p in Bk.islandPieces() do
			if p.tier == "fine" then
				table.insert(islandFine, p)
			else
				table.insert(islandList, p)
			end
		end
		local bunkerList, bunkerFine = {}, {}
		for _, p in Bk.pieces() do
			if p.tier == "fine" then
				table.insert(bunkerFine, p)
			else
				table.insert(bunkerList, p)
			end
		end
		local island: Built? = nil
		local islandF: Built? = nil
		local inside: Built? = nil
		local insideF: Built? = nil
		local car: Model? = nil
		local refresh: () -> () = function() end

		local function makeCar(parent: Instance): Model?
			local made: Model? = nil
			local ok, err = pcall(function()
				local Kit = require(script.Parent.ArcadeKit) :: any
				local probe = Kit.library("Cars", Bk.CAR)
				local model = if probe then Bk.CAR else "stretch"
				if probe then
					probe:Destroy()
				end
				local m = Kit.car({ model = model, color = "#2e3430" }, 2.4, 1.15, parent)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
					end
				end
				m:PivotTo(CFrame.new(IX + Bk.CAR_AT.u, Bk.CAR_AT.y + 0.5, IZ + Bk.CAR_AT.v) * CFrame.Angles(0, HALF_PI, 0))
				made = m
			end)
			if not ok then
				warn("Bunker: the Iron Curtain:", err)
			end
			return made
		end

		-- What's been shown done (cleared when parts are built again, so they're set afresh).
		local shown: { [string]: boolean } = {}
		local function resetShown()
			table.clear(shown)
		end

		local function buildIsland(on: boolean, fine: boolean)
			if on and not island then
				local b = builder("GullIsland", root, frame)
				island = b
				task.spawn(function()
					if fill(b, islandList, frame, function()
						return island == b
					end) then
						resetShown()
						refresh()
					end
				end)
			elseif not on and island then
				island.model:Destroy()
				island = nil
			end
			if on and fine and not islandF and not low then
				local b = builder("GullIslandFine", root, frame)
				islandF = b
				task.spawn(function()
					if fill(b, islandFine, frame, function()
						return islandF == b
					end) then
						resetShown()
						refresh()
					end
				end)
			elseif (not on or not fine) and islandF then
				islandF.model:Destroy()
				islandF = nil
			end
		end
		local function buildInside(on: boolean, fine: boolean)
			if on and not inside then
				local b = builder("Bunker", root, frame)
				inside = b
				task.spawn(function()
					if fill(b, bunkerList, frame, function()
						return inside == b
					end) then
						car = makeCar(b.model)
						resetShown()
						refresh()
					end
				end)
			elseif not on and inside then
				inside.model:Destroy()
				inside = nil
				car = nil
			end
			if on and fine and not insideF and not low and inside and inside.done then
				local b = builder("BunkerFine", root, frame)
				insideF = b
				task.spawn(function()
					if fill(b, bunkerFine, frame, function()
						return insideF == b
					end) then
						resetShown()
						refresh()
					end
				end)
			elseif (not on or not fine) and insideF then
				insideF.model:Destroy()
				insideF = nil
			end
		end
		local function tagged(tag: string): { BasePart }
			local out = {}
			for _, b in { island, islandF, inside, insideF } do
				if b then
					for _, p in ((b :: Built).tagged[tag] or {}) :: { BasePart } do
						table.insert(out, p)
					end
				end
			end
			return out
		end
		local function baseOf(part: BasePart): CFrame?
			for _, b in { island, islandF, inside, insideF } do
				if b and (b :: Built).base[part] then
					return (b :: Built).base[part]
				end
			end
			return nil
		end

		-- ---- What's done: lamps, doors, the hatch ------------------------------------------------
		local function slide(tag: string, open: boolean, offset: Vector3, time: number)
			for _, part in tagged(tag) do
				local b = baseOf(part)
				if b then
					local goal = if open then b + offset else b
					if time > 0 then
						TweenService:Create(part, TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = goal }):Play()
					else
						part.CFrame = goal
					end
				end
			end
		end
		local function setLamps(f: number, on: boolean)
			for _, part in tagged(`lamp:{f}`) do
				part.Color = if on then Color3.fromHex("#f4f8ff") else Color3.fromHex("#3a3d40")
				part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				local l = part:FindFirstChildOfClass("PointLight")
				if l then
					l.Enabled = on
				end
			end
			for _, part in tagged(`red:{f}`) do
				part.Color = if on then Color3.fromHex("#5a1010") else Color3.fromHex("#ff3b2a")
				part.Material = if on then Enum.Material.SmoothPlastic else Enum.Material.Neon
				local l = part:FindFirstChildOfClass("PointLight")
				if l then
					l.Enabled = not on
				end
			end
		end
		local function doorLight(id: string, open: boolean)
			for _, part in tagged(`doorlight:{id}`) do
				part.Color = if open then Color3.fromHex("#5dff7a") else Color3.fromHex("#ff3b2a")
			end
		end
		local function change(key: string, now: boolean, act: (boolean, boolean) -> ())
			-- (act(on, instantly): instantly the first time it's shown, once it's built.)
			local first = shown[key] == nil
			if shown[key] ~= now then
				shown[key] = now
				act(now, first)
			end
		end
		refresh = function()
			local hatch = has(Bk.HATCH_KEY)
			local power = has(Bk.POWER_KEY)
			local wired = has(Bk.WIRED_KEY)
			local cmd = has(Bk.CMD_KEY)
			local siloOpen = has(Bk.SILO_KEY)
			if island and island.done then
				change("hatch", hatch, function(on: boolean, instant: boolean)
					for _, part in tagged("hatch") do
						local b = baseOf(part)
						if b then
							-- (Swung up on its hinge at the hatch's -u side.)
							local hinge = CFrame.new(IX + Bk.HATCH.u - 1.7, b.Y, IZ + Bk.HATCH.v)
							local goal = if on then hinge * CFrame.Angles(0, 0, 1.75) * hinge:ToObjectSpace(b) else b
							if instant then
								part.CFrame = goal
							else
								TweenService:Create(part, TweenInfo.new(1.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = goal }):Play()
							end
							part.CanCollide = not on and part.Name == "HatchLid"
						end
					end
					for _, part in tagged("shaft") do
						part.Transparency = if on then 0 else 1
					end
					if on and not instant then
						sfx("unlock")
					end
				end)
			end
			if inside and inside.done then
				change("lamps1", power, function(on: boolean)
					setLamps(1, on)
					setLamps(2, on)
				end)
				change("lamps3", wired, function(on: boolean)
					setLamps(3, on)
					for _, part in tagged("flood") do
						local l = part:FindFirstChildOfClass("PointLight")
						if l then
							l.Enabled = on
						end
						part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
						part.Color = if on then Color3.fromHex("#fff2d6") else Color3.fromHex("#3a3d40")
					end
				end)
				change("stair", power, function(on: boolean, instant: boolean)
					slide("door:stair", on, Vector3.new(0, 0, 4.2), if instant then 0 else 1.2)
					doorLight("stair", on)
					for _, part in tagged("door:stair") do
						part.CanCollide = not on
					end
					for _, part in tagged("genlight") do
						part.Color = if on then Color3.fromHex("#5dff7a") else Color3.fromHex("#5a1010")
						part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
					end
					for _, part in tagged("starter") do
						local b = baseOf(part)
						if b then
							part.CFrame = if on then b * CFrame.new(0, -0.6, 0) else b
						end
					end
					for _, part in tagged("needle") do
						local b = baseOf(part)
						if b then
							part.CFrame = if on or has(Bk.FUEL_KEY) then b * CFrame.Angles(0, 0, -0.9) else b * CFrame.Angles(0, 0, 0.9)
						end
					end
					for _, part in tagged("smoke") do
						local e = part:FindFirstChildOfClass("ParticleEmitter")
						if on and not e then
							local s = Instance.new("ParticleEmitter")
							s.Texture = "rbxasset://textures/particles/smoke_main.dds"
							s.Color = ColorSequence.new(Color3.fromHex("#6b6b6b"))
							s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
							s.Size = NumberSequence.new(0.6, 2.2)
							s.Rate = 4
							s.Lifetime = NumberRange.new(1.2, 1.8)
							s.Speed = NumberRange.new(0.6, 1.2)
							s.EmissionDirection = Enum.NormalId.Bottom
							s.Parent = part
						elseif not on and e then
							e:Destroy()
						end
					end
				end)
				change("hatch3", wired, function(on: boolean, instant: boolean)
					slide("hatch:3", on, Vector3.new(4.4, 0.25, 0), if instant then 0 else 1.6)
					for _, part in tagged("hatch:3") do
						part.CanCollide = not on
					end
					for _, part in tagged("board") do
						part.Color = if on then Color3.fromHex("#1d4a2a") else Color3.fromHex("#1d2620")
					end
					-- (The cables as the board starts, or as fixed, glowing along the way through.)
					for _, part in tagged("cable0") do
						part.Transparency = if on then 1 else 0
					end
					for _, part in tagged("cable1") do
						part.Transparency = if on then 0 else 1
					end
					for _, part in tagged("outlamp") do
						part.Color = if on then Color3.fromHex("#fff3b0") else Color3.fromHex("#3a4a3a")
						part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
					end
				end)
				change("cmd", cmd, function(on: boolean, instant: boolean)
					slide("door:cmd", on, Vector3.new(0, 0, 5.2), if instant then 0 else 1.4)
					doorLight("cmd", on)
					for _, part in tagged("door:cmd") do
						part.CanCollide = not on
					end
					for _, part in tagged("keyled") do
						part.Color = if on then Color3.fromHex("#5dff7a") else Color3.fromHex("#ff3b2a")
					end
				end)
				change("silo", siloOpen, function(on: boolean, instant: boolean)
					slide("door:silo", on, Vector3.new(0, 0, 5.6), if instant then 0 else 2.4)
					doorLight("silo", on)
					for _, part in tagged("door:silo") do
						if part.Name == "SiloDoor" then
							part.CanCollide = not on
						end
					end
					for _, part in tagged("beacon") do
						part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
						part.Color = if on then Color3.fromHex("#ff3020") else Color3.fromHex("#5a1010")
						local l = part:FindFirstChildOfClass("PointLight")
						if l then
							l.Enabled = on
						end
					end
					for k = 1, 2 do
						for _, part in tagged(`keyled:{k}`) do
							part.Color = if on then Color3.fromHex("#5dff7a") else Color3.fromHex("#5a1010")
							part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
						end
						for _, part in tagged(`key:{k}`) do
							local b = baseOf(part)
							if b then
								part.CFrame = if on then b * CFrame.Angles(0, HALF_PI, 0) else b
							end
						end
					end
					for _, part in tagged("bigscreen") do
						local gui = part:FindFirstChildWhichIsA("SurfaceGui")
						local l = gui and gui:FindFirstChildWhichIsA("TextLabel")
						if l then
							(l :: TextLabel).Text = if on then "LAUNCH" else "DEFCON 1"
						end
					end
				end)
				for k = 1, 2 do
					change(`can{k}`, has(Bk.CAN_KEYS[k]), function(on: boolean)
						for _, part in tagged(`can:{k}`) do
							part.Transparency = if on then 1 else 0
						end
					end)
				end
			end
		end
		player:GetAttributeChangedSignal("Bunker"):Connect(refresh)
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)

		-- ---- The ladder: down from the hatch, up from Level 1 -----------------------------------
		local moving = false
		local function move(to: Vector3, face: Vector3, message: string?)
			if moving then
				return
			end
			local character = player.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (character and rootPart and humanoid) then
				return
			end
			if player:GetAttribute("Driving") == true or humanoid.SeatPart then
				toast("Hop out of the car first 🚶")
				return
			end
			moving = true
			local f = fade(0.35)
			sfx("step")
			task.wait(0.45)
			-- (Held still behind the black till the floor's there.)
			rootPart.Anchored = true
			character:PivotTo(CFrame.lookAt(to + Vector3.new(0, 3, 0), face + Vector3.new(0, 3, 0)))
			rootPart.AssemblyLinearVelocity = Vector3.zero
			rootPart.AssemblyAngularVelocity = Vector3.zero
			local t0 = os.clock()
			while os.clock() - t0 < 6 do
				local underground = to.Y < -50
				if (underground and inside and inside.done) or (not underground and island and island.done) then
					break
				end
				task.wait(0.1)
			end
			task.wait(0.3)
			rootPart.Anchored = false
			unfade(f)
			if message then
				toast(message)
			end
			moving = false
		end

		local hx, hz = Bk.toWorld(Bk.HATCH.u, Bk.HATCH.v)
		local down = prompt(prompts, "HatchDown", Vector3.new(hx, Bk.BOAT.y + 1.5, hz), "Climb down", "Hatch", 9)
		down.Triggered:Connect(function()
			-- (Build the bunker first if it isn't yet: the fade waits for it.)
			buildInside(true, false)
			local dx, dz = Bk.toWorld(Bk.DOWN.u, Bk.DOWN.v)
			local fx, fz = Bk.toWorld(Bk.DOWN.u, Bk.DOWN.v + 10)
			task.spawn(move, Vector3.new(dx, Bk.DOWN.y, dz), Vector3.new(fx, Bk.DOWN.y, fz), if has(Bk.POWER_KEY) then nil else "🔦 No power down here. Find fuel for the generator")
		end)
		local ux, uz = Bk.toWorld(Bk.DOWN.u, -4.4)
		local up = prompt(prompts, "LadderUp", Vector3.new(ux, Bk.Y1 + 3, uz), "Climb up", "Ladder", 8)
		up.Enabled = true
		up.Triggered:Connect(function()
			local tx, tz = Bk.toWorld(Bk.UP.u, Bk.UP.v)
			local fx, fz = Bk.toWorld(Bk.BOAT.u1, 0)
			task.spawn(move, Vector3.new(tx, Bk.UP.y, tz), Vector3.new(fx, Bk.UP.y, fz))
		end)

		-- ---- The fuel cans, the generator, the launch keys ---------------------------------------
		local cans: { ProximityPrompt } = {}
		for k, c in Bk.CANS do
			local x, z = Bk.toWorld(c.u, c.v)
			local p = prompt(prompts, `Can{k}`, Vector3.new(x, c.y + 1.2, z), "Pick up", "Fuel can", 8)
			p.Triggered:Connect(function()
				event:FireServer("take", k)
			end)
			cans[k] = p
		end
		local gx, gz = Bk.toWorld(Bk.GEN.u, Bk.GEN.v - 1.5)
		local pour = prompt(prompts, "GenPour", Vector3.new(gx - 1.6, Bk.Y1 + 3, gz), "Pour in the fuel", "Generator", 9)
		pour.Triggered:Connect(function()
			event:FireServer("pour")
		end)
		local pull = prompt(prompts, "GenStart", Vector3.new(gx + 1.6, Bk.Y1 + 3, gz), "Pull the starter", "Generator", 9)
		pull.Triggered:Connect(function()
			event:FireServer("start")
		end)
		local keys: { ProximityPrompt } = {}
		for k, kk in Bk.KEYS do
			local x, z = Bk.toWorld(kk.u, kk.v - 0.9)
			local p = prompt(prompts, `Key{k}`, Vector3.new(x, kk.y + 3.6, z), "Turn the key", if k == 1 then "Key one" else "Key two", 7)
			p.Triggered:Connect(function()
				event:FireServer("key", k)
			end)
			keys[k] = p
		end
		local keyUntil: { [number]: number } = {}

		local function updatePrompts()
			local s = progress()
			local hatch = has(Bk.HATCH_KEY)
			down.Enabled = hatch and s >= 5
			for k, p in cans do
				p.Enabled = s == 6 and not has(Bk.CAN_KEYS[k])
			end
			local fuel = has(Bk.FUEL_KEY)
			pour.Enabled = s == 6 and not fuel
			pull.Enabled = s == 6 and fuel and not has(Bk.POWER_KEY)
			for k, p in keys do
				p.Enabled = s == 9 and has(Bk.CMD_KEY) and not has(Bk.SILO_KEY) and os.clock() > (keyUntil[k] or 0)
			end
		end
		player:GetAttributeChangedSignal("Bunker"):Connect(updatePrompts)
		player:GetAttributeChangedSignal("SideQuests"):Connect(updatePrompts)
		updatePrompts()

		-- The server's answers.
		local turnedAt: { [number]: number } = {}
		event.OnClientEvent:Connect(function(action: string, ok: boolean, extra: any)
			if action == "heard" and type(extra) == "number" then
				local m = Bk.MASTS[extra]
				if m then
					sfx("notify")
					toast(`📝 Noted: {m.name}'s code is {Bk.codeText(extra)}`)
				end
			elseif action == "take" and ok then
				sfx("equip")
				local n = (if has(Bk.CAN_KEYS[1]) then 1 else 0) + (if has(Bk.CAN_KEYS[2]) then 1 else 0)
				toast(if n >= 1 then "⛽ Both fuel cans! Pour them into the generator" else "⛽ A fuel can! There's another somewhere on this level")
			elseif action == "pour" then
				if ok then
					sfx("click")
					toast("⛽ Glug glug... the tank's full. Now pull the starter")
				elseif extra == "cans" then
					toast("⛽ The tank's empty. Find two fuel cans on this level")
				end
			elseif action == "start" and ok then
				sfx("start")
				toast("⚡ The generator roars into life! The lights are on")
			elseif action == "key" and ok then
				sfx("click")
				if extra == "one" then
					-- (Which key: the nearer one to where the player stands.)
					local character = player.Character
					local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local k = 1
					if rootPart then
						local a, _ = Bk.toLocal(rootPart.Position.X, rootPart.Position.Z)
						k = if math.abs(a - Bk.KEYS[2].u) < math.abs(a - Bk.KEYS[1].u) then 2 else 1
					end
					turnedAt[k] = os.clock()
					keyUntil[k] = os.clock() + Bk.KEY_WINDOW
					for _, part in tagged(`key:{k}`) do
						local b = baseOf(part)
						if b then
							part.CFrame = b * CFrame.Angles(0, HALF_PI, 0)
						end
					end
					for _, part in tagged(`keyled:{k}`) do
						part.Color = Color3.fromHex("#ffd24a")
						part.Material = Enum.Material.Neon
					end
					toast(`🔑 {if k == 1 then "Key one" else "Key two"} turned! Quick, the other key: {Bk.KEY_WINDOW} seconds`)
					updatePrompts()
					task.delay(Bk.KEY_WINDOW, function()
						if not has(Bk.SILO_KEY) and turnedAt[k] and os.clock() - turnedAt[k] >= Bk.KEY_WINDOW - 0.05 then
							for _, part in tagged(`key:{k}`) do
								local b = baseOf(part)
								if b then
									part.CFrame = b
								end
							end
							for _, part in tagged(`keyled:{k}`) do
								part.Color = Color3.fromHex("#5a1010")
								part.Material = Enum.Material.SmoothPlastic
							end
							toast("🔑 Too slow! The key springs back. Try again")
						end
						updatePrompts()
					end)
				elseif extra == "both" then
					sfx("unlock")
					toast("🚨 LAUNCH AUTHORISED. The silo door is opening!")
				end
			end
		end)

		-- ---- Every frame: blinking lamps, the broadcasts, the generator, the beacon ----------------
		RunService.Heartbeat:Connect(function()
			local t = os.clock()
			local blink = (t % 1.6) < 0.8
			for _, ms in masts do
				for _, b in { ms.far, ms.near } do
					if b then
						for _, part in ((b :: Built).tagged.blink or {}) :: { BasePart } do
							part.Color = if blink then Color3.fromHex("#ff2a1a") else Color3.fromHex("#4a0d08")
						end
					end
				end
			end
			if inside and inside.done then
				if shown.stair then
					for _, part in tagged("flywheel") do
						local b = baseOf(part)
						if b then
							part.CFrame = b * CFrame.Angles((t * 9) % (math.pi * 2), 0, 0)
						end
					end
				end
				if shown.silo then
					for _, part in tagged("beacon") do
						local b = baseOf(part)
						if b then
							part.CFrame = b * CFrame.Angles((t * 4) % (math.pi * 2), 0, 0)
						end
						local l = part:FindFirstChildOfClass("PointLight")
						if l then
							l.Brightness = 0.8 + 0.8 * math.abs(math.sin(t * 4))
						end
					end
				end
			end
			if car then
				-- (Turning slowly on its pad, as the missile's lift would have.)
				local spin = (t * 0.15) % (math.pi * 2)
				car:PivotTo(CFrame.new(IX + Bk.CAR_AT.u, Bk.CAR_AT.y + 0.5, IZ + Bk.CAR_AT.v) * CFrame.Angles(0, spin, 0))
			end
		end)

		-- ---- Where the player is: what to build, the broadcasts, the light, the banner ----------
		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local wasInside = false
		local wasLevel: number? = nil
		local warnedAt: { [number]: number } = {}
		local wordAt = 0
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.4
			local character = player.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local p = if rootPart then rootPart.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			-- The island and the bunker.
			local d = Vector2.new(p.X - IX, p.Z - IZ).Magnitude
			local inBunker = Bk.inside(p.X, p.Y, p.Z)
			buildIsland(d < Bk.NEAR + 200, d < Bk.FINE)
			buildInside(d < Bk.NEAR, inBunker or (d < Bk.FINE and p.Y < 0))
			if island and island.done and island.redo then
				-- (A pine left out while the trees' meshes were on their way: build it again.)
				island.model:Destroy()
				island = nil
				resetShown()
			end
			refresh()
			-- The masts.
			local phase = clock.dayPhase(DateTime.now().UnixTimestampMillis)
			for _, ms in masts do
				local md = Vector2.new(p.X - ms.spot.x, p.Z - ms.spot.z).Magnitude
				mastTier(ms, "far", md < Bk.MAST_FAR and md >= Bk.MAST_NEAR)
				mastTier(ms, "near", md < Bk.MAST_NEAR)
				mastTier(ms, "fine", md < 260 and not low)
				local air = Bk.onAir(ms.k, phase)
				local close = md < 160
				if air and close then
					-- The code, read out a figure at a time, over and over.
					local m = Bk.MASTS[ms.k]
					local n = math.floor(os.clock() / 1.4) % 5
					local words = string.split(m.words, "... ")
					local text = if n == 0 then "📻 ...this is " .. string.upper(m.name) .. "..." elseif n <= 3 then "📻 " .. table.concat(words, "... ", 1, n) else "📻 " .. m.words
					caption(ms, true, text)
					if os.clock() - wordAt > 1.4 then
						wordAt = os.clock()
						sfx("tab", 0.25)
					end
				else
					caption(ms, false)
				end
				-- Off the air, on the quest, close by: when it'll be on.
				local s = progress()
				if not air and md < 60 and s >= 2 and s < Quests.DONE and not has(Bk.HEARD[ms.k]) and os.clock() > (warnedAt[ms.k] or 0) then
					warnedAt[ms.k] = os.clock() + 25
					local mins = math.max(1, math.ceil(Bk.minutesUntil(ms.k, phase)))
					toast(`📻 {Bk.MASTS[ms.k].name} is silent. On the air at {string.upper(Bk.MASTS[ms.k].hour)}, in about {mins} min`)
				end
			end
			-- Inside: the bunker's own light, the banner.
			local level = Bk.levelAt(p.X, p.Y, p.Z)
			if level ~= wasLevel then
				wasLevel = level
				if level then
					local lit = if level >= 3 then has(Bk.WIRED_KEY) else has(Bk.POWER_KEY)
					DayNight.setIndoor(if lit then LIT_LOOK else DARK_LOOK)
				elseif DayNight.indoor == LIT_LOOK or DayNight.indoor == DARK_LOOK then
					DayNight.setIndoor(nil)
				end
			elseif level then
				local lit = if level >= 3 then has(Bk.WIRED_KEY) else has(Bk.POWER_KEY)
				local want = if lit then LIT_LOOK else DARK_LOOK
				if DayNight.indoor ~= want then
					DayNight.setIndoor(want)
				end
			end
			if inBunker and not wasInside and banner and type(banner.show) == "function" then
				pcall(banner.show, Bk.NAME, "Civil Defence Station 9, three levels down", "📻", true)
			end
			wasInside = inBunker
		end)
	end)
end

return Bunker
