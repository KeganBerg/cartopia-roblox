--!nocheck
-- Which Glass actually shimmers? Paste into Studio's command bar (or run it through the Studio MCP)
-- in a playtest: five panes in a row 30 studs ahead of the camera, a striped board, a see-through
-- part, a smoke puff and a floating label behind each. Developers report that Glass bends light
-- only by its shape, so the flat pane client/HeatHaze uses may do nothing: compare
--   1 flat block | 2 three lying cylinders | 3 stretched sphere | 4 rippled mesh, flat at its rim
--   5 no Glass (what the board should look like)
-- LEVEL: try graphics 21, 14, 10, 8 and 4 and note where the bending stops, and what goes missing
-- behind the Glass. CLEAR: how see-through (0.985 is HeatHaze's; try 0.9 and 0.95 too).
local CLEAR = 0.985
local AssetService = game:GetService("AssetService")
local old = workspace:FindFirstChild("HazeLab")
if old then
	old:Destroy()
end
local lab = Instance.new("Folder")
lab.Name = "HazeLab"
lab.Parent = workspace
local cam = workspace.CurrentCamera
local look = cam.CFrame.LookVector
local flat = Vector3.new(look.X, 0, look.Z).Unit
local mid = cam.CFrame.Position + flat * 30
local base = CFrame.lookAt(mid, mid - flat) -- faces the camera
local function part(size, cf, material, colour, t, shape)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CastShadow = true, false, false, false
	p.Shape = shape or Enum.PartType.Block
	p.Size, p.CFrame, p.Material, p.Color, p.Transparency = size, cf, material, colour, t
	p.Parent = lab
	return p
end
-- A 6 x 6 sheet with ripples that die away to nothing at its rim, so there's no edge to see.
local function ripple()
	local em = AssetService:CreateEditableMesh()
	local N, v, n = 40, {}, {}
	local function height(x, y)
		local rim = math.max(0, (1 - x * x) * (1 - y * y)) ^ 1.5
		return rim * 0.12 * math.sin(y * 16 + math.sin(x * 5) * 1.5)
	end
	for i = 0, N do
		v[i], n[i] = {}, {}
		for j = 0, N do
			local x, y = i / N * 2 - 1, j / N * 2 - 1
			local e = 0.01
			local dx = (height(x + e, y) - height(x - e, y)) / (2 * e * 3)
			local dy = (height(x, y + e) - height(x, y - e)) / (2 * e * 3)
			v[i][j] = em:AddVertex(Vector3.new(x * 3, y * 3, -height(x, y)))
			n[i][j] = em:AddNormal(Vector3.new(-dx, -dy, -1).Unit)
		end
	end
	for i = 0, N - 1 do
		for j = 0, N - 1 do
			for _, q in { { { i, j }, { i, j + 1 }, { i + 1, j + 1 } }, { { i, j }, { i + 1, j + 1 }, { i + 1, j } } } do
				local f = em:AddTriangle(v[q[1][1]][q[1][2]], v[q[2][1]][q[2][2]], v[q[3][1]][q[3][2]])
				em:SetFaceNormals(f, { n[q[1][1]][q[1][2]], n[q[2][1]][q[2][2]], n[q[3][1]][q[3][2]] })
			end
		end
	end
	local p = AssetService:CreateMeshPartAsync(Content.fromObject(em))
	p.Anchored, p.CanCollide, p.CanQuery, p.CastShadow, p.DoubleSided = true, false, false, false, true
	p.Parent = lab
	return p
end
local WHITE = Color3.new(1, 1, 1)
for k = 1, 5 do
	local at = base * CFrame.new((k - 3) * 8, 0, 0)
	local back = at * CFrame.new(0, 0, 8)
	for s = -4, 4 do
		part(Vector3.new(7, 0.4, 0.2), back * CFrame.new(0, s * 0.8, 0), Enum.Material.SmoothPlastic, if s % 2 == 0 then Color3.new(0, 0, 0) else WHITE, 0)
	end
	part(Vector3.new(1.4, 1.4, 1.4), at * CFrame.new(-1.8, 1.5, 4), Enum.Material.SmoothPlastic, Color3.new(1, 0, 0), 0.4)
	local s = part(Vector3.new(1, 1, 1), at * CFrame.new(1.8, -1.5, 4), Enum.Material.SmoothPlastic, WHITE, 1)
	Instance.new("Smoke").Parent = s
	local g = Instance.new("BillboardGui")
	g.Size, g.StudsOffset = UDim2.fromScale(3, 1), Vector3.new(-1.8, 3, 0)
	local l = Instance.new("TextLabel")
	l.Size, l.Text, l.TextScaled = UDim2.fromScale(1, 1), `LABEL {k}`, true
	l.Parent = g
	g.Parent = s
	if k == 1 then
		part(Vector3.new(6, 6, 0.2), at, Enum.Material.Glass, WHITE, CLEAR)
	elseif k == 2 then
		for c = -1, 1 do
			part(Vector3.new(6, 2, 2), at * CFrame.new(0, c * 2, 0), Enum.Material.Glass, WHITE, CLEAR, Enum.PartType.Cylinder)
		end
	elseif k == 3 then
		local p = part(Vector3.new(6, 6, 0.6), at, Enum.Material.Glass, WHITE, CLEAR)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif k == 4 then
		local ok, p = pcall(ripple)
		if ok then
			p.CFrame, p.Material, p.Color, p.Transparency = at, Enum.Material.Glass, WHITE, CLEAR
		else
			warn("ripple:", p)
		end
	end
end
print("HazeLab: 1 flat, 2 cylinders, 3 sphere, 4 ripple, 5 none")
