--!strict
-- Draws Snowcrest Peaks' own skiers and snowboarders (shared/SnowSkiers says who and where): sat on
-- the chairs with their skis dangling, tucked into the gondola with them in its racks, standing on
-- the Magic Carpet, carving down the runs. Built the first time you come up Whitepine Pass, drawn
-- only while you're there and only the ones near the camera; phones get about half of them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Skiers = require(Shared:WaitForChild("SnowSkiers")) :: any
local Lifts = require(Shared:WaitForChild("SnowLifts")) :: any
local Snow = require(Shared:WaitForChild("Snowcrest")) :: any
local TownLife = require(script.Parent.TownLife) :: any
local PeopleMotion = require(script.Parent.PeopleMotion) :: any
local SnowLife = require(script.Parent.SnowLife) :: any
local SkiGear = require(script.Parent.SkiGear) :: any
local Detail = require(script.Parent.Detail) :: any

local SnowSkiers = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)
local NEAR = 330 -- drawn this close to the camera
local LEG = TownLife.LEG :: number
local SHIN_L, SHIN_R, ARM_L, ARM_R = 6, 7, 8, 9 -- (TownLife.pose's bones)
local FACE = CFrame.Angles(0, math.pi, 0) -- (SkiGear's gear points along -Z, these people face +Z)
local SIZE = 0.92 -- their gear, by a player's
local GEAR = 0.16 -- how thick a ski or a board is under the boot
-- Where the eyes are from the head's joint, and the goggles' size, in figure units (a head's own width
-- and a little: TownLife's two body styles).
local EYES = {
	human = { y = 0.071, z = -0.001, dia = 0.134, wide = 0.108 },
	blocky = { y = 0.012, z = 0, dia = TownLife.HEAD_D + 0.006, wide = 0.125 },
}
local SIDE_ON = 1.3 -- how far a snowboarder stands turned from the way they go
local COLORS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#00acc1", "#ec407a" }
local GOGGLES = "#1f2a33"

type Bit = { part: BasePart, on: string, rest: CFrame }
type Person = { one: any, fig: any, gear: { Bit }, shown: boolean, lean: number, lens: BasePart, strap: BasePart, dy: number, bend: number, push: number }

local folk: { Person } = {}
local folder: Folder? = nil

local function build()
	local f = Instance.new("Folder")
	f.Name = "SnowSkiers"
	f.Parent = workspace
	folder = f
	local phone = Detail.low()
	for i, o in Skiers.LIST do
		-- (Phones: every other one.)
		if phone and i % 2 == 0 then
			continue
		end
		local p = TownLife.person(`{o.id * 6101}:snowskiers`, "", { 0, 0 })
		SnowLife.dress(p, { id = o.id + 60, kind = "ski", dress = "winter" })
		p.look.shoes = "#2b2f35" -- (hard boots)
		local fig = TownLife.figure(p, f)
		for _, x in fig.model:GetDescendants() do
			if x:IsA("BasePart") then
				x.CanCollide, x.CanTouch, x.CanQuery, x.CastShadow = false, false, false, false
			end
		end
		local color = COLORS[(o.id * 3) % #COLORS + 1]
		local gear: { Bit } = {}
		local bits = SkiGear._bits
		for _, list in if o.board
			then { bits.board(fig.model, color, SIZE) }
			else { bits.ski(fig.model, "Left", color, SIZE), bits.ski(fig.model, "Right", color, SIZE), bits.pole(fig.model, "LeftPole", color, SIZE), bits.pole(fig.model, "RightPole", color, SIZE) } do
			for _, b in list do
				table.insert(gear, b)
			end
		end
		-- Goggles across the eyes.
		local function goggle(name: string, hex: string): BasePart
			local x = Instance.new("Part")
			x.Name = name
			x.Color = Color3.fromHex(hex)
			x.Material = Enum.Material.SmoothPlastic
			x.Anchored = true
			x.CanCollide, x.CanTouch, x.CanQuery, x.CastShadow = false, false, false, false
			x.CFrame = HIDDEN
			x.Parent = fig.model
			return x
		end
		-- (A rounded lens, and the strap round the head. Sized in draw: a figure changes its head when
		-- its meshes come, TownLife.figure.)
		local lens = goggle("Goggles", GOGGLES)
		lens.Reflectance = 0.15
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = lens
		local strap = goggle("GoggleStrap", color);
		(strap :: Part).Shape = Enum.PartType.Cylinder
		table.insert(folk, { one = o, fig = fig, gear = gear, shown = true, lean = 0, bend = 0.18, push = 0, lens = lens, strap = strap, dy = 0 })
	end
end

local function hide(f: Person, list: { BasePart }, cfs: { CFrame })
	if not f.shown then
		return
	end
	f.shown = false
	f.fig.shown = true
	TownLife.hideFigure(f.fig, list, cfs)
	for _, b in f.gear do
		table.insert(list, b.part)
		table.insert(cfs, HIDDEN)
	end
	for _, x in { f.lens, f.strap } do
		table.insert(list, x)
		table.insert(cfs, HIDDEN)
	end
end

-- How far the drawn snow lies from where the land's own numbers put it (Terrain rounds it off a
-- little), for someone standing on it close by.
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances = { workspace.Terrain }
local function snowOff(s: any): number
	if s.mode == "lift" or s.mode == "carpet" or math.abs(s.y - Snow.sample(s.x, s.z).h) > 0.05 then
		return 0
	end
	local hit = workspace:Raycast(Vector3.new(s.x, s.y + 4, s.z), Vector3.new(0, -8, 0), rays)
	return if hit then math.clamp(hit.Position.Y - s.y, -1.2, 1.2) else 0
end

local A = CFrame.Angles

local function draw(f: Person, now: number, dt: number, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local o = f.one
	local s = Skiers.at(o, now)
	if (Vector3.new(s.x, s.y, s.z) - eye).Magnitude > NEAR then
		hide(f, list, cfs)
		return
	end
	s = Skiers.at(o, now, true)
	f.shown = true
	local fig = f.fig
	local k = fig.k
	local riding = s.mode == "lift"
	local sat = riding and (s.hop or 1) > 0.5
	f.lean += (s.lean - f.lean) * (1 - math.exp(-6 * dt))
	-- (Standing on their gear, on the snow as it's drawn.)
	local near = (Vector3.new(s.x, s.y, s.z) - eye).Magnitude < 140
	f.dy += ((if near then snowOff(s) else 0) - f.dy) * (1 - math.exp(-12 * dt))
	s.y += f.dy + (if s.mode == "lift" then 0 else GEAR)
	-- The way their skis lie: along the slope, over on their edges in a turn.
	local flat = CFrame.new(s.x, s.y, s.z) * A(0, s.yaw, 0) * A(s.pitch, 0, 0) * A(0, 0, -f.lean)
	local body = if o.board then flat * A(0, SIDE_ON, 0) else flat
	local t = now % 3600 + o.id * 5.3
	local pose: any
	if sat then
		body = CFrame.new(s.x, s.y, s.z) * A(0, s.yaw, 0) * CFrame.new(0, 0.25 - TownLife.SIT_HIP * k, 0)
		local swing = math.sin(t * 1.1) * 0.08
		local rest = A(-0.75, 0, 0)
		pose = { hip = TownLife.SIT_HIP, lean = -0.05, twist = 0, nod = 0.04, look = math.sin(t * 0.31) * 0.6, legs = { { -math.pi / 2 + 0.1, math.pi / 2 - 0.2 + swing }, { -math.pi / 2 + 0.1, math.pi / 2 - 0.2 - swing } }, arms = { rest * A(0, 0, 0.12), rest * A(0, 0, -0.12) } }
	else
		-- Knees bent, more the faster they go (easing down into it as they push off).
		local quick = math.clamp(s.speed / 34, 0, 1)
		local e = 1 - math.exp(-5 * dt)
		f.bend += ((if s.mode == "ski" then 0.4 + quick * 0.3 else 0.18) - f.bend) * e
		f.push += ((if s.mode == "walk" and s.speed > 1 then 1 else 0) - f.push) * e
		local glance = if s.mode == "wait" or s.mode == "carpet" then math.sin(t * 0.4) * 0.35 else 0
		if o.board then
			local a, splay = f.bend, 0.3
			local hip = LEG - (LEG - 0.03) * (1 - math.cos(a) * math.cos(splay))
			local sway = math.sin(t * 1.7) * 0.08
			local lean = 0.12 + a * 0.35
			pose = {
				hip = hip,
				lean = lean,
				twist = 0,
				nod = -lean * 0.6,
				look = -SIDE_ON + 0.25 + glance,
				legs = { { -a, 2 * a, splay }, { -a, 2 * a, splay } },
				-- (Arms out for balance, further the harder they lean on an edge.)
				arms = { A(-0.2, 0, 0) * A(0, 0, -0.65 - sway - math.abs(f.lean) * 0.5), A(-0.2, 0, 0) * A(0, 0, 0.65 - sway + math.abs(f.lean) * 0.5) },
				elbows = { 0.4, 0.4 },
			}
		else
			-- (Poles out ahead; planted turn about when they shuffle along.)
			pose = PeopleMotion.ski(fig, f.bend, f.lean, math.sin(t * 4.2) * f.push)
			pose.look += glance
		end
	end
	pose.flat = true
	local bones = TownLife.pose(fig, body, pose, eye, list, cfs)
	local eyes = if fig.human then EYES.human else EYES.blocky
	if f.lens.Size.X ~= eyes.wide * k then
		f.lens.Size = Vector3.new(eyes.wide, 0.05, 0.05) * k
		f.strap.Size = Vector3.new(0.02, eyes.dia, eyes.dia) * k
	end
	table.insert(list, f.lens)
	table.insert(cfs, bones[3] * CFrame.new(0, eyes.y * k, (eyes.z + eyes.dia / 2 - 0.015) * k))
	table.insert(list, f.strap)
	table.insert(cfs, bones[3] * CFrame.new(0, eyes.y * k, eyes.z * k) * A(0, 0, math.pi / 2))
	-- Their gear: under their boots and in their hands; in the gondola, in the rack by its door.
	local at: { [string]: CFrame } = {}
	local cabin = riding and o.hill == "devil"
	if cabin and sat then
		local cx, cy, cz, yaw = Lifts.car("gondola", s.car, now)
		local rack = CFrame.new(cx, cy, cz) * A(0, yaw, 0) * CFrame.new(4.05, -11, if o.seat > 3 then 2.6 else -2.6)
		local up = A(math.pi / 2, 0, 0)
		at.Board = rack * A(0, math.pi / 2, 0) * up
		at.Left, at.Right = rack * CFrame.new(0, 0, -0.35) * A(0, math.pi / 2, 0) * up, rack * CFrame.new(0, 0, 0.35) * A(0, math.pi / 2, 0) * up
		at.LeftPole, at.RightPole = rack * CFrame.new(0.2, 1.2, -0.75), rack * CFrame.new(0.2, 1.2, 0.75)
	else
		local turned = (if sat then body * A(0.12, 0, 0) else flat).Rotation * FACE
		local function sole(bone: number): Vector3
			-- (Under the boot, held flat: TownLife.pose's `flat`.)
			local ankle = (bones[bone] * CFrame.new(0, -fig.shin * k, 0)).Position
			return ankle + (bones[1].Rotation * Vector3.new(0, -fig.ankle * k, 0.02 * k)) - turned.UpVector * GEAR
		end
		if o.board then
			at.Board = CFrame.new(sole(SHIN_L):Lerp(sole(SHIN_R), 0.5)) * (if sat then turned * A(0, math.pi / 2, 0) else turned)
		else
			at.Left, at.Right = CFrame.new(sole(SHIN_L)) * turned, CFrame.new(sole(SHIN_R)) * turned
			for side, bone in { LeftPole = ARM_L, RightPole = ARM_R } do
				local hand = ((fig.fores and fig.fores[bone] or bones[bone]) * CFrame.new(0, -0.215 * k, 0.02 * k)).Position
				local out = if side == "LeftPole" then 0.12 else -0.12
				at[side] = CFrame.new(hand) * turned * A(if sat then -1.35 else -0.5 - 0.5 * math.clamp(s.speed / 34, 0, 1), 0, out)
			end
		end
	end
	for _, b in f.gear do
		table.insert(list, b.part)
		table.insert(cfs, at[b.on] * b.rest)
	end
end

-- One frame (for start and the emulator); `eyeAt` the camera's position, `clock` the server's time.
function SnowSkiers.attach(): (dt: number, eyeAt: Vector3?, clock: number?) -> ()
	local away = true
	return function(dt: number, eyeAt: Vector3?, clock: number?)
		local on = player:GetAttribute("InSnowcrest") == true
		if not on and away then
			return
		end
		local list: { BasePart }, cfs: { CFrame } = {}, {}
		away = not on
		if on then
			if not folder then
				build()
			end
			local cam = workspace.CurrentCamera
			local eye = eyeAt or (cam and cam.CFrame.Position) or Vector3.zero
			local now = clock or workspace:GetServerTimeNow()
			for _, f in folk do
				draw(f, now, math.min(dt, 0.1), eye, list, cfs)
			end
		else
			for _, f in folk do
				hide(f, list, cfs)
			end
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

function SnowSkiers._folk(): { Person }
	return folk
end

function SnowSkiers.start()
	local step = SnowSkiers.attach()
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
	end)
end

return SnowSkiers
