--!strict
-- Another player asking for something now (a car trade, a live race): a small card at the top of
-- the screen with yes and no. It takes its turn in the main screen's one spot (client/Notices) and
-- goes when it's answered or when the ask runs out.

local TweenService = game:GetService("TweenService")

local Notices = require(script.Parent.Notices)
local Ui = require(script.Parent.Ui)

local AskCard = {}

local H = 104
local TOP = 70
-- The longest one stays up (under Notices.CARD_CAP); the HUD's button keeps the ask after that.
local STAY = 14

export type Ask = {
	key: string, -- one card per ask
	text: string,
	yes: string,
	left: number, -- seconds the ask stays open
	stroke: Color3,
	sound: () -> (),
	answer: (boolean) -> (),
	-- Its own look, in place of the small card's (client/CrewInvites), and its turn (Notices.card).
	draw: ((parent: Instance, reply: (boolean) -> ()) -> Frame)?,
	rank: number?,
}

-- Draws the card into parent and returns it.
function AskCard.draw(parent: Instance, ask: Ask, left: number): Frame
	if ask.draw then
		local own: Frame
		local said = false
		own = ask.draw(parent, function(yes: boolean)
			if not said then
				said = true
				own:Destroy()
				task.spawn(ask.answer, yes)
			end
		end)
		own.Name = "AskCard"
		own.AnchorPoint = Vector2.new(0.5, 0)
		own.Position = UDim2.new(0.5, 0, 0, TOP)
		task.delay(math.min(left, STAY), function()
			if own.Parent then
				own:Destroy()
			end
		end)
		return own
	end
	local b = Ui.new("Frame", {
		Name = "AskCard",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, TOP),
		Size = UDim2.new(0.92, 0, 0, H),
		BackgroundColor3 = Color3.fromHex("#141b3a"),
		ZIndex = 50,
		Parent = parent,
	}, { Ui.corner(16), Ui.stroke(3, ask.stroke), Ui.new("UISizeConstraint", { MaxSize = Vector2.new(460, H) }) })
	Ui.text({ Name = "Ask", Text = ask.text, TextSize = 20, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 51, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 28), Stroke = 1.5, StrokeColor = Ui.BLACK, Parent = b })
	local answered = false
	local function reply(yes: boolean)
		if answered then
			return
		end
		answered = true
		b:Destroy()
		task.spawn(ask.answer, yes)
	end
	local yes = Ui.buy({ Name = "Yes", ZIndex = 51, Position = UDim2.fromOffset(14, 46), Size = UDim2.new(0.5, -20, 0, 44), Parent = b }, ask.yes, "green", function()
		reply(true)
	end, 18)
	local no = Ui.buy({ Name = "No", ZIndex = 51, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 46), Size = UDim2.new(0.5, -20, 0, 44), Parent = b }, "No thanks", "grey", function()
		reply(false)
	end, 18)
	for _, x in { yes, no } do
		for _, d in x:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 52
			end
		end
		x.ZIndex = 52
	end
	task.delay(math.min(left, STAY), function()
		if b.Parent then
			b:Destroy()
		end
	end)
	return b
end

-- Queues the card. still: whether the ask is still open when its turn comes.
function AskCard.show(ctx: any, ask: Ask, still: () -> boolean)
	local ends = os.clock() + ask.left
	Notices.card(ask.key, function(): GuiObject?
		local left = ends - os.clock()
		if left < 2 or not still() then
			return nil
		end
		local b = AskCard.draw(ctx.gui, ask, left)
		b.Position = UDim2.new(0.5, 0, 0, -b.Size.Y.Offset - 20)
		TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, TOP) }):Play()
		ask.sound()
		return b
	end, { rank = ask.rank })
end

return AskCard
