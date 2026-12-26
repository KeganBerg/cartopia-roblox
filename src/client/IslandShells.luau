--!strict
-- Mango Key's seashells on the client (shared/IslandShells; client/Finds draws and counts them):
-- pearly scallops and pink-lipped conches, standing up, with a soft light and a few sparkles so
-- they catch the eye from a distance. The 🐚 counter shows only while on the island (client/Island
-- sets OnIsland); tapping it opens the tracker (client/Panels/Shells).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shells = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IslandShells")) :: any
local Finds = require(script.Parent.Finds) :: any

local PEARL = Color3.fromHex("#fff6ee")
local part = Finds.part

-- A scallop standing on its hinge, tipped back a little: a fluted fan of overlapping ribs in coral
-- and cream, the two little ears at the hinge, and a pearl in front.
local function scallop(m: Model): Part
	local hinge = CFrame.new(0, -0.95, 0) * CFrame.Angles(math.rad(-16), 0, 0)
	local body = part(m, "Body", Vector3.new(1, 1, 1), hinge * CFrame.new(0, 0.95, -0.12), Color3.fromHex("#ff9f86"), Vector3.new(3.0, 2.0, 0.42))
	local RIBS = 9
	for i = 0, RIBS - 1 do
		local a = math.rad(-64 + i * (128 / (RIBS - 1)))
		local c = if i % 2 == 0 then Color3.fromHex("#ff7f73") else Color3.fromHex("#ffe9dc")
		local len = 2.05 - math.abs(i - (RIBS - 1) / 2) * 0.05
		part(m, "Rib", Vector3.new(1, 1, 1), hinge * CFrame.Angles(0, 0, -a) * CFrame.new(0, len / 2, 0.02), c, Vector3.new(0.66, len, 0.34))
	end
	for _, sx in { -1, 1 } do
		part(m, "Ear", Vector3.new(1, 1, 1), hinge * CFrame.new(sx * 0.4, 0.08, 0.06), Color3.fromHex("#ff9c86"), Vector3.new(0.6, 0.36, 0.26))
	end
	part(m, "Pearl", Vector3.new(0.5, 0.5, 0.5), hinge * CFrame.new(0, 0.32, 0.36), PEARL, Vector3.new(1, 1, 1), Enum.Material.Glass)
	body.Reflectance = 0.1
	return body
end

-- A conch lying on its side: a cream spiral of swelling whorls with brown bands, a pointed spire,
-- and a wide pink lip curling out of its mouth.
local function conch(m: Model): Part
	local base = CFrame.Angles(0, 0, math.rad(-12))
	local whorls = {
		{ 0.0, 1.6, 1.35 },
		{ 0.85, 1.25, 1.05 },
		{ 1.45, 0.9, 0.78 },
		{ 1.85, 0.6, 0.52 },
		{ 2.12, 0.36, 0.32 },
	}
	local body: Part? = nil
	for i, w in whorls do
		local c = if i % 2 == 0 then Color3.fromHex("#e8c9a0") else Color3.fromHex("#f7e7cf")
		local p = part(m, "Whorl", Vector3.new(1, 1, 1), base * CFrame.new(w[1] - 0.9, 0, 0), c, Vector3.new(w[2] * 1.05, w[3], w[3]))
		body = body or p
		-- A brown band round each whorl's middle.
		part(m, "Band", Vector3.new(1, 1, 1), base * CFrame.new(w[1] - 0.9 + w[2] * 0.12, 0, 0), Color3.fromHex("#b07850"), Vector3.new(w[2] * 0.22, w[3] * 1.02, w[3] * 1.02))
	end
	part(m, "Spire", Vector3.new(1, 1, 1), base * CFrame.new(1.38, 0, 0), Color3.fromHex("#d9b48a"), Vector3.new(0.42, 0.16, 0.16))
	-- Little knobs along the shoulder.
	for i = 0, 3 do
		part(m, "Knob", Vector3.new(0.26, 0.26, 0.26), base * CFrame.new(-0.6 + i * 0.5, 0.62 - i * 0.08, 0), Color3.fromHex("#f3dcc0"), Vector3.new(1, 1, 1))
	end
	part(m, "Lip", Vector3.new(1, 1, 1), base * CFrame.new(-0.7, -0.18, 0.46) * CFrame.Angles(0, math.rad(-18), 0), Color3.fromHex("#ff8fa6"), Vector3.new(1.5, 1.05, 0.26))
	part(m, "Mouth", Vector3.new(1, 1, 1), base * CFrame.new(-0.72, -0.16, 0.56) * CFrame.Angles(0, math.rad(-18), 0), Color3.fromHex("#ffd6de"), Vector3.new(0.95, 0.6, 0.1))
	return body :: Part
end

return Finds.new({
	set = Shells,
	name = "IslandShells",
	on = "OnIsland",
	icon = "🐚",
	pill = "ShellPill",
	panel = "shells",
	light = Color3.fromHex("#ffe2d0"),
	sparkle = ColorSequence.new(PEARL, Color3.fromHex("#ffb3c6")),
	model = function(m: Model, s: any): Part
		return if s.kind == "conch" then conch(m) else scallop(m)
	end,
})
