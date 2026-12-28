--!strict
-- A gauge's curve as one solid line, for the drag race tach.
--
-- It is a real ring: a round frame's outline (UIStroke), which Roblox draws itself with smooth
-- edges, as it does the white rim round the dial. No little bars set round a circle, and no picture
-- to go missing (Kegan, 2026-12-28: "Why can't the speedometers be one solid curved line?").
--
-- A see-through step in an outline's UIGradient cuts the ring straight across its middle, which
-- leaves the 180 degrees after any angle. So the rings lie over one another, in this order:
--   the right half: each colour from where it starts, on under the next one;
--   the left half, all in the first colour, over whatever ran on round the bottom;
--   the gap at the bottom, in the dial's own colour (`back`), so the dial must be that one colour.
-- Before each new colour goes a slightly wider ring in the dial's colour, so nothing of the one
-- below shows along the edges. Every coloured ring is the same frame in the same place, so however
-- the screen's pixels fall they line up exactly.
--
-- Angles are in degrees as GuiObject.Rotation counts them: 0 points right, 90 points down.

local Arc = {}

export type Opts = {
	parent: GuiObject,
	-- The circle's middle, in the parent.
	center: UDim2,
	-- To the middle of the band.
	radius: number,
	thickness: number,
	-- The sweep, clockwise, with the gap at the bottom.
	from: number,
	to: number,
	-- The dial's colour behind the band.
	back: Color3,
}

-- A colour from t (0 the start of the sweep, 1 its end) to where the next one starts.
export type Zone = { t: number, color: Color3 }

export type Arc = {
	-- Colours the band: the zones in order, the first from 0 to past the top.
	paint: (self: Arc, zones: { Zone }) -> (),
}

local TOP = -90
-- How far the dial-coloured rings reach past the band on each side.
local COVER = 2
-- How far (degrees) a dial-coloured ring starts inside the colour that goes on it, so no dark
-- hairline shows where they meet.
local TUCK = 1
-- The cut's softness, as a share of the ring's width (about a pixel).
local CUT = 0.005

type Ring = { f: Frame, stroke: UIStroke, cut: UIGradient }

function Arc.new(o: Opts): Arc
	local span = o.to - o.from
	assert(o.from > -270 and o.from < TOP and o.to > TOP and o.to < 90, "the gap must be at the bottom")

	-- A ring `thick` wide, cut to the 180 degrees after `angle`.
	local function ring(parent: GuiObject, center: UDim2, thick: number, z: number): Ring
		local f = Instance.new("Frame")
		f.Name = "Ring"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = center
		-- (The outline sits outside its frame, so the frame is the band's inner edge.)
		f.Size = UDim2.fromOffset(o.radius * 2 - thick, o.radius * 2 - thick)
		f.BackgroundTransparency = 1
		f.ZIndex = z
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = f
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = thick
		stroke.Color = o.back
		stroke.Parent = f
		local cut = Instance.new("UIGradient")
		cut.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5 - CUT / 2, 1),
			NumberSequenceKeypoint.new(0.5 + CUT / 2, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		cut.Parent = stroke
		f.Parent = parent
		return { f = f, stroke = stroke, cut = cut }
	end
	local function turn(r: Ring, angle: number)
		r.cut.Rotation = angle + 90
	end
	local wide = o.thickness + COVER * 2

	-- Everything sits in one box, stacked by ZIndex inside it.
	local reach = o.radius + wide / 2 + 1
	local box = Instance.new("Frame")
	box.Name = "Arc"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = o.center
	box.Size = UDim2.fromOffset(reach * 2, reach * 2)
	box.BackgroundTransparency = 1
	box.Parent = o.parent
	local middle = UDim2.fromScale(0.5, 0.5)

	-- The right half's colours, two rings each (made as they're needed).
	local right: { { back: Ring, face: Ring } } = {}
	-- The left half's.
	local leftBack = ring(box, middle, wide, 50)
	turn(leftBack, 90 - TUCK)
	local left = ring(box, middle, o.thickness, 51)
	turn(left, 90)
	-- The gap: its two sides, each clipped to its own bottom quarter (and a little past the middle,
	-- so they meet).
	for _, side in { { x = -reach, w = reach + 3, turn = o.from - 180 }, { x = -3, w = reach + 3, turn = o.to } } do
		local clip = Instance.new("Frame")
		clip.Name = "Gap"
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Position = middle + UDim2.fromOffset(side.x, 0)
		clip.Size = UDim2.fromOffset(side.w, reach)
		clip.ZIndex = 60
		clip.Parent = box
		turn(ring(clip, UDim2.fromOffset(-side.x, 0), wide, 1), side.turn)
	end
	-- The round ends, each on an arm turned to its angle, as the needle is: a turned piece isn't
	-- moved to a whole pixel, so it stays exactly on the band's end.
	local caps: { Frame } = {}
	for i, a in { o.from, o.to } do
		local arm = Instance.new("Frame")
		arm.Name = "ArcEnd"
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = middle
		arm.Size = UDim2.fromOffset(o.radius * 2 + o.thickness, o.thickness)
		arm.BackgroundTransparency = 1
		arm.Rotation = a
		arm.ZIndex = 70
		arm.Parent = box
		local cap = Instance.new("Frame")
		cap.Name = "ArcCap"
		cap.AnchorPoint = Vector2.new(1, 0)
		cap.Position = UDim2.fromScale(1, 0)
		cap.Size = UDim2.fromOffset(o.thickness, o.thickness)
		cap.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = cap
		cap.Parent = arm
		caps[i] = cap
	end

	local self = {} :: any
	function self.paint(_: Arc, zones: { Zone })
		for i, zone in zones do
			-- (Only the first colour shows left of the top.)
			local a = if i == 1 then TOP - TUCK else math.max(o.from + span * zone.t, TOP - TUCK)
			local r = right[i]
			if not r then
				r = { back = ring(box, middle, wide, i * 2), face = ring(box, middle, o.thickness, i * 2 + 1) }
				right[i] = r
			end
			turn(r.back, a + TUCK)
			turn(r.face, a)
			r.face.stroke.Color = zone.color
		end
		for i, r in right do
			r.back.f.Visible = i > 1 and i <= #zones
			r.face.f.Visible = i <= #zones
		end
		left.stroke.Color = zones[1].color
		caps[1].BackgroundColor3 = zones[1].color
		caps[2].BackgroundColor3 = zones[#zones].color
	end
	return self :: Arc
end

return Arc
