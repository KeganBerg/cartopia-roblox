--!strict
-- The Race menu, as the web game's RacePanel (ui/Race.tsx, RaceHub.tsx): a front page with the
-- Campaign tile (its next race one tap away) and Quick Race; Quick Race's three rival cards; the
-- Campaign's chapters, each with its five races and stars; the paint rivals (PaintRivals.tsx),
-- each racing for their colour; and the rival in town on the front page (Rivals.tsx RivalTile),
-- (no double or nothing after a win: Roblox doesn't allow betting). Along the bottom, the car you race with (tap to change it).
-- The rivals and prizes come from the server (server/Races), which also starts the race and pays
-- it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local raceCar = require(Game.raceCar) :: any
local Licence = require(ReplicatedStorage.Shared:WaitForChild("Licence")) :: any
local LicenceRun = require(script.Parent.LicenceRun) :: any
local venues = require(Game.scene_venues) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Thumb = require(script.Parent.Thumb)
local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any
local AuraTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraTextures")) :: any
local CallCardArt = require(script.Parent.CallCardArt)
local callCards = require(Game.callCards) :: any
local DragStrip = require(script.Parent.DragStrip)
local KartRun = require(script.Parent.KartRun)
local RepChip = require(script.Parent.RepChip)
local Mastery = require(script.Parent.Mastery)
local tour = require(Game.tour) :: any
local events = require(Game.events) :: any
local trial = require(Game.trial) :: any
local Bosses = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bosses")) :: any
local rivals = require(Game.rivals) :: any
local distance = require(Game.distance) :: any
local fairRace = require(Game.fairRace) :: any
local paintRivals = require(Game.paintRivals) :: any
local hubModes = require(Game.hubModes) :: any

local RaceMenu = {}

-- The other race modes' pages (client/RacePages/*.luau), by tab id. Each page module has:
--   id, title          the tab id (also its Race remote mode) and the menu's title on it
--   mini               { icon, label, go? }: the small button on the front page that opens it
--                      (go(ctx, api): what it does instead, e.g. start a race straight away)
--   chip(s)            the words on the menu head's chip on its page
--   draw(page, ctx, api)  draws the page; api has start(mode, which), show(tab), money(n),
--                      myCar(), raceButton(parent, props, prize, onClick, kind?) and tile(...)
--   extras(ctx, which, started, again)  what the mode adds to the race screen (DragStrip.Extras);
--                      again(mode, which) races again
local PAGES: { [string]: any } = {}
do
	local folder = script.Parent:FindFirstChild("RacePages")
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("ModuleScript") then
				local page = (require :: any)(m)
				PAGES[page.id] = page
			end
		end
	end
end

local TITLES = { hub = "Race", quick = "Quick Race", campaign = "Campaign", rivals = "Paint Rivals" }
local DARK = Color3.fromHex("#14213d")
local lastTab = "hub"
local lastChapter: number? = nil
-- The paint rival picked on the Rivals page (nil: the easiest one not beaten yet).
local lastRow: string? = nil

local ZERO = { engine = 0, turbo = 0, tires = 0, weight = 0 }

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

local function money(n: number): string
	return if n >= 10000 then `${math.round(n / 1000)}k` else `${Ui.commas(n)}`
end

local function stars(n: number): string
	return string.rep("★", n) .. string.rep("☆", 3 - n)
end

-- The car picked to race with, else the best one (only cars their level may race, shared/Licence).
local function myCar(): any?
	local s = store.useGame.getState()
	return Licence.raceCarOf(data, raceCar, s.cars, s.raceCar, s.level)
end

-- The town rival a card is for (its id is "rival-<id>").
local function townRival(card: any): any?
	for _, d in rivals.RIVALS do
		if card.id == `rival-{d.id}` then
			return d
		end
	end
	return nil
end

local starting = false
local race: (ctx: any, mode: string, which: any, back: string) -> boolean

-- What each kind of race adds to the race screen: the title, the rival's words, and the result
-- card's buttons (Race.tsx: the paint rival's rematch, the town rival's rematch).
local function extrasFor(ctx: any, mode: string, which: any, started: any, back: string): any
	local rv = started.rival
	local function again(m: string, w: any): () -> ()
		return function()
			if not race(ctx, m, w, back) then
				ctx.open("race", back)
			end
		end
	end
	if PAGES[mode] and PAGES[mode].extras then
		return PAGES[mode].extras(ctx, which, started, again)
	end
	if mode == "quick" or mode == "next" then
		-- A win brings a faster challenger straight away, a loss the rematch (Race.tsx).
		local chal = rv.id:match("^chal%-(%d+)$")
		return {
			title = if chal then `⚔️ Challenger {tonumber(chal) + 1}` else nil,
			buttons = function(res: any): { DragStrip.Button }?
				local nx = res.next
				if not nx then
					return nil
				end
				local label = if nx.challenger then `⚔️ Challenger   {money(nx.prize)}` else "↻ Rematch"
				local list: { DragStrip.Button } = { { text = "Back", kind = "garage" }, { text = label, go = again("next", nil) } }
				return list
			end,
		}
	elseif mode == "campaign" then
		local chId, i = rv.id:match("^camp%-(.+)%-(%d+)$")
		local ch: any = nil
		for _, c in data.CAMPAIGN do
			if c.id == chId then
				ch = c
			end
		end
		local n = tonumber(i) or 0
		return {
			title = if ch then `{ch.name}   {if n == data.CAMPAIGN_RACES - 1 then "Boss race" else `Race {n + 1} of {data.CAMPAIGN_RACES}`}` else nil,
			buttons = function(res: any): { DragStrip.Button }?
				local nx = res.next
				if not nx then
					return nil
				end
				local label = if nx.retry then "↻ Retry" else `▶ Next   {money(nx.prize)}`
				local list: { DragStrip.Button } = { { text = "Back", kind = "garage" }, { text = label, go = again("campaign", { chapter = nx.chapter, race = nx.race }) } }
				return list
			end,
		}
	elseif mode == "row" then
		local def = paintRivals.paintRival(which)
		return {
			title = rv.name,
			buttons = function(res: any): { DragStrip.Button }?
				local list: { DragStrip.Button } = {}
				if res.paint then
					local car = myCar()
					if car then
						table.insert(list, { text = "🎨 Paint it", go = function()
							ctx.open("garage", { car = car.uid, paint = res.paint })
						end })
					end
				end
				local beaten = res.won or (rv.wins or 0) > 0
				table.insert(list, { text = if beaten then `↻ Rematch {`${Ui.commas(paintRivals.rowPrize(def, false))}`}` else "↻ Retry", kind = "garage", go = again("row", which) })
				table.insert(list, { text = "Back" })
				return list
			end,
		}
	elseif mode == "rival" then
		local def = townRival(rv)
		return {
			title = `{rv.name}   Round {(rv.visit or 0) + 1} of {rivals.RIVAL_VISITS}`,
			heading = function(res: any): string?
				if res.won then
					return if res.bonus then "RIVAL BEATEN!" else nil
				end
				return "BEATEN!"
			end,
			quote = function(res: any): string?
				if not def then
					return nil
				end
				local l = def.lines
				return if res.won then (if res.bonus then l.quit else l.sore) else l.gloat
			end,
			buttons = function(res: any): { DragStrip.Button }?
				if not res.won then
					local retry: { DragStrip.Button } = { { text = "Back", kind = "garage" }, { text = `↻ Rematch ⛽{data.RACE_FUEL}`, go = again("rival", nil) } }
					return retry
				end
				return nil
			end,
		}
	end
	return nil
end

-- Starts a race and swaps whatever is open for the race screen; `back` is the race menu's page to
-- come back to. False when the server didn't start it (no fuel, nothing to race).
race = function(ctx: any, mode: string, which: any, back: string): boolean
	if starting then
		return false
	end
	local car = myCar()
	if not car then
		ctx.toast("You need a car to race")
		return false
	end
	starting = true
	local ok, res = Remote.race("start", { mode = mode, which = which })
	starting = false
	if not ok then
		return false
	end
	ctx.close()
	-- A loaner (the Daily Run) races instead of the player's own car.
	DragStrip.run(ctx, res, res.car or car, function()
		ctx.open("race", back)
	end, extrasFor(ctx, mode, which, res, back))
	return true
end

-- A tile: a dark rounded card with a coloured top, its tag, title and lines.
-- still: a picture, not a button.
local function tile(parent: Instance, props: { [string]: any }, top: string, bottom: string, still: boolean?): (Frame, any)
	local shadow, face = Ui.shadowed(props, { radius = 18, stroke = 3, drop = 5, dark = 0.35, class = if still then "Frame" else "TextButton", color = Ui.WHITE })
	Ui.gradient(top, bottom).Parent = face
	shadow.Parent = parent
	return shadow, face
end

local function tag(parent: Instance, text: string, y: number?)
	local f = Ui.new("Frame", { Position = UDim2.fromOffset(14, y or 12), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.55, Parent = parent }, { Ui.corner(11), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }) })
	Ui.text({ Text = text, TextSize = 13, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Parent = f })
end

-- The green race button: the prize and the fuel it costs.
local function raceButton(parent: Instance, props: { [string]: any }, prize: number, onClick: () -> (), kind: string?)
	props.Parent = parent
	return Ui.buy(props, `🏁 {money(prize)}  ⛽{data.RACE_FUEL}`, kind or "green", onClick, 16)
end

function RaceMenu.open(ctx: any, startTab: string?): Instance
	-- A new player's first race is on the front page, where the tutorial points.
	local tab = startTab or (if (store.useGame.getState().tutorial or 99) < 99 then "hub" else lastTab)
	local overlay, _sheet, body, headExtras = Ui.panel(ctx.gui, TITLES[tab] or (PAGES[tab] and PAGES[tab].title) or "Race", { wide = true, height = 640, onClose = ctx.close, bodyTop = 6 })
	local title = (overlay:FindFirstChild("Title", true) :: TextLabel?)
	local content = Ui.new("Frame", { Name = "Content", Size = UDim2.new(1, 0, 1, -86), BackgroundTransparency = 1, Parent = body })
	local barHolder = Ui.new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 76), BackgroundTransparency = 1, Parent = body })

	local quick: { any }? = nil
	local campaign: { any }? = nil
	local rows: { any }? = nil
	local show: (string) -> ()

	-- Starts a race and swaps the menu for the race screen; back here after it.
	local function start(mode: string, which: any)
		lastTab = tab
		race(ctx, mode, which, tab)
	end
	-- What a page from client/RacePages gets to draw with.
	local api = {
		start = start,
		show = function(which: string)
			show(which)
		end,
		money = money,
		myCar = myCar,
		raceButton = raceButton,
		tile = tile,
		tag = tag,
		stars = stars,
		DARK = DARK,
		-- The menu itself, for a card over it that closes with it.
		sheet = overlay,
		-- Starts a kart race (client/KartRun): "gp" (which: the series), "blast" or "custom" (the pick).
		kart = function(kind: string, which: any)
			lastTab = tab
			KartRun.start(ctx, kind, which, tab)
		end,
	}

	-- ── The bar: the car you race with ────────────────────────────────────────────────────────
	local function drawBar()
		barHolder:ClearAllChildren()
		local s = store.useGame.getState()
		local car = myCar()
		if not car then
			Ui.text({ Text = "Buy a car in the Showroom to race", Body = true, TextSize = 18, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = barHolder })
			return
		end
		local def = data.carDef(car.model)
		local _, face = Ui.shadowed({ Size = UDim2.new(1, 0, 1, -4), Position = UDim2.fromOffset(0, 4), Parent = barHolder }, { radius = 16, stroke = 2.5, drop = 3, colors = "navy", class = "TextButton" })
		local well = Ui.new("Frame", { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(0, 76, 1, -16), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.05, Parent = face }, { Ui.corner(10), Ui.stroke(2, Ui.LINE) })
		local pic = Thumb.new("Cars", car.model, UDim2.fromScale(1, 1), Color3.fromHex(car.color))
		pic.Parent = well
		Ui.text({ Text = "🏁 RACING WITH", Body = true, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(100, 8), Size = UDim2.fromOffset(300, 16), TextColor3 = Color3.fromHex("#ffd54f"), Parent = face })
		-- The car's top mastery medal after its name (ClassCups.tsx MasteryMedal).
		local medal = Mastery.medal(car.model)
		Ui.text({ Text = if medal ~= "" then `{def.name} {medal}` else def.name, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(100, 24), Size = UDim2.fromOffset(330, 26), Shadow = 2, Parent = face })
		local skill = if def.skill and data.SKILLS[def.skill] then `  {data.SKILLS[def.skill].icon} {data.SKILLS[def.skill].name}` else ""
		local piText = `PI {raceCar.carPi(car)}`
		local piChip = Ui.new("Frame", { Position = UDim2.fromOffset(100, 50), Size = UDim2.fromOffset(math.ceil(Ui.textWidth(piText, 13)) + 14, 18), BackgroundColor3 = Color3.fromHex("#ffd54f"), Parent = face }, { Ui.corner(6), Ui.stroke(1.5, Ui.LINE) })
		Ui.text({ Text = piText, TextSize = 13, TextColor3 = Ui.LINE, Size = UDim2.fromScale(1, 1), Parent = piChip })
		Ui.text({ Text = skill, Body = true, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 100 + piChip.Size.X.Offset, 0, 50), Size = UDim2.fromOffset(300, 18), TextColor3 = Color3.fromHex("#cfe0ff"), Parent = face })
		-- Only the cars their level may race (shared/Licence).
		local racers = {}
		for _, c in s.cars do
			if Licence.ok(data, c.model, s.level) then
				table.insert(racers, c)
			end
		end
		if #racers > 1 then
			-- Each tap moves to the next car down by PI, round to the quickest again.
			local function nextCar()
				local list = table.clone(racers)
				table.sort(list, function(a, b)
					return raceCar.carPi(a) > raceCar.carPi(b)
				end)
				local at = 1
				for i, c in list do
					if c.uid == car.uid then
						at = i
					end
				end
				local pick = list[at % #list + 1]
				if Remote.act("setRaceCar", pick.uid) then
					drawBar()
					-- The rivals are matched to the car, and the server deals new ones for it.
					local ok, rivals = Remote.race("rivals", nil, true)
					quick = if ok then rivals else nil
					show(tab)
				end
			end
			-- The yellow Change button (.rm-swap).
			local _, swap = Ui.button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(86, 36), Parent = face }, "edit", nextCar, { radius = 12, stroke = 2.5, drop = 3, text = "Change", textSize = 17, textColor = Ui.LINE })
			local _ = swap
			face.Activated:Connect(nextCar)
		end
	end

	-- ── Front page ────────────────────────────────────────────────────────────────────────────
	-- As the web's RaceHub: Campaign and Pro Tour as tall tiles, the rival in town, the weekly
	-- event, the Grand Prix and the Time Trial beside them, and the other modes as small buttons
	-- underneath. Modes the Roblox game doesn't run yet say so when tapped.
	local function soon(name: string)
		return function()
			ctx.toast(`{name} is coming to Roblox soon`)
		end
	end
	local function hub(page: Frame)
		local list = campaign
		local s = store.useGame.getState()
		local level = store.gateLevel(s)
		local car = myCar()

		-- The page scrolls, as the web's does: the next race big on top, then the Story, Events
		-- and Free play lanes (RaceHub.tsx rm-lanes). Phones (under 600 wide) get two columns of
		-- tiles and four of small buttons; wider screens three tiles and a row of buttons.
		-- (Widths in the HUD's own units: the HUD is scaled down to fit small screens.)
		local function width(): number
			local k = 1
			local p: Instance? = page
			while p do
				local sc = p:FindFirstChildOfClass("UIScale")
				if sc and sc.Scale > 0 then
					k *= sc.Scale
				end
				p = p.Parent
			end
			return page.AbsoluteSize.X / k
		end
		local W = width()
		if W < 50 then
			-- Not laid out yet: from the HUD's size, as the sheet takes it (at most 860 wide).
			local root = page:FindFirstAncestor("Root")
			local rw = if root and root:IsA("GuiObject") then root.Size.X.Offset else 1280
			W = math.min(860, rw - 40) - 28
		end
		local phone = W < 760
		local GAP = if phone then 12 else 14
		local TG = if phone then 8 else 10
		local scroll = Ui.new("ScrollingFrame", { Name = "Hub", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = Color3.fromHex("#9fb0cc"), ScrollBarImageTransparency = 0.2, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), ElasticBehavior = Enum.ElasticBehavior.Never, Parent = page })
		-- Room on the right for the thin scroll bar (cards stop well short of it), and below each
		-- tile for its drop shadow.
		local canvas = Ui.new("Frame", { Name = "Canvas", Size = UDim2.new(1, -16, 1, 0), BackgroundTransparency = 1, Parent = scroll })
		-- The list fades out above the Racing with bar instead of stopping at a hard edge.
		local fade = Ui.new("Frame", { Name = "Fade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, -8, 0, 22), BorderSizePixel = 0, BackgroundColor3 = Ui.SHEET, ZIndex = 9, Parent = page })
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = fade })
		local y = 8
		-- Column i (from 0) of n, spanning `span`, `gap` apart.
		local function col(n: number, i: number, span: number, gap: number): (UDim, UDim)
			local x = UDim.new(i / n, -gap * (n - 1) * i / n + gap * i)
			local w = UDim.new(span / n, -gap * (n - 1) * span / n + gap * (span - 1))
			return x, w
		end
		local function at(n: number, i: number, span: number, top: number, h: number): any
			local x, w = col(n, i, span, TG)
			return { pos = UDim2.new(x, UDim.new(0, top)), size = UDim2.new(w, UDim.new(0, h)) }
		end
		-- The page has three lanes, Story, Events and Free play (RaceHub.tsx rm-lanes). Their names
		-- are tabs in the menu's header (not ribbons floating in the list): a tab scrolls the page
		-- to its lane, and the tab of the lane in view is lit.
		local laneTop: { [string]: number } = { story = 0 }
		local function lane(id: string)
			laneTop[id] = math.max(0, y - 6)
			y += 8
		end

		-- A card: one rounded white frame with a thin navy edge and a soft shadow under it, the
		-- picture inside. Roblox clips a frame's children along its square box, never along its
		-- rounded corners, so the white frame is a stroke drawn over the picture's edge: thicker
		-- (FRAME) than a square corner pokes past the rounding (0.41 x CORNER), it hides it.
		-- The whole card (frame and all) is the button, so it grows and presses as one piece.
		local CORNER, FRAME, EDGE = 12, 6, 2.5
		local INSET = FRAME + EDGE
		-- Room inside a card's picture: words and buttons stay PAD in from its edge.
		local PAD = 12
		local function hubTile(where: any, name: string, onClick: (() -> ())?): (any, TextButton)
			local outer = CORNER + INSET
			local card = Ui.new("TextButton", { Name = name, Text = "", AutoButtonColor = false, Position = where.pos, Size = where.size, BackgroundTransparency = 1, BorderSizePixel = 0, Parent = canvas })
			card:SetAttribute("Flat", true)
			Ui.new("Frame", { Name = "Drop", ZIndex = 1, Position = UDim2.fromOffset(0, 5), Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0b1a3a"), BackgroundTransparency = 0.78, Parent = card }, { Ui.corner(outer) })
			Ui.new("Frame", { Name = "Edge", ZIndex = 2, Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = Ui.LINE, Parent = card }, { Ui.corner(outer) })
			local face = Ui.new("Frame", { Name = "Face", ZIndex = 3, Position = UDim2.fromOffset(INSET, INSET), Size = UDim2.new(1, -2 * INSET, 1, -2 * INSET), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#2a3550"), ClipsDescendants = true, Parent = card }, { Ui.corner(CORNER) })
			face:SetAttribute("Flat", true)
			Ui.new("Frame", { Name = "Frame", ZIndex = 4, Active = false, Position = face.Position, Size = face.Size, BackgroundTransparency = 1, Parent = card }, { Ui.corner(CORNER), Ui.stroke(FRAME, Ui.WHITE) })
			if onClick then
				card.Activated:Connect(onClick)
			end
			return face, card
		end
		-- The cards are bright colour bursts, one colour for each mode: a two-colour gradient, a
		-- soft sunburst behind the car, a gloss across the top, the car itself, then the words.
		local BURST: { [string]: { string } } = {
			campaign = { "#ff7a3d", "#e5342b" },
			tour = { "#a56bff", "#6a2fd6" },
			gp = { "#ffc93d", "#f08a12" },
			event = { "#35d0ff", "#1380e0" },
			trial = { "#3fe0a8", "#0f9e7b" },
			boss = { "#7b4dff", "#2a1466" },
			raceway = { "#ff6a8a", "#c2183f" },
			quick = { "#ff7a3d", "#e5342b" },
		}
		local DARK_PILL = Color3.fromHex("#0b0e1a")
		-- The mode's badge, top left: a dark pill with the mode's name in its own colour.
		local function hubTag(face: GuiObject, text: string, color: string, size: number?)
			local s = size or 14
			local w = math.ceil(Ui.textWidth(text, s)) + 24
			local f = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(PAD - 2, PAD - 2), Size = UDim2.fromOffset(w, s + 13), BorderSizePixel = 0, BackgroundColor3 = DARK_PILL, BackgroundTransparency = 0.4, ZIndex = 20, Parent = face }, { Ui.round() })
			f:SetAttribute("Flat", true)
			Ui.text({ Text = text, TextSize = s, TextColor3 = Color3.fromHex(color):Lerp(Ui.WHITE, 0.45), Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = f })
		end
		-- Dark chips of small text along a card's foot: its progress and the time left. They go
		-- left to right and one that would run past `room` is left out, never squeezed or overlapped.
		-- locked: the first chip is yellow (what to do to open the mode).
		local CHIP_H = 26
		local function chips(face: GuiObject, texts: { string }, room: number, locked: boolean?, bottom: number?): { Frame }
			local made = {}
			local x = PAD
			for i, text in texts do
				local w = math.ceil(Ui.textWidth(text, 13) * 1.02) + 22
				if x + w > PAD + room then
					break
				end
				local warn = locked == true and i == 1
				local f = Ui.new("Frame", { Name = "Chip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, x, 1, -(bottom or PAD)), Size = UDim2.fromOffset(w, CHIP_H), BorderSizePixel = 0, BackgroundColor3 = if warn then Color3.fromHex("#ffd84a") else DARK_PILL, BackgroundTransparency = if warn then 0 else 0.45, ZIndex = 20, Parent = face }, { Ui.round() })
				f:SetAttribute("Flat", true)
				Ui.text({ Text = text, Body = true, Weight = "heavy", TextSize = 13, TextColor3 = if warn then DARK_PILL else Ui.WHITE, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = f })
				table.insert(made, f)
				x += w + 6
			end
			return made
		end
		-- A card's name, bottom left just above its chips, white with a thick outline. A long name
		-- takes two lines beside the car, then steps its size down to fit.
		local TITLE_BOTTOM = PAD + CHIP_H + 6
		local function title(face: GuiObject, text: string, size: number?, room: number?)
			local s = size or 22
			local fit = (room or 230) - 4
			local lines = { text }
			if Ui.textWidth(text, s) > fit then
				local best, bestD = nil, math.huge
				for i = 1, #text do
					if string.sub(text, i, i) == " " then
						local d = math.abs(Ui.textWidth(string.sub(text, 1, i - 1), s) - Ui.textWidth(string.sub(text, i + 1), s))
						if d < bestD then
							best, bestD = i, d
						end
					end
				end
				if best then
					lines = { string.sub(text, 1, best - 1), string.sub(text, best + 1) }
				end
			end
			local function widest(): number
				local w = 0
				for _, l in lines do
					w = math.max(w, Ui.textWidth(l, s))
				end
				return w
			end
			while s > 15 and widest() > fit do
				s -= 1
			end
			local h = #lines * math.ceil(s * 0.95) + 6
			return Ui.text({ Text = table.concat(lines, "\n"), TextSize = s, LineHeight = 0.9, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD, 1, -TITLE_BOTTOM), Size = UDim2.new(1, -2 * PAD, 0, h), Stroke = 3, Shadow = 3, ZIndex = 20, Parent = face })
		end
		-- The cards' cars idle gently (an engine's rumble): each card adds a step here, and one
		-- loop runs them while the front page shows.
		local steps: { (number, number) -> () } = {}
		-- The picture. o.c: the mode's two colours; o.w, o.h: the picture's size; o.cars: the cars
		-- ({ model, color }; the first in front, a second behind it to the left); o.yaw, o.pitch:
		-- how the front car is seen; o.carW: its width; o.right, o.bottom: how far in from the
		-- picture's right and bottom edges it stands; o.tall: a lone car on a wide card stands
		-- taller; o.big: the Next race card.
		local function burst(face: GuiObject, o: { [string]: any })
			local c1, c2 = Color3.fromHex(o.c[1]), Color3.fromHex(o.c[2])
			face.BackgroundColor3 = Ui.WHITE
			Ui.new("UIGradient", { Rotation = 50, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(1, c2) }), Parent = face })
			local art = Ui.new("Frame", { Name = "Scene", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = face })
			local bottom = o.bottom or (PAD + CHIP_H + 8)
			local right = o.right or 6
			local carH = math.min(o.h - bottom - 12, if o.tall then o.h else o.h * 0.64)
			local carW = o.carW or math.min(o.w * 0.56, carH * 1.5)
			carH = carW / 1.5
			local cx, cy = o.w - right - carW / 2, o.h - bottom - carH / 2
			-- The sunburst behind the car: a soft picture (tools/auratex "rays") that fades out toward
			-- its rim, so it never ends in a hard edge. It isn't turned: Roblox doesn't clip a
			-- rotated picture to the card.
			local reach = math.max(cx, o.w - cx, o.h) * 2.3
			local rays = Ui.new("ImageLabel", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(reach, reach), BackgroundTransparency = 1, ImageColor3 = Ui.WHITE, ImageTransparency = 0.7, ScaleType = Enum.ScaleType.Stretch, ZIndex = 1, Parent = art })
			rays:SetAttribute("Key", "auratex:rays")
			if AuraTextures.rays and AuraTextures.rays.id ~= 0 then
				Pictures.set(rays, "Image", AuraTextures.rays.id)
			else
				rays.Visible = false
			end
			-- A gloss across the top and a deeper shade along the foot, where the words sit.
			local gloss = Ui.new("Frame", { Name = "Gloss", Size = UDim2.fromScale(1, 0.5), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, ZIndex = 2, Parent = art })
			Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(1, 1) }), Parent = gloss })
			local shade = Ui.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.55), BorderSizePixel = 0, BackgroundColor3 = c2:Lerp(Ui.BLACK, 0.55), ZIndex = 2, Parent = art })
			Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.55) }), Parent = shade })
			-- The cars, each on a soft shadow under its wheels.
			local pics: { { pic: ViewportFrame, at: UDim2, shadow: Frame } } = {}
			local cars = o.cars or {}
			for i = math.min(#cars, 2), 1, -1 do
				local c = cars[i]
				local back = i > 1
				local k = if back then 0.78 else 1
				local w, h = carW * k, carH * k
				local at = UDim2.fromOffset(cx - (if back then carW * 0.56 else 0), o.h - bottom - (if back then carH * 0.14 else 0))
				local size = UDim2.fromOffset(w, h)
				local sh = Ui.new("Frame", { Name = "CarShadow", AnchorPoint = Vector2.new(0.5, 1), Position = at, Size = size, BackgroundTransparency = 1, ZIndex = 4, Parent = art })
				-- (One soft round picture, tools/auratex "glow", tinted dark: no rings, no edge.)
				local pool = Ui.new("ImageLabel", { Name = "Pool", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ImageColor3 = Color3.fromHex("#05070d"), ImageTransparency = 0.35, ScaleType = Enum.ScaleType.Stretch, Visible = false, ZIndex = 4, Parent = sh })
				pool:SetAttribute("Key", "auratex:glow")
				local hasPool = AuraTextures.glow ~= nil and AuraTextures.glow.id ~= 0
				if hasPool then
					Pictures.set(pool, "Image", AuraTextures.glow.id)
				end
				local yaw = (o.yaw or -34) + (if back then 10 else 0)
				local pic: ViewportFrame
				local posed: Model? = nil
				local function pose()
					if not posed then
						return
					end
					local fp = Thumb.pose(pic, posed, { yaw = yaw, pitch = o.pitch or 11, aspect = 1.5 })
					if fp then
						local px, py = (fp.x0 + fp.x1) / 2, fp.y0 + (fp.y1 - fp.y0) * 0.62
						local fw, fh = (fp.x1 - fp.x0) * 1.5, math.max(0.12, (fp.y1 - fp.y0) * 1.5)
						pool.Position = UDim2.fromScale(px, py)
						pool.Size = UDim2.fromScale(fw, fh)
						pool.Visible = hasPool
					end
				end
				pic = Thumb.new("Cars", c.model, size, Color3.fromHex(c.color), nil, function(m)
					posed = m
					if pic then
						pose()
					end
				end)
				pic.Ambient = Color3.fromRGB(186, 190, 200)
				pic.LightColor = Color3.fromRGB(255, 250, 238)
				pic.LightDirection = Vector3.new(-1, -1.6, -0.7)
				pose()
				pic.AnchorPoint = Vector2.new(0.5, 1)
				pic.Position = at
				pic.ZIndex = if back then 5 else 6
				pic.Parent = art
				table.insert(pics, { pic = pic, at = at, shadow = sh })
			end
			-- Each card starts at its own point in the loop, so they don't all move in step.
			local offset = 1.2 + #steps * 1.3
			table.insert(steps, function(t: number)
				for i, p in pics do
					p.pic.Position = p.at + UDim2.fromOffset(0, math.sin((t + offset) * 19 + i * 2) * 0.6)
				end
			end)
		end
		local function goButton(parent: Instance, props: { [string]: any }, text: string, onClick: (() -> ())?, kind: string?, textSize: number?)
			props.Parent = parent
			props.ZIndex = 5
			local shadow, face = Ui.buy(props, text, kind or "green", onClick, textSize or 16)
			for _, d in shadow:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 5
				end
			end
			local _ = face
			return shadow
		end

		-- Campaign: the chapter to play and its next race, one tap away.
		local ci, nextRace = 1, nil
		local total, got = 0, 0
		if list then
			for i, ch in list do
				for _, r in ch.races do
					total += 3
					got += r.stars
				end
				if ch.open then
					ci = i
				end
			end
			for i, ch in list do
				if ch.open and not ch.cleared then
					ci = i
					break
				end
			end
			for i, r in list[ci].races do
				if r.open and r.stars == 0 then
					nextRace = i
					break
				end
			end
		end
		local won = s.tour or 0
		local leg = tour.tourLeg(tour.tourLegOf(won))
		local tv = venues.venue(leg.venue)
		local tourOpen = list ~= nil and list[1] ~= nil and list[1].cleared == true
		local campOpen = function()
			show("campaign")
		end
		-- The rivals in the pictures: your car and the one you'd race next.
		local mine = if car then { model = car.model, color = car.color } else nil
		local rv = if list and nextRace then list[ci].races[nextRace].rival else nil
		local campCars = {}
		if mine then
			table.insert(campCars, mine)
		end
		if rv then
			table.insert(campCars, { model = rv.model, color = rv.color })
		end
		local tourCars = if car then { { model = car.model, color = car.color }, { model = (if list and list[1] and list[1].races[5] then list[1].races[5].rival.model else car.model), color = "#cfd8dc" } } else {}
		local mineCars = if mine then { mine } else {}

		-- The weekly event's progress, used by the lead card and its tile.
		local ev = events.eventFor()
		local evp = events.eventProgress(s.event)
		local evWon = if evp then evp.won or 0 else 0
		-- The PI the event's rivals sit around: the one entered with, else the best car's (Race.tsx evBase).
		local evBest = Licence.bestCar(data, raceCar, s.cars or {}, s.level)
		local evBase = if evp and evp.pi then evp.pi elseif evBest then raceCar.carPi(evBest) else 0
		-- Inside sizes: a card's picture is its size less the frame all round.
		local canvasW = W - 16
		local function inner(h: number): number
			return h - 2 * INSET
		end

		-- ── The Next race card: the next campaign race, else this week's event, else the next Pro
		-- Tour leg, else a quick race (hubModes.nextRace). Its button is the screen's one big button.
		local pick = if list == nil then "loading" else hubModes.nextRace(if nextRace then nextRace - 1 else -1, evWon < events.EVENT_RACES, tourOpen)
		local leadH = if phone then 244 else 220
		local lead, leadCard = hubTile({ pos = UDim2.fromOffset(0, y), size = UDim2.new(1, 0, 0, leadH) }, "Lead", nil)
		-- The race button's size (the rival card's button matches it).
		local BTN_H = if phone then 56 else 64
		local BTN_TEXT = if phone then 22 else 24
		local function btnW(label: string): number
			return math.max(150, math.ceil(Ui.textWidth(label, 24)) + 44)
		end
		do
			local lh = inner(leadH)
			local lw = canvasW - 2 * INSET
			-- The words sit above the button on a phone, beside it on wider screens; the cars
			-- stand on the right, beside the button (above it on a phone).
			local foot = if phone then PAD + BTN_H + 8 else PAD
			local hero: { [string]: any }
			local heroCars = campCars
			if pick == "campaign" and list and nextRace and rv then
				local ch = list[ci]
				hero = { mode = "campaign", vs = true, title = `{rv.name}{if rv.boss then " 👑" else ""}`, chips = { ch.name, `Race {nextRace} of {#ch.races}` }, prize = rv.prize, open = "campaign", go = function()
					start("campaign", { chapter = ci - 1, race = nextRace :: number - 1 })
				end }
			elseif pick == "event" then
				hero = { mode = "event", title = ev.name, chips = { "Weekly Event", `Race {evWon + 1} of {events.EVENT_RACES}`, `⏳ {trial.shortLeft(data.msToNextWeek())}` }, prize = events.eventPrize(evBase, evWon), open = "event", go = function()
					start("event", nil)
				end }
				heroCars = mineCars
			elseif pick == "tour" then
				hero = { mode = "tour", vs = true, title = tour.tourRivalName(won), chips = { "Pro Tour", if leg.night then `{tv.name} at Midnight` else `{tv.name} {leg.name}` }, prize = fairRace.tourPayNow(won), open = "tour", go = function()
					start("tour", nil)
				end }
				heroCars = tourCars
			else
				hero = { mode = "quick", title = if pick == "loading" then "Loading..." else "Pick a rival", chips = if pick == "loading" then nil else { "Quick Race" }, prize = nil, open = "quick", go = function()
					show("quick")
				end }
			end
			local bw = btnW("RACE")
			local carW = if phone then math.min(lw * 0.4, (lh - foot - 46) * 1.5) else math.min(lw * 0.3, (lh - 30) * 1.5)
			burst(lead, { c = BURST[hero.mode], w = lw, h = lh, cars = heroCars, yaw = -34, carW = carW, right = if phone then PAD else PAD + bw + 6, bottom = if phone then foot + 2 else PAD - 2, big = true })
			if pick ~= "loading" then
				leadCard.Activated:Connect(function()
					show(hero.open)
				end)
			end
			hubTag(lead, "NEXT RACE", BURST[hero.mode][1], 16)
			-- Bottom left: the name (VS before a rival's), then the chips.
			local room = lw * (if phone then 0.5 else 0.42)
			if hero.chips then
				chips(lead, hero.chips, if phone then lw - 2 * PAD else lw - bw - 3 * PAD, false, foot)
			end
			local titleBottom = foot + (if hero.chips then CHIP_H + 6 else 0)
			local big = if phone then 30 else 36
			local vsW = if hero.vs then math.ceil(Ui.textWidth("VS", big * 0.55)) + 8 else 0
			while big > 22 and Ui.textWidth(hero.title, big) > room - vsW do
				big -= 1
			end
			if hero.vs then
				Ui.text({ Text = "VS", TextSize = math.round(big * 0.55), TextColor3 = Color3.fromHex("#ffd84a"), TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD + 2, 1, -(titleBottom + big * 0.3)), Size = UDim2.fromOffset(vsW, math.round(big * 0.55) + 6), Stroke = 2.5, Shadow = 2, ZIndex = 20, Parent = lead })
			end
			Ui.text({ Text = hero.title, TextSize = big, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD + 2 + vsW, 1, -titleBottom), Size = UDim2.new(0, room - vsW + 10, 0, big + 6), Stroke = 3, Shadow = 3, ZIndex = 20, Parent = lead })
			if pick ~= "loading" then
				-- What the race pays and the fuel it takes, top right; the button only says RACE.
				if hero.prize ~= nil then
					Ui.text({ Name = "Prize", Text = `{money(hero.prize)}   ⛽{data.RACE_FUEL}`, TextSize = if phone then 20 else 24, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD - 2, 0, PAD - 2), Size = UDim2.fromOffset(200, 30), Stroke = 3, Shadow = 2, ZIndex = 20, Parent = lead })
				end
				local where: { [string]: any } = if phone
					then { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -PAD), Size = UDim2.new(1, -2 * PAD, 0, BTN_H) }
					else { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -PAD, 1, -PAD), Size = UDim2.fromOffset(bw, BTN_H) }
				local shadow = goButton(lead, where, "RACE", hero.go, nil, BTN_TEXT + 4)
				-- The tutorial's first race (client/Popups/Tutorial points here, the web's .rm-lead .rm-lead-go).
				if pick == "campaign" then
					local goFace = shadow:FindFirstChildWhichIsA("TextButton", true)
					if goFace then
						goFace:SetAttribute("Tut", "camp-go")
					end
				end
			end
		end
		y += leadH + GAP + 4

		-- ── Story: Campaign, Pro Tour and the Grand Prix, then the rival in town ──────────────────
		local tileH = 170
		local th = inner(tileH)
		local campAt, tourAt, gpAt
		local storyCols = if phone then 2 else 3
		if phone then
			campAt, tourAt = at(2, 0, 1, y, tileH), at(2, 1, 1, y, tileH)
			gpAt = at(2, 0, 2, y + tileH + TG + 4, tileH)
			y += (tileH + TG + 4) * 2
		else
			campAt, tourAt, gpAt = at(3, 0, 1, y, tileH), at(3, 1, 1, y, tileH), at(3, 2, 1, y, tileH)
			y += tileH + TG + 4
		end
		-- How wide a small card's picture is, for fitting its name.
		local tileW = (canvasW - TG * (storyCols - 1)) / storyCols - 2 * INSET
		local camp = hubTile(campAt, "Campaign", campOpen)
		burst(camp, { c = BURST.campaign, w = tileW, h = th, cars = if rv then { { model = rv.model, color = rv.color } } else mineCars, yaw = -34 })
		hubTag(camp, "CAMPAIGN", BURST.campaign[1])
		if list then
			local ch = list[ci]
			title(camp, ch.name, 22, tileW * 0.58)
			chips(camp, { `Chapter {ci} of {#list}`, `⭐ {got}/{total}` }, tileW - 2 * PAD)
		else
			title(camp, "Loading...", 22, tileW * 0.58)
		end

		local tourFace = hubTile(tourAt, "Tour", function()
			show("tour")
		end)
		burst(tourFace, { c = BURST.tour, w = tileW, h = th, cars = if tourCars[2] then { tourCars[2] } else {}, yaw = 30, pitch = 10 })
		hubTag(tourFace, "PRO TOUR", BURST.tour[1])
		title(tourFace, if leg.night then `{tv.name} at Midnight` else `{tv.name} {leg.name}`, 22, tileW * 0.58)
		if tourOpen then
			local done = won % tour.TOUR_RACES
			chips(tourFace, { `Leg {leg.index + 1}{if leg.night then "   🌙" else ""}`, `{string.rep("●", done)}{string.rep("○", tour.TOUR_RACES - done)}` }, tileW - 2 * PAD)
		else
			chips(tourFace, { `🔒 Clear {if list and list[1] then list[1].name else "Back Streets"}` }, tileW - 2 * PAD, true)
		end
		local gp = s.gp or {}
		local series, si = nil, 0
		for i, sr in data.GP_SERIES do
			if ((gp[sr.id] and gp[sr.id].round) or 0) > 0 and data.gpOpen(gp, i - 1, level) then
				series, si = sr, i - 1
				break
			end
		end
		if not series then
			for i = #data.GP_SERIES, 1, -1 do
				local sr = data.GP_SERIES[i]
				if data.gpOpen(gp, i - 1, level) and #s.cars >= sr.minCars and not (gp[sr.id] and gp[sr.id].clears) then
					series, si = sr, i - 1
					break
				end
			end
		end
		if not series then
			series, si = data.GP_SERIES[1], 0
			for i = #data.GP_SERIES, 1, -1 do
				if data.gpOpen(gp, i - 1, level) then
					series, si = data.GP_SERIES[i], i - 1
					break
				end
			end
		end
		local round = (gp[series.id] and gp[series.id].round) or 0
		local _ = si
		local gpFace = hubTile(gpAt, "GrandPrix", function()
			show("gp")
		end)
		burst(gpFace, { c = BURST.gp, w = if phone then canvasW - 2 * INSET else tileW, h = th, cars = mineCars, yaw = 62, pitch = 9 })
		hubTag(gpFace, "GRAND PRIX", BURST.gp[1])
		title(gpFace, series.name, 22, (if phone then canvasW - 2 * INSET else tileW) * 0.58)
		do
			-- The rounds as numbered pips, bottom left where the other cards keep their progress.
			local pips = Ui.new("Frame", { Name = "Rounds", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD, 1, -PAD), Size = UDim2.fromOffset(25 * data.GP_ROUNDS, CHIP_H), BackgroundTransparency = 1, ZIndex = 20, Parent = gpFace }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i = 1, data.GP_ROUNDS do
				local done = i - 1 < round
				local nxt = i - 1 == round
				local p = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(21, 21), BackgroundColor3 = if done then Color3.fromHex("#43a047") elseif nxt then Ui.WHITE else Color3.fromHex("#dfe7f2"), ZIndex = 20, Parent = pips }, { Ui.round(), Ui.stroke(1.5, Ui.LINE) })
				p:SetAttribute("Flat", true)
				Ui.text({ Text = if done then "✔" else tostring(i), TextSize = 12, TextColor3 = if done then Ui.WHITE else Ui.INK, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = p })
			end
		end

		local cur = rivals.currentRival(level, s.rivals or {}, now())
		local function openRows()
			show("rivals")
		end
		-- The rival in town (Rivals.tsx RivalTile), the lane's full width: their face on the left,
		-- the badge, name and words beside it, and a race button the size of the Next race one.
		-- (On a narrow phone the button takes the card's full width under the words, as on the
		-- Next race card.)
		local rivalH = if phone then 140 + BTN_H + PAD else 140
		local rivalFace = hubTile({ pos = UDim2.fromOffset(0, y), size = UDim2.new(1, 0, 0, rivalH) }, "Rival", openRows)
		y += rivalH + GAP + 4
		do
			local color = if cur then cur.def.color else "#ff7043"
			local base = Color3.fromHex(color)
			rivalFace.BackgroundColor3 = Ui.WHITE
			Ui.new("UIGradient", { Rotation = 30, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, base:Lerp(Ui.WHITE, 0.3)), ColorSequenceKeypoint.new(0.55, base), ColorSequenceKeypoint.new(1, base:Lerp(Ui.BLACK, 0.22)) }), Parent = rivalFace })
			-- A quiet pattern of soft diagonal stripes instead of a flat colour.
			local pattern = Ui.new("Frame", { Name = "Pattern", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = rivalFace })
			local stripes = math.ceil((canvasW + 200) / 30)
			for i = 0, stripes do
				Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, i * 30 - 100, 0.5, 0), Size = UDim2.fromOffset(11, 320), Rotation = 30, BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.9, Parent = pattern })
			end
			-- Their face in a white disc, on a soft light spot.
			local rh = inner(rivalH)
			local topH = if phone then rh - BTN_H - PAD else rh
			local disc = 72
			local cx = PAD + disc / 2
			Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, cx, 0, topH / 2), Size = UDim2.fromOffset(disc + 40, disc + 40), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.84, ZIndex = 2, Parent = rivalFace }, { Ui.round() })
			local face = Ui.new("Frame", { Name = "Avatar", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, cx, 0, topH / 2), Size = UDim2.fromOffset(disc, disc), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = rivalFace }, { Ui.round(), Ui.stroke(3, Ui.LINE), Ui.gradient("#ffffff", "#e3ecf7") })
			face:SetAttribute("Flat", true)
			Ui.text({ Text = if cur == nil then "🏆" elseif cur.locked then "❔" else cur.def.icon, TextSize = 40, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = face })
			-- The race button, bottom right, as big as the Next race card's.
			local label: string
			local onGo: (() -> ())? = nil
			local kind = "green"
			if cur and cur.locked then
				label = `🔒 Level {rivals.RIVAL_LEVEL}`
				kind = "garage"
				onGo = function()
					ctx.toast(`{cur.def.name} comes to town at level {rivals.RIVAL_LEVEL}`)
				end
			elseif cur and (cur.away or 0) > 0 then
				label = `⏱ {math.max(0, math.ceil((cur.away - now()) / 60000))}m`
				kind = "grey"
			elseif cur then
				-- The rival's car is close to your best one (Rivals.tsx rivalMatch).
				local best = 10
				for _, c in s.cars do
					if Licence.ok(data, c.model, s.level) then
						best = math.max(best, raceCar.carPi(c))
					end
				end
				local ladder = rivals.rivalPi(cur.def, cur.visit, best)
				local near, nearD = nil, math.huge
				for _, c in data.CARS do
					local d = math.abs(data.performance(c, ZERO) - ladder)
					if d < nearD then
						near, nearD = c, d
					end
				end
				local idx = table.find(rivals.RIVALS, cur.def) or 1
				local skill = if near and (idx - 1 >= 2 or cur.visit == rivals.RIVAL_VISITS - 1) then near.skill else nil
				local pi = fairRace.fairNow(ladder, rivals.rivalShift(cur.def, cur.visit), skill)
				label = `🏁 {money(rivals.rivalPrize(pi))}  ⛽{data.RACE_FUEL}`
				onGo = function()
					start("rival", nil)
				end
			else
				label = "🎨 Paint rivals"
				kind = "garage"
				onGo = openRows
			end
			local bw = if phone then 0 else btnW(label)
			local go = goButton(rivalFace, if phone then { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -PAD), Size = UDim2.new(1, -2 * PAD, 0, BTN_H) } else { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -PAD, 1, -PAD), Size = UDim2.fromOffset(bw, BTN_H) }, label, onGo, kind, BTN_TEXT)
			if cur and not cur.locked and (cur.away or 0) <= 0 then
				-- The rival's in town: the race button throbs to be tapped (.rm-go.rm-alert).
				local throb = Motion.scaleOf(go)
				table.insert(steps, function(t: number)
					throb.Scale = 1 + (1 - math.cos(t * math.pi * 2 / 1.6)) * 0.025
				end)
			end
			-- Beside the face: the badge, the name with their visits so far, and what they say.
			local left = PAD + disc + 16
			local room = canvasW - 2 * INSET - left - bw - 2 * PAD
			local mid = Ui.new("Frame", { Name = "Words", Position = UDim2.fromOffset(left, 0), Size = UDim2.fromOffset(room, topH), BackgroundTransparency = 1, ZIndex = 20, Parent = rivalFace })
			local tagText = if cur == nil then "RIVALS" elseif cur.locked then "RIVAL" elseif (cur.away or 0) > 0 then "RIVAL AWAY" else "RIVAL IN TOWN"
			local tw = math.ceil(Ui.textWidth(tagText, 13)) + 22
			local t = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(0, PAD), Size = UDim2.fromOffset(tw, 24), BackgroundColor3 = Ui.WHITE, ZIndex = 20, Parent = mid }, { Ui.round(), Ui.stroke(2, Ui.LINE), Ui.gradient("#ef5350", "#b71c1c") })
			t:SetAttribute("Flat", true)
			Ui.text({ Text = tagText, TextSize = 13, Size = UDim2.fromScale(1, 1), Stroke = 1.5, ZIndex = 20, Parent = t })
			local name = if cur == nil then "Town champ!" elseif cur.locked then "???" else cur.def.name
			local nameSize = 26
			while nameSize > 18 and Ui.textWidth(name, nameSize) + rivals.RIVAL_VISITS * 16 + 12 > room do
				nameSize -= 1
			end
			local nameW = math.min(room - rivals.RIVAL_VISITS * 16 - 10, math.ceil(Ui.textWidth(name, nameSize)) + 6)
			local nameY = math.floor(topH / 2 - 16)
			Ui.text({ Text = name, TextSize = nameSize, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, nameY), Size = UDim2.fromOffset(nameW, 32), Stroke = 2.5, Shadow = 2, ZIndex = 20, Parent = mid })
			if cur and not cur.locked then
				-- Visits so far, as pips beside the name (.rm-rival-visits).
				local pips = Ui.new("Frame", { Position = UDim2.fromOffset(nameW + 6, nameY + 10), Size = UDim2.fromOffset(rivals.RIVAL_VISITS * 16, 13), BackgroundTransparency = 1, ZIndex = 20, Parent = mid }, {
					Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				for i = 1, rivals.RIVAL_VISITS do
					local pip = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(13, 13), BackgroundColor3 = if i <= cur.visit then Color3.fromHex("#ffd54f") else Ui.WHITE, BackgroundTransparency = if i <= cur.visit then 0 else 0.55, ZIndex = 20, Parent = pips }, { Ui.round(), Ui.stroke(1.5, Ui.LINE) })
					pip:SetAttribute("Flat", true)
				end
			end
			-- What they say, as a quote on a dark glass strip, bottom left like every card's words.
			local line = if cur == nil then "Every rival beaten." elseif cur.locked then `Rolls into town at level {rivals.RIVAL_LEVEL}.` elseif (cur.away or 0) > 0 then `Tuning up. Back in {math.max(0, math.ceil((cur.away - now()) / 60000))}m.` elseif cur.visit == 0 then cur.def.lines.intro else cur.def.lines.back[cur.visit]
			local quote = `“{line}”`
			local qw = math.min(room, math.ceil(Ui.textWidth(quote, 14) * 1.04) + 22)
			local bub = Ui.new("Frame", { Name = "Quote", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -PAD), Size = UDim2.fromOffset(qw, CHIP_H), BackgroundColor3 = Color3.fromHex("#0b1530"), BackgroundTransparency = 0.55, ZIndex = 20, Parent = mid }, { Ui.round() })
			Ui.text({ Text = quote, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.WHITE, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(11, 0), Size = UDim2.new(1, -22, 1, 0), ZIndex = 20, Parent = bub })
		end

		-- ── Events: the weekly event and the Time Trial, then the daily and weekly modes ──────────
		lane("events")
		local evFace = hubTile(at(2, 0, 1, y, tileH), "Event", function()
			show("event")
		end)
		local halfW = (canvasW - TG) / 2 - 2 * INSET
		burst(evFace, { c = BURST.event, w = halfW, h = th, cars = mineCars, yaw = -62, pitch = 14 })
		hubTag(evFace, "WEEKLY EVENT", BURST.event[1])
		title(evFace, ev.name, 22, halfW * 0.58)
		do
			local pipsText = `{string.rep("●", evWon)}{string.rep("○", events.EVENT_RACES - evWon)}`
			local c = chips(evFace, { if evWon >= events.EVENT_RACES then "✔ Cleared" else pipsText .. "      ", `⏳ {trial.shortLeft(data.msToNextWeek())}` }, halfW - 2 * PAD)[1]
			-- The event skin's swatch (.rm-ev-swatch).
			local skin = data.skinDef(ev.skin)
			if skin and skin.swatch and evWon < events.EVENT_RACES then
				local sw = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromHex("#888888"), ZIndex = 4, Parent = c }, { Ui.round(), Ui.stroke(1.5, Ui.WHITE) })
				local ok, swc = pcall(Color3.fromHex, string.match(skin.swatch, "#%x%x%x%x%x%x") or "#888888")
				if ok then
					sw.BackgroundColor3 = swc
				end
			end
		end

		local week = trial.trialWeek()
		local tvn = trial.trialVenue(week)
		local trialFace = hubTile(at(2, 1, 1, y, tileH), "Trial", function()
			show("trial")
		end)
		burst(trialFace, { c = BURST.trial, w = halfW, h = th, cars = mineCars, yaw = 148, pitch = 13 })
		hubTag(trialFace, "TIME TRIAL", BURST.trial[1])
		title(trialFace, tvn.name, 22, halfW * 0.58)
		local trialBest = PAGES.trial and PAGES.trial.last and PAGES.trial.last.week == week and PAGES.trial.last.board.me
		chips(trialFace, { if trialBest then string.format("⏱️ %.3fs", trialBest.t) else "No time yet", `⏳ {trial.shortLeft(data.msToNextWeek())}` }, halfW - 2 * PAD)
		y += tileH + TG + 4

		-- The weekly boss (RacePages/Boss): a full-width night tile with the boss's car.
		if PAGES.boss then
			local boss = Bosses.forWeek(week)
			local bossCar = data.carDef(boss.car)
			local bossFace = hubTile(at(1, 0, 1, y, tileH), "Boss", function()
				show("boss")
			end)
			local bossW = canvasW - 2 * INSET
			burst(bossFace, { c = BURST.boss, w = bossW, h = th, cars = { { model = bossCar.id, color = boss.color } }, yaw = -10, pitch = 7, bottom = PAD, tall = true })
			hubTag(bossFace, "WEEKLY BOSS", BURST.boss[1])
			title(bossFace, `{boss.icon} {boss.name}`, 24, bossW * 0.55)
			local slain = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("BossSlayer") == week
			chips(bossFace, if slain then { "✔ Beaten", `⏳ {trial.shortLeft(data.msToNextWeek())}` } else { boss.title, `Best of {Bosses.BEST_OF}`, `⏳ {trial.shortLeft(data.msToNextWeek())}` }, bossW * 0.62)
			y += tileH + TG + 4
		end

		-- The Cartopia Raceway (shared/Raceway): a full-width stadium tile with your car; its button
		-- takes you there, in your car in the pit lane. The chip says when the next Raceway Grand
		-- Prix is (or that it's on now).
		do
			local function go()
				local r = ReplicatedStorage:WaitForChild("Cartopia"):FindFirstChild("Raceway") :: RemoteEvent?
				if r then
					r:FireServer("travel")
				end
				ctx.close()
			end
			local rwFace = hubTile(at(1, 0, 1, y, tileH), "Raceway", go)
			local rwW = canvasW - 2 * INSET
			burst(rwFace, { c = BURST.raceway, w = rwW, h = th, cars = mineCars, yaw = 34, bottom = PAD, right = PAD + (if phone then 130 else 160) + 10, tall = true })
			hubTag(rwFace, "RACEWAY", BURST.raceway[1])
			title(rwFace, "Cartopia Raceway", 24, rwW * 0.5)
			local Ev = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HubEvents")) :: any
			local t = workspace:GetServerTimeNow()
			local st = Ev.state(t)
			chips(rwFace, { if st.id == "race" and st.phase == "live" then "Grand Prix LIVE now!" else `Grand Prix at {Ev.localTime(Ev.nextStart("race", t))}` }, rwW * 0.6)
			local bw = if phone then 130 else 160
			goButton(rwFace, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -PAD, 1, -PAD), Size = UDim2.fromOffset(bw, BTN_H) }, "DRIVE THERE", go, "green", BTN_TEXT)
			y += tileH + TG + 4
		end

		-- ── The small buttons (.rm-mini): blue game buttons with a coloured icon disc ──────────────
		-- A mode with its own page opens it; modes still to come show the next one locked with the
		-- level it opens at (MODE_LEVEL), so a new player starts with a short menu.
		local function modeGo(label: string, fallback: (() -> ())?): (() -> ())?
			for id, p in PAGES do
				if p.mini and p.mini.label == label then
					local go = p.mini.go
					return function()
						if go then
							go(ctx, api)
						else
							show(id)
						end
					end
				end
			end
			return fallback
		end
		local has = function(m: string): boolean
			return level >= (hubModes.MODE_LEVEL[m] or 0)
		end
		local MINI_COLOR = { live = "#43c84a", ghosts = "#a678ff", cups = "#ffb300", road = "#26c6da", blast = "#ef5350", custom = "#26a69a" }
		local cols = if phone then 4 else math.max(3, math.floor((W - 10 + 8) / 168))
		local miniH = if phone then 78 else 48
		local function minis(items: { any }, locked: { string })
			-- The next mode to come in this lane, locked.
			local soonest: string? = nil
			for _, m in locked do
				if not has(m) and (soonest == nil or hubModes.MODE_LEVEL[m] < hubModes.MODE_LEVEL[soonest]) then
					soonest = m
				end
			end
			local list2 = {}
			for _, it in items do
				if it.mode == nil or has(it.mode) then
					table.insert(list2, it)
				end
			end
			if soonest then
				table.insert(list2, { icon = "🔒", label = hubModes.MODE_NAME[soonest], soon = hubModes.MODE_LEVEL[soonest] })
			end
			local rowsN = math.ceil(#list2 / cols)
			local holder = Ui.new("Frame", { Name = "Minis", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, rowsN * (miniH + 10)), BackgroundTransparency = 1, Parent = canvas })
			for i, it in list2 do
				local c, r = (i - 1) % cols, (i - 1) // cols
				local x, w = col(cols, c, 1, 8)
				local where = { LayoutOrder = i, Name = it.label, Position = UDim2.new(x, UDim.new(0, r * (miniH + 10))), Size = UDim2.new(w, UDim.new(0, miniH)), Parent = holder }
				local shadow, face
				if it.soon then
					shadow, face = Ui.shadowed(where, { radius = 16, stroke = 2.5, drop = 0, dark = 0.35, class = "TextButton", color = Color3.fromHex("#e8eef7") })
					face.Activated:Connect(function()
						ctx.toast(`{it.label} opens at level {it.soon}`)
					end)
					shadow:SetAttribute("NoMotion", true)
					face:SetAttribute("NoMotion", true)
				else
					shadow, face = Ui.button(where, "garage", it.go, { radius = 16, stroke = 3, drop = 4 })
				end
				shadow.Parent = holder
				local disc = if phone then 34 else 32
				local discColor = Color3.fromHex(if it.soon then "#f0b9a0" else (it.color or "#ff7a45"))
				local icon = Ui.new("Frame", { AnchorPoint = if phone then Vector2.new(0.5, 0) else Vector2.new(0, 0.5), Position = if phone then UDim2.new(0.5, 0, 0, 7) else UDim2.new(0, 7, 0.5, -1), Size = UDim2.fromOffset(disc, disc), BackgroundColor3 = discColor, BackgroundTransparency = if it.soon then 0.3 else 0, Parent = face }, { Ui.round(), Ui.stroke(2.5, Ui.LINE, if it.soon then 0.6 else 0) })
				Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(discColor:Lerp(Ui.WHITE, 0.45), discColor), Parent = icon })
				Ui.text({ Text = it.icon, TextSize = if phone then 18 else 17, Size = UDim2.fromScale(1, 1), Parent = icon })
				local labelProps: { [string]: any } = { Text = it.label, TextSize = if phone then 13 else 15, TextWrapped = true, LineHeight = 0.9, Parent = face }
				if it.soon then
					labelProps.TextColor3 = Color3.fromHex("#4a6283")
				else
					labelProps.Stroke = 2
					labelProps.Shadow = 1.5
				end
				if phone then
					labelProps.Position = UDim2.new(0, 3, 0, disc + 9)
					labelProps.Size = UDim2.new(1, -6, 1, -(disc + 13))
					labelProps.TextYAlignment = Enum.TextYAlignment.Top
				else
					labelProps.TextXAlignment = Enum.TextXAlignment.Left
					labelProps.Position = UDim2.fromOffset(disc + 14, 0)
					labelProps.Size = UDim2.new(1, -(disc + 18), 1, 0)
				end
				Ui.text(labelProps)
				-- A count or "!" in the corner (.rm-dot): Lv N on the locked one, ! on a Daily Run not run today.
				local dot = if it.soon then `Lv {it.soon}` else it.dot
				if dot then
					local dw = math.ceil(Ui.textWidth(dot, 12)) + 14
					local d = Ui.new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -9), Size = UDim2.fromOffset(dw, 20), BackgroundColor3 = Color3.fromHex(if it.soon then "#4a6283" else "#43a047"), ZIndex = 3, Parent = shadow }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
					Ui.text({ Text = dot, TextSize = 12, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = d })
				end
			end
			y += rowsN * (miniH + 10) + GAP
		end
		local dailyPage = PAGES.daily
		local dailyDue = dailyPage and dailyPage.due and dailyPage.due(s) or false
		minis({
			{ icon = "📅", label = "Daily Run", go = modeGo("Daily Run", soon("The Daily Run")), dot = if dailyDue then "!" else nil },
			{ icon = "🛣️", label = "Trophy Road", mode = "road", color = MINI_COLOR.road, go = modeGo("Trophy Road", soon("The Trophy Road")) },
			{ icon = "🏆", label = "Class Cups", mode = "cups", color = MINI_COLOR.cups, go = modeGo("Class Cups", soon("Class Cups")) },
			{ icon = "🌍", label = "World Tour", mode = "world", go = modeGo("World Tour", soon("The World Tour")) },
		}, { "road", "cups", "world" })

		-- ── Free play ─────────────────────────────────────────────────────────────────────────────
		lane("free")
		minis({
			{ icon = "🏁", label = "Quick race", go = function()
				show("quick")
			end },
			{ icon = "🟢", label = "Live", color = MINI_COLOR.live, go = modeGo("Live", soon("Live races")) },
			{ icon = "👻", label = "Ghosts", mode = "ghosts", color = MINI_COLOR.ghosts, go = modeGo("Ghosts", soon("Ghost races")) },
			{ icon = "💥", label = "Bumper Blast", mode = "blast", color = MINI_COLOR.blast, go = modeGo("Bumper Blast", soon("Bumper Blast")) },
			{ icon = "🛠️", label = "Custom race", mode = "custom", color = MINI_COLOR.custom, go = modeGo("Custom race", soon("Custom races")) },
			{ icon = "🔧", label = "Tuner Trials", mode = "tuner", go = modeGo("Tuner Trials", soon("Tuner Trials")) },
			{ icon = "🎆", label = "Flair", mode = "flair", go = modeGo("Flair", soon("Flair")) },
		}, { "ghosts", "blast", "custom", "tuner", "flair" })

		y += 14
		canvas.Size = UDim2.new(1, -16, 0, y)
		scroll.CanvasSize = UDim2.fromOffset(0, y)
		-- ── The lanes as tabs in the header: tap one to scroll to it; the lane in view is lit ─────
		do
			local head = overlay:FindFirstChild("Head", true) :: Frame?
			local TABS = { { id = "story", label = "📖 Story" }, { id = "events", label = "📅 Events" }, { id = "free", label = "🎮 Free play" } }
			local TAB_TEXT = 16
			local widths, tabsW = {}, 8
			for i, it in TABS do
				widths[i] = math.ceil(Ui.textWidth(it.label, TAB_TEXT)) + 30
				tabsW += widths[i] + 4
			end
			-- In the blue header when it has room beside the title, else at the top of the page.
			local sheetW = canvasW + 16 + 28
			local inHead = head ~= nil and sheetW - 200 - 120 >= tabsW + 16
			local track = Ui.new("Frame", { Name = "HubTabs", Size = UDim2.fromOffset(tabsW, 40), BackgroundColor3 = Color3.fromHex("#0a1e46"), BackgroundTransparency = 0.6, ZIndex = 3 }, { Ui.corner(14), Ui.stroke(2, Ui.LINE, 0.5) })
			track:SetAttribute("Flat", true)
			if inHead and head then
				track.AnchorPoint = Vector2.new(0.5, 0.5)
				track.Position = UDim2.new(0.5, 0, 0.5, -1)
				track.Parent = head
			else
				track.Position = UDim2.fromOffset(0, 0)
				track.BackgroundColor3 = Ui.SEG
				track.BackgroundTransparency = 0
				track.Parent = page
				scroll.Position = UDim2.fromOffset(0, 48)
				scroll.Size = UDim2.new(1, 0, 1, -48)
			end
			local pills: { [string]: { b: TextButton, t: TextLabel, side: Frame } } = {}
			local x = 4
			local lit: string? = nil
			local function light(id: string)
				if lit == id then
					return
				end
				lit = id
				for pid, p in pills do
					local on = pid == id
					p.b.BackgroundTransparency = if on then 0 else 1
					p.side.Visible = on
					p.t.TextColor3 = if on then Ui.INK elseif inHead then Ui.WHITE else Color3.fromHex("#546e7a")
					local st = p.t:FindFirstChildOfClass("UIStroke")
					if st then
						st.Enabled = not on and inHead
					end
				end
			end
			for i, it in TABS do
				local w = widths[i]
				local side = Ui.new("Frame", { Name = "Side", ZIndex = 3, BorderSizePixel = 0, BackgroundColor3 = Ui.TAB_EDGE, Position = UDim2.fromOffset(x, 7), Size = UDim2.fromOffset(w, 29), Visible = false, Parent = track }, { Ui.corner(10) })
				local b = Ui.new("TextButton", { Name = it.id, Text = "", AutoButtonColor = false, ZIndex = 4, Position = UDim2.fromOffset(x, 4), Size = UDim2.fromOffset(w, 30), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 1, Parent = track }, { Ui.corner(10) })
				b:SetAttribute("NoMotion", true)
				local t = Ui.text({ Text = it.label, TextSize = TAB_TEXT, Size = UDim2.fromScale(1, 1), Stroke = if inHead then 2 else nil, ZIndex = 4, Parent = b })
				pills[it.id] = { b = b, t = t, side = side }
				b.Activated:Connect(function()
					local maxY = math.max(0, y - scroll.AbsoluteSize.Y)
					local to = math.min(laneTop[it.id] or 0, maxY)
					light(it.id)
					Motion.tween(scroll, 0.35, { CanvasPosition = Vector2.new(0, to) }, "Quad")
				end)
				x += w + 4
			end
			light("story")
			-- The lane in view lights its tab as the page scrolls (the last lane once at the bottom).
			scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				local top = scroll.CanvasPosition.Y
				local maxY = math.max(0, y - scroll.AbsoluteSize.Y)
				local id = "story"
				if top >= maxY - 2 and maxY > 0 then
					id = "free"
				else
					for _, it in TABS do
						if top + 60 >= (laneTop[it.id] or 0) then
							id = it.id
						end
					end
				end
				light(id)
			end)
		end
		-- A phone turned on its side (or a window resized) redraws the page for its new width.
		local wasPhone = phone
		local sizeConn
		sizeConn = page:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local w = width()
			if page.Parent and tab == "hub" and w > 50 and (w < 760) ~= wasPhone then
				sizeConn:Disconnect()
				show("hub")
			end
		end)

		Motion.loop(page, function(t: number, dt: number)
			for _, step in steps do
				step(t, dt)
			end
		end)
	end

	-- ── Quick Race: three rivals ──────────────────────────────────────────────────────────────
	local function quickPage(page: Frame)
		if not quick then
			Ui.text({ Text = "Finding rivals...", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
			return
		end
		local car = myCar()
		local myPi = if car then raceCar.carPi(car) else 0
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalFlex = Enum.UIFlexAlignment.Fill, Parent = page })
		for i, rv in quick do
			local _, card = tile(page, { LayoutOrder = i, Size = UDim2.new(0, 100, 1, 0) }, "#34507f", "#1f3358", true)
			-- The rival's car standing on their Call Card (Race.tsx CardArt; rivals without one wear
			-- the Showroom in their car's colour), its ground at 56% (.rm-qc.cc-stage).
			CallCardArt.stage(card, rv.callCard, { car = { model = rv.model, color = rv.color }, g = 0.56, carH = 0.52, aspect = 0.62 })
			CallCardArt.frame(card, rv.callCard, 0, 15)
			local def = rv.callCard and callCards.callCardDef(rv.callCard)
			if def and def.tier then
				-- The tier's gem (.rm-cc-gem).
				local gem = Ui.new("Frame", { Name = "Gem", Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.fromHex("#080e20"), BackgroundTransparency = 0.45, ZIndex = 2, Parent = card }, { Ui.round(), Ui.stroke(2, CallCardArt.EDGE[def.tier]) })
				Ui.text({ Text = def.icon, TextSize = 15, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = gem })
			end
			-- The name plate fading up from the bottom (.rm-qc-body).
			Ui.new("Frame", { Name = "Body", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 176), BackgroundColor3 = Color3.fromHex("#060a1a"), BorderSizePixel = 0, ZIndex = 1, Parent = card }, {
				Ui.corner(15),
				Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.22), NumberSequenceKeypoint.new(1, 0.1) }) }),
			})
			Ui.text({ Text = rv.name, TextSize = 24, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -118), Size = UDim2.new(1, -20, 0, 30), Stroke = 2.5, Shadow = 2, TextScaled = true, ZIndex = 2, Parent = card })
			Ui.text({ Text = rv.carName, Body = true, TextSize = 15, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -96), Size = UDim2.new(1, -20, 0, 20), TextColor3 = Color3.fromHex("#cfe0ff"), ZIndex = 2, Parent = card })
			local skill = if rv.skill and data.SKILLS[rv.skill] then `  {data.SKILLS[rv.skill].icon}` else ""
			Ui.text({ Text = `PI {rv.pi}{skill}`, TextSize = 18, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -70), Size = UDim2.new(1, -20, 0, 24), TextColor3 = if rv.pi > myPi then Color3.fromHex("#ff8a80") else Color3.fromHex("#ffd54f"), ZIndex = 2, Parent = card })
			local shadow = raceButton(card, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -24, 0, 48) }, rv.prize, function()
				start("quick", i)
			end)
			shadow.ZIndex = 2
		end
	end

	-- ── Campaign: chapters along the top, the picked one's five races ─────────────────────────
	local function campaignPage(page: Frame)
		local list = campaign
		if not list then
			Ui.text({ Text = "Loading...", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
			return
		end
		local sel: number = lastChapter or 0
		if not list[sel] then
			sel = 1
			for i, ch in list do
				if ch.open then
					sel = i
				end
			end
			local found = false
			for i, ch in list do
				if ch.open and not ch.cleared then
					sel = i
					found = true
					break
				end
			end
			-- Everything open is cleared, and the next chapter waits only on its racing licence:
			-- that chapter, with its TAKE TEST card.
			if not found then
				for i, ch in list do
					if not ch.open and ch.starsOpen then
						sel = i
						break
					end
				end
			end
		end
		local nodes = Ui.scroller({ Size = UDim2.new(1, 0, 0, 66), ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), Parent = page })
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = nodes })
		for i, ch in list do
			local n = 0
			for _, r in ch.races do
				n += r.stars
			end
			local v = venues.venue(ch.venue)
			local _, face = Ui.button({ LayoutOrder = i, Size = UDim2.fromOffset(58, 58) }, if i == sel then "tab" elseif ch.open then "white" else "grey", function()
				lastChapter = i
				show("campaign")
			end, { radius = 14, drop = 3, flat = true })
			;(face.Parent :: Instance).Parent = nodes
			Ui.text({ Text = if ch.open then (v.icon or "🏁") else "🔒", TextSize = 24, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 30), Parent = face })
			Ui.text({ Text = `★{if ch.open then n else ch.starsNeed}`, TextSize = 13, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 16), TextColor3 = DARK, Parent = face })
		end
		local ch = list[sel]
		local v = venues.venue(ch.venue)
		local left = Ui.new("Frame", { Position = UDim2.fromOffset(0, 76), Size = UDim2.new(0.38, -6, 1, -76), BackgroundTransparency = 1, Parent = page })
		local _, banner = tile(left, { Size = UDim2.fromScale(1, 1) }, "#ff8a3d", "#c2410c", true)
		Ui.text({ Text = `Chapter {sel}   {v.name}`, Body = true, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -28, 0, 18), Parent = banner })
		Ui.text({ Text = ch.name, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 72), TextYAlignment = Enum.TextYAlignment.Top, Stroke = 3, Shadow = 3, Parent = banner })
		Ui.text({ Text = v.icon or "🏁", TextSize = 90, Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, 0, 0, 110), Parent = banner })
		Ui.text({ Text = `{if ch.cleared then "✔" else "🏁"} {money(ch.coins)}  💎{ch.bucks}  🏆{ch.trophies}`, Body = true, TextSize = 15, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -40), Size = UDim2.new(1, -28, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })
		Ui.text({ Text = `★★★ every race: 💎{ch.starBucks}`, Body = true, TextSize = 15, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -14), Size = UDim2.new(1, -28, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })

		local rows = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 76), Size = UDim2.new(0.62, -6, 1, -76), BackgroundTransparency = 1, Parent = page }, {
			Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		if not ch.open then
			if not ch.starsOpen then
				Ui.text({ LayoutOrder = 1, Text = `🔒 Get ★{ch.starsNeed} in the chapters before to open {ch.name}`, Body = true, TextSize = 18, TextWrapped = true, Size = UDim2.new(1, 0, 0, if ch.licence and not ch.licence.has then 48 else 80), TextColor3 = Ui.MUTED, Parent = rows })
			end
			-- Its racing licence (shared/Licences): a short driving test at the Raceway.
			local lic = ch.licence
			if lic and not lic.has then
				local box = Ui.new("Frame", { Name = "LicenceCard", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 212), BackgroundColor3 = Ui.WHITE, Parent = rows }, { Ui.corner(16), Ui.stroke(2.5, Color3.fromHex(lic.color):Lerp(Color3.new(0, 0, 0), 0.3)) })
				LicenceRun.badge(box, lic.n, UDim2.fromOffset(132, 82), UDim2.fromOffset(14, 14), not lic.canTake)
				Ui.text({ Name = "Need", Text = `{lic.name} needed`, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(160, 14), Size = UDim2.new(1, -174, 0, 26), TextColor3 = Ui.INK, Parent = box })
				Ui.text({ Name = "Where", Text = `🏁 {lic.what} at the Raceway`, Body = true, Weight = "heavy", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(160, 42), Size = UDim2.new(1, -174, 0, 20), TextColor3 = Ui.MUTED, Parent = box })
				for k, step in lic.steps do
					Ui.text({ Name = `Step{k}`, Text = `{k}. {step}`, Body = true, Weight = "heavy", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(160, 62 + (k - 1) * 20), Size = UDim2.new(1, -174, 0, 20), TextColor3 = Ui.INK, Parent = box })
				end
				local bp = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.new(1, -28, 0, 52), Parent = box }
				if lic.canTake then
					Ui.buy(bp, "🏁 TAKE TEST", "green", function()
						LicenceRun.take(ctx, lic.n)
					end, 22)
				else
					Ui.buy(bp, `🔒 Pass the {lic.before} first`, "grey", nil, 20)
				end
			end
			return
		end
		local car = myCar()
		local myPi = if car then raceCar.carPi(car) else 0
		for i, r in ch.races do
			local rv = r.rival
			local nextOne = r.open and r.stars == 0
			local row = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0.2, -7), BackgroundColor3 = if nextOne then Color3.fromHex("#fff8e1") else Ui.WHITE, BackgroundTransparency = if r.open then 0 else 0.4, Parent = rows }, { Ui.corner(14), Ui.stroke(2, if nextOne then Color3.fromHex("#ffb300") else Ui.EDGE) })
			Ui.text({ Text = if rv.boss then "👑" else tostring(i), TextSize = 22, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0, 34, 1, 0), TextColor3 = DARK, Parent = row })
			local pic = Thumb.new("Cars", rv.model, UDim2.new(0, 70, 1, -6), Color3.fromHex(rv.color))
			pic.Position = UDim2.fromOffset(40, 3)
			pic.Parent = row
			Ui.text({ Text = rv.name, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 116, 0, 4), Size = UDim2.new(1, -330, 0.5, 0), TextColor3 = Ui.INK, Parent = row })
			local skill = if rv.skill and data.SKILLS[rv.skill] then ` {data.SKILLS[rv.skill].icon}` else ""
			Ui.text({ Text = `{stars(r.stars)}   PI {rv.pi}{skill}`, Body = true, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 116, 0.5, -2), Size = UDim2.new(1, -330, 0.5, 0), TextColor3 = if rv.pi > myPi then Color3.fromHex("#c62828") else Ui.MUTED, Parent = row })
			if r.open then
				raceButton(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(190, 44) }, rv.prize, function()
					start("campaign", { chapter = sel - 1, race = i - 1 })
				end, if r.stars > 0 then "garage" else "green")
			else
				Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(190, 44), Parent = row }, "🔒", "grey")
			end
		end
	end

	-- ── Paint rivals: the picked one on a banner, their colour as the prize, the roster ─────────
	local function rowsPage(page: Frame)
		local list = rows
		if not list then
			Ui.text({ Text = "Loading...", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
			return
		end
		local byId: { [string]: any } = {}
		local nextUp: string? = nil
		for i, card in list do
			local def = paintRivals.PAINT_RIVALS[i]
			byId[def.id] = card
			if not nextUp and (card.wins or 0) == 0 then
				nextUp = def.id
			end
		end
		local sel = if lastRow and byId[lastRow] then lastRow else (nextUp or paintRivals.PAINT_RIVALS[1].id)
		local def = paintRivals.paintRival(sel)
		local card = byId[sel]
		local beaten = (card.wins or 0) > 0
		local v = venues.venue(def.venue)
		local car = myCar()
		local myPi = if car then raceCar.carPi(car) else 0
		local function flames(t: number): string
			return string.rep("🔥", t)
		end
		local paintName = "Paint"
		for _, p in data.PAINTS do
			if p.color == def.paint then
				paintName = p.name
			end
		end

		-- Left: the banner and the prize.
		local left = Ui.new("Frame", { Name = "Picked", Size = UDim2.new(0.42, -6, 1, 0), BackgroundTransparency = 1, Parent = page })
		local base = Color3.fromHex(def.paint)
		local _, banner = tile(left, { Name = "Banner", Size = UDim2.new(1, 0, 0.62, -6) }, if def.night then "#1b2350" else v.sky, if def.night then "#0b1030" else "#14213d", true)
		banner.ClipsDescendants = true
		local pic = Thumb.new("Cars", card.model, UDim2.new(0.62, 0, 0.5, 0), base)
		pic.AnchorPoint = Vector2.new(1, 1)
		pic.Position = UDim2.new(1, -6, 1, -40)
		pic.Parent = banner
		Ui.text({ Text = `{v.icon} {v.name}{if def.night then "   🌙" else ""}   {distance.DIST[def.dist].label}`, Body = true, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 0, 18), Parent = banner })
		Ui.text({ Text = card.name, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 36), Stroke = 3, Shadow = 3, Parent = banner })
		local bubble = Ui.new("Frame", { Position = UDim2.fromOffset(14, 74), Size = UDim2.new(0.62, 0, 0, 44), BackgroundColor3 = Ui.WHITE, Parent = banner }, { Ui.corner(12), Ui.stroke(2, Ui.LINE) })
		Ui.text({ Text = def.line, Body = true, TextSize = 13, TextWrapped = true, TextColor3 = Ui.INK, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), Parent = bubble })
		local chips = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -10), Size = UDim2.new(1, -24, 0, 26), BackgroundTransparency = 1, Parent = banner }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local skill = if card.skill and data.SKILLS[card.skill] then data.SKILLS[card.skill].icon else nil
		for i, text in { flames(def.tier), `PI {def.pi}`, skill or "", if beaten then `✔ ×{card.wins}` else `🏁 {money(card.prize)}` } do
			if text ~= "" then
				local w = math.ceil(Ui.textWidth(text, 13)) + 18
				local c = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(w, 26), BackgroundColor3 = if i == 4 and beaten then Color3.fromHex("#2e7d32") else DARK, BackgroundTransparency = 0.2, Parent = chips }, { Ui.corner(9) })
				Ui.text({ Text = text, Body = true, TextSize = 13, Size = UDim2.fromScale(1, 1), TextColor3 = if i == 2 and def.pi > myPi then Color3.fromHex("#ff8a80") else Ui.WHITE, Parent = c })
			end
		end

		-- The prize: their colour on your car.
		local prize = Ui.new("Frame", { Name = "Prize", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -62), Size = UDim2.new(1, 0, 0.38, -68), BackgroundColor3 = if beaten then Color3.fromHex("#e8f5e9") else Ui.WHITE, Parent = left }, { Ui.corner(16), Ui.stroke(2.5, if beaten then Color3.fromHex("#43a047") else Ui.EDGE) })
		local mine = if car then Thumb.car(car.model, UDim2.new(0.45, 0, 1, -8), { color = def.paint, finish = car.finish, stripe = car.stripe }, nil, car.mods) else Thumb.new("Cars", card.model, UDim2.new(0.45, 0, 1, -8), base)
		mine.Position = UDim2.fromOffset(6, 4)
		mine.Parent = prize
		Ui.text({ Text = if beaten then "✔" else "🔒", TextSize = 18, Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(24, 24), Parent = prize })
		Ui.text({ Text = paintName, TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.47, 0, 0.5, -30), Size = UDim2.new(0.53, -10, 0, 28), Parent = prize })
		local sw = Ui.new("Frame", { Position = UDim2.new(0.47, 0, 0.5, 4), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = base, Parent = prize }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
		Ui.text({ Text = if beaten then "Yours to paint" else "🎨 Win it", Body = true, TextSize = 14, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(1, 8, 0, 0), Size = UDim2.fromOffset(160, 22), Parent = sw })
		raceButton(left, { Name = "Go", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 52) }, card.prize, function()
			start("row", sel)
		end)

		-- Right: every rival as a tile in their colour, a row per tier.
		local right = Ui.new("Frame", { Name = "Roster", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.58, -6, 1, 0), BackgroundTransparency = 1, Parent = page }, {
			Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for tier = 1, 5 do
			local inTier = {}
			for _, r in paintRivals.PAINT_RIVALS do
				if r.tier == tier then
					table.insert(inTier, r)
				end
			end
			local won = 0
			for _, r in inTier do
				if (byId[r.id].wins or 0) > 0 then
					won += 1
				end
			end
			local rowF = Ui.new("Frame", { Name = `Tier{tier}`, LayoutOrder = tier, Size = UDim2.new(1, 0, 0.2, -5), BackgroundTransparency = 1, Parent = right })
			local head = Ui.new("Frame", { Size = UDim2.new(0, 92, 1, 0), BackgroundColor3 = if won == #inTier then Color3.fromHex("#fff3c4") else Color3.fromHex("#eef3f8"), Parent = rowF }, { Ui.corner(12), Ui.stroke(2, Ui.EDGE) })
			Ui.text({ Text = flames(tier), TextSize = 12, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 16), Parent = head })
			Ui.text({ Text = paintRivals.TIERS[tier + 1], TextSize = 17, TextColor3 = Ui.INK, Position = UDim2.new(0, 0, 0.5, -10), Size = UDim2.new(1, 0, 0, 20), Parent = head })
			Ui.text({ Text = if won == #inTier then "👑" else `{won}/{#inTier}`, Body = true, TextSize = 13, TextColor3 = Ui.MUTED, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 16), Parent = head })
			local tiles = Ui.new("Frame", { Position = UDim2.fromOffset(100, 0), Size = UDim2.new(1, -100, 1, 0), BackgroundTransparency = 1, Parent = rowF }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i, r in inTier do
				local c = byId[r.id]
				local isSel = r.id == sel
				local done = (c.wins or 0) > 0
				local b = Ui.new("TextButton", { Name = r.id, Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.new(0.25, -5, 1, 0), BackgroundColor3 = Color3.fromHex(r.paint):Lerp(Ui.WHITE, 0.55), Parent = tiles }, {
					Ui.corner(12),
					Ui.stroke(if isSel then 3.5 else 2, if isSel then Color3.fromHex("#1e88e5") elseif r.id == nextUp then Color3.fromHex("#ffb300") else Ui.LINE),
				})
				local t = Thumb.new("Cars", c.model, UDim2.new(1, -8, 0.62, 0), Color3.fromHex(r.paint))
				t.Position = UDim2.fromOffset(4, 2)
				t.Parent = b
				Ui.text({ Text = r.icon, TextSize = 18, Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(24, 24), Parent = b })
				if done then
					local tick = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Color3.fromHex("#43a047"), Parent = b }, { Ui.round(), Ui.stroke(1.5, Ui.WHITE) })
					Ui.text({ Text = "✔", TextSize = 12, Size = UDim2.fromScale(1, 1), Parent = tick })
				end
				Ui.text({ Text = `PI {r.pi}`, TextSize = 14, TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 16), Parent = b })
				b.Activated:Connect(function()
					lastRow = r.id
					show("rivals")
				end)
			end
		end
	end

	-- The page last drawn: a new page pops in, a redraw of the same one (fresh data) doesn't.
	local drawn: string? = nil
	show = function(which: string)
		tab = which
		lastTab = which
		if title then
			Ui.setText(title, TITLES[which] or (PAGES[which] and PAGES[which].title) or "Race")
		end
		-- The head's chip: your reputation title on the front page (Race.tsx RepChip).
		local oldChip = headExtras:FindFirstChild("RepChip")
		if oldChip then
			oldChip:Destroy()
		end
		local oldPage = headExtras:FindFirstChild("PageChip")
		if oldPage then
			oldPage:Destroy()
		end
		local oldCard = headExtras:FindFirstChild("MyCard")
		if oldCard then
			oldCard:Destroy()
		end
		-- The front page's lane tabs (it draws them again when it shows).
		local oldTabs = overlay:FindFirstChild("HubTabs", true)
		if oldTabs then
			oldTabs:Destroy()
		end
		if which == "hub" then
			RepChip.draw(headExtras)
		elseif which == "quick" then
			-- Your own Call Card, what other players see behind your car (Race.tsx MyCardChip):
			-- opens the picker.
			local chip = Ui.new("TextButton", { Name = "MyCard", Text = "", AutoButtonColor = false, LayoutOrder = 1, Size = UDim2.fromOffset(64, 30), BackgroundColor3 = Color3.fromHex("#0a1e46"), BackgroundTransparency = 0.65, Parent = headExtras }, {
				Ui.round(),
				Ui.stroke(2, Ui.LINE, 0.45),
			})
			chip.Activated:Connect(function()
				ctx.open("garage", "cards")
			end)
			local swatch = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(34, 24), BackgroundColor3 = Color3.fromHex("#0b1430"), ClipsDescendants = true, Parent = chip }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
			CallCardArt.scene(swatch, store.useGame.getState().callCard, { still = true, aspect = 34 / 24 })
			Ui.text({ Text = "🃏", TextSize = 15, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -42, 1, 0), Parent = chip })
		elseif PAGES[which] and PAGES[which].chip then
			-- A mode's own chip (.rm-head-chip): its progress in a few words.
			local text = PAGES[which].chip(store.useGame.getState())
			local w = math.ceil(Ui.textWidth(text, 13) * 1.05) + 22
			local pc = Ui.new("Frame", { Name = "PageChip", LayoutOrder = 1, Size = UDim2.fromOffset(w, 26), BackgroundColor3 = Color3.fromHex("#0a1e46"), BackgroundTransparency = 0.65, Parent = headExtras }, { Ui.round(), Ui.stroke(2, Ui.LINE, 0.45) })
			Ui.text({ Text = text, Body = true, Weight = "heavy", TextSize = 13, Size = UDim2.fromScale(1, 1), Shadow = 1, ShadowTransparency = 0.6, ShadowColor = Ui.BLACK, Parent = pc })
		end
		content:ClearAllChildren()
		-- A page with its own car bar (the Daily Run's loaner) hides the usual one.
		local ownBar = PAGES[which] ~= nil and PAGES[which].hideBar == true
		barHolder.Visible = not ownBar
		content.Size = if ownBar then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 1, -86)
		local page = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = content })
		if which ~= "hub" then
			-- Back to the front page.
			local back = Ui.buy({ AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(96, 34), Parent = content }, "‹ Back", "garage", function()
				show("hub")
			end, 15)
			local _ = back
			page.Position = UDim2.fromOffset(0, 44)
			page.Size = UDim2.new(1, 0, 1, -44)
		end
		if drawn ~= nil and drawn ~= which then
			Motion.pop(page, 0.22, 0.96)
		end
		drawn = which
		if which == "quick" then
			quickPage(page)
		elseif which == "campaign" then
			campaignPage(page)
		elseif which == "rivals" then
			rowsPage(page)
		elseif PAGES[which] then
			PAGES[which].draw(page, ctx, api)
		else
			hub(page)
		end
	end

	drawBar()
	show(tab)
	-- The rivals and chapters, from the server.
	task.spawn(function()
		local ok, list = Remote.race("campaign", nil, true)
		if ok and overlay.Parent then
			campaign = list
			if tab ~= "quick" then
				show(tab)
			end
		end
	end)
	task.spawn(function()
		local ok, list = Remote.race("rows", nil, true)
		if ok and overlay.Parent then
			rows = list
			if tab == "rivals" then
				show(tab)
			end
		end
	end)
	task.spawn(function()
		local ok, list = Remote.race("rivals", nil, true)
		if ok and overlay.Parent then
			quick = list
			if tab == "quick" then
				show(tab)
			end
		end
	end)
	-- A new car, or another one picked, redraws the bar.
	local function barKey(): string
		local s = store.useGame.getState()
		local car = myCar()
		return `{#s.cars}|{if car then car.uid .. raceCar.carPi(car) .. car.color .. Mastery.medal(car.model) else ""}`
	end
	local shown = barKey()
	local conn = Remote.changed:Connect(function()
		local key = barKey()
		if overlay.Parent and key ~= shown then
			shown = key
			drawBar()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
	end)
	return overlay
end

-- Starts a race from outside the menu (the Crew ladder's ghost races); `back` is the race menu's
-- page to come back to. False when the server didn't start it.
function RaceMenu.start(ctx: any, mode: string, which: any, back: string): boolean
	return race(ctx, mode, which, back)
end

return RaceMenu
