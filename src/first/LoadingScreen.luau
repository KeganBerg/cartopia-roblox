--!strict
-- The loading screen: the player's own race car in their paint, parked on a busy Main Street
-- (a render of the game's own buildings and cars, tools/splash/art), the "Cartopia" wordmark,
-- what's on next in the Hub (Shared.HubEvents: its name, a live countdown and where it is), the
-- friends already playing, and the loading bar. Every player sees it each time they join, so it
-- shows them a reason to stay: the next event, and who's here.
--
-- The pictures are uploaded by tools/splash/build.mjs (SplashImages). Each one shows once it has
-- downloaded; until then a stand-in drawn from frames takes its place (a soft sky over a soft
-- street-grey ground, the name in the display font), so the screen never looks broken.

local TweenService = game:GetService("TweenService")

local Images = require(script.Parent:WaitForChild("SplashImages")) :: any

local LoadingScreen = {}
LoadingScreen.__index = LoadingScreen

local INK = Color3.fromHex("#14213d")
local FONT = Font.fromEnum(Enum.Font.LuckiestGuy)
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local HERO_W = 572 -- the Hot Shot's render width; other cars scale against it, as on the web
local WORDMARK_AR = 1150 / 4070 -- height over width of the wordmark's picture
-- Screens this many points across (or more) get the sharper tiled street (SplashImages.tiles);
-- phones keep the single picture, a smaller download.
local BIG = 1000
local TILES = 4 -- the most tiles a picture is cut into

-- Where each Hub event happens, in the card's words (Shared.HubEvents has the timetable).
local WHERE = {
	meet = "At the Meet Lot in the Hub",
	race = "At the Cartopia Raceway",
	snow = "In the Hub square",
}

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

local function easeInOut(t: number): number
	return (1 - math.cos(math.pi * clamp(t, 0, 1))) / 2
end

-- A vertical gradient (top to bottom) of colours at the given stops.
local function gradient(parent: Instance, stops: { { number | string } }, transparency: { { number } }?): UIGradient
	local keys = {}
	for _, s in stops do
		table.insert(keys, ColorSequenceKeypoint.new(s[1] :: number, Color3.fromHex(s[2] :: string)))
	end
	local g = new("UIGradient", { Rotation = 90, Color = ColorSequence.new(keys), Parent = parent })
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
	props.ImageTransparency = 1
	props.Image = ""
	props.ImageColor3 = Color3.new(1, 1, 1)
	return new("ImageLabel", props)
end

-- Labels for a picture's sharper tiles, laid over it (SplashImages.tiles).
local function tileLabels(over: ImageLabel): { ImageLabel }
	local labels = {}
	for i = 1, TILES do
		labels[i] = picture({ Name = `Tile{i}`, ScaleType = Enum.ScaleType.Stretch, Visible = false, ZIndex = over.ZIndex, Parent = over })
	end
	return labels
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

-- A raised card: a white face with an ink outline on a solid darker side, the game's 3D look.
local function card(name: string, z: number, parent: Instance): (Frame, Frame)
	local side = new("Frame", { Name = name .. "Side", BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = z, Parent = parent })
	round(side, UDim.new(0, 16))
	local face = new("Frame", { Name = name, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = z + 1, Parent = parent })
	round(face, UDim.new(0, 16))
	new("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = face })
	gradient(face, { { 0, "#ffffff" }, { 1, "#e6ecfa" } })
	return face, side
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
}

export type LoadingScreen = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		probe: ScreenGui,
		root: Frame,
		scale: UIScale,
		parts: { [string]: any },
		opts: Options,
		model: string?,
		paint: Color3,
		progress: number,
		shownProgress: number,
		text: string,
		clock: number,
		carSince: number?,
		goSince: number?,
		w: number,
		h: number,
		u: number,
		laid: boolean,
		fading: boolean,
		friends: { Friend },
		hub: any?,
		-- Each picture's content string: whether it has downloaded (false while it's on its way),
		-- and the ones that are surely images.
		fetched: { [string]: boolean },
		sure: { [string]: boolean },
		-- Whether this screen gets the tiled street, and whether it's time to fetch it (once the
		-- single street picture is in, so that comes first).
		big: boolean,
		tilesAsked: boolean,
	},
	LoadingScreen
))

function LoadingScreen.new(parent: Instance, opts: Options?): LoadingScreen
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
		BackgroundColor3 = Color3.fromHex("#79b4f5"),
		AutoButtonColor = false,
		Text = "",
		ClipsDescendants = true,
		Parent = gui,
	})
	local scale = new("UIScale", { Parent = root })
	local p: { [string]: any } = {}

	-- The sky behind the street's rooftops, and the stand-in ground under it until the street
	-- picture is in.
	p.sky = new("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1, Parent = root })
	gradient(p.sky, { { 0, "#3f7fe6" }, { 0.3, "#79b4f5" }, { 0.5, "#cfe6ff" }, { 0.62, "#ffe9c8" }, { 1, "#ffe9c8" } })
	p.ground = new("Frame", { Name = "Ground", BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = root })
	p.groundGradient = gradient(p.ground, { { 0, "#dfe7f3" }, { 0.35, "#9aa3b8" }, { 1, "#4d5468" } }, { { 0, 1 }, { 0.25, 0 }, { 1, 0 } })

	-- The street, sized to cover the screen (see step).
	p.street = picture({ Name = "Street", ScaleType = Enum.ScaleType.Stretch, ZIndex = 3, Parent = root })
	p.streetTiles = tileLabels(p.street)

	-- Soft shade at the top (behind the wordmark) and bottom (behind the bar and friends).
	p.topShade = new("Frame", { Name = "TopShade", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0a1030"), ZIndex = 4, Parent = root })
	gradient(p.topShade, { { 0, "#0a1030" }, { 1, "#0a1030" } }, { { 0, 0.55 }, { 1, 1 } })
	p.bottomShade = new("Frame", { Name = "BottomShade", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0a1030"), ZIndex = 4, Parent = root })
	gradient(p.bottomShade, { { 0, "#0a1030" }, { 1, "#0a1030" } }, { { 0, 1 }, { 1, 0.35 } })

	-- The car: its render, its paint layer tinted with the player's paint, and a soft shadow.
	p.car = new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, ZIndex = 10, Parent = root })
	p.shadow = picture({
		Name = "Shadow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.9),
		Size = UDim2.fromScale(1.05, 0.3),
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 10,
		Parent = p.car,
	})
	p.body = picture({ Name = "Body", Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ZIndex = 11, Parent = p.car })
	p.paint = picture({ Name = "Paint", Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ZIndex = 12, Parent = p.body })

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

	-- The next Hub event: an icon, its name, a big live countdown and where it happens.
	p.event = new("Frame", { Name = "Event", BackgroundTransparency = 1, Visible = false, ZIndex = 30, Parent = root })
	p.eventFace, p.eventSide = card("Card", 30, p.event)
	p.eventBadge = new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.fromHex("#ffd21f"), BorderSizePixel = 0, ZIndex = 33, Parent = p.eventFace })
	round(p.eventBadge)
	new("UIStroke", { Color = INK, Thickness = 3, Parent = p.eventBadge })
	gradient(p.eventBadge, { { 0, "#fff3a0" }, { 1, "#ffb21a" } })
	p.eventIcon = new("TextLabel", { Name = "Icon", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", FontFace = BODY, ZIndex = 34, Parent = p.eventBadge })
	p.eventName = new("TextLabel", { Name = "Name", BackgroundTransparency = 1, FontFace = FONT, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 33, Parent = p.eventFace })
	p.eventTime = new("TextLabel", { Name = "Time", BackgroundTransparency = 1, FontFace = FONT, TextColor3 = Color3.fromHex("#2563eb"), TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 33, Parent = p.eventFace })
	p.eventWhere = new("TextLabel", { Name = "Where", BackgroundTransparency = 1, FontFace = BODY, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 33, Parent = p.eventFace })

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

	-- The bar: what's loading and how far along, a gold fill in an ink-outlined track.
	p.label = outlined({ Name = "Label", TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 40, Parent = root })
	p.percent = outlined({ Name = "Percent", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromHex("#ffd21f"), Text = "", ZIndex = 40, Parent = root })
	p.barDrop = new("Frame", { Name = "BarDrop", BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 40, Parent = root })
	round(p.barDrop)
	p.bar = new("Frame", { Name = "Bar", BackgroundColor3 = Color3.fromHex("#1c2550"), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 41, Parent = root })
	round(p.bar)
	new("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p.bar })
	p.fill = new("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 42, Parent = p.bar })
	round(p.fill)
	gradient(p.fill, { { 0, "#fff3a0" }, { 0.45, "#ffd21f" }, { 1, "#ff9f0a" } })
	p.shine = new("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 43, Parent = p.fill })
	round(p.shine)

	local self = setmetatable({
		gui = gui,
		probe = probe,
		root = root :: any,
		scale = scale,
		parts = p,
		opts = opts or {},
		model = nil,
		paint = Color3.fromHex("#d32f2f"),
		progress = 0.04,
		shownProgress = 0.04,
		text = "Loading your town",
		clock = 0,
		carSince = nil,
		goSince = nil,
		w = 0,
		h = 0,
		u = 1,
		laid = false,
		fading = false,
		friends = {},
		hub = (opts or {}).hubEvents,
		fetched = {},
		sure = {},
		big = false,
		tilesAsked = false,
	}, LoadingScreen)
	self:set(self.text, self.progress)
	self:refreshImages()
	gui.Parent = parent
	probe.Parent = parent
	gui.Destroying:Connect(function()
		probe:Destroy()
	end)
	return self
end

function LoadingScreen._content(self: LoadingScreen, id: number): string
	if id == 0 then
		return ""
	end
	if self.opts.content then
		local content, sure = self.opts.content(id)
		if sure then
			self.sure[content] = true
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
		pcall(ContentProvider.PreloadAsync, ContentProvider, { content }, function(_, status)
			if status == Enum.AssetFetchStatus.Success then
				self.fetched[content] = true
			end
		end)
		if self.fetched[content] ~= true then
			-- Try again when it's asked for next (refreshImages).
			self.fetched[content] = nil
		end
	end)
end

-- Points every picture at its image (again, after the server finds an image's own id).
function LoadingScreen.refreshImages(self: LoadingScreen)
	local p = self.parts
	local function set(image: ImageLabel, id: number, key: string)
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
	local tiles = if self.big and self.tilesAsked then (Images.tiles or {}).street else nil
	for i, label in p.streetTiles do
		local t = tiles and tiles[i]
		if t and t.id ~= 0 then
			label.Visible = true
			label.Position = UDim2.fromScale(t.x, t.y)
			label.Size = UDim2.fromScale(t.w, t.h)
			set(label, t.id, `street-t{i}`)
		else
			label.Visible = false
			label.Image = ""
		end
	end
	set(p.street, Images.street or 0, "street")
	set(p.wordmark, Images.wordmark, "wordmark")
	set(p.shadow, Images.shadow or 0, "shadow")
	local car = self.model and Images.cars[self.model]
	set(p.body, if car then car.car else 0, `car-{self.model}`)
	set(p.paint, if car then car.paint else 0, `paint-{self.model}`)
end

-- Every image the screen shows, for ContentProvider:PreloadAsync.
function LoadingScreen.images(self: LoadingScreen): { Instance }
	local p = self.parts
	return { p.street, p.wordmark, p.body, p.paint, p.shadow }
end

-- Kept for Loading.client: the street is always shown by day (its render is a day scene).
function LoadingScreen.setTime(_self: LoadingScreen, _tod: string) end

-- The player's race car (a CARS id) and its paint. A car without a render shows the Hot Shot.
function LoadingScreen.setCar(self: LoadingScreen, model: string?, paint: string?)
	if not (model and Images.cars[model] and Images.cars[model].car ~= 0) then
		model = "hotshot"
	end
	if paint and string.match(paint, "^#%x%x%x%x%x%x$") then
		self.paint = Color3.fromHex(paint)
	end
	if model ~= self.model then
		self.model = model
		self.carSince = nil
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

-- The street picture's box on screen (covering it, keeping its shape), and where the car sits.
function LoadingScreen._street(self: LoadingScreen, w: number, h: number): (number, number, number, number)
	local aspect = Images.streetAspect or 16 / 9
	local slot = Images.streetCar or { x = 0.4, bottom = 0.85, w = 0.15 }
	-- The car's wheels sit clear of the bar and its label under them: on a short wide screen
	-- (a phone on its side) the street is drawn bigger so it can move up that far.
	local wantBottom = h - 118 * self.u
	local dw, dh
	if w / h > aspect then
		dw, dh = w, w / aspect
	else
		dh, dw = h, h * aspect
	end
	if w >= h then
		local need = (h - wantBottom) / (1 - slot.bottom)
		if dh < need then
			dw, dh = need * aspect, need
		end
	end
	-- A slow drift (25 s each way), slightly zoomed so its edges never show.
	local t = self.clock
	local drift = easeInOut((t / 25) % 2 <= 1 and (t / 25) % 1 or 1 - (t / 25) % 1)
	local z = 1.02 + 0.03 * drift
	dw, dh = dw * z, dh * z
	-- Across: the car a little left of the middle (wide), or in the middle (tall).
	local wantX = if w >= h then 0.42 * w else 0.5 * w
	local x = clamp(wantX - slot.x * dw, w - dw, 0)
	local y = clamp(wantBottom - slot.bottom * dh, h - dh, 0)
	if w < h then
		y = clamp(0.72 * h - slot.bottom * dh, h - dh, 0)
	end
	return x, y, dw, dh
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

-- Lays out everything but the street and the car (which move every frame) for a w by h screen.
function LoadingScreen._layout(self: LoadingScreen, w: number, h: number)
	local p = self.parts
	local padL, padR = self:_safe(w)
	local tall = w < h
	local u = clamp(math.min(w / 1280, h / 720), 0.72, 1.6)
	self.u = u
	self.w, self.h = w, h
	self.laid = true

	p.topShade.Size = UDim2.fromOffset(w, 0.3 * h)
	p.bottomShade.Position = UDim2.fromOffset(0, 0.6 * h)
	p.bottomShade.Size = UDim2.fromOffset(w, 0.4 * h)
	p.ground.Position = UDim2.fromOffset(0, 0.4 * h)
	p.ground.Size = UDim2.fromOffset(w, 0.6 * h)

	-- The wordmark, centred at the top.
	local wmw = if tall then 0.84 * w else math.min(0.4 * w, 560 * u, 0.2 * h / WORDMARK_AR)
	local wmh = wmw * WORDMARK_AR
	local wmTop = 0.03 * h
	for _, g in { p.wordmark, p.title } do
		g.Position = UDim2.fromOffset(w / 2, wmTop + wmh / 2)
		g.Size = UDim2.fromOffset(wmw, wmh)
	end
	p.title.TextSize = math.floor(wmh * 0.75)

	-- The bar, at the bottom in the middle; its label and percentage over it.
	local barW = if tall then 0.84 * w else math.min(520 * u, 0.42 * w)
	local barH = 18 * u
	local barY = h - 28 * u - barH
	local barX = (w - barW) / 2
	p.bar.Position = UDim2.fromOffset(barX, barY)
	p.bar.Size = UDim2.fromOffset(barW, barH)
	p.barDrop.Position = UDim2.fromOffset(barX - 1.5, barY + 5 * u)
	p.barDrop.Size = UDim2.fromOffset(barW + 3, barH)
	p.shine.Position = UDim2.new(0, barH * 0.4, 0.14, 0)
	p.shine.Size = UDim2.new(1, -barH * 0.8, 0.28, 0)
	local fs = 22 * u
	for _, l in { p.label, p.percent } do
		l.TextSize = fs
		l.Size = UDim2.fromOffset(barW, fs * 1.2)
		l.Position = UDim2.fromOffset(barX, barY - 10 * u - fs * 1.2)
	end

	-- The event card: on the right, over the lawn across the street (wide); under the wordmark
	-- (tall).
	local cw, ch = 340 * u, 128 * u
	local cx, cy
	if tall then
		cw = math.min(cw, 0.9 * w)
		cx, cy = (w - cw) / 2, wmTop + wmh + 16 * u
	else
		cx = w - cw - 28 * u - padR
		cy = math.min(0.58 * h, barY - 24 * u - ch)
	end
	p.event.Position = UDim2.fromOffset(cx, cy)
	p.event.Size = UDim2.fromOffset(cw, ch)
	p.eventFace.Size = UDim2.fromScale(1, 1)
	p.eventSide.Position = UDim2.fromOffset(0, 6 * u)
	p.eventSide.Size = UDim2.fromScale(1, 1)
	local badge = 70 * u
	p.eventBadge.Position = UDim2.new(0, 16 * u, 0.5, 0)
	p.eventBadge.Size = UDim2.fromOffset(badge, badge)
	local tx = 16 * u + badge + 14 * u
	local tw = cw - tx - 12 * u
	-- The three lines as one block, centred on the badge, the same gap between each line's letters
	-- (Kegan, 2026-12-21: "Text is not aligned well"; the big line's box left more room under it
	-- than over it). Each line is placed by its letters: how tall they are (ink, part of the text
	-- size) and how far over the box's middle they sit (lift); Luckiest Guy sits high in its box.
	local lines = {
		{ p.eventName, 24 * u, 0.7, 0.2 },
		{ p.eventTime, 44 * u, 0.74, 0.17 },
		{ p.eventWhere, 19 * u, 0.72, 0.14 },
	}
	local gap = 10 * u
	local total = 2 * gap
	for _, l in lines do
		total += l[3] * l[2]
	end
	local y = ch / 2 - total / 2
	for _, l in lines do
		local label, z, ink, lift = l[1], l[2], l[3], l[4]
		local mid = y + ink * z / 2 + lift * z -- the box's middle
		label.TextSize = z
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.Position = UDim2.fromOffset(tx, mid - z * 0.6)
		label.Size = UDim2.fromOffset(tw, z * 1.2)
		y += ink * z + gap
	end
	p.eventIcon.TextSize = badge * 0.56
	p.eventWhere.TextScaled = false
	p.eventWhere.TextTruncate = Enum.TextTruncate.AtEnd

	-- Friends playing: bottom left (wide), clear of the bar; above the bar (tall).
	local head = 50 * u
	local n = math.min(#self.friends, 3)
	local headsW = if n > 0 then head + (n - 1) * head * 0.7 else 0
	local textW = 170 * u
	local fw = headsW + 10 * u + textW
	local fy = if tall then barY - 24 * u - fs * 1.2 - head else h - 24 * u - head
	local fx = if tall then (w - fw) / 2 else 26 * u + padL
	p.friends.Position = UDim2.fromOffset(fx, fy)
	p.friends.Size = UDim2.fromOffset(fw, head)
	for i, hd in p.heads do
		hd.Size = UDim2.fromOffset(head, head)
		hd.Position = UDim2.fromOffset((i - 1) * head * 0.7, 0)
	end
	p.friendsText.Position = UDim2.fromOffset(headsW + 10 * u, 0)
	p.friendsText.Size = UDim2.fromOffset(textW, head)
	p.friendsText.TextSize = 20 * u
	-- On a narrow wide screen the friends would run under the bar: they step aside for it.
	p.friends.Visible = n > 0 and (tall or fx + fw < barX - 8 * u)

	local big = math.max(w, h) >= BIG
	if big ~= self.big then
		self.big = big
		self:refreshImages()
	end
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
	p.eventIcon.Text = emoji
	p.eventName.Text = name
	p.eventTime.Text = if st.phase == "live" then "On now!" else `in {hub.clock(st.nextAt - now)}`
	p.eventTime.TextColor3 = if st.phase == "live" then Color3.fromHex("#16a34a") else Color3.fromHex("#2563eb")
	p.eventWhere.Text = WHERE[id] or ""
	p.event.Visible = true
end

-- One frame: lays out (when the screen size changed) and moves everything.
function LoadingScreen.step(self: LoadingScreen, dt: number)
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

	-- Pictures fade in as they arrive.
	local function show(image: ImageLabel, target: number?)
		local want = if self:_loaded(image) then (target or 0) else 1
		image.ImageTransparency += (want - image.ImageTransparency) * math.min(1, dt * 6)
		return image.ImageTransparency < 0.99
	end
	-- The street's sharper tiles are fetched once the single picture is in, and fade in over it
	-- once every one of them is.
	if not self.tilesAsked and self:_loaded(p.street) then
		self.tilesAsked = true
		self:refreshImages()
	end
	-- While the screen fades away (finish) only the car still moves.
	if not self.fading then
		show(p.street)
		local all = self:_loaded(p.street) and p.street.ImageTransparency < 0.5
		for _, label in p.streetTiles do
			if label.Visible and not self:_loaded(label) then
				all = false
			end
		end
		for _, label in p.streetTiles do
			if label.Visible then
				label.ImageTransparency += ((if all then 0 else 1) - label.ImageTransparency) * math.min(1, dt * 6)
			end
		end
		-- The stand-in ground steps aside as the street comes in.
		p.ground.BackgroundTransparency = 1 - p.street.ImageTransparency
	end
	local sx, sy, sw, sh = self:_street(w, h)
	p.street.Position = UDim2.fromOffset(sx, sy)
	p.street.Size = UDim2.fromOffset(sw, sh)

	-- The wordmark pops in (0.7 s, overshooting).
	local pop = clamp(t / 0.7, 0, 1)
	local popScale = 0.6 + 0.4 * bezier(0.2, 1.6, 0.4, 1, pop)
	p.wordmarkScale.Scale = popScale
	p.titleScale.Scale = popScale
	if self.fading then
		return self:_moveCar(t, w, h, sx, sy, sw, sh)
	end
	local markIn = show(p.wordmark, 1 - pop)
	p.title.TextTransparency = if markIn then 1 else 1 - pop
	p.titleStroke.Transparency = p.title.TextTransparency

	-- The cards rise in after it (0.6 s, from 0.3 s).
	local rise = 1 - (1 - clamp((t - 0.3) / 0.6, 0, 1)) ^ 2
	self:_event()
	p.eventFace.Position = UDim2.fromOffset(0, 16 * u * (1 - rise))
	p.eventSide.Position = UDim2.fromOffset(0, 6 * u + 16 * u * (1 - rise))
	for _, d in p.event:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextTransparency = 1 - rise
		elseif d:IsA("UIStroke") then
			d.Transparency = 1 - rise
		elseif d:IsA("Frame") then
			d.BackgroundTransparency = 1 - rise
		end
	end
	p.friendsText.TextTransparency = 1 - rise

	-- The bar fills (eases towards the progress).
	self.shownProgress += (self.progress - self.shownProgress) * math.min(1, dt * 5)
	local barH = p.bar.Size.Y.Offset
	p.fill.Size = UDim2.fromOffset(math.max(barH, p.bar.Size.X.Offset * self.shownProgress), barH)
	p.percent.Text = `{math.floor(self.shownProgress * 100 + 0.5)}%`

	-- The car's render and paint fade in.
	local bodyIn = show(p.body)
	show(p.paint)
	p.paint.ImageColor3 = self.paint
	if bodyIn and not self.carSince then
		self.carSince = t
	end
	p.shadow.ImageTransparency = if self:_loaded(p.shadow) then p.body.ImageTransparency else 1
	self:_moveCar(t, w, h, sx, sy, sw, sh)
end

-- The car rolls down the street into its spot (0.8 s) once its render is in, idles with a little
-- bounce, and drives off towards the bottom left at the end.
function LoadingScreen._moveCar(self: LoadingScreen, t: number, w: number, h: number, sx: number, sy: number, sw: number, sh: number)
	local p = self.parts
	local slot = Images.streetCar or { x = 0.4, bottom = 0.85, w = 0.15 }
	local car = self.model and Images.cars[self.model]
	local cw0, ch0 = if car then car.w else HERO_W, if car then car.h else 438
	local cw = slot.w * sw * clamp(cw0 / HERO_W, 0.8, 1.25)
	local ch = cw * ch0 / cw0
	local x, y, rot, sc = 0, 0, 0, 1
	if self.carSince then
		-- From further up the street (up and to the right, a little smaller).
		local e = bezier(0.2, 1.15, 0.4, 1, clamp((t - self.carSince) / 0.8, 0, 1))
		x, y, sc = 0.9 * cw * (1 - e), -0.45 * ch * (1 - e), 0.7 + 0.3 * e
	end
	-- An idle bounce, 1% (0.9 s).
	local bob = easeInOut((t / 0.9) % 2 <= 1 and (t / 0.9) % 1 or 1 - (t / 0.9) % 1)
	local bobY = -0.01 * ch * bob
	if self.goSince then
		local g = clamp((t - self.goSince) / 0.9, 0, 1)
		local vmax = math.max(w, h)
		local e = bezier(0.5, 0, 0.9, 0.6, g)
		-- A little lurch back first (to 18%), then off the bottom left of the screen.
		if e < 0.18 then
			local f = e / 0.18
			x, y, rot = 0.06 * cw * f, -0.03 * ch * f, -1.5 * f
		else
			local f = (e - 0.18) / 0.82
			x = 0.06 * cw + (-0.95 * vmax - 0.06 * cw) * f
			y = -0.03 * ch + (0.5 * vmax + 0.03 * ch) * f
			sc = 1 + 0.6 * f
			rot = -1.5 + 3.5 * f
		end
		bobY = 0
	end
	p.car.Size = UDim2.fromOffset(cw * sc, ch * sc)
	p.car.Position = UDim2.fromOffset(sx + slot.x * sw + x, sy + slot.bottom * sh + y)
	p.car.Rotation = rot
	p.body.Position = UDim2.fromOffset(0, bobY)
end

-- The game is ready: the bar fills, the car drives off and the screen fades away. Returns once
-- it's gone.
function LoadingScreen.finish(self: LoadingScreen)
	self:set("Let's go!", 1)
	task.wait(0.25)
	if self.carSince then
		self.goSince = self.clock
		task.wait(0.75)
	end
	self.fading = true
	local fade = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(self.scale, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Scale = 1.04 }):Play()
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
	task.wait(0.65)
	self.gui:Destroy()
end

return LoadingScreen
