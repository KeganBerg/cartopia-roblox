--!nocheck
-- Tests for Strange Signals, the Star Circle's long chain (shared/StarCircle, shared/SideQuests,
-- server/SideQuests' night stamps and marks): where its spots are, the radios' dial, the
-- telescope's sky, and the chain played through on the server's rules (a circle a night, a radio
-- only once tuned, the telescope only once done, kept over a save and a load).

local Quests = require("../src/shared/SideQuests")
local Star = require("../src/shared/StarCircle")
local Landscape = require("../src/shared/Landscape")
local FarmProps = require("../src/shared/FarmProps")
local Server = require("../src/server/SideQuests")

local q = Quests.byId.circle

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
	test("star circle: ten steps, the three new circles a night apart on farms of their own", function()
		assert(#q.steps == 10, `{#q.steps} steps`)
		-- (The first two kept their places: a player part way keeps their step.)
		assert(q.steps[1].needs == nil and q.steps[2].needs == nil, "the start needs nothing")
		local spots = { q.steps[1], q.steps[2] }
		for k = 3, 5 do
			local s = q.steps[k]
			assert(s.needs == "NewNight:circle", `circle step {k} isn't one a night`)
			assert(not Landscape.inRock(s.x, s.z, 30), `circle step {k} is in the rim's rock`)
			for _, o in spots do
				assert((s.x - o.x) ^ 2 + (s.z - o.z) ^ 2 > 400 ^ 2, `circle step {k} is too near another`)
			end
			table.insert(spots, s)
		end
		assert(table.find(Quests.NIGHTLY, "circle"), "the server doesn't stamp its nights")
		-- (No other quest's spot is in the new circles' fields.)
		for _, other in Quests.LIST do
			if other.id ~= "circle" then
				for _, s in other.steps do
					for k = 3, 5 do
						local c = q.steps[k]
						assert((s.x - c.x) ^ 2 + (s.z - c.z) ^ 2 > 60 ^ 2, `circle step {k} is on {other.id}'s spot`)
					end
				end
			end
		end
	end)

	test("star circle: the radios stand on their camps' pads, clear of the camps' things", function()
		local camps = {}
		for _, c in Landscape.CAMPS do
			camps[c.kind] = c
		end
		local seen = {}
		for i, r in Star.RADIOS do
			local s = q.steps[5 + i]
			assert(s.needs == Star.tuneKey(r.kind), `step {5 + i} isn't {r.kind}'s radio`)
			local c = camps[r.kind]
			assert(c, `no camp {r.kind}`)
			local d = Landscape.camp(s.x, s.z)
			assert(d == 0, `{r.kind}'s radio is off its camp's pad`)
			assert(not Landscape.inRock(s.x, s.z, 4), `{r.kind}'s radio is in the rock`)
			local u, v = Star.RADIO_AT[1], Star.RADIO_AT[2]
			for _, p in FarmProps.camp(c.kind, c.name, c.seed, "summer") do
				local hw, hd = (p.w or 0) / 2 + 6, (p.d or 0) / 2 + 6
				assert(not (math.abs((p.u or 0) - u) < hw and math.abs((p.v or 0) - v) < hd and (p.y or 0) < 12), `{r.kind}'s radio stands in its camp's {p.n}`)
			end
			-- Its frequency is on the dial and its own, and nobody gives it away (Kegan's "real
			-- challenge", 2026-12-21): not the silo, not the clues before the radio.
			assert(r.freq > Star.FM_LO and r.freq < Star.FM_HI, `{r.kind}: {r.freq} off the dial`)
			assert(not seen[r.freq], `{r.kind}: frequency shared`)
			seen[r.freq] = true
			local words = { ["91.3"] = "ninety one", ["103.7"] = "one oh three", ["87.9"] = "eighty seven" }
			local fs = string.format("%.1f", r.freq)
			for i, st in q.steps do
				if st == s then
					break
				end
				local said = string.lower(st.text)
				assert(not string.find(said, fs, 1, true) and not string.find(said, words[fs], 1, true), `step {i} gives {fs} away`)
			end
			-- The step's words give its number.
			assert(string.find(s.text, tostring(r.number), 1, true), `{r.kind}'s words don't give {r.number}`)
		end
	end)

	test("star circle: the dial finds a radio by its signal and only its own tenth tunes it", function()
		for _, r in Star.RADIOS do
			assert(Star.tuned(r.kind, r.freq), `{r.kind} on its frequency isn't tuned`)
			assert(not Star.tuned(r.kind, r.freq + 0.1) and not Star.tuned(r.kind, r.freq - 0.1), `{r.kind}: a tenth off still tunes`)
			assert(Star.signal(r.kind, r.freq) == 1, "full signal on it")
			assert(Star.signal(r.kind, r.freq + 0.2) > Star.signal(r.kind, r.freq + 0.3), "the signal doesn't fade")
			assert(Star.signal(r.kind, r.freq + 0.5) == 0 and Star.signal(r.kind, r.freq - 1) == 0, "a signal heard far off (a big jump would find it)")
			-- The other stations: music and talk, never on the voice, never the numbers.
			local decoys = Star.DECOYS[r.kind]
			assert(decoys and #decoys >= 2, `{r.kind}: no other stations`)
			for _, d in decoys do
				assert(math.abs(d[1] - r.freq) >= 1 and d[1] > Star.FM_LO and d[1] < Star.FM_HI, `{r.kind}: a station at {d[1]}`)
				local strength, words = Star.station(r.kind, d[1])
				assert(strength == 1 and words == d[2] and not Star.tuned(r.kind, d[1]), `{r.kind}: {d[1]} isn't another station`)
				assert(not string.find(d[2], tostring(r.number), 1, true), `{r.kind}: a station gives the number`)
			end
			local strength, words = Star.station(r.kind, r.freq)
			assert(strength == 1 and words == nil, `{r.kind}: the voice is drowned out`)
			assert(Star.tuned(r.kind, r.freq + 0.04), "between tenths rounds to the tenth")
		end
		assert(not Star.tuned("nope", 90), "a radio that isn't")
		assert(Star.snapFreq(200) == Star.FM_HI and Star.snapFreq(10) == Star.FM_LO, "the dial stops at its ends")
	end)

	test("star circle: the telescope's numbers frame all four signs, apart, and only the right match works", function()
		local a = Star.AIM
		assert(Star.aimed(a.bearing, a.height, a.zoom), "the aim isn't aimed")
		assert(not Star.aimed(a.bearing + 1, a.height, a.zoom) and not Star.aimed(a.bearing, a.height, a.zoom + 1), "near enough is aimed")
		assert(Star.aimed(a.bearing + 360, a.height, a.zoom), "bearing goes round")
		-- The numbers come from the radios.
		local want = { Bearing = a.bearing, Height = a.height, Zoom = a.zoom }
		for _, r in Star.RADIOS do
			assert(want[r.what] == r.number, `{r.kind} gives {r.what} {r.number}, not the aim's`)
		end
		local fov = Star.FOV / a.zoom
		for i, s in Star.SKY do
			assert(Star.signById[s.sign], `slot {i}: no sign {s.sign}`)
			assert(math.abs(s.bearing - a.bearing) + s.size < fov / 2 and math.abs(s.height - a.height) + s.size < fov / 2, `slot {i} isn't wholly in view`)
			for j, t in Star.SKY do
				if j > i then
					assert(math.abs(s.bearing - t.bearing) > s.size + t.size or math.abs(s.height - t.height) > s.size + t.size, `slots {i} and {j} overlap`)
				end
			end
		end
		local right = {}
		for i, s in Star.SKY do
			right[i] = s.sign
		end
		assert(Star.matched(right), "the right match fails")
		local wrong = table.clone(right)
		wrong[1], wrong[2] = wrong[2], wrong[1]
		assert(not Star.matched(wrong), "a swapped match works")
		assert(not Star.matched({}) and not Star.matched(nil), "nothing matched works")
		-- (Every sign is on one of the four crop circles: each its own.)
		local used = {}
		for _, s in Star.SKY do
			assert(not used[s.sign], `{s.sign} twice in the sky`)
			used[s.sign] = true
		end
		assert(#Star.SIGNS == 4, "four signs")
	end)

	test("star circle: the crater's in a tree-free clearing on gentle ground off the roads", function()
		local c = Landscape.STAR_CRATER
		local s = q.steps[#q.steps]
		assert(s.x == c.x and s.z == c.z, "the last step isn't the crater")
		assert(Quests.nearCrater(c.x, c.z), "the server doesn't look there")
		assert(Landscape.road(c.x, c.z) > 60, "the crater is by a road")
		assert(not Landscape.inRock(c.x, c.z, 30), "the crater's in the rock")
		local lo, hi = math.huge, -math.huge
		for _, d in { { 0, 0 }, { 12, 0 }, { -12, 0 }, { 0, 12 }, { 0, -12 } } do
			local h = Landscape.sample(c.x + d[1], c.z + d[2]).h
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
		assert(hi - lo < 6, `the crater's ground falls {hi - lo} studs`)
		for _, t in Landscape.trees("summer") do
			assert((t[1] - c.x) ^ 2 + (t[2] - c.z) ^ 2 > (c.r - 2) ^ 2, "a tree in the crater")
		end
	end)

	test("star circle: played through on the server's rules", function()
		local sq = Server.new(memoryStore(), function()
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local night = { on = false, id = 99 } -- (by day: the night before's)
		local function go(k)
			local s = q.steps[k]
			sq.nightNow = night.id
			return sq:touch(1, s.x, s.z, s.y + 3, Server.flags(p, false, false, false, false, sq.state[1], night))
		end
		go(1)
		assert(p.circle == 2, "the first circle doesn't start it")
		go(2)
		assert(p.circle == 3, "the silo's radio")
		-- By day, the next circle waits for the night.
		go(3)
		assert(p.circle == 3, "a circle by day")
		night.on, night.id = true, 100
		go(3)
		assert(p.circle == 4, "tonight's circle")
		-- The same night: the next circle waits for tomorrow night.
		go(4)
		assert(p.circle == 4, "two circles in one night")
		night.on = false -- (the next morning: still night 100's)
		go(4)
		assert(p.circle == 4, "a circle by day")
		night.on, night.id = true, 101
		go(4)
		go(5)
		assert(p.circle == 5, "two in one night again")
		night.id = 102
		go(5)
		assert(p.circle == 6, "the last circle")
		-- The radios: only once tuned (the server marks it), in order.
		go(6)
		assert(p.circle == 6, "a radio untuned")
		assert(sq:mark(1, Star.tuneKey("lookout"), 1), "mark")
		go(6)
		assert(p.circle == 6, "the wrong radio's tuning")
		assert(sq:mark(1, Star.tuneKey("ranger"), 1), "mark")
		assert(not sq:mark(1, Star.tuneKey("ranger"), 1), "marked twice")
		go(6)
		go(7)
		assert(p.circle == 8, "two radios")
		sq:mark(1, Star.tuneKey("quarry"), 1)
		go(8)
		assert(p.circle == 9, "the third radio")
		go(9)
		assert(p.circle == 9, "the telescope before it's done")
		sq:mark(1, Star.SCOPE_KEY, 1)
		go(9)
		assert(p.circle == 10, "the telescope")
		-- It all survives a save and a load (a new server).
		sq:write(1)
		local store = sq.store
		local again = Server.new(store, function()
			return true
		end)
		again:load(1)
		assert(again.progress[1].circle == 10, "progress lost")
		assert(again.state[1][Star.SCOPE_KEY] == 1 and again.state[1]["circle.night"] == 102, "state lost")
		local s = q.steps[10]
		again.nightNow = 102
		again:touch(1, s.x, s.z, s.y + 3, Server.flags(again.progress[1], false, false, false, false, again.state[1], night))
		assert(again.progress[1].circle == Quests.DONE, "the crater doesn't finish it")
	end)

	test("star circle: nights count from just before the town's night opens", function()
		local DAY = Quests.DAY_MS
		-- A step reached by day counts toward the night before, so that day's night is new.
		assert(Quests.nightId(DAY * 10 + DAY * 0.1) == 9, "by day")
		assert(Quests.nightId(DAY * 10 + DAY * 0.3) == 10, "tonight")
		assert(Quests.nightId(DAY * 10 + DAY * 0.69) == 10, "still tonight")
		assert(Quests.nightId(DAY * 11 + DAY * 0.1) == 10, "next morning")
		-- (Saved state keys are kept clean.)
		local sq = Server.new(nil, function()
			return true
		end)
		sq:load(3)
		assert(not sq:mark(9, "star.scope", 1), "marked for nobody")
	end)
end
