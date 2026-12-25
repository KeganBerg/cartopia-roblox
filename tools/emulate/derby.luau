--!nocheck
-- Draws Scrapyard Bowl (shared/Derby, built by server/World) and writes parts and cameras for
-- tools/emulate/render.mjs:
--
--   lune run tools/emulate/derby.luau build/place.rbxl
--
-- writes build/derby.json and build/derby-<name>-cam.json (pass the camera file's text as
-- render.mjs's fifth argument).
--
-- LIFE="x,y,z" (PHONE=1 for phone reaches): the woods, crowd, cars and people (client/DerbyLife)
-- as seen from there, drawn too. CARS=1: eight derby cars (client/DerbyCars) in the arena, at
-- every damage step.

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
local Derby = emu.require(RS.Shared.Derby)
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if p.X > -2300 and p.X < -500 and p.Z > -2300 and p.Z < -400 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
local Instance0 = roblox.Instance
local players0 = game:GetService("Players")
local function localPlayer()
	if not players0.LocalPlayer then
		local pl = Instance0.new("Player")
		pl.Name = "Player1"
		pl.UserId = 1
		players0.LocalPlayer = pl
		pl.Parent = players0
	end
end
if process.env.LIFE then
	localPlayer()
	emu.require(RS.Shared.Models.Builder).previewMeshes = true
	local ex, ey, ez = string.match(process.env.LIFE, "([%-%d.]+),([%-%d.]+),([%-%d.]+)")
	local Life = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.DerbyLife)
	local folder, n = Life._preview(Vector3.new(tonumber(ex), tonumber(ey), tonumber(ez)), process.env.PHONE ~= nil)
	local count = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
			count += 1
		end
	end
	print(`derby life: {n} pieces, {count} parts`)
end
if process.env.CARS then
	localPlayer()
	local Cars = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.DerbyCars)
	local folder = Cars._preview(tonumber(process.env.CARS) or 1)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/derby.json", serde.encode("json", { parts = parts }))
print(`derby: {#parts} parts drawn`)
local function w(u, y, v)
	local x, z = Derby.toWorld(u, v)
	return Vector3.new(x, Derby.TOP + y, z)
end
local function cam(name, from, at, fov)
	fs.writeFile(`build/derby-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 12000 }))
end
-- High over the pits' corner, looking over the whole bowl.
cam("aerial", w(150, 170, 330), w(0, 0, -60), 55)
-- Straight down.
cam("top", w(0, 900, 0), w(0, 0, -1), 60)
-- On the drive in, the pylon and the pits ahead.
cam("drive", w(-7, 7, 470), w(0, 10, 200), 70)
-- The Most Wrecks board across the drive from Callahan, and from further back.
cam("board", w(-28, 8, 204), w(-28, 9, 184), 60)
cam("boardwide", w(-4, 9, 236), w(-28, 8, 180), 65)
-- In the pits, the arch and the pad.
cam("pits", w(-30, 8, 232), w(0, 10, 140), 70)
-- From the west stand's top, over the arena.
cam("stand", w(-128, 30, 40), w(20, 2, -30), 65)
-- In the arena low, looking at the big screen.
cam("arena", w(20, 8, 90), w(0, 18, -150), 70)
-- Looking at the west stand from the arena.
cam("west", w(40, 8, 20), w(-110, 14, -10), 70)
-- The scrapyard.
cam("yard", w(-20, 30, -150), w(10, 0, -270), 65)
-- From the ring road.
cam("road", w(60, 18, 520), w(0, 12, 300), 60)
-- CARS=2: the eight cars in a row by the gate: their fronts, and their driver's sides.
cam("row", w(-10, 16, 62), w(-10, 3, 100), 60)
cam("rowside", w(60, 10, 96), w(-20, 3, 100), 50)
cam("closeA", w(-48, 9, 84), w(-60, 3, 100), 55)
cam("closeB", w(28, 9, 84), w(14, 3, 100), 55)
-- (CARS=3) The one dented car: its hit side, its front corner, its other side, from above.
do
	local x, z = Derby.toWorld(0, 100)
	local c = Vector3.new(x, Derby.TOP + 3, z)
	cam("dent1", c + Vector3.new(20, 4, 4), c + Vector3.new(0, 0, 3), 50)
	cam("dent2", c + Vector3.new(12, 5, -22), c + Vector3.new(2, 0, -10), 50)
	cam("dent3", c + Vector3.new(-20, 4, 0), c, 55)
	cam("dent4", c + Vector3.new(14, 18, 10), c, 55)
end
for i = 1, 8 do
	local u = -84 + i * 19
	cam(`car{i}`, w(u + 15, 7, 120), w(u, 3.5, 100), 50)
	cam(`car{i}b`, w(u - 16, 8, 82), w(u, 3.5, 100), 50)
end

-- SIGNS=1: a camera square in front of every sign's face in the bowl (build/derby-sign<k>-cam.json),
-- for the signage audit; prints each sign's words.
if process.env.SIGNS then
	local k = 0
	local NORMAL = { Front = Vector3.new(0, 0, -1), Back = Vector3.new(0, 0, 1), Left = Vector3.new(-1, 0, 0), Right = Vector3.new(1, 0, 0), Top = Vector3.new(0, 1, 0), Bottom = Vector3.new(0, -1, 0) }
	for _, d in game.Workspace:GetDescendants() do
		if d:IsA("SurfaceGui") and d.Parent and d.Parent:IsA("BasePart") then
			local p = d.Parent
			local c = p.CFrame.Position
			if c.X > -2300 and c.X < -500 and c.Z > -2300 and c.Z < -400 then
				local t = d:FindFirstChildOfClass("TextLabel")
				local face = tostring(d.Face):match("(%a+)$")
				local n = p.CFrame:VectorToWorldSpace(NORMAL[face] or Vector3.new(0, 0, 1))
				local sz = p.Size
				local span = math.max(sz.X, sz.Y, sz.Z)
				k += 1
				local from = c + n * (span * 0.95 + 3) + Vector3.new(0, 0.5, 0)
				cam("sign" .. k, from, c, 55)
				-- The face's width / height against the canvas's: a mismatch stretches the words.
				local fw, fh = sz.X, sz.Y
				if face == "Left" or face == "Right" then
					fw = sz.Z
				elseif face == "Top" or face == "Bottom" then
					fw, fh = sz.X, sz.Z
				end
				local stretch = (fw / fh) / (d.CanvasSize.X / d.CanvasSize.Y)
				print(`sign{k} {p.Name} {face} "{t and t.Text or ""}" at {math.floor(c.X)},{math.floor(c.Y)},{math.floor(c.Z)} stretch {string.format("%.2f", stretch)}`)
			end
		end
	end
end
