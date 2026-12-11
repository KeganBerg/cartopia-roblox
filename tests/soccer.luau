--!nocheck
-- Tests for Car Soccer's rules (shared/SoccerField): goals, kicks, and where the pitch sits.

local SoccerField = require("../src/shared/SoccerField")
local StuntPark = require("../src/shared/StuntPark")
local SoccerMatch = require("../src/shared/SoccerMatch")
local TrialRoutes = require("../src/shared/TrialRoutes")
local HubEvents = require("../src/shared/HubEvents")

return function(test)
	test("soccer: a ball over a goal line scores for the other side", function()
		local x0, x1 = SoccerField.rectXZ()
		local y = SoccerField.TOP + SoccerField.BALL / 2
		assert(SoccerField.goalAt(x0 - SoccerField.BALL, y, SoccerField.CZ) == "orange", "west goal is Blue's")
		assert(SoccerField.goalAt(x1 + SoccerField.BALL, y, SoccerField.CZ) == "blue", "east goal is Orange's")
		assert(SoccerField.goalAt(x0 + 1, y, SoccerField.CZ) == nil, "on the line isn't in")
		assert(SoccerField.goalAt(x0 - SoccerField.BALL, y, SoccerField.CZ + SoccerField.GOAL_W) == nil, "wide of the post")
		assert(SoccerField.goalAt(x0 - SoccerField.BALL, SoccerField.TOP + SoccerField.GOAL_H + 5, SoccerField.CZ) == nil, "over the bar")
	end)
	test("soccer: driving into the ball knocks it the way you hit it", function()
		local ball = { x = 0, y = 9, z = 0 }
		local out = SoccerField.kick({ x = -15, y = 3, z = 0 }, { x = 60, y = 0, z = 0 }, ball, 10)
		assert(out and out.x > 60 and math.abs(out.z) < 0.01 and out.y > 0, "forward and up")
		assert(SoccerField.kick({ x = -15, y = 3, z = 0 }, { x = -60, y = 0, z = 0 }, ball, 10) == nil, "backing away")
		assert(SoccerField.kick({ x = -40, y = 3, z = 0 }, { x = 60, y = 0, z = 0 }, ball, 10) == nil, "too far off")
		assert(SoccerField.kick({ x = -15, y = 3, z = 0 }, { x = 2, y = 0, z = 0 }, ball, 10) == nil, "barely moving")
	end)
	test("soccer: the pitch keeps off the hub's square and the stunt park", function()
		local x0, x1, z0, z1 = SoccerField.rectXZ()
		assert(x0 - SoccerField.GOAL_D > 160 + 10, "clear of the hub square")
		assert(x1 + SoccerField.GOAL_D < 700 - 25, "inside the ring road's kerb")
		assert(z1 < -160 - 10 and z0 > -700 + 25, "between the hub and the ring road")
		for _, c in { { x0, z0 }, { x1, z1 }, { x0, z1 }, { x1, z0 } } do
			assert(not StuntPark.inside(c[1], c[2], 20), "not on the stunt park")
		end
	end)
	test("soccer: the car park sits between the pitch and the +x spoke road, its drive meets the road", function()
		local _, _, _, z1 = SoccerField.rectXZ()
		local P, D = SoccerField.PARK, SoccerField.DRIVE
		assert(P.z0 >= z1 and P.z0 <= z1 + 2, "starts at the +z wall")
		assert(P.z1 < D.z1 and D.z0 == P.z1, "drive runs on from the park's far edge")
		assert(D.z1 == -22, "drive reaches the spoke road's asphalt (kerb at -22..-25)")
		assert(P.x0 - 2 > 160 + 10, "clear of the hub square")
		assert(P.x1 + 2 < 700 - 25, "inside the ring road")
		assert(P.top == -0.5, "at the world roads' top")
		local S = SoccerField.STAND
		local gl = SoccerField.CX - SoccerField.GATE_AT + SoccerField.GATE / 2 + 2 + 1.7
		local gr = SoccerField.CX + SoccerField.GATE_AT - SoccerField.GATE / 2 - 2 - 1.7
		assert(S.x0 >= gl and S.x1 <= gr, "home stand fits between the gate posts")
		assert(S.z0 + S.tiers * S.depth < SoccerField.AISLE.z0, "home stand stops short of the front aisle")
		for _, c in { { P.x0, P.z0 }, { P.x1, P.z1 }, { P.x0, P.z1 }, { P.x1, P.z0 } } do
			assert(not StuntPark.inside(c[1], c[2], 20), "not on the stunt park")
			assert(not HubEvents.onLot(c[1], c[2], 20), "not on the Meet Lot")
		end
		local a0, a1, b0 = SoccerField.awayXZ()
		assert(b0 > -700 + 25 and a0 > 160 and a1 < 675, "away stand inside the ring road")
	end)
	test("soccer: the bays fit between the park's ends and the drive", function()
		local D = SoccerField.DRIVE
		local count = math.floor((D.x - D.half - SoccerField.BAYS_FROM) / SoccerField.BAY_W)
		assert(count >= 6, "a proper row of bays each side")
		assert(D.x - D.half - count * SoccerField.BAY_W >= SoccerField.PARK.x0 + 16, "room to drive round the row's end")
	end)
	test("soccer: the Halo Ring trial starts away from the stadium", function()
		local st = TrialRoutes.start(TrialRoutes.get("halo"), 1400)
		assert(not SoccerField.covers(st.x, st.z, 200), "start gate well away from the stadium")
	end)
	test("soccer: pads, kick-off spots and the spots people are moved to", function()
		local bx, bz = SoccerField.pad("blue")
		local ox, oz = SoccerField.pad("orange")
		assert(SoccerField.padAt(bx, bz) == "blue" and SoccerField.padAt(ox, oz) == "orange", "pads")
		assert(SoccerField.padAt(SoccerField.CX, SoccerField.CZ) == nil, "midfield isn't a pad")
		assert(SoccerField.onPitch(bx, bz) and SoccerField.onPitch(ox, oz), "pads on the pitch")
		for _, side in { "blue", "orange" } do
			local x, z = SoccerField.kickoff(side)
			assert(SoccerField.onPitch(x, z) and SoccerField.padAt(x, z) == nil, "kick-off on the pitch, off the pads")
		end
		for i = 1, 14 do
			local x, z = SoccerField.parkOut(i)
			assert(not SoccerField.onPitch(x, z), "cars moved off the pitch")
			local P = SoccerField.PARK
			assert(x > P.x0 + 4 and x < P.x1 - 4 and z > SoccerField.AISLE.z0 and z < SoccerField.AISLE.z1, "into the front aisle")
			local sx, _, sz = SoccerField.seatOut(i)
			assert(not SoccerField.onPitch(sx, sz), "walkers moved off the pitch")
			assert(sx > SoccerField.STAND.x0 + 8 and sx < SoccerField.STAND.x1 - 8, "onto the stand's seats, not its ramps")
		end
	end)
	test("soccer match: two cars on the pads start a match; only they play", function()
		local m = SoccerMatch.new()
		local bx, bz = SoccerField.pad("blue")
		local ox, oz = SoccerField.pad("orange")
		local people = { [1] = { car = true, x = bx, z = bz }, [2] = { car = false, x = ox, z = oz }, [3] = { car = true, x = 380, z = -380 } }
		local ev = SoccerMatch.tick(m, 0, people)
		assert(#ev == 1 and ev[1].kind == "join" and ev[1].side == "blue" and m.blue == 1, "car on the blue pad joins")
		assert(m.orange == nil, "on foot doesn't join")
		people[2].car = true
		ev = SoccerMatch.tick(m, 1, people)
		assert(m.orange == 2 and m.phase == "countdown", "both in: countdown")
		assert(SoccerMatch.locked(m) and not SoccerMatch.allowed(m, 3) and SoccerMatch.allowed(m, 1), "pitch shut to others")
		assert(not SoccerMatch.canKick(m, 1), "no kicks in the countdown")
		-- Off to kick-off.
		people[1].x, people[1].z = SoccerField.kickoff("blue")
		people[2].x, people[2].z = SoccerField.kickoff("orange")
		SoccerMatch.tick(m, 1 + SoccerMatch.COUNTDOWN, people)
		assert(m.phase == "live", "live after the countdown")
		assert(SoccerMatch.canKick(m, 1) and SoccerMatch.canKick(m, 2) and not SoccerMatch.canKick(m, 3), "only the two kick")
		for i = 1, SoccerField.WIN - 1 do
			ev = SoccerMatch.goal(m, "orange", 10 + i)
			assert(ev[1].kind == "goal" and m.score.orange == i, "goal counts")
		end
		ev = SoccerMatch.goal(m, "orange", 20)
		assert(ev[2] and ev[2].kind == "finish" and ev[2].winner == "orange" and m.phase == "over", "first to WIN wins")
		assert(not SoccerMatch.locked(m), "gates open once it's over")
		ev = SoccerMatch.tick(m, 20 + SoccerMatch.OVER, people)
		assert(ev[1].kind == "reset" and m.phase == "open" and m.blue == nil and m.score.orange == 0, "back to open")
	end)
	test("soccer match: leaving, getting out or running out of time", function()
		local bx, bz = SoccerField.pad("blue")
		local ox, oz = SoccerField.pad("orange")
		local function started()
			local m = SoccerMatch.new()
			local people = { [1] = { car = true, x = bx, z = bz }, [2] = { car = true, x = ox, z = oz } }
			SoccerMatch.tick(m, 0, people)
			SoccerMatch.tick(m, SoccerMatch.COUNTDOWN, people)
			assert(m.phase == "live", "started")
			return m, people
		end
		-- Driving off the pad before both are in gives the side up.
		local m = SoccerMatch.new()
		SoccerMatch.tick(m, 0, { [1] = { car = true, x = bx, z = bz } })
		local ev = SoccerMatch.tick(m, 1, { [1] = { car = true, x = 380, z = -380 } })
		assert(ev[1].kind == "leave" and m.blue == nil, "off the pad: side free")
		-- Leaving the game loses at once.
		local m2, p2 = started()
		p2[2] = nil
		ev = SoccerMatch.tick(m2, 10, p2)
		assert(ev[1].kind == "finish" and ev[1].winner == "blue" and ev[1].reason == "left", "quitter loses")
		-- Out of the car: a few seconds' grace, then a loss.
		local m3, p3 = started()
		p3[1].car = false
		assert(#SoccerMatch.tick(m3, 10, p3) == 0, "grace")
		p3[1].car = true
		SoccerMatch.tick(m3, 12, p3)
		p3[1].car = false
		assert(#SoccerMatch.tick(m3, 13, p3) == 0, "grace starts again")
		ev = SoccerMatch.tick(m3, 13 + SoccerMatch.GRACE, p3)
		assert(ev[1].kind == "finish" and ev[1].winner == "orange", "out too long: loses")
		-- Time: the leader wins, level is a draw.
		local m4, p4 = started()
		SoccerMatch.goal(m4, "blue", 5)
		ev = SoccerMatch.tick(m4, SoccerMatch.COUNTDOWN + SoccerMatch.LENGTH, p4)
		assert(ev[1].kind == "finish" and ev[1].winner == "blue" and ev[1].reason == "time", "leader wins on time")
		local m5, p5 = started()
		ev = SoccerMatch.tick(m5, SoccerMatch.COUNTDOWN + SoccerMatch.LENGTH, p5)
		assert(ev[1].kind == "finish" and ev[1].winner == nil, "level: draw")
		-- Practice goals don't count.
		local m6 = SoccerMatch.new()
		ev = SoccerMatch.goal(m6, "blue", 0)
		assert(ev[1].kind == "practice" and m6.score.blue == 0, "practice")
		-- A countdown is called off if a player gets out.
		local m7 = SoccerMatch.new()
		local p7 = { [1] = { car = true, x = bx, z = bz }, [2] = { car = true, x = ox, z = oz } }
		SoccerMatch.tick(m7, 0, p7)
		p7[2].car = false
		ev = SoccerMatch.tick(m7, 1, p7)
		assert(ev[1].kind == "cancel" and m7.phase == "open" and m7.orange == nil and m7.blue == 1, "called off")
	end)
end
