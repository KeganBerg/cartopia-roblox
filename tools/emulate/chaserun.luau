--!nocheck
-- Runs police chases (client/Police, client/PoliceOfficers) on Velora's streets with a pretend
-- player, and checks how they play out: how long before someone who sits still, walks or sprints is
-- busted, that driving off or sprinting empties the bar, and how long a drive round the blocks
-- takes to lose them. Buildings (every block) stop the police seeing and running through them.
--   lune run tools/emulate/chaserun.luau build/place.rbxl [seeds]
-- Then a sightseer drives the city for minutes, fast, through red lights, with a knock every few
-- seconds, and must never be wanted; and a real crime must bring a police car within seconds.
--   ONLY=blocks runs just the chases with that in their name; TRACE=1 prints each police car's second
--   SHOT=car|foot also writes build/chaserun.json (an officer who's got to the player) and prints
--   its camera, for tools/emulate/render.mjs
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local at = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, -at.Z), at.Z < 0
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
require("./faces")(emu)
local SEEDS = tonumber(process.args[2] or "4")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Builder = emu.require(RS.Shared.Models.Builder)
local Chase = emu.require(RS.Shared.Chase)
local CityStreets = emu.require(RS.Shared.CityStreets)
local d = CityStreets.MERIDIAN

-- Whether world (x, z) is in a block's building: well off every street.
local WALK = 16 -- sidewalk
local function solid(x, z)
	local lx, lz = CityStreets.toLocal(d, x, z)
	local sx, sz = Chase.toStreet(d, lx, lz)
	return math.abs(sx - lx) + math.abs(sz - lz) > WALK
end
roblox.implementMethod("Workspace", "Raycast", function(_, from, dir)
	if dir.Y < -5 then
		return { Position = Vector3.new(from.X, d.y, from.Z), Instance = game.Workspace }
	end
	local n = math.max(1, math.ceil(Vector3.new(dir.X, 0, dir.Z).Magnitude / 6))
	for i = 1, n do
		local q = from + dir * (i / n)
		if solid(q.X, q.Z) then
			return { Position = q, Instance = game.Workspace }
		end
	end
	return nil
end)
local player = game:GetService("Players").LocalPlayer
if not player then
	player = Instance.new("Player")
	game:GetService("Players").LocalPlayer = player
end
Emu.fakeMeshPacks(emu)
for _, m in emu.require(RS.Shared.Models.Meshes).MESHES do
	m.asset = if m.asset == 0 then 1 else m.asset
end
Builder.loadMeshes(1)
local Police = emu.require(Client.Police)
-- (Its officers' doors, client/CarDoor: NODOOR=1 without.)
local CarDoor = emu.require(Client.CarDoor)
CarDoor.ON = not process.env.NODOOR
for _, id in { "svc:police", "svc:police-r" } do
	Builder.loadDoor(id)
	for _ = 1, 4 do
		CarDoor.ready(id)
	end
	assert(not CarDoor.ON or CarDoor.ready(id), "the officers' doors aren't in")
end
local Officers = emu.require(Client.PoliceOfficers)
do
	local step, draw = Police._step, Officers.draw
	local last = setmetatable({}, { __mode = "k" })
	Police._step = function(dt)
		step(dt)
		CarDoor._step(dt)
	end
	-- (None jumps from one frame to the next as they get out or in.)
	local out = Officers.out
	Officers.out = function(...)
		local o = out(...)
		last[o] = nil
		_G.outs = (_G.outs or 0) + 1
		_G.byDoor = (_G.byDoor or 0) + (if o.door then 1 else 0)
		return o
	end
	Officers.draw = function(list, eye)
		for _, o in list do
			local at = Vector3.new(o.x, 0, o.z)
			if last[o] and o.age > 0 then
				_G.leap = math.max(_G.leap or 0, (at - last[o]).Magnitude / (if process.env.FILM then 1 / 30 else 1 / 20))
			end
			last[o] = at
		end
		return draw(list, eye)
	end
end
local now = 1000
Police._clock = function()
	return now
end
-- (Just what Police reads of the player's root.)
-- (People ease from pose to pose by this run's clock, not by how long the run takes.)
do
	local Motion = emu.require(Client.PeopleMotion)
	local pose = Motion.pose
	Motion.pose = function(fig, what, _, ...)
		return pose(fig, what, now, ...)
	end
end
local root = { Position = Vector3.zero, CFrame = CFrame.new(), AssemblyLinearVelocity = Vector3.zero }
local function put(cf)
	root.CFrame, root.Position = cf, cf.Position
end
local driving = true
Police._where = function()
	return root, driving
end
local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
game.Workspace.CurrentCamera = cam
-- FILM=<scene.json> films the first officer's car from when they get out (filmer.luau; with ONLY one case, 1 seed);
-- BACK=1 from when they come back to it instead.
local FILM = process.env.FILM
local film, spot, filmed = FILM and require("./filmer").new(game), nil, 0
local DT = if FILM then 1 / 30 else 1 / 20
local TOP = 80 -- (Police's own guess when there's no engine to ask)

-- A block's four corners, driven round (or run round) from its first.
local function go(pos, to, speed)
	local v = Vector3.new(to.X - pos.X, 0, to.Z - pos.Z)
	if v.Magnitude < 1 then
		return pos, Vector3.zero, true
	end
	local dir = v.Unit
	local step = math.min(speed * DT, v.Magnitude)
	return pos + dir * step, dir * speed, v.Magnitude <= speed * DT
end

local function corner(i, j)
	local x, z = CityStreets.toWorld(d, d.xs[i], d.zs[j])
	return Vector3.new(x, d.y + 3, z)
end

-- One chase: `act(t, pos, held)` returns the next position and velocity.
local function chase(stars, secs, begin, onFoot, act)
	Police._setStars(0, true)
	for _ = 1, 3 do -- (last one's cars put away: off the city)
		driving = true
		put(CFrame.new(0, -500, 0))
		now += 400
		Police._step(DT)
	end
	Police.state().result = nil
	table.clear(Police._cops)
	driving = not onFoot
	local pos = begin
	put(CFrame.new(pos))
	root.AssemblyLinearVelocity = Vector3.zero
	local vel = Vector3.zero
	-- A patrol car 60 studs up the street sees it.
	for _ = 1, 2 do
		cam.CFrame = CFrame.lookAt(pos + Vector3.new(0, 15, 30), pos)
		Police._step(DT)
	end
	local c = Police._cops[1]
	assert(c, "no patrol car")
	c.x, c.z = pos.X, pos.Z
	local lx, lz = CityStreets.toLocal(d, pos.X, pos.Z)
	c.x, c.z = CityStreets.toWorld(d, lx, lz - 60)
	Police._setStars(stars, true)
	local t0, t, peak, firstHeld = now, 0, 0, nil
	while t < secs do
		now += DT
		t = now - t0
		pos, vel = act(t, pos)
		root.AssemblyLinearVelocity = vel
		put(if vel.Magnitude > 0.1 then CFrame.lookAt(pos, pos + vel) else CFrame.new(pos))
		cam.CFrame = CFrame.lookAt(pos - (if vel.Magnitude > 1 then vel.Unit else Vector3.zAxis) * 28 + Vector3.new(0, 12, 0), pos)
		Police._step(DT)
		if film and filmed < 15 * 30 then
			for _, o in Police._cops do
				spot = spot or (o.officer and (not process.env.BACK or (o.officer.back and o.officer.door)) and o.model and o.model:GetPivot())
			end
			if spot then
				filmed += 1
				film.take(spot, 24)
			end
		end
		local s = Police.state()
		if process.env.TRACE and math.floor(t * 20 + 0.5) % 20 == 0 then for _, c in Police._cops do print(string.format("t%.1f dist %.0f speed %.0f seen %s officer %s bust %.2f losing %.2f", t, math.sqrt((c.x - pos.X) ^ 2 + (c.z - pos.Z) ^ 2), c.speed, tostring(c.seen), if c.officer then string.format("%.1f stuck %.1f y %.1f back %s", math.sqrt((c.officer.x - pos.X) ^ 2 + (c.officer.z - pos.Z) ^ 2), c.officer.stuck, c.officer.y - pos.Y, tostring(c.officer.back)) else "-", s.bust, s.losing)) end end
		peak = math.max(peak, s.bust)
		if s.bust > 0 and not firstHeld then
			firstHeld = t
		end
		if s.stars == 0 then
			return if s.result then "busted" else "escaped", t, peak, firstHeld
		end
	end
	return "still chased", t, peak, firstHeld
end

local bad = 0
local ONLY = process.env.ONLY
local function report(name, stars, secs, begin, onFoot, make, ok)
	if ONLY and not string.find(name, ONLY, 1, true) then
		return
	end
	local line = {}
	for seed = 1, SEEDS do
		math.randomseed(seed * 77)
		local how, t, peak, first = chase(stars, secs, begin, onFoot, make())
		table.insert(line, string.format("%s %.1fs (bar %.0f%%%s)", how, t, peak * 100, if first then string.format(" from %.1fs", first) else ""))
		if not ok(how, t, peak) then
			bad += 1
			line[#line] ..= " BAD"
		end
	end
	print(`{name}, {stars} star{if stars > 1 then "s" else ""}: {table.concat(line, " | ")}`)
end

local mid = corner(9, 4):Lerp(corner(9, 5), 0.5)
local function still()
	return function(_, pos)
		return pos, Vector3.zero
	end
end
local function round(speed, wait)
	return function()
		local way = { { 9, 5 }, { 10, 5 }, { 10, 6 }, { 11, 6 }, { 11, 7 }, { 12, 7 }, { 12, 8 }, { 13, 8 }, { 13, 9 }, { 12, 9 }, { 12, 8 }, { 11, 8 }, { 11, 7 }, { 10, 7 }, { 10, 8 }, { 9, 8 }, { 9, 9 }, { 8, 9 }, { 8, 8 }, { 7, 8 }, { 7, 9 }, { 6, 9 }, { 6, 8 }, { 5, 8 }, { 5, 6 }, { 4, 6 }, { 4, 5 }, { 3, 5 }, { 3, 3 }, { 5, 3 }, { 5, 2 }, { 7, 2 }, { 7, 4 }, { 8, 4 }, { 8, 6 }, { 9, 6 } }
		local k = 1
		return function(t, pos)
			if t < (wait or 0) or not way[k] then
				return pos, Vector3.zero
			end
			local w = way[k]
			local p, v, there = go(pos, corner(math.min(w[1], #d.xs), math.min(w[2], #d.zs)), speed)
			if there then
				k += 1
			end
			return p, v
		end
	end
end
-- Drives off, out of sight, and tucks into the nearest of Velora's car parks.
local Metro = emu.require(RS.Shared.Metro)
local park, parkFrom = nil, nil
do
	local best = math.huge
	for _, g in Metro.garages() do
		local x, z = Metro.toWorld(g[1], g[2])
		local at = Vector3.new(x, d.y + 3, z)
		for i = 3, #d.xs - 2 do
			for j = 3, #d.zs - 2 do
				local dist = (corner(i, j) - at).Magnitude
				if dist < best then
					best, park, parkFrom = dist, at, { i, j }
				end
			end
		end
	end
end
local function hide()
	local way = { corner(parkFrom[1] - 1, parkFrom[2] - 1), corner(parkFrom[1] - 1, parkFrom[2]), corner(parkFrom[1], parkFrom[2]), park }
	local k = 1
	return function(_, pos)
		if not way[k] then
			return pos, Vector3.zero
		end
		local p, v, there = go(pos, way[k], 90)
		if there then
			k += 1
		end
		return p, v
	end
end
-- Sits until the bar's half full, then goes.
local function late(speed)
	return function()
		local drive = round(speed)()
		local going = false
		return function(t, pos)
			going = going or Police.state().bust > 0.5
			if not going then
				return pos, Vector3.zero
			end
			return drive(t, pos)
		end
	end
end
for _, stars in { 1, 3, 5 } do
	report("sat in the car", stars, 60, mid, false, still, function(how, t)
		return how == "busted" and t > 8 and t < 25
	end)
	report("stood on foot", stars, 60, mid, true, still, function(how, t)
		return how == "busted" and t > 7 and t < 25
	end)
	report("walking off", stars, 60, mid, true, round(16), function(how, t)
		return how ~= "busted" or t > 8
	end)
	report("sprinting", stars, 40, mid, true, round(26), function(how, _, peak)
		return how ~= "busted" and peak < 0.5
	end)
	report("drives off at half a bar", stars, 14, mid, false, late(70), function(how, _, peak)
		return how ~= "busted" and peak < 0.75
	end)
	report("sprints off at half a bar", stars, 14, mid, true, late(26), function(how, _, peak)
		return how ~= "busted"
	end)
	-- (Only where the city's been built with its car parks.)
	if parkFrom then
		local far = corner(parkFrom[1] - 1, parkFrom[2] - 1):Lerp(corner(parkFrom[1] - 2, parkFrom[2] - 1), 0.5)
		report("hides in a car park", stars, 90, far, false, hide, function(how)
			return how == "escaped"
		end)
	end
	-- (At top speed, and boosting now and then.)
	for _, v in { 74, 105 } do
		report(`drives round the blocks at {v}`, stars, 150, mid, false, round(v), function(how, t)
			return t > (if Chase.loseTime then Chase.loseTime(stars) else 0)
		end)
	end
end
-- Empties the streets and puts the player at `begin`, the patrols about as they'd be.
local Wanted = emu.require(Client.Wanted)
local Crashes = emu.require(Client.Crashes)
if Police.start then
	pcall(Police.start) -- (the reports and Crashes' list of police cars)
end
local function fresh(begin, settle)
	Police._setStars(0, true)
	for _ = 1, 3 do
		put(CFrame.new(0, -500, 0))
		now += 400
		Police._step(DT)
	end
	table.clear(Police._cops)
	driving = true
	Police.state().result = nil
	put(CFrame.new(begin))
	root.AssemblyLinearVelocity = Vector3.zero
	cam.CFrame = CFrame.lookAt(begin + Vector3.new(0, 15, 30), begin)
	for _ = 1, settle / DT do
		now += DT
		Police._step(DT)
	end
end
local function drives(secs, speed, begin, each)
	local turn = 0
	local act = round(speed)()
	local pos = begin
	for k = 1, secs / DT do
		now += DT
		local p, v = act(k * DT, pos)
		if v.Magnitude < 0.1 then
			act = round(speed)()
		end
		pos = p
		root.AssemblyLinearVelocity = v
		put(if v.Magnitude > 0.1 then CFrame.lookAt(pos, pos + v) else CFrame.new(pos))
		cam.CFrame = CFrame.lookAt(pos - (if v.Magnitude > 1 then v.Unit else Vector3.zAxis) * 28 + Vector3.new(0, 12, 0), pos)
		Police._step(DT)
		turn += DT
		if turn >= 6 then
			turn = 0
			each(pos, v)
		end
		if Police.state().stars > 0 then
			return k * DT
		end
	end
	return nil
end
if not ONLY or string.find("sightseer", ONLY, 1, true) then
	for seed = 1, SEEDS do
		math.randomseed(seed * 31)
		fresh(mid, 1)
		local n = 0
		local at = drives(300, 100, mid, function(pos, v)
			n += 1
			if n % 3 == 0 then
				-- Someone clipped at walking pace, and a scrape along a police car.
				Wanted.report("walker", pos, 20)
			elseif n % 3 == 1 then
				Wanted.report("ram", pos, 25 + math.random() * 24)
			else
				for _, q in Crashes.police() do
					q.hit(18, 1, 0)
				end
			end
		end)
		print(`sightseer, {n} knocks: {if at then `WANTED after {math.floor(at)}s BAD` else "never wanted"}`)
		bad += if at then 1 else 0
	end
end
if not ONLY or string.find("response", ONLY, 1, true) then
	for seed = 1, SEEDS * 3 do
		math.randomseed(seed * 13)
		local gi, gj = math.random(4, #d.xs - 3), math.random(4, #d.zs - 3)
		while not Chase.onStreet(d, d.xs[gi], (d.zs[gj] + d.zs[gj + 1]) / 2) or not Chase.onStreet(d, d.xs[gi], (d.zs[gj] + d.zs[gj - 1]) / 2) do
			gi, gj = math.random(4, #d.xs - 3), math.random(4, #d.zs - 3) -- (Not on the raceway's closed streets.)
		end
		local begin = corner(gi, gj)
		fresh(begin, 12)
		Police._setStars(1, true)
		local function nearest()
			local n = math.huge
			for _, c in Police._cops do
				n = math.min(n, math.sqrt((c.x - root.Position.X) ^ 2 + (c.z - root.Position.Z) ^ 2))
			end
			return n
		end
		local t = 0
		Police._step(DT)
		local first = nearest()
		-- (Driving on, not waiting for them.)
		local pos, goal = begin, begin
		local function act()
			local p, v, there = go(pos, goal, 45)
			if there then
				-- (On up the street, or round the corner.)
				local ways = {}
				for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local x, z = d.xs[gi + o[1]], d.zs[gj + o[2]]
					if x and z and Chase.onStreet(d, (x + d.xs[gi]) / 2, (z + d.zs[gj]) / 2) then
						table.insert(ways, o)
					end
				end
				local o = ways[math.random(#ways)]
				gi, gj = gi + o[1], gj + o[2]
				goal = corner(gi, gj)
			end
			return p, v
		end
		while t < 30 and nearest() > 70 do
			now += DT
			t += DT
			local p, v = act()
			pos = p
			root.AssemblyLinearVelocity = v
			put(if v.Magnitude > 0.1 then CFrame.lookAt(pos, pos + v) else CFrame.new(pos))
			if v.Magnitude > 0.1 then
				cam.CFrame = CFrame.lookAt(pos - v.Unit * 28 + Vector3.new(0, 12, 0), pos)
			end
			Police._step(DT)
			if process.env.TRACE and math.floor(t * 20 + 0.5) % 20 == 0 then
				for _, c in Police._cops do
					print(string.format("t%.0f dist %.0f speed %.0f seen %s at %.0f %.0f me %.0f %.0f stars %d", t, math.sqrt((c.x - pos.X) ^ 2 + (c.z - pos.Z) ^ 2), c.speed, tostring(c.seen), c.x, c.z, pos.X, pos.Z, Police.state().stars))
				end
			end
		end
		print(string.format("response: the nearest %.0f studs off, on them in %.1fs%s", first, t, if t > 8 then " BAD" else ""))
		bad += if t > 8 then 1 else 0
	end
end
if not ONLY or string.find("jam", ONLY, 1, true) then
	-- A patrol car behind a queue that never moves goes elsewhere.
	fresh(mid, 1)
	local c = Police._cops[1]
	local WorldLife = emu.require(Client.WorldLife)
	local was = WorldLife.cityCars
	local x0, z0 = c.x, c.z
	local at = Vector3.new(c.x + math.sin(c.a) * 20, d.y, c.z + math.cos(c.a) * 20)
	WorldLife.cityCars = function()
		return { at }
	end
	for _ = 1, 20 / DT do
		now += DT
		Police._step(DT)
	end
	WorldLife.cityCars = was
	local gone = math.sqrt((c.x - x0) ^ 2 + (c.z - z0) ^ 2)
	print(string.format("jam: 20 s later the patrol car's %.0f studs away%s", gone, if gone < 60 then " BAD" else ""))
	bad += if gone < 60 then 1 else 0
end
if not ONLY or string.find("bumps", ONLY, 1, true) then
	-- Twenty seconds of a chase, barging the police and two city cars: still one star.
	chase(1, 20, mid, false, function(t, pos)
		for _, q in Crashes.police() do
			q.hit(90, 0, 1)
		end
		if math.abs(t - 6) < DT / 2 or math.abs(t - 16) < DT / 2 then
			Wanted.report("ram", pos, 60)
		end
		local p, v = go(pos, corner(9, 9), 60)
		return p, v
	end)
	local n = Police.state().stars
	print(`bumps in a chase: {n} star{if n == 1 then "" else "s BAD"}`)
	bad += if n == 1 then 0 else 1
end
if process.env.SHOT then
	local Gui = require("./gui")
	chase(1, 8.5, mid, process.env.SHOT == "foot", still())
	local c = Police._cops[1]
	local o = c.officer
	assert(o, "no officer out")
	local parts = {}
	for _, x in game.Workspace.PoliceChase:GetDescendants() do
		if x:IsA("BasePart") and x.Transparency < 1 and x.CFrame.Position.Y > -100 then
			table.insert(parts, Gui.partOf(x))
		end
	end
	local road = Instance.new("Part")
	road.Size = Vector3.new(400, 1, 400)
	road.CFrame = CFrame.new(o.x, d.y - 0.5, o.z)
	road.Color = roblox.Color3.fromHex("#5a5f66")
	table.insert(parts, Gui.partOf(road))
	fs.writeFile("build/chaserun.json", serde.encode("json", { parts = parts }))
	local fx, fz = math.sin(o.a), math.cos(o.a)
	print("camera", serde.encode("json", { from = { o.x + fx * 13 + fz * 9, d.y + 6.5, o.z + fz * 13 - fx * 9 }, at = { o.x, d.y + 3, o.z }, fov = 50, far = 2000 }))
end
if film then
	film.save(FILM, 30)
end
print(string.format("officers out %d times, %d through a door; fastest they moved %.0f studs a second", _G.outs or 0, _G.byDoor or 0, _G.leap or 0))
if bad > 0 then
	error(`{bad} chases went wrong`, 0)
end
print("chases ok")
