--!nocheck
-- Draws the Cartopia Dragway (shared/Dragway, built by server/World) and writes parts and cameras
-- for tools/emulate/render.mjs:
--
--   lune run tools/emulate/dragway.luau build/place.rbxl
--
-- writes build/dragway.json and build/dragway-<name>-cam.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Vector3 = roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Dragway = emu.require(RS.Shared.Dragway)
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if p.X > 300 and p.X < 2300 and p.Z > -2300 and p.Z < 300 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
-- LIFE="x,y,z" (PHONE=1 for phone reaches): the woods, crowd, cars and trucks (client/DragwayLife)
-- as seen from there, drawn too.
if process.env.LIFE then
	local Instance0 = roblox.Instance
	local players0 = game:GetService("Players")
	if not players0.LocalPlayer then
		local pl = Instance0.new("Player")
		pl.Name = "Player1"
		pl.UserId = 1
		players0.LocalPlayer = pl
		pl.Parent = players0
	end
	emu.require(RS.Shared.Models.Builder).previewMeshes = true
	local ex, ey, ez = string.match(process.env.LIFE, "([%-%d.]+),([%-%d.]+),([%-%d.]+)")
	local Life = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.DragwayLife)
	local folder, n = Life._preview(Vector3.new(tonumber(ex), tonumber(ey), tonumber(ez)), process.env.PHONE ~= nil)
	local count = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
			count += 1
		end
	end
	print(`dragway life: {n} pieces, {count} parts`)
end
fs.writeFile("build/dragway.json", serde.encode("json", { parts = parts }))
print(`dragway: {#parts} parts drawn`)
local function w(u, y, s)
	local x, z = Dragway.toWorld(u, s)
	return Vector3.new(x, y, z)
end
local function cam(name, from, at, fov)
	fs.writeFile(`build/dragway-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 12000 }))
end
-- From high over the hub's corner, looking down the whole strip.
cam("above", w(-160, 260, -420), w(0, 0, 520), 55)
-- Straight down over the cell.
cam("top", Vector3.new(1400, 1900, -1399), Vector3.new(1400, 0, -1400), 50)
-- In a car rolling into lane 1, under the arch.
cam("arrive", w(7.5, 7, -170), w(7.5, 6, 40), 70)
-- In lane 1's box, looking at the tree and up the strip.
cam("line", w(7.5, 5, -16), w(0, 10, 60), 70)
-- From the grandstand, over the line.
cam("stand", w(80, 26, 160), w(-10, 4, 20), 65)
-- Down the strip from the finish gantry back toward the line.
cam("finish", w(-14, 14, 1060), w(0, 20, 980), 70)
-- The fan zone and timing tower, from the return road.
cam("fan", w(-40, 10, 260), w(-120, 10, 40), 65)
-- Low over the hub-side crossroads, looking at the drive in from the ring road.
cam("road", Vector3.new(1150, 22, -660), w(0, 8, -80), 65)

-- ── The banner (client/Dragway) at each step, and the race screen's chase camera on the strip ──
local Instance = roblox.Instance
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local W, H = 1280, 800
if process.env.SIZE then
	local sw, sh = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(sw), tonumber(sh)
end
local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = pg
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = roblox.UDim2.fromOffset(W, H)
root.Parent = gui
-- (client/Remote waits for the remotes the server makes.)
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
for _, r in { { "Act", "RemoteFunction" }, { "Town", "RemoteEvent" }, { "Race", "RemoteFunction" }, { "Crate", "RemoteFunction" }, { "Meshes", "RemoteFunction" }, { "Social", "RemoteFunction" }, { "WebLink", "RemoteFunction" }, { "LevelPicture", "RemoteEvent" } } do
	local x = Instance.new(r[2])
	x.Name = r[1]
	x.Parent = remotes
end
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
-- (The top stack's layout reads on-screen sizes the emulator doesn't keep: the banner stays at
-- its own spot, where the stack puts it with nothing above.)
emu.require(Client.RacewayHud).layout = function() end
local Hint = emu.require(Client.Dragway)
local function banner(name, u, s, driving, at)
	local x, z = Dragway.toWorld(u, s)
	Hint._preview(x, z, driving, at)
	fs.writeFile(`build/dragway-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
end
banner("foot", 30, -100, false)
cam("foot", w(34, 6, -112), w(8, 6, -20), 70)
banner("staging", 7.5, -90, true)
cam("staging", w(7.5, 9, -120), w(7.5, 6, 0), 70)
banner("wait", 7.5, -9, true, { op = "wait", lane = 1, left = 4 })
banner("duel", 7.5, -9, true, { op = "duel", lane = 1 })
banner("used", 7.5, -9, true, { op = "used", lane = 1 })

-- Two race cars, as the race screen draws them, at `mz` and `tz` studs past the line; lane = mine.
local DragStrip = emu.require(Client.DragStrip)
local FRAME = DragStrip.dragwayFrame()
local raceParts = {}
for _, p in parts do
	table.insert(raceParts, p)
end
local function raceShot(name, lane, mz, tz)
	local meX = if lane == 2 then -7.5 else 7.5
	local folder = Instance.new("Folder")
	folder.Parent = game.Workspace
	for i, at in { { meX, mz, "#e53935" }, { -meX, tz, "#1e88e5" } } do
		local m = DragStrip.carModel(if i == 1 then "pip" else "zip", { color = at[3] }, nil, nil, nil, nil, nil, nil)
		m.Parent = folder
		if #m:GetChildren() == 0 then
			-- (No car meshes in the emulator: a car-sized stand-in, 1.4 times a town car.)
			local b = Instance.new("Part")
			b.Size = Vector3.new(5.6, 3.4, 12)
			b.Color = roblox.Color3.fromHex(at[3])
			b.CFrame = FRAME * roblox.CFrame.new(at[1], 1.9, at[2])
			b.Parent = m
		else
			m:PivotTo(FRAME * roblox.CFrame.new(at[1], 0, at[2]))
		end
	end
	local out = table.clone(raceParts)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(out, Gui.partOf(d))
		end
	end
	fs.writeFile(`build/dragway-race-{name}.json`, serde.encode("json", { parts = out }))
	local from = FRAME * Vector3.new(meX * 0.5, 22, mz - 42 - 8)
	local look = FRAME * Vector3.new(meX * 0.3, 3, mz + 30 + (math.max(mz, tz) - mz) * 0.3)
	cam(`race-{name}`, from, look, 55)
	folder:Destroy()
end
raceShot("line", 1, 0, 0)
raceShot("mid", 2, 520, 470)
raceShot("end", 1, 1060, 1010)
print("dragway: banners and race shots written")
