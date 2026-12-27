--!strict
-- Steele Mansion's four guards on this player's client (shared/PastManor has their beats, by the
-- server's clock, and what's in a flashlight's reach): draws each with his flashlight and the pool of
-- light before him, and looks for this player in it, walls, hedges and screens in the way or not. A
-- moment in the light is a warning; much longer and they're put out by the gate, nothing lost.
-- client/PastCase builds this with the rest of the mystery and steps it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Manor = require(Shared:WaitForChild("PastManor")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local Places = require(Shared:WaitForChild("PastPlaces")) :: any
local PastWear = require(script.Parent:WaitForChild("PastWear")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local Guards = {}

local player = Players.LocalPlayer
local DRAWN = 230 -- studs from the camera they're drawn within
local EYES = 4.4 -- how high they look from
local LAYERS = { 1, 0.74, 0.48 } -- the pool of light, softer towards its edge
local HIDDEN = CFrame.new(0, -10000, 0)
local LEG = TownLife.LEG :: number

type Man = { g: any, fig: any, fan: { WedgePart }, lamp: Part, light: SpotLight, shown: boolean, reach: number }
local men: { Man } = {}
local notice = 0
local label: TextLabel? = nil

local YAW: number = Places.MANSION.yaw
-- A point of the mansion's frame in the world, and the world direction of an angle in its frame.
local function world(u: number, y: number, v: number): Vector3
	local a, b, up = Places.point(Places.MANSION, { u, y, v })
	local x, z = Past.toWorld(a, b)
	return Vector3.new(x, Past.Y + up, z)
end
local function frame(at: Vector3): (number, number, number)
	local a, b = Past.toTown(at.X, at.Z)
	local da, db = a - Places.MANSION.a, b - Places.MANSION.b
	local c, s = math.cos(YAW), math.sin(YAW)
	return da * c - db * s, at.Y - Past.Y, da * s + db * c
end
Guards.frame, Guards.world = frame, world

function Guards.build(folder: Instance)
	for _, g in Manor.GUARDS do
		local fig = PastWear.figure("guard", g.seed, folder, 1.06, "torch")
		local fan: { WedgePart } = {}
		for i = 1, #LAYERS * 2 do
			local w = Instance.new("WedgePart")
			w.Name = "TorchPool"
			w.Anchored = true
			w.CanCollide, w.CanTouch, w.CanQuery = false, false, false
			w.CastShadow = false
			w.Material = Enum.Material.Neon
			w.Color = Color3.fromHex("#e8c56a")
			w.Transparency = 0.84
			w.CFrame = HIDDEN
			w.Parent = folder
			fan[i] = w
		end
		local lamp = SandKit.anchor(folder, "TorchLight", 0, -10000, 0)
		lamp.Size = Vector3.new(0.2, 0.2, 0.2)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Angle = math.deg(Manor.SPREAD) * 2
		light.Range = Manor.SIGHT + 6
		light.Brightness = 2
		light.Color = Color3.fromHex("#ffe9b8")
		light.Shadows = false
		light.Parent = lamp
		table.insert(men, { g = g, fig = fig, fan = fan, lamp = lamp, light = light, shown = true, reach = Manor.SIGHT })
	end
end

local function say(on: boolean)
	if on == (label ~= nil) then
		return
	end
	if label then
		label:Destroy()
		label = nil
		return
	end
	local root = SandKit.hud()
	if root then
		label = Ui.text({
			Name = "GuardWarning",
			Text = "He sees you!",
			TextSize = 44,
			TextColor3 = Color3.fromHex("#ff7a5a"),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.34),
			Size = UDim2.fromOffset(420, 60),
			Parent = root,
		})
	end
end

function Guards.clear()
	table.clear(men)
	notice = 0
	say(false)
end

local function arm(side: number, up: number, out: number): CFrame
	return CFrame.Angles(-up, 0, 0) * CFrame.Angles(0, 0, side * out)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

function Guards.step(dt: number, t: number)
	if #men == 0 then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye = cam.CFrame.Position
	local character, root = SandKit.body()
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local list: { BasePart }, cfs: { CFrame } = {}, {}
	local seen = false
	local hunted = character ~= nil and root ~= nil and not SandKit.moving and player:GetAttribute("Driving") ~= true
	local pu, py, pv = 0, 0, 0
	if root then
		pu, py, pv = frame(root.Position)
		py -= 3
		hunted = hunted and Manor.within(pu, pv)
	end
	for _, m in men do
		local u, v, look, walking = Manor.guardAt(m.g, t)
		local feet = world(u, m.g.y, v)
		if (feet - eye).Magnitude > DRAWN then
			if m.shown then
				m.shown = false
				TownLife.hideFigure(m.fig, list, cfs)
				for _, w in m.fan do
					w.CFrame = HIDDEN
				end
				m.lamp.CFrame = HIDDEN
			end
			continue
		end
		m.shown = true
		local yaw = YAW + look
		local dir = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		local k = t % 10000 + m.g.seed
		local swing = if walking then math.sin(k * m.g.pace * 0.85) * 0.45 else 0
		local lift = if walking then math.cos(k * m.g.pace * 0.85) else 0
		local pose = {
			hip = LEG + math.abs(lift) * 0.02,
			lean = if walking then 0.03 else 0,
			twist = 0,
			nod = 0.04,
			look = math.sin(k * 0.7) * 0.12,
			legs = { { -swing, math.max(0, -lift) * 0.5 }, { swing, math.max(0, lift) * 0.5 } },
			arms = { arm(-1, -swing * 0.6, 0.09), arm(1, 1.25 + math.sin(k * 1.6) * 0.02, 0.04) },
		}
		TownLife.pose(m.fig, CFrame.new(feet) * CFrame.Angles(0, yaw, 0), pose, eye, list, cfs)
		-- His light, as far as whatever it falls on.
		local from = feet + Vector3.new(0, EYES, 0)
		local hit = workspace:Raycast(from, dir * Manor.SIGHT, params)
		local want = if hit then math.max(3, (hit.Position - from).Magnitude) else Manor.SIGHT
		m.reach += (want - m.reach) * math.min(1, dt * 10)
		local up = Vector3.yAxis
		local side = up:Cross(dir)
		for i, share in LAYERS do
			local long = m.reach * (0.55 + 0.45 * share)
			local half = long * math.tan(Manor.SPREAD * share)
			for j, s in { -1, 1 } do
				local w = m.fan[(i - 1) * 2 + j]
				local out = side * s
				w.Size = Vector3.new(0.04, half, long)
				w.CFrame = CFrame.fromMatrix(feet + dir * (long / 2 + 0.6) + out * half / 2 + Vector3.new(0, 0.2 + i * 0.03, 0), out:Cross(dir), out, dir)
			end
		end
		m.lamp.CFrame = CFrame.lookAt(from + dir * 1.4, from + dir * 12 - Vector3.new(0, 2.6, 0))
		if hunted and root and not seen and Manor.lit(m.g, t, pu, py, pv) then
			for _, h in { 0.4, 1.6 } do
				local to = root.Position + Vector3.new(0, h, 0) - from
				if not workspace:Raycast(from, to, params) then
					seen = true
					break
				end
			end
		end
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	notice = if seen then notice + dt else math.max(0, notice - dt * 1.5)
	say(seen and hunted)
	if notice > Manor.NOTICE then
		notice = 0
		say(false)
		local O = Manor.OUTSIDE
		local out = world(O[1], O[2], O[3])
		local gate = world(0, 0, 0)
		SandKit.sfx("error")
		SandKit.move({ x = out.X, y = out.Y, z = out.Z, yaw = math.atan2(out.X - gate.X, out.Z - gate.Z) }, { colour = "#0d0f16", words = "Caught! Keep out of the flashlights and try again" })
	end
end

return Guards
