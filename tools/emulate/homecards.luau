--!nocheck
-- Every home card picture (client/HomePics.flat) side by side, and the HOMES menu scrolled, for render.mjs:
--   lune run tools/emulate/homecards.luau build/place.rbxl  [SCROLL=<px>: the menu scrolled sideways]
--   node tools/emulate/render.mjs <web> build/empty.json build/homecards.png build/homecards-gui.json  (SIZE=1600x900)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, Vector3, CFrame = roblox.Instance, roblox.Vector2, roblox.Vector3, roblox.CFrame

-- Buttons keep their own Activated signal, so a press can be fired (as tools/emulate/levelup).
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
pcall(roblox.implementProperty, "GuiButton", "Activated", function(inst)
	return signalFor(inst, "Activated")
end)
pcall(roblox.implementMethod, "Instance", "GetDebugId", function(inst)
	local id = inst:GetAttribute("__dbg")
	if not id then
		id = tostring(math.random(1, 1e9))
		inst:SetAttribute("__dbg", id)
	end
	return id
end)
local function signal()
	local s = {}
	function s:Connect()
		return { Connected = true, Disconnect = function() end }
	end
	function s:Once()
		return s:Connect()
	end
	function s:Wait() end
	return s
end
pcall(roblox.implementProperty, "Player", "CharacterRemoving", signal)
pcall(roblox.implementProperty, "UserInputService", "TouchPinch", signal)
pcall(roblox.implementProperty, "Player", "AncestryChanged", signal)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function(ws)
	local out = {}
	for _, d in ws:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and pcall(function()
			return d.Position
		end) then
			table.insert(out, d)
		end
	end
	return out
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local store = emu.require(SH.Game.store)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player

local W, H = 1600, 900
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "^(%d+)x(%d+)$")
	W, H = tonumber(w), tonumber(h)
end
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam
-- (The Crown Suite's real car needs the car models: a plain stand-in car in its place.)
emu.require(client.HomeShowCar).dress = function(root)
	for _, spot in root:GetChildren() do
		if spot.Name == "ShowCarSpot" then
			local at = spot.CFrame
			local function block(size, off, colour)
				local b = Instance.new("Part")
				b.Size = size
				b.CFrame = at * CFrame.new(off)
				b.Color = roblox.Color3.fromHex(colour)
				b.Parent = root
			end
			block(Vector3.new(5.6, 1.6, 12), Vector3.new(0, 1.6, 0), "#d32f2f")
			block(Vector3.new(4.8, 1.4, 5.5), Vector3.new(0, 3.1, 0.5), "#263238")
			for _, w in { { -2.6, -4 }, { 2.6, -4 }, { -2.6, 4 }, { 2.6, 4 } } do
				block(Vector3.new(0.9, 2, 2), Vector3.new(w[1], 1, w[2]), "#111111")
			end
		end
	end
end
local Homes = emu.require(SH.Homes)
store.useGame.setState({ coins = 48250, bucks = 145, level = tonumber(process.env.LEVEL) or 50 })
local gui = Instance.new("ScreenGui")
gui.Name = "Root"
gui.Parent = player.PlayerGui
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))

if process.env.MENU then
	-- The real HOMES menu (MENU=1), scrolled SCROLL px sideways.
	local Panel = emu.require(client.Panels.Homes)
	Panel.ask = function(op)
		if op == "state" then
			-- STATE=rent: renting a City Apartment downtown (3 days left); STATE=own: owns a penthouse.
			local offers = {}
			for _, id in Homes.ORDER do
				offers[id] = { area = if Homes.TIERS[id].street then "market" else "downtown" }
			end
			if process.env.STATE == "rent" then
				return { tier = "apartment", rent = { tier = "apartment", left = 3 * 86400 }, owned = {}, offers = offers, door = "friends" }
			elseif process.env.STATE == "own" then
				return { tier = "penthouse", owned = { penthouse = true, loft = true }, offers = offers, door = "open" }
			end
			return { owned = {}, offers = offers, door = "friends" }
		end
		return nil, "preview"
	end
	-- (Laid out as the HUD lays it out: at the web's 1280x800, scaled to the screen, never under
	-- 0.66, so a phone draws the menu as the game does, client/Hud.fit.)
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
	local root = Instance.new("Frame")
	root.Name = "Hud"
	root.BackgroundTransparency = 1
	root.Size = roblox.UDim2.fromOffset(W / sc, H / sc)
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = sc
	scale.Parent = root
	pcall(function()
		root.AbsoluteSize = Vector2.new(W, H)
	end)
	-- VISIT=n: the VISIT tab with n friends' homes in the server (VISIT=0: nobody yet).
	local visitArg = nil
	if process.env.VISIT then
		local HV = emu.require(client.HomeView)
		local names = { "SkyRacer77", "MiaBuilds", "TurboTom", "Kbergerun", "NeonNova", "a_really_long_display_name" }
		local tiers = { "apartment", "penthouse", "cafe", "loft", "townhouse", "villa" }
		local doors = { "open", "friends", "locked", "open", "locked", "friends" }
		local res = {}
		for i = 1, tonumber(process.env.VISIT) or 0 do
			local k = (i - 1) % #names + 1
			res[`f{i}`] = { userId = 1000 + i, flat = `f{i}`, tier = tiers[k], door = doors[k], name = names[k], layout = {}, guests = {} }
		end
		HV.residents = function()
			return res
		end
		HV.friendOf = function()
			return true
		end
		HV.mayEnter = function(r)
			return r.door ~= "locked"
		end
		visitArg = { visit = true }
		pcall(function()
			player.UserId = 1
		end)
	end
	local overlay = Panel.open({ gui = root, close = function() end, toast = function() end, open = function() end }, visitArg)
	Emu.resumeWaits()
	local cards = overlay:FindFirstChild("Cards", true)
	if cards and process.env.SCROLL then
		cards.CanvasPosition = Vector2.new(tonumber(process.env.SCROLL), 0)
	end
	fs.writeFile("build/homecards-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
	print("ok menu")
	return
end
-- A grid of every tier's picture, five across.
local HomePics = emu.require(client.HomePics)
local cw, ch = W / 5, H / 2
if process.env.CELL then
	local a, b = string.match(process.env.CELL, "^(%d+)x(%d+)$")
	cw, ch = tonumber(a), tonumber(b)
end
for i, id in Homes.ORDER do
	local cell = Instance.new("Frame")
	cell.Name = id
	cell.BorderSizePixel = 0
	cell.BackgroundColor3 = roblox.Color3.new(1, 1, 1)
	cell.Position = roblox.UDim2.fromOffset(((i - 1) % 5) * cw + 4, ((i - 1) // 5) * ch + 4)
	cell.Size = roblox.UDim2.fromOffset(cw - 8, ch - 8)
	cell.Parent = gui
	HomePics.flat(cell, id)
	if process.env.NOLABEL then
		continue
	end
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = Homes.TIERS[id].name
	l.Font = roblox.Enum.Font.LuckiestGuy
	l.TextSize = 26
	l.TextColor3 = roblox.Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	l.Position = roblox.UDim2.new(0, 0, 1, -40)
	l.Size = roblox.UDim2.new(1, 0, 0, 36)
	l.ZIndex = 5
	l.Parent = cell
end
fs.writeFile("build/homecards-gui.json", serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
print("ok grid")
