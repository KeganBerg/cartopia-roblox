--!strict
-- New Year's Eve fireworks over the Hub (Kegan, 2026-12-23: "Go").
--
-- On Dec 31 a show runs every hour on the hour, as each part of the world reaches midnight: the
-- first at 10:00 UTC (midnight at UTC+14, Kiritimati), the last at 12:00 UTC on Jan 1 (UTC-12).
-- Every server runs the same show at the same moment from the same seed (the show's start), so
-- players in one server see the same rockets together and nothing is sent over the network: the
-- clients draw it all (client/Fireworks) from Workspace:GetServerTimeNow().
--
-- The last COUNT seconds before each show are a big on-screen countdown; at 0 the banner names who
-- is ringing in the new year ("NEW YORK RINGS IN 2027!"), and a player whose own clock reaches
-- midnight gets the big HAPPY NEW YEAR screen. The sky turns to night round the Hub for the show.
--
-- Until the first show the Countdown Tower on the fountain counts the days down (DRESS_TO takes
-- the dressing away again). The admin panel's "fireworks" live event (server/LiveEvents) starts a
-- test show TEST_LEAD seconds after it's pressed, so Kegan can watch it any day.
--
-- Plain arithmetic down to `build` (Roblox only), so the tests can load it.

local Fireworks = {}

Fireworks.YEAR = 2027
Fireworks.MIDNIGHT = 1798761600 -- 2027-01-01 00:00 UTC
Fireworks.FIRST_ZONE = 14 -- the first place to reach midnight (UTC+14)
Fireworks.LAST_ZONE = -12 -- the last (UTC-12)
Fireworks.SHOW = 180 -- s, a show's length from midnight
Fireworks.COUNT = 10 -- s of big on-screen numbers before it
Fireworks.CHEER = 5 -- s the HAPPY NEW YEAR card stays up after midnight
Fireworks.SOON = 600 -- s before a show that the HUD pill switches to it
Fireworks.WARN = 120 -- s before a show that players away from the Hub get a "come and watch" toast
Fireworks.NIGHT_LEAD = 40 -- s before a show that the sky starts turning to night
Fireworks.NIGHT_FADE = 12 -- s the sky takes to turn
Fireworks.TEST_LEAD = 15 -- s from the admin's press to a test show's midnight
Fireworks.DRESS_TO = 1798761600 + 2 * 86400 -- the tower comes down at 2027-01-03 00:00 UTC
-- How far from the Hub's middle (studs, flat) a player sees the show and counts as watching it.
Fireworks.SEE = 2600
Fireworks.WATCH = 420
Fireworks.HUB = { x = 0, z = 0 }

-- The places that reach midnight at each UTC offset (hours), as players will know them. December:
-- New Zealand and south-east Australia are on summer time, North America and Europe are not.
Fireworks.ZONES = {
	[14] = { "Kiritimati" },
	[13] = { "New Zealand", "Tonga" },
	[12] = { "Fiji" },
	[11] = { "Sydney", "Melbourne" },
	[10] = { "Brisbane", "Guam" },
	[9] = { "Tokyo", "Seoul" },
	[8] = { "Beijing", "Singapore", "Perth" },
	[7] = { "Bangkok", "Jakarta" },
	[6] = { "Dhaka" },
	[5] = { "Pakistan" },
	[4] = { "Dubai" },
	[3] = { "Istanbul", "Moscow" },
	[2] = { "Cairo", "Athens" },
	[1] = { "Paris", "Berlin" },
	[0] = { "London" },
	[-1] = { "the Azores" },
	[-2] = { "South Georgia" },
	[-3] = { "Rio", "Buenos Aires" },
	[-4] = { "Puerto Rico", "Halifax" },
	[-5] = { "New York", "Toronto" },
	[-6] = { "Chicago", "Mexico City" },
	[-7] = { "Denver", "Phoenix" },
	[-8] = { "Los Angeles", "Vancouver" },
	[-9] = { "Alaska" },
	[-10] = { "Hawaii" },
	[-11] = { "American Samoa" },
	[-12] = { "Baker Island" },
}

-- The midnight (s, UTC) of the place `offset` hours ahead of UTC.
function Fireworks.midnightOf(offset: number): number
	return Fireworks.MIDNIGHT - offset * 3600
end

Fireworks.FIRST = Fireworks.midnightOf(Fireworks.FIRST_ZONE)
Fireworks.LAST = Fireworks.midnightOf(Fireworks.LAST_ZONE)

-- Every show's midnight, first to last.
function Fireworks.shows(): { number }
	local out = {}
	for o = Fireworks.FIRST_ZONE, Fireworks.LAST_ZONE, -1 do
		table.insert(out, Fireworks.midnightOf(o))
	end
	return out
end

-- The UTC offset whose midnight is `at`, or nil (a test show, or not a show).
function Fireworks.zoneAt(at: number): number?
	local o = (Fireworks.MIDNIGHT - at) / 3600
	if o == math.floor(o) and o <= Fireworks.FIRST_ZONE and o >= Fireworks.LAST_ZONE then
		return o
	end
	return nil
end

-- "NEW YORK" or "NEW YORK AND TORONTO": who rings in the new year at offset o.
function Fireworks.who(o: number?): string?
	local names = o and Fireworks.ZONES[o]
	if not names then
		return nil
	end
	if #names == 1 then
		return names[1]
	end
	return `{names[1]} and {names[2]}`
end

export type State = {
	phase: string, -- "tease" (before the day), "eve" (a show coming today), "show", "over"
	at: number, -- the show's midnight (the next one; or the running one in "show")
	zone: number?, -- its UTC offset (nil for a test show)
	test: boolean,
}

-- What's on at t (s, UTC). test: a test show's midnight (the admin's), which wins while it's near.
function Fireworks.state(t: number, test: number?): State
	if test and t >= test - Fireworks.SOON and t < test + Fireworks.SHOW then
		return { phase = if t >= test then "show" else "eve", at = test, zone = nil, test = true }
	end
	if t >= Fireworks.LAST + Fireworks.SHOW then
		return { phase = "over", at = Fireworks.LAST, zone = Fireworks.LAST_ZONE, test = false }
	end
	if t < Fireworks.FIRST - 6 * 3600 then
		return { phase = "tease", at = Fireworks.FIRST, zone = Fireworks.FIRST_ZONE, test = false }
	end
	-- The show running, else the next one.
	for _, at in Fireworks.shows() do
		if t < at + Fireworks.SHOW then
			return { phase = if t >= at then "show" else "eve", at = at, zone = Fireworks.zoneAt(at), test = false }
		end
	end
	return { phase = "over", at = Fireworks.LAST, zone = Fireworks.LAST_ZONE, test = false }
end

-- How dark the show makes the sky at t for a show at `at`: 0..1, eased in before and out after.
function Fireworks.night(t: number, at: number): number
	local into = t - (at - Fireworks.NIGHT_LEAD)
	local outOf = (at + Fireworks.SHOW + Fireworks.NIGHT_FADE) - t
	local k = math.clamp(math.min(into, outOf) / Fireworks.NIGHT_FADE, 0, 1)
	return k * k * (3 - 2 * k)
end

-- A count of whole seconds as "2:05:09", "5:09" or "9".
function Fireworks.clock(s: number): string
	s = math.max(0, math.ceil(s))
	local h, m, sec = math.floor(s / 3600), math.floor(s / 60) % 60, s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

-- The tower's board at t: its big line and the small one over it.
function Fireworks.board(t: number, test: number?): (string, string)
	local s = Fireworks.state(t, test)
	if s.phase == "show" then
		return `{Fireworks.YEAR}`, "HAPPY NEW YEAR!"
	elseif s.phase == "over" then
		return `{Fireworks.YEAR}`, "HAPPY NEW YEAR!"
	end
	local left = s.at - t
	if left > 2 * 86400 then
		return `{math.floor(left / 86400)} DAYS`, "FIREWORKS DEC 31"
	elseif left > 86400 then
		return `1 DAY`, "FIREWORKS DEC 31"
	elseif left <= Fireworks.COUNT then
		return `{math.max(1, math.ceil(left))}`, "GET READY!"
	end
	return Fireworks.clock(left), if s.phase == "tease" then "FIRST SHOW IN" else "NEXT SHOW IN"
end

-- ---------- The show ----------
-- A show is a list of shells, each launched from one of the RACKS and bursting at (x, y, z) off
-- the Hub's middle at time t (s after midnight). Made from the show's seed, so every client makes
-- the same list. `budget` (0..1) thins the busy parts for slow devices, never the big moments.

export type Shell = {
	t: number, -- burst time, s after midnight
	rise: number, -- s from the rack to the burst
	kind: string, -- see KINDS
	x: number,
	y: number,
	z: number,
	rack: number,
	color: number, -- index into COLORS
	color2: number,
	size: number, -- 1 = a normal shell's spread
}

Fireworks.KINDS = { "peony", "chrysanthemum", "willow", "ring", "double", "crackle", "palm", "strobe" }
Fireworks.COLORS = {
	"#ff3b4e", -- red
	"#ffc531", -- gold
	"#3d8bff", -- blue
	"#3ddc6a", -- green
	"#b35cff", -- violet
	"#ff5fb4", -- pink
	"#ffffff", -- white
	"#38e8ff", -- cyan
	"#ff8a2a", -- orange
}
Fireworks.GOLD = 2
Fireworks.WHITE = 7

-- Where the rockets go up: four racks on the grass round the square (x, z; studs off the Hub's
-- middle), clear of the roads, the Meet Lot's path and the places round the Hub.
Fireworks.RACKS = {
	{ x = 250, z = 120 },
	{ x = 190, z = -125 },
	{ x = -215, z = -120 },
	{ x = -215, z = 95 },
}

-- A tiny steady random number maker (Park-Miller), the same in Luau, Lune and Roblox.
local function maker(seed: number)
	local s = math.floor(math.abs(seed)) % 2147483646 + 1
	local r = {}
	function r.next(): number
		s = (s * 16807) % 2147483647
		return (s - 1) / 2147483646
	end
	function r.range(a: number, b: number): number
		return a + (b - a) * r.next()
	end
	function r.int(a: number, b: number): number
		return math.min(b, a + math.floor((b - a + 1) * r.next()))
	end
	return r
end
Fireworks._maker = maker

-- The rack nearest a burst over (x, z).
local function rackFor(x: number, z: number): number
	local best, bd = 1, math.huge
	for i, r in Fireworks.RACKS do
		local d = (r.x - x) ^ 2 + (r.z - z) ^ 2
		if d < bd then
			best, bd = i, d
		end
	end
	return best
end

-- The show's shells, sorted by burst time.
function Fireworks.program(seed: number, budget: number?): { Shell }
	local b = math.clamp(budget or 1, 0.2, 1)
	local r = maker(seed)
	local out: { Shell } = {}
	local function add(t: number, kind: string, color: number?, size: number?, spot: { x: number, y: number, z: number }?)
		local x, y, z
		if spot then
			x, y, z = spot.x, spot.y, spot.z
		else
			-- Round the square, high enough to be seen over the arches from anywhere in it.
			local a = r.range(0, math.pi * 2)
			local d = r.range(70, 250)
			x, z = math.cos(a) * d, math.sin(a) * d
			y = r.range(150, 260)
		end
		local c = color or r.int(1, #Fireworks.COLORS)
		local c2 = r.int(1, #Fireworks.COLORS)
		if c2 == c then
			c2 = c % #Fireworks.COLORS + 1
		end
		table.insert(out, {
			t = t,
			rise = 1.6 + y / 260 * 0.9,
			kind = kind,
			x = x,
			y = y,
			z = z,
			rack = rackFor(x, z),
			color = c,
			color2 = c2,
			size = size or r.range(0.85, 1.15),
		})
	end
	local function pick(): string
		return Fireworks.KINDS[r.int(1, #Fireworks.KINDS)]
	end
	-- Midnight: a gold and white crown all round, then the year spelled out over the fountain.
	for k = 0, 7 do
		local a = k * math.pi / 4
		add(0, if k % 2 == 0 then "peony" else "chrysanthemum", if k % 2 == 0 then Fireworks.GOLD else Fireworks.WHITE, 1.25,
			{ x = math.cos(a) * 170, y = 190 + (k % 2) * 30, z = math.sin(a) * 170 })
	end
	-- (The year waits for the HAPPY NEW YEAR card to clear the sky: CHEER seconds.)
	add(Fireworks.CHEER + 0.6, "year", Fireworks.GOLD, 1, { x = 0, y = 210, z = 0 })
	add(Fireworks.CHEER + 3.6, "willow", Fireworks.GOLD, 1.4, { x = 0, y = 240, z = 0 })
	-- The opening: one or two at a time.
	local t = Fireworks.CHEER + 6.5
	while t < 60 do
		add(t, pick())
		if r.next() < 0.35 then
			add(t + r.range(0.1, 0.5), pick())
		end
		t += r.range(1.3, 2.6) / b
	end
	-- The rings: a row of rings in one colour sweeping round.
	for k = 0, 5 do
		local a = k * math.pi / 3 + 0.3
		add(60 + k * 0.45, "ring", 8, 1, { x = math.cos(a) * 150, y = 200, z = math.sin(a) * 150 })
	end
	-- The middle: busier, in twos and threes.
	t = 65
	while t < 135 do
		local n = r.int(1, 3)
		for _ = 1, n do
			add(t + r.range(0, 0.6), pick())
		end
		t += r.range(1.6, 3.0) / b
	end
	-- The year again, in the colours, then the finale.
	add(137, "year", 8, 1, { x = 0, y = 215, z = 0 })
	t = 141
	while t < 163 do
		add(t, pick())
		add(t + 0.2, if r.next() < 0.5 then "crackle" else "peony")
		t += r.range(0.35, 0.7) / b
	end
	-- A golden willow wall all round to end it, crackling as it falls.
	for k = 0, 9 do
		local a = k * math.pi / 5
		add(164 + k * 0.12, "willow", Fireworks.GOLD, 1.35, { x = math.cos(a) * 190, y = 230, z = math.sin(a) * 190 })
	end
	add(167.5, "crackle", Fireworks.WHITE, 1.6, { x = 0, y = 230, z = 0 })
	table.sort(out, function(a, c)
		return a.t < c.t
	end)
	return out
end

-- The points of the year spelled out as a burst (x across, y up; studs at size 1), from a 3x5 dot
-- font, so a shaped burst can put a spark on each.
local DIGITS: { [string]: { string } } = {
	["0"] = { "###", "#.#", "#.#", "#.#", "###" },
	["1"] = { ".#.", "##.", ".#.", ".#.", "###" },
	["2"] = { "###", "..#", "###", "#..", "###" },
	["3"] = { "###", "..#", "###", "..#", "###" },
	["4"] = { "#.#", "#.#", "###", "..#", "..#" },
	["5"] = { "###", "#..", "###", "..#", "###" },
	["6"] = { "###", "#..", "###", "#.#", "###" },
	["7"] = { "###", "..#", ".#.", ".#.", ".#." },
	["8"] = { "###", "#.#", "###", "#.#", "###" },
	["9"] = { "###", "#.#", "###", "..#", "###" },
}
function Fireworks.yearPoints(text: string?, step: number?): { { x: number, y: number } }
	local s = text or tostring(Fireworks.YEAR)
	local d = step or 9
	local out = {}
	local n = #s
	local width = n * 4 - 1
	for i = 1, n do
		local rows = DIGITS[string.sub(s, i, i)]
		if rows then
			for row = 1, 5 do
				for col = 1, 3 do
					if string.sub(rows[row], col, col) == "#" then
						local gx = (i - 1) * 4 + (col - 1)
						local cx, cy = (gx - (width - 1) / 2) * d, (3 - row) * d
						-- Four sparks a dot, so each stroke reads as a solid line.
						for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
							table.insert(out, { x = cx + o[1] * d / 4, y = cy + o[2] * d / 4 })
						end
					end
				end
			end
		end
	end
	return out
end

-- ---------- The Countdown Tower (Roblox only) ----------
-- A gold and navy lattice mast standing on the fountain's crown, a four-sided countdown board
-- half way up, a glitter ball that drops down the mast in the last minute, the year in lights on
-- top, and strings of bulbs from the top down to the lamp ring. server/World builds it on the
-- fountain while the tower is up (before DRESS_TO); client/Fireworks fills the board in and drops
-- the ball.

Fireworks.BOARD_TAG = "FireworksBoard"
Fireworks.TOWER = {
	base = 35.6, -- the crown's top (the fountain, shrunk, over the square's paving)
	mast = 74, -- the mast's height above that
	boardY = 32, -- the board's middle, up the mast
	boardW = 24,
	boardH = 12,
	ballTop = 66, -- the ball's resting place (up the mast) and where it falls to
	ballFoot = 44,
	ballD = 9,
	drop = 60, -- s the ball takes to fall
	lampR = 104, -- the lamp ring the bulb strings run down to (shared/HubPlaza LAMP_R)
	lampTop = 17.3, -- its lamps' crossarm ((LAMP_TOP + 1.6) * LAMP)
}

-- The ball's height up the mast at t, for the show at `at`.
function Fireworks.ballAt(t: number, at: number): number
	local T = Fireworks.TOWER
	local k = math.clamp(1 - (at - t) / T.drop, 0, 1)
	if t >= at + Fireworks.SHOW then
		k = 0
	end
	return T.ballTop - (T.ballTop - T.ballFoot) * k
end

function Fireworks.build(parent: Instance, top: number): Model
	local T = Fireworks.TOWER
	local m = Instance.new("Model")
	m.Name = "CountdownTower"
	m.Parent = parent
	local NAVY = Color3.fromHex("#1c3f94")
	local NAVY_DARK = Color3.fromHex("#13285e")
	local GOLD = Color3.fromHex("#ffc531")
	local GOLD_DARK = Color3.fromHex("#d8901c")
	local INK = Color3.fromHex("#0b1530")
	local base = top + T.base
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CanCollide = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if opts then
			for k, v in opts do
				(p :: any)[k] = v
			end
		end
		p.Parent = m
		return p
	end
	local UP = CFrame.Angles(0, 0, math.pi / 2)
	local function drum(name: string, d: number, h: number, y: number, color: Color3, opts: { [string]: any }?): Part
		local p = part(name, Vector3.new(h, d, d), CFrame.new(0, y + h / 2, 0) * UP, color, opts)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local function rod(name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: { [string]: any }?): Part
		local p = part(name, Vector3.new(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, opts)
		return p
	end
	local function ball(name: string, d: number, at: Vector3, color: Color3, opts: { [string]: any }?): Part
		local p = part(name, Vector3.new(d, d, d), CFrame.new(at), color, opts)
		p.Shape = Enum.PartType.Ball
		return p
	end
	local metal = { Material = Enum.Material.Metal }
	-- The foot: a stepped gold collar clasping the crown's orb.
	drum("Collar", 7, 1.2, base - 1.4, GOLD_DARK, metal)
	drum("Collar", 5.6, 1.6, base - 0.2, NAVY_DARK)
	drum("Collar", 6.4, 0.6, base + 1.4, GOLD, metal)
	-- The mast: four legs, gold bands every SEG studs and crossed braces between them.
	local W = 3.4
	local SEG = 7.4
	local top_ = base + 2 + T.mast
	local legs = {}
	for k, s in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
		local foot = Vector3.new(s[1] * W / 2, base + 2, s[2] * W / 2)
		local head = Vector3.new(s[1] * W / 2 * 0.7, top_, s[2] * W / 2 * 0.7)
		legs[k] = { foot, head }
		rod("Leg", foot, head, 0.7, NAVY, metal)
	end
	local function legAt(k: number, y: number): Vector3
		local l = legs[k]
		local f = (y - l[1].Y) / (l[2].Y - l[1].Y)
		return l[1]:Lerp(l[2], f)
	end
	local y = base + 2
	local n = 0
	-- (No band where the board's box or the ball's stop wraps the mast: it would sit inside them.)
	local function covered(at: number): boolean
		local by0 = base + T.boardY
		local stop = base + T.ballFoot - T.ballD / 2 - 0.6
		return (at > by0 - T.boardH / 2 - 2.8 and at < by0 + T.boardH / 2 + 2.2) or math.abs(at - stop) < 0.8
	end
	while y + SEG <= top_ + 0.01 do
		n += 1
		for k = 1, 4 do
			local a, b = legAt(k, y + SEG), legAt(k % 4 + 1, y + SEG)
			if not covered(y + SEG) then
				rod("Band", a, b, 0.5, GOLD, metal)
			end
			local c, d = legAt(k, y), legAt(k % 4 + 1, y + SEG)
			rod("Brace", c, d, 0.32, if n % 2 == 0 then NAVY else NAVY_DARK, metal)
		end
		y += SEG
	end
	-- The board: a navy box round the mast with a gold frame and a glowing screen on each side.
	local by = base + T.boardY
	local bw, bh = T.boardW, T.boardH
	part("BoardBox", Vector3.new(bw - 1, bh, bw - 1), CFrame.new(0, by, 0), NAVY_DARK, { CastShadow = true })
	part("BoardCap", Vector3.new(bw + 1.2, 1.2, bw + 1.2), CFrame.new(0, by + bh / 2 + 0.6, 0), GOLD, metal)
	part("BoardCap", Vector3.new(bw - 0.6, 0.8, bw - 0.6), CFrame.new(0, by + bh / 2 + 1.6, 0), NAVY)
	part("BoardFoot", Vector3.new(bw + 1.2, 1.2, bw + 1.2), CFrame.new(0, by - bh / 2 - 0.6, 0), GOLD, metal)
	part("BoardFoot", Vector3.new(bw - 3, 1.4, bw - 3), CFrame.new(0, by - bh / 2 - 1.9, 0), NAVY)
	for k = 0, 3 do
		local face = CFrame.new(0, by, 0) * CFrame.Angles(0, k * math.pi / 2, 0)
		-- The corner posts and the gold rim round the screen.
		part("BoardPost", Vector3.new(1.4, bh + 1.4, 1.4), face * CFrame.new(bw / 2 - 0.2, 0, bw / 2 - 0.2), GOLD_DARK, metal)
		part("BoardRim", Vector3.new(bw - 1.6, 0.7, 0.6), face * CFrame.new(0, bh / 2 - 0.6, bw / 2 - 0.1), GOLD, metal)
		part("BoardRim", Vector3.new(bw - 1.6, 0.7, 0.6), face * CFrame.new(0, -bh / 2 + 0.6, bw / 2 - 0.1), GOLD, metal)
		local screen = part("Screen", Vector3.new(bw - 2.6, bh - 2.2, 0.2), face * CFrame.new(0, 0, bw / 2 - 0.35), INK)
		local g = Instance.new("SurfaceGui")
		g.Name = "Board"
		g.Face = Enum.NormalId.Back
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 24
		g.LightInfluence = 0
		g.Brightness = 1.6
		g.MaxDistance = 1400
		g.Parent = screen
		local bg = Instance.new("Frame")
		bg.Name = "Glow"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BorderSizePixel = 0
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.Parent = g
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#2a1460")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#0f1d4d")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#081230")),
		})
		grad.Parent = bg
		local function label(name: string, text: string, y0: number, h: number, color: Color3, stroke: number): TextLabel
			local t = Instance.new("TextLabel")
			t.Name = name
			t.BackgroundTransparency = 1
			t.Position = UDim2.fromScale(0.05, y0)
			t.Size = UDim2.fromScale(0.9, h)
			t.Font = Enum.Font.LuckiestGuy
			t.Text = text
			t.TextScaled = true
			t.TextColor3 = color
			t.TextStrokeColor3 = INK
			t.TextStrokeTransparency = stroke
			t.Parent = g
			pcall(function()
				local SignText = require(script.Parent:WaitForChild("SignText")) :: any
				SignText.mark(t, "LuckiestGuy")
			end)
			return t
		end
		local small = label("Small", "FIREWORKS DEC 31", 0.08, 0.26, Color3.fromHex("#ffd23f"), 0.2)
		local big = label("Big", "NEW YEAR", 0.36, 0.56, Color3.new(1, 1, 1), 0)
		for _, l in { small, big } do
			pcall(function()
				game:GetService("CollectionService"):AddTag(l, Fireworks.BOARD_TAG)
			end)
		end
		-- Bulbs along the board's top and foot rims.
		for i = 0, 8 do
			local x = -bw / 2 + 2 + i * (bw - 4) / 8
			for _, yy in { bh / 2 + 0.6, -bh / 2 - 0.6 } do
				ball("Bulb", 0.7, (face * CFrame.new(x, yy, bw / 2 + 0.5)).Position, if i % 2 == 0 then GOLD else Color3.fromHex("#fff3c4"), { Material = Enum.Material.Neon })
			end
		end
	end
	-- The ball's track: two gold rails down the mast's faces, a stop under the ball's foot.
	part("BallStop", Vector3.new(W + 2.4, 0.8, W + 2.4), CFrame.new(0, base + T.ballFoot - T.ballD / 2 - 0.6, 0), GOLD, metal)
	-- The glitter ball: a mirror sphere ringed with glowing facets. Client/Fireworks moves it.
	local bc = Vector3.new(0, base + T.ballTop, 0)
	local glitter = Instance.new("Model")
	glitter.Name = "Ball"
	glitter.Parent = m
	local core = ball("BallCore", T.ballD, bc, Color3.fromHex("#dfe8ff"), { Material = Enum.Material.Foil, Reflectance = 0.35 })
	core.Parent = glitter
	glitter.PrimaryPart = core
	for row = -2, 2 do
		local ry = row * math.pi / 7
		local count = math.max(4, math.floor(10 * math.cos(ry)))
		for i = 0, count - 1 do
			local a = i * math.pi * 2 / count + row * 0.3
			local dir = Vector3.new(math.cos(a) * math.cos(ry), math.sin(ry), math.sin(a) * math.cos(ry))
			local at = bc + dir * (T.ballD / 2)
			local facet = part("Facet", Vector3.new(1.3, 1.3, 0.3), CFrame.lookAt(at, at + dir), Fireworks.facetColor(row, i), { Material = Enum.Material.Neon })
			facet.Parent = glitter
		end
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#cfe0ff")
	light.Range = 26
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = core
	-- The top: a navy cap, then the year in lights on all four sides, then a gold star.
	part("Crown", Vector3.new(W + 2, 1.2, W + 2), CFrame.new(0, top_ + 0.6, 0), GOLD, metal)
	local YW, YH = 13, 6.6
	local yearY = top_ + 1.2 + 0.8 + YH / 2
	part("YearFoot", Vector3.new(YW + 1, 0.8, YW + 1), CFrame.new(0, yearY - YH / 2 - 0.4, 0), GOLD, metal)
	part("YearBox", Vector3.new(YW - 0.8, YH, YW - 0.8), CFrame.new(0, yearY, 0), NAVY_DARK, { CastShadow = true })
	for k = 0, 3 do
		local face = CFrame.new(0, yearY, 0) * CFrame.Angles(0, k * math.pi / 2, 0)
		part("YearPost", Vector3.new(1, YH + 0.6, 1), face * CFrame.new(YW / 2 - 0.2, 0, YW / 2 - 0.2), GOLD_DARK, metal)
		local sign = part("YearSign", Vector3.new(YW - 1.4, YH - 0.6, 0.2), face * CFrame.new(0, 0, YW / 2 - 0.35), INK)
		local g = Instance.new("SurfaceGui")
		g.Name = "Year"
		g.Face = Enum.NormalId.Back
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 24
		g.LightInfluence = 0
		g.Brightness = 2
		g.MaxDistance = 1800
		g.Parent = sign
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.04, 0.08)
		t.Size = UDim2.fromScale(0.92, 0.84)
		t.Font = Enum.Font.LuckiestGuy
		t.Text = tostring(Fireworks.YEAR)
		t.TextScaled = true
		t.TextColor3 = Color3.fromHex("#ffd23f")
		t.TextStrokeColor3 = Color3.fromHex("#7a3b00")
		t.TextStrokeTransparency = 0
		t.Parent = g
		pcall(function()
			local SignText = require(script.Parent:WaitForChild("SignText")) :: any
			SignText.mark(t, "LuckiestGuy")
		end)
		-- A row of bulbs along the box's top edge.
		for i = 0, 5 do
			local bx = -YW / 2 + 1.6 + i * (YW - 3.2) / 5
			ball("Bulb", 0.6, (face * CFrame.new(bx, YH / 2 + 0.15, YW / 2 - 0.1)).Position, if i % 2 == 0 then GOLD else Color3.fromHex("#fff3c4"), { Material = Enum.Material.Neon })
		end
	end
	part("YearCap", Vector3.new(YW + 1, 0.8, YW + 1), CFrame.new(0, yearY + YH / 2 + 0.4, 0), GOLD, metal)
	part("YearCap", Vector3.new(YW - 3, 0.8, YW - 3), CFrame.new(0, yearY + YH / 2 + 1.2, 0), NAVY)
	yearY += YH / 2 - 3.6 -- (the star's spike starts on the cap)
	-- The star: two crossed flat stars of neon on a gold spike.
	rod("Spike", Vector3.new(0, yearY + 4.8, 0), Vector3.new(0, yearY + 9.5, 0), 0.6, GOLD, metal)
	local starAt = Vector3.new(0, yearY + 11, 0)
	for k = 0, 4 do
		local a = k * math.pi * 2 / 5
		for _, turn in { 0, math.pi / 2 } do
			local cf = CFrame.new(starAt) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, a)
			part("Star", Vector3.new(1.1, 3.4, 0.5), cf * CFrame.new(0, 1.7, 0), Color3.fromHex("#ffe27a"), { Material = Enum.Material.Neon })
		end
	end
	ball("StarHeart", 1.8, starAt, Color3.fromHex("#fff6cf"), { Material = Enum.Material.Neon })
	-- Strings of bulbs from under the board down to each lamp on the ring, sagging a little.
	local from = by - bh / 2 - 2.4
	for k = 0, 7 do
		local a = k * math.pi / 4 + math.pi / 8
		local to = Vector3.new(math.cos(a) * T.lampR, top + T.lampTop, math.sin(a) * T.lampR)
		local start = Vector3.new(math.cos(a) * 3, from, math.sin(a) * 3)
		local steps = 16
		local prev = start
		for i = 1, steps do
			local f = i / steps
			local p = start:Lerp(to, f) - Vector3.new(0, math.sin(f * math.pi) * 6, 0)
			rod("Wire", prev, p, 0.18, INK)
			if i < steps then
				ball("StringBulb", 0.9, p - Vector3.new(0, 0.5, 0), Color3.fromHex(Fireworks.COLORS[(i + k) % 6 + 1]), { Material = Enum.Material.Neon })
			end
			prev = p
		end
	end
	return m
end

-- A fireworks rack on the grass at (x, groundTop, z): a pallet of mortar tubes in a steel frame,
-- a firing box with its cable, sandbags, and a roped-off ring of posts with a warning sign.
function Fireworks.buildRack(parent: Instance, x: number, z: number, groundTop: number, i: number): Model
	local m = Instance.new("Model")
	m.Name = "FireworksRack"
	m:SetAttribute("Rack", i)
	m.Parent = parent
	local face = math.atan2(x, z) -- its front (-Z) toward the Hub
	local root = CFrame.new(x, groundTop, z) * CFrame.Angles(0, face, 0)
	local function part(name: string, size: Vector3, cf: CFrame, color: string, opts: { [string]: any }?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = root * cf
		p.Color = Color3.fromHex(color)
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if opts then
			for k, v in opts do
				(p :: any)[k] = v
			end
		end
		p.Parent = m
		return p
	end
	local wood = { Material = Enum.Material.WoodPlanks }
	local metal = { Material = Enum.Material.Metal }
	-- The pallet: three runners and a deck of boards.
	for _, rx in { -4.2, 0, 4.2 } do
		part("Runner", Vector3.new(1.2, 0.8, 7.6), CFrame.new(rx, 0.4, 0), "#8a5a33", wood)
	end
	for k = 0, 6 do
		part("Deck", Vector3.new(10.4, 0.35, 0.95), CFrame.new(0, 0.98, -3.3 + k * 1.1), if k % 2 == 0 then "#c7914f" else "#b98446", wood)
	end
	-- The steel frame holding the tubes, a little tilted toward the sky over the square.
	part("Frame", Vector3.new(10, 0.4, 0.4), CFrame.new(0, 3.6, -3), "#4a5560", metal)
	part("Frame", Vector3.new(10, 0.4, 0.4), CFrame.new(0, 3.6, 3), "#4a5560", metal)
	for _, fx in { -4.8, 4.8 } do
		part("Frame", Vector3.new(0.4, 0.4, 6.4), CFrame.new(fx, 3.6, 0), "#4a5560", metal)
		for _, fz in { -3, 3 } do
			part("Post", Vector3.new(0.4, 2.5, 0.4), CFrame.new(fx, 2.35, fz), "#4a5560", metal)
		end
	end
	-- Twelve mortar tubes: green and red, each with a dark mouth and a fuse lead.
	local n = 0
	for row = 0, 2 do
		for col = 0, 3 do
			n += 1
			local at = CFrame.new(-3.3 + col * 2.2, 1.16, -2 + row * 2) * CFrame.Angles(math.rad(-6), 0, 0)
			local h = 4.6
			local tube = part("Tube", Vector3.new(h, 1.7, 1.7), at * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), if n % 3 == 0 then "#b8323b" else "#2f6b47")
			tube.Shape = Enum.PartType.Cylinder
			local lip = part("TubeLip", Vector3.new(0.3, 1.95, 1.95), at * CFrame.new(0, h, 0) * CFrame.Angles(0, 0, math.pi / 2), "#d9d2c0")
			lip.Shape = Enum.PartType.Cylinder
			local mouth = part("TubeMouth", Vector3.new(0.12, 1.3, 1.3), at * CFrame.new(0, h + 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2), "#141414")
			mouth.Shape = Enum.PartType.Cylinder
			part("Band", Vector3.new(1.8, 0.25, 1.8), at * CFrame.new(0, 1.4, 0), "#f0e6c8")
		end
	end
	-- The firing box on a crate in front, its cable snaking to the rack.
	part("Crate", Vector3.new(2.4, 2, 2.4), CFrame.new(-6.8, 1, -3.4), "#a8743f", wood)
	part("FireBox", Vector3.new(1.8, 1.1, 1.2), CFrame.new(-6.8, 2.55, -3.4), "#d6322e", metal)
	part("FireKey", Vector3.new(0.3, 0.3, 0.5), CFrame.new(-6.4, 2.8, -4.05), "#ffd23f", { Material = Enum.Material.Neon })
	part("FireLamp", Vector3.new(0.35, 0.35, 0.2), CFrame.new(-7.2, 2.8, -4.05), "#3ddc6a", { Material = Enum.Material.Neon })
	for k = 0, 3 do
		part("Cable", Vector3.new(1.4, 0.2, 0.2), CFrame.new(-7.3 + k * 0.55, 0.12, -1.7 + (k % 2) * 0.4) * CFrame.Angles(0, 0.4 + k * 0.35, 0), "#1c1c1c")
	end
	-- Sandbags round the pallet's foot.
	for k, spot in { { -5.8, 2.4 }, { 5.8, 2.4 }, { 5.8, -2.4 }, { 0, 4.6 }, { -2.6, 4.6 }, { 2.6, 4.6 } } do
		local bag = part("Sandbag", Vector3.new(2.4, 0.9, 1.3), CFrame.new(spot[1], 0.45, spot[2]) * CFrame.Angles(0, (k % 3 - 1) * 0.25, 0), "#c9b27c", { Material = Enum.Material.Fabric })
		bag.Shape = Enum.PartType.Block
	end
	-- A ring of posts with red and white rope, and the warning sign facing the Hub.
	local R = 11
	local posts: { Vector3 } = {}
	for k = 0, 7 do
		local a = k * math.pi / 4
		local px, pz = math.cos(a) * R, math.sin(a) * R
		part("RopePost", Vector3.new(0.6, 3.4, 0.6), CFrame.new(px, 1.7, pz), "#e9e2d0")
		part("PostCap", Vector3.new(0.8, 0.4, 0.8), CFrame.new(px, 3.5, pz), "#d6322e")
		posts[k + 1] = Vector3.new(px, 3, pz)
	end
	for k = 1, 8 do
		local a, b = posts[k], posts[k % 8 + 1]
		local mid = (a + b) / 2 - Vector3.new(0, 0.35, 0)
		for _, seg in { { a, mid }, { mid, b } } do
			local len = (seg[2] - seg[1]).Magnitude
			part("Rope", Vector3.new(0.22, 0.22, len), CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2]), if k % 2 == 0 then "#d6322e" else "#f4efe2")
		end
	end
	local signAt = CFrame.new(0, 0, -R - 0.6)
	part("SignLeg", Vector3.new(0.4, 4.2, 0.4), signAt * CFrame.new(-2.2, 2.1, 0.35), "#4a5560", metal)
	part("SignLeg", Vector3.new(0.4, 4.2, 0.4), signAt * CFrame.new(2.2, 2.1, 0.35), "#4a5560", metal)
	local sign = part("Sign", Vector3.new(5.6, 2.8, 0.2), signAt * CFrame.new(0, 4.3, -0.1) * CFrame.Angles(0, math.pi, 0), "#ffd23f")
	part("SignRim", Vector3.new(6, 3.2, 0.15), signAt * CFrame.new(0, 4.3, 0.05), "#1c1c1c")
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.4
	g.MaxDistance = 200
	g.Parent = sign
	for _, row in { { "FIREWORKS", 0.06, 0.5, "#c81e3c" }, { "KEEP BACK", 0.56, 0.36, "#1c1c1c" } } do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.05, row[2] :: number)
		t.Size = UDim2.fromScale(0.9, row[3] :: number)
		t.Font = Enum.Font.LuckiestGuy
		t.Text = row[1] :: string
		t.TextScaled = true
		t.TextColor3 = Color3.fromHex(row[4] :: string)
		t.Parent = g
		pcall(function()
			local SignText = require(script.Parent:WaitForChild("SignText")) :: any
			SignText.mark(t, "LuckiestGuy")
		end)
	end
	return m
end

-- The launch pad where any player sets off a rocket of their own (server/FireworksWatch, client
-- Fireworks.launchOwn): beside rack 1, its front toward the Hub. E (or the tap button) on the
-- control post fires.
Fireworks.LAUNCH_REMOTE = "FireworksLaunch"
Fireworks.LAUNCH_PROMPT = "FireworksLaunch"
Fireworks.LAUNCH_WAIT = 12 -- s between one player's rockets
Fireworks.PAD = { rack = 1, x = 22, z = -2 } -- in rack 1's frame (its -Z toward the Hub)

-- Where the pad stands (flat x, z) and which way it faces (as the rack: its -Z toward the Hub).
function Fireworks.padAt(): (number, number, number)
	local r = Fireworks.RACKS[Fireworks.PAD.rack]
	local face = math.atan2(r.x, r.z)
	local px, pz = Fireworks.PAD.x, Fireworks.PAD.z
	return r.x + px * math.cos(face) + pz * math.sin(face), r.z - px * math.sin(face) + pz * math.cos(face), face
end

function Fireworks.padRoot(groundTop: number): CFrame
	local x, z, face = Fireworks.padAt()
	return CFrame.new(x, groundTop, z) * CFrame.Angles(0, face, 0)
end

function Fireworks.buildPad(parent: Instance, groundTop: number): Model
	local m = Instance.new("Model")
	m.Name = "FireworksPad"
	m.Parent = parent
	local root = Fireworks.padRoot(groundTop)
	local function part(name: string, size: Vector3, cf: CFrame, color: string, opts: { [string]: any }?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = root * cf
		p.Color = Color3.fromHex(color)
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if opts then
			for k, v in opts do
				(p :: any)[k] = v
			end
		end
		p.Parent = m
		return p
	end
	local metal = { Material = Enum.Material.Metal }
	local up = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up
	-- The round concrete pad, a yellow and black hazard band round its rim.
	part("Pad", Vector3.new(0.7, 10, 10), CFrame.new(0, 0.35, 0) * up, "#8d939a", { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Concrete })
	for k = 0, 19 do
		local a = k / 20 * math.pi * 2
		part("Hazard", Vector3.new(1.45, 0.08, 0.7), CFrame.new(math.sin(a) * 4.45, 0.72, math.cos(a) * 4.45) * CFrame.Angles(0, a, 0), if k % 2 == 0 then "#ffc61a" else "#1e1e1e")
	end
	-- The launch tube on its steel stand: red, gold bands, black mouth.
	part("Stand", Vector3.new(2.6, 0.5, 2.6), CFrame.new(0, 0.95, 0), "#4a5560", metal)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part("Brace", Vector3.new(0.25, 1.6, 0.25), CFrame.new(sx * 0.95, 1.85, sz * 0.95) * CFrame.Angles(-sz * 0.3, 0, sx * 0.3), "#3a434d", metal)
		end
	end
	part("Tube", Vector3.new(3.4, 1.5, 1.5), CFrame.new(0, 2.9, 0) * up, "#c81e3c", { Shape = Enum.PartType.Cylinder })
	for _, by in { 1.7, 3.0, 4.35 } do
		part("Band", Vector3.new(0.22, 1.62, 1.62), CFrame.new(0, by, 0) * up, "#e8b33a", { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	end
	part("Mouth", Vector3.new(0.06, 1.2, 1.2), CFrame.new(0, 4.6, 0) * up, "#141414", { Shape = Enum.PartType.Cylinder })
	-- The control post in front, toward the Hub: a big red button under a yellow guard.
	local post = part("ControlPost", Vector3.new(1.6, 3, 1.3), CFrame.new(0, 1.5, -7), "#2b3440", metal)
	part("PostFoot", Vector3.new(2.2, 0.3, 1.9), CFrame.new(0, 0.15, -7), "#3a434d", metal)
	part("PostTop", Vector3.new(1.9, 0.35, 1.6), CFrame.new(0, 3.15, -7), "#ffc61a")
	part("Button", Vector3.new(1, 1, 1), CFrame.new(0, 3.35, -7), "#ff2d3d", { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	part("ButtonRim", Vector3.new(0.12, 1.25, 1.25), CFrame.new(0, 3.36, -7) * up, "#1e1e1e", { Shape = Enum.PartType.Cylinder })
	-- The cable from the post to the tube, along the ground.
	part("Cable", Vector3.new(0.18, 0.18, 6.2), CFrame.new(0.5, 0.8, -3.9), "#151515")
	-- The sign beside the post, facing the Hub.
	local signAt = CFrame.new(7.6, 0, -2.5)
	part("SignLeg", Vector3.new(0.35, 4.6, 0.35), signAt * CFrame.new(-2.3, 2.3, 0.3), "#4a5560", metal)
	part("SignLeg", Vector3.new(0.35, 4.6, 0.35), signAt * CFrame.new(2.3, 2.3, 0.3), "#4a5560", metal)
	local sign = part("Sign", Vector3.new(5.6, 2.6, 0.2), signAt * CFrame.new(0, 4.4, -0.1) * CFrame.Angles(0, math.pi, 0), "#1b2a52")
	part("SignRim", Vector3.new(6, 3, 0.15), signAt * CFrame.new(0, 4.4, 0.05), "#e8b33a")
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0.3
	g.MaxDistance = 200
	g.Parent = sign
	for _, row in { { "LAUNCH A ROCKET", 0.08, 0.52, "#ffd54a" }, { "IN YOUR CAR'S COLOUR", 0.62, 0.28, "#ffffff" } } do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.05, row[2] :: number)
		t.Size = UDim2.fromScale(0.9, row[3] :: number)
		t.Font = Enum.Font.LuckiestGuy
		t.Text = row[1] :: string
		t.TextScaled = true
		t.TextColor3 = Color3.fromHex(row[4] :: string)
		t.Parent = g
		pcall(function()
			local SignText = require(script.Parent:WaitForChild("SignText")) :: any
			SignText.mark(t, "LuckiestGuy")
		end)
	end
	-- E (or the tap button) on the post fires; the rocket leaves from the tube's mouth.
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Fireworks.LAUNCH_PROMPT
	prompt.ActionText = "Launch rocket"
	prompt.ObjectText = "Fireworks"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt:SetAttribute("LaunchAt", (root * CFrame.new(0, 4.8, 0)).Position)
	pcall(function()
		prompt:AddTag("FunPrompt")
	end)
	prompt.Parent = post
	return m
end

-- Puts the New Year's dressing up round the Hub (server/World): the tower on the fountain's crown
-- (whose jet stops while it stands) and the four racks. Returns what undress takes down.
function Fireworks.dress(hub: Instance, top: number): { Instance }
	local out: { Instance } = {}
	table.insert(out, Fireworks.build(hub, top))
	for i, r in Fireworks.RACKS do
		table.insert(out, Fireworks.buildRack(hub, r.x, r.z, top - 0.6, i))
	end
	table.insert(out, Fireworks.buildPad(hub, top - 0.6))
	local orb = hub:FindFirstChild("Orb", true)
	if orb then
		for _, d in orb:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				d.Enabled = false
				d:SetAttribute("FireworksOff", true)
			end
		end
	end
	return out
end

function Fireworks.undress(hub: Instance, dressed: { Instance })
	for _, d in dressed do
		d:Destroy()
	end
	for _, d in hub:GetDescendants() do
		if d:IsA("ParticleEmitter") and d:GetAttribute("FireworksOff") then
			d.Enabled = true
		end
	end
end

-- The glitter ball's facets: mostly icy white, with a scatter of the show's colours.
function Fireworks.facetColor(row: number, i: number): Color3
	local c = (row * 7 + i * 3) % 5
	if c == 0 then
		return Color3.fromHex("#ff7ad1")
	elseif c == 2 then
		return Color3.fromHex("#7fd6ff")
	end
	return Color3.fromHex("#f4f8ff")
end

return Fireworks
