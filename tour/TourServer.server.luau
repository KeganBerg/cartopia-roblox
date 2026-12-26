--!nocheck
-- TEST BUILD ONLY: stands the player where the tour's camera is, so the server streams it in.
local RS = game:GetService("ReplicatedStorage")
local ev = Instance.new("RemoteEvent")
ev.Name = "AuditTour"
ev.Parent = RS
ev.OnServerEvent:Connect(function(player, x, y, z, lx, lz)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if x == nil then
		root.Anchored = false
		player:LoadCharacter()
		return
	end
	root.Anchored = true
	local at = Vector3.new(x, y + 3, z)
	c:PivotTo(CFrame.lookAt(at, Vector3.new(lx, y + 3, lz)))
	pcall(player.RequestStreamAroundAsync, player, at)
end)
