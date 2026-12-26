--!strict
-- The Build Wall's turntables at Sparkplug Customs turn their cars slowly (server/BuildVotes puts
-- each car under an anchor with the "Spin" attribute). Turned here on each screen, only while the
-- camera is near, about once a frame at a gentle pace.

local RunService = game:GetService("RunService")

local BuildWall = {}

local RATE = math.rad(14) -- degrees a second
local NEAR = 220 -- studs from the camera

function BuildWall.start()
	local folder = workspace:WaitForChild("BuildShow", 120)
	if not folder then
		return
	end
	local turn = 0
	RunService.Heartbeat:Connect(function(dt: number)
		turn = (turn + RATE * math.min(dt, 0.1)) % (2 * math.pi)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		for _, anchor in folder:GetChildren() do
			if anchor:IsA("BasePart") and anchor:GetAttribute("Spin") == true then
				local car = anchor:FindFirstChildOfClass("Model")
				if car and (anchor.Position - cam.CFrame.Position).Magnitude < NEAR then
					car:PivotTo(anchor.CFrame * CFrame.Angles(0, turn, 0))
				end
			end
		end
	end)
end

return BuildWall
