--!strict
-- Shipwreck Cove's items on the server (the cove is shared/Cove; client/Cove builds it and asks).
-- Each player takes the Brass Key (the crow's nest) and the three Saltwind Doubloons (the hold, the
-- cabin: needs the key, the grotto's Lantern Ledge), then sets the three in the vault's door in the
-- captain's log's order (Cove.ORDER: a wrong one drops all set so far back out);
-- the server checks they're really there and keeps what they hold:
--
--   Cove  RemoteEvent  client -> server: ("take", item id) | ("place", doubloon id) | ("unlock", "vault")
--                      server -> client: (action, id, result) for the sound and the words
--
-- The player's "Cove" attribute holds it ("have=key,d1;open=0", shared/Cove encode); "CoveKey"
-- turns true with the key, "CoveVault" once the door's open: the Side Quest's steps need them
-- (server/SideQuests flags), and the vault's chest finishes it. keep(player, text) is told the
-- state after every change (server/Prefs keeps it with their account and puts it back on join),
-- so leaving halfway doesn't lose what they'd found.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cove")) :: any

local Cove = {}

function Cove.start(remotes: Instance, keep: ((Player, string) -> ())?)
	local event = Instance.new("RemoteEvent")
	event.Name = "Cove"
	event.Parent = remotes
	local states: { [number]: any } = {}
	local last: { [number]: number } = {}

	local function show(player: Player, s: any)
		local text = Shared.encode(s)
		player:SetAttribute("Cove", text)
		if s.have.key then
			player:SetAttribute("CoveKey", true)
		end
		if s.open then
			player:SetAttribute("CoveVault", true)
		end
		if keep then
			pcall(keep, player, text)
		end
	end

	-- (Put back from server/Prefs on join: the flags follow the attribute.)
	local function watch(player: Player)
		local function sync()
			local s = Shared.decode(player:GetAttribute("Cove") :: string?)
			if s.have.key and player:GetAttribute("CoveKey") ~= true then
				player:SetAttribute("CoveKey", true)
			end
			if s.open and player:GetAttribute("CoveVault") ~= true then
				player:SetAttribute("CoveVault", true)
			end
		end
		player:GetAttributeChangedSignal("Cove"):Connect(sync)
		sync()
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if type(action) ~= "string" or type(id) ~= "string" or #id > 8 then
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
		if not Shared.inside(p.X, p.Y, p.Z) then
			return
		end
		local s = states[player.UserId]
		if not s then
			-- (Where they'd got to last time, if server/Prefs put it back.)
			s = Shared.decode(player:GetAttribute("Cove") :: string?)
			states[player.UserId] = s
		end
		-- (Feet: the spots are on what you stand on, the root about 3 over it.)
		local result: string
		if action == "take" and Shared.ITEMS[id] then
			result = Shared.take(s, id, p.X, p.Y - 3, p.Z)
		elseif action == "place" and Shared.ITEMS[id] then
			result = Shared.place(s, id, p.X, p.Y - 3, p.Z)
		elseif action == "unlock" and id == "vault" then
			-- (All three at once only opens it if they're set in order: one at a time now.)
			result = if s.open then "done" else "order"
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

return Cove
