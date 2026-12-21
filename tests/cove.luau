--!nocheck
-- Shipwreck Cove (shared/Cove, CoveWreck, CoveGrotto): a full scripted playthrough over the pieces
-- the player really stands on (Kegan, 2026-12-18: "built fully no bugs, polished thoroughly, and
-- audited"). Every hop of the three courses reachable from the one before with a real avatar's jump;
-- every walk between them (aboard, along the deck, into the cabin, through the grotto, the vault)
-- has ground under it and nothing in the way; the items, the doors and the quest in order; the
-- grotto deep under the ground and the cove off the roads and out of the rim's rock.

local TRACE = false
local Cove = require("../src/shared/Cove")
local Wreck = require("../src/shared/CoveWreck")
local Grotto = require("../src/shared/CoveGrotto")
local Landscape = require("../src/shared/Landscape")
local Quests = require("../src/shared/SideQuests")
local Prefs = require("../src/server/Prefs")

-- A real avatar: JumpPower 50, gravity 196.2, WalkSpeed 16 (as tests/icecaverun.luau).
local V, G, WALK = 50, 196.2, 16
local function reach(rise)
	local d = V * V - 2 * G * rise
	if d < 0 then
		return -1
	end
	return WALK * (V + math.sqrt(d)) / G
end
local MAX_RISE = 5.2 -- (the jump's top is ~6.37: room for the legs)

-- ---- Pieces as boxes ------------------------------------------------------------------------------

local function boxes(list, skipTags)
	local out = {}
	for _, p in list do
		if p.solid and not (p.tag and skipTags and skipTags[p.tag]) then
			local r = p.r
			-- Columns of the rotation: the part's right, up and back.
			table.insert(out, {
				p = p,
				c = { p.x, p.y, p.z },
				ax = { { r[1], r[4], r[7] }, { r[2], r[5], r[8] }, { r[3], r[6], r[9] } },
				h = { p.w / 2, p.h / 2, p.d / 2 },
			})
		end
	end
	return out
end

-- Where a ray from (x, y, z) straight down first meets a box (its height), or nil.
local function hitDown(b, x, y, z)
	local o = { x - b.c[1], y - b.c[2], z - b.c[3] }
	local tmin, tmax = 0, 400
	for i = 1, 3 do
		local a = b.ax[i]
		local e = o[1] * a[1] + o[2] * a[2] + o[3] * a[3]
		local f = -a[2] -- (the ray's direction is (0, -1, 0))
		if math.abs(f) < 1e-9 then
			if math.abs(e) > b.h[i] then
				return nil
			end
		else
			local t1, t2 = (-e - b.h[i]) / f, (-e + b.h[i]) / f
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
			if tmin > tmax then
				return nil
			end
		end
	end
	return y - tmin
end

local function inside(b, x, y, z, pad)
	local o = { x - b.c[1], y - b.c[2], z - b.c[3] }
	for i = 1, 3 do
		local a = b.ax[i]
		if math.abs(o[1] * a[1] + o[2] * a[2] + o[3] * a[3]) > b.h[i] + (pad or 0) then
			return false
		end
	end
	return true
end

local function world(skipTags)
	local list = {}
	for _, p in Wreck.pieces() do
		table.insert(list, p)
	end
	for _, p in Grotto.pieces() do
		table.insert(list, p)
	end
	return boxes(list, skipTags), list
end

-- The ground under (x, z) from height y down (the pieces, then the land), and what's there.
local function groundAt(bs, x, y, z, noLand)
	local best, what = -math.huge, nil
	for _, b in bs do
		local h = hitDown(b, x, y, z)
		if h and h > best then
			best, what = h, b.p
		end
	end
	if not noLand then
		local land = Landscape.sample(x, z).h
		if land <= y and land > best then
			best, what = land, nil
		end
	end
	return best, what
end

-- Whether a standing avatar (feet at y) at (x, z) is inside something solid.
local function blocked(bs, x, y, z)
	for _, b in bs do
		for _, up in { 1.8, 3, 4.4 } do
			if inside(b, x, y + up, z, 0.5) then
				return b.p
			end
		end
	end
	return nil
end

-- Walks from a to b (feet at a.y), a stud at a time: ground under each step no more than `step` up
-- from the last (stairs, a deck's slope), never blocked. Returns the feet's height at b.
local function walk(bs, name, a, b, opts)
	opts = opts or {}
	local step = opts.step or 1.6
	local dx, dz = b.x - a.x, b.z - a.z
	local len = math.sqrt(dx * dx + dz * dz)
	local n = math.max(1, math.ceil(len))
	local y = a.y
	for i = 0, n do
		local t = i / n
		local x, z = a.x + dx * t, a.z + dz * t
		local g, what = groundAt(bs, x, y + step + 0.05, z, opts.noLand)
		assert(g > -math.huge, `{name}: nothing under {x},{z}`)
		if TRACE then print(name, i, x, g, z, what and what.n) end
		assert(g > y - (opts.drop or 40), `{name}: a drop of {y - g} at step {i}`)
		if opts.noLand then
			assert(what, `{name}: only land under {x},{z}`)
		end
		local hit = blocked(bs, x, g, z)
		assert(not hit, `{name}: walked into {hit and hit.n} at {math.floor(x)},{math.floor(g)},{math.floor(z)} (step {i}/{n})`)
		y = g
	end
	return y
end

-- A hop's own solid top: something solid whose top is at the hop's top over its middle.
local function topAt(bs, h)
	local g, what = groundAt(bs, h.x, h.y + 0.05, h.z, true)
	return math.abs(g - h.y) < 0.15, what
end

-- The closest the edges of two hops come (flat), as scratch hopcheck.
local function corners(h)
	local pts = {}
	if h.round then
		for k = 0, 47 do
			local a = k / 48 * 2 * math.pi
			table.insert(pts, { h.x + math.cos(a) * h.w / 2, h.z + math.sin(a) * h.w / 2 })
		end
		return pts
	end
	local c, s = math.cos(h.yaw), math.sin(h.yaw)
	for i = 0, 24 do
		for _, e in { { i / 24 - 0.5, -0.5 }, { i / 24 - 0.5, 0.5 }, { -0.5, i / 24 - 0.5 }, { 0.5, i / 24 - 0.5 } } do
			local lx, lz = e[1] * h.w, e[2] * h.d
			table.insert(pts, { h.x + lx * c + lz * s, h.z - lx * s + lz * c })
		end
	end
	return pts
end
local function within(h, x, z)
	if h.round then
		return (x - h.x) ^ 2 + (z - h.z) ^ 2 < (h.w / 2) ^ 2
	end
	local c, s = math.cos(h.yaw), math.sin(h.yaw)
	local dx, dz = x - h.x, z - h.z
	return math.abs(dx * c - dz * s) < h.w / 2 and math.abs(dx * s + dz * c) < h.d / 2
end
local function gap(a, b)
	local pa, pb = corners(a), corners(b)
	for _, p in pa do
		if within(b, p[1], p[2]) then
			return 0
		end
	end
	for _, p in pb do
		if within(a, p[1], p[2]) then
			return 0
		end
	end
	local best = math.huge
	for _, p in pa do
		for _, q in pb do
			best = math.min(best, math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2))
		end
	end
	return best
end

local function feet(p)
	return { x = p.x, y = p.y, z = p.z }
end

return function(test)
	local bs, all = world({ door = true, vaultdoor = true })

	test("cove: every hop of the three courses can be reached from the one before", function()
		for _, name in { "rig", "hold", "grotto" } do
			local list = Cove.course(name)
			assert(#list >= 14, `{name}: only {#list} hops`)
			local checks = 0
			for i = 2, #list do
				local a, b = list[i - 1], list[i]
				local g = gap(a, b)
				if a.kind == "ladder" or b.kind == "ladder" then
					-- A ladder: its foot by the hop before, its top by the hop after.
					local rise = if b.kind == "ladder" then (b.bottom or 0) - a.y else b.y - a.y
					assert(math.abs(rise) < 1.6 and g < 4, `{name} {i}: ladder rise {rise}, gap {g}`)
				else
					local rise = b.y - a.y
					assert(rise <= MAX_RISE, `{name} {i}: {rise} up`)
					assert(g <= reach(math.max(rise, 0)) - 1.5, `{name} {i}: {g} across (reach {reach(math.max(rise, 0))})`)
					assert(g >= 0.6 or a.kind == "cross" or a.kind == "check" or b.kind == "finish" or a.kind == "top", `{name} {i}: hops touch ({g})`)
				end
				if b.kind == "check" then
					checks += 1
				end
			end
			assert(list[1].kind == "start" and list[#list].kind == "finish", `{name}: start and finish`)
			assert(checks >= 1, `{name}: no checkpoint`)
		end
	end)

	test("cove: every hop stands on a solid top at its height, nothing to bump your head on", function()
		local open = boxes(all, nil)
		for _, name in { "rig", "hold", "grotto" } do
			for i, h in Cove.course(name) do
				if h.kind == "ladder" then
					local truss = false
					for _, p in all do
						if p.s == "Truss" and p.solid and math.abs(p.x - h.x) < 0.5 and math.abs(p.z - h.z) < 0.5 then
							truss = true
						end
					end
					assert(truss, `{name} {i}: no ladder to climb`)
				else
					local ok, what = topAt(bs, h)
					assert(ok, `{name} {i} ({h.look}): top isn't at {h.y} ({what and what.n})`)
					-- Head room: somewhere on it (its middle, or round a mast through it) with nothing
					-- solid in the 5.5 studs over it.
					local free = false
					for k = 0, 8 do
						local px, pz = h.x, h.z
						if k > 0 then
							local a = k / 8 * math.pi * 2
							px, pz = h.x + math.cos(a) * h.w * 0.3, h.z + math.sin(a) * h.d * 0.3
						end
						local clear = true
						for _, up in { 1.5, 3, 4.5, 5.5 } do
							for _, b in open do
								if inside(b, px, h.y + up, pz, 0) then
									clear = false
								end
							end
						end
						free = free or clear
					end
					assert(free, `{name} {i} ({h.look}): no head room on it`)
				end
			end
		end
	end)

	test("cove: a falls into the water goes back to the course, never into a wall", function()
		for _, name in { "hold", "grotto", "rig" } do
			local list = Cove.course(name)
			for i, h in list do
				if h.kind == "start" or h.kind == "check" then
					local to = Cove.backTo(name, i)
					assert(math.abs(to.x - (h.backX or h.x)) < 0.01 and math.abs(to.z - (h.backZ or h.z)) < 0.01 and math.abs(to.y - (h.y + 3)) < 0.01, `{name}: back to {i}`)
					local g = groundAt(bs, to.x, h.y + 0.05, to.z, true)
					assert(math.abs(g - h.y) < 0.15, `{name}: no floor under the way back to {i} ({g} vs {h.y})`)
					local bp = blocked(bs, to.x, h.y, to.z)
					assert(not bp, `{name}: comes back inside something at {i} ({bp and (bp.n or bp.name)} at {bp and bp.x},{bp and bp.y},{bp and bp.z} size {bp and bp.w},{bp and bp.h},{bp and bp.d})`)
				end
			end
		end
		-- In the hold's water and the grotto's pool: caught. On the hops: not.
		local h = Cove.HOLD[3]
		assert(Cove.fallAt(h.x, Cove.HOLD_WATER + 2.8, h.z + 0.01) == "hold", "the hold's water")
		for _, hop in Cove.HOLD do
			assert(Cove.fallAt(hop.x, hop.y + 3, hop.z) == nil, "a hold hop counts as a fall")
		end
		for _, hop in Cove.GROTTO_HOPS do
			assert(Cove.fallAt(hop.x, hop.y + 3, hop.z) == nil, "a grotto hop counts as a fall")
		end
		local g = Cove.GROTTO_HOPS[6]
		assert(Cove.fallAt(g.x, Cove.POOL_Y + 2.5, g.z) == "grotto", "the grotto's pool")
		-- Off the upper rigging, once its checkpoint (the main top) is reached: caught on the deck
		-- under it; standing on any hop from the main top up isn't a fall; before it, nothing.
		local ci
		for i, h in Cove.RIG do
			if h.kind == "check" then
				ci = i
			end
		end
		local c = Cove.RIG[ci]
		assert(Cove.rigFell(c.x + 3, Cove.BOARD_DECK.y, c.z, ci), "a fall from the main top to the deck")
		assert(not Cove.rigFell(c.x + 3, Cove.BOARD_DECK.y, c.z, nil), "a fall before the main top")
		for i = ci, #Cove.RIG do
			local h = Cove.RIG[i]
			if h.kind ~= "ladder" then
				assert(not Cove.rigFell(h.x, h.y, h.z, ci), `standing on rig hop {i} counts as a fall`)
			end
		end
	end)

	test("cove: the tide floods the low way at high water, never a checkpoint or the start", function()
		local T = Cove.TIDE
		assert(Cove.tide(0) == 0 and Cove.tide(T.low + T.turn + 1) == 1, "low then high")
		local lowS, highS = 0, 0
		for i = 0, T.period * 4 - 1 do
			local k = Cove.tide(i * 0.25)
			assert(k >= 0 and k <= 1)
			if k == 0 then
				lowS += 0.25
			elseif k == 1 then
				highS += 0.25
			end
		end
		assert(lowS >= 40 and highS >= 40, `low {lowS} s, high {highS} s`)
		local high = T.low + T.turn + 5
		for _, name in { "hold", "grotto" } do
			local drowned = 0
			for i, h in Cove.course(name) do
				local wet = Cove.fallAt(h.x, h.y + 3, h.z, high) ~= nil
				assert(Cove.fallAt(h.x, h.y + 3, h.z, 0) == nil, `{name} {i}: wet at low tide`)
				if h.kind == "start" or h.kind == "check" or h.kind == "finish" then
					assert(not wet, `{name} {i} ({h.kind}) floods at high tide`)
				elseif wet then
					drowned += 1
				end
			end
			assert(drowned >= 3, `{name}: only {drowned} hops flood at high tide`)
		end
	end)

	test("cove: the doubloons go in the vault in the log's order; a wrong one drops them all out", function()
		local s = Cove.fresh()
		for _, id in Cove.IDS do
			s.have[id] = true
		end
		local v = Cove.VAULT_DOOR
		assert(Cove.place(s, "d2", v.x + 40, v.y, v.z) == "far")
		assert(Cove.place(s, Cove.ORDER[1], v.x, v.y, v.z) == "set")
		assert(Cove.place(s, Cove.ORDER[3], v.x, v.y, v.z) == "wrong" and #s.set == 0, "out of order kept")
		assert(Cove.place(s, Cove.ORDER[1], v.x, v.y, v.z) == "set")
		assert(Cove.place(s, Cove.ORDER[2], v.x, v.y, v.z) == "set")
		local back = Cove.decode(Cove.encode(s))
		assert(#back.set == 2 and back.set[2] == Cove.ORDER[2], "set slots not kept")
		assert(Prefs.cleanCove(Cove.encode(s)) == Cove.encode(s), "Prefs won't keep the slots")
		assert(Cove.place(s, Cove.ORDER[3], v.x, v.y, v.z) == "open" and s.open)
		assert(Cove.place(s, Cove.ORDER[3], v.x, v.y, v.z) == "done")
		local none = Cove.fresh()
		assert(Cove.place(none, "d1", v.x, v.y, v.z) == "none", "set without holding it")
		-- Each doubloon has its own mark, and the log hints at the order.
		local marks = {}
		for _, id in Cove.COINS do
			local f = Cove.ITEMS[id].face
			assert(f and not marks[f], id)
			marks[f] = true
		end
		assert(string.find(Cove.LOG, "showed us the way") and string.find(Cove.LOG, "lit us home"), "log")
		assert(Cove.ORDER[1] == "d2" and Cove.ITEMS.d2.name == "Star Doubloon", "the star shows the way")
	end)

	test("cove: every ladder's truss has one face you can climb out at the top (nothing over you)", function()
		-- A climber hangs ~1 to 3 studs off a truss face: a solid piece over that column stops
		-- their head (Kegan's mainmast ladder, 2026-12-18). Some face must be clear from the
		-- ladder's foot + 3 up to just under its top.
		local open = boxes(all, nil)
		for _, p in all do
			if p.s == "Truss" and p.solid then
				local y0, y1 = p.y - p.h / 2, p.y + p.h / 2
				local ok = false
				-- (Its faces: its own right and back, either way.)
				local r = p.r
				for _, dir in { { r[1], r[7] }, { -r[1], -r[7] }, { r[3], r[9] }, { -r[3], -r[9] } } do
					local clear = true
					for _, out in { 1.5, 2.2, 3 } do
						for _, lat in { -0.6, 0, 0.6 } do
							local x, z = p.x + dir[1] * out - dir[2] * lat, p.z + dir[2] * out + dir[1] * lat
							local y = y0 + 3
							while y < y1 - 0.1 do
								for _, b in open do
									if b.p.s ~= "Truss" and inside(b, x, y, z, 0) then
										clear = false
									end
								end
								y += 0.5
							end
						end
					end
					ok = ok or clear
				end
				assert(ok, `the {p.n} at {math.floor(p.x)}, {math.floor(p.y)}, {math.floor(p.z)} has a solid piece over every face`)
			end
		end
	end)

	test("cove: aboard, along the deck and up into the rigging and the hold", function()
		-- Up the boarding net from the sand, across the plank to the deck.
		local b = Cove.BOARD
		local sand = Landscape.sample(b.x, b.z).h
		assert(b.bottom <= sand + 0.5, "the net doesn't reach the sand")
		local deck = walk(bs, "plank", { x = b.x, y = b.y, z = b.z }, Cove.BOARD_DECK, { noLand = true })
		-- To the rigging's start on the forecastle, and to the hold's start at her broken end.
		-- (Up the forecastle's port steps.)
		local fs = Cove.FORECASTLE.s0
		local sb = -(Cove.beam(fs) * Cove.section(1) - 0.4 - 2)
		local sx, sy, sz = Cove.world("bow", fs - 6, Cove.depth(fs - 6), sb)
		local tx, ty, tz = Cove.world("bow", fs + 1.2, Cove.depth(fs) + Cove.FORECASTLE.rise, sb)
		local y0 = walk(bs, "to the steps", { x = Cove.BOARD_DECK.x, y = deck, z = Cove.BOARD_DECK.z }, { x = sx, y = sy, z = sz }, { noLand = true, drop = 3 })
		local y1 = walk(bs, "up the steps", { x = sx, y = y0, z = sz }, { x = tx, y = ty, z = tz }, { noLand = true, step = 1.4 })
		assert(math.abs(y1 - ty) < 0.6, `up the forecastle's steps to {y1}, not {ty}`)
		walk(bs, "to the rigging", { x = tx, y = y1, z = tz }, feet(Cove.RIG[1]), { noLand = true })
		-- (Round the main hatch's coaming, along her port side.)
		local px, py, pz = Cove.world("bow", 68, Cove.depth(68), -5)
		local y = walk(bs, "aft along the deck", { x = Cove.BOARD_DECK.x, y = deck, z = Cove.BOARD_DECK.z }, { x = px, y = py, z = pz }, { noLand = true, drop = 3 })
		local hx, hy, hz = Cove.world("bow", Cove.BREAK_BOW + 3.5, Cove.depth(Cove.BREAK_BOW + 3.5), -3.5)
		walk(bs, "to the hold", { x = px, y = y, z = pz }, { x = hx, y = hy, z = hz }, { noLand = true, drop = 3 })
	end)

	test("cove: from the hold's shelf to the cabin's desk (the door open), but not while it's locked", function()
		local last = Cove.HOLD[#Cove.HOLD]
		local land = Cove.LANDING()
		-- (Over the rail's gap, port side.)
		-- (At the landing's own height: the stern half lists, so w shifts with height.)
		local ly = Cove.depth((Cove.QUARTER.s1 + 16) / 2)
		local ax, _, az = Cove.world("stern", Cove.BREAK_STERN - 25 + 1.9 / Cove.SIZE, ly, -4.2)
		local bx, _, bz = Cove.world("stern", (Cove.QUARTER.s1 + 16) / 2, ly, -4.2)
		local y = walk(bs, "shelf to landing", { x = ax, y = last.y, z = az }, { x = bx, y = last.y, z = bz }, { noLand = true })
		y = walk(bs, "across the landing", { x = bx, y = y, z = bz }, { x = land.x, y = y, z = land.z }, { noLand = true })
		local d2 = Cove.SPOTS.d2
		-- (Up to just in front of the desk.)
		local door = Cove.DOOR
		y = walk(bs, "landing to the door", { x = land.x, y = y, z = land.z }, { x = door.x, y = y, z = door.z }, { noLand = true })
		local dx, dz = d2.x - door.x, d2.z - door.z
		local l = math.sqrt(dx * dx + dz * dz)
		walk(bs, "into the cabin", { x = door.x, y = y, z = door.z }, { x = d2.x - dx / l * 2.5, y = y, z = d2.z - dz / l * 2.5 }, { noLand = true })
		-- Locked: the door's in the way.
		local shut = boxes(all, { vaultdoor = true })
		local ok = pcall(walk, shut, "locked", { x = land.x, y = land.y, z = land.z }, { x = d2.x - dx / l * 2.5, y = y, z = d2.z - dz / l * 2.5 }, { noLand = true })
		assert(not ok, "walked through the locked cabin door")
	end)

	test("cove: through the grotto: the Landing, the course, the Lantern Ledge, the vault and back", function()
		local a = Cove.ARRIVE
		local y = walk(bs, "arrive to the start", { x = a.x, y = a.y - 3, z = a.z }, feet(Cove.GROTTO_HOPS[1]), { noLand = true })
		walk(bs, "arrive to the way out", { x = a.x, y = a.y - 3, z = a.z }, { x = Cove.EXIT.x, y = a.y - 3, z = Cove.EXIT.z }, { noLand = true })
		local fin = Cove.GROTTO_HOPS[#Cove.GROTTO_HOPS]
		y = walk(bs, "finish to the ledge", feet(fin), Cove.LEDGE, { noLand = true })
		-- Off the ledge's front, down to the Cavern's floor, and to the vault's door.
		local v = Cove.VAULT_DOOR
		local r = Cove.ROOMS.cavern
		local cx, cy, cz = Cove.gw(r.x - 6, 0, r.z + 4)
		local floor = walk(bs, "ledge to the floor", { x = Cove.LEDGE.x, y = y, z = Cove.LEDGE.z + 3 }, { x = cx, y = cy, z = cz }, { noLand = true })
		assert(math.abs(floor - cy) < 0.6, `the Cavern's floor at {floor}`)
		walk(bs, "to the vault's door", { x = cx, y = floor, z = cz }, v, { noLand = true })
		-- The door shut: no way past. Open: in to the chest.
		local shut = boxes(all, { door = true })
		assert(not pcall(walk, shut, "shut vault", v, Cove.CHEST, { noLand = true }), "walked through the vault's door")
		local c = Cove.CHEST
		walk(bs, "into the vault", v, { x = c.x, y = c.y, z = c.z + 3 }, { noLand = true })
		-- The way back: the steps up to the back tunnel, along it, and the drop into the Landing.
		local sx, sy, sz = Cove.gw(r.x, 0, r.z + 2)
		local t = Cove.TUNNELS
		local top = walk(bs, "up the steps", { x = sx, y = sy, z = sz }, { x = sx, y = sy + 10, z = Cove.GROTTO.z + 18 }, { noLand = true })
		assert(top > sy + 9, `the steps reach {top - sy}`)
		local p = { x = Cove.GROTTO.x + t[4].x1, y = top, z = Cove.GROTTO.z + t[4].z1 }
		top = walk(bs, "back tunnel down", { x = sx, y = top, z = Cove.GROTTO.z + 18 }, p, { noLand = true })
		local q = { x = Cove.GROTTO.x + t[5].x1, y = top, z = Cove.GROTTO.z + t[5].z1 }
		top = walk(bs, "back tunnel along", p, q, { noLand = true })
		local land = Cove.ROOMS.landing
		local lx, ly, lz = Cove.gw(land.x, 0, land.z + 6)
		local down = walk(bs, "back tunnel out", q, { x = lx, y = ly, z = lz }, { noLand = true, drop = 12 })
		assert(math.abs(down - ly) < 0.6, `back on the Landing's floor ({down})`)
		-- ...and no climbing back up it from the Landing (more than a jump).
		assert(top - ly > 7, "the back tunnel's drop can be jumped back up")
	end)

	test("cove: the items, the doors and the vault in order; the quest with them", function()
		local s = Cove.fresh()
		local function at(id)
			local p = Cove.SPOTS[id]
			return p.x, p.y, p.z
		end
		-- Too far: no.
		local kx, ky, kz = at("key")
		assert(Cove.take(s, "key", kx + 40, ky, kz) == "far")
		-- The cabin's doubloon needs the key first.
		assert(Cove.take(s, "d2", at("d2")) == "locked")
		assert(Cove.take(s, "key", at("key")) == "took")
		assert(Cove.take(s, "key", at("key")) == "have")
		assert(Cove.take(s, "d1", at("d1")) == "took")
		assert(Cove.take(s, "d2", at("d2")) == "took")
		local v = Cove.VAULT_DOOR
		assert(Cove.unlock(s, v.x, v.y, v.z) == "need", "opened with two doubloons")
		assert(Cove.take(s, "d3", at("d3")) == "took")
		assert(Cove.unlock(s, v.x + 40, v.y, v.z) == "far")
		assert(Cove.unlock(s, v.x, v.y, v.z) == "open")
		assert(Cove.unlock(s, v.x, v.y, v.z) == "done")
		-- Kept as text and back (and server/Prefs keeps that text).
		local text = Cove.encode(s)
		assert(Prefs.cleanCove(text) == text, `Prefs won't keep {text}`)
		local back = Cove.decode(text)
		assert(back.open and back.have.key and Cove.coins(back) == 3)
		assert(Prefs.cleanCove("have=key;open=0") and not Prefs.cleanCove("have=key;open=2"))
		-- Every item sits on something solid (or on the chest/barrel it's drawn on).
		for _, id in Cove.IDS do
			local p = Cove.SPOTS[id]
			local g = groundAt(bs, p.x, p.y + 3, p.z, true)
			assert(math.abs(g - p.y) < 4, `{id}: nothing under it ({p.y - g})`)
		end
		-- The quest: its steps where the items are, each band round where you'd stand.
		local q = Quests.byId.cove
		assert(q and q.secret and q.title == "Cove Raider", "no cove quest")
		assert(q.prize.car == "tidebreaker" and q.prize.aura == "tidecaller" and q.prize.coins == 250000 and q.prize.gems == 2500)
		for i, st in q.steps do
			if st.band then
				local stand = st.y + 3
				assert(stand >= st.band[1] and stand <= st.band[2], `step {i}: standing there isn't in its band`)
			end
		end
		assert(q.steps[#q.steps].needs == "CoveVault" and q.steps[2].needs == "CoveKey")
	end)

	test("cove: the grotto deep under the ground, every piece in its box; the cove off roads and rock", function()
		local B = Cove.BOX
		for x = B.x0, B.x1, 10 do
			for z = B.z0, B.z1, 10 do
				assert(Landscape.sample(x, z).h > B.y1 + 14, `the ground over the grotto at {x},{z} is too low`)
			end
		end
		for _, p in Grotto.pieces() do
			-- (Its box's reach along each world axis, turned as it is.)
			local r, h = p.r, { p.w / 2, p.h / 2, p.d / 2 }
			local ex = math.abs(r[1]) * h[1] + math.abs(r[2]) * h[2] + math.abs(r[3]) * h[3]
			local ey = math.abs(r[4]) * h[1] + math.abs(r[5]) * h[2] + math.abs(r[6]) * h[3]
			local ez = math.abs(r[7]) * h[1] + math.abs(r[8]) * h[2] + math.abs(r[9]) * h[3]
			assert(p.x - ex > B.x0 - 1 and p.x + ex < B.x1 + 1 and p.y - ey > B.y0 - 1 and p.y + ey < B.y1 + 1 and p.z - ez > B.z0 - 1 and p.z + ez < B.z1 + 1, `{p.n} sticks out of the grotto's box`)
		end
		for _, p in Wreck.pieces() do
			local d = Landscape.road(p.x, p.z)
			assert(d > 14, `{p.n} at {math.floor(p.x)},{math.floor(p.z)} is on a road`)
			if Landscape.inRock then
				assert(not Landscape.inRock(p.x, p.z, 0), `{p.n} in the rim's rock`)
			end
		end
	end)
end
