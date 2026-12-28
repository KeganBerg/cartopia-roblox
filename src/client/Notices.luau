--!strict
-- The one spot on the main screen for things that come up by themselves, and the queue behind it
-- (Kegan, 2026-12-26: "the main screen can't be crowded with a bunch of notifications ... how do
-- we make the notifications come cleanly, like cascading, one after the other").
--
-- Everything that appears without the player asking goes through here: the toasts (client/Hud and
-- any module dropping one into the HUD's Toasts list), the top-centre stack's passing cards (a
-- Side Quest's banner, the storm warning, After Dark's invite, a new Explorer's Book page, a
-- knock at the door, the derby's and the story's calls, the Grand Prix's GO card) and the arrival
-- titles (client/PlaceBanner). Only one shows at a time: it comes in, stays a moment and goes,
-- then the next one comes.
--   * Order: rank first (1 the player's own doings and urgent calls, 2 the world's news, 3 tips),
--     then first come, first served.
--   * Repeats merge: a notice pushed under a key that's already waiting takes its place (the
--     newest words), and the same words as the one on screen are dropped.
--   * Stale ones drop out instead of queueing up: each kind has a shelf life.
--   * Nothing comes up over the plot picker, a menu or a pop-up; the world's news and tips also
--     wait out a race, a secret place underground and the tutorial.
--   * Answers to the player's own tap don't queue: client/Hud draws them at once (Notices.now
--     clears a toast in the way first), so there's still only ever one toast on screen.
-- Running events don't sit here at all: they live on the event tag under the top-left corner
-- (client/HubEvents' pill), which the Grand Prix and any live event share.

local Players = game:GetService("Players")

local Picking = require(script.Parent.Picking)
local RaceLock = require(script.Parent.RaceLock) :: any
local MenuTouch = require(script.Parent.MenuTouch) :: any

local Notices = {}

-- How long a toast stays, and how long when others are waiting behind it.
Notices.HOLD = 3.4
Notices.HOLD_BUSY = 2.4
-- The breath between one notice going and the next coming.
Notices.GAP = 0.35
-- Seconds a notice may wait before it's dropped, by kind.
Notices.SHELF = { activity = 45, news = 60, tip = 600, card = 120 }
-- The longest a card holds the spot (a card that never goes by itself still lets the queue on).
Notices.CARD_CAP = 16
-- Most toasts waiting at once: past it the oldest of the least urgent drops.
Notices.MAX_WAITING = 5

export type Item = {
	key: string,
	rank: number,
	kind: string, -- "activity", "news", "tip" or "card"
	text: string?, -- a toast's words
	show: (() -> GuiObject?)?, -- a card's builder: returns the card (it leaves on its own)
	quiet: boolean?, -- a card that may come up during a race (it's about the race)
	again: boolean?, -- a card a race sent away comes back after it (a found page)
	at: number,
	n: number,
}

local queue: { Item } = {}
local pushes = 0
local current: Item? = nil
local currentFrame: GuiObject? = nil
local currentSince = 0
local freeAt = 0
-- A reply to a tap (Notices.now) has the toast spot until then.
local replyUntil = 0
local started = false

-- Set by client/Hud: draws a toast in the HUD's Toasts list and returns it.
Notices.drawToast = nil :: ((text: string) -> GuiObject?)?
-- Set by client/Hud: a menu, the Daily Rewards or Advent sheet, or a pop-up covers the screen.
Notices.covered = nil :: (() -> boolean)?
-- Set by client/Hud: whether the tutorial is still running.
Notices.tutorial = nil :: (() -> boolean)?
-- Set by client/Hud: sends a toast away.
Notices.dropToast = nil :: ((GuiObject) -> ())?

-- Set by client/Hud: its ScreenGui (a race screen turns it off).
Notices.gui = nil :: ScreenGui?

local function hudGui(): ScreenGui?
	if Notices.gui and Notices.gui.Parent then
		return Notices.gui
	end
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("Cartopia")
	return if g and g:IsA("ScreenGui") then g else nil
end

local function exploring(): boolean
	local ok, ex = pcall(function()
		return (require(script.Parent.Exploring) :: any).active()
	end)
	return ok and ex == true
end

local function racing(): boolean
	if RaceLock.active() then
		return true
	end
	local lp = Players.LocalPlayer
	if lp and (lp:GetAttribute("Racing") == true or lp:GetAttribute("InDerby") == true or lp:GetAttribute("Leaping") ~= nil or lp:GetAttribute("MineRide") == true) then
		return true
	end
	local pg = lp and lp:FindFirstChild("PlayerGui")
	local race = pg and pg:FindFirstChild("Race")
	return race ~= nil and race:FindFirstChild("RaceScreen") ~= nil
end

-- Down in Canary Deep (client/Mine): invites and stories wait, its own quest's steps still show.
local function mining(): boolean
	local lp = Players.LocalPlayer
	return lp ~= nil and (lp:GetAttribute("InMine") == true or lp:GetAttribute("MineLeap") == true)
end

local function arrivalUp(): boolean
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChild("PlayerGui")
	local pb = pg and pg:FindFirstChild("PlaceBanner")
	return pb ~= nil and pb:FindFirstChild("Arrival") ~= nil
end

-- The flashing-lights warning hasn't been answered yet (Popups/Kit.launchHold): it comes first.
local function launching(): boolean
	local ok, hold = pcall(function()
		return (require(script.Parent.Popups.Kit) :: any).launchHold()
	end)
	return ok and hold == true
end

-- A pop-up is up (Popups/Kit): from the moment it's asked for, before its sheet has covered the
-- screen (a new page's card slipped in under a secret's prize card, Studio run 2026-12-28).
local function popupUp(): boolean
	local ok, key = pcall(function()
		return (require(script.Parent.Popups.Kit) :: any).showing()
	end)
	return ok and key ~= nil
end

-- Whether nothing may come up at all just now.
local function screenBusy(): boolean
	if Picking.active() then
		return true
	end
	local lp = Players.LocalPlayer
	if lp and lp:GetAttribute("NeedsPlot") == true then
		return true
	end
	if launching() or popupUp() then
		return true
	end
	local g = hudGui()
	if g and not g.Enabled then
		return true
	end
	-- An arrival title in the middle of the screen (client/PlaceBanner) has its moment first.
	if arrivalUp() then
		return true
	end
	if Notices.covered then
		local ok, c = pcall(Notices.covered :: any)
		if ok and c then
			return true
		end
	elseif MenuTouch.open() then
		return true
	end
	return false
end

-- Whether this one waits for now (the screen being free aside).
local function holds(it: Item): boolean
	if it.kind == "news" or it.kind == "tip" then
		if racing() or exploring() then
			return true
		end
	elseif it.kind == "card" and not it.quiet and (racing() or (mining() and string.sub(it.key, 1, 8) ~= "c:quest:")) then
		return true
	end
	-- The world's news and invites wait for the tutorial as tips do ("GRAND PRIX: LIVE!" came up over
	-- its first building step; new-player tour, 2026-12-26). The event tag still says what's on.
	if (it.kind ~= "activity" and it.rank >= 2) and Notices.tutorial then
		local ok, t = pcall(Notices.tutorial :: any)
		if ok and t then
			return true
		end
	end
	return false
end

local function dropStale()
	local now = os.clock()
	for i = #queue, 1, -1 do
		local it = queue[i]
		if now - it.at > (Notices.SHELF[it.kind] or 30) then
			table.remove(queue, i)
		end
	end
end

-- Whether the card on screen has gone (or held the spot long enough).
local function cardGone(f: GuiObject?): boolean
	if not f or not f.Parent then
		return true
	end
	local name = f.Name
	if string.sub(name, -3) == "Out" then
		return true
	end
	if not f.Visible then
		return true
	end
	return os.clock() - currentSince > Notices.CARD_CAP
end

local function finish()
	current = nil
	currentFrame = nil
	freeAt = math.max(os.clock() + Notices.GAP, replyUntil)
end

local pump: () -> ()

local function showToast(it: Item)
	local draw = Notices.drawToast
	if not draw or not it.text then
		finish()
		return
	end
	local ok, f = pcall(draw, it.text)
	if not ok then
		warn("[Cartopia] notice:", f)
		finish()
		return
	end
	currentFrame = f
	local mine = it
	local hold = if #queue > 0 then Notices.HOLD_BUSY else Notices.HOLD
	-- Longer words stay a little longer.
	hold += math.clamp((#it.text - 40) / 40, 0, 1.2)
	task.delay(hold, function()
		if current == mine then
			if currentFrame and Notices.dropToast then
				pcall(Notices.dropToast :: any, currentFrame)
			end
			finish()
			pump()
		end
	end)
end

local function showCard(it: Item)
	local show = it.show
	if not show then
		finish()
		return
	end
	local ok, f = pcall(show)
	if not ok then
		warn("[Cartopia] notice card:", f)
		finish()
		return
	end
	if typeof(f) ~= "Instance" or not (f :: Instance):IsA("GuiObject") then
		-- (Its own code chose not to show it after all.)
		finish()
		return
	end
	currentFrame = f :: GuiObject
end

-- Picks the next notice and puts it up, if the spot is free.
pump = function()
	if current then
		if current.kind == "card" and cardGone(currentFrame) then
			finish()
		elseif current.kind == "card" and not current.quiet and racing() then
			-- A race began under it: its timer comes up in the same place.
			local it: Item = current
			Notices.dropCard()
			if it.again then
				it.at = os.clock()
				table.insert(queue, it)
			end
		else
			return
		end
	end
	dropStale()
	if #queue == 0 or os.clock() < freeAt or screenBusy() then
		return
	end
	table.sort(queue, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.n < b.n
	end)
	for i, it in queue do
		if not holds(it) then
			table.remove(queue, i)
			current = it
			currentSince = os.clock()
			if it.kind == "card" then
				showCard(it)
			else
				showToast(it)
			end
			if not current then
				-- (It didn't come up after all: on to the next.)
				task.defer(pump)
			end
			return
		end
	end
end

local function add(it: Item)
	-- The same words as the toast on screen: already said.
	if current and current.text and it.text and current.text == it.text then
		return
	end
	for i, q in queue do
		if q.key == it.key then
			-- Merged: the newest words, in the first one's place in line.
			it.n = q.n
			queue[i] = it
			task.defer(pump)
			return
		end
	end
	table.insert(queue, it)
	-- Too many toasts waiting: the oldest of the least urgent goes (cards always keep their turn:
	-- an invite or a found page is never lost to a pile of coin toasts).
	while true do
		-- (Tips go first, then the oldest of the player's own news, then the world's: an event
		-- starting is worth more than a coin line from a minute ago.)
		local DROP = { tip = 1, activity = 2, news = 3 }
		local toasts, worst = 0, nil
		for i, q in queue do
			if q.kind ~= "card" then
				toasts += 1
				local w = if worst then queue[worst] else nil
				if not w or DROP[q.kind] < DROP[w.kind] or (q.kind == w.kind and q.n < w.n) then
					worst = i
				end
			end
		end
		if toasts <= Notices.MAX_WAITING or not worst then
			break
		end
		table.remove(queue, worst)
	end
	task.defer(pump)
end

-- Takes the card or toast on screen away: a race starts (client/SkiRuns).
function Notices.dropCard()
	local f = currentFrame
	if not current or current.quiet then
		return
	end
	if f and f.Parent then
		if current.kind ~= "card" and Notices.dropToast then
			pcall(Notices.dropToast :: any, f)
		else
			f:Destroy()
		end
	end
	finish()
end

-- Queues a toast. kind: "activity" (default, rank 1), "news" (the world's: rank 2, waits out
-- races, secret places and the tutorial) or "tip" (rank 3, waits for the tutorial). key merges repeats (default:
-- the words themselves).
function Notices.toast(text: string, kind: string?, key: string?)
	local k = kind or "activity"
	pushes += 1
	add({
		key = key or `t:{text}`,
		rank = if k == "news" then 2 elseif k == "tip" then 3 else 1,
		kind = k,
		text = text,
		at = os.clock(),
		n = pushes,
	})
end

-- Queues a card for the spot. show builds it (in the top-centre stack, or anywhere) and returns
-- it; the spot is free again once it's gone (no parent, hidden, or renamed "...Out" as it
-- shrinks away), or after CARD_CAP seconds. opts.rank (default 1), opts.quiet (may show during a
-- race). opts.again: a race that starts under it only puts it off till afterwards.
function Notices.card(key: string, show: () -> GuiObject?, opts: { rank: number?, quiet: boolean?, again: boolean? }?)
	pushes += 1
	add({
		key = `c:{key}`,
		rank = (opts and opts.rank) or 1,
		kind = "card",
		show = show,
		quiet = opts and opts.quiet,
		again = opts and opts.again,
		at = os.clock(),
		n = pushes,
	})
end

-- A reply to the player's own tap is about to be drawn at once: a toast in the spot goes first,
-- so two never sit on screen together. (A card in the spot stays: the reply draws under it.)
function Notices.now()
	-- (Whatever is in the spot, or nothing: the next in line waits till the reply has been read,
	-- as drawing a toast takes the one before it away.)
	replyUntil = os.clock() + Notices.HOLD
	freeAt = math.max(freeAt, replyUntil)
	if current and current.kind ~= "card" then
		if currentFrame and Notices.dropToast then
			pcall(Notices.dropToast :: any, currentFrame)
		end
		finish()
	end
end

-- Whether a notice is on screen now.
function Notices.onScreen(): boolean
	return current ~= nil
end

-- Whether the top of the screen is taken: a notice, or an arrival title. A place's own standing
-- hint (the Dragway's, the Grand Prix grid's) steps aside for it, so banners never pile up there
-- (new-player tour, 2026-12-26).
function Notices.taken(): boolean
	return current ~= nil or arrivalUp()
end

-- Whether anything holds the spot just now (or is waiting for it).
function Notices.busy(): boolean
	return current ~= nil or #queue > 0
end

-- How many are waiting (for previews and tests).
function Notices.waiting(): number
	return #queue
end

-- Drops anything waiting under this key (its moment has passed: the event ended, you arrived).
function Notices.cancel(key: string)
	for i = #queue, 1, -1 do
		if queue[i].key == `c:{key}` or queue[i].key == key then
			table.remove(queue, i)
		end
	end
end

-- For previews (tools/emulate): ends what's on screen and shows the next. False once empty.
function Notices._step(): boolean
	if current then
		if currentFrame then
			if current.kind == "card" then
				currentFrame.Name ..= "Out"
				currentFrame.Visible = false
			elseif Notices.dropToast then
				pcall(Notices.dropToast :: any, currentFrame)
			end
		end
		finish()
	end
	freeAt = 0
	pump()
	return current ~= nil
end

-- For previews: why nothing comes up just now ("" when something could).
function Notices._why(): string
	if Picking.active() then
		return "picking"
	end
	local lp = Players.LocalPlayer
	if lp and lp:GetAttribute("NeedsPlot") == true then
		return "needs a plot"
	end
	if launching() then
		return "launch warning"
	end
	local g = hudGui()
	if g and not g.Enabled then
		return "HUD off"
	end
	if Notices.covered and Notices.covered() then
		return "covered"
	end
	if racing() then
		return "racing"
	end
	return if current then `showing {current.key}` else ""
end

-- For tests: everything cleared.
function Notices._reset()
	queue = {}
	current = nil
	currentFrame = nil
	freeAt = 0
	replyUntil = 0
end

-- Runs once with the HUD: looks again a few times a second (a menu closing, a race ending, a
-- card shrinking away).
function Notices.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(pump)
			if not ok then
				warn("[Cartopia] notices:", err)
			end
		end
	end)
end

Notices._pump = function()
	pump()
end

return Notices
