--!nocheck
-- Draws the hub events' screens (client/HubEvents, client/Trials for the race) over the hub:
--
--   lune run tools/emulate/hubevents.luau build/place.rbxl
--
-- writes build/hubevents.json and build/hubevents-{wait,count,grid,card,fight}-gui.json and -cam.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

pcall(roblox.implementMethod, "CollectionService", "GetTagged", function()
	return {}
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local HubRace = emu.require(SSS.Server.HubRace)
local Ev = emu.require(RS.Shared.HubEvents)
local Raceway = emu.require(RS.Shared.Raceway)
local GA = Raceway.WORLD_GRID[1] -- the pole slot at the raceway (tools/emulate/raceway.luau draws the raceway)

TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)
Ev.buildForts(world.Hub, 0.5, process.env.SEASON or "winter")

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
-- (SIZE=844x390 lays the screens out at a phone's size.)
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

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CTrials = emu.require(Client.Trials)
-- (The lap card stack measures itself on screen, which only Roblox can.)
emu.require(Client.RacewayHud).layout = function() end
local CEv = emu.require(Client.HubEvents)
local NOW = 1765000000
_G.serverTimeNow = (function()
	return NOW
end)
local now = NOW

-- The Grand Prix waiting for a car: the banner near the raceway grid.
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = now - 60, to = now + 540, nextId = "snow", nextAt = now + 1140, heat = { n = 0, open = true }, fight = "Snowball Fight", icon = "❄️" }))
CEv._preview(false)
CEv._previewBanner(GA.x, GA.z - 40, true)
fs.writeFile("build/hubevents-wait-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
-- Counting down (someone else started it): GO in 9.
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = now - 60, to = now + 540, nextId = "snow", nextAt = now + 1140, heat = { n = 1, open = true, goAt = now + 9, stop = now + 179 }, fight = "Snowball Fight", icon = "❄️" }))
CEv._preview(false)
CEv._previewBanner(GA.x, GA.z - 300, true)
fs.writeFile("build/hubevents-count-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
CEv._previewBanner(0, 2000, true)

-- The race's grid: joined, GO in 0:32.
local race = HubRace.new(Ev.RACE, World.PITCH, Ev.onGrid)
race:open({ start = now - 13, goAt = now + 32, stop = now + 177 })
local e = race:tick(1, "Player1", GA.x, GA.z, 0, true, now, "d")
CTrials._event(e[1])
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = now - 13, to = now + 587, nextId = "snow", nextAt = now + 1187, heat = { goAt = now + 32, stop = now + 177, n = 3 }, fight = "Snowball Fight", icon = "❄️" }))
CEv._preview(false)
fs.writeFile("build/hubevents-grid-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

-- The race's result card.
CTrials._event({
	op = "done", route = "hubgp", info = { name = Ev.RACE.name, color = Ev.RACE.color, laps = Ev.RACE.laps }, race = true, ms = 58420, place = 1, of = 3, pb = true, best = 58420,
	server = { { name = "Player1", ms = 58420, place = 1, me = true }, { name = "Speedy", ms = 61900, place = 2 } },
	all = { { name = "Player1", ms = 58420, place = 1, me = true }, { name = "Kbergy", ms = 59230, place = 2 }, { name = "Speedy", ms = 61900, place = 3 } },
})
fs.writeFile("build/hubevents-card-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
for _, c in root:GetChildren() do
	if c.Name == "TrialResult" or c.Name == "TrialTimer" then
		c:Destroy()
	end
end

-- The fight: the pill with the leader, the THROW button, a splat.
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "snow", phase = "live", from = now - 100, to = now + 380, nextId = "meet", nextAt = now + 1100, fight = "Snowball Fight", icon = "❄️", scores = { { n = "Kbergy", s = 7 } } }))
CEv._preview(true)
CEv._event({ op = "splat", by = "Kbergy" })
fs.writeFile("build/hubevents-fight-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

-- (The race itself, at the raceway: tools/emulate/raceway.luau.)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if math.abs(p.X) < 1200 and math.abs(p.Z) < 1200 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/hubevents.json", serde.encode("json", { parts = parts }))
local function cam(name, from, at, fov)
	fs.writeFile(`build/hubevents-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
-- The Raceway gate on the hub's -z road, from the hub and from outside.
cam("hubside", Vector3.new(0, 16, -165), Vector3.new(0, 18, -330), 70)
cam("outside", Vector3.new(0, 14, -520), Vector3.new(0, 18, -330), 70)
do
	local f = Ev.FORTS[1]
	local a = math.rad(f[1])
	local out = Vector3.new(math.cos(a), 0, math.sin(a))
	local at, across = out * f[2], Vector3.new(-out.Z, 0, out.X)
	cam("fort", at - out * 26 + across * 14 + Vector3.new(0, 11, 0), at + Vector3.new(0, 5, 0), 55)
	cam("fortback", at + out * 26 + across * 12 + Vector3.new(0, 12, 0), at + Vector3.new(0, 4, 0), 55)
end
cam("fight", Vector3.new(30, 9, 175), Vector3.new(0, 6, 60), 70)
print(`hubevents: {#parts} parts`)
