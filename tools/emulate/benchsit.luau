--!nocheck
-- People on the town's park bench, as the game stands and seats them (for tools/emulate/render.mjs).
--
--   lune run tools/emulate/benchsit.luau build/place.rbxl build/bench.json [OLD=1: as high as the web's]
--
-- Prints how far each seated person's soles are off the ground (studs).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local OLD = process.env.OLD == "1"
local VIEW = process.env.VIEW or "front"
local emu = Emu.load(process.args[1])
local game = emu.game
require("./faces")(emu)
local Shared = game:GetService("ReplicatedStorage").Shared
local TownLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TownLife)
local Builder = emu.require(Shared.Models.Builder)
local LowBench = emu.require(Shared.LowBench)
local Gui = require("./gui")
Builder.previewMeshes = true
local folder = Instance.new("Folder")
folder.Parent = game.Workspace
local bench = Builder.build("bench@1")
if OLD then
	LowBench.set(bench, LowBench.LOW)
end
bench.Parent = folder
for i, l in { { "human", "jacket", "short", false, nil }, { "blocky", "tee", "curly", false, nil }, { "human", "tee", "ponytail", true, "dress" } } do
	local p = TownLife._person(`p{i * 7919}`, "1", { 0, 0 })
	p.look.body, p.look.top, p.look.hair, p.look.woman, p.look.skirt = l[1], l[2], l[3], l[4], l[5]
	p.type, p.state, p.sit, p.heading = "walker", "linger", true, math.pi
	p.pos = { (i - 2) * 0.27, 0.06 }
	p.dest = { kind = "park", key = "x", def = if OLD then "busstop" else "bench" }
	p.fig = TownLife._figure(p, folder)
	local list, cfs, low = {}, {}, math.huge
	TownLife._draw(Vector3.zero, p, 1.3, nil, list, cfs)
	for j, x in list do
		x.CFrame = cfs[j]
		if x.Transparency < 1 and cfs[j].Position.Y > -50 then
			local r, s = cfs[j], x.Size
			low = math.min(low, r.Position.Y - (math.abs(r.RightVector.Y) * s.X + math.abs(r.UpVector.Y) * s.Y + math.abs(r.LookVector.Y) * s.Z) / 2)
		end
	end
	print(string.format("%s: soles %.2f studs up", l[1], low))
end
local ground = Instance.new("Part")
ground.Size = Vector3.new(60, 1, 60)
ground.CFrame = CFrame.new(0, -0.5, 0)
ground.Color = roblox.Color3.fromRGB(120, 170, 95)
ground.Parent = folder
local parts = {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and d.CFrame.Position.Y > -50 then
		table.insert(parts, Gui.partOf(d))
	end
end
local eye = if VIEW == "side" then { -14, 4, -3 } else { -5, 6, -15 }
fs.writeFile(process.args[2], serde.encode("json", { parts = parts, camera = { from = eye, at = { 1, 2.2, 0 }, fov = 40, near = 1 } }))
