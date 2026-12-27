--!nocheck
-- The cliff lab's screens (client/CliffLab's signal, timer and talking cards, client/Popups/LabWheel)
-- on a laptop, a phone sideways and a phone upright, and its board of best times.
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
--   lune run tools/emulate/labcards.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/labcards.json build/labcards-<id>-<size>.png build/labcards-<id>-<size>-gui.json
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
local Lab = emu.require(client.CliffLab)
local Wheel = emu.require(client.Popups.LabWheel)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for _, id in { "signal", "timer", "speech", "wheel", "wheelset", "board" } do
	for name, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= name then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "LabCards"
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
		if id == "signal" then
			Lab.signalCard(root, function() end).show("SLS", nil)
		elseif id == "timer" then
			Lab.timerCard(root, "Magnet Mile", "#ff6b6b", "🥇 Gold 28.00", "LET GO").set("21.46")
		elseif id == "board" then
			-- (Its wall face as a flat frame, 34 x 19 studs at 30 pixels each.)
			local wall = Ui.new("Frame", { Name = "Wall", BackgroundTransparency = 1, Parent = root })
			Ui.new("Frame", { Name = "Times", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / sc / 2, H / sc / 2), Size = UDim2.fromOffset(1020, 570), BackgroundColor3 = Color3.fromHex("#141a24"), Parent = wall })
			Lab.timesBoard(wall, {
				feather = { { name = "Kaykay2011", ms = 7420 }, { name = "ALongerPlayerName99", ms = 7990 } },
				magnet = { { name = "TurboTim_9", ms = 24310 } },
				flip = { { name = "BloxQueen", ms = 101250 }, { name = "Zipzap77", ms = 112000 } },
			}, { feather = 8120, magnet = 27310 }, { magnet = true })
		elseif id == "speech" then
			local longest = ""
			for _, l in emu.require(game:GetService("ReplicatedStorage").Shared.CliffLab).LOGS do
				local w = l.text or l.words or l[2] or ""
				if #w > #longest then
					longest = w
				end
			end
			Lab.speech(root, "Dr. Ines Halloran, 1986", longest)
		else
			Wheel.wheel(ctx, nil, if id == "wheelset" then { "magnet", "flip" } else {}, nil)
		end
		if id ~= "speech" then
			Emu.resumeWaits()
		end
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/labcards-{id}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/labcards.json", serde.encode("json", { parts = {} }))
print("ok")
