--!nocheck
-- Pictures a Side Quest's place (shared/SideQuests) as the game draws it: client/Farmland round it
-- (farms, fields, life), client/SideQuests' giver, markers, clues and the quest's own things at
-- its spots, and the ground as 8-stud tiles at Landscape heights.
--
--   QUEST=cows AT=giver|<step> [PROGRESS="cows=2"] [VIEW=dist,height,turn] \
--     lune run tools/emulate/sidequests.luau build/place.rbxl [out.json]
--   node tools/emulate/render.mjs <web> build/sidequests.json build/sq.png - '<camera printed>'
--
-- NIGHT=1: after dark. AT: the giver, or which step's spot (1..n) the camera looks at. VIEW: the camera's distance
-- (flat) and height over the spot, and its turn round it (degrees). PROGRESS: the player's
-- "SideQuests" attribute (what's been done changes what stands where).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local frames = {}
roblox.implementProperty("RunService", "RenderStepped", function()
	return {
		Connect = function(_, fn)
			table.insert(frames, fn)
			return { Disconnect = function() end, Connected = true }
		end,
	}
end)
roblox.implementProperty("RunService", "Heartbeat", function()
	return {
		Connect = function(_, fn)
			table.insert(frames, fn)
			return { Disconnect = function() end, Connected = true }
		end,
	}
end)
local Emu = require("./roblox")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
require("./faces")(emu)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Landscape = emu.require(RS.Shared.Landscape)
local Desert = emu.require(RS.Shared.Desert)
local Snow = emu.require(RS.Shared.Snowcrest)
local Quests = emu.require(RS.Shared.SideQuests)
local out = process.args[2] or "build/sidequests.json"

local q = Quests.byId[process.env.QUEST or "cows"]
assert(q, "no such quest")
local AT = process.env.AT or "giver"
local tx, ty, tz
if AT == "giver" then
	tx, ty, tz = q.giver.x, q.giver.y, q.giver.z
else
	local s = q.steps[tonumber(AT)]
	tx, ty, tz = s.x, s.y, s.z
end
-- (LOOK=x,y,z: round this point instead, for a look at what stands near.)
if process.env.LOOK then
	local at = string.split(process.env.LOOK, ",")
	tx, ty, tz = tonumber(at[1]), tonumber(at[2]), tonumber(at[3])
end
local view = {}
for n in string.gmatch(process.env.VIEW or "26,9,0", "[^,]+") do
	table.insert(view, tonumber(n))
end
local turn = math.rad(view[3] or 0)
-- (By default from the world's middle's side, as a player arriving would see it.)
local base = math.atan2(-tx, -tz)
if AT == "giver" and q.giver.ox then
	-- (In front of them: they face out of their yard, toward the road.)
	base = math.atan2(-q.giver.ox, -q.giver.oz)
end
local ex, ez = tx + math.sin(base + turn) * view[1], tz + math.cos(base + turn) * view[1]
local eye = Vector3.new(ex, ty + view[2], ez)
local look = Vector3.new(tx, ty + 3, tz)

local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
local cam = game.Workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(eye, look)

-- The player, standing by the camera (what's near is drawn round them), and the HUD's root.
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
player:SetAttribute("SideQuests", process.env.PROGRESS or "")
local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
local root = Instance.new("Frame")
root.Name = "Root"
root.Parent = gui
gui.Parent = player.PlayerGui

if process.env.FARMS ~= "0" then
	local Farmland = emu.require(Client.Farmland)
	Farmland.start()
end
-- NIGHT=1: after dark, whatever the time (what shows only then: the lost hiker's flashlight).
if process.env.NIGHT == "1" then
	emu.require(RS.Shared.Game.clock).isNight = function()
		return true
	end
end
local SideQuests = emu.require(Client.SideQuests)
SideQuests.start()
for _ = 1, tonumber(process.env.FRAMES or "600") do
	Emu.resumeWaits()
	for _, fn in frames do
		fn(0.05)
	end
end
if SideQuests._read then
	SideQuests._read()
end
for _ = 1, 40 do
	Emu.resumeWaits()
	for _, fn in frames do
		fn(0.05)
	end
end

-- EXTRA=lantern: the Lantern Trail's ghost light and the miller's ghost (client/Popups/Lantern),
-- by the spot, for a look at them.
if process.env.EXTRA == "lantern" then
	local L = emu.require(Client.Popups.Lantern)
	local f = game.Workspace:FindFirstChild("SideQuests") or game.Workspace
	L.ghost(f, Vector3.new(tx + 4, ty, tz + 4), Vector3.new(tx + 4, ty, tz - 20))
	local w = L.wisp(f)
	w.Position = Vector3.new(tx - 4, ty + 6, tz + 2)
	for _, c in w:GetChildren() do
		if c:IsA("BasePart") then
			c.Position = w.Position
		end
	end
end
-- FINDS=1: the badlands' gold nuggets in their hiding spots too (client/DesertNuggets).
if process.env.FINDS == "1" then
	local f = Instance.new("Folder")
	f.Name = "Finds"
	f.Parent = game.Workspace
	for _, n in emu.require(RS.Shared.DesertNuggets).LIST do
		local m = emu.require(Client.DesertNuggets)._build(n)
		m:PivotTo(CFrame.new(n.x, n.y, n.z))
		m.Parent = f
	end
end
-- SNOWQ=1: Plough the Pass's drifts and the waiting Snowcat 4 (client/SnowQuests), and a cocoa tray.
if process.env.SNOWQ == "1" then
	local f = Instance.new("Folder")
	f.Name = "Finds"
	f.Parent = game.Workspace
	local Q, C = emu.require(RS.Shared.SnowQuests), emu.require(Client.SnowQuests)
	for _, d in Q.drifts() do
		local m = Instance.new("Model")
		m.PrimaryPart = C._drift(m, d)
		m:PivotTo(CFrame.new(d.x, d.y + 0.3, d.z) * CFrame.Angles(0, d.yaw, 0))
		m.Parent = f
	end
	local P = Q.plough()
	C._cat(CFrame.new(P.cat.x, P.cat.y, P.cat.z) * CFrame.Angles(0, P.yaw + math.pi, 0)).Parent = f
end
local parts = {}
local sq = game.Workspace:FindFirstChild("SideQuests")
if sq and process.env.LIST then
	local names = {}
	for _, m in sq:GetChildren() do
		table.insert(names, m.Name)
	end
	print("  built: " .. table.concat(names, " "))
end
local R = tonumber(process.env.R or "260")
local function near(p)
	return (Vector3.new(p.X, 0, p.Z) - Vector3.new(tx, 0, tz)).Magnitude < R
end
local counts = {}
for _, name in { "Farmland", "SideQuests", "Finds" } do
	local folder = game.Workspace:FindFirstChild(name)
	local n = 0
	if folder then
		for _, p in folder:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and near(p.CFrame.Position) then
				table.insert(parts, Gui.partOf(p))
				n += 1
			end
		end
	end
	counts[name] = n
end
-- In Meridian City (shared/CityQuests' quests): the city round it as tools/emulate/civic.luau draws
-- it (its ground, streets, sidewalks, shop fronts, street furniture and props; towers as boxes).
local Metro = emu.require(RS.Shared.Metro)
local inCity = Metro.inside(tx, tz)
local function add(shape, cf, size, color, material, transparency)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	table.insert(parts, { shape = shape, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z }, color = string.gsub(color or "#9e9e9e", "#", ""), material = material or "SmoothPlastic", transparency = transparency or 0 })
end
if inCity then
	local Builder = emu.require(RS.Shared.Models.Builder)
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
	Builder.loadLate()
	local function nearXZ(x, z, r)
		return (Vector3.new(x, 0, z) - Vector3.new(tx, 0, tz)).Magnitude < r
	end
	for _, p in Metro.fixed("summer") do
		if nearXZ(p.x, p.z, 2600) and not p.hidden then
			add("Block", CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0), Vector3.new(p.w, p.h, p.d), p.c, p.m, p.t)
		end
	end
	for _, sp in Metro.spots("summer") do
		if nearXZ(sp.x, sp.z, R + 260) then
			local frame = CFrame.new(sp.x, sp.y - 0.6, sp.z) * CFrame.Angles(0, sp.yaw, 0)
			for _, p in sp.pieces do
				if p.lod ~= "mid" and p.lod ~= "far" then
					local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
					if p.rx then
						cf = cf * CFrame.Angles(p.rx, 0, 0)
					end
					if nearXZ(cf.Position.X, cf.Position.Z, R) then
						local shape = if p.s == "Cylinder" then "Cylinder" elseif p.s == "Ball" then "Ball" elseif p.s == "Wedge" then "Wedge" else "Block"
						add(shape, cf, Vector3.new(p.w, p.h, p.d), p.c, p.m, p.t)
					end
				end
			end
		end
	end
	for _, q in Metro.props() do
		if nearXZ(q.x, q.z, R) then
			local m = Builder.build(q.name)
			if m then
				if q.scale ~= 1 then
					m:ScaleTo(m:GetScale() * q.scale)
				end
				m:PivotTo(CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw, 0))
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and d.Transparency < 1 then
						table.insert(parts, Gui.partOf(d))
					end
				end
			end
		end
	end
end
local G = 4
for gx = math.floor((tx - R) / G), math.floor((tx + R) / G) do
	if inCity then
		break
	end
	for gz = math.floor((tz - R) / G), math.floor((tz + R) / G) do
		local cx, cz = (gx + 0.5) * G, (gz + 0.5) * G
		if (Vector3.new(cx, 0, cz) - Vector3.new(tx, 0, tz)).Magnitude > R then
			continue
		end
		-- (Past the rim, the Sundown Badlands' own ground, or Snowcrest Peaks'.)
		local sandy = Desert.near(cx, cz)
		local snowy = Snow.near(cx, cz)
		local h = if sandy then Desert.sample(cx, cz).h elseif snowy then Snow.sample(cx, cz).h else Landscape.sample(cx, cz).h
		table.insert(parts, { shape = "Block", cf = { cx, h - 2, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, size = { G, 4, G }, color = process.env.GROUND or (if sandy then "d9a86c" elseif snowy and Snow.sample(cx, cz).road < Landscape.ROAD_HALF then "8f979e" else "e9eee9"), transparency = 0, material = if sandy then "Sand" else "Snow" })
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  quest parts {counts.SideQuests}, farm parts {counts.Farmland}`)
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 50 })}`)
