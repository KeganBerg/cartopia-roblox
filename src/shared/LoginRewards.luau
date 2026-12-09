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

-- Free crate sources (the prefix picks the crate: game/cups.ts freeCrateOf, shared/Generous).
Login.CRATE_SOURCE = { street = "gift:login", garage = "login", gold = "arcade:login" }

export type Record = { day: number, step: number, run: number, total: number }

-- UTC day number.
function Login.dayOf(seconds: number): number
	return math.floor(seconds / 86400)
end

function Login.untilNext(seconds: number): number
	return 86400 - (math.floor(seconds) % 86400)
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
		return { day = 0, step = 0, run = 0, total = 0 }
	end
	return { day = n(raw.day, 1e7), step = n(raw.step, Login.DAYS), run = n(raw.run, 1e6), total = n(raw.total, 1e7) }
end

-- Today's claim from `rec`: the step (1..7) and the days in a row after claiming, or nil when
-- today's is already claimed.
function Login.nextOf(rec: Record, today: number): (number?, number)
	if rec.day == today and rec.step > 0 then
		return nil, rec.run
	end
	local inRow = rec.day == today - 1 and rec.step > 0
	local step = if inRow or (not Login.RESET_ON_MISS and rec.step > 0) then (rec.step % Login.DAYS) + 1 else 1
	return step, if inRow then rec.run + 1 else 1
end

-- What the menu shows: { claimed = today's taken, step = the day lit up (today's, or the one just
-- claimed), done = days ticked off this run, run = days in a row (counting today once claimed) }.
function Login.view(rec: Record, today: number): { claimed: boolean, step: number, done: number, run: number }
	local step = Login.nextOf(rec, today)
	if step == nil then
		return { claimed = true, step = rec.step, done = rec.step, run = rec.run }
	end
	-- Not yet claimed: the run so far only counts if it's still alive.
	return { claimed = false, step = step, done = step - 1, run = if step > 1 or rec.day == today - 1 then rec.run else 0 }
end

-- The record as the player's "Login" attribute ("day,step,run") and back.
function Login.encode(rec: Record): string
	return `{rec.day},{rec.step},{rec.run}`
end

function Login.decode(text: any): Record?
	if type(text) ~= "string" then
		return nil
	end
	local d, s, r = string.match(text, "^(%d+),(%d+),(%d+)$")
	if not d then
		return nil
	end
	return Login.clean({ day = d, step = s, run = r })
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
		return if n >= 10000 then `{math.floor(n / 100) / 10}K` else tostring(n)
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
