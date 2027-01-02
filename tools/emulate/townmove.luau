--!nocheck
-- How the cars and people of a town (My Town: client/TownLife) move, as drawn, frame to frame (Kegan,
-- 2027-01-02: "detail pass on all car movements, npc movements"). As tools/emulate/movement.luau for
-- the cities. Cars: sliding sideways, spinning, stamping on the brakes, driving into each other.
-- People: walking through each other, sliding (going one way, facing another), jumps, being walked
-- into by cars.
--
--   lune run tools/emulate/townmove.luau build/place.rbxl [seconds] [cars]

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local seconds = tonumber(process.args[2] or "") or 90
local extra = tonumber(process.args[3] or "") or 8
local game = emu.game
if not game:GetService("Players").LocalPlayer then
	local me = roblox.Instance.new("Player")
	me.UserId = 1
	game:GetService("Players").LocalPlayer = me
end
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local NOW = 1760000000000
emu.require(RS.Shared.Game.__js).setClock(function()
	return NOW
end)
local store = emu.require(RS.Shared.Game.store)
local Towns = emu.require(SSS.Server.Towns)
local TownView = emu.require(SSS.Server.TownView)
local towns = Towns.new(store, function()
	return NOW
end)
towns:open(1, nil)
-- A few more cars of the player's own, so the roads are busy.
towns:_with(1, function()
	local s = store.useGame.getState()
	local cars = table.clone(s.cars)
	for i = 1, extra do
		local c = table.clone(cars[1])
		c.uid = `extra{i}`
		table.insert(cars, c)
	end
	store.useGame.setState({ cars = cars })
end)
local save = towns:snapshot(1).save
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = game.Workspace
Emu.fakeMeshPacks(emu)
emu.require(RS.Shared.Models.Builder).loadMeshes(1)
pcall(emu.require(RS.Shared.Models.Builder).useLibrary, 1)
local view = TownView.new(folder, "Player1", Vector3.new(0, 0, 0), 1, function() end)
view:render(save)

local TownLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TownLife)
-- (Cars' signals and brake lights only work up close, on their real shapes.)
emu.require(RS.Shared.Models.Builder).previewMeshes = true
local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
game.Workspace.CurrentCamera = cam
cam.CFrame = Emu.lookAt(Vector3.new(0, 60, 1), Vector3.zero)
local update, step = TownLife.attach(view.folder)
update(save)


local Crash = emu.require(RS.Shared.Crash)
local DT = 1 / 30
local S = emu.require(RS.Shared.Models.Catalog).SCALE
local found, order = {}, {}
local function f1(v)
	return math.floor(v * 10 + 0.5) / 10
end
local clock = 0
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
end
local lastCar, lastV, lastMan = {}, {}, {}
-- Turn signals: the side that blinks, and the way the car had turned by the time it stopped blinking.
local blinking, turns = {}, { right = 0, wrong = 0, straight = 0 }
local function signals(uid, yaw)
	local m, side = TownLife.modelOf(uid), nil
	for _, p in if m then m:GetChildren() else {} do
		if p.Name == "TurnSignal" and p.Transparency == 0 then
			side = if m:GetPivot():PointToObjectSpace(p.CFrame.Position).X < 0 then 1 else -1
		end
	end
	local b = blinking[uid]
	if side then
		if not b then
			b = { from = yaw, side = side }
			blinking[uid] = b
		end
		b.at = clock
	elseif b and clock - b.at > 1 then
		local by = math.deg((yaw - b.from + math.pi) % (2 * math.pi) - math.pi)
		local key = if math.abs(by) < 30 then "straight" elseif (by < 0) == (b.side == 1) then "right" else "wrong"
		turns[key] += 1
		blinking[uid] = nil
	end
end
local walking = 0
local states = {}
for k = 1, math.floor(seconds / DT) do
	clock += DT
	step(DT)
	local now = {}
	TownLife._traffic.agents:forEach(function(_, a, uid)
		local x, z, was = a.x * S, a.z * S, lastCar[uid]
		lastCar[uid] = { x, z, a.yaw }
		if a.parked > 0 or a.show < 0.99 then
			lastCar[uid], lastV[uid] = nil, nil
			return
		end
		table.insert(now, { uid = uid, a = a, x = x, z = z })
		signals(uid, a.yaw)
		if not was then
			return
		end
		local mx, mz = x - was[1], z - was[2]
		local v = math.sqrt(mx * mx + mz * mz) / DT
		local yaw = was[3]
		if v > 3 then
			local side = math.abs(mx * math.cos(yaw) - mz * math.sin(yaw)) / DT
			if math.deg(math.asin(math.min(1, side / v))) > 12 then
				note("car slides sideways (over 12 degrees)", math.deg(math.asin(math.min(1, side / v))), `{uid} v{f1(v)} t{f1(clock)}`, uid)
			end
		end
		local r = math.abs((a.yaw - yaw + math.pi) % (2 * math.pi) - math.pi) / DT
		if r > math.max(0.15, v / 9) then
			note("car spins faster than it could steer", math.deg(r), `{uid} {f1(math.deg(r))} deg/s at v{f1(v)} t{f1(clock)}`, uid)
		end
		local lv = lastV[uid]
		lastV[uid] = v
		if lv and (lv - v) / DT > 75 and lv > 8 then
			note("car stamps on the brakes (over 75)", (lv - v) / DT, `{uid} {f1(lv)} to {f1(v)} t{f1(clock)}`, uid)
		end
	end)
	for i, p in now do
		for j = i + 1, #now do
			local q = now[j]
			local function box(o)
				return Crash.box(o.x, o.z, math.sin(o.a.yaw), math.cos(o.a.yaw), o.a.len * S / 2, o.a.wid * S / 2)
			end
			local h = Crash.hit(box(p), box(q))
			if h then
				note("cars in each other", h.depth, `{p.uid} and {q.uid} {f1(h.depth)} t{f1(clock)} ot {p.a.ot ~= nil},{q.a.ot ~= nil}`, p.uid .. q.uid)
			end
		end
	end
	local men = {}
	for _, p in TownLife._people() do
		local x, z = TownLife._shownAt(p)
		if p.state == "inside" then
			lastMan[p.id] = nil
			continue
		end
		walking += if p.state == "walk" then 1 else 0
		states[p.state] = (states[p.state] or 0) + DT
		if p.state == "walk" and p.waited > 0 then
			states.waiting = (states.waiting or 0) + DT
		end
		table.insert(men, { p = p, x = x, z = z })
		local was = lastMan[p.id]
		lastMan[p.id] = { x, z }
		if was and p.drawnAt then
			local mx, mz = x - was[1], z - was[2]
			local m = math.sqrt(mx * mx + mz * mz)
			if m > 1.2 then
				note("person jumps", m, `{p.id} {f1(m)} {p.state} t{f1(clock)}`, p.id)
			elseif m / DT > 1 then
				local cos = (mx * math.sin(p.heading) + mz * math.cos(p.heading)) / m
				if cos < 0.75 then
					note("person slides (over 40 degrees off the way they face)", math.deg(math.acos(math.clamp(cos, -1, 1))), `{p.id} {p.state} at {f1(m / DT)}/s v{f1(p.v or 0)} heading {f1(math.deg(p.heading))} went {f1(math.deg(math.atan2(mx, mz)))} step {p.si}/{#p.steps} aside {f1(p.aside or 0)} t{f1(clock)}`, p.id)
				end
			end
		end
		for _, c in now do
			local dx, dz = x - c.x, z - c.z
			local along = math.abs(dx * math.sin(c.a.yaw) + dz * math.cos(c.a.yaw))
			local across = math.abs(dx * math.cos(c.a.yaw) - dz * math.sin(c.a.yaw))
			if along < c.a.len * S / 2 and across < c.a.wid * S / 2 then
				note("car drives through a person", 1, `{c.uid} v{f1(c.a.v * S)} through {p.id} {p.state} waited {f1(p.waited)} t{f1(clock)}`, c.uid .. p.id)
			end
		end
	end
	for a = 1, #men do
		for b = a + 1, #men do
			local A, B = men[a], men[b]
			local far = math.sqrt((A.x - B.x) ^ 2 + (A.z - B.z) ^ 2)
			if far < 1.3 then
				local same = A.p.state == "walk" and B.p.state == "walk"
				note(if same then "people walk through each other" else "people stand in each other", 1.3 - far, `{A.p.id} ({A.p.state}) and {B.p.id} ({B.p.state}) {f1(far)} apart, facing {f1(math.cos(A.p.heading - B.p.heading))} at {A.p.at} t{f1(clock)}`, A.p.id .. B.p.id)
			end
		end
	end
end
print(`my town, {seconds} s: {#TownLife._people()} people, {f1(walking * DT)} s of walking`)
print(`  turn signals: {turns.right} turned the way they blinked, {turns.wrong} the other way, {turns.straight} didn't turn`)
for k, v in states do
	print(`  {k} {f1(v)} s`)
end
for _, kind in order do
	local f = found[kind]
	print(`  {kind}: {f.count} times, {f1(f.n * DT)} s, worst {f1(f.worst)}`)
	for _, e in f.eg do
		print("      " .. e)
	end
end
