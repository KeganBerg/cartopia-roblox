--!nocheck
-- The Meridian Reserve heist in 3D (client/ReserveHeist): the guards on their rounds with their sight
-- cones, the sweeping cameras, the roll-up door up, the vault door swung open and the sirens, over
-- the Reserve itself (build/areas/reserve.json, from tools/check/assetfit.mjs), `T` seconds into a
-- heist. STATE=quiet (default: hacked, vault shut, cameras watching), looped, open, alarm.
--   lune run tools/emulate/reserveheist.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/reserveheist.json out.png - "$(cat build/reserveheist-<view>-cam.json)"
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
local RH = emu.require(client.ReserveHeist)
local Re = emu.require(RS.Shared.Reserve)
local Instance, CFrame, Vector3, Color3, Enum = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum

local area = serde.decode("json", fs.readFile("build/areas/reserve.json"))
local MOVING = { Rollup = true, Siren = true, VaultDoor = true, VaultRim = true, VaultFace = true, VaultHub = true, VaultSpoke = true, VaultWheel = true, VaultBolt = true, VaultDial = true, VaultBack = true }
local bank = Instance.new("Model")
bank.Name = "MeridianReserve"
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
		q.Parent = bank
	else
		table.insert(kept, p)
	end
end
bank.Parent = game.Workspace
local state = process.env.STATE or "quiet"
local now = 1.8e9
local T = tonumber(process.env.T or "") or 7
local s = { t0 = now - T, hacked = true, vault = if state == "open" or state == "alarm" then "open" else "closed", alarm = state == "alarm", loop = if state == "looped" then now + 30 else 0 }
local scene = RH.scene(game.Workspace)
scene.update(s, now)
RH.building(bank, s, if s.vault == "open" then RH.swing(10) else 0, true, {})
-- The server's props for the heist (server/HeistProps): the drill set up at the vault door (or the
-- bags on the vault floor once it's open), the job spots. (The van's car model can't load here.)
do
	local roblox0 = require("@lune/roblox")
	pcall(roblox0.implementProperty, "CFrameValue", "Changed", function()
		return { Connect = function() return { Disconnect = function() end } end }
	end)
	local Heists = emu.require(RS.Shared.Heists)
	local Props = emu.require(game:GetService("ServerScriptService").Server.HeistProps)
	Props.parkVan = function() end
	local built = Props.build({ id = 1, heist = "reserve", bank = Heists.reserveSite() }, game.Workspace, {})
	Props.hacked(built)
	if s.vault == "open" then
		Props.setVault(built, "open")
	else
		Props.setDrill(built, true)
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
fs.writeFile("build/reserveheist.json", serde.encode("json", { parts = parts }))
local P = Re.P
local function cam(name, a1, y1, l1, a2, y2, l2, fov)
	local f = Vector3.new(Re.toWorld(a1, l1))
	local x1, z1 = Re.toWorld(a1, l1)
	local x2, z2 = Re.toWorld(a2, l2)
	fs.writeFile(`build/reserveheist-{name}-cam.json`, serde.encode("json", { from = { x1, Re.worldY(y1), z1 }, at = { x2, Re.worldY(y2), z2 }, fov = fov or 60, near = 0.2 }))
	return f
end
-- (Through the roof: the back rooms from above, the guards and their cones.)
cam("above", 10, P + 70, -60, 10, P, -18, 60)
cam("bay", 30, P + 9, -42, 22, P + 2, -14, 65)
do
	-- (In front of the bay's guard, wherever he is at T.)
	local Heists = emu.require(RS.Shared.Heists)
	local ga, gl, face = Heists.guardAt(Heists.GUARDS[1], T)
	cam("guard", ga + math.cos(face) * 7 + 1.5, P + 5, gl + math.sin(face) * 7, ga, P + 3.2, gl, 55)
end
cam("vault", 2, P + 9, 12, -16, P + 6, -7, 65)
cam("drill", -6, P + 7, 8, -14, P + 4.5, -2, 60)
cam("bags", -8, P + 9, -10, -18, P + 1, -18, 65)
cam("back", -10, P + 8, 6, -21, P + 7, -2, 65)
cam("camera", 33, P + 14, -37, 38.4, P + 12.5, -42, 55)
print(`ok: {#parts} parts, state {state}, t {T}`)
