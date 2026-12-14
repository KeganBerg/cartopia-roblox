--!nocheck
-- The Social menu's Car Meet tab (client/Social/Meet) on a laptop, a phone sideways and a phone
-- upright, with your display and two other drivers' displays:
--   lune run tools/emulate/meet.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/meet.json build/meet-<size>.png build/meet-<size>-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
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
remotes.Parent = game:GetService("ReplicatedStorage")
local G = game:GetService("ReplicatedStorage").Shared.Game
local data = emu.require(G.data)
local store = emu.require(G.store)
local models = {}
for _, def in data.CARS do
	table.insert(models, def.id)
	if #models >= 9 then
		break
	end
end
local function car(i)
	return { uid = `c{i}`, model = models[(i - 1) % #models + 1], upgrades = {}, mods = {}, color = "#3a6ea5" }
end
local displays = {
	{ id = 2, name = "Gabe", town = "Gabeton", level = 2, here = true, cars = { car(4), car(5), car(6) } },
	{ id = 7, name = process.env.LONG and "Maximilian the Great Racer" or "Rosa", town = "Rosaville", level = 23, here = false, cars = { car(7), car(8) } },
}
roblox.implementMethod("RemoteFunction", "InvokeServer", function(remote, op)
	if remote.Name == "Social" and op == "meet" then
		return true, { displays = displays, likes = { ["1"] = { likes = 3, liked = false }, ["2"] = { likes = 12, liked = true }, ["7"] = { likes = 0, liked = false } } }
	end
	return true, nil
end)
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local Friends = emu.require(client.Panels.Friends)
local player = Instance.new("Player")
player.UserId = 1
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
store.useGame.setState({ cars = { car(1), car(2), car(3), car(9) }, showcase = if process.env.LONG then { "c1" } else { "c1", "c2", "c3" } })

local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for name, wh in SIZES do
	local W, H = wh[1], wh[2]
	local cam = Instance.new("Camera")
	cam.ViewportSize = Vector2.new(W, H)
	game.Workspace.CurrentCamera = cam
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.Parent = player.PlayerGui
	-- As the HUD lays it out (client/Hud fit): one root at the web's 1280x800, scaled to the screen.
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
	Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#5b6b52"), BorderSizePixel = 0, Parent = gui })
	local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
	Ui.new("UIScale", { Scale = sc, Parent = root })
	local ctx = { gui = root, close = function() end, toast = function() end, setVisit = function() end }
	Friends.open(ctx, "meet")
	Emu.resumeWaits()
	Emu.resumeWaits()
	local nodes = Gui.dump(gui, W, H)
	fs.writeFile(`build/meet-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
	gui:Destroy()
	Emu.resumeWaits()
end
fs.writeFile("build/meet.json", serde.encode("json", { parts = {} }))
print("ok")
