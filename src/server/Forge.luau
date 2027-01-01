--!strict
-- The Ember Forge on the server (shared/Forge has the rules, shared/ForgeRooms the rooms, client/Forge
-- draws them and asks). It checks they're really in the room they say they've finished, works the
-- furnaces' gates and the bellows' beat out for itself, runs the drive out, and saves every finished
-- room with their side quests (flags "forge.*") at once.
--
--   Forge  RemoteEvent  client -> server: ("done", "cooling") | ("gates", "10110") the levers that are over |
--                       ("pump", "312213") | ("tip", "") and ("poured", "") | ("wake", "") the Caldera, and
--                       ("leave", "") mid-drive |
--                       ("ashore", "") once the Caldera has set in the sea
--                       server -> client: (action, what was asked, result); ("escape", "", "go" | "won" |
--                       "late" | "left") as the drive out starts and ends.
--   Player attributes: Forge (shared/Forge encode); ForgeRun, the server time the lava's all the way up
--   the tube at while they're driving out; Rental = "caldera".

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Forge = shared("Forge")
local Rooms = shared("ForgeRooms")
local Eruption = shared("Eruption")

local Server = {}
Server.__index = Server

local LEAST = 14 -- seconds: the quickest the Cooling Hall can honestly be crossed
local WARM = 2.5 -- seconds to look round before the drive's time starts
local LATE = 0.6 -- behind the lava's front, for the network
Server.WARM = WARM
-- The Caldera, lent for the drive (server/IslandRentals builds it); theirs once they've splashed down.
Server.RIDE = { id = "caldera", model = "caldera", name = "CALDERA", color = "#ff5a1f" }
local REACH = 20 -- how near the way out, or the wheel, counts as being at it

export type Opts = { sideQuests: any } -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
type At = { lit: boolean, tip: number?, room: string?, since: number }

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, at = {} :: { [number]: At }, runs = {} :: { [number]: { ends: number, along: number, quit: boolean? } } }, Server)
end

function Server.state(self: any, userId: number): any
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return Forge.fromState(sq.state[userId])
end
function Server.spot(self: any, userId: number): At
	local p = self.at[userId]
	if not p then
		p = { lit = false, tip = nil, room = nil, since = 0 }
		self.at[userId] = p
	end
	return p
end

-- Which room they're in at time `now` (each second or so).
function Server.seen(self: any, userId: number, x: number, y: number, z: number, now: number)
	local room = Rooms.where(x, y, z)
	local p = self.at[userId]
	if room or p then
		p = self:spot(userId)
		if p.room ~= room then
			p.room, p.since, p.tip = room, now, nil
		end
	end
end

local function near(room: string, o: any, x: number, y: number, z: number, reach: number): boolean
	local w = Rooms.at(room, o.u, (o.y or 0) + 3, o.v)
	return (x - w.x) ^ 2 + (y - w.y) ^ 2 + (z - w.z) ^ 2 <= reach * reach
end

-- What the player asks with their middle at (x, y, z) at time `now` (`clock`: the time of day, for the week
-- the needle's drawing): the answer, nil to ignore it.
function Server.act(self: any, userId: number, action: string, arg: string, x: number, y: number, z: number, now: number, clock: number): string?
	local s = self:state(userId)
	local room = Rooms.where(x, y, z)
	if not s or not s.door or not room then
		return nil
	end
	self:seen(userId, x, y, z, now)
	if room == Forge.EXIT.id then
		if action == "leave" then
			-- (LEAVE RACE, mid-drive: Server.drive ends it.)
			local run = self.runs[userId]
			if run then
				run.quit = true
			end
			return nil
		elseif action ~= "wake" or s.done < #Forge.ROOMS or self.runs[userId] then
			return nil
		end
		return if near(room, Rooms.TUBE.CAR, x, y, z, 26) then "go" else "far"
	end
	-- (Rooms done before can be done again for fun; one can't be done before the ones that lead to it.)
	if s.done < Forge.INDEX[room] - 1 then
		return nil
	end
	local p = self:spot(userId)
	local function finish()
		self.opts.sideQuests:mark(userId, Forge.key(room), 1)
	end
	if action == "done" and room == "cooling" and arg == room then
		if not near(room, Rooms.OUT.cooling, x, y, z, REACH) or now - p.since < LEAST then
			return nil
		end
		finish()
		return "open"
	elseif action == "gates" and room == "furnaces" then
		if #arg ~= Forge.LEVERS or string.find(arg, "[^01]") then
			return nil
		end
		if Forge.lit(Forge.works(userId), arg) then
			p.lit = true
			return "lit"
		end
		return nil
	elseif action == "pump" and room == "furnaces" then
		if not p.lit or #arg ~= Eruption.BEATS or string.find(arg, "[^123]") then
			return nil
		end
		if arg ~= Forge.beat(userId, Eruption.week(clock)) then
			return "wrong"
		end
		finish()
		return "open"
	elseif action == "tip" and room == "pour" then
		if not near(room, Rooms.POUR.wheel, x, y, z, REACH) then
			return nil
		end
		p.tip = now
		return "go"
	elseif action == "poured" and room == "pour" then
		if not p.tip or now - p.tip < Forge.FILL - 1 or not near(room, Rooms.POUR.wheel, x, y, z, REACH) then
			return nil
		end
		p.tip = nil
		finish()
		return "open"
	end
	return nil
end

-- ---- The drive out ---------------------------------------------------------------------------------

function Server.begin(self: any, userId: number, now: number): number
	local ends = now + WARM + Rooms.TUBE.TIME
	self.runs[userId] = { ends = ends, along = 0 }
	return ends
end
function Server.racing(self: any, userId: number): boolean
	return self.runs[userId] ~= nil
end
-- The driver at (x, y, z) at time `now`, still at the Caldera's wheel or not: "won", "late" or "left"
-- once it's over (and the run's gone), nil while it isn't.
function Server.drive(self: any, userId: number, x: number, y: number, z: number, atWheel: boolean, now: number): string?
	local run = self.runs[userId]
	if not run then
		return nil
	end
	local T = Rooms.TUBE
	local over: string? = nil
	if run.quit or not atWheel or Rooms.where(x, y, z) ~= Forge.EXIT.id then
		over = "left"
	else
		local _, _, v = Rooms.into(Forge.EXIT.id, x, y, z)
		-- (Up the road, not jumped to the top of it.)
		if v > run.along and v <= run.along + 90 then
			run.along = v
		end
		if run.along >= T.END then
			over = "won"
		elseif Rooms.flood(now - (run.ends - T.TIME) - LATE) > run.along then
			over = "late"
		end
	end
	if over then
		self.runs[userId] = nil
		if over == "won" then
			self.opts.sideQuests:mark(userId, Forge.OUT_KEY, 1)
		end
	end
	return over
end

function Server.forget(self: any, userId: number)
	self.runs[userId] = nil
	self.at[userId] = nil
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
	local Island = shared("Island")
	local Places = shared("ForgePlaces")
	local rentals = opts.rentals
	local event = Instance.new("RemoteEvent")
	event.Name = "Forge"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function show(player: Player)
		local s = self:state(player.UserId)
		local text = if s then Forge.encode(s) else nil
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("Forge", text)
		end
	end
	-- Their feet at (x, y, z), turned `yaw` (a character faces -z), the car with them.
	local function put(player: Player, x: number, y: number, z: number, yaw: number)
		local character, root = player.Character, rootOf(player)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and root and humanoid then
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(CFrame.new(x, y + humanoid.HipHeight + root.Size.Y / 2 + 0.3, z) * CFrame.Angles(0, yaw, 0))
		end
	end
	-- Out of the sea after the splash: on foot on the sand, the lent car gone (theirs is in their garage).
	local afloat: { [number]: boolean } = {}
	local function ashore(player: Player)
		if not afloat[player.UserId] then
			return
		end
		afloat[player.UserId] = nil
		player:SetAttribute("Rental", nil)
		if player:GetAttribute("Driving") == true then
			opts.walk(player)
		end
		local S = Places.SHORE
		put(player, S.x, S.y, S.z, S.yaw)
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
		if action == "ashore" then
			ashore(player)
			return
		end
		local root = rootOf(player)
		if not root or (action == "wake" and (player:GetAttribute("Driving") == true or opts.rentalOpts.racing(player))) then
			return
		end
		local p = root.Position
		local ok, result = pcall(self.act, self, player.UserId, action, arg, p.X, p.Y, p.Z, now, os.time())
		if ok and action == "wake" and result == "go" then
			local C = Rooms.TUBE.CAR
			local w = Rooms.at(Forge.EXIT.id, C.u, C.y + 0.2, C.v)
			local at = Vector3.new(w.x, w.y, w.z)
			if not rentals.give(player, Server.RIDE, CFrame.lookAt(at, at + Vector3.new(math.sin(C.yaw), 0, math.cos(C.yaw))), opts.rentalOpts) then
				event:FireClient(player, "wake", "", "car")
				return
			end
			player:SetAttribute("ForgeRun", self:begin(player.UserId, workspace:GetServerTimeNow()))
			event:FireClient(player, "escape", "", "go")
		elseif ok and result ~= nil then
			show(player)
			event:FireClient(player, action, arg, result)
		end
	end)
	-- Each frame: the drives out.
	RunService.Heartbeat:Connect(function()
		for id in self.runs do
			local player = Players:GetPlayerByUserId(id)
			if not player then
				self.runs[id] = nil
				continue
			end
			local root = rootOf(player)
			local p = if root then root.Position else Vector3.zero
			local over = self:drive(id, p.X, p.Y, p.Z, root ~= nil and rentals.driven(player) == Server.RIDE.id, workspace:GetServerTimeNow())
			if over then
				player:SetAttribute("ForgeRun", nil)
				show(player)
				event:FireClient(player, "escape", "", over)
				-- (Under the screen's fade: out on the hillside the leap starts from, or back on foot by the cradle.)
				task.delay(0.55, function()
					if not player.Parent then
						return
					end
					if over == "won" then
						local L = Places.LAUNCH
						put(player, L.x, L.y, L.z, L.yaw)
						afloat[player.UserId] = true
						-- (Whatever happens to their screen on the way.)
						task.delay(Places.LEAP.time + 9, ashore, player)
					else
						player:SetAttribute("Rental", nil)
						if player:GetAttribute("Driving") == true then
							opts.walk(player)
						end
						local I = Rooms.IN.splash
						local w = Rooms.at("splash", I.u, I.y, I.v)
						put(player, w.x, w.y, w.z, math.pi)
					end
				end)
			end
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
			-- (Each time: outrunning the lava, server/Eruption's to mark, is what opens the door.)
			show(player)
			local root = rootOf(player)
			if root then
				local p = root.Position
				self:seen(player.UserId, p.X, p.Y, p.Z, os.clock())
				-- (The lent Caldera goes back once it's off the island: theirs is in their garage.)
				if player:GetAttribute("Rental") == Server.RIDE.id and not self.runs[player.UserId] and p.Y > -60 and (p.X - Island.X) ^ 2 + (p.Z - Island.Z) ^ 2 > 1500 ^ 2 then
					pcall(rentals.giveBack, player, opts.rentalOpts)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		shown[player.UserId] = nil
		afloat[player.UserId] = nil
		self:forget(player.UserId)
	end)
	return self
end

return Server
