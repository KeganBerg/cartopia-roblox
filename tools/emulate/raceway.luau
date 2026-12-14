--!nocheck
-- Draws the Cartopia Raceway (shared/Raceway, client/Raceway, server/Raceway) with the ground
-- under it, the Grand Prix on its grid, and the raceway's screens (client/RacewayHud, the race's
-- timer and map in client/Trials):
--
--   lune run tools/emulate/raceway.luau build/place.rbxl
--
-- writes build/raceway.json (parts), build/raceway-<view>-cam.json and
-- build/raceway-{lap,go,lapbanner,lapbannerflash,lapgo,gp,count}-gui.json. SIZE=844x390 lays the screens out at a phone's size.
-- The ground is drawn as 16-stud tiles at Landscape's height in its material's colour (the
-- emulator has no Terrain).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local R = emu.require(RS.Shared.Raceway)
local Landscape = emu.require(RS.Shared.Landscape)
local Ev = emu.require(RS.Shared.HubEvents)
local HubRace = emu.require(SSS.Server.HubRace)
local SRaceway = emu.require(SSS.Server.Raceway)
local Builder = emu.require(RS.Shared.Models.Builder)
if process.env.NO_MESHES == nil then
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
end
pcall(Builder.useLibrary, 1)

-- The ground.
local COLORS = {
	Asphalt = "#45484d",
	Pavement = "#a7a59c",
	Sand = "#d8c48e",
	Grass = "#6f9a48",
	Ground = "#8a7350",
	Rock = "#7d7a74",
}
local ground = Instance.new("Folder")
ground.Name = "Ground"
ground.Parent = game.Workspace
local TILE = 16
local B = R.BOX
for x = B.x0 - 260, B.x1 + 160, TILE do
	for z = B.z0 - 260, B.z1 + 160, TILE do
		local cx, cz = x + TILE / 2, z + TILE / 2
		local s = Landscape.sample(cx, cz)
		local m = Landscape.material(cx, cz, s, 0)
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = Vector3.new(TILE, 4, TILE)
		p.CFrame = CFrame.new(cx, s.h - 2, cz)
		p.Color = Color3.fromHex(COLORS[m] or "#6f9a48")
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = ground
	end
end

-- What the server builds: the gantry, the board, the podium's names.
local world = Instance.new("Folder")
world.Name = "World"
world.Parent = game.Workspace
local folder = SRaceway.build(world)
SRaceway.showBoard(folder, {
	{ name = "Kbergy", ms = 41230, place = 1 },
	{ name = "Speedy", ms = 42870, place = 2 },
	{ name = "Ann", ms = 44010, place = 3 },
	{ name = "Player1", ms = 45550, place = 4 },
})
SRaceway.showPodium(folder, { "KBERGY", "SPEEDY", "ANN" })
-- The start lights mid-countdown: three red.
local gantry = folder:FindFirstChild("Gantry")
for i = 1, 5 do
	for _, n in { `Light{i}`, `LightB{i}` } do
		for _, l in (gantry and gantry:GetChildren() or {}) do
			if l.Name == n and i <= 3 then
				l.Color = Color3.fromRGB(255, 42, 58)
				l.Material = Enum.Material.Neon
			end
		end
	end
end

-- What every client draws, everywhere (eyes all round the lap so every tier is in reach).
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CRaceway = emu.require(Client.Raceway)
local step = CRaceway.attach()
for i = 1, #R.PATH, 30 do
	local p = R.PATH[i]
	step(Vector3.new(p[1], 10, p[2]), true)
end
for _, at in { { R.PODIUM.x, R.PODIUM.z }, { R.GATE.x, R.CARPARK.z0 }, { R.GRANDSTAND.x0, (R.GRANDSTAND.z0 + R.GRANDSTAND.z1) / 2 } } do
	step(Vector3.new(at[1], 10, at[2]), true)
end
Emu.resumeWaits()

-- Cars on the grid for the Grand Prix shots: plain car-sized blocks (the real cars are the
-- player's own).
local carColors = { "#e0262f", "#2d7bf0", "#ffd23f", "#37c871", "#ff7a1a", "#8e44ad" }
for i = 1, 6 do
	local g = R.GRID[i]
	local body = Instance.new("Part")
	body.Anchored = true
	body.Size = Vector3.new(7, 3.4, 15)
	body.CFrame = CFrame.new(g.x, R.TOP + 2.4, g.z)
	body.Color = Color3.fromHex(carColors[i])
	body.Name = "Car"
	body.Parent = game.Workspace
	local cab = Instance.new("Part")
	cab.Anchored = true
	cab.Size = Vector3.new(6, 2.4, 6)
	cab.CFrame = CFrame.new(g.x, R.TOP + 5.2, g.z - 1)
	cab.Color = Color3.fromHex("#1d2433")
	cab.Parent = game.Workspace
end

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/raceway.json", serde.encode("json", { parts = parts }))
local n = 0
local rw = game.Workspace:FindFirstChild("Raceway")
for _, d in (rw and rw:GetDescendants() or {}) do
	if d:IsA("BasePart") then
		n += 1
	end
end
print(`raceway: {#parts} parts in the picture, {n} drawn by client/Raceway`)

local function cam(name, from, at, fov)
	fs.writeFile(`build/raceway-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
local S = R.START
local T = R.TOP
cam("aerial", Vector3.new(5300, 1500, 4300), Vector3.new(5850, 0, 5500), 55)
cam("top", Vector3.new(5850, 2600, 5520), Vector3.new(5850, 0, 5521), 55)
cam("grid", Vector3.new(S.x + 6, T + 14, S.z - 150), Vector3.new(S.x, T + 14, S.z + 20), 70)
cam("gantry", Vector3.new(S.x - 8, T + 10, S.z + 90), Vector3.new(S.x, T + 18, S.z), 70)
cam("straight", Vector3.new(S.x + 2, T + 8, 5000), Vector3.new(S.x, T + 8, 5700), 70)
cam("grandstand", Vector3.new(S.x - 30, T + 20, S.z - 40), Vector3.new(R.GRANDSTAND.x0 + 40, T + 20, S.z + 60), 70)
cam("pits", Vector3.new(R.PIT.laneX0 + 8, T + 10, 5080), Vector3.new(R.GARAGE.x0, T + 10, 5300), 70)
cam("pits-above", Vector3.new(S.x + 120, T + 160, 5000), Vector3.new(R.GARAGE.x0, T, 5420), 60)
cam("tower", Vector3.new(S.x - 2, T + 12, R.towerZ() - 70), Vector3.new(R.GARAGE.x0, T + 30, R.towerZ()), 70)
cam("hairpin", Vector3.new(5560, T + 60, 4980), Vector3.new(5760, T, 4900), 65)
cam("bridge", Vector3.new(5720, T + 14, 5300), Vector3.new(5770, T + 12, 5123), 70)
cam("esses", Vector3.new(5700, T + 120, 5980), Vector3.new(5640, T, 5700), 65)
cam("carpark", Vector3.new(R.GATE.x - 60, T + 40, R.CARPARK.z0 - 120), Vector3.new(R.GATE.x, T + 10, R.CARPARK.z1), 70)
cam("podium", Vector3.new(R.PODIUM.x + 70, T + 14, R.PODIUM.z + 10), Vector3.new(R.PODIUM.x, T + 10, R.PODIUM.z), 60)
cam("paddock", Vector3.new(5860, T + 70, 5360), Vector3.new(5960, T, 5160), 65)
cam("roadin", Vector3.new(5480, T + 30, 4740), Vector3.new(5800, T + 6, 4780), 70)
print("cameras written")

-- ---------- Screens ----------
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
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
end
local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = pg
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = roblox.UDim2.fromOffset(W, H)
root.Parent = gui
local left = Instance.new("Frame")
left.Name = "Left"
left.BackgroundTransparency = 1
left.Position = roblox.UDim2.fromOffset(10, 10)
left.Size = roblox.UDim2.fromOffset(250, 120)
left.Parent = root
local toasts = Instance.new("Frame")
toasts.Name = "Toasts"
toasts.BackgroundTransparency = 1
toasts.AnchorPoint = roblox.Vector2.new(0.5, 0)
toasts.Position = roblox.UDim2.new(0.5, 0, 0, 120)
toasts.Size = roblox.UDim2.fromOffset(700, 200)
toasts.Parent = root
Instance.new("UIListLayout").Parent = toasts
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Size = Vector3.new(2, 2, 1)
hrp.Transparency = 1
hrp.Parent = character
character.Parent = game.Workspace
player.Character = character

local NOW = 1765000000
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return NOW
end)
local function dump(name)
	fs.writeFile(`build/raceway-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
end
local function clear()
	for _, c in root:GetChildren() do
		if c.Name ~= "Left" and c.Name ~= "Toasts" then
			c:Destroy()
		end
	end
	for _, c in toasts:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

-- Free laps: the clock running, then a lap done (a new best, 2nd on the board).
local Hud = emu.require(Client.RacewayHud)
hrp.CFrame = CFrame.new(S.x, T + 3, S.z + 200)
Hud._event({ op = "start", at = NOW - 23.4 })
Hud._event({ op = "lap", ms = 42870, best = 42870, pb = true, first = false, place = 2, rows = {} })
Hud._event({ op = "start", at = NOW - 3.2 })
dump("lap")
Hud._event({ op = "off" })
clear()

-- The Grand Prix is on and this player is in the Hub: the GO card.
hrp.CFrame = CFrame.new(0, 3, 100)
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = NOW - 60, to = NOW + 540, nextId = "snow", nextAt = NOW + 1140, heat = { n = 0, open = true }, fight = "Snowball Fight", icon = "❄️" }))
local CEv = emu.require(Client.HubEvents)
CEv._preview(false)
Hud._updateGo()
dump("go")
-- (At the grid the GO card puts itself away, so the next screens start without it.)
hrp.CFrame = CFrame.new(R.GRID[1].x, T + 3, R.GRID[1].z)
Hud._updateGo()
clear()

-- Free laps past the grid while the Grand Prix is on: the lap card, then the banner under it,
-- then a lap's flash under both (they used to sit on top of each other).
hrp.CFrame = CFrame.new(R.GRID[1].x, T + 3, R.GRID[1].z)
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = NOW - 30, to = NOW + 540, nextId = "snow", nextAt = NOW + 1140, heat = { n = 0, open = true }, fight = "Snowball Fight", icon = "❄️" }))
Hud._event({ op = "start", at = NOW - 29.39 })
CEv._previewBanner(R.GRID[1].x, R.GRID[1].z, true)
dump("lapbanner")
Hud._event({ op = "lap", ms = 42870, best = 42870, pb = true, first = false, place = 2, rows = {} })
Hud._event({ op = "start", at = NOW - 0.4 })
dump("lapbannerflash")
-- The same lap card on the far side of the track: the GO card goes under it.
CEv._previewBanner(0, 0, true)
hrp.CFrame = CFrame.new(S.x, T + 3, S.z + 900)
Hud._updateGo()
dump("lapgo")
Hud._event({ op = "off" })
clear()

-- On the grid: GO in 9 (the race's timer, lap line and map).
local CTrials = emu.require(Client.Trials)
hrp.CFrame = CFrame.new(R.GRID[1].x, T + 3, R.GRID[1].z)
local race = HubRace.new(Ev.RACE, 1400, Ev.onGrid)
race:open({ start = NOW - 30, closeAt = NOW + 540 })
local e = race:tick(1, "Player1", R.GRID[1].x, R.GRID[1].z, 0, true, NOW - 6, "d")
CTrials._event(e[1])
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = NOW - 30, to = NOW + 540, nextId = "snow", nextAt = NOW + 1140, heat = { n = 1, open = true, goAt = race.heat.goAt, stop = race.heat.stop }, fight = "Snowball Fight", icon = "❄️" }))
CEv._preview(false)
CEv._previewBanner(R.GRID[1].x, R.GRID[1].z, true)
if CTrials._step then
	CTrials._step()
end
dump("count")
-- Racing: lap 2 of 3.
CEv._previewBanner(0, 0, true)
CTrials._event({ op = "go", route = "hubgp", startAt = NOW - 50, n = #race.points })
local per = #race.points // 3
CTrials._event({ op = "cp", route = "hubgp", i = per + 2, n = #race.points, ms = 50000 })
local p = race.points[per + 3]
hrp.CFrame = CFrame.new(p.x - p.dx * 120, T + 3, p.z - p.dz * 120)
if CTrials._step then
	CTrials._step()
end
dump("gp")
fs.writeFile("build/raceway-gpcar-cam.json", serde.encode("json", { from = { p.x - p.dx * 150, T + 14, p.z - p.dz * 150 }, at = { p.x, T + 6, p.z }, fov = 70, far = 12000 }))
print("screens written")

-- The Race menu's Raceway tile (its hub page, scrolled down to the tile).
clear()
local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
for _, n in { "Act", "Crate", "Duel", "Kart", "Race", "Social", "WebLink" } do
	if not remotes:FindFirstChild(n) then
		local f = Instance.new("RemoteFunction")
		f.Name = n
		f.Parent = remotes
	end
end
if not remotes:FindFirstChild("Meshes") then
	local f = Instance.new("RemoteFunction")
	f.Name = "Meshes"
	f.Parent = remotes
end
for _, n in { "Raceway", "HubEvent", "Trial", "Town", "LevelPicture" } do
	if not remotes:FindFirstChild(n) then
		local f = Instance.new("RemoteEvent")
		f.Name = n
		f.Parent = remotes
	end
end
local RaceMenu = emu.require(Client.RaceMenu)
local okMenu, menuErr = pcall(function()
	local overlay = RaceMenu.open({ gui = root, close = function() end, open = function() end, toast = function() end }, "hub")
	Emu.resumeWaits()
	for _, d in overlay:GetDescendants() do
		if d:IsA("ScrollingFrame") then
			local tile = d:FindFirstChild("Raceway", true)
			if tile then
				local y, n = 0, tile
				while n and n ~= d do
					if n:IsA("GuiObject") then
						y += n.Position.Y.Offset
					end
					n = n.Parent
				end
				print("raceway tile at", y)
				d.CanvasPosition = roblox.Vector2.new(0, math.max(0, y - (if H < 500 then 10 else 200)))
			end
		end
	end
end)
if not okMenu then
	print("menu:", menuErr)
end
dump("menu")
print("menu written")
