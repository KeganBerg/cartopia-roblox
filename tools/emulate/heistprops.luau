--!nocheck
-- A heist's props inside a corner bank (server/HeistProps on the bank interior client/Interiors
-- draws): the alarm panel, the drill at the vault, the vault door swung open with the gold, the
-- cash bags, the ceiling beacons. STATE=closed draws the vault shut with the drill running.
--   lune run tools/emulate/heistprops.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/heistprops.json out.png - "$(cat build/heistprops-<view>-cam.json)"
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local Gui = require("./gui")
local roblox0 = require("@lune/roblox")
-- (The vault door's swing tweens a CFrameValue: here it is set open at once below.)
pcall(roblox0.implementProperty, "CFrameValue", "Changed", function()
	return { Connect = function() return { Disconnect = function() end } end }
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local server = game:GetService("ServerScriptService").Server
local Interiors = emu.require(RS.Shared.Interiors)
local InteriorsClient = emu.require(client.Interiors)
local Heists = emu.require(RS.Shared.Heists)
local Props = emu.require(server.HeistProps)
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame

local bank = Heists.banks()[1]
local W = bank.w
local frame = CFrame.new(bank.x, bank.y, bank.z) * CFrame.Angles(0, bank.yaw, 0)
local inside = roblox.Instance.new("Model")
inside.Name = "bank"
local pieces = Interiors.unit("bank", W, bank.seed, nil)
for _, piece in pieces do
	InteriorsClient.make(piece, frame).Parent = inside
end
inside.Parent = game.Workspace
-- (client/Heist hides the bank's own vault door while a crew's props are in.)
for _, d in inside:GetDescendants() do
	if d:IsA("BasePart") and (d.Name == "Vault" or d.Name == "VaultHub" or d.Name == "Spoke") then
		d.Transparency = 1
	end
end
local c = { id = 1, heist = "corner", bank = bank }
-- (The van is a real car model, which the emulator can't load: left out here.)
Props.parkVan = function() end
local built = Props.build(c, game.Workspace, {})
local closed = process.env.STATE == "closed"
if closed then
	Props.setDrill(built, true)
else
	Props.hacked(built)
	Props.setVault(built, "open")
	built.door:PivotTo(built.shut * CFrame.Angles(0, 1.75, 0))
end
Emu.resumeWaits()
for _ = 1, 40 do
	Emu.resumeWaits()
end
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/heistprops.json", serde.encode("json", { parts = parts }))
-- Cameras (bank space: a across, b inward from the front wall, y up from the floor).
local spots = Heists.spots(W, 6)
local function cam(name, a1, y1, b1, a2, y2, b2)
	local f = frame * CFrame.new(a1, y1, b1)
	local t = frame * CFrame.new(a2, y2, b2)
	fs.writeFile(`build/heistprops-{name}-cam.json`, serde.encode("json", { from = { f.X, f.Y, f.Z }, at = { t.X, t.Y, t.Z }, fov = 55, near = 0.2 }))
end
local V = spots.vault
cam("vault", V.a + 3, 6.5, V.b - 13, V.a, 4.5, V.b)
cam("panel", spots.panel.a - 5, 6, spots.panel.b - 7, spots.panel.a, 4.6, spots.panel.b)
cam("hall", 0, 9, 2, V.a, 4, V.b)
print(`ok: {#parts} parts, bank {bank.name} w {W}`)
