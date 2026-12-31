--!nocheck
-- The Breakaway's Studio check, on the player's screen (see breakawaybuild.py). A minute into Play it
-- runs through the lot by itself: the posters, a ditch and the broken bridge, a chase and a link in
-- each place, the last chase, the leap, the hold, the prize, and a stand-in catching it. It prints
--   BKSTAGE <name>   as each begins (match pictures to these)
--   BKLOG            once a second in a chase: its bar, how far behind, both speeds, frames a second
--   BKEND <name> ... how each went, and BKDONE at the end.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local B = require(Shared:WaitForChild("Breakaway"))
local QuestProps = require(Shared:WaitForChild("QuestProps"))
local CarFeel = require(Shared:WaitForChild("CarFeel"))
local CarDrive = require(Client:WaitForChild("CarDrive"))
local put = RS:WaitForChild("CkPut")
local ask = RS:WaitForChild("BkAsk")
local remotes = RS:WaitForChild("Cartopia")
local event = remotes:WaitForChild("Breakaway")

local pose, run, last = nil, nil, {}
remotes:WaitForChild("BreakawayPose").OnClientEvent:Connect(function(t, k, s, v, dir, mode, from)
	pose = { t = t, k = k, s = s, v = v, dir = dir, mode = mode, from = from }
end)
event.OnClientEvent:Connect(function(e)
	if e.op == "run" then
		run = e
	else
		last[e.op] = os.clock()
		if e.op ~= "held" then
			print("BK heard", e.op)
		end
	end
end)
local frames, fps, worst, began = 0, 0, 0, os.clock()
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	worst = math.max(worst, dt)
	if os.clock() - began >= 1 then
		fps, frames, began = frames, 0, os.clock()
	end
end)
local function rootNow()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

-- The autopilot: along its way after it, `keep` studs behind (or `pace` on its own, in its seat).
local pilot, feel, mine, speed = nil, CarFeel.new(), nil, 0
local stuckAt, stuckP = 0, Vector3.zero
RunService.Heartbeat:Connect(function(dt)
	local m, r = pilot, rootNow()
	if not m or not r or not pose then
		return
	end
	local w = B.way(m.k)
	local off, s = B.nearest(w, r.Position.X, r.Position.Z, mine, 260)
	mine = s
	local dir, want = pose.dir, m.pace
	if not want then
		local gap = (pose.s - s + w.len / 2) % w.len - w.len / 2
		dir = if gap < 0 then -1 else 1
		want = math.clamp(pose.v + (math.abs(gap) - m.keep) * 1.3, 0, 260)
	end
	speed += math.clamp(want - speed, -160 * dt, 90 * dt)
	local x, _, z = B.at(w, s + dir * math.max(16, speed * 0.35))
	local flat = Vector3.new(x - r.Position.X, 0, z - r.Position.Z)
	if flat.Magnitude > 1 then
		feel.speed = speed
		CarDrive.carriedAt(feel, flat.Unit)
	end
	m.off = off
	-- (Held up by something for 3 s: back on its way a little further on, and said so.)
	if (r.Position - stuckP).Magnitude > 12 or speed < 15 then
		stuckP, stuckAt = r.Position, os.clock()
	elseif os.clock() - stuckAt > 3 then
		local bx, by, bz, dx, dz = B.at(w, s + dir * 30)
		local at = Vector3.new(bx, by + 4, bz)
		CarDrive.place(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz) * dir))
		print(string.format("BK STUCK at %.0f %.0f, way %d s=%.0f", r.Position.X, r.Position.Z, m.k, s))
		stuckAt = os.clock()
	end
end)

-- A film camera: beside the Breakaway, or on a spot.
local view = nil
RunService:BindToRenderStep("BkCam", 5000, function()
	local v = view
	if not v then
		return
	end
	if v.beside then
		if not pose or pose.mode == "gone" then
			return
		end
		local w = B.way(pose.k)
		local x, y, z, dx, dz = B.at(w, pose.s + pose.v * pose.dir * (workspace:GetServerTimeNow() - pose.t))
		local f = Vector3.new(dx, 0, dz) * pose.dir
		local side = Vector3.new(-f.Z, 0, f.X)
		local at = Vector3.new(x, y + 3, z)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(at + f * v.beside[1] + side * v.beside[2] + Vector3.new(0, v.beside[3], 0), at)
	else
		workspace.CurrentCamera.CFrame = v.cf
	end
	workspace.CurrentCamera.Focus = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -20)
end)

local function stage(name)
	worst = 0
	print("BKSTAGE", name, string.format("%.0f", workspace.DistributedGameTime))
end
local function wait_(secs, done)
	local t = os.clock()
	while os.clock() - t < secs do
		if done and done() then
			return true
		end
		task.wait(0.1)
	end
	return false
end
local function log()
	local r = rootNow()
	print(string.format("BKLOG fuel=%s far=%s dry=%s me=%.0f it=%.0f off=%.0f y=%.0f mode=%s hold=%s fps=%d worst=%dms", if run then string.format("%.2f", run.fuel) else "-", if run then string.format("%.2f", run.far) else "-", tostring(run and run.dry), if r then r.AssemblyLinearVelocity.Magnitude else 0, if pose then pose.v else 0, if pilot then pilot.off or 0 else 0, if r then r.Position.Y else 0, if pose then pose.mode else "?", tostring(player:GetAttribute("Rental")), fps, worst * 1000))
	worst = 0
end
task.spawn(function()
	while true do
		task.wait(1)
		if pilot then
			log()
		end
	end
end)

-- Sat in a car `back` studs behind it, both on the way of place k at s.
local function startAt(k, s, back)
	pilot, run, mine, speed = nil, nil, nil, 40
	table.clear(last)
	local x, y, z, dx, dz = B.at(B.way(k), s - back)
	local at = Vector3.new(x, y + 5, z)
	put:InvokeServer(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)), true)
	wait_(12, function()
		return CarDrive.isActive()
	end)
	CarDrive.place(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
	wait_(4) -- (the ground and the roads come in)
	ask:InvokeServer("place", k, s)
	CarDrive.place(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
	wait_(1)
	stuckAt = os.clock()
	pilot = { k = k, keep = 48 }
end

local function chase(k, s, fuel, views)
	local name = B.PLACES[k].id
	startAt(k, s, 70)
	stage(`chase {name}`)
	wait_(8, function()
		return last.start ~= nil
	end)
	if fuel then
		ask:InvokeServer("fuel", fuel)
	end
	for _, v in views or {} do
		wait_(9)
		view = v
		wait_(5)
		view = nil
	end
	local ok = wait_(85, function()
		return last.link or last.dry or last.away
	end)
	local st = ask:InvokeServer("state")
	print(string.format("BKEND chase %s: %s link=%s dry=%s away=%s links=%d stand-in's=%d", name, if ok then "over" else "NOT OVER", tostring(last.link ~= nil), tostring(last.dry ~= nil), tostring(last.away ~= nil), st.links, st.theirs))
	if k < 5 or st.links == 4 then
		if not last.dry then
			print("BKEND link", name, ask:InvokeServer("link", k))
		end
	end
	return last.link or last.dry
end

local function look(name, cf)
	put:InvokeServer(CFrame.new(cf.Position + cf.LookVector * -6), false)
	view = { cf = cf }
	wait_(9)
	stage(name)
	wait_(5)
	view = nil
end

task.spawn(function()
	repeat
		task.wait(1)
	until rootNow() and player:GetAttribute("Breakaway")
	task.wait(45)
	local ok, err = xpcall(function()
		-- The posters, a ditch, the bridge.
		local n = 0
		for _, g in QuestProps.build("summer") do
			local base = CFrame.new(g.x, g.y, g.z) * CFrame.Angles(0, g.yaw, 0)
			local far = nil
			if string.find(g.id, "breakPoster") and n < 2 then
				n += 1
				far = Vector3.new(7, 8, 22)
			elseif g.id == "breakDitch:1" or g.id == "breakDitch:5" then
				far = Vector3.new(40, 16, 34)
			elseif string.find(g.id, "breakBridge") and not string.find(g.id, "2") then
				far = Vector3.new(80, 34, 60)
			end
			if far then
				look(`prop {g.id}`, CFrame.lookAt(base * far, base * Vector3.new(0, 5, 0)))
			end
		end
		-- A link in each place: a stand-in or two alongside in the first.
		ask:InvokeServer("stand-ins", 2)
		chase(1, 900, nil, { { beside = { 12, 26, 6 } } })
		wait_(7)
		ask:InvokeServer("stand-ins", 0)
		stage("another the same day")
		startAt(2, 600, 70)
		wait_(6)
		print("BKEND same day: start=", last.start ~= nil, "no=", last.no ~= nil)
		for i, c in { { 2, 1500, 20, { { beside = { -10, 30, 9 } } } }, { 3, 500, 5 }, { 4, 600, 25, { { beside = { 14, 26, 6 } } } }, { 5, 600, 15, { { beside = { -14, 34, 10 } } } } } do
			ask:InvokeServer("day")
			chase(c[1], c[2], c[3], c[4])
			wait_(7)
		end
		-- The last chase: dry, alongside, in, held, won.
		for try = 1, 3 do
			if chase(5, 700, 50) then
				stage("beside it")
				pilot.keep = 16
				wait_(5)
				last.hold = nil
				for _ = 1, 12 do
					event:FireServer("leap")
					if wait_(1.3, function()
						return last.hold
					end) then
						break
					end
				end
				stage("in its seat")
				mine = nil
				pilot = { k = 5, pace = 62 }
				wait_(26, function()
					return last.won or last.thrown
				end)
				print("BKEND hold: won=", last.won ~= nil, "thrown=", last.thrown ~= nil)
				if last.won then
					break
				end
			end
		end
		pilot = nil
		stage("the prize card")
		wait_(14)
		local st = ask:InvokeServer("state")
		print("BKEND prize: won=", st.won, "mode=", st.mode, "rental=", st.rental, "driving=", player:GetAttribute("Driving"), "aura=", player:GetAttribute("Aura"), "title=", player:GetAttribute("Title"))
		-- Someone else catches it.
		ask:InvokeServer("day")
		ask:InvokeServer("stand-ins", 1)
		ask:InvokeServer("all", 1)
		startAt(4, 600, 70)
		stage("a stand-in catches it")
		wait_(6)
		ask:InvokeServer("fuel", 59)
		wait_(4)
		print("BK stand-in's leap", ask:InvokeServer("theirs"))
		wait_(20, function()
			return last.off
		end)
		print("BKEND stand-in's catch: off=", last.off ~= nil, "mode=", ask:InvokeServer("state").mode)
		pilot = nil
		ask:InvokeServer("stand-ins", 0)
		stage("gone, then loose again")
		wait_(66, function()
			return pose and pose.mode ~= "gone" and ask:InvokeServer("state").mode ~= "gone"
		end)
		print("BKEND loose again: mode=", ask:InvokeServer("state").mode)
		stage("off to the next place")
		ask:InvokeServer("travel")
		view = { beside = { -16, 24, 8 } }
		wait_(1)
		view = nil
		wait_(4)
		print("BKEND travel: mode=", ask:InvokeServer("state").mode)
	end, debug.traceback)
	view, pilot = nil, nil
	print("BKDONE", ok, err or "")
end)
print("BK client ready")
