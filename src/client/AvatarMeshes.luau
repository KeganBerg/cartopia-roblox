--!strict
-- The townspeople's meshes (tools/models/props/avatar.mjs, uploaded with the game's other meshes as
-- Catalog models "avatar:<name>"): the human style's body and face, haircuts, hats and clothes for
-- both body styles. client/TownLife dresses its figures with them.
--
--   AvatarMeshes.ready()        whether every one this build has is on this client
--   AvatarMeshes.make(name, k)  a copy of one, sized for a figure k studs to the unit, and where it
--                               sits from the joint it hangs on; nil until it's here

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local AvatarShapes = require(Shared:WaitForChild("AvatarShapes")) :: any

local AvatarMeshes = {}

-- Previews (tools/emulate/faces.luau) have no uploaded meshes: they draw each from its key instead.
AvatarMeshes.preview = false

type Made = { template: BasePart, cf: CFrame, size: Vector3 }
local made: { [string]: Made } = {}

local allHere = false
function AvatarMeshes.ready(): boolean
	if allHere or AvatarMeshes.preview then
		return true
	end
	-- (A piece merged since the last upload isn't in this build's Catalog yet: people go without that
	-- one, rather than everyone going back to plain parts till the next publish.)
	if not Builder.has("avatar:hHead") then
		return false
	end
	for name in AvatarShapes.SHAPES do
		local id = `avatar:{name}`
		if Builder.has(id) and not Builder.complete(id) then
			return false
		end
	end
	allHere = true
	return true
end

local function find(name: string): Made?
	local hit = made[name]
	if hit then
		return hit
	end
	local shape = AvatarShapes.SHAPES[name]
	if not shape then
		return nil
	end
	if AvatarMeshes.preview then
		local p = Instance.new("Part")
		p:SetAttribute("Mesh", `avatar:{name}`)
		hit = { template = p, cf = CFrame.new(unpack(shape.centre)), size = Vector3.new(unpack(shape.size)) }
	elseif Builder.has(`avatar:{name}`) and Builder.complete(`avatar:{name}`) then
		local model = Builder.build(`avatar:{name}`)
		local p = model and model:FindFirstChildWhichIsA("BasePart", true)
		if p then
			hit = { template = p, cf = p.CFrame, size = p.Size }
		end
	end
	if hit then
		local t = hit.template
		t.Anchored = true
		t.CanCollide = false
		t.CanTouch = false
		t.CanQuery = false
		t.CastShadow = false
		t.Material = Enum.Material.SmoothPlastic
		made[name] = hit
	end
	return hit
end

function AvatarMeshes.make(name: string, k: number): (BasePart?, CFrame)
	local hit = find(name)
	if not hit then
		return nil, CFrame.identity
	end
	local s = k / AvatarShapes.K
	local p = hit.template:Clone()
	p.Name = name
	p.Size = hit.size * s
	return p, CFrame.new(hit.cf.Position * s) * hit.cf.Rotation
end

return AvatarMeshes
