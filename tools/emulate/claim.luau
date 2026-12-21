--!nocheck
-- The plot picker (client/Popups/Claim) over a shared world with a few towns claimed: writes its
-- screen for render.mjs, at a laptop's size and (SIZE=WxH) any other.
--
--   lune run tools/emulate/claim.luau build/place.rbxl
--   node tools/emulate/render.mjs <web repo> build/claim.json build/claim.png build/claim-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector2, Vector3 = roblox.Instance, roblox.Vector2, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local W, H = 1280, 800
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
end
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, nil, TownView.GRASS, function(p)
	TownView.groundTexture(p, "grass", Vector3.zero)
end)
World.setOwner(world, 0, 2, "Rosa")
World.setOwner(world, 3, 3, "Milo the Magnificent")

local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
Instance.new("PlayerGui").Parent = player
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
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
remotes.Parent = RS
local three = {}
pcall(roblox.implementMethod, "RunService", "Set3dRenderingEnabled", function(_, on)
	table.insert(three, on)
end)

local hud = Instance.new("ScreenGui")
hud.Name = "Cartopia"
hud.Parent = player.PlayerGui
player:SetAttribute("NeedsPlot", true)
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Claim = emu.require(client.Popups.Claim)
local picker = Claim.start({ gui = hud, toast = function() end })
Emu.resumeWaits()

-- First the fly-over: the camera low over the best free plot, its beacon, the card along the foot.
local fly = player.PlayerGui:FindFirstChild("PlotPicker")
assert(fly, "no fly-over picker")
assert(game.Workspace:FindFirstChild("ClaimBeacon") and game.Workspace.ClaimBeacon:FindFirstChild("Beam", true), "no beacon over the picked plot")
assert(fly:FindFirstChild("Build", true) and fly:FindFirstChild("Prev", true) and fly:FindFirstChild("Next", true), "the card's buttons are missing")
assert(three[#three] == true, "the 3D world should be on for the fly-over")
local c = game.Workspace.CurrentCamera
local look = c.Focus.Position
print(`fly-over: camera {math.floor((c.CFrame.Position - look).Magnitude)} studs from the plot at {look}`)
assert((c.CFrame.Position - look).Magnitude < 800, "the camera stands too far back (slow PCs stop drawing the world)")
-- The FREE PLOT tag hangs straight over the beam, wherever the camera turns: its board's offset
-- turns with whatever it's on, and the beam is a cylinder laid on its side (2026-12-09 the tag
-- drifted off sideways and circled the beam).
do
	local beam = game.Workspace.ClaimBeacon:FindFirstChild("Beam", true)
	local board = game.Workspace.ClaimBeacon:FindFirstChild("Tag", true)
	local a = board.Adornee
	local at = a.CFrame:PointToWorldSpace(board.StudsOffsetWorldSpace)
	local b = beam.CFrame.Position
	assert(math.abs(at.X - b.X) < 0.5 and math.abs(at.Z - b.Z) < 0.5, `the tag sits {math.floor((Vector3.new(at.X, 0, at.Z) - Vector3.new(b.X, 0, b.Z)).Magnitude)} studs off the beam`)
	assert(at.Y > b.Y + beam.Size.X / 2, "the tag should float over the beam's top")
end
-- Its 3D scene near the plot (the town world as built; car/building meshes aren't in the sandbox).
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		local dx, dz = p.X - look.X, p.Z - look.Z
		if math.sqrt(dx * dx + dz * dz) < 2600 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
-- The beacon's tag is a BillboardGui on the beam; the dump finds boards under PlayerGui.
local tag = game.Workspace.ClaimBeacon:FindFirstChild("Tag", true)
if tag then
	tag.Parent = player.PlayerGui
end
fs.writeFile("build/claim-fly.json", serde.encode("json", { parts = parts }))
fs.writeFile("build/claim-fly-gui.json", serde.encode("json", { nodes = Gui.dump(fly, W, H), bubbles = {} }))
fs.writeFile("build/claim-fly-cam.json", serde.encode("json", { from = { c.CFrame.Position.X, c.CFrame.Position.Y, c.CFrame.Position.Z }, at = { (c.CFrame.Position + c.CFrame.LookVector * 650).X, (c.CFrame.Position + c.CFrame.LookVector * 650).Y, (c.CFrame.Position + c.CFrame.LookVector * 650).Z }, fov = c.FieldOfView, far = 12000 }))

-- Then the flat map, as its button opens it.
picker.map()
Emu.resumeWaits()
local map = player.PlayerGui:FindFirstChild("PlotMap")
assert(map, "no plot map")
local claims, names = 0, 0
local picked = 0
if map.Board:FindFirstChild("Art") then
	-- The world map's art (shared/PlotMapArt uploaded): a tap on every free lawn, a town picture
	-- and the owner's face on every taken one, one glowing pick.
	for _, d in map.Board:GetChildren() do
		claims += if string.match(d.Name, "^Tap%d+$") then 1 else 0
		names += if string.match(d.Name, "^Owner%d+$") then 1 else 0
		picked += if d.Name == "Glow" then 1 else 0
	end
else
	for _, lot in map.Board:GetChildren() do
		if string.match(lot.Name, "^Plot%d+$") then
			claims += if lot:FindFirstChild("Sign") and lot:FindFirstChild("Tap") then 1 else 0
			names += if lot:FindFirstChild("Owner") then 1 else 0
			picked += if lot:FindFirstChild("Picked") then 1 else 0
		end
	end
end
assert(picked == 1, `one plot should be picked to start with, not {picked}`)
assert(map:FindFirstChild("Card", true), "no card")
print(`{claims} plots for sale, {names} towns with their owner; 3D drawing turned {if three[#three] == false then "off" else "on"}`)
assert(claims == World.COUNT - 2 and names == 2, "expected a button on every free plot and a name on every town")
assert(three[#three] == false, "the 3D world should be off behind the map")
local nodes = Gui.dump(map, W, H)
fs.writeFile("build/claim.json", serde.encode("json", { parts = {} }))
fs.writeFile("build/claim-gui.json", serde.encode("json", { nodes = nodes, bubbles = {} }))
print("ok")

-- A brand new town waits behind the picker at tutorial step 0: the tutorial's card (and any
-- queued pop-up) must not show over Pick Your Spot, only once the town is built.
do
	local store = emu.require(RS.Shared.Game.store)
	store.useGame.setState({ tutorial = 0, level = 1, coins = 2500, townName = "My Town" })
	local root = hud:FindFirstChild("Root") or hud
	local ctx = { gui = root, panel = function() return nil end }
	local Tut = emu.require(client.Popups.Tutorial)
	local thread = coroutine.create(function()
		local ok, err = pcall(Tut.start, ctx)
		if not ok then
			print(`(tutorial start: {err})`)
		end
	end)
	coroutine.resume(thread)
	Emu.resumeWaits()
	Tut.refresh()
	local over = root:FindFirstChild("Tutorial")
	print(`tutorial card while picking: {if over then "SHOWN" else "hidden"}`)
	assert(not over, "the tutorial's card shows over the plot picker")
	player:SetAttribute("NeedsPlot", false)
	-- (Lune fires no attribute signals; in the game Claim's update takes the picker down here and
	-- clears PickingPlot, client/Picking.)
	player:SetAttribute("PickingPlot", nil)
	Tut.refresh()
	local after = root:FindFirstChild("Tutorial")
	print(`tutorial card once the town is built: {if after then "shown" else "HIDDEN"}`)
	assert(after, "the tutorial's card should show once the plot is picked")
end
