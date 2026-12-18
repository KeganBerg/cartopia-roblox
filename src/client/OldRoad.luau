--!strict
-- The Old Meridian Road's secret on this player's screen: the gold "SECRET FOUND!" title the first
-- time they drive (or walk) into the Hollow Peak Tunnel each visit (client/PlaceBanner). The road,
-- the tunnel and their dressing are built by the server (server/Landscape, shared/OldRoad); the
-- server marks the tunnel found (server/Prefs.watchFound, shared/Places.entered), which puts it in
-- the Warp menu's secrets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Places = require(Shared:WaitForChild("Places")) :: any

local OldRoad = {}

function OldRoad.start()
	local player = Players.LocalPlayer
	local banner: any = nil
	local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
	if placeBanner then
		pcall(function()
			banner = require(placeBanner :: any)
		end)
	end
	local secret: any = nil
	for _, s in Places.SECRETS do
		if s.id == "tunnel" then
			secret = s
		end
	end
	local greeted = false
	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		if wait > 0 or greeted then
			return
		end
		wait = 0.4
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local p = root.Position
		if Places.inTunnel(p.X, p.Y - 3, p.Z) then
			greeted = true
			if banner and secret then
				pcall(banner.show, secret.name, secret.sub, secret.icon, true)
			end
		end
	end)
end

return OldRoad
