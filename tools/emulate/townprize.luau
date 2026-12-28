--!nocheck
-- The Top Towns prize card (client/Popups/TownPrize).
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
-- The Top Towns prize card (client/Popups/TownPrize) for 1st (car, crates, gems, title), 2nd and
-- taking part (gems only), on a laptop, a phone sideways and a phone upright. For render.mjs:
--   lune run tools/emulate/townprize.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/townprize.json build/townprize-<case>-<size>.png build/townprize-<case>-<size>-gui.json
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
local TownPrize = emu.require(client.Popups.TownPrize)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local clock = 100
Emu.clock = function()
	return clock
end
-- The soft pictures by name, for render.mjs (one not uploaded yet counts as there).
local Tex = emu.require(game:GetService("ReplicatedStorage").Shared.AuraTextures)
for _, t in Tex do
	if t.id == 0 then
		t.id = 1
	end
end
-- (Real car meshes in the pictures, where build/meshes.json has them, and the model library with the
-- cars these cards show.)
Emu.fakeMeshPacks(emu)
local RS = game:GetService("ReplicatedStorage")
local Builder = emu.require(RS.Shared.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = lib
lib.Parent = RS
local function shelve(id)
	local m = id and not cars:FindFirstChild(id) and Builder.build(id, Color3.fromHex("#888888"))
	if m then
		m.Name = id
		m.Parent = cars
	end
end
-- CAR=<id>: the car it pays.
local CAR = process.env.CAR or "prism"
local CASES = {
	first = { 1, { car = CAR, bucks = 5000, crates = { diamond = 3 }, title = true, aura = "towncrown", trophy = "toptown", keep = "Top Town Champion" } },
	second = { 2, { car = CAR, bucks = 3000, crates = { diamond = 2 } } },
	joined = { 0, { bucks = 250 } },
}
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for case, c in CASES do
	if process.env.CASES and not string.find(process.env.CASES, case, 1, true) then
		continue
	end
	shelve(c[2].car)
	for name, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= name then
			continue
		end
		local W, H = wh[1], wh[2]
		table.clear(Emu.frames)
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "TownPrize"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		TownPrize.show({ gui = root, open = function() end, toast = function() end }, c[1], c[2], function() end)
		Emu.resumeWaits()
		-- Nothing is laid out here: the rays are told their size (the stage's), then stepped.
		for _, d in gui:GetDescendants() do
			if d.Name == "RarityBg" then
				local face = d.Parent.Parent
				local card = face.Parent
				d.AbsoluteSize = Vector2.new(card.Size.X.Offset - 20, card.Size.Y.Offset - 20)
				d.Probe.AbsoluteSize = Vector2.new(100, 100)
				for _, i in d:GetDescendants() do
					if i:IsA("ImageLabel") then
						i:SetAttribute("Key", "auratex:" .. i.Name)
					end
				end
			end
		end
		clock = 101.3
		for _, f in Emu.frames do
			if f.on then
				f.fn(1 / 60)
			end
		end
		clock = 100
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/townprize-{case}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/townprize.json", serde.encode("json", { parts = {} }))
print("ok")
