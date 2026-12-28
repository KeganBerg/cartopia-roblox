--!strict
-- The game's own detailed trees for anything that plants trees on this screen (the roadside
-- verges, the farms' yards, hedgerows, copses and knolls): the towns' pine (pine@1: layered boughs
-- round a real trunk) and oak (tree@1), with this season's look from the web game (Catalog
-- SEASON_HIDE drops the leaves in winter, leaving bare boughs; "season:<model>:<season>" adds the
-- snow lying on the pine's tiers and along the oak's branches). They used to be a ball on a stick or
-- a stack of flat discs, which read as placeholders next to the towns' and countryside's trees.
--
-- In winter an oak is one of the bare trees modelled for it (shared/Nature.tree: limbs splitting
-- down to twigs, snow along their tops), three of them told apart by their size; the web's own was a
-- trunk with a few stumps. Far off, and on phones, it's the same tree without its twigs.
--
-- Each tree is a handful of MeshParts sharing a few meshes (Roblox draws copies of one mesh
-- cheaply), and a far-off copy can be "lite": only its biggest pieces.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local Nature = require(Shared:WaitForChild("Nature")) :: any
local PineTiers = require(Shared:WaitForChild("PineTiers")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local TownTrees = {}

export type Kind = "pine" | "oak"

TownTrees.MODEL = { pine = "pine@1", oak = "tree@1" } :: { [string]: string }
-- How tall each stands at scale 1 (pine@1's tip, tree@1's crown top), in studs, for sizing a tree
-- to a height.
TownTrees.HEIGHT = { pine = 17.5, oak = 17.6 } :: { [string]: number }
-- How far its boughs reach round its trunk at scale 1 (shared/RoadClear's SPREAD for both).
TownTrees.REACH = 6.6
-- Its trunk at scale 1, for the invisible post that stops cars and players: diameter, height.
local TRUNK = { pine = { 2, 6 }, oak = { 2.2, 8 } }
-- Pieces a lite (far-off) tree keeps: its biggest by volume.
local LITE = 3

-- Whether an oak is bare this season, and those trees' meshes are here.
local function bare(kind: string, season: string?): boolean
	return kind == "oak" and (season or Catalog.SEASON) == "winter" and Builder.has(Nature.tree(1))
end
local function bareReady(): boolean
	if not bare("oak") then
		return true
	end
	for salt = 1, 12 do
		if not Builder.complete(Nature.tree(salt)) or not Builder.complete(Nature.tree(salt, true)) then
			return false
		end
	end
	return true
end

-- Whether both trees' meshes are here (until then build returns nil).
function TownTrees.ready(): boolean
	return Builder.complete("pine@1") and Builder.complete("tree@1") and bareReady()
end

-- This season's look: the parts the season leaves out are dropped, its extras (snow) added.
local function seasoned(m: Model, name: string, override: string?)
	local season = override or Catalog.SEASON
	if not season then
		return
	end
	for _, d in m:GetDescendants() do
		local hide = d:GetAttribute("Hide")
		if typeof(hide) == "string" and string.find(hide, season, 1, true) then
			d:Destroy()
		end
	end
	local extra = Builder.build(`season:{name}:{season}`)
	if extra then
		for _, d in extra:GetChildren() do
			d.Parent = m
		end
		extra:Destroy()
	end
end

export type Options = {
	-- Only its biggest pieces (seen from far off).
	lite: boolean?,
	-- With lite, on for every pine unless false: a pine that still reads as a whole tree. Its three
	-- biggest pieces are the bottom boughs and all of its snow, so in daylight its top was white on
	-- white snow and only a low green skirt showed. This keeps just enough tiers for green all the way
	-- up, and its trunk if it's to stand close by (shared/PineTiers).
	tiers: boolean?,
	trunk: boolean?, -- (a solid one, stood beside, keeps its trunk anyway)
	-- An invisible post round its trunk that stops cars and players.
	solid: boolean?,
	shadow: boolean?,
	-- A season of its own instead of this one (Snowcrest Peaks' pines are snowy all year).
	season: string?,
}

-- A tree of this kind, scale times the towns' size, its foot (the middle of its trunk on the
-- ground) at the model's pivot; nil while its meshes are still on their way. Not parented.
function TownTrees.build(kind: Kind, scale: number, options: Options?): Model?
	local o: Options = options or {}
	local name = TownTrees.MODEL[kind]
	local wild = bare(kind, o.season)
	if wild then
		name = Nature.tree(math.floor(scale * 9973), o.lite or Detail.low())
	end
	if not name or not Builder.complete(name) then
		return nil
	end
	local m: Model? = Builder.build(name)
	if not m then
		return nil
	end
	local tree = m :: Model
	if Builder.boxed(tree) then
		tree:Destroy()
		return nil
	end
	if not wild then
		seasoned(tree, name, o.season)
	end
	local foot = tree:GetPivot()
	local parts: { BasePart } = {}
	for _, d in tree:GetDescendants() do
		if d:IsA("BasePart") then
			-- The web tree's flat ground disc (a white snow circle in winter) lies flat at its foot:
			-- on a slope it stood out over the ground on one side and sank on the other.
			if d:IsA("Part") and d.Shape == Enum.PartType.Cylinder and d.Size.X < 0.3 and math.abs(foot:PointToObjectSpace(d.CFrame.Position).Y) < 1 then
				d:Destroy()
				continue
			end
			table.insert(parts, d)
		end
	end
	if o.lite and kind == "pine" and o.tiers ~= false then
		local list = {}
		for i, p in parts do
			local at = foot:PointToObjectSpace(p.Position)
			list[i] = { y = at.Y, h = p.Size.Y, w = math.max(p.Size.X, p.Size.Z), snow = math.min(p.Color.R, p.Color.G, p.Color.B) > 0.8 }
		end
		-- (Phones go over to simple pines from 160 studs, near enough to see that one has no trunk.)
		local keep = PineTiers.keep(list, o.trunk or o.solid or Detail.low())
		for i, p in parts do
			if not keep[i] then
				p:Destroy()
			end
		end
	elseif o.lite and #parts > LITE then
		table.sort(parts, function(a, b)
			return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z
		end)
		for i = LITE + 1, #parts do
			parts[i]:Destroy()
		end
	end
	for _, d in tree:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = o.shadow == true
		end
	end
	if math.abs(scale - 1) > 1e-3 then
		tree:ScaleTo(tree:GetScale() * scale)
	end
	if o.solid then
		local t = TRUNK[kind]
		local post = Instance.new("Part")
		post.Name = "TrunkPost"
		post.Shape = Enum.PartType.Cylinder
		post.Size = Vector3.new(t[2] * scale, t[1] * scale, t[1] * scale)
		post.CFrame = tree:GetPivot() * CFrame.new(0, t[2] * scale / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		post.Transparency = 1
		post.Anchored = true
		post.CanCollide = true
		post.CanTouch = false
		post.CanQuery = false
		post.CastShadow = false
		post.Parent = tree
	end
	return tree
end

return TownTrees
