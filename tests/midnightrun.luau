--!nocheck
-- Tests for the Midnight Run (shared/MidnightRun, the "midnight" secret in shared/SideQuests): its
-- spots are where the story says, its things stand clear of the road and the tunnel, and its pars
-- are a real challenge (Kegan, 2026-12-21): a quick car boosting all the way makes them, a starter
-- car can't.

local Quests = require("../src/shared/SideQuests")
local M = require("../src/shared/MidnightRun")
local OldRoad = require("../src/shared/OldRoad")
local Landscape = require("../src/shared/Landscape")
local CarFeel = require("../src/shared/CarFeel")
local QuestProps = require("../src/shared/QuestProps")

-- Seconds a car of this PI takes to go dist studs, flat out with boost held (from speed v0).
local function run(pi: number, dist: number, v0: number): (number, number)
	local tune = CarFeel.tune(pi)
	local s = { speed = v0, steer = 0, turn = 0 }
	local x, t = 0, 0
	while x < dist and t < 60 do
		s = CarFeel.step(s, 1 / 60, 1, 0, true, tune)
		x += s.speed / 60
		t += 1 / 60
	end
	return t, s.speed
end

-- How far along the road a spot is (the nearest of its points).
local function sOf(x: number, z: number): number
	local best, at = math.huge, 0
	for s = 0, OldRoad.length(), 2 do
		local r = OldRoad.roadAt(s)
		local d = (r[1] - x) ^ 2 + (r[2] - z) ^ 2
		if d < best then
			best, at = d, s
		end
	end
	return at
end

return function(test)
	test("midnight run: the quest, its timed legs and its prize", function()
		local q = Quests.byId.midnight
		assert(q and q.secret and #q.steps == 8, "quest")
		assert(q.title == "Night Driver", "title")
		local p = q.prize
		assert(p.car == "nightrunner" and p.aura == "taillights" and p.coins == 150000 and p.gems == 1500, "prize")
		assert(q.steps[7].timed == M.GATE_PAR and q.steps[8].timed == M.FINISH_PAR, "pars")
		assert(q.steps[7].late and q.steps[8].late, "late notes")
		for i = 1, 6 do
			assert(not q.steps[i].timed, `step {i} timed`)
		end
		-- (The board twice: the start of it, and lit once the fuses are back.)
		assert(q.steps[1].x == q.steps[5].x and q.steps[1].z == q.steps[5].z, "board")
	end)

	test("midnight run: the spots", function()
		local sp = M.spots()
		local T = Landscape.TUNNEL
		-- The fuse box is in the tunnel, on its walkway, and only counts from in there.
		local f = sp[2]
		local s, c = Landscape.tunnelFrame(f.x, f.z)
		assert(s > 30 and s < T.len - 30 and c > T.ROAD and c < T.HALF, `fuse box spot at {s}, {c}`)
		assert(Landscape.inTunnel(f.x, f.y + 2, f.z), "fuse box spot not in the tunnel")
		assert(f.band and f.band[2] < Landscape.sample(f.x, f.z).h - 50, "fuse box reached from the mountain")
		-- The others are on the ground (or the road), out of the tunnel, well inside the world.
		for i, p in sp do
			if i ~= 2 then
				assert(not Landscape.inTunnel(p.x, p.y + 2, p.z), `{i} in the tunnel`)
				local g = Landscape.sample(p.x, p.z).h
				assert(math.abs(g - p.y) < 3, `{i}: {p.y} vs ground {g}`)
				assert(math.max(math.abs(p.x), math.abs(p.z)) < Landscape.REACH - 100, `{i} past the world`)
			end
		end
		-- In the story's order along the road: truck on the city side, board short of the portal,
		-- the lamp past the east end; start, gate, finish one after another.
		local sW, sE = OldRoad.portalsAlong()
		local sTruck, sBoard, sLamp = sOf(sp[3].x, sp[3].z), sOf(sp[1].x, sp[1].z), sOf(sp[4].x, sp[4].z)
		assert(sTruck < sBoard and sBoard < sW and sLamp > sE, "story order")
		local s6, s7, s8 = sOf(sp[6].x, sp[6].z), sOf(sp[7].x, sp[7].z), sOf(sp[8].x, sp[8].z)
		assert(s6 < s7 and s7 < sW and s8 > sE + 500, "run order")
	end)

	test("midnight run: the pars need a quick car driven well", function()
		local sp = M.spots()
		local d1 = sOf(sp[7].x, sp[7].z) - sOf(sp[6].x, sp[6].z) - M.REACH
		local d2 = sOf(sp[8].x, sp[8].z) - sOf(sp[7].x, sp[7].z)
		-- A starter car can't, even with a flying start.
		local top30 = CarFeel.tune(30).top * CarFeel.BOOST
		assert(run(30, d1, top30) > M.GATE_PAR, "a PI 30 car makes the gate")
		assert(run(30, d2, top30) > M.FINISH_PAR, "a PI 30 car makes the finish")
		-- A PI 75 car from a standing start makes both with time to spare for the bends.
		local t1, v = run(75, d1, 0)
		local t2 = run(75, d2, v)
		assert(t1 < M.GATE_PAR - 0.2 and t2 < M.FINISH_PAR - 1, `PI 75: {t1}, {t2}`)
		-- The prize car itself (PI 121) makes it easily.
		assert(run(121, d1, 0) < M.GATE_PAR - 1.5, "PI 121")
	end)

	test("midnight run: the things stand clear of the road and of the old road's pieces", function()
		local op = OldRoad.pieces(nil)
		local function dist(q, x, y, z)
			local r = q.r
			local dx, dy, dz = x - q.x, y - q.y, z - q.z
			local s = 0
			for _, ax in { { r[1], r[4], r[7], q.w }, { r[2], r[5], r[8], q.h }, { r[3], r[6], r[9], q.d } } do
				local p = dx * ax[1] + dy * ax[2] + dz * ax[3]
				local e = math.max(0, math.abs(p) - ax[4] / 2)
				s += e * e
			end
			return math.sqrt(s)
		end
		for _, g in QuestProps.build(nil) do
			if g.quest ~= "midnight" then
				continue
			end
			local c, s = math.cos(g.yaw), math.sin(g.yaw)
			for _, p in g.pieces do
				local x, z = g.x + p.u * c + p.v * s, g.z - p.u * s + p.v * c
				local y = g.y + p.y
				for _, q in op do
					if q.n ~= "Wire" then
						-- (The fuse box sits flat on the tunnel's wall.)
						assert(dist(q, x, y, z) - math.min(p.w, p.h, p.d) / 2 > -0.05, `{g.id} {p.n} in the old road's {q.n}`)
					end
				end
				-- Nothing but an arch's beam, sign and lamps over the asphalt (12 a side).
				local r = OldRoad.roadAt(sOf(x, z))
				local off = math.sqrt((r[1] - x) ^ 2 + (r[2] - z) ^ 2)
				if off < 13 and not Landscape.inTunnel(x, y, z) then
					assert(y > r[3] + 10, `{g.id} {p.n} on the road`)
				end
			end
		end
	end)
end
