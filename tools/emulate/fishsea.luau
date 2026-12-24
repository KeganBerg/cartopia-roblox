--!nocheck
-- Seaport Quay's fishing spot (shared/FishingDeck.buildSeaport) on Meridian's west quay, for
-- render.mjs:   lune run tools/emulate/fishsea.luau build/place.rbxl [view] [out.json]
-- view: quay (walking up the quay from the fish market), water (from out on the basin).
-- The quay's own pieces near the spot (shared/Harbour: its coping, rail, bollards, fenders, the
-- hall's columns) are drawn as plain parts here from the same piece list, with a stand-in water.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3, Enum, UDim2 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum, roblox.UDim2

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local view = process.args[2] or "quay"
local out = process.args[3] or "build/shot-fishsea.json"
local RS = emu.game:GetService("ReplicatedStorage")
local Fishing = emu.require(RS.Shared.Fishing)
local Deck = emu.require(RS.Shared.FishingDeck)
local Metro = emu.require(RS.Shared.Metro)
local Harbour = emu.require(RS.Shared.Harbour)

local folder = Instance.new("Folder")
folder.Parent = emu.game.Workspace
local snapper = process.env.SPOT == "snapper"
if snapper then
	Deck.buildSnapper(folder)
else
	Deck.buildSeaport(folder)
	-- The Biggest Catch board, with a week's rows (BOARD=empty for none).
	local face = Deck.buildBoard(folder)
	if face and process.env.BOARD ~= "empty" then
		Deck.drawBoard(face, {
			{ name = "kbergy", fish = "bluefintuna", kg = 182.4 },
			{ name = "ReelQueen_09", fish = "goldencarp", kg = 17.9 },
			{ name = "SuperLongPlayerName123", fish = "monkfish", kg = 12.1 },
			{ name = "Tobi", fish = "seabass", kg = 6.3 },
			{ name = "mia", fish = "perch", kg = 1.2 },
		})
	end
	-- (The renderer draws one label per SurfaceGui: BOARDGUI=path dumps the board's face flat, as
	-- a screen, to check its rows.)
	if face and process.env.BOARDGUI then
		local PPS = 48
		local W, H = Deck.BOARD_W * PPS, Deck.BOARD_H * PPS
		local Players = emu.game:GetService("Players")
		local player = Instance.new("Player")
		Instance.new("PlayerGui").Parent = player
		player.Parent = Players
		local sg = Instance.new("ScreenGui")
		sg.Parent = player.PlayerGui
		local root = Instance.new("Frame")
		root.Size = UDim2.fromOffset(W, H)
		root.BackgroundColor3 = face.Color
		root.Parent = sg
		for _, c in face.Rows:GetChildren() do
			c:Clone().Parent = root
		end
		fs.writeFile(process.env.BOARDGUI, serde.encode("json", { nodes = Gui.dump(sg, W, H), bubbles = {} }))
	end
end

local hu, hv = Metro.harbourBlock()
local FY = Metro.Y - 0.6 -- the block frame's y in the world
local rot = math.atan2(-select(2, Metro.toWorld(1, 0)) + select(2, Metro.toWorld(0, 0)), select(1, Metro.toWorld(1, 0)) - select(1, Metro.toWorld(0, 0)))
local function place(p)
	local x, z = Metro.toWorld(hu + p.u, hv + p.v)
	local part = Instance.new("Part")
	if p.s == "Ball" then
		part.Shape = Enum.PartType.Ball
	elseif p.s == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	end
	part.Size = Vector3.new(p.w, p.h, p.d)
	part.CFrame = CFrame.new(x, FY + p.y, z) * CFrame.Angles(0, rot + (p.ry or 0), 0) * CFrame.Angles(p.rx or 0, 0, p.rz or 0)
	part.Color = Color3.fromHex(p.c or "#999999")
	part.Transparency = p.t or 0
	part.Parent = folder
end
local pieces = {}
if snapper then
	-- Snapper Bay's own pieces (shared/IslandSpots, in its frame; y in the world) and the sea.
	local Spots = emu.require(RS.Shared.IslandSpots)
	local F = Spots.frame("snapperbay")
	local frot = F.yaw
	for _, p in Spots.pieces("snapperbay") do
		if p.u and p.v > 150 and p.v < 270 then
			local x, z = Spots.toWorld(F, p.u, p.v)
			local part = Instance.new("Part")
			if p.s == "Ball" then
				part.Shape = Enum.PartType.Ball
			elseif p.s == "Cylinder" then
				part.Shape = Enum.PartType.Cylinder
			end
			part.Size = Vector3.new(p.w, p.h, p.d)
			part.CFrame = CFrame.new(x, p.y, z) * CFrame.Angles(0, frot + (p.ry or 0), 0) * CFrame.Angles(p.rx or 0, 0, p.rz or 0)
			part.Color = Color3.fromHex(p.c or "#999999")
			part.Transparency = p.t or 0
			part.Parent = folder
		end
	end
	local x, z = Spots.toWorld(F, 0, 200)
	local sea = Instance.new("Part")
	sea.Size = Vector3.new(400, 1, 400)
	sea.CFrame = CFrame.new(x, -0.5, z)
	sea.Color = Color3.fromHex("#2f9bb8")
	sea.Parent = folder
end
if not snapper then
Harbour.build(pieces, function() end, false)
for _, p in Harbour.fixed(false) do
	table.insert(pieces, p)
end
for _, p in pieces do
	if p.u and p.u > -140 and p.u < -20 and p.v > -10 and p.v < 100 and p.w < 200 then
		place(p)
	end
end
-- The quay's top and the water.
place({ u = -97, v = 45, y = Harbour.G - 0.5, w = 84, h = 1, d = 110, c = "#9b9589" })
place({ u = 0, v = 45, y = Harbour.WATER - 0.5, w = 110, h = 1, d = 110, c = "#2f6f96" })
end

local parts = {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
local S = if snapper then Fishing.SNAPPER_SIGN else Fishing.SEAPORT_SIGN
local f = CFrame.new(S.x, S.y, S.z) * CFrame.Angles(0, S.yaw, 0)
local from, at
if view == "board" or view == "boardwide" then
	local B = Fishing.CATCH_BOARD
	local bf = CFrame.new(B.x, B.y, B.z) * CFrame.Angles(0, B.yaw, 0)
	if view == "board" then
		from = (bf * CFrame.new(2, 6.5, -15)).Position
		at = (bf * CFrame.new(0, 6, 0)).Position
	else
		from = (bf * CFrame.new(12, 10, -34)).Position
		at = (bf * CFrame.new(-6, 4, 4)).Position
	end
elseif view == "front" then
	from = (f * CFrame.new(5, 5, -20)).Position
	at = (f * CFrame.new(0, 3, 4)).Position
elseif view == "wide" then
	from = (f * CFrame.new(30, 30, -40)).Position
	at = (f * CFrame.new(0, 0, 20)).Position
elseif view == "water" then
	from = (f * CFrame.new(6, 6, -38)).Position
	at = (f * CFrame.new(0, 3, 0)).Position
else
	from = (f * CFrame.new(-14, 7, 16)).Position
	at = (f * CFrame.new(2, 2.5, -2)).Position
end
fs.writeFile(out, serde.encode("json", { parts = parts, camera = { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = 55 } }))
print(`wrote {out}: {#parts} parts`)
