--!nocheck
-- Pictures of the blue signs through Velora City to the Mango Key ferry (shared/Signposts.ferry,
-- server/Signposts), each on its own street with the street's pieces and simple stand-ins for its
-- lamps, trees and cars:
--
--   lune run tools/emulate/ferrysigns.luau build/place.rbxl
--   node tools/emulate/ferrysigns.mjs <folder with node_modules/three> <out folder>
--
-- writes build/ferrysign-<k>.json (from a car's seat) and build/ferrysign-<k>-face-gui.json (its face).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local RS = emu.game:GetService("ReplicatedStorage")
local S = emu.require(RS.Shared.Signposts)
local Metro = emu.require(RS.Shared.Metro)
local Build = emu.require(emu.game:GetService("ServerScriptService").Server.Signposts)
local Farmland = emu.require(emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client.Farmland)

local FAR = 420 -- studs of street drawn round each sign
local spots, props, fixed, towers = Metro.spots("winter"), Metro.props(), Metro.fixed("winter"), Metro.towers(false)
local function near(s, x, z, r)
	return (x - s.x) ^ 2 + (z - s.z) ^ 2 < r * r
end
for k, s in S.ferry() do
	local parts = {}
	local function block(name, w, h, d, cf, hex, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(w, h, d)
		if shape then
			p.Shape = Enum.PartType[shape]
		end
		p.CFrame = cf
		p.Color = Color3.fromHex(hex)
		table.insert(parts, Gui.partOf(p))
	end
	for _, f in fixed do
		if not f.hidden and (f.w > 1000 or near(s, f.x, f.z, FAR + 200)) then
			block(f.n, math.min(f.w, 2048), f.h, math.min(f.d, 2048), CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.ry or 0, 0) * CFrame.Angles(f.rx or 0, 0, 0), f.c)
		end
	end
	for _, q in spots do
		if near(s, q.x, q.z, FAR) then
			local frame = CFrame.new(q.x, q.y - 0.6, q.z) * CFrame.Angles(0, q.yaw or 0, 0)
			for _, p in q.pieces do
				if not p.who and p.lod ~= "mid" and p.lod ~= "fine" and p.lod ~= "inside" and p.s ~= "Model" then
					local ok, part = pcall(Farmland.makePart, p, frame)
					if ok and part and (part.Transparency < 1 or p.text) then
						table.insert(parts, Gui.partOf(part))
					end
				end
			end
		end
	end
	for _, t in towers do
		if near(s, t[1], t[3], FAR + 200) then
			block("Tower", t[4], t[5], t[6], CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), t[8])
		end
	end
	-- (Stand-ins: the real models' meshes aren't here.)
	for _, q in props do
		if near(s, q.x, q.z, FAR) then
			local n = q.scale or 1
			local cf = CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw, 0)
			if q.name == "tree@1" or q.name == "pine@1" then
				block("Trunk", 1 * n, 8 * n, 1 * n, cf * CFrame.new(0, 4 * n, 0), "#6d4c33")
				block("Crown", 12 * n, 12 * n, 12 * n, cf * CFrame.new(0, 14 * n, 0), "#4f8a45", "Ball")
			elseif q.name == "prop:lamp" then
				block("Lamp", 0.6, 17, 0.6, cf * CFrame.new(0, 8.5, 0), "#3a424c")
			elseif q.name == "car" then
				block("Car", 4.4, 2.2, 9.6, cf * CFrame.new(0, 1.6, 0), "#b9483c")
				block("Cabin", 4, 1.6, 5, cf * CFrame.new(0, 3.4, 0), "#26323d")
			end
		end
	end
	local folder = Instance.new("Folder")
	local m = Build.build(folder, s, k)
	local panel = m.Panel
	local px, h = 20, panel.Size.Y
	local flat = Instance.new("ScreenGui")
	flat.Name = "Face"
	local back = Instance.new("Frame") -- (the panel itself, behind the board's rounded corners)
	back.Size = roblox.UDim2.fromScale(1, 1)
	back.BackgroundColor3 = panel.Color
	back.BorderSizePixel = 0
	back.ZIndex = -1
	back.Parent = flat
	panel.Face.Board:Clone().Parent = flat
	fs.writeFile(`build/ferrysign-{k}-face-gui.json`, serde.encode("json", { nodes = Gui.dump(flat, S.WIDTH * px, h * px), bubbles = {}, size = { S.WIDTH * px, h * px } }))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local p = Gui.partOf(d)
			if d.Name == "Panel" then
				p.transparency = 1
				p.text = nil
				p.decals = { { face = "Front", texture = "face", color = "ffffff", transparency = 0 } }
			end
			table.insert(parts, p)
		end
	end
	-- (From a car in its lane: a little right of the middle.)
	local eye = Vector3.new(s.x - s.dx * 75 - s.dz * 5.5, s.y + 8, s.z - s.dz * 75 + s.dx * 5.5)
	fs.writeFile(`build/ferrysign-{k}.json`, serde.encode("json", { parts = parts, camera = { from = { eye.X, eye.Y, eye.Z }, at = { s.x, s.y + 15, s.z }, fov = 60, far = 2500 } }))
	print(k, #parts)
end
