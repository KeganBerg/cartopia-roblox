--!nocheck
-- Velora in 1955 in the emulator: runs client/PastLife (its people and traffic) for a little while
-- round a camera at a given hour, checks what it drew, and writes the town round the camera for
-- tools/emulate/render.mjs. (Its trees are stand-in balls of leaves: the town's pines and oaks need
-- the whole model export.)
--
--   lune run tools/emulate/past.luau build/place.rbxl <hour 19-24> <a,y,b> <a,y,b of what's looked at> <out.json> [seconds] [inside]
--   node tools/emulate/render.mjs <web repo> <out.json> <out.png> - '{"from":[...],"at":[...],"fov":60,"far":3000}'

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Enum = roblox.Enum
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3
local args = process.args

local function three(text)
	local n = string.split(text, ",")
	return tonumber(n[1]), tonumber(n[2]), tonumber(n[3])
end

local hour = tonumber(args[2] or "20")
local now = 0
_G.serverTimeNow = function()
	return now
end
local emu = Emu.load(args[1] or "build/place.rbxl")
require("./faces")(emu)
-- (The people's bodies come from the model build when it has them.)
emu.require(emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMeshes).preview = not emu.require(emu.game:GetService("ReplicatedStorage").Shared.Models.Builder).has("avatar:hHead")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
Emu.fakeMeshPacks(emu)
emu.require(RS.Shared.Models.Builder).loadMeshes(1)
local Past = emu.require(RS.Shared.Past)
local Town = emu.require(RS.Shared.PastTown)
local Rooms = emu.require(RS.Shared.Interiors)
local Farmland = emu.require(Client.Farmland)
-- MARKS=neon2,oak,name: what this player's left there (shared/PastMarks).
emu.require(RS.Shared.PastMarks).set(process.env.MARKS or "", "PLAYERNAME")
local PastLife = emu.require(Client.PastLife)
local InsidePeople = emu.require(Client.InsidePeople)
local Gui = require("./gui")

local ex, ey, ez = three(args[3])
local lx, ly, lz = three(args[4])
local function world(a, y, b)
	local x, z = Past.toWorld(a, b)
	return Vector3.new(x, Past.Y + y, z)
end
local eye, look = world(ex, ey, ez), world(lx, ly, lz)
local cam = game.Workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(eye, look)

local start = (hour - Past.FROM) / (Past.TO - Past.FROM) * Past.LOOP
PastLife._now = function()
	return now
end
local step = PastLife.attach()
local SECONDS = tonumber(args[6] or "3")
now = start - SECONDS
step(1 / 30, eye)
for _ = 1, 60 do
	Emu.resumeWaits()
end
for _ = 1, SECONDS * 15 do
	now += 1 / 15
	step(1 / 15, eye)
	Emu.resumeWaits()
end
-- Steele's guards as they'd be then (client/PastGuards), their lights at full reach.
do
	pcall(roblox.implementMethod, "Workspace", "Raycast", function()
		return nil
	end)
	local Guards = emu.require(Client.PastGuards)
	local f = Instance.new("Folder")
	f.Parent = game.Workspace
	Guards.build(f)
	Guards.step(0.1, now)
end
-- RUN=<step>[@studs]: the last clues on this player's client (client/PastRun): "tail@500" the ice
-- truck that far along, "race@600" the player that far round in the Tomorrow, "free", "stage", "home".
if process.env.RUN then
	local clue, along = string.match(process.env.RUN, "(%a+)@?(%d*)")
	along = tonumber(along) or 0
	local Run, Rules = emu.require(Client.PastRun), emu.require(RS.Shared.PastRun)
	local f = Instance.new("Folder")
	f.Parent = game.Workspace
	local function frame(dt)
		now += dt
		Run.step(dt)
		step(dt, eye)
		Emu.resumeWaits()
	end
	Run.build(f, { send = function(action, a)
		print("sends", action, a or "")
	end, open = function() end })
	Run.at(clue)
	frame(0.1)
	if clue == "tail" then
		local st = Run._all().trail
		st.waiting, st.s = false, along
		st.looked = 0
		for _, x in Rules.LOOKS do
			st.looked += if along > x then 1 else 0
		end
		for _ = 1, 10 do
			frame(0.1)
		end
	elseif clue == "home" then
		for _ = 1, 40 do
			frame(0.1)
		end
	elseif clue == "race" then
		local ch = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Transparency = 1
		root.Parent = ch
		local hum = Instance.new("Humanoid")
		hum.Health = 100
		hum.Parent = ch
		player.Character = ch
		player:SetAttribute("Driving", true)
		player:SetAttribute("Rental", emu.require(RS.Shared.PastTrip).TOMORROW.id)
		local pace = 60
		emu.require(Client.CarDrive).speed = function()
			return pace
		end
		Run._begin()
		for s = 0, along, 4 do
			local a, b = Rules.point(Rules.RACE, s)
			root.CFrame = CFrame.new(world(a, 3, b))
			frame(4 / pace)
		end
		local r = Run._all().race
		print("gate", r and r.gate, "clock", player:GetAttribute("PastClock"))
		for i, c in r and r.chasers or {} do
			print("chaser", i, r.gone - c.s, c.v)
		end
	end
end
local rides, stills, souls = PastLife._all()
local cars, people = 0, 0
for _, r in rides do
	cars += if r.shown then 1 else 0
end
for _, s in souls do
	people += if s.shown then 1 else 0
end
print(`{#rides} cars ({cars} drawn), {#stills} parked, {#souls} people ({people} drawn)`)

-- The town round the camera: everything close up near it, the simple shapes further off.
local parts, lights = {}, {}
local ahead = (look - eye).Unit
local function draw(piece, frame)
	if piece.s == "Model" or piece.tree then
		local sc = piece.sc or 1
		for _, q in { { 0, 2.6, 0, 1.2, 5.6, 1.2, "#6b4a30" }, { 0, 9, 0, 9, 9, 9, "#4f7f3c" }, { 1.8, 12, 1, 6, 6, 6, "#5b8c46" } } do
			local p = Farmland.make({ n = "StandIn", s = if q[2] < 5 then "Block" else "Ball", u = piece.u + q[1] * sc, y = (piece.y or 0) + q[2] * sc, v = piece.v + q[3] * sc, w = q[4] * sc, h = q[5] * sc, d = q[6] * sc, c = q[7], m = "Grass" }, frame)
			table.insert(parts, Gui.partOf(p))
		end
		return
	end
	local p = Farmland.make(piece, frame)
	if p and p.Transparency < 1 then
		-- (Lamps and some of the windows lit, as client/WindowLights has them after dark.)
		if hour > 20 then
			local lit = p:GetAttribute("Night") or (piece.room and math.noise(piece.u * 3.7, piece.y * 2.3, frame.X) > 0 and "#e8b765")
			if lit then
				p.Color = Color3.fromHex(lit)
				p.Material = Enum.Material.Neon
			end
		end
		table.insert(parts, Gui.partOf(p))
	end
end
local reach = 900
for _, s in Town.spots() do
	local at = Vector3.new(s.x, s.y - 0.6, s.z)
	local d = (at - eye).Magnitude
	local wide = if s.kind == "hill" then 5000 else reach
	if d < wide and (d < 420 or (at - eye).Unit:Dot(ahead) > 0.25) then
		local frame = CFrame.new(at) * CFrame.Angles(0, s.yaw or 0, 0)
		local close = d < (s.close or 170)
		for _, p in s.make() do
			local lod = p.lod
			local keep = if close then lod ~= "mid" and (lod ~= "fine" or d < 110) else lod == "mid" or lod == "both"
			if keep then
				draw(p, frame)
			end
		end
	end
end
-- The way home's ring, open (client/Past).
do
	local Trip = emu.require(RS.Shared.PastTrip)
	local x, z = Past.toWorld(Trip.GATE.a + 14, 0)
	local frame = CFrame.new(x, Past.Y + 17, z) * CFrame.Angles(0, -math.pi / 2, 0)
	for _, list in { emu.require(RS.Shared.PastKit).ring() } do
		for _, p in list do
			draw(p, frame)
		end
	end
end
if args[7] then
	for _, u in Town.units() do
		local at = Vector3.new(u.x, u.y or Past.Y + Past.WALK, u.z)
		if (at - eye).Magnitude < tonumber(args[7]) and Rooms.KINDS[u.kind] then
			local frame = CFrame.new(at) * CFrame.Angles(0, u.yaw, 0)
			local pieces, spots = Rooms.unit(u.kind, u.w, u.seed, u.sign)
			for _, p in pieces do
				p.ts = p.ts or "none" -- (client/Interiors gives a coloured word no outline)
				draw(p, frame)
			end
			local m = Instance.new("Model")
			m.Name = u.kind
			m.Parent = game.Workspace
			InsidePeople.fill(m, frame, spots, u.seed)
		end
	end
	InsidePeople.once(eye)
end
local bare = 0
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and d.CFrame.Position.Y > -1000 then
		table.insert(parts, Gui.partOf(d))
		if d:IsA("MeshPart") and not d:GetAttribute("Mesh") then
			bare += 1
		end
	end
end
if bare > 0 then
	print(`{bare} meshes without a shape`)
end
fs.writeFile(args[5] or "build/past.json", serde.encode("json", { parts = parts, lights = lights }))
print(`{#parts} parts`)
