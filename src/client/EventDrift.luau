--!strict
-- Tells the server how long you've drifted (client/CarDrive.drifting), every 10 seconds, for the
-- Storm Surge event's "Drift for # seconds" (server/Events; the server holds it to real time).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarDrive = require(script.Parent.CarDrive) :: any

local EventDrift = {}

EventDrift.EVERY = 10

function EventDrift.start()
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("Cartopia"):WaitForChild("EventDrift", 60)
		if not remote then
			return
		end
		local held, since = 0, 0
		RunService.Heartbeat:Connect(function(dt: number)
			if CarDrive.drifting() then
				held += dt
			end
			since += dt
			if since >= EventDrift.EVERY then
				since = 0
				if held >= 1 then
					local secs = math.floor(held)
					held -= secs;
					(remote :: RemoteEvent):FireServer(secs)
				end
			end
		end)
	end)
end

return EventDrift
