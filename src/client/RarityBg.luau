--!strict
-- Animated rarity backgrounds for the cards that reveal a prize (Kegan, 2026-12-14: "make custom
-- animated background displays for each rarity"), the way big Roblox RNG games do it: the card
-- turns the pull's rarity colour, with a soft glow behind the prize, turning sunburst rays,
-- twinkling sparkles, a light sweep, a pulse ring and drifting nebula clouds. The rarer the pull,
-- the more of them and the brighter: a Common only breathes, a Divine has everything, in a
-- slowly turning rainbow.
--
-- Every layer is soft (pictures from tools/auratex: rays, raysfine, glow, star, ring, nebula, all
-- fading out well inside their square) and every motion eased, so there's never a hard line, and
-- the round pictures are sized from the card's corner radius so nothing shows past its rounded
-- corners (a plain clipping frame only clips to its square box). One RenderStepped per shown
-- background; it stops when the card is hidden or gone. Reduced Motion keeps it still.
--
--   local bg = RarityBg.new(card, { corner = 16, focus = Vector2.new(0.5, 0.38) })
--   bg:show({ rank = "epic", color = Color3.fromHex("#a64dff") })
--   bg:hide()
--
-- Used by the Lucky Roll's reveal stage (Panels/Roll) and the crate ×10 prize cards (Crates,
-- compact: no tinted card, only the glow, rays and sparkles in the dark picture window).

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any

local RarityBg = {}

-- Each rarity's look. glow/rays/fine/nebula: how see-through that layer is at its strongest
-- (1 = off); spin: degrees a second the rays turn; sparks: how many twinkles; shine: seconds
-- between light sweeps (0 = none); ring: seconds between pulse rings (0 = none); tint: how much
-- of the rarity colour the card's top takes (the bottom stays dark, under the name and odds).
RarityBg.STYLE = {
	common = { tint = 0.2, glow = 0.74, rays = 0.9, spin = 4, fine = 1, sparks = 0, shine = 0, ring = 0, nebula = 1 },
	uncommon = { tint = 0.26, glow = 0.64, rays = 0.8, spin = 6, fine = 1, sparks = 3, shine = 0, ring = 0, nebula = 1 },
	rare = { tint = 0.3, glow = 0.54, rays = 0.7, spin = 8, fine = 1, sparks = 5, shine = 4.2, ring = 0, nebula = 1 },
	epic = { tint = 0.34, glow = 0.44, rays = 0.6, spin = 10, fine = 0.82, sparks = 7, shine = 3.4, ring = 0, nebula = 1 },
	legendary = { tint = 0.38, glow = 0.34, rays = 0.5, spin = 12, fine = 0.74, sparks = 10, shine = 2.8, ring = 2.2, nebula = 1 },
	mythic = { tint = 0.42, glow = 0.28, rays = 0.44, spin = 14, fine = 0.68, sparks = 12, shine = 2.5, ring = 1.9, nebula = 1 },
	celestial = { tint = 0.44, glow = 0.24, rays = 0.42, spin = 15, fine = 0.64, sparks = 14, shine = 2.3, ring = 1.7, nebula = 0.62 },
	divine = { tint = 0.46, glow = 0.2, rays = 0.38, spin = 17, fine = 0.58, sparks = 18, shine = 2.1, ring = 1.5, nebula = 0.55 },
}

local DEEP = Color3.fromHex("#141b3a")
local NIGHT = Color3.fromHex("#080b1d")
local WHITE = Color3.new(1, 1, 1)
local FADE_IN = 0.45
local FADE_OUT = 0.3

export type Look = {
	rank: string, -- a STYLE key (RollOdds.rankOf a tier)
	color: Color3,
	rainbow: boolean?, -- the colour turns slowly round the rainbow (Divine pulls)
}

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 -> 1 with a small overshoot (the rays pop open on a reveal).
local function backOut(t: number): number
	t = math.clamp(t, 0, 1)
	local s = 1.4
	t -= 1
	return t * t * ((s + 1) * t + s) + 1
end

local function picture(parent: Instance, key: string, z: number): ImageLabel
	local img = Ui.new("ImageLabel", {
		Name = key,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = z,
		Parent = parent,
	})
	local t = Tex[key]
	if t and t.id ~= 0 then
		Pictures.set(img, "Image", t.id)
	else
		-- Not uploaded yet (a fresh build before its first publish): stays empty, never a blank square.
		img.Visible = false
	end
	return img
end

local function fill(parent: Instance, name: string, corner: number, z: number): Frame
	return Ui.new("Frame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = parent,
	}, { Ui.corner(corner) })
end

-- The pictures it's painted with, to fetch before it shows.
RarityBg.PICTURES = { "glow", "nebula", "rays", "raysfine", "ring", "star" }

function RarityBg.new(card: GuiObject, opts: { corner: number?, focus: Vector2?, compact: boolean?, ownBase: boolean?, round: boolean? }?)
	local o: any = opts or {}
	local corner = o.corner or 16
	local focus = o.focus or Vector2.new(0.5, 0.45)
	local compact = o.compact == true
	-- ownBase: the card keeps its own colour (no navy tint, no dark band at the bottom), with
	-- everything else a full card has (the purchase splash's warm stage, Popups/Bought).
	local ownBase = o.ownBase == true
	-- round: no card edge at all (a burst floating on the screen, Popups/PackOpen). Nothing is
	-- clipped and the round pictures fit inside the frame's circle, so they fade out to nothing
	-- instead of stopping in a straight line at the frame's sides (Kegan 2026-12-21: no hard lines).
	local round = o.round == true

	-- Under everything else on the card (siblings draw by ZIndex; the card's own content is 1+).
	local root = Ui.new("Frame", { Name = "RarityBg", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = not round, ZIndex = 0, Parent = card })
	-- The tinted card: rarity colour at the top, deep night at the bottom (compact cards keep their
	-- own dark window).
	-- Sizes below are in the card's own units: the HUD is laid out at 1280x800 and scaled to the
	-- screen, so AbsoluteSize (screen pixels) is turned back with this 100-unit probe.
	local probe = Ui.new("Frame", { Name = "Probe", Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1, Visible = false, Parent = root })
	local base = fill(root, "Tint", corner, 1)
	local baseGrad = Ui.new("UIGradient", { Rotation = 90, Parent = base })
	local glow = picture(root, "glow", 2)
	local nebulas = { picture(root, "nebula", 2), picture(root, "nebula", 2) }
	local rays = picture(root, "rays", 3)
	local fine = picture(root, "raysfine", 3)
	local ring = picture(root, "ring", 4)
	-- A soft dark band along the bottom, so the name and odds always read on a bright card.
	local shade = fill(root, "Shade", corner, 5)
	shade.BackgroundColor3 = NIGHT
	local shadeGrad = Ui.new("UIGradient", { Rotation = 90, Parent = shade })
	-- The light sweep: a soft diagonal band of white sliding across the card.
	local shine = fill(root, "Shine", corner, 6)
	local shineGrad = Ui.new("UIGradient", { Rotation = 20, Parent = shine })
	local sparks: { { img: ImageLabel, x: number, y: number, s: number, ph: number, sp: number, drift: number } } = {}
	local maxSparks = if compact then 3 else 18
	for i = 1, maxSparks do
		local img = picture(root, "star", 7)
		table.insert(sparks, { img = img, x = 0, y = 0, s = 0, ph = 0, sp = 0, drift = 0 })
	end

	local look: Look? = nil
	local style: any = RarityBg.STYLE.common
	local shownAt = 0
	local hideAt: number? = nil
	local conn: RBXScriptConnection? = nil
	local seed = Random.new()

	local function placeSpark(sp: any, size: Vector2, anywhere: boolean)
		local edge = corner + 6
		sp.x = seed:NextNumber(edge, math.max(edge + 1, size.X - edge))
		sp.y = if anywhere then seed:NextNumber(edge, math.max(edge + 1, size.Y - edge)) else size.Y - edge
		sp.s = (if compact then seed:NextNumber(10, 15) else seed:NextNumber(16, 30))
		sp.ph = seed:NextNumber(0, math.pi * 2)
		sp.sp = seed:NextNumber(1.4, 2.6)
		sp.drift = seed:NextNumber(6, 16)
	end

	local function colours(t: number): (Color3, Color3)
		local l = look :: Look
		local c = l.color
		if l.rainbow then
			c = Color3.fromHSV((t * 0.08) % 1, 0.55, 1)
		end
		return c, c:Lerp(WHITE, 0.3)
	end

	local last = 0
	local function step(now: number)
		local dt = math.clamp(now - last, 0, 0.1)
		last = now
		local unit = probe.AbsoluteSize.X / 100
		if unit <= 0 then
			return
		end
		local size = root.AbsoluteSize / unit
		if size.X < 4 or size.Y < 4 or not look then
			return
		end
		local t = now - shownAt
		-- The whole background fades in on a reveal and out when the next roll starts.
		local a = ease(t / FADE_IN)
		if hideAt then
			a *= 1 - ease((now - hideAt) / FADE_OUT)
			if now - hideAt >= FADE_OUT then
				root.Visible = false
				if conn then
					conn:Disconnect()
					conn = nil
				end
				return
			end
		end
		local still = Motion.reduced()
		local mt = if still then 1.2 else t
		local function see(v: number): number -- a layer's ImageTransparency at this fade
			return 1 - (1 - v) * a
		end
		local col, light = colours(mt)

		-- The card's tint and the shade under the words.
		if compact or ownBase then
			base.BackgroundTransparency = 1
			shade.BackgroundTransparency = 1
		else
			base.BackgroundTransparency = 1 - a
			local top = DEEP:Lerp(col, style.tint)
			local mid = DEEP:Lerp(col, style.tint * 0.45)
			baseGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, top), ColorSequenceKeypoint.new(0.55, mid), ColorSequenceKeypoint.new(1, NIGHT) })
			shade.BackgroundTransparency = 1 - a
			shadeGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0.45) })
		end

		-- Round pictures stay inside the rounded corners: their reach is the focus point's distance
		-- to the nearest corner, less the bit the rounding takes off.
		local fx, fy = size.X * focus.X, size.Y * focus.Y
		local reach = math.min(math.sqrt(fx * fx + fy * fy), math.sqrt((size.X - fx) ^ 2 + fy * fy), math.sqrt(fx * fx + (size.Y - fy) ^ 2), math.sqrt((size.X - fx) ^ 2 + (size.Y - fy) ^ 2)) - corner * 0.45 - 2
		if round then
			reach = math.min(fx, fy, size.X - fx, size.Y - fy)
		end
		local at = UDim2.fromOffset(fx, fy)
		local pop = if still then 1 else backOut(t / 0.6)

		-- The glow behind the prize: breathes, and flares as the prize lands.
		local breathe = if still then 0 else math.sin(mt * 2.1) * 0.5 + 0.5
		local flare = if still then 0 else math.max(0, 1 - t / 0.8) ^ 2
		local g = (2 * reach / 0.98) * (0.86 + 0.06 * breathe) * (if compact then 0.9 else 1)
		glow.Position = at
		glow.Size = UDim2.fromOffset(g, g)
		glow.ImageColor3 = light
		glow.ImageTransparency = see(math.clamp(style.glow - 0.06 * breathe - 0.3 * flare, 0, 1))

		-- The rays turn one way, the fine swirl the other.
		local r = (2 * reach / 0.97) * (0.55 + 0.45 * pop)
		rays.Position = at
		rays.Size = UDim2.fromOffset(r, r)
		rays.Rotation = if still then 0 else (mt * style.spin) % 360
		rays.ImageColor3 = light
		rays.ImageTransparency = see(style.rays)
		local compactRays = compact and style.rays > 0.75
		rays.Visible = rays.Image ~= "" and not compactRays
		fine.Position = at
		fine.Size = UDim2.fromOffset(r * 0.92, r * 0.92)
		fine.Rotation = if still then 0 else (-mt * style.spin * 0.6) % 360
		fine.ImageColor3 = col:Lerp(WHITE, 0.5)
		fine.ImageTransparency = see(style.fine)
		fine.Visible = fine.Image ~= "" and style.fine < 1

		-- A pulse ring from the prize every few seconds (Legendary and up).
		if style.ring > 0 and not compact and not still then
			local k = (t % style.ring) / style.ring
			local rs = (2 * reach / 1.25) * (0.3 + 0.7 * ease(k))
			ring.Position = at
			ring.Size = UDim2.fromOffset(rs, rs)
			ring.ImageColor3 = light
			ring.ImageTransparency = see(0.45 + 0.55 * ease(k))
			ring.Visible = ring.Image ~= ""
		else
			ring.Visible = false
		end

		-- Nebula clouds drifting round the prize (Celestial and up).
		for i, n in nebulas do
			if style.nebula < 1 and not compact then
				local ph = mt * 0.18 + i * math.pi
				local ns = reach * (1.05 + 0.08 * math.sin(mt * 0.4 + i))
				n.Position = UDim2.fromOffset(fx + math.cos(ph) * reach * 0.28, fy + math.sin(ph * 0.8) * reach * 0.12)
				n.Size = UDim2.fromOffset(ns, ns)
				n.Rotation = (mt * (if i == 1 then 6 else -4)) % 360
				n.ImageColor3 = if i == 1 then light else Color3.fromHSV((select(1, col:ToHSV()) + 0.12) % 1, 0.5, 1)
				n.ImageTransparency = see(style.nebula)
				n.Visible = n.Image ~= ""
			else
				n.Visible = false
			end
		end

		-- The light sweep: crosses the card in 0.9 s, then rests.
		if style.shine > 0 and not compact and not round and not still then
			local k = ((t + style.shine - 0.25) % style.shine) / 0.9
			if k <= 1 then
				local p = -0.6 + 1.2 * ease(k) -- the band's offset, off one side to off the other
				shine.BackgroundTransparency = 1 - 0.16 * a
				shineGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.36, 1),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.64, 1),
					NumberSequenceKeypoint.new(1, 1),
				})
				shineGrad.Offset = Vector2.new(p, 0)
				shine.Visible = true
			else
				shine.Visible = false
			end
		else
			shine.Visible = false
		end

		-- Sparkles: twinkle in and out as they float up, each on its own beat.
		local n = math.min(style.sparks, maxSparks)
		if compact then
			n = math.min(maxSparks, math.floor(style.sparks / 4))
		end
		for i, sp in sparks do
			local img = sp.img
			if i > n or img.Image == "" then
				img.Visible = false
				continue
			end
			if sp.s == 0 then
				placeSpark(sp, size, true)
			end
			local tw = math.sin(mt * sp.sp + sp.ph)
			if not still then
				sp.y -= sp.drift * dt
				if sp.y < corner + 6 or (tw < -0.98 and sp.y < size.Y * 0.5) then
					placeSpark(sp, size, false)
				end
			end
			local on = math.max(0, tw) ^ 2
			local sz = sp.s * (0.55 + 0.45 * on)
			img.Visible = true
			img.Position = UDim2.fromOffset(sp.x, sp.y)
			img.Size = UDim2.fromOffset(sz, sz)
			img.Rotation = (mt * 40 + sp.ph * 57) % 90
			img.ImageColor3 = WHITE:Lerp(col, 0.25)
			img.ImageTransparency = see(1 - on)
		end
	end

	local self = {}
	self.frame = root

	-- Shows the background for a pull's rarity (fading in, the rays popping open; `settled` skips
	-- that, for a card drawn again that was already showing).
	function self.show(_: any, l: Look, settled: boolean?)
		look = l
		style = RarityBg.STYLE[l.rank] or RarityBg.STYLE.common
		shownAt = os.clock() - (if settled then 30 else 0)
		last = os.clock()
		hideAt = nil
		root.Visible = true
		for _, sp in sparks do
			sp.s = 0
		end
		step(os.clock())
		if not conn then
			conn = RunService.RenderStepped:Connect(function()
				if not root.Parent then
					if conn then
						conn:Disconnect()
						conn = nil
					end
					return
				end
				step(os.clock())
			end)
		end
	end

	-- Fades it out (the card's own background shows again).
	function self.hide(_: any)
		if not look or hideAt or not root.Visible then
			return
		end
		hideAt = os.clock()
	end

	function self.destroy(_: any)
		if conn then
			conn:Disconnect()
			conn = nil
		end
		root:Destroy()
	end

	root.Visible = false
	root.Destroying:Connect(function()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end)
	return self
end

return RarityBg
