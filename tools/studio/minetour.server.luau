--!nocheck
-- Canary Deep's Studio check, server side (tools/studio/minebuild.py puts it in a throwaway build).
-- It runs through everything by itself after Play (`all`), about 9 minutes. Or set on the player
-- from the SERVER:
--   MnCamp  "u,y,v,yaw" : stood there, in the camp's numbers (yaw in degrees)
--   MnDone  number      : that many done: the boards, the canary, four galleries (with their pages),
--                         the Deep Line, the car, the way out
--   MnGold  number      : a Gold in Gem Rush, at that score
--   MnHome  tier        : living in one, with the ride photo and the canary hung in it (after
--                         MnDone 8 and MnGold; MnGoHome on the player's screen takes them there)
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Mine = require(Shared:WaitForChild("Mine"))

local function numbers(s)
	local t = {}
	for n in string.gmatch(tostring(s or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
local function stand(player, x, y, z, yaw)
	local at = Vector3.new(x, y, z)
	player:RequestStreamAroundAsync(at, 6)
	pcall(require(Server.Landscape).prepare, at)
	player.Character:PivotTo(CFrame.new(at) * CFrame.Angles(0, math.rad(yaw or 0), 0))
end
-- All of it by itself, so a dropped link to Studio can't stop it: the Lamp Room, the four galleries,
-- the ride out with its prize and photo, the Gem Rush board and a rush, both pieces hung at home, then
-- another rush for the frame rate (by then the PC has settled). MN SHOT lines give each view's time,
-- to find it among ownwindow.ps1's pictures.
local QUICK = false -- (minebuild.py quick: only the ride out, the photo, the board and home)
local ready = {}
local tell = Instance.new("RemoteEvent")
tell.Name = "MnTell"
tell.Parent = game:GetService("ReplicatedStorage")
tell.OnServerEvent:Connect(function(player)
	ready[player] = true
end)
local function all(player)
	local t0 = os.clock()
	local function say(what)
		print(string.format("MN SHOT %s %s (%.0f s in)", what, os.date("!%H:%M:%S"), os.clock() - t0))
	end
	local asked = 0
	local function run(what)
		asked += 1 -- (the same thing twice is still two)
		player:SetAttribute("MnDo", `{what}#{asked}`)
	end
	local function set(name, v)
		player:SetAttribute(name, v)
	end
	-- Waits for `ready`, at most `most` seconds.
	local function wait(what, most, ready)
		local from = os.clock()
		while os.clock() - from < most do
			if ready() then
				return true
			end
			task.wait(0.25)
		end
		print("MN LATE", what)
		return false
	end
	local function room()
		return player:GetAttribute("MineRoom")
	end
	wait("their quests", 120, function()
		return player.Character and player:GetAttribute("CanaryDeep") ~= nil and ready[player] == true
	end)
	-- (A town of its own at level 50, past the tutorial: its cards would come up over it all.)
	print("MN town", pcall(function()
		local store = require(Shared.Game.store).useGame
		_G.MnTowns:_with(player.UserId, function()
			store.setState({ level = 50, coins = 100000, tutorial = 99, updatedAt = os.time() * 1000 })
		end)
	end))
	task.wait(8)
	run("shut") -- (a purchase of this account's own paid out to the empty town)
	set("MnDone", 6)
	task.wait(1)
	run("walk")
	task.wait(1)
	set("MnCamp", "0,2,50,180")
	task.wait(9) -- (its ground has to come first)
	run("home")
	if QUICK then
		task.wait(4)
	elseif not wait("the Lamp Room", 10, function()
		local p = player.Character:GetPivot().Position
		return Mine.where(p.X, p.Y, p.Z) == "lamp"
	end) then
		local L = require(Shared.MineRooms).LAMP
		local at = Mine.at("lamp", L.enter.u, 3, L.enter.v)
		stand(player, at.x, at.y, at.z)
		run("home")
	end
	task.wait(3)
	-- (The mouth and its dust, then the room's.)
	local a, b = Mine.at("lamp", 28, 8, 4), Mine.at("lamp", 45, 7, 4)
	set("MnCam", `{a.x},{a.y},{a.z} {b.x},{b.y},{b.z}`)
	say("lamp-mouth")
	task.wait(6)
	a, b = Mine.at("lamp", 34, 9, -4), Mine.at("lamp", -6, 6, 8)
	set("MnCam", `{a.x},{a.y},{a.z} {b.x},{b.y},{b.z}`)
	say("lamp-dust")
	task.wait(6)
	set("MnCam", "")
	set("MnBot", true)
	if not QUICK then
		run("go violet")
	end
	for _, id in if QUICK then {} else { "violet", "mill", "sump", "black" } do
		wait(id, 100, function()
			return room() == id
		end)
		say(`ride-{id}`)
	end
	wait("the end of black", if QUICK then 0 else 100, function()
		return room() ~= "black"
	end)
	set("MnDone", 8) -- (with 7 the ride out was refused)
	task.wait(3)
	run("shut") -- (every vein dug has its own card)
	task.wait(1)
	run("go car")
	task.wait(5)
	say("workshop")
	task.wait(5)
	run("climb")
	wait("the ride out", 15, function()
		return room() == "climb"
	end)
	say("climb")
	-- (Over a minute's ride.)
	wait("out", 200, function()
		return room() == nil
	end)
	say("leap")
	task.wait(16)
	say("car-prize")
	run("shut")
	task.wait(6)
	say("ride-photo")
	task.wait(5)
	run("shut")
	task.wait(3)
	say("rush-is-open")
	local Gate = require(Shared.MineGate)
	local s, c = math.sin(Gate.RUSH.yaw), math.cos(Gate.RUSH.yaw)
	local function board()
		local x, y, z = Mine.camp(Gate.RUSH.u + s * 12, 3.4, Gate.RUSH.v + c * 12)
		stand(player, x, y, z)
		task.wait(3)
	end
	board()
	local x, y, z = Mine.camp(Gate.RUSH.u + s * 19, 7, Gate.RUSH.v + c * 19)
	local bx, by, bz = Mine.camp(Gate.RUSH.u, 6.5, Gate.RUSH.v)
	set("MnCam", `{x},{y},{z} {bx},{by},{bz}`)
	say("rush-board")
	task.wait(7)
	set("MnCam", "")
	local function rush(name)
		run("rushcard")
		task.wait(1)
		say(`{name}-card`)
		task.wait(5)
		run("ride")
		wait(name, 10, function()
			return room() ~= nil
		end)
		say(`{name} {room()}`)
		wait(`{name} over`, 90, function()
			return room() == nil
		end)
		task.wait(3)
		say(`{name}-prize {player:GetAttribute("GemRush")}`)
		task.wait(4)
		run("shut")
		task.wait(3)
		say(`{name}-result`)
		task.wait(5)
		run("shut")
		task.wait(2)
	end
	if not QUICK then
		rush("rush")
	end
	set("MnCam", `{x},{y},{z} {bx},{by},{bz}`)
	say("rush-board-after")
	task.wait(5)
	set("MnCam", "")
	set("MnGold", 5210)
	task.wait(4)
	set("MnHome", "apartment")
	task.wait(4)
	set("MnGoHome", true)
	task.wait(14)
	for _, piece in { "PhotoBack", "PlaqueField" } do
		run(`wall {piece}`)
		task.wait(1)
		say(`home-{piece}`)
		task.wait(6)
	end
	set("MnCam", "off")
	if QUICK then
		say("done")
		print("MN ALL done")
		return
	end
	-- (The frame rate's only fair once the PC has settled: seven minutes in.)
	while os.clock() - t0 < 430 do
		task.wait(1)
	end
	board()
	say("fps-from-here")
	rush("rush2")
	say("done")
	print("MN ALL done")
end

local function watch(player)
	task.spawn(function()
		print("MN ALL", pcall(all, player))
	end)
	local function on(name, f)
		player:GetAttributeChangedSignal(name):Connect(function()
			local v = player:GetAttribute(name)
			if v ~= nil then
				player:SetAttribute(name, nil)
				print("MN", name, v, pcall(f, v))
			end
		end)
	end
	on("MnCamp", function(v)
		local t = numbers(v)
		local x, y, z = Mine.camp(t[1], t[2], t[3])
		stand(player, x, y, z, t[4])
	end)
	on("MnGold", function(n)
		local Rush = require(Shared.GemRush)
		local quests = _G.MnServer.opts.sideQuests
		quests:mark(player.UserId, Rush.MEDAL_KEY, Rush.week(workspace:GetServerTimeNow()) * 4 + 3)
		quests:mark(player.UserId, Rush.BEST_KEY, n)
		quests:mark(player.UserId, Rush.GOLD_KEY, 1)
		player:SetAttribute(Rush.ATTR, `{Rush.week(workspace:GetServerTimeNow())}|3|{n}|1`)
	end)
	on("MnHome", function(tier)
		local server = _G.HmServer
		local Homes = require(Shared.Homes)
		Homes.rent(server.states[player.UserId], tier, server.now())
		server:show(player)
		server:earn(player)
		for i, id in { "ride-photo", "gold-canary" } do
			local list = server.states[player.UserId].layouts[tier] or {}
			local x, z, r = server:plan(player.UserId).nearest(list, Homes.item(id), (i - 1) * 6, 8)
			print("MN hung", id, x, z, r, server:handle(player, "place", id, { x = x, z = z, r = r }))
		end
		server.deps.push(player)
	end)
	on("MnDone", function(n)
		local keys = { { Mine.DOOR_KEY }, { Mine.BIRD_KEY } }
		for _, id in Mine.GALLERIES do
			table.insert(keys, { Mine.key(id), Mine.pageKey(id) })
		end
		for _, id in { "deep", "car" } do
			table.insert(keys, { Mine.key(id) })
		end
		table.insert(keys, { Mine.key("climb"), Mine.OUT_KEY })
		local quests = _G.MnServer.opts.sideQuests
		for i, list in keys do
			for _, k in if i <= n then list else {} do
				quests:mark(player.UserId, k, 1)
			end
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("MN server ready")
