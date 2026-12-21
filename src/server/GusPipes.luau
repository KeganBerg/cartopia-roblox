--!strict
-- The Keeper's Pipes' pressure run on the server (shared/GusPipes; client/GusPipes shows the
-- wheels, the gauge and the jets, and asks). On the "gus" quest's run step, a player at a main's
-- wheel shuts it: in the chalkboard's order, all three within GusPipes.PRESSURE seconds of the
-- first. Out of turn, or too slow, and the pressure surges: every main springs open again. All
-- three in time marks the quest's state (server/SideQuests mark: saved with their quests), which
-- lets the next step's spot (the burst main's mouth) move the quest on.
--
--   GusPipes  RemoteEvent  client -> server: ("turn", main number)
--                          server -> client: ("shut", main) | ("surge", why: "wrong" | "late") | ("done")
--   Player attributes: GusShut "<main>,<main>" (shut so far, in turn), GusBlows (server time the
--   pressure blows, while a run is on).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pipes = require(Shared:WaitForChild("GusPipes")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Server = {}

function Server.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "GusPipes"
	event.Parent = remotes
	local q = Quests.byId.gus
	local step = 0
	for i, s in q.steps do
		if s.needs == Pipes.SHUT_KEY then
			step = i
		end
	end
	local runs: { [number]: any } = {}
	local last: { [number]: number } = {}

	local function show(player: Player, run: any)
		local list = {}
		for _, k in run.shut do
			table.insert(list, tostring(k))
		end
		player:SetAttribute("GusShut", table.concat(list, ","))
		player:SetAttribute("GusBlows", if run.t0 then run.t0 + Pipes.PRESSURE else nil)
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, k: any)
		if action ~= "turn" or type(k) ~= "number" or not Pipes.VALVES[k] then
			return
		end
		local uid = player.UserId
		local t = os.clock()
		if t - (last[uid] or 0) < 0.4 then
			return
		end
		last[uid] = t
		local p = sideQuests.progress[uid]
		local st = sideQuests.state[uid]
		if not p or not st or (p.gus or 0) ~= step or (st[Pipes.SHUT_KEY] or 0) >= 1 then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local w = Pipes.wheelAt(k)
		local r = Pipes.NEAR + 4
		if (root.Position - Vector3.new(w.x, w.y, w.z)).Magnitude > r then
			return
		end
		local run = runs[uid] or Pipes.newRun()
		runs[uid] = run
		local now = workspace:GetServerTimeNow()
		local late = Pipes.late(run, now)
		local what = Pipes.turn(run, k, now)
		show(player, run)
		if what == "shut" then
			event:FireClient(player, "shut", k)
		elseif what == "done" then
			runs[uid] = nil
			sideQuests:mark(uid, Pipes.SHUT_KEY, 1)
			player:SetAttribute("GusBlows", nil)
			event:FireClient(player, "done")
		elseif what == "surge" then
			event:FireClient(player, "surge", if late then "late" else "wrong")
		end
	end)

	-- The minute running out blows a run open (without waiting for the next turn).
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = workspace:GetServerTimeNow()
			for uid, run in runs do
				if Pipes.late(run, now) then
					runs[uid] = nil
					local player = Players:GetPlayerByUserId(uid)
					if player then
						show(player, Pipes.newRun())
						event:FireClient(player, "surge", "late")
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		runs[player.UserId] = nil
		last[player.UserId] = nil
	end)
end

return Server
