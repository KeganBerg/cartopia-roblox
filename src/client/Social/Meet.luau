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

local CAR = 84 -- a car picture's size
local ROW_H = 112

local thumb = Card.thumb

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
	local mine = Ui.new("Frame", { Name = "Mine", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 64 + CAR + 14), BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, Ui.EDGE),
	})
	Ui.text({ Text = "🚗 Your display", TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(230, 34), Parent = mine })
	local likesLabel = Ui.text({ Name = "Likes", Text = "", TextSize = 22, TextColor3 = Color3.fromHex("#c62828"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(256, 12), Size = UDim2.fromOffset(120, 34), Parent = mine })
	Ui.buy({ Name = "Pick", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(130, 46), Parent = mine }, if state.picking then "Done" else "✏️ Pick", "garage", function()
		state.picking = not state.picking
		redraw()
	end, 20)
	local lot = Ui.new("Frame", { Name = "Lot", Position = UDim2.fromOffset(12, 62), Size = UDim2.new(1, -24, 0, CAR), BackgroundTransparency = 1, Parent = mine }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i = 1, meetRules.SHOWCASE_MAX do
		local c = shown[i]
		local spot = Ui.new("Frame", { Name = `Spot{i}`, LayoutOrder = i, Size = UDim2.fromOffset(CAR + 30, CAR), BackgroundTransparency = 1, Parent = lot })
		if c then
			thumb(c, CAR, spot).Position = UDim2.fromOffset(15, 0)
		else
			Ui.buy({ Position = UDim2.fromOffset(15, 0), Size = UDim2.fromOffset(CAR, CAR), Parent = spot }, "＋", "garage", function()
				state.picking = true
				redraw()
			end, 24)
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
			local chip = Ui.new("TextButton", { Name = c.uid, Text = "", AutoButtonColor = true, LayoutOrder = i, BackgroundColor3 = if on then Color3.fromHex("#fff3c4") else Ui.WHITE, Parent = chips }, {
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
			local row = Ui.new("Frame", { Name = `Display{d.id}`, LayoutOrder = order, Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = Ui.WHITE, Parent = list }, {
				Ui.corner(16),
				Ui.stroke(3, Ui.EDGE),
			})
			Ui.text({ Text = (if d.here then "🟢 " else "") .. tostring(d.name or "Driver"), TextSize = 21, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(16, 26), Size = UDim2.fromOffset(150, 28), Parent = row })
			Ui.text({ Text = `⭐ {d.level or 1}`, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(16, 58), Size = UDim2.fromOffset(150, 24), Parent = row })
			-- Tapping the driver or their cars opens their card.
			Ui.new("TextButton", { Name = "Open", Text = "", BackgroundTransparency = 1, ZIndex = 0, Size = UDim2.new(1, -200, 1, 0), Parent = row }).Activated:Connect(function()
				kit.card(d.id, tostring(d.name or "Driver"), d.town)
			end)
			local cars = Ui.new("Frame", { Name = "Cars", Position = UDim2.fromOffset(168, (ROW_H - CAR) / 2), Size = UDim2.new(1, -168 - 236, 0, CAR), BackgroundTransparency = 1, ClipsDescendants = true, Parent = row }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i, c in d.cars or {} do
				thumb(c, CAR, cars, i)
			end
			local acts = Ui.new("Frame", { Name = "Acts", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(220, 48), BackgroundTransparency = 1, Parent = row }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			Card.like(acts, d.id, likes[tostring(d.id)] or { likes = 0, liked = false }, { LayoutOrder = 1, Size = UDim2.fromOffset(92, 48) })
			if d.here then
				Ui.buy({ Name = "Visit", LayoutOrder = 2, Size = UDim2.fromOffset(118, 48), Parent = acts }, "🏠 Visit", "garage", function()
					kit.visit(d.id)
				end, 20)
			end
		end
	end)
end

return Meet
