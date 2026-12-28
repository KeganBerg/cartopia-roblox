--!strict
-- The tracker of a far place's hidden finds (shared/Finds), opened by its counter (client/Finds):
-- pictures and big text, few words (Kegan: island menus): the count and a bar, the exact prize for
-- all of them as tiles (the coins, the gems, the title, the paint's own swatch), then each area
-- with a hint for every one, the found ones ticked. Panels/Shells, Panels/Nuggets
-- and Panels/Globes are lists; Panels/Postcards is an album.

local Players = game:GetService("Players")

local Ui = require(script.Parent.Ui)
local RewardPic = require(script.Parent.RewardPic) :: any

local FindsPanel = {}

local GREEN = Color3.fromHex("#2e7d32")
local GOLD = Color3.fromHex("#ffb300")

local me = Players.LocalPlayer

export type Def = {
	set: any, -- shared/IslandShells, shared/DesertNuggets
	title: string,
	icon: string,
	picture: ((parent: Instance, size: number, at: UDim2, z: number) -> GuiObject)?, -- the top's, if not the icon
	tile: string, -- a prize tile's colour, and its edge's
	edge: string,
	chip: string, -- an area's count's pill, and its letters
	chipInk: string,
	bar: { string }, -- the bar's gradient
	-- Draws a found one in `parent`, `w` wide and two thirds as tall: then each area's are kept as an
	-- album, two to a row, instead of a list of hints (client/Panels/Postcards).
	album: ((parent: Instance, s: any, w: number) -> ())?,
}

-- One prize tile: its picture over its words.
local function tile(def: Def, parent: Instance, order: number, kind: string, icon: string, words: string)
	local t = Ui.new("Frame", { Name = "Prize" .. order, LayoutOrder = order, BackgroundColor3 = Color3.fromHex(def.tile), Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(2.5, Color3.fromHex(def.edge)),
	})
	RewardPic.draw(kind, icon, t, 58, UDim2.new(0.5, 0, 0, 42), 3)
	Ui.text({ Text = words, TextSize = 16, TextColor3 = Ui.INK, Position = UDim2.new(0, 4, 1, -30), Size = UDim2.new(1, -8, 0, 24), Parent = t })
end

-- An area's finds as an album: each found one's picture, or a blank to fill, its hint under it.
local function album(def: Def, card: Instance, area: string, have: { [string]: boolean })
	local W, H = 236, 157
	local grid = Ui.new("Frame", { Name = "Album", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = card }, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(W, H + 50),
			CellPadding = UDim2.fromOffset(16, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	})
	for i, s in def.set.LIST do
		if s.area == area then
			local yes = have[s.id] == true
			local cell = Ui.new("Frame", { Name = s.id, LayoutOrder = i, BackgroundTransparency = 1, Parent = grid })
			if yes then
				(def.album :: any)(cell, s, W)
			else
				local blank = Ui.new("Frame", { Name = "Blank", Size = UDim2.fromOffset(W, H), BackgroundColor3 = Color3.fromHex(def.tile), Parent = cell }, { Ui.corner(8), Ui.stroke(2.5, Color3.fromHex(def.edge)) })
				Ui.text({ Text = "?", TextSize = 64, TextColor3 = Color3.fromHex(def.edge), Size = UDim2.fromScale(1, 1), Parent = blank })
			end
			Ui.text({
				Name = "Hint",
				Text = s.hint,
				Body = true,
				Weight = "heavy",
				TextSize = 17,
				TextColor3 = if yes then GREEN else Ui.INK,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(0, H + 6),
				Size = UDim2.new(1, 0, 0, 42),
				Parent = cell,
			})
		end
	end
end

function FindsPanel.open(def: Def, ctx: any): Instance
	local set = def.set
	local overlay, _sheet, body = Ui.panel(ctx.gui, def.title, { width = 600, height = 680, onClose = ctx.close })
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	local have = set.decode(me:GetAttribute(set.ATTR))
	local n, total = set.count(have), set.TOTAL
	local all = n >= total

	-- ── The count, and the prize for all of them ──────────────────────────────────────────────────
	local top = Ui.new("Frame", { Name = "Progress", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 216), BackgroundColor3 = if all then Color3.fromHex("#fff8e1") else Ui.WHITE, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, if all then GOLD else Ui.EDGE),
	})
	if def.picture then
		def.picture(top, 76, UDim2.fromOffset(46, 42), 3)
	else
		Ui.emojiIcon({ Text = def.icon, TextSize = 50, Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(72, 70), Parent = top })
	end
	Ui.text({ Name = "Count", Text = if all then `{n} / {total} ✔` else `{n} / {total}`, TextSize = 36, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, 8), Size = UDim2.new(1, -104, 0, 40), Parent = top })
	local barBox = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(90, 52), Size = UDim2.new(1, -104, 0, 22), BackgroundColor3 = Color3.fromHex("#c9d6e6"), Parent = top }, {
		Ui.round(),
		Ui.stroke(3, Ui.LINE),
	})
	barBox.ClipsDescendants = true
	Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(n / total, if n > 0 then 0.04 else 0, 1), 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = barBox }, {
		Ui.round(),
		Ui.gradient(def.bar[1], def.bar[2]),
	}), 22)
	local row = Ui.new("Frame", { Name = "Prizes", Position = UDim2.fromOffset(12, 88), Size = UDim2.new(1, -24, 0, 116), BackgroundTransparency = 1, Parent = top }, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.new(if set.PRIZE.title then 0.25 else 1 / 3, -8, 1, 0),
			CellPadding = UDim2.fromOffset(10, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	})
	local P = set.PRIZE
	tile(def, row, 1, "coin", "💰", Ui.commas(P.coins))
	tile(def, row, 2, "bucks", "💎", Ui.commas(P.gems))
	if P.title then
		tile(def, row, 3, "title", "👑", P.title)
	end
	tile(def, row, 4, "skin:" .. P.skin, "🎨", P.skinName)

	-- ── Every one, by area ─────────────────────────────────────────────────────────────────
	for i, area in set.AREAS do
		local got, of = set.inArea(area, have)
		local card = Ui.new("Frame", { Name = area, LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
			Ui.corner(16),
			Ui.stroke(3, if got == of then GOLD else Ui.EDGE),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12) }),
			Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local headRow = Ui.new("Frame", { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Parent = card })
		Ui.text({ Text = `{set.ICONS[area] or def.icon} {area}`, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -90, 1, 0), Parent = headRow })
		local chip = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(76, 32), BackgroundColor3 = if got == of then GOLD else Color3.fromHex(def.chip), Parent = headRow }, { Ui.round() })
		Ui.text({ Text = `{got}/{of}`, TextSize = 20, TextColor3 = if got == of then Ui.INK else Color3.fromHex(def.chipInk), Size = UDim2.fromScale(1, 1), Parent = chip })
		if def.album then
			album(def, card, area, have)
			continue
		end
		local j = 0
		for _, s in set.LIST do
			if s.area == area then
				j += 1
				local yes = have[s.id] == true
				Ui.text({
					Name = s.id,
					Text = (if yes then "✅  " else def.icon .. "  ") .. s.hint,
					LayoutOrder = j,
					Body = true,
					Weight = "heavy",
					TextSize = 18,
					TextColor3 = if yes then GREEN else Ui.INK,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					Size = UDim2.new(1, 0, 0, 30),
					Parent = card,
				})
			end
		end
	end
	return overlay
end

return FindsPanel
