--!nocheck
-- A gallery of client/SignKit: every drawn icon, a cabinet, a round cabinet, a blade, channel
-- letters and a menu board, on a wall, for render.mjs:
--
--   lune run tools/emulate/signkit.luau build/place.rbxl
--   FONTS=~/fonts node tools/emulate/render.mjs <web> build/signkit.json out.png - "$(cat build/signkit-cam.json)"

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum

local emu = Emu.load(require("@lune/process").args[1] or "build/place.rbxl")
local game = emu.game
local S = emu.require(game.StarterPlayer.StarterPlayerScripts.Client.SignKit)
local m = Instance.new("Model")
m.Parent = game.Workspace
local function C(h)
	return Color3.fromHex(h)
end
-- The wall: faces -z (toward the camera at -z).
local wall = Instance.new("Part")
wall.Anchored = true
wall.Size = Vector3.new(60, 30, 1)
wall.CFrame = CFrame.new(0, 15, 1)
wall.Color = C("#d9d4ca")
wall.Parent = m
local face = CFrame.new()
local kinds = { "ball", "dog", "pizza", "fries", "popcorn", "nachos", "cone", "cup", "jersey", "ticket", "man", "woman", "both", "arrow" }
for i, k in kinds do
	local x = -26 + (i - 1) * 4
	S.icon(m, CFrame.new(x, 26, 0) * face, 3, k)
end
S.cabinet(m, CFrame.new(-14, 19, 0) * face, 22, 3.2, { text = "SLAM DOGS", font = S.FONTS.bangers, tc = C("#ffd166"), ts = C("#3a0a0a"), face = C("#d62828"), can = C("#ffd166"), icon = "dog", glow = C("#fff2cc") })
S.cabinet(m, CFrame.new(14, 19, 0) * face, 22, 3.2, { text = "FAST BREAK PIZZA", font = S.FONTS.lucky, tc = Color3.new(1, 1, 1), ts = C("#0d3b35"), face = C("#2a9d8f"), can = C("#e9c46a"), icon = "pizza", round = true, sub = "slices hot from the oven", glow = C("#fff2cc") })
S.letters(m, CFrame.new(-10, 12, 0) * face, 26, 4, "MERIDIAN ARENA", { tc = Color3.new(1, 1, 1), ts = C("#ff7a00"), side = C("#b34700"), raceway = C("#14213d") })
S.menu(m, CFrame.new(14, 12, 0) * face, 12, 5, "SLAM DOGS", { "Classic Dog", "Chili Dog", "Cheese Dog", "Soda" }, { band = C("#d62828"), tag = C("#ffd166"), font = S.FONTS.bangers })
S.blade(m, CFrame.new(-20, 4, -3) * CFrame.Angles(0, math.pi / 2, 0) * face, 6, 2.4, 1, { text = "TICKETS", face = C("#ff7a00"), can = C("#14213d"), tc = Color3.new(1, 1, 1), ts = C("#14213d"), iconL = "ticket" })
S.cabinet(m, CFrame.new(6, 4, 0) * face, 12, 3, { text = "RESTROOMS", face = C("#1d3557"), can = C("#cfd6dc"), tc = Color3.new(1, 1, 1), ts = C("#0b1726"), iconL = "man", iconR = "woman", font = S.FONTS.gotham })
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency < 1 or d:FindFirstChildOfClass("SurfaceGui")) then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/signkit.json", serde.encode("json", { parts = parts }))
fs.writeFile("build/signkit-cam.json", serde.encode("json", { from = { 0, 15, -46 }, at = { 0, 15, 0 }, fov = 50, far = 800 }))
print(`signkit: {#parts} parts`)
