--!nocheck
-- The Welcome back menu (client/Panels/Welcome): a full list of shops (more rows than the screen
-- has room for), huge rewards, a short list, one shop; on a laptop, a 1440x740 window and a phone
-- on its side. (clicks.luau's "welcome" has nothing waiting in its town, so it steps aside there.)
--   lune run tools/emulate/welcomeback.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/welcomeback.json out.png build/welcomeback-<case>-<laptop|mac|phone>-gui.json
--   (SIZE=1440x740 for the window, 844x390 for the phone)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2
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
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")

local Ui = emu.require(client.Ui)
local store = emu.require(RS.Shared.Game.store)
local Welcome = emu.require(client.Panels.Welcome)

local function jobs(k, defs)
	local out = {}
	for i, d in defs do
		table.insert(out, { def = d, n = 1 + i % 3, coins = math.floor(640 * k / i) })
	end
	return out
end
local MANY = { "arcade", "carwash", "muffler", "tires", "lube", "pizza" }
local CASES = {
	many = { races = 10, r = { jobs = jobs(1, MANY), coins = 1350, parts = 21, xp = 457, collected = 6, cleared = 2, filled = 1 } },
	huge = { races = 1, r = { jobs = jobs(9000, MANY), coins = 128456000, parts = 12650, xp = 1204570, collected = 6, cleared = 0, filled = 0 } },
	short = { races = 0, r = { jobs = jobs(1, { "arcade", "carwash" }), coins = 980, parts = 0, xp = 40, collected = 2, cleared = 0, filled = 0 } },
	one = { races = 0, r = { jobs = jobs(1, { "pizza" }), coins = 60, parts = 0, xp = 0, collected = 1, cleared = 0, filled = 0 } },
}
local data = emu.require(RS.Shared.Game.data)
for _, c in CASES do
	for i = #c.r.jobs, 1, -1 do
		local ok, d = pcall(data.buildingDef, c.r.jobs[i].def)
		if not (ok and d and d.id == c.r.jobs[i].def) then
			error(`no building "{c.r.jobs[i].def}"`)
		end
	end
end
local SIZES = { laptop = { 1280, 720 }, mac = { 1440, 740 }, phone = { 844, 390 } }
for case, c in CASES do
	for name, wh in SIZES do
		local W, H = wh[1], wh[2]
		if not game.Workspace.CurrentCamera then
			game.Workspace.CurrentCamera = Instance.new("Camera")
		end
		game.Workspace.CurrentCamera.ViewportSize = Vector2.new(W, H)
		local gui = Instance.new("ScreenGui")
		gui.Name = "Cartopia"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1.3)
		local hudRoot = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = hudRoot })
		pcall(function()
			hudRoot.AbsoluteSize = Vector2.new(W, H)
		end)
		store.readyRewards = function()
			return c.r
		end
		local st = store.useGame.getState()
		store.useGame.setState({ fuel = 0, boosts = { firstWin = st.boosts and st.boosts.firstWin or {}, welcome = c.races, streak = 0 } })
		Welcome.open({ gui = hudRoot, open = function() end, toast = function() end, close = function() end }, 7 * 60000)
		Emu.resumeWaits()
		for _, d in gui:GetDescendants() do
			if d:IsA("UIScale") and d.Parent ~= hudRoot then
				d.Scale = 1
			end
		end
		fs.writeFile(`build/welcomeback-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/welcomeback.json", serde.encode("json", { parts = {} }))
print("ok")
