--!nocheck
-- The street furniture's Studio check (client/Knocks), on the player's screen (see knockbuild.py). Set
-- on the player:
--   KnRun  "cart"   drives the kerb's row through a street vendor's stall
--          "row"    drives the kerb's row for a block and a half, through all that stands on it
--          "road"   drives down the middle of the same street, through the real traffic
--          "back"   far off and home again: checks everything stands as it did
--          "stop"   ends whatever's running
-- It prints KNLOG three times a second (speed, what's down) and KNEND with how it went.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Knocks = require(Client:WaitForChild("Knocks"))
local Police = require(Client:WaitForChild("Police"))
local CarDrive = require(Client:WaitForChild("CarDrive"))
local CarFeel = require(Shared:WaitForChild("CarFeel"))
local Metro = require(Shared:WaitForChild("Metro"))
local put = RS:WaitForChild("CkPut")

local TOP = 60
local function rootNow()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end
-- A stall on a block's +v or -v side (a street running along u), its middle in the city's frame.
local cart = nil
for _, s in Metro.spots("winter") do
	local su, sv = Metro.toCity(s.x, s.z)
	for _, p in s.pieces do
		if not cart and p.knock and string.match(p.knock, "^cart|[^,]+,[^,]+,[12],") and math.abs(p.u) < 90 then
			cart = { u = su + p.u, v = sv + p.v, id = p.knock }
		end
	end
end
print("KN client ready, stall", cart and cart.id)

local run = 0
local was = {} -- part -> where it stood
local seen = {}
local function note()
	for id, d in Knocks._downs do
		if not seen[id] then
			seen[id] = true
		end
		for _, p in d.pieces do
			for i, q in p.parts do
				was[q] = was[q] or { cf = p.at[i], solid = p.solid[i], parent = q.Parent }
			end
		end
	end
end
local function count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function drive(me, u0, u1, v)
	table.clear(seen)
	local x0, z0 = Metro.toWorld(u0, v)
	local x1, z1 = Metro.toWorld(u1, v)
	local from, to = Vector3.new(x0, Metro.Y + 4, z0), Vector3.new(x1, Metro.Y + 4, z1)
	print("KN put", put:InvokeServer(CFrame.lookAt(from, to), true))
	task.wait(5)
	local feel = CarFeel.new()
	local speed, t0, nextLog, slowest, frames = 0, os.clock(), 0, math.huge, 0
	while me == run and os.clock() - t0 < 25 do
		local dt = RunService.Heartbeat:Wait()
		frames += 1
		local r = rootNow()
		if not r then
			break
		end
		local left = Vector3.new(to.X - r.Position.X, 0, to.Z - r.Position.Z)
		if left.Magnitude < 15 or left:Dot(to - from) < 0 then
			break
		end
		-- (Foot down: what a hit costs shows in the car's real speed, picked up again from there.)
		local now = Vector3.new(r.AssemblyLinearVelocity.X, 0, r.AssemblyLinearVelocity.Z).Magnitude
		speed = math.min(TOP, math.min(speed, now + 6) + 30 * dt)
		feel.speed = speed
		CarDrive.carriedAt(feel, left.Unit)
		note()
		local t = os.clock() - t0
		if t > 3 then
			slowest = math.min(slowest, now)
		end
		if t > nextLog then
			nextLog = t + 0.33
			local list = {}
			for id, d in Knocks._downs do
				table.insert(list, `{id} {d.state} y{string.format("%.1f", d.pos.Y - Metro.Y)}`)
			end
			print(string.format("KNLOG %.1f v=%.0f left=%.0f | %s", t, now, left.Magnitude, table.concat(list, "; ")))
		end
	end
	local t = os.clock() - t0
	print(string.format("KNEND %.0f studs in %.1f s, slowest %.0f, %d things knocked over, %.0f fps, stars %d", (to - from).Magnitude, t, slowest, count(seen), frames / t, Police.state().stars))
end

local function begin(kind)
	run += 1
	local me = run
	if kind == "stop" or not cart then
		return
	end
	local mid = cart.v
	-- (The street's middle is 20 studs out from the row: the near lane's 14.)
	local side = if string.match(cart.id, "^cart|[^,]+,[^,]+,1,") then -1 else 1
	if kind == "cart" then
		drive(me, cart.u - 130, cart.u + 60, mid)
	elseif kind == "row" then
		drive(me, cart.u - 300, cart.u + 300, mid)
	elseif kind == "road" then
		drive(me, cart.u - 700, cart.u + 700, mid + side * 14)
	elseif kind == "back" then
		local x, z = Metro.toWorld(cart.u + 1100, mid + side * 14)
		put:InvokeServer(CFrame.new(x, Metro.Y + 4, z), true)
		task.wait(4)
		print("KN far off, still down:", count(Knocks._downs))
		x, z = Metro.toWorld(cart.u - 40, mid + side * 14)
		put:InvokeServer(CFrame.new(x, Metro.Y + 4, z), true)
		task.wait(8)
		local ok, off, gone = 0, 0, 0
		for q, w in was do
			if not q:IsDescendantOf(workspace) then
				gone += 1 -- (cleared away with its block and built afresh)
			elseif (q.Position - w.cf.Position).Magnitude > 0.05 or q.CanCollide ~= w.solid or q.LocalTransparencyModifier > 0.01 then
				off += 1
				print("KN not back:", q:GetFullName(), (q.Position - w.cf.Position).Magnitude, q.CanCollide, w.solid, q.LocalTransparencyModifier)
			else
				ok += 1
			end
		end
		print(`KNEND back: {ok} parts as they were, {gone} built afresh, {off} not back`)
	end
end
player:GetAttributeChangedSignal("KnRun"):Connect(function()
	local v = player:GetAttribute("KnRun")
	if type(v) == "string" and v ~= "" then
		player:SetAttribute("KnRun", nil)
		task.spawn(begin, v)
	end
end)
