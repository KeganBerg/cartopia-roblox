--!nocheck
-- Draws the Coast to Coast race's places (server/CoastSites) on a stand-in strip of road:
--
--   lune run tools/emulate/coastsites.luau build/place.rbxl
--   node tools/emulate/coastsites.mjs <web repo> <out folder> [start-grid pit-box ...]
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local C = emu.require(game:GetService("ReplicatedStorage").Shared.CoastRace)
local Sites = emu.require(game:GetService("ServerScriptService").Server.CoastSites)
local w = Instance.new("Folder")
w.Name = "Sites"
w.Parent = game.Workspace
local boards = Sites.build(w)
Sites.show(boards, if process.env.EMPTY then {} else { { name = "Speedy", ms = 581230 }, { name = "RoadRunnerSupreme99", ms = 594870 }, { name = "Ann", ms = 610010 }, { name = "Turbo", ms = 640010 }, { name = "Maxine", ms = 671010 } })

local n = 0
for _, m in w.CoastRace:GetChildren() do
	local parts = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	n += parts
	print(m.Name, parts)
end
print("parts in all", n)

local function frame(s, right)
	local x, y, z, dx, dz = C.at(s, right)
	local at = Vector3.new(x, y, z)
	return Emu.lookAt(at, at + Vector3.new(dx, 0, dz))
end
-- A part and what's written on it: each face's screen, drawn flat by tools/emulate/coastsites.mjs and
-- laid on the part.
local faces, faceOf = {}, {}
local function drawn(d)
	local p = Gui.partOf(d)
	p.text = nil
	local g = d:FindFirstChildOfClass("SurfaceGui")
	if g then
		local side = g.Face.Name
		local z = d.Size
		local w, h = z.X, if side == "Top" then z.Z else z.Y
		local px = g.PixelsPerStud
		local flat = Instance.new("ScreenGui")
		for _, c in g:GetChildren() do
			c:Clone().Parent = flat
		end
		local dump = { nodes = Gui.dump(flat, w * px, h * px), bubbles = {}, size = { w * px, h * px } }
		local key = serde.encode("json", dump)
		if not faceOf[key] then
			table.insert(faces, dump)
			faceOf[key] = `face{#faces}`
		end
		p.picture = { image = faceOf[key], face = side }
		if side == "Top" then
			local q = Instance.new("Part")
			q.Size = Vector3.new(z.X, z.Z, 0.05)
			q.CFrame = d.CFrame * CFrame.new(0, z.Y / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
			q.Color = d.Color
			q.Transparency = 1
			p = Gui.partOf(q)
			p.picture = { image = faceOf[key], face = "Back" }
		end
	end
	return p
end
local function place(name, keep, s, views)
	local ground = Instance.new("Folder")
	local function slab(size, right, y, color)
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = size
		p.CFrame = frame(s, right) * CFrame.new(0, y, 0)
		p.Color = Color3.fromHex(color)
		p.Parent = ground
	end
	slab(Vector3.new(500, 1, 500), 0, -0.62, "#86a85a")
	slab(Vector3.new(28, 1, 500), Sites.CENTRE, -0.5, "#4c5158")
	local parts = {}
	for _, root in { ground, keep } do
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, drawn(d))
			end
		end
	end
	local cams = {}
	for view, v in views do
		local f = frame(s, 0)
		local a, b = f * v[1], f * v[2]
		cams[view] = { from = { a.X, a.Y, a.Z }, at = { b.X, b.Y, b.Z }, fov = 60, near = 1 }
	end
	fs.writeFile(`build/coastsites-{name}.json`, serde.encode("json", { parts = parts, cams = cams }))
end
local V = Vector3.new
place("start", w.CoastRace.CoastStart, C.START, { grid = { V(0, 14, 78), V(-6, 12, 0) }, board = { V(-30, 9, 28), V(-46, 11, -14) }, far = { V(-8, 14, 150), V(-6, 14, 0) } })
place("finish", w.CoastRace.CoastFinish, C.finish(), { road = { V(0, 9, 70), V(-6, 13, 0) } })
place("pit", w.CoastRace.CoastPit_farm, C.PITS[1].s, { road = { V(6, 11, 74), V(-26, 9, -4) }, box = { V(-22, 9, 34), V(-38, 6, -2) }, rig = { V(-30, 6, 6), V(-43, 4, 0) }, back = { V(-6, 10, -70), V(-30, 9, 0) } })
fs.writeFile("build/coastsites-faces.json", serde.encode("json", faces))
print("faces", #faces)
