--!strict
-- After Dark, the night street meet, on this player's screen (shared/AfterDark): while the game's
-- clock says night, tonight's spot is dressed for the meet when you come within AfterDark.DRAW of
-- it: the Night Owls' banner gantry, light towers sweeping their coloured lamps over the crowd,
-- neon along the edges, the DJ's corner and camper, string lights, the show cars (the game's own
-- car models at the size they're driven, each in its paint with an underglow) and the crowd
-- standing round them (client/QuestFolk's townsfolk), with Nova by the DJ. It dissolves in as it's
-- built (client/FadeIn) and away again at dawn. A tall soft cyan beacon over the meet shows where
-- it is from across the city (from past NEAR, till you're there).
-- Phones and low graphics (client/Detail): no "fine" pieces, half the crowd, no neon lights.
-- The beat: client/Sounds/AfterDark. The AFTER DARK card and the GPS: client/Popups/AfterDark.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any

local AfterDark = {}
-- (Set by client/Popups/AfterDark: talking to Nova opens your Street Rep card.)
AfterDark.onNova = nil :: (() -> ())?

local player = Players.LocalPlayer
local CAR_SCALE = 0.8 -- the size cars are driven at (server/Drive.SCALE)
local POSE = 140 -- the crowd moves (breathes, looks round) within this of the camera

-- The meet now: open, tonight's spot, the cops coming, seconds to dawn (shared/AfterDark.now).
function AfterDark.state(nowMs: number?): (boolean, any, boolean, number)
	local now = nowMs or workspace:GetServerTimeNow() * 1000
	return AD.now(now, clock.isNight(now) == true, clock.nextPhaseAt(0.7, now))
end

local RAID_RED = Color3.fromHex("#ff3b4a")
local RAID_BLUE = Color3.fromHex("#3b6bff")

local function frameOf(spot: any): CFrame
	return CFrame.new(spot.x, spot.y, spot.z) * CFrame.Angles(0, spot.yaw, 0)
end
AfterDark.frameOf = frameOf

-- A show car: the model at the size it's driven, its paint, an underglow under it and a solid
-- invisible box round it (cars stop at it; the model's own parts don't collide). nil while its
-- meshes are still on their way (built again next look).
function AfterDark.showCar(entry: { any }, frame: CFrame, parent: Instance, lit: boolean): Model?
	local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
	local Paint = require(Shared.Models:WaitForChild("Paint")) :: any
	local id = entry[4]
	if Builder.complete and not Builder.complete(id) then
		return nil
	end
	local m: Model? = Builder.build(id)
	if not m then
		return nil
	end
	local model = m :: Model
	model:SetAttribute("WheelsOf", id) -- (whose wheels to roll, for the race and the battle)
	pcall(function()
		Paint.apply(model, Paint.jobOf({ color = entry[5] }))
	end)
	if math.abs(model:GetScale() - CAR_SCALE) > 1e-3 then
		model:ScaleTo(CAR_SCALE)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local at = frame * CFrame.new(entry[1], 0, entry[2]) * CFrame.Angles(0, entry[3], 0)
	model:PivotTo(at)
	local cf, size = model:GetBoundingBox()
	local hit = Instance.new("Part")
	hit.Name = "Hit"
	hit.Anchored = true
	hit.Transparency = 1
	hit.CanTouch = false
	hit.Size = Vector3.new(size.X * 0.92, size.Y * 0.8, size.Z * 0.95)
	hit.CFrame = cf
	hit.Parent = model
	-- The underglow: a thin glowing plate under the body and its light on the ground.
	local glow = Instance.new("Part")
	glow.Name = "Underglow"
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.CastShadow = false
	glow.Material = Enum.Material.Neon
	glow.Color = Color3.fromHex(entry[6])
	glow.Transparency = 0.35
	glow.Size = Vector3.new(size.X * 0.7, 0.08, size.Z * 0.78)
	glow.CFrame = at * CFrame.new(0, 0.22, 0)
	glow.Parent = model
	if lit then
		local light = Instance.new("PointLight")
		light.Color = glow.Color
		light.Range = math.max(size.X, size.Z) * 0.75
		light.Brightness = 1.6
		light.Shadows = false
		light.Parent = glow
	end
	model.Parent = parent
	return model
end
local showCar = AfterDark.showCar

-- The lamps on the towers: a SpotLight out of each lens (its face toward the meet), their
-- brightness breathing gently with the beat (no hard flashes: Kegan's rule).
-- soft: Car of the Night's two lamps over the turntable, gentle and steady so the car under them
-- keeps its own paint (Kegan 2026-12-25: the car on it looked washed out).
local function lightLens(part: BasePart, colour: string, soft: boolean?)
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Right
	s.Color = Color3.fromHex(colour)
	s.Range = if soft then 24 else 60
	s.Angle = if soft then 40 else 55
	s.Brightness = if soft then 0.9 else 2.4
	s.Shadows = false
	s.Parent = part
	-- (A soft beam out of the lens: a Beam from the lens to a point down the light's way.)
	local a0 = Instance.new("Attachment")
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(26, 0, 0)
	a1.Parent = part
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(Color3.fromHex(colour))
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, if soft then 0.8 else 0.62), NumberSequenceKeypoint.new(1, 1) })
	b.Width0, b.Width1 = 1.1, 9
	b.FaceCamera = true
	b.Segments = 1
	b.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	b.TextureMode = Enum.TextureMode.Stretch
	b.Name = "Beam"
	b.Parent = part
end

export type Meet = {
	spot: any,
	model: Model,
	folk: { any },
	lamps: { SpotLight },
	pending: { { any } }, -- show cars whose meshes haven't come yet
	nova: any?,
	frame: CFrame,
}

-- Builds tonight's meet at spot into parent. opts: { phone = bool, people = bool (default true) }.
function AfterDark.build(spot: any, parent: Instance, opts: { [string]: any }?): Meet
	local o = opts or {}
	local Farmland = require(script.Parent.Farmland) :: any
	local QuestFolk = require(script.Parent.QuestFolk) :: any
	local lay = AD.layout(spot)
	local frame = frameOf(spot)
	local model = Instance.new("Model")
	model.Name = "AfterDark"
	local props = Instance.new("Model")
	props.Name = "Props"
	props.Parent = model
	local lamps: { SpotLight } = {}
	local phone = o.phone == true
	local neonLit = 0
	for _, p in lay.pieces do
		if phone and p.lod == "fine" then
			continue
		end
		local part = Farmland.make(p, frame) :: BasePart
		part.CastShadow = false
		if p.spot then
			lightLens(part, p.spot, p.soft)
			local s = part:FindFirstChildOfClass("SpotLight")
			-- (The soft ones keep steady: no beat, no raid colours.)
			if s and not p.soft then
				table.insert(lamps, s)
			end
		elseif p.n == "OwlNeon" and not phone and neonLit < 8 then
			-- (A soft light along a few of the neon strips; the rest glow on their own.)
			neonLit += 1
			local l = Instance.new("PointLight")
			l.Color = part.Color
			l.Range = 14
			l.Brightness = 0.9
			l.Shadows = false
			l.Parent = part
		end
		part.Parent = props
	end
	-- (A warm light under the DJ's canopy.)
	local music = lay.music
	do
		local a = Instance.new("Part")
		a.Name = "DjLight"
		a.Anchored = true
		a.CanCollide = false
		a.CanQuery = false
		a.CanTouch = false
		a.Transparency = 1
		a.Size = Vector3.new(1, 1, 1)
		a.CFrame = frame * CFrame.new(music[1], 7.6, music[3])
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex("#ffd6a0")
		l.Range = 16
		l.Brightness = 1.4
		l.Shadows = false
		l.Parent = a
		a.Parent = props
	end
	local cars = Instance.new("Model")
	cars.Name = "Cars"
	cars.Parent = model
	local pending = {}
	for i, c in lay.cars do
		if phone and i % 2 == 0 and not c[7] then
			continue
		end
		if not showCar(c, frame, cars, not phone) then
			table.insert(pending, c)
		end
	end
	local folk = {}
	-- A solid invisible post round each person, so cars stop at them as at the show cars
	-- (the figures' own parts don't collide; play-test 2026-12-24: the crowd stood in your car).
	local function folkHit(cf: CFrame, parent: Instance)
		local hit = Instance.new("Part")
		hit.Name = "FolkHit"
		hit.Shape = Enum.PartType.Cylinder
		hit.Size = Vector3.new(6, 2.6, 2.6)
		hit.CFrame = cf * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0, math.pi / 2)
		hit.Anchored = true
		hit.Transparency = 1
		hit.CanQuery = false
		hit.CanTouch = false
		hit.CastShadow = false
		hit.Parent = parent
	end
	if o.people ~= false then
		local crowd = Instance.new("Model")
		crowd.Name = "Crowd"
		crowd.Parent = model
		for i, pp in lay.people do
			if phone and i % 2 == 0 then
				continue
			end
			local look = AD.LOOKS[pp[4]]
			local cf = frame * CFrame.new(pp[1], 0, pp[2]) * CFrame.Angles(0, pp[3], 0)
			local ok, f = pcall(QuestFolk.build, `afterdark:{spot.id}:{i}`, look, cf, crowd)
			if ok and f then
				folkHit(cf, crowd)
				if look.hold then
					pcall(QuestFolk.setHold, f, look.hold)
				end
				table.insert(folk, f)
			end
		end
	end
	local nova = nil
	do
		local n = lay.nova
		local cf = frame * CFrame.new(n.u, 0, n.v) * CFrame.Angles(0, n.turn, 0)
		local ok, f = pcall(QuestFolk.build, "afterdark:nova", AD.LOOKS.nova, cf, model)
		if ok and f then
			folkHit(cf, model)
			nova = f
			table.insert(folk, f)
			-- Talk to Nova (E): your Street Rep card (client/Popups/AfterDark).
			if o.prompt ~= false and f.head then
				local p = Instance.new("ProximityPrompt")
				p.ActionText = "Talk"
				p.ObjectText = "Nova"
				p.KeyboardKeyCode = Enum.KeyCode.E
				p.GamepadKeyCode = Enum.KeyCode.ButtonX
				p.HoldDuration = 0
				p.MaxActivationDistance = 14
				p.RequiresLineOfSight = false
				p.Triggered:Connect(function()
					if AfterDark.onNova then
						pcall(AfterDark.onNova)
					end
				end)
				p.Parent = f.head
			end
		end
	end
	model.Parent = parent
	return { spot = spot, model = model, folk = folk, lamps = lamps, pending = pending, nova = nova, frame = frame }
end

-- One frame of the meet: the crowd's idle motion near the camera, the lamps breathing with the
-- beat, show cars whose meshes have come in since.
function AfterDark.step(meet: Meet, t: number, eye: Vector3?, phone: boolean?)
	local QuestFolk = require(script.Parent.QuestFolk) :: any
	local near = eye == nil or (eye - meet.frame.Position).Magnitude < POSE + meet.spot.reach
	if near then
		for _, f in meet.folk do
			pcall(QuestFolk.update, f, t, eye)
		end
	end
	-- (About 100 beats a minute; each lamp a little behind the last, so the light rolls round.)
	-- (The dawn raid's last minute, client/AfterDarkRaid: police red and blue, easing from one to
	-- the other lamp by lamp, never a hard flash.)
	local raid = false
	pcall(function()
		raid = (require(script.Parent.AfterDarkRaid) :: any).on()
	end)
	for i, s in meet.lamps do
		local k = 0.5 + 0.5 * math.sin(t * math.pi * 2 * (100 / 60 / 2) - i * 0.7)
		s.Brightness = 1.6 + 1.4 * k * k
		if raid then
			if s:GetAttribute("Was") == nil then
				s:SetAttribute("Was", s.Color)
			end
			local w = 0.5 + 0.5 * math.sin(t * math.pi * 2 * 0.9 + i * math.pi)
			s.Color = RAID_RED:Lerp(RAID_BLUE, w * w * (3 - 2 * w))
		elseif s:GetAttribute("Was") ~= nil then
			s.Color = s:GetAttribute("Was") :: Color3
			s:SetAttribute("Was", nil)
		end
	end
	if #meet.pending > 0 and (math.floor(t * 2) % 4 == 0) then
		local cars = meet.model:FindFirstChild("Cars")
		local still = {}
		for _, c in meet.pending do
			if not cars or not showCar(c, meet.frame, cars, phone ~= true) then
				table.insert(still, c)
			end
		end
		meet.pending = still
	end
end

-- ---- In the game -------------------------------------------------------------------------------

local current: Meet? = nil
local beacon: BasePart? = nil

-- The beacon over tonight's meet: a tall soft cyan column, seen from across the city.
local function setBeacon(spot: any?, show: boolean)
	if not show or not spot then
		if beacon then
			beacon:Destroy()
			beacon = nil
		end
		return
	end
	if beacon and beacon:GetAttribute("Spot") == spot.id then
		return
	end
	if beacon then
		beacon:Destroy()
	end
	local p = Instance.new("Part")
	p.Name = "AfterDarkBeacon"
	p:SetAttribute("Spot", spot.id)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(spot.x, spot.y + 2, spot.z)
	local a0 = Instance.new("Attachment")
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 420, 0)
	a1.Parent = p
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Color = ColorSequence.new(Color3.fromHex(AD.CYAN), Color3.fromHex(AD.PINK))
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.7, 0.85), NumberSequenceKeypoint.new(1, 1) })
	b.Width0, b.Width1 = 10, 18
	b.FaceCamera = true
	b.Segments = 1
	b.Parent = p
	p.Parent = workspace
	beacon = p
end

local function eyeNow(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

function AfterDark.start()
	local Detail = require(script.Parent.Detail) :: any
	local FadeIn = require(script.Parent.FadeIn) :: any
	local holder = Instance.new("Folder")
	holder.Name = "AfterDarkMeet"
	holder.Parent = workspace
	local acc = 1
	RunService.Heartbeat:Connect(function(dt: number)
		local t = os.clock()
		local eye = eyeNow()
		if current then
			AfterDark.step(current, t, eye, Detail.phone() or Detail.low())
		end
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		local ok, err = pcall(function()
			local open, spot = AfterDark.state()
			local d = if eye then (Vector3.new(spot.x, spot.y, spot.z) - eye).Magnitude else math.huge
			-- (Shared: whether the meet's on, for the card, the sound and the rest.)
			workspace:SetAttribute("AfterDark", if open then spot.id else nil)
			setBeacon(spot, open and d > AD.NEAR and player:GetAttribute("Racing") ~= true)
			local want = open and d < AD.DRAW
			if want and current and current.spot ~= spot then
				FadeIn.out(current.model)
				current = nil
			end
			if want and not current then
				local phone = Detail.phone() or Detail.low()
				current = AfterDark.build(spot, holder, { phone = phone })
				FadeIn.show((current :: Meet).model)
			elseif not want and current and (not open or d > AD.DRAW + 60) then
				FadeIn.out(current.model)
				current = nil
			end
		end)
		if not ok then
			warn("AfterDark:", err)
		end
	end)
end

-- The meet on screen now (Popups/AfterDark, the tests), or nil.
function AfterDark.current(): Meet?
	return current
end

return AfterDark
