--!nocheck
-- The jungle temple's Studio check, on the player's screen (see serpenttour.server.luau). Set these on
-- the player from the CLIENT (or the server):
--   StRoom  walls | idol | boulder | cisterns | watchers | halls | heart | coil | out : go in there
--   StAt    "u,y,v" : stand there in the room you're in
--   StWalk  "u,v u,v ..." : walk there on foot
--   StCam   "u,y,v u,y,v" : look from the first to the second (in a room: its own numbers; outside: the
--           world's); "" gives the camera back
--   StDo    notes | drive (steers the Basilisk up the coil) | hands (gives the wheel back)
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Rooms = require(Shared:WaitForChild("SerpentRooms"))

local function root()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function here()
	local r = root()
	return r and Rooms.where(r.Position.X, r.Position.Y, r.Position.Z)
end
local function numbers(s)
	local t = {}
	for n in string.gmatch(s, "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
local function world(u, y, v)
	local id = here()
	if not id then
		return Vector3.new(u, y, v)
	end
	local w = Rooms.at(id, u, y, v)
	return Vector3.new(w.x, w.y, w.z)
end
local function on(name, f)
	player:GetAttributeChangedSignal(name):Connect(function()
		local v = player:GetAttribute(name)
		if v ~= nil then
			local ok, err = pcall(f, v)
			print("STOUR", name, v, ok, err or "", "in", here())
		end
	end)
end
on("StRoom", function(id)
	_G.StGo(if id == "out" then nil else id)
end)
on("StAt", function(s)
	local n = numbers(s)
	player.Character:PivotTo(CFrame.new(world(n[1], n[2] + 3.4, n[3])) * CFrame.Angles(0, math.pi, 0))
end)
on("StWalk", function(s)
	local n = numbers(s)
	for i = 1, #n, 2 do
		local h = player.Character:FindFirstChildOfClass("Humanoid")
		local to = world(n[i], 0, n[i + 1])
		h:MoveTo(Vector3.new(to.X, root().Position.Y, to.Z))
		h.MoveToFinished:Wait()
	end
end)
local cam = nil
on("StCam", function(s)
	local n = numbers(s)
	cam = if #n == 6 then CFrame.lookAt(world(n[1], n[2], n[3]), world(n[4], n[5], n[6])) else nil
end)
RunService:BindToRenderStep("StCam", 5000, function()
	if cam then
		workspace.CurrentCamera.CFrame = cam
	end
end)

-- Up the coil: towards the road's middle a little way on, round the fallen columns.
local function steer(r)
	if not player:GetAttribute("SerpentRun") or here() ~= "coil" then
		return Vector3.zero
	end
	local u, y, v = Rooms.into("coil", r.Position.X, r.Position.Y - 3, r.Position.Z)
	local k = Rooms.coilAlong(u, y, v)
	local C = Rooms.COIL
	local to
	if k == 0 then
		-- Off the lift: round the half circle to the foot.
		local best, bestD = 0, math.huge
		for i = 0, 40 do
			local a, b = Rooms.coilLead(i / 40)
			local d = (a - u) ^ 2 + (b - v) ^ 2
			if d < bestD then
				best, bestD = i / 40, d
			end
		end
		if best > 0.85 then
			local a, h, b = Rooms.coilRoad(2)
			to = world(a, h, b)
		else
			local a, b = Rooms.coilLead(best + 0.15)
			to = world(a, 0, b)
		end
	else
		local off = 0
		for _, f in C.FALLEN do
			if f[1] > k - 1 and f[1] < k + 7 then
				off = -f[2] * 7
			end
		end
		local a, h, b = Rooms.coilRoad(k + 3, C.R + off)
		to = world(a, h, b)
	end
	local d = r.CFrame:PointToObjectSpace(to)
	return Vector3.new(math.clamp(math.atan2(d.X, -d.Z) * 2.5, -1, 1), 0, -1)
end
on("StDo", function(what)
	if what == "notes" then
		require(Client:WaitForChild("Popups"):WaitForChild("PilarNotebook")).open()
	elseif what == "drive" then
		_G.StMove = steer
		task.spawn(function()
			while _G.StMove do
				task.wait(3)
				local r = root()
				if r and here() == "coil" then
					local u, y, v = Rooms.into("coil", r.Position.X, r.Position.Y - 3, r.Position.Z)
					print(string.format("STOUR along %.0f of %d, walls %.0f, speed %.0f", Rooms.coilAlong(u, y, v), Rooms.COIL.END, Rooms.coilShut(workspace:GetServerTimeNow() - (player:GetAttribute("SerpentRun") or 0) + Rooms.COIL.TIME), r.AssemblyLinearVelocity.Magnitude))
				end
			end
		end)
	elseif what == "hands" then
		_G.StMove = nil
	end
end)
-- A local build has the old far copy of the land, from before the valley: a publish makes it afresh.
task.spawn(function()
	while true do
		local far = workspace:FindFirstChild("Horizon")
		for _, p in if far then far:GetDescendants() else {} do
			if p:IsA("BasePart") and (p.Position - Vector3.new(-6700, p.Position.Y, 6700)).Magnitude < 1600 then
				p.LocalTransparencyModifier = 1
			end
		end
		task.wait(2)
	end
end)
print("STOUR client ready")
