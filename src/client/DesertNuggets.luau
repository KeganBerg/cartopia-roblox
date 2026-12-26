--!strict
-- The Sundown Badlands' gold nuggets on the client (shared/DesertNuggets; client/Finds draws and
-- counts them): craggy lumps of bright gold, some still in their white quartz, with a warm light
-- and a few sparkles so they catch the eye from a distance. The counter shows only while in the
-- desert (client/Desert sets InDesert); tapping it opens the tracker (client/Panels/Nuggets).
--
-- (Its picture is a real nugget in a little viewport, not an emoji: Roblox has none for gold.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Nuggets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DesertNuggets")) :: any
local Builder = require(ReplicatedStorage.Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Finds = require(script.Parent.Finds) :: any

local GOLD = { Color3.fromHex("#ffc21f"), Color3.fromHex("#f2a516"), Color3.fromHex("#ffd65a"), Color3.fromHex("#d98a12") }
local QUARTZ = { Color3.fromHex("#fff8ee"), Color3.fromHex("#f0dcc8") }
local part = Finds.part
local ROUND = Vector3.new(1, 1, 1)
-- The modelled lump's three golds (tools/models/props/nuggets.mjs): the facets that stand out and
-- face up, the rest, the ones down in the hollows.
local FACETS = { gold = Color3.fromHex("#ffb300"), bright = Color3.fromHex("#ffcb2e"), deep = Color3.fromHex("#e08a00") }
local CUTS = { "a", "b", "c" }

-- A craggy lump of gold, one of three cuts: nil until its meshes have reached this player.
local function crag(m: Model, cut: string): Part?
	for key in FACETS do
		local id = `nuggets:{cut}:{key}`
		if not Builder.has(id) or not Builder.complete(id) then
			return nil
		end
	end
	local body: BasePart? = nil
	for key, colour in FACETS do
		local built = Builder.build(`nuggets:{cut}:{key}`)
		for _, d in if built then built:GetDescendants() else {} do
			if d:IsA("BasePart") then
				d.Name = "Gold"
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = if key == "bright" then 0.3 else 0.16
				d.Color = colour
				d.Parent = m
				if key == "gold" then
					body = d
				end
			end
		end
	end
	return body :: any
end

-- The simple one drawn till then: its lumps, where, how big, how turned, which gold.
local LUMPS = {
	{ 0, 0, 0, 2.3, 1.75, 1.6, 0.2, 1 },
	{ -0.72, 0.38, 0.12, 1.35, 1.2, 1.25, 0.6, 3 },
	{ 0.72, 0.3, -0.1, 1.3, 1.25, 1.15, -0.5, 2 },
	{ 0.12, 0.72, 0.05, 1.15, 0.95, 1.05, 0.3, 3 },
	{ -0.45, -0.5, 0.2, 1.3, 0.95, 1.15, -0.3, 2 },
	{ 0.6, -0.48, 0.1, 1.2, 0.9, 1.2, 0.4, 4 },
	{ 0.1, 0.05, 0.62, 1.2, 1.05, 0.7, 0.1, 3 },
	{ -0.55, 0.0, 0.55, 0.7, 0.75, 0.6, 0.8, 1 },
	{ 0.6, 0.12, 0.52, 0.75, 0.6, 0.6, -0.6, 1 },
	{ -0.1, 0.1, -0.62, 1.3, 1.1, 0.7, 0.2, 2 },
	{ 1.05, -0.05, 0.15, 0.6, 0.7, 0.65, 0.2, 3 },
	{ -1.08, -0.1, 0, 0.6, 0.75, 0.7, -0.2, 1 },
}

local function nugget(m: Model, s: any): Part
	-- (Each one always the same cut, picked by its name.)
	local body: Part? = crag(m, CUTS[1 + (#s.id + string.byte(s.id, 1)) % #CUTS])
	for _, l in if body then {} else LUMPS do
		local p = part(m, "Gold", ROUND, CFrame.new(l[1], l[2], l[3]) * CFrame.Angles(0.15, l[7], l[7]), GOLD[l[8]], Vector3.new(l[4], l[5], l[6]))
		p.Reflectance = 0.12
		body = body or p
	end
	if s.kind == "quartz" then
		-- Pointed white crystals growing out of one end (a square prism turned on its corner, a
		-- smaller one for its tip).
		for i, q in { { -0.75, 0.75, 0.1, 0.5, 1.3 }, { -1.15, 0.3, 0.25, 1.0, 1.1 }, { -0.95, 0.35, -0.35, 0.8, 1.0 }, { 0.85, -0.6, 0.35, -2.2, 0.9 } } do
			local at = CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0, 0, q[4]) * CFrame.Angles(0, math.rad(45), 0)
			local c = QUARTZ[1 + i % 2]
			local prism = part(m, "Quartz", Vector3.new(0.46, q[5], 0.46), at, c, nil, Enum.Material.Glass)
			prism.Transparency = 0.12
			part(m, "QuartzTip", Vector3.new(0.3, 0.32, 0.3), at * CFrame.new(0, q[5] / 2 + 0.1, 0), c, nil, Enum.Material.Glass)
		end
	end
	return body :: Part
end

-- A nugget's picture, `size` px square, for the counter and the tracker.
local function picture(parent: Instance, size: number, at: UDim2, z: number): GuiObject
	local v = Instance.new("ViewportFrame")
	v.Name = "Nugget"
	v.BackgroundTransparency = 1
	v.AnchorPoint = Vector2.new(0.5, 0.5)
	v.Position = at
	v.Size = UDim2.fromOffset(size, size)
	v.ZIndex = z
	v.Ambient = Color3.fromHex("#c9a86a")
	v.LightColor = Color3.fromHex("#fff6dc")
	v.LightDirection = Vector3.new(-0.5, -1, -0.8)
	local m = Instance.new("Model")
	nugget(m, { id = "a", kind = "lump" })
	m.Parent = v
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(1.2, 1.3, 6.2), Vector3.new(0, 0.05, 0))
	cam.Parent = v
	v.CurrentCamera = cam
	v.Parent = parent
	return v
end

local Client = Finds.new({
	set = Nuggets,
	name = "DesertNuggets",
	on = "InDesert",
	icon = "⛏️",
	picture = picture,
	pill = "NuggetPill",
	panel = "nuggets",
	light = Color3.fromHex("#ffcf6b"),
	sparkle = ColorSequence.new(Color3.fromHex("#fff3c4"), Color3.fromHex("#ffb72e")),
	model = nugget,
})
Client.picture = picture

return Client
