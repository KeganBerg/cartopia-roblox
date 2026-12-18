--!nocheck
-- Pictures a Side Quest's place (shared/SideQuests) as the game draws it: client/Farmland round it
-- (farms, fields, life), client/SideQuests' giver, markers, clues and the quest's own things at
-- its spots, and the ground as 8-stud tiles at Landscape heights.
--
--   QUEST=cows AT=giver|<step> [PROGRESS="cows=2"] [VIEW=dist,height,turn] \
--     lune run tools/emulate/sidequests.luau build/place.rbxl [out.json]
--   node tools/emulate/render.mjs <web> build/sidequests.json build/sq.png - '<camera printed>'
--
-- AT: the giver, or which step's spot (1..n) the camera looks at. VIEW: the camera's distance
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
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Landscape = emu.require(RS.Shared.Landscape)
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
for _, name in { "Farmland", "SideQuests" } do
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
local G = 4
for gx = math.floor((tx - R) / G), math.floor((tx + R) / G) do
	for gz = math.floor((tz - R) / G), math.floor((tz + R) / G) do
		local cx, cz = (gx + 0.5) * G, (gz + 0.5) * G
		if (Vector3.new(cx, 0, cz) - Vector3.new(tx, 0, tz)).Magnitude > R then
			continue
		end
		local h = Landscape.sample(cx, cz).h
		table.insert(parts, { shape = "Block", cf = { cx, h - 2, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, size = { G, 4, G }, color = process.env.GROUND or "e9eee9", transparency = 0, material = "Snow" })
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  quest parts {counts.SideQuests}, farm parts {counts.Farmland}`)
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 50 })}`)
