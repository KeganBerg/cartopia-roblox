--!strict
-- The maps' compass (the Warp map's, client/Popups/Warp, and the Treasure Hunt's, client/Panels/Hunt):
-- a white disc with a purple rim, one two-coloured needle turning about the disc's exact middle, and
-- N, E, S and W upright round the edge, clear of the needle's tip at every angle.
-- Compass.new(parent, radius, props) returns the disc and turn(way): which way north points, in
-- degrees clockwise from the top.

local Ui = require(script.Parent.Ui)

local Compass = {}

local RIM = Color3.fromHex("#5e35b1")
local RED = "#e53935"
local INK = "#37474f"

function Compass.new(parent: Instance, R: number, props: { [string]: any }): (Frame, (way: number) -> ())
	local z = props.ZIndex or 8
	local rose = Ui.new("Frame", { Name = "Compass", Size = UDim2.fromOffset(R * 2, R * 2), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.05, ZIndex = z }, {
		Ui.round(),
		Ui.stroke(3, RIM),
	})
	for k, v in props do
		(rose :: any)[k] = v
	end
	local north, letter = math.floor(R * 0.48 + 0.5), math.floor(R * 0.39 + 0.5) -- the letters' sizes
	-- The letters' middles, their capitals' corners just inside the rim whichever way they turn.
	local at = R - math.ceil(north * 0.52) - 1
	-- The needle ends short of the letters: half a capital's diagonal and a gap in from their middles.
	local long = 2 * math.floor(at - north * 0.52 - 3)
	-- (Even, as the disc is: an odd one sat a pixel off its middle.)
	local wide = math.max(8, 2 * math.floor(R * 0.1 + 0.5))
	-- One piece, so its two ends match and it turns about its own middle: red to the north, white to
	-- the south.
	local split = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex(RED)),
		ColorSequenceKeypoint.new(0.499, Color3.fromHex(RED)),
		ColorSequenceKeypoint.new(0.501, Color3.fromHex("#f5f5f5")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#f5f5f5")),
	})
	local needle = Ui.new("Frame", { Name = "Needle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(wide, long), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = z + 1, Parent = rose }, {
		Ui.round(),
		Ui.stroke(1.5, Color3.fromHex(INK)),
		Ui.new("UIGradient", { Rotation = 90, Color = split }),
	}) :: Frame
	Ui.new("Frame", { Name = "Pin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(wide, wide), BackgroundColor3 = RIM, ZIndex = z + 2, Parent = rose }, { Ui.round() })
	local marks: { { g: GuiObject, at: number, r: number, down: number } } = {}
	for i, d in { "N", "E", "S", "W" } do
		local size = if d == "N" then north else letter
		local g = Ui.text({ Name = d, Text = d, TextSize = size, TextColor3 = Color3.fromHex(if d == "N" then RED else INK), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(north + 2, north + 2), ZIndex = z + 2, Parent = rose })
		g:SetAttribute("TitleFace", true) -- (the display face at any size, so all four match)
		-- (Down: Roblox draws these capitals a touch above their middle, measured on Kegan's screen.)
		table.insert(marks, { g = g, at = (i - 1) * 90, r = at, down = 0.8 })
	end
	for way = 45, 315, 90 do
		-- (Tilted: an upright one is snapped to whole pixels, and came out an oval.)
		local g = Ui.new("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromHex("#9e9e9e"), ZIndex = z + 1, Parent = rose }, { Ui.round() })
		table.insert(marks, { g = g, at = way, r = at, down = 0 })
	end
	local function turn(way: number)
		needle.Rotation = way
		for _, m in marks do
			local a = math.rad(m.at + way)
			m.g.Position = UDim2.new(0.5, math.sin(a) * m.r, 0.5, -math.cos(a) * m.r + m.down)
		end
	end
	turn(0)
	rose.Parent = parent
	return rose, turn
end

return Compass
