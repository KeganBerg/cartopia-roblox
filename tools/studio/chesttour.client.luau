--!nocheck
-- The bone chest trail's Studio check, on the player's screen (see chesttour.server.luau). Set on
-- workspace from the CLIENT:
--   ChView   a name from VIEWS : look from there with the game's screens hidden; "" gives it all back.
--            "open" is the chest once it's been opened.
--   ChNight  true : midnight, else midday
-- It prints CHESTLOG with what's in place once the spot has had six seconds to load.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 60)
local Land = require(Shared:WaitForChild("Landscape", 30))
local Cata = require(Shared:WaitForChild("Catacombs", 30))
local remote = game:GetService("ReplicatedStorage"):WaitForChild("ChGo", 60)
local gui = Instance.new("ScreenGui")
-- So nobody takes this for the game.
gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "TestBuild", 9999, false
local label = Instance.new("TextLabel")
label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), UDim2.fromOffset(260, 34)
label.BackgroundColor3, label.TextColor3 = Color3.fromHex("#b3261e"), Color3.new(1, 1, 1)
label.Font, label.TextSize, label.Text = Enum.Font.BuilderSansExtraBold, 22, "TEST BUILD"
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui", 30)

local S = Cata.SHACK
local function W(a, y, l)
	local c, s = math.cos(S.yaw), math.sin(S.yaw)
	return Vector3.new(S.x + a * c + l * s, S.y + y, S.z - a * s + l * c)
end
local function G(x, up, z)
	return Vector3.new(x, Land.sample(x, z).h + up, z)
end
-- (The spots tools/emulate/shack.luau pictures, so the two can be laid side by side.)
local VIEWS = {
	road = { G(3330, 9, 3904), G(3445, 12, 3916), 60 },
	east = { G(3640, 10, 3888), G(3440, 10, 3912), 60 },
	smoke = { G(3860, 10, 3800), Vector3.new(S.x, S.y + 70, S.z), 60 },
	gate = { G(3428, 9, 3880), G(3456, 10, 3930), 60 },
	track = { G(3556, 9, 4020), G(3640, 8, 4190), 60 },
	door = { W(0, 7, -36), W(0, 5, 0), 55 },
	chest = { W(0, 5.6, -1.5), W(0, 2.8, 7), 60 },
	inside = { W(5.5, 7, -7.5), W(-3, 4, 5), 75 },
}
VIEWS.open = VIEWS.chest

local view, fov = nil, 60
RunService:BindToRenderStep("ChView", 5000, function()
	if view then
		local c = workspace.CurrentCamera
		c.CFrame, c.FieldOfView = view, fov
		c.Focus = view * CFrame.new(0, 0, -20)
	end
end)
local hidden = {}
RunService.Heartbeat:Connect(function()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and view and g.Enabled then
			hidden[g] = true
			g.Enabled = false
		end
	end
	for _, p in if view and player.Character then player.Character:GetDescendants() else {} do
		if p:IsA("BasePart") or p:IsA("Decal") then
			p.LocalTransparencyModifier = 1
		end
	end
end)
workspace:GetAttributeChangedSignal("ChView"):Connect(function()
	local name = workspace:GetAttribute("ChView")
	local v = VIEWS[name]
	if not v then
		view = nil
		for g in hidden do
			g.Enabled = true
		end
		table.clear(hidden)
		return
	end
	view, fov = CFrame.lookAt(v[1], v[2]), v[3]
	remote:FireServer(v[1].X, v[1].Y, v[1].Z, name == "open")
	task.wait(6)
	local smoke, near = 0, 0
	for _, d in workspace:GetDescendants() do
		local at = if d:IsA("BasePart") then d.Position elseif d:IsA("ParticleEmitter") and d.Parent:IsA("BasePart") then d.Parent.Position else nil
		if at and (at - Vector3.new(S.x, S.y, S.z)).Magnitude < 40 then
			if d:IsA("ParticleEmitter") and d.Enabled then
				smoke += 1
			elseif d:IsA("BasePart") then
				near += 1
			end
		end
	end
	print(string.format("CHESTLOG %s night=%s emitters=%d shackparts=%d phone=%s", name, tostring(workspace:GetAttribute("ChNight")), smoke, near, tostring(workspace:GetAttribute("DetailTest"))))
end)
workspace:SetAttribute("DetailTest", "high")
print("CHEST client ready")
