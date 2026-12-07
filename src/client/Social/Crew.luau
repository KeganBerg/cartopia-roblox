--!strict
-- The Social menu's Crew tab, as the web game's crew screens (ui/Social.tsx): without a crew, the
-- crews to join (search by name or tag) and "Start a crew" ($2,000 and a Crew House); in one, the
-- crew's banner, its drivers by rank, join requests and settings for its Leader and Co-Leaders,
-- and Leave (server/Crews).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local data = require(Game.data) :: any
local store = require(Game.store) :: any
local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local RaceMenu = require(script.Parent.Parent.RaceMenu)
local Thumb = require(script.Parent.Parent.Thumb)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Crew = {}

local RANKS = {
	leader = { icon = "👑", label = "Leader", order = 0 },
	co_leader = { icon = "🎖️", label = "Co-Leader", order = 1 },
	member = { icon = "🛡️", label = "Member", order = 2 },
}
local MODES = {
	{ id = "open", icon = "🔓", label = "Open" },
	{ id = "request", icon = "✋", label = "Request" },
	{ id = "closed", icon = "🔒", label = "Closed" },
}
local MODE_ICON = { open = "🔓", request = "✋", closed = "🔒" }

local function hex(h: string): Color3
	local ok, c = pcall(Color3.fromHex, h)
	return if ok then c else Color3.fromHex("#ff7043")
end

local function money(n: number): string
	return `${Ui.commas(n)}`
end

-- The crew's badge: its emblem on a circle of its colour.
function Crew.crest(parent: Instance, c: any, size: number, pos: UDim2?): Frame
	local f = Ui.new("Frame", { Name = "Crest", Position = pos or UDim2.new(), Size = UDim2.fromOffset(size, size), BackgroundColor3 = hex(c.color or "#ff7043"), Parent = parent }, {
		Ui.round(),
		Ui.stroke(2, Ui.WHITE),
	})
	Ui.text({ Text = c.emblem or "🏁", TextSize = math.floor(size * 0.55), Size = UDim2.fromScale(1, 1), Parent = f })
	return f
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

local function box(parent: Instance, order: number, h: number, name: string?): Frame
	return Ui.new("Frame", { Name = name or "Box", LayoutOrder = order, Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(12),
		Ui.stroke(2, Color3.fromHex("#e0e0e0")),
	})
end

-- "3d 4h", "5h": how long until the week ends (web CrewGoal's left()).
local function left(seconds: number): string
	local h = math.max(1, math.ceil(seconds / 3600))
	if h > 24 then
		return if h % 24 > 0 then `{h // 24}d {h % 24}h` else `{h // 24}d`
	end
	return `{h}h`
end

-- What a crew chest pays at the player's level (data.CREW_CHEST).
local function chestPay(): string
	local level = store.useGame.getState().level or 1
	local pay = data.payAt(data.CREW_CHEST, level)
	return `{money(pay.coins)} · 💎 {data.CREW_CHEST.bucks} · ⚙ {data.CREW_CHEST.parts}`
end

-- A chest row: its icon, name, what it pays (or what's missing) and its button.
local function chestRow(parent: Instance, order: number, name: string, title: string, sub: string, button: string, kind: string, onOpen: (() -> ())?): Frame
	local row = box(parent, order, 58, name)
	Ui.text({ Text = if button == "✔" then "📭" else "🧰", TextSize = 28, Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(44, 58), Parent = row })
	Ui.text({ Text = title, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 9), Size = UDim2.new(1, -160, 0, 20), Parent = row })
	Ui.text({ Name = "Pay", Text = sub, Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(56, 30), Size = UDim2.new(1, -160, 0, 17), Parent = row })
	if button == "✔" then
		Ui.text({ Text = "✔", TextSize = 22, TextColor3 = Color3.fromHex("#43a047"), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(84, 36), Parent = row })
	else
		Ui.buy({ Name = "Open", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(88, 36), Parent = row }, button, kind, onOpen, 16)
	end
	return row
end

-- The crew's weekly goal (web CrewGoalCard): the shared bar, how points are made, and the chest at
-- the end; last week's chest above it while it still waits. open(week) opens a chest.
function Crew.goal(parent: Instance, nextOrder: () -> number, goal: any, open: (string) -> ())
	if not goal then
		return
	end
	local min = goal.rules and goal.rules.minPoints or 30
	if goal.last then
		chestRow(parent, nextOrder(), "LastChest", "Last week's chest", chestPay(), "Open", "green", function()
			open(goal.last.week)
		end)
	end
	local w = goal.current
	if not w then
		return
	end
	local card = box(parent, nextOrder(), 84, "CrewGoal")
	Ui.text({ Text = "🧰 Crew goal", Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(0.6, 0, 0, 20), Parent = card })
	Ui.text({ Name = "Left", Text = `⏱ {left(goal.left or 0)}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 9), Size = UDim2.new(0.4, -12, 0, 18), Parent = card })
	local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -24, 0, 16), BackgroundColor3 = Color3.fromHex("#e3e8ef"), Parent = card }, { Ui.corner(8) })
	local pct = math.clamp(w.points / math.max(1, w.target), 0, 1)
	Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(pct, 1), Visible = pct > 0, BackgroundColor3 = if w.reached then Color3.fromHex("#43a047") else Color3.fromHex("#ffa726"), Parent = bar }, { Ui.corner(8) })
	Ui.text({ Name = "Points", Text = `{Ui.commas(w.points)} / {Ui.commas(w.target)}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 56), Size = UDim2.new(0.5, -12, 0, 18), Parent = card })
	Ui.text({ Text = `🍕 +{data.CREW_POINTS.job} a job · 🏁 +{data.CREW_POINTS.race} a race`, Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 57), Size = UDim2.new(0.5, 0, 0, 17), Parent = card })
	local ready = w.reached and not w.opened and w.mine >= min
	local sub = if w.mine < min and not w.opened then `Add {min - w.mine} more points to earn yours` else chestPay()
	local button = if w.opened then "✔" elseif ready then "Open" else "🔒"
	chestRow(parent, nextOrder(), "Chest", "Crew chest", sub, button, if ready then "green" else "broke", function()
		if ready then
			open(w.week)
		end
	end)
end

-- A crew war's chests from last week (victory, MVP, war chests), while they wait. claim(op, arg)
-- opens one.
function Crew.battleChests(parent: Instance, nextOrder: () -> number, battle: any, claim: (string, any) -> ())
	local last = battle and battle.last
	for _, kind in (last and last.claimable) or {} do
		local title = if kind == "mvp" then "⭐ War MVP chest" else "⚔️ War victory chest"
		chestRow(parent, nextOrder(), if kind == "mvp" then "MvpChest" else "BattleChest", title, chestPay(), "Open", "green", function()
			claim("crewBattleChest", kind)
		end)
	end
	for _, t in (last and last.tiers) or {} do
		if t.claimable then
			chestRow(parent, nextOrder(), `LastWarChest{t.tier}`, `🧰 Last week's war chest {t.tier}`, chestPay(), "Open", "green", function()
				claim("crewWarChest", { week = last.week, tier = t.tier })
			end)
		end
	end
end

-- "3W 1L · 🔥2": a crew's war record.
local function recordText(r: any): string
	return `{r.wins}W {r.losses}L{if r.draws > 0 then ` {r.draws}D` else ""}{if r.streak > 1 then ` · 🔥{r.streak}` else ""}`
end

-- This week's crew battle (web CrewBattle): both crews and their scores, the tug bar, how points
-- are made, the player's points towards a victory chest, and each side's top drivers.
function Crew.battle(parent: Instance, nextOrder: () -> number, battle: any, me: number, heading: (Instance, number, string) -> (), claim: ((string, any) -> ())?, map: (() -> ())?)
	local x = battle and battle.current
	if not x then
		return
	end
	local rules = battle.rules or {}
	heading(parent, nextOrder(), "⚔️ Crew war")
	-- The crew's league (web warLeague): its rating from wins and losses, and the next one up.
	local lg = battle.league
	if lg then
		local leagueRow = box(parent, nextOrder(), 44, "League")
		Ui.text({ Name = "LeagueName", Text = `{lg.icon} {lg.name} league · {Ui.commas(lg.rating)}`, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.55, -12, 1, 0), Parent = leagueRow })
		Ui.text({ Text = if lg.next then `Next {lg.next.icon} {lg.next.name} at {Ui.commas(lg.next.min)}` else "Top league!", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.45, -12, 1, 0), Parent = leagueRow })
	end
	local card = box(parent, nextOrder(), 176, "Battle")
	local us, them = x.us, x.them
	-- The two crews, face to face.
	Crew.crest(card, us, 44, UDim2.fromOffset(12, 12))
	Ui.text({ Name = "UsName", Text = us.tag, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(62, 12), Size = UDim2.new(0.5, -90, 0, 18), Parent = card })
	Ui.text({ Name = "UsScore", Text = Ui.commas(us.score), Body = true, Weight = "heavy", TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(62, 30), Size = UDim2.new(0.5, -90, 0, 26), Parent = card })
	Ui.text({ Text = "VS", TextSize = 18, Stroke = 1.5, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(40, 24), Parent = card })
	Crew.crest(card, them, 44, UDim2.new(1, -56, 0, 12))
	Ui.text({ Name = "ThemName", Text = if them.bot then `{them.tag} · street crew` else them.tag, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -62, 0, 12), Size = UDim2.new(0.5, -90, 0, 18), Parent = card })
	Ui.text({ Name = "ThemScore", Text = Ui.commas(them.score), Body = true, Weight = "heavy", TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -62, 0, 30), Size = UDim2.new(0.5, -90, 0, 26), Parent = card })
	-- The tug bar: our share of the points in our colour, theirs in theirs.
	local bar = Ui.new("Frame", { Name = "Tug", Position = UDim2.fromOffset(12, 66), Size = UDim2.new(1, -24, 0, 14), BackgroundColor3 = hex(them.color or "#546e7a"), ClipsDescendants = true, Parent = card }, { Ui.corner(7) })
	local total = us.score + them.score
	local share = if total > 0 then us.score / total else 0.5
	Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(share, 1), Visible = share > 0, BackgroundColor3 = hex(us.color or "#ff7043"), Parent = bar }, { Ui.corner(7) })
	local gap = us.score - them.score
	local status = if gap > 0 then `Winning by {Ui.commas(gap)}` elseif gap < 0 then `Behind by {Ui.commas(-gap)}` else "Neck and neck"
	Ui.text({ Name = "Status", Text = status, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = if gap > 0 then Color3.fromHex("#2e7d32") elseif gap < 0 then Color3.fromHex("#c62828") else Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 86), Size = UDim2.new(0.5, -12, 0, 18), Parent = card })
	Ui.text({ Name = "Left", Text = `⏱ {left(battle.left or 0)}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 86), Size = UDim2.new(0.5, -12, 0, 18), Parent = card })
	local min = rules.minPoints or 20
	local mine = if x.mine >= min then `Your points: {Ui.commas(x.mine)} ✔ chest if you win` else `Your points: {Ui.commas(x.mine)} · score {min - x.mine} more for a chest`
	Ui.text({ Name = "Mine", Text = mine, Body = true, TextSize = 13, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 110), Size = UDim2.new(1, -24, 0, 17), Parent = card })
	Ui.text({ Text = `🏁 +{rules.race or 1} a race, +{rules.win or 3} a win · ⚔️ live win +{rules.live or 10}, +{rules.h2h or 25} vs {them.tag}`, Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(12, 130), Size = UDim2.new(1, -24, 0, 34), Parent = card })
	-- The war map, under the score.
	if map then
		map()
	end
	-- The top drivers on each side.
	local shown = math.max(math.min(#us.members, 5), math.min(#them.members, 5))
	if shown > 0 then
		local roster = box(parent, nextOrder(), 16 + shown * 22, "Rosters")
		for side, list in { us.members, them.members } do
			for i = 1, math.min(#list, 5) do
				local m = list[i]
				local xPos = if side == 1 then UDim2.new(0, 12, 0, 8 + (i - 1) * 22) else UDim2.new(0.5, 6, 0, 8 + (i - 1) * 22)
				local name = if side == 1 and m.id == me then "You" else m.name
				Ui.text({ Name = `Driver{side}_{i}`, Text = `{if i == 1 then "⭐" else `{i}.`} {name}`, Body = true, Weight = if side == 1 and m.id == me then "heavy" else nil, TextSize = 13, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = xPos, Size = UDim2.new(0.5, -62, 0, 20), Parent = roster })
				Ui.text({ Text = Ui.commas(m.points), Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, Position = xPos + UDim2.new(0.5, -62, 0, 0), Size = UDim2.fromOffset(44, 20), Parent = roster })
			end
		end
	end
	-- The war chest track (web WarTrack): the crew's score climbing to par, a chest at 40% and 100%.
	if x.par and x.tiers then
		local track = box(parent, nextOrder(), 64, "WarTrack")
		Ui.text({ Text = "🧰 War chests", Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(0.5, -12, 0, 18), Parent = track })
		Ui.text({ Name = "Par", Text = `{Ui.commas(us.score)} / {Ui.commas(x.par)}`, Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 7), Size = UDim2.new(0.5, -12, 0, 17), Parent = track })
		-- (The bar stops short of the right edge, where the last chest sits.)
		local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -60, 0, 12), BackgroundColor3 = Color3.fromHex("#e3e8ef"), Parent = track }, { Ui.corner(6) })
		local pct = math.clamp(us.score / math.max(1, x.par), 0, 1)
		Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(pct, 1), Visible = pct > 0, BackgroundColor3 = hex(us.color or "#ff7043"), Parent = bar }, { Ui.corner(6) })
		for _, t in x.tiers do
			local f = t.need / math.max(1, x.par)
			local label = if t.claimed then "✔" elseif t.claimable then "🧰" else "🔒"
			Ui.buy({ Name = `WarChest{t.tier}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(f, 12 - 48 * f, 0, 44), Size = UDim2.fromOffset(40, 32), ZIndex = 3, Parent = track }, label, if t.claimable then "green" elseif t.claimed then "grey" else "broke", function()
				if t.claimable and claim then
					claim("crewWarChest", { week = x.week, tier = t.tier })
				end
			end, 16)
		end
	end
	-- The war log (web WarLogList): the last wars, newest first.
	local log = battle.log or {}
	if #log > 0 then
		heading(parent, nextOrder(), `📜 War log · {recordText(battle.record)}`)
		for i, w in log do
			local row = box(parent, nextOrder(), 40, `War{i}`)
			local icon = if w.result == "win" then "🏆" elseif w.result == "loss" then "💥" else "🤝"
			Ui.text({ Text = `{icon} vs {w.rival.emblem} {w.rival.tag} · {w.rival.name}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -130, 1, 0), Parent = row })
			Ui.text({ Text = `{Ui.commas(w.us)} – {Ui.commas(w.them)}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = if w.result == "win" then Color3.fromHex("#2e7d32") elseif w.result == "loss" then Color3.fromHex("#c62828") else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(110, 40), Parent = row })
		end
	end
end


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

-- ── The battlefield (web WarMap, crew-battle.css .wm, lib/warMap.ts fieldLayout) ────────────────
-- Their racers hold the top turf and ours the bottom, a dashed front line between. Every war race
-- is a streak from racer to racer; races run since the player last looked replay one by one with
-- stars popping in; a racer losing all 3 stars gets the other crew's flag; the target pulses with
-- an aim line from you; under the field, the face-off with the one RACE button and the latest race.

local DARK = Color3.fromHex("#0c1020")
local GOLD = Color3.fromHex("#ffd54f")
local CREAM = Color3.fromHex("#ffe082")
-- CSS color-mix(in srgb, c f%, base).
local function mix(c: Color3, f: number, base: Color3?): Color3
	return (base or DARK):Lerp(c, f)
end

-- Where each racer stands (web fieldLayout): x a share of the width, y pixels from the top of the
-- field, at the centre of the racer's car. Rows zigzag; bigger crews get more, smaller spots.
local FIELD = { row = 76, car = 28, zig = 4, front = 26, pad = 8, spot = 44, w = 62 }
local SMALL_FIELD = { row = 64, car = 21, zig = 4, front = 22, pad = 8, spot = 34, w = 54 }
local function fieldLayout(them: number, us: number, short: boolean?): any
	local small = short == true or math.max(them, us) > 10
	local F = if small then SMALL_FIELD else FIELD
	local function cols(n: number): number
		return if n <= 4 then math.max(1, n) elseif n <= 10 then 5 else 6
	end
	local function place(n: number, top: number, down: boolean): { { x: number, y: number } }
		local c = cols(n)
		local rows = math.ceil(n / c)
		local out = {}
		for i = 0, n - 1 do
			-- Their front row is the one nearest the middle: the last row up top, the first below.
			local r = i // c
			local inRow = math.min(c, n - r * c)
			local k = i % c
			local row = if down then r else rows - 1 - r
			local zig = if inRow > 1 then (if k % 2 == 1 then 1 else -1) * F.zig else 0
			table.insert(out, { x = (k + 0.5) / inRow, y = top + row * F.row + F.car + zig })
		end
		return out
	end
	local themRows = math.ceil(them / cols(them))
	local usRows = math.ceil(us / cols(us))
	return {
		them = place(them, F.pad, false),
		us = place(us, F.pad + themRows * F.row + F.front, true),
		frontY = F.pad + themRows * F.row + F.front / 2,
		height = F.pad * 2 + (themRows + usRows) * F.row + F.front,
		small = small,
		F = F,
	}
end
Crew.fieldLayout = fieldLayout

-- The war map's width before Roblox has laid it out (the Social menu's list on the 1280x800 screen).
local FALLBACK_WIDTH = 832

-- The newest war race this device has watched, by war week (web unseenRaces' localStorage).
local seenAt: { [string]: number } = {}

-- The last day of the war, and whether the score is close enough to swing (web warFinal).
local function warFinal(x: any, secondsLeft: number): (boolean, boolean)
	local final = not x.result and secondsLeft < 86400
	local gap = math.abs(x.us.score - x.them.score)
	return final, final and gap <= math.max(10, math.max(x.us.score, x.them.score) * 0.1)
end

-- "3h 12m", or "12m".
local function left0(seconds: number): string
	local m = math.max(1, math.ceil(seconds / 60))
	return if m >= 60 then `{m // 60}h {m % 60}m` else `{m}m`
end

-- A straight line between two points of a frame, in its pixels: one bar, or dashes (dash, gap). It
-- can draw in (p, 0 to 1 of its length) and its dashes can march (off, pixels).
local function line(parent: Instance, a: Vector2, b: Vector2, thick: number, color: Color3, transp: number, z: number, dash: { number }?, name: string?): any
	local d = b - a
	local len = math.max(1, d.Magnitude)
	local holder = Ui.new("Frame", {
		Name = name or "Line",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = if dash then 1 else transp,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = z,
		Rotation = math.deg(math.atan2(d.Y, d.X)),
		Parent = parent,
	}, if dash then nil else { Ui.corner(math.ceil(thick / 2)) })
	local segs: { Frame } = {}
	if dash then
		local step = dash[1] + dash[2]
		for _ = 0, math.ceil(len / step) + 1 do
			table.insert(segs, Ui.new("Frame", { Size = UDim2.fromOffset(dash[1], thick), BackgroundColor3 = color, BackgroundTransparency = transp, BorderSizePixel = 0, ZIndex = z, Parent = holder }))
		end
	end
	local o = { holder = holder, len = len }
	-- Draws the first p of the line, its dashes moved on by off.
	function o.set(p: number, off: number?)
		local shown = len * math.clamp(p, 0, 1)
		local mid = a + d * (math.clamp(p, 0, 1) / 2)
		holder.Position = UDim2.fromOffset(mid.X, mid.Y)
		holder.Size = UDim2.fromOffset(shown, thick)
		holder.Visible = shown > 0.5
		if dash then
			local step = dash[1] + dash[2]
			local shift = (off or 0) % step
			for i, s in segs do
				local at = (i - 2) * step + shift
				local from, to = math.max(0, at), math.min(shown, at + dash[1])
				s.Visible = to > from
				if to > from then
					s.Position = UDim2.fromOffset(from, 0)
					s.Size = UDim2.fromOffset(to - from, thick)
				end
			end
		end
	end
	o.set(1)
	return o
end

-- Three stars on a dark pill, the ones taken gold.
local function stake(parent: Instance, n: number, size: number, pos: UDim2, anchor: Vector2?, pill: boolean?): (Frame, { TextLabel })
	local w = size * 3 + 6
	local f = Ui.new("Frame", { Name = "Stars", AnchorPoint = anchor or Vector2.zero, Position = pos, Size = UDim2.fromOffset(w, size + 2), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = if pill then 0.45 else 1, ZIndex = 6, Parent = parent }, { Ui.corner(6) })
	local on = {}
	for i = 1, 3 do
		local l = Ui.text({ Name = if i <= n then "On" else "Off", Text = "★", TextSize = size, TextColor3 = if i <= n then GOLD else Color3.new(1, 1, 1), TextTransparency = if i <= n then 0 else 0.75, Position = UDim2.fromOffset(3 + (i - 1) * size, 1), Size = UDim2.fromOffset(size, size), ZIndex = 7, Parent = f })
		if i <= n then
			table.insert(on, l)
		end
	end
	return f, on
end

-- A car picture in a dark circle ringed in the car's colour (web .wm-car).
local function carDisc(parent: Instance, model: string?, color: string?, size: number, pos: UDim2, z: number): Frame
	local disc = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = pos, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#1d2645"), ZIndex = z, Parent = parent }, {
		Ui.round(),
		Ui.stroke(2, hex(color or "#90a4ae")),
	})
	if model then
		local pic = Thumb.new("Cars", model, UDim2.fromOffset(math.floor(size * 1.05), math.floor(size * 0.72)), hex(color or "#eceff1"))
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromScale(0.5, 0.52)
		pic.ZIndex = z + 1
		pic.Parent = disc
	else
		Ui.text({ Text = "🚗", TextSize = math.floor(size * 0.5), Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = disc })
	end
	return disc
end

-- The war map. Goal: take stars off their racers (each star is war points). The star score on top,
-- then the battlefield, then the face-off with the one RACE button and the latest race (or the
-- story of the racer tapped). refetch, when given, brings the latest battle while the map is open.
function Crew.warMap(parent: Instance, nextOrder: () -> number, battle: any, me: number, kit: any, refetch: (() -> any?)?)
	local x0 = battle and battle.current
	if not x0 or x0.result or not x0.attacks then
		return
	end
	local map = Ui.new("Frame", { Name = "WarMap", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 360), BackgroundColor3 = Color3.new(1, 1, 1), Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(2, Color3.new(1, 1, 1), 0.82),
	})
	local grad = Ui.new("UIGradient", { Rotation = 90, Parent = map })
	local pickedId: string? = nil
	local peek: { side: string, id: string }? = nil
	local myPi = myWarPi()
	local myCar = (function()
		local s = store.useGame.getState()
		local car = (require(Game.raceCar) :: any).raceCarOf(s.cars or {}, s.raceCar)
		return if car then { model = car.model, color = car.color, name = data.carDef(car.model).name } else nil
	end)()
	-- How long the field has been on screen; the replay and every pulse run from it.
	local clock = 0
	local anim: { (number) -> () } = {}
	local live = Motion.live()
	local lastWidth = 0
	-- The map's width in the screen's own 1280x800 pixels (Hud's Root, before its UIScale), so the
	-- streaks keep their length on any screen. Before Roblox lays it out: the Social menu's width.
	local function refWidth(): number
		local root = map:FindFirstAncestor("Root") :: GuiObject?
		if root and root.AbsoluteSize.X > 0 and map.AbsoluteSize.X > 0 and root.Size.X.Offset > 0 then
			return map.AbsoluteSize.X * root.Size.X.Offset / root.AbsoluteSize.X
		end
		return FALLBACK_WIDTH
	end

	local draw: () -> ()
	draw = function()
		for _, c in map:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		table.clear(anim)
		local x = battle.current
		local rules = battle.rules or {}
		local us, them = x.us, x.them
		local usC, themC = hex(us.color or "#ff7043"), hex(them.color or "#546e7a")
		grad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, mix(themC, 0.3)), ColorSequenceKeypoint.new(0.55, DARK), ColorSequenceKeypoint.new(1, mix(usC, 0.24)) })
		local theirs = spots(them, x, "us", me)
		local ours = spots(us, x, "them", me)
		local took, lost = 0, 0
		for _, sp in theirs do
			took += sp.stars
		end
		for _, sp in ours do
			lost += sp.stars
		end
		local max = #theirs * 3
		local swept = max > 0 and took >= max
		local secondsLeft = battle.left or 7 * 86400
		local final, close = warFinal(x, secondsLeft)
		local target: any = nil
		for _, sp in theirs do
			if sp.id == pickedId then
				target = sp
			end
		end
		target = target or nextTarget(theirs, myPi)
		local lay = fieldLayout(#theirs, #ours)
		local F = lay.F
		local W = refWidth() - 12
		lastWidth = W

		-- Races run since this device last looked, oldest first (web unseenRaces).
		local week = tostring(x.week or "")
		local seen = seenAt[week] or 0
		local attacks = x.attacks or {}
		local fresh: { any } = {}
		local newest = seen
		for _, a in attacks do
			if (a.at or 0) > seen and #fresh < 6 then
				table.insert(fresh, 1, a)
			end
			newest = math.max(newest, a.at or 0)
		end
		seenAt[week] = newest
		if not live then
			fresh = {}
		end
		local function freshIndex(a: any): number
			for i, f in fresh do
				if f == a then
					return i - 1
				end
			end
			return -1
		end

		-- ── The goal: stars each crew has taken ──
		local pad = 6
		local goal = Ui.new("Frame", { Name = "Goal", Position = UDim2.fromOffset(pad, pad), Size = UDim2.new(1, -pad * 2, 0, 34), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, Parent = map }, {
			Ui.corner(12),
		})
		local function tagPill(c: any, color: Color3, right: boolean): number
			local text = c.tag or "??"
			local w = math.ceil(Ui.textWidth(text, 12)) + 12
			local p = Ui.new("Frame", { AnchorPoint = Vector2.new(if right then 1 else 0, 0.5), Position = if right then UDim2.new(1, -8, 0.5, 0) else UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(w, 18), BackgroundColor3 = color, Parent = goal }, { Ui.corner(8) })
			Ui.text({ Text = text, TextSize = 12, Size = UDim2.fromScale(1, 1), Stroke = 1, Parent = p })
			return w
		end
		local wl = tagPill(us, usC, false)
		Ui.text({ Name = "UsStars", Text = `⭐ {took}`, TextSize = 22, Shadow = 2, ShadowColor = Color3.new(0, 0, 0), ShadowTransparency = 0.6, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 12 + wl, 0, 4), Size = UDim2.fromOffset(70, 26), Parent = goal })
		local wr = tagPill(them, themC, true)
		Ui.text({ Name = "ThemStars", Text = `⭐ {lost}`, TextSize = 22, Shadow = 2, ShadowColor = Color3.new(0, 0, 0), ShadowTransparency = 0.6, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12 - wr, 0, 4), Size = UDim2.fromOffset(70, 26), Parent = goal })
		local say = if swept then "👑 All their racers beaten!" elseif final then (if close then "Too close!" else "Last day!") else "Beat their racers for ⭐"
		local mid = Ui.new("Frame", { Name = "Say", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(1, -(wl + wr + 2 * 92), 1, 0), BackgroundTransparency = 1, Parent = goal })
		local sayX = 0
		if final then
			local clockText = `⏳ {left0(secondsLeft)}`
			local cw = math.ceil(Ui.textWidth(clockText, 13)) + 14
			local pill = Ui.new("Frame", { Name = "Clock", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(cw, 20), BackgroundColor3 = Color3.fromHex("#d32f2f"), Parent = mid }, { Ui.corner(8) })
			Ui.text({ Text = clockText, TextSize = 13, Size = UDim2.fromScale(1, 1), Parent = pill })
			sayX = cw + 6
		end
		Ui.text({ Name = "Goal", Text = say, TextSize = 15, TextColor3 = CREAM, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = if final then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center, Position = UDim2.fromOffset(sayX, 0), Size = UDim2.new(1, -sayX, 1, 0), Parent = mid })

		-- ── The battlefield ──
		local fieldY = pad + 34 + 5
		local field = Ui.new("Frame", { Name = "Field", Position = UDim2.fromOffset(pad, fieldY), Size = UDim2.new(1, -pad * 2, 0, lay.height), BackgroundColor3 = Color3.fromHex("#0b1124"), ClipsDescendants = true, Parent = map }, {
			Ui.corner(10),
		})
		if final then
			local glow = Ui.stroke(2, Color3.fromHex("#ff5252"), 0.3)
			glow.Parent = field
			table.insert(anim, function(t)
				glow.Transparency = 0.3 - 0.25 * (0.5 - 0.5 * math.cos(t * math.pi * 2 / 1.8))
			end)
		end
		-- Each crew's turf in its colour, strongest at its own edge.
		local function turf(name: string, color: Color3, y: number, h: number, fromTop: boolean)
			-- (White under a gradient of the colour: Roblox multiplies the two.)
			local f = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 1, Parent = field })
			local a, b = if fromTop then 0.45 else 0.85, if fromTop then 0.85 else 0.5
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, color), ColorSequenceKeypoint.new(1, color) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }), Parent = f })
		end
		turf("TheirTurf", themC, 0, lay.frontY, true)
		turf("OurTurf", usC, lay.frontY, lay.height - lay.frontY, false)
		-- The front line: gold dashes (orange and shaking when the last day is close).
		local front = Ui.new("Frame", { Name = "Front", Position = UDim2.fromOffset(8, lay.frontY - 1), Size = UDim2.new(1, -16, 0, 2), BackgroundTransparency = 1, ZIndex = 2, Parent = field })
		local frontColor = if close then Color3.fromHex("#ff7043") else GOLD
		local dashes = math.ceil((W - 16) / 10)
		for i = 0, dashes - 1 do
			Ui.new("Frame", { Position = UDim2.fromOffset(i * 10, 0), Size = UDim2.fromOffset(6, 2), BackgroundColor3 = frontColor, BackgroundTransparency = if close then 0.1 else 0.45, BorderSizePixel = 0, ZIndex = 2, Parent = front })
		end
		if close then
			table.insert(anim, function(t)
				local s = math.sin(t * math.pi * 4)
				front.Position = UDim2.fromOffset(8, lay.frontY - 1 + 2 * s)
				front.Rotation = 0.4 * s
			end)
		end

		local function at(side: string, id: string): Vector2?
			local list = if side == "us" then ours else theirs
			local pts = if side == "us" then lay.us else lay.them
			for i, sp in list do
				if sp.id == id then
					return Vector2.new(pts[i].x * W, pts[i].y)
				end
			end
			return nil
		end

		-- The aim line from you (or the bottom middle) to the target.
		local mySpot: any = nil
		for _, sp in ours do
			if sp.me then
				mySpot = sp
			end
		end
		if target then
			local to = at("them", target.id)
			local from = (mySpot and at("us", mySpot.id)) or Vector2.new(W / 2, lay.height - 8)
			if to then
				local aim = line(field, from, to, 2, GOLD, 0.2, 3, { 4, 6 }, "Aim")
				table.insert(anim, function(t)
					aim.set(1, t * 12.5)
				end)
			end
		end

		-- The latest races as streaks, oldest first so the newest draws on top.
		local recent = {}
		for i = math.min(#attacks, 8), 1, -1 do
			table.insert(recent, attacks[i])
		end
		local landing: { [string]: number } = {}
		local myWin: any = nil
		for n, a in recent do
			local fromSide = if a.side == "us" then "us" else "them"
			local toSide = if a.side == "us" then "them" else "us"
			local from = at(fromSide, tostring(a.by))
			local to = at(toSide, tostring(a.target))
			if from and to then
				local f = freshIndex(a)
				local mine = f >= 0 and a.side == "us" and tostring(a.by) == tostring(me) and a.won
				if mine then
					myWin = a
				end
				local color = if mine then GOLD else mix(if a.side == "us" then usC else themC, 0.7, Color3.new(1, 1, 1))
				local newestOne = n == #recent
				local thick = if mine then 5 elseif newestOne then 3.5 else 3
				local s = line(field, from, to, thick, color, if a.won then (if newestOne or mine then 0.05 else 0.15) else 0.45, 4, if a.won then nil else { 3, 4 }, `Streak{n}`)
				if newestOne and a.won and not mine then
					Ui.stroke(1, Color3.new(1, 1, 1), 0.6).Parent = s.holder
				end
				if f >= 0 then
					local key = `{toSide}:{a.target}`
					landing[key] = math.max(landing[key] or -1, f)
					s.set(0)
					table.insert(anim, function(t)
						s.set((t - 0.4 - f * 0.45) / 0.45, if a.won then nil else -t * 20)
					end)
				elseif not a.won then
					table.insert(anim, function(t)
						s.set(1, -t * 20)
					end)
				end
			end
		end
		-- A blip per replayed race as its streak lands.
		for i, a in fresh do
			task.delay(0.4 + 0.6 + (i - 1) * 0.45, function()
				if map.Parent then
					if a.won then
						Sfx.coin()
					else
						Sfx.click()
					end
				end
			end)
		end

		-- ── The racers ──
		local function spot(sp: any, side: string, pt: { x: number, y: number }, sel: boolean, flagColor: Color3, onPick: (() -> ())?)
			local size, w = F.spot, F.w
			local b = Ui.new(if onPick then "TextButton" else "Frame", {
				Name = `Spot{sp.id}`,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(pt.x, 0, 0, pt.y - size / 2),
				Size = UDim2.fromOffset(w, size + 30),
				BackgroundTransparency = 1,
				ZIndex = if sel then 6 else 5,
				Parent = field,
			})
			if onPick then
				local tb = b :: TextButton
				tb.Text = ""
				tb.AutoButtonColor = false
				tb.Activated:Connect(onPick)
			end
			local disc = carDisc(b, sp.model, sp.color, size, UDim2.new(0.5, 0, 0, 0), 5)
			local ring = disc:FindFirstChildOfClass("UIStroke") :: UIStroke
			if sp.me then
				ring.Color = GOLD
			end
			if sp.stars == 3 then
				-- Beaten: the car goes dark.
				Ui.new("Frame", { Name = "Down", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 7, Parent = disc }, { Ui.round() })
			end
			if sel then
				ring.Color = if side == "us" then Color3.new(1, 1, 1) else GOLD
				ring.Thickness = 3
				if side == "them" then
					-- The target pulses, a ring round it.
					local halo = Ui.new("Frame", { Name = "Target", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size + 10, size + 10), BackgroundTransparency = 1, ZIndex = 4, Parent = disc }, { Ui.round() })
					local hs = Ui.stroke(3, GOLD, 0.35)
					hs.Parent = halo
					table.insert(anim, function(t)
						local k = 0.5 - 0.5 * math.cos(t * math.pi * 2 / 1.1)
						hs.Transparency = 0.35 + 0.45 * k
						halo.Size = UDim2.fromOffset(size + 8 + 8 * k, size + 8 + 8 * k)
					end)
				end
			end
			local starPill, on = stake(b, sp.stars, 12, UDim2.new(0.5, 0, 0, size - 6), Vector2.new(0.5, 0), true)
			local nameText = if sp.me then "You" else sp.name
			local nw = math.min(w, math.ceil(Ui.textWidth(nameText, 11)) + 8)
			local tag = Ui.new("Frame", { Name = "Name", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size + 9), Size = UDim2.fromOffset(nw, 15), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 6, Parent = b }, { Ui.corner(6) })
			Ui.text({ Text = nameText, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(3, 0), Size = UDim2.new(1, -6, 1, 0), ZIndex = 7, Parent = tag })
			local flag: TextLabel? = nil
			if sp.stars == 3 then
				-- The other crew's flag goes up on them.
				local fl = Ui.text({ Name = "Flag", Text = "🚩", TextSize = 20, AnchorPoint = Vector2.new(0.2, 1), Position = UDim2.new(0.5, size / 2 - 12, 0, 16), Size = UDim2.fromOffset(22, 22), TextStrokeTransparency = 0.4, TextStrokeColor3 = flagColor, ZIndex = 8, Parent = b })
				flag = fl
				table.insert(anim, function(t)
					fl.Rotation = -10 * (0.5 - 0.5 * math.cos(t * math.pi * 2 / 1.8))
				end)
			end
			if sp.revenge and sp.stars < 3 then
				Ui.text({ Name = "Revenge", Text = "🔥", TextSize = 14, Position = UDim2.new(0.5, -size / 2 - 4, 0, -6), Size = UDim2.fromOffset(18, 18), ZIndex = 8, Parent = b })
			end
			-- A replayed race landing here: the car jumps, then the stars and flag pop in.
			local f = landing[`{side}:{sp.id}`]
			if f and f >= 0 then
				local d = 0.4 + f * 0.45 + 0.3
				local hidden = { flag }
				for _, s in on do
					table.insert(hidden, s)
				end
				for _, h in hidden do
					(h :: TextLabel).TextTransparency = 1
				end
				local scale = Motion.scaleOf(disc)
				local popped = false
				table.insert(anim, function(t)
					local k = (t - d) / 0.5
					scale.Scale = if k > 0 and k < 1 then 1 + 0.18 * math.sin(k * math.pi) else 1
					if not popped and k >= 0 then
						popped = true
						for _, h in hidden do
							if h then
								h.TextTransparency = 0
								Motion.pop(h, 0.4, 2.2)
							end
						end
					end
				end)
				-- Your own win: stars burst off the rival.
				if myWin and side == "them" and tostring(myWin.target) == sp.id then
					local burst = Ui.text({ Name = "Burst", Text = `+{string.rep("★", myWin.stars)}`, TextSize = 20, TextColor3 = GOLD, TextTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(80, 24), Stroke = 1.5, StrokeColor = Color3.new(0, 0, 0), ZIndex = 9, Parent = b })
					local st = burst:FindFirstChildOfClass("UIStroke") :: UIStroke
					table.insert(anim, function(t)
						local k = (t - d) / 1.6
						local a = if k <= 0 or k >= 1 then 1 elseif k < 0.2 then 1 - k / 0.2 elseif k < 0.7 then 0 else (k - 0.7) / 0.3
						burst.TextTransparency = a
						st.Transparency = a
						burst.Position = UDim2.new(0.5, 0, 0, 6 - 40 * math.clamp(k, 0, 1))
					end)
				end
			end
			return starPill
		end
		for i, sp in theirs do
			spot(sp, "them", lay.them[i], target ~= nil and sp.id == target.id, usC, function()
				Sfx.click()
				pickedId = sp.id
				peek = { side = "them", id = sp.id }
				draw()
			end)
		end
		for i, sp in ours do
			spot(sp, "us", lay.us[i], peek ~= nil and peek.id == sp.id, themC, function()
				Sfx.click()
				peek = if peek and peek.id == sp.id then nil else { side = "us", id = sp.id }
				draw()
			end)
		end

		-- ── The face-off: you, the RACE button, the rival ──
		local duelY = fieldY + lay.height + 9
		local revenge = target and target.revenge and target.stars < 3
		local duel = Ui.new("Frame", { Name = "Duel", Position = UDim2.fromOffset(pad, duelY), Size = UDim2.new(1, -pad * 2, 0, 120), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, Parent = map }, {
			Ui.corner(14),
			Ui.stroke(2, if revenge then Color3.fromHex("#ff6d00") else GOLD, if revenge then 0 else 0.4),
			Ui.new("UIGradient", { Rotation = 0, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, mix(usC, 0.55)), ColorSequenceKeypoint.new(0.44, DARK), ColorSequenceKeypoint.new(0.56, DARK), ColorSequenceKeypoint.new(1, mix(if target then hex(target.color or them.color or "#546e7a") else themC, 0.55)) }) }),
		})
		local leftN = battle.attacksLeft or 0
		if target then
			local function fighter(name: string, side: string, model: string?, color: string?, title: string, sub: string, sel: number?)
				local col = Ui.new("Frame", { Name = name, AnchorPoint = Vector2.new(if side == "me" then 0 else 1, 0), Position = if side == "me" then UDim2.fromOffset(4, 0) else UDim2.new(1, -4, 0, 0), Size = UDim2.new(0.5, -58, 1, 0), BackgroundTransparency = 1, Parent = duel })
				if model then
					local pic = Thumb.new("Cars", model, UDim2.fromOffset(100, 58), hex(color or "#eceff1"))
					pic.AnchorPoint = Vector2.new(0.5, 0)
					pic.Position = UDim2.new(0.5, 0, 0, 4)
					pic.Parent = col
				else
					Ui.text({ Text = "🚗", TextSize = 34, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(100, 50), Parent = col })
				end
				Ui.text({ Name = "Who", Text = title, TextSize = 17, Shadow = 2, ShadowColor = Color3.new(0, 0, 0), ShadowTransparency = 0.5, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 20), Parent = col })
				Ui.text({ Name = "Sub", Text = sub, TextSize = 12, TextColor3 = Color3.fromHex("#cfd8dc"), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, 83), Size = UDim2.new(1, 0, 0, 15), Parent = col })
				if sel then
					stake(col, sel, 16, UDim2.new(0.5, 0, 0, 98), Vector2.new(0.5, 0), false)
				end
			end
			fighter("Me", "me", myCar and myCar.model, myCar and myCar.color, "You", if myCar then myCar.name else "Your race car")
			local time = target.t or streetTime(myPi, target.w or 1)
			fighter("Rival", "them", target.model, target.color, target.name, `⏱ {if target.t then "" else "~"}{string.format("%.2f", time)}s`, target.stars)
			-- REVENGE (they took stars off you) or REMATCH (all 3 taken: still war points).
			if revenge or target.stars == 3 then
				local text = if revenge then "🔥 REVENGE" else "🔁 REMATCH"
				local tw = math.ceil(Ui.textWidth(text, 12)) + 16
				local pill = Ui.new("Frame", { Name = "Tag", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(tw, 18), BackgroundColor3 = if revenge then Color3.fromHex("#ff6d00") else Color3.fromHex("#5e35b1"), ZIndex = 3, Parent = duel }, { Ui.corner(8) })
				Ui.text({ Text = text, TextSize = 12, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = pill })
			end
			-- The round red RACE button.
			local can = leftN > 0
			local fight = Ui.new("TextButton", { Name = "WarRace", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(78, 78), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = duel }, {
				Ui.round(),
				Ui.stroke(4, Color3.new(1, 1, 1), if can then 0 else 0.4),
				Ui.new("UIGradient", { Rotation = 90, Color = if can then ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("#ff7961")), ColorSequenceKeypoint.new(0.6, Color3.fromHex("#c62828")), ColorSequenceKeypoint.new(1, Color3.fromHex("#8e0000")) }) else Ui.seq("#9e9e9e", "#616161") }),
			}) :: TextButton
			Ui.text({ Text = "⚔️", TextSize = 26, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = fight })
			Ui.text({ Text = "RACE", TextSize = 18, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 20), Stroke = 1.5, StrokeColor = Color3.fromHex("#5d0000"), ZIndex = 3, Parent = fight })
			if can then
				local sc = Motion.scaleOf(fight)
				table.insert(anim, function(t)
					sc.Scale = 1 + 0.04 * (0.5 - 0.5 * math.cos(t * math.pi * 2 / 1.6))
				end)
			end
			fight.Activated:Connect(function()
				if can then
					Sfx.click()
					RaceMenu.start(kit.ctx, "war", { target = target.id }, "hub")
				else
					kit.toast("No war races left today")
				end
			end)
			local hours = battle.dayLeft or 0
			Ui.text({ Name = "Tickets", Text = if can then `🎟 {leftN}/{rules.attacksPerDay or 3} today · ⛽{data.RACE_FUEL}` else `🎟 back in {left0(hours)}`, TextSize = 12, TextColor3 = CREAM, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), Size = UDim2.fromOffset(120, 16), ZIndex = 3, Parent = duel })
		else
			Ui.text({ Text = "Nobody on their side has a car to race yet", Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Color3.fromHex("#cfd8dc"), Size = UDim2.fromScale(1, 1), Parent = duel })
		end

		-- ── Under the field: the racer tapped and every war race at them, else the latest race ──
		local feedY = duelY + 120 + 5
		local function nameOf(id: string): string
			for _, sp in theirs do
				if sp.id == id then
					return sp.name
				end
			end
			for _, sp in ours do
				if sp.id == id then
					return if sp.me then "you" else sp.name
				end
			end
			return "?"
		end
		local story: any = nil
		if peek then
			for _, sp in (if peek.side == "us" then ours else theirs) do
				if sp.id == peek.id then
					story = sp
				end
			end
		end
		local latest = attacks[1]
		if story or latest then
			local bar = Ui.new("Frame", { Name = if story then "Story" else "Latest", Position = UDim2.fromOffset(pad, feedY), Size = UDim2.new(1, -pad * 2, 0, 28), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = if story then 0.55 else 0.65, ClipsDescendants = true, Parent = map }, {
				Ui.corner(10),
			})
			local accent = if story then (if peek and peek.side == "us" then usC else themC) elseif latest.side == "us" then Color3.fromHex("#43a047") else Color3.fromHex("#e53935")
			Ui.new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = accent, BorderSizePixel = 0, Parent = bar })
			if story and peek then
				local row = Ui.new("ScrollingFrame", { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), Parent = bar }, {
					Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				local order = 0
				local function chip(text: string, color: Color3, bg: boolean)
					order += 1
					local w = math.ceil(Ui.textWidth(text, 13)) + (if bg then 12 else 2)
					local c = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromOffset(w, 20), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = if bg then 0.9 else 1, Parent = row }, { Ui.corner(8) })
					Ui.text({ Text = text, TextSize = 13, TextColor3 = color, Size = UDim2.fromScale(1, 1), Parent = c })
				end
				chip(if story.me then "You" else story.name, CREAM, false)
				local n = 0
				for _, a in attacks do
					if n < 6 and tostring(a.target) == story.id and (a.side == "us") == (peek.side == "them") then
						n += 1
						local by = if tostring(a.by) == tostring(me) then "You" else (a.byName or nameOf(tostring(a.by)))
						chip(`{by} {if a.won then string.rep("★", a.stars) else "✖"}`, if a.won then GOLD else Color3.fromHex("#ef9a9a"), true)
					end
				end
				if n == 0 then
					chip(if peek.side == "us" then "🛡️ Not raced yet" else "🎯 Nobody has raced them", Color3.fromHex("#b0bec5"), false)
				end
				if peek.side == "them" and story.stars < 3 then
					chip(`{string.rep("☆", 3 - story.stars)} left`, Color3.fromHex("#b0bec5"), false)
				end
				local xb = Ui.new("TextButton", { Name = "CloseStory", Text = "✕", TextSize = 12, TextColor3 = Color3.new(1, 1, 1), FontFace = Ui.DISPLAY, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -3, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, Parent = bar }, { Ui.round() }) :: TextButton
				xb.Activated:Connect(function()
					peek = nil
					draw()
				end)
			else
				local by = if tostring(latest.by) == tostring(me) then "You" else (latest.byName or nameOf(tostring(latest.by)))
				local text = if latest.won then `{by} took {string.rep("★", latest.stars)} off {nameOf(tostring(latest.target))}` else `{by} lost to {nameOf(tostring(latest.target))}`
				Ui.text({ Name = "Text", Text = `{if latest.side == "us" then "🟢" else "🔴"} {text}`, TextSize = 13, TextColor3 = Color3.fromHex("#e0e0e0"), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), Parent = bar })
			end
		end
		map.Size = UDim2.new(1, 0, 0, feedY + (if story or latest then 28 else 0) + pad)
		-- First frame: every animation at its start (or its end when nothing moves).
		local t0 = if live then 0 else 99
		clock = 0
		for _, f in anim do
			f(t0)
		end
	end
	draw()
	-- One loop runs the replay and every pulse while the map is on screen.
	if live then
		Motion.loop(map, function(_, dt)
			clock += dt
			for _, f in anim do
				f(clock)
			end
		end)
		-- The streaks are drawn in the field's own pixels: draw again when its width changes.
		map:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if math.abs(refWidth() - 12 - lastWidth) > 1 then
				draw()
			end
		end)
		-- While the map is open, new war races (crewmates' and rivals') come in on their own.
		if refetch then
			task.spawn(function()
				while map.Parent do
					task.wait(20)
					if not map.Parent then
						break
					end
					local nb = refetch()
					local nx = nb and nb.current
					if nx and not nx.result and nx.attacks and map.Parent then
						local was = (battle.current.attacks or {})[1]
						local now = nx.attacks[1]
						if (now and now.at) ~= (was and was.at) or nb.attacksLeft ~= battle.attacksLeft then
							battle = nb
							draw()
						end
					end
				end
			end)
		end
	end
end

local function label(parent: Instance, text: string, y: number)
	Ui.text({ Text = text, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 18), Parent = parent })
end

local function field(parent: Instance, y: number, text: string, placeholder: string, maxLen: number, upper: boolean?, name: string?): TextBox
	local f = Ui.new("Frame", { Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 40), BackgroundColor3 = Color3.fromHex("#f7f9fc"), Parent = parent }, {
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
local function lookEditor(parent: Frame, y: number, start: any): (any, number)
	local look = { emblem = start.emblem, color = start.color, motto = start.motto or "", minLevel = start.minLevel or 1, joinMode = start.joinMode or "open" }
	label(parent, "Emblem", y)
	local emblems = Ui.new("Frame", { Name = "Emblems", Position = UDim2.fromOffset(12, y + 22), Size = UDim2.new(1, -24, 0, 84), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(38, 38), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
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
	for i, e in data.CLAN_EMBLEMS do
		local b = Ui.new("TextButton", { Name = `Emblem{i}`, LayoutOrder = i, Text = e, TextSize = 20, AutoButtonColor = true, BackgroundColor3 = Ui.WHITE, Parent = emblems }, { Ui.corner(10), Ui.stroke(2, Color3.fromHex("#cfd8dc")) }) :: TextButton
		emblemButtons[e] = b
		b.Activated:Connect(function()
			look.emblem = e
			paintEmblems()
		end)
	end
	paintEmblems()
	y += 112
	label(parent, "Colour", y)
	local colors = Ui.new("Frame", { Name = "Colors", Position = UDim2.fromOffset(12, y + 22), Size = UDim2.new(1, -24, 0, 36), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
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
		local b = Ui.new("TextButton", { Name = c, LayoutOrder = i, Text = "", AutoButtonColor = true, BackgroundColor3 = hex(c), Size = UDim2.fromOffset(32, 32), Parent = colors }, { Ui.round(), Ui.stroke(2, Ui.WHITE) }) :: TextButton
		colorButtons[c] = b
		b.Activated:Connect(function()
			look.color = c
			paintColors()
		end)
	end
	paintColors()
	y += 64
	label(parent, "Motto", y)
	local motto = field(parent, y + 22, look.motto, "What your crew is about", 140, nil, "Motto")
	motto:GetPropertyChangedSignal("Text"):Connect(function()
		look.motto = motto.Text
	end)
	y += 70
	label(parent, "Level needed", y)
	local lvl = Ui.new("Frame", { Name = "Level", Position = UDim2.fromOffset(12, y + 22), Size = UDim2.fromOffset(150, 36), BackgroundTransparency = 1, Parent = parent })
	local lvlText = Ui.text({ Text = `Lvl {look.minLevel}+`, TextSize = 17, TextColor3 = Ui.INK, Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(70, 36), Parent = lvl })
	local function step(d: number)
		look.minLevel = math.clamp(look.minLevel + d, 1, 99)
		Ui.setText(lvlText, `Lvl {look.minLevel}+`)
	end
	Ui.buy({ Name = "Less", Size = UDim2.fromOffset(36, 36), Parent = lvl }, "−", "garage", function()
		step(-1)
	end, 18)
	Ui.buy({ Name = "More", Position = UDim2.fromOffset(114, 0), Size = UDim2.fromOffset(36, 36), Parent = lvl }, "+", "garage", function()
		step(1)
	end, 18)
	y += 66
	label(parent, "Who can join", y)
	local modes = Ui.new("Frame", { Name = "Modes", Position = UDim2.fromOffset(12, y + 22), Size = UDim2.new(1, -24, 0, 36), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local modeFaces: { [string]: Frame } = {}
	local function paintModes()
		for id, f in modeFaces do
			f.BackgroundTransparency = if id == look.joinMode then 0 else 0.6
		end
	end
	for i, m in MODES do
		local _, face = Ui.buy({ Name = m.id, LayoutOrder = i, Size = UDim2.fromOffset(112, 34), Parent = modes }, `{m.icon} {m.label}`, "garage", function()
			look.joinMode = m.id
			paintModes()
		end, 15)
		modeFaces[m.id] = face :: any
	end
	paintModes()
	y += 66
	-- (The motto box too: its text is read again when sent, in case a change wasn't heard.)
	return look, y, motto
end

-- Draws the tab into list. kit: the Friends panel's heading and note, card(userId, name, town),
-- toast and ctx. state keeps the search and whether the start form is open between redraws.
function Crew.draw(list: Instance, kit: any, state: any)
	-- Marks the list as the Crew tab's: when another tab clears it, late answers draw nothing.
	local mark = Ui.new("Frame", { Name = "CrewTab", LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, Parent = list })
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
	local loading = Ui.text({ Name = "Loading", Text = "Finding crews…", Body = true, TextSize = 15, TextColor3 = Ui.MUTED, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 40), Parent = list })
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
		local order = 1
		local function nextOrder(): number
			order += 1
			return order
		end
		local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
		local function openChest(week: string)
			call("crewChest", week)
		end
		local function claimBattle(op: string, arg: any)
			call(op, arg)
		end

		-- ── In a crew ─────────────────────────────────────────────────────────────────────────
		if res.crew then
			local c, role = res.crew, res.role
			local sum = res.summary or {}
			local officer = role == "leader" or role == "co_leader"
			local hero = box(list, nextOrder(), 96, "Hero")
			hero.BackgroundColor3 = hex(c.color)
			Crew.crest(hero, c, 64, UDim2.fromOffset(14, 16))
			Ui.text({ Name = "CrewName", Text = c.name, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2, Position = UDim2.fromOffset(90, 12), Size = UDim2.new(1, -190, 0, 28), Parent = hero })
			Crew.tag(hero, c, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 16) })
			Ui.text({ Text = `{RANKS[role].icon} {RANKS[role].label} · 👥 {sum.members or 0}/{c.cap} · ⚡ {Ui.commas(sum.power or 0)} · {MODE_ICON[c.joinMode] or ""}`, Body = true, Weight = "heavy", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 1.5, Position = UDim2.fromOffset(90, 42), Size = UDim2.new(1, -100, 0, 18), Parent = hero })
			if c.motto ~= "" then
				Ui.text({ Text = c.motto, Body = true, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 1.5, Position = UDim2.fromOffset(90, 64), Size = UDim2.new(1, -100, 0, 18), Parent = hero })
			end
			Crew.goal(list, nextOrder, res.goal, openChest)
			Crew.battleChests(list, nextOrder, res.battle, claimBattle)
			Crew.battle(list, nextOrder, res.battle, me, kit.heading, claimBattle, function()
				Crew.warMap(list, nextOrder, res.battle, me, kit, function(): any?
					local ok, r = Remote.social("crew", state.q, true)
					return if ok and r then r.battle else nil
				end)
			end)

			-- Crew chat: the crew's tab in Roblox's chat (server/CrewChat), for players Roblox lets chat.
			local lp = Players.LocalPlayer
			if lp and lp:GetAttribute("CanChat") == true then
				local chatRow = box(list, nextOrder(), 50, "CrewChat")
				Ui.text({ Text = `💬 Crew chat · the "Crew {c.tag}" tab`, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -150, 0, 20), Parent = chatRow })
				Ui.text({ Text = "Crewmates in this server", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -150, 0, 17), Parent = chatRow })
				Ui.buy({ Name = "OpenChat", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(120, 36), Parent = chatRow }, "Open chat", "garage", function()
					kit.ctx.close()
					pcall(function()
						game:GetService("StarterGui"):SetCore("ChatActive", true)
					end)
				end, 15)
			end

			-- Part requests (web CrewPartsTile): ask once a day, give crewmates a part each.
			kit.heading(list, nextOrder(), "⚙ Part requests")
			local asks = res.parts or {}
			local mineAsk = nil
			for _, a in asks do
				if a.id == me then
					mineAsk = a
				end
			end
			local askRow = box(list, nextOrder(), 50, "MyAsk")
			if mineAsk then
				Ui.text({ Text = `Your ask: ⚙ {mineAsk.given}/{mineAsk.want}`, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -130, 1, 0), Parent = askRow })
				Ui.text({ Text = if mineAsk.given >= mineAsk.want then "Filled ✔" else "Collected as they come", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(170, 50), Parent = askRow })
			else
				Ui.text({ Text = `Ask your crew for ⚙ 10 parts today`, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -130, 1, 0), Parent = askRow })
				Ui.buy({ Name = "AskParts", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 36), Parent = askRow }, "Ask", "green", function()
					call("crewPartsAsk")
				end, 16)
			end
			for _, a in asks do
				if a.id ~= me then
					local row = box(list, nextOrder(), 50, `PartAsk{a.id}`)
					local full = a.given >= a.want
					Ui.text({ Text = `{a.name} · ⚙ {a.given}/{a.want}`, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -130, 1, 0), Parent = row })
					if full then
						Ui.text({ Text = "✔", TextSize = 20, TextColor3 = Color3.fromHex("#43a047"), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(100, 36), Parent = row })
					else
						Ui.buy({ Name = "Give", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(100, 36), Parent = row }, "Give ⚙1", if a.mine >= 5 then "broke" else "garage", function()
							call("crewPartGive", a.id)
						end, 15)
					end
				end
			end
			-- Each driver's points towards the goal this week.
			local goalPts: { [number]: number } = {}
			for _, g in (res.goal and res.goal.current and res.goal.current.members) or {} do
				goalPts[g.id] = g.points
			end

			-- Join requests, for the Leader and Co-Leaders.
			local requests = {}
			for uid, r in c.requests or {} do
				table.insert(requests, { id = tonumber(uid), name = r.name, level = r.level, power = r.power, at = r.at })
			end
			table.sort(requests, function(a, b)
				return a.at < b.at
			end)
			if officer and #requests > 0 then
				kit.heading(list, nextOrder(), `✋ Requests ({#requests})`)
				for _, r in requests do
					local row = box(list, nextOrder(), 50, `Request{r.id}`)
					Ui.text({ Text = r.name, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -150, 0, 20), Parent = row })
					Ui.text({ Text = `Lvl {r.level} · ⚡ {Ui.commas(r.power or 0)}`, Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -150, 0, 17), Parent = row })
					Ui.buy({ Name = "Yes", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 0), Size = UDim2.fromOffset(54, 34), Parent = row }, "✔", "green", function()
						call("crewRespond", { id = r.id, yes = true })
					end, 16)
					Ui.buy({ Name = "No", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(48, 34), Parent = row }, "✖", "grey", function()
						call("crewRespond", { id = r.id, yes = false })
					end, 16)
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
			kit.heading(list, nextOrder(), "👥 Drivers", `{#members}/{c.cap}`)
			for _, m in members do
				local row = box(list, nextOrder(), 56, `Member{m.id}`)
				Ui.new("TextButton", { Name = "Open", Text = "", BackgroundTransparency = 1, ZIndex = 0, Size = UDim2.fromScale(1, 1), Parent = row }).Activated:Connect(function()
					kit.card(m.id, m.name, m.town)
				end)
				local mine = m.id == me
				Ui.text({ Text = RANKS[m.role].icon, TextSize = 22, Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(34, 56), Parent = row })
				local buttons = {}
				if not mine and role == "leader" then
					if m.role == "member" then
						table.insert(buttons, { "🎖️", "Make Co-Leader", function()
							call("crewRank", { id = m.id, rank = "co_leader" })
						end })
					else
						table.insert(buttons, { "🛡️", "Make Member", function()
							call("crewRank", { id = m.id, rank = "member" })
						end })
					end
					table.insert(buttons, { "👑", "Make Leader", function()
						if state.confirm == `lead{m.id}` then
							state.confirm = nil
							call("crewRank", { id = m.id, rank = "leader" })
						else
							state.confirm = `lead{m.id}`
							kit.toast(`Tap 👑 again to make {m.name} the Leader`)
						end
					end })
				end
				if not mine and (role == "leader" or (role == "co_leader" and m.role == "member")) then
					table.insert(buttons, { "✖", "Remove", function()
						if state.confirm == `kick{m.id}` then
							state.confirm = nil
							call("crewKick", m.id)
						else
							state.confirm = `kick{m.id}`
							kit.toast(`Tap ✖ again to remove {m.name}`)
						end
					end })
				end
				local right = 8
				for i = #buttons, 1, -1 do
					local b = buttons[i]
					local _, face = Ui.buy({ Name = b[2], AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0.5, 0), Size = UDim2.fromOffset(42, 34), Parent = row }, b[1], if b[1] == "✖" then "grey" else "garage", b[3], 16)
					face.Name = b[2]
					right += 48
				end
				Ui.text({ Text = if mine then `{m.name} (you)` else m.name, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(46, 8), Size = UDim2.new(1, -54 - right, 0, 20), Parent = row })
				Ui.text({ Text = `Lvl {m.level or 1} · ⚡ {Ui.commas(m.power or 0)} · 🏁 {Ui.commas(m.wins or 0)} · 🏆 {Ui.commas(m.trophies or 0)} · 🧰 {Ui.commas(goalPts[m.id] or 0)}`, Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(46, 29), Size = UDim2.new(1, -54 - right, 0, 17), Parent = row })
			end

			-- The crew ladder (web CrewLadder): every crewmate's ghost by best run; Race runs it.
			kit.heading(list, nextOrder(), "🏁 Crew ladder")
			local ladder = Ui.new("Frame", { Name = "Ladder", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = list }, {
				Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local ladderNote = Ui.text({ Text = "Loading the ladder…", Body = true, TextSize = 14, TextColor3 = Ui.MUTED, Size = UDim2.new(1, 0, 0, 40), Parent = ladder })
			task.spawn(function()
				local okL, lad = Remote.social("crewLadder", nil, true)
				if not ladder.Parent then
					return
				end
				if not okL then
					Ui.setText(ladderNote, "Couldn't load the ladder right now.")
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
					local row = box(ladder, i, 52, `Rung{r.id}`)
					local real = r.t ~= nil and not r.par
					Ui.text({ Text = if real and MEDAL[place] then MEDAL[place] else `{place}`, Body = true, Weight = "heavy", TextSize = if real and MEDAL[place] then 22 else 16, TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(6, 0), Size = UDim2.fromOffset(34, 52), Parent = row })
					Ui.text({ Text = if r.id == me then "You" else r.name, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(44, 6), Size = UDim2.new(1, -250, 0, 20), Parent = row })
					Ui.text({ Text = if r.car then `{r.car} · PI {r.pi or 0}` else "No car yet", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(44, 27), Size = UDim2.new(1, -250, 0, 17), Parent = row })
					Ui.text({ Name = "Time", Text = if r.t == nil then "—" elseif r.par then "No time" else `{string.format("%.3f", r.t)}s`, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = if real then Ui.INK else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -126, 0, 0), Size = UDim2.fromOffset(90, 52), Parent = row })
					if r.id ~= me then
						Ui.buy({ Name = "Race", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(110, 36), Parent = row }, `🏁 Race ⛽{lad.fuel}`, if r.t then "green" else "broke", function()
							if r.t then
								RaceMenu.start(kit.ctx, "ghost", { vs = r.id }, "ghost")
							end
						end, 15)
					end
				end
				ladder.Size = UDim2.new(1, 0, 0, #lad.rows * 58)
			end)

			-- Settings, for the Leader and Co-Leaders.
			if officer then
				kit.heading(list, nextOrder(), "⚙️ Crew settings")
				local panel = box(list, nextOrder(), 10, "Settings")
				local look, y, motto = lookEditor(panel, 10, c)
				Ui.buy({ Name = "Save", Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 44), Parent = panel }, "Save settings", "green", function()
					look.motto = motto.Text
					call("crewSettings", look, function()
						kit.toast("Crew settings saved")
					end)
				end, 18)
				panel.Size = UDim2.new(1, 0, 0, y + 56)
			end

			-- Leave.
			local leaveRow = Ui.new("Frame", { Name = "LeaveRow", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Parent = list })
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
			Ui.buy({ Name = "Leave", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(260, 42), Parent = leaveRow }, if state.confirm == "leave" then "Tap again to leave" else "Leave crew", "grey", function()
				if state.confirm == "leave" then
					state.confirm = nil
					call("crewLeave", nil, function()
						kit.toast(`You left {c.name}{heirNote}`)
					end)
				else
					state.confirm = "leave"
					kit.toast(if #members <= 1 then "You're the last one: leaving closes the crew. Tap again to leave." else `Tap Leave again to leave{heirNote}`)
					redraw()
				end
			end, 17)
			return
		end

		-- ── Not in a crew ─────────────────────────────────────────────────────────────────────
		-- (Last week's chest still opens after leaving the crew that earned it.)
		Crew.goal(list, nextOrder, res.goal, openChest)
		Crew.battleChests(list, nextOrder, res.battle, claimBattle)
		if not res.house then
			local lock = box(list, nextOrder(), 120, "Locked")
			Ui.text({ Text = "🔒 Crews open with a Crew House", TextSize = 19, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 26), Parent = lock })
			Ui.text({ Text = "Build one in your town to start or join a crew of up to 20 drivers.", Body = true, TextSize = 14, TextColor3 = Ui.MUTED, TextWrapped = true, Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 0, 22), Parent = lock })
			Ui.buy({ Name = "Build", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.fromOffset(220, 40), Parent = lock }, "🏗️ Build a Crew House", "green", function()
				kit.ctx.open("shop", "crew")
			end, 16)
			return
		end

		if state.creating then
			kit.heading(list, nextOrder(), "🛡️ Start a crew")
			local form = box(list, nextOrder(), 10, "Create")
			label(form, "Name", 10)
			local name = field(form, 32, state.name or "", "Crew name (3-24 letters)", 24, nil, "Name")
			label(form, "Tag", 80)
			local tag = field(form, 102, state.tag or "", "2-4 letters or numbers", 4, true, "Tag")
			local look, y, motto = lookEditor(form, 150, { emblem = data.CLAN_EMBLEMS[1], color = data.CLAN_COLORS[1], motto = "", minLevel = 1, joinMode = "open" })
			local coins = store.useGame.getState().coins or 0
			local afford = coins >= data.CLAN_COST
			Ui.buy({ Name = "Start", Position = UDim2.fromOffset(12, y), Size = UDim2.new(0.62, -18, 0, 44), Parent = form }, `Start crew · {money(data.CLAN_COST)}`, if afford then "green" else "broke", function()
				if not afford then
					kit.toast(`You need {money(data.CLAN_COST)} to start a crew`)
					return
				end
				local spec = table.clone(look)
				spec.motto = motto.Text
				spec.name, spec.tag = name.Text, (tag.Text:upper():gsub("[^A-Z0-9]", ""))
				state.name, state.tag = name.Text, tag.Text
				call("crewCreate", spec, function()
					state.creating, state.name, state.tag = nil, nil, nil
					kit.toast("🛡️ Your crew is ready!")
				end)
			end, 17)
			Ui.buy({ Name = "Cancel", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, y), Size = UDim2.new(0.38, -12, 0, 44), Parent = form }, "Cancel", "grey", function()
				state.creating = nil
				redraw()
			end, 17)
			form.Size = UDim2.new(1, 0, 0, y + 56)
			return
		end

		-- Search and Start.
		local bar = Ui.new("Frame", { Name = "Search", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = list })
		local searchHolder = Ui.new("Frame", { Size = UDim2.new(1, -170, 1, 0), BackgroundTransparency = 1, Parent = bar })
		local q = field(searchHolder, 2, state.q or "", "🔎 Search by name or tag", 24)
		q.Parent.Position = UDim2.fromOffset(0, 2)
		q.Parent.Size = UDim2.new(1, -60, 0, 40)
		Ui.buy({ Name = "Find", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 3), Size = UDim2.fromOffset(54, 38), Parent = searchHolder }, "Go", "garage", function()
			state.q = q.Text
			redraw()
		end, 15)
		Ui.buy({ Name = "StartCrew", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 3), Size = UDim2.fromOffset(160, 38), Parent = bar }, "+ Start a crew", "green", function()
			state.creating = true
			redraw()
		end, 15)

		local rows = res.browse or {}
		if #rows == 0 then
			kit.note(list, nextOrder(), if state.q and state.q ~= "" then "No crews match that search." else "No crews yet. Start the first one and invite your friends!")
		end
		local level = res.level or 1
		for _, c in rows do
			local row = box(list, nextOrder(), 72, `Crew{c.tag}`)
			Crew.crest(row, c, 48, UDim2.fromOffset(10, 12))
			Ui.text({ Text = c.name, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(68, 6), Size = UDim2.new(1, -250, 0, 20), Parent = row })
			Crew.tag(row, c, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -132, 0, 8) })
			Ui.text({ Text = `{MODE_ICON[c.joinMode] or ""} 👥 {c.members}/{c.cap} · ⚡ {Ui.commas(c.power or 0)} · Lvl {c.minLevel}+`, Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(68, 27), Size = UDim2.new(1, -200, 0, 17), Parent = row })
			if c.motto and c.motto ~= "" then
				Ui.text({ Text = c.motto, Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(68, 46), Size = UDim2.new(1, -200, 0, 16), Parent = row })
			end
			local asked = table.find(res.asked or {}, c.id) ~= nil
			local text, kind, go = "Join", "green", function()
				call("crewAsk", c.id, function(r)
					kit.toast(if r == "joined" then `🛡️ You joined {c.name}!` else `✋ Asked to join {c.name}`)
				end)
			end
			if asked then
				text, kind, go = "⏳ Sent", "garage", function()
					call("crewCancel", c.id)
				end
			elseif c.joinMode == "closed" then
				text, kind, go = "🔒", "grey", function()
					kit.toast("That crew isn't taking new drivers")
				end
			elseif c.members >= c.cap then
				text, kind, go = "Full", "grey", function()
					kit.toast("That crew is full")
				end
			elseif level < c.minLevel then
				text, kind, go = `🔒 Lvl {c.minLevel}`, "grey", function()
					kit.toast(`Reach level {c.minLevel} to join`)
				end
			elseif c.joinMode == "request" then
				text = "✋ Ask"
			end
			Ui.buy({ Name = "Join", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(112, 40), Parent = row }, text, kind, go, 16)
		end
	end)
end

return Crew
