--!strict
-- Fathom on the server (shared/Fathom and FathomGate have the rules, client/Fathom plays it): the
-- brass token that comes up on a line at the Seaport, the toll it pays, and who's down there. What
-- they've done is kept with the side quests (server/SideQuests).
--
--   Fathom  RemoteEvent  client -> server: ("toll", "") at the machine | ("in", "") driven in under
--                        the shutter | ("out", "") back up the tunnel | ("gear.<id>") picked one up |
--                        ("lamp.<k>") lit one of Lantern Street's | ("gate") threw its switch |
--                        ("maelstrom") off her stand | ("run") through the gate, the sea after them |
--                        ("escaped"), ("across") out on Mango Key | ("back") in again from there
--                        server -> client: (action, result): toll: "need", "paid", "open"; in, out:
--                        "ok", "car", "no"; token: "ok"
--   Player attributes: FathomState (Fathom.encode), InFathom (true while they're down there)

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Fathom = shared("Fathom")
local Gate = shared("FathomGate")
local Glass = shared("FathomGlass")
local Street = shared("FathomStreet")
local Pumps = shared("FathomPumps")
local Trench = shared("FathomTrench")

-- Where each brass gear's picked up (a, b in the town).
local GEARS: { [string]: { a: number, b: number } } = { glass = Glass.GEAR, street = Street.GEAR, rising = Pumps.GEAR }
local Sleeper = shared("FathomSleeper")
local Escape = shared("FathomEscape")
local Exit = shared("FathomExit")
local LAMP_GAP = 8 -- seconds between two lamps at the least

local Server = {}
Server.__index = Server

local OUT_FOR = 4 -- seconds away from the town before they count as gone

export type Opts = {
	sideQuests: any, -- server/SideQuests: state, loaded, mark
	random: () -> number,
	now: () -> number, -- seconds
}

function Server.new(opts: Opts)
	return setmetatable({
		opts = opts,
		inside = {} :: { [number]: boolean },
		ran = {} :: { [number]: number }, -- when they set off up the tunnel
		lamped = {} :: { [number]: number }, -- when they last lit a lamp on Lantern Street
		away = {} :: { [number]: number }, -- since when they've been out of the town
	}, Server)
end

function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Fathom.fromState(sq.state[userId])
end

-- A fish (or anything else) landed at `spot`: true when the token came up with it.
function Server.caught(self: any, userId: number, spot: string): boolean
	local s = if spot == "seaport" then self:state(userId) else nil
	if not s or not s.seen or s.token then
		return false
	end
	local sq = self.opts.sideQuests
	local tries = tonumber(sq.state[userId][Fathom.TRIES]) or 0
	if not Fathom.hooked(s, tries, self.opts.random()) then
		sq:mark(userId, Fathom.TRIES, tries + 1)
		return false
	end
	return sq:mark(userId, Fathom.TOKEN, 1)
end

-- An action from the player at (x, z), driving or not: its result, or nil when it's ignored.
function Server.act(self: any, userId: number, action: string, x: number, z: number, driving: boolean): string?
	local s = self:state(userId)
	if not s then
		return nil
	end
	local sq = self.opts.sideQuests
	if action == "toll" then
		if not Gate.atMachine(x, z, 8) then
			return nil
		elseif s.paid then
			return "open"
		end
		sq:mark(userId, Fathom.SEEN, 1)
		if not s.token then
			return "need"
		end
		sq:mark(userId, Fathom.PAID, 1)
		return "paid"
	elseif action == "in" then
		if self.inside[userId] or not s.paid or not Gate.inside(x, z, 14) then
			return "no"
		elseif not driving then
			return "car"
		end
		self.inside[userId] = true
		self.away[userId] = nil
		return "ok"
	elseif string.sub(action, 1, 5) == "gear." then
		local id = string.sub(action, 6)
		local at = GEARS[id]
		if id == "trench" then
			local ga, gb = Trench.gearAt(userId)
			at = { a = ga, b = gb }
		end
		local a, b = Fathom.toTown(x, z)
		if not at or not self.inside[userId] or s.gears[id] or (a - at.a) ^ 2 + (b - at.b) ^ 2 > 22 ^ 2 then
			return "no"
		elseif id == "street" and Street.count(s.lamps) < 3 then
			return "no"
		end
		sq:mark(userId, Fathom.gearKey(id), 1)
		return "ok"
	elseif string.sub(action, 1, 5) == "lamp." then
		local k = tonumber(string.sub(action, 6))
		local q = if k then Street.KINDS[k] else nil
		local a, b = Fathom.toTown(x, z)
		local now = self.opts.now()
		if not k or not q or not self.inside[userId] or s.lamps[k] or (a - q.a) ^ 2 + (b - q.b) ^ 2 > 80 ^ 2 or now - (self.lamped[userId] or -math.huge) < LAMP_GAP then
			return "no"
		end
		self.lamped[userId] = now
		sq:mark(userId, Fathom.LAMP .. k, 1)
		return "ok"
	elseif action == "gate" then
		-- The switch in the Sleeper's cavern.
		local a, b = Fathom.toTown(x, z)
		local at = Sleeper.SWITCH
		if not self.inside[userId] or s.open or Fathom.gears(s) < #Fathom.GEARS or (a - at.a) ^ 2 + (b - at.b) ^ 2 > 26 ^ 2 then
			return "no"
		end
		sq:mark(userId, Fathom.SWITCH, 1)
		return "ok"
	elseif action == "maelstrom" then
		-- (Off the stand, for the drive out; Server.start puts them in it.)
		local a, b = Fathom.toTown(x, z)
		return if self.inside[userId] and s.open and not s.won and a * a + b * b < 40 ^ 2 then "ok" else "no"
	elseif action == "run" then
		-- Through the gate, the sea behind them.
		local a, b = Fathom.toTown(x, z)
		if not self.inside[userId] or not s.open or (a - Fathom.GATE.a) ^ 2 + (b - Fathom.GATE.b) ^ 2 > 60 ^ 2 then
			return "no"
		end
		self.ran[userId] = self.opts.now()
		return "ok"
	elseif action == "escaped" or action == "across" then
		-- Out at the far end: the first time it's the end of the story, after that just a road.
		local a, b = Fathom.toTown(x, z)
		local ea, _, eb = Escape.at(Escape.OUT)
		if not self.inside[userId] or not driving or (a - ea) ^ 2 + (b - eb) ^ 2 > 60 ^ 2 then
			return "no"
		elseif not s.won then
			local ran = self.ran[userId]
			if not s.open or not ran or self.opts.now() - ran < Escape.LEAST then
				return "no"
			end
			sq:mark(userId, Fathom.WON, 1)
		end
		self.ran[userId], self.inside[userId], self.away[userId] = nil, nil, nil
		return "ok"
	elseif action == "back" then
		-- In at the dunes on Mango Key.
		if self.inside[userId] or not s.won or not driving or not Exit.inside(x, z, 14) then
			return "no"
		end
		self.inside[userId], self.away[userId] = true, nil
		return "ok"
	elseif action == "out" then
		local a = Fathom.toTown(x, z)
		if not self.inside[userId] or not Fathom.near(x, z, 0) or a > Fathom.WAY.dark then
			return "no"
		end
		self.inside[userId] = nil
		self.away[userId] = nil
		return "ok"
	end
	return nil
end

-- Each second: whether someone who was down there has left some other way (the Warp map, a new
-- avatar).
function Server.gone(self: any, userId: number, x: number, z: number, now: number): boolean
	if not self.inside[userId] or Fathom.near(x, z, 80) then
		self.away[userId] = nil
		return false
	end
	local since = self.away[userId] or now
	self.away[userId] = since
	if now - since < OUT_FOR then
		return false
	end
	self.inside[userId] = nil
	self.away[userId] = nil
	return true
end

function Server.forget(self: any, userId: number)
	self.lamped[userId], self.ran[userId] = nil, nil
	self.inside[userId] = nil
	self.away[userId] = nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

export type LiveOpts = {
	sideQuests: any,
	racing: (Player) -> boolean,
	lend: (Player, any, CFrame) -> boolean, -- into one of our cars, there (server/IslandRentals)
	giveBack: (Player) -> (), -- their own car again
	ready: (Player, Vector3) -> (), -- has the ground at a spot built and streamed to them (yields)
}

function Server.start(remotes: Instance, opts: LiveOpts): any
	local rng = Random.new()
	local self: any = Server.new({
		sideQuests = opts.sideQuests,
		random = function(): number
			return rng:NextNumber()
		end,
		now = os.clock,
	})
	if not Fathom.OPEN then
		return self
	end
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local event = Instance.new("RemoteEvent")
	event.Name = "Fathom"
	event.Parent = remotes
	self.event = event
	-- The unseen floor, so a car can be got out of and called down there.
	local floor = Instance.new("Folder")
	floor.Name = "FathomFloor"
	for _, list in { Fathom.bounds(), Glass.bounds() } do
		for _, p in list do
			local part = Instance.new("Part")
			part.Name = "FathomBound"
			part.Anchored = true
			part.Transparency = 1
			part.CanTouch = false
			part.CastShadow = false
			part.Size = Vector3.new(p.w, p.h, p.d)
			local x, z = Fathom.toWorld(p.a, p.b)
			part.CFrame = CFrame.new(x, Fathom.Y + p.y, z) * CFrame.Angles(0, 0, -p.tilt)
			part.Parent = floor
		end
	end
	floor.Parent = workspace

	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function show(player: Player)
		local s = self:state(player.UserId)
		local text = s and Fathom.encode(s)
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("FathomState", text)
		end
	end

	-- (The Maelstrom's only lent: gone back once they're out of there.)
	local function unlend(player: Player)
		if player:GetAttribute("Rental") == Fathom.CAR.id then
			pcall(opts.giveBack, player)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any)
		if type(action) ~= "string" then
			return
		end
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.15 then
			return
		end
		last[player.UserId] = now
		local root = rootOf(player)
		if not root or opts.racing(player) then
			return
		end
		local ok, result: any = pcall(self.act, self, player.UserId, action, root.Position.X, root.Position.Z, player:GetAttribute("Driving") == true)
		if not ok or result == nil then
			return
		end
		show(player)
		if result == "ok" and (action == "in" or action == "back") then
			player:SetAttribute("InFathom", true)
		elseif result == "ok" and (action == "escaped" or action == "across") then
			local x, z = Exit.toWorld(Exit.OUT.u, Exit.OUT.v)
			task.spawn(opts.ready, player, Vector3.new(x, Exit.Y, z))
			player:SetAttribute("InFathom", nil :: any)
			-- (Once they're set down on the sand.)
			task.delay(5, unlend, player)
		elseif result == "ok" and action == "maelstrom" then
			-- (Beside the stand, nose to the Sea Gate.)
			local x, z = Fathom.toWorld(26, 0)
			local at = Vector3.new(x, Fathom.Y + 0.2, z)
			if not opts.lend(player, Fathom.CAR, CFrame.lookAt(at, at + Vector3.new(1, 0, 0))) then
				result = "no"
			end
		elseif result == "ok" and action == "out" then
			-- (The harbour's streamed out while they were down there.)
			local x, z = Gate.toWorld(Gate.OUT.u, Gate.OUT.v)
			task.spawn(opts.ready, player, Vector3.new(x, Gate.Y, z))
			player:SetAttribute("InFathom", nil :: any)
			task.delay(5, unlend, player)
		end
		event:FireClient(player, action, result)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			show(player)
			local root = rootOf(player)
			if root and self:gone(player.UserId, root.Position.X, root.Position.Z, now) then
				player:SetAttribute("InFathom", nil :: any)
				unlend(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId], shown[player.UserId] = nil, nil
		self:forget(player.UserId)
	end)
	return self
end

-- server/Fishing's catches, in Roblox: tells them when the token comes up.
function Server.landed(self: any, userId: number, spot: string)
	if self.event and self:caught(userId, spot) then
		local player = game:GetService("Players"):GetPlayerByUserId(userId)
		if player then
			player:SetAttribute("FathomState", Fathom.encode(self:state(userId)))
			self.event:FireClient(player, "token", "ok")
		end
	end
end

return Server
