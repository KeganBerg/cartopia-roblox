--!strict
-- Rally HQ's prize car (shared/DesertHQ): the real Dust Devil on its plinth in the open bay, the
-- car Gold on every stage wins. Built when this player comes near, turning slowly while they're
-- close enough to look at it, gone again once they've left.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HQ = require(Shared:WaitForChild("DesertHQ")) :: any
local Rally = require(Shared:WaitForChild("DesertRally")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Paint = require(Shared:WaitForChild("Models"):WaitForChild("Paint")) :: any

local Client = {}

local NEAR, FAR = 420, 520 -- built inside NEAR, gone past FAR
local TURN = 90 -- turning inside this
local RATE = 0.22 -- radians a second
local LONG = 18 -- the car's length on the plinth
local TRY = 20 -- seconds before asking again for a model that isn't there yet

-- The car, scaled to the plinth, its wheels on it at `at` (its model faces +Z).
-- (Snowcrest Peaks' plinth on the lake too, client/SnowLake: its own car's id.)
function Client.build(at: CFrame, which: string?): Model?
	local id = which or Rally.ALL_GOLD.car
	local ok, car = pcall(Builder.build, id)
	if not ok or not car then
		return nil
	end
	if Builder.boxed(car) then
		car:Destroy()
		return nil
	end
	local def = (require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any).carDef(id)
	pcall(Paint.apply, car, { color = (def and def.colors and def.colors[1]) or "#e8762c", finish = "gloss" })
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	car:PivotTo(CFrame.identity)
	local _, size = car:GetBoundingBox()
	local long = math.max(size.X, size.Z)
	if long > 0 then
		car:ScaleTo(car:GetScale() * LONG / long)
	end
	car:PivotTo(at)
	-- (Its wheels on the plinth, whatever its model's own origin.)
	local low = math.huge
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local c, h = d.CFrame, d.Size / 2
			low = math.min(low, c.Position.Y - math.abs(c.RightVector.Y) * h.X - math.abs(c.UpVector.Y) * h.Y - math.abs(c.LookVector.Y) * h.Z)
		end
	end
	if low < math.huge then
		car:PivotTo(at + Vector3.new(0, at.Position.Y - low, 0))
	end
	car.Name = "RallyPrizeCar"
	return car
end

-- Shows car `id` at `spot` facing yaw while `here()` and near enough, for good.
function Client.show(id: string, spot: Vector3, yaw: number, here: () -> boolean)
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local car: Model? = nil
		local pivot = CFrame.identity
		local turned = 0
		local spin: RBXScriptConnection? = nil
		while true do
			local cam = workspace.CurrentCamera
			local d = if cam and here() then (cam.CFrame.Position - spot).Magnitude else math.huge
			local wait = 1
			if not car and d < NEAR then
				car = Client.build(CFrame.new(spot) * CFrame.Angles(0, yaw, 0), id)
				if car then
					pivot = CFrame.new(-spot) * car:GetPivot()
					turned = 0
					car.Parent = workspace
				else
					wait = TRY
				end
			elseif car and d > FAR then
				car:Destroy()
				car = nil
			end
			local c = car
			if c and d < TURN and not spin then
				spin = RunService.Heartbeat:Connect(function(dt: number)
					turned += dt * RATE
					c:PivotTo(CFrame.new(spot) * CFrame.Angles(0, turned, 0) * pivot)
				end)
			elseif spin and (not c or d >= TURN) then
				spin:Disconnect()
				spin = nil
			end
			task.wait(wait)
		end
	end)
end

function Client.start()
	local P = HQ.PLINTH
	local x, y, z = HQ.world(P.a, P.top, P.b)
	-- (Nose out of the bay, a little to one side.)
	Client.show(Rally.ALL_GOLD.car, Vector3.new(x, y, z), HQ.YAW + math.pi + P.turn, function()
		return Players.LocalPlayer:GetAttribute("InDesert") == true
	end)
end

return Client
