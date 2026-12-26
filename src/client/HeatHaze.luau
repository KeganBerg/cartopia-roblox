--!strict
-- Heat haze: the air shimmering over hot ground, only where it's hot.
--
--   - Over the road ahead: a few thin, near-invisible Glass sheets stand on the ground 80 to 300
--     studs in front of the camera, low and wide, and drift a little every frame. Roblox's Glass
--     bends whatever is behind it (at graphics 8 and up), so the far road and horizon wobble like a
--     mirage. Nothing is closer than 80 studs, so the road you're steering along stays clear.
--   - Behind your own car's tail: one small Glass block that shimmers harder with the throttle,
--     like hot exhaust.
--
-- Only in the Sundown Badlands (DayNight.desert) and on Mango Key (DayNight.tropic), by day, out of
-- doors and on the ground (not from the town's top-down view). Never in snow or the cold farms and
-- town. Off on phones and low graphics (client/Detail): their Glass doesn't bend, it would only be a
-- faint pane. Everything eases in and out, so it never pops. No particles, no sound.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any

local HeatHaze = {}

local player = Players.LocalPlayer

-- How see-through the Glass is at full heat: just enough to bend what's behind it, barely seen
-- itself. At no heat it's fully clear (Transparency 1: no bending at all).
HeatHaze.CLEAR = 0.985
-- The road sheets: how far ahead of the camera (studs), each wide enough to span the view there.
HeatHaze.AHEAD = { 80, 120, 170, 230, 300 }
-- Hidden when the camera is this high over the ground (top-down town view, roofs, flying).
HeatHaze.MAX_EYE = 45
-- Exhaust block: studs behind the avatar root (the car's back wheels are at 8.5) and above the road.
HeatHaze.TAIL_BACK = 10
HeatHaze.TAIL_UP = 1.6
local FADE = 0.6 -- seconds to ease fully in or out

local folder: Folder? = nil
type Sheet = { part: Part, dist: number, phase: number, ground: number?, open: boolean }
local sheets: { Sheet } = {}
local tail: Part? = nil
local heat = 0 -- eased 0..1, the road sheets
local tailHeat = 0 -- eased 0..1, the exhaust
local lastGround = -math.huge
local eyeGround: number? = nil
local roofed = false -- a roof, canopy or ceiling over the camera: indoors, or in shade

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
-- Only solid ground and buildings: not leaves, glass, people or the cars passing by.
rayParams.RespectCanCollide = true

local function glass(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Glass
	p.Color = Color3.fromRGB(255, 246, 232)
	p.Transparency = 1
	p.Size = size
	p.Parent = folder
	return p
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "HeatHaze"
	f.Parent = workspace
	folder = f
	for i, d in HeatHaze.AHEAD do
		-- Low and wide: a band on the road, taller further off so it reads at the same size.
		-- 3x the distance wide: past both sides of even a wide laptop screen, so no sheet's end shows.
		local part = glass("Shimmer", Vector3.new(d * 3, 0.8 + d * 0.012, 0.2))
		table.insert(sheets, { part = part, dist = d, phase = i * 1.37, ground = nil, open = false })
	end
	tail = glass("ExhaustShimmer", Vector3.new(1.6, 1.1, 2.4))
end

-- Ground height under (x, z), skipping people and cars; nil over nothing.
local function groundAt(x: number, z: number, top: number): RaycastResult?
	return workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -top + -400, 0), rayParams)
end

local function filter()
	local list: { Instance } = {}
	if folder then
		table.insert(list, folder)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	local driven = workspace:FindFirstChild("DrivenCar")
	if driven then
		table.insert(list, driven)
	end
	rayParams.FilterDescendantsInstances = list
end

-- How hot it is here and now, 0..1: warm places, by day, outdoors.
local function hotNow(): number
	if not (DayNight.desert or DayNight.tropic) then
		return 0
	end
	if DayNight.indoor ~= nil or DayNight.raceFog ~= nil then
		return 0
	end
	local phase = clock.dayPhase(ClockShift.now())
	local night, dusk = clock.nightAmount(phase), clock.duskAmount(phase)
	return math.clamp((1 - night) * (1 - dusk), 0, 1)
end

local function ease(v: number, goal: number, dt: number): number
	local step = dt / FADE
	if v < goal then
		return math.min(goal, v + step)
	end
	return math.max(goal, v - step)
end

local function glassAt(p: Part, amount: number)
	p.Transparency = if amount <= 0.001 then 1 else 1 - (1 - HeatHaze.CLEAR) * amount
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or not folder then
		return
	end
	local now = os.clock()
	local hot = if Detail.low() then 0 else hotNow()

	-- Grounds, a few times a second (the sheets drift between).
	local camPos = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.2 then
		flat = Vector3.new(0, 0, 0) -- looking straight down: no sheets
	else
		flat = flat.Unit
	end
	if hot > 0 and now - lastGround > 0.15 then
		lastGround = now
		filter()
		local top = camPos.Y + 80
		-- The ground under the camera itself (from the camera down, so a shop's floor, not its roof).
		local under = groundAt(camPos.X, camPos.Z, camPos.Y)
		eyeGround = if under then under.Position.Y else nil
		roofed = workspace:Raycast(camPos, Vector3.new(0, 80, 0), rayParams) ~= nil
		for _, s in sheets do
			local at = camPos + flat * s.dist
			local hit = groundAt(at.X, at.Z, top)
			s.ground = if hit then hit.Position.Y else nil
			-- Only over open, low ground: not on a wall or roof ahead, not over the sea.
			s.open = hit ~= nil
				and eyeGround ~= nil
				and math.abs(hit.Position.Y - (eyeGround :: number)) < 12
				and hit.Material ~= Enum.Material.Water
		end
	end

	local onGround = eyeGround ~= nil and not roofed and camPos.Y - (eyeGround :: number) < HeatHaze.MAX_EYE
	heat = ease(heat, if onGround and flat.Magnitude > 0 then hot else 0, dt)

	local t = now
	for _, s in sheets do
		local p = s.part
		if heat > 0 and s.ground and s.open then
			local at = camPos + flat * s.dist
			local h = p.Size.Y
			-- A slow sway sideways and a quicker ripple up and down, each sheet out of step.
			local side = flat:Cross(Vector3.yAxis)
			local wob = side * (math.sin(t * 0.55 + s.phase) * 2.2)
				+ Vector3.new(0, math.sin(t * 1.9 + s.phase * 2) * 0.18 * h, 0)
			local base = Vector3.new(at.X, (s.ground :: number) + h * 0.5 - 0.15, at.Z) + wob
			local tilt = math.sin(t * 1.3 + s.phase) * 0.03
			p.CFrame = CFrame.lookAt(base, base - flat) * CFrame.Angles(tilt, 0, 0)
			-- Thinner close in, so the nearest sheet never stands out.
			glassAt(p, heat * math.clamp((s.dist - 60) / 60, 0.4, 1))
		else
			glassAt(p, 0)
		end
	end

	-- Hot exhaust behind your own car.
	local tp = tail :: Part
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local engine = if CarDrive.isActive() then CarDrive.engine() else nil
	local want = 0
	-- Not while drifting: the tyre smoke is the show then (and Glass would hide smoke behind it).
	if engine and root and not engine.air and hot > 0 and not CarDrive.drifting() then
		want = hot * (0.55 + 0.45 * math.clamp(engine.throttle, 0, 1))
	end
	tailHeat = ease(tailHeat, want, dt)
	if tailHeat > 0 and root then
		local back = root.CFrame * CFrame.new(0, 0, HeatHaze.TAIL_BACK)
		local hit = groundAt(back.Position.X, back.Position.Z, back.Position.Y + 6)
		local y = if hit then hit.Position.Y + HeatHaze.TAIL_UP else back.Position.Y - 2
		local jig = 0.25 + 0.35 * tailHeat
		local at = Vector3.new(back.Position.X, y, back.Position.Z)
			+ back.RightVector * math.sin(t * 7.3) * 0.12 * jig
			+ Vector3.new(0, math.sin(t * 11.1) * 0.15 * jig, 0)
		tp.CFrame = CFrame.new(at) * back.Rotation * CFrame.Angles(math.sin(t * 5.7) * 0.08, 0, 0)
		glassAt(tp, tailHeat)
	else
		glassAt(tp, 0)
	end
end

function HeatHaze.start()
	build()
	-- Just after the camera and the car move, so the sheets and the exhaust never trail a frame behind.
	RunService:BindToRenderStep("HeatHaze", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		local ok, err = pcall(step, math.min(dt, 0.1))
		if not ok then
			-- Say it once and stand down, rather than every frame.
			warn("HeatHaze:", err)
			RunService:UnbindFromRenderStep("HeatHaze")
		end
	end)
end

return HeatHaze
