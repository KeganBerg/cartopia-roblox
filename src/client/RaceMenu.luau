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
local TweenService = game:GetService("TweenService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local raceCar = require(Game.raceCar) :: any
local Licence = require(ReplicatedStorage.Shared:WaitForChild("Licence")) :: any
local LicenceRun = require(script.Parent.LicenceRun) :: any
local RaceUnlocks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaceUnlocks")) :: any
local RaceUnlockUi = require(script.Parent.RaceUnlockUi) :: any
local TrophyPic = require(script.Parent.TrophyPic) :: any
local venues = require(Game.scene_venues) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Thumb = require(script.Parent.Thumb)
local CarStand = require(script.Parent.CarStand)
local RaceFilm = require(script.Parent.RaceFilm) :: any
local RaceFilms = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaceFilms")) :: any
local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any
local AuraTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraTextures")) :: any
local CallCardArt = require(script.Parent.CallCardArt)
local callCards = require(Game.callCards) :: any
local DragStrip = require(script.Parent.DragStrip)
local LapRun = require(script.Parent.LapRun) :: any
local Kit = require(script.Parent.Popups.Kit)
local LapRace = require(ReplicatedStorage.Shared.LapRace) :: any
-- The races run as lap races against AI drivers (server/Races LAP_MODES).
local LAP_MODES = { campaign = true, quick = true, next = true, rival = true, track = true }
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

local TITLES = { hub = "Race", quick = "Quick Race", campaign = "Campaign", chapter = "Campaign", rivals = "Paint Rivals", career = "Career", week = "This Week", free = "Free Play", tracks = "Tracks", cars = "My Cars", ready = "Ready?" }
-- Pages without the car bar along the foot.
local NO_BAR: { [string]: boolean } = { hub = true, campaign = true, ready = true, cars = true, tracks = true, career = true, week = true, free = true }
local DARK = Color3.fromHex("#14213d")
local lastTab = "hub"
-- The place pictures already shown on this device: drawn at once the next time, with no fade.
local placesIn: { [number]: boolean } = {}
local lastChapter: number? = nil
-- The paint rival picked on the Rivals page (nil: the easiest one not beaten yet).
local lastRow: string? = nil

local ZERO = { engine = 0, turbo = 0, tires = 0, weight = 0 }

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

local function money(n: number): string
	return if n >= 10000 then `🪙 {math.round(n / 1000)}k` else `🪙 {Ui.commas(n)}`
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
				Kit.backToMenu(ctx, "race", back)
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
							-- (The prize card says the same again: they've seen it, and used it.)
							local s = store.useGame.getState()
							if s.paintPrize ~= nil then
								s.closePaintPrize()
							end
							ctx.open("garage", { car = car.uid, paint = res.paint })
						end })
					end
				end
				local beaten = res.won or (rv.wins or 0) > 0
				table.insert(list, { text = if beaten then `↻ Rematch {`🪙 {Ui.commas(paintRivals.rowPrize(def, false))}`}` else "↻ Retry", kind = "garage", go = again("row", which) })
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
	Kit.starting = true
	local ok, res = Remote.race("start", { mode = mode, which = which })
	starting = false
	Kit.starting = false
	if not ok then
		return false
	end
	ctx.close()
	-- A lap race on the Hub Circuit or the Raceway (client/LapRun): the car is already on the grid.
	if res.lap then
		LapRun.run(ctx, res, car, function()
			if not LapRun.homeIfNew() then
				Kit.backToMenu(ctx, "race", back)
			end
		end, extrasFor(ctx, mode, which, res, back))
		return true
	end
	-- A loaner (the Daily Run) races instead of the player's own car.
	DragStrip.run(ctx, res, res.car or car, function()
		if not LapRun.homeIfNew() then
			Kit.backToMenu(ctx, "race", back)
		end
	end, extrasFor(ctx, mode, which, res, back))
	return true
end

-- A tile: a dark rounded card with a coloured top, its tag, title and lines.
-- still: a picture, not a button.
local function tile(parent: Instance, props: { [string]: any }, top: string, bottom: string, still: boolean?): (Frame, any)
	-- (The face stands 5 above its side: a tile that fills its column starts 5 lower, so its top is
	-- level with the cards beside it.)
	if props.Position == nil and props.LayoutOrder == nil then
		props.Position = UDim2.fromOffset(0, 5)
		props.Size -= UDim2.fromOffset(0, 5)
	end
	local shadow, face = Ui.shadowed(props, { radius = 18, stroke = 3, drop = 5, dark = 0.35, class = if still then "Frame" else "TextButton", color = Ui.WHITE })
	Ui.gradient(top, bottom).Parent = face
	shadow.Parent = parent
	return shadow, face
end

local function tag(parent: Instance, text: string, y: number?)
	local f = Ui.new("Frame", { Position = UDim2.fromOffset(14, y or 12), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.55, Parent = parent }, { Ui.corner(11), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }) })
	Ui.text({ Text = text, TextSize = 13, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Parent = f })
end

-- The green race button: RACE, the prize and the fuel it costs.
local function raceButton(parent: Instance, props: { [string]: any }, prize: number, onClick: () -> (), kind: string?)
	props.Parent = parent
	return Ui.buy(props, `RACE   {money(prize)}   ⛽ {data.RACE_FUEL}`, kind or "green", onClick, 16)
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
	-- Every race of your own car goes through the Ready card first (readyPage, below): info is what
	-- it shows ({ title, rival = { model, color, pi }?, prize?, lines }).
	local startReady: (string, any, any?) -> ()
	local function start(mode: string, which: any, info: any?)
		startReady(mode, which, info)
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
		local well = Ui.new("Frame", { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(0, 76, 1, -16), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.05, ClipsDescendants = true, Parent = face }, { Ui.corner(10), Ui.stroke(2, Ui.LINE) })
		local pic = Thumb.new("Cars", car.model, UDim2.fromScale(1, 1), Color3.fromHex(car.color))
		CarStand.put(pic, well, { aspect = 1.4 })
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

	-- ── The race menu's front page and its four doors (Kegan's rebuild, 2026-12-21) ──────────────
	-- One screen that never scrolls: your car big on the left, RACE NOW (your next race, one tap),
	-- and four doors: Career (the series you work through), Tracks (the real places to drive your
	-- own car), This Week (what resets each week or day) and Free Play (everything else, karts
	-- included). Every race of your own car starts at the Ready card: you against them, the prize,
	-- the fuel, SWAP CAR and GO.
	local function soon(name: string)
		return function()
			ctx.toast(`{name} is coming to Roblox soon`)
		end
	end
	-- Where a page's Back goes: back through the door it was opened from.
	local PARENT: { [string]: string } = {
		career = "hub", tracks = "hub", week = "hub", free = "hub", cars = "hub",
		campaign = "career", chapter = "campaign", tour = "career", road = "career", cup = "career", world = "career", rivals = "career",
		event = "week", boss = "week", trial = "week", daily = "week",
		quick = "free", live = "free", ghost = "free", gp = "free", tuner = "free", custom = "free", blast = "free",
		coast = "tracks",
	}

	-- A page's size in the HUD's own units (the HUD is scaled down on small screens); before it's
	-- laid out, from the HUD's size as the sheet takes it (at most 860 x 900).
	local function measure(page: Frame): (number, number)
		local k = 1
		local p: Instance? = page
		while p do
			local sc = p:FindFirstChildOfClass("UIScale")
			if sc and sc.Scale > 0 then
				k *= sc.Scale
			end
			p = p.Parent
		end
		local w, h = page.AbsoluteSize.X / k, page.AbsoluteSize.Y / k
		if w < 50 or h < 50 then
			local root = page:FindFirstAncestor("Root")
			local rw = if root and root:IsA("GuiObject") then root.Size.X.Offset else 1280
			local rh = if root and root:IsA("GuiObject") then root.Size.Y.Offset else 800
			local _, top = Ui.topbarInset()
			-- (In the HUD's units, as Ui.panel takes it.)
			top = if top > 0 then top / k + 4 else 0
			w = math.min(860, rw - 200) - 28
			h = math.min(900, rh - 40 - top) - 61 - 6 - 14
			-- (Less the car bar along the foot, or whatever is over the page.)
			local holder = page.Parent
			h += if holder and holder:IsA("GuiObject") then math.min(0, holder.Size.Y.Offset) else 0
			h -= math.max(0, page.Position.Y.Offset)
		end
		return w, h
	end
	-- (A page's own size in the menu's units, for client/RacePages.)
	api.measure = measure

	-- The cards' kit, drawn into `canvas`: hubTile, burst, hubTag, chips, title, goButton, and
	-- `steps` (the cars' idle, run by one loop while the page shows).
	local CORNER, FRAME, EDGE = 12, 6, 2.5
	local INSET = FRAME + EDGE
	local PAD = 12
	local CHIP_H = 26
	local TITLE_BOTTOM = PAD + CHIP_H + 6
	local DARK_PILL = Color3.fromHex("#0b0e1a")
	-- One colour burst for each mode.
	local BURST: { [string]: { string } } = {
		campaign = { "#ff7a3d", "#e5342b" },
		quick = { "#ff7a3d", "#e5342b" },
		tour = { "#a56bff", "#6a2fd6" },
		career = { "#b06cff", "#5b2bd6" },
		gp = { "#ffc93d", "#f08a12" },
		event = { "#35d0ff", "#1380e0" },
		week = { "#35d0ff", "#1e5fe0" },
		trial = { "#3fe0a8", "#0f9e7b" },
		free = { "#3fe0b5", "#0f9a78" },
		boss = { "#7b4dff", "#2a1466" },
		raceway = { "#ff6a8a", "#c2183f" },
		tracks = { "#ff6fa8", "#d81b60" },
		road = { "#36d6e6", "#0f86a8" },
		cups = { "#ffc93d", "#e08a00" },
		world = { "#4fa8ff", "#1f4fc8" },
		rivals = { "#ff8a65", "#c2185b" },
		daily = { "#8ee05c", "#2f9e35" },
		live = { "#5ee06a", "#1f9a3a" },
		ghosts = { "#b58cff", "#5a2fc0" },
		blast = { "#ff7b6b", "#c62828" },
		custom = { "#3fd1c0", "#11806f" },
		tuner = { "#ffb74d", "#e65100" },
		hubcircuit = { "#ff9a5c", "#d8452a" },
		dragway = { "#ffd54f", "#f57f17" },
		coast = { "#3aa0ff", "#ff5a2a" },
		streetrace = { "#4fc3ff", "#1565c0" },
		stuntpark = { "#ff7ad9", "#9c27b0" },
		-- Player tracks (RacePages/Track): blueprint blue.
		ptracks = { "#5cc8ff", "#1f5fd6" },
		track = { "#5cc8ff", "#1f5fd6" },
		locked = { "#9aa6c4", "#5d6890" },
		mine = { "#3a6ad0", "#14275e" },
	}
	-- The place picture for a race venue (tools/auratex/art): the six places the weekly event, the
	-- time trial and the Daily Run go round. Any other venue keeps the plain colour.
	local function venuePlace(id: string?): string?
		local key = `venue_{id or "main"}`
		return if AuraTextures[`place_{key}`] then key else nil
	end
	local function makeKit(canvas: GuiObject)
		local K: any = { steps = {} :: { (number, number) -> () } }
		-- A card: one rounded white frame with a thin navy edge and a soft shadow under it, the
		-- picture inside. Roblox clips a frame's children along its square box, never along its
		-- rounded corners, so the white frame is a stroke drawn over the picture's edge: thicker
		-- (FRAME) than a square corner pokes past the rounding (0.41 x CORNER), it hides it.
		-- The whole card (frame and all) is the button, so it grows and presses as one piece.
		function K.tile(where: any, name: string, onClick: (() -> ())?, parent: Instance?): (any, TextButton)
			local outer = CORNER + INSET
			local card = Ui.new("TextButton", { Name = name, Text = "", AutoButtonColor = false, Position = where.pos, Size = where.size, BackgroundTransparency = 1, BorderSizePixel = 0, Parent = parent or canvas })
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
		-- The mode's badge, top left: a dark pill with the mode's name in its own colour.
		function K.tag(face: GuiObject, text: string, color: string, size: number?)
			local s = size or 14
			local w = math.ceil(Ui.textWidth(text, s)) + 24
			local f = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(PAD - 2, PAD - 2), Size = UDim2.fromOffset(w, s + 13), BorderSizePixel = 0, BackgroundColor3 = DARK_PILL, BackgroundTransparency = 0.4, ZIndex = 20, Parent = face }, { Ui.round() })
			f:SetAttribute("Flat", true)
			Ui.text({ Text = text, TextSize = s, TextColor3 = Color3.fromHex(color):Lerp(Ui.WHITE, 0.45), Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = f })
			return w
		end
		-- A red (or gold) badge in a card's top right corner: LIVE, NEW, a count.
		function K.badge(face: GuiObject, text: string, gold: boolean?)
			local w = math.max(30, math.ceil(Ui.textWidth(text, 14)) + 20)
			local f = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(PAD - 2), 0, PAD - 2), Size = UDim2.fromOffset(w, 26), BackgroundColor3 = Ui.WHITE, ZIndex = 21, Parent = face }, { Ui.round(), Ui.stroke(2.5, Ui.WHITE), Ui.gradient(if gold then "#ffe27a" else "#ff6b6b", if gold then "#ffb300" else "#e0262b") })
			f:SetAttribute("Flat", true)
			Ui.text({ Text = text, TextSize = 14, TextColor3 = if gold then Ui.INK else Ui.WHITE, Stroke = if gold then nil else 1.5, Size = UDim2.fromScale(1, 1), ZIndex = 21, Parent = f })
			return f
		end
		-- Dark chips of small text along a card's foot. They go left to right and one that would run
		-- past `room` is left out, never squeezed or overlapped. locked: the first chip is yellow.
		function K.chips(face: GuiObject, texts: { string }, room: number, locked: boolean?, bottom: number?): { Frame }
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
		-- A card's name, bottom left above its chips (bottom: from the foot), white with a thick
		-- outline. A long name takes two lines, then steps its size down to fit `room`.
		function K.title(face: GuiObject, text: string, size: number?, room: number?, bottom: number?)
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
			local label = Ui.text({ Text = table.concat(lines, "\n"), TextSize = s, LineHeight = 0.9, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD, 1, -(bottom or TITLE_BOTTOM)), Size = UDim2.new(1, -2 * PAD, 0, h), Stroke = 3, Shadow = 3, ZIndex = 20, Parent = face })
			-- (Also how wide the words are and how tall the block is, so a car can be placed clear of them.)
			return label, math.ceil(math.min(widest(), fit)), h
		end
		-- The free room for a card's car beside its words: right of the widest of them (left: how
		-- wide), from top to bottom (both measured from the picture's top), to the right edge.
		function K.beside(fw: number, left: number, top: number, bottom: number): { number }
			return { PAD + left + 10, top, fw - PAD, bottom }
		end
		-- A card's floor, from `top` (px down the picture) to its foot: the ground runs back to a
		-- soft horizon in the card's own colour, so a car on it stands on something.
		function K.floor(face: GuiObject, top: number, h: number, color: Color3)
			local y = math.clamp(top, 0, h * 0.8)
			local floor = Ui.new("Frame", { Name = "Floor", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 1, -y), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, ZIndex = 2, Parent = face })
			floor:SetAttribute("Flat", true)
			Ui.new("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, color:Lerp(Ui.BLACK, 0.45)), ColorSequenceKeypoint.new(0.4, color:Lerp(Ui.BLACK, 0.12)), ColorSequenceKeypoint.new(1, color:Lerp(Ui.BLACK, 0.5)) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.16, 0.25), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(1, 0) }),
				Parent = floor,
			})
		end
		-- A soft dark shade `h` tall up from a picture's foot (or down from its top), deepest at the
		-- edge (deep: how clear it is there).
		function K.shade(art: GuiObject, h: number, deep: number, top: boolean?): Frame
			local shade = Ui.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, if top then 0 else 1), Position = UDim2.fromScale(0, if top then 0 else 1), Size = UDim2.new(1, 0, 0, h), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#07112b"), ZIndex = 3, Parent = art })
			shade:SetAttribute("Flat", true)
			local keys = {}
			for i = 0, 6 do
				local u = i / 6
				local k = if top then 1 - u else u
				table.insert(keys, NumberSequenceKeypoint.new(u, 1 - (1 - deep) * k * k * (3 - 2 * k)))
			end
			Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(keys), Parent = shade })
			return shade
		end
		-- The picture. o.c: the mode's two colours; o.w, o.h: the picture's size.
		-- o.place: a picture of the real place (tools/auratex/art, "place_<name>"), melting into the
		-- mode's colour where the words are: on the left, or with o.down along the foot.
		-- o.car = { model, color }: a car whose race this is, standing on the card's floor
		-- (client/CarStand); o.left: it faces left. Kegan, 2026-12-26: "I hate the floating car
		-- assets ... they look so out of place", so a car is only on a card about that car, and it
		-- always stands on the ground.
		-- o.area = { x0, y0, x1, y1 }: the free room on the card (clear of its words, badges and
		-- buttons); the car is made as big as fits in it and sits exactly in its middle both ways
		-- (Kegan, 2026-12-22: cars perfectly centred in their cards, nothing overlapping).
		function K.burst(face: GuiObject, o: { [string]: any })
			local c1, c2 = Color3.fromHex(o.c[1]), Color3.fromHex(o.c[2])
			face.BackgroundColor3 = Ui.WHITE
			Ui.new("UIGradient", { Rotation = 50, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(1, c2) }), Parent = face })
			local art = Ui.new("Frame", { Name = "Scene", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = face })
			local carW, carH, cx, cy = 0, 0, o.w * 0.7, o.h * 0.45
			if o.car then
				local area = o.area or { PAD, PAD, o.w - PAD, o.h - PAD }
				local aw, ah = math.max(10, area[3] - area[1]), math.max(10, area[4] - area[2])
				-- (The painted slot reaches a little past the car: kept inside the card too.)
				carW = math.min(aw * 0.86, ah * 0.96 * 1.5)
				carH = carW / 1.5
				cx, cy = (area[1] + area[3]) / 2, (area[2] + area[4]) / 2
			end
			local place = if o.place then AuraTextures[`place_{o.place}`] else nil
			-- (Not uploaded yet: the sunburst instead, never an empty card. Previews draw it by its Key.)
			if place and place.id == 0 and Pictures.onClient then
				place = nil
			end
			-- The sunburst: behind a car, and on a place's card until its picture is in, so a card is
			-- never a bare block of colour (Kegan's phone, 2026-12-28: four blank cards).
			local burst: Frame? = nil
			if not place or Pictures.onClient then
				local back = Ui.new("Frame", { Name = "Burst", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = art })
				burst = back
				-- A soft picture (tools/auratex "rays") that fades out toward its rim, so it never ends
				-- in a hard edge. It isn't turned: Roblox doesn't clip a rotated picture to the card.
				local reach = math.max(cx, o.w - cx, o.h) * 2.3
				local rays = Ui.new("ImageLabel", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(reach, reach), BackgroundTransparency = 1, ImageColor3 = Ui.WHITE, ImageTransparency = 0.7, ScaleType = Enum.ScaleType.Stretch, ZIndex = 1, Parent = back })
				rays:SetAttribute("Key", "auratex:rays")
				if AuraTextures.rays and AuraTextures.rays.id ~= 0 then
					Pictures.set(rays, "Image", AuraTextures.rays.id)
				else
					rays.Visible = false
				end
				-- A gloss across the top.
				local gloss = Ui.new("Frame", { Name = "Gloss", Size = UDim2.fromScale(1, 0.5), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, ZIndex = 2, Parent = back })
				Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(1, 1) }), Parent = gloss })
			end
			if place then
				local pic = Ui.new("ImageLabel", { Name = "Place", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 2, Parent = art })
				pic:SetAttribute("Key", `auratex:place_{o.place}`)
				if place.id ~= 0 then
					Pictures.set(pic, "Image", place.id)
					-- Its first time on this device it fades in over the sunburst as it arrives, never
					-- pops. (0.99, not 1: Roblox never loads a picture that can't be seen. And not
					-- while it's still the decal's own id: that says it's loaded and draws nothing.)
					local function ready(): boolean
						return pic.IsLoaded and not Pictures.missing(place.id)
					end
					local function done()
						if burst then
							burst.Visible = false
						end
					end
					if Pictures.onClient then
						if placesIn[place.id] or ready() then
							placesIn[place.id] = true
							done()
						else
							pic.ImageTransparency = 0.99
							local conn: RBXScriptConnection
							local shown = false
							local function check()
								if not shown and ready() then
									shown = true
									placesIn[place.id] = true
									conn:Disconnect()
									local tw = TweenService:Create(pic, TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { ImageTransparency = 0 })
									tw.Completed:Once(done)
									tw:Play()
								end
							end
							conn = pic:GetPropertyChangedSignal("IsLoaded"):Connect(check)
							-- (The swap to the picture's own id can leave IsLoaded as it was.)
							pic:GetPropertyChangedSignal("Image"):Connect(function()
								task.delay(0.5, check)
							end)
							-- (Nor does IsLoaded always say when it changes: looked at again. Still not in after
							-- three seconds, it's let show itself the moment it is; it had stayed hidden behind
							-- the sunburst for good, Studio 2026-12-29.)
							task.spawn(function()
								for i = 1, 60 do
									task.wait(0.25)
									if shown or not pic.Parent then
										return
									end
									check()
									if i == 12 and not shown then
										pic.ImageTransparency = 0
									end
								end
							end)
						end
					end
				end
				Ui.new("UIGradient", {
					Rotation = if o.down then 90 else 0,
					Transparency = if o.down
						then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.42, 0.05), NumberSequenceKeypoint.new(0.8, 0.9), NumberSequenceKeypoint.new(1, 1) })
						else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.85), NumberSequenceKeypoint.new(0.62, 0.05), NumberSequenceKeypoint.new(1, 0) }),
					Parent = pic,
				})
			end
			if o.car then
				K.floor(art, cy - carH * 0.36, o.h, c2)
			end
			-- o.film = { id, center, venue?, mine?, rival? }: the card's moving picture
			-- (client/RaceFilm), over all of the above once it's ready, with a soft shade behind the
			-- words at its foot and its top.
			if o.film then
				local film = table.clone(o.film)
				film.w, film.h = o.w, o.h
				RaceFilm.put(art, film.id, film)
				K.shade(art, o.h * 0.58, 0.28)
				K.shade(art, math.min(70, o.h * 0.4), 0.62, true)
				return
			end
			-- A deeper shade along the foot, where the words sit.
			local shade = Ui.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.55), BorderSizePixel = 0, BackgroundColor3 = c2:Lerp(Ui.BLACK, 0.55), ZIndex = 3, Parent = art })
			Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.55) }), Parent = shade })
			if o.car then
				local pic = Thumb.new("Cars", o.car.model, UDim2.fromOffset(carW, carH), Color3.fromHex(o.car.color))
				pic.Ambient = Color3.fromRGB(186, 190, 200)
				pic.LightColor = Color3.fromRGB(255, 250, 238)
				pic.LightDirection = Vector3.new(-1, -1.6, -0.7)
				-- (o.shadow: a car still to win, drawn as its dark shape.)
				if o.shadow then
					pic.ImageColor3 = Color3.fromHex("#0d1326")
					pic.ImageTransparency = 0.15
				end
				pic.AnchorPoint = Vector2.new(0.5, 0.5)
				pic.Position = UDim2.fromOffset(cx, cy)
				pic.ZIndex = 5
				-- (Its painted slot stays on the card, and clear of a button beside it.)
				local area = o.area or { PAD, PAD, o.w - PAD, o.h - PAD }
				CarStand.put(pic, art, { aspect = 1.5, left = o.left, slot = true, within = { cx - 4, (if o.area and area[3] < o.w - PAD then area[3] + 4 else o.w - 4) - cx, area[4] + 4 - cy } })
			end
		end
		function K.button(parent: Instance, props: { [string]: any }, text: string, onClick: (() -> ())?, kind: string?, textSize: number?)
			props.Parent = parent
			props.ZIndex = 5
			local shadow = Ui.buy(props, text, kind or "green", onClick, textSize or 16)
			for _, d in shadow:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 5
				end
			end
			return shadow
		end
		-- The cars idle while the page shows.
		function K.run(page: Instance)
			-- (Nothing moving on the page: nothing to run every frame.)
			if #K.steps == 0 then
				return
			end
			Motion.loop(page, function(t: number, dt: number)
				for _, step in K.steps do
					step(t, dt)
				end
			end)
		end
		return K
	end
	-- A page's banner card, as the front pages' cards: the real place, a tag, a name and rows of chips
	-- along the foot (o.rows, top row first), with o.note's line of words between the name and them.
	-- o = { venue, colors = { a, b }, tag, title?, rows?, note? }. Returns its face.
	function api.banner(parent: Instance, name: string, w: number, h: number, o: { [string]: any }): GuiObject
		local K = makeKit(parent :: GuiObject)
		local face = K.tile({ pos = UDim2.new(), size = UDim2.fromOffset(w, h) }, name, nil, parent)
		local fw, fh = w - 2 * INSET, h - 2 * INSET
		K.burst(face, { c = o.colors, w = fw, h = fh, place = o.place or venuePlace(o.venue), down = true })
		if o.tag then
			K.tag(face, o.tag, o.colors[1])
		end
		local up = PAD
		local rows = o.rows or {}
		for i = #rows, 1, -1 do
			K.chips(face, rows[i], fw - 2 * PAD, false, up)
			up += CHIP_H + 6
		end
		if o.note then
			local lines = math.max(1, math.ceil(Ui.textWidth(o.note, 14) * 1.08 / (fw - 2 * PAD)))
			Ui.text({ Name = "Note", Text = o.note, Body = true, Weight = "heavy", TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD, 1, -up - 2), Size = UDim2.new(1, -2 * PAD, 0, lines * 18), Stroke = 1.5, ZIndex = 20, Parent = face })
			up += lines * 18 + 6
		end
		if o.title then
			K.title(face, o.title, 28, fw - 2 * PAD, up)
		end
		return face
	end
	-- (The cards' kit and colours, for client/RacePages drawn in the same look: the Daily Run.)
	api.kit = makeKit
	api.BURST = BURST
	-- A scrolling page for the doors' lists. Its scrollbar runs in the sheet's own margin (GUTTER),
	-- so the cards are as far from the right edge as from the left.
	local GUTTER = 11
	local function scroller(page: Frame): (ScrollingFrame, Frame)
		local scroll = Ui.new("ScrollingFrame", { Name = "List", Size = UDim2.new(1, GUTTER, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = Color3.fromHex("#9fb0cc"), ScrollBarImageTransparency = 0.2, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), ElasticBehavior = Enum.ElasticBehavior.Never, Parent = page })
		local canvas = Ui.new("Frame", { Name = "Canvas", Size = UDim2.new(1, -GUTTER, 1, 0), BackgroundTransparency = 1, Parent = scroll })
		return scroll, canvas
	end
	local function fit(scroll: ScrollingFrame, canvas: Frame, y: number)
		canvas.Size = UDim2.new(1, -GUTTER, 0, y)
		scroll.CanvasSize = UDim2.fromOffset(0, y)
	end

	-- ── What's what: the campaign's next race, the tour, the week ───────────────────────────────
	local function facts(): any
		local s = store.useGame.getState()
		local list = campaign
		local f: any = { s = s, level = store.gateLevel(s), car = myCar(), list = list, ci = 1, total = 0, got = 0 }
		if list then
			for i, ch in list do
				for _, r in ch.races do
					f.total += 3
					f.got += r.stars
				end
				if ch.open then
					f.ci = i
				end
			end
			for i, ch in list do
				if ch.open and not ch.cleared then
					f.ci = i
					break
				end
			end
			for i, r in list[f.ci].races do
				if r.open and r.stars == 0 then
					f.nextRace = i
					break
				end
			end
		end
		f.won = s.tour or 0
		f.leg = tour.tourLeg(tour.tourLegOf(f.won))
		f.tv = venues.venue(f.leg.venue)
		f.tourOpen = list ~= nil and list[1] ~= nil and list[1].cleared == true
		f.mine = if f.car then { model = f.car.model, color = f.car.color } else nil
		f.rv = if list and f.nextRace then list[f.ci].races[f.nextRace].rival else nil
		f.ev = events.eventFor()
		local evp = events.eventProgress(s.event)
		f.evWon = if evp then evp.won or 0 else 0
		-- The PI the event's rivals sit around: the one entered with, else the best car's (Race.tsx evBase).
		local evBest = Licence.bestCar(data, raceCar, s.cars or {}, s.level)
		f.evBase = if evp and evp.pi then evp.pi elseif evBest then raceCar.carPi(evBest) else 0
		f.week = trial.trialWeek()
		local Daily = PAGES.daily
		f.dailyDue = Daily ~= nil and Daily.due ~= nil and Daily.due(s) == true
		return f
	end
	-- The next race (hubModes.nextRace): the next campaign race, else this week's event, else the
	-- next Pro Tour leg, else a quick race. { mode, vs, title, chips, prize, car or place, open, info }
	local function nextUp(f: any): any
		local list = f.list
		local pick = if list == nil then "loading" else hubModes.nextRace(if f.nextRace then f.nextRace - 1 else -1, f.evWon < events.EVENT_RACES, f.tourOpen)
		if pick == "campaign" and list and f.nextRace and f.rv then
			local ch = list[f.ci]
			local rv = f.rv
			local which = { chapter = f.ci - 1, race = f.nextRace - 1 }
			local info = { title = rv.name, rival = { model = rv.model, color = rv.color, pi = rv.pi }, prize = rv.prize, lines = { ch.name, `Race {f.nextRace} of {#ch.races}` } }
			return { mode = "campaign", vs = true, title = `{rv.name}{if rv.boss then " 👑" else ""}`, chips = info.lines, prize = rv.prize, venue = ch.venue, place = venuePlace(RaceFilm.venueOf(ch.venue)), rival = { model = rv.model, color = rv.color }, open = "campaign", which = which, info = info, tut = true }
		elseif pick == "event" then
			local lines = { "Weekly Event", `Race {f.evWon + 1} of {events.EVENT_RACES}` }
			return { mode = "event", title = f.ev.name, chips = { lines[1], lines[2], `⏳ {trial.shortLeft(data.msToNextWeek())}` }, prize = events.eventPrize(f.evBase, f.evWon), venue = f.ev.venue, place = venuePlace(f.ev.venue), open = "event", info = { title = f.ev.name, prize = events.eventPrize(f.evBase, f.evWon), lines = lines } }
		elseif pick == "tour" then
			local name = tour.tourRivalName(f.won)
			local where = if f.leg.night then `{f.tv.name} at Midnight` else `{f.tv.name} {f.leg.name}`
			return { mode = "tour", vs = true, title = name, chips = { "Pro Tour", where }, prize = fairRace.tourPayNow(f.won), venue = f.leg.venue, place = venuePlace(f.leg.venue), open = "tour", info = { title = name, prize = fairRace.tourPayNow(f.won), lines = { "Pro Tour", where } } }
		end
		return { mode = "quick", title = if pick == "loading" then "Loading..." else "Pick a rival", chips = if pick == "loading" then nil else { "Quick Race" }, place = "quick", open = "quick", loading = pick == "loading" }
	end

	-- ── Your car: the panel on the left of the front page ────────────────────────────────────────
	-- Only the cars their level may race (shared/Licence), quickest first.
	local function racers(): { any }
		local s = store.useGame.getState()
		local out = {}
		for _, c in s.cars do
			if Licence.ok(data, c.model, s.level) then
				table.insert(out, c)
			end
		end
		table.sort(out, function(a, b)
			return raceCar.carPi(a) > raceCar.carPi(b)
		end)
		return out
	end
	-- Races with the car `step` along the list (1 next, -1 back), round again at the ends; then
	-- deals fresh quick rivals for it (they're matched to the car). Calls done() once picked.
	local swapping = false
	local function swapCar(step: number, done: (() -> ())?)
		local list = racers()
		local car = myCar()
		if #list < 2 or not car or swapping then
			return
		end
		local at = 1
		for i, c in list do
			if c.uid == car.uid then
				at = i
			end
		end
		local pick = list[(at - 1 + step) % #list + 1]
		swapping = true
		local ok = Remote.act("setRaceCar", pick.uid)
		swapping = false
		if ok then
			task.spawn(function()
				local got, rivals = Remote.race("rivals", nil, true)
				quick = if got then rivals else nil
			end)
			if done then
				done()
			end
		end
	end
	local function picker(uid: string)
		if Remote.act("setRaceCar", uid) then
			task.spawn(function()
				local got, rivals = Remote.race("rivals", nil, true)
				quick = if got then rivals else nil
			end)
			show("hub")
		end
	end
	local function carPanel(K: any, x: number, y: number, w: number, h: number, small: boolean)
		local face, card = K.tile({ pos = UDim2.fromOffset(x, y), size = UDim2.fromOffset(w, h) }, "YourCar", nil)
		local _ = card
		face.BackgroundColor3 = Ui.WHITE
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex(BURST.mine[1])), ColorSequenceKeypoint.new(1, Color3.fromHex(BURST.mine[2])) }), Parent = face })
		local fw, fh = w - 2 * INSET, h - 2 * INSET
		K.tag(face, "YOUR CAR", "#ffd54f")
		local car = myCar()
		if not car then
			Ui.text({ Text = "Buy a car in the Showroom to race", Body = true, Weight = "heavy", TextSize = 16, TextWrapped = true, Position = UDim2.fromOffset(PAD, 50), Size = UDim2.new(1, -2 * PAD, 0, 80), ZIndex = 20, Parent = face })
			return
		end
		local def = data.carDef(car.model)
		local BTN = if small then 44 else 50
		-- From the foot up: the buttons, its numbers (laptop and bigger), its PI and skill, its name;
		-- and its film, in its garage bay, over all the rest.
		local statsH = if small then 0 else 52
		local nameH = if small then 24 else 32
		local foot = PAD + BTN + 12 + (if small then 0 else statsH + 10) + 24 + 6 + nameH
		local filmH = fh - foot + (if small then 14 else 34)
		local art = Ui.new("Frame", { Name = "Scene", Size = UDim2.fromOffset(fw, filmH), BackgroundTransparency = 1, ZIndex = 1, Parent = face })
		-- (Until the film's in, the car on a painted floor.)
		local pw = math.min(fw - 2 * PAD, (filmH - 60) * 1.5)
		local before = Ui.new("Frame", { Name = "Before", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = art })
		K.floor(before, filmH / 2 - pw / 1.5 * 0.2, filmH, Color3.fromHex(BURST.mine[1]))
		local pic = Thumb.new("Cars", car.model, UDim2.fromOffset(pw, pw / 1.5), Color3.fromHex(car.color))
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromOffset(fw / 2, filmH / 2 + 8)
		pic.ZIndex = 6
		CarStand.put(pic, before, { aspect = 1.5, fill = 0.94, slot = true, within = { fw / 2 - 4, fw / 2 - 4 } })
		RaceFilm.put(art, "garage", { w = fw, h = filmH, center = { 0.5, 0.54 }, mine = car, under = { before } })
		-- (Melting into the panel below it.)
		local melt = K.shade(art, filmH * 0.42, 0)
		melt.BackgroundColor3 = Color3.fromHex(BURST.mine[1]):Lerp(Color3.fromHex(BURST.mine[2]), filmH / fh)
		K.shade(art, math.min(70, filmH * 0.4), 0.62, true)
		local yy = fh - foot
		local medal = Mastery.medal(car.model)
		local name = if medal ~= "" then `{def.name} {medal}` else def.name
		local ns = if small then 20 else 28
		while ns > 14 and Ui.textWidth(name, ns) > fw - 2 * PAD do
			ns -= 1
		end
		Ui.text({ Name = "CarName", Text = name, TextSize = ns, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(PAD, yy), Size = UDim2.new(1, -2 * PAD, 0, nameH), Stroke = 3, Shadow = 2, ZIndex = 20, Parent = face })
		yy += nameH + 6
		-- Its PI (yellow) and its skill.
		local row = Ui.new("Frame", { Name = "Chips", Position = UDim2.fromOffset(0, yy), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, ZIndex = 20, Parent = face }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local piText = `PI {raceCar.carPi(car)}`
		local pc = Ui.new("Frame", { LayoutOrder = 1, Size = UDim2.fromOffset(math.ceil(Ui.textWidth(piText, 14)) + 20, 24), BackgroundColor3 = Color3.fromHex("#ffd54f"), ZIndex = 20, Parent = row }, { Ui.round() })
		Ui.text({ Text = piText, TextSize = 14, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = pc })
		local sk = def.skill and data.SKILLS[def.skill]
		if sk and not small then
			local t = `{sk.icon} {sk.name}`
			local c = Ui.new("Frame", { LayoutOrder = 2, Size = UDim2.fromOffset(math.ceil(Ui.textWidth(t, 13)) + 22, 24), BackgroundColor3 = DARK_PILL, BackgroundTransparency = 0.45, ZIndex = 20, Parent = row }, { Ui.round() })
			Ui.text({ Text = t, Body = true, Weight = "heavy", TextSize = 13, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = c })
		end
		yy += 24 + 10
		-- Its numbers as they are with its upgrades and parts on: they were four upgrade bars, all
		-- empty on a new car.
		if not small then
			local st = data.carStats(def, car.upgrades or ZERO, car.mods)
			local gap = 8
			local tw = (fw - 2 * PAD - 2 * gap) / 3
			for i, q in { { "Power", st.power }, { "Grip", st.grip }, { "Weight", st.weight } } do
				local tile = Ui.new("Frame", { Name = `Stat{q[1]}`, Position = UDim2.fromOffset(PAD + (i - 1) * (tw + gap), yy), Size = UDim2.fromOffset(tw, statsH), BorderSizePixel = 0, BackgroundColor3 = DARK_PILL, BackgroundTransparency = 0.45, ZIndex = 20, Parent = face }, { Ui.corner(12) })
				tile:SetAttribute("Flat", true)
				Ui.text({ Text = `{math.round(q[2])}`, TextSize = 24, Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 24), ZIndex = 20, Parent = tile })
				Ui.text({ Text = q[1], Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Color3.fromHex("#cfe0ff"), Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 16), ZIndex = 20, Parent = tile })
			end
		end
		-- ◀ MY CARS ▶ along the foot: the arrows step through your cars, MY CARS shows them all.
		local many = #racers() > 1
		local aw = if small then 42 else 50
		local function refresh()
			show("hub")
		end
		if many then
			K.button(face, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD - 4, 1, -PAD), Size = UDim2.fromOffset(aw, BTN) }, "◀", function()
				swapCar(-1, refresh)
			end, "garage", 20)
			K.button(face, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -(PAD - 4), 1, -PAD), Size = UDim2.fromOffset(aw, BTN) }, "▶", function()
				swapCar(1, refresh)
			end, "garage", 20)
		end
		local mid = if many then aw + 8 else 0
		K.button(face, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -PAD), Size = UDim2.new(1, -2 * (PAD - 4) - 2 * mid, 0, BTN) }, "MY CARS", function()
			show("cars")
		end, "edit", if small then 16 else 17)
	end

	-- ── The front page ───────────────────────────────────────────────────────────────────────────
	local function hub(page: Frame)
		local W, H = measure(page)
		local f = facts()
		local K = makeKit(page)
		local small = H < 520
		local G = if small then 10 else 14
		-- Your car on the left, the rest on the right.
		local lw = math.clamp(math.floor(W * 0.28), 200, 270)
		-- (The cards start this far down and end at the page's foot, so the room round them is the same
		-- on every side of the sheet: they sat 8 from the header and 22 from the bottom.)
		local TOP = 6
		carPanel(K, 0, TOP, lw, H - TOP, small)
		local rx = lw + G
		local rw = W - rx
		-- ── RACE NOW: the next race, its prize and fuel, one big button ──
		local heroH = if small then math.floor(H * 0.48) else math.floor(H * 0.42)
		local hero = nextUp(f)
		local lead, leadCard = K.tile({ pos = UDim2.fromOffset(rx, TOP), size = UDim2.fromOffset(rw, heroH) }, "Lead", nil)
		local lw2, lh = rw - 2 * INSET, heroH - 2 * INSET
		local BTN_H = if small then 50 else 62
		local bw = if small then 120 else 160
		K.tag(lead, "RACE NOW", BURST[hero.mode][1], if small then 14 else 16)
		local foot = PAD
		if hero.chips then
			K.chips(lead, hero.chips, lw2 - bw - 3 * PAD, false, foot)
		end
		local titleBottom = foot + (if hero.chips then CHIP_H + 6 else 0)
		local big = if small then 28 else 36
		local room = lw2 - bw - 3 * PAD
		local vsW = if hero.vs then math.ceil(Ui.textWidth("VS", big * 0.55)) + 8 else 0
		while big > 18 and Ui.textWidth(hero.title, big) > room - vsW do
			big -= 1
		end
		if hero.vs then
			Ui.text({ Text = "VS", TextSize = math.round(big * 0.55), TextColor3 = Color3.fromHex("#ffd84a"), TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD + 2, 1, -(titleBottom + big * 0.3)), Size = UDim2.fromOffset(vsW, math.round(big * 0.55) + 6), Stroke = 2.5, Shadow = 2, ZIndex = 20, Parent = lead })
		end
		Ui.text({ Name = "Who", Text = hero.title, TextSize = big, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD + 2 + vsW, 1, -titleBottom), Size = UDim2.fromOffset(room - vsW + 10, big + 6), Stroke = 3, Shadow = 3, ZIndex = 20, Parent = lead })
		-- Its film: your car against theirs, away from the line where they race. (Not until the next
		-- race is known; no car yet, just the place.)
		local mine = myCar()
		local film = nil
		if mine and not hero.loading then
			local pick = RaceFilms.WEEK[RaceFilm.venueOf(hero.venue)] or RaceFilms.WEEK.main
			film = { id = "next", center = { if small then 0.52 else 0.5, if small then 0.42 else 0.4 }, venue = hero.venue, mine = mine, rival = hero.rival or { model = pick.car, color = pick.color } }
		end
		K.burst(lead, { c = BURST[hero.mode] or BURST.quick, w = lw2, h = lh, place = hero.place or venuePlace("main"), film = film })
		if not hero.loading then
			-- The prize and the fuel it takes, top right.
			if hero.prize ~= nil then
				-- (On a dark pill: the picture behind has signs of its own.)
				local words, size = `{money(hero.prize)}   ⛽ {data.RACE_FUEL}`, if small then 18 else 22
				local pill = Ui.new("Frame", { Name = "Prize", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(PAD - 2), 0, PAD - 2), Size = UDim2.fromOffset(math.ceil(Ui.textWidth(words, size) * 1.04) + 26, size + 13), BorderSizePixel = 0, BackgroundColor3 = DARK_PILL, BackgroundTransparency = 0.3, ZIndex = 20, Parent = lead }, { Ui.round() })
				pill:SetAttribute("Flat", true)
				Ui.text({ Text = words, TextSize = size, Stroke = 2.5, Shadow = 1.5, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = pill })
			end
			local function go()
				if hero.info then
					start(hero.mode, hero.which, hero.info)
				else
					show(hero.open)
				end
			end
			leadCard.Activated:Connect(go)
			local shadow = K.button(lead, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -PAD, 1, -PAD), Size = UDim2.fromOffset(bw, BTN_H) }, "RACE", go, "green", if small then 24 else 28)
			-- The tutorial's first race (client/Popups/Tutorial points here, then at the Ready card's GO).
			if hero.tut then
				local goFace = shadow:FindFirstChildWhichIsA("TextButton", true)
				if goFace then
					goFace:SetAttribute("Tut", "camp-go")
				end
			end
		end

		-- ── The four doors ──
		local Ev = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HubEvents")) :: any
		local t = workspace:GetServerTimeNow()
		local st = Ev.state(t)
		local gpLive = st.id == "race" and st.phase == "live"
		local gpIn = Ev.nextStart("race", t) - t
		local list = f.list
		local doors = {
			{ id = "career", title = "Career", chip = if list then `Chapter {f.ci} of {#list}` else "Loading...", short = if list then `Chapter {f.ci}` else nil, place = "podium" },
			{ id = "tracks", title = "Tracks", chip = if gpLive then "Grand Prix LIVE" else `Grand Prix {Ev.clock(gpIn)}`, short = if gpLive then nil else `🏁 {Ev.clock(gpIn)}`, badge = if gpLive or gpIn <= Ev.SOON then "LIVE" else nil, place = "raceway" },
			{ id = "week", title = "This Week", chip = `⏳ {trial.shortLeft(data.msToNextWeek())}`, badge = if f.dailyDue then "NEW" else nil, place = venuePlace(f.ev.venue) },
			{ id = "free", title = "Free Play", chip = "Karts and friends", short = "Karts", place = "kart_main" },
		}
		local dy = TOP + heroH + G
		local dh = H - dy
		local cols = if small then 4 else 2
		local rowsN = if small then 1 else 2
		local dw = (rw - G * (cols - 1)) / cols
		local th = (dh - G * (rowsN - 1)) / rowsN
		for i, d in doors do
			local c, r = (i - 1) % cols, (i - 1) // cols
			local face = K.tile({ pos = UDim2.fromOffset(rx + c * (dw + G), dy + r * (th + G)), size = UDim2.fromOffset(dw, th) }, `Door{d.title}`, function()
				show(d.id)
			end)
			local fw, fh = dw - 2 * INSET, th - 2 * INSET
			local narrow = fw < 200
			K.title(face, d.title, if narrow then 20 else 28, if narrow then fw - 2 * PAD else fw * 0.6)
			-- (On a phone the long words don't fit the door: shorter ones, never none.)
			if #K.chips(face, { d.chip }, fw - 2 * PAD) == 0 and d.short then
				K.chips(face, { d.short }, fw - 2 * PAD)
			end
			if d.badge then
				K.badge(face, d.badge, d.badge == "NEW")
			end
			K.burst(face, { c = BURST[d.id], w = fw, h = fh, place = d.place, down = narrow, film = { id = d.id, center = if narrow or d.id == "week" then { 0.5, 0.36 } else { 0.66, 0.36 }, shape = if narrow then 1.25 else 1.75, venue = if d.id == "week" then f.ev.venue else nil } })
		end
		K.run(page)
		-- A phone turned on its side (or a window resized) redraws the page for its new size.
		local was = small
		local conn
		conn = page:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local _, h = measure(page)
			if page.Parent and tab == "hub" and h > 50 and (h < 520) ~= was then
				conn:Disconnect()
				show("hub")
			end
		end)
	end

	-- ── MY CARS: every car you own, tap one to race with it ──────────────────────────────────────
	local function carsPage(page: Frame)
		local W = measure(page)
		local s = store.useGame.getState()
		local car = myCar()
		local scroll, canvas = scroller(page)
		local K = makeKit(canvas)
		local cols = math.max(2, math.floor((W + 12) / 190))
		local G = 12
		local cw = (W - G * (cols - 1)) / cols
		local ch = math.floor(cw * 1.02) -- (tall enough for the car to sit between the tick and the name)
		local list = table.clone(s.cars)
		table.sort(list, function(a, b)
			local oa, ob = Licence.ok(data, a.model, s.level), Licence.ok(data, b.model, s.level)
			if oa ~= ob then
				return oa
			end
			return raceCar.carPi(a) > raceCar.carPi(b)
		end)
		local y = 4
		for i, c in list do
			local col, row = (i - 1) % cols, (i - 1) // cols
			local ok = Licence.ok(data, c.model, s.level)
			local need = Licence.need(data, c.model)
			local face = K.tile({ pos = UDim2.fromOffset(col * (cw + G), 4 + row * (ch + G)), size = UDim2.fromOffset(cw, ch) }, `Car{i}`, function()
				if ok then
					picker(c.uid)
				else
					ctx.toast(`Race this car from level {need or "?"}`)
				end
			end)
			local fw, fh = cw - 2 * INSET, ch - 2 * INSET
			local picked = car ~= nil and c.uid == car.uid
			local _, _, titleH = K.title(face, data.carDef(c.model).name, 18, fw - 2 * PAD)
			-- (Every card's car in the same room: under the picked card's tick, over the name.)
			K.burst(face, { c = if not ok then BURST.locked elseif picked then BURST.daily else BURST.mine, w = fw, h = fh, car = { model = c.model, color = c.color }, area = { PAD, PAD + 26, fw - PAD, fh - TITLE_BOTTOM - titleH - 4 } })
			K.chips(face, if ok then { `PI {raceCar.carPi(c)}` } else { `🔒 Level {need or "?"}` }, fw - 2 * PAD, not ok)
			if picked then
				K.badge(face, "✔", true)
			end
			y = 4 + row * (ch + G) + ch
		end
		fit(scroll, canvas, y + 14)
		K.run(page)
	end

	-- ── Career: the series you work through, one row each ───────────────────────────────────────
	local function careerPage(page: Frame)
		local W = measure(page)
		local f = facts()
		local s = f.s
		local list = f.list
		local scroll, canvas = scroller(page)
		local K = makeKit(canvas)
		local cw = W
		local RH = 104
		local G = 12
		local has = function(m: string): boolean
			return f.level >= (hubModes.MODE_LEVEL[m] or 0)
		end
		-- Trophy Road: trophies toward the next stop.
		local tr = require(Game.trophyRoad) :: any
		local reached = tr.roadReached(s.trophies or 0)
		local lo, hi = if reached > 0 then tr.roadTrophies(reached - 1) else 0, tr.roadTrophies(reached)
		local roadReady = math.max(0, reached - (s.road or 0))
		local cupsWon, cupsAll = 0, 0
		do
			local classes = require(Game.classes) :: any
			local cups = require(Game.cups) :: any
			for _, c in classes.CAR_CLASSES do
				cupsAll += 1
				if cups.cupWon(s.cups, c.id) then
					cupsWon += 1
				end
			end
		end
		local wtN = #(require(Game.worldTour) :: any).WORLD_TOUR
		local beaten, rowsAll = 0, #paintRivals.PAINT_RIVALS
		if rows then
			for _, r in rows do
				if (r.wins or 0) > 0 then
					beaten += 1
				end
			end
		end
		local nextRace = f.nextRace
		local items = {
			{ id = "campaign", name = "Campaign", lines = if list then { list[f.ci].name, `⭐ {f.got}/{f.total}` } else { "Loading..." }, k = if f.total > 0 then f.got / f.total else 0, race = list ~= nil and nextRace ~= nil and f.rv ~= nil },
			{ id = "tour", name = "Pro Tour", lines = if f.tourOpen then { `Leg {f.leg.index + 1}`, if f.leg.night then `{f.tv.name} at Midnight` else `{f.tv.name} {f.leg.name}` } else { `🔒 Clear {if list and list[1] then list[1].name else "Back Streets"}` }, k = (f.won % tour.TOUR_RACES) / tour.TOUR_RACES, lockedBy = if f.tourOpen then nil else "clear" },
			{ id = "road", name = "Trophy Road", mode = "road", lines = { `🏆 {Ui.commas(s.trophies or 0)}` }, k = if hi > lo then math.clamp(((s.trophies or 0) - lo) / (hi - lo), 0, 1) else 1, badge = if roadReady > 0 then tostring(roadReady) else nil },
			{ id = "cup", name = "Class Cups", mode = "cups", lines = { `🏆 {cupsWon}/{cupsAll}` }, k = if cupsAll > 0 then cupsWon / cupsAll else 0 },
			{ id = "world", name = "World Tour", mode = "world", lines = { `🌍 {math.min(s.worldTour or 0, wtN)}/{wtN}` }, k = if wtN > 0 then math.min(s.worldTour or 0, wtN) / wtN else 0 },
			{ id = "rivals", name = "Paint Rivals", lines = if rows then { `🎨 {beaten}/{rowsAll}` } else { "🎨 Win their colours" }, k = if rows then beaten / rowsAll else 0 },
		}
		local y = 4
		for i, it in items do
			local locked = (it.mode and not has(it.mode)) or it.lockedBy ~= nil
			local function open()
				if it.mode and not has(it.mode) then
					ctx.toast(`{it.name} opens at level {hubModes.MODE_LEVEL[it.mode]}`)
				elseif it.lockedBy then
					ctx.toast(`Clear {if list and list[1] then list[1].name else "Back Streets"} to open the Pro Tour`)
				else
					show(it.id)
				end
			end
			local face = K.tile({ pos = UDim2.fromOffset(0, y), size = UDim2.fromOffset(cw, RH) }, it.name, open)
			local fw, fh = cw - 2 * INSET, RH - 2 * INSET
			K.burst(face, { c = if locked then BURST.locked else (BURST[it.id] or BURST.career), w = fw, h = fh })
			Ui.text({ Name = "Name", Text = it.name, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(PAD, 8), Size = UDim2.fromOffset(fw * 0.4, 32), Stroke = 3, Shadow = 2, ZIndex = 20, Parent = face })
			K.chips(face, it.lines, fw * 0.4, it.lockedBy ~= nil and not (it.mode and not has(it.mode)))
			-- The progress bar across the middle.
			local bx = math.floor(fw * 0.42)
			local btnW = if fw < 560 then 120 else 160
			local track = Ui.new("Frame", { Name = "Progress", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, bx, 0.5, 0), Size = UDim2.new(0, fw - bx - btnW - 2 * PAD, 0, 16), BackgroundColor3 = Color3.fromHex("#0b0e1a"), BackgroundTransparency = 0.5, ZIndex = 20, Parent = face }, { Ui.round() })
			track:SetAttribute("Flat", true)
			if not locked and it.k > 0 then
				local fill = Ui.new("Frame", { Size = UDim2.fromScale(math.clamp(it.k, 0.05, 1), 1), BackgroundColor3 = Ui.WHITE, ZIndex = 20, Parent = track }, { Ui.round() })
				Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("#ffe27a")), ColorSequenceKeypoint.new(1, Color3.fromHex("#ffb300")) }), Parent = fill })
			end
			-- The button: RACE straight into the campaign's next race, else OPEN; a lock and the level.
			local where = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -PAD, 0.5, 0), Size = UDim2.fromOffset(btnW, fh - 2 * PAD) }
			if it.mode and not has(it.mode) then
				K.button(face, where, `🔒 Lv {hubModes.MODE_LEVEL[it.mode]}`, open, "grey", 18)
			elseif it.race then
				local hero = nextUp(f)
				K.button(face, where, "RACE", function()
					if hero.info and hero.mode == "campaign" then
						start("campaign", hero.which, hero.info)
					else
						show("campaign")
					end
				end, "green", 24)
			else
				K.button(face, where, if locked then "🔒" else "OPEN", open, if locked then "grey" else "garage", 22)
			end
			if it.badge then
				K.badge(face, it.badge, true)
			end
			y += RH + G
		end
		fit(scroll, canvas, y + 4)
		K.run(page)
	end

	-- ── This Week: the weekly event, the boss, the time trial, today's run, the rival in town ────
	local function weekPage(page: Frame)
		local W = measure(page)
		local f = facts()
		local s = f.s
		local scroll, canvas = scroller(page)
		local K = makeKit(canvas)
		local cw = W
		local G = 12
		local cols = 2
		local tw = (cw - G) / cols
		local TH = 168
		local fw, fh = tw - 2 * INSET, TH - 2 * INSET
		local left = `⏳ {trial.shortLeft(data.msToNextWeek())}`
		local tiles: { any } = {}
		-- Coast to Coast: a new forecast and a new board each week. (First, and the page's
		-- full width while the others would leave one alone in its row.)
		do
			local q = PAGES.coast.facts()
			table.insert(tiles, { id = "coast", tag = "COAST TO COAST", title = q.f.name, chips = { if q.best > 0 then `⏱️ {PAGES.coast.short(q.best)}` else "No time yet", left }, place = "coast" })
		end
		-- The weekly event.
		do
			local pips = `{string.rep("●", f.evWon)}{string.rep("○", events.EVENT_RACES - f.evWon)}`
			table.insert(tiles, { id = "event", tag = "WEEKLY EVENT", title = f.ev.name, chips = { if f.evWon >= events.EVENT_RACES then "✔ Cleared" else pips, left }, place = venuePlace(f.ev.venue) })
		end
		-- The weekly boss.
		if PAGES.boss then
			local boss = Bosses.forWeek(f.week)
			local slain = Players.LocalPlayer and Players.LocalPlayer:GetAttribute("BossSlayer") == f.week
			table.insert(tiles, { id = "boss", tag = "WEEKLY BOSS", title = `{boss.icon} {boss.name}`, chips = if slain then { "✔ Beaten", left } else { `Best of {Bosses.BEST_OF}`, left }, car = { model = data.carDef(boss.car).id, color = boss.color } })
		end
		-- The time trial.
		do
			local tvn = trial.trialVenue(f.week)
			local best = PAGES.trial and PAGES.trial.last and PAGES.trial.last.week == f.week and PAGES.trial.last.board.me
			table.insert(tiles, { id = "trial", tag = "TIME TRIAL", title = tvn.name, chips = { if best then string.format("⏱️ %.3fs", best.t) else "No time yet", left }, place = venuePlace(tvn.id) })
		end
		-- Today's Daily Run.
		if PAGES.daily then
			table.insert(tiles, { id = "daily", tag = "DAILY RUN", title = "Daily Run", chips = { if f.dailyDue then "Ready today" else "✔ Done today" }, place = venuePlace((require(Game.daily) :: any).dailyRun().venue.id), badge = if f.dailyDue then "NEW" else nil })
		end
		local y = 4
		local lead = if #tiles % cols == 1 then cols - 1 else 0
		for i, it in tiles do
			local n = if i == 1 then 0 else i - 1 + lead
			local c, r = n % cols, n // cols
			local tw = if i == 1 and lead > 0 then cw else tw
			local fw = tw - 2 * INSET
			local face = K.tile({ pos = UDim2.fromOffset(c * (tw + G), 4 + r * (TH + G)), size = UDim2.fromOffset(tw, TH) }, it.tag, function()
				show(it.id)
			end)
			local tagW = K.tag(face, it.tag, (BURST[it.id] or BURST.week)[1])
			local _, titleW = K.title(face, it.title, 22, fw * 0.58)
			K.chips(face, it.chips, fw - 2 * PAD)
			if it.badge then
				K.badge(face, it.badge, true)
			end
			K.burst(face, { c = BURST[it.id] or BURST.week, w = fw, h = fh, place = it.place, car = it.car, area = K.beside(fw, math.max(tagW, titleW), PAD + (if it.badge then 30 else 0), fh - PAD - CHIP_H - 6) })
			y = 4 + r * (TH + G) + TH + G
		end

		-- The rival in town (Rivals.tsx RivalTile), the page's full width: their face on the left,
		-- the badge, name and words beside it, and a race button.
		local cur = rivals.currentRival(f.level, s.rivals or {}, now())
		local function openRows()
			show("rivals")
		end
		local rivalH = 140
		local rivalFace = K.tile({ pos = UDim2.fromOffset(0, y), size = UDim2.fromOffset(cw, rivalH) }, "Rival", openRows)
		y += rivalH + G
		do
			local color = if cur then cur.def.color else "#ff7043"
			local base = Color3.fromHex(color)
			rivalFace.BackgroundColor3 = Ui.WHITE
			Ui.new("UIGradient", { Rotation = 30, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, base:Lerp(Ui.WHITE, 0.3)), ColorSequenceKeypoint.new(0.55, base), ColorSequenceKeypoint.new(1, base:Lerp(Ui.BLACK, 0.22)) }), Parent = rivalFace })
			local rh = rivalH - 2 * INSET
			local disc = 72
			local cx = PAD + disc / 2
			-- (A soft light behind the face: a see-through disc had a hard rim.)
			local halo = Ui.new("ImageLabel", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, cx, 0, rh / 2), Size = UDim2.fromOffset(disc + 84, disc + 84), BackgroundTransparency = 1, ImageColor3 = Ui.WHITE, ImageTransparency = 0.35, ZIndex = 2, Parent = rivalFace })
			halo:SetAttribute("Key", "auratex:glow")
			if AuraTextures.glow and AuraTextures.glow.id ~= 0 then
				Pictures.set(halo, "Image", AuraTextures.glow.id)
			end
			local face = Ui.new("Frame", { Name = "Avatar", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, cx, 0, rh / 2), Size = UDim2.fromOffset(disc, disc), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = rivalFace }, { Ui.round(), Ui.stroke(3, Ui.LINE), Ui.gradient("#ffffff", "#e3ecf7") })
			face:SetAttribute("Flat", true)
			Ui.text({ Text = if cur == nil then "🏆" elseif cur.locked then "❔" else cur.def.icon, TextSize = 40, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = face })
			local label: string
			local onGo: (() -> ())? = nil
			local kind = "green"
			local prize: number? = nil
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
				prize = rivals.rivalPrize(pi)
				label = `RACE   {money(prize :: number)}   ⛽ {data.RACE_FUEL}`
				onGo = function()
					start("rival", nil, { title = cur.def.name, prize = prize, lines = { "Rival in town", `Round {cur.visit + 1} of {rivals.RIVAL_VISITS}` }, rival = if near then { model = near.id, color = cur.def.color, pi = pi } else nil })
				end
			else
				label = "🎨 Paint rivals"
				kind = "garage"
				onGo = openRows
			end
			local bw = math.max(150, math.ceil(Ui.textWidth(label, 22)) + 44)
			local go = K.button(rivalFace, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -PAD, 1, -PAD), Size = UDim2.fromOffset(bw, 58) }, label, onGo, kind, 22)
			if cur and not cur.locked and (cur.away or 0) <= 0 then
				-- The rival's in town: a light sweeps the race button to be tapped. (The web's throb,
				-- .rm-go.rm-alert, made its words jump between pixel sizes here: see Ui.shine.)
				Ui.shine(go:FindFirstChild("Face") :: GuiObject)
			end
			local leftX = PAD + disc + 16
			local room = cw - 2 * INSET - leftX - bw - 2 * PAD
			local mid = Ui.new("Frame", { Name = "Words", Position = UDim2.fromOffset(leftX, 0), Size = UDim2.fromOffset(room, rh), BackgroundTransparency = 1, ZIndex = 20, Parent = rivalFace })
			local tagText = if cur == nil then "RIVALS" elseif cur.locked then "RIVAL" elseif (cur.away or 0) > 0 then "RIVAL AWAY" else "RIVAL IN TOWN"
			local tgw = math.ceil(Ui.textWidth(tagText, 13)) + 22
			local tg = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(0, PAD), Size = UDim2.fromOffset(tgw, 24), BackgroundColor3 = Ui.WHITE, ZIndex = 20, Parent = mid }, { Ui.round(), Ui.stroke(2, Ui.LINE), Ui.gradient("#ef5350", "#b71c1c") })
			tg:SetAttribute("Flat", true)
			Ui.text({ Text = tagText, TextSize = 13, Size = UDim2.fromScale(1, 1), Stroke = 1.5, ZIndex = 20, Parent = tg })
			local name = if cur == nil then "Town champ!" elseif cur.locked then "???" else cur.def.name
			local nameSize = 26
			while nameSize > 18 and Ui.textWidth(name, nameSize) + 12 > room do
				nameSize -= 1
			end
			Ui.text({ Text = name, TextSize = nameSize, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, math.floor(rh / 2 - 16)), Size = UDim2.fromOffset(room, 32), Stroke = 2.5, Shadow = 2, ZIndex = 20, Parent = mid })
			local line = if cur == nil then "Every rival beaten." elseif cur.locked then `Rolls into town at level {rivals.RIVAL_LEVEL}.` elseif (cur.away or 0) > 0 then `Tuning up. Back in {math.max(0, math.ceil((cur.away - now()) / 60000))}m.` elseif cur.visit == 0 then cur.def.lines.intro else cur.def.lines.back[cur.visit]
			local quote = `“{line}”`
			local qw = math.min(room, math.ceil(Ui.textWidth(quote, 14) * 1.04) + 22)
			local bub = Ui.new("Frame", { Name = "Quote", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -PAD), Size = UDim2.fromOffset(qw, CHIP_H), BackgroundColor3 = Color3.fromHex("#0b1530"), BackgroundTransparency = 0.55, ZIndex = 20, Parent = mid }, { Ui.round() })
			Ui.text({ Text = quote, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.WHITE, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(11, 0), Size = UDim2.new(1, -22, 1, 0), ZIndex = 20, Parent = bub })
		end
		fit(scroll, canvas, y)
		K.run(page)
	end

	-- ── Free Play: quick races, live races, ghosts, karts, tuner trials ──────────────────────────
	local function freePage(page: Frame)
		local W = measure(page)
		local f = facts()
		local scroll, canvas = scroller(page)
		local K = makeKit(canvas)
		local cw = W
		local G = 12
		local cols = if cw >= 700 then 3 else 2
		local tw = (cw - G * (cols - 1)) / cols
		local TH = 150
		local fw, fh = tw - 2 * INSET, TH - 2 * INSET
		local has = function(m: string?): boolean
			return m == nil or f.level >= (hubModes.MODE_LEVEL[m] or 0)
		end
		local function pageGo(id: string): () -> ()
			local p = PAGES[id]
			if p and p.mini and p.mini.go then
				return function()
					p.mini.go(ctx, api)
				end
			end
			return function()
				show(id)
			end
		end
		local items = {
			{ id = "quick", tag = "QUICK RACE", title = "Quick Race", chip = "3 rivals for your car", place = "quick", go = function()
				show("quick")
			end },
			{ id = "live", tag = "LIVE", title = "Race Players", chip = "Players in this server", place = "grandstand", go = pageGo("live") },
			{ id = "ghost", burst = "ghosts", mode = "ghosts", tag = "GHOSTS", title = "Ghost Races", chip = "Beat their best runs", place = "venue_snow", go = pageGo("ghost") },
			{ id = "tuner", mode = "tuner", tag = "TUNER TRIALS", title = "Tuner Trials", chip = "Tune to win", place = "garage", go = pageGo("tuner") },
			{ id = "gp", tag = "KARTS", title = "Kart Grand Prix", chip = `{data.GP_ROUNDS} rounds`, place = "kart_main", go = pageGo("gp") },
			{ id = "blast", mode = "blast", tag = "KARTS", title = "Bumper Blast", chip = "Bumps and boxes", place = "kart_docks", go = pageGo("blast") },
			{ id = "custom", mode = "custom", tag = "KARTS", title = "Custom Race", chip = "Your track, your rules", place = "kart_canyon", go = pageGo("custom") },
		}
		local y = 4
		local n = 0
		for _, it in items do
			if PAGES[it.id] or it.id == "quick" then
				n += 1
				local open = has(it.mode)
				local c, r = (n - 1) % cols, (n - 1) // cols
				local function tap()
					if open then
						it.go()
					else
						ctx.toast(`{it.title} opens at level {hubModes.MODE_LEVEL[it.mode]}`)
					end
				end
				local face = K.tile({ pos = UDim2.fromOffset(c * (tw + G), 4 + r * (TH + G)), size = UDim2.fromOffset(tw, TH) }, it.title, tap)
				local key = it.burst or it.id
				K.tag(face, it.tag, (if open then (BURST[key] or BURST.free) else BURST.locked)[1])
				K.title(face, it.title, 22, fw * 0.6)
				K.burst(face, { c = if open then (BURST[key] or BURST.free) else BURST.locked, w = fw, h = fh, place = if open then it.place else nil })
				K.chips(face, { if open then it.chip else `🔒 Level {hubModes.MODE_LEVEL[it.mode]}` }, fw - 2 * PAD, not open)
				y = 4 + r * (TH + G) + TH + G
			end
		end
		fit(scroll, canvas, y)
		K.run(page)
	end

	-- ── Tracks: the real places to drive your own car ────────────────────────────────────────────
	local function tracksPage(page: Frame)
		local W = measure(page)
		local f = facts()
		local scroll, canvas = scroller(page)
		local K = makeKit(canvas)
		local cw = W
		local G = 12
		local cols = if cw >= 700 then 3 else 2
		local tw = (cw - G * (cols - 1)) / cols
		local TH = 214
		local fw, fh = tw - 2 * INSET, TH - 2 * INSET
		local Ev = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HubEvents")) :: any
		local t = workspace:GetServerTimeNow()
		local st = Ev.state(t)
		local gpLive = st.id == "race" and st.phase == "live"
		local gpChip = if gpLive then "Grand Prix LIVE" else `Grand Prix {Ev.localTime(Ev.nextStart("race", t))}`
		local items = {
			-- The race across the whole map (RacePages/Coast).
			-- (Across the page while the others would leave one alone in its row.)
			{ id = "coast", page = "coast", name = "Coast to Coast", chip = PAGES.coast.facts().f.name },
			{ id = "raceway", to = "raceway", name = "Cartopia Raceway", chip = gpChip, badge = if gpLive then "LIVE" else nil },
			{ id = "hubcircuit", to = "place:hubcircuit", name = "Hub Circuit", chip = gpChip, badge = if gpLive then "LIVE" else nil },
			{ id = "dragway", to = "place:dragway", name = "Cartopia Dragway", chip = "Line up and race" },
			{ id = "streetrace", to = "place:streetrace", name = "Downtown Half Mile", chip = "Street race" },
			{ id = "stuntpark", to = "place:stuntpark", name = "Stunt Park", chip = "Jumps and flips" },
			-- Tracks players built in the Track Lab (RacePages/Track).
			{ id = "ptracks", page = "track", name = "Player Tracks", place = "kart_canyon", chip = "Built by players" },
		}
		local y = 4
		local lead = if #items % cols == 1 then cols - 1 else 0
		for i, it in items do
			local n = if i == 1 then 0 else i - 1 + lead
			local c, r = n % cols, n // cols
			local tw = if i == 1 and lead > 0 then cw else tw
			local fw = tw - 2 * INSET
			local function go()
				if it.page then
					show(it.page)
					return
				end
				local Warp = require(script.Parent.Popups.Warp) :: any
				ctx.close()
				if not Warp.go or Warp.go(it.to, it.name) == false then
					ctx.toast("Try again in a moment")
				end
			end
			local face = K.tile({ pos = UDim2.fromOffset(c * (tw + G), 4 + r * (TH + G)), size = UDim2.fromOffset(tw, TH) }, it.name, go)
			K.title(face, it.name, 22, fw - 2 * PAD, PAD + 50 + CHIP_H + 6)
			K.burst(face, { c = BURST[it.id], w = fw, h = fh, place = it.place or it.id, down = true })
			K.chips(face, { it.chip }, fw - 2 * PAD, false, PAD + 50)
			K.button(face, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -PAD + 2), Size = UDim2.new(1, -2 * PAD, 0, 42) }, "GO", go, "green", 22)
			if it.badge then
				K.badge(face, it.badge)
			end
			y = 4 + r * (TH + G) + TH + G
		end
		fit(scroll, canvas, y)
		K.run(page)
	end

	-- ── The Ready card: every race of your own car starts here ──────────────────────────────────
	-- pending = { mode, which, info = { title, rival = { model, color, pi }?, prize?, lines }, back }
	local pending: any = nil
	local function readyPage(page: Frame)
		local p = pending
		if not p then
			show("hub")
			return
		end
		local W, H = measure(page)
		local K = makeKit(page)
		local small = H < 420
		local car = myCar()
		local info = p.info or {}
		local G = 14
		local BTN = if small then 50 else 62
		local chipsH = 30
		-- A campaign boss still to beat: what winning gives, in a strip over the buttons
		-- (shared/RaceUnlocks).
		local bossCi = if p.mode == "campaign" then RaceUnlockUi.bossRace(store.useGame.getState().campaign, p.which) else nil
		local stripH = if bossCi then (if small then 46 else 64) else 0
		local ch = H - BTN - chipsH - 2 * G - 8 - (if bossCi then stripH + 10 else 0)
		-- The gap between the cards fits the VS with room either side (it never touches a card).
		local vsSize = if small then 34 else 46
		local vsW = math.ceil(Ui.textWidth("VS", vsSize)) + 8
		local cw = (W - vsW - 2 * 14) / 2
		local cfw, cfh = cw - 2 * INSET, ch - 2 * INSET
		-- You.
		local you = K.tile({ pos = UDim2.fromOffset(0, 0), size = UDim2.fromOffset(cw, ch) }, "You", nil)
		K.tag(you, "YOU", "#4fc3ff")
		-- Each car exactly in the middle of the room between its tag and its name.
		local youFoot = PAD + 34
		if car then
			local _, _, th = K.title(you, data.carDef(car.model).name, if small then 20 else 24, cfw - 2 * PAD)
			youFoot = TITLE_BOTTOM + th + 4
			K.chips(you, { `PI {raceCar.carPi(car)}` }, cfw - 2 * PAD)
		end
		K.burst(you, { c = BURST.mine, w = cfw, h = cfh, car = if car then { model = car.model, color = car.color } else nil, area = { PAD, PAD + 34, cfw - PAD, cfh - youFoot } })
		-- VS between them.
		Ui.text({ Name = "VS", Text = "VS", TextSize = vsSize, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, ch / 2), Size = UDim2.fromOffset(vsW, vsSize + 10), TextColor3 = Color3.fromHex("#ffd84a"), Stroke = 4, Shadow = 3, ZIndex = 30, Parent = page })
		-- Them: the rival's car, else the race's name in the mode's colours.
		local them = K.tile({ pos = UDim2.fromOffset(W - cw, 0), size = UDim2.fromOffset(cw, ch) }, "Them", nil)
		local mc = BURST[p.mode] or BURST.quick
		K.tag(them, if bossCi then "CHAPTER BOSS" elseif info.rival then "RIVAL" else string.upper((PAGES[p.mode] and PAGES[p.mode].title) or "RACE"), mc[1])
		local themBottom = if (info.rival and info.rival.pi) or info.chips then TITLE_BOTTOM else PAD
		local _, _, themH = K.title(them, info.title or ((PAGES[p.mode] and PAGES[p.mode].title) or "Race"), if small then 20 else 24, cfw - 2 * PAD, themBottom)
		if info.draw then
			-- A race with its own picture (a player's track: its map), framed in the burst's room.
			K.burst(them, { c = mc, w = cfw, h = cfh, area = { PAD, PAD + 34, cfw - PAD, cfh - themBottom - themH - 4 } })
			local face = them
			local top, bottom = PAD + 34, cfh - themBottom - themH - 8
			local pic = Ui.new("Frame", { Name = "Picture", Position = UDim2.fromOffset(PAD, top), Size = UDim2.fromOffset(cfw - 2 * PAD, math.max(bottom - top, 40)), ClipsDescendants = true, ZIndex = 10, Parent = face }, { Ui.corner(12), Ui.stroke(2, Ui.LINE) })
			info.draw(pic, cfw - 2 * PAD, math.max(bottom - top, 40))
		else
			K.burst(them, { c = mc, w = cfw, h = cfh, car = if info.rival then { model = info.rival.model, color = info.rival.color } else nil, left = true, area = { PAD, PAD + 34, cfw - PAD, cfh - themBottom - themH - 4 } })
		end
		if info.rival and info.rival.pi then
			K.chips(them, { `PI {info.rival.pi}` }, cfw - 2 * PAD)
		elseif info.chips then
			K.chips(them, info.chips, cfw - 2 * PAD)
		end
		-- The prize, the fuel and where in its series this race is.
		local row = Ui.new("Frame", { Name = "Facts", Position = UDim2.fromOffset(0, ch + G - 4), Size = UDim2.new(1, 0, 0, chipsH), BackgroundTransparency = 1, ZIndex = 20, Parent = page }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local facts = {}
		if info.prize then
			table.insert(facts, `WIN {money(info.prize)}`)
		end
		table.insert(facts, `⛽{data.RACE_FUEL}`)
		for _, l in info.lines or {} do
			table.insert(facts, l)
		end
		-- A lap race (client/LapRun): how many laps, and for a campaign race, which track.
		if LAP_MODES[p.mode] then
			local w = if type(p.which) == "table" then p.which else {}
			local n = LapRace.lapsFor(p.mode, w.race, data.CAMPAIGN_RACES)
			table.insert(facts, `🏁 {n} {if n == 1 then "LAP" else "LAPS"}`)
			if p.mode == "campaign" and type(w.chapter) == "number" then
				table.insert(facts, LapRace.track(LapRace.trackFor("campaign", w.chapter, 0)).name)
			end
		end
		for i, text in facts do
			local w = math.ceil(Ui.textWidth(text, 16) * 1.02) + 28
			local c = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(w, chipsH), BackgroundColor3 = Ui.WHITE, ZIndex = 20, Parent = row }, { Ui.round(), Ui.stroke(2.5, Ui.LINE) })
			c:SetAttribute("Flat", true)
			Ui.text({ Text = text, TextSize = 16, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = c })
		end
		if bossCi then
			RaceUnlockUi.strip(page, UDim2.fromOffset(0, ch + G - 4 + chipsH + 10), UDim2.new(1, 0, 0, stripH), bossCi, small)
		end
		-- SWAP CAR and GO.
		local sw = if small then 150 else 200
		local function swap()
			swapCar(1, function()
				-- Quick rivals are dealt for the car: the new deal's rival in this slot.
				if p.mode == "quick" then
					local ok, list = Remote.race("rivals", nil, true)
					if ok and list and list[p.which] then
						quick = list
						local rv = list[p.which]
						p.info = { title = rv.name, rival = { model = rv.model, color = rv.color, pi = rv.pi }, prize = rv.prize, lines = { "Quick Race" } }
					end
				end
				if page.Parent then
					show("ready")
				end
			end)
		end
		if #racers() > 1 then
			K.button(page, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.fromOffset(sw, BTN) }, "SWAP CAR", swap, "garage", if small then 18 else 22)
		end
		local goShadow = K.button(page, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, -4), Size = UDim2.new(1, -(if #racers() > 1 then sw + G else 0), 0, BTN) }, "GO!", function()
			pending = nil
			lastTab = p.back
			race(ctx, p.mode, p.which, p.back)
		end, "green", if small then 28 else 34)
		local goFace = goShadow:FindFirstChildWhichIsA("TextButton", true)
		if goFace then
			goFace:SetAttribute("Tut", "camp-go")
		end
		K.run(page)
	end
	-- Opens the Ready card for a race (the Daily Run's loaner car skips it: there's no car to pick).
	startReady = function(mode: string, which: any, info: any?)
		if mode == "daily" then
			lastTab = tab
			race(ctx, mode, which, tab)
			return
		end
		pending = { mode = mode, which = which, info = info or { title = (PAGES[mode] and PAGES[mode].title) or "Race", lines = {} }, back = if tab == "ready" then "hub" else tab }
		show("ready")
	end

	-- ── Quick Race: three rivals ──────────────────────────────────────────────────────────────
	local function quickPage(page: Frame)
		if not quick then
			Ui.text({ Text = "Finding rivals...", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
			return
		end
		local car = myCar()
		local myPi = if car then raceCar.carPi(car) else 0
		local _, pageH = measure(page)
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalFlex = Enum.UIFlexAlignment.Fill, Parent = page })
		-- (The cards stand 5 above their own foot: level with every other page's top.)
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 5), Parent = page })
		for i, rv in quick do
			local _, card = tile(page, { LayoutOrder = i, Size = UDim2.new(0, 100, 1, 0) }, "#34507f", "#1f3358", true)
			-- The rival's car standing on their Call Card (Race.tsx CardArt; rivals without one wear
			-- the Showroom in their car's colour), its ground at 56% (.rm-qc.cc-stage).
			-- (Higher on a phone's short card, so its wheels stay clear of the town's name.)
			CallCardArt.stage(card, rv.callCard, { car = { model = rv.model, color = rv.color }, g = math.min(0.56, (pageH - 153) / (pageH - 5) - 0.155), carH = 0.52, aspect = 0.62 })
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
				start("quick", i, { title = rv.name, rival = { model = rv.model, color = rv.color, pi = rv.pi }, prize = rv.prize, lines = { "Quick Race" } })
			end)
			shadow.ZIndex = 2
		end
	end

	-- ── Campaign map: a card per chapter (its boss's car, its trophy), the next boss along the foot ──
	-- (Kegan's pick, 2026-12-22: every boss win unlocks something you can see.) A card opens its
	-- chapter's five races (chapterPage); RACE on the bar goes straight to the next boss chapter's
	-- next race.
	local function campaignPage(page: Frame)
		local list = campaign
		if not list then
			Ui.text({ Text = "Loading...", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
			return
		end
		local W, H = measure(page)
		local small = H < 420
		local saved = store.useGame.getState().campaign
		local barH = if small then 70 else 92
		local G = 12
		local RIM = 5
		local CH = H - barH - G - 8 - RIM
		local CW = math.floor(math.clamp(CH * 0.7, 168, 250))
		-- The next race of chapter i still to win (the last open one if all have stars).
		local function nextIn(ch: any): number?
			local last = nil
			for k, r in ch.races do
				if r.open then
					last = k
					if r.stars == 0 then
						return k
					end
				end
			end
			return last
		end
		local function race(ci: number, k: number)
			local ch = list[ci]
			local rv = ch.races[k].rival
			start("campaign", { chapter = ci - 1, race = k - 1 }, { title = rv.name, rival = { model = rv.model, color = rv.color, pi = rv.pi }, prize = rv.prize, lines = { ch.name, `Race {k} of {#ch.races}` } })
		end
		-- (RIM more all round than the cards: the list would cut off the next chapter's gold rim.)
		local scroll = Ui.new("ScrollingFrame", { Name = "Chapters", Position = UDim2.fromOffset(-RIM, 0), Size = UDim2.new(1, 2 * RIM, 0, CH + RIM + 8), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = Color3.fromHex("#9fb0cc"), ScrollBarImageTransparency = 0.2, ScrollingDirection = Enum.ScrollingDirection.X, ElasticBehavior = Enum.ElasticBehavior.Never, CanvasSize = UDim2.fromOffset(#list * (CW + G) - G + 2 * RIM, 0), Parent = page })
		local K = makeKit(scroll)
		local here = RaceUnlocks.nextBoss(data, saved)
		for i, ch in list do
			local b = RaceUnlocks.BOSSES[i]
			local beaten = b ~= nil and RaceUnlocks.beaten(data, saved, i)
			local got = 0
			for _, r in ch.races do
				got += r.stars
			end
			local face = K.tile({ pos = UDim2.fromOffset(RIM + (i - 1) * (CW + G), RIM), size = UDim2.fromOffset(CW, CH) }, `Chapter{i}`, function()
				lastChapter = i
				show("chapter")
			end)
			local fw, fh = CW - 2 * INSET, CH - 2 * INSET
			local bossName, model = "", nil
			if b then
				bossName, model = RaceUnlocks.boss(data, i)
			end
			-- The boss's car in their paint once beaten; their car's dark shape until then.
			local bossCar = if model then { model = model, color = b.paint } else nil
			local known = b ~= nil and RaceUnlocks.known(data, saved, i)
			local titleBottom = PAD + CHIP_H + 8
			-- The chapter's name (and the boss's above it) along the foot.
			local name = K.title(face, ch.name, if small then 19 else 23, fw - 2 * PAD, titleBottom)
			local bh = if small then 18 else 22
			if b then
				Ui.text({ Name = "Boss", Text = if known then `VS {string.upper(bossName)}` else "VS ???", TextSize = if small then 14 else 16, TextColor3 = Color3.fromHex("#ffe36a"), Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD, 1, -(titleBottom + name.Size.Y.Offset)), Size = UDim2.new(1, -2 * PAD, 0, bh), ZIndex = 20, Parent = face })
			end
			local textH = name.Size.Y.Offset + bh + 4
			-- The chapter's trophy, top right: the grade won, or its dark shape to win.
			local ts = if small then 46 else 78
			if b then
				local g = RaceUnlocks.grade(data, saved, i)
				TrophyPic.draw(face, b.kind, math.max(1, g), ts, UDim2.new(1, -(ts / 2 + 4), 0, ts / 2 + 2), { z = 20, dim = g == 0, still = g == 0 })
			end
			-- The car in the middle of the room between the trophy and the boss's name.
			local top = if small then ts + 4 else 50
			K.burst(face, { c = if not ch.open then BURST.locked elseif b then { b.color, b.dark } else BURST.campaign, w = fw, h = fh, car = bossCar, shadow = not beaten, area = { PAD, top, fw - PAD, fh - (titleBottom + textH) - 4 } })
			K.tag(face, if ch.open then `CHAPTER {i}` else `🔒 CHAPTER {i}`, if b then b.color else "#ffffff", if small then 13 else 14)
			local status: string
			if beaten then
				status = "✔ BEATEN"
			elseif ch.open then
				status = `RACE {nextIn(ch) or 1} OF {#ch.races}`
			elseif ch.starsOpen then
				status = "🔒 LICENCE"
			else
				status = `🔒 ⭐{ch.starsNeed}`
			end
			K.chips(face, { status, `⭐ {got}/{#ch.races * 3}` }, fw - 2 * PAD, ch.open and not beaten)
			-- The chapter to play next: a gold rim round the card.
			if i == here and ch.open then
				local rim = Ui.new("Frame", { Name = "Next", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = face.Parent }, { Ui.corner(CORNER + INSET), Ui.stroke(4, Color3.fromHex("#ffc928")) })
				rim.Active = false
			end
		end
		-- Start with the next chapter in view.
		if here and here > 1 then
			local x = (here - 1) * (CW + G) - (W - CW) / 2
			scroll.CanvasPosition = Vector2.new(math.clamp(x, 0, math.max(0, #list * (CW + G) - G - W)), 0)
		end
		local button = nil
		if here and list[here] then
			local ch = list[here]
			local k = if ch.open then nextIn(ch) else nil
			button = {
				text = if k then "RACE" else "OPEN",
				go = function()
					if k then
						race(here, k)
					else
						lastChapter = here
						show("chapter")
					end
				end,
			}
		end
		RaceUnlockUi.nextBar(page, UDim2.new(0, 0, 1, -barH), UDim2.new(1, 0, 0, barH), saved, small, button)
		K.run(page)
	end

	-- ── A campaign chapter: the chapters along the top, the picked one's five races ────────────
	local function chapterPage(page: Frame)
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
		local nodes = Ui.scroller({ Position = UDim2.fromOffset(-3, -1), Size = UDim2.new(1, 6, 0, 68), ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), Parent = page })
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = nodes })
		-- (Room for the tabs' own outlines, which the list would cut off.)
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), PaddingTop = UDim.new(0, 6), Parent = nodes })
		for i, ch in list do
			local n = 0
			for _, r in ch.races do
				n += r.stars
			end
			local v = venues.venue(ch.venue)
			local _, face = Ui.button({ LayoutOrder = i, Size = UDim2.fromOffset(58, 58) }, if i == sel then "tab" elseif ch.open then "white" else "grey", function()
				lastChapter = i
				show("chapter")
			end, { radius = 14, drop = 3, flat = true })
			;(face.Parent :: Instance).Parent = nodes
			Ui.text({ Text = if ch.open then (v.icon or "🏁") else "🔒", TextSize = 24, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 30), Parent = face })
			Ui.text({ Text = `★{if ch.open then n else ch.starsNeed}`, TextSize = 13, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 16), TextColor3 = DARK, Parent = face })
		end
		local ch = list[sel]
		local v = venues.venue(ch.venue)
		local left = Ui.new("Frame", { Position = UDim2.fromOffset(0, 76), Size = UDim2.new(0.38, -6, 1, -76), BackgroundTransparency = 1, Parent = page })
		local bw, bh = measure(page)
		api.banner(left, "Banner", math.floor(bw * 0.38 - 6), math.floor(bh - 76 - 5), {
			venue = ch.venue,
			colors = { "#ff8a3d", "#c2410c" },
			tag = `CHAPTER {sel}`,
			title = ch.name,
			rows = {
				{ v.name },
				{ `{if ch.cleared then "✔ " else ""}{money(ch.coins)}`, `💎 {ch.bucks}`, `🏆 {ch.trophies}` },
				{ `★★★ every race   💎 {ch.starBucks}` },
			},
		})

		local rows = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 76), Size = UDim2.new(0.62, -6, 1, -76), BackgroundTransparency = 1, Parent = page }, {
			-- (14: the gap Ui.lift gives raised cards. The five rows and their gaps fill the column.)
			Ui.new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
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
		local _, pageH = measure(page)
		local btnH = math.clamp((pageH - 76) / 5 - 12 - 10, 30, 44)
		for i, r in ch.races do
			local rv = r.rival
			local nextOne = r.open and r.stars == 0
			local row = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0.2, -12), BackgroundColor3 = if nextOne then Ui.GILT else Ui.WHITE, BackgroundTransparency = if r.open then 0 else 0.4, Parent = rows }, { Ui.corner(14), Ui.stroke(2, if nextOne then Color3.fromHex("#ffb300") else Ui.EDGE) })
			Ui.text({ Text = if rv.boss then "👑" else tostring(i), TextSize = 22, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0, 34, 1, 0), TextColor3 = DARK, Parent = row })
			local pic = Thumb.new("Cars", rv.model, UDim2.new(0, 70, 1, -6), Color3.fromHex(rv.color))
			pic.Position = UDim2.fromOffset(40, 3)
			CarStand.put(pic, row, { aspect = 70 / math.max(20, (pageH - 76) / 5 - 18) })
			Ui.text({ Text = rv.name, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 116, 0, 4), Size = UDim2.new(1, -330, 0.5, 0), TextColor3 = Ui.INK, Parent = row })
			local skill = if rv.skill and data.SKILLS[rv.skill] then ` {data.SKILLS[rv.skill].icon}` else ""
			Ui.text({ Text = `{stars(r.stars)}   PI {rv.pi}{skill}`, Body = true, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 116, 0.5, -2), Size = UDim2.new(1, -330, 0.5, 0), TextColor3 = if rv.pi > myPi then Color3.fromHex("#c62828") else Ui.MUTED, Parent = row })
			if r.open then
				raceButton(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(190, btnH) }, rv.prize, function()
					start("campaign", { chapter = sel - 1, race = i - 1 }, { title = rv.name, rival = { model = rv.model, color = rv.color, pi = rv.pi }, prize = rv.prize, lines = { ch.name, `Race {i} of {#ch.races}` } })
				end, if r.stars > 0 then "garage" else "green")
			else
				Ui.text({ Name = "Lock", Text = "🔒", TextSize = 22, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.fromOffset(40, 40), Parent = row })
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
		-- Their car under what they say, or beside it on a phone's short banner.
		local pageW, pageH = measure(page)
		local bw, bh = pageW * 0.42 - 6, pageH * 0.62 - 6
		if bh >= 300 then
			local pic = Thumb.new("Cars", card.model, UDim2.new(0.62, 0, 0.5, 0), base)
			pic.AnchorPoint = Vector2.new(1, 1)
			pic.Position = UDim2.new(1, -20, 1, -40)
			CarStand.put(pic, banner, { aspect = bw * 0.62 / (bh * 0.5), fill = 0.82, slot = true })
		else
			local w = bw * 0.38 - 36
			local pic = Thumb.new("Cars", card.model, UDim2.fromOffset(w, bh - 90), base)
			pic.AnchorPoint = Vector2.new(1, 1)
			pic.Position = UDim2.new(1, -18, 1, -14)
			CarStand.put(pic, banner, { aspect = w / math.max(1, bh - 90), fill = 1, slot = true, within = { 999, w / 2 + 14 } })
		end
		Ui.text({ Text = `{v.icon} {v.name}{if def.night then "   🌙" else ""}   {distance.DIST[def.dist].label}`, Body = true, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 0, 18), Parent = banner })
		Ui.text({ Text = card.name, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 36), Stroke = 3, Shadow = 3, Parent = banner })
		local bubble = Ui.new("Frame", { Position = UDim2.fromOffset(14, 74), Size = UDim2.new(0.62, 0, 0, 44), BackgroundColor3 = Ui.WHITE, Parent = banner }, { Ui.corner(12), Ui.stroke(2, Ui.LINE) })
		Ui.text({ Text = def.line, Body = true, TextSize = 13, TextWrapped = true, TextColor3 = Ui.INK, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), Parent = bubble })
		local chips = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -10), Size = UDim2.new(1, -24, 0, 26), BackgroundTransparency = 1, Parent = banner }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local skill = if card.skill and data.SKILLS[card.skill] then data.SKILLS[card.skill].icon else nil
		for i, text in { flames(def.tier), `PI {card.pi}`, skill or "", if beaten then `✔ ×{card.wins}` else money(card.prize) } do
			if text ~= "" then
				local w = math.ceil(Ui.textWidth(text, 13)) + 18
				local c = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(w, 26), BackgroundColor3 = if i == 4 and beaten then Color3.fromHex("#2e7d32") else DARK, BackgroundTransparency = 0.2, Parent = chips }, { Ui.corner(9) })
				Ui.text({ Text = text, Body = true, TextSize = 13, Size = UDim2.fromScale(1, 1), TextColor3 = if i == 2 and card.pi > myPi then Color3.fromHex("#ff8a80") else Ui.WHITE, Parent = c })
			end
		end

		-- The prize: their colour on your car.
		local prize = Ui.new("Frame", { Name = "Prize", ClipsDescendants = true, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -66), Size = UDim2.new(1, 0, 0.38, -72), BackgroundColor3 = if beaten then Color3.fromHex("#e8f5e9") else Ui.WHITE, Parent = left }, { Ui.corner(16), Ui.stroke(2.5, if beaten then Color3.fromHex("#43a047") else Ui.EDGE) })
		local mine = if car then Thumb.car(car.model, UDim2.new(0.45, 0, 1, -8), { color = def.paint, finish = car.finish, stripe = car.stripe }, nil, car.mods) else Thumb.new("Cars", card.model, UDim2.new(0.45, 0, 1, -8), base)
		mine.Position = UDim2.fromOffset(14, 4)
		CarStand.put(mine, prize, { aspect = bw * 0.45 / math.max(20, pageH * 0.38 - 80) })
		Ui.text({ Text = if beaten then "✔" else "🔒", TextSize = 18, Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(24, 24), Parent = prize })
		Ui.text({ Text = paintName, TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.5, 0, 0.5, -30), Size = UDim2.new(0.5, -10, 0, 28), Parent = prize })
		local sw = Ui.new("Frame", { Position = UDim2.new(0.5, 0, 0.5, 4), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = base, Parent = prize }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
		Ui.text({ Text = if beaten then "Yours to paint" else "🎨 Win it", Body = true, TextSize = 14, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(1, 8, 0, 0), Size = UDim2.fromOffset(160, 22), Parent = sw })
		raceButton(left, { Name = "Go", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 52) }, card.prize, function()
			start("row", sel, { title = card.name, rival = { model = card.model, color = def.paint, pi = card.pi }, prize = card.prize, lines = { "Paint Rival" } })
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
			local head = Ui.new("Frame", { Size = UDim2.new(0, 92, 1, 0), BackgroundColor3 = if won == #inTier then Ui.GILT else Color3.fromHex("#eef3f8"), Parent = rowF }, { Ui.corner(12), Ui.stroke(2, Ui.EDGE) })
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
				local b = Ui.new("TextButton", { Name = r.id, Text = "", AutoButtonColor = false, ClipsDescendants = true, LayoutOrder = i, Size = UDim2.new(0.25, -5, 1, 0), BackgroundColor3 = Color3.fromHex(r.paint):Lerp(Ui.WHITE, 0.55), Parent = tiles }, {
					Ui.corner(12),
					Ui.stroke(if isSel then 3.5 else 2, if isSel then Color3.fromHex("#1e88e5") elseif r.id == nextUp then Color3.fromHex("#ffb300") else Ui.LINE),
				})
				local t = Thumb.new("Cars", c.model, UDim2.new(1, -8, 0.62, 0), Color3.fromHex(r.paint))
				t.Position = UDim2.fromOffset(4, 2)
				CarStand.put(t, b, { aspect = ((pageW * 0.58 - 106) / 4 - 13) / math.max(20, (pageH * 0.2 - 5) * 0.62) })
				Ui.text({ Text = r.icon, TextSize = 18, Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(24, 24), Parent = b })
				if done then
					local tick = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Color3.fromHex("#43a047"), Parent = b }, { Ui.round(), Ui.stroke(1.5, Ui.WHITE) })
					Ui.text({ Text = "✔", TextSize = 12, Size = UDim2.fromScale(1, 1), Parent = tick })
				end
				Ui.text({ Text = `PI {c.pi or r.pi}`, TextSize = 14, TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 16), Parent = b })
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
			Ui.text({ Text = text, Body = true, Weight = "heavy", TextSize = 13, Position = UDim2.fromOffset(0, 1), Size = UDim2.fromScale(1, 1), Shadow = 1, ShadowTransparency = 0.6, ShadowColor = Ui.BLACK, Parent = pc })
		end
		RaceFilm.park()
		content:ClearAllChildren()
		-- The car bar along the foot: not on the front page (its own Your car panel), the Ready card,
		-- My Cars or Tracks, nor on a page with its own (the Daily Run's loaner).
		local ownBar = (PAGES[which] ~= nil and PAGES[which].hideBar == true) or NO_BAR[which] == true
		barHolder.Visible = not ownBar
		content.Size = if ownBar then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 1, -86)
		-- (A little room under the header, as the lists have; every page starts at the same height.)
		local gap = if ownBar then 0 else 4
		local page = Ui.new("Frame", { Position = UDim2.fromOffset(0, gap), Size = UDim2.new(1, 0, 1, -gap), BackgroundTransparency = 1, Parent = content })
		-- Back (◀ in the header, left of the title): to the door this page was opened from.
		local head = overlay:FindFirstChild("Head", true) :: Frame?
		local oldBack = head and head:FindFirstChild("Back")
		if oldBack then
			oldBack:Destroy()
		end
		if title then
			title.Position = UDim2.new(0, if which == "hub" then 18 else 70, 0.6, -1.2)
		end
		if which ~= "hub" and head then
			local to = if which == "ready" and pending then pending.back else (PARENT[which] or "hub")
			local _, backFace = Ui.button({ Name = "Back", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(44, 42), Parent = head }, "garage", function()
				if which == "ready" then
					pending = nil
				end
				show(to)
			end, { radius = 12, stroke = 3, drop = 3 })
			Ui.text({ Text = "◀", TextSize = 20, Size = UDim2.fromScale(1, 1), Stroke = 2, Parent = backFace })
		end
		if drawn ~= nil and drawn ~= which then
			Motion.pop(page, 0.22, 0.96)
		end
		drawn = which
		if which == "quick" then
			quickPage(page)
		elseif which == "career" then
			careerPage(page)
		elseif which == "week" then
			weekPage(page)
		elseif which == "free" then
			freePage(page)
		elseif which == "tracks" then
			tracksPage(page)
		elseif which == "cars" then
			carsPage(page)
		elseif which == "ready" then
			readyPage(page)
		elseif which == "campaign" then
			campaignPage(page)
		elseif which == "chapter" then
			chapterPage(page)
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
		RaceFilm.drop()
	end)
	return overlay
end

-- Starts a race from outside the menu (the Crew ladder's ghost races); `back` is the race menu's
-- page to come back to. False when the server didn't start it.
function RaceMenu.start(ctx: any, mode: string, which: any, back: string): boolean
	return race(ctx, mode, which, back)
end

return RaceMenu
