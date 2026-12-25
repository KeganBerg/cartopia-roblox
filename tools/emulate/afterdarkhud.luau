--!nocheck
-- After Dark on the HUD and in menus: the AFTER DARK card (SHOW=card), the drift battle bar
-- (hud), the result cards (won = paid, won6 = past the night's five paid wins, lost), the Street
-- Rep card (rep at Newcomer, rep3 at Respected, rep4 at the top), each rank's prize card
-- (prize1..prize4), and the sign's face by the box (sign, sign0 with no one on the board yet); the
-- rival races' result cards (rwon = an Owl's first win, ragain = paid again, rfun = for fun, rlost
-- = lost in a slow car, rnova = beating Nova), Nova's prize card (nova) and a flyer (flyer, flyert
-- with the TONIGHT sticker).
--   SHOW=<case> lune run tools/emulate/afterdarkhud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/empty.json out.png build/afterdarkhud-gui.json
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
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "StoryRace", "AfterDark", "AfterDarkRace", "CarOfTheNight" } do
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
local AD = emu.require(SH.AfterDark)
local show = process.env.SHOW or "card"
local ctx = { gui = root, toast = function() end, open = function() end, close = function() end }
if show == "card" then
	local Popup = emu.require(client.Popups.AfterDark)
	Popup.card(root, ctx, AD.byId[process.env.SPOT or "diner"])
elseif show == "hud" then
	emu.require(client.AfterDarkBattle)._hud(3, 486, 17)
elseif show == "won" or show == "won6" or show == "lost" then
	local owl = AD.OWLS[3]
	local e = { op = if show == "lost" then "lost" else "won", owl = 3, target = owl.target, pts = if show == "lost" then 512 else 845 }
	if show == "won" then
		e.coins, e.xp, e.rep = AD.DRIFT_PRIZE.coins, AD.DRIFT_PRIZE.xp, AD.REP.drift
	end
	emu.require(client.AfterDarkBattle)._card(e)
elseif string.sub(show, 1, 3) == "rep" then
	local n = tonumber(string.sub(show, 4)) or 0
	player:SetAttribute("AfterDarkRep", if n == 0 then 20 elseif n >= 4 then 410 else AD.RANKS[n].rep + 40)
	player:SetAttribute("AfterDarkWins", 3)
	player:SetAttribute("AfterDarkUp", if n >= 4 then 6 else n + 1)
	player:SetAttribute("AfterDarkBeat", if n >= 4 then 5 else n)
	emu.require(client.Popups.AfterDark).rep(ctx)
elseif string.sub(show, 1, 5) == "prize" then
	emu.require(client.Popups.AfterDark).prize(ctx, tonumber(string.sub(show, 6)) or 1, function() end)
elseif show == "rwon" or show == "ragain" or show == "rfun" or show == "rlost" or show == "rnova" then
	local ADR = emu.require(SH.AfterDarkRace)
	local ix = if show == "rnova" then ADR.NOVA_IX elseif show == "rlost" then 4 else 2
	local id = ADR.id(AD.byId.docks, ix)
	local r = ADR.byId[id]
	local rival = math.floor(r.time * 1000)
	local e = { op = if show == "rlost" then "lost" else "won", id = id, ix = ix, rival = rival, ms = if show == "rlost" then rival + 3420 else rival - 2180 }
	if show == "rwon" then
		e.coins, e.xp, e.rep, e.first = 2000, 120, ADR.REP.first, true
	elseif show == "ragain" then
		e.coins, e.xp, e.rep = 500, 40, ADR.REP.again
	elseif show == "rfun" then
		e.coins, e.xp, e.rep = 0, 0, 0
	elseif show == "rnova" then
		e.coins, e.xp, e.rep, e.first, e.nova = 0, 0, ADR.REP.nova, true, true
	end
	emu.require(client.AfterDarkRace)._card(e)
elseif show == "nova" then
	emu.require(client.Popups.AfterDark).nova(ctx, function() end)
elseif show == "cotn" or show == "cotn0" or show == "cotnwon" or show == "cotnstop" then
	-- Car of the Night: its card (cotn with tonight's cars, cotn0 with none yet) and the winner's
	-- card (cotnwon; cotnstop on the fifth win, with SHOWSTOPPER).
	local Popup = emu.require(client.Popups.CarOfTheNight)
	player.UserId = 7
	if show == "cotn" then
		Popup.card(ctx, { rows = {
			{ 3, "SpeedyMcSpeedface", "kaze", "#e53935", 4 },
			{ 7, "kbergy", "kaze", "#1e88e5", 2 },
			{ 9, "Rosa", "kaze", "#ffb020", 2 },
			{ 11, "NightRider_2009", "kaze", "#8e24aa", 0 },
			{ 12, "Ola", "kaze", "#43a047", 0 },
		} }, if process.env.VOTED then 9 else nil)
	elseif show == "cotn0" then
		Popup.card(ctx, { rows = {} })
	else
		Popup.won(ctx, { coins = 1500, xp = 100, gems = 50, wins = if show == "cotnstop" then 5 else 1, stopper = show == "cotnstop", model = "kaze", color = "#1e88e5" }, function() end)
	end
elseif show == "flyer" or show == "flyert" then
	local face = Instance.new("Frame")
	face.Size = UDim2.fromOffset(300, 400)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.BackgroundTransparency = 1
	face.Parent = root
	emu.require(client.AfterDarkFlyers).face(face, AD.PINK, show == "flyert")
elseif show == "sign" or show == "sign0" then
	if show == "sign" then
		game.Workspace:SetAttribute("AfterDarkBoard", serde.encode("json", { night = 1, rows = { { "SpeedyMcSpeedface", 1240 }, { "Rosa", 980 }, { "kbergy", 845 } } }))
	end
	local face = Instance.new("Frame")
	face.Size = UDim2.fromOffset(600, 420)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.BackgroundTransparency = 1
	face.Parent = root
	emu.require(client.AfterDarkBattle)._signFace(face)
end
-- (The AFTER DARK card and the result cards close themselves on a timer: drawn before it runs.)
if show ~= "card" and show ~= "won" and show ~= "won6" and show ~= "lost" and string.sub(show, 1, 1) ~= "r" or string.sub(show, 1, 3) == "rep" then
	Emu.resumeWaits()
end
-- (The harness doesn't step tweens: pop-ins are run to the end, the card's own fit kept.)
for _, d in gui:GetDescendants() do
	if d:IsA("UIScale") and d.Parent ~= root and d.Parent.Name ~= "JackpotFit" then
		d.Scale = 1
	end
end
fs.writeFile("build/afterdarkhud-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
print("ok " .. show)
