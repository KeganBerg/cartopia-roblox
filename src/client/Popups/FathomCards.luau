--!strict
-- What Fathom (shared/Fathom, client/Fathom) puts on the screen: the air gauge, one bubble with the
-- seconds left in it, filling and emptying like the tank it is; and the card for the brass token
-- when it comes up on your line.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fathom = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Fathom")) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local Ui = require(script.Parent.Parent.Ui) :: any

local Cards = {}

local LEVELS = {
	blue = { "#b9f4ff", "#2fa8e0", "#bff3ff" },
	amber = { "#ffe9a8", "#f29a1f", "#ffe3a0" },
	red = { "#ffb3a8", "#e0402f", "#ffc2b8" },
}
local EMPTY = Color3.fromHex("#0c2f42")
local SIZE = 92

-- The gauge, at the top of the screen where the time trials' clock goes. set(air, filling).
function Cards.gauge(parent: Instance): any
	local holder = Ui.new("Frame", {
		Name = "FathomAir",
		ZIndex = 20,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local scale = Ui.new("UIScale", { Parent = holder })
	Ui.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 4), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.65, ZIndex = 20, Parent = holder }, { Ui.round() })
	local bubble = Ui.new("Frame", { Name = "Bubble", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, ZIndex = 21, Parent = holder }, { Ui.round() })
	local rim = Ui.stroke(3.5, Ui.WHITE)
	rim.Parent = bubble
	-- (The level: the gradient's own soft step, up and down the bubble.)
	local water = Ui.new("UIGradient", { Rotation = 90, Parent = bubble })
	Ui.new("Frame", { Name = "Shine", Position = UDim2.fromOffset(12, 18), Size = UDim2.fromOffset(16, 8), Rotation = -48, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.35, ZIndex = 23, Parent = bubble }, { Ui.round() })
	local word = Ui.text({ Name = "AirWord", Text = "AIR", TextSize = 16, Position = UDim2.fromOffset(0, 17), Size = UDim2.new(1, 0, 0, 18), Stroke = 1.5, ZIndex = 24, Parent = bubble })
	local number = Ui.text({ Name = "Seconds", Text = "60", TextSize = 36, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 38), Stroke = 2, Shadow = 2, ZIndex = 24, Parent = bubble })
	local shown, level, k: number = -1, "", -1
	return {
		frame = holder,
		set = function(air: number, filling: boolean, t: number)
			local secs = math.ceil(air - 0.001)
			if secs ~= shown then
				shown = secs
				Ui.setText(number, tostring(secs))
			end
			local now = Fathom.level(air)
			local full = math.floor(math.clamp(air / Fathom.TANK, 0, 1) * 200 + 0.5) / 200
			if now ~= level or full ~= k then
				local c = (LEVELS :: any)[now]
				level, k = now, full
				word.TextColor3 = Color3.fromHex(c[3])
				local top, foot = Color3.fromHex(c[1]), Color3.fromHex(c[2])
				-- (Never quite to the ends: a sequence's points must be apart and in order.)
				local at = math.clamp(1 - full, 0.02, 0.95)
				water.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, EMPTY),
					ColorSequenceKeypoint.new(at - 0.01, if full >= 0.995 then top else EMPTY),
					ColorSequenceKeypoint.new(at + 0.01, top),
					ColorSequenceKeypoint.new(1, foot),
				})
			end
			-- (A beat a second when it's low, a little swell while it fills.)
			local beat = if Motion.reduced() then 0 elseif filling then 0.04 elseif now == "red" then 0.09 * (1 - (t % 1)) ^ 2 else 0
			scale.Scale = 1 + beat
		end,
		gone = function()
			holder:Destroy()
		end,
	}
end

-- The token itself, drawn flat: a brass coin with a green ring and the town's name.
function Cards.token(parent: Instance, props: { [string]: any }): any
	local size = props.Size.X.Offset
	local coin = Ui.new("Frame", { Name = "Token", BackgroundColor3 = Color3.fromHex("#8a6428") }, { Ui.round() })
	for key, v in props do
		coin[key] = v
	end
	coin.ZIndex = 5
	coin.Parent = parent
	local function round(name: string, share: number, top: string, foot: string, z: number): any
		local f = Ui.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(share, share), BackgroundColor3 = Ui.WHITE, ZIndex = z, Parent = coin }, { Ui.round() })
		local g = Ui.new("UIGradient", { Rotation = 60, Color = Ui.seq(top, foot), Parent = f })
		return f, g
	end
	round("Edge", 0.96, "#ffe2a0", "#a8762c", 6)
	round("Ring", 0.82, "#6fc0ae", "#2f6f62", 7)
	local face = round("Face", 0.7, "#ffdf95", "#c08a38", 8)
	Ui.text({ Name = "TokenWord", Text = "FATHOM", TextSize = math.floor(size * 0.125), Position = UDim2.fromScale(0, 0.38), Size = UDim2.fromScale(1, 0.24), TextColor3 = Color3.fromHex("#6b4a1c"), ZIndex = 9, Parent = face })
	for _, y in { 0.24, 0.76 } do
		Ui.new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.11, 0.11), BackgroundColor3 = Color3.fromHex("#8a6428"), ZIndex = 9, Parent = face }, { Ui.round() })
	end
	return coin
end

-- "You reeled in a brass token": over the catch card's place, gone by itself.
function Cards.found(parent: Instance): () -> ()
	local shadow, face = Ui.shadowed({
		Name = "FathomToken",
		ZIndex = 42,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 104),
		Size = UDim2.fromOffset(360, 112),
		Parent = parent,
	}, { radius = 18, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#1f6a7c", "#0d3444").Parent = face
	Cards.token(face, { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(80, 80) })
	Ui.text({ Name = "TokenTitle", Text = "BRASS TOKEN!", TextSize = 26, Position = UDim2.fromOffset(108, 20), Size = UDim2.new(1, -120, 0, 30), TextColor3 = Color3.fromHex("#ffe08a"), Stroke = 1.5, Parent = face })
	Ui.text({ Name = "TokenLine", Text = "It fits the toll machine in the container yard", Body = true, TextSize = 18, TextWrapped = true, Position = UDim2.fromOffset(108, 50), Size = UDim2.new(1, -120, 0, 44), Parent = face })
	if not Motion.reduced() then
		Motion.pop(shadow)
	end
	local gone = false
	local function go()
		if not gone then
			gone = true
			Motion.out(shadow)
		end
	end
	task.delay(7, go)
	return go
end

return Cards
