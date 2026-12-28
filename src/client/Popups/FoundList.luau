--!strict
-- How much is left to find (Kegan, 2026-12-28): a small button in the big map's top-right corner with
-- the pages found on that map, and the list it opens: every area you can get to, how many of its
-- Explorer's Book pages you have, and a bar. Tap an area to look at it on the map. The counts are
-- shared/FoundAreas'; the map (client/Popups/Warp) places both.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("FoundAreas")) :: any
local Book = require(Shared:WaitForChild("ExplorerBook")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local List = {}

local PURPLE = Color3.fromHex("#5e35b1")
local TEXT = 16
local W = 268 -- the list's width
local PAD = 8

function List.counts(): any
	return Areas.counts(Book.decode(game:GetService("Players").LocalPlayer:GetAttribute("Book")))
end

-- What one map's areas add up to.
function List.sum(counts: any, region: string): any
	return Areas.onMap(counts, region)
end

local function words(c: any): string
	return `{c.got} / {c.total}`
end

-- The button's width for this map's count.
function List.width(c: any): number
	return 8 + 24 + 6 + math.ceil(Ui.textWidth(words(c), TEXT)) + 14
end

-- The button. c: its map's count. h: as tall as the legend across from it.
function List.button(card: GuiObject, c: any, h: number, onTap: () -> ()): TextButton
	local full = c.got >= c.total
	local b = Ui.new("TextButton", { Name = "Found", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(List.width(c), h), BackgroundColor3 = if full then Ui.GILT else Ui.WHITE, ZIndex = 8, Parent = card }, {
		Ui.round(),
		Ui.stroke(3, PURPLE),
	})
	b:SetAttribute("Tip", "Found here")
	Ui.glyph(b, "📖", 19, 9, UDim2.new(0, 8 + 12, 0.5, 0))
	Ui.text({ Name = "Count", Text = words(c), TextSize = TEXT, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(8 + 24 + 6, 0), Size = UDim2.new(1, -(8 + 24 + 6), 1, 0), ZIndex = 9, Parent = b })
	b.Activated:Connect(function()
		Sfx.click()
		onTap()
	end)
	return b
end

-- The areas to list: those on maps this player can open.
function List.rows(lands: { [string]: boolean }): { any }
	local out = {}
	for _, a in Areas.LIST do
		if lands[a.region] then
			table.insert(out, a)
		end
	end
	return out
end

-- The list, under the button (top: where it starts; room: how tall it may be).
function List.open(card: GuiObject, rows: { any }, counts: any, top: number, room: number, onPick: (any) -> ()): GuiObject
	local rowH = math.clamp(math.floor((room - PAD * 2) / math.max(1, #rows)), 36, 48)
	local h = rowH * #rows + PAD * 2
	local box = Ui.new("TextButton", { Name = "FoundList", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, top), Size = UDim2.fromOffset(W, h), BackgroundColor3 = Ui.WHITE, ZIndex = 12, Parent = card }, {
		Ui.corner(16),
		Ui.stroke(3, PURPLE),
	})
	box:SetAttribute("NoMotion", true)
	for i, a in rows do
		local c = counts[a.id]
		local full = c.got >= c.total
		local row = Ui.new("TextButton", { Name = `Area{a.id}`, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, PAD + (i - 1) * rowH), Size = UDim2.fromOffset(W - PAD * 2, rowH), ZIndex = 13, Parent = box })
		local disc = Ui.new("Frame", { Name = "Disc", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex("#ede7f6"), ZIndex = 13, Parent = row }, { Ui.round() })
		Ui.glyph(disc, a.icon, 18, 14)
		local n = if full then "✔" else words(c)
		local nw = math.ceil(Ui.textWidth(words(c), TEXT)) + 6
		Ui.text({ Name = "Name", Text = a.name, TextSize = TEXT, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 40, 0.5, -15), Size = UDim2.new(1, -40 - nw - 4, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 13, Parent = row })
		Ui.text({ Name = "Count", Text = n, TextSize = TEXT, TextColor3 = if full then Color3.fromHex("#2e9e3a") else PURPLE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0.5, -15), Size = UDim2.fromOffset(nw, 18), ZIndex = 13, Parent = row })
		local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.new(0, 40, 0.5, 6), Size = UDim2.new(1, -44, 0, 7), BackgroundColor3 = Color3.fromHex("#e3dcf2"), ZIndex = 13, Parent = row }, { Ui.round() })
		if c.got > 0 then
			Ui.new("Frame", { Name = "Fill", Size = UDim2.new(math.clamp(c.got / c.total, 0.04, 1), 0, 1, 0), BackgroundColor3 = if full then Color3.fromHex("#43c04f") else Color3.fromHex("#7e57c2"), ZIndex = 14, Parent = bar }, { Ui.round() })
		end
		row.Activated:Connect(function()
			Sfx.click()
			onPick(a)
		end)
	end
	return box
end

return List
