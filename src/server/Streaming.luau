--!strict
-- How the world streams to each player, beyond Workspace's radii (default.project.json):
-- frustum streaming on Automatic, so when a player drives fast (or zooms the camera, or looks far
-- from their character) Roblox also streams in what lies ahead in their view, past the usual
-- radius, and the road ahead is built before they reach it.

local Players = game:GetService("Players")

local Streaming = {}

local function setUp(player: Player)
	pcall(function()
		(player :: any).FrustumStreaming = (Enum :: any).FrustumStreamingMode.Automatic
	end)
end

function Streaming.start()
	Players.PlayerAdded:Connect(setUp)
	for _, p in Players:GetPlayers() do
		setUp(p)
	end
end

return Streaming
