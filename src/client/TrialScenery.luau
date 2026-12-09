--!strict
-- The time trial routes dressed as race tracks (shared/TrialRoutes), so driving one feels like a
-- level rather than an empty road through a field: red and white barriers along both kerbs, a
-- thick wall of trees behind them, sponsor boards (invented brands) and a grandstand full of
-- fans on the outside of every bend and beside every start gate.
--
-- All drawn here on the client, in chunks along each route, only near the camera (like the
-- verges in client/WorldLife), and only at driving or walking height. Nothing goes on a town
-- square, a town's road out (shared/TownLink) or the hub's attractions. Plain parts, nothing flat
-- laid on the ground (no z-fighting).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrialRoutes = require(Shared:WaitForChild("TrialRoutes")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local TownSquare = require(Shared:WaitForChild("TownSquare")) :: any
local TownLink = require(Shared:WaitForChild("TownLink")) :: any
local StuntPark = require(Shared:WaitForChild("StuntPark")) :: any
local SoccerField = require(Shared:WaitForChild("SoccerField")) :: any
local MotorRow = require(Shared:WaitForChild("MotorRow")) :: any
local HubEvents = require(Shared:WaitForChild("HubEvents")) :: any

local TrialScenery = {}

local CHUNK = 350 -- studs of route per chunk
local NEAR, FAR = 800, 1100 -- chunks within NEAR of the camera are built, past FAR cleared
local NEAR_PHONE = 650
local TOP_Y = 500 -- above this (the town or claim view), none is drawn
local KERB = 3
local BAR_LEN, BAR_H, BAR_T = 20, 2.4, 1.2
local TREE_GAP, TREE_GAP_PHONE = 34, 50

local LEAVES: { [string]: { string } } = {
	fall = { "#d84315", "#ef6c00", "#f9a825", "#c62828", "#2e7d32" },
	winter = { "#eceff1", "#cfd8dc", "#2e5d3a" },
	spring = { "#7cb342", "#9ccc65", "#f8bbd0", "#558b2f" },
	summer = { "#558b2f", "#689f38", "#33691e", "#7cb342" },
}
local SPONSORS = {
	{ "ZOOMBERRY", "#e91e63", "#ffffff" },
	{ "TURBO TOAST", "#ff9800", "#3e2723" },
	{ "GEARHEAD GUM", "#00bcd4", "#ffffff" },
	{ "NITRO NOODLES", "#ffeb3b", "#d32f2f" },
	{ "PISTON PIZZA", "#4caf50", "#ffffff" },
	{ "SKIDDY SODA", "#3f51b5", "#ffeb3b" },
}
local FANS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#ffffff", "#00acc1", "#f06292" }
local RED, WHITE = Color3.fromHex("#e53935"), Color3.fromHex("#f5f5f5")
local INK = Color3.fromHex("#263238")

type Leg = { route: any, ax: number, az: number, dx: number, dz: number, len: number, from: number, to: number, legIndex: number }
type Chunk = { key: string, leg: Leg, s0: number, s1: number, mx: number, mz: number }

local function phone(): boolean
	local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	return math.min(v.X, v.Y) < 700
end

-- Whether something `pad` across at (x, z) would sit on a town square, a town's road out or the
-- hub's attractions.
local function blocked(x: number, z: number, pad: number): boolean
	return TownSquare.covers(x, z, pad)
		or TownLink.covers(x, z, pad)
		or StuntPark.inside(x, z, pad)
		or SoccerField.inside(x, z, pad)
		or MotorRow.inside(x, z, pad)
		or HubEvents.onLot(x, z, pad)
		or HubEvents.nearArch(x, z)
		or (math.abs(x) < 330 and math.abs(z) < 330) -- the hub's square
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, collide: boolean?, shape: Enum.PartType?, material: Enum.Material?): Part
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

-- A low-poly tree (as client/WorldLife's): a trunk and a round crown. Two parts.
local function tree(parent: Instance, p: Vector3, size: number, rng: Random)
	local leaves = LEAVES[Catalog.SEASON or "summer"] or LEAVES.summer
	part(parent, Vector3.new(size * 0.6, size * 0.16, size * 0.16), CFrame.new(p + Vector3.new(0, size * 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#6d4c41"), true, Enum.PartType.Cylinder)
	part(parent, Vector3.new(size * 0.85, size * 0.85, size * 0.85), CFrame.new(p + Vector3.new(0, size * 0.85, 0)), Color3.fromHex(leaves[rng:NextInteger(1, #leaves)]), false, Enum.PartType.Ball)
end

-- A sponsor board on two legs, facing the road. `face` looks from the board toward the road.
local function board(parent: Instance, at: Vector3, face: CFrame, rng: Random)
	local s = SPONSORS[rng:NextInteger(1, #SPONSORS)]
	local cf = CFrame.lookAt(at, at + face.LookVector)
	for _, side in { -1, 1 } do
		part(parent, Vector3.new(1, 8, 1), cf * CFrame.new(side * 10, 4, 0), INK)
	end
	local b = part(parent, Vector3.new(24, 7, 0.8), cf * CFrame.new(0, 10.5, 0), Color3.fromHex(s[2]))
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 14
	g.LightInfluence = 0
	g.MaxDistance = 500
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = s[1]
	l.TextScaled = true
	l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	l.TextColor3 = Color3.fromHex(s[3])
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.05, 0), UDim.new(0.05, 0)
	pad.Parent = l
	l.Parent = g
	g.Parent = b
end

-- A grandstand of three steps with a roof, its seats full of fans, facing the road. `at` is the
-- middle of its front edge; `inward` points to the road.
local function stand(parent: Instance, at: Vector3, inward: Vector3, color: Color3, rng: Random)
	local cf = CFrame.lookAt(at, at + inward)
	local W, STEP_D, STEP_H = 46, 6, 3
	for i = 0, 2 do
		local h = (i + 1) * STEP_H
		part(parent, Vector3.new(W, h, STEP_D), cf * CFrame.new(0, h / 2, i * STEP_D + STEP_D / 2), if i % 2 == 0 then Color3.fromHex("#cfd8dc") else Color3.fromHex("#b0bec5"), true)
		-- A row of fans on the step, some standing up.
		local x = -W / 2 + 2.5
		while x < W / 2 - 2 do
			local tall = if rng:NextNumber() < 0.3 then 3.6 else 2.6
			part(parent, Vector3.new(1.6, tall, 1.4), cf * CFrame.new(x + rng:NextNumber(-0.4, 0.4), h + tall / 2, i * STEP_D + STEP_D / 2), Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]))
			x += rng:NextNumber(3.8, 5)
		end
	end
	local back = 3 * STEP_D
	part(parent, Vector3.new(W, 16, 1.2), cf * CFrame.new(0, 8, back + 0.6), color, true)
	for _, side in { -1, 1 } do
		part(parent, Vector3.new(1.2, 18, 1.2), cf * CFrame.new(side * (W / 2 - 0.6), 9, 0.6), INK)
	end
	part(parent, Vector3.new(W + 4, 1.2, back + 4), cf * CFrame.new(0, 18.6, back / 2), color)
	part(parent, Vector3.new(W + 4, 1.4, 0.6), cf * CFrame.new(0, 17.6, -1.4), WHITE, false, nil, Enum.Material.Neon)
end

-- Every route leg, in route order.
local function legs(pitch: number): { Leg }
	local out: { Leg } = {}
	for _, r in TrialRoutes.LIST do
		local cs = TrialRoutes.corners(r, pitch)
		for i = 2, #cs do
			local ax, az = cs[i - 1][1], cs[i - 1][2]
			local bx, bz = cs[i][1], cs[i][2]
			local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
			if len > 1 then
				table.insert(out, { route = r, ax = ax, az = az, dx = (bx - ax) / len, dz = (bz - az) / len, len = len, from = 0, to = len, legIndex = i })
			end
		end
	end
	return out
end

-- Whether a spot at v along a road (x or z) is within `half` of a road crossing it, or of a hub
-- spoke (nothing is put across a road that crosses this one).
local function crossing(v: number, pitch: number, half: number): boolean
	local k = v / pitch + 0.5
	local nearest = (math.floor(k + 0.5) - 0.5) * pitch
	return math.abs(v - nearest) < half + KERB + 6 or math.abs(v) < half + KERB + 6
end

local function buildChunk(c: Chunk, top: number, half: number, pitch: number, folder: Instance): Model
	local m = Instance.new("Model")
	m.Name = c.key
	local leg = c.leg
	local rng = Random.new(#c.key * 7919 + math.floor(c.s0) * 31 + leg.legIndex)
	local ground = top - 0.4
	local rx, rz = -leg.dz, leg.dx -- right of the way the route goes
	local function at(s: number, side: number, out: number): Vector3
		return Vector3.new(leg.ax + leg.dx * s + rx * side * (half + out), ground, leg.az + leg.dz * s + rz * side * (half + out))
	end
	local alongX = math.abs(leg.dx) > 0.5
	for _, side in { -1, 1 } do
		-- Barriers just past the kerb, red and white blocks.
		local s = c.s0
		local n = 0
		while s < c.s1 do
			local p = at(s + BAR_LEN / 2, side, KERB + 0.6 + BAR_T / 2)
			local v = if alongX then p.X else p.Z
			if not crossing(v, pitch, half) and not blocked(p.X, p.Z, 6) then
				part(m, Vector3.new(BAR_T, BAR_H, BAR_LEN), CFrame.lookAt(p + Vector3.new(0, BAR_H / 2, 0), p + Vector3.new(0, BAR_H / 2, 0) + Vector3.new(leg.dx, 0, leg.dz)), if n % 2 == 0 then RED else WHITE, true)
			end
			n += 1
			s += BAR_LEN
		end
		-- Sponsor boards every so often.
		local b = c.s0 + rng:NextNumber(40, 140)
		while b < c.s1 - 20 do
			local p = at(b, side, 12)
			local v = if alongX then p.X else p.Z
			if not crossing(v, pitch, half + 14) and not blocked(p.X, p.Z, 14) then
				board(m, p, CFrame.lookAt(p, p - Vector3.new(rx * side, 0, rz * side)), rng)
			end
			b += rng:NextNumber(150, 230)
		end
		-- A wall of trees behind, in two staggered rows.
		local gap = if phone() then TREE_GAP_PHONE else TREE_GAP
		for row = 0, 1 do
			local t = c.s0 + rng:NextNumber(0, gap) + row * gap / 2
			while t < c.s1 do
				local out = (if row == 0 then 28 else 52) + rng:NextNumber(0, 18)
				local p = at(t + rng:NextNumber(-5, 5), side, out)
				local v = if alongX then p.X else p.Z
				if not crossing(v, pitch, half + out + 10) and not blocked(p.X, p.Z, 14) then
					tree(m, p, rng:NextNumber(18, 30), rng)
				end
				t += gap
			end
		end
	end
	-- A grandstand on the outside of the bend at this leg's end, and beside the start gate.
	if c.s1 >= leg.len - 1e-3 then
		local nextLeg = (TrialScenery :: any)._next[leg]
		if nextLeg then
			local ox, oz = leg.dx - nextLeg.dx, leg.dz - nextLeg.dz
			local om = math.sqrt(ox * ox + oz * oz)
			if om > 0.5 then
				ox, oz = ox / om, oz / om
				local cx, cz = leg.ax + leg.dx * leg.len, leg.az + leg.dz * leg.len
				-- Outside the corner, diagonally out from the crossroads, its front corners clear
				-- of both roads' kerbs.
				local r = (half + KERB + 4) * math.sqrt(2) + 23
				local p = Vector3.new(cx + ox * r, ground, cz + oz * r)
				if not blocked(p.X, p.Z, 30) then
					stand(m, p, Vector3.new(-ox, 0, -oz), Color3.fromHex(leg.route.color), rng)
				end
			end
		end
	end
	if c.s0 < 1e-3 and leg.legIndex == 2 then
		-- Beside the start gate, across the road from its board.
		local p = at(30, -1, 34)
		if not blocked(p.X, p.Z, 30) then
			stand(m, p, Vector3.new(rx, 0, rz), Color3.fromHex(leg.route.color), rng)
		end
	end
	m.Parent = folder
	return m
end

-- Starts drawing near the camera. Returns the step (for tools/emulate/trials.luau): (eye) -> ().
function TrialScenery.attach(world: Instance): (eye: Vector3) -> ()
	local pitch = (world:GetAttribute("Pitch") :: number?) or 1400
	local half = ((world:GetAttribute("RoadWidth") :: number?) or 44) / 2
	local top = (world:GetAttribute("RoadTop") :: number?) or -0.5
	local all = legs(pitch)
	local nextOf: { [Leg]: Leg } = {}
	for i = 1, #all - 1 do
		if all[i].route == all[i + 1].route then
			nextOf[all[i]] = all[i + 1]
		end
	end
	;(TrialScenery :: any)._next = nextOf
	local chunks: { Chunk } = {}
	-- Where routes share a road, only the first one dresses it.
	local function shared(li: number, x: number, z: number): boolean
		for j = 1, li - 1 do
			local o = all[j]
			local t = (x - o.ax) * o.dx + (z - o.az) * o.dz
			local off = math.abs((x - o.ax) * -o.dz + (z - o.az) * o.dx)
			if off < 1 and t > -1 and t < o.len + 1 then
				return true
			end
		end
		return false
	end
	for li, leg in all do
		local pieces = math.max(1, math.ceil(leg.len / CHUNK))
		for q = 0, pieces - 1 do
			local s0, s1 = leg.len * q / pieces, leg.len * (q + 1) / pieces
			local mid = (s0 + s1) / 2
			if shared(li, leg.ax + leg.dx * mid, leg.az + leg.dz * mid) then
				continue
			end
			table.insert(chunks, { key = `{leg.route.id}:{li}:{q}`, leg = leg, s0 = s0, s1 = s1, mx = leg.ax + leg.dx * mid, mz = leg.az + leg.dz * mid })
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "TrialScenery"
	folder.Parent = workspace
	local built: { [string]: Model } = {}
	return function(eye: Vector3)
		local near = if eye.Y > TOP_Y then -1 else (if phone() then NEAR_PHONE else NEAR)
		for _, c in chunks do
			local d = math.sqrt((c.mx - eye.X) ^ 2 + (c.mz - eye.Z) ^ 2)
			if built[c.key] then
				if d > FAR or near < 0 then
					built[c.key]:Destroy()
					built[c.key] = nil
				end
			elseif d < near then
				built[c.key] = buildChunk(c, top, half, pitch, folder)
			end
		end
	end
end

function TrialScenery.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		local step = TrialScenery.attach(world)
		local wait = 0
		RunService.Heartbeat:Connect(function(dt: number)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.5
			local cam = workspace.CurrentCamera
			if cam then
				step(cam.CFrame.Position)
			end
		end)
	end)
end

return TrialScenery
