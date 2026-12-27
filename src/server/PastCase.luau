--!strict
-- The 1955 mystery on the server (shared/PastCase has the clues and the answers, client/PastCase the
-- cards): that the player's in 1955 and really at the thing they're asking about, that they've found
-- what comes before it, and that the answer's right. What they find is kept with their side quests
-- ("past55.<id>") and shown to their client as the "PastCase" attribute.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Case = shared("PastCase")
local Run = shared("PastRun")
local Marks = shared("PastMarks")

local Server = {}
Server.__index = Server

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	at: (what: string, k: number?, x: number, y: number, z: number) -> boolean, -- are they there?
	riding: ((userId: number) -> boolean)?, -- are they in the Tomorrow?
}

function Server.new(opts: Opts)
	return setmetatable({
		opts = opts,
		boards = {} :: { [number]: { seed: number, from: number } }, -- a go at the switchboard under way
		goes = {} :: { [number]: number },
		trails = {} :: { [number]: number }, -- when they set off after the truck
		races = {} :: { [number]: number }, -- when they set off for the square
	}, Server)
end

function Server.state(self: any, userId: number): { [string]: number }?
	local sq = self.opts.sideQuests
	return if sq.loaded[userId] then sq.state[userId] or {} else nil
end

function Server.encode(self: any, userId: number): string?
	local st = self:state(userId)
	return if st then Case.encode(st) else nil
end

-- An answer from someone in 1955 at (x, y, z): its result, or nil when it's ignored.
--   met            Dottie's told them about it: "ok"
--   truck k        truck k's tyres held against the marks: "right" | "wrong"
--   songs "a-b-c"  played on the jukebox: "right" | "wrong"
--   reel "..."     the newsreel spliced in this order: "right" | "wrong"
--   prints "..."   the photographs pegged up in this order: "right" | "wrong"
--   sit            down at the switchboard: "ok" and the go's seed
--   board "..."    the lines they plugged in: "right" | "wrong"
--   mend           the aerial's cable, at the top of the mast: "right"
--   safe "a-b-c"   the numbers they stopped the safe's dial at: "right" | "wrong"
--   trail          behind the ice truck as it leaves Steele's gates: "ok"
--   trailed        it's turned in at the cannery, and they're still behind it: "right"
--   wake           the Tomorrow's engine, in the cannery: "right" (and they're off in her)
--   run            another go at the race: "ok"
--   raced          at the square in her in time: "right" | "wrong"
--   accuse "a:b-c-d" the thief and three proofs, from the stage: "right" | "wrong"
--   ride           into her on Main Street, to go home: "ok"
--   neon k         the diner's tubes, from Sal's easel (shared/PastMarks): "ok"
--   plant          the sapling, in its hole: "ok"
--   sign           their name, in the wet cement: "ok"
--   june           Nana June's told them about it (in today's Velora): "ok"
--   air "a-b-c-d"  the pieces of tape they kept: "right" | "wrong"
function Server.act(self: any, userId: number, action: string, a: any, x: number, y: number, z: number, now: number): (string?, number?)
	local st = self:state(userId)
	if not st then
		return nil
	end
	local function at(what: string, k: number?): boolean
		return self.opts.at(what, k, x, y, z)
	end
	local function found(id: string): string
		self.opts.sideQuests:mark(userId, Case.key(id), 1)
		return "right"
	end
	if action == "june" then
		if not at("june") then
			return nil
		end
		self.opts.sideQuests:mark(userId, Case.key("june"), 1)
		return "ok"
	elseif action == "met" then
		if Case.has(st, "met") or not at("dottie") then
			return nil
		end
		found("met")
		return "ok"
	elseif not Case.has(st, "met") then
		return nil
	end
	-- What they leave behind them: any time once they know Dottie, the neon as often as they like.
	if action == "neon" then
		if type(a) ~= "number" or not Marks.NEON[a] or not at("neon") then
			return nil
		end
		self.opts.sideQuests:mark(userId, Marks.KEYS.neon, Marks.nextNeon(st[Marks.KEYS.neon], a))
		return "ok"
	elseif action == "plant" or action == "sign" then
		local id = if action == "plant" then "oak" else "name"
		if not at(if action == "plant" then "sapling" else "cement") or not self.opts.sideQuests:mark(userId, Marks.KEYS[id], 1) then
			return nil
		end
		return "ok"
	end
	local step = Case.STEPS[Case.at(st)]
	if action == "truck" then
		if step ~= "works" or type(a) ~= "number" or not Case.TRUCKS[a] or not at("truck", a) then
			return nil
		end
		return if a == Case.RIGHT_TRUCK then found("works") else "wrong"
	elseif action == "songs" then
		if step ~= "diner" or not at("jukebox") then
			return nil
		end
		local right = Case.songsRight(userId, a)
		return if right == nil then nil elseif right then found("diner") else "wrong"
	elseif action == "reel" then
		if step ~= "film" or not at("reel") then
			return nil
		end
		local right = Case.reelRight(a)
		return if right == nil then nil elseif right then found("film") else "wrong"
	elseif action == "prints" then
		if step ~= "photos" or not at("darkroom") then
			return nil
		end
		local right = Case.photosRight(a)
		return if right == nil then nil elseif right then found("photos") else "wrong"
	elseif action == "sit" then
		if step ~= "calls" or not at("switchboard") then
			return nil
		end
		-- (Another set of calls every time they sit down.)
		local go = (self.goes[userId] or 0) + 1
		self.goes[userId] = go
		local seed = (math.abs(userId) * 7 + go * 131) % 100003
		self.boards[userId] = { seed = seed, from = now }
		return "ok", seed
	elseif action == "board" then
		local b = self.boards[userId]
		if step ~= "calls" or not b or not at("switchboard") then
			return nil
		end
		local right = Case.boardRight(b.seed, a)
		if right == nil then
			return nil
		end
		self.boards[userId] = nil
		return if right and now - b.from >= Case.BOARD_TIME then found("calls") else "wrong"
	elseif action == "mend" then
		return if step == "mast" and at("aerial") then found("mast") else nil
	elseif action == "air" then
		if step ~= "radio" or not at("tape") then
			return nil
		end
		local right = Case.cutRight(a)
		return if right == nil then nil elseif right then found("radio") else "wrong"
	elseif action == "safe" then
		if step ~= "safe" or not at("safe") then
			return nil
		end
		local right = Case.comboRight(userId, a)
		return if right == nil then nil elseif right then found("safe") else "wrong"
	elseif action == "trail" then
		if step ~= "tail" or not at("gates") then
			return nil
		end
		self.trails[userId] = self.trails[userId] or now
		return "ok"
	elseif action == "trailed" then
		local from = self.trails[userId]
		if step ~= "tail" or not from or now - from < Run.TRAIL_TIME * 0.8 or not at("trailed") then
			return nil
		end
		self.trails[userId] = nil
		return found("tail")
	elseif action == "wake" then
		if step ~= "free" or not at("tomorrow") then
			return nil
		end
		self.races[userId] = now
		return found("free")
	elseif action == "run" then
		-- (From the cannery, or from wherever the last go at it ended.)
		if step ~= "race" or not (self.races[userId] or at("tomorrow")) then
			return nil
		end
		self.races[userId] = now
		return "ok"
	elseif action == "raced" then
		local from = self.races[userId]
		if step ~= "race" or not from or not at("square") or not self:riding(userId) then
			return nil
		end
		local took = now - from
		return if took >= Run.LEAST and took <= Run.TIME + Run.GRACE then found("race") else "wrong"
	elseif action == "accuse" then
		if step ~= "stage" or not at("stage") then
			return nil
		end
		local right = Case.accuseRight(a)
		return if right == nil then nil elseif right then found("stage") else "wrong"
	elseif action == "ride" then
		return if step == "home" and at("start") then "ok" else nil
	end
	return nil
end

function Server.riding(self: any, userId: number): boolean
	return self.opts.riding == nil or self.opts.riding(userId)
end
-- Home to today down Main Street in the Tomorrow, fast enough (server/Past has seen it): true the
-- once, when that's the end of the mystery.
function Server.home(self: any, userId: number): boolean
	local st = self:state(userId)
	if not st or Case.STEPS[Case.at(st)] ~= "home" then
		return false
	end
	-- (And June's word with them, if they found the road without her: the quest starts from it.)
	self.opts.sideQuests:mark(userId, Case.key("june"), 1)
	self.opts.sideQuests:mark(userId, Case.key("home"), 1)
	return true
end
-- They've got to 1955.
function Server.arrived(self: any, userId: number)
	self.opts.sideQuests:mark(userId, Case.key("in"), 1)
end

function Server.forget(self: any, userId: number)
	self.boards[userId] = nil
	self.goes[userId] = nil
	self.trails[userId] = nil
	self.races[userId] = nil
end

-- Whether (x, y, z) is at one of the case's places: a truck by its number, or one of Clues.SPOTS.
function Server.at(what: string, k: number?, x: number, y: number, z: number): boolean
	local Past, Places, Clues = shared("Past"), shared("PastPlaces"), shared("PastClues")
	if what == "june" then
		local jx, jy, jz = shared("OldTown").june()
		return (x - jx) ^ 2 + (z - jz) ^ 2 < (Clues.REACH + 4) ^ 2 and math.abs(y - jy) < 14
	end
	local a, b = Past.toTown(x, z)
	local pa, pb, py
	if what == "truck" then
		for _, t in shared("PastLife").parked() do
			if t.truck == k then
				pa, pb, py = t.a, t.b, 0
			end
		end
	elseif what == "trailed" then
		pa, pb = Run.point(Run.TRAIL, Run.TRAIL.length)
		py = 0
	else
		pa, pb, py = Places.clue(what)
	end
	if not pa then
		return false
	end
	-- (Standing up is about 3 over the floor; the projector room's a storey over the Bijou's seats.)
	local reach = if what == "trailed" then Run.FAR + 20 else Clues.WIDE[what] or Clues.REACH + 3
	return (a - pa) ^ 2 + (b - pb) ^ 2 <= reach ^ 2 and math.abs(y - Past.Y - py) < 14
end

-- ---- In Roblox ------------------------------------------------------------------------------------

--   PastCase  RemoteEvent  client -> server: (action, a), see act above; server -> client:
--             (action, a, result, seed)
--   Player attribute PastCase = Case.encode of what they've found.
export type LiveOpts = {
	sideQuests: any,
	rentals: any, -- server/IslandRentals: give, driven
	rentalOpts: any,
	walk: (Player) -> (), -- out of the car, on foot
}
function Server.start(remotes: Instance, opts: LiveOpts): any
	local Players = game:GetService("Players")
	local Past, Trip, Places = shared("Past"), shared("PastTrip"), shared("PastPlaces")
	local self = Server.new({
		sideQuests = opts.sideQuests,
		at = Server.at,
		riding = function(userId: number): boolean
			local player = Players:GetPlayerByUserId(userId)
			return player ~= nil and opts.rentals.driven(player) == Trip.TOMORROW.id
		end,
	})
	if not Past.OPEN then
		return self
	end
	-- Into the Tomorrow at (a, b) of the town, facing `yaw`. False if she couldn't be made.
	local function lend(player: Player, a: number, b: number, yaw: number): boolean
		local x, z = Past.toWorld(a, b)
		local at = Vector3.new(x, Past.Y + 0.2, z)
		return opts.rentals.give(player, Trip.TOMORROW, CFrame.lookAt(at, at + Vector3.new(math.sin(yaw), 0, math.cos(yaw))), opts.rentalOpts)
	end
	local RunService = game:GetService("RunService")
	local event = Instance.new("RemoteEvent")
	event.Name = "PastCase"
	event.Parent = remotes
	local TODAY: { [string]: boolean } = { june = true } -- (asked in today's Velora)
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}
	local marked: { [number]: string } = {}

	local function show(player: Player)
		local text = self:encode(player.UserId)
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("PastCase", text)
		end
		local st = self:state(player.UserId)
		local marks = if st then Marks.encode(st) else nil
		if marks and marked[player.UserId] ~= marks then
			marked[player.UserId] = marks
			player:SetAttribute("PastMarks", marks)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, a: any)
		if type(action) ~= "string" or #action > 8 or (a ~= nil and type(a) ~= "string" and type(a) ~= "number") then
			return
		end
		if type(a) == "string" and #a > 32 then
			return
		end
		-- (A few a second at most, and only from 1955.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.2 or (player:GetAttribute("InPast") ~= true and not TODAY[action]) then
			return
		end
		last[player.UserId] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local p = root.Position
		local ok, result: any, seed = pcall(self.act, self, player.UserId, action, a, p.X, p.Y, p.Z, now)
		if not ok then
			warn(`1955 mystery: {result}`)
			return
		end
		if result ~= nil then
			show(player)
			local ra, rb, ryaw = Run.point(Run.RACE, 0)
			if (action == "wake" and result == "right") or (action == "run" and result == "ok") then
				if not lend(player, ra, rb, ryaw) then
					result = "car"
				end
			elseif action == "ride" and result == "ok" then
				local ga, gb = Places.clue("start")
				if not lend(player, ga, gb, math.pi / 2) then
					result = "car"
				end
			elseif action == "raced" and result == "right" then
				player:SetAttribute("Rental", nil)
				opts.walk(player)
			end
			event:FireClient(player, action, a, result, seed)
		end
	end)

	-- (The attribute once their quests have loaded.)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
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
		marked[player.UserId] = nil
		self:forget(player.UserId)
	end)
	return self
end

return Server
