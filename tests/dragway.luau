--!nocheck
-- Tests for shared/Dragway (the Cartopia Dragway's layout) and server/DragLanes (starting races
-- from its stopping boxes).

local Dragway = require("../src/shared/Dragway")
local DragLanes = require("../src/server/DragLanes")
local World = require("../src/server/World")
local TownSquare = require("../src/shared/TownSquare")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

-- A car stopped in a lane's box.
local function inBox(id, lane, extra)
	local x, z = Dragway.slot(lane)
	local c = { id = id, x = x, z = z, speed = 0, driving = true, busy = false }
	for k, v in extra or {} do
		c[k] = v
	end
	return c
end

local function ops(events, id)
	local out = {}
	for _, e in events[id] or {} do
		table.insert(out, e.op)
	end
	return table.concat(out, ",")
end

return function(test)
	test("dragway: the strip sits inside its spare cell, clear of the roads round it", function()
		local half = World.PITCH / 2
		local cx, cz = World.PITCH * 1, World.PITCH * -1
		expectEq(TownSquare.spare(1, -1), true, "cell (1, -1) is spare")
		for _, r in Dragway.rects() do
			local x0, z0 = Dragway.toWorld(r[1], r[3])
			local x1, z1 = Dragway.toWorld(r[2], r[4])
			for _, x in { x0, x1 } do
				assert(math.abs(x - cx) < half - 20, `x {x} inside the cell`)
			end
			for _, z in { z0, z1 } do
				-- (The staging lanes reach the ring road's kerb on the hub side.)
				assert(z <= Dragway.ROAD_KERB + 1 and z > cz - half + 20, `z {z} inside the cell`)
			end
		end
	end)

	test("dragway: each lane's box is its own lane, and nowhere else", function()
		for lane = 1, 2 do
			local x, z = Dragway.slot(lane)
			expectEq(Dragway.boxAt(x, z), lane, `lane {lane}'s slot`)
		end
		local x, z = Dragway.toWorld(0, -9)
		expectEq(Dragway.boxAt(x, z), nil, "the middle line")
		x, z = Dragway.toWorld(Dragway.LANE, 200)
		expectEq(Dragway.boxAt(x, z), nil, "up the strip")
		-- Lane 1 is the grandstand's side.
		assert(Dragway.GRAND.u0 > 0, "grandstand on +u")
	end)

	test("dragway: the Warp menu's Go puts you in a staging lane, driving on into lane 1's box", function()
		local Places = require("../src/shared/Places")
		local sp = Places.spot("dragway")
		assert(sp, "a spot")
		assert(math.abs(sp.dx * sp.dx + sp.dz * sp.dz - 1) < 1e-3, "a unit way")
		expectEq(Dragway.boxAt(sp.x, sp.z), nil, "not in the box yet")
		local found = false
		for d = 0, 150, 5 do
			if Dragway.boxAt(sp.x + sp.dx * d, sp.z + sp.dz * d) == 1 then
				found = true
				break
			end
		end
		assert(found, "straight on into lane 1's box")
		local at = Places.at(sp.x, sp.z)
		assert(at and at.id == "dragway", `the spot is in {at and at.id or "nowhere"}`)
		local mid = Places.at(Dragway.toWorld(0, 500))
		assert(mid and mid.id == "dragway", "half way up the strip is the dragway")
	end)

	test("draglanes: a lone car waits, then gets its solo run, once", function()
		local d = DragLanes.new()
		local duel = function()
			error("no duel alone")
		end
		local ev = d:step({ inBox(1, 1) }, 0, duel)
		expectEq(ops(ev, 1), "", "settling")
		ev = d:step({ inBox(1, 1) }, DragLanes.SETTLE + 0.01, duel)
		expectEq(ops(ev, 1), "wait", "counting down")
		expectEq(ev[1][1].left, DragLanes.SOLO_WAIT, "from the full wait")
		ev = d:step({ inBox(1, 1) }, DragLanes.SETTLE + DragLanes.SOLO_WAIT + 0.01, duel)
		expectEq(ops(ev, 1), "solo", "solo run")
		expectEq(ev[1][1].lane, 1, "in its lane")
		ev = d:step({ inBox(1, 1) }, DragLanes.SETTLE + DragLanes.SOLO_WAIT + 1, duel)
		expectEq(ops(ev, 1), "used", "still sitting there: drive out first")
		ev = d:step({ inBox(1, 1) }, 30, duel)
		expectEq(ops(ev, 1), "", "said once")
		-- Out of the box and back in: ready again.
		ev = d:step({ inBox(1, 1, { x = 0, z = 0 }) }, 31, duel)
		expectEq(ops(ev, 1), "clear", "left")
		d:step({ inBox(1, 1) }, 32, duel)
		ev = d:step({ inBox(1, 1) }, 32 + DragLanes.SETTLE + 0.01, duel)
		expectEq(ops(ev, 1), "wait", "a fresh wait")
	end)

	test("draglanes: two cars side by side race each other", function()
		local d = DragLanes.new()
		local started = nil
		local duel = function(a, b, lanes)
			started = { a = a, b = b, lanes = lanes }
			return true
		end
		d:step({ inBox(1, 1), inBox(2, 2) }, 0, duel)
		local ev = d:step({ inBox(1, 1), inBox(2, 2) }, DragLanes.SETTLE + 0.01, duel)
		assert(started, "a live race started")
		expectEq(started.lanes[1], 1, "player 1 in lane 1")
		expectEq(started.lanes[2], 2, "player 2 in lane 2")
		expectEq(ops(ev, 1), "duel", "told")
		expectEq(ops(ev, 2), "duel", "both told")
	end)

	test("draglanes: rolling, walking or racing cars don't count", function()
		local d = DragLanes.new()
		local duel = function()
			return true
		end
		for t = 0, 20 do
			local ev = d:step({ inBox(1, 1, { speed = 20 }), inBox(2, 2, { driving = false }), inBox(3, 1, { busy = true }) }, t, duel)
			expectEq(ops(ev, 1) .. ops(ev, 2) .. ops(ev, 3), "", `nothing at {t}`)
		end
	end)

	test("draglanes: a second car joining a lone one's wait makes it a race", function()
		local d = DragLanes.new()
		local started = false
		local duel = function()
			started = true
			return true
		end
		d:step({ inBox(1, 2) }, 0, duel)
		d:step({ inBox(1, 2) }, 2, duel)
		d:step({ inBox(1, 2), inBox(2, 1) }, 3, duel)
		local ev = d:step({ inBox(1, 2), inBox(2, 1) }, 3 + DragLanes.SETTLE + 0.01, duel)
		assert(started, "raced")
		expectEq(ops(ev, 1), "duel", "no solo run")
	end)
end
