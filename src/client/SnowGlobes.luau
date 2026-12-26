--!strict
-- Snowcrest Peaks' snow globes on the client (shared/SnowGlobes; client/Finds draws and counts
-- them): a glass ball on a turned wooden foot with a brass band, snow lying inside it round a pine, a
-- little log cabin or a snowman, and flakes hanging in the air. The counter shows only while at the
-- resort (client/Snowcrest sets InSnowcrest); tapping it opens the tracker (client/Panels/Globes).
--
-- (Its picture is a real globe in a little viewport, not an emoji: Roblox has none for one.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Globes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SnowGlobes")) :: any
local Finds = require(script.Parent.Finds) :: any

local hex = Color3.fromHex
local WOOD, WOOD_DARK, BRASS = hex("#8a4a2a"), hex("#5f3019"), hex("#f0b93a")
local SNOW, PINE, PINE_DARK = hex("#ffffff"), hex("#2f8f57"), hex("#1f6b40")
local ICY = hex("#cfe3f5") -- the snowman: a shade off the real snow behind the glass
local ONE = Vector3.new(1, 1, 1)
local part = Finds.part

-- A flat round: `w` across, `h` thick, its middle at y.
local function disc(m: Model, name: string, y: number, w: number, h: number, color: Color3, material: Enum.Material?): Part
	local p = part(m, name, Vector3.new(h, w, w), CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2), color, nil, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(m: Model, name: string, at: Vector3, size: Vector3, color: Color3): Part
	return part(m, name, ONE, CFrame.new(at), color, size)
end

local INSIDE: { [string]: (Model) -> () } = {
	pine = function(m)
		disc(m, "Trunk", -0.42, 0.16, 0.3, WOOD_DARK)
		for i, t in { { -0.2, 0.98, 0.3 }, { 0.06, 0.76, 0.28 }, { 0.3, 0.54, 0.26 }, { 0.52, 0.32, 0.24 } } do
			ball(m, "Bough", Vector3.new(0, t[1], 0), Vector3.new(t[2], t[3] + 0.12, t[2]), if i % 2 == 0 then PINE else PINE_DARK)
			ball(m, "BoughSnow", Vector3.new(0, t[1] + t[3] * 0.34, 0), Vector3.new(t[2] * 0.82, t[3] * 0.86, t[2] * 0.82), SNOW)
		end
		ball(m, "Star", Vector3.new(0, 0.72, 0), Vector3.new(0.17, 0.17, 0.17), hex("#ffd23f"))
		for i = 0, 7 do
			local a, k = i * 2.4, i % 3
			ball(m, "Bauble", Vector3.new(math.cos(a) * (0.47 - k * 0.11), -0.24 + k * 0.26, math.sin(a) * (0.47 - k * 0.11)), Vector3.new(0.12, 0.12, 0.12), if i % 2 == 0 then hex("#ff4b55") else hex("#ffc21f"))
		end
	end,
	cabin = function(m)
		local wall, dark = hex("#b06a3a"), hex("#7e4523")
		for k = 0, 3 do
			part(m, "Logs", Vector3.new(0.92, 0.125, 0.7), CFrame.new(0, -0.38 + k * 0.13, 0), if k % 2 == 0 then wall else dark)
		end
		for _, g in { { 0.72, 0.1, 0.1 }, { 0.48, 0.2, 0.13 }, { 0.24, 0.32, 0.13 } } do
			part(m, "Gable", Vector3.new(g[1], g[3], 0.66), CFrame.new(0, g[2], 0), wall)
		end
		for _, s in { -1, 1 } do
			part(m, "Roof", Vector3.new(0.68, 0.09, 0.86), CFrame.new(s * 0.27, 0.26, 0) * CFrame.Angles(0, 0, -s * 0.66), dark)
			part(m, "RoofSnow", Vector3.new(0.66, 0.1, 0.84), CFrame.new(s * 0.3, 0.335, 0) * CFrame.Angles(0, 0, -s * 0.66), SNOW)
			for _, f in { -1, 1 } do
				local w = part(m, "Window", Vector3.new(0.19, 0.19, 0.03), CFrame.new(s * 0.29, -0.15, f * 0.36), hex("#ffd469"), nil, Enum.Material.Neon)
				w.Reflectance = 0
			end
		end
		for _, f in { -1, 1 } do
			part(m, "Door", Vector3.new(0.2, 0.36, 0.03), CFrame.new(0, -0.27, f * 0.36), hex("#c0323c"))
		end
		part(m, "Chimney", Vector3.new(0.17, 0.42, 0.17), CFrame.new(0.28, 0.46, 0.14), hex("#8b8f96"))
		part(m, "ChimneySnow", Vector3.new(0.21, 0.06, 0.21), CFrame.new(0.28, 0.69, 0.14), SNOW)
	end,
	snowman = function(m)
		local coal, scarf = hex("#23262e"), hex("#e0343f")
		ball(m, "Body", Vector3.new(0, -0.22, 0), Vector3.new(0.72, 0.64, 0.72), ICY)
		ball(m, "Chest", Vector3.new(0, 0.16, 0), Vector3.new(0.52, 0.48, 0.52), ICY)
		ball(m, "Head", Vector3.new(0, 0.49, 0), Vector3.new(0.4, 0.38, 0.4), ICY)
		disc(m, "Scarf", 0.33, 0.46, 0.12, scarf, Enum.Material.Fabric)
		part(m, "ScarfEnd", Vector3.new(0.11, 0.27, 0.05), CFrame.new(0.13, 0.19, 0.25) * CFrame.Angles(-0.12, 0, 0.12), scarf, nil, Enum.Material.Fabric)
		ball(m, "Nose", Vector3.new(0, 0.48, 0.25), Vector3.new(0.07, 0.07, 0.24), hex("#ff8a2a"))
		for _, s in { -1, 1 } do
			ball(m, "Eye", Vector3.new(s * 0.08, 0.55, 0.175), Vector3.new(0.075, 0.075, 0.05), coal)
			part(m, "Arm", Vector3.new(0.46, 0.045, 0.045), CFrame.new(s * 0.42, 0.25, 0) * CFrame.Angles(0, 0, s * 0.45), WOOD_DARK)
		end
		for k = 0, 2 do
			ball(m, "Button", Vector3.new(0, 0.22 - k * 0.14, 0.255 + k * 0.03), Vector3.new(0.06, 0.06, 0.05), coal)
		end
		disc(m, "HatBrim", 0.66, 0.46, 0.05, coal)
		disc(m, "HatBand", 0.7, 0.31, 0.07, scarf)
		disc(m, "HatTop", 0.8, 0.3, 0.2, coal)
	end,
}

local function globe(m: Model, s: any): Part
	-- The foot: three turned steps, a brass band and a maker's plate each side.
	disc(m, "FootBase", -1.28, 1.86, 0.18, WOOD_DARK, Enum.Material.Wood)
	disc(m, "Foot", -1.08, 1.68, 0.26, WOOD, Enum.Material.Wood)
	disc(m, "Band", -0.92, 1.56, 0.1, BRASS, Enum.Material.Metal)
	disc(m, "Collar", -0.8, 1.44, 0.18, WOOD_DARK, Enum.Material.Wood)
	for _, f in { -1, 1 } do
		part(m, "Plate", Vector3.new(0.5, 0.17, 0.06), CFrame.new(0, -1.08, f * 0.83), BRASS, nil, Enum.Material.Metal)
	end
	-- The snow inside, what stands in it, and flakes in the air.
	ball(m, "SnowBed", Vector3.new(0, -0.62, 0), Vector3.new(1.62, 0.46, 1.62), SNOW)
	ball(m, "SnowHeap", Vector3.new(0.42, -0.46, 0.28), Vector3.new(0.55, 0.26, 0.5), SNOW);
	(INSIDE[s.kind] or INSIDE.pine)(m)
	for i = 1, 12 do
		local a, h = i * 2.4, (i % 5) / 5
		local r = 0.78 * math.sqrt(math.max(0.1, 1 - (h * 0.9) ^ 2))
		ball(m, "Flake", Vector3.new(math.cos(a) * r, -0.2 + h, math.sin(a) * r), Vector3.new(0.07, 0.07, 0.07), SNOW)
	end
	-- The glass, and the light caught on its shoulder.
	local glass = part(m, "Glass", ONE * 2.1, CFrame.new(0, 0.05, 0), hex("#cdeaff"), nil, Enum.Material.Glass)
	glass.Shape = Enum.PartType.Ball
	glass.Transparency = 0.8
	glass.Reflectance = 0.08
	for _, f in { 1, -1 } do
		local at = Vector3.new(-0.62 * f, 0.62, 0.62 * f)
		part(m, "Glint", ONE, CFrame.lookAt(at, at * 2) * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, 0.6), SNOW, Vector3.new(0.34, 0.13, 0.05))
	end
	return glass
end

-- A globe's picture, `size` px square, for the counter and the tracker.
local function picture(parent: Instance, size: number, at: UDim2, z: number): GuiObject
	local v = Instance.new("ViewportFrame")
	v.Name = "Globe"
	v.BackgroundTransparency = 1
	v.AnchorPoint = Vector2.new(0.5, 0.5)
	v.Position = at
	v.Size = UDim2.fromOffset(size, size)
	v.ZIndex = z
	v.Ambient = hex("#b9c8dc")
	v.LightColor = hex("#ffffff")
	v.LightDirection = Vector3.new(-0.5, -1, -0.8)
	local m = Instance.new("Model")
	globe(m, { kind = "pine" })
	-- (A pale sky behind the pine, so it stands out on the counter's dark pill.)
	local from = Vector3.new(0.8, 0.75, 5.4)
	local sky = part(m, "Sky", Vector3.new(0.05, 2.04, 2.04), CFrame.lookAt(Vector3.new(0, 0.05, 0), from) * CFrame.new(0, 0, 0.62) * CFrame.Angles(0, math.pi / 2, 0), hex("#a6d6f7"))
	sky.Shape = Enum.PartType.Cylinder
	m.Parent = v
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(from, Vector3.new(0, -0.12, 0))
	cam.Parent = v
	v.CurrentCamera = cam
	v.Parent = parent
	return v
end

local Client = Finds.new({
	set = Globes,
	name = "SnowGlobes",
	on = "InSnowcrest",
	icon = "❄️",
	picture = picture,
	pill = "GlobePill",
	panel = "globes",
	light = hex("#bfe6ff"),
	sparkle = ColorSequence.new(hex("#ffffff"), hex("#9fdcff")),
	model = globe,
})
Client.picture = picture

return Client
