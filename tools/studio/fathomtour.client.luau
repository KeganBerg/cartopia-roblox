--!nocheck
-- Fathom's Studio check, on the player's screen (see fathomtour.server.luau). Set on the player:
--   FtAt    "a,b,yaw" (yaw in degrees: 0 looks north up Lantern Street, -90 east, 90 west) : there,
--           car and all
--   FtCam   "a,y,b a,y,b" in the town's numbers : look from the first to the second; "" gives the
--           camera back
--   FtAir   seconds : that much left in the tank
--   FtDrive "speed a,b a,b ..." : drives itself through those spots (the town's numbers) and stops;
--           "escape" : up the old tunnel, round what's in the way; "" lets go of the wheel
-- and FTLOG prints every two seconds where they are, how fast, and what's left in the tank.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Fathom = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fathom"))

local function numbers(s)
	local t = {}
	for n in string.gmatch(tostring(s or ""), "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
player:GetAttributeChangedSignal("FtAt"):Connect(function()
	local t = numbers(player:GetAttribute("FtAt"))
	if #t < 2 then
		return
	end
	local x, z = Fathom.toWorld(t[1], t[2])
	local cf = CFrame.new(x, Fathom.Y + 4, z) * CFrame.Angles(0, math.rad(t[3] or -90), 0)
	player.Character:PivotTo(cf)
	if player:GetAttribute("Driving") then
		_G.FtClient.drive.place(cf)
	end
end)
player:GetAttributeChangedSignal("FtAir"):Connect(function()
	local n = tonumber(player:GetAttribute("FtAir"))
	if n then
		_G.FtClient.client.spend(_G.FtClient.client.air() - n)
	end
end)
local cam = nil
player:GetAttributeChangedSignal("FtCam"):Connect(function()
	local t = numbers(player:GetAttribute("FtCam"))
	cam = #t == 6 and CFrame.lookAt(Vector3.new(Fathom.X + t[1], Fathom.Y + t[2], Fathom.Z + t[3]), Vector3.new(Fathom.X + t[4], Fathom.Y + t[5], Fathom.Z + t[6])) or nil
end)
RunService:BindToRenderStep("FtCam", 5000, function()
	if cam then
		workspace.CurrentCamera.CFrame = cam
	end
end)
-- The wheel, held for whoever's testing (fathombuild has CarDrive read FtMove).
local Escape = require(game:GetService("ReplicatedStorage").Shared.FathomEscape)
local job, along = nil, 0
player:GetAttributeChangedSignal("FtDrive"):Connect(function()
	local v = tostring(player:GetAttribute("FtDrive") or "")
	_G.FtMove = nil
	if v == "" then
		job = nil
	elseif v == "escape" then
		job, along = { escape = true }, 0
	else
		local t = numbers(v)
		job = { speed = table.remove(t, 1), t = t }
	end
end)
RunService.Heartbeat:Connect(function()
	local c = player.Character
	if not job or not c or not _G.FtClient then
		return
	end
	local cf = c:GetPivot()
	local a, b = Fathom.toTown(cf.X, cf.Z)
	local speed = _G.FtClient.drive.speed()
	local ta, tb, want
	if job.escape then
		local s = Escape.where(a, b, if along > 0 then along else nil)
		along = s
		local u = 0
		for _, q in Escape.BLOCKS do
			if s > q.s - 75 and s < q.s + 10 then
				u = -q.side * 6.5
				break
			end
		end
		local x, _, z = Escape.beside(math.min(s + 24 + speed * 0.25, Escape.LENGTH), u)
		ta, tb, want = x, z, 200
	else
		ta, tb, want = job.t[1], job.t[2], job.speed
		if not ta then
			_G.FtMove = Vector3.new(0, 0, if speed > 1 then 1 else 0)
			if speed <= 1 then
				job, _G.FtMove = nil, nil
				print("FT there", math.floor(a), math.floor(b))
			end
			return
		end
		if (a - ta) ^ 2 + (b - tb) ^ 2 < 36 then
			table.remove(job.t, 1)
			table.remove(job.t, 1)
			return
		end
	end
	local look = cf.LookVector
	local da, db = ta - a, tb - b
	local d = math.max(0.01, math.sqrt(da * da + db * db))
	local cross, dot = (look.X * db - look.Z * da) / d, (look.X * da + look.Z * db) / d
	local turn = math.atan2(cross, dot)
	_G.FtMove = Vector3.new(math.clamp(turn * 2.4, -1, 1), 0, if speed < want * (if math.abs(turn) > 0.9 then 0.4 else 1) then -1 elseif speed > want + 2 then 0.4 else 0)
end)
local frames, since = 0, os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	local dt = os.clock() - since
	local c = player.Character
	if dt < 2 or not c or not _G.FtClient then
		return
	end
	local p = c:GetPivot().Position
	local a, b = Fathom.toTown(p.X, p.Z)
	print(string.format("FTLOG town %.0f,%.1f,%.0f in=%s driving=%s speed=%.0f air=%.0f gravity=%.0f fps=%.0f", a, p.Y - Fathom.Y, b, tostring(player:GetAttribute("InFathom")), tostring(player:GetAttribute("Driving")), _G.FtClient.drive.speed(), _G.FtClient.client.air(), workspace.Gravity, frames / dt))
	frames, since = 0, os.clock()
end)
print("FT client ready")
