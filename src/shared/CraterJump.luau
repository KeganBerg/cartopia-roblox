--!strict
-- The crater jump on Mount Ember: a timber track off the car park's far end, out over the slope,
-- round one long easy bend and straight at the crater. Fast enough and the car flies over the lava to the far rim, where a
-- track runs down to the road; too slow and it drops in (client/CraterJump: it melts). Here its line, its
-- flight and its rules, all worked from the crater's middle. Plain arithmetic, for the tests and previews.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Island = shared("Island")
local V = Island.VOLCANO
local PARK = Island.EMBER_PARK

local Jump = {}

Jump.HALF = 9 -- the far track's half width: the widest car's 11.2
Jump.WIDE = 11.5 -- and the run-up's
Jump.CLEAR = 44 -- studs a second off the kicker that carry a car right over
Jump.CLIMB = 23 -- up over the rim's crest there
Jump.KICK = 7 -- how much higher the lip is than the track before it
Jump.DECK = 132 -- from the lip to the far deck's start, through the gap in the rim (Island.JUMP_GAP)
Jump.TOUCH = 5 -- the point of the far deck it comes down on
-- The run-up's bends, wide enough to take flat out (shared/CarFeel.turnRate: a starter car at its top speed, 58,
-- swings round in 47 studs), and the straight after them, where even one that stopped gets up to speed.
Jump.BEND = 62
Jump.EASE = 62 -- the one the other way first, that makes room for it
Jump.EVEN = 30 -- straight between the two, to swing the wheel over in
local OUT = 7 -- straight on from the car park before the bends
local DIP = 12 -- how far it drops away on the way round

type Point = { x: number, y: number, z: number, tx: number, tz: number, s: number }

local function unit(x: number, z: number): (number, number)
	local m = math.sqrt(x * x + z * z)
	return x / m, z / m
end

-- Up to the lip, a point every 6 studs or so (3 on the kicker): out of the car park, out to the right, round to the left
-- in one long bend, and the run at the crater.
local LIP = { x = V.x + 34.47, z = V.z - 66.5, tx = -0.59227, tz = 0.80574 }
local function runUp(): { Point }
	local R, E, STEP = Jump.BEND, Jump.EASE, 6
	local fx, fz = math.sin(PARK.yaw), math.cos(PARK.yaw) -- the way the car park goes on
	local cx, cz = fz, -fx -- its left: toward the crater (the car park's u)
	local x, z = PARK.x + cx * 5 + fx * PARK.len / 2, PARK.z + cz * 5 + fz * PARK.len / 2
	-- Heading `a` round to the left of the car park's way.
	local function way(a: number): (number, number)
		return fx * math.cos(a) + cx * math.sin(a), fz * math.cos(a) + cz * math.sin(a)
	end
	-- The long bend's middle, if the one before it turns `a` to the right.
	local function middle(a: number): (number, number)
		local hx, hz = way(-a)
		local sx, sz = x + fx * OUT, z + fz * OUT
		-- (Round the first one's middle, E to the right; then R to the left of where it ends.)
		local px = sx - cx * E + hz * E + hx * Jump.EVEN
		local pz = sz - cz * E - hx * E + hz * Jump.EVEN
		return px + hz * R, pz - hx * R
	end
	-- How much it has to turn for that bend to come out on the line to the lip.
	local function past(a: number): number
		local mx, mz = middle(a)
		return (mx - LIP.x) * LIP.tz - (mz - LIP.z) * LIP.tx - R
	end
	local lo, hi = 0.9, 1.65
	for _ = 1, 40 do
		local m = (lo + hi) / 2
		if (past(m) > 0) == (past(lo) > 0) then
			lo = m
		else
			hi = m
		end
	end
	local a = (lo + hi) / 2
	local mx, mz = middle(a)
	local round = a + math.acos(fx * LIP.tx + fz * LIP.tz)
	local run = (LIP.x - mx) * LIP.tx + (LIP.z - mz) * LIP.tz

	local out: { Point } = {}
	local function add(px: number, pz: number, tx: number, tz: number)
		local last = out[#out]
		local s = if last then last.s + math.sqrt((px - last.x) ^ 2 + (pz - last.z) ^ 2) else 0
		table.insert(out, { x = px, y = PARK.y, z = pz, tx = tx, tz = tz, s = s })
	end
	for d = 0, OUT, 3.5 do
		add(x + fx * d, z + fz * d, fx, fz)
	end
	local sx, sz = x + fx * OUT, z + fz * OUT
	local n = math.ceil(a * E / STEP)
	for k = 1, n do
		local hx, hz = way(-a * k / n)
		add(sx - cx * E + hz * E, sz - cz * E - hx * E, hx, hz)
	end
	local ex, ez = way(-a)
	local from = out[#out]
	for d = 6, Jump.EVEN - 1, 6 do
		add(from.x + ex * d, from.z + ez * d, ex, ez)
	end
	n = math.ceil(round * R / STEP)
	add(mx - ez * R, mz + ex * R, ex, ez)
	for k = 1, n do
		local hx, hz = way(-a + round * k / n)
		add(mx - hz * R, mz + hx * R, hx, hz)
	end
	local n6 = math.ceil((run - 30) / STEP)
	for k = 1, n6 + 10 do
		local d = if k <= n6 then run - (run - 30) * k / n6 else 30 - 3 * (k - n6)
		add(LIP.x - LIP.tx * d, LIP.z - LIP.tz * d, LIP.tx, LIP.tz)
	end
	Jump.STRAIGHT = run
	-- Its heights: down a little on the way out, climbing over the rim on the run in, and up the kicker at the end.
	local all = out[#out].s
	local function ease(t: number): number
		t = math.clamp(t, 0, 1)
		return t * t * (3 - 2 * t)
	end
	for _, p in out do
		local k = math.clamp((p.s - all + 24) / 24, 0, 1)
		p.y = PARK.y - DIP * ease((p.s - 12) / 110) + (Jump.CLIMB + DIP) * ease((p.s - all + 190) / 165) + Jump.KICK * k * k
	end
	return out
end
Jump.UP = runUp()
Jump.LIP = Jump.UP[#Jump.UP]

-- How far down it is, t of the way along: one even slope for the car to come down on, easing out at its foot.
local function down(t: number): number
	local e = 0.3 -- the last part that eases
	local top = 1 / (1 - e / 2)
	return if t < 1 - e then t * top else 1 - (1 - t) ^ 2 / e * top / 2
end

-- The far side: a deck that takes the car down through a gap in the rim and round to the road's top hairpin.
local function farSide(): { Point }
	local L = Jump.LIP
	local ax, az = L.x + L.tx * Jump.DECK, L.z + L.tz * Jump.DECK
	-- (The road's point nearest straight ahead, on the top leg or its hairpin.)
	local best, join = math.huge, nil :: any
	for _, p in Island.EMBER_ROAD do
		local along = (p.x - ax) * L.tx + (p.z - az) * L.tz
		if p.y > V.h * 0.6 and along > 30 then
			local d = math.abs((p.x - ax) * L.tz - (p.z - az) * L.tx)
			if d < best then
				best, join = d, p
			end
		end
	end
	Jump.JOIN = join
	local tx, tz = join.tx, join.tz
	if tx * L.tx + tz * L.tz < 0 then
		tx, tz = -tx, -tz
	end
	local reach = math.sqrt((join.x - ax) ^ 2 + (join.z - az) ^ 2)
	local m = reach * 1.1
	local y0 = Island.JUMP_TOP
	local out: { Point } = {}
	local s = 0
	local n = math.ceil(reach / 3)
	for k = 0, n do
		local t = k / n
		local h00, h10, h01, h11 = 2 * t ^ 3 - 3 * t ^ 2 + 1, t ^ 3 - 2 * t ^ 2 + t, -2 * t ^ 3 + 3 * t ^ 2, t ^ 3 - t ^ 2
		local x = h00 * ax + h10 * L.tx * m + h01 * join.x + h11 * tx * m
		local z = h00 * az + h10 * L.tz * m + h01 * join.z + h11 * tz * m
		local d00, d10, d01, d11 = 6 * t ^ 2 - 6 * t, 3 * t ^ 2 - 4 * t + 1, -6 * t ^ 2 + 6 * t, 3 * t ^ 2 - 2 * t
		local wx, wz = unit(d00 * ax + d10 * L.tx * m + d01 * join.x + d11 * tx * m, d00 * az + d10 * L.tz * m + d01 * join.z + d11 * tz * m)
		local last = out[#out]
		if last then
			s += math.sqrt((x - last.x) ^ 2 + (z - last.z) ^ 2)
		end
		table.insert(out, { x = x, y = y0 + (join.y - y0) * down(t), z = z, tx = wx, tz = wz, s = s })
	end
	return out
end
Jump.DOWN = farSide()

-- ---- The flight ---------------------------------------------------------------------------------------

-- Off the lip at `speed` studs a second: where the car is t seconds on, how steeply it's flying (radians, up
-- positive) and whether it's over. Fast enough and it comes down on the far deck, higher over the lava the
-- faster it went; slower and it drops short, into the lake.
local G = 56
Jump.PULL = G
function Jump.clears(speed: number): boolean
	return speed >= Jump.CLEAR
end
function Jump.flight(speed: number): { [string]: number }
	local L, D = Jump.LIP, Jump.DOWN[Jump.TOUCH]
	local lake = Island.natural(V.x + V.crater * 0.5, V.z) + 1
	if Jump.clears(speed) then
		-- (At its own speed, thrown just high enough to come down on the track: flat and quick when it's fast.)
		local goal = math.sqrt((D.x - L.x) ^ 2 + (D.z - L.z) ^ 2)
		local time = goal / math.clamp(speed, 64, 118)
		return { along = goal / time, vy = (D.y - L.y + G * time * time / 2) / time, time = time, lake = lake }
	end
	-- Short: off the lip as the kicker points it, and down into the lake.
	local vy = math.max(7, speed * 0.38)
	local time = (vy + math.sqrt(vy * vy + 2 * G * (L.y - lake))) / G
	local along = math.clamp(speed * time, 46, 84) / time
	return { along = along, vy = vy, time = time, lake = lake }
end
function Jump.flightAt(f: { [string]: number }, t: number): (number, number, number, number)
	local L = Jump.LIP
	local d = f.along * t
	return L.x + L.tx * d, L.y + f.vy * t - G * t * t / 2, L.z + L.tz * d, math.atan2(f.vy - G * t, f.along)
end

return Jump
