--!nocheck
-- Tests for the gem crates (shared/GemCrates, Kegan's table of 2026-12-10): Gold and Diamond hold
-- only prizes the Lucky Roll never gives, at the agreed odds, never a duplicate, with their pity,
-- and the server refuses a gem crate with nothing left to win. Runs after ./generous (applied).

local GemCrates = require("../src/shared/GemCrates")
local RollOdds = require("../src/shared/RollOdds")
local Crates = require("../src/server/Crates")
local Towns = require("../src/server/Towns")
local Js = require("../src/shared/Game/__js")

local NOW = 1760000000000
Js.setClock(function()
	return NOW
end)

local G = "../src/shared/Game/"
local function need(n)
	return require(G .. n)
end

local function seq(...)
	local list = { ... }
	local i = 0
	return function()
		i += 1
		return list[(i - 1) % #list + 1]
	end
end

local NONE = { skins = {}, modSkins = {}, hats = {}, callCards = {} }

return function(test)
	require("../src/shared/Generous").apply(need)
	local crates = need("crates")

	test("gem crates: Kegan's table adds up to 100% and matches each group", function()
		for id in GemCrates.TABLE do
			local total, cars, skins, hats, cards = 0, 0, 0, 0, 0
			for _, it in GemCrates.chances(id, {}, NONE) do
				total += it.p
				if it.kind == "car" then
					cars += it.p
				elseif it.kind == "skin" then
					skins += it.p
				elseif it.kind == "hat" then
					hats += it.p
				else
					cards += it.p
				end
			end
			assert(math.abs(total - 1) < 1e-9, `{id} adds to {total}`)
			local want = if id == "gold" then { 4, 46, 20, 30 } else { 15, 40, 15, 30 }
			for k, got in { cars, skins, hats, cards } do
				assert(math.abs(got * 100 - want[k]) < 1e-6, `{id} group {k}: {got * 100}`)
			end
		end
		local o = crates.crateOddsShown(crates.crateDef("gold"), 1)
		assert(o.coins == 0 and o.mod == 0 and o.piece == 0, "no coins or parts")
	end)

	test("gem crates: nothing in them comes from the Lucky Roll", function()
		local rolled = {}
		for _, pool in { RollOdds.TIERS, RollOdds.SKIN_TIERS } do
			for _, t in pool do
				for _, id in t.cars do
					rolled[id] = true
				end
			end
		end
		for _, id in GemCrates.CARS do
			assert(not rolled[id], `{id} left the roll`)
		end
		for id in GemCrates.TABLE do
			for _, it in GemCrates.items(id) do
				if it.kind == "car" or it.kind == "skin" then
					assert(not rolled[it.id], `{id}: {it.id} is also a roll prize`)
				end
			end
		end
	end)

	test("gem crates: an owned prize is skipped, its share goes to the rest", function()
		local items = GemCrates.items("gold")
		local owned = { skins = {}, modSkins = {}, hats = {}, callCards = {} }
		local cars = {}
		local last
		for k, it in items do
			if k == #items then
				last = it
				break
			end
			if it.kind == "car" then
				table.insert(cars, { model = it.id })
			elseif it.kind == "skin" then
				table.insert(if it.part then owned.modSkins else owned.skins, it.id)
			elseif it.kind == "hat" then
				table.insert(owned.hats, it.id)
			else
				table.insert(owned.callCards, it.id)
			end
		end
		assert(GemCrates.left("gold", cars, owned) == 1, "one left")
		for _, r in { 0, 0.5, 0.999 } do
			local it = GemCrates.pick("gold", cars, owned, seq(r), 0)
			assert(it and it.id == last.id, "always the one not owned")
		end
		for _, it in GemCrates.chances("gold", cars, owned) do
			assert(it.p == (if it.id == last.id and it.kind == last.kind then 1 else 0), "chances follow")
		end
	end)

	test("gem crates: pity gives a Legendary (Gold) or a car (Diamond)", function()
		for _, r in { 0, 0.3, 0.6, 0.99 } do
			local d = GemCrates.roll("gold", {}, NONE, seq(r), 5)
			assert(GemCrates.pityHit("gold", d), `gold pity at {r}: {d.kind}`)
			local d2 = GemCrates.roll("diamond", {}, NONE, seq(r), 10)
			assert(d2.kind == "car", `diamond pity at {r}: {d2.kind}`)
		end
		assert(crates.crateDef("gold").pity.every == 6 and crates.crateDef("diamond").pity.every == 11)
		assert(crates.pityLeft(crates.crateDef("gold"), 5) == 1, "after 5 dry, the next is the pity")
	end)

	test("gem crates: no promise of a car or a Legendary once the last one is won", function()
		for _, id in { "gold", "diamond" } do
			local cars, owned = {}, { skins = {}, modSkins = {}, hats = {}, callCards = {} }
			assert(GemCrates.promises(id, cars, owned), id .. " promises at first")
			for _, it in GemCrates.items(id) do
				if id == "diamond" and it.kind ~= "car" or id == "gold" and not it.legendary then
					continue
				end
				assert(GemCrates.promises(id, cars, owned), id .. " promises until the last")
				if it.kind == "car" then
					table.insert(cars, { model = it.id })
				else
					table.insert(if it.kind == "hat" then owned.hats elseif it.kind == "callcard" then owned.callCards elseif it.part then owned.modSkins else owned.skins, it.id)
				end
			end
			assert(not GemCrates.promises(id, cars, owned), id .. " has none left")
			assert(GemCrates.left(id, cars, owned) > 0, id .. " still has other prizes")
		end
	end)

	test("gem crates: the server opens one for gems with a crate prize, refuses a full set", function()
		local store = need("store")
		local towns = Towns.new(store, function()
			return NOW
		end)
		towns:open(1, nil)
		towns:_with(1, function()
			store.useGame.setState({ bucks = 5000 })
		end)
		local c = Crates.new(towns, store, crates)
		local opens, why = c:open(1, "diamond", nil, 10)
		assert(opens and #opens == 10, `ten opens: {why}`)
		local seen = {}
		for _, o in opens do
			local d = o.drop
			assert(d.kind == "car" or d.kind == "skin" or d.kind == "hat" or d.kind == "callcard", `prize kind {d.kind}`)
			local key = d.kind .. ":" .. tostring(d.model or d.skin or d.hat or d.card)
			assert(not seen[key], `no duplicate ({key})`)
			seen[key] = true
		end
		assert(towns:snapshot(1).save.bucks == 5000 - 2500, "charged 10 x 250 gems")
		-- Own everything in Gold, and it's not sold any more.
		towns:_with(1, function(s)
			local skins, modSkins, hats, cards = table.clone(s.skins or {}), table.clone(s.modSkins or {}), table.clone(s.hats or {}), table.clone(s.callCards or {})
			local cars = table.clone(s.cars)
			for _, it in GemCrates.items("gold") do
				if it.kind == "car" then
					table.insert(cars, { uid = "x" .. it.id, model = it.id, color = "#ffffff", upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
				elseif it.kind == "skin" then
					table.insert(if it.part then modSkins else skins, it.id)
				elseif it.kind == "hat" then
					table.insert(hats, it.id)
				else
					table.insert(cards, it.id)
				end
			end
			store.useGame.setState({ cars = cars, skins = skins, modSkins = modSkins, hats = hats, callCards = cards })
		end)
		local none, why2 = c:open(1, "gold", nil, 1)
		assert(none == nil and why2 == "crate complete", tostring(why2))
	end)
end
