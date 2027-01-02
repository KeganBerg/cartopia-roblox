--!nocheck
-- Pictures of the big world map (M, client/Popups/Warp: Warp.map) and the Warp menu's small one:
--
--   lune run tools/emulate/worldmap.luau build/place.rbxl
--
-- writes build/worldmap-<shot>-gui.json for tools/emulate/render.mjs (empty scene, gui only):
--   map        the map as it opens (zoomed out)
--   zoom       ZOOM_AT (a place id, default "meridian") zoomed in twice with the + button
--   cluster    after tapping the first grouped ❗ badge
--   warp       the Warp menu scrolled to its small map
-- SIZE=844x390 lays the screens out at a phone's size. AT=x,z puts you there (default the hub).
-- QUESTS="museum=4,cove=2" sets their Side Quest progress (secrets under way show search circles).
-- FOUND=meridian,seaport sets the places and secrets they've found (default Velora and Highvale).
-- PICK=cata1 taps that quest's or clue's badge (or place's disc): writes "pick", its card up; it
-- opens on the land it's on (AT, or REGION=desert). ONLY=1 stops after that one.
-- GUIDE=1 with it presses the card's GUIDE ME and opens the map again: the way there drawn on it, and
-- the card's STOP GUIDE.
-- FIND="ivy" types that in the map's search: writes "find", its list, then "findpick", the first of them
-- (or the FIND_ROWth) picked. ONLY=1 stops there; GUIDE=1 presses its GUIDE ME and opens the map again.
-- (FIND="#homes" presses that quick button; SAY=es or pt: in that language.)
-- FACE=dx,dz turns the camera that way (default north, 0,-1).
-- Set src/shared/WorldMapArt.luau's ids to non-zero first to see the baked picture (build/worldmap).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, CFrame = roblox.Instance, roblox.CFrame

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
-- (The drawn icons, once tools/icons/build.mjs has run.)
if fs.isFile("build/icons/list.json") then
	emu.require(RS.Shared.IconImages).sheet = 1
end
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client

local W, H = 1280, 800
if process.env.SIZE then
	-- (A phone has a touch screen: no key letters.)
	game:GetService("UserInputService").TouchEnabled = (tonumber(string.match(process.env.SIZE, "x(%d+)")) or 800) < 500
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
end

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
hrp.Size = roblox.Vector3.new(2, 2, 1)
hrp.Transparency = 1
hrp.Parent = character
character.Parent = game.Workspace
player.Character = character
local atX, atZ = 0, 60
if process.env.AT then
	local x, z = string.match(process.env.AT, "(-?[%d.]+),(-?[%d.]+)")
	atX, atZ = tonumber(x), tonumber(z)
end
hrp.CFrame = CFrame.new(atX, 3, atZ)
do
	local ids = {}
	for id in string.gmatch(process.env.FOUND or "meridian,highvale", "[%w_]+") do
		table.insert(ids, `"{id}"`)
	end
	player:SetAttribute("FoundPlaces", `[{table.concat(ids, ",")}]`)
end
do
	-- (Some of the Explorer's Book: two pages in five, and all of the Hub's.)
	local Areas, Book = require("../../src/shared/FoundAreas"), require("../../src/shared/ExplorerBook")
	local pages = {}
	for i, p in Book.PAGES do
		if i % 5 < 2 or Areas.of(p) == "hub" then
			pages[p.id] = 1
		end
	end
	player:SetAttribute("Book", Book.encode(pages))
end
if process.env.QUESTS then player:SetAttribute("SideQuests", process.env.QUESTS) end
if process.env.WILD then
	-- (WILD=<place 1 to 5>: the Breakaway there, server/Breakaway's folder. PICK or CLUE=breakaway.)
	local f = Instance.new("Folder")
	f.Name = "Breakaway"
	for k, v in { Place = tonumber(process.env.WILD), S = 3000, Mode = "roam" } do
		f:SetAttribute(k, v)
	end
	f.Parent = game:GetService("ReplicatedStorage")
end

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
roblox.implementMethod("RemoteFunction", "InvokeServer", function()
	return nil, "emulator"
end)

-- (The loading cover is gone: the map waits for it, client/Picking.)
game:GetService("Players").LocalPlayer:SetAttribute("CoverLifted", true)
local hudGui = Instance.new("ScreenGui")
hudGui.Name = "Cartopia"
hudGui.Parent = pg
do
	local cam0 = game.Workspace.CurrentCamera or Instance.new("Camera")
	cam0.Parent = game.Workspace
	game.Workspace.CurrentCamera = cam0
	pcall(function()
		cam0.ViewportSize = roblox.Vector2.new(W, H)
	end)
	-- FOUND=meridian,seaport sets the places and secrets they've found (default Velora and Highvale).
-- PICK=cata1 taps that quest's or clue's badge (or place's disc): writes "pick", its card up; it
-- opens on the land it's on (AT, or REGION=desert). ONLY=1 stops after that one.
-- FACE=dx,dz: the way the camera looks (the compass and your dot's point follow it).
	local fx, fz = string.match(process.env.FACE or "0,-1", "(-?[%d.]+),(-?[%d.]+)")
	local V3 = roblox.Vector3
	-- (Built from its axes: Lune's CFrame.lookAt looks backwards when the target is straight along z.)
	local lx, lz = tonumber(fx), tonumber(fz)
	local n = math.sqrt(lx * lx + lz * lz)
	lx, lz = lx / n, lz / n
	cam0.CFrame = CFrame.fromMatrix(V3.new(0, 20, 0), V3.new(-lz, 0, lx), V3.new(0, 1, 0))
	local lv = cam0.CFrame.LookVector
	assert(math.abs(lv.X - lx) < 1e-3 and math.abs(lv.Z - lz) < 1e-3, `FACE: camera looks {lv}`)
end
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Parent = hudGui
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
do
	local u = Instance.new("UIScale")
	u.Scale = sc
	u.Parent = root
	root.Size = roblox.UDim2.fromOffset(W / sc, H / sc)
end
local toasts = {}
local Warp = emu.require(Client.Popups.Warp)
Warp.start({ gui = root, toast = function(t)
	table.insert(toasts, t)
	print("toast:", t)
end, setVisit = function() end, tile = 56 })

local function dump(name)
	fs.writeFile(`build/worldmap-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(hudGui, W, H), bubbles = {} }))
	print(`wrote build/worldmap-{name}-gui.json`)
end
local function count(map)
	local pins, labels, quests, groups = 0, 0, 0, 0
	for _, d in map:GetDescendants() do
		if d.Name:match("^Pin") and d:IsA("GuiButton") then
			pins += 1
			local l = d:FindFirstChild("Label")
			if l and l.Visible then
				labels += 1
			end
		elseif d.Name:match("^Quest") then
			quests += 1
		elseif d.Name:match("^Group") then
			groups += 1
		end
	end
	print(`pins {pins}, names shown {labels}, quest dots {quests}, grouped badges {groups}`)
end

local function card()
	local panel = root:FindFirstChild("WorldMap", true)
	return panel and panel:FindFirstChild("WorldMap", true), panel
end
if process.env.PICK then
	local id = process.env.PICK
	Warp.map({ region = process.env.REGION, zoom = 1 })
	Emu.resumeWaits()
	local c, panel = card()
	local b = c:FindFirstChild("Quest" .. id, true) or c:FindFirstChild("Farm" .. id, true) or c:FindFirstChild("Pin" .. id, true)
	if not b then
		-- (Sharing a badge: all the way in, each has its own.)
		local plus = c:FindFirstChild("ZoomIn", true)
		for _ = 1, 4 do
			signalFor(plus, "Activated"):Fire()
		end
		b = c:FindFirstChild("Quest" .. id, true)
	end
	print("tapped:", b and b.Name)
	if b then
		signalFor(b, "Activated"):Fire()
	end
	Emu.resumeWaits()
	local guide = process.env.GUIDE and c:FindFirstChild("Guide", true)
	guide = guide and (guide:IsA("TextButton") and guide or guide:FindFirstChildWhichIsA("TextButton", true))
	if guide then
		signalFor(guide, "Activated"):Fire()
		Emu.resumeWaits()
		Warp.map({ region = process.env.REGION, zoom = 1 })
		Emu.resumeWaits()
		c, panel = card()
		b = c:FindFirstChild("Quest" .. id, true) or c:FindFirstChild("Farm" .. id, true) or c:FindFirstChild("Pin" .. id, true)
		if b then
			signalFor(b, "Activated"):Fire()
			Emu.resumeWaits()
		end
	end
	count(c)
	dump("pick")
	panel:Destroy()
	if process.env.ONLY then
		return
	end
end
if process.env.FIND then
	local Lang = emu.require(Client.Lang)
	if process.env.SAY then
		Lang.set(process.env.SAY)
	end
	Warp.map({ region = process.env.REGION, zoom = 1 })
	Emu.resumeWaits()
	dump("findbox")
	local from = os.clock()
	coroutine.wrap(function()
		Warp._search().type(if process.env.FIND == "-" then "" else process.env.FIND)
	end)()
	-- (Its list is made a slice at a time: move time on till it's drawn.)
	for _ = 1, 400 do
		local sheet = root:FindFirstChild("FindList", true)
		local say = sheet and sheet:FindFirstChild("Say", true)
		if sheet and (sheet:FindFirstChild("Rows", true) or say and say.Text ~= "Looking...") then
			break
		end
		Emu.resumeWaits()
	end
	print(`searched in {os.clock() - from} s`)
	Lang.sweep(root)
	dump("find")
	local row = root:FindFirstChild("FindList", true):FindFirstChild("Row" .. (process.env.FIND_ROW or "1"), true)
	print("found:", row and row:GetAttribute("Find"))
	local panel
	if row then
		signalFor(row, "Activated"):Fire()
		Emu.resumeWaits()
		local c
		c, panel = card()
		count(c)
		Lang.sweep(root)
		dump("findpick")
		local guide = process.env.GUIDE and c:FindFirstChild("Guide", true)
		guide = guide and (guide:IsA("TextButton") and guide or guide:FindFirstChildWhichIsA("TextButton", true))
		if guide then
			signalFor(guide, "Activated"):Fire()
			Emu.resumeWaits()
			Warp.map({ region = process.env.REGION, zoom = 1 })
			Emu.resumeWaits()
			c, panel = card()
			dump("findguide")
		end
	end
	if panel then
		panel:Destroy()
	end
	if process.env.ONLY then
		return
	end
end
Warp.map({ region = process.env.REGION, zoom = 1 })
Emu.resumeWaits()
local c, panel = card()
print("map open:", c ~= nil)
if c then
	count(c)
	dump("map")
	-- The count's list, open; then its LIST_PICK (velora...), tapped.
	signalFor(c:FindFirstChild("Found"), "Activated"):Fire()
	Emu.resumeWaits()
	dump("found")
	local pick = c:FindFirstChild("Area" .. (process.env.LIST_PICK or "velora"), true)
	if pick then
		signalFor(pick, "Activated"):Fire()
		Emu.resumeWaits()
		c, panel = card()
		dump("foundpick")
	end
	-- The + button twice, then - back out.
	local plus = c:FindFirstChild("ZoomIn", true)
	signalFor(plus, "Activated"):Fire()
	signalFor(plus, "Activated"):Fire()
	Emu.resumeWaits()
	count(c)
	dump("zoomcentre")
	-- Zoomed in on a place (ZOOM_AT, default Velora).
	local pin = c:FindFirstChild("Pin" .. (process.env.ZOOM_AT or "meridian"), true) or c:FindFirstChildWhichIsA("TextButton", true)
	local sx, sy = pin.Position.X.Scale, pin.Position.Y.Scale
	panel:Destroy()
	Warp.map({ sx = sx, sy = sy, zoom = tonumber(process.env.ZOOM or "2.4") })
	Emu.resumeWaits()
	c, panel = card()
	count(c)
	dump("zoom")
	panel:Destroy()
	-- The first grouped ❗ badge, tapped.
	Warp.map()
	Emu.resumeWaits()
	c, panel = card()
	local group
	for _, g in c:FindFirstChild("Quests", true):GetChildren() do
		if g.Name:match("^Group") then
			group = g
			break
		end
	end
	if group then
		signalFor(group, "Activated"):Fire()
		Emu.resumeWaits()
		count(c)
		dump("cluster")
	end
	panel:Destroy()
end
-- The Warp menu's small map.
Warp.open()
Emu.resumeWaits()
local picker = root:FindFirstChild("WarpPicker", true)
if picker then
	local list = picker:FindFirstChild("List", true)
	local items = {}
	for _, ch in list:GetChildren() do
		if ch:IsA("GuiObject") then
			table.insert(items, ch)
		end
	end
	table.sort(items, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local y, acc = 0, 0
	for _, ch in items do
		if ch:IsA("TextLabel") and string.find(ch.Text, "Places") then
			y = acc
		end
		acc += ch.Size.Y.Offset + 8
	end
	list.CanvasPosition = roblox.Vector2.new(0, y * sc)
	local small = list:FindFirstChild("WorldMap")
	count(small)
	dump("warp")
	-- Its 🔍 opens the big map.
	signalFor(small:FindFirstChild("Bigger"), "Activated"):Fire()
	Emu.resumeWaits()
	print("big map after 🔍:", card() ~= nil, "picker gone:", root:FindFirstChild("WarpPicker", true) == nil)
end
