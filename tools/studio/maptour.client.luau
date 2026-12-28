--!nocheck
-- The maps' Studio check, on the player's screen (see maptour.server.luau). Set on the player,
-- from the CLIENT or the server (the same again? nil first):
--   MpTour    true, or words ("secret:" for the secrets alone) : warps to every place they can go
--             whose id holds those words, one after another, as the map's buttons do. A line each:
--             MPT ok|BAD <id> off=<studs from where it should be> fall=<speed down> under=<the ground>
--   MpGo      an id ("hub", "place:meridian", "secret:sewer", "friend") : one of them
--   MpHints   true : prints every circle and badge the maps hold now and the warp each card offers
--   MpGuide   a hint's id ("cata1") : GUIDE ME to it, as its card's button does ("" stops). MPLOG says how
--             much of the way is left
--   MpMap     "main" | "desert" | "snow" | "island" : opens that map ("" shuts it)
-- and MPLOG prints every two seconds where they are, how their quests stand and the frame rate.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Places = require(Shared:WaitForChild("Places"))
local Hints = require(Shared:WaitForChild("MapHints"))
local Quests = require(Shared:WaitForChild("SideQuests"))
local Client = script.Parent:WaitForChild("Client")
local Popups = Client:WaitForChild("Popups")
local Warp = require(Popups:WaitForChild("Warp"))
local ClueCard = require(Popups:WaitForChild("ClueCard"))

local GuideMe = require(Client:WaitForChild("GuideMe"))
local CityGps = require(Client:WaitForChild("CityGps"))

local function on(name, f)
	player:GetAttributeChangedSignal(name):Connect(function()
		local v = player:GetAttribute(name)
		if v ~= nil then
			player:SetAttribute(name, nil)
			task.spawn(function()
				print("MP", name, v, pcall(f, v))
			end)
		end
	end)
end
local function rootOf()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

-- Warps there and says how it landed.
local function try(stop)
	local from = rootOf() and rootOf().Position or Vector3.zero
	local t0 = os.clock()
	while not Warp.go(stop.to, stop.name) and os.clock() - t0 < 10 do
		task.wait(0.5)
	end
	local function off()
		local r = rootOf()
		return if r and stop.x then Vector2.new(r.Position.X - stop.x, r.Position.Z - stop.z).Magnitude else math.huge
	end
	local sent = os.clock()
	while os.clock() - sent < 8 and off() > 60 do
		task.wait(0.1)
	end
	local took = os.clock() - sent
	task.wait(3.2)
	local r = rootOf()
	if not r then
		print("MPT BAD", stop.to, "no body")
		return
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = { player.Character }
	p.RespectCanCollide = true
	local ground = workspace:Raycast(r.Position, Vector3.new(0, -30, 0), p)
	-- (Solid things over the head within a car's height, and right in front.)
	local above = workspace:Raycast(r.Position, Vector3.new(0, 6, 0), p)
	local ahead = workspace:Raycast(r.Position + Vector3.new(0, 1, 0), r.CFrame.LookVector * 12, p)
	local fall = -r.AssemblyLinearVelocity.Y
	local fine = off() < 40 and math.abs(fall) < 4 and ground ~= nil and above == nil
	print(string.format(
		"MPT %s %s off=%.0f took=%.1fs fall=%.1f y=%.1f under=%s@%.1f above=%s ahead=%s driving=%s moved=%.0f",
		if fine then "ok" else "BAD",
		stop.to,
		off(),
		took,
		fall,
		r.Position.Y,
		if ground then ground.Instance.Name else "NOTHING",
		if ground then ground.Distance else -1,
		if above then above.Instance:GetFullName() else "-",
		if ahead then `{ahead.Instance.Name}@{math.floor(ahead.Distance)}` else "-",
		tostring(player:GetAttribute("Driving")),
		(r.Position - from).Magnitude
	))
end

on("MpTour", function(v)
	local n = 0
	for _, s in Hints.stops(Places, Warp.found) do
		if v == true or string.find(s.to, tostring(v), 1, true) then
			n += 1
			try(s)
		end
	end
	print("MPT done", n)
end)
on("MpGo", function(v)
	if v == "friend" then
		for _, o in Players:GetPlayers() do
			if o ~= player then
				local at = o.Character and o.Character:GetPivot().Position or Vector3.zero
				try({ to = `friend:{o.UserId}`, name = o.Name, x = at.X, z = at.Z })
			end
		end
		return
	end
	for _, s in Hints.stops(Places, function() return true end) do
		if s.to == v then
			try(s)
			return
		end
	end
	try({ to = v, name = v })
end)
on("MpHints", function()
	local progress = Quests.decode(player:GetAttribute("SideQuests"))
	local r = rootOf()
	local me = r and Vector2.new(r.Position.X, r.Position.Z)
	local list = Hints.quests(progress)
	for _, h in Hints.clues(progress, function(name) return player:GetAttribute(name) end) do
		table.insert(list, h)
	end
	for _, h in list do
		local o = ClueCard.offer(h, Warp.found, me)
		print("MPH", h.id, h.region, string.format("%.0f,%.0f r=%s", h.x, h.z, tostring(h.r)), h.name, "|", h.text, "|", o.to or o.note)
	end
	print("MPH done", #list)
end)
on("MpGuide", function(v)
	GuideMe.stop()
	for _, h in Warp.hints() do
		if h.id == v then
			GuideMe.go(h)
			print("MPG", v, #CityGps.remaining(), "points")
		end
	end
end)
on("MpMap", function(v)
	local up = player.PlayerGui:FindFirstChild("WorldMap", true)
	if up then
		Warp.map()
	end
	if v ~= "" then
		Warp.map({ region = v, zoom = 1 })
	end
end)

local frames, worst, since = 0, 0, os.clock()
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	worst = math.max(worst, dt)
	local gone = os.clock() - since
	local r = rootOf()
	if gone < 2 or not r then
		return
	end
	local p = r.Position
	local rest, left = CityGps.remaining(), 0
	for k = 2, #rest do
		left += math.sqrt((rest[k][1] - rest[k - 1][1]) ^ 2 + (rest[k][2] - rest[k - 1][2]) ^ 2)
	end
	print(string.format("MPLOG guide=%s left=%.0f at %.0f,%.0f,%.0f driving=%s quests=%s map=%s fps=%.0f worst=%.0fms", tostring(GuideMe.id()), left, p.X, p.Y, p.Z, tostring(player:GetAttribute("Driving")), tostring(player:GetAttribute("SideQuests")), tostring(player.PlayerGui:FindFirstChild("WorldMap", true) ~= nil), frames / gone, worst * 1000))
	frames, worst, since = 0, 0, os.clock()
end)
print("MP client ready")
