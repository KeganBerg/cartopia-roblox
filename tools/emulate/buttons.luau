--!nocheck
-- A gallery of the shared buttons and tabs (client/Ui) at rest, picked and held down, for
-- render.mjs: dark tabs (the Cars menu), light tabs, buy/colour/close buttons.
--
--   lune run tools/emulate/buttons.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/buttons.json build/buttons.png build/buttons-gui.json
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
local W, H = 900, 520
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")

local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local gui = Instance.new("ScreenGui")
gui.Name = "Buttons"
gui.Parent = player.PlayerGui
local bg = Ui.new("Frame", { Name = "Bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#1d2b44"), BorderSizePixel = 0, Parent = gui })
local sheet = Ui.new("Frame", { Name = "Sheet", Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 1, -150), BackgroundColor3 = Ui.SHEET, BorderSizePixel = 0, Parent = bg })
local TABS = { { id = "garage", label = "🚗 My Cars" }, { id = "shop", label = "🏷 For Sale" }, { id = "book", label = "📖 Collection" }, { id = "cards", label = "🃏 Call Cards" } }
local dark = Ui.tabs(bg, TABS, "book", function() end, { dark = true, position = UDim2.fromOffset(0, 20), size = UDim2.new(1, 0, 0, 52) })
local light = Ui.tabs(sheet, TABS, "shop", function() end, { position = UDim2.fromOffset(0, 10) })
-- Held down: what UIMotion's press tween ends on (the emulator has no tweens or sizes for it).
local UIMotion = emu.require(client.UIMotion)
local function press(face)
	local B = UIMotion.Button
	if face.Name == "Face" and face.Position.Y.Offset < 0 then
		-- A raised face presses straight down onto its base.
		face.Position = UDim2.new(face.Position.X.Scale, face.Position.X.Offset, 0, 0)
		return
	end
	face.Position += UDim2.fromOffset(0, B.pressDown)
	local s = face:FindFirstChild("UIMotionScale") or Instance.new("UIScale")
	s.Name = "UIMotionScale"
	s.Scale = B.pressScale
	s.Parent = face
	if UIMotion.pressed then
		UIMotion.pressed(face, true)
	end
end
-- Hold one tab down in each row.
press(dark:FindFirstChild("shop").Face)
press(light:FindFirstChild("book").Face)
local x = 20
for i, kind in { "green", "garage", "grey" } do
	local s, f = Ui.buy({ Position = UDim2.fromOffset(x, 100), Size = UDim2.fromOffset(150, 44), Parent = sheet }, `Buy {i}`, kind, function() end)
	if i == 2 then
		press(f)
	end
	x += 170
end
local s, f = Ui.button({ Position = UDim2.fromOffset(20, 170), Size = UDim2.fromOffset(160, 48), Parent = sheet }, "shop", function() end, { text = "Shop" })
local s2, f2 = Ui.button({ Position = UDim2.fromOffset(200, 170), Size = UDim2.fromOffset(160, 48), Parent = sheet }, "shop", function() end, { text = "Shop (held)" })
press(f2)
Ui.closeButton({ Position = UDim2.fromOffset(400, 172), Size = UDim2.fromOffset(44, 44), Parent = sheet }, function() end)
Emu.resumeWaits()
local nodes = Gui.dump(gui, W, H)
fs.writeFile("build/buttons.json", serde.encode("json", { parts = {} }))
fs.writeFile("build/buttons-gui.json", serde.encode("json", { nodes = nodes, bubbles = {} }))
print("ok")
