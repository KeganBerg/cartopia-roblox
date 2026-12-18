--!strict
-- Where everyone is, for the world map's pings (client/Popups/Warp: friends and other drivers on
-- the map). Far players' characters aren't streamed to a client, so the server says where each one
-- is: attribute MapAt = Vector2 (world x, z), rounded to 10 studs, every 2 seconds; nil when they
-- have no character.
local MapPings = {}

function MapPings.start(players: Players)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in players:GetPlayers() do
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local want: Vector2? = nil
				if root then
					local at = root.Position
					want = Vector2.new(math.floor(at.X / 10 + 0.5) * 10, math.floor(at.Z / 10 + 0.5) * 10)
				end
				if player:GetAttribute("MapAt") ~= want then
					player:SetAttribute("MapAt", want)
				end
			end
		end
	end)
end

return MapPings
