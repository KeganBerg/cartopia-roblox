--!nocheck
-- Coast to Coast's Studio check, on the player's screen (built by coastbuild.py). By itself after Play:
--   1. its Race page, then one race through the real thing, hopping along it: the start line, every stage
--      at speed and stood still (what the weather's drawing is printed), pits 2 and 3 (the third one's tap
--      missed), over the line, the win screen, the first Gold's card, then the pits and arches
--   2. at a phone's detail (DetailTest): the three wettest stages, with the race's own rain and without
-- Every COAST line also joins the red TEST BUILD board; "COAST done" comes last.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local Input = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local gui = player:WaitForChild("PlayerGui")
local go = RS:WaitForChild("CoastTourGo")

local badge = Instance.new("ScreenGui")
badge.Name, badge.DisplayOrder, badge.ResetOnSpawn, badge.IgnoreGuiInset = "TestBuild", 9999, false, true
local board = Instance.new("TextLabel")
board.Text, board.TextSize, board.Font = "TEST BUILD", 13, Enum.Font.GothamBold
board.Size = UDim2.fromOffset(110, 18)
board.AnchorPoint, board.Position = Vector2.new(0, 1), UDim2.new(0, 0, 1, 0)
board.BackgroundColor3, board.TextColor3 = Color3.fromRGB(200, 30, 40), Color3.new(1, 1, 1)
board.Parent = badge
badge.Parent = gui
local lines = {}
local function say(...)
	local s = string.format(...)
	table.insert(lines, s)
	print("COAST " .. s)
end

local errors = 0
game:GetService("LogService").MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError then
		errors += 1
	elseif kind == Enum.MessageType.MessageWarning and string.find(text, "Coast", 1, true) then
		errors += 1
		print("COAST FAIL warned: " .. text)
	end
end)
local front = true
Input.WindowFocused:Connect(function()
	front = true
end)
Input.WindowFocusReleased:Connect(function()
	front = false
end)

local function till(secs, f)
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		local v = f()
		if v then
			return v
		end
		task.wait(0.1)
	end
	return nil
end
local function stat(name)
	local ok, v = pcall(function()
		return Stats[name]
	end)
	return if ok and type(v) == "number" then v else 0
end

local C = require(RS:WaitForChild("Shared"):WaitForChild("CoastRace"))
local Hud = require(Client:WaitForChild("Hud"))
local CarDrive = require(Client.CarDrive)
local Race = require(Client.CoastRace)

-- ---- The hands on the wheel ------------------------------------------------------------------------
-- Follows the way like a player would: looks up the road, eases for bends, pulls over into each pit.

local at = C.START -- how far along the way, when there's no race to say so
local pitting = true
local function rootPart()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function drive()
	local hrp = rootPart()
	if not hrp then
		return Vector3.zero
	end
	local run = Race._current()
	local p, f = hrp.Position, hrp.CFrame.LookVector
	local v = CarDrive.speed()
	local s = C.locate(p.X, p.Z, if run then run.s else at, 200, 900)
	at = s
	local top = 1e9
	-- The bends ahead, as far as it takes to slow down for them.
	local _, _, _, ax, az = C.at(s)
	for d = 20, math.max(60, v * 1.8), 20 do
		local _, _, _, bx, bz = C.at(math.min(s + d, C.finish() + 30))
		local turn = math.abs(math.atan2(ax * bz - az * bx, ax * bx + az * bz))
		if turn > 0.02 then
			top = math.min(top, math.sqrt((80 / (turn / 20)) + 2 * 55 * math.max(d - 20, 0)))
		end
		ax, az = bx, bz
	end
	local right, stop = 0, nil
	if pitting and run and not run.over then
		for k, pit in C.PITS do
			local to = pit.s - s
			if not run.pits[k] and to < 420 and to > -14 then
				right = pit.side * math.clamp((190 - to) / 110, 0, 1)
				top = math.min(top, math.sqrt(2 * 45 * math.max(to - 2, 0)) + 4, if to < 230 then 75 else 1e9)
				stop = to
			elseif run.pits[k] and to <= 0 and to > -150 then
				right = pit.side * (1 - math.clamp((-to - 20) / 100, 0, 1))
				top = math.min(top, 75)
			end
		end
	end
	local look = 16 + v * 0.38
	local tx, _, tz = C.at(math.min(s + look, C.finish() + 40), right)
	local dx, dz = tx - p.X, tz - p.Z
	local err = math.atan2(-dx * f.Z + dz * f.X, dx * f.X + dz * f.Z)
	CarDrive.autoBoost = v < top - 25 and math.abs(err) < 0.12 and not stop
	local pedal = if v < top - 3 then 1 elseif v > top + 6 then -1 else 0
	if stop and stop < 3 and v < 6 then
		pedal = 0
	end
	return Vector3.new(math.clamp(err * 3.2, -1, 1), 0, -pedal)
end

-- ---- Frame times ------------------------------------------------------------------------------------

local function measure()
	local m = { n = 0, t = 0, list = {}, tris = 0, draws = 0, seen = 0, away = 0 }
	local conn = RunService.RenderStepped:Connect(function(dt)
		m.n += 1
		m.t += dt
		table.insert(m.list, dt)
		m.away += if front then 0 else 1
		if m.n % 30 == 0 then
			m.tris += stat("SceneTriangleCount")
			m.draws += stat("SceneDrawcallCount")
			m.seen += 1
		end
	end)
	return function()
		conn:Disconnect()
		table.sort(m.list)
		local n = math.max(m.n, 1)
		local slow = 0
		for _, dt in m.list do
			slow += if dt > 0.05 then 1 else 0
		end
		return string.format("%.1f fps, 99th %.0f ms, worst %.0f ms, %d frames over 50 ms, %dk triangles, %d draws, gpu %.1f ms%s", m.n / math.max(m.t, 0.01), (m.list[math.ceil(n * 0.99)] or 0) * 1000, (m.list[n] or 0) * 1000, slow, m.tris / math.max(m.seen, 1) / 1000, m.draws / math.max(m.seen, 1), stat("RenderGPUFrameTime") * 1000, if m.away > n * 0.05 then " (NOT IN FRONT)" else "")
	end
end

-- ---- A look at something ----------------------------------------------------------------------------

local view = nil
RunService:BindToRenderStep("CoastTourCam", 5000, function()
	if view then
		workspace.CurrentCamera.CFrame = view
		workspace.CurrentCamera.Focus = view * CFrame.new(0, 0, -30)
	end
end)
-- From `back` studs before a spot on the way, `out` to its right and `up` high, at that spot.
local function lookAt(name, s, right, back, out, up, high, secs)
	local x, y, z = C.at(s, right)
	local ex, ey, ez = C.at(math.max(s - back, 0), out)
	print("COAST view " .. name)
	view = CFrame.lookAt(Vector3.new(ex, ey + up, ez), Vector3.new(x, y + high, z))
	task.wait(secs or 5)
end
local function stand(s, right)
	local x, y, z = C.at(s, right)
	go:FireServer(CFrame.new(x, y + 5, z), true)
	task.wait(5)
end

-- ---- What it does -----------------------------------------------------------------------------------

till(150, function()
	return Hud.open and player:GetAttribute("NeedsPlot") ~= true and player:GetAttribute("CoverLifted") == true and player:GetAttribute("CtReady")
end)
task.wait(8)

local function join()
	pcall(Hud.close)
	Race.join()
	local run = till(20, Race._current)
	if not run then
		say("FAIL never got on the line")
	end
	return run
end

-- What the weather's drawing, as it stands.
local Fall = require(Client.CoastFall)
local TownWeather = require(Client.TownWeather)
local function sky(name)
	local kit, w = Fall.kit(), TownWeather.race
	if not kit or not w then
		say("FAIL %s: no weather", name)
		return
	end
	local on = {}
	for _, list in { kit.rain, kit.snow, { kit.splash } } do
		for _, e in list do
			if e.Enabled then
				table.insert(on, string.format("%s %.0f/s %.2fs %.0f studs/s", e.Name, e.Rate, e.Lifetime.Max, e.Speed.Max))
			end
		end
	end
	local cam = workspace.CurrentCamera.CFrame
	local clouds = kit.clouds
	print(string.format("COAST sky %s: rain %.2f snow %.2f cloud %.2f; clouds %s; plate %.0f studs off; %s", name, w.rain, w.snow, w.cloud, if clouds then string.format("%s %.2f %.2f", tostring(clouds.Enabled), clouds.Cover, clouds.Density) else "none", (kit.sky.Position - cam.Position).Magnitude, table.concat(on, ", ")))
end

-- Into the car on the way at `s`, stood still.
local function hop(s)
	local x, y, z, dx, dz = C.at(s, 0)
	local cf = CFrame.lookAt(Vector3.new(x, y + 5, z), Vector3.new(x + dx, y + 5, z + dz))
	local run = Race._current()
	at = s
	CarDrive.auto = function()
		return Vector3.zero
	end
	go:FireServer(cf, false)
	if run then
		run.s, run.wasX, run.wasZ = s, nil, nil
	end
	task.wait(0.4)
	CarDrive.place(cf)
	RS.CoastTourHop:FireServer(s)
	task.wait(6)
end
-- (The foot comes off and the brakes go on.)
local function halt()
	CarDrive.auto = function()
		CarDrive.autoBoost = false
		local v = CarDrive.speed()
		return Vector3.new(0, 0, if v > 4 then 1 else 0)
	end
	till(6, function()
		return CarDrive.speed() < 5
	end)
end
local function middles()
	local mids = {}
	for i, st in C.stages() do
		-- (Clear of the pits and of the stage's ends.)
		mids[i] = st.from + (st.to - st.from) * 0.45
	end
	return mids
end
local function started(run)
	return till(60, function()
		return workspace:GetServerTimeNow() > run.goAt + 0.5
	end)
end

local function pitted(run, k)
	hop(C.PITS[k].s - 420)
	print("COAST view pulling into pit " .. k)
	CarDrive.auto = drive
	local got = till(40, function()
		local pit = run.pit
		if pit and not pit.till and not pit.tapped and k ~= 3 then
			local t = workspace:GetServerTimeNow() - pit.at
			if t > 0.35 and math.abs(C.marker(t) - 0.5) < 0.06 then
				run.hud.onTap()
			end
		end
		return run.pits[k] and not run.pit
	end)
	say("%s pit %d: tyres %s, tank %.2f", if got then "ok" else "FAIL", k, tostring(run.tyre), run.tank / C.TANK)
	task.wait(4)
end

local function whole()
	for _, tab in { "coast", "tracks" } do
		pcall(Hud.close)
		Hud.open("race", tab)
		print("COAST view page " .. tab)
		task.wait(if tab == "coast" then 15 else 5)
	end
	RS.CoastTourSecond:FireServer(false)
	C.forecastOf = function()
		return C.FORECASTS[1], 1
	end
	task.wait(1)
	local run = join()
	if not run then
		return
	end
	print("COAST view start line")
	started(run)
	CarDrive.auto = drive
	task.wait(7)
	pitting = false
	for i, s in middles() do
		hop(s)
		CarDrive.auto = drive
		task.wait(1.5)
		local done = measure()
		task.wait(5)
		print(string.format("COAST view stage %d at %.0f studs/s", i, CarDrive.speed()))
		sky("at speed")
		task.wait(5)
		say("stage %d: %s%s", i, done(), if at - s < 150 then string.format(" FAIL only went %.0f studs", at - s) else "")
		halt()
		print(string.format("COAST view stage %d stopped", i))
		sky("stopped")
		task.wait(5)
	end
	pitting = true
	pitted(run, 2)
	pitted(run, 3)
	-- Over the line.
	hop(C.finish() - 800)
	CarDrive.auto = drive
	local over = till(40, function()
		return run.over or Race._current() ~= run
	end)
	CarDrive.auto = nil
	say("%s over the line: %s", if run.over then "ok" else "FAIL", tostring(run.ms))
	if over and run.over then
		print("COAST view win screen")
		task.wait(22)
		pcall(run.stop)
		if till(15, function()
			return _G.CtCard
		end) then
			print("COAST view first Gold card")
			task.wait(12)
			_G.CtCard()
			_G.CtCard = nil
		else
			say("FAIL no first Gold card")
		end
	end
	pcall(Hud.close)
	task.wait(3)
	if Fall.kit() or workspace.Terrain:FindFirstChild("CoastClouds") or TownWeather.race then
		say("FAIL the race's weather stayed on")
	end
	for k, pit in C.PITS do
		stand(pit.s, pit.side)
		lookAt(`pit {k} coming up to it`, pit.s, pit.side, 120, 0, 9, 3, 4)
		lookAt(`pit {k} from the box`, pit.s, pit.side, 34, pit.side, 13, 0, 4)
	end
	stand(C.START - 50, 0)
	lookAt("start arch", C.START, 0, 95, 0, 9, 9, 4)
	view = nil
end

local function phone()
	pitting = false
	workspace:SetAttribute("DetailTest", "phone")
	RS.CoastTourSecond:FireServer(true)
	go:FireServer(rootPart().CFrame, false)
	task.wait(6)
	local run = join()
	if not run then
		return
	end
	started(run)
	local mids = middles()
	for _, i in { 1, 3, 5 } do
		hop(mids[i])
		CarDrive.auto = drive
		task.wait(1.5)
		print(string.format("COAST view phone stage %d", i))
		local with = measure()
		task.wait(8)
		sky("phone")
		say("phone stage %d with rain: %s", i, with())
		Fall.stop()
		task.wait(1)
		local without = measure()
		task.wait(8)
		say("phone stage %d without: %s", i, without())
		Fall.start()
	end
	CarDrive.auto = nil
	RS.Cartopia.CoastRace:FireServer("quit")
	pcall(run.stop)
	task.wait(3)
	if not CarDrive.isActive() then
		say("FAIL not in the car after leaving")
	end
end

-- coastbuild.py <copy> weather: only what falls, about five minutes. Each of the wet stages and the fog, at
-- speed and stood still, the rain's pictures turned both ways; what it costs, stood still; the Race page
-- and the first Gold's card.
local function weather()
	pcall(Hud.close)
	Hud.open("race", "coast")
	print("COAST view page coast")
	task.wait(8)
	pcall(Hud.close)
	RS.CoastTourSecond:FireServer(false)
	C.forecastOf = function()
		return C.FORECASTS[1], 1
	end
	task.wait(1)
	local run = join()
	if not run then
		return
	end
	started(run)
	pitting = false
	local mids = middles()
	for _, i in { 1, 2, 3, 5 } do
		hop(mids[i])
		CarDrive.auto = drive
		task.wait(5)
		print(string.format("COAST view stage %d at %.0f studs/s", i, CarDrive.speed()))
		sky("at speed")
		task.wait(3)
		if i == 3 or i == 5 then
			Fall.FACING = true
			Fall.stop()
			Fall.start()
			task.wait(2)
			print(string.format("COAST view stage %d FACING at %.0f studs/s", i, CarDrive.speed()))
			task.wait(3)
			halt()
			task.wait(1)
			print(string.format("COAST view stage %d FACING stopped", i))
			task.wait(4)
			Fall.FACING = false
			Fall.stop()
			Fall.start()
		end
		halt()
		task.wait(1.5)
		print(string.format("COAST view stage %d stopped", i))
		task.wait(4)
	end
	for _, detail in { "full", "phone" } do
		if detail == "phone" then
			workspace:SetAttribute("DetailTest", "phone")
			task.wait(6)
			print("COAST view phone storm")
		end
		-- (There and back twice, so what's still loading in evens out.)
		for k = 1, 2 do
			local with = measure()
			task.wait(6)
			say("%s, storm, stood still, with: %s", detail, with())
			Fall.stop()
			task.wait(1)
			local without = measure()
			task.wait(6)
			say("%s, storm, stood still, without: %s", detail, without())
			Fall.start()
			task.wait(1.5)
		end
	end
	CarDrive.auto = nil
	RS.Cartopia.CoastRace:FireServer("quit")
	pcall(run.stop)
	task.wait(3)
	require(Client.Popups.Coast)._firstGold(Hud.ctx, function() end)
	print("COAST view first Gold card")
	task.wait(9)
end

local ONLY = nil
for name, half in if ONLY == "weather" then { weather } else { whole, phone } do
	local ok, err = pcall(half)
	if not ok then
		say("FAIL %s", tostring(err))
	end
	CarDrive.auto, view = nil, nil
	say("half %d done at %.0f s of Play", name, time())
end
say("%d script errors", errors)
CarDrive.auto = nil
view = nil
board.TextXAlignment, board.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom
board.AutomaticSize = Enum.AutomaticSize.XY
board.Text = "TEST BUILD\n" .. table.concat(lines, "\n") .. "\nDONE"
print("COAST done")
