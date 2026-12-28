--!nocheck
-- The Motor Museum night's Studio check, server side (tools/studio/motorbuild.py puts it in a throwaway
-- build). Set on the player from the SERVER:
--   MtAt    "a,y,l,yaw" : stood there, in the museum's block (y over its floor; yaw 0 looks at the doors)
--   MtDone  number      : that many done: closing time, the Hall of Lights, the Engine Hall, the Crash
--                         Lab, the Ring Gallery, the fake found, the car driven out
--   MtPick  true        : prints which car's the fake, and stands them before it
--   MtTurns true        : prints how many turns each sculpture needs in each round
-- and on workspace MtPhase = the hour (0.28 just before dusk, 0.5 midnight, 0 noon).
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local M = require(Shared:WaitForChild("MotorMuseum"))
local Night = require(Shared:WaitForChild("MotorNight"))

local function numbers(s)
	local t = {}
	for n in string.gmatch(tostring(s or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
local function stand(player, a, y, l, yaw)
	local x, z = M.toWorld(a, l)
	local at = Vector3.new(x, M.worldY(M.F + y) + 3.2, z)
	player:RequestStreamAroundAsync(at, 6)
	pcall(require(Server.Landscape).prepare, at)
	player.Character:PivotTo(CFrame.new(at) * CFrame.Angles(0, M.YAW + math.pi + math.rad(yaw or 0), 0))
end
local function watch(player)
	local function on(name, f)
		player:GetAttributeChangedSignal(name):Connect(function()
			local v = player:GetAttribute(name)
			if v ~= nil then
				player:SetAttribute(name, nil)
				print("MT", name, v, pcall(f, v))
			end
		end)
	end
	on("MtAt", function(v)
		local t = numbers(v)
		stand(player, t[1], t[2], t[3], t[4])
	end)
	on("MtDone", function(n)
		local night, uid = _G.MtServer, player.UserId
		local quests = night.opts.sideQuests
		local keys = { Night.CLOSING_KEY }
		for _, h in Night.HALLS do
			table.insert(keys, Night.key(h.id))
		end
		table.insert(keys, Night.FAKE_KEY)
		table.insert(keys, Night.OUT_KEY)
		if not Night.pickOf(quests.state[uid][Night.PICK_KEY]) then
			night:disguise(uid, 0)
		end
		for i, k in keys do
			if i <= n then
				quests:mark(uid, k, 1)
			end
		end
		player:SetAttribute("MotorNight", Night.encode(night:state(uid)))
	end)
	on("MtPick", function()
		local car = Night.pickOf(_G.MtServer.opts.sideQuests.state[player.UserId][Night.PICK_KEY])
		local slot = table.find(M.arrangement(M.today(DateTime.now().UnixTimestampMillis / 1000)), car)
		local s = M.SLOTS[slot]
		local len = math.sqrt(s.da * s.da + s.dl * s.dl)
		local r = M.PLINTH_R + 5
		stand(player, s.a + s.da / len * r, 0, s.l + s.dl / len * r, 0)
		return `car {car} ({M.EXHIBITS[car].name}), slot {slot}`
	end)
	on("MtTurns", function()
		local T = Night.TURNS
		for round = 1, Night.ROUNDS do
			local s = Night.shadows(player.UserId, round)
			local turns, last = {}, 0
			for i = 1, 3 do
				last = (-s.from[i] - (if round == 2 then last else 0)) % T
				turns[i] = last
			end
			print("MT round", round, "turns", table.concat(turns, ","), "more each time the light moves", table.concat({ -s.drift[1] % T, -s.drift[2] % T, -s.drift[3] % T }, ","))
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("MT server ready")
