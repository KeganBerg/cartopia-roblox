--!strict
-- Winter things on the town's lawn, for this player's screen only and only in winter (client/
-- SeasonLook puts them where spring and summer grow their wildflower drifts, one to a drift):
-- snowmen, snow drifts, sleds, frozen puddles, snowball piles and lit-up holiday pines. Kegan's own
-- ask for the Roblox game (2026-12-08: "more winter environment items"); the web game has none.
-- Plain parts (and the town's own pine for the holiday tree), so nothing needs uploading.

local PlantedTrees = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PlantedTrees")) :: any

local WinterProps = {}

local SNOW = Color3.fromHex("#f4f8fb")
local SNOW_SHADE = Color3.fromHex("#e3ebf2")
local COAL = Color3.fromHex("#263238")
local CARROT = Color3.fromHex("#ff7a1a")
local SCARVES = { "#d32f2f", "#1e88e5", "#43a047", "#8e24aa" }
local LIGHTS = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#ff80ab" }

local function part(into: Instance, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = "Winter"
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p:SetAttribute("SeasonExtra", true)
	p.Parent = into
	return p
end

local function ball(into: Instance, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return part(into, Enum.PartType.Ball, Vector3.one * d, cf, color, material)
end

-- A snowman about 7 studs tall: three snowballs, coal eyes and buttons, a carrot nose, a top hat
-- and a scarf in one of a few colours.
local function snowman(into: Model, base: CFrame, pick: number)
	local s = 1.5
	ball(into, 4.2 * s, base * CFrame.new(0, 1.9 * s, 0), SNOW)
	ball(into, 3.2 * s, base * CFrame.new(0, 4.5 * s, 0), SNOW)
	ball(into, 2.3 * s, base * CFrame.new(0, 6.5 * s, 0), SNOW)
	local scarf = Color3.fromHex(SCARVES[pick % #SCARVES + 1])
	part(into, Enum.PartType.Cylinder, Vector3.new(0.45, 2.5, 2.5) * s, base * CFrame.new(0, 5.65 * s, 0) * CFrame.Angles(0, 0, math.pi / 2), scarf, Enum.Material.Fabric)
	part(into, Enum.PartType.Block, Vector3.new(0.5, 1.4, 0.18) * s, base * CFrame.new(0.55, 5.0 * s, -1.2 * s) * CFrame.Angles(0.2, 0, 0.15), scarf, Enum.Material.Fabric)
	for _, x in { -0.4, 0.4 } do
		ball(into, 0.28 * s, base * CFrame.new(x * s, 6.8 * s, -1.05 * s), COAL)
	end
	for _, y in { 4.2, 4.8 } do
		ball(into, 0.3 * s, base * CFrame.new(0, y * s, -1.55 * s), COAL)
	end
	part(into, Enum.PartType.Cylinder, Vector3.new(1.1, 0.32, 0.32) * s, base * CFrame.new(0, 6.5 * s, -1.55 * s) * CFrame.Angles(0, math.pi / 2, 0), CARROT)
	part(into, Enum.PartType.Cylinder, Vector3.new(0.18, 2.4, 2.4) * s, base * CFrame.new(0, 7.5 * s, 0) * CFrame.Angles(0, 0, math.pi / 2), COAL)
	part(into, Enum.PartType.Cylinder, Vector3.new(1.3, 1.5, 1.5) * s, base * CFrame.new(0, 8.2 * s, 0) * CFrame.Angles(0, 0, math.pi / 2), COAL)
end

-- A drift of snow: a few low, flattened mounds.
local function drift(into: Model, base: CFrame, pick: number)
	local n = 2 + pick % 2
	for i = 1, n do
		local a = i * 2.1 + pick
		local w = 7 + (i * 37 + pick) % 5
		part(into, Enum.PartType.Ball, Vector3.new(w, 2.2, w * 0.7), base * CFrame.new(math.cos(a) * 3, 0.2, math.sin(a) * 2.5) * CFrame.Angles(0, a, 0), if i == 1 then SNOW else SNOW_SHADE)
	end
end

-- A red wooden sled with two runners, a little snow on it.
local function sled(into: Model, base: CFrame, _pick: number)
	part(into, Enum.PartType.Block, Vector3.new(2.4, 0.35, 5), base * CFrame.new(0, 0.9, 0), Color3.fromHex("#c62828"), Enum.Material.Wood)
	for _, x in { -1.05, 1.05 } do
		part(into, Enum.PartType.Block, Vector3.new(0.25, 0.25, 5.4), base * CFrame.new(x, 0.25, 0), Color3.fromHex("#5d4037"))
		part(into, Enum.PartType.Block, Vector3.new(0.25, 0.8, 0.25), base * CFrame.new(x, 0.55, -1.8), Color3.fromHex("#5d4037"))
		part(into, Enum.PartType.Block, Vector3.new(0.25, 0.8, 0.25), base * CFrame.new(x, 0.55, 1.8), Color3.fromHex("#5d4037"))
	end
	part(into, Enum.PartType.Block, Vector3.new(0.25, 0.8, 0.25), base * CFrame.new(0, 0.55, -2.8) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#5d4037"))
	part(into, Enum.PartType.Ball, Vector3.new(2, 0.5, 2.6), base * CFrame.new(0.2, 1.1, 0.8), SNOW)
end

-- A frozen puddle: a flat disc of pale ice with a rim of snow.
local function puddle(into: Model, base: CFrame, pick: number)
	local w = 7 + pick % 4
	part(into, Enum.PartType.Cylinder, Vector3.new(0.2, w + 1.2, (w + 1.2) * 0.75), base * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2), SNOW_SHADE)
	local ice = part(into, Enum.PartType.Cylinder, Vector3.new(0.2, w, w * 0.75), base * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#b9e1f5"), Enum.Material.Ice)
	ice.Reflectance = 0.15
end

-- A little pile of snowballs, ready for a fight.
local function snowballs(into: Model, base: CFrame, _pick: number)
	for i, at in { Vector3.new(-0.6, 0.6, 0), Vector3.new(0.6, 0.6, 0.1), Vector3.new(0, 0.6, 0.9), Vector3.new(0, 1.5, 0.35) } do
		ball(into, 1.25, base * CFrame.new(at), if i % 2 == 0 then SNOW else SNOW_SHADE)
	end
	part(into, Enum.PartType.Ball, Vector3.new(4.5, 1, 4), base * CFrame.new(0, 0.1, 0.3), SNOW)
end

-- A holiday tree: the town's own pine (with its winter snow), strung with coloured lights and a
-- gold star on top. Nil when the pine's meshes haven't reached this screen yet.
local function holidayTree(into: Model, base: CFrame, pick: number, extra: (string) -> Model?): boolean
	local wild = PlantedTrees.build("pine", pick, "winter") :: Model?
	local pine = wild or extra("pine@1")
	if not pine then
		return false
	end
	pine:PivotTo(base)
	pine.Parent = into
	local snow = if wild then nil else extra("season:pine@1:winter")
	if snow then
		snow:PivotTo(base)
		snow.Parent = into
	end
	local box, size = pine:GetBoundingBox()
	local top = box.Position.Y + size.Y / 2
	local bottom = base.Position.Y + 2
	local radius = math.min(size.X, size.Z) / 2
	for i = 0, 13 do
		local f = i / 14
		local y = bottom + (top - bottom - 1.5) * f
		local r = radius * (1 - f) * 0.92 + 0.3
		local a = f * math.pi * 6 + pick
		local bulb = ball(into, 0.6, CFrame.new(base.Position.X + math.cos(a) * r, y, base.Position.Z + math.sin(a) * r), Color3.fromHex(LIGHTS[(i + pick) % #LIGHTS + 1]), Enum.Material.Neon)
		bulb.CastShadow = false
	end
	local star = part(into, Enum.PartType.Ball, Vector3.new(1.4, 1.4, 0.5), CFrame.new(base.Position.X, top + 0.5, base.Position.Z), Color3.fromHex("#ffd54f"), Enum.Material.Neon)
	star.CastShadow = false
	return true
end

-- Which thing stands at a drift, by a 0..1 roll: more snowmen and drifts than anything else.
local KINDS = {
	{ 0.28, "snowman" },
	{ 0.56, "drift" },
	{ 0.72, "tree" },
	{ 0.82, "sled" },
	{ 0.92, "puddle" },
	{ 1.01, "snowballs" },
}

function WinterProps.kindOf(roll: number): string
	for _, k in KINDS do
		if roll < k[1] then
			return k[2]
		end
	end
	return "drift"
end

-- One winter thing standing at `at` (its foot on the lawn), turned `ry`. `extra` builds a town
-- model for this screen (SeasonLook's). Nil when it needs meshes that haven't loaded yet.
function WinterProps.build(kind: string, at: Vector3, ry: number, pick: number, extra: (string) -> Model?): Model?
	local m = Instance.new("Model")
	m.Name = "Winter"
	local base = CFrame.new(at) * CFrame.Angles(0, ry, 0)
	if kind == "snowman" then
		snowman(m, base, pick)
	elseif kind == "tree" then
		if not holidayTree(m, base, pick, extra) then
			m:Destroy()
			return nil
		end
	elseif kind == "sled" then
		sled(m, base, pick)
	elseif kind == "puddle" then
		puddle(m, base, pick)
	elseif kind == "snowballs" then
		snowballs(m, base, pick)
	else
		drift(m, base, pick)
	end
	return m
end

return WinterProps