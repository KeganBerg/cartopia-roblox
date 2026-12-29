--!nocheck
-- The Breakaway's chase on the screen (client/Popups/Breakaway): SHOW=fuel (KEEP UP!), losing (it's
-- getting away), dry (run dry, LEAP IN beside it), hold (in its seat), off (off the road), link (the
-- card for the third link), last (for the fifth), photo (the picture on its posters: client/SignPhoto).
--   SHOW=<case> lune run tools/emulate/breakawayhud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/empty.json out.png build/breakawayhud-<case>-laptop-gui.json
--   (SIZE=1366x768; -sideways with SIZE=844x390 is a phone on its side. No SHOW: all but the photo.)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2

pcall(roblox.implementProperty, "Frame", "AbsoluteSize", function(inst)
	return inst:GetAttribute("EmuAbs") or Vector2.zero
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Homes" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "StoryRace", "AfterDark", "AfterDarkRace", "CarOfTheNight" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
local store = emu.require(SH.Game.store)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
store.useGame.setState({ coins = 48250, bucks = 145, level = 12, cars = { { uid = "c1", model = "kaze", color = "#1e88e5" } } })

local W, H = 1366, 768
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "^(%d+)x(%d+)$")
	W, H = tonumber(w), tonumber(h)
end
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam

local gui = Instance.new("ScreenGui")
gui.Name = "Cartopia"
gui.Parent = player.PlayerGui
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1.3) -- (client/Hud.fit)
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromOffset(W / sc, H / sc)
root.Parent = gui
root.AbsolutePosition = Vector2.zero -- (the stack lays out from it)
local scale = Instance.new("UIScale")
scale.Scale = sc
scale.Parent = root
root:SetAttribute("EmuAbs", Vector2.new(W, H))
local toasts = Instance.new("Frame")
toasts.Name = "Toasts"
toasts.BackgroundTransparency = 1
toasts.Parent = root
fs.writeFile("build/empty.json", serde.encode("json", { parts = {} }))

-- (Real car meshes in the prize pictures.)
Emu.fakeMeshPacks(emu)
local Builder = emu.require(SH.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
-- (The model library as the server builds it, with only the car the prize pictures show.)
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = lib
local carModel = Builder.build("breakaway", roblox.Color3.fromHex("#a3170e"))
if carModel then
	carModel.Name = "breakaway"
	carModel.Parent = cars
end
lib.Parent = RS
local uis = game:GetService("UserInputService")
uis.GamepadEnabled = false
local Hud = emu.require(client.Popups.Breakaway)
local SIZES = { laptop = { 1366, 768 }, sideways = { 844, 390 } }
local function draw(show: string, size: string)
	local w, h = SIZES[size][1], SIZES[size][2]
	cam.ViewportSize = Vector2.new(w, h)
	uis.TouchEnabled = size ~= "laptop"
	uis.KeyboardEnabled = size == "laptop"
	Hud.leap(nil, nil, function() end)
	Hud.hide()
	for _, d in root:GetChildren() do
		if d ~= scale then
			d:Destroy()
		end
	end
	scale.Scale = math.clamp(math.min(w / 1280, h / 800), 0.66, 1.3)
	root.Size = UDim2.fromOffset(w / scale.Scale, h / scale.Scale)
	root.AbsoluteSize = Vector2.new(w, h)
	if show == "fuel" then
		Hud.show("fuel", 0.62, 2, "KEEP UP!", false)
	elseif show == "losing" then
		Hud.show("fuel", 0.62, 2, "IT'S GETTING AWAY!", true)
	elseif show == "dry" then
		Hud.show("fuel", 0.08, 5, "GET BESIDE IT!", false)
		Hud.leap(0.62, 0.3, function() end)
	elseif show == "drytoast" or show == "today" then
		-- (The game's own message, drawn by client/Ui: over the leap button, which goes below it, and the
		-- longest there are.)
		local t = Instance.new("Frame")
		t.Name = "Toasts"
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Position = UDim2.new(0.5, 0, 0, if show == "today" then 60 else 300)
		t.Size = UDim2.fromOffset(700, 200)
		t.Parent = root
		local Ui = emu.require(client.Ui)
		Ui.inHud = true
		local list = if show == "today" then { "🔗 Today's link won! Next one tomorrow.", "🔗 Got this link! Next: Sundown Badlands.", "🔗 Caught it today! Race it again tomorrow.", "🔗 Someone caught it! Loose in a minute.", "🔗 It hides in dust and jumps the canyon!", "Two lines of any other message, long enough that they have to wrap round in the box they're in." } else { "🔗 Tank's dry! Get beside it and leap in." }
		local y = 0
		for n, text in list do
			local one = Ui.toast(t, text, n)
			one.AnchorPoint = Vector2.new(0.5, 0)
			one.Position = UDim2.new(0.5, 0, 0, y)
			one.AbsoluteSize = Vector2.new(one.Size.X.Offset, one.Size.Y.Offset) * scale.Scale
			one.AbsolutePosition = Vector2.new(0, (t.Position.Y.Offset + y) * scale.Scale)
			y += one.Size.Y.Offset + 14
			print(size, text, one.Size.X.Offset, one.Size.Y.Offset)
		end
		if show == "drytoast" then
			Hud.show("fuel", 0.08, 5, "GET BESIDE IT!", false)
			Hud.leap(0.5, 0.3, function() end)
		end
	elseif show == "hold" then
		Hud.show("hold", 0.45, 5, "HOLD IT ON THE ROAD!", false)
	elseif show == "off" then
		Hud.show("hold", 0.45, 5, "BACK ON THE ROAD!", true)
	elseif show == "link" then
		Hud.won(3)
	elseif show == "last" then
		Hud.won(5)
	elseif show == "photo" then
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(980, 244)
		f.Position = UDim2.fromOffset(40, 40)
		f.Parent = root
		assert(emu.require(client.SignPhoto).draw(f, { car = "breakaway", color = "#a3170e" }))
	end
	-- (The harness doesn't step tweens: the pop-ins are run to their end.)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Parent ~= root then
			d.Scale = 1
		end
	end
	fs.writeFile(`build/breakawayhud-{show}-{size}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, w, h), bubbles = {} }))
end
-- (The picture last, and only when asked for: the text check has nothing to read in it.)
for _, show in if process.env.SHOW then { process.env.SHOW } else { "fuel", "losing", "dry", "hold", "off", "link", "last", "today" } do
	for size in SIZES do
		draw(show, size)
	end
end
print("ok")
