-- The Race menu's films (shared/RaceFilms): every car stays on its road, on its wheels and off the
-- others' paint, and the camera never goes through anything nor loses the car it follows.
local CardDrive = require("../src/shared/CardDrive")
local RaceFilms = require("../src/shared/RaceFilms")

local CAR = { r = 1.45, front = 5.3, back = -5.3, half = 4.1, width = 9.3, length = 17 }

return function(test)
	for _, id in RaceFilms.IDS do
		test(`racefilms: {id}`, function()
			local def = RaceFilms.get(id)
			local cars = {}
			for n in def.racers do
				cars[n] = CAR
			end
			local films = RaceFilms.shoot(def, cars)
			local lead = films[1]
			local wrong, told = {}, {}
			local function check(ok: boolean, key: string, what: string)
				if not ok and not told[key] then
					told[key] = true
					table.insert(wrong, what)
				end
			end
			check(#lead.view > 600, "long", `{id}: ten seconds of film ({#lead.view} frames)`)
			local drives = {}
			for k, shots in def.legs do
				for _ in shots do
					table.insert(drives, k)
				end
			end
			-- What stands about, as boxes (the ground and the painted lines left out).
			local boxes = {}
			for _, q in if def.set then def.set(lead) else {} do
				if q.tilt ~= 0 then
					continue
				end
				local cy, sy = math.cos(q.yaw), math.sin(q.yaw)
				for _, p in q.pieces do
					local w, h, d = p.w, p.h, p.d
					if (p.rx or 0) ~= 0 or (p.rz or 0) ~= 0 then
						if p.s ~= "Cylinder" then
							continue
						end
						w, h = h, w -- (a post: standing on end)
					end
					if p.y + h / 2 > 0.6 and p.s ~= "Egg" and not p.text and not p.wire then
						if p.s == "Model" then
							w, d = 2, 2 -- (a tree's trunk)
						end
						table.insert(boxes, { vector.create(q.x + p.u * cy + p.v * sy, q.y + p.y, q.z - p.u * sy + p.v * cy), q.yaw + (p.ry or 0), w / 2, h / 2, d / 2, p.n })
					end
				end
			end
			local function clash(at: vector, r: number, floor: number?): string?
				for _, b in boxes do
					local v = at - b[1]
					-- (`floor`: what the road stands on is under the car, not in its way.)
					if math.abs(v.y) < b[4] + r and (not floor or b[1].y + b[4] > floor) then
						local c, s = math.cos(b[2]), math.sin(b[2])
						if math.abs(v.x * c - v.z * s) < b[3] + r and math.abs(v.x * s + v.z * c) < b[5] + r then
							return b[6]
						end
					end
				end
				return nil
			end
			local behind = 0
			for i = 1, #lead.view, 3 do
				local at = `{math.floor(i / 6) / 10}s`
				for n, film in films do
					local c = film.car[i]
					local d = def.racers[n].drives[drives[lead.shot[i]]]
					local p, t = CardDrive.on(d.path, c.s)
					local lane = if d.line then CardDrive.read(d.line, c.s) else 0
					local off = vector.dot(c.p - p, CardDrive.left(t)) - lane
					check(math.abs(off) < 11, `road{n}`, `{id}: car {n} keeps to its road ({off} off its line at {at})`)
					-- (Off a ramp it flies clear of the road, level, and it's back down by the end.)
					local high = c.p.y - p.y
					check(c.y.y > 0.85 and high > -1.4 and high < (if c.air and i < #lead.view - 60 then 14 else 1.8), `up{n}`, `{id}: car {n} stays on its wheels ({c.y.y} upright, {high} up at {at})`)
					if def.venue then
						check(math.abs(c.p.x) < 13.5 and c.p.z < 640, `strip{n}`, `{id}: car {n} stays on the strip ({c.p.x}, {c.p.z} at {at})`)
					end
					local hit = clash(c.p + vector.create(0, 3, 0), 3.5, p.y)
					check(hit == nil, `hit{n}`, `{id}: car {n} goes through {hit} at {at}`)
					for m = n + 1, #films do
						local v = films[m].car[i].p - c.p
						check(math.abs(vector.dot(v, c.x)) > 8 or math.abs(vector.dot(v, c.z)) > 14, `touch{n}{m}`, `{id}: cars {n} and {m} run into each other at {at}`)
					end
				end
				local v, c = lead.view[i], lead.car[i]
				local body = c.p + c.y * 2.5
				local to, aim = body - v.p, vector.normalize(v.a - v.p)
				check(v.p.y > 1, "low", `{id}: the camera's in the road at {at}`)
				local inside = clash(v.p, 1)
				check(inside == nil, "lens", `{id}: the camera goes through {inside} at {at}`)
				if def.venue then
					check(math.abs(v.p.x) < 16.5, "side", `{id}: the camera stays inside the kerbs ({v.p.x} at {at})`)
				end
				check(vector.dot(vector.normalize(to), aim) > 0.93, "frame", `{id}: the car's in the picture at {at}`)
				check(vector.magnitude(to) < 40, "far", `{id}: the car's never a speck at {at}`)
				for k = 1, 8 do
					if clash(v.p + to * (k / 10), 0) then
						behind += 1
						break
					end
				end
			end
			check(behind < 4, "behind", `{id}: the car's in plain sight (hidden in {behind} frames)`)
			-- The smoke: never more puffs at once than there are pictures for them.
			local all = {}
			for n, r in def.racers do
				all[n] = r.drives
			end
			local puffs = if RaceFilms.CARD[id] == "garage" then {} else RaceFilms.puffs(films, cars, all)
			local most = 0
			for i, q in puffs do
				local live = 0
				for j = i, 1, -1 do
					if puffs[j].at + puffs[j].life * 60 > q.at then
						live += 1
					end
				end
				most = math.max(most, live)
			end
			check(most <= RaceFilms.PUFFS, "smoke", `{id}: at most {RaceFilms.PUFFS} puffs at once ({most})`)
			assert(#wrong == 0, table.concat(wrong, "\n       "))
		end)
	end
	test("racefilms: a card's film is another one each time the menu opens", function()
		for card, list in RaceFilms.TAKES do
			assert(#list > 1, card)
			for n = 0, 5 do
				assert(RaceFilms.take(card, n) ~= RaceFilms.take(card, n + 1), card)
			end
		end
	end)
	test("racefilms: every venue has its look and its car", function()
		for v, look in RaceFilms.VENUES do
			assert(look.top and look.fog and look.mark and RaceFilms.WEEK[v] and RaceFilms.WEEK2[v] and RaceFilms.WEEK[v].car ~= RaceFilms.WEEK2[v].car, v)
		end
	end)
end
