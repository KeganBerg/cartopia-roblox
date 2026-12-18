--!strict
-- Frostfall Cavern's crystal puzzle on the server (the cave is shared/IceCave; client/IceCave
-- builds it and asks). Each player finds the four Frost Crystals and lights the lake's pedestals in
-- the order the vault's ice wall shows; the server checks they're really there and keeps their
-- progress for this visit to the server:
--
--   IceCave  RemoteEvent  client -> server: ("take", crystal id) | ("place", crystal id)
--                         server -> client: (action, id, result) for the sound and the words
--
-- The player's "IceCave" attribute holds what they've got ("have=c,v;lit=c;open=0", shared/IceCave
-- encode); "IceVault" turns true once their wall is broken, which lets the chest finish the secret
-- Side Quest (server/SideQuests: the step needs it). The quest pays once; after that the vault
-- stays open for them (client/IceCave reads the quest's progress). keep(player, text) is told the
-- state after every change (server/Prefs keeps it with their account and puts it back in the
-- attribute on join), so leaving before the chest doesn't lose what they'd done.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cave = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IceCave")) :: any

local IceCave = {}

function IceCave.start(remotes: Instance, keep: ((Player, string) -> ())?)
	local event = Instance.new("RemoteEvent")
	event.Name = "IceCave"
	event.Parent = remotes
	local states: { [number]: any } = {}
	local last: { [number]: number } = {}

	local function show(player: Player, s: any)
		local text = Cave.encode(s)
		player:SetAttribute("IceCave", text)
		if s.open then
			player:SetAttribute("IceVault", true)
		end
		if keep then
			pcall(keep, player, text)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if type(action) ~= "string" or type(id) ~= "string" or not Cave.COLOURS[id] then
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
		if not Cave.inside(p.X, p.Y, p.Z) then
			return
		end
		local s = states[player.UserId]
		if not s then
			-- (Where they'd got to last time, if server/Prefs put it back.)
			s = Cave.decode(player:GetAttribute("IceCave") :: string?)
			states[player.UserId] = s
		end
		-- (Feet: the spots are on the floor, the root about 3 over it.)
		local result: string
		if action == "take" then
			result = Cave.take(s, id, p.X, p.Y - 3, p.Z)
		elseif action == "place" then
			result = Cave.place(s, id, p.X, p.Y - 3, p.Z)
		else
			return
		end
		show(player, s)
		event:FireClient(player, action, id, result)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		states[player.UserId] = nil
		last[player.UserId] = nil
	end)
end

return IceCave
