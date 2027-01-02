--!strict
-- The cities' night streets past the few lights Roblox can afford (shared/StreetLight says what real
-- ones look like). client/Reflections hangs real lights at the nearest lamps and client/Interiors
-- furnishes and lights the nearest shops; everything further off stood black between glowing lamps.
--   - a pool of light lies on the road under every lamp down the street, in the lamp's colour, and
--     gives way to the lamp's real light as you drive up to it;
--   - the shops down the street are lit too: a warm or cool room behind the glass with the goods dark
--     against it, and its light on the sidewalk, until the real shop is furnished;
--   - the traffic's headlights light the road ahead of it, and on a wet road its lamps streak towards
--     you, white from the cars coming and red from the ones ahead.
-- A pool or streak is the same flat Beam as Reflections' wet streaks: its length points at the eye, so
-- it lies level on the road. (Never under your feet: each is gone well before you reach it.)
-- Nothing by day, in races or indoors. Phones and Saver graphics get fewer, and no headlight beams.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local StreetLight = require(Shared:WaitForChild("StreetLight"))
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local WallArt = require(Shared:WaitForChild("WallArt")) :: any
local ClockShift = require(script.Parent.ClockShift)
local DayNight = require(script.Parent.DayNight)
local Detail = require(script.Parent.Detail) :: any
local FadeIn = require(script.Parent.FadeIn)
local Reflections = require(script.Parent.Reflections)
local TownWeather = require(script.Parent.TownWeather) :: any

local StreetGlow = {}

-- How many of each at once (laptop / phone and Saver); streaks: cars with a pair.
StreetGlow.BUDGET = {
	high = { pools = 26, shops = 26, beams = 4, streaks = 7 },
	low = { pools = 10, shops = 10, beams = 0, streaks = 3 },
}
-- A street lamp's glass hangs this far over the sidewalk (shared/StreetKit, the lamp post model).
StreetGlow.LAMP_UP = 16.7
StreetGlow.POOL_WIDE = 62 -- studs across
-- Shops are lit this way from here to there (nearer, the furnished shop has its own light).
StreetGlow.SHOP = { reach = 340, near = 60, spill = 0.3 }
-- A traffic car's headlights on the road (your own are brighter: Reflections.HEAD).
StreetGlow.BEAM = { range = 46, angle = 64, brightness = 1.6, reach = 210, color = Color3.fromHex("#fff1dc") }
StreetGlow.STREAK = { strength = 0.85, glow = 2.4, wide = 3.2, long = 26, reach = 240, white = Color3.fromHex("#fff1dc"), red = Color3.fromHex("#ff2a1c") }

local folder: Folder? = nil
local function holder(): Folder
	local f = folder
	if not f or not f.Parent then
		local made = Instance.new("Folder")
		made.Name = "StreetGlow"
		made.Parent = workspace
		folder = made
		f = made
	end
	return f :: Folder
end

local function bare(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	return p
end

-- ---------- Flat light on the ground ----------
type Flat = { part: Part, a0: Attachment, a1: Attachment, beam: Beam, alpha: number, color: Color3? }
local function flat(name: string): Flat
	local part = bare(name)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = part, part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds"
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.LightEmission = 1
	beam.LightInfluence = 0
	-- (Drawn a touch nearer than it lies, or a kerb or a crossing's paint cuts it off in a straight line.)
	beam.ZOffset = 1.5
	beam.Brightness = if string.find(name, "Streak") then StreetGlow.STREAK.glow else 1
	beam.Transparency = NumberSequence.new(1)
	beam.Enabled = false
	beam.Parent = part
	part.Parent = holder()
	return { part = part, a0 = a0, a1 = a1, beam = beam, alpha = 0 }
end
local function show(f: Flat, alpha: number)
	alpha = math.round(math.clamp(alpha, 0, 1) * 100) / 100
	if alpha ~= f.alpha then
		f.alpha = alpha
		f.beam.Transparency = NumberSequence.new(1 - alpha)
		f.beam.Enabled = alpha > 0
	end
end
-- Lays it round `at`, `long` studs along the line to the eye and `wide` across.
local function lay(f: Flat, at: Vector3, eye: Vector3, long: number, wide: number, color: Color3)
	local to = Vector3.new(eye.X - at.X, 0, eye.Z - at.Z)
	local dir = if to.Magnitude > 0.1 then to.Unit else Vector3.zAxis
	f.part.CFrame = CFrame.new(at)
	f.a0.Position = -dir * long / 2
	f.a1.Position = dir * long / 2
	f.beam.Width0, f.beam.Width1 = wide, wide
	if f.color ~= color then
		f.color = color
		f.beam.Color = ColorSequence.new(color)
	end
end

StreetGlow.bare, StreetGlow.flat, StreetGlow.show, StreetGlow.lay = bare, flat, show, lay

-- One of these for each lamp or shop with light on the ground now; spare ones wait to be used again.
type Glow = { flat: Flat, level: number, at: Vector3, color: Color3, want: boolean }
local spare: { Flat } = {}
local function give(f: Flat)
	show(f, 0)
	table.insert(spare, f)
end

-- ---------- The lamps down the street ----------
local pools: { [BasePart]: Glow } = {}

local function pickPools(eye: Vector3, most: number, on: boolean)
	local near: { { p: BasePart, d: number } } = {}
	if on then
		for _, p in Reflections.street(eye, StreetLight.POOL.reach) do
			table.insert(near, { p = p, d = (p.Position - eye).Magnitude })
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
	end
	for _, g in pools do
		g.want = false
	end
	for i = 1, math.min(#near, most) do
		local p = near[i].p
		local g = pools[p]
		if not g then
			local at = p.Position
			g = { flat = table.remove(spare) or flat("LampPool"), level = 0, at = Vector3.new(at.X, at.Y - StreetGlow.LAMP_UP + 0.25, at.Z), color = p.Color, want = true }
			pools[p] = g
		end
		g.want = true
	end
end

-- ---------- The shops down the street ----------
type Shop = { at: Vector3, frame: CFrame, w: number, tone: Color3, room: Color3, h: number, seed: number, kind: string, key: string }
type Lit = { model: Model, pic: ImageLabel, glow: Glow, seen: number }
local CELL = 128
local shops: { [number]: { Shop } } = {}
local lit: { [Shop]: Lit } = {}
local function cell(ix: number, iz: number): number
	return (ix + 1000) * 4096 + (iz + 1000)
end
function StreetGlow.key(x: number, z: number): string
	return `{math.round(x)},{math.round(z)}`
end

-- (Each its own strength: no two rooms down a street are lit alike.)
local function addShop(u: any)
	local frame = CFrame.new(u.x, u.y, u.z) * CFrame.Angles(0, u.yaw, 0)
	local tone = Color3.fromHex(StreetLight.shop(u.kind))
	local dim = 0.62 + 0.3 * ((u.seed * 7) % 10) / 10
	local at = frame.Position
	local k = cell(math.floor(at.X / CELL), math.floor(at.Z / CELL))
	shops[k] = shops[k] or {}
	local h, s, v = tone:ToHSV()
	table.insert(shops[k], { at = at, frame = frame, w = u.w, tone = tone, room = Color3.fromHSV(h, s, v * dim), h = ((u.seed * 37) % 101) / 101, seed = u.seed, kind = u.kind, key = StreetGlow.key(u.x, u.z) })
end
StreetGlow.addShop = addShop

-- What's behind the glass from down the street: a soft picture of a lit shop, shelves, a counter or
-- clothes on stands (tools/citytex/art), in the shop's own white. (A flat glowing panel with dark
-- bars on it read as just that: Studio, 2027-01-02.)
local INSIDES = { "shop-shelves", "shop-cafe", "shop-clothes" }
local CAFE, CLOTHES = { ramen = true, bagels = true, sushi = true, bistro = true, tea = true, burgers = true, dimsum = true, chowder = true, diner = true, bakery = true, inn = true, fondue = true, juice = true, hotel = true }, { boutique = true, shoes = true, tailor = true, thrift = true }
function StreetGlow.inside(kind: string, seed: number): string
	return if CAFE[kind] then "shop-cafe" elseif CLOTHES[kind] then "shop-clothes" else INSIDES[if seed % 3 == 0 then 3 else 1]
end
local PPS = 12
local function furnish(s: Shop): Lit
	local m = Instance.new("Model")
	m.Name = "ShopAfar"
	local wide = s.w - 3.4
	local room = bare("ShopRoom")
	room.Size = Vector3.new(wide, 11.6, 0.1)
	room.CFrame = s.frame * CFrame.new(0, 6.1, 1.1)
	room.Parent = m
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ShopLit"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.Adornee = room
	gui.Parent = room
	local pic = Instance.new("ImageLabel")
	pic.Name = "Picture"
	pic.BackgroundTransparency = 1
	pic.Size = UDim2.fromScale(1, 1)
	-- (A wide shop shows it more than once, each about its own shape.)
	local times = math.max(1, math.round(wide / 24))
	pic.ScaleType = Enum.ScaleType.Tile
	pic.TileSize = UDim2.fromScale(1 / times, 1)
	pic.ImageColor3 = s.room
	pic.ImageTransparency = 1
	local art = WallArt[StreetGlow.inside(s.kind, s.seed)]
	if art and art.image ~= 0 then
		Pictures.set(pic, "Image", art.image)
		gui:SetAttribute("Image", art.name)
	end
	pic.Parent = gui
	m.Parent = holder()
	local glow = { flat = table.remove(spare) or flat("ShopPool"), level = 0, at = (s.frame * CFrame.new(0, 0.25, -6)).Position, color = s.tone, want = true }
	return { model = m, pic = pic, glow = glow, seen = 0 }
end

local function pickShops(eye: Vector3, most: number, night: number, on: boolean)
	local S = StreetGlow.SHOP
	local near: { { s: Shop, d: number } } = {}
	if on then
		local open = (require(script.Parent:WaitForChild("Interiors")) :: any).open
		local cx, cz, r = math.floor(eye.X / CELL), math.floor(eye.Z / CELL), math.ceil(S.reach / CELL)
		for ix = cx - r, cx + r do
			for iz = cz - r, cz + r do
				for _, s in shops[cell(ix, iz)] or {} do
					local d = (s.at - eye).Magnitude
					-- (Only one whose front you could see: you're on its street's side of the glass.)
					if d < S.reach and not open[s.key] and FadeIn.lit(s.h, night) and s.frame:PointToObjectSpace(eye).Z < 0 then
						table.insert(near, { s = s, d = d })
					end
				end
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
	end
	for _, l in lit do
		l.glow.want = false
	end
	for i = 1, math.min(#near, most) do
		local s = near[i].s
		local l = lit[s]
		if not l then
			l = furnish(s)
			lit[s] = l
		end
		l.glow.want = true
	end
end

local function showShop(l: Lit, k: number)
	k = math.round(k * 50) / 50
	if k ~= l.seen then
		l.seen = k
		l.pic.ImageTransparency = 1 - k
	end
end

-- ---------- The traffic ----------
type Car = { model: Model, heads: { BasePart }, tails: { BasePart }, low: number }
local cars: { [Model]: Car } = {}

-- Notes one of car `c`'s lamps: a tail lamp (every car's are the one red, shared/Models/Builder) or a headlight.
local function note(c: Car, p: BasePart)
	local col = p.Color
	local list = if col.R > 0.45 and col.G < 0.35 and col.B < 0.35 then c.tails else c.heads
	if not table.find(list, p) then
		table.insert(list, p)
	end
end
-- A car and its lamps (`first`, one of them, says how far they are over the road, from the car's own box).
local function addCar(m: Model, first: BasePart): Car
	local cf, size = m:GetBoundingBox()
	local c: Car = { model = m, heads = {}, tails = {}, low = math.clamp(first.Position.Y - (cf.Position.Y - size.Y / 2), 0.5, 5) }
	cars[m] = c
	return c
end
local function addLamp(p: Instance)
	if not p:IsA("BasePart") or not p:IsDescendantOf(workspace) then
		return
	end
	local m = p:FindFirstAncestorWhichIsA("Model")
	if m then
		note(cars[m] or addCar(m, p), p)
	end
end
StreetGlow.addCar, StreetGlow.note = addCar, note

local function middle(list: { BasePart }): Vector3?
	local sum, n = Vector3.zero, 0
	for _, p in list do
		if p.Parent then
			sum += p.Position
			n += 1
		end
	end
	return if n > 0 then sum / n else nil
end

type Seen = { at: Vector3, to: Vector3, tail: Vector3, d: number, low: number }
local function traffic(eye: Vector3): { Seen }
	local out = {}
	local char = Players.LocalPlayer.Character
	for m, c in cars do
		local first = c.heads[1]
		-- (client/CarLamps lights the lamps of cars that are out driving; your own has Reflections' headlights.)
		if first and first.Material == Enum.Material.Neon and (first.Position - eye).Magnitude < StreetGlow.STREAK.reach and not (char and m:IsDescendantOf(char)) then
			local head, tail = middle(c.heads), middle(c.tails)
			if head and tail and (head - tail).Magnitude > 2 then
				table.insert(out, { at = head, to = (head - tail).Unit, tail = tail, d = (head - eye).Magnitude, low = c.low })
			end
		end
	end
	table.sort(out, function(a, b)
		return a.d < b.d
	end)
	return out
end

local beams: { { part: Part, light: SpotLight } } = {}
local streaks: { Flat } = {}
local function drive(eye: Vector3, budget: any, night: number, wet: number)
	local list = if night > 0.02 and (budget.beams > 0 or wet > 0.02) then traffic(eye) else {}
	local B = StreetGlow.BEAM
	for i = 1, math.max(#beams, budget.beams) do
		local b = beams[i]
		local c = if i <= budget.beams then list[i] else nil
		if not b then
			if not c then
				continue
			end
			local part, light = bare("TrafficBeam"), Instance.new("SpotLight")
			light.Face = Enum.NormalId.Front
			light.Angle, light.Range, light.Color, light.Shadows = B.angle, B.range, B.color, false
			light.Parent = part
			part.Parent = holder()
			b = { part = part, light = light }
			beams[i] = b
		end
		local bright = 0
		if c then
			local nose = c.at + c.to * 0.8
			b.part.CFrame = CFrame.lookAt(nose, nose + c.to - Vector3.new(0, 0.16, 0))
			-- (Each has faded out by the distance of the next one waiting for a light.)
			local first = list[budget.beams + 1]
			local cut = math.min(if first then first.d else B.reach, B.reach)
			bright = B.brightness * night * math.clamp((cut - c.d) / (cut * 0.4), 0, 1)
		end
		b.light.Brightness = bright
	end
	-- Two thin streaks a car, one under each of the lamps that face you.
	local S = StreetGlow.STREAK
	local many = if wet > 0.02 then budget.streaks else 0
	for i = 1, math.max(#streaks / 2, many) do
		local c = if i <= many then list[i] else nil
		for n = 1, 2 do
			local at = (i - 1) * 2 + n
			local f = streaks[at]
			if not c then
				if f then
					show(f, 0)
				end
				continue
			end
			if not f then
				f = flat("CarStreak")
				streaks[at] = f
			end
			local coming = c.to:Dot(eye - c.at) > 0
			local across = Vector3.new(-c.to.Z, 0, c.to.X) * (if n == 1 then 2 else -2)
			local lamp = (if coming then c.at else c.tail) + across
			local away = Vector3.new(eye.X - lamp.X, 0, eye.Z - lamp.Z)
			-- (Longer the further off, as Reflections' are, but never under the camera.)
			local long = math.min(S.long + away.Magnitude * 0.35, away.Magnitude * 1.1)
			local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
			lay(f, Vector3.new(lamp.X, lamp.Y - c.low + 0.15, lamp.Z) + dir * long * 0.3, eye, long, S.wide, if coming then S.white else S.red)
			local first = list[many + 1]
			local cut = math.min(if first then first.d else S.reach, S.reach)
			show(f, S.strength * night * wet * math.clamp((cut - c.d) / (cut * 0.4), 0, 1) * math.clamp((away.Magnitude - 14) / 24, 0, 1))
		end
	end
end

-- ---------- Each step ----------
local fade, looked = 0, math.huge
local soaked = 0
-- How far into the night's lights it is, and how wet the road is (0..1 each): client/StreetShine's too.
function StreetGlow.now(): (number, number)
	return fade, soaked
end
function StreetGlow.step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local night = clock.nightAmount(clock.dayPhase(ClockShift.now()))
	local away = DayNight.raceFog ~= nil or DayNight.indoor ~= nil
	fade += ((if away then 0 else night) - fade) * (1 - math.exp(-dt / 0.6))
	local eye = cam.CFrame.Position
	local budget = if Detail.low() then StreetGlow.BUDGET.low else StreetGlow.BUDGET.high
	local w = TownWeather.last and TownWeather.last.weather
	local wet = if w then math.clamp(w.wet or 0, 0, 1) * (1 - math.clamp(w.cover or 0, 0, 1)) else 0

	soaked = wet

	looked += dt
	if looked >= 0.25 then
		looked = 0
		-- (A car put away is let go, day or night; one that comes back is noted again by its tag.)
		for m in cars do
			if not m.Parent then
				cars[m] = nil
			end
		end
		pickPools(eye, budget.pools, fade > 0.02)
		-- (Shops have their lights on well before dark: that hour, lit windows under a blue sky, is a street at its best.)
		pickShops(eye, budget.shops, math.min(FadeIn.level(fade) * 2.5, 1), fade > 0.02)
	end
	local k = 1 - math.exp(-dt / 0.5)
	for p, g in pools do
		g.level += ((if g.want and p.Parent then 1 else 0) - g.level) * k
		if not p.Parent or (not g.want and g.level < 0.02) then
			give(g.flat)
			pools[p] = nil
		else
			local d = (p.Position - eye).Magnitude
			-- (Soft round the one you're nearly under, whose real light is on.)
			lay(g.flat, g.at, eye, StreetGlow.POOL_WIDE, StreetGlow.POOL_WIDE, g.color)
			show(g.flat, StreetLight.pool(d, Reflections.showing(p)) * fade * g.level * math.clamp((d - 30) / 40, 0, 1))
		end
	end
	local S = StreetGlow.SHOP
	for s, l in lit do
		local g = l.glow
		g.level += ((if g.want then 1 else 0) - g.level) * k
		if not g.want and g.level < 0.02 then
			give(g.flat)
			l.model:Destroy()
			lit[s] = nil
		else
			local d = (s.at - eye).Magnitude
			local far = math.clamp((S.reach - d) / (S.reach * 0.3), 0, 1)
			showShop(l, g.level * far)
			-- (Long across the shop's front and short out from it whichever way you look at it: laid the
			-- other way, down the street, its end ran under the wall and left a slanted sliver.)
			local wide = math.min(s.w * 0.9, 34)
			local to = Vector3.new(eye.X - g.at.X, 0, eye.Z - g.at.Z)
			local square = if to.Magnitude > 0.1 then math.abs(to.Unit:Dot(s.frame.LookVector)) else 1
			lay(g.flat, g.at, eye, wide + (11 - wide) * square, 11 + (wide - 11) * square, g.color)
			show(g.flat, S.spill * fade * g.level * far * math.clamp((d - S.near) / 40, 0, 1))
		end
	end
	drive(eye, budget, fade, wet)
end

-- What's on now, for the emulator's checks and Studio.
function StreetGlow.state(): any
	local out = { pools = 0, shops = 0, beams = 0, streaks = 0 }
	for _, g in pools do
		out.pools += if g.flat.alpha > 0 then 1 else 0
	end
	for _, l in lit do
		out.shops += if l.seen > 0 then 1 else 0
	end
	for _, b in beams do
		out.beams += if b.light.Brightness > 0 then 1 else 0
	end
	for _, f in streaks do
		out.streaks += if f.alpha > 0 then 1 else 0
	end
	return out
end

function StreetGlow.shopsOf()
	local Metro = require(Shared:WaitForChild("Metro")) :: any
	local Downtown = require(Shared:WaitForChild("Downtown")) :: any
	local Landscape = require(Shared:WaitForChild("Landscape")) :: any
	for _, list in { Metro.units(), Metro.corners(), Downtown.units(Landscape), Downtown.corners(Landscape) } do
		for _, u in list do
			addShop(u)
		end
	end
end

function StreetGlow.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach), like client/Interiors.
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		StreetGlow.shopsOf()
		CollectionService:GetInstanceAddedSignal("CarLamp"):Connect(function(p)
			task.defer(addLamp, p)
		end)
		for i, p in CollectionService:GetTagged("CarLamp") do
			addLamp(p)
			if i % 200 == 0 then
				task.wait()
			end
		end
		RunService:BindToRenderStep("StreetGlow", Enum.RenderPriority.Camera.Value + 4, function(dt: number)
			local ok, err = pcall(StreetGlow.step, math.min(dt, 0.25))
			if not ok then
				warn(`StreetGlow: {err}`)
				RunService:UnbindFromRenderStep("StreetGlow")
				if folder then
					folder:Destroy()
				end
			end
		end)
	end)
end

return StreetGlow
