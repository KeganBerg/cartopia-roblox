--!strict
-- A race's checkpoints: a slim gate standing over the road (Kegan, 2026-12-28, of the glowing rings
-- that stood here before: replaced with something that belongs on a street). Two lattice posts on
-- weighted feet at the kerbs, a banner between them in the race's colour with the checkpoint's
-- number, reflective bands and little pennants on top; the last one is chequered and says FINISH.
-- The start and finish arches of the street race (server/TrialGates) are its bigger sisters.
--
-- In the cities a gate stands square across the street's own middle, its posts on the sidewalks
-- between the lamps and trees, never in a crossing. Drawn on this device alone (client/Trials: the
-- next two), nothing to hit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any

local RaceGates = {}

RaceGates.HIGH = 15 -- under the banner (studs)
RaceGates.HALF = 17 -- a post from the road's middle, out of the cities
RaceGates.PAST_KERB = 2.4 -- and past the kerb in them
RaceGates.SLOT = 28 -- the sidewalks' lamps and trees stand this far apart: a gate goes midway
RaceGates.CLEAR = 29 -- never nearer a crossing's middle than this

local INK = Color3.fromHex("#1b2238")
local STEEL = Color3.fromHex("#c9d2de")
local WHITE = Color3.new(1, 1, 1)

export type Spot = { at: Vector3, dir: Vector3, half: number, city: boolean }

-- Where the gate for checkpoint p ({ x, y, z, dx, dz }) stands (half: a road's own, if known).
function RaceGates.spot(p: { number }, half: number?): Spot
	local dir = Vector3.new(p[4], 0, p[5])
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, -1)
	local at = Vector3.new(p[1], p[2], p[3])
	local d = CityStreets.at(p[1], p[3], 4)
	if d and math.abs(p[2] - d.y) < 8 then
		local x, z = CityStreets.toLocal(d, p[1], p[3])
		local dx, dz = CityStreets.toLocal(d, dir.X, dir.Z)
		local along = if math.abs(dx) >= math.abs(dz) then "x" else "z"
		local s, across = if along == "x" then x else z, if along == "x" then z else x
		local line, near = 0, math.huge
		for _, l in if along == "x" then d.zs else d.xs do
			if math.abs(l - across) < near then
				line, near = l, math.abs(l - across)
			end
		end
		if near < d.kerb + 8 then
			-- The block it's in, and the nearest gap between its lamps and trees clear of the crossings.
			local crosses = if along == "x" then d.xs else d.zs
			local best, off = s, math.huge
			for k = 2, #crosses do
				local a, b = crosses[k - 1], crosses[k]
				if s > a - 60 and s < b + 60 then
					local mid = (a + b) / 2
					local n = math.floor(((b - a) / 2 - RaceGates.CLEAR) / RaceGates.SLOT)
					for q = -n, n do
						local v = mid + q * RaceGates.SLOT
						if math.abs(v - s) < off then
							best, off = v, math.abs(v - s)
						end
					end
				end
			end
			local wx, wz = CityStreets.toWorld(d, if along == "x" then best else line, if along == "x" then line else best)
			local sx, sz = CityStreets.toWorld(d, if along == "x" then math.sign(dx) else 0, if along == "x" then 0 else math.sign(dz))
			return { at = Vector3.new(wx, d.y, wz), dir = Vector3.new(sx, 0, sz), half = CityStreets.halfAt(d, along, line, best) + RaceGates.PAST_KERB, city = true }
		end
	end
	local own = half or RaceGates.HALF
	-- (Velora's highway: square over its deck, the posts past its edges.)
	local u, v = Metro.toCity(p[1], p[3])
	if math.abs(u) < Metro.HIGHWAY_HALF and v < Metro.V0 and v > Metro.HIGHWAY_FROM and math.abs(p[2] - Metro.highwayY(v)) < 8 then
		local x, z = Metro.toWorld(0, v)
		at = Vector3.new(x, p[2], z)
		own = Metro.HIGHWAY_HALF + 1.5
	end
	return { at = at, dir = dir, half = own, city = false }
end

-- Whether checkpoint p is in the Hollow Peak Tunnel (or right at its mouth).
function RaceGates.tunnel(p: { number }): boolean
	local T = Landscape.TUNNEL
	local dx, dz = T.x1 - T.x0, T.z1 - T.z0
	local s = ((p[1] - T.x0) * dx + (p[3] - T.z0) * dz) / T.len
	local c = math.abs((p[1] - T.x0) * dz - (p[3] - T.z0) * dx) / T.len
	return s > -14 and s < T.len + 14 and c < T.HALF + 6
end

local function part(m: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

local function words(p: BasePart, face: Enum.NormalId, text: string, size: number)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 0
	g.MaxDistance = 700
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextSize = size
	l.TextColor3 = WHITE
	l.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	local s = Instance.new("UIStroke")
	s.Thickness = 5
	s.Color = INK
	s.Parent = l
	SignText.mark(l)
	l.Parent = g
	g.Parent = p
end

-- A gate at `spot`, in the race's colour. text: on its banner.
function RaceGates.build(parent: Instance, spot: Spot, color: Color3, text: string, finish: boolean): Model
	local m = Instance.new("Model")
	m.Name = "RaceGate"
	local dir = spot.dir
	-- (Turned by its heading, not CFrame.lookAt, which the previews' Lune turns the other way.)
	local base = CFrame.new(spot.at) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0)
	local H, W = RaceGates.HIGH, spot.half
	local dark = color:Lerp(INK, 0.62)
	local TOP = H + 4.6
	for _, s in { -1, 1 } do
		local at = base * CFrame.new(s * W, 0, 0)
		-- The foot: a weighted block with a rubber lip (and, on open ground, a pile into the slope).
		part(m, "Lip", Vector3.new(2.9, 0.5, 3.7), at * CFrame.new(0, 0.55, 0), INK, Enum.Material.Rubber)
		part(m, "Foot", Vector3.new(2.3, 1.1, 3.1), at * CFrame.new(0, 1.3, 0), color)
		if not spot.city then
			part(m, "Pile", Vector3.new(1.6, 8, 1.6), at * CFrame.new(0, -3.6, 0), INK)
		end
		-- The post: four thin rails with rungs zigzagging up between them.
		for _, x in { -0.42, 0.42 } do
			for _, z in { -0.42, 0.42 } do
				part(m, "Rail", Vector3.new(0.2, TOP - 1.8, 0.2), at * CFrame.new(x, 1.8 + (TOP - 1.8) / 2, z), STEEL, Enum.Material.Metal)
			end
		end
		local RUNGS = 9
		local step = (H - 2.2) / RUNGS
		for k = 1, RUNGS do
			local tilt = if k % 2 == 0 then 1 else -1
			local len = math.sqrt(0.84 ^ 2 + step ^ 2)
			for _, z in { -0.42, 0.42 } do
				part(m, "Rung", Vector3.new(0.12, len, 0.12), at * CFrame.new(0, 2 + (k - 0.5) * step, z) * CFrame.Angles(0, 0, tilt * math.atan2(0.84, step)), STEEL, Enum.Material.Metal)
			end
		end
		-- Sleeves in the race's colour with a white reflective band, low and high.
		for _, y in { 4.6, H - 1.2 } do
			part(m, "Sleeve", Vector3.new(1.16, 1.9, 1.16), at * CFrame.new(0, y, 0), color)
			part(m, "Band", Vector3.new(1.22, 0.42, 1.22), at * CFrame.new(0, y, 0), WHITE)
		end
		part(m, "Cap", Vector3.new(1.4, 0.35, 1.4), at * CFrame.new(0, TOP + 0.15, 0), INK)
		-- A pennant on top, flying back along the course.
		part(m, "Mast", Vector3.new(0.14, 3, 0.14), at * CFrame.new(0, TOP + 1.8, 0), STEEL, Enum.Material.Metal)
		local flag = Instance.new("WedgePart")
		flag.Name = "Pennant"
		flag.Anchored = true
		flag.CanCollide = false
		flag.CanTouch = false
		flag.CanQuery = false
		flag.CastShadow = false
		flag.Material = Enum.Material.Fabric
		flag.Color = if finish then WHITE else color
		flag.Size = Vector3.new(0.08, 1.2, 2.2)
		flag.CFrame = at * CFrame.new(0, TOP + 2.6, 1.15) * CFrame.Angles(0, math.pi, 0)
		flag.Parent = m
	end
	-- Across the road: a rail over and under the banner.
	for _, y in { H + 0.1, TOP - 0.2 } do
		part(m, "Bar", Vector3.new(W * 2, 0.26, 0.26), base * CFrame.new(0, y, 0), STEEL, Enum.Material.Metal)
	end
	local BW = W * 2 - 2.4
	local banner = part(m, "Banner", Vector3.new(BW, 3.9, 0.22), base * CFrame.new(0, H + 2.2, 0), dark, Enum.Material.Fabric)
	for _, y in { 0.42, 3.98 } do
		part(m, "Hem", Vector3.new(BW, 0.34, 0.28), base * CFrame.new(0, H + y, 0), color)
	end
	if finish then
		-- Chequers either side of the word.
		local Q = 0.78
		for _, s in { -1, 1 } do
			for c = 0, 5 do
				for r = 0, 3 do
					part(m, "Check", Vector3.new(Q, Q, 0.3), base * CFrame.new(s * (BW / 2 - 0.6 - Q / 2 - c * Q), H + 1.03 + r * Q, 0), if (c + r) % 2 == 0 then WHITE else INK)
				end
			end
		end
	else
		-- Two arrowheads either side of the number, pointing in at the way through.
		for _, s in { -1, 1 } do
			for c = 0, 2 do
				for _, e in { -1, 1 } do
					part(m, "Point", Vector3.new(0.42, 1.7, 0.3), base * CFrame.new(s * (BW / 2 - 2.2 - c * 1.9), H + 2.2 + e * 0.62, 0) * CFrame.Angles(0, 0, -s * e * math.rad(38)), color:Lerp(WHITE, 0.25 + c * 0.2))
				end
			end
		end
	end
	if text ~= "" then
		words(banner, Enum.NormalId.Back, text, 72)
		words(banner, Enum.NormalId.Front, text, 72)
	end
	m.Parent = parent
	return m
end

return RaceGates
