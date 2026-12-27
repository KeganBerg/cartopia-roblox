--!nocheck
-- Velora 1955's Studio check, on the player's screen (see pasttour.server.luau). Set these on the
-- player:
--   PtCam   "a,b,y a,b,y" in the town's own numbers : look from the first to the second; "" gives the
--           camera back
--   PtHear  "id id ..." : measures those recordings, silently (mean and loudest loudness of three
--           stretches each, and the rms shared/PlaceSounds wants)
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local player = game:GetService("Players").LocalPlayer
local Past = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Past"))

player:GetAttributeChangedSignal("PtGo"):Connect(function()
	if player:GetAttribute("PtGo") then
		_G.P55Go()
	end
end)

local cam = nil
player:GetAttributeChangedSignal("PtCam"):Connect(function()
	local t = {}
	for n in string.gmatch(player:GetAttribute("PtCam") or "", "-?[%d%.]+") do
		table.insert(t, tonumber(n))
	end
	if #t ~= 6 then
		cam = nil
		return
	end
	local ax, az = Past.toWorld(t[1], t[2])
	local bx, bz = Past.toWorld(t[4], t[5])
	cam = CFrame.lookAt(Vector3.new(ax, Past.Y + t[3], az), Vector3.new(bx, Past.Y + t[6], bz))
end)
RunService:BindToRenderStep("PtCam", 5000, function()
	if cam then
		workspace.CurrentCamera.CFrame = cam
	end
end)

-- (Through a group turned right down: PlaybackLoudness is read before it.)
local quiet = Instance.new("SoundGroup")
quiet.Name = "PtQuiet"
quiet.Volume = 0
quiet.Parent = SoundService
player:GetAttributeChangedSignal("PtHear"):Connect(function()
	for id in string.gmatch(player:GetAttribute("PtHear") or "", "%d+") do
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s.Volume = 1
		s.SoundGroup = quiet
		s.Parent = SoundService
		local t0 = os.clock()
		while not s.IsLoaded and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		local sum, n, top = 0, 0, 0
		s:Play()
		for k = 1, 3 do
			s.TimePosition = s.TimeLength * k / 4
			local from = os.clock()
			while os.clock() - from < 4 do
				task.wait(0.05)
				if os.clock() - from > 0.3 then
					sum += s.PlaybackLoudness
					n += 1
					top = math.max(top, s.PlaybackLoudness)
				end
			end
		end
		local mean = sum / math.max(1, n)
		print(string.format("PTHEAR %s loaded=%s %.0fs mean %.0f top %.0f rms %.1f", id, tostring(s.IsLoaded), s.TimeLength, mean, top, 20 * math.log10(math.max(mean, 0.01)) - 59))
		s:Destroy()
	end
	print("PTHEAR done")
end)
print("PTOUR client ready")
