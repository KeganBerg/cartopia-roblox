--!nocheck
-- The pack opening (client/Popups/PackOpen), frame by frame.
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
-- The pack opening (client/Popups/PackOpen) drawn at chosen moments of its timeline (TIMES, seconds;
-- default a strip through every beat), for a car pack, a gem pack and three packs at once, on a
-- laptop, a phone sideways and a phone upright. For render.mjs:
--   CASES=car SIZE=laptop TIMES=0.2,0.8,1.25 lune run tools/emulate/packopen.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/packopen.json out.png build/packopen-<case>-<size>-<t>-gui.json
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
local PackOpen = emu.require(client.Popups.PackOpen)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local CASES = {
	car = { pack = "car-scatto", cars = { "scatto" }, gems = 400 },
	gems = { pack = "bag", gems = 6500, coins = 5000, parts = 40 },
	three = { pack = "car-scatto", cars = { "scatto" }, gems = 2000, coins = 5000, parts = 40 },
}
-- Prize cards (the Lucky Roll's orb, the Crate Depot's ten): a plain block stands in for each prize's
-- picture (previews draw no ViewportFrames).
local function item(name, rank, hex, chips)
	return {
		name = name,
		rank = rank,
		color = Color3.fromHex(hex),
		chips = chips,
		art = function(box, w, h)
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(math.min(w, h) * 0.8, math.min(w, h) * 0.8), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, ZIndex = box.ZIndex, Parent = box }, { Ui.corner(18) })
		end,
	}
end
CASES.roll = { head = "New best roll!", opener = "orb", button = "Keep rolling", burst = { rank = "legendary", color = Color3.fromHex("#ffb21f") }, items = { item("Gold Liberty Brawler", "epic", "#ffc94d", { "1 in 25K", "NEW CAR!" }) } }
local ten = {}
for i, r in { { "Traffic Cone", "common", "#9aa7b3" }, { "Chrome Rims", "rare", "#3d9cff" }, { "Sky Paint", "common", "#9aa7b3" }, { "Neon Underglow Kit", "epic", "#a64dff" }, { "Ducktail Spoiler", "rare", "#3d9cff" }, { "Air Horn", "common", "#9aa7b3" }, { "Flame Decal", "rare", "#3d9cff" }, { "Party Hat", "epic", "#a64dff" }, { "40 Gems", "common", "#9aa7b3" }, { "Orafo V12", "legendary", "#ffb21f" } } do
	ten[i] = item(r[1], r[2], r[3], if r[2] == "legendary" then { "NEW CAR!" } else nil)
end
CASES.ten = { head = "10 crates opened!", opener = "none", items = ten, burst = { rank = "epic", color = Color3.fromHex("#c07bff") }, again = { label = "Open 10 more", onClick = function() end } }
CASES.longname = { head = "New best roll!", opener = "orb", button = "Keep rolling", burst = { rank = "divine", color = Color3.fromHex("#ff4dff"), rainbow = true }, items = { item("Diamond Lakeside Lowrider", "divine", "#4dd9ff", { "1 in 960Qa", "NEW CAR!" }) } }
CASES.one = { head = "Crate opened!", opener = "none", items = { ten[4] }, burst = { rank = "epic", color = Color3.fromHex("#c07bff") }, again = { label = "Open again", onClick = function() end } }
local TIMES = {}
for t in string.gmatch(process.env.TIMES or "0.15,0.4,0.8,1.15,1.26,1.4,1.6,1.8,1.86,2.0,2.2,2.6,3.2,4.0", "[^,]+") do
	table.insert(TIMES, tonumber(t))
end
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for case, o in CASES do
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
		gui.Name = "PackOpen"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local opts = table.clone(o)
		opts.head = opts.head or "Purchase successful!"
		PackOpen.show({ gui = root, open = function() end, toast = function() end }, opts, function() end)
		Emu.resumeWaits()
		for _, t in TIMES do
			PackOpen.debugSet(t, false)
			local nodes = Gui.dump(gui, W, H)
			fs.writeFile(`build/packopen-{case}-{name}-{t}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		end
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/packopen.json", serde.encode("json", { parts = {} }))
print("ok")
