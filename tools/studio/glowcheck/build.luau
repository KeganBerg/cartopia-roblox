-- Studio Edit-mode check of Meridian shop fronts at night (thread "Fix car clipping and glaring
-- shop windows"). Paste shopdata.luau's table as DATA (or require it from a ModuleScript), set OLD,
-- run in the command bar. OLD = true: the look before PR 533 (display backdrops Neon in their pale
-- colour, room light 1.2, window lamps 1.1, ceiling panels #fff8e1); false: the current look.
local OLD = false
local DATA = require(workspace:WaitForChild("GlowData")) -- a ModuleScript holding shopdata.luau
local L = game:GetService("Lighting")
for _, c in L:GetChildren() do if c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky") then c:Destroy() end end
L.ClockTime = 0
L.Brightness = 0.95 * 1.4
L.ExposureCompensation = math.log(1.1, 2)
L.Ambient = Color3.fromHex("#3a3450")
L.OutdoorAmbient = Color3.fromHex("#5a5880")
L.EnvironmentDiffuseScale = 0.25
L.EnvironmentSpecularScale = 0.25
L.GlobalShadows = true
L.Technology = Enum.Technology.Future
local b = Instance.new("BloomEffect"); b.Intensity = 0.9 * 0.6; b.Threshold = 1.0; b.Size = 24; b.Parent = L
local cc = Instance.new("ColorCorrectionEffect"); cc.Contrast = 0.05; cc.Saturation = -0.2; cc.Parent = L
local f = workspace:FindFirstChild("GlowCheck"); if f then f:Destroy() end
f = Instance.new("Folder"); f.Name = "GlowCheck"; f.Parent = workspace
local OLD_BACK = { ["#8a6c45"] = "#f3e3c3", ["#7a6448"] = "#f3e3c3", ["#5f7c82"] = "#dfeef0", ["#566e73"] = "#dfeef0", ["#8c5a5a"] = "#f7d9d9", ["#7a5858"] = "#f7d9d9", ["#6d6490"] = "#e8e2f5", ["#625b7c"] = "#e8e2f5" }
local displays, glasses = {}, {}
for _, p in DATA do
	local part = Instance.new("Part")
	if p.s == "Cylinder" then part.Shape = Enum.PartType.Cylinder elseif p.s == "Ball" then part.Shape = Enum.PartType.Ball elseif p.s == "Wedge" then part:Destroy(); part = Instance.new("WedgePart") end
	part.Name = p.n; part.Anchored = true; part.Size = Vector3.new(p.sz[1], p.sz[2], p.sz[3])
	part.CFrame = CFrame.new(table.unpack(p.cf))
	part.Color = Color3.fromHex(p.c)
	local ok, m = pcall(function() return (Enum.Material :: any)[p.m] end)
	part.Material = if ok and m then m else Enum.Material.SmoothPlastic
	part.Transparency = p.t or 0
	part.TopSurface = Enum.SurfaceType.Smooth; part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = false
	if p.lamp then
		-- Lit at night (client/WindowLights): street lanterns and the corner displays' backdrops.
		local hex = p.lamp
		if OLD and p.n == "Display" then hex = OLD_BACK[p.lamp] or p.lamp end
		part.Color = Color3.fromHex(hex); part.Material = Enum.Material.Neon
	end
	if p.n == "CeilingLight" and OLD then part.Color = Color3.fromHex("#fff8e1") end
	if p.light then
		local sl = Instance.new("SurfaceLight"); sl.Face = Enum.NormalId.Bottom; sl.Angle = 120
		sl.Range = math.min(p.light.range, 19); sl.Brightness = if OLD then 1.2 else p.light.b
		sl.Color = Color3.fromHex(p.light.c); sl.Shadows = false; sl.Parent = part
		for _, a in p.light.front do
			local at = Instance.new("Attachment")
			at.Position = part.CFrame:PointToObjectSpace(Vector3.new(a[1], a[2], a[3]))
			local pl = Instance.new("PointLight"); pl.Range = p.light.fr; pl.Brightness = if OLD then 1.1 else 0.55
			pl.Color = Color3.fromHex(p.light.c); pl.Shadows = false; pl.Parent = at; at.Parent = part
		end
	end
	if p.n == "Display" then table.insert(displays, part) end
	if p.n == "Glass" then table.insert(glasses, part) end
	part.Parent = f
end
-- Camera: out on the street in front of a corner display, at standing height, looking at the shops.
local d = displays[1]
local g, best = nil, math.huge
for _, x in glasses do local dd = (x.Position - d.Position).Magnitude if dd < best then g, best = x, dd end end
local out = (g.Position - d.Position) * Vector3.new(1, 0, 1)
out = out.Unit
local cam = workspace.CurrentCamera
cam.FieldOfView = 60
cam.CFrame = CFrame.lookAt(g.Position + out * 55 + Vector3.new(0, 3, 0), g.Position + Vector3.new(0, -1, 0))
print("GlowCheck built", if OLD then "OLD" else "NEW", #DATA, "pieces")
