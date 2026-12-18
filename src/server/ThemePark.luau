--!strict
-- Hollow Pines Funland's Golden Tickets on the server (the park is shared/ThemePark; client/
-- ThemePark builds it and asks). Each player finds the three Golden Tickets (the Thunder Pine's
-- summit, Laughing Jack's mirror maze, the carousel's roof) and feeds them to Madame Zara's fortune
-- machine on the midway, which brings the power back; the server checks they're really there:
--
--   ThemePark  RemoteEvent  client -> server: ("take", ticket id) | ("feed")
--                           server -> client: (action, id, result) for the sound and the words
--
-- The player's "ThemePark" attribute holds what they've got ("t=c,f;p=0", shared/ThemePark
-- encode); "ParkPower" turns true once Zara has the tickets, which lets the Big Wheel's chest
-- finish the secret Side Quest (server/SideQuests: the steps need it). keep(player, text) is told
-- the state after every change (server/Prefs keeps it with their account and puts it back on
-- join), so leaving before the wheel doesn't lose the tickets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Park = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ThemePark")) :: any

local ThemePark = {}

function ThemePark.start(remotes: Instance, keep: ((Player, string) -> ())?)
	local event = Instance.new("RemoteEvent")
	event.Name = "ThemePark"
	event.Parent = remotes
	local states: { [number]: any } = {}
	local last: { [number]: number } = {}

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if type(action) ~= "string" then
			return
		end
		if action == "take" and (type(id) ~= "string" or not Park.TICKETS[id]) then
			return
		end
		-- (A few a second at most.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.2 then
			return
		end
		last[player.UserId] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local p = root.Position
		if not Park.inside(p.X, p.Z, 4) then
			return
		end
		local s = states[player.UserId]
		if not s then
			-- (Where they'd got to last time, if server/Prefs put it back.)
			s = Park.decode(player:GetAttribute("ThemePark") :: string?)
			states[player.UserId] = s
		end
		-- (Feet: the spots are on the floor, the root about 3 over it.)
		local result: string
		if action == "take" then
			result = Park.take(s, id, p.X, p.Y - 3, p.Z)
		elseif action == "feed" then
			result = Park.feed(s, p.X, p.Y - 3, p.Z)
		else
			return
		end
		local text = Park.encode(s)
		player:SetAttribute("ThemePark", text)
		if s.power then
			player:SetAttribute("ParkPower", true)
		end
		if keep then
			pcall(keep, player, text)
		end
		event:FireClient(player, action, if type(id) == "string" then id else "", result)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		states[player.UserId] = nil
		last[player.UserId] = nil
	end)
end

return ThemePark
