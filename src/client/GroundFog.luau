--!strict
-- Drifting fog: banks of it standing in patches over the fields, the water, the roads and the city's
-- streets, from the ground up round the street lamps, and a touch more haze in the air with it
-- (DayNight.mist). Thickest at sunrise and sunset, thin at noon, a little different every day
-- (shared/FogLook has the sums).
--
--   - Banks: a pool of unseen boxes, each letting out a few big, soft, slow puffs that drift with
--     the air. Boxes are laid on open ground found with rays, never on roofs, indoors or up close:
--     each melts away before the camera reaches it, so nothing ever fills the screen.
--   - Depth: among them stand a few taller, thinner rolls that move faster, so the fog has a
--     near and a far side as you go through it. Each bank is lit for where it stands: glowing towards
--     a low sun, cool in the shade of a hill or a building (FogLook.scatter). The warm fog under
--     the street lamps is client/FogLight's.
--   - None from above, in the town's top-down view or from the air: each puff stands up facing you, so
--     seen from up there the land sliced it in hard lines and it smeared the town you're reading
--     (Kegan, 2027-01-02: "Fog looks bad").
--   - Stands down in races, indoors and underground (their own light), and in blowing weather.
--     Phones and Saver graphics get half the wisps.
-- Everything eases in and out, so nothing pops. No sound.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local FogLook = require(Shared:WaitForChild("FogLook")) :: any
local SunPath = require(Shared:WaitForChild("SunPath")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local TownWeather = require(script.Parent:WaitForChild("TownWeather")) :: any

local GroundFog = {}

GroundFog.POOL, GroundFog.POOL_LOW = 34, 12
-- Every so many-th one is a tall roll (none on phones): this much bigger, this solid against a wisp.
GroundFog.TALL = { every = 5, size = 1.5, solid = 0.5, speed = 1.8 }
GroundFog.NEAR_GONE, GroundFog.NEAR_FULL = 14, 52 -- studs from the camera: melted away, and full
GroundFog.RANGE = 460 -- how far out wisps lie, on the ground
GroundFog.PEAK = 0.68 -- how solid one puff is at full fog (0.2 couldn't be seen over snow, Studio 2026-12-26)
GroundFog.MOONGLOW = 0.4 -- how much of its colour it keeps in the dark
-- The camera this far over the ground is above the fog; or half as far, looking down (a phone's town view).
GroundFog.HIGH, GroundFog.HIGH_TILTED, GroundFog.TILT = 70, 25, -0.45
local LIFE = 13 -- seconds a puff lasts, about
local LIVE = 10 -- puffs in the air over each box
-- How high over the ground the banks reach (Kegan, 2026-12-29: "much higher"): up round the street lamps.
GroundFog.TOP = 34
GroundFog.SIZE = 26 -- studs a puff is, near the ground
GroundFog.SPREAD = 2.3 -- a bank's box, in puffs

-- Cooler than sunlit snow by day and at sunset, paler than the streets by night: fog the colour of
-- the ground it lies on can't be seen.
local DAY = Color3.fromHex("#cfdcec")
local NIGHT = Color3.fromHex("#93a6e0")
local DUSK = Color3.fromHex("#d3dcee") -- (cool: pink fog over pink snow was one flat film, Studio 2026-12-29)
-- Towards the low sun it takes the sun's own light; towards the moon, a little of the moon's.
local SUNLIT = Color3.fromHex("#ffd2a0")
local MOONLIT = Color3.fromHex("#ccd8ff")

type Wisp = { part: Part, air: ParticleEmitter, on: boolean, leaving: boolean, tall: boolean, sun: number, tint: number, amount: number, shown: number }
local wisps: { Wisp } = {}
local folder: Folder? = nil
local fog = 0 -- eased 0..1
local lastLook = -math.huge
local lastLay = -math.huge
local roofed = false
local sunward = Vector3.yAxis -- towards the light (shared/SunPath)
-- What client/FogWake needs to match the banks: their colour, how much of the light they take, the time they drift
-- by, and how much of a sunset or sunrise it is.
GroundFog.shade, GroundFog.takes, GroundFog.t, GroundFog.dusk = Color3.new(1, 1, 1), 1, 0, 0
-- Where this player's car is going through it, and how hard (0..1): the banks there thin a little, and close again.
GroundFog.opened, GroundFog.opening = Vector3.zero, 0
GroundFog.PART, GroundFog.PART_REACH = 0.35, 48 -- how much a bank thins at the car, and how far off it's whole again
local parted = 0 -- `opening`, eased
local under: number? = nil -- the ground's height under the camera

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local GROUND = { Turf = true, Meadow = true, Asphalt = true }

local function ease(a: number, b: number, dt: number, seconds: number): number
	return a + (b - a) * (1 - math.exp(-dt / seconds))
end

-- The fog's picture on an emitter: one of four billows each (AuraTextures.fogbank, two by two).
function GroundFog.picture(e: ParticleEmitter)
	local own = AuraTextures.fogbank
	if own and own.id ~= 0 then
		Pictures.set(e, "Texture", own.id)
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		e.FlipbookFramerate = NumberRange.new(0)
		e.FlipbookStartRandom = true
	else
		-- (stormpuff is soft all round; smokehaze's lit rim reads as bubbles this big.)
		Pictures.set(e, "Texture", (AuraTextures.stormpuff or AuraTextures.smokehaze).id)
	end
end

local function make(tall: boolean): Wisp
	local p = Instance.new("Part")
	p.Name = "Wisp"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(70, 1, 70)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fog"
	GroundFog.picture(e)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(12, 0)
	local fast = if tall then GroundFog.TALL.speed else 1
	e.Speed = NumberRange.new(1.2 * fast, 3 * fast)
	e.Lifetime = NumberRange.new(LIFE * 0.8, LIFE * 1.2)
	e.Rate = LIVE / LIFE
	e.Rotation = NumberRange.new(-25, 25)
	e.RotSpeed = NumberRange.new(-1, 1)
	e.Squash = NumberSequence.new(if tall then -0.4 else -0.7) -- a little wider than high (more, and its picture stretched into streaks)
	e.LightInfluence = 1
	e.LightEmission = 0
	e.LocalTransparencyModifier = 1
	e.Enabled = false
	e.Parent = p
	p.Parent = folder
	return { part = p, air = e, on = false, leaving = false, tall = tall, sun = 1, tint = -1, amount = 0, shown = 1 }
end

local function solid(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 1 - peak),
		NumberSequenceKeypoint.new(0.65, 1 - peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function free(w: Wisp)
	w.on, w.leaving, w.amount = false, false, 0
	w.air.Enabled = false
	w.air:Clear()
end

-- Open ground at (x, z), looked for down from `top`: the land, the water, a lawn or a road; and
-- whether it's the open country, where a bank can spread wider than a street lets it.
local function openGround(x: number, z: number, top: number): (Vector3?, boolean)
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -top - 200, 0), rayParams)
	if not hit or hit.Normal.Y < 0.85 then
		return nil, false
	end
	local p = hit.Instance
	if p:IsA("Terrain") or p.Name == "Meadow" then
		return hit.Position, true
	end
	return if GROUND[p.Name] or p:GetAttribute("Road") == true then hit.Position else nil, false
end

-- Lays a free box somewhere fog lies, near (cx, cz) within `range`.
local function lay(w: Wisp, cx: number, cz: number, look: Vector3, range: number, top: number, size: number, t: number)
	local flat = Vector3.new(look.X, 0, look.Z)
	local ahead = if flat.Magnitude > 0.01 then math.atan2(flat.Z, flat.X) else 0
	-- Cold air runs downhill: of a few places looked at, fog lies in the lowest, so it fills the
	-- hollows, the water and the road between the hills and leaves the slopes clear.
	local best: Vector3? = nil
	local bestScore, bestOpen, bestR = math.huge, false, 0
	for try = 1, 14 do
		if try > 5 and best then
			break
		end
		-- (Facing a row of buildings most places looked at are roofs: keep looking a little longer.)
		-- Mostly the way you're looking.
		local a = if math.random() < 0.15 then math.random() * 2 * math.pi else ahead + (math.random() - 0.5) * 1.7
		local r = GroundFog.NEAR_FULL + (range - GroundFog.NEAR_FULL) * math.random() ^ 1.6 -- (more of them near, where the depth shows)
		local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
		if FogLook.lies(x, z, t, fog) then
			local g, open = openGround(x, z, top)
			if g and g.Y < bestScore then
				best, bestScore, bestOpen, bestR = g, g.Y, open, r
			end
		end
	end
	if not best then
		return
	end
	local g = best
	local x, z = g.X, g.Z
	if bestOpen then
		size += bestR * 0.08 -- (banks far off are broader, so they still read at that distance)
	end
	local tall = w.tall
	if tall then
		size *= GroundFog.TALL.size
	end
	local gap = size * (if bestOpen then 2.4 else 1.5) -- (clear air between them in the open, or they run into one film)
	for _, o in wisps do
		local q = o.part.CFrame.Position
		-- (A tall roll may stand over a low wisp: that's the depth.)
		if o.on and o.tall == w.tall and (q.X - x) ^ 2 + (q.Z - z) ^ 2 < gap * gap then
			return
		end
	end
	local box = size * GroundFog.SPREAD
	local deep = GroundFog.TOP * (if tall then 0.9 else 0.7)
	w.part.Size = Vector3.new(box, deep, box)
	-- (Its lowest puffs clear the ground by most of their half height, or the ground cuts them in a line.
	-- They leave its front, along the drift FogLook.lies moves with.)
	local at = g + Vector3.new(0, size * (if tall then 0.36 else 0.28) + deep / 2, 0)
	w.part.CFrame = CFrame.lookAt(at, at + Vector3.new(2, 0, 0.9))
	w.air.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.75, size * 0.12), NumberSequenceKeypoint.new(1, size * 1.15, size * 0.12) })
	-- (Drawn a little toward the camera, or the ground cuts each puff in half.)
	w.air.ZOffset = size * 0.1
	w.air.Transparency = solid(GroundFog.PEAK * (if tall then GroundFog.TALL.solid else 1))
	w.on, w.leaving, w.amount = true, false, 0
	-- (In the sun, or in the shade of a hill or a building? Asked once: it stays where it's laid.)
	w.sun = if workspace:Raycast(at + Vector3.new(0, size * 0.2, 0), sunward * 500, rayParams) then 0 else 1
	w.air.Enabled = true
	w.air:Emit(2)
end

function GroundFog.step(now: number, t: number, dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local home = folder
	if not home then
		home = Instance.new("Folder")
		home.Name = "GroundFog"
		home.Parent = workspace
		folder = home
	end
	local pos, look = cam.CFrame.Position, cam.CFrame.LookVector
	local away = DayNight.raceFog ~= nil or DayNight.indoor ~= nil or DayNight.storm > 0.05
	if t - lastLook > 0.3 then
		lastLook = t
		local me = Players.LocalPlayer
		rayParams.FilterDescendantsInstances = { home, me and me.Character } :: any
		roofed = workspace:Raycast(pos, Vector3.new(0, 90, 0), rayParams) ~= nil
		local hit = workspace:Raycast(pos, Vector3.new(0, -3000, 0), rayParams)
		under = if hit then hit.Position.Y else nil
	end
	local phase = clock.dayPhase(now)
	local night, dusk = clock.nightAmount(phase), clock.duskAmount(phase)
	local sx, sy, sz = SunPath.towards(phase, night)
	sunward = Vector3.new(sx, sy, sz)
	local w = TownWeather.now(now)
	local want = 0
	if not away then
		local bare = DayNight.tropic or DayNight.desert -- (their own weather: TownWeather stands down)
		local feel = if bare then { wind = 0, rain = 0, snow = 0 } else w
		want = FogLook.amount(night, dusk, feel, if bare then 0 else TownWeather.skyFx(w, phase).banks, clock.nightNumber(now), t)
		if DayNight.desert then
			want *= 0.25 -- (dry air: only a breath of it, at dawn and dusk)
		elseif DayNight.tropic then
			want *= 0.6
		end
		if DayNight.snowcrest then
			-- (White fog over white hills at sunset hid the trees and the road: Studio 2026-12-29.)
			want *= 1 - 0.45 * dusk
		end
		if bare then
			-- None by day: the road mirage stands there then (client/HeatHaze), and haze would hide it.
			want *= math.max(night, dusk)
		end
	end
	local up = if under then pos.Y - under else 0
	local above = up > GroundFog.HIGH or (up > GroundFog.HIGH_TILTED and look.Y < GroundFog.TILT)
	if above then
		want = 0
	end
	-- (A scene with its own light takes over at once; the rest glides, quickest on the way up.)
	fog = if away then 0 else ease(fog, want, dt, if above then 0.5 else 3)
	DayNight.mist = fog

	local cx, cz, range, size = pos.X, pos.Z, GroundFog.RANGE, GroundFog.SIZE
	local show = if roofed or away or under == nil then 0 else fog
	local pool = if Detail.low() then GroundFog.POOL_LOW else GroundFog.POOL
	local use = math.ceil(pool * (0.35 + 0.65 * show))
	local plain = DAY:Lerp(NIGHT, night):Lerp(DUSK, 0.9 * dusk) -- (cool against the peach of the lit ground)
	local lit = SUNLIT:Lerp(MOONLIT, night)
	-- (Most at sunrise and sunset; at noon fog is evenly white, and by moonlight only a breath.)
	local glow = math.max(0.45 * dusk, 0.35 * night)
	local live = 0
	parted = ease(parted, GroundFog.opening, dt, 0.8)
	GroundFog.shade, GroundFog.takes, GroundFog.t, GroundFog.dusk = plain, 1 - GroundFog.MOONGLOW * night - 0.65 * dusk, t, dusk
	local spare: Wisp? = nil
	for i, o in wisps do
		if o.on then
			local q = o.part.CFrame.Position
			local dx, dz = q.X - cx, q.Z - cz
			local out = dx * dx + dz * dz > (range * 1.15) ^ 2
			local to = q - pos
			local behind = to:Dot(look) < -0.2 * to.Magnitude
			-- (Unseen ones move round to where you're looking; a quarter stay for when you turn.)
			if away or (behind and (out or i % 4 ~= 0)) then
				free(o)
			else
				o.leaving = o.leaving or out or show <= 0.02 or i > pool
				o.amount = ease(o.amount, if o.leaving then 0 else 1, dt, 1.2)
				if o.leaving and o.amount < 0.02 then
					free(o)
				else
					live += 1
					-- (Bigger banks melt from further off: they reach that much nearer.)
					local wide = o.part.Size.X / GroundFog.SPREAD / GroundFog.SIZE
					local gone, full = GroundFog.NEAR_GONE * wide, GroundFog.NEAR_FULL * wide
					local near = math.clamp((to.Magnitude - gone) / (full - gone), 0, 1)
					if parted > 0.01 then
						local by = math.clamp((q - GroundFog.opened).Magnitude / (GroundFog.PART_REACH * wide), 0, 1)
						near *= 1 - GroundFog.PART * parted * (1 - by * by * (3 - 2 * by))
					end
					local m = 1 - show * o.amount * near
					if math.abs(m - o.shown) > 0.004 then
						o.shown = m
						o.air.LocalTransparencyModifier = m
					end
					local shine = glow * o.sun * FogLook.scatter(to.Unit:Dot(sunward))
					local c = plain:Lerp(lit, shine)
					-- (Written only when it's moved enough to see.)
					local key = (math.round(night * 50) * 100 + math.round(dusk * 50)) * 1e9 + math.round(c.R * 200) * 1e6 + math.round(c.G * 200) * 1e3 + math.round(c.B * 200)
					if key ~= o.tint then
						o.tint = key
						o.air.Color = ColorSequence.new(c)
						-- (By night and at dusk it holds some light of its own, or it's as dark as the street it lies on.)
						o.air.LightInfluence = GroundFog.takes
					end
				end
			end
		end
		if not o.on and i <= pool then
			spare = spare or o
		end
	end
	if show > 0.05 and live < use then
		local s = spare
		if not s and #wisps < pool then
			s = make(not Detail.low() and (#wisps + 1) % GroundFog.TALL.every == 0)
			table.insert(wisps, s)
		end
		if s and t - lastLay > 0.1 then
			lastLay = t
			lay(s, cx, cz, look, range, pos.Y + 60, size, t)
		end
	end
end

-- What's on now, for the emulator's checks and Studio.
function GroundFog.state(): any
	local on = 0
	for _, o in wisps do
		on += if o.on then 1 else 0
	end
	return { fog = fog, wisps = on, made = #wisps, list = wisps }
end

function GroundFog.start()
	local at = os.clock()
	RunService:BindToRenderStep("GroundFog", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		local ok, err = pcall(GroundFog.step, ClockShift.now(), os.clock() - at, math.min(dt, 0.25))
		if not ok then
			warn(`GroundFog: {err}`)
			RunService:UnbindFromRenderStep("GroundFog")
			DayNight.mist = 0
			if folder then
				folder:Destroy()
			end
		end
	end)
end

return GroundFog
