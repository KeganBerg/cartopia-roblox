--!nocheck
-- The crate openings' Studio check, on the player's screen (built by cratebuild.py). It answers the
-- crate remote itself, so nothing is bought. Set on the player, on the client:
--   CrAuto  all of it runs on its own half a minute after Play (stills, then frame rates): true
--           starts it at once, false stops it from starting
--   CrGo    "street gold ..." : opens those and prints how evenly the frames come ("all" for each)
--   CrShow  "gold 0.2" : opens one and stops it 0.2 seconds after its prize lands (after the burst
--           it can be below 0); "ten 0.2" stops a ×10 run's first; "results" is the ×10 results;
--           "idle-gold" is a crate waiting with its prizes behind it, "away-gold 0.9" a won car
--           0.9 seconds after Done; "" takes it down
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local CASES = {
	street = { "street", { kind = "coins", coins = 420 } },
	garage = { "garage", { kind = "car", model = "vette", color = "#1e88e5", uid = "n" } },
	gold = { "gold", { kind = "car", model = "sovereign", color = "#8e24aa", uid = "n" } },
	diamond = { "diamond", { kind = "car", model = "lambo", color = "#ffb300", uid = "n" } },
	paint = { "gold", { kind = "skin", skin = "goldleaf", part = true } },
	part = { "garage", { kind = "mod", mod = "skydeck" } },
	hat = { "gold", { kind = "hat", hat = "tophat" } },
	card = { "diamond", { kind = "callcard", card = "goldrush" } },
	ten = { "garage", { kind = "car", model = "vette", color = "#1e88e5", uid = "n" }, true },
}
CASES.results = CASES.ten
local ALL = "street garage gold diamond paint part hat card ten"

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
tag.Parent = player:WaitForChild("PlayerGui")

-- (Studio slows a window that isn't in front.)
local front = "unknown"
local input = game:GetService("UserInputService")
input.WindowFocused:Connect(function()
	front = "front"
end)
input.WindowFocusReleased:Connect(function()
	front = "behind"
end)

local Crates, CrateScene, Ui, Remote
local gui
local hidden = {}
local function down()
	workspace:SetAttribute("CrRate", nil)
	if gui then
		gui:Destroy()
		gui = nil
		Crates.reset()
		task.wait(0.3)
	end
	for g in hidden do
		g.Enabled = true
	end
	table.clear(hidden)
end
local function open(name, still)
	Crates = Crates or require(Client.Crates)
	CrateScene = CrateScene or require(Client.CrateScene)
	Ui = Ui or require(Client.Ui)
	Remote = Remote or require(Client.Remote)
	down()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g ~= tag then
			g.Enabled = false
			hidden[g] = true
		end
	end
	local c = CASES[name]
	if c[2].kind == "mod" then
		local s = require(game:GetService("ReplicatedStorage").Shared.Game.store).useGame.getState()
		c[2].car = s.selectedCar or s.cars[1].uid
	end
	local got = { { crate = c[1], drop = c[2] } }
	if c[3] then
		got = {}
		for i = 1, 9 do
			got[i] = { crate = c[1], drop = if i % 2 == 0 then { kind = "dupe", model = "civic", coins = 900 } else { kind = "coins", coins = 300 + i * 70 } }
		end
		got[10] = { crate = c[1], drop = c[2] }
	end
	Remote.crate = function()
		return got
	end
	local view = workspace.CurrentCamera.ViewportSize
	local scale = math.clamp(math.min(view.X / 1280, view.Y / 800), 0.66, 1)
	gui = Instance.new("ScreenGui")
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 50
	gui.Parent = player.PlayerGui
	local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(view.X / scale, view.Y / scale), Parent = gui })
	Ui.new("UIScale", { Scale = scale, Parent = root })
	local panel = Ui.new("Frame", { Name = "Panel", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = root })
	Ui.new("Frame", { Name = "Header", BackgroundColor3 = Color3.fromHex("#1b1430"), Size = UDim2.new(1, 0, 0, 113), Parent = panel })
	local page = Ui.new("Frame", { Name = "Page", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 113), Size = UDim2.new(1, 0, 1, -113), Parent = panel })
	Crates.debugPick(c[1])
	Crates.draw(page, { gui = root, close = function() end, open = function() end, toast = function() end })
	task.wait(2)
	if still then
		return
	end
	Crates.debugOpen(if c[3] then 10 else 1)
end

local function measure(name)
	open(name)
	local dts, t = {}, 0
	local worst, worstAt = 0, 0
	local gone = false
	while t < (if name == "ten" then 14 else 8) do
		-- (Done five seconds in: a won car drives off and the next crate drops.)
		if t > 5 and name ~= "ten" and not gone then
			gone = true
			Crates.debugDone()
		end
		local dt = RunService.RenderStepped:Wait()
		t += dt
		table.insert(dts, dt)
		if dt > worst then
			worst, worstAt = dt, t
		end
	end
	local late, lateDone, at = 0, 0, 0
	for _, dt in dts do
		at += dt
		if dt > 0.0205 then
			late += 1
			lateDone += if at > 5 then 1 else 0
		end
	end
	table.sort(dts)
	print(string.format("CRATELOOK %-8s fps %.1f  p99 %.1f ms  worst %.1f ms at %.2f s  late %d of %d (%d after Done)  window %s", name, #dts / t, dts[math.ceil(#dts * 0.99)] * 1000, worst * 1000, worstAt, late, #dts, lateDone, front))
	down()
	task.wait(0.5)
end

local function show(name, stopAt)
	local kind, case = string.match(name, "^(%a+)-(%a+)$")
	if kind == "idle" then
		open(case, true)
		print("CRATELOOK idle", case, CrateScene.debugShown())
		return
	elseif kind == "away" then
		open(case)
		task.wait(5.5)
		Crates.debugDone()
		local _, from = CrateScene.times()
		local now = from
		while now - from < stopAt do
			RunService.RenderStepped:Wait()
			_, now = CrateScene.times()
		end
		workspace:SetAttribute("CrRate", 0)
		print(string.format("CRATELOOK %s stopped %.3f s after Done", name, now - from))
		return
	end
	open(name)
	if name == "results" then
		task.wait(1)
		for _ = 1, 10 do
			Crates.tenNext()
		end
		return
	end
	local from = os.clock()
	while os.clock() - from < 8 do
		RunService.RenderStepped:Wait()
		local landed = CrateScene.times()
		if landed and landed >= stopAt then
			workspace:SetAttribute("CrRate", 0)
			print(string.format("CRATELOOK %s stopped %.3f s after landing", name, landed))
			return
		end
	end
	print("CRATELOOK never landed", name)
end

player:GetAttributeChangedSignal("CrGo"):Connect(function()
	local names = player:GetAttribute("CrGo")
	for name in string.gmatch(if names == "all" then ALL else names or "", "%S+") do
		local ok, err = pcall(measure, name)
		if not ok then
			print("CRATELOOK failed", name, err)
			pcall(down)
		end
	end
	print("CRATELOOK done")
end)
player:GetAttributeChangedSignal("CrShow"):Connect(function()
	local name, at = string.match(player:GetAttribute("CrShow") or "", "(%S+)%s*(%S*)")
	local ok, err = pcall(function()
		if name then
			show(name, tonumber(at) or 2)
		else
			down()
		end
	end)
	if not ok then
		print("CRATELOOK failed", name, err)
	end
end)
-- On its own from Play, for when nothing can reach Studio while it runs: every still for 6 seconds,
-- then (Studio's frame rate settles about 7 minutes in) how evenly each opening runs.
local STILLS = "idle-street idle-garage idle-gold idle-diamond away-gold:0.3 away-gold:0.75 away-diamond:1.1 away-diamond:1.4 away-garage:1.7 results"
task.spawn(function()
	local play = os.clock()
	-- (Half a minute for the town to come in, unless it's told sooner, or false: not at all.)
	while player:GetAttribute("CrAuto") == nil and os.clock() - play < 30 do
		task.wait(0.5)
	end
	if player:GetAttribute("CrAuto") == false then
		return
	end
	for item in string.gmatch(STILLS, "%S+") do
		local name, at = string.match(item, "^([^:]+):?(.*)$")
		local ok, err = pcall(show, name, tonumber(at) or 2)
		print(string.format("CRATELOOK STILL %s %s at %.0f s", item, if ok then "up" else "failed " .. tostring(err), os.clock() - play))
		task.wait(6)
		pcall(down)
	end
	print("CRATELOOK stills done")
	while os.clock() - play < 430 do
		task.wait(1)
	end
	for name in string.gmatch("garage gold diamond ten garage garage", "%S+") do
		local ok, err = pcall(measure, name)
		if not ok then
			print("CRATELOOK failed", name, err)
			pcall(down)
		end
	end
	print("CRATELOOK auto done")
end)
print("CRATELOOK ready")
