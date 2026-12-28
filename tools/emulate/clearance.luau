--!nocheck
-- Room between Velora City's cars (Kegan, 2026-12-15: "car clipping"): runs the city's traffic
-- (client/WorldLife) round a camera for a while, with the emergency vehicles called out often and
-- a wreck called in now and then (police and fire engine pulling in to the kerb), and checks every
-- frame that no moving car's footprint overlaps a car parked at the kerb (shared/Metro's "car"
-- props, the model client/CityProps picks for it) or another moving car. Footprints are each
-- model's own outline (Catalog.MODELS, at the size traffic is drawn), mirrors included.
--
--   lune run tools/emulate/clearance.luau build/place.rbxl [seconds] [spot 1-4]
--   (exits 1 if anything overlaps by more than SLACK studs)

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)
local Emu = require("./roblox")

local place = process.args[1] or "build/place.rbxl"
local SECONDS = tonumber(process.args[2] or "120")
local SPOT = tonumber(process.args[3] or "1")
local SLACK = 0.75 -- (mirrors brushing as two wide vans pass a parked car: not seen)

pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function()
	return {}
end)

pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, 0), rel.Z < 0
end)

local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
-- (client/WorldLife asks the player's settings, as whether lights may flash.)
local player = roblox.Instance.new("Player")
player.UserId = 1
game:GetService("Players").LocalPlayer = player
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Players = emu.game:GetService("Players")
local roblox = require("@lune/roblox")
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local at = cam.CFrame:PointToObjectSpace(p)
	return roblox.Vector3.new(0, 0, -at.Z), at.Z < 0
end)
if not Players.LocalPlayer then
	Players.LocalPlayer = roblox.Instance.new("Player")
	Players.LocalPlayer.UserId = 1
end
local CityStreets = emu.require(RS.Shared.CityStreets)
local Metro = emu.require(RS.Shared.Metro)
local Builder = emu.require(RS.Shared.Models.Builder)
local Catalog = emu.require(RS.Shared.Models.Catalog)
local Crash = emu.require(RS.Shared.Crash)
local data = emu.require(RS.Shared.Game.data)

local world = roblox.Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

local WorldLife = emu.require(Client.WorldLife)
local CityLife = emu.require(Client.CityLife)
local Crashes = emu.require(Client.Crashes)
local Emergency = emu.require(Client.Emergency)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local roads = WorldLife.attach(world)
local city = CityLife.attach()
Crashes._driver = function()
	return nil
end

local d = CityStreets.MERIDIAN
local SPOTS = { { 0.5, 0.5 }, { 0.3, 0.2 }, { 0.75, 0.7 }, { 0.2, 0.8 } }
local sp = SPOTS[SPOT] or SPOTS[1]
local i, j = math.max(2, math.floor(#d.xs * sp[1])), math.max(2, math.floor(#d.zs * sp[2]))
local X, Z = d.xs[i], d.zs[j]
local ex, ez = CityStreets.toWorld(d, X + 9, Z - 95)
local eye = Vector3.new(ex, d.y + 26, ez)
local tx, tz = CityStreets.toWorld(d, X - 4, Z + 10)
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, Vector3.new(tx, d.y + 2, tz))

-- Each model's half length and half width at the size traffic's drawn (0.8), from its parts.
local SCALE = 0.8
local sizes = {}
local function sizeOf(id)
	if sizes[id] then
		return sizes[id][1], sizes[id][2]
	end
	local parts = Catalog.MODELS[id]
	local mx, mz = 0, 0
	for _, p in parts or {} do
		if type(p[2]) == "number" and type(p[9]) == "number" then
			local cf = CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8])
			local s = Vector3.new(p[9], p[10], p[11]) / 2
			for _, a in { -1, 1 } do
				for _, b in { -1, 1 } do
					for _, c in { -1, 1 } do
						local q = cf * Vector3.new(a * s.X, b * s.Y, c * s.Z)
						mx = math.max(mx, math.abs(q.X))
						mz = math.max(mz, math.abs(q.Z))
					end
				end
			end
		end
	end
	sizes[id] = { mz * SCALE, mx * SCALE }
	return mz * SCALE, mx * SCALE
end

-- The parked cars (client/CityProps' pick for each).
local pool = {}
for _, c in data.CARS do
	if not c.bucks and (c.price or 0) > 0 and c.price <= 22000 and c.colors and #c.colors > 0 then
		table.insert(pool, c)
	end
end
table.sort(pool, function(a, b)
	return a.price < b.price
end)
local parked = {}
for _, p in Metro.props() do
	if p.name == "car" and math.abs(p.y - Metro.Y) < 2 then
		local def = pool[p.seed % #pool + 1]
		local hl, hw = sizeOf(def.id)
		local fx, fz = math.sin(p.yaw), math.cos(p.yaw)
		table.insert(parked, { box = Crash.box(p.x, p.z, fx, fz, hl, hw), id = def.id })
	end
end

local cars = WorldLife._cars
local dt = 1 / 20
local worst = { parked = { n = 0, depth = 0 }, moving = { n = 0, depth = 0 } }
local examples = { parked = {}, moving = {} }
local function note(kind, depth, msg)
	local w = worst[kind]
	w.n += 1
	if depth > w.depth then
		w.depth = depth
	end
	local list = examples[kind]
	if #list < 8 and math.random() < 0.03 then
		table.insert(list, msg)
	end
end
local kinds = {}
local frames, pulled, onCall, kerbed = 0, 0, 0, 0
for k = 1, math.floor(SECONDS / dt) do
	clock += dt
	Crashes._tick()
	roads(dt, eye, nil, false)
	city(dt, eye, clock)
	-- Emergency vehicles out often; now and then a wreck called in by a car near the camera.
	for _, c in cars do
		if c.flash and (c.nextCall or 0) > 8 then
			c.nextCall = 8
		end
	end
	if k % 600 == 300 then
		for _, c in cars do
			if c.shown and not c.service and c.net.district and not c.taken then
				local at = c.model:GetPivot().Position
				if (at - eye).Magnitude < 260 then
					Emergency.crash("emu:wreck", at, 60, clock)
					break
				end
			end
		end
	end
	if k < 40 then
		continue
	end
	frames += 1
	local boxes = {}
	for _, c in cars do
		if c.taken or c.idle > 0 or not c.shown or not c.net.district or Crashes.knocked(c.uid) then
			continue
		end
		-- (Where it is, not its model: out of view, the model waits where it was last drawn.)
		local cf = c.shown
		local id = c.model:GetAttribute("Build") or c.model:GetAttribute("Model")
		local hl, hw = sizeOf(id)
		local look = cf.ZVector
		local b = Crash.box(cf.Position.X, cf.Position.Z, look.X, look.Z, hl, hw)
		table.insert(boxes, { c = c, box = b, id = id })
		if (c.yield or 0) > 0.3 then
			pulled += 1
		end
		if (c.call or 0) > 0 then
			onCall += 1
		end
		if (c.kerb or 0) > 0.3 then
			kerbed += 1
		end
		for _, p in parked do
			local dx, dz = p.box.x - b.x, p.box.z - b.z
			if dx * dx + dz * dz < 400 then
				local hit = Crash.hit(b, p.box)
				if hit and hit.depth > SLACK then
					note("parked", hit.depth, `{id} into parked {p.id} by {math.floor(hit.depth * 10) / 10} (yield {math.floor((c.yield or 0) * 10) / 10}, kerb {math.floor((c.kerb or 0) * 10) / 10}, call {c.call and 1 or 0}, job {c.job and 1 or 0})`)
				end
			end
		end
	end
	for a = 1, #boxes do
		for b = a + 1, #boxes do
			local A, B = boxes[a], boxes[b]
			local dx, dz = A.box.x - B.box.x, A.box.z - B.box.z
			if dx * dx + dz * dz < 700 then
				local hit = Crash.hit(A.box, B.box)
				if hit and hit.depth > SLACK then
					local how = if A.c.along ~= B.c.along or A.c.bend or B.c.bend then "crossing" elseif A.c.dir == B.c.dir then "same lane" else "oncoming"
					kinds[how] = (kinds[how] or 0) + 1
					note("moving", hit.depth, `{A.id} (v{math.floor(A.c.v)} y{math.floor((A.c.yield or 0) * 10) / 10} k{math.floor((A.c.kerb or 0) * 10) / 10} c{A.c.call and 1 or 0} {A.c.along}{A.c.dir}) and {B.id} (v{math.floor(B.c.v)} y{math.floor((B.c.yield or 0) * 10) / 10} k{math.floor((B.c.kerb or 0) * 10) / 10} c{B.c.call and 1 or 0} {B.c.along}{B.c.dir}) by {math.floor(hit.depth * 10) / 10} [{A.c.bend and "bend" or "-"} {B.c.bend and "bend" or "-"} hold {tostring(A.c.hold)}/{tostring(B.c.hold)} at {math.floor(A.c.s)},{A.c.line} / {math.floor(B.c.s)},{B.c.line}]`)
				end
			end
		end
	end
end
print(`clearance: {SECONDS} s at spot {SPOT}, {#parked} parked cars, {frames} frames`)
print(`  car-frames pulled over {pulled}, on a call {onCall}, at the kerb {kerbed}`)
print(`  into a parked car: {worst.parked.n} car-frames, worst {math.floor(worst.parked.depth * 10) / 10} studs`)
print(`  into another moving car: {worst.moving.n} pair-frames, worst {math.floor(worst.moving.depth * 10) / 10} studs (same lane {kinds["same lane"] or 0}, oncoming {kinds.oncoming or 0}, at crossings {kinds.crossing or 0})`)
for _, kind in { "parked", "moving" } do
	for _, e in examples[kind] do
		print("  e.g. " .. e)
	end
end
if worst.parked.n + worst.moving.n > 0 then
	process.exit(1)
end
