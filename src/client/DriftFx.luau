--!strict
-- What a drift looks like (client/CarDrive, shared/Drift): thick tyre smoke rolling off both back
-- wheels and dark skid marks left on the road that fade away after a few seconds, plus a tyre
-- squeal. Only while the car is really sliding. Other players' drifts get the same smoke and marks
-- (no squeal) through DriftFx.other, which client/OtherCars calls for cars near enough to see;
-- DriftFx.at does the same for a car placed by hand (the Night Owl tailing you in After Dark's
-- drift battles, the Stunt Park's Drift Ring slide).
--
-- The smoke: Roblox has no real volume smoke, so it's built from three layers of particles, each
-- with its own drawn picture (tools/auratex "smoke" and "smokehaze", lit from above with a shaded
-- underside, so a heap of them reads as one rounded bank):
--   billows  per back wheel: puffs that roll out sideways and back, swell and slowly rise,
--            ageing from round and thick to open wisps (a 16-frame flipbook played once);
--   haze     per car: soft clouds that hang in the air for a few seconds after the car has gone,
--            drifting with the wind, so a drift leaves a cloud behind it;
--   spray    per back wheel: quick little wisps fizzing off the tyre itself.
-- The driver's own car, the Night Owl right behind it, every other car while this player is driving,
-- and any car within NEAR_CLEAR of their camera on foot use a "clear" version: small, faint puffs
-- thrown out to the sides, with no haze, so that a chase camera following through the smoke always sees the cars and
-- the road (Kegan 2026-12-26: players driving behind a drifting car mustn't be blinded). Only cars
-- watched from further off get the fuller smoke, and even that is kept moderate. Phones and low
-- graphics get fewer, shorter lived puffs and no spray.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
local Mixer = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Mixer")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Snow = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Snowcrest")) :: any
local AuraTextures = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Pictures")) :: any

local DriftFx = {}

local player = Players.LocalPlayer

local BACK = 8.5 -- back wheels, studs behind the car's middle
local SIDE = 4 -- and either side of it
local MARK_STEP = 1.6 -- a new piece of skid mark every this many studs
local MARK_WIDTH = 1.1
local MARK_LIFE = 5 -- seconds a mark stays dark
local MARK_FADE = 2.5 -- then fades away over this long
local MARK_DARK = Color3.fromHex("#282a2d")
local MARK_LIGHT = Color3.fromHex("#36383c")
-- On Snowcrest Peaks' ice (shared/Snowcrest.grip): scratches paler than the ice, the spray and
-- powder thinner than tyre smoke, a soft hiss in place of the squeal.
local ICE_DARK, ICE_LIGHT = Color3.fromHex("#dcedf5"), Color3.fromHex("#c6dfeb")
local ICE_WIDTH = 0.45 -- studs dig a thin line, not a tyre's whole width
local ICE_SMOKE = 0.45
local HISS = 9114057104 -- (the one your skis make: client/Skiing)
local MAX_MARKS = 180
local SQUEAL_EVERY = 1.1
local NEAR_CLEAR = 110 -- another player's drift this close to our camera gets the see-through smoke

local folder: Folder? = nil
type Mark = { part: Part, born: number }
local marks: { Mark } = {}
local nextMark = 1
-- Per car ("me" for this player's, a user id for another player's), per back wheel.
local last: { [string]: Vector3? } = {}
type Cloud = {
	parts: { Part }, -- the emitters' invisible holders: billow 1, billow 2, haze
	billow: { ParticleEmitter },
	spray: { ParticleEmitter? },
	haze: ParticleEmitter,
	clear: boolean,
	low: boolean,
}
local clouds: { [string]: Cloud } = {}
local squealAt = 0
local wasSliding = false

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "DriftMarks"
	f.Parent = workspace
	folder = f
	return f
end

local FALLBACK = "rbxasset://textures/particles/smoke_main.dds"
local WHITE = Color3.fromHex("#f4f6f9")
local GREY = Color3.fromHex("#dde1e7")

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(keys)
end

-- The drawn picture `key` (a flipbook if it has frames), or Roblox's own smoke till it's uploaded.
local function picture(e: ParticleEmitter, key: string)
	local pic = AuraTextures[key]
	if pic and pic.id ~= 0 then
		-- (Through Pictures: the id is a decal's, which an emitter can't draw itself.)
		Pictures.set(e, "Texture", pic.id)
		if pic.grid == 4 then
			e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		end
	else
		e.Texture = FALLBACK
	end
end

local function holder(size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = "DriftSmoke"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	return p
end

local function emitter(parent: Part): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	-- Puffs come out of the holder's front face; trail() points it back, out and up.
	e.EmissionDirection = Enum.NormalId.Front
	e.Color = ColorSequence.new(WHITE, GREY)
	e.LightInfluence = 1
	e.LightEmission = 0
	e.Parent = parent
	return e
end

-- The dense rolling puffs off one back wheel.
local function billowOn(parent: Part, low: boolean): ParticleEmitter
	local e = emitter(parent)
	picture(e, "smoke")
	e.Lifetime = if low then NumberRange.new(1.3, 1.8) else NumberRange.new(1.8, 2.6)
	e.SpreadAngle = Vector2.new(28, 28)
	e.Drag = 1.6
	-- A bank that swells up as it hangs.
	e.Acceleration = Vector3.new(0, 3, 0)
	-- Slow turning only: the pictures are lit from above, so a puff mustn't roll onto its side.
	e.Rotation = NumberRange.new(-15, 15)
	e.RotSpeed = NumberRange.new(-12, 12)
	e.WindAffectsDrag = true
	return e
end

-- The soft clouds left hanging behind the car.
local function hazeOn(parent: Part, low: boolean): ParticleEmitter
	local e = emitter(parent)
	picture(e, "smokehaze")
	e.Size = if low
		then seq({ { 0, 4.8, 0.9 }, { 0.4, 10, 1.8 }, { 1, 14.4, 2.4 } })
		else seq({ { 0, 5.4, 1.2 }, { 0.4, 12, 2.1 }, { 1, 16.8, 2.7 } })
	e.Lifetime = if low then NumberRange.new(2.5, 3.5) else NumberRange.new(3, 4.5)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Drag = 1
	e.Acceleration = Vector3.new(0, 1, 0)
	e.Rotation = NumberRange.new(-20, 20)
	e.RotSpeed = NumberRange.new(-6, 6)
	e.WindAffectsDrag = true
	return e
end

-- Quick wisps off the tyre itself.
local function sprayOn(parent: Part): ParticleEmitter
	local e = emitter(parent)
	e.Texture = FALLBACK
	e.Size = seq({ { 0, 0.4, 0.15 }, { 1, 2, 0.5 } })
	e.Lifetime = NumberRange.new(0.3, 0.55)
	e.Speed = NumberRange.new(10, 17)
	e.SpreadAngle = Vector2.new(22, 22)
	e.Drag = 5
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.ZOffset = 0.5
	return e
end

-- How see-through a cloud is: clear for the driver's own car and for any car close to this
-- player's camera (driving behind someone's drift must never blind you), full for cars watched
-- from further off. Changing it changes the puffs already in the air too, so it eases over.
local BILLOW_FULL = seq({ { 0, 1 }, { 0.05, 0.51 }, { 0.45, 0.65 }, { 0.82, 0.874 }, { 1, 1 } })
-- (Matched to Studio pictures on 2026-12-26: Roblox draws a particle about twice as wide as its Size
-- says, so a Size of 12 is a cloud some 24 studs across. Anything thicker than the clear numbers
-- hid the car ahead from the player chasing it.)
local BILLOW_CLEAR = seq({ { 0, 1 }, { 0.08, 0.8 }, { 0.4, 0.865 }, { 0.8, 0.955 }, { 1, 1 } })
local SIZE_FULL = seq({ { 0, 2.4, 0.5 }, { 0.25, 7.2, 1.3 }, { 1, 12.6, 2.4 } })
local SIZE_LOW = seq({ { 0, 2.1, 0.4 }, { 0.25, 5.4, 1.1 }, { 1, 9.6, 1.8 } })
local SIZE_CLEAR = seq({ { 0, 1.6, 0.3 }, { 0.25, 4.8, 0.9 }, { 1, 8.4, 1.6 } })
local HAZE_FULL = seq({ { 0, 1 }, { 0.15, 0.734 }, { 0.6, 0.846 }, { 1, 1 } })
local HAZE_CLEAR = seq({ { 0, 1 }, { 1, 1 } }) -- none: broad clouds are what hides a car
local SPRAY_FULL = seq({ { 0, 0.4 }, { 1, 1 } })
local SPRAY_CLEAR = seq({ { 0, 0.84 }, { 1, 1 } })

local function style(c: Cloud, clear: boolean)
	c.clear = clear
	for i = 1, 2 do
		local e = c.billow[i]
		e.Transparency = if clear then BILLOW_CLEAR else BILLOW_FULL
		e.Size = if clear then SIZE_CLEAR elseif c.low then SIZE_LOW else SIZE_FULL
		e.Speed = if clear then NumberRange.new(9, 15) else NumberRange.new(5, 9)
		local sp = c.spray[i]
		if sp then
			sp.Transparency = if clear then SPRAY_CLEAR else SPRAY_FULL
		end
	end
	c.haze.Transparency = if clear then HAZE_CLEAR else HAZE_FULL
end

-- The smoke for one car, made the first time it drifts (and again if phone/low changes).
local lowAt, lowWas = -math.huge, false
local function isLow(): boolean
	local now = os.clock()
	if now - lowAt > 2 then
		lowAt, lowWas = now, Detail.low()
	end
	return lowWas
end

local function cloudFor(key: string, clear: boolean): Cloud
	local low = isLow()
	local c = clouds[key]
	if c and c.parts[1].Parent and c.low == low then
		if c.clear ~= clear then
			style(c, clear)
		end
		return c
	end
	if c then
		for _, p in c.parts do
			p:Destroy()
		end
	end
	local f = getFolder()
	local parts, billow, spray = {}, {}, {}
	for i = 1, 2 do
		local p = holder(Vector3.new(1.6, 0.8, 1.6))
		billow[i] = billowOn(p, low)
		spray[i] = if low then nil else sprayOn(p)
		p.Parent = f
		parts[i] = p
	end
	local hp = holder(Vector3.new(7, 1.5, 3))
	local haze = hazeOn(hp, low)
	hp.Parent = f
	parts[3] = hp
	local made: Cloud = { parts = parts, billow = billow, spray = spray, haze = haze, clear = clear, low = low }
	style(made, clear)
	clouds[key] = made
	return made
end

-- A flat dark strip on the road from `a` to `b`, sitting just above `normal`'s surface.
local function lay(a: Vector3, b: Vector3, normal: Vector3, strength: number, ice: boolean)
	local m = marks[nextMark]
	if not m or not m.part.Parent then
		local p = Instance.new("Part")
		p.Name = "SkidMark"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = getFolder()
		m = { part = p, born = 0 }
		marks[nextMark] = m
	end
	local mark = m :: Mark
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local up = if normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	local along = (b - a).Unit
	-- Lifted a little off the road so it never flickers into it.
	mark.part.Size = Vector3.new(if ice then ICE_WIDTH else MARK_WIDTH, 0.05, len + 0.1)
	mark.part.CFrame = CFrame.lookAt(mid + up * 0.12, mid + up * 0.12 + along, up)
	-- Solid while it's fresh, and lighter grey for a gentler slide: Roblox draws see-through parts
	-- on top of the smoke, and see-through pieces show a dark bar wherever two overlap.
	mark.part.Color = if ice then ICE_LIGHT:Lerp(ICE_DARK, strength) else MARK_LIGHT:Lerp(MARK_DARK, strength)
	mark.part.Transparency = 0
	mark.part:SetAttribute("Base", 0)
	mark.born = os.clock()
	nextMark = nextMark % MAX_MARKS + 1
end

local function ground(from: Vector3): RaycastResult?
	return workspace:Raycast(from + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), rayParams)
end

local function quiet(key: string)
	local c = clouds[key]
	if c then
		for i = 1, 2 do
			c.billow[i].Rate = 0
			local sp = c.spray[i]
			if sp then
				sp.Rate = 0
			end
		end
		c.haze.Rate = 0
	end
	for i = 1, 2 do
		last[`{key}{i}`] = nil
	end
end

-- Whether a car there slides on ice (asked only up in the resort).
local function onIce(at: Vector3): boolean
	return player:GetAttribute("InSnowcrest") == true and Snow.grip(at.X, at.Z) < 0.9
end

-- The hiss of this player's own slide on ice, eased in and out.
local hiss: Sound? = nil
local function hissing(want: number, dt: number)
	local s = hiss
	if want > 0 and not s then
		s = Mixer.sound(HISS, Mixer.effects, "IceSlide")
		if s then
			s.Looped = true
			local eq = Instance.new("EqualizerSoundEffect")
			eq.HighGain, eq.MidGain, eq.LowGain = -16, -3, -4
			eq.Parent = s
			s:Play()
			hiss = s
		end
	end
	if s then
		Mixer.ease(s, 0.16 * want, 0.18, dt)
		s.PlaybackSpeed = 0.8 + 0.25 * want
		if want <= 0 and s.Volume < 0.003 then
			s:Destroy()
			hiss = nil
		end
	end
end

-- Smoke and marks under one car's back wheels this frame. cf: the car's avatar root (it faces the
-- car's nose, -Z); strength 0..1; clear: the see-through version kept out of the chase camera.
local function trail(key: string, cf: CFrame, strength: number, clear: boolean)
	local ice = onIce(cf.Position)
	local thick = if ice then ICE_SMOKE else 1
	local c = cloudFor(key, clear)
	local low = c.low
	local grounded = 0
	local mid = Vector3.zero
	for i, side in { -SIDE, SIDE } do
		local k = `{key}{i}`
		-- The avatar faces -Z, so the back of the car is +Z.
		local wheel = (cf * CFrame.new(side, 0, BACK)).Position
		local hit = ground(wheel)
		local e = c.billow[i]
		local sp = c.spray[i]
		if hit then
			local at = hit.Position
			grounded += 1
			mid += at
			-- Out of the tyre: back along the car, out to its side and up (further out to the sides
			-- for the clear version, leaving the car's own line, where the camera rides, thin).
			local dir = if clear
				then cf:VectorToWorldSpace(Vector3.new(math.sign(side) * 0.95, 0.35, 0.3))
				else cf:VectorToWorldSpace(Vector3.new(math.sign(side) * 0.5, 0.75, 0.5))
			local from = at + Vector3.new(0, 0.9, 0)
			c.parts[i].CFrame = CFrame.lookAt(from, from + dir)
			e.Rate = thick * (if clear
				then (if low then 4 + 6 * strength else 7 + 13 * strength)
				else (if low then 6 + 8 * strength else 10 + 18 * strength))
			if sp then
				sp.Rate = (12 + 28 * strength) * (if clear then 0.5 else 1)
			end
			local prev = last[k]
			if prev and (at - prev).Magnitude > 12 then
				prev = nil -- jumped (respawn, a ramp): start a fresh mark
			end
			if not prev then
				last[k] = at
			elseif (at - prev).Magnitude >= MARK_STEP then
				lay(prev, at, hit.Normal, strength, ice)
				last[k] = at
			end
		else
			-- In the air: no smoke, and the mark starts again where it lands.
			e.Rate = 0
			if sp then
				sp.Rate = 0
			end
			last[k] = nil
		end
	end
	if grounded > 0 then
		local at = mid / grounded + Vector3.new(0, 1.6, 0)
		c.parts[3].CFrame = CFrame.lookAt(at, at + cf:VectorToWorldSpace(Vector3.new(0, 0.6, 1)))
		c.haze.Rate = thick * (if clear then 0 elseif low then 1 + 1.2 * strength else 2 + 2.4 * strength)
	else
		c.haze.Rate = 0
	end
end

-- How strong a slide of `slip` radians looks (0 at the 9 degrees where marks start).
local function strengthOf(slip: number): number
	return math.clamp((math.abs(slip) - math.rad(9)) / math.rad(30), 0, 1)
end

-- What the ground rays skip: every driver's avatar and car, our driven copy and the marks.
local function filter()
	local list: { Instance } = { getFolder() }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	local driven = workspace:FindFirstChild("DrivenCar")
	if driven then
		table.insert(list, driven)
	end
	rayParams.FilterDescendantsInstances = list
end

local function step(dt: number)
	local now = os.clock()
	-- Old marks fade, then hide.
	for _, m in marks do
		local age = now - m.born
		if age > MARK_LIFE and m.part.Transparency < 1 then
			local base = m.part:GetAttribute("Base")
			local b = if type(base) == "number" then base else 0.4
			local t = math.clamp((age - MARK_LIFE) / MARK_FADE, 0, 1)
			-- Eased out, so it melts away rather than stepping.
			m.part.Transparency = b + (1 - b) * (t * t * (3 - 2 * t))
		end
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local slip = CarDrive.slip()
	local sliding = root ~= nil and CarDrive.isActive() and math.abs(slip) > math.rad(9) and math.abs(CarDrive.speed()) > 10
	if not sliding or not root then
		quiet("me")
		hissing(0, dt)
		wasSliding = false
		return
	end
	filter()
	local ice = CarDrive.grip() < 0.9
	hissing(if ice then 0.3 + 0.7 * strengthOf(slip) else 0, dt)
	if not ice and (not wasSliding or now >= squealAt) then
		Sfx.arcade.squeal()
		squealAt = now + SQUEAL_EVERY
	end
	wasSliding = true
	trail("me", root.CFrame, strengthOf(slip), true)
end

-- Another player's car this frame: `slip` is how far it's sliding (radians, 0 when it isn't),
-- worked out by client/OtherCars from how it moves. No squeal: their drift is in the background.
function DriftFx.other(key: string, root: BasePart, slip: number)
	if math.abs(slip) <= math.rad(9) then
		quiet(key)
		return
	end
	filter()
	local cam = workspace.CurrentCamera
	local ok, eye = pcall(function()
		return cam.CFrame.Position
	end)
	-- Driving, every other car's smoke is the clear kind however far off it is (you may be chasing
	-- it). On foot, only near ones; a little slack stops it flipping back and forth at the edge.
	local was = clouds[key]
	local reach = if was and was.clear then NEAR_CLEAR + 25 else NEAR_CLEAR
	local near = ok and typeof(eye) == "Vector3" and (eye - root.CFrame.Position).Magnitude < reach
	trail(key, root.CFrame, strengthOf(slip), near or CarDrive.isActive())
end

-- A car placed by hand this frame: cf as an avatar root would sit (nose -Z), slip as for other().
-- clear: keep it out of the chase camera (a car right by this player's own).
function DriftFx.at(key: string, cf: CFrame, slip: number, clear: boolean?)
	if math.abs(slip) <= math.rad(9) then
		quiet(key)
		return
	end
	filter()
	trail(key, cf, strengthOf(slip), clear == true)
end

-- A player who left or got out: their smoke goes.
function DriftFx.drop(key: string)
	local c = clouds[key]
	if c then
		-- Let the puffs already in the air finish (they're the world's now), then tidy up.
		quiet(key)
		local parts = c.parts
		clouds[key] = nil
		task.delay(7, function()
			for _, p in parts do
				p:Destroy()
			end
		end)
	end
	for i = 1, 2 do
		last[`{key}{i}`] = nil
	end
end

function DriftFx.start()
	RunService.Heartbeat:Connect(step)
end

return DriftFx
