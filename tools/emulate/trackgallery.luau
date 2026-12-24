--!nocheck
-- The Race menu's Player Tracks page (client/RacePages/Track) with a few shared tracks, on a laptop
-- and a phone on its side, inside a race-menu-sized panel.
--   lune run tools/emulate/trackgallery.luau build/place.rbxl
-- writes build/trackgallery-<laptop|phone>-gui.json.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, UDim2, Color3, Vector2 = roblox.Instance, roblox.UDim2, roblox.Color3, roblox.Vector2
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
for _, n in { "Town", "Kart", "LevelPicture", "TrackLab", "LapRace" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local TrackKit = emu.require(game:GetService("ReplicatedStorage").Shared.TrackKit)
local Page = emu.require(client.RacePages.Track)

-- Three tracks: the sample oval, one with a long straight and a loop, and a figure of eight-ish.
local function track(extra)
	local p = TrackKit.sample()
	if extra == "loop" then
		for _, q in p do
			if q.x == 5 and (q.z == 6 or q.z == 7) then
				q.k = "_"
			end
		end
		local keep = {}
		for _, q in p do
			if q.k ~= "_" then
				table.insert(keep, q)
			end
		end
		table.insert(keep, { k = "loop", x = 5, z = 6, r = 0 })
		p = keep
	end
	return TrackKit.encode(p)
end
local tracks = {
	{ code = "BKTRZ", name = "THUNDER CANYON", th = "desert", maker = "Kegan", stars = 4.6, cnt = 31, plays = 412, p = track(), best = { n = "Zoe", ms = 38120 } },
	{ code = "MXQPL", name = "FROSTY LOOP", th = "snow", maker = "Rob", stars = 4.1, cnt = 12, plays = 96, p = track("loop") },
	{ code = "ZZTVB", name = "NEON RUSH", th = "neon", maker = "Lola", stars = nil, cnt = 0, plays = 3, p = track(), mine = true },
	{ code = "CDFGH", name = "LUCKY RACEWAY", th = "raceway", maker = "Tess", stars = 3.8, cnt = 7, plays = 54, p = track("loop") },
}
local api = { start = function() end }
for name, wh in { laptop = { 1280, 720, 960, 430 }, phone = { 844, 390, 600, 250 } } do
	local W, H, pw, ph = wh[1], wh[2], wh[3], wh[4]
	local gui = Instance.new("ScreenGui")
	gui.Name = "Gallery"
	gui.Parent = player.PlayerGui
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundColor3 = Color3.fromRGB(26, 44, 86)
	panel.Size = UDim2.fromOffset(pw + 40, ph + 120)
	panel.Position = UDim2.fromOffset((W - pw - 40) / 2, (H - ph - 120) / 2)
	panel.Parent = gui
	local page = Instance.new("Frame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.Position = UDim2.fromOffset(20, 70)
	page.Size = UDim2.fromOffset(pw, ph)
	page.Parent = panel
	pcall(function()
		page.AbsoluteSize = Vector2.new(pw, ph)
	end)
	-- CASE=mine: the MINE tab with your progress strip; else HOT with a Track of the Week first.
	if process.env.CASE == "mine" then
		Page._draw(page, api, { tracks = { tracks[3] }, made = { n = tonumber(process.env.MADE) or 37, w = 0, coins = 425, cap = 1000, builder = 100, wrap = 1000 } }, "mine")
	else
		local champ = table.clone(tracks[4])
		champ.champ = true
		Page._draw(page, api, { tracks = tracks, prize = 690, left = 10, champ = champ }, "hot")
	end
	Emu.resumeWaits()
	fs.writeFile(`build/trackgallery-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
	gui:Destroy()
end
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))
print("ok gallery")
