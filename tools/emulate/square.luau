--!nocheck
-- Draws the shared world (server/World) with a town on plot 0 and the Crate Carousel on its town
-- square (client/TownSquare), and writes parts and cameras for tools/emulate/render.mjs:
--
--   lune run tools/emulate/square.luau build/place.rbxl [t]
--
-- writes build/square.json and build/square-{walk,near,above,town}-cam.json. t: the carousel's
-- clock (seconds), to catch a lid mid-peek (0.8 = the first crate at the top of its peek).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local NOW = 1760000000000
emu.require(RS.Shared.Game.__js).setClock(function()
	return NOW
end)
local store = emu.require(RS.Shared.Game.store)
local Towns = emu.require(SSS.Server.Towns)
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Square = emu.require(RS.Shared.TownSquare)
local Builder = emu.require(RS.Shared.Models.Builder)
if process.env.NO_MESHES == nil then
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
end

TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)
local towns = Towns.new(store, function()
	return NOW
end)
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = game.Workspace
towns:open(1, nil)
towns:run(1, "renameTown", "Rosaville")
local view = TownView.new(folder, "Player1", World.origin(0), 1, function() end)
view:render(towns:save(1))
World.setOwner(world, 0, 1, "Rosa")

-- The squares are paved, with no meadow picture under them.
local origin = World.origin(0)
local x0, x1, z0, z1 = Square.rect(origin)
for _, d in world.Ground:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Meadow" then
		local c, s = d.CFrame.Position, d.Size
		local overlap = c.X - s.X / 2 < x1 - 0.01 and c.X + s.X / 2 > x0 + 0.01 and c.Z - s.Z / 2 < z1 - 0.01 and c.Z + s.Z / 2 > z0 + 0.01
		assert(not overlap, `meadow {c} lies under plot 0's town square`)
	end
end
assert(#world.Squares:GetChildren() == World.COUNT * 5, "a square on every plot")

-- A player whose Roblox rules allow paid crates (RESTRICTED=1: where they're restricted).
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local Policy = emu.require(RS.Shared.Policy)
local rules = Policy.fromInfo({ ArePaidRandomItemsRestricted = process.env.RESTRICTED ~= nil, AllowedExternalLinkReferences = {}, IsContentSharingAllowed = true, IsPaidItemTradingAllowed = true })
for k, v in Policy.toAttributes(rules) do
	player:SetAttribute(k, v)
end

-- The carousel (and the roadside, which must keep off the square).
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local TownSquare = emu.require(Client.TownSquare)
local slots = Square.slots(origin)
local t = tonumber(process.args[2] or "0.8")
TownSquare.preview(slots.crates, game.Workspace, t)
local WorldLife = emu.require(Client.WorldLife)
pcall(Builder.useLibrary, 1)
local stepRoads = WorldLife.attach(world)
stepRoads(0.1, slots.crates.Position + Vector3.new(0, 40, 0), nil)
for _, d in game.Workspace.Verges:GetDescendants() do
	if d:IsA("Model") and d.Parent and d.Parent.Parent == game.Workspace.Verges then
		local p = d:GetPivot().Position
		-- (Street lamps stand along the kerb, at the square's road edge too.)
		assert(d.Name == "prop:lamp" or not Square.covers(p.X, p.Z), `{d.Name} grows on a town square at {p}`)
	end
end

local carousel = game.Workspace.CrateCarousel
local n = 0
for _, d in carousel:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
print(`carousel: {n} parts`)

local parts = {}
local mid = slots.crates.Position
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if math.abs(p.X - mid.X) < 1600 and math.abs(p.Z - mid.Z) < 1600 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/square.json", serde.encode("json", { parts = parts }))
print(`drew {#parts} parts`)
local function cam(name, from, at, fov)
	fs.writeFile(`build/square-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
local f = Square.frame(origin)
-- Walking up from the road (as Roblox's follow camera sits behind the avatar).
cam("walk", (f * CFrame.new(-10, 14, 75)).Position, (f * CFrame.new(-40, 10, 0)).Position, 70)
cam("near", (slots.crates * CFrame.new(18, 9, 34)).Position, (slots.crates * CFrame.new(0, 9, 0)).Position, 70)
-- The whole square from above the road, the pad's half empty.
cam("above", (f * CFrame.new(0, 120, 200)).Position, f.Position, 50)
-- The town view's angle over the town (75, 80, 75).
cam("town", origin + Vector3.new(75, 80, 75).Unit * 2200, origin, 45)
print("cameras written")
