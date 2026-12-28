--!nocheck
-- The far places' hidden finds (client/Finds): Mango Key's seashells, or with SET=nuggets the
-- Sundown Badlands' gold nuggets or SET=globes Snowcrest Peaks' snow globes: the tracker, the prize
-- card, the counter and the models of each. (Its files are build/islandshells-*,
-- build/desertnuggets-* or build/snowglobes-*.)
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
-- On a laptop and a phone on its side. For render.mjs:
--   lune run tools/emulate/islandshells.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/islandshells.json build/islandshells-<case>-<size>.png build/islandshells-<case>-<size>-gui.json
--   (the shells: build/islandshells-models.json + build/islandshells-models-cam.json)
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
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
-- Each set: its files' name, modules, a few found ones, and the two of its models drawn side by side.
local SETS = {
	shells = { file = "islandshells", set = "IslandShells", ui = "Shells", kinds = { "scallop", "conch" }, some = "castle,volley,stacks,cabana,pier,lifeguard,tower,ruins,bridge,landing,rim,tube1" },
	nuggets = { file = "desertnuggets", set = "DesertNuggets", ui = "Nuggets", kinds = { "lump", "quartz" }, some = "pool,gasback,petes,watertower,welcome,porch,livery,cart,walk,bridge,ridge,tent" },
	cards = { file = "postcards", set = "PastCards", ui = "Postcards", kinds = { "diner", "car", "bijou" }, some = "hats,records,quill,garden,candy,herald,alley,tower,mast,barn" },
	stashes = { file = "prisonstashes", set = "PrisonStashes", ui = "Stashes", kinds = { "bottle", "chess", "whistle" }, some = "bottle,hubcap,book,ball,coal,radio,hollow,chess,plate,tin" },
	globes = { file = "snowglobes", set = "SnowGlobes", ui = "Globes", kinds = { "pine", "cabin", "snowman" }, some = "cafe,tree,rink,icebox,gallery,gun,cairn,stand,hut,pool,ramp,cabin" },
}
local SET = SETS[process.env.SET or "shells"]
local FILE = SET.file
local shared = game:GetService("ReplicatedStorage").Shared
local Shells = emu.require(shared[SET.set])
local Popup = emu.require(client.Popups[SET.ui])
local Panel = emu.require(client.Panels[SET.ui])
local CShells = emu.require(client[SET.set])
local some = SET.some
local everyone = {}
for _, s in Shells.LIST do
	table.insert(everyone, s.id)
end
local CASES = {
	panel = function(ctx)
		player:SetAttribute(Shells.ATTR, some)
		Panel.open(ctx)
	end,
	panelall = function(ctx)
		player:SetAttribute(Shells.ATTR, table.concat(everyone, ","))
		Panel.open(ctx)
	end,
	prize = function(ctx)
		Popup._card(ctx, function() end)
	end,
	-- Every kind big, as the set's picture draws it (sets with a picture of their own).
	kinds = function(ctx)
		-- (The postcards: every one of them.)
		for i, s in if CShells.face then Shells.LIST else {} do
			CShells.face(ctx.gui, s.kind, 10 + (i - 1) % 5 * 254, 6 + math.floor((i - 1) / 5) * 172, 244, 5)
		end
		if CShells.face then
			return
		end
		for i, kind in if CShells.picture then SET.kinds else {} do
			local v = CShells.picture(ctx.gui, 380, UDim2.new(0.5, (i - (#SET.kinds + 1) / 2) * 400, 0.5, 0), 5)
			v.Model:Destroy()
			CShells._build({ id = kind, kind = kind }).Parent = v
		end
	end,
	pill = function(_ctx)
		player:SetAttribute(Shells.ATTR, some)
		CShells._pill(false)
		CShells._pill(true)
	end,
}
if not CShells._pill then
	-- (A set whose counter is only made on its island.)
	CASES.pill = nil
end
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 } }
for case, fn in CASES do
	-- (Only the models, no words: drawn when asked for, not in the text check.)
	if case == "kinds" and process.env.CASES == nil then
		continue
	end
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
		gui.Name = "Cartopia"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a3a44"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local ok, err = pcall(fn, { gui = root, open = function() end, toast = function() end, close = function() end })
		if not ok then
			print(`{case} {name}: {err}`)
		end
		Emu.resumeWaits()
		local nodes = Gui.dump(gui, W, H)
		fs.writeFile(`build/{FILE}-{case}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		if CShells._pill then
			CShells._pill(false)
		end
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile(`build/{FILE}.json`, serde.encode("json", { parts = {} }))
-- The set's kinds side by side, close up.
for i, kind in if CShells._build then SET.kinds else {} do
	local m = CShells._build({ id = kind, kind = kind })
	m:PivotTo(roblox.CFrame.new((i - (#SET.kinds + 1) / 2) * (if #SET.kinds > 2 then 2.6 else 4.4), 0, 0))
	m.Parent = game.Workspace
end
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile(`build/{FILE}-models.json`, serde.encode("json", { parts = parts }))
fs.writeFile(`build/{FILE}-models-cam.json`, serde.encode("json", { from = { 0, 1.5, 7.5 }, at = { 0, 0, 0 }, fov = 50, far = 200 }))
print("ok")
