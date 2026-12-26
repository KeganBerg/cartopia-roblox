--!strict
-- The challenge bell's menu (the web game's ChallengeBell, ui/ChallengeBell.tsx): the live drag
-- races other players here have asked you to, each with their car, its PI, the prize for beating
-- it and how long it stays open, with Race and No. Opens from the HUD's 🏁 bell (client/LiveDuels).

local Ui = require(script.Parent.Parent.Ui)
local Thumb = require(script.Parent.Parent.Thumb)
local CarStand = require(script.Parent.Parent.CarStand)
local LiveDuels = require(script.Parent.Parent.LiveDuels)

local Invites = {}
Invites.id = "invites"

-- The web's liveReward (Race.tsx): what beating a live rival pays, by their PI.
function Invites.prize(pi: number): number
	return 300 + pi * 8
end

local function money(n: number): string
	return if n >= 10000 then `${math.round(n / 1000)}k` else `${Ui.commas(n)}`
end

function Invites.open(ctx: any): Instance
	local overlay, sheet, body = Ui.panel(ctx.gui, "Race challenges", { width = 600, height = 600, onClose = ctx.close })
	local limit = (sheet.Parent :: Instance):FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })
	local clocks: { [string]: { label: TextLabel, prize: string } } = {}

	local function draw()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		table.clear(clocks)
		local waiting = LiveDuels.waiting()
		if #waiting == 0 then
			-- Empty: the sheet hugs a big flag and one line, not a tall blank page.
			Ui.text({ Name = "Empty", LayoutOrder = 1, Text = "🏁", TextSize = 64, Size = UDim2.new(1, 0, 0, 84), Parent = list })
			Ui.text({ Name = "EmptyLine", LayoutOrder = 2, Text = "No challenges right now", TextSize = 22, TextColor3 = Ui.INK, TextWrapped = true, Size = UDim2.new(1, 0, 0, 32), Parent = list })
			limit.MaxSize = Vector2.new(limit.MaxSize.X, 61 + 10 + 140 + 24)
			return
		end
		limit.MaxSize = Vector2.new(limit.MaxSize.X, 61 + 10 + #waiting * 116 + 30)
		for i, inv in waiting do
			local row = Ui.new("Frame", { Name = `Invite{i}`, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 108), BackgroundColor3 = Ui.WHITE, Parent = list }, {
				Ui.corner(16),
				Ui.stroke(3, Ui.EDGE),
			})
			if inv.model then
				local ok, pic = pcall(function()
					return Thumb.new("Cars", inv.model, UDim2.fromOffset(112, 78), if inv.color then Color3.fromHex(inv.color) else nil)
				end)
				if ok and pic then
					pic.Position = UDim2.fromOffset(8, 15)
					CarStand.put(pic, row, { aspect = 112 / 78 })
				end
			end
			local name = tostring(inv.name or "A driver")
			Ui.text({ Text = name, TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(130, 8), Size = UDim2.new(1, -290, 0, 30), Parent = row })
			Ui.text({ Text = `{inv.carName or "Car"}   PI {inv.pi or 0}`, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(130, 40), Size = UDim2.new(1, -290, 0, 24), Parent = row })
			local prize = `🏆 {money(Invites.prize(inv.pi or 0))}`
			local clock = Ui.text({ Name = "Left", Text = `⏳ {inv.left}s   {prize}`, TextSize = 19, TextColor3 = Color3.fromHex("#e65100"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(130, 68), Size = UDim2.new(1, -290, 0, 28), Parent = row })
			clocks[inv.id] = { label = clock, prize = prize }
			local acts = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(146, 94), BackgroundTransparency = 1, Parent = row }, {
				Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			Ui.buy({ Name = "Race", LayoutOrder = 1, Size = UDim2.fromOffset(146, 50), Parent = acts }, "🏁 Race!", "green", function()
				LiveDuels.answer(inv.id, true)
			end, 21)
			Ui.buy({ Name = "No", LayoutOrder = 2, Size = UDim2.fromOffset(146, 38), Parent = acts }, "✕", "garage", function()
				LiveDuels.answer(inv.id, false)
			end, 20)
		end
	end
	draw()
	local conn = LiveDuels.changed:Connect(function()
		if overlay.Parent then
			draw()
		end
	end)
	-- The countdowns tick; a challenge that runs out goes.
	task.spawn(function()
		while overlay.Parent do
			task.wait(1)
			if not overlay.Parent then
				break
			end
			local waiting = LiveDuels.waiting()
			local shown = 0
			for _ in clocks do
				shown += 1
			end
			if #waiting ~= shown then
				draw()
			else
				for _, inv in waiting do
					local c = clocks[inv.id]
					if c then
						Ui.setText(c.label, `⏳ {inv.left}s   {c.prize}`)
					end
				end
			end
		end
		conn:Disconnect()
	end)
	return overlay
end

return Invites
