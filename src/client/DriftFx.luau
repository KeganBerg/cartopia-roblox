--!strict
-- What a drift looks like (client/CarDrive, shared/Drift): sparks flung back off the back tyres along the
-- slide, tyre smoke rolling out to the outside of the bend, and dark skid marks left on the road that
-- fade away after a few seconds, plus a tyre squeal. Only while the car is really sliding. Other players' drifts get the same smoke and marks
-- (no squeal) through DriftFx.other, which client/OtherCars calls for cars near enough to see;
-- DriftFx.at does the same for a car placed by hand (the Night Owl tailing you in After Dark's
-- drift battles, the Stunt Park's Drift Ring slide).
--
-- The sparks (Kegan's pick, 2026-12-29: "Build-up sparks"; shared/DriftSparks): gold, then orange, then blue
-- the longer the drift is held, with a last burst when it's let go. None on ice. Phones and low graphics get
-- fewer, bigger ones; Reduce motion half of them and no burst; the glow at the tyre and the light on the road
-- (this player's own car only) are left out on phones and with Reduce motion or Reduce flashing.
--
-- The smoke: Roblox has no real volume smoke, so it's built from three layers of particles, drawn with
-- a soft wispy puff (tools/auratex "stormpuff") that melts into the next:
--   billows  per back wheel: puffs that roll out sideways and back, swell and slowly rise,
--            thinning out as they go;
--   haze     per car: soft clouds that hang in the air for a few seconds after the car has gone,
--            drifting with the wind, so a drift leaves a cloud behind it;
--   spray    per back wheel: quick little wisps fizzing off the tyre itself.
-- The driver's own car, the Night Owl right behind it, every other car while this player is driving,
-- and any car within NEAR_CLEAR of their camera on foot use a "clear" version: small, faint puffs
-- thrown to the outside of the bend, with no haze or spray, so that a chase camera following through the smoke always sees the cars and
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
local Wheels = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Wheels")) :: any
local Sparks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DriftSparks"))
local Motion = require(script.Parent:WaitForChild("Motion")) :: any

local DriftFx = {}

local player = Players.LocalPlayer

local MARK_STEP = 2.2 -- a new piece of skid mark every this many studs
local MARK_WIDTH = 0.8 -- of the tyre's radius, at its widest
local MARK_GROW = 5 -- pieces till a new mark reaches its full width
local MARK_TAIL = 4 -- and this many narrow away again at its end
-- This player's own marks and everyone else's are laid from two separate sets of pieces, so friends drifting
-- nearby never use up yours. (Your car lays about 50 pieces a second: `max` lasts just longer than `life` and
-- `fade` together, so the oldest piece has melted away before it is picked up again, instead of the mark being
-- cut off square. The others' are longer pieces that go sooner: four cars at once must cost no frames.
-- And they thin away to nothing instead of turning see-through: Roblox draws see-through pieces on top of the
-- smoke still hanging over them, so a piece jumped darker the moment it began to fade. Studio, 2026-12-29.)
type Pool = { list: { Mark }, next: number, max: number, step: number, life: number, fade: number, thin: boolean }
local OWN: Pool = { list = {}, next = 1, max = 260, step = MARK_STEP, life = 2.8, fade = 2, thin = false }
local OTHERS: Pool = { list = {}, next = 1, max = 240, step = 4.4, life = 1.3, fade = 1.1, thin = true }
local FADE_STEPS = 16 -- a fading piece is redrawn this many times, not every frame
local MARK_DARK = Color3.fromHex("#151618")
local MARK_LIGHT = Color3.fromHex("#2b2d30")
-- On Snowcrest Peaks' ice (shared/Snowcrest.grip): scratches paler than the ice, the spray and
-- powder thinner than tyre smoke, a soft hiss in place of the squeal.
local ICE_DARK, ICE_LIGHT = Color3.fromHex("#dcedf5"), Color3.fromHex("#c6dfeb")
local STEEP = 0.5 -- a piece climbing more than this for its length is a kerb or a barrier, not the road
local BEND = 0.7 -- and one turned further than this (cosine) from the last is a knock, not a slide
local JOIN = 0.1 -- each solid piece runs this far under the next, so no gap shows between them
local ICE_WIDTH = 0.45 -- studs dig a thin line, not a tyre's whole width
local ICE_SMOKE = 0.45
local HISS = 9114057104 -- (the one your skis make: client/Skiing)
local SQUEAL_EVERY = 1.1
local NEAR_CLEAR = 110 -- another player's drift this close to our camera gets the see-through smoke

local folder: Folder? = nil
type Mark = { part: Part, born: number, join: boolean, shown: number, width: number }
-- Per car ("me" for this player's, a user id for another player's), per back wheel.
type Line = { at: Vector3, n: number, tail: { Mark }, way: Vector3? } -- where a mark has got to, its pieces, the last few
local last: { [string]: Line? } = {}
type Cloud = {
	parts: { Part }, -- the emitters' invisible holders: billow 1, billow 2, haze, sparks 1, sparks 2
	billow: { ParticleEmitter },
	spray: { ParticleEmitter? },
	haze: ParticleEmitter,
	spark: { ParticleEmitter },
	glow: { ParticleEmitter? },
	light: PointLight?,
	run: Sparks.Run,
	level: number, -- of the sparks' look now
	at: number, -- when it was last drawn
	clear: boolean,
	low: boolean,
	own: boolean, -- this player's own car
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
	-- (stormpuff is wispy and soft all round. The "smoke" flipbook's firm edges read as cotton balls in
	-- Studio, 2026-12-29.)
	picture(e, "stormpuff")
	e.Lifetime = if low then NumberRange.new(1.3, 1.8) else NumberRange.new(1.8, 2.6)
	e.SpreadAngle = Vector2.new(28, 28)
	e.Drag = 1.6
	-- A bank that swells up as it hangs.
	e.Acceleration = Vector3.new(0, 3, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.WindAffectsDrag = true
	return e
end

-- The soft clouds left hanging behind the car.
local function hazeOn(parent: Part, low: boolean): ParticleEmitter
	local e = emitter(parent)
	picture(e, "stormpuff")
	e.Size = if low
		then seq({ { 0, 4.8, 0.9 }, { 0.4, 10, 1.8 }, { 1, 14.4, 2.4 } })
		else seq({ { 0, 5.4, 1.2 }, { 0.4, 12, 2.1 }, { 1, 16.8, 2.7 } })
	e.Lifetime = if low then NumberRange.new(2.5, 3.5) else NumberRange.new(3, 4.5)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Drag = 1
	e.Acceleration = Vector3.new(0, 1, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-6, 6)
	e.WindAffectsDrag = true
	return e
end

-- Quick wisps off the tyre itself (cars watched from further off).
local SPRAY_FULL = seq({ { 0, 0.4 }, { 1, 1 } })
local function sprayOn(parent: Part): ParticleEmitter
	local e = emitter(parent)
	e.Texture = FALLBACK
	e.Transparency = SPRAY_FULL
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

-- The sparks off one tyre: thin bright streaks drawn along the way they fly.
local SPARK_COLOR: { ColorSequence } = {}
for i, l in Sparks.LEVELS do
	SPARK_COLOR[i] = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex(l.hex[1])),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex(l.hex[2])),
		ColorSequenceKeypoint.new(1, Color3.fromHex(l.hex[3])),
	})
end
local SPARK_SIZE, SPARK_LOW = 0.8, 1.35
local LIGHT_REACH = 15
local function sparksOn(parent: Part): ParticleEmitter
	local e = emitter(parent)
	e.Name = "Sparks"
	picture(e, "spark")
	-- (At 0 the picture lies across the way it flies, and the sparks stood up like grass: Studio, 2026-12-29.)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Rotation = NumberRange.new(-90)
	e.Squash = seq({ { 0, 2.2, 0.5 }, { 1, 1.6, 0.4 } })
	e.SpreadAngle = Vector2.new(17, 17)
	e.Drag = 1.2
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Transparency = seq({ { 0, 0 }, { 0.6, 0.1 }, { 1, 1 } })
	e.LightEmission = 0.85 -- (all of it washes the gold out to white by day)
	e.LightInfluence = 0
	e.ZOffset = 0.3
	return e
end

-- A small soft glow where the tyre meets the road.
local function glowOn(parent: Part): ParticleEmitter
	local e = emitter(parent)
	e.Name = "Glow"
	picture(e, "glow")
	e.LockedToPart = true
	e.Lifetime = NumberRange.new(0.07)
	e.Speed = NumberRange.new(0)
	e.Transparency = seq({ { 0, 0.5 }, { 1, 0.8 } })
	e.LightEmission = 1
	e.LightInfluence = 0
	return e
end

-- The look of a level's sparks (3 is a long drift's blue); `burst` for the last ones thrown on letting go.
local function sparkle(c: Cloud, level: number, burst: boolean)
	c.level = if burst then 0 else level
	local l = Sparks.LEVELS[level]
	local big = if burst then 1.25 else l.big
	local size = big * (if c.low then SPARK_LOW else 1) * SPARK_SIZE
	local life = 0.75 + 0.3 * big
	for i = 1, 2 do
		local e = c.spark[i]
		e.Color = SPARK_COLOR[level]
		e.Size = seq({ { 0, size, size * 0.25 }, { 0.6, size * 0.82, size * 0.2 }, { 1, size * 0.18 } })
		e.Lifetime = NumberRange.new(0.13 * life, 0.36 * life)
		e.Speed = if burst then NumberRange.new(12, 40) else NumberRange.new(7, l.fast)
		local g = c.glow[i]
		if g then
			g.Color = SPARK_COLOR[level]
			g.Size = seq({ { 0, 0.7 * big, 0.12 }, { 1, 0.4 * big } })
		end
	end
	if c.light then
		c.light.Color = Color3.fromHex(l.hex[2])
	end
end

-- How see-through a cloud is: clear for the driver's own car and for any car close to this
-- player's camera (driving behind someone's drift must never blind you), full for cars watched
-- from further off. Changing it changes the puffs already in the air too, so it eases over.
local BILLOW_FULL = seq({ { 0, 1 }, { 0.05, 0.51 }, { 0.45, 0.65 }, { 0.82, 0.874 }, { 1, 1 } })
-- (Matched to Studio pictures on 2026-12-26: Roblox draws a particle about twice as wide as its Size
-- says, so a Size of 12 is a cloud some 24 studs across. Anything thicker than the clear numbers
-- hid the car ahead from the player chasing it.)
local BILLOW_CLEAR = seq({ { 0, 1 }, { 0.06, 0.7 }, { 0.4, 0.83 }, { 0.8, 0.945 }, { 1, 1 } })
local SIZE_FULL = seq({ { 0, 2.4, 0.5 }, { 0.25, 7.2, 1.3 }, { 1, 12.6, 2.4 } })
local SIZE_LOW = seq({ { 0, 2.1, 0.4 }, { 0.25, 5.4, 1.1 }, { 1, 9.6, 1.8 } })
local SIZE_CLEAR = seq({ { 0, 1.7, 0.3 }, { 0.2, 4, 0.8 }, { 1, 8.2, 1.6 } })
-- (Another car, seen from further off than your own: bigger, fewer puffs run together into one trail.)
local BILLOW_OTHER = seq({ { 0, 1 }, { 0.06, 0.68 }, { 0.4, 0.8 }, { 0.8, 0.935 }, { 1, 1 } })
local SIZE_OTHER = seq({ { 0, 2.2, 0.4 }, { 0.2, 5.6, 1 }, { 1, 11, 2 } })
local HAZE_FULL = seq({ { 0, 1 }, { 0.15, 0.734 }, { 0.6, 0.846 }, { 1, 1 } })
local HAZE_CLEAR = seq({ { 0, 1 }, { 1, 1 } }) -- none: broad clouds are what hides a car

local function style(c: Cloud, clear: boolean)
	c.clear = clear
	for i = 1, 2 do
		local e = c.billow[i]
		e.Transparency = if not clear then BILLOW_FULL elseif c.own then BILLOW_CLEAR else BILLOW_OTHER
		e.Size = if clear then (if c.own then SIZE_CLEAR else SIZE_OTHER) elseif c.low then SIZE_LOW else SIZE_FULL
		e.Speed = if clear then NumberRange.new(9, 16) else NumberRange.new(5, 9)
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
	local parts, billow, spray, spark, glow = {}, {}, {}, {}, {}
	local light: PointLight? = nil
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
	for i = 1, 2 do
		local p = holder(Vector3.new(0.5, 0.2, 0.5))
		p.Name = "DriftSparks"
		spark[i] = sparksOn(p)
		glow[i] = if low then nil else glowOn(p)
		p.Parent = f
		parts[3 + i] = p
	end
	if key == "me" and not low then
		local l = Instance.new("PointLight")
		l.Range = LIGHT_REACH
		l.Brightness = 0
		l.Shadows = false
		l.Parent = parts[4]
		light = l
	end
	local made: Cloud = {
		parts = parts,
		billow = billow,
		spray = spray,
		haze = haze,
		spark = spark,
		glow = glow,
		light = light,
		run = if c then c.run else Sparks.new(),
		level = 0,
		at = os.clock(),
		clear = clear,
		low = low,
		own = key == "me" or key == "park",
	}
	style(made, clear)
	clouds[key] = made
	return made
end

-- A flat dark strip on the road from `a` to `b`, sitting just above `normal`'s surface.
local function lay(a: Vector3, b: Vector3, normal: Vector3, strength: number, width: number, ice: boolean, pool: Pool): Mark
	local m = pool.list[pool.next]
	if not m or not m.part.Parent then
		local p = Instance.new("Part")
		p.Name = "SkidMark"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = getFolder()
		m = { part = p, born = 0, join = false, shown = 0, width = width }
		pool.list[pool.next] = m :: Mark
	end
	local mark = m :: Mark
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local up = if normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	local along = (b - a).Unit
	-- Lifted a little off the road so it never flickers into it.
	local lift = up * (0.12 + (pool.next % 2) * 0.006) -- (and one piece's end off the next one's)
	mark.part.Size = Vector3.new(width, 0.01, len + JOIN) -- (Thin: its side showed as a dark line.)
	mark.part.CFrame = CFrame.lookAt(mid + lift, mid + lift + along, up)
	-- Solid while it's fresh, and lighter grey for a gentler slide: Roblox draws see-through parts
	-- on top of the smoke, and see-through pieces show a dark bar wherever two overlap.
	mark.part.Color = if ice then ICE_LIGHT:Lerp(ICE_DARK, strength) else MARK_LIGHT:Lerp(MARK_DARK, strength)
	-- (Rough as the road: a smooth strip catches the sky and reads paler than the asphalt it lies on.)
	mark.part.Material = if ice then Enum.Material.SmoothPlastic else Enum.Material.Asphalt
	mark.part.Transparency = 0
	mark.shown = 0
	mark.width = width
	mark.born = os.clock()
	mark.join = true
	pool.next = pool.next % pool.max + 1
	return mark
end

-- A mark that has come to its end narrows away over its last few pieces instead of stopping square.
local function finish(k: string)
	local line = last[k]
	last[k] = nil
	if line then
		for i, m in line.tail do
			local size = m.part.Size
			local f = 1 - i / (#line.tail + 1)
			m.width *= f
			m.part.Size = Vector3.new(size.X * f, size.Y, size.Z)
		end
	end
end

-- What the ground rays skip: every driver's avatar and car and our driven copy (the marks can't be hit anyway).
-- Worked out once a frame, however many cars are drifting.
local frame, filtered = 0, -1
local function filter()
	if filtered == frame then
		return
	end
	filtered = frame
	local list: { Instance } = {}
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

local function ground(from: Vector3): RaycastResult?
	local hit = workspace:Raycast(from + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), rayParams)
	return if hit and hit.Normal.Y > 0.6 then hit else nil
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
		finish(`{key}{i}`)
	end
end

-- The sparks under one car this frame (its holders are already where the tyres stand).
local function noSparks(c: Cloud)
	for i = 1, 2 do
		c.spark[i].Rate = 0
		local g = c.glow[i]
		if g then
			g.Rate = 0
		end
	end
	if c.light then
		c.light.Brightness = 0
	end
end
local BURST, BURST_LOW, PUFFS, PUFFS_LOW = 18, 8, 5, 2
-- (hits: where trail() has just found the ground under each tyre, or it's looked for here.)
local function sparksFor(c: Cloud, cf: CFrame, slip: number, held: boolean?, rig: any, ice: boolean, hits: { RaycastResult? }?)
	local now = os.clock()
	local dt = math.min(now - c.at, 0.1)
	c.at = now
	local on, burst = Sparks.step(c.run, dt, slip, held)
	if ice or not (on or burst) then
		noSparks(c)
		return
	end
	local still = Motion.reduced()
	local calm = still or Motion.calmFlash()
	local st = Sparks.strength(slip)
	local tx, tz, ox, oz = Sparks.ways(slip)
	local backs = Wheels.backs(rig)
	if burst then
		noSparks(c)
		if still then
			return
		end
		sparkle(c, burst, true)
	elseif c.level ~= Sparks.level(c.run.secs) then
		sparkle(c, Sparks.level(c.run.secs), false)
	end
	-- Back off the tyre against the way it's going and out to the outside of the bend; the burst, straight back.
	local dir = cf:VectorToWorldSpace(if burst then Vector3.new(-tx, 0.5, -tz) else Vector3.new(ox * 0.62 - tx, 0.42, oz * 0.62 - tz))
	local lit = 0
	for i = 1, 2 do
		local w = backs[i]
		local hit = if hits then hits[i] else w and ground((cf * CFrame.new(w.x, 0, w.z)).Position)
		local e, g = c.spark[i], c.glow[i]
		if not hit then
			e.Rate = 0
			if g then
				g.Rate = 0
			end
			continue
		end
		local from = hit.Position + Vector3.new(0, 0.25, 0) - cf.LookVector * 0.5
		c.parts[3 + i].CFrame = CFrame.lookAt(from, from + dir)
		if burst then
			e:Emit(if c.low then BURST_LOW else BURST)
			c.billow[i]:Emit(if c.low then PUFFS_LOW else PUFFS)
			continue
		end
		local load = Sparks.load(w.x, slip)
		e.Rate = Sparks.LEVELS[c.level].rate * (0.35 + 0.65 * st) * load * (if c.low then 0.65 else 1) * (if still then 0.5 else 1)
		if g then
			g.Rate = if calm then 0 else 30 * load
		end
		if load == 1 and lit == 0 then
			lit = i
		end
	end
	local light = c.light
	if light and not burst then
		if lit > 0 then
			light.Parent = c.parts[3 + lit]
		end
		light.Brightness = if calm or lit == 0 then 0 else 1.1 * st * (0.75 + 0.35 * math.random())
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

-- Smoke, sparks and marks under one car's back wheels this frame. cf: the car's avatar root (it faces the
-- car's nose, -Z); slip: how far it's sliding (+: going left of its nose); clear: the see-through version kept
-- out of the chase camera; rig: its wheels (shared/Models/Wheels), if they're known; held: DriftSparks.step's.
local function trail(key: string, cf: CFrame, slip: number, clear: boolean, rig: any, held: boolean?)
	local ice = onIce(cf.Position)
	local thick = if ice then ICE_SMOKE else 1
	local strength = Sparks.strength(slip)
	local tx, tz, ox, oz = Sparks.ways(slip)
	local c = cloudFor(key, clear)
	local low = c.low
	local grounded = 0
	local hits: { RaycastResult? } = {}
	local pool = if c.own then OWN else OTHERS
	local mid = Vector3.zero
	local backs = Wheels.backs(rig)
	local full = math.clamp((if rig then rig.radius else 1.2) * MARK_WIDTH, 0.5, 1.6)
	for i = 1, 2 do
		local k = `{key}{i}`
		local w = backs[i]
		local hit = w and ground((cf * CFrame.new(w.x, 0, w.z)).Position)
		hits[i] = hit or nil
		local e = c.billow[i]
		local sp = c.spray[i]
		if hit then
			local load = Sparks.load(w.x, slip)
			local at = hit.Position
			grounded += 1
			mid += at
			-- Off the tyre to the outside of the bend, a little back and up (lower and further out for the
			-- clear version, leaving the car's own line, where the camera rides, thin).
			local dir = cf:VectorToWorldSpace(if clear
				then Vector3.new(ox * 0.95 - tx * 0.35, 0.36, oz * 0.95 - tz * 0.35)
				else Vector3.new(ox * 0.6 - tx * 0.4, 0.7, oz * 0.6 - tz * 0.4))
			local from = at + Vector3.new(0, 0.8, 0)
			c.parts[i].CFrame = CFrame.lookAt(from, from + dir)
			e.Rate = thick * load * (if clear
				then (if low then 7 + 9 * strength elseif c.own then 16 + 26 * strength else 9 + 15 * strength)
				else (if low then 8 + 10 * strength else 13 + 23 * strength))
			if sp then
				sp.Rate = if clear then 0 else 12 + 28 * strength
			end
			local line = last[k]
			if line then
				local step = at - line.at
				local way = Vector3.new(step.X, 0, step.Z)
				local far = step.Magnitude
				-- Jumped (respawn, a ramp), up onto a barrier or knocked aside: start a fresh mark.
				if far > 12 or math.abs(step.Y) > STEEP + STEEP * way.Magnitude or (far >= pool.step and line.way and line.way:Dot(way.Unit) < BEND) then
					finish(k)
					line = nil
				end
			end
			if not line then
				last[k] = { at = at, n = 0, tail = {} }
			elseif (at - line.at).Magnitude >= pool.step then
				line.n += 1
				local width = if ice then ICE_WIDTH else full * math.clamp(line.n * pool.step / (MARK_GROW * MARK_STEP), 0, 1) * (0.7 + 0.3 * strength)
				table.insert(line.tail, lay(line.at, at, hit.Normal, strength * (if load == 1 then 1 else 0.6), width, ice, pool))
				if #line.tail > MARK_TAIL then
					table.remove(line.tail, 1)
				end
				line.way = (Vector3.new(at.X - line.at.X, 0, at.Z - line.at.Z)).Unit
				line.at = at
			end
		else
			-- In the air: no smoke, and the mark starts again where it lands.
			e.Rate = 0
			if sp then
				sp.Rate = 0
			end
			finish(k)
		end
	end
	if grounded > 0 then
		local at = mid / grounded + Vector3.new(0, 1.6, 0)
		c.parts[3].CFrame = CFrame.lookAt(at, at + cf:VectorToWorldSpace(Vector3.new(0, 0.6, 1)))
		c.haze.Rate = thick * (if clear then 0 elseif low then 1 + 1.2 * strength else 2 + 2.4 * strength)
	else
		c.haze.Rate = 0
	end
	sparksFor(c, cf, slip, held, rig, ice, hits)
end

-- A car that isn't sliding: its smoke stops, and a drift that has just ended throws its last sparks.
local function ease(key: string, cf: CFrame, held: boolean?, rig: any)
	quiet(key)
	local c = clouds[key]
	if c and (c.run.secs > 0 or c.spark[1].Rate > 0 or c.spark[2].Rate > 0) then
		filter()
		sparksFor(c, cf, 0, held, rig, onIce(cf.Position))
	end
end

-- Old marks fade, then hide.
local function fade(pool: Pool, now: number)
	for _, m in pool.list do
		local age = now - m.born
		if age > pool.life and m.shown < FADE_STEPS then
			-- (See-through pieces show a dark line wherever two overlap: they only touch from here on.)
			if m.join and not pool.thin then
				m.join = false
				local size = m.part.Size
				m.part.Size = Vector3.new(size.X, size.Y, size.Z - JOIN)
			end
			local n = math.min(math.ceil((age - pool.life) / pool.fade * FADE_STEPS), FADE_STEPS)
			if n ~= m.shown then
				m.shown = n
				-- Eased out, so it melts away rather than stepping.
				local t = n / FADE_STEPS
				if not pool.thin then
					m.part.Transparency = t * t * (3 - 2 * t)
				elseif n < FADE_STEPS then
					local size = m.part.Size
					m.part.Size = Vector3.new(m.width * (1 - t), size.Y, size.Z)
				else
					m.part.Transparency = 1
				end
			end
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	frame += 1
	fade(OWN, now)
	fade(OTHERS, now)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local slip = CarDrive.slip()
	local sliding = root ~= nil and CarDrive.isActive() and math.abs(slip) > math.rad(9) and math.abs(CarDrive.speed()) > 10
	local rig = CarDrive.wheels()
	local held = CarDrive.drifting()
	if not sliding or not root then
		if root and CarDrive.isActive() then
			ease("me", root.CFrame, held, rig)
		else
			DriftFx.drop("me")
		end
		hissing(0, dt)
		wasSliding = false
		return
	end
	filter()
	local ice = CarDrive.grip() < 0.9
	hissing(if ice then 0.3 + 0.7 * Sparks.strength(slip) else 0, dt)
	if not ice and (not wasSliding or now >= squealAt) then
		Sfx.arcade.squeal()
		squealAt = now + SQUEAL_EVERY
	end
	wasSliding = true
	trail("me", root.CFrame, slip, true, rig, held)
end

-- Another player's car this frame: `slip` is how far it's sliding (radians, + going left of its nose, 0
-- when it isn't), `rig` its wheels, worked out by client/OtherCars from how it moves. No squeal: their drift is in the background.
function DriftFx.other(key: string, root: BasePart, slip: number, rig: any)
	if math.abs(slip) <= math.rad(9) then
		ease(key, root.CFrame, nil, rig)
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
	trail(key, root.CFrame, slip, near or CarDrive.isActive(), rig)
end

-- A car placed by hand this frame: cf as an avatar root would sit (nose -Z), slip as for other().
-- clear: keep it out of the chase camera (a car right by this player's own).
function DriftFx.at(key: string, cf: CFrame, slip: number, clear: boolean?, rig: any)
	if math.abs(slip) <= math.rad(9) then
		quiet(key) -- (cf may be nowhere now: no last burst)
		local c = clouds[key]
		if c and c.run.secs > 0 then
			c.run = Sparks.new()
			noSparks(c)
		end
		return
	end
	filter()
	trail(key, cf, slip, clear == true, rig)
end

-- A player who left or got out: their smoke goes.
function DriftFx.drop(key: string)
	local c = clouds[key]
	if c then
		-- Let the puffs already in the air finish (they're the world's now), then tidy up.
		quiet(key)
		noSparks(c)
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
