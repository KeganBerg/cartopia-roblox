--!nocheck
-- Runs Snowcrest Peaks' skiers (client/SnowSkiers) with the camera beside each of them in turn, all
-- the way round their hill, and checks they're drawn where shared/SnowSkiers says, their gear with
-- them, and put away far off and on leaving.
--
--   lune run tools/emulate/snowskiers.luau build/place.rbxl [phone] [out.json]
--
-- With out.json, some of them (each doing something else) side by side for a picture.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

-- (No Terrain to hit here: they stand where the land's numbers say.)
pcall(function()
	roblox.implementMethod("Workspace", "Raycast", function()
		return nil
	end)
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local phone = process.args[2] == "phone"
local out = process.args[if phone then 3 else 2]
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Builder = emu.require(RS.Shared.Models.Builder)
local Skiers = emu.require(RS.Shared.SnowSkiers)
local Lifts = emu.require(RS.Shared.SnowLifts)

local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
emu.require(Client.Detail).low = function()
	return phone
end
local Snow = emu.require(Client.SnowSkiers)
local step = Snow.attach()
local problems = {}
local function problem(msg)
	if #problems < 25 then
		table.insert(problems, msg)
	end
end

step(0.1, Vector3.zero, 0)
if #Snow._folk() > 0 then
	problem("built before anyone went up there")
end
player:SetAttribute("InSnowcrest", true)
step(0.1, Vector3.zero, 0)
local folk = Snow._folk()
local want = if phone then math.ceil(#Skiers.LIST / 2) else #Skiers.LIST
if #folk ~= want then
	problem(`{#folk} skiers built, not {want}`)
end
local parts = 0
for _, f in folk do
	parts += #f.fig.bits + #f.gear + 1
	local o = f.one
	for t = 0, Skiers.round(o.hill), 2.3 do
		local s = Skiers.at(o, t, true)
		local at = Vector3.new(s.x, s.y, s.z)
		step(1 / 30, at + Vector3.new(10, 6, 10), t)
		if not f.shown then
			problem(`{o.id} not drawn with the camera beside them`)
		end
		local low = math.huge
		for _, b in f.gear do
			local d = (b.part.CFrame.Position - at)
			low = math.min(low, d.Y)
			if d.Magnitude > 11 then
				problem(`{o.id}'s {b.part.Name} is {d.Magnitude} off ({s.mode})`)
				break
			end
		end
		if s.mode ~= "lift" and math.abs(low) > 0.9 and math.abs(s.pitch) < 0.2 then
			problem(`{o.id}'s gear is {low} off the snow ({s.mode})`)
		end
	end
end
print(`{#folk} skiers ({parts} parts)`)

if out then
	local dump = {}
	local n = 0
	local function put(d, back)
		if d.CFrame.Position.Y < -1000 or d.Transparency >= 1 then
			return
		end
		local mesh = d:FindFirstChildWhichIsA("SpecialMesh")
		local s = d.Size
		if mesh then
			s = Vector3.new(s.X * mesh.Scale.X, s.Y * mesh.Scale.Y, s.Z * mesh.Scale.Z)
		end
		table.insert(dump, { s = { s.X, s.Y, s.Z }, m = { (back * d.CFrame):GetComponents() }, c = "#" .. d.Color:ToHex(), k = if mesh then "Ball" elseif d:IsA("Part") then d.Shape.Name else "Block", a = d.Transparency })
	end
	for _, case in { { 1, "ski" }, { 3, "ski" }, { 14, "ski" }, { 12, "ski" }, { 15, "ski" }, { 1, "walk" }, { 1, "lift" }, { 3, "lift" }, { 8, "lift" }, { 9, "lift" } } do
		local o = Skiers.LIST[case[1]]
		local k = 0
		for t = 0, Skiers.round(o.hill), 0.5 do
			local s = Skiers.at(o, t, true)
			if s.mode == case[2] and (s.mode ~= "lift" or s.hop == 1) then
				k += 1
				if k == 24 then
					for _ = 1, 40 do
						step(1 / 30, Vector3.new(s.x, s.y + 4, s.z + 9), t)
					end
					local back = CFrame.new(n * 9, if case[2] == "lift" then 3 else 0, 0) * CFrame.Angles(0, -s.yaw, 0) * CFrame.new(-s.x, -s.y, -s.z)
					for _, f in folk do
						if f.one == o then
							for _, d in f.fig.model:GetDescendants() do
								if d:IsA("BasePart") then
									put(d, back)
								end
							end
						end
					end
					if s.car then
						local lift = if o.hill == "devil" then "gondola" else "chair"
						local x, y, z, yaw = Lifts.car(lift, s.car, t)
						local Farmland = emu.require(Client.Farmland)
						for _, p in Lifts.carPieces(lift, s.car) do
							local part, rest = Farmland.makePart(p, CFrame.identity)
							part.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * rest
							put(part, back)
						end
					end
					n += 1
				end
			end
		end
	end
	fs.writeFile(out, serde.encode("json", dump))
end

player:SetAttribute("InSnowcrest", nil)
step(1 / 30, Vector3.zero, 1)
for _, f in folk do
	for _, d in f.fig.model:GetDescendants() do
		if d:IsA("BasePart") and d.CFrame.Position.Y > -1000 then
			problem(`{f.one.id}'s {d.Name} still showing after leaving`)
			break
		end
	end
end
if #problems > 0 then
	for _, p in problems do
		print("PROBLEM", p)
	end
	process.exit(1)
end
print("snow skiers: ok")
