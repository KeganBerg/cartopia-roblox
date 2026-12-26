--!strict
-- A hunt's tracker (shared/Hunt), which its counter opens (client/Hunt). Pictures and big text, few
-- words (Kegan: island menus): the count and a bar, the exact prize for finding them all as tiles
-- (the coins, the gems, the title, the paint's own swatch), then each area with a hint for every
-- one, the found ones ticked.

local Players = game:GetService("Players")

local Ui = require(script.Parent.Ui)
local RewardPic = require(script.Parent.RewardPic) :: any

local HuntPanel = {}

local GREEN = Color3.fromHex("#2e7d32")
local GOLD = Color3.fromHex("#ffb300")

local me = Players.LocalPlayer

-- One prize tile: its picture over its words.
local function tile(C: any, parent: Instance, order: number, kind: string, icon: string, words: string)
	local t = Ui.new("Frame", { Name = "Prize" .. order, LayoutOrder = order, BackgroundColor3 = Color3.fromHex(C.tile), Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(2.5, Color3.fromHex(C.tileEdge)),
	})
	RewardPic.draw(kind, icon, t, 58, UDim2.new(0.5, 0, 0, 42), 3)
	Ui.text({ Text = words, TextSize = 16, TextColor3 = Ui.INK, Position = UDim2.new(0, 4, 1, -30), Size = UDim2.new(1, -8, 0, 24), Parent = t })
end

function HuntPanel.open(H: any, ctx: any): Instance
	local overlay, _sheet, body = Ui.panel(ctx.gui, H.TITLE_WORDS, { width = 600, height = 680, onClose = ctx.close })
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	local have = H.decode(me:GetAttribute(H.ATTR))
	local n, total = H.count(have), H.TOTAL
	local all = n >= total

	-- ── The count, and the prize for all of them ──────────────────────────────────────────────────
	local top = Ui.new("Frame", { Name = "Progress", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 216), BackgroundColor3 = if all then Color3.fromHex("#fff8e1") else Ui.WHITE, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, if all then GOLD else Ui.EDGE),
	})
	Ui.emojiIcon({ Text = H.ICON, TextSize = 50, Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(72, 70), Parent = top })
	Ui.text({ Name = "Count", Text = if all then `{n} / {total} ✔` else `{n} / {total}`, TextSize = 36, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, 8), Size = UDim2.new(1, -104, 0, 40), Parent = top })
	local barBox = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(90, 52), Size = UDim2.new(1, -104, 0, 22), BackgroundColor3 = Color3.fromHex("#c9d6e6"), Parent = top }, {
		Ui.round(),
		Ui.stroke(3, Ui.LINE),
	})
	barBox.ClipsDescendants = true
	Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(n / total, if n > 0 then 0.04 else 0, 1), 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = barBox }, {
		Ui.round(),
		Ui.gradient(H.COLORS.bar0, H.COLORS.bar1),
	})
	local row = Ui.new("Frame", { Name = "Prizes", Position = UDim2.fromOffset(12, 88), Size = UDim2.new(1, -24, 0, 116), BackgroundTransparency = 1, Parent = top }, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.new(0.25, -8, 1, 0),
			CellPadding = UDim2.fromOffset(10, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	})
	local P = H.PRIZE
	tile(H.COLORS, row, 1, "coin", "💰", Ui.commas(P.coins))
	tile(H.COLORS, row, 2, "bucks", "💎", Ui.commas(P.gems))
	tile(H.COLORS, row, 3, "title", "👑", P.title)
	tile(H.COLORS, row, 4, "skin:" .. P.skin, "🎨", P.skinName)

	-- ── Every one, by area ─────────────────────────────────────────────────────────────────
	for i, area in H.AREAS do
		local got, of = H.inArea(area, have)
		local card = Ui.new("Frame", { Name = area, LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
			Ui.corner(16),
			Ui.stroke(3, if got == of then GOLD else Ui.EDGE),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12) }),
			Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local headRow = Ui.new("Frame", { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Parent = card })
		Ui.text({ Text = `{H.ICONS[area] or H.ICON} {area}`, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -90, 1, 0), Parent = headRow })
		local chip = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(76, 32), BackgroundColor3 = if got == of then GOLD else Color3.fromHex(H.COLORS.chip), Parent = headRow }, { Ui.round() })
		Ui.text({ Text = `{got}/{of}`, TextSize = 20, TextColor3 = if got == of then Ui.INK else Color3.fromHex(H.COLORS.chipText), Size = UDim2.fromScale(1, 1), Parent = chip })
		local j = 0
		for _, s in H.LIST do
			if s.area == area then
				j += 1
				local yes = have[s.id] == true
				Ui.text({
					Name = s.id,
					Text = (if yes then "✅  " else H.ICON .. "  ") .. s.hint,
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

return HuntPanel
