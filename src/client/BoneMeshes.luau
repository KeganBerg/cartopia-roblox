--!strict
-- Draws the bone pieces (s = "Mesh", mesh = a model of shared/BoneShapes) that shared/Catacombs,
-- shared/Sewer and shared/CoveGrotto lay out: a modelled skull, long bone, slab of stacked bone
-- ends or whole skeleton (tools/models/props/bones.mjs, uploaded with the game's other meshes as
-- Catalog models "bones:<name>"), stretched from its modelled box to the piece's box. A model comes
-- as a bone-coloured mesh and a dark one (the eye sockets', nose's and marrow's insides): the
-- bone takes the piece's colour, the dark one sits inside it as its child (welded on where the
-- piece moves, the dungeon guard, so it goes along).
--
-- The mine-like places' rough things come the same way: a piece naming a model of shared/CaveShapes
-- (rock faces, crystals, icicles, brickwork: "caves:<name>") or of shared/NatureShapes
-- ("rockA:stone", "driftB:snow") is that one mesh in the piece's colour and material.
--
-- BoneMeshes.make(p) gives the part, or nil while the meshes haven't reached this client (the
-- caller draws a plain egg then).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local BoneShapes = require(Shared:WaitForChild("BoneShapes")) :: any
local CaveShapes = require(Shared:WaitForChild("CaveShapes")) :: any
local NatureShapes = require(Shared:WaitForChild("NatureShapes")) :: any

local BoneMeshes = {}

type Sub = { template: BasePart, cf: CFrame, size: Vector3, dark: boolean }

-- Each model's meshes, from the model's own origin (found once its meshes have all arrived).
local models: { [string]: { Sub } } = {}

-- The Catalog model a piece's mesh names, and its box as modelled.
local boxes: { [string]: { id: string, size: Vector3, centre: Vector3, plain: boolean } } = {}
local function box(name: string): { id: string, size: Vector3, centre: Vector3, plain: boolean }?
	local hit = boxes[name]
	if hit then
		return hit
	end
	local cave = CaveShapes.SHAPES[name]
	local sh = cave or BoneShapes.SHAPES[name]
	if sh then
		boxes[name] = { id = `{if cave then "caves" else "bones"}:{name}`, size = Vector3.new(sh.size.x, sh.size.y, sh.size.z), centre = Vector3.new(sh.centre.x, sh.centre.y, sh.centre.z), plain = cave ~= nil }
	else
		local kit, role = string.match(name, "^(%w+):(%w+)$")
		local b = kit and NatureShapes[kit] and NatureShapes[kit][role]
		if not b then
			return nil
		end
		boxes[name] = { id = `nature:{name}`, size = Vector3.new(b[4], b[5], b[6]), centre = Vector3.new(b[1], b[2], b[3]), plain = true }
	end
	return boxes[name]
end

local function subs(name: string, id: string): { Sub }?
	local hit = models[name]
	if hit then
		return hit
	end
	if not Builder.has(id) or not Builder.complete(id) then
		return nil
	end
	local model = Builder.build(id)
	if not model then
		return nil
	end
	local list: { Sub } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d.Color
			table.insert(list, { template = d, cf = d.CFrame, size = d.Size, dark = not box(name).plain and c.R + c.G + c.B < 0.9 })
		end
	end
	-- The bone first: the part the others ride on.
	table.sort(list, function(a, b)
		return not a.dark and b.dark
	end)
	if #list == 0 then
		return nil
	end
	models[name] = list
	return list
end

-- How much a part's own axes stretch when its model stretches by s along the model's axes.
local function stretch(cf: CFrame, s: Vector3): Vector3
	local function along(v: Vector3): number
		return math.abs(v.X) * s.X + math.abs(v.Y) * s.Y + math.abs(v.Z) * s.Z
	end
	return Vector3.new(along(cf.RightVector), along(cf.UpVector), along(-cf.LookVector))
end

function BoneMeshes.make(p: any): BasePart?
	local sh = box(p.mesh or "")
	local list = sh and subs(p.mesh, sh.id)
	if not sh or not list then
		return nil
	end
	local s = Vector3.new(p.w / sh.size.X, p.h / sh.size.Y, p.d / sh.size.Z)
	local centre = sh.centre
	-- (A turn as a matrix, shared/Catacombs and CoveGrotto; or as ry then rz, shared/Sewer.)
	local r = p.r
	local at = if r then CFrame.new(p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]) else CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	local main: BasePart? = nil
	for _, sub in list do
		local part = sub.template:Clone()
		local off = (sub.cf.Position - centre) * s
		part.CFrame = at * CFrame.new(off) * sub.cf.Rotation
		part.Size = sub.size * stretch(sub.cf, s)
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		if not sub.dark then
			part.Color = Color3.fromHex(p.c)
		end
		if main then
			-- (Welded on only where the piece moves: the guard on his round.)
			if p.tag then
				part.Anchored = false
				part.Massless = true
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = main
				weld.Part1 = part
				weld.Parent = part
			else
				part.Anchored = true
			end
			part.Parent = main
		else
			part.Anchored = true
			main = part
		end
	end
	if main then
		main.Name = p.n
		if p.t then
			main.Transparency = p.t
		end
	end
	return main
end

return BoneMeshes
