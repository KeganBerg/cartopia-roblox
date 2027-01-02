--!nocheck
-- Pictures of Velora's map (client/Popups/CityMap, shared/CityMap) over the real HUD:
--
--   lune run tools/emulate/citymap.luau build/place.rbxl
--
-- writes build/citymap-mini-gui.json (the HUD with the minimap, driving in the city) and
-- build/citymap-full-gui.json (the full map open). SIZE=844x390 lays it out at a phone's size
-- (QUESTS="museum=4,sewer=3" sets Side Quest progress: secrets under way draw search circles.)
-- FIND="ivy" types that in the full map's search: writes "find" (its list) and "findpick" (the first picked).
-- (FIND="#homes" presses that quick button.)
-- (the HUD at its 0.66 floor). AT=u,v puts you elsewhere in the city (city frame).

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

_G.serverTimeNow = (function()
	return os.time()
end)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Metro = emu.require(RS.Shared.Metro)

local W, H = 1280, 800
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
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
hrp.Parent = character
character.Parent = game.Workspace
player.Character = character
local au, av = 1520, 10370
if process.env.AT then
	local a, b = string.match(process.env.AT, "([%-%d.]+),([%-%d.]+)")
	au, av = tonumber(a), tonumber(b)
end
local x, z = Metro.toWorld(au, av)
-- Facing a little off up the avenue (toward +v, turned a bit).
local fx, fz = Metro.toWorld(au - 30, av + 100)
-- (Turned by angle: the emulator's CFrame.lookAt flips some headings.)
hrp.CFrame = CFrame.new(x, Metro.Y + 3, z) * CFrame.Angles(0, math.atan2(-(fx - x), -(fz - z)), 0)
player:SetAttribute("Driving", true)
player:SetAttribute("CoverLifted", true) -- (the loading cover is gone: client/Picking)
player:SetAttribute("FoundPlaces", "[\"meridian\",\"museum\",\"sewer\"]")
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

local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
cam.Parent = game.Workspace
game.Workspace.CurrentCamera = cam
pcall(function()
	cam.ViewportSize = roblox.Vector2.new(W, H)
end)
-- On foot in the shared world (not the town view).
local TownCamera = emu.require(Client.TownCamera)
TownCamera.isWalking = function()
	return true
end
local hud = emu.require(Client.Hud).start()
Emu.resumeWaits()
local root = hud.gui:FindFirstChild("Root")
-- The HUD's fit, as on a screen this size.
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
root.Size = roblox.UDim2.fromOffset(W / sc, H / sc)
root:FindFirstChildOfClass("UIScale").Scale = sc
local CM = emu.require(Client.Popups.CityMap)
CM.update()
CM.place()
local mini = root:FindFirstChild("CityMinimap")
print("minimap shown:", mini and mini.Visible, "at", mini and tostring(mini.Position))
local function dump(name)
	fs.writeFile(`build/citymap-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(hud.gui, W, H), bubbles = {} }))
	print(`wrote build/citymap-{name}-gui.json`)
end
dump("mini")
CM.toggle()
CM.update()
dump("full")
if process.env.FIND then
	coroutine.wrap(function()
		CM._search().type(if process.env.FIND == "-" then "" else process.env.FIND)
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
	dump("find")
	local row = root:FindFirstChild("FindList", true):FindFirstChild("Row" .. (process.env.FIND_ROW or "1"), true)
	print("found:", row and row:GetAttribute("Find"))
	if row then
		signalFor(row, "Activated"):Fire()
		Emu.resumeWaits()
		dump("findpick")
	end
	return
end
-- (A clue's card: the first 🔍 tapped, or CLUE=museum's.)
do
	local ring = root:FindFirstChild("Search" .. (process.env.CLUE or "museum"), true)
	local badge = ring and ring:FindFirstChild("Clue")
	if badge then
		signalFor(badge, "Activated"):Fire()
		Emu.resumeWaits()
		dump("clue")
	end
end
do
	local lv = hrp.CFrame.LookVector
	local M = emu.require(RS.Shared.CityMap)
	print("look", lv, "heading", M.heading(lv.X, lv.Z), "arrow rot", root:FindFirstChild("CityMinimap"):FindFirstChild("You", true).Rotation)
end
