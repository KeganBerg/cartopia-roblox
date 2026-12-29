--!strict
-- Lap races on the real tracks against AI drivers (shared/LapRace; Kegan's pick, 2026-12-22).
-- server/Races starts one (the fuel, the rival, the field and the AI drivers' finishing times);
-- this puts the player in their car on the grid's back slot, holds them there for the countdown,
-- and times them round the track ten times a second from where their car is: every checkpoint in
-- order, lap after lap, to the line (shared/LapCount; server/LapPasses for a car it sees late). Their time goes back to Races, which places them among the
-- AI drivers and pays the race as before.
--
-- Remote (in ReplicatedStorage.Cartopia):
--   LapRace  RemoteEvent  server -> client: { op = "cp", n }            checkpoints passed so far
--                                           { op = "done", result }     the result card's race
--                                           { op = "back", cf, why, n } "cut" the track or "stuck" off it: put the car here (n checkpoints passed)
--                                           { op = "cancel", why }      called off, nothing paid
--                         client -> server: ("leave")                   LEAVE RACE
--                                           ("pass", i, at)             drove over checkpoint i at server time `at`

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LapRace = require(Shared:WaitForChild("LapRace")) :: any
local LapCount = require(Shared:WaitForChild("LapCount")) :: any
local LapPasses = require(script.Parent.LapPasses) :: any
local RacePasses = require(script.Parent.RacePasses) :: any

local LapRaces = {}

type Deps = {
	races: any,
	-- Puts the player in their car at cf (server/init placeInCar).
	place: (Player, CFrame) -> boolean,
	-- Sends the player's town to their screen after the race paid (server/init push).
	push: (Player) -> (),
}

type Run = {
	player: Player,
	spec: any,
	track: any,
	count: any, -- server/LapPasses' run
	goAt: number,
	limit: number,
}

function LapRaces.start(remotes: Instance, deps: Deps)
	local ev = Instance.new("RemoteEvent")
	ev.Name = "LapRace"
	ev.Parent = remotes

	local runs: { [number]: Run } = {}
	local api = {}

	function api.running(userId: number): boolean
		return runs[userId] ~= nil
	end

	local function stop(player: Player)
		runs[player.UserId] = nil
		player:SetAttribute("LapRace", nil)
	end

	local function cancel(player: Player, why: string)
		if not runs[player.UserId] then
			return
		end
		stop(player)
		pcall(deps.races.dropLap, deps.races, player.UserId)
		ev:FireClient(player, { op = "cancel", why = why })
	end

	local function finish(player: Player, run: Run, t: number)
		local myTime = t - run.goAt
		-- Quicker than the track can be driven: not a real run.
		if myTime < run.track.minLap * run.spec.laps * 0.9 then
			cancel(player, "That lap didn't count")
			return
		end
		stop(player)
		local ok, result = pcall(deps.races.finishLap, deps.races, player.UserId, myTime, run.count.bestLap)
		if not ok or type(result) ~= "table" then
			warn(`[Cartopia] {player.Name} lap race finish: {result}`)
			ev:FireClient(player, { op = "cancel", why = "Couldn't save the race: try again" })
			return
		end
		pcall(deps.push, player)
		ev:FireClient(player, { op = "done", result = result })
	end

	-- Starts the race Races.start answered (res.lap): puts the car on the grid and sets GO.
	-- false and why if the car couldn't get there (the race is dropped and its fuel given back).
	function api.begin(player: Player, res: any): (boolean, string?)
		local spec = res.lap
		local track = LapRace.track(spec.track)
		local g = track.grid[spec.me]
		local at = Vector3.new(g.x, track.y, g.z)
		if not deps.place(player, CFrame.lookAt(at, at + Vector3.new(g.dx, 0, g.dz))) then
			deps.races:dropLap(player.UserId, true)
			return false, "Couldn't get you to the track"
		end
		local now = workspace:GetServerTimeNow()
		spec.goAt = now + LapRace.COUNT
		local slowest = 0
		for _, plan in LapRace.plans(spec) do
			slowest = math.max(slowest, plan.finish)
		end
		runs[player.UserId] = {
			player = player,
			spec = spec,
			track = track,
			count = LapPasses.new(track, spec.laps, spec.goAt),
			goAt = spec.goAt,
			limit = slowest * LapRace.LIMIT,
		}
		player:SetAttribute("LapRace", spec.track)
		return true
	end

	ev.OnServerEvent:Connect(function(player: Player, op: any, i: any, at: any)
		if op == "pass" then
			local run = runs[player.UserId]
			if run then
				LapPasses.pass(run.count, i, at, workspace:GetServerTimeNow())
			end
		elseif op == "leave" then
			cancel(player, "Race left")
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if runs[player.UserId] then
			runs[player.UserId] = nil
			pcall(deps.races.dropLap, deps.races, player.UserId)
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
		for id, run in runs do
			local player = run.player
			if not player.Parent then
				runs[id] = nil
				continue
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or player:GetAttribute("Driving") ~= true then
				-- (Being put in the car can take a moment.)
				if now > run.goAt - LapRace.COUNT + 3 then
					cancel(player, "You got out of the car")
				end
				continue
			end
			-- (Over the line in time with its news still on the way: a moment more.)
			local wait = if LapPasses.pending(run.count, now) then RacePasses.WAIT else 0
			if now - run.goAt > run.limit + wait then
				cancel(player, "Out of time")
				continue
			end
			local p = root.Position
			local what, at = LapPasses.step(run.count, p.X, p.Y, p.Z, now)
			if what == "finish" then
				finish(player, run, at :: number)
			elseif what == "gone" then
				cancel(player, "You left the track")
			elseif what == "cp" then
				ev:FireClient(player, { op = "cp", n = run.count.next - 1 })
			elseif what == "cut" or what == "stuck" then
				local c = LapCount.backSpot(run.count, run.spec.me)
				LapPasses.sent(run.count, c.x, c.z, now)
				local at3 = Vector3.new(c.x, c.y or run.track.y, c.z)
				ev:FireClient(player, { op = "back", why = what, n = run.count.next - 1, cf = CFrame.lookAt(at3, at3 + Vector3.new(c.dx, 0, c.dz)) })
			end
		end
	end)

	return api
end

return LapRaces
