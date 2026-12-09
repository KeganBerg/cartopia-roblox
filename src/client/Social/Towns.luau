--!strict
-- The Social menu's Top Towns tab (Rate My Town, server/Ratings): your own town's stars this week,
-- last week's Hall of Fame (the top three, who also stand on the hub, client/HallOfFame) and this
-- week's best towns. Players rate a town by driving into it and tapping the stars over the visit
-- banner (Popups/Visit).

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Card = require(script.Parent.Card)

local Towns = {}

local MEDALS = { "🥇", "🥈", "🥉" }

-- "4.5 ⭐ (12)", or "No stars yet".
function Towns.starsLine(avg: number, n: number): string
	if n <= 0 then
		return "No stars yet"
	end
	return `⭐ {string.format("%.1f", avg)} ({n} vote{if n == 1 then "" else "s"})`
end

local function left(secs: number): string
	local h = math.max(1, math.ceil(secs / 3600))
	return if h > 24 then `{math.floor(h / 24)}d {h % 24}h` else `{h}h`
end

-- Draws the tab into list. kit: the Friends panel's row, heading, note, visit(userId) and
-- card(userId, name, town).
function Towns.draw(list: Instance, kit: any)
	local loading = Ui.text({ Name = "Loading", Text = "Loading the top towns…", Body = true, TextSize = 15, TextColor3 = Ui.MUTED, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 40), Parent = list })
	task.spawn(function()
		local ok, res = Remote.social("topTowns", nil, true)
		if not loading.Parent then
			return
		end
		loading:Destroy()
		if not ok then
			kit.note(list, 1, "Couldn't reach the town ratings right now. Try again in a moment.")
			return
		end
		-- Your town this week.
		local mine = Ui.new("Frame", { Name = "Mine", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = Color3.fromHex("#fff8e1"), Parent = list }, {
			Ui.corner(16),
			Ui.stroke(3, Color3.fromHex("#ffb300")),
		})
		Ui.text({ Text = "🏘️ Your town", TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 30), Parent = mine })
		local own = res.mine or { avg = 0, n = 0 }
		Ui.text({
			Name = "Stars",
			Text = if own.n > 0 then `{Towns.starsLine(own.avg, own.n)}  ·  ⏱ {left(res.left or 0)}` else `⭐ —  ·  ⏱ {left(res.left or 0)}`,
			Body = true,
			Weight = "heavy",
			TextSize = 18,
			TextColor3 = Color3.fromHex("#6d4c00"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(16, 44),
			Size = UDim2.new(1, -32, 0, 28),
			Parent = mine,
		})
		local p = res.prizes or {}
		-- The Monday prizes as big medal chips (no paragraph).
		if #p >= 3 then
			local chips = Ui.new("Frame", { Name = "Prizes", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, Parent = list }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i, medal in { "🥇", "🥈", "🥉" } do
				local c = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(100, 48), BackgroundColor3 = Ui.WHITE, Parent = chips }, { Ui.round(), Ui.stroke(3, Ui.EDGE) })
				Ui.text({ Text = `{medal} {p[i]} 💎`, TextSize = 21, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = c })
			end
		end

		local order = 3
		local function rows(entries: { any })
			for _, r in entries do
				order += 1
				local buttons = {}
				if r.here then
					table.insert(buttons, { text = "🏠 Visit", kind = "garage", width = 96, onClick = function()
						kit.visit(r.id)
					end })
				end
				local place = MEDALS[r.place] or `#{r.place}`
				local rowFrame = kit.row(list, order, {
					name = `{r.town}{if r.mine then " (yours)" else ""}`,
					userId = r.id,
					on = r.here == true or r.mine == true,
					line = `{place} · {Towns.starsLine(r.avg, r.n)} · {r.name} · Lvl {r.level}`,
					buttons = buttons,
					onTap = function()
						kit.card(r.id, r.name, r.town)
					end,
				})
				-- Their car on show, beside the buttons.
				if r.car and rowFrame then
					local pic = Card.thumb(r.car, 42, rowFrame)
					pic.AnchorPoint = Vector2.new(1, 0.5)
					pic.Position = UDim2.new(1, -(16 + (if r.here then 102 else 0)), 0.5, 0)
					-- The name and line give it room.
					for _, t in rowFrame:GetChildren() do
						if t:IsA("TextLabel") and t.Position.X.Offset == 54 then
							t.Size -= UDim2.fromOffset(52, 0)
						end
					end
				end
			end
		end

		order += 1
		kit.heading(list, order, "🏆 Hall of Fame", "Last week's top towns")
		if #(res.hall or {}) == 0 then
			order += 1
			kit.note(list, order, "No winners yet. This week's top 3 go up on Monday.")
		else
			rows(res.hall)
		end
		order += 1
		kit.heading(list, order, "⭐ This week", `Ends in {left(res.left or 0)}`)
		if #(res.week or {}) == 0 then
			order += 1
			kit.note(list, order, "No towns rated yet this week. Go visit someone and be the first!")
		else
			rows(res.week)
		end
	end)
end

return Towns
