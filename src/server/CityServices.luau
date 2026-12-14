--!strict
-- Builds Meridian City's service buildings (shared/CityServices: City Hall, the fire and police
-- stations, the hospital, the post office and the bus depot) once the mesh packs are in. Built
-- here on the server, so everyone sees the same and bumps into them; Roblox streams them in and out
-- with distance like the rest of the city.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Grand = require(Shared.Models:WaitForChild("Grand")) :: any
local Services = require(Shared:WaitForChild("CityServices")) :: any

local CityServices = {}

-- The buildings' levels 2-10 live in server/Levels/<id> (TownView.withLevels).
local function withLevels(id: string)
	local dir = script.Parent:FindFirstChild("Levels")
	local m = dir and dir:FindFirstChild(id)
	if m and m:IsA("ModuleScript") then
		Builder.addModels(require(m) :: any)
	end
end

-- One service building, glazed, sized and in place, or nil if its model isn't there.
function CityServices.build(b: any): Model?
	withLevels(b.id)
	local name = Builder.buildingName(b.id, Services.LEVEL)
	local m = if name then Builder.build(name) else nil
	if not m then
		return nil
	end
	m.Name = b.id
	-- Windows of real-looking glass that light up at night (client/WindowLights), as in the towns.
	Grand.glazeModel(m)
	m:ScaleTo(m:GetScale() * b.scale)
	m:PivotTo(CFrame.new(b.x, b.y, b.z) * CFrame.Angles(0, b.yaw, 0))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			local s = d.Size
			-- (Glass-thin and tiny bits stay out of the way, like the towns' buildings.)
			d.CanCollide = d.Transparency < 0.9 and s.X + s.Y + s.Z >= 2
		end
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

function CityServices.start()
	task.spawn(function()
		while not workspace:GetAttribute("ShapesReady") do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "CityServices"
		for _, b in Services.buildings() do
			local m = CityServices.build(b)
			if m then
				m.Parent = folder
			else
				warn(`CityServices: no model for {b.id}`)
			end
		end
		folder.Parent = workspace
	end)
end

return CityServices
