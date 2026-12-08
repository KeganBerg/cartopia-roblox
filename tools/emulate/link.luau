--!nocheck
-- Draws the shared world (server/World) with a starting town on plot 0, its countryside
-- (client/Countryside) and the roadside (client/WorldLife), and checks the road that joins the
-- town to the world's roads (shared/TownLink):
--   * no part with a Texture lies under the spur or the lane in (the meadow is cut away);
--   * no wild plant, roadside tree or lamp stands on them;
--   * a car can drive it: from the middle of the world road, up the spur, along the lane to the
--     town's own road, the ground never steps more than 0.5 studs and nothing solid is in the way.
-- Then writes parts and cameras for tools/emulate/render.mjs:
--
--   lune run tools/emulate/link.luau build/place.rbxl [plot]
--
-- writes build/link.json and build/link-{above,town,drive1..4}-cam.json. BLOCK=1 puts a building on
-- the straight way in, to see the lane go round it.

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
local data = emu.require(RS.Shared.Game.data)
local Towns = emu.require(SSS.Server.Towns)
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Link = emu.require(RS.Shared.TownLink)
local Builder = emu.require(RS.Shared.Models.Builder)
if process.env.NO_MESHES == nil then
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
end
local PLOT = tonumber(process.args[2] or "0")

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
local origin = World.origin(PLOT)
local view = TownView.new(folder, "Player1", origin, 1, function() end)
local save = towns:save(1)
if process.env.BLOCK then
	-- A building on the straight way in (drawn as a lot; only its tiles matter here).
	local straight = Link.tiles(origin.X, origin.Z, save.roads, {})
	local x, z = string.match(straight[6], "^(-?%d+),(-?%d+)$")
	save = table.clone(save)
	save.buildings = table.clone(save.buildings or {})
	table.insert(save.buildings, { uid = "block", def = "cinema", x = tonumber(x), z = tonumber(z), level = 1 })
end
view:render(save)
World.setOwner(world, PLOT, 1, "Rosa")
local lane = string.split(folder.Player1:GetAttribute("Link") or "", ";")
if lane[1] == "" then
	lane = {}
end
print(`lane in: {#lane} tiles: {table.concat(lane, " ")}`)
assert(#lane > 0, "no lane in from the spur")

-- The player's own countryside and the roadside.
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Countryside = emu.require(Client.Countryside)
pcall(Builder.useLibrary, 1)
-- It waits a frame between plots (to keep the loading screen smooth): time moves on until it's done.
local drawn = false
coroutine.resume(coroutine.create(function()
	Countryside.draw(origin, game.Workspace)(save)
	drawn = true
end))
while not drawn do
	Emu.resumeWaits()
end
local WorldLife = emu.require(Client.WorldLife)
local ax, az, bx, bz, dx, dz = Link.spurXZ(origin.X, origin.Z)
local stepRoads = WorldLife.attach(world)
stepRoads(0.1, Vector3.new(bx, 300, bz), nil)

-- Where the car drives: the world road's middle, the spur, the lane's tiles, the town's road.
local function tileAt(k)
	local x, z = string.match(k, "^(-?%d+),(-?%d+)$")
	return view:tileToWorld(tonumber(x), tonumber(z))
end
local route = { Vector3.new(bx + dx * 22, 0, bz + dz * 22), Vector3.new(ax, 0, az) }
for _, k in lane do
	table.insert(route, tileAt(k))
end
-- The town road tile the lane joins.
do
	local last = lane[#lane]
	local x, z = string.match(last, "^(-?%d+),(-?%d+)$")
	local set = {}
	for _, k in save.roads do
		set[k] = true
	end
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local k = `{tonumber(x) + d[1]},{tonumber(z) + d[2]}`
		if set[k] then
			table.insert(route, tileAt(k))
			break
		end
	end
end

-- Every part, once: with its CFrame and size, for the checks below.
local solids, textured, plants = {}, {}, {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") then
		local p = d.CFrame.Position
		if math.abs(p.X - ax) > 900 or math.abs(p.Z - az) > 900 then
			continue
		end
		if d:FindFirstChildOfClass("Texture") then
			table.insert(textured, d)
		end
		if d.CanCollide and d.Transparency < 1 then
			table.insert(solids, d)
		end
		local inWild = d:FindFirstAncestor("Wilds") or d:FindFirstAncestor("Verges") or d:FindFirstAncestor("WorldWilds")
		if inWild then
			table.insert(plants, d)
		end
	end
end

-- The top of the highest solid under (x, z), below `under`.
local function ground(x, z, under)
	local best = -math.huge
	for _, d in solids do
		local l = d.CFrame:PointToObjectSpace(Vector3.new(x, 0, z))
		local s = d.Size
		-- The part's top face at this point (it may be tipped, as the spur is).
		local up = d.CFrame.UpVector
		if up.Y < 0.99 then
			-- Only flat-ish tops count as ground.
			if up.Y < 0.9 then
				continue
			end
		end
		local top = d.CFrame * CFrame.new(0, s.Y / 2, 0)
		-- Where the vertical line through (x, z) meets the top plane.
		local n = up
		local y = top.Position.Y - (n.X * (x - top.Position.X) + n.Z * (z - top.Position.Z)) / n.Y
		local lp = d.CFrame:PointToObjectSpace(Vector3.new(x, y, z))
		if math.abs(lp.X) <= s.X / 2 + 0.01 and math.abs(lp.Z) <= s.Z / 2 + 0.01 and y <= under and y > best then
			best = y
		end
	end
	return best
end

local steps, last, worst, blocked = 0, nil, 0, {}
for i = 1, #route - 1 do
	local a, b = route[i], route[i + 1]
	local n = math.ceil((b - a).Magnitude)
	for j = 0, n do
		local p = a:Lerp(b, j / n)
		-- For each of the car's wheel tracks, 4 studs either side of the middle.
		local side = Vector3.new(-(b - a).Unit.Z, 0, (b - a).Unit.X) * 4
		for _, q in { p - side, p, p + side } do
			local y = ground(q.X, q.Z, 3)
			assert(y > -math.huge, `nothing to drive on at {q}`)
			if q == p then
				if last then
					worst = math.max(worst, math.abs(y - last))
				end
				last = y
			end
			-- Anything solid from a little over the road up to a car's roof.
			local hit = ground(q.X, q.Z, y + 6)
			if hit > y + 0.6 then
				table.insert(blocked, `{q} at {hit} over {y}`)
			end
		end
		steps += 1
	end
end
print(`drove {steps} studs from the world road into town; biggest step {string.format("%.2f", worst)} studs`)
assert(worst <= 0.5, `a step of {worst} studs on the way in`)
assert(#blocked == 0, `in the way: {table.concat(blocked, "; ", 1, math.min(5, #blocked))}`)

-- The spur and lane's footprints, and whatever lies under or on them.
local rects = { { Link.rectXZ(origin.X, origin.Z) } }
for _, k in lane do
	local c = tileAt(k)
	table.insert(rects, { c.X - 10, c.X + 10, c.Z - 10, c.Z + 10 })
end
local function onRoad(d, pad)
	local c, s = d.CFrame.Position, d.Size
	for _, r in rects do
		if c.X - s.X / 2 < r[2] - pad and c.X + s.X / 2 > r[1] + pad and c.Z - s.Z / 2 < r[4] - pad and c.Z + s.Z / 2 > r[3] + pad then
			return true
		end
	end
	return false
end
for _, d in textured do
	assert(not onRoad(d, 0.01), `{d:GetFullName()} has a Texture under the link road at {d.CFrame.Position}`)
end
local onIt = 0
for _, d in plants do
	if onRoad(d, 1) then
		onIt += 1
		print(`  on the link: {d:GetFullName()} at {d.CFrame.Position}`)
	end
end
assert(onIt == 0, `{onIt} plants on the link road`)
print(`{#plants} plant and roadside parts near the link, none on it`)
print("checks passed")

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if math.abs(p.X - ax) < 1500 and math.abs(p.Z - az) < 1500 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/link.json", serde.encode("json", { parts = parts }))
print(`drew {#parts} parts`)
local function cam(name, from, at, fov)
	fs.writeFile(`build/link-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov, far = 12000 }))
end
local out = Vector3.new(dx, 0, dz)
local mid = Vector3.new((ax + bx) / 2, 0, (az + bz) / 2)
-- From over the world road, looking up the spur into town.
cam("above", mid + out * 260 + Vector3.new(0, 180, 0) + Vector3.new(-dz, 0, dx) * 120, mid - out * 120, 50)
-- The town view's angle over the town (75, 80, 75).
cam("town", origin + Vector3.new(75, 80, 75).Unit * 2200, origin, 45)
-- A driver's eye on the way in, at four points along the route.
local stops = { route[1] + out * 6, route[2] + out * 50, route[2] - out * 5, route[math.max(3, #route - 1)] }
for i, p in stops do
	local nextP = route[math.min(#route, i + 1)]
	local look = if i == 1 then route[2] elseif i == 4 then route[#route] else route[math.min(#route, 3)]
	if (look - p).Magnitude < 5 then
		look = p - out * 60
	end
	local dir = (Vector3.new(look.X, 0, look.Z) - Vector3.new(p.X, 0, p.Z)).Unit
	cam(`drive{i}`, p - dir * 30 + Vector3.new(0, 11, 0), p + dir * 40 + Vector3.new(0, 3, 0), 70)
end
print("cameras written")
