--!nocheck
-- Tests for the Founder's Key, the City Key secret's long chain (shared/CityKey, shared/SideQuests,
-- server/SideQuests' marks): the vault's dials and their numbers, the clue spots in Highvale and
-- Meridian City, and the chain played through on the server's rules (the hatch only once the
-- dials are right, kept over a save and a load).

local Quests = require("../src/shared/SideQuests")
local Key = require("../src/shared/CityKey")
local Landscape = require("../src/shared/Landscape")
local Server = require("../src/server/SideQuests")

local q = Quests.byId.cityKey

local function memoryStore()
	local saved = {}
	return {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, fn)
			saved[key] = fn(saved[key])
			return saved[key]
		end,
	}
end

return function(test)
	test("city key: eleven steps, the start where it was, the hatch last and locked", function()
		assert(#q.steps == 11, `{#q.steps} steps`)
		assert(q.secret, "not a secret")
		for k = 1, 10 do
			assert(q.steps[k].needs == nil, `step {k} needs something`)
		end
		local last = q.steps[11]
		assert(last.needs == Key.VAULT_KEY, "the hatch isn't locked by the dials")
		assert(last.reach == Key.NEAR, "the hatch's reach")
		assert(string.match(Key.VAULT_KEY, "^[%w_]+%.[%w_]+$"), "the vault's state key won't save")
	end)

	test("city key: the dials open only for the four numbers the clues give", function()
		local right = {}
		for i, d in Key.DIALS do
			right[i] = d.number
		end
		assert(Key.opens(right), "the right numbers don't open it")
		assert(not Key.opens({ 0, 0, 0, 0 }), "all zeros opens it")
		assert(not Key.opens({ 9, 3, 5, 7 }), "the clues' order (not the dials') opens it")
		for i = 1, #right do
			local wrong = table.clone(right)
			wrong[i] = (wrong[i] + 1) % 10
			assert(not Key.opens(wrong), `dial {i} one off opens it`)
		end
		assert(not Key.opens({ right[1], right[2], right[3] }), "three dials open it")
		assert(not Key.opens("7953" :: any), "a string opens it")
		assert(not Key.opens(nil :: any), "nothing opens it")
	end)

	test("city key: no note gives a number away; the plaque's riddle gives the dials' order", function()
		local seen = {}
		for _, d in Key.DIALS do
			assert(d.number >= 0 and d.number <= 9 and d.number == math.floor(d.number), `{d.id}'s number`)
			assert(not seen[d.clue], "two dials share a clue's place")
			seen[d.clue] = true
		end
		-- (The player reads the numbers off the objects: no step's words hold a digit.)
		for k, s in q.steps do
			assert(not string.find(s.text, "%d"), `step {k} writes a number: {s.text}`)
			assert(not string.find(s.text, "·", 1, true), `step {k} has a dot`)
		end
		assert(Key.RIDDLE == "First the bird, then the wind, then the gold, then the wheels.", Key.RIDDLE)
		assert(string.find(q.steps[10].text, Key.RIDDLE, 1, true), "the plaque's step lacks the riddle")
		-- (The dials' order isn't the order the clues are found in.)
		local inClueOrder = true
		for i, d in Key.DIALS do
			if d.clue ~= i then
				inClueOrder = false
			end
		end
		assert(not inClueOrder, "the dials are in the clues' order")
		assert(Key.JAM >= 60, "the jam is too short")
	end)

	test("city key: the clues stand apart, out of the rim's rock, the square's ones on its lawn", function()
		local sp = Key.spots()
		local lines = Landscape.CITY_LINES
		local mid = (lines[1] + lines[2]) / 2
		for _, id in { "vane", "pigeon", "plaque", "hatch" } do
			local s = sp[id]
			local dx, dz = s.x - mid, s.z - mid
			assert(math.abs(dx) <= 70 and math.abs(dz) <= 70, `{id} is off the square`)
			-- (Off the fountain's rim, r 13.)
			assert(dx * dx + dz * dz > 18 ^ 2, `{id} is in the fountain`)
		end
		-- (The plaque's bench isn't the brass key's bench.)
		assert((sp.plaque.x - q.steps[3].x) ^ 2 + (sp.plaque.z - q.steps[3].z) ^ 2 > 20 ^ 2, "the plaque is on the key's bench")
		local all = {}
		for k = 1, #q.steps do
			local s = q.steps[k]
			assert(not Landscape.inRock(s.x, s.z, 4), `step {k} is in rock`)
			for j, o in all do
				assert((s.x - o.x) ^ 2 + (s.z - o.z) ^ 2 > 10 ^ 2, `steps {j} and {k} are on top of each other`)
			end
			table.insert(all, s)
		end
		assert(sp.books.name and sp.jeweller.name and sp.bus.street, "a clue without its name")
	end)

	test("city key: played through on the server's rules", function()
		local store = memoryStore()
		local sq = Server.new(store, function()
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local function go(k, who)
			who = who or sq
			local s = q.steps[k]
			return who:touch(1, s.x, s.z, s.y + 3, Server.flags(who.progress[1], false, false, false, false, who.state[1]))
		end
		for k = 1, 10 do
			go(k)
			assert(p.cityKey == k + 1, `step {k}: on {p.cityKey}`)
		end
		-- The hatch stays shut till the dials are right.
		go(11)
		assert(p.cityKey == 11, "the hatch opened without the dials")
		-- Saved part way, loaded again: still at the hatch.
		sq:write(1)
		local again = Server.new(store, function()
			return true
		end)
		again:load(1)
		assert(again.progress[1].cityKey == 11, "lost the step over a save")
		assert(again:mark(1, Key.VAULT_KEY, 1), "the dials' mark")
		assert(not again:mark(1, Key.VAULT_KEY, 1), "marked twice")
		go(11, again)
		assert(again.progress[1].cityKey == Quests.DONE, `finished on {again.progress[1].cityKey}`)
	end)
end
