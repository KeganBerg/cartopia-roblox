--!strict
-- The loading screen: the player's own race car, in their paint, driving through a winter
-- Cartopia, seen side on. Main Street and Meridian's skyline scroll past behind it at their own
-- speeds, its wheels turn with the road, its body rides on a soft spring over the road's bumps,
-- it overtakes the odd car in the far lane, and snow drifts by. Over it: the "Cartopia" wordmark,
-- what's on next in the Hub (Shared.HubEvents: its name, a live countdown and where it is), the
-- friends already playing, and the loading bar. When the game is ready the car speeds off and the
-- screen fades away. (Kegan, 2026-12-26: the old screen's car bobbed up and down "very robotic".)
--
-- The sky, the road, the snow, the wordmark's stand-in and the cards are drawn from frames, so
-- the first frame is already a moving scene. The pictures (tools/splash/build.mjs: SplashImages)
-- fade in over it as each one downloads: the street, the skyline, the clouds, the cars.

local TweenService = game:GetService("TweenService")

local Images = require(script.Parent:WaitForChild("SplashImages")) :: any

local LoadingScreen = {}
LoadingScreen.__index = LoadingScreen

local INK = Color3.fromHex("#14213d")
-- How see-through a picture waits before it's in. Never fully: Roblox doesn't load one that is, so
-- it never counted as loaded and never showed (seen in Studio, 2026-12-26).
local HIDDEN = 0.99
local FONT = Font.fromEnum(Enum.Font.LuckiestGuy)
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local WORDMARK_AR = 1150 / 4070 -- height over width of the wordmark's picture
local WORDMARK_INK = 0.978 -- how much of the picture's width its letters fill (measured)
-- The cars' sheets are drawn at 400 pixels a car length unit; this many of those pixels per
-- screen pixel on a 720-tall screen.
local CAR_SCALE = 0.64
-- How fast the road goes by, in screen heights a second, and how fast each layer moves with it.
local SPEED = 0.89
local GO_S = 0.7 -- seconds the car takes to speed off once the game is ready
local STREET_SPEED, SKYLINE_SPEED, CLOUD_SPEED = 0.55, 0.16, 0.03
-- Cars overtaken in the far lane (CARS ids with side-on sheets) and the paints they wear.
local TRAFFIC = { "gtr", "charger", "hyper", "miata", "kestrel", "rally", "bug", "cruiser" }
local TRAFFIC_PAINTS = { "#2979ff", "#43a047", "#ffb300", "#8e24aa", "#00acc1", "#f4511e", "#eceff1" }
local FLAKES = 46

local function new(class: string, props: { [string]: any }): any
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	inst.Parent = props.Parent
	return inst
end

local function round(parent: Instance, radius: UDim?)
	new("UICorner", { CornerRadius = radius or UDim.new(1, 0), Parent = parent })
end

local function clamp(x: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, x))
end

-- CSS's cubic-bezier(x1, y1, x2, y2) easing at time t (0 to 1), solved for x by bisection.
local function bezier(x1: number, y1: number, x2: number, y2: number, t: number): number
	local function at(a: number, b: number, s: number): number
		return 3 * a * s * (1 - s) ^ 2 + 3 * b * s ^ 2 * (1 - s) + s ^ 3
	end
	local lo, hi = 0, 1
	for _ = 1, 20 do
		local mid = (lo + hi) / 2
		if at(x1, x2, mid) < t then
			lo = mid
		else
			hi = mid
		end
	end
	return at(y1, y2, (lo + hi) / 2)
end

-- Smooth wandering between -1 and 1 (a few slow waves that never line up), for the road's bumps
-- and the car's little surges: never a plain back-and-forth.
local function wander(t: number): number
	return math.sin(t * 1.7) * 0.5 + math.sin(t * 2.9 + 1.3) * 0.3 + math.sin(t * 5.3 + 0.4) * 0.2
end

-- A gradient (top to bottom unless rot) of colours at the given stops.
local function gradient(parent: Instance, stops: { { number | string } }, transparency: { { number } }?, rot: number?): UIGradient
	local keys = {}
	for _, s in stops do
		table.insert(keys, ColorSequenceKeypoint.new(s[1] :: number, Color3.fromHex(s[2] :: string)))
	end
	local g = new("UIGradient", { Rotation = rot or 90, Color = ColorSequence.new(keys), Parent = parent })
	if transparency then
		local tk = {}
		for _, s in transparency do
			table.insert(tk, NumberSequenceKeypoint.new(s[1], s[2]))
		end
		g.Transparency = NumberSequence.new(tk)
	end
	return g
end

-- A picture from SplashImages: hidden until it has loaded.
local function picture(props: { [string]: any }): ImageLabel
	props.BackgroundTransparency = 1
	props.ImageTransparency = HIDDEN
	props.Image = ""
	props.ImageColor3 = props.ImageColor3 or Color3.new(1, 1, 1)
	props.ScaleType = props.ScaleType or Enum.ScaleType.Stretch
	return new("ImageLabel", props)
end

-- White words with an ink outline, the game's title look.
local function outlined(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.FontFace = props.FontFace or FONT
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	local l = new("TextLabel", props)
	new("UIStroke", { Color = INK, Thickness = 2.5, LineJoinMode = Enum.LineJoinMode.Round, Parent = l })
	return l
end

export type Friend = { userId: number, name: string }

export type Options = {
	-- The content string for an uploaded image id (the server may have found its image's own id;
	-- see Loading.client), and whether it's surely an image's (not a decal's, which shows nothing).
	-- Defaults to rbxassetid://<id>.
	content: ((id: number) -> (string, boolean?))?,
	-- Whether an image has downloaded. Defaults to ImageLabel.IsLoaded.
	isLoaded: ((image: ImageLabel) -> boolean)?,
	-- The screen's size in pixels, for previews outside Roblox. Defaults to the ScreenGui's.
	size: Vector2?,
	-- The time now (seconds, UTC), for previews. Defaults to os.time().
	now: (() -> number)?,
	-- Shared.HubEvents, for previews. Defaults to the one in ReplicatedStorage once it's in.
	hubEvents: any?,
	-- A random number generator, for previews (the traffic's cars, the snow). Defaults to a new one.
	random: Random?,
}

-- A car drawn from its side-on sheet: the whole car moves as `root`, its body (car and paint) rides
-- on the suspension inside it, and its two near wheels turn under it.
type Car = {
	id: string,
	root: Frame,
	shadow: ImageLabel,
	contact: ImageLabel,
	body: Frame,
	car: ImageLabel,
	paint: ImageLabel,
	wheels: { ImageLabel },
	-- the sheet's numbers (SplashImages.cars[id])
	info: any,
	scale: number,
	spin: number,
	x: number,
	speed: number, -- traffic: its own speed, as a share of the road's
	shown: boolean,
}

type Puff = { label: ImageLabel, x: number, y: number, age: number }
type Flake = { label: ImageLabel, x: number, y: number, fall: number, depth: number, sway: number, phase: number }
type Cloud = { group: Frame, blobs: { ImageLabel }, x: number, y: number, size: number }

export type LoadingScreen = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		probe: ScreenGui,
		root: Frame,
		scale: UIScale,
		parts: { [string]: any },
		opts: Options,
		rng: Random,
		model: string?,
		paint: Color3,
		progress: number,
		shownProgress: number,
		text: string,
		clock: number,
		scroll: number,
		boost: number,
		carSince: number?,
		goSince: number?,
		w: number,
		h: number,
		u: number,
		cardU: number,
		icon: string?,
		iconBox: { x: number, slot: number, h: number, sh: number }?,
		eventY: number,
		laid: boolean,
		fading: boolean,
		friends: { Friend },
		hub: any?,
		-- Each picture's content string: whether it has downloaded (false while it's on its way),
		-- and the ones that are surely images.
		fetched: { [string]: boolean },
		sure: { [string]: boolean },
		player: Car?,
		traffic: { Car },
		puffs: { Puff },
		puffClock: number,
		flakes: { Flake },
		clouds: { Cloud },
		-- the suspension: the body's lift (pixels) and lean (degrees), and how fast each moves
		lift: number,
		liftV: number,
		lean: number,
		leanV: number,
		lastX: number?,
		-- where the road and its lanes are on this screen (_layout), in pixels
		road: { top: number, bottom: number, far: number, near: number, dash: number, base: number, carScale: number },
		-- the strips' tiles, laid end to end (key -> one row of labels per copy)
		strips: { [string]: { copies: { Frame }, width: number } },
	},
	LoadingScreen
))

function LoadingScreen.new(parent: Instance, opts: Options?): LoadingScreen
	local options: Options = opts or {}
	local gui = new("ScreenGui", {
		Name = "Loading",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 1000, -- over every screen of the game
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Edge to edge, under a phone's notch and home bar too: with Roblox's default safe insets
		-- the 3D world showed in strips along those edges.
		ScreenInsets = Enum.ScreenInsets.None,
	})
	-- An empty screen inside the safe area, to measure the notch and home bar (_safe): the cards
	-- near the edges stay clear of them.
	local probe = new("ScreenGui", {
		Name = "LoadingSafe",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	-- Covers the whole screen and swallows taps, so nothing underneath can be pressed.
	local root = new("TextButton", {
		Name = "Cover",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromHex("#8fc3f7"),
		AutoButtonColor = false,
		Text = "",
		ClipsDescendants = true,
		Parent = gui,
	})
	local scale = new("UIScale", { Parent = root })
	local p: { [string]: any } = {}

	-- The sky: deep blue overhead to a pale winter haze at the horizon.
	p.sky = new("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1, Parent = root })
	gradient(p.sky, { { 0, "#3f86e8" }, { 0.3, "#6fb0f3" }, { 0.55, "#bfe0ff" }, { 0.64, "#e8f3ff" }, { 1, "#e8f3ff" } })
	-- The sun, high on the right: a wide white light and a small warm middle. (All of it warm mixed
	-- with the blue sky into a murky grey.)
	p.sun = picture({ Name = "Sun", ZIndex = 2, ImageColor3 = Color3.fromHex("#e4f4ff"), Parent = root })
	p.sunCore = picture({ Name = "SunCore", ZIndex = 2, ImageColor3 = Color3.fromHex("#fff8df"), Parent = root })
	-- Soft clouds, each a few overlapping glows.
	p.cloudLayer = new("Frame", { Name = "Clouds", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = root })
	-- Meridian's skyline, hazy in the distance, then Main Street.
	p.skyline = new("Frame", { Name = "Skyline", BackgroundTransparency = 1, ZIndex = 4, Parent = root })
	-- A pale haze over the skyline's foot, so it sits in the distance behind the street.
	p.haze = new("Frame", { Name = "Haze", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#e8f3ff"), ZIndex = 4, Parent = root })
	gradient(p.haze, { { 0, "#e8f3ff" }, { 1, "#e8f3ff" } }, { { 0, 1 }, { 1, 0.15 } })
	p.street = new("Frame", { Name = "Street", BackgroundTransparency = 1, ZIndex = 5, Parent = root })

	-- The road: two lanes, soft white edges, the yellow centre dashes; the near sidewalk under it.
	p.road = new("Frame", { Name = "Road", BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6, Parent = root })
	gradient(p.road, { { 0, "#3d4250" }, { 0.3, "#4a4f5c" }, { 1, "#535967" } })
	-- The street's soft shadow on the road along its kerb.
	p.kerbShade = new("Frame", { Name = "KerbShade", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#1a1e2a"), ZIndex = 6, Parent = root })
	gradient(p.kerbShade, { { 0, "#1a1e2a" }, { 1, "#1a1e2a" } }, { { 0, 0.55 }, { 1, 1 } })
	p.edges = {}
	for i = 1, 2 do
		local e = new("Frame", { Name = `Edge{i}`, BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3, ZIndex = 7, Parent = root })
		round(e)
		gradient(e, { { 0, "#ffffff" }, { 1, "#ffffff" } }, { { 0, 0.25 }, { 0.5, 0 }, { 1, 0.25 } }, 0)
		p.edges[i] = e
	end
	p.dashes = {}
	p.walk = new("Frame", { Name = "Sidewalk", BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6, Parent = root })
	gradient(p.walk, { { 0, "#9aa1ad" }, { 0.12, "#c9ced8" }, { 0.3, "#e3e8ef" }, { 1, "#eef2f7" } })

	-- The cars: traffic in the far lane, the exhaust, then the player's car in the near lane.
	p.trafficLayer = new("Frame", { Name = "Traffic", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8, Parent = root })
	p.puffLayer = new("Frame", { Name = "Exhaust", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 9, Parent = root })
	p.carLayer = new("Frame", { Name = "Player", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10, Parent = root })
	p.snow = new("Frame", { Name = "Snow", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 11, Parent = root })
	p.snowBack = new("Frame", { Name = "SnowBehind", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = root })

	-- Soft shade at the top of the sky, behind the wordmark and friends, and behind the sun and
	-- clouds too: over them it turned their white a dirty grey.
	p.topShade = new("Frame", { Name = "TopShade", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0a1a40"), ZIndex = 1, Parent = root })
	gradient(p.topShade, { { 0, "#0a1a40" }, { 1, "#0a1a40" } }, { { 0, 0.72 }, { 1, 1 } })
	-- Soft shade at the bottom, behind the bar.
	p.bottomShade = new("Frame", { Name = "BottomShade", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0a1030"), ZIndex = 12, Parent = root })
	gradient(p.bottomShade, { { 0, "#0a1030" }, { 1, "#0a1030" } }, { { 0, 1 }, { 1, 0.62 } })

	-- The wordmark, or the name in the display font until it loads.
	p.wordmark = picture({ Name = "Wordmark", AnchorPoint = Vector2.new(0.5, 0.5), ScaleType = Enum.ScaleType.Fit, ZIndex = 20, Parent = root })
	p.wordmarkScale = new("UIScale", { Parent = p.wordmark })
	p.title = new("TextLabel", {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		FontFace = FONT,
		Text = "Cartopia",
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 20,
		Parent = root,
	})
	p.titleScale = new("UIScale", { Parent = p.title })
	gradient(p.title, { { 0, "#fff8d6" }, { 0.45, "#ffe066" }, { 1, "#ffaa1a" } })
	p.titleStroke = new("UIStroke", { Color = INK, Thickness = 6, LineJoinMode = Enum.LineJoinMode.Round, Parent = p.title })

	-- The next Hub event, as one thin strip under the wordmark: its icon, its name and a live
	-- countdown (Kegan, 2026-12-26: "a small thin long pill under the Cartopia logo").
	p.event = new("Frame", { Name = "Event", BackgroundColor3 = Color3.fromHex("#0a1a40"), BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false, ZIndex = 30, Parent = root })
	round(p.event)
	gradient(p.event, { { 0, "#16306e" }, { 1, "#0a1a40" } })
	p.eventStroke = new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5, Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p.event })
	p.eventIcon = picture({ Name = "Icon", ScaleType = Enum.ScaleType.Fit, ZIndex = 31, Parent = p.event })
	p.eventName = outlined({ Name = "Name", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 31, Parent = p.event })
	p.eventTime = outlined({ Name = "Time", TextColor3 = Color3.fromHex("#ffd21f"), TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 31, Parent = p.event })

	-- Friends already playing: their avatar heads and how many.
	p.friends = new("Frame", { Name = "Friends", BackgroundTransparency = 1, Visible = false, ZIndex = 30, Parent = root })
	p.heads = {}
	for i = 1, 3 do
		local head = new("ImageLabel", { Name = `Head{i}`, BackgroundColor3 = Color3.fromHex("#79b4f5"), BorderSizePixel = 0, Image = "", Visible = false, ZIndex = 31 + (3 - i), Parent = p.friends })
		round(head)
		new("UIStroke", { Color = INK, Thickness = 3, Parent = head })
		p.heads[i] = head
	end
	p.friendsText = outlined({ Name = "Text", TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, Text = "", ZIndex = 35, Parent = p.friends })

	-- The bar, in one row along the bottom: what's loading, a gold fill in an ink-outlined track
	-- with a soft shine gliding along it, and how far along.
	p.label = outlined({ Name = "Label", TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 40, Parent = root })
	p.percent = outlined({ Name = "Percent", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromHex("#ffd21f"), Text = "", ZIndex = 40, Parent = root })
	p.barDrop = new("Frame", { Name = "BarDrop", BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 40, Parent = root })
	round(p.barDrop)
	p.bar = new("Frame", { Name = "Bar", BackgroundColor3 = Color3.fromHex("#1c2550"), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 41, Parent = root })
	round(p.bar)
	new("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p.bar })
	p.fill = new("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 42, Parent = p.bar })
	round(p.fill)
	gradient(p.fill, { { 0, "#fff3a0" }, { 0.45, "#ffd21f" }, { 1, "#ff9f0a" } })
	p.shine = new("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 43, Parent = p.fill })
	round(p.shine)
	p.glint = new("Frame", { Name = "Glint", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 44, Parent = p.fill })
	gradient(p.glint, { { 0, "#ffffff" }, { 1, "#ffffff" } }, { { 0, 1 }, { 0.5, 0.3 }, { 1, 1 } }, 0)

	local self = setmetatable({
		gui = gui,
		probe = probe,
		root = root :: any,
		scale = scale,
		parts = p,
		opts = options,
		rng = options.random or Random.new(),
		model = nil,
		paint = Color3.fromHex("#d32f2f"),
		progress = 0.04,
		shownProgress = 0.04,
		text = "Loading your town",
		clock = 0,
		scroll = 0,
		boost = 1,
		carSince = nil,
		goSince = nil,
		w = 0,
		h = 0,
		u = 1,
		cardU = 1,
		eventY = 0,
		laid = false,
		fading = false,
		friends = {},
		hub = options.hubEvents,
		fetched = {},
		sure = {},
		player = nil,
		traffic = {},
		puffs = {},
		puffClock = 0,
		flakes = {},
		clouds = {},
		lift = 0,
		liftV = 0,
		lean = 0,
		leanV = 0,
		lastX = nil,
		road = { top = 0, bottom = 0, far = 0, near = 0, dash = 0, base = 0, carScale = 1 },
		strips = {},
	}, LoadingScreen)
	self:_build()
	self:set(self.text, self.progress)
	self:refreshImages()
	gui.Parent = parent
	probe.Parent = parent
	gui.Destroying:Connect(function()
		probe:Destroy()
	end)
	return self
end

-- A car from its sheet (SplashImages.cars[id]) in `layer`, hidden until the sheet has loaded.
function LoadingScreen._car(self: LoadingScreen, id: string, paint: Color3, layer: Instance, z: number): Car
	local info = Images.cars[id]
	local root = new("Frame", { Name = id, BackgroundTransparency = 1, ZIndex = z, Parent = layer })
	local shadow = picture({ Name = "Shadow", ImageColor3 = Color3.fromHex("#0a0e1e"), ZIndex = z, Parent = root })
	local contact = picture({ Name = "Contact", ImageColor3 = Color3.fromHex("#05070f"), ZIndex = z, Parent = root })
	local body = new("Frame", { Name = "Body", BackgroundTransparency = 1, ZIndex = z + 1, Parent = root })
	local car = picture({ Name = "Car", Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = body })
	local paintLabel = picture({ Name = "Paint", Size = UDim2.fromScale(1, 1), ImageColor3 = paint, ZIndex = z + 2, Parent = body })
	local wheels = {}
	for i = 1, #info.wheels do
		wheels[i] = picture({ Name = `Wheel{i}`, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z + 3, Parent = root })
	end
	local function rect(label: ImageLabel, r: { number })
		label.ImageRectOffset = Vector2.new(r[1], r[2])
		label.ImageRectSize = Vector2.new(r[3], r[4])
	end
	rect(car, info.car)
	rect(paintLabel, info.paint)
	for i, w in info.wheels do
		rect(wheels[i], w.rect)
	end
	return {
		id = id,
		root = root,
		shadow = shadow,
		contact = contact,
		body = body,
		car = car,
		paint = paintLabel,
		wheels = wheels,
		info = info,
		scale = 1,
		spin = 0,
		x = 0,
		speed = 0,
		shown = false,
	}
end

-- The pieces that don't depend on the screen's size: clouds, snow, the traffic's cars.
function LoadingScreen._build(self: LoadingScreen)
	local p = self.parts
	local rng = self.rng
	for i = 1, 6 do
		local group = new("Frame", { Name = `Cloud{i}`, BackgroundTransparency = 1, ZIndex = 3, Parent = p.cloudLayer })
		local blobs = {}
		for b = 1, 4 do
			blobs[b] = picture({ Name = `Puff{b}`, ZIndex = 3, Parent = group })
		end
		table.insert(self.clouds, { group = group, blobs = blobs, x = (i - 1) / 6 + rng:NextNumber(0, 0.08), y = 0.05 + ((i * 37) % 5) / 5 * 0.2, size = 0.7 + ((i * 53) % 7) / 7 * 0.7 })
	end
	if Images.SEASON == "winter" then
		-- Soft snowflakes (the glow, small): the near ones bigger, quicker and fainter, a few in
		-- front of the car.
		for i = 1, FLAKES do
			local depth = rng:NextNumber(0, 1)
			local front = depth > 0.82
			local label = picture({ Name = `Flake{i}`, ZIndex = if front then 11 else 7, Parent = if front then p.snow else p.snowBack })
			table.insert(self.flakes, { label = label, x = rng:NextNumber(0, 1), y = rng:NextNumber(0, 1), fall = 0.04 + 0.08 * depth, depth = depth, sway = rng:NextNumber(0.8, 1.6), phase = rng:NextNumber(0, 6) })
		end
	end
	-- Two cars in the far lane, a long way apart.
	local pool = {}
	for _, id in TRAFFIC do
		if Images.cars[id] then
			table.insert(pool, id)
		end
	end
	for i = 1, math.min(2, #pool) do
		local id = table.remove(pool, rng:NextInteger(1, #pool)) :: string
		local paint = Color3.fromHex(TRAFFIC_PAINTS[rng:NextInteger(1, #TRAFFIC_PAINTS)])
		local c = self:_car(id, paint, p.trafficLayer, 8)
		c.speed = if i == 1 then 0.45 else 0.52
		c.x = if i == 1 then 0.8 else 1.9 -- screen widths, set to pixels at the first layout
		table.insert(self.traffic, c)
	end
	for i = 1, 8 do
		local label = picture({ Name = `Puff{i}`, ImageColor3 = Color3.fromHex("#eef1f6"), Visible = false, ZIndex = 9, Parent = p.puffLayer })
		table.insert(self.puffs, { label = label, x = 0, y = 0, age = 99 })
	end
end

function LoadingScreen._content(self: LoadingScreen, id: number): string
	if id == 0 then
		return ""
	end
	if self.opts.content then
		local content, sure = self.opts.content(id)
		if sure then
			self.sure[content] = true
		elseif Images.raw and not Images.raw[id] then
			self.sure[content] = true -- (the build baked the image's own id in)
		end
		return content
	end
	return `rbxassetid://{id}`
end

function LoadingScreen._loaded(self: LoadingScreen, image: ImageLabel): boolean
	if image.Image == "" then
		return false
	end
	if self.opts.isLoaded then
		return self.opts.isLoaded(image)
	end
	local content = image.Image
	return image.IsLoaded or (self.fetched[content] == true and self.sure[content] == true)
end

-- How see-through a picture is while it's hidden: a trace shows until it's in, so it downloads.
function LoadingScreen._hidden(self: LoadingScreen, image: ImageLabel): number
	return if self:_loaded(image) then 1 else HIDDEN
end

-- Downloads a picture, noting when it's in. ImageLabel.IsLoaded alone wasn't enough: a picture
-- waiting unseen (fully transparent) may never be fetched, and its content changes when the
-- server finds the image inside an uploaded decal.
function LoadingScreen._fetch(self: LoadingScreen, content: string)
	if content == "" or self.fetched[content] ~= nil or self.opts.isLoaded then
		return
	end
	self.fetched[content] = false
	task.spawn(function()
		local ContentProvider = game:GetService("ContentProvider")
		-- (Asked for by an ImageLabel holding it: PreloadAsync answers Failure to a picture's bare
		-- id, even one that draws fine.)
		local holder = Instance.new("ImageLabel")
		holder.Image = content
		for try = 1, 4 do
			pcall(ContentProvider.PreloadAsync, ContentProvider, { holder }, function(_, status)
				if status == Enum.AssetFetchStatus.Success then
					self.fetched[content] = true
				end
			end)
			if self.fetched[content] == true then
				break
			end
			task.wait(try)
		end
		holder:Destroy()
		if self.fetched[content] ~= true then
			-- Try again when it's asked for next (refreshImages).
			self.fetched[content] = nil
		end
	end)
end

function LoadingScreen._set(self: LoadingScreen, image: ImageLabel, id: number, key: string)
	local content = self:_content(id)
	if image.Image ~= content then
		image.Image = content
	end
	self:_fetch(content)
	-- Which picture it is, for the preview tools (tools/emulate/render.mjs).
	if image:GetAttribute("Key") ~= key then
		image:SetAttribute("Key", key)
	end
end

function LoadingScreen._setCar(self: LoadingScreen, c: Car)
	local id = c.info.sheet or 0
	local key = `side-{c.id}`
	self:_set(c.car, id, key)
	self:_set(c.paint, id, key)
	for _, w in c.wheels do
		self:_set(w, id, key)
	end
end

-- Points every picture at its image (again, after the server finds an image's own id).
function LoadingScreen.refreshImages(self: LoadingScreen)
	local p = self.parts
	local glow = Images.glow or 0
	self:_set(p.wordmark, Images.wordmark or 0, "wordmark")
	self:_set(p.eventIcon, (Images.events or {}).id or 0, "events")
	self:_set(p.sun, glow, "glow")
	self:_set(p.sunCore, glow, "glow")
	for _, c in self.clouds do
		for _, b in c.blobs do
			self:_set(b, glow, "glow")
		end
	end
	for _, puff in self.puffs do
		self:_set(puff.label, glow, "glow")
	end
	for key, strip in self.strips do
		local tiles = (Images[key] or {}).tiles or {}
		for _, copy in strip.copies do
			for i, t in tiles do
				local label = copy:FindFirstChild(`Tile{i}`)
				if label and label:IsA("ImageLabel") then
					self:_set(label, t.id, `{key}-t{i}`)
				end
			end
		end
	end
	for _, c in self.traffic do
		self:_setCar(c)
		self:_set(c.shadow, glow, "glow")
		self:_set(c.contact, glow, "glow")
	end
	if self.player then
		self:_setCar(self.player)
		self:_set(self.player.shadow, glow, "glow")
		self:_set(self.player.contact, glow, "glow")
	end
	for _, f in self.flakes do
		self:_set(f.label, glow, "glow")
	end
end

-- Every image the screen shows first, for ContentProvider:PreloadAsync.
function LoadingScreen.images(self: LoadingScreen): { Instance }
	local p = self.parts
	local list: { Instance } = { p.wordmark, p.sun }
	for _, strip in self.strips do
		local first = strip.copies[1]
		if first then
			for _, label in first:GetChildren() do
				table.insert(list, label)
			end
		end
	end
	if self.player then
		table.insert(list, self.player.car)
	end
	for _, c in self.traffic do
		table.insert(list, c.car)
	end
	return list
end

-- Kept for Loading.client: the screen is always drawn by day.
function LoadingScreen.setTime(_self: LoadingScreen, _tod: string) end

-- The player's race car (a CARS id) and its paint. A car without a sheet drives as the Hot Shot.
function LoadingScreen.setCar(self: LoadingScreen, model: string?, paint: string?)
	if not (model and Images.cars[model]) then
		model = "hotshot"
	end
	if paint and string.match(paint, "^#%x%x%x%x%x%x$") then
		self.paint = Color3.fromHex(paint)
	end
	if model ~= self.model and Images.cars[model :: string] then
		self.model = model
		self.carSince = nil
		if self.player then
			self.player.root:Destroy()
		end
		self.player = self:_car(model :: string, self.paint, self.parts.carLayer, 10)
		self.laid = false
	end
	if self.player then
		self.player.paint.ImageColor3 = self.paint
	end
	self:refreshImages()
end

-- Friends already in the game (at most three heads are shown; the count says how many).
function LoadingScreen.setFriends(self: LoadingScreen, friends: { Friend })
	self.friends = friends
	local p = self.parts
	for i, head in p.heads do
		local f = friends[i]
		head.Visible = f ~= nil
		head.Image = if f then `rbxthumb://type=AvatarHeadShot&id={f.userId}&w=150&h=150` else ""
	end
	local n = #friends
	p.friendsText.Text = if n == 1 then `{friends[1].name}\nis playing` else `{n} friends\nplaying now`
	p.friends.Visible = n > 0
	self.laid = false
end

-- What is loading now, and how far along everything is (0 to 1). The bar eases towards it.
function LoadingScreen.set(self: LoadingScreen, text: string, progress: number)
	-- (The web's trailing "…" reads as clutter next to the percentage.)
	self.text = string.gsub(text, "…$", "")
	self.progress = math.max(self.progress, clamp(progress, 0, 1))
	self.parts.label.Text = self.text
end

-- How far the safe area sits in from the left and right edges (a phone's notch), in pixels.
function LoadingScreen._safe(self: LoadingScreen, w: number): (number, number)
	if self.opts.size then
		return 0, 0
	end
	local full, safe = self.gui.AbsolutePosition.X, self.probe.AbsolutePosition.X
	local left = math.max(0, safe - full)
	local right = math.max(0, w - left - self.probe.AbsoluteSize.X)
	if self.probe.AbsoluteSize.X < 2 then
		return 0, 0
	end
	return math.min(left, 0.15 * w), math.min(right, 0.15 * w)
end

-- Lays a strip's tiles end to end, enough copies to cover the screen as it scrolls by.
function LoadingScreen._strip(self: LoadingScreen, key: string, holder: Frame, height: number, w: number)
	local info = Images[key]
	if not info then
		return
	end
	local width = height * info.w / info.h
	local strip = self.strips[key]
	if not strip then
		strip = { copies = {}, width = width }
		self.strips[key] = strip
	end
	strip.width = width
	local need = math.ceil(w / width) + 1
	local added = false
	while #strip.copies < need do
		local copy = new("Frame", { Name = `Copy{#strip.copies + 1}`, BackgroundTransparency = 1, ZIndex = holder.ZIndex, Parent = holder })
		for i = 1, #info.tiles do
			picture({ Name = `Tile{i}`, ZIndex = holder.ZIndex, Parent = copy })
		end
		table.insert(strip.copies, copy)
		added = true
	end
	for _, copy in strip.copies do
		copy.Size = UDim2.fromOffset(width, height)
		for i, t in info.tiles do
			local label = copy:FindFirstChild(`Tile{i}`) :: ImageLabel
			-- Each tile a pixel wider, so no hairline shows between them as they scroll.
			label.Position = UDim2.fromOffset(math.floor(t.x * width), 0)
			label.Size = UDim2.fromOffset(math.ceil(t.w * width) + 1, height)
		end
	end
	holder.Size = UDim2.fromOffset(w, height)
	if added then
		self:refreshImages()
	end
end

-- Lays everything out for a w by h screen. Things that move every frame are placed in step.
function LoadingScreen._layout(self: LoadingScreen, w: number, h: number)
	local p = self.parts
	local padL, padR = self:_safe(w)
	local tall = w < h
	local u = clamp(math.min(w / 1280, h / 720), 0.72, 1.6)
	self.u = u
	self.w, self.h = w, h
	self.laid = true
	-- One margin all round (and clear of a phone's notch), one centre line down the middle: the
	-- wordmark, the car and the bar all sit on it (Kegan, 2026-12-26: "Alignment is key").
	local m = 26 * u
	local left, right = m + padL, w - m - padR
	local cx = w / 2

	-- The top row: the wordmark in the middle, the friends on the left and the next event on the
	-- right, all three centred on one line.
	local wmw = if tall then 0.8 * w else math.min(0.34 * w, 480 * u)
	local wmh = wmw * WORDMARK_AR
	local rowMid = m + wmh / 2
	for _, g in { p.wordmark, p.title } do
		g.Position = UDim2.fromOffset(cx, rowMid)
		g.Size = UDim2.fromOffset(wmw, wmh)
	end
	p.title.TextSize = math.floor(wmh * 0.75)

	-- The bottom row: the bar on the centre line, one margin up from the bottom; what's loading
	-- over its left end and how far along over its right end, on one baseline.
	local fs = 22 * u
	local barW = if tall then 0.84 * w else math.min(560 * u, 0.44 * w)
	local barH = 18 * u
	local barX = cx - barW / 2
	local barY = h - m - barH
	local textH = fs * 1.2
	local textY = barY - 8 * u - textH
	p.bar.Position = UDim2.fromOffset(barX, barY)
	p.bar.Size = UDim2.fromOffset(barW, barH)
	p.barDrop.Position = UDim2.fromOffset(barX, barY + 4 * u)
	p.barDrop.Size = UDim2.fromOffset(barW, barH)
	p.shine.Position = UDim2.new(0, barH * 0.4, 0.14, 0)
	p.shine.Size = UDim2.new(1, -barH * 0.8, 0.28, 0)
	p.glint.Size = UDim2.new(0, barH * 4, 1, 0)
	for _, l in { p.label, p.percent } do
		l.TextSize = fs
		l.TextYAlignment = Enum.TextYAlignment.Bottom
		l.Position = UDim2.fromOffset(barX, textY)
		l.Size = UDim2.fromOffset(barW, textH)
	end
	p.label.TextTruncate = Enum.TextTruncate.AtEnd
	-- The shade behind the bottom row, and a lighter one behind the top row so its white words read.
	local bottomH = h - textY + m
	p.bottomShade.Position = UDim2.fromOffset(0, h - bottomH * 1.5)
	p.bottomShade.Size = UDim2.fromOffset(w, bottomH * 1.5)
	p.topShade.Size = UDim2.fromOffset(w, (m + wmh) * 1.5)

	-- The road fills the space between the rows' shade and Main Street, and the car is the hero:
	-- the biggest thing on screen after the wordmark, its wheels on the near lane.
	local roadBottom = textY - 14 * u
	local roadTop = roadBottom - (if tall then 0.17 else 0.26) * h
	local road = self.road
	road.top, road.bottom = roadTop, roadBottom
	road.far = roadTop + (roadBottom - roadTop) * 0.4
	road.near = roadTop + (roadBottom - roadTop) * 0.9
	road.dash = roadTop + (roadBottom - roadTop) * 0.6
	road.carScale = math.min(h / 720, w / 1280 * 1.3) * CAR_SCALE
	p.road.Position = UDim2.fromOffset(0, roadTop)
	p.road.Size = UDim2.fromOffset(w, roadBottom - roadTop)
	p.kerbShade.Position = UDim2.fromOffset(0, roadTop)
	p.kerbShade.Size = UDim2.fromOffset(w, 0.03 * h)
	local lineH = math.max(2, 0.005 * h)
	p.edges[1].Position = UDim2.fromOffset(-4, roadTop + 0.012 * h)
	p.edges[2].Position = UDim2.fromOffset(-4, roadBottom - 0.014 * h)
	for _, e in p.edges do
		e.Size = UDim2.fromOffset(w + 8, lineH)
	end
	p.walk.Position = UDim2.fromOffset(0, roadBottom)
	p.walk.Size = UDim2.fromOffset(w, h - roadBottom)
	-- Dashes, enough to cover the screen as they scroll.
	local dashGap = 0.21 * h
	while #p.dashes < math.ceil(w / dashGap) + 2 do
		local d = new("Frame", { Name = "Dash", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#ffd21f"), ZIndex = 7, Parent = self.root })
		round(d, UDim.new(0, 4))
		table.insert(p.dashes, d)
	end
	for _, d in p.dashes do
		d.Size = UDim2.fromOffset(0.075 * h, math.max(3, 0.01 * h))
	end
	-- Main Street stands on the road's far edge; the skyline rises behind it, hazy at its foot.
	local streetH = (if tall then 0.18 else 0.28) * h
	p.street.Position = UDim2.fromOffset(0, roadTop - streetH + 0.006 * h)
	self:_strip("street", p.street, streetH, w)
	local skyH = (if tall then 0.25 else 0.38) * h
	local skyTop = roadTop - 0.035 * h - skyH
	p.skyline.Position = UDim2.fromOffset(0, skyTop)
	self:_strip("skyline", p.skyline, skyH, w)
	p.haze.Position = UDim2.fromOffset(0, skyTop + skyH * 0.45)
	p.haze.Size = UDim2.fromOffset(w, skyH * 0.6)
	p.sun.Size = UDim2.fromOffset(1.1 * h, 1.1 * h)
	p.sun.Position = UDim2.fromOffset(0.8 * w - 0.55 * h, -0.45 * h)
	p.sunCore.Size = UDim2.fromOffset(0.3 * h, 0.3 * h)
	p.sunCore.Position = UDim2.fromOffset(0.8 * w - 0.15 * h, -0.05 * h)
	for _, c in self.clouds do
		local s = c.size * h * 0.15
		c.group.Size = UDim2.fromOffset(s * 2.4, s * 1.3)
		for b, blob in c.blobs do
			local spot = ({ { 0, 0.1, 1.3, 0.8 }, { 0.55, -0.15, 1.05, 0.65 }, { 1.0, 0.1, 1.2, 0.72 }, { 0.45, 0.25, 1.45, 0.85 } })[b]
			blob.Position = UDim2.fromOffset(spot[1] * s, spot[2] * s)
			blob.Size = UDim2.fromOffset(spot[3] * s, spot[4] * s)
		end
	end
	for _, f in self.flakes do
		local size = (3 + 9 * f.depth ^ 2) * u
		f.label.Size = UDim2.fromOffset(size, size)
	end

	-- The cars' sizes on this screen.
	local function size(c: Car, s: number)
		c.scale = s
		local cw, ch = c.info.car[3] * s, c.info.car[4] * s
		c.root.Size = UDim2.fromOffset(cw, ch)
		c.body.Size = UDim2.fromOffset(cw, ch)
		for i, wl in c.wheels do
			local wi = c.info.wheels[i]
			wl.Position = UDim2.fromOffset(wi.cx * s, wi.cy * s)
			wl.Size = UDim2.fromOffset(wi.rect[3] * s, wi.rect[4] * s)
		end
		-- Two shadows: a wide soft one, and a tight dark one where the tyres meet the road.
		local ground = (c.info.wheels[1].cy + c.info.r) * s
		c.shadow.Size = UDim2.fromOffset(cw * 1.08, 0.16 * ch)
		c.shadow.Position = UDim2.fromOffset(-0.04 * cw, ground - 0.08 * ch)
		c.contact.Size = UDim2.fromOffset(cw * 0.92, 0.07 * ch)
		c.contact.Position = UDim2.fromOffset(0.04 * cw, ground - 0.035 * ch)
	end
	for _, c in self.traffic do
		size(c, road.carScale * 0.7) -- smaller: further away
		if c.x <= 4 then
			c.x *= w
		end
	end
	if self.player then
		size(self.player, road.carScale)
	end

	-- The event strip: right under the wordmark, as wide as it and on the centre line; the icon and
	-- name start at its left end, the countdown ends at its right end, all on its middle line.
	local sh = 34 * u
	local sw = wmw * WORDMARK_INK -- as wide as the logo's letters, outline included
	self.cardU = u
	self.eventY = m + wmh + 6 * u
	p.event.Position = UDim2.fromOffset(cx - sw / 2, self.eventY)
	p.event.Size = UDim2.fromOffset(sw, sh)
	local pad = sh * 0.45
	local es = 18 * u
	local timeW = 96 * u
	-- The icon is drawn cut tight to its shape (SplashImages.events), so a box on the strip's middle
	-- line puts the shape's middle level with the middle of the title's capitals (Kegan,
	-- 2026-12-26: "centered with the C in car meet"); its width follows its shape.
	self.iconBox = { x = pad, slot = 1.5 * es, h = 1.2 * es, sh = sh }
	self:_placeIcon()
	local nx = pad + 1.5 * es + 6 * u
	-- (Luckiest Guy's capitals sit high in their box: down a fifth of the size puts them on the middle.)
	local drop = 0.2 * es
	p.eventName.TextSize = es
	p.eventName.Position = UDim2.fromOffset(nx, drop)
	p.eventName.Size = UDim2.fromOffset(sw - nx - pad - timeW - 8 * u, sh)
	p.eventTime.TextSize = es
	p.eventTime.Position = UDim2.fromOffset(sw - pad - timeW, drop)
	p.eventTime.Size = UDim2.fromOffset(timeW, sh)

	-- Friends playing: left end of the top row, their middle on the row's line; hidden on a tall
	-- screen or if they'd run under the wordmark.
	local head = 48 * u
	local n = math.min(#self.friends, 3)
	local headsW = if n > 0 then head + (n - 1) * head * 0.7 else 0
	local textW = 160 * u
	local fw = headsW + 10 * u + textW
	p.friends.Position = UDim2.fromOffset(left, rowMid - head / 2)
	p.friends.Size = UDim2.fromOffset(fw, head)
	for i, hd in p.heads do
		hd.Size = UDim2.fromOffset(head, head)
		hd.Position = UDim2.fromOffset((i - 1) * head * 0.7, 0)
	end
	p.friendsText.Position = UDim2.fromOffset(headsW + 10 * u, 0.2 * 19 * u) -- (Luckiest Guy sits high)
	p.friendsText.Size = UDim2.fromOffset(textW, head)
	p.friendsText.TextSize = 19 * u
	p.friends.Visible = n > 0 and not tall and left + fw < cx - wmw / 2 - 12 * u
end

-- Shared.HubEvents, once it has arrived (ReplicatedFirst runs before ReplicatedStorage is in).
function LoadingScreen._hubEvents(self: LoadingScreen): any?
	if self.hub then
		return self.hub
	end
	local rs = game:GetService("ReplicatedStorage")
	local shared = rs:FindFirstChild("Shared")
	local mod = shared and shared:FindFirstChild("HubEvents")
	if mod and mod:IsA("ModuleScript") then
		local ok, m = pcall(require, mod)
		if ok then
			self.hub = m
		end
	end
	return self.hub
end

-- The event card's words for now: the event on or coming up next, and when.
function LoadingScreen._event(self: LoadingScreen)
	local p = self.parts
	local hub = self:_hubEvents()
	if not hub then
		p.event.Visible = false
		return
	end
	local now = if self.opts.now then self.opts.now() else os.time()
	local st = hub.state(now)
	local id = if st.phase == "live" then st.id else st.nextId
	local k = hub.get(id)
	if not k then
		p.event.Visible = false
		return
	end
	local name, emoji = k.name, k.emoji
	if id == "snow" then
		name, emoji = hub.fight(Images.SEASON)
	end
	local icon = if id == "snow" and emoji ~= "❄️" then "balloon" else id
	if self.icon ~= icon then
		self.icon = icon
		self:_placeIcon()
	end
	p.eventName.Text = name
	p.eventTime.Text = if st.phase == "live" then "On now!" else `in {hub.clock(st.nextAt - now)}`
	p.eventTime.TextColor3 = if st.phase == "live" then Color3.fromHex("#4ade80") else Color3.fromHex("#ffd21f")
	p.event.Visible = true
end

-- The event icon's piece of the sheet and its box: as tall as the title's size (or as wide as its
-- slot), on the strip's middle line, in the middle of its slot at the strip's padding.
function LoadingScreen._placeIcon(self: LoadingScreen)
	local p = self.parts
	local box = self.iconBox
	local ev = Images.events
	local r = ev and self.icon and ev.icons[self.icon]
	if not (box and r) then
		p.eventIcon.Visible = false
		return
	end
	p.eventIcon.Visible = true
	p.eventIcon.ImageRectOffset = Vector2.new(r[1], r[2])
	p.eventIcon.ImageRectSize = Vector2.new(r[3], r[4])
	local h = box.h
	local w = h * r[3] / r[4]
	if w > box.slot then -- (a wide one, the car: no wider than its slot)
		w = box.slot
		h = w * r[4] / r[3]
	end
	p.eventIcon.Size = UDim2.fromOffset(w, h)
	p.eventIcon.Position = UDim2.fromOffset(box.x + (box.slot - w) / 2, (box.sh - h) / 2)
end

-- Pictures fade in as they arrive (towards `target`, or fully shown).
function LoadingScreen._show(self: LoadingScreen, image: ImageLabel, dt: number, target: number?): number
	if self.fading then
		return image.ImageTransparency -- finish's fade has it
	end
	local want = if self:_loaded(image) then target or 0 else HIDDEN
	image.ImageTransparency += (want - image.ImageTransparency) * math.min(1, dt * 5)
	return image.ImageTransparency
end

-- One frame: lays out (when the screen size changed) and moves everything.
function LoadingScreen.step(self: LoadingScreen, dt: number)
	dt = math.min(dt, 0.1) -- a long hitch shouldn't fling things across the screen
	self.clock += dt
	local t = self.clock
	local p = self.parts
	local size = self.opts.size or self.gui.AbsoluteSize
	local w, h = size.X, size.Y
	if w <= 0 or h <= 0 then
		local cam = workspace.CurrentCamera
		w, h = if cam then cam.ViewportSize.X else 1280, if cam then cam.ViewportSize.Y else 800
	end
	if w ~= self.w or h ~= self.h or not self.laid then
		self:_layout(w, h)
	end
	local u = self.u
	local road = self.road

	-- The world goes by: faster once the car speeds off at the end.
	local go = if self.goSince then clamp((t - self.goSince) / GO_S, 0, 1) else 0
	self.boost = 1 + 3 * go * go
	local v = SPEED * h * self.boost
	self.scroll += v * dt
	local sc = self.scroll

	-- Sky: the clouds drift, the sun glows.
	self:_show(p.sun, dt, 0.35)
	self:_show(p.sunCore, dt, 0)
	local span = w * 1.6
	for _, c in self.clouds do
		local x = ((c.x * span - (sc * CLOUD_SPEED + t * 6 * u) * c.size) % span) - 0.3 * w
		c.group.Position = UDim2.fromOffset(x, c.y * h)
		for _, b in c.blobs do
			self:_show(b, dt, 0.08)
		end
	end
	-- The skyline and the street, each its own speed.
	for key, speed in { skyline = SKYLINE_SPEED, street = STREET_SPEED } do
		local strip = self.strips[key]
		if strip then
			local off = (sc * speed) % strip.width
			for i, copy in strip.copies do
				copy.Position = UDim2.fromOffset(math.floor(-off + (i - 1) * strip.width), 0)
				for _, label in copy:GetChildren() do
					if label:IsA("ImageLabel") then
						self:_show(label, dt)
					end
				end
			end
		end
	end
	-- The road's dashes.
	local dashGap = 0.21 * h
	for i, d in p.dashes do
		d.Position = UDim2.fromOffset(-(sc % dashGap) + (i - 2) * dashGap, road.dash)
	end

	-- Traffic in the far lane: slower than us, so we overtake it; round again from the right once
	-- it's gone off the left. A car only comes on once its picture is in.
	for _, c in self.traffic do
		local cw = c.info.car[3] * c.scale
		local loaded = self:_loaded(c.car)
		c.x -= (v - c.speed * SPEED * h) * dt
		if c.x < -cw - 40 then
			c.x += w + cw + 0.9 * w
		end
		if not c.shown and loaded and c.x > w then
			c.shown = true
		end
		local vis = c.shown and loaded
		if not self.fading then
			for _, img in { c.car, c.paint, table.unpack(c.wheels) } do
				img.ImageTransparency = if vis then 0 else self:_hidden(img)
			end
			c.shadow.ImageTransparency = if vis and self:_loaded(c.shadow) then 0.6 else self:_hidden(c.shadow)
			c.contact.ImageTransparency = if vis and self:_loaded(c.contact) then 0.45 else self:_hidden(c.contact)
		end
		c.root.Position = UDim2.fromOffset(c.x, road.far - (c.info.wheels[1].cy + c.info.r) * c.scale)
		c.spin += c.speed * SPEED * h * dt / (c.info.r * c.scale)
		for _, wl in c.wheels do
			wl.Rotation = math.deg(c.spin) % 360
		end
	end

	-- The player's car.
	local car = self.player
	if car then
		local loaded = self:_loaded(car.car)
		if loaded and not self.carSince then
			self.carSince = t
		end
		local s = car.scale
		local cw = car.info.car[3] * s
		-- It drives in from the left (1.1 s, easing to a stop) once its picture is in, then holds
		-- its spot with a slow, small surge back and forth, and speeds off to the right at the end.
		-- Its spot: centred on the screen's middle line, under the wordmark and over the bar, with a
		-- slow, small surge either way.
		local spot = w / 2 - cw / 2 + (math.sin(t * 0.55) * 0.6 + math.sin(t * 0.23 + 2) * 0.4) * 8 * u
		local x = -cw - 40
		local arrive = 0
		if self.carSince then
			arrive = clamp((t - self.carSince) / 1.1, 0, 1)
			x = x + (spot - x) * (1 - (1 - arrive) ^ 3)
		end
		if self.goSince then
			x += go ^ 2.2 * w * 1.2
		end
		local moved = if self.lastX then (x - self.lastX) / math.max(dt, 1e-3) else 0
		self.lastX = x
		-- The body rides a spring over the road's small bumps, and leans back as it pulls away.
		local bump = wander(t * 3.1) * 1.2 * u
		self.liftV += (90 * (bump - self.lift) - 11 * self.liftV) * dt
		self.lift += self.liftV * dt
		local launch = if self.goSince then -1.2 * clamp((t - self.goSince) / 0.3, 0, 1) * (1 - clamp(t - self.goSince - 0.5, 0, 1)) else 0
		local leanTo = wander(t * 2.3 + 5) * 0.35 + launch + (if arrive < 1 and self.carSince then (1 - arrive) * 0.9 else 0)
		self.leanV += (70 * (leanTo - self.lean) - 9 * self.leanV) * dt
		self.lean += self.leanV * dt
		local groundY = road.near - (car.info.wheels[1].cy + car.info.r) * s
		car.root.Position = UDim2.fromOffset(x, groundY)
		car.body.Position = UDim2.fromOffset(0, self.lift)
		car.body.Rotation = self.lean
		-- The wheels turn with the ground going by under them.
		car.spin += (v + moved) * dt / (car.info.r * s)
		for _, wl in car.wheels do
			wl.Rotation = math.deg(car.spin) % 360
		end
		if not self.fading then
			local shown = if self.carSince then 0 else self:_hidden(car.car)
			for _, img in { car.car, car.paint, table.unpack(car.wheels) } do
				img.ImageTransparency = shown
			end
			car.shadow.ImageTransparency = if self.carSince and self:_loaded(car.shadow) then 0.55 else self:_hidden(car.shadow)
			car.contact.ImageTransparency = if self.carSince and self:_loaded(car.contact) then 0.35 else self:_hidden(car.contact)
		end
		-- Exhaust: soft puffs from the tailpipe, left behind as it drives.
		if self.carSince and not self.fading then
			self.puffClock += dt
			local every = 0.16 / self.boost
			while self.puffClock > every do
				self.puffClock -= every
				for _, puff in self.puffs do
					if puff.age > 0.9 then
						puff.age = 0
						puff.x = x + 6 * s
						puff.y = groundY + (car.info.car[4] - 58) * s + self.lift
						break
					end
				end
			end
		end
	end
	local glowIn = self:_loaded(p.sun)
	for _, puff in self.puffs do
		puff.age += dt
		local alive = puff.age < 0.9 and glowIn
		puff.label.Visible = alive
		if alive and not self.fading then
			puff.x -= v * 0.55 * dt
			puff.y -= 14 * u * dt
			local sz = (34 + 150 * puff.age) * road.carScale / CAR_SCALE
			puff.label.Position = UDim2.fromOffset(puff.x - sz / 2, puff.y - sz / 2)
			puff.label.Size = UDim2.fromOffset(sz, sz)
			puff.label.ImageTransparency = 1 - 0.2 * math.min(1, puff.age * 6) * (1 - puff.age / 0.9) ^ 1.5
		end
	end
	-- Snow drifts down and back past us, the nearer flakes quicker; it comes in with the glow.
	for _, f in self.flakes do
		f.y += f.fall * dt
		f.x -= (v * (0.1 + 0.5 * f.depth) + 10 * u) * dt / w
		if f.y > 1.03 then
			f.y -= 1.06
			f.x = self.rng:NextNumber(0, 1.3)
		end
		if f.x < -0.03 then
			f.x += 1.06
		end
		f.label.Position = UDim2.fromOffset(f.x * w + math.sin(t * f.sway + f.phase) * 7 * u, f.y * h)
		if not self.fading then
			f.label.ImageTransparency = if glowIn then 0.15 + 0.35 * f.depth else HIDDEN
		end
	end

	-- The wordmark settles in (0.7 s), the cards rise in after it.
	local pop = clamp(t / 0.7, 0, 1)
	local popScale = 0.85 + 0.15 * bezier(0.2, 1.4, 0.4, 1, pop)
	p.wordmarkScale.Scale = popScale
	p.titleScale.Scale = popScale
	if self.fading then
		return
	end
	local markIn = self:_show(p.wordmark, dt, 1 - pop) < 0.95
	p.title.TextTransparency = if markIn then 1 else 1 - pop
	p.titleStroke.Transparency = p.title.TextTransparency
	local rise = 1 - (1 - clamp((t - 0.3) / 0.6, 0, 1)) ^ 2
	self:_event()
	self:_show(p.eventIcon, dt, 1 - rise)
	local dy = 10 * self.u * (1 - rise)
	p.event.Position = UDim2.fromOffset(p.event.Position.X.Offset, self.eventY + dy)
	p.event.BackgroundTransparency = 1 - 0.95 * rise
	p.eventStroke.Transparency = 1 - 0.3 * rise
	for _, d in p.event:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextTransparency = 1 - rise
		elseif d:IsA("UIStroke") and d ~= p.eventStroke then
			d.Transparency = 1 - rise
		end
	end
	p.friendsText.TextTransparency = 1 - rise

	-- The bar fills (easing towards the progress); a soft shine glides along the fill.
	-- (Quicker once it's done, so it reads full before the car speeds off.)
	self.shownProgress += (self.progress - self.shownProgress) * math.min(1, dt * (if self.progress >= 1 then 10 else 4))
	local barW = p.bar.Size.X.Offset
	local barH = p.bar.Size.Y.Offset
	local fillW = math.max(barH, barW * self.shownProgress)
	p.fill.Size = UDim2.fromOffset(fillW, barH)
	p.glint.Position = UDim2.new(0, ((t * 0.7) % 1.6 - 0.3) * barW - barH * 2, 0, 0)
	p.percent.Text = `{math.floor(self.shownProgress * 100 + 0.5)}%`
end

-- The game is ready: the bar fills, the car speeds off to the right and the screen fades away.
-- Returns once it's gone.
function LoadingScreen.finish(self: LoadingScreen)
	-- (Everything's ready by now, so this is all waiting: under a second, the car already going as
	-- the bar fills, and off the screen as it fades.)
	self:set("Let's go!", 1)
	if self.carSince then
		self.goSince = self.clock
		task.wait(0.5)
	else
		task.wait(0.15)
	end
	self.fading = true
	local fade = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(self.scale, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Scale = 1.03 }):Play()
	for _, d in self.gui:GetDescendants() do
		if d:IsA("GuiObject") then
			TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
		end
		if d:IsA("TextLabel") then
			TweenService:Create(d, fade, { TextTransparency = 1 }):Play()
		end
		if d:IsA("ImageLabel") then
			TweenService:Create(d, fade, { ImageTransparency = 1 }):Play()
		end
		if d:IsA("UIStroke") then
			TweenService:Create(d, fade, { Transparency = 1 }):Play()
		end
	end
	task.wait(0.4)
	self.gui:Destroy()
end

return LoadingScreen
