--!nocheck
-- The purchase splash (client/Popups/Bought).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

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
-- The purchase splash (client/Popups/Bought) for a car pack, a gem pack and three packs at once,
-- on a laptop, a phone sideways and a phone upright. For render.mjs:
--   lune run tools/emulate/bought.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/bought.json build/bought-<case>-<size>.png build/bought-<case>-<size>-gui.json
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
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local Bought = emu.require(client.Popups.Bought)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local CASES = {
	car = { { seq = 1, pack = "car-scatto", bucks = 400, coins = 0, parts = 0, car = "scatto" } },
	gems = { { seq = 1, pack = "bag", bucks = 6500, coins = 5000, parts = 40 } },
	three = {
		{ seq = 1, pack = "car-scatto", bucks = 400, coins = 0, parts = 0, car = "scatto" },
		{ seq = 2, pack = "bag", bucks = 1200, coins = 5000, parts = 40 },
		{ seq = 3, pack = "car-scatto", bucks = 400, coins = 0, parts = 0 },
	},
}
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for case, rows in CASES do
	if process.env.CASES and not string.find(process.env.CASES, case, 1, true) then
		continue
	end
	for name, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= name then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "Bought"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		Bought.show({ gui = root, open = function() end, toast = function() end }, rows, function() end)
		Emu.resumeWaits()
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/bought-{case}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/bought.json", serde.encode("json", { parts = {} }))
print("ok")
