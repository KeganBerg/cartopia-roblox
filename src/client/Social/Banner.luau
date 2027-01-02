--!strict
-- A crew's banner (shared/CrewLevels.BANNERS): a pattern in white over the crew's colour, on its
-- page, its line in the crew list and its settings. Drawn inside the corners, so nothing pokes out
-- of a rounded card.
local Ui = require(script.Parent.Parent.Ui) :: any

local Banner = {}

-- Hard-edged bands along a gradient: n of them, a (see-through 0 to 1) and clear in turn.
local function bands(n: number, a: number): NumberSequence
	local points = { NumberSequenceKeypoint.new(0, a) }
	local at = a
	for i = 1, n * 2 - 1 do
		local t = i / (n * 2)
		table.insert(points, NumberSequenceKeypoint.new(t - 0.002, at))
		at = if at == a then 1 else a
		table.insert(points, NumberSequenceKeypoint.new(t + 0.002, at))
	end
	table.insert(points, NumberSequenceKeypoint.new(1, at))
	return NumberSequence.new(points)
end

-- Draws banner id over parent, w by h and rounded by r. Returns what it drew, to take it off again.
function Banner.draw(parent: GuiObject, id: string?, h: number, r: number): Frame?
	if id ~= "stripes" and id ~= "checks" and id ~= "arrows" then
		return nil
	end
	local holder = Ui.new("Frame", { Name = "Banner", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0, Parent = parent })
	holder:SetAttribute("Flat", true)
	if id == "stripes" then
		local f = Ui.new("Frame", { Name = "Stripes", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, ZIndex = 0, Parent = holder }, { Ui.corner(r) })
		Ui.new("UIGradient", { Rotation = 20, Transparency = bands(4, 0.82), Parent = f })
	elseif id == "arrows" then
		for i = 0, 1 do
			local f = Ui.new("Frame", { Name = `Arrows{i}`, Position = UDim2.new(0, r, i * 0.5, 0), Size = UDim2.new(1, -2 * r, 0.5, 0), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 0, Parent = holder })
			Ui.new("UIGradient", { Rotation = if i == 0 then -35 else 35, Transparency = bands(4, 0.82), Parent = f })
		end
	else
		-- A race flag from the right end, fading out to the left.
		local rows = if h >= 80 then 6 else 4
		local s = h / rows
		local cols = rows * 2
		for c = 0, cols - 1 do
			for y = 0, rows - 1 do
				local corner = (c * s < r * 0.8) and (y * s < r * 0.8 or (rows - 1 - y) * s < r * 0.8)
				if (c + y) % 2 == 0 and not corner then
					Ui.new("Frame", { Name = "Check", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -c * s, 0, y * s), Size = UDim2.fromOffset(s, s), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.7 + 0.28 * c / cols, BorderSizePixel = 0, ZIndex = 0, Parent = holder })
				end
			end
		end
	end
	return holder
end

return Banner
