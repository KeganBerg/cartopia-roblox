--!strict
-- Hollow Pines Funland on this player's screen (the park is shared/ThemePark; server/ThemePark
-- checks the Golden Tickets): built on this client only while the player is near it, a couple of
-- hundred parts a frame so it never hitches; from further off only the Big Wheel's and the
-- Thunder Pine's outlines (pieces marked far), seen over the pines.
--
--   - the three Golden Tickets to take (E), and Madame Zara's fortune machine to feed them to (E),
--     drawn as the player's "ThemePark" attribute says (what they have, the power on or not);
--   - with the power back: every bulb lit, the carousel turning, the funhouse's barrel rolling,
--     Laughing Jack's head following you, the Big Wheel's cage gate open;
--   - the funhouse's own light while inside (DayNight's indoor light);
--   - the climbs (the Thunder Pine's lift hill, the Big Wheel): a long fall fades to black and puts
--     you back at the climb's start or its last checkpoint (no trip back down on foot);
--   - "SECRET FOUND" the first time in.
--   Phones and low graphics leave out the extra detail (pieces marked fine).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Park = require(Shared:WaitForChild("ThemePark")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any

local ThemePark = {}

local BUDGET = 200 -- parts built a frame
local DROP = 150 -- studs past Park.NEAR before the park is cleared again
local FALLING = -55 -- studs a second down that count as a fall on a climb (a missed hop is less)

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
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	elseif p.seat then
		-- (A ride's seat, unseen: client/ThemePark seats you on it from its prompt.)
		part = Instance.new("Seat")
	elseif p.s == "Truss" then
		-- (Climbable: the Big Wheel's ladders.)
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
		-- (The notes left about are handwritten.)
		label.FontFace = Font.fromEnum(if p.font == "hand" then Enum.Font.PermanentMarker else Enum.Font.LuckiestGuy)
		if not p.tc then
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = Color3.fromHex("#0d1b2a")
			stroke.Parent = label
		end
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

-- Laughing Jack's funhouse: dim and purple, its lamps doing the lighting.
local INDOOR = {
	ambient = Color3.fromHex("#4a3a5a"),
	brightness = 0,
	exposure = -0.2,
	bloom = 0.35,
	threshold = 1.5,
	saturation = 0.1,
	contrast = 0.08,
	fog = Color3.fromHex("#1a1020"),
	fogStart = 60,
	fogEnd = 260,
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

-- A black fade over the screen (a fall), then back.
local function fade(): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ParkFade"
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
	TweenService:Create(f, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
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

-- Sits the local player on one of the park's seats (made on this screen only: if Roblox won't
-- seat them on it, weld them to it as a seat would; jumping lets go). done() runs once they're off.
local function sitOn(seat: Seat, done: () -> ())
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or hum.SeatPart or hum.Sit or hum.Health <= 0 then
		done()
		return
	end
	pcall(function()
		seat:Sit(hum)
	end)
	task.wait(0.15)
	if hum.SeatPart ~= seat and seat.Parent then
		root.CFrame = seat.CFrame * CFrame.new(0, 1.5, 0)
		local weld = Instance.new("Weld")
		weld.Name = "SeatWeld"
		weld.Part0 = seat
		weld.Part1 = root
		weld.C0 = CFrame.new(0, 0.5 + root.Size.Y / 2, 0)
		weld.Parent = seat
		hum.Sit = true
	end
	local finished = false
	local conns: { RBXScriptConnection } = {}
	local function off()
		if finished then
			return
		end
		finished = true
		for _, conn in conns do
			conn:Disconnect()
		end
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		if hum.Parent and hum.Sit and not hum.SeatPart then
			hum.Sit = false
		end
		done()
	end
	table.insert(conns, hum:GetPropertyChangedSignal("Sit"):Connect(function()
		if not hum.Sit then
			off()
		end
	end))
	table.insert(conns, seat.Destroying:Connect(off))
	table.insert(conns, hum.Died:Connect(off))
	if not hum.Sit then
		off()
	end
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

function ThemePark.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("ThemePark", 30) :: RemoteEvent?

		local folder: Model? = nil
		local farFolder: Model? = nil
		local built = false
		local building = false
		local tagged: { [string]: { BasePart } } = {}
		local homes: { [BasePart]: CFrame } = {}
		local prompts: { [string]: ProximityPrompt } = {}
		local indoor = false
		local powered = false
		local spinAngle, barrelAngle = 0, 0
		-- The rides: each seat and its prompt, the Big Wheel's turning parts and gondolas.
		local seats: { { seat: Seat, kind: string, prompt: ProximityPrompt? } } = {}
		local wheelParts: { BasePart } = {}
		local cabParts: { [number]: { BasePart } } = {}
		local turning = false
		local wheelAngle = 0
		local riding = false

		local function state(): (any, boolean, boolean)
			local s = Park.decode(player:GetAttribute("ThemePark") :: string?)
			local done = (Quests.decode(player:GetAttribute("SideQuests") :: string?)["funland"] or 0) >= Quests.DONE
			return s, s.power or done or player:GetAttribute("ParkPower") == true, done
		end

		-- Shows each tagged piece as things stand, and each prompt only when it can be used.
		local function refresh()
			if not built or not folder then
				return
			end
			local s, power, done = state()
			local function show(tag: string, on: boolean)
				for _, part in tagged[tag] or {} do
					part.Parent = if on then folder else nil
				end
			end
			show("on", power)
			show("off", not power)
			show("gate", not power)
			show("gateOpen", power)
			show("chestShut", not done)
			show("chestOpen", done)
			show("gangFar", not done)
			show("gangShort", done)
			-- Ride prompts: the horses with the power on, the gondolas once the wheel turns again.
			for _, s in seats do
				if s.prompt then
					s.prompt.Enabled = not riding and (if s.kind == "wheel" then done else power)
				end
			end
			if done and not turning then
				-- (It starts from where it stopped in 1987.)
				for _, part in wheelParts do
					homes[part] = part.CFrame
				end
				for _, list in cabParts do
					for _, part in list do
						homes[part] = part.CFrame
					end
				end
				wheelAngle = 0
				turning = true
			end
			for _, id in Park.IDS do
				local have = s.have[id] or power
				show(`ticket:{id}`, not have)
				local take = prompts[`take:{id}`]
				if take then
					take.Enabled = not have
				end
			end
			local feed = prompts.feed
			if feed then
				feed.Enabled = not power
				feed.ActionText = `Feed tickets ({Park.count(s)}/{#Park.IDS})`
			end
			local chest = prompts.chest
			if chest then
				chest.Enabled = not power
			end
			if power and not powered then
				-- (The rides stop where they are and start again from there.)
				for _, tag in { "spin", "barrel", "jack" } do
					for _, part in tagged[tag] or {} do
						homes[part] = part.CFrame
						if tag == "barrel" then
							part.CanCollide = false
						end
					end
				end
			end
			powered = power
		end

		local function clear()
			if folder then
				folder:Destroy()
			end
			folder, built = nil, false
			table.clear(tagged)
			table.clear(homes)
			table.clear(prompts)
			table.clear(seats)
			table.clear(wheelParts)
			table.clear(cabParts)
			powered, turning = false, false
		end

		local function buildFar()
			if farFolder then
				return
			end
			local m = Instance.new("Model")
			m.Name = "FunlandFar"
			m.Parent = workspace
			farFolder = m
			for i, p in Park.farPieces() do
				make(p).Parent = m
				if i % BUDGET == 0 then
					task.wait()
				end
			end
		end
		local function clearFar()
			if farFolder then
				farFolder:Destroy()
				farFolder = nil
			end
		end

		local function build()
			if building or built then
				return
			end
			building = true
			local m = Instance.new("Model")
			m.Name = "HollowPinesFunland"
			m.Parent = workspace
			folder = m
			local count = 0
			local low = Detail.low()
			for _, p in Park.pieces() do
				if folder ~= m then
					break
				end
				if p.fine and low then
					continue
				end
				local part = make(p)
				if p.tag then
					tagged[p.tag] = tagged[p.tag] or {}
					table.insert(tagged[p.tag], part)
				end
				if p.turn == "wheel" then
					table.insert(wheelParts, part)
				end
				if p.ride ~= nil then
					cabParts[p.ride] = cabParts[p.ride] or {}
					table.insert(cabParts[p.ride], part)
				end
				if p.seat then
					table.insert(seats, { seat = part :: any, kind = p.seat })
				end
				part.Parent = m
				count += 1
				if count % BUDGET == 0 then
					task.wait()
				end
			end
			if folder ~= m then
				building = false
				return
			end
			for _, id in Park.IDS do
				local t = Park.TICKETS[id]
				local a = spot(m, "Ticket", t.x, t.y + 3, t.z)
				local take = prompt(a, "Take", "Golden Ticket", 9)
				take.Triggered:Connect(function()
					if event then
						event:FireServer("take", id)
					end
				end)
				prompts[`take:{id}`] = take
			end
			local z = Park.ZARA_AT
			local zara = spot(m, "Zara", z.x, z.y + 4, z.z)
			local feed = prompt(zara, "Feed tickets", "Madame Zara", 10)
			feed.Triggered:Connect(function()
				local s = Park.decode(player:GetAttribute("ThemePark") :: string?)
				if Park.count(s) < #Park.IDS then
					toast(`Zara wants 3 Golden Tickets 🎟 You have {Park.count(s)}`)
					sfx("error")
					return
				end
				if event then
					event:FireServer("feed")
				end
			end)
			prompts.feed = feed
			-- The cage at the Big Wheel's foot: what it needs, if they try it before the power.
			local c = Park.CAGE
			local cx, cy, cz = Park.W(c.u0 - 1, 4, (c.v0 + c.v1) / 2)
			local cage = spot(m, "Cage", cx, cy, cz)
			local chest = prompt(cage, "Open", "Service cage", 9)
			chest.Triggered:Connect(function()
				toast("Locked. No power... the fortune machine on the midway might know why 🔮")
				sfx("error")
			end)
			prompts.chest = chest
			-- The rides' seats: a prompt on each (it goes round with the seat).
			for _, s in seats do
				local horse = s.kind == "horse"
				local ride = prompt(s.seat, "Ride", if horse then "Carousel horse" else "Big Wheel gondola", if horse then 7 else 9)
				ride.Enabled = false
				ride.Triggered:Connect(function()
					if riding then
						return
					end
					riding = true
					refresh()
					task.spawn(sitOn, s.seat, function()
						riding = false
						refresh()
					end)
					sfx("click")
				end)
				s.prompt = ride
			end
			built = true
			building = false
			clearFar()
			refresh()
		end

		if event then
			event.OnClientEvent:Connect(function(action: string, id: string, result: string)
				if action == "take" and result == "took" then
					local s = Park.decode(player:GetAttribute("ThemePark") :: string?)
					local n = Park.count(s)
					toast(if n < #Park.IDS then `Golden Ticket found! ({n}/3) 🎟` else "All 3 Golden Tickets! Take them to Madame Zara 🔮")
					sfx("sparkle")
				elseif action == "feed" and result == "power" then
					toast("The lights blaze on! The Big Wheel's cage swings open 🎡")
					sfx("unlock")
				elseif action == "feed" and result == "need" then
					toast("Zara wants all 3 Golden Tickets 🎟")
					sfx("error")
				end
				refresh()
			end)
		end
		player:GetAttributeChangedSignal("ThemePark"):Connect(refresh)
		player:GetAttributeChangedSignal("ParkPower"):Connect(refresh)
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)

		-- With the power on: the carousel turns, the barrel rolls, Jack watches you.
		local carousel = Park.CAROUSEL
		local px, _, pz = Park.W(carousel.u, 0, carousel.v)
		local b = Park.BARREL
		local bx, by, bz = Park.W((b.u0 + b.u1) / 2, 0, b.v)
		local function turnAll(tag: string, pivot: CFrame, by: CFrame)
			local list = tagged[tag]
			if not list then
				return
			end
			local parts, frames = {}, {}
			for _, part in list do
				local home = homes[part]
				if home and part.Parent then
					table.insert(parts, part)
					table.insert(frames, pivot * by * pivot:Inverse() * home)
				end
			end
			if #parts > 0 then
				workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
		local jackPivot: Vector3? = nil
		local jackYaw = 0
		local axle = Park.WHEEL_AXLE
		local axlePos = Vector3.new(axle.x, axle.y, axle.z)
		RunService.Heartbeat:Connect(function(dt)
			if not built or not turning then
				return
			end
			-- The Big Wheel, turning again (only while someone could see it, or rides it).
			local cam = workspace.CurrentCamera
			local camAt = if cam then cam.CFrame.Position else Vector3.zero
			if not riding and (camAt - Vector3.new(axlePos.X, camAt.Y, axlePos.Z)).Magnitude > 320 then
				return
			end
			wheelAngle = (wheelAngle + dt * Park.WHEEL_SPEED) % (math.pi * 2)
			local pivot = CFrame.new(axlePos)
			local turn = pivot * CFrame.Angles(0, 0, wheelAngle) * pivot:Inverse()
			local parts, frames = {}, {}
			for _, part in wheelParts do
				local home = homes[part]
				if home and part.Parent then
					table.insert(parts, part)
					table.insert(frames, turn * home)
				end
			end
			for k, list in cabParts do
				local dx, dy = Park.gondolaShift(k, wheelAngle)
				local shift = Vector3.new(dx, dy, 0)
				for _, part in list do
					local home = homes[part]
					if home and part.Parent then
						table.insert(parts, part)
						table.insert(frames, home + shift)
					end
				end
			end
			if #parts > 0 then
				workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end)
		RunService.Heartbeat:Connect(function(dt)
			if not built or not powered then
				return
			end
			local cam = workspace.CurrentCamera
			local camAt = if cam then cam.CFrame.Position else Vector3.zero
			-- (Only while someone could see it: within 260 studs.)
			if (camAt - Vector3.new(px, camAt.Y, pz)).Magnitude > 260 then
				return
			end
			spinAngle = (spinAngle + dt * 0.35) % (math.pi * 2)
			turnAll("spin", CFrame.new(px, 0, pz), CFrame.Angles(0, spinAngle, 0))
			barrelAngle = (barrelAngle + dt * 0.6) % (math.pi * 2)
			turnAll("barrel", CFrame.new(bx, by + 0.5 + b.r, bz), CFrame.Angles(barrelAngle, 0, 0))
			local head = (tagged.jack or {})[1]
			if head and homes[head] then
				jackPivot = jackPivot or (homes[head] :: CFrame).Position
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and jackPivot then
					local d = root.Position - jackPivot
					-- (He looks +x at rest; turns up to 70 degrees either way.)
					local want = math.clamp(math.atan2(-d.Z, d.X), -1.2, 1.2)
					jackYaw += (want - jackYaw) * math.min(1, dt * 3)
					turnAll("jack", CFrame.new(jackPivot), CFrame.Angles(0, jackYaw, 0))
				end
			end
		end)

		-- The climbs: a long fall puts you back at the start or the last checkpoint.
		local climbCheck: { [string]: number } = { coaster = 0, wheel = 0 }
		local dying = false
		RunService.Heartbeat:Connect(function()
			if not built or dying then
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if riding or not (root and humanoid) or humanoid.Health <= 0 or humanoid.SeatPart then
				return
			end
			local p = root.Position
			local which = Park.climbAt(p.X, p.Z)
			if not which then
				return
			end
			local feet = p.Y - 3
			local c = Park.checkpoint(which, p.X, feet, p.Z)
			if c > climbCheck[which] then
				climbCheck[which] = c
				toast("Checkpoint! ✓")
				sfx("sparkle")
			end
			if feet - Park.CENTRE.y < Park.CLIMB_FROM or root.AssemblyLinearVelocity.Y > FALLING then
				return
			end
			-- (Once the climb's prize is theirs, they may jump down as they like.)
			local s, power = state()
			if (which == "coaster" and (s.have.c or power)) or (which == "wheel" and select(3, state())) then
				return
			end
			dying = true
			local to = Park.backTo(which, climbCheck[which])
			task.spawn(function()
				local f = fade()
				sfx("error")
				task.wait(0.25)
				if character and character.Parent then
					character:PivotTo(CFrame.new(to.x, to.y + 3, to.z) * CFrame.Angles(0, to.yaw, 0))
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
				end
				toast(if climbCheck[which] > 0 then "Whoa! Back to the checkpoint" else "Whoa! Back to the start")
				task.wait(0.3)
				unfade(f)
				dying = false
			end)
		end)
		player.CharacterAdded:Connect(function()
			dying = false
		end)

		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local greeted = false
		local inPark = false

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
			if Park.near(p.X, p.Z) then
				if not built and not building then
					task.spawn(build)
				end
			elseif folder and not Park.near(p.X, p.Z, Park.NEAR + DROP) then
				clear()
			end
			if not built and not building and Park.near(p.X, p.Z, Park.FAR) then
				task.spawn(buildFar)
			elseif farFolder and not Park.near(p.X, p.Z, Park.FAR + DROP) then
				clearFar()
			end
			local inside = Park.inside(p.X, p.Z)
			if inside ~= inPark then
				inPark = inside
				if not inside then
					climbCheck.coaster, climbCheck.wheel = 0, 0
				elseif not greeted then
					greeted = true
					if banner and type(banner.show) == "function" then
						pcall(banner.show, "Hollow Pines Funland", "Closed since 1987", "🎡", true)
					end
				end
			end
			local fun = Park.inFunhouse(p.X, p.Y, p.Z)
			if fun ~= indoor then
				indoor = fun
				DayNight.setIndoor(if fun then INDOOR else nil)
			end
		end)
	end)
end

return ThemePark
