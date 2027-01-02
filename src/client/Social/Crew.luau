--!strict
-- The Social menu's Crew tab (the web game's crew screens, ui/Social.tsx, redrawn for Roblox in
-- Kegan's bold style, 2026-12-14). Without a crew: why to join, the crews to join (search by name
-- or tag), the invites waiting, and "Start a crew" (a Crew House and 2,000 coins; joining needs neither). In one: the crew's banner, then four
-- big tabs, each with a badge for what waits there:
--   HOME     the weekly crew goal and what adds to it, the week's missions, the crew's level and
--            what it opens next, the war score with one button to it, crew
--            luck, crew chat and the crew's news (server/CrewNews)
--   WAR      the score, ONE "your next race" card with the RACE button, what winning pays and
--            their racers to pick from, then the war log
--   CHESTS   every chest ready to open, the crew chest's progress, the war chest track
--   DRIVERS  join requests and the drivers (GO visits their town), the crew ladder, part requests,
--            and INVITE: drivers here and Roblox friends to ask in (Crews.invite)
-- The ⚙️ on the banner has the crew's settings (Leader and Co-Leaders) and Leave (server/Crews).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local data = require(Game.data) :: any
local store = require(Game.store) :: any
local Ui = require(script.Parent.Parent.Ui)
local Icons = require(script.Parent.Parent.Icons)
local Remote = require(script.Parent.Parent.Remote)
local RaceMenu = require(script.Parent.Parent.RaceMenu)
local Thumb = require(script.Parent.Parent.Thumb)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Juice = require(script.Parent.Parent.Juice)
local HQ = require(script.Parent.HQ)
local Duel = require(script.Parent.Duel)
local Banner = require(script.Parent.Banner)
local CrewLevels = require(ReplicatedStorage.Shared.CrewLevels) :: any
local CrewMissions = require(ReplicatedStorage.Shared.CrewMissions) :: any
local CrewEmblems = require(ReplicatedStorage.Shared.CrewEmblems) :: any

local Crew = {}

local RANKS = {
	leader = { icon = "👑", label = "Leader", order = 0, color = "#ffd54f" },
	co_leader = { icon = "🎖️", label = "Co-Leader", order = 1, color = "#90caf9" },
	member = { icon = "🛡️", label = "Member", order = 2, color = "#dbe5f2" },
}
local MODES = {
	{ id = "open", label = "🔓 OPEN" },
	{ id = "request", label = "✋ ASK FIRST" },
	{ id = "closed", label = "🔒 CLOSED" },
}

local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
local GOLD = Color3.fromHex("#ffca28")
local TRACK = Color3.fromHex("#dbe5f2")
local CHIP = Color3.fromHex("#eef4fc")
local DIM = Color3.fromHex("#c3cfdf")

local function hex(h: string): Color3
	local ok, c = pcall(Color3.fromHex, h)
	return if ok then c else Color3.fromHex("#ff7043")
end

-- The crew's badge: its emblem on a circle of its colour.
function Crew.crest(parent: Instance, c: any, size: number, pos: UDim2?): Frame
	local f = Ui.new("Frame", { Name = "Crest", Position = pos or UDim2.new(), Size = UDim2.fromOffset(size, size), BackgroundColor3 = hex(c.color or "#ff7043"), Parent = parent }, {
		Ui.round(),
		Ui.stroke(if size >= 40 then 3 else 2, Ui.WHITE),
	})
	Ui.text({ Text = c.emblem or "🏁", TextSize = math.floor(size * 0.55), Size = UDim2.fromScale(1, 1), Parent = f })
	return f
end

-- A label in a crew's name colour (shared/CrewLevels.GLOWS), or the crew's own colour.
function Crew.glowText(t: TextLabel, glow: string?, color: string?)
	local old = t:FindFirstChild("Glow")
	if old then
		old:Destroy()
	end
	local g = CrewLevels.glow(glow)
	if not g then
		t.TextColor3 = hex(color or "#ff7043"):Lerp(Color3.new(1, 1, 1), 0.25)
		return
	end
	t.TextColor3 = Ui.WHITE
	local keys = {}
	for i, c in g.colors do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#g.colors - 1), hex(c))
	end
	local w = Ui.textWidth(t.Text, t.TextSize)
	Ui.new("UIGradient", { Name = "Glow", Color = ColorSequence.new(keys), Parent = t })
	t.Size = if t.Size.X.Scale > 0 and t.TextXAlignment == Enum.TextXAlignment.Center then UDim2.new(0, math.ceil(w) + 8, t.Size.Y.Scale, t.Size.Y.Offset) else t.Size
	if t.Size.X.Scale == 0 and t.TextXAlignment == Enum.TextXAlignment.Center then
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Position = UDim2.new(0.5, 0, 0, t.Position.Y.Offset)
	end
end

-- The emblem and tag on a pill of the crew's colour (web ClanTag), for names elsewhere.
function Crew.tag(parent: Instance, c: any, props: { [string]: any }?): Frame
	local text = `{c.emblem or "🏁"} {c.tag or "??"}`
	local p: { [string]: any } = { Name = "CrewTag", Size = UDim2.fromOffset(math.ceil(Ui.textWidth(text, 13)) + 14, 20), BackgroundColor3 = hex(c.color or "#ff7043"), Parent = parent }
	for k, v in props or {} do
		p[k] = v
	end
	local pill = Ui.new("Frame", p, { Ui.corner(10) })
	Ui.text({ Text = text, TextSize = 13, Size = UDim2.fromScale(1, 1), Stroke = 1.5, Parent = pill })
	return pill
end

-- "3D 4H", "5H": how long until the week ends (web CrewGoal's left()).
local function left(seconds: number): string
	local h = math.max(1, math.ceil(seconds / 3600))
	if h > 24 then
		return if h % 24 > 0 then `{h // 24}D {h % 24}H` else `{h // 24}D`
	end
	return `{h}H`
end

-- "3H 12M", or "12M".
local function left0(seconds: number): string
	local m = math.max(1, math.ceil(seconds / 60))
	return if m >= 60 then `{m // 60}H {m % 60}M` else `{m}M`
end

-- ── The look: cards, words, chips, bars, item tiles ────────────────────────────────────────────

-- A white card in the list (the menu raises it: Ui.autoLift). edge: a coloured outline and side.
local function card(parent: Instance, order: number, h: number, name: string, edge: Color3?, fill: Color3?): Frame
	local f = Ui.new("Frame", { Name = name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = fill or Ui.WHITE, Parent = parent }, {
		Ui.corner(18),
		Ui.stroke(3, edge or Ui.EDGE),
	})
	if edge then
		Ui.lift(f, 4, edge)
	end
	return f
end

-- Big words (Luckiest Guy from 16px up), dark ink unless coloured.
local function words(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Text = text, TextSize = size, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.fromOffset(math.ceil(Ui.textWidth(text, size)) + 6, size + 8), Parent = parent }
	for k, v in props or {} do
		p[k] = v
	end
	return Ui.text(p)
end

-- White words with a dark outline, for coloured backgrounds.
local function bold(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Stroke = if size >= 24 then 3 else 2, StrokeColor = Ui.LINE }
	for k, v in props or {} do
		p[k] = v
	end
	p.TextColor3 = p.TextColor3 or Ui.WHITE
	return words(parent, text, size, p)
end

-- A pale pill with an icon and a number: "⏱ 3D 4H", "🍕 +1". Returns it and its width.
local function chip(parent: Instance, icon: string?, text: string, size: number?, props: { [string]: any }?): (Frame, number)
	local ts = size or 18
	local h = ts + 18
	local iconW = if icon then ts + 8 else 0
	local w = math.ceil(Ui.textWidth(text, ts)) + iconW + 24
	local p: { [string]: any } = { Name = "Chip", Size = UDim2.fromOffset(w, h), BackgroundColor3 = CHIP, Parent = parent }
	for k, v in props or {} do
		p[k] = v
	end
	local edge = p.Edge
	p.Edge = nil
	local f = Ui.new("Frame", p, { Ui.corner(math.floor(h / 2)), Ui.stroke(2.5, edge or Ui.TAB_EDGE) })
	f:SetAttribute("Flat", true)
	if icon then
		Ui.text({ Text = icon, TextSize = ts + 2, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, ts + 4, 1, 0), Parent = f })
	end
	Ui.text({ Name = "Text", Text = text, TextSize = ts, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12 + iconW, 0), Size = UDim2.new(1, -12 - iconW, 1, 0), Parent = f })
	return f, w
end

-- Chips side by side from (x, y), gap apart. items: { icon?, text, props? }. Returns the x reached.
local function chips(parent: Instance, x: number, y: number, items: { any }, size: number?, gap: number?): number
	for _, it in items do
		local props = table.clone(it[3] or {})
		props.Position = UDim2.fromOffset(x, y)
		local _, w = chip(parent, it[1], it[2], size, props)
		x += w + (gap or 8)
	end
	return x
end

-- A chunky rounded bar with its count written inside: share 0 to 1 filled in fill's colours.
local function bar(parent: Instance, name: string, pos: UDim2, size: UDim2, share: number, fill: { string }, text: string?, back: Color3?): Frame
	local b = Ui.new("Frame", { Name = name, Position = pos, Size = size, BackgroundColor3 = back or TRACK, ClipsDescendants = true, Parent = parent }, {
		Ui.round(),
		Ui.stroke(3, Ui.LINE),
	})
	b:SetAttribute("Flat", true)
	local s = math.clamp(share, 0, 1)
	if s > 0 then
		local f = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(s, 1), BackgroundColor3 = Ui.WHITE, Parent = b }, {
			Ui.round(),
			Ui.gradient(fill[1], fill[2]),
		}), size.Y.Offset)
		-- A soft shine along the top of the fill.
		Ui.new("Frame", { Name = "Gloss", Position = UDim2.new(0, 6, 0, 3), Size = UDim2.new(1, -12, 0.32, 0), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.65, Parent = f }, { Ui.round() })
	end
	if text then
		local h = size.Y.Offset
		bold(b, text, math.max(14, math.min(20, h - 12)), { Name = "Count", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	end
	return b
end
local ORANGE = { "#ffd54f", "#ffa726" }
local LIME = { "#7be35f", "#34b32a" }

-- A big game button (Ui.button): word on a colour, in white with an outline (dark on white/gold).
local function bigButton(parent: Instance, name: string, text: string, colors: string, size: UDim2, pos: UDim2, anchor: Vector2, onClick: () -> (), textSize: number?): (Frame, TextButton)
	local dark = colors == "white" or colors == "tab" or colors == "grey"
	-- (The face stands 5 above the frame, so a button centred on a card's middle sits 2 below it.)
	local shadow, face = Ui.button({ Name = name, AnchorPoint = anchor, Position = pos, Size = size, Parent = parent }, colors, onClick, {
		radius = 16,
		stroke = 3,
		drop = 5,
		dark = 0.25,
		strokeColor = Ui.LINE,
		text = text,
		textSize = textSize or 22,
		textColor = if colors == "grey" then Color3.fromHex("#546e7a") elseif dark then Ui.INK else Ui.WHITE,
		textShadow = if dark then nil else 2,
		textStrokeColor = Ui.LINE,
	})
	face.Name = name
	return shadow, face
end

-- The exact things one crew chest holds at the player's level (data.CREW_CHEST, and the Mega Lucky
-- Potion server/Rolls adds to every crew chest): four tiles, size px square, in a row.
local function payTiles(parent: Instance, size: number, pos: UDim2, anchor: Vector2?): Frame
	local level = store.useGame.getState().level or 1
	local pay = data.payAt(data.CREW_CHEST, level)
	local items = {
		{ "coin", Ui.commas(pay.coins) },
		{ "bucks", Ui.commas(data.CREW_CHEST.bucks) },
		{ "parts", Ui.commas(data.CREW_CHEST.parts) },
		{ "mega", "MEGA" },
	}
	local gap = math.max(6, math.floor(size * 0.1))
	local row = Ui.new("Frame", { Name = "Pay", AnchorPoint = anchor or Vector2.zero, Position = pos, Size = UDim2.fromOffset(#items * size + (#items - 1) * gap, size), BackgroundTransparency = 1, Parent = parent })
	local icon = math.floor(size * 0.46)
	local amount = math.max(14, math.floor(size * 0.24))
	for i, it in items do
		local mega = it[1] == "mega"
		local t = Ui.new("Frame", { Name = `Item_{it[1]}`, Position = UDim2.fromOffset((i - 1) * (size + gap), 0), Size = UDim2.fromOffset(size, size), BackgroundColor3 = if mega then Color3.fromHex("#9b4dff") else Color3.fromHex("#f3f7fd"), Parent = row }, {
			Ui.corner(14),
			Ui.stroke(3, if mega then Color3.fromHex("#5b1fa8") else Ui.EDGE),
		})
		t:SetAttribute("Flat", true)
		if mega then
			-- The Mega Lucky Potion, drawn as the Lucky Roll menu draws it.
			t:SetAttribute("Tip", "Mega Lucky Potion")
			Ui.text({ Text = "🔮", TextSize = icon, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, math.floor(size * 0.08)), Size = UDim2.fromOffset(icon + 6, icon + 6), Parent = t })
			bold(t, "MEGA", math.max(14, math.floor(size * 0.21)), { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.06)), Size = UDim2.new(1, -4, 0, math.floor(size * 0.32)) })
		else
			local pic = Icons.picture(it[1], t, icon)
			pic.AnchorPoint = Vector2.new(0.5, 0)
			pic.Position = UDim2.new(0.5, 0, 0, math.floor(size * 0.1))
			words(t, it[2], amount, { Name = "Amount", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.06)), Size = UDim2.new(1, -4, 0, math.floor(size * 0.34)) })
		end
	end
	return row
end
local function payWidth(size: number): number
	return 4 * size + 3 * math.max(6, math.floor(size * 0.1))
end

-- A button with a word, the coin and an amount: "+ START ONE (coin) 2,000". Never "$".
local function coinButton(parent: Instance, name: string, word: string, amount: number, colors: string, size: UDim2, pos: UDim2, anchor: Vector2, onClick: () -> (), textSize: number): Frame
	local shadow, face = bigButton(parent, name, "", colors, size, pos, anchor, onClick, textSize)
	local amt = Ui.commas(amount)
	local ww, aw = math.ceil(Ui.textWidth(word, textSize)), math.ceil(Ui.textWidth(amt, textSize))
	local icon = textSize + 4
	local total = ww + 10 + icon + 4 + aw
	local row = Ui.new("Frame", { Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(total, textSize + 10), BackgroundTransparency = 1, ZIndex = 3, Parent = face })
	bold(row, word, textSize, { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(ww + 4, textSize + 10), ZIndex = 3 })
	local pic = Icons.picture("coin", row, icon)
	pic.Position = UDim2.fromOffset(ww + 10, math.floor((textSize + 10 - icon) / 2))
	pic.ZIndex = 3
	bold(row, amt, textSize, { Position = UDim2.fromOffset(ww + 14 + icon, 0), Size = UDim2.fromOffset(aw + 4, textSize + 10), ZIndex = 3 })
	return shadow
end

-- A car picture in a dark circle ringed in the car's colour.
local function carDisc(parent: Instance, model: string?, color: string?, size: number, pos: UDim2, anchor: Vector2?): Frame
	local disc = Ui.new("Frame", { Name = "Car", AnchorPoint = anchor or Vector2.zero, Position = pos, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#1d2645"), Parent = parent }, {
		Ui.round(),
		Ui.stroke(if size >= 60 then 4 else 3, hex(color or "#90a4ae")),
	})
	if model then
		local pic = Thumb.new("Cars", model, UDim2.fromOffset(math.floor(size * 1.05), math.floor(size * 0.72)), hex(color or "#eceff1"))
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromScale(0.5, 0.52)
		pic.Parent = disc
	else
		Ui.text({ Text = "🚗", TextSize = math.floor(size * 0.5), Size = UDim2.fromScale(1, 1), Parent = disc })
	end
	return disc
end

-- Three stars: the first n gold, the rest pale.
local function stars(parent: Instance, n: number, size: number, pos: UDim2, anchor: Vector2?): Frame
	local row = Ui.new("Frame", { Name = "Stars", AnchorPoint = anchor or Vector2.zero, Position = pos, Size = UDim2.fromOffset(size * 3 + 4, size + 4), BackgroundTransparency = 1, Parent = parent })
	for i = 1, 3 do
		Ui.text({ Text = "★", TextSize = size + 4, TextColor3 = if i <= n then Color3.fromHex("#ffb300") else DIM, Stroke = 1.5, StrokeColor = if i <= n then Color3.fromHex("#8a5a00") else Color3.fromHex("#9fb0c6"), Position = UDim2.fromOffset((i - 1) * (size + 2), 0), Size = UDim2.fromOffset(size + 2, size + 4), Parent = row })
	end
	return row
end

-- What the HEADQUARTERS page draws with (client/Social/HQ).
Crew.look = { card = card, words = words, bold = bold, chip = chip, bar = bar, button = bigButton, coinButton = coinButton, carDisc = carDisc, ORANGE = ORANGE, LIME = LIME, GREEN = GREEN, RED = RED, GOLD = GOLD, CHIP = CHIP }

-- ── The war map (web WarMap, lib/warMap.ts) ───────────────────────────────────────────────────
-- Cars for street crew drivers: picked from the crew's tag so they stay put.
local STREET_BODIES = { sedan = true, sports = true, muscle = true, coupe = true, rally = true, wedge = true, super = true }
local streetPicks: { any }? = nil
local function streetCar(tag: string, i: number): any
	if not streetPicks then
		local picks = {}
		for _, c in data.CARS do
			if c.price > 0 and not c.rescueOnly and not c.season and not c.secret and not c.pack and STREET_BODIES[c.body] then
				table.insert(picks, c)
			end
		end
		streetPicks = picks
	end
	local picks = streetPicks :: { any }
	local h = i * 7919
	for k = 1, #tag do
		h = (h * 31 + string.byte(tag, k)) % 4294967296
	end
	return picks[1 + h % math.max(1, #picks)] or data.CARS[1]
end

-- The player's race car's performance, and the time a street crew driver runs against it.
local function myWarPi(): number
	local s = store.useGame.getState()
	local car = (require(Game.raceCar) :: any).raceCarOf(s.cars or {}, s.raceCar)
	return if car then data.performance(data.carDef(car.model), car.upgrades, car.mods) else 0
end
local function streetTime(myPi: number, w: number): number
	local floor = (require(Game.race) :: any).raceFloor(myPi)
	return math.round(floor * (1.34 - 0.05 * math.clamp(w, 0.4, 1.6)) * 100) / 100
end

-- One crew's spots on the map, with the most stars the other crew took off each (by: whose races).
local function spots(side: any, x: any, by: string, me: number): { any }
	local function tally(id: string): (number, number)
		local stars, hits = 0, 0
		for _, a in x.attacks or {} do
			if a.side == by and a.target == id then
				stars = math.max(stars, a.stars)
				hits += 1
			end
		end
		return stars, hits
	end
	local out = {}
	if side.bot then
		for i, m in side.members do
			local c = streetCar(side.tag, i)
			local stars, hits = tally(m.id)
			table.insert(out, { id = m.id, name = m.name, car = c.name, model = c.id, color = side.color, w = m.w or 1, stars = stars, hits = hits })
		end
		return out
	end
	for _, m in side.roster or {} do
		local stars, hits = tally(m.id)
		-- Rivals who took stars off you: race them back first.
		local revenge = false
		if by == "us" then
			for _, a in x.attacks or {} do
				if a.side == "them" and a.target == tostring(me) and tostring(a.by) == m.id and a.stars > 0 then
					revenge = true
				end
			end
		end
		table.insert(out, { id = m.id, name = m.name, car = m.car or "No car yet", model = m.model, color = m.color or side.color, pi = m.pi, t = m.t, me = m.id == tostring(me), revenge = revenge, stars = stars, hits = hits })
	end
	return out
end

-- The next rival worth racing (web nextTarget): revenge first, then the fewest stars taken, then
-- the slowest time; once all are beaten, a rematch.
local function nextTarget(list: { any }, myPi: number): any?
	local open = {}
	for _, sp in list do
		if sp.stars < 3 and (sp.t or sp.w) then
			table.insert(open, sp)
		end
	end
	if #open == 0 then
		for _, sp in list do
			if sp.t or sp.w then
				table.insert(open, sp)
			end
		end
	end
	local function time(sp: any): number
		return sp.t or streetTime(myPi, sp.w or 1)
	end
	table.sort(open, function(a, b)
		if (a.revenge == true) ~= (b.revenge == true) then
			return a.revenge == true
		end
		if a.stars ~= b.stars then
			return a.stars < b.stars
		end
		return time(a) > time(b)
	end)
	return open[1]
end

-- ── Chests ────────────────────────────────────────────────────────────────────────────────────

-- Every chest the player can open now: { name, title, op, arg }. The crew goal's chest this week
-- isn't in it (its own card has its button).
local function readyChests(res: any): { any }
	local out = {}
	local goal = res.goal
	if goal and goal.last then
		table.insert(out, { name = "LastChest", title = "LAST WEEK'S CREW CHEST", op = "crewChest", arg = goal.last.week })
	end
	local battle = res.battle
	local last = battle and battle.last
	for _, kind in (last and last.claimable) or {} do
		table.insert(out, { name = if kind == "mvp" then "MvpChest" else "BattleChest", title = if kind == "mvp" then "⭐ WAR MVP CHEST" else "🏆 WAR VICTORY CHEST", op = "crewBattleChest", arg = kind })
	end
	for _, t in (last and last.tiers) or {} do
		if t.claimable then
			table.insert(out, { name = `LastWarChest{t.tier}`, title = `LAST WEEK'S WAR CHEST {t.tier}`, op = "crewWarChest", arg = { week = last.week, tier = t.tier } })
		end
	end
	local x = battle and battle.current
	for _, t in (x and x.tiers) or {} do
		if t.claimable then
			table.insert(out, { name = `WarChest{t.tier}`, title = `WAR CHEST {t.tier}`, op = "crewWarChest", arg = { week = x.week, tier = t.tier } })
		end
	end
	return out
end

-- Whether this week's crew chest can be opened now.
local function goalReady(res: any): boolean
	local goal = res.goal
	local w = goal and goal.current
	local min = (goal and goal.rules and goal.rules.minPoints) or 30
	return w ~= nil and w.reached and not w.opened and w.mine >= min
end

-- A chest ready to open: the chest, its name, READY, the exact items and a big OPEN.
local function chestCard(list: Instance, order: number, c: any, open: (string, any) -> ())
	local cd = card(list, order, 174, c.name, Color3.fromHex("#43a047"), Color3.fromHex("#f3fff0"))
	Ui.text({ Text = "🧰", TextSize = 64, Position = UDim2.fromOffset(14, 45), Size = UDim2.fromOffset(84, 84), Parent = cd })
	words(cd, c.title, 26, { Position = UDim2.fromOffset(110, 16), Size = UDim2.new(1, -290, 0, 34) })
	words(cd, "✔ READY", 20, { TextColor3 = GREEN, Position = UDim2.fromOffset(110, 52) })
	payTiles(cd, 72, UDim2.fromOffset(110, 84))
	local _, face = bigButton(cd, "Open", "OPEN", "green", UDim2.fromOffset(150, 64), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
		open(c.op, c.arg)
	end, 30)
	Ui.shine(face)
end

-- ── War: who to race next ─────────────────────────────────────────────────────────────────────

-- Their racers, and the one to race next: the one the player picked, else the next worth racing.
local function warTargets(battle: any, me: number, picked: string?): ({ any }, any?)
	local x = battle and battle.current
	if not x or x.result or not x.attacks then
		return {}, nil
	end
	local theirs = spots(x.them, x, "us", me)
	local target = nil
	if picked then
		for _, sp in theirs do
			if sp.id == picked and (sp.t or sp.w) then
				target = sp
			end
		end
	end
	return theirs, target or nextTarget(theirs, myWarPi())
end

-- "3W 1L 🔥2": a crew's war record.
local function recordText(r: any): string
	return `{r.wins}W {r.losses}L{if r.draws > 0 then ` {r.draws}D` else ""}{if r.streak > 1 then ` 🔥{r.streak}` else ""}`
end

-- ── The tab ───────────────────────────────────────────────────────────────────────────────────

-- What a crew gives you: four tiles side by side, y from the top of its card.
local function perkTiles(parent: Instance, y: number)
	local perks = Ui.new("Frame", { Name = "Perks", Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, 86), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, p in { { "🧰", "WEEKLY CHESTS" }, { "⚔️", "CREW WARS" }, { "🍀", "MORE LUCK" }, { "💬", "CREW CHAT" } } do
		local tile = Ui.new("Frame", { Name = `Perk{i}`, LayoutOrder = i, Size = UDim2.new(0.25, -7.5, 1, 0), BackgroundColor3 = Color3.fromHex("#f3f7fd"), Parent = perks }, {
			Ui.corner(14),
			Ui.stroke(3, Ui.EDGE),
		})
		tile:SetAttribute("Flat", true)
		Ui.text({ Text = p[1], TextSize = 30, Position = UDim2.fromOffset(0, 11), Size = UDim2.new(1, 0, 0, 36), Parent = tile })
		words(tile, p[2], 17, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 51), Size = UDim2.new(1, -8, 0, 26) })
	end
end

local function label(parent: Instance, text: string, y: number)
	words(parent, text, 18, { Position = UDim2.fromOffset(18, y - 2), Size = UDim2.new(1, -36, 0, 24) })
end

local function field(parent: Instance, y: number, text: string, placeholder: string, maxLen: number, upper: boolean?, name: string?): TextBox
	local f = Ui.new("Frame", { Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, 42), BackgroundColor3 = Color3.fromHex("#f7f9fc"), Parent = parent }, {
		Ui.corner(10),
		Ui.stroke(2, Color3.fromHex("#cfd8dc")),
	})
	local tb = Ui.new("TextBox", {
		Name = name or "Field",
		Text = text,
		PlaceholderText = placeholder,
		ClearTextOnFocus = false,
		FontFace = Ui.BODY,
		TextSize = 17,
		TextColor3 = Ui.INK,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Parent = f,
	}) :: TextBox
	tb:GetPropertyChangedSignal("Text"):Connect(function()
		local t = tb.Text
		if upper then
			t = t:upper():gsub("[^A-Z0-9]", "")
		end
		if utf8.len(t) and (utf8.len(t) :: number) > maxLen then
			t = t:sub(1, (utf8.offset(t, maxLen + 1) or (#t + 1)) - 1)
		end
		if t ~= tb.Text then
			tb.Text = t
		end
	end)
	return tb
end

-- The look a crew picks: emblem, colour, motto, level needed, who may join. Draws into a box
-- from height y and returns the look being edited and the height reached.
-- level: the crew's level, for a crew that's already going: every look is there, the ones it hasn't
-- opened yet under a lock with the level they need.
local function lookEditor(parent: Frame, y: number, start: any, level: number?, toast: ((string) -> ())?): (any, number)
	local look = { emblem = start.emblem, color = start.color, motto = start.motto or "", minLevel = start.minLevel or 1, joinMode = start.joinMode or "open" } :: any
	local list: { string } = table.clone(if level then CrewEmblems.ALL else CrewEmblems.FIRST)
	-- (In the order they open.)
	local place: { [string]: number } = {}
	for i, e in list do
		place[e] = (CrewLevels.opens("emblem", e, CrewEmblems.FIRST) or 1) * 100 + i
	end
	table.sort(list, function(a, b)
		return place[a] < place[b]
	end)
	local rows = if level then 2 else 1
	-- The level a look waits for, or nil when it's open (or worn already).
	local function waits(kind: "emblem" | "banner" | "glow", id: string): number?
		local need = CrewLevels.opens(kind, id, CrewEmblems.FIRST) or 1
		return if level and need > level and start[kind] ~= id then need else nil
	end
	local function lock(b: GuiObject, need: number)
		local tag = Ui.new("Frame", { Name = "Lock", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 23), BackgroundColor3 = Ui.INK, ZIndex = 3, Parent = b }, { Ui.corner(8) })
		tag:SetAttribute("Flat", true)
		Ui.text({ Name = "Needs", Text = `🔒{need}`, TextSize = 16, TextColor3 = Ui.WHITE, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = tag })
	end
	local function notYet(need: number)
		Sfx.click()
		if toast then
			toast(`Opens at crew level {need}`)
		end
	end
	label(parent, "EMBLEM", y)
	local emblems = Ui.new("Frame", { Name = "Emblems", Position = UDim2.fromOffset(18, y + 28), Size = UDim2.new(1, -36, 0, 58 * rows - 8), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(50, 50), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local emblemButtons: { [string]: TextButton } = {}
	local function paintEmblems()
		for e, b in emblemButtons do
			local st = b:FindFirstChildOfClass("UIStroke")
			if st then
				st.Color = if e == look.emblem then Color3.fromHex("#1e88e5") else Color3.fromHex("#cfd8dc")
				st.Thickness = if e == look.emblem then 3 else 2
			end
		end
	end
	for i, e in list do
		local need = waits("emblem", e)
		local b = Ui.new("TextButton", { Name = `Emblem{i}`, LayoutOrder = i, Text = e, TextSize = 28, AutoButtonColor = true, BackgroundColor3 = Ui.WHITE, Parent = emblems }, { Ui.corner(10), Ui.stroke(2, Color3.fromHex("#cfd8dc")) }) :: TextButton
		emblemButtons[e] = b
		if need then
			b.BackgroundColor3 = CHIP
			b.TextTransparency = 0.45
			lock(b, need)
		end
		b.Activated:Connect(function()
			if need then
				notYet(need)
				return
			end
			look.emblem = e
			paintEmblems()
		end)
	end
	paintEmblems()
	y += 36 + 58 * rows
	local paintLooks: (() -> ())? = nil
	label(parent, "COLOUR", y)
	local colors = Ui.new("Frame", { Name = "Colors", Position = UDim2.fromOffset(20, y + 30), Size = UDim2.new(1, -40, 0, 42), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local colorButtons: { [string]: TextButton } = {}
	local function paintColors()
		for c, b in colorButtons do
			local st = b:FindFirstChildOfClass("UIStroke")
			if st then
				st.Color = if c == look.color then Ui.INK else Ui.WHITE
				st.Thickness = if c == look.color then 3 else 2
			end
		end
	end
	for i, c in data.CLAN_COLORS do
		local b = Ui.new("TextButton", { Name = c, LayoutOrder = i, Text = "", AutoButtonColor = true, BackgroundColor3 = hex(c), Size = UDim2.fromOffset(42, 42), Parent = colors }, { Ui.round(), Ui.stroke(2, Ui.WHITE) }) :: TextButton
		colorButtons[c] = b
		b.Activated:Connect(function()
			look.color = c
			paintColors()
			if paintLooks then
				paintLooks()
			end
		end)
	end
	paintColors()
	y += 88
	if level then
		look.banner, look.glow = start.banner or "plain", start.glow or "crew"
		-- The banner behind its name, then the colours of its tag: each drawn as it will look.
		local function choices(title: string, kind: "banner" | "glow", all: { any }, paint: (GuiObject, any) -> ())
			label(parent, title, y)
			local row = Ui.new("Frame", { Name = title, Position = UDim2.fromOffset(20, y + 30), Size = UDim2.new(1, -40, 0, 54), BackgroundTransparency = 1, Parent = parent }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local buttons: { [string]: TextButton } = {}
			local function mark()
				for id, b in buttons do
					local st = b:FindFirstChildOfClass("UIStroke")
					if st then
						st.Color = if id == look[kind] then Color3.fromHex("#1e88e5") else Color3.fromHex("#cfd8dc")
						st.Thickness = if id == look[kind] then 4 else 2
					end
				end
			end
			for i, it in all do
				local need = waits(kind, it.id)
				local b = Ui.new("TextButton", { Name = it.id, LayoutOrder = i, Text = "", AutoButtonColor = true, BackgroundColor3 = hex(look.color), Size = UDim2.new(1 / #all, -12 * (#all - 1) / #all, 1, 0), Parent = row }, { Ui.corner(12), Ui.stroke(2, Color3.fromHex("#cfd8dc")) }) :: TextButton
				buttons[it.id] = b
				paint(b, it)
				if need then
					lock(b, need)
				end
				b.Activated:Connect(function()
					if need then
						notYet(need)
						return
					end
					look[kind] = it.id
					mark()
				end)
			end
			mark()
			y += 100
			return buttons
		end
		local banners = choices("BANNER", "banner", CrewLevels.BANNERS, function(b, it)
			Banner.draw(b, it.id, 54, 12)
		end)
		local glows = choices("NAME COLOUR", "glow", CrewLevels.GLOWS, function(b, it)
			b.BackgroundColor3 = Color3.fromHex("#3d4f63")
			Crew.glowText(bold(b, start.tag or "CREW", 24, { Name = "Sample", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 1, if waits("glow", it.id) then -18 else 0) }), it.id, look.color)
		end)
		paintLooks = function()
			for _, b in banners do
				b.BackgroundColor3 = hex(look.color)
			end
			local sample = glows.crew:FindFirstChild("Sample") :: TextLabel?
			if sample then
				Crew.glowText(sample, "crew", look.color)
			end
		end
	end
	label(parent, "MOTTO", y)
	local motto = field(parent, y + 28, look.motto, "What your crew is about", 140, nil, "Motto")
	motto:GetPropertyChangedSignal("Text"):Connect(function()
		look.motto = motto.Text
	end)
	y += 84
	label(parent, "LEVEL NEEDED", y)
	local lvl = Ui.new("Frame", { Name = "Level", Position = UDim2.fromOffset(18, y + 28), Size = UDim2.fromOffset(200, 46), BackgroundTransparency = 1, Parent = parent })
	local lvlText = Ui.text({ Text = `LVL {look.minLevel}+`, TextSize = 22, TextColor3 = Ui.INK, Position = UDim2.fromOffset(54, 0), Size = UDim2.fromOffset(92, 46), Parent = lvl })
	local function step(d: number)
		look.minLevel = math.clamp(look.minLevel + d, 1, 99)
		Ui.setText(lvlText, `LVL {look.minLevel}+`)
	end
	Ui.buy({ Name = "Less", Size = UDim2.fromOffset(46, 46), Parent = lvl }, "−", "garage", function()
		step(-1)
	end, 24)
	Ui.buy({ Name = "More", Position = UDim2.fromOffset(154, 0), Size = UDim2.fromOffset(46, 46), Parent = lvl }, "+", "garage", function()
		step(1)
	end, 24)
	y += 90
	label(parent, "WHO CAN JOIN", y)
	local modes = Ui.new("Frame", { Name = "Modes", Position = UDim2.fromOffset(18, y + 28), Size = UDim2.new(1, -36, 0, 50), BackgroundTransparency = 1, Parent = parent })
	local function drawModes()
		modes:ClearAllChildren()
		Ui.seg(modes, { Name = "Mode", Size = UDim2.fromScale(1, 1), TextSize = 20 }, MODES, look.joinMode, function(id: string)
			look.joinMode = id
			drawModes()
		end)
	end
	drawModes()
	y += 102
	-- (The motto box too: its text is read again when sent, in case a change wasn't heard.)
	return look, y, motto
end

-- The people a player can ask in: drivers here without a crew, then Roblox friends (playing
-- Cartopia, online, then the rest, who see it when they next play). no: why they can't, if so.
local MOST_FRIENDS = 24
local function invitePeople(list: Instance, order: number, kit: any, c: any, no: string?)
	local holder = Ui.new("Frame", { Name = "InviteList", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	if no then
		-- A card with the reason, as the other views' empty ones.
		local cd = card(holder, 1, 132, "NoInvite")
		Ui.text({ Text = "👥", TextSize = 46, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 54), Parent = cd })
		words(cd, no, 24, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(18, 80), Size = UDim2.new(1, -36, 0, 34) })
		holder.Size = UDim2.new(1, 0, 0, 132)
	end
	local noteText = words(holder, "LOOKING FOR DRIVERS…", 20, { Name = "InviteNote", Visible = no == nil, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 50) })
	if no then
		return
	end
	task.spawn(function()
		local ok, got = Remote.social("crewPeople", nil, true)
		if not holder.Parent then
			return
		end
		if not ok then
			Ui.setText(noteText, "COULDN'T LOAD DRIVERS")
			return
		end
		local people: { any } = {}
		local skip: { [number]: boolean } = {}
		for _, id in got.taken do
			skip[id] = true
		end
		for uid in c.members do
			skip[tonumber(uid) or 0] = true
		end
		for _, p in got.people do
			if not skip[p.id] then
				skip[p.id] = true
				table.insert(people, { id = p.id, name = p.name, here = true, level = p.level, line = "IN THIS SERVER" })
			end
		end
		local friends = if kit.friends then kit.friends({}) else {}
		if not holder.Parent then
			return
		end
		local n = 0
		for _, f in friends do
			if n >= MOST_FRIENDS then
				break
			end
			if not skip[f.id] then
				skip[f.id] = true
				n += 1
				table.insert(people, { id = f.id, name = f.name, here = f.online, line = if f.cartopia then "FRIEND IN CARTOPIA" elseif f.online then "FRIEND, ONLINE" else "FRIEND" })
			end
		end
		if #people == 0 then
			Ui.setText(noteText, "NOBODY TO INVITE RIGHT NOW")
			return
		end
		noteText:Destroy()
		holder.Size = UDim2.new(1, 0, 0, #people * 106)
		for i, p in people do
			local row = card(holder, i, 92, `Person{p.id}`)
			kit.avatar(row, p.name, p.id, p.here == true, 60, UDim2.fromOffset(18, 16))
			words(row, p.name, 24, { Name = "DriverName", Position = UDim2.fromOffset(92, 7), Size = UDim2.new(1, -92 - 208, 0, 32) })
			local about: { any } = { { nil, p.line } }
			if p.level then
				table.insert(about, 1, { nil, `LVL {p.level}` })
			end
			chips(row, 92, 42, about, 16)
			local button: Frame
			local function draw(sent: boolean)
				if button then
					button:Destroy()
				end
				local sending = false
				button = bigButton(row, if sent then "Invited" else "Invite", if sent then "✔ INVITED" else "+ INVITE", if sent then "garage" else "green", UDim2.fromOffset(178, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
					if sent then
						kit.toast(`{p.name} has your invite`)
						return
					elseif sending then
						return
					end
					sending = true
					task.spawn(function()
						local went, r = Remote.social("crewInvite", p.id)
						sending = false
						if went and r == "joined" then
							kit.toast(`🤝 {p.name} joined your crew!`)
						end
						if (went or r == "invited") and row.Parent then
							draw(true)
						end
					end)
				end, 22)
			end
			draw(table.find(got.sent, p.id) ~= nil)
		end
	end)
end

-- Draws the tab into list. kit: the Friends panel's heading and note, card(userId, name, town),
-- visit(userId), toast and ctx. state keeps between redraws: the view (home, war, chests, drivers,
-- settings), the drivers' sub-tab, the rival picked, the search, the start form and the last answer.
function Crew.draw(list: Instance, kit: any, state: any)
	-- Marks the list as the Crew tab's: when another tab clears it, late answers draw nothing.
	local mark = Ui.new("Frame", { Name = "CrewTab", LayoutOrder = 9999, Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, Parent = list })
	local function clear()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end
	local function redraw()
		if not mark.Parent then
			return
		end
		clear()
		Crew.draw(list, kit, state)
	end
	-- Another view of what's already loaded: drawn at once, from the top.
	local function show(view: string)
		state.view, state.cached, state.confirm, state.manage = view, true, nil, nil
		if list:IsA("ScrollingFrame") then
			list.CanvasPosition = Vector2.zero
		end
		redraw()
	end
	local busy = false
	-- Runs a crew op, then draws the tab again.
	local function call(op: string, arg: any?, after: ((any) -> ())?)
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local ok, r = Remote.social(op, arg)
			busy = false
			if ok and after then
				after(r)
			end
			redraw()
		end)
	end

	local function render(res: any)
		-- Cards stacked in the list get room between them (Ui.autoLift does the same as they're
		-- raised; set here too so every view starts out spaced).
		local layout = list:FindFirstChildOfClass("UIListLayout")
		if layout and layout.Padding.Offset < 14 then
			layout.Padding = UDim.new(0, 14)
		end
		local order = 1
		local function nextOrder(): number
			order += 1
			return order
		end
		local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
		-- The other crews here, to race live (Social/Duel).
		local rivals = res.rivals or {}
		local function showdown()
			Duel.card(list, { look = Crew.look, crest = Crew.crest, rivals = rivals, kit = kit, next = nextOrder })
		end
		local function open(op: string, arg: any)
			-- Opened: the reward sound and a confetti shower (the counters' own bumps show the pay).
			call(op, arg, function()
				Sfx.reward()
				Juice.celebrate(1)
			end)
		end
		local ready = readyChests(res)

		-- The best headquarters, for anyone (HQ.top).
		if state.view == "tophqs" then
			HQ.top(list, { look = Crew.look, crest = Crew.crest, banner = Banner.draw, crew = res.crew, state = state, kit = kit, next = nextOrder, redraw = redraw, back = function()
				state.view = if res.crew then "hq" else nil
				state.cached = true
				redraw()
			end })
			return
		end

		-- ── Not in a crew ─────────────────────────────────────────────────────────────────────
		if not res.crew then
			-- (Last week's chests still open after leaving the crew that earned them.)
			for _, c in ready do
				chestCard(list, nextOrder(), c, open)
			end
			if state.creating and not res.house then
				-- Starting one needs a Crew House (joining never does): its price on the button.
				local house = data.buildingDef("crew")
				local need = (house and house.unlockLevel) or 1
				local lock = card(list, nextOrder(), 178, "Locked")
				words(lock, "🛡️ START A CREW", 26, { Position = UDim2.fromOffset(18, 12) })
				words(lock, "🔒 NEEDS A CREW HOUSE", 22, { Position = UDim2.fromOffset(18, 56), Size = UDim2.new(1, -36, 0, 30) })
				local size, pos = UDim2.new(0.62, -24, 0, 56), UDim2.fromOffset(18, 104)
				if (res.level or 1) < need then
					bigButton(lock, "Build", `🔒 REACH LEVEL {need}`, "grey", size, pos, Vector2.zero, function()
						kit.toast(`Reach level {need} to build a Crew House`)
					end, 22)
				else
					coinButton(lock, "Build", "BUILD ONE", (house and house.price) or 0, "green", size, pos, Vector2.zero, function()
						kit.ctx.open("shop", "crew")
					end, 22)
				end
				bigButton(lock, "Cancel", "CANCEL", "white", UDim2.new(0.38, -24, 0, 56), UDim2.new(1, -18, 0, 104), Vector2.new(1, 0), function()
					state.creating = nil
					redraw()
				end, 20)
				return
			end
			if state.creating then
				local form = card(list, nextOrder(), 10, "Create")
				words(form, "🛡️ START A CREW", 26, { Position = UDim2.fromOffset(18, 12) })
				label(form, "NAME", 58)
				local name = field(form, 86, state.name or "", "Crew name (3-24 letters)", 24, nil, "Name")
				label(form, "TAG", 142)
				local tag = field(form, 170, state.tag or "", "2-4 letters or numbers", 4, true, "Tag")
				local look, y, motto = lookEditor(form, 226, { emblem = data.CLAN_EMBLEMS[1], color = data.CLAN_COLORS[1], motto = "", minLevel = 1, joinMode = "open" })
				local coins = store.useGame.getState().coins or 0
				local afford = coins >= data.CLAN_COST
				coinButton(form, "Start", "START", data.CLAN_COST, if afford then "green" else "grey", UDim2.new(0.62, -24, 0, 56), UDim2.fromOffset(18, y), Vector2.zero, function()
					if not afford then
						kit.toast(`You need {Ui.commas(data.CLAN_COST)} coins to start a crew`)
						return
					end
					local spec = table.clone(look)
					spec.motto = motto.Text
					spec.name, spec.tag = name.Text, (tag.Text:upper():gsub("[^A-Z0-9]", ""))
					state.name, state.tag = name.Text, tag.Text
					call("crewCreate", spec, function()
						state.creating, state.name, state.tag, state.view = nil, nil, nil, "home"
						kit.toast("🛡️ Your crew is ready!")
					end)
				end, 22)
				bigButton(form, "Cancel", "CANCEL", "white", UDim2.new(0.38, -24, 0, 56), UDim2.new(1, -18, 0, y), Vector2.new(1, 0), function()
					state.creating = nil
					redraw()
				end, 20)
				form.Size = UDim2.new(1, 0, 0, y + 74)
				return
			end

			-- Crews that have asked for them.
			for _, inv in res.invites or {} do
				local row = card(list, nextOrder(), 92, `Invite{inv.tag}`, Color3.fromHex("#43a047"), Color3.fromHex("#f0fbef"))
				Crew.crest(row, inv, 60, UDim2.fromOffset(18, 16))
				words(row, inv.name, 24, { Position = UDim2.fromOffset(92, 7), Size = UDim2.new(1, -92 - 260, 0, 32) })
				chips(row, 92, 42, { { "👋", `FROM {inv.byName or "A DRIVER"}` }, { "👥", `{inv.members}/{inv.cap}` } }, 16)
				bigButton(row, "InviteYes", "JOIN", "green", UDim2.fromOffset(150, 56), UDim2.new(1, -94, 0.5, 2), Vector2.new(1, 0.5), function()
					call("crewInviteAnswer", { id = inv.id, yes = true }, function(r)
						if r == "joined" then
							state.view = "home"
						end
						kit.toast(if r == "joined" then `🛡️ You joined {inv.name}!` else `✋ Asked to join {inv.name}`)
					end)
				end, 22)
				bigButton(row, "InviteNo", "✖", "white", UDim2.fromOffset(64, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
					call("crewInviteAnswer", { id = inv.id, yes = false })
				end, 24)
			end

			-- Why join, and Start one.
			local hero = card(list, nextOrder(), 196, "JoinHero")
			words(hero, "JOIN A CREW!", 34, { Position = UDim2.fromOffset(18, 23) })
			local function startOne()
				state.creating = true
				redraw()
			end
			if res.house then
				coinButton(hero, "StartCrew", "+ START ONE", data.CLAN_COST, "green", UDim2.fromOffset(290, 58), UDim2.new(1, -18, 0, 16), Vector2.new(1, 0), startOne, 22)
			else
				-- (No price yet: a Crew House comes first, on the next card.)
				bigButton(hero, "StartCrew", "+ START ONE", "white", UDim2.fromOffset(220, 58), UDim2.new(1, -18, 0, 16), Vector2.new(1, 0), startOne, 22)
			end
			perkTiles(hero, 92)
			-- The crews' headquarters, to look round before joining one.
			local look = card(list, nextOrder(), 92, "SeeHQs")
			Ui.text({ Text = "🏠", TextSize = 42, Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(56, 92), Parent = look })
			words(look, "VISIT THE BEST CREW HQS", 24, { Position = UDim2.fromOffset(88, 0), Size = UDim2.new(1, -310, 1, 0) })
			bigButton(look, "TopHQs", "🏆 TOP HQS", "gold", UDim2.fromOffset(190, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
				Sfx.click()
				state.view, state.cached = "tophqs", true
				redraw()
			end, 24)

			-- Search.
			local bar0 = Ui.new("Frame", { Name = "Search", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, Parent = list })
			local searchHolder = Ui.new("Frame", { Size = UDim2.new(1, -110, 1, 0), BackgroundTransparency = 1, Parent = bar0 })
			local q = field(searchHolder, 0, state.q or "", "🔎 Crew name or tag", 24)
			q.Parent.Position = UDim2.fromOffset(0, 8)
			q.Parent.Size = UDim2.new(1, 0, 0, 50)
			bigButton(bar0, "Find", "GO", "garage", UDim2.fromOffset(96, 46), UDim2.new(1, 0, 0, 12), Vector2.new(1, 0), function()
				state.q = q.Text
				redraw()
			end, 22)

			-- (Crews that have invited them are already at the top.)
			local rows = {}
			for _, c in res.browse or {} do
				local invited = false
				for _, inv in res.invites or {} do
					invited = invited or inv.id == c.id
				end
				if not invited then
					table.insert(rows, c)
				end
			end
			if #rows == 0 and (#(res.invites or {}) == 0 or (state.q and state.q ~= "")) then
				kit.note(list, nextOrder(), if state.q and state.q ~= "" then "No crews match that search." else "No crews yet. Start the first one!")
			end
			local level = res.level or 1
			for _, c in rows do
				local row = card(list, nextOrder(), if c.motto and c.motto ~= "" then 116 else 92, `Crew{c.tag}`)
				if c.banner and c.banner ~= "plain" then
					-- Its banner, on a plate of its colour behind the crest.
					local plate = Ui.new("Frame", { Name = "Plate", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(0, 80, 1, -12), BackgroundColor3 = hex(c.color):Lerp(Color3.new(0, 0, 0), 0.15), Parent = row }, { Ui.corner(14) })
					plate:SetAttribute("Flat", true)
					Banner.draw(plate, c.banner, 80, 14)
				end
				Crew.crest(row, c, 60, UDim2.new(0, 18, 0.5, -30)).ZIndex = 2
				words(row, c.name, 24, { Position = UDim2.fromOffset(92, 8), Size = UDim2.new(1, -278, 0, 30) })
				local x = 92
				local tagPill = Crew.tag(row, c, { Position = UDim2.fromOffset(x, 42), Size = UDim2.fromOffset(math.ceil(Ui.textWidth(`{c.emblem or "🏁"} {c.tag or "??"}`, 16)) + 20, 33) })
				local tl = tagPill:FindFirstChildWhichIsA("TextLabel")
				if tl then
					Ui.setTextSize(tl :: TextLabel, 16)
				end
				x += tagPill.Size.X.Offset + 8
				chips(row, x, 42, { { "👥", `{c.members}/{c.cap}` }, { "⚡", Ui.commas(c.power or 0) }, { nil, `LVL {c.minLevel}+` } }, 15)
				if c.motto and c.motto ~= "" then
					Ui.text({ Text = c.motto, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(92, 81), Size = UDim2.new(1, -278, 0, 22), Parent = row })
				end
				local asked = table.find(res.asked or {}, c.id) ~= nil
				local text, kind, go = "JOIN", "green", function()
					call("crewAsk", c.id, function(r)
						if r == "joined" then
							state.view = "home"
						end
						kit.toast(if r == "joined" then `🛡️ You joined {c.name}!` else `✋ Asked to join {c.name}`)
					end)
				end
				if asked then
					text, kind, go = "⏳ SENT", "garage", function()
						call("crewCancel", c.id)
					end
				elseif c.joinMode == "closed" then
					text, kind, go = "🔒 CLOSED", "grey", function()
						kit.toast("That crew isn't taking new drivers")
					end
				elseif c.members >= c.cap then
					text, kind, go = "FULL", "grey", function()
						kit.toast("That crew is full")
					end
				elseif level < c.minLevel then
					text, kind, go = `🔒 LVL {c.minLevel}`, "grey", function()
						kit.toast(`Reach level {c.minLevel} to join`)
					end
				elseif c.joinMode == "request" then
					text, kind = "✋ ASK", "garage"
				end
				bigButton(row, "Join", text, kind, UDim2.fromOffset(150, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), go, if #text > 11 then 19 else 22)
			end
			return
		end

		-- ── In a crew ─────────────────────────────────────────────────────────────────────────
		local c, role = res.crew, res.role
		local sum = res.summary or {}
		local officer = role == "leader" or role == "co_leader"
		local battle = res.battle
		local x = battle and battle.current
		local war = x ~= nil and not x.result
		local view = state.view or "home"
		local theirs, target = warTargets(battle, me, state.pick)

		-- Join requests, oldest first.
		local requests = {}
		for uid, r in c.requests or {} do
			table.insert(requests, { id = tonumber(uid), name = r.name, level = r.level, power = r.power, at = r.at })
		end
		table.sort(requests, function(a, b)
			return a.at < b.at
		end)

		-- The banner: badge, name, size, league, rank and the ⚙️. On a short (phone) screen the
		-- WAR view leaves it out, so the RACE button and its tickets fit on the first screen.
		local cam = workspace.CurrentCamera
		local short = cam ~= nil and cam.ViewportSize.Y < 760
		local hero = Ui.new("Frame", { Name = "Hero", Visible = not (short and view == "war"), LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = Ui.WHITE, Parent = list }, {
			Ui.corner(20),
			Ui.stroke(3, hex(c.color):Lerp(Color3.new(0, 0, 0), 0.4)),
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(hex(c.color):Lerp(Color3.new(1, 1, 1), 0.2), hex(c.color):Lerp(Color3.new(0, 0, 0), 0.08)) }),
		})
		Ui.lift(hero, 5, hex(c.color):Lerp(Color3.new(0, 0, 0), 0.4))
		Banner.draw(hero, c.banner, 96, 20)
		Crew.crest(hero, c, 66, UDim2.fromOffset(18, 15))
		bold(hero, c.name, 30, { Name = "CrewName", Position = UDim2.fromOffset(98, 6), Size = UDim2.new(1, -184, 0, 38) })
		local px = 98
		if view == "hq" then
			-- The headquarters' own page, in place of the banner and the tabs.
			hero:Destroy()
			HQ.page(list, { look = Crew.look, crest = Crew.crest, crew = c, officer = officer, me = me, state = state, kit = kit, next = nextOrder, show = show, redraw = redraw, short = short })
			return
		end
		local function heroPill(name: string, text: string)
			local w = math.ceil(Ui.textWidth(text, 18)) + 26
			local p = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(px, 48), Size = UDim2.fromOffset(w, 34), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.75, Parent = hero }, { Ui.round() })
			p:SetAttribute("Flat", true)
			bold(p, text, 18, { Name = "Text", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
			px += w + 8
		end
		heroPill("Members", `👥 {sum.members or 0}/{c.cap}`)
		if battle and battle.league then
			heroPill("LeagueName", `{battle.league.icon} {string.upper(battle.league.name)}`)
		end
		heroPill("Rank", `{RANKS[role].icon} {string.upper(RANKS[role].label)}`)
		bigButton(hero, "CrewGear", "⚙️", if view == "settings" then "tab" else "white", UDim2.fromOffset(56, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
			show(if view == "settings" then "home" else "settings")
		end, 26)

		-- The four tabs, each with a badge for what waits there.
		local chestsWaiting = #ready + (if goalReady(res) then 1 else 0)
		local tabs = Ui.new("Frame", { Name = "CrewNav", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 80), BackgroundTransparency = 1, Parent = list }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for i, t in {
			{ "home", "🏠 HOME", 0 },
			{ "war", "⚔️ WAR", if war and target then battle.attacksLeft or 0 else 0 },
			{ "chests", "🧰 CHESTS", chestsWaiting },
			{ "drivers", "👥 DRIVERS", if officer then #requests else 0 },
		} do
			local on = view == t[1]
			local colors = if on then "tab" elseif t[1] == "war" then "red" else "white"
			local holder = Ui.new("Frame", { Name = `Nav_{t[1]}`, LayoutOrder = i, Size = UDim2.new(0.25, -9, 0, 80), BackgroundTransparency = 1, Parent = tabs })
			local _, face = bigButton(holder, `Nav{t[1]}`, t[2], colors, UDim2.new(1, 0, 0, 62), UDim2.fromOffset(0, 15), Vector2.zero, function()
				Sfx.click()
				show(t[1])
			end, 22)
			if t[3] > 0 then
				local b, bl = Ui.badge(face, if t[1] == "chests" then Color3.fromHex("#43a047") else nil)
				b.Size = UDim2.fromOffset(26, 26)
				-- (No further out than the cards' outline: the list clips there, under the last tab.)
				b.Position = UDim2.new(1, 3, 0, -7)
				Ui.setTextSize(bl, 15)
				Ui.setText(bl, tostring(t[3]))
				b.Visible = true
			end
		end

		-- ── HOME ──
		if view == "home" then
			local goal = res.goal
			local w = goal and goal.current
			if w then
				local g = card(list, nextOrder(), 167, "CrewGoal")
				words(g, "🧰 CREW GOAL", 26, { Position = UDim2.fromOffset(18, 14) })
				local _, leftW = chip(g, "⏱️", left(goal.left or 0), 18, { Name = "Left", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 13) })
				-- The drivers the target counts (server/Crews.active).
				if w.active then
					chip(g, "👥", `{w.active} ACTIVE`, 18, { Name = "Active", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18 - leftW - 8, 0, 13) })
				end
				bar(g, "Bar", UDim2.fromOffset(18, 62), UDim2.new(1, -36, 0, 36), w.points / math.max(1, w.target), if w.reached then LIME else ORANGE, `{Ui.commas(w.points)} / {Ui.commas(w.target)}`)
				-- What adds points, in words: jobs collected, and races with every race-like thing since
				-- (QuestHooks.crewAct: time trials and the weekly boss are races to a player).
				local job, race = data.CREW_POINTS.job, data.CREW_POINTS.race
				-- Five equal pills across the card, as wide together as the bar over them.
				for i, it in {
					{ "🍕", `COLLECT +{job}` },
					{ "🏁", `RACE +{race}` },
					{ "🛹", `STUNT +{race}` },
					{ "⚽", `SOCCER +{race}` },
					{ "🗺️", `QUEST +{race}` },
				} do
					local ts = 17
					local textW = math.ceil(Ui.textWidth(it[2], ts))
					local pill = Ui.new("Frame", { Name = "Chip", Position = UDim2.new((i - 1) / 5, 18 - 36 * (i - 1) / 5 + 10 * (i - 1) / 5, 0, 114), Size = UDim2.new(1 / 5, -(36 + 10 * 4) / 5, 0, 35), BackgroundColor3 = CHIP, Parent = g }, { Ui.corner(17), Ui.stroke(2.5, Ui.TAB_EDGE) })
					pill:SetAttribute("Flat", true)
					local inner = Ui.new("Frame", { Name = "Words", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, ts + 8 + textW, 1, 0), BackgroundTransparency = 1, Parent = pill })
					Ui.text({ Text = it[1], TextSize = ts + 2, Size = UDim2.new(0, ts + 4, 1, 0), Parent = inner })
					Ui.text({ Name = "Text", Text = it[2], TextSize = ts, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(ts + 8, 0), Size = UDim2.new(0, textW + 2, 1, 0), Parent = inner })
				end
			end
			if #rivals > 0 then
				showdown()
			end
			HQ.card(list, { look = Crew.look, crew = c, hq = res.hq, officer = officer, next = nextOrder, show = show })
			-- The week's three missions (shared/CrewMissions): what each puts in the headquarters' fund
			-- stands at the end of its line, a tick once it's paid.
			if res.missions and #res.missions > 0 then
				local week = CrewMissions.byId()
				local ms = card(list, nextOrder(), 64 + #res.missions * 58, "CrewMissions")
				words(ms, "🎯 CREW MISSIONS", 26, { Position = UDim2.fromOffset(18, 14) })
				local all = true
				for i, m in res.missions do
					local def = week[m.id]
					local yy = 60 + (i - 1) * 58
					local done = m.n >= m.t
					all = all and done
					Ui.text({ Text = def.icon, TextSize = 30, Position = UDim2.fromOffset(16, yy), Size = UDim2.fromOffset(40, 44), Parent = ms })
					words(ms, string.upper(def.name), 20, { Name = "Mission", Position = UDim2.fromOffset(64, yy), Size = UDim2.new(0.4, -64, 0, 44) })
					bar(ms, "Progress", UDim2.new(0.4, 6, 0, yy + 6), UDim2.new(0.6, -178, 0, 32), m.n / math.max(1, m.t), if done then LIME else ORANGE, `{Ui.commas(math.min(m.n, m.t))} / {Ui.commas(m.t)}`)
					words(ms, if done then "✔ PAID" else `🏛️ {Ui.commas(CrewMissions.COINS)}`, 20, { Name = "Pays", TextColor3 = if done then GREEN else Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, yy), Size = UDim2.fromOffset(146, 44) })
				end
				chip(ms, "🏛️", if all then "ALL 3 DONE" else `ALL 3: +{Ui.commas(CrewMissions.ALL)}`, 18, { Name = "AllThree", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 13) })
			end
			-- The crew's level: how far to the next, and exactly what that one opens.
			do
				local xp = (res.hq and res.hq.xp) or 0
				local lv = CrewLevels.of(xp)
				local now, nxt = CrewLevels.LEVELS[lv], CrewLevels.LEVELS[lv + 1]
				local lc = card(list, nextOrder(), 104, "CrewLevel")
				words(lc, `⭐ CREW LEVEL {lv}`, 26, { Position = UDim2.fromOffset(18, 12) })
				local wide = if nxt then 250 else 36
				-- What fills it: the weekly goal, a war won, a mission.
				chips(lc, 290, 10, { { "🧰", `+{CrewLevels.XP.goal}` }, { "⚔️", `+{CrewLevels.XP.war}` }, { "🎯", `+{CrewLevels.XP.mission}` } }, 16)
				bar(lc, "Xp", UDim2.fromOffset(18, 54), UDim2.new(1, -18 - wide, 0, 34), if nxt then (xp - now.xp) / (nxt.xp - now.xp) else 1, ORANGE, if nxt then `{Ui.commas(xp)} / {Ui.commas(nxt.xp)} XP` else "TOP LEVEL")
				if nxt then
					words(lc, `LEVEL {lv + 1}`, 18, { Name = "NextLevel", TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 10), Size = UDim2.fromOffset(200, 26) })
					local things: { any } = {}
					for _, e in nxt.emblems or {} do
						table.insert(things, { "emblem", e })
					end
					if nxt.banner then
						table.insert(things, { "banner", nxt.banner })
					end
					if nxt.glow then
						table.insert(things, { "glow", nxt.glow })
					end
					local sizes = { emblem = 52, banner = 80, glow = 80 }
					local total = (#things - 1) * 8
					for _, t in things do
						total += sizes[t[1]]
					end
					local tx = 100 - total / 2
					local box = Ui.new("Frame", { Name = "Opens", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 38), Size = UDim2.fromOffset(200, 52), BackgroundTransparency = 1, Parent = lc })
					for _, t in things do
						if t[1] == "emblem" then
							Crew.crest(box, { emblem = t[2], color = c.color }, 52, UDim2.fromOffset(tx, 0))
						else
							local p = Ui.new("Frame", { Name = t[2], Position = UDim2.fromOffset(tx, 2), Size = UDim2.fromOffset(80, 48), BackgroundColor3 = if t[1] == "banner" then hex(c.color) else Color3.fromHex("#3d4f63"), Parent = box }, { Ui.corner(12), Ui.stroke(3, Ui.WHITE) })
							p:SetAttribute("Flat", true)
							if t[1] == "banner" then
								Banner.draw(p, t[2], 48, 12)
							else
								Crew.glowText(bold(p, c.tag, 24, { Name = "Sample", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) }), t[2], c.color)
							end
						end
						tx += sizes[t[1]] + 8
					end
				end
			end
			-- The war, with one button to it.
			if war then
				local tz = card(list, nextOrder(), 92, "WarTeaser", Color3.fromHex("#e57373"), Color3.fromHex("#fff3f2"))
				local gap = x.us.score - x.them.score
				Crew.crest(tz, x.us, 56, UDim2.fromOffset(18, 18))
				local sx = 88
				local us = words(tz, Ui.commas(x.us.score), 40, { TextColor3 = if gap < 0 then RED elseif gap > 0 then GREEN else Ui.INK, Position = UDim2.fromOffset(sx, 22) })
				sx += us.Size.X.Offset + 14
				local vs = words(tz, "VS", 24, { TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(sx, 30) })
				sx += vs.Size.X.Offset + 14
				local them = words(tz, Ui.commas(x.them.score), 40, { Position = UDim2.fromOffset(sx, 22) })
				sx += them.Size.X.Offset + 8
				Crew.crest(tz, x.them, 56, UDim2.fromOffset(sx, 18))
				bigButton(tz, "ToWar", "⚔️ TO WAR", "red", UDim2.fromOffset(220, 60), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
					Sfx.click()
					show("war")
				end, 26)
			end
			-- Crew luck (RollOdds.FRIEND_LUCK for each crewmate in this server) and crew chat.
			local lp = Players.LocalPlayer
			local canChat = lp ~= nil and lp:GetAttribute("CanChat") == true
			local rowHolder = Ui.new("Frame", { Name = "LuckRow", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 96), BackgroundTransparency = 1, Parent = list }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local here = #(res.here or {})
			local pct = math.min(20, 5 * here)
			local luck = Ui.new("Frame", { Name = "Luck", LayoutOrder = 1, Size = UDim2.new(if canChat then 0.5 else 1, if canChat then -7 else 0, 0, 90), BackgroundColor3 = Ui.WHITE, Parent = rowHolder }, {
				Ui.corner(18),
				Ui.stroke(3, Ui.EDGE),
			})
			Ui.text({ Text = "🍀", TextSize = 40, Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(52, 90), Parent = luck })
			words(luck, if here > 0 then `+{pct}% LUCK` else "+5% LUCK", 26, { Name = "LuckPct", TextColor3 = GREEN, Position = UDim2.fromOffset(74, 14), Size = UDim2.new(1, -84, 0, 32) })
			words(luck, if here == 1 then "1 CREWMATE HERE" elseif here > 1 then `{here} CREWMATES HERE` else "FOR EACH CREWMATE HERE", 18, { Position = UDim2.fromOffset(74, 50), Size = UDim2.new(1, -84, 0, 26) })
			if canChat then
				local chat = Ui.new("Frame", { Name = "CrewChat", LayoutOrder = 2, Size = UDim2.new(0.5, -7, 0, 90), BackgroundColor3 = Ui.WHITE, Parent = rowHolder }, {
					Ui.corner(18),
					Ui.stroke(3, Ui.EDGE),
				})
				Ui.text({ Text = "💬", TextSize = 38, Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(50, 90), Parent = chat })
				words(chat, "CREW CHAT", 24, { Position = UDim2.fromOffset(70, 0), Size = UDim2.new(1, -200, 1, 0) })
				bigButton(chat, "OpenChat", "OPEN", "garage", UDim2.fromOffset(116, 54), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
					kit.ctx.close()
					pcall(function()
						game:GetService("StarterGui"):SetCore("ChatActive", true)
					end)
					-- Typing goes to the crew's own channel (server/CrewChat), not to everyone.
					pcall(function()
						local chatService = game:GetService("TextChatService")
						local channel = chatService:FindFirstChild(`Crew {c.tag}`)
						local input = chatService:FindFirstChildOfClass("ChatInputBarConfiguration")
						if channel and input then
							(input :: any).TargetTextChannel = channel
						end
					end)
				end, 22)
			end
			-- The crew's news (server/CrewNews).
			local news = res.news or {}
			if #news > 0 then
				local nc = card(list, nextOrder(), 62 + #news * 40, "News")
				words(nc, "📣 CREW NEWS", 24, { Position = UDim2.fromOffset(18, 14) })
				local now = os.time()
				for i, n in news do
					local y = 54 + (i - 1) * 40
					Ui.text({ Text = n.icon or "⭐", TextSize = 24, Position = UDim2.fromOffset(16, y), Size = UDim2.fromOffset(34, 36), Parent = nc })
					local who = words(nc, n.name or "", 20, { Position = UDim2.fromOffset(56, y + 2), Size = UDim2.fromOffset(math.min(240, math.ceil(Ui.textWidth(n.name or "", 20)) + 6), 32) })
					Ui.text({ Text = n.text or "", Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(56 + who.Size.X.Offset + 6, y), Size = UDim2.new(1, -(56 + who.Size.X.Offset + 6) - 90, 0, 36), Parent = nc })
					local ago = math.max(0, now - (n.at or now))
					local agoText = if ago < 3600 then `{math.max(1, ago // 60)}M` elseif ago < 86400 then `{ago // 3600}H` else `{ago // 86400}D`
					words(nc, agoText, 18, { TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, y + 4), Size = UDim2.fromOffset(70, 28) })
				end
			end

		-- ── WAR ──
		elseif view == "war" then
			if #rivals > 0 then
				showdown()
			end
			if not x then
				local none = card(list, nextOrder(), 150, "NoWar")
				Ui.text({ Text = "⚔️", TextSize = 48, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 56), Parent = none })
				words(none, "YOUR FIRST WAR STARTS SOON", 26, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 0, 34) })
				chip(none, "⏱️", left(battle and battle.left or 0), 18, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112) })
				none.Size = UDim2.new(1, 0, 0, 166)
			else
				local rules = battle.rules or {}
				local us, them = x.us, x.them
				-- The score: both crews, the bar, who's ahead, the time left.
				local sc = card(list, nextOrder(), 158, "Battle")
				Crew.crest(sc, us, 64, UDim2.fromOffset(18, 14))
				words(sc, us.tag, 22, { Name = "UsName", Position = UDim2.fromOffset(94, 12) })
				words(sc, Ui.commas(us.score), 46, { Name = "UsScore", Position = UDim2.fromOffset(94, 36) })
				bold(sc, "VS", 40, { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(80, 44) })
				chip(sc, "⏱️", left(battle.left or 0), 18, { Name = "Left", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52) })
				Crew.crest(sc, them, 64, UDim2.new(1, -82, 0, 14))
				words(sc, if them.bot then `{them.tag} STREET CREW` else them.tag, 22, { Name = "ThemName", TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -94, 0, 12), Size = UDim2.new(0.5, -150, 0, 30) })
				words(sc, Ui.commas(them.score), 46, { Name = "ThemScore", TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -94, 0, 36), Size = UDim2.fromOffset(160, 54) })
				local total = us.score + them.score
				local gap = us.score - them.score
				local status = if gap > 0 then `WINNING BY {Ui.commas(gap)}` elseif gap < 0 then `BEHIND BY {Ui.commas(-gap)}` else "NECK AND NECK"
				bar(sc, "Tug", UDim2.fromOffset(18, 104), UDim2.new(1, -36, 0, 36), if total > 0 then us.score / total else 0.5, { us.color or "#ff7043", us.color or "#ff7043" }, status, hex(them.color or "#546e7a"))

				-- One card, one button: the rival to race next.
				local leftN = battle.attacksLeft or 0
				local nr = card(list, nextOrder(), 176, "NextRace", Color3.fromHex("#43a047"), Color3.fromHex("#f3fff0"))
				local revenge = target and target.revenge and target.stars < 3
				local tagText = if revenge then "🔥 REVENGE RACE" elseif target and target.stars == 3 then "🔁 REMATCH" else "YOUR NEXT RACE"
				local tw = math.ceil(Ui.textWidth(tagText, 17)) + 24
				local tagF = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(18, 12), Size = UDim2.fromOffset(tw, 32), BackgroundColor3 = if revenge then Color3.fromHex("#ff6d00") else Ui.INK, Parent = nr }, { Ui.corner(14) })
				tagF:SetAttribute("Flat", true)
				words(tagF, tagText, 17, { TextColor3 = if revenge then Ui.WHITE else Color3.fromHex("#ffd54f"), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
				if target then
					carDisc(nr, target.model, target.color, 92, UDim2.fromOffset(18, 54))
					words(nr, string.upper(target.name), 30, { Name = "RivalName", Position = UDim2.fromOffset(130, 56), Size = UDim2.new(1, -380, 0, 40) })
					local ux = 130
					local upTo = words(nr, "UP TO", 20, { Position = UDim2.fromOffset(ux, 106) })
					ux += upTo.Size.X.Offset + 6
					stars(nr, 3, 24, UDim2.fromOffset(ux, 106))
					ux += 88
					words(nr, `+{3 * (rules.starPoints or 5)}`, 24, { TextColor3 = GREEN, Position = UDim2.fromOffset(ux, 104) })
					local can = leftN > 0
					local _, face = bigButton(nr, "WarRace", "🏁 RACE", if can then "green" else "grey", UDim2.fromOffset(220, 78), UDim2.new(1, -18, 0, 40), Vector2.new(1, 0), function()
						if can then
							Sfx.click()
							RaceMenu.start(kit.ctx, "war", { target = target.id }, "hub")
						else
							kit.toast("No war races left today")
						end
					end, 38)
					if can then
						Ui.shine(face, 3)
					end
					words(nr, if can then `🎟 {leftN} LEFT TODAY` else `🎟 BACK IN {left0(battle.dayLeft or 0)}`, 18, { Name = "Tickets", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -128, 0, 128), Size = UDim2.fromOffset(240, 28) })
				else
					words(nr, "THEIR RACERS HAVE NO CARS YET", 24, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 40) })
				end

				-- What winning pays: one crew chest, the exact items, for anyone with enough points.
				local min = rules.minPoints or 20
				local ww = card(list, nextOrder(), 118, "WinWar")
				local paid = x.mine >= min
				words(ww, "🏆 WIN THE WAR", 24, { Position = UDim2.fromOffset(18, if paid then 23 else 9) })
				if paid then
					words(ww, "✔ YOUR CHEST IS IN", 20, { Name = "Mine", TextColor3 = GREEN, Position = UDim2.fromOffset(18, 64) })
				else
					words(ww, "YOUR POINTS", 18, { Position = UDim2.fromOffset(18, 41) })
					bar(ww, "Mine", UDim2.fromOffset(18, 71), UDim2.fromOffset(230, 30), x.mine / math.max(1, min), LIME, `{x.mine} / {min}`)
				end
				payTiles(ww, 84, UDim2.new(1, -18, 0.5, 0), Vector2.new(1, 0.5))

				-- Their racers: tap one to race them instead.
				if #theirs > 0 then
					local cols = 4
					local rowsN = math.ceil(#theirs / cols)
					local rc = card(list, nextOrder(), 62 + rowsN * 84, "Racers")
					words(rc, "🎯 THEIR RACERS", 24, { Position = UDim2.fromOffset(18, 14) })
					local grid = Ui.new("Frame", { Name = "Grid", Position = UDim2.fromOffset(12, 54), Size = UDim2.new(1, -24, 0, rowsN * 84), BackgroundTransparency = 1, Parent = rc })
					for i, sp in theirs do
						local col, row = (i - 1) % cols, (i - 1) // cols
						local on = target ~= nil and sp.id == target.id
						local tile = Ui.new("TextButton", { Name = `Spot{sp.id}`, Text = "", AutoButtonColor = false, Position = UDim2.new(col / cols, 6, 0, row * 84 + 2), Size = UDim2.new(1 / cols, -12, 0, 72), BackgroundColor3 = if on then Color3.fromHex("#e8f8e6") else Color3.fromHex("#f3f7fd"), Parent = grid }, {
							Ui.corner(16),
							Ui.stroke(3, if on then Color3.fromHex("#43a047") else Ui.EDGE),
						})
						tile:SetAttribute("Flat", true)
						carDisc(tile, sp.model, sp.color, 54, UDim2.fromOffset(9, 9))
						local nameL = words(tile, sp.name, Ui.fitSize(sp.name, 18, 104, 13, Ui.TITLE_ENUM), { Position = UDim2.fromOffset(72, 8), Size = UDim2.new(1, -78, 0, 28) })
						nameL:SetAttribute("TitleFace", true) -- (a long name shrinks to its tile, in the same face)
						stars(tile, sp.stars, 18, UDim2.fromOffset(72, 40))
						tile.Activated:Connect(function()
							Sfx.click()
							state.pick = sp.id
							state.cached = true
							redraw()
						end)
					end
				end
			end
			-- The war log: the last wars, newest first.
			local log = (battle and battle.log) or {}
			if #log > 0 then
				local lc = card(list, nextOrder(), 64 + #log * 46, "WarLog")
				words(lc, "📜 WAR LOG", 24, { Position = UDim2.fromOffset(18, 14) })
				chip(lc, nil, recordText(battle.record), 18, { Name = "Record", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 13) })
				for i, wr in log do
					local y = 58 + (i - 1) * 46
					local icon = if wr.result == "win" then "🏆" elseif wr.result == "loss" then "💥" else "🤝"
					local row = Ui.new("Frame", { Name = `War{i}`, Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 42), BackgroundTransparency = 1, Parent = lc })
					Ui.text({ Text = icon, TextSize = 24, Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(34, 42), Parent = row })
					words(row, `VS {wr.rival.emblem} {wr.rival.tag}`, 20, { Position = UDim2.fromOffset(44, 4), Size = UDim2.new(1, -200, 0, 34) })
					words(row, `{Ui.commas(wr.us)} - {Ui.commas(wr.them)}`, 22, { TextColor3 = if wr.result == "win" then GREEN elseif wr.result == "loss" then RED else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(150, 34) })
				end
			end
			if #rivals == 0 then
				showdown()
			end

		-- ── CHESTS ──
		elseif view == "chests" then
			for _, ch in ready do
				chestCard(list, nextOrder(), ch, open)
			end
			-- This week's crew chest: the crew's bar, the player's own, what's inside, its button.
			local goal = res.goal
			local w = goal and goal.current
			if w then
				local min = (goal.rules and goal.rules.minPoints) or 30
				local isReady = goalReady(res)
				local cc = card(list, nextOrder(), 250, "Chest", if isReady then Color3.fromHex("#43a047") else nil)
				Ui.text({ Text = if w.opened then "📭" else "🧰", TextSize = 64, Position = UDim2.fromOffset(14, 33), Size = UDim2.fromOffset(84, 84), Parent = cc })
				words(cc, "CREW CHEST", 26, { Position = UDim2.fromOffset(110, 16) })
				chip(cc, "⏱️", left(goal.left or 0), 18, { Name = "Left", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 13) })
				words(cc, "CREW", 18, { Position = UDim2.fromOffset(110, 61), Size = UDim2.fromOffset(70, 30) })
				bar(cc, "Bar", UDim2.fromOffset(184, 60), UDim2.new(1, -202, 0, 32), w.points / math.max(1, w.target), if w.reached then LIME else ORANGE, `{Ui.commas(w.points)} / {Ui.commas(w.target)}`)
				words(cc, "YOU", 18, { Position = UDim2.fromOffset(110, 103), Size = UDim2.fromOffset(70, 30) })
				bar(cc, "MineBar", UDim2.fromOffset(184, 102), UDim2.new(1, -202, 0, 32), math.min(w.mine, min) / math.max(1, min), LIME, `{math.min(w.mine, min)} / {min}`)
				words(cc, "INSIDE", 18, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(14, 177), Size = UDim2.fromOffset(84, 30) })
				payTiles(cc, 76, UDim2.fromOffset(110, 154))
				local text, colors = "🔒", "grey"
				if w.opened then
					text, colors = "✔ OPENED", "white"
				elseif isReady then
					text, colors = "OPEN", "green"
				end
				local _, face = bigButton(cc, "Open", text, colors, UDim2.fromOffset(160, 64), UDim2.new(1, -18, 0, 162), Vector2.new(1, 0), function()
					if isReady then
						open("crewChest", w.week)
					elseif not w.opened then
						kit.toast(if w.mine < min then `Add {min - w.mine} more points to earn your chest` else "Fill the crew goal to open it")
					end
				end, if isReady then 30 else 24)
				if isReady then
					Ui.shine(face)
				end
			end
			-- The war chest track: the crew's score climbing to par, a chest at each tier.
			if x and x.par and x.tiers then
				local tr = card(list, nextOrder(), 156, "WarTrack")
				words(tr, "⚔️ WAR CHESTS", 24, { Position = UDim2.fromOffset(18, 14) })
				words(tr, `{Ui.commas(x.us.score)} / {Ui.commas(x.par)}`, 22, { Name = "Par", TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 16), Size = UDim2.fromOffset(200, 30) })
				local line = Ui.new("Frame", { Name = "Line", Position = UDim2.fromOffset(18, 70), Size = UDim2.new(1, -59, 0, 30), BackgroundTransparency = 1, Parent = tr })
				bar(line, "Bar", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), x.us.score / math.max(1, x.par), { x.us.color or "#ff7043", x.us.color or "#ff7043" })
				for _, t in x.tiers do
					local f = t.need / math.max(1, x.par)
					local mk = Ui.new("Frame", { Name = `Tier{t.tier}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(f, 0, 0.5, 23), Size = UDim2.fromOffset(56, 94), BackgroundTransparency = 1, ZIndex = 4, Parent = line })
					Ui.text({ Text = if t.claimed then "📭" else "🧰", TextSize = 40, Size = UDim2.fromOffset(56, 48), ZIndex = 4, Parent = mk })
					words(mk, if t.claimed then "✔" else Ui.commas(t.need), 18, { TextColor3 = if t.reached then GREEN else Ui.INK, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 54), Size = UDim2.fromOffset(56, 24), ZIndex = 4 })
				end
			end
			if #ready == 0 and not (res.goal and res.goal.current) then
				kit.note(list, nextOrder(), "No chests yet. Play to fill the crew goal!")
			end

		-- ── DRIVERS ──
		elseif view == "drivers" then
			local sub = state.sub or "drivers"
			local segRow = Ui.new("Frame", { Name = "SubRow", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, Parent = list })
			Ui.seg(segRow, { Name = "Sub", Size = UDim2.new(1, 0, 0, 46), TextSize = 20 }, {
				{ id = "drivers", label = "👥 DRIVERS" },
				{ id = "ladder", label = "🏁 LADDER" },
				{ id = "parts", label = "⚙️ PARTS" },
				{ id = "invite", label = "🤝 INVITE" },
			}, sub, function(id: string)
				state.sub = id
				state.cached = true
				redraw()
			end)
			-- Who can invite, as the server has it (Crews.canInvite), and whether there's room.
			local crewFull = (sum.members or 0) >= c.cap
			local canInvite = officer or c.joinMode == "open"
			-- Each driver's points towards the goal this week.
			local goalPts: { [number]: number } = {}
			for _, g in (res.goal and res.goal.current and res.goal.current.members) or {} do
				goalPts[g.id] = g.points
			end
			local here: { [number]: boolean } = {}
			for _, id in res.here or {} do
				here[id] = true
			end
			if sub == "drivers" then
				-- Join requests, for the Leader and Co-Leaders.
				if officer then
					for _, r in requests do
						local row = card(list, nextOrder(), 92, `Request{r.id}`, Color3.fromHex("#ffb300"), Ui.WHITE)
						Ui.text({ Text = "✋", TextSize = 32, Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(60, 92), Parent = row })
						words(row, r.name, 24, { Position = UDim2.fromOffset(92, 7), Size = UDim2.new(1, -264, 0, 32) })
						chips(row, 92, 42, { { nil, `LVL {r.level}` }, { "⚡", Ui.commas(r.power or 0) } }, 16)
						bigButton(row, "Yes", "✔", "green", UDim2.fromOffset(64, 56), UDim2.new(1, -94, 0.5, 2), Vector2.new(1, 0.5), function()
							call("crewRespond", { id = r.id, yes = true })
						end, 26)
						bigButton(row, "No", "✖", "white", UDim2.fromOffset(64, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
							call("crewRespond", { id = r.id, yes = false })
						end, 24)
					end
				end
				-- The drivers: Leader, Co-Leaders, Members; strongest garage first in each.
				local members = {}
				for uid, m in c.members do
					local row = table.clone(m)
					row.id = tonumber(uid)
					table.insert(members, row)
				end
				table.sort(members, function(a, b)
					local ra, rb = RANKS[a.role].order, RANKS[b.role].order
					if ra ~= rb then
						return ra < rb
					end
					return (a.power or 0) > (b.power or 0)
				end)
				for _, m in members do
					local mine = m.id == me
					local row = card(list, nextOrder(), 92, `Member{m.id}`)
					Ui.new("TextButton", { Name = "OpenCard", Text = "", BackgroundTransparency = 1, ZIndex = 0, Size = UDim2.fromScale(1, 1), Parent = row }).Activated:Connect(function()
						kit.card(m.id, m.name, m.town)
					end)
					-- Their face, green dot while they're here, and the Leader's or Co-Leader's badge.
					local av = kit.avatar(row, m.name, m.id, here[m.id] == true or mine, 60, UDim2.fromOffset(18, 16))
					if m.role ~= "member" then
						local rb = Ui.new("Frame", { Name = "Rank", Position = UDim2.fromOffset(-6, -6), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = av }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
						Ui.text({ Text = RANKS[m.role].icon, TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = rb })
					end
					-- What the Leader and Co-Leaders can do to them, in words, on a second line the row's ⚙️
					-- opens (three bare icons on every row were easy to press by mistake).
					local tools = {}
					local function sure(key: string, again: () -> ())
						if state.confirm == key then
							state.confirm, state.manage = nil, nil
							again()
						else
							state.confirm, state.cached = key, true
							redraw()
						end
					end
					if not mine and role == "leader" then
						if m.role == "member" then
							table.insert(tools, { "🎖️ CO-LEADER", "Make Co-Leader", "white", function()
								state.manage = nil
								call("crewRank", { id = m.id, rank = "co_leader" })
							end })
						else
							table.insert(tools, { "🛡️ MEMBER", "Make Member", "white", function()
								state.manage = nil
								call("crewRank", { id = m.id, rank = "member" })
							end })
						end
						local key = `lead{m.id}`
						table.insert(tools, { if state.confirm == key then "SURE?" else "👑 LEADER", "Make Leader", if state.confirm == key then "tab" else "white", function()
							sure(key, function()
								call("crewRank", { id = m.id, rank = "leader" })
							end)
						end })
					end
					if not mine and (role == "leader" or (role == "co_leader" and m.role == "member")) then
						local key = `kick{m.id}`
						table.insert(tools, { if state.confirm == key then "SURE?" else "✖ REMOVE", "Remove", "red", function()
							sure(key, function()
								call("crewKick", m.id)
							end)
						end })
					end
					local managing = #tools > 0 and state.manage == m.id
					if managing then
						row.Size = UDim2.new(1, 0, 0, 164)
						local line = Ui.new("Frame", { Name = "Manage", Position = UDim2.fromOffset(18, 95), Size = UDim2.new(1, -36, 0, 54), BackgroundTransparency = 1, Parent = row })
						local n = #tools
						for i, t in tools do
							bigButton(line, t[2], t[1], t[3], UDim2.new(1 / n, -12 * (n - 1) / n, 0, 50), UDim2.new((i - 1) / n, 12 * (i - 1) / n, 0, 0), Vector2.zero, t[4], 19)
						end
					end
					-- Buttons from the right: GO (their town), then ⚙️.
					local buttons = {}
					if not mine then
						table.insert(buttons, { "🏠 VISIT", "Go", "garage", 132, function()
							if kit.visit then
								kit.visit(m.id)
							end
						end })
					end
					if #tools > 0 then
						table.insert(buttons, { "⚙️", "ManageDriver", if managing then "tab" else "white", 58, function()
							state.manage = if managing then nil else m.id
							state.confirm, state.cached = nil, true
							redraw()
						end })
					end
					local right = 18
					for _, b in buttons do
						bigButton(row, b[2], b[1], b[3], UDim2.fromOffset(b[4], 54), UDim2.new(1, -right, 0, 21), Vector2.new(1, 0), b[5], if b[2] == "Go" then 22 else 24)
						right += b[4] + 12
					end
					local nameText = if mine then `{m.name} (YOU)` else m.name
					words(row, nameText, 24, { Name = "DriverName", Position = UDim2.fromOffset(92, 7), Size = UDim2.new(1, -92 - right, 0, 32) })
					chips(row, 92, 42, { { nil, `LVL {m.level or 1}` }, { "⚡", Ui.commas(m.power or 0) }, { "🧰", Ui.commas(goalPts[m.id] or 0) } }, 16)
				end
				if canInvite and not crewFull then
					local more = Ui.new("Frame", { Name = "MoreDrivers", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 68), BackgroundTransparency = 1, Parent = list })
					bigButton(more, "InviteDrivers", "+ INVITE DRIVERS", "green", UDim2.new(1, 0, 0, 58), UDim2.fromOffset(0, 5), Vector2.zero, function()
						state.sub, state.cached = "invite", true
						if list:IsA("ScrollingFrame") then
							list.CanvasPosition = Vector2.zero
						end
						redraw()
					end, 24)
				end
			elseif sub == "invite" then
				invitePeople(list, nextOrder(), kit, c, if crewFull then "YOUR CREW IS FULL" elseif not canInvite then "ONLY THE LEADER OR A CO-LEADER CAN INVITE" else nil)
			elseif sub == "ladder" then
				-- The crew ladder (web CrewLadder): every crewmate's ghost by best run; RACE runs it.
				local ladder = Ui.new("Frame", { Name = "Ladder", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Parent = list }, {
					Ui.new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				local ladderNote = words(ladder, "LOADING THE LADDER…", 20, { TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 50) })
				task.spawn(function()
					local okL, lad = Remote.social("crewLadder", nil, true)
					if not ladder.Parent then
						return
					end
					if not okL then
						Ui.setText(ladderNote, "COULDN'T LOAD THE LADDER")
						return
					end
					ladderNote:Destroy()
					local MEDAL = { "🥇", "🥈", "🥉" }
					local place = 0
					for i, r in lad.rows do
						-- Equal real times share a place (web ladderPlaces).
						local prev = lad.rows[i - 1]
						if not (prev and r.t and not r.par and prev.t == r.t and not prev.par) then
							place = i
						end
						local row = card(ladder, i, 84, `Rung{r.id}`)
						local real = r.t ~= nil and not r.par
						if real and MEDAL[place] then
							Ui.text({ Text = MEDAL[place], TextSize = 34, Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(60, 84), Parent = row })
						else
							words(row, `{place}`, 26, { TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(18, 24), Size = UDim2.fromOffset(60, 36) })
						end
						words(row, if r.id == me then "YOU" else r.name, 24, { Position = UDim2.fromOffset(92, 5), Size = UDim2.new(1, -426, 0, 32) })
						if r.car then
							chips(row, 92, 37, { { "🚗", r.car }, { nil, `PI {r.pi or 0}` } }, 15)
						else
							words(row, "NO CAR YET", 18, { TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(92, 42) })
						end
						words(row, if r.t == nil then "-" elseif r.par then "NO TIME" else `{string.format("%.3f", r.t)}S`, 24, { Name = "Time", TextColor3 = if real then Ui.INK else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -184, 0, 24), Size = UDim2.fromOffset(130, 36) })
						if r.id ~= me then
							bigButton(row, "Race", `🏁 ⛽{lad.fuel}`, if r.t then "green" else "grey", UDim2.fromOffset(150, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
								if r.t then
									RaceMenu.start(kit.ctx, "ghost", { vs = r.id }, "ghost")
								end
							end, 22)
						end
					end
					ladder.Size = UDim2.new(1, 0, 0, #lad.rows * 98)
				end)
			else
				-- Part requests (web CrewPartsTile): ask once a day, give crewmates a part each.
				local asks = res.parts or {}
				local mineAsk = nil
				for _, a in asks do
					if a.id == me then
						mineAsk = a
					end
				end
				local askRow = card(list, nextOrder(), 92, "MyAsk")
				Ui.text({ Text = "⚙️", TextSize = 36, Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(60, 92), Parent = askRow })
				if mineAsk then
					words(askRow, "YOUR ASK", 24, { Position = UDim2.fromOffset(92, 7) })
					bar(askRow, "Given", UDim2.fromOffset(92, 45), UDim2.new(1, if mineAsk.given >= mineAsk.want then -278 else -110, 0, 30), mineAsk.given / math.max(1, mineAsk.want), LIME, `{mineAsk.given} / {mineAsk.want}`)
					if mineAsk.given >= mineAsk.want then
						words(askRow, "✔ FILLED", 22, { TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(160, 32) })
					end
				else
					words(askRow, "ASK FOR 10 PARTS TODAY", 24, { Position = UDim2.fromOffset(92, 0), Size = UDim2.new(1, -278, 1, 0) })
					bigButton(askRow, "AskParts", "ASK", "green", UDim2.fromOffset(150, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
						call("crewPartsAsk")
					end, 24)
				end
				for _, a in asks do
					if a.id ~= me then
						local row = card(list, nextOrder(), 92, `PartAsk{a.id}`)
						local full = a.given >= a.want
						words(row, a.name, 24, { Position = UDim2.fromOffset(18, 7), Size = UDim2.new(1, -204, 0, 32) })
						bar(row, "Given", UDim2.fromOffset(18, 45), UDim2.new(1, -204, 0, 30), a.given / math.max(1, a.want), LIME, `{a.given} / {a.want}`)
						if full then
							words(row, "✔", 30, { TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(150, 40) })
						else
							bigButton(row, "Give", "GIVE ⚙️1", if a.mine >= 5 then "grey" else "garage", UDim2.fromOffset(150, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
								call("crewPartGive", a.id)
							end, 22)
						end
					end
				end
				if #asks <= (if mineAsk then 1 else 0) then
					kit.note(list, nextOrder(), "Nobody else has asked for parts today.")
				end
			end

		-- ── SETTINGS (the ⚙️) ──
		else
			if officer then
				local panel = card(list, nextOrder(), 10, "Settings")
				words(panel, "⚙️ CREW SETTINGS", 26, { Position = UDim2.fromOffset(18, 12) })
				local look, y, motto = lookEditor(panel, 60, c, CrewLevels.of(res.hq and res.hq.xp), kit.toast)
				bigButton(panel, "Save", "SAVE", "green", UDim2.new(1, -36, 0, 56), UDim2.fromOffset(18, y), Vector2.zero, function()
					look.motto = motto.Text
					call("crewSettings", look, function()
						kit.toast("Crew settings saved")
					end)
				end, 24)
				panel.Size = UDim2.new(1, 0, 0, y + 74)
			end
			-- Leave.
			local members = {}
			for uid, m in c.members do
				local row = table.clone(m)
				row.id = tonumber(uid)
				table.insert(members, row)
			end
			local leaveRow = Ui.new("Frame", { Name = "LeaveRow", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 72), BackgroundTransparency = 1, Parent = list })
			local heirNote = ""
			if role == "leader" and #members > 1 then
				local h = nil
				for _, m in members do
					if m.id ~= me and (not h or RANKS[m.role].order < RANKS[h.role].order or (m.role == h.role and m.at < h.at)) then
						h = m
					end
				end
				heirNote = if h then ` ({h.name} will lead)` else ""
			end
			bigButton(leaveRow, "Leave", if state.confirm == "leave" then "TAP AGAIN TO LEAVE" else "🚪 LEAVE CREW", "red", UDim2.fromOffset(320, 58), UDim2.new(0.5, 0, 0, 6), Vector2.new(0.5, 0), function()
				if state.confirm == "leave" then
					state.confirm = nil
					call("crewLeave", nil, function()
						state.view = "home"
						kit.toast(`You left {c.name}{heirNote}`)
					end)
				else
					state.confirm = "leave"
					kit.toast(if #members <= 1 then "You're the last one: leaving closes the crew. Tap again to leave." else `Tap Leave again to leave{heirNote}`)
					state.cached = true
					redraw()
				end
			end, 22)
		end
	end

	-- Switching views draws what's loaded at once; anything else asks the server first.
	if state.cached and state.res then
		state.cached = nil
		render(state.res)
		return
	end
	state.cached = nil
	local loading = words(list, "FINDING CREWS…", 20, { Name = "Loading", TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 50) })
	task.spawn(function()
		local ok, res = Remote.social("crew", state.q, true)
		if not mark.Parent or not loading.Parent then
			return
		end
		loading:Destroy()
		if not ok then
			kit.note(list, 1, "Couldn't load crews right now. Try again in a moment.")
			return
		end
		state.res = res
		render(res)
	end)
end

return Crew
