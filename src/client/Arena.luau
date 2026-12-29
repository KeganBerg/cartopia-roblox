--!strict
-- Draws Velora Arena (shared/Arena) on its block downtown, by distance, and fills its bowl with
-- fans. The game itself (the players, the ball, the jumbotron, the scoreboard card) is
-- client/ArenaGame's.
--
--   far  (within FAR): the building from across the city: the glass and panel drum, its LED bands,
--        the roof's tiers and halo, the VELORA ARENA signs, the entrance canopy
--   base (within BASE): the plaza (marquee, statue, planters, banners), and inside: the floor,
--        the court and its lines, the baskets, the bowl's rows, the concourse's walls and ceiling,
--        the roof's underside, catwalks and lights, the jumbotron's frame
--   near (within NEAR): the seats, rails, aisle steps, the stands round the concourse (food, the
--        snack bar, the team store, restrooms), the benches, scorer's table, courtside seats,
--        TVs, banners
--   fans (within NEAR): one in most seats (more as tip-off nears, fewer after the final), plain up
--        to LIVE, townspeople (client/TownLife) moving in the nearest runs, on their feet for a
--        basket, the wave going round in the breaks
--
-- Everything is laid out in arena space (shared/Arena: x across the court, z along it, y up from
-- the floor) and put into the city by PLACE as each piece is built. Inside the building the
-- light is the arena's own (client/DayNight's indoor look).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local A = require(Shared:WaitForChild("Arena")) :: any
local Sim = require(Shared:WaitForChild("HoopsSim")) :: any
local League = require(Shared:WaitForChild("HoopsLeague")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local SignKit = require(script.Parent:WaitForChild("SignKit")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local SeasonDress = require(Shared:WaitForChild("SeasonDress")) :: any
local SEASON = (require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).SEASON
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any

local Arena = {}

local FAR, BASE, NEAR, LIVE = 5000, 520, 330, 95
local KEEP = 1.15
-- Above this (studs over the floor) only the far tier: higher than any roof in Velora, so the
-- view from a tower's top keeps the arena (the town view and claim map are far off anyway).
local TOP_Y = 2400
local LIVE_MAX, LIVE_MAX_PHONE = 16, 5
local FULL, FULL_MAX, FULL_MAX_PHONE = 75, 32, 12
local MID, MID_PHONE = 90, 55 -- (past this, the plainest fans: no hair of their own)

local PLACE = CFrame.new(A.PLACE.x, A.PLACE.y, A.PLACE.z) * CFrame.Angles(0, A.PLACE.yaw, 0)
Arena.PLACE = PLACE
local HALF_PI = math.pi / 2

local function C(hex: string): Color3
	return Color3.fromHex(hex)
end
local NAVY = C("#14213d")
local NAVY2 = C("#1c2f57")
local ORANGE = C("#ff8a00")
local WHITE = C("#f4f4f1")
local BLACK = C("#15171b")
local CONCRETE = C("#b3afa7")
local CONCRETE_DARK = C("#8b8780")
local FLOOR = C("#c9c4bb")
local WALL = C("#e7e2d8")
local CEILING = C("#2a2e35")
local STEEL = C("#8e98a3")
local STEEL_DARK = C("#3d454f")
local PANEL = C("#d5dae0")
local PANEL_DARK = C("#a9b1ba")
local GLASS = C("#8fc3e2")
local SEAT_LOW = C("#1f4aa8")
local SEAT_UP = C("#203a74")
local MAPLE = C("#d6a065")
local MAPLE2 = C("#cf9a5f")
local PAINT = C("#1d3366")
local RIM = C("#ff5a1f")
local GRANITE = C("#6d6a66")
local PLAZA = C("#bdb6aa")

local FONT = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

local T = League.TEAMS[League.HOME]
local F = SignKit.FONTS

-- ---- Pieces -------------------------------------------------------------------------------------

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end
-- A box from y0 to y1, its middle at (x, z), turned `yaw` (its +Z along yaw).
local function box(parent: Instance, x: number, z: number, y0: number, y1: number, w: number, d: number, yaw: number, color: Color3, material: Enum.Material?, collide: boolean?): Part
	return part(parent, Vector3.new(w, math.max(0.05, y1 - y0), d), CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, yaw, 0), color, material, collide)
end
-- A post standing up: a cylinder `d` across from y0 to y1.
local function post(parent: Instance, x: number, z: number, y0: number, y1: number, d: number, color: Color3, material: Enum.Material?, collide: boolean?): Part
	return part(parent, Vector3.new(y1 - y0, d, d), CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, 0, HALF_PI), color, material, collide, Enum.PartType.Cylinder)
end
-- A bar from point a to point b (any direction), `w` across.
local function bar(parent: Instance, a: Vector3, b: Vector3, w: number, color: Color3, material: Enum.Material?, round: boolean?): Part
	local L = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	if round then
		return part(parent, Vector3.new(L, w, w), cf * CFrame.Angles(0, HALF_PI, 0), color, material, false, Enum.PartType.Cylinder)
	end
	return part(parent, Vector3.new(w, w, L), cf, color, material)
end

-- A queue post at (x, z) on the floor y: a weighted base, a chrome post, its cap.
local CHROME = Color3.fromHex("#c9ced4")
local function stanchion(parent: Instance, x: number, z: number, y: number)
	post(parent, x, z, y, y + 0.1, 1.1, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
	post(parent, x, z, y + 0.1, y + 0.22, 0.5, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
	post(parent, x, z, y + 0.22, y + 3, 0.24, CHROME, Enum.Material.Metal, true)
	post(parent, x, z, y + 3, y + 3.1, 0.36, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
end
-- A queue belt from post (x0, z0) to post (x1, z1): out of its cassette on the first post's top,
-- clipped into the second's, the fabric running from post side to post side.
local function belt(parent: Instance, x0: number, z0: number, x1: number, z1: number, y: number, color: Color3)
	local a, b = Vector3.new(x0, y + 2.75, z0), Vector3.new(x1, y + 2.75, z1)
	local L = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	part(parent, Vector3.new(0.04, 0.22, L - 0.24), cf, color, Enum.Material.Fabric)
	part(parent, Vector3.new(0.4, 0.42, 0.4), CFrame.new(a), Color3.fromHex("#2b2f36"), Enum.Material.Metal)
	part(parent, Vector3.new(0.3, 0.26, 0.3), CFrame.new(b), Color3.fromHex("#2b2f36"), Enum.Material.Metal)
end
-- A ball rack: a chrome frame with two tiers of rails (the back one higher), each ball sitting
-- on its tier's two rails. `f`: the rack's middle on the floor, its long side along x.
local function ballRack(parent: Instance, f: CFrame, n: number)
	local W = n * 0.86 + 0.4
	local R = 0.39 -- a ball's radius
	local RAIL = 0.12
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local p = f * CFrame.new(c[1] * W / 2, 0, c[2] * 0.75)
		post(parent, p.X, p.Z, p.Y, p.Y + (if c[2] < 0 then 2.9 else 1.7), 0.12, CHROME, Enum.Material.Metal)
		post(parent, p.X, p.Z, p.Y, p.Y + 0.05, 0.3, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
	end
	for t, tier in { { 0.4, 1.5 }, { -0.4, 2.7 } } do
		local tz, ty = tier[1], tier[2]
		for _, e in { -0.3, 0.3 } do
			part(parent, Vector3.new(W, RAIL, RAIL), f * CFrame.new(0, ty, tz + e), CHROME, Enum.Material.Metal, false, Enum.PartType.Cylinder)
		end
		-- (Resting on two rails 0.6 apart: the ball's middle this far over theirs.)
		local up = math.sqrt((R + RAIL / 2) ^ 2 - 0.3 ^ 2)
		for q = 0, n - 1 do
			local x = -(n - 1) * 0.43 + q * 0.86
			local ball = part(parent, Vector3.one * R * 2, f * CFrame.new(x, ty + up, tz) * CFrame.Angles(0, (q + t) * 0.9, 0.4), Color3.fromHex("#e2661b"), Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)
			ball.Name = "RackBall"
		end
	end
	-- The frame's side bars joining the tiers.
	for _, e in { -1, 1 } do
		part(parent, Vector3.new(0.1, 0.1, 1.5), f * CFrame.new(e * W / 2, 1.5, 0), CHROME, Enum.Material.Metal)
		part(parent, Vector3.new(0.1, 0.1, 1.5), f * CFrame.new(e * W / 2, 2.7, 0), CHROME, Enum.Material.Metal)
	end
end

-- Words on a part's face.
local function words(p: BasePart, text: string, color: Color3, face: Enum.NormalId?, stroke: Color3?, ppu: number?, font: Font?, bg: Color3?): TextLabel
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu or 20
	g.LightInfluence = 0
	g.MaxDistance = 1200
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = if bg then 0 else 1
	if bg then
		l.BackgroundColor3 = bg
	end
	l.BorderSizePixel = 0
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.FontFace = font or FONT
	if stroke then
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = stroke
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = l
	end
	-- A clear margin round the words and their outline, the capitals in the middle (shared/SignText).
	local sideways = face == Enum.NormalId.Left or face == Enum.NormalId.Right
	local tall = face == Enum.NormalId.Top or face == Enum.NormalId.Bottom
	local fw = if sideways then p.Size.Z else p.Size.X
	local fh = if tall then p.Size.Z else p.Size.Y
	local px, py = SignText.inset(fw * g.PixelsPerStud, fh * g.PixelsPerStud, 0.1, if stroke then 3 else 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, py), UDim.new(0, py)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, px), UDim.new(0, px)
	pad.Parent = l
	SignText.centre(l)
	l.Parent = g
	g.Parent = p
	return l
end

-- Walks the outline d out from s0 to s1 in pieces (straights whole, curves every `turn`), calling
-- fn(cx, cz, len, yaw, nx, nz, k) for each: its chord's middle, length and heading (a part's +Z
-- along it), the outward normal; k counts the pieces (alternate pieces sit 0.03 apart so the
-- overlaps at the joins never flicker).
local function along(d: number, s0: number, s1: number, turn: number, fn: (number, number, number, number, number, number, number) -> ())
	local k = 0
	A.chunks(d, s0, s1, turn, function(a: number, b: number)
		local ax, az = A.at(d, a)
		local bx, bz = A.at(d, b)
		local _, _, nx, nz = A.at(d, (a + b) / 2)
		local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		k += 1
		fn((ax + bx) / 2, (az + bz) / 2, len, math.atan2(bx - ax, bz - az), nx, nz, k)
	end)
end
-- A band round the outline from d0 out to d1, y0 to y1, over s0..s1 (whole ring by default).
local function ringBand(parent: Instance, d0: number, d1: number, y0: number, y1: number, color: Color3, material: Enum.Material?, collide: boolean?, s0: number?, s1: number?, turn: number?): { Part }
	local out = {}
	local dm = (d0 + d1) / 2
	local L = A.around(dm)
	along(dm, s0 or 0, s1 or L, turn or math.rad(9), function(cx, cz, len, yaw, nx, nz, k)
		-- Long enough on the outer edge to close the gap the curve leaves (no more).
		local extra = (d1 - d0) * math.tan(math.min(math.rad(9), len / math.max(1, A.RC + dm)) / 2)
		local lift = if k % 2 == 0 then 0.03 else 0
		local p = box(parent, cx, cz, y0 + lift, y1 + lift, d1 - d0, len + extra + 0.02, yaw, color, material, collide)
		p.CFrame = p.CFrame * CFrame.new(0, 0, 0)
		table.insert(out, p)
	end)
	-- (The pieces stand across the band: width = d1 - d0 along the normal.)
	for _, p in out do
		local cf = p.CFrame
		p.CFrame = cf
	end
	return out
end

local lamps: { BasePart } = {}
local function lamp(p: BasePart): BasePart
	table.insert(lamps, p)
	return p
end

-- ---- What goes where: builders in tiers ----------------------------------------------------------

type Job = { tier: string, name: string, fn: (Model) -> () }
local JOBS: { Job } = {}
local function job(tier: string, name: string, fn: (Model) -> ())
	table.insert(JOBS, { tier = tier, name = name, fn = fn })
end

-- ---- The building from outside (far) ------------------------------------------------------------

local O = A.OUTER
local FX = A.HX + O -- the drum's front face (+x), arena space
local cx0 = FX
local DOOR0, DOOR1 = A.DOORS.z0, A.DOORS.z1
-- The +x side's middle (the doors) as a stretch of the outer ring: s round from its start.
local function doorSpan(d: number): (number, number)
	local L = A.around(d)
	local a = A.sOf(d, 100, DOOR0)
	local b = A.sOf(d, 100, DOOR1)
	return a - L, b -- (a is just short of the end: it wraps)
end

job("far", "exterior", function(m: Model)
	local L = A.around(O)
	local d0, d1 = doorSpan(O)
	-- The plinth: dark granite all round.
	ringBand(m, O - 0.4, O + 1.2, -0.6, 1.4, GRANITE, Enum.Material.Granite, true)
	-- Street level: glass all round (but the doors), set back under the panels.
	ringBand(m, O - 0.2, O + 0.4, 1.4, 15, GLASS, Enum.Material.Glass, true, d1, L + d0)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Glass then
			p.Transparency = 0.45
			p.Reflectance = 0.12
		end
	end
	-- Over the glass: a navy band with the orange LED line, then the silver panels up to the
	-- roof, then the roof's edge.
	ringBand(m, O - 0.4, O + 1.6, 15, 18.5, NAVY, Enum.Material.Metal, true)
	for _, p in ringBand(m, O + 1.62, O + 1.9, 16.1, 16.9, ORANGE, Enum.Material.Neon, false) do
		lamp(p)
	end
	ringBand(m, O - 0.4, O + 1.2, 18.5, 40, PANEL, Enum.Material.Metal, true)
	-- Its tall fins, every ~12 studs round.
	along(O + 1.6, 0, L, math.rad(9), function(cx, cz, len, yaw, nx, nz, k)
		if len > 2 then
			local n = math.max(1, math.floor(len / 12))
			for q = 0, n - 1 do
				local f = (q + 0.5) / n - 0.5
				local fx, fz = cx + math.sin(yaw) * len * f, cz + math.cos(yaw) * len * f
				-- (None across the balls on the ends or the welcome banner over the doors.)
				local clear = (math.abs(fz) > A.HZ and math.abs(fx) < 10) or (fx > A.HX and math.abs(fz) < 17)
				if not clear then
					box(m, fx + nx * 0.6, fz + nz * 0.6, 18.5, 40.5, 1.2, 0.8, yaw, PANEL_DARK, Enum.Material.Metal)
				end
			end
		end
	end)
	-- The upper LED band, the roof's edge.
	for _, p in ringBand(m, O + 1.21, O + 1.5, 33, 34.6, ORANGE, Enum.Material.Neon, false) do
		lamp(p)
	end
	ringBand(m, O - 2, O + 2.2, 40, 44, NAVY, Enum.Material.Metal, true)
	-- The roof in tiers, rising to a flat crown with a halo of light round it.
	local tiers = { { O - 2, O - 18, 44, 46.5, C("#c9ced4") }, { O - 18, O - 34, 46.5, 49.5, C("#d2d7dc") }, { O - 34, O - 50, 49.5, 52.5, C("#dbe0e4") }, { O - 50, -A.RC, 52.5, 55.5, C("#e3e7ea") } }
	for _, t in tiers do
		ringBand(m, t[2], t[1], 43, t[4], t[5], Enum.Material.Metal, true)
	end
	-- The crown: the floor's rectangle (and what the last tier leaves of its corners).
	box(m, 0, 0, 43, 55.5, (A.HX - A.RC) * 2 + 0.2, (A.HZ - A.RC) * 2 + 0.2, 0, C("#e3e7ea"), Enum.Material.Metal, true)
	box(m, 0, 0, 55.5, 56.5, (A.HX - A.RC) * 2 - 6, (A.HZ - A.RC) * 2 - 6, 0, C("#eef1f3"), Enum.Material.Metal)
	for _, p in ringBand(m, -A.RC + 2.6, -A.RC + 3.6, 55.6, 56.4, WHITE, Enum.Material.Neon, false) do
		lamp(p)
	end
	-- HOME OF THE METEORS on the back, the team's ball on the ends (the front's sign is the
	-- atrium's, below).
	box(m, -FX - 3.15, 0, 21, 31, 0.6, 64, 0, NAVY, Enum.Material.Metal)
	-- Raised channel letters on it, white faces outlined in orange on deep orange returns.
	SignKit.letters(m, SignKit.facing(Vector3.new(-FX - 3.45 - 6 * 0.12, 26, 0), Vector3.new(-1, 0, 0)), 60, 7.4, "HOME OF THE METEORS", {
		font = F.lucky, tc = WHITE, ts = ORANGE, side = C("#a84300"), layers = 6, step = 0.12,
	})
	for _, s in { -1, 1 } do
		local z = s * (A.HZ + O + 1.25)
		-- A basketball: an orange disc with its black seams.
		-- (Out in front of the panels and the roof's LED band, which it covers: faces apart, no
		-- flicker.)
		local disc = part(m, Vector3.new(0.5, 16, 16), CFrame.new(0, 27, z + s * 0.6) * CFrame.Angles(0, HALF_PI, 0), ORANGE, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		disc.Name = "Ball"
		local f = CFrame.new(0, 27, z + s * 0.9)
		box(m, 0, z + s * 0.9, 19.1, 34.9, 0.45, 0.1, 0, BLACK)
		box(m, 0, z + s * 0.9, 26.8, 27.2, 15.8, 0.1, 0, BLACK)
		for _, e in { -1, 1 } do
			-- The curved seams: short straight pieces round an arc either side.
			for q = 0, 5 do
				local a0, a1 = -0.95 + q * 0.32, -0.95 + (q + 1) * 0.32
				local p0 = f * CFrame.new(e * (11 - math.cos(a0) * 7.4), math.sin(a0) * 7.4, 0)
				local p1 = f * CFrame.new(e * (11 - math.cos(a1) * 7.4), math.sin(a1) * 7.4, 0)
				bar(m, p0.Position, p1.Position, 0.4, BLACK)
			end
		end
	end
	-- Banners down the drum either side of the front: the Meteors' stars, number and name.
	for i, b in { { 25, "7", "VEGA" }, { 50, "23", "NOVA" }, { -25, "11", "ORION" }, { -50, "3", "COMET" } } do
		local z = b[1]
		-- (On the drum's face: past its straight, round its curve.)
		local hz = A.HZ - A.RC
		local over = math.max(0, math.abs(z) - hz)
		local x = A.HX - A.RC + math.sqrt((A.RC + O) ^ 2 - over ^ 2) + 1.4
		local cloth = box(m, x, z, 19.5, 39, 0.25, 13, 0, if i % 2 == 0 then NAVY else C("#1d2f57"), Enum.Material.Fabric)
		local num = box(m, x + 0.14, z, 25.5, 36.5, 0.05, 12, 0, ORANGE)
		num.Transparency = 1
		words(num, b[2], ORANGE, Enum.NormalId.Right, WHITE, 8)
		local nm = box(m, x + 0.14, z, 20.8, 24.6, 0.05, 12, 0, WHITE)
		nm.Transparency = 1
		SignKit.label(nm, b[3], WHITE, F.lucky, C("#0a1224"), Enum.NormalId.Right)
		local _ = cloth
		box(m, x, z, 39, 39.6, 0.5, 14, 0, STEEL_DARK, Enum.Material.Metal)
		box(m, x, z, 19.1, 19.5, 0.5, 14, 0, STEEL_DARK, Enum.Material.Metal)
	end
	-- The atrium: a tall glass hall out in front of the doors, its mullions in a grid, a lit
	-- VELORA ARENA sign on its brow and the team's orange ball over it.
	local ax0, ax1 = FX - 1, FX + 12
	local az = DOOR1 + 10
	local ah = 32
	-- Its roof and brow.
	box(m, (ax0 + ax1) / 2 + 1, 0, ah, ah + 1.4, ax1 - ax0 + 2, az * 2 + 2, 0, NAVY, Enum.Material.Metal, true)
	local brow = box(m, ax1 + 1.2, 0, ah - 6, ah + 1.4, 0.8, az * 2 + 2, 0, NAVY, Enum.Material.Metal, true)
	for _, p in { box(m, ax1 + 1.65, 0, ah + 0.9, ah + 1.2, 0.1, az * 2 + 2, 0, ORANGE, Enum.Material.Neon), box(m, ax1 + 1.65, 0, ah - 5.9, ah - 5.6, 0.1, az * 2 + 2, 0, ORANGE, Enum.Material.Neon) } do
		lamp(p)
	end
	-- VELORA ARENA in raised channel letters on the brow.
	SignKit.letters(m, SignKit.facing(Vector3.new(ax1 + 1.65 + 6 * 0.12, ah - 2.35, 0), Vector3.new(1, 0, 0)), az * 2 - 4, 6, "VELORA ARENA", {
		font = F.lucky, tc = WHITE, ts = ORANGE, side = C("#a84300"), layers = 6, step = 0.12,
	})
	local _ = brow
	-- Glass walls: the front (open where the doors are) and the two sides.
	local function pane(x: number, z: number, y0: number, y1: number, w: number, d: number)
		local g = box(m, x, z, y0, y1, w, d, 0, GLASS, Enum.Material.Glass, true)
		g.Transparency = 0.5
		g.Reflectance = 0.15
	end
	pane(ax1, 0, 12.5, ah, 0.3, az * 2)
	for _, e in { -1, 1 } do
		pane(ax1, e * (DOOR1 + 5), 0, 12.5, 0.3, 10)
		pane((ax0 + ax1) / 2, e * az, 0, ah, ax1 - ax0, 0.3)
	end
	-- Mullions: uprights every ~5.5 studs, transoms every ~6.
	local nz = math.floor(az * 2 / 5.5)
	for q = 0, nz do
		local z = -az + az * 2 * q / nz
		box(m, ax1 + 0.1, z, if math.abs(z) < DOOR1 + 0.5 then 12.5 else 0, ah, 0.6, 0.45, 0, STEEL_DARK, Enum.Material.Metal, math.abs(z) >= DOOR1 + 0.5)
	end
	for y = 6.25, ah - 1, 6.25 do
		box(m, ax1 + 0.1, 0, y - 0.2, y + 0.2, 0.6, az * 2, 0, STEEL_DARK, Enum.Material.Metal)
		for _, e in { -1, 1 } do
			box(m, (ax0 + ax1) / 2, e * az, y - 0.2, y + 0.2, ax1 - ax0, 0.6, 0, STEEL_DARK, Enum.Material.Metal)
		end
	end
	-- Inside it: the lobby's lights, a hanging ball and the Meteors' banner over the doors.
	local glow = box(m, (ax0 + ax1) / 2, 0, ah - 0.4, ah - 0.1, ax1 - ax0 - 2, az * 2 - 2, 0, C("#fff3da"), Enum.Material.Neon)
	lamp(glow)
	part(m, Vector3.new(7, 7, 7), CFrame.new((ax0 + ax1) / 2, ah - 9, 0), ORANGE, Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)
	post(m, (ax0 + ax1) / 2, 0, ah - 5.5, ah - 0.4, 0.15, STEEL)
	-- (Hung on the drum's face, in front of its navy band and panels.)
	local inner = box(m, FX + 1.9, 0, 15.4, 26, 0.3, 30, 0, NAVY, Enum.Material.Fabric)
	SignKit.label(inner, "WELCOME TO METEOR COUNTRY", ORANGE, F.bangers, WHITE, Enum.NormalId.Right)
	for _, y in { 15.6, 25.8 } do
		box(m, FX + 2.07, 0, y - 0.15, y + 0.15, 0.04, 30, 0, ORANGE, Enum.Material.Fabric)
	end
	-- The doors in the front's lower glass: steel frames, the doors standing open between panes.
	local n = 8
	for q = 0, n do
		local z = DOOR0 + (DOOR1 - DOOR0) * q / n
		box(m, ax1, z, 0, 12.5, 0.8, 0.7, 0, STEEL_DARK, Enum.Material.Metal, true)
	end
	box(m, ax1, 0, 11.6, 12.5, 0.8, DOOR1 - DOOR0, 0, STEEL_DARK, Enum.Material.Metal, true)
	for q = 0, n - 1 do
		if q % 2 == 1 then
			local z = DOOR0 + (DOOR1 - DOOR0) * (q + 0.5) / n
			local g = box(m, ax1, z, 0.2, 11.6, 0.25, (DOOR1 - DOOR0) / n - 0.7, 0, GLASS, Enum.Material.Glass, true)
			g.Transparency = 0.55
		end
	end
	-- The drum's own doorway into the concourse, behind the atrium.
	local _ = cx0
	-- Steps down from the atrium's floor to the plaza's cobbles (the floor is 0.6 over them).
	box(m, ax1 + 3, 0, -0.6, -0.3, 5, az * 2, 0, GRANITE, Enum.Material.Granite, true)
	box(m, ax1 + 1.25, 0, -0.6, 0, 2.5, az * 2, 0, GRANITE, Enum.Material.Granite, true)
	-- The atrium's floor (the concourse's terrazzo carried out).
	box(m, (ax0 + ax1) / 2, 0, -1, 0, ax1 - ax0, az * 2, 0, FLOOR, Enum.Material.SmoothPlastic, true)
end)

-- ---- The plaza out front (base) -----------------------------------------------------------------

-- The plaza: from the building's front (+x) out to the block's sidewalk.
local PLAZA_X0, PLAZA_X1 = FX + 16, A.BLOCK_U - A.U + A.LOTS - 3

job("base", "plaza", function(m: Model)
	local cy = -0.6 -- the cobbles' top (the street + 0.4), in arena space
	-- The marquee: a tall double-sided video board on a granite foot by the avenue, the day's game
	-- on it (client/ArenaGame writes it).
	local mx, mz = PLAZA_X1 - 18, -62
	box(m, mx, mz, cy, cy + 3, 12, 6, 0, GRANITE, Enum.Material.Granite, true)
	for _, s in { -1, 1 } do
		post(m, mx, mz + s * 3.6, cy + 3, cy + 12, 1.6, STEEL_DARK, Enum.Material.Metal, true)
	end
	local board = box(m, mx, mz, cy + 12, cy + 30, 3, 26, 0, BLACK, Enum.Material.SmoothPlastic, true)
	board.Name = "Marquee"
	box(m, mx, mz, cy + 30, cy + 31.5, 3.6, 27, 0, NAVY, Enum.Material.Metal)
	for _, p in { box(m, mx, mz, cy + 31.5, cy + 32, 3.6, 27, 0, ORANGE, Enum.Material.Neon) } do
		lamp(p)
	end
	-- The statue: a Meteor going up for a dunk, in bronze, on a plinth in the middle of the plaza.
	local sx, sz = (PLAZA_X0 + PLAZA_X1) / 2, 42
	box(m, sx, sz, cy, cy + 1, 16, 16, 0, GRANITE, Enum.Material.Granite, true)
	box(m, sx, sz, cy + 1, cy + 6, 9, 9, 0, C("#4a4743"), Enum.Material.Granite, true)
	local plate = box(m, sx + 4.55, sz, cy + 2, cy + 5, 0.1, 7, 0, C("#b08d57"), Enum.Material.Metal)
	words(plate, "THE METEORS", C("#3b2a12"), Enum.NormalId.Right, nil, 20)
	m:SetAttribute("StatueAt", Vector3.new(sx, cy + 6, sz))
	-- Planters with trees and benches round the plaza's edge, banners on poles along the avenue.
	for _, z in { -110, -84, 84, 110 } do
		local px = PLAZA_X0 + 22
		box(m, px, z, cy, cy + 2.4, 14, 6, 0, C("#a39d94"), Enum.Material.Granite, true)
		box(m, px, z, cy + 2.4, cy + 2.5, 12.6, 4.6, 0, C("#4e3b2c"), Enum.Material.Ground)
		-- A round-headed street tree (trunk, three leafy balls).
		post(m, px, z, cy + 2.5, cy + 10, 0.9, C("#6b4a2b"), Enum.Material.Wood)
		for k = 0, 2 do
			local a = k * 2.1
			local crown = part(m, Vector3.new(6, 5.4, 6), CFrame.new(px + math.cos(a) * 1.6, cy + 11 + k * 0.8, z + math.sin(a) * 1.6), C("#4f8a33"), Enum.Material.Grass, false, Enum.PartType.Ball)
			crown.Name = "Crown"
			SeasonDress.part(crown, SEASON)
		end
		-- A bench in front of it, facing the plaza.
		box(m, px - 5, z, cy + 1.3, cy + 1.7, 2, 8, 0, C("#8a5a32"), Enum.Material.Wood)
		box(m, px - 5.9, z, cy + 1.7, cy + 3.2, 0.3, 8, 0, C("#8a5a32"), Enum.Material.Wood)
		for _, e in { -3.5, 3.5 } do
			box(m, px - 5, z + e, cy, cy + 1.3, 1.6, 0.4, 0, STEEL_DARK, Enum.Material.Metal)
		end
	end
	for k = 0, 5 do
		local z = -100 + k * 40
		if math.abs(z) > 20 then
			local px = PLAZA_X1 - 4
			post(m, px, z, cy, cy + 20, 0.6, STEEL_DARK, Enum.Material.Metal, true)
			for _, s in { -1, 1 } do
				local b = box(m, px, z + s * 1.7, cy + 11, cy + 19, 0.1, 3, 0, if k % 2 == 0 then NAVY else ORANGE, Enum.Material.Fabric)
				words(b, if k % 2 == 0 then "VELORA METEORS" else "TOWN LEAGUE", WHITE, if s > 0 then Enum.NormalId.Right else Enum.NormalId.Left, nil, 18)
			end
			box(m, px, z, cy + 10.8, cy + 11, 0.3, 7, 0, STEEL_DARK, Enum.Material.Metal)
			box(m, px, z, cy + 19, cy + 19.2, 0.3, 7, 0, STEEL_DARK, Enum.Material.Metal)
		end
	end
	-- The walk from the avenue to the doors: navy granite, the Meteors' greats in orange star
	-- plaques set into it.
	local wx0, wx1 = FX + 17, PLAZA_X1
	box(m, (wx0 + wx1) / 2, 0, cy, cy + 0.06, wx1 - wx0, 20, 0, C("#2b3550"), Enum.Material.Granite, true)
	for _, e in { -1, 1 } do
		box(m, (wx0 + wx1) / 2, e * 10.6, cy, cy + 0.08, wx1 - wx0, 1.2, 0, C("#a8a39b"), Enum.Material.Granite, true)
	end
	local greats = { "VEGA", "NOVA", "ORION", "COMET", "ATLAS", "LYRA", "RIGEL", "SOL" }
	for k, name in greats do
		local x = wx0 + 6 + (k - 1) * ((wx1 - wx0 - 12) / (#greats - 1))
		local z = if k % 2 == 0 then 4.5 else -4.5
		box(m, x, z, cy, cy + 0.1, 5.4, 5.4, 0, C("#c9a227"), Enum.Material.Metal)
		local plaque = box(m, x, z, cy + 0.1, cy + 0.12, 4.8, 4.8, 0, ORANGE, Enum.Material.SmoothPlastic)
		local l = words(plaque, `★\n{name}`, WHITE, Enum.NormalId.Top, C("#7a3d00"), 20)
		l.LineHeight = 0.85
		plaque.CFrame = plaque.CFrame * CFrame.Angles(0, -HALF_PI, 0)
	end
	-- Lamp posts round the plaza: tall, with a ring of light at the top.
	for _, c in { { FX + 30, -30 }, { FX + 30, 30 }, { FX + 62, -30 }, { FX + 62, 30 }, { -40, 150 }, { 40, 150 }, { -40, -150 }, { 40, -150 } } do
		post(m, c[1], c[2], cy, cy + 1, 1.6, GRANITE, Enum.Material.Granite, true)
		post(m, c[1], c[2], cy + 1, cy + 22, 0.7, STEEL_DARK, Enum.Material.Metal, true)
		box(m, c[1], c[2], cy + 22, cy + 22.6, 3.6, 3.6, 0, STEEL_DARK, Enum.Material.Metal)
		lamp(box(m, c[1], c[2], cy + 21.6, cy + 22, 3, 3, 0, C("#fff3da"), Enum.Material.Neon))
	end
	-- Bollards along the avenue's sidewalk (gaps to walk in by).
	for z = -150, 150, 8 do
		if math.abs(z) > 14 then
			post(m, PLAZA_X1 - 1, z, cy, cy + 2.6, 0.9, STEEL_DARK, Enum.Material.Metal, true)
			box(m, PLAZA_X1 - 1, z, cy + 2.1, cy + 2.3, 0.95, 0.95, 0, ORANGE, Enum.Material.SmoothPlastic)
		end
	end
	-- The pickup court on the +z side: a half court in the Meteors' colours, one hoop.
	do
		local zc, w, d = 139, 44, 37
		local z0 = zc - d / 2
		box(m, 0, zc, cy, cy + 0.1, w + 4, d + 4, 0, C("#2b3550"), Enum.Material.SmoothPlastic, true)
		box(m, 0, zc, cy + 0.1, cy + 0.14, w, d, 0, C("#3a6ea5"), Enum.Material.SmoothPlastic, true)
		local hz = z0 + d - 3.5 -- the backboard (the rim 1.2 in front of it, over rz)
		local function ln(x0: number, za: number, x1: number, zb: number)
			local L = math.sqrt((x1 - x0) ^ 2 + (zb - za) ^ 2)
			box(m, (x0 + x1) / 2, (za + zb) / 2, cy + 0.14, cy + 0.17, 0.25, L + 0.25, math.atan2(x1 - x0, zb - za), WHITE)
		end
		ln(-w / 2, z0, w / 2, z0)
		ln(-w / 2, z0, -w / 2, z0 + d)
		ln(w / 2, z0, w / 2, z0 + d)
		ln(-w / 2, z0 + d, w / 2, z0 + d)
		-- The key (orange), the free throw circle, the arc.
		box(m, 0, z0 + d - 8.55, cy + 0.14, cy + 0.16, 14.4, 16.9, 0, ORANGE, Enum.Material.SmoothPlastic)
		ln(-7.2, z0 + d - 17, 7.2, z0 + d - 17)
		-- The arc (6.75 m from the rim), straight down to the baseline in the corners.
		local rz = z0 + d - 4.7
		local R3, cx3 = 19.8, 19.4
		local dz3 = math.sqrt(R3 ^ 2 - cx3 ^ 2)
		local a0, a1 = math.atan2(-dz3, -cx3), math.atan2(-dz3, cx3)
		for q = 0, 19 do
			local p0, p1 = a0 + (a1 - a0) * q / 20, a0 + (a1 - a0) * (q + 1) / 20
			ln(math.cos(p0) * R3, rz + math.sin(p0) * R3, math.cos(p1) * R3, rz + math.sin(p1) * R3)
		end
		for _, e in { -1, 1 } do
			ln(e * cx3, rz - dz3, e * cx3, z0 + d)
		end
		for q = 0, 11 do
			local p0, p1 = math.pi + q * math.pi / 12, math.pi + (q + 1) * math.pi / 12
			ln(math.cos(p0) * 5.4, (z0 + d - 17) + math.sin(p0) * 5.4, math.cos(p1) * 5.4, (z0 + d - 17) + math.sin(p1) * 5.4)
		end
		-- The hoop: a padded pole, the arm, a glass board, rim and chain net.
		local px = 0
		box(m, px, hz + 4, cy, cy + 1.2, 3, 3, 0, GRANITE, Enum.Material.Concrete, true)
		post(m, px, hz + 4, cy + 1.2, cy + 13, 1, NAVY, Enum.Material.Metal, true)
		box(m, px, hz + 4, cy + 1.2, cy + 6, 1.4, 1.4, 0, ORANGE, Enum.Material.Fabric, true)
		bar(m, Vector3.new(px, cy + 12.5, hz + 4), Vector3.new(px, cy + 12.5, hz + 0.4), 0.6, NAVY, Enum.Material.Metal)
		local board = box(m, px, hz, cy + 9.5, cy + 13.4, 6, 0.25, 0, C("#dff1ff"), Enum.Material.Glass, true)
		board.Transparency = 0.45
		box(m, px, hz - 0.15, cy + 10, cy + 11.6, 2, 0.05, 0, WHITE)
		local ring = part(m, Vector3.new(0.15, 1.6, 1.6), CFrame.new(px, cy + 10, hz - 1.2) * CFrame.Angles(0, 0, HALF_PI), RIM, Enum.Material.Metal, false, Enum.PartType.Cylinder)
		ring.Name = "PickupRim"
		for q = 0, 7 do
			local a = q * math.pi / 4
			bar(m, Vector3.new(px + math.cos(a) * 0.75, cy + 10, hz - 1.2 + math.sin(a) * 0.75), Vector3.new(px + math.cos(a) * 0.45, cy + 8.6, hz - 1.2 + math.sin(a) * 0.45), 0.08, C("#c0c6cc"), Enum.Material.Metal)
		end
		-- A bench and a ball rack by the side.
		box(m, -w / 2 - 1.5, zc, cy, cy + 1.6, 1.6, 10, 0, C("#8a5a32"), Enum.Material.Wood, true)
		ballRack(m, CFrame.new(w / 2 + 1.8, cy, zc) * CFrame.Angles(0, -HALF_PI, 0), 4)
		-- Its sign on two posts, lettered both sides (the court and the plaza).
		SignKit.cabinet(m, SignKit.facing(Vector3.new(-w / 2 - 2.5 + 0.3, cy + 5.25, zc), Vector3.new(1, 0, 0)), 12, 2.5, {
			text = "PICKUP COURT", font = F.bangers, tc = WHITE, ts = NAVY, face = ORANGE, can = NAVY,
			icon = "ball", both = true, depth = 0.6,
		})
		post(m, -w / 2 - 2.5, zc - 5, cy, cy + 4, 0.3, STEEL_DARK)
		post(m, -w / 2 - 2.5, zc + 5, cy, cy + 4, 0.3, STEEL_DARK)
	end
	-- The box office: a kiosk by the doors, a lit room behind its two windows (the clerks in it:
	-- the detail pass below).
	local kx, kz = FX + 8, -46
	do
		local front = kx + 3.5
		local function wall(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, mat: Enum.Material?, solid: boolean?): Part
			return box(m, (x0 + x1) / 2, (z0 + z1) / 2, cy + y0, cy + y1, x1 - x0, z1 - z0, 0, color, mat or Enum.Material.Metal, solid)
		end
		wall(kx - 3.5, kx - 2.6, 0, 9, kz - 6, kz + 6, NAVY, nil, true)
		for _, e in { -1, 1 } do
			local z = kz + e * 5.7
			wall(kx - 2.6, front, 0, 9, z - 0.3, z + 0.3, NAVY, nil, true)
			wall(front - 0.5, front, 3.4, 6.6, kz + e * 5.2 - 0.2, kz + e * 5.2 + 0.2, NAVY)
		end
		wall(front - 0.5, front, 0, 3.4, kz - 5.4, kz + 5.4, NAVY, nil, true)
		wall(front - 0.5, front, 6.6, 9, kz - 5.4, kz + 5.4, NAVY, nil, true)
		wall(front - 0.5, front, 3.4, 6.6, kz - 1, kz + 1, NAVY, nil, true)
		-- Inside: a warm back wall with the seating plan's coloured blocks, a floor, a lit ceiling,
		-- the counter with a screen and a stack of tickets at each window.
		wall(kx - 2.6, kx - 2.4, 0, 9, kz - 5.4, kz + 5.4, C("#e9d9b4"), Enum.Material.SmoothPlastic)
		wall(kx - 2.4, front - 0.5, 0, 0.2, kz - 5.4, kz + 5.4, C("#4b4f58"), Enum.Material.SmoothPlastic)
		wall(kx - 2.4, front - 0.5, 8.4, 8.6, kz - 5.4, kz + 5.4, C("#cfd6dc"), Enum.Material.SmoothPlastic)
		lamp(wall(kx - 1.2, kx + 1.2, 8.25, 8.4, kz - 4, kz + 4, C("#fff2cc"), Enum.Material.Neon))
		wall(front - 2, front - 0.5, 3, 3.3, kz - 5.4, kz + 5.4, C("#8a5a32"), Enum.Material.Wood)
		for _, e in { -1, 1 } do
			local z = kz + e * 3
			local pane = wall(front - 0.3, front - 0.2, 3.4, 6.6, z - 2, z + 2, GLASS, Enum.Material.Glass, true)
			pane.Transparency = 0.75
			wall(front - 0.55, front + 0.5, 3.25, 3.45, z - 2.1, z + 2.1, C("#cfd6dc")) -- (the sill you pay over)
			wall(front - 1.5, front - 1.3, 3.3, 4.4, z + 0.9, z + 1.9, C("#22262d"), Enum.Material.SmoothPlastic)
			wall(front - 1.2, front - 0.8, 3.3, 3.55, z - 1.7, z - 0.9, ORANGE, Enum.Material.SmoothPlastic)
			wall(kx - 2.4, kx - 2.3, 4, 7.4, z - 1.9, z + 1.9, C("#15171c"), Enum.Material.SmoothPlastic)
			for q, col in { "#ff8a00", "#4aa3ff", "#8bd450" } do
				local y = 4.2 + (q - 1) * 1.05
				wall(kx - 2.3, kx - 2.25, y, y + 0.8, z - 0.5 - q * 0.4, z + 0.5 + q * 0.4, C(col), Enum.Material.SmoothPlastic)
			end
		end
	end
	box(m, kx, kz, cy + 9, cy + 10, 8, 13, 0, ORANGE, Enum.Material.Metal)
	SignKit.cabinet(m, SignKit.facing(Vector3.new(kx + 3.5 + 0.4, cy + 7.8, kz), Vector3.new(1, 0, 0)), 10.4, 1.7, {
		text = "BOX OFFICE", font = F.lucky, tc = WHITE, ts = NAVY, face = ORANGE, can = NAVY,
		icon = "ticket", depth = 0.4, glow = C("#fff2cc"),
	})
	-- Bike racks.
	for k = 0, 3 do
		local z = 60 + k * 3
		bar(m, Vector3.new(FX + 6, cy, z), Vector3.new(FX + 6, cy + 2.4, z), 0.25, STEEL, Enum.Material.Metal, true)
		bar(m, Vector3.new(FX + 10, cy, z), Vector3.new(FX + 10, cy + 2.4, z), 0.25, STEEL, Enum.Material.Metal, true)
		bar(m, Vector3.new(FX + 6, cy + 2.4, z), Vector3.new(FX + 10, cy + 2.4, z), 0.25, STEEL, Enum.Material.Metal, true)
	end
end)

-- ---- Inside: the floor and the court (base) ------------------------------------------------------

local HW, HL = Sim.HALF_W, Sim.HALF_L
local CT = A.COURT_TOP
local LINE = 0.17 -- a court line's width (2 in)

-- A painted line on the court from (x0, z0) to (x1, z1).
local function courtLine(m: Instance, x0: number, z0: number, x1: number, z1: number, color: Color3?, w: number?)
	local L = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	box(m, (x0 + x1) / 2, (z0 + z1) / 2, CT, CT + 0.03, w or LINE, L + (w or LINE), math.atan2(x1 - x0, z1 - z0), color or WHITE)
end
-- An arc of line round (cx, cz), radius r, from angle a0 to a1 (radians, from +x toward +z).
local function courtArc(m: Instance, cx: number, cz: number, r: number, a0: number, a1: number, n: number, color: Color3?)
	for k = 0, n - 1 do
		local p = a0 + (a1 - a0) * k / n
		local q = a0 + (a1 - a0) * (k + 1) / n
		courtLine(m, cx + math.cos(p) * r, cz + math.sin(p) * r, cx + math.cos(q) * r, cz + math.sin(q) * r, color)
	end
end

job("base", "floor", function(m: Model)
	-- The event floor and the concourse: one level, in pieces that cover the rounded outline (the
	-- same colour and stuff where they overlap, so nothing flickers).
	local ox = A.HX - A.RC
	local oz = A.HZ - A.RC
	local R = A.RC + O
	box(m, 0, 0, -1.2, 0, (ox + R) * 2, oz * 2, 0, FLOOR, Enum.Material.SmoothPlastic, true)
	box(m, 0, 0, -1.2, 0, ox * 2, (oz + R) * 2, 0, FLOOR, Enum.Material.SmoothPlastic, true)
	for _, c in { { ox, oz }, { -ox, oz }, { ox, -oz }, { -ox, -oz } } do
		part(m, Vector3.new(1.2, R * 2, R * 2), CFrame.new(c[1], -0.6, c[2]) * CFrame.Angles(0, 0, HALF_PI), FLOOR, Enum.Material.SmoothPlastic, true, Enum.PartType.Cylinder)
	end
	-- The event floor round the court: dark, so the court shines.
	box(m, 0, 0, 0, 0.12, (A.HX - 0.2) * 2, (A.HZ - 0.2) * 2 - A.RC * 0.5, 0, C("#23262c"), Enum.Material.SmoothPlastic, true)
	-- The court: maple boards (two tones in planks along it), the apron in navy.
	box(m, 0, 0, 0.12, CT, HW * 2 + 9, HL * 2 + 9, 0, NAVY, Enum.Material.SmoothPlastic, true)
	for k = -6, 5 do
		local x0 = -HW + (HW * 2) * (k + 6) / 12
		box(m, x0 + HW / 12, 0, CT - 0.02, CT + 0.005, HW / 6 + 0.01, HL * 2, 0, if k % 2 == 0 then MAPLE else MAPLE2, Enum.Material.Wood)
	end
	-- The keys (painted navy), the centre circle (orange), the lines.
	for _, s in { -1, 1 } do
		local z0 = s * HL
		local z1 = s * Sim.FT_Z
		box(m, 0, (z0 + z1) / 2, CT, CT + 0.015, Sim.LANE_HALF * 2, math.abs(z1 - z0), 0, PAINT)
		-- Lane lines and the free throw line.
		courtLine(m, -Sim.LANE_HALF, z0, -Sim.LANE_HALF, z1)
		courtLine(m, Sim.LANE_HALF, z0, Sim.LANE_HALF, z1)
		courtLine(m, -Sim.LANE_HALF, z1, Sim.LANE_HALF, z1)
		-- The free throw circle (solid on the court's side).
		courtArc(m, 0, z1, Sim.CIRCLE_R, if s > 0 then math.pi else 0, if s > 0 then 2 * math.pi else math.pi, 14)
		-- The three-point line: straight in the corners, then the arc.
		local rz = s * Sim.RIM_Z
		local cx = Sim.CORNER_X
		local dz = math.sqrt(math.max(0, Sim.THREE_R ^ 2 - cx ^ 2))
		for _, e in { -1, 1 } do
			courtLine(m, e * cx, z0, e * cx, rz - s * dz)
		end
		local a = math.atan2(-s * dz, cx)
		local b = math.atan2(-s * dz, -cx)
		if s > 0 then
			courtArc(m, 0, rz, Sim.THREE_R, b, a, 30)
		else
			courtArc(m, 0, rz, Sim.THREE_R, a, b, 30)
		end
		-- The restricted area's arc under the rim.
		courtArc(m, 0, rz, 1.22 * Sim.M, if s > 0 then math.pi else 0, if s > 0 then 2 * math.pi else math.pi, 10)
		-- Hash marks up the lane.
		for _, h in { 2.1, 3.0, 3.9 } do
			for _, e in { -1, 1 } do
				courtLine(m, e * Sim.LANE_HALF, z0 - s * h * Sim.M, e * (Sim.LANE_HALF + 0.6), z0 - s * h * Sim.M)
			end
		end
		-- The baseline's word on the apron.
		local word = box(m, 0, s * (HL + 2.3), CT, CT + 0.02, 24, 3.2, 0, NAVY)
		words(word, "METEORS", ORANGE, Enum.NormalId.Top, nil, 20)
		word.CFrame = word.CFrame * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0)
	end
	-- Sidelines, baselines, half court.
	courtLine(m, -HW, -HL, -HW, HL)
	courtLine(m, HW, -HL, HW, HL)
	courtLine(m, -HW, -HL, HW, -HL)
	courtLine(m, -HW, HL, HW, HL)
	courtLine(m, -HW, 0, HW, 0)
	local circle = part(m, Vector3.new(0.03, Sim.CIRCLE_R * 2, Sim.CIRCLE_R * 2), CFrame.new(0, CT + 0.008, 0) * CFrame.Angles(0, 0, HALF_PI), ORANGE, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	circle.Name = "CentreCircle"
	courtArc(m, 0, 0, Sim.CIRCLE_R, 0, 2 * math.pi, 24)
	-- The logo at centre court: a big M.
	local logo = box(m, 0, 0, CT, CT + 0.035, 7, 7, HALF_PI, ORANGE)
	logo.Transparency = 1
	words(logo, "M", NAVY, Enum.NormalId.Top, WHITE, 24)
	-- The sideline's words on the apron (the far side from the benches).
	local side = box(m, HW + 2.4, 0, CT, CT + 0.02, 3.2, 30, 0, NAVY)
	words(side, "VELORA", WHITE, Enum.NormalId.Top, nil, 20).Rotation = 0
end)

-- The baskets: padded stanchion behind each baseline, its arm out to the glass, the rim and net,
-- the shot clock on top.
job("base", "baskets", function(m: Model)
	for _, s in { -1, 1 } do
		local bz = s * Sim.BOARD_Z
		local baseZ = s * (HL + 6.2)
		-- The base (padded) and its column.
		box(m, 0, baseZ, 0, 3.2, 4.2, 5.2, 0, NAVY, Enum.Material.Fabric, true)
		box(m, 0, baseZ + s * 0.8, 3.2, 9.6, 2.2, 2.6, 0, NAVY, Enum.Material.Fabric, true)
		local pad = box(m, 0, baseZ - s * 2.62, 0.6, 2.8, 3.8, 0.05, 0, ORANGE)
		words(pad, "METEORS", WHITE, if s > 0 then Enum.NormalId.Front else Enum.NormalId.Back, nil, 20)
		-- The arm up and out to the board.
		bar(m, Vector3.new(0, 9.4, baseZ + s * 0.6), Vector3.new(0, 12.4, bz + s * 0.9), 0.9, STEEL_DARK, Enum.Material.Metal)
		box(m, 0, bz + s * 0.7, 9.6, 12.6, 0.6, 1.2, 0, STEEL_DARK, Enum.Material.Metal)
		-- The glass and its lines.
		-- (HoopsSim measures heights from the court's top, which sits COURT_TOP over the floor.)
		local by = A.COURT_TOP + Sim.RIM_Y + 0.15 * Sim.M + 1.55
		local glass = box(m, 0, bz, by - 1.57, by + 1.57, 5.36, 0.12, 0, C("#dff3ff"), Enum.Material.Glass)
		glass.Transparency = 0.6
		local f = 0.12
		box(m, 0, bz - s * 0.07, by + 1.5, by + 1.57, 5.36, 0.02, 0, WHITE)
		box(m, 0, bz - s * 0.07, by - 1.57, by - 1.5, 5.36, 0.02, 0, WHITE)
		box(m, 2.65, bz - s * 0.07, by - 1.57, by + 1.57, f, 0.02, 0, WHITE)
		box(m, -2.65, bz - s * 0.07, by - 1.57, by + 1.57, f, 0.02, 0, WHITE)
		-- The small square over the rim.
		local sq0, sq1 = A.COURT_TOP + Sim.RIM_Y + 0.15, A.COURT_TOP + Sim.RIM_Y + 0.15 + 0.45 * Sim.M
		box(m, 0.86, bz - s * 0.07, sq0, sq1, f, 0.02, 0, WHITE)
		box(m, -0.86, bz - s * 0.07, sq0, sq1, f, 0.02, 0, WHITE)
		box(m, 0, bz - s * 0.07, sq1 - f, sq1, 1.84, 0.02, 0, WHITE)
		box(m, 0, bz - s * 0.07, sq0, sq0 + f, 1.84, 0.02, 0, WHITE)
		-- Padding along the glass's bottom edge.
		box(m, 0, bz, by - 1.75, by - 1.57, 5.5, 0.3, 0, NAVY, Enum.Material.Fabric)
		-- The rim: a ring of short bars, the bracket to the glass.
		local rz = s * Sim.RIM_Z
		local ry = A.COURT_TOP + Sim.RIM_Y
		local r = Sim.RIM_R
		for k = 0, 13 do
			local a, b = k / 14 * 2 * math.pi, (k + 1) / 14 * 2 * math.pi
			bar(m, Vector3.new(math.cos(a) * r, ry, rz + math.sin(a) * r), Vector3.new(math.cos(b) * r, ry, rz + math.sin(b) * r), 0.09, RIM, Enum.Material.Metal, true).Name = "Rim"
		end
		-- (Named: client/ArenaGame shakes the rim when a shot rattles out and bends it on a dunk.)
		box(m, 0, (rz + bz) / 2, ry - 0.08, ry + 0.04, 0.5, math.abs(bz - rz) - r + 0.1, 0, RIM, Enum.Material.Metal).Name = "Rim"
		-- The net: white cords down and in.
		for k = 0, 11 do
			local a = k / 12 * 2 * math.pi
			local top = Vector3.new(math.cos(a) * r, ry - 0.05, rz + math.sin(a) * r)
			local b2 = a + 0.5
			local low = Vector3.new(math.cos(b2) * r * 0.6, ry - 1.3, rz + math.sin(b2) * r * 0.6)
			local cord = bar(m, top, low, 0.05, WHITE, Enum.Material.Fabric)
			cord.Name = "Net"
		end
		for _, h in { 0.45, 0.9 } do
			for k = 0, 11 do
				local a, b = k / 12 * 2 * math.pi, (k + 1) / 12 * 2 * math.pi
				local rr = r * (1 - h * 0.35)
				bar(m, Vector3.new(math.cos(a) * rr, ry - h * 1.3, rz + math.sin(a) * rr), Vector3.new(math.cos(b) * rr, ry - h * 1.3, rz + math.sin(b) * rr), 0.04, WHITE, Enum.Material.Fabric).Name = "Net"
			end
		end
		-- The shot clock on top of the glass (the game clock, client/ArenaGame).
		local sc = box(m, 0, bz, by + 1.6, by + 2.8, 2.4, 0.9, 0, BLACK, Enum.Material.SmoothPlastic)
		sc.Name = if s > 0 then "ShotClockN" else "ShotClockS"
	end
end)

-- ---- The bowl (base) -----------------------------------------------------------------------------

local LOWER, UPPER = A.LOWER, A.UPPER
local TREAD = A.TREAD

-- Row k of the lower bowl: rows 1..7 solid down to the floor (the concourse is behind them),
-- 8..LOWER a slab over the concourse.
for k = 1, LOWER do
	job("base", `lower{k}`, function(m: Model)
		local d, y = A.lowerRow(k)
		local bottom = if k <= 7 then 0 else A.CEILING
		for _, r in A.runs(d + TREAD / 2, k, false, { vom = true, team = true }) do
			ringBand(m, d, d + TREAD, bottom, y, CONCRETE, Enum.Material.Concrete, true, r[1], r[2])
		end
		-- Aisle steps: half-height steps in each aisle's gap (and the nosing lines).
		for _, g in A.GAPS do
			if g.kind == "aisle" and k <= g.rows and k > 1 then
				local dm = d + TREAD / 2
				local s = A.sOf(dm, g.x + g.nx * (dm + 1), g.z + g.nz * (dm + 1))
				local x, z, nx, nz = A.at(dm, s)
				local yaw = math.atan2(nx, nz)
				-- (The half step sits on the row below's back half, in front of this row.)
				local back = TREAD / 2 + TREAD / 4
				box(m, x - nx * back, z - nz * back, y - A.RISE, y - A.RISE / 2, g.half * 2 - 0.3, TREAD / 2, yaw, CONCRETE_DARK, Enum.Material.Concrete, true)
				-- Nosing lines along each step's front edge, just proud of its top.
				for _, e in { { TREAD / 2 - 0.15, 0 }, { TREAD - 0.15, A.RISE / 2 } } do
					box(m, x - nx * e[1], z - nz * e[1], y - e[2] + 0.005, y - e[2] + 0.055, g.half * 2 - 0.1, 0.3, yaw, C("#e9c46a"))
				end
			end
		end
	end)
end
for k = 1, UPPER do
	job("base", `upper{k}`, function(m: Model)
		local d, y = A.upperRow(k)
		ringBand(m, d, d + TREAD, y - 1.4, y, CONCRETE, Enum.Material.Concrete, true)
		if k == UPPER then
			-- Behind the top row: the wall up to the roof.
			ringBand(m, d + TREAD, O - 0.4, y - 1.4, A.ROOF - 2.05, CONCRETE_DARK, Enum.Material.Concrete, true)
		end
	end)
end

job("base", "bowlfront", function(m: Model)
	-- The wall in front of the first row, an LED ribbon on its court face (gaps at the tunnels).
	for _, r in A.runs(-0.3, 1, false, { vom = true, team = true }) do
		ringBand(m, -0.6, 0, 0, 2.9, BLACK, Enum.Material.SmoothPlastic, true, r[1], r[2])
		for _, p in ringBand(m, -0.64, -0.6, 0.5, 2.5, NAVY2, Enum.Material.Neon, false, r[1], r[2]) do
			p.Name = "Ribbon"
			lamp(p)
		end
	end
	-- The club level's face between the bowls: dark glass, the upper bowl's LED fascia over it.
	local _, top = A.lowerRow(LOWER)
	ringBand(m, LOWER * TREAD, LOWER * TREAD + 0.8, top - 0.2, top + 1.2, CONCRETE_DARK, Enum.Material.Concrete, true)
	local glass = ringBand(m, A.UP_D - 1.4, A.UP_D - 1.0, top + 1.2, A.UP_Y - 3.4, C("#1b2633"), Enum.Material.Glass, true)
	for _, g in glass do
		g.Transparency = 0.15
	end
	ringBand(m, A.UP_D - 1.4, A.UP_D, A.UP_Y - 3.4, A.UP_Y - 1.2, BLACK, Enum.Material.SmoothPlastic, true)
	for _, p in ringBand(m, A.UP_D - 1.44, A.UP_D - 1.4, A.UP_Y - 3.1, A.UP_Y - 1.5, NAVY2, Enum.Material.Neon, false) do
		p.Name = "Ribbon"
		lamp(p)
	end
	-- The walkway behind the lower bowl's top row.
	ringBand(m, LOWER * TREAD + 0.8, A.UP_D - 1.4, top - 1.2, top - 0.2, CONCRETE, Enum.Material.Concrete, true)
	-- The concourse's ceiling under the back rows and the upper bowl.
	-- (Light, with two rings of light panels along it, so the concourse is bright and open.)
	-- Low under the lower bowl's back rows; past them (under the upper bowl) it steps up, so the
	-- stands along the outer wall, their names up top, sit under it whole.
	local back = LOWER * TREAD
	local HIGH = 14.4
	ringBand(m, A.CONCOURSE_D, back, A.CEILING - 0.6, A.CEILING, C("#d9d4ca"), Enum.Material.SmoothPlastic, false)
	ringBand(m, back, O - 0.4, HIGH, HIGH + 0.6, C("#d9d4ca"), Enum.Material.SmoothPlastic, false)
	ringBand(m, back, back + 0.15, A.CEILING - 0.6, HIGH, C("#d9d4ca"), Enum.Material.SmoothPlastic, false)
	for _, p in ringBand(m, back + 0.15, back + 0.2, HIGH - 0.9, HIGH - 0.6, ORANGE, Enum.Material.Neon, false) do
		lamp(p)
	end
	for _, p in ringBand(m, A.CONCOURSE_D + 5.5, A.CONCOURSE_D + 6.5, A.CEILING - 0.66, A.CEILING - 0.6, C("#fff6e6"), Enum.Material.Neon, false) do
		lamp(p)
	end
	for _, p in ringBand(m, O - 9.5, O - 8.5, HIGH - 0.06, HIGH, C("#fff6e6"), Enum.Material.Neon, false) do
		lamp(p)
	end
	-- The concourse's inner wall (the back of row 7's mass), with the tunnels' openings.
	for _, r in A.runs(A.CONCOURSE_D, 7, false, { vom = true, team = true }) do
		ringBand(m, A.CONCOURSE_D + 0.01, A.CONCOURSE_D + 0.3, 0, A.CEILING - 0.6, WALL, Enum.Material.SmoothPlastic, true, r[1], r[2])
		-- An orange stripe along it at head height.
		ringBand(m, A.CONCOURSE_D + 0.3, A.CONCOURSE_D + 0.36, 6.2, 6.9, ORANGE, Enum.Material.SmoothPlastic, false, r[1], r[2])
	end
	-- Columns round the concourse, holding up the bowl.
	local dc = A.CONCOURSE_D + 13
	local L = A.around(dc)
	for k = 0, 23 do
		local x, z = A.at(dc, L * (k + 0.5) / 24)
		post(m, x, z, 0, A.CEILING - 0.6, 2.2, WALL, Enum.Material.SmoothPlastic, true)
	end
end)

-- The tunnels through the bowl (vomitories and the teams'): a ceiling slab over each, its sign.
job("base", "tunnels", function(m: Model)
	for _, g in A.GAPS do
		if g.kind == "vom" or g.kind == "team" then
			local yaw = math.atan2(g.nx, g.nz)
			local d1 = g.rows * TREAD
			local _, y = A.lowerRow(g.rows)
			-- Over its mouth near the court: a beam across with the section's sign.
			local mx, mz = g.x + g.nx * 1.4, g.z + g.nz * 1.4
			local beam = box(m, mx, mz, 8.4, 9.6, g.half * 2 + 1.4, 1.6, yaw, CONCRETE_DARK, Enum.Material.Concrete, true)
			if g.kind == "team" then
				words(beam, "🏀", ORANGE, Enum.NormalId.Back, nil, 10)
			end
			-- Rails along both sides of the cut, stepping up with the rows.
			for _, e in { -1, 1 } do
				local tx, tz = -g.nz * e, g.nx * e
				for k = 1, g.rows do
					local d, ry = A.lowerRow(k)
					local cx, cz = g.x + g.nx * (d + TREAD / 2) + tx * (g.half - 0.15), g.z + g.nz * (d + TREAD / 2) + tz * (g.half - 0.15)
					box(m, cx, cz, ry, ry + 2.6, 0.18, TREAD, yaw, STEEL, Enum.Material.Metal, true)
					box(m, cx, cz, ry + 2.6, ry + 2.8, 0.3, TREAD + 0.1, yaw, STEEL_DARK, Enum.Material.Metal)
				end
			end
			-- (Its floor is the event floor; the concourse is past its end.)
			local _ = d1 + y
		end
	end
end)

-- ---- The roof inside: ceiling, catwalks, lights, banners (base) ---------------------------------

job("base", "roofinside", function(m: Model)
	-- The ceiling under the roof, dark, so the lights and the jumbotron stand out.
	-- (Its underside just below the roof's, so the two never flicker.)
	box(m, 0, 0, A.ROOF - 3.06, A.ROOF - 2.6, (A.HX - A.RC) * 2 + 0.4, (A.HZ - A.RC) * 2 + 0.4, 0, CEILING, Enum.Material.SmoothPlastic)
	ringBand(m, -A.RC, O - 0.4, A.ROOF - 3.06, A.ROOF - 2.6, CEILING, Enum.Material.SmoothPlastic, false)
	-- The catwalk ring over the court and its lights pointing down.
	local cy = A.ROOF - 8
	local w, l = HW + 14, HL + 16
	for _, s in { -1, 1 } do
		box(m, s * w, 0, cy - 0.3, cy, 2.4, l * 2 + 2.4, 0, STEEL_DARK, Enum.Material.DiamondPlate)
		box(m, 0, s * l, cy - 0.3, cy, w * 2, 2.4, 0, STEEL_DARK, Enum.Material.DiamondPlate)
		for _, e in { -1, 1 } do
			box(m, s * w + e * 1.1, 0, cy, cy + 1.2, 0.15, l * 2, 0, STEEL, Enum.Material.Metal)
			box(m, 0, s * l + e * 1.1, cy, cy + 1.2, w * 2, 0.15, 0, STEEL, Enum.Material.Metal)
		end
	end
	-- Hangers up to the roof.
	for _, c in { { w, l }, { -w, l }, { w, -l }, { -w, -l }, { w, 0 }, { -w, 0 }, { 0, l }, { 0, -l } } do
		post(m, c[1], c[2], cy, A.ROOF - 2.6, 0.3, STEEL, Enum.Material.Metal)
	end
	-- The court lights: banks along the catwalks, bright faces down.
	for k = -4, 4 do
		for _, s in { -1, 1 } do
			local x, z = s * w, k * (l / 4.6)
			box(m, x, z, cy - 1.6, cy - 0.3, 2.2, 2.2, 0, BLACK, Enum.Material.Metal)
			local face = box(m, x, z, cy - 1.7, cy - 1.6, 1.8, 1.8, 0, C("#fffaf0"), Enum.Material.Neon)
			face.Name = "CourtLight"
		end
	end
	-- Lights to brighten the court (no shadows: cheap), over each half and the middle.
	for _, z in { -HL * 0.55, 0, HL * 0.55 } do
		local holder = box(m, 0, z, cy - 2, cy - 1.8, 0.2, 0.2, 0, BLACK)
		holder.Transparency = 1
		local light = Instance.new("PointLight")
		light.Range = 60
		light.Brightness = 1.2
		light.Color = C("#fff4e0")
		light.Shadows = false
		light.Parent = holder
	end
	-- Banners from the roof over the ends: the league's eight towns and the retired numbers.
	for i, team in League.TEAMS do
		local s = if i <= 4 then -1 else 1
		local k = (i - 1) % 4
		local x = -19.5 + k * 13
		local z = s * (A.HZ + 3)
		local b = box(m, x, z, A.ROOF - 13.5, A.ROOF - 5, 6.5, 0.15, 0, C(team.colour), Enum.Material.Fabric)
		words(b, team.abbr, C(team.trim), if s > 0 then Enum.NormalId.Front else Enum.NormalId.Back, nil, 16)
		post(m, x, z, A.ROOF - 5, A.ROOF - 2.6, 0.1, STEEL_DARK)
	end
	for i, n in { 12, 23, 34 } do
		local x = A.HX + 18
		local z = -20 + (i - 1) * 20
		local b = box(m, x, z, A.ROOF - 20, A.ROOF - 9, 0.15, 7, 0, NAVY, Enum.Material.Fabric)
		words(b, tostring(n), ORANGE, Enum.NormalId.Left, WHITE, 16)
		post(m, x, z, A.ROOF - 9, A.ROOF - 2.6, 0.1, STEEL_DARK)
	end
end)

-- The jumbotron: hung over centre court on four cables. Its faces are SurfaceGuis that
-- client/ArenaGame fills (named Screen*).
Arena.JUMBO = { y0 = 24, y1 = 35, w = 17, l = 25 }
job("base", "jumbotron", function(m: Model)
	local J = Arena.JUMBO
	local body = box(m, 0, 0, J.y0, J.y1, J.w, J.l, 0, BLACK, Enum.Material.Metal)
	body.Name = "Jumbotron"
	-- Its faces: a screen on each side, set in a navy frame.
	for _, f in { { "ScreenE", J.w / 2 + 0.06, 0, 0.1, J.l - 1.4, Enum.NormalId.Right }, { "ScreenW", -J.w / 2 - 0.06, 0, 0.1, J.l - 1.4, Enum.NormalId.Left }, { "ScreenN", 0, J.l / 2 + 0.06, J.w - 1.4, 0.1, Enum.NormalId.Back }, { "ScreenS", 0, -J.l / 2 - 0.06, J.w - 1.4, 0.1, Enum.NormalId.Front } } do
		local s = box(m, f[2], f[3], J.y0 + 0.7, J.y1 - 0.7, f[4], f[5], 0, C("#05070a"), Enum.Material.SmoothPlastic)
		s.Name = f[1]
		s:SetAttribute("Face", f[6].Name)
	end
	-- LED rings above and below, and the crown.
	box(m, 0, 0, J.y1, J.y1 + 2.2, J.w + 1.2, J.l + 1.2, 0, NAVY, Enum.Material.Metal)
	for _, p in { box(m, 0, 0, J.y1 + 0.6, J.y1 + 1.6, J.w + 1.26, J.l + 1.26, 0, ORANGE, Enum.Material.Neon) } do
		p.Name = "JumboRing"
		lamp(p)
	end
	box(m, 0, 0, J.y0 - 2.4, J.y0, J.w - 2, J.l - 2, 0, NAVY, Enum.Material.Metal)
	local under = box(m, 0, 0, J.y0 - 1.9, J.y0 - 0.5, J.w - 1.9, J.l - 1.9, 0, C("#05070a"), Enum.Material.SmoothPlastic)
	under.Name = "ScreenRing"
	box(m, 0, 0, J.y0 - 3.6, J.y0 - 2.4, J.w - 7, J.l - 9, 0, BLACK, Enum.Material.Metal)
	-- Cables to the roof.
	for _, c in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
		bar(m, Vector3.new(c[1] * (J.w / 2 - 1), J.y1 + 2.2, c[2] * (J.l / 2 - 1)), Vector3.new(c[1] * (J.w / 2 + 4), A.ROOF - 2.6, c[2] * (J.l / 2 + 6)), 0.15, STEEL, Enum.Material.Metal, true)
	end
end)

-- ---- Near: seats, rails ---------------------------------------------------------------------------

-- A row's seats: a cushion strip and a back strip along each run (split where each seat ends so
-- they read as seats up close: a thin dark gap every seat).
local function seatRow(m: Model, d: number, y: number, row: number, upper: boolean)
	local color = if upper then SEAT_UP else SEAT_LOW
	local dm = d + 1.1
	for _, r in A.runs(dm, row, upper) do
		ringBand(m, d + 0.5, d + 1.7, y, y + 0.45, color, Enum.Material.Fabric, false, r[1], r[2])
		ringBand(m, d + 1.7, d + 1.95, y, y + 1.6, color, Enum.Material.Fabric, false, r[1], r[2])
	end
	-- Cup-holder rail along the row in front's back (a thin dark strip, near only).
	local _ = row
end

for k = 1, LOWER do
	job("near", `seats{k}`, function(m: Model)
		local d, y = A.lowerRow(k)
		seatRow(m, d, y, k, false)
	end)
end
for k = 1, UPPER do
	job("near", `useats{k}`, function(m: Model)
		local d, y = A.upperRow(k)
		seatRow(m, d, y, k, true)
	end)
end

job("near", "rails", function(m: Model)
	-- Glass along the front of the upper bowl and the walkway's edge behind the lower bowl.
	local _, top = A.lowerRow(LOWER)
	for _, g in ringBand(m, LOWER * TREAD + 0.82, LOWER * TREAD + 0.92, top - 0.2, top + 2.2, C("#cfe8f5"), Enum.Material.Glass, false) do
		g.Transparency = 0.7
	end
	-- Handrails up the middle of every aisle.
	for _, g in A.GAPS do
		if g.kind == "aisle" then
			local d0, y0 = A.lowerRow(1)
			local d1, y1 = A.lowerRow(g.rows)
			local a = Vector3.new(g.x + g.nx * (d0 + 0.6), y0 + 2.6, g.z + g.nz * (d0 + 0.6))
			local b = Vector3.new(g.x + g.nx * (d1 + TREAD - 0.4), y1 + 2.6, g.z + g.nz * (d1 + TREAD - 0.4))
			bar(m, a, b, 0.16, STEEL, Enum.Material.Metal, true)
			for k = 1, g.rows, 3 do
				local d, y = A.lowerRow(k)
				post(m, g.x + g.nx * (d + 1.4), g.z + g.nz * (d + 1.4), y, y + 2.6 + (k - 1) * 0.02, 0.14, STEEL, Enum.Material.Metal)
			end
		end
	end
end)

-- ---- Near: the courtside (benches, the table, the seats on the floor) ---------------------------

-- The courtside chairs: two rows along the +x sideline, an aisle at half court.
local COURTSIDE_SEAT = 1.2 -- (their cushions' top: low, so seated fans' feet reach the floor)
local function courtsideSeats(): { { x: number, z: number, row: number } }
	local out = {}
	for row = 0, 1 do
		for k = -16, 16 do
			local z = k * 2
			if math.abs(z) > 3 then
				table.insert(out, { x = HW + 6 + row * 2.4, z = z, row = row })
			end
		end
	end
	return out
end

job("near", "courtside", function(m: Model)
	-- The scorer's table between the benches, its front a screen with the arena's name.
	local tx = -HW - 4.6
	local table_ = box(m, tx, 0, 0, 2.6, 2.4, 9, 0, BLACK, Enum.Material.SmoothPlastic, true)
	words(table_, "VELORA ARENA", ORANGE, Enum.NormalId.Right, nil, 20, FONT, BLACK)
	box(m, tx - 0.2, 0, 2.6, 2.75, 3, 9.4, 0, C("#3a3f47"), Enum.Material.Metal, true)
	for k = -3, 3 do
		-- Chairs behind it (officials) and their laptops.
		local z = k * 1.25
		box(m, tx - 2.6, z, 0, 1.6, 1.1, 1.1, 0, BLACK, Enum.Material.Fabric)
		box(m, tx - 3.1, z, 1.6, 3.2, 0.2, 1.1, 0, BLACK, Enum.Material.Fabric)
		box(m, tx - 0.4, z, 2.75, 2.85, 0.8, 0.6, 0, STEEL_DARK, Enum.Material.Metal)
	end
	-- The benches: a row of chairs for each team, a towel in team colours on each, a water cooler.
	for t = 1, 2 do
		local team = League.TEAMS[League.HOME]
		local z0, z1 = Sim.BENCH_Z[t][1], Sim.BENCH_Z[t][2]
		for k = 0, 7 do
			local z = z0 + (z1 - z0) * k / 7
			local x = Sim.BENCH_X - 0.6
			-- (The seat 1.4 high: client/ArenaGame's BENCH_SEAT, where a sitting player's hips go.)
			box(m, x, z, 0, 1.4, 1.3, 1.2, 0, if t == 1 then NAVY else C("#3a3f47"), Enum.Material.Fabric, true)
			box(m, x - 0.7, z, 0, 3.5, 0.25, 1.2, 0, if t == 1 then NAVY else C("#3a3f47"), Enum.Material.Fabric)
			box(m, x - 0.55, z, 2.3, 3.2, 0.06, 0.8, 0, if t == 1 then ORANGE else WHITE, Enum.Material.Fabric)
		end
		local cz = if t == 1 then z0 - 2.4 else z1 + 2.4
		post(m, Sim.BENCH_X - 0.6, cz, 0, 1.4, 1.2, if t == 1 then ORANGE else C("#2f80ed"), Enum.Material.SmoothPlastic)
		post(m, Sim.BENCH_X - 0.6, cz, 1.4, 1.6, 1.25, WHITE)
		local _ = team
	end
	-- Courtside seats along the far sideline (+x): two rows of padded chairs (fans in them: the
	-- crowd's planFans).
	for _, c in courtsideSeats() do
		box(m, c.x, c.z, 0, COURTSIDE_SEAT, 1.4, 1.5, 0, ORANGE, Enum.Material.Fabric, true)
		box(m, c.x + 0.8, c.z, 0, 3.3, 0.25, 1.5, 0, ORANGE, Enum.Material.Fabric)
	end
	-- Photographers' mats at the baselines.
	for _, s in { -1, 1 } do
		for _, e in { -1, 1 } do
			box(m, e * 9, s * (HL + 3.6), 0.12, 0.2, 7, 2, 0, C("#3a3f47"), Enum.Material.Fabric)
		end
	end
	-- The broadcast camera on its riser at half court behind the courtside seats.
	box(m, HW + 12, 0, 0, 3.4, 4, 4, 0, BLACK, Enum.Material.Metal, true)
	box(m, HW + 11.6, 0, 3.4, 5, 2.4, 1.4, 0, STEEL_DARK, Enum.Material.Metal)
	box(m, HW + 10.4, 0, 3.9, 4.7, 1, 0.8, 0, BLACK, Enum.Material.Metal)
end)

-- ---- Near: the concourse's stands ---------------------------------------------------------------

-- A stand's frame in arena space: its counter's middle on the floor, facing (fx, fz) into the
-- concourse. Returns a CFrame (its +Z into the concourse) to build in.
local function standFrame(s: any): CFrame
	return CFrame.new(s.x, 0, s.z) * CFrame.Angles(0, math.atan2(s.nx, s.nz), 0)
end
local function inFrame(m: Instance, f: CFrame, x: number, y0: number, y1: number, z: number, w: number, d: number, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = part(m, Vector3.new(w, math.max(0.05, y1 - y0), d), f * CFrame.new(x, (y0 + y1) / 2, z), color, material, collide)
	return p
end

-- A sign's frame from a stand's: (x, y, z) in it, reading out into the concourse (+z).
local function outFrame(f: CFrame, x: number, y: number, z: number): CFrame
	return f * CFrame.new(x, y, z) * CFrame.Angles(0, math.pi, 0)
end

-- Every stand's own sign: its colours, its font, the icons drawn at its ends, and the short word
-- on the blade sign hung out from its side so it reads from along the concourse.
local STAND_SIGNS: { [string]: any } = {
	dogs = { face = C("#d62828"), can = C("#ffd166"), tc = C("#ffd166"), ts = C("#3a0a0a"), font = F.bangers, icon = "dog", blade = "DOGS" },
	pizza = { face = C("#2a9d8f"), can = C("#e9c46a"), tc = WHITE, ts = C("#0d3b35"), font = F.lucky, icon = "pizza", blade = "PIZZA" },
	fries = { face = C("#ffb703"), can = C("#e63946"), tc = C("#e63946"), ts = WHITE, font = F.denk, icon = "fries", blade = "FRIES" },
	popcorn = { face = C("#c1121f"), can = C("#fdf0d5"), tc = C("#fdf0d5"), ts = C("#5a0008"), font = F.fredoka, icon = "popcorn", blade = "POPCORN" },
	nachos = { face = C("#264653"), can = C("#f4a261"), tc = C("#f4a261"), ts = C("#0f1f26"), font = F.marker, icon = "nachos", blade = "NACHOS" },
	icecream = { face = C("#ff8fab"), can = C("#a2d2ff"), tc = WHITE, ts = C("#8a2b4a"), font = F.fredoka, icon = "cone", blade = "SCOOPS" },
	drinks = { face = C("#0077b6"), can = C("#90e0ef"), tc = WHITE, ts = C("#023e58"), font = F.gotham, icon = "cup", blade = "DRINKS" },
	snackbar = { face = NAVY, can = C("#6b4226"), tc = ORANGE, ts = C("#0a0f1e"), font = F.lucky, iconL = "cup", iconR = "dog", blade = "BAR" },
	store = { face = ORANGE, can = NAVY, tc = WHITE, ts = NAVY, font = F.lucky, iconL = "jersey", iconR = "ball", blade = "STORE" },
	restrooms = { face = C("#1d3557"), can = C("#cfd6dc"), tc = WHITE, ts = C("#0b1726"), font = F.gotham, iconL = "man", iconR = "woman", blade = "RESTROOMS", bladeIcon = "both" },
}

-- A stand's name sign on its soffit (y0..y1 in its frame, front at z) and its blade sign out
-- from its side wall's front, both lit.
local function standSign(m: Instance, f: CFrame, s: any, w: number, y0: number, y1: number, z: number, wallZ: number)
	local st = STAND_SIGNS[s.id]
	local h = y1 - y0
	SignKit.cabinet(m, outFrame(f, 0, (y0 + y1) / 2, z), w, h, {
		text = s.name, font = st.font, tc = st.tc, ts = st.ts, face = st.face, can = st.can,
		icon = st.icon, iconL = st.iconL, iconR = st.iconR, round = true, glow = C("#fff2cc"),
	})
	-- The blade: out from the stand's left side wall (seen from the concourse), reading along it.
	local bw, bh, reach = 6.4, 2.3, 0.7
	local x = s.w / 2 - 0.3
	local zc = wallZ + reach + bw / 2
	-- (Its +x runs back to the wall: the stand's -z.)
	local bcf = f * CFrame.fromMatrix(Vector3.new(x, 8.4, zc), Vector3.new(0, 0, -1), Vector3.new(0, 1, 0))
	SignKit.blade(m, bcf, bw, bh, reach, {
		text = st.blade, font = st.font, tc = st.tc, ts = st.ts, face = st.face, can = st.can,
		iconL = st.bladeIcon or st.icon or st.iconL,
	})
end

local FOOD_COLOURS = {
	dogs = { "#d62828", "#ffd166" },
	pizza = { "#2a9d8f", "#e9c46a" },
	fries = { "#e63946", "#ffb703" },
	popcorn = { "#c1121f", "#fdf0d5" },
	nachos = { "#f4a261", "#264653" },
	icecream = { "#ff8fab", "#a2d2ff" },
	drinks = { "#0077b6", "#90e0ef" },
}

-- A food stand: a counter with a stainless top, the kitchen behind it (its own machine), the menu
-- boards and its name up top, a light strip.
local function foodStand(m: Instance, s: any)
	local f = standFrame(s)
	local w = s.w
	local cols = FOOD_COLOURS[s.id] or { "#ff8a00", "#14213d" }
	local c1, c2 = C(cols[1]), C(cols[2])
	-- Back wall, side walls, soffit with the name.
	inFrame(m, f, 0, 0, 13.5, -5.6, w - 0.04, 0.6, WALL, Enum.Material.SmoothPlastic, true)
	for _, e in { -1, 1 } do
		inFrame(m, f, e * (w / 2 - 0.3), 0, 13.5, -3, 0.6, 5.8, c2, Enum.Material.SmoothPlastic, true)
	end
	inFrame(m, f, 0, 10.6, 13.5, -0.2, w - 0.04, 1, c2, Enum.Material.SmoothPlastic, true)
	standSign(m, f, s, w - 1.4, 10.9, 13.2, 0.3 + 0.5, -0.1)
	-- The counter: a front panel in the stand's colour, stainless top, a sneeze guard.
	inFrame(m, f, 0, 0, 3.4, -0.3, w - 1.2, 1.4, c1, Enum.Material.SmoothPlastic, true)
	inFrame(m, f, 0, 3.4, 3.6, -0.3, w - 1, 1.8, C("#cfd6dc"), Enum.Material.Metal, true)
	local guard = inFrame(m, f, 0, 4.6, 6.2, -0.9, w - 2, 0.1, C("#e6f4ff"), Enum.Material.Glass)
	guard.Transparency = 0.7
	-- The menu boards on the back wall (lit), what's on offer.
	local st = STAND_SIGNS[s.id]
	SignKit.menu(m, outFrame(f, 0, 8.3, -5.25), w - 3, 3.4, s.name, s.menu, { band = st.face, tag = st.can, font = st.font })
	-- The kitchen: its own machine on a back counter.
	inFrame(m, f, 0, 0, 3.2, -4.4, w - 2, 1.8, C("#cfd6dc"), Enum.Material.Metal, true)
	local id = s.id
	if id == "popcorn" then
		-- A popcorn cart: glass box on red legs, full of popcorn.
		for _, x in { -w / 4, w / 4 } do
			inFrame(m, f, x, 3.2, 3.6, -4.4, 3, 2, C("#c1121f"), Enum.Material.SmoothPlastic)
			local glass = inFrame(m, f, x, 3.6, 6.0, -4.4, 3, 2, C("#fff7e0"), Enum.Material.Glass)
			glass.Transparency = 0.55
			inFrame(m, f, x, 3.6, 5.2, -4.4, 2.7, 1.7, C("#fff1b8"), Enum.Material.Sand)
			inFrame(m, f, x, 6.0, 6.45, -4.4, 3.2, 2.2, C("#c1121f"), Enum.Material.SmoothPlastic)
		end
	elseif id == "dogs" then
		-- A roller grill of hot dogs.
		for q = 0, 6 do
			local p = part(m, Vector3.new(2.6, 0.35, 0.35), f * CFrame.new(-2 + q * 0.6 - 1, 3.5, -4.2) * CFrame.Angles(0, HALF_PI, 0), C("#b5532a"), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
			p.CFrame = f * CFrame.new(-3.2 + q * 0.55, 3.45, -4.2) * CFrame.Angles(0, HALF_PI, 0)
		end
		inFrame(m, f, w / 4, 3.2, 5.6, -4.4, 3, 1.6, C("#cfd6dc"), Enum.Material.Metal)
	elseif id == "pizza" then
		-- A deck oven, a pizza on a stand.
		-- (Kept under the menu board: its top at 6.4.)
		inFrame(m, f, -w / 4, 3.2, 6.4, -4.6, 5, 1.8, C("#7a2e16"), Enum.Material.Brick)
		inFrame(m, f, -w / 4, 4.1, 5.3, -3.65, 3.4, 0.1, C("#ff7b00"), Enum.Material.Neon)
		local pz = part(m, Vector3.new(0.2, 2.4, 2.4), f * CFrame.new(w / 4, 3.4, -4.2) * CFrame.Angles(0, 0, HALF_PI), C("#f6bd60"), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		pz.Name = "Pizza"
	elseif id == "drinks" or id == "icecream" then
		-- Drink fountains: a tall dispenser with its taps and lit panel.
		for _, x in { -w / 4, w / 4 } do
			inFrame(m, f, x, 3.2, 6.4, -4.6, 3.2, 1.6, C("#e5e5e5"), Enum.Material.Metal)
			lamp(inFrame(m, f, x, 5.0, 6.1, -3.78, 2.8, 0.06, cols and c2 or WHITE, Enum.Material.Neon))
			for q = -1, 1 do
				inFrame(m, f, x + q * 0.8, 4.4, 5, -3.7, 0.3, 0.3, C("#333333"), Enum.Material.Metal)
			end
		end
	elseif id == "fries" or id == "nachos" then
		-- Fryers with their baskets, a warmer under a heat lamp.
		for q = -1, 1 do
			inFrame(m, f, q * 2.4, 3.2, 3.9, -4.4, 2, 1.6, C("#8a8f96"), Enum.Material.Metal)
			inFrame(m, f, q * 2.4, 3.9, 4.6, -4.4, 1.6, 1.2, C("#b0b5bb"), Enum.Material.Metal)
		end
		-- The heat lamp over the fryers (under the menu board, not across it).
		inFrame(m, f, 0, 6.0, 6.3, -4.0, w - 4, 0.8, STEEL_DARK, Enum.Material.Metal)
		lamp(inFrame(m, f, 0, 5.9, 6.0, -4.0, w - 4.4, 0.5, C("#ff9b4a"), Enum.Material.Neon))
	end
	-- Cups, boxes and napkins on the counter.
	for q = -2, 2 do
		local p = part(m, Vector3.new(0.9, 0.55, 0.55), f * CFrame.new(q * 1.4, 4.05, -0.6) * CFrame.Angles(0, 0, HALF_PI), if q % 2 == 0 then c1 else WHITE, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		p.Name = "Cup"
	end
end

-- The Sixth Man snack bar: a long bar with stools, high tables, TVs over the bar.
local function snackBar(m: Instance, s: any)
	local f = standFrame(s)
	local w = s.w
	inFrame(m, f, 0, 0, 13.5, -6, w, 0.6, C("#3b2a20"), Enum.Material.Wood, true)
	inFrame(m, f, 0, 10.4, 13.5, -0.4, w, 1, C("#3b2a20"), Enum.Material.Wood, true)
	standSign(m, f, s, w * 0.62, 10.7, 13.2, 0.1 + 0.5, 0)
	for _, e in { -1, 1 } do
		inFrame(m, f, e * (w / 2 - 0.3), 0, 13.5, -3, 0.6, 6, C("#3b2a20"), Enum.Material.Wood, true)
	end
	-- The bar: wood front, a long top.
	inFrame(m, f, 0, 0, 3.8, -1.2, w - 2, 1.4, C("#6b4226"), Enum.Material.Wood, true)
	inFrame(m, f, 0, 3.8, 4.1, -1.0, w - 1.6, 2.2, C("#2b2b2b"), Enum.Material.Granite, true)
	-- Shelves of cups and the soda taps behind it, lit.
	for _, y in { 5.5, 7.5 } do
		inFrame(m, f, 0, y, y + 0.2, -5.4, w - 4, 1, C("#8a5a32"), Enum.Material.Wood)
		for q = 0, math.floor((w - 6) / 1.4) do
			local x = -(w - 6) / 2 + q * 1.4
			local p = part(m, Vector3.new(0.8, 0.5, 0.5), f * CFrame.new(x, y + 0.6, -5.4) * CFrame.Angles(0, 0, HALF_PI), if q % 3 == 0 then ORANGE elseif q % 3 == 1 then C("#2f80ed") else WHITE, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
			p.Name = "Cup"
		end
	end
	lamp(inFrame(m, f, 0, 9.2, 9.4, -5.6, w - 4, 0.2, C("#ffd59e"), Enum.Material.Neon))
	inFrame(m, f, 0, 3.8, 5.2, -4.6, w - 6, 1.4, C("#d9d9d9"), Enum.Material.Metal)
	-- TVs over the bar (client/ArenaGame shows the game on them: named BarTV).
	for _, x in { -w / 4, w / 4 } do
		inFrame(m, f, x, 9.6, 9.9, -2.6, 0.3, 0.3, BLACK, Enum.Material.Metal)
		local tv = inFrame(m, f, x, 7.2, 9.6, -2.6, 4.2, 0.3, BLACK, Enum.Material.SmoothPlastic)
		tv.Name = "BarTV"
		tv:SetAttribute("Face", "Back")
	end
	-- Stools along the bar.
	for q = 0, math.floor((w - 4) / 2.6) do
		local x = -(w - 4) / 2 + q * 2.6
		local c = f * CFrame.new(x, 0, 1.2)
		post(m, c.X, c.Z, 0, 2.8, 0.35, STEEL_DARK, Enum.Material.Metal)
		part(m, Vector3.new(0.4, 1.4, 1.4), CFrame.new(c.X, 3, c.Z) * CFrame.Angles(0, 0, HALF_PI), C("#b23a48"), Enum.Material.Fabric, false, Enum.PartType.Cylinder)
	end
	-- High tables out front.
	for _, x in { -w / 3, 0, w / 3 } do
		local c = f * CFrame.new(x, 0, 7)
		post(m, c.X, c.Z, 0, 3.9, 0.4, STEEL_DARK, Enum.Material.Metal, true)
		part(m, Vector3.new(0.25, 3, 3), CFrame.new(c.X, 4, c.Z) * CFrame.Angles(0, 0, HALF_PI), C("#2b2b2b"), Enum.Material.Granite, true, Enum.PartType.Cylinder)
	end
end

-- The team store: racks of jerseys, a ball cage, the counter.
local function teamStore(m: Instance, s: any)
	local f = standFrame(s)
	local w = s.w
	inFrame(m, f, 0, 0, 13.5, -6, w, 0.6, NAVY, Enum.Material.SmoothPlastic, true)
	inFrame(m, f, 0, 10.4, 13.5, -0.4, w, 1, NAVY, Enum.Material.SmoothPlastic, true)
	standSign(m, f, s, w - 2, 10.7, 13.2, 0.1 + 0.5, 0)
	for _, e in { -1, 1 } do
		inFrame(m, f, e * (w / 2 - 0.3), 0, 13.5, -3, 0.6, 6, NAVY, Enum.Material.SmoothPlastic, true)
	end
	-- Jerseys hung on the back wall (the home navy, the white road one), numbers on them.
	for q = 0, 5 do
		local x = -w / 2 + 3 + q * ((w - 6) / 5)
		local j = inFrame(m, f, x, 5.4, 8.6, -5.6, 2.6, 0.2, if q % 2 == 0 then NAVY else WHITE, Enum.Material.Fabric)
		words(j, tostring(T.roster[q + 1].num), if q % 2 == 0 then ORANGE else NAVY, Enum.NormalId.Back, nil, 20)
		inFrame(m, f, x, 8.6, 8.8, -5.6, 2.8, 0.3, STEEL, Enum.Material.Metal)
	end
	-- A rack of basketballs (back tier toward the wall).
	ballRack(m, f * CFrame.new(-w / 4, 0, -2.4), 4)
	-- The counter.
	inFrame(m, f, w / 4, 0, 3.4, -1, w / 2 - 2, 1.4, WHITE, Enum.Material.SmoothPlastic, true)
	inFrame(m, f, w / 4, 3.4, 3.6, -1, w / 2 - 1.6, 1.6, NAVY, Enum.Material.SmoothPlastic, true)
	-- Caps on a stand.
	for q = 0, 3 do
		part(m, Vector3.new(0.9, 0.5, 0.9), f * CFrame.new(w / 4 - 1.5 + q, 3.9, -1), if q % 2 == 0 then NAVY else ORANGE, Enum.Material.Fabric, false, Enum.PartType.Ball)
	end
end

local function restrooms(m: Instance, s: any)
	local f = standFrame(s)
	local w = s.w
	local TILE = C("#dfe7ec")
	inFrame(m, f, 0, 0, 13.5, -1, w, 0.6, TILE, Enum.Material.SmoothPlastic, true)
	-- Tiles up to shoulder height (a band of the team's navy on top), a lit header with the word.
	inFrame(m, f, 0, 0, 5.4, -0.66, w - 0.2, 0.08, C("#eef3f6"), Enum.Material.Slate)
	inFrame(m, f, 0, 5.4, 5.8, -0.64, w - 0.2, 0.1, NAVY2, Enum.Material.SmoothPlastic)
	standSign(m, f, s, w - 2, 10.8, 12.9, -0.7 + 0.45, -0.7)
	for i, e in { -1, 1 } do
		local x = e * w / 4
		-- The door in its steel frame, a push plate and a kick plate.
		inFrame(m, f, x, 0, 8.3, -0.6, 5.6, 0.16, STEEL_DARK, Enum.Material.Metal)
		inFrame(m, f, x, 0, 8, -0.5, 5, 0.12, C("#6f7f8c"), Enum.Material.Metal)
		inFrame(m, f, x + e * -1.7, 3.6, 4.8, -0.43, 0.5, 0.04, STEEL, Enum.Material.Metal)
		inFrame(m, f, x, 0, 0.9, -0.43, 4.6, 0.04, STEEL, Enum.Material.Metal)
		-- Its sign over the door: the figure and the word on a lit plate.
		SignKit.cabinet(m, outFrame(f, x, 9.6, -0.7 + 0.3), 4.6, 1.5, {
			text = if i == 1 then "MEN" else "WOMEN", font = F.gotham, tc = WHITE, ts = C("#0b1726"),
			face = C("#1d3557"), can = C("#cfd6dc"), iconL = if i == 1 then "man" else "woman", depth = 0.3,
		})
	end
	-- The water fountain between: a steel basin on a bracket, its spout, a bottle filler over it.
	inFrame(m, f, 0, 2.7, 3.4, -0.2, 2.6, 1.2, C("#c9d1d8"), Enum.Material.Metal, true)
	inFrame(m, f, 0, 3.4, 3.45, -0.2, 2.2, 0.9, C("#9aa5ae"), Enum.Material.Metal)
	inFrame(m, f, 0, 1.4, 2.7, -0.55, 0.6, 0.4, STEEL_DARK, Enum.Material.Metal)
	inFrame(m, f, 0.5, 3.45, 3.75, -0.3, 0.12, 0.3, STEEL, Enum.Material.Metal)
	inFrame(m, f, 0, 4.2, 6.4, -0.52, 1.6, 0.3, C("#cfd6dc"), Enum.Material.Metal)
	lamp(inFrame(m, f, 0, 5.6, 6.1, -0.36, 1, 0.04, C("#7fd3ff"), Enum.Material.Neon))
end

for _, s in A.STANDS do
	job("near", `stand:{s.id}`, function(m: Model)
		if s.kind == "food" then
			foodStand(m, s)
		elseif s.kind == "bar" then
			snackBar(m, s)
		elseif s.kind == "store" then
			teamStore(m, s)
		else
			restrooms(m, s)
		end
	end)
end

-- TVs round the concourse (the game on them: client/ArenaGame), bins, signs to the sections.
job("near", "concourse", function(m: Model)
	local dc = A.CONCOURSE_D + 0.35
	local L = A.around(dc)
	for k = 0, 15 do
		local s = L * (k + 0.25) / 16
		local x, z, nx, nz = A.at(dc, s)
		if A.gapAt(x - nx * 1, z - nz * 1, 1) == nil then
			local yaw = math.atan2(nx, nz)
			local tv = box(m, x + nx * 0.25, z + nz * 0.25, 7.2, 9.4, 3.8, 0.3, yaw + math.pi, BLACK, Enum.Material.SmoothPlastic)
			tv.Name = "ConcourseTV"
			tv:SetAttribute("Face", "Back")
		end
	end
	-- Bins by the columns.
	local dcol = A.CONCOURSE_D + 13
	local L2 = A.around(dcol)
	for k = 0, 23, 3 do
		local x, z, nx, nz = A.at(dcol, L2 * (k + 0.5) / 24)
		post(m, x + nx * 2, z + nz * 2, 0, 2.6, 1.6, C("#2b5f3a"), Enum.Material.SmoothPlastic, true)
	end
	-- Lit section signs over every tunnel's concourse end.
	for i, g in A.GAPS do
		if g.kind == "vom" then
			local dd = A.CONCOURSE_D + 0.4
			local yaw = math.atan2(g.nx, g.nz)
			local x, z = g.x + g.nx * dd, g.z + g.nz * dd
			-- (Facing out into the concourse: the way the tunnel's opening looks.)
			local cf = CFrame.new(x, A.CEILING - 1.7, z) * CFrame.Angles(0, yaw + math.pi, 0)
			SignKit.cabinet(m, cf, 7.4, 1.9, {
				text = `SECTION {100 + i}`, font = F.lucky, tc = WHITE, ts = NAVY, face = NAVY2, can = ORANGE,
				iconL = "ball", depth = 0.45, glow = C("#fff2cc"),
			})
			-- (Up into the ceiling's underside, 0.6 under its top.)
			SignKit.hang(m, cf, 7.4, 1.9, 1.7 - 0.55, STEEL_DARK)
		end
	end
end)

-- ---- Detail pass (Kegan 2026-12-15: "detail pass everything") ------------------------------------

-- Figure sizes and an arm's turn, for TownLife poses (the statue here, the live fans below).
local K = TownLife._K :: number
local LEG = TownLife.LEG :: number
local SIT = TownLife.SIT_HIP :: number
local function arm(roll: number, pitch: number): CFrame
	return CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

-- The statue on the plaza's plinth: a Meteor in bronze going up for a dunk, the ball over his head,
-- a bronze comet's tail under him holding him up.
job("base", "statue", function(m: Model)
	local cy = -0.6
	local sx, sz = (PLAZA_X0 + PLAZA_X1) / 2, 42
	local top = cy + 6
	local BRONZE = C("#8c6a3f")
	local p = TownLife.person("arenaStatue", "", { 0, 0 })
	p.type = "walker"
	p.look.top = "tee"
	p.look.shorts = true
	p.look.hair = "buzz"
	p.look.body, p.look.keep, p.look.plain, p.look.skirt = "blocky", true, true, nil -- (cast in bronze as built)
	local fig = TownLife.figure(p, m, 2.6)
	local Kf = fig.k
	-- In the air: feet 2.2 over the plinth, facing the avenue (+x), knees up, both hands up.
	local base = CFrame.new(sx, top + 2.2, sz) * CFrame.Angles(0, HALF_PI, 0)
	local pose = {
		hip = LEG,
		lean = -0.12,
		twist = 0,
		nod = -0.35,
		look = 0,
		legs = { { -0.7, 1.2 }, { -0.25, 0.7 } },
		arms = { arm(-0.12, -2.85), arm(0.12, -2.95) },
	}
	local list, cfs = {}, {}
	local bones = TownLife.pose(fig, base, pose, nil, list, cfs)
	for i, q in list do
		q.CFrame = cfs[i]
	end
	for _, d in fig.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = BRONZE
			d.Material = Enum.Material.Metal
			d.Reflectance = 0.05
		elseif d:IsA("Decal") then
			d.Color3 = C("#b98f5a") -- (his face, cast too)
		end
	end
	-- The ball between his hands.
	local h1 = (bones[8] * CFrame.new(0, -0.205 * Kf, 0.004 * Kf)).Position
	local h2 = (bones[9] * CFrame.new(0, -0.205 * Kf, 0.004 * Kf)).Position
	part(m, Vector3.one * 1.5, CFrame.new((h1 + h2) / 2 + Vector3.new(0, 0.55, 0)), BRONZE, Enum.Material.Metal, false, Enum.PartType.Ball)
	-- The comet's tail: a twisting column of bronze swirls from the plinth up to his hips.
	local hip = bones[1].Position
	local foot = Vector3.new(sx - 1.2, top, sz)
	for q = 0, 5 do
		local a, b = q / 6, (q + 1) / 6
		local function at(f: number): Vector3
			local w = (1 - f) * 0.9
			return foot:Lerp(hip - Vector3.new(0, 0.6, 0), f) + Vector3.new(math.cos(f * 7) * w, 0, math.sin(f * 7) * w)
		end
		bar(m, at(a), at(b), 1.3 - a * 0.7, BRONZE, Enum.Material.Metal, true)
	end
	part(m, Vector3.new(0.5, 3.2, 3.2), CFrame.new(foot + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, HALF_PI), BRONZE, Enum.Material.Metal, false, Enum.PartType.Cylinder)
	-- Spot lamps at the plinth's corners, aimed up at him.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local lx, lz = sx + c[1] * 6.6, sz + c[2] * 6.6
		box(m, lx, lz, cy + 1, cy + 1.6, 1, 1, 0, STEEL_DARK, Enum.Material.Metal)
		lamp(box(m, lx, lz, cy + 1.6, cy + 1.7, 0.8, 0.8, 0, C("#fff3da"), Enum.Material.Neon))
	end
end)

job("base", "plazadetail", function(m: Model)
	local cy = -0.6
	-- The league's flags along the walk of fame: the eight towns' colours on tall poles.
	local wx0, wx1 = FX + 17, PLAZA_X1
	for i, team in League.TEAMS do
		local side = if i % 2 == 0 then 1 else -1
		local k = (i - 1) // 2
		local x = wx0 + 6 + k * ((wx1 - wx0 - 20) / 3)
		local z = side * 13
		post(m, x, z, cy, cy + 0.6, 1.6, GRANITE, Enum.Material.Granite, true)
		post(m, x, z, cy + 0.6, cy + 20, 0.4, C("#d9dde1"), Enum.Material.Metal, true)
		part(m, Vector3.one * 0.8, CFrame.new(x, cy + 20.3, z), C("#c9a227"), Enum.Material.Metal, false, Enum.PartType.Ball)
		box(m, x + 3.3, z, cy + 15, cy + 19.4, 6.2, 0.1, 0, C(team.colour), Enum.Material.Fabric)
		box(m, x + 3.3, z, cy + 14.96, cy + 15.5, 6.24, 0.12, 0, C(team.trim), Enum.Material.Fabric)
		box(m, x + 0.75, z, cy + 15.5, cy + 19.43, 0.5, 0.12, 0, C(team.trim), Enum.Material.Fabric)
		-- The team's name big in its trim colour, its town under it, both sides.
		local dark = C(team.colour):Lerp(Color3.new(0, 0, 0), 0.55)
		local nm = box(m, x + 3.55, z, cy + 16.85, cy + 19.2, 5.3, 0.16, 0, C(team.colour))
		nm.Transparency = 1
		local tw = box(m, x + 3.55, z, cy + 15.6, cy + 16.85, 5.3, 0.16, 0, C(team.colour))
		tw.Transparency = 1
		for _, f in { Enum.NormalId.Front, Enum.NormalId.Back } do
			SignKit.label(nm, string.upper(team.name), C(team.trim), F.lucky, dark, f)
			SignKit.label(tw, string.upper(team.town), WHITE, F.body, dark, f)
		end
		box(m, x + 0.2, z, cy + 15, cy + 19.4, 0.3, 0.3, 0, STEEL, Enum.Material.Metal)
	end
	-- Flower beds either side of the walk by the atrium: a granite kerb, soil, clipped shrubs and
	-- flowers in the team's colours and white.
	local FLOWERS = { ORANGE, WHITE, C("#ffcf33"), C("#e8590c") }
	for _, e in { -1, 1 } do
		local bx, bz = FX + 24, e * 21
		box(m, bx, bz, cy, cy + 1.6, 22, 6, 0, C("#a39d94"), Enum.Material.Granite, true)
		box(m, bx, bz, cy + 1.6, cy + 1.7, 20.8, 4.8, 0, C("#4e3b2c"), Enum.Material.Ground)
		for q = 0, 4 do
			local x = bx - 8 + q * 4
			local shrub = part(m, Vector3.new(3, 2.4, 3), CFrame.new(x, cy + 2.6, bz + e * 0.6), C("#3f7a2c"), Enum.Material.Grass, false, Enum.PartType.Ball)
			shrub.Name = "Shrub"
			SeasonDress.part(shrub, SEASON)
			for f = 0, 2 do
				local fx = x + 1.3 + f * 0.6
				local fz = bz - e * (1.4 - f * 0.4)
				local flower = part(m, Vector3.one * 0.7, CFrame.new(fx, cy + 2.05, fz), FLOWERS[(q + f) % #FLOWERS + 1], Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)
				flower.Name = "Flower"
				SeasonDress.part(flower, SEASON)
			end
		end
	end
	-- The box office's queue: posts with navy belts between them, a lane up to each window.
	local kx, kz = FX + 8, -46
	-- Its two clerks, standing at their windows.
	for i, wz in { kz - 3, kz + 3 } do
		local p = TownLife.person(`arenaClerk{i}`, "", { 0, 0 })
		p.type = "walker"
		p.look.top = "tee"
		p.look.shorts = false
		p.colors.shirt = "#ff8a00"
		local fig = TownLife.figure(p, m)
		local list, cfs = {}, {}
		TownLife.pose(fig, CFrame.new(kx + 0.5, cy + 0.2, wz) * CFrame.Angles(0, HALF_PI, 0), {
			hip = LEG, lean = 0, twist = 0, nod = 0.1, look = 0,
			legs = { { 0, 0 }, { 0, 0 } },
			arms = { arm(0.12, -0.9), arm(-0.12, -0.9) },
		}, nil, list, cfs)
		for q, bp in list do
			bp.CFrame = cfs[q]
		end
	end
	for _, wz in { kz - 3, kz + 3 } do
		for _, e in { -1.4, 1.4 } do
			local z = wz + e
			for q = 0, 2 do
				local x = kx + 5.5 + q * 3.5
				stanchion(m, x, z, cy)
				if q > 0 then
					belt(m, x - 3.5, z, x, z, cy, NAVY)
				end
			end
		end
	end
	-- Bins (rubbish and recycling) by the plaza's benches.
	for _, z in { -110, -84, 84, 110 } do
		local bx = PLAZA_X0 + 17
		for i, col in { C("#2b3550"), C("#2f7d4a") } do
			local bz = z + 5.6 + (i - 1) * 1.6
			post(m, bx, bz, cy, cy + 2.8, 1.3, col, Enum.Material.Metal, true)
			post(m, bx, bz, cy + 2.8, cy + 3, 1.4, STEEL_DARK, Enum.Material.Metal)
		end
	end
	-- A hot dog cart by the statue: striped umbrella, steel cart, its wheels.
	do
		local hx, hz = PLAZA_X0 + 26, 64
		box(m, hx, hz, cy + 1.2, cy + 4, 7, 3.4, 0, C("#d9dde1"), Enum.Material.Metal, true)
		box(m, hx, hz, cy + 4, cy + 4.2, 7.4, 3.8, 0, C("#c0c6cc"), Enum.Material.Metal)
		SignKit.cabinet(m, SignKit.facing(Vector3.new(hx, cy + 2.6, hz + 1.7 + 0.25), Vector3.new(0, 0, 1)), 6.2, 1.8, {
			text = "METEOR DOGS", font = F.bangers, tc = C("#ffd166"), ts = C("#3a0a0a"), face = C("#d62828"), can = C("#ffd166"),
			icon = "dog", depth = 0.25,
		})
		for _, e in { -2.6, 2.6 } do
			part(m, Vector3.new(0.4, 2.2, 2.2), CFrame.new(hx + e, cy + 1.1, hz + 1.8) * CFrame.Angles(0, HALF_PI, 0), BLACK, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		end
		post(m, hx, hz, cy + 4.2, cy + 10, 0.25, STEEL, Enum.Material.Metal)
		for q = 0, 7 do
			local a = q * math.pi / 4
			local tip = Vector3.new(hx + math.cos(a) * 4.4, cy + 8.8, hz + math.sin(a) * 4.4)
			local w = bar(m, Vector3.new(hx, cy + 10.2, hz), tip, 0.12, if q % 2 == 0 then C("#d62828") else C("#ffd166"), Enum.Material.Fabric)
			w.Size = Vector3.new(3.4, 0.12, w.Size.Z)
		end
		-- Buns and a mustard bottle on top.
		box(m, hx - 2, hz, cy + 4.2, cy + 4.6, 1.6, 1, 0, C("#e0a458"), Enum.Material.SmoothPlastic)
		post(m, hx + 2.4, hz - 0.8, cy + 4.2, cy + 5.2, 0.4, C("#ffd400"), Enum.Material.SmoothPlastic)
	end
	-- The team store's pop-up tent: an orange canopy over a table of folded jerseys and a rack.
	do
		local tx, tz = PLAZA_X0 + 43, -98
		local W, D = 10, 10
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			post(m, tx + c[1] * W / 2, tz + c[2] * D / 2, cy, cy + 8, 0.3, STEEL, Enum.Material.Metal, true)
		end
		box(m, tx, tz, cy + 8, cy + 8.4, W + 0.4, D + 0.4, 0, ORANGE, Enum.Material.Fabric)
		-- Its roof steps up to a peak in three tiers.
		box(m, tx, tz, cy + 8.4, cy + 8.9, W * 0.7, D * 0.7, 0, ORANGE, Enum.Material.Fabric)
		box(m, tx, tz, cy + 8.9, cy + 9.3, W * 0.4, D * 0.4, 0, ORANGE, Enum.Material.Fabric)
		box(m, tx, tz, cy + 9.3, cy + 9.6, W * 0.15, D * 0.15, 0, NAVY, Enum.Material.Fabric)
		local valance = box(m, tx + W / 2 + 0.22, tz, cy + 7, cy + 8.4, 0.06, D + 0.4, 0, NAVY, Enum.Material.Fabric)
		SignKit.label(valance, "METEORS GEAR", WHITE, F.bangers, ORANGE, Enum.NormalId.Right)
		box(m, tx + 2, tz, cy + 2.8, cy + 3, 2.6, 7, 0, WHITE, Enum.Material.SmoothPlastic, true)
		for _, e in { -3, 3 } do
			box(m, tx + 2, tz + e, cy, cy + 2.8, 2.4, 0.3, 0, STEEL_DARK, Enum.Material.Metal)
		end
		for q = 0, 5 do
			box(m, tx + 2, tz - 2.9 + q * 1.15, cy + 3, cy + 3.35, 1.8, 1, 0, if q % 2 == 0 then NAVY else ORANGE, Enum.Material.Fabric)
		end
		-- The rack: jerseys on hangers along a rail.
		box(m, tx - 2.5, tz, cy + 6, cy + 6.15, 0.15, 8, 0, STEEL, Enum.Material.Metal)
		for _, e in { -4, 4 } do
			post(m, tx - 2.5, tz + e, cy, cy + 6.1, 0.2, STEEL, Enum.Material.Metal)
		end
		for q = 0, 5 do
			local z = tz - 3.1 + q * 1.24
			local j = box(m, tx - 2.5, z, cy + 3.6, cy + 5.9, 0.15, 1.9, HALF_PI, if q % 3 == 2 then WHITE else (if q % 2 == 0 then NAVY else ORANGE), Enum.Material.Fabric)
			j.CFrame = CFrame.new(tx - 2.5, cy + 4.75, z) * CFrame.Angles(0, HALF_PI, 0)
		end
	end
	-- The arena's map board by the walk: a lit panel on two posts.
	do
		local mx, mz = FX + 22, -34
		for _, e in { -2.6, 2.6 } do
			post(m, mx, mz + e, cy, cy + 8, 0.35, STEEL_DARK, Enum.Material.Metal, true)
		end
		box(m, mx, mz, cy + 2.4, cy + 7.6, 0.5, 5.6, 0, NAVY, Enum.Material.Metal, true)
		local face = box(m, mx + 0.27, mz, cy + 2.7, cy + 6.6, 0.04, 5, 0, C("#e9edf2"))
		lamp(face)
		-- The map on it: the bowl, the court, the doors (the stands as dots).
		local layer = 0
		local function onMap(u: number, v: number, w: number, d: number, col: Color3)
			layer += 1
			-- (Each layer 0.015 proud of the last: no two faces in one plane.)
			box(m, mx + 0.29 + layer * 0.015, mz + v, cy + 4.65 + u - d / 2, cy + 4.65 + u + d / 2, 0.01, w, 0, col)
		end
		onMap(0, 0, 3.4, 2.2, NAVY2)
		onMap(0, 0, 1.9, 1.1, MAPLE)
		onMap(0, 1.75, 0.5, 0.5, ORANGE)
		onMap(0, -1.75, 0.5, 0.5, ORANGE)
		onMap(-1.25, 0, 1, 0.25, ORANGE)
		local title = box(m, mx + 0.29, mz, cy + 6.65, cy + 7.5, 0.02, 5, 0, ORANGE)
		SignKit.label(title, "ARENA MAP", WHITE, F.lucky, NAVY, Enum.NormalId.Right)
		-- You are here: a red pin under the doors, toward this side.
		local pin = CFrame.new(mx + 0.4, cy + 4.65 - 1.75, mz - 0.9)
		part(m, Vector3.new(0.06, 0.42, 0.42), pin, WHITE, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		part(m, Vector3.new(0.08, 0.28, 0.28), pin * CFrame.new(0.02, 0, 0), C("#e53935"), Enum.Material.Neon, false, Enum.PartType.Cylinder)
	end
	-- The pickup court's chain-link fence (open on the plaza's side), a mural on its back.
	do
		local zc, d = 139, 37
		local zb = zc + d / 2 + 3.5
		local zf = zc - d / 2 + 9
		local FENCE = C("#9aa3ab")
		local function mesh(x: number, z: number, w: number, dd: number)
			local g = box(m, x, z, cy, cy + 10, w, dd, 0, FENCE, Enum.Material.DiamondPlate, true)
			g.Transparency = 0.72
		end
		mesh(0, zb, 52, 0.12)
		for _, e in { -1, 1 } do
			mesh(e * 26, (zb + zf) / 2, 0.12, zb - zf)
			box(m, e * 26, (zb + zf) / 2, cy + 9.8, cy + 10.2, 0.3, zb - zf, 0, STEEL, Enum.Material.Metal)
			for q = 0, 4 do
				post(m, e * 26, zf + (zb - zf) * q / 4, cy, cy + 10.3, 0.35, STEEL, Enum.Material.Metal, true)
			end
		end
		box(m, 0, zb, cy + 9.8, cy + 10.2, 52, 0.3, 0, STEEL, Enum.Material.Metal)
		for q = 0, 6 do
			post(m, -26 + 52 * q / 6, zb, cy, cy + 10.3, 0.35, STEEL, Enum.Material.Metal, true)
		end
		-- The mural: VELORA HOOPS over an orange-and-navy sunburst, either side of the hoop.
		for _, e in { -1, 1 } do
			local x = e * 15
			box(m, x, zb - 0.12, cy + 2, cy + 8, 14, 0.08, 0, NAVY)
			box(m, x, zb - 0.17, cy + 2, cy + 3.4, 14, 0.04, 0, ORANGE)
			for q = 0, 3 do
				local ray = box(m, x + e * 3.5, zb - 0.16, cy + 2.5, cy + 9, 0.7, 0.04, 0, NAVY2)
				ray.CFrame = CFrame.new(x + e * 3.5, cy + 5.5, zb - 0.16) * CFrame.Angles(0, 0, (q - 1.5) * 0.45)
				ray.Size = Vector3.new(0.7, 5, 0.04)
			end
			local wd = box(m, x - e * 1.5, zb - 0.2, cy + 3.8, cy + 7.4, 10, 0.04, 0, NAVY)
			wd.Transparency = 1
			words(wd, if e > 0 then "VELORA" else "HOOPS", ORANGE, Enum.NormalId.Front, WHITE, 18)
		end
	end
end)

-- The roof: plant on the crown (air handlers with their fans), lightning rods round its edge.
job("far", "rooftop", function(m: Model)
	local y = 56.5
	for _, c in { { -8, -24 }, { 8, -24 }, { -8, 24 }, { 8, 24 } } do
		box(m, c[1], c[2], y, y + 3.2, 6, 9, 0, C("#c3c8cd"), Enum.Material.Metal)
		box(m, c[1], c[2], y + 3.2, y + 3.4, 6.2, 9.2, 0, C("#a9b0b7"), Enum.Material.Metal)
		for _, e in { -2.2, 2.2 } do
			post(m, c[1], c[2] + e, y + 3.4, y + 4, 3.4, STEEL_DARK, Enum.Material.Metal)
			post(m, c[1], c[2] + e, y + 4, y + 4.1, 2.6, BLACK, Enum.Material.Metal)
		end
		-- Louvres down its side.
		for q = 0, 3 do
			box(m, c[1] + 3.05, c[2], y + 0.5 + q * 0.6, y + 0.8 + q * 0.6, 0.12, 7, 0, STEEL_DARK, Enum.Material.Metal)
		end
	end
	-- Ducts between the units.
	for _, e in { -1, 1 } do
		box(m, 0, e * 24, y + 0.5, y + 2, 9.7, 1.5, 0, C("#b5bbc1"), Enum.Material.Metal)
	end
	for _, c in { { -16, -38 }, { 16, -38 }, { -16, 38 }, { 16, 38 }, { -16, 0 }, { 16, 0 } } do
		post(m, c[1], c[2], y, y + 5, 0.2, STEEL, Enum.Material.Metal)
	end
end)

-- Up in the roof: steel trusses across the bowl, speaker clusters off the catwalk's corners, the
-- Meteors' championship banners.
job("base", "rafters", function(m: Model)
	local yt, yb = A.ROOF - 3.2, A.ROOF - 6.6
	local span = A.HX + O - 3
	for _, z in { -42, -26, -10, 10, 26, 42 } do
		box(m, 0, z, yt - 0.5, yt, span * 2, 0.6, 0, STEEL_DARK, Enum.Material.Metal)
		box(m, 0, z, yb, yb + 0.5, span * 2 - 8, 0.6, 0, STEEL_DARK, Enum.Material.Metal)
		local n = 10
		for q = 0, n - 1 do
			local x0 = -(span - 4) + (span - 4) * 2 * q / n
			local x1 = -(span - 4) + (span - 4) * 2 * (q + 1) / n
			local up = q % 2 == 0
			bar(m, Vector3.new(x0, if up then yb + 0.25 else yt - 0.25, z), Vector3.new(x1, if up then yt - 0.25 else yb + 0.25, z), 0.35, STEEL, Enum.Material.Metal)
		end
	end
	local cy = A.ROOF - 8
	local w, l = HW + 14, HL + 16
	for _, c in { { w, l }, { -w, l }, { w, -l }, { -w, -l } } do
		local sx, sz = c[1] * 0.92, c[2] * 0.95
		post(m, sx, sz, cy - 1.8, cy - 0.3, 0.15, STEEL)
		box(m, sx, sz, cy - 6.4, cy - 1.8, 2.6, 2.6, 0, BLACK, Enum.Material.SmoothPlastic)
		box(m, sx, sz, cy - 5.9, cy - 2.3, 2.66, 2.66, 0, C("#22262c"), Enum.Material.Fabric)
	end
	for i, txt in { "TOWN LEAGUE CHAMPIONS", "TOWN LEAGUE FINALISTS" } do
		local x = -(A.HX + 18)
		local z = -11 + (i - 1) * 22
		local b = box(m, x, z, A.ROOF - 21, A.ROOF - 9, 0.15, 7.5, 0, NAVY, Enum.Material.Fabric)
		box(m, x, z, A.ROOF - 21.04, A.ROOF - 20.2, 0.19, 7.54, 0, ORANGE, Enum.Material.Fabric)
		local l2 = words(b, `★\n{txt}`, WHITE, Enum.NormalId.Right, ORANGE, 16)
		l2.LineHeight = 0.9
		post(m, x, z, A.ROOF - 9, A.ROOF - 2.6, 0.1, STEEL_DARK)
	end
end)

-- The concourse close up: a navy dado along the bowl's wall, the floor's orange and navy inlay,
-- padded column wraps, the Meteors' player murals, hanging signs, queue lanes at the stands and
-- high tables to eat at.
job("near", "concoursedetail", function(m: Model)
	local CD = A.CONCOURSE_D
	for _, r in A.runs(CD, 7, false, { vom = true, team = true }) do
		ringBand(m, CD + 0.3, CD + 0.42, 0, 3, NAVY2, Enum.Material.SmoothPlastic, false, r[1], r[2])
		ringBand(m, CD + 0.3, CD + 0.48, 3, 3.25, ORANGE, Enum.Material.SmoothPlastic, false, r[1], r[2])
	end
	ringBand(m, CD + 8, CD + 8.5, 0, 0.02, ORANGE, Enum.Material.SmoothPlastic, false)
	ringBand(m, CD + 9, CD + 9.5, 0, 0.02, NAVY2, Enum.Material.SmoothPlastic, false)
	-- Column wraps.
	local dcol = CD + 13
	local Lc = A.around(dcol)
	for k = 0, 23 do
		local x, z = A.at(dcol, Lc * (k + 0.5) / 24)
		post(m, x, z, 0, 3.4, 2.6, NAVY, Enum.Material.Fabric)
		post(m, x, z, 3.4, 3.7, 2.7, ORANGE, Enum.Material.SmoothPlastic)
	end
	-- The murals: each great's number and name on a big panel on the wall (between the TVs).
	local dw = CD + 0.45
	local Lw = A.around(dw)
	local greats = { { "7", "VEGA" }, { "23", "NOVA" }, { "11", "ORION" }, { "3", "COMET" }, { "32", "ATLAS" }, { "5", "LYRA" }, { "21", "RIGEL" }, { "1", "SOL" } }
	local g = 0
	for k = 0, 15 do
		local s = Lw * (k + 0.75) / 16
		local x, z, nx, nz = A.at(dw, s)
		local ok = true
		for _, ds in { -5, 0, 5 } do
			local px, pz, qx, qz = A.at(dw, s + ds)
			if A.gapAt(px - qx, pz - qz, 1) ~= nil then
				ok = false
			end
		end
		if ok and k % 2 == 0 then
			g += 1
			local who = greats[(g - 1) % #greats + 1]
			local yaw = math.atan2(nx, nz)
			box(m, x + nx * 0.1, z + nz * 0.1, 3.5, 9.6, 9, 0.2, yaw, NAVY, Enum.Material.SmoothPlastic)
			box(m, x + nx * 0.22, z + nz * 0.22, 3.5, 4.4, 9, 0.05, yaw, ORANGE, Enum.Material.SmoothPlastic)
			-- A slanting streak (the comet) behind the number.
			local streak = box(m, x + nx * 0.2, z + nz * 0.2, 5, 9, 1.1, 0.04, yaw, NAVY2, Enum.Material.SmoothPlastic)
			streak.CFrame = CFrame.new(x + nx * 0.2, 6.8, z + nz * 0.2) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, 0.6)
			streak.Size = Vector3.new(1.1, 7, 0.04)
			local num = box(m, x + nx * 0.25, z + nz * 0.25, 4.6, 8.4, 5, 0.03, yaw, NAVY)
			num.Transparency = 1
			words(num, who[1], ORANGE, Enum.NormalId.Back, WHITE, 16)
			local name = box(m, x + nx * 0.25, z + nz * 0.25, 8.4, 9.4, 7, 0.03, yaw, NAVY)
			name.Transparency = 1
			words(name, who[2], WHITE, Enum.NormalId.Back, nil, 20)
			local tag = box(m, x + nx * 0.25, z + nz * 0.25, 3.55, 4.35, 8, 0.03, yaw, ORANGE)
			tag.Transparency = 1
			words(tag, "METEORS GREATS", NAVY, Enum.NormalId.Back, nil, 20)
		end
	end
	-- Hanging signs across the concourse: each face names the next place ahead of the people
	-- walking toward it (the store, the bar, the restrooms, the way out) with an arrow on.
	local dm = CD + 6.5
	local Lm = A.around(dm)
	local DEST = {}
	for _, st in A.STANDS do
		if st.kind ~= "food" then
			local name = if st.kind == "bar" then "SIXTH MAN BAR" elseif st.kind == "store" then "TEAM STORE" else "RESTROOMS"
			local icon = if st.kind == "bar" then "cup" elseif st.kind == "store" then "jersey" else "both"
			table.insert(DEST, { name = name, icon = icon, s = A.sOf(dm, st.x, st.z) })
		end
	end
	table.insert(DEST, { name = "EXIT TO PLAZA", icon = "ball", s = A.sOf(dm, 1000, 0) })
	for k = 1, 6 do
		local sk = Lm * (k - 0.5) / 6
		local x, z, _, _, tx, tz = A.at(dm, sk)
		local y = A.CEILING - 2.35
		for _, dir in { 1, -1 } do
			local best, bd = nil, math.huge
			for _, d in DEST do
				local ahead = ((d.s - sk) * dir) % Lm
				if ahead > 6 and ahead < bd then
					best, bd = d, ahead
				end
			end
			-- (Read by people walking `dir` round: it looks back at them.)
			local look = Vector3.new(-tx * dir, 0, -tz * dir)
			local cf = SignKit.facing(Vector3.new(x, y, z) + look * 0.35, look)
			SignKit.cabinet(m, cf, 8.4, 1.7, {
				text = best.name, font = F.lucky, tc = WHITE, ts = NAVY, face = NAVY2, can = ORANGE,
				iconL = "up", iconR = best.icon, depth = 0.35,
			})
			if dir == 1 then
				SignKit.hang(m, cf, 8.4, 1.7, A.CEILING - 0.55 - y, STEEL_DARK)
			end
		end
	end
	-- Queue lanes up to each food stand's counter.
	for _, s in A.STANDS do
		if FOOD_COLOURS[s.id] then
			local f = standFrame(s)
			for _, e in { -2.6, 2.6 } do
				local p0, p1 = f * CFrame.new(e, 0, 2.6), f * CFrame.new(e, 0, 7.4)
				stanchion(m, p0.X, p0.Z, 0)
				stanchion(m, p1.X, p1.Z, 0)
				belt(m, p1.X, p1.Z, p0.X, p0.Z, 0, C(FOOD_COLOURS[s.id][1]))
			end
		end
	end
	-- High tables with stools, out past the columns where there's no stand.
	local dt = CD + 19
	local Lt = A.around(dt)
	for k = 0, 23 do
		local x, z = A.at(dt, Lt * (k + 0.5) / 24)
		local clear = true
		for _, s in A.STANDS do
			if math.sqrt((x - s.x) ^ 2 + (z - s.z) ^ 2) < s.w / 2 + 6 then
				clear = false
			end
		end
		if clear then
			post(m, x, z, 0, 0.15, 1.8, STEEL_DARK, Enum.Material.Metal, true)
			post(m, x, z, 0, 3.6, 0.35, STEEL_DARK, Enum.Material.Metal, true)
			post(m, x, z, 3.6, 3.8, 3, C("#2b2f36"), Enum.Material.SmoothPlastic, true)
			for _, a in { 0.4, 2.5, 4.6 } do
				local sx, sz = x + math.cos(a + k) * 2.4, z + math.sin(a + k) * 2.4
				post(m, sx, sz, 0, 2.6, 0.22, STEEL, Enum.Material.Metal, true)
				post(m, sx, sz, 2.6, 2.85, 1.3, ORANGE, Enum.Material.SmoothPlastic, true)
			end
		end
	end
end)

-- ---- The fans ------------------------------------------------------------------------------------

local SKIN = { "#8d5524", "#c68642", "#e0ac69", "#f1c27d", "#ffdbac", "#5c3a21", "#a5714a" }
local HAIR = { "#1b1b1b", "#2b1d14", "#4a3020", "#6b4a2b", "#a0743b", "#d9b26a", "#8e8e8e" }
local PANTS = { "#2b3a55", "#1f1f1f", "#4a4a4a", "#3d5a80", "#6b5b4b" }
local CASUAL = { "#e53935", "#43a047", "#fdd835", "#8e24aa", "#00acc1", "#f06292", "#9e9e9e", "#795548" }

local function h01(k: number, salt: number): number
	local n = bit32.bxor(k * 73856093 % 4294967296, salt * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- The away fans' corner: the -x, +z corner's sections (where the away bench is).
local function awaySide(x: number, z: number): boolean
	return x < -10 and z > 30
end

type Fan = { seat: any, shirt: Color3, skin: Color3, hair: Color3, pants: Color3, cap: Color3?, away: boolean, sit: CFrame, up: CFrame, k: number, back: number }
type Segment = { fans: { Fan }, x: number, z: number, s: number, away: boolean, state: string, model: Model?, figs: { any }?, plain: { { BasePart } }?, up: boolean, d: number }
local SEGMENTS: { Segment } = {}

local function planFans()
	local run: { any } = {}
	local function flush()
		if #run == 0 then
			return
		end
		local fans: { Fan } = {}
		local sx, sz = 0, 0
		local away = false
		for _, st in run do
			local away_ = awaySide(st.x, st.z)
			away = away or away_
			local k = st.k
			local r = h01(k, 1)
			local shirt
			if away_ then
				shirt = if r < 0.7 then "@away" else CASUAL[math.floor(h01(k, 2) * #CASUAL) + 1]
			else
				shirt = if r < 0.42 then T.colour elseif r < 0.62 then T.trim elseif r < 0.72 then "#ffffff" else CASUAL[math.floor(h01(k, 2) * #CASUAL) + 1]
			end
			-- Facing the court: -n. A seated fan's base sits on the cushion; on their feet, in front.
			local yaw = math.atan2(-st.nx, -st.nz)
			local at = Vector3.new(st.x, st.y, st.z)
			table.insert(fans, {
				seat = st,
				shirt = if shirt == "@away" then WHITE else C(shirt),
				skin = C(SKIN[math.floor(h01(k, 3) * #SKIN) + 1]),
				hair = C(HAIR[math.floor(h01(k, 4) * #HAIR) + 1]),
				pants = C(PANTS[math.floor(h01(k, 5) * #PANTS) + 1]),
				cap = if h01(k, 6) < 0.22 then (if away_ then C("#888888") else (if h01(k, 7) < 0.5 then ORANGE else NAVY)) else nil,
				away = away_,
				sit = CFrame.new(at) * CFrame.Angles(0, yaw, 0),
				up = CFrame.new(Vector3.new(st.x - st.nx * 0.5, st.stand or st.y - 0.5, st.z - st.nz * 0.5)) * CFrame.Angles(0, yaw, 0),
				k = k,
				-- (A townsperson's hips this far toward the court from the seat's middle: back
				-- against the bowl's seat backs; forward of a courtside chair's tall back.)
				back = st.back or -0.25,
			})
			sx += st.x
			sz += st.z
		end
		table.insert(SEGMENTS, { fans = fans, x = sx / #run, z = sz / #run, s = math.atan2(sz, sx), away = away, state = "none", up = false, d = math.huge })
		run = {}
	end
	local last: any = nil
	-- The bowl's seats, then the courtside chairs (standing, those fans stand on the floor).
	local seats = table.clone(A.seats())
	for i, c in courtsideSeats() do
		table.insert(seats, { x = c.x - 0.1, y = COURTSIDE_SEAT, z = c.z, nx = 1, nz = 0, row = 100 + c.row, upper = false, open = false, k = 50000 + i, stand = 0.12, back = 0.36 })
	end
	for _, st in seats do
		if st.open then
			flush()
			last = nil
			continue
		end
		if last and (last.row ~= st.row or last.upper ~= st.upper or (Vector3.new(last.x, 0, last.z) - Vector3.new(st.x, 0, st.z)).Magnitude > A.SEAT * 1.6 or #run >= 12) then
			flush()
		end
		table.insert(run, st)
		last = st
	end
	flush()
end

-- How full the bowl is at `into` seconds into the clock's day (0..1): filling through the warm-ups,
-- full from tip-off, emptying after the final.
local gameEnd = League.DAY -- (client/ArenaGame sets this once it knows the day's game)
function Arena.setGameEnd(t: number)
	gameEnd = t
end
local function fill(into: number): number
	if into < League.TIP then
		return 0.35 + 0.55 * math.clamp(into / League.TIP, 0, 1)
	end
	if into < gameEnd + 25 then
		return 0.9
	end
	return math.max(0.18, 0.9 - (into - gameEnd - 25) / 90 * 0.72)
end
Arena.fill = fill

-- Who's in a seat right now (on phones, every other one of them).
local function present(f: Fan, level: number, phone: boolean): boolean
	if phone and f.k % 2 == 0 then
		return false
	end
	return h01(f.k, 9) < level
end

-- A fan as a few plain parts (past the live townspeople): their shirt, a head with its hair (or
-- cap) over the top and back of it, so faces read toward the court, and near the camera their lap
-- too (their legs when they're on their feet). Each part's size and place in the fan's own frame
-- (+z toward the court, y up from the seat's cushion), seated or standing: one layout for building
-- and for standing them up, so nothing floats.
local PLAIN_LEGS = 4
-- tier: "full" (near: arms, lap or legs, hair), "plain" (shirt, head, hair), "far" (shirt, head).
local function plainLayout(up: boolean, tier: string): { { any } }
	local full = tier == "full"
	-- Seated the body sits back on the cushion; standing it's in front of the seat (Fan.up drops
	-- 0.5 there) on its legs, or far off half risen (the row in front hides legs).
	local legs = if up and full then 2.0 else 0
	local y0 = if up then (if full then legs else 1.1) else 0.05
	local z = if up then 0 else 0.15
	local bw = if full then 1.1 else 1.4 -- (near, the arms are their own)
	local out = {
		{ Vector3.new(bw, 1.6, 0.8), CFrame.new(0, y0 + 0.8, z) },
		{ Vector3.new(0.84, 0.84, 0.84), CFrame.new(0, y0 + 2.0, z + 0.04) },
		{ Vector3.new(0.89, 0.89, 0.89), CFrame.new(0, y0 + 2.1, z - 0.05) },
	}
	if tier == "far" then
		out[3] = nil -- (the head's own colour leans toward the hair instead)
	end
	if full then
		if up then
			table.insert(out, { Vector3.new(1.05, legs, 0.7), CFrame.new(0, legs / 2, 0) })
		else
			table.insert(out, { Vector3.new(1.1, 0.5, 1.15), CFrame.new(0, 0.25, z + 0.85) })
		end
		-- The arms: down at their sides (hands on the lap when seated), raised when cheering.
		for _, s in { -1, 1 } do
			if up then
				table.insert(out, { Vector3.new(0.36, 1.45, 0.42), CFrame.new(s * 0.72, y0 + 1.45, z) * CFrame.Angles(0, 0, s * (math.pi - 0.35)) * CFrame.new(0, -0.62, 0) })
			else
				table.insert(out, { Vector3.new(0.36, 1.45, 0.42), CFrame.new(s * 0.77, y0 + 0.88, z + 0.12) * CFrame.Angles(0.25, 0, 0) })
			end
		end
	end
	return out
end
local function plainFan(m: Instance, f: Fan, tier: string): { BasePart }
	local out = {}
	local lay = plainLayout(false, tier)
	local cf = f.sit
	local head = if tier == "far" then f.skin:Lerp(f.cap or f.hair, 0.45) else f.skin
	local colours = { f.shirt, head, f.cap or f.hair, f.pants, f.shirt, f.shirt }
	for i, l in lay do
		local p = part(m, l[1], cf * l[2], colours[i], nil, false, if i == 2 or i == 3 then Enum.PartType.Ball else nil)
		table.insert(out, p)
	end
	return out
end

-- A pose for the live townspeople (client/TownLife figures), as client/Raceway's crowd.
local function fanPose(kind: string, t: number, k: number): any
	local ph = t + k * 1.7
	local legs = { { 0, 0 }, { 0, 0 } }
	local hip, nod, look = LEG, 0, math.sin(t * 0.4 + k) * 0.25
	local arms = { arm(-0.08, 0.05), arm(0.08, 0.05) }
	local elbows = { 0.12, 0.12 }
	if kind == "cheer" then
		elbows = { 0.3 + math.sin(ph * 7 + 1) * 0.2, 0.3 + math.sin(ph * 7 + 1) * 0.2 }
		local pump = math.sin(ph * 7) * 0.25
		hip = LEG + math.max(0, math.sin(ph * 7)) * 0.03
		arms = { arm(-2.55 - pump, -0.2), arm(2.55 + pump, -0.2) }
		nod = -0.25
	elseif kind == "fist" then
		elbows = { 0.2, 0.55 + math.sin(ph * 6 + 1) * 0.4 }
		arms = { arm(-0.1, 0.05), arm(2.35 + math.sin(ph * 6) * 0.35, -0.5) }
		nod = -0.15
	elseif kind == "clap" then
		elbows = { 0.45, 0.45 }
		local c = 0.32 + math.sin(ph * 9) * 0.14
		arms = { arm(c, -1.15), arm(-c, -1.15) }
	elseif kind == "sit" or kind == "sitclap" or kind == "sitwave" then
		hip = SIT
		legs = { { -math.pi / 2, math.pi / 2 }, { -math.pi / 2, math.pi / 2 } }
		if kind == "sitclap" then
			elbows = { 0.45, 0.45 }
			local c = 0.32 + math.sin(ph * 9) * 0.14
			arms = { arm(c, -1.1), arm(-c, -1.1) }
		elseif kind == "sitwave" then
			arms = { arm(-2.4 - math.sin(ph * 4) * 0.3, -0.2), arm(2.4 + math.sin(ph * 4) * 0.3, -0.2) }
		else
			arms = { arm(0.15, -0.75), arm(-0.15, -0.75) }
		end
	end
	return { hip = hip, lean = 0, twist = 0, nod = nod, look = look, legs = legs, arms = arms, elbows = elbows }
end
Arena._fan = fanPose

local function townsperson(f: Fan): any
	local id = `af{f.k}`
	local t = TownLife.person(id, "", { 0, 0 })
	t.type = "walker"
	t.colors.shirt = "#" .. f.shirt:ToHex()
	t.colors.pants = "#" .. f.pants:ToHex()
	t.colors.skin = "#" .. f.skin:ToHex()
	t.look.top = "tee"
	t.look.shorts = false
	if f.cap then
		t.look.hair = "cap"
		t.look.hat = "#" .. f.cap:ToHex()
	elseif t.look.hair == "beanie" or t.look.hair == "cap" then
		t.look.hair = "short"
	end
	return t
end

-- What the crowd's doing (client/ArenaGame sets it from the game): each side on its feet until
-- `until`, the wave going round, how loud they are in general (0..1).
local mood = { homeUp = 0, awayUp = 0, wave = false, hype = 0.3 }
function Arena.cheer(home: boolean, secs: number)
	local now = os.clock()
	if home then
		mood.homeUp = math.max(mood.homeUp, now + secs)
	else
		mood.awayUp = math.max(mood.awayUp, now + secs)
	end
end
function Arena.setWave(on: boolean)
	mood.wave = on
end
function Arena.setHype(h: number)
	mood.hype = math.clamp(h, 0, 1)
end

-- Is this segment on its feet right now?
local function upNow(seg: Segment, now: number, t: number): boolean
	if (if seg.away then mood.awayUp else mood.homeUp) > now then
		return true
	end
	if mood.wave then
		-- The wave: a band of the bowl rising as it sweeps round (anticlockwise, ~12 s a lap).
		local front = (t * 0.52) % (2 * math.pi) - math.pi
		local da = (seg.s - front + math.pi) % (2 * math.pi) - math.pi
		return da > -0.32 and da < 0.05
	end
	return false
end

-- ---- Running it -----------------------------------------------------------------------------------

local REACH = { far = FAR, base = BASE, near = NEAR }
local LOW = { far = 1, base = 0.85, near = 0.75 }
-- Phones and low graphics: the bowl itself (the court, its rows and seats, the roof's underside)
-- is built only this near the drum (studs outside it), ~5,000 parts. From further out the
-- concourse's inner wall and the drum's panels hide all of it (the fans already wait for you to
-- come inside); walking in from here leaves ~8 s to build it before the first tunnel.
local BOWL_LOW = 130
local BOWL_JOBS = { floor = true, baskets = true, tunnels = true, roofinside = true, jumbotron = true, rafters = true, rails = true, courtside = true }
for _, j in JOBS do
	local bowl = BOWL_JOBS[j.name] == true or string.match(j.name, "^u?seats%d+$") ~= nil or string.match(j.name, "^lower%d+$") ~= nil or string.match(j.name, "^upper%d+$") ~= nil
	;(j :: any).bowl = bowl
end
Arena._BOWL_LOW = BOWL_LOW

local folder: Folder? = nil
local built: { [string]: Model } = {}
local fansFolder: Folder? = nil

local function intoCity(m: Instance)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = PLACE * p.CFrame
		end
	end
end

-- The parts of the building the game writes to (the jumbotron's screens, TVs, the marquee, the
-- shot clocks): client/ArenaGame finds them here as they're built.
local screenWatchers: { (Instance) -> () } = {}
function Arena.onBuilt(fn: (Instance) -> ())
	table.insert(screenWatchers, fn)
	for _, m in built do
		fn(m)
	end
end

local liveCount = 0
local function stepFans(eye: Vector3, inside: boolean, low: boolean, level: number, all: boolean?)
	local f = fansFolder
	if not f then
		return
	end
	local ex, ez = A.toLocal(eye.X, eye.Z)
	local ey = eye.Y - A.FLOOR
	local order = {}
	for _, seg in SEGMENTS do
		local seat = seg.fans[1].seat
		seg.d = math.sqrt((seg.x - ex) ^ 2 + (seg.z - ez) ^ 2 + (seat.y - ey) ^ 2)
		table.insert(order, seg)
	end
	table.sort(order, function(a, b)
		return a.d < b.d
	end)
	local reach = NEAR * (if low then LOW.near else 1)
	-- Fans show from inside the building (or with the emulator's every-eye pass): from outside, the
	-- walls hide them.
	local cap = if low then LIVE_MAX_PHONE else LIVE_MAX
	-- (Past the live ones, the nearest plain fans get their laps and legs too.)
	local fullCap = if low then FULL_MAX_PHONE else FULL_MAX
	local full = 0
	local live = 0
	local budget = if all then math.huge else 6
	for _, seg in order do
		local want = "none"
		if inside or all then
			if seg.d < LIVE and live < cap then
				want = "live"
				live += 1
			elseif seg.d < FULL and full < fullCap then
				want = "full"
				full += 1
			elseif seg.d < (if low then MID_PHONE else MID) then
				want = "plain"
			elseif seg.d < reach then
				want = "far"
			end
		end
		-- How many are here now (rebuild when that changes).
		local n = 0
		for _, fan in seg.fans do
			if present(fan, level, low) then
				n += 1
			end
		end
		local key = `{want}:{n}`
		if (seg :: any).key == key or (budget <= 0 and want ~= "none") then
			continue
		end
		(seg :: any).key = key
		if seg.model then
			seg.model:Destroy()
			seg.model = nil
			seg.figs = nil
			seg.plain = nil
		end
		seg.state = want
		if want == "none" then
			continue
		end
		budget -= 1
		local m = Instance.new("Model")
		m.Name = "Fans"
		if want == "live" then
			local figs = {}
			for i, fan in seg.fans do
				if present(fan, level, low) then
					figs[i] = TownLife.figure(townsperson(fan), m)
				end
			end
			seg.figs = figs
		else
			local plain = {}
			seg.up = false
			for i, fan in seg.fans do
				if present(fan, level, low) then
					plain[i] = plainFan(m, fan, want)
				end
			end
			seg.plain = plain
			intoCity(m)
		end
		m.Parent = f
		seg.model = m
	end
	liveCount = live
end

-- Moves the live fans (and stands the plain ones up or sits them down) at time t.
local function animateFans(t: number, eye: Vector3?)
	local now = os.clock()
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	for _, seg in SEGMENTS do
		if seg.state == "live" and seg.figs then
			local up = upNow(seg, now, t)
			for i, fig in seg.figs :: { any } do
				local fan = seg.fans[i]
				local k = fan.k * 0.37
				local kind
				if up then
					kind = if fan.k % 3 == 0 then "fist" else "cheer"
				else
					local hype = mood.hype
					kind = if (fan.k % 5) / 5 < hype * 0.8 then "sitclap" else "sit"
					if mood.wave then
						kind = "sitclap"
					end
				end
				local base
				if up then
					base = PLACE * fan.up
				else
					base = PLACE * fan.sit * CFrame.new(0, -SIT * K, fan.back)
				end
				TownLife.pose(fig, base, fanPose(kind, t, k), eye, list, cfs)
			end
		elseif (seg.state == "plain" or seg.state == "full" or seg.state == "far") and seg.plain then
			local up = upNow(seg, now, t)
			if up ~= seg.up then
				seg.up = up
				local lay = plainLayout(up, seg.state)
				for i, parts in seg.plain :: { { BasePart } } do
					local fan = seg.fans[i]
					local cf = PLACE * (if up then fan.up else fan.sit)
					for j, p in parts do
						if j == PLAIN_LEGS then
							-- (A lap seated, legs standing.)
							p.Size = lay[j][1]
						end
						table.insert(list, p)
						table.insert(cfs, cf * lay[j][2])
					end
				end
			end
		end
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ---- The light inside -----------------------------------------------------------------------------

local LIGHT = {
	ambient = C("#9c968e"),
	brightness = 0,
	exposure = 0.05,
	bloom = 0.35,
	threshold = 1.15,
	saturation = 0.06,
	contrast = 0.06,
	fog = C("#14171d"),
	fogStart = 400,
	fogEnd = 1400,
}
Arena.LIGHT = LIGHT
local lit = false
local function setLight(inside: boolean)
	if inside and not lit then
		lit = true
		DayNight.setIndoor(LIGHT)
	elseif not inside and lit then
		lit = false
		if DayNight.indoor == LIGHT then
			DayNight.setIndoor(nil)
		end
	end
end

-- Whether the camera is inside the building.
function Arena.inside(p: Vector3): boolean
	return A.inside(p.X, p.Y, p.Z)
end

-- Starts drawing. Returns the step (for tools/emulate): (eye, all?) -> (); all builds every tier
-- in reach at once.
function Arena.attach(): (eye: Vector3, all: boolean?) -> ()
	planFans()
	local f = Instance.new("Folder")
	f.Name = "Arena"
	f.Parent = workspace
	folder = f
	local ff = Instance.new("Folder")
	ff.Name = "Crowd"
	ff.Parent = f
	fansFolder = ff
	return function(eye: Vector3, all: boolean?)
		local low = Detail.low()
		local ex, ez = A.toLocal(eye.X, eye.Z)
		-- (Seen from high up, half the height counts as distance too: client/Detail.distance.)
		local up = eye.Y - A.FLOOR
		local d = math.max(0, A.depth(ex, ez) - O, math.abs(up) * 0.5)
		local high = up > TOP_Y
		local budget = if all then math.huge else 2
		for _, j in JOBS do
			local reach = REACH[j.tier] * (if low then LOW[j.tier] else 1)
			if low and (j :: any).bowl then
				reach = math.min(reach, BOWL_LOW)
			end
			local have = built[j.name]
			if have then
				if not all and ((high and j.tier ~= "far") or d > reach * KEEP) then
					have:Destroy()
					built[j.name] = nil
				end
			elseif (not high or j.tier == "far") and d < reach and budget > 0 then
				budget -= 1
				local m = Instance.new("Model")
				m.Name = j.name
				j.fn(m)
				intoCity(m)
				m.Parent = f
				built[j.name] = m
				for _, w in screenWatchers do
					task.spawn(w, m)
				end
			end
		end
		local inside = A.inside(eye.X, eye.Y, eye.Z)
		local into = League.into(workspace:GetServerTimeNow())
		stepFans(eye, inside, low, fill(into), all)
		if not all then
			setLight(inside)
		end
		-- Lamps glow at night outside; always inside (they're the arena's own).
		local _ = lamps
	end
end

-- For the emulator: every fan's segment, plain or live (all on their feet at `up`).
function Arena._animate(t: number, eye: Vector3?)
	animateFans(t, eye)
end
Arena._segments = SEGMENTS
Arena._mood = mood
Arena._live = function(): number
	return liveCount
end

function Arena.start()
	task.spawn(function()
		local step = Arena.attach()
		local wait = 0
		RunService.Heartbeat:Connect(function(dt: number)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.25
			local cam = workspace.CurrentCamera
			if cam then
				step(cam.CFrame.Position)
			end
		end)
		local acc, t = 0, 0
		RunService.Heartbeat:Connect(function(dt: number)
			acc += dt
			t += dt
			if acc < 1 / 30 then
				return
			end
			acc = 0
			local cam = workspace.CurrentCamera
			animateFans(t, if cam then cam.CFrame.Position else nil)
		end)
	end)
	local _ = Players
end

return Arena
