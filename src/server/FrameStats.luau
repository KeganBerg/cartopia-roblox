--!strict
-- Real frame rates from real players (Kegan, 2026-12-15: know where phones struggle instead of
-- guessing from part counts). Each client (client/FrameStats) sends one sample a minute: its average
-- frames a second and its slowest frames over that minute, with what device it is, where it is
-- (a place from shared/Places, the shared world, or its town) and its graphics setting. They go to
-- Roblox's own analytics as custom events, read in Creator Dashboard > Analytics > Custom:
--
--   "FPS"          value = average frames a second over the minute
--   "SlowFrameMs"  value = the 95th-percentile frame time, in milliseconds (what a stutter feels like)
--
-- both split by CustomField01 = device (phone / tablet / pc / console), CustomField02 = place, and
-- CustomField03 = graphics (auto, or 1-10 set by hand). Everything a client sends is checked and
-- clamped, and at most one sample a player is taken every 50 seconds.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local FrameSample = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameSample")) :: any

local FrameStats = {}

local EVERY = 50 -- seconds: at most one sample per player this often

local function field(n: number): string
	return (Enum.AnalyticsCustomFieldKeys :: any)[`CustomField0{n}`].Name
end

function FrameStats.start(remotes: Instance, placeIds: { string })
	local places: { [string]: boolean } = { world = true, town = true }
	for _, id in placeIds do
		places[id] = true
	end
	local event = Instance.new("RemoteEvent")
	event.Name = "FrameStats"
	event.Parent = remotes
	local last: { [number]: number } = {}
	event.OnServerEvent:Connect(function(player: Player, payload: any)
		local now = os.clock()
		if last[player.UserId] and now - last[player.UserId] < EVERY then
			return
		end
		local fps, slow, device, place, graphics = FrameSample.check(payload, places)
		if not fps then
			return
		end
		last[player.UserId] = now
		local fields = {
			[field(1)] = device,
			[field(2)] = place,
			[field(3)] = graphics,
		}
		pcall(function()
			AnalyticsService:LogCustomEvent(player, "FPS", fps, fields)
			AnalyticsService:LogCustomEvent(player, "SlowFrameMs", slow, fields)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
end

return FrameStats
