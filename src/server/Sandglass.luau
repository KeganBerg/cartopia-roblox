--!strict
-- Sandglass City on the server (shared/Sandglass has the desert's half and the rules,
-- shared/SandglassCity the rooms; client/Sandglass and client/SandglassCity draw it all and ask).
-- Every shard, puzzle and door is checked here: that the player is really at it, at the right hour,
-- and that the answer's right; then its flag is kept with their side quests (server/SideQuests mark
-- "sand.<id>": the "sandglass" quest's steps need them, shared/SideQuests).
--
-- What they're part way through (canyon marks lit, the flooded shaft's water, an escape under way)
-- is only kept while they're on this server. Their client sees it all as the player's "Sandglass"
-- attribute (shared/Sandglass encode; set once their quests have loaded).
--
--   Sandglass  RemoteEvent  client -> server: (action, a) (see Server.act)
--                           server -> client: (action, a, result)

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
	end
	return (require :: any)(`../shared/{name}`)
end
local Sand = shared("Sandglass")
local City = shared("SandglassCity")

local Server = {}
Server.__index = Server

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	phase: (() -> number)?, -- the day's phase now (game/clock dayPhase); tests set their own
	now: (() -> number)?, -- seconds since 1970 (the storms), and for the escape
}

type Mem = {
	glyphs: number, -- canyon marks lit
	water: number, -- the flooded shaft's level
	cage: boolean, -- its cage is up
	run: number, -- when the escape began (0: none)
	track: { { number } }, -- where their car's been lately: { t, x, z }
}

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, mem = {} :: { [number]: Mem } }, Server)
end

local function memFor(self: any, userId: number): Mem
	local m = self.mem[userId]
	if not m then
		m = { glyphs = 0, water = Sand.WATER_START, cage = false, run = 0, track = {} }
		self.mem[userId] = m
	end
	return m
end

-- Whether (x, y, z) is within reach of a spot on the flat, about on its level.
local function near(sp: any, x: number, y: number, z: number, reach: number?): boolean
	local r = reach or Sand.REACH
	return (x - sp.x) ^ 2 + (z - sp.z) ^ 2 <= r * r and y > sp.y - 7 and y < sp.y + 11
end

function Server.state(self: any, userId: number): { [string]: number }?
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return sq.state[userId] or {}
end

function Server.encode(self: any, userId: number): string?
	local st = self:state(userId)
	return if st then Sand.encode(st, memFor(self, userId)) else nil
end

-- One look at a car out on the salt flats (nil: not driving): its last second and a bit is kept, to
-- see how fast it really went.
function Server.look(self: any, userId: number, x: number?, z: number?)
	local m = memFor(self, userId)
	if not x or not z then
		if #m.track > 0 then
			m.track = {}
		end
		return
	end
	local now = self.opts.now()
	table.insert(m.track, { now, x, z })
	while #m.track > 2 and now - m.track[1][1] > 1.2 do
		table.remove(m.track, 1)
	end
end
-- Its speed over what's kept (studs a second).
function Server.speed(self: any, userId: number): number
	local t = memFor(self, userId).track
	local a, b = t[1], t[#t]
	if not a or not b or b[1] - a[1] < 0.3 then
		return 0
	end
	return math.sqrt((b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2) / (b[1] - a[1])
end

-- An action from the player whose character's middle is at (x, y, z), in a car of this PI (nil on
-- foot). Returns the result word for their client, or nil when it's ignored.
--   safe text     the bank vault's dials: "right" | "wrong"
--   lever k       one of the shaft's levers: "moved" | "stuck" | "mark"
--   mine, mesa    their shard taken: "took"
--   salt          the mirage driven through: "took" | "slow" | "hour"
--   glyph k       a canyon mark touched: "lit" | "out" | "took" | "day"
--   dial          the shards set in the sun dial: "set" | "few" | "early"
--   gate          in at the gate: "in" | "shut" (not in a storm) | "sealed" (the dial isn't done)
--   hall          at the hall's far side: "done"
--   court text    the mirrors as they stand: "done" | "no"
--   rings text    the rings' three signs: "done" | "no"
--   prize         the prize taken: "run" (the escape's begun)
--   out           at the top of the way out: "done" | "late"
--   stop          the escape's over (caught, or gave up): "stopped"
function Server.act(self: any, userId: number, action: string, a: any, x: number, y: number, z: number, pi: number?): string?
	local st = self:state(userId)
	if not st then
		return nil
	end
	local sq = self.opts.sideQuests
	local m = memFor(self, userId)
	local function has(id: string): boolean
		return Sand.has(st, id)
	end
	local function mark(id: string)
		sq:mark(userId, Sand.key(id), 1)
	end
	local function shard(id: string): string
		mark(id)
		if Sand.count(self:state(userId)) >= #Sand.SHARDS then
			mark("shards")
		end
		return "took"
	end
	local phase = if self.opts.phase then self.opts.phase() else 0
	local now = if self.opts.now then self.opts.now() else 0

	if action == "safe" then
		if type(a) ~= "string" or #a > 6 or has("safe") or not near(Sand.SAFE, x, y, z) then
			return nil
		end
		if Sand.codeRight(a) then
			shard("safe")
			return "right"
		end
		return "wrong"
	elseif action == "lever" then
		local k = tonumber(a)
		if not k or not Sand.LEVERS[k] or has("mine") or m.cage or not near(Sand.LEVER_AT[k], x, y, z) then
			return nil
		end
		local to, result = Sand.pull(m.water, k)
		m.water = to
		if result == "mark" then
			m.cage = true
		end
		return result
	elseif action == "mine" then
		if has("mine") or not m.cage or not near(Sand.MINE_SHARD, x, y, z, 9) then
			return nil
		end
		return shard("mine")
	elseif action == "mesa" then
		if has("mesa") or not near(Sand.MESA_SHARD, x, y, z, 9) then
			return nil
		end
		return shard("mesa")
	elseif action == "salt" then
		if has("salt") or not pi then
			return nil
		end
		if not Sand.midday(phase) then
			return "hour"
		end
		local ok = false
		for _, sp in Sand.MIRAGES do
			-- (A car covers a lot of ground between its client's word and this.)
			if near(sp, x, y, z, 90) then
				ok = true
			end
		end
		if not ok then
			return nil
		end
		-- (The server's look at a car lags a little behind: a few per cent of grace.)
		return if self:speed(userId) >= Sand.mirageSpeed(pi) * 0.9 then shard("salt") else "slow"
	elseif action == "glyph" then
		local k = tonumber(a)
		if not k or not Sand.GLYPHS[k] or has("slot") or not near(Sand.GLYPHS[k], x, y, z, 11) then
			return nil
		end
		if not Sand.night(phase) then
			m.glyphs = 0
			return "day"
		end
		local lit, result = Sand.touch(m.glyphs, k)
		m.glyphs = lit
		return if result == "done" then shard("slot") else result
	elseif action == "dial" then
		if has("dial") or not near(Sand.DIAL, x, y, z, 14) then
			return nil
		end
		if not has("shards") then
			return "few"
		elseif not Sand.sunset(phase) then
			return "early"
		end
		mark("dial")
		return "set"
	elseif action == "gate" then
		if not near(Sand.GATE, x, y, z, 14) then
			return nil
		end
		if not has("dial") then
			return "sealed"
		end
		if not has("gate") then
			if Sand.storm(now) <= 0 then
				return "shut"
			end
			mark("gate")
		end
		return "in"
	elseif action == "hall" then
		if not has("gate") or has("hall") or not near(City.HALL_END, x, y, z, 12) then
			return nil
		end
		mark("hall")
		return "done"
	elseif action == "court" then
		if type(a) ~= "string" or not has("hall") or has("court") or City.roomAt(x, y, z) ~= "court" then
			return nil
		end
		local states = City.readStates(a)
		if not states then
			return nil
		end
		local _, through = City.trace(states)
		if not through then
			return "no"
		end
		mark("court")
		return "done"
	elseif action == "rings" then
		if type(a) ~= "string" or #a > 6 or not has("court") or has("rings") or not near(City.RING_SPOT, x, y, z, 24) then
			return nil
		end
		if not City.ringsRight(userId, a) then
			return "no"
		end
		mark("rings")
		return "done"
	elseif action == "prize" then
		if not has("rings") or has("out") or not near(City.PRIZE, x, y, z, 22) then
			return nil
		end
		m.run = now
		return "run"
	elseif action == "out" then
		if has("out") or m.run <= 0 or not near(City.OUT, x, y, z, 12) then
			return nil
		end
		local ok = City.escaped(m.run, now)
		m.run = 0
		if not ok then
			return "late"
		end
		mark("out")
		return "done"
	elseif action == "stop" then
		if m.run <= 0 then
			return nil
		end
		m.run = 0
		return "stopped"
	end
	return nil
end

function Server.forget(self: any, userId: number)
	self.mem[userId] = nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

-- pi: a player's driven car's PI (nil when they aren't driving).
function Server.start(remotes: Instance, opts: Opts, pi: (Player) -> number?)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local clock = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("clock")) :: any
	local o: any = table.clone(opts :: any)
	o.phase = function(): number
		return clock.dayPhase(DateTime.now().UnixTimestampMillis)
	end
	o.now = function(): number
		return workspace:GetServerTimeNow()
	end
	local self = Server.new(o)
	;(_G :: any).SandServer = self
	local event = Instance.new("RemoteEvent")
	event.Name = "Sandglass"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}

	local function show(player: Player)
		local text = self:encode(player.UserId)
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("Sandglass", text)
		end
	end
	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, a: any)
		if type(action) ~= "string" or #action > 8 or (a ~= nil and type(a) ~= "string" and type(a) ~= "number") then
			return
		end
		-- (A few a second at most.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.2 then
			return
		end
		last[player.UserId] = now
		local root = rootOf(player)
		if not root then
			return
		end
		local p = root.Position
		local driving = if player:GetAttribute("Driving") == true then (pi(player) or 0) else nil
		local ok, result = pcall(self.act, self, player.UserId, action, a, p.X, p.Y, p.Z, driving)
		if not ok then
			warn(`Sandglass: {result}`)
			return
		end
		if result == nil then
			return
		end
		show(player)
		event:FireClient(player, action, a, result)
	end)

	-- Cars out on the pan, a few looks a second; the attribute once their quests have loaded, and
	-- after, for flags set elsewhere.
	local acc, looks = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		looks += dt
		if looks >= 0.1 then
			looks = 0
			for _, player in Players:GetPlayers() do
				local root = if player:GetAttribute("Driving") == true and player:GetAttribute("Sandglass") ~= nil then rootOf(player) else nil
				if root and Sand.onPan(root.Position.X, root.Position.Z) then
					self:look(player.UserId, root.Position.X, root.Position.Z)
				else
					self:look(player.UserId)
				end
			end
		end
		if acc >= 1 then
			acc = 0
			for _, player in Players:GetPlayers() do
				show(player)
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
