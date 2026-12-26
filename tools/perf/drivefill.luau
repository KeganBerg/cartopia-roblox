--!nocheck
-- What pops into view at driving speed. Run on the CLIENT of a Studio play-test after the loading
-- screen has lifted. It switches to the on-foot camera and carries your character along a straight
-- line from your town towards the hub (or _G.DRIVE_TO, a Vector3) at _G.DRIVE_SPEED studs a second
-- (150, a fast car), riding the ground, for _G.DRIVE_SECS seconds (20). Every second it prints
-- "DRIVEFILL {json}": parts that arrived in the camera's view that second (within 1,500 studs),
-- by source (top 3), downloads waiting, hitches (> 100 ms) and the worst frame.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")

local SPEED = tonumber(_G.DRIVE_SPEED) or 150
local SECS = tonumber(_G.DRIVE_SECS) or 20
local player = Players.LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local TownCamera = require(Client:WaitForChild("TownCamera"))
local Town = require(Client:WaitForChild("Town"))

local folder = Town.folder()
local origin = folder and folder:GetAttribute("Origin") or Vector3.zero
local target = _G.DRIVE_TO or Vector3.zero
if (target - origin).Magnitude < 100 then
	target = origin + Vector3.new(3000, 0, 0)
end
local dir = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z).Unit

if not TownCamera.isWalking() then
	TownCamera.setWalking(true, true)
	task.wait(2)
end
local char = player.Character
local root = char and char:FindFirstChild("HumanoidRootPart")
if not root then
	print("DRIVEFILL no character")
	return
end
root.Anchored = true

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
		task.defer(function()
			if d:IsA("BasePart") and inView(d) then
				added += 1
				local s = sourceOf(d)
				bySource[s] = (bySource[s] or 0) + 1
			end
		end)
	end
end)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { char }
local pos = origin + dir * 200
local worst, hitches = 0, 0
local t0 = os.clock()
local nextReport = 1
local conn = RunService.RenderStepped:Connect(function(dt)
	worst = math.max(worst, dt)
	if dt > 0.1 then
		hitches += 1
	end
	pos += dir * SPEED * dt
	local hit = workspace:Raycast(Vector3.new(pos.X, 400, pos.Z), Vector3.new(0, -800, 0), params)
	local y = if hit then hit.Position.Y + 4 else pos.Y
	root.CFrame = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + dir)
	workspace.CurrentCamera.Focus = root.CFrame
end)
while os.clock() - t0 < SECS do
	task.wait(0.05)
	if os.clock() - t0 >= nextReport then
		local list = {}
		for k, n in bySource do
			table.insert(list, { k = k, n = n })
		end
		table.sort(list, function(a, b)
			return a.n > b.n
		end)
		local top = {}
		for j = 1, math.min(3, #list) do
			top[list[j].k] = list[j].n
		end
		print("DRIVEFILL " .. HttpService:JSONEncode({
			s = nextReport,
			added = added,
			bySource = top,
			queue = ContentProvider.RequestQueueSize,
			hitches = hitches,
			worstMs = math.floor(worst * 1000),
			at = { math.floor(pos.X), math.floor(pos.Z) },
		}))
		added, bySource, worst, hitches = 0, {}, 0, 0
		nextReport += 1
	end
end
conn:Disconnect()
root.Anchored = false
print("DRIVEFILL done")
