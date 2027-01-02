--!nocheck
-- Repaving in real play, in Studio (tools/studio/repavebuild.py): says where to click, and holds still
-- for a picture after each SURFSHOT <name>.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
tag.Parent = gui

local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local RoadCare = require(Client:WaitForChild("RoadCare"))
local Hud = require(Client:WaitForChild("Hud"))
local Town = require(Client:WaitForChild("Town"))
local Detail = workspace:WaitForChild("TownDetail")

local seeing, lens = nil, 60
RunService:BindToRenderStep("RepaveCam", 5001, function()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame, cam.FieldOfView, cam.Focus = seeing, lens, seeing * CFrame.new(0, 0, -30)
	end
end)

local function shot(name, hold)
	print("SURFSHOT", name)
	task.wait(hold or 4)
end
local function button(name)
	for _, g in gui:GetDescendants() do
		if g:IsA("GuiButton") and g.Visible and (g.Name == name or (g.Parent and g.Parent.Name == name)) and g.AbsoluteSize.X > 40 and not g:FindFirstAncestorOfClass("BillboardGui") then
			return g
		end
	end
	return nil
end
-- Waits for a real click to have done something; says so either way.
local function click(what, at, happened, instead)
	print("CLICK", what, math.round(at.X), math.round(at.Y))
	local t = os.clock()
	while os.clock() - t < 40 do
		if happened() then
			print("CLICKED", what)
			return
		end
		task.wait(0.1)
	end
	print("MISSED", what)
	instead()
end
local function middle(b)
	-- (In the window's pixels, its top bar counted.)
	local inset = game:GetService("GuiService"):GetGuiInset()
	return b.AbsolutePosition + b.AbsoluteSize / 2 + inset
end
local function crewing()
	return workspace:FindFirstChild("RoadCrew") ~= nil
end
local function rate(name)
	local n, t = 0, os.clock()
	while os.clock() - t < 4 do
		RunService.RenderStepped:Wait()
		n += 1
	end
	local parts = 0
	for _, d in Detail:GetDescendants() do
		parts += if d:IsA("BasePart") then 1 else 0
	end
	print("REPAVE fps", name, math.round(n / 4), "detail parts", parts)
end

task.spawn(function()
	while not player:GetAttribute("FinishReady") do
		task.wait(1)
	end
	task.wait(10)
	local list = RoadCare.worn()
	local f = Town.folder()
	print("REPAVE roads", f and f:FindFirstChild("Roads") and #f.Roads:GetChildren() or 0, "worn", #list)
	if #list == 0 then
		print("SURFRUN done")
		return
	end

	-- The bubble, in the town view.
	local bubble
	for _ = 1, 20 do
		local holder = gui:FindFirstChild("RepaveBubble")
		bubble = holder and holder:FindFirstChild("Repave")
		if bubble and bubble.Enabled then
			break
		end
		task.wait(0.5)
	end
	print("REPAVE bubble", bubble ~= nil and bubble.Enabled)
	shot("town-view")
	if bubble and bubble.Enabled and bubble.Adornee then
		local at, seen = workspace.CurrentCamera:WorldToViewportPoint(bubble.Adornee.Position + Vector3.new(0, 5, 0))
		print("REPAVE bubble on screen", seen)
		click("bubble", at, function()
			return button("Repave") ~= nil
		end, function()
			Hud.open("repave", list[1].key)
		end)
	else
		Hud.open("repave", list[1].key)
	end
	task.wait(1.5)
	shot("menu")
	-- One stretch.
	local b = button("Repave")
	if b then
		click("REPAVE button", middle(b), crewing, function()
			Hud.close()
			RoadCare.repave(list[1].key)
		end)
	end
	local t = os.clock()
	while not crewing() and os.clock() - t < 5 do
		task.wait()
	end
	print("REPAVE crew out after", math.round((os.clock() - t) * 10) / 10)
	shot("crew-town-view", 7)
	shot("after-town-view")
	print("REPAVE worn now", #RoadCare.worn())

	-- Tapping a worn stretch itself: the one nearest the middle of the screen.
	local cam, near, best = workspace.CurrentCamera, math.huge, nil
	for _, s in RoadCare.worn() do
		local p, seen = cam:WorldToViewportPoint(s.road.Position)
		local v = Vector2.new(p.X, p.Y)
		local d = (v - cam.ViewportSize / 2).Magnitude
		if seen and v.Y > 120 and v.Y < cam.ViewportSize.Y * 0.75 and d < near then
			near, best = d, { s = s, at = v }
		end
	end
	if best then
		click("worn road", best.at, function()
			return button("Repave") ~= nil
		end, function()
			Hud.open("repave", best.s.key)
		end)
		task.wait(1.5)
		shot("menu-from-road")
		local x = button("Close")
		pcall(Hud.close)
		print("REPAVE close button", x ~= nil)
	end
	task.wait(1)

	-- The worn roads up close, as somebody walking or driving sees them.
	for i = 1, math.min(3, #RoadCare.worn()) do
		local s = RoadCare.worn()[i]
		seeing = CFrame.lookAt(s.road.Position + Vector3.new(11, 6, 9), s.road.Position)
		task.wait(4)
		shot("worn-" .. i)
	end
	local s = RoadCare.worn()[1]
	if s then
		seeing = CFrame.lookAt(s.road.Position + Vector3.new(55, 40, 45), s.road.Position)
		task.wait(4)
		shot("worn-street")
		rate("street by day")
		workspace:SetAttribute("SeaPhase", 0.5)
		task.wait(4)
		shot("worn-street-night")
		workspace:SetAttribute("SeaPhase", 0.12)
		task.wait(3)
		-- Its crew, up close, right through.
		seeing = CFrame.lookAt(s.road.Position + Vector3.new(15, 8, 13), s.road.Position + Vector3.new(0, 1.5, 0))
		task.wait(3)
		RoadCare.repave(s.key)
		local t0 = os.clock()
		while not crewing() and os.clock() - t0 < 5 do
			task.wait()
		end
		task.wait(1.6)
		shot("crew-close-1", 1.5)
		shot("crew-close-2", 1.5)
		rate("crew out")
		shot("fresh-close")
	end

	-- All the rest, with its button.
	seeing = nil
	task.wait(3)
	local left = RoadCare.worn()
	print("REPAVE before all", #left)
	if #left > 1 then
		Hud.open("repave", left[1].key)
		task.wait(1.5)
		local all = button("RepaveAll")
		print("REPAVE ALL there", all ~= nil)
		if all then
			click("REPAVE ALL button", middle(all), crewing, function()
				Hud.close()
				RoadCare.repave()
			end)
		end
		task.wait(1.5)
		shot("all-crews", 8)
	end
	print("REPAVE worn at the end", #RoadCare.worn(), "crews left", crewing())
	shot("all-done")
	print("SURFRUN done")
end)
