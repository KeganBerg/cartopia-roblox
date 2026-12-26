--!strict
-- Eagle Leap on the server (shared/SnowLeap has the hill and the rules; client/SnowLeap flies and
-- measures the driver's own jump). The server watches every car on the hill itself: a distance a
-- client sends counts only if the server saw that car leave the lip and come down about there, and
-- the car could fly that far. The week's best of each player goes on the boards (server/Stunts keeps
-- it, in "EagleLeap_<week>", tenths of a metre), and the top three have the title Ski Jump Legend
-- over their head for as long as they're up there. No coins.
--
--   EagleLeap  RemoteEvent  client -> server: ("jump", studs) as the car lands
--                                             ("up")  the car lift: back to the start with your car
--                           server -> client: (score, best this week, beat it?, place or nil)
-- ReplicatedStorage.EagleLeapBoard (StringValue): JSON rows { name, score }, best first.
-- Player attributes: LeapBest (this week's best score), LeapTitle (the title, while it's theirs).

local env = (getfenv(1) :: any)
local function need(shared: string): any
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(shared))
		else (require :: any)(`../shared/{shared}`)
end
local Leap = need("SnowLeap")
local Snow = need("Snowcrest")
local Stunts = (if env.game then require(env.script.Parent.Stunts) else (require :: any)("./Stunts")) :: any
local WeeklyBoard = (if env.game then require(env.script.Parent.WeeklyBoard) else (require :: any)("./WeeklyBoard")) :: any

local Server = {}
Server.__index = Server

Server.ROWS = 8 -- on the boards
local KEEP = 4 -- seconds a jump the server saw waits for the driver's measure

-- backend, clock, week: as server/Stunts.new.
function Server.new(backend: any, clock: () -> number, week: () -> string): any
	return setmetatable({
		stunts = Stunts.new(backend, clock, week, Leap.MAX, "EagleLeap"),
		clock = clock,
		cars = {} :: { [number]: any },
		seen = {} :: { [number]: { studs: number, at: number } },
	}, Server)
end

-- One look at a car.
function Server.look(self: any, uid: number, x: number, y: number, z: number, now: number)
	local s, o = Leap.lane(x, z)
	if s < -200 or s > Leap.END + 60 or math.abs(o) > 140 then
		self.cars[uid] = nil
		return
	end
	local m = self.cars[uid]
	if not m then
		m = Leap.watch()
		self.cars[uid] = m
	end
	local studs = Leap.step(m, s, o, y - Leap.bed(s), now)
	if studs then
		self.seen[uid] = { studs = studs, at = now }
	end
end

-- The jump the server saw, if it's fresh.
function Server.saw(self: any, uid: number, now: number): number?
	local p = self.seen[uid]
	return if p and now - p.at < KEEP then p.studs else nil
end

-- A driver's measure, against the jump seen: the result to send back, or nil if it doesn't count.
-- (Each jump counts once.)
function Server.jump(self: any, uid: number, name: string, claimed: any, pi: number?, now: number): { score: number, best: number, beat: boolean, place: number? }?
	local studs = Leap.judge(claimed, self:saw(uid, now), pi)
	if not studs then
		return nil
	end
	self.seen[uid] = nil
	local score = math.min(Leap.score(studs), Leap.MAX)
	local best, beat = self.stunts:submit(uid, name, score)
	return { score = score, best = best, beat = beat, place = self.stunts:placeOf(uid) }
end

-- Whether this player wears the title now.
function Server.legend(self: any, uid: number): boolean
	local place = self.stunts:placeOf(uid)
	return place ~= nil and place <= Leap.TOP_PLACES
end

function Server.leave(self: any, uid: number)
	self.cars[uid] = nil
	self.seen[uid] = nil
	self.stunts.bests[uid] = nil
	self.stunts.lastRun[uid] = nil
end

-- Whether someone at (x, z) is at the car lift.
function Server.atLift(x: number, z: number): boolean
	local lx, lz = Leap.world(Leap.LIFT_PAD.s, Leap.LIFT_PAD.o)
	return (x - lx) ^ 2 + (z - lz) ^ 2 < (Leap.REACH_LIFT + 20) ^ 2
end

-- ---- Roblox -------------------------------------------------------------------------------------

-- place(player, cframe): sits them in their car there; busy(player): they're in a race.
function Server.start(remotes: Instance, backend: any, week: () -> string, place: (Player, CFrame) -> boolean, busy: (Player) -> boolean): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")

	local self = Server.new(backend, os.clock, week)
	local event = Instance.new("RemoteEvent")
	event.Name = "EagleLeap"
	event.Parent = remotes
	local board = Instance.new("StringValue")
	board.Name = "EagleLeapBoard"
	board.Value = "[]"
	board.Parent = game:GetService("ReplicatedStorage")
	local refresh = WeeklyBoard.start(self, board, {
		attr = "LeapTitle",
		best = "LeapBest",
		title = Leap.TITLE,
		icon = "🦅",
		color = "#ffe08a",
		stroke = "#12324f",
		rows = Server.ROWS,
		label = "Eagle Leap",
	})

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local root = if player:GetAttribute("Driving") == true then rootOf(player) else nil
			if root then
				local p = root.Position
				self:look(player.UserId, p.X, p.Y, p.Z, now)
			else
				self.cars[player.UserId] = nil
			end
		end
	end)

	local last: { [number]: number } = {}
	event.OnServerEvent:Connect(function(player: Player, op: any, studs: any)
		local uid = player.UserId
		local now = os.clock()
		if now - (last[uid] or -math.huge) < 1.5 then
			return
		end
		if op == "up" then
			last[uid] = now
			local root = rootOf(player)
			if root and not busy(player) and Server.atLift(root.Position.X, root.Position.Z) then
				local x, z = Leap.world(Leap.START.s, Leap.START.o)
				local at = Vector3.new(x, Snow.sample(x, z).h, z)
				place(player, CFrame.lookAt(at, at + Vector3.new(math.sin(Leap.YAW), 0, math.cos(Leap.YAW))))
			end
			return
		elseif op ~= "jump" then
			return
		end
		last[uid] = now
		-- (The driver's own car is ahead of where the server sees it: give the landing a moment.)
		while not self:saw(uid, os.clock()) and os.clock() - now < 1.5 do
			task.wait(0.05)
		end
		local character = player.Character
		local car = character and character:FindFirstChild("Car")
		local pi = car and car:GetAttribute("PI")
		local e = self:jump(uid, player.DisplayName, studs, if type(pi) == "number" then pi else nil, os.clock())
		if not e or not player.Parent then
			return
		end
		event:FireClient(player, e.score, e.best, e.beat, e.place)
		if e.beat then
			refresh()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		self:leave(player.UserId)
	end)
	return self
end

return Server
