--!strict
-- Gem Rush on the server (shared/GemRush has the rules, client/GemRush rides it; server/Mine passes on
-- what's asked). The client says what became of each track's gems as it leaves the track; here that's
-- counted again, only along tracks that follow on from each other, from where they end, and no quicker
-- than a cart goes. The score is this count's, never the client's. Medals pay once a week, the week's
-- best goes on the board (server/Stunts, "GemRush_<week>"), and whoever's top wears the title.
--
-- ReplicatedStorage.GemRushBoard (StringValue): JSON rows { name, score }, best first.
-- Player attributes: GemRush (shared/GemRush.encode), RushBest (this week's best), RushTitle.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Rush = shared("GemRush")
local Stunts = (if roblox then require(script.Parent.Stunts) else (require :: any)("./Stunts")) :: any

local Server = {}
Server.__index = Server

Server.ROWS = 5 -- on the board
Server.MOST = 100000 -- more than any week's best (tests/gemrush)
Server.REACH = 120 -- how far from a track's end its cart may seem to be, from here

type Ride = { run: any, last: string?, how: string, at: number, far: number }

-- opts: server/Mine's. backend and clock as server/Stunts.new; time: unix seconds.
function Server.new(opts: any): any
	local clock: () -> number = opts.time or os.time
	return setmetatable({
		opts = opts,
		clock = clock,
		stunts = Stunts.new(opts.backend, os.clock, function(): string
			return tostring(Rush.week(clock()))
		end, Server.MOST, "GemRush"),
		runs = {} :: { [number]: Ride },
	}, Server)
end

function Server.kept(self: any, userId: number): any
	return Rush.kept(self.opts.sideQuests.state[userId], Rush.week(self.clock()))
end

-- Off they go: this week's gallery.
function Server.begin(self: any, userId: number, now: number): any
	local l = Rush.layout(Rush.week(self.clock()))
	self.runs[userId] = { run = Rush.run(l), last = nil, how = "", at = now, far = 0 }
	return l
end
function Server.stop(self: any, userId: number)
	self.runs[userId] = nil
end

-- Whether a cart can be on `edge` now, after what it said last.
local function follows(ride: Ride, edge: string): boolean
	local g = ride.run.l.g
	local last = ride.last
	if not last then
		return edge == g.first
	end
	local e = g.edges[last]
	if ride.how == "o" then
		return e.L == edge or e.R == edge or e.next == edge
	elseif ride.how == "d" then
		return e.from == edge
	end
	-- (Crashed: back at a lantern somewhere behind.)
	local at: string? = last
	while at do
		if at == edge then
			return true
		end
		at = g.edges[at].from
	end
	-- (Two tracks meeting again have one `from` between them.)
	return ride.run.past[edge] ~= nil
end

-- A track's gems, as "edge|1101|o": which were got, and how it left: "o" on to the next, "d" at a dead
-- end, "x" crashed, "f" out at the far end. near(edge): how far the player is from that track's end.
-- Gives the run when it's finished, true when it counts, nil when it can't be so.
function Server.take(self: any, userId: number, text: string, near: (string) -> number, now: number): any
	local ride: Ride? = self.runs[userId]
	local edge, marks, how = string.match(text, "^(%w+)|([01]*)|([odxf])$")
	if not ride or not edge then
		return nil
	end
	local run = ride.run
	local e = run.l.g.edges[edge]
	local gems = run.l.gems[edge]
	local function no(): nil
		self.runs[userId] = nil
		return nil
	end
	if not e or not follows(ride, edge) then
		return no()
	end
	local ends = if e.stop == "dead" then "d" elseif e.stop == "done" then "f" elseif e.stop == "fall" then "" else "o"
	if how ~= "x" and (how ~= ends or near(edge) > Server.REACH) then
		return no()
	end
	Rush.onto(run, edge)
	local left = #gems - (run.past[edge] or 0)
	if #marks > left or (how ~= "x" and #marks ~= left) then
		return no()
	end
	-- (As far as the last gem said, or the whole track: no quicker than the rails run.)
	local from = if run.past[edge] and run.past[edge] > 0 and gems[run.past[edge]] then gems[run.past[edge]].s else 0
	for i = 1, #marks do
		Rush.count(run, edge, string.sub(marks, i, i) == "1")
	end
	local to = if #marks > 0 then gems[run.past[edge]].s else from
	ride.far += math.max(0, (if how == "x" then to else e.len) - from)
	if now - ride.at < ride.far / (run.l.g.cruise * 1.6) - 1 then
		return no()
	end
	ride.last, ride.how = edge, how
	if how == "x" then
		Rush.crash(run)
	elseif how == "f" then
		self.runs[userId] = nil
		return run
	end
	return true
end

export type Result = { score: number, medal: number, coins: number, gems: number, first: boolean, best: number, beat: boolean, place: number?, week: number }
-- A finished run: its medals paid (each once a week), its score on the board.
function Server.finish(self: any, userId: number, name: string, run: any): Result
	local sq = self.opts.sideQuests
	local l = run.l
	local medal = Rush.medal(l, run.score)
	local had = Rush.kept(sq.state[userId], l.week)
	local coins, gems = 0, 0
	for i = had.medal + 1, medal do
		coins += Rush.PAY[i].coins
		gems += Rush.PAY[i].gems
	end
	if coins > 0 then
		-- (Paid, then marked: if it couldn't be paid it can still be won.)
		if self.opts.pay(userId, coins, gems) then
			sq:mark(userId, Rush.MEDAL_KEY, l.week * 4 + medal)
		else
			coins, gems = 0, 0
		end
	end
	local first = medal >= 3 and sq:mark(userId, Rush.GOLD_KEY, 1)
	sq:mark(userId, Rush.BEST_KEY, run.score)
	local best, beat, place = run.score, false, nil
	if l.week == Rush.week(self.clock()) and run.score > 0 then
		best, beat = self.stunts:submit(userId, name, run.score)
		place = self.stunts:placeOf(userId)
	end
	return { score = run.score, medal = medal, coins = coins, gems = gems, first = first, best = best, beat = beat, place = place, week = l.week }
end
function Server.say(r: Result): string
	return `end|{r.score}|{r.medal}|{r.coins}|{r.gems}|{if r.first then 1 else 0}|{r.best}|{if r.beat then 1 else 0}|{r.place or 0}`
end

function Server.legend(self: any, userId: number): boolean
	return self.stunts:placeOf(userId) == 1
end
function Server.leave(self: any, userId: number)
	self.runs[userId] = nil
	self.stunts.bests[userId] = nil
	self.stunts.lastRun[userId] = nil
end

-- ---- In Roblox ---------------------------------------------------------------------------------------

function Server.start(self: any): () -> ()
	local board = Instance.new("StringValue")
	board.Name = "GemRushBoard"
	board.Value = "[]"
	board.Parent = game:GetService("ReplicatedStorage")
	local WeeklyBoard = require(script.Parent.WeeklyBoard) :: any
	return WeeklyBoard.start(self, board, {
		attr = "RushTitle",
		best = "RushBest",
		title = Rush.TITLE,
		icon = "💎",
		color = "#ffb3ec",
		stroke = "#4a1740",
		rows = Server.ROWS,
		label = "Gem Rush",
	})
end

return Server
