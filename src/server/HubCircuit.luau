--!strict
-- The Hub Circuit on the server (shared/HubCircuit has the layout and builds it; server/HubEvents
-- runs its Grand Prix grid): taking players there. The Warp menu's travel button and a Grand
-- Prix's GO when they pick the Hub Circuit (client/GpPick) put them in their car on a free grid
-- slot (while the Grand Prix is on) or in the pit lane.
--
-- Remote (in ReplicatedStorage.Cartopia):
--   HubCircuit  RemoteEvent  client -> server: ("travel")  go to the pit lane
--                            server -> client: { op = "arrive", grid }  just put there
-- The pure part (freeSlot, freeArrive) runs in the tests.

local Shared = if (getfenv(1) :: any).game then (game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local HC = (if Shared then require(Shared:WaitForChild("HubCircuit")) else (require :: any)("../shared/HubCircuit")) :: any

local HubCircuit = {}

type Spot = { x: number, z: number, dx: number, dz: number }

-- The first spot in `list` with no car within `gap` studs (taken: where the cars are), or nil.
local function firstFree(list: { Spot }, taken: { Vector3 }, gap: number): Spot?
	for _, g in list do
		local free = true
		for _, p in taken do
			if (p.X - g.x) ^ 2 + (p.Z - g.z) ^ 2 < gap * gap then
				free = false
				break
			end
		end
		if free then
			return g
		end
	end
	return nil
end

-- A free grid slot for a car coming to the Grand Prix; nil when all twelve are full.
function HubCircuit.freeSlot(taken: { Vector3 }): Spot?
	return firstFree(HC.GRID, taken, 8)
end

-- A free spot in the pit lane for a car arriving any time (the first when they're all taken).
function HubCircuit.freeArrive(taken: { Vector3 }): Spot
	return firstFree(HC.ARRIVE, taken, 14) or HC.ARRIVE[1]
end

type Placer = (player: Player, cf: CFrame) -> boolean

-- place(player, cf): puts the player in their car at cf (init.server). Returns { grid, travel,
-- folder } for server/HubEvents.
function HubCircuit.start(remotes: Instance, world: Instance, place: Placer)
	local Players = game:GetService("Players")
	local remote = Instance.new("RemoteEvent")
	remote.Name = "HubCircuit"
	remote.Parent = remotes

	local function cars(except: Player?): { Vector3 }
		local out = {}
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and p ~= except then
				table.insert(out, root.Position)
			end
		end
		return out
	end
	local lastWarp: { [number]: number } = {}
	local function arrive(player: Player, spot: Spot, grid: boolean): boolean
		local t = os.clock()
		if lastWarp[player.UserId] and t - lastWarp[player.UserId] < 3 then
			return false
		end
		lastWarp[player.UserId] = t
		local at = Vector3.new(spot.x, HC.TOP, spot.z)
		local ok = place(player, CFrame.lookAt(at, at + Vector3.new(spot.dx, 0, spot.dz)))
		if ok then
			remote:FireClient(player, { op = "arrive", grid = grid })
		end
		return ok
	end
	local api = {}
	function api.travel(player: Player): boolean
		return arrive(player, HubCircuit.freeArrive(cars(player)), false)
	end
	function api.grid(player: Player): boolean
		local slot = HubCircuit.freeSlot(cars(player))
		if not slot then
			return api.travel(player)
		end
		return arrive(player, slot, true)
	end
	api.folder = world:FindFirstChild("HubCircuit", true)
	remote.OnServerEvent:Connect(function(player: Player, op: any)
		if op == "travel" then
			api.travel(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastWarp[player.UserId] = nil
	end)
	return api
end

return HubCircuit
