--!strict
-- The loading screen: a snowy avenue in Velora with the player's own race car, in their paint, in
-- the middle of it, drawn from the game's real models (Kegan, 2027-01-02: the side-on street before
-- it looked "vibe coded"; he picked this design). The view eases slowly in and out, and in winter
-- snow drifts past. Over it: the "Cartopia" wordmark, the friends already playing, and along the
-- bottom one bar with what's loading over its left end and the next Hub event (Shared.HubEvents)
-- with a live countdown over its right end. When the game is ready the view moves in and fades.
--
-- The street is one picture per season, in tiles, and each car is a cut-out of itself standing in
-- that street with its shadow and reflection (tools/splash/art/street, tools/splash/build.mjs:
-- SplashImages). Until they have downloaded a plain sky and road wait in front of them.

local TweenService = game:GetService("TweenService")

local Images = require(script.Parent:WaitForChild("SplashImages")) :: any

local LoadingScreen = {}
LoadingScreen.__index = LoadingScreen

local INK = Color3.fromHex("#14213d")
local GOLD = Color3.fromHex("#ffc81a")
local LIVE = Color3.fromHex("#4ade80")
-- How see-through a picture waits before it's in. Never fully: Roblox doesn't load one that is, so
-- it never counted as loaded and never showed (seen in Studio, 2026-12-26).
local HIDDEN = 0.99
local FONT = Font.fromEnum(Enum.Font.LuckiestGuy)
local WORDMARK_AR = 1150 / 4070 -- height over width of the wordmark's picture
-- In the street's picture (shares of it): where the avenue vanishes, which the view moves towards,
-- and how far down the car's tyres stand.
local VANISH = Vector2.new(0.5, 0.53)
local TYRES = 0.79
-- The view's slow move: how much closer it gets, and how long there and back takes.
local ZOOM, ZOOM_S = 0.07, 44
local GO_S = 0.7 -- seconds the last move in takes once the game is ready
local CAR_WAIT = 1.5 -- how long the street waits for the car's picture, so they appear together
local FLAKES = 60
-- How big each row of parked cars is drawn against the nearest: they stand 30, 52 and 74 studs down
-- the avenue, and the camera 45 before it.
local KERB = { 1, 75 / 97, 75 / 119 }
-- Luckiest Guy's letter widths (2048ths of the text size) from the space to "z", from
-- tools/check/fontmetrics.json: the event's words are laid out from the right without waiting for
-- Roblox to measure them.
local WIDTHS = { 400, 572, 982, 1242, 894, 1484, 1290, 476, 797, 782, 1110, 933, 456, 783, 454, 1034, 1296, 795, 1043, 1081, 1104, 1087, 1174, 1036, 1170, 1137, 508, 506, 932, 800, 932, 1135, 1361, 1282, 1217, 1054, 1193, 981, 998, 1283, 1282, 609, 1044, 1258, 926, 1619, 1441, 1306, 1220, 1415, 1241, 1087, 1112, 1276, 1255, 1859, 1205, 1243, 997, 749, 1035, 748, 994, 618, 580, 1282, 1217, 1050, 1195, 1181, 999, 1285, 1282, 603, 1044, 1234, 924, 1839, 1335, 1306, 1222, 1415, 1241, 1089, 1116, 1252, 1258, 1863, 1218, 1240, 1015 }

-- How bright the headlights are, secs after the game is ready: a blink, then on for good. Each
-- comes up quickly and goes down a little slower, as a bulb does.
local function flash(secs: number): number
	local function blink(from: number, to: number): number
		return math.clamp((secs - from) / 0.05, 0, 1) * (1 - math.clamp((secs - to) / 0.08, 0, 1))
	end
	return math.max(blink(0.03, 0.14), blink(0.25, math.huge))
end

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

-- How wide words are in the title font at a text size.
local function wordsWidth(text: string, size: number): number
	local sum = 0
	for i = 1, #text do
		sum += WIDTHS[string.byte(text, i) - 31] or 1200
	end
	return sum / 2048 * size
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
	-- A random number generator, for previews (the snow). Defaults to a new one.
	random: Random?,
	-- The day (month and day of the month), for previews: the street is dressed up for some.
	-- Defaults to today's here.
	day: { month: number, day: number }?,
}

-- The player's car in the street: itself (with its shadow and its reflection on the road), and its
-- paint over it, which is drawn white and tinted.
type Car = { id: string, root: Frame, base: ImageLabel, paint: ImageLabel, lamps: ImageLabel?, since: number? }
-- Another of their cars, parked at the kerb: its base and its paint.
type Parked = { id: string, base: ImageLabel, paint: ImageLabel }
type Flake = { label: ImageLabel, x: number, y: number, fall: number, depth: number, sway: number, phase: number }

export type LoadingScreen = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		probe: ScreenGui,
		root: Frame,
		parts: { [string]: any },
		opts: Options,
		rng: Random,
		model: string?,
		paint: Color3,
		progress: number,
		shownProgress: number,
		text: string,
		clock: number,
		goSince: number?,
		w: number,
		h: number,
		u: number,
		-- the bar's inset, the words' line over it and what the event line was last laid out for
		inset: number,
		words: { right: number, y: number, h: number, size: number },
		eventShown: string?,
		laid: boolean,
		fading: boolean,
		friends: { Friend },
		hub: any?,
		-- Each picture's content string: whether it has downloaded (false while it's on its way),
		-- and the ones that are surely images.
		fetched: { [string]: boolean },
		sure: { [string]: boolean },
		tiles: { ImageLabel },
		-- which street they show ("scene", or a holiday's), and its tiles in SplashImages
		street: string,
		drawn: { any },
		-- when the street's tiles were all in, and when it began to show
		streetIn: number?,
		shownSince: number?,
		player: Car?,
		-- the car before it, until the new one's picture is in
		last: Car?,
		parked: { Parked },
		flakes: { Flake },
		-- the street's picture on this screen at its widest view: its size and its left top corner
		view: { x: number, y: number, w: number, h: number },
	},
	LoadingScreen
))

-- The street's tiles for a day: dressed up for Halloween (from a fortnight before) and for the whole
-- of December, each only over the season it was drawn for.
local function tilesFor(day: { month: number, day: number }): (string, { any })
	local name = nil
	if day.month == 10 and day.day >= 17 then
		name = "halloween"
	elseif day.month == 12 then
		name = "december"
	end
	local dressed = name and (Images.holidays or {})[name]
	if dressed and dressed.season == Images.SEASON then
		return name :: string, dressed.tiles
	end
	return "scene", Images.scene.tiles
end

local function today(): { month: number, day: number }
	local now = DateTime.now():ToLocalTime() :: any
	return { month = now.Month, day = now.Day }
end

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
	local p: { [string]: any } = {}

	-- The street and the car in it, moved and sized together (step).
	p.scene = new("Frame", { Name = "Street", BackgroundTransparency = 1, ZIndex = 1, Parent = root })
	local tiles = {}
	local street, drawn = tilesFor(options.day or today())
	for i, t in drawn do
		-- (At the back of the pile, in order, each lying a little over the one before.)
		tiles[i] = picture({ Name = `Tile{i}`, Position = UDim2.fromScale(t.x, t.y), Size = UDim2.fromScale(t.w, t.h), ZIndex = 1, Parent = p.scene })
	end
	p.kerb = new("Frame", { Name = "Kerb", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = p.scene })
	p.carLayer = new("Frame", { Name = "Player", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = p.scene })
	-- What shows until the street is in: the same sky and road, with nothing on them.
	p.cover = new("Frame", { Name = "Cover", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = root })
	gradient(p.cover, { { 0, "#4a9fe8" }, { 0.3, "#8ac6f4" }, { 0.5, "#d3e8f9" }, { 0.62, "#a9b3c4" }, { 0.75, "#5d6475" }, { 1, "#434857" } })
	p.snow = new("Frame", { Name = "Snow", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4, Parent = root })
	-- The road darkens towards the bottom of the screen, behind the words and the bar.
	p.shade = new("Frame", { Name = "Shade", BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = root })
	gradient(p.shade, { { 0, "#0c1220" }, { 1, "#0c1220" } }, { { 0, 1 }, { 0.5, 0.72 }, { 1, 0.28 } })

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

	-- Along the bottom: the bar, what's loading over its left end, the next Hub event over its right.
	p.label = outlined({ Name = "Label", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 40, Parent = root })
	p.eventIcon = picture({ Name = "EventIcon", ScaleType = Enum.ScaleType.Fit, Visible = false, ZIndex = 41, Parent = root })
	p.eventName = outlined({ Name = "EventName", TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 40, Parent = root })
	p.eventTime = outlined({ Name = "EventTime", TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 40, Parent = root })
	p.bar = new("Frame", { Name = "Bar", BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 41, Parent = root })
	round(p.bar)
	p.fill = new("Frame", { Name = "Fill", BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 42, Parent = p.bar })
	round(p.fill)

	local self = setmetatable({
		gui = gui,
		probe = probe,
		root = root :: any,
		parts = p,
		opts = options,
		rng = options.random or Random.new(),
		model = nil,
		paint = Color3.fromHex("#d32f2f"),
		progress = 0.04,
		shownProgress = 0.04,
		text = "Loading your town",
		clock = 0,
		goSince = nil,
		w = 0,
		h = 0,
		u = 1,
		inset = 2,
		words = { right = 0, y = 0, h = 0, size = 1 },
		eventShown = nil,
		laid = false,
		fading = false,
		friends = {},
		hub = options.hubEvents,
		fetched = {},
		sure = {},
		tiles = tiles,
		street = street,
		drawn = drawn,
		parked = {},
		streetIn = nil,
		shownSince = nil,
		player = nil,
		last = nil,
		flakes = {},
		view = { x = 0, y = 0, w = 0, h = 0 },
	}, LoadingScreen)
	if Images.SEASON == "winter" then
		-- Soft snowflakes: most far off and small, a few near ones bigger and quicker.
		for i = 1, FLAKES do
			local depth = self.rng:NextNumber(0, 1)
			local label = picture({ Name = `Flake{i}`, ZIndex = 4, Parent = p.snow })
			table.insert(self.flakes, { label = label, x = self.rng:NextNumber(0, 1), y = self.rng:NextNumber(0, 1), fall = 0.05 + 0.09 * depth, depth = depth, sway = self.rng:NextNumber(0.5, 1.1), phase = self.rng:NextNumber(0, 6) })
		end
	end
	self:set(self.text, self.progress)
	self:refreshImages()
	gui.Parent = parent
	probe.Parent = parent
	gui.Destroying:Connect(function()
		probe:Destroy()
	end)
	return self
end

-- One piece of a car's sheet, where it lies in the street's picture.
local function piece(name: string, info: any, z: number, parent: Instance): ImageLabel
	local rect, at = info.rect, info.at
	return picture({
		Name = name,
		Position = UDim2.fromScale(at[1], at[2]),
		Size = UDim2.fromScale(at[3], at[4]),
		ImageRectOffset = Vector2.new(rect[1], rect[2]),
		ImageRectSize = Vector2.new(rect[3], rect[4]),
		ZIndex = z,
		Parent = parent,
	})
end

-- The player's car: its two layers, hidden until its picture has loaded, and its headlights' light.
function LoadingScreen._car(self: LoadingScreen, id: string, paint: Color3): Car
	local info = Images.cars[id]
	local root = new("Frame", { Name = id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = self.parts.carLayer })
	local base = piece("Car", info.base, 2, root)
	local coat = piece("Paint", info.paint, 3, root)
	coat.ImageColor3 = paint
	local more = (Images.more or {})[id]
	return { id = id, root = root, base = base, paint = coat, lamps = if more and more.lamps then piece("Lamps", more.lamps, 4, root) else nil, since = nil }
end

-- The player's other cars, parked along both kerbs behind the one they race, nearest first (left,
-- right, left, right...). Each fades in once its picture is in; nothing waits for them.
function LoadingScreen.setGarage(self: LoadingScreen, cars: { { model: string, paint: string? } })
	for _, c in self.parked do
		c.base:Destroy()
		c.paint:Destroy()
	end
	self.parked = {}
	for _, c in cars do
		local more = (Images.more or {})[c.model]
		local n = #self.parked
		local away = KERB[n // 2 + 1]
		if not away then
			break
		end
		if more and c.model ~= self.model then
			-- (Further along the kerb is the same picture, smaller towards the vanishing point.)
			local slot = self.parts.kerb:FindFirstChild(`Row{n // 2 + 1}`)
				or new("Frame", {
					Name = `Row{n // 2 + 1}`,
					Size = UDim2.fromScale(away, away),
					Position = UDim2.fromScale(VANISH.X * (1 - away), VANISH.Y * (1 - away)),
					BackgroundTransparency = 1,
					ZIndex = #KERB - n // 2,
					Parent = self.parts.kerb,
				})
			local side = if n % 2 == 0 then "L" else "R"
			local p: Parked = { id = c.model, base = piece(c.model, more[`{side}base`], 1, slot), paint = piece(`{c.model}Paint`, more[`{side}paint`], 2, slot) }
			if c.paint and string.match(c.paint, "^#%x%x%x%x%x%x$") then
				p.paint.ImageColor3 = Color3.fromHex(c.paint)
			end
			table.insert(self.parked, p)
		end
	end
	self:refreshImages()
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
	local id = Images.cars[c.id].sheet or 0
	local key = `car-{c.id}`
	self:_set(c.base, id, key)
	self:_set(c.paint, id, key)
	if c.lamps then
		self:_set(c.lamps, Images.more[c.id].sheet or 0, `more-{c.id}`)
	end
end

-- Points every picture at its image (again, after the server finds an image's own id).
function LoadingScreen.refreshImages(self: LoadingScreen)
	local p = self.parts
	self:_set(p.wordmark, Images.wordmark or 0, "wordmark")
	self:_set(p.eventIcon, (Images.events or {}).id or 0, "events")
	for i, label in self.tiles do
		self:_set(label, self.drawn[i].id, `{self.street}-t{i}`)
	end
	if self.player then
		self:_setCar(self.player)
	end
	if self.last then
		self:_setCar(self.last)
	end
	for _, c in self.parked do
		local id, key = Images.more[c.id].sheet or 0, `more-{c.id}`
		self:_set(c.base, id, key)
		self:_set(c.paint, id, key)
	end
	for _, f in self.flakes do
		self:_set(f.label, Images.glow or 0, "glow")
	end
end

-- Every image the screen shows first, for ContentProvider:PreloadAsync.
function LoadingScreen.images(self: LoadingScreen): { Instance }
	local list: { Instance } = { self.parts.wordmark }
	for _, label in self.tiles do
		table.insert(list, label)
	end
	if self.player then
		table.insert(list, self.player.base)
	end
	return list
end

-- Kept for Loading.client: the street is always drawn by day.
function LoadingScreen.setTime(_self: LoadingScreen, _tod: string) end

-- The player's race car (a CARS id) and its paint. A car without a picture shows as the Hot Shot.
function LoadingScreen.setCar(self: LoadingScreen, model: string?, paint: string?)
	if not (model and Images.cars[model]) then
		model = "hotshot"
	end
	if paint and string.match(paint, "^#%x%x%x%x%x%x$") then
		self.paint = Color3.fromHex(paint)
	end
	if model ~= self.model and Images.cars[model :: string] then
		self.model = model
		-- (The one that's there stays until the new one's picture is in.)
		if self.last then
			self.last.root:Destroy()
		end
		self.last = self.player
		self.player = self:_car(model :: string, self.paint)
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

-- Lays everything out for a w by h screen. The street and the event are placed in step.
function LoadingScreen._layout(self: LoadingScreen, w: number, h: number)
	local p = self.parts
	local padL, padR = self:_safe(w)
	local tall = w < h
	local u = clamp(math.min(w / 1280, h / 720), 0.72, 1.6)
	self.u = u
	self.w, self.h = w, h
	self.laid = true
	-- One centre line down the middle: the wordmark, the car and the bar all sit on it (Kegan,
	-- 2026-12-26: "Alignment is key"). One margin all round, and the same one on both sides, clear
	-- of a phone's notch on either.
	local m = 32 * u
	local side = m + math.max(padL, padR)
	local cx = w / 2

	-- The street covers the screen. On a screen wider than it, what's cut off is mostly sky: the
	-- car's tyres always stand clear of the words along the bottom.
	local ar = Images.scene.h / Images.scene.w
	local sw = math.max(w, h / ar)
	local sh = sw * ar
	local top = clamp(TYRES * sh - 0.815 * h, 0, sh - h)
	self.view = { x = (w - sw) / 2, y = -top, w = sw, h = sh }

	local wmw = if tall then 0.8 * w else math.min(0.34 * w, 440 * u)
	local wmh = wmw * WORDMARK_AR
	local wmTop = 26 * u
	local rowMid = wmTop + wmh / 2
	for _, g in { p.wordmark, p.title } do
		g.Position = UDim2.fromOffset(cx, rowMid)
		g.Size = UDim2.fromOffset(wmw, wmh)
	end
	p.title.TextSize = math.floor(wmh * 0.75)

	-- The bottom row: the bar from margin to margin, the words on one line over its two ends.
	local fs = math.floor(24 * u + 0.5)
	local barW, barH = w - 2 * side, math.floor(12 * u + 0.5)
	local barY = h - m - barH
	p.bar.Position = UDim2.fromOffset(side, barY)
	p.bar.Size = UDim2.fromOffset(barW, barH)
	local inset = math.max(2, math.floor(3 * u + 0.5))
	self.inset = inset
	p.fill.Position = UDim2.fromOffset(inset, inset)
	local textH = math.floor(fs * 1.2)
	-- (Luckiest Guy's capitals sit high in their line: a fifth of the size down puts them on its middle.)
	local textY = barY - 7 * u - textH + 0.2 * fs
	self.words = { right = w - side, y = textY, h = textH, size = fs }
	p.label.TextSize = fs
	p.label.Position = UDim2.fromOffset(side, textY)
	p.label.Size = UDim2.fromOffset(barW * 0.45, textH)
	for _, l in { p.eventName, p.eventTime } do
		l.TextSize = fs
	end
	self.eventShown = nil
	local shadeH = math.floor(0.3 * h)
	p.shade.Position = UDim2.fromOffset(0, h - shadeH)
	p.shade.Size = UDim2.fromOffset(w, shadeH)

	for _, f in self.flakes do
		local size = (3 + 8 * f.depth ^ 4) * u
		f.label.Size = UDim2.fromOffset(size, size)
	end

	-- Friends playing: left end of the top row, their middle on the wordmark's; hidden on a tall
	-- screen or if they'd run under the wordmark.
	local head = 48 * u
	local n = math.min(#self.friends, 3)
	local headsW = if n > 0 then head + (n - 1) * head * 0.7 else 0
	local textW = 160 * u
	local fw = headsW + 10 * u + textW
	p.friends.Position = UDim2.fromOffset(side, rowMid - head / 2)
	p.friends.Size = UDim2.fromOffset(fw, head)
	for i, hd in p.heads do
		hd.Size = UDim2.fromOffset(head, head)
		hd.Position = UDim2.fromOffset((i - 1) * head * 0.7, 0)
	end
	p.friendsText.Position = UDim2.fromOffset(headsW + 10 * u, 0.2 * 19 * u) -- (Luckiest Guy sits high)
	p.friendsText.Size = UDim2.fromOffset(textW, head)
	p.friendsText.TextSize = 19 * u
	p.friends.Visible = n > 0 and not tall and side + fw < cx - wmw / 2 - 12 * u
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

-- The next Hub event over the bar's right end: its icon, its name and a live countdown.
function LoadingScreen._event(self: LoadingScreen)
	local p = self.parts
	local hub = self:_hubEvents()
	local st, k, id = nil, nil, nil
	if hub then
		local now = if self.opts.now then self.opts.now() else os.time()
		st = hub.state(now)
		id = if st.phase == "live" then st.id else st.nextId
		k = hub.get(id)
		if k then
			local name, emoji = k.name, k.emoji
			if id == "snow" then
				name, emoji = hub.fight(Images.SEASON)
				id = if emoji ~= "❄️" then "balloon" else id
			end
			p.eventName.Text = name
			p.eventTime.Text = if st.phase == "live" then "On now!" else `in {hub.clock(st.nextAt - now)}`
			p.eventTime.TextColor3 = if st.phase == "live" then LIVE else GOLD
		end
	end
	local on = k ~= nil
	p.eventName.Visible, p.eventTime.Visible = on, on
	if not on then
		p.eventIcon.Visible = false
		return
	end
	-- Laid out from the right end. The countdown's room is for its widest digits, so the name
	-- stands still while it ticks.
	local widest = string.gsub(p.eventTime.Text, "%d", "0")
	local shown = `{id}|{p.eventName.Text}|{widest}`
	if shown == self.eventShown then
		return
	end
	self.eventShown = shown
	local at = self.words
	local timeW = math.ceil(wordsWidth(widest, at.size))
	local nameW = math.ceil(wordsWidth(p.eventName.Text, at.size))
	local nameX = at.right - timeW - 0.45 * at.size - nameW
	p.eventTime.Position = UDim2.fromOffset(at.right - timeW - 2, at.y)
	p.eventTime.Size = UDim2.fromOffset(timeW + 2, at.h)
	p.eventName.Position = UDim2.fromOffset(nameX, at.y)
	p.eventName.Size = UDim2.fromOffset(nameW + 2, at.h)
	-- The icon is drawn cut tight to its shape (SplashImages.events), so its box's middle on the
	-- capitals' middle lines the two up (Kegan, 2026-12-26: level with the title's first letter).
	local r = Images.events and Images.events.icons[id]
	p.eventIcon.Visible = r ~= nil
	if r then
		p.eventIcon.ImageRectOffset = Vector2.new(r[1], r[2])
		p.eventIcon.ImageRectSize = Vector2.new(r[3], r[4])
		local ih = 1.05 * at.size
		local iw = ih * r[3] / r[4]
		if iw > 1.5 * at.size then -- (a wide one, the car)
			iw = 1.5 * at.size
			ih = iw * r[4] / r[3]
		end
		local middle = at.y + at.h / 2 - 0.2 * at.size
		p.eventIcon.Position = UDim2.fromOffset(nameX - 0.35 * at.size - iw, middle - ih / 2)
		p.eventIcon.Size = UDim2.fromOffset(iw, ih)
	end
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

	-- The view moves slowly in towards the end of the avenue and back out, for as long as it takes,
	-- and on in once the game is ready.
	local go = if self.goSince then clamp((t - self.goSince) / GO_S, 0, 1) else 0
	local zoom = 1 + ZOOM / 2 * (1 - math.cos(2 * math.pi * t / ZOOM_S)) + 0.08 * go * go
	local v = self.view
	p.scene.Size = UDim2.fromOffset(v.w * zoom, v.h * zoom)
	p.scene.Position = UDim2.fromOffset(v.x - (zoom - 1) * v.w * VANISH.X, v.y - (zoom - 1) * v.h * VANISH.Y)

	-- Ready: the headlights blink twice and stay on as the screen goes.
	local lamps = self.player and self.player.lamps
	if lamps and not self.fading then
		local on = if self.goSince then flash(t - self.goSince) else 0
		lamps.ImageTransparency = if on > 0 and self:_loaded(lamps) then 1 - on else HIDDEN
	end
	if self.shownSince then
		for _, c in self.parked do
			self:_show(c.base, dt)
			c.paint.ImageTransparency = c.base.ImageTransparency
		end
	end

	if not self.fading then
		-- The street shows once all of it is in, with the car if that's nearly in too.
		local car = self.player
		local carIn = car ~= nil and self:_loaded(car.base)
		if not self.streetIn then
			local all = true
			for _, label in self.tiles do
				all = all and self:_loaded(label)
			end
			if all then
				self.streetIn = t
				for _, label in self.tiles do
					label.ImageTransparency = 0
				end
			end
		end
		if self.streetIn and not self.shownSince and (carIn or t - self.streetIn > CAR_WAIT) then
			self.shownSince = t
		end
		if self.shownSince then
			p.cover.BackgroundTransparency = clamp((t - self.shownSince) / 0.5, 0, 1)
		end
		if car and carIn then
			-- (At once behind the cover; otherwise it fades in where it stands.)
			local since = car.since or (if self.shownSince and t > self.shownSince then t else t - 1)
			car.since = since
			local a = 1 - clamp((t - since) / 0.35, 0, 1)
			car.base.ImageTransparency = a
			car.paint.ImageTransparency = a
			if a == 0 and self.last then
				self.last.root:Destroy()
				self.last = nil
			end
		end
	end

	-- Snow drifts down, the nearer flakes quicker.
	for _, f in self.flakes do
		f.y += f.fall * dt
		f.x -= (0.006 + 0.02 * f.depth) * dt
		if f.y > 1.03 then
			f.y -= 1.06
			f.x = self.rng:NextNumber(0, 1.1)
		end
		if f.x < -0.03 then
			f.x += 1.06
		end
		f.label.Position = UDim2.fromOffset(f.x * w + math.sin(t * f.sway + f.phase) * 9 * u, f.y * h)
		self:_show(f.label, dt, 0.05 + 0.3 * f.depth)
	end

	-- The wordmark settles in (0.7 s), the words rise in after it.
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
	local hide = (1 - clamp((t - 0.2) / 0.5, 0, 1)) ^ 2
	self:_event()
	self:_show(p.eventIcon, dt, hide)
	for _, l in { p.eventName, p.eventTime, p.friendsText } do
		l.TextTransparency = hide
		l:FindFirstChildOfClass("UIStroke").Transparency = hide
	end

	-- The bar fills, easing towards the progress (quicker once it's done, so it reads full before
	-- the screen goes).
	self.shownProgress += (self.progress - self.shownProgress) * math.min(1, dt * (if self.progress >= 1 then 10 else 4))
	local inset = self.inset
	local fillH = p.bar.Size.Y.Offset - 2 * inset
	p.fill.Size = UDim2.fromOffset(math.max(fillH, (p.bar.Size.X.Offset - 2 * inset) * self.shownProgress), fillH)
end

-- The game is ready: the bar fills, the view moves in and the screen fades away. Returns once it's
-- gone. (The headlights blink in the 0.4 s before the fade: see flash.)
function LoadingScreen.finish(self: LoadingScreen)
	-- (Everything's ready by now, so this is all waiting: well under a second.)
	self:set("Let's go!", 1)
	self.goSince = self.clock
	task.wait(if self.shownSince then 0.4 else 0.15)
	self.fading = true
	local fade = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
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
