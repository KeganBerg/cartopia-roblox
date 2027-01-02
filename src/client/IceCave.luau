--!strict
-- Frostfall Cavern on this player's screen (the cave is shared/IceCave; server/IceCave checks the
-- crystal puzzle): built on this client only while the player is near the frozen falls at the top
-- of the mountain pass, a few hundred parts a frame so it never hitches.
--
--   - the frozen falls and the old camp on the mountainside, with an E prompt in the falls: step
--     through and you're in the Frost Hall (and an E prompt there takes you back out);
--   - the cave itself, its crystals to take (E) and its pedestals to light (E), drawn as the
--     player's "IceCave" attribute says (what they have, what's lit, the wall broken or not);
--   - the cave's own light while inside (DayNight's indoor light: no sun under the mountain);
--   - the Nordvik Wraith frozen in its block of ice in the vault (for show);
--   - the Abyss's parkour run (Cave.HOPS): fall into the void (or the Gallery's chasm) and the
--     screen drops to black, putting you back at the start or the checkpoint once reached; cracked slabs shake and drop away when stood on, coming
--     back after a few seconds; an ice tunnel (E) from the finish back to the start;
--   - the final chapter (Cave.chapter(), built once the quest gets that far): the six explorers'
--     keepsakes (client/Popups/IceKeep takes them), the carving that slides down into the floor
--     once all six are laid under it, and the Deep Freeze behind it: the climb (Cave.FREEZE_HOPS;
--     a fall back to the start or the last checkpoint), the Glacier frozen at the top, an ice
--     tunnel (E) back down to the vault.
--   Phones and low graphics leave out the extra detail (pieces marked fine).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local ModelShelf = require(script.Parent.ModelShelf)
local Cave = require(Shared:WaitForChild("IceCave")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any
local Held = require(script.Parent.Held) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any
local BoneMeshes = require(script.Parent.BoneMeshes) :: any
local MineAir = require(script.Parent.MineAir) :: any

local IceCave = {}

local BUDGET = 220 -- parts built a frame
local DROP = 150 -- studs past Cave.NEAR before the cave is cleared again
-- The cave itself (its rooms, ~3,400 parts and ~50 lights even on a phone) lies under the mountain
-- and can't be seen from outside: it's only in the world while you're inside or this near the
-- falls (flat studs), so driving over the pass draws just the falls and the camp.
local INNER = 120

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

local function lamp(light: any, part: BasePart)
	local l = Instance.new("PointLight")
	-- (Softer than the numbers say: under the mountain the ice and snow throw a lot back, and
	-- at full strength the rooms washed out on Kegan's PC.)
	l.Range = light.range * 0.85
	l.Brightness = light.brightness * 0.5
	l.Color = Color3.fromHex(light.colour)
	l.Shadows = false
	l.Parent = part
end

-- What stands in for a modelled piece (shared/CaveShapes) until its mesh has reached this player.
-- (Nothing for the rock faces: the plain slab is right behind them.)
local STAND_INS = { crystal = "Block", icicle = "Wedge", icefall = "Block", fish = "Ball", star = "Block", chest = "Block", rock = "Ball", drift = "Ball", floe = "Block", crag = "Block" }

local function make(p: any): BasePart?
	if p.s == "Mesh" then
		local m = BoneMeshes.make(p)
		if m then
			m.Material = material(p.m)
			if p.light then
				lamp(p.light, m)
			end
			return m
		end
		local stand = STAND_INS[string.match(p.mesh, "^%l+") or ""]
		if not stand then
			return nil
		end
		p = table.clone(p)
		p.s = stand
	end
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" then
			if math.abs(p.w - p.h) < 0.01 and math.abs(p.w - p.d) < 0.01 then
				q.Shape = Enum.PartType.Ball
			else
				-- An egg or a drift: a box with a sphere mesh stretched to it.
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
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = p.text
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
		-- (The explorers' pages are handwritten.)
		label.FontFace = Font.fromEnum(if p.font == "hand" then Enum.Font.PermanentMarker else Enum.Font.LuckiestGuy)
		-- (Pages: the paper itself drawn on the sign, evenly lit, so the writing reads in the
		-- cave's shade instead of dark ink on dark, cloth-looking paper.)
		if p.font == "hand" then
			label.BackgroundTransparency = 0
			label.BackgroundColor3 = Color3.fromHex("#e6d8b4")
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0.06, 0)
			pad.PaddingRight = UDim.new(0.06, 0)
			pad.PaddingTop = UDim.new(0.08, 0)
			pad.PaddingBottom = UDim.new(0.08, 0)
			pad.Parent = label
		end
		if not p.tc then
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = Color3.fromHex("#0d1b2a")
			stroke.Parent = label
		end
		SignText.sides(label)
		SignText.mark(label)
		label.Parent = gui
		gui.Parent = part
	end
	if p.light then
		lamp(p.light, part)
	end
	if p.heat then
		-- Heat shimmers over it (client/HeatHaze).
		part:AddTag("HeatSource")
	end
	return part
end

-- The cave's light: cold, dim blue, the crystals and lamps doing the lighting.
local INDOOR = {
	ambient = Color3.fromHex("#3d5a78"),
	brightness = 0,
	exposure = -0.35,
	bloom = 0.3,
	threshold = 1.6,
	saturation = 0.12,
	contrast = 0.06,
	fog = Color3.fromHex("#0b2236"),
	fogStart = 80,
	fogEnd = 320,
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
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

-- A frosty white flash over the screen while the player steps through.
local function flash(colour: string?, fade: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "IceFlash"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour or "#e6f7ff")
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
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- An invisible anchor for a prompt at a spot.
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

function IceCave.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("IceCave", 30) :: RemoteEvent?

		local folder: Model? = nil
		local inner: Model? = nil -- the cave's rooms (see INNER), in `folder` only while wanted
		local home: { [BasePart]: Instance } = {} -- where each tagged piece goes when shown
		local built = false
		local building = false
		local tagged: { [string]: { BasePart } } = {}
		-- The Abyss: a cracked slab's state (hop index -> seconds since stood on, and each part's
		-- place and look to put back), the checkpoint reached, where a death brings you back.
		local crumbles: { [string]: { t: number, parts: { { part: BasePart, cf: CFrame, t: number, solid: boolean } } } } = {}
		local checkpoint = false
		-- The Deep Freeze: the top a fall there is measured from, and where it brings you back.
		local freezeBase = Cave.FREEZE_HOPS[1].y
		local freezeBack: any = Cave.FREEZE_START
		local chapterBuilt = false
		local chapterBuilding = false
		local sealShut: boolean? = nil -- (nil: not seen yet, so nothing to slide)
		local keepStep = 0
		for i, st in Quests.byId.icecave.steps do
			if st.needs == Cave.KEEP_KEY then
				keepStep = i
			end
		end
		local dying = false
		local prompts: { [string]: ProximityPrompt } = {}
		local car: Model? = nil
		local indoor = false
		local wasOpen = false

		local function progress(): number
			return Quests.decode(player:GetAttribute("SideQuests") :: string?)["icecave"] or 0
		end
		local function state(): (any, boolean)
			local s = Cave.decode(player:GetAttribute("IceCave") :: string?)
			local done = progress() >= Quests.DONE
			local open = s.open or done or player:GetAttribute("IceVault") == true
			return s, open
		end
		local buildChapter: () -> () = nil :: any
		-- The carving's seal sliding down into the vault's floor (once all six keepsakes are laid).
		local function slideSeal()
			for _, part in tagged["seal"] or {} do
				local home = part.CFrame
				local t = TweenService:Create(part, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = home - Vector3.new(0, 32, 0) })
				t.Completed:Connect(function()
					part.Parent = nil
					part.CFrame = home
				end)
				part.CanCollide = false
				t:Play()
			end
		end

		-- Crystals they've just asked for.
		local asked: { [string]: boolean } = {}

		-- Shows each tagged piece as the puzzle stands, and each prompt only when it can be used.
		local function refresh()
			if not built or not folder then
				return
			end
			local s, open = state()
			local function show(tag: string, on: boolean)
				for _, part in tagged[tag] or {} do
					part.Parent = if on then (home[part] or folder) else nil
				end
			end
			show("wall", not open)
			show("shard", open)
			for _, id in Cave.IDS do
				local lit = open or Cave.isLit(s, id)
				-- (Just taken: a copy of it comes up in your hand.)
				if asked[id] and s.have[id] then
					local copy = Instance.new("Model")
					for _, part in tagged[`crystal:{id}`] or {} do
						if part.Parent then
							part:Clone().Parent = copy
						end
					end
					copy.WorldPivot = CFrame.new(Cave.CRYSTALS[id].x, Cave.CRYSTALS[id].y + 2.5, Cave.CRYSTALS[id].z)
					copy.Parent = folder
					if not Held.take(copy) then
						copy:Destroy()
					end
				end
				if s.have[id] then
					asked[id] = nil
				end
				show(`crystal:{id}`, not s.have[id] and not open)
				show(`lit:{id}`, lit)
				show(`dark:{id}`, not lit)
				-- (Its star on the ice wall burns in a ring of light while its pedestal's lit.)
				show(`starlit:{id}`, lit and not open)
				show(`starwait:{id}`, not lit and not open)
				local take = prompts[`take:{id}`]
				if take then
					take.Enabled = not s.have[id] and not open
				end
				local place = prompts[`place:{id}`]
				if place then
					place.Enabled = not open and not lit
					place.ActionText = if s.have[id] then "Place crystal" else "Needs a crystal"
				end
			end
			if open and not wasOpen and indoor then
				-- The wall just broke while they're here.
				sfx("unlock")
			end
			wasOpen = open
			-- The final chapter: the keepsakes until taken, the carving's seal until all six are laid.
			local p = progress()
			if p >= keepStep and not chapterBuilt and not chapterBuilding then
				task.spawn(buildChapter)
			end
			local bits = player:GetAttribute("IceKeeps")
			for i, k in Cave.KEEPS do
				local got = type(bits) == "string" and string.sub(bits, i, i) == "1"
				show(`keep:{k.id}`, p <= keepStep and not got)
			end
			local shut = p <= keepStep
			if not shut and sealShut == true and indoor then
				-- (Just opened, here in front of it: it grinds down into the floor.)
				sfx("unlock")
				slideSeal()
			else
				show("seal", shut)
				for _, part in tagged["seal"] or {} do
					part.CanCollide = shut and (part.Name == "Seal")
				end
			end
			sealShut = shut
		end

		local function clear()
			if inner then
				inner:Destroy()
			end
			if folder then
				folder:Destroy()
			end
			folder, inner, built, car = nil, nil, false, nil
			table.clear(home)
			chapterBuilt, chapterBuilding, sealShut = false, false, nil
			table.clear(tagged)
			table.clear(crumbles)
			table.clear(prompts)
		end

		-- (Built once the shared car library has arrived: right after joining it may not have, and
		-- the car would be a plain box till the next visit.)
		local function frozenCar(parent: Instance, c: any, len: number, wid: number): Model?
			task.spawn(function()
				local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 120)
				local cars = lib and lib:WaitForChild("Cars", 60)
				if cars then
					ModelShelf.want("Cars", c.model)
					cars:WaitForChild(c.model, 30)
				end
				if not parent.Parent then
					return
				end
				local ok, err = pcall(function()
					local Kit = require(script.Parent.ArcadeKit) :: any
					-- (The Glacier's model arrives with a publish: until then the Wraith stands in.)
					local model = if cars and cars:FindFirstChild(c.model) then c.model else "wraith"
					local m = Kit.car({ model = model, color = "#9fd8ff" }, len, wid, parent)
					m:PivotTo(CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw + math.pi / 2, 0))
					-- Frosted over: paler, a little see-through, as if under the ice.
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							d.Color = d.Color:Lerp(Color3.fromHex("#cfefff"), 0.35)
							d.CastShadow = false
						end
					end
				end)
				if not ok then
					warn("IceCave: frozen car:", err)
				end
			end)
			return nil
		end

		local function build()
			if building or built then
				return
			end
			building = true
			local m = Instance.new("Model")
			m.Name = "FrostfallCavern"
			m.Parent = workspace
			folder = m
			local rooms = Instance.new("Model")
			rooms.Name = "Inside"
			rooms.Parent = m
			inner = rooms
			local count = 0
			local low = Detail.low()
			local function add(p: any, into: Instance)
				if p.fine and low then
					return
				end
				local part = make(p)
				if not part then
					return
				end
				if p.tag then
					tagged[p.tag] = tagged[p.tag] or {}
					table.insert(tagged[p.tag], part)
					home[part] = into
				end
				part.Parent = into
				count += 1
				if count % BUDGET == 0 then
					task.wait()
				end
			end
			for _, p in Cave.entrance() do
				if folder ~= m then
					break
				end
				add(p, m)
			end
			for _, p in Cave.pieces() do
				if folder ~= m then
					break
				end
				add(p, rooms)
			end
			if folder ~= m then
				building = false
				return
			end
			-- The way in: E in the frozen falls.
			local f = Cave.FALLS_PROMPT
			local door = spot(m, "FallsDoor", f.x, f.y, f.z)
			local inP = prompt(door, "Step through the ice", "Frozen falls", 12)
			inP.Triggered:Connect(function()
				IceCave.enter()
			end)
			-- The way out, in the Hall.
			local e = Cave.EXIT
			local out = spot(rooms, "WayOut", e.x, e.y, e.z)
			local outP = prompt(out, "Climb out", "Frozen falls", 14)
			outP.Triggered:Connect(function()
				IceCave.leave()
			end)
			for _, id in Cave.IDS do
				local col = Cave.COLOURS[id]
				local c = Cave.CRYSTALS[id]
				local cs = spot(rooms, "Crystal", c.x, c.y + 3, c.z)
				local take = prompt(cs, "Take crystal", `{col.name} Frost Crystal`, 10)
				take.Triggered:Connect(function()
					if event then
						asked[id] = true
						event:FireServer("take", id)
					end
				end)
				prompts[`take:{id}`] = take
				local p = Cave.PEDESTALS[id]
				local ps = spot(rooms, "Pedestal", p.x, p.y + 6, p.z)
				local place = prompt(ps, "Place crystal", `{col.name} pedestal`, 11)
				place.Triggered:Connect(function()
					local s = Cave.decode(player:GetAttribute("IceCave") :: string?)
					if not s.have[id] then
						toast(`Find the {col.name} Frost Crystal first ❄️`)
						sfx("error")
						return
					end
					if event then
						event:FireServer("place", id)
					end
				end)
				prompts[`place:{id}`] = place
			end
			-- The way back from the Abyss's finish.
			local d = Cave.VOID_DOOR
			local back = spot(rooms, "VoidDoor", d.x, d.y, d.z)
			local backP = prompt(back, "Go back", "Ice tunnel", 10)
			backP.Triggered:Connect(function()
				local s = Cave.VOID_START
				IceCave.move(CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0), true)
			end)
			car = frozenCar(rooms, Cave.CAR, 2.0, 0.9)
			built = true
			building = false
			refresh()
		end
		IceCave.build = build

		-- The final chapter's pieces, once the quest gets that far (and while the cave is built).
		buildChapter = function()
			local m = inner
			if chapterBuilt or chapterBuilding or not built or not m then
				return
			end
			chapterBuilding = true
			local low = Detail.low()
			local count = 0
			for _, p in Cave.chapter() do
				if inner ~= m then
					chapterBuilding = false
					return
				end
				if p.fine and low then
					continue
				end
				local part = make(p)
				if not part then
					continue
				end
				if p.tag then
					tagged[p.tag] = tagged[p.tag] or {}
					table.insert(tagged[p.tag], part)
					home[part] = m
				end
				part.Parent = m
				count += 1
				if count % BUDGET == 0 then
					task.wait()
				end
			end
			if inner ~= m then
				chapterBuilding = false
				return
			end
			-- The Glacier, frozen at the top.
			frozenCar(m, Cave.FREEZE_CAR, 1.6, 0.8)
			-- The way back down from the top.
			local d = Cave.FREEZE_DOOR
			local down = spot(m, "FreezeDoor", d.x, d.y, d.z)
			local downP = prompt(down, "Go back down", "Ice tunnel", 10)
			downP.Triggered:Connect(function()
				local b = Cave.FREEZE_BACK
				IceCave.move(CFrame.new(b.x, b.y, b.z) * CFrame.Angles(0, b.yaw, 0), true)
			end)
			chapterBuilt = true
			chapterBuilding = false
			refresh()
		end

		-- Stepping through the falls: a frosty flash, then you're in the Hall (once it's built).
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
				toast("Hop out of the car to go through the ice 🧊")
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
			if inside and built and inner and folder then
				inner.Parent = folder
			end
			if inside and not built then
				-- (Never into a cave that isn't there: they'd fall through the mountain.)
				unflash(f)
				moving = false
				toast("The ice won't give... try again in a moment 🧊")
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
		IceCave.move = move
		function IceCave.enter()
			local a = Cave.ARRIVE
			move(CFrame.new(a.x, a.y, a.z) * CFrame.Angles(0, a.yaw, 0), true)
		end
		function IceCave.leave()
			local o = Cave.OUTSIDE
			move(CFrame.new(o.x, o.y, o.z) * CFrame.Angles(0, o.yaw, 0), false)
		end

		if event then
			event.OnClientEvent:Connect(function(action: string, id: string, result: string)
				local col = Cave.COLOURS[id]
				local name = if col then col.name else ""
				if action == "take" and result == "took" then
					local s = Cave.decode(player:GetAttribute("IceCave") :: string?)
					local n = 0
					for _ in s.have do
						n += 1
					end
					toast(`{name} Frost Crystal found! ({n}/4) ❄️`)
					sfx("key")
				elseif action == "place" then
					if result == "lit" then
						toast(`The {name} pedestal glows...`)
						sfx("sparkle")
					elseif result == "open" then
						-- (refresh plays the wall breaking: once, not twice.)
						toast("The ice wall shatters! The Frozen Vault is open 🧊")
					elseif result == "wrong" then
						toast("The lights go out... wrong order. The stars on the ice wall show the way ⭐")
						sfx("error")
					end
				end
				refresh()
			end)
		end
		player:GetAttributeChangedSignal("IceCave"):Connect(refresh)
		player:GetAttributeChangedSignal("IceVault"):Connect(refresh)
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)
		player:GetAttributeChangedSignal("IceKeeps"):Connect(refresh)

		-- The Abyss's parkour run.
		-- Whether p stands on hop h (over its top, feet on or just above it).
		local function over(h: any, p: Vector3, margin: number): boolean
			local dx, dz = p.X - h.x, p.Z - h.z
			local c, s = math.cos(h.yaw), math.sin(h.yaw)
			local lx, lz = c * dx - s * dz, s * dx + c * dz
			local up = p.Y - h.y
			return math.abs(lx) < h.w / 2 + margin and math.abs(lz) < h.d / 2 + margin and up > 0 and up < 5.5
		end
		local SHAKE, FALL, BACK = 1, 1.5, 4 -- a cracked slab: shakes, drops, comes back (seconds)
		local function crumble(i: string, dt: number)
			local c = crumbles[i]
			if not c then
				local parts = {}
				for _, part in tagged[i] or {} do
					table.insert(parts, { part = part, cf = part.CFrame, t = part.Transparency, solid = part.CanCollide })
				end
				crumbles[i] = { t = 0, parts = parts }
				sfx("step")
				return
			end
			local before = c.t
			c.t += dt
			if c.t < SHAKE then
				local j = 0.12 + c.t * 0.25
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
					q.part.CFrame = q.cf * CFrame.new(0, -k * k * 14, 0) * CFrame.Angles(k * 0.3, 0, k * 0.2)
					q.part.Transparency = q.t + (1 - q.t) * k
				end
			elseif c.t >= BACK then
				for _, q in c.parts do
					q.part.CFrame = q.cf
					q.part.Transparency = q.t
					q.part.CanCollide = q.solid
				end
				crumbles[i] = nil
			end
		end
		-- The aurora's ribbons swaying slowly over the lake (still with Reduce motion on).
		local ribbons: { { part: BasePart, home: CFrame, ph: number } } = {}
		local swayed = 0
		local function sway(dt: number)
			swayed += dt
			if ribbons[1] == nil or ribbons[1].part.Parent == nil then
				table.clear(ribbons)
				for b = 1, 3 do
					for _, part in tagged[`aurora:{b}`] or {} do
						if part.Parent then
							table.insert(ribbons, { part = part, home = part:GetAttribute("Home") or part.CFrame, ph = b * 2.1 })
							part:SetAttribute("Home", part:GetAttribute("Home") or part.CFrame)
						end
					end
				end
			end
			for _, r in ribbons do
				r.part.CFrame = r.home * CFrame.new(math.sin(swayed * 0.11 + r.ph) * 5, math.sin(swayed * 0.17 + r.ph) * 0.8, 0) * CFrame.Angles(0, math.sin(swayed * 0.08 + r.ph) * 0.05, 0)
			end
		end
		RunService.Heartbeat:Connect(function(dt)
			if not indoor or not built then
				return
			end
			if not Motion.reduced() then
				sway(dt)
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			for i in crumbles do
				crumble(i, dt)
			end
			if not (root and humanoid) or humanoid.Health <= 0 or dying then
				return
			end
			local p = root.Position
			-- Into the void: you die (Kegan's rule), and come back at the start or the checkpoint.
			local void = Cave.voidAt(p.X, p.Y, p.Z)
			if void then
				-- Lost in the void: the screen drops to black and you're back on the start, the
				-- checkpoint, or the Gallery floor at once (Kegan: no trip to the town and back).
				dying = true
				local to = if void == "chasm" then Cave.CHASM_BACK elseif checkpoint then Cave.CHECKPOINT else Cave.VOID_START
				local back = CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw, 0)
				sfx("error")
				task.spawn(function()
					local f = flash("#000000", 0.2)
					task.wait(0.25)
					if character and character.Parent then
						CheckpointWarp.place(character, back)
					end
					toast(if void == "chasm" then "Lost in the void! ☠" elseif checkpoint then "Lost in the void! ☠ Back to the checkpoint" else "Lost in the void! ☠ Back to the start")
					task.wait(0.3)
					unflash(f)
					dying = false
				end)
				return
			end
			for i, h in Cave.HOPS do
				if h.kind == "check" and not checkpoint and over(h, p, 0.5) then
					checkpoint = true
					toast("Checkpoint! ✓")
					sfx("sparkle")
				elseif h.kind == "crumble" and not crumbles[`crumble:{i}`] and over(h, p, 0.8) then
					crumble(`crumble:{i}`, 0)
				end
			end
			-- The Deep Freeze: a fall too far below the start or the last checkpoint brings you back.
			if chapterBuilt and Cave.inFreeze(p.X, p.Y, p.Z) then
				if Cave.freezeFell(p.X, p.Y, p.Z, freezeBase) then
					dying = true
					local to = freezeBack
					local back = CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw, 0)
					sfx("error")
					task.spawn(function()
						local f = flash("#000000", 0.2)
						task.wait(0.25)
						if character and character.Parent then
							CheckpointWarp.place(character, back)
						end
						toast(if to == Cave.FREEZE_START then "Lost in the Deep Freeze! ☠ Back to the start" else "Lost in the Deep Freeze! ☠ Back to the checkpoint")
						task.wait(0.3)
						unflash(f)
						dying = false
					end)
					return
				end
				local n = 0
				for i, h in Cave.FREEZE_HOPS do
					if h.kind == "check" then
						n += 1
						if h.y > freezeBase and over(h, p, 0.5) then
							freezeBase = h.y
							freezeBack = Cave.FREEZE_CHECKS[n]
							toast(`Checkpoint {n} of {#Cave.FREEZE_CHECKS}! ✓`)
							sfx("sparkle")
						end
					elseif h.kind == "crumble" and not crumbles[`fcrumble:{i}`] and over(h, p, 0.8) then
						crumble(`fcrumble:{i}`, 0)
					end
				end
			end
		end)
		-- (A new avatar, after a reset, starts fresh.)
		player.CharacterAdded:Connect(function()
			dying = false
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
				(require(placeSounds :: any) :: any).place("iceCave", function(p: Vector3): number
					return if Cave.inside(p.X, p.Y, p.Z) then Cave.depth(p.X, p.Y, p.Z) else 0
				end)
			end)
		end
		local greeted = false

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
			local inside = Cave.inside(p.X, p.Y, p.Z)
			if inside or Cave.near(p.X, p.Z) then
				if not built and not building then
					task.spawn(build)
				end
			elseif folder and not Cave.near(p.X, p.Z, Cave.NEAR + DROP) then
				clear()
			end
			-- The rooms: in the world inside or by the falls, taken out again past INNER (+ a margin).
			if inner and folder then
				local want = inside or Cave.near(p.X, p.Z, if inner.Parent then INNER + 40 else INNER)
				local into = if want then folder else nil
				if inner.Parent ~= into then
					inner.Parent = into
				end
			end
			if inside ~= indoor then
				indoor = inside
				-- (Left the cave: the run starts over next time; not while dying and coming back.)
				if not inside and not dying then
					checkpoint = false
					freezeBase, freezeBack = Cave.FREEZE_HOPS[1].y, Cave.FREEZE_START
				end
				-- (Leaving, only our own light goes, never another place's: see client/Catacombs.)
				-- (Frost in the air goes with the light.)
				if inside then
					DayNight.setIndoor(INDOOR)
					MineAir.start("frost", CFrame.new(p), {})
				else
					MineAir.stop()
					if DayNight.indoor == INDOOR then
						DayNight.setIndoor(nil)
					end
				end
				-- (The HUD's town buttons step aside while you explore: client/Hud EXPLORE_HIDE.)
				game:GetService("Players").LocalPlayer:SetAttribute("ExploringIceCave", inside or nil)
				if inside and not greeted then
					greeted = true
					if banner and type(banner.show) == "function" then
						pcall(banner.show, "Frostfall Cavern", "A secret ice cave", "🧊", true)
					end
				end
			end
		end)
	end)
end

return IceCave
