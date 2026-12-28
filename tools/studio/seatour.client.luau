--!nocheck
-- The sea's Studio check, on the player's screen (see seatour.server.luau). Set on workspace from the
-- SERVER or the client:
--   SeaCam    "x,y,z x,y,z" : look from the first to the second; "" gives the camera back
--   SeaNudge  studs the camera is moved sideways, to see whether two pictures differ (flicker)
--   SeaTop    studs: the open sea and its fading strips moved there (Island.SEA_TOP), to find the
--             height the Terrain's water is drawn at
--   SeaWave   the Terrain water's wave size
-- and SEALOG prints every two seconds where they are, the sea's sheets and the frame rate.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local cam = nil
workspace:GetAttributeChangedSignal("SeaCam"):Connect(function()
	local t = {}
	for n in string.gmatch(tostring(workspace:GetAttribute("SeaCam") or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	cam = if #t == 6 then CFrame.lookAt(Vector3.new(t[1], t[2], t[3]), Vector3.new(t[4], t[5], t[6])) else nil
end)
RunService:BindToRenderStep("SeaCam", 5000, function()
	if cam then
		local c = workspace.CurrentCamera
		c.CFrame = cam * CFrame.new(workspace:GetAttribute("SeaNudge") or 0, 0, 0)
		c.Focus = c.CFrame * CFrame.new(0, 0, -40) -- (lamps are drawn round the focus)
	end
end)
workspace:GetAttributeChangedSignal("SeaTop"):Connect(function()
	local f = workspace:FindFirstChild("MangoKeySea")
	local top, now = workspace:GetAttribute("SeaTop"), nil
	for _, p in f and f:GetChildren() or {} do
		if p.Transparency > 0 then
			now = p.Position.Y
		end
	end
	for _, p in f and f:GetChildren() or {} do
		if now and math.abs(p.Position.Y - now) < 0.01 then
			p.Position = Vector3.new(p.Position.X, top - p.Size.Y / 2, p.Position.Z)
		end
	end
end)
workspace:GetAttributeChangedSignal("SeaWave"):Connect(function()
	workspace.Terrain.WaterWaveSize = workspace:GetAttribute("SeaWave")
end)
local frames, since = 0, os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	local dt = os.clock() - since
	local c = player.Character
	if dt < 2 or not c then
		return
	end
	local p, sea = c:GetPivot().Position, 0
	for _, f in workspace:GetChildren() do
		if f:IsA("Folder") and f:FindFirstChild("SeaFar") then
			sea = #f:GetChildren()
		end
	end
	print(string.format("SEALOG at %.0f,%.0f,%.0f island=%s seas=%d fps=%.0f", p.X, p.Y, p.Z, tostring(player:GetAttribute("OnIsland")), sea, frames / dt))
	frames, since = 0, os.clock()
end)
print("SEA client ready")
