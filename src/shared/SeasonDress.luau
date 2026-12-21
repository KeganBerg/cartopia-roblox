--!strict
-- The season on hand-built greenery: the trees, shrubs, hedges, weeds, flower beds and grass beds
-- that places build from plain parts (not the town's catalog models, which client/SeasonLook
-- recolours, nor the city's pieces, which shared/Metro dresses itself). It gives them the city's
-- own winter and fall looks, so a place never stands green while the land round it is frosted:
--
--   winter  leafy crowns snow-laden (Metro's street trees: #e3eaee snow), evergreen shrubs and
--           hedges darker with a cap of snow on top (Metro's planters and park hedges), weeds dry
--           straw, flowers gone, grass beds under snow (Metro's park lawns)
--   fall    leafy crowns in the web's fall leaves, every other bush turned, weeds dry olive
--   spring, summer  as built
--
-- Parts are found by name (a whole-name match), so only call it on places whose parts are named
-- for what they are. SeasonDress.part dresses one part as it's made (for builders that stream
-- parts in); SeasonDress.apply dresses everything under a root once it's built. Both do nothing
-- outside winter and fall, and dressing a part twice changes nothing more.

local SeasonDress = {}

-- Deciduous leaf balls (a tree's head).
local CROWN = { Crown = true, TreeTop = true }
-- Evergreen growth: keeps its leaves, darker in winter, snow on top.
local EVERGREEN = {
	Bush = true, Shrub = true, Hedge = true, Green = true, Leaves = true, Fern = true,
	Pine = true, Fir = true, Vine = true, Ivy = true,
}
-- What turns in the fall (a hedge or a pine stays green).
local TURNS = { Bush = true, Shrub = true }
local WEED = { Weed = true }
local FLOWER = { Flower = true }
-- Beds of grass (only when they're laid in Grass).
local BED = { Bed = true, GrassBed = true }

local SNOW = Color3.fromHex("#f1f5f7") -- Metro's HedgeSnow
local CROWN_SNOW = Color3.fromHex("#e3eaee") -- Metro's winter street-tree leaf
local BED_SNOW = Color3.fromHex("#e8eef2") -- Metro's winter park lawn
local STRAW = Color3.fromHex("#b5a27a")
local OLIVE = Color3.fromHex("#a39a4e")
-- The web game's fall palette (scene/season.ts PALETTES.fall): leaves and bushes.
local FALL_LEAVES = { "#ef6c00", "#fbc02d", "#d84315", "#ff8f00", "#c62828" }
local FALL_BUSH = { "#d84315", "#f9a825" }

local function hash(v: Vector3): number
	local n = math.sin(v.X * 12.9898 + v.Y * 4.1414 + v.Z * 78.233) * 43758.5453
	return n - math.floor(n)
end

-- Darker and a touch greyer, as evergreens look in winter light.
local function wintry(c: Color3): Color3
	local l = c.R * 0.2126 + c.G * 0.7152 + c.B * 0.0722
	local g = c:Lerp(Color3.new(l, l, l), 0.25)
	return Color3.new(g.R * 0.82, g.G * 0.82, g.B * 0.82)
end

-- The snow lying on top of an evergreen part: a flattened ball over a ball, a slab over a block.
-- Nil for shapes snow can't sit on neatly (cylinders, wedges) and for little leaves.
local function cap(p: BasePart): BasePart?
	local s = p.Size
	if math.min(s.X, s.Z) < 1.4 or s.Y < 0.8 then
		return nil
	end
	local up = p.CFrame.UpVector
	if up.Y < 0.9 then
		-- (Tipped over: its top isn't up.)
		return nil
	end
	local shape = if p:IsA("Part") then p.Shape else nil
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	local round = shape == Enum.PartType.Ball or (mesh ~= nil and mesh.MeshType == Enum.MeshType.Sphere)
	if mesh and not round then
		-- (Some other mesh: its look isn't the part's box.)
		return nil
	end
	local c = Instance.new("Part")
	c.Name = "SnowCap"
	c.Anchored = true
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	c.CastShadow = false
	c.TopSurface = Enum.SurfaceType.Smooth
	c.BottomSurface = Enum.SurfaceType.Smooth
	c.Material = Enum.Material.Snow
	c.Color = SNOW
	if round then
		-- A flattened dome of snow over the top half (a sphere mesh, so it can be flatter than a
		-- ball part).
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = c
		c.Size = Vector3.new(s.X * 0.86, s.Y * 0.42, s.Z * 0.86)
		c.CFrame = p.CFrame * CFrame.new(0, s.Y * 0.3, 0)
	elseif shape == Enum.PartType.Block then
		c.Size = Vector3.new(s.X + 0.2, math.min(0.5, s.Y * 0.3), s.Z + 0.2)
		c.CFrame = p.CFrame * CFrame.new(0, s.Y / 2 + c.Size.Y / 2 - 0.05, 0)
	else
		c:Destroy()
		return nil
	end
	return c
end

-- Dresses one part for `season` (Catalog.SEASON). A snow cap, if it gets one, goes beside it.
function SeasonDress.part(p: Instance, season: string?)
	if season ~= "winter" and season ~= "fall" then
		return
	end
	if not p:IsA("BasePart") or p:GetAttribute("SeasonDressed") then
		return
	end
	local name = p.Name
	local winter = season == "winter"
	if CROWN[name] then
		if winter then
			p.Color = CROWN_SNOW
			p.Material = Enum.Material.Snow
		else
			p.Color = Color3.fromHex(FALL_LEAVES[1 + math.floor(hash(p.CFrame.Position) * #FALL_LEAVES)])
		end
	elseif EVERGREEN[name] then
		if winter then
			p.Color = wintry(p.Color)
			local c = cap(p)
			if c then
				c.Parent = p.Parent
			end
		elseif TURNS[name] and hash(p.CFrame.Position) < 0.5 then
			p.Color = Color3.fromHex(FALL_BUSH[1 + math.floor(hash(p.CFrame.Position * 1.7) * #FALL_BUSH)])
		end
	elseif WEED[name] then
		p.Color = if winter then STRAW else OLIVE
	elseif FLOWER[name] then
		if winter then
			p.Transparency = 1
		end
	elseif BED[name] then
		if winter and (p.Material == Enum.Material.Grass or p.Material == Enum.Material.LeafyGrass) then
			p.Color = BED_SNOW
			p.Material = Enum.Material.Snow
		end
	else
		return
	end
	p:SetAttribute("SeasonDressed", true)
end

-- Dresses everything under `root` for `season`.
function SeasonDress.apply(root: Instance, season: string?)
	if season ~= "winter" and season ~= "fall" then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "SnowCap" then
			SeasonDress.part(d, season)
		end
	end
end

return SeasonDress
