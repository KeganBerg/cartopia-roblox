--!nocheck
-- The crews' Studio check with two players (tools/studio/crewbuild.py puts it in a throwaway build). It
-- starts by itself once both have their towns, and prints CREWTOUR ok or FAIL for each step. It waits
-- CtPause seconds (workspace attribute, 4) between steps, for pictures.
if not game:GetService("RunService"):IsStudio() then
	return
end
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local said = Instance.new("RemoteEvent")
said.Name = "CrewTourSaid"
said.Parent = RS
local answers, n = {}, 0
said.OnServerEvent:Connect(function(player, id, ok, why)
	answers[id] = { ok = ok, why = why }
end)
local function ask(player, op, arg)
	n += 1
	local id = n
	player:SetAttribute("CtAsk", HttpService:JSONEncode({ op = op, arg = arg, n = id }))
	local t = os.clock()
	while not answers[id] and os.clock() - t < 20 do
		task.wait(0.1)
	end
	local a = answers[id] or { ok = false, why = "no answer" }
	return a.ok, a.why
end
local bad = 0
local function check(name, ok, why)
	if not ok then
		bad += 1
	end
	print(`CREWTOUR {if ok then "ok" else "FAIL"} {name} {if ok then "" else tostring(why)}`)
	task.wait(workspace:GetAttribute("CtPause") or 4)
end
local function view(player, key)
	local raw = player:GetAttribute(key)
	return if raw then HttpService:JSONDecode(raw) else nil
end
local function till(secs, fn)
	local t = os.clock()
	repeat
		local v = fn()
		if v then
			return v
		end
		task.wait(0.2)
	until os.clock() - t > secs
	return nil
end
local function at(player)
	return player.Character:GetPivot().Position
end

task.spawn(function()
	local T = till(120, function()
		return _G.CrewTour
	end)
	local two = T and till(300, function()
		local l = Players:GetPlayers()
		return #l >= 2 and T.towns:isOpen(l[1].UserId) and T.towns:isOpen(l[2].UserId) and l[1].Character and l[2].Character and l
	end)
	if not two then
		print("CREWTOUR FAIL two players with towns")
		return
	end
	task.wait(12)
	local a, b = two[1], two[2]
	for _, p in two do
		T.towns:_with(p.UserId, function()
			T.store.useGame.setState({ coins = 5000000, level = 20 })
		end)
	end
	local function crew(p, name, tag, emblem, color)
		return T.crews:create(p.UserId, { name = p.DisplayName, town = "Town", level = 20, power = 500, wins = 1, trophies = 1 }, { name = name, tag = tag, emblem = emblem, color = color, motto = "", minLevel = 1, joinMode = "open" })
	end
	local Data = require(RS.Shared.Game.data)
	local idA, whyA = crew(a, "Sunset Drifters", "SDX", Data.CLAN_EMBLEMS[2], Data.CLAN_COLORS[1])
	local idB, whyB = crew(b, "Night Riders", "NITE", Data.CLAN_EMBLEMS[4], Data.CLAN_COLORS[4])
	check("two crews", idA and idB, `{whyA} {whyB}`)

	-- Headquarters.
	local H = T.hooks.hq.deps.hq
	check("chip in 320,000", ask(a, "hqChip", 320000))
	check("open the garage", ask(a, "hqOpen", 1))
	check("open the workshop", ask(a, "hqOpen", 2))
	local short = T.hooks.hq:short(idA)
	check("the level and the fund are kept", short and short.level == 2 and short.fund == 20000, short and `{short.level} {short.fund}`)
	local saved = T.hooks.hq:toSave(a.UserId)
	check("the prizes are kept in the save", saved and saved.got and saved.got["1"] and saved.got["2"], saved and HttpService:JSONEncode(saved))
	check("go in", ask(a, "hqGo"))
	local inside = till(20, function()
		local row = T.hooks.crewRow
		return row.insideNow()[a.UserId]
	end)
	check("inside it", inside, at(a))
	check("visit the other crew's", ask(b, "hqVisit", idA))
	check("like it", ask(b, "hqLike"))

	-- Squads.
	check("squad invite", ask(a, "squadInvite", b.UserId))
	check("the invite shows", till(5, function()
		local v = view(b, "Squad")
		return v and v.asks[1]
	end))
	check("squad joined", ask(b, "squadAnswer", { by = a.UserId, yes = true }))
	check("both see the squad", view(a, "Squad") and #view(a, "Squad").list == 2 and view(b, "Squad") and #view(b, "Squad").list == 2)
	-- (The called one's card goes by itself after eight seconds: client/Squads.)
	local wasB = at(b)
	check("bring everyone to the heist", ask(a, "squadCall", "heist"))
	check("the other went by themselves", till(25, function()
		return (at(b) - wasB).Magnitude > 300
	end), at(b))
	task.wait(6)
	check("bring them to me", ask(a, "squadCall", "me"))
	check("they came", till(30, function()
		return (at(b) - at(a)).Magnitude < 80
	end), (at(b) - at(a)).Magnitude)

	-- A showdown, one straight long (crewbuild).
	local coins = {}
	for _, p in two do
		coins[p] = T.towns:save(p.UserId).coins
	end
	check("ask for a showdown", ask(a, "showdownAsk", idB))
	check("accept it", ask(b, "showdownAnswer", true))
	check("both on the grid", till(15, function()
		return T.hooks.teamUp.running(a.UserId) and T.hooks.teamUp.running(b.UserId)
	end), `{at(a)} {at(b)}`)
	check("the race is on", till(50, function()
		local v = view(a, "Showdown")
		return v and v.phase == "race"
	end))
	a:SetAttribute("CtDrive", true)
	task.wait(1.5)
	b:SetAttribute("CtDrive", true)
	local done = till(60, function()
		local v = view(a, "Showdown")
		return v and v.phase == "done" and v
	end)
	for _, p in two do
		p:SetAttribute("CtDrive", nil)
	end
	check("it ends with a score", done and done.us.pts + done.them.pts == 18, done and `{done.us.pts} {done.them.pts}`)
	local paid = {}
	for i, p in two do
		paid[i] = T.towns:save(p.UserId).coins - coins[p]
	end
	check("5,000 and 1,000 paid", math.max(paid[1], paid[2]) >= 5000 and math.min(paid[1], paid[2]) >= 1000, `{paid[1]} {paid[2]}`)

	-- The squad's own race, and leaving.
	task.wait(14)
	check("a squad race", ask(a, "squadCall", "race"))
	check("the squad is on the grid", till(20, function()
		return T.hooks.teamUp.running(a.UserId) and T.hooks.teamUp.running(b.UserId)
	end))
	check("leave the squad", ask(b, "squadLeave"))
	check("the squad is over", view(a, "Squad") == nil)
	print(`CREWTOUR done, {bad} failed`)
end)
