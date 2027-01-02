--!strict
-- The BUSINESSES menu (Kegan approved the plan 2026-12-25): the ladder's businesses side by side
-- (shared/Business), each with BUY (its price), the level it unlocks at, or MANAGE once it's yours.
-- MANAGE: its sign (RENAME: name and colour), stars, the three upgrades (KITCHEN, MENU, DECOR)
-- with their next level's price, the manager (hire, then the till to collect) and GO (on foot to
-- it). Opened by the FOR LEASE hoops (client/Business), the Warp menu's MY BUSINESS row and the
-- first-visit tip. arg: { kind = "cart" | "cafe" }? opens on that business.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Icons = require(script.Parent.Parent.Icons) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Business = require(script.Parent.Parent.Business) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Business")) :: any
local NameWait = require(Shared:WaitForChild("NameWait")) :: any
local ShopSigns = require(Shared:WaitForChild("ShopSigns")) :: any
local Storefront = require(Shared:WaitForChild("Storefront")) :: any
local SignEditor = require(script.Parent.Parent.SignEditor) :: any

local Panel = {}
Panel.id = "business"

local player = Players.LocalPlayer

local WHY = {
	coins = nil, -- (the server opens the game's "need more coins" card)
	gems = nil, -- (and the "need more gems" card)
	level = "Level up to unlock it",
	full = "Every spot is taken in this server",
	filter = "That name isn't allowed",
	name = "Use letters and numbers, up to 18",
	have = "You already own it",
	far = "Stand at your counter to open",
	taken = "Someone just leased it",
	empty = "The till is empty",
	max = "Already at the top level",
} :: { [string]: string? }

-- What each upgrade does, in a few words.
local TRACK_WORDS = { kitchen = "FASTER ORDERS", menu = "+10% PAY", decor = "MORE CUSTOMERS" }

local function level(): number
	local lv = 1
	pcall(function()
		local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
		lv = store.useGame.getState().level or 1
	end)
	return lv
end

-- The business's sign as a board: its name on its colour.
-- (Wide enough for four cards in a row: the cart, cafe, car wash and diner. The body inside is
-- 102 narrower on a laptop.)
local PANEL_W = 940

-- A milestone's prize, exactly, in a box: the limo, the aura's orb, the coins or the title on top
-- with its name; the gems under it.
local function prizePic(m: any, box: Frame)
	local top = Ui.new("Frame", { Name = "What", Size = UDim2.new(1, 0, 1, -30), BackgroundTransparency = 1, Parent = box })
	local Popups = script.Parent.Parent.Popups
	local okReal, BizPop = pcall(require, Popups.Business)
	local def = if okReal and m.car then (BizPop :: any).realCar(m.car) else nil
	local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
	if def then
		local Thumb = require(script.Parent.Parent.Thumb) :: any
		-- (The limo itself, big and centred: its picture says what it is, and its name beside it
		-- had no room once the car was in the game.)
		local pic = Thumb.car(m.car, UDim2.fromOffset(120, 52), { color = (def.colors or { "#1b1b1f" })[1], finish = "gloss", stripe = false })
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.new(0.5, 0, 0.5, 2)
		pic.Parent = top
		if (m.gems or 0) > 0 then
			Ui.text({ Name = "Gems", Text = `💎 {m.gems}`, TextSize = 18, Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 24), Parent = box })
		end
		return
	end
	local name = if m.car then "Magnate limo" elseif m.aura then (RollOdds.AURA_NAMES[m.aura] or m.aura) elseif (m.coins or 0) > 0 then Ui.compact(m.coins) else (m.title or "")
	local words = string.upper(name)
	-- (The orb or coin and its words side by side, centred in the box as one group.)
	local picW = if m.aura then 40 elseif not m.car and (m.coins or 0) > 0 then 34 else 0
	local gap = if picW > 0 then 8 else 0
	local size = Ui.fitSize(words, 20, 140 - picW - gap, 11)
	local wordsW = math.ceil(Ui.textWidth(words, size)) + 6
	local left = -(picW + gap + wordsW) / 2
	if m.aura then
		local SecretPrize = require(Popups.SecretPrize) :: any
		SecretPrize.orb(top, m.aura, picW, UDim2.new(0.5, left + picW / 2, 0.5, 2))
	elseif picW > 0 then
		local c = Icons.picture("coin", top, picW)
		c.AnchorPoint = Vector2.new(0, 0.5)
		c.Position = UDim2.new(0.5, left, 0.5, 2)
	end
	Ui.text({ Name = "Name", Text = words, TextSize = size, TextColor3 = Color3.fromHex("#ffb020"), Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, left + picW + gap, 0.5, 2), Size = UDim2.fromOffset(wordsW, 30), Parent = top })
	if (m.gems or 0) <= 0 then
		top.Size = UDim2.fromScale(1, 1)
		return
	end
	Ui.text({ Name = "Gems", Text = `💎 {m.gems}`, TextSize = 18, Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 24), Parent = box })
end

local function signBoard(parent: Instance, name: string, color: number, props: { [string]: any }, fit: number?): Frame
	local c = Rules.COLORS[color] or Rules.COLORS[1]
	local board = Ui.new("Frame", { Name = "Sign", BackgroundColor3 = Color3.fromHex(c.bg), Parent = parent }, { Ui.corner(14), Ui.stroke(3, Ui.LINE) })
	for k, v in props do
		(board :: any)[k] = v
	end
	-- (Long names step down to fit the board: `fit` is its width for words, on a laptop.)
	local words = string.upper(name)
	Ui.text({ Name = "Name", Text = words, TextSize = if fit then Ui.fitSize(words, 26, fit, 11) else 26, TextColor3 = Color3.fromHex(c.tc), Stroke = 2.5, StrokeColor = Color3.fromHex(c.ts), Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Parent = board })
	return board
end

function Panel.open(ctx: any, arg: any): Instance
	local overlay, _, body, extras = Ui.panel(ctx.gui, "BUSINESSES", { width = PANEL_W, height = 470, onClose = ctx.close })
	local content = Ui.new("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })
	local view = "list"
	local focus: string? = nil
	if type(arg) == "table" and Rules.kind(arg.kind) and Business.mine().owned[arg.kind] then
		view, focus = if arg.view == "name" then "name" else "manage", arg.kind
	elseif type(arg) == "table" and arg.view == "goals" then
		view = "goals"
	end
	local busy = false
	local render: () -> ()

	local function ask(op: string, a: any?, b: any?, c: any?, done: ((data: any) -> ())?, stay: boolean?)
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local res = Business.ask(op, a, b, c)
			busy = false
			if not overlay.Parent then
				return
			end
			if res.ok then
				if done then
					done(res.data)
				end
			else
				local why = WHY[res.why] or NameWait.words(res.why)
				if why then
					ctx.toast(why)
				elseif res.why ~= "coins" and res.why ~= "gems" then
					ctx.toast("Try again")
				end
				pcall(Sfx.error)
				if stay then
					return -- (what they've made stays on the screen, to change and try again)
				end
			end
			render()
		end)
	end

	-- ---- The ladder: one card per business on sale ----
	local function listView()
		local kinds = {}
		for _, k in Rules.KINDS do
			if k.open then
				table.insert(kinds, k)
			end
		end
		local mine = Business.mine()
		local lv = level()
		local gap = 18
		local n = #kinds
		local function buyIt(k: any, gems: boolean?)
			ask("buy", k.id, gems, nil, function()
				pcall(Sfx.buy)
				-- (Straight to its sign: name it, free.)
				view, focus = "name", k.id
			end)
		end
		if n > 4 then
			-- All six at once, no scrolling (Kegan's UI audit, 2026-12-25: the scrolling row hid the
			-- fifth and sixth with no sign there were more): three across, two down, each card its
			-- picture beside its name, what it earns (or its stars) under, and its button at the foot.
			local cols, rows, g = 3, math.ceil(n / 3), 14
			for i, k in kinds do
				local own = mine.owned[k.id]
				local col, rw = (i - 1) % cols, math.floor((i - 1) / cols)
				local card = Ui.new("Frame", {
					Name = `Card{k.id}`,
					BackgroundColor3 = Ui.WHITE,
					Position = UDim2.new(col / cols, col * g / cols, rw / rows, rw * g / rows),
					Size = UDim2.new(1 / cols, -g * (cols - 1) / cols, 1 / rows, -g * (rows - 1) / rows - 4),
					Parent = content,
				}, { Ui.corner(18), Ui.stroke(3, Ui.EDGE) })
				local PIC = 84
				local tile = Ui.new("Frame", { Name = "Picture", BackgroundColor3 = Ui.WHITE, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(PIC, PIC), Parent = card }, { Ui.corner(14), Ui.gradient(k.color, k.dark), Ui.stroke(3, Ui.LINE) })
				Ui.emojiIcon({ Name = "Icon", Text = k.icon, TextSize = 54, Size = UDim2.fromScale(1, 1), Parent = tile })
				-- (The card's own width for words, on a laptop: the body's third less the picture.)
				local cardW = (PANEL_W - 102 - g * (cols - 1)) / cols
				local wordsW = cardW - PIC - 36
				if own then
					signBoard(card, own.name, own.color, { Position = UDim2.fromOffset(PIC + 22, 14), Size = UDim2.new(1, -PIC - 34, 0, 46) }, wordsW - 22)
					Ui.text({ Name = "Stars", Text = Business.stars(own.stars or 3), TextSize = 22, Position = UDim2.fromOffset(PIC + 22, 64), Size = UDim2.new(1, -PIC - 34, 0, 30), Parent = card })
				else
					-- (Its name on up to two lines, beside the picture.)
					local words = string.upper(k.name)
					local a, b = string.match(words, "^(%S+) (.+)$")
					local one = Ui.fitSize(words, 24, wordsW, 10)
					local text, ts = words, one
					if one < 20 and a and b then
						local two = math.min(Ui.fitSize(a, 24, wordsW, 10), Ui.fitSize(b, 24, wordsW, 10))
						if two > one then
							text, ts = a .. "\n" .. b, two
						end
					end
					Ui.text({ Name = "Name", Text = text, TextSize = ts, FontFace = Ui.displayFont(ts), TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(PIC + 24, 12), Size = UDim2.new(1, -PIC - 36, 0, 48), Parent = card })
					-- (What it earns, under its name.)
					local earn = `💰 {Ui.compact(k.hourly)} AN HOUR`
					Ui.text({ Name = "Earn", Text = earn, TextSize = Ui.fitSize(earn, 18, wordsW, 11, Ui.HEAVY_ENUM), Body = true, Weight = "heavy", TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(PIC + 24, 62), Size = UDim2.new(1, -PIC - 36, 0, 26), Parent = card })
				end
				local foot = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, 46), Parent = card }
				if own then
					foot.Name = "Action"
					Ui.buy(foot, "MANAGE", "garage", function()
						pcall(Sfx.click)
						view, focus = "manage", k.id
						render()
					end, 22)
				elseif lv < k.level then
					foot.Name = "Action"
					Ui.buy(foot, `🔒 LEVEL {k.level}`, "grey", function()
						ctx.toast(`Reach level {k.level} to unlock the {k.name}`)
					end, 20)
				elseif k.gems then
					-- (The dealership: coins or gems, side by side.)
					Ui.buy({ Name = "Action", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.new(0.5, -17, 0, 46), Parent = card }, `💰 {Ui.compact(k.price)}`, "green", function()
						buyIt(k)
					end, 20)
					Ui.buy({ Name = "ActionGems", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), Size = UDim2.new(0.5, -17, 0, 46), Parent = card }, `💎 {Business.commas(k.gems)}`, "gem", function()
						buyIt(k, true)
					end, 20)
				else
					foot.Name = "Action"
					Ui.buy(foot, `💰 {Business.commas(k.price)}`, "green", function()
						buyIt(k)
					end, 22)
				end
			end
			return
		end
		-- Up to four: shares of the body's own width, so the row reaches both its edges on every screen.
		local row: GuiObject = content
		local nameW = (PANEL_W - 102 - gap * (n - 1)) / n - 24
		for i, k in kinds do
			local own = mine.owned[k.id]
			local at = UDim2.new((i - 1) / n, (i - 1) * gap / n, 0, 0)
			local size = UDim2.new(1 / n, -gap * (n - 1) / n, 1, -4)
			local card = Ui.new("Frame", { Name = `Card{k.id}`, BackgroundColor3 = Ui.WHITE, Position = at, Size = size, Parent = row }, { Ui.corner(20), Ui.stroke(3, Ui.EDGE) })
			-- The picture: its icon big on its colour.
			local PH = 170
			local tile = Ui.new("Frame", { Name = "Picture", BackgroundColor3 = Ui.WHITE, Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, PH), Parent = card }, { Ui.corner(16), Ui.gradient(k.color, k.dark), Ui.stroke(3, Ui.LINE) })
			local top = PH + 26
			Ui.emojiIcon({ Name = "Icon", Text = k.icon, TextSize = 96, Size = UDim2.fromScale(1, 1), Parent = tile })
			if own then
				signBoard(card, own.name, own.color, { Position = UDim2.fromOffset(12, top), Size = UDim2.new(1, -24, 0, 50) }, nameW - 36)
				Ui.text({ Name = "Stars", Text = Business.stars(own.stars or 3), TextSize = 26, Position = UDim2.fromOffset(12, top + 60), Size = UDim2.new(1, -24, 0, 34), Parent = card })
			else
				local words = string.upper(k.name)
				local ts = Ui.fitSize(words, 26, nameW - 14, 14)
				Ui.text({ Name = "Name", Text = words, TextSize = ts, FontFace = Ui.displayFont(ts), TextColor3 = Ui.INK, Position = UDim2.fromOffset(12, top), Size = UDim2.new(1, -24, 0, 40), Parent = card })
				local earn = `💰 {Business.commas(k.hourly)} AN HOUR`
				Ui.text({ Name = "Earn", Text = earn, TextSize = Ui.fitSize(earn, 20, nameW - 12, 13, Ui.HEAVY_ENUM), Body = true, TextColor3 = Ui.INK, Position = UDim2.fromOffset(12, top + 44), Size = UDim2.new(1, -24, 0, 32), Parent = card })
			end
			local btnProps = { Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.new(1, -40, 0, 64), Parent = card }
			if own then
				Ui.buy(btnProps, "MANAGE", "garage", function()
					pcall(Sfx.click)
					view, focus = "manage", k.id
					render()
				end, 26)
			elseif lv < k.level then
				Ui.buy(btnProps, `🔒 LEVEL {k.level}`, "grey", function()
					ctx.toast(`Reach level {k.level} to unlock the {k.name}`)
				end, 24)
			else
				Ui.buy(btnProps, `💰 {Business.commas(k.price)}`, "green", function()
					buyIt(k)
				end, 28)
			end
		end
	end

	-- ---- One business: sign, stars, upgrades, manager, GO ----
	local function manageView(kindId: string)
		local k = Rules.kind(kindId)
		local own = Business.mine().owned[kindId]
		if not k or not own then
			view = "list"
			listView()
			return
		end
		-- The top row: back, the sign (tap to rename), stars, GO.
		local _, backFace = Ui.button({ Name = "Back", Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(60, 60), Parent = content }, "menu", function()
			pcall(Sfx.click)
			view = "list"
			render()
		end, { radius = 18, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#9a5a00") })
		Icons.draw("back", backFace, 26, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		signBoard(content, own.name, own.color, { Position = UDim2.fromOffset(74, 0), Size = UDim2.fromOffset(330, 60) }, 310)
		Ui.buy({ Name = "Rename", Position = UDim2.fromOffset(414, 2), Size = UDim2.fromOffset(120, 56), Parent = content }, if table.find(Business.SHOP_KINDS, k.id) then "SIGN" else "RENAME", "garage", function()
			pcall(Sfx.click)
			view = "name"
			render()
		end, 20)
		Ui.text({ Name = "Stars", Text = Business.stars(own.stars or 3), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(544, 0), Size = UDim2.new(1, -548, 0, 60), Parent = content })
		-- The three upgrades.
		local gap = 14
		for i, t in Rules.TRACKS do
			local lvl = own[t.id] or 0
			local cost = Rules.upgradeCost(k, lvl)
			local tile = Ui.new("Frame", { Name = `Up{t.id}`, BackgroundColor3 = Ui.WHITE, Position = UDim2.new((i - 1) / 3, (i - 1) * gap / 3, 0, 74), Size = UDim2.new(1 / 3, -gap * 2 / 3, 1, -74 - 92 - 14), Parent = content }, { Ui.corner(18), Ui.stroke(3, Ui.EDGE) })
			local named = (Rules.TRACK_NAMES[k.id] or {})[t.id] or {}
			Ui.text({ Name = "Track", Text = `{t.icon} {named[1] or t.name}`, TextSize = 26, FontFace = Ui.displayFont(26), TextColor3 = Ui.INK, Position = UDim2.fromOffset(8, 10), Size = UDim2.new(1, -16, 0, 34), Parent = tile })
			Ui.text({ Name = "Does", Text = named[2] or TRACK_WORDS[t.id], TextSize = 18, Body = true, TextColor3 = Ui.INK, Position = UDim2.fromOffset(8, 46), Size = UDim2.new(1, -16, 0, 24), Parent = tile })
			-- Its five levels as pips.
			local pipW, pipGap = 26, 8
			local pipsW = Rules.LEVELS * pipW + (Rules.LEVELS - 1) * pipGap
			for p = 1, Rules.LEVELS do
				Ui.new("Frame", { Name = `Pip{p}`, BackgroundColor3 = if p <= lvl then Color3.fromHex(t.color) else Color3.fromHex("#dfe6ef"), Position = UDim2.new(0.5, -pipsW / 2 + (p - 1) * (pipW + pipGap), 0, 82), Size = UDim2.fromOffset(pipW, 18), Parent = tile }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
			end
			local bp = { Name = "Buy", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -28, 0, 58), Parent = tile }
			if cost then
				Ui.buy(bp, `💰 {Business.commas(cost)}`, "green", function()
					ask("upgrade", k.id, t.id, nil, function()
						pcall(Sfx.reward)
					end)
				end, 24)
			else
				Ui.buy(bp, "MAX", "grey", nil, 24)
			end
		end
		-- The manager and the till; GO.
		local bar = Ui.new("Frame", { Name = "Staff", BackgroundColor3 = Ui.WHITE, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 92), Parent = content }, { Ui.corner(18), Ui.stroke(3, Ui.EDGE) })
		if own.manager then
			Ui.text({ Name = "Till", Text = `👔 TILL  💰 {Business.commas(own.till or 0)}`, TextSize = 26, TextColor3 = Ui.INK, FontFace = Ui.displayFont(26), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -420, 1, 0), Parent = bar })
			Ui.buy({ Name = "Collect", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -210, 0.5, 0), Size = UDim2.fromOffset(180, 60), Parent = bar }, "COLLECT", "green", function()
				ask("collect", k.id, nil, nil, function(coins: any)
					pcall(Sfx.coin)
					ctx.toast(`💰 +{Business.commas(tonumber(coins) or 0)}`)
				end)
			end, 24)
		else
			Ui.text({ Name = "Hire", Text = "👔 MANAGER", TextSize = 26, TextColor3 = Ui.INK, FontFace = Ui.displayFont(26), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -420, 0, 34), Parent = bar })
			Ui.text({ Name = "Does", Text = "EARNS WHILE YOU'RE AWAY", TextSize = 18, Body = true, Weight = "heavy", TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 48), Size = UDim2.new(1, -420, 0, 26), Parent = bar })
			Ui.buy({ Name = "HireBuy", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -210, 0.5, 0), Size = UDim2.fromOffset(180, 60), Parent = bar }, `💰 {Business.commas(Rules.managerCost(k))}`, "green", function()
				ask("hire", k.id, nil, nil, function()
					pcall(Sfx.reward)
				end)
			end, 24)
		end
		Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(180, 60), Parent = bar }, "📍 GO", "garage", function()
			ctx.close()
			task.spawn(function()
				if not Business.go(k.id) then
					ctx.toast(if own.spot then "Try again" else WHY.full :: string)
				end
			end)
		end, 24)
	end

	-- ---- A shop's sign: client/SignEditor on the shop's own front ----
	local function signEditor(k: any, own: any)
		-- (A wide shop's middle 26 studs: the sign's the size it is there, and big on the screen.)
		local unit = Business.shopUnit(k.id, own.spot)
		unit.w = math.min(unit.w, 26)
		local front = {}
		Storefront.front(front, unit, 0)
		local round = {}
		for _, p in front do
			if not p.sign and not p.who and p.s ~= "Car" then
				table.insert(round, p)
			end
		end
		-- The building round it, the room behind it and the sidewalk, plain: no sky through the door.
		local H, half = Storefront.HEIGHT, unit.w / 2
		for _, b in {
			{ "Wall", 0, H + 15, 2, unit.w + 60, 30, 3, "#b5876b", "Brick" },
			{ "Wall", half + 15, H / 2, 2, 30, H, 3, "#b5876b", "Brick" },
			{ "Wall", -half - 15, H / 2, 2, 30, H, 3, "#b5876b", "Brick" },
			{ "Room", 0, 9, 14, unit.w, 20, 1, "#6d5d4f", "SmoothPlastic" },
			{ "Walk", 0, -0.6, -30, unit.w + 90, 1, 100, "#9a9ea4", "Concrete" },
		} do
			table.insert(round, { n = b[1], s = "Block", u = b[2], y = b[3], v = b[4], w = b[5], h = b[6], d = b[7], c = b[8], m = b[9], lod = "near" })
		end
		SignEditor.mount(content, {
			look = { name = own.name, color = own.color, design = own.design or ShopSigns.DESIGN[Storefront.style(unit.kind, unit.seed, unit.district)] or "raised", symbol = own.symbol or (if table.find(ShopSigns.SYMBOLS, unit.kind) then unit.kind else "none") },
			colors = Rules.COLORS,
			nameMax = Rules.NAME_MAX,
			front = round,
			tab = if type(arg) == "table" then arg.tab else nil,
			sign = function(l: any)
				return Storefront.ownSign(unit, { name = if Rules.cleanName(l.name) then l.name else string.upper(k.short), tc = l.tc, bg = l.bg, design = l.design, symbol = l.symbol })
			end,
			view = { x = 0, y = 11, z = 0, w = unit.w },
			save = if own.named then `SAVE 💰 {Business.commas(Rules.RENAME)}` else "SAVE FREE",
			onBack = function()
				view = "manage"
				render()
			end,
			onSave = function(l: any)
				local clean = Rules.cleanName(l.name)
				if not clean then
					ctx.toast(WHY.name :: string)
					pcall(Sfx.error)
					return
				end
				if clean == own.name and l.color == own.color and l.design == own.design and l.symbol == own.symbol then
					view = "manage"
					render()
					return
				end
				ask("name", k.id, clean, { color = l.color, design = l.design, symbol = l.symbol }, function()
					pcall(Sfx.reward)
					view = "manage"
				end, true)
			end,
		})
	end

	-- ---- The sign: name and colour ----
	local nameText: string? = nil
	local nameColor: number? = nil
	local function nameView(kindId: string)
		local k = Rules.kind(kindId)
		local own = Business.mine().owned[kindId]
		if not k or not own then
			view = "list"
			listView()
			return
		end
		if table.find(Business.SHOP_KINDS, kindId) then
			signEditor(k, own)
			return
		end
		nameText = nameText or own.name
		nameColor = nameColor or own.color
		Ui.text({ Name = "Ask", Text = `NAME YOUR {string.upper(k.short)}`, TextSize = 30, FontFace = Ui.displayFont(30), TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 40), Parent = content })
		local preview = signBoard(content, nameText :: string, nameColor :: number, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(460, 84) })
		local input = Ui.new("TextBox", {
			Name = "NameBox",
			PlaceholderText = "Type a name",
			Text = nameText,
			ClearTextOnFocus = false,
			FontFace = Ui.BODY,
			TextSize = 26,
			TextColor3 = Ui.INK,
			PlaceholderColor3 = Color3.fromHex("#8aa0b8"),
			BackgroundColor3 = Color3.fromHex("#eaf1fb"),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 150),
			Size = UDim2.fromOffset(460, 58),
			Parent = content,
		}, { Ui.corner(14), Ui.stroke(3, Ui.EDGE), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }) }) :: TextBox
		input:GetPropertyChangedSignal("Text"):Connect(function()
			if #input.Text > Rules.NAME_MAX then
				input.Text = string.sub(input.Text, 1, Rules.NAME_MAX)
			end
			nameText = input.Text
			local l = preview:FindFirstChild("Name") :: TextLabel?
			if l then
				Ui.setText(l, string.upper(input.Text))
			end
		end)
		-- The eight colours.
		local D, g = 50, 14
		local rowW = #Rules.COLORS * D + (#Rules.COLORS - 1) * g
		for i, c in Rules.COLORS do
			local sw = Ui.new("TextButton", { Name = `Color{i}`, Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromHex(c.bg), Position = UDim2.new(0.5, -rowW / 2 + (i - 1) * (D + g), 0, 224), Size = UDim2.fromOffset(D, D), Parent = content }, { Ui.round(), Ui.stroke(if i == nameColor then 5 else 3, if i == nameColor then Ui.WHITE else Ui.LINE) })
			if i == nameColor then
				Ui.new("Frame", { Name = "Ring", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 10, 1, 10), Parent = sw }, { Ui.round(), Ui.stroke(3, Ui.LINE) })
			end
			Ui.onTap(sw, function()
				pcall(Sfx.click)
				nameColor = i
				render()
			end)
		end
		local free = not own.named
		Ui.buy({ Name = "Save", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(300, 66), Parent = content }, if free then "SAVE FREE" else `SAVE 💰 {Business.commas(Rules.RENAME)}`, "green", function()
			local clean = Rules.cleanName(input.Text)
			if not clean then
				ctx.toast(WHY.name :: string)
				pcall(Sfx.error)
				return
			end
			if clean == own.name and nameColor == own.color then
				view = "manage"
				render()
				return
			end
			ask("name", k.id, clean, nameColor, function()
				pcall(Sfx.reward)
				nameText, nameColor = nil, nil
				view = "manage"
			end)
		end, 26)
	end

	-- ---- The goals: each milestone, how far you are, and exactly what it gives ----
	local function goalsView()
		local rec = Business.mine()
		local r = { served = rec.served or 0, taken = rec.taken or 0, owned = {} }
		for id, own in rec.owned or {} do
			r.owned[id] = { recent = "", decor = 5, stars = own.stars }
		end
		local got = rec.ms or 0
		local gap = 12
		local cols, rows = 2, math.ceil(#Rules.MILESTONES / 2)
		local wordSize = 22
		local wordsW = (PANEL_W - 102 - gap) / cols - 84 - 170 - 4
		for _, m in Rules.MILESTONES do
			wordSize = math.min(wordSize, Ui.fitSize(string.upper(m.words), 22, wordsW, 12, Ui.HEAVY_ENUM))
		end
		for i, m in Rules.MILESTONES do
			local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
			local done = bit32.band(got, m.bit) ~= 0
			local tile = Ui.new("Frame", {
				Name = `Goal{m.key}`,
				BackgroundColor3 = if done then Ui.GILT else Ui.WHITE,
				Position = UDim2.new(col / cols, col * gap / cols, row / rows, row * gap / rows),
				Size = UDim2.new(1 / cols, -gap * (cols - 1) / cols, 1 / rows, -gap * (rows - 1) / rows),
				Parent = content,
			}, { Ui.corner(18), Ui.stroke(3, if done then Color3.fromHex("#e0a800") else Ui.EDGE) })
			-- The icon, the goal and how far: a bar with its count, or DONE.
			local ic = Ui.new("Frame", { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = Color3.fromHex("#ffd23f"), Parent = tile }, { Ui.corner(14), Ui.stroke(2.5, Ui.LINE) })
			Ui.emojiIcon({ Name = "Pic", Text = m.icon, TextSize = 34, Size = UDim2.fromScale(1, 1), Parent = ic })
			local words = string.upper(m.words)
			-- (One size for every row: the size the longest fits, on a laptop.)
			Ui.text({ Name = "Words", Text = words, TextSize = wordSize, Body = true, Weight = "heavy", TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 84, 0.5, -30), Size = UDim2.new(1, -84 - 170, 0, 26), Parent = tile })
			local have, need = 0, 1
			if m.served then
				have, need = math.min(r.served, m.served), m.served
			elseif m.taken then
				have, need = math.min(r.taken, m.taken), m.taken
			elseif m.fiveStar then
				local best = 0
				for _, own in rec.owned or {} do
					best = math.max(best, own.stars or 0)
				end
				have, need = math.min(best, 5), 5
			elseif m.all then
				local n = 0
				for _ in rec.owned or {} do
					n += 1
				end
				have, need = math.min(n, #Rules.KINDS), #Rules.KINDS
			end
			if done then
				have = need
			end
			local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.new(0, 84, 0.5, 2), Size = UDim2.new(1, -84 - 170, 0, 26), BackgroundColor3 = Color3.fromHex("#dfe6ef"), Parent = tile }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
			Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(have / need, 0, 1), 1), BackgroundColor3 = Color3.fromHex(if done then "#ffc94a" else "#5fd35a"), Parent = bar }, { Ui.round() }), 26)
			local count = if done then "DONE" elseif need >= 1000 then `{Ui.compact(have)} / {Ui.compact(need)}` else `{have} / {need}`
			Ui.text({ Name = "Count", Text = count, TextSize = 16, Stroke = 2, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), Parent = bar })
			-- The prize, exactly: the car, the aura's orb, coins or the title, the gems under it.
			local prize = Ui.new("Frame", { Name = "Prize", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.new(0, 156, 1, -20), BackgroundColor3 = Color3.fromHex("#eef3fa"), Parent = tile }, { Ui.corner(12) })
			prizePic(m, prize)
		end
	end

	function render()
		for _, c in content:GetChildren() do
			c:Destroy()
		end
		if view == "goals" then
			goalsView()
		elseif view == "manage" and focus then
			manageView(focus)
		elseif view == "name" and focus then
			nameView(focus)
		else
			listView()
		end
	end
	local conn = player:GetAttributeChangedSignal("Biz"):Connect(function()
		-- (Not while typing a name: it would clear the box.)
		if overlay.Parent and not busy and view ~= "name" then
			render()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
	end)
	-- 🏆 in the header: the goals (milestones), and back.
	if extras then
		local face: Instance? = nil
		local function label()
			local l = face and face:FindFirstChildWhichIsA("TextLabel", true)
			if l then
				(l :: TextLabel).Text = if view == "goals" then "◀ BACK" else "🏆 GOALS"
			end
		end
		local _, f = Ui.button({ Name = "Goals", LayoutOrder = 1, Size = UDim2.fromOffset(150, 40), Parent = extras }, "white", function()
			pcall(Sfx.click)
			view = if view == "goals" then "list" else "goals"
			label()
			render()
		end, { radius = 12, text = "🏆 GOALS", textSize = 18, textColor = Ui.INK })
		face = f
		label()
	end
	render()
	return overlay
end

return Panel
