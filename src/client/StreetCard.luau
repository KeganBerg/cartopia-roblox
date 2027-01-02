--!strict
-- The Themed Street a shop stands on (shared/ThemedStreets), on its upgrade sheet: the street's name
-- and what it pays now, its different shops as pictures in the five places that count, and the pay
-- waiting at three and at five. A tap opens the Shop while there's a place to fill.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Thumb = require(script.Parent.Thumb)
local Themed = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ThemedStreets")) :: any

local StreetCard = {}

local SLOT, GAP, LABEL = 52, 8, 56
local GOLD = Color3.fromHex("#ffd84a")

-- The card for this shop, or nil when its kind makes no street. Returns it and its height.
function StreetCard.new(parent: Instance, order: number, s: any, b: any, openShop: () -> ()): (GuiObject?, number)
	local theme = Themed.theme(b.def)
	if not theme then
		return nil, 0
	end
	local st = Themed.streetOf(s, b.uid)
	local defs: { string } = if st then st.defs else { b.def }
	local pay = if st then st.pay else 0
	local top = Themed.STEPS[#Themed.STEPS]
	local full = #defs >= top.kinds
	local words = if not st then "Move it next to a road" elseif full then nil else `Add different {theme.kind} to this street`
	local H = 50 + SLOT + (if words then 38 else 14)
	local card = Ui.new("TextButton", { Name = "Street", Text = "", AutoButtonColor = false, LayoutOrder = order, Size = UDim2.new(1, 0, 0, H), BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.LINE),
		Ui.gradient(theme.board, theme.post),
	})
	Ui.text({ Name = "Title", Text = theme.name, TextSize = 25, Stroke = 2, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -150, 0, 30), Parent = card })
	if pay > 0 then
		Ui.text({ Name = "Pay", Text = `🪙 {Themed.payText(pay)}`, TextSize = 25, TextColor3 = GOLD, Stroke = 2, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 10), Size = UDim2.fromOffset(130, 30), Parent = card })
	end
	local row = Ui.new("Frame", {
		Name = "Row", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 48), BackgroundTransparency = 1, Parent = card,
		Size = UDim2.fromOffset(top.kinds * SLOT + #Themed.STEPS * LABEL + (top.kinds + #Themed.STEPS - 1) * GAP, SLOT),
	})
	local x = 0
	for i = 1, top.kinds do
		local def = defs[i]
		local slot = Ui.new("Frame", { Name = "Slot", Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(SLOT, SLOT), BackgroundColor3 = if def then Ui.WHITE else Ui.BLACK, BackgroundTransparency = if def then 0 else 0.72, Parent = row }, {
			Ui.corner(11),
			Ui.stroke(2, if def then Ui.LINE else Ui.WHITE, if def then 0 else 0.55),
		})
		if def then
			Thumb.new("Buildings", def, UDim2.new(1, -6, 1, -6)).Parent = slot
			local pic = slot:FindFirstChildOfClass("ViewportFrame")
			if pic then
				pic.Position = UDim2.fromOffset(3, 3)
			end
		else
			Ui.text({ Text = "+", TextSize = 30, TextTransparency = 0.15, Size = UDim2.fromScale(1, 1), Parent = slot })
		end
		x += SLOT + GAP
		for _, step in Themed.STEPS do
			if step.kinds == i then
				local got = #defs >= i
				Ui.text({ Name = "Step", Text = Themed.payText(step.pay), TextSize = 21, TextColor3 = if got then GOLD else Ui.WHITE, TextTransparency = if got then 0 else 0.25, Stroke = if got then 2 else nil, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(LABEL, SLOT), Parent = row })
				x += LABEL + GAP
			end
		end
	end
	if words then
		Ui.text({ Name = "How", Text = words, Body = true, Weight = "heavy", TextSize = 18, Position = UDim2.new(0, 12, 0, 48 + SLOT + 7), Size = UDim2.new(1, -24, 0, 24), Parent = card })
	end
	if st and not full then
		card.Activated:Connect(openShop)
	end
	return card, H
end

return StreetCard
