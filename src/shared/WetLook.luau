--!strict
-- How wet the roads are and what that does, with no Roblox in it (tests/wetlook.luau): how hard the tires
-- throw it up at a speed, where puddles lie, and the lines rain runs along on a car's glass. client/WetRoads
-- draws the spray and the puddles, client/RainGlass the drops.
--
-- Rain wets a road (weather.wet); snow turns it to grey slush (weather.cover), which is wet too: it comes up
-- heavier, greyer and lower, and lies in melted pools.

local WetLook = {}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(a: number, b: number, x: number): number
	local t = clamp01((x - a) / (b - a))
	return t * t * (3 - 2 * t)
end

-- wet: how much there is to throw up (0..1); slush: how much of it is slush (0..1); drops: how much is
-- landing or drying on a car's glass (0..1); snow: how much of that is melting snow.
export type Road = { wet: number, slush: number, drops: number, snow: number }
WetLook.DRY = { wet = 0, slush = 0, drops = 0, snow = 0 } :: Road

-- From the weather (shared/Game/weather: wet, cover, rain, snow, each 0..1).
function WetLook.road(w: any): Road
	local soak = smooth(0.12, 0.6, w.wet or 0)
	local slush = smooth(0.12, 0.6, w.cover or 0)
	local rain, snow = clamp01(w.rain or 0), clamp01(w.snow or 0)
	local melt = 0.5 * smooth(0.05, 0.6, snow)
	-- (Other cars' spray lands on it too, so it's never quite dry while the road's wet.)
	local thrown = math.max(0.35 * soak, 0.3 * slush)
	return {
		wet = math.max(soak, 0.85 * slush),
		slush = slush,
		drops = math.max(smooth(0.03, 0.5, rain), melt, thrown),
		snow = if rain > 0.03 then 0 else math.max(smooth(0.05, 0.6, snow), slush),
	}
end

-- How much a tire throws up, 0..1, at a speed (studs a second): nothing at a crawl.
WetLook.FROM, WetLook.FULL = 22, 135
function WetLook.spray(speed: number): number
	local s = clamp01((math.abs(speed) - WetLook.FROM) / (WetLook.FULL - WetLook.FROM))
	return s ^ 0.8
end

-- ---- Puddles -------------------------------------------------------------------------------------
-- The world in squares, some of which have a puddle: the same for everyone, and still there when you
-- come back.
WetLook.CELL = 27 -- studs
WetLook.SHARE = 0.42 -- of the squares (most of them aren't on a road)

export type Puddle = { x: number, z: number, long: number, wide: number, turn: number, kind: number, from: number }

local function hash(i: number, j: number, k: number): number
	local n = math.sin(i * 127.1 + j * 311.7 + k * 74.7) * 43758.5453
	return n - math.floor(n)
end

-- The puddle in square (i, j), if it has one. `from`: how wet it must be before it's there, so they come
-- one by one as the rain goes on and dry up the same way.
function WetLook.puddle(i: number, j: number): Puddle?
	if hash(i, j, 1) > WetLook.SHARE then
		return nil
	end
	local C = WetLook.CELL
	local long = 7 + 7 * hash(i, j, 4)
	return {
		x = (i + 0.2 + 0.6 * hash(i, j, 2)) * C,
		z = (j + 0.2 + 0.6 * hash(i, j, 3)) * C,
		long = long,
		wide = long * (0.55 + 0.35 * hash(i, j, 5)),
		turn = 2 * math.pi * hash(i, j, 6),
		kind = if hash(i, j, 7) < 0.5 then 1 else 2,
		from = 0.15 + 0.55 * hash(i, j, 8),
	}
end

-- How much of it there is at this wetness, 0..1.
function WetLook.filled(p: Puddle, wet: number): number
	return smooth(p.from, p.from + 0.25, wet)
end

-- Whether a point is in its water (which stops well inside the picture's edge).
WetLook.WATER = 0.36
function WetLook.inside(p: Puddle, x: number, z: number): boolean
	local dx, dz = x - p.x, z - p.z
	local c, s = math.cos(p.turn), math.sin(p.turn)
	-- (Into the puddle's own frame: CFrame.Angles(0, turn, 0) backwards.)
	local u, v = c * dx - s * dz, s * dx + c * dz
	return (u / (p.long * WetLook.WATER)) ^ 2 + (v / (p.wide * WetLook.WATER)) ^ 2 < 1
end

-- ---- Rain on glass -------------------------------------------------------------------------------
-- Catalog.PANES (tools/models/panes.mjs) as lines for the drops to run along: three strips side by side,
-- each a curve from where the water comes on to where it runs off. On the windshield the wind drives it up;
-- down the rear window it runs down.
type V = { number }
export type Lane = {
	from: V, to: V, -- the ends
	c0: V, c1: V, -- the curve's two middle points
	across: V, -- the way the strip is wide, a unit
	w0: number, w1: number, -- its width at either end
}

local function add(a: V, b: V, k: number): V
	return { a[1] + b[1] * k, a[2] + b[2] * k, a[3] + b[3] * k }
end

-- end_: "front" or "back"; scale: how big the car is drawn; out: how far off the glass, studs.
function WetLook.lanes(pane: { number }, end_: string, scale: number, out: number): { Lane }
	local w0, w1 = pane[1] * 2 / 3, pane[2] * 2 / 3
	local list: { Lane } = {}
	for side = -1, 1 do
		local foot: V, top: V, bow: V, across: V
		if side == 0 then
			foot, top, bow, across = { 0, pane[3], pane[4] }, { 0, pane[5], pane[6] }, { 0, pane[7], pane[8] }, { 1, 0, 0 }
		else
			foot, top, bow = { side * pane[9], pane[10], pane[11] }, { side * pane[12], pane[13], pane[14] }, { 0, pane[15], pane[16] }
			local fall = pane[17] * side
			local l = math.sqrt(1 + fall * fall)
			across = { 1 / l, 0, fall / l }
		end
		-- Off the glass, straight out of it.
		local dy, dz = top[2] - foot[2], top[3] - foot[3]
		local l = math.max(math.sqrt(dy * dy + dz * dz), 1e-6)
		local sign = if end_ == "front" then 1 else -1
		local n: V = { 0, -dz / l * sign, dy / l * sign }
		foot, top = add(foot, n, out / scale), add(top, n, out / scale)
		local a, b, wa, wb = foot, top, w0, w1
		if end_ ~= "front" then
			a, b, wa, wb = top, foot, w1, w0
		end
		local along = add(b, a, -1)
		-- (A curve through the middle of the glass: its middle points lift it 3/4 as far as they stand off.)
		local c0, c1 = add(add(a, along, 1 / 3), bow, 4 / 3), add(add(a, along, 2 / 3), bow, 4 / 3)
		local function big(v: V): V
			return { v[1] * scale, v[2] * scale, v[3] * scale }
		end
		table.insert(list, { from = big(a), to = big(b), c0 = big(c0), c1 = big(c1), across = across, w0 = wa * scale, w1 = wb * scale })
	end
	return list
end

return WetLook
