--!nocheck
-- Storm chasing on the HUD and in menus: the STORM WARNING card (SHOW=card, card0 while it's
-- forming), the radar card (radar, radarwind right by the funnel), the PROBE and PHOTO buttons
-- (buttons), Dr. Rae's Storm Kit (kit, kit2 with the 4th probe owned), her goals (goals), a
-- milestone's card (ms, MS=chaser|witness|eye|legend), and the prize cards (hit,
-- direct, photo, core); the end of a chase (swept, swept0 with nothing earned, over) and the
-- radar card in the core ring (radarcore) or swept away (radarout). EF=0..5 picks the rating.
--   SHOW=<case> lune run tools/emulate/stormhud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/empty.json out.png build/stormhud-gui.json
--   (SIZE=844x390 for a phone on its side)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2

pcall(roblox.implementProperty, "Frame", "AbsoluteSize", function(inst)
	return inst:GetAttribute("EmuAbs") or Vector2.zero
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes", "Storm" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "StoryRace", "AfterDark", "StormNews" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local store = emu.require(SH.Game.store)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
store.useGame.setState({ coins = 48250, bucks = 145, level = 12, cars = { { uid = "c1", model = "kaze", color = "#1e88e5" } } })

local W, H = 1366, 768
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "^(%d+)x(%d+)$")
	W, H = tonumber(w), tonumber(h)
end
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam

local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = player.PlayerGui
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1.3) -- (client/Hud.fit)
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromOffset(W / sc, H / sc)
root.Parent = gui
local scale = Instance.new("UIScale")
scale.Scale = sc
scale.Parent = root
root:SetAttribute("EmuAbs", Vector2.new(W, H))
local toasts = Instance.new("Frame")
toasts.Name = "Toasts"
toasts.BackgroundTransparency = 1
toasts.Parent = root
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))

emu.require(client.RacewayHud).layout = function() end
-- (Real car meshes in the prize pictures.)
Emu.fakeMeshPacks(emu)
local Builder = emu.require(SH.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
-- (The model library as the server builds it, with only the car the prize pictures show.)
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = lib
local carModel = Builder.build("kaze", roblox.Color3.fromHex("#1e88e5"))
if carModel then
	carModel.Name = "kaze"
	carModel.Parent = cars
end
lib.Parent = RS
local Rules = emu.require(SH.Storms)
local show = process.env.SHOW or "card"
local EF = tonumber(process.env.EF or "3") or 3
-- A storm of the wanted rating, and a time in it.
local i = 2000000
while Rules.storm(i).rating.ef ~= EF do
	i += 1
end
local s = Rules.storm(i)
local T = if show == "card0" then s.start + 40 else s.touch + 60
_G.serverTimeNow = function()
	return T
end
local st = Rules.at(T)
local ctx = { gui = root, toast = function() end, open = function() end, close = function() end }
if show == "card" or show == "card0" then
	emu.require(client.Popups.Storms).card(root, ctx, st)
elseif show == "radar" or show == "radarwind" then
	local off = if show == "radarwind" then st.width / 2 + 30 else 420
	emu.require(client.StormChase)._radar(root, st, roblox.Vector3.new(st.x + off, 0, st.z + off * 0.4), if show == "radarwind" then 0.75 else 0)
elseif show == "radarcore" or show == "radarout" then
	emu.require(client.StormChase)._radar(root, st, roblox.Vector3.new(st.x + st.width / 2 + 15, 0, st.z), 0.9, if show == "radarcore" then 2.2 else nil, if show == "radarout" then (if process.env.LATE then s.ends else T + 48) else nil)
elseif show == "swept" or show == "over" or show == "swept0" then
	local got = if show == "swept0" then { coins = 0, xp = 0, gems = 0 } else { coins = 4350, xp = 120, gems = 5 }
	emu.require(client.Popups.Storms).endCard(ctx, if show == "over" then "over" else "swept", s, got, function() end, if show == "over" then nil elseif process.env.LATE then s.ends else T + 57)
elseif show == "buttons" then
	local a, b = emu.require(client.StormChase)._buttons(root)
	a.frame.Visible, b.frame.Visible = true, true
	a.badge.Visible = true
	a.frame.Position = UDim2.new(1, -110, 1, -18)
	b.frame.Position = UDim2.new(1, -200, 1, -18)
elseif show == "kit" or show == "kit2" then
	player:SetAttribute("Storm", if show == "kit2" then "4,1,1,2,9,1,1,0,0,0,0" else "0,0,0,0,0,0,1,0,0,0,0")
	emu.require(client.Popups.Storms).kit(ctx)
elseif show == "goals" then
	-- 37 hits (STORM CHASER given), four ratings seen, 12 cores.
	player:SetAttribute("Storm", "37,5,12,20,23,0,1,0,0,0,0,1")
	emu.require(client.Popups.Storms).goals(ctx)
elseif show == "ms" then
	emu.require(client.Popups.Storms).milestoneCard(ctx, process.env.MS or "chaser", function() end)
else
	local R = Rules.payFor(if show == "photo" then "photo" else show, EF, 3)
	emu.require(client.Popups.Storms).prizeCard(ctx, show, EF, R, if show == "photo" then 3 else nil, function() end)
end
if show ~= "card" and show ~= "card0" then
	Emu.resumeWaits()
end
for _, d in gui:GetDescendants() do
	if d:IsA("UIScale") and d.Parent ~= root and d.Parent.Name ~= "JackpotFit" and d.Parent.Name ~= "StormKit" and d.Parent.Name ~= "StormGoals" and d.Parent.Name ~= "StormEnd" then
		d.Scale = 1
	end
end
fs.writeFile("build/stormhud-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
print("ok " .. show)
