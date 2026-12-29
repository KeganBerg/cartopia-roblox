--!nocheck
-- The race scenery's Studio check (tools/studio/racebuild.py puts it in a throwaway build).
-- Set on workspace, from the client or the server:
--   RcGo    "all", or one: "strip beach", "strip main plain", "kart canyon", "kart docks"
--   RcHold  0..1 : stops the camera that far along, to look or take a picture (nil flies)
--   RcSide  degrees the camera turns to a side while it's held
-- "plain" is the scenery as it was (the strips only). Each flight prints one RACELOG line: frames a
-- second on average and in the slowest twentieth, after one with its parts and how long it took to build.
-- (DetailTest = "phone" before Play, for the phone's share of the detail.)
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui", 60)

-- Whoever sees this window must see it's a test.
local sign = Instance.new("ScreenGui")
sign.Name, sign.DisplayOrder, sign.IgnoreGuiInset, sign.ResetOnSpawn = "TestBuild", 10000, true, false
local l = Instance.new("TextLabel")
l.Size, l.Position, l.AnchorPoint = UDim2.fromOffset(620, 40), UDim2.new(0.5, 0, 0, 6), Vector2.new(0.5, 0)
l.BackgroundColor3, l.TextColor3, l.TextSize, l.Font = Color3.fromRGB(200, 30, 30), Color3.new(1, 1, 1), 24, Enum.Font.GothamBold
l.Text = "TEST BUILD, not the live game: checking the race tracks"
l.Parent = sign
sign.Parent = gui

local Client = player:WaitForChild("PlayerScripts", 60):WaitForChild("Client", 60)
local busy, view = false, nil
-- (A window that isn't in front is held at about 15 frames a second: each reading says which it was.)
local front, UIS = "not known", game:GetService("UserInputService")
UIS.WindowFocused:Connect(function()
	front = true
end)
UIS.WindowFocusReleased:Connect(function()
	front = false
end)
RunService:BindToRenderStep("RaceTour", 5000, function(dt)
	if view then
		view(dt)
	end
end)

local function clear()
	for _, g in gui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= sign then
			g.Enabled = false
		end
	end
end

local Stats = game:GetService("Stats")
local STATS = { "RenderCPUFrameTime", "RenderGPUFrameTime", "SceneTriangleCount", "SceneDrawcallCount", "ShadowsTriangleCount", "ShadowsDrawcallCount" }

local function fly(name, seconds, at, fog)
	local DayNight = require(Client.DayNight)
	local owner = Instance.new("Folder")
	owner.Name = "RaceTourFog"
	owner.Parent = workspace
	fog.owner = owner
	DayNight.setRaceFog(fog)
	local t0, times, tally = nil, {}, {}
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local done = false
	view = function(dt)
		-- (The first two seconds only settle.)
		t0 = t0 or os.clock() + 2
		local hold = workspace:GetAttribute("RcHold")
		local k = hold or math.clamp((os.clock() - t0) / seconds, 0, 1)
		local cf = at(k)
		cam.CFrame = cf * CFrame.Angles(0, math.rad(if hold then workspace:GetAttribute("RcSide") or 0 else 0), 0)
		cam.Focus = cam.CFrame * CFrame.new(0, 0, -40)
		if os.clock() > t0 and not hold then
			table.insert(times, dt)
			for _, key in STATS do
				local ok, v = pcall(function()
					return (Stats :: any)[key]
				end)
				if ok and type(v) == "number" then
					local e = tally[key] or { 0, 0 }
					e[1] += v
					e[2] += 1
					tally[key] = e
				end
			end
		end
		done = k >= 1 and not hold
	end
	local limit = os.clock() + seconds + 6
	while not done and (os.clock() < limit or workspace:GetAttribute("RcHold")) do
		task.wait(0.1)
		clear()
	end
	view = nil
	table.sort(times)
	local sum = 0
	for _, t in times do
		sum += t
	end
	local slow = times[math.max(1, math.ceil(#times * 0.95))] or 1
	-- (What the picture costs, whatever the window is held to: ms a frame, triangles, draw calls.)
	local cost = {}
	for _, key in STATS do
		if tally[key] and tally[key][2] > 0 then
			table.insert(cost, string.format("%s=%.4g", key, tally[key][1] / tally[key][2]))
		end
	end
	print("RACELOG cost " .. name .. " " .. table.concat(cost, " "))
	print(string.format("RACELOG %s frames=%d fps=%.0f slowest5%%=%.0f front=%s", name, #times, #times / math.max(sum, 1e-3), 1 / slow, tostring(front)))
	owner:Destroy()
end

local function parts(m)
	local n, mesh = 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			mesh += if d:IsA("MeshPart") then 1 else 0
		end
	end
	return `{n} parts, {mesh} meshes`
end

local function strip(id, plain)
	workspace:SetAttribute("RcPlain", plain or nil)
	local DragStrip = require(Client.DragStrip)
	local look = require(RS.Shared.Game.scene_venues).venue(id)
	DragStrip.dropStrip()
	local t = os.clock()
	local m, far = DragStrip.strip(look.id, "quarter", 1000)
	require(Client.VenueDress).start()
	local scene = m:FindFirstChild("Scene")
	print(`RACELOG strip {id}: {parts(m)}, scenery {scene and scene:GetPivot() and #scene:GetChildren()}, built in {math.floor((os.clock() - t) * 1000)} ms`)
	require(Client.Preload).run({ m, far }, 15)
	local base = Vector3.new(-30000, 0, 0)
	local fog = { color = Color3.fromHex(look.fog):Lerp(Color3.fromHex(look.sky), 0.5), near = look.fogNear * 12.5, far = look.fogFar * 12.5 }
	fly(`strip {id} {if plain then "plain" else "sculpted"}`, 8, function(k)
		local z = k * 960
		if far then
			far:PivotTo(CFrame.new(base + Vector3.new(0, 0, z)))
		end
		return CFrame.lookAt(base + Vector3.new(3.75, 22, z - 50), base + Vector3.new(2.25, 3, z + 30))
	end, fog)
	DragStrip.dropStrip()
	workspace:SetAttribute("RcPlain", nil)
end

local function kart(id)
	local K = require(RS.Shared.Game.kart)
	local KartWorld = require(Client.KartWorld)
	for _, def in K.TRACKS do
		if def.id == id then
			local t = K.buildTrack(def)
			local b = os.clock()
			local m = KartWorld.circuit(t)
			local art = m:FindFirstChild("Scenery")
			print(`RACELOG kart {id}: {parts(m)}, sculpted={art ~= nil}, built in {math.floor((os.clock() - b) * 1000)} ms`)
			require(Client.Preload).run({ m }, 15)
			local n, moved = t.n, 0
			local function spot(s)
				local i = math.floor(s) % n
				local j, f = (i + 1) % n, s % 1
				return Vector3.new(t.x[i] + (t.x[j] - t.x[i]) * f, 0, t.z[i] + (t.z[j] - t.z[i]) * f)
			end
			fly(`kart {id}`, 14, function(k)
				local here = spot(k * n)
				local ahead = spot(k * n + n * 0.02)
				local dir = (ahead - here).Unit
				local at = KartWorld.W(here.X, 0, here.Z)
				if os.clock() - moved > 0.25 then
					moved = os.clock()
					KartWorld.detail(at)
				end
				return CFrame.lookAt(at - dir * 26 + Vector3.new(0, 15, 0), at + dir * 30 + Vector3.new(0, 3, 0))
			end, { color = Color3.fromHex(KartWorld.FOG), near = 1000, far = 3400 })
		end
	end
end

local function go()
	local what = workspace:GetAttribute("RcGo")
	if busy or not what or what == "" then
		return
	end
	busy = true
	local list = if what == "all"
		then { "kart main", "kart docks", "kart canyon", "strip beach plain", "strip beach", "strip main plain", "strip main", "strip farm plain", "strip farm", "strip farm", "strip farm plain", "strip snow", "strip desert", "strip docks" }
		else { what }
	require(Client.TownCamera).setPaused(true)
	for _, one in list do
		local kind, id, plain = string.match(one, "^(%a+) (%a+) ?(%a*)$")
		local ok, err = pcall(function()
			if kind == "kart" then
				kart(id)
			elseif kind == "strip" then
				strip(id, plain == "plain")
			end
		end)
		if not ok then
			warn("RACELOG failed", one, err)
		end
	end
	print("RACELOG done", what)
	workspace:SetAttribute("RcGo", nil)
	busy = false
end
workspace:GetAttributeChangedSignal("RcGo"):Connect(go)
-- Ready once the race meshes are in the library, or after three minutes as it is.
task.spawn(function()
	local Builder = require(RS.Shared.Models.Builder)
	local Race = require(RS.Shared.Models.RaceScenery)
	local t = os.clock()
	local left = 1
	while left > 0 and os.clock() - t < 180 do
		task.wait(3)
		clear()
		left = 0
		for name, list in Race.MODELS do
			if name:sub(1, 10) == "race:kart-" or name:sub(1, 11) == "race:scene-" then
				for _, p in list do
					if p[1] == "m" and not Builder.hasMesh(p[13]) and not (RS:FindFirstChild("MeshLibrary") and RS.MeshLibrary:FindFirstChild(p[13])) then
						left += 1
					end
				end
			end
		end
	end
	print(string.format("RACELOG ready after %.0f s, %d meshes missing", os.clock() - t, left))
	go()
end)
