--!strict
-- The films on the secrets' prize cards: for each, a stretch of the place itself built in 3D (from
-- the same pieces as the real one), the drive its car makes through it (shared/CardDrive works out
-- the driving) and the shots it's filmed in. client/CardFilm builds and plays them.
--
-- A set is sections, each a list of pieces in shared/IslandKit's shape in a frame of its own
-- ({ x, y, z, yaw, tilt }: v runs along the road, u to its left). Plain arithmetic, so the tests and
-- the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local CardDrive = shared("CardDrive")
local Kit = shared("IslandKit")

local CardFilms = {}

type Piece = { [string]: any }
type Out = { Piece }
export type Section = { x: number, y: number, z: number, yaw: number, tilt: number, pieces: Out }
-- A car standing by the road (its model's name, as client/WorldLife knows it).
export type Parked = { model: string, color: string?, x: number, y: number, z: number, yaw: number }
export type Film = {
	id: string,
	car: string,
	drive: any, -- CardDrive.Drive
	shots: { any }, -- CardDrive.Shot
	more: { any }?, -- the drives after it (CardDrive.Leg), elsewhere in the same set
	set: () -> ({ Section }, { Parked }?),
	look: { [string]: any }, -- its light (client/DayNight Indoor), or `phase`, a time of the real day; see `lit`
	beam: string?, -- its headlights' colour, where it's dark
	key: number?, -- how bright a lamp the film crew holds off the camera's side of it, in the dark
	sparks: boolean?, -- off the rails
	smoke: string?, -- the colour of its tyre smoke
	spray: boolean?, -- it throws that up all the time (water, sand, snow), not only as it slides
	trail: string?, -- of what it leaves in the air
}

local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash
local near = { lod = "near" }

-- A section standing on the road at `s`, square to it.
local function at(path: any, s: number, tilt: number?): Section
	local p, t = CardDrive.on(path, s)
	return { x = p.x, y = p.y, z = p.z, yaw = math.atan2(t.x, t.z), tilt = tilt or 0, pieces = {} }
end

CardFilms.FILMS = {} :: { [string]: Film }

-- The rest are in modules of their own (each called with this one, and giving a film), loaded only
-- when their card comes up.
CardFilms.MORE = { emberforge = "CardFilmsDeep", breakaway = "CardFilmsBreak", stoneserpent = "CardFilmsDeep", canarydeep = "CardFilmsDeep", nightmuseum = "CardFilmsDeep", clifflab = "CardFilmsDeep", fathom = "CardFilmsDeep", icecave = "CardFilmsLand", funland = "CardFilmsLand", manor = "CardFilmsLand", skyframe = "CardFilmsLand", cove = "CardFilmsLand", bunker = "CardFilmsLand", sewer = "CardFilmsUnder", gus = "CardFilmsUnder", cata4 = "CardFilmsUnder", sandglass = "CardFilmsUnder", museum = "CardFilmsNight", midnight = "CardFilmsNight", phantom = "CardFilmsNight", circle = "CardFilmsNight", lantern = "CardFilmsNight", blackgull = "CardFilmsNight", cityKey = "CardFilmsNight", cometvault = "CardFilmsNight", temple = "CardFilmsNight" } :: { [string]: string }
function CardFilms.get(id: string): Film?
	local f = CardFilms.FILMS[id]
	if not f and CardFilms.MORE[id] then
		f = shared(CardFilms.MORE[id])(CardFilms)[id]()
		CardFilms.FILMS[id] = f
	end
	if f then
		CardFilms.lit(f.look)
	end
	return f
end
-- What a film's light has when it doesn't say. Roblox lights lamps seconds late round a camera that
-- has just got somewhere, so no film leans on them: indoors, a soft sun comes down through the
-- roof (its set throws no shadows, only the car does), by night the moon's a bit stronger than the
-- game's own, and either is there from the first frame. The lamps only add their pools of colour.
--   sun, sunPower, sunDir: the light that's always there; moon: how much stronger than the game's
--   lift: how far the whole picture's opened up, in stops; early: and how much more till the lamps
--   have swelled up; lamps: how much of their own brightness the set's lamps and the crew's have
function CardFilms.lit(look: { [string]: any })
	if look.done then
		return
	end
	look.done = true
	look.lift = look.lift or 0
	if look.phase then
		look.early = look.early or 0
		look.lamps = look.lamps or 0.55
		look.night = look.phase > 0.35 and look.phase < 0.65
		look.moon = look.moon or (if look.night then 1.35 else 1)
		return
	end
	look.early = look.early or 0.4
	look.lamps = look.lamps or 0.45
	look.sun = look.sun or "#ffefdc"
	look.sunPower = look.sunPower or 2
	look.sunDir = look.sunDir or { 0.45, 0.84, 0.3 }
	look.brightness = look.sunPower * 0.75
	look.open = true
end
function CardFilms.has(id: string): boolean
	return CardFilms.FILMS[id] ~= nil or CardFilms.MORE[id] ~= nil
end
function CardFilms.legs(f: Film): { any }
	local legs = { { drive = f.drive, shots = f.shots } }
	for _, q in f.more or {} do
		table.insert(legs, q)
	end
	return legs
end

-- Which of a set's pieces (and parked cars) a film ever sees bigger than `small` of its picture's
-- height, `aspect` its width to its height: the rest needn't be built. `rest` is called often.
function CardFilms.seen(film: any, sections: { Section }, cars: { Parked }?, aspect: number, small: number, rest: (() -> ())?): ({ Section }, { Parked })
	local pause = rest or function() end
	local views = {}
	for i = 1, #film.view, 8 do
		local v = film.view[i]
		local fwd = vector.normalize(v.a - v.p)
		local right = vector.normalize(vector.cross(fwd, vector.create(0, 1, 0)))
		-- (The card shows more of it above and below the picture itself, and the camera shakes a little.)
		local half = math.tan(math.rad(v.fov) / 2)
		local th, tw = half * 1.62 + 0.02, half * aspect * 1.05 + 0.02
		local turn = math.abs(math.sin(v.tilt))
		table.insert(views, { p = v.p, f = fwd, r = right, u = vector.cross(right, fwd), th = th + turn * tw, tw = tw + turn * th })
	end
	local function shows(o: vector, r: number, mid: number): boolean
		for _, v in views do
			local d = o - v.p
			local z = vector.dot(d, v.f)
			if z > -r and mid > small * 1.3 * v.th * math.max(z - r, 0.5) then
				local reach = math.max(z, 0) + r
				if math.abs(vector.dot(d, v.r)) - r < reach * v.tw and math.abs(vector.dot(d, v.u)) - r < reach * v.th then
					return true
				end
			end
		end
		return false
	end
	local out: { Section }, kept: { Parked } = {}, {}
	for _, q in sections do
		local n: Section = { x = q.x, y = q.y, z = q.z, yaw = q.yaw, tilt = q.tilt, pieces = {} }
		local cy, sy, ct, st = math.cos(q.yaw), math.sin(q.yaw), math.cos(q.tilt), math.sin(q.tilt)
		for k, p in q.pieces :: { any } do
			local x, h = p.u * ct - p.y * st, p.u * st + p.y * ct
			local o = vector.create(q.x + x * cy + p.v * sy, q.y + h, q.z - x * sy + p.v * cy)
			local r, mid
			if p.s == "Model" then
				r = (if p.tree then 15 else 20) * p.sc
				mid = r * 0.7
				o += vector.create(0, 7 * p.sc, 0)
			else
				r = math.sqrt(p.w * p.w + p.h * p.h + p.d * p.d) / 2
				mid = p.w + p.h + p.d - math.max(p.w, p.h, p.d) - math.min(p.w, p.h, p.d)
				-- (`whole`: part of something bigger, there as long as that is.)
				mid = math.max(mid, p.whole or 0)
				if p.light then
					r = math.max(r, p.light.range * 0.8)
					mid = math.max(mid, 2)
				end
			end
			if shows(o, r, mid) then
				table.insert(n.pieces, p)
			end
			if k % 40 == 0 then
				pause()
			end
		end
		if #n.pieces > 0 then
			table.insert(out, n)
		end
		pause()
	end
	for _, c in (cars or {}) :: { Parked } do
		if shows(vector.create(c.x, c.y + 2.5, c.z), 9, 5) then
			table.insert(kept, c)
		end
	end
	return out, kept
end

-- Puts a list of the game's own pieces in a set, in a frame of their own there: only what `keep` says
-- (all of them, without). World pieces (x, z, not u, v) go in less (ox, oy, oz).
export type Frame = { x: number?, y: number?, z: number?, yaw: number? }
function CardFilms.real(list: { Section }, pieces: { any }, frame: Frame?, keep: ((p: any) -> boolean)?, ox: number?, oy: number?, oz: number?): Section
	local f: Frame = frame or {}
	local q: Section = { x = f.x or 0, y = f.y or 0, z = f.z or 0, yaw = f.yaw or 0, tilt = 0, pieces = {} }
	for _, p in pieces do
		if keep and not keep(p) then
			continue
		end
		if p.u == nil or ox or oy or oz or p.r then
			local c = table.clone(p)
			local r = p.r
			if r then
				-- (Turned by a matrix, row by row: the same as the turns Kit.orient gives.)
				Kit.orient(c, { r[1], r[4], r[7] }, { r[2], r[5], r[8] }, { r[3], r[6], r[9] })
				c.r = nil
				-- (A sculpted piece keeps it: client/BoneMeshes turns it by the matrix.)
				c.turn = if p.s == "Mesh" then r else nil
			end
			c.u, c.y, c.v = (p.u or p.x) - (ox or 0), p.y - (oy or 0), (p.v or p.z) - (oz or 0)
			p = c
		end
		table.insert(q.pieces, p)
	end
	table.insert(list, q)
	return q
end
-- The same for a place's spots ({ x, y, z, yaw, make or pieces }, as client/Farmland draws them): each
-- a section of its own, only those `near` says yes to, less (ox, oy, oz).
function CardFilms.spots(list: { Section }, spots: { any }, ox: number, oy: number, oz: number, near: (x: number, z: number, s: any) -> boolean, keep: ((p: any) -> boolean)?)
	for _, s in spots do
		local x, z = s.x - ox, s.z - oz
		if near(x, z, s) then
			CardFilms.real(list, if s.make then s.make() else s.pieces, { x = x, y = s.y - oy, z = z, yaw = s.yaw or 0 }, keep)
		end
	end
end
-- What's worth building for a film: not the far-off stand-ins, nor crumbs and people.
function CardFilms.worth(p: any): boolean
	if p.who or p.tier == "faronly" or p.lod == "mid" or p.lod == "far" then
		return false
	end
	if p.s == "Model" then
		return true
	end
	local big = math.max(p.w, p.h, p.d)
	return p.text ~= nil or p.light ~= nil or p.m == "Neon" and big > 0.6 or big > 1.4 and p.lod ~= "fine" or big > 3
end
CardFilms.at = at
CardFilms.shared = shared

-- Points round part of a circle, added to a road's: about (x, z), `r` out, from one angle to another
-- (degrees: 0 along +X, 90 along +Z), at `y`.
function CardFilms.arc(pts: { { number } }, x: number, z: number, r: number, from: number, to: number, y: number?)
	local n = math.max(2, math.ceil(math.abs(to - from) / 18))
	for k = 0, n do
		local an = math.rad(from + (to - from) * k / n)
		table.insert(pts, { x + math.cos(an) * r, y or 0, z + math.sin(an) * r })
	end
end
-- Clears the loose things (never walls, floors or anything big) out of a drive's way: `room` to
-- either side of its road.
function CardFilms.sweep(q: Section, path: any, room: number?)
	local wide = room or 6.5
	local kept = {}
	local cells: { [number]: { vector } } = {}
	local function key(x: number, z: number): number
		return math.floor(x / 32) * 4096 + math.floor(z / 32)
	end
	for i = 1, #path.p, 2 do
		local a = path.p[i]
		for dx = -32, 32, 32 do
			for dz = -32, 32, 32 do
				local k = key(a.x + dx, a.z + dz)
				cells[k] = cells[k] or {}
				table.insert(cells[k], a)
			end
		end
	end
	local c, s = math.cos(q.yaw), math.sin(q.yaw)
	for _, p in q.pieces :: { any } do
		local out = false
		local big = math.max(p.w, p.h, p.d)
		if (big < 16 or p.s == "Model") and not string.find(p.n, "Wall") and not string.find(p.n, "Floor") then
			local x, z = q.x + p.u * c + p.v * s, q.z - p.u * s + p.v * c
			local r = if p.s == "Model" then 5 * p.sc else math.min(big, math.max(p.w, p.d)) / 2
			for _, a in cells[key(x, z)] or {} do
				local y = q.y + p.y - a.y
				local d = math.sqrt((x - a.x) ^ 2 + (z - a.z) ^ 2)
				if d < wide + r and y + p.h / 2 > 0.45 and y - p.h / 2 < 9 then
					out = true
					break
				end
			end
		end
		if not out then
			table.insert(kept, p)
		end
	end
	q.pieces = kept
end

-- How far along the road it reaches `x`.
function CardFilms.where(path: any, x: number): number
	for i, p in path.p do
		if p.x >= x then
			return (i - 1) * path.step
		end
	end
	return path.len
end

-- ---- Station 13: the Express Zero on the line itself -----------------------------------------------

do
	local TOP = 0.88 -- the rails' top, where the tyres run
	local PATH = CardDrive.path({ { 0, TOP, -220 }, { 0, TOP, -140 }, { 0, TOP, -60 }, { 0, TOP, 0 }, { 0, TOP, 90 }, { 0, TOP, 180 }, { 14, TOP, 270 }, { 56, TOP, 352 }, { 120, TOP, 418 }, { 185, TOP, 480 }, { 250, TOP, 542 }, { 315, TOP, 604 }, { 380, TOP, 666 }, { 445, TOP, 728 }, { 503, TOP, 796 }, { 539, TOP, 876 }, { 551, TOP, 964 }, { 551, TOP, 1062 }, { 551, TOP, 1200 } })
	-- (Everything else stands on the bed the rails are laid on.)
	local function at(path: any, s: number, tilt: number?): Section
		local p, t = CardDrive.on(path, s)
		return { x = p.x, y = p.y - TOP, z = p.z, yaw = math.atan2(t.x, t.z), tilt = tilt or 0, pieces = {} }
	end
	local HALL0, HALL1 = 660, 1012 -- the station, between two tunnels
	local BANK = { { 360, 0 }, { 450, 0.085 }, { 580, 0.085 }, { 650, 0 } }
	local HALF, SIDE, CROWN = 14, 11, 19
	local GREEN, GREEN_D, GREEN_L = "#3f7d5e", "#2a5743", "#5f9a7b"
	local CREAM, CREAM_D = "#d9d0b8", "#b9ae93"
	local WARM, BRASS, IRON = "#ffd9a0", "#b18b45", "#3a4143"
	local BED = "#4a463f"

	local function rails(out: Out, len: number, u: number?, bare: boolean?)
		local c = u or 0
		for k = 0, math.floor(len / 4) - 1 do
			box(out, "Sleeper", "Block", c, 0.12, -len / 2 + 2 + k * 4, 11.4, 0.5, 1.3, "#4d3b2b", "Wood", near)
		end
		for _, s in if bare then {} else { -1, 1 } do
			box(out, "Rail", "Block", c + s * 4.1, 0.62, 0, 0.42, 0.55, len + 0.1, "#a3abae", "Metal", near)
			box(out, "RailFoot", "Block", c + s * 4.1, 0.4, 0, 0.95, 0.14, len + 0.1, "#6b4a35", "CorrodedMetal", near)
		end
	end
	local function lamp(out: Out, u: number, y: number, v: number, range: number, brightness: number)
		box(out, "TunnelLamp", "Block", u, y, v, 0.7, 0.9, 3.4, "#ffe0a3", "Neon", { lod = "near", light = { range = range, brightness = brightness, colour = WARM } })
		box(out, "LampHood", "Block", u + (if u > 0 then 0.5 else -0.5), y + 0.7, v, 1.6, 0.3, 4.2, IRON, "Metal", near)
	end

	local function tunnel(list: { Section }, from: number, to: number)
		local R = shared("StationRooms").parts
		local count = math.floor((to - from) / 16 + 0.5)
		local len = (to - from) / count
		for k = 0, count - 1 do
			local s = from + (k + 0.5) * len
			local q = at(PATH, s, CardDrive.read(BANK, s))
			local out = q.pieces
			box(out, "TunnelBed", "Block", 0, -2, 0, HALF * 2 + 8, 4, len + 1, BED, "Pebble", near)
			R.bore(out, -len / 2 - 0.4, len / 2 + 0.4, HALF, SIDE, CROWN, false)
			rails(out, len, 0, true)
			-- (The rails themselves in short lengths, so they follow a bend instead of cutting it.)
			for j = 0, 3 do
				local v = from + (k + (j + 0.5) / 4) * len
				local w = at(PATH, v, CardDrive.read(BANK, v))
				for _, e in { -1, 1 } do
					box(w.pieces, "Rail", "Block", e * 4.1, 0.62, 0, 0.42, 0.55, len / 4 + 0.16, "#a3abae", "Metal", near)
					box(w.pieces, "RailFoot", "Block", e * 4.1, 0.4, 0, 0.95, 0.14, len / 4 + 0.16, "#6b4a35", "CorrodedMetal", near)
				end
				table.insert(list, w)
			end
			if k % 2 == 0 then
				R.ring(out, 0, HALF, SIDE, CROWN, "#3d4a45")
				lamp(out, if k % 4 == 0 then HALF - 1.2 else -HALF + 1.2, 10, len / 2, 30, 1)
			end
			for _, e in { -1, 1 } do
				-- (A ledge to walk along, its edge painted.)
				box(out, "Ledge", "Block", e * 12.2, 0.55, 0, 3.8, 1.3, len + 0.8, "#6a665c", "Concrete", near)
				box(out, "LedgeEdge", "Block", e * 10.4, 1.12, 0, 0.5, 0.24, len + 0.8, "#b99a3a", "Concrete", near)
				for j = 0, 1 do
					box(out, "TunnelCable", "Cylinder", e * (HALF - 0.35), 5.6 + j * 0.8, 0, len + 0.6, 0.3, 0.3, if j == 1 then "#7a3b2c" else "#2b2f30", "SmoothPlastic", { lod = "near", ry = math.pi / 2 })
				end
			end
			table.insert(list, q)
		end
	end

	local function station(list: { Section })
		local R = shared("StationRooms").parts
		local W, EAVES, TOP = 28, 19, 30 -- its walls' distance from the track, their height, the vault's
		local L = 32
		for k = 0, (HALL1 - HALL0) / L - 1 do
			local q = at(PATH, HALL0 + (k + 0.5) * L)
			local out = q.pieces
			box(out, "HallBed", "Block", 0, -2, 0, W * 2 + 4, 4, L + 0.4, BED, "Pebble", near)
			rails(out, L)
			rails(out, L, 17)
			-- The platform on the right: a cream edge, worn squares, a brass line along it.
			box(out, "Platform", "Block", -17.9, 1.8, 0, 20.2, 3.6, L, "#8b8371", "Concrete", near)
			box(out, "PlatformEdge", "Block", -8.4, 3.75, 0, 1.6, 0.5, L, CREAM, "Marble", near)
			box(out, "PlatformLine", "Block", -9.8, 3.68, 0, 0.5, 0.2, L, "#e6b422", "SmoothPlastic", near)
			for j = 0, 3 do
				for i = 0, 1 do
					box(out, "PlatformTile", "Block", -14.4 - i * 8.6, 3.62, -L / 2 + 4 + j * 8, 8.4, 0.2, 7.85, if (i + j) % 2 == 0 then "#cfc5ab" else "#a79d86", "Marble", near)
				end
			end
			for _, e in { -1, 1 } do
				local put = R.on(out, e * W, 0, if e < 0 then R.face.left else R.face.right)
				put("Wall", "Block", 0, EAVES / 2, -1.5, L, EAVES + 1, 3, CREAM, "Plaster")
				put("Skirting", "Block", 0, if e < 0 then 4.1 else 0.6, 0.3, L, 1.2, 0.6, "#23282a", "Marble")
				for i = 0, 7 do
					for j = 0, 1 do
						local r = hash(i + k * 8 + (if e < 0 then 40 else 0), j + 3)
						put("WallTile", "Block", -L / 2 + 2 + i * 4, (if e < 0 then 5.7 else 2.2) + j * 2, 0.2, 3.88, 1.9, 0.4, if r < 0.3 then GREEN_D elseif r < 0.85 then GREEN else GREEN_L, "Marble")
					end
				end
				put("TileRail", "Block", 0, if e < 0 then 8.9 else 5.4, 0.32, L, 0.4, 0.64, GREEN_L, "Marble")
				put("Cornice", "Block", 0, EAVES - 0.6, 0.5, L, 1.2, 1, GREEN_D, "Marble")
				if k % 2 == 0 then
					put("StationName", "Block", 0, 12.4, 0.5, 17, 3.6, 0.5, GREEN_D, "SmoothPlastic", { text = "STATION 13", font = "Oswald", tc = "#f3ead2", ts = "none", glow = true, pad = 0.14 })
					put("NameRim", "Block", 0, 12.4, 0.35, 17.7, 4.3, 0.5, BRASS, "Metal")
				else
					local n = (k + (if e < 0 then 0 else 3)) % 6 + 1
					for _, r in { -7, 7 } do
						put("PosterFrame", "Block", r, 12.6, 0.3, 8.5, 11.3, 0.6, "#573a24", "Wood")
						local shift = R.on(out, e * W, 0, if e < 0 then R.face.left else R.face.right)
						local raised = function(n2: string, sh: string, rr: number, y: number, o: number, w: number, h: number, d: number, c: string, m: string?, x: any?)
							return shift(n2, sh, rr, y + 1.6, o, w, h, d, c, m, x)
						end
						R.poster[(n + (if r > 0 then 1 else 0)) % 6 + 1](raised, r)
					end
				end
			end
			-- The vault on green ribs.
			local LEAN = { { W, EAVES }, { 21, 25 }, { 11, 28.8 }, { 0, TOP } }
			for _, e in { -1, 1 } do
				for j = 1, 3 do
					local a, b = LEAN[j], LEAN[j + 1]
					local du, dy = b[1] - a[1], b[2] - a[2]
					local w = math.sqrt(du * du + dy * dy)
					local rz = math.atan2(dy, du * e)
					box(out, "Vault", "Block", e * (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 + 0.6, 0, w + 0.6, 1, L, if j == 3 then CREAM else CREAM_D, "Plaster", { lod = "near", rz = rz })
					box(out, "VaultRib", "Block", e * (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 - 0.2, 0, w + 0.5, 0.9, 1.2, GREEN_D, "Metal", { lod = "near", rz = rz })
				end
			end
			-- Iron columns between the tracks, with a beam along their heads.
			box(out, "ColumnFoot", "Block", 8.6, 0.7, 0, 1.6, 1.4, 1.6, GREEN_D, "Metal", near)
			post(out, "Column", 8.6, 0, 0, 21, 0.9, GREEN_D, "Metal", near)
			post(out, "ColumnRing", 8.6, 6, 0, 0.5, 1.4, BRASS, "Metal", near)
			box(out, "ColumnHead", "Block", 8.6, 20.6, 0, 2.6, 1, 3.4, GREEN_D, "Metal", near)
			box(out, "Beam", "Block", 8.6, 21.6, 0, 1.4, 1.3, L, GREEN_D, "Metal", near)
			-- Globe lamps over the platform and the far track.
			for _, u in { -15, 17 } do
				rod(out, "LampStem", { u, 27, L / 4 }, { u, 18.6, L / 4 }, 0.3, "#7f6230", "Metal", near)
				post(out, "LampCap", u, 18.2, L / 4, 0.6, 1.8, BRASS, "Metal", near)
				box(out, "LampGlobe", "Ball", u, 16.9, L / 4, 2.8, 2.8, 2.8, "#fff0cf", "Neon", { lod = "near", light = { range = 44, brightness = if u < 0 then 1.3 else 0.8, colour = WARM } })
			end
			-- A bench under each name.
			if k % 2 == 0 then
				for _, v in { -8, 8 } do
					box(out, "BenchSeat", "Block", -25, 5.5, v, 2.4, 0.4, 9, "#7a5434", "Wood", near)
					box(out, "BenchBack", "Block", -26.4, 7, v, 0.4, 2.2, 9, "#7a5434", "Wood", near)
					for _, e in { -3.6, 3.6 } do
						box(out, "BenchLeg", "Block", -25, 4.6, v + e, 2, 1.8, 0.4, IRON, "Metal", near)
					end
				end
			end
			table.insert(list, q)
		end
		-- The ends of the hall round each tunnel's mouth.
		for _, m in { { HALL0, 1 }, { HALL1, -1 } } do
			local q = at(PATH, m[1])
			local out = q.pieces
			for _, e in { -1, 1 } do
				box(out, "MouthWall", "Block", e * (W + HALF) / 2, 15, 0, W - HALF + 2, 34, 1.6, CREAM_D, "Plaster", near)
				box(out, "MouthPier", "Block", e * (HALF - 0.6), SIDE / 2, m[2] * 0.6, 2.4, SIDE, 2.4, GREEN_D, "Marble", near)
			end
			box(out, "MouthTop", "Block", 0, CROWN + 6, 0, HALF * 2 + 2, 13, 1.6, CREAM_D, "Plaster", near)
			R.ring(out, m[2] * 0.6, HALF, SIDE, CROWN, GREEN_D, { lod = "near" })
			table.insert(list, q)
		end
	end

	CardFilms.FILMS.station13 = {
		id = "station13",
		car = "expresszero",
		beam = "#ffe9bd",
		sparks = true,
		drive = {
			kind = "rail",
			path = PATH,
			from = 8,
			time = 7.4,
			speed = { { 0, 96 }, { 1200, 96 } },
			bank = BANK,
			joints = 24,
			bumps = 0.012,
		},
		-- (All of it from the car's left: the platform would hide its wheels from the other side.)
		shots = {
			{ kind = "stand", time = 1.9, s = 236, at = { 9.2, 2.4, 0 }, look = { 0, 2.4, 0 }, fov = 62, hold = 15, shake = 0.6 },
			{ kind = "orbit", time = 2.2, from = 138, till = 108, at = { 12.5, 2.4, 0 }, to = { 12.5, 2.6, 0 }, look = { 0, 2, 1 }, fov = 58, shake = 1 },
			{ kind = "orbit", time = 2.7, from = 42, till = 18, at = { 17, 3, 0 }, to = { 17, 3, 0 }, look = { 0, 2.3, 0 }, fov = 44, shake = 0.8 },
		},
		more = {
			{
				-- In from the tunnel with the brakes on, and a stop at the platform, midway between two
				-- columns.
				drive = {
					kind = "rail",
					path = PATH,
					from = 634,
					time = 7.6,
					speed = { { 0, 100 }, { 700, 100 }, { 736, 82 }, { 795, 46 }, { 835, 18 }, { 851, 0 }, { 1300, 0 } },
					bank = BANK,
					joints = 24,
					bumps = 0.012,
					brake = 60,
				},
				shots = {
					{ kind = "stand", time = 2.4, s = 852, at = { 7, 2.2, 0 }, look = { 0, 2.4, 0 }, fov = 50, hold = 11.5, shake = 0.5 },
					{ kind = "orbit", time = 4.8, from = 11, till = 48, at = { 17, 2.6, 0 }, to = { 16, 3.4, 0 }, look = { 0, 2.4, 0 }, fov = 44, fov2 = 42, shake = 0.4 },
				},
			},
		},
		set = function()
			local list: { Section } = {}
			tunnel(list, 4, HALL0)
			station(list)
			tunnel(list, HALL1, HALL1 + 128)
			-- (Dark at both far ends, never the sky.)
			for _, s in { 2, HALL1 + 130 } do
				local q = at(PATH, s)
				box(q.pieces, "FarWall", "Block", 0, 9, 0, 44, 34, 1, "#050708", "SmoothPlastic", near)
				table.insert(list, q)
			end
			return list
		end,
		look = {
			ambient = "#66736e",
			brightness = 0,
			exposure = -0.1,
			bloom = 0.5,
			threshold = 1.2,
			saturation = 0.12,
			contrast = 0.16,
			fog = "#0a0f10",
			fogStart = 110,
			fogEnd = 420,
		},
	}
end

-- ---- Velora 1955: the Tomorrow down Main Street, round the square and out over the bridge -----------

do
	-- The old town's own streets (shared/PastTown), a its x and b its z.
	local ROAD: { { number } } = { { -330, 0, 6 }, { -250, 0, 6 }, { -170, 0, 6 }, { -120, 0, 6 } }
	local function bend(cx: number, cz: number, r: number, from: number, to: number)
		for k = 0, 6 do
			local an = math.rad(from + (to - from) * k / 6)
			table.insert(ROAD, { cx + math.cos(an) * r, 0, cz + math.sin(an) * r })
		end
	end
	-- (Right, then hard left round the garden, then right again and out: true arcs, joined.)
	bend(-81.7, 66, 60, -90, -39)
	for k = 0, 43 do
		-- (Twice round the garden, and a quarter more.)
		local an = math.rad(141 - 815.7 * k / 43)
		table.insert(ROAD, { math.cos(an) * 45, 0, math.sin(an) * 45 })
	end
	bend(102.1, 103, 100, -134.7, -90)
	for _, q in { { 150, 0 }, { 195, 0 }, { 230, 0 }, { 262, 1 }, { 292, 5.5 }, { 316, 10 }, { 334, 11.6 }, { 352, 10 }, { 376, 5.5 }, { 406, 1 }, { 440, 0 }, { 520, 0 }, { 640, 0 }, { 760, 0 } } do
		table.insert(ROAD, { q[1], q[2], 3 })
	end
	for _, q in ROAD do
		q[2] += 0.6 -- (the old town's tarmac stands this high)
	end
	local PATH = CardDrive.path(ROAD)
	local OUT = 171 -- where the town's last shops end and the country road starts
	local STONE, STONE_D = "#b7a68a", "#8f8069"

	-- Too small to see from a car's length off, going by.
	local function worth(p: Piece): boolean
		if p.text or p.light or p.m == "Neon" or p.s == "Model" then
			return p.lod ~= "fine" or p.m == "Neon" and math.max(p.w, p.h, p.d) > 0.55
		end
		return p.lod ~= "mid" and p.lod ~= "fine" and math.max(p.w, p.h, p.d) > 1.5 and not p.who
	end

	local function town(list: { Section })
		local Past, Town = shared("Past"), shared("PastTown")
		local KIND = { main = true, square = true, corner = true, shop = true, quill = true, diner = true, bijou = true, ring = true, neonstand = true }
		for _, s in Town.spots() do
			local a, b = s.x - Past.X, s.z - Past.Z
			if KIND[s.kind] and math.abs(b) < 75 and a > -262 and a < (if s.kind == "main" then 130 else 175) then
				local q: Section = { x = a, y = s.y - Past.Y, z = b, yaw = s.yaw, tilt = 0, pieces = {} }
				local c, n = math.cos(s.yaw), math.sin(s.yaw)
				for _, p in s.make() do
					-- (All but the garden bench whose back stood right before the first shot's camera.)
					local x, z = a + p.u * c + p.v * n, b - p.u * n + p.v * c
					local bench = s.kind == "square" and p.y < 8 and math.max(p.w, p.d) < 7 and math.abs(x + 7.4) < 3.6 and math.abs(z - 24) < 2
					if worth(p) and not bench then
						table.insert(q.pieces, p)
					end
				end
				table.insert(list, q)
			end
		end
	end

	local function country(list: { Section })
		local Kits = shared("PastKit")
		local q: Section = { x = 0, y = 0.6, z = 0, yaw = 0, tilt = 0, pieces = {} }
		local out = q.pieces
		local function dip(s: number): any
			local a = CardDrive.on(PATH, s)
			return { x = a.x, y = a.y - 0.6 }
		end
		-- Meadow either side of the brook, and the brook.
		box(out, "Meadow", "Block", -60, -2.15, 0, 730, 4, 900, "#5f8a45", "Grass", near)
		box(out, "Meadow", "Block", 690, -2.15, 0, 676, 4, 900, "#5f8a45", "Grass", near)
		box(out, "BrookBed", "Block", 334, -6, 0, 80, 4, 900, "#6b5a41", "Ground", near)
		box(out, "Brook", "Block", 334, -3.4, 0, 46, 0.4, 900, "#4f8fa8", "Glass", { lod = "near", t = 0.15 })
		-- The road, in short lengths that follow it up and over.
		local s = CardFilms.where(PATH, OUT)
		while s < PATH.len - 12 do
			local a, b = dip(s), dip(s + 8)
			Kit.span(out, "Road", "Block", { a.x, a.y - 0.4, 0 }, { b.x, b.y - 0.4, 0 }, 30, 0.8, "#6b6e76", "Asphalt", near)
			for _, e in { -1, 1 } do
				Kit.span(out, "EdgeLine", "Block", { a.x, a.y + 0.02, e * 13.6 }, { b.x, b.y + 0.02, e * 13.6 }, 0.5, 0.06, "#efe9da", "SmoothPlastic", near)
				if a.y < 0.4 and b.y < 0.4 then
					Kit.span(out, "Verge", "Block", { a.x, a.y - 0.46, e * 17 }, { b.x, b.y - 0.46, e * 17 }, 5, 0.8, "#a08e6f", "Ground", near)
				end
			end
			if math.floor(s / 8) % 3 ~= 0 then
				Kit.span(out, "Dash", "Block", { a.x, a.y + 0.02, 0 }, { b.x, b.y + 0.02, 0 }, 0.6, 0.06, "#e8bd3a", "SmoothPlastic", near)
			end
			-- The bridge: stone filling under the road, a parapet either side with a coping.
			if a.y > 0.5 then
				local x, y = (a.x + b.x) / 2, (a.y + b.y) / 2
				local low = if math.abs(x - 334) < 40 then -6 else -0.4
				if math.abs(x - 334) > 13 then
					box(out, "BridgeFill", "Block", x, (low + y - 0.8) / 2, 0, b.x - a.x + 0.06, y - 0.8 - low, 31.4, if math.floor(s / 8) % 2 == 0 then STONE else "#ad9c80", "Cobblestone", near)
				end
				for _, e in { -1, 1 } do
					Kit.span(out, "Parapet", "Block", { a.x, a.y + 1, e * 15.6 }, { b.x, b.y + 1, e * 15.6 }, 1.4, 3, STONE, "Cobblestone", near)
					Kit.span(out, "Coping", "Block", { a.x, a.y + 2.65, e * 15.6 }, { b.x, b.y + 2.65, e * 15.6 }, 1.9, 0.5, STONE_D, "Concrete", near)
				end
			end
			s += 8
		end
		-- (Its arch: wedge stones round the opening over the brook, on both faces.)
		for _, e in { -1, 1 } do
			for k = 0, 8 do
				local an = math.pi * (k + 0.5) / 9
				local p = box(out, "ArchStone", "Block", 334 - math.cos(an) * 13.6, -5.5 + math.sin(an) * 14.4, e * 15.9, 2.6, 5, 1.2, if k == 4 then STONE_D else STONE, "Concrete", near)
				p.rz = an - math.pi / 2
			end
			for _, x in { 254, 414 } do
				box(out, "BridgePier", "Block", x, 1.7, e * 15.6, 3, 5, 3, STONE_D, "Cobblestone", near)
				box(out, "PierCap", "Block", x, 4.4, e * 15.6, 3.6, 0.6, 3.6, STONE, "Concrete", near)
				box(out, "PierLamp", "Ball", x, 5.8, e * 15.6, 1.9, 1.9, 1.9, "#fff0cf", "Neon", { lod = "near", light = { range = 26, brightness = 1, colour = "#ffd9a0" } })
			end
		end
		-- Telephone poles, fences, trees and hay the way out of town.
		for k = 0, 8 do
			local x = 196 + k * 54
			Kits.pole(out, x, 0, 24, math.pi / 2)
		end
		for k = 0, 26 do
			local x = 190 + k * 18
			if math.abs(x - 334) > 50 then
				for _, e in { -1, 1 } do
					box(out, "FencePost", "Block", x, 1.6, e * 32, 0.6, 3.6, 0.6, "#efe6d2", "Wood", near)
					for _, y in { 1.4, 2.7 } do
						box(out, "FenceRail", "Block", x + 9, y, e * 32, 18, 0.5, 0.25, "#efe6d2", "Wood", near)
					end
				end
			end
		end
		for k = 0, 33 do
			local x = 186 + hash(k, 3) * 540
			local e = if k % 2 == 0 then 1 else -1
			local v = e * (46 + hash(k, 5) * 110)
			if math.abs(x - 334) > 34 then
				box(out, "Tree", "Model", x, -0.2, v, 1, 1, 1, "#4c7a3a", nil, { tree = if hash(k, 7) < 0.75 then "oak" else "pine", sc = 1.1 + 0.7 * hash(k, 9), ry = hash(k, 8) * 6, lod = "both", season = "summer" })
			end
		end
		for k = 0, 13 do
			local x, v = 200 + hash(k, 23) * 460, (if k % 3 == 0 then -1 else 1) * (40 + hash(k, 25) * 60)
			if math.abs(x - 334) > 36 then
				box(out, "HayBale", "Cylinder", x, 2.6, v, 4.6, 5.4, 5.4, "#d9b35a", "Grass", { lod = "near", ry = hash(k, 27) * 3 })
			end
		end
		-- Woods where the road comes in from.
		for k = 0, 27 do
			local e = if k % 2 == 0 then 1 else -1
			local x, v = -345 - hash(k, 81) * 130, e * (24 + hash(k, 83) * 110)
			box(out, "Tree", "Model", x, 0, v, 1, 1, 1, "#4f8a45", nil, { tree = if k % 3 == 0 then "pine" else "oak", sc = 1.1 + 0.7 * hash(k, 85), ry = k, lod = "both", season = "summer" })
		end
		-- Hills all round.
		for k = 0, 17 do
			local an = k / 18 * math.pi * 2
			local r = 640 + hash(k, 33) * 120
			local w = 330 + hash(k, 35) * 170
			box(out, "Hill", "Egg", 230 + math.cos(an) * r * 1.15, -26, math.sin(an) * r, w, 110 + hash(k, 37) * 90, w * 0.8, if k % 2 == 0 then "#567f45" else "#4d7544", "Grass", { lod = "near", ry = an })
		end
		table.insert(list, q)
	end

	CardFilms.FILMS.past55 = {
		id = "past55",
		car = "tomorrow",
		smoke = "#e9e4dc",
		lock = 0.3,
		drive = {
			kind = "road",
			path = PATH,
			from = 206,
			time = 11.4,
			speed = { { 0, 84 }, { 236, 80 }, { 262, 58 }, { 922, 56 }, { 983, 66 }, { 1043, 90 } },
			-- (A flick to the right, then the long slide: nose in to the garden, the back out.)
			drift = { { 0, 0 }, { 232, 0 }, { 254, -0.45 }, { 282, -0.45 }, { 310, 0.72 }, { 400, 0.95 }, { 520, 0.72 }, { 640, 0.98 }, { 760, 0.74 }, { 860, 0.95 }, { 929, 0.9 }, { 965, 0 } },
			grip = 1.9,
			power = 60,
			brake = 60,
		},
		-- (All of it from the garden's side: the car always runs the same way across the picture,
		-- and its nose, its turned front wheels and its smoke all show.)
		shots = {
			{ kind = "stand", time = 1.6, s = 349, at = { 11, 2.8, 0 }, look = { 0, 2, 0 }, fov = 46, hold = 15, shake = 0.6 },
			{ kind = "orbit", time = 3.1, from = 122, till = 92, at = { 17, 3.4, 0 }, to = { 16.5, 2.8, 0 }, look = { 0, 2, -1 }, fov = 46, shake = 0.6 },
			{ kind = "orbit", time = 3.1, from = 158, till = 118, at = { 19, 13, 0 }, to = { 18.5, 11, 0 }, look = { 0, 1, -2 }, fov = 46, shake = 0.4 },
			{ kind = "orbit", time = 3.1, from = 116, till = 84, at = { 14.5, 2.1, 0 }, to = { 13.5, 2.2, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
		},
		more = {
			{
				drive = {
					kind = "road",
					path = PATH,
					from = 1188,
					time = 8,
					speed = { { 0, 96 }, { 1319, 96 }, { 1335, 74 }, { 1373, 50 }, { 1408, 26 }, { 1429, 0 }, { 1600, 0 } },
					drift = { { 0, 0 }, { 1313, 0 }, { 1339, 0.75 }, { 1393, 1 }, { 1429, 1.15 } },
					slow = { { 0, 1 }, { 1234, 1 }, { 1254, 0.4 }, { 1292, 0.4 }, { 1316, 1 } },
					grip = 1.9,
					power = 60,
					brake = 38,
				},
				shots = {
					{ kind = "stand", time = 2.5, s = 1290, at = { 17, 3.4, 0 }, look = { 0, 2.4, 0 }, fov = 50, hold = 14, shake = 0.4 },
					{ kind = "orbit", time = 4.6, from = 22, till = 58, at = { 18.5, 2.4, 0 }, to = { 15.5, 2.8, 0 }, look = { 0, 2.2, 0 }, fov = 44, fov2 = 42, shake = 0.5 },
				},
			},
		},
		set = function()
			local list: { Section } = {}
			town(list)
			country(list)
			local cars: { Parked } = {}
			local Life = shared("PastLife")
			for _, c in Life.parked() do
				if math.abs(c.b) < 20 and c.a > -262 and c.a < 180 then
					table.insert(cars, { model = c.model, color = c.color, x = c.a, y = 0.6, z = c.b, yaw = c.yaw })
				end
			end
			return list, cars
		end,
		look = {
			-- (The preview's stand-in for that hour: the game draws its own sky and sun.)
			phase = 0.235,
			ambient = "#8f86a8",
			ground = "#6a5a50",
			hemi = 3.2,
			sun = "#ffb878",
			sunPower = 3.4,
			sunDir = { 0.8, 0.5, -0.34 },
			sky = "#f3b98a",
			skyTop = "#5b6fae",
			fog = "#eab48e",
			fogStart = 260,
			fogEnd = 1100,
			exposure = 0,
			saturation = 0.1,
			contrast = 0.1,
		},
	}
end

-- ---- Sky Climb: the Stratos through the Funfair Drift, three thousand studs over the city -----------

do
	-- The climb's own floating things (shared/SkyRun), from the middle of its Funfair Drift.
	local X, Y, Z = -8130, 3200, -8000
	local LOW, HIGH = -330, 340

	-- In through the gap between them, a hard turn right round the far side, up past the balloons,
	-- and away over the clouds.
	local ROUTE: { { number } } = { { 112, 66, -420 }, { 104, 84, -300 }, { 100, 100, -180 }, { 100, 112, -60 }, { 100, 120, 60 } }
	for k = 1, 9 do
		local an = math.rad(k * 20)
		table.insert(ROUTE, { -100 + math.cos(an) * 200, 122 + k * 6, 145 + math.sin(an) * 200 })
	end
	table.insert(ROUTE, { -300, 185, 70 })
	table.insert(ROUTE, { -300, 194, -30 })
	for k = 0, 4 do
		local an = math.rad(180 + k * 20)
		table.insert(ROUTE, { -100 + math.cos(an) * 200, 200 + k * 6, -130 + math.sin(an) * 200 })
	end
	for k = 1, 7 do
		table.insert(ROUTE, { k * 120, 230 + k * 5, -343 - k * 8 })
	end
	local PATH = CardDrive.path(ROUTE)

	local function climb(list: { Section })
		local Sky = shared("SkyRun")
		local q: Section = { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = {} }
		-- (The climb is laid out from the cars' and shops' own sizes, so it shifts when one is redrawn:
		-- whatever now floats in the car's way is left out of the picture.)
		local function inWay(b: { number }, x: number, y: number, z: number, yaw: number, scale: number): boolean
			local c, sn, gap = math.cos(yaw), math.sin(yaw), 9
			for s = 0, PATH.len, 5 do
				local p = CardDrive.on(PATH, s)
				local dx, dy, dz = p.x - x, p.y + 3 - y, p.z - z
				local lx, lz = dx * c - dz * sn, dx * sn + dz * c
				if lx > b[1] * scale - gap and lx < b[2] * scale + gap and lz > b[5] * scale - gap and lz < b[6] * scale + gap and dy > b[3] * scale - gap and dy < b[4] * scale + gap then
					return true
				end
			end
			return false
		end
		for _, p in Sky.pieces() do
			local y = p.y - Y
			if y > LOW and y < HIGH and p.n ~= "Hit" and p.s ~= "Truss" and math.max(p.w, p.h, p.d) > 1.8 and not inWay({ -p.w / 2, p.w / 2, -p.h / 2, p.h / 2, -p.d / 2, p.d / 2 }, p.x - X, y, p.z - Z, p.ry or 0, 1) then
				local c = table.clone(p)
				c.u, c.y, c.v, c.lod = p.x - X, y, p.z - Z, "near"
				table.insert(q.pieces, c)
			end
		end
		for _, m in Sky.models() do
			local y = m.y - Y
			if y > LOW and y < HIGH and not inWay(Sky.profile(m.name).box, m.x - X, y, m.z - Z, m.yaw, m.scale) then
				local c = box(q.pieces, "Float", "Model", m.x - X, y, m.z - Z, 1, 1, 1, m.paint or "#ffffff", nil, { lod = "near" }) :: any
				c.model, c.sc, c.ry, c.paint = m.name, m.scale, m.yaw, m.paint
			end
		end
		-- More of the fair's balloons and planes right by the way, across from the cameras: near
		-- misses, one after another.
		for k = 0, 27 do
			local s = 250 + k * 66
			if s < PATH.len - 60 then
				local p, t = CardDrive.on(PATH, s)
				local l = CardDrive.left(t)
				local plane = k % 5 == 4
				local o = if plane then 34 else 27 + 12 * hash(k, 81)
				local c = box(q.pieces, "Float", "Model", p.x + l.x * o, p.y + (if plane then 6 else -26 + 26 * hash(k, 83)), p.z + l.z * o, 1, 1, 1, "#ffffff", nil, { lod = "near" }) :: any
				c.model, c.sc, c.ry = if plane then `fly:plane:{k % 3 + 1}` else `fly:balloon:{k % 3 + 1}`, 1.3, math.atan2(t.x, t.z)
			end
		end
		-- And its giant toys a little further out, where the cameras look.
		local TOYS = { { "buggy", 2.6, "#43a047" }, { "burger@1", 1.2 }, { "buggy", 2.6, "#1e88e5" }, { "gazebo@1", 1.2 } }
		for k = 0, 19 do
			local s = 210 + k * 97
			if s < PATH.len - 40 then
				local p, t = CardDrive.on(PATH, s)
				local l = CardDrive.left(t)
				local toy = TOYS[k % #TOYS + 1]
				local o = 62 + 34 * hash(k, 91)
				local c = box(q.pieces, "Float", "Model", p.x + l.x * o, p.y - 26 + 44 * hash(k, 93), p.z + l.z * o, 1, 1, 1, toy[3] or "#ffffff", nil, { lod = "near" }) :: any
				c.model, c.sc, c.ry, c.paint = toy[1], toy[2], hash(k, 95) * 6.3, toy[3]
			end
		end
		table.insert(list, q)
	end

	-- Cloud after cloud: a floor of them far below, and banks of them all round.
	local function clouds(list: { Section })
		local q: Section = { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = {} }
		local function puff(x: number, y: number, z: number, w: number, h: number, seed: number)
			box(q.pieces, "Cloud", "Egg", x, y, z, w, h, w * (0.7 + 0.4 * hash(seed, 3)), if seed % 3 == 0 then "#ffe9dc" else "#fff6f0", "SmoothPlastic", { lod = "near", ry = hash(seed, 5) * 6 })
		end
		for k = 0, 95 do
			local an, r = hash(k, 41) * 6.283, 1500 * math.sqrt(hash(k, 43))
			puff(math.cos(an) * r, -400 + hash(k, 45) * 60, math.sin(an) * r, 330 + hash(k, 47) * 260, 90 + hash(k, 49) * 70, k)
		end
		for k = 0, 17 do
			local an = (k + hash(k, 51) * 0.6) / 18 * 6.283
			local r = 900 + hash(k, 53) * 500
			local x, z = math.cos(an) * r, math.sin(an) * r
			local y = -260 + hash(k, 55) * 260
			for j = 0, 5 do
				local o = (j - 2.5) * 92
				puff(x - math.sin(an) * o, y + 40 * math.cos((j - 2.5) * 0.9) + 26 * hash(j, k + 57), z + math.cos(an) * o, 190 + 120 * hash(j, k + 59), 110 + 90 * hash(j, k + 61), k * 6 + j)
			end
		end
		-- (A few close by the way, to feel the speed.)
		for k = 0, 21 do
			local s = 60 + k * 118
			if s < PATH.len - 40 then
				local p, t = CardDrive.on(PATH, s)
				local l = CardDrive.left(t)
				local e = if k % 2 == 0 then 1 else -1
				local o = e * (64 + 60 * hash(k, 71))
				for j = 0, 2 do
					puff(p.x + l.x * o + (j - 1) * 15, p.y - 34 + 26 * hash(k, 73) + (if j == 1 then 5 else 0), p.z + l.z * o + (j - 1) * 9, 26 + 12 * hash(k, j + 75), 14 + 7 * hash(k, j + 77), k * 3 + j)
				end
			end
		end
		table.insert(list, q)
	end

	CardFilms.FILMS.skyclimb = {
		id = "skyclimb",
		car = "stratos",
		trail = "#ffffff",
		drive = {
			kind = "air",
			path = PATH,
			from = 0,
			time = 15.6,
			speed = { { 0, 165 }, { 440, 160 }, { 560, 132 }, { 1100, 132 }, { 1300, 150 }, { 1560, 150 }, { 1760, 190 } },
			roll = { { 300, 0 }, { 520, -math.pi * 2 }, { 1330, -math.pi * 2 }, { 1570, -math.pi * 4 } },
			slow = { { 0, 1 }, { 1300, 1 }, { 1350, 0.75 }, { 1530, 0.75 }, { 1570, 1 } },
			power = 60,
		},
		-- (All of it from inside the turn: it banks towards the camera and shows its wings.)
		shots = {
			{ kind = "stand", time = 2.1, s = 480, at = { -24, 4, 0 }, look = { 0, 1.5, 0 }, fov = 60, hold = 13, lead = 0.1, shake = 0.6 },
			{ kind = "orbit", time = 3, from = -146, till = -66, at = { 20, 5, 0 }, to = { 19, 4, 0 }, look = { 0, 1.5, 0 }, fov = 46, shake = 0.8 },
			{ kind = "stand", time = 2.4, s = 1010, at = { -30, 6, 0 }, look = { 0, 1.5, 0 }, fov = 60, hold = 14, lead = 0.16, shake = 0.6 },
			{ kind = "orbit", time = 3.8, from = -76, till = -30, at = { 20, 4, 0 }, to = { 17.5, 3, 0 }, look = { 0, 1.5, 0 }, fov = 44, shake = 0.5 },
			{ kind = "orbit", time = 3.6, from = -160, till = -44, at = { 21, 6, 0 }, to = { 15.5, 3.4, 0 }, look = { 0, 1.6, 0 }, fov = 46, fov2 = 41, shake = 0.6 },
		},
		set = function()
			local list: { Section } = {}
			climb(list)
			clouds(list)
			return list
		end,
		look = {
			phase = 0.235,
			ambient = "#a9a6d0",
			ground = "#d8a898",
			hemi = 3,
			sun = "#ffcf9a",
			sunPower = 3.6,
			sunDir = { 0.75, 0.42, -0.5 },
			sky = "#ffc79a",
			skyTop = "#4f78c4",
			fog = "#f6c3a4",
			fogStart = 500,
			fogEnd = 2100,
			exposure = 0,
			saturation = 0.1,
			contrast = 0.1,
		},
	}
end

return CardFilms
