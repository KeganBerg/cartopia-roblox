--!strict
-- The grass, flowers, ferns and shrubs round the player move: they lean aside from everyone walking
-- or driving through them, lie down under a car, spring back up behind it, and sway a little in the
-- breeze (shared/PlantLean works out how far). client/Farmland hands over each plant as it builds it;
-- a plant's pieces share one `sway` table (shared/Nature), so they lean together about its foot.
--
-- Only the nearest plants move, fewer and closer on phones and low graphics, and the breeze dies
-- away towards the edge of that, so none starts or stops in view. A plant that's standing still or
-- off the screen isn't written at all. With Reduce Motion on there's no breeze.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlantLean = require(Shared:WaitForChild("PlantLean"))
local Look = require(Shared:WaitForChild("WildAirLook"))
local weather = require(Shared:WaitForChild("Game"):WaitForChild("weather")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local InView = require(script.Parent:WaitForChild("InView"))
local WildAir = require(script.Parent:WaitForChild("WildAir")) :: any

local PlantSway = {}

local REACH, REACH_LOW = 60, 32 -- studs round the player
local MOST, MOST_LOW = 220, 60 -- plants moving at once
local AGAIN = 0.3 -- seconds between looks at which are near
local STEP_LOW = 1 / 30 -- phones move them this often
local SQ = 16 -- the plants are kept by squares this wide
local STILL = 0.003 -- radians: a smaller change isn't written
local FEET = 3 -- a walker's root is about this far over their feet
local LONG, WIDE = 9, 4 -- half a car

type Sway = { x: number, y: number, z: number, give: number, r: number }
type Piece = { part: BasePart, rest: CFrame?, model: Instance }
type Plant = {
	foot: Vector3,
	give: number,
	r: number,
	own: number,
	key: number,
	pieces: { Piece },
	lx: number, lz: number, -- the lean, and how fast it's changing
	vx: number, vz: number,
	dx: number, dz: number, -- the lean it's drawn at
	far: number, -- how far off it was at the last look
}

local plants: { [Sway]: Plant } = {}
local squares: { [number]: { [Plant]: boolean } } = {}
local models: { [Instance]: { [Sway]: boolean } } = {}
local near: { Plant } = {}
local edge = REACH -- how far off the furthest that moves is

local function keyOf(x: number, z: number): number
	return (math.floor(x / SQ) + 4096) * 8192 + math.floor(z / SQ) + 4096
end

-- Lets go of everything in `model` (it's been destroyed).
local function forget(model: Instance)
	local of = models[model]
	models[model] = nil
	for sway in of or {} do
		local plant = plants[sway]
		if plant then
			for i = #plant.pieces, 1, -1 do
				if plant.pieces[i].model == model then
					table.remove(plant.pieces, i)
				end
			end
			if #plant.pieces == 0 then
				plants[sway] = nil
				local sq = squares[plant.key]
				if sq then
					sq[plant] = nil
					if next(sq) == nil then
						squares[plant.key] = nil
					end
				end
			end
		end
	end
end

-- One piece of a plant, standing where it was built, in `model`; `frame` is what `sway` is in.
function PlantSway.add(model: Instance, part: BasePart, sway: Sway, frame: CFrame)
	local plant = plants[sway]
	if not plant then
		local foot = frame * Vector3.new(sway.x, sway.y, sway.z)
		local made: Plant = {
			foot = foot, give = sway.give, r = sway.r, own = (foot.X * 0.731 + foot.Z * 0.417) % 1, key = keyOf(foot.X, foot.Z), pieces = {},
			lx = 0, lz = 0, vx = 0, vz = 0, dx = 0, dz = 0, far = math.huge,
		}
		plants[sway] = made
		squares[made.key] = squares[made.key] or {}
		squares[made.key][made] = true
		plant = made
	end
	local of = models[model]
	if not of then
		of = {}
		models[model] = of
		model.Destroying:Once(function()
			forget(model)
		end)
	end
	(of :: any)[sway] = true
	table.insert((plant :: Plant).pieces, { part = part, model = model })
end

-- Draws a plant at its lean.
local function draw(plant: Plant, parts: { BasePart }, cfs: { CFrame })
	local angle = math.sqrt(plant.lx * plant.lx + plant.lz * plant.lz)
	local turn: CFrame? = nil
	if angle > 1e-4 then
		-- (A wide one sinks a little as it tips, so its high side stays on the ground.)
		local foot = plant.foot
		turn = CFrame.new(foot - Vector3.new(0, plant.r * math.sin(angle), 0)) * CFrame.fromAxisAngle(Vector3.new(plant.lz / angle, 0, -plant.lx / angle), angle) * CFrame.new(-foot)
	end
	local all = true
	for _, piece in plant.pieces do
		local part = piece.part
		if part.Transparency >= 1 then
			all = false
			continue -- (its mesh isn't here yet: client/AnimalMeshes still has to turn it)
		end
		local rest = piece.rest
		if not rest then
			rest = part.CFrame
			piece.rest = rest
		end
		table.insert(parts, part)
		table.insert(cfs, if turn then turn * (rest :: CFrame) else rest :: CFrame)
	end
	if all then
		plant.dx, plant.dz = plant.lx, plant.lz
	end
end

-- Which plants are nearest `at`.
local function look(at: Vector3, low: boolean)
	local reach = if low then REACH_LOW else REACH
	local list: { Plant } = {}
	for ix = math.floor((at.X - reach) / SQ), math.floor((at.X + reach) / SQ) do
		for iz = math.floor((at.Z - reach) / SQ), math.floor((at.Z + reach) / SQ) do
			for plant in squares[(ix + 4096) * 8192 + iz + 4096] or {} do
				plant.far = (plant.foot - at).Magnitude
				if plant.far < reach then
					table.insert(list, plant)
				end
			end
		end
	end
	edge = reach
	local most = if low then MOST_LOW else MOST
	if #list > most then
		table.sort(list, function(a, b)
			return a.far < b.far
		end)
		edge = list[most].far
		for i = #list, most + 1, -1 do
			list[i] = nil
		end
	end
	-- (One that's still leaning goes on till it's upright.)
	local has: { [Plant]: boolean } = {}
	for _, plant in list do
		has[plant] = true
	end
	for _, plant in near do
		if not has[plant] and #plant.pieces > 0 and (plant.dx ~= 0 or plant.dz ~= 0) then
			plant.far = math.huge
			table.insert(list, plant)
		end
	end
	near = list
end

-- Everyone within reach of the plants that move, on foot or in a car.
local function pushers(at: Vector3): { PlantLean.Pusher }
	local out: { PlantLean.Pusher } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root and (root.Position - at).Magnitude < REACH + LONG then
			local cf = root.CFrame
			local face = cf.LookVector * Vector3.new(1, 0, 1)
			face = if face.Magnitude > 0.01 then face.Unit else Vector3.zAxis
			local car = character:FindFirstChild("Car") ~= nil
			table.insert(out, { x = cf.X, y = cf.Y - FEET, z = cf.Z, fx = face.X, fz = face.Z, long = if car then LONG else nil, wide = if car then WIDE else nil })
		end
	end
	return out
end

local since, lastAt = math.huge, nil :: Vector3?
local low, calm = false, false

-- One frame, `t` seconds in.
function PlantSway.step(t: number, dt: number)
	local cam = workspace.CurrentCamera
	if not cam or next(plants) == nil then
		return
	end
	-- (Round the player, whom the camera looks at, not round the camera swinging about them.)
	local at = cam.Focus.Position
	since += dt
	if since >= AGAIN then
		local moved = if lastAt and since < 1 then at - lastAt else Vector3.zero
		since, lastAt = 0, at
		low, calm = Detail.low(), WildAir.calm()
		look(at + (if moved.Magnitude < 150 then moved else Vector3.zero), low)
	end
	if #near == 0 then
		return
	end
	local who = pushers(at)
	local gust = if calm then 0 else Look.gust(t, weather.weatherNow().wind)
	local see = InView.now()
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for _, plant in near do
		local foot = plant.foot
		local tx, tz = 0, 0
		for _, p in who do
			local x, z = PlantLean.push(foot.X, foot.Y, foot.Z, p, plant.r)
			if x * x + z * z > tx * tx + tz * tz then
				tx, tz = x, z
			end
		end
		local held = tx ~= 0 or tz ~= 0
		tx, tz = tx * plant.give, tz * plant.give
		local fade = math.clamp((edge - plant.far) / (edge * 0.35), 0, 1)
		if gust > 0 and fade > 0 then
			local bx, bz = PlantLean.breeze(foot.X, foot.Z, t, gust, plant.own)
			local k = fade * math.sqrt(plant.give) -- (a shrub's leaves still stir)
			tx, tz = tx + bx * k, tz + bz * k
		end
		if tx == 0 and tz == 0 and math.abs(plant.lx) + math.abs(plant.lz) < STILL and math.abs(plant.vx) + math.abs(plant.vz) < 0.02 then
			plant.lx, plant.lz, plant.vx, plant.vz = 0, 0, 0, 0
			if plant.dx ~= 0 or plant.dz ~= 0 then
				draw(plant, parts, cfs) -- (exactly as it was built)
			end
			continue
		end
		plant.lx, plant.vx = PlantLean.spring(plant.lx, plant.vx, tx, held, dt)
		plant.lz, plant.vz = PlantLean.spring(plant.lz, plant.vz, tz, held, dt)
		if math.abs(plant.lx - plant.dx) + math.abs(plant.lz - plant.dz) > STILL and see(foot, 8) then
			draw(plant, parts, cfs)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function PlantSway.start()
	local t, waited = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		waited += dt
		if low and waited < STEP_LOW - 0.004 then
			return
		end
		t += waited
		PlantSway.step(t, math.min(waited, 0.1))
		waited = 0
	end)
end

return PlantSway
