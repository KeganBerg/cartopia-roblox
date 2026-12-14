--!strict
-- The December Advent Calendar (Roblox only; Kegan's ask, 2026-12-09): one free gift a day from
-- December 1 to 25. A day's door opens for everyone at midnight UTC and can only be opened that
-- day: after that it's MISSED. Because the calendar started on December 9, 2026, that year's
-- first days stay open as a catch-up for a while (LAUNCH). Opening CHAMPION doors or more earns a
-- "🎄 Advent Champion" title over the player's head (just for looks).
--
-- server/Advent keeps who opened what and pays the gifts; client/Panels/Advent is the menu (the 🎄
-- button in the HUD's top-right row, shown only in December). Gift amounts here were shown to
-- Kegan before going in: ask him before changing them.

local Advent = {}

Advent.FIRST, Advent.LAST = 1, 25
Advent.MONTH = 12
-- Doors opened for the title.
Advent.CHAMPION = 20
Advent.TITLE = "Advent Champion"

-- The launch year's late start: doors up to `upTo` can still be opened until `untilDay` (so
-- nobody has missed 8 days on the day it appears).
Advent.LAUNCH = { year = 2026, upTo = 8, untilDay = 15 }

-- "Small coins" and "Big coins" grow with the player's level.
Advent.COINS = {
	s = { base = 500, perLevel = 150 },
	b = { base = 1500, perLevel = 400 },
}

-- What a gift can hold: coins ("s"/"b"), bucks (gems), parts, fuel, crate (+ crates, a count),
-- rolls (Lucky Rolls), potion (+ potions, a count; ids from shared/RollOdds). big = a ⭐ day.
export type Gift = {
	coins: string?,
	bucks: number?,
	parts: number?,
	fuel: number?,
	crate: string?,
	crates: number?,
	rolls: number?,
	potion: string?,
	potions: number?,
	big: boolean?,
}

Advent.GIFTS = {
	[1] = { coins = "s", rolls = 3 },
	[2] = { fuel = 5, parts = 10 },
	[3] = { crate = "street" },
	[4] = { potion = "lucky" },
	[5] = { crate = "garage", bucks = 15, big = true },
	[6] = { rolls = 5 },
	[7] = { coins = "s" },
	[8] = { parts = 10, potion = "lucky" },
	[9] = { crate = "street", rolls = 3 },
	[10] = { potion = "super", bucks = 25, big = true },
	[11] = { coins = "b" },
	[12] = { crate = "garage" },
	[13] = { rolls = 8 },
	[14] = { potion = "lucky", potions = 2 },
	[15] = { crate = "gold", big = true },
	[16] = { coins = "s", fuel = 10 },
	[17] = { parts = 20 },
	[18] = { crate = "garage", rolls = 5 },
	[19] = { potion = "super" },
	[20] = { coins = "b", bucks = 40, big = true },
	[21] = { rolls = 10 },
	[22] = { potion = "mega" },
	[23] = { crate = "gold" },
	[24] = { coins = "b", potion = "miracle" },
	[25] = { crate = "diamond", rolls = 25, bucks = 50, big = true },
} :: { [number]: Gift }

-- Free crate sources by crate (the town's freeCrates list; game/cups.ts freeCrateOf picks the
-- crate from the prefix: "gift:" Street, "arcade:" Gold, anything else Garage, "advent-diamond:"
-- Diamond via shared/Generous).
Advent.CRATE_SOURCE = { street = "gift:advent", garage = "advent", gold = "arcade:advent", diamond = "advent-diamond:" }
Advent.DIAMOND_PREFIX = "advent-diamond:"

Advent.CRATE_NAME = { street = "Street Crate", garage = "Garage Crate", gold = "Gold Crate", diamond = "Diamond Crate" }
Advent.POTION_NAME = { lucky = "Lucky Potion", super = "Super Lucky Potion", mega = "Mega Lucky Potion", miracle = "Miracle Potion" }
Advent.POTION_ICON = { lucky = "🧪", super = "⚗️", mega = "🔮", miracle = "🌟" }
Advent.CRATE_ICON = { street = "📦", garage = "🎁", gold = "🏆", diamond = "💎" }

-- Days since the epoch → { year, month, day } (UTC). (os.date isn't in plain Luau tests' way: done
-- by hand, the civil-from-days method.)
function Advent.civil(seconds: number): (number, number, number)
	local z = math.floor(seconds / 86400) + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local d = doy - math.floor((153 * mp + 2) / 5) + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	if m <= 2 then
		y += 1
	end
	return y, m, d
end

-- The calendar's year and today's door at `seconds` (UTC): today is 0 outside December, and
-- may be past 25 (the doors are all shut then, but the calendar still shows till New Year).
function Advent.today(seconds: number): (number, number)
	local y, m, d = Advent.civil(seconds)
	if m ~= Advent.MONTH then
		return y, 0
	end
	return y, d
end

-- Whether the calendar is up (all of December).
function Advent.on(seconds: number): boolean
	local _, d = Advent.today(seconds)
	return d > 0
end

-- Seconds to the next midnight UTC (the next door).
function Advent.untilNext(seconds: number): number
	return 86400 - (math.floor(seconds) % 86400)
end

-- A door's state: "claimed", "open" (today's), "catchup" (an earlier door still open at launch),
-- "missed" or "locked" (not yet).
function Advent.state(day: number, year: number, today: number, claimed: { [number]: any }): string
	if claimed[day] then
		return "claimed"
	end
	if today <= 0 or day > today then
		return "locked"
	end
	if day == today then
		return "open"
	end
	local L = Advent.LAUNCH
	if year == L.year and day <= L.upTo and today <= L.untilDay then
		return "catchup"
	end
	return "missed"
end

-- Whether a door can be opened now.
function Advent.canOpen(day: number, year: number, today: number, claimed: { [number]: any }): boolean
	if not Advent.GIFTS[day] then
		return false
	end
	local s = Advent.state(day, year, today, claimed)
	return s == "open" or s == "catchup"
end

-- How many doors can be opened now (the HUD badge).
function Advent.waiting(year: number, today: number, claimed: { [number]: any }): number
	local n = 0
	for day = Advent.FIRST, Advent.LAST do
		if Advent.canOpen(day, year, today, claimed) then
			n += 1
		end
	end
	return n
end

function Advent.count(claimed: { [number]: any }): number
	local n = 0
	for day = Advent.FIRST, Advent.LAST do
		if claimed[day] then
			n += 1
		end
	end
	return n
end

function Advent.coinsFor(kind: string?, level: number): number
	local c = kind and Advent.COINS[kind]
	if not c then
		return 0
	end
	return c.base + c.perLevel * math.max(1, math.floor(level))
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

-- A gift's parts for drawing: { icon, text } each, biggest first. level picks the coins.
function Advent.items(gift: Gift, level: number): { { kind: string, icon: string, text: string } }
	local out = {}
	if gift.crate then
		local n = gift.crates or 1
		table.insert(out, { kind = `crate:{gift.crate}`, icon = Advent.CRATE_ICON[gift.crate] or "🎁", text = `{if n > 1 then `{n} ` else ""}{Advent.CRATE_NAME[gift.crate] or "Crate"}{if n > 1 then "s" else ""}` })
	end
	if gift.potion then
		local n = gift.potions or 1
		table.insert(out, { kind = `potion:{gift.potion}`, icon = Advent.POTION_ICON[gift.potion] or "🧪", text = `{if n > 1 then `{n} ` else ""}{Advent.POTION_NAME[gift.potion] or "Potion"}{if n > 1 then "s" else ""}` })
	end
	if gift.bucks then
		table.insert(out, { kind = "bucks", icon = "💎", text = `{gift.bucks} gems` })
	end
	if gift.rolls then
		table.insert(out, { kind = "rolls", icon = "🎲", text = `{gift.rolls} Lucky Rolls` })
	end
	if gift.coins then
		table.insert(out, { kind = if gift.coins == "b" then "bigcoin" else "coin", icon = "🪙", text = `{commas(Advent.coinsFor(gift.coins, level))} coins` })
	end
	if gift.parts then
		table.insert(out, { kind = "parts", icon = "🔩", text = `{gift.parts} parts` })
	end
	if gift.fuel then
		table.insert(out, { kind = "fuel", icon = "⛽", text = `{gift.fuel} fuel` })
	end
	return out
end

-- Several gifts added up (Open All), drawn like one gift's parts: { icon, text } each.
function Advent.itemsAll(gifts: { Gift }, level: number): { { kind: string, icon: string, text: string } }
	local crates: { [string]: number } = {}
	local potions: { [string]: number } = {}
	local sum = { bucks = 0, rolls = 0, coins = 0, parts = 0, fuel = 0 }
	for _, g in gifts do
		if g.crate then
			crates[g.crate] = (crates[g.crate] or 0) + (g.crates or 1)
		end
		if g.potion then
			potions[g.potion] = (potions[g.potion] or 0) + (g.potions or 1)
		end
		sum.bucks += g.bucks or 0
		sum.rolls += g.rolls or 0
		sum.coins += Advent.coinsFor(g.coins, level)
		sum.parts += g.parts or 0
		sum.fuel += g.fuel or 0
	end
	local out = {}
	local function plural(n: number, name: string): string
		return `{if n > 1 then `{n} ` else ""}{name}{if n > 1 then "s" else ""}`
	end
	for _, kind in { "diamond", "gold", "garage", "street" } do
		if crates[kind] then
			table.insert(out, { kind = `crate:{kind}`, icon = Advent.CRATE_ICON[kind], text = plural(crates[kind], Advent.CRATE_NAME[kind]) })
		end
	end
	for _, kind in { "miracle", "mega", "super", "lucky" } do
		if potions[kind] then
			table.insert(out, { kind = `potion:{kind}`, icon = Advent.POTION_ICON[kind], text = plural(potions[kind], Advent.POTION_NAME[kind]) })
		end
	end
	if sum.bucks > 0 then
		table.insert(out, { kind = "bucks", icon = "💎", text = `{sum.bucks} gems` })
	end
	if sum.rolls > 0 then
		table.insert(out, { kind = "rolls", icon = "🎲", text = `{sum.rolls} Lucky Rolls` })
	end
	if sum.coins > 0 then
		table.insert(out, { kind = "coin", icon = "🪙", text = `{commas(sum.coins)} coins` })
	end
	if sum.parts > 0 then
		table.insert(out, { kind = "parts", icon = "🔩", text = `{sum.parts} parts` })
	end
	if sum.fuel > 0 then
		table.insert(out, { kind = "fuel", icon = "⛽", text = `{sum.fuel} fuel` })
	end
	return out
end

-- The gift in words for a toast: "Garage Crate and 15 gems".
function Advent.describe(gift: Gift, level: number): string
	local bits = {}
	for _, it in Advent.items(gift, level) do
		table.insert(bits, it.text)
	end
	if #bits <= 1 then
		return bits[1] or "a gift"
	end
	return table.concat(bits, ", ", 1, #bits - 1) .. " and " .. bits[#bits]
end

-- The claimed doors as an attribute string ("1,2,9") and back.
function Advent.encode(claimed: { [number]: any }): string
	local bits = {}
	for day = Advent.FIRST, Advent.LAST do
		if claimed[day] then
			table.insert(bits, tostring(day))
		end
	end
	return table.concat(bits, ",")
end

function Advent.decode(text: any): { [number]: boolean }
	local out: { [number]: boolean } = {}
	if type(text) == "string" then
		for n in string.gmatch(text, "%d+") do
			local d = tonumber(n)
			if d and Advent.GIFTS[d] then
				out[d] = true
			end
		end
	end
	return out
end

return Advent
