--!nocheck
-- Grimsworth Manor (shared/Mansion, MansionRooms, MansionPuzzles, server/Mansion, the "manor" secret
-- in shared/SideQuests): the prize as Kegan approved it; each puzzle has one answer and its clues
-- are in the house; every spot is in its room; nothing stands in front of a window; the attic's
-- boards are jumpable; the cellar maze's bottles are dead ends you can reach; and the whole quest
-- walked on the server from Mortimer to the garage, every puzzle checked there, the prize paid once.

local Mansion = require("../src/shared/Mansion")
local Rooms = require("../src/shared/MansionRooms")
local P = require("../src/shared/MansionPuzzles")
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/Mansion")
local SideQuests = require("../src/server/SideQuests")

local Landscape = require("../src/shared/Landscape")

local C = Mansion.CENTRE

return function(test)
	-- (Its first hairpin once lay on the Country Loop, and the drive came off it at a cliff.)
	test("mansion: its drive climbs from the Country Loop to the gate, clear of the loop, on its own ground all the way", function()
		local drive = Landscape.MANOR.drive
		local first, last = drive[1], drive[#drive]
		assert((Landscape.road(first[1], first[2])) < 2, "it leaves the loop")
		assert(math.abs(last[1] - Landscape.MANOR.gate.x) < 1 and math.abs(last[2] - Landscape.MANOR.gate.z) < 1, "it ends at the gate")
		for i = 1, #drive - 1 do
			local a, b = drive[i], drive[i + 1]
			local dx, dz, dy = b[1] - a[1], b[2] - a[2], b[3] - a[3]
			local len = math.sqrt(dx * dx + dz * dz)
			assert(math.abs(dy) / len < 0.15, `too steep near {a[1]}, {a[2]} ({dy / len})`)
			local n = math.ceil(len / 8)
			for k = 0, n - 1 do
				local t = k / n
				local x, z, y = a[1] + dx * t, a[2] + dz * t, a[3] + dy * t
				local off = (Landscape.road(x, z))
				if i > 2 then
					assert(off > 60, `only {off} from the loop at {x}, {z}`)
				end
				if off > 20 then
					for s = -6, 6, 6 do
						local g = Landscape.sample(x + dz / len * s, z - dx / len * s).h
						assert(math.abs(g - y) < 2.5, `the ground is {g - y} off the drive at {x}, {z}`)
					end
				end
			end
		end
	end)

	test("mansion: the prize, title and steps as planned", function()
		local q = Quests.byId.manor
		assert(q and q.secret, "no secret manor quest")
		-- Kegan's approved prize (2026-12-25).
		local p = q.prize
		assert(p.car == "phantasm" and p.aura == "poltergeist" and p.coins == 600000 and p.gems == 6000, "the prize changed")
		assert(q.title == "Master of Grimsworth", "the title changed")
		assert(#q.steps == 15, `{#q.steps} steps`)
		assert(Quests.LOOKS.mortimer and Quests.LOOKS.mortimer.hold == "lantern", "Mortimer's look")
		for i, st in q.steps do
			assert(type(st.text) == "string" and #st.text > 20, `step {i}: no words`)
			assert(st.band and st.band[1] < st.y and st.band[2] > st.y, `step {i}: band`)
		end
	end)

	test("mansion: the dinner seating that keeps every clue is the answer, and only it", function()
		local seats, guests = P.SEATS, P.GUESTS
		local found = {}
		local used = {}
		local seating = {}
		local function go(i)
			if i > #seats then
				if P.dinnerKeeps(seating) then
					table.insert(found, table.clone(seating))
				end
				return
			end
			for _, g in guests do
				if not used[g] then
					used[g] = true
					seating[seats[i]] = g
					go(i + 1)
					used[g] = nil
				end
			end
			seating[seats[i]] = nil
		end
		go(1)
		assert(#found == 1, `{#found} seatings keep every clue`)
		assert(P.dinnerRight(found[1]), "the one that keeps them isn't the answer")
		assert(#P.DINNER_CLUES == 6, "six cards")
	end)

	test("mansion: the clues are in the house", function()
		-- The clock: one portrait stopped, one fast, one slow; the plaque says which hour.
		local shown = 0
		for _, pr in P.PORTRAITS do
			if pr.shows then
				shown += 1
			end
		end
		assert(shown == 3, "three clocks painted")
		assert(P.clockRight(P.CLOCK.h, P.CLOCK.m) and not P.clockRight(9, 55), "the clock's answer")
		-- The poem names its five books, in order, and they're all on the shelves.
		local poem = table.concat(P.POEM, " ")
		for _, id in P.BOOK_ORDER do
			assert(Rooms.BOOK_AT[id], `{id} isn't on a shelf`)
		end
		assert(#poem > 40, "the poem")
		-- Every book has a spot, none two at one place.
		local seen = {}
		for _, b in P.BOOKS do
			local sp = Rooms.BOOK_AT[b.id]
			assert(sp, `{b.id}: no spot`)
			local k = `{math.floor(sp.x * 10)},{math.floor(sp.y * 10)},{math.floor(sp.z * 10)}`
			assert(not seen[k], `{b.id}: on top of another book`)
			seen[k] = true
		end
		-- The sundial: each colour once; the seeds each in the greenhouse.
		local cols = {}
		for _, d in P.DIRS do
			local c = P.SUNDIAL[d]
			assert(c and not cols[c], `sundial {d}`)
			cols[c] = true
			assert(Rooms.SEED_AT[c], `seed {c}: nowhere`)
		end
		-- The wine code: the last figure of each year, oldest first.
		local bottles = table.clone(P.BOTTLES)
		table.sort(bottles, function(a, b)
			return a.year < b.year
		end)
		local code = ""
		for _, b in bottles do
			code ..= tostring(b.year % 10)
			assert(Rooms.BOTTLE_AT[b.id], `bottle {b.id}: nowhere`)
		end
		assert(P.codeRight(code), `the code from the bottles is {code}`)
		-- The organ: the four torn pieces give every symbol's key.
		local keys = {}
		for _, pair in P.SHEET_PIECES do
			for _, s in pair do
				keys[s] = true
			end
		end
		for _, s in P.SYMBOLS do
			assert(keys[s], `{s}: no sheet piece says its key`)
		end
		assert(#Rooms.SHEET_AT == #P.SHEET_PIECES, "sheet pieces placed")
		-- The seance: every answer is in a diary page, and every page is somewhere.
		local diary = ""
		for k, pg in Rooms.DIARY do
			diary ..= " " .. string.upper(pg.text)
			assert(pg.at[1] ~= 0 or pg.at[3] ~= 0, `diary page {k}: never placed`)
		end
		for _, q in P.QUESTIONS do
			assert(string.find(diary, q.answer, 1, true), `{q.id}: {q.answer} isn't in the diary`)
		end
	end)

	test("mansion: puzzle rules", function()
		-- Candles: the piers' order lights them; one wrong puts them out.
		local lit, r = 0, nil
		for i, k in Mansion.CRYPT_ORDER do
			lit, r = P.lightCandle(Mansion.CRYPT_ORDER, lit, k)
			assert(r == (if i == 4 then "done" else "lit"), `candle {i}`)
		end
		lit, r = P.lightCandle(Mansion.CRYPT_ORDER, 2, Mansion.CRYPT_ORDER[1])
		assert(lit == 0 and r == "out", "a wrong candle")
		-- Books in the poem's order.
		local n = 0
		for i, id in P.BOOK_ORDER do
			n, r = P.pullBook(n, id)
			assert(r == (if i == 5 then "done" else "pulled"), `book {i}`)
		end
		n, r = P.pullBook(1, "d1")
		assert(n == 0 and r == "wrong", "a decoy")
		-- Midnight.
		assert(P.midnight(0.5) and not P.midnight(0.2) and not P.midnight(0.8), "midnight's window")
		-- The photo board: every new board solvable by sliding (it's shuffled by slides), the gap's
		-- neighbours slide.
		local seed = 1
		local function rnd()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		for _ = 1, 20 do
			local b = P.newBoard(rnd)
			assert(not P.solved(b), "a solved new board")
			local g = table.find(b, 0)
			local nb = #P.slidable(b)
			local corner = g == 1 or g == 3 or g == 7 or g == 9
			assert(nb == (if g == 5 then 4 elseif corner then 2 else 3), `gap {g}: {nb} can slide`)
		end
		-- Tunes and answers.
		local tune = P.newTune(rnd)
		assert(#tune == P.TUNE_LEN, "tune length")
		local keys = {}
		for _, s in tune do
			table.insert(keys, P.SHEET[s])
		end
		assert(P.tuneRight(tune, keys), "the right keys")
		assert(P.answerRight("q1", " rose! ") and not P.answerRight("q1", "ROSIE"), "answers tidied")
		local qs = P.drawQuestions(rnd)
		assert(#qs == 3 and qs[1] ~= qs[2] and qs[2] ~= qs[3] and qs[1] ~= qs[3], "three different questions")
		-- Progress round trip.
		local pr = P.fresh()
		pr.candles, pr.books, pr.tune, pr.board, pr.asked, pr.answered = 2, 3, { "moon", "rose" }, { 1, 2, 3, 4, 0, 5, 7, 8, 6 }, { "q2", "q7" }, 1
		local back = P.decode(P.encode(pr))
		assert(back.candles == 2 and back.books == 3 and back.tune[2] == "rose" and back.board[5] == 0 and back.asked[2] == "q7" and back.answered == 1, "round trip")
	end)

	test("mansion: every spot is in its room, every move lands indoors", function()
		local S = Rooms.SPOT
		local want = { door = nil, clock = "FOYER", bookcase = "LIBRARY", dinner = "DINING", sundial = "GREENHOUSE", musicbox = "MUSIC", organ = "MUSIC", photo = "NURSERY", seance = "SEANCE", cabinet = "SEANCE", car = "GARAGE", rack = "CELLAR" }
		for id, room in want do
			local sp = S[id]
			assert(sp, `no spot {id}`)
			local got = Rooms.roomAt(sp.x, sp.y + 2, sp.z)
			assert(got == room, `{id} is in {got}, not {room}`)
		end
		for id, mv in Rooms.MOVES do
			local to = Rooms.roomAt(mv.to.x, mv.to.y + 2, mv.to.z)
			-- (garageOut and the ways back to the porch land outside.)
			if id ~= "garageOut" then
				assert(to ~= nil, `move {id} lands outside every room`)
			end
		end
	end)

	test("mansion: nothing stands in front of a window", function()
		Mansion.outside()
		local OK = { Curtain = 1, CurtainPole = 1, CurtainTie = 1, InnerFrame = 1, InnerPane = 1, InnerSash = 1, InnerSill = 1, Pelmet = 1, Paper = 1, PaperStripe = 1, Wainscot = 1, Skirting = 1, DadoRail = 1, WainPanel = 1, PictureRail = 1, Cornice = 1, Floor = 1, FloorBoard = 1, Ceiling = 1, KitchenWall = 1, Splashback = 1, Drape = 1, Rafter = 1, CradleHood = 1, SoldierBody = 1, SoldierHat = 1, WindowSeat = 1 }
		local CHAIR = { ChairPost = 1, ChairFinial = 1, ChairRail = 1, ChairSplat = 1 }
		local bad = {}
		for _, p in Rooms.pieces() do
			if not OK[p.n] and not CHAIR[p.n] then
				local x, y, z = p.x - C.x, p.y - C.y, p.z - C.z
				local r = p.r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
				local hx = (math.abs(r[1]) * p.w + math.abs(r[2]) * p.h + math.abs(r[3]) * p.d) / 2
				local hy = (math.abs(r[4]) * p.w + math.abs(r[5]) * p.h + math.abs(r[6]) * p.d) / 2
				local hz = (math.abs(r[7]) * p.w + math.abs(r[8]) * p.h + math.abs(r[9]) * p.d) / 2
				for _, w in Mansion.WINDOWS do
					local wx, wy, wz, fx, fz, ww, wh = w[1], w[2], w[3], w[4], w[5], w[6], w[7]
					if (fx == 1 or fx == -1 or fz == 1 or fz == -1) and y < 34 then
						local inX = if fx ~= 0 then math.abs(x - (wx - fx * 2)) < hx + 1.2 else math.abs(x - wx) < hx + ww / 2 - 0.2
						local inZ = if fz ~= 0 then math.abs(z - (wz - fz * 2)) < hz + 1.2 else math.abs(z - wz) < hz + ww / 2 - 0.2
						local inY = math.abs(y - wy) < hy + wh / 2 - 0.2
						if inX and inY and inZ then
							table.insert(bad, `{p.n} at ({math.floor(x)}, {math.floor(y)}, {math.floor(z)}) over the window at ({wx}, {wy}, {wz})`)
						end
					end
				end
			end
		end
		assert(#bad == 0, table.concat(bad, "\n"))
	end)

	test("mansion: the attic's boards are jumpable, the cellar's bottles in dead ends", function()
		-- A real avatar: JumpPower 50, gravity 196.2, WalkSpeed 16 (as tests/cove.luau): about 8 studs
		-- on the level. Keep every gap under 6.
		local course = Rooms.ATTIC_COURSE
		for i = 2, #course do
			local a, b = course[i - 1], course[i]
			local gx = math.max(0, math.abs(b.x - a.x) - (a.w + b.w) / 2)
			local gz = math.max(0, math.abs(b.z - a.z) - (a.d + b.d) / 2)
			local gap = math.sqrt(gx * gx + gz * gz)
			assert(gap < 6, `attic {i - 1} -> {i}: a {gap}-stud gap`)
		end
		assert(course[1].kind == "solid" and course[#course].kind == "solid", "solid at both ends")
		-- The maze: the bottles are dead ends, all reachable from the stairs, and so is the rack.
		for _, i in Rooms.MAZE_BOTTLES do
			assert(#Rooms.mazeNext(i) == 1, `bottle cell {i} isn't a dead end`)
			assert(#Rooms.mazePath(Rooms.MAZE_START, i) > 0, `bottle cell {i}: no way there`)
		end
		assert(#Rooms.mazePath(Rooms.MAZE_START, Rooms.MAZE_RACK) > 0, "no way to the rack")
		for k = 2, #Rooms.COOK_ROUTE do
			assert(#Rooms.mazePath(Rooms.COOK_ROUTE[k - 1], Rooms.COOK_ROUTE[k]) > 0, "the cook can't walk her round")
		end
	end)

	test("mansion: walked from Mortimer to the garage on the server; every puzzle checked; the prize paid once", function()
		local paid = {}
		local sq = SideQuests.new(nil, function(uid, q)
			table.insert(paid, { uid = uid, id = q.id })
			return true
		end)
		local phase, now = 0.2, 0
		local seed = 7
		local server = Server.new({
			sideQuests = sq,
			phase = function()
				return phase
			end,
			now = function()
				return now
			end,
			rnd = function()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end,
		})
		local U = 44
		local S = Rooms.SPOT
		assert(server:act(U, "search", 8, 0, 0, 0) == nil, "acted before loading")
		sq:load(U)
		local q = Quests.byId.manor
		local function walk(i)
			local st = q.steps[i]
			return sq:touch(U, st.x, st.z, st.y + 3, SideQuests.flags(sq.progress[U], false, false, false, false, sq.state[U]))
		end
		local function act(action, a, b, sp)
			return server:act(U, action, a, b, sp.x, sp.y + 3, sp.z)
		end
		local function on()
			return sq.progress[U].manor
		end
		walk(1)
		assert(on() == 2, `mortimer: step {on()}`)
		walk(2)
		assert(on() == 3, "the gap")
		-- The grave: a wrong one, then Rose's; the crypt's step waits for the candles.
		assert(act("search", 1, nil, Mansion.graveAt(1)) == "nothing", "a wrong grave")
		assert(act("search", 8, nil, Mansion.graveAt(2)) == nil, "searched from another grave")
		walk(3)
		assert(on() == 3, "the grave's step without the lever")
		assert(act("search", 8, nil, Mansion.graveAt(8)) == "lever", "Rose's lever")
		walk(3)
		assert(on() == 4, "the grave")
		-- Candles: one wrong puts them out; then in the piers' order.
		local O = Mansion.CRYPT_ORDER
		assert(act("candle", O[1], nil, Mansion.candleAt(O[1])) == "lit")
		assert(act("candle", O[3], nil, Mansion.candleAt(O[3])) == "out")
		for i, k in O do
			assert(act("candle", k, nil, Mansion.candleAt(k)) == (if i == 4 then "done" else "lit"), `candle {i}`)
		end
		walk(4)
		assert(on() == 5, "the crypt")
		-- The door: not before midnight.
		assert(act("door", nil, nil, S.door) == "midnight", "opened by day")
		phase = 0.5
		assert(act("door", nil, nil, S.door) == "open", "shut at midnight")
		walk(5)
		assert(on() == 6, "the door")
		-- Out of order: the library's books before the clock do nothing.
		assert(act("book", "b1", nil, Rooms.BOOK_AT.b1) == nil, "a book before the clock")
		assert(act("clock", 9, 55, S.clock) == "wrong")
		assert(act("clock", P.CLOCK.h, P.CLOCK.m, S.clock) == "right")
		walk(6)
		assert(on() == 7, "the clock")
		for i, id in P.BOOK_ORDER do
			assert(act("book", id, nil, Rooms.BOOK_AT[id]) == (if i == 5 then "done" else "pulled"), `book {id}`)
		end
		walk(7)
		assert(on() == 8, "the books")
		assert(act("seat", "head=edgar,n1=quill,n2=volta,foot=barrow,s1=pemberly,s2=isadora", nil, S.dinner) == "wrong")
		local parts = {}
		for _, seat in P.SEATS do
			table.insert(parts, `{seat}={P.DINNER[seat]}`)
		end
		assert(act("seat", table.concat(parts, ","), nil, S.dinner) == "right")
		walk(8)
		assert(on() == 9, "dinner")
		-- Seeds: snatched while a plant lunges, it bites; while it's open, taken.
		local function openAt(k)
			for t = 0, 40 do
				if not P.snapping(k, t * 0.1) then
					return t * 0.1
				end
			end
		end
		local function bitingAt(k)
			for t = 0, 40 do
				if P.snapping(k, t * 0.1) then
					return t * 0.1
				end
			end
		end
		local first = Rooms.SNAPPERS[1]
		now = bitingAt(1)
		assert(act("seed", first.seed, nil, Rooms.SEED_AT[first.seed]) == "snapped", "taken from a biting plant")
		for k, sn in Rooms.SNAPPERS do
			now = openAt(k)
			assert(act("seed", sn.seed, nil, Rooms.SEED_AT[sn.seed]) == "took", `seed {sn.seed}`)
		end
		-- A wrong planting pops them back out.
		assert(act("plant", "east", "blue", S.sundial) == "wrong")
		for i, d in P.DIRS do
			local r = act("plant", d, P.SUNDIAL[d], S.sundial)
			assert(r == (if i == 4 then "done" else "planted"), `plant {d}: {r}`)
		end
		walk(9)
		assert(on() == 10, "the sundial")
		assert(act("code", "941", nil, S.rack) == "wrong")
		assert(act("code", P.CODE, nil, S.rack) == "right")
		walk(10)
		assert(on() == 11, "the cellar")
		-- The organ: wind the box for a tune, play it back.
		assert(act("organ", "C,D", nil, S.organ) == nil, "played before a tune")
		local r, tune = act("box", nil, nil, S.musicbox)
		assert(r == "tune" and tune, "no tune")
		local keys = {}
		for s in string.gmatch(tune, "%a+") do
			table.insert(keys, P.SHEET[s])
		end
		assert(act("organ", table.concat(keys, ","), nil, S.organ) == "right", "the tune played back")
		walk(11)
		assert(on() == 12, "the organ")
		-- The photo: solve the board by sliding (a breadth-first search over the server's board).
		local _, text = act("slide", 0, nil, S.photo)
		local function boardOf(t)
			local b = {}
			for i = 1, 9 do
				table.insert(b, tonumber(string.sub(t, i, i)))
			end
			return b
		end
		local start = boardOf(text)
		local key = function(b)
			return table.concat(b, "")
		end
		local prev, queue, head = { [key(start)] = false }, { start }, 1
		local goal = key(P.SOLVED)
		while head <= #queue and prev[goal] == nil do
			local b = queue[head]
			head += 1
			for _, i in P.slidable(b) do
				local nb = table.clone(b)
				P.slide(nb, i)
				local k = key(nb)
				if prev[k] == nil then
					prev[k] = { key(b), i }
					table.insert(queue, nb)
				end
			end
		end
		local moves = {}
		local k = goal
		while prev[k] do
			table.insert(moves, 1, prev[k][2])
			k = prev[k][1]
		end
		local last
		for _, i in moves do
			last = act("slide", i, nil, S.photo)
		end
		assert(last == "done", `photo: {last}`)
		walk(12)
		assert(on() == 13, "the photo")
		assert(act("attic", nil, nil, Rooms.MOVES.atticIn.to) == nil, "across from the start")
		assert(act("attic", nil, nil, Rooms.MOVES.seanceIn.from) == "across")
		walk(13)
		assert(on() == 14, "the attic")
		-- The seance: a wrong answer, a wait, then three right.
		local r2, qid = act("ask", nil, nil, S.seance)
		assert(r2 == "ask" and P.question(qid), "no question")
		now = 100
		local r3 = act("answer", "WRONG", nil, S.seance)
		assert(r3 == "wrong")
		assert(act("answer", "ROSE", nil, S.seance) == "wait", "answered during the wait")
		now = 100 + P.SEANCE_WAIT + 1
		local _, q1 = act("ask", nil, nil, S.seance)
		local cur = q1
		for i = 1, 3 do
			local rr, nxt = act("answer", P.question(cur).answer, nil, S.seance)
			assert(rr == (if i == 3 then "done" else "right"), `seance answer {i}: {rr}`)
			cur = nxt
		end
		walk(14)
		assert(on() == 15, "the seance")
		walk(15)
		assert(on() == Quests.DONE, "not finished in the garage")
		assert(#paid == 1 and paid[1].id == "manor", `paid {#paid} times`)
		for i = 1, 15 do
			walk(i)
		end
		assert(not sq:owed(U) and #sq:catchUp(U) == 0, "owed again")
		assert(#paid == 1, `paid {#paid} times`)
		-- The attribute: reached everything, and reads back.
		local att = Server.decode(server:encode(U))
		assert(att.reached == #P.ORDER, `reached {att.reached}`)
	end)

	test("mansion: the attribute round trip (seeds in hand, planted)", function()
		local sq = SideQuests.new(nil, function()
			return true
		end)
		local server = Server.new({ sideQuests = sq })
		sq:load(9)
		local m = server.mem[9] or (server:encode(9) and server.mem[9])
		m.seeds.red, m.seeds.gold = true, true
		m.planted.north = "blue"
		local back = Server.decode(server:encode(9))
		assert(back.seeds.red and back.seeds.gold and not back.seeds.blue, "seeds")
		assert(back.planted.north == "blue", "planted")
		assert(back.reached == 0, "reached")
	end)
end
