--!nocheck
-- Scrapyard Bowl on the HUD and in menus: the DERBY STARTING card (SHOW=card), the driver's card
-- in the lobby (lobby), at the lights (lights), in the match (hud, hit = with BIG HIT!), the
-- result cards (won = beat other players, third, crew = won against the Scrap Crew only), Crash
-- Callahan's rules card (rules), the big screen's face (screen, screenlobby, screenwin), the
-- DERBY GOALS panel (goals), a milestone card (ms, MS=demolisher|lastone|sparks|legend) and the
-- Most Wrecks board's face (board, board0 = no rows yet).
--   SHOW=<case> lune run tools/emulate/derbyhud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/empty.json out.png build/derbyhud-gui.json
--   (SIZE=844x390 for a phone on its side)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2

pcall(roblox.implementProperty, "Frame", "AbsoluteSize", function(inst)
	return inst:GetAttribute("EmuAbs") or Vector2.zero
end)
pcall(roblox.implementProperty, "Player", "UserId", function()
	return 1
end)
pcall(roblox.implementProperty, "Player", "DisplayName", function()
	return "You"
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "Derby" } do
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

local Rules = emu.require(SH.DerbyRules)
local show = process.env.SHOW or "hud"
-- A match's cars: me (#27) and the Scrap Crew, some hurt, some wrecked.
local m = Instance.new("Folder")
m.Name = "DerbyMatch"
local carsF = Instance.new("Folder")
carsF.Name = "Cars"
carsF.Parent = m
m.Parent = RS
local function car(id, num, col, health, out, uid, name)
	local c = Instance.new("Configuration")
	c.Name = id
	c:SetAttribute("Id", id)
	c:SetAttribute("Number", num)
	c:SetAttribute("Color", col)
	c:SetAttribute("Health", health)
	c:SetAttribute("Out", out)
	c:SetAttribute("Player", uid or 0)
	c:SetAttribute("Name", name)
	c:SetAttribute("Front", 0.3)
	c.Parent = carsF
end
local lobby = show == "lobby" or show == "screenlobby"
car("me", 27, "#1e88e5", if show == "lobby" then 100 else 63, false, 1, "You")
if not lobby then
	for i, cr in Rules.CREW do
		if i <= 7 then
			car("c" .. cr.number, cr.number, cr.color, ({ 100, 82, 0, 47, 15, 0, 91 })[i], ({ false, false, true, false, false, true, false })[i], 0, cr.name)
		end
	end
else
	car("p2", 9, "#e53935", 100, false, 2, "Rosa")
	car("p3", 51, "#43a047", 100, false, 3, "Max")
end
local ctx = { gui = root, toast = function() end, open = function() end, close = function() end }
local now = game.Workspace:GetServerTimeNow()
local Derby = emu.require(client.Derby)
if show == "card" then
	emu.require(client.Popups.Derby).card(root)
elseif show == "lobby" then
	Derby._hud("lobby", now + 24, "me")
elseif show == "lights" then
	Derby._hud("lights", now + 2.5, "me")
elseif show == "hud" or show == "hit" then
	Derby._hud("match", now + 131, "me")
	if show == "hit" then
		Derby._say("BIG HIT!", "#ffb300")
	end
elseif show == "won" or show == "third" or show == "crew" then
	local order = { { name = "You", number = 27, color = "#1e88e5", wrecks = 3 }, { name = "Mad Molly", number = 13, color = "#8e24aa", wrecks = 2 }, { name = "Rivet Rhonda", number = 44, color = "#1e88e5", wrecks = 1 } }
	if show == "third" then
		order = { { name = "SpeedyMcSpeedface", number = 9, color = "#e53935", wrecks = 4 }, { name = "Mad Molly", number = 13, color = "#8e24aa", wrecks = 2 }, { name = "You", number = 27, color = "#1e88e5", wrecks = 1 } }
	end
	local won = show ~= "third"
	local pay = Rules.payFor(true, if show == "won" then 1 else 0, if show == "won" then 2 else 1, won, show == "won")
	Derby.showResult({ op = "result", order = order, place = if won then 1 else 3, cars = 8, won = won, wrecks = if show == "third" then 1 else 3, pay = pay })
elseif show == "rules" then
	player:SetAttribute("DerbyNumber", 27)
	player:SetAttribute("DerbyKind", "wagon")
	emu.require(client.Popups.Derby).callahan(ctx, true)
elseif show == "goals" then
	player:SetAttribute("DerbyWins", 12)
	player:SetAttribute("DerbyWrecks", 31)
	player:SetAttribute("DerbyMs", 3)
	emu.require(client.Popups.Derby).goals(ctx)
elseif show == "ms" then
	emu.require(client.Popups.Derby).milestoneCard(ctx, process.env.MS or "demolisher", function() end)
elseif show == "board" or show == "board0" then
	-- The Most Wrecks board's face (560 x 300), as on the board by the pits.
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(560, 300)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.BackgroundColor3 = roblox.Color3.fromRGB(16, 19, 23)
	f.Parent = root
	local rows = { { n = "SpeedyMcSpeedface", w = 142 }, { n = "Rosa", w = 97 }, { n = "Max", w = 61 }, { n = "xX_CrashKing_Xx", w = 44 }, { n = "Bea", w = 30 }, { n = "TurboTom", w = 22 }, { n = "Lou", w = 9 }, { n = "Pip", w = 3 } }
	Derby._fillBoard(f, if show == "board" then game:GetService("HttpService"):JSONEncode(rows) else nil)
elseif string.sub(show, 1, 6) == "screen" then
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(880, 440)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.Parent = root
	local ph = if show == "screenlobby" then "lobby" elseif show == "screenwin" then "results" else "match"
	Derby._screen(f, ph, if ph == "lobby" then 21 else 96, { order = { { name = "Mad Molly" } } })
end
if show == "rules" then
	Emu.resumeWaits()
end
for _, d in gui:GetDescendants() do
	if d:IsA("UIScale") and d.Parent ~= root and d.Parent.Name ~= "JackpotFit" then
		d.Scale = 1
	end
end
fs.writeFile("build/derbyhud-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
print("ok " .. show)
