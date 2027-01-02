--!nocheck
-- Tests for the phone speed check (server/Admin/SpeedCheck, SpeedReports): the readings it takes,
-- where they go, that nobody's name goes with them, and that only an admin can send any.

return function(test)
	local SpeedCheck = require("../src/server/Admin/SpeedCheck")
	local SpeedReports = require("../src/server/Admin/SpeedReports")
	local Admin = require("../src/server/Admin")
	local Places = require("../src/shared/Places")
	local Metro = require("../src/shared/Metro")

	-- Every stop is somewhere the server can put you.
	test("speedcheck: every stop can be reached and the highway drive stays on the highway", function()
		local seen = {}
		for _, stop in SpeedCheck.STOPS do
			assert(not seen[stop.id], `two stops called {stop.id}`)
			seen[stop.id] = true
			if stop.how == "car" or stop.how == "drive" then
				local at = Places.spot(stop.place) or SpeedCheck.spot(stop.place, Metro)
				assert(at, `no way to {stop.name}`)
				assert(math.abs(at.dx ^ 2 + at.dz ^ 2 - 1) < 0.01, `{stop.name}: no way to face`)
			end
		end
		assert(SpeedCheck.spot("speed:nowhere", Metro) == nil)
		-- (The streets are seen from the town view's own stop, before the tour leaves for the Hub.)
		assert(SpeedCheck.STOPS[1].id == "town" and SpeedCheck.STOPS[2].how == "street")
		do
			local at = SpeedCheck.spot("speed:highway", Metro)
			local _, v = Metro.toCity(at.x, at.z)
			assert(v > Metro.HIGHWAY_FROM, "the highway drive starts before the highway does")
			-- It ends short of the city's first street.
			assert(v + SpeedCheck.DRIVE * SpeedCheck.DRIVE_SPEED < Metro.V0, "the highway drive runs into the city")
		end
	end)

	-- Frame times into numbers.
	test("speedcheck: frame times into numbers", function()
		do
			local t = {}
			for i = 1, 100 do
				t[i] = if i <= 90 then 1 / 60 else 0.1
			end
			local s = SpeedCheck.sum(t)
			assert(s.mid == 16.7 and s.slow == 100 and s.worst == 100 and s.long == 10 and s.n == 100)
			assert(math.abs(s.fps - 40) < 0.1)
			assert(SpeedCheck.sum({}).fps == 0)
		end
	end)

	-- What a reading may hold.
	test("speedcheck: a reading holds only plain numbers and words", function()
		assert(SpeedCheck.clean("x") == nil and SpeedCheck.clean({ now = 1 }) == nil)
		do
			local row = SpeedCheck.clean({ stop = "hub", bad = 0 / 0, now = { fps = 31.5 }, ["a b"] = 1, word = "<b>" .. string.rep("a", 99), f = print, round = { 1, 2 } })
			assert(row.now.fps == 31.5 and row.bad == 0 and row["a b"] == nil and #row.word == 40 and row.f == nil and row.round[2] == 2)
			local big = { stop = "hub" }
			for i = 1, 2000 do
				big["k" .. i] = i
			end
			local n = 0
			for _ in SpeedCheck.clean(big) do
				n += 1
			end
			assert(n <= SpeedCheck.MAX_KEYS + 1)
		end
	end)

	-- Through the admin remote.
	test("speedcheck: only an admin sends readings, with no name or id in them", function()
		do
			local kept, posts, answer = {}, {}, true
			local store = { GetAsync = function(_, k)
				return kept[k]
			end, SetAsync = function(_, k, v)
				kept[k] = v
			end }
			local http = { JSONEncode = function(_, v)
				return v
			end, RequestAsync = function(_, req)
				table.insert(posts, req.Body)
				return { Success = answer }
			end }
			local OWNER = 122354997
			local desk = Admin.new({ speed = SpeedReports.new({ store = store, http = http, version = 7, spawn = function(f)
				f()
			end, uid = function()
				return "run-1"
			end }) })
			local me, them = { UserId = OWNER, Name = "someone" }, { UserId = 555, Name = "other" }
			assert(desk:run(them, "speedDue") == false and desk:run(them, "speedRow", { stop = "hub" }) == false)
			assert(select(2, desk:run(me, "speedDue")) == true)
			assert(select(2, desk:run(me, "speedRow", { stop = "hub" })) == false, "a reading before the tour began")
			desk:run(me, "speedBegin")
			assert(select(2, desk:run(me, "speedRow", { stop = "hub", now = { fps = 60 } })) == true)
			answer = false
			assert(select(2, desk:run(me, "speedRow", { stop = "farms" })) == false)
			assert(#posts == 2 and posts[2].p_run == "run-1" and posts[2].p_seq == 2 and posts[2].p_row.version == 7)
			assert(#kept["run:run-1"] == 2, "a reading the database missed is still kept")
			local function look(v)
				if type(v) == "table" then
					for k, x in v do
						look(k)
						look(x)
					end
				end
				assert(v ~= OWNER and v ~= "someone", "whose phone it is must not leave the game")
			end
			look(posts)
			assert(select(2, desk:run(me, "speedDue")) == true, "still due until it's finished")
			desk:run(me, "speedDone")
			assert(select(2, desk:run(me, "speedDue")) == false)
		end
	end)
end
