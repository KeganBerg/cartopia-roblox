--!nocheck
-- Pictures of the ways players find the new places (shared/Places, shared/Signposts):
--
--   lune run tools/emulate/places.luau build/place.rbxl
--
-- writes
--   build/places-signs.json + build/places-sign-<k>-cam.json   the road signs (server/Signposts) on
--       the ground round them (16-stud tiles at Landscape's height), seen from a driver's seat
--   build/places-face-<k>-gui.json    a sign's face (its SurfaceGui) flat, at its own pixel size
--   build/places-warp-gui.json        the Warp menu scrolled to its Places section (map, rows, rumours)
--   build/places-banner[-secret]-gui.json  the arrival banner
-- SIZE=844x390 lays the screens out at a phone's size.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame, Color3, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
-- Buttons that can be pressed (as tools/emulate/clicks.luau does it).
local signals = {}
local nextId = 0
local function signalFor(inst, name)
	local id = inst:GetAttribute("__emu")
	if not id then
		nextId += 1
		id = nextId
		inst:SetAttribute("__emu", id)
	end
	local key = id .. name
	if signals[key] then
		return signals[key]
	end
	local fns = {}
	local s = {}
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
			local ok, err = pcall(fn, ...)
			if not ok then
				print(`{name} handler: {err}`)
			end
		end
	end
	signals[key] = s
	return s
end
roblox.implementProperty("GuiButton", "Activated", function(inst)
	return signalFor(inst, "Activated")
end)

local Emu = require("./roblox")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Landscape = emu.require(RS.Shared.Landscape)
local S = emu.require(RS.Shared.Signposts)
local SSign = emu.require(SSS.Server.Signposts)

local W, H = 1280, 800
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
end

-- ---------- The signs ----------
local world = Instance.new("Folder")
world.Name = "World"
world.Parent = game.Workspace
local folder = SSign.start(world)
local signs = S.all()
print(`signs: {#signs}, built {#folder:GetChildren()}`)

local COLORS = { Asphalt = "#45484d", Pavement = "#a7a59c", Sand = "#d8c48e", Grass = "#6f9a48", Ground = "#8a7350", Rock = "#7d7a74", Snow = "#eef3f7" }
local ground = Instance.new("Folder")
ground.Name = "Ground"
ground.Parent = game.Workspace
local PICK = { 1, 9, 13, 17, 19, 23 } -- ring road out, gorge end, Highvale turn, Highvale street, bear to highway, highway
local TILE = 8
for _, k in PICK do
	local s = signs[k]
	if s then
		local cx, cz = s.x - s.dx * 60, s.z - s.dz * 60
		for x = cx - 120, cx + 120, TILE do
			for z = cz - 120, cz + 120, TILE do
				local smp = Landscape.sample(x, z)
				local m = Landscape.material(x, z, smp, 0)
				local p = Instance.new("Part")
				p.Anchored = true
				p.Size = Vector3.new(TILE, 2, TILE)
				p.CFrame = CFrame.new(x, smp.h - 1, z)
				p.Color = Color3.fromHex(COLORS[m] or "#6f9a48")
				p.Parent = ground
			end
		end
		-- A driver's view: 90 studs back down the road, a car's eye height.
		local eye = Vector3.new(s.x - s.dx * 95 + (-s.dz) * 6, s.y + 7, s.z - s.dz * 95 + s.dx * 6)
		local at = Vector3.new(s.x, s.y + S.CLEAR + 4, s.z)
		fs.writeFile(`build/places-sign-{k}-cam.json`, serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { at.X, at.Y, at.Z }, fov = 60 }))
	end
end
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = Gui.partOf(d)
		table.insert(parts, p)
	end
	-- The face: drawn as a plain green board in 3D (the flat picture shows its words).
	if d:IsA("BasePart") and d.Name == "Panel" then
		local p = Gui.partOf(d)
		p.transparency = 0
		table.insert(parts, p)
	end
end
fs.writeFile("build/places-signs.json", serde.encode("json", { parts = parts }))

-- ---------- Screens ----------
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Size = Vector3.new(2, 2, 1)
hrp.Transparency = 1
hrp.Parent = character
character.Parent = game.Workspace
player.Character = character
hrp.CFrame = CFrame.new(-2100, 3, 3700)
-- FOUND=1: this player has found both cities (their Warp rows show); FOUND=all: the secrets too.
if process.env.FOUND then
	player:SetAttribute("FoundPlaces", if process.env.FOUND == "all" then "[\"meridian\",\"highvale\",\"sewer\",\"icecave\"]" else "[\"meridian\",\"highvale\"]")
end

local function screenGui(name)
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.Parent = pg
	return g
end

-- Sign faces, flat.
for _, k in PICK do
	local m = folder:FindFirstChild(`Signpost{k}`)
	local panel = m and m:FindFirstChild("Panel")
	local face = panel and panel:FindFirstChild("Face")
	if face then
		local g = screenGui("Face")
		local board = face:FindFirstChild("Board"):Clone()
		local w, h = panel.Size.X * face.PixelsPerStud, panel.Size.Y * face.PixelsPerStud
		board.Parent = g
		fs.writeFile(`build/places-face-{k}-gui.json`, serde.encode("json", { nodes = Gui.dump(g, w, h), bubbles = {}, size = { w, h } }))
		g:Destroy()
		print(`face {k}: {w}x{h}`)
	end
end

-- The crossroads signs between the towns (shared/Signposts.grid): one of each arrow, flat.
do
	local seen = {}
	for _, m in folder:GetChildren() do
		local panel = m:FindFirstChild("Panel")
		local face = panel and panel:FindFirstChild("Face")
		local row = face and string.sub(m.Name, 1, 10) == "Crossroads" and face.Board:FindFirstChild("Row1")
		local deg = row and row.Arrow.Rotation
		if deg and not seen[deg] then
			seen[deg] = true
			local g = screenGui("Face")
			local board = face:FindFirstChild("Board"):Clone()
			local w, h = panel.Size.X * face.PixelsPerStud, panel.Size.Y * face.PixelsPerStud
			board.Parent = g
			local tag = if deg < 0 then "left" elseif deg > 0 then "right" else "ahead"
			fs.writeFile(`build/places-face-crossroads-{tag}-gui.json`, serde.encode("json", { nodes = Gui.dump(g, w, h), bubbles = {}, size = { w, h } }))
			g:Destroy()
			print(`crossroads face {tag}: {w}x{h}`)
		end
	end
end

-- Remotes the menu asks.
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
for _, n in { "Act", "Crate", "Duel", "Kart", "Race", "Social", "WebLink", "Meshes" } do
	local f = Instance.new("RemoteFunction")
	f.Name = n
	f.Parent = remotes
end
for _, n in { "Raceway", "HubEvent", "Trial", "Town", "LevelPicture" } do
	local f = Instance.new("RemoteEvent")
	f.Name = n
	f.Parent = remotes
end
roblox.implementMethod("RemoteFunction", "InvokeServer", function(remote, op)
	if op == "players" then
		return { { id = 2, name = "Rosa", townName = "Rosaville", level = 7, trophies = 12 } }, nil
	end
	return nil, "emulator"
end)

local hudGui = screenGui("Cartopia")
do
	local cam0 = game.Workspace.CurrentCamera or Instance.new("Camera")
	cam0.Parent = game.Workspace
	game.Workspace.CurrentCamera = cam0
	pcall(function()
		cam0.ViewportSize = roblox.Vector2.new(W, H)
	end)
end
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = roblox.UDim2.fromOffset(W, H)
root.Parent = hudGui
-- As the HUD fits itself to the screen (client/Hud fit: 1280x800 units, phones stop at 0.66).
do
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
	local u = Instance.new("UIScale")
	u.Scale = sc
	u.Parent = root
	root.Size = roblox.UDim2.fromOffset(W / sc, H / sc)
end
local Warp = emu.require(Client.Popups.Warp)
Warp.start({ gui = root, toast = function() end, setVisit = function() end, tile = 56 })
local button = root:FindFirstChild("WarpButton", true)
local tap = if button:IsA("TextButton") then button else button:FindFirstChildWhichIsA("TextButton", true)
signalFor(tap, "Activated"):Fire()
Emu.resumeWaits()
local picker = root:FindFirstChild("WarpPicker", true)
print("picker:", picker ~= nil)
local function dump(name, gui)
	fs.writeFile(`build/places-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
	print(`wrote build/places-{name}-gui.json`)
end
if picker then
	-- Scroll to the Places heading.
	local list = picker:FindFirstChild("List", true)
	local y = 0
	local items = {}
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			table.insert(items, c)
		end
	end
	table.sort(items, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local names = {}
	for _, c in items do
		local t = c:IsA("TextLabel") and c.Text or c.Name
		table.insert(names, t)
	end
	print("rows:", table.concat(names, " / "))
	dump("warp-top", hudGui)
	local acc = 0
	for _, c in items do
		if c:IsA("TextLabel") and string.find(c.Text, "Places") then
			y = acc
		end
		acc += c.Size.Y.Offset + 8
	end
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
	list.CanvasPosition = roblox.Vector2.new(0, y * sc)
	dump("warp", hudGui)
	local map = list:FindFirstChild("WorldMap")
	list.CanvasPosition = roblox.Vector2.new(0, (y + (map and map.Size.Y.Offset or 300) + 40) * sc)
	dump("warp-rows", hudGui)
	picker:Destroy()
end

-- The arrival banner, over a plain HUD.
local PlaceBanner = emu.require(Client.PlaceBanner)
local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
cam.Parent = game.Workspace
game.Workspace.CurrentCamera = cam
pcall(function()
	cam.ViewportSize = roblox.Vector2.new(W, H)
end)
PlaceBanner.HOLD = 0
PlaceBanner.show("Meridian City", "Towers, shops and lifts to the rooftops", "🏙️", false)
local bg = pg:FindFirstChild("PlaceBanner")
-- (Shown fully: the fade-in runs on frames.)
for _, d in bg:GetDescendants() do
	if d:IsA("TextLabel") then
		d.TextTransparency = 0
	elseif d:IsA("UIStroke") then
		d.Transparency = 0
	elseif d:IsA("Frame") and d.Name == "Glow" then
		d.BackgroundTransparency = d:GetAttribute("Full") or 1
	end
end
local holder = bg:FindFirstChild("Arrival")
holder.Position = roblox.UDim2.fromScale(0.5, if H < 520 then PlaceBanner.PHONE_Y else PlaceBanner.Y)
dump("banner", bg)
PlaceBanner.show("Under Meridian", "Find the three valves", nil, true)
for _, d in bg:GetDescendants() do
	if d:IsA("TextLabel") then
		d.TextTransparency = 0
	elseif d:IsA("UIStroke") then
		d.Transparency = 0
	elseif d:IsA("Frame") and d.Name == "Glow" then
		d.BackgroundTransparency = d:GetAttribute("Full") or 1
	end
end
bg:FindFirstChild("Arrival").Position = roblox.UDim2.fromScale(0.5, if H < 520 then PlaceBanner.PHONE_Y else PlaceBanner.Y)
dump("banner-secret", bg)
-- Never over a pop-up (Studio test 2026-12-24: TRACK LAB over the Flashing lights warning): with
-- the warning up, an arrival title waits. (One already up comes down on its next frame; the
-- emulator doesn't run those, so the last one is set aside here.)
do
	local last = bg:FindFirstChild("Arrival")
	if last then
		last.Parent = nil
	end
	local FlashWarning = emu.require(Client.Popups.FlashWarning)
	local warning = FlashWarning.show(root)
	PlaceBanner.show("Track Lab", "Build your own race track at the blueprint table", "🛠️", false)
	for _, d in bg:GetDescendants() do
		assert(not (d:IsA("TextLabel") and d.Text == "TRACK LAB"), "an arrival title came up over the Flashing lights warning")
	end
	local both = screenGui("Both")
	for _, g in { hudGui, bg } do
		for _, c in g:GetChildren() do
			c:Clone().Parent = both
		end
	end
	dump("banner-flash", both)
	both:Destroy()
	warning:Destroy()
	-- A menu ("Panel") holds it too.
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Parent = root
	PlaceBanner.show("Meridian City", "Towers, shops and lifts to the rooftops", "🏙️", false)
	for _, d in bg:GetDescendants() do
		assert(not (d:IsA("TextLabel") and d.Text == "MERIDIAN CITY"), "an arrival title came up over a menu")
	end
	panel:Destroy()
	if last then
		last.Parent = bg
	end
	print("banner waits for pop-ups ok")
end
-- The checkpoint card first (client/CheckpointWarp): the same secret again stays quiet, a
-- checkpoint move takes the title down, and a new one asked for meanwhile waits.
local first = bg:FindFirstChild("Arrival")
PlaceBanner.show("Under Meridian", "Find the three valves", nil, true)
assert(bg:FindFirstChild("Arrival") == first, "the same secret's title came up twice")
PlaceBanner.yieldFor(5)
assert(bg:FindFirstChild("Arrival") == nil, "the title stayed up over the checkpoint card")
PlaceBanner.show("Frostfall Cavern", "A secret ice cave", nil, true)
assert(bg:FindFirstChild("Arrival") == nil, "a title came up over the checkpoint card")
print("banner queue ok")
print("done")
process.exit(0)
