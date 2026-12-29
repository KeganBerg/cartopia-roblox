--!nocheck
-- Pictures of the GPS round Velora (client/CityGps, shared/CityRoute, client/Popups/CityMap):
--
--   lune run tools/emulate/citygps.luau build/place.rbxl
--
-- GPS=<place id> (default raceway), AT=u,v where you are (city frame), FACE=du,dv the way you face.
-- Writes build/citygps-scene.json (the streets round you, towers as boxes, a box for the car, the
-- GPS's line, chevrons, arrow and beam) and prints the chase camera for render.mjs; and
-- build/citygps-mini-gui.json (the HUD with the minimap), build/citygps-full-gui.json (the full map
-- with the route) and build/citygps-pick-gui.json (a place picked, GO in the title bar).
-- FOOT=1: on foot (smaller arrow nearer you). SIZE=844x390: a phone.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
-- Buttons that can be pressed (as tools/emulate/clicks.luau does it).
local signals = {}
local nextId = 0
local function signalFor(inst, name)
	local id = inst:GetAttribute("__emu")
	if not id then
		nextId += 1
		id = nextId
		inst:SetAttribute("__emu", id)
	end
	local key = id .. name
	if signals[key] then
		return signals[key]
	end
	local fns = {}
	local s = {}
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
			local ok, err = pcall(fn, ...)
			if not ok then
				print(`{name} handler: {err}`)
			end
		end
	end
	signals[key] = s
	return s
end
roblox.implementProperty("GuiButton", "Activated", function(inst)
	return signalFor(inst, "Activated")
end)

_G.serverTimeNow = (function()
	return os.time()
end)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Metro = emu.require(RS.Shared.Metro)

local W, H = 1280, 800
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
end

local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
for _, n in { "Act", "Crate", "Duel", "Kart", "Race", "Social", "WebLink", "Meshes" } do
	local f = Instance.new("RemoteFunction")
	f.Name = n
	f.Parent = remotes
end
for _, n in { "Raceway", "HubEvent", "Trial", "Town", "LevelPicture" } do
	local f = Instance.new("RemoteEvent")
	f.Name = n
	f.Parent = remotes
end
roblox.implementMethod("RemoteFunction", "InvokeServer", function()
	return nil, "emulator"
end)

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Size = Vector3.new(2, 2, 1)
hrp.Parent = character
character.Parent = game.Workspace
player.Character = character
local au, av = 1520, 11140
local fdu, fdv = 0, 1
if process.env.FACE then
	local a, b = string.match(process.env.FACE, "([%-%d.]+),([%-%d.]+)")
	fdu, fdv = tonumber(a), tonumber(b)
end
if process.env.AT then
	local a, b = string.match(process.env.AT, "([%-%d.]+),([%-%d.]+)")
	au, av = tonumber(a), tonumber(b)
end
-- In the right-hand lane, as cars drive (5.5 right of the street's middle).
local x, z = Metro.toWorld(au - fdv * 5.5, av + fdu * 5.5)
-- Facing a little off up the avenue (toward +v, turned a bit).
local fx, fz = Metro.toWorld(au - fdv * 5.5 + fdu * 100, av + fdu * 5.5 + fdv * 100)
-- (Turned by angle: the emulator's CFrame.lookAt flips some headings.)
hrp.CFrame = CFrame.new(x, Metro.Y + 3, z) * CFrame.Angles(0, math.atan2(-(fx - x), -(fz - z)), 0)
player:SetAttribute("Driving", process.env.FOOT ~= "1")

local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
cam.Parent = game.Workspace
game.Workspace.CurrentCamera = cam
pcall(function()
	cam.ViewportSize = roblox.Vector2.new(W, H)
end)
-- On foot in the shared world (not the town view).
local TownCamera = emu.require(Client.TownCamera)
TownCamera.isWalking = function()
	return true
end
local hud = emu.require(Client.Hud).start()
Emu.resumeWaits()
local root = hud.gui:FindFirstChild("Root")
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
root.Size = roblox.UDim2.fromOffset(W / sc, H / sc)
root:FindFirstChildOfClass("UIScale").Scale = sc
local CM = emu.require(Client.Popups.CityMap)
local Gps = emu.require(Client.CityGps)
local Route = emu.require(RS.Shared.CityRoute)
local id = process.env.GPS or "raceway"
print("route found:", Gps.set(id), "to", Gps.target() and Gps.target().name)
-- The chase camera (client/CarDrive: 30 back, 10 + 2 up, looking 10 ahead and 3 up), or on foot.
local foot = process.env.FOOT == "1"
local look = hrp.CFrame.LookVector
local flat = Vector3.new(look.X, 0, look.Z).Unit
local carAt = hrp.CFrame.Position
local eye = carAt - flat * (if foot then 14 else 30) + Vector3.new(0, if foot then 5 else 12, 0)
local at = carAt + flat * 10 + Vector3.new(0, 3, 0)
cam.CFrame = CFrame.new(eye) * CFrame.Angles(0, math.atan2(-(at.X - eye.X), -(at.Z - eye.Z)), 0) * CFrame.Angles(math.atan2(at.Y - eye.Y, Vector3.new(at.X - eye.X, 0, at.Z - eye.Z).Magnitude), 0, 0)
for _ = 1, 40 do
	Gps._step(1 / 30)
end
CM.update()
CM.place()
CM.redraw()
local f = game.Workspace:FindFirstChild("CityGps")
local n = 0
for _, x in (if f then f:GetDescendants() else {}) do
	if x:IsA("BasePart") then
		n += 1
	end
end
print("gps parts:", n)
local function dump(name)
	fs.writeFile(`build/citygps-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(hud.gui, W, H), bubbles = {} }))
	print(`wrote build/citygps-{name}-gui.json`)
end
root.Visible = true -- (the loading screen holds it)
emu.require(Client.GuidePill).update()
dump("mini")
-- Driving on, the minimap's line is moved, not made again (it stuttered: Studio, 2026-12-28).
do
	local function bars()
		local seen, n, shown = 0, 0, 0
		for _, f in hud.gui:GetDescendants() do
			if f.Name == "RouteLine" and f:IsA("Frame") then
				seen += if f:GetAttribute("Seen") then 1 else 0
				f:SetAttribute("Seen", true)
				n += 1
				shown += if f.Visible then 1 else 0
			end
		end
		return seen, n, shown
	end
	local home = hrp.CFrame
	local _, n, shown = bars()
	local line = Gps.way()
	local far = math.max(2, math.floor(#line * 0.6))
	for k = 1, far do
		hrp.CFrame = CFrame.new(line[k][1], home.Position.Y, line[k][3]) * home.Rotation
		for _ = 1, 3 do
			Gps._step(1 / 30)
		end
		CM.redraw()
	end
	local seen, n2, shown2 = bars()
	local new = n2 - seen
	print(`the way has {#line} points; line frames {n} ({shown} showing), {n2} ({shown2} showing) after driving to point {far}, {new} of them new`)
	assert(Gps.way() ~= line or new == 0, "the line was made again")
	if process.env.PART == "1" then
		dump("part")
	end
	hrp.CFrame = home
	Gps.set(id)
	CM.redraw()
end
CM.toggle()
CM.update()
CM.redraw()
dump("full")
CM._pick(process.env.PICK or "hospital")
dump("pick")

-- The scene round you.
local parts = {}
local function add(shape, cf, size, color, material, transparency)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	table.insert(parts, { shape = shape, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z }, color = string.gsub(color or "#808080", "#", ""), material = material or "SmoothPlastic", transparency = transparency or 0 })
end
local function near(x, z, r)
	return Vector3.new(x - carAt.X, 0, z - carAt.Z).Magnitude < r
end
local SINK = 0.6
for _, p in Metro.fixed("winter") do
	if near(p.x, p.z, 2600) and not p.hidden then
		add("Block", CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0), Vector3.new(p.w, p.h, p.d), p.c, p.m)
	end
end
for _, s in Metro.spots("winter") do
	if near(s.x, s.z, 700) then
		local frame = CFrame.new(s.x, s.y - SINK, s.z) * CFrame.Angles(0, s.yaw, 0)
		for _, p in s.pieces do
			if p.lod ~= "mid" then
				local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
				if p.rx then
					cf = cf * CFrame.Angles(p.rx, 0, 0)
				end
				local shape = if p.s == "Cylinder" then "Cylinder" elseif p.s == "Ball" then "Ball" elseif p.s == "Wedge" then "Wedge" else "Block"
				add(shape, cf, Vector3.new(p.w, p.h, p.d), p.c, p.m, p.t)
			end
		end
	end
end
for _, t in Metro.towers(true) do
	if near(t[1], t[3], 2400) then
		add("Block", CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), Vector3.new(t[4], t[5], t[6]), t[8], "Concrete")
	end
end
-- A box for the car (the real car meshes aren't in these previews), or one for you on foot.
local yaw = math.atan2(-flat.X, -flat.Z)
if foot then
	add("Block", CFrame.new(carAt) * CFrame.Angles(0, yaw, 0), Vector3.new(2, 5, 1.2), "#3b6fd6")
else
	add("Block", CFrame.new(carAt.X, Metro.Y + 1.6, carAt.Z) * CFrame.Angles(0, yaw, 0), Vector3.new(7, 2.6, 15), "#d23b3b")
	add("Block", CFrame.new(carAt.X, Metro.Y + 3.6, carAt.Z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, 1), Vector3.new(6, 1.8, 7), "#b02a2a")
end
for _, x in (if f then f:GetDescendants() else {}) do
	if x:IsA("BasePart") and x.Parent then
		table.insert(parts, Gui.partOf(x))
	end
end
fs.writeFile("build/citygps-scene.json", serde.encode("json", { parts = parts }))
print(`wrote {#parts} parts to build/citygps-scene.json`)
print(`camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { at.X, at.Y, at.Z }, fov = 70, far = 6000 })}`)

-- The pill's X ends the directions: no route, no pill, nothing left on the road.
do
	local pill = root:FindFirstChild("GuidePill")
	local x = pill and pill:FindFirstChild("StopGuide", true)
	local face = x and (if x:IsA("GuiButton") then x else x:FindFirstChildWhichIsA("GuiButton", true))
	if face then
		face.Activated:Fire()
		Gps._step(1 / 30)
	end
	local left = game.Workspace:FindFirstChild("CityGps")
	print("X pressed:", face ~= nil, "route:", Gps.target() ~= nil, "pill:", root:FindFirstChild("GuidePill") ~= nil, "on the road:", left ~= nil)
	Gps.set(id)
end

-- The map with no route and nothing picked (the hint in the title bar).
CM.toggle()
Gps.set(nil)
CM.toggle()
CM.update()
dump("hint")
