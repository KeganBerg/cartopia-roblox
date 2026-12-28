--!strict
-- The Side Quests' people (shared/SideQuests.LOOKS, placed by shared/QuestProps): a townsperson
-- (client/TownLife's figure, so they match everyone else in the game) dressed for who they are
-- (a sun hat, a flat cap, a beret, a top hat, an apron, a mayor's sash, a courier's bag, glasses, a
-- beard) with the thing they're known by in their hands (a milk pail, a pie, a straw hat, a parcel,
-- a pitchfork, a camera, a clipboard). They breathe, turn their head to you when you're close and
-- wave when they've something for you.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TownLife = require(script.Parent.TownLife) :: any
local PeopleMotion = require(script.Parent.PeopleMotion) :: any
local FishModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FishModels")) :: any

local QuestFolk = {}

local K = TownLife._K :: number -- studs per figure unit
local LEG = TownLife.LEG :: number
local SIT_HIP = TownLife.SIT_HIP :: number
local HIPS, TORSO, HEAD, ARM_L, ARM_R = 1, 2, 3, 8, 9
local HALF_PI = math.pi / 2
local UP = CFrame.Angles(0, 0, HALF_PI) -- a cylinder standing up

export type Folk = {
	model: Model,
	fig: any,
	base: CFrame,
	extras: { { part: BasePart, bone: number, off: CFrame } },
	held: { { part: BasePart, off: CFrame } }, -- in the hands' frame (upright, facing as they do)
	hold: string?,
	head: BasePart, -- an invisible part at the head, for signs and the Talk prompt
	look: any,
	seed: number,
}

local function part(parent: Instance, size: Vector3, colour: string, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.Color = Color3.fromHex(colour)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function egg(parent: Instance, size: Vector3, colour: string, material: Enum.Material?): Part
	local p = part(parent, size, colour, nil, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

-- A wooden tray with three mugs of cocoa, a marshmallow in each: size, colour, place (in the
-- hands' frame), shape, material.
local function trayParts(): { any }
	local out: { any } = { { Vector3.new(2.5, 0.12, 1.3), "#8a5a36", CFrame.new(0, 0.05, 0.35), nil, Enum.Material.Wood } }
	for _, s in { -1, 1 } do
		table.insert(out, { Vector3.new(2.5, 0.2, 0.1), "#6b4428", CFrame.new(0, 0.14, 0.35 + s * 0.65), nil, Enum.Material.Wood })
		table.insert(out, { Vector3.new(0.1, 0.2, 1.3), "#6b4428", CFrame.new(s * 1.25, 0.14, 0.35), nil, Enum.Material.Wood })
	end
	for i, c in { "#c8322b", "#fdf3e0", "#2f6b3a" } do
		local x = (i - 2) * 0.78
		table.insert(out, { Vector3.new(0.6, 0.54, 0.54), c, CFrame.new(x, 0.41, 0.35) * UP, Enum.PartType.Cylinder })
		table.insert(out, { Vector3.new(0.05, 0.46, 0.46), "#5a3320", CFrame.new(x, 0.7, 0.35) * UP, Enum.PartType.Cylinder })
		table.insert(out, { Vector3.new(0.16, 0.1, 0.16), "#ffffff", CFrame.new(x + 0.06, 0.74, 0.38) * CFrame.Angles(0, 0.5, 0) })
		table.insert(out, { Vector3.new(0.12, 0.34, 0.1), c, CFrame.new(x, 0.41, 0.68) })
	end
	return out
end

-- The same tray in a player's hands (client/SnowQuests): its parts welded to the first (the
-- model's PrimaryPart), and where each mug's steam rises from in that part's space. The frame's +z
-- is away from them, so it's turned round to a character's (who face -z).
function QuestFolk.tray(): (Model, { Vector3 })
	local m = Instance.new("Model")
	m.Name = "CocoaTray"
	local base: Part? = nil
	for _, t in trayParts() do
		local p = part(m, t[1], t[2], t[4], t[5])
		p.Name = "Tray"
		p.Anchored = false
		p.Massless = true
		local b = base
		if b then
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = b, p
			w.C0 = CFrame.new(0, -0.05, -0.35) * t[3]
			w.Parent = p
		else
			base = p
			m.PrimaryPart = p
		end
	end
	return m, { Vector3.new(-0.78, 0.75, 0), Vector3.new(0, 0.75, 0), Vector3.new(0.78, 0.75, 0) }
end

-- What they hold, in studs, in a frame at their hands (upright, facing the way they face). One
-- hand: the right's; two hands: between them.
local function holdThing(f: Folk, what: string)
	local m = f.model
	local list = f.held
	local function add(p: BasePart, off: CFrame)
		p.Name = "Held"
		table.insert(list, { part = p, off = off })
	end
	if what == "pail" then
		-- A milk pail hanging from the hand by its handle.
		add(part(m, Vector3.new(1.1, 1.3, 1.3), "#cfd8dc", Enum.PartType.Cylinder, Enum.Material.Metal), CFrame.new(0, -0.95, 0) * UP)
		add(part(m, Vector3.new(0.1, 1.36, 1.36), "#78909c", Enum.PartType.Cylinder, Enum.Material.Metal), CFrame.new(0, -0.42, 0) * UP)
		add(part(m, Vector3.new(0.05, 1.18, 1.18), "#fafafa", Enum.PartType.Cylinder, Enum.Material.SmoothPlastic), CFrame.new(0, -0.47, 0) * UP)
		add(part(m, Vector3.new(1.3, 0.08, 0.08), "#455a64", nil, Enum.Material.Metal), CFrame.new(0, 0.05, 0))
	elseif what == "pie" then
		add(part(m, Vector3.new(0.26, 1.9, 1.9), "#e8e2d6", Enum.PartType.Cylinder), CFrame.new(0, 0.05, 0.25) * UP)
		add(part(m, Vector3.new(0.3, 1.7, 1.7), "#d39a4a", Enum.PartType.Cylinder), CFrame.new(0, 0.28, 0.25) * UP)
		for k = -1, 1 do
			add(part(m, Vector3.new(0.18, 0.08, 1.4), "#e7b765"), CFrame.new(k * 0.42, 0.46, 0.25))
			add(part(m, Vector3.new(1.4, 0.08, 0.18), "#e7b765"), CFrame.new(0, 0.47, 0.25 + k * 0.42))
		end
		add(part(m, Vector3.new(2.3, 0.06, 2.3), "#c62828", nil, Enum.Material.Fabric), CFrame.new(0, -0.12, 0.25))
	elseif what == "parcel" then
		add(part(m, Vector3.new(1.9, 1.3, 1.5), "#c49a6c", nil, Enum.Material.Cardboard), CFrame.new(0, 0.35, 0.3))
		add(part(m, Vector3.new(1.94, 0.05, 0.42), "#d9c7a0"), CFrame.new(0, 1.01, 0.3))
		add(part(m, Vector3.new(0.6, 0.04, 0.45), "#fafafa"), CFrame.new(0.45, 1.03, 0.1))
	elseif what == "hat" then
		-- A scarecrow's straw hat held out in both hands, crown up, tipped toward you.
		local at = CFrame.new(0, 0.1, 0.35) * CFrame.Angles(0.25, 0, 0)
		add(part(m, Vector3.new(0.16, 2.9, 2.9), "#d9b45f", Enum.PartType.Cylinder, Enum.Material.Fabric), at * UP)
		add(part(m, Vector3.new(0.9, 1.5, 1.5), "#d9b45f", Enum.PartType.Cylinder, Enum.Material.Fabric), at * CFrame.new(0, 0.5, 0) * UP)
		add(part(m, Vector3.new(0.28, 1.56, 1.56), "#b23a2e", Enum.PartType.Cylinder, Enum.Material.Fabric), at * CFrame.new(0, 0.22, 0) * UP)
		add(part(m, Vector3.new(0.08, 1.36, 1.36), "#b8913d", Enum.PartType.Cylinder, Enum.Material.Fabric), at * CFrame.new(0, 0.97, 0) * UP)
	elseif what == "pitchfork" then
		add(part(m, Vector3.new(0.18, 6.4, 0.18), "#8d6b44", nil, Enum.Material.Wood), CFrame.new(0, 1.0, 0.1))
		add(part(m, Vector3.new(1.1, 0.14, 0.14), "#78909c", nil, Enum.Material.Metal), CFrame.new(0, 4.2, 0.1))
		for k = -1, 1 do
			add(part(m, Vector3.new(0.09, 1.3, 0.09), "#90a4ae", nil, Enum.Material.Metal), CFrame.new(k * 0.48, 4.85, 0.1))
		end
	elseif what == "rod" then
		-- A fishing rod (shared/FishModels, the Starter Rod) held at its grip, leaning out ahead.
		local rodModel = FishModels.rod("starter", CFrame.new(), m)
		local lean = CFrame.new(0, 0, 0.1) * CFrame.Angles(math.rad(24), 0, math.rad(-10)) * CFrame.new(0, 0.1, 0)
		for _, d in rodModel:GetDescendants() do
			if d:IsA("BasePart") then
				d.Parent = m
				add(d, lean * d.CFrame)
			end
		end
		rodModel:Destroy()
	elseif what == "camera" then
		-- A camera held up in both hands, lens toward you.
		add(part(m, Vector3.new(1.3, 0.85, 0.6), "#1d1d1f"), CFrame.new(0, 0.3, 0.35))
		add(part(m, Vector3.new(0.6, 0.55, 0.55), "#121212", Enum.PartType.Cylinder), CFrame.new(0, 0.28, 0.8) * CFrame.Angles(0, HALF_PI, 0))
		add(part(m, Vector3.new(0.05, 0.4, 0.4), "#3a6a8a", Enum.PartType.Cylinder, Enum.Material.Glass), CFrame.new(0, 0.28, 1.11) * CFrame.Angles(0, HALF_PI, 0))
		add(part(m, Vector3.new(0.4, 0.25, 0.35), "#2b2b2b"), CFrame.new(-0.3, 0.84, 0.35))
	elseif what == "steamer" then
		-- A stack of bamboo steamers held out in both hands, steam curling off the lid.
		for k = 0, 2 do
			add(part(m, Vector3.new(0.42, 1.3, 1.3), "#d9b77a", Enum.PartType.Cylinder, Enum.Material.WoodPlanks), CFrame.new(0, 0.2 + k * 0.44, 0.35) * UP)
			add(part(m, Vector3.new(0.1, 1.34, 1.34), "#a8844a", Enum.PartType.Cylinder, Enum.Material.Wood), CFrame.new(0, 0.2 + k * 0.44, 0.35) * UP)
		end
		add(part(m, Vector3.new(0.14, 1.1, 1.1), "#c9a46a", Enum.PartType.Cylinder, Enum.Material.WoodPlanks), CFrame.new(0, 1.3, 0.35) * UP)
		local steam = egg(m, Vector3.new(0.8, 1, 0.8), "#ffffff")
		steam.Transparency = 0.55
		add(steam, CFrame.new(0, 1.95, 0.35))
	elseif what == "takeaway" then
		-- A white takeaway box with a red stamp, wire handle up.
		add(part(m, Vector3.new(1.2, 1.1, 1.1), "#fafafa", nil, Enum.Material.Cardboard), CFrame.new(0, 0.3, 0.3))
		add(part(m, Vector3.new(1.0, 0.08, 0.9), "#eeeeee", nil, Enum.Material.Cardboard), CFrame.new(0, 0.9, 0.3))
		add(part(m, Vector3.new(0.05, 0.45, 0.45), "#c62828", Enum.PartType.Cylinder), CFrame.new(0, 0.35, 0.86) * CFrame.Angles(0, HALF_PI, 0))
		add(part(m, Vector3.new(0.9, 0.06, 0.06), "#9e9e9e", nil, Enum.Material.Metal), CFrame.new(0, 1.2, 0.3))
	elseif what == "shopping" then
		-- A paper shopping bag hanging from the hand, flowers poking out.
		add(part(m, Vector3.new(1.3, 1.5, 0.7), "#c8a97e", nil, Enum.Material.Cardboard), CFrame.new(0, -0.95, 0))
		add(part(m, Vector3.new(0.08, 0.5, 0.08), "#8d6b44"), CFrame.new(-0.3, -0.05, 0))
		add(part(m, Vector3.new(0.08, 0.5, 0.08), "#8d6b44"), CFrame.new(0.3, -0.05, 0))
		add(egg(m, Vector3.new(0.5, 0.5, 0.5), "#e91e63"), CFrame.new(0.25, -0.05, 0))
		add(egg(m, Vector3.new(0.45, 0.45, 0.45), "#ffd23f"), CFrame.new(-0.2, -0.1, 0.1))
	elseif what == "canvas" then
		-- A framed painting under the arm.
		add(part(m, Vector3.new(0.12, 1.9, 2.4), "#6d4c33", nil, Enum.Material.Wood), CFrame.new(0.35, -0.2, 0))
		add(part(m, Vector3.new(0.13, 1.6, 2.1), "#4fc3f7"), CFrame.new(0.36, -0.2, 0))
		add(part(m, Vector3.new(0.14, 0.7, 2.1), "#66bb6a"), CFrame.new(0.37, -0.65, 0))
		add(egg(m, Vector3.new(0.14, 0.45, 0.45), "#ffd23f"), CFrame.new(0.38, 0.25, 0.5))
	elseif what == "duffel" then
		-- A sports bag hanging from the hand.
		add(part(m, Vector3.new(0.9, 0.9, 1.9), "#c62828", Enum.PartType.Cylinder, Enum.Material.Fabric), CFrame.new(0, -0.85, 0) * CFrame.Angles(0, HALF_PI, 0))
		add(part(m, Vector3.new(0.92, 0.2, 0.2), "#fafafa", nil, Enum.Material.Fabric), CFrame.new(0, -0.85, 0.6))
		add(part(m, Vector3.new(0.1, 0.5, 0.1), "#212121", nil, Enum.Material.Fabric), CFrame.new(0, -0.2, 0))
	elseif what == "briefcase" then
		add(part(m, Vector3.new(0.5, 1.2, 1.6), "#4e342e", nil, Enum.Material.Leather), CFrame.new(0, -0.75, 0))
		add(part(m, Vector3.new(0.52, 0.08, 1.62), "#3e2723", nil, Enum.Material.Leather), CFrame.new(0, -0.3, 0))
		add(part(m, Vector3.new(0.1, 0.25, 0.6), "#d4a72c", nil, Enum.Material.Metal), CFrame.new(0, -0.05, 0))
	elseif what == "records" then
		-- A crate of records in both hands, sleeves showing.
		add(part(m, Vector3.new(1.6, 1.1, 1.3), "#8d6b44", nil, Enum.Material.WoodPlanks), CFrame.new(0, 0.3, 0.35))
		for k, c in { "#e53935", "#1e88e5", "#fdd835", "#8e24aa" } do
			add(part(m, Vector3.new(1.3, 1.25, 0.06), c), CFrame.new(0, 0.6, 0.0 + k * 0.2))
		end
	elseif what == "lead" then
		-- A dog's lead with no dog on it, hanging from the hand.
		add(part(m, Vector3.new(0.12, 1.6, 0.12), "#c62828", nil, Enum.Material.Fabric), CFrame.new(0, -0.8, 0.1))
		add(part(m, Vector3.new(0.3, 0.3, 0.12), "#9e9e9e", nil, Enum.Material.Metal), CFrame.new(0, -1.65, 0.1))
	elseif what == "brush" then
		-- A paintbrush, its tip wet with colour.
		add(part(m, Vector3.new(0.14, 1.2, 0.14), "#8d6b44", nil, Enum.Material.Wood), CFrame.new(0, 0.3, 0.2))
		add(part(m, Vector3.new(0.3, 0.3, 0.18), "#9e9e9e", nil, Enum.Material.Metal), CFrame.new(0, 1.0, 0.2))
		add(part(m, Vector3.new(0.3, 0.45, 0.16), "#e53935"), CFrame.new(0, 1.35, 0.2))
	elseif what == "guitar" then
		-- His guitar across his front, neck up to the left.
		local at = CFrame.new(0.6, 0, 0.5) * CFrame.Angles(0, 0, 1.2) * CFrame.new(0, -0.2, 0)
		add(egg(m, Vector3.new(1.5, 1.8, 0.42), "#a85a24", Enum.Material.Wood), at)
		add(egg(m, Vector3.new(1.15, 1.2, 0.4), "#a85a24", Enum.Material.Wood), at * CFrame.new(0, 1.0, 0))
		add(part(m, Vector3.new(0.05, 0.45, 0.45), "#3e2723", Enum.PartType.Cylinder), at * CFrame.new(0, 0.55, 0.22) * CFrame.Angles(0, HALF_PI, 0))
		add(part(m, Vector3.new(0.28, 2, 0.16), "#5d4037", nil, Enum.Material.Wood), at * CFrame.new(0, 2.4, 0))
		add(part(m, Vector3.new(0.42, 0.55, 0.15), "#3e2723", nil, Enum.Material.Wood), at * CFrame.new(0, 3.6, 0))
	elseif what == "map" then
		-- A trail map held open in both hands, folds and a red route on it.
		add(part(m, Vector3.new(1.9, 1.3, 0.05), "#f3e5c0", nil, Enum.Material.Fabric), CFrame.new(0, 0.25, 0.55) * CFrame.Angles(-0.7, 0, 0))
		add(part(m, Vector3.new(0.06, 1.3, 0.06), "#cdbb8e"), CFrame.new(-0.32, 0.25, 0.56) * CFrame.Angles(-0.7, 0, 0))
		add(part(m, Vector3.new(0.06, 1.3, 0.06), "#cdbb8e"), CFrame.new(0.32, 0.25, 0.56) * CFrame.Angles(-0.7, 0, 0))
		add(part(m, Vector3.new(0.9, 0.08, 0.06), "#66bb6a"), CFrame.new(-0.3, 0.3, 0.57) * CFrame.Angles(-0.7, 0, 0.3))
		add(part(m, Vector3.new(0.8, 0.07, 0.06), "#e53935"), CFrame.new(0.25, 0.15, 0.58) * CFrame.Angles(-0.7, 0, -0.5))
	elseif what == "binoculars" then
		-- Binoculars up at the eyes.
		for _, e in { -0.2, 0.2 } do
			add(part(m, Vector3.new(0.75, 0.3, 0.3), "#263238", Enum.PartType.Cylinder), CFrame.new(e, 0.85, 0.55) * CFrame.Angles(0, HALF_PI, 0))
			add(part(m, Vector3.new(0.05, 0.26, 0.26), "#4f83a8", Enum.PartType.Cylinder, Enum.Material.Glass), CFrame.new(e, 0.85, 0.94) * CFrame.Angles(0, HALF_PI, 0))
		end
		add(part(m, Vector3.new(0.2, 0.12, 0.3), "#37474f"), CFrame.new(0, 0.85, 0.5))
	elseif what == "surfboard" then
		-- A surfboard under the arm, stood on its tail beside them, nose up (Kai's: yellow, a red stripe).
		local at = CFrame.new(0.55, 1.1, 0) * CFrame.Angles(0, 0, -0.08)
		add(egg(m, Vector3.new(0.24, 5.6, 1.7), "#ffd54f"), at)
		add(egg(m, Vector3.new(0.26, 4.6, 0.45), "#e53935"), at * CFrame.new(0, 0.3, 0))
		add(part(m, Vector3.new(0.6, 0.55, 0.08), "#263238"), at * CFrame.new(-0.2, -2.3, 0) * CFrame.Angles(0, HALF_PI, 0))
	elseif what == "smoothie" then
		-- A tall mango smoothie with a straw and a slice of lime.
		add(part(m, Vector3.new(0.95, 0.55, 0.55), "#ffe0b2", Enum.PartType.Cylinder, Enum.Material.Glass), CFrame.new(0, 0.3, 0.25) * UP)
		add(part(m, Vector3.new(0.7, 0.48, 0.48), "#ff9800", Enum.PartType.Cylinder), CFrame.new(0, 0.25, 0.25) * UP)
		add(part(m, Vector3.new(0.08, 0.7, 0.08), "#e91e63"), CFrame.new(0.1, 0.95, 0.25) * CFrame.Angles(0, 0, -0.25))
		add(part(m, Vector3.new(0.05, 0.36, 0.36), "#7cb342", Enum.PartType.Cylinder), CFrame.new(-0.28, 0.75, 0.25) * CFrame.Angles(0, HALF_PI, 0))
	elseif what == "lantern" then
		-- An old storm lantern hanging from the hand by its bail: iron cap and base, a warm flame
		-- behind smoked glass, guard wires (Mortimer's, at Grimsworth Manor's gates).
		add(part(m, Vector3.new(0.08, 0.7, 0.08), "#2b2b2e", nil, Enum.Material.Metal), CFrame.new(0, -0.3, 0))
		add(part(m, Vector3.new(0.3, 0.7, 0.7), "#2b2b2e", Enum.PartType.Cylinder, Enum.Material.Metal), CFrame.new(0, -0.75, 0) * UP)
		local glass = egg(m, Vector3.new(0.75, 0.95, 0.75), "#f3d9a0", Enum.Material.Glass)
		glass.Transparency = 0.45
		add(glass, CFrame.new(0, -1.35, 0))
		local flame = egg(m, Vector3.new(0.22, 0.42, 0.22), "#ffb35c", Enum.Material.Neon)
		add(flame, CFrame.new(0, -1.38, 0))
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromHex("#ffb35c")
		glow.Range = 14
		glow.Brightness = 0.9
		glow.Shadows = false
		glow.Parent = flame
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + 0.4
			add(part(m, Vector3.new(0.05, 0.9, 0.05), "#2b2b2e", nil, Enum.Material.Metal), CFrame.new(math.cos(a) * 0.42, -1.35, math.sin(a) * 0.42))
		end
		add(part(m, Vector3.new(0.3, 0.8, 0.8), "#2b2b2e", Enum.PartType.Cylinder, Enum.Material.Metal), CFrame.new(0, -1.9, 0) * UP)
	elseif what == "flashlight" then
		-- A chunky flashlight held up, its lens glowing (its beam: client/DesertQuests).
		add(part(m, Vector3.new(1.3, 0.36, 0.36), "#2b2f33", Enum.PartType.Cylinder, Enum.Material.Metal), CFrame.new(0, 0.35, 0.1) * UP)
		add(part(m, Vector3.new(0.4, 0.62, 0.62), "#f5b82e", Enum.PartType.Cylinder), CFrame.new(0, 1.05, 0.1) * UP)
		add(part(m, Vector3.new(0.06, 0.5, 0.5), "#fff6d0", Enum.PartType.Cylinder, Enum.Material.Neon), CFrame.new(0, 1.27, 0.1) * UP)
		add(part(m, Vector3.new(0.12, 0.2, 0.1), "#d8382e"), CFrame.new(0, 0.5, 0.29))
	elseif what == "flare" then
		-- A rescue flare held up, its tip burning red (its glow and smoke: client/SnowQuests).
		add(part(m, Vector3.new(1.5, 0.24, 0.24), "#d8382e", Enum.PartType.Cylinder), CFrame.new(0, 0.55, 0.1) * UP)
		add(part(m, Vector3.new(0.3, 0.27, 0.27), "#fff3d6", Enum.PartType.Cylinder), CFrame.new(0, 0.15, 0.1) * UP)
		add(part(m, Vector3.new(0.22, 0.3, 0.3), "#ff8a70", Enum.PartType.Cylinder, Enum.Material.Neon), CFrame.new(0, 1.38, 0.1) * UP)
	elseif what == "cocoa" then
		for _, t in trayParts() do
			add(part(m, t[1], t[2], t[4], t[5]), t[3])
		end
	elseif what == "lens" then
		-- A big brass magnifying glass held up beside them.
		add(part(m, Vector3.new(0.84, 0.2, 0.2), "#5b3b22", Enum.PartType.Cylinder, Enum.Material.Wood), CFrame.new(0, 0.57, 0.1) * UP)
		add(part(m, Vector3.new(0.18, 0.3, 0.3), "#c9a227", Enum.PartType.Cylinder, Enum.Material.Metal), CFrame.new(0, 0.98, 0.1) * UP)
		add(part(m, Vector3.new(0.16, 1.25, 1.25), "#c9a227", Enum.PartType.Cylinder, Enum.Material.Metal), CFrame.new(0, 1.64, 0.1) * CFrame.Angles(0, HALF_PI, 0))
		add(part(m, Vector3.new(0.2, 1, 1), "#d8f1f7", Enum.PartType.Cylinder, Enum.Material.Glass), CFrame.new(0, 1.64, 0.1) * CFrame.Angles(0, HALF_PI, 0))
	elseif what == "clipboard" then
		add(part(m, Vector3.new(1.2, 1.6, 0.08), "#8d6b44", nil, Enum.Material.Wood), CFrame.new(0, 0.5, 0.15) * CFrame.Angles(-0.6, 0, 0))
		add(part(m, Vector3.new(1.0, 1.3, 0.04), "#fafafa"), CFrame.new(0, 0.48, 0.2) * CFrame.Angles(-0.6, 0, 0))
		add(part(m, Vector3.new(0.5, 0.15, 0.12), "#9e9e9e", nil, Enum.Material.Metal), CFrame.new(0, 1.14, -0.15) * CFrame.Angles(-0.6, 0, 0))
	end
end

-- What they wear over the townsperson's clothes, fixed to a bone (figure units, as TownLife's).
local function dress(f: Folk, look: any)
	local m = f.model
	local function on(p: BasePart, bone: number, x: number, y: number, z: number, turn: CFrame?)
		p.Name = "Wear"
		table.insert(f.extras, { part = p, bone = bone, off = CFrame.new(x * K, y * K, z * K) * (turn or CFrame.identity) })
	end
	local hat, hc = look.hat, look.hatColour or "#5d4a3a"
	if hat == "sun" or hat == "straw" then
		on(part(m, Vector3.new(0.012, 0.34, 0.34) * K, hc, Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.068, -0.01, UP)
		on(part(m, Vector3.new(0.085, 0.17, 0.17) * K, hc, Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.11, -0.015, UP)
		on(part(m, Vector3.new(0.022, 0.176, 0.176) * K, "#c0392b", Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.085, -0.015, UP)
	elseif hat == "flat" then
		on(egg(m, Vector3.new(0.185, 0.07, 0.19) * K, hc, Enum.Material.Fabric), HEAD, 0, 0.06, -0.005)
		on(part(m, Vector3.new(0.13, 0.012, 0.06) * K, hc, nil, Enum.Material.Fabric), HEAD, 0, 0.052, 0.088, CFrame.Angles(0.15, 0, 0))
	elseif hat == "beret" then
		on(egg(m, Vector3.new(0.21, 0.055, 0.2) * K, hc, Enum.Material.Fabric), HEAD, 0.015, 0.075, -0.01, CFrame.Angles(0, 0, -0.18))
		on(part(m, Vector3.new(0.01, 0.02, 0.01) * K, hc), HEAD, 0.02, 0.105, -0.01)
	elseif hat == "hard" then
		-- A builder's hard hat: its dome, a ridge over it and a short brim all round.
		on(egg(m, Vector3.new(0.2, 0.12, 0.22) * K, hc, Enum.Material.SmoothPlastic), HEAD, 0, 0.075, -0.005)
		on(part(m, Vector3.new(0.012, 0.24, 0.25) * K, hc, Enum.PartType.Cylinder), HEAD, 0, 0.055, 0.0, UP)
		on(part(m, Vector3.new(0.03, 0.04, 0.2) * K, hc), HEAD, 0, 0.13, -0.005)
	elseif hat == "bucket" then
		-- An angler's bucket hat: a soft crown, a band, a brim turned down all round, a fly
		-- hooked in the band.
		on(part(m, Vector3.new(0.09, 0.2, 0.2) * K, hc, Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.1, -0.008, UP)
		on(egg(m, Vector3.new(0.2, 0.05, 0.2) * K, hc, Enum.Material.Fabric), HEAD, 0, 0.145, -0.008)
		on(part(m, Vector3.new(0.022, 0.206, 0.206) * K, "#5a4a32", Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.07, -0.008, UP)
		on(part(m, Vector3.new(0.03, 0.29, 0.29) * K, hc, Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.05, -0.008, UP)
		on(egg(m, Vector3.new(0.018, 0.03, 0.018) * K, "#ff7a1a"), HEAD, 0.07, 0.075, 0.07)
		on(part(m, Vector3.new(0.006, 0.03, 0.03) * K, "#2f8bff"), HEAD, 0.075, 0.085, 0.07, CFrame.Angles(0, 0, 0.5))
	elseif hat == "cowboy" then
		-- A cowboy hat: a wide brim rolled up at the sides, a pinched crown, a leather band.
		on(egg(m, Vector3.new(0.3, 0.03, 0.36) * K, hc, Enum.Material.Fabric), HEAD, 0, 0.068, -0.005)
		for _, s in { -1, 1 } do
			on(egg(m, Vector3.new(0.08, 0.026, 0.33) * K, hc, Enum.Material.Fabric), HEAD, s * 0.128, 0.08, -0.005, CFrame.Angles(0, 0, s * 0.42))
			on(egg(m, Vector3.new(0.1, 0.07, 0.17) * K, hc, Enum.Material.Fabric), HEAD, s * 0.026, 0.155, -0.012, CFrame.Angles(0.1, 0, s * 0.25))
		end
		on(part(m, Vector3.new(0.1, 0.165, 0.185) * K, hc, Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.108, -0.01, UP)
		on(part(m, Vector3.new(0.022, 0.174, 0.192) * K, "#3b2416", Enum.PartType.Cylinder, Enum.Material.Leather), HEAD, 0, 0.082, -0.01, UP)
	elseif hat == "fedora" then
		-- A detective's fedora: a brim dipped at the front, a pinched crown, a dark ribbon.
		on(egg(m, Vector3.new(0.29, 0.026, 0.33) * K, hc, Enum.Material.Fabric), HEAD, 0, 0.066, 0.004, CFrame.Angles(0.1, 0, 0))
		on(part(m, Vector3.new(0.08, 0.176, 0.196) * K, hc, Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.102, -0.01, UP)
		for _, s in { -1, 1 } do
			on(egg(m, Vector3.new(0.09, 0.062, 0.186) * K, hc, Enum.Material.Fabric), HEAD, s * 0.036, 0.143, -0.012, CFrame.Angles(0.06, 0, s * 0.2))
		end
		on(part(m, Vector3.new(0.026, 0.184, 0.203) * K, "#1c1a22", Enum.PartType.Cylinder, Enum.Material.Fabric), HEAD, 0, 0.082, -0.01, UP)
	elseif hat == "top" then
		on(part(m, Vector3.new(0.012, 0.25, 0.25) * K, hc, Enum.PartType.Cylinder), HEAD, 0, 0.07, -0.01, UP)
		on(part(m, Vector3.new(0.16, 0.15, 0.15) * K, hc, Enum.PartType.Cylinder), HEAD, 0, 0.15, -0.01, UP)
		on(part(m, Vector3.new(0.03, 0.155, 0.155) * K, "#8a1c1c", Enum.PartType.Cylinder), HEAD, 0, 0.095, -0.01, UP)
	end
	if look.glasses then
		for _, s in { -1, 1 } do
			on(part(m, Vector3.new(0.006, 0.034, 0.034) * K, "#263238", Enum.PartType.Cylinder), HEAD, s * 0.03, 0.012, 0.079, CFrame.Angles(0, HALF_PI, 0))
		end
		on(part(m, Vector3.new(0.03, 0.006, 0.006) * K, "#263238"), HEAD, 0, 0.016, 0.081)
	end
	if look.beard then
		on(egg(m, Vector3.new(0.12, 0.085, 0.06) * K, look.beard, Enum.Material.Fabric), HEAD, 0, -0.045, 0.058)
		on(part(m, Vector3.new(0.06, 0.012, 0.012) * K, look.beard, nil, Enum.Material.Fabric), HEAD, 0, -0.018, 0.08)
	end
	-- (Things worn over the chest sit just off its front, F; a bag hangs clear of the arm.)
	local F = f.fig.front :: number
	local BAG = 0.215
	if look.apron then
		on(part(m, Vector3.new(0.15, 0.24, 0.012) * K, look.apron, nil, Enum.Material.Fabric), TORSO, 0, 0.1, F + 0.006)
		on(part(m, Vector3.new(0.1, 0.07, 0.012) * K, look.apron, nil, Enum.Material.Fabric), TORSO, 0, 0.25, F + 0.004)
		on(part(m, Vector3.new(0.06, 0.04, 0.008) * K, "#ffffff", nil, Enum.Material.Fabric), TORSO, 0.03, 0.08, F + 0.012)
		on(part(m, Vector3.new(0.206, 0.012, F * 2 + 0.006) * K, look.apron, nil, Enum.Material.Fabric), TORSO, 0, 0.2, 0.0, CFrame.Angles(0, 0, 0))
	end
	if look.sash then
		on(part(m, Vector3.new(0.035, 0.34, 0.012) * K, look.sash, nil, Enum.Material.Fabric), TORSO, 0, 0.17, F + 0.006, CFrame.Angles(0, 0, 0.62))
		on(part(m, Vector3.new(0.035, 0.34, 0.012) * K, look.sash, nil, Enum.Material.Fabric), TORSO, 0, 0.17, -F - 0.006, CFrame.Angles(0, 0, -0.62))
		on(part(m, Vector3.new(0.008, 0.04, 0.04) * K, "#f5d76e", Enum.PartType.Cylinder, Enum.Material.Metal), TORSO, -0.04, 0.24, F + 0.011, CFrame.Angles(0, HALF_PI, 0))
	end
	if look.bag then
		on(part(m, Vector3.new(0.022, 0.36, 0.01) * K, look.bag, nil, Enum.Material.Leather), TORSO, 0, 0.17, F + 0.006, CFrame.Angles(0, 0, -0.6))
		on(part(m, Vector3.new(0.022, 0.36, 0.01) * K, look.bag, nil, Enum.Material.Leather), TORSO, 0, 0.17, -F - 0.006, CFrame.Angles(0, 0, 0.6))
		on(part(m, Vector3.new(0.05, 0.1, 0.13) * K, look.bag, nil, Enum.Material.Leather), TORSO, -BAG, 0.06, 0)
		on(part(m, Vector3.new(0.052, 0.04, 0.132) * K, "#3e2a1f", nil, Enum.Material.Leather), TORSO, -BAG, 0.1, 0)
	end
end

-- A quest person: `look` (shared/SideQuests.LOOKS), standing at base (feet, facing its -Z...
-- TownLife's figures face +z), in parent.
function QuestFolk.build(id: string, look: any, base: CFrame, parent: Instance): Folk
	local p = TownLife.person(`quest:{id}`, "", { 0, 0 })
	p.type = "walker"
	-- (Their hats, aprons and bags are cut for the blocky body.)
	p.look.body, p.look.skirt, p.look.plain = "blocky", nil, true
	p.colors.skin = look.skin or p.colors.skin
	p.colors.shirt = look.shirt or p.colors.shirt
	p.colors.pants = look.pants or p.colors.pants
	p.colors.hair = look.hairColour or p.colors.hair
	p.look.top = look.top or "tee"
	p.look.shorts = look.shorts == true
	p.look.coat = look.coat or p.look.coat
	p.look.hair = look.hair or "short"
	if look.hat == "beanie" then
		p.look.hair = "beanie"
		p.colors.hair = look.hatColour or "#c62828"
	elseif look.hair == "cap" then
		p.look.hat = look.hatColour or p.look.hat
	end
	if look.hat == "sun" or look.hat == "straw" or look.hat == "flat" or look.hat == "beret" or look.hat == "top" or look.hat == "hard" or look.hat == "bucket" or look.hat == "cowboy" or look.hat == "fedora" then
		-- (Cropped hair under a hat, so none pokes through its crown.)
		if p.look.hair == "curly" or p.look.hair == "bun" or p.look.hair == "short" then
			p.look.hair = "buzz"
		end
	end
	local m = Instance.new("Model")
	m.Name = id
	m.Parent = parent
	local fig = TownLife.figure(p, m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	local head = part(m, Vector3.new(1, 1, 1), "#ffffff")
	head.Name = "QuestHead"
	head.Transparency = 1
	head.CFrame = base * CFrame.new(0, 5.2, 0)
	local f: Folk = { model = m, fig = fig, base = base, extras = {}, held = {}, hold = nil, head = head, look = look, seed = #id * 7 + string.byte(id, 1) }
	dress(f, look)
	return f
end

-- Puts in their hands what they hold now (nil: nothing).
function QuestFolk.setHold(f: Folk, what: string?)
	if f.hold == what then
		return
	end
	for _, h in f.held do
		h.part:Destroy()
	end
	f.held = {}
	f.hold = what
	if what then
		holdThing(f, what)
	end
end

local function arm(roll: number, pitch: number): CFrame
	return CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

-- Poses them at time t: `eye` where the player is (they look toward them within ~30 studs), wave:
-- whether they've something for the player (they wave when the player's within ~60 studs).
function QuestFolk.update(f: Folk, t: number, eye: Vector3?)
	local ph = t + f.seed
	local breathe = math.sin(ph * 1.7) * 0.004
	local look, nod = math.sin(ph * 0.35) * 0.25, 0
	local d = math.huge
	if eye then
		local rel = f.base:PointToObjectSpace(eye)
		d = Vector2.new(rel.X, rel.Z).Magnitude
		if d < 34 then
			-- (Their front is +z: TownLife's figures face it.)
			look = math.clamp(math.atan2(rel.X, rel.Z), -1, 1)
			nod = math.clamp(-math.atan2(rel.Y - 5, math.max(d, 1)) * 0.6, -0.4, 0.3)
		end
	end
	local hold = f.hold
	local two = hold == "pie" or hold == "parcel" or hold == "camera" or hold == "hat" or hold == "steamer" or hold == "cocoa" or hold == "takeaway" or hold == "records" or hold == "guitar" or hold == "map" or hold == "binoculars"
	-- The arms: holding (one hand or two), and the free one waving when you're near and they've
	-- work for you (look.pose "wave"), else hanging easy, swaying a little.
	local sway = math.sin(ph * 1.7) * 0.03
	local left, right = arm(-0.08 - sway, 0.05), arm(0.08 + sway, 0.05)
	if two then
		local c = if hold == "camera" or hold == "binoculars" then 0.42 else 0.3
		local pitch = if hold == "camera" then -1.35 elseif hold == "binoculars" then -1.55 else -1.15
		left, right = arm(c, pitch), arm(-c, pitch)
		if hold == "guitar" then
			-- (One hand out on the neck, the other over the strings.)
			left, right = arm(-0.8, -1.5), arm(-0.3, -1.05)
		end
	elseif hold == "pail" or hold == "shopping" or hold == "duffel" or hold == "briefcase" or hold == "lead" or hold == "lantern" then
		right = arm(0.22, 0.05)
	elseif hold == "canvas" then
		right = arm(0.12, -0.15)
	elseif hold == "brush" then
		right = arm(-0.2, -1.2)
	elseif hold == "flashlight" or hold == "flare" or hold == "lens" then
		right = arm(-0.05, -1.35)
	elseif hold == "clipboard" then
		right = arm(-0.15, -1.0)
	elseif hold == "pitchfork" then
		right = arm(-0.05, -0.55)
	elseif hold == "rod" then
		right = arm(-0.1, -0.75)
	end
	if f.look.pose == "wave" and (f :: any).waving and d < 60 and not two then
		local w = math.sin(ph * 6) * 0.3
		left = arm(-2.45 - w, -0.25)
	elseif f.look.pose == "wave" and (f :: any).waving and d < 60 and two then
		nod = -0.12 + math.sin(ph * 4) * 0.05
	end
	local hip, legs = LEG + breathe, { { 0, 0 }, { 0, 0 } }
	-- Walking (stride: how far through a step they are, in radians): client/MotorClosing's Marge.
	local stride = (f :: any).stride :: number?
	if stride then
		local a, b = math.sin(stride), math.sin(stride + math.pi)
		legs = { { -a * 0.5, math.max(0, math.cos(stride)) * 0.6 }, { -b * 0.5, math.max(0, -math.cos(stride)) * 0.6 } }
	end
	-- Cheering (cheer: a point they cheer at, client/CarOfTheNight's car on show): turned to it,
	-- both arms pumping overhead (a camera held up to it instead), a little bounce.
	local at = (f :: any).cheer :: Vector3?
	if at and f.look.pose ~= "sleep" then
		local rel = f.base:PointToObjectSpace(at)
		look = math.clamp(math.atan2(rel.X, rel.Z), -1, 1)
		nod = -0.12
		local pump = math.sin(ph * 7) * 0.22
		if hold == "camera" then
			left, right = arm(0.42, -1.55), arm(-0.42, -1.55)
		else
			left, right = arm(-2.55 - pump, -0.15), arm(2.55 + pump, -0.15)
		end
		hip += math.max(0, math.sin(ph * 7)) * 0.012
	end
	if f.look.pose == "sleep" then
		-- Asleep in a chair: sat (thighs forward, shins down), arms folded over his middle, chin
		-- on his chest, rising and falling slowly as he snores.
		hip = SIT_HIP + breathe * 0.5
		legs = { { -HALF_PI, HALF_PI }, { -HALF_PI, HALF_PI } }
		local snore = math.sin(ph * 1.1) * 0.03
		left, right = arm(0.62, -1.05 + snore), arm(-0.62, -1.05 + snore)
		look, nod = 0.15, 0.55 + snore
	end
	if f.look.pose == "sit" then
		-- Sat on a bench, hands in her lap (Nana June, client/OldTown).
		hip = SIT_HIP + breathe * 0.5
		legs = { { -HALF_PI, HALF_PI }, { -HALF_PI, HALF_PI } }
		if not two then
			left, right = arm(0.34, -0.72), arm(-0.34, -0.72)
		end
	end
	local pose: any = {
		hip = hip,
		lean = 0,
		twist = if f.look.pose == "sleep" or f.look.pose == "sit" then 0 else math.sin(ph * 0.5) * 0.03,
		nod = nod,
		look = look,
		legs = legs,
		arms = { left, right },
	}
	-- Hands free and nothing else to do, they move as everyone does (client/PeopleMotion), their eyes
	-- on you when you're near.
	local free = not hold and not at and f.look.pose ~= "sleep" and f.look.pose ~= "sit"
	if free then
		local waves = f.look.pose == "wave" and (f :: any).waving and d < 60
		local how = PeopleMotion.pose(f.fig, if stride then "walk" elseif waves then "wave" else "stand", ph, stride)
		how.look = if d < 34 then how.look * 0.25 + look else how.look
		how.nod += if d < 34 then nod else 0
		pose = how
	end
	local list, cfs = {}, {}
	local bones = TownLife.pose(f.fig, f.base, pose, nil, list, cfs)
	local fores = f.fig.fores
	for _, e in f.extras do
		table.insert(list, e.part)
		-- (A bracelet or a cuff goes with the forearm.)
		table.insert(cfs, (if fores and fores[e.bone] and e.off.Y < -0.1 * K then fores[e.bone] else bones[e.bone]) * e.off)
	end
	if #f.held > 0 then
		local function hand(b: CFrame): Vector3
			return (b * CFrame.new(0, -0.205 * K, 0.004 * K)).Position
		end
		local at: Vector3
		if two then
			at = (hand(bones[ARM_L]) + hand(bones[ARM_R])) / 2
		else
			at = hand(bones[ARM_R])
		end
		local frame = CFrame.new(at) * f.base.Rotation
		for _, h in f.held do
			table.insert(list, h.part)
			table.insert(cfs, frame * h.off)
		end
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	f.head.CFrame = bones[HEAD] * CFrame.new(0, 0.1 * K, 0)
	local _ = HIPS
end

return QuestFolk
