--!nocheck
-- The Daily Treasure Hunt's screens (client/Panels/Hunt, client/Popups/TreasureHunt, the
-- TREASURE HUNT button in Daily Rewards' header): the map card before the dig (out of the circle,
-- in it with clue 2, the smaller circle), after it, the PRIZES tab; the chest prize cards (Wooden,
-- Gold on a 7-day streak, Diamond) and the milestone cards (title, aura, car); on a laptop and a
-- phone on its side.
--   lune run tools/emulate/huntcards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/huntcards.json out.png build/huntcards-<case>-<laptop|mac|phone>-gui.json
--   (SIZE=1440x740 for the window, 844x390 for the phone; CASES=map,prizes picks some)
-- (A ViewportFrame's chest isn't drawn by render.mjs: tools/emulate/huntchest.luau pictures the
-- same model from the same camera.)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Vector3, CFrame = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Vector3, roblox.CFrame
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
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local Hunt = emu.require(RS.Shared.TreasureHunt)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
-- A character standing somewhere (the map's YOU dot and how far).
local character = Instance.new("Model")
character.Name = "Player1"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Parent = character
character.Parent = game.Workspace
player.Character = character

local now = game.Workspace:GetServerTimeNow()
local today = Hunt.dayOf(now)
local spot = Hunt.spotFor(today)
local cx, cz, r = Hunt.area(today)
local function standAt(x, z)
	root.CFrame = CFrame.new(x, spot.y + 3, z)
end
local function record(rec)
	player:SetAttribute("Hunt", Hunt.encode(Hunt.clean(rec)))
end

local Panel = emu.require(client.Panels.Hunt)
local Prize = emu.require(client.Popups.TreasureHunt)
local Login = emu.require(client.Panels.Login)

local CASES = {
	-- the map, 900 studs from the circle's edge, a 3-day streak, 5 found
	map = function(ctx)
		standAt(cx + r + 900, cz + 300)
		record({ day = today - 1, run = 3, best = 4, total = 5, ms = 0 })
		return Panel.open(ctx)
	end,
	-- inside the circle: clue 2
	inside = function(ctx)
		standAt(cx, cz)
		record({ day = today - 1, run = 6, best = 6, total = 9, ms = 1 })
		return Panel.open(ctx)
	end,
	-- 10 minutes in the circle: the smaller one
	small = function(ctx)
		standAt(cx + 20, cz - 10)
		player:SetAttribute("HuntHint", today)
		record({ day = today - 1, run = 6, best = 6, total = 9, ms = 1 })
		local o = Panel.open(ctx)
		player:SetAttribute("HuntHint", nil)
		return o
	end,
	-- dug today
	dug = function(ctx)
		standAt(spot.x, spot.z)
		record({ day = today, run = 7, best = 7, total = 26, ms = 3 })
		return Panel.open(ctx)
	end,
	prizes = function(ctx)
		record({ day = today - 1, run = 3, best = 4, total = 26, ms = 3 })
		return Panel.open(ctx, "prizes")
	end,
	wooden = function(ctx)
		return Prize.show(ctx, { tier = "wooden", run = 2, total = 3, milestones = {}, streak = false }, function() end)
	end,
	gold = function(ctx)
		return Prize.show(ctx, { tier = "gold", run = 7, total = 8, milestones = { 1 }, streak = true }, function() end)
	end,
	diamond = function(ctx)
		return Prize.show(ctx, { tier = "diamond", run = 3, total = 12, milestones = {}, streak = false }, function() end)
	end,
	silver = function(ctx)
		return Prize.show(ctx, { tier = "silver", run = 1, total = 2, milestones = {}, streak = false }, function() end)
	end,
	title = function(ctx)
		return Prize.milestone(ctx, 1, function() end)
	end,
	aura = function(ctx)
		return Prize.milestone(ctx, 2, function() end)
	end,
	-- Daily Rewards with the TREASURE HUNT button in its header
	login = function(ctx)
		record({ day = today - 1, run = 3, best = 4, total = 5, ms = 0 })
		return Login.open(ctx)
	end,
}
local SIZES = { laptop = { 1280, 720 }, mac = { 1440, 740 }, phone = { 844, 390 } }
for case, fn in CASES do
	if process.env.CASES and not table.find(string.split(process.env.CASES, ","), case) then
		continue
	end
	for name, wh in SIZES do
		local W, H = wh[1], wh[2]
		if not game.Workspace.CurrentCamera then
			game.Workspace.CurrentCamera = Instance.new("Camera")
		end
		game.Workspace.CurrentCamera.ViewportSize = Vector2.new(W, H)
		local gui = Instance.new("ScreenGui")
		gui.Name = "Cartopia"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		local hudRoot = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = hudRoot })
		pcall(function()
			hudRoot.AbsoluteSize = Vector2.new(W, H)
		end)
		local ctx = { gui = hudRoot, open = function() end, toast = function() end, close = function() end }
		local ok, err = pcall(fn, ctx)
		if not ok then
			print(`{case}: {err}`)
		end
		Emu.resumeWaits()
		-- (The harness doesn't step tweens: pop-ins are run to the end, the card's own fit kept.)
		for _, d in gui:GetDescendants() do
			if d:IsA("UIScale") and d.Parent ~= hudRoot and d.Parent.Name ~= "JackpotFit" then
				d.Scale = 1
			end
		end
		fs.writeFile(`build/huntcards-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/huntcards.json", serde.encode("json", { parts = {} }))
print("ok")
