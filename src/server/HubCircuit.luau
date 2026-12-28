--!strict
-- The Hub Circuit on the server (shared/HubCircuit has the layout and builds it; server/HubEvents
-- runs its Grand Prix grid): taking players there. The Warp menu's travel button and a Grand
-- Prix's GO when they pick the Hub Circuit (client/GpPick) put them in their car on a free grid
-- slot (while the Grand Prix is on) or in the pit lane.
--
-- Free laps (Kegan, 2026-12-20: "like the Raceway"): anyone driving round gets a lap time each time
-- they cross the line, after every checkpoint in order (server/Raceway's Laps on this layout). The
-- best lap of all time per player goes on the Best Lap board on the garages' roof and the lap
-- record on the gantry (OrderedDataStore "HubCircuitLap_v1", ms). Score only: no money, gems or XP.
--
-- Remote (in ReplicatedStorage.Cartopia), the same events as the Raceway's (client/RacewayHud):
--   HubCircuit  RemoteEvent  client -> server: ("travel")  go to the pit lane
--                                              ("leave")   LEAVE RACE on free laps
--                            server -> client: { op = "arrive", grid }  just put there
--                                              { op = "start", at } / "lap" / "off"  free laps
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

-- place(player, cf): puts the player in their car at cf (init.server). busy(userId): in a time
-- trial, a Grand Prix or a licence test (no free lap timing then). Returns { grid, travel, folder }
-- for server/HubEvents.
function HubCircuit.start(remotes: Instance, world: Instance, place: Placer, busy: ((userId: number) -> boolean)?)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Raceway = require(script.Parent.Raceway) :: any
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
	-- Who pressed LEAVE RACE on free laps and is still on the track in their car.
	local resting: { [number]: boolean } = {}
	local laps = Raceway.laps(HC)
	local function arrive(player: Player, spot: Spot, grid: boolean): boolean
		local t = os.clock()
		if lastWarp[player.UserId] and t - lastWarp[player.UserId] < 3 then
			return false
		end
		lastWarp[player.UserId] = t
		local at = Vector3.new(spot.x, HC.TOP, spot.z)
		local ok = place(player, CFrame.lookAt(at, at + Vector3.new(spot.dx, 0, spot.dz)))
		if ok then
			resting[player.UserId] = nil
			Raceway.leave(laps, player.UserId)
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

	-- Free laps: the Raceway's lap timing on this layout, its own board.
	local folder = api.folder
	local record, board = Raceway.lapBoard(folder, "HubCircuitLap_v1", remote)
	remote.OnServerEvent:Connect(function(player: Player, op: any)
		if op == "travel" then
			api.travel(player)
		elseif op == "leave" then
			resting[player.UserId] = true
			Raceway.leave(laps, player.UserId)
			remote:FireClient(player, { op = "off" })
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastWarp[player.UserId] = nil
		resting[player.UserId] = nil
		Raceway.leave(laps, player.UserId)
	end)
	-- The board, every minute.
	task.spawn(function()
		while true do
			local ok, rows = pcall(board, os.clock())
			if ok and folder then
				Raceway.showBoard(folder, rows)
			end
			task.wait(60)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local driving = player:GetAttribute("Driving") == true
			if not root then
				Raceway.leave(laps, player.UserId)
				continue
			end
			local p = root.Position
			if resting[player.UserId] and (not driving or HC.nearest(p.X, p.Z) > Raceway.AWAY) then
				resting[player.UserId] = nil
			end
			local isBusy = (busy ~= nil and busy(player.UserId)) or resting[player.UserId] == true
			local events = Raceway.tick(laps, player.UserId, p.X, p.Z, driving, isBusy, now)
			for _, e in events do
				if e.op == "lap" then
					task.spawn(record, player, e.ms)
				else
					remote:FireClient(player, e)
				end
			end
		end
	end)
	return api
end

return HubCircuit
