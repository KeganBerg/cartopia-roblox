--!strict
-- Lap races on the real tracks against AI drivers (shared/LapRace; Kegan's pick, 2026-12-22).
-- server/Races starts one (the fuel, the rival, the field and the AI drivers' finishing times);
-- this puts the player in their car on the grid's back slot, holds them there for the countdown,
-- and times them round the track ten times a second from where their car is: every checkpoint in
-- order, lap after lap, to the line. Their time goes back to Races, which places them among the
-- AI drivers and pays the race as before.
--
-- Remote (in ReplicatedStorage.Cartopia):
--   LapRace  RemoteEvent  server -> client: { op = "cp", n }            checkpoints passed so far
--                                           { op = "done", result }     the result card's race
--                                           { op = "cancel", why }      called off, nothing paid
--                         client -> server: ("leave")                   LEAVE RACE

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LapRace = require(Shared:WaitForChild("LapRace")) :: any
local TrialRoutes = require(Shared:WaitForChild("TrialRoutes")) :: any

local LapRaces = {}

LapRaces.JUMP = 400 -- studs in one look: a warp, not driving
LapRaces.AWAY = 200 -- studs off the track's middle: gone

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
	points: { any },
	next: number,
	goAt: number,
	limit: number,
	x: number?,
	z: number?,
	at: number?,
	per: number, -- checkpoints a lap
	lapAt: number, -- when the lap under way began (server time)
	bestLap: number?,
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
		local last = t - run.lapAt
		local bestLap = if run.bestLap then math.min(run.bestLap, last) else last
		local ok, result = pcall(deps.races.finishLap, deps.races, player.UserId, myTime, bestLap)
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
			points = track.checkpoints(spec.laps),
			next = 1,
			goAt = spec.goAt,
			per = #track.checkpoints(1),
			lapAt = spec.goAt,
			limit = slowest * LapRace.LIMIT,
		}
		player:SetAttribute("LapRace", spec.track)
		return true
	end

	ev.OnServerEvent:Connect(function(player: Player, op: any)
		if op == "leave" then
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
			local p = root.Position
			local x, z = p.X, p.Z
			if now < run.goAt then
				run.x, run.z, run.at = x, z, now
				continue
			end
			if now - run.goAt > run.limit then
				cancel(player, "Out of time")
				continue
			end
			local d = run.track.nearest(x, z)
			if d > LapRaces.AWAY then
				cancel(player, "You left the track")
				continue
			end
			local px, pz, pt = run.x or x, run.z or z, run.at or now
			run.x, run.z, run.at = x, z, now
			if (x - px) ^ 2 + (z - pz) ^ 2 > LapRaces.JUMP ^ 2 then
				cancel(player, "You left the track")
				continue
			end
			local before = run.next
			local done = false
			while run.next <= #run.points do
				local c = run.points[run.next]
				if not TrialRoutes.passed(px, pz, x, z, c.x, c.z, run.track.radius) then
					break
				end
				if run.next == #run.points then
					-- Over the line for the last time: the moment it was passed along this look's move.
					local vx, vz = x - px, z - pz
					local len2 = vx * vx + vz * vz
					local f = if len2 > 1e-9 then math.clamp(((c.x - px) * vx + (c.z - pz) * vz) / len2, 0, 1) else 1
					finish(player, run, math.max(run.goAt, pt) + (now - math.max(run.goAt, pt)) * f)
					done = true
					break
				end
				if run.next % run.per == 0 then
					-- Over the line: a lap done (timed from the last time over it, or GO).
					local vx, vz = x - px, z - pz
					local len2 = vx * vx + vz * vz
					local f = if len2 > 1e-9 then math.clamp(((c.x - px) * vx + (c.z - pz) * vz) / len2, 0, 1) else 1
					local lt = math.max(run.goAt, pt) + (now - math.max(run.goAt, pt)) * f
					local lap = lt - run.lapAt
					run.bestLap = if run.bestLap then math.min(run.bestLap, lap) else lap
					run.lapAt = lt
				end
				run.next += 1
			end
			if not done and run.next ~= before then
				ev:FireClient(player, { op = "cp", n = run.next - 1 })
			end
		end
	end)

	return api
end

return LapRaces
