--!strict
-- The hub's "Car of the Day" (shared/HubPlaza builds its stage): a different car from the model
-- library each day, in a bright paint, turning slowly on the stage's ShowTable while the camera is
-- near enough to see it. Drawn here because the cars' meshes live on the clients.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Thumb = require(script.Parent:WaitForChild("Thumb"))

local HubShow = {}

local PAINTS = { "#e53950", "#2f6fe4", "#ffb300", "#16a085", "#8e44ad", "#ff7a1a" }
local SPIN = math.rad(16) -- per second
local NEAR = 600 -- only turns with the camera this near
local SCALE = 1.6 -- against its town size

function HubShow.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		local hub = world and world:WaitForChild("Hub", 60)
		local plaza = hub and hub:WaitForChild("Plaza", 60)
		local stage = plaza and plaza:WaitForChild("ShowStage", 60)
		local turntable = stage and stage:WaitForChild("ShowTable", 60) :: BasePart?
		local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 120)
		if not turntable or not lib then
			return
		end
		local cars = lib:WaitForChild("Cars", 120)
		if lib:GetAttribute("Ready") ~= true then
			lib:GetAttributeChangedSignal("Ready"):Wait()
		end
		if not cars then
			return
		end
		local names = {}
		for _, c in cars:GetChildren() do
			table.insert(names, c.Name)
		end
		if #names == 0 then
			return
		end
		table.sort(names)
		local day = math.floor(os.time() / 86400)
		local id = names[day % #names + 1]
		local ok, car = pcall(Thumb.carModel, id, { color = PAINTS[day % #PAINTS + 1], finish = "gloss" } :: any)
		if not ok or not car then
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
		local top = turntable.Position + Vector3.new(0, turntable.Size.X / 2, 0)
		local base = CFrame.new(top)
		car:PivotTo(base)
		local cf, size = car:GetBoundingBox()
		local lift = top.Y - (cf.Position.Y - size.Y / 2)
		base = base + Vector3.new(0, lift, 0)
		car:PivotTo(base)
		car.Name = "CarOfTheDay"
		car.Parent = stage
		local angle = 0
		RunService.Heartbeat:Connect(function(dt: number)
			local cam = workspace.CurrentCamera
			if not cam or (cam.CFrame.Position - top).Magnitude > NEAR then
				return
			end
			angle = (angle + SPIN * dt) % (2 * math.pi)
			car:PivotTo(base * CFrame.Angles(0, angle, 0))
		end)
	end)
end

return HubShow
