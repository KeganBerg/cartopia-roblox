--!strict
-- The Social menu's Meet tab, as the web game's MeetPanel (ui/Meet.tsx): your display of up to
-- three cars (pick them here or with "Show off" in the garage), then other drivers' displays with
-- a like each (one a town, 40 a day) and Visit for drivers in this server (server/Meet).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local meetRules = require(Game.meet) :: any
local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Card = require(script.Parent.Card)

local Meet = {}

-- Every card here has one shape, so the cards line up: a header line (name, a small count, the
-- buttons on the right, all on one centre line), then a row of SHOWCASE_MAX car slots below it.
-- The slots share the card's width in thirds (same left edge, same gap, same size in every card,
-- on any screen), so nothing is cut off and the card has no empty right side.
local PAD = 14 -- the card's inner margin, all round
local HEAD = 48 -- the header line's height (the buttons' height)
local CAR = 92 -- a car slot's height
local GAP = 10 -- between car slots
local ROW_H = PAD + HEAD + GAP + CAR + PAD
local SUB = Color3.fromHex("#37506a")

local thumb = Card.thumb

-- One card: white, rounded, outlined; its header's title and count; the car slots' frame.
local function card(list: Instance, name: string, order: number, title: string, count: string, countColor: Color3, lead: number?): (Frame, TextLabel, Frame)
	local row = Ui.new("Frame", { Name = name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, Ui.EDGE),
	})
	-- Title, then the count right after it, both centred on the header line (buttons go right).
	-- (A long name steps its size down, 17 at the least, before it loses its end.)
	local size = Ui.fitSize(title, 24, 216, 17)
	local x = PAD + 2 + (lead or 0)
	local tw = math.min(math.ceil(Ui.textWidth(title, size)) + 4, 220)
	Ui.text({ Name = "Title", Text = title, TextSize = size, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(x, PAD + HEAD / 2), Size = UDim2.fromOffset(tw, 32), Parent = row })
	local countLabel = Ui.text({ Name = "Count", Text = count, Body = true, Weight = "heavy", TextSize = 20, TextColor3 = countColor, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(x + tw + 12, PAD + HEAD / 2), Size = UDim2.fromOffset(90, 32), Parent = row })
	local lot = Ui.new("Frame", { Name = "Lot", Position = UDim2.fromOffset(PAD, PAD + HEAD + GAP), Size = UDim2.new(1, -PAD * 2, 0, CAR), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	return row, countLabel, lot
end

-- One car slot's size: a third of the row, less its share of the gaps.
local SLOT = UDim2.new(1 / meetRules.SHOWCASE_MAX, -GAP * (meetRules.SHOWCASE_MAX - 1) / meetRules.SHOWCASE_MAX, 0, CAR)
local function slot(c: any, lot: Instance, i: number): GuiObject
	local box = thumb(c, CAR, lot, i)
	box.Size = SLOT
	return box
end

-- The buttons at a card's right end, on the header line.
local function actions(row: Instance, width: number): Frame
	return Ui.new("Frame", { Name = "Acts", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, PAD), Size = UDim2.fromOffset(width, HEAD), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

-- Draws the tab into list. kit: the Friends panel's note, visit(userId), card(userId, name, town)
-- and toast.
function Meet.draw(list: Instance, kit: any, state: any)
	local function redraw()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		Meet.draw(list, kit, state)
	end
	local s = store.useGame.getState()
	local shown = meetRules.showcaseOf(s.cars or {}, s.showcase)

	-- Your display.
	local mine, likesLabel, lot = card(list, "Mine", 1, "🚗 Your display", "", Color3.fromHex("#c62828"))
	Ui.buy({ Name = "Pick", Size = UDim2.fromOffset(130, HEAD), Parent = actions(mine, 130) }, if state.picking then "Done" else "✏️ Pick", "garage", function()
		state.picking = not state.picking
		redraw()
	end, 20)
	for i = 1, meetRules.SHOWCASE_MAX do
		local c = shown[i]
		if c then
			slot(c, lot, i)
		else
			-- An empty slot: the same tile as a car's, with a ＋ to pick one.
			Ui.new("TextButton", { Name = `Spot{i}`, Text = "", AutoButtonColor = true, LayoutOrder = i, Size = SLOT, BackgroundColor3 = Color3.fromHex("#eef3fb"), Parent = lot }, {
				Ui.corner(10),
				Ui.text({ Text = "＋", TextSize = 36, TextColor3 = Ui.MUTED, Size = UDim2.fromScale(1, 1) }),
			}).Activated:Connect(function()
				state.picking = true
				redraw()
			end)
		end
	end
	local order = 2
	if state.picking then
		local picks = s.showcase or {}
		kit.note(list, order, `⭐ {#picks}/{meetRules.SHOWCASE_MAX}`)
		order += 1
		local cars = table.clone(s.cars or {})
		local function pi(c: any): number
			return data.performance(data.carDef(c.model), c.upgrades, c.mods)
		end
		table.sort(cars, function(a, b)
			return pi(a) > pi(b)
		end)
		local chips = Ui.new("Frame", { Name = "Chips", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = list }, {
			Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(80, 96), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		order += 1
		for i, c in cars do
			local on = table.find(picks, c.uid) ~= nil
			local chip = Ui.new("TextButton", { Name = c.uid, Text = "", AutoButtonColor = true, LayoutOrder = i, BackgroundColor3 = if on then Ui.GILT else Ui.WHITE, Parent = chips }, {
				Ui.corner(14),
				Ui.stroke(3, if on then Color3.fromHex("#f5b400") else Ui.EDGE),
			})
			thumb(c, 68, chip).Position = UDim2.fromOffset(6, 4)
			Ui.text({ Text = if on then "⭐" else "☆", TextSize = 20, Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 24), Parent = chip })
			chip.Activated:Connect(function()
				Remote.act("toggleShowcase", c.uid)
				redraw()
			end)
		end
	end

	local loading = Ui.text({ Name = "Loading", Text = "…", TextSize = 32, TextColor3 = Ui.INK, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 40), Parent = list })
	order += 1
	task.spawn(function()
		local ok, res = Remote.social("meet", nil, true)
		if not loading.Parent then
			return
		end
		loading:Destroy()
		if not ok then
			kit.note(list, order, "Couldn't reach the car meet right now. Try again in a moment.")
			return
		end
		local me = Players.LocalPlayer
		local likes = res.likes or {}
		local own = likes[tostring(me.UserId)]
		likesLabel.Text = `❤️ {if own then own.likes else 0}`
		if #res.displays == 0 then
			kit.note(list, order, "No other displays yet")
		end
		for _, d in res.displays do
			order += 1
			local name = tostring(d.name or "Driver")
			local row, _, cars = card(list, `Display{d.id}`, order, name, `⭐ {d.level or 1}`, SUB, HEAD + 10)
			-- Their face before the name, with the green dot while they're in this server.
			kit.avatar(row, name, d.id, d.here == true, HEAD, UDim2.fromOffset(PAD, PAD))
			-- Tapping the driver or their cars opens their card.
			Ui.new("TextButton", { Name = "Open", Text = "", BackgroundTransparency = 1, ZIndex = 0, Size = UDim2.fromScale(1, 1), Parent = row }).Activated:Connect(function()
				kit.card(d.id, tostring(d.name or "Driver"), d.town)
			end)
			for i, c in d.cars or {} do
				slot(c, cars, i)
			end
			local acts = actions(row, 220)
			Card.like(acts, d.id, likes[tostring(d.id)] or { likes = 0, liked = false }, { LayoutOrder = 1, Size = UDim2.fromOffset(92, HEAD) })
			-- In this server: drive over. Away: their town from above (server/AwayTowns).
			if d.here or (d.id ~= Players.LocalPlayer.UserId and (d.id or 0) > 0) then
				Ui.buy({ Name = "Visit", LayoutOrder = 2, Size = UDim2.fromOffset(118, HEAD), Parent = acts }, "🏠 Visit", "garage", function()
					kit.visit(d.id)
				end, 20)
			end
		end
	end)
end

return Meet
