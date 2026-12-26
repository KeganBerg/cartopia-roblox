--!nocheck
-- The level-up splash (client/Popups/LevelUp) on a laptop, a phone sideways and a phone upright.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

-- The pop-up queue shows one level-up a session, so with no SIZE each size is a run of its own.
if not process.env.SIZE then
	for _, size in { "laptop", "sideways", "upright" } do
		local env = table.clone(process.env)
		env.SIZE = size
		local r = process.exec("lune", { "run", "tools/emulate/levelup.luau", process.args[1] or "build/place.rbxl" }, { env = env })
		if not r.ok then
			print(r.stdout, r.stderr)
			process.exit(1)
		end
	end
	print("ok")
	process.exit(0)
end

local signals = {}
local function signalFor(inst, name)
	local key = tostring(inst:GetDebugId()) .. name
	local s = signals[key]
	if s then
		return s
	end
	local fns = {}
	s = { fns = fns }
	function s:Connect(fn)
		local c = { Connected = true }
		fns[c] = fn
		function c:Disconnect()
			fns[c] = nil
		end
		return c
	end
	function s:Once(fn)
		return s:Connect(fn)
	end
	function s:Wait() end
	function s:Fire(...)
		for _, fn in table.clone(fns) do
			fn(...)
		end
	end
	signals[key] = s
	return s
end
for _, pair in { { "GuiButton", "Activated" }, { "GuiButton", "MouseButton1Down" }, { "GuiButton", "MouseButton1Up" }, { "GuiObject", "MouseEnter" }, { "GuiObject", "MouseLeave" } } do
	pcall(roblox.implementProperty, pair[1], pair[2], function(inst)
		return signalFor(inst, pair[2])
	end)
end
pcall(roblox.implementMethod, "Instance", "GetDebugId", function(inst)
	local id = inst:GetAttribute("__dbg")
	if not id then
		id = tostring(math.random(1, 1e9))
		inst:SetAttribute("__dbg", id)
	end
	return id
end)

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
-- The level-up splash (client/Popups/LevelUp) at three screen sizes, for render.mjs:
--   SIZE=laptop|sideways|upright lune run tools/emulate/levelup.luau build/place.rbxl (one size a run:
--   the pop-up queue shows one level-up per session)
--   node tools/emulate/render.mjs <web> build/levelup.json build/levelup-<size>.png build/levelup-<size>-gui.json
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
-- (The player first: modules read Players.LocalPlayer when required, e.g. client/Picking.)
local player = Instance.new("Player")
-- The loading screen has lifted (ReplicatedFirst/Loading says so in the game): until then the HUD
-- and every menu on it stay hidden (client/Picking), and a preview would picture nothing.
player:SetAttribute("CoverLifted", true)
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)
local LevelUp = emu.require(client.Popups.LevelUp)
-- The flashing-lights warning is answered: until then the pop-up queue holds everything else back.
emu.require(client.Popups.Kit).launched()
local from = tonumber(process.env.LEVEL_FROM or "7")
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for name, wh in SIZES do
	if process.env.SIZE and process.env.SIZE ~= name then
		continue
	end
	local W, H = wh[1], wh[2]
	local cam = Instance.new("Camera")
	cam.ViewportSize = Vector2.new(W, H)
	game.Workspace.CurrentCamera = cam
	local gui = Instance.new("ScreenGui")
	gui.Name = "LevelUp"
	gui.Parent = player.PlayerGui
	-- As the HUD lays it out (client/Hud fit): one root at the web's 1280x800, scaled to the screen.
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
	local backdrop = Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#5b6b52"), BorderSizePixel = 0, Parent = gui })
	local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
	Ui.new("UIScale", { Scale = sc, Parent = root })
	pcall(function()
		root.AbsoluteSize = Vector2.new(W, H)
	end)
	store.useGame.setState({ level = from + 1, levelUp = { from = from, to = from + 1, coins = 800, bucks = 25 } })
	LevelUp.start({ gui = root, open = function() end })
	Emu.resumeWaits()
	local nodes = Gui.dump(gui, W, H)
	fs.writeFile(`build/levelup-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
	store.useGame.setState({ levelUp = nil })
	gui:Destroy()
	Emu.resumeWaits()
end
fs.writeFile("build/levelup.json", serde.encode("json", { parts = {} }))
print("ok")
