--!strict
-- Life on Mango Key, on this player's client while they're on the island (client/Island sets
-- OnIsland):
--
--   - the Coast Road's traffic (shared/IslandTraffic): island jeeps, beach cars, a camper,
--     scooters with their riders, tuk-tuks and the open-top Port Sol bus going round both ways,
--     keeping to their lane, following at a gap, slowing for the bends, passing the slow ones when
--     the other lane is clear, and stopping for anyone on the road in front of them (then swinging
--     round if they stay put). The cars are the game's real models (client/WorldLife's traffic
--     size, small pieces hidden far off, wheels rolling); the tuk-tuks and the bus are built from
--     IslandTraffic's pieces, wheels turning, a driver at the wheel.
--
-- None of it touches the game: each player sees their own. Nothing is made until the player first
-- lands on the island; when they leave it all goes out of sight and stops. Parts are moved with one
-- BulkMoveTo a frame, and a phone gets the smaller fleet.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Island = require(Shared:WaitForChild("Island")) :: any
local Traffic = require(Shared:WaitForChild("IslandTraffic")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local WorldLife = require(script.Parent.WorldLife) :: any
local CarDetail = require(script.Parent.CarDetail) :: any
local TownLife = require(script.Parent.TownLife) :: any
local Detail = require(script.Parent.Detail) :: any

local IslandLife = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)
local SHOWN = 1300 -- studs from the camera a vehicle is drawn within
local WHEEL = "Tyre$" -- (and its Rim and Hub: the built vehicles' wheel pieces)

type Ride = {
	car: any, -- IslandTraffic's Car
	model: Model?, -- a game car (or bike)
	detail: any?,
	parts: { BasePart }?, -- a built one (tuk-tuk, bus): its parts, where each sits on it, which turn
	rests: { CFrame }?,
	wheels: { [number]: number }?, -- part index -> wheel radius
	roll: number,
	fig: any?, -- its driver or rider
	seat: any?,
	shown: boolean,
	lat: number,
}

local rides: { Ride } = {}
local folder: Folder? = nil

local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

-- A driver for a tuk-tuk or the bus: one of the townspeople, in a bright island shirt.
local SHIRTS = { "#ff8a5b", "#3fc1c9", "#ffd166", "#f78fb3", "#8bd17c" }
local function driver(i: number, parent: Instance): any
	local p = TownLife.person(`{i * 131}:islanddriver`, "", { 0, 0 })
	p.type = "walker"
	p.look.top = "tee"
	p.colors.shirt = SHIRTS[i % #SHIRTS + 1]
	local fig = TownLife.figure(p, parent)
	for _, x in fig.model:GetDescendants() do
		if x:IsA("BasePart") then
			quiet(x)
		end
	end
	return fig
end

-- Seats a driver or rider at `at` (the vehicle's pivot on the road), as client/WorldLife seats its
-- bikes' riders.
local function sit(fig: any, seat: any, at: CFrame, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local K = fig.k
	local HIP = 0.25
	local base = at * CFrame.new(seat.x or 0, seat.y - HIP * K, seat.z)
	local legs, arms = {}, {}
	for i, sd in { -1, 1 } do
		legs[i] = { seat.thigh, seat.knee }
		arms[i] = CFrame.Angles(seat.reach, 0, 0) * CFrame.Angles(0, 0, sd * seat.spread)
	end
	TownLife.pose(fig, base, { hip = HIP, lean = seat.lean, twist = 0, nod = -seat.lean * 0.7, look = 0, legs = legs, arms = arms }, eye, list, cfs)
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "IslandLife"
	f.Parent = workspace
	folder = f
	for i, car in Traffic.fleet(Detail.low()) do
		local k = car.kind
		local r: Ride = { car = car, roll = 0, shown = true, lat = car.lat }
		local pieces = Traffic.pieces(k, car.color)
		if pieces then
			local m = Instance.new("Model")
			m.Name = `island{k.kind}{i}`
			local parts, rests, wheels = {}, {}, {}
			for _, p in pieces do
				local part, cf = Farmland.make(p, CFrame.identity)
				quiet(part)
				part.Parent = m
				table.insert(parts, part)
				table.insert(rests, cf)
				if string.match(p.n, WHEEL) or string.match(p.n, "Rim$") or string.match(p.n, "Hub$") then
					-- (Spare wheels hang still.)
					if not string.match(p.n, "Spare") then
						wheels[#parts] = p.y
					end
				end
			end
			m.Parent = f
			r.parts, r.rests, r.wheels = parts, rests, wheels
			r.seat = Traffic.SEATS[k.kind]
			r.fig = driver(i, f)
		else
			local id = k.model :: string
			local seat = if k.kind == "scooter" then WorldLife.bikeSeat("scooter") else nil
			local build = if seat and Builder.has(`bike:{id}`) then `bike:{id}` else id
			local m, detail = WorldLife.trafficCar(build, car.color)
			if not m then
				continue
			end
			m.Name = `island{id}{i}`
			m:PivotTo(HIDDEN)
			m.Parent = f
			r.model, r.detail = m, detail
			if seat and build ~= id then
				r.seat = seat
				r.fig = WorldLife.rider(car.color)
			end
		end
		table.insert(rides, r)
	end
end

-- Everyone standing or driving on the road: the traffic stops for them.
local function blocks(): { any }
	local out = {}
	for _, p in Players:GetPlayers() do
		local ch = p.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if root and Island.inBox(root.Position.X, root.Position.Z) then
			-- (In a car they take a car's room.)
			local seated = hum ~= nil and hum.SeatPart ~= nil
			local b = Traffic.blockAt(root.Position.X, root.Position.Z, if seated then 7 else 2.5)
			if b then
				table.insert(out, b)
			end
		end
	end
	return out
end

local function hideAll(list: { BasePart }, cfs: { CFrame })
	for _, r in rides do
		if r.shown then
			r.shown = false
			if r.model then
				r.model:PivotTo(HIDDEN)
			end
			if r.parts then
				for _, part in r.parts do
					table.insert(list, part)
					table.insert(cfs, HIDDEN)
				end
			end
			if r.fig then
				TownLife.hideFigure(r.fig, list, cfs)
			end
		end
	end
end

-- One frame of it (rawDt seconds); `eye` the camera's position (default: the current camera's).
-- Returned by IslandLife.attach for client/IslandLife.start and the emulator
-- (tools/emulate/islandlife.luau).
function IslandLife.attach(): (rawDt: number, eye: Vector3?) -> ()
	local away = true
	return function(rawDt: number, eyeAt: Vector3?)
		local on = player:GetAttribute("OnIsland") == true
		local list, cfs = {}, {}
		if not on then
			if not away then
				away = true
				hideAll(list, cfs)
				if #list > 0 then
					workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
				end
			end
			return
		end
		away = false
		if not folder then
			build()
		end
		local dt = math.min(rawDt, 0.1)
		local cars = {}
		for _, r in rides do
			table.insert(cars, r.car)
		end
		Traffic.step(cars, blocks(), dt)
		local cam = workspace.CurrentCamera
		local eye = eyeAt or (if cam then cam.CFrame.Position else Vector3.zero)
		for _, r in rides do
			local c = r.car
			local rate = (c.lat - r.lat) / dt
			r.lat = c.lat
			local x, y, z, fx, fz, pitch = Traffic.pose(c, rate)
			local at = Vector3.new(x, y, z)
			local far = (at - eye).Magnitude
			if far > SHOWN then
				if r.shown then
					r.shown = false
					if r.model then
						r.model:PivotTo(HIDDEN)
					end
					if r.parts then
						for _, part in r.parts do
							table.insert(list, part)
							table.insert(cfs, HIDDEN)
						end
					end
					if r.fig then
						TownLife.hideFigure(r.fig, list, cfs)
					end
				end
				continue
			end
			r.shown = true
			-- (The models face +z.)
			local cf = CFrame.new(at) * CFrame.Angles(0, math.atan2(fx, fz), 0) * CFrame.Angles(-pitch, 0, 0)
			if r.model then
				r.model:PivotTo(cf)
				if r.detail then
					CarDetail.lod(r.detail, far)
					CarDetail.wheels(r.detail, cf, dt)
				end
			elseif r.parts and r.rests then
				local wheels = r.wheels or {}
				r.roll += c.v * dt
				for i, part in r.parts do
					local rest = r.rests[i]
					local rad = wheels[i]
					if rad then
						rest *= CFrame.Angles(r.roll / rad, 0, 0)
					end
					table.insert(list, part)
					table.insert(cfs, cf * rest)
				end
			end
			if r.fig and r.seat then
				sit(r.fig, r.seat, cf, eye, list, cfs)
			end
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- The traffic now (for the emulator's checks).
function IslandLife._rides(): { Ride }
	return rides
end

function IslandLife.start()
	local step = IslandLife.attach()
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
	end)
end

return IslandLife
