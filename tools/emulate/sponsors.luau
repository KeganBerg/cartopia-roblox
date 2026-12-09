--!nocheck
-- Lays out every sponsor board's logo (client/TrialScenery.logo) on one sheet, two across, for
-- tools/emulate/render.mjs:
--
--   lune run tools/emulate/sponsors.luau build/place.rbxl
--   SIZE=1960x900 node tools/emulate/render.mjs <web> build/empty.json out.png build/sponsors-gui.json
--
-- writes build/sponsors-gui.json and build/empty.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, UDim2 = roblox.Instance, roblox.UDim2

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local TrialScenery = emu.require(Client.TrialScenery)

local W, H = 1960, 900
local sheet = Instance.new("ScreenGui")
for i, s in TrialScenery.SPONSORS do
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(((i - 1) % 2) * 980 + 10, math.floor((i - 1) / 2) * 300 + 10)
	holder.Size = UDim2.fromOffset(960, 280)
	holder.Parent = sheet
	-- The logo builds into a SurfaceGui; lay its frame out in the holder instead.
	local g = Instance.new("SurfaceGui")
	TrialScenery.logo(g, s)
	for _, c in g:GetChildren() do
		c.Parent = holder
	end
end
fs.writeFile("build/sponsors-gui.json", serde.encode("json", { nodes = Gui.dump(sheet, W, H), bubbles = {} }))
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))
print("sponsors written")
