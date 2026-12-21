--!strict
-- Sal's safe on the Skyframe's Floor 12, on the server (shared/Skyframe; client/Popups/SkySafe
-- draws its three dials and asks). The server checks the player is at the safe, on the step that
-- needs it open (the hoist switch's), and has the code right (Sal's boxed numbers on Floors 4, 8
-- and 12), then marks the quest's state (server/SideQuests mark: saved with their quests), which
-- lets the switch's spot move the quest on, and sets SkySafe (this visit: the door shows open).
--
--   SkySafe  RemoteEvent  client -> server: ("open", { three dial numbers })
--                         server -> client: ("open", ok, jammed seconds left?)
--
-- A wrong code jams the dials for Sky.JAM seconds (Kegan's "real challenge" pick, 2026-12-21).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sky = require(Shared:WaitForChild("Skyframe")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Server = {}

function Server.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "SkySafe"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local jammed: { [number]: number } = {}
	local step = 0
	for i, s in Quests.byId.skyframe.steps do
		if s.needs == Sky.SAFE_KEY then
			step = i
		end
	end
	local S = Sky.SAFE
	local sx, sy, sz = Sky.at(S.a, S.y, S.l + S.d / 2)

	event.OnServerEvent:Connect(function(player: Player, action: any, code: any)
		if action ~= "open" or type(code) ~= "table" or step == 0 then
			return
		end
		local uid = player.UserId
		local now = os.clock()
		if now - (last[uid] or 0) < 0.6 then
			return
		end
		last[uid] = now
		local p = sideQuests.progress[uid]
		local st = sideQuests.state[uid]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local here = false
		if root and p and st and (p.skyframe or 0) == step then
			local pos = root.Position
			local r = Sky.SAFE_NEAR + 4
			here = (pos - Vector3.new(sx, sy + 2.5, sz)).Magnitude <= r
		end
		if not here then
			event:FireClient(player, "open", false)
			return
		end
		-- (Opened before, on an earlier visit: it opens again without the code.)
		if (st[Sky.SAFE_KEY] or 0) >= 1 then
			player:SetAttribute("SkySafe", true)
			event:FireClient(player, "open", true)
			return
		end
		local left = (jammed[uid] or 0) - now
		if left > 0 then
			event:FireClient(player, "open", false, math.ceil(left))
			return
		end
		local digits = {}
		for i = 1, #Sky.CODE do
			digits[i] = if type(code[i]) == "number" then math.floor(code[i]) else -1
		end
		if Sky.opens(digits) then
			sideQuests:mark(uid, Sky.SAFE_KEY, 1)
			player:SetAttribute("SkySafe", true)
			event:FireClient(player, "open", true)
		else
			jammed[uid] = now + Sky.JAM
			event:FireClient(player, "open", false, Sky.JAM)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
	-- (jammed is kept by user id, so leaving and rejoining this server doesn't clear a jam.)
end

return Server
