--!nocheck
-- Town traffic as the live game runs it: in the shared world (TownView.sharedGround, a real plot's
-- origin, the lane out to the world's roads), a big town, lots of cars. Every frame each drawn car's
-- four corners must stand on a road tile, the lane in, or the lot of a building it may park at.
--
--   lune run tools/emulate/townroads.luau build/place.rbxl [seconds] [extraCars] [plot]
--   TOWN_FILE=tools/emulate/showcase-town.json for that file's buildings.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local seconds = tonumber(process.args[2] or "") or 90
local extra = tonumber(process.args[3] or "") or 12
local PLOT = tonumber(process.args[4] or "") or 3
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
local Catalog = emu.require(RS.Shared.Models.Catalog)
local S = Catalog.SCALE
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function() end, TownView.GRASS)
local towns = Towns.new(store, function()
	return NOW
end)
towns:open(1, nil)
if process.env.TOWN_FILE then
	local town = serde.decode("json", fs.readFile(process.env.TOWN_FILE))
	towns:_with(1, function()
		store.useGame.setState({ level = 60, buildings = town.buildings, roads = town.roads or store.useGame.getState().roads })
	end)
end
towns:_with(1, function()
	local s = store.useGame.getState()
	local cars = table.clone(s.cars)
	local models = { "bus", "pickup", "sedan", "van", "hatch" }
	for i = 1, extra do
		local c = table.clone(cars[1])
		c.uid = `extra{i}`
		table.insert(cars, c)
	end
	store.useGame.setState({ cars = cars })
end)
-- FUZZ=<seed>: grows the roads at random like a player might (ADD tiles, default 60), and drops some.
if process.env.FUZZ then
	math.randomseed(tonumber(process.env.FUZZ))
	towns:_with(1, function()
		local s = store.useGame.getState()
		local taken, roads = {}, table.clone(s.roads)
		for _, b in s.buildings do
			taken[`{b.x},{b.z}`] = true
		end
		local have = {}
		for _, r in roads do
			have[r] = true
		end
		local G = emu.require(RS.Shared.Game.data).GRID
		local add = tonumber(process.env.ADD or "") or 60
		local tries = 0
		while add > 0 and tries < 5000 do
			tries += 1
			local r = roads[math.random(#roads)]
			local x, z = string.match(r, "(-?%d+),(-?%d+)")
			local d = ({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } })[math.random(4)]
			local k = `{tonumber(x) + d[1]},{tonumber(z) + d[2]}`
			local nx, nz = tonumber(x) + d[1], tonumber(z) + d[2]
			if nx >= 0 and nz >= 0 and nx < G and nz < G and not have[k] and not taken[k] then
				have[k] = true
				table.insert(roads, k)
				add -= 1
			end
		end
		local drop = tonumber(process.env.DROP or "") or 0
		for _ = 1, drop do
			local i = math.random(#roads)
			have[roads[i]] = nil
			table.remove(roads, i)
		end
		store.useGame.setState({ roads = roads })
	end)
end
local save = towns:snapshot(1).save
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = game.Workspace
Emu.fakeMeshPacks(emu)
emu.require(RS.Shared.Models.Builder).loadMeshes(1)
pcall(emu.require(RS.Shared.Models.Builder).useLibrary, 1)
local origin = World.origin(PLOT)
local view = TownView.new(folder, "Player1", origin, 1, function() end)
view:render(save)

local TownLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TownLife)
local update, step = TownLife.attach(view.folder)
update(save)

local ok = {}
for _, r in save.roads do
	ok[r] = "road"
end
local link = view.folder:GetAttribute("Link") or ""
local nLane = 0
for _, k in string.split(link, ";") do
	if k ~= "" then
		ok[k] = ok[k] or "lane"
		nLane += 1
	end
end
local data = emu.require(RS.Shared.Game.data)
for _, b in save.buildings do
	local def = data.buildingDef(b.def)
	local w = (def and def.size and def.size[1]) or (def and def.w) or 1
	local d = (def and def.size and def.size[2]) or (def and def.d) or 1
	for i = 0, math.max(w, d) - 1 do
		for j = 0, math.max(w, d) - 1 do
			ok[`{b.x + i},{b.z + j}`] = ok[`{b.x + i},{b.z + j}`] or "lot"
		end
	end
end
print(`plot {PLOT} origin {origin}, {#save.roads} roads, {nLane} lane tiles, {#save.buildings} buildings, {#save.cars} cars`)

local sizes = Catalog.TOWN_SIZE or {}
local DT = 1 / (tonumber(process.env.FPS or "") or 30)
local bad, frames, worst, report = 0, 0, {}, 0
for f = 1, math.floor(seconds / DT) do
	step(DT)
	for _, m in view.folder.Cars:GetChildren() do
		local cf = m:GetPivot()
		local p = cf.Position
		if p.Y < -1000 then
			continue
		end
		frames += 1
		local a = TownLife._traffic.agents:get(m.Name)
		local sz = sizes[m:GetAttribute("Model")] or { 0.8, 0.45 }
		local hl, hw = sz[1] * S / 2 * 0.9, sz[2] * S / 2 * 0.9
		local off = {}
		for _, c in { { hl, hw }, { hl, -hw }, { -hl, hw }, { -hl, -hw }, { 0, 0 } } do
			local q = cf.Position + cf.LookVector * c[1] + cf.RightVector * c[2]
			local tx, tz = view:worldToTile(q)
			if not ok[`{tx},{tz}`] then
				table.insert(off, `{tx},{tz}`)
			end
		end
		if #off > 0 then
			bad += 1
			worst[m.Name] = (worst[m.Name] or 0) + 1
			report += 1
			if report <= 12 then
				print(string.format("  %.1fs off road: %s corners on %s (centre tile %s) parked %s leaving %s tow %s v %.2f", f * DT, m.Name, table.concat(off, " "), table.concat({ view:worldToTile(p) }, ","), tostring(a and a.parked), tostring(a and a.leaving), tostring(a and a.tow), a and a.v or -1))
			end
		end
	end
end
print(`after {seconds}s: {bad} of {frames} car-frames had a corner off the roads/lots`)
for uid, n in worst do
	print(`  {uid}: {n} frames`)
end
