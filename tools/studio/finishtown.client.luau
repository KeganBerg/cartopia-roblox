--!nocheck
-- The town finishes' Studio check, on the player's screen (tools/studio/finishtownbuild.py): each view
-- of the town with its plain pieces smooth, as they were, then in their materials, holding still for a
-- few seconds after it prints SURFSHOT <name>; last the speed over the whole town.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
local gui = player:WaitForChild("PlayerGui")
tag.Parent = gui

local function finish(on)
	local n = 0
	for _, p in workspace:WaitForChild("Towns"):GetDescendants() do
		local m = p:IsA("BasePart") and p:GetAttribute("Finish")
		if m then
			p.Material = if on then Enum.Material[m] else Enum.Material.SmoothPlastic
			n += 1
		end
	end
	return n
end

local function find(def)
	for _, t in workspace.Towns:GetChildren() do
		local bs = t:FindFirstChild("Buildings")
		for _, m in if bs then bs:GetChildren() else {} do
			if m:GetAttribute("Def") == def and m:GetAttribute("Owner") == player.UserId and m:FindFirstChild("Hit") then
				return m
			end
		end
	end
	return nil
end

local seeing: CFrame? = nil
RunService:BindToRenderStep("FinishCam", 5001, function()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame = seeing
		cam.Focus = seeing * CFrame.new(0, 0, -30)
	end
end)

-- def, how far off, camera's height, round from its front (degrees), height looked at
local VIEWS = {
	{ "townhouse", 34, 9, 25, 9 }, { "cabin", 26, 8, 25, 6 }, { "cottage", 26, 8, -25, 6 }, { "library", 40, 9, 25, 9 }, { "condos", 40, 10, -25, 10 },
	{ "market", 42, 9, 25, 9 }, { "villa", 55, 14, 25, 9 }, { "cinema", 48, 10, 40, 10 }, { "garage", 50, 12, 25, 9 }, { "condos", 95, 55, 30, 0, "street" },
}
task.spawn(function()
	while not player:GetAttribute("FinishReady") do
		task.wait(1)
	end
	task.wait(8)
	print("FINISH pieces", finish(true))
	for _, v in VIEWS do
		local m = find(v[1])
		if not m then
			print("FINISH no", v[1])
			continue
		end
		local at = m.Hit.Position - Vector3.new(0, m.Hit.Size.Y / 2, 0)
		local turn = (m:GetAttribute("Turn") or 0) * math.pi / 2 + math.rad(v[4])
		seeing = CFrame.lookAt(at + Vector3.new(math.sin(turn) * v[2], v[3], math.cos(turn) * v[2]), at + Vector3.new(0, v[5], 0))
		task.wait(5)
		for _, on in { false, true } do
			finish(on)
			for _, g in gui:GetChildren() do
				if g:IsA("ScreenGui") and g ~= tag then
					g.Enabled = false
				end
			end
			task.wait(2)
			print("SURFSHOT", (v[6] or v[1]) .. if on then "-after" else "-before")
			task.wait(5)
		end
	end
	for _, on in { false, true, false, true, false, true } do
		finish(on)
		task.wait(2)
		local n, from = 0, os.clock()
		while os.clock() - from < 6 do
			RunService.RenderStepped:Wait()
			n += 1
		end
		print(string.format("SURFRATE %s: %.1f fps", if on then "after" else "before", n / (os.clock() - from)))
	end
	print("SURFRUN done")
end)
