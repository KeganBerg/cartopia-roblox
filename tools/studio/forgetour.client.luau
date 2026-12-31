--!nocheck
-- The Ember Forge's Studio check, on the player's screen (tools/studio/lavabuild.py), once the Lava Run's
-- is done: the door, each room played for real, the drive out and the splash. Prints FORGE lines and lists
-- them on a second board; each view is held 6 s with "FORGE view <name>". "FORGE done" is last.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local Shared = RS:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Forge"))
if not Rules.OPEN then
	return
end
local Rooms = require(Shared:WaitForChild("ForgeRooms"))
local Places = require(Shared:WaitForChild("ForgePlaces"))
local Eruption = require(Shared:WaitForChild("Eruption"))
local ask = RS:WaitForChild("ForgeTourAsk")
local NOON = 1798304400 -- (a Saturday, as lavatour has it)
local UID = player.UserId
local function till(secs, f)
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		local v = f()
		if v then
			return v
		end
		task.wait(0.05)
	end
	return nil
end
till(560, function()
	return player:GetAttribute("LavaDone")
end)

local badge = Instance.new("ScreenGui")
badge.Name, badge.DisplayOrder, badge.ResetOnSpawn = "TestBuildForge", 9999, false
local board = Instance.new("TextLabel")
board.Text, board.TextSize, board.Font = "TEST BUILD FORGE", 13, Enum.Font.GothamBold
board.AutomaticSize = Enum.AutomaticSize.XY
board.TextXAlignment = Enum.TextXAlignment.Left
board.AnchorPoint, board.Position = Vector2.new(1, 1), UDim2.new(1, -4, 1, -4)
board.BackgroundColor3, board.TextColor3 = Color3.fromRGB(200, 30, 40), Color3.new(1, 1, 1)
board.Parent = badge
badge.Parent = gui
if gui:FindFirstChild("TestBuild") then
	gui.TestBuild.Enabled = false -- (its list is over the picture)
end
local fails = 0
local function say(ok, what)
	if not ok then
		fails += 1
	end
	print(`FORGE {if ok then "ok  " else "FAIL"} {what}`)
	board.Text ..= `\n{if ok then "ok" else "FAIL"}  {what}`
end
local errors = 0
game:GetService("LogService").MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError or string.sub(text, 1, 5) == "Forge" then
		errors += 1
		if errors <= 5 then
			board.Text ..= `\nERROR {string.sub(text, 1, 110)}`
		end
	end
end)
local function root()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end
local function here()
	local r = root()
	return r and Rooms.where(r.Position.X, r.Position.Y, r.Position.Z)
end
local function into()
	local r = root()
	if not r or not here() then
		return 0, 0, 0
	end
	return Rooms.into(here(), r.Position.X, r.Position.Y, r.Position.Z)
end
local frames = nil
RunService.RenderStepped:Connect(function(dt)
	if frames then
		frames.n += 1
		frames.t += dt
		frames.worst = math.max(frames.worst, dt)
	end
end)
local function count()
	frames = { n = 0, t = 0, worst = 0 }
end
local function measure(what)
	local f = frames
	frames = nil
	if f and f.t > 0 then
		say(true, string.format("%s: %.0f fps, worst frame %.0f ms", what, f.n / f.t, f.worst * 1000))
	end
end
local held = nil
RunService:BindToRenderStep("ForgeTourCam", 5000, function()
	if held then
		workspace.CurrentCamera.CFrame = held
	end
end)
local function view(name, from, at, secs)
	held = CFrame.lookAt(from, at)
	task.wait(1.5)
	print("FORGE view", name)
	task.wait(secs or 6)
	held = nil
end
local function at(id, u, y, v)
	local p = Rooms.at(id, u, y, v)
	return Vector3.new(p.x, p.y, p.z)
end
local function stand(id, u, y, v)
	ask:InvokeServer("stand", id, u, y, v)
	task.wait(0.35)
end
-- The nearest prompt saying `action`, pressed as a finger would.
local function press(action, near)
	local best, most = nil, 30
	for _, q in workspace:GetDescendants() do
		if q:IsA("ProximityPrompt") and q.Enabled and q.ActionText == action and q.Parent:IsA("BasePart") then
			local d = (q.Parent.Position - (near or (root() and root().Position) or Vector3.zero)).Magnitude
			if d < most then
				best, most = q, d
			end
		end
	end
	if not best then
		return false
	end
	best:InputHoldBegin()
	task.wait(best.HoldDuration + 0.1)
	best:InputHoldEnd()
	return true
end
local function closeCards()
	for _, o in gui:GetDescendants() do
		if o.Name == "Popup" and o:IsA("GuiObject") then
			o:Destroy()
		end
	end
	_G.KitSkip()
end
local function state()
	return Rules.decode(player:GetAttribute("Forge"))
end
-- A room to be done, or marked done so the rest can still be seen.
local function done(id, n)
	local ok = till(6, function()
		return state().done >= n
	end) ~= nil
	say(ok, `{id} is done and saved`)
	if not ok then
		ask:InvokeServer("mark", Rules.key(id))
	end
end
local function onward(id, next)
	local o = Rooms.OUT[id]
	task.wait(1.8)
	stand(id, o.u, 0, o.v - 3)
	local ok = till(9, function()
		return here() == next
	end) ~= nil
	say(ok, `through the door to {next}`)
	if not ok then
		stand(next, Rooms.IN[next].u, Rooms.IN[next].y, Rooms.IN[next].v)
	end
	task.wait(2.5)
end

local function tour()
	-- The door on the mountain: opened by the run just now, or by hand if that was lost.
	closeCards()
	local open = till(3, function()
		return state().door
	end) ~= nil
	say(open, "outrunning the lava opened the door, without rejoining")
	if not open then
		ask:InvokeServer("mark", Rules.DOOR_KEY)
	end
	ask:InvokeServer("door")
	task.wait(5)
	local D = Places.DOOR
	local f = CFrame.new(D.x, D.y, D.z) * CFrame.Angles(0, D.face, 0)
	view("door", f * Vector3.new(9, 9, 34), f * Vector3.new(0, 6, 0))
	ask:InvokeServer("door")
	task.wait(1)
	say(press("Step inside"), "the door's prompt")
	say(till(10, function()
		return here() == "cooling"
	end) ~= nil, "inside")
	task.wait(3)

	-- The Cooling Hall.
	count()
	view("cooling hall", at("cooling", 0, 11, 5), at("cooling", 0, 7, 60))
	for n, c in Rules.channels(UID) do
		local useful = {}
		for k, pads in c.valves do
			if #c.valves == 1 or n == 3 or #pads == c.rows then
				table.insert(useful, k)
			end
		end
		local turned = true
		for _, k in useful do
			local u, v = Rooms.valveAt(c, k)
			stand("cooling", u, 0, v - 3)
			turned = press("Turn on the water", at("cooling", u, 3.9, v - 1.6)) and turned
			task.wait(0.5)
		end
		task.wait(0.8)
		if n == 3 then
			held = CFrame.lookAt(at("cooling", 0, 13, c.v - 16), at("cooling", 0, 0, c.v + 26))
			task.wait(0.3)
			print("FORGE view crust")
		end
		local wet = 0
		for row = 1, c.rows do
			for _, k in useful do
				for _, p in c.valves[k] do
					if p.row == row then
						local u, v = Rules.pad(c, p)
						stand("cooling", u, 0, v)
						local _, y, z = into()
						if math.abs(z - v) > 5 or y < 1 then
							wet += 1
						end
					end
				end
			end
		end
		held = nil
		say(turned and wet == 0, `channel {n}: over on the cooled rock, {wet} pads missed`)
	end
	measure("the Cooling Hall")
	stand("cooling", 0, 0, Rules.HALL - 9)
	task.wait(2)
	-- (Honest time in the room counts: server/Forge's LEAST.)
	done("cooling", 1)
	onward("cooling", "furnaces")

	-- The Furnaces.
	local w = Rules.works(UID)
	local side = if w.drain == 1 then -1 else 1
	local best
	for n = 0, 31 do
		local s, c = "", 0
		for k = 0, 4 do
			local b = bit32.extract(n, k)
			s ..= b
			c += b
		end
		if Rules.lit(w, s) and (not best or c < best.c) then
			best = { s = s, c = c }
		end
	end
	view("furnaces", at("furnaces", 0, 13, 14), at("furnaces", 0, 15, 88))
	for k = 1, 5 do
		if string.sub(best.s, k, k) == "1" then
			stand("furnaces", Rooms.leverAt(k), 0, Rooms.LEVER_V - 3)
			press("Pull", at("furnaces", Rooms.leverAt(k), 4, Rooms.LEVER_V - 1))
			task.wait(1.2)
		end
	end
	count()
	view("furnaces lit", at("furnaces", 0, 13, 14), at("furnaces", 0, 15, 88))
	measure("the furnaces lit")
	view("bellows", at("furnaces", side * 20, 13, 52), at("furnaces", side * 38, 5, 76))
	local beat = Rules.beat(UID, Eruption.week(workspace:GetServerTimeNow()))
	for k = 1, #beat do
		local n = tonumber(string.sub(beat, k, k))
		local u, v = Rooms.bellowsAt(side, n)
		u -= side * 9.6 * Rooms.bellowsSize(n) -- (its handle)
		stand("furnaces", u - side * 2, 0, v)
		press("Pump", at("furnaces", u, 4, v))
		task.wait(1)
	end
	done("furnaces", 2)
	onward("furnaces", "pour")

	-- The Pour.
	local P = Rooms.POUR
	view("the pour", at("pour", 0, 13, 6), at("pour", 10, 8, 60))
	stand("pour", P.wheel.u, 0, P.wheel.v - 4)
	say(press("Take the wheel"), "the pot's wheel")
	task.wait(0.5)
	local panel = gui:FindFirstChild("PourPanel", true)
	say(panel ~= nil, "the pour's panel is up")
	local last, on, t0, shown = 0, false, os.clock(), false
	while panel and panel.Parent and os.clock() - t0 < 60 and state().done < 3 do
		local dt = task.wait()
		if not panel:FindFirstChild("Flow") then
			break
		end
		local mark, mid = panel.Flow.Mark.Position.X.Scale, panel.Flow.Band.Position.X.Scale
		local want = mark + (mark - last) / dt * 0.45 < mid
		last = mark
		if want ~= on then
			on = want
			_G.FgPress(on)
		end
		if not shown and os.clock() - t0 > 5 then
			shown = true
			print("FORGE view pouring")
		end
	end
	if _G.FgPress then
		_G.FgPress(false)
	end
	done("pour", 3)
	task.wait(4)
	onward("pour", "splash")

	-- The drive out.
	local T = Rooms.TUBE
	view("the caldera", at("splash", T.CAR.u - 16, 9, T.CAR.v - 16), at("splash", T.CAR.u, 3, T.CAR.v))
	stand("splash", T.CAR.u, 0, T.CAR.v - 8)
	local result
	RS.Cartopia.Forge.OnClientEvent:Connect(function(action, _, r)
		if action == "escape" and r ~= "go" then
			result = r
		end
	end)
	say(press("Take the wheel"), "the Caldera's wheel")
	say(till(8, function()
		return player:GetAttribute("ForgeRun")
	end) ~= nil, "the lava's coming")
	count()
	local v = T.CAR.v
	local steer = RunService.PreSimulation:Connect(function()
		local r = root()
		if not r or result or here() ~= "splash" then
			_G.LvMove = nil
			return
		end
		local x, _, z = into()
		v = z
		local speed = r.AssemblyLinearVelocity.Magnitude
		local tv = math.min(z + 10 + speed * 0.35, T.LONG)
		local tu = if tv < T.HALL then T.CAR.u + (Rooms.tube(T.HALL) - T.CAR.u) * math.clamp((tv - T.CAR.v) / (T.HALL - T.CAR.v), 0, 1) else (Rooms.tube(tv))
		local to = at("splash", tu, 0, tv) - r.Position
		local look = r.CFrame.LookVector
		local turn = math.atan2(look.X * to.Z - look.Z * to.X, look.X * to.X + look.Z * to.Z)
		_G.LvMove = Vector3.new(math.clamp(turn * 3, -1, 1), 0, if math.abs(turn) > 0.6 and speed > 25 then 0 else -1)
	end)
	task.delay(5, print, "FORGE view tube")
	till(50, function()
		return result
	end)
	steer:Disconnect()
	_G.LvMove = nil
	measure("driving up the tube")
	say(result == "won", `the drive out ended {result} at {math.floor(v)} of {T.END}`)
	if result == "won" then
		task.wait(3)
		print("FORGE view leap")
		task.wait(3.5)
		print("FORGE view splash")
		local S = Places.SHORE
		say(till(14, function()
			local r = root()
			return r and player:GetAttribute("Driving") ~= true and (r.Position - Vector3.new(S.x, S.y, S.z)).Magnitude < 40
		end) ~= nil, "ashore on foot")
		task.wait(4)
		print("FORGE view prize card")
		say(till(20, function()
			for _, o in gui:GetDescendants() do
				if o.Name == "Popup" and o:IsA("GuiObject") then
					return true
				end
			end
			return nil
		end) ~= nil, "the prize card's up")
		task.wait(9)
		say(state().out, "the way out's saved")
		-- The eruption's cost, by now that Studio's settled: the same view asleep, then blowing.
		closeCards()
		local lava = RS:WaitForChild("LavaTourAsk")
		lava:InvokeServer("line")
		for _, q in { { "asleep", NOON - 5 * 86400 }, { "erupting", NOON + 20 } } do
			lava:InvokeServer("clock", q[2])
			task.wait(9)
			count()
			task.wait(8)
			measure("the top, " .. q[1])
			print("FORGE view top", q[1])
			task.wait(3)
		end
	end
end
local ok, err = pcall(tour)
held = nil
_G.LvMove = nil
if not ok then
	say(false, `the check stopped: {string.sub(tostring(err), 1, 120)}`)
end
say(errors == 0, `{errors} script errors`)
print("FORGE done", fails, "failed")
board.Text ..= "\nDONE"
