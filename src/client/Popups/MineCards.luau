--!strict
-- Canary Deep's cards (shared/Mine): a page of Birdie Pettibone's logbook as it's found, all four of
-- them together, and the mine's map, where you pick the room to ride to. client/Mine opens them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Mine = require(Shared:WaitForChild("Mine")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local RidePhoto = require(script.Parent.Parent.RidePhoto) :: any

local MineCards = {}

local INK = Color3.fromHex("#4a2f1b")
local PAPER, LINE = Color3.fromHex("#fbf1d6"), Color3.fromHex("#c9a86a")
local GOOD, BAD = Color3.fromHex("#3f9b4f"), Color3.fromHex("#c43f3a")
local saved: any = nil
local up: (() -> ())? = nil -- shuts the card that's up

function MineCards.showing(): boolean
	return up ~= nil
end
function MineCards.close()
	if up then
		up()
	end
end
local function shut(overlay: Instance, after: (() -> ())?): () -> ()
	local closed = false
	local function close()
		if not closed then
			closed = true
			up = nil
			Kit.dismiss(overlay :: any)
			if after then
				after()
			end
		end
	end
	up = close
	-- (However it goes, whoever's waiting on it carries on.)
	overlay.Destroying:Connect(close)
	return close
end

local function bar(parent: Instance, name: string, x: number, y: number, w: number, h: number, c: string, turn: number?): Frame
	return Ui.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), Rotation = turn or 0, BackgroundColor3 = Color3.fromHex(c), BorderSizePixel = 0, Parent = parent }) :: Frame
end
-- One of the four signs, as it looks on a track that's sound and on one that isn't.
function MineCards.sign(parent: Instance, sign: string, good: boolean, at: UDim2, w: number, h: number)
	local f = Ui.new("Frame", { Name = `{sign}{if good then "Good" else "Bad"}`, Position = at, Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromHex("#5b4a40"), ClipsDescendants = true, Parent = parent }, { Ui.corner(12), Ui.stroke(3, if good then GOOD else BAD) })
	if sign == "rails" then
		for k = 0, 3 do
			bar(f, "Tie", 0.5, 0.16 + k * 0.23, 0.62, 0.1, "#a8754a")
		end
		for _, a in { 0.32, 0.68 } do
			bar(f, "Rail", a, 0.5, 0.07, 1, if good then "#f4f9fc" else "#a04c22")
		end
		if not good then
			for k = 0, 3 do
				bar(f, "Rust", if k % 2 == 0 then 0.33 else 0.67, 0.2 + k * 0.2, 0.09, 0.07, "#6f2f12")
			end
		end
	elseif sign == "props" then
		bar(f, "Dark", 0.5, 0.62, 0.5, 0.76, "#1b1412")
		for _, a in { 0.22, 0.78 } do
			bar(f, "Post", a, 0.58, 0.13, 0.84, if good then "#b57d4d" else "#7f5433", if good then 0 else (a - 0.5) * 12)
			if good then
				bar(f, "Notch", a, 0.48, 0.14, 0.05, "#ffe9a8")
				bar(f, "Notch", a, 0.6, 0.14, 0.05, "#ffe9a8")
			else
				for k = 0, 3 do
					bar(f, "Crack", a + (k % 2 - 0.5) * 0.035, 0.36 + k * 0.13, 0.025, 0.15, "#120a06", if k % 2 == 0 then 24 else -24)
				end
			end
		end
		bar(f, "Cap", 0.5, 0.17, 0.82, 0.14, if good then "#c48b58" else "#7f5433", if good then 0 else 4)
	elseif sign == "water" then
		bar(f, "Bed", 0.5, 0.5, 0.5, 1, if good then "#2f9fc4" else "#c0a582")
		for k = 0, 4 do
			if good then
				bar(f, "Glint", 0.4 + (k * 0.37) % 0.22, 0.12 + k * 0.19, 0.035, 0.16, "#d8f7ff")
			else
				bar(f, "DryCrack", 0.42 + (k * 0.31) % 0.18, 0.12 + k * 0.19, 0.022, 0.17, "#5d4b3b", if k % 2 == 0 then 32 else -28)
			end
		end
		for k = 0, 7 do
			bar(f, "Stone", if k % 2 == 0 then 0.22 else 0.78, 0.08 + math.floor(k / 2) * 0.28, 0.13, 0.15, if k % 3 == 0 then "#8d7a6d" else "#76655a", k * 20)
		end
	else
		bar(f, "Cage", 0.5, 0.86, 0.6, 0.07, "#d9a236")
		for k = 0, 4 do
			bar(f, "CageBar", 0.24 + k * 0.13, 0.5, 0.018, 0.7, "#d9a236")
		end
		bar(f, "CageTop", 0.5, 0.15, 0.6, 0.05, "#d9a236")
		Ui.emojiIcon({ Name = "Bird", Text = "🐤", TextSize = math.floor(h * 0.46), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.46, 0.55), Size = UDim2.fromScale(0.6, 0.6), Rotation = if good then 0 else 18, TextTransparency = if good then 0 else 0.3, ZIndex = 3, Parent = f })
		if good then
			Ui.text({ Name = "Song", Text = "♪ ♫", Body = true, TextSize = math.floor(h * 0.24), TextColor3 = Color3.fromHex("#ffe05a"), Position = UDim2.fromScale(0.58, 0.02), Size = UDim2.fromScale(0.4, 0.34), ZIndex = 4, Parent = f })
		end
	end
	return f
end

-- A page as it's found. userId: whose trust it speaks of (the driver's, in the back seat).
function MineCards.pageCard(ctx: any, gallery: string, userId: number, after: (() -> ())?)
	local W, H = 580, 440
	local overlay, face = Puzzle.card(ctx, W, H)
	local S = Mine.SIGNS[Mine.SIGN_OF[gallery]]
	Kit.title(face, "Birdie's Logbook", 14, 30)
	local paper = Ui.new("Frame", { Name = "Paper", Position = UDim2.fromOffset(28, 62), Size = UDim2.new(1, -56, 0, 300), BackgroundColor3 = PAPER, Parent = face }, { Ui.corner(14), Ui.stroke(2.5, LINE) })
	for i, good in { true, false } do
		local y = 16 + (i - 1) * 104
		MineCards.sign(paper, Mine.SIGN_OF[gallery], good, UDim2.fromOffset(18, y), 124, 92)
		Ui.text({ Name = if good then "GoodWord" else "BadWord", Text = if good then "SAFE" else "TURN BACK", TextSize = 22, TextColor3 = if good then GOOD else BAD, Stroke = 0, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(162, y + 6), Size = UDim2.new(1, -180, 0, 26), Parent = paper })
		Ui.text({ Name = "Says", Text = if good then S.good else S.bad, Body = true, TextSize = 21, TextColor3 = INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(162, y + 34), Size = UDim2.new(1, -180, 0, 54), Parent = paper })
	end
	Ui.new("Frame", { Name = "Rule", Position = UDim2.fromOffset(18, 226), Size = UDim2.new(1, -36, 0, 2), BackgroundColor3 = LINE, BorderSizePixel = 0, Parent = paper })
	Ui.text({ Name = "Note", Text = Mine.note(userId, gallery), Body = true, TextSize = 21, TextColor3 = Color3.fromHex("#8a3a5e"), TextWrapped = true, Position = UDim2.fromOffset(18, 232), Size = UDim2.new(1, -36, 0, 60), Parent = paper })
	local close = shut(overlay, after)
	Kit.buttons(face, H - 62, { { text = "Keep it", kind = "green", go = close } })
end

-- The whole logbook: four pages, the ones still to find saying where they are.
function MineCards.bookCard(ctx: any, pages: { [string]: boolean }, userId: number, after: (() -> ())?)
	local W, H = 720, 520
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Birdie's Logbook", 12, 30)
	for i, g in Mine.GALLERIES do
		local got = pages[g] == true
		local S = Mine.SIGNS[Mine.SIGN_OF[g]]
		local x, y = 24 + ((i - 1) % 2) * 340, 58 + math.floor((i - 1) / 2) * 196
		local p = Ui.new("Frame", { Name = `Page{i}`, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(332, 186), BackgroundColor3 = if got then PAPER else Color3.fromHex("#dfcfa8"), Parent = face }, { Ui.corner(14), Ui.stroke(2.5, LINE) })
		if got then
			Ui.text({ Name = "Name", Text = S.name, TextSize = 22, TextColor3 = INK, Stroke = 0, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 26), Parent = p })
			MineCards.sign(p, Mine.SIGN_OF[g], true, UDim2.fromOffset(40, 40), 116, 72)
			MineCards.sign(p, Mine.SIGN_OF[g], false, UDim2.fromOffset(176, 40), 116, 72)
			Ui.text({ Name = "Note", Text = Mine.note(userId, g), Body = true, TextSize = 18, TextColor3 = Color3.fromHex("#8a3a5e"), TextWrapped = true, Position = UDim2.fromOffset(12, 118), Size = UDim2.new(1, -24, 0, 62), Parent = p })
		else
			Ui.text({ Name = "Missing", Text = "Page missing", TextSize = 24, TextColor3 = Color3.fromHex("#8d7747"), Stroke = 0, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 30), Parent = p })
			Ui.text({ Name = "Where", Text = `Down a dead end in {Mine.ROOMS[g].name}`, Body = true, TextSize = 19, TextColor3 = Color3.fromHex("#8d7747"), TextWrapped = true, Position = UDim2.fromOffset(16, 90), Size = UDim2.new(1, -32, 0, 48), Parent = p })
		end
	end
	local close = shut(overlay, after)
	Kit.buttons(face, H - 62, { { text = "Close", kind = "green", go = close } })
end

local HUE = { violet = "#ff7ae0", mill = "#ffb13d", sump = "#4fe0a0", black = "#6ab8ff" }
-- A cut gem: a turned square with a lighter facet.
function MineCards.gem(parent: Instance, x: number, y: number, size: number, colour: string?): Frame
	local g = Ui.new("Frame", { Name = "Gem", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), Rotation = 45, BackgroundColor3 = Color3.fromHex(colour or "#3a3230"), Parent = parent }, { Ui.corner(math.floor(size * 0.22)), Ui.stroke(2, Color3.fromHex("#1d1512")) })
	if colour then
		Ui.new("Frame", { Name = "Facet", Position = UDim2.fromScale(0.14, 0.14), Size = UDim2.fromScale(0.34, 0.34), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.35, Parent = g }, { Ui.corner(math.floor(size * 0.1)) })
	end
	return g
end
-- A page's little sheet: cream once it's found.
function MineCards.leaf(parent: Instance, x: number, y: number, h: number, got: boolean): Frame
	local f = Ui.new("Frame", { Name = "Leaf", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(h * 0.78, h), BackgroundColor3 = if got then Color3.fromHex("#fbf1d6") else Color3.fromHex("#3a3230"), Parent = parent }, { Ui.corner(4), Ui.stroke(2, Color3.fromHex("#1d1512")) })
	for k = 0, 2 do
		Ui.new("Frame", { Name = "Line", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.28 + k * 0.22), Size = UDim2.new(0.64, 0, 0, 2), BackgroundColor3 = if got then Color3.fromHex("#8a6a48") else Color3.fromHex("#5a4f49"), BorderSizePixel = 0, Parent = f })
	end
	return f
end
MineCards.HUE = HUE

-- The map: every room that's been reached, its gems and page, and a way to ride there.
function MineCards.mapCard(ctx: any, s: any, ride: (string) -> (), book: () -> ())
	local rooms = { "violet", "mill", "sump", "black", "deep", "car" }
	local ROW = 58
	local W, H = 640, 66 + #rooms * ROW + 72
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Where to?", 12, 30)
	local close = shut(overlay)
	local nextOne = Mine.nextRoom(s)
	if nextOne == "climb" then
		nextOne = "car" -- (the way out starts in the workshop)
	end
	for i, id in rooms do
		local R = Mine.ROOMS[id]
		local open = Mine.can(s, id)
		local row = Ui.new("Frame", { Name = id, Position = UDim2.fromOffset(24, 58 + (i - 1) * ROW), Size = UDim2.new(1, -48, 0, ROW - 8), BackgroundColor3 = if open then PAPER else Color3.fromHex("#d8c8a2"), Parent = face }, { Ui.corner(12), Ui.stroke(2.5, if id == nextOne and open then Color3.fromHex("#e8902c") else LINE) })
		Ui.emojiIcon({ Name = "Icon", Text = if open then R.icon else "🔒", TextSize = 26, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 42, 1, 0), Parent = row })
		Ui.text({ Name = "Name", Text = R.name, TextSize = 24, TextColor3 = if open then INK else Color3.fromHex("#8d7747"), Stroke = 0, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(0, 230, 1, 0), Parent = row })
		if HUE[id] then
			local n = 0
			for _, q in Mine.VEINS do
				if q.gallery == id then
					n += 1
					MineCards.gem(row, 306 + n * 30, (ROW - 8) / 2, 17, if s.veins[q.id] then HUE[id] else nil)
				end
			end
			MineCards.leaf(row, 306 + 4 * 30 + 6, (ROW - 8) / 2, 27, s.pages[id] == true)
		end
		if open then
			Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(102, 36), Parent = row }, "RIDE", if id == nextOne then "green" else "garage", function()
				close()
				ride(id)
			end, 19)
		end
	end
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close }, { text = "Logbook", kind = "gold", go = function()
		close()
		book()
	end } })
end

-- ---- Opened by client/Mine -----------------------------------------------------------------------------------------

function MineCards.page(gallery: string, userId: number, after: (() -> ())?)
	if saved then
		MineCards.close()
		MineCards.pageCard(saved, gallery, userId, after)
	elseif after then
		after()
	end
end
function MineCards.book(pages: { [string]: boolean }, userId: number?)
	if saved and not up then
		MineCards.bookCard(saved, pages, userId or Players.LocalPlayer.UserId)
	end
end
function MineCards.map(s: any, ride: (string) -> ())
	if saved and not up then
		MineCards.mapCard(saved, s, ride, function()
			task.delay(0.3, function()
				MineCards.book(s.pages)
			end)
		end)
	end
end

-- (All twelve veins: the coins, the gems and the Geode paint.)
function MineCards.prizeCard(ctx: any, done: () -> ())
	local P = (require(Shared:WaitForChild("MineVeins")) :: any).PRIZE
	local Jackpot = require(script.Parent.Jackpot) :: any
	Jackpot.show(ctx, {
		head = "All 12 gem veins!",
		banner = Jackpot.BANNER and Jackpot.BANNER.gold,
		gems = P.gems,
		tiles = { { pic = "coin", value = P.coins }, { pic = "skin:" .. P.skin, label = P.skinName, weight = 1.4 } },
		button = "Awesome!",
		sound = (require(script.Parent.Parent.Sounds.Sfx) :: any).win,
	}, done)
end
function MineCards.prize()
	local ctx = saved
	if ctx then
		Kit.push(ctx, "desertSet", 6, function(done)
			MineCards.prizeCard(ctx, done)
		end, function(): boolean
			return not Kit.menuOpen(ctx) and not Kit.racing() and Players.LocalPlayer:GetAttribute("FullScreenUi") ~= true
		end)
	end
end

-- The ride photo, as they land: a print in a cream mount, and where it goes from here.
function MineCards.photoCard(ctx: any, after: (() -> ())?)
	local W, H = 620, 500
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Ride Photo", 14, 32)
	local pw = 480
	local ph = math.floor(pw / RidePhoto.ASPECT)
	local mount = Ui.new("Frame", { Name = "Mount", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(pw + 20, ph + 20), BackgroundColor3 = PAPER, Parent = face }, { Ui.corner(10), Ui.stroke(2.5, LINE) })
	local print = Ui.new("Frame", { Name = "Print", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(pw, ph), BackgroundTransparency = 1, Parent = mount })
	RidePhoto.put(print, Players.LocalPlayer, Players.LocalPlayer.DisplayName, pw)
	local close = shut(overlay, after)
	Ui.text({ Name = "Hang", Text = "Hang it at home: FURNISH, then DECOR", Body = true, Weight = "heavy", TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(20, 62 + ph + 20 + 10), Size = UDim2.new(1, -40, 0, 26), Parent = face })
	Kit.buttons(face, H - 62, { { text = "Nice!", kind = "green", go = close } })
end
function MineCards.photo(after: (() -> ())?)
	local ctx = saved
	if ctx then
		Kit.push(ctx, "ridePhoto", 7, function(done)
			MineCards.photoCard(ctx, function()
				done()
				if after then
					after()
				end
			end)
		end, function(): boolean
			return not Kit.menuOpen(ctx) and not Kit.racing() and Players.LocalPlayer:GetAttribute("FullScreenUi") ~= true
		end)
	end
end

-- ---- Gem Rush (shared/GemRush) ---------------------------------------------------------------------------------------

local Rush = require(Shared:WaitForChild("GemRush")) :: any
-- The board's card: the week's gallery, what each medal takes and pays, and the way in.
function MineCards.rushCard(ctx: any, week: number, kept: any, best: number, go: () -> (), after: (() -> ())?)
	local W, H = 640, 462
	local overlay, face = Puzzle.card(ctx, W, H)
	local l = Rush.layout(week)
	local R = Mine.ROOMS[l.gallery]
	Kit.title(face, Rush.NAME, 12, 36)
	local chip = Ui.new("Frame", { Name = "Where", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(Ui.textWidth(`This week: {R.name}`, 22) + 44, 36), BackgroundColor3 = Color3.fromHex("#4a2350"), Parent = face }, { Ui.round(), Ui.stroke(2.5, INK) })
	Ui.text({ Name = "Gallery", Text = `This week: {R.name}`, TextSize = 22, Size = UDim2.fromScale(1, 1), Parent = chip })
	local medal = (require(script.Parent.IslandRace) :: any).medal
	local RewardPic = require(script.Parent.Parent.RewardPic) :: any
	local cw = 188
	for i = 1, 3 do
		local won = kept.medal >= i
		local c = Ui.new("Frame", { Name = Rush.MEDALS[i], Position = UDim2.fromOffset(24 + (i - 1) * (cw + 14), 110), Size = UDim2.fromOffset(cw, 212), BackgroundColor3 = if won then Color3.fromHex("#dff3d8") else PAPER, Parent = face }, { Ui.corner(16), Ui.stroke(2.5, if won then GOOD else LINE) })
		medal(c, string.lower(Rush.MEDALS[i]), 62, UDim2.new(0.5, 0, 0, 58))
		Ui.text({ Name = "Goal", Text = Ui.commas(l.goals[i]), TextSize = 32, TextColor3 = INK, Stroke = 0, Position = UDim2.fromOffset(0, 90), Size = UDim2.new(1, 0, 0, 36), Parent = c })
		if won then
			Ui.text({ Name = "Won", Text = "WON", TextSize = 32, TextColor3 = GOOD, Stroke = 0, Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 40), Parent = c })
		else
			local P = Rush.PAY[i]
			local function pay(pic: string, emoji: string, n: number, y: number)
				local text = Ui.commas(n)
				local w = Ui.textWidth(text, 24)
				RewardPic.draw(pic, emoji, c, 30, UDim2.new(0.5, -w / 2 - 4, 0, y + 17), 5)
				Ui.text({ Name = "Pay", Text = text, TextSize = 24, TextColor3 = INK, Stroke = 0, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.5, -w / 2 + 16, 0, y), Size = UDim2.fromOffset(w + 10, 34), Parent = c })
			end
			pay("coin", "💰", P.coins, if P.gems > 0 then 130 else 148)
			if P.gems > 0 then
				pay("bucks", "💎", P.gems, 168)
			end
		end
	end
	Ui.text({ Name = "How", Text = "Gems in a row are worth up to 5 times as much. HOP for the ones in the air!", Body = true, Weight = "heavy", TextSize = 20, TextColor3 = INK, TextWrapped = true, Position = UDim2.fromOffset(30, 334), Size = UDim2.new(1, -60, 0, 50), Parent = face })
	local close = shut(overlay, after)
	Kit.buttons(face, H - 66, { { text = "Close", kind = "grey", go = close }, { text = "Ride", kind = "green", go = function()
		close()
		go()
	end } }, 48)
	return best
end
function MineCards.rush(week: number, kept: any, best: number, go: () -> ())
	if saved and not up then
		MineCards.rushCard(saved, week, kept, best, go)
	end
end

-- A run's result, on the races' own card (Popups/IslandRace), then exactly what it won.
local RESULT: any = {
	MEDAL_COLOR = { bronze = Rush.HUES[1], silver = Rush.HUES[2], gold = Rush.HUES[3] },
	MEDAL_NAME = { bronze = "BRONZE", silver = "SILVER", gold = "GOLD" },
	RANK = { bronze = 1, silver = 2, gold = 3 },
	words = function(_: any, v: number): string
		return Ui.commas(v)
	end,
	goal = function(race: any, m: string): string
		return Ui.commas(race.goals[({ bronze = 1, silver = 2, gold = 3 })[m]])
	end,
}
function MineCards.rushResult(r: any, week: number): any
	local l = Rush.layout(week)
	local races = table.clone(RESULT)
	races.get = function(): any
		return { id = "rush", name = `{Rush.NAME}: {Mine.ROOMS[l.gallery].name}`, color = "#8a3fa0", goals = l.goals, points = true }
	end
	return { id = "rush", races = races, medal = ({ "bronze", "silver", "gold" })[r.medal], ms = r.score, best = r.best, pb = r.beat }
end
function MineCards.rushPrize(ctx: any, r: any, done: () -> ())
	local Jackpot = require(script.Parent.Jackpot) :: any
	local tiles: { any } = {}
	if r.gems > 0 then
		table.insert(tiles, { pic = "bucks", value = r.gems })
	end
	-- (The first gold ever: the plaque itself, large, and the coins with the gems under it.)
	local hero: any = nil
	if r.first then
		table.insert(tiles, 1, { pic = "coin", value = r.coins })
		hero = {
			name = "Gold Canary plaque",
			draw = function(box: Frame, _: number, h: number): RBXScriptConnection?
				local at = Ui.new("Frame", { Name = "Plaque", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(h * 1.3, h), ZIndex = 5, Parent = box })
				;(require(script.Parent.Parent.HomePics) :: any).hung(at, "gold-canary")
				return nil
			end,
		}
	end
	Jackpot.show(ctx, {
		head = `{Rush.MEDALS[r.medal]} medal!`,
		banner = Jackpot.BANNER and Jackpot.BANNER.gold,
		coins = if hero then nil else r.coins,
		hero = hero,
		tiles = if #tiles > 0 then tiles else nil,
		button = "Awesome!",
		sound = (require(script.Parent.Parent.Sounds.Sfx) :: any).win,
	}, done)
end
function MineCards.rushed(r: any, again: () -> ())
	local ctx = saved
	if not ctx then
		return
	end
	local week = Rush.week(workspace:GetServerTimeNow())
	local n = math.floor(os.clock() * 1000)
	local function when(): boolean
		return not Kit.menuOpen(ctx) and not Kit.racing() and Players.LocalPlayer:GetAttribute("FullScreenUi") ~= true
	end
	-- (What it won first: AGAIN on the result goes straight off on the next.)
	if r.coins > 0 then
		Kit.push(ctx, `rushPrize{n}`, 6, function(done)
			MineCards.rushPrize(ctx, r, done)
		end, when)
	end
	Kit.push(ctx, `rushResult{n}`, 6, function(done)
		(require(script.Parent.IslandRace) :: any)._result(ctx, MineCards.rushResult(r, week), again, done)
	end, when)
end

function MineCards.start(ctx: any)
	saved = ctx
end

return MineCards
