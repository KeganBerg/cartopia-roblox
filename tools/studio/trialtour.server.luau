--!nocheck
-- The story races' Studio check, server side (tools/studio/trialbuild.py puts it in a throwaway
-- build): puts the player in a car in a race's box, on its mission step, and prints twice a second
-- what the server makes of their race.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local SR = require(RS:WaitForChild("Shared"):WaitForChild("StoryRace"))
local ready = Instance.new("RemoteFunction")
ready.Name = "TtReady"
ready.Parent = RS
ready.OnServerInvoke = function(player, id)
	local GetIn = require(Server.GetIn)
	local Drive = require(Server.Drive)
	while not (_G.ttStory and _G.ttStory.quests.progress[player.UserId]) do
		task.wait(0.2)
	end
	local r = SR.byId[id]
	_G.ttStory.quests.progress[player.UserId][r.quest] = 1
	local b = r.box
	local at = Vector3.new(b.x, b.y + 4, b.z)
	local cf = CFrame.lookAt(at, at + Vector3.new(b.dx, 0, b.dz))
	player:RequestStreamAroundAsync(at, 6)
	pcall(require(Server.Landscape).prepare, at)
	player.Character.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	player.Character:PivotTo(cf)
	if not Drive.isDriving(player) then
		for _, model in { "stallion", "miata", "baron" } do
			local ok, why = GetIn.enter(player, nil, { model = model, color = "#e5654b", cf = (cf - Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.pi, 0) })
			if ok then
				break
			end
			warn("TT car", model, why)
		end
	end
	return Drive.isDriving(player)
end
task.spawn(function()
	while true do
		task.wait(0.5)
		local s = _G.ttStory
		for uid, run in if s then s.races.races else {} do
			local player = Players:GetPlayerByUserId(uid)
			local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local r = SR.byId[run.id]
			local ok, cps = pcall(function()
				return r.cps
			end)
			local cp = ok and cps and cps[run.next]
			local off = if cp and root then math.sqrt((root.Position.X - cp[1]) ^ 2 + (root.Position.Z - cp[3]) ^ 2) else -1
			print("TTSERVER", run.id, string.format("t=%.1f", workspace:GetServerTimeNow() - run.goAt), "next", run.next, "of", if ok and cps then #cps else `NO LINE {cps}`, string.format("%.0f studs off", off), "driving", player and player:GetAttribute("Driving"))
		end
	end
end)
print("TT server ready")
