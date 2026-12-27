--!strict
-- The Temple of the Stone Serpent on the server (shared/Serpent has the rules, shared/SerpentRooms the
-- rooms, client/Serpent draws them and asks). It keeps each player's stones, weighings and cisterns,
-- checks they're really in the room they say they've finished, and saves every finished room with their
-- side quests (flags "serpent.*") at once.
--
--   Serpent  RemoteEvent  client -> server: ("weigh", "123|456") | ("swap", "5") | ("pour", "1>2") |
--                         ("drain", "") | ("done", room id) | ("look", "")
--                         server -> client: (action, what was asked, result). "look" answers with
--                         where the idol's and cisterns' puzzles stand.
--   Player attribute: Serpent (shared/Serpent encode).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Serpent = shared("Serpent")
local Rooms = shared("SerpentRooms")

local Server = {}
Server.__index = Server

-- The quickest each room can honestly be done, in seconds from first being seen in it.
local LEAST: { [string]: number } = { walls = 6, boulder = 12 }
local REACH = 20 -- how near the way out counts as having reached it

export type Opts = { sideQuests: any } -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
type Puzzle = { round: number, weighed: number, levels: { number }, pours: number, room: string?, since: number }

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, at = {} :: { [number]: Puzzle } }, Server)
end

function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Serpent.fromState(sq.state[userId])
end
function Server.puzzle(self: any, userId: number): Puzzle
	local p = self.at[userId]
	if not p then
		p = { round = 0, weighed = 0, levels = Serpent.full(), pours = 0, room = nil, since = 0 }
		self.at[userId] = p
	end
	return p
end

-- Which room they're in at time `now` (each second or so).
function Server.seen(self: any, userId: number, x: number, y: number, z: number, now: number)
	local room = Rooms.where(x, y, z)
	local p = self.at[userId]
	if room or p then
		p = self:puzzle(userId)
		if p.room ~= room then
			p.room, p.since = room, now
		end
	end
end

local function finish(self: any, userId: number, id: string)
	self.opts.sideQuests:mark(userId, Serpent.key(id), 1)
end

-- "round,weighings used,levels,pours used": where the two puzzles stand.
function Server.look(self: any, userId: number): string
	local p = self:puzzle(userId)
	return `{p.round},{p.weighed},{table.concat(p.levels, "/")},{p.pours}`
end

-- What the player asks with their middle at (x, y, z) at time `now`: the answer, nil to ignore it.
function Server.act(self: any, userId: number, action: string, arg: string, x: number, y: number, z: number, now: number): string?
	local s = self:state(userId)
	if not s then
		return nil
	end
	if action == "look" then
		return self:look(userId)
	end
	local room = Rooms.where(x, y, z)
	if not room then
		return nil
	end
	self:seen(userId, x, y, z, now)
	local index = Serpent.INDEX[room]
	-- (Rooms done before can be done again for fun; one can't be done before the ones that lead to it.)
	if s.done < index - 1 then
		return nil
	end
	local p = self:puzzle(userId)
	if action == "weigh" and room == "idol" then
		local sides = string.split(arg, "|")
		local left, right = Serpent.stones(sides[1]), if sides[2] then Serpent.stones(sides[2]) else nil
		if not left or not right or #left == 0 or #left ~= #right or #sides ~= 2 then
			return nil
		end
		for _, k in left do
			if table.find(right, k) then
				return nil
			end
		end
		if p.weighed >= Serpent.WEIGHINGS then
			return "none"
		end
		p.weighed += 1
		return `{Serpent.weigh(Serpent.heavy(userId, p.round), left, right)},{Serpent.WEIGHINGS - p.weighed}`
	elseif action == "swap" and room == "idol" then
		local k = tonumber(arg)
		if not k or k % 1 ~= 0 or k < 1 or k > Serpent.STONES then
			return nil
		end
		local right = Serpent.heavy(userId, p.round) == k
		-- (Either way the stones are new ones next time.)
		p.round += 1
		p.weighed = 0
		if right then
			finish(self, userId, "idol")
			return "open"
		end
		return "darts"
	elseif action == "pour" and room == "cisterns" then
		local a, b = string.match(arg, "^([123])>([123])$")
		if not a or not b or Serpent.level(p.levels) then
			return nil
		end
		if Serpent.pour(p.levels, tonumber(a) :: number, tonumber(b) :: number) == 0 then
			return "no"
		end
		p.pours += 1
		local text = `{table.concat(p.levels, "/")},{p.pours}`
		if Serpent.level(p.levels) then
			finish(self, userId, "cisterns")
			return text .. ",open"
		elseif p.pours >= Serpent.POURS then
			p.levels, p.pours = Serpent.full(), 0
			return text .. ",out"
		end
		return text .. ",ok"
	elseif action == "drain" and room == "cisterns" then
		p.levels, p.pours = Serpent.full(), 0
		return "8/0/0"
	elseif action == "done" and arg == room then
		local least = LEAST[room]
		if not least then
			return nil
		end
		local o = Rooms.OUT[room]
		local w = Rooms.at(room, o.u, o.y + 3, o.v)
		if (x - w.x) ^ 2 + (y - w.y) ^ 2 + (z - w.z) ^ 2 > REACH * REACH or now - p.since < least then
			return nil
		end
		finish(self, userId, room)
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
	event.Name = "Serpent"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function show(player: Player)
		local s = self:state(player.UserId)
		local text = if s then Serpent.encode(s) else nil
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("Serpent", text)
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
		local root = rootOf(player)
		if not root then
			return
		end
		local p = root.Position
		local ok, result = pcall(self.act, self, player.UserId, action, arg, p.X, p.Y, p.Z, now)
		if ok and result ~= nil then
			show(player)
			event:FireClient(player, action, arg, result)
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
			if not shown[player.UserId] then
				show(player)
			end
			local root = rootOf(player)
			if root then
				local p = root.Position
				self:seen(player.UserId, p.X, p.Y, p.Z, os.clock())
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
