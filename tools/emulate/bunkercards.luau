--!nocheck
-- Bunker 9's cards (client/Popups/Bunker): the hatch's code dials, the junction board and the
-- command door's keypad, on a laptop, a phone sideways and a phone upright.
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
-- For render.mjs:
--   lune run tools/emulate/bunkercards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/bunkercards.json out.png build/bunkercards-<id>-<size>-gui.json
-- ids: hatch (two codes heard, one dial set), board (as it starts), boardlit (fixed), keypad (two typed)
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
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)
local Cards = emu.require(client.Popups.Bunker)
local Bk = emu.require(game:GetService("ReplicatedStorage").Shared.Bunker)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
local function fixed()
	local path = { { 2, 1, 10 }, { 2, 2, 9 }, { 1, 2, 6 }, { 1, 3, 10 }, { 1, 4, 12 }, { 2, 4, 5 }, { 3, 4, 3 }, { 3, 5, 10 } }
	local turns = {}
	for r = 1, Bk.WIRE.rows do
		turns[r] = table.clone(Bk.WIRE.start[r])
	end
	for _, p in path do
		for t = 0, 3 do
			if bit32.band(Bk.ends(Bk.WIRE.tiles[p[1]][p[2]], t), p[3]) == p[3] then
				turns[p[1]][p[2]] = t
				break
			end
		end
	end
	return turns
end
for _, id in { "hatch", "board", "boardlit", "keypad" } do
	for name, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= name then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "Bunker"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		store.useGame.setState({ level = 12 })
		local ctx = { gui = root, open = function() end, toast = function() end }
		if id == "hatch" then
			Cards.hatch(ctx, nil, nil, { true, true, false }, { { 4, 7, 2 }, { 0, 0, 0 }, { 0, 0, 0 } })
		elseif id == "board" then
			Cards.wiring(ctx, nil, nil)
		elseif id == "boardlit" then
			Cards.wiring(ctx, nil, nil, fixed())
		else
			Cards.keypad(ctx, nil, nil, { 1, 9 })
		end
		Emu.resumeWaits()
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/bunkercards-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/bunkercards.json", serde.encode("json", { parts = {} }))
print("ok")
