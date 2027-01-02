--!strict
-- The card a driver gets when their squad or crew wants them (client/Squads, client/Showdown): a crest or
-- an icon, big words, one line under them, NO and YES. o.auto: YES by itself after that many seconds,
-- counted down in the corner. Shown by client/AskCard (its draw).

local Icons = require(script.Parent.Icons) :: any
local Ui = require(script.Parent.Ui) :: any

local TeamCard = {}

TeamCard.W, TeamCard.H = 480, 236

local function hex(c: any): Color3
	local ok, color = pcall(Color3.fromHex, c)
	return if ok then color else Color3.fromHex("#ff7043")
end

-- o: { icon, color, title, line, coins?, no, yes, auto? }
function TeamCard.draw(parent: Instance, o: any, reply: (boolean) -> ()): Frame
	local W, H = TeamCard.W, TeamCard.H
	local b = Ui.new("Frame", { Size = UDim2.new(0.92, 0, 0, H), BackgroundColor3 = Ui.WHITE, ZIndex = 50, Parent = parent }, {
		Ui.corner(20),
		Ui.stroke(4, Ui.LINE),
		Ui.new("UISizeConstraint", { MaxSize = Vector2.new(W, H) }),
	})
	local crest = Ui.new("Frame", { Name = "Crest", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(68, 68), BackgroundColor3 = hex(o.color), ZIndex = 51, Parent = b }, { Ui.round(), Ui.stroke(3, Ui.LINE) })
	Ui.text({ Text = o.icon, TextSize = 38, Size = UDim2.fromScale(1, 1), ZIndex = 52, Parent = crest })
	local room = W - 48
	local title = Ui.text({ Name = "Title", Text = o.title, TextSize = Ui.fitSize(o.title, 30, room, 18, Ui.TITLE_ENUM), TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 51, Position = UDim2.fromOffset(18, 90), Size = UDim2.new(1, -36, 0, 38), Parent = b })
	title:SetAttribute("TitleFace", true)
	local amt = if o.coins then Ui.commas(o.coins) else ""
	local aw = if o.coins then math.ceil(Ui.textWidth(amt, 20)) + 4 else 0
	local ls = Ui.fitSize(o.line, 20, if o.coins then room - aw - 38 else room, 14)
	local lw = math.ceil(Ui.textWidth(o.line, ls)) + 4
	local total = if o.coins then lw + 8 + 26 + 4 + aw else lw
	local row = Ui.new("Frame", { Name = "Line", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 128), Size = UDim2.fromOffset(math.min(total, room), 30), BackgroundTransparency = 1, ZIndex = 51, Parent = b })
	Ui.text({ Name = "Words", Text = o.line, TextSize = ls, TextColor3 = Ui.INK, ZIndex = 51, Size = if o.coins then UDim2.new(0, lw, 1, 0) else UDim2.fromScale(1, 1), Parent = row })
	if o.coins then
		local pic = Icons.picture("coin", row, 26)
		pic.AnchorPoint, pic.Position, pic.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, lw + 8, 0.5, 0), 51
		Ui.text({ Name = "Coins", Text = amt, TextSize = 20, TextColor3 = Ui.INK, ZIndex = 51, Position = UDim2.fromOffset(lw + 38, 0), Size = UDim2.new(0, aw, 1, 0), Parent = row })
	end
	local function button(id: string, text: string, colors: string, size: UDim2, pos: UDim2, anchor: Vector2, yes: boolean)
		local shadow = Ui.button({ Name = id, ZIndex = 52, AnchorPoint = anchor, Position = pos, Size = size, Parent = b }, colors, function()
			reply(yes)
		end, { radius = 16, stroke = 3, drop = 5, dark = 0.25, strokeColor = Ui.LINE, text = text, textSize = 22, textShadow = 2, textStrokeColor = Ui.LINE })
		for _, d in shadow:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 52
			end
		end
	end
	button("No", o.no, "garage", UDim2.new(0.42, -24, 0, 50), UDim2.fromOffset(18, 170), Vector2.zero, false)
	button("Yes", o.yes, "green", UDim2.new(0.58, -24, 0, 50), UDim2.new(1, -18, 0, 170), Vector2.new(1, 0), true)
	if o.auto then
		local disc = Ui.new("Frame", { Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 16), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = Ui.PICK, ZIndex = 51, Parent = b }, { Ui.round(), Ui.stroke(3, Ui.LINE) })
		local n = Ui.text({ Name = "Secs", Text = tostring(o.auto), TextSize = 26, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), ZIndex = 52, Parent = disc })
		task.spawn(function()
			for left = o.auto - 1, 0, -1 do
				task.wait(1)
				if not b.Parent then
					return
				end
				n.Text = tostring(left)
			end
			reply(true)
		end)
	end
	return b
end

return TeamCard
