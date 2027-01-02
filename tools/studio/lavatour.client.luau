--!nocheck
-- The Lava Run's Studio check, on the player's screen (tools/studio/lavabuild.py): goes through the week,
-- drives a whole run by itself, then stands still and is caught. Prints LAVA lines and lists them on the
-- red TEST BUILD board; each view is held 7 s with "LAVA view <name>" for a picture. "LAVA done" is last.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local gui = player:WaitForChild("PlayerGui")
local Shared = RS:WaitForChild("Shared")
local E = require(Shared:WaitForChild("Eruption"))
local EK = require(Shared:WaitForChild("EruptionKit"))
local ask = RS:WaitForChild("LavaTourAsk")
local NOON = 1798304400

local badge = Instance.new("ScreenGui")
badge.Name, badge.DisplayOrder, badge.ResetOnSpawn = "TestBuild", 9999, false
local board = Instance.new("TextLabel")
board.Text, board.TextSize, board.Font = "TEST BUILD", 13, Enum.Font.GothamBold
board.AutomaticSize = Enum.AutomaticSize.XY
board.TextXAlignment = Enum.TextXAlignment.Left
board.AnchorPoint, board.Position = Vector2.new(0, 1), UDim2.new(0, 4, 1, -4)
board.BackgroundColor3, board.TextColor3 = Color3.fromRGB(200, 30, 40), Color3.new(1, 1, 1)
board.Parent = badge
badge.Parent = gui
local function say(ok, what)
	print(`LAVA {if ok then "ok  " else "FAIL"} {what}`)
	board.Text ..= `\n{if ok then "ok" else "FAIL"}  {what}`
end
local errors = 0
game:GetService("LogService").MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError or string.sub(text, 1, 8) == "Eruption" then
		errors += 1
		if errors <= 5 then
			board.Text ..= `\nERROR {string.sub(text, 1, 110)}`
		end
	end
end)
local function now()
	return workspace:GetServerTimeNow() + (workspace:GetAttribute("LavaShift") or 0)
end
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
local function root()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

-- Frames: { n, secs, worst }.
local frames = nil
RunService.RenderStepped:Connect(function(dt)
	if frames then
		frames.n += 1
		frames.t += dt
		frames.worst = math.max(frames.worst, dt)
	end
end)
local function measure(what)
	local f = frames
	frames = nil
	if f and f.t > 0 then
		say(true, string.format("%s: %.0f fps, worst frame %.0f ms", what, f.n / f.t, f.worst * 1000))
	end
end
local function count()
	frames = { n = 0, t = 0, worst = 0 }
end

-- The camera held somewhere.
local held = nil
RunService:BindToRenderStep("LavaTourCam", 5000, function()
	if held then
		workspace.CurrentCamera.CFrame = held
	end
end)
local function view(name, from, at, secs)
	held = CFrame.lookAt(from, at)
	task.wait(3)
	print("LAVA view", name)
	task.wait(secs or 7)
end
local function by(f, u, y, v)
	local x, z = EK.world(f, u, v)
	return Vector3.new(x, f.y + y, z)
end

-- The driver: as tests/eruption's.
local go, d = nil, -9
local events = {}
RS:WaitForChild("Cartopia"):WaitForChild("LavaRun").OnClientEvent:Connect(function(e)
	events[e.op] = e
	print("LAVA event", e.op, e.why or "", e.lead or "", e.medal or "")
	if e.op == "grid" then
		go, d = e.go, -9
	else
		go = nil
	end
end)
local still = false
RunService.PreSimulation:Connect(function()
	if player:GetAttribute("LavaDone") then
		return -- (the wheel's forgetour's now)
	end
	local r = root()
	if not go or not r then
		_G.LvMove = nil
		return
	end
	if still or now() < go then
		_G.LvMove = Vector3.zero
		return
	end
	local p, v = r.Position, r.AssemblyLinearVelocity.Magnitude
	local best, at = math.huge, d
	for k = -10, 24 do
		local x, _, z = E.at(d + k)
		local q = (x - p.X) ^ 2 + (z - p.Z) ^ 2
		if q < best then
			best, at = q, d + k
		end
	end
	d = at
	-- (Round a rock lying in the way.)
	local side = 0
	for _, q in E.rocks(go) do
		local how = E.rock(q, now() - go)
		if how and q.d > d and q.d < d + 55 and math.abs(q.u) < 9 then
			side = if q.u > 0 then -5 elseif q.u < 0 then 5 else 6
		end
	end
	local x, _, z = E.beside(d + 9 + v * 0.35, side)
	local look = r.CFrame.LookVector
	local to = Vector3.new(x - p.X, 0, z - p.Z)
	local steer = math.clamp(math.atan2(look.X * to.Z - look.Z * to.X, look.X * to.X + look.Z * to.Z) * 3, -1, 1)
	local _, _, _, ax, az = E.at(d + 12 + v * 0.8)
	local _, _, _, bx, bz = E.at(d)
	local turn = math.acos(math.clamp(ax * bx + az * bz, -1, 1))
	local most = if turn > 0.5 then 25 elseif turn > 0.25 then 34 else 99
	_G.LvMove = Vector3.new(steer, 0, if v > most + 3 then 1 elseif v > most then 0 else -1)
end)

till(150, function()
	return player:GetAttribute("LvReady") and player:GetAttribute("NeedsPlot") ~= true and gui:FindFirstChild("Loading") == nil
end)
task.wait(6)
ask:InvokeServer("clock", NOON - 18 * 3600)
say(ask:InvokeServer("park") == true, "put in the car park at the top")
task.wait(12)

-- The start with a real car in each box, then the road's bends. The usual four, and the biggest four.
local function spotAt(at, u, h)
	local x, y, z = E.beside(at, u)
	return Vector3.new(x, y + h, z)
end
do
	local Shape = require(Shared:WaitForChild("CarShape"))
	local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder"))
	local Paint = require(Shared.Models:WaitForChild("Paint"))
	local COLOURS = { "#1f6b3a", "#f2f2f2", "#1565c0", "#c62828" }
	for name, ids in { usual = { "sprint", "gtr", "stallion", "hellcat" }, biggest = { "tusker", "sunscale", "hellcat", "magnate" } } do
		ask:InvokeServer("cars", ids)
		local folder = Instance.new("Folder")
		folder.Name, folder.Parent = "LavaTourCars", workspace
		for i, id in ids do
			till(15, function()
				return Builder.complete(id)
			end)
			local m = Builder.build(id)
			say(m ~= nil and not Builder.boxed(m), `{id} is its real shape`)
			if m then
				pcall(Paint.apply, m, { color = COLOURS[i] })
				m:PivotTo(CFrame.new())
				local _, size = m:GetBoundingBox()
				m:ScaleTo(m:GetScale() * Shape[id][3] / size.Z)
				local cf, big = m:GetBoundingBox()
				local at, u = E.slot(i)
				at -= E.BOX.nose + big.Z / 2
				local a, b = spotAt(at - 4, u, 0), spotAt(at + 4, u, 0)
				-- (Its nose is +z; the middle of its box goes half its height over the road.)
				local road = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi, 0)
				m:PivotTo(road * CFrame.new(0, big.Y / 2, 0) * cf:Inverse())
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") then
						p.Anchored, p.CanCollide = true, false
					end
				end
				m.Parent = folder
			end
		end
		view(`start {name} driver`, spotAt(-66, 3, 8), spotAt(6, 1, 3))
		view(`start {name} above`, spotAt(-22, 0.3, 70), spotAt(-21, 0, 0))
		if name == "usual" then
			view("start front", spotAt(14, -15, 8), spotAt(-28, 2, 2))
		end
		folder:Destroy()
	end
	for k, at in { 132, 736, 1360 } do
		view(`bend {k} driver`, spotAt(at - 45, 0, 8), spotAt(at + 5, 0, 1), 5)
		view(`bend {k} above`, spotAt(at, 1, 60), spotAt(at, 0, 0), 5)
	end
	held = nil
end
local park = { x = EK.PARK.x, y = EK.PARK.y, z = EK.PARK.z, yaw = EK.PARK.yaw }
local D = EK.DESK
count()
view("friday crater", by(park, 30, 26, -70), by(EK.road(-30), -40, 0, 0))
measure("Friday evening at the top")
view("desk", by(park, D.u + 13, 6, D.v - 3), by(park, D.u, 5, D.v))
view("needle", by(park, D.u + 5, 7.6, D.v), by(park, D.u, 4.6, D.v), 5)
view("top board", by(EK.boards[2], 0, 8.2, -17), by(EK.boards[2], 0, 8.2, 0))
view("tongue", by(EK.road(E.CHUTES[1].d - 36), 0, 9, 0), Vector3.new(table.unpack(E.CHUTES[1].a)))
held = nil
say(workspace:FindFirstChild("LavaRun") ~= nil and workspace:FindFirstChild("MountEmber") ~= nil, "the boards and the crater are up")

-- A run.
ask:InvokeServer("clock", NOON - 45)
say(ask:InvokeServer("line") == true, "at the start gate")
task.wait(3)
local Cards = require(Client.Popups.LavaCards)
local Lava = require(Client.Eruption)
Cards.run(Lava.kept(), now, function() end)
task.wait(1)
print("LAVA view run card")
task.wait(6)
Cards.close()
Lava.join()
say(till(8, function()
	return events.down
end) ~= nil, "down for the wave")
say(till(45, function()
	return events.grid
end) ~= nil, "called to the grid")
till(12, function()
	return go and now() > go
end)
count()
print("LAVA view run")
local ended = till(90, function()
	return events.home or events.caught or events.over
end)
measure("on the way down, chased")
say(events.home ~= nil, if events.home then string.format("home %.1f s ahead, medal %d, %d coins", events.home.lead / 100, events.home.medal, events.home.coins) else `the run ended {ended and ended.op} {ended and ended.why}`)
task.wait(4)
print("LAVA view result")
task.wait(8)
local k = ask:InvokeServer("kept")
say(k and (not events.home or k.medal == events.home.medal), "the medal's kept")
pcall(require(Client.Hud).close)
for _, o in gui:GetDescendants() do
	if o.Name == "Popup" and o:IsA("GuiObject") then
		o:Destroy()
	end
end
_G.KitSkip()

-- And stood still.
events, still = {}, true
ask:InvokeServer("clock", NOON + 120 - 25)
ask:InvokeServer("line")
task.wait(3)
Lava.join()
till(40, function()
	return events.grid
end)
till(12, function()
	return go and now() > go + 1
end)
say(till(15, function()
	return events.caught
end) ~= nil, "stood still, the lava gets the car")
task.wait(4)
local r = root()
say(r ~= nil and (r.Position - Vector3.new(park.x, r.Position.Y, park.z)).Magnitude < 60, "and it's put back in the car park")
count()
view("eruption", by(park, 40, 34, -80), by(EK.road(-30), -40, 0, 0))
measure("watching the eruption")
view("road of lava", by(EK.road(60), 16, 14, 0), by(EK.road(0), 0, 0, 0))
view("top board now", by(EK.boards[2], 0, 8.2, -17), by(EK.boards[2], 0, 8.2, 0), 5)
held = nil
say(errors == 0, `{errors} script errors`)
print("LAVA done")
board.Text ..= "\nLAVA DONE"
player:SetAttribute("LavaDone", true) -- (forgetour goes on from here)
