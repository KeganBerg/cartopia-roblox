--!strict
-- Draws the Cartopia Raceway (shared/Raceway) out in the farmland's +x/+z corner, by distance:
--
--   base (within BASE of the camera): the track itself (asphalt, edge lines, kerbs, the start
--        line's chequers), the pit lane and its wall, the garages and control tower, the main
--        grandstand's shell, the footbridge, the car park and its gate arch.
--   mid  (within MID): the smaller stands, floodlight towers, trees, team trucks, the podium.
--   near (within NEAR): barriers and tyre walls, catch fences, sponsor boards, marshal posts,
--        the grid's slots, the crowd, the garages' insides.
--
-- The ground under it is levelled Terrain (shared/Landscape, with the raceway's materials), so
-- cars drive on the Terrain and these painted parts lie just over it (their top Raceway.TOP,
-- 0.2 up), side by side, never stacked (no z-fighting). The start lights, the Best Lap board
-- and the podium's names are the server's (server/Raceway): it lights them and writes them.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local R = require(Shared:WaitForChild("Raceway")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local TrialScenery = require(script.Parent:WaitForChild("TrialScenery")) :: any

local Raceway = {}

local CELL = 200
local BASE, MID, NEAR = 1500, 950, 560
local KEEP = 1.15 -- built cells are cleared past this times their reach
local TOP_Y = 500 -- above this (the town or claim view), none is drawn
local PER_STEP = 3 -- cells built a step at most (no hitch when arriving)

local TOP = R.TOP :: number
local THICK = 1 -- painted surface parts reach this far down (into the ground)

local ASPHALT = Color3.fromHex("#474c54")
local PIT_ASPHALT = Color3.fromHex("#555b63")
local WHITE = Color3.fromHex("#f5f5f0")
local RED = Color3.fromHex("#e0262f")
local BLACK = Color3.fromHex("#16181c")
local CONCRETE = Color3.fromHex("#d9d5cc")
local CONCRETE_DARK = Color3.fromHex("#a9a49a")
local STEEL = Color3.fromHex("#8e98a3")
local STEEL_DARK = Color3.fromHex("#4b555f")
local GLASS = Color3.fromHex("#9fd3ff")
local NAVY = Color3.fromHex("#14213d")
local ORANGE = Color3.fromHex("#ff8a00")
local SEAT = Color3.fromHex("#1e63c6")
local FANS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#ffffff", "#00acc1", "#f06292" }
local SKIN = { "#f1c27d", "#e0ac69", "#c68642", "#8d5524", "#ffdbac" }

-- The ten teams (invented), one a garage: name, colour, second colour.
local TEAMS = {
	{ "BOLT RACING", "#ffd400", "#14213d" },
	{ "REDLINE ROCKETS", "#e53935", "#ffffff" },
	{ "COMET MOTORSPORT", "#1e88e5", "#ffffff" },
	{ "PISTON PIZZA GP", "#43a047", "#ff5252" },
	{ "APEX FOXES", "#ff6d00", "#14213d" },
	{ "SKIDDY SODA SPEED", "#3949ab", "#ffeb3b" },
	{ "NITRO NOODLES", "#fdd835", "#c62828" },
	{ "BLUE FLAME", "#00acc1", "#ffffff" },
	{ "GEARHEAD GP", "#8e24aa", "#b2ff59" },
	{ "VOLT RACING", "#212121", "#00e676" },
}

local function family(name: string, weight: Enum.FontWeight?): Font
	return Font.new(`rbxasset://fonts/families/{name}.json`, weight or Enum.FontWeight.Regular)
end

-- ---------------------------------------------------------------------------------------------
-- Pieces

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = false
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

-- A heading (dx, dz) as a turn about Y: a part's +Z then points that way.
local function yaw(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

-- A flat painted piece: its middle (x, z), the way it runs (dx, dz), its length along that and
-- width across, top at `top` (TOP).
local function slab(parent: Instance, x: number, z: number, dx: number, dz: number, len: number, wid: number, color: Color3, top: number?, material: Enum.Material?): Part
	local t = top or TOP
	return part(parent, Vector3.new(wid, THICK, len), CFrame.new(x, t - THICK / 2, z) * CFrame.Angles(0, yaw(dx, dz), 0), color, material)
end

-- A flat right-angled triangle (one WedgePart on its side): the right angle at (px, pz), one leg
-- l1 long along (ux, uz), the other l2 long along (vx, vz).
local function corner(parent: Instance, px: number, pz: number, ux: number, uz: number, l1: number, vx: number, vz: number, l2: number, color: Color3)
	if l1 < 0.05 or l2 < 0.05 then
		return
	end
	local u = Vector3.new(ux, 0, uz)
	local v = Vector3.new(vx, 0, vz)
	local xAxis = u:Cross(v).Unit
	-- WedgePart: right angle at local (y = -h/2, z = +l/2); legs along local -Z and +Y.
	local centre = Vector3.new(px, TOP - THICK / 2, pz) + v * (l2 / 2) + u * (l1 / 2)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Material = Enum.Material.SmoothPlastic
	w.Color = color
	w.Size = Vector3.new(THICK, l2, l1)
	w.CFrame = CFrame.fromMatrix(centre, xAxis, v, -u)
	w.Parent = parent
end

-- A ring's piece between angles a and b round (cx, cz), from radius r0 out to r1, as a
-- trapezoid: a block between the two chords, and a triangle at each end (`full`), or the block
-- alone (thin strips, where the ends' slivers don't show).
local function band(parent: Instance, cx: number, cz: number, a: number, b: number, r0: number, r1: number, color: Color3, full: boolean)
	local h = math.abs(b - a) / 2
	local m = (a + b) / 2
	local mx, mz = math.cos(m), math.sin(m)
	-- Along the chord, from a's end to b's.
	local sgn = if b >= a then 1 else -1
	local tx, tz = -mz * sgn, mx * sgn
	local cosH, sinH = math.cos(h), math.sin(h)
	local d0, d1 = r0 * cosH, r1 * cosH
	local inner = 2 * r0 * sinH
	local mid = (d0 + d1) / 2
	slab(parent, cx + mx * mid, cz + mz * mid, tx, tz, inner, d1 - d0, color)
	if full then
		local wide = (r1 - r0) * sinH
		for _, e in { -1, 1 } do
			-- The end's right angle: on the outer chord's line, at the block's end.
			local px, pz = cx + mx * d1 + tx * e * r0 * sinH, cz + mz * d1 + tz * e * r0 * sinH
			corner(parent, px, pz, tx * e, tz * e, wide, -mx, -mz, d1 - d0, color)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- What goes where: each piece is a builder in a cell, in a tier.

type Cell = { key: string, x: number, z: number, tiers: { [string]: { (Instance) -> () } } }
local cells: { [string]: Cell } = {}
local REACH = { base = BASE, mid = MID, near = NEAR }

local function add(tier: string, x: number, z: number, fn: (Instance) -> ())
	local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
	local key = `{cx}:{cz}`
	local c = cells[key]
	if not c then
		c = { key = key, x = (cx + 0.5) * CELL, z = (cz + 0.5) * CELL, tiers = { base = {}, mid = {}, near = {} } }
		cells[key] = c
	end
	table.insert(c.tiers[tier], fn)
end

-- ---------------------------------------------------------------------------------------------
-- The track

local function trackSurface()
	local HALF, EDGE, KERB = R.HALF, R.EDGE, R.KERB
	for idx, p in R.PIECES do
		if p.kind == "arc" then
			local ro = p.r + EDGE + KERB
			local n = math.max(2, math.ceil(math.abs(p.da) * (p.r + HALF) / 10))
			for k = 0, n - 1 do
				local a = p.a0 + p.da * k / n
				local b = p.a0 + p.da * (k + 1) / n
				local mx, mz = p.cx + math.cos((a + b) / 2) * p.r, p.cz + math.sin((a + b) / 2) * p.r
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, p.r - HALF, p.r + HALF, ASPHALT, true)
					band(m, p.cx, p.cz, a, b, p.r - EDGE, p.r - HALF, WHITE, false)
					band(m, p.cx, p.cz, a, b, p.r + HALF, p.r + EDGE, WHITE, false)
				end)
			end
			-- Kerbs both sides, in 4-stud blocks of red and white.
			local kn = math.max(2, math.ceil(math.abs(p.da) * ro / 4))
			for k = 0, kn - 1 do
				local a = p.a0 + p.da * k / kn
				local b = p.a0 + p.da * (k + 1) / kn
				local mx, mz = p.cx + math.cos((a + b) / 2) * p.r, p.cz + math.sin((a + b) / 2) * p.r
				local c = if k % 2 == 0 then RED else WHITE
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, p.r - EDGE - KERB, p.r - EDGE, c, false)
					band(m, p.cx, p.cz, a, b, p.r + EDGE, p.r + EDGE + KERB, c, false)
				end)
			end
		else
			local dx, dz = p.bx - p.ax, p.bz - p.az
			local len = math.sqrt(dx * dx + dz * dz)
			dx, dz = dx / len, dz / len
			local rx, rz = -dz, dx
			-- Split where the start line crosses (the main straight) and into pieces of at most 180.
			local cuts = { 0, len }
			if idx == 2 then
				local s = R.START.z - p.az
				cuts = { 0, s - 2, s + 2, len }
			end
			for ci = 1, #cuts - 1 do
				local from, to = cuts[ci], cuts[ci + 1]
				local chequer = idx == 2 and ci == 2
				local pieces = math.max(1, math.ceil((to - from) / 180))
				for q = 0, pieces - 1 do
					local s0 = from + (to - from) * q / pieces
					local s1 = from + (to - from) * (q + 1) / pieces
					local sm = (s0 + s1) / 2
					local x, z = p.ax + dx * sm, p.az + dz * sm
					add("base", x, z, function(m)
						if chequer then
							-- The start/finish line: two rows of black and white squares.
							for row = 0, 1 do
								for col = 0, 19 do
									local off = -HALF + 1 + col * 2
									local along = s0 + 1 + row * 2
									local white = (row + col) % 2 == 0
									slab(m, p.ax + dx * along + rx * off, p.az + dz * along + rz * off, dx, dz, 2, 2, if white then WHITE else BLACK)
								end
							end
						else
							slab(m, x, z, dx, dz, s1 - s0, HALF * 2, ASPHALT)
						end
						for _, side in { -1, 1 } do
							local o = side * (HALF + R.LINE / 2)
							slab(m, x + rx * o, z + rz * o, dx, dz, s1 - s0, R.LINE, WHITE)
						end
					end)
				end
			end
			-- Kerbs running on 12 studs past the bends either end.
			for _, e in { { 0, 12 }, { len - 12, len } } do
				local n = 3
				for k = 0, n - 1 do
					local s0 = e[1] + (e[2] - e[1]) * k / n
					local s1 = e[1] + (e[2] - e[1]) * (k + 1) / n
					local sm = (s0 + s1) / 2
					local c = if k % 2 == 0 then WHITE else RED
					add("base", p.ax + dx * sm, p.az + dz * sm, function(m)
						for _, side in { -1, 1 } do
							-- (Not on the pit lane's side of the main straight.)
							if idx == 2 and side > 0 then
								continue
							end
							local o = side * (R.EDGE + R.KERB / 2)
							slab(m, p.ax + dx * sm + rx * o, p.az + dz * sm + rz * o, dx, dz, s1 - s0, R.KERB, c)
						end
					end)
				end
			end
		end
	end
end

-- The grid's slots: an open white box for each car, a number on the asphalt beside it, near.
local function gridSlots()
	for i, g in R.GRID do
		add("near", g.x, g.z, function(m)
			local y = TOP + 0.1
			local w, d, t = 12, 16, 0.6
			-- (0.4 thick, its top 0.3 over the asphalt: well clear of it up close.)
			part(m, Vector3.new(w, 0.4, t), CFrame.new(g.x, y, g.z + d / 2), WHITE)
			part(m, Vector3.new(t, 0.4, d * 0.6), CFrame.new(g.x - w / 2 + t / 2, y, g.z + d / 2 - d * 0.3), WHITE)
			part(m, Vector3.new(t, 0.4, d * 0.6), CFrame.new(g.x + w / 2 - t / 2, y, g.z + d / 2 - d * 0.3), WHITE)
			local num = part(m, Vector3.new(5, 0.4, 5), CFrame.new(g.x + (if g.x < R.START.x then -9.5 else 9.5), y, g.z + d / 2 - 3), WHITE)
			num.Transparency = 1
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Top
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 24
			gui.LightInfluence = 1
			gui.MaxDistance = 220
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			l.Text = tostring(i)
			l.TextScaled = true
			l.TextColor3 = WHITE
			l.FontFace = family("LuckiestGuy")
			l.Rotation = 180
			l.Parent = gui
			gui.Parent = num
		end)
	end
end

-- The pit lane: its asphalt and the white line along the garages, the wall between it and the
-- track (open at both ends, painted there), with a fence and the teams' pit stands on it.
local function pitLane()
	local P = R.PIT
	local step = 160
	local z = P.z0
	while z < P.z1 - 1 do
		local z1 = math.min(P.z1, z + step)
		local zm = (z + z1) / 2
		local za, zb = z, z1
		add("base", (P.laneX0 + P.x1) / 2, zm, function(m)
			slab(m, (P.laneX0 + 1 + P.laneX1) / 2, zm, 0, 1, zb - za, P.laneX1 - P.laneX0 - 1, PIT_ASPHALT)
			slab(m, P.laneX0 + 0.5, zm, 0, 1, zb - za, 1, WHITE)
			-- The wall's strip: concrete under the wall, painted stripes where it's open.
			local wx = (P.laneX1 + P.x1) / 2
			local zz = za
			while zz < zb - 0.01 do
				local inWall = zz >= P.wz0 and zz < P.wz1
				local nextZ = if inWall then math.min(zb, P.wz1) else math.min(zb, zz + 4, if zz < P.wz0 then P.wz0 else zb)
				local k = math.floor((zz - P.z0) / 4)
				local c = if inWall then CONCRETE_DARK elseif k % 2 == 0 then WHITE else PIT_ASPHALT
				slab(m, wx, (zz + nextZ) / 2, 0, 1, nextZ - zz, P.wall, c)
				zz = nextZ
			end
			-- The wall itself, with a catch fence along its top.
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 > w0 then
				local h = 3.6
				part(m, Vector3.new(P.wall - 1, h, w1 - w0), CFrame.new(wx, TOP + h / 2, (w0 + w1) / 2), CONCRETE, Enum.Material.Concrete, true)
				part(m, Vector3.new(P.wall - 0.6, 0.5, w1 - w0), CFrame.new(wx, TOP + h + 0.25, (w0 + w1) / 2), RED)
			end
		end)
		add("near", (P.laneX0 + P.x1) / 2, zm, function(m)
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 <= w0 then
				return
			end
			local wx = (P.laneX1 + P.x1) / 2
			local h = 3.6
			local n = math.max(1, math.ceil((w1 - w0) / 16))
			for k = 0, n do
				local zp = w0 + (w1 - w0) * k / n
				part(m, Vector3.new(0.5, 10, 0.5), CFrame.new(wx + 1, TOP + h + 5, zp), STEEL_DARK, Enum.Material.Metal)
			end
			local fence = part(m, Vector3.new(0.15, 9, w1 - w0), CFrame.new(wx + 1, TOP + h + 5, (w0 + w1) / 2), STEEL, Enum.Material.DiamondPlate)
			fence.Transparency = 0.72
			part(m, Vector3.new(0.4, 0.4, w1 - w0), CFrame.new(wx + 1, TOP + h + 9.6, (w0 + w1) / 2), STEEL_DARK, Enum.Material.Metal)
		end)
		z = z1
	end
	-- The teams' pit stands on the wall, one a garage: a roofed desk with screens, in team colours.
	for i, t in TEAMS do
		local gz = R.garageZ(i)
		add("near", P.laneX1, gz, function(m)
			local wx = (P.laneX1 + P.x1) / 2
			local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
			local base = CFrame.new(wx - 3.5, TOP, gz)
			part(m, Vector3.new(3, 4.2, 10), base * CFrame.new(0, 2.1, 0), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(3.4, 0.4, 11), base * CFrame.new(0, 4.4, 0), col)
			part(m, Vector3.new(0.3, 2.2, 3), base * CFrame.new(0.9, 5.7, -2.5), BLACK)
			part(m, Vector3.new(0.3, 2.2, 3), base * CFrame.new(0.9, 5.7, 2.5), BLACK)
			part(m, Vector3.new(0.1, 1.8, 2.6), base * CFrame.new(1.1, 5.7, -2.5), Color3.fromHex("#2a7fff"), Enum.Material.Neon)
			part(m, Vector3.new(0.1, 1.8, 2.6), base * CFrame.new(1.1, 5.7, 2.5), Color3.fromHex("#2a7fff"), Enum.Material.Neon)
			part(m, Vector3.new(0.4, 5, 0.4), base * CFrame.new(-1.2, 6.9, -5), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.4, 5, 0.4), base * CFrame.new(-1.2, 6.9, 5), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(5, 0.5, 12), base * CFrame.new(-0.5, 9.6, 0), col2)
		end)
	end
end

-- ---------------------------------------------------------------------------------------------
-- Words on a part's face (a SurfaceGui with a label filling it).

local function words(p: BasePart, text: string, color: Color3, face: Enum.NormalId?, stroke: Color3?, font: Font?, ppu: number?, maxDistance: number?)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu or 20
	g.LightInfluence = 0
	g.MaxDistance = maxDistance or 900
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.FontFace = font or family("LuckiestGuy")
	if stroke then
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = stroke
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = l
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.06, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.02, 0), UDim.new(0.02, 0)
	pad.Parent = l
	l.Parent = g
	g.Parent = p
end

-- ---------------------------------------------------------------------------------------------
-- The garages and the control tower

local function garages()
	local G = R.GARAGE
	local x0, x1 = G.x0, G.x1
	local H = 15 -- the garages' roof
	local UP = 10 -- the hospitality floor's height over it
	local fx = (x0 + x1) / 2
	local zFirst = R.garageZ(1) - G.width / 2 - G.gap
	local zLast = R.garageZ(G.count) + G.width / 2 + G.gap
	-- The building's floor and roof, in two halves round the tower (pieces of at most 180).
	local spans = { { zFirst, R.towerZ() - G.tower / 2 }, { R.towerZ() + G.tower / 2, zLast } }
	for _, sp in spans do
		local zm = (sp[1] + sp[2]) / 2
		local za, zb = sp[1], sp[2]
		add("base", fx, zm, function(m)
			slab(m, fx, zm, 0, 1, zb - za, x1 - x0, Color3.fromHex("#c9ced3"))
			-- Back wall, roof slab, and the hospitality floor: glass all along the front.
			part(m, Vector3.new(1.2, H, zb - za), CFrame.new(x0 + 0.6, TOP + H / 2, zm), CONCRETE, Enum.Material.Concrete, true)
			part(m, Vector3.new(x1 - x0 + 2, 1.4, zb - za), CFrame.new(fx + 1, TOP + H + 0.7, zm), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
			part(m, Vector3.new(x1 - x0 - 8, UP, zb - za - 2), CFrame.new(fx - 4, TOP + H + 1.4 + UP / 2, zm), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
			local glass = part(m, Vector3.new(0.6, UP - 1.6, zb - za - 3), CFrame.new(x1 - 7.7, TOP + H + 1.4 + UP / 2, zm), GLASS, Enum.Material.Glass)
			glass.Transparency = 0.35
			part(m, Vector3.new(x1 - x0 - 6, 1, zb - za), CFrame.new(fx - 3, TOP + H + 1.4 + UP + 0.5, zm), NAVY, Enum.Material.SmoothPlastic, true)
			-- The fascia along the lane, in the raceway's red, and the terrace's railing.
			part(m, Vector3.new(0.8, 2.4, zb - za), CFrame.new(x1 + 1.6, TOP + H + 0.4, zm), RED)
			part(m, Vector3.new(0.3, 0.3, zb - za), CFrame.new(x1 - 1, TOP + H + 4.4, zm), STEEL, Enum.Material.Metal)
		end)
	end
	-- Each garage: walls either side, a header in team colours with its name, a roller door half
	-- up (base); inside, a tool chest, tyre racks, a workbench and the team's banner (near).
	for i, t in TEAMS do
		local gz = R.garageZ(i)
		local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
		add("base", fx, gz, function(m)
			for _, s in { -1, 1 } do
				part(m, Vector3.new(x1 - x0, H, G.gap), CFrame.new(fx, TOP + H / 2, gz + s * (G.width / 2 + G.gap / 2)), CONCRETE, Enum.Material.Concrete, true)
			end
			local header = part(m, Vector3.new(1, 4, G.width), CFrame.new(x1 - 0.5, TOP + H - 2, gz), col)
			words(header, t[1], col2, Enum.NormalId.Right, NAVY, nil, 16, 600)
			part(m, Vector3.new(0.5, 3, G.width - 2), CFrame.new(x1 - 1.6, TOP + H - 5.5, gz), Color3.fromHex("#b0bec5"), Enum.Material.CorrodedMetal)
			part(m, Vector3.new(0.6, 0.6, G.width), CFrame.new(x1 - 0.3, TOP + H - 4.3, gz), col2)
		end)
		add("near", fx, gz, function(m)
			local back = x0 + 1.2
			-- A red tool chest and workbench against the back wall.
			part(m, Vector3.new(2.6, 4.2, 6), CFrame.new(back + 1.3, TOP + 2.1, gz - 14), Color3.fromHex("#d32f2f"), Enum.Material.SmoothPlastic, true)
			for k = 0, 3 do
				part(m, Vector3.new(0.2, 0.15, 5.4), CFrame.new(back + 2.65, TOP + 1 + k * 0.9, gz - 14), STEEL, Enum.Material.Metal)
			end
			part(m, Vector3.new(3, 0.4, 10), CFrame.new(back + 1.5, TOP + 3.4, gz + 4), Color3.fromHex("#8d6e63"), Enum.Material.Wood, true)
			part(m, Vector3.new(2.6, 3.2, 0.4), CFrame.new(back + 1.5, TOP + 1.6, gz - 0.8), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(2.6, 3.2, 0.4), CFrame.new(back + 1.5, TOP + 1.6, gz + 8.8), STEEL_DARK, Enum.Material.Metal)
			-- Tyres on a rack: two stacks of four, with coloured walls.
			for _, dz in { 14, 18.5 } do
				for k = 0, 3 do
					part(m, Vector3.new(1.5, 3.6, 3.6), CFrame.new(back + 2.4, TOP + 0.8 + k * 1.55, gz + dz) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#1c1c1c"), nil, false, Enum.PartType.Cylinder)
					part(m, Vector3.new(1.55, 2.2, 2.2), CFrame.new(back + 2.4, TOP + 0.8 + k * 1.55, gz + dz) * CFrame.Angles(0, 0, math.pi / 2), col, nil, false, Enum.PartType.Cylinder)
				end
			end
			-- The team's banner on the back wall.
			local banner = part(m, Vector3.new(0.3, 6, 22), CFrame.new(back + 0.2, TOP + 9.5, gz), col)
			words(banner, t[1], col2, Enum.NormalId.Right, NAVY, nil, 14, 260)
			-- Overhead lights.
			for _, dz in { -12, 0, 12 } do
				part(m, Vector3.new(6, 0.3, 1), CFrame.new(fx, TOP + H - 0.6, gz + dz), Color3.fromHex("#fffbe6"), Enum.Material.Neon)
			end
		end)
	end
	-- The control tower between the two rows: three floors, a glass race control room on top with
	-- the raceway's name, and a clock.
	local tz = R.towerZ()
	add("base", fx, tz, function(m)
		local w = G.tower
		slab(m, fx, tz, 0, 1, w, x1 - x0, Color3.fromHex("#c9ced3"))
		part(m, Vector3.new(x1 - x0 - 4, 34, w - 4), CFrame.new(fx - 2, TOP + 17, tz), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
		for k = 0, 2 do
			local glass = part(m, Vector3.new(0.6, 7, w - 8), CFrame.new(x1 - 3.7, TOP + 6 + k * 10, tz), GLASS, Enum.Material.Glass)
			glass.Transparency = 0.3
			part(m, Vector3.new(1.2, 1, w - 4), CFrame.new(x1 - 3.4, TOP + 10.5 + k * 10, tz), RED)
		end
		-- Race control: a wider glass box, its roof sticking out.
		part(m, Vector3.new(x1 - x0 + 4, 1.4, w + 6), CFrame.new(fx + 1, TOP + 34.7, tz), NAVY, Enum.Material.SmoothPlastic, true)
		local rc = part(m, Vector3.new(x1 - x0, 10, w), CFrame.new(fx, TOP + 40.4, tz), GLASS, Enum.Material.Glass)
		rc.Transparency = 0.25
		part(m, Vector3.new(x1 - x0 + 6, 1.6, w + 8), CFrame.new(fx + 1, TOP + 46.2, tz), NAVY, Enum.Material.SmoothPlastic, true)
		local sign = part(m, Vector3.new(1, 9, w + 6), CFrame.new(x1 + 3.6, TOP + 52, tz), RED)
		words(sign, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Right, NAVY, nil, 16, 1500)
		local signBack = part(m, Vector3.new(1, 9, w + 6), CFrame.new(x0 - 1.6, TOP + 52, tz), RED)
		words(signBack, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Left, NAVY, nil, 16, 1500)
		for _, s in { -1, 1 } do
			part(m, Vector3.new(0.8, 6, 0.8), CFrame.new(fx + 1, TOP + 47.5 + 0, tz + s * (w / 2 + 2)), STEEL_DARK, Enum.Material.Metal)
		end
		-- The clock, toward the track.
		local clock = part(m, Vector3.new(0.6, 8, 8), CFrame.new(x1 - 1.4, TOP + 28.5, tz), WHITE, nil, false, Enum.PartType.Cylinder)
		clock.CFrame = CFrame.new(x1 - 1.4, TOP + 28.5, tz)
		part(m, Vector3.new(0.7, 3.2, 0.4), CFrame.new(x1 - 1.1, TOP + 29.6, tz), NAVY)
		part(m, Vector3.new(0.7, 0.4, 2.6), CFrame.new(x1 - 1.1, TOP + 28.5, tz + 1), NAVY)
		-- Flags on the roof.
		for k, c in { RED, WHITE, Color3.fromHex("#1e63c6") } do
			local zf = tz - 16 + k * 8
			part(m, Vector3.new(0.4, 12, 0.4), CFrame.new(x0 + 4, TOP + 53, zf), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.2, 3.6, 6), CFrame.new(x0 + 4, TOP + 57, zf + 3.2), c, Enum.Material.Fabric)
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The grandstands

-- A row of fans on a step: front edge middle `at`, `along` the step's run, `n` studs long.
local function crowd(m: Instance, base: CFrame, len: number, rng: Random)
	local x = -len / 2 + 1.5
	while x < len / 2 - 1 do
		if rng:NextNumber() < 0.72 then
			local up = rng:NextNumber() < 0.28
			local bh = if up then 2.6 else 1.8
			local c = base * CFrame.new(x + rng:NextNumber(-0.4, 0.4), 0, 0)
			part(m, Vector3.new(1.5, bh, 1.1), c * CFrame.new(0, bh / 2, 0), Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]))
			part(m, Vector3.new(1.15, 1.15, 1.15), c * CFrame.new(0, bh + 0.55, 0), Color3.fromHex(SKIN[rng:NextInteger(1, #SKIN)]), nil, false, Enum.PartType.Ball)
			if up and rng:NextNumber() < 0.5 then
				-- Waving a flag.
				part(m, Vector3.new(0.15, 3, 0.15), c * CFrame.new(0.9, bh + 1.6, 0), STEEL_DARK)
				part(m, Vector3.new(0.1, 1.2, 2), c * CFrame.new(0.9, bh + 2.6, 1), Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]), Enum.Material.Fabric)
			end
		end
		x += rng:NextNumber(4, 5.5)
	end
end

-- The main grandstand along the main straight: eight rows of blue seats on concrete steps, in
-- three blocks with stairs between, under a cantilevered roof on steel columns with the
-- raceway's name along its front; a big screen on its roof.
local function grandstand()
	local GS = R.GRANDSTAND
	local ROWS, STEP_D, STEP_H = 8, 5, 2.6
	local front = GS.x0 -- facing -x (the track)
	local blocks = 3
	local gap = 8
	local total = GS.z1 - GS.z0
	local blockLen = (total - (blocks - 1) * gap) / blocks
	for b = 0, blocks - 1 do
		local za = GS.z0 + b * (blockLen + gap)
		local zb = za + blockLen
		-- Each block in two halves (at most ~110 studs a piece, a cell each).
		for half = 0, 1 do
			local z0 = za + blockLen * half / 2
			local z1 = za + blockLen * (half + 1) / 2
			local zm = (z0 + z1) / 2
			local len = z1 - z0
			add("base", front + 20, zm, function(m)
				-- Front wall, with an advertising band.
				part(m, Vector3.new(1.2, 4, len), CFrame.new(front - 0.6, TOP + 2, zm), CONCRETE, Enum.Material.Concrete, true)
				local band = part(m, Vector3.new(0.3, 2.4, len - 2), CFrame.new(front - 1.3, TOP + 2.2, zm), RED)
				words(band, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Left, nil, family("Bangers"), 10, 400)
				for r = 0, ROWS - 1 do
					local h = 4 + r * STEP_H
					local x = front + r * STEP_D + STEP_D / 2
					part(m, Vector3.new(STEP_D, h, len), CFrame.new(x, TOP + h / 2, zm), CONCRETE, Enum.Material.Concrete, true)
					-- The seats: a blue bench along the step, its back.
					part(m, Vector3.new(2.2, 0.9, len - 1), CFrame.new(x + 0.6, TOP + h + 0.45, zm), SEAT)
					part(m, Vector3.new(0.5, 1.6, len - 1), CFrame.new(x + 1.9, TOP + h + 0.8, zm), SEAT:Lerp(NAVY, 0.25))
				end
				-- The back wall and the roof over it all.
				local backX = front + ROWS * STEP_D
				local backH = 4 + ROWS * STEP_H + 16
				part(m, Vector3.new(1.4, backH, len), CFrame.new(backX + 0.7, TOP + backH / 2, zm), Color3.fromHex("#2c3e5c"), Enum.Material.SmoothPlastic, true)
				local roofY = TOP + backH + 1
				part(m, Vector3.new(ROWS * STEP_D + 14, 1.6, len + 0.2), CFrame.new(front + (ROWS * STEP_D) / 2 - 7 + 7, roofY, zm) * CFrame.Angles(0, 0, math.rad(-5)), Color3.fromHex("#eceff1"), Enum.Material.Metal)
				-- Columns at the back carrying it, with struts.
				local n = math.max(1, math.floor(len / 24))
				for k = 0, n do
					local zc = z0 + len * k / n
					part(m, Vector3.new(1.4, backH + 1, 1.4), CFrame.new(backX + 2, TOP + (backH + 1) / 2, zc), STEEL_DARK, Enum.Material.Metal, true)
					part(m, Vector3.new(0.6, 0.6, 26), CFrame.new(backX - 8, roofY + 3, zc) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-16), 0, 0), STEEL, Enum.Material.Metal)
				end
				-- The roof's front fascia.
				local fascia = part(m, Vector3.new(0.6, 3.6, len), CFrame.new(front - 7.6, roofY - 0.4, zm), NAVY)
				words(fascia, if half == 0 then "🏁 CARTOPIA RACEWAY" else "GRANDSTAND " .. string.char(65 + b), WHITE, Enum.NormalId.Left, nil, family("LuckiestGuy"), 8, 900)
			end)
			add("near", front + 20, zm, function(m)
				local rng = Random.new(math.floor(zm) * 13 + b)
				for r = 0, ROWS - 1 do
					local h = 4 + r * STEP_H
					local x = front + r * STEP_D + STEP_D / 2
					crowd(m, CFrame.new(x + 0.6, TOP + h + 0.9, zm) * CFrame.Angles(0, -math.pi / 2, 0), len - 2, rng)
				end
			end)
		end
		-- Stairs between the blocks.
		if b < blocks - 1 then
			local zs = zb + gap / 2
			add("base", front + 20, zs, function(m)
				for r = 0, ROWS * 2 - 1 do
					local h = 1.3 * (r + 1)
					part(m, Vector3.new(STEP_D / 2, h, gap), CFrame.new(front + r * STEP_D / 2 + STEP_D / 4, TOP + h / 2, zs), CONCRETE_DARK, Enum.Material.Concrete, true)
				end
				for _, s in { -1, 1 } do
					part(m, Vector3.new(ROWS * STEP_D, 0.3, 0.3), CFrame.new(front + ROWS * STEP_D / 2, TOP + 4 + ROWS * STEP_H / 2 + 3, zs + s * (gap / 2 - 0.4)) * CFrame.Angles(0, 0, math.atan2(ROWS * STEP_H, ROWS * STEP_D)), STEEL, Enum.Material.Metal)
				end
			end)
		end
	end
	-- Side walls at the ends.
	for _, zEnd in { GS.z0, GS.z1 } do
		add("base", front + 20, zEnd, function(m)
			local d = ROWS * STEP_D
			local h = 4 + ROWS * STEP_H + 16
			-- Concrete, a dark plinth and a red band along the top, the raceway's name outside.
			local wall = part(m, Vector3.new(d, h, 1.4), CFrame.new(front + d / 2, TOP + h / 2, zEnd), CONCRETE, Enum.Material.Concrete, true)
			local out = if zEnd == GS.z0 then -1 else 1
			part(m, Vector3.new(d + 0.4, 4, 1.8), CFrame.new(front + d / 2, TOP + 2, zEnd), NAVY)
			part(m, Vector3.new(d + 0.4, 3, 1.8), CFrame.new(front + d / 2, TOP + h - 1.5, zEnd), RED)
			local sign = part(m, Vector3.new(d - 8, 9, 0.4), CFrame.new(front + d / 2, TOP + h * 0.55, zEnd + out * 0.9), RED)
			words(sign, R.NAME, WHITE, if out < 0 then Enum.NormalId.Front else Enum.NormalId.Back, NAVY, nil, 12, 900)
			local _ = wall
		end)
	end
	-- The big screen on a frame by the grandstand's middle, facing the track: the server writes
	-- the Best Lap board on it (server/Raceway). Here only its frame and legs.
	local zc = (GS.z0 + GS.z1) / 2
	add("base", front, zc, function(m)
		local h = 4 + ROWS * STEP_H + 16
		for _, s in { -1, 1 } do
			part(m, Vector3.new(1.6, 18, 1.6), CFrame.new(front + ROWS * STEP_D + 3, TOP + h + 9, zc + s * 22), STEEL_DARK, Enum.Material.Metal)
		end
	end)
end

-- A smaller stand (TrialScenery's), or two side by side, facing (fx, fz).
local function stands()
	local stand = TrialScenery.kit.stand
	for i, s in R.STANDS do
		local n = math.max(1, math.floor(s.w / 46 + 0.5))
		local rx, rz = -s.fz, s.fx
		for k = 1, n do
			local off = (k - (n + 1) / 2) * 47
			local x, z = s.x + rx * off, s.z + rz * off
			add("mid", x, z, function(m)
				stand(m, Vector3.new(x, TOP, z), Vector3.new(s.fx, 0, s.fz), RED, R.NAME, Random.new(i * 31 + k))
			end)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Round the lap: barriers, tyre walls, sponsor boards, marshal posts, floodlights

local function tyreWall(m: Instance, a: Vector3, b: Vector3, k: number)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + (b - a))
	-- The belt over the front (red and white panels) and the tyres stacked behind it.
	part(m, Vector3.new(0.5, 3.8, len), cf * CFrame.new(0, 1.9, 0), if k % 2 == 0 then RED else WHITE, nil, true)
	part(m, Vector3.new(3.6, 3.4, len), cf * CFrame.new(2, 1.7, 0), Color3.fromHex("#1c1c1c"), nil, true)
	local tyres = math.max(1, math.floor(len / 3.6))
	for q = 0, tyres - 1 do
		local f = (q + 0.5) / tyres - 0.5
		part(m, Vector3.new(1.4, 3.4, 3.4), cf * CFrame.new(2, 4.1, f * len) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#222222"), nil, false, Enum.PartType.Cylinder)
	end
end

local function marshal(m: Instance, at: Vector3, face: Vector3)
	local cf = CFrame.lookAt(at, at + face)
	part(m, Vector3.new(8, 1, 7), cf * CFrame.new(0, 0.5, 0), CONCRETE, Enum.Material.Concrete, true)
	part(m, Vector3.new(7, 6, 6), cf * CFrame.new(0, 4, 0.5), ORANGE, nil, true)
	local win = part(m, Vector3.new(5.6, 2.4, 0.3), cf * CFrame.new(0, 5, -2.6), GLASS, Enum.Material.Glass)
	win.Transparency = 0.3
	part(m, Vector3.new(8.4, 0.6, 7.4), cf * CFrame.new(0, 7.3, 0.3), WHITE, nil, true)
	local num = part(m, Vector3.new(4, 1.6, 0.2), cf * CFrame.new(0, 6.2, -2.8), WHITE)
	words(num, "MARSHAL", NAVY, Enum.NormalId.Front, nil, family("Oswald", Enum.FontWeight.Bold), 20, 200)
	part(m, Vector3.new(0.3, 9, 0.3), cf * CFrame.new(4.2, 4.5, -2.5), STEEL_DARK, Enum.Material.Metal)
	part(m, Vector3.new(0.1, 2, 3), cf * CFrame.new(4.2, 8, -1), Color3.fromHex("#ffd400"), Enum.Material.Fabric)
end

local lamps: { BasePart } = {}

local function floodlight(m: Instance, at: Vector3, face: Vector3)
	local cf = CFrame.lookAt(at, at + face)
	local H = 44
	part(m, Vector3.new(4, 1.2, 4), cf * CFrame.new(0, 0.6, 0), CONCRETE, Enum.Material.Concrete, true)
	part(m, Vector3.new(1.6, H, 1.6), cf * CFrame.new(0, H / 2, 0), STEEL, Enum.Material.Metal, true)
	part(m, Vector3.new(12, 1, 1.2), cf * CFrame.new(0, H, 0), STEEL_DARK, Enum.Material.Metal)
	part(m, Vector3.new(12, 1, 1.2), cf * CFrame.new(0, H + 4, 0), STEEL_DARK, Enum.Material.Metal)
	for _, y in { H + 2, H + 6 } do
		for k = -2, 2 do
			local lamp = part(m, Vector3.new(2, 2, 0.8), cf * CFrame.new(k * 2.4, y, -0.9) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromHex("#fff6d8"))
			lamp:SetAttribute("Lamp", true)
			table.insert(lamps, lamp)
		end
	end
	-- Ladder up the side.
	part(m, Vector3.new(0.2, H - 2, 1.4), cf * CFrame.new(1, H / 2, 0), STEEL_DARK, Enum.Material.Metal)
end

local function roundTheLap()
	local rail, board = TrialScenery.kit.rail, TrialScenery.kit.board
	local P = R.PIT
	local ground = TOP - 0.2
	local L = R.LENGTH
	-- Every ~12 studs along the lap, each side: a barrier piece (armco where it's straight or on
	-- the inside of a bend, a tyre wall out past the gravel on the outside of one).
	local STEP = 12
	local n = math.ceil(L / STEP)
	local runs: { [number]: { any } } = { [-1] = {}, [1] = {} }
	for i = 0, n - 1 do
		local s0, s1 = L * i / n, L * (i + 1) / n
		for _, side in { -1, 1 } do
			local trap = R.trap((s0 + s1) / 2, side)
			local off = if trap then R.BARRIER else R.BARRIER_STRAIGHT
			local x0, z0, dx0, dz0 = R.at(s0)
			local x1, z1, dx1, dz1 = R.at(s1)
			local ax, az = x0 + -dz0 * side * off, z0 + dx0 * side * off
			local bx, bz = x1 + -dz1 * side * off, z1 + dx1 * side * off
			local mx, mz = (ax + bx) / 2, (az + bz) / 2
			-- Gaps: the pit lane (right of the main straight), the gate to the car park, the
			-- grandstand's front (its own catch fence stands there).
			local skip = false
			if side > 0 and math.abs(mx - R.START.x) < 60 and mz > P.z0 - 30 and mz < P.z1 + 30 then
				skip = true
			end
			if math.abs(mx - R.GATE.x) < R.GATE.w / 2 + 4 and mz < R.START.z - 300 and mz < 4900 then
				skip = true
			end
			table.insert(runs[side], { a = Vector3.new(ax, ground, az), b = Vector3.new(bx, ground, bz), trap = trap, skip = skip, i = i })
		end
	end
	for _, side in { -1, 1 } do
		local list = runs[side]
		for k, r in list do
			if r.skip then
				continue
			end
			local prev = list[(k - 2) % #list + 1]
			add("near", (r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, function(m)
				if r.trap then
					tyreWall(m, r.a, r.b, r.i)
				else
					rail(m, r.a, r.b)
				end
				-- Where a tyre wall meets a rail (or a gap starts), a stack of tyres closes it off.
				if prev.trap ~= r.trap or prev.skip then
					TrialScenery.kit.tyres(m, r.a, if side > 0 then RED else WHITE)
				end
			end)
		end
	end
	-- Sponsor boards behind the barriers, every ~140 studs, turned to the cars coming; marshal
	-- posts out past the tyre walls at each bend; floodlights round the outside.
	local rng = Random.new(77)
	local s = 40
	while s < L - 20 do
		local x, z, dx, dz = R.at(s)
		for _, side in { -1, 1 } do
			local trap = R.trap(s, side)
			local off = (if trap then R.BARRIER else R.BARRIER_STRAIGHT) + 8
			local bx, bz = x + -dz * side * off, z + dx * side * off
			local d = R.nearest(bx, bz)
			local gs = R.GRANDSTAND
			local onStand = bx > gs.x0 - 12 and bz > gs.z0 - 10 and bz < gs.z1 + 10
			local inPits = side > 0 and math.abs(bx - R.START.x) < 90 and bz > R.PIT.z0 - 40 and bz < R.PIT.z1 + 40
			if d > off - 4 and not onStand and not inPits and rng:NextNumber() < 0.8 then
				local seed = rng:NextInteger(1, 1e6)
				add("near", bx, bz, function(m)
					-- Turned toward the cars coming: back along the lap and in toward it.
					board(m, Vector3.new(bx, ground, bz), Vector3.new(-dx * 0.7 + dz * side * 0.7, 0, -dz * 0.7 - dx * side * 0.7), Random.new(seed))
				end)
			end
		end
		s += 140
	end
	for _, p in R.PIECES do
		if p.kind ~= "arc" then
			continue
		end
		local a = p.a0 + p.da * 0.5
		local out = p.r + R.BARRIER + 14
		local x, z = p.cx + math.cos(a) * out, p.cz + math.sin(a) * out
		local d = R.nearest(x, z)
		if d > R.BARRIER + 6 then
			add("near", x, z, function(m)
				marshal(m, Vector3.new(x, ground, z), Vector3.new(-math.cos(a), 0, -math.sin(a)))
			end)
		end
	end
	local fs = 100
	while fs < L do
		local x, z, dx, dz = R.at(fs)
		for _, side in { -1, 1 } do
			local trap = R.trap(fs, side)
			local off = (if trap then R.BARRIER else R.BARRIER_STRAIGHT) + 22
			local fx, fz = x + -dz * side * off, z + dx * side * off
			local d = R.nearest(fx, fz)
			local gs = R.GRANDSTAND
			local blocked = (fx > gs.x0 - 20 and fz > gs.z0 - 20 and fz < gs.z1 + 20)
				or (side > 0 and math.abs(fx - R.START.x) < 120 and fz > R.PIT.z0 - 40 and fz < R.PIT.z1 + 40)
			if d > off - 6 and not blocked and (math.floor(fs / 100) + side) % 3 == 0 then
				add("mid", fx, fz, function(m)
					floodlight(m, Vector3.new(fx, ground, fz), Vector3.new(dz * side, 0, -dx * side))
				end)
			end
		end
		fs += 260
	end
end

-- ---------------------------------------------------------------------------------------------
-- The footbridge over the back straight, the car park and its gate arch, the paddock

local function bridge()
	local s = R.BRIDGE_S
	local x, z, dx, dz = R.at(s)
	local rx, rz = -dz, dx
	add("base", x, z, function(m)
		local span = (R.BARRIER_STRAIGHT + 6) * 2
		local H = 22
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x + rx, TOP, z + rz))
		-- Towers either side, a deck across with railings, and a sponsor's name on both faces.
		for _, e in { -1, 1 } do
			local t = cf * CFrame.new(0, 0, e * span / 2)
			part(m, Vector3.new(10, H + 8, 8), t * CFrame.new(0, (H + 8) / 2, 0), CONCRETE, Enum.Material.Concrete, true)
			part(m, Vector3.new(10.6, 1.2, 8.6), t * CFrame.new(0, H + 8.6, 0), RED)
			-- Stairs down the tower's outside.
			for k = 0, 10 do
				local y = H - k * 2
				part(m, Vector3.new(4, 1, 2.2), t * CFrame.new(-7, y, e * (k * 2 - 8)), CONCRETE_DARK, Enum.Material.Concrete, true)
			end
		end
		local deck = part(m, Vector3.new(10, 3, span), cf * CFrame.new(0, H + 1.5, 0), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
		deck.Name = "Deck"
		for _, e in { -1, 1 } do
			local face = part(m, Vector3.new(0.4, 6, span - 10), cf * CFrame.new(e * 5.2, H + 3.6, 0), NAVY)
			words(face, "🏁 ZOOMBERRY BRIDGE 🍓", Color3.fromHex("#ff4d8d"), if e < 0 then Enum.NormalId.Left else Enum.NormalId.Right, WHITE, family("Bangers"), 10, 900)
			part(m, Vector3.new(0.3, 0.3, span), cf * CFrame.new(e * 4.6, H + 7.2, 0), STEEL, Enum.Material.Metal)
		end
		part(m, Vector3.new(10.6, 0.8, span + 1), cf * CFrame.new(0, H + 7.7, 0), RED)
	end)
end

local function carPark()
	local C = R.CARPARK
	local w = C.x1 - C.x0
	local pieces = math.ceil(w / 180)
	for q = 0, pieces - 1 do
		local xa = C.x0 + w * q / pieces
		local xb = C.x0 + w * (q + 1) / pieces
		local xm = (xa + xb) / 2
		add("base", xm, (C.z0 + C.z1) / 2, function(m)
			slab(m, xm, (C.z0 + C.z1) / 2, 1, 0, xb - xa, C.z1 - C.z0, PIT_ASPHALT)
		end)
		add("near", xm, (C.z0 + C.z1) / 2, function(m)
			-- Bays: white marks in two rows either side of the aisle (raised 0.3, as the grid's).
			local x = xa + 6
			while x < xb - 3 do
				for _, zz in { C.z0 + 14, C.z1 - 14 } do
					part(m, Vector3.new(0.6, 0.4, 24), CFrame.new(x, TOP + 0.1, zz), WHITE)
				end
				x += 14
			end
		end)
	end
	-- The lane through the gate to the bottom straight.
	local gz0, gz1 = C.z1, 4900 - R.EDGE
	add("base", R.GATE.x, (gz0 + gz1) / 2, function(m)
		slab(m, R.GATE.x, (gz0 + gz1) / 2, 0, 1, gz1 - gz0, R.GATE.w, PIT_ASPHALT)
	end)
	-- The entrance arch over the road in, at the car park's corner.
	local ax, az = C.x0 - 30, R.ROAD_IN[#R.ROAD_IN][2]
	add("base", ax, az, function(m)
		local cf = CFrame.lookAt(Vector3.new(ax, TOP, az), Vector3.new(ax + 1, TOP, az))
		local span, H = 50, 30
		for _, e in { -1, 1 } do
			for k = 0, 6 do
				for c = 0, 1 do
					local white = (k + c) % 2 == 0
					part(m, Vector3.new(3, 4, 3), cf * CFrame.new(e * span / 2 + (c - 0.5) * 3, 2 + k * 4, 0), if white then WHITE else NAVY, nil, true)
				end
			end
			part(m, Vector3.new(8, 2, 8), cf * CFrame.new(e * span / 2, H, 0), RED)
		end
		local beam = part(m, Vector3.new(span + 8, 9, 2.4), cf * CFrame.new(0, H - 2, 0), RED)
		words(beam, "🏁 CARTOPIA RACEWAY", WHITE, Enum.NormalId.Back, NAVY, nil, 16, 1200)
		local back = part(m, Vector3.new(span + 8, 9, 0.2), cf * CFrame.new(0, H - 2, 1.3), RED)
		words(back, "FARM LOOP", WHITE, Enum.NormalId.Front, NAVY, nil, 16, 900)
	end)
	-- A sign where the road in leaves the Farm Loop.
	local sx, sz = R.ROAD_IN[1][1] + 30, R.ROAD_IN[1][2] - 30
	add("mid", sx, sz, function(m)
		local cf = CFrame.lookAt(Vector3.new(sx, TOP, sz), Vector3.new(sx - 1, TOP, sz))
		for _, e in { -1, 1 } do
			part(m, Vector3.new(0.8, 16, 0.8), cf * CFrame.new(e * 9, 8, 0), STEEL_DARK, Enum.Material.Metal)
		end
		local b = part(m, Vector3.new(22, 9, 0.6), cf * CFrame.new(0, 14, 0), Color3.fromHex("#1e63c6"))
		words(b, "🏁 RACEWAY ➜", WHITE, Enum.NormalId.Back, NAVY, nil, 16, 900)
		local b2 = part(m, Vector3.new(22, 9, 0.2), cf * CFrame.new(0, 14, -0.4), Color3.fromHex("#1e63c6"))
		words(b2, "🏁 RACEWAY", WHITE, Enum.NormalId.Front, NAVY, nil, 16, 900)
	end)
end

-- Team trucks parked in the paddock behind the garages, and the podium.
local function paddock()
	local P = R.PADDOCK
	local G = R.GARAGE
	for i, t in TEAMS do
		if i > 6 then
			break
		end
		local z = P.z0 + 30 + (i - 1) * 38
		if z > P.z1 - 20 then
			break
		end
		local x = G.x0 - 32
		add("mid", x, z, function(m)
			local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
			local cf = CFrame.new(x, TOP, z) * CFrame.Angles(0, math.pi / 2, 0)
			-- Trailer: a long box in team colours, a stripe and the team's name; cab in front.
			local box = part(m, Vector3.new(9, 11, 40), cf * CFrame.new(0, 7.5, -4), col, nil, true)
			words(box, t[1], col2, Enum.NormalId.Right, NAVY, nil, 10, 300)
			part(m, Vector3.new(9.1, 1.2, 40), cf * CFrame.new(0, 4.6, -4), col2)
			part(m, Vector3.new(8.6, 1.6, 40), cf * CFrame.new(0, 1.8, -4), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(9, 8, 9), cf * CFrame.new(0, 5.6, 21), col, nil, true)
			local ws = part(m, Vector3.new(8, 3, 0.3), cf * CFrame.new(0, 7.4, 25.6), GLASS, Enum.Material.Glass)
			ws.Transparency = 0.3
			part(m, Vector3.new(9.2, 1.2, 1), cf * CFrame.new(0, 2, 25.8), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
			for _, wz in { -18, -12, 17, 22 } do
				for _, e in { -1, 1 } do
					part(m, Vector3.new(1.4, 3.6, 3.6), cf * CFrame.new(e * 4.2, 1.8, wz) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#1c1c1c"), nil, false, Enum.PartType.Cylinder)
				end
			end
			-- An awning out the side.
			part(m, Vector3.new(10, 0.4, 24), cf * CFrame.new(9, 11, -4) * CFrame.Angles(0, 0, math.rad(8)), col2)
		end)
	end
	-- The podium: 2, 1, 3 steps, a backdrop in the raceway's colours with its name; the winners'
	-- names over the steps are the server's (server/Raceway: plates Podium1..3).
	local px, pz = R.PODIUM.x, R.PODIUM.z
	add("mid", px, pz, function(m)
		local cf = CFrame.lookAt(Vector3.new(px, TOP, pz), Vector3.new(px + 1, TOP, pz))
		part(m, Vector3.new(60, 1, 26), cf * CFrame.new(0, 0.5, 0), NAVY, nil, true)
		for k, st in { { -14, 8, "2", Color3.fromHex("#cfd8dc") }, { 0, 12, "1", Color3.fromHex("#ffd23f") }, { 14, 5, "3", Color3.fromHex("#d7955b") } } do
			local block = part(m, Vector3.new(13, st[2], 10), cf * CFrame.new(st[1], 1 + st[2] / 2, 2), st[4], nil, true)
			words(block, st[3], NAVY, Enum.NormalId.Front, WHITE, nil, 12, 400)
			local _ = k
		end
		-- The backdrop: red, with the raceway's name on a band above the winners' names.
		part(m, Vector3.new(56, 30, 1), cf * CFrame.new(0, 16, 9), RED)
		local band = part(m, Vector3.new(50, 6, 0.4), cf * CFrame.new(0, 27, 8.3), NAVY)
		words(band, "🏆 CARTOPIA RACEWAY", WHITE, Enum.NormalId.Front, nil, nil, 10, 600)
		for _, e in { -1, 1 } do
			part(m, Vector3.new(1, 34, 1), cf * CFrame.new(e * 28, 17, 9), STEEL_DARK, Enum.Material.Metal)
		end
	end)
end

-- Trees round the raceway, on its grass and just outside it (real models, by distance).
local function trees()
	local B = R.BOX
	local rng = Random.new(4242)
	local spacing = 46
	local x = B.x0 - 110
	while x < math.min(B.x1 + 160, 6270) do
		local z = B.z0 - 140
		while z < math.min(B.z1 + 150, 6270) do
			local px, pz = x + rng:NextNumber(-14, 14), z + rng:NextNumber(-14, 14)
			local d = R.nearest(px, pz)
			local inside = R.insideLoop(px, pz)
			local out = R.distance(px, pz)
			local ok = d > R.BARRIER + 20 and out < 60
			if ok then
				-- Off the stands, pits, paddock, car park, road in, bridge.
				for _, b in R.AREAS do
					if px > b[1] - 12 and px < b[2] + 12 and pz > b[3] - 12 and pz < b[4] + 12 then
						ok = false
					end
				end
				local P = R.PADDOCK
				if px > P.x0 - 20 and px < R.PIT.x1 + 10 and pz > P.z0 - 20 and pz < R.PIT.z1 + 30 then
					ok = false
				end
				if math.abs(pz - R.ROAD_IN[#R.ROAD_IN][2]) < 40 and px < R.CARPARK.x0 + 10 then
					ok = false
				end
				if math.abs(px - R.PODIUM.x) < 50 and math.abs(pz - R.PODIUM.z) < 40 then
					ok = false
				end
			end
			if ok and (not inside or rng:NextNumber() < 0.5) and rng:NextNumber() < 0.7 then
				local pine = rng:NextNumber() < 0.45
				local scale = rng:NextNumber(3.4, 5.2)
				local turn = rng:NextNumber(0, math.pi * 2)
				local tx, tz = px, pz
				add("mid", tx, tz, function(m)
					TrialScenery.kit.plant(m, if pine then "pine@1" else "tree@1", Vector3.new(tx, R.GROUND, tz), turn, scale)
				end)
			end
			z += spacing
		end
		x += spacing
	end
end

-- ---------------------------------------------------------------------------------------------

local planned = false
local function plan()
	if planned then
		return
	end
	planned = true
	trackSurface()
	gridSlots()
	pitLane()
	garages()
	grandstand()
	stands()
	roundTheLap()
	bridge()
	carPark()
	paddock()
	trees()
end
Raceway.plan = plan
Raceway.cells = cells

-- The night: floodlights glow from dusk to dawn.
local function night(): boolean
	local t = Lighting.ClockTime
	return t < 6.6 or t > 17.8
end

-- Starts drawing near the camera. Returns the step (for tools/emulate): (eye, all?) -> (); all
-- builds every cell in reach at once.
function Raceway.attach(): (eye: Vector3, all: boolean?) -> ()
	plan()
	local folder = Instance.new("Folder")
	folder.Name = "Raceway"
	folder.Parent = workspace
	local built: { [string]: Model } = {}
	local lit: boolean? = nil
	local function ready(): boolean
		return Builder.complete("tree@1") and Builder.complete("pine@1")
	end
	return function(eye: Vector3, all: boolean?)
		local phone = workspace.CurrentCamera and math.min(workspace.CurrentCamera.ViewportSize.X, workspace.CurrentCamera.ViewportSize.Y) < 700
		local scale = if phone then 0.8 else 1
		local high = eye.Y > TOP_Y
		local budget = if all then math.huge else PER_STEP
		for key, c in cells do
			local d = math.sqrt((c.x - eye.X) ^ 2 + (c.z - eye.Z) ^ 2)
			for tier, fns in c.tiers do
				if #fns == 0 then
					continue
				end
				local k = key .. "/" .. tier
				local reach = REACH[tier] * scale
				local have = built[k]
				if have then
					if high or d > reach * KEEP then
						have:Destroy()
						built[k] = nil
					end
				elseif not high and d < reach and budget > 0 and (tier ~= "mid" or ready()) then
					budget -= 1
					local m = Instance.new("Model")
					m.Name = k
					for _, fn in fns do
						fn(m)
					end
					m.Parent = folder
					built[k] = m
				end
			end
		end
		-- Lamps on at night (only those still here).
		local on = night()
		if on ~= lit then
			lit = on
		end
		local keep = {}
		for _, l in lamps do
			if l.Parent then
				table.insert(keep, l)
				local want = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if l.Material ~= want then
					l.Material = want
				end
			end
		end
		lamps = keep
	end
end

function Raceway.start()
	task.spawn(function()
		local step = Raceway.attach()
		local wait = 0
		RunService.Heartbeat:Connect(function(dt: number)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.4
			local cam = workspace.CurrentCamera
			if cam then
				step(cam.CFrame.Position)
			end
		end)
	end)
end

return Raceway
