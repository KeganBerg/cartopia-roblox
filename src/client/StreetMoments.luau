--!strict
-- The Downtown Half Mile's own moments in a street race on this screen (client/Trials calls these;
-- Kegan's "make race tracks feel alive" plan, 2026-12-22, part 3). Drawn on the racer's screen only:
--   - A flag starter on the sidewalk just past the start arch, facing the cars, green flag up; they
--     fade away a few seconds after GO.
--   - Townspeople watching from the back of the sidewalks (by the shopfronts, clear of the street
--     trees, lamps and the arches' feet) along the start box and round the finish arch, cheering.
--   - Over the line: confetti from the finish arch's caps (gold for a win) and a soft cheer.
-- Everything goes when the race ends.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Metro = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Metro")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local FadeIn = require(script.Parent:WaitForChild("FadeIn")) :: any

local StreetMoments = {}

local STARTER = Color3.fromHex("#ff6d00")
local FLAG_GREEN = Color3.fromHex("#00c853")
local SHIRTS = { "#e53935", "#1e88e5", "#43a047", "#fdd835", "#8e24aa", "#fb8c00", "#00acc1", "#f5f5f5", "#ff6fa8" }
local KINDS = { "cheer", "stand", "fist", "phone", "wave", "cheer", "stand", "fist" }
StreetMoments.STARTER_GONE = 4 -- seconds after GO the starter has faded away
StreetMoments.CURB = 0.4 -- the sidewalk over the street's top
StreetMoments.BACK = 34.5 -- the crowd's line from the street's middle (the lots start at 36)
StreetMoments.CONFETTI = 100
StreetMoments.CONFETTI_PHONE = 40

local function ghostly(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- The street furniture along a race's street (trees, pines, lamps, bins: shared/Metro.props), as
-- { x, z, r } to keep the crowd clear of. Worked out once (the whole city's list is long) and only
-- the race street's few kept.
local clear: { [string]: { { number } } } = {}
local function furnitureOf(route: any): { { number } }
	local got = clear[route.id]
	if got then
		return got
	end
	local list = {}
	local a, b = route.corners[1], route.corners[2]
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	local dx, dz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
	local ok, props = pcall(Metro.props)
	if ok and type(props) == "table" then
		for _, q in props do
			local rx, rz = q.x - a[1], q.z - a[2]
			local s, across = rx * dx + rz * dz, -rx * dz + rz * dx
			if s > -120 and s < len + 120 and math.abs(across) < 45 then
				local name = tostring(q.name)
				local r = if string.find(name, "pine", 1, true) then 5 elseif string.find(name, "lamp", 1, true) then 1.2 else 2.6
				table.insert(list, { q.x, q.z, r * (q.scale or 1) })
			end
		end
	end
	clear[route.id] = list
	return list
end

export type Moments = {
	go: () -> (),
	finish: (place: number?) -> (),
	stop: () -> (),
}

-- route: shared/TrialRoutes' street race (corners: its start and finish, y: the street's top).
function StreetMoments.start(route: any): Moments
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local phone = Detail.phone() or Detail.low()
	local rng = Random.new(os.time())
	local folder = Instance.new("Folder")
	folder.Name = "StreetMoments"
	folder.Parent = workspace
	local stopped = false
	local a, b = route.corners[1], route.corners[2]
	local y = (route.y or Metro.Y) + StreetMoments.CURB
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	local dx, dz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
	-- A point s studs on from the start arch, `across` studs right of the way the race goes.
	local function at(s: number, across: number): Vector3
		return Vector3.new(a[1] + dx * s - dz * across, y, a[2] + dz * s + dx * across)
	end
	local fwd = Vector3.new(dx, 0, dz)
	local right = Vector3.new(-dz, 0, dx)

	local function figure(pos: Vector3, look: Vector3, kind: string, shirt: Color3, cap: Color3?, flag: Color3?): Model
		local p = folk.personOf(rng, CFrame.lookAt(pos, pos + look), shirt)
		p.cap = cap
		p.flag = flag
		local m = Instance.new("Model")
		m.Name = "Person"
		folk.build(m, { { p = p, kind = kind, dressed = true } })
		ghostly(m)
		m.Parent = folder
		FadeIn.show(m)
		return m
	end

	-- ── The flag starter: past the start arch's right foot, facing the cars in the box ──
	local half = Metro.RACE.half
	local starter: Model? = figure(at(9, half + 3), -fwd + right * -0.5, "wave", STARTER, Color3.new(1, 1, 1), FLAG_GREEN)

	-- ── The crowd at the back of both sidewalks: along the start box, and round the finish ──
	local furniture = furnitureOf(route)
	local function free(pos: Vector3): boolean
		for _, f in furniture do
			local ddx, ddz = pos.X - f[1], pos.Z - f[2]
			if ddx * ddx + ddz * ddz < (f[3] + 1.2) ^ 2 then
				return false
			end
		end
		return true
	end
	local function crowd(s0: number, s1: number, gap: number)
		for _, side in { 1, -1 } do
			local s = s0 + rng:NextNumber(0, gap)
			while s < s1 do
				-- (Clear of the arches' feet, which stand 4 either side of each arch.)
				if math.abs(s) > 7 and math.abs(s - len) > 7 then
					local pos = at(s, side * (StreetMoments.BACK - rng:NextNumber(0, 1.2)))
					if not free(pos) then
						s += gap
						continue
					end
					local look = -right * side + fwd * rng:NextNumber(-0.3, 0.3)
					local shirt = Color3.fromHex(SHIRTS[rng:NextInteger(1, #SHIRTS)])
					figure(pos, look, KINDS[rng:NextInteger(1, #KINDS)], shirt)
				end
				s += gap * rng:NextNumber(0.8, 1.25)
			end
		end
	end
	local gap = if phone then 9 else 4.5
	crowd(-70, 18, gap)
	crowd(len - 60, len + 20, gap)

	-- ── Confetti cannons on the finish arch's caps (server/TrialGates), aimed up over the road ──
	local cannons: { ParticleEmitter } = {}
	local gates = workspace:FindFirstChild(`Trial_{route.id}`, true)
	if gates then
		local finish = at(len, 0)
		for _, c in gates:GetDescendants() do
			if c.Name == "Cap" and c:IsA("BasePart") then
				local p = c.CFrame.Position
				if (Vector3.new(p.X, 0, p.Z) - Vector3.new(finish.X, 0, finish.Z)).Magnitude < 60 then
					local top = p + Vector3.new(0, c.Size.Y / 2 + 0.9, 0)
					local inward = Vector3.new(finish.X - top.X, 0, finish.Z - top.Z)
					inward = if inward.Magnitude > 0.1 then inward.Unit else right
					-- Up, in, and back toward the cars coming.
					local aim = (inward - fwd * 0.4 + Vector3.new(0, 0.8, 0)).Unit
					local cf = CFrame.lookAt(top, top + aim)
					local barrel = part(folder, Vector3.new(1.6, 1.6, 3), cf, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
					part(folder, Vector3.new(1.9, 1.9, 0.5), cf * CFrame.new(0, 0, -1.4), Color3.fromHex("#ffd400"), Enum.Material.Metal)
					local mouth = Instance.new("Attachment")
					mouth.CFrame = CFrame.new(0, 0, -1.6)
					mouth.Parent = barrel
					local e = Instance.new("ParticleEmitter")
					e.Enabled = false
					e.Size = NumberSequence.new(0.5)
					e.Lifetime = NumberRange.new(3, 3.8)
					e.Speed = NumberRange.new(24, 36)
					e.SpreadAngle = Vector2.new(30, 30)
					e.Acceleration = Vector3.new(0, -9, 0)
					e.Drag = 1.3
					e.Rotation = NumberRange.new(0, 360)
					e.RotSpeed = NumberRange.new(-260, 260)
					e.EmissionDirection = Enum.NormalId.Front
					e.Parent = mouth
					table.insert(cannons, e)
				end
			end
		end
	end

	local moments: Moments = {} :: any
	function moments.go()
		task.delay(StreetMoments.STARTER_GONE, function()
			if not stopped and starter then
				FadeIn.out(starter)
				starter = nil
			end
		end)
	end
	-- Over the line: place (1 a win), or nil when there's no place.
	function moments.finish(place: number?)
		if stopped then
			return
		end
		local gold = place == 1
		local count = if phone then StreetMoments.CONFETTI_PHONE else StreetMoments.CONFETTI
		for _, e in cannons do
			e.Color = if gold
				then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHex("#ffd23f")),
					ColorSequenceKeypoint.new(0.5, Color3.fromHex("#fff3c4")),
					ColorSequenceKeypoint.new(1, Color3.fromHex("#ffb300")),
				})
				else ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHex("#ff5252")),
					ColorSequenceKeypoint.new(0.25, Color3.fromHex("#ffd400")),
					ColorSequenceKeypoint.new(0.5, Color3.fromHex("#40c4ff")),
					ColorSequenceKeypoint.new(0.75, Color3.fromHex("#69f0ae")),
					ColorSequenceKeypoint.new(1, Color3.fromHex("#ff6fa8")),
				})
			pcall(function()
				e:Emit(count)
			end)
		end
		local ok, PlaceSounds = pcall(function()
			return require(script.Parent:WaitForChild("PlaceSounds")) :: any
		end)
		if ok and PlaceSounds and PlaceSounds.call then
			pcall(PlaceSounds.call, "cheer", nil, if gold then 0.8 else 0.5)
		end
		-- (The crowd and the cannons stay a moment for the confetti, then go.)
		task.delay(6, function()
			moments.stop()
		end)
	end
	function moments.stop()
		if stopped then
			return
		end
		stopped = true
		folder:Destroy()
	end
	return moments
end

return StreetMoments
