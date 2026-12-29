--!nocheck
-- The drift look's Studio check, server side (tools/studio/driftbuild.py): a wide asphalt pad over the
-- road into Velora to drift on, so nothing's in the way and the city is still in the picture.
if not game:GetService("RunService"):IsStudio() then
	return
end
local CityStreets = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CityStreets"))
local d = CityStreets.MERIDIAN
local near = if math.abs(d.zs[1] - d.highway) < math.abs(d.zs[#d.zs] - d.highway) then d.zs[1] else d.zs[#d.zs]
local x, z = CityStreets.toWorld(d, 0, d.highway + (near - d.highway) * 0.1)
local pad = Instance.new("Part")
pad.Name = "DriftPad"
pad.Anchored = true
pad.Size = Vector3.new(900, 2, 900)
pad.CFrame = CFrame.new(x, d.y + 60, z)
pad.Material = Enum.Material.Asphalt
pad.Color = Color3.fromHex("#4a4d52")
pad.Parent = game:GetService("ReplicatedStorage")
local copy = pad:Clone()
copy.Parent = workspace
