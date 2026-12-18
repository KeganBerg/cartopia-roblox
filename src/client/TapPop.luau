--!strict
-- The press feel of the town's bubbles (job coins and timers, Rusty's, the arcade joystick, flat
-- tyres): squished a little while a finger or the mouse holds them, then a soft springy bounce
-- back on let go. Kegan (2026-12-18): "clicking on town icons should have some reactive feedback
-- animation that is subtle and satisfying to press".
--
-- They are BillboardGuis, outside the HUD that Motion.bindAll covers, and each bubble is a few
-- pieces side by side (the badge, its tail, its level and driver chips), so TapPop.wrap moves the
-- whole bubble into one full-size "Body" frame centred in the billboard and scales that, and
-- everything on it squishes together round the middle. Same easing family as the menus
-- (UIMotion.Timing): a quick Quad press, a small Back-like overshoot made of two eased legs so it
-- never wobbles. No sound of its own: the tap's own sound (coins, the menu it opens) plays.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Motion = require(script.Parent.Motion)

local TapPop = {}

-- How far it squishes while held, how high it springs past its size on let go, and the timings.
TapPop.DOWN = 0.88
TapPop.OVER = 1.07
TapPop.PRESS = 0.07
TapPop.UP = 0.1
TapPop.SETTLE = 0.2

local function tween(inst: Instance, time: number, style: Enum.EasingStyle, dir: Enum.EasingDirection, goal: { [string]: any }): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style, dir), goal)
	t:Play()
	return t
end

-- Bubbles held down now, and how each comes back up: let go anywhere and they all spring back.
local held: { [GuiButton]: () -> () } = setmetatable({}, { __mode = "k" }) :: any
UserInputService.InputEnded:Connect(function(input: InputObject)
	local t = input.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then
		return
	end
	for _, f in held do
		task.defer(f)
	end
end)

-- Presses `scale` while `button` is held and springs it back on let go.
function TapPop.bind(button: GuiButton, scale: UIScale)
	if button:GetAttribute("TapPop") then
		return
	end
	button:SetAttribute("TapPop", true)
	-- Never the HUD's own press as well (Motion.bindAll skips marked buttons).
	button:SetAttribute("NoMotion", true)
	local pressedAt = 0
	local run = 0
	local function release()
		if not held[button] then
			return
		end
		held[button] = nil
		run += 1
		local mine = run
		-- A quick tap still shows the whole squish before it springs back.
		local wait = math.max(0, TapPop.PRESS - (os.clock() - pressedAt))
		task.delay(wait, function()
			if run ~= mine or not scale.Parent then
				return
			end
			local up = tween(scale, TapPop.UP, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = TapPop.OVER })
			up.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and run == mine and scale.Parent then
					tween(scale, TapPop.SETTLE, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, { Scale = 1 })
				end
			end)
		end)
	end
	button.MouseButton1Down:Connect(function()
		if Motion.reduced() then
			return
		end
		run += 1
		pressedAt = os.clock()
		held[button] = release
		tween(scale, TapPop.PRESS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Scale = TapPop.DOWN })
	end)
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	button.Destroying:Connect(function()
		held[button] = nil
	end)
end

-- Moves everything drawn in the billboard into one "Body" frame the billboard's size, centred, and
-- presses that with each of `buttons`. Returns the body (positions inside it are unchanged).
function TapPop.wrap(gui: BillboardGui, buttons: { GuiButton }): Frame
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.fromScale(1, 1)
	for _, c in gui:GetChildren() do
		if c:IsA("GuiObject") then
			c.Parent = body
		end
	end
	local scale = Instance.new("UIScale")
	scale.Name = "TapScale"
	scale.Parent = body
	body.Parent = gui
	for _, b in buttons do
		TapPop.bind(b, scale)
	end
	return body
end

return TapPop
