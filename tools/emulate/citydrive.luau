--!nocheck
-- How easy Velora City is to drive (Kegan, 2026-12-28: "city feels too dense, too many obstacles to
-- drive around including traffic"): a stand-in driver, with a person's reactions, races a route of
-- straights and corners through the city's real traffic (client/WorldLife) and street furniture
-- (shared/Metro), and the run reports how long it took, how much of it was spent held up, and what
-- it hit.
--
--   lune run tools/emulate/citydrive.luau build/place.rbxl [runs] [PI]
--   (PHONE=1: with a phone's traffic; SEED=n: other routes; EMPTY=1: no traffic, for comparison)

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local clock = 1000
_G.serverTimeNow = (function()
	return clock
end)
local Emu = require("./roblox")

local place = process.args[1] or "build/place.rbxl"
local RUNS = tonumber(process.args[2] or "6")
local PI = tonumber(process.args[3] or "75")
local EMPTY = process.env.EMPTY == "1"
local seed = tonumber(process.env.SEED or "1") * 7919
local function rand(a, b)
	seed = (seed * 1103515245 + 12345) % 2147483648
	return a + (b - a) * (seed / 2147483648)
end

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
if process.env.PHONE == "1" then
	emu.require(Client.Detail).low = function()
		return true
	end
end
local CityStreets = emu.require(RS.Shared.CityStreets)
local Metro = emu.require(RS.Shared.Metro)
local PropHits = emu.require(RS.Shared.PropHits)
local CarFeel = emu.require(RS.Shared.CarFeel)
local Builder = emu.require(RS.Shared.Models.Builder)
local Catalog = emu.require(RS.Shared.Models.Catalog)
local Crash = emu.require(RS.Shared.Crash)

local world = roblox.Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

local WorldLife = emu.require(Client.WorldLife)
local CityLife = emu.require(Client.CityLife)
local Crashes = emu.require(Client.Crashes)
local CarDrive = emu.require(Client.CarDrive)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local roads = WorldLife.attach(world)
local city = CityLife.attach()

-- What stands still along the streets, in the city's frame: { u, v, half across u, half across v,
-- kind, gives (a car knocks it over) }, by 100-stud cell. (A parked car gives: it's shoved.)
local cells = {}
local function put(u, v, hu, hv, kind, gives)
	for i = math.floor((u - hu) / 100), math.floor((u + hu) / 100) do
		for j = math.floor((v - hv) / 100), math.floor((v + hv) / 100) do
			local k = `{i},{j}`
			cells[k] = cells[k] or {}
			table.insert(cells[k], { u, v, hu, hv, kind, gives, false })
		end
	end
end
for _, p in Metro.props() do
	local u, v = Metro.toCity(p.x, p.z)
	if p.name == "car" then
		local turned = math.abs(math.sin(p.yaw - Metro.YAW)) > 0.7
		put(u, v, if turned then 11 else 3.5, if turned then 3.5 else 11, "parked car", true)
	else
		for _, h in PropHits.shapes(p.name, p.scale) or {} do
			if h.at[2] + h.size[2] / 2 > 1.6 then
				put(u, v, math.min(h.size[1], 3.6) / 2, math.min(h.size[3], 3.6) / 2, p.name, PropHits.knocks ~= nil and p.knock ~= "" and PropHits.knocks(p.name, p.scale) ~= nil)
			end
		end
	end
end
for _, s in Metro.spots("winter") do
	local su, sv = Metro.toCity(s.x, s.z)
	for _, p in s.pieces or {} do
		local tall = if p.s == "Cylinder" and p.rz then p.w else p.h
		if p.solid and p.y + tall / 2 > 1.8 and p.y - tall / 2 < 3.8 then
			local w, d = p.w, p.d
			if p.s == "Cylinder" and p.rz then
				w, d = p.h, p.h
			end
			if math.abs(math.sin(p.ry or 0)) > 0.7 then
				w, d = d, w
			end
			put(su + p.u, sv + p.v, w / 2, d / 2, p.n, p.knock ~= nil)
		end
	end
end

local d = CityStreets.MERIDIAN
local tune = CarFeel.tune(PI)
local HL, HW = 8, 3.3 -- the player's car
local car = { x = 0, z = 0, a = 0, state = CarFeel.new(), vx = 0, vz = 0 }
local mass = Crash.mass(HL, HW)
Crashes._driver = function()
	local fx, fz = math.sin(car.a), math.cos(car.a)
	local wx, wz = CityStreets.toWorld(d, car.x, car.z)
	local ox, oz = CityStreets.toWorld(d, car.x + fx, car.z + fz)
	local ux, uz = ox - wx, oz - wz
	local v = car.state.speed
	return {
		box = Crash.box(wx, wz, ux, uz, HL, HW),
		body = { vx = ux * v, vz = uz * v, w = 0, m = mass, i = math.huge },
		at = Vector3.new(wx, d.y, wz),
		floor = d.y,
	}
end
-- What a crash does to the player's car: the change of speed along its nose.
local bumps = 0
local lastBump = -10
CarDrive.knock = function(dvx, dvz)
	local b = Crashes._driver().box
	car.state.speed = math.max(-10, car.state.speed + dvx * b.fx + dvz * b.fz)
	if clock - lastBump > 1 then
		bumps += 1
	end
	lastBump = clock
end
CarDrive.nudge = function() end
CarDrive.shake = function() end

local dt = 1 / 30
local total = { time = 0, slow = 0, dist = 0, bumps = 0, cars = 0, frames = 0, stopped = 0 }
local struck = {}
local function key(x, z)
	return `{math.floor(x / 100)},{math.floor(z / 100)}`
end

for run = 1, RUNS do
	-- A route: from one crossing on, straight for 2-3 blocks, a corner, and so on for eight legs.
	local i, j = math.floor(rand(4, 9)), math.floor(rand(3, 5))
	local di, dj = 1, 0
	local pts = { { i, j } }
	for leg = 1, 8 do
		local n = math.floor(rand(2, 4))
		for _ = 1, n do
			local ni, nj = i + di, j + dj
			if ni < 3 or ni > #d.xs - 2 or nj < 2 or nj > #d.zs - 1 then
				break
			end
			local along = if di ~= 0 then "x" else "z"
			local line = if di ~= 0 then d.zs[j] else d.xs[i]
			local mid = if di ~= 0 then (d.xs[i] + d.xs[ni]) / 2 else (d.zs[j] + d.zs[nj]) / 2
			if d.closed and d.closed(along, line, mid) then
				break
			end
			i, j = ni, nj
			table.insert(pts, { i, j })
		end
		if di ~= 0 then
			di, dj = 0, if j <= 3 then 1 elseif j >= #d.zs - 2 then -1 else (if rand(0, 1) < 0.5 then 1 else -1)
		else
			di, dj = if i <= 5 then 1 elseif i >= #d.xs - 4 then -1 else (if rand(0, 1) < 0.5 then 1 else -1), 0
		end
	end
	local at = 1
	car.x, car.z = d.xs[pts[1][1]], d.zs[pts[1][2]]
	local function way(k)
		local a, b = pts[k], pts[k + 1]
		return math.sign(b[1] - a[1]), math.sign(b[2] - a[2])
	end
	local hx, hz = way(1)
	car.x += hx * 40 - hz * 6
	car.z += hz * 40 + hx * 6
	car.a = math.atan2(hx, hz)
	car.state = CarFeel.new()
	-- Traffic settles round the start first.
	local function eyeNow()
		local ex, ez = CityStreets.toWorld(d, car.x - math.sin(car.a) * 40, car.z - math.cos(car.a) * 40)
		local tx, tz = CityStreets.toWorld(d, car.x, car.z)
		local eye = Vector3.new(ex, d.y + 16, ez)
		game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, Vector3.new(tx, d.y + 4, tz))
		return eye, Vector3.new(tx, d.y + 3, tz)
	end
	local function traffic()
		clock += dt
		Crashes._tick()
		local eye, me = eyeNow()
		roads(dt, eye, me, false)
		-- (Someone run over: there are no ragdolls here.)
		pcall(city, dt, eye, clock)
	end
	if not EMPTY then
		for _ = 1, 600 do
			car.state.speed = 0
			traffic()
		end
	end
	bumps = 0
	local want, think = 6, 0
	local slip = 0 -- how late (studs) this corner's taken
	local limit = tonumber(process.env.LIMIT or "150")
	local t0 = clock
	local stuck, shove = 0, 0
	while at < #pts and clock - t0 < limit do
		if EMPTY then
			clock += dt
		else
			traffic()
		end
		hx, hz = way(at)
		local nx, nz = d.xs[pts[at + 1][1]], d.zs[pts[at + 1][2]]
		local lx, lz = -hz, hx -- right of the way it goes
		local lateral = (car.x - nx) * lx + (car.z - nz) * lz
		local togo = (nx - car.x) * hx + (nz - car.z) * hz
		local turns, tx2, tz2 = false, 0, 0
		if at + 1 < #pts then
			tx2, tz2 = way(at + 1)
			turns = tx2 ~= hx or tz2 ~= hz
		end
		-- A few times a second it looks ahead and picks the clearest line across the street.
		think -= dt
		local block = math.huge
		local boxes = {}
		for _, c in WorldLife._cars do
			if c.shown and not c.taken and c.net.district and not EMPTY then
				local p = Crashes.knocked(c.uid) and c.model:GetPivot() or c.shown
				local qx, qz = CityStreets.toLocal(d, p.Position.X, p.Position.Z)
				local ahead = (qx - car.x) * hx + (qz - car.z) * hz
				if ahead > -14 and ahead < 170 then
					local side = (qx - nx) * lx + (qz - nz) * lz
					if math.abs(side) < 22 then
						-- (Its own speed along the driver's way, and across it.)
						local cross = c.net.name == d.name and (if hx ~= 0 then c.along ~= "x" else c.along ~= "z")
						local along = if cross then 0 else c.v * c.dir * (hx + hz)
						table.insert(boxes, { ahead, side, if cross then 12 else 4.2, along, c })
					end
				end
			end
		end
		local function clearTo(lat)
			local best = 170
			for _, b in boxes do
				if math.abs(b[2] - lat) < b[3] + HW and b[1] > -6 then
					-- (Something driving away the same way is less in the way than one coming.)
					local gap = b[1] - 17
					if b[4] > 0 then
						gap += b[4] * 1.1
					elseif b[4] < 0 then
						gap *= 0.75
					end
					best = math.min(best, gap)
				end
			end
			return best
		end
		if think <= 0 then
			think = rand(0.22, 0.4)
			local score = -math.huge
			for lat = -10, 10, 2 do
				local s = clearTo(lat) - math.abs(lat - lateral) * 1.5 - math.abs(lat - 5) * 0.8
				if s > score then
					score, want = s, lat
				end
			end
		end
		block = clearTo(lateral)
		local v = car.state.speed
		-- The corner: slowed for, and turned into about where a person would.
		local aimx, aimz
		local cornering = turns and togo < 26 + slip
		if cornering then
			aimx, aimz = nx + tx2 * 60 - tz2 * 5, nz + tz2 * 60 + tx2 * 5
		else
			local look = math.max(24, v * 0.55)
			aimx = car.x + hx * look + lx * (want - lateral)
			aimz = car.z + hz * look + lz * (want - lateral)
		end
		local heading = math.atan2(aimx - car.x, aimz - car.z)
		local off = (heading - car.a + math.pi) % (2 * math.pi) - math.pi
		local top = tune.top
		if turns then
			top = math.min(top, math.sqrt(46 ^ 2 + 2 * 45 * math.max(0, togo - 30)))
		end
		shove = math.max(0, shove - dt)
		if shove > 0 then
			top = 30
		elseif block < 120 then
			top = math.min(top, math.sqrt(2 * 55 * math.max(0, block - 4)))
		end
		local throttle = if v > top + 3 then -1 elseif v > top then 0 else 1
		-- (Right is a positive steer, and turning right lowers the angle a, x across and z along.)
		car.state = CarFeel.step(car.state, dt, throttle, math.clamp(-off * 2.4, -1, 1), false, tune)
		car.a -= car.state.turn * dt
		v = car.state.speed
		local ox, oz = car.x, car.z
		car.x += math.sin(car.a) * v * dt
		car.z += math.cos(car.a) * v * dt
		-- What stands along the street.
		local me = Crash.box(car.x, car.z, math.sin(car.a), math.cos(car.a), HL, HW)
		for _, o in cells[key(car.x, car.z)] or {} do
			if o[7] ~= run and math.abs(o[1] - car.x) < 24 and math.abs(o[2] - car.z) < 24 then
				if Crash.hit(me, Crash.box(o[1], o[2], 0, 1, o[4], o[3])) then
					o[7] = run
					struck[o[5]] = (struck[o[5]] or 0) + 1
					if o[6] then
						car.state.speed *= if o[5] == "parked car" then 0.7 else 0.94
						total.soft = (total.soft or 0) + 1
					else
						car.state.speed *= 0.1
						total.hard = (total.hard or 0) + 1
					end
				end
			end
		end
		total.dist += math.sqrt((car.x - ox) ^ 2 + (car.z - oz) ^ 2)
		total.frames += 1
		if v < 30 then
			total.slow += dt
		end
		if v < 6 then
			total.stopped += dt
			stuck += dt
		else
			stuck = 0
		end
		if stuck > 2.5 then
			-- Boxed in: it runs out of patience and shoves its way through.
			shove = 2.5
			stuck = 0
			total.boxed = (total.boxed or 0) + 1
			if process.env.TRACE then
				print(string.format("boxed in: %.0f to the crossing, %.1f right of the middle", togo, lateral))
				for _, b in boxes do
					if b[1] < 60 then
						local c = b[5]
						print(string.format("   %s %.0f ahead, %.1f across, v %.0f, %s%d turn %d plan %s hold %s inBox %s lat %.1f yield %.1f call %s wreck %s", c.uid, b[1], b[2], c.v, c.along, c.dir, c.turn, tostring(c.plan and math.floor((c.plan - c.s) * c.dir)), tostring(c.hold), tostring(c.inBox), c.lat or 0, c.yield or 0, tostring(c.call), tostring(Crashes.knocked(c.uid))))
					end
				end
			end
		end
		local near = 0
		for _, b in boxes do
			if b[1] > 0 then
				near += 1
			end
		end
		total.cars += near
		if process.env.TRACE == "2" and total.frames % 30 == 0 then
			print(string.format("%5.1f leg %d/%d togo %.0f lat %.1f want %.0f v %.0f block %.0f off %.2f turns %s", clock - t0, at, #pts, togo, lateral, want, v, block, off, tostring(turns)))
		end
		if togo < 14 or (cornering and ((car.x - nx) * tx2 + (car.z - nz) * tz2) > 16) then
			at += 1
			slip = rand(-6, 6)
		end
	end
	total.time += clock - t0
	total.bumps += bumps
	if at < #pts then
		print(`  run {run}: gave up at {at} of {#pts}`)
	end
end
local m = total.time / 60
print(`citydrive: {RUNS} routes, PI {PI}{if EMPTY then ", no traffic" else ""}`)
print(string.format("  %.0f studs in %.0f s: %.1f studs/s (the car's top %.0f); a 2,000-stud crossing takes %.0f s", total.dist, total.time, total.dist / total.time, tune.top, 2000 / (total.dist / total.time)))
print(string.format("  below 30 studs/s %.0f%% of the time, nearly stopped %.0f%%, boxed in %d times", total.slow / total.time * 100, total.stopped / total.time * 100, total.boxed or 0))
print(string.format("  car crashes a minute %.1f; stopped dead by something on the pavement %d times, knocked things over %d times", total.bumps / m, total.hard or 0, total.soft or 0))
print(string.format("  cars in the next 170 studs of street: %.1f on average", total.cars / total.frames))
local list = {}
for k, n in struck do
	table.insert(list, `{k} {n}`)
end
table.sort(list)
print("  struck: " .. table.concat(list, ", "))
