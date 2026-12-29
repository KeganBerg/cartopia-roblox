--!strict
-- What the plain pieces of a town's buildings are made of. The web game draws them in flat colours;
-- its painted walls already come across as brick, siding and shingles (tools/models/build.mjs
-- TEX_MATERIAL), and here the pieces round them follow: brown doors, benches and fences are wood,
-- stone trim is limestone, grey footings and lots concrete. Everything else stays smooth. Plaster on
-- pale walls and metal on grey caps were tried in Studio (2026-12-29) and came out dark and blotchy.

local TownFinish = {}

local function set(list: string): { [string]: boolean }
	local out = {}
	for hex in string.gmatch(list, "%x+") do
		out[string.lower(hex)] = true
	end
	return out
end
local WOOD = set("8d6e63 5d4037 4e342e 6d4c41 795548 3e2723 775348 966742 a06744 8d5a3b 764a30 8b5a2b a1724a 7b5e57")
local STONE = set("f5f1e8 e8e2d6 e0ddd5 fbf7ee efe6d5 e6decd d9d0be d9d2c4 d7ccc8 a1887f")
local GREY = set("b0bec5 90a4ae 78909c 607d8b 546e7a 455a64 37474f 263238 bdbdbd 9e9e9e 757575 616161 424242 a8a8a8 8d8f91 c5ced3 5f646b")
local SMALL = 1.2 -- studs: pieces with a second side under this (rails, frames) stay as they are
local LOG = 5 -- times as long as it's wide: a log, post or trunk, where wood's grain runs across it
local FOOTING = 2.6 -- studs off the ground: flat grey slabs up to here are footings and lots

-- A plain piece's material by its colour (hex, no #), its size in studs as it stands and how high its
-- middle is off the ground, or nil to stay smooth. like: the siding or brick that colour already is
-- elsewhere on the same building.
function TownFinish.material(hex: string, x: number, y: number, z: number, high: number, like: string?): string?
	local long, thin = math.max(x, y, z), math.min(x, y, z)
	local mid = x + y + z - long - thin
	if mid < SMALL then
		return nil
	end
	local wall = y >= 5 and math.max(x, z) >= 8
	if like then
		return if y >= 2.5 and mid >= 2.5 then like else nil -- (porches and gables too, not flat caps)
	elseif WOOD[hex] then
		if long > LOG * mid and thin > 0.5 * mid then
			return nil
		end
		return if wall and long >= 14 then "WoodPlanks" else "Wood"
	elseif STONE[hex] then
		return "Limestone"
	elseif GREY[hex] and y < 2 and math.min(x, z) > 4 and high < FOOTING then
		return "Concrete"
	end
	return nil
end

local LIKE: { [string]: boolean } = { WoodPlanks = true, Brick = true }

-- Gives a building's plain pieces their materials. Before its colour theme (shared/CityTint), which
-- changes the colours they're told by.
function TownFinish.apply(model: Model)
	local like: { [string]: string } = {}
	local plain: { BasePart } = {}
	local ground = model:GetPivot().Position.Y
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") or p.Transparency > 0.05 or p:GetAttribute("Vehicle") or p:GetAttribute("Paint") then
			continue
		end
		if LIKE[p.Material.Name] then
			like[string.lower(p.Color:ToHex())] = p.Material.Name
		elseif p.Material == Enum.Material.SmoothPlastic and (p:IsA("MeshPart") or (p:IsA("Part") and p.Shape == Enum.PartType.Block)) and not p:GetAttribute("Live") and #p:GetChildren() == 0 then
			-- (A piece with children is a sign, a curtain wall's glass or a squashed ball.)
			table.insert(plain, p)
		end
	end
	for _, p in plain do
		local hex, s = string.lower(p.Color:ToHex()), p.Size
		-- (Its size as it stands: many slabs are walls laid flat.)
		local cf = p.CFrame
		local r, u, b = cf.XVector, cf.YVector, cf.ZVector
		s = Vector3.new(
			math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(b.X) * s.Z,
			math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(b.Y) * s.Z,
			math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(b.Z) * s.Z
		)
		local m = TownFinish.material(hex, s.X, s.Y, s.Z, cf.Position.Y - ground, like[hex])
		if m then
			p.Material = (Enum.Material :: any)[m]
		end
	end
end

return TownFinish
