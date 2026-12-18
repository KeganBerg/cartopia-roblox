--!strict
-- The Star Circle's radios and telescope on the server (shared/StarCircle; client/StarCircle draws
-- the dial and the sky and asks). The server checks the player is really at that radio or the
-- telescope, on that step of Strange Signals, and has it right, then marks the quest's state
-- (server/SideQuests mark: saved with their quests), which lets the step's spot move them on.
--
--   StarCircle  RemoteEvent  client -> server: ("tune", radio kind, frequency)
--                                              ("scope", bearing, height, zoom, { [sky slot] = sign id })
--                            server -> client: (action, radio kind or "", ok)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Star = require(Shared:WaitForChild("StarCircle")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any

local StarCircle = {}

-- The step (its index in Strange Signals) that needs a key, and the step itself.
local function stepFor(key: string): (number?, any)
	local q = Quests.byId.circle
	for i, s in q.steps do
		if s.needs == key then
			return i, s
		end
	end
	return nil, nil
end

function StarCircle.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "StarCircle"
	event.Parent = remotes
	local last: { [number]: number } = {}

	-- Whether the player stands at a step's spot and is on that step now.
	local function onStep(player: Player, key: string): boolean
		local i, s = stepFor(key)
		local p = sideQuests.progress[player.UserId]
		if not i or not s or not p or (p.circle or 0) ~= i then
			return false
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false
		end
		local pos = root.Position
		local r = Star.NEAR + 4
		return (pos.X - s.x) ^ 2 + (pos.Z - s.z) ^ 2 <= r * r
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, a: any, b: any, c: any, d: any)
		if type(action) ~= "string" then
			return
		end
		-- (A few a second at most.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.25 then
			return
		end
		last[player.UserId] = now
		if action == "tune" then
			if type(a) ~= "string" or not Star.radioByKind[a] or type(b) ~= "number" or b ~= b then
				return
			end
			local key = Star.tuneKey(a)
			local ok = onStep(player, key) and Star.tuned(a, b)
			if ok then
				sideQuests:mark(player.UserId, key, 1)
			end
			event:FireClient(player, "tune", a, ok)
		elseif action == "scope" then
			if type(a) ~= "number" or type(b) ~= "number" or type(c) ~= "number" or type(d) ~= "table" then
				return
			end
			local matches: { [number]: string } = {}
			for i = 1, #Star.SKY do
				local v = d[i]
				matches[i] = if type(v) == "string" then v else ""
			end
			local ok = onStep(player, Star.SCOPE_KEY) and clock.isNight() and Star.aimed(a, b, c) and Star.matched(matches)
			if ok then
				sideQuests:mark(player.UserId, Star.SCOPE_KEY, 1)
			end
			event:FireClient(player, "scope", "", ok)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
end

return StarCircle
