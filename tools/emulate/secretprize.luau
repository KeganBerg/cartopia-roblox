--!nocheck
-- The secrets' prize cards (client/Popups/SecretPrize), each secret's, on a laptop, a phone sideways
-- and a phone upright.
-- FILM=<first>,<last>,<frames a second> writes the moving background as well: one gui file a frame
-- (build/film/<id>-<size>-<n>.json). LOOK=rays shows Station 13's with the ordinary rays.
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
--   lune run tools/emulate/secretprize.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/secretprize.json build/secretprize-<id>-<size>.png build/secretprize-<id>-<size>-gui.json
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
local SecretPrize = emu.require(client.Popups.SecretPrize)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local film = process.env.FILM and string.split(process.env.FILM, ",")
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
if process.env.LOOK == "rays" then
	Tex.tunnelwalls.id = 0
end
-- (Real car meshes in the pictures, where build/meshes.json has them, and the model library with the
-- cars these cards show.)
Emu.fakeMeshPacks(emu)
local RS = game:GetService("ReplicatedStorage")
local Builder = emu.require(RS.Shared.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
local Quests = emu.require(RS.Shared.SideQuests)
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = lib
lib.Parent = RS
local function shelve(quest)
	local q = Quests.byId and Quests.byId[quest]
	local id = q and q.prize and q.prize.car
	local m = id and not cars:FindFirstChild(id) and Builder.build(id, Color3.fromHex("#888888"))
	if m then
		m.Name = id
		m.Parent = cars
	end
end
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for _, id in (process.env.IDS and string.split(process.env.IDS, ",") or { "cata4", "sewer", "icecave", "circle", "cityKey", "lantern" }) do
	shelve(id)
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
		gui.Name = "SecretPrize"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		-- WINDOW=1: the card as it stands over its film (render it with CLEAR=1).
		local clear = process.env.WINDOW == "1"
		Ui.new("Frame", { Name = "Town", Visible = not clear, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		player:SetAttribute("ReduceMotion", true) -- (the still card: the film is drawn by cardfilm.mjs)
		store.useGame.setState({ level = 12 })
		SecretPrize.show({ gui = root, open = function() end, toast = function() end }, id, process.env.BUNDLE == "1", 12, function() end)
		Emu.resumeWaits()
		if clear then
			local parts = {}
			for _, d in root:GetDescendants() do
				parts[d.Name] = parts[d.Name] or d
			end
			local box = parts.Prize
			local face = box:FindFirstChild("Face")
			local still = parts.Car and parts.Car:FindFirstChildOfClass("ViewportFrame")
			if still then
				still:Destroy()
			end
			SecretPrize.openWindow(parts.Popup, parts.PrizeFit, box, face, parts.Stage, box.Size.X.Offset, box.Size.Y.Offset, Color3.fromHex("#141b3a"))
			for _, c in parts.Stage:GetChildren() do
				if c:IsA("GuiObject") then
					c:Destroy()
				end
			end
			-- (The aura's picture by its own file.)
			local core = parts.Core
			local pic = core and core:FindFirstChildOfClass("ImageLabel")
			if pic then
				local Auras = emu.require(client.Auras)
				local look = Auras.LOOKS[Quests.byId[id].prize.aura]
				pic:SetAttribute("Key", "auratex:" .. look.icon)
				pic.ImageRectSize = Vector2.zero
			end
			-- (The preview draws no gradient on an outline: the ring in its middle gold.)
			for _, d in root:GetDescendants() do
				if d:IsA("UIStroke") and d:FindFirstChildOfClass("UIGradient") then
					d.Color = Color3.fromHex("#fbbf3f")
				end
			end
			fs.writeFile(`build/secretprize-{id}-{name}-window-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
			gui:Destroy()
			continue
		end
		-- Nothing is laid out here: the background is told its size (the stage's), then stepped.
		local bg
		for _, d in gui:GetDescendants() do
			if d.Name == "SceneBg" or d.Name == "RarityBg" then
				bg = d
			end
		end
		local face = bg.Parent.Parent.Parent
		bg.AbsoluteSize = Vector2.new(face.Size.X.Offset - 16, face.Size.Y.Offset - 16)
		bg.Probe.AbsoluteSize = Vector2.new(100, 100)
		for _, d in bg:GetDescendants() do
			if d:IsA("ImageLabel") then
				d:SetAttribute("Key", "auratex:" .. d.Name)
			end
		end
		-- (Up to time t a sixtieth at a time, as the game would.)
		local ran = 0
		local function at(t)
			while ran < t - 1e-6 do
				local dt = math.min(1 / 60, t - ran)
				ran += dt
				clock = 100 + ran
				for _, f in Emu.frames do
					if f.on then
						f.fn(dt)
					end
				end
			end
			return serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} })
		end
		if film then
			pcall(fs.writeDir, "build/film")
			local n = 0
			for t = tonumber(film[1]), tonumber(film[2]), 1 / tonumber(film[3]) do
				fs.writeFile(string.format("build/film/%s-%s-%03d.json", id, name, n), at(t))
				n += 1
			end
		end
		fs.writeFile(`build/secretprize-{id}-{name}-gui.json`, at(1.3))
		clock = 100
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/secretprize.json", serde.encode("json", { parts = {} }))
print("ok")
