--!strict
-- The Founder's Key's vault on the server (shared/CityKey; client/Popups/CityKey draws its dials
-- and asks). The server checks the player is at the hatch by Highvale Square's fountain, on that
-- step of the City Key's chain, and has the four numbers right, then marks the quest's state
-- (server/SideQuests mark: saved with their quests), which lets the step's spot finish the secret.
--
--   CityKey  RemoteEvent  client -> server: ("open", { four dial numbers })
--                         server -> client: ("open", ok, jammed seconds left?)
--
-- A wrong code at the hatch jams it for Key.JAM seconds (Kegan's "real challenge" pick,
-- 2026-12-21): no trying every number.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Key = require(Shared:WaitForChild("CityKey")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local CityKey = {}

function CityKey.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "CityKey"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local jammed: { [number]: number } = {}
	local q = Quests.byId.cityKey
	local step, spot = 0, nil
	for i, s in q.steps do
		if s.needs == Key.VAULT_KEY then
			step, spot = i, s
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, code: any)
		if action ~= "open" or type(code) ~= "table" or not spot then
			return
		end
		-- (A few a second at most: no guessing the dials by brute force.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.6 then
			return
		end
		last[player.UserId] = now
		local p = sideQuests.progress[player.UserId]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local here = false
		if root and p and (p.cityKey or 0) == step then
			local pos = root.Position
			local r = Key.NEAR + 4
			here = (pos.X - spot.x) ^ 2 + (pos.Z - spot.z) ^ 2 <= r * r
		end
		local digits = {}
		for i = 1, #Key.DIALS do
			digits[i] = if type(code[i]) == "number" then math.floor(code[i]) else -1
		end
		local left = (jammed[player.UserId] or 0) - now
		if here and left > 0 then
			event:FireClient(player, "open", false, math.ceil(left))
			return
		end
		local ok = here and Key.opens(digits)
		if ok then
			sideQuests:mark(player.UserId, Key.VAULT_KEY, 1)
		elseif here then
			jammed[player.UserId] = now + Key.JAM
			event:FireClient(player, "open", false, Key.JAM)
			return
		end
		event:FireClient(player, "open", ok)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
	-- (jammed is kept by user id, so leaving and rejoining this server doesn't clear a jam.)
end

return CityKey
