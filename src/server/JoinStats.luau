--!strict
-- How long real players wait to get in, by device (Kegan, 2026-12-26: the join "takes about 30
-- seconds"; a phone's real number can't be measured from Studio). Each player's loading screen
-- (ReplicatedFirst/Loading) sends its timings once per join; they're added to one DataStore entry
-- per device per day ("JoinStats_v1", key "phone:2026-12-26": count, sums per step, a histogram of
-- the whole wait). No names or ids are kept, and nothing touches a player's save. Read them with
-- tools/perf/joinstats.luau. Also logged to Roblox's analytics as the custom event "JoinSeconds"
-- (CustomField01 = device).

local Players = game:GetService("Players")
local AnalyticsService = game:GetService("AnalyticsService")
local DataStoreService = (require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore")) :: any)
local RunService = game:GetService("RunService")

local JoinSample = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("JoinSample")) :: any

local JoinStats = {}

JoinStats.STORE = "JoinStats_v1"

function JoinStats.start(remotes: Instance)
	local event = Instance.new("RemoteEvent")
	event.Name = "JoinStats"
	event.Parent = remotes
	local store: DataStore? = nil
	if not RunService:IsStudio() then
		local ok, s = pcall(DataStoreService.GetDataStore, DataStoreService, JoinStats.STORE)
		store = if ok then s else nil
	end
	local function keep(sample: any)
		local ds = store
		if ds then
			task.spawn(function()
				local ok, err = pcall(function()
					ds:UpdateAsync(JoinSample.key(sample.device, os.time()), function(old)
						return JoinSample.add(old, sample)
					end)
				end)
				if not ok then
					warn(`[Cartopia] a join time wasn't kept: {err}`)
				end
			end)
		end
	end
	local joined: { [Player]: number } = {}
	local sent: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	event.OnServerEvent:Connect(function(player: Player, payload: any)
		if sent[player] then
			return
		end
		sent[player] = true
		local sample = JoinSample.check(payload)
		if not sample then
			return
		end
		-- (The server's own steps are its own word, not the client's.)
		local own = JoinSample.server(player:GetAttribute("LoadInfo"))
		for _, k in { "save", "mods", "claim" } do
			sample.steps[k] = own[k]
		end
		pcall(function()
			AnalyticsService:LogCustomEvent(player, "JoinSeconds", sample.steps.total, {
				[(Enum.AnalyticsCustomFieldKeys :: any).CustomField01.Name] = sample.device,
			})
		end)
		keep(sample)
	end)
	-- A player who leaves before that is counted too (device "gone"), or the averages would only be
	-- of the players who waited.
	Players.PlayerAdded:Connect(function(player)
		joined[player] = os.clock()
	end)
	for _, player in Players:GetPlayers() do -- (a new server's first)
		joined[player] = joined[player] or os.clock()
	end
	Players.PlayerRemoving:Connect(function(player)
		local at = joined[player]
		joined[player] = nil
		if at and not sent[player] then
			keep({ device = "gone", steps = { total = math.clamp(os.clock() - at, 0.1, JoinSample.MAX) } })
		end
	end)
end

return JoinStats
