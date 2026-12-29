--!nocheck
-- The saves check, server side (tools/studio/savesbuild.py puts it in a throwaway build). Start the
-- server, then clients one after another; close each when the log says NEXT. Every line it prints
-- starts with SAVELAB. The "old server" is main's Saves.luau before the change, run beside the game
-- against the same stand-in store.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local SSS = game:GetService("ServerScriptService")
while not (_G.SaveLab and _G.SaveLabStore) do
	task.wait(0.1)
end
local store, saves, towns = _G.SaveLabStore, _G.SaveLab.saves, _G.SaveLab.towns
local NewSaves, OldSaves = _G.SaveLab.Saves, require(SSS:WaitForChild("OldSaves"))
local TownsStore = require(SSS:WaitForChild("LabFakeStore")):GetDataStore("Towns_v1")
local bad = 0
local function say(...)
	print("SAVELAB", ...)
end
local function check(ok, what)
	if not ok then
		bad += 1
	end
	say(if ok then "PASS" else "FAIL", what)
end
local function rec()
	return store.data.town
end
local function old(job)
	return OldSaves.new({ store = TownsStore, job = job, now = os.time, wait = task.wait })
end
local function waitFor(fn, secs)
	local t0 = os.clock()
	while not fn() and os.clock() - t0 < secs do
		task.wait(0.1)
	end
	return fn(), os.clock() - t0
end
local joined, left = nil, nil
local joinAt, leaveHook = 0, nil
Players.PlayerAdded:Connect(function(p)
	joined, joinAt = p, os.clock()
end)
Players.PlayerRemoving:Connect(function(p)
	if leaveHook then
		leaveHook()
	end
	left = p
end)
local function nextClient(what)
	joined, left = nil, nil
	say("NEXT: start a client:", what)
	waitFor(function() return joined end, 150)
	return joined
end
local function untilOpen(p, secs)
	waitFor(function() return towns:isOpen(p.UserId) or not p.Parent end, secs)
	return towns:isOpen(p.UserId), os.clock() - joinAt
end
local function untilLeft(what)
	say("NEXT: close the client window (" .. what .. ")")
	waitFor(function() return left end, 150)
end
local function edit(coins)
	local r = store.copy(rec())
	r.save.coins = coins
	return r
end
local job = saves.job
say("server job", job, "stand-in store in use:", store.data ~= nil)
if job == NewSaves.STUDIO_JOB then
	check(false, "the build still uses the Studio job, so locks can't be tested")
end

-- The short run (savesbuild.py ... quick): a saved town made here, then only a join while reads fail,
-- one while an old build's server is still saving, and one with every read slow.
local QUICK = false
local p, open, secs
if QUICK then
	towns:open(-999, nil)
	store.data.town = { save = store.copy(towns:save(-999)), version = 1, receipts = {}, seen = os.time() - 60 }
	store.data.town.save.coins = 777777
	towns:close(-999)
else
-- 1. A new player, then a normal leave.
p = nextClient("1 of 5, a new player")
open, secs = untilOpen(p, 60)
check(open, string.format("1 new player's town opened after %.1fs", secs))
waitFor(function() return p:GetAttribute("TownReady") end, 60)
check(p:GetAttribute("TownReady") == true, string.format("1 town drawn after %.1fs", os.clock() - joinAt))
check(rec().lock and rec().lock.job == job, "1 lock held while playing")
check(saves:write(p.UserId, towns:save(p.UserId), false), "1 a save while playing lands")
untilLeft("1")
waitFor(function() return rec().lock == nil end, 20)
check(rec().lock == nil and type(rec().save) == "table", "1 left: saved and lock let go")

-- 2. The server they were on was killed 4 minutes after its last save.
store.data.town = edit(777777)
store.data.town.lock = { job = "killed-server", at = os.time() - 240 }
p = nextClient("2 of 5, their server was killed")
open, secs = untilOpen(p, 90)
check(open and secs > 35 and secs < 60, string.format("2 back in after %.1fs, not kicked", secs))
check(open and towns:save(p.UserId).coins >= 777777, "2 with their own town, not a new one")
local killed = old("killed-server")
killed.held["town_" .. p.UserId] = true
check(killed:write(p.UserId, { coins = 1 }, true) == false and rec().save.coins >= 777777, "2 the killed server wakes up and can't save over it")
-- They leave as saving goes down for a minute.
local lastCoins
leaveHook = function()
	leaveHook = nil
	lastCoins = rec().save.coins
	store.down = true
	task.delay(60, function() store.down = false end)
end
waitFor(function() return p:GetAttribute("TownReady") end, 60)
towns:_with(p.UserId, function(s) require(game.ReplicatedStorage.Shared.Game.store).useGame.setState({ coins = s.coins + 5000 }) end)
untilLeft("2, saving is down for a minute from now")
local ok, took = waitFor(function() return rec().lock == nil end, 125)
check(ok and rec().save.coins >= lastCoins + 5000, string.format("3 left in an outage: the last save landed after %.0fs with the newest coins", took))
end

-- 3. Saving is down for the whole join.
local before
before = game:GetService("HttpService"):JSONEncode(rec())
store.down = true
p = nextClient("3 of 5, saving is down: expect a kick after about a minute")
open = untilOpen(p, 90)
check(not open and not p.Parent, "4 load failed: kicked, no town opened")
store.down = false
task.wait(3)
check(game:GetService("HttpService"):JSONEncode(rec()) == before, "4 their save is exactly as it was, no new town over it")
untilLeft("3")

-- 4. An old build's server still has them, saves twice and then lets go.
local a, was = old("old-server"), p.UserId
local oldSave = a:load(was)
joined = nil
check(oldSave and oldSave.coins >= 777777, "5 the old build opens a save the new build wrote")
task.spawn(function()
	waitFor(function() return joined end, 150)
	task.wait(6)
	oldSave.coins = 888888
	a:write(was, oldSave, false)
	task.wait(6)
	oldSave.coins = 999999
	a:write(was, oldSave, true)
end)
-- (Each client has its own id, but the stand-in store gives them all one town.)
p = nextClient("4 of 5, an old server is still saving them")
open, secs = untilOpen(p, 90)
check(open and secs > 10 and secs < 25, string.format("5 waited for the old server, in after %.1fs", secs))
check(open and towns:save(p.UserId).coins >= 999999, "5 with the old server's last save")
-- The old build can't open or save a town the new one holds.
local b = old("old-server-2")
b.wait = function() end
check(pcall(b.load, b, p.UserId) == false, "5 the old build is kept out while the new one has them")
waitFor(function() return p:GetAttribute("TownReady") end, 60)
local now = towns:save(p.UserId)
untilLeft("4")
waitFor(function() return rec().lock == nil end, 20)
local back = old("old-server-3"):load(p.UserId)
local same = 0
for k in now do
	if back[k] == nil then
		say("missing after going back:", k)
	else
		same += 1
	end
end
check(back.coins >= 999999 and #back.cars == #now.cars, `6 going back: the old build opens it, {same} fields there`)
store.data.town.lock = nil

-- What a newer version's server left in the save, that this one knows nothing about.
local function fromNewer()
	local r = store.data.town
	r.save.fromNewer = { n = 7 }
	r.boosts = r.boosts or {}
	r.boosts.fromNewer = 8
	r.boosts.home = r.boosts.home or {}
	r.boosts.home.fromNewer = 9
	r.boosts.home.owned = { towerFromNewer = true }
end
local function kept(what)
	local r = rec()
	local h = r.boosts and r.boosts.home or {}
	check(r.save.fromNewer and r.save.fromNewer.n == 7, what .. ": a newer version's part of the town is kept")
	check(r.boosts and r.boosts.fromNewer == 8 and h.fromNewer == 9, what .. ": and its boosts and home")
	check(h.owned and h.owned.towerFromNewer == true, what .. ": and a home only it has")
	check(h.door ~= nil and h.items ~= nil and type(r.save.cars) == "table" and r.boosts.potions ~= nil, what .. ": next to what this version saved")
end
fromNewer()

-- Every read and write takes 8 seconds.
if QUICK then
	store.latency = 8
	p = nextClient("slow reads")
	open, secs = untilOpen(p, 90)
	check(open and secs >= 7.5 and secs < 20, string.format("S slow read: the town opened after %.1fs", secs))
	check(open and towns:save(p.UserId).coins >= 999999 and #towns:save(p.UserId).cars == #now.cars, "S slow read: it's their own town")
	untilLeft("slow reads")
	waitFor(function() return rec().lock == nil end, 40)
	check(rec().lock == nil and rec().save.coins >= 999999, "S slow read: left, saved and lock let go")
	kept("9 left")
	say(if bad == 0 then "ALL PASSED" else `{bad} FAILED`)
	say("NEXT: stop the server")
	return
end

-- 5. The server closes with a player in it.
p = nextClient("5 of 5, a normal rejoin")
open, secs = untilOpen(p, 60)
check(open and secs < 5, string.format("7 normal rejoin opened after %.1fs", secs))
game:BindToClose(function()
	local done = waitFor(function() return rec().lock == nil end, 25)
	check(done, "8 server closing: saved and lock let go")
	kept("9 server closing")
	say(if bad == 0 then "ALL PASSED" else `{bad} FAILED`)
end)
waitFor(function() return p:GetAttribute("TownReady") end, 60)
say(if bad == 0 then "ALL PASSED SO FAR" else `{bad} FAILED SO FAR`)
say("NEXT: stop the server the normal way (close it with a player still in), and look for line 8")
