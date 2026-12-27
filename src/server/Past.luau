--!strict
-- The trip to Velora in 1955 on the server (shared/PastTrip has the rules, client/Past plays it). It
-- watches everyone on Route 55 so it knows for itself who hit the line at speed, sets them down on
-- foot in the old town, lends them a car of the time while they're there, and has it back when they
-- leave.
--
--   Past  RemoteEvent  client -> server: ("go", "") over the line fast enough | ("in", "") the
--                      screen's gone to light: take them out of the car | ("borrow", loan id) |
--                      ("back", "") at the road home
--                      server -> client: (action, id, result): "ok", "no", "far", "car"
--   Player attributes: InPast (true while they're in 1955), Rental = a loan's id

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Metro = shared("Metro")
local Past = shared("Past")
local Route55 = shared("Route55")
local Trip = shared("PastTrip")
local OldTown = shared("OldTown")

local Server = {}
Server.__index = Server

local OPEN_FOR = 10 -- seconds the way through stays theirs once they've earned it
local LOAN_EVERY = 3 -- seconds between borrowing one car and another
local OUT_FOR = 4 -- seconds away from the town before they count as gone

function Server.new()
	return setmetatable({
		runs = {} :: { [number]: { any } }, -- samples on Route 55
		won = {} :: { [number]: number }, -- when they earned the way through
		inside = {} :: { [number]: boolean },
		away = {} :: { [number]: number }, -- since when they've been out of the town
		lent = {} :: { [number]: number },
	}, Server)
end

-- Someone at (x, z) at time `now`, driving or not: kept while they're on Route 55.
function Server.watch(self: any, userId: number, x: number, z: number, driving: boolean, now: number)
	if driving and self.inside[userId] then
		-- (In the old town: how fast they're going down Main Street, eastward.)
		local a, b = Past.toTown(x, z)
		if math.abs(b) > 24 or a < 0 then
			self.runs[userId] = nil
			return
		end
		self:keep(userId, now, a)
		return
	end
	local u, v = Metro.toCity(x, z)
	if not driving or not Route55.inside(u, v, 30) then
		self.runs[userId] = nil
		return
	end
	self:keep(userId, now, (Route55.where(u, v)))
end
function Server.keep(self: any, userId: number, now: number, s: number)
	local list = self.runs[userId]
	if not list then
		list = {}
		self.runs[userId] = list
	end
	local last = list[#list]
	if not last or now - last.t >= 0.1 then
		Trip.sample(list, now, s)
	end
end

-- An action from the player at (x, z): its result, or nil when it's ignored.
function Server.act(self: any, userId: number, action: string, id: string, x: number, z: number, now: number): string?
	if action == "go" then
		if self.inside[userId] then
			return nil
		end
		local list = self.runs[userId]
		if not list or not Trip.fast(list) then
			return "no"
		end
		self.won[userId] = now
		return "ok"
	elseif action == "in" then
		local at = self.won[userId]
		if not at or now - at > OPEN_FOR then
			return "no"
		end
		self.won[userId] = nil
		self.runs[userId] = nil
		self.inside[userId] = true
		self.away[userId] = nil
		return "ok"
	elseif not self.inside[userId] then
		return nil
	end
	local a, b = Past.toTown(x, z)
	if action == "borrow" then
		local l = Trip.loan(id)
		if not l then
			return nil
		elseif (a - l.a) ^ 2 + (b - l.b) ^ 2 > (Trip.LOAN_REACH + 6) ^ 2 then
			return "far"
		elseif now - (self.lent[userId] or -math.huge) < LOAN_EVERY then
			return nil
		end
		self.lent[userId] = now
		return "ok"
	elseif action == "back" then
		if not Trip.atGate(a, b) then
			return "far"
		end
		self.inside[userId] = nil
		-- (Fast enough down Main Street to be the end of the mystery, if it's in the Tomorrow.)
		local list = self.runs[userId]
		self.runs[userId] = nil
		return if list and Trip.homeward(list) then "fast" else "ok"
	end
	return nil
end

-- Each second: whether someone who was in 1955 has left it some other way (the Warp map, a new
-- avatar). The first moments after setting off don't count: they're still on their way.
function Server.gone(self: any, userId: number, x: number, z: number, now: number): boolean
	if not self.inside[userId] or Past.near(x, z, 80) then
		self.away[userId] = nil
		return false
	end
	local since = self.away[userId]
	if not since then
		self.away[userId] = now
		return false
	end
	if now - since < OUT_FOR then
		return false
	end
	self.inside[userId] = nil
	self.away[userId] = nil
	return true
end

function Server.forget(self: any, userId: number)
	for _, t in { self.runs, self.won, self.inside, self.away, self.lent } do
		t[userId] = nil
	end
end

-- ---- In Roblox ------------------------------------------------------------------------------------

export type LiveOpts = {
	rentals: any, -- server/IslandRentals: give, giveBack, driven
	rentalOpts: any,
	walk: (Player) -> (), -- out of the car, on foot
	arrived: ((Player) -> ())?, -- got to 1955
	ready: ((Player, Vector3) -> ())?, -- has the ground at a spot built and streamed to them (yields)
	home: ((Player) -> boolean)?, -- true: the end of the mystery; driven home fast in the Tomorrow (server/PastCase)
}

function Server.start(remotes: Instance, opts: LiveOpts): any
	local self = Server.new()
	if not Past.OPEN then
		return self
	end
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local rentals = opts.rentals
	local event = Instance.new("RemoteEvent")
	event.Name = "Past"
	event.Parent = remotes
	local last: { [number]: number } = {}

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	-- (On foot, the borrowed car gone with them: their own is waiting for them today.)
	local function onFoot(player: Player)
		player:SetAttribute("Rental", nil)
		if player:GetAttribute("Driving") == true or rentals.driven(player) then
			opts.walk(player)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if type(action) ~= "string" or type(id) ~= "string" or #id > 8 then
			return
		end
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.15 then
			return
		end
		last[player.UserId] = now
		local root = rootOf(player)
		if not root or (action ~= "in" and opts.rentalOpts.racing(player)) then
			return
		end
		local ok, result: any = pcall(self.act, self, player.UserId, action, id, root.Position.X, root.Position.Z, now)
		if not ok or result == nil then
			return
		end
		-- ("home": the end of the mystery, and they're set down by what it's changed.)
		local told: any = result
		if result == "fast" then
			told = if rentals.driven(player) == Trip.TOMORROW.id and opts.home and opts.home(player) then "home" else "ok"
			result = "ok"
			-- (Said before InPast goes, which is what sends them.)
			event:FireClient(player, action, id, told)
		end
		if result == "ok" then
			if action == "in" then
				onFoot(player)
				player:SetAttribute("InPast", true)
				if opts.arrived then
					opts.arrived(player)
				end
			elseif action == "back" then
				-- (Today's hills have streamed out while they were away, and in the light of the way
				-- home they're sent for before the car is even gone.)
				if opts.ready then
					local spot: Vector3
					if told == "home" then
						local x, y, z = OldTown.home()
						spot = Vector3.new(x, y, z)
					else
						local u, v = Route55.point(Trip.HOME)
						local x, z = Metro.toWorld(u, v)
						spot = Vector3.new(x, Route55.Y, z)
					end
					task.spawn(opts.ready, player, spot)
				end
				onFoot(player)
				player:SetAttribute("InPast", nil :: any)
			elseif action == "borrow" then
				local l = Trip.loan(id) :: any
				local a, b, yaw = Trip.start(l)
				local x, z = Past.toWorld(a, b)
				local at = Vector3.new(x, Past.Y + 0.2, z)
				local ride = { id = l.id, model = l.model, name = l.name, color = l.color, pi = l.pi }
				if not rentals.give(player, ride, CFrame.lookAt(at, at + Vector3.new(math.sin(yaw), 0, math.cos(yaw))), opts.rentalOpts) then
					result = "car"
				end
			end
		end
		event:FireClient(player, action, id, result)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		acc += dt
		local second = acc >= 1
		if second then
			acc = 0
		end
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root then
				local p = root.Position
				self:watch(player.UserId, p.X, p.Z, player:GetAttribute("Driving") == true, now)
				if second and self:gone(player.UserId, p.X, p.Z, now) then
					player:SetAttribute("InPast", nil :: any)
					if Trip.lent(player:GetAttribute("Rental")) then
						pcall(rentals.giveBack, player, opts.rentalOpts)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		self:forget(player.UserId)
	end)
	return self
end

return Server
