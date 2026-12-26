--!nocheck
-- TEST BUILD ONLY: stands the player where the tour's camera is, so the server streams it in.
print("FAKECHECK saves are kept in memory:", require(game:GetService("ServerScriptService"):WaitForChild("FakeStores")).Real ~= nil)
local RS = game:GetService("ReplicatedStorage")
local ev = Instance.new("RemoteEvent")
ev.Name = "AuditTour"
ev.Parent = RS
ev.OnServerEvent:Connect(function(player, at)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if at == nil then
		root.Anchored = false
		player:LoadCharacter()
		return
	end
	root.Anchored = true
	c:PivotTo(CFrame.new(at))
	pcall(player.RequestStreamAroundAsync, player, at)
end)
