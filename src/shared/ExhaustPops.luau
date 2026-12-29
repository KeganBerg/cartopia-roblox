--!strict
-- When a car's exhaust crackles and spits fire, and how big (client/Exhaust draws and sounds it):
--
--   lifting off   after a pull, coming off the throttle with the revs up: a short run of crackles, the
--                 first the strongest, uneven like the real thing, cut off if you get back on it;
--   shifting      flat out, changing up near the redline: one deeper pop (rarer cars add a crackle).
--
-- Rarer is bigger: six levels, by the car's Lucky Roll rank (shared/RollOdds) or, for the cars that aren't
-- in the machine (gem, pack, secret and event cars), by their power. Electric cars never do either: there's
-- nothing in them to burn.
-- Plain arithmetic, so the tests can use it.

local ExhaustPops = {}

export type Look = {
	long: number, -- the flame's length at its strongest, studs from the pipe (at the driving size)
	wide: number, -- and its width
	pops: { number }, -- how many crackles a lift gives, fewest and most
	extra: number, -- crackles after a flat-out shift's pop
	sparks: number, -- embers thrown out by a full-strength pop
	light: number, -- how brightly it lights the road behind your own car
	root: string, -- its colours, from the pipe out to the tip
	mid: string,
	tip: string,
	core: string,
}

-- (The hotter the bluer at the pipe: an ordinary car burns orange, the rarest nearly violet.)
ExhaustPops.LEVELS = {
	{ long = 1.6, wide = 0.8, pops = { 1, 2 }, extra = 0, sparks = 0, light = 0.7, root = "#ffd08a", mid = "#ff9a3c", tip = "#e2501a", core = "#fff0cc" },
	{ long = 1.9, wide = 0.9, pops = { 2, 3 }, extra = 0, sparks = 0, light = 0.9, root = "#ffdc9c", mid = "#ff9c38", tip = "#e64e18", core = "#fff3d6" },
	{ long = 2.2, wide = 1.05, pops = { 2, 4 }, extra = 1, sparks = 2, light = 1.1, root = "#c9dcff", mid = "#ffa845", tip = "#ec5218", core = "#fff6e2" },
	{ long = 2.8, wide = 1.25, pops = { 3, 5 }, extra = 1, sparks = 4, light = 1.35, root = "#9fc4ff", mid = "#ffb04a", tip = "#f25a1a", core = "#f4f6ff" },
	{ long = 3.5, wide = 1.45, pops = { 4, 6 }, extra = 2, sparks = 6, light = 1.6, root = "#7fb0ff", mid = "#ffb860", tip = "#f8601c", core = "#e6efff" },
	{ long = 4.3, wide = 1.7, pops = { 5, 7 }, extra = 2, sparks = 9, light = 1.9, root = "#6a8cff", mid = "#c79bff", tip = "#ff6a2a", core = "#dfe8ff" },
} :: { Look }

local BY_RANK = { common = 1, uncommon = 1, rare = 2, epic = 3, legendary = 4, mythic = 5, celestial = 6, divine = 6, ethereal = 6 }

-- A car's level: rank is its Lucky Roll rank (nil: not in the machine), power its data's.
-- hot: it wears Flame Throwers (the mod made for this), one level up.
function ExhaustPops.level(rank: string?, power: number?, hot: boolean?): number
	local level = if rank then BY_RANK[rank] or 6 else nil
	if not level then
		local p = power or 0
		level = if p >= 150 then 6 elseif p >= 125 then 5 elseif p >= 95 then 4 else 3
	end
	return math.min(#ExhaustPops.LEVELS, (level :: number) + (if hot then 1 else 0))
end

-- A build from Sparkplug Customs has no rank: by its power, from the bottom.
function ExhaustPops.customLevel(power: number?, hot: boolean?): number
	local p = power or 0
	local level = if p >= 125 then 5 elseif p >= 100 then 4 elseif p >= 80 then 3 elseif p >= 60 then 2 else 1
	return math.min(#ExhaustPops.LEVELS, level + (if hot then 1 else 0))
end

-- Cars that run on no fuel though their engine's sound isn't an electric one's: the solar car.
ExhaustPops.SILENT = { sunskate = true } :: { [string]: boolean }

ExhaustPops.INSIDE = 0.12 -- how far inside the pipe's mouth its fire starts, studs
ExhaustPops.SIDE_X = 2 -- a pipe this far out, opening ahead of the back wheels, is a side pipe
ExhaustPops.SIDE_Z = -4.6

export type Tip = { at: any, out: any, r: number }
-- A car's pipes from Catalog.EXHAUSTS' text ("x,y,z,radius[,dx,dy,dz];..."), studs from the car's middle on the
-- ground with its nose along +Z: where each opens, which way it points and its radius. v: Vector3.new.
function ExhaustPops.tips(text: string?, v: (number, number, number) -> any): { Tip }
	local left, right = {}, {}
	for one in string.gmatch(text or "", "[^;]+") do
		local n = {}
		for k in string.gmatch(one, "[^,]+") do
			table.insert(n, tonumber(k) or 0)
		end
		local dx, dy, dz = n[5] or 0, n[6] or 0, n[7] or -1
		-- (A side pipe's fire blows outwards: straight back it would burn into the back wheel.)
		if math.abs(n[1]) > ExhaustPops.SIDE_X and n[3] > ExhaustPops.SIDE_Z and dy < 0.5 then
			dx, dy, dz = 0.92 * math.sign(n[1]), 0.08, -0.38
		end
		table.insert(if n[1] < 0 then left else right, { at = v(n[1], n[2], n[3]), out = v(dx, dy, dz), r = n[4] })
	end
	-- (One side, then the other: a car with more pipes than burn at once lights both.)
	local out = {}
	for i = 1, math.max(#left, #right) do
		for _, side in { left, right } do
			if side[i] then
				table.insert(out, side[i])
			end
		end
	end
	return out
end

ExhaustPops.ON = 0.6 -- a throttle past this is a pull
ExhaustPops.OFF = 0.15 -- and under this, lifted off
ExhaustPops.HELD = 0.45 -- seconds of pull before a lift crackles
ExhaustPops.LIFT_REV = 0.5 -- the revs (0 idle .. 1 redline) a lift needs
ExhaustPops.SHIFT_REV = 0.78 -- and a shift
ExhaustPops.REST = 1.4 -- seconds between one lift's crackles and the next's
ExhaustPops.SHIFT_REST = 0.5
ExhaustPops.SLOWEST = 12 -- studs a second along the nose: no crackles crawling or in reverse

export type Pop = { kind: string, force: number } -- "crackle" | "shift", force 0..1
export type State = {
	held: number, -- seconds of the pull so far
	rev: number, -- the highest the revs were over the last moment (a shift or a lift drops them at once)
	left: number, -- crackles still to come
	of: number, -- of this many
	lifted: boolean, -- from a lift (not a shift)
	wait: number, -- seconds to the next
	rest: number, -- seconds till a lift may crackle again
	shiftRest: number,
}

function ExhaustPops.new(): State
	return { held = 0, rev = 0, left = 0, of = 0, lifted = false, wait = 0, rest = 0, shiftRest = 0 }
end

-- One step; returns the pop that goes off in it, if one does. rev: 0..1 now; throttle 0..1; shifted: a change
-- up began this step; speed: along the nose; rand: () -> 0..1.
function ExhaustPops.step(s: State, dt: number, level: number, rev: number, throttle: number, shifted: boolean, speed: number, rand: () -> number): Pop?
	local look = ExhaustPops.LEVELS[level]
	s.rest = math.max(0, s.rest - dt)
	s.shiftRest = math.max(0, s.shiftRest - dt)
	s.rev = math.max(rev, s.rev - dt * 1.2)
	if speed < ExhaustPops.SLOWEST then
		s.held, s.left = 0, 0
		return nil
	end
	if throttle >= ExhaustPops.ON then
		s.held += dt
		if shifted and throttle > 0.85 and s.rev >= ExhaustPops.SHIFT_REV and s.shiftRest == 0 then
			s.shiftRest = ExhaustPops.SHIFT_REST
			s.left, s.of, s.lifted = look.extra, look.extra + 1, false
			s.wait = 0.09 + 0.06 * rand()
			return { kind = "shift", force = 0.85 + 0.15 * rand() }
		end
	elseif throttle <= ExhaustPops.OFF then
		if s.held >= ExhaustPops.HELD and s.rev >= ExhaustPops.LIFT_REV and s.rest == 0 then
			local lo, hi = look.pops[1], look.pops[2]
			-- (Higher in the revs, more of them.)
			local up = math.clamp((s.rev - ExhaustPops.LIFT_REV) / (0.9 - ExhaustPops.LIFT_REV), 0, 1)
			s.of = math.clamp(math.floor(lo + (hi - lo) * (0.6 * up + 0.4 * rand()) + 0.5), lo, hi)
			s.left, s.lifted = s.of, true
			s.rest = ExhaustPops.REST
			-- (The fuel left in the pipe takes a moment to catch.)
			s.wait = 0.05 + 0.05 * rand()
		end
		s.held = 0
	end
	if s.left > 0 then
		-- (Back on it: what's left of a lift's crackle is cut off; a shift's own runs on under power.)
		if throttle >= ExhaustPops.ON and s.lifted then
			s.left = 0
			return nil
		end
		s.wait -= dt
		if s.wait <= 0 then
			local first = s.left == s.of
			local fade = s.left / s.of
			s.left -= 1
			-- Uneven: some hard on each other's heels, some after a breath.
			s.wait = if rand() < 0.4 then 0.065 + 0.03 * rand() else 0.12 + 0.13 * rand()
			return { kind = "crackle", force = if first then 0.9 + 0.1 * rand() else 0.3 + 0.35 * fade + 0.25 * rand() }
		end
	end
	return nil
end

-- A pop's flame over its life (0 just lit .. 1 out): out of the pipe at once, then dying back.
ExhaustPops.LIFE = 0.13 -- seconds a full-strength one lasts
function ExhaustPops.shape(t: number): number
	if t <= 0 or t >= 1 then
		return 0
	end
	return if t < 0.14 then 0.55 + 0.45 * (t / 0.14) else (1 - (t - 0.14) / 0.86) ^ 1.3
end

-- With Settings > Reduce flashing on: one soft glow a lift that swells and sinks, nothing that blinks.
ExhaustPops.CALM_LIFE = 0.55
ExhaustPops.CALM_FORCE = 0.55
function ExhaustPops.calmShape(t: number): number
	return if t <= 0 or t >= 1 then 0 else math.sin(math.pi * t) ^ 2
end

-- Another player's car says nothing of its throttle, so it's read off how it's moving: gaining speed
-- (accel, studs a second a second) is a pull, losing it a lift, in between whatever it was.
function ExhaustPops.guess(before: number, accel: number, speed: number, top: number): number
	if accel > 5 or (accel > -3 and speed > top * 0.93) then
		return 1
	elseif accel < -6 then
		return 0
	end
	return before
end

return ExhaustPops
