--!strict
-- Blackgull Prison on the server (shared/Prison has the rules, shared/PrisonPlaces where things stand,
-- client/Blackgull and client/Prison draw and ask). It checks a player really is where a challenge ends
-- and that their answer is their own puzzle's, and saves each one with their side quests ("gull.*")
-- at once.
--
--   Prison  RemoteEvent  client -> server: ("gate", "") the chain off the tunnel gate | ("yard", "")
--                        the lamp's on the sensor | ("cell", "31|1010") opening cell 31 with the levers
--                        so | ("word", "GULLS") | ("plate", "1|3142") panel 1 with the presses so
--                        server -> client: (action, what was asked, result)
--                        | ("in", "walls") into the gap | ("walls", "") out at the top |
--                        ("lever", "6.5|13|21.5|28") the Lockdown run begun, its dials so |
--                        ("lockdown", "") at its last door | ("car", "") all six parts on |
--                        ("drive", "") the wheel of the finished car | ("quit", "") out of the drive
--                        and ("drive", "", "check") a checkpoint, ("drive", "", "out") through the gate
--   Player attribute: Blackgull (shared/Prison encode).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Gull = shared("Blackgull")
local Clue = shared("PrisonClue")
local Prison = shared("Prison")
local Places = shared("PrisonPlaces")
local Rooms = shared("PrisonRooms")
local Deep = shared("PrisonDeep")
local Run = shared("PrisonRun")

local Server = {}
Server.__index = Server

-- Vane's car, lent for the Dark Drive and the way home (server/IslandRentals builds it); theirs with the
-- prize.
Server.RIDE = { id = "contraband", model = "contraband", name = "CONTRABAND", color = "#ece8dc" }
Server.CLIMB = 20 -- the least seconds the climb between the walls takes anyone
Server.QUICKEST = 14 -- and the Dark Drive

export type Opts = { sideQuests: any } -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, plates = {} :: { [number]: { [number]: boolean } }, climbs = {} :: { [number]: number }, locks = {} :: { [number]: { at: number, dials: { number } } }, runs = {} :: { [number]: { check: number, at: number } } }, Server)
end

function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Prison.fromState(sq.state[userId])
end

local function within(x: number, y: number, z: number, ax: number, ay: number, az: number, r: number): boolean
	return (x - ax) ^ 2 + (y - ay) ^ 2 + (z - az) ^ 2 < r * r
end
-- Whether they're by a point of one of the hidden rooms (shared/PrisonDeep).
local function by(id: string, x: number, y: number, z: number, at: any, r: number): boolean
	local w = Deep.at(id, at.u, at.y + 3, at.v)
	return within(x, y, z, w.x, w.y, w.z, r)
end
-- (u, v) of the island's own frame, y the world's.
local function on(x: number, y: number, z: number, u: number, ay: number, v: number, r: number): boolean
	local ax, az = Gull.fromIsland(u, v)
	return within(x, y, z, ax, ay, az, r)
end

-- What the player asks with their middle at (x, y, z): the answer, nil to ignore it.
function Server.act(self: any, userId: number, action: string, arg: string, x: number, y: number, z: number, now: number?): string?
	local t = now or os.clock()
	local s = self:state(userId)
	if not s then
		return nil
	end
	local function mark(key: string)
		self.opts.sideQuests:mark(userId, key, 1)
	end
	if action == "tip" then
		-- (The map in the toolbox on Mango Key: it only marks the way.)
		local C = Clue.where()
		if s.tip or not within(x, y, z, C.x, C.y + 3, C.z, Clue.REACH) then
			return nil
		end
		mark(Prison.TIP_KEY)
		return "open"
	elseif action == "gate" then
		local G = Places.GATE
		if s.gate or not within(x, y, z, G.x, G.y + 3, G.z, 34) then
			return nil
		end
		mark(Prison.GATE_KEY)
		return "open"
	elseif action == "yard" then
		local L = Places.LAMP
		if s.done ~= 0 or not on(x, y, z, L.u, L.y, L.v, 26) then
			return nil
		end
		mark(Prison.key("yard"))
		return "open"
	elseif action == "cell" then
		-- (Challenge 2 ends at the right door, reached over the gates as their levers stand.)
		local n, bits = string.match(arg, "^(%d+)|([01]+)$")
		local cell = tonumber(n)
		if s.done ~= 1 or not cell or cell < 1 or cell > 54 or #(bits :: string) ~= Prison.LEVERS then
			return nil
		end
		local C = Rooms.door(cell)
		if not on(x, y, z, C.u, C.y + 3, C.v, 20) then
			return nil
		end
		local levers = {}
		for i = 1, Prison.LEVERS do
			levers[i] = string.sub(bits :: string, i, i) == "1"
		end
		local b = Prison.block(userId)
		if not Prison.reaches(Prison.gates(b, levers), cell) then
			return nil
		elseif cell ~= b.cell then
			return "wrong"
		end
		mark(Prison.key("block"))
		return "open"
	elseif action == "word" then
		local C = Rooms.door(Prison.block(userId).cell)
		if s.done ~= 2 or not on(x, y, z, C.u, C.y + 3, C.v, 26) then
			return nil
		elseif arg ~= Prison.word(userId) then
			return "wrong"
		end
		mark(Prison.key("cell"))
		return "open"
	elseif action == "in" then
		-- (Going into the gap: its clock starts.)
		if arg == "walls" and s.done >= 3 then
			self.climbs[userId] = t
		end
		return nil
	elseif action == "walls" then
		local from = self.climbs[userId]
		if s.done ~= 3 or not from or t - from < Server.CLIMB or not by("walls", x, y, z, Deep.WALLS_OUT, 16) then
			return nil
		end
		mark(Prison.key("walls"))
		return "open"
	elseif action == "lever" then
		local dials = Prison.dials(arg)
		if s.done ~= 5 or not dials or not by("lockdown", x, y, z, Deep.LEVER, 20) then
			return nil
		end
		self.locks[userId] = { at = t, dials = dials }
		return "go"
	elseif action == "lockdown" then
		local run = self.locks[userId]
		local C = Deep.corridor(userId)
		if s.done ~= 5 or not run or not by("lockdown", x, y, z, { u = 0, y = 0, v = C.finish + 6 }, 26) then
			return nil
		end
		self.locks[userId] = nil
		-- (Through the last gate while it stood open, each dial one somebody could have run to.)
		local L = Prison.LOCK
		local took = t - run.at
		if took < run.dials[L.gates] - 0.5 or took > run.dials[L.gates] + L.window + 9 then
			return "wrong"
		end
		for i, v in C.gates do
			if run.dials[i] + L.window < v / Prison.LOCK_FAST then
				return "wrong"
			end
		end
		mark(Prison.key("lockdown"))
		return "open"
	elseif action == "car" then
		if s.done < #Prison.STAGES or s.car or Deep.where(x, y, z) ~= "garage" then
			-- (From anywhere in there: the last part may go on at the farthest stand.)
			return nil
		end
		mark(Prison.CAR_KEY)
		return "open"
	elseif action == "drive" then
		if not s.car or not by("garage", x, y, z, Deep.CAR, 34) then
			return nil
		end
		return "go"
	elseif action == "plate" then
		local p, text = string.match(arg, "^([1-3])|([1-4][1-4][1-4][1-4])$")
		local P = Places.PLATES
		if s.done ~= 4 or not p or not on(x, y, z, P.u, Gull.TOP + 4, P.v, math.max(P.w, P.d)) then
			return nil
		end
		local panel = tonumber(p) :: number
		local order, used = {}, {}
		for i = 1, 4 do
			local k = tonumber(string.sub(text :: string, i, i)) :: number
			if used[k] then
				return nil
			end
			used[k] = true
			order[i] = k
		end
		if not Prison.sameSheet(Prison.pressed(panel, order), Prison.sketch(userId, panel)) then
			return "wrong"
		end
		local made = self.plates[userId] or {}
		self.plates[userId] = made
		made[panel] = true
		for i = 1, #Prison.PANELS do
			if not made[i] then
				return "made"
			end
		end
		mark(Prison.key("plates"))
		return "open"
	end
	return nil
end

-- ---- The Dark Drive ---------------------------------------------------------------------------------

function Server.begin(self: any, userId: number, now: number)
	self.runs[userId] = { check = 1, at = now }
end
function Server.racing(self: any, userId: number): boolean
	return self.runs[userId] ~= nil
end
-- The driver at (x, y, z), still at the car's wheel or not: "check" at the next checkpoint, "out"
-- through the gate, "left" if they've got out or gone (and the run's over).
function Server.drive(self: any, userId: number, x: number, y: number, z: number, atWheel: boolean, now: number): string?
	local run = self.runs[userId]
	if not run then
		return nil
	end
	local u, v = Gull.toIsland(x, z)
	if not atWheel or math.abs(y - Gull.TOP) > 60 and now - run.at > 6 then
		if now - run.at < 4 then
			return nil -- (still being put at the wheel)
		end
		self.runs[userId] = nil
		return "left"
	end
	local a, b = Run.at(Run.CHECKS[run.check + 1])
	if (u - a) ^ 2 + (v - b) ^ 2 > Run.REACH ^ 2 then
		return nil
	end
	if run.check + 1 < #Run.CHECKS then
		run.check += 1
		return "check"
	elseif now - run.at < Server.QUICKEST then
		return nil
	end
	self.runs[userId] = nil
	self.opts.sideQuests:mark(userId, Prison.OUT_KEY, 1)
	return "out"
end

function Server.forget(self: any, userId: number)
	self.plates[userId], self.climbs[userId], self.locks[userId], self.runs[userId] = nil, nil, nil, nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

export type LiveOpts = {
	sideQuests: any,
	rentals: any, -- server/IslandRentals: give, giveBack, driven
	rentalOpts: any,
	walk: (Player) -> (), -- out of the car, on foot
}

function Server.start(remotes: Instance, opts: LiveOpts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = Server.new(opts :: any)
	local rentals = opts.rentals
	local event = Instance.new("RemoteEvent")
	event.Name = "Prison"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local function show(player: Player)
		local s = self:state(player.UserId)
		local text = if s then Prison.encode(s) else nil
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("Blackgull", text)
		end
	end
	event.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" or type(arg) ~= "string" or #arg > 32 then
			return
		end
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.12 then
			return
		end
		last[player.UserId] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		if action == "quit" then
			-- (Out of the drive: back on foot; the loop below says so.)
			if self:racing(player.UserId) then
				opts.walk(player)
			end
			return
		elseif action == "drive" and (player:GetAttribute("Driving") == true or opts.rentalOpts.racing(player)) then
			return
		end
		local p = root.Position
		local ok, result = pcall(self.act, self, player.UserId, action, arg, p.X, p.Y, p.Z, os.clock())
		if ok and action == "drive" and result == "go" then
			-- (The ramp's top, just outside the coal store, facing the way.)
			local u, v, yaw = Run.at(2)
			local x, z = Gull.fromIsland(u, v)
			local at = CFrame.new(x, Gull.TOP + 0.8, z) * CFrame.Angles(0, yaw, 0)
			if not rentals.give(player, Server.RIDE, at, opts.rentalOpts) then
				event:FireClient(player, "drive", "", "car")
				return
			end
			self:begin(player.UserId, os.clock())
		end
		if not ok then
			warn(`[Prison] {action}: {result}`)
		elseif result ~= nil then
			show(player)
			event:FireClient(player, action, arg, result)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		for id in self.runs do
			local player = Players:GetPlayerByUserId(id)
			if not player then
				self.runs[id] = nil
				continue
			end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local p = if root then root.Position else Vector3.zero
			local over = self:drive(id, p.X, p.Y, p.Z, root ~= nil and rentals.driven(player) == Server.RIDE.id, os.clock())
			if over then
				show(player)
				event:FireClient(player, "drive", "", over)
				if over == "left" then
					player:SetAttribute("Rental", nil)
				end
			end
		end
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			if not shown[player.UserId] then
				show(player)
			end
			-- (The lent car goes back once it's driven out past the gate in the cliffs: theirs is in
			-- their garage.)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and player:GetAttribute("Rental") == Server.RIDE.id and not self.runs[player.UserId] then
				local p = root.Position
				if not Gull.near(p.X, p.Z, 120) then
					pcall(rentals.giveBack, player, opts.rentalOpts)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		shown[player.UserId] = nil
		self:forget(player.UserId)
	end)
	return self
end

return Server
