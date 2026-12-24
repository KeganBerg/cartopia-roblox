--!strict
-- Build-your-own race tracks on the server (Kegan's pick, 2026-12-24: "Build it as shown"). The
-- pieces, the lap walk and the stages are in shared/TrackKit, the Lab building in shared/TrackLab,
-- the builder screen and test drives in client/TrackLab.
--
-- Each player's tracks are kept in their own DataStore, "Tracks_v1", under "u_<user id>", never
-- in the town save: { v = 1, extra = bool, slots = { [i] = slot } } where a slot is
--   { p = TrackKit.encode string, a = first name word, b = second word, th = theme,
--     ok = a clean lap has been driven on exactly these pieces, best = best test lap (ms), t = saved }
-- A record that fails to load is never written over: the builder stays shut ("store") until it
-- loads. Every change goes through UpdateAsync on the stored record, checked again there.
--
-- Stages: tracks are driven far off the map (TrackKit.stage), each player who opens the builder
-- gets one of TrackKit.STAGES to themselves until they shut it. Every client builds the stage
-- itself (client/TrackLab, shared/TrackStage): the car is the client's, so it drives on what that
-- client has drawn. The server times the laps from where the car is: every checkpoint in order
-- (with its height, so a bridge can't stand in for the road under it), then the line, never
-- quicker than TrackKit.minLap. A jump bigger than any car can drive in a tick (a reset, a warp)
-- throws the lap away.
--
-- Remote (in ReplicatedStorage.Cartopia):
--   TrackLab  RemoteEvent  client -> server: ("open")                    the builder (at the table)
--                                            ("save", slot, p, a, b, th) keep a slot
--                                            ("bin", slot)               empty a slot
--                                            ("test", slot)              drive a saved slot
--                                            ("stop")                    back to the builder
--                                            ("close")                   shut the builder
--                                            ("gone")                    left the stage another way
--                          server -> client: { op = "rec", rec, stage }  the record (and stage)
--                                            { op = "no", why }
--                                            { op = "drive", slot, stage } in the car on the grid
--                                            { op = "line" } / { op = "lap", ms, best, clean }
--                                            { op = "closed" }
-- The pure part (Server.new and its methods) runs in the tests with an in-memory store.

local roblox: any = (getfenv(1) :: any).game
local Shared = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local TrackKit = (if Shared then require(Shared:WaitForChild("TrackKit")) else (require :: any)("../shared/TrackKit")) :: any

local Server = {}
Server.__index = Server

Server.STORE = "Tracks_v1"
Server.REMOTE = "TrackLab"
Server.GAP = 0.4 -- seconds between two saves by one player
Server.JUMP = 200 -- studs in one tick (10 a second) no car drives: a reset or a warp
Server.HEIGHT = TrackKit.LEVEL * 0.6 -- a checkpoint's reach up and down

export type Slot = { p: string, a: number, b: number, th: string, ok: boolean, best: number?, t: number }
export type Rec = { v: number, extra: boolean, slots: { [number]: Slot } }

export type Mods = {
	now: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
}

type Test = {
	slot: number,
	stage: number,
	pieces: string,
	line: any,
	cps: { any },
	next: number,
	started: number?,
	min: number,
	last: { number }?,
	lastT: number?,
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: Rec },
		stages: { [number]: number }, -- user id -> stage
		taken: { [number]: number }, -- stage -> user id
		tests: { [number]: Test },
		last: { [number]: number },
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, stages = {}, taken = {}, tests = {}, last = {} }, Server)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

local function isTheme(th: any): boolean
	return table.find(TrackKit.THEMES, th) ~= nil
end

local function word(v: any, list: { string }): number?
	if type(v) ~= "number" or v ~= v or v % 1 ~= 0 or v < 1 or v > #list then
		return nil
	end
	return v
end

-- A slot as stored, checked; nil if it isn't one.
local function cleanSlot(s: any): Slot?
	if type(s) ~= "table" then
		return nil
	end
	local pieces = TrackKit.decode(s.p)
	if not pieces or not TrackKit.valid(pieces) then
		return nil
	end
	local a, b = word(s.a, TrackKit.WORDS_A), word(s.b, TrackKit.WORDS_B)
	return {
		p = s.p,
		a = a or 1,
		b = b or 1,
		th = if isTheme(s.th) then s.th else "raceway",
		ok = s.ok == true,
		best = if type(s.best) == "number" and s.best > 0 then math.floor(s.best) else nil,
		t = if type(s.t) == "number" then s.t else 0,
	}
end

-- A record as stored (nil: a new player), checked.
function Server.clean(raw: any): Rec
	local rec: Rec = { v = 1, extra = false, slots = {} }
	if type(raw) ~= "table" then
		return rec
	end
	rec.extra = raw.extra == true
	if type(raw.slots) == "table" then
		for i = 1, TrackKit.SLOTS + TrackKit.EXTRA_SLOTS do
			local s = cleanSlot(raw.slots[i] or raw.slots[tostring(i)])
			if s then
				rec.slots[i] = s
			end
		end
	end
	return rec
end

-- How many slots the record may use.
function Server.slotCount(rec: Rec): number
	return TrackKit.SLOTS + (if rec.extra then TrackKit.EXTRA_SLOTS else 0)
end

-- What the client is sent (slot keys as strings, so it crosses the remote as one table).
function Server.view(rec: Rec): any
	local slots = {}
	for i, s in rec.slots do
		slots[tostring(i)] = s
	end
	return { extra = rec.extra, count = Server.slotCount(rec), slots = slots }
end

-- Reads the player's record (once per visit). false if the store failed (and nothing is kept, so
-- nothing can be written over it).
function Server.load(self: Server, userId: number): boolean
	if self.recs[userId] then
		return true
	end
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	self.recs[userId] = Server.clean(raw)
	return true
end

function Server.record(self: Server, userId: number): Rec?
	return self.recs[userId]
end

-- Moves the stored record on with fn (given a cleaned copy, returning why not or nil), then keeps
-- the result. Returns the record, or nil and why ("store" when the store failed or never loaded).
local function change(self: Server, userId: number, fn: (rec: Rec) -> string?): (Rec?, string?)
	if not self.recs[userId] then
		return nil, "store"
	end
	local why: string? = nil
	local out: Rec? = nil
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local rec = Server.clean(old)
		why = fn(rec)
		if why then
			out = nil
			return nil
		end
		out = rec
		return rec
	end)
	if not ok then
		return nil, "store"
	end
	if why then
		return nil, why
	end
	if out then
		self.recs[userId] = out
	end
	return out, nil
end

local function tooSoon(self: Server, userId: number): boolean
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Server.GAP then
		return true
	end
	self.last[userId] = t
	return false
end

-- Keeps a track in a slot. Changed pieces need a new clean lap before they can be shared.
-- Returns the record, or nil and why ("slow down", "slot", "pieces", "name", "theme", "store").
function Server.save(self: Server, userId: number, slot: any, p: any, a: any, b: any, th: any): (Rec?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local pieces = TrackKit.decode(p)
	if not pieces or #pieces == 0 or not TrackKit.valid(pieces) then
		return nil, "pieces"
	end
	local wa, wb = word(a, TrackKit.WORDS_A), word(b, TrackKit.WORDS_B)
	if not wa or not wb then
		return nil, "name"
	end
	if not isTheme(th) then
		return nil, "theme"
	end
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 then
		return nil, "slot"
	end
	-- (Never while that slot is being driven: its lap would be timed on other pieces.)
	local t = self.tests[userId]
	if t and t.slot == slot and t.pieces ~= p then
		return nil, "driving"
	end
	return change(self, userId, function(rec: Rec): string?
		if slot > Server.slotCount(rec) then
			return "slot"
		end
		local was = rec.slots[slot]
		local same = was ~= nil and was.p == p
		rec.slots[slot] = {
			p = p,
			a = wa,
			b = wb,
			th = th,
			ok = same and was.ok,
			best = if same then was.best else nil,
			t = self.mods.now(),
		}
		return nil
	end)
end

-- Empties a slot.
function Server.bin(self: Server, userId: number, slot: any): (Rec?, string?)
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 then
		return nil, "slot"
	end
	if self.tests[userId] and self.tests[userId].slot == slot then
		return nil, "driving"
	end
	return change(self, userId, function(rec: Rec): string?
		if not rec.slots[slot] then
			return "empty"
		end
		rec.slots[slot] = nil
		return nil
	end)
end

-- The player's stage (given one now if they have none). nil when every stage is taken.
function Server.stage(self: Server, userId: number): number?
	local have = self.stages[userId]
	if have then
		return have
	end
	for i = 1, TrackKit.STAGES do
		if not self.taken[i] then
			self.taken[i] = userId
			self.stages[userId] = i
			return i
		end
	end
	return nil
end

function Server.freeStage(self: Server, userId: number)
	local i = self.stages[userId]
	if i then
		self.taken[i] = nil
		self.stages[userId] = nil
	end
	self.tests[userId] = nil
end

-- Starts a test drive of a saved slot: where the car goes (grid studs: the first grid box) and the
-- stage, or nil and why ("store", "empty", "open", "stage").
function Server.test(self: Server, userId: number, slot: any): (any, string?)
	local rec = self.recs[userId]
	if not rec then
		return nil, "store"
	end
	local s = if type(slot) == "number" then rec.slots[slot] else nil
	if not s then
		return nil, "empty"
	end
	local pieces = TrackKit.decode(s.p)
	if not pieces then
		return nil, "empty"
	end
	local walk = TrackKit.walk(pieces)
	if not walk.closed or walk.problem then
		return nil, "open"
	end
	local stage = self:stage(userId)
	if not stage then
		return nil, "stage"
	end
	local line = TrackKit.line(pieces, walk)
	local cps = TrackKit.checkpoints(line, 1)
	self.tests[userId] = {
		slot = slot :: number,
		stage = stage,
		pieces = s.p,
		line = line,
		cps = cps,
		next = #cps, -- first the line itself (the grid is behind it)
		started = nil,
		min = TrackKit.minLap(line),
		last = nil,
	}
	return { grid = TrackKit.grid(line)[1], stage = stage }, nil
end

function Server.testing(self: Server, userId: number): boolean
	return self.tests[userId] ~= nil
end

function Server.stop(self: Server, userId: number)
	self.tests[userId] = nil
end

-- Whether the car went over checkpoint cp (a line across the road, r either side of its middle)
-- moving from a to b, and how far along a -> b (0..1) it was when it did.
local function crossed(a: { number }, b: { number }, cp: any, r: number): (boolean, number)
	if math.abs((a[2] + b[2]) / 2 - cp.y) > Server.HEIGHT + 4 then
		return false, 0
	end
	local da = (a[1] - cp.x) * cp.dx + (a[3] - cp.z) * cp.dz
	local db = (b[1] - cp.x) * cp.dx + (b[3] - cp.z) * cp.dz
	if not (da < 0 and db >= 0) then
		return false, 0
	end
	local f = da / (da - db)
	local x, z = a[1] + (b[1] - a[1]) * f, a[3] + (b[3] - a[3]) * f
	local side = (x - cp.x) * -cp.dz + (z - cp.z) * cp.dx
	return math.abs(side) <= r, f
end

-- One look at a test drive: the car at (x, y, z) (grid studs: world minus the stage's corner, feet
-- height) at time t (s). Returns "line" when the lap clock starts, or "lap", ms when a clean lap
-- is done (kept on the slot: ok, and best if it's the best), or nil.
function Server.step(self: Server, userId: number, x: number, y: number, z: number, t: number): (string?, number?)
	local test = self.tests[userId]
	if not test then
		return nil
	end
	local was, wasT = test.last, test.lastT or t
	local at = { x, y, z }
	test.last = at
	test.lastT = t
	if not was then
		return nil
	end
	if math.sqrt((x - was[1]) ^ 2 + (y - was[2]) ^ 2 + (z - was[3]) ^ 2) > Server.JUMP then
		-- A reset or a warp: that lap doesn't count. Wait for the line again.
		test.next = #test.cps
		test.started = nil
		return nil
	end
	local cp = test.cps[test.next]
	local over, f = crossed(was, at, cp, TrackKit.RADIUS)
	if not over then
		return nil
	end
	-- (The moment it went over, between the two looks.)
	t = wasT + (t - wasT) * f
	if test.next < #test.cps then
		test.next += 1
		return nil
	end
	-- Over the line.
	test.next = 1
	local started = test.started
	test.started = t
	if not started then
		return "line"
	end
	local lap = t - started
	if lap < test.min then
		return "line"
	end
	local ms = math.floor(lap * 1000 + 0.5)
	local rec = self.recs[userId]
	local s = rec and rec.slots[test.slot]
	if s and s.p == test.pieces and (not s.ok or not s.best or ms < s.best) then
		local slot, pieces = test.slot, test.pieces
		change(self, userId, function(r: Rec): string?
			local now = r.slots[slot]
			if not now or now.p ~= pieces then
				return "changed"
			end
			now.ok = true
			if not now.best or ms < now.best then
				now.best = ms
			end
			return nil
		end)
	end
	return "lap", ms
end

function Server.forget(self: Server, userId: number)
	self:freeStage(userId)
	self.recs[userId] = nil
	self.last[userId] = nil
end

-- ── On a Roblox server ──────────────────────────────────────────────────────────────────────

export type RobloxMods = {
	remotes: Instance,
	world: Instance?,
	place: (player: Player, cf: CFrame) -> boolean, -- in their car at cf (init.server placeInCar)
	unseat: (player: Player) -> (), -- out of the car
	busy: (player: Player) -> boolean, -- in a race or a heist: no builder now
}

function Server.start(mods: RobloxMods): Server
	local Players = game:GetService("Players")
	local DataStoreService = game:GetService("DataStoreService")
	local RunService = game:GetService("RunService")
	local Lab = require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackLab")) :: any
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Server.STORE)
	end)
	local memory: { [string]: any } = {}
	local self = Server.new({
		now = os.clock,
		read = function(key: string): any
			if not store then
				return memory[key]
			end
			local ok, v = pcall(function()
				return store:GetAsync(key)
			end)
			if not ok then
				return false
			end
			return v
		end,
		update = function(key: string, fn: (any) -> any): boolean
			if not store then
				local v = fn(memory[key])
				if v ~= nil then
					memory[key] = v
				end
				return true
			end
			return (pcall(function()
				store:UpdateAsync(key, fn)
			end))
		end,
	})
	local remote = Instance.new("RemoteEvent")
	remote.Name = Server.REMOTE
	remote.Parent = mods.remotes

	-- The Lab building beside the Hub Circuit's pits, with its blueprint table.
	local folder = Instance.new("Folder")
	folder.Name = "TrackLab"
	pcall(Lab.build, folder)
	folder.Parent = workspace

	-- Who has the builder open.
	local open: { [Player]: boolean } = {}
	local function send(player: Player, msg: any)
		remote:FireClient(player, msg)
	end
	local function sendRec(player: Player)
		local rec = self:record(player.UserId)
		if rec then
			send(player, { op = "rec", rec = Server.view(rec), stage = self.stages[player.UserId], driving = self:testing(player.UserId) })
		end
	end
	local function backToLab(player: Player)
		mods.unseat(player)
		local character = player.Character
		if character then
			pcall(function()
				player:RequestStreamAroundAsync(Lab.BACK.Position, 5)
			end)
			character:PivotTo(Lab.BACK)
		end
	end
	local function near(player: Player): boolean
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false
		end
		local d = root.Position - Lab.TABLE.Position
		return Vector3.new(d.X, 0, d.Z).Magnitude < Lab.REACH + 12
	end

	local loading: { [number]: boolean } = {}
	local function ensureLoaded(player: Player): boolean
		if self:record(player.UserId) then
			return true
		end
		if loading[player.UserId] then
			return false
		end
		loading[player.UserId] = true
		local ok = false
		for attempt = 1, 3 do
			if self:load(player.UserId) then
				ok = true
				break
			end
			if attempt < 3 then
				task.wait(3)
			end
		end
		loading[player.UserId] = nil
		return ok
	end

	remote.OnServerEvent:Connect(function(player: Player, op: any, a1: any, a2: any, a3: any, a4: any, a5: any)
		local id = player.UserId
		if op == "open" then
			if not near(player) then
				return send(player, { op = "no", why = "far" })
			end
			if mods.busy(player) then
				return send(player, { op = "no", why = "busy" })
			end
			if not ensureLoaded(player) then
				return send(player, { op = "no", why = "store" })
			end
			if not self:stage(id) then
				return send(player, { op = "no", why = "stage" })
			end
			open[player] = true
			sendRec(player)
		elseif not open[player] then
			return
		elseif op == "save" then
			local _, why = self:save(id, a1, a2, a3, a4, a5)
			if why then
				send(player, { op = "no", why = why })
			end
			sendRec(player)
		elseif op == "bin" then
			local _, why = self:bin(id, a1)
			if why then
				send(player, { op = "no", why = why })
			end
			sendRec(player)
		elseif op == "test" then
			if self:testing(id) then
				return
			end
			local go, why = self:test(id, a1)
			if not go then
				return send(player, { op = "no", why = why })
			end
			local ox, oy, oz = TrackKit.stage(go.stage)
			local g = go.grid
			local at = Vector3.new(ox + g.x, oy + g.y + 0.5, oz + g.z)
			task.spawn(function()
				if mods.place(player, CFrame.lookAt(at, at + Vector3.new(g.dx, 0, g.dz))) then
					send(player, { op = "drive", slot = a1, stage = go.stage })
				else
					self:stop(id)
					send(player, { op = "no", why = "car" })
				end
			end)
		elseif op == "stop" then
			if self:testing(id) then
				self:stop(id)
				backToLab(player)
			end
			sendRec(player)
		elseif op == "gone" then
			-- (Driven or warped off the stage: the drive and the builder end where they are.)
			open[player] = nil
			self:freeStage(id)
			send(player, { op = "closed" })
		elseif op == "close" then
			local wasTesting = self:testing(id)
			open[player] = nil
			self:freeStage(id)
			if wasTesting then
				backToLab(player)
			end
			send(player, { op = "closed" })
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		open[player] = nil
		self:forget(player.UserId)
	end)

	-- Ten times a second: every test drive's laps.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local t = os.clock()
		for player in open do
			local test = self.tests[player.UserId]
			if not test then
				continue
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or player:GetAttribute("Driving") ~= true then
				continue
			end
			local ox, oy, oz = TrackKit.stage(test.stage)
			local p = root.Position
			-- (Feet height: the car's floor, about the road's top.)
			local what, ms = self:step(player.UserId, p.X - ox, p.Y - oy - 3, p.Z - oz, t)
			if what == "line" then
				send(player, { op = "line" })
			elseif what == "lap" then
				local rec = self:record(player.UserId)
				local s = rec and rec.slots[test.slot]
				send(player, { op = "lap", ms = ms, best = s and s.best, clean = true })
				sendRec(player)
			end
		end
	end)
	return self
end

return Server
