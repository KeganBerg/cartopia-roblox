--!nocheck
-- This week's BIGGEST SCORE board on The Hideout's wall (server/HeistProps board + drawBoard) in
-- 3D over the Reserve's block (build/areas/reserve.json, from tools/check/assetfit.mjs), and its
-- rows as a flat picture, laid back on the board's face for the 3D picture:
--   lune run tools/emulate/heistboard.luau build/place.rbxl
--   node tools/emulate/heistboard.mjs <web> out.png      (FONTS / GUI_FONTS as for render.mjs)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Re = emu.require(RS.Shared.Reserve)
local Props = emu.require(game:GetService("ServerScriptService").Server.HeistProps)
local Instance, UDim2, Vector2 = roblox.Instance, roblox.UDim2, roblox.Vector2

local area = serde.decode("json", fs.readFile("build/areas/reserve.json"))
local face = Props.board(game.Workspace)
local rows = {
	{ name = "Kegan", coins = 33600, crew = 4 },
	{ name = "SamTheSafe", coins = 16800, crew = 2 },
	{ name = "Jo", coins = 4000, crew = 1 },
	{ name = "NightOwl", coins = 3200, crew = 3 },
	{ name = "Pip", coins = 1200, crew = 2 },
}
Props.drawBoard(face, rows)
local parts = area.parts
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local q = Gui.partOf(d)
		if d == face then
			-- Its rows (drawn flat below, laid on its face by tools/emulate/heistboard.mjs).
			q.picture = { image = "rows", face = "Front" }
			q.text = nil
		end
		table.insert(parts, q)
	end
end
fs.writeFile("build/heistboard.json", serde.encode("json", { parts = parts }))
local B = Props.BOARD
local a = Re.GARAGE.a1 - 1.2
local x1, z1 = Re.toWorld(a - 16, B.l + 3)
local x2, z2 = Re.toWorld(a, B.l)
fs.writeFile("build/heistboard-cam.json", serde.encode("json", { from = { x1, Re.worldY(Re.G + 7), z1 }, at = { x2, Re.worldY(Re.G + B.y + 0.6), z2 }, fov = 55, near = 0.2 }))
-- The rows, flat: the SurfaceGui's contents in a frame its canvas size, on a screen.
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
local gui = Instance.new("ScreenGui")
gui.Parent = player.PlayerGui
local sg = face:FindFirstChild("Rows")
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(sg.CanvasSize.X, sg.CanvasSize.Y)
frame.Position = UDim2.fromOffset(40, 40)
frame.BackgroundColor3 = face.Color
frame.Parent = gui
for _, ch in sg:GetChildren() do
	ch.Parent = frame
end
fs.writeFile("build/heistboard-rows-gui.json", serde.encode("json", { nodes = Gui.dump(gui, 600, 376), bubbles = {} }))
print("ok")
