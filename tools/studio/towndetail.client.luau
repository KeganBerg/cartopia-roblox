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

local RECHECK = false
-- def, how far off, camera's height, round from its front (degrees), height looked at, name, lens
local VIEWS = {
	{ "pizza", 300, 300, 30, 0, "above", 30 },
	{ "house", 30, 9, 20, 5, "house-yard" }, { "cottage", 32, 10, 20, 5, "cottage-yard" }, { "townhouse", 30, 9, 30, 6, "townhouse-yard" },
	{ "coffee", 24, 6, 20, 5, "coffee-front" }, { "pizza", 24, 7, 25, 6, "pizza-front" }, { "market", 34, 9, 20, 6, "market-front" },
	{ "house", 28, 9, 150, 5, "house-back" }, { "coffee", 26, 8, 200, 5, "coffee-back" }, { "pizza", 26, 8, 200, 5, "pizza-back" },
	{ "tires", 26, 8, 160, 5, "tires-back" }, { "lube", 26, 8, 200, 5, "lube-back" }, { "library", 34, 9, 110, 6, "library-side" }, { "police", 34, 9, 110, 6, "police-side" },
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
	-- (Only the spots put right after the last look: about 5 minutes.)
	if RECHECK then
		for _, v in {
			{ "house", 17, 8, 15, 5, "house-plants", 50 }, { "cottage", 24, 9, 20, 5, "cottage-plants", 50 }, { "pizza", 18, 7, 20, 6, "pizza-plants", 50 }, { "townhouse", 30, 14, 20, 12, "townhouse-plants", 50 },
			{ "coffee", 18, 12, 10, 11, "icicles", 45 }, { "market", 40, 16, 15, 14, "market-icicles", 50 }, { "townhouse", 26, 26, 290, 24, "townhouse-roof", 50 }, { "library", 40, 13, 15, 12, "library-front", 50 },
			{ "coffee", 26, 20, 165, 16, "coffee-sign-back", 50 }, { "market", 42, 34, 165, 30, "market-sign-back", 50 }, { "lube", 24, 8, 190, 5, "lube-back", 55 }, { "lube", 28, 12, 15, 11, "lube-front", 50 },
			{ "bench", 18, 9, 20, 2, "bench", 50 }, { "busstop", 26, 20, 200, 12, "busstop-back", 50 }, { "picnic", 18, 11, 20, 3, "picnic", 50 }, { "pond", 46, 26, 25, 2, "pond", 50 }, { "pond", 24, 9, 25, 3, "pond-hedge", 50 },
			{ "playground", 38, 17, 20, 4, "playground", 50 }, { "fountain", 26, 18, 25, 5, "fountain", 50 }, { "tree", 28, 12, 20, 6, "tree", 50 }, { "statue", 24, 12, 20, 5, "statue", 50 },
		} do
			if look(v) then
				task.wait(3)
				shot(v[6])
			end
		end
		for _, t in workspace.Towns:GetChildren() do
			if t:GetAttribute("Owner") == player.UserId and t:FindFirstChild("Roads") then
				for _, tile in t.Roads:GetChildren() do
					local x, y, z, turn = string.match(tile:GetAttribute("Stands") or "", "sign,([^,]+),([^,]+),([^,]+),([^,;]+)")
					if x then
						local at = CFrame.new(tonumber(x), tonumber(y), tonumber(z)) * CFrame.Angles(0, tonumber(turn), 0)
						for _, far in { 8, 30 } do
							lens = if far == 8 then 50 else 20
							seeing = CFrame.lookAt((at * CFrame.new(far * 0.4, 6, -far * 0.9)).Position, (at * CFrame.new(0, 6, 0)).Position)
							task.wait(2)
							shot("speed-sign-" .. far)
						end
						break
					end
				end
			end
		end
		workspace:SetAttribute("SeaPhase", 0.5)
		for _, v in {
			VIEWS[1], { "coffee", 18, 4, 15, 6, "coffee-lamps" }, { "library", 38, 7, 20, 8, "library-lamps" }, { "lube", 24, 7, 15, 10, "lube-lamps" }, { "pizza", 20, 5, 10, 6, "pizza-lamps" },
			{ "firehouse", 45, 14, 40, 12, "firehouse" }, { "police", 50, 30, 160, 10, "police-back" }, { "victorian", 36, 12, 20, 12, "purple-house" }, { "house", 20, 8, 5, 7, "house" }, { "hospital", 80, 40, 20, 30, "hospital" },
		} do
			if look(v) then
				task.wait(5)
				shot(v[6] .. "-night")
			end
		end
		print("DETAIL parts", count())
		print("SURFRUN done")
		return
	end
	for _, v in VIEWS do
		if look(v) then
			task.wait(6)
			print("DETAIL parts", v[6] or v[1], count())
			for _, on in { true } do -- (false too: without it, to compare)
				show(on)
				shot((v[6] or v[1]) .. if on then "-after" else "-before")
			end
		end
	end
	-- (Snow and icicles close up, smoke from a chimney, people in the windows: each held longer.)
	show(true)
	for _, v in {
		{ "pizza", 15, 11, 15, 9, "awning-snow", 45 }, { "coffee", 14, 12, 10, 11, "icicles", 40 }, { "townhouse", 40, 24, 30, 24, "smoke", 45 },
		{ "house", 20, 8, 5, 7, "people-house", 50 }, { "townhouse", 26, 14, 20, 13, "people-townhouse", 50 }, { "pizza", 22, 9, 5, 9, "people-pizza", 50 },
	} do
		if look(v) then
			task.wait(8)
			shot(v[6])
			task.wait(5)
			shot(v[6] .. "-2")
		end
	end
	-- Street furniture: one of each kind, its front and its back.
	local stands = {}
	local function street(name, off, high, round, tail)
		local at = stands[name]
		if not at then
			print("DETAIL no stand", name)
			return
		end
		local a = math.rad(round)
		-- (A front is at -z.)
		local eye = at * CFrame.new(math.sin(a) * off, high, -math.cos(a) * off)
		lens = 50
		seeing = CFrame.lookAt(eye.Position, (at * CFrame.new(0, if string.find(name, "^lamp") then high * 0.9 else 2.6, 0)).Position)
		task.wait(1.5)
		shot("street-" .. name .. tail)
	end
	for _, t in workspace.Towns:GetChildren() do
		if t:GetAttribute("Owner") == player.UserId and t:FindFirstChild("Roads") then
			for _, tile in t.Roads:GetChildren() do
				for _, one in string.split(tile:GetAttribute("Stands") or "", ";") do
					local kind, x, y, z, turn = string.match(one, "^(%w+),([^,]+),([^,]+),([^,]+),([^,]+)$")
					if kind and not stands[kind] then
						stands[kind] = CFrame.new(tonumber(x), tonumber(y), tonumber(z)) * CFrame.Angles(0, tonumber(turn), 0)
					end
				end
				for _, lamp in tile:GetChildren() do
					if lamp.Name == "StreetLamp" then
						stands["lamp" .. lamp:GetAttribute("Kind")] = lamp:GetPivot()
					end
				end
			end
		end
	end
	for _, k in { "sign", "bin", "news", "mail", "planter", "box", "meter", "bikes", "bollards", "hydrant" } do
		street(k, 8, 5, 25, "-front")
		if k ~= "bikes" and k ~= "bollards" and k ~= "hydrant" then
			street(k, 8, 5, 155, "-back")
		end
	end
	for _, k in { "lampcobra", "lamplantern", "lampglobe" } do
		street(k, 13, 13, 30, "")
	end
	for _, v in { { "bench", 18, 7, 200, 2, "bench", 50 }, { "busstop", 30, 16, 160, 9, "busstop-back", 50 }, { "billboard", 40, 16, 155, 15, "billboard-back", 50 }, { "picnic", 20, 9, 20, 3, "picnic", 50 } } do
		if look(v) then
			task.wait(3)
			shot(v[6])
		end
	end
	-- The parks: leaves, flowers, the flag (twice, to see it move), and the plain pieces gone.
	local PARKS = {
		{ "pond", 46, 26, 25, 2, "pond", 50 }, { "playground", 38, 17, 20, 4, "playground", 50 }, { "flagpole", 16, 27, 15, 24.5, "flag", 45 }, { "flagpole", 16, 27, 15, 24.5, "flag-2", 45 },
		{ "flowers", 15, 10, 25, 2, "flowers", 45 }, { "hedge", 20, 9, 30, 3, "hedge", 45 }, { "clocktower", 36, 24, 25, 19, "clocktower", 50 }, { "statue", 22, 9, 20, 5, "statue", 50 },
		{ "gazebo", 30, 15, 25, 10, "gazebo", 50 }, { "fountain", 28, 18, 25, 6, "fountain", 50 }, { "tree", 28, 12, 20, 8, "tree", 45 }, { "arch", 32, 13, 20, 10, "arch", 45 }, { "hotdog", 22, 11, 20, 7, "hotdog", 45 }, { "fence", 22, 7, 20, 3, "fence", 50 },
	}
	for _, v in PARKS do
		if look(v) then
			task.wait(3)
			shot("park-" .. v[6])
		end
	end
	local folk = workspace:FindFirstChild("WindowPeople")
	print("DETAIL people", folk and #folk:GetChildren())
	workspace:SetAttribute("SeaPhase", 0.5)
	-- (Lanterns: by the coffee shop's door, the library's posts and wall, over the lube bay. Windows amber, not white.)
	local NIGHTS = {
		VIEWS[1], { "coffee", 18, 4, 15, 6, "coffee-lamps" }, { "library", 38, 7, 20, 8, "library-lamps" }, { "lube", 24, 7, 15, 10, "lube-lamps" },
		{ "pizza", 20, 5, 10, 6, "pizza-lamps" }, { "firehouse", 45, 14, 40, 12, "firehouse" }, { "house", 20, 8, 5, 7, "people-house", 50 }, { "police", 50, 30, 160, 10, "police-back" },
	}
	for _, v in NIGHTS do
		if look(v) then
			task.wait(7)
			shot((v[6] or v[1]) .. "-night")
		end
	end
	for _, k in { "lampcobra", "lamplantern", "lampglobe", "sign" } do
		street(k, if k == "sign" then 8 else 16, if k == "sign" then 5 else 12, 30, "-night")
	end
	workspace:SetAttribute("SeaPhase", 0.12)
	for _, i in { 1, 3 } do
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
