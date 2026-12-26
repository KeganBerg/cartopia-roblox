--!strict
-- The Comet Vault on the server (shared/Vale has the rules, shared/ValePlaces and ValeCaves the
-- places; client/Vale draws it all and asks). It checks they're really where they say, keeps what
-- they've found with their side quests (flags "vale.*": the quest's steps need them, shared/
-- SideQuests "cometvault"), counts Devil's Drop's twelve flags as they ski past, and runs the
-- minute's drive out of the glacier in a borrowed Silver Comet.
--
--   Vale  RemoteEvent  client -> server: ("take", pin id) | ("place", pin id) | ("press", key id) |
--                      ("lever", "") | ("leave", "")
--                      server -> client: (action, id, result) for the sound and the words; and
--                      ("flags", "", "<so far>") on the way down, ("escape", "", "go" | "won" |
--                      "late" | "left")
--   Player attributes: Vale (shared/Vale encode), ValeFlags (a bit for each flag this run), ValeRun
--   (the server time the minute's up at, while they're driving out), Rental = "comet".

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Vale = shared("Vale")
local Places = shared("ValePlaces")
local Caves = shared("ValeCaves")
local Wing = shared("ValeWing")

local Server = {}
Server.__index = Server

local REACH = 14 -- how close (studs) to a thing counts as being at it
local FLAG_MEMORY = 150 -- seconds a run's flags are kept: long past the slowest way down
local WARM = 2.5 -- seconds to look round before the minute starts
local LATE = 0.5 -- and past its end, for the network
Server.WARM = WARM

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	night: () -> boolean,
}

-- The Comet, lent for the drive (server/IslandRentals builds it).
Server.RIDE = { id = "comet", model = "silvercomet", name = "SILVER COMET", color = "#c9ced6" }

function Server.new(opts: Opts)
	return setmetatable({
		opts = opts,
		sets = {} :: { [number]: { string } }, -- pins in the clock so far
		notes = {} :: { [number]: number }, -- notes of the song so far
		flags = {} :: { [number]: { mask: number, at: number, x: number?, z: number? } },
		runs = {} :: { [number]: { ends: number, step: number, quit: boolean? } },
	}, Server)
end

local function near(p: any, x: number, y: number, z: number, reach: number?): boolean
	local r = reach or REACH
	return (x - p.x) ^ 2 + (y - p.y) ^ 2 + (z - p.z) ^ 2 < r * r
end

-- A player's state (nil until their side quests have loaded).
function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	local s = Vale.fromState(sq.state[userId])
	if not s.clock then
		s.set = table.clone(self.sets[userId] or {})
	end
	s.notes = if s.song then #Vale.SONG else self.notes[userId] or 0
	return s
end

local function hold(self: any, userId: number, id: string)
	local sq = self.opts.sideQuests
	sq:mark(userId, Vale.key(id), 1)
	if Vale.count(Vale.fromState(sq.state[userId])) >= #Vale.ORDER then
		sq:mark(userId, Vale.PINS_KEY, 1)
	end
end

local SPOTS: { [string]: any } = { ridge = Places.RIDGE_PIN, line = Places.LINE_PIN, steam = Caves.STEAM_PIN, lake = Places.LAKE_MARK }

-- An action from the player with their character's middle at (x, y, z): its result, or nil when it's
-- ignored. ("far": not there; "day": the lake's mark only shows after dark.)
function Server.act(self: any, userId: number, action: string, id: string, x: number, y: number, z: number): string?
	local s = self:state(userId)
	if not s then
		return nil
	end
	local sq = self.opts.sideQuests
	if action == "take" then
		local at = SPOTS[id]
		if not at or s.have[id] then
			return nil
		elseif not near(at, x, y, z) then
			return "far"
		elseif id == "lake" and not self.opts.night() then
			return "day"
		end
		hold(self, userId, id)
		return "took"
	elseif action == "place" then
		if not Vale.PINS[id] then
			return nil
		elseif not near(Places.CLOCK, x, y, z, 18) then
			return "far"
		end
		local result = Vale.place(s, id)
		self.sets[userId] = table.clone(s.set)
		if result == "open" then
			sq:mark(userId, Vale.CLOCK_KEY, 1)
		end
		return result
	elseif action == "press" then
		if not near(Wing.PIANO_PROMPT, x, y, z, 16) then
			return "far"
		end
		local result = Vale.press(s, id)
		self.notes[userId] = s.notes
		if result == "open" then
			sq:mark(userId, Vale.SONG_KEY, 1)
		end
		return if result == "no" then nil else result
	elseif action == "leave" then
		-- (LEAVE RACE, mid-drive: Server.drive ends it.)
		local run = self.runs[userId]
		if run then
			run.quit = true
		end
		return nil
	elseif action == "lever" then
		if not s.song or self.runs[userId] then
			return nil
		elseif not near(Caves.LEVER, x, y, z) then
			return "far"
		end
		return "go"
	end
	return nil
end

-- ---- Devil's Drop's flags --------------------------------------------------------------------------

-- A skier at (x, y, z) at time `now` (each frame): any flag they've just gone by, on the way from
-- where they were. The new mask when one was, else nil; all twelve in one run give the pin.
function Server.ski(self: any, userId: number, x: number, y: number, z: number, now: number): number?
	local f = self.flags[userId]
	if f and now - f.at > FLAG_MEMORY then
		f = nil
	end
	local px, pz = if f and f.x then f.x else x, if f and f.z then f.z :: number else z
	local mask = if f then f.mask else 0
	local from = if f then f.at else now
	local before = mask
	local dx, dz = x - px, z - pz
	local len = dx * dx + dz * dz
	-- (Picked up and put somewhere else: only where they are now counts.)
	if len > 60 * 60 then
		px, pz, dx, dz, len = x, z, 0, 0, 0
	end
	for k, q in Places.FLAGS do
		if math.abs(y - q.y) < 30 then
			local t = if len > 0 then math.clamp(((q.x - px) * dx + (q.z - pz) * dz) / len, 0, 1) else 0
			local ox, oz = q.x - px - dx * t, q.z - pz - dz * t
			if ox * ox + oz * oz < Places.FLAG_REACH ^ 2 then
				if k == 1 then
					-- (Back at the top: a new run.)
					if bit32.band(mask, 1) == 0 or mask > 1 then
						mask, from = 1, now
					end
				elseif bit32.band(mask, 1) == 1 then
					mask = bit32.bor(mask, bit32.lshift(1, k - 1))
				end
			end
		end
	end
	self.flags[userId] = { mask = mask, at = from, x = x, z = z }
	if mask == before then
		return nil
	end
	if mask == 2 ^ Places.FLAG_COUNT - 1 then
		local s = self:state(userId)
		if s and not s.have.drop then
			hold(self, userId, "drop")
		end
	end
	return mask
end

function Server.flagsOf(self: any, userId: number): number
	local f = self.flags[userId]
	return if f then f.mask else 0
end

-- ---- The drive out ---------------------------------------------------------------------------------

function Server.begin(self: any, userId: number, now: number): number
	local ends = now + WARM + Caves.ESCAPE_TIME
	self.runs[userId] = { ends = ends, step = 1 }
	return ends
end

function Server.racing(self: any, userId: number): boolean
	return self.runs[userId] ~= nil
end

-- The driver at (x, y, z) at time `now`, still at the Comet's wheel or not: "won", "late" or "left"
-- once it's over (and the run's gone), nil while it isn't.
function Server.drive(self: any, userId: number, x: number, y: number, z: number, atWheel: boolean, now: number): string?
	local run = self.runs[userId]
	if not run then
		return nil
	end
	local over: string? = nil
	local where = Caves.where(x, y, z)
	if run.quit or not atWheel or (where ~= "vault" and where ~= "tunnel") then
		over = "left"
	else
		if where == "tunnel" then
			local step = Caves.stepAt(x, y, z)
			-- (Along the way, not jumped to the end of it.)
			if step > run.step and step <= run.step + 12 then
				run.step = step
			end
		end
		if run.step >= #Caves.PATH - 3 then
			over = "won"
		elseif now > run.ends + LATE then
			over = "late"
		end
	end
	if over then
		self.runs[userId] = nil
		if over == "won" then
			self.opts.sideQuests:mark(userId, Vale.OUT_KEY, 1)
		end
	end
	return over
end

function Server.forget(self: any, userId: number)
	self.sets[userId] = nil
	self.notes[userId] = nil
	self.flags[userId] = nil
	self.runs[userId] = nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

export type LiveOpts = {
	sideQuests: any,
	night: () -> boolean,
	rentals: any, -- server/IslandRentals: give, giveBack, driven
	rentalOpts: any,
	walk: (Player) -> (), -- out of the car, on foot
}

function Server.start(remotes: Instance, opts: LiveOpts): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Snow = shared("Snowcrest")
	local self = Server.new(opts :: any)
	local rentals = opts.rentals
	local event = Instance.new("RemoteEvent")
	event.Name = "Vale"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function show(player: Player)
		local s = self:state(player.UserId)
		if s then
			local text = Vale.encode(s)
			if shown[player.UserId] ~= text then
				shown[player.UserId] = text
				player:SetAttribute("Vale", text)
			end
		end
	end
	-- Their middle over the ground at p, turned `yaw` (a character faces -z), the car with them.
	local function put(player: Player, x: number, y: number, z: number, yaw: number)
		local character, root = player.Character, rootOf(player)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and root and humanoid then
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(CFrame.new(x, y + humanoid.HipHeight + root.Size.Y / 2 + 0.3, z) * CFrame.Angles(0, yaw, 0))
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if type(action) ~= "string" or type(id) ~= "string" or #id > 8 then
			return
		end
		-- (The piano's played quicker than anything else is asked.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < (if action == "press" then 0.06 else 0.2) then
			return
		end
		last[player.UserId] = now
		local root = rootOf(player)
		if not root or (action == "lever" and (player:GetAttribute("Driving") == true or opts.rentalOpts.racing(player))) then
			return
		end
		local p = root.Position
		local ok, result = pcall(self.act, self, player.UserId, action, id, p.X, p.Y, p.Z)
		if not ok or result == nil then
			return
		end
		if action == "lever" and result == "go" then
			local C = Caves.CAR
			local at = Vector3.new(C.x, C.y + 0.2, C.z)
			if not rentals.give(player, Server.RIDE, CFrame.lookAt(at, at + Vector3.xAxis), opts.rentalOpts) then
				event:FireClient(player, "lever", "", "car")
				return
			end
			player:SetAttribute("ValeRun", self:begin(player.UserId, workspace:GetServerTimeNow()))
			event:FireClient(player, "escape", "", "go")
			return
		end
		show(player)
		event:FireClient(player, action, id, result)
	end)

	-- Each frame: the skiers' flags, and the drives out.
	RunService.Heartbeat:Connect(function()
		for _, player in Players:GetPlayers() do
			local id = player.UserId
			local run = self.runs[id]
			if run then
				local root = rootOf(player)
				local p = if root then root.Position else Vector3.zero
				local over = self:drive(id, p.X, p.Y, p.Z, root ~= nil and rentals.driven(player) == "comet", workspace:GetServerTimeNow())
				if over then
					player:SetAttribute("ValeRun", nil)
					show(player)
					event:FireClient(player, "escape", "", over)
					-- (Under the screen's white: out onto the snow in the Comet, or back by the lever on foot.)
					task.delay(0.55, function()
						if not player.Parent then
							return
						end
						if over == "won" then
							local o = Places.SNOUT_OUT
							put(player, o.x, o.y, o.z, Places.SNOUT_YAW)
						else
							player:SetAttribute("Rental", nil)
							if player:GetAttribute("Driving") == true then
								opts.walk(player)
							end
							local V = Caves.VAULT_AGAIN
							put(player, V.x, V.y - 3, V.z, V.yaw)
						end
					end)
				end
			elseif player:GetAttribute("Ski") ~= nil then
				local root = rootOf(player)
				local s = if root then self:state(id) else nil
				if root and s and not s.have.drop then
					local p = root.Position
					local mask = self:ski(id, p.X, p.Y, p.Z, os.clock())
					if mask then
						player:SetAttribute("ValeFlags", mask)
						local n = 0
						for k = 0, Places.FLAG_COUNT - 1 do
							n += bit32.band(bit32.rshift(mask, k), 1)
						end
						show(player)
						event:FireClient(player, "flags", "", tostring(n))
					end
				end
			elseif self.flags[id] then
				-- (Skis off: the run's over.)
				self.flags[id] = nil
				player:SetAttribute("ValeFlags", nil)
			end
		end
	end)

	-- Each second: the attribute once their quests have loaded; a Comet driven out of the resort (or
	-- the vault's, after the drive) handed back.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			if not shown[player.UserId] then
				show(player)
			end
			if player:GetAttribute("Rental") == "comet" and not self.runs[player.UserId] then
				local root = rootOf(player)
				if root and not Snow.near(root.Position.X, root.Position.Z, 120) then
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
