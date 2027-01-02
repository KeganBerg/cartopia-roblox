--!nocheck
-- How every car and person in the cities moves, as drawn, frame to frame (Kegan, 2027-01-02: "detail
-- pass on all car movements, npc movements"). Runs Velora's or Highvale's life round a camera and
-- measures:
--   cars: sliding sideways (the way they go against the way they point), turning on the spot, jumps,
--   stamping on the brakes, room left to the car in front in a queue, stopping over the line, and
--   whether they stop for the player's car in their lane, in front of them and not behind;
--   people: walking through each other, standing in each other at a kerb, walking through street
--   furniture, sliding (moving one way, facing another), jumps.
--
--   lune run tools/emulate/movement.luau build/place.rbxl [meridian|highvale] [seconds] [spot 1-4]
--   (PLAYER=1: the player's car stands in a lane near the camera; LIST=1 prints examples)

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local clock = 1000
_G.serverTimeNow = function()
	return clock
end
local Emu = require("./roblox")
local WHERE = process.args[2] or "meridian"
local SECONDS = tonumber(process.args[3] or "60")
local SPOT = tonumber(process.args[4] or "1")
pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function()
	return {}
end)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, p)
	local at = cam.CFrame:PointToObjectSpace(p)
	return Vector3.new(0, 0, -at.Z), at.Z < 0
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
require("./faces")(emu)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
if not game:GetService("Players").LocalPlayer then
	local me = Instance.new("Player")
	me.UserId = 1
	game:GetService("Players").LocalPlayer = me
end
local CityStreets = emu.require(RS.Shared.CityStreets)
local Metro = emu.require(RS.Shared.Metro)
local Crash = emu.require(RS.Shared.Crash)
local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
Emu.fakeMeshPacks(emu)
emu.require(RS.Shared.Models.Builder).loadMeshes(1)
local WorldLife = emu.require(Client.WorldLife)
local CityLife = emu.require(Client.CityLife)
local Crashes = emu.require(Client.Crashes)
Crashes._driver = function()
	return nil
end
local roads = WorldLife.attach(world)
local city = CityLife.attach()
local d = if WHERE == "highvale" then CityStreets.HIGHVALE else CityStreets.MERIDIAN
local SPOTS = { { 0.5, 0.5 }, { 0.3, 0.2 }, { 0.75, 0.7 }, { 0.2, 0.8 } }
local sp = SPOTS[SPOT]
local i, j = math.max(2, math.floor(#d.xs * sp[1])), math.max(2, math.floor(#d.zs * sp[2]))
local X, Z = d.xs[i], d.zs[j]
local ex, ez = CityStreets.toWorld(d, X + 9, Z - 95)
local tx, tz = CityStreets.toWorld(d, X - 4, Z + 10)
local eye = Vector3.new(ex, d.y + 26, ez)
game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, Vector3.new(tx, d.y + 2, tz))

local DT = 1 / 30
local found, order = {}, {}
local function note(kind, worst, text, key)
	local f = found[kind]
	if not f then
		f = { n = 0, worst = 0, who = {}, count = 0, eg = {} }
		found[kind] = f
		table.insert(order, kind)
	end
	f.n += 1
	f.worst = math.max(f.worst, worst)
	if clock - (f.who[key] or -9) > 1.5 then
		f.count += 1
		if #f.eg < 6 then
			table.insert(f.eg, text)
		end
	end
	f.who[key] = clock
	f.long = f.long or {}
	local l = f.long[key] or { 0, text }
	l[1] += 1
	l[2] = text
	f.long[key] = l
end
local function f1(v)
	return math.floor(v * 10 + 0.5) / 10
end
-- What stands on the sidewalks (solid things near the walking line), from Metro's pieces.
local solid = {}
if d == CityStreets.MERIDIAN and Metro.spots then
	for _, s in Metro.spots("winter") do
		if (s.x - eye.X) ^ 2 + (s.z - eye.Z) ^ 2 < 420 ^ 2 then
			local frame = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
			for _, p in s.pieces do
				local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0)
				local y = cf.Position.Y
				-- (Standing things between knee and head height; not slabs, glass fronts or canopies.)
				if (p.t or 0) < 0.9 and not p.rx and not p.rz and p.w < 9 and p.d < 9 and p.h < 20 and y - p.h / 2 < d.y + 3 and y + p.h / 2 > d.y + 2.2 and p.s ~= "Mesh" then
					table.insert(solid, { box = Crash.box(cf.Position.X, cf.Position.Z, cf.ZVector.X, cf.ZVector.Z, p.d / 2, p.w / 2), y = y, c = p.c, id = p.n or "?", h = p.h, size = `{f1(p.w)}x{f1(p.h)}x{f1(p.d)}` })
				end
			end
		end
	end
end
if process.env.DOORS then
	for _, u in Metro.units() do
		local x, z = CityStreets.toLocal(d, u.x, u.z)
		if math.abs(x + 449) < 12 and math.abs(z - 10584) < 40 then
			print("door", f1(x), f1(z), f1(u.yaw - d.yaw))
		end
	end
end
local cells = {}
for _, q in solid do
	local k = `{math.floor(q.box.x / 12)},{math.floor(q.box.z / 12)}`
	cells[k] = cells[k] or {}
	table.insert(cells[k], q)
end

local lastCar, lastV, lastYaw, lastMan = {}, {}, {}, {}
local queue = { n = 0, sum = 0, min = 99, max = 0 }
local speeds = { n = 0, still = 0 }
local player = nil
local block = { ahead = 0, through = 0 }
-- Turn signals: the side a car signals, and the way it had turned by the time it stopped.
local blinking, turns = {}, { right = 0, wrong = 0, straight = 0 }
local function signals(c)
	local face = c.shown.ZVector
	local yaw, side, b = math.atan2(face.X, face.Z), c.detail.signal or 0, blinking[c]
	if side ~= 0 and not b then
		blinking[c] = { from = yaw, side = side }
	elseif b and side ~= b.side then
		local by = math.deg((yaw - b.from + math.pi) % (2 * math.pi) - math.pi)
		if process.env.LIST and not (math.abs(by) >= 30 and (by < 0) == (b.side == 1)) then
			print(`  signal {c.uid} side {b.side} now {side} turned {f1(by)} bend {c.bend ~= nil} v{f1(c.v)} plan {c.plan} s {f1(c.s)} turn {c.turn}`)
		end
		turns[if math.abs(by) < 30 then "straight" elseif (by < 0) == (b.side == 1) then "right" else "wrong"] += 1
		blinking[c] = nil
	end
end
for k = 1, math.floor(SECONDS / DT) do
	clock += DT
	Crashes._tick()
	if process.env.PLAYER and k == 150 then
		-- The player's car, stood in the lane in front of the nearest moving car (40 studs on).
		local best = 1e9
		for _, c in WorldLife._cars do
			if c.shown and c.net.district and c.v > 25 and not c.bend then
				local far = (c.shown.Position - eye).Magnitude
				local gap = 1e9
				for _, l in if c.along == "x" then c.net.xs else c.net.zs do
					gap = math.min(gap, if (l - c.s) * c.dir > 0 then (l - c.s) * c.dir else 1e9)
				end
				if far < best and gap > 110 and gap < 400 then
					best = far
					player = c.shown * CFrame.new(0, 0, 55)
				end
			end
		end
	end
	if player then
		Crashes.mine = function()
			return player.Position, Vector3.zero, Crash.box(player.X, player.Z, player.ZVector.X, player.ZVector.Z, 5.5, 3)
		end
	end
	local before = {}
	if process.env.LIST then
		for _, c in WorldLife._cars do
			before[c] = `{c.net.name} {c.along}{c.line} s{math.floor(c.s)} d{c.dir} turn{c.turn} bend{c.bend ~= nil} lat{math.floor(c.lat or 0)}`
		end
	end
	roads(DT, eye, if player then player.Position else nil, false)
	city(DT, eye, clock)
	if k < 30 then
		continue
	end
	local boxes = {}
	for _, c in WorldLife._cars do
		if c.taken or c.idle > 0 or not c.shown or not c.net.district then
			lastCar[c.uid] = nil
			continue
		end
		local at = c.shown
		local was = lastCar[c.uid]
		lastCar[c.uid] = at
		local hl, hw = WorldLife.sizeOf(c)
		local face = at.ZVector
		table.insert(boxes, { c = c, x = at.X, z = at.Z, face = face, hl = hl, hw = hw })
		signals(c)
		if player and Crash.hit(Crash.box(at.X, at.Z, face.X, face.Z, hl, hw), Crash.box(player.X, player.Z, player.ZVector.X, player.ZVector.Z, 5.5, 3)) then
			note("car drives through the player's stopped car", 1, `{c.uid} v{f1(c.v)}`, c.uid)
		end
		if not was then
			lastV[c.uid], lastYaw[c.uid] = nil, nil
			continue
		end
		local move = at.Position - was.Position
		move = Vector3.new(move.X, 0, move.Z)
		local v = move.Magnitude / DT
		if move.Magnitude > 8 then
			note("car jumps", move.Magnitude, `{c.uid} {f1(move.Magnitude)} studs: {before[c]} -> {c.net.name} {c.along}{c.line} s{math.floor(c.s)} d{c.dir}`, c.uid)
			lastV[c.uid] = nil
			continue
		end
		speeds.n += 1
		speeds.still += if v < 0.5 then 1 else 0
		local fwd = move:Dot(face)
		local side = math.abs(move.X * face.Z - move.Z * face.X)
		if v > 1 and side / math.max(move.Magnitude, 1e-6) > 0.14 then
			note("car slides sideways (over 8 degrees)", math.deg(math.asin(math.min(1, side / move.Magnitude))), `{c.uid} v{f1(c.v)} drawn {f1(v)} side {f1(side / DT)} bend {c.bend ~= nil} back {f1(c.back)} call {f1(c.call or 0)} t{f1(k * DT)}`, c.uid)
		end
		if fwd < -0.03 then
			note("car rolls backward", -fwd / DT, `{c.uid} {f1(-fwd / DT)}/s`, c.uid)
		end
		local yaw = math.atan2(face.X, face.Z)
		local wy = lastYaw[c.uid]
		lastYaw[c.uid] = yaw
		if wy then
			local r = math.abs((yaw - wy + math.pi) % (2 * math.pi) - math.pi) / DT
			-- (A car's tightest circle is about 13 studs across its middle.)
			if r > math.max(0.15, v / 10) then
				note("car spins faster than it could steer", math.deg(r), `{c.uid} {f1(math.deg(r))} deg/s at v{f1(v)} bend {c.bend ~= nil} back {f1(c.back)} t{f1(k * DT)}`, c.uid)
			end
		end
		local lv = lastV[c.uid]
		lastV[c.uid] = v
		if lv then
			local a = (v - lv) / DT
			if a < -75 and lv > 8 then
				note("car stamps on the brakes (over 75)", -a, `{c.uid} {f1(lv)} to {f1(v)} hold {c.hold} now {f1(c.v)} bend {c.bend ~= nil} back {f1(c.back)} s {f1(c.s)} {c.along}{c.line} t{f1(k * DT)}`, c.uid)
			elseif a > 45 then
				note("car leaps off (over 45)", a, `{c.uid} {f1(lv)} to {f1(v)} t{f1(k * DT)}: {before[c]} -> {c.net.name} {c.along}{c.line} s{math.floor(c.s)} d{c.dir} bend{c.bend ~= nil}`, c.uid)
			end
		end
	end
	for a = 1, #boxes do
		for b = 1, #boxes do
			local A, B = boxes[a], boxes[b]
			if a ~= b and A.c.net == B.c.net and A.c.along == B.c.along and A.c.line == B.c.line and A.c.dir == B.c.dir and A.c.v < 0.5 and B.c.v < 0.5 and not A.c.bend and not B.c.bend then
				local gap = (B.c.s - A.c.s) * A.c.dir
				if gap > 0 and gap < 40 then
					local between = gap - A.hl - B.hl
					queue.n += 1
					queue.sum += between
					queue.min = math.min(queue.min, between)
					queue.max = math.max(queue.max, between)
					if between < 2 then
						note("bumper to bumper in a queue (under 2 studs)", 2 - between, `{A.c.uid} behind {B.c.uid} {f1(between)}`, A.c.uid)
					end
				end
			end
		end
	end
	-- People.
	local men = {}
	for n, w in CityLife._walkers do
		if (w.state ~= "walk" and w.state ~= "wait") or not w.d or w.fade > 0.5 then
			lastMan[n] = nil
			continue
		end
		local x, z = CityStreets.toWorld(w.d, w.x, w.z)
		table.insert(men, { n = n, x = x, z = z, w = w })
		local was = lastMan[n]
		if was then
			local mx, mz = x - was[1], z - was[2]
			local m = math.sqrt(mx * mx + mz * mz)
			if m > 1.2 then
				note("person jumps", m, `{n} {f1(m)}`, n)
			elseif m / DT > 1.5 then
				local h = w.d.yaw + w.heading
				local cos = (mx * math.sin(h) + mz * math.cos(h)) / m
				if cos < 0.75 then
					note("person slides (over 40 degrees off the way they face)", math.deg(math.acos(math.clamp(cos, -1, 1))), `{n} {w.state} at {f1(m / DT)}/s t{f1(k * DT)}`, n)
				end
			end
		end
		lastMan[n] = { x, z }
		for cx = -1, 1 do
			for cz = -1, 1 do
				for _, q in cells[`{math.floor(x / 12) + cx},{math.floor(z / 12) + cz}`] or {} do
					local dx, dz = x - q.box.x, z - q.box.z
					local a, b = math.abs(dx * q.box.fx + dz * q.box.fz), math.abs(dx * q.box.fz - dz * q.box.fx)
					if a < q.box.hl + 0.4 and b < q.box.hw + 0.4 and not w.door then
						note("person walks through street furniture", 1, `{n} in {q.id} {q.size} {q.c} at {f1(w.x)},{f1(w.z)}`, n)
					end
				end
			end
		end
	end
	for a = 1, #men do
		for b = a + 1, #men do
			local A, B = men[a], men[b]
			local far = math.sqrt((A.x - B.x) ^ 2 + (A.z - B.z) ^ 2)
			if far < 1.3 then
				note(if A.w.state == "wait" and B.w.state == "wait" then "people stand in each other at a kerb" else "people walk through each other", 1.3 - far, `{A.n} ({A.w.state}) and {B.n} ({B.w.state}) {f1(far)} apart, facing {f1(math.cos(A.w.heading - B.w.heading))} v{f1(A.w.v or 0)},{f1(B.w.v or 0)} aside {f1(A.w.aside or 0)},{f1(B.w.aside or 0)} to {A.w.path[1] and A.w.path[1][3]},{B.w.path[1] and B.w.path[1][3]} way {A.w.way},{B.w.way} t{f1(k * DT)}`, A.n * 1000 + B.n)
			end
		end
	end
end
print(`{WHERE} spot {SPOT}, {SECONDS} s: cars still {math.floor(speeds.still / math.max(1, speeds.n) * 100)}% of the time; queues {f1(queue.sum / math.max(1, queue.n))} studs bumper to bumper ({f1(queue.min)} to {f1(queue.max)})`)
print(`  turn signals: {turns.right} turned the way they blinked, {turns.wrong} the other way, {turns.straight} didn't turn`)
for _, kind in order do
	local f = found[kind]
	print(`  {kind}: {f.count} times, {f1(f.n * DT)} s, worst {f1(f.worst)}`)
	if process.env.LIST then
		for _, e in f.eg do
			print("      " .. e)
		end
		for _, l in f.long do
			if l[1] * DT > 1 then
				print(`      for {f1(l[1] * DT)} s: {l[2]}`)
			end
		end
	end
end
