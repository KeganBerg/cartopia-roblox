--!nocheck
-- The Velora Motor Museum as the game builds it (client/MotorMuseum), a player walked round it. Frames are
-- stepped by hand; any error in them is printed, and `shot` steps write the parts for render.mjs:
--
--   lune run tools/emulate/motormuseumrun.luau build/place.rbxl
--   node tools/emulate/render.mjs <web repo> build/motorrun-<name>.json out.png
--
-- (The museum's meshes and the people's come from build/meshes.json: node tools/models/props/motor/bake.mjs
-- and tools/models/props/avatar.mjs write them there.)

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local prompts = {}
pcall(roblox.implementProperty, "ProximityPrompt", "Triggered", function(p)
	return {
		Connect = function(_, fn)
			table.insert(prompts, { p = p, fn = fn })
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementProperty, "Humanoid", "SeatPart", function()
	return nil
end)

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
Emu.fakeMeshPacks(emu)

-- The museum's own meshes, as the game's packs bring them.
local Builder = emu.require(RS.Shared.Models.Builder)
local sizes = {}
for name, list in emu.require(RS.Shared.MotorShapes) do
	for _, m in list do
		sizes[`motor:{name}:{m[1]}:{m[2]}`] = Vector3.new(m[6], m[7], m[8])
	end
end
local has, complete, make = Builder.has, Builder.complete, Builder.build
Builder.has = function(id)
	return sizes[id] ~= nil or has(id)
end
Builder.complete = function(id)
	return sizes[id] ~= nil or complete(id)
end
Builder.build = function(id, ...)
	if not sizes[id] then
		return make(id, ...)
	end
	local model, part = Instance.new("Model"), Instance.new("MeshPart")
	part.Size = sizes[id]
	part:SetAttribute("Mesh", id)
	part.Parent = model
	return model
end
emu.require(Client.AvatarMeshes).preview = not has("avatar:hHead")

local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
local character = Instance.new("Model")
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Transparency = 1
root.Parent = character
character.PrimaryPart = root
Instance.new("Humanoid").Parent = character
character.Parent = game.Workspace
player.Character = character
local world = game.Workspace:FindFirstChild("World") or Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

emu.require(RS.Shared.Game.clock).isNight = function()
	return process.env.NIGHT ~= nil
end
local M = emu.require(RS.Shared.MotorMuseum)
local function at(a, y, l)
	local x, z = M.toWorld(a, l)
	return Vector3.new(x, M.worldY(y), z)
end
local function look(from, to)
	game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(from, to)
	root.CFrame, root.Position = CFrame.new(from), from
end
local fails = 0
local function step(seconds, dt)
	for _ = 1, math.ceil(seconds / (dt or 0.1)) do
		Emu.resumeWaits()
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, dt or 0.1)
				if not ok then
					fails += 1
					if fails < 4 then
						print("ERROR", err)
					end
				end
			end
		end
	end
end
local function shot(name, from, to, fov)
	local parts, lights = {}, {}
	look(from, to)
	step(1)
	emu.require(Client.InsidePeople).once(from)
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") and (p.Transparency < 1 or p:FindFirstChildOfClass("SurfaceGui")) then
			table.insert(parts, Gui.partOf(p))
		elseif p:IsA("PointLight") and p.Parent:IsA("BasePart") and (p.Parent.CFrame.Position - to).Magnitude < 90 then
			local q = p.Parent.CFrame.Position
			table.insert(lights, { kind = "PointLight", at = { q.X, q.Y, q.Z }, color = p.Color:ToHex(), range = p.Range, brightness = p.Brightness * 0.5 })
		end
	end
	-- (Moved to the origin: the renderer's shadows and its depth are for a scene there.)
	local o = at(0, 0, 0)
	for _, p in parts do
		p.cf[1] -= o.X
		p.cf[2] -= o.Y
		p.cf[3] -= o.Z
	end
	for _, l in lights do
		l.at = { l.at[1] - o.X, l.at[2] - o.Y, l.at[3] - o.Z }
	end
	from -= o
	to -= o
	fs.writeFile(`build/motorrun-{name}.json`, serde.encode("json", { parts = parts, lights = table.move(lights, 1, math.min(#lights, 6), 1, {}), room = { ambient = "e8dccf", strength = 1.9 }, camera = { from = { from.X, from.Y, from.Z }, at = { to.X, to.Y, to.Z }, fov = fov or 65, near = 0.5 } }))
	print(name, #parts, "parts")
end
local function press(name, near)
	for _, q in prompts do
		if q.p.ActionText == name and q.p.Parent and (q.p.Parent.CFrame.Position - near).Magnitude < 14 then
			q.fn(player)
			return true
		end
	end
	return false
end

emu.require(Client.InsidePeople).start()
emu.require(Client.MotorMuseum).start()
look(at(0, 60, 1200), at(0, 20, 0))
step(3)
local museum = game.Workspace:FindFirstChild("VeloraMotorMuseum")
local function built()
	local names = {}
	for _, m in museum:GetChildren() do
		table.insert(names, `{m.Name} {#m:GetDescendants()}`)
	end
	table.sort(names)
	return table.concat(names, ", ")
end
print("from across the city:", built())
look(at(-30, 7, 100), at(-36, 5, 80))
step(4)
print("inside:", built())
assert(press("Talk", at(M.DESK.a, 4, M.DESK.l)), "Marge's Talk button")
step(1)
print("sit buttons", (function()
	local n = 0
	for _, q in prompts do
		n += if q.p.ActionText == "Sit" then 1 else 0
	end
	return n
end)())
shot("desk", at(-27, 7, 98), at(-37, 6, 82))
shot("visitors", at(4, 9, 70), at(0, 6, 0), 75)
shot("lab", at(82, 9, -2), at(80, 5, 60), 75)
shot("lights", at(-82, 9, 4), at(-90, 5, 50), 75)
look(at(0, 60, 1200), at(0, 20, 0))
step(2)
print("and gone again:", built())
look(at(0, 60, 4000), at(0, 20, 0))
step(2)
assert(built() == "", "nothing kept from far off")
print(if fails == 0 then "no errors" else `{fails} errors`)
