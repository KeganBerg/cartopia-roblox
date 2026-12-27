--!strict
-- Station 13 on the server (shared/StationThirteen has the rules, shared/StationRooms the rooms,
-- client/StationThirteen draws them and asks). It knows whether the station's open and who's solved all
-- four clues (server/LineZero), checks the gate's code against the player's own seed, that they're
-- really in the room they say they've got through and took long enough about it, and judges the brake;
-- each room done is saved at once with their side quests (flags "station13.*"). The quest "station13"
-- (shared/SideQuests) pays the prize at the wagon.
--
--   Station13  RemoteEvent  client -> server: ("gate", "1234") | ("done", room id) | ("start", "") |
--                           ("brake", seconds in) | ("leroy", "")
--                           server -> client: (action, what was asked, result)
--   Player attribute: Station13, how many rooms they've finished.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Station = shared("StationThirteen")
local Rooms = shared("StationRooms")

local Server = {}
Server.__index = Server

-- The quickest each room can honestly be done, in seconds from first being seen in it.
local LEAST: { [string]: number } = { tunnel = 5, train = 9 }
local REACH = 20 -- how near the way out counts as having reached it
local JAM = 4 -- seconds before the gate can be tried again
local SLACK = 0.75 -- how far the brake's time may be from what the server saw pass

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	open: () -> boolean, -- whether the station's open yet
	seed: (userId: number) -> number?, -- the seed of a player who's solved all four clues
}
type At = { room: string?, since: number, jam: number, n: number, run: any, began: number }

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, at = {} :: { [number]: At } }, Server)
end

function Server.done(self: any, userId: number): number?
	local sq = self.opts.sideQuests
	return if sq.loaded[userId] then Station.done(sq.state[userId]) else nil
end

local function where(self: any, userId: number): At
	local p = self.at[userId]
	if not p then
		p = { room = nil, since = 0, jam = 0, n = 0, run = nil, began = 0 }
		self.at[userId] = p
	end
	return p
end

-- Which room they're in at time `now` (each half second or so).
function Server.seen(self: any, userId: number, x: number, y: number, z: number, now: number)
	local room = Rooms.where(x, y, z)
	if room or self.at[userId] then
		local p = where(self, userId)
		if p.room ~= room then
			p.room, p.since, p.run = room, now, nil
		end
	end
end

local function finish(self: any, userId: number, id: string)
	self.opts.sideQuests:mark(userId, Station.key(id), 1)
end

-- What the player asks with their middle at (x, y, z) at time `now`: the answer, nil to ignore it.
function Server.act(self: any, userId: number, action: string, arg: any, x: number, y: number, z: number, now: number): string?
	local done = self:done(userId)
	local room = Rooms.where(x, y, z)
	if not done or not room or not self.opts.open() then
		return nil
	end
	self:seen(userId, x, y, z, now)
	-- (Rooms done before can be done again for fun; one can't be done before the ones that lead to it.)
	if done < Station.INDEX[room] - 1 then
		return nil
	end
	local p = where(self, userId)
	local function by(o: any, reach: number): boolean
		local w = Rooms.at(room, o.u, o.y, o.v)
		return (x - w.x) ^ 2 + (y - w.y) ^ 2 + (z - w.z) ^ 2 <= reach * reach
	end
	if action == "gate" and room == "hall" then
		local seed = self.opts.seed(userId)
		if not seed then
			return "items"
		elseif now < p.jam then
			return "jam"
		elseif not by(Rooms.WHEELS, REACH) then
			return nil
		elseif not Station.opens(seed, arg) then
			p.jam = now + JAM
			return "wrong"
		end
		finish(self, userId, "hall")
		return "open"
	elseif action == "done" and arg == room and LEAST[room] then
		if not by(Rooms.OUT[room], REACH) or now - p.since < LEAST[room] then
			return nil
		end
		finish(self, userId, room)
		return "open"
	elseif action == "start" and room == "cab" then
		p.n += 1
		p.run = Station.run(userId + math.floor(now) % 9973, p.n)
		p.began = now
		return `{p.run.speed},{p.run.slow},{p.run.mark}`
	elseif action == "brake" and room == "cab" then
		local r = p.run
		if not r or type(arg) ~= "number" or arg ~= arg or math.abs(now - p.began - arg) > SLACK then
			return nil
		end
		p.run = nil
		if Station.stopped(r, arg) then
			finish(self, userId, "cab")
			return "open"
		end
		return if Station.stopsAt(r, arg) > 0 then "over" else "short"
	elseif action == "leroy" and room == "depot" then
		if not by(Rooms.LEROY, REACH) then
			return nil
		end
		finish(self, userId, "depot")
		return "open"
	end
	return nil
end

function Server.forget(self: any, userId: number)
	self.at[userId] = nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

function Server.start(remotes: Instance, opts: Opts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = Server.new(opts)
	local event = Instance.new("RemoteEvent")
	event.Name = "Station13"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function show(player: Player)
		local n = self:done(player.UserId)
		if n and player:GetAttribute("Station13") ~= n then
			player:SetAttribute("Station13", n)
		end
	end
	event.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" or (type(arg) ~= "number" and (type(arg) ~= "string" or #arg > 16)) then
			return
		end
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.12 then
			return
		end
		last[player.UserId] = now
		local root = rootOf(player)
		if not root then
			return
		end
		local p = root.Position
		local ok, result = pcall(self.act, self, player.UserId, action, arg, p.X, p.Y, p.Z, now)
		if ok and result ~= nil then
			show(player)
			event:FireClient(player, action, arg, result)
		elseif not ok then
			warn(`Station 13: {result}`)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			show(player)
			local root = rootOf(player)
			if root then
				local p = root.Position
				self:seen(player.UserId, p.X, p.Y, p.Z, os.clock())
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
