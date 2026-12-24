--!nocheck
-- The Lakeside fishing deck (shared/FishingDeck) on the lake bridge, for render.mjs:
--   lune run tools/emulate/fishdeck.luau build/place.rbxl [view] [out.json]
-- view: wide (from over the lake), deck (standing on the deck by Old Pete), road (the sign from the
-- bridge's walkway), under (the piles from the water). WINTER=1 builds it frozen (ice holes).
-- The bridge's road, walkway and red rail (with its opening) and the lake are stand-ins drawn here
-- the way server/Landscape builds them; Old Pete is client/QuestFolk's figure.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local view = process.args[2] or "wide"
local out = process.args[3] or "build/shot-fishdeck.json"
local RS = emu.game:GetService("ReplicatedStorage")
local Fishing = emu.require(RS.Shared.Fishing)
local Deck = emu.require(RS.Shared.FishingDeck)
local Land = emu.require(RS.Shared.Landscape)
local winter = process.env.WINTER ~= nil

local folder = Instance.new("Folder")
folder.Parent = emu.game.Workspace
Deck.build(folder, if winter then "winter" else "summer")

local D = Fishing.DECK
local b = Land.BRIDGE
local top = D.top
local function part(size, at, hex, mat)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = at
	p.Color = Color3.fromHex(hex)
	if mat then
		p.Material = mat
	end
	p.Parent = folder
	return p
end
local Z0, Z1 = D.z - 140, D.z + 140
local mid = (Z0 + Z1) / 2
part(Vector3.new(Land.ROAD_HALF * 2, 2, Z1 - Z0), CFrame.new(b.x, top - 1, mid), "#8a9097")
for _, side in { -1, 1 } do
	part(Vector3.new(4, 2, Z1 - Z0), CFrame.new(b.x + side * (Land.ROAD_HALF + 2), top - 1, mid), "#d6d2c8")
	local railX = b.x + side * (Land.ROAD_HALF + 4.5)
	local runs = { { Z0, Z1 } }
	if side == -1 then
		runs = { { Z0, D.z - D.gap / 2 }, { D.z + D.gap / 2, Z1 } }
	end
	for _, r in runs do
		part(Vector3.new(1, 1, r[2] - r[1]), CFrame.new(railX, top + 4, (r[1] + r[2]) / 2), "#c62828")
		part(Vector3.new(1, 0.6, r[2] - r[1]), CFrame.new(railX, top + 2, (r[1] + r[2]) / 2), "#c62828")
	end
	local z = b.z0 + 8
	while z < b.z1 do
		if z > Z0 and z < Z1 then
			part(Vector3.new(1, 4.5, 1), CFrame.new(railX, top + 2.25, z), "#c62828")
		end
		z += 48
	end
end
local water = part(Vector3.new(600, 1, 600), CFrame.new(b.x - 100, Fishing.WATER_Y - 0.5, D.z), if winter then "#dcecf7" else "#2f7aa6")
-- Old Pete.
local ok, err = pcall(function()
	local QuestFolk = emu.require(emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client.QuestFolk)
	local P = Fishing.PETE
	local fig = QuestFolk.build("pete", Fishing.PETE_LOOK, CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0), folder)
	QuestFolk.setHold(fig, "rod")
	QuestFolk.update(fig, 0, nil)
end)
if not ok then
	print("no Old Pete: " .. tostring(err))
end

local parts = {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
local at, from
local c = Vector3.new(D.x - D.out / 2, top, D.z)
if view == "deck" then
	from = Vector3.new(D.x - 2, top + 6, D.z + 16)
	at = Vector3.new(D.x - D.out + 2, top + 1, D.z - 2)
elseif view == "pete" then
	local P = Fishing.PETE
	local f = CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0)
	from = (f * CFrame.new(-7, 6, 13)).Position
	at = (f * CFrame.new(0, 5, 1.5)).Position
elseif view == "road" then
	from = Vector3.new(b.x + 6, top + 6, D.z + 26)
	at = Vector3.new(D.x, top + 5, D.z)
elseif view == "under" then
	from = Vector3.new(D.x - 40, Fishing.WATER_Y + 3, D.z + 22)
	at = Vector3.new(D.x - 8, top - 3, D.z)
else
	from = c + Vector3.new(-42, 26, 34)
	at = c + Vector3.new(4, -1, 0)
end
fs.writeFile(out, serde.encode("json", { parts = parts, camera = { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = 50 } }))
print(`wrote {out}: {#parts} parts`)
