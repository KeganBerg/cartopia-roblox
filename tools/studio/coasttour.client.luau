--!nocheck
-- Coast to Coast's Studio check, on the player's screen (built by coastbuild.py). By itself after Play:
--   1. its menu pages, then the whole race through the real thing, a pair of hands on the wheel (four
--      pit stops, the third one's tap missed), the win screen, then the pits and arches
--   2. at a phone's detail (DetailTest, for what's drawn from then on): each stage driven for a few
--      seconds with the race on, then without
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

local function whole()
	for _, tab in { "coast", "tracks", "week" } do
		pcall(Hud.close)
		Hud.open("race", tab)
		task.wait(6)
	end
	local run = join()
	if not run then
		return
	end
	CarDrive.auto = drive
	local t0 = os.clock()
	local stage, done, backs = 0, nil, 0
	local lastSay, lastS = 0, run.s
	local over = till(900, function()
		if Race._current() ~= run then
			return "gone"
		end
		if run.over then
			return "finished"
		end
		if run.s < lastS - 60 then
			backs += 1
			say("FAIL put back from %.0f to %.0f", lastS, run.s)
		end
		lastS = run.s
		local racing = workspace:GetServerTimeNow() - run.goAt
		if racing > 0 then
			local now = C.stageAt(run.s)
			if now ~= stage then
				if done then
					say("stage %d: %s", stage, done())
				end
				stage, done = now, measure()
			end
		end
		local pit = run.pit
		if pit and not pit.till and not pit.tapped then
			local t = workspace:GetServerTimeNow() - pit.at
			-- (The third one's left alone: a slow stop.)
			if t > 0.35 and pit.k ~= 3 and math.abs(C.marker(t) - 0.5) < 0.06 then
				run.hud.onTap()
				say("pit %d tapped after %.2f s", pit.k, t)
			end
		end
		if os.clock() - lastSay > 10 then
			lastSay = os.clock()
			print(string.format("COAST at t %.0f s %.0f right %.0f speed %.0f passed %d tank %.2f tyre %s grip %s coins %s", racing, run.s, run.right, CarDrive.speed(), run.passed, run.tank / C.TANK, tostring(run.tyre), tostring(CarDrive.raceGrip), tostring(run.coins)))
		end
		return nil
	end)
	if done then
		say("stage %d: %s", stage, done())
	end
	local pits = 0
	for _ in run.pits do
		pits += 1
	end
	say("%s: %s after %.0f s, race time %s, %d checkpoints, %d pits, put back %d times", if over == "finished" and pits == 4 and backs == 0 then "ok" else "FAIL", tostring(over), os.clock() - t0, tostring(run.ms), run.passed, pits, backs)
	CarDrive.auto = nil
	task.wait(22) -- (the win screen, and the first Gold's card over it)
	if run.stop then
		pcall(run.stop)
	end
	pcall(Hud.close)
	task.wait(3)
	for k, pit in C.PITS do
		stand(pit.s, pit.side)
		lookAt(`pit {k} coming up to it`, pit.s, pit.side, 120, 0, 9, 3)
		lookAt(`pit {k} from the box`, pit.s, pit.side, 34, pit.side + 14, 13, 1)
		lookAt(`pit {k} from above`, pit.s, pit.side, 6, pit.side + 2, 60, 0)
	end
	stand(C.START - 40, 0)
	lookAt("start arch", C.START, 0, 85, 0, 9, 9)
	stand(C.finish() - 60, 0)
	lookAt("finish arch", C.finish(), 0, 110, 6, 9, 9)
	view = nil
end

-- Into the car and off down the way from `s`, measured once the ground's in.
local function leg(s, name)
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
	task.wait(6)
	CarDrive.auto = drive
	task.wait(1.5)
	local done = measure()
	task.wait(9)
	local moved = at - s
	say("%s: %s%s", name, done(), if moved < 150 then string.format(" FAIL only went %.0f studs", moved) else "")
end
local function phone()
	pitting = false
	workspace:SetAttribute("DetailTest", "phone")
	C.forecastOf = function()
		return C.FORECASTS[1], 1
	end
	RS.CoastTourSecond:FireServer()
	local hrp0 = rootPart()
	go:FireServer(hrp0.CFrame, false)
	task.wait(6)
	local mids = {}
	for i, st in C.stages() do
		-- (Clear of the pits and of the stage's ends.)
		table.insert(mids, { i, st.from + (st.to - st.from) * 0.45 })
	end
	local run = join()
	if not run then
		return
	end
	till(40, function()
		return workspace:GetServerTimeNow() > run.goAt + 1
	end)
	for _, m in mids do
		leg(m[2], `stage {m[1]} racing`)
	end
	if run.stop then
		RS.Cartopia.CoastRace:FireServer("quit")
		pcall(run.stop)
	end
	task.wait(3)
	if not CarDrive.isActive() then
		say("FAIL not in the car after leaving")
	end
	for _, m in mids do
		leg(m[2], `stage {m[1]} no race`)
	end
	CarDrive.auto = nil
	-- The Sunchaser in the Sunrise paint, all round.
	local hrp = rootPart()
	go:FireServer(hrp.CFrame, true)
	for i = 0, 5 do
		local a = i * math.pi / 3 + 0.5
		view = CFrame.lookAt(hrp.Position + Vector3.new(math.sin(a) * 19, 5, math.cos(a) * 19), hrp.Position - Vector3.new(0, 1, 0))
		print("COAST view car " .. i)
		task.wait(4)
	end
	view = nil
end

for name, half in { whole, phone } do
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
