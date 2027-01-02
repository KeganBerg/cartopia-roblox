-- Squads and showdowns as players ask for them on a server (server/TeamUp).
local TeamUp = require("../src/server/TeamUp")
local Ev = require("../src/shared/HubEvents")
local Raceway = require("../src/shared/Raceway")
local Rules = require("../src/shared/Showdown")
local Squads = require("../src/server/Squads")

return function(test)
	local function world()
		-- (A time with no Grand Prix near.)
		local now = 1800000000
		while true do
			local s = Ev.state(now)
			if s.id ~= "race" or (s.phase ~= "live" and s.from - now > 600) then
				break
			end
			now += 60
		end
		local w = { now = now, racing = {}, found = {}, toasts = {}, gridded = {}, list = {} }
		local crews = {
			A = { id = "A", name = "Alphas", tag = "AAA", emblem = "🔥", color = "#e53935", members = { ["1"] = {}, ["2"] = {} } },
			B = { id = "B", name = "Betas", tag = "BBB", emblem = "⚡", color = "#1e88e5", members = { ["11"] = {} } },
			C = { id = "C", name = "Cees", tag = "CCC", emblem = "🌊", color = "#1e88e5", members = { ["21"] = {}, ["22"] = {} } },
		}
		local function crewOf(id)
			for _, c in crews do
				if c.members[tostring(id)] then
					return c
				end
			end
			return nil
		end
		local players = { PlayerRemoving = {} }
		function players.PlayerRemoving:Connect(fn)
			w.removing = fn
		end
		function players:GetPlayers()
			return w.list
		end
		function players:GetPlayerByUserId(id)
			for _, p in w.list do
				if p.UserId == id then
					return p
				end
			end
			return nil
		end
		for _, id in { 1, 2, 11, 21, 22, 30 } do
			local p = { UserId = id, at = {} }
			function p:SetAttribute(k, v)
				self.at[k] = v
			end
			function p:GetAttribute(k)
				return self.at[k]
			end
			table.insert(w.list, p)
			w[id] = p
		end
		w.api = TeamUp.start({}, {
			pitch = 1,
			crewOf = crewOf,
			crew = function(id)
				return crews[id]
			end,
			name = function(id)
				return `D{id}`
			end,
			racing = function(p)
				return w.racing[p.UserId] == true
			end,
			grid = function(p)
				w.gridded[p.UserId] = true
				return true
			end,
			found = function(p)
				return w.found[p.UserId] == true
			end,
			toast = function(p, text)
				w.toasts[p.UserId] = text
			end,
			pay = function()
				return 0
			end,
			over = function() end,
			finished = function() end,
		}, {
			players = players,
			clock = function()
				return w.now
			end,
			encode = function(view)
				return view
			end,
			spawn = function() end, -- (Its loop is server/Showdown's and Squads' own step: their tests.)
		})
		function w.ask(id, op, arg)
			return w.api.ask(w[id], op, arg)
		end
		function w.squad(...)
			for _, id in { ... } do
				assert(w.ask(1, "squadInvite", id))
				assert(w.ask(id, "squadAnswer", { by = 1, yes = true }))
			end
		end
		return w
	end
	test("team up: a squad over the remote, and leaving the game", function()
		local w = world()
		assert(select(2, w.ask(1, "squadInvite", 99)) == "squad gone", "not here")
		w.squad(2, 30)
		assert(#w[1].at.Squad.list == 3 and #w[30].at.Squad.list == 3, "everyone sees it")
		assert(w.ask(1, "squadKick", 30) and w[30].at.Squad == nil, "taken out")
		w.removing(w[1])
		assert(w[2].at.Squad == nil, "the last one's free")
	end)
	test("team up: the leader calls, busy drivers can't", function()
		local w = world()
		w.squad(2, 30)
		w.now += Squads.EVERY + 1
		w[1].at.Heist = "bank"
		assert(select(2, w.ask(1, "squadCall", "me")) == "squad busy", "in a heist")
		w[1].at.Heist = nil
		assert(select(2, w.ask(1, "squadCall", "depths")) == "squad depths", "not found yet")
		w.found[1], w.found[2] = true, true
		assert(w.ask(1, "squadCall", "depths") and w.toasts[30] and not w.toasts[2], "told why they can't come")
		assert(select(2, w.ask(1, "squadCall", "me")) == "too soon", "not at once")
	end)
	test("team up: a showdown between two crews, rivals biggest first", function()
		local w = world()
		local r = w.api.rivals(1)
		assert(#r == 2 and r[1].id == "C" and r[1].n == 2 and r[2].id == "B" and #w.api.rivals(30) == 0, "rivals")
		w.racing[1] = true
		assert(select(2, w.ask(1, "showdownAsk", "B")) == "squad busy", "racing")
		w.racing[1] = nil
		assert(w.ask(1, "showdownAsk", "B") and w[11].at.Showdown, "asked")
		assert(w.ask(11, "showdownAnswer", true) and w.gridded[1] and w.gridded[11], "both on the grid")
		assert(w.ask(2, "showdownJoin") and w.gridded[2], "a crewmate joins")
		assert(not w.api.running(1) and w[1].at.Showdown.phase == "grid", "not yet")
		local b = Raceway.GRID_BOX
		local x, z = Raceway.toWorld((b.x0 + b.x1) / 2, (b.z0 + b.z1) / 2)
		for _, later in { 1, Rules.GRID } do
			w.now += later
			w.api.duel:step(function()
				return x, z, 0, true
			end)
		end
		assert(w.api.running(1) and w.api.running(11) and w.api.running(2) and not w.api.running(21), "off they go")
		w.removing(w[2])
		assert(not w.api.running(2), "gone")
	end)
	test("team up: nothing odd gets through", function()
		local w = world()
		for _, bad in { { "showdownAsk", 5 }, { "showdownAsk", string.rep("x", 65) }, { "squadInvite", "2" }, { "squadAnswer", true }, { "squadAnswer", {} }, { "squadKick", {} }, { "squadCall", 1 }, { "other" } } do
			local ok, why = w.ask(1, bad[1], bad[2])
			assert(not ok and why == "", bad[1])
		end
		assert(not w.ask(1, "showdownAsk", "nope"), "no such crew")
	end)
end
