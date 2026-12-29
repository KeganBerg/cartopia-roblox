--!strict
-- Shipwreck Cove on this player's screen (the cove is shared/Cove; server/Cove keeps the items):
-- built on this client only while the player is near the lake's east shore, a few hundred parts a
-- frame so it never hitches.
--
--   - the Saltwind's wreck, her beach and the waterfall (shared/CoveWreck), and the Smugglers'
--     Grotto behind the falls (shared/CoveGrotto): E at the falls' foot steps behind them, E at
--     the falls' back inside steps out again;
--   - the Brass Key and the three doubloons to take (E), the cabin's door (opens once you hold the
--     key), the vault's round door (E with three doubloons), all drawn as the player's "Cove"
--     attribute says;
--   - the courses (Cove.RIG, Cove.HOLD, Cove.GROTTO_HOPS): fall into the hold's water or the
--     grotto's pool and the screen fades, putting you back at the course's start or its last
--     checkpoint; rotten covers and jetty boards shake and drop away when stood on, coming back
--     after a few seconds;
--   - the grotto's own light (DayNight's indoor light) and sounds (PlaceSounds), the falls' spray,
--     the items' glints, the glowworms' twinkle; the Tidebreaker on show in the vault.
--   Phones and low graphics leave out the extra detail (pieces marked fine).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Cove = require(Shared:WaitForChild("Cove")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any
local BoneMeshes = require(script.Parent.BoneMeshes) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any
local FootExit = require(script.Parent.FootExit) :: any

local ClientCove = {}

local BUDGET = 220 -- parts built a frame
local DROP = 200 -- studs past Cove.NEAR before the cove is cleared again

local player = Players.LocalPlayer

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

local function make(p: any): BasePart
	-- A modelled skull (client/BoneMeshes); a plain egg until its meshes are here.
	if p.s == "Mesh" then
		local m = BoneMeshes.make(p)
		if m then
			return m
		end
	end
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	elseif p.s == "Truss" then
		-- (A rope ladder's climbable core: invisible, the rope and rungs drawn round it.)
		local t = Instance.new("TrussPart")
		t.Style = Enum.Style.NoSupports
		part = t
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" or p.s == "Mesh" then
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
	part.CastShadow = false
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
		label.Size = UDim2.fromScale(1, 1)
		label.Text = p.text
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
		label.FontFace = Font.fromEnum(if p.font == "hand" then Enum.Font.PermanentMarker else Enum.Font.LuckiestGuy)
		SignText.sides(label)
		SignText.mark(label)
		label.Parent = gui
		gui.Parent = part
	end
	if p.light then
		local l = Instance.new("PointLight")
		l.Range = p.light.range * 0.85
		l.Brightness = p.light.brightness * 0.5
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l.Parent = part
	end
	if p.heat then
		-- Heat shimmers over it (client/HeatHaze).
		part:AddTag("HeatSource")
	end
	return part
end

-- Soft particles on a few tagged pieces: the falls' spray and mist, the items' glint.
local function particles(part: BasePart, kind: string)
	local e = Instance.new("ParticleEmitter")
	e.LightEmission = 0.4
	e.LightInfluence = 0.6
	if kind == "falls" then
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#e8f6fb"))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(1.2, 2.4)
		e.Lifetime = NumberRange.new(0.8, 1.2)
		e.Rate = 10
		e.Speed = NumberRange.new(8, 12)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(6, 6)
	elseif kind == "splash" or kind == "mist" then
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#f2fbff"))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(2, 5)
		e.Lifetime = NumberRange.new(1.6, 2.4)
		e.Rate = 6
		e.Speed = NumberRange.new(1, 3)
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(50, 50)
	else -- "glint"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#fff2b0"))
		e.LightEmission = 1
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(0.6, 0)
		e.Lifetime = NumberRange.new(0.6, 1)
		e.Rate = 4
		e.Speed = NumberRange.new(0.5, 1.5)
		e.SpreadAngle = Vector2.new(180, 180)
	end
	e.Parent = part
end

-- The grotto's light: dim sea-cave blue, the lanterns and the glowworms doing the lighting.
local INDOOR = {
	-- (A touch lighter: Studio walk 2026-12-21 found the grotto very dark at night.)
	ambient = Color3.fromHex("#4b5e6e"),
	brightness = 0,
	exposure = 0,
	bloom = 0.35,
	threshold = 1.5,
	saturation = 0.1,
	contrast = 0.08,
	fog = Color3.fromHex("#0a1418"),
	fogStart = 70,
	fogEnd = 300,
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

-- A game sound by name ("sparkle", or "arcade.splash"): nothing if the game hasn't one.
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

-- A soft flash over the screen while the player steps through (white spray, or black for a fall).
local function flash(colour: string?, fade: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "CoveFlash"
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

local function spot(parent: Instance, name: string, x: number, y: number, z: number): Part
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

function ClientCove.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local Wreck = require(Shared:WaitForChild("CoveWreck")) :: any
		local Grotto = require(Shared:WaitForChild("CoveGrotto")) :: any
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("Cove", 30) :: RemoteEvent?

		local folder: Model? = nil
		local built = false
		local building = false
		local tagged: { [string]: { BasePart } } = {}
		local glows: { BasePart } = {}
		-- A crumbling hop's state ("<course>:<i>" -> seconds since stood on, each part's place).
		local crumbles: { [string]: { t: number, parts: { { part: BasePart, cf: CFrame, t: number, solid: boolean } } } } = {}
		-- The last checkpoint reached on each course (its hop's index; 1 = the start).
		local checks: { [string]: number } = {}
		local falling = false
		local prompts: { [string]: ProximityPrompt } = {}
		local car: Model? = nil
		local indoor = false
		local wasOpen = false

		local function state(): (any, boolean)
			local s = Cove.decode(player:GetAttribute("Cove") :: string?)
			local done = (Quests.decode(player:GetAttribute("SideQuests") :: string?)["cove"] or 0) >= Quests.DONE
			return s, done
		end

		-- Shows each tagged piece as the player's progress stands, and each prompt only when it
		-- can be used.
		local function refresh()
			if not built or not folder then
				return
			end
			local s, done = state()
			local open = s.open or done or player:GetAttribute("CoveVault") == true
			local hasKey = s.have.key or done
			local function show(tag: string, on: boolean)
				for _, part in tagged[tag] or {} do
					part.Parent = if on then folder else nil
				end
			end
			for _, id in Cove.IDS do
				local have = s.have[id] or done
				show(`item:{id}`, not have)
				local take = prompts[`take:{id}`]
				if take then
					take.Enabled = not have
				end
			end
			show("door", not hasKey)
			show("dooropen", hasKey)
			local coins = if open then 3 else #(s.set or {})
			for k = 1, 3 do
				show(`slot:{k}`, coins >= k)
			end
			show("vaultdoor", not open)
			show("vaultopen", open)
			show("chest", not done)
			show("chestopen", done)
			local door = prompts.door
			if door then
				door.Enabled = not hasKey
			end
			local vault = prompts.vault
			if vault then
				vault.Enabled = not open
				vault.ActionText = if Cove.coins(s) > 0 then "Set the doubloons" else "Three slots"
			end
			if open and not wasOpen and indoor then
				sfx("confetti")
			end
			wasOpen = open
		end

		local function clear()
			if folder then
				folder:Destroy()
			end
			folder, built, car = nil, false, nil
			table.clear(tagged)
			table.clear(crumbles)
			table.clear(prompts)
			table.clear(glows)
		end

		local function showCar(parent: Instance)
			local ok, err = pcall(function()
				local Kit = require(script.Parent.ArcadeKit) :: any
				local c = Cove.CAR
				local m = Kit.car({ model = c.model, color = "#4a2c17" }, 2.2, 1.0, parent)
				m:PivotTo(CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw, 0))
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
					end
				end
				car = m
			end)
			if not ok then
				warn("Cove: the Tidebreaker on show:", err)
			end
		end

		local function build()
			if building or built then
				return
			end
			building = true
			local m = Instance.new("Model")
			m.Name = "ShipwreckCove"
			m.Parent = workspace
			folder = m
			local count = 0
			local low = Detail.low()
			local function add(p: any)
				if p.fine and low then
					return
				end
				local part = make(p)
				local tag = p.tag
				if tag then
					-- (Crumbles keep their course and hop: "crumble:<course>:<i>" -> "<course>:<i>".)
					local key = if string.sub(tag, 1, 8) == "crumble:" then string.sub(tag, 9) else tag
					tagged[key] = tagged[key] or {}
					table.insert(tagged[key], part)
					if tag == "falls" or tag == "splash" or tag == "mist" then
						particles(part, tag)
					elseif tag == "glow" then
						table.insert(glows, part)
					end
				end
				if p.emit == "glint" then
					particles(part, "glint")
				end
				part.Parent = m
				count += 1
				if count % BUDGET == 0 then
					task.wait()
				end
			end
			for _, list in { Wreck.pieces(), Grotto.pieces() } do
				for _, p in list do
					if folder ~= m then
						break
					end
					add(p)
				end
			end
			if folder ~= m then
				building = false
				return
			end
			-- The way in and out of the grotto.
			local f = Cove.FALLS_PROMPT
			local inP = prompt(spot(m, "FallsDoor", f.x, f.y, f.z), "Step behind the falls", "Waterfall", 12)
			inP.Triggered:Connect(function()
				ClientCove.enter()
			end)
			local e = Cove.EXIT
			local outP = prompt(spot(m, "WayOut", e.x, e.y, e.z), "Step out", "Waterfall", 14)
			outP.Triggered:Connect(function()
				ClientCove.leave()
			end)
			-- The items.
			for _, id in Cove.IDS do
				local at = Cove.SPOTS[id]
				local item = Cove.ITEMS[id]
				local p = prompt(spot(m, "Item", at.x, at.y + 2, at.z), if id == "key" then "Take the key" else "Take the doubloon", item.name, 9)
				p.Triggered:Connect(function()
					local s = Cove.decode(player:GetAttribute("Cove") :: string?)
					if id == "d2" and not s.have.key then
						toast("The cabin's locked. Find the captain's key 🗝️")
						sfx("error")
						return
					end
					if event then
						event:FireServer("take", id)
					end
				end)
				prompts[`take:{id}`] = p
			end
			-- The cabin's door (locked until you hold the key: then it stands open by itself).
			local d = Cove.DOOR
			local doorP = prompt(spot(m, "CabinDoor", d.x, d.y + 3, d.z), "Locked", "Captain's cabin", 9)
			doorP.Triggered:Connect(function()
				toast("Locked tight. The captain's key was last seen up the mainmast 🗝️")
				sfx("error")
			end)
			prompts.door = doorP
			-- The vault's round door.
			local v = Cove.VAULT_DOOR
			local vaultP = prompt(spot(m, "VaultDoor", v.x, v.y + 4, v.z), "Set the doubloons", "Saltwind Vault", 11)
			vaultP.Triggered:Connect(function()
				local s = Cove.decode(player:GetAttribute("Cove") :: string?)
				if Cove.coins(s) == 0 then
					toast("The door has three slots, each the size of a doubloon 💰")
					sfx("error")
					return
				end
				-- (Its slots and the doubloons held: client/Popups/CoveVault.)
				local popups = script.Parent:FindFirstChild("Popups")
				local card = popups and popups:FindFirstChild("CoveVault")
				if card then
					(require(card :: any) :: any).open(event)
				end
			end)
			prompts.vault = vaultP
			showCar(m)
			built = true
			building = false
			refresh()
		end
		ClientCove.build = build

		-- Stepping behind the falls: a white spray flash, then you're in the Landing.
		local moving = false
		local function move(to: CFrame, inside: boolean)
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
				toast("Hop out of the car to go behind the falls 🌊")
				return
			end
			moving = true
			local f = flash()
			sfx("sparkle")
			task.wait(0.4)
			local waited = 0
			while inside and not built and waited < 8 do
				build()
				waited += task.wait(0.1)
			end
			if inside and not built then
				unflash(f)
				moving = false
				toast("The water's too strong... try again in a moment 🌊")
				return
			end
			if character.Parent then
				character:PivotTo(to)
				root.AssemblyLinearVelocity = Vector3.zero
			end
			task.wait(0.15)
			unflash(f)
			moving = false
		end
		function ClientCove.enter()
			local a = Cove.ARRIVE
			move(CFrame.new(a.x, a.y, a.z) * CFrame.Angles(0, a.yaw, 0), true)
		end
		function ClientCove.leave()
			local o = Cove.OUTSIDE
			move(CFrame.new(o.x, o.y, o.z) * CFrame.Angles(0, o.yaw, 0), false)
		end

		if event then
			event.OnClientEvent:Connect(function(action: string, id: string, result: string)
				if action == "take" and result == "took" then
					local s = Cove.decode(player:GetAttribute("Cove") :: string?)
					if id == "key" then
						toast("Captain Hale's Brass Key! It opens her cabin at the stern 🗝️")
					else
						local item = Cove.ITEMS[id]
						toast(`The {item.name}! {item.face} ({Cove.coins(s)}/3)`)
					end
					sfx("sparkle")
				elseif action == "take" and result == "locked" then
					toast("The cabin's locked. Find the captain's key 🗝️")
					sfx("error")
				elseif action == "place" and result == "open" then
					toast("Three doubloons click home... the Saltwind Vault swings open!")
				end
				refresh()
			end)
		end
		player:GetAttributeChangedSignal("Cove"):Connect(refresh)
		player:GetAttributeChangedSignal("CoveVault"):Connect(refresh)
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)

		-- The courses.
		-- Whether p stands on hop h (over its top, feet on or just above it).
		local function over(h: any, p: Vector3, margin: number): boolean
			local dx, dz = p.X - h.x, p.Z - h.z
			local up = p.Y - h.y
			if up <= 0 or up >= 5.5 then
				return false
			end
			if h.round then
				return dx * dx + dz * dz < (h.w / 2 + margin) ^ 2
			end
			local c, s = math.cos(h.yaw), math.sin(h.yaw)
			local lx, lz = c * dx - s * dz, s * dx + c * dz
			return math.abs(lx) < h.w / 2 + margin and math.abs(lz) < h.d / 2 + margin
		end
		local SHAKE, FALL, BACK = 0.9, 1.4, 4.5 -- a rotten hop: shakes, drops, comes back (seconds)
		local function crumble(key: string, dt: number)
			local c = crumbles[key]
			if not c then
				local parts = {}
				for _, part in tagged[key] or {} do
					table.insert(parts, { part = part, cf = part.CFrame, t = part.Transparency, solid = part.CanCollide })
				end
				crumbles[key] = { t = 0, parts = parts }
				sfx("step")
				return
			end
			local before = c.t
			c.t += dt
			if c.t < SHAKE then
				local j = 0.1 + c.t * 0.25
				for _, q in c.parts do
					q.part.CFrame = q.cf * CFrame.new((math.random() - 0.5) * j, 0, (math.random() - 0.5) * j)
				end
			elseif c.t < FALL then
				if before < SHAKE then
					for _, q in c.parts do
						q.part.CanCollide = false
					end
				end
				local k = (c.t - SHAKE) / (FALL - SHAKE)
				for _, q in c.parts do
					q.part.CFrame = q.cf * CFrame.new(0, -k * k * 10, 0) * CFrame.Angles(k * 0.3, 0, k * 0.2)
					q.part.Transparency = q.t + (1 - q.t) * k
				end
			elseif c.t >= BACK then
				for _, q in c.parts do
					q.part.CFrame = q.cf
					q.part.Transparency = q.t
					q.part.CanCollide = q.solid
				end
				crumbles[key] = nil
			end
		end
		local twinkle = 0
		-- The tide (Cove.TIDE): the hold's water inside the stern half and the grotto's pool
		-- (and what floats on them) ride up and down with it.
		local tideBase: { [BasePart]: CFrame } = {}
		setmetatable(tideBase :: any, { __mode = "k" })
		local RISE = { ["tide:hold"] = Cove.TIDE.hold, ["tide:grotto"] = Cove.TIDE.grotto }
		local lastTide = -1
		local toldTide = false
		RunService.Heartbeat:Connect(function(dt)
			if not built then
				return
			end
			local now = workspace:GetServerTimeNow()
			local tide = Cove.tide(now)
			if math.abs(tide - lastTide) > 0.001 then
				lastTide = tide
				for tag, rise in RISE do
					for _, part in tagged[tag] or {} do
						local base = tideBase[part]
						if not base then
							base = part.CFrame
							tideBase[part] = base
						end
						part.CFrame = (base :: CFrame) + Vector3.new(0, tide * rise, 0)
					end
				end
			end
			for key in crumbles do
				crumble(key, dt)
			end
			-- The glowworms twinkle (a few at a time, softly).
			if indoor and #glows > 0 then
				twinkle += dt
				if twinkle > 0.15 then
					twinkle = 0
					local g = glows[math.random(1, #glows)]
					g.Transparency = if g.Transparency > 0.3 then 0 else 0.55
				end
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (root and humanoid) or humanoid.Health <= 0 or falling then
				return
			end
			local p = root.Position
			if not Cove.near(p.X, p.Z, 200) then
				return
			end
			-- (The first time the tide turns while they're on a course: what's happening.)
			if not toldTide and tide > 0.02 and tide < 0.5 and (Cove.inHold(p.X, p.Z) or Cove.inGrotto(p.X, p.Y, p.Z)) then
				toldTide = true
				toast("🌊 The tide's coming in! The low way floods: wait for it to ebb")
			end
			local course = Cove.fallAt(p.X, p.Y, p.Z, now)
			-- Off the upper rigging, once the main top's checkpoint is reached: back onto it.
			-- (Falling, or already landed on the deck or the beach under it.)
			if not course and checks.rig and (root.AssemblyLinearVelocity.Y < -30 or humanoid.FloorMaterial ~= Enum.Material.Air) and Cove.rigFell(p.X, p.Y - 3, p.Z, checks.rig) then
				course = "rig"
			end
			if course then
				-- Into the water: a soft fade and back on the course (its start or checkpoint).
				falling = true
				local to = Cove.backTo(course, checks[course])
				local back = CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw, 0)
				sfx(if course == "rig" then "error" else "arcade.splash")
				task.spawn(function()
					local f = flash("#05141c", 0.25)
					task.wait(0.3)
					if character and character.Parent then
						CheckpointWarp.place(character, back)
					end
					toast(if course == "rig" then "Whoa! Back to the checkpoint" elseif (checks[course] or 1) > 1 then "Splash! Back to the checkpoint" else "Splash! Back to the start")
					task.wait(0.3)
					unflash(f)
					falling = false
				end)
				return
			end
			for _, name in { "rig", "hold", "grotto" } do
				for i, h in Cove.course(name) do
					if h.kind == "check" and (checks[name] or 1) < i and over(h, p, 0.5) then
						checks[name] = i
						toast("Checkpoint! ✓")
						sfx("sparkle")
					elseif name == "rig" and h.kind == "finish" and checks.rig and over(h, p, 0.5) then
						-- (Up in the crow's nest: done, and free to jump down.)
						checks.rig = nil
					elseif h.kind == "crumble" and not crumbles[`{name}:{i}`] and over(h, p, 0.8) then
						crumble(`{name}:{i}`, 0)
					end
				end
			end
		end)
		player.CharacterAdded:Connect(function()
			falling = false
		end)

		-- Banner and sounds from other modules, where the game has them.
		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local placeSounds = script.Parent:FindFirstChild("PlaceSounds")
		if placeSounds then
			pcall(function()
				-- (The grotto: dripping water and the sea's slap, the sewer's water bed.)
				(require(placeSounds :: any) :: any).place("cove", function(p: Vector3): number
					return if Cove.inGrotto(p.X, p.Y, p.Z) then Cove.depthIn(p.X, p.Y, p.Z) else 0
				end, "sewer", { "drip" })
			end)
		end
		local greeted, greetedCave = false, false
		local rigExit = {
			icon = "🏴‍☠️",
			title = "Climb down?",
			body = "Back down to the deck. The climb starts over.",
			leave = function()
				local character = player.Character
				if not character or falling then
					return
				end
				checks.rig = nil
				falling = true
				local to = Cove.backTo("rig", 1)
				local f = flash("#000000", 0.25)
				task.wait(0.3)
				CheckpointWarp.place(character, CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw, 0))
				task.wait(0.2)
				unflash(f)
				falling = false
			end,
		}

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
			local inside = Cove.inGrotto(p.X, p.Y, p.Z)
			if inside or Cove.near(p.X, p.Z) then
				if not built and not building then
					task.spawn(build)
				end
			elseif folder and not Cove.near(p.X, p.Z, Cove.NEAR + DROP) then
				clear()
			end
			if inside ~= indoor then
				indoor = inside
				-- (Left the grotto: its course starts over next time; not while falling back.)
				if not inside and not falling then
					checks.grotto = nil
				end
				DayNight.setIndoor(if inside then INDOOR else nil)
				if inside and not greetedCave and banner and type(banner.show) == "function" then
					greetedCave = true
					pcall(banner.show, "Smugglers' Grotto", "Behind the falls", "🏴‍☠️", true)
				end
			end
			-- Up the rigging past its checkpoint: EXIT on foot takes you back down to the deck (a jump
			-- off would only put you back on the main top). Off the wreck, the rig starts over.
			local rigUp = root ~= nil and checks.rig ~= nil and not falling and p.Y - 3 > Cove.RIG[1].y + 8 and Cove.onWreck(p.X, p.Y, p.Z)
			FootExit.set("cove", if rigUp then rigExit else nil)
			-- (Only once you're standing somewhere off the ship: mid-fall over the side you're outside
			-- its outline for a moment, and the fall must still bring you back. Studio test 2026-12-21.)
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			local standing = hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air
			if checks.rig and not falling and standing and not Cove.onWreck(p.X, p.Y, p.Z) and not Cove.rigFell(p.X, p.Y - 3, p.Z, checks.rig) then
				checks.rig = nil
			end
			if not greeted and Cove.onWreck(p.X, p.Y, p.Z) then
				greeted = true
				if banner and type(banner.show) == "function" then
					pcall(banner.show, "Shipwreck Cove", "The wreck of the Saltwind", "🏴‍☠️", true)
				end
			end
		end)
	end)
end

return ClientCove
