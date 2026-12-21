--!strict
-- Hollow Pines Funland's last riders' chest on the server (shared/ThemePark). With the power back
-- the Big Wheel turns (its angle from server time, the same on every screen) and the chest rides
-- in the gold car, whose door only opens at the top by the gangway (client/ThemePark). Opening it
-- here checks they have the power and are standing at the chest as the wheel is now, then marks
-- "park.chest" (the secret's last step needs it: shared/SideQuests).
--
--   ParkChest  RemoteEvent  client -> server: ()
--                           server -> client: (result) "open" | "far" | "power"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Park = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ThemePark")) :: any

local ParkChest = {}

ParkChest.KEY = "park.chest"

function ParkChest.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "ParkChest"
	event.Parent = remotes
	local last: { [number]: number } = {}

	event.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.5 then
			return
		end
		last[player.UserId] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local result: string
		if player:GetAttribute("ParkPower") ~= true then
			result = "power"
		else
			local p = root.Position
			-- (Feet: the root is about 3 over them.)
			if Park.atChest(p.X, p.Y - 3, p.Z, workspace:GetServerTimeNow()) then
				result = "open"
				if sideQuests then
					pcall(function()
						sideQuests:mark(player.UserId, ParkChest.KEY, 1)
					end)
				end
			else
				result = "far"
			end
		end
		event:FireClient(player, result)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
end

return ParkChest
