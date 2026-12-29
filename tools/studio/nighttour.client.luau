--!nocheck
-- The night's Studio tour, on the player's screen (tools/studio/nightbuild.py). Runs by itself once the
-- town is up, about 12 minutes; nothing to click. Take pictures of the window every 3 seconds: each stop
-- prints NTLOOK <name> with the time it's ready, holds still for HOLD seconds, then prints NTNEXT.
-- NTDONE at the end.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
player:SetAttribute("CrAuto", false)
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Metro = require(Shared:WaitForChild("Metro"))
local Land = require(Shared:WaitForChild("Landscape"))
local Cata = require(Shared:WaitForChild("Catacombs"))
local put = RS:WaitForChild("NtPut", 60)
local HOLD = 7

-- Every shrub as it's made (PlantSway.add), to stand by one and walk past it.
local shrubs = {}
do
	local Sway = require(Client:WaitForChild("PlantSway"))
	local add = Sway.add
	Sway.add = function(model, piece, sway, frame)
		if sway.r > 1 and sway.give < 0.29 then
			table.insert(shrubs, { part = piece, r = sway.r, give = sway.give, foot = frame * Vector3.new(sway.x, sway.y, sway.z) })
		end
		return add(model, piece, sway, frame)
	end
end

local view, fov, walkTo = nil, 60, nil
RunService:BindToRenderStep("NightTour", 5000, function()
	local v = if type(view) == "function" then view() else view
	if v then
		local c = workspace.CurrentCamera
		c.CameraType = Enum.CameraType.Scriptable
		c.CFrame, c.FieldOfView = v, fov
		c.Focus = v * CFrame.new(0, 0, -20)
	end
end)
local hiding = false
local hidden = {}
RunService.Heartbeat:Connect(function()
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Name ~= "TestBuild" and hiding and g.Enabled then
			hidden[g] = true
			g.Enabled = false
		end
	end
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if walkTo and human then
		human:MoveTo(walkTo)
	end
end)
local function hide(on)
	hiding = on
	if not on then
		for g in hidden do
			g.Enabled = true
		end
		table.clear(hidden)
	end
end

local t0 = os.clock()
local function look(name, secs, extra)
	print(string.format("NTLOOK %s at %.0f s %s", name, os.clock() - t0, extra or ""))
	task.wait(secs or HOLD)
	print("NTNEXT")
end
-- Waits for the real ground under a point (without it nothing there can be judged).
local function ground(at)
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { workspace.Terrain }
	for _ = 1, 24 do
		local hit = workspace:Raycast(at + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), only)
		if hit then
			return string.format("real ground at %.1f", hit.Position.Y)
		end
		task.wait(0.5)
	end
	return "NO REAL GROUND: don't judge this"
end
local function stop(name, from, to, settle, angle)
	put:InvokeServer(from + (from - to).Unit * 6)
	view, fov = CFrame.lookAt(from, to), angle or 60
	local g = ground(to)
	task.wait(settle or 5)
	look(name, nil, g)
end
local function at(u, v, h)
	local x, z = Metro.toWorld(u, v)
	return Vector3.new(x, 20.5 + h, z)
end

local function suburbs()
	stop("suburbs roadside shops, crack in the snow", at(384, 9235, 16), at(384, 9200, 2), 8)
	stop("suburbs roadside shops, low and close", at(420, 9232, 5), at(384, 9206, 0))
	stop("suburbs Auto Row edging", at(260, 9232, 8), at(180, 9230, 2))
	stop("suburbs bend from above", at(3530, 9262, 26), at(3522, 9310, 0), 7)
	stop("suburbs bend, low along it", at(3440, 9240, 7), at(3560, 9290, 0))
	stop("suburbs street and sidewalk", at(1000, 9235, 8), at(1085, 9226, 3), 7)
	stop("suburbs front yard and house edge", at(1085, 9150, 14), at(1130, 9176, 1))
	stop("suburbs house edges, low", at(1100, 9168, 5), at(1160, 9143, 1))
end

local function shrub()
	local x, z = -5430, -2500
	local eye = Vector3.new(x, Land.sample(x, z).h + 6, z)
	put:InvokeServer(eye + Vector3.new(0, -2, 14))
	view, fov = CFrame.lookAt(eye, eye + Vector3.new(0, -1, -8)), 60
	task.wait(10)
	local best, near = nil, math.huge
	for _, b in shrubs do
		local d = (b.foot - Vector3.new(x, b.foot.Y, z)).Magnitude
		if b.part:IsDescendantOf(workspace) and b.part.Transparency < 1 and d < near then
			best, near = b, d
		end
	end
	if not best then
		print("NTFAIL no shrub of", #shrubs)
		return
	end
	local foot = best.foot
	local from = foot + Vector3.new(0, 3.2, best.r + 11)
	view = CFrame.lookAt(from, foot + Vector3.new(0, 1, 0))
	put:InvokeServer(foot + Vector3.new(-14, 4, best.r + 0.8), true)
	task.wait(3)
	look("shrub at rest, does it sit in the ground")
	local rest, most = best.part.CFrame, 0
	local watch = RunService.Heartbeat:Connect(function()
		most = math.max(most, math.acos(math.clamp(rest.UpVector:Dot(best.part.CFrame.UpVector), -1, 1)))
	end)
	print("NTLOOK shrub, walking past it")
	for i = 1, 6 do
		walkTo = foot + Vector3.new(if i % 2 == 1 then 12 else -12, 0, best.r + 0.8)
		task.wait(2.6)
	end
	walkTo = nil
	watch:Disconnect()
	print(string.format("NTSHRUB r=%.1f tipped %.1f degrees", best.r, math.deg(most)))
end

local function chest()
	local S = Cata.SHACK
	local function G(x, up, z)
		return Vector3.new(x, Land.sample(x, z).h + up, z)
	end
	stop("bone chest smoke from far", G(3860, 10, 3800), Vector3.new(S.x, S.y + 70, S.z), 12)
	stop("bone chest smoke from the road", G(3330, 9, 3904), G(3445, 12, 3916), 5)
	stop("bone chest shack and chimney", G(3640, 10, 3888), G(3440, 10, 3912), 5)
end

-- The nearest cars to the camera's spot: driving, or parked at the kerb.
local function cars(where, parked, n)
	local out = {}
	local folder = workspace:FindFirstChild("RoadTraffic")
	for _, m in if parked then workspace:GetDescendants() elseif folder then folder:GetChildren() else {} do
		if m:IsA("Model") and (not parked or m:GetAttribute("Parked")) then
			local d = (m:GetPivot().Position - where).Magnitude
			if d < 900 then
				table.insert(out, { m = m, d = d, name = m:GetAttribute("Model") or m.Name })
			end
		end
	end
	table.sort(out, function(a, b)
		return a.d < b.d
	end)
	-- (Different ones, where there are.)
	local seen, pick = {}, {}
	for _, c in out do
		if not seen[c.name] and #pick < n then
			seen[c.name] = parked == nil or not parked
			table.insert(pick, c)
		end
	end
	return pick
end
-- Rides beside a car: from its front quarter, `far` studs off.
local function beside(m, far, up, back)
	return function()
		local p = m:GetPivot()
		local from = p * Vector3.new(0.7 * far, up, (if back then -0.7 else 0.7) * far)
		return CFrame.lookAt(from, p.Position + Vector3.new(0, 2, 0))
	end
end
local function street(detail)
	local C = require(Shared:WaitForChild("CityStreets"))
	local d = C.MERIDIAN
	local x, z = C.toWorld(d, d.xs[9], (d.zs[5] + d.zs[6]) / 2)
	local here = Vector3.new(x, d.y + 4, z)
	put:InvokeServer(here)
	view, fov = CFrame.lookAt(here + Vector3.new(0, 14, 30), here), 60
	task.wait(if detail then 5 else 14)
	return here
end
local function traffic()
	pcall(require(Client:WaitForChild("TownCamera")).setWalking, true, true) -- (no traffic shows in the town view)
	hide(true)
	local here = street()
	local shown = {}
	for turn = 1, 7 do
		-- (One the game puts away, or sends off elsewhere, is dropped for the next.)
		local c, last = nil, nil
		local from = os.clock()
		local good = 0
		while os.clock() - from < 25 and good < 7 do
			if not c then
				for _, x in cars(workspace.CurrentCamera.CFrame.Position, false, 30) do
					if not shown[x.name] and x.m:GetPivot().Position.Y > -50 then
						c = x
						break
					end
				end
				last, good = nil, 0
				if c then
					view, fov = beside(c.m, 17, 5, turn % 2 == 0), 60
				end
			end
			local dt = task.wait()
			if c then
				local p = c.m:GetPivot().Position
				if last and (p - last).Magnitude > 25 then
					c = nil
				else
					local was = math.floor(good)
					good += dt
					if was < 1 and good >= 1 then
						print(string.format("NTLOOK traffic %s at %.0f s, %.0f studs a second", c.name, os.clock() - t0, last and (p - last).Magnitude / dt or 0))
					end
					last = p
				end
			end
		end
		if c then
			shown[c.name] = true
		end
		print("NTNEXT")
	end
	view = nil
	local _ = here
end
local function police()
	view, fov = nil, 60
	put:InvokeServer(player.Character:GetPivot().Position, true) -- (free to move again)
	local Police = require(Client:WaitForChild("Police"))
	player:SetAttribute("CkRun", "car")
	local from = os.clock()
	while #Police._cops == 0 and os.clock() - from < 25 do
		task.wait(0.2)
	end
	local c = Police._cops[1]
	if not c then
		print("NTFAIL no police car came")
	else
		view = beside(c.model, 17, 5)
		task.wait(1)
		look("police car, front", 6)
		c = Police._cops[1] or c
		view = beside(c.model, 17, 5, true)
		look("police car, back", 6)
	end
	player:SetAttribute("CkRun", "stop")
	view = nil
	task.wait(1)
	local me = player.Character and player.Character:GetPivot()
	if me then
		view = CFrame.lookAt(me * Vector3.new(13, 5, -13), me.Position)
		look("your own car, parked after the chase", 5)
	end
end

local function crates()
	view = nil
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	hide(false)
	for _, s in { "idle-street", "idle-gold", "idle-diamond", "gold 0.1", "gold 0.5", "hat 1.5" } do
		player:SetAttribute("CrShow", s)
		-- (Openings stop themselves within about 8 s.)
		task.wait(if string.find(s, " ") then 9 else 5)
		look("crate " .. s, 5)
	end
	-- Every car owned: paints and hats stand on the plinths instead.
	local store = require(Shared.Game.store)
	local data = require(Shared.Game.data)
	local was = store.useGame.getState().cars
	local all = table.clone(was)
	for i, c in data.CARS or {} do
		table.insert(all, { uid = "nt" .. i, model = c.id, color = c.colors[1], upgrades = table.clone(was[1].upgrades) })
	end
	store.useGame.setState({ cars = all })
	for _, s in { "idle-gold", "idle-diamond" } do
		player:SetAttribute("CrShow", s)
		task.wait(6)
		look("every car owned, crate " .. s, 5)
	end
	store.useGame.setState({ cars = was })
	player:SetAttribute("CrShow", "")
	task.wait(1)
	player:SetAttribute("CrGo", "gold diamond")
	task.wait(24)
	player:SetAttribute("CrShow", "")
end

local function town()
	hide(false)
	view, fov = nil, 60
	local TownCamera = require(Client:WaitForChild("TownCamera"))
	pcall(TownCamera.setWalking, false)
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	task.wait(5)
	local screen = workspace.CurrentCamera.ViewportSize
	print(string.format("NTLOOK town bubbles, joystick over the arcade: NOW MAKE THE WINDOW SMALL (game view about 844 x 390); it's %d x %d", screen.X, screen.Y))
	-- The view slides about; at each place, which bubbles show, and how often each blinks while it's still.
	local home = nil
	do
		local f = workspace.CurrentCamera.CFrame
		home = f.Position + f.LookVector * (f.Position.Y / math.max(0.1, -f.LookVector.Y))
	end
	task.wait(12) -- (for the window to be made small)
	for n, off in { { 0, 0 }, { 40, 40 }, { -40, 0 }, { 0, -40 }, { 60, -20 }, { -60, 40 }, { 20, 60 } } do
		pcall(TownCamera.lookAt, home + Vector3.new(off[1], 0, off[2]))
		task.wait(3)
		local was, flips, on, all = {}, 0, 0, 0
		local from = os.clock()
		while os.clock() - from < 6 do
			for _, g in player.PlayerGui:GetDescendants() do
				if g:IsA("BillboardGui") and (g.Name == "Job" or g.Name == "Arcade") then
					if was[g] ~= nil and was[g] ~= g.Enabled then
						flips += 1
					end
					was[g] = g.Enabled
				end
			end
			task.wait(0.1)
		end
		for _, shown in was do
			all += 1
			on += if shown then 1 else 0
		end
		screen = workspace.CurrentCamera.ViewportSize
		print(string.format("NTTOWN place %d, %d x %d, %d of %d bubbles showing, %d blinks in 6 s", n, screen.X, screen.Y, on, all, flips))
	end
	print("NTNEXT")
end

while not player:GetAttribute("CoverLifted") do
	task.wait(0.5)
end
task.wait(6)
t0 = os.clock()
pcall(require(Client:WaitForChild("TownCamera")).setWalking, true, true)
task.wait(1)
hide(true)
for _, s in { { "town", town }, { "traffic", traffic } } do
	print("NTPART", s[1], string.format("%.0f s", os.clock() - t0))
	local ok, why = pcall(s[2])
	if not ok then
		print("NTFAIL", s[1], why)
	end
end
print("NTDONE", string.format("%.0f s", os.clock() - t0))
