--!nocheck
-- Tests for server/Crews: starting, joining, requests, ranks, leaving and the browser.

local Crews = require("../src/server/Crews")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

local EMBLEMS = { "🏁", "🔥" }
local COLORS = { "#ff7043", "#1e88e5" }

local function make()
	local w = { now = 0, n = 0 }
	w.c = Crews.new({
		clock = function()
			return w.now
		end,
		newId = function()
			w.n += 1
			return `crew{w.n}`
		end,
		emblems = EMBLEMS,
		colors = COLORS,
	})
	return w
end

local function who(name, level, power)
	return { name = name, town = name .. "ville", level = level or 10, power = power or 100, wins = 1, trophies = 2 }
end

local function spec(over)
	local s = { name = "Night Riders", tag = "nr", emblem = "🏁", color = "#ff7043", motto = "Go fast", minLevel = 1, joinMode = "open" }
	for k, v in over or {} do
		s[k] = v
	end
	return s
end

return function(test)
	test("crews: starting one checks the name, tag and look, and names are taken once", function()
		local w = make()
		expectEq(select(2, w.c:create(1, who("Ann"), spec({ name = "ab" }))), "name", "too short")
		expectEq(select(2, w.c:create(1, who("Ann"), spec({ tag = "N-R" }))), "tag", "bad tag")
		expectEq(select(2, w.c:create(1, who("Ann"), spec({ emblem = "💩" }))), "emblem", "not on the list")
		expectEq(select(2, w.c:create(1, who("Ann"), spec({ joinMode = "secret" }))), "mode", "join mode")
		local id = w.c:create(1, who("Ann"), spec())
		expectEq(id, "crew1", "started")
		local mine = w.c:mine(1)
		expectEq(mine.role, "leader", "leader")
		expectEq(mine.crew.tag, "NR", "tag upper-cased")
		expectEq(select(2, w.c:create(1, who("Ann"), spec({ name = "Other", tag = "OT" }))), "in a crew", "one crew")
		expectEq(select(2, w.c:create(2, who("Bo"), spec({ name = "night riders", tag = "BO" }))), "name taken", "name, any case")
		expectEq(select(2, w.c:create(2, who("Bo"), spec({ name = "Bo Crew", tag = "NR" }))), "tag taken", "tag")
		expectEq(w.c:mineId(2), nil, "a failed start leaves no claim")
		-- What the server can say before the text filter (and the minute between names) comes in.
		expectEq(w.c:unfit(spec({ name = "night riders", tag = "BO" })), "name taken", "told early: name")
		expectEq(w.c:unfit(spec({ name = "Bo Crew", tag = "nr" })), "tag taken", "told early: tag")
		expectEq(w.c:unfit(spec({ name = "ab" })), "name", "told early: too short")
		expectEq(w.c:unfit(spec({ name = "Bo Crew", tag = "BO" })), nil, "free to use")
		expectEq(w.c:create(2, who("Bo"), spec({ name = "Bo Crew", tag = "BO" })), "crew4", "a free name")
		local list = w.c:browse()
		expectEq(#list, 2, "both in the browser")
		expectEq(#w.c:browse("bo"), 1, "search")
		expectEq(w.c:badge(1).tag, "NR", "badge")
	end)

	test("crews: open crews take anyone at the level; full and closed ones don't", function()
		local w = make()
		local id = w.c:create(1, who("Ann"), spec({ minLevel = 5 }))
		expectEq(select(2, w.c:ask(2, who("Bo", 3), id)), "level", "too low")
		expectEq(w.c:ask(2, who("Bo", 5), id), "joined", "joined")
		expectEq(w.c:mine(2).role, "member", "a member")
		expectEq(w.c:browse()[1].members, 2, "counted")
		for i = 3, Crews.CAP do
			expectEq(w.c:ask(i, who(`P{i}`), id), "joined", `joined {i}`)
		end
		expectEq(select(2, w.c:ask(99, who("Late"), id)), "full", "full")
		w.c:settings(1, spec({ joinMode = "closed" }))
		w.c:leave(3)
		expectEq(select(2, w.c:ask(99, who("Late"), id)), "closed", "closed")
	end)

	test("crews: requests wait for a Leader or Co-Leader", function()
		local w = make()
		local id = w.c:create(1, who("Ann"), spec({ joinMode = "request" }))
		local other = w.c:create(5, who("Eve"), spec({ name = "Eve Crew", tag = "EV", joinMode = "request" }))
		expectEq(w.c:ask(2, who("Bo"), id), "requested", "asked")
		expectEq(w.c:ask(2, who("Bo"), other), "requested", "asked another")
		expectEq(#w.c:asked(2), 2, "two out")
		w.c:ask(3, who("Cy"), id)
		w.c:ask(4, who("Di"), id)
		expectEq(select(2, w.c:respond(3, 2, true)), "rank", "only officers")
		expectEq(w.c:respond(1, 2, true), "joined", "accepted")
		expectEq(w.c:mine(2).role, "member", "in")
		expectEq(#w.c:asked(2), 0, "other requests go")
		expectEq(w.c:crew(other).requests["2"], nil, "gone from the other crew")
		expectEq(w.c:respond(1, 3, false), "declined", "declined")
		expectEq(w.c:mineId(3), nil, "not in")
		w.c:ask(6, who("Fy"), other)
		w.c:respond(5, 6, true)
		expectEq(w.c:respond(1, 4, true), "joined", "Di joins")
		expectEq(w.c:respond(1, 4, true), "gone", "answered already")
		w.c:cancel(4, id)
		for i = 1, Crews.MAX_ASKS do
			w.c:create(100 + i, who(`L{i}`), spec({ name = `Crew {i}`, tag = `C{i}`, joinMode = "request" }))
		end
		local n = 0
		for _, row in w.c:browse() do
			if row.joinMode == "request" and row.id ~= id and row.id ~= other then
				local r, why = w.c:ask(50, who("Many"), row.id)
				if r then
					n += 1
				else
					expectEq(why, "asks", "five at most")
				end
			end
		end
		expectEq(n, Crews.MAX_ASKS, "five out")
	end)

	test("crews: ranks, removing and handing over the lead", function()
		local w = make()
		local id = w.c:create(1, who("Ann"), spec())
		w.now = 1
		w.c:ask(2, who("Bo"), id)
		w.now = 2
		w.c:ask(3, who("Cy"), id)
		w.now = 3
		w.c:ask(4, who("Di"), id)
		expectEq(w.c:setRank(2, 3, "co_leader"), false, "only the Leader sets ranks")
		expectEq(w.c:setRank(1, 3, "co_leader"), true, "Cy is Co-Leader")
		expectEq(w.c:kick(3, 1), false, "nobody removes the Leader")
		expectEq(w.c:kick(2, 4), false, "Members can't remove")
		expectEq(w.c:kick(3, 4), true, "a Co-Leader removes a Member")
		expectEq(w.c:mineId(4), nil, "removed")
		expectEq(w.c:setRank(1, 2, "leader"), true, "handed over")
		expectEq(w.c:mine(1).role, "co_leader", "old Leader is Co-Leader")
		expectEq(w.c:mine(2).role, "leader", "new Leader")
		-- The Leader leaves: the longest-serving Co-Leader takes over (Ann, from the start).
		w.c:leave(2)
		expectEq(w.c:mine(1).role, "leader", "Ann leads again")
		w.c:leave(1)
		expectEq(w.c:mine(3).role, "leader", "then the last one")
		w.c:leave(3)
		expectEq(w.c:crew(id), nil, "the last one out closes it")
		expectEq(#w.c:browse(), 0, "gone from the browser")
		expectEq(w.c:create(9, who("Zed"), spec()), "crew2", "its name is free again")
	end)

	test("crews: members' numbers add up in the browser", function()
		local w = make()
		local id = w.c:create(1, who("Ann", 10, 100), spec())
		w.c:ask(2, who("Bo", 5, 50), id)
		expectEq(w.c:browse()[1].power, 150, "power")
		w.c:touch(2, who("Bo", 6, 80))
		local row = w.c:browse()[1]
		expectEq(row.power, 180, "after Bo's garage grew")
		expectEq(row.levels, 16, "levels")
		expectEq(w.c:crew(id).members["2"].level, 6, "kept")
	end)

	-- A store that can be made to stop answering, as Roblox's does when it's busy.
	local function stored()
		local w = { now = 0, n = 0, mem = {}, down = false, stuck = nil }
		local store = {}
		function store.GetAsync(_, k)
			assert(not w.down, "busy")
			return w.mem[k]
		end
		function store.UpdateAsync(_, k, fn)
			assert(not w.down and k ~= w.stuck, "busy")
			local v = fn(w.mem[k])
			if v ~= nil then
				w.mem[k] = v
			end
		end
		function store.RemoveAsync(_, k)
			assert(not w.down and k ~= w.stuck, "busy")
			w.mem[k] = nil
		end
		w.c = Crews.new({
			plain = function()
				return store
			end,
			clock = function()
				return w.now
			end,
			newId = function()
				w.n += 1
				return `crew{w.n}`
			end,
			emblems = EMBLEMS,
			colors = COLORS,
		})
		return w
	end

	test("crews: a store that doesn't answer isn't the same as having no crew", function()
		local w = stored()
		w.c:create(1, who("Ann"), spec())
		w.down = true
		local mine, why = w.c:mine(1)
		expectEq(mine, nil, "nothing read")
		expectEq(why, "try again", "and says so")
		expectEq(select(2, w.c:create(1, who("Ann"), spec({ name = "Second", tag = "SE" }))), "try again", "no second crew")
		expectEq((pcall(w.c.badge, w.c, 1)), false, "no badge remembered from a failed read")
		w.down = false
		expectEq(w.c:mine(1).role, "leader", "still their crew")
		expectEq(select(2, w.c:mine(99)), nil, "no crew: no error")
	end)

	test("crews: a claim left behind by a closed crew lets the player go", function()
		local w = stored()
		local id = w.c:create(1, who("Ann"), spec())
		w.stuck = "p:1"
		w.c:leave(1)
		expectEq(w.mem[`c:{id}`], nil, "the crew closed")
		expectEq(w.mem["p:1"], id, "the claim's last write failed")
		w.stuck = nil
		expectEq(w.c:mine(1), nil, "in no crew")
		assert(w.c:create(1, who("Ann"), spec()), "can start again")
		expectEq(w.c:mine(1).role, "leader", "in the new one")
	end)

	test("crews: the browser lists crews you can get into first, and not hundreds", function()
		local day = 86400
		local function row(id, over)
			local c = { id = id, members = 3, cap = 20, power = 100, minLevel = 1, joinMode = "open", seen = 100 * day }
			for k, v in over or {} do
				c[k] = v
			end
			return c
		end
		local rows = {
			row("closed", { joinMode = "closed", power = 9000 }),
			row("full", { members = 20, power = 8000 }),
			row("high", { minLevel = 30, power = 7000 }),
			row("ask", { joinMode = "request", power = 6000 }),
			row("quiet", { seen = 0, power = 5000 }),
			row("open"),
			row("strong", { power = 200 }),
		}
		local got = {}
		for _, c in Crews.forPlayer(rows, 5, 101 * day) do
			table.insert(got, c.id)
		end
		expectEq(table.concat(got, " "), "strong open quiet ask high full closed", "order")
		local many = {}
		for i = 1, 100 do
			table.insert(many, row(`c{i}`))
		end
		expectEq(#Crews.forPlayer(many, 5, 101 * day), Crews.SHOW, "at most SHOW")
	end)

	test("crews: a Leader's invite lets a player straight in, whoever may join", function()
		local w = make()
		local id = w.c:create(1, who("Ann"), spec({ joinMode = "closed", minLevel = 20 }))
		expectEq(select(2, w.c:invite(9, "Zed", 2)), "no crew", "needs a crew")
		expectEq(w.c:invite(1, "Ann", 2, 5), "invited", "sent")
		expectEq(select(2, w.c:invite(1, "Ann", 2, 5)), "invited", "once")
		expectEq(w.c:sent(1, id)[1], 2, "remembered as sent")
		expectEq(#w.c:sent(1, id), 1, "the second one didn't count")
		local inv = w.c:invites(2)
		expectEq(#inv, 1, "waiting")
		expectEq(inv[1].byName, "Ann", "who sent it")
		expectEq(inv[1].name, "Night Riders", "the crew")
		local r, _, by = w.c:answerInvite(2, who("Bo", 5), id, true)
		expectEq(r, "joined", "in")
		expectEq(by, 1, "whose invite")
		expectEq(w.c:mineId(2), id, "claimed")
		expectEq(#w.c:invites(2), 0, "invites cleared")
		expectEq(select(2, w.c:invite(1, "Ann", 2)), "has crew", "already in")
		expectEq(select(2, w.c:invite(2, "Bo", 3)), "invite rank", "a Member can't, unless it's open")
	end)

	test("crews: invites turned down, run out, and limits", function()
		local w = make()
		local id = w.c:create(1, who("Ann"), spec())
		w.c:invite(1, "Ann", 2)
		expectEq(w.c:answerInvite(2, who("Bo"), id, false), "declined", "no thanks")
		expectEq(#w.c:invites(2), 0, "gone")
		expectEq(select(2, w.c:answerInvite(2, who("Bo"), id, true)), "invite gone", "can't be taken later")
		expectEq(select(2, w.c:invite(1, "Ann", 2)), "declined", "nor sent again")
		w.now += Crews.INVITE_LIFE + 1
		expectEq(w.c:invite(1, "Ann", 2), "invited", "a week on it can")
		w.now += Crews.INVITE_LIFE + 1
		expectEq(select(2, w.c:answerInvite(2, who("Bo"), id, true)), "invite gone", "run out")
		for i = 1, Crews.INVITES_A_DAY do
			expectEq(w.c:invite(1, "Ann", 100 + i), "invited", "sent")
		end
		expectEq(select(2, w.c:invite(1, "Ann", 200)), "invite limit", "20 a day")
		w.now += 86401
		expectEq(w.c:invite(1, "Ann", 200), "invited", "the next day")
		-- Five crews at most wait on one player.
		for i = 1, Crews.MAX_INVITES do
			w.c:create(300 + i, who("L"), spec({ name = `Crew {i}`, tag = `C{i}` }))
			expectEq(w.c:invite(300 + i, "L", 50), "invited", "room")
		end
		expectEq(select(2, w.c:invite(1, "Ann", 50)), "invites full", "no more")
	end)

	test("crews: a Member's invite works like joining from the list", function()
		local w = make()
		local id = w.c:create(1, who("Ann"), spec({ minLevel = 8 }))
		w.c:ask(2, who("Bo"), id)
		expectEq(select(2, w.c:invite(2, "Bo", 3, 5)), "their level", "too low")
		expectEq(w.c:invite(2, "Bo", 3), "invited", "level not known")
		expectEq(select(2, w.c:answerInvite(3, who("Cy", 5), id, true)), "level", "still too low")
		expectEq(w.c:mineId(3), nil, "not claimed")
		w.c:settings(1, { emblem = "🏁", color = "#ff7043", motto = "", minLevel = 1, joinMode = "request" })
		expectEq(w.c:answerInvite(3, who("Cy", 5), id, true), "requested", "now it asks first")
		-- Someone already asking: the Leader's invite says yes.
		expectEq(w.c:invite(1, "Ann", 3), "joined", "in")
		expectEq(w.c:mineId(3), id, "claimed")
	end)

	test("crews: a full or closed-down crew's invite", function()
		local w = make()
		local id = w.c:create(1, who("Ann"), spec())
		w.c:invite(1, "Ann", 99)
		for i = 2, Crews.CAP do
			w.c:ask(i, who("D"), id)
		end
		expectEq(select(2, w.c:invite(1, "Ann", 98)), "crew full", "no room")
		expectEq(#w.c:invites(99), 0, "not shown while full")
		expectEq(select(2, w.c:answerInvite(99, who("Zed"), id, true)), "full", "full")
		expectEq(w.c:mineId(99), nil, "not claimed")
		local two = w.c:create(98, who("Two"), spec({ name = "Second", tag = "TW" }))
		w.c:invite(98, "Two", 97)
		w.c:leave(98)
		expectEq(#w.c:invites(97), 0, "the crew closed")
		expectEq(select(2, w.c:answerInvite(97, who("Q"), two, true)), "gone", "gone")
	end)

	test("crews: only drivers seen in the last 7 days are active", function()
		local w = make()
		w.now = 100 * 86400
		local id = w.c:create(1, who("Ann"), spec())
		w.c:ask(2, who("Bo"), id)
		expectEq(Crews.active(w.c:crew(id), w.now), 2, "both just joined")
		w.now += 8 * 86400
		expectEq(Crews.active(w.c:crew(id), w.now), 0, "nobody lately")
		w.c:touch(1, who("Ann"))
		expectEq(Crews.active(w.c:crew(id), w.now), 1, "Ann is back")
		local c = w.c:crew(id)
		c.members["2"].wk = "w9"
		expectEq(Crews.active(c, w.now, "w9"), 2, "seen this week, before the stamp was kept")
	end)
end
