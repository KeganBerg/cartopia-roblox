--!nocheck
-- The story's cards (shared/Story "Meridian Nights") on the HUD, for render.mjs:
--   SHOW=talk|card|prize|race|lost|drift [WHO=maya|jett|mei|sal|gus] [QUEST=id] [CH=n] [RACE=jett1|jett2]
--   [SIZE=WxH] lune run tools/emulate/story.luau build/place.rbxl
--   node tools/emulate/render.mjs /tmp/web build/empty.json out.png build/story-gui.json   (SIZE=...)
-- talk: the talk card (client/StoryTalk) with WHO's face and a line; card: the STORY card
-- (client/Popups/Story); prize: Chapter 1's prize card (Popups/Jackpot); race/lost: the result
-- card after Jett's race (client/StoryRace).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2 = roblox.Instance, roblox.Vector2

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
for _, n in { "Town", "Kart", "LevelPicture", "StoryRace" } do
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
store.useGame.setState({ coins = 48250, bucks = 145, level = 12, cars = { { uid = "c1", model = "rover", color = "#1e88e5" } } })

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
root.Size = roblox.UDim2.fromOffset(W / sc, H / sc)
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

-- (The top stack's layout reads AbsolutePosition, which Lune has none of: a card stays where it's
-- made, the stack's first spot.)
emu.require(client.RacewayHud).layout = function() end
local Story = emu.require(SH.Story)
local show = process.env.SHOW or "talk"
if show == "talk" then
	local StoryTalk = emu.require(client.StoryTalk)
	local who = process.env.WHO or "maya"
	local FIRST = { maya = "story1a", jett = "story1d", mei = "story2a", sal = "story2c", gus = "story3c" }
	local q = Story.byId[process.env.QUEST or FIRST[who] or "story1a"]
	local line = q.talk.start[tonumber(process.env.LINE) or 2] or q.talk.start[1]
	StoryTalk._draw({ who = who, line = process.env.TEXT or line.line }, false)
elseif show == "card" then
	local Popup = emu.require(client.Popups.Story)
	Popup.card(root, { toast = function() end }, Story.byId[process.env.QUEST or "story1a"])
elseif show == "prize" then
	local Popup = emu.require(client.Popups.Story)
	Popup.prize({ gui = root, toast = function() end, open = function() end }, tonumber(process.env.CH) or 1, function() end)
	Emu.resumeWaits()
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Parent ~= root and d.Parent.Name ~= "JackpotFit" then
			d.Scale = 1
		end
	end
elseif show == "race" or show == "lost" then
	local SR = emu.require(SH.StoryRace)
	local r = SR.byId[process.env.RACE or "jett1"]
	local StoryRace = emu.require(client.StoryRace)
	if r.kind == "drift" then
		local rival = math.floor(r.target * 1000)
		StoryRace._card(show == "race", r.id, if show == "race" then rival + 300 else rival - 4600, rival)
	else
		local rival = math.floor(r.time * 1000)
		StoryRace._card(show == "race", r.id, if show == "race" then rival - 6420 else rival + 3870, rival)
	end
elseif show == "drift" then
	local SR = emu.require(SH.StoryRace)
	local StoryRace = emu.require(client.StoryRace)
	StoryRace._drift(SR.byId.jett2, 7.4, 21)
end
fs.writeFile("build/story-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
print("ok " .. show)
