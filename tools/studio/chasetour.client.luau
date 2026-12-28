--!nocheck
-- The police chases' Studio check, on the player's screen (see chasebuild.py). Set on the player:
--   CkRun  "car"    sat in a car, 1 star, until busted
--          "foot"   stood on foot, 1 star, until busted
--          "sprint" caught on foot to half a bar, then sprints off
--          "away"   caught in the car to half a bar, then drives off round the blocks until lost
--          "hide"   3 stars, drives a little, then into a car park until lost
--          "five"   5 stars, drives round the blocks for 45 s
--          "tour"   a sightseer: four minutes round the blocks through the real traffic, through
--                   red lights, bumping whatever's in the way; CKEND says if stars ever came
--          "quick"  1 star with the patrols wherever they are, driving on: when the first car's there
--          "crimes" three wrecks no police could see (no stars), three they do (1 star), then a
--                   police car rammed hard (1 star at once)
--          "stop"   ends whatever's running
--   CkCam  true     looks at the nearest officer from the front (false: the game's own camera)
-- It prints CKLOG twice a second (stars, bars, each police car and officer) and CKEND with how it went.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Police = require(Client:WaitForChild("Police"))
local CarDrive = require(Client:WaitForChild("CarDrive"))
local GetIn = require(Client:WaitForChild("GetIn"))
local CarFeel = require(Shared:WaitForChild("CarFeel"))
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local Metro = require(Shared:WaitForChild("Metro"))
local put = RS:WaitForChild("CkPut")
local d = CityStreets.MERIDIAN

local function world(lx, lz, y)
	local x, z = CityStreets.toWorld(d, lx, lz)
	return Vector3.new(x, d.y + (y or 4), z)
end
local function rootNow()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end
local run = 0 -- the run under way (a new one stops the last)
local moving = nil -- { to, speed }: where the autopilot's heading
local feel = CarFeel.new()
RunService.Heartbeat:Connect(function()
	local m, r = moving, rootNow()
	if not m or not r then
		return
	end
	local flat = Vector3.new(m.to.X - r.Position.X, 0, m.to.Z - r.Position.Z)
	if flat.Magnitude < 1 then
		return
	end
	if m.car then
		feel.speed = m.speed
		CarDrive.carriedAt(feel, flat.Unit)
	else
		player.Character.Humanoid:MoveTo(m.to)
	end
end)
RunService:BindToRenderStep("CkCam", 5000, function()
	if player:GetAttribute("CkCam") ~= true then
		return
	end
	local r = rootNow()
	for _, c in Police._cops do
		local o = c.officer
		if o and r then
			local f = Vector3.new(math.sin(o.a), 0, math.cos(o.a))
			local s = Vector3.new(f.Z, 0, -f.X)
			local at = Vector3.new(o.x, o.y + 3, o.z)
			workspace.CurrentCamera.CFrame = CFrame.lookAt(at + f * 11 + s * 9 + Vector3.new(0, 3, 0), at)
			return
		end
	end
end)

local function log(t)
	local s, r = Police.state(), rootNow()
	local out = {}
	for _, c in Police._cops do
		local o = c.officer
		table.insert(out, string.format("[%.0f v%.0f%s%s]", math.sqrt((c.x - r.Position.X) ^ 2 + (c.z - r.Position.Z) ^ 2), c.speed, if c.seen then " sees" else "", if o then string.format(" OFFICER %.1f %s feet%+.1f stuck%.1f", math.sqrt((o.x - r.Position.X) ^ 2 + (o.z - r.Position.Z) ^ 2), if o.back then "back" else "after", o.y - d.y, o.stuck) else ""))
	end
	print(string.format("CKLOG %.1f stars=%d bust=%.2f losing=%.2f hiding=%.2f v=%.0f driving=%s %s", t, s.stars, s.bust, s.losing, s.hiding, r.AssemblyLinearVelocity.Magnitude, tostring(player:GetAttribute("Driving")), table.concat(out, " ")))
end

-- The car park, and the crossing nearest it.
local park, pi, pj = nil, 9, 5
do
	local best = math.huge
	for _, g in Metro.garages() do
		local x, z = Metro.toWorld(g[1], g[2])
		local lx, lz = CityStreets.toLocal(d, x, z)
		for i = 3, #d.xs - 3 do
			for j = 3, #d.zs - 3 do
				local dist = math.abs(d.xs[i] - lx) + math.abs(d.zs[j] - lz)
				if dist < best then
					best, park, pi, pj = dist, Vector3.new(x, d.y + 5, z), i, j
				end
			end
		end
	end
end

-- What the player hit, as the police hear of it.
local hits = { n = 0, counted = 0, list = {} }
require(Client:WaitForChild("Wanted")).listen(function(kind, _, speed)
	hits.n += 1
	local bad = require(Shared:WaitForChild("Chase")).crime(kind, speed)
	hits.counted += if bad > 0 then 1 else 0
	if #hits.list < 60 then
		table.insert(hits.list, string.format("%s %.0f%s", kind, speed, if bad > 0 then "!" else ""))
	end
end)
-- Stuck in a queue for 4 s: round it, as anyone would (slid along the way it's going).
local lastAt, lastMoved = Vector3.zero, 0
local function unjam()
	local m, r = moving, rootNow()
	if not m or not m.car or not r then
		return
	end
	if (r.Position - lastAt).Magnitude > 12 then
		lastAt, lastMoved = r.Position, os.clock()
	elseif os.clock() - lastMoved > 4 then
		local flat = Vector3.new(m.to.X - r.Position.X, 0, m.to.Z - r.Position.Z)
		local from, by = player.Character:GetPivot(), flat.Unit * math.min(flat.Magnitude, 60)
		moving = nil
		for i = 1, 20 do
			CarDrive.place(from + by * (i / 20))
			task.wait(1 / 30)
		end
		moving = m
		lastMoved = os.clock()
		print("CK went round a queue")
	end
end
local TOUR = { { 0, 1 }, { 1, 1 }, { 1, 2 }, { 2, 2 }, { 2, 3 }, { 3, 3 }, { 3, 2 }, { 3, 1 }, { 2, 1 }, { 2, 0 }, { 1, 0 }, { 0, 0 } }
local function tour(me, secs, speed)
	hits.n, hits.counted = 0, 0
	table.clear(hits.list)
	local k, t0, most, there, first = 1, os.clock(), 0, nil, nil
	while me == run and os.clock() - t0 < secs do
		local r = rootNow()
		local w = TOUR[(k - 1) % #TOUR + 1]
		local to = world(d.xs[math.clamp(pi + w[1], 1, #d.xs)], d.zs[math.clamp(pj + w[2], 1, #d.zs)])
		if (Vector3.new(to.X, 0, to.Z) - Vector3.new(r.Position.X, 0, r.Position.Z)).Magnitude < 12 then
			k += 1
		else
			moving = { to = to, speed = speed, car = true }
			unjam()
		end
		most = math.max(most, Police.state().stars)
		local near = math.huge
		for _, c in Police._cops do
			near = math.min(near, math.sqrt((c.x - r.Position.X) ^ 2 + (c.z - r.Position.Z) ^ 2))
		end
		first = first or near
		if near < 70 and not there then
			there = os.clock() - t0
		end
		task.wait(0.05)
	end
	moving = nil
	print(string.format("CKEND drive of %.0f s at %d: most stars %d, %d knocks (%d counted), first police car %.0f studs off, beside the player at %s", os.clock() - t0, speed, most, hits.n, hits.counted, first or -1, if there then string.format("%.1f s", there) else "never"))
	print("CKHITS " .. table.concat(hits.list, ", "))
end

local WAY = { { 0, 1 }, { 1, 1 }, { 1, 2 }, { 2, 2 }, { 2, 1 }, { 1, 1 }, { 1, 0 }, { 0, 0 } }
local function begin(kind)
	run += 1
	local me = run
	moving = nil
	GetIn.speedScale = 1
	if Police.state().stars > 0 then
		Police._setStars(0)
	end
	Police.state().result = nil
	if kind == "stop" then
		return
	end
	local car = kind ~= "foot" and kind ~= "sprint"
	local start = world(d.xs[pi], (d.zs[pj] + d.zs[pj + 1]) / 2)
	local up = world(d.xs[pi], d.zs[pj + 1])
	print("CK", kind, "put", put:InvokeServer(CFrame.lookAt(start, Vector3.new(up.X, start.Y, up.Z)), car))
	task.wait(4)
	local t0 = os.clock()
	while #Police._cops == 0 and os.clock() - t0 < 10 do
		task.wait(0.2)
	end
	if kind == "tour" then
		tour(me, 240, 75)
		return
	elseif kind == "quick" then
		Police._setStars(1)
		task.wait()
		tour(me, 15, 45)
		return
	end
	if kind == "crimes" then
		local r = rootNow()
		-- (Every police car held where the test wants it, a frame at a time.)
		local function wrecks(name, dz, times, what, speed)
			Police._setStars(0)
			local fx = 0
			for _ = 1, times do
				for _, c in Police._cops do
					c.x, c.z = CityStreets.toWorld(d, d.xs[pi] + (if dz then 0 else d.xs[1] - d.xs[pi]), if dz then (d.zs[pj] + d.zs[pj + 1]) / 2 - dz else d.zs[1])
					c.a = math.atan2(r.Position.X - c.x, r.Position.Z - c.z)
				end
				Police._crime(what, r.Position, speed)
				task.wait(3.2)
				fx = math.max(fx, Police.state().stars)
			end
			print(string.format("CKEND %s: stars %d (%d police cars about)", name, fx, #Police._cops))
		end
		wrecks("3 wrecks nobody saw", nil, 3, "ram", 90)
		wrecks("3 small knocks police saw", 90, 3, "ram", 35)
		wrecks("3 wrecks police saw", 90, 3, "ram", 90)
		Police._setStars(0)
		wrecks("police car rammed hard", 90, 1, "cop", 60)
		Police._setStars(0)
		return
	end
	local c = Police._cops[1]
	if c then
		c.x, c.z = CityStreets.toWorld(d, d.xs[pi], (d.zs[pj] + d.zs[pj + 1]) / 2 - 90)
	else
		print("CK no patrol car: is a chase allowed here?", Police.allowedHere())
	end
	local stars = if kind == "five" then 5 elseif kind == "hide" then 3 else 1
	Police._setStars(1)
	t0 = os.clock()
	if stars > 1 then
		task.spawn(function()
			for n = 2, stars do
				task.wait(2.7)
				if me == run then
					Police._setStars(n)
				end
			end
		end)
	end
	local k, going, tucked, peak, nextLog = 1, kind == "five" or kind == "hide", false, 0, 0
	while me == run do
		local s, t = Police.state(), os.clock() - t0
		peak = math.max(peak, s.bust)
		if t >= nextLog then
			nextLog = t + 0.5
			log(t)
		end
		if s.stars == 0 or t > (if kind == "five" then 45 else 120) then
			print(string.format("CKEND %s: %s after %.1f s, highest bust bar %.0f%%", kind, if s.stars > 0 then "time up" elseif s.bust == 0 and peak > 0.9 then "BUSTED" else "ESCAPED (or stopped)", t, peak * 100))
			break
		end
		if (kind == "sprint" or kind == "away") and s.bust > 0.5 then
			going = true
		end
		if kind == "hide" and t > 9 and not tucked then
			-- (Slid in from here over a second: a jump would be a warp, which ends a chase.)
			tucked, going, moving = true, false, nil
			local from = player.Character:GetPivot().Position
			for i = 1, 30 do
				CarDrive.place(CFrame.new(from:Lerp(park, i / 30)))
				task.wait(1 / 30)
			end
			print("CK in the car park")
		end
		if going then
			local w = WAY[(k - 1) % #WAY + 1]
			local to = world(d.xs[pi + w[1]], d.zs[pj + w[2]])
			local r = rootNow()
			if (Vector3.new(to.X, 0, to.Z) - Vector3.new(r.Position.X, 0, r.Position.Z)).Magnitude < 12 then
				k += 1
			else
				if kind == "sprint" then
					GetIn.speedScale = 26 / 16
					GetIn.applySpeed()
				end
				moving = { to = to, speed = 95, car = car }
				unjam()
			end
		end
		task.wait(0.05)
	end
	moving = nil
	GetIn.speedScale = 1
end
player:GetAttributeChangedSignal("CkRun"):Connect(function()
	local v = player:GetAttribute("CkRun")
	if type(v) == "string" and v ~= "" then
		player:SetAttribute("CkRun", nil)
		task.spawn(begin, v)
	end
end)
print("CK client ready")
