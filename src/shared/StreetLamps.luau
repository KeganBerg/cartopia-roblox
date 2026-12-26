--!strict
-- The town's street lamps, as picked in the Menu (Town > Street lights): three posts (a modern arm
-- lamp, an iron lantern and a frosted globe) in any of the web's light colours
-- (Shared.Game.cityLook). The server stands them along the roads (server/TownView) and the Menu's
-- cards picture these same models, so a card shows exactly the lamp it puts in the street.
--
-- Built from plain parts at the origin, the foot on y = 0, the modern arm reaching over the road
-- toward -Z. The glass ("Lamp") is tagged Lantern with its colour in the attribute Night:
-- client/WindowLights lights it at dusk, one lamp after another, and puts it out in the morning.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cityLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("cityLook")) :: any

export type Kind = "cobra" | "lantern" | "globe"

local StreetLamps = {}

local IRON = Color3.fromHex("#2b323b")
local IRON_LIGHT = Color3.fromHex("#46515e")
local STEEL = Color3.fromHex("#5f6b78")
local STEEL_DARK = Color3.fromHex("#3c4651")
local BRASS = Color3.fromHex("#c9a24a")

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

-- The glass by day: nearly white, a breath of the light's own colour.
function StreetLamps.dayGlass(hex: string): Color3
	return Color3.fromHex("#f3f1ea"):Lerp(Color3.fromHex(hex), 0.18)
end

-- Which post stands on a road tile (Mixed: avenues and junctions get modern lamps, streets one way
-- lanterns and the other way globes, so any one street matches along its length).
function StreetLamps.kindFor(post: string, avenue: boolean, junction: boolean, alongX: boolean): Kind
	if post == "cobra" or post == "lantern" or post == "globe" then
		return post :: Kind
	end
	if avenue or junction then
		return "cobra"
	end
	return if alongX then "lantern" else "globe"
end

-- The light colour and post a save's lights stand for (nothing picked: warm, mixed).
function StreetLamps.look(lights: any): (string, string)
	return cityLook.lightTone(lights).c, cityLook.lampPost(lights)
end

function StreetLamps.build(kind: Kind, hex: string): Model
	local m = Instance.new("Model")
	m.Name = "StreetLamp"
	m:SetAttribute("Kind", kind)
	local function piece(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Shape = shape
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.Metal
		p.Parent = m
		return p
	end
	-- A round piece standing up: from y0 to y1, d across.
	local function tube(name: string, y0: number, y1: number, d: number, color: Color3, material: Enum.Material?): Part
		return piece(name, Enum.PartType.Cylinder, Vector3.new(y1 - y0, d, d), CFrame.new(0, (y0 + y1) / 2, 0) * UPRIGHT, color, material)
	end
	local function glass(shape: Enum.PartType, size: Vector3, cf: CFrame)
		local p = piece("Lamp", shape, size, cf, StreetLamps.dayGlass(hex), Enum.Material.SmoothPlastic)
		p:SetAttribute("Night", hex)
		p:AddTag("Lantern")
	end
	local post: Part
	if kind == "cobra" then
		-- A steel mast with a bracket arm, its flat head hung out over the lane.
		tube("Foot", 0, 0.9, 1.7, STEEL_DARK)
		tube("Collar", 0.9, 3.4, 0.95, STEEL_DARK)
		post = tube("Post", 0.9, 17, 0.58, STEEL)
		tube("Cap", 17, 17.3, 0.8, STEEL_DARK)
		local a, b = Vector3.new(0, 16.4, 0), Vector3.new(0, 17.5, -3.4)
		piece("Arm", Enum.PartType.Block, Vector3.new(0.4, 0.4, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), STEEL)
		piece("Head", Enum.PartType.Block, Vector3.new(1.4, 0.42, 3), CFrame.new(0, 17.6, -4.5), STEEL_DARK)
		piece("Sensor", Enum.PartType.Cylinder, Vector3.new(0.3, 0.45, 0.45), CFrame.new(0, 17.96, -4.1) * UPRIGHT, IRON)
		glass(Enum.PartType.Block, Vector3.new(1.1, 0.26, 2.4), CFrame.new(0, 17.28, -4.6))
	elseif kind == "lantern" then
		-- An iron post with a ladder bar, and a four-paned lantern under a stepped roof.
		tube("Foot", 0, 0.8, 2, IRON)
		tube("Plinth", 0.8, 2.6, 1.3, IRON)
		tube("Ring", 2.6, 2.9, 1.5, BRASS)
		post = tube("Post", 2.6, 11.2, 0.6, IRON)
		piece("Bar", Enum.PartType.Cylinder, Vector3.new(3.2, 0.28, 0.28), CFrame.new(0, 10.2, 0), IRON_LIGHT)
		tube("Seat", 11.2, 11.6, 1.5, IRON)
		glass(Enum.PartType.Block, Vector3.new(1.5, 2.2, 1.5), CFrame.new(0, 12.7, 0))
		for _, at in { { 0.8, 0.8 }, { -0.8, 0.8 }, { 0.8, -0.8 }, { -0.8, -0.8 } } do
			piece("Bars", Enum.PartType.Block, Vector3.new(0.2, 2.2, 0.2), CFrame.new(at[1], 12.7, at[2]), IRON)
		end
		piece("Roof", Enum.PartType.Block, Vector3.new(2.3, 0.35, 2.3), CFrame.new(0, 13.97, 0), IRON)
		piece("RoofTop", Enum.PartType.Block, Vector3.new(1.4, 0.45, 1.4), CFrame.new(0, 14.37, 0), IRON)
		piece("Finial", Enum.PartType.Ball, Vector3.one * 0.6, CFrame.new(0, 14.85, 0), BRASS)
	else
		-- A park globe: a slim ringed post, a cup and a frosted ball.
		tube("Foot", 0, 0.7, 2, IRON)
		tube("Plinth", 0.7, 1.9, 1.2, IRON)
		post = tube("Post", 1.9, 10.6, 0.5, IRON)
		tube("Ring", 4, 4.3, 0.85, BRASS)
		tube("Neck", 9.4, 9.8, 0.85, IRON_LIGHT)
		tube("Cup", 10.6, 11.1, 1.5, IRON)
		tube("CupRing", 11.1, 11.35, 1.8, BRASS)
		glass(Enum.PartType.Ball, Vector3.one * 2.8, CFrame.new(0, 12.5, 0))
		tube("Crown", 13.78, 14, 0.9, IRON)
	end
	post.CanCollide = true
	post.CastShadow = true
	m.WorldPivot = CFrame.new()
	return m
end

-- Gives a standing lamp another light colour, in place.
function StreetLamps.tint(lamp: Instance, hex: string)
	local p = lamp:FindFirstChild("Lamp")
	if p and p:IsA("BasePart") and p:GetAttribute("Night") ~= hex then
		p.Color = StreetLamps.dayGlass(hex)
		p:SetAttribute("Night", hex)
	end
end

return StreetLamps
