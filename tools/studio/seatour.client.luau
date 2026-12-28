--!nocheck
-- The sea's Studio check, on the player's screen (see seatour.server.luau). Set on workspace from the
-- SERVER or the client:
--   SeaCam    "x,y,z x,y,z" : look from the first to the second; "" gives the camera back
--   SeaNudge  studs the camera is moved sideways, to see whether two pictures differ (flicker)
--   SeaTop    studs: the open sea and its fading strips moved there (Island.SEA_TOP), to find the
--             height the Terrain's water is drawn at
--   SeaWave   the Terrain water's wave size
--   SeaSpeed, SeaReflect, SeaClear  the water's wave speed, reflectance and transparency
--   SeaColor  "#water #sea" : the water's colour and the open sea's
--   SeaLook   "live", "clear", "glass" or "lively": a whole kind of water at once (LOOKS below)
--   SeaStyle  how the open sea meets the Terrain's water: "none", "thin" (strips with next to no
--             side) or "gradient" (one smooth fade a side)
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
for name, prop in { SeaSpeed = "WaterWaveSpeed", SeaReflect = "WaterReflectance", SeaClear = "WaterTransparency" } do
	workspace:GetAttributeChangedSignal(name):Connect(function()
		workspace.Terrain[prop] = workspace:GetAttribute(name)
	end)
end
local function paint(water, sea)
	workspace.Terrain.WaterColor = Color3.fromHex(water)
	for _, name in { "MangoKeySea", "SeaStyle" } do
		for _, p in workspace:FindFirstChild(name) and workspace[name]:GetChildren() or {} do
			p.Color = Color3.fromHex(sea)
		end
	end
end
workspace:GetAttributeChangedSignal("SeaColor"):Connect(function()
	local a, b = string.match(workspace:GetAttribute("SeaColor"), "(#%x+) (#%x+)")
	paint(a, b)
end)
-- (wave size, wave speed, reflectance, transparency, water, open sea)
local LOOKS = {
	live = { 0.08, 6, 0.45, 0.45, "#1ea7b8", "#188ca2" },
	clear = { 0.12, 8, 0.25, 0.7, "#19b3bd", "#1494a6" },
	glass = { 0.05, 5, 0.8, 0.6, "#1796ab", "#148399" },
	lively = { 0.3, 10, 0.5, 0.5, "#1ea7b8", "#188ca2" },
}
workspace:GetAttributeChangedSignal("SeaLook"):Connect(function()
	local l, t = LOOKS[workspace:GetAttribute("SeaLook")], workspace.Terrain
	t.WaterWaveSize, t.WaterWaveSpeed, t.WaterReflectance, t.WaterTransparency = l[1], l[2], l[3], l[4]
	paint(l[5], l[6])
	print("SEA look", workspace:GetAttribute("SeaLook"))
end)
local Island = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Island"))
local style = nil
workspace:GetAttributeChangedSignal("SeaStyle"):Connect(function()
	if style then
		style:Destroy()
		style = nil
	end
	local how, sea = workspace:GetAttribute("SeaStyle"), workspace:FindFirstChild("MangoKeySea")
	if how == "none" or not sea then
		return
	end
	style = Instance.new("Folder")
	style.Name = "SeaStyle"
	local E = Island.terrainEdge()
	local W = { x0 = 256, x1 = 136, z0 = 224, z1 = 176 }
	local color = sea:FindFirstChild("Sea").Color
	local function slab(x0, x1, z0, z1, top, clear)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color, p.Reflectance, p.Transparency = color, 0.05, clear
		p.Size = Vector3.new(x1 - x0, 0.05, z1 - z0)
		p.CFrame = CFrame.new((x0 + x1) / 2, top, (z0 + z1) / 2)
		p.Parent = style
		return p
	end
	if how == "thin" then
		local N = 16
		local function inset(k)
			local f = k / N
			return E.x0 + W.x0 * f, E.x1 - W.x1 * f, E.z0 + W.z0 * f, E.z1 - W.z1 * f
		end
		for k = 1, N do
			local a0, a1, b0, b1 = inset(k - 1)
			local c0, c1, d0, d1 = inset(k)
			local t = k / (N + 1)
			local clear = t * t * (3 - 2 * t)
			local mx = (a0 + a1) / 2
			local mz = (b0 + b1) / 2
			for _, r in { { a0, c0, b0, mz }, { a0, c0, mz, b1 }, { c1, a1, b0, mz }, { c1, a1, mz, b1 }, { c0, mx, b0, d0 }, { mx, c1, b0, d0 }, { c0, mx, d1, b1 }, { mx, c1, d1, b1 } } do
				slab(r[1], r[2], r[3], r[4], 0.15, clear)
			end
		end
	else
		-- (Each half of a side: its fade runs across it. Both sides' fades cross in the corners.)
		local function fade(x0, x1, z0, z1, top, rot)
			local p = slab(x0, x1, z0, z1, top, 1)
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Top
			g.CanvasSize = Vector2.new(512, 512)
			g.LightInfluence = 1
			g.MaxDistance = 0
			g.ClipsDescendants = true
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = color
			f.Parent = g
			local u = Instance.new("UIGradient")
			u.Rotation = rot
			local keys = {}
			for i = 0, 10 do
				local t = i / 10
				table.insert(keys, NumberSequenceKeypoint.new(t, t * t * (3 - 2 * t)))
			end
			u.Transparency = NumberSequence.new(keys)
			u.Parent = f
			g.Parent = p
			p:SetAttribute("Side", `{x0},{z0} rot {rot}`)
		end
		-- (A top face's canvas: its x runs along... tried both ways in SeaTurn if a fade runs wrong.)
		local turn = workspace:GetAttribute("SeaTurn") or 0
		local mz, mx = (E.z0 + E.z1) / 2, (E.x0 + E.x1) / 2
		for _, h in { { E.z0, mz }, { mz, E.z1 } } do
			fade(E.x0, E.x0 + W.x0, h[1], h[2], 0.15, 0 + turn)
			fade(E.x1 - W.x1, E.x1, h[1], h[2], 0.15, 180 + turn)
		end
		for _, h in { { E.x0, mx }, { mx, E.x1 } } do
			fade(h[1], h[2], E.z0, E.z0 + W.z0, 0.25, 90 + turn)
			fade(h[1], h[2], E.z1 - W.z1, E.z1, 0.25, 270 + turn)
		end
	end
	style.Parent = workspace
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
