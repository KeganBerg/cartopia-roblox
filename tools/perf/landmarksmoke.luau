-- Studio, EDIT mode (no Play, no saves), a local build of branch claude/project-thread-6n0ewy.
-- Runs client/LandmarkLife on stand-in pieces and shows a launch at a chosen moment.
-- T = seconds from liftoff to show. Call again with another T (e.g. -8, 1, 4, 52, 58).
local T = 1
local old = workspace:FindFirstChild("SmokeTowns") if old then old:Destroy() end
local oldL = workspace:FindFirstChild("Landmarks") if oldL then oldL:Destroy() end
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local LL = require(Client.LandmarkLife)
local towns = Instance.new("Folder") towns.Name = "SmokeTowns" towns.Parent = workspace
local town = Instance.new("Folder") town.Name = "T" town.Parent = towns
local bs = Instance.new("Folder") bs.Name = "Buildings" bs.Parent = town
local BASE = Vector3.new(0, 500, 0)
local function lot(def, x, pieces)
	local m = Instance.new("Model") m.Name = def
	m:SetAttribute("Def", def) m:SetAttribute("Turn", 0) m:SetAttribute("Level", 10)
	local hit = Instance.new("Part") hit.Name = "Hit" hit.Anchored = true hit.Size = Vector3.new(50, 1, 50) hit.CFrame = CFrame.new(BASE + Vector3.new(x, .5, 0)) hit.Parent = m
	for _, p in pieces do
		local kind, wx, wy, wz, size, color = table.unpack(p)
		local part = Instance.new("Part") part.Anchored = true part.Size = size part.Color = color
		part.CFrame = CFrame.new(BASE + Vector3.new(x + wx * 10, wy * 10 + size.Y / 2, wz * 10))
		part:SetAttribute("Live", string.format("%s:%g,%g,%g,0,1", kind, wx, wy, wz))
		if kind == "board" then
			local g = Instance.new("SurfaceGui") g.Face = Enum.NormalId.Back g.Parent = part
			local l = Instance.new("TextLabel") l.Size = UDim2.fromScale(1, 1) l.TextScaled = true l.Parent = g
		end
		part.Parent = m
	end
	m.Parent = bs
end
local C = Color3.fromRGB
lot("spacecenter", 0, { { "rocket", 1, .3, -1, Vector3.new(4, 28, 4), C(240, 240, 240) }, { "board", 1.6, 1, 2, Vector3.new(8, 3, .5), C(16, 20, 23) } })
lot("aquarium", 80, { { "dolphin", 0, .5, 1, Vector3.new(1.6, 1.6, 8), C(95, 143, 176) } })
lot("grandhotel", 160, { { "fountain", 0, .6, 1, Vector3.new(1, 1, 1), C(200, 160, 60) } })
lot("symphony", 240, { { "clef", 0, .2, 1, Vector3.new(1, 1, 1), C(200, 160, 60) } })
local scan, step, lives = LL.attach(towns, workspace)
scan()
local n = 0 for _ in lives do n += 1 end
local t0 = os.clock()
local errs = nil
while os.clock() - t0 < 5 do -- five seconds of it, the moment held (point the Studio camera at it first: nothing runs unseen)
	local ok, e = pcall(step, 600000 + T + (os.clock() - t0) * 0.2, 1 / 60)
	if not ok then errs = e break end
	task.wait()
end
print("SMOKE lives", n, "error", errs)
for _, d in workspace.Landmarks:GetDescendants() do
	if d:IsA("ParticleEmitter") then print("SMOKE", d.Parent.Name, d.Name, "on", d.Enabled, "rate", d.Rate) end
end
print("SMOKE rocket up", workspace.SmokeTowns.T.Buildings.spacecenter:GetChildren()[2].Position.Y - 500)
-- Now take a screenshot, camera e.g. CFrame.lookAt(Vector3.new(10, 530, 90), Vector3.new(10, 520, 0)).
-- When done: delete workspace.SmokeTowns and workspace.Landmarks; close WITHOUT saving.
