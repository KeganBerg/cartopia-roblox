--!nocheck
-- Draws the Hub Circuit (shared/HubCircuit, built by server/World) and writes parts and cameras
-- for tools/emulate/render.mjs:
--
--   lune run tools/emulate/hubcircuit.luau build/place.rbxl
--
-- writes build/hubcircuit.json and build/hubcircuit-<name>-cam.json.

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
local HC = emu.require(RS.Shared.HubCircuit)
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if p.X > -2700 and p.X < 200 and p.Z > -200 and p.Z < 2700 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/hubcircuit.json", serde.encode("json", { parts = parts }))
print(`hubcircuit: {#parts} parts drawn`)
local function cam(name, from, at, fov)
	fs.writeFile(`build/hubcircuit-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 12000 }))
end
local V = Vector3.new
cam("top", V(-1400, 2300, 1401), V(-1400, 0, 1400), 50)
cam("above", V(-700, 520, 520), V(-1450, 0, 1300), 55)
cam("grid", V(-1020, 9, 900), V(-1300, 10, 900), 70)
cam("stand", V(-1250, 30, 830), V(-1200, 2, 960), 65)
cam("pits", V(-1000, 18, 945), V(-1300, 6, 975), 65)
cam("arrive", V(-980, 8, 715), V(-980, 8, 900), 70)
cam("corner", V(-1960, 26, 1200), V(-1880, 2, 1000), 65)
cam("paddock", V(-1250, 26, 1180), V(-1300, 4, 1040), 65)
cam("north", V(-1500, 30, 2050), V(-1450, 0, 1900), 65)
cam("esses", V(-1600, 14, 1560), V(-1800, 2, 1720), 70)

-- The crowd (client/HubCircuit) as seen from a camera: build/hubcircuit-crowd-<name>.json.
if process.env.CROWD then
	local roblox2 = roblox
	local Instance = roblox2.Instance
	local player = Instance.new("Player")
	player.Name = "Player1"
	player.UserId = 1
	local players = game:GetService("Players")
	players.LocalPlayer = player
	player.Parent = players
	local remotes = Instance.new("Folder")
	remotes.Name = "Cartopia"
	remotes.Parent = RS
	local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Life = emu.require(Client.HubCircuit)
	for _, name in string.split(process.env.CROWD, ",") do
		local c = serde.decode("json", fs.readFile(`build/hubcircuit-{name}-cam.json`))
		local eye = V(c.from[1], c.from[2], c.from[3])
		local old = game.Workspace:FindFirstChild("HubCircuitLife")
		if old then
			old:Destroy()
		end
		Life._preview(eye)
		local out = table.clone(parts)
		for _, d in game.Workspace.HubCircuitLife:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				table.insert(out, Gui.partOf(d))
			end
		end
		fs.writeFile(`build/hubcircuit-crowd-{name}.json`, serde.encode("json", { parts = out }))
		print(`crowd {name}: {#out - #parts} parts`)
	end
end

-- The track picker card (client/GpPick) over the HUD: build/hubcircuit-pick-gui.json (SIZE=WxH).
if process.env.PICK then
	local Instance = roblox.Instance
	local players = game:GetService("Players")
	local player = players.LocalPlayer
	if not player then
		player = Instance.new("Player")
		player.Name = "Player1"
		player.UserId = 1
		players.LocalPlayer = player
		player.Parent = players
	end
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
	game.Workspace:SetAttribute("HubEvent", serde.encode("json", { id = "race", phase = "live", from = 0, to = 600, heats = { raceway = { open = true, n = 0 }, hub = { open = true, n = 2, goAt = game.Workspace:GetServerTimeNow() + 9 } } }))
	local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local GpPick = emu.require(Client.GpPick)
	GpPick.open(root)
	fs.writeFile("build/hubcircuit-pick-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
	print("pick card written")
end
