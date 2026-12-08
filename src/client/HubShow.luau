--!strict
-- The hub's two top-car stages (shared/HubPlaza builds them): "TOP CAR IN CARTOPIA" (ShowStage),
-- the highest-PI car in any player's garage, and "TOP CAR IN THIS SERVER" (ServerStage), the best
-- among the players here. The server keeps both in the Cartopia folder's TopCars attribute (JSON:
-- { game, server }, each { id, name, carName, pi, car = its look }, server/TopCars). Each car
-- turns slowly on its stage's ShowTable in its owner's paint, and the backdrop shows its name, PI
-- and owner. Drawn here because the cars' meshes live on the clients.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Thumb = require(script.Parent:WaitForChild("Thumb"))
local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any

local HubShow = {}

local SPIN = math.rad(16) -- per second
local NEAR = 600 -- only turns with the camera this near
local SCALE = 1.6 -- against its town size

-- The attribute's JSON, or empty.
function HubShow.read(json: any): { game: any?, server: any? }
	if type(json) ~= "string" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, json)
	return if ok and type(t) == "table" then t else {}
end

-- The car in its owner's look, or plainly painted until the library has it.
local function carOf(c: any): Model?
	local job = { color = c.color, finish = c.finish, stripe = c.stripe }
	local ok, car = pcall(Thumb.carModel, c.model, job :: any, c.hat, c.mods, c.skin, c.modSkin)
	if ok and car then
		return car
	end
	local built, plain = pcall(Builder.build, c.model)
	if built and plain then
		pcall(Paint.apply, plain, Paint.jobOf(c))
		return plain
	end
	return nil
end

type Spot = { stage: Model, at: CFrame, car: Model?, key: string?, base: CFrame?, labels: { [string]: TextLabel } }

local function spotOf(plaza: Instance, name: string): Spot?
	local stage = plaza:WaitForChild(name, 60) :: Model?
	local turntable = stage and stage:WaitForChild("ShowTable", 30) :: BasePart?
	local info = stage and stage:WaitForChild("Info", 30)
	local gui = info and info:FindFirstChildOfClass("SurfaceGui")
	if not stage or not turntable or not gui then
		return nil
	end
	local labels = {}
	for _, k in { "Car", "Pi", "Owner" } do
		labels[k] = gui:FindFirstChild(k) :: TextLabel
	end
	return { stage = stage, at = CFrame.new(turntable.Position + Vector3.new(0, turntable.Size.X / 2, 0)), labels = labels }
end

local function show(spot: Spot, e: any?, empty: string)
	local look = if type(e) == "table" and type(e.car) == "table" and type(e.car.model) == "string" then e.car else nil
	if spot.labels.Car then
		spot.labels.Car.Text = if look then tostring(e.carName or look.model) else empty
		spot.labels.Pi.Text = if look then `PI {math.floor(tonumber(e.pi) or 0)}` else ""
		spot.labels.Owner.Text = if look then `owned by {tostring(e.name or "?")}` else ""
	end
	local key = if look then HttpService:JSONEncode(look) else nil
	if key == spot.key and spot.car then
		return
	end
	spot.key = key
	if spot.car then
		spot.car:Destroy()
		spot.car = nil
	end
	if not look then
		return
	end
	local car = carOf(look)
	if not car then
		spot.key = nil
		return
	end
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	car:ScaleTo(car:GetScale() * SCALE)
	car:PivotTo(spot.at)
	local cf, size = car:GetBoundingBox()
	local base = spot.at + Vector3.new(0, spot.at.Position.Y - (cf.Position.Y - size.Y / 2), 0)
	car:PivotTo(base)
	car.Name = "TopCar"
	car.Parent = spot.stage
	spot.car = car
	spot.base = base
end

function HubShow.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		local hub = world and world:WaitForChild("Hub", 60)
		local plaza = hub and hub:WaitForChild("Plaza", 60)
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", 120)
		if not plaza or not remotes then
			return
		end
		local spots: { Spot } = {}
		local gameSpot, serverSpot = spotOf(plaza, "ShowStage"), spotOf(plaza, "ServerStage")
		local function draw()
			local t = HubShow.read(remotes:GetAttribute("TopCars"))
			if gameSpot then
				show(gameSpot, t.game, "Your car here?")
			end
			if serverSpot then
				show(serverSpot, t.server, "Your car here?")
			end
		end
		for _, s in { gameSpot, serverSpot } do
			if s then
				table.insert(spots, s)
			end
		end
		remotes:GetAttributeChangedSignal("TopCars"):Connect(draw)
		draw()
		-- The cars' looks come with the model library: draw them again in full once it's here.
		local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 120)
		if lib then
			lib:WaitForChild("Cars", 120)
			if lib:GetAttribute("Ready") ~= true then
				lib:GetAttributeChangedSignal("Ready"):Wait()
			end
			for _, s in spots do
				s.key = nil
			end
			draw()
		end
		local angle = 0
		RunService.Heartbeat:Connect(function(dt: number)
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			angle = (angle + SPIN * dt) % (2 * math.pi)
			for _, s in spots do
				if s.car and s.base and (cam.CFrame.Position - s.base.Position).Magnitude < NEAR then
					s.car:PivotTo(s.base * CFrame.Angles(0, angle, 0))
				end
			end
		end)
	end)
end

return HubShow
