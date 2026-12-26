--!nocheck
-- How fast a place fills in after a warp. Run on the CLIENT of a Studio play-test (client command
-- bar, or the Studio MCP as client code), once the loading screen has lifted. For each place in
-- _G.WARP_SPOTS (default below) it asks for the land round the place to stream in, moves your
-- character there (as the Warp menu's places do), then samples every 0.25 s for _G.WARP_SETTLE
-- seconds (20): the parts within 400 studs, frames a second, the worst frame, client LuaHeap. It
-- prints one "WARPFILL {json}" line per place with:
--   streamS   how long the streaming request took (the server's RequestStreamAroundAsync does
--             the same before a real warp);
--   p50S/p90S seconds after arriving until the part count had made half / 90% of its change since
--             the warp (what the player sees as "the world loading in");
--   before/final parts in the workspace before the warp and at the end; hitches frames over 100 ms while it filled in;
--   worstMs   the worst frame.
-- Also prints the join's own lines first ([Cartopia] Load / Client start), when present.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")

local Places = require(RS.Shared.Places)
local SETTLE = tonumber(_G.WARP_SETTLE) or 20
local SPOTS = _G.WARP_SPOTS or { "meridian", "sundown", "mangokey", "highvale", "hub" }
local RADIUS = 400

local player = Players.LocalPlayer
-- On foot with Roblox's own walking camera, as after a real warp: the client builds round the
-- camera, and the town view's camera stays over your plot.
local TownCamera = require(player:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("TownCamera"))
if not TownCamera.isWalking() then
	TownCamera.setWalking(true, true)
	task.wait(2)
end
print("WARPFILL start", player:GetAttribute("StartInfo"), player:GetAttribute("LoadInfo"))

local function spotOf(id: string): Vector3?
	if id == "hub" then
		return Vector3.new(0, 3, 0)
	end
	local ok, s = pcall(Places.spot, id)
	if ok and s then
		return Vector3.new(s.x, s.y + 4, s.z)
	end
	for _, p in Places.LIST do
		if p.id == id then
			return Vector3.new(p.x, 60, p.z)
		end
	end
	return nil
end

-- Every part in the workspace, kept as they come and go (client-built scenery is often CanQuery
-- off, so a spatial query misses it). What a warp adds shows as this count settling again.
local live = 0
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") then
		live += 1
	end
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") then
		live += 1
	end
end)
workspace.DescendantRemoving:Connect(function(d)
	if d:IsA("BasePart") then
		live -= 1
	end
end)
local function count(_at: Vector3): number
	return live
end

for _, id in SPOTS do
	local at = spotOf(id)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (at and root) then
		print("WARPFILL skip", id)
		continue
	end
	local before = count(at)
	local t0 = os.clock()
	pcall(player.RequestStreamAroundAsync, player, at, 10)
	local streamS = os.clock() - t0
	char:PivotTo(CFrame.new(at))
	workspace.CurrentCamera.Focus = CFrame.new(at)
	local arrived = os.clock()
	local samples = {}
	local worst, hitches, frames = 0, 0, 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		worst = math.max(worst, dt)
		if dt > 0.1 then
			hitches += 1
		end
	end)
	while os.clock() - arrived < SETTLE do
		task.wait(0.25)
		table.insert(samples, { t = os.clock() - arrived, n = count(at) })
	end
	conn:Disconnect()
	-- Settling: the time the count last moved by more than 2% of the change since arriving.
	local final = samples[#samples].n
	local change = math.max(1, math.abs(final - before))
	local p50, p90 = nil, nil
	for _, s in samples do
		if not p50 and math.abs(s.n - before) >= change * 0.5 then
			p50 = s.t
		end
		if not p90 and math.abs(s.n - before) >= change * 0.9 then
			p90 = s.t
		end
	end
	print("WARPFILL " .. HttpService:JSONEncode({
		id = id,
		streamS = math.floor(streamS * 10) / 10,
		p50S = p50 and math.floor(p50 * 10) / 10,
		p90S = p90 and math.floor(p90 * 10) / 10,
		before = before,
		final = final,
		hitches = hitches,
		worstMs = math.floor(worst * 1000),
		fps = math.floor(frames / SETTLE),
		heapMb = math.floor(Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.LuaHeap)),
	}))
end
print("WARPFILL done")
