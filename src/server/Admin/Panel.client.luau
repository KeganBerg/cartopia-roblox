--!strict
-- The admin panel's screen (server/Admin). The server only puts this script in an admin's own
-- PlayerGui, with the AdminRemote beside it, so nobody else's game has it. Everything that
-- changes a town goes through the remote, where the server checks it again; the time, season and
-- weather on the Me page change only this player's own view, and fly, noclip and speed only their
-- avatar.
--
-- Five pages (Kegan, 2026-12-26: "make the menu easier to navigate"):
--   Events   for every player in every server: what's live now, and a tile for each thing to start.
--            A tile opens its own screen with its choices and one big START.
--   Go       takes the admin anywhere: places, secrets, plots.
--   Players  everyone here; tap one for gifts, cars, help (bring, unstick, fly, size) and their town.
--   Me       the admin's own avatar and view.
--   Codes    codes and like goals.
-- Anything that hands a player money, or can't be undone, asks "are you sure?" first.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local holder = script.Parent :: ScreenGui
local remote = holder:WaitForChild("AdminRemote") :: RemoteFunction
local player = Players.LocalPlayer
-- The game's own client modules (outside a running game, in the emulator, they stay in StarterPlayer).
local scripts = if RunService:IsRunning() then player:WaitForChild("PlayerScripts") else game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local Client = scripts:WaitForChild("Client")
local Ui = require(Client:WaitForChild("Ui")) :: any
local ClockShift = require(Client:WaitForChild("ClockShift")) :: any
local TownWeather = require(Client:WaitForChild("TownWeather")) :: any
local TownCamera = require(Client:WaitForChild("TownCamera")) :: any
local GetIn = require(Client:WaitForChild("GetIn")) :: any
local Visitors = require(Client:WaitForChild("Visitors")) :: any
local Confirm = require(Client:WaitForChild("Confirm")) :: any
local Icons = require(Client:WaitForChild("Icons")) :: any
local Exploring = require(Client:WaitForChild("Exploring")) :: any
local SeasonLook = require(Client:WaitForChild("SeasonLook")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local Places = require(Shared:WaitForChild("Places")) :: any
local Storms = require(Shared:WaitForChild("Storms")) :: any
local HubEvents = require(Shared:WaitForChild("HubEvents")) :: any
local clock = require(Game:WaitForChild("clock")) :: any
local weather = require(Game:WaitForChild("weather")) :: any
local season = require(Game:WaitForChild("scene_season")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any

require(Shared:WaitForChild("SeasonAlign")).align()
local realSeason = { scene = season.SEASON, catalog = Catalog.SEASON }

-- ---------- Talking to the server ----------
local info: any = { players = {}, cars = {}, plots = 0, server = {} }
local target = player.UserId -- the player open on the Players page

-- The panel's own screen, drawn in the HUD's units (Hud's fit), so its sheet, tabs and words match
-- every other menu's, and a phone gets the same rail of tabs down the side.
local root: Frame = Ui.new("Frame", { Name = "AdminRoot", BackgroundTransparency = 1, Size = UDim2.fromOffset(1280, 800), Parent = holder })
local rootScale: UIScale = Ui.new("UIScale", { Parent = root })
local function fitRoot()
	local view = holder.AbsoluteSize
	local cam = workspace.CurrentCamera
	if (view.X < 2 or view.Y < 2) and cam then
		view = cam.ViewportSize
	end
	if view.X < 2 or view.Y < 2 then
		view = Vector2.new(1280, 800)
	end
	local s = math.clamp(math.min(view.X / 1280, view.Y / 800), 0.66, 1.3)
	rootScale.Scale = s
	root.Size = UDim2.fromOffset(view.X / s, view.Y / s)
end
fitRoot()
holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRoot)

local toastLabel: TextLabel? = nil
local function say(text: string)
	local l = toastLabel
	if not l then
		return
	end
	l.Text = text
	l.Visible = true
	local mine = text
	task.delay(3, function()
		if l.Text == mine then
			l.Visible = false
		end
	end)
end

local WHY = {
	["not allowed"] = "Only the game's owner can do that.",
	["not here"] = "That player isn't in this server.",
	["town not loaded"] = "Their town hasn't loaded yet.",
	["slow down"] = "Slow down a little.",
	["bad amount"] = "That amount won't work.",
	["no such car"] = "No car by that name.",
	["nowhere"] = "Can't go there.",
	["empty"] = "Write the message first.",
	["racing"] = "They're in a race right now.",
	["driving"] = "Not while they're driving.",
	["no character"] = "They're still loading in.",
	["storm on"] = "A tornado is already out there!",
	["no storm"] = "No tornado right now.",
	["bad weather"] = "Pick a weather.",
	["bad season"] = "Pick a season.",
	["not allowed words"] = "Roblox's filter won't let that message be shown.",
	["bad code"] = "Codes are 1 to 20 letters or numbers.",
	["bad reward"] = "Give the reward at least one amount (within the limits).",
	["bad days"] = "Days run from 1 to 365 (or blank for no end).",
	["bad likes"] = "Type a number of likes.",
	["too many"] = "That's the most there can be. Remove one first.",
	["no such code"] = "No code by that name.",
	["no such goal"] = "No goal at that many likes.",
	["store down"] = "Roblox's data store didn't answer. Try again.",
}
local function call(op: string, ...: any): (boolean, any)
	local sent, ok, result = pcall(remote.InvokeServer, remote, op, ...)
	if not sent then
		say("Couldn't reach the server.")
		return false, nil
	end
	if not ok then
		say(WHY[result] or `Didn't work ({tostring(result)})`)
	end
	return ok, result
end

local function refresh()
	local ok, result = call("info")
	if ok and type(result) == "table" then
		info = result
	end
end

local function cardOf(userId: number): any
	for _, p in info.players do
		if p.userId == userId then
			return p
		end
	end
	return nil
end

-- ---------- The phone speed check (Admin/SpeedTour) ----------
-- One tap: it tours the game by itself and sends how smoothly this phone ran each place. The card
-- comes up by itself once a round on a phone; the Me page's tile starts it any time.
local SpeedTour = require(holder:WaitForChild("SpeedTour")) :: any
local speedDeps = {
	Ui = Ui,
	Icons = Icons,
	TownCamera = TownCamera,
	CarDrive = require(Client:WaitForChild("CarDrive")),
	call = function(...: any): (boolean, any)
		local sent, ok, result = pcall(remote.InvokeServer, remote, ...)
		return sent and ok == true, result
	end,
}

-- ---------- Fly, noclip and speed (this player's own avatar) ----------
-- Flying is client/Flight (Minecraft-creative style), the same one players the admin lets fly get;
-- the server gives admins the CanFly attribute (Admin.start).
local Flight = require(Client:WaitForChild("Flight")) :: any
local noclip = false

RunService.Stepped:Connect(function()
	if noclip and player.Character then
		for _, d in player.Character:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
			end
		end
	end
end)

-- ---------- The debug readout (top right) ----------
local debugOn = false
local debugLabel: TextLabel = Ui.text({
	Name = "AdminDebug",
	Body = true,
	Visible = false,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 60),
	Size = UDim2.fromOffset(230, 150),
	BackgroundTransparency = 0.35,
	BackgroundColor3 = Color3.fromHex("#0a1630"),
	Parent = root,
})
Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), Parent = debugLabel })
Ui.corner(8).Parent = debugLabel

local frames, frameAt, fps = 0, os.clock(), 0
RunService.RenderStepped:Connect(function()
	frames += 1
	local t = os.clock()
	if t - frameAt >= 0.5 then
		fps = math.floor(frames / (t - frameAt) + 0.5)
		frames, frameAt = 0, t
	end
end)
-- The readout, once a second while it's on (the server's numbers come with the player list).
local function drawDebug()
	refresh()
	local s = info.server or {}
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = if root then root.Position else Vector3.zero
	local ping = math.floor(player:GetNetworkPing() * 1000)
	debugLabel.Text = table.concat({
		`FPS {fps}   ping {ping} ms`,
		`Your memory {math.floor(Stats:GetTotalMemoryUsageMb())} MB`,
		`Server memory {s.memoryMb or "?"} MB`,
		`Server physics {s.physicsFps or "?"} fps, beat {s.heartbeatMs or "?"} ms`,
		`Players {s.players or "?"}   up {math.floor((s.uptime or 0) / 60)} min`,
		`Parts here {s.instances or "?"}   version {s.version or "?"}`,
		`At {math.floor(pos.X)}, {math.floor(pos.Y)}, {math.floor(pos.Z)}`,
		`Town hour {math.floor(clock.townHour(ClockShift.now()))}   {season.SEASON}`,
	}, "\n")
end
task.spawn(function()
	while true do
		task.wait(1)
		if debugOn then
			pcall(drawDebug)
		end
	end
end)

-- ---------- Small building blocks ----------
local GAP = 12
local LIST_PAD = 5 -- room at the list's edges for the cards' outlines
local CARD_EDGE = Color3.fromHex("#c6d7ee")

local made = 0
local function nextOrder(): number
	made += 1
	return made
end

-- An empty strip across the page, h tall.
local function strip(list: Instance, h: number, name: string?): Frame
	return Ui.new("Frame", { Name = name or "Strip", LayoutOrder = nextOrder(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h), Parent = list })
end

local function heading(list: Instance, text: string)
	local r = strip(list, 28, "Heading")
	Ui.text({ Text = text, TextSize = 21, TextColor3 = Ui.BLUE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(2, 0), Size = UDim2.new(1, -2, 1, 0), Parent = r })
end

-- One plain line under a heading or in an empty list.
local function note(list: Instance, text: string)
	local r = strip(list, 26, "Note")
	Ui.text({ Text = text, Body = true, TextSize = 17, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(2, 0), Size = UDim2.new(1, -2, 1, 0), Parent = r })
end

-- Cell c (0..) of `cols` across a strip, `top` down and h tall.
local function cell(c: number, cols: number, top: number, h: number): (UDim2, UDim2)
	return UDim2.new(c / cols, c * GAP / cols, 0, top), UDim2.new(1 / cols, -GAP * (cols - 1) / cols, 0, h)
end

export type Tile = { icon: string?, label: string, kind: string?, on: boolean?, go: () -> () }

local LIGHT = { white = true, grey = true, tab = true, gold = true, edit = true }
-- A grid of picture tiles: an emoji over its name (h 92), or a name alone (h 44).
local function tiles(list: Instance, cols: number, h: number, items: { Tile })
	local rows = math.ceil(#items / cols)
	local r = strip(list, rows * h + (rows - 1) * GAP + 4, "Tiles")
	for i, it in items do
		local pos, size = cell((i - 1) % cols, cols, math.floor((i - 1) / cols) * (h + GAP), h)
		local kind = it.kind or (if it.on then "tab" else "white")
		local light = LIGHT[kind] == true
		local base, face = Ui.button({ Name = "Tile", Position = pos, Size = size, Parent = r }, kind, it.go, { radius = 14, stroke = 2.5, drop = 3, dark = 0.2, flat = kind == "white", strokeColor = if kind == "white" then CARD_EDGE else nil })
		if kind == "white" then
			-- (A blue-grey side under a white tile, as the menus' tabs have, not a black one.)
			base.BackgroundColor3 = Ui.TAB_EDGE
			base.BackgroundTransparency = 0
			local edge = base:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Color = Ui.TAB_EDGE
				edge.Transparency = 0
			end
		end
		local color = if light then Ui.INK else Ui.WHITE
		if it.icon then
			local big = math.floor(h * 0.4)
			-- (Some places' icons are stored without the mark that asks for the colour picture.)
			local pic = if string.find(it.icon, "\u{FE0F}", 1, true) or string.find(it.icon, "\u{200D}", 1, true) then it.icon else it.icon .. "\u{FE0F}"
			Ui.emojiIcon({ Name = "Icon", Text = pic, TextSize = big, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, big + 6), Parent = face })
			Ui.text({ Name = "Label", Text = it.label, TextSize = 18, TextColor3 = color, Shadow = if light then nil else 1.5, Position = UDim2.new(0, 6, 1, -34), Size = UDim2.new(1, -12, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
		else
			Ui.text({ Name = "Label", Text = it.label, TextSize = 18, TextColor3 = color, Shadow = if light then nil else 1.5, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
		end
	end
end

-- A white card across the page: its words on the left, its buttons laid from the right.
local function card(list: Instance, h: number): Frame
	return Ui.new("Frame", { Name = "Card", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(14), Ui.stroke(2, CARD_EDGE) })
end

-- Words in a card, from x to `right` short of its end.
local function words(c: Frame, text: string, x: number, right: number, size: number?, color: Color3?): TextLabel
	return Ui.text({ Name = "Words", Text = text, Body = true, Weight = "heavy", TextSize = size or 19, TextColor3 = color or Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - right, 1, 0), Parent = c })
end

-- A button at a card's right end, `right` in from it.
local function key(c: Frame, text: string, right: number, w: number, kind: string, go: () -> ()): Frame
	local b = Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0.5, -1), Size = UDim2.fromOffset(w, 38), Parent = c }, text, kind, go, 17)
	return b
end

local function box(parent: Instance, placeholder: string, pos: UDim2, size: UDim2): TextBox
	return Ui.new("TextBox", {
		PlaceholderText = placeholder,
		PlaceholderColor3 = Color3.fromHex("#8296b3"),
		Text = "",
		ClearTextOnFocus = false,
		FontFace = Ui.BODY,
		TextSize = 18,
		TextColor3 = Ui.INK,
		BackgroundColor3 = Ui.WHITE,
		Position = pos,
		Size = size,
		Parent = parent,
	}, { Ui.corner(10), Ui.stroke(2, Ui.EDGE), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })
end

-- The page's one big button, in the middle.
local function big(list: Instance, text: string, kind: string, go: () -> ())
	local r = strip(list, 62, "Big")
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(340, 50), Parent = r }, text, kind, go, 22)
end

-- A row of choices, one picked (the menus' segmented picker).
local function choices(list: Instance, items: { { id: string, label: string } }, value: string, pick: (string) -> ())
	local r = strip(list, 46, "Choices")
	Ui.seg(r, { Position = UDim2.fromOffset(0, 1), Size = UDim2.new(1, 0, 0, 42), TextSize = 18 }, items, value, pick)
end

-- "Are you sure?" (client/Confirm), always asked.
local function sure(icon: string, title: string, what: string, ok: string, go: () -> ())
	Confirm.ask(root, {
		pref = "admin",
		always = true,
		icon = icon,
		title = title,
		ok = ok,
		bodyHeight = 64,
		body = function(b: Frame)
			Ui.text({ Text = what, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextWrapped = true, Size = UDim2.fromScale(1, 1), ZIndex = 41, Parent = b })
		end,
		onOk = go,
		z = 40,
	})
end

-- "1m", "250k", "1,500" -> a number.
local function amount(text: string): number?
	local t = string.lower(string.gsub(text, "[,%s]", ""))
	local n, unit = string.match(t, "^(%-?[%d%.]+)([kmb]?)$")
	local v = tonumber(n)
	if not v then
		return nil
	end
	local scale = ({ k = 1e3, m = 1e6, b = 1e9 } :: any)[unit] or 1
	return math.floor(v * scale + 0.5)
end

local shut: () -> () -- closes the panel (set below), to see what a button did

local function askSpeed()
	sure("⏱️", "Phone speed check", "The game drives itself around for about 6 minutes. Keep it open and don't touch the screen.", "START", function()
		shut()
		task.spawn(SpeedTour.run, speedDeps)
	end)
end

-- ---------- Events: for every player in every server (server/LiveEvents) ----------
local SKIES = {
	{ "clear", "☀️", "Sunny" }, { "rain", "🌧️", "Rain" }, { "storm", "⛈️", "Storm" }, { "drizzle", "🌦️", "Drizzle" }, { "fog", "🌫️", "Fog" },
	{ "wind", "💨", "Wind" }, { "snow", "🌨️", "Snow" }, { "blizzard", "❄️", "Blizzard" }, { "mist", "🌁", "Mist" }, { "heat", "🥵", "Heat" },
}
local SEASONS = { { "winter", "❄️", "Winter" }, { "spring", "🌸", "Spring" }, { "summer", "☀️", "Summer" }, { "fall", "🍂", "Fall" } }
local LENGTHS = { { id = "5", label = "5 min" }, { id = "15", label = "15 min" }, { id = "30", label = "30 min" }, { id = "60", label = "1 hour" }, { id = "120", label = "2 hours" }, { id = "360", label = "6 hours" }, { id = "1440", label = "1 day" } }
local fightName, fightIcon = HubEvents.fight(Catalog.SEASON)

-- id, picture, name, what it does, and which choices its screen has (length: how long; message: a
-- line everyone sees as it starts).
type Show = { id: string, icon: string, label: string, what: string, length: boolean?, message: boolean? }
local SHOWS: { Show } = {
	{ id = "party", icon = "🎉", label = "Party", what = "Night, Rave Mode, fireworks and confetti, all at once.", length = true, message = true },
	{ id = "coins", icon = "💰", label = "2x Coins", what = "Everyone earns double coins for 1 hour, in every server." },
	{ id = "fireworks", icon = "🎆", label = "Fireworks", what = "A big show over the Hub, 15 seconds after you press." },
	{ id = "confetti", icon = "🎊", label = "Confetti", what = "Confetti on every player's screen, right now." },
	{ id = "rave", icon = "🎧", label = "Rave", what = "Rave Mode in every town.", length = true, message = true },
	{ id = "storm", icon = "🌪️", label = "Tornado", what = "Touches down in the farmland 2 minutes after you press." },
	{ id = "meet", icon = "🚗", label = "Car Meet", what = "10 minutes at the Meet Lot. Best car gets a title." },
	{ id = "race", icon = "🏁", label = "Grand Prix", what = "10 minutes of races at the Raceway and Hub Circuit." },
	{ id = "snow", icon = fightIcon, label = string.gsub(fightName, " Fight$", ""), what = `8 minutes. {fightName} in the Hub.` },
	{ id = "sky", icon = "🌙", label = "Day or night", what = "The same time of day for everyone.", length = true, message = true },
	{ id = "weather", icon = "🌦️", label = "Weather", what = "The same weather for everyone.", length = true, message = true },
	{ id = "season", icon = "🍂", label = "Season", what = "A new season's look for everyone.", length = true, message = true },
	{ id = "banner", icon = "📢", label = "Message", what = "Your words on every player's screen.", length = true, message = true },
}
local QUICK_LINES = { "New update is out!", "Come to the Hub!", "Thanks for playing!" }
-- Live events' names (kinds, and the Hub events' ids) for the list of what's on.
local LIVE: { [string]: { string } } = {
	night = { "🌙", "Night" }, day = { "☀️", "Day" }, rave = { "🎧", "Rave" }, weather = { "🌦️", "Weather" }, banner = { "📢", "Message" },
	coins = { "💰", "2x Coins" }, season = { "🍂", "Season" }, fireworks = { "🎆", "Fireworks" }, storm = { "🌪️", "Tornado" },
	meet = { "🚗", "Car Meet" }, race = { "🏁", "Grand Prix" }, snow = { fightIcon, fightName },
}
local showing: string? = nil -- the show whose screen is open
local pick = { mins = "15", sky = "night", weather = "rain", season = "winter", ef = "random", message = "" }

-- h:mm:ss or m:ss.
local function left(ms: number): string
	local sec = math.max(0, math.ceil(ms / 1000))
	local h, m, ss = sec // 3600, (sec % 3600) // 60, sec % 60
	return if h > 0 then string.format("%d:%02d:%02d", h, m, ss) else string.format("%d:%02d", m, ss)
end

-- A screen inside a page: a back button, its picture and name.
local function backRow(list: Instance, icon: string, title: string, back: () -> ()): Frame
	local r = strip(list, 50, "Back")
	local _, face = Ui.button({ Name = "BackKey", Position = UDim2.fromOffset(0, 2), Size = UDim2.fromOffset(48, 42), Parent = r }, "garage", back, { radius = 12, stroke = 2.5, drop = 3 })
	Icons.draw("back", face, 20, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	Ui.emojiIcon({ Name = "Icon", Text = icon, TextSize = 30, Position = UDim2.fromOffset(60, 2), Size = UDim2.fromOffset(40, 42), Parent = r })
	Ui.text({ Name = "Title", Text = title, TextSize = 27, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(108, 2), Size = UDim2.new(1, -110, 0, 42), Parent = r })
	return r
end

-- Starts a show. Returns whether it's on.
local function start(id: string): boolean
	local payload: { [string]: any } = {}
	if string.match(pick.message, "%S") then
		payload.message = pick.message
	end
	local mins = tonumber(pick.mins) or 15
	if id == "party" then
		-- (The message goes with the first, so it's shown once.)
		if not call("liveStart", "night", mins, payload) then
			return false
		end
		local rave = call("liveStart", "rave", mins, {})
		local works = call("liveStart", "fireworks", 5, {})
		local bits = call("liveStart", "confetti", 1, {})
		return rave and works and bits
	elseif id == "sky" then
		return (call("liveStart", pick.sky, mins, payload))
	elseif id == "weather" then
		payload.kind = pick.weather
	elseif id == "season" then
		payload.season = pick.season
	elseif id == "storm" then
		return (call("liveStart", "storm", 7, { ef = if pick.ef == "random" then math.random(0, 5) else tonumber(pick.ef) }))
	elseif id == "meet" or id == "race" or id == "snow" then
		return (call("liveStart", "hubevent", 10, { id = id }))
	elseif id == "fireworks" then
		return (call("liveStart", "fireworks", 5, {}))
	elseif id == "coins" then
		return (call("liveStart", "coins", 60, { message = "2x Coins for everyone for 1 hour!" }))
	elseif id == "confetti" then
		return (call("liveStart", "confetti", 1, {}))
	elseif id == "banner" and payload.message == nil then
		say("Write the message first.")
		return false
	end
	return (call("liveStart", id, mins, payload))
end

local function pageShow(list: Instance, show: Show, redraw: (boolean?) -> ())
	backRow(list, show.icon, show.label, function()
		showing = nil
		redraw(true)
	end)
	note(list, show.what)
	if show.id == "sky" then
		tiles(list, 2, 84, {
			{ icon = "🌃", label = "Night", on = pick.sky == "night", go = function()
				pick.sky = "night"
				redraw()
			end },
			{ icon = "☀️", label = "Day", on = pick.sky == "day", go = function()
				pick.sky = "day"
				redraw()
			end },
		})
	elseif show.id == "weather" or show.id == "season" then
		local field = show.id
		local items: { Tile } = {}
		for _, k in if field == "weather" then SKIES else SEASONS do
			table.insert(items, { icon = k[2], label = k[3], on = (pick :: any)[field] == k[1], go = function()
				(pick :: any)[field] = k[1]
				redraw()
			end })
		end
		tiles(list, if field == "weather" then 5 else 4, 84, items)
	elseif show.id == "storm" then
		heading(list, "How strong?")
		local items = { { id = "random", label = "Surprise" } }
		for _, r in Storms.RATINGS do
			table.insert(items, { id = tostring(r.ef), label = r.name })
		end
		choices(list, items, pick.ef, function(v)
			pick.ef = v
			redraw()
		end)
	end
	if show.message then
		heading(list, if show.id == "banner" then "Your message" else "Say something? (optional)")
		local r = strip(list, 48, "Message")
		local b = box(r, "Type here", UDim2.fromOffset(2, 2), UDim2.new(1, -4, 0, 42))
		b.Name = "MessageBox"
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.Text = pick.message
		b:GetPropertyChangedSignal("Text"):Connect(function()
			if #b.Text > 120 then
				b.Text = string.sub(b.Text, 1, 120)
			end
			pick.message = b.Text
		end)
		if show.id == "banner" then
			local lines: { Tile } = {}
			for _, line in QUICK_LINES do
				table.insert(lines, { label = line, go = function()
					pick.message = line
					redraw()
				end })
			end
			tiles(list, 3, 42, lines)
		end
	end
	if show.length then
		heading(list, "How long?")
		choices(list, LENGTHS, pick.mins, function(v)
			pick.mins = v
			redraw()
		end)
	end
	local function go()
		if start(show.id) then
			pick.message = ""
			showing = nil
			say(`{show.icon} {show.label} is on in every server!`)
			redraw(true)
		end
	end
	big(list, "START FOR EVERYONE", "green", function()
		if show.id == "coins" then
			sure(show.icon, "Start 2x Coins?", "Everyone gets 2x coins for 1 hour.", "Start", go)
		else
			go()
		end
	end)
end

local function pageEvents(list: Instance, redraw: (boolean?) -> ())
	for _, s in SHOWS do
		if s.id == showing then
			pageShow(list, s, redraw)
			return
		end
	end
	local ok, got = call("live")
	local events = if ok and type(got) == "table" and type(got.list) == "table" then got.list else {}
	-- The server's clock to this device's.
	local skew = if ok and type(got) == "table" and type(got.now) == "number" then DateTime.now().UnixTimestampMillis - got.now else 0
	local function now(): number
		return DateTime.now().UnixTimestampMillis - skew
	end
	local running: { any } = {}
	for _, e in events do
		local to = e.to
		if e.kind == "storm" then
			-- (Its place in the timetable lasts longer than the tornado does.)
			to = math.min(to, e.from + Storms.LENGTH * 1000)
		end
		if e.from <= now() and now() < to and e.kind ~= "confetti" then
			table.insert(running, { e = e, to = to })
		end
	end
	if #running > 0 then
		heading(list, "Live now")
		local timers: { [TextLabel]: number } = {}
		for _, it in running do
			local e = it.e
			local p = if type(e.payload) == "table" then e.payload else {}
			local look = LIVE[if e.kind == "hubevent" then p.id else e.kind] or { "✨", e.kind }
			local name = look[2]
			for _, k in if e.kind == "weather" then SKIES elseif e.kind == "season" then SEASONS else {} do
				if k[1] == p.kind or k[1] == p.season then
					look, name = { k[2] }, k[3]
				end
			end
			if e.kind == "storm" and type(p.ef) == "number" then
				name = `EF{p.ef} tornado`
			end
			local c = card(list, 54)
			Ui.emojiIcon({ Text = look[1], TextSize = 28, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 40, 1, 0), Parent = c })
			words(c, name, 60, 230)
			local t = Ui.text({ Name = "Left", Text = left(it.to - now()), Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.BLUE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -118, 0, 0), Size = UDim2.new(0, 100, 1, 0), Parent = c })
			timers[t] = it.to
			-- (A tornado can't be called off: it blows itself out.)
			if e.kind ~= "storm" then
				key(c, "END", 10, 96, "broke", function()
					if call("liveEnd", e.kind) then
						say(`{name} is over`)
						redraw()
					end
				end)
			end
		end
		task.spawn(function()
			-- (Until the page is redrawn or closed, which destroys them.)
			local alive = true
			while alive do
				task.wait(1)
				alive = false
				for l, to in timers do
					if l.Parent then
						alive = true
						Ui.setText(l, left(to - now()))
					end
				end
			end
		end)
	end
	heading(list, "Start for everyone")
	local items: { Tile } = {}
	-- (The 2x Coins hour has a wide key of its own above the grid.)
	tiles(list, 1, 48, { { label = "💰 2x Coins hour", kind = "garage", go = function()
		showing = "coins"
		redraw(true)
	end } })
	for _, s in SHOWS do
		if s.id == "coins" then
			continue
		end
		table.insert(items, { icon = s.icon, label = s.label, go = function()
			showing = s.id
			redraw(true)
		end })
	end
	tiles(list, 4, 96, items)
end

-- ---------- Go: anywhere in the world ----------
local goTab = "places"
local EXTRA_PLACES = {
	{ id = "raceway", name = "Raceway", icon = "🏁" },
	{ id = "stuntpark", name = "Stunt Park", icon = "🛹" },
	{ id = "soccer", name = "Car Soccer", icon = "⚽" },
}
local function went(ok: boolean, how: any)
	if not ok then
		return
	end
	-- (In a car the HUD's own "Driving" switch takes the camera; on foot it's done here.)
	if how ~= "drive" and not TownCamera.isWalking() then
		TownCamera.setWalking(true, true)
	end
	shut()
end

local function pageGo(list: Instance, redraw: (boolean?) -> ())
	choices(list, { { id = "places", label = "Places" }, { id = "secrets", label = "Secrets" }, { id = "plots", label = "Plots" } }, goTab, function(v)
		goTab = v
		redraw(true)
	end)
	local me = player.UserId
	local items: { Tile } = {}
	local function place(id: string, name: string, icon: string)
		table.insert(items, { icon = icon, label = name, go = function()
			went(call("place", me, id))
		end })
	end
	if goTab == "places" then
		table.insert(items, { icon = "⛲", label = "Hub", go = function()
			went(call("tp", me, "hub"))
		end })
		if Storms.active(workspace:GetServerTimeNow()) then
			place("storm", "The tornado", "🌪️")
		end
		for _, p in EXTRA_PLACES do
			place(p.id, p.name, p.icon)
		end
		for _, p in Places.LIST do
			if p.warp or string.sub(p.id, 1, 5) == "camp_" then
				place(p.id, p.name, p.icon)
			end
		end
	elseif goTab == "secrets" then
		note(list, "Going there counts as finding it, prize and all.")
		for _, p in Places.SECRETS do
			if not p.deep then
				place(p.id, p.name, p.icon)
			end
		end
	else
		for i = 1, info.plots or 0 do
			table.insert(items, { label = `Plot {i}`, go = function()
				went(call("tp", me, "plot", i - 1))
			end })
		end
	end
	tiles(list, if goTab == "plots" then 5 else 3, if goTab == "plots" then 48 else 92, items)
end

-- ---------- Players ----------
local opened = false -- one player's own screen, not the list
local playerTab = "help"
local carFilter = ""
local inspected: any = nil

local function face(parent: Instance, userId: number, size: number, x: number)
	local pic = Ui.new("Frame", { Name = "Face", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#d3e2f5"), Parent = parent }, { Ui.round() })
	Ui.new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=60&h=60`, Parent = pic }, { Ui.round() })
end

local SIZES = { { id = "0.5", label = "Tiny" }, { id = "1", label = "Normal" }, { id = "2.5", label = "Giant" } }
local function sizeRow(list: Instance, userId: number, redraw: (boolean?) -> ())
	heading(list, "Size")
	local c = cardOf(userId) or {}
	choices(list, SIZES, tostring(c.size or 1), function(v)
		if call("size", userId, tonumber(v)) then
			redraw()
		end
	end)
end

local function tabHelp(list: Instance, c: any, who: string, redraw: (boolean?) -> ())
	local me = target == player.UserId
	local items: { Tile } = {}
	if not me then
		table.insert(items, { icon = "🏃", label = "Go to them", go = function()
			went(call("tp", player.UserId, "player", target))
		end })
		table.insert(items, { icon = "👋", label = "Bring here", go = function()
			if call("bring", target) then
				say(`{who} is on the way`)
			end
		end })
	end
	table.insert(items, { icon = "🏡", label = "Unstick", go = function()
		if call("unstick", target) then
			say(`{who} {if target == player.UserId then "are" else "is"} back in town`)
			if me then
				shut()
			end
		end
	end })
	if not me then
		table.insert(items, { icon = "🕊️", label = if c.canFly then "Fly is ON" else "Let them fly", on = c.canFly, go = function()
			if call("flight", target, not c.canFly) then
				say(if c.canFly then `{who} can't fly now` else `{who} can fly now!`)
				redraw()
			end
		end })
	end
	table.insert(items, { icon = "🧳", label = "Send a visitor", go = function()
		if call("visitor", target) then
			if me then
				task.delay(0.3, Visitors.ask)
			end
			say("A visitor is on the way")
		end
	end })
	tiles(list, 3, 92, items)
	sizeRow(list, target, redraw)
end

local FIELDS = { { "coins", "Coins", "coin" }, { "bucks", "Gems", "bucks" }, { "parts", "Parts", "parts" }, { "xp", "XP", "bolt" }, { "level", "Level", "star" } }
local QUICK = { { "1M coins", "coins", 1e6 }, { "10K gems", "bucks", 1e4 }, { "1K parts", "parts", 1e3 }, { "1 level", "level", 1 } }

local function tabGive(list: Instance, c: any, who: string, redraw: (boolean?) -> ())
	local me = target == player.UserId
	local function change(op: string, field: string, v: number, what: string)
		local function go()
			if call(op, target, field, v) then
				say(if op == "give" then `{who} got {what}` else `{who} now {if me then "have" else "has"} {what}`)
				redraw()
			end
		end
		sure("🎁", if op == "give" then "Give this?" else "Change this?", if op == "give" then `{who} {if me then "get" else "gets"} {what}.` else `{who} will have {what}.`, "Yes", go)
	end
	local quick: { Tile } = {}
	for _, q in QUICK do
		table.insert(quick, { label = "+" .. (q[1] :: string), kind = "garage", go = function()
			change("give", q[2] :: string, q[3] :: number, q[1] :: string)
		end })
	end
	tiles(list, 4, 46, quick)
	for _, f in FIELDS do
		local field, name = f[1], f[2]
		local r = card(list, 56)
		local pic = Icons.picture(f[3], r, 30)
		pic.AnchorPoint = Vector2.new(0, 0.5)
		pic.Position = UDim2.new(0, 12, 0.5, 0)
		words(r, `{name}  {Ui.commas(c[field] or 0)}`, 52, 380)
		local input = box(r, "Amount", UDim2.new(1, -364, 0.5, -19), UDim2.fromOffset(150, 38))
		local function typed(): number?
			local v = amount(input.Text)
			if not v then
				say("Type an amount, like 500 or 10k.")
			end
			return v
		end
		key(r, "GIVE", 108, 96, "green", function()
			local v = typed()
			if v then
				change("give", field, v, `{Ui.commas(v)} {name}`)
			end
		end)
		key(r, "SET", 10, 88, "garage", function()
			local v = typed()
			if v then
				change("set", field, v, `{Ui.commas(v)} {name}`)
			end
		end)
	end
end

local function tabCars(list: Instance, who: string, redraw: (boolean?) -> ())
	local me = target == player.UserId
	local function gift(what: string, go: () -> ())
		sure("🎁", "Give this?", `{who} {if me then "get" else "gets"} {what}.`, "Yes", go)
	end
	local crates: { Tile } = {}
	for _, n in { 1, 10 } do
		local what = if n == 1 then "1 Gold Crate" else `{n} Gold Crates`
		table.insert(crates, { label = "+" .. what, kind = "garage", go = function()
			gift(what, function()
				if call("crate", target, n) then
					say(`{what} waiting at the Crate Depot`)
				end
			end)
		end })
	end
	tiles(list, 2, 46, crates)
	local s = strip(list, 48, "Search")
	local search = box(s, "Search cars", UDim2.fromOffset(2, 2), UDim2.new(1, -4, 0, 42))
	search.TextXAlignment = Enum.TextXAlignment.Left
	search.Text = carFilter
	search.FocusLost:Connect(function()
		if carFilter ~= search.Text then
			carFilter = search.Text
			redraw()
		end
	end)
	local any = false
	for _, c in info.cars do
		if carFilter == "" or string.find(string.lower(c.name .. " " .. c.id), string.lower(carFilter), 1, true) then
			any = true
			local r = card(list, 52)
			words(r, c.name, 16, 240)
			Ui.text({ Name = "Level", Text = `Level {c.level}`, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -118, 0, 0), Size = UDim2.new(0, 100, 1, 0), Parent = r })
			key(r, "GIVE", 10, 96, "green", function()
				gift(c.name, function()
					if call("car", target, c.id) then
						say(`{c.name} is in the garage`)
					end
				end)
			end)
		end
	end
	if not any then
		note(list, "No car by that name.")
	end
end

local function tabTown(list: Instance, who: string, redraw: (boolean?) -> ())
	if not (inspected and inspected.card and inspected.card.userId == target) then
		local ok, result = call("inspect", target)
		inspected = if ok then result else nil
	end
	local i = inspected
	if i then
		local facts = {
			{ "Town", i.card.town or "?" }, { "Level", tostring(i.card.level or 1) },
			{ "Buildings", tostring(i.buildings) }, { "Roads", tostring(i.roads) },
			{ "Cars", tostring(i.cars) }, { "Crates waiting", tostring(i.freeCrates) },
			{ "Races won", Ui.commas(i.racesWon or 0) }, { "Trophies", Ui.commas(i.trophies or 0) },
		}
		local rows = #facts / 2
		local r = strip(list, rows * 46 + (rows - 1) * GAP + 4, "Facts")
		for k, f in facts do
			local pos, size = cell((k - 1) % 2, 2, math.floor((k - 1) / 2) * (46 + GAP), 46)
			local c = Ui.new("Frame", { Name = "Card", Position = pos, Size = size, BackgroundColor3 = Ui.WHITE, Parent = r }, { Ui.corner(14), Ui.stroke(2, CARD_EDGE) })
			words(c, f[1], 14, 170, 17, Ui.MUTED)
			Ui.text({ Name = "Value", Text = f[2], Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, 156, 1, 0), Parent = c })
		end
	end
	heading(list, "Careful! No undo")
	local danger: { Tile } = {
		{ icon = "🧨", label = "Reset town", kind = "broke", go = function()
			sure("🧨", "Reset this town?", if target == player.UserId then "You lose everything and start over. No undo!" else `{who} loses everything and starts over. No undo!`, "Reset", function()
				if call("reset", target, "RESET") then
					say(`{who} {if target == player.UserId then "have" else "has"} a brand new town`)
					inspected = nil
					redraw()
				end
			end)
		end },
	}
	if target ~= player.UserId then
		table.insert(danger, { icon = "🚪", label = "Kick", kind = "broke", go = function()
			sure("🚪", "Kick this player?", `{who} leaves this server. They can join again.`, "Kick", function()
				if call("kick", target, "Removed by the game's owner.") then
					say(`{who} was kicked`)
					target, opened = player.UserId, false
					task.wait(0.5)
					redraw(true)
				end
			end)
		end })
	end
	tiles(list, 2, 84, danger)
end

local function pagePlayers(list: Instance, redraw: (boolean?) -> ())
	local c = cardOf(target)
	if opened and c then
		local who = if target == player.UserId then "You" else c.display
		backRow(list, "👤", if target == player.UserId then `{c.display} (you)` else c.display, function()
			opened = false
			redraw(true)
		end)
		choices(list, { { id = "help", label = "Help" }, { id = "give", label = "Money" }, { id = "cars", label = "Cars" }, { id = "town", label = "Town" } }, playerTab, function(v)
			playerTab = v
			redraw(true)
		end)
		if playerTab == "give" then
			tabGive(list, c, who, redraw)
		elseif playerTab == "cars" then
			tabCars(list, who, redraw)
		elseif playerTab == "town" then
			tabTown(list, who, redraw)
		else
			tabHelp(list, c, who, redraw)
		end
		return
	end
	opened = false
	local here = #info.players
	if here > 1 then
		tiles(list, 1, 50, { { label = "👋 Bring everyone to me", kind = "garage", go = function()
			sure("👋", "Bring everyone?", "Everyone here comes to you. Players in a race stay put.", "Bring", function()
				local ok, n = call("bringAll")
				if ok then
					say(if n == 1 then "1 player is on the way" else `{n} players are on the way`)
				end
			end)
		end } })
	end
	heading(list, if here == 1 then "Just you here" else `{here} players here`)
	local rows = table.clone(info.players)
	table.sort(rows, function(a, b)
		if (a.userId == player.UserId) ~= (b.userId == player.UserId) then
			return a.userId == player.UserId
		end
		return string.lower(a.display) < string.lower(b.display)
	end)
	for _, p in rows do
		local r = card(list, 60)
		face(r, p.userId, 44, 10)
		words(r, if p.userId == player.UserId then `{p.display} (you)` else p.display, 66, 240, 20)
		Ui.text({ Name = "Level", Text = if p.level then `Level {p.level}` else "Loading", Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -122, 0, 0), Size = UDim2.new(0, 110, 1, 0), Parent = r })
		key(r, "OPEN", 10, 100, "green", function()
			target, opened, inspected = p.userId, true, nil
			redraw(true)
		end)
	end
end

local function setSeason(name: string?)
	season.SEASON = name or realSeason.scene
	Catalog.SEASON = name or realSeason.catalog
	SeasonLook.set(name)
end

-- ---------- Me: the admin's own avatar and view ----------
local meTab = "avatar"
local SPEEDS = { 1, 2, 4, 8 }
local HOURS = { { "6am", 6 }, { "9am", 9 }, { "Noon", 12 }, { "4pm", 16 }, { "7pm", 19 }, { "10pm", 22 }, { "2am", 2 } }
local view: { hour: string?, season: string?, weather: string? } = {}

local function pageMe(list: Instance, redraw: (boolean?) -> ())
	choices(list, { { id = "avatar", label = "My avatar" }, { id = "view", label = "My view" } }, meTab, function(v)
		meTab = v
		redraw(true)
	end)
	if meTab == "avatar" then
		local flying = Flight.flying()
		tiles(list, 2, 92, {
			{ icon = "🕊️", label = if flying then "Flying" else "Fly", on = flying, go = function()
				if Flight.flying() then
					Flight.stop()
				else
					if not TownCamera.isWalking() then
						TownCamera.setWalking(true, true)
						task.wait(0.2)
					end
					if not Flight.start() then
						say("Get out of your car first, then fly.")
					end
				end
				redraw()
			end },
			{ icon = "👻", label = if noclip then "Walls are OFF" else "Walk through walls", on = noclip, go = function()
				noclip = not noclip
				if not noclip and player.Character then
					-- Back to normal: Roblox puts the body's collisions back on respawn; the torso and
					-- head are the ones that matter for walking.
					for _, d in player.Character:GetDescendants() do
						if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
							d.CanCollide = d.Name == "UpperTorso" or d.Name == "LowerTorso" or d.Name == "Torso" or d.Name == "Head"
						end
					end
				end
				redraw()
			end },
			{ icon = "📊", label = if debugOn then "Speed info is ON" else "Speed info", on = debugOn, go = function()
				debugOn = not debugOn
				debugLabel.Visible = debugOn
				redraw()
			end },
			{ icon = "⏱️", label = "Speed check", go = askSpeed },
		})
		sizeRow(list, player.UserId, redraw)
		heading(list, "Walking speed")
		local walk = {}
		for _, v in SPEEDS do
			table.insert(walk, { id = tostring(v), label = `x{v}` })
		end
		choices(list, walk, tostring(GetIn.speedScale), function(v)
			GetIn.speedScale = tonumber(v)
			pcall(GetIn.applySpeed)
			redraw()
		end)
		heading(list, "Flying speed")
		local fly = {}
		for i, v in Flight.SPEEDS do
			table.insert(fly, { id = tostring(i), label = `x{v}` })
		end
		choices(list, fly, tostring(Flight.speed()), function(v)
			Flight.setSpeed(tonumber(v))
			redraw()
		end)
		note(list, "Double-tap jump to fly or drop. Space up, Shift down.")
		return
	end
	note(list, "Only you see these. For everyone, use Events.")
	heading(list, "Time")
	local hours: { Tile } = { { label = "Real", on = view.hour == nil, go = function()
		ClockShift.frozen = nil
		view.hour = nil
		redraw()
	end } }
	for _, h in HOURS do
		table.insert(hours, { label = h[1] :: string, on = view.hour == h[1], go = function()
			local phase = (((h[2] :: number) - 12) / 24) % 1
			ClockShift.frozen = clock.nextPhaseAt(phase, DateTime.now().UnixTimestampMillis)
			view.hour = h[1] :: string
			redraw()
		end })
	end
	tiles(list, 4, 46, hours)
	heading(list, "Season")
	local seasons: { Tile } = { { icon = "🌍", label = "Real", on = view.season == nil, go = function()
		setSeason(nil)
		view.season = nil
		redraw()
	end } }
	for _, s in SEASONS do
		table.insert(seasons, { icon = s[2], label = s[3], on = view.season == s[1], go = function()
			setSeason(s[1])
			view.season = s[1]
			redraw()
		end })
	end
	tiles(list, 5, 84, seasons)
	heading(list, "Weather")
	local skies: { Tile } = { { icon = "🌍", label = "Real", on = view.weather == nil, go = function()
		TownWeather.pin(nil)
		view.weather = nil
		redraw()
	end } }
	for _, s in SKIES do
		if table.find(weather.WEATHER_KINDS, s[1]) then
			table.insert(skies, { icon = s[2], label = s[3], on = view.weather == s[1], go = function()
				if pcall(TownWeather.pin, s[1]) then
					view.weather = s[1]
				end
				redraw()
			end })
		end
	end
	tiles(list, 5, 84, skies)
end

-- ---------- Codes and like goals (server/Codes) ----------
local codeTab = "codes"
local REWARD_FIELDS = { { "coins", "Coins" }, { "bucks", "Gems" }, { "parts", "Parts" }, { "fuel", "Fuel" }, { "crates", "Crates" } }
local codeForm = { code = "", days = "", likes = "", floor = "", reward = {} :: { [string]: string } }

local function bound(b: TextBox, field: string, into: { [string]: string })
	b.Text = into[field] or ""
	b:GetPropertyChangedSignal("Text"):Connect(function()
		into[field] = b.Text
	end)
end

-- The reward's five amounts, for a new code or goal.
local function rewardRow(list: Instance)
	local r = strip(list, 48, "Reward")
	for i, f in REWARD_FIELDS do
		local pos, size = cell(i - 1, #REWARD_FIELDS, 2, 42)
		bound(box(r, f[2], pos, size), f[1], codeForm.reward)
	end
end
local function reward(): { [string]: number }?
	local out: { [string]: number } = {}
	local any = false
	for _, f in REWARD_FIELDS do
		local t = codeForm.reward[f[1]] or ""
		if string.match(t, "%S") then
			local v = amount(t)
			if not v or v < 0 then
				say(`{f[2]}: that amount won't work.`)
				return nil
			end
			if v > 0 then
				out[f[1]] = v
				any = true
			end
		end
	end
	if not any then
		say("Type at least one prize.")
		return nil
	end
	return out
end

local function pageCodes(list: Instance, redraw: (boolean?) -> ())
	choices(list, { { id = "codes", label = "Codes" }, { id = "likes", label = "Like goals" } }, codeTab, function(v)
		codeTab = v
		redraw(true)
	end)
	local ok, got = call("codes", "list")
	if not ok or type(got) ~= "table" then
		note(list, "Couldn't load the codes. Try again in a moment.")
		return
	end
	local now = got.now or DateTime.now().UnixTimestampMillis
	local function removable(title: string, prize: string, onRemove: () -> ())
		local r = card(list, 54)
		words(r, title, 16, 0).Size = UDim2.new(0.42, -16, 1, 0)
		local p = words(r, prize, 0, 0, 17, Ui.MUTED)
		p.Position = UDim2.fromScale(0.42, 0)
		p.Size = UDim2.new(0.58, -136, 1, 0)
		key(r, "REMOVE", 10, 112, "broke", onRemove)
	end
	if codeTab == "codes" then
		heading(list, "New code")
		local r = strip(list, 48, "NewCode")
		local p1, s1 = cell(0, 2, 2, 42)
		bound(box(r, "Code, like SUMMER", p1, s1), "code", codeForm :: any)
		local p2, s2 = cell(1, 2, 2, 42)
		bound(box(r, "Days (blank: no end)", p2, s2), "days", codeForm :: any)
		rewardRow(list)
		big(list, "SAVE CODE", "green", function()
			local prize = reward()
			if not prize then
				return
			end
			local days = if string.match(codeForm.days, "%S") then amount(codeForm.days) else 0
			if days == nil then
				say("Days run from 1 to 365 (or blank for no end).")
				return
			end
			local code = codeForm.code
			sure("🎟", "Save this code?", `Every player can use {string.upper(code)} once.`, "Save", function()
				if call("codes", "set", code, { reward = prize, days = days }) then
					say(`Code {string.upper(code)} is live`)
					codeForm.code, codeForm.days = "", ""
					redraw()
				end
			end)
		end)
		local codes = got.codes or {}
		heading(list, if #codes == 0 then "No codes yet" else "Codes now")
		for _, c in codes do
			local ends = ""
			if c.ends then
				local more = c.ends - now
				ends = if more <= 0 then " (ended)" elseif more < 86400000 then ` ({math.ceil(more / 3600000)}h left)` else ` ({math.floor(more / 86400000)}d left)`
			end
			removable(c.code .. ends, c.text, function()
				sure("🎟", "Remove this code?", `{c.code} stops working for everyone.`, "Remove", function()
					if call("codes", "remove", c.code) then
						say(`Removed {c.code}`)
						redraw()
					end
				end)
			end)
		end
		return
	end
	local c = card(list, 56)
	Ui.emojiIcon({ Text = "👍", TextSize = 28, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 40, 1, 0), Parent = c })
	words(c, `{Ui.commas(got.count or 0)} likes`, 60, 170, 22)
	key(c, "CHECK NOW", 10, 140, "garage", function()
		if call("codes", "poll") then
			redraw()
		end
	end)
	heading(list, "New goal")
	local r = strip(list, 48, "NewGoal")
	bound(box(r, "How many likes?", UDim2.fromOffset(2, 2), UDim2.new(1, -4, 0, 42)), "likes", codeForm :: any)
	rewardRow(list)
	big(list, "SAVE GOAL", "green", function()
		local prize = reward()
		local likes = amount(codeForm.likes)
		if not prize then
			return
		end
		if not likes or likes < 1 then
			say("Type a number of likes.")
			return
		end
		sure("👍", "Save this goal?", `Every player gets the prize at {Ui.commas(likes)} likes.`, "Save", function()
			if call("codes", "goal", likes, prize) then
				say(`Goal at {Ui.commas(likes)} likes saved`)
				codeForm.likes = ""
				redraw()
			end
		end)
	end)
	local goals = got.goals or {}
	heading(list, if #goals == 0 then "No goals yet" else "Goals now")
	for _, g in goals do
		removable(`{if (got.count or 0) >= g.likes then "✅" else "🔒"} {Ui.commas(g.likes)} likes`, g.text, function()
			sure("👍", "Remove this goal?", `The {Ui.commas(g.likes)} likes prize goes away.`, "Remove", function()
				if call("codes", "removeGoal", g.likes) then
					say(`Removed the {Ui.commas(g.likes)} likes goal`)
					redraw()
				end
			end)
		end)
	end
	heading(list, "Pretend likes (for testing)")
	local fr = card(list, 56)
	words(fr, if got.likesFloor then `At least {Ui.commas(got.likesFloor)}` else "Off", 16, 330)
	bound(box(fr, "0 turns it off", UDim2.new(1, -308, 0.5, -19), UDim2.fromOffset(190, 38)), "floor", codeForm :: any)
	key(fr, "SET", 10, 96, "garage", function()
		local n = amount(codeForm.floor)
		if not n or n < 0 then
			say("Type a number of likes.")
			return
		end
		sure("👍", "Pretend likes?", if n > 0 then `Players see at least {Ui.commas(n)} likes, and goals under it unlock.` else "Back to the real likes.", "Yes", function()
			if call("codes", "floor", n) then
				codeForm.floor = ""
				redraw()
			end
		end)
	end)
end

-- ---------- The panel ----------
local PAGES = {
	{ id = "events", label = "Events", build = pageEvents },
	{ id = "go", label = "Go", build = pageGo },
	{ id = "players", label = "Players", build = pagePlayers },
	{ id = "me", label = "Me", build = pageMe },
	{ id = "codes", label = "Codes", build = pageCodes },
}
local page = "events"
local open: Instance? = nil
local pageScroller: ScrollingFrame? = nil

local function close()
	if open then
		open:Destroy()
		open = nil
	end
	pageScroller = nil
end
shut = close

-- The panel opens once (with Ui.panel's open motion); switching tabs or pressing a button only
-- redraws the page inside it, so the sheet never closes and reopens (Kegan, 2026-12-18: "each tab
-- ... makes the container glitch out"). The new page is built out of sight, once the server has
-- answered, then takes the old one's place, so there's no blank moment either.
local drawn = 0 -- the latest redraw; an older one still waiting on the server gives way
local fill: (keepScroll: boolean, fetched: boolean?) -> ()
fill = function(keepScroll: boolean, fetched: boolean?)
	drawn += 1
	local mine = drawn
	if not fetched then
		refresh()
	end
	local scroller = pageScroller
	if mine ~= drawn or not (open and scroller and scroller.Parent) then
		return
	end
	local fresh = Ui.new("Frame", { Name = "Fresh", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0) })
	made = 0
	for _, p in PAGES do
		if p.id == page then
			local ok, err = pcall(p.build, fresh, function(top: boolean?)
				task.spawn(fill, not top)
			end)
			if not ok then
				warn(`[Cartopia] admin page {page}: {err}`)
			end
		end
	end
	if mine ~= drawn or not scroller.Parent then
		fresh:Destroy()
		return
	end
	local at = scroller.CanvasPosition
	for _, c in scroller:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for _, c in fresh:GetChildren() do
		c.Parent = scroller
	end
	fresh:Destroy()
	scroller.CanvasPosition = if keepScroll then at else Vector2.zero
end

local TABS_H = 52
local function show()
	if open then
		return
	end
	fitRoot()
	showing, opened = nil, false
	local overlay, _sheet, body = Ui.panel(root, "Admin", { onClose = close, width = 760, height = 660, bodyTop = 0 })
	open = overlay
	pageScroller = Ui.scroller({ Name = "Page", Position = UDim2.fromOffset(0, TABS_H + 4), Size = UDim2.new(1, 0, 1, -TABS_H - 4), Parent = body })
	Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pageScroller })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, LIST_PAD), PaddingRight = UDim.new(0, LIST_PAD), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 10), Parent = pageScroller })
	Ui.tabs(body, PAGES :: any, page, function(id: string)
		page = id
		showing, opened = nil, false
		fill(false)
	end, { textSize = 18, size = UDim2.new(1, 0, 0, TABS_H) })
	fill(false)
end

-- The little button only the admin has: a spanner on the left edge, under the top bar.
local toggle = Ui.button({ Name = "AdminButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(40, 40), Parent = holder }, "navy", function()
	if open then
		close()
	else
		show()
	end
end, { radius = 12, stroke = 2, drop = 2, text = "🛠", textSize = 20 })
toggle:SetAttribute("NoMotion", true)

-- It sits just under the HUD's Robux STORE button (or the counters), in the strip on the left that
-- nothing else uses, and steps aside while any menu, page or pop-up covers the screen: it sat over
-- the Cars list and the STORE label on a phone (Kegan, 2026-12-14: "somewhere that doesn't
-- interfere with any menu or my HUD whatsoever"). Shown again with the admin panel open, to close it.
local toggleHolder = toggle :: GuiObject
local function placeToggle()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	if not (root and root:IsA("GuiObject")) then
		return
	end
	local covered = Flight.menuOpen(root)
	-- The button lives in the HUD's own top-left block, in the HUD's units, so it lines up with
	-- STORE and scales with it on every screen (measured from this screen it sat over the STORE
	-- label on Kegan's laptop, 2026-12-18). Centred under the STORE tile, a clear gap below its label.
	local left = root:FindFirstChild("Left")
	if left and toggleHolder.Parent ~= left then
		toggleHolder.Parent = left
	end
	local function bottom(name: string): number?
		local g = left and left:FindFirstChild(name)
		if g and g:IsA("GuiObject") and g.Visible then
			return g.Position.Y.Offset + g.Size.Y.Offset
		end
		return nil
	end
	local store = left and left:FindFirstChild("RobuxStore")
	local storeBottom = bottom("RobuxStore")
	-- (RobuxStore is 84 wide with its 72 tile 6 in: the tile's middle is 46 from Left's edge.)
	local midX = if store and store:IsA("GuiObject") then store.Position.X.Offset + store.Size.X.Offset / 2 else 46
	local y = storeBottom or bottom("HubEventPill") or bottom("Pills") or 134
	toggleHolder.AnchorPoint = Vector2.new(0.5, 0)
	toggleHolder.Position = UDim2.fromOffset(midX, y + 12)
	-- (Away in a secret place too, like the town's own buttons: client/Hud EXPLORE_HIDE.)
	toggleHolder.Visible = open ~= nil or not (covered or Exploring.active())
end
task.spawn(function()
	while toggle.Parent do
		pcall(placeToggle)
		task.wait(0.2)
	end
end)

toastLabel = Ui.text({
	Name = "AdminToast",
	Visible = false,
	Text = "",
	TextSize = 16,
	Body = true,
	ZIndex = 60,
	TextWrapped = true,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(520, 44),
	BackgroundTransparency = 0.2,
	BackgroundColor3 = Color3.fromHex("#0a1630"),
	Parent = root,
})
Ui.corner(10).Parent = toastLabel :: any

task.spawn(function()
	SpeedTour.offer(speedDeps, function(): boolean
		local pg = player:FindFirstChildOfClass("PlayerGui")
		local hud = pg and pg:FindFirstChild("Cartopia")
		local hudRoot = hud and hud:FindFirstChild("Root")
		return hudRoot ~= nil and hudRoot:IsA("GuiObject") and not open and not Flight.menuOpen(hudRoot)
	end, askSpeed)
end)
