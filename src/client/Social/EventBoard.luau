--!strict
-- The Social menu's Leaderboards > Events board: every top player's points in this week's event
-- or this month's Void Crown Championship (server/Events, top 100), with the trophy and title
-- each one shows off and the trophy their place would win now. Your own row is always there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local TrophyPic = require(script.Parent.Parent.TrophyPic)
local Defs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventDefs")) :: any

local EventBoard = {}

local INK = Color3.fromHex("#14213d")
local MEDALS = { "🥇", "🥈", "🥉" }

-- "Sunday 7:00 PM" in the player's time zone (Panels/Events.when).
local function when(t: number): string
	local ok, Events = pcall(function()
		return require(script.Parent.Parent.Panels.Events) :: any
	end)
	return if ok then Events.when(t) else ""
end

-- The banner over the board: the event's name, what the top 100 win, when it ends.
local function banner(list: Instance, period: string, theme: any, ends: number, order: number)
	local name = if period == "month" then Defs.MONTH.name else theme.name
	local color = if period == "month" then Defs.MONTH.color else theme.color
	local dark = if period == "month" then Defs.MONTH.dark else theme.dark
	local b = Ui.new("Frame", { Name = "Banner", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex(color):Lerp(Color3.fromHex(dark), 0.35), Color3.fromHex(dark)) }),
	})
	b:SetAttribute("Flat", true)
	local w = math.ceil(Ui.textWidth(string.upper(name), 24)) + 4
	Ui.text({ Name = "Name", Text = string.upper(name), TextSize = 24, Stroke = 2, StrokeColor = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0, w, 1, 0), Parent = b })
	Ui.text({ Name = "Win", Text = "Top 100 win a trophy", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(w + 28, 0), Size = UDim2.new(1, -w - 28 - 250, 1, 0), Parent = b })
	Ui.text({ Name = "Ends", Text = `⏳ Ends {when(ends)}`, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, 240, 1, 0), Parent = b })
end

-- Draws the board under the Leaderboards switches. kit: the Friends panel's row/note/visit/card.
function EventBoard.draw(list: Instance, kit: any, period: string, order: number)
	local loading = Ui.text({ Name = "Loading", Text = "Loading the event board…", Body = true, TextSize = 15, TextColor3 = Ui.MUTED, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 40), Parent = list })
	task.spawn(function()
		local ok, board = Remote.social("eventBoard", { period = period }, true)
		if not loading.Parent then
			return
		end
		loading:Destroy()
		if not ok or type(board) ~= "table" then
			kit.note(list, order, "Couldn't reach the event board right now. Try again in a moment.")
			return
		end
		local theme = Defs.theme(board.theme or "") or Defs.themeAt(os.time())
		local kind = if period == "month" then "void" else theme.id
		banner(list, period, theme, board.ends or os.time(), order)
		local ranks = if period == "month" then Defs.MONTH_RANKS else Defs.WEEK_RANKS
		local me = Players.LocalPlayer
		local rows = table.clone(board.rows or {})
		local mineAt = nil
		for i, r in rows do
			if r.id == me.UserId then
				mineAt = i
			end
		end
		-- You, below the board when you're not on it.
		if not mineAt then
			local info = board.me or {}
			table.insert(rows, { id = me.UserId, name = me.DisplayName, value = board.mine or 0, trophy = info.trophy, title = info.title, outside = true })
		end
		if #rows <= 1 and (board.mine or 0) <= 0 then
			kit.note(list, order + 1, "Nobody has scored yet. Open 🔥 Events and be the first!")
		end
		for i, r in rows do
			local mine = r.id == me.UserId
			local place = if r.outside then "100+" else (MEDALS[i] or `#{i}`)
			local buttons = {}
			-- In this server: drive over. Away: their town from above (server/AwayTowns).
			if r.here or (not mine and (r.id or 0) > 0) then
				table.insert(buttons, { text = "🏠 Visit", kind = "garage", width = 92, onClick = function()
					kit.visit(r.id)
				end })
			end
			local name = `{r.name}{if mine then " (you)" else ""}`
			local rowFrame = kit.row(list, order + 1 + i, {
				name = name,
				userId = r.id,
				on = r.here == true or mine,
				place = place,
				line = `🔥 {Ui.commas(r.value or 0)} pts`,
				buttons = buttons,
				onTap = function()
					kit.card(r.id, r.name, "")
				end,
			})
			if not rowFrame then
				continue
			end
			-- At the right (before any buttons): what this place wins now, then their own trophy and title.
			local right = 12
			for _, b in buttons do
				right += math.max(math.round(b.width * 1.2), 58) + 8
			end
			local prize = if r.outside then nil else Defs.prizeFor(ranks, i)
			if prize then
				local box = Ui.new("Frame", { Name = "Prize", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0.5, 0), Size = UDim2.fromOffset(120, 60), BackgroundTransparency = 1, Parent = rowFrame })
				TrophyPic.draw(box, kind, prize.grade, 56, UDim2.new(1, -28, 0.5, 0), { z = 3 })
				Ui.text({ Text = Defs.GRADES[prize.grade], TextSize = 17, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, -60, 1, 0), Parent = box })
				right += 124
			end
			-- Their own trophy, on show beside the prize.
			if r.trophy then
				local pic = TrophyPic.fromId(rowFrame, r.trophy, 50, UDim2.new(1, -right - 25, 0.5, 0), { tile = true, z = 3 })
				if pic then
					right += 58
				end
			end
			-- Their title on the name's line, right after the name.
			local nameLabel = rowFrame:FindFirstChild("RowName")
			local nameX = if nameLabel then nameLabel.Position.X.Offset else 80
			local nameW = math.ceil(Ui.textWidth(name, 21))
			if type(r.title) == "string" and r.title ~= "" then
				local tw = math.ceil(Ui.textWidth(string.upper(r.title), 15)) + 22
				local tk = TrophyPic.parse(r.trophy)
				local chip = Ui.new("Frame", { Name = "Title", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(nameX + nameW + 10, 26), Size = UDim2.fromOffset(tw, 24), BackgroundColor3 = Color3.fromHex((TrophyPic.colors(tk or kind))), ZIndex = 3, Parent = rowFrame }, { Ui.round(), Ui.stroke(2, INK) })
				Ui.text({ Text = string.upper(r.title), TextSize = 15, Stroke = 1.5, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = chip })
			end
			-- The name and line give the right side its room.
			for _, t in rowFrame:GetChildren() do
				if t.Name == "RowName" or t.Name == "RowLine" then
					t.Size = UDim2.new(1, -nameX - right, 0, t.Size.Y.Offset)
				end
			end
		end
	end)
end

return EventBoard
