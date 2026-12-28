--!nocheck
-- Canary Deep played through on the client (client/Mine, MineCart, MineDeep, Popups/MineCards), with
-- the real rules and server/Mine answering: the boards broken, the canary wound, every gallery ridden
-- by a bot (its veins dug, its page found), the Deep Line solved, the beams lifted, the ride out and
-- the leap. Frames are stepped by hand. Any error in them is printed; `shot`s write the parts and the
-- screen for render.mjs:
--   lune run tools/emulate/minerun.luau build/place.rbxl [first part, 1 (the camp) to 5 (the ride out), 6 (Gem Rush; WEEK=1 to 3 for the other galleries)]
--   node tools/emulate/render.mjs <web> build/minerun-<name>.json out.png build/minerun-<name>-gui.json
-- MATE=1: the first gallery from a friend's back seat instead.
local UID = 7
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Vector2 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Vector2
local W, H = 1280, 720
if process.env.SIZE == "phone" then
	W, H = 844, 390
end

local clockAt = 1000 + 604800 * (3000 + (tonumber(process.env.WEEK) or 0))
_G.serverTimeNow = function()
	return clockAt
end
local function list(kind, prop, into)
	pcall(roblox.implementProperty, kind, prop, function(p)
		return {
			Connect = function(_, fn)
				table.insert(into, { p = p, fn = fn })
				return { Disconnect = function() end }
			end,
			Once = function() end,
		}
	end)
end
local prompts, buttons, clicks, answers, streams = {}, {}, {}, {}, {}
list("ProximityPrompt", "Triggered", prompts)
list("GuiButton", "Activated", buttons)
list("ClickDetector", "MouseClick", clicks)
for _, n in { "MouseHoverEnter", "MouseHoverLeave" } do
	list("ClickDetector", n, {})
end
pcall(roblox.implementProperty, "Instance", "Destroying", function()
	return { Connect = function() end, Once = function() end }
end)
pcall(roblox.implementMethod, "Workspace", "Raycast", function(_, from)
	return { Position = from, Normal = Vector3.yAxis, Instance = nil, Distance = 3 }
end)
local asked, told = {}, 0
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function(self, action, a)
	if self.Name == "Mine" then
		table.insert(asked, { action, a })
	else
		told += 1
	end
end)
pcall(roblox.implementProperty, "RemoteEvent", "OnClientEvent", function(self)
	return {
		Connect = function(_, fn)
			table.insert(if self.Name == "MineRide" then streams elseif self.Name == "Mine" then answers else {}, fn)
			return { Disconnect = function() end }
		end,
	}
end)
-- (A frame waited for comes with the next step.)
local frames = {}
local parked = {}
pcall(roblox.implementProperty, "RunService", "Heartbeat", function()
	return {
		Connect = function(_, fn)
			local c = { fn = fn, on = true }
			table.insert(frames, c)
			return {
				Disconnect = function()
					c.on = false
				end,
			}
		end,
		Wait = function()
			table.insert(parked, coroutine.running())
			return coroutine.yield()
		end,
	}
end)
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementMethod, "Player", "RequestStreamAroundAsync", function() end)
pcall(roblox.implementMethod, "Humanoid", "ChangeState", function() end)
for _, p in { "AssemblyLinearVelocity", "AssemblyAngularVelocity" } do
	pcall(roblox.implementProperty, "BasePart", p, function()
		return Vector3.zero
	end, function() end)
end
pcall(roblox.implementProperty, "Humanoid", "SeatPart", function()
	return nil
end)

local Emu = require("./roblox")
local Gui = require("./gui")
Emu.clock = function()
	return clockAt
end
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
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Mine", "MineRide", "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
local function person(id, name)
	local player = Instance.new("Player")
	player.Name = name
	player.UserId = id
	local character = Instance.new("Model")
	character.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored = false
	root.Parent = character
	character.PrimaryPart = root
	-- (Somebody to see in the pictures.)
	for _, q in { { "Body", 2, 2, 1, 0, 0, "#3f7bd9" }, { "Head", 1.2, 1.2, 1.2, 0, 1.6, "#f0c8a0" }, { "LegL", 0.9, 2, 0.9, -0.5, -2, "#2b3a55" }, { "LegR", 0.9, 2, 0.9, 0.5, -2, "#2b3a55" }, { "ArmL", 0.9, 2, 0.9, -1.5, 0, "#f0c8a0" }, { "ArmR", 0.9, 2, 0.9, 1.5, 0, "#f0c8a0" } } do
		local p = Instance.new("Part")
		p.Name = q[1]
		p.Size = Vector3.new(q[2], q[3], q[4])
		p.Color = roblox.Color3.fromHex(q[7])
		p:SetAttribute("Off", Vector3.new(q[5], q[6], 0))
		p.Parent = character
	end
	local hum = Instance.new("Humanoid")
	hum.MaxHealth, hum.Health, hum.HipHeight = 100, 100, 2
	hum.Parent = character
	character.Parent = game.Workspace
	player.Character = character
	return player, character, root
end
game:GetService("GuiService").TouchControlsEnabled = true
local player, character, root = person(UID, "Player1")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
Emu.players = { player }
local cam = Instance.new("Camera")
cam.ViewportSize = Vector2.new(W, H)
game.Workspace.CurrentCamera = cam
local ui = Instance.new("ScreenGui")
ui.Name = "Cartopia"
local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
local uroot = Instance.new("Frame")
uroot.Name = "Root"
uroot.BackgroundTransparency = 1
uroot.Size = roblox.UDim2.fromOffset(W / sc, H / sc)
uroot.AbsolutePosition, uroot.AbsoluteSize = Vector2.new(0, 0), Vector2.new(W, H)
local us = Instance.new("UIScale")
us.Scale = sc
us.Parent = uroot
uroot.Parent = ui
local toasts = Instance.new("Frame")
toasts.Name = "Toasts"
toasts.Parent = uroot
ui.Parent = player.PlayerGui
if W < 900 then
	game:GetService("UserInputService").TouchEnabled = true
end

local Mine = emu.require(RS.Shared.Mine)
Mine.OPEN = true
local Track = emu.require(RS.Shared.MineTrack)
local Deep = emu.require(RS.Shared.MineDeep)
local Rooms = emu.require(RS.Shared.MineRooms)
local Cart = emu.require(Client.MineCart)
local ClientMine = emu.require(Client.Mine)
local ClientDeep = emu.require(Client.MineDeep)
local Cards = emu.require(Client.Popups.MineCards)
local store = emu.require(RS.Shared.Game.store)
Cards.start({ gui = uroot, open = function() end, toast = function() end })
pcall(function()
	store.useGame.setState({ level = 12 })
end)
local saved = { [UID] = {}, [9] = {} }
local paid = { coins = 0, gems = 0, skins = {} }
local server = emu.require(game:GetService("ServerScriptService").Server.Mine).new({
	sideQuests = {
		state = saved,
		loaded = { [UID] = true, [9] = true },
		mark = function(_, id, key, v)
			if v <= (saved[id][key] or -math.huge) then
				return false
			end
			saved[id][key] = v
			return true
		end,
	},
	time = function()
		return clockAt
	end,
	pay = function(_, coins, gems)
		paid.coins += coins
		paid.gems += gems
		return true
	end,
	giveTitle = function()
		return true
	end,
	grantSkin = function(_, skin)
		table.insert(paid.skins, skin)
		return true
	end,
})
local FROM = tonumber(process.args[2]) or 1
local mine = saved[UID]
if FROM > 1 then
	mine[Mine.DOOR_KEY] = 1
end
if FROM > 2 then
	mine[Mine.BIRD_KEY] = 1
	for _, id in Mine.GALLERIES do
		mine[Mine.key(id)], mine[Mine.pageKey(id)] = 1, 1
	end
end
if FROM > 3 then
	mine[Mine.key("deep")] = 1
end
if FROM > 4 then
	mine[Mine.key("car")] = 1
end
if FROM > 5 then
	mine[Mine.key("climb")], mine[Mine.OUT_KEY] = 1, 1
end
local Rush = emu.require(RS.Shared.GemRush)
local function show()
	player:SetAttribute("CanaryDeep", Mine.encode(server:state(UID)))
	if server.rush then
		player:SetAttribute(emu.require(RS.Shared.GemRush).ATTR, emu.require(RS.Shared.GemRush).encode(server.rush:kept(UID), emu.require(RS.Shared.GemRush).week(clockAt)))
	end
end
show()
local log, fails, bad, said = {}, 0, 0, {}
local function sync(want)
	want = want or root.CFrame
	character:PivotTo(want)
	root.CFrame = want
	root.Position = want.Position
	for _, p in character:GetChildren() do
		local off = p:GetAttribute("Off")
		if off then
			p.CFrame = want * CFrame.new(off.X, off.Y, off.Z)
		end
	end
end
local function hear()
	for _, t in toasts:GetDescendants() do
		if t:IsA("TextLabel") and #t.Text > 6 and not said[t.Text] then
			said[t.Text] = true
			print("      says:", t.Text)
		end
	end
end
local function step(seconds, dt, each)
	dt = dt or 0.1
	for _ = 1, math.ceil(seconds / dt) do
		clockAt += dt
		hear()
		Emu.resumeWaits()
		local now = parked
		parked = {}
		for _, co in now do
			local ok, err = coroutine.resume(co, dt)
			if not ok then
				fails += 1
				print("ERROR in a frame wait:", err)
			end
		end
		root.Position = root.CFrame.Position
		while #asked > 0 do
			local q = table.remove(asked, 1)
			local p = root.Position
			local got = server:act(UID, q[1], q[2] or "", p.X, p.Y, p.Z, clockAt)
			log[#log + 1] = `{q[1]} {q[2]} = {got}`
			show()
			if got ~= nil and got ~= "ok" then
				for _, f in answers do
					f(q[1], q[2], got)
				end
			end
		end
		if each then
			each(dt)
		end
		for _, c in table.clone(frames) do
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
		hear()
	end
end
local function put(x, y, z)
	sync(CFrame.new(x, y, z))
end
-- (Never set, it has no value here.)
local function thin(p)
	local ok, k = pcall(function()
		return p.LocalTransparencyModifier
	end)
	return if ok and k then k else 0
end
local function shot(name, eye, look)
	if process.env.SHOTS == "0" then
		return
	end
	eye = eye or cam.CFrame.Position
	look = look or (cam.CFrame * CFrame.new(0, 0, -20)).Position
	local parts, lights = {}, {}
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and ((p.CFrame.Position - eye).Magnitude < 300 or p.Name == "Backing") then
			local q = Gui.partOf(p)
			q.transparency = 1 - (1 - (q.transparency or 0)) * (1 - thin(p))
			table.insert(parts, q)
		elseif p:IsA("PointLight") and p.Enabled and p.Parent:IsA("BasePart") and (p.Parent.CFrame.Position - eye).Magnitude < 200 then
			local at = p.Parent.CFrame.Position
			table.insert(lights, { kind = "PointLight", at = { at.X, at.Y, at.Z }, color = p.Color:ToHex(), range = p.Range, brightness = p.Brightness * 0.3 })
		end
	end
	fs.writeFile(`build/minerun-{name}.json`, serde.encode("json", { parts = parts, lights = lights, night = { sun = if eye.Y > 0 then 0.9 else 0.05, ambient = if eye.Y > 0 then 1 else 0.6 }, camera = { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = cam.FieldOfView, near = 0.5 } }))
	fs.writeFile(`build/minerun-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(ui, W, H), bubbles = {} }))
end
local function check(ok, what)
	if not ok then
		bad += 1
	end
	print(if ok then "ok  " else "FAIL", what, if ok then "" else `at {root.CFrame.Position} in {Mine.where(root.CFrame.Position.X, root.CFrame.Position.Y, root.CFrame.Position.Z)}, last {log[#log]}`)
end
local function press(name)
	for i = #prompts, 1, -1 do
		local q = prompts[i]
		if q.p.Parent and q.p:FindFirstAncestorOfClass("Workspace") and q.p.ActionText == name and q.p.Enabled then
			q.fn(player)
			return true
		end
	end
	return false
end
local function button(name)
	for i = #buttons, 1, -1 do
		local b = buttons[i].p
		if b.Parent and b:IsDescendantOf(ui) and (b.Name == name or b.Parent.Name == name) then
			buttons[i].fn()
			return true
		end
		for _, t in if b.Parent and b:IsDescendantOf(ui) then b:GetDescendants() else {} do
			if t:IsA("TextLabel") and string.upper(t.Text) == string.upper(name) then
				buttons[i].fn()
				return true
			end
		end
	end
	return false
end
local function camp(u, v)
	local x, y, z = Mine.camp(u, 3, v)
	put(x, y, z)
end
local function done(k)
	return (mine[k] or 0) > 0
end
local function hold(what, on, was)
	if (was[what] or false) ~= on then
		was[what] = on
		Cart.press(what, on)
	end
end

ClientMine.start()
-- In the back seat: what server/Mine sends a friend, with a driver who only steers.
if process.env.MATE == "1" then
	mine[Mine.DOOR_KEY], mine[Mine.BIRD_KEY] = 1, 1
	show()
	local driver = person(9, "Player2")
	driver.Parent = game:GetService("Players")
	driver.Character.HumanoidRootPart.CFrame = CFrame.new(0, 0, 0)
	driver.Character.HumanoidRootPart.Position = Vector3.zero
	pcall(roblox.implementMethod, "Players", "GetPlayerByUserId", function(_, id)
		return if id == 9 then driver elseif id == UID then player else nil
	end)
	Emu.players = { player, driver }
	ClientMine.home()
	step(2)
	local function tell(action, arg, result)
		for _, f in answers do
			f(action, arg, result)
		end
	end
	tell("mate", "violet", "go|9|on")
	step(3)
	check(ClientMine.room() == "violet" and Cart.active(), "along for the ride")
	check(not table.find(log, "ride violet = on"), "without asking for a ride of their own")
	local r, over, far, n = Track.ride(Track.GALLERIES.violet), false, 0, 0
	while not over and n < 6000 do
		n += 1
		local e = r.g.edges[r.edge]
		local pick = r.pick
		for w, name in { L = e.L, R = e.R } do
			if r.g.edges[name].stop then
				pick = if w == "L" then "R" else "L"
			end
		end
		for _, ev in Track.step(r, { brake = r.v > 26, side = pick }, 1 / 30) do
			over = over or ev[1] == "done"
			if ev[1] == "crash" then
				Track.back(r)
			end
		end
		if n % 3 == 0 then
			for _, f in streams do
				f(r.edge, r.s, r.v, r.h, r.t, r.pick, r.mode)
			end
		end
		step(1 / 30, 1 / 30)
		local ours = ClientMine.ride()
		if ours and ours.edge == r.edge and n > 30 then
			far = math.max(far, math.abs(ours.s - r.s))
		end
		if n == 200 then
			shot("mate")
			local a, b = root.CFrame.Position, driver.Character.HumanoidRootPart.CFrame.Position
			check((a - b).Magnitude > 1.5 and (a - b).Magnitude < 6, `one behind the other, {(a - b).Magnitude} apart`)
		end
	end
	check(over, `the driver got there in {n // 30} s`)
	check(far < 6, `never more than {far} studs out of step`)
	tell("mate", "", "over")
	step(3)
	check(ClientMine.room() == "lamp", "home when the driver goes")
	for name, k in inway do
	print("ok   in the camera's way", name, k)
end
print(bad, "failed,", fails, "errors")
	return
end
if FROM <= 1 then
	camp(0, 20)
	step(2)
	shot("camp", Vector3.new(Mine.camp(16, 14, -6)), Vector3.new(Mine.camp(0, 8, 50)))
	check(press("Listen"), "someone's singing behind the boards")
	check(press("Stand it up"), "the cart's stood up")
	step(2)
	check(press("Push"), "pushed empty")
	step(1.4)
	shot("bounce", Vector3.new(Mine.camp(20, 9, 34)), Vector3.new(Mine.camp(0, 5, 50)))
	step(3)
	check(not done(Mine.DOOR_KEY), "it bounces off")
	for i = 1, Mine.STONES do
		camp(-12, 26)
		step(0.3)
		check(press("Pick up"), `stone {i}`)
		camp(4, 26)
		step(0.3)
		check(press("Load it in"), "into the cart")
		step(0.3)
	end
	shot("loaded", Vector3.new(Mine.camp(11, 9, 17)), Vector3.new(Mine.camp(0, 4, 28)))
	check(press("Push"), "pushed full")
	step(1.8)
	shot("smash", Vector3.new(Mine.camp(16, 9, 30)), Vector3.new(Mine.camp(0, 7, 54)))
	step(3)
	check(done(Mine.DOOR_KEY), "the boards give way")
	camp(0, 50)
	step(1)
	shot("open", Vector3.new(Mine.camp(10, 9, 26)), Vector3.new(Mine.camp(2, 9, 56)))
	shot("shaft", Vector3.new(Mine.camp(24, 40, 20)), Vector3.new(Mine.camp(19, 52, 78)))
	check(press("Go in"), "in")
	step(2)
	check(ClientMine.room() == "lamp", "the Lamp Room")
end
local function lamp()
	if ClientMine.room() ~= "lamp" then
		ClientMine.home()
		step(2)
	end
end
-- A bot at the cart's buttons: it looks ahead as a player would.
-- What stood solid between the camera and the cart, by name (client/MineCart thins it out).
local inway = {}
local function lookAcross()
	local at, m = Cart.at(), ClientMine.model()
	if not at or not m then
		return
	end
	local from, to = cam.CFrame.Position, (at * CFrame.new(0, 3.5, 0)).Position
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and thin(p) < 0.4 and not string.find(p.Name, "^Cart") then
			for i = 0, 6 do
				local q, half = p.CFrame:PointToObjectSpace(from:Lerp(to, i / 8)), p.Size / 2
				if math.abs(q.X) < half.X + 0.6 and math.abs(q.Y) < half.Y + 0.6 and math.abs(q.Z) < half.Z + 0.6 then
					inway[p.Name] = (inway[p.Name] or 0) + 1
					break
				end
			end
		end
	end
end
local function ride(id, side)
	local was = {}
	local n, crashes, shots = 0, 0, {}
	local paged = done(Mine.pageKey(id))
	while ClientMine.room() == id and n < 9000 do
		n += 1
		local r = ClientMine.ride()
		if n % 5 == 0 then
			lookAcross()
		end
		if Cards.showing() then
			hold("brake", false, was)
			step(0.2)
			if not shots.page then
				shots.page = true
				shot(`{id}-page`)
			end
			paged = true
			check(button("Keep it"), "the page kept")
		end
		if r and Cart.active() then
			local e = r.g.edges[r.edge]
			local brake = false
			if e.L and r.mode == "ride" then
				local want = side
				for w, name in { L = e.L, R = e.R } do
					local to = r.g.edges[name]
					if to.stop == "dead" then
						want = if paged then (if w == "L" then "R" else "L") else w
					elseif to.stop == "fall" then
						want = if w == "L" then "R" else "L"
					end
				end
				if r.pick ~= want then
					Cart.press(if want == "L" then "left" else "right", true)
					Cart.press(if want == "L" then "left" else "right", false)
				end
				if r.s > e.len - 40 and not shots.fork then
					shots.fork = true
					shot(`{id}-fork`)
				end
			end
			for _, s in (r.glints and r.glints[r.edge]) or {} do
				if s - r.s > -1 and s - r.s < r.v * 0.12 and r.h <= 0 then
					Cart.press("hop", true)
				end
			end
			if r.glints and n % 150 == 90 and not shots[n // 150] and n < 700 then
				shots[n // 150] = true
				shot(`rush-{id}-{n // 150}`)
			end
			for _, q in e.things do
				local d = q.s - r.s
				if q.k == "gap" and d > -1 and d < r.v * 0.12 and r.h <= 0 then
					Cart.press("hop", true)
				elseif q.k == "hammer" or q.k == "wheel" then
					local f = d - 4.5
					if f > -1 and f < r.v * r.v / 100 + r.v * 0.15 + 4 then
						local _, safe = Track.stamp(q, r.t)
						brake = brake or (not safe and not (f < 3 and r.v > 8))
						if not shots[q.k] and brake then
							shots[q.k] = true
							shot(`{id}-{q.k}`)
						end
					end
				elseif q.k == "bend" then
					brake = brake or (d < 26 and r.s < q.e and r.v > q.max - 3)
				elseif q.k == "vein" and not r.got[q.id] then
					brake = brake or (d < 12 and r.s < q.e and r.v > 4)
					if r.dig > 0.5 and not shots.vein then
						shots.vein = true
						shot(`{id}-vein`)
					end
				elseif q.k == "split" and d > 0 and d < 100 then
					local want = r.split[q.id]
					if r.pick ~= want then
						Cart.press(if want == "L" then "left" else "right", true)
					end
					if d < 60 and not shots.split then
						shots.split = true
						shot(`{id}-split`)
					end
				end
			end
			hold("brake", brake, was)
			if r.mode == "stop" and #log > 0 and r.v == 0 and not was.stop then
				was.stop = true
			end
		end
		step(1 / 30, 1 / 30)
	end
	return n / 30
end
if FROM <= 2 then
	lamp()
	step(1)
	shot("lamp", Vector3.new(-5990 + 34, -80 + 9, -1400 - 4), Vector3.new(-5990 - 6, -80 + 6, -1400 + 8))
	if not done(Mine.BIRD_KEY) then
		check(press("Climb in"), "no bird, no ride")
		step(0.5)
		put(-5990 + Rooms.LAMP.bench.u, -76.8, -1400 + Rooms.LAMP.bench.v - 5)
		check(ClientMine.room() == "lamp" and press("Wind her up"), "the canary wound")
		step(0.5)
		check(done(Mine.BIRD_KEY), "she sings")
	end
	check(press("Climb in"), "into the cart")
	step(1.5)
	for i, id in Mine.GALLERIES do
		check(ClientMine.room() == id, `in {id}`)
		step(0.6)
		shot(id)
		local t = ride(id, "L")
		step(1.5)
		check(done(Mine.key(id)) and done(Mine.pageKey(id)), `{id} ridden in {math.floor(t)} s, its page found`)
	end
	check(paid.coins > 0, `{paid.coins} coins from the veins`)
end
if FROM <= 3 then
	if ClientMine.room() ~= "deep" then
		lamp()
		check(press("Climb in"), "the map comes up")
		step(0.3)
		shot("map", Vector3.new(-5990 + 34, -80 + 9, -1400 - 4), Vector3.new(-5990 - 6, -80 + 6, -1400 + 8))
		check(button("deep") or button("RIDE"), "a ride picked")
		step(3)
	end
	check(ClientMine.room() == "deep", "the Deep Line")
	step(4)
	shot("deep")
	check(button("Pages"), "the logbook opens")
	step(0.3)
	shot("book")
	check(button("Close"), "and shuts")
	step(0.3)
	local forks, fell = 0, false
	local function seen(name)
		local m = ClientMine.model()
		return m ~= nil and m:FindFirstChild(name) ~= nil
	end
	while ClientMine.room() == "deep" and forks < 30 do
		local d = server.deeps[UID]
		if not d then
			break
		end
		local good = Mine.fork(UID, d.seed, d.n).good
		local miss = d.n == 6 and not fell
		if miss then
			good = good % 3 + 1
		end
		for _ = 1, 2 do
			Cart.press("left", true)
			step(1 / 30, 1 / 30)
		end
		for _ = 2, good do
			Cart.press("right", true)
			step(1 / 30, 1 / 30)
		end
		Cart.press("hop", true)
		step(0.9, 1 / 30)
		if forks == 0 then
			shot("deepgo")
		end
		if miss then
			-- (The roof coming in on the wrong track.)
			for _ = 1, 150 do
				step(1 / 30, 1 / 30)
				if seen("FallStone") then
					fell = true
					step(0.35, 1 / 30)
					shot("fall")
					break
				end
			end
		end
		step(5, 1 / 30)
		forks += 1
	end
	step(2)
	check(fell, "the roof came in on the wrong track")
	check(done(Mine.key("deep")), `the Deep Line in {forks} forks`)
end
if FROM <= 4 then
	if ClientMine.room() ~= "car" then
		ClientMine.go("car")
		step(2)
	end
	check(ClientMine.room() == "car", "the workshop")
	step(1)
	local at = Mine.at("car", -26, 14, 20)
	local to = Mine.at("car", 6, 5, -6)
	shot("beams", Vector3.new(at.x, at.y, at.z), Vector3.new(to.x, to.y, to.z))
	local order = Mine.pile(UID)
	local function lift(i)
		local live = {}
		for _, c in clicks do
			if c.p:FindFirstAncestorOfClass("Workspace") then
				table.insert(live, c)
			end
		end
		live[i].fn(player)
		step(2)
	end
	lift(order[1])
	for k = #order, 1, -1 do
		lift(order[k])
	end
	check(done(Mine.key("car")), "every beam lifted")
	shot("car", Vector3.new(at.x, at.y, at.z), Vector3.new(to.x, to.y, to.z))
end
if FROM <= 5 then
	if ClientMine.room() ~= "car" then
		ClientMine.go("car")
		step(2)
	end
	check(press("Climb in"), "into the car")
	step(2)
	check(ClientMine.room() == "climb", "the ride out")
	step(3, 1 / 30)
	shot("climb")
	local t = ride("climb", "L")
	check(done(Mine.OUT_KEY), `out in {math.floor(t)} s`)
	step(1.6, 1 / 30)
	shot("leap")
	step(6, 1 / 30)
	check((root.CFrame.Position - Vector3.new(Mine.LANDING.x, Mine.LANDING.y, Mine.LANDING.z)).Magnitude < 40, "down on the track")
	check(player:GetAttribute("InMine") == nil and player:GetAttribute("FullScreenUi") == nil and player:GetAttribute("Leaping") == nil, "and everything let go")
	shot("landed")
end
do
	local Gate = emu.require(RS.Shared.MineGate)
	local week = Rush.week(clockAt)
	local id = Rush.gallery(week)
	local s, c = math.sin(Gate.RUSH.yaw), math.cos(Gate.RUSH.yaw)
	camp(Gate.RUSH.u + s * 12, Gate.RUSH.v + c * 12)
	step(3)
	local x, y, z = Mine.camp(Gate.RUSH.u + s * 17, 6.5, Gate.RUSH.v + c * 17)
	local bx, by, bz = Mine.camp(Gate.RUSH.u, 6, Gate.RUSH.v)
	shot("rush-board", Vector3.new(x, y, z), Vector3.new(bx, by, bz))
	check(press("Look"), "the Gem Rush board")
	step(1)
	shot("rush-card")
	check(button("Ride"), "RIDE")
	step(2, 1 / 30)
	check(ClientMine.room() == id, `off through {id}`)
	paid.coins, paid.gems = 0, 0
	player:SetAttribute("CoverLifted", true)
	emu.require(Client.Popups.Kit).launched() -- (the queue's hold after joining)
	local t = ride(id, "L")
	step(1.5, 1 / 30)
	shot("rush-over")
	local kept = server.rush:kept(UID)
	check(ClientMine.room() == nil and kept.best > 0, `back at the board in {math.floor(t)} s with {kept.best}, medal {kept.medal}, paid {paid.coins} and {paid.gems}`)
	check((root.CFrame.Position - Vector3.new(bx, by, bz)).Magnitude < 25, "in front of it")
	check(player:GetAttribute("InMine") == nil and player:GetAttribute("FullScreenUi") == nil, "and everything let go again")
	step(1, 1 / 30)
	shot("rush-prize")
	check(kept.medal == 0 or button("Awesome!"), "what it won")
	step(0.3)
	shot("rush-after")
end
for _, l in if process.env.LOG then log else {} do
	print(l)
end
print(bad, "failed,", fails, "errors")
