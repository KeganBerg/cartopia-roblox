--!nocheck
-- The Motor Museum night's Studio check, on the player's screen (see motortour.server.luau). Set on the
-- player:
--   MtCam   "a,y,l a,y,l" : look from the first to the second, in the museum's block; "" gives the
--           camera back
-- and MTLOG prints every two seconds where they are and how far they've got.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local M = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MotorMuseum"))
local cam = nil
player:GetAttributeChangedSignal("MtCam"):Connect(function()
	local t = {}
	for n in string.gmatch(tostring(player:GetAttribute("MtCam") or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	cam = nil
	if #t == 6 then
		local ax, az = M.toWorld(t[1], t[3])
		local bx, bz = M.toWorld(t[4], t[6])
		cam = CFrame.lookAt(Vector3.new(ax, M.worldY(M.F + t[2]), az), Vector3.new(bx, M.worldY(M.F + t[5]), bz))
	end
end)
RunService:BindToRenderStep("MtCam", 5000, function()
	if cam then
		workspace.CurrentCamera.CFrame = cam
	end
end)
local frames, worst, since = 0, 0, os.clock()
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	worst = math.max(worst, dt)
	local gone = os.clock() - since
	local c = player.Character
	if gone < 2 or not c then
		return
	end
	local p = c:GetPivot().Position
	local a, l = M.toBlock(p.X, p.Z)
	print(string.format("MTLOG at %.0f,%.1f,%.0f hall=%s night=%s in=%s driving=%s fps=%.0f worst=%.0fms", a, p.Y - M.worldY(M.F), l, tostring(M.hallAt(a, l)), tostring(player:GetAttribute("MotorNight")), tostring(player:GetAttribute("InMotorNight")), tostring(player:GetAttribute("Driving")), frames / gone, worst * 1000))
	frames, worst, since = 0, 0, os.clock()
end)
print("MT client ready")
