--!nocheck
-- The wet roads' Studio check, server side (tools/studio/wetbuild.py): a long straight stretch of road
-- standing over the way into Velora, so nothing's in the way and the city is still in the picture.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local RoadLook = require(Shared:WaitForChild("RoadLook"))
local d = CityStreets.MERIDIAN
local near = if math.abs(d.zs[1] - d.highway) < math.abs(d.zs[#d.zs] - d.highway) then d.zs[1] else d.zs[#d.zs]
local x, z = CityStreets.toWorld(d, 0, d.highway + (near - d.highway) * 0.1)
local pad = Instance.new("Part")
pad.Name = "WetPad"
pad.Anchored = true
pad.Size = Vector3.new(120, 2, 1800)
pad.CFrame = CFrame.new(x, d.y + 60, z)
RoadLook.paint(pad)
pad.Parent = workspace
local copy = pad:Clone()
copy.Parent = game:GetService("ReplicatedStorage")
