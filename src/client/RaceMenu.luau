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
local venues = require(Game.scene_venues) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Thumb = require(script.Parent.Thumb)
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

-- The car picked to race with, else the best one.
local function myCar(): any?
	local s = store.useGame.getState()
	return raceCar.raceCarOf(s.cars, s.raceCar)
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
				local label = if nx.challenger then `⚔️ Challenger · {money(nx.prize)}` else "↻ Rematch"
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
			title = if ch then `{ch.name} · {if n == data.CAMPAIGN_RACES - 1 then "Boss race" else `Race {n + 1} of {data.CAMPAIGN_RACES}`}` else nil,
			buttons = function(res: any): { DragStrip.Button }?
				local nx = res.next
				if not nx then
					return nil
				end
				local label = if nx.retry then "↻ Retry" else `▶ Next · {money(nx.prize)}`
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
			title = `{rv.name} · Round {(rv.visit or 0) + 1} of {rivals.RIVAL_VISITS}`,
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
		if #s.cars > 1 then
			-- Each tap moves to the next car down by PI, round to the quickest again.
			local function nextCar()
				local list = table.clone(s.cars)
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
		-- A lane's heading (.rm-lane-h).
		-- A ribbon: navy, outlined, with the lane's name in thick white letters.
		local LANE_COLORS = { ["📖 Story"] = { "#ffb547", "#f07b0e" }, ["📅 Events"] = { "#ff6b6b", "#d6283b" }, ["🎮 Free play"] = { "#b48cff", "#7444d9" } }
		local function laneHead(text: string)
			local c = LANE_COLORS[text] or Ui.COLORS.garage
			local w = math.ceil(Ui.textWidth(text, 20)) + 36
			local _, face = Ui.shadowed({ Name = "Lane", Position = UDim2.fromOffset(2, y + 3), Size = UDim2.fromOffset(w, 30) }, { radius = 10, stroke = 2.5, drop = 3, colors = "navy" })
			face:FindFirstChildOfClass("UIGradient"):Destroy()
			Ui.gradient(c[1], c[2]).Parent = face
			Ui.new("Frame", { Name = "Gloss", BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.6, Position = UDim2.fromOffset(8, 2), Size = UDim2.new(1, -16, 0, 3), Parent = face }, { Ui.round() })
			Ui.text({ Text = text, TextSize = 20, Size = UDim2.fromScale(1, 1), Stroke = 2, Shadow = 2, Parent = face })
			;(face.Parent :: Frame).Parent = canvas
			y += 30 + 3 + 12
		end

		-- A tile: navy outline, a gloss along the top, and its picture under the words.
		local function hubTile(where: any, name: string, onClick: (() -> ())?): any
			local shadow, face = Ui.shadowed({ Name = name, Position = where.pos, Size = where.size, Parent = canvas }, { radius = 18, stroke = 3.5, drop = 5, dark = 0.35, class = "TextButton", color = Ui.WHITE })
			face.ClipsDescendants = true
			Ui.new("Frame", { Name = "Ring", BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), ZIndex = 9, Active = false, Parent = face }, { Ui.corner(16), Ui.stroke(2.5, Ui.WHITE, 0.15) })
			if onClick then
				face.Activated:Connect(onClick)
			end
			local _ = shadow
			return face
		end
		local function gloss(face: GuiObject)
			Ui.new("Frame", { Name = "Gloss", BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.7, Position = UDim2.fromOffset(10, 1), Size = UDim2.new(1, -20, 0, 3), ZIndex = 3, Parent = face }, { Ui.round() })
		end
		-- The mode's name on a coloured tab in the corner (.rm-tag).
		local function hubTag(face: GuiObject, text: string, color: string, inset: boolean?)
			-- A pill set in from the corner, so the tile's rounded, clipped edge never cuts it.
			local _ = inset
			local w = math.ceil(Ui.textWidth(text, 15)) + 24
			local base = Color3.fromHex(color)
			local f = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(w, 27), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = face }, { Ui.round(), Ui.stroke(2.5, Ui.LINE) })
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(base:Lerp(Ui.WHITE, 0.25), base), Parent = f })
			Ui.text({ Text = text, TextSize = 15, Size = UDim2.fromScale(1, 1), Stroke = 2, Shadow = 2, ZIndex = 4, Parent = f })
		end
		-- A dark chip of small text (.rm-meta).
		local function chip(parent: Instance, text: string, props: { [string]: any })
			local w = math.ceil(Ui.textWidth(text, 13) * 1.02) + 18
			local f = Ui.new("Frame", { Size = UDim2.fromOffset(w, 26), BackgroundColor3 = Color3.fromHex("#14213d"), BackgroundTransparency = 0.25, ZIndex = 4, Parent = parent }, { Ui.corner(9), Ui.stroke(1.5, Color3.fromHex("#6c7fa3"), 0.3) })
			for k, v in props do
				(f :: any)[k] = v
			end
			Ui.text({ Text = text, Body = true, TextSize = 13, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = f })
			return f
		end
		local function title(face: GuiObject, text: string, bottom: number, size: number?)
			return Ui.text({ Text = text, TextSize = (size or 24) + 2, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -bottom), Size = UDim2.new(1, -24, 0, 60), Stroke = 3, Shadow = 3.5, ZIndex = 4, Parent = face })
		end
		-- The tiles' pictures move, as the web's race clips play behind its tiles (TileClip): the
		-- road streams away under the cars, the start lights count down to green and the gantry
		-- falls behind, the finish banner sways, the Grand Prix car weaves through the bends.
		-- Each tile adds a step here, and one loop runs them while the front page shows.
		local steps: { (number, number) -> () } = {}
		local LIGHT_OFF = Color3.fromHex("#3a3a3a")
		local RED, AMBER, GREEN = Color3.fromHex("#e53935"), Color3.fromHex("#ffb300"), Color3.fromHex("#43e047")
		-- The picture: sky, the road and the cars on it, darker toward the bottom for the words.
		-- o.move: "start" (Campaign), "finish" (Pro Tour), "weave" (Grand Prix) or "cruise".
		local function scene(face: GuiObject, o: { [string]: any })
			local night = o.night == true
			local horizon = o.horizon or 0.6
			-- Everything in the picture sits in one layer under the tile's words, with its own
			-- explicit order (sky, hills, ground, cars, shade) so no two pieces tie.
			local tileFace = face
			face = Ui.new("Frame", { Name = "Scene", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = tileFace })
			-- Sky: three-stop gradient, a soft sun (or moon and stars) and two drifting clouds.
			local sky = Ui.new("Frame", { Name = "Sky", BorderSizePixel = 0, Size = UDim2.fromScale(1, horizon + 0.02), BackgroundColor3 = Ui.WHITE, ZIndex = 1, Parent = face })
			local skyTop = Color3.fromHex(if night then "#0e1533" else (o.skyTop or "#5fb2ff"))
			local skyLow = Color3.fromHex(if night then "#3d3f7d" else (o.skyBottom or "#dff1ff"))
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, skyTop), ColorSequenceKeypoint.new(0.6, skyTop:Lerp(skyLow, 0.6)), ColorSequenceKeypoint.new(1, skyLow) }), Parent = sky })
			local sunAt = UDim2.fromScale(o.sunX or 0.82, horizon * 0.38)
			Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = sunAt, Size = UDim2.fromOffset(64, 64), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex(if night then "#9fb4ff" else "#fff3c4"), BackgroundTransparency = if night then 0.85 else 0.6, ZIndex = 2, Parent = face }, { Ui.round() })
			Ui.new("Frame", { Name = "Sun", AnchorPoint = Vector2.new(0.5, 0.5), Position = sunAt, Size = UDim2.fromOffset(26, 26), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex(if night then "#eef1ff" else "#fff8dc"), ZIndex = 3, Parent = face }, { Ui.round() })
			if night then
				for i = 1, 9 do
					local sx, sy = ((i * 0.618) % 1) * 0.9 + 0.03, ((i * 0.377) % 1) * horizon * 0.8 + 0.02
					Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(sx, sy), Size = UDim2.fromOffset(if i % 3 == 0 then 3 else 2, if i % 3 == 0 then 3 else 2), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.2, ZIndex = 2, Parent = face }, { Ui.round() })
				end
			end
			local clouds: { { f: Frame, x: number } } = {}
			for i, c in { { 0.2, 0.3, 1 }, { 0.6, 0.55, 0.75 } } do
				local cl = Ui.new("Frame", { Name = "Cloud", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(c[1], horizon * c[2]), Size = UDim2.fromOffset(math.round(60 * c[3]), math.round(24 * c[3])), BackgroundTransparency = 1, ZIndex = 3, Parent = face })
				local tint = if night then Color3.fromHex("#5a5f99") else Ui.WHITE
				local tr = if night then 0.55 else 0.1
				local cw, ch = math.round(60 * c[3]), math.round(24 * c[3])
				-- A flat base and two round puffs on top.
				Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(cw, math.round(ch * 0.5)), BorderSizePixel = 0, BackgroundColor3 = tint, BackgroundTransparency = tr, ZIndex = 1, Parent = cl }, { Ui.round() })
				Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.38, 1), Size = UDim2.fromOffset(math.round(ch * 0.9), math.round(ch * 0.9)), BorderSizePixel = 0, BackgroundColor3 = tint, BackgroundTransparency = tr, ZIndex = 1, Parent = cl }, { Ui.round() })
				Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.64, 1), Size = UDim2.fromOffset(math.round(ch * 0.7), math.round(ch * 0.7)), BorderSizePixel = 0, BackgroundColor3 = tint, BackgroundTransparency = tr, ZIndex = 1, Parent = cl }, { Ui.round() })
				table.insert(clouds, { f = cl, x = c[1] + i * 0.1 })
			end
			-- Far hills along the horizon, half hidden behind the ground.
			local hillC = Color3.fromHex(if night then "#2a3a5c" else (o.hills or "#8fc7a0"))
			for _, hl in { { 0.15, 0.55, 0.5 }, { 0.5, 0.7, 0.32 }, { 0.88, 0.6, 0.45 } } do
				Ui.new("Frame", { Name = "Hill", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(hl[1], horizon), Size = UDim2.new(hl[2], 0, horizon * hl[3] * 2, 0), BorderSizePixel = 0, BackgroundColor3 = hillC, ZIndex = 4, Parent = face }, { Ui.round() })
			end
			-- Ground: grass either side of a road that narrows toward the horizon.
			local ground = Ui.new("Frame", { Name = "Ground", BorderSizePixel = 0, Position = UDim2.fromScale(0, horizon), Size = UDim2.fromScale(1, 1 - horizon), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, ZIndex = 5, Parent = face })
			Ui.gradient(o.groundTop or (if night then "#2f5240" else "#86cf6e"), o.groundBottom or (if night then "#1a2e24" else "#4f9e45")).Parent = ground
			local move = o.move or "cruise"
			if o.road ~= false then
				-- Thin slices, each a little wider than the one above: a smooth edge on a big card.
				local N = if o.big then 64 else 34
				local asphaltTop = Color3.fromHex(if night then "#4a5160" else "#a3abb5")
				local asphaltLow = Color3.fromHex(if night then "#262b35" else "#555d68")
				local kerb = Color3.fromHex(if night then "#c9cfd8" else "#ffffff")
				for i = 0, N - 1 do
					local v = (i + 0.5) / N
					local w = 0.16 + 0.78 * v
					local yAt = UDim2.new(0.5, 0, i / N, 0)
					local hh = UDim2.new(0, 0, 1 / N, 1)
					local slice = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = yAt, Size = UDim2.new(w, 0, 0, 0) + hh, BorderSizePixel = 0, BackgroundColor3 = asphaltTop:Lerp(asphaltLow, v), ZIndex = 1, Parent = ground })
					-- White edge lines, wider nearer the camera.
					local ew = math.max(1, math.round(1 + v * 3))
					Ui.new("Frame", { Size = UDim2.new(0, ew, 1, 0), BorderSizePixel = 0, BackgroundColor3 = kerb, ZIndex = 1, Parent = slice })
					Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, ew, 1, 0), BorderSizePixel = 0, BackgroundColor3 = kerb, ZIndex = 1, Parent = slice })
				end
			end
			-- A soft haze where the sky meets the land.
			local haze = Ui.new("Frame", { Name = "Haze", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, horizon), Size = UDim2.new(1, 0, 0, 14), BorderSizePixel = 0, BackgroundColor3 = if night then Color3.fromHex("#6a6fb0") else Ui.WHITE, ZIndex = 6, Parent = face })
			Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }), Parent = haze })
			-- Lane lines running toward you; they stream off toward the horizon as you drive.
			local dashes: { Frame } = {}
			if o.road ~= false then
				for _ = 1, 5 do
					table.insert(dashes, Ui.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#fff4c2"), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2, Parent = ground }, { Ui.corner(1) }))
				end
			end
			local function road(u0: number)
				for i, d in dashes do
					-- u: 0 at the horizon, 1 at the bottom edge; nearer lines are longer and wider.
					local u = 1 - ((i - 1) / #dashes + u0) % 1
					local k = u * u
					d.Position = UDim2.fromScale(0.5, 0.02 + k * 1.05)
					d.Size = UDim2.new(0, 2 + u * 5, 0.03 + k * 0.2, 0)
					d.BackgroundTransparency = 0.1 + (1 - u) * 0.5
				end
			end
			road(0.15)
			local lights: { Frame } = {}
			local bar: Frame? = nil
			local banner: Frame? = nil
			-- On a small tile the start lights hang in the top right corner, clear of the words.
			local small = o.small == true
			local barAt = if small then UDim2.new(1, -12, 0, 10) else UDim2.new(0.5, 0, 0, 18)
			if o.banner == "lights" then
				local lw = if small then 16 else 20
				bar = Ui.new("Frame", { Name = "Lights", AnchorPoint = Vector2.new(if small then 1 else 0.5, 0), Position = barAt, Size = UDim2.fromOffset(lw * 3 + 20, lw + 10), BackgroundColor3 = Color3.fromHex("#1d2433"), ZIndex = 7, Parent = face }, { Ui.corner(8), Ui.stroke(2, Ui.LINE) })
				for i, c in { "#e53935", "#e53935", "#ffb300" } do
					table.insert(lights, Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((i - 0.5) / 3, 0, 0.5, 0), Size = UDim2.fromOffset(lw, lw), BackgroundColor3 = Color3.fromHex(c), Parent = bar }, { Ui.round(), Ui.stroke(1.5, Ui.BLACK, 0.5) }))
				end
			elseif o.banner == "finish" then
				banner = Ui.new("Frame", { Name = "Finish", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 44), Size = UDim2.new(1.1, 0, 0, 28), BackgroundColor3 = Color3.fromHex("#b3262e"), BorderSizePixel = 0, ZIndex = 7, Parent = face })
				Ui.gradient("#d23a3f", "#8e1f27").Parent = banner
				Ui.text({ Text = "FINISH", TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.WHITE, Stroke = 1.5, Parent = banner })
				for i = 0, 27 do
					Ui.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = if i % 2 == 0 then Ui.WHITE else Ui.BLACK, Position = UDim2.new(i / 28, 0, 1, 0), Size = UDim2.new(1 / 28, 1, 0, 6), Parent = banner })
				end
			end
			local cars = o.cars or {}
			local pics: { { pic: ViewportFrame, at: UDim2, shadow: Frame, sat: UDim2 } } = {}
			for i, c in cars do
				local n = #cars
				local w = if n == 1 then 0.62 else 0.48
				local x = if n == 1 then 0.5 else (i - 0.5) / n
				local carsAt = o.carsAt or 0.8
				-- A shadow under each car, so it sits on the road instead of floating.
				local sh = Ui.new("Frame", { Name = "CarShadow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, carsAt, -4), Size = UDim2.new(w * 0.4, 0, 0, 10), BorderSizePixel = 0, BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.65, ZIndex = 7, Parent = face }, { Ui.round() })
				local pic = Thumb.new("Cars", c.model, UDim2.fromScale(w, o.carsH or 0.42), Color3.fromHex(c.color))
				pic.AnchorPoint = Vector2.new(0.5, 1)
				pic.Position = UDim2.fromScale(x, carsAt)
				pic.ZIndex = 8
				pic.Parent = face
				table.insert(pics, { pic = pic, at = pic.Position, shadow = sh, sat = sh.Position })
			end
			local shade = Ui.new("Frame", { Name = "Shade", BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0b1530"), Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = face })
			Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0.3) }), Parent = shade })
			gloss(tileFace)

			-- Each tile starts at its own point in the loop, so they don't all move in step.
			local offset = 1.2 + #steps * 1.3
			local barScale = if bar then Motion.scaleOf(bar) else nil
			local roadAt = 0
			table.insert(steps, function(t: number, dt: number)
				local tt = t + offset
				local speed = 0.55
				if move == "start" then
					-- 5 seconds: red, red, amber, then green; the cars launch and the gantry falls behind.
					local ph = tt % 5
					local go = ph >= 1.5
					local lit = if ph < 0.5 then 1 elseif ph < 1 then 2 elseif ph < 1.5 then 3 else 0
					for i, l in lights do
						l.BackgroundColor3 = if go then GREEN elseif i <= lit then (if i == 3 then AMBER else RED) else LIGHT_OFF
					end
					local g = if go then math.min(1, (ph - 1.5) / 3) else 0
					local e = 1 - (1 - g) ^ 2
					if bar and barScale then
						barScale.Scale = 1 - e * 0.7
						if not small then
							bar.Position = UDim2.new(0.5, 0, horizon * e * 0.92, 18 * (1 - e))
						end
						bar.Visible = g < 1
					end
					speed = if go then 0.25 + e * 0.9 else 0
				elseif move == "finish" and banner then
					-- The banner flaps in the wind.
					banner.Rotation = math.sin(tt * 1.7) * 1.6
					banner.Position = UDim2.new(0.5, 0, 0, 44 + math.sin(tt * 2.3) * 2)
					speed = 0.8
				elseif move == "weave" then
					speed = 0
				end
				roadAt = (roadAt + speed * dt) % 1
				road(roadAt)
				-- The cars: an engine's rumble, a racer edging ahead and back, a weave through bends.
				for i, p in pics do
					local x, y, r = 0, math.sin(tt * 19 + i * 2) * 0.8, 0
					if move == "finish" or (move == "start" and #pics > 1) then
						y += math.sin(tt * 0.9 + i * math.pi) * 3
					elseif move == "weave" then
						x = math.sin(tt * 1.1) * 10
						r = math.cos(tt * 1.1) * 5
					else
						y += math.sin(tt * 1.4 + i) * 1.5
					end
					p.pic.Position = p.at + UDim2.fromOffset(x, y)
					p.pic.Rotation = r
					p.shadow.Position = p.sat + UDim2.fromOffset(x, 0)
				end
				for i, c in clouds do
					c.f.Position = UDim2.fromScale((c.x + tt * 0.006 * i) % 1.3 - 0.15, c.f.Position.Y.Scale)
				end
			end)
		end
		local function goButton(parent: Instance, props: { [string]: any }, text: string, onClick: (() -> ())?, kind: string?)
			props.Parent = parent
			props.ZIndex = 5
			local shadow, face = Ui.buy(props, text, kind or "green", onClick, 16)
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
		local function tourScene(face: GuiObject, carsAt: number?, carsH: number?)
			scene(face, { banner = "finish", move = "finish", night = leg.night, cars = if car then { { model = car.model, color = car.color }, { model = (if list and list[1] and list[1].races[5] then list[1].races[5].rival.model else car.model), color = "#cfd8dc" } } else {}, carsAt = carsAt or 0.66, carsH = carsH or 0.36, horizon = 0.42 })
		end

		-- The weekly event's progress, used by the lead card and its tile.
		local ev = events.eventFor()
		local evp = events.eventProgress(s.event)
		local evWon = if evp then evp.won or 0 else 0
		-- The PI the event's rivals sit around: the one entered with, else the best car's (Race.tsx evBase).
		local evBest = raceCar.bestCar(s.cars or {})
		local evBase = if evp and evp.pi then evp.pi elseif evBest then raceCar.carPi(evBest) else 0
		local function eventScene(face: GuiObject)
			scene(face, { night = ev.night, horizon = 0.5, skyTop = "#ff9a5a", skyBottom = "#ffe3b8", sunX = 0.7, hills = "#c9a27a", groundTop = "#e3c48c", groundBottom = "#b98a55", cars = if car then { { model = car.model, color = car.color } } else {}, carsAt = 0.84, carsH = 0.4 })
		end

		-- ── The Next race card: the next campaign race, else this week's event, else the next Pro
		-- Tour leg, else a quick race (hubModes.nextRace). Its button is the screen's one big button.
		local pick = if list == nil then "loading" else hubModes.nextRace(if nextRace then nextRace - 1 else -1, evWon < events.EVENT_RACES, tourOpen)
		local leadH = if phone then 196 else 220
		local lead = hubTile({ pos = UDim2.fromOffset(0, y), size = UDim2.new(1, 0, 0, leadH) }, "Lead", nil)
		do
			local hero: { [string]: any }
			if pick == "campaign" and list and nextRace and rv then
				local ch = list[ci]
				hero = { tag = "CAMPAIGN", title = `{rv.name}{if rv.boss then " 👑" else ""}`, meta = `{ch.name} · {nextRace}/{#ch.races}`, prize = rv.prize, open = "campaign", go = function()
					start("campaign", { chapter = ci - 1, race = nextRace :: number - 1 })
				end }
				scene(lead, { big = true, banner = "lights", move = "start", cars = campCars, carsAt = 0.66, carsH = 0.4, horizon = 0.45 })
			elseif pick == "event" then
				hero = { tag = "WEEKLY EVENT", title = ev.name, meta = `{evWon + 1}/{events.EVENT_RACES} · ⏳ {trial.shortLeft(data.msToNextWeek())}`, prize = events.eventPrize(evBase, evWon), open = "event", go = function()
					start("event", nil)
				end }
				eventScene(lead)
			elseif pick == "tour" then
				hero = { tag = "PRO TOUR", title = tour.tourRivalName(won), meta = if leg.night then `{tv.name} at Midnight` else `{tv.name} {leg.name}`, prize = fairRace.tourPayNow(won), open = "tour", go = function()
					start("tour", nil)
				end }
				tourScene(lead, 0.66, 0.4)
			else
				hero = { tag = if pick == "loading" then "" else "QUICK RACE", title = if pick == "loading" then "Loading..." else "Pick a rival", meta = if pick == "loading" then nil else "🏁", prize = nil, open = "quick", go = function()
					show("quick")
				end }
				scene(lead, { big = true, banner = "lights", move = "start", cars = campCars, carsAt = 0.66, carsH = 0.4, horizon = 0.45 })
			end
			if pick ~= "loading" then
				lead.Activated:Connect(function()
					show(hero.open)
				end)
			end
			-- The green ▶ NEXT RACE tab in the corner.
			local tagText = "▶ NEXT RACE"
			local tw = math.ceil(Ui.textWidth(tagText, 17)) + 30
			local t = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(tw, 34), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = lead }, { Ui.round(), Ui.stroke(2.5, Ui.LINE), Ui.gradient("#7ee05a", "#2f9e35") })
			Ui.text({ Text = tagText, TextSize = 17, Size = UDim2.fromScale(1, 1), Stroke = 2.5, Shadow = 2, ZIndex = 4, Parent = t })
			-- The words sit above the button on a phone, beside it on wider screens.
			local foot = if phone then 78 else 16
			local right = if phone then 12 else 162
			local hasMeta = hero.meta ~= nil
			if hasMeta then
				chip(lead, hero.meta, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -foot) })
			end
			local titleBottom = foot + (if hasMeta then 32 else 0)
			local big = if phone then 30 else 36
			Ui.text({ Text = hero.title, TextSize = big, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -titleBottom), Size = UDim2.new(1, -16 - right, 0, big * 2.2), Stroke = 3, Shadow = 3, ZIndex = 4, Parent = lead })
			if hero.tag ~= "" then
				Ui.text({ Text = hero.tag, TextSize = 13, TextColor3 = Color3.fromHex("#ffe066"), TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -(titleBottom + big + 8)), Size = UDim2.new(1, -32, 0, 16), Stroke = 1.5, ZIndex = 4, Parent = lead })
			end
			if pick ~= "loading" then
				local label = if hero.prize ~= nil then `🏁 {money(hero.prize)}  ⛽{data.RACE_FUEL}` else "🏁 Go"
				local where: { [string]: any } = if phone
					then { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, 56) }
					else { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(math.max(140, math.ceil(Ui.textWidth(label, 24)) + 40), 64) }
				where.Parent = lead
				where.ZIndex = 5
				local shadow = Ui.buy(where, label, "green", hero.go, if phone then 24 else 24)
				for _, d in shadow:GetDescendants() do
					if d:IsA("GuiObject") then
						d.ZIndex = 5
					end
				end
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
		laneHead("📖 Story")
		local tileH = if phone then 140 else 132
		local campAt, tourAt, gpAt
		if phone then
			campAt, tourAt = at(2, 0, 1, y, tileH), at(2, 1, 1, y, tileH)
			gpAt = at(2, 0, 2, y + tileH + TG + 4, tileH)
			y += (tileH + TG + 4) * 2
		else
			campAt, tourAt, gpAt = at(3, 0, 1, y, tileH), at(3, 1, 1, y, tileH), at(3, 2, 1, y, tileH)
			y += tileH + TG + 4
		end

		local camp = hubTile(campAt, "Campaign", campOpen)
		scene(camp, { banner = "lights", small = true, move = "start", cars = campCars, carsAt = 0.66, carsH = 0.4, horizon = 0.42 })
		hubTag(camp, "CAMPAIGN", "#ffb21a")
		if list then
			local ch = list[ci]
			title(camp, ch.name, 46, 20)
			chip(camp, `{ci}/{#list} · ⭐ {got}/{total}`, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -18) })
			local barBg = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -6), Size = UDim2.new(1, -20, 0, 7), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.7, ZIndex = 4, Parent = camp }, { Ui.round(), Ui.stroke(1.5, Ui.LINE) })
			local fill = Ui.new("Frame", { Size = UDim2.fromScale(if total > 0 then got / total else 0, 1), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = barBg }, { Ui.round() })
			Ui.gradient("#ffe066", "#ff9f1a").Parent = fill
		else
			title(camp, "Loading...", 12, 20)
		end

		local tourFace = hubTile(tourAt, "Tour", function()
			show("tour")
		end)
		tourScene(tourFace)
		hubTag(tourFace, "PRO TOUR", "#b48cff")
		title(tourFace, if leg.night then `{tv.name} at Midnight` else `{tv.name} {leg.name}`, 44, 20)
		if tourOpen then
			local done = won % tour.TOUR_RACES
			chip(tourFace, `Leg {leg.index + 1}{if leg.night then " · 🌙" else ""}  {string.rep("●", done)}{string.rep("○", tour.TOUR_RACES - done)}`, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -12) })
		else
			chip(tourFace, `🔒 {if list and list[1] then list[1].name else "Back Streets"}`, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -12) })
			tourFace.BackgroundTransparency = 0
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
		local gpFace = hubTile(gpAt, "GrandPrix", function()
			show("gp")
		end)
		scene(gpFace, { horizon = 0.35, groundTop = "#8bd46f", groundBottom = "#3f8c3a", road = false, move = "weave", cars = if car then { { model = car.model, color = car.color } } else {}, carsAt = 0.72, carsH = if phone then 0.5 else nil })
		hubTag(gpFace, "GRAND PRIX", "#ffd84a")
		title(gpFace, series.name, 40, 20)
		do
			local pips = Ui.new("Frame", { AnchorPoint = Vector2.new(if phone then 1 else 0, 1), Position = if phone then UDim2.new(1, -10, 1, -10) else UDim2.new(0, 10, 1, -10), Size = UDim2.fromOffset(23 * data.GP_ROUNDS, 22), BackgroundTransparency = 1, ZIndex = 4, Parent = gpFace }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			if phone then
				-- On a phone the name has the row to itself, the rounds sit at the right.
				local t = gpFace:FindFirstChildOfClass("TextLabel")
				local _ = t
			end
			for i = 1, data.GP_ROUNDS do
				local done = i - 1 < round
				local nxt = i - 1 == round
				local p = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(20, 20), BackgroundColor3 = if done then Color3.fromHex("#43a047") elseif nxt then Ui.WHITE else Color3.fromHex("#dfe7f2"), ZIndex = 4, Parent = pips }, { Ui.round(), Ui.stroke(1.5, Ui.LINE) })
				Ui.text({ Text = if done then "✔" else tostring(i), TextSize = 12, TextColor3 = if done then Ui.WHITE else Ui.INK, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = p })
			end
			if not data.gpOpen(gp, si, level) then
				gpFace.BackgroundTransparency = 0
			end
		end

		local cur = rivals.currentRival(level, s.rivals or {}, now())
		local function openRows()
			show("rivals")
		end
		-- The rival in town (Rivals.tsx RivalTile), the lane's full width.
		local rivalH = 132
		local rivalFace = hubTile({ pos = UDim2.fromOffset(0, y), size = UDim2.new(1, 0, 0, rivalH) }, "Rival", openRows)
		y += rivalH + GAP + 4
		do
			local color = if cur then cur.def.color else "#ff7043"
			Ui.gradient(color, color).Parent = rivalFace
			local g = rivalFace:FindFirstChildOfClass("UIGradient") :: UIGradient
			local base = Color3.fromHex(color)
			g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, base:Lerp(Ui.WHITE, 0.35)), ColorSequenceKeypoint.new(0.55, base), ColorSequenceKeypoint.new(1, base:Lerp(Ui.BLACK, 0.2)) })
			g.Rotation = 30
			gloss(rivalFace)
			local idle = cur == nil or cur.locked or (cur.away or 0) > 0
			-- A soft light spot behind the rival's face.
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 48, 0.5, 0), Size = UDim2.fromOffset(120, 120), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.82, ZIndex = 3, Parent = rivalFace }, { Ui.round() })
			local face = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 48, 0.5, 0), Size = UDim2.fromOffset(66, 66), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = rivalFace }, { Ui.round(), Ui.stroke(3, Ui.LINE), Ui.gradient("#ffffff", "#e3ecf7") })
			Ui.text({ Text = if cur == nil then "🏆" elseif cur.locked then "❔" else cur.def.icon, TextSize = 38, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = face })
			local mid = Ui.new("Frame", { Position = UDim2.fromOffset(94, 0), Size = UDim2.new(1, -94 - 120, 1, 0), BackgroundTransparency = 1, ZIndex = 4, Parent = rivalFace })
			-- The tag, then the name with the visits beside it.
			local tagText = if cur == nil then "RIVALS" elseif cur.locked then "RIVAL" elseif (cur.away or 0) > 0 then "RIVAL AWAY" else "RIVAL IN TOWN"
			local tw = math.ceil(Ui.textWidth(tagText, 12)) + 20
			local t = Ui.new("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.fromOffset(tw, 22), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = mid }, { Ui.round(), Ui.stroke(2, Ui.LINE), Ui.gradient("#ef5350", "#b71c1c") })
			Ui.text({ Text = tagText, TextSize = 12, Size = UDim2.fromScale(1, 1), Stroke = 1.5, ZIndex = 4, Parent = t })
			local name = if cur == nil then "Town champ!" elseif cur.locked then "???" else cur.def.name
			local nameW = math.ceil(Ui.textWidth(name, 24)) + 6
			Ui.text({ Text = name, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, 37), Size = UDim2.new(1, 0, 0, 28), Stroke = 2.5, Shadow = 2, ZIndex = 4, Parent = mid })
			if cur and not cur.locked then
				-- Visits so far, as pips beside the name (.rm-rival-visits).
				local pips = Ui.new("Frame", { Position = UDim2.fromOffset(nameW + 6, 45), Size = UDim2.fromOffset(rivals.RIVAL_VISITS * 15, 12), BackgroundTransparency = 1, ZIndex = 4, Parent = mid }, {
					Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				for i = 1, rivals.RIVAL_VISITS do
					Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(12, 12), BackgroundColor3 = if i <= cur.visit then Color3.fromHex("#ffd54f") else Ui.WHITE, BackgroundTransparency = if i <= cur.visit then 0 else 0.55, ZIndex = 4, Parent = pips }, { Ui.round(), Ui.stroke(1.5, Ui.LINE) })
				end
			end
			-- What they say, as a quote on a dark glass strip (not a white box that reads like a text field).
			local line = if cur == nil then "Every rival beaten." elseif cur.locked then `Rolls into town at level {rivals.RIVAL_LEVEL}.` elseif (cur.away or 0) > 0 then `Tuning up. Back in {math.max(0, math.ceil((cur.away - now()) / 60000))}m.` elseif cur.visit == 0 then cur.def.lines.intro else cur.def.lines.back[cur.visit]
			local quote = `“{line}”`
			local bub = Ui.new("Frame", { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(0, math.ceil(Ui.textWidth(quote, 14) * 1.04) + 22, 0, 26), BackgroundColor3 = Color3.fromHex("#0b1530"), BackgroundTransparency = 0.6, ZIndex = 4, Parent = mid }, { Ui.round() })
			-- Never wider than the space beside the race button.
			Ui.new("UISizeConstraint", { MaxSize = Vector2.new(560, 26), Parent = bub })
			Ui.text({ Text = quote, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.WHITE, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(11, 0), Size = UDim2.new(1, -22, 1, 0), ZIndex = 4, Parent = bub })
			-- The paint rivals' colours as round swatches, the ones won so far lit (.rm-paints).
			local strip = Ui.new("Frame", { Name = "Paints", Position = UDim2.fromOffset(2, 104), Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, ZIndex = 4, Parent = mid }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i, r in paintRivals.PAINT_RIVALS do
				local got = ((s.rivalRow or {})[r.id] or 0) > 0
				Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(if got then 12 else 10, if got then 12 else 10), BackgroundColor3 = Color3.fromHex(r.paint), BackgroundTransparency = if got then 0 else 0.45, ZIndex = 4, Parent = strip }, { Ui.round(), Ui.stroke(if got then 2 else 1, if got then Ui.WHITE else Ui.LINE, if got then 0 else 0.6) })
			end
			local at = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(102, 56) }
			if cur and cur.locked then
				goButton(rivalFace, at, `🔒 Lv{rivals.RIVAL_LEVEL}`, function()
					ctx.toast(`{cur.def.name} comes to town at level {rivals.RIVAL_LEVEL}`)
				end, "garage")
			elseif cur and (cur.away or 0) > 0 then
				goButton(rivalFace, at, `⏱ {math.max(0, math.ceil((cur.away - now()) / 60000))}m`, nil, "grey")
			elseif cur then
				-- The rival's car is close to your best one (Rivals.tsx rivalMatch).
				local best = 10
				for _, c in s.cars do
					best = math.max(best, raceCar.carPi(c))
				end
				local ladder = rivals.rivalPi(cur.def, cur.visit, best)
				local best, bestD = nil, math.huge
				for _, c in data.CARS do
					local d = math.abs(data.performance(c, ZERO) - ladder)
					if d < bestD then
						best, bestD = c, d
					end
				end
				local idx = table.find(rivals.RIVALS, cur.def) or 1
				local skill = if best and (idx - 1 >= 2 or cur.visit == rivals.RIVAL_VISITS - 1) then best.skill else nil
				local pi = fairRace.fairNow(ladder, rivals.rivalShift(cur.def, cur.visit), skill)
				local go = goButton(rivalFace, at, `🏁 {money(rivals.rivalPrize(pi))}\n⛽{data.RACE_FUEL}`, function()
					start("rival", nil)
				end)
				-- The rival's in town: the race button throbs to be tapped (.rm-go.rm-alert).
				local throb = Motion.scaleOf(go)
				table.insert(steps, function(t: number)
					throb.Scale = 1 + (1 - math.cos(t * math.pi * 2 / 1.6)) * 0.025
				end)
			else
				goButton(rivalFace, at, "🎨", openRows, "garage")
			end
			if idle then
				rivalFace.BackgroundTransparency = 0
			end
		end

		-- ── Events: the weekly event and the Time Trial, then the daily and weekly modes ──────────
		laneHead("📅 Events")
		local evFace = hubTile(at(2, 0, 1, y, tileH), "Event", function()
			show("event")
		end)
		eventScene(evFace)
		hubTag(evFace, "WEEKLY EVENT", ev.color or "#ff5fa2")
		title(evFace, ev.name, 46, 20)
		do
			local pipsText = `{string.rep("●", evWon)}{string.rep("○", events.EVENT_RACES - evWon)}`
			local c = chip(evFace, if evWon >= events.EVENT_RACES then "✔ Cleared" else pipsText .. "      ", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -12) })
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
		scene(trialFace, { horizon = 0.4, cars = if car then { { model = car.model, color = car.color } } else {}, carsAt = 0.72, carsH = 0.4 })
		hubTag(trialFace, "TIME TRIAL", "#5ce0d0")
		title(trialFace, tvn.name, 46, 20)
		local trialBest = PAGES.trial and PAGES.trial.last and PAGES.trial.last.week == week and PAGES.trial.last.board.me
		chip(trialFace, `{if trialBest then string.format("⏱️ %.3fs", trialBest.t) else "⏱️ --"} · ⏳ {trial.shortLeft(data.msToNextWeek())}`, { AnchorPoint = Vector2.new(if phone then 1 else 0, 1), Position = if phone then UDim2.new(1, -10, 1, -12) else UDim2.new(0, 10, 1, -12) })
		y += tileH + TG + 4

		-- The weekly boss (RacePages/Boss): a full-width night tile with the boss's car.
		if PAGES.boss then
			local boss = Bosses.forWeek(week)
			local bossCar = data.carDef(boss.car)
			local bossFace = hubTile(at(1, 0, 1, y, tileH), "Boss", function()
				show("boss")
			end)
			scene(bossFace, { night = true, horizon = 0.5, hills = "#3a1020", groundTop = "#3b2a33", groundBottom = "#1a1016", cars = { { model = bossCar.id, color = boss.color } }, carsAt = 0.8, carsH = 0.5 })
			local glow = Ui.new("Frame", { Name = "BossGlow", BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex(boss.color), BackgroundTransparency = 0.72, ZIndex = 2, Parent = bossFace })
			Ui.new("UIGradient", { Rotation = 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.8), NumberSequenceKeypoint.new(1, 1) }), Parent = glow })
			hubTag(bossFace, "👹 WEEKLY BOSS", "#e53935")
			title(bossFace, `{boss.icon} {boss.name}`, 46, 22)
			local slain = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("BossSlayer") == week
			chip(bossFace, if slain then `✔ Beaten · ⏳ {trial.shortLeft(data.msToNextWeek())}` else `{boss.title} · Best of {Bosses.BEST_OF} · ⏳ {trial.shortLeft(data.msToNextWeek())}`, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -12) })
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
		laneHead("🎮 Free play")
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
			for i, ch in list do
				if ch.open and not ch.cleared then
					sel = i
					break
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
		Ui.text({ Text = `Chapter {sel} · {v.name}`, Body = true, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -28, 0, 18), Parent = banner })
		Ui.text({ Text = ch.name, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 72), TextYAlignment = Enum.TextYAlignment.Top, Stroke = 3, Shadow = 3, Parent = banner })
		Ui.text({ Text = v.icon or "🏁", TextSize = 90, Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, 0, 0, 110), Parent = banner })
		Ui.text({ Text = `{if ch.cleared then "✔" else "🏁"} {money(ch.coins)}  💎{ch.bucks}  🏆{ch.trophies}`, Body = true, TextSize = 15, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -40), Size = UDim2.new(1, -28, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })
		Ui.text({ Text = `★★★ every race: 💎{ch.starBucks}`, Body = true, TextSize = 15, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -14), Size = UDim2.new(1, -28, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })

		local rows = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 76), Size = UDim2.new(0.62, -6, 1, -76), BackgroundTransparency = 1, Parent = page }, {
			Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		if not ch.open then
			Ui.text({ Text = `🔒 Get ★{ch.starsNeed} in the chapters before to open {ch.name}`, Body = true, TextSize = 18, TextWrapped = true, Size = UDim2.new(1, 0, 0, 80), TextColor3 = Ui.MUTED, Parent = rows })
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
		Ui.text({ Text = `{v.icon} {v.name}{if def.night then " · 🌙" else ""} · {distance.DIST[def.dist].label}`, Body = true, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 0, 18), Parent = banner })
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
