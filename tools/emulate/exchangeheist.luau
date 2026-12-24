--!nocheck
-- The Diamond Exchange heist in 3D (client/ExchangeHeist): the laser hall's beams where they are `T`
-- seconds into a heist, the dock's roll-up door up, the cage's gate lifted and the key lamps green
-- once open, the sirens, and the server's props (the key prompts' spots, the bags in the cage), over
-- the Exchange itself (build/areas/exchange.json, from tools/check/assetfit.mjs).
-- STATE=quiet (default: hacked, cage shut), open, alarm.
--   lune run tools/emulate/exchangeheist.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/exchangeheist.json out.png - "$(cat build/exchangeheist-<view>-cam.json)"
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local EH = emu.require(client.ExchangeHeist)
local Ex = emu.require(RS.Shared.Exchange)
local Instance, CFrame, Vector3, Color3, Enum = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum

local area = serde.decode("json", fs.readFile("build/areas/exchange.json"))
local MOVING = { Rollup = true, Siren = true, VaultGate = true, KeyLamp = true }
local model = Instance.new("Model")
model.Name = "DiamondExchange"
local kept = {}
for _, p in area.parts do
	local n = string.match(p.name or "", "%.([%w_]+)#") or ""
	if MOVING[n] then
		local q = Instance.new("Part")
		q.Name = n
		if p.shape == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.shape == "Ball" then
			q.Shape = Enum.PartType.Ball
		end
		q.Size = Vector3.new(p.size[1], p.size[2], p.size[3])
		q.CFrame = CFrame.new(table.unpack(p.cf))
		q.Color = Color3.fromHex(p.color)
		pcall(function() q.Material = Enum.Material[p.material] end)
		q.Transparency = p.transparency or 0
		q.Parent = model
	else
		table.insert(kept, p)
	end
end
model.Parent = game.Workspace
local state = process.env.STATE or "quiet"
local now = 1.8e9
local T = tonumber(process.env.T or "") or 1
local s = { t0 = now - T, hacked = true, vault = if state == "open" or state == "alarm" then "open" else "closed", alarm = state == "alarm" }
local scene = EH.scene(game.Workspace)
scene.update(s, now)
EH.building(model, s, if s.vault == "open" then EH.lift(10) else 0, true, {})
do
	pcall(roblox.implementProperty, "CFrameValue", "Changed", function()
		return { Connect = function() return { Disconnect = function() end } end }
	end)
	local Heists = emu.require(RS.Shared.Heists)
	local Props = emu.require(game:GetService("ServerScriptService").Server.HeistProps)
	Props.parkVan = function() end
	local built = Props.build({ id = 1, heist = "diamond", bank = Heists.exchangeSite() }, game.Workspace, {})
	Props.hacked(built)
	if s.vault == "open" then
		Props.setVault(built, "open")
	end
	for _ = 1, 40 do
		Emu.resumeWaits()
	end
end
local parts = kept
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and not (d.Name == "Rollup" and s.hacked) then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/exchangeheist.json", serde.encode("json", { parts = parts }))
local P = Ex.P
local function cam(name, a1, y1, l1, a2, y2, l2, fov)
	local x1, z1 = Ex.toWorld(a1, l1)
	local x2, z2 = Ex.toWorld(a2, l2)
	fs.writeFile(`build/exchangeheist-{name}-cam.json`, serde.encode("json", { from = { x1, Ex.STREET_Y + y1, z1 }, at = { x2, Ex.STREET_Y + y2, z2 }, fov = fov or 60, near = 0.2 }))
end
cam("hall", 27, P + 7, -16, 0, P + 1.5, -40, 65)
cam("hall2", -12, P + 6, -44, 14, P + 1.5, -22, 65)
cam("keys", -38, P + 8, -46, -38, P + 4, -13, 70)
cam("cage", -38, P + 8, -16, -38, P + 2, -42, 70)
cam("dock", 46, P + 10, -80, 46, P + 4, -52, 60)
print(`ok: {#parts} parts, state {state}, t {T}`)
