--!strict
-- Daily Rewards: a 7-day login streak (Roblox only; Kegan's ask and table, approved 2026-12-09).
-- The first day a player claims is Day 1; each next UTC day in a row moves them one day along and
-- the gifts grow up to Day 7's big one. Missing a day sends them back to Day 1, and after Day 7
-- it starts again at Day 1. Ask Kegan before changing any gift or rule here.
--
-- server/LoginRewards keeps each player's streak and pays; client/Panels/Login is the menu (opened
-- by itself on the first login of the day, client/Popups/LoginRewards) with a HUD badge.
-- Gifts use the Advent Calendar's gift shape and words (shared/Advent).

local Advent = (if (getfenv(1) :: any).game
	then require((getfenv(1) :: any).game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Advent"))
	else (require :: any)("./Advent")) :: any

local Login = {}

Login.DAYS = 7
-- A missed day sends the player back to Day 1.
Login.RESET_ON_MISS = true

Login.GIFTS = {
	[1] = { coins = "s", rolls = 3 },
	[2] = { parts = 10, fuel = 5 },
	[3] = { crate = "street", bucks = 5 },
	[4] = { potion = "lucky", rolls = 5 },
	[5] = { coins = "b", bucks = 10 },
	[6] = { crate = "garage", potion = "super" },
	[7] = { crate = "gold", rolls = 10, bucks = 35, big = true },
}

-- Free crate sources (the prefix picks the crate: game/cups.ts freeCrateOf, shared/Generous; the
-- Diamond Crate shares the Advent Calendar's prefix).
Login.CRATE_SOURCE = { street = "gift:login", garage = "login", gold = "arcade:login", diamond = "advent-diamond:login" }

-- Streak prizes (Kegan picked "Build all as shown", 2026-12-22): once ever each, the first time
-- the days in a row reach `at` (the run keeps counting past Day 7). The titles show over the
-- player's head ("StreakTitle", the best one); the aura is never rolled (RollOdds.STREAK_AURAS).
Login.MILESTONES = {
	{ at = 7, title = "onfire" },
	{ at = 14, aura = "streakflame" },
	{ at = 30, crate = "diamond", title = "legend" },
}
Login.TITLES = { onfire = "🔥 On Fire", legend = "👑 Streak Legend" }
Login.TITLE_ICON = { onfire = "🔥", legend = "👑" }
-- The aura's name (RollOdds.AURA_NAMES has it too).
Login.AURA_NAME = "Streak Flame"

-- The Streak Shield: one free a week (weeks start Monday 00:00 UTC). Missing exactly ONE day
-- uses it and the streak carries on; missing two days in a row still sends you back to Day 1.
Login.SHIELDS = true

export type Record = { day: number, step: number, run: number, total: number, best: number, ms: number, shield: number }

-- UTC day number.
function Login.dayOf(seconds: number): number
	return math.floor(seconds / 86400)
end

function Login.untilNext(seconds: number): number
	return 86400 - (math.floor(seconds) % 86400)
end

-- The week (Monday to Sunday, UTC) a day number is in. Day 0 (1 Jan 1970) was a Thursday.
function Login.weekOf(day: number): number
	return (day + 3) // 7
end

-- A free shield is waiting this week (none used in today's week yet).
function Login.shieldFree(rec: Record, today: number): boolean
	return Login.SHIELDS and rec.shield ~= Login.weekOf(today)
end

-- Milestone i is already won.
function Login.won(rec: Record, i: number): boolean
	return bit32.btest(rec.ms, bit32.lshift(1, i - 1))
end

-- The milestones a run of `run` days wins that `rec` hasn't won yet (their indexes), and the
-- new bit mask.
function Login.newMilestones(rec: Record, run: number): ({ number }, number)
	local out, ms = {}, rec.ms
	for i, m in Login.MILESTONES do
		if run >= m.at and not Login.won(rec, i) then
			table.insert(out, i)
			ms = bit32.bor(ms, bit32.lshift(1, i - 1))
		end
	end
	return out, ms
end

-- The next milestone still to win (index), or nil when all are won.
function Login.nextMilestone(rec: Record): number?
	for i = 1, #Login.MILESTONES do
		if not Login.won(rec, i) then
			return i
		end
	end
	return nil
end

-- The best title won ("legend" over "onfire"), or nil.
function Login.titleOf(rec: Record): string?
	local best: string? = nil
	for i, m in Login.MILESTONES do
		if m.title and Login.won(rec, i) then
			best = m.title
		end
	end
	return best
end

function Login.clean(raw: any): Record
	local function n(v: any, max: number): number
		v = tonumber(v)
		if not v or v ~= v then
			return 0
		end
		return math.clamp(math.floor(v), 0, max)
	end
	if type(raw) ~= "table" then
		return { day = 0, step = 0, run = 0, total = 0, best = 0, ms = 0, shield = 0 }
	end
	local run = n(raw.run, 1e6)
	return {
		day = n(raw.day, 1e7),
		step = n(raw.step, Login.DAYS),
		run = run,
		total = n(raw.total, 1e7),
		best = math.max(run, n(raw.best, 1e6)),
		ms = n(raw.ms, 2 ^ #Login.MILESTONES - 1),
		shield = n(raw.shield, 1e7),
	}
end

-- Today's claim from `rec`: the step (1..7), the days in a row after claiming and whether the
-- week's Streak Shield is spent on a missed day; or nil when today's is already claimed.
function Login.nextOf(rec: Record, today: number): (number?, number, boolean)
	if rec.day == today and rec.step > 0 then
		return nil, rec.run, false
	end
	local inRow = rec.day == today - 1 and rec.step > 0
	local shielded = not inRow and rec.step > 0 and rec.day == today - 2 and Login.shieldFree(rec, today)
	local goesOn = inRow or shielded
	local step = if goesOn or (not Login.RESET_ON_MISS and rec.step > 0) then (rec.step % Login.DAYS) + 1 else 1
	return step, if goesOn then rec.run + 1 else 1, shielded
end

-- What the menu shows: { claimed = today's taken, step = the day lit up (today's, or the one just
-- claimed), done = days ticked off this run, run = days in a row (counting today once claimed) }.
-- saved: today's claim will spend the Streak Shield on yesterday.
function Login.view(rec: Record, today: number): { claimed: boolean, step: number, done: number, run: number, saved: boolean }
	local step, _, saved = Login.nextOf(rec, today)
	if step == nil then
		return { claimed = true, step = rec.step, done = rec.step, run = rec.run, saved = false }
	end
	-- Not yet claimed: the run so far only counts if it's still alive.
	return { claimed = false, step = step, done = step - 1, run = if step > 1 or rec.day == today - 1 then rec.run else 0, saved = saved }
end

-- The record as the player's "Login" attribute ("day,step,run,best,ms,shield") and back (the old
-- three-number form still reads).
function Login.encode(rec: Record): string
	return `{rec.day},{rec.step},{rec.run},{rec.best},{rec.ms},{rec.shield}`
end

function Login.decode(text: any): Record?
	if type(text) ~= "string" then
		return nil
	end
	local d, s, r, rest = string.match(text, "^(%d+),(%d+),(%d+)(.*)$")
	if not d then
		return nil
	end
	local b, m, sh = string.match(rest, "^,(%d+),(%d+),(%d+)$")
	if rest ~= "" and not b then
		return nil
	end
	return Login.clean({ day = d, step = s, run = r, best = b, ms = m, shield = sh })
end

-- A streak prize as gift-card rows ({ kind, icon, text }, as Advent.items): the exact item.
function Login.milestoneItems(i: number): { { kind: string?, icon: string, text: string } }
	local m = Login.MILESTONES[i]
	local out = {}
	if m.crate then
		table.insert(out, { kind = `crate:{m.crate}`, icon = Advent.CRATE_ICON[m.crate] or "🎁", text = "Diamond Crate" })
	end
	if m.aura then
		table.insert(out, { kind = `aura:{m.aura}`, icon = "🔥", text = `{Login.AURA_NAME} aura` })
	end
	if m.title then
		local t = Login.TITLES[m.title]
		table.insert(out, { kind = "title", icon = Login.TITLE_ICON[m.title], text = `Title: {string.match(t, "^%S+%s+(.+)$") or t}` })
	end
	return out
end

function Login.items(step: number, level: number): { { icon: string, text: string } }
	return Advent.items(Login.GIFTS[step], level)
end

function Login.describe(step: number, level: number): string
	return Advent.describe(Login.GIFTS[step], level)
end

function Login.coinsFor(kind: string?, level: number): number
	return Advent.coinsFor(kind, level)
end

-- A day's parts for its tile, biggest first: { kind, icon, text }. kind picks the picture
-- ("coin", "bigcoin", "bucks", "parts", "fuel", "rolls", "crate:<id>", "potion:<id>"); icon is the
-- emoji stand-in; text is the amount ("950", "×1").
function Login.chips(step: number, level: number): { { kind: string, icon: string, text: string } }
	local g = Login.GIFTS[step]
	local out = {}
	local function short(n: number): string
		if n >= 10000 then
			return `{math.floor(n / 100) / 10}K`
		end
		return if n >= 1000 then string.format("%d,%03d", n // 1000, n % 1000) else tostring(n)
	end
	if g.crate then
		table.insert(out, { kind = `crate:{g.crate}`, icon = Advent.CRATE_ICON[g.crate] or "🎁", text = `×{g.crates or 1}` })
	end
	if g.potion then
		table.insert(out, { kind = `potion:{g.potion}`, icon = "🧪", text = `×{g.potions or 1}` })
	end
	if g.coins then
		table.insert(out, { kind = if g.coins == "b" then "bigcoin" else "coin", icon = if g.coins == "b" then "💰" else "🪙", text = short(Advent.coinsFor(g.coins, level)) })
	end
	if g.bucks then
		table.insert(out, { kind = "bucks", icon = "💎", text = tostring(g.bucks) })
	end
	if g.rolls then
		table.insert(out, { kind = "rolls", icon = "🎲", text = tostring(g.rolls) })
	end
	if g.parts then
		table.insert(out, { kind = "parts", icon = "🔩", text = tostring(g.parts) })
	end
	if g.fuel then
		table.insert(out, { kind = "fuel", icon = "⛽", text = tostring(g.fuel) })
	end
	return out
end

return Login
