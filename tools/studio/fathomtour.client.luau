--!nocheck
-- Fathom's Studio check, on the player's screen (see fathomtour.server.luau). Set on the player:
--   FtAt    "a,b,yaw" (yaw in degrees: 0 looks north up Lantern Street, -90 east, 90 west) : there,
--           car and all
--   FtCam   "a,y,b a,y,b" in the town's numbers : look from the first to the second; "" gives the
--           camera back
--   FtAir   seconds : that much left in the tank
-- and FTLOG prints every two seconds where they are, how fast, and what's left in the tank.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Fathom = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fathom"))

local function numbers(s)
	local t = {}
	for n in string.gmatch(tostring(s or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
player:GetAttributeChangedSignal("FtAt"):Connect(function()
	local t = numbers(player:GetAttribute("FtAt"))
	if #t < 2 then
		return
	end
	local x, z = Fathom.toWorld(t[1], t[2])
	local cf = CFrame.new(x, Fathom.Y + 4, z) * CFrame.Angles(0, math.rad(t[3] or -90), 0)
	player.Character:PivotTo(cf)
	if player:GetAttribute("Driving") then
		_G.FtClient.drive.place(cf)
	end
end)
player:GetAttributeChangedSignal("FtAir"):Connect(function()
	local n = tonumber(player:GetAttribute("FtAir"))
	if n then
		_G.FtClient.client.spend(_G.FtClient.client.air() - n)
	end
end)
local cam = nil
player:GetAttributeChangedSignal("FtCam"):Connect(function()
	local t = numbers(player:GetAttribute("FtCam"))
	cam = #t == 6 and CFrame.lookAt(Vector3.new(Fathom.X + t[1], Fathom.Y + t[2], Fathom.Z + t[3]), Vector3.new(Fathom.X + t[4], Fathom.Y + t[5], Fathom.Z + t[6])) or nil
end)
RunService:BindToRenderStep("FtCam", 5000, function()
	if cam then
		workspace.CurrentCamera.CFrame = cam
	end
end)
local frames, since = 0, os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	local dt = os.clock() - since
	local c = player.Character
	if dt < 2 or not c or not _G.FtClient then
		return
	end
	local p = c:GetPivot().Position
	local a, b = Fathom.toTown(p.X, p.Z)
	print(string.format("FTLOG town %.0f,%.1f,%.0f in=%s driving=%s speed=%.0f air=%.0f gravity=%.0f fps=%.0f", a, p.Y - Fathom.Y, b, tostring(player:GetAttribute("InFathom")), tostring(player:GetAttribute("Driving")), _G.FtClient.drive.speed(), _G.FtClient.client.air(), workspace.Gravity, frames / dt))
	frames, since = 0, os.clock()
end)
print("FT client ready")
