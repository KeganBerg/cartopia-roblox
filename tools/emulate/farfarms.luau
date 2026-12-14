--!nocheck
-- Runs client/Farmland round a camera out in the countryside for a few frames and writes every
-- part it drew (the farms' near, mid and far shapes, the fields' life), for a picture of what's
-- seen from far off, with the land's far copy (tools/landfar):
--
--   lune run tools/emulate/farfarms.luau build/place.rbxl <eye x,y,z> <look x,y,z> [out.json]
--
-- y is over the ground there (Landscape.sample). Prints how many parts were drawn, and how many
-- farms show nothing at all (none should, from anywhere).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

-- Frames: the render callback is kept and run by hand (set before the emulator's own, which
-- drops it).
local frames = {}
roblox.implementProperty("RunService", "RenderStepped", function()
	return {
		Connect = function(_, fn)
			table.insert(frames, fn)
			return { Disconnect = function() end, Connected = true }
		end,
	}
end)
local Emu = require("./roblox")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Landscape = emu.require(RS.Shared.Landscape)

local function vec(s)
	local x, y, z = string.match(s, "([-%d.]+),([-%d.]+),([-%d.]+)")
	return tonumber(x), tonumber(y), tonumber(z)
end
local ex, ey, ez = vec(process.args[2] or "-2000,40,5000")
local lx, ly, lz = vec(process.args[3] or "2000,0,5600")
local eye = Vector3.new(ex, Landscape.sample(ex, ez).h + ey, ez)
local look = Vector3.new(lx, Landscape.sample(lx, lz).h + ly, lz)
local out = process.args[4] or "build/farfarms.json"

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
local cam = game.Workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(eye, look)

local Farmland = emu.require(Client.Farmland)
Farmland.start()
for _ = 1, tonumber(process.env.FRAMES or "1200") do
	Emu.resumeWaits()
	for _, fn in frames do
		fn(0.6)
	end
end

local folder = game.Workspace:FindFirstChild("Farmland")
local parts = {}
local count = { near = 0, mid = 0, fine = 0 }
for _, m in folder:GetChildren() do
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, Gui.partOf(p))
			local k = string.lower(m.Name)
			count[k] = (count[k] or 0) + 1
		end
	end
end
-- Every farm should show something from here.
local shown = 0
for _, f in Landscape.FARMS do
	local hit = false
	for _, m in folder:GetChildren() do
		local p = m:FindFirstChildWhichIsA("BasePart")
		if p and (Vector3.new(p.CFrame.Position.X, 0, p.CFrame.Position.Z) - Vector3.new(f.x, 0, f.z)).Magnitude < 120 then
			hit = true
			break
		end
	end
	if hit then
		shown += 1
	end
end
-- GROUND=<studs>: also what the server and client/Horizon add round the eye, for a picture at
-- ground level: the countryside's trees (server/Landscape plants Shared.Models pine@1/tree@1,
-- scaled, with the season's extras), the land's far copy (horizon:landscape meshes, Scenery) and the
-- ground itself as a grid of 8-stud tiles at Landscape heights.
local R = tonumber(process.env.GROUND or "")
if R then
	local Builder = emu.require(RS.Shared.Models.Builder)
	local Catalog = emu.require(RS.Shared.Models.Catalog)
	local Scenery = emu.require(RS.Shared.Models.Scenery)
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
	local season = Catalog.SEASON
	local names = { pine = "pine@1", oak = "tree@1" }
	local trees = 0
	for _, t in Landscape.trees(season) do
		if (Vector3.new(t[1], 0, t[2]) - Vector3.new(eye.X, 0, eye.Z)).Magnitude > R * 2 then
			continue
		end
		local tree = Builder.build(names[t[4]])
		if not tree then
			continue
		end
		for _, d in tree:GetDescendants() do
			local hide = d:GetAttribute("Hide")
			if typeof(hide) == "string" and string.find(hide, season, 1, true) then
				d:Destroy()
			end
		end
		local extra = Builder.build(`season:{names[t[4]]}:{season}`)
		if extra then
			for _, d in extra:GetChildren() do
				d.Parent = tree
			end
		end
		tree:ScaleTo(t[5])
		tree:PivotTo(CFrame.new(t[1], t[3] - 1.5, t[2]) * CFrame.Angles(0, t[6], 0))
		for _, d in tree:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, Gui.partOf(d))
			end
		end
		trees += 1
	end
	local far = 0
	for _, row in Scenery.MODELS["horizon:landscape"] do
		if (Vector3.new(row[2], 0, row[4]) - Vector3.new(eye.X, 0, eye.Z)).Magnitude > R + 1100 then
			continue
		end
		local cf = CFrame.new(row[2], row[3], row[4])
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		table.insert(parts, { shape = "mesh", mesh = row[13], cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { row[9], row[10], row[11] }, color = "dfe6e9", transparency = 0, material = "SmoothPlastic", far = true })
		far += 1
	end
	local G = 8
	for gx = math.floor((eye.X - R) / G), math.floor((eye.X + R) / G) do
		for gz = math.floor((eye.Z - R) / G), math.floor((eye.Z + R) / G) do
			local cx, cz = (gx + 0.5) * G, (gz + 0.5) * G
			if (Vector3.new(cx, 0, cz) - Vector3.new(eye.X, 0, eye.Z)).Magnitude > R then
				continue
			end
			local h = Landscape.sample(cx, cz).h
			table.insert(parts, { shape = "Block", cf = { cx, h - 2, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, size = { G, 4, G }, color = "eef1ee", transparency = 0, material = "Snow" })
		end
	end
	print(`  ground view: {trees} countryside trees, {far} far-copy meshes`)
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  {#parts} parts (near {count.near}, fine {count.fine}, mid {count.mid}); farms showing {shown} of {#Landscape.FARMS}`)
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z } })}`)
