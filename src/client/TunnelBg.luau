--!strict
-- The moving scene behind Station 13's prize car (Popups/SecretPrize): the Express Zero racing out
-- of the Line Zero tunnel towards you, so the iron ribs, wall lamps and sleepers rush in from the
-- card's edges and shrink away behind it into the signal's green glow.
--
-- Drawn like client/RarityBg: soft pictures (tools/auratex: tunnelwalls, tunnelrails, tunnelrib,
-- glow, star), no hard lines, nothing past the card's rounded corners, one RenderStepped while it
-- shows, still with Reduced Motion.
--
--   if TunnelBg.ready() then
--       local bg = TunnelBg.new(stage, { corner = 24, focus = Vector2.new(0.5, 0.25) })
--       bg:show({ color = accent })
--
-- Measures: the tunnel's wall is 1 from its middle; what is z away is drawn 1/z as big; the wall
-- reaches the card's nearest corner at z = 1.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any

local TunnelBg = {}

local VIEW = 1.3 -- how far out the walls' and rails' pictures go (tools/auratex/build.mjs has the same)
local PICTURE = 1024 -- their size in pixels
local BED = 0.5 -- the track's depth below the middle (tools/auratex/build.mjs has the same)
local RIBS, RIB_GAP = 8, 1.15
local TIES, TIE_GAP, TIE_LONG = 18, RIB_GAP / 3, 0.13
local LAMP_UP = math.rad(16) -- how far up the wall the lamps hang
local SPEED = 3 -- tunnel radii a second
local SPARKS = 9
local FADE_IN = 0.45
local WARM = Color3.fromHex("#ffcf87")
local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromHex("#080b1d")

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Whether its pictures are uploaded (a build before its first publish keeps the ordinary glow).
function TunnelBg.ready(): boolean
	for _, key in { "tunnelwalls", "tunnelrails", "tunnelrib", "glow" } do
		if not Tex[key] or Tex[key].id == 0 then
			return false
		end
	end
	return true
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
	Pictures.set(img, "Image", Tex[key].id)
	return img
end

function TunnelBg.new(card: GuiObject, opts: { corner: number?, focus: Vector2? }?)
	local o: any = opts or {}
	local corner = o.corner or 16
	local focus = o.focus or Vector2.new(0.5, 0.25)

	local root = Ui.new("Frame", { Name = "TunnelBg", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 0, Visible = false, Parent = card })
	-- (AbsoluteSize is in screen pixels; this 100-unit probe turns it back into the card's own units.)
	local probe = Ui.new("Frame", { Name = "Probe", Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1, Visible = false, Parent = root })
	local walls = picture(root, "tunnelwalls", 1)
	Ui.corner(corner).Parent = walls
	local far = picture(root, "glow", 2)
	local ties = {}
	for i = 1, TIES do
		ties[i] = Ui.new("Frame", { Name = "Tie", AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromHex("#7a5a40"), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3, Parent = root }, {
			Ui.new("UIGradient", {
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.07, 0), NumberSequenceKeypoint.new(0.93, 0), NumberSequenceKeypoint.new(1, 1) }),
			}),
		})
	end
	local rails = picture(root, "tunnelrails", 4)
	Ui.corner(corner).Parent = rails
	local ribs, lamps = {}, {}
	for i = 1, RIBS do
		ribs[i] = picture(root, "tunnelrib", 5)
		-- Each lamp: a wide warm glow on the wall round it, and the bulb itself.
		lamps[i] = {}
		for _, side in { -1, 1 } do
			table.insert(lamps[i], { side = side, halo = picture(root, "glow", 6), bulb = picture(root, "glow", 7) })
		end
	end
	-- The car's shadow on the track, and a pool of light behind the car, so it stands clear of the tunnel.
	local pool = picture(root, "glow", 8)
	local under = picture(root, "glow", 9)
	under.ImageColor3 = Color3.new(0, 0, 0)
	-- A soft dark band along the bottom, under the name and the rewards.
	local shade = Ui.new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = NIGHT, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Parent = root }, {
		Ui.corner(corner),
		Ui.new("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.46, 1), NumberSequenceKeypoint.new(0.66, 0.3), NumberSequenceKeypoint.new(1, 0.1) }),
		}),
	})
	local seed = Random.new()
	local sparks = {}
	if Tex.star and Tex.star.id ~= 0 then
		for i = 1, SPARKS do
			sparks[i] = { img = picture(root, "star", 11), x = seed:NextNumber(0.06, 0.94), y = seed:NextNumber(), s = seed:NextNumber(14, 26), ph = seed:NextNumber(0, math.pi * 2), sp = seed:NextNumber(1.4, 2.4), up = seed:NextNumber(0.015, 0.035) }
		end
	end

	local color = WHITE
	local shownAt = 0
	local conn: RBXScriptConnection? = nil

	local function step(now: number)
		local unit = probe.AbsoluteSize.X / 100
		if unit <= 0 then
			return
		end
		local size = root.AbsoluteSize / unit
		if size.X < 4 or size.Y < 4 then
			return
		end
		local still = Motion.reduced()
		local t = if still then 1.3 else now - shownAt
		local a = if still then 1 else ease(t / FADE_IN)
		local function see(v: number): number -- how solid (0-1) a layer is, as its transparency
			return 1 - math.clamp(v, 0, 1) * a
		end
		local fx, fy = size.X * focus.X, size.Y * focus.Y
		-- To the nearest corner, less the bit its rounding takes off.
		local reach = math.sqrt(math.min(fx, size.X - fx) ^ 2 + math.min(fy, size.Y - fy) ^ 2) - corner * 0.45 - 2
		local at = UDim2.fromOffset(fx, fy)
		-- The piece of the walls and rails the card shows, its own shape and its own rounded corners.
		local px = PICTURE / (2 * VIEW * reach)
		local cut = Vector2.new(PICTURE / 2 - fx * px, PICTURE / 2 - fy * px)
		-- It pulls in fast and settles to a steady run.
		local gone = SPEED * (t + 0.9 * (1 - math.exp(-2.2 * t)))

		for _, img in { walls, rails } do
			img.Position, img.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
			img.ImageRectOffset, img.ImageRectSize = cut, size * px
			img.ImageTransparency = see(1)
		end

		-- The green light at the tunnel's far end.
		local breathe = if still then 0.5 else math.sin(t * 2.1) * 0.5 + 0.5
		far.Position = at
		far.Size = UDim2.fromOffset(reach * (1.1 + 0.08 * breathe), reach * (1.1 + 0.08 * breathe))
		far.ImageColor3 = color
		far.ImageTransparency = see(0.62 + 0.12 * breathe)

		-- Each one comes in at the card's edge and goes away down the tunnel.
		local wash = 0
		for i, rib in ribs do
			local z = 0.96 + ((i - 1) * RIB_GAP + gone) % (RIBS * RIB_GAP)
			local r = reach / z
			local on = ease((z - 0.96) / 0.22) * (1 - ease((z - 5) / 4))
			rib.Position = at
			rib.Size = UDim2.fromOffset(r * 2, r * 2)
			rib.ImageTransparency = see(on)
			wash += math.max(0, 1 - math.abs(z - 1.5) / 0.6) ^ 2
			for _, lamp in lamps[i] do
				local lx = lamp.side * math.cos(LAMP_UP) * r * 0.9
				local ly = -math.sin(LAMP_UP) * r * 0.9
				local p = UDim2.fromOffset(fx + lx, fy + ly)
				-- Drawn out along the way it moves.
				local turn = -lamp.side * math.deg(LAMP_UP)
				lamp.halo.Position, lamp.bulb.Position = p, p
				lamp.halo.Rotation, lamp.bulb.Rotation = turn, turn
				lamp.halo.Size = UDim2.fromOffset(r * 0.8, r * 0.62)
				lamp.bulb.Size = UDim2.fromOffset(r * 0.26, r * 0.15)
				lamp.halo.ImageColor3 = WARM
				lamp.bulb.ImageColor3 = WARM:Lerp(WHITE, 0.75)
				lamp.halo.ImageTransparency = see(0.5 * on)
				lamp.bulb.ImageTransparency = see(on)
			end
		end
		for i, tie in ties do
			local z = 0.96 + ((i - 1) * TIE_GAP + gone) % (TIES * TIE_GAP)
			local r = reach / z
			local on = ease((z - 0.96) / 0.3) * (1 - ease((z - 3.5) / 3.5))
			local h = BED * reach * (1 / z - 1 / (z + TIE_LONG))
			tie.Position = UDim2.fromOffset(fx, fy + BED * r)
			tie.Size = UDim2.fromOffset(r * 1.16, math.max(1, h))
			tie.BackgroundTransparency = see(on)
		end

		-- The car's own light, a touch brighter as each pair of lamps goes by.
		pool.Position = UDim2.fromOffset(fx, fy + reach * 0.12)
		pool.Size = UDim2.fromOffset(reach * 1.5, reach * 0.9)
		pool.ImageColor3 = WARM
		pool.ImageTransparency = see(0.2 + 0.14 * math.min(1, wash))
		under.Position = UDim2.fromOffset(fx, size.Y * 0.445)
		under.Size = UDim2.fromOffset(reach * 1.25, reach * 0.34)
		under.ImageTransparency = see(0.75)
		shade.BackgroundTransparency = 1 - a

		for _, sp in sparks do
			local tw = math.max(0, math.sin(t * sp.sp + sp.ph)) ^ 2
			local y = (sp.y - t * sp.up) % 1
			local sz = sp.s * (0.55 + 0.45 * tw)
			sp.img.Position = UDim2.fromOffset(size.X * sp.x, corner + (size.Y - corner * 2) * y)
			sp.img.Size = UDim2.fromOffset(sz, sz)
			sp.img.Rotation = (t * 40 + sp.ph * 57) % 90
			sp.img.ImageColor3 = WHITE:Lerp(color, 0.25)
			sp.img.ImageTransparency = see(tw * math.min(1, y * 8, (1 - y) * 8))
		end
	end

	local self = {}
	self.frame = root

	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end

	function self.show(_: any, l: { color: Color3 })
		color = l.color
		shownAt = os.clock()
		root.Visible = true
		step(shownAt)
		if not conn then
			conn = RunService.RenderStepped:Connect(function()
				if not root.Parent then
					stop()
					return
				end
				step(os.clock())
			end)
		end
	end

	function self.destroy(_: any)
		stop()
		root:Destroy()
	end

	root.Destroying:Connect(stop)
	return self
end

return TunnelBg
