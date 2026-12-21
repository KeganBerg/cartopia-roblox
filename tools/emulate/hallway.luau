--!nocheck
-- A tower storey's corridors and lift hall (shared/HomeRooms shell + inside), for render.mjs:
--   TIER=apartment lune run tools/emulate/hallway.luau build/place.rbxl
--   writes build/hallway.json and build/hallway-cams.json (named eye-level views; render each).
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
local towers = HT.list(emu.require(SH.Metro), emu.require(SH.Downtown), emu.require(SH.Landscape))
local r = HT.flats(towers, tier)[1]
f, flat = r.f, r.flat
st = HT.storey(f)
local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
local list = HR.shell(st, "#8d8f94")
for _, p in HR.inside(st) do
	table.insert(list, p)
end
-- PLAN=1: the first flat lived in (its own walls, built-ins and starter set), ceilings left out,
-- for a look down into it (view "plan", "room").
local HFur = emu.require(SH.HomeFurniture)
if process.env.PLAN then
	local fl = st.flats[1]
	for _, p in HR.flat(st, fl, true) do
		table.insert(list, p)
	end
	local set = table.clone(Homes.starterFor(tier))
	if process.env.CASE then
		-- (A Trophy Case against the left wall, for a close look: view "case".)
		table.insert(set, { i = "trophy-case", x = -fl.w / 2 + 1.2, z = 6, r = 1, c = 1 })
	end
	for _, p in set do
		local it = Homes.item(p.i)
		local ka, kb = HT.toFloor(fl, p.x, p.z)
		HFur.draw(HR.kit(list, ka, kb, fl.yaw + p.r * math.pi / 2, 1), it, if it.tint then Homes.PAINT[p.c] else nil)
	end
	for i = #list, 1, -1 do
		if string.find(list[i].n, "Ceiling") or list[i].n == "Slab" then
			table.remove(list, i)
		end
	end
end
local make = emu.require(client.Interiors).make
local folder = Instance.new("Model")
folder.Parent = game.Workspace
for _, piece in list do
	if piece.t ~= 1 then
		local part = make(piece, frame)
		part.Parent = folder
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
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/hallway.json", serde.encode("json", { parts = parts }))
-- Eye-level views in the storey's row frame (u along the rows, v across).
local T, span, hall = st.T, st.span, HT.HALL
local inner = T / 2 - HT.SHAPES[tier].d - 1
local outer = inner - HT.corridor(T, HT.SHAPES[tier].d)
local mid = (inner + outer) / 2
local function at(u, y, v)
	local a, b = HT.turn(u, v, st.turn)
	local p = frame * Vector3.new(a, y, b)
	return { p.X, p.Y, p.Z }
end
local cams = {
	down = { from = at(hall - 4, 5.2, mid), at = at(span, 4.5, mid), fov = 70 },
	back = { from = at(span - 4, 5.2, mid), at = at(0, 4.5, mid), fov = 70 },
	hall = { from = at(0, 5.2, -outer + 4), at = at(hall + 6, 4.5, mid), fov = 70 },
	door = { from = at(st.flats[1].u - 6, 5.2, outer + 1.5), at = at(st.flats[1].u + 2, 4.5, inner), fov = 70 },
	portal = { from = at(hall + 9, 5.2, mid + 2), at = at(0, 5, outer - 8), fov = 70 },
	plan = (function()
		local fl = st.flats[1]
		local ca, cb = HT.toFloor(fl, 0, fl.d / 2)
		local ea, eb = HT.toFloor(fl, 0, -fl.d * 0.55)
		local c, e = frame * Vector3.new(ca, 0, cb), frame * Vector3.new(ea, fl.w * 0.95, eb)
		return { from = { e.X, e.Y, e.Z }, at = { c.X, c.Y, c.Z }, fov = 60 }
	end)(),
	room = (function()
		local fl = st.flats[1]
		local ca, cb = HT.toFloor(fl, -fl.w * 0.1, fl.d * 0.6)
		local ea, eb = HT.toFloor(fl, fl.w * 0.42, 2)
		local c, e = frame * Vector3.new(ca, 3, cb), frame * Vector3.new(ea, 6, eb)
		return { from = { e.X, e.Y, e.Z }, at = { c.X, c.Y, c.Z }, fov = 75 }
	end)(),
	case = (function()
		local fl = st.flats[1]
		local ca, cb = HT.toFloor(fl, -fl.w / 2 + 1.2, 6)
		local ea, eb = HT.toFloor(fl, -fl.w / 2 + 8, 4)
		local c, e = frame * Vector3.new(ca, 3.4, cb), frame * Vector3.new(ea, 5, eb)
		return { from = { e.X, e.Y, e.Z }, at = { c.X, c.Y, c.Z }, fov = 50 }
	end)(),
	behind = { from = at(hall + 2, 9.2, mid), at = at(hall + 16, 3.5, mid), fov = 70 },
}
print("T", T, "span", span, "inner", inner, "outer", outer, "flats", #st.flats, "flat1 u", st.flats[1].u, st.flats[1].side)
fs.writeFile("build/hallway-cams.json", serde.encode("json", cams))
