--!strict
-- The Golden Keys tracker (Roblox only; shared/GoldenKeys): how many of the hidden keys this player
-- has found, a hint for every key grouped by area, and the gold "Key Master" title for finding them
-- all. The 🔑 button in the HUD's top-right row opens it, showing the count found.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local GoldenKeys = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GoldenKeys")) :: any

local Keys = {}
Keys.id = "keys"
Keys.hudOrder = 6

local GREEN = Color3.fromHex("#2e7d32")
local GOLD = Color3.fromHex("#ffb300")
local AREA_ICONS = { Hub = "⛲", ["Stunt Park"] = "🛹", ["Mountain Pass"] = "🏔", Lake = "🌊", Forest = "🌲", Hills = "⛰" }

local me = Players.LocalPlayer

local function found(): { [string]: boolean }
	return GoldenKeys.decode(me:GetAttribute("GoldenKeys"))
end

function Keys.open(ctx: any): Instance
	local overlay, _sheet, body = Ui.panel(ctx.gui, "Golden Keys", { width = 520, height = 600, onClose = ctx.close })
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	local have = found()
	local n, total = GoldenKeys.count(have), GoldenKeys.TOTAL
	local master = n >= total

	-- ── The count and the prize ──────────────────────────────────────────────────────────────
	local top = Ui.new("Frame", { Name = "Progress", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = if master then Color3.fromHex("#fff8e1") else Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, if master then GOLD else Ui.EDGE),
	})
	Ui.text({ Text = `🔑 {n} / {total} found`, TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 28), Parent = top })
	local barBox = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(14, 42), Size = UDim2.new(1, -28, 0, 24), BackgroundColor3 = Color3.fromHex("#dfe8f5"), Parent = top }, {
		Ui.corner(12),
		Ui.stroke(2, Ui.LINE),
	})
	barBox.ClipsDescendants = true
	Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(n / total, if n > 0 then 0.04 else 0, 1), 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = barBox }, {
		Ui.corner(12),
		Ui.gradient("#ffe27a", "#f0a400"),
	})
	Ui.text({
		Text = if master
			then `👑 You're a {GoldenKeys.TITLE}! Your gold title shows over your head.`
			else `Find all {total} to earn the gold "🔑 {GoldenKeys.TITLE}" title over your head. Drive out past the last ring road: most hide in the hills.`,
		Body = true,
		TextSize = 14,
		TextColor3 = if master then GREEN else Ui.MUTED,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(14, 72),
		Size = UDim2.new(1, -28, 0, 42),
		Parent = top,
	})

	-- ── Every key, by area ───────────────────────────────────────────────────────────────────
	for i, area in GoldenKeys.AREAS do
		local inArea, got = {}, 0
		for _, k in GoldenKeys.LIST do
			if k.area == area then
				table.insert(inArea, k)
				if have[k.id] then
					got += 1
				end
			end
		end
		local card = Ui.new("Frame", { Name = area, LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
			Ui.corner(14),
			Ui.stroke(2, if got == #inArea then GOLD else Ui.EDGE),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) }),
			Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		Ui.text({ Text = `{AREA_ICONS[area] or "🔑"} {area}  ·  {got}/{#inArea}`, LayoutOrder = 0, TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 26), Parent = card })
		for j, k in inArea do
			local yes = have[k.id] == true
			Ui.text({
				Name = k.id,
				Text = (if yes then "✅  " else "🔑  ") .. k.hint,
				LayoutOrder = j,
				Body = true,
				TextSize = 15,
				TextColor3 = if yes then GREEN else Ui.INK,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, 0, 0, 22),
				Parent = card,
			})
		end
	end
	return overlay
end

-- The 🔑 button in the top-right row, with the count found on a little gold tag.
function Keys.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot = Ui.new("Frame", { Name = "Keys", Size = UDim2.fromOffset(40, 43), BackgroundTransparency = 1, LayoutOrder = Keys.hudOrder, Parent = row })
	local _, face = Ui.button({ Name = "KeysButton", Position = UDim2.fromOffset(2.5, 5.5), Size = UDim2.fromOffset(35, 35), Parent = slot }, "white", function()
		ctx.open("keys")
	end, { radius = 12, stroke = 2.5, drop = 3, split = 0.5, flat = true })
	Ui.text({ Text = "🔑", TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = face })
	local tag = Ui.new("Frame", { Name = "Count", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(34, 16), BackgroundColor3 = GOLD, Visible = false, ZIndex = 3, Parent = face }, { Ui.corner(8), Ui.stroke(2, Ui.WHITE) })
	local tagText = Ui.text({ Text = "", TextSize = 11, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = tag })
	local function refresh()
		local n = GoldenKeys.count(found())
		tag.Visible = n > 0
		Ui.setText(tagText, `{n}/{GoldenKeys.TOTAL}`)
	end
	me:GetAttributeChangedSignal("GoldenKeys"):Connect(refresh)
	refresh()
	return function(s: any)
		-- Once the tutorial is done, as the Codes button.
		slot.Visible = (s.tutorial or 99) >= require(ReplicatedStorage.Shared.Tutorial).DONE
	end
end

return Keys
