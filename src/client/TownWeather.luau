--!strict
-- The town's weather, as the web game's scene/Weather.tsx, weatherLook.ts and the weather half of
-- Atmosphere.tsx / skyFx.ts: the shared schedule (game/weather.ts, converted: every player sees
-- the same shower at the same moment) drives
--   - the light: overcast dims and greys the sun and the colour grade, snow brightens, a summer
--     scorcher warms it, lightning flashes it (weatherLook);
--   - the haze: fog, mist and whiteouts thicken the town's Atmosphere towards the haze colour;
--   - rain, snow and splashes: particle emitters in a box over the ground at the middle of the
--     view, so the weather always fills the screen (Precip);
--   - lightning in storms: a jagged bolt of beams somewhere in view, then weather.strike() so a
--     sound can rumble (onThunder);
--   - a rainbow over the town after a shower, while the streets are still wet;
--   - the ground: roads dark and wet in the rain, lawns and lots white and roads slushy in snow.
--
-- DayNight owns the light and sets it every frame; this nudges what it set, every frame,
-- from what DayNight last wrote (see `nudge`), so the two never fight or compound. The skybox and
-- horizon are not touched. On Mango Key (DayNight.tropic: always sunny there) and in the Sundown
-- Badlands (DayNight.desert) it stands down too.
-- During a race (DayNight.raceFog) or indoors (DayNight.indoor, the
-- Crate Depot) the town's weather stands down.
--
-- Cost: three invisible parts (the sky box, the ground plate and a fixed anchor) carry every
-- emitter, beam and attachment; nothing is created per drop or per frame.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local RoadLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RoadLook")) :: any
local WetLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WetLook"))
local weather = require(Game:WaitForChild("weather")) :: any
local clock = require(Game:WaitForChild("clock")) :: any
local season = require(Game:WaitForChild("scene_season")) :: any
local DayNight = require(script.Parent.DayNight)
local TownCamera = require(script.Parent.TownCamera)
local ClockShift = require(script.Parent.ClockShift)

local TownWeather = {}

local U = 10 -- studs per web unit (Catalog.SCALE, TownCamera.STUDS_PER_UNIT)
local BOW_SEGMENTS = 16 -- straight pieces in each band of the rainbow

-- Weather.tsx SIZES: how many drops, splashes and flakes at full strength (small: phones).
-- Roblox draws particles on the CPU's side of the budget, so the town keeps half the web's drops.
local SIZES = {
	small = { rain = 700, splash = 130, snow = 550 },
	big = { rain = 1400, splash = 260, snow = 1100 },
}
local RAIN_EMITTERS = 4 -- the downpour split over a few emitters, so no one emitter's rate is huge

local RAIN_DAY = Color3.fromHex("#d6e2ee")
local RAIN_NIGHT = Color3.fromHex("#8c9ab5")
local SNOW_NIGHT = Color3.fromHex("#9fabc4")
local SPLASH = Color3.fromHex("#e3edf7")
local HAZE_DAY = Color3.fromHex("#cacbd2")
local HAZE_SNOW = Color3.fromHex("#eef2f7")
-- Lighter than the web's night haze (#201f3a): in Roblox a navy Atmosphere that thick blacked
-- out the town and the sky on a snowy night.
local HAZE_NIGHT = Color3.fromHex("#4a4e78")
local HAZE_DUST = Color3.fromHex("#d6b48c")
local FLASH_SKY = Color3.fromHex("#dfe6ff")
local DUST_SUN = Color3.fromHex("#ffb070")
local HEAT_SUN = Color3.fromHex("#fff1d0")
local BOLT = Color3.fromHex("#eef0ff")

-- Built-in particle pictures every Roblox client has: a soft round glow (squashed into a streak
-- for rain, and as it is for snowflakes) and a ring (splashes). The rain used to be a squashed
-- star, whose thin arms all but vanished from the town view: the rain barely read as rain.
local TEX_RAIN = "rbxasset://textures/particles/forcefield_glow_main.dds"
local TEX_SNOW = "rbxasset://textures/particles/forcefield_glow_main.dds"
local TEX_RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(a: number, b: number, x: number): number
	local t = clamp01((x - a) / (b - a))
	return t * t * (3 - 2 * t)
end
local function grey(c: Color3, amount: number): Color3
	local l = c.R * 0.2126 + c.G * 0.7152 + c.B * 0.0722
	return c:Lerp(Color3.new(l, l, l), amount)
end
local function scale(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

-- weatherLook.ts gloomOf: how much lamps and headlights come on in daytime gloom (0..1).
function TownWeather.gloomOf(w: any): number
	return math.min(1, math.max(0, (w.cloud - 0.45) / 0.45) + w.haze * 0.5)
end

-- At night the haze leans this far from the night sky's own colour towards HAZE_NIGHT.
local NIGHT_LIFT = 0.35

-- weatherLook.ts hazeColor: pale grey by day, whiter in snow, deep blue at night. sky: the colour
-- DayNight gives the air (the baked sky's own haze for this time). By night the haze stays near it:
-- HAZE_NIGHT on its own is far paler than the night sky, so towers and hills past the lit streets
-- faded to flat lilac slabs standing out against the dark sky (Kegan's screenshot 2026-12-14).
function TownWeather.hazeColor(w: any, night: number, sky: Color3?): Color3
	local dark = if sky then sky:Lerp(HAZE_NIGHT, NIGHT_LIFT) else HAZE_NIGHT
	return HAZE_DAY:Lerp(HAZE_SNOW, if w.snow > 0 then math.min(1, w.snow * 1.5) else 0):Lerp(HAZE_DUST, math.min(1, w.dust * 1.2)):Lerp(dark, night)
end

-- skyFx.ts: the finishing touches worked out from the weather and the time of day (the parts the
-- town draws here: fog banks, how low they lie, and the rainbow).
function TownWeather.skyFx(w: any, phase: number, seasonName: string?): { banks: number, low: number, rainbow: number }
	local s = seasonName or season.SEASON
	local night = clock.nightAmount(phase)
	local day = 1 - night
	local mix = w.mix
	local fog, mist, clearing, drizzle = mix.fog or 0, mix.mist or 0, mix.clearing or 0, mix.drizzle or 0
	local steam = if s == "winter" then 0 else clearing * smooth(0.1, 0.5, w.wet) * day
	local banks = math.max(fog, 0.75 * mist, 0.32 * drizzle, 0.3 * steam)
	local low = if banks > 0 then clamp01((0.75 * mist + 0.32 * drizzle + 0.3 * steam) / banks) else 1
	local rainbow = if s == "winter" then 0 else clearing * smooth(0.12, 0.4, w.wet) * smooth(0.5, 0.8, day)
	return { banks = banks, low = low, rainbow = rainbow }
end

-- ?weather=<kind> on the web: one kind at full strength, for testing (nil goes back to the schedule).
local pinned: any = nil
-- A kind at full strength, as the schedule would have it.
function TownWeather.of(kind: string): any
	local f = weather.FEEL[kind]
	assert(f, `no weather kind {kind}`)
	return {
		kind = kind,
		strength = 1,
		mix = weather.mixOf(kind),
		rain = f.rain,
		snow = f.snow,
		cloud = f.cloud,
		haze = f.haze,
		wind = f.wind,
		dust = f.dust,
		wet = if f.rain > 0 then 1 elseif kind == "clearing" then 0.7 else 0,
		cover = if f.snow > 0 then 1 else 0,
		flash = 0,
	}
end
function TownWeather.pin(kind: string?)
	pinned = if kind then TownWeather.of(kind) else nil
end

-- One weather turning into another: k 0 all of a, 1 all of b.
function TownWeather.blend(a: any, b: any, k: number): any
	local out: any = { kind = if k < 0.5 then a.kind else b.kind, flash = 0, mix = {} }
	for _, f in { "strength", "rain", "snow", "cloud", "haze", "wind", "dust", "wet", "cover" } do
		out[f] = a[f] + (b[f] - a[f]) * k
	end
	for _, from in { a.mix, b.mix } do
		for name in from do
			local x, y = a.mix[name] or 0, b.mix[name] or 0
			out.mix[name] = x + (y - x) * k
		end
	end
	return out
end

-- Coast to Coast's own weather (client/CoastSky), on this player's screen only while they race: it goes
-- in front of the schedule itself, so the sky, the plants, the windows and the sounds all have it.
TownWeather.race = nil :: any
local schedule = weather.weatherNow
weather.weatherNow = function(now: number?): any
	return TownWeather.race or schedule(now)
end

-- The weather right now: the shared schedule, or the pinned kind.
function TownWeather.now(now: number): any
	return pinned or weather.weatherNow(now)
end

-- Reduce flashing (web game/flashing.ts): softer lightning. Read from the player's CalmFlashing
-- attribute, which Rave Mode's heads-up (and, later, the menu) sets.
local function calm(): boolean
	local p = Players.LocalPlayer
	return p ~= nil and p:GetAttribute("CalmFlashing") == true
end

-- ---------- The light ----------
-- `written[inst][prop]` is what this module last wrote (read back, so rounding can't fool it);
-- anything else there is a fresh value from DayNight and becomes the new base.
local written: { [Instance]: { [string]: any } } = {}
local base: { [Instance]: { [string]: any } } = {}
local function nudge(inst: Instance?, prop: string, f: (any) -> any)
	if not inst then
		return
	end
	local i = inst :: any
	local w = written[inst]
	if not w then
		w = {}
		written[inst] = w
		base[inst] = {}
	end
	local cur = i[prop]
	if w[prop] == nil or cur ~= w[prop] then
		base[inst][prop] = cur
	end
	i[prop] = f(base[inst][prop])
	w[prop] = i[prop]
end
-- Puts back what DayNight set (a race starting, or the module stopping).
local function release()
	for inst, props in base do
		local w = written[inst] or {}
		for prop, v in props do
			-- Only what still holds this module's nudge: a value DayNight has set since (a race's
			-- or the Crate Depot's light, applied at once) stays.
			if inst.Parent ~= nil and (inst :: any)[prop] == w[prop] then
				(inst :: any)[prop] = v
			end
		end
	end
	written = {}
	base = {}
end

-- weatherLook.ts weatherLook plus Weather.tsx TownFog, on top of DayNight's light.
local function light(w: any, night: number, fx: { banks: number, low: number, rainbow: number })
	local c = w.cloud
	local heat = w.mix.heat or 0
	local flash = w.flash or 0
	nudge(Lighting, "Brightness", function(v)
		-- Gentler than the web's 0.72: Roblox's light has far less fill, so a full overcast at
		-- night left almost nothing.
		return v * (1 - 0.45 * c) * (1 + 0.08 * heat)
	end)
	nudge(Lighting, "ColorShift_Top", function(v)
		local sun = grey(v, 0.7 * c)
		if w.dust > 0 then
			sun = sun:Lerp(DUST_SUN, 0.5 * w.dust)
		end
		return sun:Lerp(HEAT_SUN, 0.35 * heat)
	end)
	nudge(Lighting, "OutdoorAmbient", function(v)
		-- The sky's fill greys under cloud and rises off lying snow; a flash lights the whole sky.
		local k = (1 - 0.1 * c) * (1 + 0.15 * w.snow)
		return scale(grey(v, 0.6 * c), k):Lerp(FLASH_SKY, math.min(1, flash * 0.8))
	end)
	nudge(Lighting, "Ambient", function(v)
		return scale(grey(v, 0.6 * c), 1 + 0.15 * w.snow):Lerp(FLASH_SKY, math.min(1, flash * 0.5))
	end)
	nudge(Lighting, "ExposureCompensation", function(v)
		local exposure = 2 ^ v
		local e = exposure * (1 - 0.22 * c) * (1 + 0.05 * w.snow) * (1 + 0.05 * heat) + 0.3 * flash
		return math.log(math.max(e, 0.05), 2)
	end)
	local grade = Lighting:FindFirstChild("Grade")
	nudge(grade, "Saturation", function(v)
		-- (Half the web's 0.2: snow is about half of winter, and the town went grey with it.)
		return v - 0.1 * c - 0.06 * heat
	end)
	nudge(grade, "Contrast", function(v)
		-- DayNight writes (contrast - 1) * 1.5.
		-- Never flatter than plain: a blizzard used to wash the whole picture out.
		return math.max(v - (0.05 * c + 0.1 * w.haze) * 1.5, math.min(v, 0))
	end)
	nudge(grade, "TintColor", function(v)
		-- Cool highlights under cloud, warm ones on a scorcher or in blowing dust.
		local warm = 0.035 * heat + 0.04 * w.dust
		return Color3.new(math.clamp(v.R * (1 - 0.01 * c) * (1 + warm * 0.4), 0, 1), v.G, math.clamp(v.B * (1 + 0.012 * c) * (1 - warm), 0, 1))
	end)
	nudge(Lighting:FindFirstChild("Glow"), "Intensity", function(v)
		return v * (1 + 0.1 * c) -- lamps and headlights glow in the gloom
	end)
	nudge(Lighting:FindFirstChild("Rays"), "Intensity", function(v)
		return v * (1 - clamp01(c * 1.4)) -- no shafts of sun through cloud
	end)
	-- The haze: far fog thins under ground banks, which carry most of a fog's look on the web
	-- (heightFog.ts). Roblox has one Atmosphere, so both thicken it, banks a little less when low.
	local air = Lighting:FindFirstChild("Air")
	local far = w.haze * (1 - fx.banks)
	local k = clamp01(math.max(far, fx.banks * (1 - 0.35 * fx.low)))
	if air then
		-- DayNight thins the air the further back the camera stands (0.08 by the streets), so the
		-- weather's haze thins with it: from the town view a shower used to drown the town in murk.
		nudge(air, "Density", function(v)
			-- Thinner than the web's fog: Roblox's Atmosphere at 0.42 and Haze 2.6 swallowed
			-- everything past a hundred studs in a white wall (a snowy day race on Main Street).
			local thick = 0.24 * math.clamp(v / 0.08, 0, 1)
			return v + (thick - v) * k
		end)
		nudge(air, "Haze", function(v)
			return v + (1.4 - v) * k
		end)
		nudge(air, "Color", function(v)
			return v:Lerp(TownWeather.hazeColor(w, night, v), math.min(1, k * 1.5 + c * 0.3))
		end)
		nudge(air, "Decay", function(v)
			return v:Lerp(TownWeather.hazeColor(w, night, v), math.min(1, k * 1.5 + c * 0.3))
		end)
		nudge(air, "Glare", function(v)
			return v * (1 - c)
		end)
	end
end

-- ---------- What falls ----------
type Kit = {
	folder: Folder,
	sky: Part,
	ground: Part,
	anchor: Part,
	rain: { ParticleEmitter },
	snow: ParticleEmitter,
	splash: ParticleEmitter,
	bolt: { Beam },
	boltAt: { Attachment },
	bow: { { Beam } },
	bowAt: { { Attachment } },
}
local kit: Kit? = nil

local function holder(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Parent = parent
	return p
end

local function emitter(parent: Instance, texture: string, dir: Enum.NormalId): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = dir
	e.Rate = 0
	e.Enabled = false
	e.LightInfluence = 0
	e.LockedToPart = false
	e.Parent = parent
	return e
end

local function build(): Kit
	local folder = Instance.new("Folder")
	folder.Name = "TownWeather"
	local sky = holder("WeatherSky", folder)
	local ground = holder("WeatherGround", folder)
	-- Lightning and the rainbow hang off a part that never moves, so their places stay put.
	local anchor = holder("WeatherAnchor", folder)
	anchor.CFrame = CFrame.new()
	local rain = {}
	for i = 1, RAIN_EMITTERS do
		local e = emitter(sky, TEX_RAIN, Enum.NormalId.Bottom)
		e.Name = `Rain{i}`
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(3)
		table.insert(rain, e)
	end
	local snow = emitter(sky, TEX_SNOW, Enum.NormalId.Bottom)
	snow.Name = "Snow"
	snow.SpreadAngle = Vector2.new(6, 6)
	local splash = emitter(ground, TEX_RING, Enum.NormalId.Top)
	splash.Name = "Splash"
	splash.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	splash.Speed = NumberRange.new(0.01)
	-- Lightning: a main stroke of SEGS - 6 beams and one fork of 6.
	local bolt, boltAt = {}, {}
	for i = 1, 24 do
		local a = Instance.new("Attachment")
		a.Name = `Bolt{i}`
		a.Parent = anchor
		table.insert(boltAt, a)
	end
	for i = 1, 22 do
		local b = Instance.new("Beam")
		b.Name = `Bolt{i}`
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Segments = 1
		b.Color = ColorSequence.new(BOLT)
		b.Enabled = false
		b.Parent = anchor
		table.insert(bolt, b)
	end
	-- The rainbow: six bands of the main bow and six of the faint second bow outside it. Each band
	-- is a chain of short straight beams round a half circle (one curved beam per band drew as a
	-- few straight lines with corners from far off).
	local bow, bowAt = {}, {}
	for i = 1, 12 do
		local ats, beams = {}, {}
		for j = 0, BOW_SEGMENTS do
			local a = Instance.new("Attachment")
			a.Name = `Bow{i}_{j}`
			a.Parent = anchor
			table.insert(ats, a)
		end
		for j = 1, BOW_SEGMENTS do
			local b = Instance.new("Beam")
			b.Name = `Bow{i}_{j}`
			b.Attachment0, b.Attachment1 = ats[j], ats[j + 1]
			b.FaceCamera = true
			b.LightEmission = 1
			b.LightInfluence = 0
			b.Segments = 1
			b.Enabled = false
			b.Parent = anchor
			table.insert(beams, b)
		end
		table.insert(bow, beams)
		table.insert(bowAt, ats)
	end
	folder.Parent = workspace
	return { folder = folder, sky = sky, ground = ground, anchor = anchor, rain = rain, snow = snow, splash = splash, bolt = bolt, boltAt = boltAt, bow = bow, bowAt = bowAt }
end

-- Weather.tsx frameFor: where the weather box sits, how big a box fills the view, and how many
-- studs a pixel is there. `free` is a camera down among the streets (walking or driving).
type Frame = { center: Vector3, span: number, top: number, px: number, dist: number, free: boolean, ahead: Vector3 }
function TownWeather.frame(cam: Camera, free: boolean?): Frame
	local cf = cam.CFrame
	local fwd = cf.LookVector
	if free then
		-- Free view (perspective): a box on the ground ahead of the camera, sized to how far up it
		-- is. The web fades out every drop within a few metres of the lens (PRECIP_VERT's vFade);
		-- Roblox can't fade a particle by its distance, so the box starts NEAR studs ahead instead,
		-- and the drops ride along with it (precip), so no streak ever whips past the lens.
		local t = if fwd.Y < -0.05 then math.min(-cf.Position.Y / fwd.Y, 45 * U) else 30 * U
		local d = (fwd * t).Magnitude
		local span = math.ceil(math.min(120 * U, math.max(40 * U, d * 1.2 + 20 * U)) / (8 * U)) * 8 * U
		local flat = Vector3.new(fwd.X, 0, fwd.Z)
		if flat.Magnitude < 1e-3 then
			flat = Vector3.new(cf.UpVector.X, 0, cf.UpVector.Z)
		end
		flat = if flat.Magnitude < 1e-3 then Vector3.new(0, 0, -1) else flat.Unit
		local center = cf.Position + flat * (TownWeather.NEAR + span / 2)
		return {
			center = Vector3.new(center.X, 0, center.Z),
			span = span,
			top = math.max(22 * U, cf.Position.Y + 6 * U),
			px = 0.02 * U + d * 0.0006,
			dist = d,
			free = true,
			ahead = flat,
		}
	end
	-- Bird's-eye: the ground point in the middle of the screen.
	local t = if fwd.Y < -0.05 then -cf.Position.Y / fwd.Y else 1000
	local center = cf.Position + fwd * t
	center = Vector3.new(center.X, 0, center.Z)
	local dist = (cf.Position - center).Magnitude
	local view = cam.ViewportSize
	local vy = math.max(view.Y, 2)
	local tall = 2 * dist * math.tan(math.rad(cam.FieldOfView / 2))
	local wide = tall * math.max(view.X, 2) / vy
	local h = tall / math.max(0.3, -fwd.Y)
	-- Rounded up in steps so zooming doesn't reshuffle every drop.
	local span = math.min(2400, math.ceil((math.max(wide, h) * 1.15 + 14 * U) / (8 * U)) * 8 * U)
	return { center = center, span = span, top = math.max(22 * U, cf.Position.Y * 0.6), px = tall / vy, dist = dist, free = false, ahead = Vector3.zero }
end

-- How far ahead of a street-level camera the falling weather starts (studs): the web's fade
-- (gone by 1.2, full by 3.5 web units) plus room for the wind to blow a drop back towards the lens.
TownWeather.NEAR = 6 * U

local function small(cam: Camera): boolean
	-- Settings > Graphics (client/Prefs): Saver always draws the lighter weather, High the full.
	local g = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("Graphics")
	if g == "saver" or g == "high" then
		return g == "saver"
	end
	local v = cam.ViewportSize
	return math.min(v.X, v.Y) < 700
end

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], math.clamp(p[2], 0, 1)))
	end
	return NumberSequence.new(keys)
end

-- Weather.tsx Precip, in emitter terms: the same drops per area, speeds, colours and wind.
local function precip(k: Kit, w: any, night: number, fr: Frame, sizes: { rain: number, splash: number, snow: number })
	local gust = w.wind * 9 * U
	local rain = math.min(1, w.rain)
	local snowAmt = math.min(1, math.max(w.snow, w.dust))
	local rainV = Vector3.new(gust, -26 * U, gust * 0.35)
	local snowSpeed = 3.2 * U * (1 + w.wind * 0.6)
	local snowV = Vector3.new(gust * 1.4, -snowSpeed, gust * 0.5)
	-- The sky box tilts so its underside faces the way the drops fly.
	local v = if rain >= snowAmt then rainV else snowV
	local down = v.Unit
	-- On foot it also turns with the camera, so its near edge stays square on to the lens.
	local right = down:Cross(if fr.free then fr.ahead else Vector3.new(0, 0, 1))
	if right.Magnitude < 1e-3 then
		right = Vector3.new(1, 0, 0)
	end
	right = right.Unit
	local back = right:Cross(-down).Unit
	local top = fr.center + Vector3.new(0, fr.top, 0)
	if fr.free then
		-- The wind carries each drop sideways as it falls: centre that path on the box, and push the
		-- box back by half of it, so not even a wind blowing at the camera brings one in close.
		local sideways = Vector3.new(v.X, 0, v.Z) * (fr.top / v.Magnitude)
		top += fr.ahead * (sideways.Magnitude / 2) - sideways / 2
	end
	-- On foot the drops ride along with the box, which stays ahead of the camera, so the street
	-- you walk or drive into never has a drop sitting in front of the lens.
	for _, e in k.rain do
		e.LockedToPart = fr.free
	end
	k.snow.LockedToPart = fr.free
	k.sky.CFrame = CFrame.fromMatrix(top - down * 0, right, -down, back)
	k.sky.Size = Vector3.new(fr.span, 1, fr.span)
	k.ground.CFrame = CFrame.new(fr.center + Vector3.new(0, 0.04 * U, 0))
	k.ground.Size = Vector3.new(fr.span * 0.8, 0.2, fr.span * 0.8)

	-- Rain: long thin streaks lined up with how they fall.
	local fall = fr.top / rainV.Magnitude
	local alive = sizes.rain * rain
	local len = 1.3 * U * (0.6 + 0.4 * w.rain)
	-- The glow is soft, its edges see-through, so it carries a little more than the web's streak.
	local opacity = math.min(1, 0.55 + 0.3 * w.rain + (w.flash or 0) * 0.3)
	local rainColor = RAIN_DAY:Lerp(RAIN_NIGHT, night)
	for _, e in k.rain do
		e.Enabled = alive > 1
		e.Rate = alive / fall / #k.rain
		e.Lifetime = NumberRange.new(fall * 0.95, fall * 1.05)
		e.Speed = NumberRange.new(rainV.Magnitude)
		-- Squash 3 makes a particle about four times taller and a quarter as wide. The web draws
		-- 1.5 pixels wide; the glow's visible core is only about half its square, and Roblox drops
		-- anything thinner than a pixel or so, so from the town view it's kept three pixels across
		-- (a streak about 30 pixels long, as the web's). On foot it is that much thicker than the
		-- web's thin streak, so the core comes out the web's width.
		e.Size = NumberSequence.new(if fr.free then math.max(len / 4 * 1.5, fr.px * 6) else math.max(len / 4, fr.px * 12))
		e.Color = ColorSequence.new(rainColor)
		e.Transparency = seq({ { 0, 1 }, { 0.06, 1 - opacity }, { 1, 1 - opacity } })
	end

	-- Snow (or blowing sand): soft flakes drifting down with the wind.
	local sand = w.dust > w.snow
	local sv = if sand then Vector3.new(gust * 2.4, -1.5 * U, gust * 0.8) else snowV
	local slife = fr.top / sv.Magnitude
	local flakes = sizes.snow * snowAmt
	local s = k.snow
	s.Enabled = flakes > 1
	s.Rate = flakes / slife
	s.Lifetime = NumberRange.new(slife * 0.95, slife * 1.05)
	s.Speed = NumberRange.new(sv.Magnitude * 0.75, sv.Magnitude * 1.25)
	s.Size = NumberSequence.new(math.max(0.1 * U, (if sand then 3.4 else 4.2) * fr.px) * 0.8)
	local flake = if sand then Color3.fromHex("#b48650") else Color3.new(1, 1, 1):Lerp(SNOW_NIGHT, night * 0.6)
	s.Color = ColorSequence.new(flake)
	local so = if sand then 0.7 else 0.95
	s.Transparency = seq({ { 0, 1 }, { 0.06, 1 - so }, { 1, 1 - so } })

	-- Splashes: rings spreading where the drops land.
	local p = k.splash
	local cycle = 1 / 1.9
	local rings = sizes.splash * math.min(1, w.rain * 1.3)
	p.Enabled = rings > 1
	p.Rate = rings / cycle
	p.Lifetime = NumberRange.new(cycle * 0.8, cycle * 1.3)
	p.Size = seq({ { 0, 0.1 * U }, { 1, 0.32 * U } })
	p.Color = ColorSequence.new(SPLASH)
	local po = 0.55 * (1 - night * 0.5)
	p.Transparency = seq({ { 0, 1 - po }, { 1, 1 } })
end

-- ---------- Lightning ----------
-- Weather.tsx flashCurve: the flash's brightness t seconds after a strike, and Reduce flashing's
-- single soft glow.
local function flashCurve(t: number): number
	if t < 0 then
		return 0
	elseif t < 0.07 then
		return 1
	elseif t < 0.13 then
		return 0.25
	elseif t < 0.2 then
		return 0.85
	end
	return math.max(0, 0.85 * (1 - (t - 0.2) / 0.45))
end
local function softFlash(t: number): number
	return if t < 0 then 0 else 0.3 * math.max(0, 1 - math.abs(t - 0.25) / 0.25)
end

-- Puts an attachment at a place in the world (its part stands at the origin).
local function place(_k: Kit, a: Attachment, world: CFrame)
	a.CFrame = world
end

local storm = { next = 3 + math.random() * 5, at = -10 }
local function placeBolt(k: Kit, fr: Frame)
	local g = fr.center + Vector3.new((math.random() - 0.5) * fr.span * 0.5, 0, (math.random() - 0.5) * fr.span * 0.5)
	local height = 45 * U
	local width = 0.12 * U + fr.px * 2.5
	local main = 16
	local pts = {}
	for i = 0, main do
		local j = if i == 0 or i == main then 0 else 1
		table.insert(pts, Vector3.new(g.X + j * (math.random() - 0.5) * 3.2 * U, height * (1 - i / main), g.Z + j * (math.random() - 0.5) * 3.2 * U))
	end
	for i = 1, main + 1 do
		place(k, k.boltAt[i], CFrame.new(pts[i]))
	end
	for i = 1, main do
		local b = k.bolt[i]
		b.Attachment0, b.Attachment1 = k.boltAt[i], k.boltAt[i + 1]
		b.Width0, b.Width1 = width, width
	end
	-- One fork off the upper half.
	local at = pts[3 + math.random(0, 3)]
	local dir = Vector3.new((math.random() - 0.5) * 2, -2.2, (math.random() - 0.5) * 2).Unit
	place(k, k.boltAt[main + 2], CFrame.new(at))
	for i = 1, 6 do
		local nxt = at + dir * 2.6 * U + Vector3.new((math.random() - 0.5) * 1.4 * U, 0, (math.random() - 0.5) * 1.4 * U)
		local a1 = if main + 2 + i <= #k.boltAt then k.boltAt[main + 2 + i] else nil
		if not a1 then
			break
		end
		place(k, a1, CFrame.new(nxt))
		local b = k.bolt[main + i]
		b.Attachment0, b.Attachment1 = k.boltAt[main + 1 + i], a1
		b.Width0, b.Width1 = width * 0.6, width * 0.6
		at = nxt
	end
end

local function lightning(k: Kit, w: any, t: number, fr: Frame)
	local stormy = w.kind == "storm" and w.rain > 0.5
	if stormy and t > storm.next then
		storm.at = t
		storm.next = t + 4 + math.random() * 9
		placeBolt(k, fr)
		-- Sound travels slower than light: a far strike rumbles in later and softer.
		local far = math.random()
		weather.strike(400 + far * 2200, 1 - far * 0.6)
	elseif not stormy and storm.next < t + 2 then
		storm.next = t + 2 + math.random() * 4
	end
	local f = (if calm() then softFlash else flashCurve)(t - storm.at)
	w.flash = f
	local tr = 1 - math.min(1, f * 1.4)
	for _, b in k.bolt do
		b.Enabled = f > 0.01 and b.Attachment0 ~= nil
		b.Transparency = NumberSequence.new(tr)
	end
end

-- ---------- Rainbow ----------
-- Atmosphere.tsx: seen from above, a fixed bow over the middle of town (BOW_RADIUS 18), red outside
-- to violet inside, a faint second bow outside it the other way round, fading towards the ground.
local BOW_RADIUS = 18 * U
local function hue(h: number): Color3
	local function ch(o: number): number
		return math.clamp(math.abs(((h * 6 + o) % 6) - 3) - 1, 0, 1)
	end
	return Color3.new(ch(0), ch(4), ch(2))
end
local function rainbow(k: Kit, o: number, cam: Camera, origin: Vector3)
	local on = o > 0.01
	for _, band in k.bow do
		for _, b in band do
			b.Enabled = on
		end
	end
	if not on then
		return
	end
	local cf = cam.CFrame
	local up, right, fwd = cf.UpVector, cf.RightVector, cf.LookVector
	-- Pulled towards the camera so it hangs over the roofs, and shrunk to look the same size.
	local d = (origin - cf.Position):Dot(fwd)
	local pull = math.min(d * 0.4, 200)
	local s = (d - pull) / math.max(d, 1)
	local feet = origin - up * BOW_RADIUS * 0.25 * s - fwd * pull
	-- How much of a band shows at t (0 and 1 its feet): faded towards the ground, as the web's.
	local function shown(t: number): number
		local e = math.min(t, 1 - t)
		return if e < 0.08 then 0 elseif e < 0.18 then (e - 0.08) / 0.1 else 1
	end
	for i = 1, 12 do
		local second = i > 6
		local j = if second then i - 6 else i
		local b = (j - 0.5) / 6
		local r = (if second then 1.1 + b * 0.09 else 0.96 - b * 0.1) * BOW_RADIUS * s
		local a = (if second then 0.35 else 1) * math.sin(b * math.pi) * o * 0.55
		local w = (if second then 0.09 else 0.1) * BOW_RADIUS * s / 6 * 1.15
		local colour = ColorSequence.new(hue(b * 0.78))
		local ats = k.bowAt[i]
		for n = 0, BOW_SEGMENTS do
			local t = n / BOW_SEGMENTS
			local ang = math.pi * t
			place(k, ats[n + 1], CFrame.new(feet - right * (r * math.cos(ang)) + up * (r * math.sin(ang))))
		end
		for n, beam in k.bow[i] do
			local t0, t1 = (n - 1) / BOW_SEGMENTS, n / BOW_SEGMENTS
			beam.Width0, beam.Width1 = w, w
			beam.Color = colour
			beam.Transparency = seq({ { 0, 1 - a * shown(t0) }, { 1, 1 - a * shown(t1) } })
		end
	end
end

-- ---------- Each frame ----------
local started = false
local active = false
local function townOrigin(): Vector3
	local towns = workspace:FindFirstChild("Towns")
	local me = Players.LocalPlayer
	if towns and me then
		for _, f in towns:GetChildren() do
			if f:GetAttribute("Owner") == me.UserId then
				local o = f:GetAttribute("Origin")
				if typeof(o) == "Vector3" then
					return o
				end
			end
		end
	end
	return Vector3.zero
end

-- ---------- The ground (weatherLook.ts wetRoad and weatherBaked) ----------
-- Rain darkens what faces up (roads by a third, lawns and lots a little); snow lies white on the
-- lawns and lots and in grey slush on the roads. No new parts: the town's own ground pieces
-- (TownView's Turf, Lot and Asphalt) are recoloured, each keeping what it was in attributes so
-- it always goes back to its own colour. The meadows round the town stay as they are, as on the web.
-- Every other road (the world's, the spurs, Velora's, and the Terrain roads, shared/RoadLook)
-- takes the same wet and slush as the town's asphalt, so no road changes colour where it meets the
-- next.
local SNOW_COAT = Color3.new(0.93, 0.95, 0.98)
local SLUSH = Color3.new(0.78, 0.82, 0.86)
local groundParts: { BasePart } = {}
local groundScan = -math.huge
local groundWas = { wet = 0, cover = 0 }
local terrainCoated = false -- the weather has the Terrain's asphalt (server/Landscape sets it plain)

-- A road's coat over its own colour: dark and wet, then grey slush in patches (about half the
-- road on average).
-- How much a soaked road mirrors the sky (Reflectance), on top of its own.
local WET_SHINE = 0.14

local function roadLook(base: Color3, wet: number, cover: number): Color3
	return scale(base, 1 - 0.32 * wet):Lerp(SLUSH, cover * 0.6 * 0.85)
end

local function groundLook(p: BasePart, wet: number, cover: number)
	if p.Material == Enum.Material.Snow then
		return -- (a winter lawn, client/SeasonLook: snow already, and the land round it isn't coated)
	end
	local base = p:GetAttribute("WeatherColor")
	if typeof(base) ~= "Color3" then
		base = p.Color
		p:SetAttribute("WeatherColor", base)
	end
	local tex = p:FindFirstChild("Ground")
	if tex and tex:IsA("Texture") and tex:GetAttribute("WeatherT") == nil then
		tex:SetAttribute("WeatherT", tex.Transparency)
	end
	if p.Name == "Asphalt" or p:GetAttribute("Road") == true then
		p.Color = roadLook(base :: Color3, wet, cover)
		-- A wet road mirrors the sky a little (dimmed again under slush).
		local r0 = p:GetAttribute("WeatherR")
		if type(r0) ~= "number" then
			r0 = p.Reflectance
			p:SetAttribute("WeatherR", r0)
		end
		p.Reflectance = (r0 :: number) + WET_SHINE * wet * (1 - cover)
	else
		-- Facing up: a glossy film in the rain, a white coat in the snow.
		local snowy = math.min(1, cover * 1.1)
		p.Color = scale(base :: Color3, 1 - 0.12 * wet):Lerp(SNOW_COAT, snowy)
		if tex and tex:IsA("Texture") then
			local t0 = tex:GetAttribute("WeatherT") :: number
			tex.Transparency = t0 + (1 - t0) * snowy * 0.9
			tex.Color3 = scale(Color3.new(1, 1, 1), 1 - 0.12 * wet)
		end
	end
end

local function groundRestore()
	for _, p in groundParts do
		local base = p:GetAttribute("WeatherColor")
		if typeof(base) == "Color3" then
			p.Color = base
		end
		p:SetAttribute("WeatherColor", nil)
		local r0 = p:GetAttribute("WeatherR")
		if type(r0) == "number" then
			p.Reflectance = r0
			p:SetAttribute("WeatherR", nil)
		end
		local tex = p:FindFirstChild("Ground")
		if tex and tex:IsA("Texture") then
			local t0 = tex:GetAttribute("WeatherT")
			if type(t0) == "number" then
				tex.Transparency = t0
			end
			tex.Color3 = Color3.new(1, 1, 1)
			tex:SetAttribute("WeatherT", nil)
		end
	end
	groundParts = {}
	groundScan = -math.huge
	if terrainCoated then
		workspace.Terrain:SetMaterialColor(Enum.Material.Asphalt, Color3.fromHex(RoadLook.TERRAIN_HEX))
		terrainCoated = false
	end
end

-- The roads outside the towns (server/World's Roads and Spurs, client/Metro's streets and deck):
-- plain parts marked Road, straight under those folders.
local function outsideRoads(found: (BasePart) -> ())
	local world = workspace:FindFirstChild("World")
	for _, folder in { if world then world:FindFirstChild("Roads") else nil, if world then world:FindFirstChild("Spurs") else nil, workspace:FindFirstChild("Metro") } do
		if folder then
			for _, d in folder:GetChildren() do
				if d:IsA("BasePart") and d:GetAttribute("Road") == true then
					found(d)
				end
			end
		end
	end
end

local GROUND_NAMES = { Turf = true, Lot = true, Asphalt = true }
-- A town's own plots of land (TownView: parts in its Land folder, under the turf and lots) are
-- coated too, so a gap in the lawn while it's laid again shows snow, not green.
local function isGround(d: Instance): boolean
	return d:IsA("BasePart") and (GROUND_NAMES[d.Name] == true or (d.Parent ~= nil and d.Parent.Name == "Land"))
end
-- Ground the town has just put down (placing, moving or bulldozing a building lays the whole lawn
-- again, and new lots and roads arrive), coated on the next frame rather than at the next scan, so
-- the snow never blinks off. A lawn's picture that lands after its part counts too.
local groundNew: { BasePart } = {}
local watching: Instance? = nil
local function watchTowns(towns: Instance)
	if watching == towns then
		return
	end
	watching = towns
	towns.DescendantAdded:Connect(function(d: Instance)
		if watching ~= towns then
			return
		end
		if isGround(d) then
			table.insert(groundNew, d :: BasePart)
		elseif d:IsA("Texture") and d.Name == "Ground" then
			local p = d.Parent
			if p and p:IsA("BasePart") and isGround(p) then
				table.insert(groundNew, p)
			end
		end
	end)
end

local function ground(w: any, t: number)
	local wet = math.clamp(w.wet or 0, 0, 1)
	local cover = math.clamp(w.cover or 0, 0, 1)
	if wet < 0.005 and cover < 0.005 then
		if #groundParts > 0 then
			groundRestore()
		end
		groundWas.wet, groundWas.cover = 0, 0
		table.clear(groundNew)
		return
	end
	local towns = workspace:FindFirstChild("Towns")
	if towns then
		watchTowns(towns)
	end
	-- What the town has just put down: coat it now, with the weather as it is.
	if #groundNew > 0 and #groundParts > 0 then
		local known = {}
		for _, p in groundParts do
			known[p] = true
		end
		for _, p in groundNew do
			if p.Parent then
				groundLook(p, groundWas.wet, groundWas.cover)
				if not known[p] then
					known[p] = true
					table.insert(groundParts, p)
				end
			end
		end
	end
	table.clear(groundNew)
	-- New plots and roads turn up now and then: look again every few seconds.
	local fresh = false
	if t - groundScan > 4 then
		groundScan = t
		local seen = {}
		for _, p in groundParts do
			seen[p] = true
		end
		if towns then
			for _, d in towns:GetDescendants() do
				if isGround(d) and not seen[d] then
					table.insert(groundParts, d :: BasePart)
					fresh = true
				end
			end
		end
		outsideRoads(function(d: BasePart)
			if not seen[d] then
				seen[d] = true
				table.insert(groundParts, d)
				fresh = true
			end
		end)
	end
	-- Only when the weather has moved on enough to see (it changes over minutes).
	if not fresh and math.abs(wet - groundWas.wet) < 0.01 and math.abs(cover - groundWas.cover) < 0.01 then
		return
	end
	groundWas.wet, groundWas.cover = wet, cover
	-- The Terrain roads (one colour for all of the Terrain's asphalt, set on this client only).
	terrainCoated = true
	workspace.Terrain:SetMaterialColor(Enum.Material.Asphalt, roadLook(Color3.fromHex(RoadLook.TERRAIN_HEX), wet, cover))
	local keep = {}
	for _, p in groundParts do
		if p.Parent then
			groundLook(p, wet, cover)
			table.insert(keep, p)
		end
	end
	groundParts = keep
end

-- What the last step drew, for the emulator's pictures and tests.
TownWeather.last = nil :: any

-- How wet the roads are right now (shared/WetLook.Road), as this last drew them: dry wherever the town's
-- weather stands down (a race, indoors, the desert, Mango Key). client/WetRoads, client/RainGlass.
local roadNow = WetLook.DRY
function TownWeather.road(): WetLook.Road
	return if active then roadNow else WetLook.DRY
end

-- One frame of town weather at `now` (ms), `t` seconds into the session.
function TownWeather.step(now: number, t: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if DayNight.raceFog ~= nil or DayNight.indoor ~= nil or DayNight.tropic or DayNight.desert then
		-- A race brings its own sky, and the Crate Depot is a closed room: put the town's light
		-- back and stop drawing. (Indoors it kept nudging the depot's light: under cloud or snow
		-- the room went dim and grey, and snow fell inside.)
		DayNight.cover = 0
		if active then
			active = false
			release()
			groundRestore()
			groundWas.wet, groundWas.cover = 0, 0
			if kit then
				kit.folder.Parent = nil
			end
		end
		return
	end
	local k = kit or build()
	kit = k
	if not active then
		active = true
		k.folder.Parent = workspace
	end
	local w = TownWeather.now(now)
	if DayNight.snowcrest then
		-- Up in Snowcrest Peaks (client/Snowcrest) it's winter whatever the season below: rain
		-- comes down as snow, and there's always a gentle fall of it.
		local cold = table.clone(w)
		cold.snow = math.max(w.snow or 0, w.rain or 0, 0.35)
		cold.rain = 0
		cold.wet = 0
		w = cold
	end
	local phase = clock.dayPhase(now)
	local night = clock.nightAmount(phase)
	local fx = TownWeather.skyFx(w, phase)
	local fr = TownWeather.frame(cam, TownCamera.isWalking())
	lightning(k, w, t, fr)
	light(w, night, fx)
	DayNight.cover = w.cloud
	local falling = w
	if TownWeather.race then
		-- (client/CoastFall draws a racer's rain and snow, close round the car.)
		falling = table.clone(w)
		falling.rain, falling.snow, falling.dust = 0, 0, 0
	end
	precip(k, falling, night, fr, if small(cam) then SIZES.small else SIZES.big)
	rainbow(k, fx.rainbow, cam, townOrigin())
	ground(w, t)
	roadNow = WetLook.road(w)
	TownWeather.last = { weather = w, night = night, fx = fx, frame = fr }
end

-- The parts this draws with, for the emulator's pictures.
function TownWeather.kit(): any
	return kit
end

function TownWeather.start()
	if started then
		return
	end
	started = true
	-- A brand new player's first minutes are always sunny (App.tsx: setCalmSky through the tutorial).
	local store = require(Game:WaitForChild("store")) :: any
	local Remote = require(script.Parent.Remote) :: any
	local function calmSky()
		local s = store.useGame.getState()
		weather.setCalmSky((s.tutorial or 0) < 99)
	end
	calmSky()
	Remote.changed:Connect(calmSky)
	local t0 = os.clock()
	-- After DayNight's own step, so the nudges land on this frame's light.
	RunService:BindToRenderStep("TownWeather", Enum.RenderPriority.Camera.Value + 2, function()
		TownWeather.step(ClockShift.now(), os.clock() - t0)
	end)
end

return TownWeather
