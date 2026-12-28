--!nocheck
-- The sea's Studio check, on the player's screen (see seatour.server.luau). Set on workspace from the
-- SERVER or the client:
--   SeaCam    "x,y,z x,y,z" : look from the first to the second; "" gives the camera back
--   SeaNudge  studs the camera is moved sideways, to see whether two pictures differ (flicker)
--   SeaWave   the Terrain water's wave size
--   SeaSpeed, SeaReflect, SeaClear  the water's wave speed, reflectance and transparency
--   SeaColor  "#water #sea" : the water's colour and the open sea's
--   SeaBed    "#mid #deep" : the lagoon floor's two colours (Snow, Salt)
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
workspace:GetAttributeChangedSignal("SeaWave"):Connect(function()
	workspace.Terrain.WaterWaveSize = workspace:GetAttribute("SeaWave")
end)
for name, prop in { SeaSpeed = "WaterWaveSpeed", SeaReflect = "WaterReflectance", SeaClear = "WaterTransparency" } do
	workspace:GetAttributeChangedSignal(name):Connect(function()
		workspace.Terrain[prop] = workspace:GetAttribute(name)
	end)
end
local function paint(water, sea)
	workspace.Terrain.WaterColor = Color3.fromHex(water)
	for _, p in workspace:FindFirstChild("MangoKeySea") and workspace.MangoKeySea:GetChildren() or {} do
		p.Color = Color3.fromHex(sea)
	end
end
workspace:GetAttributeChangedSignal("SeaColor"):Connect(function()
	local a, b = string.match(workspace:GetAttribute("SeaColor"), "(#%x+) (#%x+)")
	paint(a, b)
end)
workspace:GetAttributeChangedSignal("SeaBed"):Connect(function()
	local a, b = string.match(workspace:GetAttribute("SeaBed"), "(#%x+) (#%x+)")
	workspace.Terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromHex(a))
	workspace.Terrain:SetMaterialColor(Enum.Material.Salt, Color3.fromHex(b))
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
