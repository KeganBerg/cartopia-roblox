--!strict
-- Goals, as the web game's GoalsPanel (ui/Goals.tsx): tabs for the story goals (then endless
-- ones), daily and weekly tasks with their chest, the side quests and secrets under way, and the
-- running event's goals. Each row has its
-- icon, the goal, a progress bar with n/m, what it pays, and Go › (takes you there) or Collect.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local endless = require(Game.endless) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local Thumb = require(script.Parent.Thumb)
local Fly = require(script.Parent.Fly)
local Juice = require(script.Parent.Juice)
local Paint = require(ReplicatedStorage.Shared.Models.Paint)

local Goals = {}

local GREEN = Color3.fromHex("#43a047")
local PURPLE = Color3.fromHex("#7e57c2")
local ROW_H, GAP = 96, 10
local HEAD_H = 30
local WIDTH = 640
local lastTab: string? = nil

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

-- Countdowns as the web's left(): 45m, 3h 20m, 2d 4h.
local function left(ms: number): string
	local m = math.max(1, math.ceil(ms / 60000))
	if m >= 1440 then
		return `{m // 1440}d {(m % 1440) // 60}h`
	elseif m >= 60 then
		return `{m // 60}h {m % 60}m`
	end
	return `{m}m`
end

local function has(list: { any }?, v: any): boolean
	return list ~= nil and table.find(list, v) ~= nil
end

-- The garage on one of its tabs (paint, mods, tune), with the picked car (else the first) on it.
local function garage(ctx: any, s: any, tab: string, uid: string?)
	local pick: any = nil
	for _, c in s.cars do
		if c.uid == (uid or s.selectedCar) then
			pick = c
		end
	end
	pick = pick or s.cars[1]
	ctx.open("garage", if pick then { car = pick.uid, tab = tab } else nil)
end

-- Race menu tabs for the web's race tabs. The port has no Grand Prix or Pro Tour pages yet: their
-- tiles are on the front page.
local RACE_TAB = { daily = "daily", quick = "quick", campaign = "campaign", gp = "hub", road = "road", tour = "tour", event = "event", world = "world", cups = "cup", rivals = "rivals", tuner = "tuner" }
local function race(ctx: any, tab: string)
	ctx.open("race", RACE_TAB[tab] or "hub")
end

-- Closes the menu and warps (client/Popups/Warp), then the hint; just the hint if Warp can't go.
local function warpThen(ctx: any, to: string, name: string, hint: string)
	ctx.close()
	local Warp = require(script.Parent.Popups.Warp) :: any
	Warp.go(to, name)
	ctx.toast(hint)
end

-- Where a goal gets done, as goTo in ui/Goals.tsx.
local function goTo(ctx: any, stat: string, def: string?)
	local s = store.useGame.getState()
	local function firstOf(pred: (any) -> boolean): any?
		for _, b in s.buildings do
			if pred(b) then
				return b
			end
		end
		return nil
	end
	local function shopFor(id: string)
		local d = data.buildingDef(id)
		if d and s.coins < d.price then
			ctx.open("need", { res = "coins", missing = d.price - s.coins, what = d.name })
		else
			ctx.open("shop", id)
		end
	end
	if stat == "rusty" or stat == "searches" or stat == "rescued" then
		if firstOf(function(b) return b.def == "rescue" end) then
			ctx.open("rescue")
		else
			shopFor("rescue")
		end
	elseif stat == "spooky" then
		ctx.open("shop", "pumpkins")
	elseif stat == "owns" then
		shopFor(def or "")
	elseif stat == "built" then
		ctx.open("shop")
	elseif stat == "jobs" or stat == "coinsEarned" or stat == "level" then
		ctx.close()
		ctx.toast("Tap the flashing bubbles to run jobs and collect coins.")
	elseif stat == "roads" then
		ctx.open("edit", "road")
		ctx.toast("Drag on empty grass to lay road")
	elseif stat == "plots" then
		local price = data.plotPrice(#(s.land or {}) - #data.START_LAND)
		if s.coins < price then
			ctx.open("need", { res = "coins", missing = price - s.coins, what = "more land" })
		else
			ctx.open("edit", "land")
			ctx.toast("Tap a plot next to your town to buy it")
		end
	elseif stat == "carsBought" or stat == "carsOwned" then
		ctx.open("showroom")
	elseif stat == "painted" then
		garage(ctx, s, "paint")
	elseif stat == "modsBought" then
		garage(ctx, s, "mods")
	elseif stat == "power" then
		garage(ctx, s, "tune")
	elseif stat == "upgrades" or stat == "bldgLevel" then
		local b = firstOf(function(o)
			local d = data.buildingDef(o.def)
			return data.upgradable(d) and data.buildingLevel(o) < data.maxLevel(d)
		end)
		ctx.open(if b then "shop" else "garage", if b then "upgrades" else nil)
	elseif stat == "drivers" then
		local b = firstOf(function(o)
			if not data.takesDriver(data.buildingDef(o.def)) then
				return false
			end
			for _, c in s.cars do
				if c.uid == o.car then
					return false
				end
			end
			return true
		end)
		if b then
			ctx.open("upgrade", b.uid)
		else
			ctx.open("shop")
		end
	elseif stat == "arcadePlays" then
		local b = firstOf(function(o) return o.def == "arcade" end)
		if b then
			ctx.open("upgrade", b.uid)
		else
			ctx.open("shop", "arcade")
		end
	elseif stat == "serviced" or stat == "flatsFixed" then
		-- A car stuck with a flat or an empty tank: its fix-it sheet.
		for _, c in s.cars do
			if c.flat or c.lowFuel then
				ctx.open("flat", c.uid)
				return
			end
		end
		ctx.close()
		ctx.toast("Cars sometimes get flats or run dry on jobs. Run a few and watch for the 🛞 and ⛽ bubbles.")
	elseif stat == "cratesOpened" then
		ctx.open("crates")
	elseif stat == "dailyRuns" then
		race(ctx, "daily")
	elseif stat == "racesWon" or stat == "races" then
		race(ctx, "quick")
	elseif stat == "campaignWins" or stat == "stars" or stat == "chapters" then
		race(ctx, "campaign")
	elseif stat == "gpWins" then
		race(ctx, "gp")
	-- World quests (shared/WorldQuests): out in the shared world.
	elseif stat == "luckyRolls" then
		ctx.open("roll")
	elseif stat == "goldenKeys" then
		ctx.open("keys")
	elseif stat == "bossRaces" or stat == "bossWins" then
		ctx.open("race", "boss")
	-- Out in the world: Go warps you there in your car (on foot for the Hub), like a Warp menu row,
	-- then says what to do. (It only told you where to go until 2026-12-14, and from your town the
	-- stunt park or a START gate was a long way to find.)
	elseif stat == "trialsDone" then
		warpThen(ctx, "place:trial", "the Downtown Half Mile", "⏱ Stop in the start box to race other drivers, or the clock if nobody comes.")
	elseif stat == "bigStunts" then
		warpThen(ctx, "place:stuntpark", "the Stunt Park", "🛹 Chain jumps, flips and drifts for 2,500+ points. Start with the Kicker ahead!")
	elseif stat == "soccerGoals" then
		warpThen(ctx, "place:soccer", "Car Soccer", "⚽ Drive onto a side's pad by a gate to join a match, then knock the ball in.")
	elseif stat == "taxiFares" then
		warpThen(ctx, "place:taxi", "Sal's Cabs", "🚕 Walk up to the TAXI sign by the hotel and start a shift.")
	elseif stat == "deliveries" then
		warpThen(ctx, "place:parcel", "Velora Parcel Co.", "📦 Walk up to the PARCEL sign outside the post office and start a shift.")
	elseif stat == "fishCaught" or stat == "fishRare" then
		-- (Old Pete's free rod first, if they don't have one yet.)
		local Rules = require(ReplicatedStorage.Shared.Fishing) :: any
		local rec = Rules.decode(Players.LocalPlayer:GetAttribute("Fish"))
		local hasRod = rec ~= nil and rec.rods.starter == true
		warpThen(ctx, "place:fishing", "Lakeside Fishing", if hasRod then "🎣 Stand on a glowing ring and press Fish!" else "🎣 Get a free rod from Old Pete, then stand on a glowing ring and press Fish!")
	elseif stat == "bizCoins" or stat == "supplyRuns" then
		-- (Your businesses: the menu's GO walks you to one.)
		ctx.open("business")
	elseif stat == "hubEvents" then
		warpThen(ctx, "hub", "the Hub", "🎉 Hub events every hour: Car Meet at :00, Grand Prix at :20, Snowball Fight at :40.")
	else
		ctx.open("race")
	end
end

-- (The Events menu's Go takes players to the same places: client/Panels/Events.)
Goals.goTo = goTo
Goals.warpThen = warpThen

-- Endless goals go where the same story stat goes, as goToEndless.
local ENDLESS_GO = {
	jobs = "jobs", coins = "coinsEarned", races = "races", wins = "racesWon", campaign = "campaignWins", search = "searches", service = "serviced",
	upgrades = "upgrades", mods = "modsBought", paint = "painted", gp = "gpWins", stars = "stars", build = "owns", cars = "carsOwned", land = "plots",
	drivers = "drivers", level = "level", restore = "rescued", flats = "flatsFixed", power = "power", arcade = "arcadePlays", crates = "cratesOpened",
}
-- Kinds played from a Race menu tab.
local ENDLESS_TAB = { dailyRun = "daily", trophies = "road", proTour = "tour", worldTour = "world", cups = "cups", paintRival = "rivals", tuner = "tuner" }
local function goToEndless(ctx: any, g: any)
	local s = store.useGame.getState()
	if g.kind == "bldgUp" then
		-- The lowest-level one of that building, so the upgrade counts.
		local best: any = nil
		for _, b in s.buildings do
			if b.def == g.def and (best == nil or data.buildingLevel(b) < data.buildingLevel(best)) then
				best = b
			end
		end
		if best then
			ctx.open("upgrade", best.uid)
		else
			ctx.open("shop", g.def)
		end
	elseif g.kind == "carUp" then
		garage(ctx, s, "tune", g.def)
	elseif ENDLESS_TAB[g.kind] then
		race(ctx, ENDLESS_TAB[g.kind])
	else
		goTo(ctx, ENDLESS_GO[g.kind] or "races", g.def)
	end
end

-- The goal the HUD's tracker shows, as GoalTracker: one ready to collect first (endless ones only
-- while not capped for the day), else the first still to do. go(ctx) takes you to it.
function Goals.tracked(s: any): any?
	local rows = {}
	for _, g in store.activeGoals(s) do
		table.insert(rows, { icon = g.icon, text = g.text, have = store.statValue(s, g.stat, g.def), target = g.target, ready = true, go = function(ctx)
			goTo(ctx, g.stat, g.def)
		end })
	end
	local capped = endless.endlessCapped(s.endless, now())
	for _, g in store.activeEndless(s) do
		local kind = endless.KINDS[g.kind]
		table.insert(rows, { icon = if kind then kind.icon else "♾", text = endless.endlessText(g, s.cars), have = endless.endlessHave(store.endlessTown(s), g), target = g.n, ready = not capped, go = function(ctx)
			goToEndless(ctx, g)
		end })
	end
	for _, r in rows do
		if r.ready and r.have >= r.target then
			return r
		end
	end
	for _, r in rows do
		if r.have < r.target then
			return r
		end
	end
	return rows[1]
end

-- The building or car an endless goal is about, drawn in its icon box (EndlessIcon).
local function endlessThumb(s: any, g: any): ((Frame) -> ())?
	if (g.kind == "build" or g.kind == "bldgUp") and g.def then
		return function(box: Frame)
			Thumb.new("Buildings", g.def, UDim2.fromScale(1, 1)).Parent = box
		end
	elseif g.kind == "carUp" then
		for _, c in s.cars do
			if c.uid == g.def then
				return function(box: Frame)
					Thumb.car(c.model, UDim2.fromScale(1, 1), Paint.jobOf(c), nil, nil, nil, nil, c.skin).Parent = box
				end
			end
		end
	end
	return nil
end

-- A row of rewards, big and bold: coin and count, gems, parts, then XP and stars on purple chips.
local function reward(parent: Instance, pos: UDim2, r: { coins: number, xp: number?, bucks: number?, parts: number?, stars: number? })
	local line = Ui.new("Frame", { Name = "Pay", BackgroundTransparency = 1, Position = pos, Size = UDim2.new(1, 0, 0, 26), Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local n = 0
	local function word(text: string, gap: number?)
		n += 1
		local l = Ui.text({ Text = text, TextSize = 20, TextColor3 = Ui.INK, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = n, Parent = line })
		if gap then
			Ui.pad(l, 0, gap)
		end
	end
	local function icon(text: string)
		n += 1
		Ui.text({ Text = text, TextSize = 20, Size = UDim2.fromOffset(24, 26), LayoutOrder = n, Parent = line })
	end
	local function chip(text: string)
		n += 1
		local c = Ui.new("Frame", { Name = "Chip", BackgroundColor3 = PURPLE, Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = n, Parent = line }, {
			Ui.round(),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }),
		})
		Ui.text({ Text = text, TextSize = 16, Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, Parent = c })
	end
	n += 1
	local coin = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 24), LayoutOrder = n, Parent = line })
	Icons.draw("coin", coin, 24)
	word(Ui.commas(r.coins), 6)
	if (r.bucks or 0) > 0 then
		icon("💎")
		word(tostring(r.bucks), 6)
	end
	if (r.parts or 0) > 0 then
		icon("⚙️")
		word(tostring(r.parts), 6)
	end
	if (r.xp or 0) > 0 then
		chip(`+{Ui.commas(r.xp :: number)} XP`)
	end
	if (r.stars or 0) > 0 then
		chip(`+{r.stars} ⭐`)
	end
end

-- A thin rounded bar with a green fill.
local function bar(parent: Instance, props: { [string]: any }, pct: number, back: string, label: string?)
	local b = Ui.new("Frame", { Name = "Bar", BackgroundColor3 = Color3.fromHex(back), BorderSizePixel = 0, ClipsDescendants = true, Parent = parent }, { Ui.round() })
	for k, v in props do
		(b :: any)[k] = v
	end
	Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(pct, 0, 1), 1), BackgroundColor3 = GREEN, BorderSizePixel = 0, Visible = pct > 0, Parent = b }, { Ui.round(), Ui.gradient("#7ccf5a", "#3f9a2e") }), b.Size.Y.Offset)
	-- A chunky bar carries its count inside, in white with a dark edge.
	if label then
		Ui.text({ Name = "Count", Text = label, TextSize = 14, Size = UDim2.fromScale(1, 1), ZIndex = 2, Stroke = 2, StrokeColor = Color3.fromHex("#29414f"), Parent = b })
	end
	return b
end

type RowOpts = { icon: string, thumb: ((Frame) -> ())?, text: string, have: number, target: number, done: boolean, claimed: boolean?, wait: string?, onGo: () -> (), onClaim: () -> (), pay: any }
local function row(ctx: any, list: Instance, order: number, o: RowOpts)
	-- The card sits on the web's 0 2px 0 edge.
	-- A raised block: a 4px side in a deeper shade than the outline.
	local edge = if o.done and not o.claimed then GREEN else Color3.fromHex("#a9bfdd")
	local shadow, r = Ui.shadowed({ Name = "Goal", LayoutOrder = order, Size = UDim2.new(1, 0, 0, ROW_H + 4), Parent = list }, {
		radius = 16,
		stroke = 2,
		drop = 0,
		color = if o.done and not o.claimed then Color3.fromHex("#f1f8e9") else Ui.WHITE,
		strokeColor = edge,
	})
	shadow.BackgroundColor3 = edge
	shadow.BackgroundTransparency = if o.claimed then 0.45 else 0
	local ss = shadow:FindFirstChildOfClass("UIStroke")
	if ss then
		ss.Color = edge
		ss.Transparency = shadow.BackgroundTransparency
	end
	r.Size = UDim2.new(1, 0, 1, -4)
	r.BackgroundTransparency = if o.claimed then 0.45 else 0
	-- A building or car shows the real thing in a wider box (.goal-thumb); the rest a big emoji.
	local iconW, iconH = if o.thumb then 84 else 72, 72
	local icon = Ui.new("Frame", { Name = "Icon", Position = UDim2.new(0, 10, 0.5, -iconH / 2 - 2), Size = UDim2.fromOffset(iconW, iconH), BackgroundColor3 = if o.done then Color3.fromHex("#c5e7a8") else Color3.fromHex("#dbe8fa"), ClipsDescendants = o.thumb ~= nil, Parent = r }, {
		Ui.corner(16),
	})
	if o.thumb then
		o.thumb(icon)
	else
		Ui.text({ Text = o.icon, TextSize = 40, Size = UDim2.fromScale(1, 1), Parent = icon })
	end
	local left = 10 + iconW + 14
	local main = Ui.new("TextButton", { Name = "Main", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(left, 8), Size = UDim2.new(1, -left - 122, 1, -16), Parent = r })
	main.Activated:Connect(function()
		if not o.done then
			o.onGo()
		end
	end)
	Ui.text({ Text = o.text, Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 24), Parent = main })
	local have = math.min(o.have, o.target)
	-- (22 tall for its 14px count: room above and below the letters' outline; 4 from the words
	-- above and the reward below.)
	bar(main, { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 22) }, have / math.max(1, o.target), "#c9d6e6", `{Ui.commas(have)}/{Ui.commas(o.target)}`)
	reward(main, UDim2.fromOffset(0, 54), o.pay)
	local at = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(96, 48), Parent = r }
	if o.claimed then
		Ui.text({ Text = "✔", TextSize = 34, TextColor3 = GREEN, AnchorPoint = at.AnchorPoint, Position = at.Position, Size = at.Size, Parent = r })
	elseif o.done and o.wait then
		Ui.buy(at, `🔒 {o.wait}`, "grey", nil, 17)
	elseif o.done then
		local button: GuiObject
		_, button = Ui.buy(at, "Collect", "green", function()
			-- The reward flies off the button into the HUD's counters, with a sparkle and a pop of paper.
			Fly.from(ctx, button, o.pay)
			Juice.sparkles(button, { count = 6 })
			local at = Juice.centerOf(button)
			if at then
				Juice.confetti(at, { count = 16, power = 0.5, spread = 1.4 })
			end
			o.onClaim()
		end, 20)
	else
		Ui.buy(at, "Go", "garage", o.onGo, 22)
	end
end

-- "Story 3/59" (or a task timer) with its bar, over the rows.
local function head(list: Instance, order: number, text: string, pct: number?)
	local h = Ui.new("Frame", { Name = "Head", LayoutOrder = order, Size = UDim2.new(1, 0, 0, HEAD_H), BackgroundTransparency = 1, Parent = list })
	local l = Ui.text({ Text = text, TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(0, HEAD_H), AutomaticSize = Enum.AutomaticSize.X, Parent = h })
	if pct then
		-- The bar fills the rest of the line, as the web's flex: 1.
		local w = math.max(90, math.ceil(Ui.textWidth(text, 22)) + 16)
		bar(h, { Position = UDim2.new(0, w, 0.5, -9), Size = UDim2.new(1, -w - 2, 0, 18) }, pct, "#c9d6e6")
	end
	return l
end

-- ♾ n and pips toward the next parts (5th) and gems (10th) bonus. Once the story is done it heads
-- the tab instead (storyDone: a bigger line with a 📖 ✔ chip in front).
local function endlessHead(list: Instance, order: number, s: any, storyDone: number?)
	local done = if s.endless then s.endless.n or 0 else 0
	local pay = endless.ENDLESS_PAY
	local at = done % pay.bucksEvery
	local h = Ui.new("Frame", { Name = "Endless", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = list })
	local x = 2
	if storyDone then
		local chip = Ui.new("Frame", { Name = "StoryDone", Position = UDim2.new(0, x, 0.5, -14), Size = UDim2.fromOffset(64, 28), BackgroundColor3 = GREEN, Parent = h }, { Ui.round() })
		Ui.text({ Text = "📖 ✔", TextSize = 17, Size = UDim2.fromScale(1, 1), Parent = chip })
		x += 64 + 10
	end
	local count = `♾ {Ui.commas(done)}`
	local size = 22
	local w = math.ceil(Ui.textWidth(count, size)) + 4
	Ui.text({ Text = count, TextSize = size, TextColor3 = Color3.fromHex("#5e35b1"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(w, 32), Parent = h })
	x += w + 10
	local pips = Ui.new("Frame", { Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 2, 1, 0), BackgroundTransparency = 1, Parent = h }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i = 1, pay.bucksEvery do
		local mark = if i % pay.bucksEvery == 0 then "💎" elseif i % pay.partsEvery == 0 then "⚙" else nil
		local on = i <= at
		local p = Ui.new("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(if mark then 30 else 14, if mark then 30 else 14),
			BackgroundColor3 = Color3.fromHex(if on then (if mark then "#b39ddb" else "#7e57c2") else "#c9d6e6"),
			Parent = pips,
		}, { Ui.round() })
		if mark then
			Ui.new("UIFlexItem", { FlexMode = Enum.UIFlexMode.None, Parent = p })
			Ui.text({ Text = mark, TextSize = 17, Size = UDim2.fromScale(1, 1), Parent = p })
		end
	end
end

local function storyTab(ctx: any, list: Instance, s: any): number
	local story = {}
	for _, g in data.GOALS do
		if not g.event then
			table.insert(story, g)
		end
	end
	local claimed = 0
	for _, g in story do
		if has(s.claimedGoals, g.id) then
			claimed += 1
		end
	end
	local total = #story
	local h = 0
	local order = 0
	local function add(height: number)
		order += 1
		h += height + GAP
	end
	if claimed >= total then
		-- The story's full bar says nothing new: a ✔ chip joins the endless line instead.
		add(32)
		endlessHead(list, order, s, total)
	else
		add(HEAD_H)
		head(list, order, `Story {claimed}/{total}`, claimed / math.max(1, total))
	end
	for _, g in store.activeGoals(s) do
		add(ROW_H + 4)
		row(ctx, list, order, {
			icon = g.icon,
			text = g.text,
			have = store.statValue(s, g.stat, g.def),
			target = g.target,
			done = store.goalDone(s, g),
			onGo = function()
				goTo(ctx, g.stat, g.def)
			end,
			onClaim = function()
				Remote.act("claimGoal", g.id)
			end,
			pay = { coins = g.coins, xp = data.xpGain(s.level, g.xp or 0), bucks = g.bucks },
		})
	end
	local active = store.activeEndless(s)
	if claimed < total and #active > 0 then
		add(32)
		endlessHead(list, order, s)
	end
	local t = now()
	local capped = endless.endlessCapped(s.endless, t)
	local pay = endless.endlessPay((if s.endless then s.endless.n or 0 else 0) + 1, s.level)
	local xp = endless.endlessXp(s.level)
	for _, g in active do
		local kind = endless.KINDS[g.kind]
		add(ROW_H + 4)
		row(ctx, list, order, {
			icon = if kind then kind.icon else "♾",
			thumb = endlessThumb(s, g),
			text = endless.endlessText(g, s.cars),
			have = endless.endlessHave(store.endlessTown(s), g),
			target = g.n,
			done = store.endlessReady(s, g),
			wait = if capped then left(data.msToNextDay(t)) else nil,
			onGo = function()
				goToEndless(ctx, g)
			end,
			onClaim = function()
				Remote.act("claimEndless", g.k)
			end,
			pay = { coins = pay.coins, xp = xp, parts = pay.parts, bucks = pay.bucks },
		})
	end
	return h
end

local function tasksTab(ctx: any, list: Instance, s: any, period: string): number
	local t = now()
	local slots = store.periodSlots(s.quests, period)
	local done = store.periodDone(s.quests, period)
	local qp = data.QUEST_PAY[period]
	local pay = data.payAt(qp.task, s.level)
	local chestPay = data.payAt(qp.chest, s.level)
	local opened = store.chestOpened(s.quests, period)
	local ready = #done >= data.TASKS_PER_PERIOD and not opened
	local daily = period == "daily"
	local h = 0
	local order = 1
	head(list, order, `⏱ {left(if daily then data.msToNextDay(t) else data.msToNextWeek(t))}`)
	h += HEAD_H + GAP
	for _, slot in slots do
		local d = store.taskDef(period, slot.id)
		if not d then
			continue
		end
		local have = store.taskProgress(s, period, slot)
		order += 1
		h += ROW_H + 4 + GAP
		row(ctx, list, order, {
			icon = d.icon,
			text = store.taskText(period, slot),
			have = have,
			target = slot.n,
			done = have >= slot.n,
			claimed = has(done, slot.id),
			onGo = function()
				goTo(ctx, d.stat)
			end,
			onClaim = function()
				Remote.act("claimTask", period, slot.id)
			end,
			pay = { coins = pay.coins, xp = data.xpGain(s.level, pay.xp), stars = if daily then data.SEASON_STARS.dailyTask else data.SEASON_STARS.weeklyTask },
		})
	end
	-- The chest: opens once every task in the period is done.
	order += 1
	local CHEST_H = 122
	h += 2 + CHEST_H + GAP
	local c = Ui.new("Frame", {
		Name = "Chest",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, CHEST_H),
		BackgroundColor3 = Color3.fromHex(if ready then "#ffe07a" else "#ffffff"),
		BackgroundTransparency = if opened then 0.45 else 0,
		Parent = list,
	}, { Ui.corner(16), Ui.stroke(if ready then 3 else 2, Color3.fromHex(if ready then "#ffb300" else "#a9bfdd")) })
	if ready then
		Fly.glow(c, 12)
	end
	local box = Ui.new("Frame", { Name = "Icon", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(72, 72), BackgroundColor3 = Color3.fromHex(if ready then "#ffe08a" else "#dbe8fa"), Parent = c }, { Ui.corner(16) })
	Ui.text({ Text = if opened then "📭" elseif daily then "🎁" else "💎", TextSize = 42, Size = UDim2.fromScale(1, 1), Parent = box })
	Ui.text({ Text = if daily then "Daily chest" else "Weekly chest", TextSize = 21, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 14), Size = UDim2.new(1, -210, 0, 26), Parent = c })
	local pips = Ui.new("Frame", { Position = UDim2.fromOffset(96, 50), Size = UDim2.new(1, -210, 0, 14), BackgroundTransparency = 1, Parent = c }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 5) }),
	})
	for i = 1, data.TASKS_PER_PERIOD do
		Ui.new("Frame", { Size = UDim2.fromOffset(30, 14), BackgroundColor3 = Color3.fromHex(if i <= #done then "#ffb300" else "#c9d6e6"), Parent = pips }, { Ui.round() })
	end
	reward(c, UDim2.fromOffset(14, 88), {
		coins = chestPay.coins,
		xp = data.chestXp(period, s.level),
		bucks = qp.chest.bucks,
		parts = qp.chest.parts,
		stars = if daily then data.SEASON_STARS.dailyChest else data.SEASON_STARS.weeklyChest,
	})
	local at = { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 14), Size = UDim2.fromOffset(96, 48), Parent = c }
	if opened then
		Ui.text({ Text = "✔", TextSize = 34, TextColor3 = GREEN, AnchorPoint = at.AnchorPoint, Position = at.Position, Size = at.Size, Parent = c })
	elseif ready then
		local button: GuiObject
		_, button = Ui.buy(at, "Open", "green", function()
			Fly.from(ctx, button, { coins = chestPay.coins, xp = data.chestXp(period, s.level), bucks = qp.chest.bucks, parts = qp.chest.parts })
			Juice.sparkles(button, { count = 8 })
			local at = Juice.centerOf(button)
			if at then
				Juice.confetti(at, { count = 28, power = 0.7, spread = 1.4 })
			end
			Remote.act("claimChest", period)
		end, 20)
	else
		Ui.buy(at, "🔒", "grey", nil, 22)
	end
	return h
end

-- The side quests, story missions and secrets you've started (the maps' own list, client/Popups/Warp):
-- what each asks for now, and GUIDE ME, the arrow along the roads to it (client/GuideMe). They
-- were only to be found on the map. A tap on the row opens the map there.
local function questsTab(ctx: any, list: Instance, again: () -> ()): number
	local Warp = require(script.Parent.Popups.Warp) :: any
	local GuideMe = require(script.Parent.GuideMe) :: any
	local Card = require(script.Parent.Popups.ClueCard) :: any
	local Quests = require(ReplicatedStorage.Shared.SideQuests) :: any
	local progress = Quests.decode(Players.LocalPlayer:GetAttribute("SideQuests") :: string?)
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local px, pz = 0, 0
	if root then
		px, pz = root.CFrame.Position.X, root.CFrame.Position.Z
	end
	-- One row a quest: the nearest of the spots it has to search, with how many there are.
	local rows: { any } = {}
	local byQuest: { [string]: any } = {}
	for _, h in Warp.hints() do
		local started = h.icon == "🔍" or h.icon == "📜" or (h.icon == "⭐" and (progress[h.quest] or 0) > 0)
		if not started then
			continue
		end
		local d = math.sqrt((h.x - px) ^ 2 + (h.z - pz) ^ 2)
		local key = h.quest or h.id
		local r = byQuest[key]
		if not r then
			r = { h = h, d = d, n = 0, guided = false }
			byQuest[key] = r
			table.insert(rows, r)
		end
		r.n += 1
		-- (The spot they're being guided to stays the row's.)
		local on = GuideMe.id() == h.id
		if on or (d < r.d and not r.guided) then
			r.h, r.d, r.guided = h, d, on
		end
	end
	table.sort(rows, function(a, b)
		if a.guided ~= b.guided then
			return a.guided
		end
		return a.d < b.d
	end)
	local width = Ui.panelWidth(ctx.gui, WIDTH)
	if #rows == 0 then
		local H = 250
		local none = Ui.new("Frame", { Name = "NoQuests", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, H), BackgroundTransparency = 1, Parent = list })
		local pic = Ui.new("Frame", { Name = "Pic", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(92, 92), BackgroundColor3 = Color3.fromHex("#ffcf3a"), Parent = none }, { Ui.corner(24), Ui.stroke(3, Ui.LINE), Ui.gradient("#ffe37a", "#ffb52e") })
		Ui.glyph(pic, "❗", 54)
		Ui.text({ Name = "Title", Text = "Find a ❗ on the map", TextSize = 24, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 120), Size = UDim2.new(1, 0, 0, 32), Parent = none })
		Ui.buy({ Name = "OpenMap", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 168), Size = UDim2.fromOffset(190, 54), Parent = none }, "Open map", "green", function()
			ctx.close()
			Warp.map()
		end, 24)
		return H + GAP
	end
	local h = 0
	local BTN = 118
	for i, q in rows do
		local hint = q.h
		local left = 10 + 72 + 14
		local room = width - 28 - left - BTN - 36
		local name = if q.n > 1 and Quests.byId[hint.quest] then Quests.byId[hint.quest].name else hint.name
		-- (Two lines at most: the map's card, a tap away, has a long clue in full.)
		local text = Ui.translate(hint.text)
		while Card.textHeight(text, 17, room) > 2 * 21 do
			local shorter = string.match(text, "^(.*%S)%s+%S+$")
			if not shorter then
				break
			end
			text = string.gsub(shorter, "[%.,:;]+$", "") .. "..."
		end
		local textH = math.min(2 * 21, Card.textHeight(text, 17, room))
		local tall = ROW_H + 4
		h += tall + GAP
		local guiding = GuideMe.id() == hint.id
		local shadow, r = Ui.shadowed({ Name = "Quest", LayoutOrder = i, Size = UDim2.new(1, 0, 0, tall), Parent = list }, {
			radius = 16,
			stroke = 2,
			drop = 0,
			color = Ui.WHITE,
			strokeColor = Color3.fromHex(if guiding then "#7e57c2" else "#a9bfdd"),
		})
		local edge = Color3.fromHex(if guiding then "#7e57c2" else "#a9bfdd")
		shadow.BackgroundColor3 = edge
		shadow.BackgroundTransparency = 0
		local ss = shadow:FindFirstChildOfClass("UIStroke")
		if ss then
			ss.Color = edge
			ss.Transparency = 0
		end
		r.Size = UDim2.new(1, 0, 1, -4)
		local icon = Ui.new("Frame", { Name = "Icon", Position = UDim2.new(0, 10, 0.5, -36), Size = UDim2.fromOffset(72, 72), BackgroundColor3 = if hint.icon == "⭐" then Ui.GILT else Color3.fromHex(if hint.icon == "🔍" then "#e3d9fb" else "#dbe8fa"), Parent = r }, { Ui.corner(16) })
		Ui.glyph(icon, hint.icon, 40)
		if q.n > 1 then
			local badge, words = Ui.badge(icon, PURPLE)
			badge.Visible = true
			Ui.setText(words, tostring(q.n))
		end
		local main = Ui.new("TextButton", { Name = "Main", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - BTN - 36, 1, 0), Parent = r })
		main:SetAttribute("NoMotion", true)
		local top = math.floor((tall - 4 - (26 + 4 + textH)) / 2)
		Ui.text({ Name = "Name", Text = name, TextSize = Ui.fitSize(name, 20, room, 14), TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, 26), Parent = main })
		Ui.text({ Name = "Next", Text = text, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Color3.fromHex("#37506a"), TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(0, top + 30), Size = UDim2.new(1, 0, 0, textH), Parent = main })
		local function onMap()
			ctx.close()
			Warp.map({ region = hint.region, pick = hint.id })
		end
		main.Activated:Connect(onMap)
		local at = { Name = "Act", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(BTN, 48), Parent = r }
		if guiding then
			Ui.buy(at, "Stop guide", "broke", function()
				GuideMe.stop()
				again()
			end, 17)
		elseif GuideMe.can(hint) then
			Ui.buy(at, "Guide me", "green", function()
				ctx.close()
				GuideMe.go(hint)
			end, 19)
		else
			Ui.buy(at, "Map", "garage", onMap, 20)
		end
	end
	return h
end

local function eventTab(ctx: any, list: Instance, s: any): number
	local t = now()
	local e = data.activeEvent(t)
	if not e then
		head(list, 1, "No event right now")
		return HEAD_H + GAP
	end
	head(list, 1, `{e.icon} {e.name}  ⏱ {left(data.eventEndsAt(e, t) - t)}`)
	local h = HEAD_H + GAP
	for i, g in store.eventGoals(t) do
		local locked = s.level < (g.level or 1)
		h += ROW_H + 4 + GAP
		row(ctx, list, i + 1, {
			icon = g.icon,
			text = if locked then `{g.text} (level {g.level})` else g.text,
			have = store.statValue(s, g.stat, g.def),
			target = g.target,
			done = not locked and store.goalDone(s, g),
			claimed = has(s.claimedGoals, g.id),
			onGo = function()
				goTo(ctx, g.stat, g.def)
			end,
			onClaim = function()
				Remote.act("claimGoal", g.id)
			end,
			pay = { coins = g.coins, xp = data.xpGain(s.level, g.xp or 0), bucks = g.bucks },
		})
	end
	return h
end

-- Red counts on the tabs: things ready to collect there.
local function dots(s: any): { [string]: number }
	local out = {}
	local story = 0
	for _, g in store.activeGoals(s) do
		if store.goalDone(s, g) then
			story += 1
		end
	end
	if not endless.endlessCapped(s.endless, now()) then
		for _, g in store.activeEndless(s) do
			if store.endlessReady(s, g) then
				story += 1
			end
		end
	end
	out.story = story
	for _, p in { "daily", "weekly" } do
		local done = store.periodDone(s.quests, p)
		local c = 0
		for _, t in store.periodSlots(s.quests, p) do
			if not has(done, t.id) and store.taskProgress(s, p, t) >= t.n then
				c += 1
			end
		end
		if #done >= data.TASKS_PER_PERIOD and not store.chestOpened(s.quests, p) then
			c += 1
		end
		out[p] = c
	end
	local ev = 0
	for _, g in store.eventGoals(now()) do
		if store.goalOpen(s, g) and store.goalDone(s, g) then
			ev += 1
		end
	end
	out.event = ev
	return out
end

-- tab: open on this tab ("daily", from Daily Rewards' TODAY row), else the first with something
-- to collect.
function Goals.open(ctx: any, want: string?): Instance
	local overlay, sheet, body = Ui.panel(ctx.gui, "Goals", { width = WIDTH, onClose = ctx.close, bodyTop = 0 })
	local limit = (sheet.Parent :: Instance):FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
	local s = store.useGame.getState()
	local ev = data.activeEvent(now())
	local items = { { id = "story", label = "📋 Goals" }, { id = "daily", label = "☀️ Daily" }, { id = "weekly", label = "📅 Weekly" }, { id = "quests", label = "📜 Quests" } }
	if ev then
		table.insert(items, { id = "event", label = `{ev.icon} Event` })
	end
	-- Opens on the first tab with something to collect, else where it was left.
	local d = dots(s)
	local tab = if d.story > 0 then "story" elseif d.event > 0 and ev then "event" elseif d.daily > 0 then "daily" elseif d.weekly > 0 then "weekly" else (lastTab or "story")
	if want == "story" or want == "daily" or want == "weekly" or want == "quests" or (want == "event" and ev) then
		tab = want :: string
	end
	if tab == "event" and not ev then
		tab = "story"
	end

	local list = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(-6, 70), Size = UDim2.new(1, 12, 1, -70), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 4), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local row: ScrollingFrame
	local function badges(st: any)
		local counts = dots(st)
		for _, it in items do
			local face = (row :: any)[it.id].Face :: Frame
			local dot = face:FindFirstChild("Dot") :: Frame?
			local c = counts[it.id] or 0
			if c > 0 and not dot then
				dot = Ui.badge(face, nil, nil, "Dot")
			end
			if dot then
				dot.Visible = c > 0
				Ui.setText(dot:FindFirstChildOfClass("TextLabel") :: TextLabel, tostring(c))
			end
		end
	end
	local function show(): ()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local st = store.useGame.getState()
		local h = if tab == "story" then storyTab(ctx, list, st) elseif tab == "event" then eventTab(ctx, list, st) elseif tab == "quests" then questsTab(ctx, list, show) else tasksTab(ctx, list, st, tab)
		-- The sheet hugs its rows, as the web's panel, up to the screen's height.
		limit.MaxSize = Vector2.new(limit.MaxSize.X, 61 + 70 + h + 18)
		badges(st)
	end
	row = Ui.tabs(body, items, tab, function(id)
		tab = id
		lastTab = id
		show()
	end, { position = UDim2.fromOffset(-14, 0), size = UDim2.new(1, 28, 0, 60), textSize = 18 })
	show()
	local conn = Remote.changed:Connect(show)
	-- (The next step of a quest comes as an attribute, not with the town.)
	local questConn = Players.LocalPlayer:GetAttributeChangedSignal("SideQuests"):Connect(function()
		if tab == "quests" then
			show()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
		questConn:Disconnect()
	end)
	-- The countdowns (new tasks in, 🔒 wait, the event's end) keep moving while it's open.
	task.spawn(function()
		while overlay.Parent do
			task.wait(30)
			if overlay.Parent then
				show()
			end
		end
	end)
	return overlay
end

return Goals
