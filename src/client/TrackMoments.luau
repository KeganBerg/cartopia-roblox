--!strict
-- The track's own moments in a lap race on this screen (client/LapRun calls these; Kegan's "make
-- race tracks feel alive" plan, 2026-12-22). Everything here is drawn on the racer's screen only,
-- on the Hub Circuit or the Cartopia Raceway (shared/LapRace's tracks):
--   - The start: the gantry's start lights (Light1..5, LightB1..5) come on red one by one over the
--     last five seconds, then all green on GO (as server/HubEvents does for the Grand Prix, now
--     every race). Two crew in each car's colours stand beside it on the grid and fade away a
--     moment before GO. The starter stands on the pit wall by the gantry, green flag up. On the
--     Hub Circuit the main crowd gets to its feet (client/HubCircuit.setCheer).
--   - The finish: a marshal on a stand over the pit wall just past the line waves the chequered
--     flag from when the first car crosses. Finishing in the top 3: confetti cannons on the gantry
--     go off (gold for a win), the lights go green, a soft cheer (client/PlaceSounds "cheer").
--     A win: a few of your crew, in your car's colour, cheer behind the pit wall.
-- Lights put back as they were when the race ends.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HC = require(Shared:WaitForChild("HubCircuit")) :: any
local R = require(Shared:WaitForChild("Raceway")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local FadeIn = require(script.Parent:WaitForChild("FadeIn")) :: any

local TrackMoments = {}

local RED = Color3.fromHex("#ff2a2a")
local GREEN = Color3.fromHex("#2bff6a")
local STEEL = Color3.fromHex("#4b555f")
local MARSHAL = Color3.fromHex("#ff6d00") -- the marshals' orange
local FLAG_GREEN = Color3.fromHex("#00c853")
local CONFETTI = {
	ColorSequenceKeypoint.new(0, Color3.fromHex("#ff5252")),
	ColorSequenceKeypoint.new(0.2, Color3.fromHex("#ffd400")),
	ColorSequenceKeypoint.new(0.4, Color3.fromHex("#40c4ff")),
	ColorSequenceKeypoint.new(0.6, Color3.fromHex("#69f0ae")),
	ColorSequenceKeypoint.new(0.8, Color3.fromHex("#ff6fa8")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#b388ff")),
}
local GOLD_CONFETTI = {
	ColorSequenceKeypoint.new(0, Color3.fromHex("#ffd23f")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("#fff3c4")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#ffb300")),
}
TrackMoments.CREW_GONE = 1.6 -- seconds before GO the grid crews have faded away
TrackMoments.CHEER_AT = 3 -- seconds before GO the crowd stands
TrackMoments.CONFETTI = 100 -- pieces a cannon fires (phone: CONFETTI_PHONE)
TrackMoments.CONFETTI_PHONE = 40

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

-- Nothing in a figure gets in the way of a car or a click.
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

-- Where the pit wall is across the track at the line (studs, + right of the way cars go, as
-- shared/LapRace's lanes).
local function pitLane(track: any): number
	local x, z, dx, dz = track.at(0)
	local px, pz
	if track.id == "raceway" then
		px, pz = R.toWorld((R.PIT.laneX1 + R.PIT.x1) / 2, R.START.z)
	else
		px, pz = HC.START.x, HC.PIT.wall
	end
	return (px - x) * -dz + (pz - z) * dx
end

-- A point s studs on from the line, lane studs across, h up.
local function spot(track: any, s: number, lane: number, h: number?): (Vector3, Vector3)
	local x, z, dx, dz = track.at(s)
	return Vector3.new(x - dz * lane, track.y + (h or 0), z + dx * lane), Vector3.new(dx, 0, dz)
end

-- The track's start gantry (server-built: world.Raceway.Gantry, or the Hub Circuit's). (The client's
-- own drawing of the raceway is a folder called Raceway too, with no gantry in it.)
local function gantryOf(track: any): Instance?
	if track.id ~= "raceway" then
		local folder = workspace:FindFirstChild("HubCircuit", true)
		return folder and folder:FindFirstChild("Gantry", true)
	end
	for _, c in workspace:GetChildren() do
		local r = if c.Name == "Raceway" then c else c:FindFirstChild("Raceway")
		local g = r and r:FindFirstChild("Gantry")
		if g then
			return g
		end
	end
	return nil
end

-- The chequered flag: a pole and 6 x 4 squares, built at the origin (pole foot at 0, cloth out
-- along +X), so it can be swung about the hand.
local function chequered(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "ChequeredFlag"
	local pole = part(m, Vector3.new(0.22, 5.6, 0.22), CFrame.new(0, 2.8, 0), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
	m.PrimaryPart = pole
	for a = 0, 5 do
		for b = 0, 3 do
			local c = if (a + b) % 2 == 0 then Color3.fromHex("#151515") else Color3.fromHex("#fafafa")
			part(m, Vector3.new(0.62, 0.62, 0.06), CFrame.new(0.2 + a * 0.62 + 0.31, 5.4 - b * 0.62 - 0.31, 0), c, Enum.Material.Fabric)
		end
	end
	m.Parent = parent
	return m
end

export type Moments = {
	step: (t: number, leaderDone: boolean) -> (),
	finish: (place: number) -> (),
	stop: () -> (),
}

-- Starts the moments for a race: track (shared/LapRace.track), the grid (each car's slot spot and
-- colour: { at: Vector3, look: Vector3, lane: number, color: Color3 }), my car's colour.
function TrackMoments.start(track: any, grid: { { at: Vector3, look: Vector3, lane: number, color: Color3 } }, mine: Color3): Moments
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local hub = track.id ~= "raceway"
	local phone = Detail.phone() or Detail.low()
	local rng = Random.new(os.time())
	local folder = Instance.new("Folder")
	folder.Name = "TrackMoments"
	folder.Parent = workspace
	local pit = pitLane(track)
	local out = if pit < 0 then -1 else 1 -- the pit side, as a sign
	local stopped = false

	local function figure(at: Vector3, look: Vector3, kind: string, shirt: Color3, cap: Color3?, flag: Color3?): Model
		local p = folk.personOf(rng, CFrame.lookAt(at, at + look), shirt)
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

	-- ── The lights ──
	local gantry = gantryOf(track)
	local lights: { { part: BasePart, i: number, was: Color3 } } = {}
	if gantry then
		for _, l in gantry:GetChildren() do
			local i = tonumber(string.match(l.Name, "^LightB?(%d)$"))
			if i and l:IsA("BasePart") then
				table.insert(lights, { part = l, i = i, was = l.Color })
			end
		end
	end
	local lit = -1 -- how many are red (6: green)
	local function setLights(n: number)
		if n == lit then
			return
		end
		lit = n
		for _, l in lights do
			l.part.Color = if n >= 6 then GREEN elseif l.i <= n then RED else l.was
		end
	end
	local function restoreLights()
		for _, l in lights do
			if l.part.Parent then
				l.part.Color = l.was
			end
		end
	end

	-- ── The grid crews: two by each car, between it and the track's edge ──
	local crews: { Model } = {}
	for k, g in grid do
		-- (Phones: one each.)
		local edge = if g.lane >= 0 then 1 else -1
		local across = g.lane + edge * 5.6
		for j = 1, if phone then 1 else 2 do
			local s = if j == 1 then -2.5 else 4
			local x, z = g.at.X, g.at.Z
			local f = g.look
			local at = Vector3.new(x + f.X * s - f.Z * (across - g.lane), track.y, z + f.Z * s + f.X * (across - g.lane))
			-- Facing the car, the one at the back on a tablet.
			local toCar = Vector3.new(f.Z * edge, 0, -f.X * edge)
			local c2 = g.color:Lerp(Color3.new(1, 1, 1), 0.55)
			table.insert(crews, figure(at, toCar, if j == 1 then "stand" else "phone", g.color, c2))
			local _ = k
		end
	end

	-- ── The starter, by the gantry on the grid's side, on a plate on the pit wall, facing the grid ──
	local wallTop = if hub then 4.6 else 4.1
	local starter: Model? = nil
	do
		local at, f = spot(track, -7, pit, wallTop + 0.5)
		part(folder, Vector3.new(4, 0.5, 4), CFrame.lookAt(at, at - f) * CFrame.new(0, -0.25, 0), STEEL, Enum.Material.DiamondPlate)
		starter = figure(at, -f, "wave", MARSHAL, Color3.new(1, 1, 1), FLAG_GREEN)
	end

	-- ── The flag marshal on a stand over the pit wall, just past the line ──
	local standAt, standF = spot(track, 9, pit, wallTop + 1.4)
	local standCf = CFrame.lookAt(standAt, standAt + Vector3.new(-standF.Z, 0, standF.X) * -out) -- facing the track
	part(folder, Vector3.new(6, 0.5, 5), standCf * CFrame.new(0, -0.25, 0), STEEL, Enum.Material.DiamondPlate)
	for _, e in { -1, 1 } do
		part(folder, Vector3.new(0.4, 1.4, 0.4), standCf * CFrame.new(e * 2.6, -0.95, 0), STEEL, Enum.Material.Metal)
		part(folder, Vector3.new(0.2, 1.2, 5), standCf * CFrame.new(e * 2.9, 0.6, 0), STEEL, Enum.Material.Metal)
	end
	local marshal = figure(standAt, standCf.LookVector, "cheer", MARSHAL, Color3.new(1, 1, 1))
	local _ = marshal
	local flag = chequered(folder)
	local hand = standCf * CFrame.new(-0.9, 4.2, -0.4)
	flag:PivotTo(hand * CFrame.Angles(0, math.pi / 2 * out, 0))
	FadeIn.show(flag)

	-- ── The confetti cannons: one on each gantry tower's top, aimed over the track ──
	local cannons: { ParticleEmitter } = {}
	local function cannon(at: Vector3)
		-- Aimed up and in over the track's middle at the line.
		local mid = spot(track, 0, 0, 0)
		local inward = Vector3.new(mid.X - at.X, 0, mid.Z - at.Z)
		inward = if inward.Magnitude > 0.1 then inward.Unit else Vector3.new(1, 0, 0)
		local aim = (inward + Vector3.new(0, 0.55, 0)).Unit
		local cf = CFrame.lookAt(at, at + aim)
		local barrel = part(folder, Vector3.new(1.6, 1.6, 3), cf, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
		part(folder, Vector3.new(1.9, 1.9, 0.5), cf * CFrame.new(0, 0, -1.4), Color3.fromHex("#ffd400"), Enum.Material.Metal)
		part(folder, Vector3.new(2.6, 0.5, 2.6), CFrame.new(at - Vector3.new(0, 1.1, 0)), Color3.fromHex("#2b2f36"), Enum.Material.Metal)
		local mouth = Instance.new("Attachment")
		mouth.CFrame = CFrame.new(0, 0, -1.6)
		mouth.Parent = barrel
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Color = ColorSequence.new(CONFETTI)
		e.Size = NumberSequence.new(0.45)
		e.Lifetime = NumberRange.new(3, 3.8)
		e.Speed = NumberRange.new(22, 34)
		e.SpreadAngle = Vector2.new(30, 30)
		e.Acceleration = Vector3.new(0, -9, 0)
		e.Drag = 1.3
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-260, 260)
		e.EmissionDirection = Enum.NormalId.Front
		e.Parent = mouth
		table.insert(cannons, e)
	end
	-- (On the gantry's two towers' caps.)
	local towers = 0
	if gantry then
		for _, d in gantry:GetChildren() do
			if d.Name == "Tower" and d:IsA("BasePart") then
				towers += 1
				cannon(d.CFrame.Position + Vector3.new(0, d.Size.Y / 2 + 2.2, 0))
			end
		end
	end
	if towers == 0 then
		cannon((spot(track, 0, track.half + 6, 33)))
		cannon((spot(track, 0, -track.half - 6, 33)))
	end

	-- ── Your crew behind the pit wall (a win) ──
	local function myCrew()
		for k = 0, if phone then 2 else 4 do
			local at = spot(track, -14 - k * 4.2, pit + out * 3.2, 0)
			local _, f = spot(track, -14 - k * 4.2, 0, 0)
			local face = Vector3.new(-f.Z, 0, f.X) * -out
			figure(at, face, if k % 2 == 0 then "cheer" else "fist", mine, Color3.new(1, 1, 1))
		end
	end

	local Life = if hub then (require(script.Parent:WaitForChild("HubCircuit")) :: any) else nil
	local crewGone = false
	local cheering = false
	local cheerUntil = -math.huge
	local waving = false
	local wave = 0
	local greenUntil = math.huge
	local function cheer(on: boolean)
		if cheering ~= on then
			cheering = on
			if Life and Life.setCheer then
				Life.setCheer(on)
			end
		end
	end
	local conn = RunService.Heartbeat:Connect(function(dt: number)
		if waving and flag.Parent then
			wave += dt
			-- A figure-of-eight sweep over the marshal's head.
			local a = math.sin(wave * 7) * 0.9
			local b = math.sin(wave * 14) * 0.25
			flag:PivotTo(hand * CFrame.Angles(0, math.pi / 2 * out, 0) * CFrame.Angles(b, 0, a))
		end
	end)

	local moments: Moments = {} :: any
	-- Every frame from client/LapRun: t seconds from GO; whether the first car is over the line.
	function moments.step(t: number, leaderDone: boolean)
		if stopped then
			return
		end
		if t < 0 then
			-- Red one by one over the last five seconds.
			setLights(math.clamp(math.floor(t + 6), 0, 5))
			if t > -TrackMoments.CREW_GONE and not crewGone then
				crewGone = true
				for _, m in crews do
					FadeIn.out(m)
				end
			end
			if t > -TrackMoments.CHEER_AT then
				cheer(true)
				cheerUntil = 6
			end
		else
			if lit < 6 and lit >= 0 and t < 2.5 then
				setLights(6)
				greenUntil = 2.5
			elseif lit == 6 and t > greenUntil then
				setLights(0)
				lit = -1
				restoreLights()
			end
			if not crewGone then
				crewGone = true
				for _, m in crews do
					FadeIn.out(m)
				end
			end
			if starter and t > 4 then
				FadeIn.out(starter)
				starter = nil
			end
			if cheering and t > cheerUntil then
				cheer(false)
			end
		end
		if leaderDone and not waving then
			waving = true
		end
	end
	-- My race is over: place 1..6.
	function moments.finish(place: number)
		if stopped then
			return
		end
		waving = true
		if place <= 3 then
			local n = if phone then TrackMoments.CONFETTI_PHONE else TrackMoments.CONFETTI
			for _, e in cannons do
				e.Color = ColorSequence.new(if place == 1 then GOLD_CONFETTI else CONFETTI)
				pcall(function()
					e:Emit(n)
				end)
			end
			lit = -1
			setLights(6)
			greenUntil = math.huge
			cheer(true)
			cheerUntil = math.huge
			task.delay(6, function()
				if not stopped then
					cheer(false)
				end
			end)
			local ok, PlaceSounds = pcall(function()
				return require(script.Parent:WaitForChild("PlaceSounds")) :: any
			end)
			if ok and PlaceSounds and PlaceSounds.call then
				pcall(PlaceSounds.call, "cheer", nil, if place == 1 then 0.9 else 0.6)
			end
		end
		if place == 1 then
			myCrew()
		end
	end
	function moments.stop()
		if stopped then
			return
		end
		stopped = true
		conn:Disconnect()
		cheer(false)
		restoreLights()
		folder:Destroy()
	end
	return moments
end

TrackMoments._pitLane = pitLane
TrackMoments._spot = spot

return TrackMoments
