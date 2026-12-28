--!strict
-- The pop-up for an event trophy just won (server/Events.claimPlaces): the trophy, big and
-- animated, with light rays turning behind it, its name, your place and the gems that came with
-- it. SHOW IT OFF puts it next to your name and over your head; NICE! just closes. Opened by
-- Popups/TrophyReveal when you join after an event you placed in has ended.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Motion = require(script.Parent.Parent.Motion)
local UIMotion = require(script.Parent.Parent.UIMotion) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local RewardPic = require(script.Parent.Parent.RewardPic)
local TrophyPic = require(script.Parent.Parent.TrophyPic)
local Defs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventDefs")) :: any

local TrophyReveal = {}
TrophyReveal.id = "trophyReveal"

local INK = Color3.fromHex("#14213d")

-- The event a trophy came from and the gems its place paid.
local function about(tr: any): (string, number)
	local monthly = tr.k == "void"
	local name = if monthly then Defs.MONTH.name else ((Defs.theme(tr.k) or {}).name or "Event")
	local prize = Defs.prizeFor(if monthly then Defs.MONTH_RANKS else Defs.WEEK_RANKS, tr.p or 0)
	return name, if prize then prize.bucks else 0
end

-- arg: { data = the Events menu's data, index = which trophy (in data.trophies) }.
function TrophyReveal.open(ctx: any, arg: any?): Instance
	local a: any = if type(arg) == "table" then arg else {}
	local data = a.data or (require(script.Parent.Events) :: any).data or {}
	local index = a.index or (data.reveal or {})[1] or 1
	local tr = (data.trophies or {})[index] or { k = "inferno", g = 1, p = 0 }
	local TALL = 600
	local overlay, sheet, body = Ui.panel(ctx.gui, "Trophy won!", { width = 640, height = TALL, onClose = ctx.close })
	-- The trophy, its name and its gems are laid out at one size and shrunk together to the room over
	-- the buttons: on a phone the panel's shorter, and the gems were behind SHOW IT OFF.
	local WON_H, BUTTONS_H = 418, 64 + 8 + 6
	local won = Ui.new("Frame", { Name = "Won", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(600, WON_H), BackgroundTransparency = 1, Parent = body })
	local wonScale = Ui.new("UIScale", { Name = "Fit", Parent = won })
	local function fit()
		local screen = ctx.gui.Size.Y.Offset
		local tall = if screen > 0 then screen + (sheet.Parent :: Frame).Size.Y.Offset else TALL
		wonScale.Scale = math.clamp((math.min(TALL, tall) - Ui.PANEL_CHROME - BUTTONS_H) / WON_H, 0.5, 1)
	end
	fit()
	local resized = ctx.gui:GetPropertyChangedSignal("Size"):Connect(fit)
	overlay.Destroying:Connect(function()
		resized:Disconnect()
	end)
	local light = TrophyPic.colors(tr.k)
	-- Rays: soft wedges of the element's colour turning slowly behind the trophy.
	local rays = Ui.new("Frame", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(330, 330), BackgroundTransparency = 1, Parent = won })
	for i = 1, 8 do
		Ui.new("Frame", { Name = `Ray{i}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 44, 1, 0), Rotation = i * 22.5, BackgroundColor3 = Color3.fromHex(light), BackgroundTransparency = 0.55, Parent = rays }, {
			Ui.round(),
			Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }),
		})
	end
	Motion.loop(rays, function(t: number)
		rays.Rotation = t * 12
	end)
	local pic = TrophyPic.draw(won, tr.k, tr.g, 250, UDim2.new(0.5, 0, 0, 150), { z = 4 })
	local name, gems = about(tr)
	Ui.text({ Name = "Trophy", Text = string.upper(Defs.trophyName(tr.k, tr.g)), TextSize = 36, TextColor3 = Color3.fromHex(light), Stroke = 3, StrokeColor = INK, Shadow = 3, Position = UDim2.fromOffset(0, 290), Size = UDim2.new(1, 0, 0, 44), ZIndex = 5, Parent = won })
	Ui.text({ Name = "Place", Text = if (tr.p or 0) > 0 then `#{tr.p} in {name}` else name, TextSize = 24, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 336), Size = UDim2.new(1, 0, 0, 32), ZIndex = 5, Parent = won })
	if gems > 0 then
		local row = Ui.new("Frame", { Name = "Gems", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 374), Size = UDim2.fromOffset(180, 40), BackgroundTransparency = 1, Parent = won })
		RewardPic.draw("bucks", "💎", row, 36, UDim2.new(0, 40, 0.5, 0), 5)
		Ui.text({ Text = `+{Ui.commas(gems)}`, TextSize = 30, TextColor3 = Color3.fromHex("#1565c0"), Stroke = 2, StrokeColor = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(64, 0), Size = UDim2.new(1, -64, 1, 0), ZIndex = 5, Parent = row })
	end
	local buttons = Ui.new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(470, 64), BackgroundTransparency = 1, Parent = body })
	local busy = false
	local _, show = Ui.buy({ Name = "Show", Size = UDim2.new(0.6, -6, 1, 0), Parent = buttons }, "SHOW IT OFF", "green", function()
		if busy then
			return
		end
		busy = true
		local ok = Remote.social("eventEquip", { trophy = index, title = data.title }, true)
		busy = false
		if ok then
			ctx.toast("🏆 On show next to your name")
		end
		ctx.close()
	end, 26)
	Ui.shine(show)
	Ui.buy({ Name = "Nice", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, -6, 1, 0), Parent = buttons }, "NICE!", "garage", function()
		ctx.close()
	end, 26)
	if Motion.live() then
		local s = Motion.scaleOf(pic)
		s.Scale = 0.2
		Motion.tween(s, 0.5, { Scale = 1 }, "Back")
		task.delay(0.25, function()
			UIMotion.playSfx("reward")
			Juice.confetti(Juice.centerOf(pic), { count = if tr.g >= 4 then 90 else 50, power = 0.9 })
			if tr.g >= 3 then
				Juice.celebrate(tr.g - 1)
			end
		end)
	end
	return overlay
end

return TrophyReveal
