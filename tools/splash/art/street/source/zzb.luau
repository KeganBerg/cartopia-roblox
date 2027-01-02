--!nocheck
local fs = require("@lune/fs") local serde = require("@lune/serde") local process = require("@lune/process")
local Emu = require("./roblox") local Gui = require("./gui")
local emu = Emu.load("build/place.rbxl") local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu) pcall(Builder.loadMeshes, 1) Builder.previewMeshes = true
for _, m in game:GetService("ServerScriptService").Server.Levels:GetChildren() do pcall(function() Builder.addModels(emu.require(m)) end) end
local out = {}
for _, id in string.split(process.args[1], ",") do
	local ok, m = pcall(Builder.build, id)
	if ok and m then local list = {}
		for _, d in m:GetDescendants() do if d:IsA("BasePart") and d.Transparency < 1 then table.insert(list, Gui.partOf(d)) end end
		out[id] = list print(id, #list) else print("FAIL", id, m) end
end
fs.writeFile(process.args[2], serde.encode("json", out))
