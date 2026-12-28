--!nocheck
-- The race finishes' Studio check, on the player's screen (built by finishbuild.py). Set on the player:
--   FcRun   "lap", "kart", or a drag race's mode ("daily", "trial", "street"...): starts it and drives it
--   FcMove  false: hands the driving back
-- It prints FINISH for: the race starting, the win screen opening and settling, the frame rate from
-- the line to the settled screen, and, once the race is closed, whether the camera is back with the
-- player and what the coins came to. Press the buttons (and tap to skip) by hand.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local gui = player:WaitForChild("PlayerGui")

local function coins()
	local ok, s = pcall(function()
		return require(Shared.Game.store).useGame.getState().coins
	end)
	return if ok then s else "?"
end
local DragRace = require(Shared:WaitForChild("DragRace"))
local dragged = nil
local new = DragRace.new
DragRace.new = function(spec)
	dragged = new(spec)
	return dragged
end
local LapRace = require(Shared:WaitForChild("LapRace"))

-- The win screen's overlay, whichever race it is.
local function staged()
	for _, name in { "Result", "LapResult" } do
		local o = gui:FindFirstChild(name, true)
		if o and o:FindFirstChild("Panel") then
			return o
		end
	end
	return nil
end
local mode, before, screen, opened, frames, worst, slow = nil, 0, nil, 0, 0, 0, 0
RunService.RenderStepped:Connect(function(dt)
	if mode == "lap" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local at = player:GetAttribute("LapRace")
		local track = root and LapRace.track(if type(at) == "string" then at else _G.FcTrack or "hub")
		if track and player:GetAttribute("FcMove") ~= false then
			local p, v = root.Position, root.AssemblyLinearVelocity.Magnitude
			local _, s = track.nearest(p.X, p.Z)
			if s then
				local x, z = track.at(s + 14 + v * 0.35)
				local look = root.CFrame.LookVector
				local to = Vector3.new(x - p.X, 0, z - p.Z)
				local cap = if track.bend(s + v * 0.8) < 120 then 45 else 90
				local steer = math.clamp(math.atan2(look.X * to.Z - look.Z * to.X, look.X * to.X + look.Z * to.Z) * 3, -1, 1)
				_G.FcMove = Vector3.new(steer, 0, if v > cap + 6 then 1 elseif v > cap then 0 else -1)
			end
		end
	elseif dragged and not dragged.done then
		-- A good driver on the strip.
		local r = dragged
		if not r.held and not r.me.launched and r.tick > 40 and r.tick < DragRace.GO_TICK then
			DragRace.input(r, "down")
		elseif r.held and r.tick >= DragRace.GO_TICK then
			DragRace.input(r, "up")
		elseif r.me.launched and r.me.rpm >= 0.93 then
			DragRace.input(r, "down")
		end
	end
	local now = staged()
	if now and not screen then
		screen, opened, frames, worst, slow = now, os.clock(), 0, 0, 0
		_G.FcMove = nil
		print("FINISH", mode, "win screen open", now:GetFullName())
	elseif now and opened > 0 then
		frames += 1
		worst = math.max(worst, dt)
		slow += if dt > 0.0205 then 1 else 0
		if os.clock() - opened > 4 then
			print("FINISH", mode, string.format("fps %.1f, worst frame %.1f ms, %d of %d late", frames / (os.clock() - opened), worst * 1000, slow, frames))
			opened = 0
		end
	elseif screen and not now then
		screen, dragged = nil, nil
		local was = mode
		mode = nil
		task.delay(3, function()
			local cam = workspace.CurrentCamera
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			print("FINISH", was, "closed. camera", cam.CameraType, "fov", math.round(cam.FieldOfView), "from the player", root and math.round((cam.CFrame.Position - root.Position).Magnitude), "coins", before, "->", coins())
		end)
	end
end)
player:GetAttributeChangedSignal("FcRun"):Connect(function()
	local pick = player:GetAttribute("FcRun")
	if not pick or pick == "" then
		return
	end
	mode, before = pick, coins()
	local ctx = _G.FcCtx
	local ok
	if pick == "kart" then
		local KartRun = require(client.KartRun)
		KartRun.autopilot = true
		ok = KartRun.start(ctx, "blast", nil, "race")
	elseif pick == "lap" then
		local LapRun = require(client.LapRun)
		local run = LapRun.run
		LapRun.run = function(c, res, ...)
			_G.FcTrack = res.lap.track
			LapRun.run = run
			return run(c, res, ...)
		end
		ok = require(client.RaceMenu).start(ctx, "quick", 1, "race")
	else
		ok = require(client.RaceMenu).start(ctx, pick, nil, "race")
	end
	print("FINISH", pick, if ok then "started" else "NOT started")
end)
-- (Kegan may be at the PC: the window must say what it is.)
local label = Instance.new("ScreenGui")
label.Name, label.DisplayOrder, label.IgnoreGuiInset, label.ResetOnSpawn = "TestLabel", 999, true, false
local words = Instance.new("TextLabel")
words.Size, words.Position, words.AnchorPoint = UDim2.fromOffset(460, 30), UDim2.new(0.5, 0, 1, -4), Vector2.new(0.5, 1)
words.BackgroundColor3, words.TextColor3, words.TextSize = Color3.fromRGB(200, 30, 30), Color3.new(1, 1, 1), 18
words.Font, words.Text = Enum.Font.GothamBold, "TEST BUILD (Claude is checking the win screens)"
words.Parent = label
label.Parent = gui
print("FINISH ready")
