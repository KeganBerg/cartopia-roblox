--!strict
-- The Skyframe on this player's screen (shared/Skyframe lays it out; shared/SideQuests "skyframe"
-- is the quest; the server checks where players are and pays). Built on this client only:
--
--   - from across the city: the silhouette (the core, the steel frame, the crane);
--   - within a few hundred studs: the whole site, a few hundred parts a frame;
--   - the small stuff (bolts, rungs, clutter, the cab's insides) only on the floors round you,
--     and not on phones or low graphics;
--   - the movers on the server's clock (so everyone sees them alike): the scissor lifts, the
--     beam bundle swinging across on the crane's hook, the goods hoist, and the hoist itself,
--     parked at Floor 12 with its gate shut until you've the key off the foreman's desk;
--   - loose planks that shake and drop away under you, and come back;
--   - checkpoints, and falls: drop more than a few studs below the floor you'd reached and the
--     screen fades, putting you back at it (no dying: the ice cave's rule);
--   - the prompts: the hoist's key switch, the strongbox in the crane's cab, and a ride back down
--     to the yard from the hoist's landings and the cab (Sal's safe on Floor 12 has its own,
--     client/Popups/SkySafe: its door swings open here once the code's right);
--   - the wind on the bare steel (Floors 24 to 40): the flags whip a few seconds before each gust,
--     and a gust shoves anyone out in the open (not by a column or the core) along with it;
--   - the arrival banner the first time you squeeze in through the hoarding.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Sky = require(Shared:WaitForChild("Skyframe")) :: any
local SeasonDress = require(Shared:WaitForChild("SeasonDress")) :: any
local SEASON = (require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).SEASON
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Mixer = require(script.Parent.Sounds.Mixer) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any

local Skyframe = {}

local BUDGET = 260 -- parts built a frame
local CELL = 80 -- the fine detail is built in squares this big, a floor band at a time
local SHAKE, FALL, BACK = 0.9, 1.4, 5 -- a loose plank: shakes, drops, comes back (seconds)
local QUEST = "skyframe"
-- The quest's steps (shared/SideQuests): progress 3 = Sal's note read (the key's in the safe), 4 =
-- the hoist's switched on, DONE = the strongbox is open. The safe's open once the server's set
-- SkySafe (this visit) or the hoist's on.
local HOIST_ON = 4

local player = Players.LocalPlayer

-- ---------------------------------------------------------------------------------------------
-- Pieces into parts.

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

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

-- A welder at work: short bright sparks spraying off and falling.
local function sparks(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparks"
	e.Texture = SPARK
	e.Rate = 14
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.02) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#fff3c0"), Color3.fromHex("#ff8a1a"))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Parent = part
	local l = Instance.new("PointLight")
	l.Color = Color3.fromHex("#9fd0ff")
	l.Range = 8
	l.Brightness = 0.6
	l.Shadows = false
	l.Parent = part
end

local FONTS = {
	hand = Enum.Font.PermanentMarker,
}

local function make(p: any): BasePart
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	elseif p.s == "Truss" then
		local t = Instance.new("TrussPart")
		t.Style = Enum.Style.NoSupports
		part = t
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" or p.s == "Egg" then
			if p.s == "Ball" and math.abs(p.w - p.h) < 0.01 and math.abs(p.w - p.d) < 0.01 then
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
	part.Size = Vector3.new(p.w, p.h, p.d)
	local r = p.r
	part.CFrame = CFrame.new(p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	part.CanQuery = p.solid == true
	part.CanTouch = false
	part.CastShadow = p.solid == true and p.tier ~= "fine" and p.w * p.h * p.d > 8
	if p.t then
		part.Transparency = p.t
	end
	if p.text then
		local gui = Instance.new("SurfaceGui")
		gui.Face = (Enum.NormalId :: any)[p.textFace or "Front"]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.6
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.9, 0.84)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Text = p.text
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
		label.FontFace = Font.fromEnum((FONTS :: any)[p.font or ""] or Enum.Font.LuckiestGuy)
		SignText.mark(label)
		label.Parent = gui
		gui.Parent = part
	end
	if p.light then
		local l = Instance.new("PointLight")
		l.Range = p.light.range
		l.Brightness = p.light.brightness
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l.Parent = part
	end
	if p.fx == "sparks" then
		sparks(part)
	end
	if p.tag then
		part:SetAttribute("Tag", p.tag)
	end
	return part
end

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
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

local function fade(time: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SkyFade"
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
	TweenService:Create(f, TweenInfo.new(time or 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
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

local function progress(): number
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)[QUEST] or 0
end
local function safeOpen(): boolean
	return player:GetAttribute("SkySafe") == true or progress() >= HOIST_ON
end

-- ---------------------------------------------------------------------------------------------

function Skyframe.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local low = Detail.low()

		-- The pieces, sorted once: the near set, and the fine detail by floor band and square.
		local near: { any } = {}
		local fineAt: { [string]: { any } } = {}
		for _, p in Sky.pieces() do
			if p.tier == "fine" then
				if not low then
					local key = `{Sky.bandOf(p.y)},{math.floor(p.a / CELL)},{math.floor(p.l / CELL)}`
					fineAt[key] = fineAt[key] or {}
					table.insert(fineAt[key], p)
				end
			else
				table.insert(near, p)
			end
		end

		local tagged: { [string]: { BasePart } } = {}
		local function remember(part: BasePart)
			local tag = part:GetAttribute("Tag")
			if type(tag) == "string" then
				tagged[tag] = tagged[tag] or {}
				table.insert(tagged[tag], part)
			end
		end
		local function forget(part: BasePart)
			local tag = part:GetAttribute("Tag")
			local list = type(tag) == "string" and tagged[tag]
			if list then
				local i = table.find(list, part)
				if i then
					table.remove(list, i)
				end
			end
		end

		-- Building in steps (a few hundred parts a frame), into its own model; a newer build of
		-- the same thing stops an older one.
		local function addAll(list: { any }, into: Model, still: () -> boolean): boolean
			local n = 0
			for _, p in list do
				if not still() then
					return false
				end
				local part = make(p)
				remember(part)
				part.Parent = into
				SeasonDress.part(part, SEASON)
				n += 1
				if n % BUDGET == 0 then
					task.wait()
				end
			end
			return true
		end
		local function drop(m: Model?)
			if m then
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						forget(d)
					end
				end
				m:Destroy()
			end
		end

		-- ---- The silhouette ------------------------------------------------------------------
		local farModel: Model? = nil
		local function showFar(on: boolean)
			if on and not farModel then
				local m = Instance.new("Model")
				m.Name = "SkyframeFar"
				m.Parent = workspace
				farModel = m
				task.spawn(addAll, Sky.farPieces(), m, function()
					return farModel == m
				end)
			elseif not on and farModel then
				drop(farModel)
				farModel = nil
			end
		end

		-- ---- The site ------------------------------------------------------------------------
		type Mov = { m: any, parts: { { part: BasePart, base: CFrame } }, last: Vector3? }
		local site: Model? = nil
		local ready = false
		local movers: { Mov } = {}
		local fineBuilt: { [string]: Model } = {}
		local promptsMade = false

		local function moverWorld(m: any, t: number, parked: boolean?): Vector3
			local a, y, l
			if parked then
				a, y, l = m.a0, m.y0, m.l0
			else
				a, y, l = Sky.moverAt(m, t)
			end
			local x, wy, z = Sky.at(a, y, l)
			return Vector3.new(x, wy, z)
		end

		local reached = 1 -- the furthest checkpoint reached this visit
		-- Prompts and the things that change with the quest.
		local refresh: () -> () = function() end

		local function buildSite()
			if site then
				return
			end
			local m = Instance.new("Model")
			m.Name = "Skyframe"
			m.Parent = workspace
			site = m
			ready = false
			local function still()
				return site == m
			end
			if not addAll(near, m, still) then
				return
			end
			-- The movers, each built at its start and moved every frame.
			movers = {}
			for _, mv in Sky.MOVERS do
				local before: { BasePart } = {}
				local list = Sky.moverPieces(mv)
				local holder = Instance.new("Model")
				holder.Name = `Mover_{mv.id}`
				holder.Parent = m
				if not addAll(list, holder, still) then
					return
				end
				for _, d in holder:GetChildren() do
					if d:IsA("BasePart") then
						table.insert(before, d)
					end
				end
				-- (The scissor's crossed arms: a second, mirrored arm each side.)
				-- (A copy of the list: each twin carries the same tag, so remembering it adds to the
				-- list, and walking the live list would clone twins of twins forever, filling the
				-- player's memory until Roblox crashed.)
				if mv.kind == "scissor" then
					for _, arm in table.clone(tagged[`arm:{mv.id}`] or {}) do
						local twin = arm:Clone()
						twin:SetAttribute("Twin", true)
						twin.Parent = holder
						remember(twin)
					end
				end
				local origin = moverWorld(mv, 0, true)
				local parts = {}
				for _, d in holder:GetChildren() do
					if d:IsA("BasePart") then
						table.insert(parts, { part = d, base = CFrame.new(-origin) * d.CFrame })
					end
				end
				table.insert(movers, { m = mv, parts = parts })
			end
			if site ~= m then
				return
			end
			ready = true
			promptsMade = false
			refresh()
		end

		local function clearSite()
			for _, f in fineBuilt do
				drop(f)
			end
			table.clear(fineBuilt)
			drop(site)
			site = nil
			ready = false
			movers = {}
		end

		-- The fine detail round the player: the squares within reach, on the floors round theirs.
		local fineBusy = false
		local function streamFine(pa: number, py: number, pl: number)
			if low or fineBusy or not site then
				return
			end
			fineBusy = true
			local band = Sky.bandOf(py)
			local want: { [string]: boolean } = {}
			local reach = Sky.FINE
			for b = band - 1, band + 1 do
				for ca = math.floor((pa - reach) / CELL), math.floor((pa + reach) / CELL) do
					for cl = math.floor((pl - reach) / CELL), math.floor((pl + reach) / CELL) do
						local key = `{b},{ca},{cl}`
						if fineAt[key] then
							want[key] = true
						end
					end
				end
			end
			for key, mdl in fineBuilt do
				if not want[key] then
					drop(mdl)
					fineBuilt[key] = nil
				end
			end
			for key in want do
				if not fineBuilt[key] and site then
					local mdl = Instance.new("Model")
					mdl.Name = `Fine_{key}`
					mdl.Parent = site
					fineBuilt[key] = mdl
					addAll(fineAt[key], mdl, function()
						return fineBuilt[key] == mdl
					end)
				end
			end
			fineBusy = false
		end

		-- ---- The quest's things: the key, the switch, the strongbox ----------------------------
		local chestOpen = false
		local safeShown = false
		local shownOn: Model? = nil -- (a rebuilt site starts with its door and lid shut)
		refresh = function()
			if not (site and ready) then
				return
			end
			if shownOn ~= site then
				shownOn = site
				safeShown, chestOpen = false, false
			end
			local s = progress()
			local done = s >= Quests.DONE
			-- Sal's safe: its door swung open on its hinge once the code's right, the key gone.
			local open = safeOpen()
			for _, part in tagged.key or {} do
				part.Transparency = if open then 1 else 0
			end
			if open ~= safeShown then
				safeShown = open
				local ha, hl = Sky.safeHinge()
				local hx, _, hz = Sky.at(ha, 0, hl)
				local swing = CFrame.new(hx, 0, hz) * CFrame.Angles(0, -1.9, 0) * CFrame.new(-hx, 0, -hz)
				for _, part in tagged.safedoor or {} do
					local base = part:GetAttribute("Base") :: CFrame?
					if not base then
						part:SetAttribute("Base", part.CFrame)
						base = part.CFrame
					end
					part.CFrame = if open then swing * (base :: CFrame) else base :: CFrame
				end
			end
			-- The switch's lamp: red until the key's turned, then green.
			for _, part in tagged.switchlamp or {} do
				part.Color = Color3.fromHex(if s >= HOIST_ON then "#2fd25a" else "#e0352b")
			end
			-- The strongbox's lid: tipped back on its hinge once opened.
			if done ~= chestOpen then
				chestOpen = done
				for _, part in tagged.chestlid or {} do
					local base = part:GetAttribute("Base") :: CFrame?
					if not base then
						part:SetAttribute("Base", part.CFrame)
						base = part.CFrame
					end
					local b = base :: CFrame
					-- (Its lock's on the +x side, where you come in: hinged along the far one.)
					local hinge = CFrame.new(-part.Size.X / 2, -part.Size.Y / 2, 0)
					part.CFrame = if done then b * hinge * CFrame.Angles(0, 0, 1.5) * hinge:Inverse() else b
				end
			end
			if promptsMade or not site then
				return
			end
			promptsMade = true
			local m = site :: Model
			-- The key switch by the hoist on Floor 12.
			local sw = Sky.SWITCH
			local sx, sy, sz = Sky.at(sw.a, sw.y + 3.5, sw.l)
			local p = prompt(anchor(m, "SwitchPrompt", sx, sy, sz), "Turn the key", "Hoist switch", 8)
			p.Triggered:Connect(function()
				if not safeOpen() then
					toast(if progress() >= 3 then "🔒 Locked. Sal's key is in the safe under the F12 sign" else "🔒 Locked. The hoist key must be somewhere on site")
					sfx("error")
				else
					toast("✅ The hoist is running. Ride it up to Floor 24")
				end
			end)
			-- The strongbox in the cab.
			local ch = Sky.CHEST
			local cx, cy, cz = Sky.at(ch.a, ch.y + 2, ch.l)
			local cp = prompt(anchor(m, "ChestPrompt", cx, cy, cz), "Open", "Foreman's strongbox", 7)
			cp.Triggered:Connect(function()
				if progress() >= Quests.DONE then
					toast("Empty now. The view's still yours 🏙️")
				else
					toast("Step right up to it 🔑")
				end
			end)
			-- Back down: from the cab, and from the hoist's two landings.
			local function down(x: number, y: number, z: number)
				local d = prompt(anchor(m, "DownPrompt", x, y, z), "Ride down", "To the yard", 8)
				d.HoldDuration = 0.4
				d.Triggered:Connect(function()
					local character = player.Character
					if not character then
						return
					end
					local back = Sky.CHECKS[1]
					local f = fade(0.3)
					task.wait(0.35)
					CheckpointWarp.place(character, CFrame.new(back.x, back.y, back.z) * CFrame.Angles(0, back.yaw, 0))
					reached = 1
					task.wait(0.3)
					unfade(f)
				end)
			end
			local C = Sky.CABIN
			down(Sky.at(C.a1 - 1.5, Sky.SLEW_Y + 3, C.l0 + 1.5))
			for _, k in { 12, 24 } do
				local hx, hy, hz = Sky.at(-6.5, Sky.floorY(k) + 3, 49)
				down(hx, hy, hz)
			end
		end
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)
		player:GetAttributeChangedSignal("SkySafe"):Connect(refresh)

		-- ---- Every frame: the movers, the beacons, the player -------------------------------------
		local crumbles: { [string]: { t: number, parts: { { part: BasePart, cf: CFrame, t: number, solid: boolean } } } } = {}
		local function crumble(tag: string, dt: number)
			local c = crumbles[tag]
			if not c then
				local parts = {}
				for _, part in tagged[tag] or {} do
					table.insert(parts, { part = part, cf = part.CFrame, t = part.Transparency, solid = part.CanCollide })
				end
				crumbles[tag] = { t = 0, parts = parts }
				sfx("step")
				return
			end
			local before = c.t
			c.t += dt
			if c.t < SHAKE then
				local j = 0.1 + c.t * 0.25
				for _, q in c.parts do
					if q.part.Parent then
						q.part.CFrame = q.cf * CFrame.new((math.random() - 0.5) * j, 0, (math.random() - 0.5) * j) * CFrame.Angles(0, 0, (math.random() - 0.5) * j * 0.1)
					end
				end
			elseif c.t < FALL then
				if before < SHAKE then
					for _, q in c.parts do
						q.part.CanCollide = false
					end
				end
				local k = (c.t - SHAKE) / (FALL - SHAKE)
				for _, q in c.parts do
					if q.part.Parent then
						q.part.CFrame = q.cf * CFrame.new(0, -k * k * 16, 0) * CFrame.Angles(k * 0.5, 0, k * 0.3)
						q.part.Transparency = q.t + (1 - q.t) * k
					end
				end
			elseif c.t >= BACK then
				for _, q in c.parts do
					q.part.CFrame = q.cf
					q.part.Transparency = q.t
					q.part.CanCollide = q.solid
				end
				crumbles[tag] = nil
			end
		end

		local caughtNow = false
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Include

		local function moveAll(t: number, dt: number)
			local hoistOn = progress() >= HOIST_ON
			for _, mv in movers do
				local m = mv.m
				local parked = m.key == true and not hoistOn
				local at = moverWorld(m, t, parked)
				local vel = if mv.last and dt > 0 then (at - (mv.last :: Vector3)) / dt else Vector3.zero
				mv.last = at
				local lift = 0
				if m.kind == "scissor" then
					local _, y = Sky.moverAt(m, t)
					lift = y - m.y0
				end
				for _, q in mv.parts do
					local part = q.part
					local cf = CFrame.new(at) * q.base
					local tag = part:GetAttribute("Tag")
					if m.kind == "scissor" and type(tag) == "string" and string.sub(tag, 1, 4) == "arm:" then
						-- The arms: long bars from the chassis to under the deck, crossed (the twin
						-- leans the other way), stretching as it rises.
						local rest = CFrame.new(moverWorld(m, 0, true)) * q.base
						local h = 1 + lift
						local span = m.d - 1.2
						local ang = math.atan2(h, span) * (if part:GetAttribute("Twin") then -1 else 1)
						local mid = Vector3.new(rest.Position.X, m.y0 - 1.4 + h / 2, rest.Position.Z)
						part.Size = Vector3.new(0.4, 0.3, math.sqrt(h * h + span * span))
						part.CFrame = CFrame.new(mid) * rest.Rotation * CFrame.Angles(ang, 0, 0)
					elseif tag == "gate:hoist" then
						-- The hoist's gate: slid up into the cage's roof while it waits at a
						-- landing (once it's switched on).
						local open = hoistOn and Sky.gateOpen(t)
						part.CFrame = if open then cf + Vector3.new(0, 6.6, 0) else cf
						part.CanCollide = not open
					else
						part.CFrame = cf
						if part.CanCollide then
							part.AssemblyLinearVelocity = vel
						end
					end
				end
			end
		end

		-- The wind: the flags fly with it (a lazy breeze, whipping before a gust, straight out in
		-- one), a soft whistle that rises with it, and the gusts' shove.
		local x0, _, z0 = Sky.at(0, 0, 0)
		local function worldDir(da: number, dl: number): Vector3
			local x1, _, z1 = Sky.at(da, 0, dl)
			return Vector3.new(x1 - x0, 0, z1 - z0).Unit
		end
		local function flyFlags(t: number, state: string, dir: Vector3)
			local yaw, droop, amp, w
			if state == "calm" then
				local d = worldDir(1, 0.4)
				yaw = math.atan2(-d.Z, d.X) + 0.35 * math.sin(t * 0.21)
				droop, amp, w = -1.15 + 0.08 * math.sin(t * 0.9), 0.14, 2.2
			else
				yaw = math.atan2(-dir.Z, dir.X)
				if state == "warn" then
					droop, amp, w = -0.4 + 0.22 * math.sin(t * 8.5), 0.42, 11
				else
					droop, amp, w = -0.06 + 0.05 * math.sin(t * 15), 0.16, 16
				end
			end
			for i, f in Sky.FLAGS do
				local px, py, pz = Sky.at(f.a, f.y + Sky.FLAG_POLE - 0.2, f.l)
				local q = Vector3.new(px, py, pz)
				for j, sg in Sky.FLAG_SEGS do
					local r = CFrame.Angles(0, yaw + amp * math.sin(t * w - j * 0.9 + i), 0) * CFrame.Angles(0, 0, droop)
					for _, part in tagged[`flag:{i}:{j}`] or {} do
						part.CFrame = CFrame.new(q) * r * CFrame.new(Sky.FLAG_SEG / 2, -sg.h / 2, 0)
					end
					q += r:VectorToWorldSpace(Vector3.new(Sky.FLAG_SEG, 0, 0))
				end
			end
		end
		local gustSound = Instance.new("Sound")
		gustSound.Name = "SkyframeWind"
		gustSound.SoundId = "rbxassetid://9114057104"
		gustSound.Looped = true
		gustSound.Volume = 0
		gustSound.SoundGroup = Mixer.town
		gustSound.Parent = game:GetService("SoundService")
		local toldGust = false

		local clock = 0
		RunService.Heartbeat:Connect(function(dt)
			clock += dt
			if not (site and ready) then
				return
			end
			local t = workspace:GetServerTimeNow()
			moveAll(t, dt)
			-- The red lamps: slow blink.
			local on = (t % 2) < 1.2
			for _, part in tagged.beacon or {} do
				part.Transparency = if on then 0 else 0.65
			end
			for tag in crumbles do
				crumble(tag, dt)
			end
			local gust, ga, gl, push = Sky.gust(t)
			local wind = worldDir(ga, gl)
			flyFlags(t, gust, wind)
			-- The player.
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (root and humanoid) or humanoid.Health <= 0 or caughtNow then
				return
			end
			local p = root.Position
			if not Sky.inside(p.X, p.Y, p.Z) then
				return
			end
			for k, s in Sky.CHECKS do
				if k > reached and (Vector3.new(s.x, s.y, s.z) - p).Magnitude < Sky.REACH then
					reached = k
					toast(`Checkpoint! ✓ {s.name}`)
					sfx("sparkle")
				end
			end
			rayParams.FilterDescendantsInstances = { site :: Model }
			local hit = workspace:Raycast(p, Vector3.new(0, -5, 0), rayParams)
			local tag = hit and hit.Instance:GetAttribute("Tag")
			if type(tag) == "string" and string.sub(tag, 1, 8) == "crumble:" and not crumbles[tag] then
				crumble(tag, 0)
			end
			local feet = p.Y - root.Size.Y / 2 - humanoid.HipHeight
			local sa, sl = Sky.toSite(p.X, p.Z)
			local windy = Sky.windy(sa, feet, sl)
			local want = if windy then (if gust == "blow" then 0.25 + 0.75 * push elseif gust == "warn" then 0.45 else 0.12) else 0
			gustSound.Volume += (want - gustSound.Volume) * math.min(1, dt * 3)
			if want > 0 and not gustSound.IsPlaying then
				gustSound:Play()
			elseif want == 0 and gustSound.IsPlaying and gustSound.Volume < 0.01 then
				gustSound:Pause()
			end
			if windy and gust == "warn" and not toldGust then
				toldGust = true
				toast("🚩 The flags are whipping: a gust is coming! Get by a column")
			end
			if windy and gust == "blow" and push > 0 and not Sky.sheltered(sa, sl) and humanoid:GetState() ~= Enum.HumanoidStateType.Climbing then
				root.CFrame += wind * (Sky.GUST.speed * push * dt)
			end
			if Sky.fell(p.X, feet, p.Z, reached) then
				caughtNow = true
				local back = Sky.CHECKS[reached]
				sfx("error")
				task.spawn(function()
					local f = fade(0.2)
					task.wait(0.25)
					if character and character.Parent then
						CheckpointWarp.place(character, CFrame.new(back.x, back.y, back.z) * CFrame.Angles(0, back.yaw, 0))
					end
					toast(`Whoa! Back to {back.name}`)
					task.wait(0.3)
					unfade(f)
					caughtNow = false
				end)
			end
		end)
		player.CharacterAdded:Connect(function()
			caughtNow = false
			reached = 1
		end)

		-- ---- Where the player is: what to build, the banner -------------------------------------
		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local wasInside = false
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.4
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local p = if root then root.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			local a, l = Sky.toSite(p.X, p.Z)
			local d = math.sqrt(a * a + l * l)
			if d < Sky.NEAR then
				if not site then
					task.spawn(buildSite)
				end
				showFar(false)
				if ready then
					task.spawn(streamFine, a, p.Y, l)
				end
			else
				if site and d > Sky.NEAR + 120 then
					clearSite()
				end
				showFar(d < Sky.FAR and p.Y > -40)
			end
			local inside = Sky.inside(p.X, p.Y, p.Z)
			if inside and not wasInside and banner and type(banner.show) == "function" then
				pcall(banner.show, Sky.NAME, "A half-built tower, 600 studs to the crane's cab", "🏗️", true)
			end
			wasInside = inside
		end)
	end)
end

return Skyframe
