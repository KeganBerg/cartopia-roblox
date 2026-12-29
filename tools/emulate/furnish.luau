--!nocheck
-- FURNISH mode (client/HomeFurnish) in a flat, for render.mjs:
--   TIER=apartment SIZE=1280x720 [CAT=lights] [PAINT=1] [SEL=1] [PHOTO=1|2] lune run tools/emulate/furnish.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/furnish.json build/furnish.png build/furnish-gui.json "$(cat build/furnish-cam.json)"
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, Vector3, CFrame = roblox.Instance, roblox.Vector2, roblox.Vector3, roblox.CFrame

-- Buttons keep their own Activated signal, so a press can be fired (as tools/emulate/levelup).
local signals = {}
local function signalFor(inst, name)
	local key = tostring(inst:GetDebugId()) .. name
	local s = signals[key]
	if s then
		return s
	end
	local fns = {}
	s = { fns = fns }
	function s:Connect(fn)
		local c = { Connected = true }
		fns[c] = fn
		function c:Disconnect()
			fns[c] = nil
		end
		return c
	end
	function s:Once(fn)
		return s:Connect(fn)
	end
	function s:Wait() end
	function s:Fire(...)
		for _, fn in table.clone(fns) do
			fn(...)
		end
	end
	signals[key] = s
	return s
end
pcall(roblox.implementProperty, "GuiButton", "Activated", function(inst)
	return signalFor(inst, "Activated")
end)
pcall(roblox.implementMethod, "Instance", "GetDebugId", function(inst)
	local id = inst:GetAttribute("__dbg")
	if not id then
		id = tostring(math.random(1, 1e9))
		inst:SetAttribute("__dbg", id)
	end
	return id
end)
local function signal()
	local s = {}
	function s:Connect()
		return { Connected = true, Disconnect = function() end }
	end
	function s:Once()
		return s:Connect()
	end
	function s:Wait() end
	return s
end
pcall(roblox.implementProperty, "Player", "CharacterRemoving", signal)
pcall(roblox.implementProperty, "UserInputService", "TouchPinch", signal)
pcall(roblox.implementProperty, "Player", "AncestryChanged", signal)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function(ws)
	local out = {}
	for _, d in ws:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and pcall(function()
			return d.Position
		end) then
			table.insert(out, d)
		end
	end
	return out
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local store = emu.require(SH.Game.store)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")

local W, H = 1280, 720
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "^(%d+)x(%d+)$")
	W, H = tonumber(w), tonumber(h)
end
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam

local tier = process.env.TIER or "apartment"
local Homes = emu.require(SH.Homes)
local HT = emu.require(SH.HomeTowers)
local HS = emu.require(SH.HomeStreet)
local HR = emu.require(SH.HomeRooms)
local HFur = emu.require(SH.HomeFurniture)
local HV = emu.require(client.HomeView)
local f, flat, st
if Homes.TIERS[tier].street then
	local e = HS.flats(tier)[1]
	f, flat = e.f, e.flat
	st = { f = e.f }
else
	local towers = HT.list(emu.require(SH.Metro), emu.require(SH.Downtown), emu.require(SH.Landscape))
	local r = HT.flats(towers, tier)[1]
	f, flat = r.f, r.flat
	st = HT.storey(f)
end
HV.mine = function()
	return flat.id
end
HV.flat = function()
	return f, flat
end
HV.focus = function() end
-- (The show car on a Car Stand picture needs real car models.)
emu.require(client.HomeShowCar).dress = function() end
local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
-- You, standing in the middle of it.
local ch = Instance.new("Model")
ch.Name = "You"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
local a, b = HT.toFloor(flat, 0, flat.d / 2)
hrp.CFrame = CFrame.new(frame * Vector3.new(a, 3, b))
hrp.Position = frame * Vector3.new(a, 3, b)
hrp.Parent = ch
ch.PrimaryPart = hrp
ch.Parent = game.Workspace
player.Character = ch

-- The flat and its starter set, drawn as HomeView would.
local lay = table.clone(Homes.starterFor(tier))
local list = if Homes.TIERS[tier].street then HR.flat(st, flat, true) else HR.inside(st)
local folder = Instance.new("Model")
folder.Name = "HomeView"
folder.Parent = game.Workspace
for k, p in lay do
	local it = Homes.item(p.i)
	local ka, kb = HT.toFloor(flat, p.x, p.z)
	local kit = HR.kit(list, ka, kb, flat.yaw + p.r * math.pi / 2, 1)
	HFur.draw(kit, it, if it.tint then Homes.PAINT[p.c] else nil)
end
-- (PHOTO: the ride photo and the gold canary hung on the wall nearest the middle; 2 looks at them from the room.)
local hung = nil
for i, id in if process.env.PHOTO then { "ride-photo", "gold-canary" } else {} do
	local HW = emu.require(SH.HomeWalls)
	local it = Homes.item(id)
	local x, z, r = HW.on(HT.plan(flat, if flat.street then nil else st), flat, st).nearest(lay, it, (tonumber(process.env.PX) or 0) + (i - 1) * 7, tonumber(process.env.PZ) or flat.d / 2)
	local p = { i = it.id, x = x, z = z, r = r, c = 1 }
	HV.furnish(list, flat, { p }, st)
	table.insert(lay, p)
	local nx, nz = HW.facing(r)
	local ea, eb = HT.toFloor(flat, x + nx * 13 + nz * 4, z + nz * 13 + nx * 4)
	local ta, tb = HT.toFloor(flat, x, z)
	hung = hung or { frame * Vector3.new(ea, 6.4, eb), frame * Vector3.new(ta, 5.4, tb) }
	print("hung", x, z, r)
end
local make = emu.require(client.Interiors).make
for _, piece in list do
	if piece.t ~= 1 then
		local part = make(piece, frame)
		part.Parent = folder
		-- (Lune has no Position until it's set.)
		for _, d in part:GetDescendants() do
			if d:IsA("BasePart") then
				d.Position = d.CFrame.Position
				d.LocalTransparencyModifier = 0
			end
		end
		if part:IsA("BasePart") then
			part.Position = part.CFrame.Position
			part.LocalTransparencyModifier = 0
		end
	end
end

local Panel = emu.require(client.Panels.Homes)
Panel.ask = function(op)
	if op == "state" then
		return { layout = lay, spare = { sofa = 1, ["floor-lamp"] = 2, ["ride-photo"] = 1, ["gold-canary"] = 1 }, items = { ["ride-photo"] = 1, ["gold-canary"] = 1 }, tier = tier, look = { w = 4, f = 2 } }
	end
	return nil, "preview"
end
store.useGame.setState({ coins = 48250, bucks = 145, level = 12 })
local HF = emu.require(client.HomeFurnish)
HF.go()
Emu.resumeWaits()
local fg = player.PlayerGui:FindFirstChild("Furnish")
assert(fg, "FURNISH didn't open")
local function press(name)
	local n = fg:FindFirstChild(name, true)
	local btn = n and (if n:IsA("GuiButton") then n else n:FindFirstChildWhichIsA("GuiButton", true))
	assert(btn, "no button " .. name)
	pcall(function()
		btn.Activated:Fire()
	end)
	Emu.resumeWaits()
end
if process.env.CAT then
	press(process.env.CAT)
end
if process.env.ROOM then
	press("ROOM")
end
if process.env.PAINT then
	press("PAINT")
end
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and (select(2, pcall(function()
		return d.LocalTransparencyModifier
	end)) or 0) ~= 1 and d.Name ~= "HumanoidRootPart" then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/furnish.json", serde.encode("json", { parts = parts }))
fs.writeFile("build/furnish-gui.json", serde.encode("json", { nodes = Gui.dump(fg, W, H), bubbles = {} }))
local cf = game.Workspace.CurrentCamera.CFrame
local at = cf.Position + cf.LookVector * 50
if hung and process.env.PHOTO == "2" then
	cf, at = CFrame.new(hung[1]), hung[2]
end
fs.writeFile("build/furnish-cam.json", serde.encode("json", { from = { cf.Position.X, cf.Position.Y, cf.Position.Z }, at = { at.X, at.Y, at.Z }, fov = game.Workspace.CurrentCamera.FieldOfView }))
print("ok", #parts)
