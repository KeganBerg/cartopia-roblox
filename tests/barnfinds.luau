--!nocheck
-- Tests for barn finds (shared/BarnFinds, shared/BarnSheds, shared/BarnShed, server/BarnFinds;
-- Kegan's approved plan and prizes, 2026-12-24): the same five barns and one shed for everyone each
-- week, spread round the world, the shed going round all twelve, the odds, a car fits in each barn
-- and shed without touching anything, every shed on open ground in the woods, the pay table, the
-- record (the full week once, milestones once), and the server's tarp pull and delivery: on foot
-- and close only, one tow at a time, room on Rusty's lot, paid once even across two servers.

local Barn = require("../src/shared/BarnFinds")
local Sheds = require("../src/shared/BarnSheds")
local Shed = require("../src/shared/BarnShed")
local Server = require("../src/server/BarnFinds")
local Landscape = require("../src/shared/Landscape")
local FarmProps = require("../src/shared/FarmProps")
local Spots = require("../src/shared/TreasureSpots")
local Places = require("../src/shared/Places")
local RoadClear = require("../src/shared/RoadClear")

local WEEK0 = Barn.weekOf(os.time())

local function store()
	local data = {}
	return {
		data = data,
		read = function(key)
			return data[key]
		end,
		update = function(key, fn)
			local new = fn(data[key])
			if new ~= nil then
				data[key] = new
			end
			return true
		end,
	}
end

local function server(st, clock, opts)
	opts = opts or {}
	local paid, caught = {}, {}
	local s = Server.new({
		now = function()
			return clock.t
		end,
		read = st.read,
		update = st.update,
		ready = function()
			return opts.ready ~= false
		end,
		room = function()
			return opts.room ~= false
		end,
		pay = function(userId, slot, pay, full)
			table.insert(paid, { userId = userId, model = slot.model, pay = pay, full = full })
			return true
		end,
		catchup = function(userId, rec)
			table.insert(caught, rec.total)
		end,
	})
	return s, paid, caught
end

-- A piece's rotation (rest = Angles(0,ry,0) * Angles(0,0,rz) * Angles(rx,0,0)) as three axis columns.
local function axes(p)
	local function mul(a, b)
		local r = {}
		for i = 1, 3 do
			r[i] = {}
			for j = 1, 3 do
				r[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j]
			end
		end
		return r
	end
	local y, z, x = p.ry or 0, p.rz or 0, p.rx or 0
	local Ry = { { math.cos(y), 0, math.sin(y) }, { 0, 1, 0 }, { -math.sin(y), 0, math.cos(y) } }
	local Rz = { { math.cos(z), -math.sin(z), 0 }, { math.sin(z), math.cos(z), 0 }, { 0, 0, 1 } }
	local Rx = { { 1, 0, 0 }, { 0, math.cos(x), -math.sin(x) }, { 0, math.sin(x), math.cos(x) } }
	local m = mul(mul(Ry, Rz), Rx)
	return { { m[1][1], m[2][1], m[3][1] }, { m[1][2], m[2][2], m[3][2] }, { m[1][3], m[2][3], m[3][3] } }
end

-- Whether a turned box (a piece) and a world-aligned box overlap (separating axes), by more than
-- a hair (0.05).
local function overlaps(p, lo, hi)
	local A = axes(p)
	local ha = { p.w / 2, p.h / 2, p.d / 2 }
	local hb = { (hi[1] - lo[1]) / 2, (hi[2] - lo[2]) / 2, (hi[3] - lo[3]) / 2 }
	local d = { p.u - (lo[1] + hi[1]) / 2, p.y - (lo[2] + hi[2]) / 2, p.v - (lo[3] + hi[3]) / 2 }
	local test = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, A[1], A[2], A[3] }
	for i = 1, 3 do
		for j = 1, 3 do
			local e = { 0, 0, 0 }
			e[j] = 1
			local a = A[i]
			table.insert(test, { a[2] * e[3] - a[3] * e[2], a[3] * e[1] - a[1] * e[3], a[1] * e[2] - a[2] * e[1] })
		end
	end
	for _, L in test do
		local n = math.sqrt(L[1] ^ 2 + L[2] ^ 2 + L[3] ^ 2)
		if n > 1e-6 then
			local ra = 0
			for i = 1, 3 do
				ra += ha[i] * math.abs(A[i][1] * L[1] + A[i][2] * L[2] + A[i][3] * L[3])
			end
			local rb = hb[1] * math.abs(L[1]) + hb[2] * math.abs(L[2]) + hb[3] * math.abs(L[3])
			local dist = math.abs(d[1] * L[1] + d[2] * L[2] + d[3] * L[3])
			if dist > ra + rb - 0.05 * n then
				return false
			end
		end
	end
	return true
end

-- Pieces (FarmProps form) that overlap a box (u0..u1, y0..y1, v0..v1).
local function overlapping(pieces, u0, u1, y0, y1, v0, v1, skip)
	local hits = {}
	for _, p in pieces do
		if (p.lod == "mid") or (skip and skip[p.n]) or p.s == "Model" then
			continue
		end
		if overlaps(p, { u0, y0, v0 }, { u1, y1, v1 }) then
			table.insert(hits, `{p.n}@{math.floor(p.u * 10) / 10},{math.floor(p.y * 10) / 10},{math.floor(p.v * 10) / 10}`)
		end
	end
	return hits
end

return function(test)
	test("weeks start on Monday 00:00 UTC", function()
		assert(Barn.weekStart(0) == 4 * 86400, "1970-01-05")
		local t = Barn.weekStart(WEEK0)
		assert(os.date("!%w", t) == "1" and os.date("!%H:%M", t) == "00:00", `a Monday at midnight: {os.date("!%c", t)}`)
		assert(Barn.weekOf(t) == WEEK0 and Barn.weekOf(t - 1) == WEEK0 - 1, "the week turns at its start")
		assert(Barn.weekEnds(WEEK0) == Barn.weekStart(WEEK0 + 1), "ends when the next starts")
	end)

	test("each week: five different barns spread round the world and one shed, the same for everyone", function()
		for w = WEEK0, WEEK0 + 60 do
			local slots = Barn.slots(w)
			assert(#slots == Barn.SLOTS and Barn.SLOTS == 6, "six finds")
			local seen = {}
			for i = 1, Barn.BARNS do
				local s = slots[i]
				assert(s.kind == "barn" and s.farm and s.farm.kind ~= "windmill", `week {w} slot {i} is a barn`)
				assert(not seen[s.farm.seed], `week {w}: farm {s.farm.seed} twice`)
				seen[s.farm.seed] = true
				for j = 1, i - 1 do
					local o = slots[j]
					local d = math.sqrt((o.x - s.x) ^ 2 + (o.z - s.z) ^ 2)
					assert(d > 400, `week {w}: barns {j} and {i} only {math.floor(d)} apart`)
				end
				assert(s.paint and s.icon, "a barn's picture")
			end
			assert(slots[6].kind == "shed" and slots[6].rarity == "rare", "the shed, always a Rare")
			-- Worked out again, the same.
			local again = Barn.slots(w)
			for i = 1, 6 do
				assert(again[i].id == slots[i].id and again[i].model == slots[i].model, "the same for everyone")
			end
		end
		-- Two barns in one week never look alike (paint and figure).
		for w = WEEK0, WEEK0 + 60 do
			local looks = {}
			for i = 1, Barn.BARNS do
				local s = Barn.slots(w)[i]
				local k = s.paint .. s.icon
				assert(not looks[k], `week {w}: two barns look alike`)
				looks[k] = true
			end
		end
	end)

	test("the shed goes round all twelve before any comes back", function()
		assert(#Sheds == 12, `12 sheds, got {#Sheds}`)
		local seen = {}
		for w = WEEK0, WEEK0 + 11 do
			local id = Barn.slots(w)[6].id
			assert(not seen[id], `shed {id} twice in 12 weeks`)
			seen[id] = true
		end
	end)

	test("odds: Common 50, Scarce 35, Rare 15 (the shed always Rare), only the classic rescue cars", function()
		local n, count = 0, { common = 0, scarce = 0, rare = 0 }
		local all = {}
		for r, list in Barn.CARS do
			for _, m in list do
				all[m] = r
			end
		end
		for w = 1000, 4000 do
			for i, s in Barn.slots(w) do
				assert(all[s.model] == s.rarity, `{s.model} is a {s.rarity} car`)
				if i <= Barn.BARNS then
					n += 1
					count[s.rarity] += 1
				end
			end
		end
		for _, o in Barn.ODDS do
			local share = count[o[1]] / n * 100
			assert(math.abs(share - o[2]) < 2, `{o[1]}: {share}% vs {o[2]}%`)
		end
		local total = 0
		for _, o in Barn.ODDS do
			total += o[2]
		end
		assert(total == 100, "odds add to 100")
	end)

	test("the pay table (Kegan's approved numbers)", function()
		local P = Barn.PAY
		assert(P.common.coins == 1000 and P.common.xp == 50 and P.common.gems == 0, "common")
		assert(P.scarce.coins == 2500 and P.scarce.xp == 100 and P.scarce.gems == 0, "scarce")
		assert(P.rare.coins == 6000 and P.rare.xp == 200 and P.rare.gems == 10, "rare")
		assert(P.shed.coins == 6000 and P.shed.xp == 200 and P.shed.gems == 20, "shed")
		assert(Barn.FULL_WEEK.potion == "lucky" and Barn.FULL_WEEK.gems == 25, "full week")
		local M = Barn.MILESTONES
		assert(M[1].at == 5 and M[1].title and M[2].at == 15 and M[2].aura == "rustdust" and M[3].at == 30 and M[3].car == "hayloft" and M[3].title, "milestones")
		local s = Barn.slots(WEEK0)[6]
		assert(Barn.payFor(s) == P.shed, "the shed pays its own")
	end)

	test("a car fits in every barn: inside its walls, clear of the stalls, ladder, posts and bench", function()
		local L, W, H = Barn.CAR_BOX[1], Barn.CAR_BOX[2], Barn.CAR_BOX[3]
		for _, f in Barn.barnFarms() do
			local bu, bv = Barn.barnUV(f)
			local cu, cv = bu + Barn.CAR_U, bv + Barn.CAR_V
			assert(math.abs(cu - bu) + L / 2 < Barn.BARN_W / 2 - 0.6, "inside the side walls")
			assert(cv - W / 2 > bv - Barn.BARN_D / 2 + 0.6, "inside the front wall")
			local pieces = FarmProps.pieces(f.kind, f.seed, nil)
			local skip = table.clone(Barn.MOVE_ASIDE)
			-- (The floor's straw, under the wheels.)
			skip.Straw = true
			local hits = overlapping(pieces, cu - L / 2, cu + L / 2, Barn.FLOOR + 0.2, Barn.FLOOR + H, cv - W / 2, cv + W / 2, skip)
			assert(#hits == 0, `farm {f.seed}: the car touches {table.concat(hits, ", ")}`)
			-- The lantern by it, either way the car's nose points: inside, clear of everything.
			local lw, lh = Barn.LAMP_BOX[1] / 2, Barn.LAMP_BOX[2]
			for _, turn in { 1, -1 } do
				local lu, lv = Barn.barnLamp(turn)
				lu += bu
				lv += bv
				assert(lv - lw > bv - Barn.BARN_D / 2 + 0.6 and math.abs(lu - bu) + lw < Barn.BARN_W / 2 - 0.6, `farm {f.seed}: the lantern inside`)
				local lamps = overlapping(pieces, lu - lw, lu + lw, Barn.FLOOR + 0.2, Barn.FLOOR + lh, lv - lw, lv + lw, skip)
				assert(#lamps == 0, `farm {f.seed}: the lantern touches {table.concat(lamps, ", ")}`)
				assert(lv + lw < cv - W / 2, "beside the car, not under it")
			end
		end
		-- And the doorway it comes out of is the barn's 14 wide one, in front of it.
		local s = Barn.slots(WEEK0)[1]
		assert(math.sqrt((s.door[1] - s.x) ^ 2 + (s.door[3] - s.z) ^ 2) < 16, "the doors are close")
	end)

	test("a car fits in every shed, its doors swing clear, and its pieces are well formed", function()
		local L, W, H = Barn.CAR_BOX[1], Barn.CAR_BOX[2], Barn.CAR_BOX[3]
		for i, sh in Sheds do
			local pieces = Shed.pieces(i, sh.y - sh.low, nil, function()
				return -1
			end)
			assert(#pieces > 150, `shed {i}: detailed ({#pieces} pieces)`)
			local doors = 0
			for _, p in pieces do
				assert(p.w > 0 and p.h > 0 and p.d > 0, `shed {i}: {p.n} has a size`)
				assert(string.match(p.c, "^#%x%x%x%x%x%x$"), `shed {i}: {p.n} colour {p.c}`)
				assert(p.lod == "near" or p.lod == "fine" or p.lod == "mid" or p.lod == "both", `{p.n} lod`)
				if string.find(p.n, "^ShedDoor") then
					doors += 1
				end
			end
			assert(doors >= 10, "two doors with their rails, braces and hinges")
			-- Inside: room for the car along v, nose to the doors.
			local cv = Barn.SHED_CAR_V
			local hits = overlapping(pieces, -W / 2, W / 2, Shed.FLOOR + 0.2, Shed.FLOOR + H, cv - L / 2, cv + L / 2, { Floor = true, Stain = true, Flex = true, Bulb = true })
			assert(#hits == 0, `shed {i}: the car touches {table.concat(hits, ", ")}`)
			local lu, lv = Barn.shedLamp()
			local lw = Barn.LAMP_BOX[1] / 2
			local lamps = overlapping(pieces, lu - lw, lu + lw, Shed.FLOOR + 0.2, Shed.FLOOR + Barn.LAMP_BOX[2], lv - lw, lv + lw, { Floor = true, Stain = true, Flex = true, Bulb = true })
			assert(#lamps == 0, `shed {i}: the lantern touches {table.concat(lamps, ", ")}`)
			assert(lu - lw > W / 2 and lu + lw < Shed.W / 2 - 0.6, "the lantern beside the car, inside the walls")
			assert(cv - L / 2 > -Shed.D / 2 + 0.6 and cv + L / 2 < Shed.D / 2 - 0.6, "between the walls")
			assert(W < Shed.OPEN_W - 2, "out through the doorway")
		end
	end)

	test("every shed stands in the woods on near-level open ground, well off the roads and secrets", function()
		local ids = {}
		for i, s in Sheds do
			assert(s.id == `shed{i}` and not ids[s.id], "ids in order, once")
			ids[s.id] = true
			assert(Landscape.inside(s.x, s.z), `{s.id} in the land`)
			local m = math.max(math.abs(s.x), math.abs(s.z))
			assert(m > Landscape.INNER + 100 and m < Landscape.COUNTRY, `{s.id} in the countryside band`)
			assert(Landscape.road(s.x, s.z) > 80, `{s.id} off the roads`)
			assert(not Landscape.inRock(s.x, s.z, 25), `{s.id} out of the rock`)
			assert(Landscape.lakeQ(s.x, s.z) > 1.4, `{s.id} out of the lake`)
			assert(Landscape.sample(s.x, s.z).yard > 140, `{s.id} out of the farms' yards`)
			-- Its ground is a clearing (no tree through the roof).
			local found = false
			for _, c in Landscape.CLEARINGS do
				if c.x == s.x and c.z == s.z and c.r >= 20 then
					found = true
				end
			end
			assert(found, `{s.id}: its clearing`)
			-- Level enough: the floor (y) at the highest ground under it, the footing to the lowest.
			for _, o in { { 0, 0 }, { 11, 10 }, { -11, 10 }, { 11, -10 }, { -11, -10 } } do
				local x, _, z = Barn.shedPoint(s, o[1], 0, o[2])
				local h = Landscape.sample(x, z).h
				assert(h <= s.y + 0.6 and h >= s.low - 1.2, `{s.id}: ground {h} under its floor {s.y} (low {s.low})`)
			end
			for _, t in Spots do
				assert((t.x - s.x) ^ 2 + (t.z - s.z) ^ 2 > 120 * 120, `{s.id} away from treasure spot {t.id}`)
			end
			for _, sec in Places.SECRETS do
				local ok, at = pcall(Places.secretSpot, sec.id)
				if ok and at then
					assert((at.x - s.x) ^ 2 + (at.z - s.z) ^ 2 > 200 * 200, `{s.id} away from {sec.id}`)
				end
			end
			for j = 1, i - 1 do
				local o = Sheds[j]
				assert((o.x - s.x) ^ 2 + (o.z - s.z) ^ 2 > 600 * 600, `{s.id} away from {o.id}`)
			end
			assert(not RoadClear.onGrid(s.x, s.z, 40), `{s.id} off the world roads`)
		end
	end)

	test("the record: towed home once, the full week once, milestones once", function()
		local r = Barn.clean(nil)
		assert(r.total == 0 and #r.got == 0, "empty")
		local wonAll = {}
		for slot = 1, 6 do
			local new, full, won = Barn.deliver(r, WEEK0, slot)
			assert(new, `slot {slot}`)
			assert(full == (slot == 6), `the full week on the sixth only ({slot})`)
			for _, k in won do
				table.insert(wonAll, k)
			end
			r = new
		end
		assert(r.total == 6 and #wonAll == 1 and wonAll[1] == 1, "5 finds: Barn Hunter")
		assert(Barn.deliver(r, WEEK0, 3) == nil, "not twice")
		-- Next week starts afresh, total goes on; the full week again is paid again (a new week).
		local new, full = Barn.deliver(r, WEEK0 + 1, 3)
		assert(new and not full and #new.got == 1 and new.total == 7, "a new week")
		-- Encoded for the client.
		local back = Barn.decode(Barn.encode(r))
		assert(back.week == r.week and back.total == 6 and #back.got == 6, "round trip")
		assert(Barn.clean({ week = WEEK0, got = { 1, 1, 9, "x" }, total = -3, ms = { 1, 7 } }).total == 0, "cleaned")
		local c = Barn.clean({ week = WEEK0, got = { 1, 1, 9, "x" }, total = 4, ms = { 1, 7 } })
		assert(#c.got == 1 and #c.ms == 1, "bad entries dropped")
		local w, k, m = Barn.readTow(Barn.towTag(WEEK0, 4, "gullwing"))
		assert(w == WEEK0 and k == 4 and m == "gullwing", "tow tag")
		assert(Barn.left(3 * 86400 + 4 * 3600) == "3D 4H" and Barn.left(5 * 60) == "5M", "time left")
	end)

	test("server: pull on foot and close, one tow at a time, room on the lot", function()
		local st = store()
		local clock = { t = Barn.weekStart(WEEK0) + 3600 }
		local s = server(st, clock)
		local slot = Barn.slots(WEEK0)[2]
		local t, why = s:pull(1, 2, slot.x, slot.y, slot.z, true)
		assert(not t and why == "seated", "not from a car")
		clock.t += 2
		t, why = s:pull(1, 2, slot.x + 40, slot.y, slot.z, false)
		assert(not t and why == "far", "close only")
		clock.t += 2
		t, why = s:pull(1, 2, slot.x, slot.y, slot.z, false)
		assert(t and t.model == slot.model and t.slot == 2, `pulled: {why}`)
		clock.t += 2
		local other = Barn.slots(WEEK0)[3]
		local t2, why2 = s:pull(1, 3, other.x, other.y, other.z, false)
		assert(not t2 and why2 == "towing other", "one at a time")
		assert(s:drop(1), "let go")
		clock.t += 2
		local full = server(store(), clock, { room = false })
		local t3, why3 = full:pull(1, 2, slot.x, slot.y, slot.z, false)
		assert(not t3 and why3 == "full", "Rusty's lot full")
		local slow = server(store(), clock)
		slow:pull(1, 2, slot.x + 40, slot.y, slot.z, false)
		local _, w4 = slow:pull(1, 2, slot.x, slot.y, slot.z, false)
		assert(w4 == "slow down", "a second between pulls")
	end)

	test("server: delivered once, paid once, even across two servers; the week turning lets it go", function()
		local st = store()
		local clock = { t = Barn.weekStart(WEEK0) + 3600 }
		local a, paidA, caughtA = server(st, clock)
		local b, paidB = server(st, clock)
		local slot = Barn.slots(WEEK0)[1]
		assert(a:pull(7, 1, slot.x, slot.y, slot.z, false), "pulled on server A")
		assert(b:pull(7, 1, slot.x, slot.y, slot.z, false), "and on server B (before A delivered)")
		local res = a:deliver(7)
		assert(res and res.model == slot.model and res.pay == Barn.payFor(slot) and not res.full, "delivered")
		assert(#paidA == 1 and paidA[1].model == slot.model, "paid on A")
		assert(#caughtA == 1, "milestones looked at")
		local res2, why = b:deliver(7)
		assert(not res2 and why == "got", "not paid again on B")
		assert(#paidB == 0, "B paid nothing")
		clock.t += 2
		local again, w2 = a:pull(7, 1, slot.x, slot.y, slot.z, false)
		assert(not again and w2 == "got", "can't pull it again this week")
		-- A tow from last week is gone once the week turns.
		clock.t += 2
		local s2 = Barn.slots(WEEK0)[4]
		assert(a:pull(7, 4, s2.x, s2.y, s2.z, false), "pulled")
		clock.t = Barn.weekStart(WEEK0 + 1) + 5
		assert(a:tow(7) == nil, "let go when the week turns")
		local r3, w3 = a:deliver(7)
		assert(not r3 and w3 == "none", "nothing to deliver")
	end)

	test("server: all six in a week pays the full week once", function()
		local st = store()
		local clock = { t = Barn.weekStart(WEEK0) + 3600 }
		local s, paid = server(st, clock)
		for i, slot in Barn.slots(WEEK0) do
			clock.t += 5
			assert(s:pull(9, i, slot.x, slot.y, slot.z, false), `pull {i}`)
			local res = s:deliver(9)
			assert(res and res.full == (i == 6), `slot {i} full week: {res and tostring(res.full)}`)
		end
		local fulls = 0
		for _, p in paid do
			if p.full then
				fulls += 1
			end
		end
		assert(#paid == 6 and fulls == 1, "six paid, one full week")
		assert(s:record(9).total == 6, "six in all")
	end)
	test("barns: no car twice in a week while its rarity has another", function()
		local counts = { common = 0, scarce = 0, rare = 0 }
		for w = Barn.VARIED_FROM, Barn.VARIED_FROM + 199 do
			local seen: { [string]: number } = {}
			local per: { [string]: number } = {}
			for i = 1, Barn.BARNS do
				local slot = Barn.slots(w)[i]
				seen[slot.model] = (seen[slot.model] or 0) + 1
				per[slot.rarity] = (per[slot.rarity] or 0) + 1
				counts[slot.rarity] += 1
			end
			for id, k in seen do
				local r
				for rr, list in Barn.CARS do
					if table.find(list, id) then
						r = rr
					end
				end
				assert(k == 1 or per[r] > #Barn.CARS[r], `week {w}: {id} {k} times`)
			end
		end
		-- The rarity odds are unchanged (50/35/15 over 1,000 barns, within a few points).
		assert(math.abs(counts.common / 1000 - 0.5) < 0.06 and math.abs(counts.rare / 1000 - 0.15) < 0.04, `odds {counts.common} {counts.scarce} {counts.rare}`)
	end)
end
