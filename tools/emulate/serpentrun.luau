--!nocheck
-- The Temple of the Stone Serpent played through on the client (client/Serpent, client/SerpentTraps),
-- with the real rules and server/Serpent answering: the vines, the slide, then every room with its traps
-- set off and its puzzle done. Frames are stepped by hand. Any error in them is printed; `shot` steps
-- write the parts for render.mjs:
--   lune run tools/emulate/serpentrun.luau build/place.rbxl [first room] [last room]
--   node tools/emulate/render.mjs <web> build/serpentrun-<name>.json out.png
local UID = 7
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local clockAt = 1000
_G.serverTimeNow = function()
	return clockAt
end
local prompts = {}
pcall(roblox.implementProperty, "ProximityPrompt", "Triggered", function(p)
	return {
		Connect = function(_, fn)
			table.insert(prompts, { p = p, fn = fn })
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementMethod, "Workspace", "Raycast", function(_, from)
	return { Position = from, Normal = Vector3.yAxis, Instance = nil, Distance = 3 }
end)
local asked, answers, jumps = {}, {}, {}
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function(_, action, a)
	table.insert(asked, { action, a })
end)
pcall(roblox.implementProperty, "RemoteEvent", "OnClientEvent", function(self)
	return {
		Connect = function(_, fn)
			if self.Name == "Serpent" then
				table.insert(answers, fn)
			end
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementProperty, "UserInputService", "JumpRequest", function()
	return {
		Connect = function(_, fn)
			table.insert(jumps, fn)
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
local swimming = false
pcall(roblox.implementMethod, "Humanoid", "GetState", function()
	return if swimming then roblox.Enum.HumanoidStateType.Swimming else roblox.Enum.HumanoidStateType.Running
end)
for _, p in { "AssemblyLinearVelocity", "AssemblyAngularVelocity" } do
	local v = Vector3.zero
	pcall(roblox.implementProperty, "BasePart", p, function()
		return v
	end, function(_, n)
		v = n
	end)
end
pcall(roblox.implementProperty, "Humanoid", "SeatPart", function()
	return nil
end)
pcall(roblox.implementProperty, "Tween", "Completed", function()
	return { Connect = function(_, fn) fn() end }
end)

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
pcall(function()
	Emu.fakeMeshPacks(emu)
	emu.require(RS.Shared.Models.Builder).loadMeshes(1)
end)

local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
local ev = Instance.new("RemoteEvent")
ev.Name = "Serpent"
ev.Parent = remotes
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
local player = Instance.new("Player")
local pg = Instance.new("PlayerGui")
pg.Parent = player
game:GetService("Players").LocalPlayer = player
player.UserId = UID
player.Parent = game:GetService("Players")
local character = Instance.new("Model")
character.Name = "Player1"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Transparency = 1
root.Anchored = false
root.Parent = character
character.PrimaryPart = root
local hum = Instance.new("Humanoid")
hum.MaxHealth, hum.Health, hum.HipHeight = 100, 100, 2
hum.Parent = character
character.Parent = game.Workspace
player.Character = character
Emu.players = { player }
local ui = Instance.new("ScreenGui")
ui.Name = "Cartopia"
local uroot = Instance.new("Frame")
uroot.Name = "Root"
uroot.AbsolutePosition, uroot.AbsoluteSize = roblox.Vector2.new(0, 0), roblox.Vector2.new(1280, 800)
uroot.Parent = ui
ui.Parent = pg
player:SetAttribute("InLostValley", true)

emu.require(RS.Shared.LostValley).OPEN = true
local Rules = emu.require(RS.Shared.Serpent)
local Rooms = emu.require(RS.Shared.SerpentRooms)
local Places = emu.require(RS.Shared.ValleyPlaces)
local Temple = emu.require(RS.Shared.ValleyTemple)
local Valley = emu.require(RS.Shared.LostValley)
local saved = {}
local server = emu.require(game:GetService("ServerScriptService").Server.Serpent).new({
	sideQuests = {
		state = { [UID] = saved },
		loaded = { [UID] = true },
		mark = function(_, _, key, v)
			saved[key] = v
		end,
	},
})
local FROM = tonumber(process.args[2]) or 1
local TO = tonumber(process.args[3]) or #Rules.ROOMS
for i = 1, FROM - 1 do
	saved[Rules.key(Rules.ROOMS[i].id)] = 1
end
player:SetAttribute("Serpent", Rules.encode(server:state(UID)))
local log = {}
local fails = 0
-- (The emulator keeps a model's pivot apart from its root part's place: brought together again.)
local function sync(want)
	want = want or root.CFrame
	character:PivotTo(want)
	root.CFrame = want
	root.Position = want.Position
end
local function step(seconds, dt)
	dt = dt or 0.1
	for _ = 1, math.ceil(seconds / dt) do
		clockAt += dt
		Emu.resumeWaits()
		root.Position = root.CFrame.Position -- (Lune keeps the two apart.)
		do
			local p = root.CFrame.Position
			server:seen(UID, p.X, p.Y, p.Z, clockAt)
		end
		while #asked > 0 do
			local q = table.remove(asked, 1)
			local p = root.Position
			local got = server:act(UID, q[1], q[2], p.X, p.Y, p.Z, clockAt)
			log[#log + 1] = `{q[1]} {q[2]} = {got}`
			player:SetAttribute("Serpent", Rules.encode(server:state(UID)))
			if got ~= nil then
				for _, f in answers do
					f(q[1], q[2], got)
				end
			end
		end
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, dt)
				sync()
				if not ok then
					fails += 1
					if fails < 4 then
						print("ERROR", err)
					end
				end
			end
		end
	end
end
local function put(x, y, z)
	sync(CFrame.new(x, y, z))
end
local function count()
	local n = 0
	for _, d in game.Workspace:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local function shot(name, eye, look)
	local parts, lights = {}, {}
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and (p.CFrame.Position - eye).Magnitude < 260 then
			table.insert(parts, Gui.partOf(p))
		elseif p:IsA("PointLight") and p.Enabled and p.Parent:IsA("BasePart") and (p.Parent.CFrame.Position - eye).Magnitude < 200 then
			local at = p.Parent.CFrame.Position
			table.insert(lights, { kind = "PointLight", at = { at.X, at.Y, at.Z }, color = p.Color:ToHex(), range = p.Range, brightness = p.Brightness * 0.3 })
		end
	end
	fs.writeFile(`build/serpentrun-{name}.json`, serde.encode("json", { parts = parts, lights = lights, night = { sun = 0.05, ambient = 0.5 }, camera = { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, near = 0.5 } }))
end
local function press(name, near)
	for i = #prompts, 1, -1 do
		local q = prompts[i]
		if q.p.Parent and q.p:FindFirstAncestorOfClass("Workspace") and q.p.ActionText == name and q.p.Enabled and (not near or (q.p.Parent.CFrame.Position - near).Magnitude < 4) then
			q.fn(player)
			return true
		end
	end
	print("NO PROMPT", name, near)
	return false
end
local function at(id, u, y, v)
	local p = Rooms.at(id, u, y, v)
	return Vector3.new(p.x, p.y, p.z)
end
local function walk(id, u, y, v)
	local p = at(id, u, y + 3, v)
	put(p.X, p.Y, p.Z)
end
local function here()
	local p = root.CFrame.Position
	return Rooms.where(p.X, p.Y, p.Z)
end
local function into()
	local p = root.CFrame.Position
	return Rooms.into(here() or "walls", p.X, p.Y, p.Z)
end
local bad = 0
local function check(ok, what)
	if not ok then
		bad += 1
	end
	print(if ok then "ok  " else "FAIL", what, if ok then "" else `at {root.CFrame.Position} in {here()}, last {log[#log]}`)
end

local Client_ = emu.require(Client.Serpent)
local S1 = Places.STONES[1]
put(S1.x, S1.y + 3, S1.z)
Client_.start()
step(1.5)
print("parts outside", count())
if FROM == 1 then
	-- The vines: each ridden and jumped from; then one let go too soon.
	for k, q in Places.STONES do
		press("Grab the vine", Vector3.new(q.x, q.y + 3.4, q.z))
		local far, t = false, 0
		while t < 12 and not far do
			step(0.05, 0.05)
			t += 0.05
			local ahead = root.CFrame.Position - Vector3.new(Places.SWINGS[k].x, 0, Places.SWINGS[k].z)
			local yaw = Places.SWINGS[k].yaw
			far = ahead.X * math.sin(yaw) + ahead.Z * math.cos(yaw) > 13
		end
		if k == 2 then
			local p = root.CFrame.Position
			shot("vine", p + Vector3.new(26, 6, -20), p + Vector3.new(0, 2, 4))
		end
		for _, f in jumps do
			f()
		end
		step(1, 0.05)
		local to = Places.SWINGS[k].to
		check((root.CFrame.Position - Vector3.new(to.x, to.y + 3, to.z)).Magnitude < 4, `vine {k} lands on the next stone`)
	end
	local x, z = Valley.fromTemple(0, 112)
	put(x, Temple.STAIR.y0 + (Temple.STAIR.y1 - Temple.STAIR.y0) * (Temple.STAIR.v0 - 112) / (Temple.STAIR.v0 - Temple.STAIR.v1) + 4, z)
	step(7, 0.05)
	local B = Places.BEACH_LAND
	check((root.CFrame.Position - Vector3.new(B.x, B.y + 3, B.z)).Magnitude < 6, "the stair slides you to the beach")
	put(-6512, 8, 6800)
	swimming = true
	step(3)
	swimming = false
	check((root.CFrame.Position - Vector3.new(B.x, B.y + 3, B.z)).Magnitude < 6, "the river washes you up there too")
end
local L = Places.MOUTH_LAND
put(L.x, L.y + 3, L.z)
step(1)
press("Step inside")
step(5)
check(here() == Rules.ROOMS[FROM].id, `into room {FROM}`)
print("parts", count())

if FROM <= 1 then
	-- Standing under a slab as it strikes: put back at the start.
	walk("walls", -10, 0, Rooms.SLABS[1])
	step(8, 0.05)
	local _, _, v = into()
	check(math.abs(v - 8) < 2, "a slab knocks you back")
	shot("walls", at("walls", 0, 8, 8), at("walls", 0, 6, 60))
	walk("walls", 0, 0, Rooms.WALL_CHECK)
	step(0.5)
	walk("walls", 10, 0, Rooms.SLABS[4])
	step(8, 0.05)
	_, _, v = into()
	check(math.abs(v - Rooms.WALL_CHECK) < 2, "and to the checkpoint past half way")
	walk("walls", 0, 0, Rooms.OUT.walls.v - 10)
	step(4)
	check(saved["serpent.walls"] == 1, "the walls are done")
	walk("walls", 0, 0, Rooms.OUT.walls.v - 3)
	step(5)
	check(here() == "idol", "through the door to the idol")
end
if FROM <= 2 and TO >= 2 then
	print("parts", count())
	walk("idol", 0, 0, 18)
	step(1)
	shot("idol", at("idol", 0, 9, 6), at("idol", 0, 8, 60))
	local heavy = Rules.heavy(UID, 0)
	local wrong = heavy % 9 + 1
	press("Pick up", at("idol", Rooms.STANDS[wrong].u, 5.4, Rooms.STANDS[wrong].v))
	walk("idol", 0, 3.6, 57)
	step(1)
	press("Swap your stone for it")
	step(0.3, 0.05)
	shot("darts", at("idol", 0, 14, 6), at("idol", 0, 6, 50))
	step(4)
	local _, _, v = into()
	check(math.abs(v - 8) < 2 and not saved["serpent.idol"], "the wrong stone: darts, back to the door")
	heavy = Rules.heavy(UID, 1)
	local st = Rooms.STANDS[heavy]
	check(press("Pick up", at("idol", st.u, 5.4, st.v)), "a stone can be picked up again")
	walk("idol", 0, 3.6, 57)
	step(1)
	press("Swap your stone for it")
	step(5)
	check(saved["serpent.idol"] == 1, "the right stone opens the way")
	walk("idol", 0, 0, Rooms.OUT.idol.v - 3)
	step(6)
	check(here() == "boulder", "on to the boulder run")
end
if FROM <= 3 and TO >= 3 then
	print("parts", count())
	shot("mural", at("boulder", 6, 7, 27), at("boulder", -10, 8, 27))
	local forks = Rules.forks(UID, 0)
	-- run(wrongAt): runs at 18 a second, taking the wrong branch at that fork.
	local function run(wrongAt)
		local v = 40
		local closest = math.huge
		walk("boulder", 0, 0, v)
		step(0.2)
		while v < Rooms.OUT.boulder.v - 8 do
			local k, d = Rooms.forkOf(v)
			local s = if k then forks[k].safe * (if k == wrongAt then -1 else 1) else 1
			local stop = k == wrongAt and k ~= nil and d > Rooms.PLUG - 5
			if not stop then
				local bend = Rooms.runU(v + 1, s) - Rooms.runU(v, s)
				v += 16 * 0.05 / math.sqrt(1 + bend * bend)
			end
			walk("boulder", Rooms.runU(v, s), Rooms.runY(v), v)
			step(0.05, 0.05)
			local _, _, now = into()
			if math.abs(now - v) > 5 then
				return false, v
			end
			if not wrongAt and k == 2 and d > 30 and d < 30.9 then
				local p = root.CFrame.Position
				shot("run", p + Vector3.new(0, 5, 14), p + Vector3.new(0, 1, -20))
			end
		end
		return true, v
	end
	local got, v = run(2)
	check(not got and Rooms.forkOf(v) == 2, "a wrong branch ends under the boulder")
	step(3)
	got, v = run(nil)
	check(got, `just walking keeps ahead of it (to {math.floor(v)})`)
	step(3)
	check(saved["serpent.boulder"] == 1, "the run is done")
	walk("boulder", 0, Rooms.OUT.boulder.y, Rooms.OUT.boulder.v - 3)
	step(6)
	check(here() == "cisterns", "on to the cisterns")
end
if FROM <= 4 and TO >= 4 then
	print("parts", count())
	step(1)
	local slot = {}
	for k, which in Rules.places(UID) do
		local u, v = Rooms.tankAt(k)
		slot[which] = at("cisterns", u, 4, v - 9)
	end
	local function pour(a, b)
		press("Pour from this one", slot[a])
		press("Pour into this one", slot[b])
		step(1.6)
	end
	pour(1, 2)
	pour(2, 3)
	shot("cisterns", at("cisterns", 0, 9, 4), at("cisterns", 0, 12, 60))
	for _, m in { { 3, 1 }, { 2, 3 }, { 1, 2 }, { 2, 3 }, { 3, 1 } } do
		pour(m[1], m[2])
	end
	check(saved["serpent.cisterns"] == 1, "four and four")
	step(5)
	shot("flood", at("cisterns", -20, 44, 10), at("cisterns", 0, 24, 46))
	step(9)
	local _, y, v = into()
	check(y > Rooms.SHAFT.ledge and v > 45, `the flood lifts you to the ledge ({math.floor(y)}, {math.floor(v)})`)
	walk("cisterns", 0, Rooms.SHAFT.ledge, Rooms.OUT.cisterns.v - 3)
	step(6)
	print("then", here() or "outside")
end
for _, l in log do
	print("   ", l)
end
print(if bad == 0 and fails == 0 then "ALL GOOD" else `{bad} failed, {fails} errors`)
