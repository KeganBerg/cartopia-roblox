--!nocheck
-- Runs Velora City's and Highvale's life (client/WorldLife's traffic on the city streets, the
-- highway and Highvale; client/CityLife's people and traffic lights) for a while round a camera on
-- a city street, and checks it: cars in the city, never two in one lane on top of each other, none
-- running a red light, never into anyone crossing; people only on the road on a zebra while the
-- traffic going their way has the green, never inside a building (but through a shop's door). Then writes the
-- street round the camera for tools/emulate/render.mjs:
--
--   lune run tools/emulate/citylife.luau build/place.rbxl [meridian|highvale|highway|arena] [seconds] [out.json]
--   node tools/emulate/render.mjs <web repo> build/city.json build/city.png - '<camera json printed>'

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local rel = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, 0), rel.Z < 0
end)

local place = process.args[1] or "build/place.rbxl"
local where = process.args[2] or "meridian"
local SECONDS = tonumber(process.args[3] or "90")
local out = process.args[4] or "build/city.json"

local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)

pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	-- (Only whether it's in front is asked.)
	local at = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, -at.Z), at.Z < 0
end)
local emu = Emu.load(place)
require("./faces")(emu)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CityStreets = emu.require(RS.Shared.CityStreets)
local Metro = emu.require(RS.Shared.Metro)
local Builder = emu.require(RS.Shared.Models.Builder)
local Gui = require("./gui")

-- (client/WorldLife asks the player's settings, as whether lights may flash.)
local me = Instance.new("Player")
me.Name = "Player1"
me.UserId = 1
game:GetService("Players").LocalPlayer = me

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

local WorldLife = emu.require(Client.WorldLife)
local CityLife = emu.require(Client.CityLife)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local roads = WorldLife.attach(world)
local city = CityLife.attach()

-- The camera: above a street a little short of a crossing with lights, looking along it.
local d = if where == "highvale" then CityStreets.HIGHVALE else CityStreets.MERIDIAN
local Arena = emu.require(RS.Shared.Raceway)
local eye, look
if where == "highway" then
	local x, z = Metro.toWorld(-30, Metro.V0 - 300)
	local tx, tz = Metro.toWorld(0, Metro.V0 + 200)
	eye = Vector3.new(x, Metro.Y + 40, z)
	look = Vector3.new(tx, Metro.Y, tz)
else
	local i, j = math.floor(#d.xs / 2), math.floor(#d.zs / 2)
	if d == CityStreets.HIGHVALE then
		i, j = 3, 3
	elseif where == "arena" then
		-- The raceway's arena (shared/Raceway): a crossing on the main avenue along its wall.
		local Raceway = emu.require(RS.Shared.Raceway)
		i, j = Raceway.CITY.I0, Raceway.CITY.J0 + 1
		d = CityStreets.MERIDIAN
	end
	local X, Z = d.xs[i], d.zs[j]
	local ex, ez = CityStreets.toWorld(d, X + 9, Z - 95)
	local tx, tz = CityStreets.toWorld(d, X - 4, Z + 10)
	eye = Vector3.new(ex, d.y + 26, ez)
	look = Vector3.new(tx, d.y + 2, tz)
end
local cam = game.Workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(eye, look)

local cars = WorldLife._cars
local walkers = CityLife._walkers
local STOP = WorldLife._STOP
local problems = {}
local function problem(msg)
	if #problems < 25 then
		table.insert(problems, msg)
	end
end

-- Last step's distance from each car to the next crossing with lights ahead.
local lastAhead = {}
local lastLight = {}
local function nextLit(c)
	local n = c.net
	if not n.district then
		return nil
	end
	local list = if c.along == "x" then n.xs else n.zs
	local best, line = math.huge, nil
	for _, l in list do
		local a = (l - c.s) * c.dir
		if a > -1 and a < best then
			best, line = a, l
		end
	end
	if not line then
		return nil
	end
	local cx = if c.along == "x" then line else c.line
	local cz = if c.along == "x" then c.line else line
	if not CityStreets.litAt(n.district, cx, cz) then
		return nil
	end
	return best, cx, cz
end

local dt = 1 / 15
local steps = math.floor(SECONDS / dt)
local stats = { services = 0, onCall = 0, pulledOver = 0, cityCars = 0, samples = 0, stoppedAtRed = 0, crossed = 0, inside = 0, waiting = 0, peopleShown = 0, onHighway = 0, inHighvale = 0, handoffs = 0 }
local lastNet = {}
for k = 1, steps do
	clock += dt
	roads(dt, eye, nil, false)
	city(dt, eye, clock)
	if k < 30 then
		continue
	end
	-- Cars.
	local lanes = {}
	local nCity = 0
	for _, c in cars do
		if c.taken or c.idle > 0 or not c.shown then
			continue
		end
		if lastNet[c.uid] and lastNet[c.uid] ~= c.net.name then
			stats.handoffs += 1
		end
		lastNet[c.uid] = c.net.name
		if c.net.district then
			nCity += 1
		end
		if c.service then
			stats.services += 1
			if (c.call or 0) > 0 then
				stats.onCall += 1
			end
		end
		if (c.yield or 0) > 0.5 then
			stats.pulledOver += 1
		end
		if c.net.name == "meridian" and c.along == "z" and c.line == 0 and c.s < Metro.V0 then
			stats.onHighway += 1
		end
		if c.net.name == "highvale" then
			stats.inHighvale += 1
		end
		-- Never on the streets inside the raceway's arena.
		if c.net.name == "meridian" and Metro.closed(c.along, c.line, c.s) then
			problem(`{c.uid} is in the raceway's arena ({c.along} {c.line} at {math.floor(c.s)})`)
		end
		local key = `{c.net.name}:{c.along}:{c.line}:{c.dir}`
		lanes[key] = lanes[key] or {}
		table.insert(lanes[key], c)
		local ahead, cx, cz = nextLit(c)
		local prev = lastAhead[c.uid]
		if ahead then
			local t = CityStreets.phase(cx, cz, clock)
			local light = CityStreets.light(c.along, t)
			if prev and prev > STOP - 0.5 and ahead <= STOP - 0.5 and prev - ahead < 20 and light == "red" then
				problem(`{c.uid} ran a red at {cx},{cz} ({c.net.name}, {c.along}, v {math.floor(c.v)}, t {math.floor(t * 10) / 10}, prev {math.floor(prev * 10) / 10} now {math.floor(ahead * 10) / 10}, last light {lastLight[c.uid]}, hold {tostring(c.hold)})`)
			end
			if light == "red" and math.abs(ahead - STOP) < 3 and c.v < 1 then
				stats.stoppedAtRed += 1
			end
			lastAhead[c.uid] = ahead
			lastLight[c.uid] = light
		else
			lastAhead[c.uid] = nil
		end
		-- Never into anyone out on the road.
		local at = c.model:GetPivot().Position
		for _, p in WorldLife.walkers do
			local dd = Vector3.new(p.X - at.X, 0, p.Z - at.Z).Magnitude
			if dd < 3.5 then
				problem(`{c.uid} is {math.floor(dd * 10) / 10} studs from someone crossing`)
			end
		end
	end
	stats.cityCars += nCity
	stats.samples += 1
	for key, list in lanes do
		table.sort(list, function(a, b)
			return a.s < b.s
		end)
		for q = 2, #list do
			-- (An emergency vehicle out on a call goes by the cars pulled over for it.)
			local a, b = list[q - 1], list[q]
			local passing = ((a.call or 0) > 0 and (b.yield or 0) > 0.5) or ((b.call or 0) > 0 and (a.yield or 0) > 0.5)
			if list[q].s - list[q - 1].s < 9 and not passing then
				problem(`two cars on top of each other in {key}: {math.floor(list[q - 1].s)} / {math.floor(list[q].s)} ({a.uid} v{math.floor(a.v)} y{a.yield or 0} c{a.call or 0} k{a.kerb or 0} / {b.uid} v{math.floor(b.v)} y{b.yield or 0} c{b.call or 0} k{b.kerb or 0}) t{k}`)
			end
		end
	end
	-- People.
	for _, w in walkers do
		if w.state == "gone" or not w.d then
			continue
		end
		if w.state == "inside" then
			stats.inside += 1
			continue
		end
		if w.state == "wait" then
			stats.waiting += 1
		end
		stats.peopleShown += 1
		if Arena.inArenaWorld(w.x, w.z) then
			problem(`someone walking in the raceway's arena at {math.floor(w.x)},{math.floor(w.z)}`)
		end
		local dd = w.d
		if CityLife._onRoad(dd, w.x, w.z) then
			local cross = w.cross
			if not cross then
				problem(`someone on the road away from a crossing at {math.floor(w.x)},{math.floor(w.z)}`)
			else
				local t = CityStreets.phase(cross[1], cross[2], clock)
				-- With the traffic going its way: its green or amber, or the all-red second after.
				local light = CityStreets.light(w.axis, t)
				local ok = light ~= "red" or CityStreets.light(w.axis, (t - 1) % CityStreets.CYCLE) ~= "red"
				if not ok then
					problem(`someone still on the road at {cross[1]},{cross[2]} {math.floor(t * 10) / 10}s into the cycle`)
				end
				local offX, offZ = math.abs(w.x - cross[1]), math.abs(w.z - cross[2])
				-- (Its stripes reach 3 studs either side of its middle.)
				local onZebra = (math.abs(offZ - CityLife.ZEBRA) < 2.6 and offX <= CityLife.WAIT + 0.1) or (math.abs(offX - CityLife.ZEBRA) < 2.6 and offZ <= CityLife.WAIT + 0.1)
				if not onZebra then
					problem(`someone on the road off the zebra at {math.floor(w.x)},{math.floor(w.z)}`)
				end
				stats.crossed += 1
			end
		elseif not w.door then
			-- Not inside a lot: its fronts stand at least 27 studs in from the crossings' lines.
			local i, j = CityStreets.blockAt(dd, w.x, w.z)
			local cx, cz, hx, hz = CityStreets.block(dd, i, j)
			if math.abs(w.x - cx) < hx - 27.5 and math.abs(w.z - cz) < hz - 27.5 and not dd.parks[`{i},{j}`] then
				problem(`someone inside block {i},{j} at {math.floor(w.x - cx)},{math.floor(w.z - cz)}`)
			end
		end
	end
end
print(`{where}: {SECONDS} s, {#cars} cars, {#walkers} people`)
print(`  cars in the city on average: {math.floor(stats.cityCars / math.max(1, stats.samples) * 10) / 10}`)
print(`  car-frames waiting at a red light: {stats.stoppedAtRed}; on the highway: {stats.onHighway}; in Highvale: {stats.inHighvale}; hand-overs between nets: {stats.handoffs}`)
print(`  service-vehicle-frames: {stats.services}, out on a call: {stats.onCall}; car-frames pulled over: {stats.pulledOver}`)
print(`  people-frames shown: {stats.peopleShown}, waiting at a zebra: {stats.waiting}, crossing: {stats.crossed}, inside a shop: {stats.inside}`)
for _, p in problems do
	print("  PROBLEM " .. p)
end

-- The scene round the camera, for render.mjs: the city's streets, kerbs and shops nearby (as
-- client/Metro and client/Farmland build them), towers as boxes, and the cars, people and lights.
local parts = {}
local R = 420
local function hexOf(c)
	return c
end
local function add(shape, cf, size, color, material, transparency)
	if not color then
		return
	end
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	table.insert(parts, { shape = shape, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z }, color = (string.gsub(hexOf(color) or "#9a9a9a", "#", "")), material = material or "SmoothPlastic", transparency = transparency or 0 })
end
local function near(x, z, r)
	return Vector3.new(x - eye.X, 0, z - eye.Z).Magnitude < (r or R)
end
local SINK = 0.6
local function piece(p, frame)
	local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	if p.rx then
		cf = cf * CFrame.Angles(p.rx, 0, 0)
	end
	local shape = if p.s == "Cylinder" then "Cylinder" elseif p.s == "Ball" then "Ball" elseif p.s == "Wedge" then "Wedge" else "Block"
	add(shape, cf, Vector3.new(p.w, p.h, p.d), p.c, p.m, p.t)
end
if d == CityStreets.MERIDIAN or where == "highway" then
	for _, p in Metro.fixed("winter") do
		if near(p.x, p.z, 2600) then
			local cf = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0)
			if not p.hidden then
				add("Block", cf, Vector3.new(p.w, p.h, p.d), p.c, p.m)
			end
		end
	end
	for _, s in Metro.spots("winter") do
		if near(s.x, s.z, R + 200) then
			local frame = CFrame.new(s.x, s.y - SINK, s.z) * CFrame.Angles(0, s.yaw, 0)
			for _, p in s.pieces do
				if p.lod ~= "mid" then
					piece(p, frame)
				end
			end
		end
	end
	for _, t in Metro.towers(true) do
		if near(t[1], t[3], 1600) then
			add("Block", CFrame.new(t[1], t[2], t[3]) * CFrame.Angles(0, t[7], 0), Vector3.new(t[4], t[5], t[6]), t[8], "Concrete")
		end
	end
else
	local Landscape = emu.require(RS.Shared.Landscape)
	local Downtown = emu.require(RS.Shared.Downtown)
	-- Highvale's streets and ground (server/Landscape draws them): flat slabs here.
	local lo, hi = d.xs[1] - 60, d.xs[#d.xs] + 60
	add("Block", CFrame.new((lo + hi) / 2, d.y - 1, (lo + hi) / 2), Vector3.new(hi - lo, 2, hi - lo), "#7f9a6a", "Grass")
	for _, l in d.xs do
		add("Block", CFrame.new(l, d.y - 0.45, (lo + hi) / 2), Vector3.new(28, 1, hi - lo), "#3d4247", "Asphalt")
		add("Block", CFrame.new((lo + hi) / 2, d.y - 0.45, l), Vector3.new(hi - lo, 1, 28), "#3d4247", "Asphalt")
	end
	for _, s in Downtown.spots(Landscape, "winter") do
		if near(s.x, s.z, R + 200) then
			local frame = CFrame.new(s.x, s.y - SINK, s.z)
			for _, p in s.pieces do
				piece(p, frame)
			end
		end
	end
end
local counts = { cars = 0, people = 0, lights = 0 }
for _, folder in { "RoadTraffic", "CityPeople", "CityLights", "Riders" } do
	local f = game.Workspace:FindFirstChild(folder)
	for _, x in (if f then f:GetDescendants() else {}) do
		if x:IsA("BasePart") and x.Transparency < 1 and x.CFrame.Position.Y > -100 and near(x.CFrame.Position.X, x.CFrame.Position.Z, R + 300) then
			table.insert(parts, Gui.partOf(x))
			counts[if folder == "RoadTraffic" or folder == "Riders" then "cars" elseif folder == "CityPeople" then "people" else "lights"] += 1
		end
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  wrote {#parts} parts ({counts.cars} car, {counts.people} people, {counts.lights} lamp parts) to {out}`)
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 60, far = 6000 })}`)
-- (A close look at the nearest motorcyclist.)
local bestBike, bestD = nil, math.huge
for _, c in cars do
	if c.rider and c.shown and (c.shown.Position - eye).Magnitude < bestD and (not process.env.RIDER_BODY or math.abs(c.seat.y - ({ scooter = 3.76, chopper = 3.28, sportbike = 4.08 })[process.env.RIDER_BODY]) < 0.01) then
		bestBike, bestD = c, (c.shown.Position - eye).Magnitude
	end
end
if bestBike then
	local p = bestBike.shown
	local from = (p * CFrame.new(13, 6, 9)).Position
	local at = (p * CFrame.new(0, 3, 0)).Position
	print(`  rider camera: {serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = 40, far = 6000 })}`)
end
if #problems > 0 then
	process.exit(1)
end
