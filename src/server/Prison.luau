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
--   Player attribute: Blackgull (shared/Prison encode).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Gull = shared("Blackgull")
local Prison = shared("Prison")
local Places = shared("PrisonPlaces")
local Rooms = shared("PrisonRooms")

local Server = {}
Server.__index = Server

export type Opts = { sideQuests: any } -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, plates = {} :: { [number]: { [number]: boolean } } }, Server)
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
-- (u, v) of the island's own frame, y the world's.
local function on(x: number, y: number, z: number, u: number, ay: number, v: number, r: number): boolean
	local ax, az = Gull.fromIsland(u, v)
	return within(x, y, z, ax, ay, az, r)
end

-- What the player asks with their middle at (x, y, z): the answer, nil to ignore it.
function Server.act(self: any, userId: number, action: string, arg: string, x: number, y: number, z: number): string?
	local s = self:state(userId)
	if not s then
		return nil
	end
	local function mark(key: string)
		self.opts.sideQuests:mark(userId, key, 1)
	end
	if action == "gate" then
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

function Server.forget(self: any, userId: number)
	self.plates[userId] = nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

function Server.start(remotes: Instance, opts: Opts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = Server.new(opts)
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
		local p = root.Position
		local ok, result = pcall(self.act, self, player.UserId, action, arg, p.X, p.Y, p.Z)
		if not ok then
			warn(`[Prison] {action}: {result}`)
		elseif result ~= nil then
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
