--!nocheck
-- Draws the hub events' screens (client/HubEvents, client/Trials for the race) over the hub:
--
--   lune run tools/emulate/hubevents.luau build/place.rbxl
--
-- writes build/hubevents.json and build/hubevents-{grid,card,fight}-gui.json and -cam.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local HubRace = emu.require(SSS.Server.HubRace)
local Ev = emu.require(RS.Shared.HubEvents)

TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)
Ev.buildForts(world.Hub, 0.5, "winter")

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
local CEv = emu.require(Client.HubEvents)
local NOW = 1765000000
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return NOW
end)
local now = NOW

-- The Grand Prix waiting for a car: the banner near the arch, the amber lights sweeping.
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = now - 60, to = now + 540, nextId = "snow", nextAt = now + 1140, heat = { n = 0, open = true }, fight = "Snowball Fight", icon = "❄️" }))
CEv._preview(false)
CEv._previewBanner(0, -150, true)
fs.writeFile("build/hubevents-wait-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
-- Counting down (someone else started it): GO in 9.
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = now - 60, to = now + 540, nextId = "snow", nextAt = now + 1140, heat = { n = 1, open = true, goAt = now + 9, stop = now + 179 }, fight = "Snowball Fight", icon = "❄️" }))
CEv._preview(false)
CEv._previewBanner(0, -500, true)
fs.writeFile("build/hubevents-count-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
CEv._previewBanner(0, 2000, true)
-- The start lights mid-countdown (3 red), both faces.
local arch = world:FindFirstChild("RaceArch")
for i = 1, 5 do
	for _, n in { `Light{i}`, `LightB{i}` } do
		local l = arch and arch:FindFirstChild(n)
		if l then
			l.Color = if i <= 3 then roblox.Color3.fromRGB(255, 42, 58) else roblox.Color3.fromRGB(58, 13, 18)
		end
	end
end

-- The race's grid: joined, GO in 0:32.
local race = HubRace.new(Ev.RACE, World.PITCH, Ev.onGrid)
race:open({ start = now - 13, goAt = now + 32, stop = now + 177 })
local e = race:tick(1, "Player1", 0, -330, 0, true, now, "d")
CTrials._event(e[1])
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = now - 13, to = now + 587, nextId = "snow", nextAt = now + 1187, heat = { goAt = now + 32, stop = now + 177, n = 3 }, fight = "Snowball Fight", icon = "❄️" }))
CEv._preview(false)
fs.writeFile("build/hubevents-grid-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

-- The race's result card.
CTrials._event({
	op = "done", route = "hubgp", info = { name = "Hub Grand Prix", color = Ev.RACE.color }, race = true, ms = 58420, place = 1, of = 3, pb = true, best = 58420,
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

-- In a race: the arrows on the road, the arrow to the next ring, the route map.
for _, c in root:GetChildren() do
	if c.Name ~= "Left" and c.Name ~= "Toasts" then
		c:Destroy()
	end
end
for _, c in root.Toasts:GetChildren() do
	if not c:IsA("UIListLayout") then
		c:Destroy()
	end
end
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Size = Vector3.new(2, 2, 1)
hrp.Transparency = 1
hrp.Parent = character
character.Parent = game.Workspace
player.Character = character
local camera = game.Workspace.CurrentCamera
-- (Lune's CFrame.lookAt faces the wrong way, so the camera is turned by its heading.)
local function look(from, at)
	local d = at - from
	local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
	camera.CFrame = roblox.CFrame.new(from) * roblox.CFrame.Angles(0, math.atan2(-d.X, -d.Z), 0) * roblox.CFrame.Angles(math.atan2(d.Y, flat), 0, 0)
end
game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = now - 60, to = now + 540, nextId = "snow", nextAt = now + 1140, heat = { n = 1, open = false, goAt = now - 5, stop = now + 165 }, fight = "Snowball Fight", icon = "❄️" }))
local gp = HubRace.new(Ev.RACE, World.PITCH, Ev.onGrid)
gp:open({ start = now - 30, closeAt = now + 540 })
hrp.CFrame = roblox.CFrame.new(0, 3, -250)
look(Vector3.new(0, 14, -205), Vector3.new(0, 4, -300))
for _, ev in gp:tick(1, "Player1", 0, -250, 0, true, now - 20, "d") do
	CTrials._event(ev)
end
CTrials._event({ op = "go", route = "hubgp", startAt = now - 5, n = #gp.points })
CEv._preview(false)
CEv._previewBanner(0, -250, true)
fs.writeFile("build/hubevents-race1-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
-- At the first corner, looking straight on: the arrow points right, round the ring road.
hrp.CFrame = roblox.CFrame.new(0, 3, -690)
look(Vector3.new(0, 14, -640), Vector3.new(0, 4, -740))
CTrials._event({ op = "cp", route = "hubgp", i = 1, n = #gp.points, ms = 9000 })
CTrials._step()
fs.writeFile("build/hubevents-race2-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))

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
cam("grid", Vector3.new(0, 16, -300), Vector3.new(0, 14, -440), 70)
cam("outside", Vector3.new(0, 14, -520), Vector3.new(0, 18, -330), 70)
cam("hubside", Vector3.new(0, 16, -165), Vector3.new(0, 18, -330), 70)
cam("paint", Vector3.new(0, 90, -170), Vector3.new(0, 0, -268), 60)
cam("race1", Vector3.new(0, 14, -205), Vector3.new(0, 4, -300), 70)
cam("race2", Vector3.new(0, 14, -640), Vector3.new(0, 4, -740), 70)
cam("fight", Vector3.new(30, 9, 175), Vector3.new(0, 6, 60), 70)
print(`hubevents: {#parts} parts`)
