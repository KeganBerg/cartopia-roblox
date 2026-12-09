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
	local overlay, _sheet, body = Ui.panel(ctx.gui, "Golden Keys", { width = 580, height = 680, onClose = ctx.close })
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 10), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	local have = found()
	local n, total = GoldenKeys.count(have), GoldenKeys.TOTAL
	local master = n >= total

	-- ── The count and the prize ──────────────────────────────────────────────────────────────
	local top = Ui.new("Frame", { Name = "Progress", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 142), BackgroundColor3 = if master then Color3.fromHex("#fff8e1") else Ui.WHITE, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, if master then GOLD else Ui.EDGE),
	})
	Ui.text({ Text = "🔑", TextSize = 52, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(72, 72), Parent = top })
	Ui.text({ Text = `{n} / {total}`, TextSize = 36, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, 10), Size = UDim2.new(1, -104, 0, 40), Parent = top })
	local barBox = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(90, 54), Size = UDim2.new(1, -104, 0, 24), BackgroundColor3 = Color3.fromHex("#c9d6e6"), Parent = top }, {
		Ui.round(),
		Ui.stroke(3, Ui.LINE),
	})
	barBox.ClipsDescendants = true
	Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(n / total, if n > 0 then 0.04 else 0, 1), 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = barBox }, {
		Ui.round(),
		Ui.gradient("#ffe27a", "#f0a400"),
	})
	-- The prize: the gold title, on a gold chip.
	local prize = Ui.new("Frame", { Name = "Prize", Position = UDim2.fromOffset(14, 92), Size = UDim2.new(1, -28, 0, 38), BackgroundColor3 = GOLD, Parent = top }, {
		Ui.round(),
		Ui.stroke(3, Color3.fromHex("#b47a00")),
	})
	Ui.text({ Text = if master then `👑 {GoldenKeys.TITLE} ✔` else `👑 {GoldenKeys.TITLE}`, TextSize = 22, Size = UDim2.fromScale(1, 1), Stroke = 2, StrokeColor = Color3.fromHex("#7a4f00"), Parent = prize })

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
			Ui.corner(16),
			Ui.stroke(3, if got == #inArea then GOLD else Ui.EDGE),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12) }),
			Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local headRow = Ui.new("Frame", { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Parent = card })
		Ui.text({ Text = `{AREA_ICONS[area] or "🔑"} {area}`, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -90, 1, 0), Parent = headRow })
		local chip = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(76, 32), BackgroundColor3 = if got == #inArea then GOLD else Color3.fromHex("#dbe8fa"), Parent = headRow }, { Ui.round() })
		Ui.text({ Text = `{got}/{#inArea}`, TextSize = 20, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = chip })
		for j, k in inArea do
			local yes = have[k.id] == true
			Ui.text({
				Name = k.id,
				Text = (if yes then "✅  " else "🔑  ") .. k.hint,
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
