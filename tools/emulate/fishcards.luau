--!nocheck
-- Every fish (shared/FishModels) side by side, for render.mjs: a close look at their detail.
--   rojo build -o build/place.rbxl && lune run tools/emulate/fishcards.luau build/place.rbxl [spot|junk|all] [out.json]
-- writes the parts and a camera (out.json's "camera"). SIDE=1 looks from the side, TOP=1 from above.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local which = process.args[2] or "lake"
local out = process.args[3] or "build/shot-fish.json"
local emu = Emu.load(place)
local RS = emu.game:GetService("ReplicatedStorage")
local Fishing = emu.require(RS.Shared.Fishing)
local FishModels = emu.require(RS.Shared.FishModels)

local list = {}
if which == "junk" then
	list = Fishing.JUNK
elseif which == "all" then
	for _, f in Fishing.FISH do
		table.insert(list, f)
	end
else
	list = Fishing.fishAt(which)
end
local folder = Instance.new("Folder")
folder.Parent = emu.game.Workspace
local cols = if #list > 6 then 6 else 3
local GAP_X, GAP_Y = 6.5, 3.6
for i, f in list do
	local c, r = (i - 1) % cols, (i - 1) // cols
	-- Head to the right (+X): the model faces -Z, so turn it.
	local cf = CFrame.new(c * GAP_X, -r * GAP_Y, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, 0)
	if process.env.ROD then
		FishModels.rod(Fishing.RODS[((i - 1) % #Fishing.RODS) + 1].id, CFrame.new(c * 3, 0, 0) * CFrame.Angles(0, 0, -0.2), folder)
	else
		FishModels.fish(f.id, cf, folder, 1)
	end
end
if process.env.ROD then
	FishModels.bobber(CFrame.new(-3, 2, 0), folder, 2)
end
local parts = {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(parts, Gui.partOf(d))
	end
end
local rows = math.ceil(#list / cols)
local mid = Vector3.new((cols - 1) * GAP_X / 2, -(rows - 1) * GAP_Y / 2, 0)
local dist = math.max(cols * GAP_X, rows * GAP_Y * 1.6) * 1.05
local from = mid + Vector3.new(0, dist * 0.18, dist)
if process.env.SIDE then
	from = mid + Vector3.new(0, 0, dist)
elseif process.env.TOP then
	from = mid + Vector3.new(0, dist, 0.01)
elseif process.env.ROD then
	mid = Vector3.new(4.5, 3.5, 0)
	from = mid + Vector3.new(2, 2, 14)
end
fs.writeFile(out, serde.encode("json", { parts = parts, camera = { from = { from.X, from.Y, from.Z }, at = { mid.X, mid.Y, mid.Z }, fov = 40 } }))
print(`wrote {out}: {#parts} parts for {#list} fish`)
