--!nocheck
-- The landmarks' Studio check, server side (tools/studio/landmarkbuild.py puts it in a throwaway
-- build). It runs through everything by itself (`all`). Or set on the player from the SERVER:
--   LkTown  level : their town becomes one of each landmark at that building level (player level 50)
--   LkJobs  true  : a job started in each, finished at once and collected, saying what each paid
--   LkHeist true  : one Corner Bank Job, start to finish, through the server's own steps (3 minutes);
--                   says what it paid
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local PLACES = { grandhotel = { 5, 9 }, planetarium = { 8, 9 }, aquarium = { 12, 9 }, symphony = { 16, 9 }, spacecenter = { 13, 12 } }

local function town(player, level)
	local towns = _G.LkTowns
	local store = require(RS.Shared.Game.store).useGame
	towns:_with(player.UserId, function()
		local list = { { uid = "lk_garage", def = "garage", x = 13, z = 5 }, { uid = "lk_show", def = "showroom", x = 8, z = 5 } }
		for id, at in PLACES do
			table.insert(list, { uid = `lk_{id}`, def = id, x = at[1], z = at[2], level = level })
		end
		-- (Three cars on show, for the gold star over each: client/TownLife stepStars.)
		local cars = {}
		for i, id in { "lemans", "zenith", "lambo" } do
			assert(require(RS.Shared.Game.data).carDef(id), id)
			table.insert(cars, { uid = `lkcar{i}`, model = id, color = "#c62828", upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
		end
		store.setState({ cars = cars, showcase = {}, buildings = list, level = 50, fuel = 90, coins = 100000, tutorial = 99, updatedAt = os.time() * 1000 })
	end)
	print("LK town ready, level", level)
end

local function jobs(player)
	local towns, uid = _G.LkTowns, player.UserId
	local store = require(RS.Shared.Game.store).useGame
	for id in PLACES do
		towns:_with(uid, function()
			store.setState({ fuel = 90 })
		end)
		local before = towns:snapshot(uid).save
		towns:run(uid, "tapBuilding", `lk_{id}`)
		local during = towns:snapshot(uid).save
		local ends
		for _, b in during.buildings do
			if b.uid == `lk_{id}` then
				ends = b.jobEndsAt
			end
		end
		task.wait(1.5)
		towns:_with(uid, function()
			local list = table.clone(store.getState().buildings)
			for i, b in list do
				if b.uid == `lk_{id}` and b.jobEndsAt then
					b = table.clone(b)
					b.jobEndsAt = os.time() * 1000 - 1000
					list[i] = b
				end
			end
			store.setState({ buildings = list })
		end)
		task.wait(2)
		towns:run(uid, "tapBuilding", `lk_{id}`)
		local after = towns:snapshot(uid).save
		print(string.format("LK JOB %s fuel -%d, takes %s min, paid %d coins", id, before.fuel - during.fuel,
			if ends then tostring(math.floor((ends / 1000 - os.time()) / 60 + 0.5)) else "NOT STARTED", after.coins - before.coins))
	end
end

local function heist(player)
	local H = require(Server.Heists)
	local Heists = require(RS.Shared.Heists)
	local Chase = RS:WaitForChild("Cartopia"):WaitForChild("Chase")
	local self, uid = _G.LkHeists, player.UserId
	local coins = _G.LkTowns:snapshot(uid).save.coins
	local function stand(at, dx)
		local p = Vector3.new(at.x + (dx or 0), at.y + 3.5, at.z)
		player:RequestStreamAroundAsync(p, 6)
		player.Character:PivotTo(CFrame.new(p))
		return { x = at.x, y = at.y, z = at.z, driving = false }
	end
	local c = assert(H.plan(self, uid, "corner", player.DisplayName))
	print("LK HEIST planned at", c.bank.name)
	stand(c.door)
	task.wait(1)
	assert(H.roll(self, c.id), "rolled")
	task.wait(3)
	local p = stand(c.panel)
	task.wait(1)
	assert(H.hackOpen(self, uid, p), "panel")
	task.wait(3.5)
	assert(H.hack(self, uid, p), "wires")
	p = stand(c.drillAt)
	task.wait(1)
	assert(H.drillStart(self, uid, p), "drill")
	local t0 = os.clock()
	while c.vault ~= "open" and os.clock() - t0 < 90 do
		if Heists.canCool(c.heat) then
			H.cool(self, uid, p)
		end
		task.wait(0.2)
	end
	print("LK HEIST vault", c.vault, math.floor(os.clock() - t0), "s")
	for k = 1, #c.bags do
		assert(H.grab(self, uid, k, stand(c.bagAt[k])), "bag")
		task.wait(0.4)
		assert(H.load(self, uid, stand(c.van)), "van")
		task.wait(0.4)
	end
	print("LK HEIST bags in the van", c.loaded, "of", #c.bags)
	-- Off, past the getaway line; the alarm goes, the police come and lose them.
	stand({ x = c.door.x + 260, y = c.door.y, z = c.door.z })
	local t1 = os.clock()
	while not c.wanted[uid] and os.clock() - t1 < 200 do
		task.wait(1)
	end
	print("LK HEIST wanted", c.wanted[uid], "stars", player:GetAttribute("HeistStars"))
	player:SetAttribute("LkEscape", true) -- (landmarktour.client says it got away, as client/Police would)
	t1 = os.clock()
	while c.out[uid] ~= "escaped" and os.clock() - t1 < 60 do
		task.wait(0.5)
	end
	player:SetAttribute("LkEscape", nil)
	task.wait(1)
	print("LK HEIST ended:", c.out[uid], "paid", _G.LkTowns:snapshot(uid).save.coins - coins, "coins; the sheet says", Heists.take(Heists.BY_ID.corner, 50).coins, player:GetAttribute("HeistPrize"))
end

-- All of it by itself, so a dropped link to Studio can't stop it: the town, the jobs, every view held
-- 7 s (the rocket's whole flight as it comes round), then the bank job. LK SHOT lines give each
-- view's time, to find it among ownwindow.ps1's pictures.
local VIEWS = {
	"grandhotel,75,35,20,14", "grandhotel,95,75,20,42", "aquarium,38,24,20,6", "aquarium,26,16,-40,4", "aquarium,85,60,20,28",
	"planetarium,60,30,20,14", "planetarium,40,45,20,22", "symphony,65,30,20,12", "symphony,35,16,0,5", "spacecenter,85,30,-160,25",
}
local QUICK = false -- (landmarkbuild.py <copy> quick: only the Space Center and two launches)
local function all(player)
	local t0 = os.clock()
	repeat
		task.wait(1)
		local ok, snap = pcall(function()
			return _G.LkTowns:snapshot(player.UserId)
		end)
	until ok and snap and snap.save
	print(string.format("LK ALL the save is in after %.0f s", os.clock() - t0))
	task.wait(3)
	print("LK ALL town", pcall(town, player, 10))
	task.wait(8)
	if not QUICK then
		print("LK ALL jobs", pcall(jobs, player))
	end
	local Show = require(RS.Shared.LandmarkShow)
	local function look(v)
		player:SetAttribute("LkShot", v)
		print("LK SHOT", v, os.date("!%H:%M:%S"))
	end
	local flown, i = false, if QUICK then #VIEWS else 1
	local flights = if QUICK then 2 else 1
	while i <= #VIEWS or not flown do
		local _, left = Show.clock(workspace:GetServerTimeNow())
		if not flown and left < 14 then
			flights -= 1
			flown = flights == 0
			look("spacecenter,150,90,-160,30") -- (about the town view)
			task.wait(left + 25)
			look("spacecenter,90,40,-160,30")
			task.wait(Show.DOWN - 25 + 8)
		elseif i <= #VIEWS and (flown or left > 20) then
			look(VIEWS[i])
			i += 1
			task.wait(7)
		else
			task.wait(0.5)
		end
	end
	for _, v in if QUICK then { "star,14,3,20,0", "star,45,18,20,0", "star,260,210,20,0", "star,420,340,20,0" } else {} do
		look(v)
		task.wait(8)
	end
	look("")
	if not QUICK then
		print("LK ALL heist", pcall(heist, player))
	end
	print("LK ALL done", os.date("!%H:%M:%S"))
end

local function watch(player)
	task.spawn(all, player)
	local function on(name, f)
		player:GetAttributeChangedSignal(name):Connect(function()
			local v = player:GetAttribute(name)
			if v ~= nil then
				player:SetAttribute(name, nil)
				print("LK", name, v, pcall(f, player, v))
			end
		end)
	end
	on("LkTown", town)
	on("LkJobs", jobs)
	on("LkHeist", heist)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("LK server ready")
