--!strict
-- Heat haze: hot air you can see, only where it's hot.
--
--   - On the road ahead: a mirage. A few low bands of sky-blue slivers stand on the asphalt 140 to
--     300 studs in front of the camera, lapping into one shimmering pool that keeps its distance as
--     you drive, like the real thing. Only on the road (looked up with rays), never across the sand,
--     and the stretch you're steering along stays clear.
--   - Rising hot air (soft, barely-there strands): behind your own car's tail, harder with the
--     throttle; over fires, embers and lava (the nearest few parts tagged "HeatSource", attribute
--     HeatAlways for lava: no flames to wait for); behind planes and helicopters flying over
--     (client/SkyExtras calls HeatHaze.trail); over your bonnet when you stop after a hard run; over
--     the Hub's fireworks mortars as each fires (client/Fireworks calls HeatHaze.burst).
--   - Graphics set by hand to 9 or 10 bars: a sheet of rippled Glass at the back of the mirage bends
--     the horizon as well (HeatHaze.canBend). Only there: Glass hides smoke, flames, name labels and
--     see-through parts behind it (Studio, 2026-12-26), and that far off and that low there are none.
--
-- The mirage and exhaust: only in the Sundown Badlands (DayNight.desert) and on Mango Key
-- (DayNight.tropic), by day, out of doors and on the ground (not from the town's top-down view).
-- Never in the cold farms and town, except behind a car on boost, and never while it's snowing.
-- Fires show anywhere. Phones and low graphics get fewer bands and strands. Nothing shows until its
-- picture is uploaded (shared/AuraTextures). Everything eases in and out, and strands already in the
-- air live out their time, so nothing pops. No sound.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local TownWeather = require(script.Parent:WaitForChild("TownWeather")) :: any

local HeatHaze = {}

local player = Players.LocalPlayer

-- The mirage's bands: studs ahead of the camera, and how strong each is (fainter nearer, so it melts
-- away toward you). low: drawn on phones and low graphics too.
HeatHaze.BANDS = {
	{ dist = 140, peak = 0.45, low = false },
	{ dist = 190, peak = 0.6, low = true },
	{ dist = 240, peak = 0.75, low = false },
	{ dist = 300, peak = 0.85, low = true },
}
-- How long a band is, across the road: the middle 40% full, melting away to nothing either side.
HeatHaze.ACROSS = 92
-- Where the road is looked for, studs either side of straight ahead.
HeatHaze.LOOK = { 0, -14, 14, -28, 28, -42, 42, -56, 56, -70, 70 }
HeatHaze.TALL = 0.03 -- a band's height, as a share of its distance: enough to lap over the next one
-- The mirage thins out as the camera rises over the ground between these (top-down town view, roofs).
HeatHaze.EYE_FULL, HeatHaze.EYE_GONE = 20, 45
-- The bending Glass at full heat (more see-through than 0.95 hardly bends, 0.5 shows as a pane).
HeatHaze.GLASS = 0.9
-- Exhaust: studs clear of the car's own back end (measured, carEnds) and above the road.
HeatHaze.TAIL_CLEAR = 3
HeatHaze.TAIL_UP = 0.4
-- Fires: how many show at once (the nearest; half on phones), and how near the camera they must be.
HeatHaze.FIRES = 6
HeatHaze.FIRE_REACH = 110
-- Strands closer to the camera than this would fill the screen: a source that near lets none out.
HeatHaze.TOO_NEAR = 7
-- A heat source wider than this is a lava bed: strands rise off the part of it ahead of you.
HeatHaze.WIDE = 14
-- Hot engine: this many seconds near full speed makes it hot; hot air rises for HOT_FOR seconds once
-- you've stopped, thinning out over the last third.
HeatHaze.HARD_RUN = 20
HeatHaze.HOT_FOR = 18
HeatHaze.BONNET = 0.65 -- how far to the car's nose from its middle the bonnet's middle is
HeatHaze.BONNET_UP = 3.6 -- the bonnet's top over the road
local FADE = 0.6 -- seconds to ease fully in or out

local SKY = Color3.fromHex("#a6cbe8") -- the mirage: the sky's own blue (paler is lost on grey asphalt)
local AIR = Color3.fromHex("#fff6ea") -- hot air: a touch warm
local EMBER = Color3.fromHex("#ffc890") -- over fires, lit by them (white is lost on snow)

local folder: Folder? = nil
type Band = { beam: Beam, a0: Attachment, a1: Attachment, dist: number, peak: number, low: boolean, phase: number, ground: number?, y: number?, amount: number, open: boolean, off: number, side: number? }
local bands: { Band } = {}
local heat = 0 -- eased 0..1, the mirage
local bend: BasePart? = nil -- the rippled Glass, made the first time it's wanted
local bendHeat = 0
local bendTried = -math.huge
-- One place hot air rises from: an unseen box and the strands coming off it.
type Vent = { part: Part, air: ParticleEmitter, width: number, life: number, amount: number, stopped: number }
type Fire = { vent: Vent, src: BasePart?, leaving: boolean }
local fires: { Fire } = {}
local lastFires = -math.huge
local tail: Vent? = nil
local bonnet: Vent? = nil
local bonnetHeat = 0
local tailHeat = 0
local puffs: { Vent } = {}
local nextPuff = 1
local trails: { { vent: Vent, key: string?, at: number } } = {}
local hardRun = 0 -- seconds of the current run spent near full speed
local hotUntil = -math.huge
local lastGround = -math.huge
local eyeGround: number? = nil
local roofed = false -- a roof, canopy or ceiling over the camera: indoors, or in shade

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
-- Only solid ground and buildings: not leaves, glass, people or the cars passing by.
rayParams.RespectCanCollide = true

-- Whether this player's Glass bends light at all. Seen in Studio (2026-12-26): it bends at graphics
-- levels 16 to 21; at 14 and under it bends nothing and shows as pale sheets. A game can't read what
-- Automatic is running at, so only a level set by hand to 9 or 10 bars counts.
function HeatHaze.canBend(): boolean
	if Detail.low() then
		return false
	end
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and level ~= Enum.SavedQualitySetting.Automatic and level.Value >= 9
end

-- (The list itself can be a publish behind the code: then the picture isn't in it at all.)
local function uploaded(key: string): boolean
	local pic = AuraTextures[key]
	return pic ~= nil and pic.id ~= 0
end

-- Sets a drawn picture (tools/auratex); false until it's uploaded.
local function picture(inst: Instance, key: string): boolean
	local pic = AuraTextures[key]
	if uploaded(key) then
		-- (Through Pictures: the id is a decal's, which these can't draw themselves.)
		Pictures.set(inst, "Texture", pic.id)
		return true
	end
	return false
end

local function unseen(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = CFrame.new()
	p.Parent = folder
	return p
end

-- Strands `width` studs wide (as drawn), rising `rise` studs a second, `clear` see-through at their
-- strongest.
local function vent(name: string, width: number, life: number, rise: number, clear: number): Vent
	local p = unseen(name, Vector3.new(1, 0.2, 1))
	local e = Instance.new("ParticleEmitter")
	e.Name = "Air"
	e.Rate = 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime = NumberRange.new(life * 0.8, life * 1.2)
	e.Speed = NumberRange.new(rise * 0.8, rise * 1.2)
	e.SpreadAngle = Vector2.new(6, 6)
	-- Leaning a little either way, and swaying as they go, so no two strands match.
	e.Rotation = NumberRange.new(-14, 14)
	e.RotSpeed = NumberRange.new(-12, 12)
	e.Color = ColorSequence.new(AIR)
	e.LightInfluence = 0.6
	e.LightEmission = 0.15
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, clear),
		NumberSequenceKeypoint.new(0.6, clear + (1 - clear) * 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	picture(e, "hazeair")
	e.Parent = p
	local v = { part = p, air = e, width = 0, life = life * 1.2, amount = 0, stopped = -math.huge }
	return v
end

-- How wide a vent's strands are. (It changes the ones already in the air too, so only for a vent
-- with none.) Roblox draws a particle about twice as wide as its Size says.
local function widen(v: Vent, width: number)
	if math.abs(v.width - width) > 0.01 then
		v.width = width
		v.air.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, width * 0.32),
			NumberSequenceKeypoint.new(1, width * 0.62),
		})
	end
end

-- Lets out `rate` strands a second, none if the camera's right on top of it.
local function blow(v: Vent, rate: number, camPos: Vector3, now: number)
	if rate > 0 and (v.part.CFrame.Position - camPos).Magnitude < HeatHaze.TOO_NEAR + v.width then
		rate = 0
	end
	if not uploaded("hazeair") then
		rate = 0
	end
	if rate <= 0 and v.air.Rate > 0 then
		v.stopped = now
	end
	if math.abs(v.air.Rate - rate) > 0.05 or rate == 0 and v.air.Rate ~= 0 then
		v.air.Rate = rate
	end
end

-- Whether a vent's last strands have all gone (so it can move on to another source).
local function idle(v: Vent, now: number): boolean
	return v.air.Rate == 0 and now - v.stopped > v.life
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "HeatHaze"
	f.Parent = workspace
	folder = f
	local anchor = unseen("MirageAnchor", Vector3.new(1, 1, 1))
	for i, d in HeatHaze.BANDS do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = anchor, anchor
		local b = Instance.new("Beam")
		b.Name = "Mirage"
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = true
		b.Segments = 12
		b.Width0, b.Width1 = d.dist * HeatHaze.TALL, d.dist * HeatHaze.TALL
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureLength = 2 -- (the picture, 46 studs long, repeats along it)
		-- Neighbours drift opposite ways: slivers part and close all the time, which is the shimmer.
		b.TextureSpeed = (if i % 2 == 0 then 1 else -1) * 0.08
		b.Color = ColorSequence.new(SKY)
		b.LightInfluence = 0
		b.LightEmission = 0
		b.Transparency = NumberSequence.new(1)
		b.Enabled = false
		picture(b, "hazeroad")
		b.Parent = anchor
		table.insert(bands, { beam = b, a0 = a0, a1 = a1, dist = d.dist, peak = d.peak, low = d.low, phase = i * 1.37, ground = nil, y = nil, amount = 0, open = false, off = 0, side = nil })
	end
	for _ = 1, HeatHaze.FIRES do
		local v = vent("FireAir", 2, 1.5, 4, 0.5)
		v.air.Color = ColorSequence.new(EMBER)
		v.air.LightEmission = 0.3
		table.insert(fires, { vent = v, src = nil, leaving = false })
	end
	local t = vent("ExhaustAir", 2.8, 0.8, 2, 0.76)
	widen(t, 2.8)
	-- (Rides along with the car: left behind in the world, the strands would fly at the chase camera.)
	t.air.LockedToPart = true
	tail = t
	local b = vent("BonnetAir", 2.8, 1.4, 2.6, 0.68)
	widen(b, 2.8)
	bonnet = b
	for _ = 1, 4 do
		table.insert(puffs, vent("PuffAir", 3, 1.3, 5, 0.65))
	end
	for _ = 1, 2 do
		table.insert(trails, { vent = vent("TrailAir", 10, 1.6, 0.5, 0.65), key = nil, at = -math.huge })
	end
end

-- Whether a heat source is burning now: lava always; a fire while any of its flames is lit (the
-- Catacombs' jets switch theirs on and off with the beat); embers with no flames always.
local function burning(src: BasePart): boolean
	if src:GetAttribute("HeatAlways") == true then
		return true
	end
	local has = false
	for _, c in src:GetChildren() do
		if c:IsA("ParticleEmitter") then
			has = true
			if c.Enabled then
				return true
			end
		end
	end
	return not has
end

-- Half the size of a part's box in the world's axes (a turned part too: Mount Ember's lava lake is a
-- cylinder on its side).
local function extent(src: BasePart): Vector3
	local cf, h = src.CFrame, src.Size / 2
	local function ab(v: Vector3): Vector3
		return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
	end
	return ab(cf.RightVector) * h.X + ab(cf.UpVector) * h.Y + ab(cf.LookVector) * h.Z
end

-- The point of a part's world box nearest `p`.
local function nearestIn(src: BasePart, p: Vector3): Vector3
	local c, e = src.Position, extent(src)
	return Vector3.new(math.clamp(p.X, c.X - e.X, c.X + e.X), math.clamp(p.Y, c.Y - e.Y, c.Y + e.Y), math.clamp(p.Z, c.Z - e.Z, c.Z + e.Z))
end

-- How far a heat source counts as from the camera (a lava bed: from its nearest edge).
local function fireDistance(src: BasePart, camPos: Vector3): number
	return (camPos - nearestIn(src, camPos)).Magnitude
end

-- The nearest few burning heat sources, a few times a second.
local function pickFires(camPos: Vector3, now: number)
	local found: { { src: BasePart, d: number } } = {}
	for _, inst in CollectionService:GetTagged("HeatSource") do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			local d = fireDistance(inst, camPos)
			if d < HeatHaze.FIRE_REACH and burning(inst) then
				table.insert(found, { src = inst, d = d })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	local most = if Detail.low() then HeatHaze.FIRES // 2 else HeatHaze.FIRES
	local want: { [BasePart]: boolean } = {}
	for i = 1, math.min(#found, most) do
		want[found[i].src] = true
	end
	-- Keep a source on the vent it already has, then fill the rest. (One that's gone out or fallen
	-- behind lets its last strands go before its vent moves on.)
	for _, f in fires do
		local src = f.src
		if src then
			f.leaving = not want[src]
			want[src] = nil
			if f.leaving and idle(f.vent, now) then
				f.src = nil
			end
		end
	end
	for src in want do
		for _, f in fires do
			if not f.src and idle(f.vent, now) then
				f.src, f.leaving = src, false
				break
			end
		end
	end
end

-- Ground height under (x, z), skipping people and cars; nil over nothing.
local function groundAt(x: number, z: number, top: number): RaycastResult?
	return workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -top + -400, 0), rayParams)
end

local function filter()
	local list: { Instance } = {}
	if folder then
		table.insert(list, folder)
	end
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

-- How far the car you're driving reaches ahead of and behind the avatar root, measured once per car
-- (a kart and a limo are very different lengths).
local measured: Instance? = nil
local nose, rear = 9, 9
local function carEnds(root: BasePart)
	local car = workspace:FindFirstChild("DrivenCar")
	if not car or car == measured then
		return
	end
	local a, b = 0, 0
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local cf, h = root.CFrame:ToObjectSpace(d.CFrame), d.Size / 2
			local reach = math.abs(cf.RightVector.Z) * h.X + math.abs(cf.UpVector.Z) * h.Y + math.abs(cf.LookVector.Z) * h.Z
			a, b = math.max(a, reach - cf.Position.Z), math.max(b, reach + cf.Position.Z)
		end
	end
	if a > 2 and b > 2 then
		measured, nose, rear = car, math.min(a, 30), math.min(b, 30)
	end
end

-- How hot it is here and now, 0..1: warm places, by day, outdoors.
local function hotNow(): number
	if not (DayNight.desert or DayNight.tropic) then
		return 0
	end
	if DayNight.indoor ~= nil or DayNight.raceFog ~= nil then
		return 0
	end
	local phase = clock.dayPhase(ClockShift.now())
	local night, dusk = clock.nightAmount(phase), clock.duskAmount(phase)
	return math.clamp((1 - night) * (1 - dusk), 0, 1)
end

-- Snow falling here now (client/TownWeather's last frame; it stands down in the desert and on the island).
local function snowing(): boolean
	if DayNight.desert or DayNight.tropic then
		return false
	end
	local last = TownWeather.last
	local w = last and last.weather
	return w ~= nil and (tonumber(w.snow) or 0) > 0
end

local function ease(v: number, goal: number, dt: number): number
	local step = dt / FADE
	if v < goal then
		return math.min(goal, v + step)
	end
	return math.max(goal, v - step)
end

-- A puff of hot air off `at`, `width` wide, for about `seconds` (a firework mortar just fired).
-- Anywhere, any weather.
function HeatHaze.burst(at: Vector3, width: number, seconds: number)
	local v = puffs[nextPuff]
	if not v or not uploaded("hazeair") then
		return
	end
	nextPuff = nextPuff % #puffs + 1
	widen(v, width * 1.3) -- (always the same mortars, so the same width)
	v.part.Size = Vector3.new(width * 0.5, 0.2, width * 0.5)
	v.part.CFrame = CFrame.new(at + Vector3.new(0, width * 0.5, 0))
	v.air.Lifetime = NumberRange.new(seconds * 0.7, seconds)
	v.air:Emit(if Detail.low() then 3 else 6)
end

-- A moving engine's wash, at `at` this frame, `width` wide: call it every frame while it flies, and
-- with at = nil when it's gone (client/SkyExtras). It also stops a moment after the calls do.
function HeatHaze.trail(key: string, at: Vector3?, width: number)
	local now = os.clock()
	local mine = nil
	for _, t in trails do
		if t.key == key then
			mine = t
		end
	end
	if not at then
		if mine then
			mine.at = -math.huge
		end
		return
	end
	if not mine then
		for _, t in trails do
			if not t.key and idle(t.vent, now) then
				t.key = key
				widen(t.vent, width)
				t.vent.part.Size = Vector3.new(width * 0.3, width * 0.2, width * 0.3)
				mine = t
				break
			end
		end
	end
	if mine then
		mine.at = now
		mine.vent.part.CFrame = CFrame.new(at)
	end
end

-- The rippled Glass (tools/models/build.mjs addHaze), once its mesh has reached this client.
local function rippled(now: number): BasePart?
	if now - bendTried < 2 then
		return bend
	end
	bendTried = now
	if bend then
		Builder.sharpenPart(bend) -- (once its full-detail mesh is in: a coarse copy far off is flat)
		return bend
	end
	local ok, part = pcall(function(): BasePart?
		if not Builder.has("haze:ripple") or not Builder.complete("haze:ripple") then
			return nil
		end
		local model = Builder.build("haze:ripple")
		local p = model and model:FindFirstChildWhichIsA("BasePart", true)
		if p and p:IsA("MeshPart") then
			local c = p:Clone()
			c:ClearAllChildren()
			return c
		end
		return nil
	end)
	if ok and part then
		part.Name = "Bend"
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.Glass
		part.Color = Color3.new(1, 1, 1)
		part.Transparency = 1
		part.Parent = folder
		bend = part
	end
	return bend
end

local function mirage(camPos: Vector3, flat: Vector3, hot: number, low: boolean, now: number, dt: number)
	if hot > 0 and now - lastGround > (if low then 0.3 else 0.15) then
		lastGround = now
		filter()
		local top = camPos.Y + 80
		-- The ground under the camera itself (from the camera down, so a shop's floor, not its roof).
		local under = groundAt(camPos.X, camPos.Z, camPos.Y)
		eyeGround = if under then under.Position.Y else nil
		roofed = workspace:Raycast(camPos, Vector3.new(0, 80, 0), rayParams) ~= nil
		for _, s in bands do
			if low and not s.low then
				s.open = false
				continue
			end
			-- The road at that distance: the stretch of asphalt nearest straight ahead (or nearest where
			-- it was last), on ground about as high as here. None there, none of the mirage.
			local across = flat:Cross(Vector3.yAxis)
			local first, sum, n, y = nil, 0, 0, 0
			for _, off in HeatHaze.LOOK do
				-- (Once it's found, only its own neighbours: not a second road beside it.)
				if first and math.abs(off - first) > 30 then
					continue
				end
				local at = camPos + flat * s.dist + across * off
				local hit = groundAt(at.X, at.Z, top)
				if hit and eyeGround and hit.Material == Enum.Material.Asphalt and math.abs(hit.Position.Y - eyeGround) < 12 then
					first = first or off
					sum, n, y = sum + off, n + 1, y + hit.Position.Y
				end
			end
			s.open = n > 0
			if n > 0 then
				s.ground, s.off = y / n, sum / n
			end
		end
	end
	local up = if eyeGround then camPos.Y - eyeGround else math.huge
	local eye = if roofed then 0 else 1 - math.clamp((up - HeatHaze.EYE_FULL) / (HeatHaze.EYE_GONE - HeatHaze.EYE_FULL), 0, 1)
	heat = ease(heat, if flat.Magnitude > 0 then hot * eye else 0, dt)

	local side = flat:Cross(Vector3.yAxis)
	for _, s in bands do
		-- Each band eases by itself: one that meets a wall, a hill or the sea ahead fades there.
		local wasOut = s.amount <= 0
		-- (Two bands on phones stand in for four, so they're a little stronger.)
		s.amount = ease(s.amount, if s.open and s.ground and flat.Magnitude > 0 then (if low then 1.25 else 1) else 0, dt)
		if s.ground and s.open then
			-- The ground's height eases too (it's only looked up a few times a second).
			local y = s.y
			s.y = if y and not wasOut then y + ((s.ground :: number) - y) * (1 - math.exp(-8 * dt)) else s.ground
			-- (And so does its place across the view, round bends.)
			local x = s.side
			s.side = if x and not wasOut then x + (s.off - x) * (1 - math.exp(-5 * dt)) else s.off
		end
		local k = heat * s.amount
		local on = k > 0.001 and s.y ~= nil and uploaded("hazeroad")
		if s.beam.Enabled ~= on then
			s.beam.Enabled = on
		end
		if on then
			local c = 1 - s.peak * k
			s.beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.12, 1 - (1 - c) * 0.12),
				NumberSequenceKeypoint.new(0.32, c),
				NumberSequenceKeypoint.new(0.68, c),
				NumberSequenceKeypoint.new(0.88, 1 - (1 - c) * 0.12),
				NumberSequenceKeypoint.new(1, 1),
			})
			if flat.Magnitude > 0 then
				local h = s.dist * HeatHaze.TALL
				local mid = camPos + flat * s.dist + side * (s.side or 0)
				local base = Vector3.new(mid.X, (s.y :: number) + h * (0.38 + 0.03 * math.sin(now * 1.1 + s.phase)), mid.Z)
				s.a0.Position = base - side * (HeatHaze.ACROSS / 2)
				s.a1.Position = base + side * (HeatHaze.ACROSS / 2)
			end
		end
	end

	-- The Glass stands a stud behind the farthest band, so it never hides one.
	local far = bands[#bands]
	local want = if HeatHaze.canBend() then heat * far.amount else 0
	bendHeat = ease(bendHeat, want, dt)
	local p = if bendHeat > 0 then rippled(now) else bend
	if p then
		if bendHeat > 0 and far.y and flat.Magnitude > 0 then
			-- (Tall enough to reach the horizon, its ripples three times as deep as the mesh's own: any
			-- less couldn't be seen from here. Studio, 2026-12-26.)
			local h = far.dist * 0.045
			local size = Vector3.new(far.dist * 0.9, h, h * 0.12)
			if (p.Size - size).Magnitude > 0.01 then
				p.Size = size
			end
			local mid = camPos + flat * (far.dist + 2) + side * (far.side or 0)
			-- Sways and bobs, so what's seen through it swims.
			local at = Vector3.new(mid.X, (far.y :: number) + h * (0.42 + 0.05 * math.sin(now * 2.3)), mid.Z) + side * (math.sin(now * 0.7) * 6)
			p.CFrame = CFrame.lookAt(at, at - flat)
		end
		p.Transparency = 1 - (1 - HeatHaze.GLASS) * bendHeat
	end
end

local function stepFires(camPos: Vector3, flat: Vector3, low: boolean, now: number)
	if now - lastFires > 0.25 then
		lastFires = now
		filter() -- (fresh for the car's ground rays too, out of the desert)
		pickFires(camPos, now)
	end
	for _, f in fires do
		local src, v = f.src, f.vent
		if not src or f.leaving or not src.Parent then
			blow(v, 0, camPos, now)
			f.leaving = src ~= nil
			continue
		end
		local ext = extent(src)
		local wide = math.max(ext.X, ext.Z) * 2
		local top = src.Position.Y + ext.Y
		local rate: number
		if wide > HeatHaze.WIDE then
			-- A lava bed: off a patch of it about 26 studs ahead of you (kept inside its edges).
			local c = nearestIn(src, camPos + flat * 26)
			widen(v, 5)
			v.part.Size = Vector3.new(math.min(30, ext.X), 0.2, math.min(30, ext.Z))
			v.part.CFrame = CFrame.new(c.X, top + 1.5, c.Z)
			rate = 9
		else
			-- A fire: rising from where its flames end.
			local flames = src:FindFirstChildWhichIsA("ParticleEmitter") ~= nil
			local w = math.clamp(wide * 1.1, 1.6, 7)
			widen(v, w)
			v.part.Size = Vector3.new(w * 0.5, 0.2, w * 0.5)
			v.part.CFrame = CFrame.new(src.Position.X, top + (if flames then math.clamp(wide * 1.2, 1.5, 4) else 0.6), src.Position.Z)
			rate = 4
		end
		blow(v, if low then rate * 0.5 else rate, camPos, now)
	end
end

local function stepTrails(camPos: Vector3, low: boolean, now: number)
	for _, t in trails do
		if t.key and now - t.at > 0.3 then
			blow(t.vent, 0, camPos, now)
			t.key = nil
		elseif t.key then
			blow(t.vent, if low then 5 else 10, camPos, now)
		end
	end
end

local function stepCar(camPos: Vector3, hot: number, low: boolean, now: number, dt: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local driving = CarDrive.isActive() and root ~= nil
	local engine = if driving then CarDrive.engine() else nil
	local speed = if driving then math.abs(CarDrive.speed()) else 0
	if driving and root then
		carEnds(root)
	end

	-- A hot engine: after a hard run, hot air rises off the bonnet once you stop.
	if engine and engine.top > 0 and speed > engine.top * 0.75 then
		hardRun += dt
	elseif speed < 4 and hardRun >= HeatHaze.HARD_RUN then
		hotUntil = now + HeatHaze.HOT_FOR
		hardRun = 0
	elseif not driving then
		hardRun = 0
	end
	local left = hotUntil - now
	local want = if driving and speed < 8 and left > 0 and DayNight.indoor == nil then math.clamp(left / (HeatHaze.HOT_FOR / 3), 0, 1) else 0
	bonnetHeat = ease(bonnetHeat, want, dt)
	local bv = bonnet :: Vent
	if bonnetHeat > 0 and root then
		local front = root.CFrame * CFrame.new(0, 0, -nose * HeatHaze.BONNET)
		local hit = groundAt(front.Position.X, front.Position.Z, front.Position.Y + 6)
		local y = (if hit then hit.Position.Y else front.Position.Y - 2) + HeatHaze.BONNET_UP
		bv.part.Size = Vector3.new(4, 0.2, 3)
		bv.part.CFrame = CFrame.new(front.Position.X, y, front.Position.Z) * root.CFrame.Rotation
		blow(bv, bonnetHeat * (if low then 3 else 6), camPos, now)
	else
		blow(bv, 0, camPos, now)
	end

	-- Hot exhaust behind your own car.
	want = 0
	if engine and not engine.air then
		if hot > 0 then
			want = hot * (0.45 + 0.55 * math.clamp(engine.throttle, 0, 1))
		end
		-- On boost the exhaust runs hot anywhere, cold town included, unless it's snowing.
		-- (Holding boost while parked doesn't count.)
		if engine.boost and speed > 10 and not snowing() and DayNight.indoor == nil then
			want = 1
		end
	end
	tailHeat = ease(tailHeat, want, dt)
	local tv = tail :: Vent
	if tailHeat > 0 and root then
		local back = root.CFrame * CFrame.new(0, 0, rear + HeatHaze.TAIL_CLEAR)
		local hit = groundAt(back.Position.X, back.Position.Z, back.Position.Y + 6)
		local y = if hit then hit.Position.Y + HeatHaze.TAIL_UP else back.Position.Y - 2
		tv.part.Size = Vector3.new(3, 0.6, 0.6)
		tv.part.CFrame = CFrame.new(back.Position.X, y, back.Position.Z) * back.Rotation
		blow(tv, tailHeat * (if low then 6 else 12), camPos, now)
	else
		blow(tv, 0, camPos, now)
	end
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or not folder then
		return
	end
	local now = os.clock()
	local low = Detail.low()
	local camPos = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	-- (Looking straight down there's no road ahead: none.)
	flat = if flat.Magnitude < 0.2 then Vector3.zero else flat.Unit
	local hot = hotNow()
	mirage(camPos, flat, hot, low, now, dt)
	stepFires(camPos, flat, low, now)
	stepTrails(camPos, low, now)
	stepCar(camPos, hot, low, now, dt)
end

-- Off in the live game until its look is checked in Studio with the real pictures (2026-12-26).
HeatHaze.LIVE = false

function HeatHaze.start()
	if not HeatHaze.LIVE and not RunService:IsStudio() then
		return
	end
	build()
	-- Just after the camera and the car move, so the mirage and the exhaust never trail a frame behind.
	RunService:BindToRenderStep("HeatHaze", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		local ok, err = pcall(step, math.min(dt, 0.1))
		if not ok then
			-- Say it once and stand down, rather than every frame.
			warn("HeatHaze:", err)
			RunService:UnbindFromRenderStep("HeatHaze")
		end
	end)
end

return HeatHaze
