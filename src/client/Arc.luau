--!strict
-- A smooth gauge arc, for the speedometers (the HUD's level dial, the drag race tach).
--
-- Roblox draws rotated Frames with jagged edges and has no arc shape, so the band is many short
-- bars set round the circle, each a rotated picture of a white bar with soft edges
-- (IconImages.soft, tools/icons/build.mjs). They overlap, so they read as one continuous band
-- with smooth inner and outer edges, and each bar can take its own colour. Round caps finish
-- both ends. Before the picture is uploaded, plain Frames stand in.
--
-- Angles are in degrees as GuiObject.Rotation counts them: 0 points right, 90 points down.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IconImages = require(ReplicatedStorage.Shared.IconImages) :: any
local Pictures = require(ReplicatedStorage.Shared.Pictures)

local Arc = {}

export type Opts = {
	parent: GuiObject,
	-- The circle's middle, in the parent.
	center: UDim2,
	radius: number,
	thickness: number,
	from: number,
	to: number,
	-- Degrees between bars (smaller for a big dial).
	step: number?,
	color: Color3?,
	zIndex: number?,
}

export type Arc = {
	-- Colours the band: paint(t) for t from 0 (the start) to 1 (the end).
	paint: (self: Arc, fn: (t: number) -> Color3) -> (),
	bars: { { f: GuiObject, t: number } },
	caps: { GuiObject },
}

function Arc.new(o: Opts): Arc
	local step = o.step or 2
	local span = o.to - o.from
	local n = math.max(2, math.ceil(math.abs(span) / step) + 1)
	local soft = IconImages.soft or 0
	local fade = IconImages.softFade or 0.125
	-- Only the middle of the picture's length is solid; the clear ends keep its jagged outline
	-- (Roblox doesn't smooth a rotated picture's own edges) out of sight.
	local core = if soft ~= 0 then IconImages.softCore or 0.5 else 1
	local color = o.color or Color3.fromHex("#37474f")
	local z = o.zIndex or 1
	-- The picture's long edges fade out; the visible edge (half way up the fade) sits fade/2 in.
	local grow = if soft ~= 0 then 1 / (1 - fade) else 1
	-- Each bar is exactly two steps long, so every point of the band sits under two bars and
	-- the soft edges add up the same all the way round (no notches where bars meet).
	local len = o.radius * math.rad(math.abs(span) / (n - 1)) * 2
	local bars = {}
	for i = 0, n - 1 do
		local t = i / (n - 1)
		local a = o.from + span * t
		-- The end bars are half length and stop at the end, so no square corner peeks out
		-- past the round caps.
		local isEnd = i == 0 or i == n - 1
		if isEnd then
			a += (if i == 0 then 1 else -1) * span / (n - 1) / 2
		end
		local r = math.rad(a)
		local pos = o.center + UDim2.fromOffset(math.cos(r) * o.radius, math.sin(r) * o.radius)
		local f: GuiObject
		if soft ~= 0 then
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.ImageColor3 = color
			Pictures.set(img, "Image", soft)
			img:SetAttribute("Key", "icons:soft")
			f = img
		else
			local fr = Instance.new("Frame")
			fr.BackgroundColor3 = color
			fr.BorderSizePixel = 0
			f = fr
		end
		f.Name = "Arc"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = pos
		f.Size = UDim2.fromOffset((if isEnd then len / 2 else len) / core, o.thickness * grow)
		f.Rotation = a + 90
		f.ZIndex = z
		f.Parent = o.parent
		table.insert(bars, { f = f, t = t })
	end
	local caps = {}
	for _, a in { o.from, o.to } do
		local r = math.rad(a)
		local cap = Instance.new("Frame")
		cap.Name = "ArcCap"
		cap.AnchorPoint = Vector2.new(0.5, 0.5)
		cap.Position = o.center + UDim2.fromOffset(math.cos(r) * o.radius, math.sin(r) * o.radius)
		cap.Size = UDim2.fromOffset(o.thickness, o.thickness)
		cap.BackgroundColor3 = color
		cap.BorderSizePixel = 0
		cap.ZIndex = z
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = cap
		cap.Parent = o.parent
		table.insert(caps, cap)
	end

	local self = { bars = bars, caps = caps } :: any
	function self.paint(_: Arc, fn: (t: number) -> Color3)
		-- Each bar takes a weighted average of its own colour and its two neighbours either side,
		-- so a change of colour fades over a few bars instead of meeting at a hard line.
		local d = 1 / (#bars - 1)
		for _, b in bars do
			local r, g, bl = 0, 0, 0
			for k = -2, 2 do
				local w = (3 - math.abs(k)) / 9
				local ck = fn(math.clamp(b.t + k * d, 0, 1))
				r += ck.R * w
				g += ck.G * w
				bl += ck.B * w
			end
			local c = Color3.new(r, g, bl)
			if b.f:IsA("ImageLabel") then
				(b.f :: ImageLabel).ImageColor3 = c
			else
				b.f.BackgroundColor3 = c
			end
		end
		caps[1].BackgroundColor3 = fn(0)
		caps[2].BackgroundColor3 = fn(1)
	end
	return self :: Arc
end

return Arc
