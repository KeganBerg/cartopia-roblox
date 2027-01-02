--!nocheck
-- The town buildings' fine detail (client/TownDetail) in Studio, on the player's screen
-- (tools/studio/towndetailbuild.py): each view of the town without it, then with it, holding still for
-- a few seconds after it prints SURFSHOT <name>; then at night; last the speed with and without.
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

local home = workspace:WaitForChild("TownDetail")
local function show(on)
	home.Parent = if on then workspace else nil
end
local function count()
	local n = 0
	for _, d in home:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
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
local lens = 60
RunService:BindToRenderStep("FinishCam", 5001, function()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame = seeing
		cam.FieldOfView = lens
		cam.Focus = seeing * CFrame.new(0, 0, -30)
	end
end)

-- def, how far off, camera's height, round from its front (degrees), height looked at, name, lens
local VIEWS = {
	{ "glasstower", 75, 22, 30, 22, "tower" }, { "glasstower", 24, 5, 12, 5, "tower-door" }, { "glasstower", 34, 24, 20, 24, "tower-wall", 45 },
	{ "glasstower", 60, 62, 40, 42, "tower-top", 45 }, { "offices", 80, 40, 30, 32 }, { "condos", 60, 36, 30, 30, "condos", 45 },
	{ "hospital", 85, 45, 30, 34 }, { "hq", 90, 40, -30, 34 }, { "police", 40, 9, -30, 9 }, { "townhouse", 34, 12, 60, 14 },
	{ "duplex", 34, 9, 15, 7 }, { "lube", 30, 9, 15, 9 }, { "coffee", 26, 5, 15, 6 }, { "market", 30, 8, 15, 8 }, { "market", 46, 12, 160, 12, "market-back" }, { "tires", 26, 7, 15, 7 }, { "pizza", 300, 300, 30, 0, "above", 30 },
}
-- (Its floors' panels lie over the glass picture's own: shown with and without.)
local function look(v)
	local m = find(v[1])
	if not m then
		print("DETAIL no", v[1])
		return false
	end
	local at = m.Hit.Position - Vector3.new(0, m.Hit.Size.Y / 2, 0)
	local turn = (m:GetAttribute("Turn") or 0) * math.pi / 2 + math.rad(v[4])
	lens = v[7] or 60
	seeing = CFrame.lookAt(at + Vector3.new(math.sin(turn) * v[2], v[3], math.cos(turn) * v[2]), at + Vector3.new(0, v[5], 0))
	return true
end
local function shot(name)
	for _, g in gui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= tag then
			g.Enabled = false
		end
	end
	task.wait(1.5)
	print("SURFSHOT", name)
	task.wait(4)
end
task.spawn(function()
	while not player:GetAttribute("FinishReady") do
		task.wait(1)
	end
	task.wait(8)
	for _, v in VIEWS do
		if look(v) then
			task.wait(6)
			print("DETAIL parts", v[6] or v[1], count())
			for _, on in { false, true } do
				show(on)
				shot((v[6] or v[1]) .. if on then "-after" else "-before")
			end
		end
	end
	-- (Shop windows from the pavement, the backs of rooftop signs, the windows on bays and towers. And
	-- where the glass tower's uprights stand, from the street's left to right.)
	for _, v in {
		{ "coffee", 15, 4, 0, 4, "coffee-window", 50 }, { "tires", 17, 5, -10, 5, "tires-window", 50 }, { "pizza", 17, 5, 0, 5, "pizza-window", 50 }, { "market", 18, 5, -15, 4, "market-window", 50 },
		{ "coffee", 34, 22, 160, 14, "coffee-sign" }, { "market", 50, 32, 160, 20, "market-sign" }, { "tires", 34, 22, 200, 14, "tires-sign" },
		{ "townhouse", 30, 14, 20, 14, "townhouse-bay" }, { "firehouse", 45, 24, 25, 20, "firehouse-tower" }, { "glasstower", 40, 30, 0, 30, "tower-street", 40 },
	} do
		if look(v) then
			task.wait(6)
			show(true)
			shot(v[6])
		end
	end
	-- (What stands on the pavement round the coffee shop, sign height.)
	local cafe = find("coffee")
	for _, p in workspace:GetPartBoundsInRadius(cafe.Hit.Position, 30) do
		local y = p.Position.Y - cafe.Hit.Position.Y + cafe.Hit.Size.Y / 2
		if y > 3.5 and y < 11 and p.Transparency < 0.9 and not p:IsDescendantOf(cafe) and not p:IsDescendantOf(home) and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 4 then
			print("DETAIL street", p.Parent.Name .. "/" .. p.Name, p.ClassName, p.Size, p.Color:ToHex(), p.Position - cafe.Hit.Position)
		end
	end
	for _, t in workspace.Towns:GetDescendants() do
		if t:IsA("Model") and t:GetAttribute("Def") == "glasstower" and t:GetAttribute("Owner") == player.UserId then
			local at = {}
			for _, p in require(player.PlayerScripts.Client.TownDetail).plan(t) do
				if p.h > 15 and p.w < 0.3 and p.d < 0.4 and p.z > 0 then
					table.insert(at, string.format("%.1f/%.1f", p.x, p.z))
				end
			end
			table.sort(at)
			print("DETAIL uprights", t:GetAttribute("Level"), t:GetAttribute("Turn"), table.concat(at, " "))
		end
	end
	workspace:SetAttribute("SeaPhase", 0.5)
	-- (Lanterns: by the coffee shop's door, the library's posts and wall, the townhouse's, over the lube bay.)
	local NIGHTS = {
		VIEWS[1], VIEWS[3], VIEWS[6], { "condos", 110, 70, 30, 24, "condos-above", 50 }, { "coffee", 18, 4, 15, 6, "coffee-lamps" }, { "library", 38, 7, 20, 8, "library-lamps" },
		{ "townhouse", 26, 6, 30, 8, "townhouse-lamps" }, { "lube", 24, 7, 15, 10, "lube-lamps" }, { "cabin", 30, 7, 20, 7, "cabin-lamps" }, VIEWS[17],
	}
	for _, v in NIGHTS do
		if look(v) then
			task.wait(7)
			shot((v[6] or v[1]) .. "-night")
		end
	end
	workspace:SetAttribute("SeaPhase", 0.12)
	for i = 5, 9 do
		if look(NIGHTS[i]) then
			task.wait(6)
			shot((NIGHTS[i] :: any)[6] .. "-day")
		end
	end
	workspace:SetAttribute("SeaPhase", 0.12)
	for _, i in { 1, 17 } do
		look(VIEWS[i])
		task.wait(6)
		for _, on in { false, true, false, true, false, true } do
			show(on)
			task.wait(2)
			local n, from = 0, os.clock()
			while os.clock() - from < 5 do
				RunService.RenderStepped:Wait()
				n += 1
			end
			print(string.format("SURFRATE %s %s: %.1f fps", VIEWS[i][6] or VIEWS[i][1], if on then "after" else "before", n / (os.clock() - from)))
		end
	end
	show(true)
	print("SURFRUN done")
end)
