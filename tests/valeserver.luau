--!nocheck
-- The Comet Vault played through on the server (shared/Vale, server/Vale, the "cometvault" secret in
-- shared/SideQuests): the pins taken where they are and only there, Devil's Drop's twelve flags in
-- one run, the clock lowest to highest, the piano's song, the minute's drive out, the prize paid
-- exactly once; the lodge's fittings where the quest says they are; the secret findable.

local Vale = require("../src/shared/Vale")
local P = require("../src/shared/ValePlaces")
local C = require("../src/shared/ValeCaves")
local Wing = require("../src/shared/ValeWing")
local SnowPlaces = require("../src/shared/SnowPlaces")
local SnowTown = require("../src/shared/SnowTown")
local Interiors = require("../src/shared/Interiors")
local Quests = require("../src/shared/SideQuests")
local Places = require("../src/shared/Places")
local Book = require("../src/shared/ExplorerBook")
local RollOdds = require("../src/shared/RollOdds")
local data = require("../src/shared/Game/data")
local Server = require("../src/server/Vale")
local SideQuests = require("../src/server/SideQuests")

return function(test)
	local function ready(U, paid)
		local sq = SideQuests.new(nil, function(uid, q)
			table.insert(paid, { uid = uid, id = q.id })
			return true
		end)
		local night = { on = false }
		local server = Server.new({ sideQuests = sq, night = function()
			return night.on
		end })
		sq:load(U)
		return sq, server, night
	end
	-- Down the hill past the flags in `list`, straight from one to the next.
	local function ski(server, U, list, t0)
		local t = t0
		for i, k in list do
			local a = P.FLAGS[k]
			local b = P.FLAGS[list[i + 1] or k]
			for q = 0, 9 do
				local f = q / 10
				t += 0.05
				server:ski(U, a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f + 3, a.z + (b.z - a.z) * f, t)
			end
		end
		return t
	end
	local ALL = {}
	for k = 1, P.FLAG_COUNT do
		ALL[k] = k
	end

	test("vale: walked from Old Bertil out of the glacier on the server; the prize paid exactly once", function()
		local paid = {}
		local U = 51
		local sq, server, night = ready(U, paid)
		local q = Quests.byId.cometvault
		local function walk(i)
			local st = q.steps[i]
			assert(SideQuests.watched(st.x, st.z), `step {i}: the server doesn't watch it`)
			return sq:touch(U, st.x, st.z, st.y, SideQuests.flags(sq.progress[U], false, false, false, false, sq.state[U]))
		end
		local function step()
			return sq.progress[U].cometvault
		end
		walk(1)
		assert(step() == 2, `Bertil: step {step()}`)
		walk(2)
		assert(step() == 2, "the clock's step without the pins")
		for id, at in { ridge = P.RIDGE_PIN, line = P.LINE_PIN, steam = C.STEAM_PIN } do
			assert(server:act(U, "take", id, at.x + 30, at.y, at.z) == "far", `{id}: taken from afar`)
			assert(server:act(U, "take", id, at.x + 2, at.y, at.z) == "took", `{id}: not taken`)
			assert(server:act(U, "take", id, at.x, at.y, at.z) == nil, `{id}: taken twice`)
		end
		local L = P.LAKE_MARK
		assert(server:act(U, "take", "lake", L.x, L.y + 3, L.z) == "day", "dug up by day")
		night.on = true
		assert(server:act(U, "take", "lake", L.x, L.y + 3, L.z) == "took")
		assert(server:act(U, "take", "drop", P.FLAGS[1].x, P.FLAGS[1].y, P.FLAGS[1].z) == nil, "the flags' pin is only skied for")
		local K = P.CLOCK
		assert(server:act(U, "place", "lake", K.x, K.y, K.z) == "few", "set with four pins")
		-- Eleven flags, then a fresh run past all twelve.
		local t = ski(server, U, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }, 100)
		assert(not server:state(U).have.drop, "eleven flags were enough")
		t = ski(server, U, ALL, t + 60)
		assert(server:state(U).have.drop, "twelve flags in one run weren't")
		assert(sq.state[U][Vale.PINS_KEY] == 1, "all five not flagged")
		walk(2)
		assert(step() == 3, "the clock with the pins")
		walk(3)
		assert(step() == 3, "the wing's open before the clock's set")
		assert(server:act(U, "place", "steam", K.x, K.y, K.z) == "wrong")
		assert(server:act(U, "place", "lake", K.x + 40, K.y, K.z) == "far")
		for k, id in Vale.ORDER do
			assert(server:act(U, "place", id, K.x, K.y, K.z) == (if k == 5 then "open" else "set"), `{id}: not set`)
		end
		walk(3)
		assert(step() == 4, "the east wing")
		local N = Wing.PIANO_PROMPT
		assert(server:act(U, "press", "D", N.x, N.y, N.z) == "wrong")
		for k, n in Vale.SONG do
			assert(server:act(U, "press", n, N.x, N.y, N.z) == (if k == #Vale.SONG then "open" else "note"), `note {k}`)
		end
		walk(4)
		walk(5)
		walk(6)
		assert(step() == 7, `at the Comet: step {step()}`)
		walk(7)
		assert(step() == 7, "out without the drive")
		-- The drive: too slow, then out of the car, then in time.
		local V = C.LEVER
		assert(server:act(U, "lever", "", V.x, V.y, V.z) == "go")
		local ends = server:begin(U, 1000)
		assert(ends == 1000 + Server.WARM + C.ESCAPE_TIME and server:racing(U))
		assert(server:act(U, "lever", "", V.x, V.y, V.z) == nil, "pulled twice")
		assert(server:drive(U, C.CAR.x, C.CAR.y + 3, C.CAR.z, true, 1001) == nil)
		assert(server:drive(U, C.CAR.x, C.CAR.y + 3, C.CAR.z, true, ends + 1) == "late" and not server:racing(U))
		server:begin(U, 2000)
		assert(server:drive(U, C.CAR.x, C.CAR.y + 3, C.CAR.z, false, 2001) == "left")
		server:begin(U, 3000)
		local e = C.PATH[#C.PATH - 1]
		assert(server:drive(U, e.x, e.y + 3, e.z, true, 3005) == nil, "jumped to the end")
		local over = nil
		for i, s in C.PATH do
			over = over or server:drive(U, s.x, s.y + 3, s.z, true, 3003 + i * 0.2)
		end
		assert(over == "won" and sq.state[U][Vale.OUT_KEY] == 1, `the drive: {over}`)
		walk(7)
		assert(step() == Quests.DONE, "not finished on the snow")
		assert(#paid == 1 and paid[1].id == "cometvault", `paid {#paid} times`)
		for i = 1, 7 do
			walk(i)
		end
		assert(not sq:owed(U) and #sq:catchUp(U) == 0 and #paid == 1, "owed again")
		server:forget(U)
		local s = server:state(U)
		assert(Vale.count(s) == 5 and s.clock and s.song and s.out, "lost on a rejoin")
	end)

	test("vale: a flag run starts at the top, takes its time and no short cuts", function()
		local paid = {}
		local U = 52
		local _, server = ready(U, paid)
		ski(server, U, { 5, 6, 7 }, 10)
		assert(server:flagsOf(U) == 0, "flags counted without the first")
		-- Half of them, then the rest after too long.
		local t = ski(server, U, { 1, 2, 3, 4, 5, 6 }, 20)
		assert(server:flagsOf(U) == 63)
		ski(server, U, { 7, 8, 9, 10, 11, 12 }, t + 200)
		assert(not server:state(U).have.drop, "two runs made one")
		-- Fast: 90 studs a second at 20 frames a second still catches every one.
		local U2 = 53
		local _, s2 = ready(U2, paid)
		local now = 0
		for k = 1, 11 do
			local a, b = P.FLAGS[k], P.FLAGS[k + 1]
			local d = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
			local n = math.ceil(d / 4.5)
			for i = 0, n do
				now += 0.05
				s2:ski(U2, a.x + (b.x - a.x) * i / n, a.y + (b.y - a.y) * i / n + 3, a.z + (b.z - a.z) * i / n, now)
			end
		end
		assert(s2:state(U2).have.drop, "missed one at speed")
	end)

	test("vale: Kegan's approved prize, its car and aura in the game", function()
		local q = Quests.byId.cometvault
		assert(q.title == "Keeper of the Peak" and q.prize.car == "silvercomet" and q.prize.aura == "frosthalo" and q.prize.coins == 450000 and q.prize.gems == 4500, "the prize changed")
		local car = data.carDef("silvercomet")
		assert(car and car.name == "Silver Comet" and car.price == 850000 and car.event, "the car")
		local t = RollOdds.tierOf("frosthalo", "auras")
		assert(t and t.secret and t.luck == 1.8 and RollOdds.AURA_NAMES.frosthalo == "Frost Halo", "the aura")
	end)

	test("vale: Bertil, the clock and its sockets are where the lobby has them, the six posters in their shops", function()
		local units = {}
		for _, list in { SnowPlaces.units(), SnowTown.units() } do
			for _, u in list do
				units[u.kind] = u
			end
		end
		local u = units.lodgelobby
		local pieces, spots = Interiors.unit(u.kind, u.w, u.seed, u.sign)
		local function world(a, y, b)
			local c, s = math.cos(u.yaw), math.sin(u.yaw)
			return u.x + a * c + b * s, u.y + y, u.z - a * s + b * c
		end
		local seen = false
		for _, sp in spots do
			if sp.dress == "quest" then
				local x, _, z = world(sp.a, 0, sp.b)
				seen = (x - P.BERTIL.x) ^ 2 + (z - P.BERTIL.z) ^ 2 < 0.3
			end
		end
		assert(seen, "Bertil isn't behind the desk")
		local n = 0
		for _, p in pieces do
			if p.n == "PinSocket" then
				local hit = false
				for k = 1, 5 do
					local a, y = P.socket(k)
					hit = hit or (math.abs(a - p.u) < 0.05 and math.abs(y - p.y) < 0.05)
				end
				assert(hit, `a socket at {p.u}, {p.y}`)
				n += 1
			end
		end
		assert(n == 5, `{n} sockets`)
		for _, q in Vale.POSTERS do
			local kind = ({ cafe = "fondue", rentals = "skirent" })[q.shop] or q.shop
			local s = units[kind]
			local text = {}
			for _, p in Interiors.unit(kind, s.w, s.seed, s.sign) do
				if string.find(p.n, "^Poster") or p.n == "NoteLetter" then
					text[p.n] = p.text or true
				end
			end
			assert(text.PosterYear == tostring(q.year) and text.NoteLetter == q.note and text.PosterWords == q.words, `{kind}'s poster`)
		end
	end)

	test("vale: a rumour, a findable secret, its Warp spot by the chained doors, a page in the Explorer's Book", function()
		local rumour, page = false, false
		for _, r in Places.RUMOURS do
			rumour = rumour or r.id == "cometvault"
		end
		for _, p in Book.PAGES do
			page = page or p.id == "secret:cometvault"
		end
		assert(rumour and page and Places.FINDABLE.cometvault, "not in the book")
		local B = Wing.BALL_IN
		assert(Places.entered("cometvault", B.x, B.y, B.z) and Places.underground(B.x, B.y, B.z), "not found in the ballroom")
		assert(not Places.entered("cometvault", C.STEAM_IN.x, C.STEAM_IN.y, C.STEAM_IN.z), "found from the steam cave")
		assert(not Places.entered("cometvault", P.CLOCK.x, P.CLOCK.y, P.CLOCK.z), "found from the lobby")
		local s = Places.secretSpot("cometvault")
		local Snow = require("../src/shared/Snowcrest")
		assert(s and math.abs(s.y - Snow.sample(s.x, s.z).h) < 1.5, `the Warp spot is {s.y - Snow.sample(s.x, s.z).h} off the ground`)
	end)
end
