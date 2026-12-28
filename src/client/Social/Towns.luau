--!strict
-- The Social menu's Top Towns tab (server/Ratings, Kegan's rework 2026-12-14): your town's Town
-- Points, its place this week and what they're made of; the weekly prizes, each shown as the exact
-- item; this week's best towns; how to earn points; and last week's Hall of Fame (the top three,
-- who also stand on the hub, client/HallOfFame). Towns are ranked by the points they GAIN in a
-- week, so a new town can win too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("data")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Thumb = require(script.Parent.Parent.Thumb)
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Card = require(script.Parent.Card)

local Towns = {}

local MEDALS = { "🥇", "🥈", "🥉" }
local GOLD = Color3.fromHex("#ffb300")
local CREAM = Color3.fromHex("#fff8e1")
local BROWN = Color3.fromHex("#6d4c00")
local ORANGE = Color3.fromHex("#ff8f00")
local GREEN = Color3.fromHex("#2e7d32")
local GEM = Color3.fromHex("#1e88e5")
-- The prize cards' backgrounds: gold, silver, bronze.
local PODIUM = { { "#ffe082", "#f29d00" }, { "#f4f7fb", "#97a7bd" }, { "#ffd8b0", "#b3672b" } }
local CRATE_NAME = { gold = "Gold Crate", diamond = "Diamond Crate" }

-- "6d 5h", or "5h".
function Towns.left(secs: number): string
	local h = math.max(1, math.ceil(secs / 3600))
	return if h > 24 then `{math.floor(h / 24)}d {h % 24}h` else `{h}h`
end

-- The stars a town got this week, "4.6", or "0" before any.
function Towns.stars(avg: number, n: number): string
	return if n > 0 then string.format("%.1f", avg) else "0"
end

-- The prize's words: the car's name, "2 Gold Crates", "Diamond Crate".
function Towns.prizeItem(p: any): string?
	if p.car then
		local def = data.carDef(p.car)
		return if def then def.name else nil
	end
	for id, n in p.crates or {} do
		local name = CRATE_NAME[id] or "Crate"
		return if n > 1 then `{n} {name}s` else name
	end
	return nil
end

local function heading(list: Instance, order: number, text: string, pill: string?)
	local h = Ui.new("Frame", { Name = "Heading", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = list })
	Ui.text({ Text = text, TextSize = 26, Stroke = 3, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 1, -4), Parent = h })
	if pill then
		local w = Ui.textWidth(pill, 16) + 28
		Ui.new("Frame", { Name = "Pill", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0), Size = UDim2.fromOffset(w, 30), BackgroundColor3 = Ui.LINE, Parent = h }, {
			Ui.round(),
			Ui.text({ Text = pill, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.WHITE, Size = UDim2.fromScale(1, 1) }),
		})
	end
end

local function note(list: Instance, order: number, text: string)
	Ui.text({ Name = "Note", Text = text, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextWrapped = true, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 48), Parent = list })
end

-- A gem amount: the game's gem picture then "+1,000" in blue.
local function gems(parent: Instance, amount: number, size: number, at: UDim2, anchor: Vector2, z: number): Frame
	local text = `+{Ui.commas(amount)}`
	local w = Ui.textWidth(text, size) + size + 8
	local f = Ui.new("Frame", { Name = "Gems", AnchorPoint = anchor, Position = at, Size = UDim2.fromOffset(w, size + 6), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	Ui.text({ Text = text, TextSize = size, TextColor3 = GEM, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -(size + 4), 1, 0), ZIndex = z, Parent = f })
	RewardPic.draw("bucks", "💎", f, size + 2, UDim2.new(1, -(size + 2) / 2, 0.5, 0), z)
	return f
end

-- Your town: name, Town Points, this week's place and gain, then what the points are made of.
local function mine(list: Instance, m: any)
	local card = Ui.new("Frame", { Name = "Mine", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 112), BackgroundColor3 = CREAM, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(4, GOLD),
	})
	local RANK_W = 132
	Ui.text({ Name = "Town", Text = `🏘️ {m.town}`, TextSize = 26, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -(RANK_W + 44), 0, 34), Parent = card })
	local total = Ui.commas(m.total or 0)
	local tw = Ui.textWidth(total, 44)
	Ui.text({ Name = "Total", Text = total, TextSize = 44, TextColor3 = ORANGE, Stroke = 3, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 52), Size = UDim2.fromOffset(tw + 8, 48), Parent = card })
	Ui.text({ Name = "Unit", Text = "town points", Body = true, Weight = "heavy", TextSize = 20, TextColor3 = BROWN, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16 + tw + 16, 62), Size = UDim2.new(1, -(16 + tw + 16 + RANK_W + 28), 0, 32), Parent = card })
	-- This week: the place (or the points so far before there is one) on a green block.
	local rank = Ui.new("Frame", { Name = "Rank", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(RANK_W, 88), BackgroundColor3 = Ui.WHITE, Parent = card }, {
		Ui.corner(14),
		Ui.stroke(3, Ui.LINE),
		Ui.gradient("#5fe36a", "#1f9a2c"),
	})
	local gain = `+{Ui.commas(m.points or 0)}`
	local place = if m.place then `#{m.place}` elseif (m.points or 0) > 0 then `{m.depth or 100}+` else nil
	if place then
		Ui.text({ Name = "Place", Text = place, TextSize = 36, Stroke = 3, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 40), Parent = rank })
		Ui.text({ Name = "Gain", Text = gain, Body = true, Weight = "heavy", TextSize = 18, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 20), Parent = rank })
		Ui.text({ Name = "Week", Text = "THIS WEEK", Body = true, Weight = "heavy", TextSize = 13, Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 16), Parent = rank })
	else
		Ui.text({ Name = "Gain", Text = gain, TextSize = 36, Stroke = 3, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 44), Parent = rank })
		Ui.text({ Name = "Week", Text = "THIS WEEK", Body = true, Weight = "heavy", TextSize = 14, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 20), Parent = rank })
	end

	-- What the points are made of.
	local p = m.parts or {}
	local tiles = {
		{ "🏙️", tostring(p.level or 1), "LEVEL" },
		{ "🏢", Ui.commas(p.buildings or 0), "BUILDINGS" },
		{ "🚗", Ui.commas(p.cars or 0), "CARS" },
		{ "🔑", `{p.keys or 0}/{m.keysTotal or 20}`, "KEYS" },
		{ "🗺️", tostring(p.quests or 0), "QUESTS" },
		{ "⭐", Towns.stars(m.stars or 0, m.votes or 0), "STARS" },
		{ "👋", Ui.commas(m.visitors or 0), "VISITORS" },
	}
	local row = Ui.new("Frame", { Name = "Parts", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 92), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, t in tiles do
		local tile = Ui.new("Frame", { Name = t[3], LayoutOrder = i, Size = UDim2.fromOffset(80, 92), BackgroundColor3 = Ui.WHITE, Parent = row }, { Ui.corner(14), Ui.stroke(3, Ui.EDGE) })
		Ui.text({ Text = t[1], TextSize = 24, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 26), Parent = tile })
		Ui.text({ Name = "Value", Text = t[2], TextSize = 24, TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(2, 33), Size = UDim2.new(1, -4, 0, 28), Parent = tile })
		Ui.text({ Name = "Label", Text = t[3], Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, TextScaled = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(2, 63), Size = UDim2.new(1, -4, 0, 20), Parent = tile })
	end
end

-- A car's picture (the real model, turning in a ViewportFrame) filling `holder`.
local function carPic(holder: GuiObject, model: string, z: number)
	local def = data.carDef(model)
	local ok, vp = pcall(function()
		return Thumb.car(model, UDim2.fromOffset(150, 100), { color = (def and def.colors or { "#eceff1" })[1] })
	end)
	if ok and vp then
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.Position = UDim2.fromScale(0.5, 0.55)
		vp.Size = UDim2.new(1, -12, 1, -6)
		vp.ZIndex = z
		vp.Parent = holder
	end
end

-- One centred line of a prize's crates and gems: [crate] x3  [gem] +5,000.
local function extras(parent: Instance, p: any, size: number, props: { [string]: any }): Frame
	local line = Ui.new("Frame", props, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	line.BackgroundTransparency = 1
	line.Parent = parent
	local order = 0
	for id, n in p.crates or {} do
		order += 1
		local box = Ui.new("Frame", { Name = "Crate", LayoutOrder = order, Size = UDim2.fromOffset(size + 8, size + 8), BackgroundTransparency = 1, Parent = line })
		RewardPic.draw(`crate:{id}`, "📦", box, size + 8, UDim2.fromScale(0.5, 0.5), 2)
		order += 1
		local x = `x{n}`
		Ui.text({ Name = "Count", LayoutOrder = order, Text = x, TextSize = size, TextColor3 = Ui.INK, Size = UDim2.fromOffset(Ui.textWidth(x, size) + 4, size + 6), Parent = line })
	end
	order += 1
	local g = gems(line, p.bucks, size, UDim2.new(), Vector2.zero, 1)
	g.LayoutOrder = order
	return line
end

-- The prizes: 1st, 2nd and 3rd as cards with the exact items, then one row for 4th to 10th and
-- one for taking part (join: { points, prize }).
local function prizes(list: Instance, order: number, list3: { any }, join: any?): number
	local cards = Ui.new("Frame", { Name = "Prizes", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 214), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i = 1, 3 do
		local p = list3[i]
		if not p then
			continue
		end
		local c = Ui.new("Frame", { Name = `Place{i}`, LayoutOrder = i, Size = UDim2.fromOffset(if i == 1 then 125 else 100, 214), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = cards }, {
			Ui.corner(16),
			Ui.stroke(3, Ui.LINE),
			Ui.new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Grow, GrowRatio = if i == 1 then 1.25 else 1 }),
		})
		local top = Ui.new("Frame", { Name = "Item", Size = UDim2.new(1, 0, 0, 108), BackgroundColor3 = Ui.WHITE, Parent = c }, {
			Ui.gradient(PODIUM[i][1], PODIUM[i][2]),
		})
		Ui.roundTop(top, 16, PODIUM[i][1], PODIUM[i][2])
		Ui.text({ Name = "Medal", Text = MEDALS[i], TextSize = 30, Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(36, 36), ZIndex = 3, Parent = top })
		if p.car then
			carPic(top, p.car, 2)
		else
			for id in p.crates or {} do
				RewardPic.draw(`crate:{id}`, "📦", top, 86, UDim2.fromScale(0.5, 0.55), 2)
			end
		end
		local name = Towns.prizeItem(p) or ""
		Ui.text({ Name = "Name", Text = name, TextSize = 17, TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(6, 112), Size = UDim2.new(1, -12, 0, 22), Parent = c })
		extras(c, if p.car then p else { bucks = p.bucks }, 20, { Name = "Extras", Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 34) })
		if p.title then
			Ui.text({ Name = "Title", Text = "👑 Town of the Week", TextSize = 16, TextColor3 = Color3.fromHex("#ff6f00"), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(6, 180), Size = UDim2.new(1, -12, 0, 22), Parent = c })
		end
	end
	-- A slim row: what it's for on the left, then the prize's items.
	local function slim(name: string, label: string, p: any)
		order += 1
		local bar = Ui.new("Frame", { Name = name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(14), Ui.stroke(3, Ui.EDGE) })
		local inner = Ui.new("Frame", { Name = "Line", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = bar }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		Ui.text({ Name = "For", LayoutOrder = 1, Text = label, TextSize = 20, TextColor3 = Ui.INK, Size = UDim2.fromOffset(Ui.textWidth(label, 20) + 6, 40), Parent = inner })
		if p.car then
			local box = Ui.new("Frame", { Name = "Car", LayoutOrder = 2, Size = UDim2.fromOffset(84, 54), BackgroundTransparency = 1, Parent = inner })
			carPic(box, p.car, 2)
			local item = Towns.prizeItem(p) or ""
			Ui.text({ Name = "Item", LayoutOrder = 3, Text = item, TextSize = 20, TextColor3 = Ui.INK, Size = UDim2.fromOffset(Ui.textWidth(item, 20) + 6, 40), Parent = inner })
		end
		extras(inner, p, 20, { Name = "Extras", LayoutOrder = 4, Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X })
	end
	local rest = list3[4]
	if rest then
		slim("Rest", `#4 to #{#list3}`, rest)
	end
	if join and join.prize then
		slim("Join", `{Ui.commas(join.points or 0)}+ points`, join.prize)
	end
	return order
end

-- One town on a board: place, the owner's face, town and owner, their car on show, the points.
local function townRow(list: Instance, order: number, r: any, kit: any, plus: boolean)
	local buttons = {}
	-- In this server: drive over. Away: their town from above (server/AwayTowns).
	local canVisit = r.here or (not r.mine and (r.id or 0) > 0)
	if canVisit then
		table.insert(buttons, { text = "🏠 Visit", kind = "garage", width = 96, onClick = function()
			kit.visit(r.id)
		end })
	end
	local place = MEDALS[r.place] or `#{r.place}`
	local rowFrame = kit.row(list, order, {
		name = r.town,
		userId = r.id,
		on = r.here == true or r.mine == true,
		line = `{place}  {if r.mine then "You" else r.name}`,
		buttons = buttons,
		onTap = function()
			kit.card(r.id, r.name, r.town)
		end,
	})
	if not rowFrame then
		return
	end
	if r.mine then
		rowFrame.BackgroundColor3 = CREAM
		local st = rowFrame:FindFirstChildWhichIsA("UIStroke")
		if st then
			st.Color = GOLD
		end
	end
	local right = 16 + (if canVisit then 124 else 0)
	local pts = `{if plus then "+" else ""}{Ui.commas(r.points or 0)}`
	local pw = math.max(Ui.textWidth(pts, 24) + 8, 110)
	Ui.text({ Name = "Points", Text = pts, TextSize = 24, TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0.5, 0), Size = UDim2.fromOffset(pw, 32), Parent = rowFrame })
	right += pw + 10
	-- Their car on show.
	if r.car then
		local pic = Card.thumb(r.car, 52, rowFrame)
		pic.AnchorPoint = Vector2.new(1, 0.5)
		pic.Position = UDim2.new(1, -right, 0.5, 0)
		right += 52 + 10
	end
	-- The name and line give them room.
	for _, t in rowFrame:GetChildren() do
		if t:IsA("TextLabel") and t.Position.X.Offset == 80 then
			t.Size = UDim2.new(1, -80 - right, t.Size.Y.Scale, t.Size.Y.Offset)
		end
	end
end

-- How to earn points: one tile each, worth what Ratings.POINTS says.
local function earn(list: Instance, order: number, P: any, C: any)
	local items = {
		{ "🏙️", `+{P.level}`, "LEVEL UP" },
		{ "🏢", `+{P.building}`, "BUILDING LEVEL" },
		{ "🚗", `+{C.Common} to +{math.floor(C.Ethereal / 1000)}K`, "NEW CAR" },
		{ "🔑", `+{P.key}`, "GOLDEN KEY" },
		{ "🗺️", `+{P.quest}`, "SIDE QUEST" },
		{ "⭐", `+{P.star}`, "STAR YOU GET" },
		{ "👋", `+{P.visitor}`, "NEW VISITOR" },
		{ "🏁", `+{P.rated}`, "RATE A TOWN" },
	}
	local grid = Ui.new("Frame", { Name = "Earn", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 2 * 64 + 8), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 0, 64), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, e in items do
		local t = Ui.new("Frame", { Name = e[3], LayoutOrder = i, BackgroundColor3 = Ui.WHITE, Parent = grid }, { Ui.corner(14), Ui.stroke(3, Ui.EDGE) })
		Ui.text({ Text = e[1], TextSize = 26, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0, 34, 1, 0), Parent = t })
		Ui.text({ Name = "Worth", Text = e[2], TextSize = 20, TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(46, 8), Size = UDim2.new(1, -52, 0, 24), Parent = t })
		Ui.text({ Name = "What", Text = e[3], Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(46, 34), Size = UDim2.new(1, -52, 0, 20), Parent = t })
	end
end

-- Draws the tab into list. kit: the Friends panel's row, visit(userId) and card(userId, name, town).
function Towns.draw(list: Instance, kit: any)
	local loading = Ui.text({ Name = "Loading", Text = "Loading the top towns…", Body = true, TextSize = 15, TextColor3 = Ui.MUTED, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 40), Parent = list })
	task.spawn(function()
		local ok, res = Remote.social("topTowns", nil, true)
		if not loading.Parent then
			return
		end
		loading:Destroy()
		if not ok or type(res) ~= "table" then
			note(list, 1, "Couldn't reach Top Towns right now. Try again in a moment.")
			return
		end
		mine(list, res.mine or {})
		local order = 2
		order += 1
		heading(list, order, "🎁 Weekly prizes", `⏱ Ends in {Towns.left(res.left or 0)}`)
		order = prizes(list, order + 1, res.prizes or {}, res.join)

		order += 1
		heading(list, order, "🏆 This week")
		if #(res.week or {}) == 0 then
			order += 1
			note(list, order, "No points yet this week. Level up, merge buildings or visit towns to score!")
		else
			for _, r in res.week do
				order += 1
				townRow(list, order, r, kit, true)
			end
		end

		order += 1
		heading(list, order, "⚡ Earn points")
		order += 1
		earn(list, order, res.points or {}, res.carPoints or {})

		order += 1
		heading(list, order, "👑 Hall of Fame")
		if #(res.hall or {}) == 0 then
			order += 1
			note(list, order, "Last week's top 3 go up here every Monday.")
		else
			for _, r in res.hall do
				order += 1
				townRow(list, order, r, kit, false)
			end
		end
	end)
end

return Towns
