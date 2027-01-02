--!strict
-- Dynamic reflections, the closest Roblox gets to them (Roblox's shiny surfaces only mirror the
-- skybox: nearby buildings and cars are never reflected, and no screen-space or ray-traced
-- reflections are open to games as of 2026-12):
--   - street light gliding over car paint: at night a few real PointLights hang at the lamps nearest
--     the camera, so a car driving past a lamp catches its highlight and a pool of light on the road;
--   - headlights: your own car lights the road ahead at night;
--   - neon and lamp streaks on wet roads at night: under each lit lamp or neon light near the
--     camera, a soft streak of its colour lies on the wet ground, running from the point under it
--     towards your eye, as real reflections on wet asphalt do.
-- Phones get fewer of each (client/Detail); a race or a closed room (DayNight.raceFog / indoor)
-- switches it all off. Mirrored cars on the garage's polished turntable: client/Cars.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local StreetLight = require(Shared:WaitForChild("StreetLight"))
local DayNight = require(script.Parent.DayNight)
local ClockShift = require(script.Parent.ClockShift)
local TownWeather = require(script.Parent.TownWeather) :: any
local Detail = require(script.Parent.Detail) :: any

local Reflections = {}

-- How many of each, near the camera (laptop / phone / low settings).
Reflections.BUDGET = {
	high = { lights = 10, streaks = 12, heads = 1 },
	phone = { lights = 3, streaks = 5, heads = 1 },
	low = { lights = 0, streaks = 4, heads = 1 },
}
-- Each effect can be switched off on its own.
Reflections.ON = { lamps = true, heads = true, streaks = true }
Reflections.REACH = 160 -- lamps further than this from the camera get none
-- (Hung at the lamp head 25+ studs up, range 30 barely reached the road: no highlight on cars.
-- It hangs LIFT studs over the ground under the lamp instead.)
-- (Studio 2026-12-26: 2.4 washed pale paving out to white.)
-- (Of lamps closer together than CROWD studs only one lights the ground.)
Reflections.LAMP = { range = 32, brightness = 1.8, lift = 12, crowd = 24 }
-- A street lamp in a city or its suburbs: no brighter on the ground right under it than the others (the
-- strength Studio passed), but hung higher and reaching the next lamp 84 studs on, so the road between
-- two stays lit, about a sixth as bright as under one, as on a real street (shared/StreetLight.ground). At 32
-- each was a small spot with a black gap after it.
-- (Studio 2027-01-02: at the others' strength the dark road hardly showed it, so a third stronger.)
Reflections.STREET = { range = 74, lift = 15, bright = 1.3 }
-- (One light, not two in the same spot: its shadows cost once. Phones and Saver graphics go without them.)
-- (Studio: 1.1 a lamp at 60 degrees barely lit the road.)
Reflections.HEAD = { range = 70, angle = 60, brightness = 3, color = Color3.fromHex("#fff1d6"), shadows = true }
-- The streaks: how strongly they show on a soaked road at full night, and how long they run for a
-- lamp so high (studs of streak per stud of height, capped).
-- (Studio 2026-12-26: at 0.55 and Brightness 1.4 they were all but invisible.)
Reflections.STREAK = { strength = 0.7, perHeight = 1.8, min = 10, max = 110, brightness = 1.6, near = 40 }

-- ---------- The lamps ----------
-- Lit lamps anywhere in the world: small Neon parts named like a lamp, in a bright colour.
local NAMES = { "lamp", "glow", "bulb", "light", "lantern" }
local CELL = 64
-- (Keyed by a number: Vector2 table keys compare by identity, so a lookup never matched.)
local cells: { [number]: { BasePart } } = {}
local known: { [BasePart]: number } = {}

-- (Lights on vehicles: a row of parked cars took every lamp's place and left the lamp posts dark, and
-- a boat's small green side lamp turned its hull and the pier beside it green.)
local CAR_NAMES = { "^headl", "^taill", "^lightbar", "^underglow", "^portlight", "^starboardlight" }

local function isLamp(d: Instance): boolean
	if not d:IsA("BasePart") then
		return false
	end
	-- (A street lamp's glass is plain by day and only turns Neon at dusk, client/WindowLights: known by
	-- its night colour, or one that loaded by day would never light the ground.)
	local nightHex = d:GetAttribute("Night")
	if d.Material ~= Enum.Material.Neon and typeof(nightHex) ~= "string" then
		return false
	end
	-- (A town building's own lanterns and strings of bulbs: dozens of them, they'd take the street lamps' places.)
	if d:GetAttribute("Bulb") then
		return false
	end
	local s = d.Size
	if math.max(s.X, s.Y, s.Z) > 14 or d.Transparency > 0.6 then
		return false
	end
	local _, _, v = (if typeof(nightHex) == "string" then Color3.fromHex(nightHex) else d.Color):ToHSV()
	if v < 0.6 then
		return false
	end
	local n = string.lower(d.Name)
	-- (The city's street lamps are a mesh model: its glass has a made-up name, the model is "prop:lamp".)
	local owner = d.Parent
	if owner and owner.Name == "prop:lamp" then
		n = "lamp"
	end
	for _, k in CAR_NAMES do
		if string.find(n, k) then
			return false
		end
	end
	-- (Not the ceiling lights of the rooms seen through windows: client/WindowRooms and Facades.)
	if string.find(n, "roomlamp", 1, true) or d:FindFirstAncestor("WindowRooms") then
		return false
	end
	for _, k in NAMES do
		if string.find(n, k, 1, true) then
			-- (Not on anyone's avatar or car: their lamps ride along with them.)
			local m = d:FindFirstAncestorWhichIsA("Model")
			while m do
				if m:FindFirstChildOfClass("Humanoid") then
					return false
				end
				m = m:FindFirstAncestorWhichIsA("Model")
			end
			return true
		end
	end
	return false
end

-- A street lamp of the cities (the lamp post model or an old town lantern), not a lamp by a door.
local street: { [BasePart]: boolean } = {}
local function isStreet(p: BasePart): boolean
	local s = street[p]
	if s == nil then
		local owner = p.Parent
		s = p.Name == "LanternGlass" or (owner ~= nil and owner.Name == "prop:lamp")
		street[p] = s
	end
	return s
end

local function key(cx: number, cz: number): number
	return (cx + 4096) * 8192 + (cz + 4096)
end
local function cellOf(p: Vector3): number
	return key(math.floor(p.X / CELL), math.floor(p.Z / CELL))
end

-- (When each lamp was added, for picking the same piece of a lamp every time.)
local order: { [BasePart]: number } = {}
local added = 0
local function off(p: BasePart, at: Vector3): number
	return StreetLight.far((p.Position - at).Magnitude, Reflections.REACH, isStreet(p))
end
local function nearest(list: { BasePart }, at: Vector3)
	table.sort(list, function(a, b)
		return off(a, at) < off(b, at)
	end)
end

local function add(p: BasePart)
	if known[p] then
		return
	end
	added += 1
	order[p] = added
	local c = cellOf(p.Position)
	known[p] = c
	local list = cells[c]
	if not list then
		list = {}
		cells[c] = list
	end
	table.insert(list, p)
end

local function remove(p: BasePart)
	local c = known[p]
	if not c then
		return
	end
	known[p] = nil
	order[p] = nil
	local list = cells[c]
	if list then
		local i = table.find(list, p)
		if i then
			table.remove(list, i)
		end
	end
end

-- Whether a lamp hangs inside a building: a roof over it and walls nearly all round. These lights
-- cast no shadows, so one hung in a living room shone out through the walls and turned the whole
-- farmhouse white (Studio 2026-12-26). A roof alone is not indoors (a petrol station, a bridge),
-- nor is a road tunnel, open at both ends. Indoors is kept; outdoors is asked again every few
-- seconds, as walls can stream in after their lamp.
Reflections.INDOOR = { up = 40, reach = 40, rays = 16, walls = 11, again = 3 }
local indoors: { [BasePart]: boolean } = {}
local askedAt: { [BasePart]: number } = {}
local indoorParams = RaycastParams.new()
indoorParams.FilterType = Enum.RaycastFilterType.Exclude
indoorParams.IgnoreWater = true
function Reflections.indoor(p: BasePart): boolean
	if indoors[p] then
		return true
	end
	local I = Reflections.INDOOR
	local t = os.clock()
	if askedAt[p] and t - askedAt[p] < I.again then
		return false
	end
	askedAt[p] = t
	local skip: { Instance } = { p }
	local ch = Players.LocalPlayer.Character
	if ch then
		table.insert(skip, ch)
	end
	indoorParams.FilterDescendantsInstances = skip
	local at = p.Position
	if not workspace:Raycast(at, Vector3.new(0, I.up, 0), indoorParams) then
		return false
	end
	local walls = 0
	for k = 0, I.rays - 1 do
		local a = k * 2 * math.pi / I.rays
		if workspace:Raycast(at, Vector3.new(math.cos(a), 0, math.sin(a)) * I.reach, indoorParams) then
			walls += 1
		end
	end
	if walls >= I.walls then
		indoors[p] = true
		return true
	end
	return false
end

-- The lamps within `reach` of `at`, nearest first and at most `most`, none of them indoors. A lamp built of several
-- glowing pieces, or a string of bulbs, counts once: one piece speaks for each 12-stud patch, always
-- the same one (the first added), so its light doesn't hop between pieces as you pass.
local PATCH = 12
-- Whether a lamp already carries a light of its own that is on (a pier lantern, a torch): a second one
-- under it washed the ground out.
local function ownLight(p: BasePart): boolean
	local l = p:FindFirstChildWhichIsA("Light")
	return l ~= nil and l.Enabled and l.Brightness > 0.05
end

-- The lamps picked to light the ground: one for each spot Reflections.LAMP.crowd studs across, so a
-- grid of floodlights isn't many times as bright as one lamp, and doesn't use up all the lights. None
-- with its own light. One already picked is kept while it's near, and a new one eases in (level).
local FLAT = Vector3.new(1, 0, 1)
local picked: { [BasePart]: boolean } = {}
local level: { [BasePart]: number } = {}

local function near(at: Vector3, reach: number, most: number): { BasePart }
	local out = {}
	local patches: { [string]: number } = {}
	local own: { [number]: boolean } = {}
	local cx, cz = math.floor(at.X / CELL), math.floor(at.Z / CELL)
	local r = math.ceil(reach / CELL)
	for dx = -r, r do
		for dz = -r, r do
			local list = cells[key(cx + dx, cz + dz)]
			if list then
				for _, p in list do
					-- (A lamp that has moved off its cell, like the police helicopter's searchlight,
					-- is left out: its ground height is stale and it carries its own light.)
					local pos = p.Position
					if p.Parent and p.Material == Enum.Material.Neon and not indoors[p] and known[p] == cellOf(pos) and (pos - at).Magnitude < reach then
						local k = string.format("%d,%d,%d", pos.X // PATCH, pos.Y // PATCH, pos.Z // PATCH)
						local had = patches[k]
						if had == nil then
							table.insert(out, p)
							patches[k] = #out
						elseif order[p] < order[out[had]] then
							out[had] = p
						end
						if ownLight(p) then
							own[patches[k]] = true
						end
					end
				end
			end
		end
	end
	local lit: { [BasePart]: boolean } = {}
	for i in own do
		lit[out[i]] = true
	end
	nearest(out, at)
	-- (Asked nearest first and only until there are enough, so a city's worth of lamps costs little.)
	local kept = {}
	for _, p in out do
		if #kept >= most then
			break
		end
		if not Reflections.indoor(p) then
			table.insert(kept, p)
		end
	end
	local before = picked
	picked = {}
	for _, again in { true, false } do
		for _, p in kept do
			if (before[p] == true) == again and not lit[p] then
				local free = true
				for q in picked do
					if ((q.Position - p.Position) * FLAT).Magnitude < Reflections.LAMP.crowd then
						free = false
						break
					end
				end
				if free then
					picked[p] = true
				end
			end
		end
	end
	return kept
end

-- How strongly the i-th of `list` (sorted by `nearest`) shows when only `count` can: full close by,
-- fading to nothing by the distance of the first one left out. So as you drive, a lamp has always
-- faded out by the time another takes its place, and none pops on or off.
local function share(list: { BasePart }, i: number, count: number, at: Vector3, reach: number): number
	local first = list[count + 1]
	local cut = if first then math.min(off(first, at), reach) else reach
	local k = math.clamp((cut - off(list[i], at)) / math.max(cut * 0.6, 1), 0, 1)
	return k * k * (3 - 2 * k)
end

-- ---------- What it draws with ----------
local folder: Folder? = nil
local function holder(): Folder
	local f = folder
	if not f or not f.Parent then
		local made = Instance.new("Folder")
		made.Name = "Reflections"
		made.Parent = workspace
		folder = made
		f = made
	end
	return f :: Folder
end

local function bare(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	return p
end

type Glint = { part: Part, light: PointLight }
local glints: { Glint } = {}
local function glint(i: number): Glint
	local g = glints[i]
	if not g then
		local part = bare("LampLight")
		local light = Instance.new("PointLight")
		light.Shadows = false
		light.Range = Reflections.LAMP.range
		light.Brightness = 0
		light.Parent = part
		part.Parent = holder()
		g = { part = part, light = light }
		glints[i] = g
	end
	return g
end

-- A streak is a Beam lying on the road, stretched over one soft glow picture, so both sides and both
-- ends fade out by themselves. It faces the camera: its length points at the eye, so turning to face
-- it leaves its width level, flat on the road.
-- (Tried and dropped after Studio checks, 2026-12-26: a SurfaceGui with a CanvasGroup. Studio drew
-- neither the group's gradient nor its GroupTransparency, so streaks had hard sides or stripes and
-- stayed on dry roads.)
type Streak = { part: Part, a0: Attachment, a1: Attachment, beam: Beam, alpha: number }
local streaks: { Streak } = {}
local function streak(i: number): Streak
	local s = streaks[i]
	if not s then
		local part = bare("WetStreak")
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent = part
		a1.Parent = part
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Segments = 1
		-- (Studio: forcefield_glow_main is all but invisible on a Beam, as client/MotionBlur found.)
		beam.Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds"
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = Reflections.STREAK.brightness
		beam.Transparency = NumberSequence.new(1)
		beam.Enabled = false
		beam.Parent = part
		part.Parent = holder()
		s = { part = part, a0 = a0, a1 = a1, beam = beam, alpha = 0 }
		streaks[i] = s
	end
	return s
end
local function showStreak(s: Streak, alpha: number)
	-- (In steps of a hundredth, so nothing is written on frames that change nothing you could see.)
	alpha = math.round(math.clamp(alpha, 0, 1) * 100) / 100
	if alpha ~= s.alpha then
		s.alpha = alpha
		s.beam.Transparency = NumberSequence.new(1 - alpha)
		s.beam.Enabled = alpha > 0
	end
end

type Heads = { part: Part, lights: { SpotLight } }
local heads: Heads? = nil

-- ---------- Each step ----------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- Where the ground is under a lamp (nil: none close under it). Kept per lamp, lamps rarely move.
local NONE = -1e9
local groundAt: { [BasePart]: number } = {}
-- A miss is only believed for a moment: the ground under a lamp can stream in after the lamp does.
local RETRY = 2
local readAt: { [BasePart]: number } = {}
local REREAD = 4
-- What a lamp gives for where it hangs: less close over the ground (a camp's low lantern), less over
-- pale concrete, and next to none on snow, which the moon alone nearly whitens (Studio 2026-12-26: a
-- light of 0.13 turned moonlit snow white, and one over a car park whitened the snow beside it). So
-- by snow the light hangs over the bare ground beside the lamp instead and only reaches to the snow.
Reflections.PALE = { from = 0.35, to = 0.8, least = 0.4, snow = 0.07, near = 13 }
-- Where the ground is read round a lamp: under it, and eight ways out at 6, 12, 18 and 24 studs.
local AROUND: { Vector3 } = { Vector3.zero }
for r = 6, 24, 6 do
	for k = 0, 7 do
		table.insert(AROUND, Vector3.new(math.cos(k * math.pi / 4) * r, 0, math.sin(k * math.pi / 4) * r))
	end
end
Reflections.AROUND = AROUND
export type Pool = { tone: number, range: number, off: Vector3 }
-- up: the light's height over the ground; pale and snow: the ground at each of AROUND (nil: none).
-- most: how far the light reaches on bare ground (Reflections.LAMP.range, or STREET's), no brighter under it.
function Reflections.pool(up: number, pale: { [number]: number }, snow: { [number]: boolean }, most: number?): Pool
	local L, P = Reflections.LAMP, Reflections.PALE
	local sum, n, near, bareSum, bareN = 0, 0, false, Vector3.zero, 0
	for i, o in AROUND do
		if o.Magnitude < P.near and pale[i] then
			if snow[i] then
				near = true
			else
				sum += pale[i]
				n += 1
				bareSum += o
				bareN += 1
			end
		end
	end
	local off = if near and bareN >= 3 then bareSum / bareN else Vector3.zero
	-- How far the snow is from there (the readings are 6 studs apart, so half of that nearer).
	local clear = math.huge
	for i, o in AROUND do
		if snow[i] then
			clear = math.min(clear, math.max((o - off).Magnitude - 3, 0))
		end
	end
	local high = math.clamp(up, 0, Reflections.STREET.lift)
	up = math.clamp(up, 0, L.lift)
	local t = if n > 0 then math.clamp((sum / n - P.from) / (P.to - P.from), 0, 1) elseif near then 1 else 0
	local bare = 1 - (1 - P.least) * t
	local range = math.clamp(math.sqrt(up * up + (clear + 2) ^ 2), math.min(up + 3, L.range), L.range)
	-- (The same light on the ground right under it, a little stronger for the shorter reach: twice as strong whitened a kerb.)
	local full = 1 - L.lift / L.range
	local low = full / (1 - up / L.range)
	local reach = math.min((1 - up / L.range) / (1 - up / range), 1.3)
	local s = 1 - math.clamp(clear / 6, 0, 1)
	if most and clear == math.huge then
		local k = full / (1 - high / most)
		return { tone = k * k * bare, range = most, off = off }
	end
	return { tone = low * low * (bare * reach + (P.snow - bare * reach) * s), range = range, off = off }
end
local paleAt: { [BasePart]: { [number]: number } } = {}
local snowAt: { [BasePart]: { [number]: boolean } } = {}
local NOTHING = {} :: any
local poolNow: { [BasePart]: Pool } = {} -- (eased, so a fresh reading doesn't jump)
local SNOWY = { [Enum.Material.Snow] = true, [Enum.Material.Ice] = true, [Enum.Material.Glacier] = true }
local function paleness(hit: RaycastResult): (number, boolean)
	local inst = hit.Instance
	local c = if inst:IsA("Terrain") then inst:GetMaterialColor(hit.Material) else (inst :: BasePart).Color
	local v = 0.3 * c.R + 0.59 * c.G + 0.11 * c.B
	return v, SNOWY[hit.Material] == true or v > 0.76 -- (white kerbs count too)
end
function Reflections.ground(p: BasePart): number?
	local g = groundAt[p]
	-- (Read again every few seconds: a lamp near you before its street had finished loading kept the
	-- rough stand-in's height and colour for good, and lit the snow white, Studio 2026-12-26.)
	if g ~= nil and os.clock() - (readAt[p] or 0) > (if g == NONE then RETRY else REREAD) then
		g = nil :: any
	end
	if g == nil then
		local skip = { holder() } :: { Instance }
		local ch = Players.LocalPlayer.Character
		if ch then
			table.insert(skip, ch)
		end
		rayParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(p.Position - Vector3.new(0, p.Size.Y, 0), Vector3.new(0, -90, 0), rayParams)
		local y = if hit then hit.Position.Y else NONE
		groundAt[p] = y
		if hit then
			local pale, snow = {}, {}
			for i, o in AROUND do
				local h = workspace:Raycast(hit.Position + o + Vector3.new(0, 5, 0), Vector3.new(0, -12, 0), rayParams)
				if h then
					pale[i], snow[i] = paleness(h)
				end
			end
			paleAt[p], snowAt[p] = pale, snow
		end
		readAt[p] = os.clock()
		g = y
	end
	return if g == NONE then nil else g
end

function Reflections.budget()
	return if Detail.low() and not Detail.phone() then Reflections.BUDGET.low elseif Detail.phone() then Reflections.BUDGET.phone else Reflections.BUDGET.high
end

local function headsFor(char: Model?, on: number, count: number)
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local car = char and char:FindFirstChild("Car") :: Model?
	local h = heads
	if not (root and car and on > 0.01) then
		if h then
			h.part:Destroy()
			heads = nil
		end
		return
	end
	local r = root :: BasePart
	if h and h.part.Parent ~= char then
		h.part:Destroy()
		h = nil
	end
	if not h then
		local size = (car :: Model):GetExtentsSize()
		local part = bare("Headlights")
		part.Massless = true
		-- Just ahead of the car's nose (its own bumper would shade the road), a little up, dipped slightly to light the road ahead.
		part.CFrame = r.CFrame * CFrame.new(0, -0.5, -size.Z / 2 - 0.5) * CFrame.Angles(math.rad(-8), 0, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = r
		weld.Part1 = part
		weld.Parent = part
		part.Anchored = false
		local lights = {}
		for _ = 1, count do
			local s = Instance.new("SpotLight")
			s.Face = Enum.NormalId.Front
			s.Shadows = Reflections.HEAD.shadows and not Detail.low()
			s.Angle = Reflections.HEAD.angle
			s.Range = Reflections.HEAD.range
			s.Color = Reflections.HEAD.color
			s.Parent = part
			table.insert(lights, s)
		end
		part.Parent = char
		h = { part = part, lights = lights }
		heads = h
	end
	for _, s in (h :: Heads).lights do
		s.Brightness = Reflections.HEAD.brightness * on / #(h :: Heads).lights
	end
end

local shownLights, shownStreaks = 0, 0
-- How much of each lamp's real light shows now, 0..1 (client/StreetGlow draws the rest).
local showing: { [BasePart]: number } = {}
local fade = 0
-- The lamps in reach, looked up ten times a second; where they stand to the camera is worked out
-- every frame, so light and streaks glide.
local lamps: { BasePart } = {}
local looked = math.huge

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = ClockShift.now()
	local night = clock.nightAmount(clock.dayPhase(now))
	local off = DayNight.raceFog ~= nil or DayNight.indoor ~= nil
	-- Eased so it comes on and goes off softly at dusk and dawn, and after a race.
	local want = if off then 0 else night
	fade += (want - fade) * (1 - math.exp(-dt / 0.6))
	local b = Reflections.budget()
	local w = TownWeather.last and TownWeather.last.weather
	local wet = if w then math.clamp(w.wet or 0, 0, 1) * (1 - math.clamp(w.cover or 0, 0, 1)) else 0
	local eye = cam.CFrame.Position
	local focus = cam.Focus.Position
	local char = Players.LocalPlayer.Character
	headsFor(char, if Reflections.ON.heads and char and Players.LocalPlayer:GetAttribute("Driving") then fade else 0, b.heads)

	looked += dt
	if fade <= 0.02 then
		lamps = {}
		looked = math.huge
	elseif looked >= 0.1 then
		looked = 0
		lamps = near(focus, Reflections.REACH, math.max(b.lights, b.streaks) + 12)
	end
	for i = #lamps, 1, -1 do
		if not known[lamps[i]] then
			table.remove(lamps, i)
		end
	end
	nearest(lamps, focus)
	-- Lamp light on cars and the road (eased in, so a lamp just picked or switched on doesn't jump).
	local bare = {}
	local was = level
	level = {}
	local k = 1 - math.exp(-dt / 0.4)
	for _, p in lamps do
		if picked[p] then
			local from = was[p] or 0
			level[p] = from + (1 - from) * k
			table.insert(bare, p)
		end
	end
	local nl = if Reflections.ON.lamps then math.min(#bare, b.lights) else 0
	table.clear(showing)
	for i = 1, nl do
		local p = bare[i]
		local g = glint(i)
		local gy = Reflections.ground(p)
		local most = if isStreet(p) then Reflections.STREET.range else nil
		local lift = if most then Reflections.STREET.lift else Reflections.LAMP.lift
		local y = if gy then math.min(p.Position.Y - p.Size.Y / 2 - 0.6, gy + lift) else p.Position.Y - p.Size.Y / 2 - 0.6
		local to = Reflections.pool(if gy then y - gy else lift, paleAt[p] or NOTHING, snowAt[p] or NOTHING, most)
		local at = poolNow[p]
		if at then
			at.tone += (to.tone - at.tone) * k
			at.range += (to.range - at.range) * k
			at.off = at.off:Lerp(to.off, k)
		else
			at = to
			poolNow[p] = at
		end
		g.part.CFrame = CFrame.new(p.Position.X + at.off.X, y, p.Position.Z + at.off.Z)
		g.light.Range = at.range
		g.light.Color = p.Color
		local part = level[p] * share(bare, i, b.lights, focus, Reflections.REACH)
		g.light.Brightness = Reflections.LAMP.brightness * (if most then Reflections.STREET.bright else 1) * fade * at.tone * part
		showing[p] = part
	end
	for i = nl + 1, shownLights do
		glints[i].light.Brightness = 0
	end
	shownLights = nl

	-- Streaks on the wet ground.
	local strength = if Reflections.ON.streaks then Reflections.STREAK.strength * fade * wet else 0
	local ns = 0
	if strength > 0.02 then
		local over = {}
		for _, p in lamps do
			local g = Reflections.ground(p)
			if g and p.Position.Y - g > 1.5 then
				table.insert(over, p)
			end
		end
		ns = math.min(#over, b.streaks)
		for i = 1, ns do
			local p = over[i]
			local g = Reflections.ground(p) :: number
			local height = p.Position.Y - g
			local s = streak(i)
			local foot = Vector3.new(p.Position.X, g + 0.15, p.Position.Z)
			local flat = Vector3.new(eye.X - foot.X, 0, eye.Z - foot.Z)
			local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
			local S = Reflections.STREAK
			-- Longer the further off: a flat band foreshortens at a low angle, and far lamps left none.
			local len = math.clamp(height * S.perHeight + flat.Magnitude * 0.3, S.min, math.min(S.max, math.max(flat.Magnitude * 0.85, S.min)))
			local wide = math.clamp(math.max(p.Size.X, p.Size.Z) * 1.5, 3.6, 7.2)
			s.beam.Width0 = wide
			s.beam.Width1 = wide
			s.beam.Color = ColorSequence.new(p.Color)
			-- From just past the point under the lamp out towards the eye.
			s.part.CFrame = CFrame.new(foot)
			-- The picture is a round spot, brightest in the middle, so the beam reaches past both ends
			-- of the streak you see (but never under the camera).
			local run = math.min(len - wide * 0.3, flat.Magnitude * 0.7)
			s.a0.Position = -dir * run * 0.35
			s.a1.Position = dir * run * 1.35
			-- Softer close up: the streak under the nearest lamp filled the lane at full strength.
			local close = math.clamp(flat.Magnitude / S.near, 0.35, 1)
			-- (Gone right under the lamp, where its direction swings round as you pass.)
			local under = math.clamp((flat.Magnitude - 4) / 14, 0, 1)
			close *= under * under * (3 - 2 * under)
			showStreak(s, strength * close * share(over, i, b.streaks, focus, Reflections.REACH))
		end
	end
	for i = ns + 1, shownStreaks do
		showStreak(streaks[i], 0)
	end
	shownStreaks = ns
end

local started = false
function Reflections.start()
	if started then
		return
	end
	started = true
	-- Every lamp already in the world (a slice a frame, so joining doesn't hitch), then each new one.
	task.spawn(function()
		local all = workspace:GetDescendants()
		for i, d in all do
			if isLamp(d) then
				add(d :: BasePart)
			end
			if i % 4000 == 0 then
				task.wait()
			end
		end
	end)
	workspace.DescendantAdded:Connect(function(d)
		if isLamp(d) then
			add(d :: BasePart)
		end
	end)
	-- (A street lamp can get its tag just after it arrives.)
	CollectionService:GetInstanceAddedSignal("Lantern"):Connect(function(d)
		if d:IsDescendantOf(workspace) and isLamp(d) then
			add(d :: BasePart)
		end
	end)
	workspace.DescendantRemoving:Connect(function(d)
		if known[d :: any] then
			remove(d :: BasePart)
			groundAt[d :: any] = nil
			paleAt[d :: any] = nil
			snowAt[d :: any] = nil
			readAt[d :: any] = nil
			poolNow[d :: any] = nil
			indoors[d :: any] = nil
			askedAt[d :: any] = nil
			street[d :: any] = nil
		end
	end)
	RunService.Heartbeat:Connect(step)
end

-- The lit lamps near the camera, nearest first, none indoors, and how far into the night's lights it is
-- (0..1): client/FogLight lays lit fog under them.
function Reflections.lamps(): ({ BasePart }, number)
	return lamps, fade
end

-- The cities' street lamps lit within `reach` studs along the ground of `at`, in no order, and how much of a
-- lamp's real light shows: client/StreetGlow carries the street's light on past the few real ones.
function Reflections.street(at: Vector3, reach: number): { BasePart }
	local out = {}
	local cx, cz = math.floor(at.X / CELL), math.floor(at.Z / CELL)
	local r = math.ceil(reach / CELL)
	for dx = -r, r do
		for dz = -r, r do
			local list = cells[key(cx + dx, cz + dz)]
			if list then
				for _, p in list do
					if p.Parent and p.Material == Enum.Material.Neon and isStreet(p) and ((p.Position - at) * FLAT).Magnitude < reach then
						table.insert(out, p)
					end
				end
			end
		end
	end
	return out
end
function Reflections.showing(p: BasePart): number
	return showing[p] or 0
end

Reflections.isLamp = isLamp
Reflections.add = add
Reflections.remove = remove
Reflections.step = step

return Reflections
