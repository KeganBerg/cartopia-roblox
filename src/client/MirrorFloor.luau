--!strict
-- A car mirrored in a polished floor, for scenes built in a ViewportFrame (the garage turntable,
-- client/Cars). Roblox can't mirror the world in a surface, so a dimmed copy of the car stands
-- upside down under the floor: turned half round about its own length at floor height, which for
-- a car (the same both sides) is exactly its reflection. The floor over it is see-through, so the
-- copy shows in it like a reflection in polished stone. Skipped on phones and low settings
-- (client/Detail): it doubles the car's parts.

local Detail = require(script.Parent.Detail) :: any

local MirrorFloor = {}

-- How much of the car shows in the floor (0..1), and how see-through the floor is over it.
MirrorFloor.SHOW = 0.42
MirrorFloor.FLOOR = 0.3

local DROP = { "GuiBase", "ParticleEmitter", "Beam", "Trail", "Light", "Sound", "Fire", "Smoke", "Sparkles", "Highlight" }

-- Mirrors `model` (already in the ViewportFrame) under the floor at height `floor`, and makes the
-- turntable `discs` see-through over it. Returns the copy, or nil when skipped.
function MirrorFloor.add(model: Model, floor: number, discs: { BasePart }): Model?
	if Detail.low() then
		return nil
	end
	local cf, ext = model:GetBoundingBox()
	local axis = if ext.Z >= ext.X then cf.LookVector else cf.RightVector
	local at = Vector3.new(cf.Position.X, floor, cf.Position.Z)
	local flip = CFrame.new(at) * CFrame.fromAxisAngle(axis, math.pi) * CFrame.new(-at)
	local copy = model:Clone()
	copy.Name = "Mirror"
	for _, d in copy:GetDescendants() do
		local drop = false
		for _, c in DROP do
			if d:IsA(c) then
				drop = true
				break
			end
		end
		if drop then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CFrame = flip * d.CFrame
			d.Transparency = 1 - (1 - d.Transparency) * MirrorFloor.SHOW
			d.CastShadow = false
		elseif d:IsA("Decal") then
			d.Transparency = 1 - (1 - d.Transparency) * MirrorFloor.SHOW
		end
	end
	copy.Parent = model.Parent
	for _, disc in discs do
		disc.Transparency = MirrorFloor.FLOOR
	end
	return copy
end

return MirrorFloor
