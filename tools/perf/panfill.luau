--!nocheck
-- What pops in while panning round My Town. Run on the CLIENT of a Studio play-test once the
-- loading screen has lifted, in the town view. It pans the town camera (TownCamera.lookAt, as a
-- drag does) to 8 spots round the town and back, _G.PAN_HOLD seconds (3) at each, gliding there
-- over _G.PAN_GLIDE seconds (1). For each leg it prints "PANFILL {json}":
--   added     parts that arrived in the camera's view (within 1,500 studs) during the leg;
--   bySource  where they came from (the workspace child they're under), top 5;
--   queue     ContentProvider downloads waiting at the end of the leg;
--   hitches   frames over 100 ms; worstMs the worst frame; fps.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")

local HOLD = tonumber(_G.PAN_HOLD) or 3
local GLIDE = tonumber(_G.PAN_GLIDE) or 1
local player = Players.LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local TownCamera = require(Client:WaitForChild("TownCamera"))
local Town = require(Client:WaitForChild("Town"))

local folder = Town.folder()
local origin = folder and folder:GetAttribute("Origin")
if not origin then
	print("PANFILL no town")
	return
end

local function inView(p: BasePart): boolean
	local cam = workspace.CurrentCamera
	if not p.Parent or p.Transparency >= 1 then
		return false
	end
	if (p.Position - cam.CFrame.Position).Magnitude > 1500 then
		return false
	end
	local v, on = cam:WorldToViewportPoint(p.Position)
	return on and v.Z > 0
end
local function sourceOf(p: Instance): string
	local top = p
	while top.Parent and top.Parent ~= workspace do
		top = top.Parent
	end
	return top.Name
end

local added, bySource = 0, {}
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") then
		-- (Next frame: a part is often parented before it's moved into place.)
		task.defer(function()
			if d:IsA("BasePart") and inView(d) then
				added += 1
				local s = sourceOf(d)
				bySource[s] = (bySource[s] or 0) + 1
			end
		end)
	end
end)

local R = 420
local legs = {
	Vector3.new(R, 0, 0), Vector3.new(R, 0, R), Vector3.new(0, 0, R), Vector3.new(-R, 0, R),
	Vector3.new(-R, 0, 0), Vector3.new(-R, 0, -R), Vector3.new(0, 0, -R), Vector3.new(R, 0, -R), Vector3.zero,
}
local from = origin
for i, off in legs do
	local to = origin + off
	added, bySource = 0, {}
	local worst, hitches, frames = 0, 0, 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		worst = math.max(worst, dt)
		if dt > 0.1 then
			hitches += 1
		end
	end)
	local t0 = os.clock()
	while os.clock() - t0 < GLIDE do
		local a = (os.clock() - t0) / GLIDE
		TownCamera.lookAt(from:Lerp(to, a))
		RunService.RenderStepped:Wait()
	end
	TownCamera.lookAt(to)
	task.wait(HOLD)
	conn:Disconnect()
	from = to
	local list = {}
	for k, n in bySource do
		table.insert(list, { k = k, n = n })
	end
	table.sort(list, function(a, b)
		return a.n > b.n
	end)
	local top = {}
	for j = 1, math.min(5, #list) do
		top[list[j].k] = list[j].n
	end
	print("PANFILL " .. HttpService:JSONEncode({
		leg = i,
		off = { off.X, off.Z },
		added = added,
		bySource = top,
		queue = ContentProvider.RequestQueueSize,
		hitches = hitches,
		worstMs = math.floor(worst * 1000),
		fps = math.floor(frames / (os.clock() - t0)),
		cam = { math.floor(workspace.CurrentCamera.CFrame.Position.X), math.floor(workspace.CurrentCamera.CFrame.Position.Z) },
	}))
end
print("PANFILL done")
