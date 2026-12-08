--!nocheck
-- The plot picker (client/Popups/Claim) over a shared world with a few towns claimed: writes its
-- screen for render.mjs, at a laptop's size and (SIZE=WxH) any other.
--
--   lune run tools/emulate/claim.luau build/place.rbxl
--   node tools/emulate/render.mjs <web repo> build/claim.json build/claim.png build/claim-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector2 = roblox.Instance, roblox.Vector2

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local W, H = 1280, 800
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
end
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, nil, TownView.GRASS)
World.setOwner(world, 0, 2, "Rosa")
World.setOwner(world, 3, 3, "Milo the Magnificent")

local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
Instance.new("PlayerGui").Parent = player
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local three = {}
pcall(roblox.implementMethod, "RunService", "Set3dRenderingEnabled", function(_, on)
	table.insert(three, on)
end)

local hud = Instance.new("ScreenGui")
hud.Name = "Cartopia"
hud.Parent = player.PlayerGui
player:SetAttribute("NeedsPlot", true)
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Claim = emu.require(client.Popups.Claim)
Claim.start({ gui = hud, toast = function() end })
Emu.resumeWaits()

local map = player.PlayerGui:FindFirstChild("PlotMap")
assert(map, "no plot map")
local claims, names = 0, 0
for _, lot in map.Board:GetChildren() do
	if string.match(lot.Name, "^Plot%d+$") then
		local claim, name = false, false
		for _, d in lot:GetDescendants() do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				claim = claim or string.find(d.Text, "Claim") ~= nil
				name = name or string.find(d.Text, "🏠") ~= nil
			end
		end
		claims += if claim then 1 else 0
		names += if name then 1 else 0
	end
end
print(`{claims} Claim buttons, {names} town names; 3D drawing turned {if three[#three] == false then "off" else "on"}`)
assert(claims == World.COUNT - 2 and names == 2, "expected a button on every free plot and a name on every town")
assert(three[#three] == false, "the 3D world should be off behind the map")
-- Banner (in the HUD) over the map, shrunk as the HUD shrinks it on a small screen.
local banner = hud:FindFirstChild("ClaimBanner")
local hs = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
if banner and hs < 1 then
	local u = Instance.new("UIScale")
	u.Scale = hs
	u.Parent = banner
end
local nodes = Gui.dump(map, W, H)
for _, n in Gui.dump(hud, W, H) do
	table.insert(nodes, n)
end
fs.writeFile("build/claim.json", serde.encode("json", { parts = {} }))
fs.writeFile("build/claim-gui.json", serde.encode("json", { nodes = nodes, bubbles = {} }))
print("ok")
