-- The prize cards' films (shared/CardFilms): every car stays on its road and the right way up, comes
-- down from every jump, and neither it nor the camera ever goes through anything.
local Ring = require("../src/shared/MotorRing")
local CardDrive = require("../src/shared/CardDrive")
local CardFilms = require("../src/shared/CardFilms")

local CAR = { r = 1.45, front = 5.3, back = -5.3, half = 4.1, width = 9.3, length = 17 }

return function(test)
	local ids = {}
	for id in CardFilms.FILMS do
		table.insert(ids, id)
	end
	for id in CardFilms.MORE do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		test(`cardfilms: {id}`, function()
			local f = CardFilms.get(id) :: any
			local wrong = {}
			local function check(ok: boolean, what: string)
				if not ok then
					table.insert(wrong, what)
				end
			end
			local legs = CardFilms.legs(f)
			local film = CardDrive.film(CAR, legs)
			local drives = {}
			for _, q in legs do
				for _, h in q.shots do
					table.insert(drives, q.drive)
				end
			end
			check(#film.car >= #film.view, `{id}: the drive is as long as its film`)
			-- (Drawn once behind the still picture: something of every shot, and quickly done.)
			local peeks, shown = CardDrive.looks(film), {}
			for _, i in peeks do
				check(film.view[i] ~= nil, `{id}: a look at frame {i} is past its end`)
				shown[film.shot[i]] = true
			end
			check(#shown == film.shot[#film.shot] and #peeks <= 48 + #shown + 2, `{id}: {#peeks} looks see {#shown} shots`)
			local worst, tipped, buried, flying = 0, 1, 0, 0
			local last = 0
			for i = 1, #film.view do
				local c = film.car[i]
				local d = drives[film.shot[i]]
				local p, t = CardDrive.on(d.path, c.s)
				local lane = if d.line then CardDrive.read(d.line, c.s) else 0
				local most = if d.kind == "rail" then 1 elseif d.kind == "air" then 16 else d.room or 11
				if d.kind ~= "cling" then
					worst = math.max(worst, math.abs(vector.dot(c.p - p, CardDrive.left(t)) - lane) / most)
				end
				if d.kind ~= "air" and d.kind ~= "cling" then
					tipped = math.min(tipped, c.y.y)
					buried = math.min(buried, c.p.y - p.y)
					last = if c.air then last + 1 else 0
					flying = math.max(flying, last)
				end
			end
			check(worst < 1, `{id}: keeps to its road ({worst} of the room it has)`)
			check(tipped > 0.9, `{id}: stays on its wheels ({tipped})`)
			check(buried > -1.4, `{id}: never sinks into the road ({buried})`)
			check(flying < 150, `{id}: comes down again ({flying})`)
			-- What stands about: every solid piece as a box, models and parked cars as a ball.
			local sections, cars = f.set()
			local boxes, balls = {}, {}
			for _, c in cars or {} do
				for _, k in { -4.5, 0, 4.5 } do
					table.insert(balls, { vector.create(c.x + math.sin(c.yaw) * k, c.y + 2.6, c.z + math.cos(c.yaw) * k), 3.6, c.model })
				end
			end
			for _, q in sections do
				local cy, sy, ct, st = math.cos(q.yaw), math.sin(q.yaw), math.cos(q.tilt), math.sin(q.tilt)
				local function world(u: number, y: number, v: number): vector
					local x, h = u * ct - y * st, u * st + y * ct
					return vector.create(q.x + x * cy + v * sy, q.y + h, q.z - x * sy + v * cy)
				end
				for _, p in q.pieces do
					local o = world(p.u, p.y, p.v)
					if p.s == "Model" then
						if p.model then
							table.insert(balls, { o + vector.create(0, 5 * p.sc, 0), 9 * p.sc, p.model })
						else
							table.insert(balls, { o + vector.create(0, 6 * p.sc, 0), 3.2 * p.sc, "trunk" })
							table.insert(balls, { o + vector.create(0, 13.5 * p.sc, 0), 6 * p.sc, "tree" })
						end
					elseif math.min(p.w, p.h, p.d) > 0.02 then
						-- (Tilted pieces, a bridge's or a vault's, by the ball inside their thinnest side.)
						if (p.rx or 0) == 0 and (p.rz or 0) == 0 and q.tilt == 0 then
							table.insert(boxes, { o, q.yaw + (p.ry or 0), p.w / 2, p.h / 2, p.d / 2, p.n, p.s })
						end
					end
				end
			end
			local function clash(at: vector, r: number): string?
				for _, b in balls do
					if vector.magnitude(at - b[1]) < r + b[2] then
						return b[3]
					end
				end
				for _, b in boxes do
					local w = at - b[1]
					if math.abs(w.y) < b[4] + r and vector.magnitude(w) < r + b[3] + b[4] + b[5] then
						local c, s = math.cos(b[2]), math.sin(b[2])
						local x, z = w.x * c - w.z * s, w.x * s + w.z * c
						if b[6] == "MotorBend" then
							-- (The Ring Gallery's curved wall: hollow, so by how far out from the way round.)
							local _, out = Ring.near(at.x, at.z)
							if math.abs(out) + r > Ring.HALF + 4.5 then
								return b[6]
							end
						elseif b[6] == "Rib" and b[7] == "Mesh" then
							-- (A brick arch over the sewer's tunnels: hollow, so only its ring counts.)
							if math.abs(z) < b[5] + r and w.y > -b[4] and ((math.abs(x) + r) / (b[3] * 0.91)) ^ 2 + ((w.y + b[4] + r) / (b[4] * 1.8)) ^ 2 > 1 then
								return b[6]
							end
						elseif b[7] == "Ball" or b[7] == "Egg" then
							if (x / (b[3] + r)) ^ 2 + (w.y / (b[4] + r)) ^ 2 + (z / (b[5] + r)) ^ 2 < 1 then
								return b[6]
							end
						elseif math.max(math.abs(x) - b[3], math.abs(w.y) - b[4], math.abs(z) - b[5]) < r then
							return b[6]
						end
					end
				end
				return nil
			end
			-- The car fills its picture: never a speck in it, never so near it's only a door, never out of it.
			local small, off, from = 0, 0, {}
			for i, v in film.view do
				local mid = film.car[i].p + film.car[i].y * 2.4
				local far = vector.magnitude(mid - v.p)
				local tall = 2 * math.tan(math.rad(v.fov) / 2)
				-- (Its middle or one of its ends: a close shot of a back wheel is still the car.)
				local side = math.pi
				for _, k in { 0, 5.3, -5.3 } do
					local to = vector.normalize(mid + film.car[i].z * k - v.p)
					side = math.min(side, math.acos(math.clamp(vector.dot(vector.normalize(v.a - v.p), to), -1, 1)))
				end
				if 12 / (far * tall * 3) < 0.09 then
					small += 1
					from.small = from.small or i
				end
				if side > 1.5 or math.tan(side) > tall * 1.1 then
					off += 1
					from.off = from.off or i
				end
			end
			check(small < 40, `{id}: the car is only a speck for {small} frames from {(from.small or 0) / 60}s`)
			check(off < 6, `{id}: the car is out of the picture for {off} frames from {(from.off or 0) / 60}s`)
			local seen = {}
			for i = 1, #film.view, 4 do
				local fell = film.car[i].hit > 0.2
				local v, c = film.view[i], film.car[i]
				local hit = clash(v.p, 0.9)
				if hit and not seen["c" .. hit] then
					seen["c" .. hit] = true
					check(false, `{id}: the camera is inside {hit} at {i / 60}s (shot {film.shot[i]})`)
				end
				for _, z in { -5.5, 0, 5.5 } do
					hit = clash(c.p + c.y * 3.2 + c.z * z, 2.6)
					if hit and not seen["d" .. hit] and not fell then
						seen["d" .. hit] = true
						check(false, `{id}: the car goes through {hit} at {i / 60}s`)
					end
				end
				-- Nothing big right between the camera and the car, for long.
				local mid = v.p + (c.p + c.y * 2.5 - v.p) * 0.5
				local between = clash(mid, 0.1)
				if between then
					seen.block = (seen.block or 0) + 1
					seen.what = between .. ` at {i / 60}s (shot {film.shot[i]})`
				end
			end
			check((seen.block or 0) < 5, `{id}: the car is in plain sight ({seen.block} behind {seen.what})`)
			assert(#wrong == 0, table.concat(wrong, "\n       "))
		end)
	end
end
