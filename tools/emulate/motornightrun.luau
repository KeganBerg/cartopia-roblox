--!nocheck
-- Night at the Velora Motor Museum played through on the client (client/MotorNight and its stops), with
-- the real rules and server/MotorNight answering: closing time, the four halls, a wrong car and the right
-- one, the Sunrise Run. Frames are stepped by hand. Any error in them is printed; `shot` steps write the
-- parts for render.mjs:
--   lune run tools/emulate/motornightrun.luau build/place.rbxl [shots only: close|lights|engine|...]
--   node tools/emulate/render.mjs <web> build/motornight-<name>.json out.png
-- (The museum's meshes and the people's: see tools/emulate/motormuseumrun.luau.)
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
for _, n in { "PromptButtonHoldBegan", "PromptButtonHoldEnded" } do
	pcall(roblox.implementProperty, "ProximityPrompt", n, function()
		return { Connect = function() end }
	end)
end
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
			if self.Name == "MotorNight" then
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
-- (A tweened number jumps to its end as the tween does.)
local changed = {}
pcall(roblox.implementProperty, "NumberValue", "Changed", function()
	return { Connect = function(_, fn)
		table.insert(changed, fn)
	end }
end)
local Emu = require("./roblox")
local Gui = require("./gui")
Emu.tweened = function()
	for _, f in changed do
		f(1)
	end
	changed = {}
end
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
Emu.fakeMeshPacks(emu)
Emu.clock = function()
	return clockAt
end
-- The museum's own meshes, as the game's packs bring them.
local Builder = emu.require(RS.Shared.Models.Builder)
local sizes = {}
for name, list in emu.require(RS.Shared.MotorShapes) do
	for _, m in list do
		sizes[`motor:{name}:{m[1]}:{m[2]}`] = Vector3.new(m[6], m[7], m[8])
	end
end
local has, complete, make = Builder.has, Builder.complete, Builder.build
Builder.has = function(id)
	return sizes[id] ~= nil or has(id)
end
Builder.complete = function(id)
	return sizes[id] ~= nil or complete(id)
end
Builder.build = function(id, ...)
	if not sizes[id] then
		return make(id, ...)
	end
	local model, part = Instance.new("Model"), Instance.new("MeshPart")
	part.Size = sizes[id]
	part:SetAttribute("Mesh", id)
	part.Parent = model
	return model
end
emu.require(Client.AvatarMeshes).preview = not has("avatar:hHead")

local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
local ev = Instance.new("RemoteEvent")
ev.Name = "MotorNight"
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
pcall(function()
	hum.MoveDirection, hum.Jump, hum.Sit = Vector3.zero, false, false
end)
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

-- (What's on their screen, for the Bumps: a straight projection.)
pcall(roblox.implementMethod, "Camera", "WorldToViewportPoint", function(cam, at)
	local p = cam.CFrame:PointToObjectSpace(at)
	local k = 400 / math.tan(math.rad(35))
	return Vector3.new(640 + p.X / math.max(0.01, -p.Z) * k, 400 - p.Y / math.max(0.01, -p.Z) * k, -p.Z), p.Z < 0
end)
local world = game.Workspace:FindFirstChild("World") or Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
game.Workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1280, 800)

local M = emu.require(RS.Shared.MotorMuseum)
M.NIGHT_OPEN = true
local Night = emu.require(RS.Shared.MotorNight)
local Ring = emu.require(RS.Shared.MotorRing)
local Halls = emu.require(RS.Shared.MotorHalls)
local dark, soon = false, 30
local gameClock = emu.require(RS.Shared.Game.clock)
gameClock.isNight = function()
	return dark
end
gameClock.msUntilNight = function()
	return soon * 1000
end
local said = {}
local Talk = emu.require(Client.StoryTalk)
Talk.play = function(lines, done)
	for _, l in lines do
		table.insert(said, `{l.who}: {l.line}`)
		print("   ", `{l.who}: {l.line}`)
	end
	if done then
		done()
	end
end
local Sand = emu.require(Client.SandKit)
Sand.toast = function(text)
	print("    (toast)", text)
end
local saved = {}
local server = emu.require(game:GetService("ServerScriptService").Server.MotorNight).new({
	random = function()
		return 1
	end,
	sideQuests = {
		state = { [UID] = saved },
		loaded = { [UID] = true },
		mark = function(_, _, key, v)
			saved[key] = v
		end,
	},
})
local function show()
	player:SetAttribute("MotorNight", Night.encode(server:state(UID)))
	player:SetAttribute("InMotorNight", if server.inside[UID] then true else nil)
end
show()
local today = M.today(os.time())
local log, fails, bad = {}, 0, 0
local function sync(want)
	want = want or root.CFrame
	character:PivotTo(want)
	root.CFrame = want
	root.Position = want.Position
end
local cam = nil -- where the camera is, if not at their eyes
local function answer(...)
	for _, f in answers do
		f(...)
	end
end
local function step(seconds, dt)
	dt = dt or 0.1
	for _ = 1, math.ceil(seconds / dt) do
		clockAt += dt
		Emu.resumeWaits()
		root.Position = root.CFrame.Position
		game.Workspace.CurrentCamera.CFrame = cam or root.CFrame
		local p = root.Position
		local over = server:drive(UID, p.X, p.Z, player:GetAttribute("Driving") == true, clockAt)
		if over then
			log[#log + 1] = `drive = {over}`
			show()
			answer("sunrise", "", over)
		end
		while #asked > 0 do
			local q = table.remove(asked, 1)
			p = root.Position
			local got = server:act(UID, q[1], q[2] or "", p.X, p.Y, p.Z, clockAt, { night = dark, soon = soon, day = today })
			if got == "go" and q[1] == "sunrise" then
				server:begin(UID, clockAt)
			end
			log[#log + 1] = `{q[1]} {q[2]} = {got}`
			show()
			if got ~= nil then
				answer(q[1], q[2], got, if got == "wrong" and q[1] == "pick" then Night.FREEZE else nil)
			end
		end
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, dt)
				sync()
				if not ok then
					fails += 1
					if fails < 6 then
						print("ERROR", err)
					end
				end
			end
		end
	end
end
-- Block (a, y over the halls' floor, l) in the world.
local function at(a, y, l)
	local x, z = M.toWorld(a, l)
	return Vector3.new(x, M.worldY(M.F + y), z)
end
local function stand(a, y, l, da, dl)
	local p = at(a, y + 3, l)
	sync(Emu.lookAt(p, p + (at(a + (da or 0), 0, l + (dl or 1)) - at(a, 0, l))))
end
local function check(ok, what)
	if not ok then
		bad += 1
	end
	print(if ok then "ok  " else "FAIL", what, if ok then "" else `last: {log[#log]}`)
end
local function press(name, near, reach)
	for i = #prompts, 1, -1 do
		local q = prompts[i]
		if q.p.Parent and q.p:FindFirstAncestorOfClass("Workspace") and q.p.ActionText == name and q.p.Enabled and (q.p.Parent.CFrame.Position - near).Magnitude < (reach or 6) then
			q.fn(player)
			return true
		end
	end
	print("NO PROMPT", name)
	return false
end
local SHOTS = process.env.SHOTS
-- eye and look: in the block.
local function shot(name, e, l, fov)
	if SHOTS and not string.find("," .. SHOTS .. ",", "," .. name .. ",", 1, true) then
		return
	end
	local eye, look, o = at(e[1], e[2], e[3]), at(l[1], l[2], l[3]), at(0, 0, 0)
	cam = Emu.lookAt(eye, look)
	step(0.1, 0.02)
	cam = nil
	local parts, lights = {}, {}
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") and (p.Transparency < 1 or p:FindFirstChildOfClass("SurfaceGui")) then
			local q = Gui.partOf(p)
			q.cf[1] -= o.X
			q.cf[2] -= o.Y
			q.cf[3] -= o.Z
			table.insert(parts, q)
		elseif p:IsA("PointLight") and p.Enabled and p.Parent:IsA("BasePart") and (p.Parent.CFrame.Position - look).Magnitude < 70 then
			local q = p.Parent.CFrame.Position - o
			table.insert(lights, { kind = "PointLight", at = { q.X, q.Y, q.Z }, color = p.Color:ToHex(), range = p.Range, brightness = p.Brightness * 0.6 })
		end
	end
	eye -= o
	look -= o
	local ambient = if name == "sunrise" then "d9b9b0" else "a296d2"
	fs.writeFile(`build/motornight-{name}.json`, serde.encode("json", { parts = parts, lights = table.move(lights, 1, math.min(#lights, 6), 1, {}), room = { ambient = ambient, strength = if name == "sunrise" then 1.5 else 1.05 }, camera = { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = fov or 65, near = 0.5 } }))
	print("shot", name, #parts, "parts")
end

emu.require(Client.InsidePeople).start()
emu.require(Client.MotorMuseum).start()
emu.require(Client.MotorNight).start()
stand(20, 0, 92)
step(4)

-- 1. Closing Time.
check(string.find(said[1] or "", "Closing time") ~= nil, "Marge asks everyone out")
stand(46, 0, 86)
step(0.5)
check(press("Hide", at(46, 2.6, 83)), "behind the sofa")
step(2)
dark, soon = true, 1200
step(6)
shot("closing", { 30, 6, 100 }, { -30, 4, 92 }, 75)
do
	local x, z = M.toBlock(game.Workspace:FindFirstChild("TorchLight", true).CFrame.Position.X, game.Workspace:FindFirstChild("TorchLight", true).CFrame.Position.Z)
	shot("marge", { x + 9, 5, z - 9 }, { x, 3.4, z }, 60)
end
for i = 2, 3 do
	local h = Night.HIDES[i]
	hum.Jump = true
	step(0.1)
	hum.Jump = false
	stand(h.a, 0, h.l + 3)
	step(0.1)
	check(press("Hide", at(h.a, 2.6, h.l)), "behind " .. h.name)
	step(8)
end
step(6)
check(saved[Night.CLOSING_KEY] == 1, "Marge has gone home")
step(3)
check(server.inside[UID] == true, "it's night")
shot("rotunda", { 14, 14, 62 }, { 0, 5, 4 }, 80)

local function meet(id)
	local q = Night.MEET[id]
	stand(q.a, 0, q.l + (if id == "lights" then 0 else 2))
	step(0.6)
	local ok = press("Talk", at(q.a, 4, q.l), 3)
	step(0.6)
	return ok and server.goes[UID] ~= nil and server.goes[UID].hall == id
end

-- 2. Hall of Lights.
check(meet("lights"), "the Duchess begins a go")
for round = 1, 3 do
	local mine = { 0, 0, 0 }
	local from = clockAt
	local function wrong(moves)
		local now = Night.shadowAt(UID, round, mine, moves)
		for i = 1, 3 do
			if now[i] ~= 0 then
				return i
			end
		end
		return nil
	end
	if round == 1 then
		shot("lights0", { -58, 14, -14 }, { -114, 13, -16 }, 60)
	end
	local tries = 0
	while tries < 60 do
		tries += 1
		local i = wrong(if round == 3 then math.floor((clockAt - from) / Night.LIGHT_EVERY) else 0)
		if not i then
			break
		end
		local s = Halls.SCULPTURES[i]
		stand(s.a + 6, 0, s.l, -1, 0)
		step(0.2)
		if not press("Turn", at(s.a + 4, 3.4, s.l), 3) then
			break
		end
		mine[i] += 1
	end
	step(1)
	step(1)
end
step(1)
check(saved[Night.key("lights")] == 1, "the car's shadow, three times")
step(2)
shot("lights", { -58, 14, -14 }, { -114, 13, -16 }, 60)

-- 3. Engine Hall.
check(meet("engine"), "Big Six begins a go")
shot("engine", { -30, 14, -53 }, { 0, 30, -84 }, 95)
stand(Night.LANDING.a, Night.LANDING.y, Night.LANDING.l)
step(9)
shot("pistons", { -54, 36, -70 }, { 0, 29, -80 }, 70)
stand(Night.LEDGE.a, Night.LEDGE.y, Night.LEDGE.l)
step(3)
stand(20, 0, -62)
step(3)
check(root.Position.Y > at(0, Night.LEDGE.y, 0).Y, "a fall puts them back on the ledge")
shot("valves", { 52, 42, -58 }, { -20, 42, -72 }, 70)
stand(Night.SPARK.a, Night.HEAD_Y, Night.SPARK.l + 3)
step(3)
check(press("Light", at(Night.SPARK.a, Night.SPARK.y + 2, Night.SPARK.l), 3), "the spark's there to light")
step(2)
check(saved[Night.key("engine")] == 1, "the spark's lit")

-- 4. Crash Lab.
check(meet("crash"), "the Bumps begin a go")
for trip = 1, 3 do
	local b = Night.BOX
	stand(b.a, 0, b.l - 4, 1, -1)
	step(0.5)
	check(press("Take", at(b.a, 3.4, b.l), 3), `fuse {trip}`)
	-- (Along the front wall, looking back over the lab: they stay put.)
	for k = 0, 10 do
		local a, l = b.a + (106 - b.a) * k / 10, 18 - 32 * k / 10
		stand(a, 0, l, -0.2, -1)
		-- (Their camera behind them, all of the lab before it.)
		local da, dl = 82 - a, -14 - l
		local n = math.max(1, math.sqrt(da * da + dl * dl))
		cam = Emu.lookAt(at(a - da / n * 30, 34, l - dl / n * 30), at(82, 0, -14))
		step(0.4)
	end
	cam = nil
	if trip == 2 then
		shot("crash", { 112, 8, 10 }, { 70, 3, -20 }, 75)
	end
	stand(Halls.FUSE_BOARD.a - 5, 0, Halls.FUSE_BOARD.l, 0, -1)
	step(0.3)
	if not press("Put in", at(Halls.FUSE_BOARD.a - 3, 5, Halls.FUSE_BOARD.l), 4) then
		check(false, "the fuse goes in")
	end
	step(5)
end
check(saved[Night.key("crash")] == 1, "all three fuses in")
shot("board", { 92, 8, -4 }, { 114, 8, -14 }, 60)

-- 5. The Ring Gallery: a driver who closes the one ahead of him, then the one behind.
check(meet("chase"), "Pip begins a go")
player:SetAttribute("Driving", true)
local carS = (Ring.near(Halls.PIP.a, Halls.PIP.l + 40))
local function drive(s, off)
	local a, l, da, dl = Ring.at(s, off)
	stand(a, M.P - M.F, l, da, dl)
end
drive(carS, 0)
step(1)
shot("chase", { -131, 9, 22 }, { -131, 4, -30 }, 75)
local Chase = emu.require(Client.MotorChase)
local goes = 0
local SHOW, filmed = { [60] = "pip", [300] = "pip2" }, false
while saved[Night.key("chase")] ~= 1 and goes < 6000 do
	goes += 1
	-- One shutter down, on round to the last stretch before it, and that one once Pip's in there.
	local pip, shut = Chase._look()
	local first = nil
	for k in shut or {} do
		first = first or k
	end
	local drops = { true, true, true, true }
	if first and pip then
		local before = (first - 2) % 4 + 1
		drops = { [before] = Ring.ahead(Ring.SHUTTERS[before], pip.s) < Ring.ahead(Ring.SHUTTERS[before], Ring.SHUTTERS[first]) }
	end
	local off = 0
	for _, q in Ring.PLATES do
		if math.abs(Ring.gap(carS, q.s)) < 25 then
			off = if drops[q.shutter] then q.off else -q.off * 1.3
		end
	end
	if Ring.shutAhead(shut or {}, carS, 1, clockAt) > 14 then
		carS = (carS + 52 * 0.05) % Ring.LEN
	end
	drive(carS, off)
	step(0.05, 0.05)
	if goes % 1200 == 0 then
		print("   chasing", goes * 0.05, "s", saved[Night.key("chase")], server.goes[UID] and server.goes[UID].round)
	end
	if pip and SHOW[goes] then
		local a, l, da, dl = Ring.at(pip.s, 0)
		shot(SHOW[goes], { a - da * 17 * pip.dir + dl * 7, 8, l - dl * 17 * pip.dir - da * 7 }, { a + da * 6 * pip.dir, 2, l + dl * 6 * pip.dir }, 75)
	end
	for k in shut or {} do
		if not filmed and Ring.down(shut, k, clockAt) == 1 then
			filmed = true
			local a, l, da, dl = Ring.at(Ring.SHUTTERS[k] - 34, 0)
			shot("shutter", { a, 9, l }, { a + da * 34, 9, l + dl * 34 }, 80)
		end
	end
end
check(saved[Night.key("chase")] == 1, `Pip's boxed in three times ({math.floor(goes * 0.05)} s)`)
player:SetAttribute("Driving", nil)
step(3)

-- 6. The Rotunda: a wrong one, then the right one.
local function choose(car)
	local slot = table.find(M.arrangement(today), car)
	local s = M.SLOTS[slot]
	local n = math.sqrt(s.da * s.da + s.dl * s.dl)
	local a, l = s.a + s.da / n * (M.PLINTH_R + 3), s.l + s.dl / n * (M.PLINTH_R + 3)
	stand(a, 0, l, -s.da, -s.dl)
	step(1.2)
	return press("This is the fake!", at(a, 4, l), 3)
end
local fake = Night.pickOf(saved[Night.PICK_KEY])
check(choose(fake % 16 + 1), "any car can be chosen")
step(1.5)
shot("asleep", { 20, 8, 40 }, { -20, 5, -16 }, 75)
check(saved[Night.FAKE_KEY] ~= 1 and Night.pickOf(saved[Night.PICK_KEY]) ~= fake, "the wrong one: the fake moves")
step(61, 0.5)
check(choose((Night.pickOf(saved[Night.PICK_KEY]))), "and again")
step(2)
check(saved[Night.FAKE_KEY] == 1, "the right one")

-- 7. The Sunrise Run.
stand(0, 0, 28, 0, -1)
step(1)
check(press("Take the wheel", at(0, 5, 12), 4), "the wheel of the Masquerade")
step(0.1)
player:SetAttribute("Driving", true)
carS = Ring.CHECKS[1]
drive(carS, 0)
step(2)
do
	-- (From behind the wheel, coming up to the first sun on the floor.)
	local s = Ring.SUNS[1].s - 46
	local a, l = Ring.at(s)
	local fa, fl = Ring.at(s + 40)
	shot("sunrise", { a, 10, l }, { fa, 3, fl }, 80)
end
goes = 0
while saved[Night.OUT_KEY] ~= 1 and goes < 3000 do
	goes += 1
	if carS < Ring.LEN - 2 then
		carS += 40 * 0.05
		drive(carS, 0)
	else
		stand(0, M.P - M.F, 124, 0, 1)
	end
	step(0.05, 0.05)
end
check(saved[Night.OUT_KEY] == 1, "out of the front doors")
player:SetAttribute("Driving", nil)
stand(0, 0, 150)
step(3)
check(player:GetAttribute("InMotorNight") == nil, "and it's morning")
print(if fails == 0 and bad == 0 then "all of it plays, no errors" else `{fails} errors, {bad} wrong`)
