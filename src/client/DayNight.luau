--!strict
-- The town's light through the day, as the web game's DayNight and look.ts: the shared 20-minute
-- town clock (game/clock.ts, the same for every player) turns the sun, and the light colours and
-- colour grade blend between the day, golden-hour and night keys, nudged for the season. Roblox
-- stands in for the web's post-processing with ColorCorrection, Bloom and Atmosphere.

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Raceway = require(Shared:WaitForChild("Raceway")) :: any
local Derby = require(Shared:WaitForChild("Derby")) :: any
local SunPath = require(Shared:WaitForChild("SunPath")) :: any
local SunCloth = require(Shared:WaitForChild("SunCloth")) :: any
local Horizon = require(script.Parent.Horizon)
local ClockShift = require(script.Parent.ClockShift)
local Detail = require(script.Parent.Detail)

local DayNight = {}

-- Set by the race screen while a race runs: its venue's fog colour and distances (studs). A room
-- (the Daily Spin's tyre shop) also shuts out the sun: only its own lamps and `ambient` light it.
-- `owner` is the scene's own screen or world: once it is gone the fog goes with it, so a scene that
-- closed without ending its fog (an error in its close, a screen removed some other way) can't
-- leave its haze over the town or the city streets (2026-12-18: the Daily Spin's dark room fog,
-- ending at 300 studs, was found over Velora at night with no race running).
export type Fog = { color: Color3, near: number, far: number, room: { ambient: Color3 }?, owner: Instance? }
DayNight.raceFog = nil :: Fog?
DayNight.indoor = nil :: any
-- On Mango Key (client/Island): always summer there, whatever the season (its light's season nudge
-- is summer's, and client/TownWeather stands down: no snow or rain on the island).
DayNight.tropic = false
-- In the Sundown Badlands (client/Desert): always summer there too, the same way.
DayNight.desert = false
-- A sandstorm where the camera is, 0..1 (client/Sandglass): the air thick with sand.
DayNight.storm = 0
-- Ash in the air over Mango Key while Mount Ember erupts, 0..1 (client/EruptionAsh): a dark, smoky
-- orange sky and a duller sun.
DayNight.ash = 0
-- Light ground fog about, 0..1 (client/GroundFog): a touch more haze in the air with it.
DayNight.mist = 0
-- In Snowcrest Peaks (client/Snowcrest): always winter there, whatever the season on the farms.
DayNight.snowcrest = false
local airKept: Atmosphere? = nil

type Key = {
	sun: Color3,
	sunIntensity: number,
	sky: Color3,
	ground: Color3,
	hemi: number,
	env: number,
	exposure: number,
	contrast: number,
	saturation: number,
	vibrance: number,
	tint: Color3,
	bloom: number,
	threshold: number,
	spec: number,
}

local function key(k: { [string]: any }): Key
	return {
		sun = Color3.fromHex(k.sun),
		sunIntensity = k.sunIntensity,
		sky = Color3.fromHex(k.sky),
		ground = Color3.fromHex(k.ground),
		hemi = k.hemi,
		env = k.env,
		exposure = k.exposure,
		contrast = k.contrast,
		saturation = k.saturation,
		vibrance = k.vibrance,
		tint = Color3.fromHex(k.tint),
		bloom = k.bloom,
		threshold = k.threshold,
		spec = k.spec,
	}
end

-- look.ts DAY, DUSK and NIGHT (the town's keys). `tint` multiplies the whole picture: the web warms
-- only its bright tones, but here a warm tint turned white snow and white paint cream by day and
-- muddied the blue moonlight by night, so it's all but neutral by day and a touch cool by night.
local DAY = key({ sun = "#ffd9a2", sunIntensity = 1.8, sky = "#cfd2ea", ground = "#b09868", hemi = 0.74, env = 0.4, exposure = 0.94, contrast = 1.01, saturation = 0.96, vibrance = 0.12, tint = "#fffcf7", bloom = 0.32, threshold = 0.95, spec = 0.8 })
-- DUSK is a notch softer than the web's for Roblox (sun #ff9a50 at 1.85, bloom 0.85): its strong
-- orange sun and glow washed the whole view gold and turned light ground near white.
local DUSK = key({ sun = "#ffb478", sunIntensity = 1.5, sky = "#b890c8", ground = "#74563e", hemi = 0.52, env = 0.3, exposure = 0.93, contrast = 1.07, saturation = 1.0, vibrance = 0.12, tint = "#fff5e7", bloom = 0.5, threshold = 0.85, spec = 0.7 })
-- NIGHT is lifted for Roblox: at the web's own numbers (moon 0.38, saturation 0.6) Roblox's light
-- left the town near black for the nine minutes of every twenty that are night, and a winter
-- blizzard on top blacked it out. The moon here is brighter and the colour stays, so you can see
-- the town; but not so bright that snowy roofs read almost like day (Kegan, 2026-12-14): lit
-- windows, lamps and neon are what stand out. Only they glow (the threshold is over plain white).
local NIGHT = key({ sun = "#a4a8f0", sunIntensity = 0.65, sky = "#5f66b4", ground = "#2a2a48", hemi = 0.55, env = 0.25, exposure = 1, contrast = 1.05, saturation = 0.8, vibrance = 0.05, tint = "#f4f6ff", bloom = 0.58, threshold = 0.9, spec = 0.35 })
-- The prize cards' films (client/CardFilm) keep the light they were lit under: each sets its own moon,
-- glow and sun over these.
local function but(k: Key, with: { [string]: any }): Key
	local c = table.clone(k) :: any
	for name, v in with do
		c[name] = v
	end
	return c
end
local FILM_DAY = but(DAY, { tint = Color3.fromHex("#fff6e9") })
local FILM_NIGHT = key({ sun = "#a4a8f0", sunIntensity = 0.95, sky = "#7478c8", ground = "#3a3450", hemi = 0.62, env = 0.25, exposure = 1.1, contrast = 1.05, saturation = 0.8, vibrance = 0.05, tint = "#ffefda", bloom = 0.9, threshold = 0.75, spec = 0.35 })
DayNight.film = false

-- look.ts SEASON_NUDGE: the season's sun colour and how strongly it shows by day.
local NUDGE = {
	spring = { sun = Color3.fromHex("#fff0e4"), amount = 0.25, saturation = 0.02 },
	summer = { sun = Color3.fromHex("#ffeccc"), amount = 0.2, saturation = 0.04 },
	fall = { sun = Color3.fromHex("#ffcf90"), amount = 0.4, saturation = 0.05 },
	winter = { sun = Color3.fromHex("#f2eeff"), amount = 0.35, saturation = -0.06 },
}

local function lerp(a: Key, b: Key, t: number): Key
	local function n(x: number, y: number): number
		return x + (y - x) * t
	end
	return {
		sun = a.sun:Lerp(b.sun, t),
		sunIntensity = n(a.sunIntensity, b.sunIntensity),
		sky = a.sky:Lerp(b.sky, t),
		ground = a.ground:Lerp(b.ground, t),
		hemi = n(a.hemi, b.hemi),
		env = n(a.env, b.env),
		exposure = n(a.exposure, b.exposure),
		contrast = n(a.contrast, b.contrast),
		saturation = n(a.saturation, b.saturation),
		vibrance = n(a.vibrance, b.vibrance),
		tint = a.tint:Lerp(b.tint, t),
		bloom = n(a.bloom, b.bloom),
		threshold = n(a.threshold, b.threshold),
		spec = n(a.spec, b.spec),
	}
end

local function effect<T>(class: string, name: string): T
	local e = Lighting:FindFirstChild(name)
	if not e then
		e = Instance.new(class)
		e.Name = name;
		(e :: Instance).Parent = Lighting
	end
	return e :: any
end

-- ---------- The air (Rayleigh-style sky colour) ----------
-- Real air scatters blue light most (Rayleigh scattering): far hills and the city's skyline fade
-- towards a soft blue by day, and when the sun is low its light crosses so much air that only the
-- warm colours are left: orange round the sun, a dusky violet away from it. Roblox's Atmosphere
-- does the sums for us if it's given the right colours: Color is the air's own colour (and the
-- glow round the sun with Glare), Decay the colour far things fade to away from the sun.
-- Night keeps the air as it was (the baked sky's own colour, Haze 0.5, no glare): clear, and
-- never the grey-white wash a hazy night gave.
DayNight.AIR = {
	-- By day: a clean sky blue in the distance, the near air only a touch paler than the sky's
	-- horizon colour (so close things keep their colour).
	-- (Studio check 2026-12-25: at 0.2/0.45 the sky between Velora's towers still read beige.)
	day = { color = Color3.fromHex("#d6e4f6"), colorMix = 0.3, decay = Color3.fromHex("#7a9fd0"), decayMix = 0.6, haze = 0.8, glare = 0.12, offset = 0.2 },
	-- Golden hour: orange round the sun, dusky violet-blue on the far side, more haze low down.
	dusk = { color = Color3.fromHex("#ffb27c"), colorMix = 0.55, decay = Color3.fromHex("#6e5f9e"), decayMix = 0.45, haze = 1.1, glare = 0.5, offset = 0.25 },
	-- Sundown Badlands: dust in the air, a warm sandy haze and a bigger glow round the sun.
	-- (Studio check: haze +0.6 and density x1.35 washed the canyon out.)
	desert = { color = Color3.fromHex("#f0cf9e"), colorMix = 0.35, decay = Color3.fromHex("#cfa77c"), decayMix = 0.4, haze = 0.3, glare = 0.2, density = 1.12 },
	-- Snowcrest Peaks by day: deep mountain blue low in the sky, so the white hills stand out against it.
	-- (Studio 2026-12-28: hills 241 of 255 on a sky of 239, one white sheet.)
	snow = { color = Color3.fromHex("#8fb4e6"), colorMix = 0.75, decay = Color3.fromHex("#6f97cc"), decayMix = 0.8, haze = 0 },
	-- Velora: a city's air carries a little more haze than the countryside's.
	city = { density = 1.2 },
	-- Mango Key by night: a band of deep blue air low over the sea. The baked night sky is black at
	-- the horizon, and past the bright water that looked like a hole (Kegan, 2026-12-28).
	island = { color = Color3.fromRGB(150, 190, 255), decay = Color3.fromRGB(150, 190, 255), mix = 1, haze = 0.5, density = 3.1 },
	density = 0.08,
}

-- How much the camera is in the desert or the city, eased over a couple of seconds so the air
-- never switches at a line.
local placeW = { desert = 0, city = 0, island = 0, snow = 0, at = 0 }
local CITY_PAD = 400
type Place = { desert: number, city: number, island: number?, snow: number? }
local function place(cam: Camera?): Place
	local now = os.clock()
	local dt = math.clamp(now - placeW.at, 0, 0.5)
	placeW.at = now
	local inCity = false
	if cam then
		local p = cam.Focus.Position
		local u, v = Metro.toCity(p.X, p.Z)
		inCity = u > Metro.U0 - CITY_PAD and u < Metro.U1 + CITY_PAD and v > Metro.V0 - CITY_PAD and v < Metro.V1 + CITY_PAD
	end
	local k = 1 - math.exp(-dt / 1.2)
	placeW.desert += ((if DayNight.desert then 1 else 0) - placeW.desert) * k
	placeW.snow += ((if DayNight.snowcrest then 1 else 0) - placeW.snow) * k
	placeW.city += ((if inCity then 1 else 0) - placeW.city) * k
	placeW.island += ((if game:GetService("Players").LocalPlayer:GetAttribute("OnIsland") then 1 else 0) - placeW.island) * k
	return placeW
end

-- The Raceway and the Scrapyard Bowl are under floodlights: at night the ground there is lighter than
-- the open country's, or their dark tarmac reads black (Studio 2026-12-28: about 12 of 255). The
-- grade's contrast, which pushes dark things darker, steps back there too.
-- (Studio 2026-12-29: at 1.6 and 1.7 the snowy hills behind the Derby went white. Now no brighter than nights were before.)
DayNight.FLOOD = { sun = 1.2, sky = 1.35, contrast = 0.5 }
local flood, floodAt = 0, 0
local RX, RZ = Raceway.toWorld((Raceway.INSIDE.x0 + Raceway.INSIDE.x1) / 2, (Raceway.INSIDE.z0 + Raceway.INSIDE.z1) / 2)
local RACEWAY_R = math.max(Raceway.INSIDE.x1 - Raceway.INSIDE.x0, Raceway.INSIDE.z1 - Raceway.INSIDE.z0) / 2 + 40
local function floodlit(cam: Camera?): number
	local now = os.clock()
	local dt = math.clamp(now - floodAt, 0, 0.5)
	floodAt = now
	local inside = false
	if cam then
		local p = cam.Focus.Position
		local c = Derby.CELL
		inside = (math.abs(p.X - RX) < RACEWAY_R and math.abs(p.Z - RZ) < RACEWAY_R and (Vector2.new(p.X - RX, p.Z - RZ)).Magnitude < RACEWAY_R) or (p.X > c.x0 and p.X < c.x1 and p.Z > c.z0 and p.Z < c.z1)
	end
	flood += ((if inside then 1 else 0) - flood) * (1 - math.exp(-dt / 1.2))
	return flood
end

-- Out on Mango Key the sun stays at least this high (degrees). Roblox stops drawing the sun's glare on
-- parts some 600 studs off, and with the sun lower than this its glare on the open sea ran into that
-- line: a pale block with a hard, straight edge. (Studio 2026-12-29: still faint at 45 and 50, gone at 60.)
DayNight.ISLAND_SUN = 60

export type Air = { density: number, offset: number, color: Color3, decay: Color3, glare: number, haze: number }

-- The air at `phase` of the day: `sky` and `ground` are the baked sky's horizon colour (the far
-- land's colour at night), `at` how far into the desert and the city the camera is.
function DayNight.air(phase: number, sky: Color3, ground: Color3, at: Place?): Air
	local A = DayNight.AIR
	local night, dusk = clock.nightAmount(phase), clock.duskAmount(phase)
	local lit = 1 - night
	local D, K = A.day, A.dusk
	-- Night (as before), then day by how far out of the night, then golden hour on top.
	local color = sky:Lerp(sky:Lerp(D.color, D.colorMix), lit)
	local decay = ground:Lerp(sky:Lerp(D.decay, D.decayMix), lit)
	local hz = 0.5 + (D.haze - 0.5) * lit
	local glare = D.glare * lit
	local offset = D.offset * lit
	color = color:Lerp(sky:Lerp(K.color, K.colorMix), dusk)
	decay = decay:Lerp(sky:Lerp(K.decay, K.decayMix), dusk)
	hz += (K.haze - hz) * dusk
	glare += (K.glare - glare) * dusk
	offset += (K.offset - offset) * dusk
	local density = A.density
	if at then
		-- Places weigh in by day; by night only a little, so the night stays clear.
		local dw = at.desert * (1 - 0.7 * night)
		local E = A.desert
		color = color:Lerp(E.color, E.colorMix * dw)
		decay = decay:Lerp(E.decay, E.decayMix * dw)
		hz += E.haze * dw
		glare += E.glare * dw
		density *= 1 + (E.density - 1) * dw
		density *= 1 + (A.city.density - 1) * at.city * lit
		local sw = (at.snow or 0) * lit * (1 - dusk)
		local S = A.snow
		color = color:Lerp(S.color, S.colorMix * sw)
		decay = decay:Lerp(S.decay, S.decayMix * sw)
		hz += S.haze * sw
		local iw = (at.island or 0) * night
		local I = A.island
		color = color:Lerp(I.color, I.mix * iw)
		decay = decay:Lerp(I.decay, I.mix * iw)
		hz += I.haze * iw
		density *= 1 + (I.density - 1) * iw
	end
	return { density = density, offset = offset, color = color, decay = decay, glare = glare, haze = hz }
end

-- ---------- Sun rays ----------
-- Soft shafts round the low sun, at sunrise and sunset only: gone before the moon takes the sun's
-- place in the sky (client/SkyExtras), in races, indoors, and on phones and Saver graphics.
-- client/TownWeather fades them under cloud.
DayNight.RAYS = { intensity = 0.06, spread = 0.5 }
local plain, plainAt = false, -math.huge
local function rays(night: number, dusk: number)
	local t = os.clock()
	if t - plainAt > 1 then
		plain, plainAt = Detail.low(), t
	end
	local on = if plain or DayNight.indoor or DayNight.raceFog or DayNight.film then 0 else dusk * math.clamp((0.45 - night) / 0.2, 0, 1)
	local sun = effect("SunRaysEffect", "Rays") :: SunRaysEffect
	sun.Enabled = on > 0.02
	sun.Intensity = DayNight.RAYS.intensity * on
	sun.Spread = DayNight.RAYS.spread
end

-- ---------- Sun through cloth ----------
-- Awnings, flags and sails glow in their own colour while the sun's on them (shared/SunCloth): one
-- material's strength for all of them, written only when it's moved enough to see.
DayNight.cover = 0 -- how much cloud there is, 0..1 (client/TownWeather)
local clothWas = -1
local function cloth(night: number, dusk: number)
	local race = DayNight.raceFog
	local strength, r, g, b = SunCloth.glow(night, dusk, DayNight.cover)
	if DayNight.indoor or DayNight.film or (race and race.room) then
		strength = 0
	end
	strength = math.round(strength * 100) / 100
	if strength ~= clothWas then
		local variant: any = MaterialService:FindFirstChild(SunCloth.VARIANT)
		if variant then
			clothWas = strength
			variant.EmissiveTint = Color3.new(r, g, b)
			variant.EmissiveStrength = strength
		end
	end
end

-- ---------- A place's own grade ----------
-- The desert's warmth, the snow resort's crisp cold and so on lie on the town's one colour grade,
-- easing in and out as the player comes and goes. (Each had a full-screen effect of its own,
-- which stayed on for good after the first visit.)
export type PlaceGrade = { tint: Color3, saturation: number, brightness: number?, exposure: number? }
local PLACE_EASE = 2.5 -- seconds
local places: { [string]: { look: PlaceGrade, on: boolean, at: number } } = {}
local placesAt = os.clock()

function DayNight.setPlace(name: string, look: PlaceGrade?)
	local p = places[name]
	if look then
		places[name] = { look = look, on = true, at = if p then p.at else 0 }
	elseif p then
		p.on = false
	end
end

local function placeGrade()
	local t = os.clock()
	local step = math.clamp(t - placesAt, 0, 0.5) / PLACE_EASE
	placesAt = t
	local grade = effect("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	local bright, lift = 0, 0
	for name, p in places do
		p.at = math.clamp(p.at + (if p.on then step else -step), 0, 1)
		if p.at <= 0 and not p.on then
			places[name] = nil
			continue
		end
		local k = 0.5 - 0.5 * math.cos(math.pi * p.at)
		local a, b = grade.TintColor, Color3.new(1, 1, 1):Lerp(p.look.tint, k)
		grade.TintColor = Color3.new(a.R * b.R, a.G * b.G, a.B * b.B)
		grade.Saturation += p.look.saturation * k
		bright += (p.look.brightness or 0) * k
		lift += (p.look.exposure or 0) * k
	end
	grade.Brightness = bright
	-- (By day only: it's for ground that's too bright in the sun. Set each frame before this, so it adds up once.)
	if lift ~= 0 then
		Lighting.ExposureCompensation += lift * (1 - clock.nightAmount(clock.dayPhase(ClockShift.now())))
	end
end

local function light(now: number)
	local phase = clock.dayPhase(now)
	local night, dusk = clock.nightAmount(phase), clock.duskAmount(phase)
	local look = if DayNight.film then lerp(lerp(FILM_DAY, FILM_NIGHT, night), DUSK, dusk) else lerp(lerp(DAY, NIGHT, night), DUSK, dusk)
	local nudge = if DayNight.tropic or DayNight.desert then NUDGE.summer elseif DayNight.snowcrest then NUDGE.winter or NUDGE.summer else (NUDGE[Catalog.SEASON] or NUDGE.summer)
	local sun = look.sun:Lerp(nudge.sun, nudge.amount * (1 - night) * (1 - dusk))

	-- The light never sets: the web game lights the town from 22 to 65 degrees up by day and from
	-- the moon's fixed spot by night (look.ts lightDir), and Roblox's own night would leave the town
	-- black. So the Roblox sun stands where the web's light is, and the keys above give it the
	-- moon's colour and strength at night. ClockTime turns it from east to west and the latitude
	-- leans it north or south (shared/SunPath): with the latitude left at 0 the evening sun, which
	-- goes down to the south, stood about 65 degrees up. ClockTime is therefore NOT the town's time
	-- (it runs from about 8 to 13): ask clock.townHour or clock.nightAmount for that.
	local sx, sy, sz = SunPath.towards(phase, night)
	if not DayNight.film then
		sx, sy, sz = SunPath.raised(sx, sy, sz, DayNight.ISLAND_SUN, placeW.island)
	end
	Lighting.ClockTime, Lighting.GeographicLatitude = SunPath.settings(sx, sy, sz)
	local fl = if DayNight.film then 0 else floodlit(workspace.CurrentCamera) * night
	Lighting.Brightness = look.sunIntensity * 1.4 * (1 + (DayNight.FLOOD.sun - 1) * fl)
	Lighting.ColorShift_Top = sun
	if DayNight.ash > 0 and not DayNight.film then
		Lighting.Brightness *= 1 - 0.38 * DayNight.ash * (1 - night)
	end
	Lighting.OutdoorAmbient = look.sky:Lerp(look.ground, 0.35):Lerp(Color3.new(0, 0, 0), 1 - math.clamp(look.hemi + 0.35, 0, 1))
	if fl > 0 then
		local c, k = Lighting.OutdoorAmbient, 1 + (DayNight.FLOOD.sky - 1) * fl
		Lighting.OutdoorAmbient = Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
	end
	Lighting.Ambient = Lighting.OutdoorAmbient:Lerp(Color3.new(0, 0, 0), 0.5 - 0.15 * night)
	Lighting.EnvironmentDiffuseScale = look.env
	-- Sky reflections (image based lighting): Roblox lights shiny surfaces from the skybox, so car
	-- paint, chrome and glass pick up the blue sky by day and the sunset's colours at dusk. Stronger
	-- than the diffuse light from the sky (which stays at env: more of it washed the town out).
	Lighting.EnvironmentSpecularScale = look.spec
	Lighting.ExposureCompensation = math.log(look.exposure, 2)

	local grade = effect("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	grade.Contrast = (look.contrast - 1) * 1.5 * (1 - DayNight.FLOOD.contrast * fl)
	grade.Saturation = look.saturation - 1 + look.vibrance * 0.5 + nudge.saturation
	grade.TintColor = look.tint

	local bloom = effect("BloomEffect", "Glow") :: BloomEffect
	bloom.Intensity = look.bloom * 0.6
	bloom.Threshold = look.threshold + 0.25
	bloom.Size = 24
	rays(night, dusk)
	cloth(night, dusk)

	-- Indoors (the Crate Depot, closed in high over the town): its own dim light and dark haze, the
	-- town's air stepping out as for a race.
	local inside = DayNight.indoor
	if inside then
		if airKept == nil then
			airKept = Lighting:FindFirstChild("Air") :: Atmosphere?
			if airKept then
				airKept.Parent = nil
			end
		end
		Lighting.Ambient = inside.ambient
		Lighting.OutdoorAmbient = inside.ambient
		Lighting.Brightness = inside.brightness
		Lighting.ExposureCompensation = inside.exposure
		Lighting.EnvironmentDiffuseScale = inside.diffuse or 0.3
		Lighting.EnvironmentSpecularScale = inside.specular or 0.6
		bloom.Intensity = inside.bloom
		bloom.Threshold = inside.threshold
		grade.Saturation = inside.saturation
		grade.Contrast = inside.contrast
		grade.TintColor = Color3.new(1, 1, 1)
		Lighting.FogColor = inside.fog
		Lighting.FogStart = inside.fogStart
		Lighting.FogEnd = inside.fogEnd
		return
	end

	-- The web game's sky for this time of day, and the colour the far land fades into.
	local haze = Horizon.sky(phase)

	-- A race brings its venue's haze (RaceScene's linear fog). Roblox ignores Lighting's fog while an
	-- Atmosphere is in Lighting, so the town's air steps out for the race.
	local race = DayNight.raceFog
	local owner = race and race.owner
	if owner then
		local ok, inGame = pcall(owner.IsDescendantOf, owner, game)
		if not (ok and inGame) then
			DayNight.raceFog = nil
			race = nil
		end
	end
	if race then
		if airKept == nil then
			airKept = Lighting:FindFirstChild("Air") :: Atmosphere?
			if airKept then
				airKept.Parent = nil
			end
		end
		Lighting.FogColor = if race.room then race.color else race.color:Lerp(Color3.fromHex("#1d2740"), night)
		Lighting.FogStart = race.near
		Lighting.FogEnd = race.far
		local room = race.room
		if room then
			Lighting.Brightness = 0
			Lighting.Ambient = room.ambient
			Lighting.OutdoorAmbient = room.ambient
			Lighting.EnvironmentDiffuseScale = 0
			Lighting.EnvironmentSpecularScale = 0.3
			Lighting.ExposureCompensation = 0
			-- WheelScene's grade: a little more colour, and glow only on the neon (sign, bulbs).
			-- (2026-12-12: bloom 0.9 from 0.85 brightness haloed the whole lit wheel face white.)
			bloom.Intensity = 0.4
			bloom.Threshold = 1.15
			grade.Saturation = 0.15
			grade.Contrast = 0.08
		end
		return
	elseif airKept then
		airKept.Parent = Lighting
		airKept = nil
	end
	Lighting.FogEnd = 100000
	local air = effect("Atmosphere", "Air") :: Atmosphere
	-- Light: the town camera stands several hundred studs back (TownCamera), and thick air would
	-- wash the whole town out.
	-- Thinner the further back the camera stands: the air's haze builds with distance, and from the
	-- shared world's zoomed-out views (Popups/Claim stands back several thousand studs) the whole
	-- map drowned in it. Scaling by the camera's height keeps the haze over any view about the
	-- same as over a town.
	local cam = workspace.CurrentCamera
	local height = if cam then cam.CFrame.Position.Y else 0
	local air0 = DayNight.air(phase, haze or look.sky, haze or look.ground, place(cam))
	air.Density = air0.density * math.clamp(450 / math.max(height, 1), 0.08, 1)
	air.Offset = air0.offset
	air.Color = air0.color
	air.Decay = air0.decay
	air.Glare = air0.glare
	air.Haze = air0.haze + (if DayNight.film then 0.4 * dusk else 0)
	local mist = DayNight.mist
	if mist > 0 then
		-- (Barely: the fog lies on the ground in banks, client/GroundFog, and the air over it stays clear,
		-- or it's one flat film that greys the whole view. Studio 2026-12-29.)
		local m = mist * (1 - 0.5 * night)
		air.Density *= 1 + 0.3 * m
		air.Haze += 0.3 * m
	end
	local ash = DayNight.ash
	if ash > 0 then
		-- (Thin enough to see the mountain by from the far shore: by day the island's air is 0.08, by night 0.25.)
		-- (As bright by night as by day: the air's colour is dimmed with the light, and a dark one left the
		-- sky black and the mountain lost in it. Studio, 2027-01-02. Mango Key's own night air is as pale.)
		local smoke = Color3.fromHex("#b06a42"):Lerp(Color3.fromHex("#b8694a"), night)
		air.Density = math.max(air.Density, air.Density + (0.2 + 0.08 * night - air.Density) * ash)
		air.Color = air.Color:Lerp(smoke, 0.85 * ash)
		air.Decay = air.Decay:Lerp(smoke:Lerp(Color3.fromHex("#3a2420"), 0.45 - 0.3 * night), 0.85 * ash)
		air.Haze += (2.3 - air.Haze) * ash
		air.Glare += (0.3 * (1 - night) - air.Glare) * ash
	end
	local storm = DayNight.storm
	if storm > 0 then
		-- (Sand everywhere: the sky and everything a stone's throw off go the same dusty tan.)
		local dust = Color3.fromHex("#d9a765"):Lerp(Color3.fromHex("#4a3526"), night)
		air.Density += (0.82 - air.Density) * storm
		air.Offset *= 1 - storm
		air.Color = air.Color:Lerp(dust, storm)
		air.Decay = air.Decay:Lerp(dust:Lerp(Color3.fromHex("#8a5a2e"), 0.35), storm)
		air.Glare *= 1 - storm
		air.Haze += (9 - air.Haze) * storm
	end
end

local function apply(now: number)
	light(now)
	placeGrade()
end

function DayNight.start()
	-- Every frame, just after the camera moves (and before TownWeather nudges what it sets), so the
	-- light glides rather than stepping.
	RunService:BindToRenderStep("DayNight", Enum.RenderPriority.Camera.Value + 1, function()
		apply(ClockShift.now())
	end)
end

DayNight.apply = apply

-- The sky for now, seen to while an indoor scene is up (its light leaves the sky as it was when it
-- began): called on the way back out, or the last sky from before shows till the new one's loaded.
function DayNight.airing()
	Horizon.sky(clock.dayPhase(ClockShift.now()))
end

-- Starts or ends a race's fog, at once rather than at the next tick.
function DayNight.setRaceFog(fog: Fog?)
	DayNight.raceFog = fog
	apply(ClockShift.now())
end

-- Ends `fog` only if it is still the one up: a scene closing late (the Daily Spin, Rusty's lot, an
-- arcade game or an older race screen) must not take down the race that has started since, or
-- that race is drawn in the town's air (a blown-out white sky over a dark street).
function DayNight.endRaceFog(fog: Fog)
	if DayNight.raceFog == fog then
		DayNight.setRaceFog(nil)
	end
end

export type Indoor = { ambient: Color3, brightness: number, exposure: number, bloom: number, threshold: number, saturation: number, contrast: number, fog: Color3, fogStart: number, fogEnd: number, diffuse: number?, specular: number? }

-- Starts or ends an indoor scene's light (CrateScene), at once.
function DayNight.setIndoor(look: Indoor?)
	DayNight.indoor = look
	apply(ClockShift.now())
end

return DayNight
