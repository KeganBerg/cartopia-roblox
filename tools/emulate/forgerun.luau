--!nocheck
-- The Ember Forge played through on the client (client/Forge, ForgeWorks, ForgeDrive), with the real rules
-- and server/Forge answering: the sealed rock, the door, then every room failed once and done, and the drive out. Frames are stepped by hand. Any error in them is printed; `shot` steps
-- write the parts for render.mjs:
--   lune run tools/emulate/forgerun.luau build/place.rbxl [first room] [last room]
--   node tools/emulate/render.mjs <web> build/forgerun-<name>.json out.png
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
			if self.Name == "Forge" then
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
_G.inputs = {}
for _, q in { { "InputBegan", true }, { "InputEnded", false } } do
	pcall(roblox.implementProperty, "UserInputService", q[1], function()
		return {
			Connect = function(_, fn)
				table.insert(_G.inputs, { fn = fn, on = q[2] })
				return { Disconnect = function() end }
			end,
		}
	end)
end
pcall(roblox.implementMethod, "UserInputService", "GetFocusedTextBox", function() end)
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
	Emu.lavaPictures(emu)
	emu.require(RS.Shared.Models.Builder).loadMeshes(1)
end)

local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
local ev = Instance.new("RemoteEvent")
ev.Name = "Forge"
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

local Rules = emu.require(RS.Shared.Forge)
Rules.OPEN = true
local Rooms = emu.require(RS.Shared.ForgeRooms)
local Places = emu.require(RS.Shared.ForgePlaces)
local Eruption = emu.require(RS.Shared.Eruption)
local saved = {}
local server = emu.require(game:GetService("ServerScriptService").Server.Forge).new({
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
player:SetAttribute("Forge", Rules.encode(server:state(UID)))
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
			local got = server:act(UID, q[1], q[2], p.X, p.Y, p.Z, clockAt, clockAt)
			log[#log + 1] = `{q[1]} {q[2]} = {got}`
			player:SetAttribute("Forge", Rules.encode(server:state(UID)))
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
	fs.writeFile(`build/forgerun-{name}.json`, serde.encode("json", { parts = parts, lights = lights, night = { sun = 0.05, ambient = 0.5 }, camera = { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, near = 0.5 } }))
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
	return Rooms.into(here() or "cooling", p.X, p.Y, p.Z)
end
local bad = 0
local function check(ok, what)
	if not ok then
		bad += 1
	end
	print(if ok then "ok  " else "FAIL", what, if ok then "" else `at {root.CFrame.Position} in {here()}, last {log[#log]}`)
end

local held = {}
local CarDrive = emu.require(Client.CarDrive)
local said = {}
emu.require(Client.SandKit).toast = function(words)
	table.insert(said, words)
end
local function toast(words)
	for _, t in said do
		if string.find(t, words, 1, true) then
			return true
		end
	end
	return false
end
do
	local t = Instance.new("Frame")
	t.Name = "Toasts"
	t.Parent = uroot
end
local D = Places.DOOR
put(Places.DOOR_OUT.x, Places.DOOR_OUT.y + 3, Places.DOOR_OUT.z)
emu.require(Client.DayNight).setIndoor = function() end -- (its lighting has parts Lune lacks)
emu.require(Client.Forge).start()
step(1)
if FROM == 1 then
	check(press("Look closer"), "warm rock to look at before")
	check(toast("Outrun"), "and it says what opens it")
end
saved[Rules.DOOR_KEY] = 1
player:SetAttribute("Forge", Rules.encode(server:state(UID)))
step(1)
check(press("Step inside"), "the door's there once the lava's been outrun")
step(6)
check(here() == Rules.ROOMS[FROM].id, "inside")
if FROM <= 1 then
	print("parts", count())
	local channels = Rules.channels(UID)
	-- Into the lava once.
	walk("cooling", 0, -3, channels[1].v + 4)
	step(1.5, 0.05)
	local _, y, v = into()
	check(y > 2 and v < channels[1].v, "the lava puts you back on the bank")
	for n, c in channels do
		local useful = {}
		for k, pads in c.valves do
			if #c.valves == 1 or n == 3 or #pads == c.rows then
				table.insert(useful, k)
			end
		end
		for _, k in useful do
			local u, vv = Rooms.valveAt(c, k)
			walk("cooling", u, 0, vv - 3)
			step(0.4, 0.05)
			local w = at("cooling", u, 3.9, vv - 1.6)
			check(press("Turn on the water", w), `channel {n}: valve {k}`)
			step(1.1, 0.05)
		end
		if n == 3 then
			shot("cool", at("cooling", 0, 13, c.v - 16), at("cooling", 0, 0, c.v + 26))
		end
		-- Over it, a pad at a time.
		local stood = 0
		for row = 1, c.rows do
			for _, k in useful do
				for _, p in c.valves[k] do
					if p.row == row then
						local u, vv = Rules.pad(c, p)
						walk("cooling", u, 0, vv)
						step(0.45, 0.05)
						for _, q in game.Workspace.Forge_cooling:GetDescendants() do
							if q:IsA("BasePart") and q.CanCollide and math.abs(q.CFrame.X - at("cooling", u, 0, vv).X) < 1.5 and math.abs(q.CFrame.Z - at("cooling", u, 0, vv).Z) < 1.5 and q.Transparency < 1 and q.CFrame.Y > -112.5 and q.CFrame.Y < -108 then
								stood += 1
								break
							end
						end
					end
				end
			end
		end
		check(stood == c.rows, `channel {n}: solid rock all the way over ({stood} of {c.rows})`)
	end
	walk("cooling", 0, 0, Rules.HALL - 9)
	step(4)
	check(saved["forge.cooling"] == 1, "the Cooling Hall's done")
	walk("cooling", 0, 0, Rooms.OUT.cooling.v - 3)
	step(6)
	check(here() == "furnaces", "on to the furnaces")
end
if FROM <= 2 and TO >= 2 then
	print("parts", count())
	local w = Rules.works(UID)
	local side = if w.drain == 1 then -1 else 1
	local best
	for n = 0, 31 do
		local s, c = "", 0
		for k = 0, 4 do
			local b = bit32.extract(n, k)
			s ..= b
			c += b
		end
		if Rules.lit(w, s) and (not best or c < best.c) then
			best = { s = s, c = c }
		end
	end
	shot("works", at("furnaces", 0, 13, 14), at("furnaces", 0, 15, 88))
	for k = 1, 5 do
		if string.sub(best.s, k, k) == "1" then
			walk("furnaces", Rooms.leverAt(k), 0, Rooms.LEVER_V - 3)
			step(0.3)
			check(press("Pull", at("furnaces", Rooms.leverAt(k), 4, Rooms.LEVER_V - 1)), `lever {k}`)
			step(1.2)
			if Rules.runs(Rules.gates(w, string.sub(best.s, 1, k) .. string.rep("0", 5 - k)))[w.drain] and not held.gutter then
				held.gutter = true
				walk("furnaces", side * 31, -1, 54)
				step(1.5, 0.05)
				local _, _, v = into()
				check(v < 50 and toast("over the walk"), "a flooded walk can't be crossed")
			end
		end
	end
	step(1)
	check(toast("All three"), "all three furnaces lit")
	shot("lit", at("furnaces", 0, 13, 14), at("furnaces", 0, 15, 88))
	local beat = Rules.beat(UID, Eruption.week(clockAt))
	local function pump(n)
		local u, v = Rooms.bellowsAt(side, n)
		walk("furnaces", side * 24, 0, v)
		step(0.2)
		for i = #prompts, 1, -1 do
			local q = prompts[i]
			if q.p.Parent and q.p:FindFirstAncestorOfClass("Workspace") and q.p.ActionText == "Pump" and q.p.Enabled and q.p.ObjectText == ({ "Small Bellows", "Middle Bellows", "Big Bellows" })[n] then
				q.fn(player)
				step(0.9)
				return
			end
		end
		print("NO BELLOWS", n)
	end
	local first = tonumber(string.sub(beat, 1, 1))
	pump(first)
	pump(tonumber(string.sub(beat, 2, 2)) % 3 + 1)
	check(toast("died down"), "a wrong pump starts the beat again")
	for k = 1, #beat do
		pump(tonumber(string.sub(beat, k, k)))
		if k == 4 then
			shot("pump", at("furnaces", side * 20, 13, 52), at("furnaces", side * 38, 5, 76))
		end
	end
	step(3)
	check(saved["forge.furnaces"] == 1, "the furnaces are done")
	walk("furnaces", 0, 0, Rooms.OUT.furnaces.v - 3)
	step(6)
	check(here() == "pour", "on to the pour")
end
if FROM <= 3 and TO >= 3 then
	print("parts", count())
	local P = Rooms.POUR
	walk("pour", P.wheel.u, 0, P.wheel.v - 4)
	step(0.3)
	check(press("Take the wheel"), "the pot's wheel")
	step(0.2, 0.05)
	local panel = uroot:FindFirstChild("PourPanel", true)
	check(panel ~= nil and player:GetAttribute("ForgePouring") == true, "the panel's up")
	local cam = game.Workspace.CurrentCamera
	-- (Steered by the bar itself, as a player would: hold while it's under the middle of the green.)
	local spilt = false
	local function button(on)
		for _, c in _G.inputs or {} do
			if c.on == on then
				pcall(c.fn, { KeyCode = roblox.Enum.KeyCode.Space, UserInputType = roblox.Enum.UserInputType.Keyboard })
			end
		end
	end
	button(true)
	for i = 1, 200 do
		step(0.05, 0.05)
		if string.find(panel.Words.Text, "floor") then
			spilt = true
			break
		end
	end
	check(spilt, "too much and it's poured again")
	shot("spilt", cam.CFrame.Position, (cam.CFrame * CFrame.new(0, 0, -30)).Position)
	step(3, 0.05)
	local last, on = 0, false
	for i = 1, 900 do
		panel = uroot:FindFirstChild("PourPanel", true)
		if not panel or saved["forge.pour"] then
			break
		end
		local mark, mid = panel.Flow.Mark.Position.X.Scale, panel.Flow.Band.Position.X.Scale
		local want = mark + (mark - last) / 0.05 * 0.45 < mid
		last = mark
		if want ~= on then
			on = want
			button(on)
		end
		step(0.05, 0.05)
		if i == 160 then
			shot("pour", cam.CFrame.Position, (cam.CFrame * CFrame.new(0, 0, -30)).Position)
		end
	end
	step(3, 0.05)
	check(saved["forge.pour"] == 1, "the mould's filled")
	check(uroot:FindFirstChild("PourPanel", true) == nil and player:GetAttribute("ForgePouring") == nil, "and the wheel's let go")
	step(2)
	walk("pour", 0, 0, Rooms.OUT.pour.v - 3)
	step(6)
	check(here() == "splash", "on to the way out")
end
if TO >= 3 then
	CarDrive.isActive = function()
		return true
	end
	local function answer(result)
		for _, f in answers do
			f("escape", "", result)
		end
	end
	local T = Rooms.TUBE
	print("parts", count())
	shot("den", at("splash", 0, 9, 8), at("splash", 0, 7, 60))
	walk("splash", 8, 0, T.CAR.v - 8)
	step(2)
	local function go()
		check(press("Take the wheel"), "the wheel can be taken")
		player:SetAttribute("ForgeRun", server:begin(UID, clockAt))
		answer("go")
	end
	go()
	step(0.3)
	check(pg:FindFirstChild("ValeTimer", true) ~= nil, "the timer's up")
	walk("splash", 0, 0, 300)
	step(14)
	print("flood at", Rooms.flood(clockAt - (player:GetAttribute("ForgeRun") - T.TIME)))
	local fu, fy = Rooms.tube(320)
	local gu, gy = Rooms.tube(262)
	shot("flood", at("splash", fu, fy + 10, 320), at("splash", gu, gy + 4, 262))
	player:SetAttribute("ForgeRun", nil)
	server.runs[UID] = nil
	answer("late")
	step(3)
	check(pg:FindFirstChild("ValeTimer", true) == nil, "and gone once it's over")
	walk("splash", 8, 0, T.CAR.v - 8)
	step(1)
	go()
	local over
	local most = 0
	for v = T.CAR.v, T.LONG - 2, 5 do
		local u, y = Rooms.tube(v)
		local p = at("splash", u, y + 3, v)
		sync(CFrame.new(p) * CFrame.Angles(0, Rooms.tubeWay(v) + math.pi, 0))
		over = server:drive(UID, p.X, p.Y, p.Z, true, clockAt)
		if over then
			break
		end
		step(0.1, 0.1)
		if v % 100 == 44 then
			most = math.max(most, count())
		end
		if v == 604 then
			local a, b = Rooms.tube(588)
			local c, d = Rooms.tube(640)
			shot("tube", at("splash", a, b + 9, 588), at("splash", c, d + 5, 640))
		end
	end
	print("most parts at once in the tube", most)
	check(over == "won" and saved["forge.out"] == 1, `out at the end ({over})`)
	player:SetAttribute("ForgeRun", nil)
	answer("won")
	step(0.5, 0.05)
	local A = Places.LAUNCH
	put(A.x, A.y + 3, A.z)
	step(0.3, 0.05)
	check(CarDrive.carry ~= nil, "the leap starts")
	local n = 0
	while CarDrive.carry and n < 300 do
		n += 1
		if not CarDrive.carry(0.05, root) then
			CarDrive.carry = nil
		end
		step(0.05, 0.05)
	end
	step(1.5, 0.05)
	local B = Places.LANDING
	check((root.CFrame.Position - Vector3.new(B.x, B.y + 3, B.z)).Magnitude < 5 and CarDrive.showCam == nil, `it lands in the sea after {n / 20} s`)
	local wet = false
	for _, l in log do
		wet = wet or string.find(l, "^ashore")
	end
	check(wet, "and asks to be put ashore")
	step(1)
	check(game.Workspace:FindFirstChild("Forge_splash") == nil, "the tube's cleared away")
end
for _, l in said do
	print("  >", l)
end
for _, l in log do
	print("   ", l)
end
print(if bad == 0 and fails == 0 then "ALL GOOD" else `{bad} failed, {fails} errors`)
