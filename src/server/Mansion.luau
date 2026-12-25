--!strict
-- Grimsworth Manor on the server (shared/Mansion has the grounds, shared/MansionRooms the rooms and
-- where everything is, shared/MansionPuzzles the rules; client/Mansion draws it all and asks).
-- Every puzzle is checked here: that the player is really standing at it, that the one before it
-- is done, and that the answer is right; then its flag is set with their side quests
-- (server/SideQuests mark "manor.<id>": the "manor" quest's steps need them, shared/SideQuests).
--
-- What they're part way through (candles lit, books pulled, the music box's tune, the photo's board,
-- the seance's questions, the seeds in hand and planted) is only kept while they're on this server:
-- a new server starts that one puzzle again. Their client sees it all as the player's "Mansion"
-- attribute (Server.encode; set once their quests have loaded).
--
--   Mansion  RemoteEvent  client -> server: (action, a, b) (see Server.act)
--                         server -> client: (action, a, result) for the sound and the words

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
	end
	return (require :: any)(`../shared/{name}`)
end
local Mansion = shared("Mansion")
local Rooms = shared("MansionRooms")
local P = shared("MansionPuzzles")

local Server = {}
Server.__index = Server

export type Opts = {
	sideQuests: any, -- server/SideQuests: state[uid], loaded[uid], mark(uid, key, value)
	phase: (() -> number)?, -- the day's phase now (game/clock dayPhase); tests set their own
	now: (() -> number)?, -- seconds, for the snapping plants and the seance's wait
	rnd: (() -> number)?, -- [0, 1)
}

type Mem = {
	prog: any, -- MansionPuzzles Progress
	seeds: { [string]: boolean }, -- seeds in hand
	planted: { [string]: string }, -- sundial direction -> seed colour
	wrongAt: number, -- when the seance last heard a wrong answer
}

function Server.new(opts: Opts)
	return setmetatable({ opts = opts, mem = {} :: { [number]: Mem } }, Server)
end

local function memFor(self: any, userId: number): Mem
	local m = self.mem[userId]
	if not m then
		m = { prog = P.fresh(), seeds = {}, planted = {}, wrongAt = -1e9 }
		self.mem[userId] = m
	end
	return m
end

-- Whether (x, y, z) is within reach of a spot (world), on its floor (not a storey above or below).
local function at(sp: any, x: number, y: number, z: number, reach: number?): boolean
	local r = reach or Mansion.REACH
	return (x - sp.x) ^ 2 + (z - sp.z) ^ 2 <= r * r and y > sp.y - 4 and y < sp.y + 9
end

-- The player's saved quest state (nil until their side quests have loaded).
function Server.state(self: any, userId: number): { [string]: number }?
	local sq = self.opts.sideQuests
	if not sq.loaded[userId] then
		return nil
	end
	return sq.state[userId] or {}
end

-- The text for their "Mansion" attribute: how many puzzles in a row are done, what they're part
-- way through, the seeds in hand and planted. "r=3;c=0;b=0;t=;p=123456780;q=;a=0;s=;d="
function Server.encode(self: any, userId: number): string?
	local st = self:state(userId)
	if not st then
		return nil
	end
	local m = memFor(self, userId)
	local seeds, planted = {}, {}
	for _, c in P.SEEDS do
		if m.seeds[c] then
			table.insert(seeds, c)
		end
	end
	for _, d in P.DIRS do
		if m.planted[d] then
			table.insert(planted, `{d}:{m.planted[d]}`)
		end
	end
	return `r={P.reached(st)};{P.encode(m.prog)};s={table.concat(seeds, ",")};d={table.concat(planted, ",")}`
end

local function decodeList(text: string?, pattern: string): { string }
	local out = {}
	for v in string.gmatch(text or "", pattern) do
		table.insert(out, v)
	end
	return out
end
-- The other way (client/Mansion reads the attribute with this).
function Server.decode(text: string?): any
	local t = text or ""
	local out: any = P.decode(t)
	out.reached = tonumber(string.match(t, "^r=(%d+)") or "") or 0
	out.seeds = {}
	for _, c in decodeList(string.match(t, ";s=([%a,]*)"), "%a+") do
		out.seeds[c] = true
	end
	out.planted = {}
	for _, pair in decodeList(string.match(t, ";d=([%a:,]*)"), "[%a]+:[%a]+") do
		local d, c = string.match(pair, "(%a+):(%a+)")
		if d and c then
			out.planted[d] = c
		end
	end
	return out
end

-- An action from the player whose character's middle is at (x, y, z). Returns the result word for
-- their client (the sound and the toast), and an extra (the tune, the board, the question), or nil
-- when it's ignored (not loaded, not there, not ready, not known).
--   search k       a grave's headstone (k: shared/Mansion GRAVES): "lever" under Little Rose's
--   candle k       a crypt candle (k: coffin 1..4): "lit" | "out" | "done"
--   door           the front door: "open" at midnight, "midnight" before
--   clock h m      the foyer clock set to h:m: "right" | "wrong"
--   book id        a library book pulled: "pulled" | "wrong" | "done"
--   seat text      the dinner seating ("head=isadora,n1=quill,..."): "right" | "wrong"
--   seed colour    a greenhouse seed taken: "took" | "snapped"
--   plant dir c    a seed planted at the sundial's dir: "planted" | "wrong" | "done"
--   code text      the wine rack's dials: "right" | "wrong"
--   box            wind the music box: "tune" (extra: its symbols, "moon,raven,...")
--   organ text     the organ keys played ("E,C,A,..."): "right" | "wrong"
--   slide i        a photo strip slid (index 1..9): "slid" | "done" (extra: the board)
--   attic          at the tower door across the attic: "across"
--   ask            sit at the seance table: "ask" (extra: the question's id)
--   answer text    spelled on the talking board: "right" | "wrong" | "done" | "wait"
function Server.act(self: any, userId: number, action: string, a: any, b: any, x: number, y: number, z: number): (string?, string?)
	local st = self:state(userId)
	if not st then
		return nil
	end
	local sq = self.opts.sideQuests
	local m = memFor(self, userId)
	local S = Rooms.SPOT
	local rnd = self.opts.rnd or math.random
	local function mark(id: string)
		sq:mark(userId, P.key(id), 1)
	end
	local function open(id: string): boolean
		return P.ready(st, id) and not P.done(st, id)
	end

	if action == "search" then
		local k = tonumber(a)
		if not k or not Mansion.GRAVES[k] or not at(Mansion.graveAt(k), x, y, z) then
			return nil
		end
		if k == Mansion.LEVER_GRAVE then
			if not P.done(st, "lever") then
				mark("lever")
			end
			return "lever"
		end
		return "nothing"
	elseif action == "candle" then
		local k = tonumber(a)
		if not k or not Mansion.COFFINS[k] or not open("key") or not at(Mansion.candleAt(k), x, y, z, 6) then
			return nil
		end
		local lit, result = P.lightCandle(Mansion.CRYPT_ORDER, m.prog.candles, k)
		m.prog.candles = lit
		if result == "done" then
			mark("key")
		end
		return result
	elseif action == "door" then
		if not open("door") or not at(S.door, x, y, z) then
			return nil
		end
		local phase = if self.opts.phase then self.opts.phase() else 0
		if not P.midnight(phase) then
			return "midnight"
		end
		mark("door")
		return "open"
	elseif action == "clock" then
		local h, mm = tonumber(a), tonumber(b)
		if not h or not mm or not open("clock") or not at(S.clock, x, y, z) then
			return nil
		end
		if P.clockRight(h, mm) then
			mark("clock")
			return "right"
		end
		return "wrong"
	elseif action == "book" then
		local sp = type(a) == "string" and Rooms.BOOK_AT[a]
		if not sp or not open("books") or not at(sp, x, y, z, 7) then
			return nil
		end
		local n, result = P.pullBook(m.prog.books, a)
		m.prog.books = if result == "done" then 0 else n
		if result == "done" then
			mark("books")
		end
		return result
	elseif action == "seat" then
		if type(a) ~= "string" or #a > 200 or not open("dinner") or not at(S.dinner, x, y, z, 12) then
			return nil
		end
		local seating: { [string]: string } = {}
		for seat, guest in string.gmatch(a, "(%w+)=(%w+)") do
			seating[seat] = guest
		end
		if P.dinnerRight(seating) then
			mark("dinner")
			return "right"
		end
		return "wrong"
	elseif action == "seed" then
		local sp = type(a) == "string" and Rooms.SEED_AT[a]
		if not sp or not open("seeds") or not at(sp, x, y, z, 6) then
			return nil
		end
		-- (Snatched from under a plant that's lunging: it bites, and you drop every seed.)
		local now = if self.opts.now then self.opts.now() else os.clock()
		for k, sn in Rooms.SNAPPERS do
			if sn.seed == a and P.snapping(k, now) then
				m.seeds = {}
				return "snapped"
			end
		end
		m.seeds[a] = true
		return "took"
	elseif action == "plant" then
		local d, c = a, b
		if type(d) ~= "string" or type(c) ~= "string" or not P.SUNDIAL[d] or not m.seeds[c] or not open("seeds") or not at(S.sundial, x, y, z, 7) then
			return nil
		end
		if P.SUNDIAL[d] ~= c then
			-- (Wrong: the planted ones pop back out into your hands.)
			for _, pc in m.planted do
				m.seeds[pc] = true
			end
			m.planted = {}
			return "wrong"
		end
		m.planted[d] = c
		m.seeds[c] = nil
		if P.sundialRight(m.planted) then
			mark("seeds")
			return "done"
		end
		return "planted"
	elseif action == "code" then
		if type(a) ~= "string" or #a > 6 or not open("cellar") or not S.rack or not at(S.rack, x, y, z, 7) then
			return nil
		end
		if P.codeRight(a) then
			mark("cellar")
			return "right"
		end
		return "wrong"
	elseif action == "box" then
		if not open("organ") or not at(S.musicbox, x, y, z, 7) then
			return nil
		end
		m.prog.tune = P.newTune(rnd)
		return "tune", table.concat(m.prog.tune, ",")
	elseif action == "organ" then
		if type(a) ~= "string" or #a > 40 or not open("organ") or not at(S.organ, x, y, z, 7) or #m.prog.tune == 0 then
			return nil
		end
		local keys = {}
		for k in string.gmatch(a, "[%w]+") do
			table.insert(keys, k)
		end
		if P.tuneRight(m.prog.tune, keys) then
			mark("organ")
			return "right"
		end
		-- (Wrong: the box must be wound again for a new tune.)
		m.prog.tune = {}
		return "wrong"
	elseif action == "slide" then
		local i = tonumber(a)
		if not i or not open("photo") or not at(S.photo, x, y, z, 7) then
			return nil
		end
		if P.solved(m.prog.board) then
			m.prog.board = P.newBoard(rnd)
		end
		if i == 0 then
			-- (0: just look at it.)
			return "board", table.concat(m.prog.board, "")
		end
		if not P.slide(m.prog.board, i) then
			return "board", table.concat(m.prog.board, "")
		end
		if P.solved(m.prog.board) then
			mark("photo")
			return "done", table.concat(m.prog.board, "")
		end
		return "slid", table.concat(m.prog.board, "")
	elseif action == "attic" then
		if not open("attic") or not at(Rooms.MOVES.seanceIn.from, x, y, z, 7) then
			return nil
		end
		mark("attic")
		return "across"
	elseif action == "ask" then
		if not open("seance") or not at(S.seance, x, y, z, 9) then
			return nil
		end
		if #m.prog.asked ~= P.ASKED or m.prog.answered >= P.ASKED then
			m.prog.asked = P.drawQuestions(rnd)
			m.prog.answered = 0
		end
		return "ask", m.prog.asked[m.prog.answered + 1]
	elseif action == "answer" then
		if type(a) ~= "string" or #a > 24 or not open("seance") or not at(S.seance, x, y, z, 9) or #m.prog.asked ~= P.ASKED then
			return nil
		end
		local now = if self.opts.now then self.opts.now() else os.clock()
		if now - m.wrongAt < P.SEANCE_WAIT then
			return "wait"
		end
		local q = m.prog.asked[m.prog.answered + 1]
		if q and P.answerRight(q, a) then
			m.prog.answered += 1
			if m.prog.answered >= P.ASKED then
				mark("seance")
				return "done"
			end
			return "right", m.prog.asked[m.prog.answered + 1]
		end
		-- (Wrong: three new questions, after a wait.)
		m.wrongAt = now
		m.prog.asked = P.drawQuestions(rnd)
		m.prog.answered = 0
		return "wrong", m.prog.asked[1]
	end
	return nil
end

function Server.forget(self: any, userId: number)
	self.mem[userId] = nil
end

-- ---- In Roblox ------------------------------------------------------------------------------------

function Server.start(remotes: Instance, opts: Opts)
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
	local event = Instance.new("RemoteEvent")
	event.Name = "Mansion"
	event.Parent = remotes
	local last: { [number]: number } = {}
	local shown: { [number]: string } = {}

	local function show(player: Player)
		local text = self:encode(player.UserId)
		if text and shown[player.UserId] ~= text then
			shown[player.UserId] = text
			player:SetAttribute("Mansion", text)
		end
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, a: any, b: any)
		if type(action) ~= "string" or #action > 10 then
			return
		end
		if a ~= nil and type(a) ~= "string" and type(a) ~= "number" then
			return
		end
		if b ~= nil and type(b) ~= "string" and type(b) ~= "number" then
			return
		end
		-- (A few a second at most.)
		local now = os.clock()
		if now - (last[player.UserId] or 0) < 0.2 then
			return
		end
		last[player.UserId] = now
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local p = root.Position
		local ok, result, extra = pcall(self.act, self, player.UserId, action, a, b, p.X, p.Y, p.Z)
		if not ok then
			warn(`Mansion: {result}`)
			return
		end
		if result == nil then
			return
		end
		show(player)
		event:FireClient(player, action, a, result, extra)
	end)

	-- The attribute once their quests have loaded (checked each second until then, and after, for
	-- flags set elsewhere).
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			show(player)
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
