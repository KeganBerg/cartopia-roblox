--!strict
-- Bold building blocks for the Cars garage (Cars, ModShop, PaintShop, CustomShop, TrimShop,
-- HatShop, SkinShop): the game's own drawn icons (Icons.picture, tools/icons/build.mjs) beside big
-- numbers, instead of emoji, which some phones don't have (they showed as gaps or boxes).
-- An amount is an icon and a number ("🪙 720"), never a word; a locked part is a navy button with
-- a gold lock and its level.

local TextService = game:GetService("TextService")

local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)

local Kit = {}

Kit.GREEN = Color3.fromHex("#2e7d32")
Kit.INK = Color3.fromHex("#263238")
Kit.CARD_EDGE = Color3.fromHex("#dfe5ea")

-- A drawn icon, size pixels square. props: Position, AnchorPoint, ZIndex, LayoutOrder, Name.
function Kit.icon(kind: string, parent: Instance, size: number, props: { [string]: any }?): GuiObject
	local g = Icons.picture(kind, parent, size)
	g.ZIndex = 3
	for k, v in props or {} do
		(g :: any)[k] = v
	end
	return g
end

export type Item = { kind: string?, text: string? }

-- The biggest bold body size (max down to 10) at which `text` fits `width` pixels: tile names
-- ("Backwards Cap") shrink a little instead of being cut off.
function Kit.fitSize(text: string, max: number, width: number): number
	local size = max
	while size > 10 and TextService:GetTextSize(text, size, Ui.HEAVY_ENUM, Vector2.new(10000, 1000)).X > width do
		size -= 1
	end
	return size
end

-- One line of icons and words, centred in a frame filling its parent (or as props say): the
-- inside of a button, a chip or a tile's foot. Every piece gets an exact size (no AutomaticSize
-- inside a list: real Roblox drew those at a different width than it laid them out).
-- opts: color, shadow (a dark copy under the words, for white text on colour), align ("left").
function Kit.line(parent: Instance, items: { Item }, size: number, opts: { [string]: any }?, props: { [string]: any }?): Frame
	local o: { [string]: any } = opts or {}
	local row = Ui.new("Frame", { Name = "Line", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = parent }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = if o.align == "left" then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, math.max(3, math.floor(size * 0.25))),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for k, v in props or {} do
		(row :: any)[k] = v
	end
	if o.shadow then
		-- The letters' face sits shadow pixels above the label: drop the line by that to centre it.
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, o.shadow), Parent = row })
	end
	local z = row.ZIndex
	for i, it in items do
		if it.kind then
			Kit.icon(it.kind, row, math.floor(size * 1.25 + 0.5), { LayoutOrder = i * 2 - 1, ZIndex = z })
		end
		if it.text and it.text ~= "" then
			local w = Ui.textWidth(it.text, size) + 4
			Ui.text({
				Name = "Text",
				Text = it.text,
				TextSize = size,
				TextColor3 = o.color or Ui.WHITE,
				Shadow = o.shadow,
				ShadowColor = o.shadowColor,
				Stroke = o.stroke,
				StrokeColor = o.strokeColor,
				LayoutOrder = i * 2,
				Size = UDim2.fromOffset(w, math.floor(size * 1.3)),
				ZIndex = z,
				Parent = row,
			})
		end
	end
	return row
end

local EDGES = { green = "#1d6b22", garage = "#123d8a", ten = "#4a148c", navy = "#0f1f3d", red = "#8a1020", gold = "#9a6400", white = "#b9cde8", grey = "#b0bec5" }
local DARK = { green = "#0f2a12", garage = "#0b2350", ten = "#2e0b52", navy = "#0a1630", red = "#5a0a14", gold = "#6b4300" }

-- A chunky button with an icon line inside. colors: green (buy), ten (gems), navy (locked),
-- garage (blue), white, gold, red.
function Kit.button(props: { [string]: any }, colors: string, items: { Item }, onClick: (() -> ())?, size: number?, outline: number?): (Frame, TextButton)
	local light = colors == "white" or colors == "grey" or colors == "gold"
	local shadow, face = Ui.button(props, colors, onClick, {
		radius = 12,
		stroke = 2,
		drop = 3,
		dark = 0.2,
		strokeColor = Color3.fromHex(EDGES[colors] or EDGES.green),
	})
	face.ZIndex = 3
	Kit.line(face, items, size or 18, {
		color = if light then Kit.INK else Ui.WHITE,
		shadow = if light then nil else 2,
		shadowColor = Color3.fromHex(DARK[colors] or DARK.green),
		stroke = if light then nil else outline,
		strokeColor = Color3.fromHex(DARK[colors] or DARK.green),
	}, { ZIndex = 4 })
	return shadow, face
end

-- What a cost reads as: { coins, parts, bucks } as icon + number pieces (empty: free).
function Kit.costItems(cost: { [string]: any }): { Item }
	local items: { Item } = {}
	if (cost.coins or 0) > 0 then
		table.insert(items, { kind = "coin", text = Ui.commas(cost.coins) })
	end
	if (cost.parts or 0) > 0 then
		table.insert(items, { kind = "parts", text = Ui.commas(cost.parts) })
	end
	if (cost.bucks or 0) > 0 then
		table.insert(items, { kind = "bucks", text = Ui.commas(cost.bucks) })
	end
	return items
end

-- How wide a line of items is at `size` (Kit.line's pieces and gaps).
function Kit.lineWidth(items: { Item }, size: number): number
	local w, pieces = 0, 0
	for _, it in items do
		if it.kind then
			w += math.floor(size * 1.25 + 0.5)
			pieces += 1
		end
		if it.text and it.text ~= "" then
			w += Ui.textWidth(it.text, size) + 4
			pieces += 1
		end
	end
	return w + math.max(0, pieces - 1) * math.max(3, math.floor(size * 0.25))
end

-- A buy button showing its price: green for coins, purple for gems, "FREE" when it costs nothing.
-- The price is as big as the button takes (up to 24, the bold display face with an outline;
-- never under 16), so "🪙 97,700 ⚙️ 20" reads at a glance on a phone (Kegan, 2026-12-14: prices
-- were hard to read). A size passed in is the most it grows to.
function Kit.price(props: { [string]: any }, cost: { [string]: any }, onClick: () -> (), size: number?): (Frame, TextButton)
	local items = Kit.costItems(cost)
	if #items == 0 then
		items = { { text = "FREE" } }
	end
	local gems = (cost.bucks or 0) > 0 and (cost.coins or 0) == 0
	local box = props.Size
	local w = if typeof(box) == "UDim2" and box.X.Scale == 0 then box.X.Offset else 140
	local h = if typeof(box) == "UDim2" and box.Y.Scale == 0 and box.Y.Offset > 0 then box.Y.Offset else 44
	local fit = math.max(size or 24, 16)
	-- (Room for the button's rounded ends, and its words' outline and drop above and below.)
	while fit > 16 and (Kit.lineWidth(items, fit) > w - 18 or fit * 1.25 > h - 10) do
		fit -= 1
	end
	return Kit.button(props, if gems then "ten" else "green", items, onClick, fit, 1.5)
end

-- A part, colour or hat that unlocks at a level: navy, a gold lock and the level.
function Kit.locked(props: { [string]: any }, level: number, onClick: (() -> ())?, size: number?): (Frame, TextButton)
	return Kit.button(props, "navy", { { kind = "lock", text = `LV {level}` } }, onClick, size or 18)
end

-- A rounded chip: a stat ("+2 Grip"), a PI gain, a car's skill.
function Kit.chip(parent: Instance, items: { Item }, bg: string, fg: string, props: { [string]: any }?, size: number?): Frame
	local sz = size or 15
	local w = 20
	for _, it in items do
		if it.kind then
			w += math.floor(sz * 1.25 + 0.5) + 4
		end
		if it.text and it.text ~= "" then
			w += Ui.textWidth(it.text, sz) + 8
		end
	end
	local chip = Ui.new("Frame", { Name = "Chip", Size = UDim2.fromOffset(w, math.floor(sz * 1.8 + 0.5)), BackgroundColor3 = Color3.fromHex(bg), ZIndex = 3, Parent = parent }, { Ui.round() })
	for k, v in props or {} do
		(chip :: any)[k] = v
	end
	Kit.line(chip, items, sz, { color = Color3.fromHex(fg) }, { ZIndex = chip.ZIndex })
	return chip
end

-- A tile's foot (under a finish, pattern, trim or hat): its price, lock level or tick, centred.
-- foot: { kind?, text? } items; position/size as the old one-line label.
function Kit.foot(parent: Instance, items: { Item }, props: { [string]: any }, size: number?, color: Color3?): Frame
	local f = Ui.new("Frame", { Name = "Foot", BackgroundTransparency = 1, ZIndex = 3, Parent = parent })
	for k, v in props do
		(f :: any)[k] = v
	end
	Kit.line(f, items, size or 14, { color = color or Kit.INK }, { ZIndex = f.ZIndex })
	return f
end

-- A gold lock in a swatch's corner (locked colours).
function Kit.lockBadge(parent: GuiObject, size: number?)
	local s = size or 16
	Kit.icon("lock", parent, s, { Name = "Lock", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, math.floor(s * 0.4), 1, math.floor(s * 0.4)), ZIndex = parent.ZIndex + 1 })
end

-- A section's heading in a shop list: big bold words, an optional count chip beside them.
function Kit.header(parent: Instance, order: number, text: string, note: { Item }?): Frame
	local row = Ui.new("Frame", { Name = "H" .. order, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 32), BackgroundTransparency = 1, ZIndex = 3, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
	})
	Ui.text({ Text = text, TextSize = 20, TextColor3 = Ui.LINE, LayoutOrder = 1, Size = UDim2.fromOffset(Ui.textWidth(text, 20) + 4, 30), ZIndex = 3, Parent = row })
	if note then
		Kit.chip(row, note, "#e3ecf7", "#1b2a4a", { LayoutOrder = 2 }, 14)
	end
	return row
end

-- The bar on top while something is being tried on: what it is in bold, Undo, and a slot (`go`,
-- props for a button 136x46) for the buy button. Paint, Custom, Trim and Hats tabs.
function Kit.tryBar(body: Instance, what: string, onUndo: () -> ()): (Frame, { [string]: any })
	local bar = Ui.new("Frame", { Name = "TryBar", LayoutOrder = 1, Size = UDim2.new(1, -8, 0, 62), BackgroundColor3 = Color3.fromHex("#fff3d6"), ZIndex = 3, Parent = body }, {
		Ui.corner(14),
		Ui.stroke(2.5, Color3.fromHex("#ffb547")),
	})
	Ui.text({ Text = what, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -244, 1, 0), ZIndex = 3, Parent = bar })
	local _u, undo = Kit.button({ Name = "Undo", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -154, 0.5, 0), Size = UDim2.fromOffset(78, 40), Parent = bar }, "white", { { text = "UNDO" } }, onUndo, 15)
	undo.ZIndex = 3
	return bar, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(136, 46), Parent = bar }
end

-- A red DEAL flag on a price button's top-left corner.
function Kit.dealTag(button: GuiObject)
	local tag = Ui.new("Frame", { Name = "Deal", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(-6, 0), Size = UDim2.fromOffset(52, 22), BackgroundColor3 = Color3.fromHex("#e53935"), ZIndex = 6, Parent = button }, { Ui.corner(7), Ui.stroke(2, Ui.WHITE) })
	Ui.text({ Text = "DEAL", TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = tag })
end

return Kit
