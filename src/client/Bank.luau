--!strict
-- The Store (the web game's BankPanel and CarPacksPanel, ui/Bank.tsx, ui/CarPacks.tsx), laid out
-- as a Roblox game's Robux store: two tabs of one menu, Car Passes first. Prices show the Robux
-- mark and the number on a big green button; BEST VALUE / MOST POPULAR tags sit on the cards. Gems: the gem packs as cards, each with its art, the gems it gives (bonus included),
-- the bonus, the coins and parts for the player's level, and one Robux price button. Car Packs: the
-- pack-only cars on coloured stages, the super and hyper cars taking turns on a big stage first, one
-- of each per account.
--
-- Prices come from the server (server/Purchases): Developer Products for gems, Game Passes for car
-- packs, in Robux. A pack whose product or pass isn't made yet shows "Soon". Paying happens in
-- Roblox's own prompt; the server adds the pack, the menu redraws with the new gems and the
-- purchase splash shows (client/Popups/Bought).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local packs = require(ReplicatedStorage.Shared.PackNames).apply(require(Game.bucksPacks)) :: any
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local Thumb = require(script.Parent.Thumb)
local Remote = require(script.Parent.Remote)
local BoostShop = require(ReplicatedStorage.Shared.BoostShop) :: any
local GemShop = require(ReplicatedStorage.Shared.GemShop) :: any
local Players = game:GetService("Players")

local Bank = {}

local LINE = Ui.LINE
local ZERO = { engine = 0, turbo = 0, tires = 0, weight = 0 }

-- Robux buys (gem packs, car packs) are always open: no Crew House or tutorial step needed.
-- (The gems pill that opens the Bank still appears with the finished tutorial, shared/Tutorial.)
function Bank.unlocked(_s: any): boolean
	return true
end

-- Each car pack's stage colours (CarPacks.tsx THEME): the backdrop's two ends and the glow.
local THEME: { [string]: { string } } = {
	scatto = { "#2a0606", "#b71c1c", "#ff8a80" },
	stinger = { "#3e2a00", "#c88a00", "#ffd54f" },
	thunderjet = { "#0d2410", "#2e7d32", "#ffb74d" },
	sora = { "#2a0a12", "#8e1b2c", "#ef9a9a" },
	hayate = { "#1c0b2e", "#6a1b9a", "#ce93d8" },
	kestrel = { "#04221f", "#00796b", "#64ffda" },
	firebolt = { "#3a0d05", "#b4300c", "#ff7043" },
	kaze = { "#061a3a", "#1565c0", "#4fc3f7" },
	sturm = { "#14260f", "#4e6b1e", "#c5e1a5" },
	vanta = { "#4527a0", "#00acc1", "#00e5ff" },
}

local function tierOf(pi: number): string
	return if pi >= 115 then "Hyper" elseif pi >= 100 then "Super" else "New"
end

local WHY = {
	soon = "Packs aren't on sale yet. You weren't charged.",
	owned = "Already yours. Check your garage.",
	["slow down"] = "Slow down a little",
	gems = "Not enough gems",
}

local function priceText(robux: number?): string
	return if robux then `R$ {Ui.commas(robux)}` else "Soon"
end

-- Everything in the Store moves a little, as the animated skins do (Kegan, 2026-12-11: "make
-- everything shine and animated"): each card's sunburst turns slowly and its glow breathes, the art
-- on it (gems, potions, the car) bobs gently, and a soft light sweeps across the card, its price
-- button and its tag now and then, all cards together. One frame loop per card; all of it
-- stops with Reduced Motion (Motion.loop) and when the Store closes.
local Motion = require(script.Parent.Motion) :: any
-- Every shine in the Store sweeps at the same moment, on one shared clock (Kegan, 2026-12-14:
-- "make all cards shimmer at the same time"): a card drawn later starts part way through.
local function nextPhase(): number
	return os.clock() % 4.2
end
-- The art's float: every card's art rises and settles together on one clock (Kegan's "in sync"
-- rule) in one eased move, BOB_PX up and back every BOB_PERIOD seconds, like a Roblox shop's
-- icons (Kegan, 2026-12-14: "one fluid motion, no jitters"). Roblox draws an upright GuiObject
-- at whole pixels, so the old 3 px bob stepped a pixel at a time ("choppy"); anything with a
-- Rotation is drawn where it really is, so the moving pieces get a tilt too small to see and
-- glide between pixels instead.
local BOB_PX, BOB_PERIOD, SUBPIXEL_TILT = 8, 1.6, 0.01
local function bobAt(now: number): number
	-- (Centred on where the art was laid out, BOB_PX/2 either way, so it keeps clear of the stage edges.)
	return BOB_PX * 0.5 * math.cos(now * 2 * math.pi / BOB_PERIOD)
end
local function glide(g: GuiObject)
	for _, d in { g, table.unpack(g:GetDescendants()) } do
		if d:IsA("GuiObject") and d.Rotation == 0 then
			d.Rotation = SUBPIXEL_TILT
		end
	end
end
local function alive(stageF: GuiObject, holder: GuiObject)
	local glow = holder:FindFirstChild("Glow") :: GuiObject?
	local rays: { GuiObject } = {}
	for _, c in holder:GetChildren() do
		if c:IsA("GuiObject") and c ~= glow then
			table.insert(rays, c)
		end
	end
	table.sort(rays, function(a, b)
		return a.Rotation < b.Rotation
	end)
	local base: { [GuiObject]: UDim2 } = {}
	local seed = os.clock() -- (one shared clock: every card breathes and bobs together)
	Motion.loop(stageF, function(t: number)
		-- (Each ray turned on its own: a parent's Rotation isn't something to lean on for its children.)
		for k, ray in rays do
			ray.Rotation = (k - 1) * 15 + t * 10
		end
		if glow then
			local k = 1 + 0.08 * math.sin((t + seed) * 2.2)
			glow.Size = UDim2.fromOffset(110 * k, 110 * k)
		end
		local off = bobAt(os.clock())
		for _, c in stageF:GetChildren() do
			if c:IsA("GuiObject") and (c:IsA("ImageLabel") or c:IsA("ViewportFrame") or c:GetAttribute("Bob")) then
				local b = base[c]
				if not b then
					b = c.Position
					base[c] = b
					glide(c)
				end
				c.Position = UDim2.new(b.X.Scale, b.X.Offset, b.Y.Scale, b.Y.Offset + off)
			end
		end
	end)
	Ui.shine(stageF, 4.2, true, nextPhase()).BackgroundTransparency = 0.5
end

-- A ribbon on a card's top edge (the web's .ribbon), in the featured gold.
-- Big and upper case, as a Roblox store's BEST VALUE / MOST POPULAR tags.
local TAG_COLORS: { [string]: { string } } = {
	["MOST POPULAR"] = { "#ff6b9a", "#e0245e" },
	["BEST VALUE"] = { "#ffe066", "#f0a400" },
}
local function ribbon(face: Instance, text: string, colors: { string }?)
	text = string.upper(text)
	local c = colors or TAG_COLORS[text] or { "#ffb02e", "#ff8f00" }
	local r = Ui.new("Frame", { Name = "Tag", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -14), Size = UDim2.fromOffset(Ui.textWidth(text, 16) + 26, 28), BackgroundColor3 = Ui.WHITE, ZIndex = 6, Parent = face }, {
		Ui.corner(10),
		Ui.stroke(2.5),
		Ui.gradient(c[1], c[2]),
	})
	Ui.text({ Text = text, TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 6, Stroke = 1.5, StrokeColor = LINE, Shadow = 1.5, Parent = r })
	Ui.shine(r, 4.2, true, nextPhase()).ZIndex = 7
	return r
end

-- A grid of `cols` columns with cards `h` tall. (The HUD is laid out at the web's 1280x800 and
-- scaled down to fit a phone, so the sheet is never narrow enough to need fewer.)
local function grid(parent: Instance, order: number, cols: number, h: number): Frame
	local g = Ui.new("Frame", { Name = "Grid", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	Ui.new("UIPadding", { PaddingTop = UDim.new(0, 18), PaddingBottom = UDim.new(0, 4), Parent = g })
	-- (A pixel to spare, so rounding never pushes the last card of a row onto the next.)
	Ui.new("UIGridLayout", { CellSize = UDim2.new(1 / cols, -10 * (cols - 1) / cols - 1, 0, h), CellPadding = UDim2.fromOffset(10, 18), SortOrder = Enum.SortOrder.LayoutOrder, Parent = g })
	return g
end

-- A section heading: a drawn icon on a round coloured badge, then the words.
local function heading(parent: Instance, order: number, text: string, color: string, icon: string?)
	local row = Ui.new("Frame", { Name = "Heading", Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	local x = 0
	if icon then
		local disc = Ui.new("Frame", { Position = UDim2.fromOffset(0, 2), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Color3.fromHex(color), Parent = row }, { Ui.round(), Ui.stroke(2.5) })
		if string.byte(icon) > 127 then
			-- An emoji (the Gem Shop's luck clover), as text on the badge.
			Ui.text({ Text = icon, TextSize = 22, Size = UDim2.fromScale(1, 1), Parent = disc })
		else
			Icons.draw(icon, disc, 22, Ui.WHITE, Color3.fromHex(color), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		end
		x = 46
	end
	Ui.text({ Text = text, TextSize = 26, TextColor3 = Color3.fromHex(color), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x, 1, 0), Parent = row })
end

-- An amount as its picture and number side by side ("bucks" for gems, "coin", "parts"), the
-- baked icons rather than emoji. align: "center" (default) or "left".
local function amount(parent: Instance, kind: string, text: string, size: number, props: { [string]: any }, align: string?): Frame
	local tw = Ui.textWidth(text, size)
	local row = Ui.new("Frame", { Name = "Amount", BackgroundTransparency = 1, Size = props.Size or UDim2.new(1, 0, 0, size + 8), Position = props.Position or UDim2.new(), ZIndex = props.ZIndex or 1, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = if align == "left" then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.floor(size * 0.2)), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local icon = Icons.picture(kind, row, math.floor(size * 1.15)) :: GuiObject
	icon.LayoutOrder = 1
	icon.ZIndex = row.ZIndex
	-- (The label is exactly as wide as its letters: spare room in it sat on the right and pushed
	-- the icon and number off the middle.)
	Ui.text({ Text = text, TextSize = size, TextColor3 = props.TextColor3, Size = UDim2.fromOffset(math.ceil(tw) + 1, size + 8), LayoutOrder = 2, ZIndex = row.ZIndex, Stroke = props.Stroke, StrokeColor = LINE, Shadow = props.Shadow, Parent = row })
	return row
end

-- A stage's backdrop detail: soft light rays from behind the art, and a gloss along the top.
local function rays(stageF: GuiObject, cy: number)
	local holder = Ui.new("Frame", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, cy), Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = stageF })
	for i = 0, 11 do
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(420, 22), Rotation = i * 15, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.86, BorderSizePixel = 0, ZIndex = 1, Parent = holder })
	end
	Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(110, 110), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.8, ZIndex = 1, Parent = holder }, { Ui.round() })
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0.42, 0), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 1, Parent = stageF })
	alive(stageF, holder)
end

-- The gem packs' art: a pile of gems, one more for each bigger pack (front gems bigger).
local PILES: { { { number } } } = {
	{ { 0, 0, 1 } },
	{ { -24, 4, 0.85 }, { 24, 4, 0.85 } },
	{ { -30, 10, 0.75 }, { 30, 10, 0.75 }, { 0, -4, 0.95 } },
	{ { -36, -10, 0.7 }, { 36, -10, 0.7 }, { -18, 12, 0.85 }, { 18, 12, 0.85 } },
	{ { -42, 0, 0.65 }, { 42, 0, 0.65 }, { -22, -14, 0.75 }, { 22, -14, 0.75 }, { 0, 12, 0.95 } },
	{ { -46, 10, 0.65 }, { 46, 10, 0.65 }, { -26, -12, 0.7 }, { 26, -12, 0.7 }, { 0, -22, 0.75 }, { -16, 16, 0.85 }, { 16, 16, 0.85 } },
}
local function pile(stageF: GuiObject, n: number, cy: number)
	local spots = PILES[math.clamp(n, 1, #PILES)]
	for k, at in spots do
		local size = math.floor(70 * at[3])
		local g = Icons.picture("bucks", stageF, size) :: GuiObject
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.new(0.5, at[1], 0, cy + at[2])
		g.ZIndex = 2 + k
	end
end

local function buyButton(parent: Instance, props: { [string]: any }, p: any, info: any, buy: (any) -> ())
	local owned = info and info.owned
	local robux = info and info.robux
	local label = if owned then "✓ Owned" elseif robux then Ui.commas(robux) else priceText(robux)
	local kind = if owned or not robux then "grey" else "green"
	props.Parent = parent
	local _, face = Ui.buy(props, label, kind, function()
		if not owned then
			buy(p)
		end
	end, 22)
	-- A price is the Robux mark and the number, side by side in the middle (no "R$").
	if robux and not owned then
		local tw = Ui.textWidth(label, 22)
		local text = face:FindFirstChild("Label") :: GuiObject?
		if text then
			text.Position = UDim2.fromOffset(15, 0)
		end
		local mark = Icons.robux(face, 26, Ui.WHITE, UDim2.new(0.5, -tw / 2 - 4, 0.5, 0), Vector2.new(0.5, 0.5))
		mark.ZIndex = 3
		Ui.textStroke(2, LINE).Parent = mark
		Ui.shine(face, 4.2, true, nextPhase())
	end
end

local gemCard: (Instance, number, number, any, any, any, (any) -> ()) -> ()

-- The Gems tab: what you have, then the packs as big cards (art, gems, bonus sticker, the coins
-- and parts that come with it, and the Robux price).
local function gemsTab(list: Instance, s: any, shop: any, buy: (any) -> ())
	local head = Ui.new("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = Ui.WHITE, LayoutOrder = 1, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3),
		Ui.gradient("#4fc3f7", "#1565c0"),
	})
	-- (The gem beside it says what the number is.)
	amount(head, "bucks", Ui.commas(s.bucks), 30, { Size = UDim2.fromScale(1, 1), Stroke = 2, Shadow = 3 })

	local g = grid(list, 2, 3, 272)
	for i, p in packs.BUCKS_PACKS do
		gemCard(g, i, i, p, s, shop, buy)
	end
end

-- One gem pack's card. pileSize: how many gems its art piles up (its place in the list).
function gemCard(g: Instance, i: number, pileSize: number, p: any, s: any, shop: any, buy: (any) -> ())
	do
		local grant = packs.packGrant(p, s.level)
		local featured = p.tag ~= nil
		local _, face = Ui.shadowed({ LayoutOrder = i, Parent = g }, { radius = 18, stroke = 3, drop = 5, dark = 0.3, color = Ui.WHITE, strokeColor = if featured then Color3.fromHex("#ffb300") else LINE })
		-- The art on a blue stage across the top half.
		-- A pack with no coins or parts to show under its art (the smallest) has a taller stage
		-- instead of an empty gap between the art and the button, its art centred in it.
		local hasExtras = grant.coins > 0 or grant.parts > 0
		local grow = if hasExtras then 0 else 34
		local stageF = Ui.new("Frame", { Name = "Stage", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 132 + grow), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = face }, {
			Ui.corner(14),
			Ui.gradient(if featured then "#ffd54f" else "#81d4fa", if featured then "#ff8f00" else "#1e5fbf"),
		})
		rays(stageF, 46 + grow / 2)
		pile(stageF, pileSize, 46 + grow / 2)
		amount(stageF, "bucks", Ui.commas(grant.bucks), 30, { Position = UDim2.fromOffset(0, 88 + grow / 2), Size = UDim2.new(1, 0, 0, 38), ZIndex = 9, Stroke = 2.5, Shadow = 3 })
		if p.tag then
			ribbon(face, p.tag)
		end
		-- The bonus as a round green sticker on the stage's corner.
		if p.bonus > 0 then
			local pct = `+{math.floor(p.bonus / p.bucks * 100 + 0.5)}%`
			local sticker = Ui.new("Frame", { Name = "Bonus", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -36, 0, 34), Size = UDim2.fromOffset(62, 62), Rotation = 12, BackgroundColor3 = Ui.WHITE, ZIndex = 7, Parent = face }, {
				Ui.round(),
				Ui.stroke(2.5),
				Ui.gradient("#8ef05c", "#2fae35"),
			})
			-- (Sized to sit inside the round sticker with room to spare: "+100%" at 18 touched its rim.)
			Ui.text({ Text = pct, TextSize = Ui.fitSize(pct, 18, 46, 16), Size = UDim2.fromScale(1, 1), ZIndex = 7, Stroke = 1.5, StrokeColor = LINE, Shadow = 1.5, Parent = sticker })
		end
		-- What comes with it, for the player's level: coins and parts, bold, side by side.
		local extras = Ui.new("Frame", { Position = UDim2.fromOffset(4, 146), Size = UDim2.new(1, -8, 0, 30), BackgroundTransparency = 1, Parent = face }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for j, it in { { "coin", if grant.coins > 0 then `+{Ui.compact(grant.coins)}` else "" }, { "parts", if grant.parts > 0 then `+{Ui.commas(grant.parts)}` else "" } } do
			if it[2] ~= "" then
				local w = Ui.textWidth(it[2], 18) + 50
				local chip = Ui.new("Frame", { Size = UDim2.fromOffset(w, 30), BackgroundColor3 = Color3.fromHex("#fff3e0"), LayoutOrder = j, Parent = extras }, { Ui.corner(10), Ui.stroke(2, Color3.fromHex("#ffb74d")) })
				amount(chip, it[1], it[2], 18, { Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromHex("#6d4c41") })
			end
		end
		buyButton(face, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -20, 0, 54) }, p, shop and shop.packs[p.id], buy)
	end
end

-- A boost's card: its colours, big "2X" (or "2X + 2X") with the coin / star beside it, how long,
-- and the Robux price. Forever passes get a gold FOREVER tag and a purple edge.
local function boostCard(g: Instance, i: number, it: any, info: any, buy: (any) -> (), price: ((Instance, { [string]: any }) -> ())?)
	local forever = it.kind == "pass"
	local edge = if forever then Color3.fromHex("#7a3cff") elseif it.tag then Color3.fromHex("#ffb300") else LINE
	local _, face = Ui.shadowed({ LayoutOrder = i, Parent = g }, { radius = 18, stroke = 3, drop = 5, dark = 0.3, color = Ui.WHITE, strokeColor = edge })
	local stageF = Ui.new("Frame", { Name = "Stage", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 132), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = face }, {
		Ui.corner(14),
		Ui.gradient(it.colors[1], it.colors[2]),
	})
	rays(stageF, 60)
	local both = (it.coins or 0) > 0 and (it.xp or 0) > 0
	local big = if both then "2X + 2X" else "2X"
	Ui.text({ Text = big, TextSize = if both then 44 else 64, Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(0, 4), ZIndex = 4, Stroke = 3, StrokeColor = LINE, Shadow = 4, Parent = stageF })
	-- What it doubles, as one centred word under the 2X ("COINS", "XP", "COINS + XP"): no picture
	-- beside it, which pushed the word off the card's middle (Kegan, 2026-12-11).
	local words = {}
	if (it.coins or 0) > 0 or it.forever == "coins" then
		table.insert(words, "COINS")
	end
	if (it.xp or 0) > 0 or it.forever == "xp" then
		table.insert(words, "XP")
	end
	Ui.text({ Text = table.concat(words, " + "), TextSize = if #words > 1 then 24 else 28, Position = UDim2.fromOffset(0, 84), Size = UDim2.new(1, 0, 0, 34), ZIndex = 4, Stroke = 2.5, StrokeColor = LINE, Shadow = 3, Parent = stageF })
	if forever then
		ribbon(face, "FOREVER", { "#ffe066", "#f0a400" })
	elseif it.tag then
		ribbon(face, it.tag, { "#ff6b9a", "#e0245e" })
	end
	-- How long: "30 MIN", "2 HOURS", or ALWAYS ON.
	local secs = math.max(it.coins or 0, it.xp or 0)
	local long = if forever then "ALWAYS ON" elseif secs >= 3600 then `{secs // 3600} HOUR{if secs >= 7200 then "S" else ""}` else `{secs // 60} MIN`
	Ui.text({ Text = long, TextSize = 24, TextColor3 = if forever then Color3.fromHex("#7a3cff") else Color3.fromHex("#2263d6"), Position = UDim2.fromOffset(6, 146), Size = UDim2.new(1, -12, 0, 30), Parent = face })
	local at = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -20, 0, 54) }
	if price then
		price(face, at)
	else
		buyButton(face, at, it, info, buy)
	end
end

-- The Boosts tab: the timed boosts, then the forever passes.
local function boostsTab(list: Instance, shop: any, buy: (any) -> (), alive: () -> boolean)
	local timed, forever = {}, {}
	for _, it in BoostShop.ITEMS do
		if not BoostShop.isLuck(it) then
			table.insert(if it.kind == "pass" then forever else timed, it)
		end
	end
	heading(list, 2, "TIMED BOOSTS", "#2263d6", "bolt")
	local g = grid(list, 3, 4, 260)
	for i, it in timed do
		boostCard(g, i, it, shop and shop.boosts and shop.boosts[it.id], buy)
	end
	heading(list, 4, "FOREVER", "#7a3cff", "trophy")
	-- (As many columns as cards, so the row is full: no grey gaps.)
	local g2 = grid(list, 5, math.max(#forever, 1), 260)
	for i, it in forever do
		boostCard(g2, i, it, shop and shop.boosts and shop.boosts[it.id], buy)
	end
end

-- A luck pack's card: the potions in it as their bottles with a count each, how strong the best
-- one is ("10X LUCK"), and the Robux price.
local RollOdds = require(ReplicatedStorage.Shared.RollOdds) :: any
local function luckCard(g: Instance, i: number, it: any, info: any, buy: (any) -> (), price: ((Instance, { [string]: any }) -> ())?)
	local _, face = Ui.shadowed({ LayoutOrder = i, Parent = g }, { radius = 18, stroke = 3, drop = 5, dark = 0.3, color = Ui.WHITE, strokeColor = if it.tag then Color3.fromHex("#ffb300") else LINE })
	local stageF = Ui.new("Frame", { Name = "Stage", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 132), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = face }, {
		Ui.corner(14),
		Ui.gradient(it.colors[1], it.colors[2]),
	})
	rays(stageF, 56)
	-- The bottles, strongest last, each with its count ("x3").
	local list = {}
	local best = nil
	for _, p in RollOdds.POTIONS do
		local n = it.potions[p.id]
		if n and n > 0 then
			table.insert(list, { p = p, n = n })
			if not best or p.luck > best.luck then
				best = p
			end
		end
	end
	-- (Four kinds, the BEST VALUE pack, fill the stage's width: 42-wide cells with 4 px between
	-- fit its 188, so the pictures stay big and the x10 counts never touch.)
	local size = if #list > 3 then 36 elseif #list > 1 then 40 else 46
	local cellW = if #list > 3 then 42 else size + 6
	local countSize = if #list > 3 then 15 else 20
	local row = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if it.tag then 24 else 14), Size = UDim2.new(1, 0, 0, size + 26), BackgroundTransparency = 1, ZIndex = 4, Parent = stageF }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	row:SetAttribute("Bob", true)
	-- On a phone's narrow card the stage is narrower than the row: the row shrinks to fit it with
	-- 6 to spare at each side, so the end counts never touch the stage's edge.
	local rowW = #list * cellW + math.max(0, #list - 1) * 4
	local shrink = Ui.new("UIScale", { Parent = row })
	local function fitRow()
		local w = stageF.AbsoluteSize.X / Ui.scaleOf(stageF)
		if w > 1 then
			shrink.Scale = math.min(1, (w - 12) / rowW)
		end
	end
	stageF:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRow)
	task.defer(fitRow)
	for k, e in list do
		local cell = Ui.new("Frame", { Size = UDim2.fromOffset(cellW, size + 26), BackgroundTransparency = 1, LayoutOrder = k, ZIndex = 4, Parent = row })
		-- The potion's own drawn picture (tools/icons), a touch bigger than the emoji it replaced
		-- since the drawing keeps a margin for its outline and sparkles.
		local pic = Icons.picture(`potion_{e.p.id}`, cell, size + 4) :: GuiObject
		pic.AnchorPoint = Vector2.new(0.5, 0)
		pic.Position = UDim2.new(0.5, 0, 0, -2)
		pic.ZIndex = 4
		Ui.text({ Text = `x{e.n}`, TextSize = countSize, Position = UDim2.fromOffset(0, size), Size = UDim2.new(1, 0, 0, 24), ZIndex = 5, Stroke = 2, StrokeColor = LINE, Parent = cell })
	end
	if best then
		local word = `{best.luck}X LUCK`
		Ui.text({ Text = word, TextSize = 28, Position = UDim2.fromOffset(0, 94), Size = UDim2.new(1, 0, 0, 32), ZIndex = 4, Stroke = 2.5, StrokeColor = LINE, Shadow = 3, Parent = stageF })
	end
	if it.tag then
		ribbon(face, it.tag, { "#ff6b9a", "#e0245e" })
	end
	-- How long the best one lasts ("5 MIN", "1 ROLL").
	-- (A pack of several kinds says PACK: each bottle lasts its own time.)
	local long = if #list > 1 then "PACK" elseif best and best.rolls then "1 ROLL" elseif best and best.seconds then `{best.seconds // 60} MIN` else ""
	Ui.text({ Text = long, TextSize = 24, TextColor3 = Color3.fromHex("#2263d6"), Position = UDim2.fromOffset(6, 146), Size = UDim2.new(1, -12, 0, 30), Parent = face })
	local at = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -20, 0, 54) }
	if price then
		price(face, at)
	else
		buyButton(face, at, it, info, buy)
	end
end

-- The Luck tab: the potion ladder, 10 to 2,000 Robux, four to a row.
local function luckTab(list: Instance, shop: any, buy: (any) -> ())
	local items = {}
	for _, it in BoostShop.ITEMS do
		if BoostShop.isLuck(it) then
			table.insert(items, it)
		end
	end
	local g = grid(list, 2, 4, 260)
	for i, it in items do
		luckCard(g, i, it, shop and shop.boosts and shop.boosts[it.id], buy)
	end
end

-- A Gem Shop price: a blue button with the gem and the number. Paid in gems at once (no
-- Roblox prompt): the server takes the gems and gives the pack (server: bank "gemBuy").
local function gemButton(parent: Instance, props: { [string]: any }, it: any, buyGems: (any) -> ())
	local label = Ui.commas(it.gems)
	props.Parent = parent
	local _, face = Ui.buy(props, label, "garage", function()
		buyGems(it)
	end, 24)
	local tw = Ui.textWidth(label, 24)
	local text = face:FindFirstChild("Label") :: GuiObject?
	if text then
		text.Position = UDim2.fromOffset(16, 0)
	end
	local gem = Icons.picture("bucks", face, 30) :: GuiObject
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.new(0.5, -tw / 2 - 6, 0.5, 0)
	gem.ZIndex = 3
	Ui.shine(face, 4.2, true, nextPhase())
end

-- The coin piles for the Coins packs: one, two, then three bags' worth of coins.
local COIN_PILES: { { { number } } } = {
	{ { 0, 0, 1 } },
	{ { -26, 6, 0.85 }, { 26, 6, 0.85 }, { 0, -10, 0.9 } },
	{ { -40, 10, 0.75 }, { 40, 10, 0.75 }, { -20, -12, 0.8 }, { 20, -12, 0.8 }, { 0, 12, 0.95 } },
}

-- A Coins pack's card: a pile of coins, the coins it gives at the player's level, its name, and
-- the gem price.
local function coinCard(g: Instance, i: number, it: any, s: any, buyGems: (any) -> ())
	local _, face = Ui.shadowed({ LayoutOrder = i, Parent = g }, { radius = 18, stroke = 3, drop = 5, dark = 0.3, color = Ui.WHITE, strokeColor = if it.tag then Color3.fromHex("#ffb300") else LINE })
	local stageF = Ui.new("Frame", { Name = "Stage", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 132), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = face }, {
		Ui.corner(14),
		Ui.gradient(it.colors[1], it.colors[2]),
	})
	rays(stageF, 46)
	local spots = COIN_PILES[math.clamp(i, 1, #COIN_PILES)]
	for k, at in spots do
		local size = math.floor(64 * at[3])
		local c = Icons.picture("coin", stageF, size) :: GuiObject
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.new(0.5, at[1], 0, 46 + at[2])
		c.ZIndex = 2 + k
	end
	amount(stageF, "coin", Ui.commas(GemShop.coinsFor(it, s.level)), 30, { Position = UDim2.fromOffset(0, 88), Size = UDim2.new(1, 0, 0, 38), ZIndex = 9, Stroke = 2.5, Shadow = 3 })
	if it.tag then
		ribbon(face, it.tag, { "#ff6b9a", "#e0245e" })
	end
	Ui.text({ Text = it.label, TextSize = 24, TextColor3 = Color3.fromHex("#d88a00"), Position = UDim2.fromOffset(6, 146), Size = UDim2.new(1, -12, 0, 30), Parent = face })
	gemButton(face, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -20, 0, 54) }, it, buyGems)
end

-- The Gem Shop tab (Kegan, 2026-12-13): the gems you have, then Coins, Boosts and Luck, each a
-- row of cards paid in gems.
local function gemShopTab(list: Instance, s: any, buyGems: (any) -> (), alive: () -> boolean)
	local head = Ui.new("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = Ui.WHITE, LayoutOrder = 1, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3),
		Ui.gradient("#4fc3f7", "#1565c0"),
	})
	amount(head, "bucks", Ui.commas(s.bucks or 0), 30, { Size = UDim2.fromScale(1, 1), Stroke = 2, Shadow = 3 })
	local order = 3
	for _, sec in GemShop.SECTIONS do
		local items = {}
		for _, it in GemShop.ITEMS do
			if it.section == sec.id then
				table.insert(items, it)
			end
		end
		heading(list, order, sec.title, sec.color, sec.icon)
		-- (As many columns as cards, so each row is full: no grey gaps.)
		local g = grid(list, order + 1, math.max(#items, 1), 260)
		order += 2
		for i, it in items do
			local function price(face: Instance, at: { [string]: any })
				gemButton(face, at, it, buyGems)
			end
			if sec.id == "coins" then
				coinCard(g, i, it, s, buyGems)
			elseif sec.id == "boosts" then
				boostCard(g, i, it, nil, buyGems, price)
			else
				luckCard(g, i, it, nil, buyGems, price)
			end
		end
	end
end

-- A car on its coloured stage, with the PI and gems badges along the top.
local function stage(parent: Instance, car: any, props: { [string]: any }, big: boolean?): Frame
	local t = THEME[car.id] or THEME.vanta
	props.BackgroundColor3 = Ui.WHITE
	props.ClipsDescendants = true
	props.Parent = parent
	local st = Ui.new("Frame", props, { Ui.corner(12), Ui.gradient(t[1], t[2]) })
	local lift = if big then 34 else 0
	-- Light rays in the car's glow colour behind it, and a gloss along the top.
	rays(st, if big then 110 else 64)
	for _, f in (st:FindFirstChild("Rays") :: Instance):GetChildren() do
		(f :: Frame).BackgroundColor3 = Color3.fromHex(t[3])
	end
	-- (No dark bar under the car: Kegan, 2026-12-14, "remove the grey bar under the cards".)
	local pic = Thumb.new("Cars", car.id, UDim2.new(1, 0, if big then 1 else 0.86, -lift), Color3.fromHex(car.colors[1]))
	pic.AnchorPoint = Vector2.new(0.5, 1)
	pic.Position = UDim2.new(0.5, 0, 1, -lift)
	pic.BackgroundTransparency = 1
	pic.ZIndex = 3
	pic.Parent = st
	return st
end

-- A dark badge on a stage: an icon ("bolt" for PI, drawn; "bucks" for gems, baked) and a number.
local function badge(parent: Instance, text: string, props: { [string]: any }, icon: string?)
	local tw = Ui.textWidth(text, 16)
	props.Size = UDim2.fromOffset(tw + 16 + (if icon then 22 else 0), 26)
	props.BackgroundColor3 = Ui.BLACK
	props.BackgroundTransparency = 0.4
	props.ZIndex = 4
	props.Parent = parent
	local b = Ui.new("Frame", props, { Ui.corner(9) })
	if icon == "bolt" then
		Icons.draw("bolt", b, 18, Color3.fromHex("#ffd54f"), nil, UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 4
	elseif icon then
		local g = Icons.picture(icon, b, 20) :: GuiObject
		g.AnchorPoint = Vector2.new(0, 0.5)
		g.Position = UDim2.new(0, 5, 0.5, 0)
		g.ZIndex = 4
	end
	Ui.text({ Text = text, TextSize = 16, Position = UDim2.fromOffset(if icon then 22 else 0, 0), Size = UDim2.new(1, if icon then -22 else 0, 1, 0), ZIndex = 4, Parent = b })
end

-- The tier as a coloured pill (SUPER red, HYPER teal, PACK ONLY purple).
local TIER_COLORS: { [string]: { string } } = {
	Hyper = { "#4dd0e1", "#00838f" },
	Super = { "#ff6b6b", "#c62828" },
	New = { "#b48cff", "#5e35b1" },
}
local function tierPill(parent: Instance, tier: string, props: { [string]: any })
	local text = string.upper(if tier == "New" then "Pack only" else tier)
	local c = TIER_COLORS[tier] or TIER_COLORS.New
	props.Size = UDim2.fromOffset(Ui.textWidth(text, 15) + 22, 24)
	props.BackgroundColor3 = Ui.WHITE
	props.Parent = parent
	local f = Ui.new("Frame", props, { Ui.corner(12), Ui.stroke(2), Ui.gradient(c[1], c[2]) })
	Ui.text({ Text = text, TextSize = 15, Size = UDim2.fromScale(1, 1), Stroke = 1.5, StrokeColor = LINE, ZIndex = props.ZIndex, Parent = f })
	return f
end

local carCard: (Instance, number, any, any, (any) -> ()) -> ()

-- The Car Packs tab: the showcase, then the super and hyper cards, then the street ones.
local function carsTab(list: Instance, shop: any, buy: (any) -> (), alive: () -> boolean)
	local top, street = {}, {}
	for _, p in packs.CAR_PACKS do
		table.insert(if p.tier == "super" then top else street, p)
	end

	-- The showcase: the super and hyper cars take turns, or the one the player taps.
	local hero = Ui.new("Frame", { Name = "Showcase", Size = UDim2.new(1, 0, 0, 250), BackgroundColor3 = Color3.fromHex("#14213d"), LayoutOrder = 1, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3),
	})
	local at, held = #top, false
	local step: (number) -> ()
	local function show()
		for _, c in hero:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local p = top[at]
		local car = data.carDef(p.car)
		local pi = data.performance(car, ZERO)
		stage(hero, car, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12) }, true)
		local tier = tierOf(pi)
		tierPill(hero, tier, { Position = UDim2.fromOffset(16, 16), ZIndex = 4 })
		Ui.text({ Text = car.name, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 42), Size = UDim2.new(0.6, 0, 0, 32), ZIndex = 4, Stroke = 2.5, Shadow = 3, Parent = hero })
		badge(hero, `{pi} PI`, { Position = UDim2.fromOffset(16, 80) }, "bolt")
		badge(hero, `+{Ui.commas(p.bucks)}`, { Position = UDim2.fromOffset(Ui.textWidth(`{pi} PI`, 16) + 62, 80) }, "bucks")
		if p.tag then
			-- (Inside the showcase: the list would clip it above the top edge.)
			local r = ribbon(hero, p.tag)
			r.AnchorPoint = Vector2.new(1, 0)
			r.Position = UDim2.new(1, -16, 0, 16)
		end
		-- (Low in the corner, clear of the right-hand arrow above it.)
		buyButton(hero, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -14), Size = UDim2.fromOffset(180, 54), ZIndex = 5 }, p, shop and shop.packs[p.id], buy)
		local dots = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(#top * 26, 16), BackgroundTransparency = 1, ZIndex = 5, Parent = hero }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for i = 1, #top do
			local d = Ui.new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(16, 16), BackgroundColor3 = if i == at then Ui.WHITE else Color3.fromHex("#90a4ae"), LayoutOrder = i, ZIndex = 5, Parent = dots }, { Ui.round(), Ui.stroke(2) })
			d.Activated:Connect(function()
				held = true
				at = i
				show()
			end)
		end
		-- Big arrows on both sides to page through the packs (Kegan, 2026-12-14: the dots alone
		-- were too small to tap). Swiping the showcase works too (below). They sit midway between
		-- the PI and gems pills above and the price button below, touching neither.
		for _, side in { -1, 1 } do
			local _, face = Ui.button({ Name = if side < 0 then "Prev" else "Next", AnchorPoint = Vector2.new(if side < 0 then 0 else 1, 0.5), Position = if side < 0 then UDim2.new(0, 14, 0.5, 18) else UDim2.new(1, -14, 0.5, 18), Size = UDim2.fromOffset(52, 52), ZIndex = 6, Parent = hero }, "white", function()
				step(side)
			end, { radius = 26, stroke = 3, drop = 3, dark = 0.3 })
			local icon = Icons.draw("back", face, 26, LINE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
			icon.Rotation = if side < 0 then 0 else 180
			icon.ZIndex = 7
			for _, c in icon:GetDescendants() do
				if c:IsA("GuiObject") then
					c.ZIndex = 7
				end
			end
		end
	end
	function step(by: number)
		held = true
		at = (at - 1 + by) % #top + 1
		show()
	end
	-- A swipe across the showcase pages too (finger or mouse drag).
	local from: Vector3? = nil
	hero.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			from = input.Position
		end
	end)
	hero.InputEnded:Connect(function(input: InputObject)
		local start = from
		if start and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			from = nil
			local dx = input.Position.X - start.X
			if math.abs(dx) > 40 and math.abs(dx) > math.abs(input.Position.Y - start.Y) then
				step(if dx < 0 then 1 else -1)
			end
		end
	end)
	show()
	task.spawn(function()
		while true do
			task.wait(4.5)
			if not alive() or not hero.Parent then
				return
			end
			if not held then
				at = at % #top + 1
				show()
			end
		end
	end)

	local function cards(packList: { any }, order: number, cols: number)
		local g = grid(list, order, cols, 262)
		for i, p in packList do
			carCard(g, i, p, shop, buy)
		end
	end
	heading(list, 2, "SUPER & HYPER", "#c62828", "trophy")
	cards(top, 3, 4)
	heading(list, 4, "STREET", "#2263d6", "flag")
	cards(street, 5, 3)
end

-- One car pack's card: the car on its stage, PI and gems, name, tier and price.
function carCard(g: Instance, i: number, p: any, shop: any, buy: (any) -> ())
	do
		do
			local car = data.carDef(p.car)
			local pi = data.performance(car, ZERO)
			local tier = tierOf(pi)
			local info = shop and shop.packs[p.id]
			local owned = info and info.owned
			local _, face = Ui.shadowed({ LayoutOrder = i, Parent = g }, { radius = 18, stroke = 3, drop = 5, dark = 0.3, color = Color3.fromHex(if owned then "#eceff1" else "#ffffff"), strokeColor = Color3.fromHex(if p.tag then "#ffb300" else "#14213d") })
			local st = stage(face, car, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 128) })
			badge(st, `{pi}`, { Position = UDim2.fromOffset(6, 6) }, "bolt")
			-- (Under the PI badge: side by side they ran into each other on a phone's narrow cards.)
			-- (8 apart, so the two never touch at any HUD scale: Kegan, 2026-12-14.)
			badge(st, `+{Ui.compact(p.bucks)}`, { Position = UDim2.fromOffset(6, 40) }, "bucks")
			if p.tag then
				ribbon(face, p.tag)
			end
			-- A long name shrinks to fit the card rather than losing its end, staying in the title face.
			-- (Measured, not TextScaled: the biggest size from 21 down to 10 whose width fits the card,
			-- found with a 100-unit probe so it holds at any HUD scale; at 10 it still clips, never spills.
			-- Unmeasured (the previews) it assumes a phone's narrowest card.)
			local nameText = Ui.text({ Text = car.name, TextSize = 21, TextColor3 = LINE, ClipsDescendants = true, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(6, 136), Size = UDim2.new(1, -12, 0, 26), Parent = face })
			nameText:SetAttribute("TitleFace", true) -- (every car's name in the same face, however long)
			local probe = Ui.new("Frame", { Name = "Probe", Size = UDim2.fromOffset(100, 1), BackgroundTransparency = 1, Parent = face })
			local function fitName()
				local unit = probe.AbsoluteSize.X / 100
				local room = if unit > 0 and nameText.AbsoluteSize.X > 0 then nameText.AbsoluteSize.X / unit else 96
				-- (Measured in the title face it's drawn in: under 16 Ui.textWidth measures the
				-- narrower body face, and "Liberty Firebolt Highboy" lost its last word.)
				Ui.setTextSize(nameText, Ui.fitSize(car.name, 21, room - 2, 10, Ui.TITLE_ENUM))
			end
			nameText:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitName)
			fitName()
			tierPill(face, tier, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 163) })
			buyButton(face, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -20, 0, 52) }, p, info, buy)
		end
	end
end

-- The Featured tab: the best of each tab on one page, every row full (no grey gaps): four boosts
-- (best value, both forever passes, the 2 hour coins), three gem packs (the two tagged and the
-- biggest other), and the four super cars (the tagged one first).
Bank.FEATURED_BOOSTS = { "boost-mega-120", "pass-coins-forever", "pass-xp-forever", "boost-coins-120" }
local function featuredTab(list: Instance, s: any, shop: any, buy: (any) -> (), alive: () -> boolean)
	-- (Headings without icons here, so every row's title starts at the same left edge.)
	heading(list, 2, "BOOSTS", "#2263d6")
	local g = grid(list, 3, #Bank.FEATURED_BOOSTS, 260)
	for i, id in Bank.FEATURED_BOOSTS do
		local it = BoostShop.item(id)
		if it then
			boostCard(g, i, it, shop and shop.boosts and shop.boosts[it.id], buy)
		end
	end
	-- Four of the luck ladder: the cheapest, two from the middle, and the biggest.
	heading(list, 4, "LUCK", "#2fae35")
	local gl = grid(list, 5, 4, 260)
	for i, id in { "luck-10", "luck-100", "luck-500", "luck-2000" } do
		local it = BoostShop.item(id)
		if it then
			luckCard(gl, i, it, shop and shop.boosts and shop.boosts[it.id], buy)
		end
	end
	heading(list, 6, "GEMS", "#1565c0")
	local g2 = grid(list, 7, 3, 272)
	local picks: { number } = {}
	for i, p in packs.BUCKS_PACKS do
		if p.tag then
			table.insert(picks, i)
		end
	end
	for i = #packs.BUCKS_PACKS, 1, -1 do
		if #picks >= 3 then
			break
		end
		if not table.find(picks, i) then
			table.insert(picks, i)
		end
	end
	table.sort(picks)
	for n, i in picks do
		gemCard(g2, n, i, packs.BUCKS_PACKS[i], s, shop, buy)
	end
	local cars = {}
	for _, p in packs.CAR_PACKS do
		if p.tag then
			table.insert(cars, p)
		end
	end
	for _, p in packs.CAR_PACKS do
		if #cars >= 4 then
			break
		end
		if p.tier == "super" and not table.find(cars, p) then
			table.insert(cars, p)
		end
	end
	if #cars > 0 then
		heading(list, 8, "CARS", "#c62828")
		local g3 = grid(list, 9, #cars, 262)
		for i, p in cars do
			carCard(g3, i, p, shop, buy)
		end
	end
end

-- Opens the Store on a tab: "featured" (the default), "boosts", "bank" for gems, "carpacks".
function Bank.open(ctx: any, tab: string?): Instance
	-- One Store, as a Roblox game's: Featured, Boosts, Gems and Cars, side by side.
	local overlay, _, body = Ui.panel(ctx.gui, "Store", { wide = true, onClose = ctx.close, bodyTop = 0 })
	local current = if tab == "carpacks" or tab == "bank" or tab == "boosts" or tab == "luck" or tab == "gemshop" then tab else "featured"
	local shop: any = nil
	-- (The scroll bar gets its own lane, and the cards the same room on both sides: the bar used to
	-- sit over the right-hand cards and cut their edge off: 10 on the left, 4 + the 6 bar on the right.
	-- Kegan, 2026-12-11.)
	local list = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 1, -58), VerticalScrollBarInset = Enum.ScrollBarInset.Always, Parent = body })
	Ui.new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local busy = false
	local function buy(p: any)
		if busy then
			return
		end
		busy = true
		local ok, why = Remote.bank("buy", p.id)
		busy = false
		if not ok then
			ctx.toast(WHY[why] or "Couldn't open the purchase. You weren't charged.")
		end
	end

	-- A Gem Shop pack: paid in gems on the server at once.
	local function buyGems(it: any)
		if busy then
			return
		end
		local have = store.useGame.getState().bucks or 0
		if have < it.gems then
			ctx.toast(`Need {Ui.commas(it.gems - have)} more gems`)
			return
		end
		busy = true
		local ok, why = Remote.bank("gemBuy", it.id)
		busy = false
		if not ok then
			ctx.toast(WHY[why] or "Couldn't buy that. Your gems are safe.")
		end
	end

	local drawn = 0
	local lastKey = (function()
		local st = BoostShop.decode(Players.LocalPlayer:GetAttribute("Boosts"))
		return `{st.coins > 0}{st.xp > 0}{st.coinsForever}{st.xpForever}`
	end)()
	local function draw()
		drawn += 1
		local me = drawn
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local s = store.useGame.getState()
		local function alive(): boolean
			return me == drawn and overlay.Parent ~= nil
		end
		if current == "carpacks" then
			carsTab(list, shop, buy, alive)
		elseif current == "boosts" then
			boostsTab(list, shop, buy, alive)
		elseif current == "luck" then
			luckTab(list, shop, buy)
		elseif current == "featured" then
			featuredTab(list, s, shop, buy, alive)
		elseif current == "gemshop" then
			gemShopTab(list, s, buyGems, alive)
		else
			gemsTab(list, s, shop, buy)
		end
	end

	Ui.tabs(body, { { id = "featured", label = "Featured" }, { id = "gemshop", label = "Gem Shop" }, { id = "boosts", label = "Boosts" }, { id = "luck", label = "Luck" }, { id = "bank", label = "Gems" }, { id = "carpacks", label = "Cars" } }, current, function(id)
		current = id
		draw()
	end, { textSize = 20 })
	draw()

	-- Prices and what's owned, from the server; again whenever the town changes (a pack just landed).
	local function refresh()
		task.spawn(function()
			local ok, result = Remote.bank("shop")
			if ok and overlay.Parent then
				shop = result
				draw()
			end
		end)
	end
	refresh()
	local conn
	conn = Remote.changed:Connect(function(snap)
		if not overlay.Parent then
			conn:Disconnect()
			return
		end
		if snap.toasts and #snap.toasts > 0 then
			refresh()
		end
	end)
	-- A boost bought or run out: redraw the clocks (Boosts tab and Featured only).
	local boostConn
	boostConn = Players.LocalPlayer:GetAttributeChangedSignal("Boosts"):Connect(function()
		if not overlay.Parent then
			boostConn:Disconnect()
			return
		end
		local st = BoostShop.decode(Players.LocalPlayer:GetAttribute("Boosts"))
		-- (The clock ticks on its own; only a change in what's running needs a redraw.)
		local key = `{st.coins > 0}{st.xp > 0}{st.coinsForever}{st.xpForever}`
		if key ~= lastKey then
			lastKey = key
			if current == "boosts" or current == "featured" or current == "gemshop" then
				draw()
			end
		end
	end)
	return overlay
end

return Bank
