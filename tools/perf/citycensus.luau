--!nocheck
-- What the client builds round a few Meridian / Highvale spots, on a PC and on a phone: runs the
-- city's client modules in the emulator (tools/emulate/roblox.luau) with their per-frame
-- callbacks fired, then counts parts, lights, 3D guis, textures and sounds per top-level folder,
-- and the Lune time each module's frame callbacks took (a ranking only: Lune is far slower than
-- Roblox). Real frame rates need Studio (tools/perf/citymeasure.luau).
--
--   rojo build -o build/place.rbxl && lune run tools/perf/citycensus.luau build/place.rbxl [seconds] [spot]
--
-- HEAP=1 also prints the Lua heap (MB, after churning garbage so the collector catches up) once
-- the modules are started and at each spot: what the city's scripts keep in memory. (2026-12-18:
-- client/Farmland held every Meridian piece, ~220 MB; real clients showed ~440 MB LuaHeap.)
--
-- EXTRA=Arena,HomeRings,... starts more client modules (HEAP=1 then prints the heap after each
-- start). BREAK=<folder> also lists that folder's children by parts (e.g. BREAK=Arena).
local process = require("@lune/process")
local Emu = require("../emulate/roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, Vector2, CFrame = roblox.Instance, roblox.Vector3, roblox.Vector2, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local SECONDS = tonumber(process.args[2] or "12")
local ONLY = process.args[3]

local conns = Emu.frames
Emu.onBind = function(_, _name, _prio, fn)
	table.insert(conns, { tag = Emu.frameTag, fn = fn, on = true })
end
Emu.onUnbind = function() end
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

-- SPOT="x,y,z,lookX,lookY,lookZ": one spot of your own (named "custom").
if process.env.SPOT then
	local n = {}
	for v in string.gmatch(process.env.SPOT, "[^,]+") do
		table.insert(n, tonumber(v))
	end
	table.insert(SPOTS, 1, { name = "custom", at = Vector3.new(n[1], n[2], n[3]), look = Vector3.new(n[4], n[5], n[6]) })
end

local function stand(s)
	hrp.CFrame = CFrame.new(s.at.X, s.at.Y, s.at.Z)
	hrp.Position = s.at
	local eye = s.at - (s.look - s.at).Unit * 14 + Vector3.new(0, 6, 0)
	cam.CFrame = CFrame.lookAt(eye, s.look)
end

-- The modules, started as init.client does (only the ones that draw the city and round it).
local function heapMb(): number
	local least = math.huge
	for _ = 1, 10 do
		for i = 1, 1000000 do
			local _t = { i, i, i, i }
		end
		least = math.min(least, collectgarbage("count"))
	end
	return math.floor(least / 1024 * 10) / 10
end

local MODULES = { "FadeIn", "WindowLights", "Horizon", "WorldLife", "CityLife", "Farmland", "Facades", "LandCatch", "Metro", "Interiors", "Lifts", "CityProps", "Raceway", "PlaceSounds", "InsidePeople" }
-- EXTRA=Name,Name: more client modules to start (the secret areas, homes, ...).
for name in string.gmatch(process.env.EXTRA or "", "[^,]+") do
	table.insert(MODULES, name)
end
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
	if process.env.HEAP == "1" then
		-- (Let its start-up tasks run first: most build their lists in a task.)
		for _ = 1, 3 do
			Emu.resumeWaits()
		end
		print(`HEAP after {name}: {heapMb()} MB`)
	end
end
Emu.frameTag = "?"
if process.env.HEAP == "1" then
	print(`HEAP modules started: {heapMb()} MB`)
end
-- Tags set with Lune's own AddTag never reached the stubbed signals: hand them over now (and
-- again as the run goes on, for towers built since, client/Farmland's up close).
local handed = {}
local function handOver()
	for _, d in ws:GetDescendants() do
		if handed[d] then
			continue
		end
		if d:IsA("BasePart") then
			d.Position = d.CFrame.Position
		end
		local ok, has = pcall(function()
			return d:HasTag("Facade")
		end)
		if ok and has and not d:GetAttribute("CensusHanded") then
			d:SetAttribute("CensusHanded", true)
			local sig = tagSignals["addFacade"]
			for _, fn in (sig and sig.fns) or {} do
				fn(d)
			end
		end
	end
end
handOver()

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

local dt = 1 / 15
for _, s in SPOTS do
	if ONLY and s.name ~= ONLY then
		continue
	end
	stand(s)
	for _, c in conns do
		c.t = 0
	end
	local steps = math.floor(SECONDS / dt)
	for k = 1, steps do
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
		if k % 15 == 0 then
			handOver()
		end
	end
	local rows, total = {}, { parts = 0, lights = 0, guis = 0, textures = 0, sounds = 0, shadow = 0 }
	for _, top in ws:GetChildren() do
		if top.Name == "World" or top.Name == "Player1" or top:IsA("Camera") then
			continue
		end
		local r = count(top)
		if r.parts + r.lights + r.guis + r.sounds > 0 then
			table.insert(rows, { top.Name, r })
			for k, v in r do
				total[k] += v
			end
		end
	end
	table.sort(rows, function(a, b)
		return a[2].parts > b[2].parts
	end)
	if process.env.HEAP == "1" then
		print(`HEAP {s.name}: {heapMb()} MB`)
	end
	print(string.format("== %s (%s) parts %d lights %d guis %d textures %d sounds %d shadow %d", s.name, if process.env.PHONE == "1" then "phone" else "pc", total.parts, total.lights, total.guis, total.textures, total.sounds, total.shadow))
	for _, row in rows do
		local r = row[2]
		print(string.format("   %-16s %6d parts %4d lights %4d guis %5d tex %3d snd", row[1], r.parts, r.lights, r.guis, r.textures, r.sounds))
	end
	-- BREAK=<folder>: that folder's own children too, biggest first.
	local split = process.env.BREAK and ws:FindFirstChild(process.env.BREAK)
	if split then
		local kids = {}
		for _, k in split:GetChildren() do
			table.insert(kids, { k.Name, count(k).parts + (if k:IsA("BasePart") then 1 else 0) })
		end
		table.sort(kids, function(a, b)
			return a[2] > b[2]
		end)
		for i = 1, math.min(#kids, 25) do
			print(string.format("      %-24s %6d parts", kids[i][1], kids[i][2]))
		end
	end
	-- DUMP=<file>: the scene round the camera for tools/emulate/render.mjs (towers far off too).
	if process.env.DUMP then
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
					local r = if top.Name == "HorizonCity" then 3000 else 700
					if Vector3.new(q.X - eye.X, 0, q.Z - eye.Z).Magnitude < r or d.Size.X > 400 or d.Size.Z > 400 then
						local ok, row = pcall(Gui.partOf, d)
						if ok then
							table.insert(out, row)
						end
					end
				end
			end
		end
		fs.writeFile(process.env.DUMP, serde.encode("json", { parts = out }))
		print(`   dumped {#out} parts; camera {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { s.look.X, s.look.Y, s.look.Z }, fov = 70, far = 6000 })}`)
	end
	-- Farmland's parts by level of detail (its models are named Near / Mid / Fine).
	local farm = ws:FindFirstChild("Farmland")
	if farm then
		local lods, guis = {}, {}
		for _, m in farm:GetChildren() do
			local n, g = 0, 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				elseif d:IsA("SurfaceGui") then
					g += 1
				end
			end
			lods[m.Name] = (lods[m.Name] or 0) + n
			guis[m.Name] = (guis[m.Name] or 0) + g
		end
		local line = {}
		for k, v in lods do
			table.insert(line, `{k} {v} ({guis[k]} guis)`)
		end
		print("   farmland lods: " .. table.concat(line, ", "))
	end
	-- The Raceway's parts by tier (its models are named "cell/tier").
	local race = ws:FindFirstChild("Raceway")
	if race then
		local tiers = {}
		for _, m in race:GetChildren() do
			local tier = string.match(m.Name, "/([%a]+)") or m.Name
			local n = 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			tiers[tier] = (tiers[tier] or 0) + n
		end
		local line = {}
		for k, v in tiers do
			table.insert(line, `{k} {v}`)
		end
		print("   raceway tiers: " .. table.concat(line, ", "))
	end
	local byMod = {}
	for _, c in conns do
		byMod[c.tag] = (byMod[c.tag] or 0) + (c.t or 0)
	end
	local list = {}
	for k, v in byMod do
		table.insert(list, { k, v })
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	local line = {}
	for i = 1, math.min(8, #list) do
		table.insert(line, string.format("%s %.0fms", list[i][1], list[i][2] * 1000 / steps))
	end
	print("   lune ms/frame: " .. table.concat(line, ", "))
end
