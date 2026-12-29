--!nocheck
-- Gem crates, Roblox only (Kegan's table, approved 2026-12-10): the Gold and Diamond Crates hold
-- ONLY prizes that the free Lucky Roll never gives (shared/RollOdds): the five gem cars, the
-- crate-only skins, crate hats and Call Cards. No coins, parts or common cars.
--
-- Every prize has a weight (its % on Kegan's table). A prize the player already owns is skipped,
-- and its share goes to the rest in proportion, so a gem crate never gives a duplicate. The odds
-- shown in the crate menu are worked out the same way from what the player owns, so the numbers
-- on screen are always the ones rolled (Roblox asks for accurate odds on paid random items).
--
-- Pity: Gold, after 5 opens in a row with no Legendary prize the next one is Legendary; Diamond,
-- after 10 in a row with no car the next one is a car.
--
-- apply(need) (from shared/Generous.apply, so both server and client) swaps the web game's crate
-- functions for these on the two gem crates; Street and Garage keep the web's own.

local GemCrates = {}

-- Kegan's table. kind: car / skin / hats / cards (a group shares its % evenly; Call Cards by the
-- web's tier weights). legendary marks what counts for Gold's pity.
GemCrates.TABLE = {
	gold = {
		pity = { every = 6, tier = "legendary" },
		prizes = {
			{ kind = "car", id = "salon", pct = 4, legendary = true },
			{ kind = "skin", ids = { "horizon", "coldsnap", "quicksilver", "holofoil", "rime", "mercury", "dragonhide" }, pct = 12, legendary = true },
			{ kind = "skin", ids = { "aurora", "nightdrive", "goldleaf" }, pct = 24 },
			{ kind = "skin", ids = { "static" }, pct = 10 },
			{ kind = "hats", ids = { "pirate", "tophat", "propeller", "pinkcowboy" }, pct = 20 },
			{ kind = "cards", tiers = { "epic", "legendary" }, pct = 30 },
		},
	},
	diamond = {
		pity = { every = 11, tier = "car" },
		prizes = {
			{ kind = "car", id = "salon", pct = 5 },
			{ kind = "car", id = "lambo", pct = 5 },
			{ kind = "car", id = "sovereign", pct = 3 },
			{ kind = "car", id = "orafo", pct = 1.5 },
			{ kind = "car", id = "fulmine", pct = 0.5 },
			{ kind = "skin", ids = { "custompaint" }, pct = 5 },
			{ kind = "skin", ids = { "horizon", "coldsnap", "quicksilver", "holofoil", "rime", "mercury", "dragonhide" }, pct = 35 },
			{ kind = "hats", ids = { "crown", "viking", "pirate", "tophat" }, pct = 15 },
			{ kind = "cards", tiers = { "legendary" }, pct = 30 },
		},
	},
}

-- The cars that left the Lucky Roll for the gem crates (shared/RollOdds leaves them out).
GemCrates.CARS = { "salon", "lambo", "sovereign", "orafo", "fulmine" }

local M: any = nil -- the Game modules, once apply() has run

-- Whether crate `id` is a gem crate (once apply() has run; before it, the web's crates as they are).
function GemCrates.is(id: string?): boolean
	return M ~= nil and id ~= nil and GemCrates.TABLE[id] ~= nil
end

-- Every prize of crate `id` with its own weight (in % of a crate where nothing is owned yet):
-- { kind = "car"|"skin"|"hat"|"callcard", id, part (skins), tier, legendary, w }.
function GemCrates.items(id: string): { any }
	local t = GemCrates.TABLE[id]
	local out = {}
	for _, p in t.prizes do
		if p.kind == "car" then
			table.insert(out, { kind = "car", id = p.id, tier = "car", legendary = p.legendary == true, w = p.pct })
		elseif p.kind == "skin" then
			for _, sid in p.ids do
				local part = false
				local def = nil
				if sid == M.data.CUSTOM_PAINT.id then
					def = M.data.CUSTOM_PAINT
				else
					for _, d in M.data.SKINS do
						if d.id == sid then
							def = d
						end
					end
					if not def then
						for _, d in M.data.MOD_SKINS do
							if d.id == sid then
								def, part = d, true
							end
						end
					end
				end
				assert(def, `gem crate skin {sid}`)
				table.insert(out, { kind = "skin", id = sid, part = part, tier = def.tier, legendary = p.legendary == true, w = p.pct / #p.ids })
			end
		elseif p.kind == "hats" then
			for _, hid in p.ids do
				assert(M.hats.hatDef(hid), `gem crate hat {hid}`)
				table.insert(out, { kind = "hat", id = hid, tier = "hat", legendary = p.legendary == true, w = p.pct / #p.ids })
			end
		elseif p.kind == "cards" then
			local cards, total = {}, 0
			for _, c in M.callCards.CALL_CARDS do
				if c.tier and table.find(p.tiers, c.tier) then
					table.insert(cards, c)
					total += M.callCards.CALL_WEIGHT[c.tier]
				end
			end
			for _, c in cards do
				table.insert(out, { kind = "callcard", id = c.id, tier = c.tier, legendary = c.tier == "legendary", w = p.pct * M.callCards.CALL_WEIGHT[c.tier] / total })
			end
		end
	end
	return out
end

-- What a player owns, as the crate opener passes it (game/store.ts openCrate): their cars and
-- { skins, modSkins, hats, callCards }.
local function has(it: any, cars: { any }, owned: any): boolean
	if it.kind == "car" then
		for _, c in cars or {} do
			if c.model == it.id then
				return true
			end
		end
		return false
	elseif it.kind == "skin" then
		return table.find((if it.part then owned.modSkins else owned.skins) or {}, it.id) ~= nil
	elseif it.kind == "hat" then
		return table.find(owned.hats or {}, it.id) ~= nil
	end
	return table.find(owned.callCards or {}, it.id) ~= nil
end

-- The same, from a town's state.
function GemCrates.ownedOf(s: any): ({ any }, any)
	return s.cars or {}, {
		skins = M.crates.crateOwnedSkins(s),
		modSkins = M.data.ownedModSkins(s),
		hats = M.hats.ownedHats(s),
		callCards = M.callCards.ownedCallCards(s),
	}
end

-- Each prize with its chance now (0 to 1; 0 if owned), and whether it's owned.
function GemCrates.chances(id: string, cars: { any }, owned: any): { any }
	local list = GemCrates.items(id)
	local total = 0
	for _, it in list do
		it.have = has(it, cars, owned)
		if not it.have then
			total += it.w
		end
	end
	for _, it in list do
		it.p = if it.have or total <= 0 then 0 else it.w / total
	end
	return list
end

-- How many prizes are still to win.
function GemCrates.left(id: string, cars: { any }, owned: any): number
	local n = 0
	for _, it in GemCrates.items(id) do
		if not has(it, cars, owned) then
			n += 1
		end
	end
	return n
end

local function pityFits(id: string, it: any): boolean
	local tier = GemCrates.TABLE[id].pity.tier
	if tier == "car" then
		return it.kind == "car"
	end
	return it.legendary
end

-- Whether the crate still holds a prize its "within N crates" promise can hand over: once the last
-- one is won, a promised crate gives any other prize, so the menu stops promising.
function GemCrates.promises(id: string, cars: { any }, owned: any): boolean
	for _, it in GemCrates.items(id) do
		if pityFits(id, it) and not has(it, cars, owned) then
			return true
		end
	end
	return false
end

-- Whether a drop counts for the crate's pity (resets the counter).
function GemCrates.pityHit(id: string, d: any): boolean
	if not d then
		return false
	end
	if GemCrates.TABLE[id].pity.tier == "car" then
		return d.kind == "car"
	end
	if d.kind == "car" then
		return d.model == "salon"
	elseif d.kind == "skin" then
		for _, p in GemCrates.TABLE[id].prizes do
			if p.kind == "skin" and p.legendary and table.find(p.ids, d.skin) then
				return true
			end
		end
		return false
	elseif d.kind == "callcard" then
		local c = M.callCards.callCardDef(d.card)
		return c ~= nil and c.tier == "legendary"
	end
	return false
end

-- Picks one prize (nil if every prize is owned). `dry` is the opens in a row without a pity hit.
function GemCrates.pick(id: string, cars: { any }, owned: any, rand: () -> number, dry: number?): any?
	local list = GemCrates.chances(id, cars, owned)
	local every = GemCrates.TABLE[id].pity.every
	local pool = {}
	if (dry or 0) >= every - 1 then
		for _, it in list do
			if not it.have and pityFits(id, it) then
				table.insert(pool, it)
			end
		end
	end
	if #pool == 0 then
		for _, it in list do
			if not it.have then
				table.insert(pool, it)
			end
		end
	end
	if #pool == 0 then
		return nil
	end
	local total = 0
	for _, it in pool do
		total += it.w
	end
	local r = rand() * total
	for _, it in pool do
		r -= it.w
		if r <= 0 then
			return it
		end
	end
	return pool[#pool]
end

-- The drop, in the web game's own shapes (game/crates.ts rollCrate), for the store to apply.
function GemCrates.roll(id: string, cars: { any }, owned: any, rand: () -> number, dry: number?): any?
	local it = GemCrates.pick(id, cars, owned, rand, dry)
	if not it then
		return nil
	end
	if it.kind == "car" then
		local def = M.data.carDef(it.id)
		local uid = "k"
		for _ = 1, 14 do
			local n = math.floor(rand() * 36)
			uid ..= string.sub("0123456789abcdefghijklmnopqrstuvwxyz", n + 1, n + 1)
		end
		return { kind = "car", model = it.id, uid = uid, color = def.colors[math.floor(rand() * #def.colors) + 1] }
	elseif it.kind == "skin" then
		return { kind = "skin", skin = it.id, part = it.part }
	elseif it.kind == "hat" then
		return { kind = "hat", hat = it.id }
	end
	return { kind = "callcard", card = it.id }
end

-- The crate menu's slices (game/crates.ts crateOddsShown's shape), in %, for what's owned now.
function GemCrates.shown(id: string, cars: { any }, owned: any): any
	local o = { coins = 0, jackpot = 0, hat = 0, card = 0, mod = 0, skin = 0, car = 0, piece = 0 }
	local key = { car = "car", skin = "skin", hat = "hat", callcard = "card" }
	for _, it in GemCrates.chances(id, cars, owned) do
		o[key[it.kind]] += it.p * 100
	end
	for k, v in o do
		o[k] = math.round(v * 10) / 10
	end
	return o
end

local applied = false

-- Puts the gem crates' rules in place of the web's for Gold and Diamond (Generous.apply).
function GemCrates.apply(need: (string) -> any)
	if applied then
		return
	end
	applied = true
	M = { crates = need("crates"), data = need("data"), hats = need("hats"), callCards = need("callCards"), store = need("store") }
	local crates, callCards = M.crates, M.callCards
	for _, c in crates.CRATES do
		local t = GemCrates.TABLE[c.id]
		if t then
			c.pity = { every = t.pity.every, tier = t.pity.tier }
		end
	end
	-- What the menu reads owned things from: this player's town (the client's store).
	local function mine(): ({ any }, any)
		local s = M.store.useGame.getState()
		return GemCrates.ownedOf(s)
	end
	local webRoll = crates.rollCrate
	crates.rollCrate = function(c, level, cars, rand, owned, dry)
		if GemCrates.is(c.id) then
			local d = GemCrates.roll(c.id, cars or {}, owned or {}, rand or math.random, dry)
			if d then
				return d
			end
		end
		-- Street and Garage, or a free gem crate opened with every prize already won.
		return webRoll(c, level, cars, rand, owned, dry)
	end
	local webPityHit = crates.pityHit
	crates.pityHit = function(c, d)
		if GemCrates.is(c.id) then
			return GemCrates.pityHit(c.id, d)
		end
		return webPityHit(c, d)
	end
	local webShown = crates.crateOddsShown
	crates.crateOddsShown = function(c, level, hats, cards)
		if GemCrates.is(c.id) then
			return GemCrates.shown(c.id, mine())
		end
		return webShown(c, level, hats, cards)
	end
	local function within(c: any, kind: string): { any }
		local list = GemCrates.chances(c.id, mine())
		local total = 0
		for _, it in list do
			if it.kind == kind then
				total += it.p
			end
		end
		local out = {}
		for _, it in list do
			if it.kind == kind then
				table.insert(out, { it = it, p = if total > 0 then it.p / total else 0 })
			end
		end
		return out
	end
	local webCarOdds = crates.carOdds
	crates.carOdds = function(c, level)
		if GemCrates.is(c.id) then
			local out = {}
			for _, x in within(c, "car") do
				table.insert(out, { model = x.it.id, p = x.p, have = x.it.have })
			end
			return out
		end
		return webCarOdds(c, level)
	end
	local webSkinOdds = crates.skinOdds
	crates.skinOdds = function(c)
		if GemCrates.is(c.id) then
			local out = {}
			for _, x in within(c, "skin") do
				table.insert(out, { id = x.it.id, part = x.it.part, def = crates.skinOf(x.it.id, x.it.part), p = x.p })
			end
			return out
		end
		return webSkinOdds(c)
	end
	local webCards = callCards.crateCallCards
	callCards.crateCallCards = function(crate)
		local t = GemCrates.TABLE[crate]
		if t then
			for _, p in t.prizes do
				if p.kind == "cards" then
					local out = {}
					for _, c in callCards.CALL_CARDS do
						if c.tier and table.find(p.tiers, c.tier) then
							table.insert(out, c)
						end
					end
					return out
				end
			end
		end
		return webCards(crate)
	end
end

return GemCrates
