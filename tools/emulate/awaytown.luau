--!nocheck
-- Another player's town seen from this player's screen (client/AwayLife): their town drawn by the
-- server (TownView, with its "Life" for other screens) and its cars driven here by the same traffic
-- sim as the owner's. Checks no two cars on its roads overlap, how many are out driving, and
-- (before AwayLife runs) how the server's parked layout looks:
--
--   lune run tools/emulate/awaytown.luau build/place.rbxl [seconds]

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local SECONDS = tonumber(process.args[2] or "60")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local NOW = 1760000000000
emu.require(RS.Shared.Game.__js).setClock(function()
	return NOW
end)
local store = emu.require(RS.Shared.Game.store)
local data = emu.require(RS.Shared.Game.data)
local Catalog = emu.require(RS.Shared.Models.Catalog)
local Towns = emu.require(SSS.Server.Towns)
local TownView = emu.require(SSS.Server.TownView)
local towns = Towns.new(store, function()
	return NOW
end)
towns:open(2, nil)
-- A busy town: the showcase layout's buildings, and a garage full of everyday cars and two buses.
local town = serde.decode("json", fs.readFile("tools/emulate/showcase-town.json"))
local cars = {}
local ids = {}
for _, d in data.CARS do
	if d.price and d.price <= 30000 and d.body ~= "bus" then
		table.insert(ids, d.id)
	end
end
table.sort(ids)
for i = 1, 16 do
	local id = if i <= 2 then "schoolbus" else ids[(i * 7) % #ids + 1]
	table.insert(cars, { uid = `car{i}`, model = id, color = "#e53935", upgrades = { engine = 0, tires = 0, turbo = 0, weight = 0 } })
end
-- Each business's driver works there.
local bs = town.buildings
local k = 0
for _, b in bs do
	local def = data.buildingDef(b.def)
	if def and def.jobs and k < #cars then
		k += 1
		b.car = cars[k].uid
	end
end
towns:_with(2, function()
	store.useGame.setState({ level = 60, buildings = bs, cars = cars })
end)
local save = towns:snapshot(2).save
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = game.Workspace
Emu.fakeMeshPacks(emu)
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
local view = TownView.new(folder, "Player2", Vector3.new(0, 0, 0), 2, function() end)
view:render(save)
pcall(Builder.useLibrary, 1)
print(`town: {#save.roads} road tiles, {#save.buildings} buildings, {#save.cars} cars; Life {#(view.folder:GetAttribute("Life") or "")} chars`)

-- Each car's size as drawn at full size (the server parks them at full size): length and width.
local extents = {}
for _, m in view.folder.Cars:GetChildren() do
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			lo = lo:Min(d.CFrame.Position - d.Size / 2)
			hi = hi:Max(d.CFrame.Position + d.Size / 2)
		end
	end
	local e = hi - lo
	extents[m.Name] = { math.max(e.X, e.Z) / m:GetScale(), math.min(e.X, e.Z) / m:GetScale() }
end

-- Footprints on the ground (x, z, half length, half width, yaw) and whether two overlap.
local function corners(p)
	local c, s = math.cos(p.yaw), math.sin(p.yaw)
	-- Car models face +Z: length along the look direction.
	local fx, fz = s, c
	local rx, rz = c, -s
	local out = {}
	for _, q in { { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } } do
		table.insert(out, { p.x + fx * p.hl * q[1] + rx * p.hw * q[2], p.z + fz * p.hl * q[1] + rz * p.hw * q[2] })
	end
	return out
end
local function overlap(a, b)
	local ca, cb = corners(a), corners(b)
	for _, poly in { ca, cb } do
		for i = 1, 4 do
			local p1, p2 = poly[i], poly[i % 4 + 1]
			local nx, nz = -(p2[2] - p1[2]), p2[1] - p1[1]
			local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
			for _, p in ca do
				local d = p[1] * nx + p[2] * nz
				amin, amax = math.min(amin, d), math.max(amax, d)
			end
			for _, p in cb do
				local d = p[1] * nx + p[2] * nz
				bmin, bmax = math.min(bmin, d), math.max(bmax, d)
			end
			if amax <= bmin or bmax <= amin then
				return false
			end
		end
	end
	return true
end
local function footprints()
	local out = {}
	for _, m in view.folder.Cars:GetChildren() do
		local cf = m:GetPivot()
		if cf.Position.Y < -1000 then
			continue
		end
		local e = extents[m.Name] or { 10, 6 }
		local k = m:GetScale()
		local look = cf.LookVector
		-- (A little inside the body: mirrors and bumpers brushing don't count.)
		table.insert(out, { name = m.Name, x = cf.Position.X, z = cf.Position.Z, hl = e[1] * k * 0.45, hw = e[2] * k * 0.45, yaw = math.atan2(look.X, look.Z) })
	end
	return out
end
local function countOverlaps()
	local f = footprints()
	local n, pairs_ = 0, {}
	for i = 1, #f do
		for j = i + 1, #f do
			if overlap(f[i], f[j]) then
				n += 1
				table.insert(pairs_, `{f[i].name}/{f[j].name}`)
			end
		end
	end
	return n, #f, pairs_
end
local n0, shown0, p0 = countOverlaps()
print(`before (server's parked layout, nobody driving it): {shown0} cars, {n0} overlapping pairs {table.concat(p0, " ", 1, math.min(#p0, 4))}`)

local cam = Instance.new("Camera")
cam.ViewportSize = roblox.Vector2.new(1280, 800)
cam.CFrame = CFrame.lookAt(Vector3.new(0, 40, -120), Vector3.new(0, 0, 0))
game.Workspace.CurrentCamera = cam
local AwayLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AwayLife)
local dt = 1 / 30
local worst, framesWith, shownMax, shownSum, samples = 0, 0, 0, 0, 0
local example = ""
local moved = {}
local last = {}
for step = 1, math.floor(SECONDS / dt) do
	AwayLife.step(dt, cam.CFrame.Position)
	if step < 60 then
		continue
	end
	local n, shown, p = countOverlaps()
	samples += 1
	shownSum += shown
	shownMax = math.max(shownMax, shown)
	if n > 0 then
		framesWith += 1
		if n > worst then
			worst, example = n, table.concat(p, " ", 1, math.min(#p, 4))
		end
	end
	for _, m in view.folder.Cars:GetChildren() do
		local pos = m:GetPivot().Position
		if pos.Y > -1000 and last[m.Name] and (pos - last[m.Name]).Magnitude > 0.05 then
			moved[m.Name] = true
		end
		last[m.Name] = pos
	end
end
local nMoved = 0
for _ in moved do
	nMoved += 1
end
print(`after (driven here): {math.floor(shownSum / math.max(1, samples) * 10) / 10} cars out on average (max {shownMax}), {nMoved} drove; frames with cars overlapping {framesWith} of {samples} (worst {worst} pairs {example})`)
assert(nMoved > 0, "nobody drove")

-- Walking away past FAR: the town stops and its cars go out of sight, not frozen mid-road or back
-- on the server's parked spots (which looked like cars stuck all over the roads from a distance).
local far = Vector3.new(5000, 40, 5000)
for _ = 1, 3 do
	AwayLife.step(dt, far)
end
local left = 0
for _, m in view.folder.Cars:GetChildren() do
	if m:GetPivot().Position.Y > -1000 then
		left += 1
	end
end
-- ...and when the server parks them again (the town changed), they're put away again.
view:render(towns:save(2))
for _ = 1, 30 do
	AwayLife.step(dt, far)
end
local back = 0
for _, m in view.folder.Cars:GetChildren() do
	if m:GetPivot().Position.Y > -1000 then
		back += 1
	end
end
print(`far away: {left} cars left showing after it stopped, {back} after the server parked them again`)
assert(left == 0 and back == 0, "a stopped town's cars still show")
