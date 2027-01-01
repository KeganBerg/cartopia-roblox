--!nocheck
-- The hidden forge's rules (shared/Forge): every player's channels can be crossed, their gates can be set,
-- and the pour can be held steady.
local Forge = require("../src/shared/Forge")
local Eruption = require("../src/shared/Eruption")

local function people(n: number)
	local i = 0
	return function()
		i += 1
		return if i <= n then (if i < 40 then i else i * 7919 + 122354997) else nil
	end
end

-- A steady hand: hold when what's running (a beat ago, and where it's headed) is under the band's middle.
local function pour(uid: number, late: number, jitter: number): (string?, number)
	local p = Forge.pot()
	local was = {}
	local r = 1
	for i = 1, 60 * 90 do
		local low, high = Forge.band(uid, p.fill)
		table.insert(was, Forge.flow(p) + p.turn * 0.45 - (low + high) / 2)
		r = r * 48271 % 2147483647
		local err = (was[math.max(1, #was - late)]) + (r / 2147483647 - 0.5) * jitter
		local over = Forge.step(uid, p, err < 0, 1 / 60)
		if over then
			return over, p.t
		end
	end
	return nil, 90
end

return function(test)
	test("forge: what's saved goes there and back", function()
		assert(not Forge.fromState(nil).door and Forge.fromState({}).done == 0)
		local s = Forge.fromState({ ["ember.escaped"] = 1, ["forge.cooling"] = 1, ["forge.pour"] = 1 })
		assert(s.door and s.done == 1 and not s.out, "a room counts only after the ones before it")
		for _, t in { s, { door = true, done = 3, out = true }, { door = false, done = 0, out = false } } do
			local b = Forge.decode(Forge.encode(t))
			assert(b.door == t.door and b.done == t.done and b.out == t.out)
		end
		assert(Forge.decode(nil).done == 0 and Forge.decode("x,99").done == 3)
	end)

	test("forge: every channel can be crossed, and only one valve goes the whole way", function()
		local seen = {}
		for uid in people(3000) do
			local list = Forge.channels(uid)
			assert(#list == 3)
			local last = 0
			for n, c in list do
				assert(c.v - last >= 14, "a bank to stand on")
				last = c.v + c.rows * Forge.PAD.d
				local whole = 0
				for _, pads in c.valves do
					local lanes = {}
					for _, p in pads do
						assert(p.row >= 1 and p.row <= c.rows and p.lane >= 1 and p.lane <= Forge.LANES and not lanes[p.row])
						lanes[p.row] = p.lane
					end
					if #pads == c.rows then
						whole += 1
						for r = 2, c.rows do
							assert(math.abs(lanes[r] - lanes[r - 1]) <= 1, "each pad touches the next")
						end
					end
				end
				assert(whole == (if n == 3 then 0 else 1), "one valve goes the whole way")
			end
			assert(Forge.HALL - last >= 14)
			-- The third: between them its valves wet every row.
			local rows = {}
			for _, pads in list[3].valves do
				for _, p in pads do
					rows[p.row] = p.lane
				end
			end
			for r = 1, list[3].rows do
				assert(rows[r] and (r == 1 or math.abs(rows[r] - rows[r - 1]) <= 1))
			end
			for k, pads in list[2].valves do
				if #pads == 5 then
					seen[k] = true
				end
			end
		end
		assert(seen[1] and seen[2] and seen[3], "not the same valve for everyone")
		-- Time to turn three valves and get over: at a walk, with a second between wheels.
		local cross = 6 * Forge.PAD.d * 1.2 / 16
		assert(cross + 2 * 1.2 < Forge.COOL - 1, "the last channel can be crossed at a walk")
		local s, g = Forge.set(3)
		assert(s == 1 and g == 0 and Forge.set(Forge.COOL) == 0 and Forge.set(-1) == 0)
	end)

	test("forge: everyone's gates can be set, three levers or more", function()
		local kinds = {}
		for uid in people(3000) do
			local w = Forge.works(uid)
			assert(w.jam ~= w.drain and not w.open[w.jam])
			assert(not Forge.lit(w, "00000"))
			for _, turns in w.levers do
				assert(not table.find(turns, w.jam))
			end
			local n = Forge.fewest(w)
			assert(n and n >= 3 and n <= 5)
			kinds[`{w.drain}{w.jam}{n}`] = true
		end
		local count = 0
		for _ in kinds do
			count += 1
		end
		assert(count >= 12, "all sorts of works")
		local hot = Forge.runs({ true, false, false, false, true, true, false })
		assert(hot[1] and hot[2] and hot[3] and not hot[4], "it runs along the cross channels")
	end)

	test("forge: the bellows go to the needle's beat", function()
		local a, b = Forge.beat(77, 10), Forge.beat(77, 11)
		assert(#a == Eruption.BEATS and string.match(a, "^[123]+$") and a ~= b)
		for i, k in Eruption.beat(77, 10) do
			assert(tonumber(string.sub(a, i, i)) == k)
		end
	end)

	test("forge: a steady hand fills the mould, a held-down one spills", function()
		for uid in people(60) do
			local over, t = pour(uid, 12, 0.1)
			assert(over == "full" and t < 32, `a steady hand fills it ({over} {t})`)
			assert(t > Forge.FILL)
		end
		local full = 0
		for uid in people(40) do
			full += if pour(uid, 20, 0.3) == "full" then 1 else 0
		end
		assert(full >= 25, `a clumsy one mostly does too ({full}/40)`)
		-- Held down flat out it spills; never touched, nothing runs.
		local p = Forge.pot()
		local over
		for _ = 1, 60 * 30 do
			over = over or Forge.step(5, p, true, 1 / 60)
		end
		assert(over == "spilt")
		p = Forge.pot()
		for _ = 1, 600 do
			Forge.step(5, p, false, 1 / 60)
		end
		assert(p.fill == 0 and p.spill == 0)
	end)

	-- ---- The rooms and the server ----------------------------------------------------------------
	local R = require("../src/shared/ForgeRooms")
	local P = require("../src/shared/ForgePlaces")
	local Island = require("../src/shared/Island")
	local Server = require("../src/server/Forge")
	local CLOCK = 1798304400
	local function world(done)
		local sq = { state = { [5] = { [Forge.DOOR_KEY] = 1 } }, loaded = { [5] = true } }
		function sq.mark(self, uid, key, v)
			self.state[uid][key] = v
		end
		for i = 1, done or 0 do
			sq.state[5][Forge.key(Forge.ROOMS[i].id)] = 1
		end
		return Server.new({ sideQuests = sq }), sq.state[5]
	end
	local function stand(id, u, y, v)
		local w = R.at(id, u, y + 3, v)
		return w.x, w.y, w.z
	end

	test("forge: its rooms are hollows of their own, clear of every other secret", function()
		local others = { Sewer = "inside", Catacombs = "inside", Depths = "inside", IceCave = "inside", Bunker = "inside", Cove = "inGrotto", IslandTemple = "inside", SandglassCity = "inside", Sandglass = "inDeep", ValeCaves = "inside", CliffLab = "inside", SerpentRooms = "where", StationRooms = "where", PrisonDeep = "where", Mine = "where" }
		for name, f in others do
			others[name] = require(`../src/shared/{name}`)[f]
		end
		for id, r in R.ROOMS do
			for i = 0, 4 do
				for j = 0, 8 do
					for k = 0, 3 do
						local x, y, z = r.x + (i / 2 - 1) * r.half * 0.99, r.y + r.low + (r.high - r.low) * (0.01 + k / 3 * 0.98), r.z + r.z0 + (r.z1 - r.z0) * (0.01 + j / 8 * 0.98)
						assert(R.where(x, y, z) == id, `{id} isn't itself at {x},{y},{z}`)
						for name, inside in others do
							assert(not inside(x, y, z), `{id} runs into {name}`)
						end
					end
				end
			end
		end
	end)

	test("forge: every piece is inside its room, sized, and not too many", function()
		for id, most in { cooling = 2000, furnaces = 2000, pour = 2000, splash = 4400 } do
			local r = R.ROOMS[id]
			local list = R.pieces(id, 5)
			assert(#list > 400 and #list <= most, `{id}: {#list} pieces`)
			for _, p in list do
				assert(p.w > 0 and p.h > 0 and p.d > 0 and p.u == p.u and p.y == p.y and p.v == p.v, `{id}: {p.n}`)
				assert(math.abs(p.u) < r.half + 14 and p.v > r.z0 - 12 and p.v < r.z1 + 12, `{id}: {p.n} at {p.u}, {p.v}`)
			end
		end
	end)

	test("forge: the server only takes a room that's really been done, in order", function()
		local s, saved = world()
		local x, y, z = stand("cooling", 0, 0, 8)
		s:seen(5, x, y, z, 100)
		assert(s:act(5, "done", "cooling", x, y, z, 130, CLOCK) == nil, "from the way in")
		x, y, z = stand("cooling", 0, 0, Forge.HALL - 8)
		assert(s:act(5, "done", "cooling", x, y, z, 105, CLOCK) == nil, "too soon")
		saved[Forge.DOOR_KEY] = nil
		assert(s:act(5, "done", "cooling", x, y, z, 130, CLOCK) == nil, "before the rock's split")
		saved[Forge.DOOR_KEY] = 1
		local fx, fy, fz = stand("furnaces", 0, 0, 30)
		assert(s:act(5, "gates", "01111", fx, fy, fz, 130, CLOCK) == nil, "out of order")
		s:seen(5, x, y, z, 131)
		assert(s:act(5, "done", "cooling", x, y, z, 150, CLOCK) == "open" and saved["forge.cooling"] == 1)
	end)

	test("forge: the furnaces and the bellows on the server", function()
		local s, saved = world(1)
		local x, y, z = stand("furnaces", 0, 0, 30)
		local beat = Forge.beat(5, Eruption.week(CLOCK))
		assert(s:act(5, "pump", beat, x, y, z, 1, CLOCK) == nil, "cold furnaces")
		local lit = 0
		for n = 0, 31 do
			local text = ""
			for k = 0, 4 do
				text ..= bit32.extract(n, k)
			end
			local got = s:act(5, "gates", text, x, y, z, 2, CLOCK)
			assert((got == "lit") == Forge.lit(Forge.works(5), text))
			lit += if got then 1 else 0
		end
		assert(lit > 0)
		for _, junk in { "", "1", "0111x", "011111" } do
			assert(s:act(5, "gates", junk, x, y, z, 2, CLOCK) == nil)
		end
		local wrong = (if string.sub(beat, 1, 1) == "1" then "2" else "1") .. string.sub(beat, 2)
		assert(s:act(5, "pump", wrong, x, y, z, 3, CLOCK) == "wrong" and not saved["forge.furnaces"])
		assert(s:act(5, "pump", beat, x, y, z, 4, CLOCK) == "open" and saved["forge.furnaces"] == 1)
	end)

	test("forge: a pour takes as long as it takes, at the wheel", function()
		local s, saved = world(2)
		local x, y, z = stand("pour", 0, 0, 90)
		assert(s:act(5, "tip", "", x, y, z, 1, CLOCK) == nil, "from across the room")
		x, y, z = stand("pour", R.POUR.wheel.u, 0, R.POUR.wheel.v - 3)
		assert(s:act(5, "poured", "", x, y, z, 50, CLOCK) == nil, "never tipped")
		assert(s:act(5, "tip", "", x, y, z, 51, CLOCK) == "go")
		assert(s:act(5, "poured", "", x, y, z, 56, CLOCK) == nil, "too soon")
		assert(s:act(5, "poured", "", x, y, z, 51 + Forge.FILL, CLOCK) == "open" and saved["forge.pour"] == 1)
	end)

	test("forge: the drive out can be won at an easy pace, a slow one is caught, and there's no jumping ahead", function()
		local F = require("../src/shared/CarFeel")
		local T = R.TUBE
		-- Drives the real car's steering, aiming a little way up the road round what's in it.
		local function drive(cap)
			local s, saved = world(3)
			local x, y, z = stand("splash", 0, 0, 9)
			assert(s:act(5, "wake", "", x, y, z, 0, CLOCK) == "far")
			x, y, z = stand("splash", 8, 0, T.CAR.v)
			assert(s:act(5, "wake", "", x, y, z, 0, CLOCK) == "go")
			s:begin(5, 0)
			assert(s:racing(5) and s:act(5, "wake", "", x, y, z, 0, CLOCK) == nil)
			local u, v, yaw = 0, T.CAR.v, 0
			local car, tune, now = F.new(), F.tune(143), 0
			while now < 70 do
				now += 1 / 30
				local ahead = v + 12 + car.speed * 0.32
				local tu = R.tube(math.max(ahead, T.HALL))
				for _, q in T.BLOCKS do
					if math.abs(q[1] - ahead) < 26 then
						tu -= q[2] * 3.5
					end
				end
				local d = (math.atan2(tu - u, ahead - v) - yaw + math.pi) % (2 * math.pi) - math.pi
				car = F.step(car, 1 / 30, if car.speed < cap then 1 else 0, math.clamp(-d * 3, -1, 1), false, tune)
				yaw -= car.turn / 30
				u += math.sin(yaw) * car.speed / 30
				v += math.cos(yaw) * car.speed / 30
				local mid, h = R.tube(math.max(v, T.HALL))
				if v > T.HALL then
					assert(math.abs(u - mid) < T.HALF - 3, `into the wall at {v} ({u - mid})`)
					for _, q in T.BLOCKS do
						if math.abs(v - q[1]) < 4 then
							assert((u - mid) * q[2] < 4.5, `into the rocks at {q[1]}: {(u - mid) * q[2]}`)
						end
					end
				end
				local x1, y1, z1 = stand("splash", u, h, v)
				local over = s:drive(5, x1, y1, z1, true, now)
				if over then
					return over, now - s.WARM, saved["forge.out"]
				end
			end
			return "never", now
		end
		local over, t, out = drive(62)
		assert(over == "won" and out == 1 and t < T.TIME - 6, `{over} after {t}`)
		over, t, out = drive(46)
		assert(over == "won", `an easy pace: {over} after {t}`)
		over, t, out = drive(25)
		assert(over == "late" and not out, `slow: {over}`)
		local s, saved = world(3)
		s:begin(5, 0)
		local x, y, z = stand("splash", 0, 0, T.CAR.v)
		assert(s:drive(5, x, y, z, true, 1) == nil and s:drive(5, x, y, z, false, 1.1) == "left")
		s:begin(5, 0)
		assert(s:drive(5, x, y, z, true, 1) == nil)
		local u, h = R.tube(T.END)
		x, y, z = stand("splash", u, h, T.END)
		assert(s:drive(5, x, y, z, true, 1.1) == nil and not saved["forge.out"], "jumped to the end")
	end)

	test("forge: the leap clears the mountain, its road and the Coast Road, and lands in deep water", function()
		local over = false
		for i = 0, 40 do
			local x, y, z = P.leapAt(i / 40)
			assert(y >= Island.sample(x, z).h - 0.5, `into the ground at {i}`)
			if Island.road(x, z, 20) then
				over = true
				assert(y > Island.sample(x, z).h + 30, "too low over the road")
			end
		end
		assert(over, "the road's not under it")
		local B, S = P.LANDING, P.SHORE
		assert(Island.sample(B.x, B.z).h < -6, "it's not deep enough")
		assert(Island.sample(S.x, S.z).h > 1, "the sand's under water")
	end)

	test("forge: the quest starts once the lava's been outrun, follows the rooms, and pays once", function()
		local Quests = require("../src/shared/SideQuests")
		local SideQuests = require("../src/server/SideQuests")
		local q = Quests.byId[Forge.QUEST]
		assert(q.title == Forge.TITLE and q.prize == Forge.PRIZE)
		local paid = {}
		local sq = SideQuests.new(nil, function(_, quest)
			table.insert(paid, quest.id)
			return true
		end)
		local U = 52
		sq:load(U)
		local function poll()
			return sq:touch(U, 0, 0, 0, SideQuests.flags(sq.progress[U], false, false, false, false, sq.state[U]))
		end
		poll()
		assert(not sq.progress[U][Forge.QUEST], "started on its own")
		sq:mark(U, Forge.DOOR_KEY, 1)
		poll()
		assert(sq.progress[U][Forge.QUEST] == 2, `the split rock: {sq.progress[U][Forge.QUEST]}`)
		for i, r in Forge.ROOMS do
			sq:mark(U, Forge.key(r.id), 1)
			poll()
			assert(sq.progress[U][Forge.QUEST] == i + 2, `room {i}`)
		end
		assert(#paid == 0, "paid before the splash")
		sq:mark(U, Forge.OUT_KEY, 1)
		for _ = 1, 3 do
			poll()
		end
		assert(#paid == 1 and sq.progress[U][Forge.QUEST] == Quests.DONE)
	end)

	test("forge: a rumour, a findable secret, its Warp spot on the road, a page in the Explorer's Book", function()
		local Places = require("../src/shared/Places")
		local Book = require("../src/shared/ExplorerBook")
		local Prefs = require("../src/server/Prefs")
		local rumour, page = false, false
		for _, r in Places.RUMOURS do
			rumour = rumour or r.id == "emberforge"
		end
		for _, p in Book.PAGES do
			page = page or p.id == "secret:emberforge"
		end
		assert(rumour and page and Places.FINDABLE.emberforge and Prefs.FINDABLE.emberforge, "not in the book")
		local x, y, z = stand("cooling", 0, 0, 8)
		assert(Places.entered("emberforge", x, y, z) and Places.underground(x, y, z), "not found in the first room")
		local s = Places.secretSpot("emberforge")
		local on = Island.ember(s.x, s.z, Island.EMBER.half)[1]
		assert(on and math.abs(on.y - s.y) < 1, "the Warp spot isn't on the road")
	end)

	test("forge: the prize card's film has the whole lava tube round the car", function()
		local names = {}
		for _, q in require("../src/shared/CardFilms").get("emberforge").set() do
			for _, p in q.pieces do
				names[p.n] = true
			end
		end
		for _, n in { "TubeRoad", "TubeSide", "TubeRoof", "TubeLava", "TubeSlab" } do
			assert(names[n], `{n} is missing from the film`)
		end
		assert(not names.TubRib and not names.CoalTub, "the coal tubs sweep past the camera")
	end)
end
