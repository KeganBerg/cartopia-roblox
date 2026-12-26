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
--                                            ("share", slot)             share a clean-lapped slot
--                          server -> client: { op = "rec", rec, stage }  the record (and stage)
--                                            { op = "shared", slot, code } its 5-letter code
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
Server.live = nil :: any -- the running server's (Server.start), for Modes/Track
Server.PUB_STORE = "TrackPub_v1" -- shared tracks by code
Server.BOARD_STORE = "TrackBoard_v1" -- the gallery's ordered lists: _new, _top, _hot_<week>, _wk_<week>
Server.OWED_STORE = "TrackOwed_v1" -- what makers have earned (Server.owe)
Server.REMOTE = "TrackLab"
Server.GAP = 0.4 -- seconds between two saves by one player
Server.JUMP = 200 -- studs in one tick (10 a second) no car drives: a reset or a warp
Server.HEIGHT = TrackKit.LEVEL * 0.6 -- a checkpoint's reach up and down

-- code: the track's share code once shared; g: the best clean lap's path (the maker's ghost).
export type Slot = { p: string, a: number, b: number, th: string, ok: boolean, best: number?, t: number, code: string?, g: string? }
-- rated: the stars this player gave each shared track; day, wins: wins paid today (part 3's cap).
export type Rec = { v: number, extra: boolean, slots: { [number]: Slot }, rated: { [string]: number }, day: number, wins: number }

export type Mods = {
	now: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	-- Shared tracks (Server.share): the published copy by code, "TrackPub_v1".
	pubRead: ((code: string) -> any)?,
	pubUpdate: ((code: string, fn: (old: any) -> any) -> boolean)?,
	-- The gallery's lists (ordered stores): put a code on a board, read a board's top n.
	rank: ((board: string, code: string, value: number) -> ())?,
	ranks: ((board: string, n: number) -> { { key: string, value: number } }?)?,
	-- A player's Roblox friends (user ids), for FRIENDS.
	friends: ((userId: number) -> { number })?,
	random: ((lo: number, hi: number) -> number)?,
	clock: (() -> number)?, -- the real time (os.time): days and weeks
	-- What a maker is owed from races on their tracks (part 3), "TrackOwed_v1": coins and gems
	-- waiting to be paid, races by others, weeks won. Its own store, so a race in another server
	-- never writes over the maker's record.
	owedUpdate: ((userId: number, fn: (old: any) -> any) -> any)?,
	-- Coins and gems into a player's game (false if their game isn't open here), gems out of it
	-- (false if they haven't enough).
	pay: ((userId: number, coins: number, gems: number) -> boolean)?,
	spend: ((userId: number, gems: number) -> boolean)?,
	grantSkin: ((userId: number, skin: string) -> boolean)?, -- a paint skin into their garage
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
	trail: { number }, -- this lap's path so far: x, y, z every few looks (the ghost)
	looks: number,
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: Rec },
		stages: { [number]: number }, -- user id -> stage
		taken: { [number]: number }, -- stage -> user id
		tests: { [number]: Test },
		last: { [number]: number },
		pubs: { [string]: { pub: any, at: number } },
		lists: { [string]: { list: { any }, at: number } },
		finished: { [number]: { [string]: boolean } },
		races: { [string]: { stage: number, at: number } },
		made: { [number]: { n: number, w: number, dc: number, day: number } },
		weekDone: { [number]: boolean },
		champ: any,
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, stages = {}, taken = {}, tests = {}, last = {}, pubs = {}, lists = {}, finished = {}, races = {}, made = {}, weekDone = {}, champ = nil }, Server)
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

-- Share codes: five letters without vowels (so no code spells a word), "BKTRZ".
Server.CODE_LETTERS = "BCDFGHJKLMNPQRSTVWXZ"
Server.CODE_LEN = 5
function Server.isCode(c: any): boolean
	return type(c) == "string" and #c == Server.CODE_LEN and string.match(c, "^[" .. Server.CODE_LETTERS .. "]+$") ~= nil
end
Server.GHOST_MAX = 6000 -- characters of a ghost's path at most
Server.GHOST_EVERY = 3 -- looks (a tenth of a second each) between a ghost's points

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
		code = if Server.isCode(s.code) then s.code else nil,
		g = if type(s.g) == "string" and #s.g <= Server.GHOST_MAX then s.g else nil,
	}
end

-- A record as stored (nil: a new player), checked.
function Server.clean(raw: any): Rec
	local rec: Rec = { v = 1, extra = false, slots = {}, rated = {}, day = 0, wins = 0 }
	if type(raw) ~= "table" then
		return rec
	end
	rec.extra = raw.extra == true
	if type(raw.rated) == "table" then
		for code, n in raw.rated do
			if Server.isCode(code) and type(n) == "number" and n >= 1 and n <= 5 and n % 1 == 0 then
				rec.rated[code] = n
			end
		end
	end
	rec.day = if type(raw.day) == "number" then raw.day else 0
	rec.wins = if type(raw.wins) == "number" and raw.wins >= 0 then math.floor(raw.wins) else 0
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
			-- (A shared track keeps its code: sharing it again updates what others race.)
			code = if was then was.code else nil,
			g = if same then was.g else nil,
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
		trail = {},
		looks = 0,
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
		test.trail = {}
		return nil
	end
	-- The lap's path for its ghost, every few looks.
	test.looks += 1
	if test.started and test.looks % Server.GHOST_EVERY == 0 then
		local tr = test.trail
		table.insert(tr, math.floor(x * 2 + 0.5) / 2)
		table.insert(tr, math.floor(y * 2 + 0.5) / 2)
		table.insert(tr, math.floor(z * 2 + 0.5) / 2)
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
	local trail = test.trail
	test.trail = {}
	test.looks = 0
	if not started then
		return "line"
	end
	local lap = t - started
	if lap < test.min then
		return "line"
	end
	local ms = math.floor(lap * 1000 + 0.5)
	local ghost = Server.ghostText(trail, ms)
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
				now.g = ghost
			end
			return nil
		end)
	end
	return "lap", ms
end

-- ── Sharing, the gallery, races on shared tracks (part 2) ─────────────────────────────────────

-- A clean lap's path as kept for its ghost: "ms|x,y,z;x,y,z;..." (grid studs, a point every
-- GHOST_EVERY looks from the line), nil if it's too long to keep.
function Server.ghostText(trail: { number }, ms: number): string?
	local parts = table.create(#trail // 3)
	for i = 1, #trail - 2, 3 do
		table.insert(parts, `{trail[i]},{trail[i + 1]},{trail[i + 2]}`)
	end
	local text = `{ms}|` .. table.concat(parts, ";")
	return if #text <= Server.GHOST_MAX and #parts >= 4 then text else nil
end

-- A ghost back as { ms, every, points } (shared/TrackKit.ghostRead, which the racers' screens use).
function Server.ghostRead(text: any): any
	return TrackKit.ghostRead(text, Server.GHOST_EVERY * 0.1)
end

Server.PUB_FRESH = 120 -- seconds a shared track's copy is kept before it's read again
Server.LIST_FRESH = 60 -- seconds a gallery list is kept
Server.LIST_N = 24 -- tracks a list shows
Server.FRIENDS_N = 12 -- friends' tracks looked up for FRIENDS
Server.BEST_N = 10 -- names on a track's Best Lap board
Server.RATED_MAX = 300 -- tracks a player's stars are remembered for
Server.WINS_A_DAY = 10 -- wins on others' tracks paid each day
Server.STAGE_HOLD = 15 * 60 -- seconds a shared track keeps its stage after a race starts there
Server.STAR_MIN = 3 -- ratings before a track is on TOP

local function clockOf(self: Server): number
	return if self.mods.clock then self.mods.clock() else self.mods.now()
end
local function dayOf(self: Server): number
	return math.floor(clockOf(self) / 86400)
end
local function weekOf(self: Server): number
	return math.floor(clockOf(self) / 604800)
end
Server.hotBoard = function(self: Server): string
	return `hot_{weekOf(self)}`
end

local function newCode(self: Server): string
	local letters = Server.CODE_LETTERS
	local out = table.create(Server.CODE_LEN)
	for i = 1, Server.CODE_LEN do
		local k = if self.mods.random then self.mods.random(1, #letters) else math.random(1, #letters)
		out[i] = string.sub(letters, k, k)
	end
	return table.concat(out)
end

-- A shared track (its published copy), read again after PUB_FRESH. nil if there is none, false if
-- the store failed.
function Server.pub(self: Server, code: any): any
	if not Server.isCode(code) or not self.mods.pubRead then
		return nil
	end
	local c = self.pubs[code]
	local now = self.mods.now()
	if c and now - c.at < Server.PUB_FRESH then
		return c.pub
	end
	local got = self.mods.pubRead(code)
	if got == false then
		return if c then c.pub else false
	end
	self.pubs[code] = { pub = got, at = now }
	return got
end

local function keepPub(self: Server, code: string, pub: any)
	self.pubs[code] = { pub = pub, at = self.mods.now() }
end

local function topValue(pub: any): number
	return math.floor(pub.sum / pub.cnt * 100) * 1000 + math.min(pub.cnt, 999)
end

-- Shares a slot's track (it needs a clean lap first): it gets a code (kept: sharing it again
-- after changes updates what others race, its Best Lap board starting again if the pieces
-- changed). Returns the code, or nil and why ("lap", "empty", "store").
function Server.share(self: Server, userId: number, slot: any, name: string): (string?, string?)
	local rec = self.recs[userId]
	if not rec then
		return nil, "store"
	end
	local s = if type(slot) == "number" then rec.slots[slot] else nil
	if not s then
		return nil, "empty"
	end
	if not s.ok then
		return nil, "lap"
	end
	if not self.mods.pubUpdate then
		return nil, "store"
	end
	local code = s.code
	if not code then
		for _ = 1, 6 do
			local try = newCode(self)
			local got = self.mods.pubRead and self.mods.pubRead(try)
			if got == false then
				return nil, "store"
			end
			if got == nil then
				code = try
				break
			end
		end
		if not code then
			return nil, "store"
		end
	end
	local taken = false
	local out: any = nil
	local ok = self.mods.pubUpdate(code :: string, function(old: any): any
		if type(old) == "table" and old.u ~= userId then
			taken = true
			return nil
		end
		local pub = if type(old) == "table" then old else { v = 1, plays = 0, fin = 0, sum = 0, cnt = 0, best = {}, wk = 0, wplays = 0 }
		if pub.p ~= s.p then
			pub.best = {}
		end
		pub.u, pub.n, pub.p, pub.a, pub.b, pub.th, pub.g, pub.t = userId, name, s.p, s.a, s.b, s.th, s.g, clockOf(self)
		out = pub
		return pub
	end)
	if not ok then
		return nil, "store"
	end
	if taken then
		return nil, "store"
	end
	keepPub(self, code :: string, out)
	local _, why = change(self, userId, function(r: Rec): string?
		local now = r.slots[slot :: number]
		if not now or now.p ~= s.p then
			return "changed"
		end
		now.code = code
		return nil
	end)
	if why then
		return nil, why
	end
	if self.mods.rank then
		self.mods.rank("new", code :: string, clockOf(self))
	end
	return code, nil
end

-- What the gallery shows of a shared track.
function Server.card(code: string, pub: any, userId: number?): any
	local best = pub.best and pub.best[1]
	return {
		code = code,
		name = TrackKit.name(pub.a or 1, pub.b or 1),
		th = pub.th,
		maker = pub.n,
		mine = userId ~= nil and pub.u == userId,
		stars = if (pub.cnt or 0) > 0 then math.floor(pub.sum / pub.cnt * 10 + 0.5) / 10 else nil,
		cnt = pub.cnt or 0,
		plays = pub.plays or 0,
		p = pub.p,
		best = if best then { n = best.n, ms = best.ms } else nil,
	}
end

local function cardsOf(self: Server, codes: { string }, userId: number): { any }
	local out = {}
	for _, code in codes do
		local pub = self:pub(code)
		if type(pub) == "table" then
			table.insert(out, Server.card(code, pub, userId))
		end
	end
	return out
end

-- A gallery tab: "hot" (most raced this week), "top" (best rated), "new", "friends", "mine".
-- Returns the cards, or nil and why ("store", "tab").
function Server.list(self: Server, userId: number, tab: any): ({ any }?, string?)
	if tab == "mine" then
		local rec = self.recs[userId]
		if not rec then
			return nil, "store"
		end
		local codes = {}
		for i = 1, Server.slotCount(rec) do
			local sl = rec.slots[i]
			if sl and sl.code then
				table.insert(codes, sl.code)
			end
		end
		return cardsOf(self, codes, userId), nil
	elseif tab == "friends" then
		local codes, seen = {}, {}
		local ids = if self.mods.friends then self.mods.friends(userId) else {}
		for i, fid in ids do
			if i > Server.FRIENDS_N then
				break
			end
			local key = `f_{fid}`
			local c = self.lists[key]
			local list: { any }? = nil
			if c and self.mods.now() - c.at < Server.PUB_FRESH * 2 then
				list = c.list
			else
				local raw = self.mods.read(keyOf(fid))
				if raw ~= false then
					local r = Server.clean(raw)
					local mine = {}
					for _, sl in r.slots do
						if sl.code then
							table.insert(mine, sl.code)
						end
					end
					list = mine
					self.lists[key] = { list = mine, at = self.mods.now() }
				end
			end
			for _, code in list or {} do
				if not seen[code] then
					seen[code] = true
					table.insert(codes, code)
				end
			end
		end
		return cardsOf(self, codes, userId), nil
	end
	local board = if tab == "hot" then Server.hotBoard(self) elseif tab == "top" or tab == "new" then tab else nil
	if not board then
		return nil, "tab"
	end
	local c = self.lists[board]
	local codes: { string }
	if c and self.mods.now() - c.at < Server.LIST_FRESH then
		codes = c.list
	else
		local got = if self.mods.ranks then self.mods.ranks(board, Server.LIST_N) else {}
		if not got then
			if c then
				codes = c.list
			else
				return nil, "store"
			end
		else
			codes = {}
			for _, row in got do
				if Server.isCode(row.key) then
					table.insert(codes, row.key)
				end
			end
			self.lists[board] = { list = codes, at = self.mods.now() }
		end
	end
	return cardsOf(self, codes, userId), nil
end

-- The stage a shared track is raced on in this server (one per track, so players racing it at the
-- same time see each other as ghosts), held STAGE_HOLD after the last race starts there.
function Server.raceStage(self: Server, code: string): number?
	local now = self.mods.now()
	local have = self.races[code]
	if have then
		have.at = now
		return have.stage
	end
	-- Let go of stages no race has started on for a while.
	for c, r in self.races do
		if now - r.at > Server.STAGE_HOLD then
			self.taken[r.stage] = nil
			self.races[c] = nil
		end
	end
	for i = TrackKit.STAGES, 1, -1 do
		if not self.taken[i] then
			self.taken[i] = -1
			self.races[code] = { stage = i, at = now }
			return i
		end
	end
	return nil
end

-- A race on a shared track is over (Modes/Track): counted, the Best Lap board, and whether this
-- win is paid (not on your own track, WINS_A_DAY a day). Returns { pay }, or nil and why.
function Server.raced(self: Server, userId: number, name: string, code: string, won: boolean, bestLap: number?): (any?, string?)
	local pub = self:pub(code)
	if type(pub) ~= "table" then
		return nil, "gone"
	end
	local mine = pub.u == userId
	self.finished[userId] = self.finished[userId] or {}
	self.finished[userId][code] = true
	local ms = if bestLap and bestLap > 0 then math.floor(bestLap * 1000 + 0.5) else nil
	local wk = weekOf(self)
	local out: any = nil
	if self.mods.pubUpdate then
		self.mods.pubUpdate(code, function(old: any): any
			if type(old) ~= "table" then
				return nil
			end
			old.plays = (old.plays or 0) + 1
			if not mine then
				old.fin = (old.fin or 0) + 1
			end
			if old.wk ~= wk then
				old.wk, old.wplays = wk, 0
			end
			old.wplays = (old.wplays or 0) + 1
			if ms then
				local best = old.best or {}
				local found = false
				for _, row in best do
					if row.u == userId then
						found = true
						if ms < row.ms then
							row.ms, row.n = ms, name
						end
					end
				end
				if not found then
					table.insert(best, { u = userId, n = name, ms = ms })
				end
				table.sort(best, function(a: any, b: any): boolean
					return a.ms < b.ms
				end)
				while #best > Server.BEST_N do
					table.remove(best)
				end
				old.best = best
			end
			out = old
			return old
		end)
	end
	if out then
		keepPub(self, code, out)
		if self.mods.rank then
			self.mods.rank(Server.hotBoard(self), code, out.wplays)
		end
	end
	local pay = false
	if won and not mine and self.recs[userId] then
		local today = dayOf(self)
		change(self, userId, function(r: Rec): string?
			if r.day ~= today then
				r.day, r.wins = today, 0
			end
			if r.wins >= Server.WINS_A_DAY then
				return "cap"
			end
			r.wins += 1
			pay = true
			return nil
		end)
	end
	-- Its maker's share: 25 coins for someone else finishing, up to 1,000 a day, and one more race
	-- towards BUILDER (paid when the maker is next on a server: Server.claim).
	if not mine and type(pub.u) == "number" then
		Server.owe(self, pub.u, function(o: any)
			o.n += 1
			if o.day ~= dayOf(self) then
				o.day, o.dc = dayOf(self), 0
			end
			local add = math.min(Server.MAKER_PAY, Server.MAKER_CAP - o.dc)
			if add > 0 then
				o.dc += add
				o.c += add
			end
		end)
	end
	return { pay = pay, mine = mine }, nil
end

-- Stars for a shared track (1 to 5), once you've raced it here and it isn't yours; giving stars
-- again changes them. Returns the track's new average, or nil and why.
function Server.rate(self: Server, userId: number, code: any, stars: any): (number?, string?)
	if type(stars) ~= "number" or stars % 1 ~= 0 or stars < 1 or stars > 5 then
		return nil, "stars"
	end
	if not (self.finished[userId] and self.finished[userId][code]) then
		return nil, "race"
	end
	local pub = self:pub(code)
	if type(pub) ~= "table" then
		return nil, "gone"
	end
	if pub.u == userId then
		return nil, "mine"
	end
	local before: number? = nil
	local _, why = change(self, userId, function(r: Rec): string?
		before = r.rated[code]
		if not before then
			local n = 0
			for _ in r.rated do
				n += 1
			end
			if n >= Server.RATED_MAX then
				-- (The oldest can't be told apart: any one goes.)
				local k = next(r.rated)
				if k then
					r.rated[k] = nil
				end
			end
		end
		r.rated[code] = stars
		return nil
	end)
	if why then
		return nil, why
	end
	local out: any = nil
	if self.mods.pubUpdate then
		self.mods.pubUpdate(code, function(old: any): any
			if type(old) ~= "table" then
				return nil
			end
			old.sum = (old.sum or 0) + stars - (before or 0)
			old.cnt = (old.cnt or 0) + (if before then 0 else 1)
			out = old
			return old
		end)
	end
	if not out then
		return nil, "store"
	end
	keepPub(self, code, out)
	if self.mods.rank and out.cnt >= Server.STAR_MIN then
		self.mods.rank("top", code, topValue(out))
	end
	-- This week's contest for Track of the Week: tracks rated this week with WEEK_MIN stars or more,
	-- by their average.
	if self.mods.rank and out.cnt >= Server.WEEK_MIN then
		self.mods.rank(`wk_{weekOf(self)}`, code, math.round(out.sum / out.cnt * 1000))
	end
	return out.sum / out.cnt, nil
end

-- ── Part 3: what makers earn ────────────────────────────────────────────────────────────────

Server.MAKER_PAY = 25 -- coins to a maker when someone else finishes a race on their track
Server.MAKER_CAP = 1000 -- coins a maker can earn that way in a day
Server.BUILDER_AT = 100 -- races by others on your tracks for the BUILDER title
Server.WRAP_AT = 1000 -- ... and for the Blueprint wrap
Server.WEEK_MIN = 20 -- ratings a track needs to be Track of the Week
Server.WEEK_GEMS = 50 -- gems for Track of the Week
Server.SLOTS_GEMS = 100 -- gems for three more slots

-- An owed record as stored, checked: c coins and g gems waiting, day and dc (coins earned that
-- day), n races by others, wk the weeks won ({ week number }), bp true once the Blueprint wrap
-- (WRAP_AT races) is in their garage.
Server.WRAP_SKIN = "blueprint"
function Server.cleanOwed(raw: any): any
	local o = { c = 0, g = 0, day = 0, dc = 0, n = 0, wk = {}, bp = false }
	if type(raw) ~= "table" then
		return o
	end
	o.bp = raw.bp == true
	for _, k in { "c", "g", "day", "dc", "n" } do
		local v = raw[k]
		if type(v) == "number" and v >= 0 and v % 1 == 0 then
			o[k] = v
		end
	end
	if type(raw.wk) == "table" then
		for _, w in raw.wk do
			if type(w) == "number" and w % 1 == 0 and not table.find(o.wk, w) then
				table.insert(o.wk, w)
			end
		end
	end
	return o
end

-- Changes what a maker is owed (fn edits a clean copy). Returns the new record, or nil if the store
-- failed (or there's no store).
function Server.owe(self: Server, makerId: number, fn: (o: any) -> boolean?): any
	local f = self.mods.owedUpdate
	if not f then
		return nil
	end
	local out: any = nil
	local ok = f(makerId, function(old: any): any
		local o = Server.cleanOwed(old)
		local same = fn(o)
		out = o
		-- (fn says nothing changed: nothing is written.)
		return if same then nil else o
	end)
	if not ok then
		return nil
	end
	if out then
		self.made[makerId] = { n = out.n, w = #out.wk, dc = if out.day == dayOf(self) then out.dc else 0, day = out.day }
	end
	return out
end

-- Pays a player what their tracks have earned since they last played (only when their game is open
-- here to take it). Returns { coins, gems } paid, or nil.
function Server.claim(self: Server, userId: number): any
	local pay = self.mods.pay
	if not pay then
		return nil
	end
	local took = { coins = 0, gems = 0, wrap = false }
	local grant = self.mods.grantSkin
	local o = Server.owe(self, userId, function(o: any): boolean?
		took.coins, took.gems = o.c, o.g
		-- (The Blueprint wrap at WRAP_AT races, given once.)
		took.wrap = grant ~= nil and o.n >= Server.WRAP_AT and not o.bp
		if o.c == 0 and o.g == 0 and not took.wrap then
			return true
		end
		o.c, o.g = 0, 0
		if took.wrap then
			o.bp = true
		end
		return nil
	end)
	if not o then
		return nil
	end
	if took.wrap and not (grant :: any)(userId, Server.WRAP_SKIN) then
		took.wrap = false
		Server.owe(self, userId, function(o2: any)
			o2.bp = false
		end)
	end
	if took.coins > 0 or took.gems > 0 then
		if not pay(userId, took.coins, took.gems) then
			-- Their game wasn't open after all: back into the store for next time.
			Server.owe(self, userId, function(o2: any)
				o2.c += took.coins
				o2.g += took.gems
			end)
			return nil
		end
	end
	return took
end

-- The title a maker has earned (shared/HeadTitles "TrackTitle"), or nil.
function Server.title(self: Server, userId: number): string?
	local m = self.made[userId]
	if not m then
		return nil
	end
	if m.w > 0 then
		return "Track Architect"
	elseif m.n >= Server.BUILDER_AT then
		return "Builder"
	end
	return nil
end

-- Track of the Week: last week's best-rated track (WEEK_MIN ratings or more). The first server to
-- look writes it down for everyone ("w_<week>" in the shared store) and its maker is owed the gems
-- and the title (once: the week goes on their record). Returns the winner, or nil.
function Server.weekly(self: Server): any
	local wk = weekOf(self) - 1
	local read, update = self.mods.pubRead, self.mods.pubUpdate
	if not (read and update) then
		return nil
	end
	local key = `w_{wk}`
	local entry = read(key)
	if entry == false then
		return nil
	end
	if type(entry) ~= "table" then
		local top = if self.mods.ranks then self.mods.ranks(`wk_{wk}`, 1) else nil
		local row = top and top[1]
		if not (row and Server.isCode(row.key)) then
			return nil
		end
		local pub = self:pub(row.key)
		if type(pub) ~= "table" or type(pub.u) ~= "number" then
			return nil
		end
		update(key, function(old: any): any
			if type(old) == "table" then
				entry = old
				return nil
			end
			entry = { code = row.key, u = pub.u, n = pub.n, a = pub.a, b = pub.b, th = pub.th, p = pub.p, stars = row.value / 1000 }
			return entry
		end)
	end
	if type(entry) ~= "table" or type(entry.u) ~= "number" then
		return nil
	end
	self.champ = entry
	if not self.weekDone[wk] then
		local o = Server.owe(self, entry.u, function(o: any)
			if not table.find(o.wk, wk) then
				table.insert(o.wk, wk)
				o.g += Server.WEEK_GEMS
			end
		end)
		if o then
			self.weekDone[wk] = true
		end
	end
	return entry
end

-- Three more slots for SLOTS_GEMS gems. Returns the record, or nil and why ("have", "gems",
-- "store").
function Server.buySlots(self: Server, userId: number): (Rec?, string?)
	local rec = self.recs[userId]
	if not rec then
		return nil, "store"
	end
	if rec.extra then
		return nil, "have"
	end
	local spend = self.mods.spend
	if not spend or not spend(userId, Server.SLOTS_GEMS) then
		return nil, "gems"
	end
	local r, why = change(self, userId, function(r: Rec): string?
		r.extra = true
		return nil
	end)
	if not r then
		-- (The record couldn't be saved: the gems go back.)
		if self.mods.pay then
			self.mods.pay(userId, 0, Server.SLOTS_GEMS)
		end
		return nil, why
	end
	return r, nil
end

-- How a maker is doing, for the gallery's MINE tab: races by others, the next goal and today's coins.
function Server.progress(self: Server, userId: number): any
	local m = self.made[userId] or { n = 0, w = 0, dc = 0, day = 0 }
	return { n = m.n, w = m.w, coins = if m.day == dayOf(self) then m.dc else 0, cap = Server.MAKER_CAP, builder = Server.BUILDER_AT, wrap = Server.WRAP_AT }
end

function Server.forget(self: Server, userId: number)
	self:freeStage(userId)
	self.recs[userId] = nil
	self.last[userId] = nil
	self.finished[userId] = nil
end

-- ── On a Roblox server ──────────────────────────────────────────────────────────────────────

export type RobloxMods = {
	remotes: Instance,
	world: Instance?,
	place: (player: Player, cf: CFrame) -> boolean, -- in their car at cf (init.server placeInCar)
	unseat: (player: Player) -> (), -- out of the car
	busy: (player: Player) -> boolean, -- in a race or a heist: no builder now
	pay: ((userId: number, coins: number, gems: number) -> boolean)?, -- into their game (part 3)
	spend: ((userId: number, gems: number) -> boolean)?, -- gems out (false: not enough)
	grantSkin: ((userId: number, skin: string) -> boolean)?, -- the Blueprint wrap (part 3)
}

function Server.start(mods: RobloxMods): Server
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local RunService = game:GetService("RunService")
	local Lab = require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackLab")) :: any
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Server.STORE)
	end)
	local memory: { [string]: any } = {}
	local pubStore: any, pubMemory: { [string]: any } = nil, {}
	pcall(function()
		pubStore = DataStoreService:GetDataStore(Server.PUB_STORE)
	end)
	local owedStore: any, owedMemory: { [string]: any } = nil, {}
	pcall(function()
		owedStore = DataStoreService:GetDataStore(Server.OWED_STORE)
	end)
	local boardMemory: { [string]: { [string]: number } } = {}
	local function ordered(board: string): any
		local ok, st = pcall(function()
			return DataStoreService:GetOrderedDataStore(`{Server.BOARD_STORE}_{board}`)
		end)
		return if ok then st else nil
	end
	local friendCache: { [number]: { ids: { number }, at: number } } = {}
	local self = Server.new({
		clock = os.time,
		random = function(lo: number, hi: number): number
			return math.random(lo, hi)
		end,
		pubRead = function(code: string): any
			if not pubStore then
				return pubMemory[code]
			end
			local ok, v = pcall(function()
				return pubStore:GetAsync(code)
			end)
			return if ok then v else false
		end,
		pubUpdate = function(code: string, fn: (any) -> any): boolean
			if not pubStore then
				local v = fn(pubMemory[code])
				if v ~= nil then
					pubMemory[code] = v
				end
				return true
			end
			return (pcall(function()
				pubStore:UpdateAsync(code, fn)
			end))
		end,
		rank = function(board: string, code: string, value: number)
			local st = ordered(board)
			if not st then
				boardMemory[board] = boardMemory[board] or {}
				boardMemory[board][code] = value
				return
			end
			task.spawn(pcall, function()
				st:SetAsync(code, math.floor(value))
			end)
		end,
		ranks = function(board: string, n: number): { { key: string, value: number } }?
			local st = ordered(board)
			if not st then
				local out = {}
				for k, v in boardMemory[board] or {} do
					table.insert(out, { key = k, value = v })
				end
				table.sort(out, function(a, b)
					return a.value > b.value
				end)
				return out
			end
			local ok, page = pcall(function()
				return st:GetSortedAsync(false, math.min(n, 100)):GetCurrentPage()
			end)
			if not ok then
				return nil
			end
			local out = {}
			for _, row in page do
				table.insert(out, { key = row.key, value = row.value })
			end
			return out
		end,
		friends = function(userId: number): { number }
			local c = friendCache[userId]
			if c and os.clock() - c.at < 600 then
				return c.ids
			end
			local ids = {}
			pcall(function()
				local pages = Players:GetFriendsAsync(userId)
				for _, f in pages:GetCurrentPage() do
					table.insert(ids, f.Id)
				end
			end)
			-- Friends in this server first.
			table.sort(ids, function(a, b)
				return (Players:GetPlayerByUserId(a) ~= nil) and not (Players:GetPlayerByUserId(b) ~= nil)
			end)
			friendCache[userId] = { ids = ids, at = os.clock() }
			return ids
		end,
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
		owedUpdate = function(userId: number, fn: (any) -> any): boolean
			local key = `u_{userId}`
			if not owedStore then
				local v = fn(owedMemory[key])
				if v ~= nil then
					owedMemory[key] = v
				end
				return true
			end
			return (pcall(function()
				owedStore:UpdateAsync(key, fn)
			end))
		end,
		pay = mods.pay,
		spend = mods.spend,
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
		elseif op == "share" then
			task.spawn(function()
				local code, why = self:share(id, a1, player.DisplayName)
				if code then
					send(player, { op = "shared", slot = a1, code = code })
				else
					send(player, { op = "no", why = why })
				end
				sendRec(player)
			end)
		elseif op == "slots" then
			task.spawn(function()
				local _, why = self:buySlots(id)
				if why then
					send(player, { op = "no", why = if why == "gems" then "gems" else why })
				else
					send(player, { op = "slots" })
				end
				sendRec(player)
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

	-- (Modes/Track reaches the shared tracks through this.)
	Server.live = self

	-- Makers' earnings: paid every couple of minutes to anyone here who's owed (once their game is
	-- open), with their title over their head. And Track of the Week, for the Lab's table and the
	-- gallery: last week's winner, looked up now and then (world attribute "TrackOfWeek").
	local TITLE_COLORS = { ["Track Architect"] = { "#ffd54a", "#3a2600" }, Builder = { "#9fe7ff", "#0a2f4a" } }
	local function showTitle(player: Player, name: string?)
		if player:GetAttribute("TrackTitle") == name then
			return
		end
		player:SetAttribute("TrackTitle", name)
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if not head then
			return
		end
		local gui = head:FindFirstChild("TrackTitle") :: BillboardGui?
		if not name then
			if gui then
				gui:Destroy()
			end
			return
		end
		if not gui then
			local g = Instance.new("BillboardGui")
			g.Name = "TrackTitle"
			g.LightInfluence = 0
			local label = Instance.new("TextLabel")
			label.Name = "Text"
			label.Text = ""
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.LuckiestGuy
			label.TextScaled = true
			label.TextStrokeTransparency = 0
			label.Parent = g
			g.Parent = head
			gui = g
		end
		local label = (gui :: any):FindFirstChild("Text") :: TextLabel?
		if label then
			local c = TITLE_COLORS[name] or TITLE_COLORS.Builder
			label.Text = `{if name == "Track Architect" then "🏆" else "🛠️"} {string.upper(name)}`
			label.TextColor3 = Color3.fromHex(c[1])
			label.TextStrokeColor3 = Color3.fromHex(c[2])
		end
		pcall(function()
			(require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HeadTitles")) :: any).stack(head)
		end)
	end
	local function earnings(player: Player)
		if not player.Parent then
			return
		end
		local got = self:claim(player.UserId)
		if got and (got.coins > 0 or got.gems > 0) then
			send(player, { op = "earned", coins = got.coins, gems = got.gems })
		end
		if got and got.wrap then
			send(player, { op = "wrap", skin = Server.WRAP_SKIN })
		end
		showTitle(player, self:title(player.UserId))
	end
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function()
			-- (A new head: the title goes back on it.)
			local name = player:GetAttribute("TrackTitle")
			if name then
				player:SetAttribute("TrackTitle", nil)
				task.defer(showTitle, player, name)
			end
		end)
	end)
	task.spawn(function()
		local lastWeekly = -math.huge
		local shownChamp: string? = nil
		while true do
			task.wait(20)
			for _, player in Players:GetPlayers() do
				pcall(earnings, player)
				task.wait(0.5)
			end
			if os.clock() - lastWeekly > 600 then
				lastWeekly = os.clock()
				local ok, champ = pcall(Server.weekly, self)
				if ok and champ then
					pcall(function()
						local HttpService = game:GetService("HttpService")
						workspace:SetAttribute("TrackOfWeek", HttpService:JSONEncode({ code = champ.code, n = champ.n, a = champ.a, b = champ.b, th = champ.th, p = champ.p, stars = champ.stars }))
					end)
					-- (Its little model on the blueprint table, built once a week changes.)
					if champ.code ~= shownChamp then
						shownChamp = champ.code
						pcall(Lab.showChamp, folder, champ)
					end
				end
			end
			task.wait(100)
		end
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
