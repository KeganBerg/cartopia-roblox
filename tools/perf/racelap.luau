--!nocheck
-- Laps of the Cartopia Raceway at race speed with every city module running (as citycensus.luau
-- does at a standing spot): the most parts each top-level folder held, the most added in three
-- frames, and each module's Lune time (a ranking only: Lune is far slower than Roblox).
--
--   rojo build -o build/place.rbxl && [PHONE=1] [SPEED=140] lune run tools/perf/racelap.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("../emulate/roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, Vector2, CFrame = roblox.Instance, roblox.Vector3, roblox.Vector2, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local SECONDS = tonumber(process.args[2] or "12")
local ONLY = process.args[3]

local conns = Emu.frames
pcall(roblox.implementMethod, "RunService", "BindToRenderStep", function(_, _name, _prio, fn)
	table.insert(conns, { tag = Emu.frameTag, fn = fn, on = true })
end)
pcall(roblox.implementMethod, "RunService", "UnbindFromRenderStep", function() end)
pcall(roblox.implementMethod, "RunService", "IsStudio", function()
	return false
end)
local clock = 1765000000
pcall(roblox.implementMethod, "Workspace", "GetServerTimeNow", function()
	return clock
end)
-- Tags (Facades watches its towers by tag).
local tagged: { [string]: { any } } = {}
pcall(roblox.implementMethod, "CollectionService", "GetTagged", function(_, tag)
	return tagged[tag] or {}
end)
local tagSignals = {}
local function tagSignal(kind, tag)
	local key = kind .. tag
	tagSignals[key] = tagSignals[key] or { fns = {} }
	local s = tagSignals[key]
	return {
		Connect = function(_, fn)
			table.insert(s.fns, fn)
			return { Disconnect = function() end }
		end,
	}
end
pcall(roblox.implementMethod, "CollectionService", "GetInstanceAddedSignal", function(_, tag)
	return tagSignal("add", tag)
end)
pcall(roblox.implementMethod, "CollectionService", "GetInstanceRemovedSignal", function(_, tag)
	return tagSignal("remove", tag)
end)
local function addTag(inst, tag)
	tagged[tag] = tagged[tag] or {}
	table.insert(tagged[tag], inst)
	local s = tagSignals["add" .. tag]
	if s then
		for _, fn in s.fns do
			fn(inst)
		end
	end
end
pcall(roblox.implementMethod, "Instance", "AddTag", addTag)
pcall(roblox.implementMethod, "CollectionService", "AddTag", function(_, inst, tag)
	addTag(inst, tag)
end)
pcall(roblox.implementMethod, "Instance", "HasTag", function(inst, tag)
	for _, i in tagged[tag] or {} do
		if i == inst then
			return true
		end
	end
	return false
end)

local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
-- (Lune parts made from a CFrame have no Position to read until it's set.)
local build = Builder.build
Builder.build = function(...)
	local m = build(...)
	if m then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Position = d.CFrame.Position
			end
		end
	end
	return m
end

local ws = game.Workspace
local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = ws

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Size = Vector3.new(2, 2, 1)
hrp.Parent = character
character.Parent = ws
player.Character = character
local cam = ws.CurrentCamera

local function phone(on: boolean)
	cam.ViewportSize = if on then Vector2.new(844, 390) else Vector2.new(1280, 800)
	local uis = game:GetService("UserInputService")
	uis.TouchEnabled = on
	uis.KeyboardEnabled = not on
end

local SPOTS = {
	{ name = "meridian-street", at = Vector3.new(-7406, 25, -7931), look = Vector3.new(-7471, 25, -8014) },
	{ name = "meridian-avenue", at = Vector3.new(-6802, 25, -6802), look = Vector3.new(-7651, 51, -7651) },
	{ name = "highway-in", at = Vector3.new(-6428, 25, -6470), look = Vector3.new(-6802, 21, -6802) },
	{ name = "highvale-street", at = Vector3.new(-5771, 15, -5875), look = Vector3.new(-5784, 15, -5770) },
}

local function stand(s)
	hrp.CFrame = CFrame.new(s.at.X, s.at.Y, s.at.Z)
	hrp.Position = s.at
	local eye = s.at - (s.look - s.at).Unit * 14 + Vector3.new(0, 6, 0)
	cam.CFrame = CFrame.lookAt(eye, s.look)
end

-- The modules, started as init.client does (only the ones that draw the city and round it).
local MODULES = { "FadeIn", "WindowLights", "Horizon", "WorldLife", "CityLife", "Farmland", "Facades", "LandCatch", "Metro", "Interiors", "Lifts", "CityProps", "Raceway", "PlaceSounds", "InsidePeople" }
phone(process.env.PHONE == "1")
stand(SPOTS[1])
for _, name in MODULES do
	local m = Client:FindFirstChild(name)
	if not m then
		print("no module", name)
		continue
	end
	Emu.frameTag = name
	local ok, err = pcall(function()
		local mod = emu.require(m)
		if name == "Horizon" then
			-- (Only its city: the rest waits on the server's meshes and the town.)
			local f = Instance.new("Folder")
			f.Name = "HorizonCity"
			f.Parent = ws
			local tick = mod.city(Vector3.zero, f, true)
			table.insert(conns, { tag = "Horizon.city", on = true, fn = function(dt)
				clock += 0
				tick(clock % 1000)
			end })
		elseif name == "WorldLife" then
			local roads = mod.attach(world)
			table.insert(conns, { tag = "WorldLife", on = true, fn = function(dt)
				roads(dt, cam.CFrame.Position, nil, false)
			end })
		elseif name == "CityLife" then
			local city = mod.attach()
			table.insert(conns, { tag = "CityLife", on = true, fn = function(dt)
				city(dt, cam.CFrame.Position, clock)
			end })
		elseif mod.start then
			mod.start()
		end
	end)
	if not ok then
		print("start failed", name, err)
	end
end
Emu.frameTag = "?"
-- Tags set with Lune's own AddTag never reached the stubbed signals: hand them over now.
for _, d in ws:GetDescendants() do
	if d:IsA("BasePart") then
		d.Position = d.CFrame.Position
	end
	local ok, has = pcall(function()
		return d:HasTag("Facade")
	end)
	if ok and has then
		local sig = tagSignals["addFacade"]
		for _, fn in (sig and sig.fns) or {} do
			fn(d)
		end
	end
end

local function count(root)
	local r = { parts = 0, lights = 0, guis = 0, textures = 0, sounds = 0, shadow = 0 }
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			r.parts += 1
			if d.CastShadow then
				r.shadow += 1
			end
		elseif d:IsA("Light") then
			r.lights += 1
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			r.guis += 1
		elseif d:IsA("Texture") or d:IsA("Decal") then
			r.textures += 1
		elseif d:IsA("Sound") then
			r.sounds += 1
		end
	end
	return r
end

-- One lap of the Raceway at race speed (SPEED studs a second, default 140) with every city
-- module running: the most parts each folder held, the most added in one 1/15 s frame, and each
-- module's Lune time (a ranking only).
local R = emu.require(RS.Shared.Raceway)
-- (These frames are 1/15 s, the game's 1/60: PUMP=<seconds> a frame for the queued cells, 4x the game's.)
local CR = emu.require(Client.Raceway)
if CR.PUMP_SECONDS then
	CR.PUMP_SECONDS = tonumber(process.env.PUMP or "0.008")
end
local backlog, bj, bd = 0, 0, 0
local pts = R.outline(1)
local SPEED = tonumber(process.env.SPEED or "140")
local dt = 1 / 15
local path = {}
do
	local acc = 0
	for lap = 1, tonumber(process.env.LAPS or "2") do
		for i = 1, #pts do
			local a, b = pts[i], pts[i % #pts + 1]
			acc += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
			if acc >= SPEED * dt then
				acc = 0
				table.insert(path, { b, pts[(i + 3) % #pts + 1] })
			end
		end
	end
end
local function partsIn(root)
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local most, prev, worst = {}, {}, {}
local mostTotal, worstTotal = 0, 0
for _, c in conns do
	c.t = 0
end
for k, pp in path do
	local at = Vector3.new(pp[1][1], R.FLOOR_Y + 2, pp[1][2])
	local look = Vector3.new(pp[2][1], R.FLOOR_Y + 2, pp[2][2])
	stand({ at = at, look = look })
	clock += dt
	for _, c in conns do
		if c.on then
			local t0 = os.clock()
			local ok, err = xpcall(c.fn, debug.traceback, dt)
			c.t = (c.t or 0) + os.clock() - t0
			if not ok and not c.err then
				c.err = true
				print("frame error", c.tag, err)
			end
		end
	end
	Emu.resumeWaits()
	if CR._backlog and k > #path / 2 then
		local all, j, dy = CR._backlog()
		backlog = math.max(backlog, all)
		bj = math.max(bj, j or 0)
		bd = math.max(bd, dy or 0)
		if process.env.TRACE then print("backlog", k, j, dy) end
	end
	-- DUMP=<prefix> DUMP_AT=<frame,frame>: the scene round the camera at those frames, for
	-- tools/emulate/render.mjs (<prefix>-<frame>.json and -cam.json).
	if process.env.DUMP and table.find(string.split(process.env.DUMP_AT or "", ","), tostring(k)) then
		local Gui = require("../emulate/gui")
		local serde = require("@lune/serde")
		local fs = require("@lune/fs")
		local out = {}
		local eye = cam.CFrame.Position
		for _, top in ws:GetChildren() do
			if top.Name == "Player1" or top:IsA("Camera") or top.Name == "World" then
				continue
			end
			for _, d in top:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 then
					local q = d.CFrame.Position
					local r = if top.Name == "HorizonCity" then 3000 else 900
					if Vector3.new(q.X - eye.X, 0, q.Z - eye.Z).Magnitude < r then
						local ok, row = pcall(Gui.partOf, d)
						if ok then
							table.insert(out, row)
						end
					end
				end
			end
		end
		fs.writeFile(`{process.env.DUMP}-{k}.json`, serde.encode("json", { parts = out }))
		fs.writeFile(`{process.env.DUMP}-{k}-cam.json`, serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, far = 6000 }))
		print(`dumped frame {k}: {#out} parts`)
	end
	if k % 3 == 0 or k == #path then
		local total, added = 0, 0
		for _, top in ws:GetChildren() do
			if top.Name == "World" or top.Name == "Player1" or top:IsA("Camera") then
				continue
			end
			local n = partsIn(top)
			total += n
			most[top.Name] = math.max(most[top.Name] or 0, n)
			local d = n - (prev[top.Name] or n)
			worst[top.Name] = math.max(worst[top.Name] or 0, d)
			if d > 0 then
				added += d
			end
			prev[top.Name] = n
		end
		mostTotal = math.max(mostTotal, total)
		worstTotal = math.max(worstTotal, added)
	end
end
print(string.format("== raceway lap x%d at %d studs/s (%s): %d frames, most parts %d, most added in 3 frames %d", tonumber(process.env.LAPS or "2"), SPEED, if process.env.PHONE == "1" then "phone" else "pc", #path, mostTotal, worstTotal))
print("   most cells waiting to be built or taken down (last lap)", backlog, "building", bj, "going", bd)
local rows = {}
for name, n in most do
	table.insert(rows, { name, n })
end
table.sort(rows, function(a, b)
	return a[2] > b[2]
end)
for _, r in rows do
	if r[2] > 0 then
		print(string.format("   %-16s most %6d  most added in 3 frames %5d", r[1], r[2], worst[r[1]] or 0))
	end
end
local times = {}
for _, c in conns do
	times[c.tag] = (times[c.tag] or 0) + (c.t or 0)
end
for tag, t in times do
	if t > 0.05 then
		print(string.format("   lune %-14s %.1f s", tag, t))
	end
end
