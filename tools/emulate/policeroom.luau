--!nocheck
-- Room round the police cars (Kegan, 2027-01-02: two of them nose to tail, one's bonnet inside the
-- other's boot: "why are they eating each other"). Runs Velora's traffic (client/WorldLife, its own
-- patrols in it) and the police that cruise near the player and chase them (client/Police) together,
-- the player driving round the blocks, and checks every frame that no police car's outline is in
-- another's, a traffic car's or a car parked at the kerb.
--
--   lune run tools/emulate/policeroom.luau build/place.rbxl [seconds] [seeds]
--   (STARS=3 for a chase at that many stars after the first third, then back to cruising for the
--   last; ONLY_POLICE=1 leaves the traffic out; exits 1 if anything overlaps by more than SLACK)

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local clock = 1000
_G.serverTimeNow = function()
	return clock
end
local Emu = require("./roblox")
local SECONDS = tonumber(process.args[2] or "120")
local SEEDS = tonumber(process.args[3] or "2")
local STARS = tonumber(process.env.STARS or "0")
local SLACK = 0.3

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
local player = game:GetService("Players").LocalPlayer
if not player then
	player = Instance.new("Player")
	player.UserId = 1
	game:GetService("Players").LocalPlayer = player
end
local Builder = emu.require(RS.Shared.Models.Builder)
local Chase = emu.require(RS.Shared.Chase)
local CityStreets = emu.require(RS.Shared.CityStreets)
local Crash = emu.require(RS.Shared.Crash)
local d = CityStreets.MERIDIAN
local WALK = 16
roblox.implementMethod("Workspace", "Raycast", function(_, from, dir)
	if dir.Y < -5 then
		return { Position = Vector3.new(from.X, d.y, from.Z), Instance = game.Workspace }
	end
	local n = math.max(1, math.ceil(Vector3.new(dir.X, 0, dir.Z).Magnitude / 6))
	for i = 1, n do
		local q = from + dir * (i / n)
		local lx, lz = CityStreets.toLocal(d, q.X, q.Z)
		local sx, sz = Chase.toStreet(d, lx, lz)
		if math.abs(sx - lx) + math.abs(sz - lz) > WALK then
			return { Position = q, Instance = game.Workspace }
		end
	end
	return nil
end)
local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local WorldLife = emu.require(Client.WorldLife)
local Crashes = emu.require(Client.Crashes)
local Police = emu.require(Client.Police)
Police._clock = function()
	return clock
end
local root = { Position = Vector3.zero, CFrame = CFrame.new(), AssemblyLinearVelocity = Vector3.zero }
Police._where = function()
	return root, true
end
Crashes._driver = function()
	return nil
end
local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
game.Workspace.CurrentCamera = cam
local roads = WorldLife.attach(world)
local DT = 1 / 20

local function corner(i, j)
	local x, z = CityStreets.toWorld(d, d.xs[i], d.zs[j])
	return Vector3.new(x, d.y + 3, z)
end

local tally = {}
local samples = {}
local lasts = {}
local total = 0
local function note(kind, depth, msg)
	local t = tally[kind] or { n = 0, worst = 0, times = 0 }
	tally[kind] = t
	t.n += 1
	t.worst = math.max(t.worst, depth)
	if clock - (lasts[msg.key] or -9) > 1 then
		t.times += 1
		samples[kind] = samples[kind] or {}
		if #samples[kind] < 6 then
			table.insert(samples[kind], msg.text)
		end
	end
	lasts[msg.key] = clock
end
local function f1(v)
	return math.floor(v * 10 + 0.5) / 10
end
local moved, copFrames = 0, 0
-- How far right of their street's middle the police drive, away from crossings (and not right by the
-- player, where they go for them).
local offs = { n = 0, sum = 0, over = 0 }
local function lane(x, z, fx, fz, hw)
	local lx, lz = CityStreets.toLocal(d, x, z)
	local hx, hz = CityStreets.toLocal(d, fx, fz)
	local onX = math.abs(hx) > math.abs(hz)
	if math.max(math.abs(hx), math.abs(hz)) < 0.9 then
		return
	end
	local function near(list, v)
		local b = list[1]
		for _, l in list do
			if math.abs(l - v) < math.abs(b - v) then
				b = l
			end
		end
		return b
	end
	local X, Z = near(d.xs, lx), near(d.zs, lz)
	if math.abs(if onX then lx - X else lz - Z) < 45 or math.abs(if onX then lz - Z else lx - X) > 14 then
		return
	end
	local off = if onX then (lz - Z) * math.sign(hx) else (X - lx) * math.sign(hz)
	offs.n += 1
	offs.sum += off
	offs.over += if off < hw - 0.3 then 1 else 0
end
for seed = 1, SEEDS do
	math.randomseed(seed * 77)
	local gi, gj = 9 + seed % 3, 4 + seed % 3
	local pos, goal = corner(gi, gj), corner(gi, gj)
	local heading = Vector3.zAxis
	-- (Off the city first: the last round's police put away.)
	Police._setStars(0, true)
	root.Position = Vector3.new(0, -500, 0)
	Police._step(DT)
	for k = 1, math.floor(SECONDS / DT) do
		clock += DT
		local t = k * DT
		if STARS > 0 then
			if t >= SECONDS / 3 and t < SECONDS * 2 / 3 then
				if Police.state().stars < STARS then
					Police._setStars(STARS, true)
				end
			elseif Police.state().stars > 0 then
				Police._over()
			end
		end
		-- The player round the blocks at an easy pace, now and then stopping a while.
		local speed = if t % 40 > 32 then 0 else 50
		local v = goal - pos
		if v.Magnitude < 2 then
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
		else
			heading = v.Unit
			pos += heading * math.min(speed * DT, v.Magnitude)
		end
		root.Position, root.CFrame = pos, CFrame.lookAt(pos, pos + heading)
		root.AssemblyLinearVelocity = heading * speed
		local eye = pos - heading * 28 + Vector3.new(0, 12, 0)
		cam.CFrame = CFrame.lookAt(eye, pos)
		if not process.env.ONLY_POLICE then
			Crashes._tick()
			roads(DT, eye, pos, false)
		end
		Police._step(DT)
		-- Every outline there is.
		local boxes = {}
		for i, c in Police._cops do
			copFrames += 1
			moved += c.speed * DT
			if c.speed > 5 and (c.x - pos.X) ^ 2 + (c.z - pos.Z) ^ 2 > 180 * 180 then
				lane(c.x, c.z, math.sin(c.a), math.cos(c.a), c.hw)
			end
			table.insert(boxes, { cop = true, id = `police{i}`, box = Crash.box(c.x, c.z, math.sin(c.a), math.cos(c.a), c.hl, c.hw), v = c.speed, mode = c.mode })
		end
		for _, b in Police._blocks do
			for i, c in b.cops do
				table.insert(boxes, { cop = true, id = `block{i}`, still = true, box = Crash.box(c.x, c.z, math.sin(c.a), math.cos(c.a), c.hl, c.hw), v = 0, mode = "block" })
			end
		end
		if not process.env.ONLY_POLICE then
			for _, c in WorldLife._cars do
				if not c.taken and c.idle <= 0 and c.shown and c.net.district and not Crashes.knocked(c.uid) then
					local p, face = c.shown.Position, c.shown.ZVector
					local hl, hw = WorldLife.sizeOf(c)
					if c.v > 5 and string.find(c.uid, "svc:police", 1, true) then
						lane(p.X, p.Z, face.X, face.Z, hw)
					end
					table.insert(boxes, { cop = string.find(c.uid, "svc:police", 1, true) ~= nil, id = c.uid, box = Crash.box(p.X, p.Z, face.X, face.Z, hl, hw), v = c.v, mode = "traffic" })
				end
			end
		end
		for a = 1, #boxes do
			for b = a + 1, #boxes do
				local A, B = boxes[a], boxes[b]
				if (A.cop or B.cop) and not (A.still and B.still) and (A.box.x - B.box.x) ^ 2 + (A.box.z - B.box.z) ^ 2 < 900 then
					local hit = Crash.hit(A.box, B.box)
					if hit and hit.depth > SLACK then
						local face = A.box.fx * B.box.fx + A.box.fz * B.box.fz
						local kind = (if A.cop and B.cop then "police in police" else "police in traffic") .. (if A.mode == "chase" or B.mode == "chase" then ", chasing" else if STARS > 0 then ", after" else ", cruising")
						note(kind, hit.depth, { key = A.id .. B.id, text = `t{f1(t)} {A.id} v{f1(A.v)} and {B.id} v{f1(B.v)}: {f1(hit.depth)} studs deep, middles {f1(math.sqrt((A.box.x - B.box.x) ^ 2 + (A.box.z - B.box.z) ^ 2))} apart, facing {f1(face)}` })
						total += 1
					end
				end
			end
		end
	end
end
local c = Police._cops[1]
if c then
	print(`a police car is {f1(c.hl * 2)} long, {f1(c.hw * 2)} wide`)
end
if offs.n > 0 then
	print(`police on the straight: {f1(offs.sum / offs.n)} studs right of the middle on average; over the line {f1(offs.over * 100 / offs.n)}% of the time`)
end
print(`{SEEDS} x {SECONDS} s, police averaged {f1(moved / math.max(1, copFrames) / DT)} studs/s`)
for kind, t in tally do
	print(`{kind}: {t.times} times, {f1(t.n * DT)} s in all, worst {f1(t.worst)} studs`)
	for _, s in samples[kind] do
		print("   " .. s)
	end
end
if total == 0 then
	print("no police car in anything")
else
	process.exit(1)
end
