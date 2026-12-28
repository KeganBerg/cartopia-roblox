--!nocheck
-- Blackgull's Studio check, on the player's screen (see prisontour.server.luau). Set on the player:
--   PrCam   "u,y,v u,y,v" in the island's numbers : look from the first to the second; "" gives the
--           camera back
-- and PRLOG prints every two seconds where they are and how far the quest has got.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Gull = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Blackgull"))
local cam = nil
player:GetAttributeChangedSignal("PrCam"):Connect(function()
	local t = {}
	for n in string.gmatch(tostring(player:GetAttribute("PrCam") or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	cam = nil
	if #t == 6 then
		local ax, az = Gull.fromIsland(t[1], t[3])
		local bx, bz = Gull.fromIsland(t[4], t[6])
		cam = CFrame.lookAt(Vector3.new(ax, t[2], az), Vector3.new(bx, t[5], bz))
	end
end)
RunService:BindToRenderStep("PrCam", 5000, function()
	if cam then
		workspace.CurrentCamera.CFrame = cam
	end
end)
local frames, since = 0, os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	local dt = os.clock() - since
	local c = player.Character
	if dt < 2 or not c then
		return
	end
	local p = c:GetPivot().Position
	local u, v = Gull.toIsland(p.X, p.Z)
	print(string.format("PRLOG island %.0f,%.1f,%.0f quest=%s driving=%s fps=%.0f", u, p.Y, v, tostring(player:GetAttribute("Blackgull")), tostring(player:GetAttribute("Driving")), frames / dt))
	frames, since = 0, os.clock()
end)
print("PR client ready")
