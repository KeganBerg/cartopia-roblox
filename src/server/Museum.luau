--!strict
-- The Midnight Museum's plates on the server (shared/Museum; client/Museum draws them and asks).
-- In the heist wing's plates hall, on the secret's plates step, a player stepping on a plate
-- presses it. The server keeps how many they've pressed in the pieces' order (Museum.ORDER): the
-- right one lights, a wrong one puts them all out (the client sends them back to the hall's start,
-- caught); all five marks the quest's state (server/SideQuests mark: saved with their quests),
-- which lets the step finish and opens the vault's door.
--
--   Museum  RemoteEvent  client -> server: ("press", plate index)
--                        server -> client: ("lit", how many pressed) or ("wrong")
--   Player attribute MuseumPlates: how many pressed (5 once done; nil when none)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Museum = require(Shared:WaitForChild("Museum")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Server = {}

function Server.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "Museum"
	event.Parent = remotes
	-- (The plates' step: the one that needs them pressed.)
	local q = Quests.byId.museum
	local step = 0
	for i, s in q.steps do
		if s.needs == Museum.PLATES_KEY then
			step = i
		end
	end
	local pressed: { [number]: number } = {}
	local last: { [number]: number } = {}

	event.OnServerEvent:Connect(function(player: Player, action: any, plate: any)
		if action ~= "press" or type(plate) ~= "number" or plate ~= plate then
			return
		end
		local uid = player.UserId
		local t = os.clock()
		if t - (last[uid] or 0) < 0.25 then
			return
		end
		last[uid] = t
		local p = sideQuests.progress[uid]
		local st = sideQuests.state[uid]
		-- (On the plates' step, and not done already.)
		if not p or not st or (p.museum or 0) ~= step or (st[Museum.PLATES_KEY] or 0) > 0 then
			return
		end
		local k = math.floor(plate)
		local spot = Museum.PLATES[k]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not spot or not root then
			return
		end
		-- (Standing on it: within its rim, at the floor.)
		local a, l = Museum.toBlock(root.Position.X, root.Position.Z)
		local r = Museum.PLATE_R + 2.5
		if (a - spot.a) ^ 2 + (l - spot.l) ^ 2 > r * r or math.abs(root.Position.Y - Museum.worldY(Museum.P)) > 8 then
			return
		end
		local n = pressed[uid] or 0
		local what = Museum.decide(n, k)
		if what == "lit" then
			n += 1
			pressed[uid] = n
			player:SetAttribute("MuseumPlates", n)
			event:FireClient(player, "lit", n)
			if n >= #Museum.ORDER then
				sideQuests:mark(uid, Museum.PLATES_KEY, 1)
			end
		elseif what == "wrong" then
			pressed[uid] = 0
			player:SetAttribute("MuseumPlates", nil)
			event:FireClient(player, "wrong")
		end
	end)

	-- Back in (or rejoined) after the plates were done: they stay lit.
	local function show(player: Player)
		task.spawn(function()
			for _ = 1, 30 do
				local st = sideQuests.state[player.UserId]
				if st then
					if (st[Museum.PLATES_KEY] or 0) > 0 then
						player:SetAttribute("MuseumPlates", #Museum.ORDER)
					end
					return
				end
				task.wait(2)
			end
		end)
	end
	Players.PlayerAdded:Connect(show)
	for _, player in Players:GetPlayers() do
		show(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		pressed[player.UserId] = nil
		last[player.UserId] = nil
	end)
end

return Server
