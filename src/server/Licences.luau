--!strict
-- Racing licence tests at the Cartopia Raceway (shared/Licences has the six tests and the
-- judging; Kegan's pick, 2026-12-15). The Race menu's licence card asks to take one: the server
-- checks the licence before it is held, puts the player in their car a few studs before the
-- test's start on the track, and judges the run ten times a second from the car's position,
-- speed and slide. A pass is kept in the town (s.stats.licence) and opens that campaign chapter.
--
-- Remotes (in ReplicatedStorage.Cartopia):
--   Licence     RemoteFunction  client -> server: ("take", n) -> ok, why | ("quit") -> true
--   LicenceRun  RemoteEvent     server -> client:
--                 "start" { n, par, spot }               in place: drive over the start
--                 "go"    { }                            the clock runs
--                 "tick"  { t, along, drifted, stop }    the live readout (5 a second)
--                 "done"  { n, pass, time, par, why, chapter }

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local L = require(Shared:WaitForChild("Licences")) :: any
local R = require(Shared:WaitForChild("Raceway")) :: any
local Ev = require(Shared:WaitForChild("HubEvents")) :: any

local Licences = {}

type Deps = {
	towns: any,
	data: any,
	store: any,
	-- Puts the player in their car at cf (server/init placeInCar).
	place: (Player, CFrame) -> boolean,
	-- In a time trial or the Grand Prix: no test then.
	busy: (number) -> boolean,
}

-- Where the car waits: this far before the start, on the racing line, a lane over when that's
-- taken. Track space.
local BACK = 26
local function spotFor(test: any, taken: { Vector3 }): CFrame
	local x, z, dx, dz = R.at(test.from - BACK)
	-- Right of the way cars go is (-dz, dx).
	for _, lane in { 0, -10, 10, -16, 16 } do
		local lx, lz = x - dz * lane, z + dx * lane
		local wx, wz = R.toWorld(lx, lz)
		local free = true
		for _, p in taken do
			if (Vector2.new(p.X, p.Z) - Vector2.new(wx, wz)).Magnitude < 14 then
				free = false
				break
			end
		end
		if free then
			local fx, fz = R.turnToWorld(dx, dz)
			local at = Vector3.new(wx, R.FLOOR_Y, wz)
			return CFrame.lookAt(at, at + Vector3.new(fx, 0, fz))
		end
	end
	local wx, wz = R.toWorld(x, z)
	local fx, fz = R.turnToWorld(dx, dz)
	local at = Vector3.new(wx, R.FLOOR_Y, wz)
	return CFrame.lookAt(at, at + Vector3.new(fx, 0, fz))
end

function Licences.start(remotes: Instance, deps: Deps)
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Licence"
	fn.Parent = remotes
	local ev = Instance.new("RemoteEvent")
	ev.Name = "LicenceRun"
	ev.Parent = remotes

	local runs: { [number]: any } = {}
	local api = {}

	function api.running(userId: number): boolean
		return runs[userId] ~= nil
	end

	local function finish(player: Player, result: any)
		local run = runs[player.UserId]
		if not run then
			return
		end
		runs[player.UserId] = nil
		player:SetAttribute("Licence", nil)
		local n = run.n
		local lic = L.LIST[n]
		local out: any = { op = "done", n = n, pass = result.pass == true, time = result.time, par = run.par, why = result.why }
		if result.pass then
			local ok = pcall(deps.towns._with, deps.towns, player.UserId, function(s: any)
				if L.passed(s) < n then
					local stats = table.clone(s.stats or {})
					stats.licence = n
					deps.store.useGame.setState({ stats = stats })
				end
			end)
			if not ok then
				out.pass = false
				out.why = "Couldn't save it: try again"
			else
				local ch = deps.data.CAMPAIGN[lic.chapter + 1]
				out.chapter = ch and ch.name
			end
		end
		ev:FireClient(player, out)
	end

	fn.OnServerInvoke = function(player: Player, op: any, n: any): (boolean, string?)
		local id = player.UserId
		if op == "quit" then
			if runs[id] then
				finish(player, { pass = false, why = "Test left" })
			end
			return true
		end
		if op ~= "take" or type(n) ~= "number" or not L.LIST[n] then
			return false, "No such test"
		end
		if runs[id] then
			return false, "You're already taking a test"
		end
		if deps.busy(id) then
			return false, "Finish your race first"
		end
		local hub = Ev.state(workspace:GetServerTimeNow())
		if hub.id == "race" then
			return false, "The Grand Prix is on the track: try after it"
		end
		if not deps.towns:isOpen(id) then
			return false, "Your town is still loading"
		end
		local can = false
		pcall(deps.towns._with, deps.towns, id, function(s: any)
			can = L.canTake(s, deps.data, n)
		end)
		if not can then
			return false, `Pass the {L.LIST[n - 1].name} first`
		end
		local taken = {}
		for _, p in Players:GetPlayers() do
			local root = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				table.insert(taken, root.Position)
			end
		end
		local cf = spotFor(L.LIST[n].test, taken)
		if not deps.place(player, cf) then
			return false, "Couldn't get you to the track"
		end
		local car = player.Character and player.Character:FindFirstChild("Car")
		local pi = car and car:GetAttribute("PI")
		local run = L.newRun(n, if type(pi) == "number" then pi else nil, os.clock())
		run.player = player
		runs[id] = run
		player:SetAttribute("Licence", n)
		local x, z = R.toLocal(cf.Position.X, cf.Position.Z)
		ev:FireClient(player, { op = "start", n = n, par = run.par, spot = { x = x, z = z } })
		return true
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		runs[player.UserId] = nil
	end)

	local acc, sent = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		local tell = now - sent >= 0.2
		if tell then
			sent = now
		end
		for id, run in runs do
			local player = run.player :: Player
			if not player.Parent then
				runs[id] = nil
				continue
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or player:GetAttribute("Driving") ~= true then
				finish(player, { pass = false, why = "You got out of the car" })
				continue
			end
			local p = root.Position
			local v = root.AssemblyLinearVelocity
			local flat = Vector3.new(v.X, 0, v.Z)
			local speed = flat.Magnitude
			local look = root.CFrame.LookVector
			local nose = Vector3.new(look.X, 0, look.Z)
			local slip = 0
			if speed > 1 and nose.Magnitude > 0.1 then
				slip = math.deg(math.acos(math.clamp(nose.Unit:Dot(flat.Unit), -1, 1)))
				-- Backing up isn't a slide.
				if slip > 120 then
					slip = 0
				end
			end
			local x, z = R.toLocal(p.X, p.Z)
			local was = run.state
			local result = L.step(run, x, z, speed, slip, now)
			if result then
				finish(player, result)
				continue
			end
			if was == "wait" and run.state == "go" then
				ev:FireClient(player, { op = "go" })
			elseif tell and run.state ~= "wait" then
				ev:FireClient(player, { op = "tick", t = now - run.startAt, along = run.s, drifted = run.drifted, stop = run.state == "stop" })
			end
		end
	end)

	return api
end

return Licences
