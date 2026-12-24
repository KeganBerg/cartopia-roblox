--!nocheck
-- The Explorer's Book menu (client/Panels/Book), the NEW PAGE card and the Warp row, for render.mjs:
--   lune run tools/emulate/book.luau build/place.rbxl   TAB=<chapter|prizes> FOUND=<0..1> SIZE=<WxH> SHOW=menu|card|warp
--   node tools/emulate/render.mjs <web> build/empty.json build/book.png build/book-gui.json  (SIZE=...)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2 = roblox.Instance, roblox.Vector2

-- (Lune works out no AbsoluteSize: PAGES_W = the page grid's width on screen in px, measured off a
-- first render, so the cards stretch to fill their rows as Book's fit() does in the game.)
pcall(roblox.implementProperty, "Frame", "AbsoluteSize", function(inst)
	if inst.Name == "Pages" then
		return Vector2.new(tonumber(process.env.PAGES_W) or 0, 0)
	end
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
for _, n in { "Town", "Kart", "LevelPicture", "ExplorerBook" } do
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
store.useGame.setState({ coins = 48250, bucks = 145, level = 30 })

local W, H = 1366, 768
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "^(%d+)x(%d+)$")
	W, H = tonumber(w), tonumber(h)
end
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam

-- Some of the pages found (FOUND = the share, every n-th page), a few of them since the last read.
local Book = emu.require(SH.ExplorerBook)
local share = tonumber(process.env.FOUND) or 0.5
local pages, t = {}, 1766000000
for i, p in Book.PAGES do
	if share >= 1 or (share > 0 and (i * 7) % 10 < share * 10) then
		pages[p.id] = t + i * 3600
	end
end
player:SetAttribute("Book", Book.encode(pages))
player:SetAttribute("BookSeen", t + 60 * 3600)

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
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))

local show = process.env.SHOW or "menu"
if show == "menu" then
	local Panel = emu.require(client.Panels.Book)
	Panel.open({ gui = root, close = function() end, toast = function() end, open = function() end, panel = function() return "book" end }, process.env.TAB)
	Emu.resumeWaits()
elseif show == "card" then
	-- (The top stack's layout reads AbsolutePosition, which Lune has none of: the card stays where
	-- it's made, the stack's first spot.)
	emu.require(client.RacewayHud).layout = function() end
	local BookPage = emu.require(client.Popups.BookPage)
	-- N new pages (1: one page's own picture and name).
	local ids = {}
	for i = 1, tonumber(process.env.N) or 1 do
		table.insert(ids, Book.PAGES[i * 5].id)
	end
	-- (Not resumeWaits: that would run its 5 s timer and shrink it away.)
	BookPage.card(root, { open = function() end }, ids, 2500 * #ids)
elseif show == "prize" then
	-- PRIZE=book or chapter:<id>: the prize card (Jackpot).
	local BookPage = emu.require(client.Popups.BookPage)
	BookPage.prize({ gui = root, toast = function() end, open = function() end }, process.env.PRIZE or "book", function() end)
	Emu.resumeWaits()
	-- (The harness doesn't step tweens: pop-ins are run to the end, the card's own fit kept.)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Parent ~= root and d.Parent.Name ~= "JackpotFit" then
			d.Scale = 1
		end
	end
end
fs.writeFile("build/book-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
print("ok " .. show)
