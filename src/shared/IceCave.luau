--!strict
-- Frostfall Cavern: the secret ice cave in the north Mountain Pass (Kegan, 2026-12-14). A frozen
-- waterfall that never melts stands in the slope just above the Country Loop at the top of the
-- pass, an old explorer's camp beside it. Step through the frozen falls (E) and you're inside:
--
--   Frost Hall -> Crystal Gallery (an ice bridge over a chasm) -> Frozen Falls (ice stairs up
--   behind a frozen waterfall) / Echo Tunnels (an ice slide) -> the Frozen Lake (an aurora over
--   it, fish frozen in the ice, four pedestals) -> the Frozen Vault behind an ice wall.
--
-- Four Frost Crystals are hidden round the cave (one each: behind the Hall's icicles, under the
-- Gallery's bridge, on the ledge behind the Frozen Falls, at the foot of the Echo slide). Light the
-- lake's pedestals in the order of the four stars frozen into the vault's ice wall and the wall
-- shatters; the chest inside finishes the secret Side Quest (shared/SideQuests "icecave").
--
-- The cave is a pocket of parts inside the mountain itself (under the slope, well beneath the
-- Terrain's skin; server/Landscape fills only about 12 studs under the ground's top), built on a
-- player's own client only while they're near (client/IceCave). Plain arithmetic, so the tests and
-- the preview tools can use it.
--
-- A piece: { n, s ("Block" | "Wedge" | "Ball" | "Cylinder": its axis along X, as Roblox's), x, y,
-- z, r (rotation, 9 numbers row by row as CFrame.new(x, y, z, r...)), w, h, d (size along its X,
-- Y, Z), c (hex), m (Enum.Material name), t (transparency)?, solid?, light?, and tags: tag ("wall":
-- the vault's ice wall, gone once it's open; "crystal:<id>": a crystal to pick up, gone once you
-- have it; "lit:<id>": shown only while that pedestal is lit; "dark:<id>": shown only while it's
-- not; "shard": the broken wall, shown once it's open) }.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local PropDetail = shared("PropDetail")
local CaveShapes = shared("CaveShapes")
local NatureShapes = shared("NatureShapes")

local IceCave = {}

export type Piece = { [string]: any }
type Mat = { number }

-- ---------------------------------------------------------------------------------------------
-- Where things are.

-- The frozen falls: the middle of their foot, on the ground, facing the road (+z).
local EX, EZ = -940, -4031
local EY = Landscape.sample(EX, EZ + 6).h
IceCave.ENTRANCE = { x = EX, y = EY, z = EZ }
-- Where the cave lies: its floor (Y) and the frame its rooms are laid out in (x, z off this).
local OX, OY, OZ = -950, -20, -4260
IceCave.ORIGIN = { x = OX, y = OY, z = OZ }
-- The pocket's box (world): inside it you're in the cave.
-- (Out to the Deep Freeze's shaft east of the vault, and up to its roof.)
IceCave.BOX = { x0 = OX - 200, x1 = OX + 285, y0 = OY - 40, y1 = OY + 118, z0 = OZ - 250, z1 = OZ + 200 }
IceCave.REACH = 9 -- studs from a crystal or pedestal that count as at it (in 3D)
IceCave.NEAR = 650 -- studs from the falls inside which the cave is built (client/IceCave)

function IceCave.inside(x: number, y: number, z: number): boolean
	local b = IceCave.BOX
	return x > b.x0 and x < b.x1 and y > b.y0 and y < b.y1 and z > b.z0 and z < b.z1
end

-- Near the falls or in the cave (flat distance from the falls).
function IceCave.near(x: number, z: number, r: number?): boolean
	local dx, dz = x - EX, z - EZ
	local reach = r or IceCave.NEAR
	return dx * dx + dz * dz < reach * reach
end

-- How far inside the cave (x, y, z) is: 1 well inside, easing to 0 at the box's edge (for sounds).
function IceCave.depth(x: number, y: number, z: number): number
	local b = IceCave.BOX
	local d = math.min(x - b.x0, b.x1 - x, z - b.z0, b.z1 - z, y - b.y0, b.y1 - y)
	return math.clamp(d / 20, 0, 1)
end

local function W(lx: number, ly: number, lz: number): (number, number, number)
	return OX + lx, OY + ly, OZ + lz
end

-- The rooms (in the cave's frame): middle, half-widths across x and z, height.
local ROOMS = {
	hall = { x = 0, z = 150, rx = 36, rz = 30, h = 30 },
	gallery = { x = -110, z = 70, rx = 46, rz = 38, h = 40 },
	falls = { x = -140, z = -80, rx = 44, rz = 40, h = 62 },
	echo = { x = 20, z = 10, rx = 32, rz = 28, h = 40 },
	lake = { x = 60, z = -100, rx = 72, rz = 58, h = 58 },
	vault = { x = 150, z = -200, rx = 26, rz = 24, h = 28 },
	-- The Abyss: Kegan's parkour run, no floor, a pit falling away into the dark (pit = true).
	void = { x = 132, z = 75, rx = 50, rz = 40, h = 46, pit = true },
}
IceCave.ROOMS = ROOMS
-- The tunnels between them (room, room).
local TUNNELS = { { "hall", "gallery" }, { "gallery", "falls" }, { "gallery", "echo" }, { "echo", "lake" }, { "falls", "lake" }, { "lake", "vault" }, { "echo", "void" } }
IceCave.TUNNELS = TUNNELS
local TUNNEL_W = 22 -- floor width
local TUNNEL_H = 20 -- to the roof
local LEAN_SIGN = -1 -- a tunnel wall's pitch that leans its top in over the floor
local TUNNEL_FLOOR = -0.3 -- a tunnel floor's top (the rooms' floors are at 0)

-- Where you arrive inside (by the Hall's way out, looking in), and where you come back out (in
-- front of the falls, looking at the road).
do
	local x, y, z = W(0, 3, ROOMS.hall.z + 16)
	IceCave.ARRIVE = { x = x, y = y, z = z, yaw = 0 } -- yaw 0: looking along -z (into the cave)
	local ex, ey, ez = W(0, 0, ROOMS.hall.z + ROOMS.hall.rz - 4)
	IceCave.EXIT = { x = ex, y = ey + 4, z = ez }
	IceCave.OUTSIDE = { x = EX, y = Landscape.sample(EX, EZ + 18).h + 3, z = EZ + 18, yaw = math.pi }
	IceCave.FALLS_PROMPT = { x = EX, y = EY + 5, z = EZ + 3 }
end

-- The four crystals, by colour (id), where each hides, and the four pedestals round the lake.
local COLOURS = {
	c = { name = "Cyan", c = "#5ee7ff", glow = "#2ad4ff" },
	v = { name = "Violet", c = "#c59bff", glow = "#8a3cff" },
	p = { name = "Pink", c = "#ff9fd2", glow = "#ff3fa0" },
	g = { name = "Gold", c = "#ffe28a", glow = "#ffb31f" },
}
IceCave.COLOURS = COLOURS
IceCave.IDS = { "c", "v", "p", "g" }
-- The order the stars on the ice wall show, left to right (the puzzle's answer).
IceCave.ORDER = { "c", "p", "v", "g" }
local LAKE_R = math.min(ROOMS.lake.rx, ROOMS.lake.rz) * 0.72 -- the Frozen Lake's ice (round, in the lake room)
IceCave.LAKE_R = LAKE_R
local CHASM_Y = -34 -- the Gallery's chasm bottom: a black void too (under the cave's floor)
local CHASM_W = 18 -- its width (across z), along the Gallery's x through its middle
local LEDGE_Y = 14 -- the Frozen Falls' ledge (low enough that the leaning walls clear your head)
local SLIDE_TOP = 14 -- the Echo slide's top
local ALCOVE_A = -0.5 -- the way (angle from +x toward +z) from the Hall's middle to the Cyan alcove
-- The icicle curtain's gap: a spot in front of it and one just behind (shared/IceCave builds it).
do
	local h = ROOMS.hall
	local c, s = math.cos(ALCOVE_A), math.sin(ALCOVE_A)
	local function spot(inset: number): { x: number, z: number }
		local x, _, z = W(h.x + (h.rx - inset) * c - s * 1.35, 0, h.z + (h.rz - inset) * s + c * 1.35)
		return { x = x, z = z }
	end
	IceCave.CURTAIN_GAP = { out = spot(17), inn = spot(7) }
end
do
	local h, f, e = ROOMS.hall, ROOMS.falls, ROOMS.echo
	local function at(lx: number, ly: number, lz: number): { x: number, y: number, z: number }
		local x, y, z = W(lx, ly, lz)
		return { x = x, y = y, z = z }
	end
	IceCave.CRYSTALS = {
		-- Behind the icicle curtain in the Hall's east alcove (clear of the tunnel to the Gallery).
		c = at(h.x + (h.rx - 6) * math.cos(ALCOVE_A), 0, h.z + (h.rz - 6) * math.sin(ALCOVE_A)),
		-- At the far end of the Abyss's parkour run (its finish ledge, top 6.5: see HOPS).
		v = at(ROOMS.void.x + 46, 6.5, ROOMS.void.z - 1),
		-- Up on the ledge behind the frozen waterfall.
		p = at(f.x - 6, LEDGE_Y, f.z - f.rz + 11),
		-- At the foot of the Echo slide, tucked into a nook.
		g = at(e.x + 10, 0, e.z + 17),
	}
	local l = ROOMS.lake
	IceCave.PEDESTALS = {
		-- (On the shore, round the ice: LAKE_R.)
		c = at(l.x, 0, l.z + LAKE_R + 7),
		v = at(l.x + l.rx - 16, 0, l.z),
		p = at(l.x, 0, l.z - LAKE_R - 7),
		g = at(l.x - l.rx + 16, 0, l.z),
	}
	local v = ROOMS.vault
	IceCave.CHEST = at(v.x - 16, 0, v.z - 8) -- (clear of the doorway from the lake)
	-- The car frozen in a block of ice on the vault's plinth (for show: client/IceCave fits it).
	local cx, cy, cz = W(v.x + 4, 2, v.z - 6)
	IceCave.CAR = { x = cx, y = cy, z = cz, yaw = 0.5, model = "wraith" } -- the Nordvik Wraith
end

-- The Abyss's parkour run (Kegan, 2026-12-14: "if they fall in the dark void they die"): ice
-- pillars, slabs, a beam and two slabs that crack and drop away, rising from the tunnel's ledge to
-- the finish ledge with the Violet crystal. Fall below KILL_Y over the pit and you die
-- (client/IceCave), coming back at the start, or at the checkpoint once you've reached it.
-- Hops are in the room's frame here (x, z, the top's height), made world below.
local VOID_Y = -34 -- the pit's bottom (under the cave's floor)
IceCave.VOID_Y = OY + VOID_Y
IceCave.KILL_Y = OY - 9
export type Hop = { kind: string, x: number, y: number, z: number, w: number, d: number, yaw: number }
do
	local v, e = ROOMS.void, ROOMS.echo
	-- (Laid along a path with about 4 studs between edges and half a stud up each time: an avatar
	-- clears about 8 studs at a walk, 13 sprinting, and jumps about 7 up, so every hop is fair.)
	local hops: { { any } } = {
		-- kind, x, z, top, w, d, yaw
		{ "pillar", 106.7, 72, 0.5, 6, 6, 0 },
		{ "pillar", 107.7, 81.6, 1, 5.4, 5.4, 0 },
		{ "pillar", 108.7, 91, 1.5, 5.4, 5.4, 0 },
		{ "crumble", 109.7, 100.6, 2, 6, 6, 0.1 },
		{ "pillar", 116.2, 104.7, 2.5, 5.2, 5.2, 0 },
		{ "beam", 128.7, 106, 3, 2, 12, 1.464 },
		{ "check", 141, 102.8, 3.5, 10, 8, 2.521 },
		{ "pillar", 147.4, 93.9, 4, 5, 5, 0 },
		{ "pillar", 152.6, 86.5, 4.5, 5, 5, 0 },
		{ "crumble", 150.9, 77.6, 5, 5.6, 5.6, -0.3 },
		{ "pillar", 158.5, 72.5, 5.5, 4.8, 4.8, 0 },
		{ "pillar", 166.8, 72.4, 6, 4.8, 4.8, 0 },
		{ "finish", 178, 74, 6.5, 12, 14, 0 },
	}
	-- The start: a ledge where the tunnel from the Echo Tunnels comes in.
	local a0 = math.atan2(e.z - v.z, e.x - v.x)
	local sx, sz = v.x + (v.rx - 12) * math.cos(a0), v.z + (v.rz - 12) * math.sin(a0)
	local list: { Hop } = {}
	local x0, y0, z0 = W(sx, 0, sz)
	table.insert(list, { kind = "start", x = x0, y = y0, z = z0, w = 26, d = 16, yaw = math.atan2(math.cos(a0), math.sin(a0)) })
	for _, h in hops do
		local x, y, z = W(h[2], h[4], h[3])
		table.insert(list, { kind = h[1], x = x, y = y, z = z, w = h[5], d = h[6], yaw = h[7] })
	end
	IceCave.HOPS = list
	-- Where you come back: on the start ledge looking along the run, or on the checkpoint.
	local function facing(from: Hop, to: Hop, back: number): { x: number, y: number, z: number, yaw: number }
		local dx, dz = to.x - from.x, to.z - from.z
		local l = math.sqrt(dx * dx + dz * dz)
		return { x = from.x - dx / l * back, y = from.y + 3, z = from.z - dz / l * back, yaw = math.atan2(-dx, -dz) }
	end
	IceCave.VOID_START = facing(list[1], list[2], 0)
	for i, h in list do
		if h.kind == "check" then
			IceCave.CHECKPOINT = facing(h, list[i + 1], 0)
		end
	end
	local f = list[#list]
	-- The way back from the finish: an ice tunnel in the wall behind it (client/IceCave: E).
	IceCave.VOID_DOOR = { x = f.x + 4, y = f.y + 4, z = f.z }
	-- Back from the Gallery's chasm: on its floor by the bridge's north end, facing the bridge.
	local g = ROOMS.gallery
	local cx, cy, cz = W(g.x + 4, 3, g.z - 2 + CHASM_W / 2 + 7)
	IceCave.CHASM_BACK = { x = cx, y = cy, z = cz, yaw = 0 }
end

-- Which void (x, y, z) has fallen into, if any: "abyss" (over its pit) or "chasm" (the Gallery's
-- trench), below KILL_Y.
function IceCave.voidAt(x: number, y: number, z: number): string?
	if y > IceCave.KILL_Y or y < OY - 300 then
		return nil
	end
	local v = ROOMS.void
	local u, w = (x - OX - v.x) / (v.rx + 4), (z - OZ - v.z) / (v.rz + 4)
	if u * u + w * w < 1 then
		return "abyss"
	end
	local g = ROOMS.gallery
	if math.abs(x - OX - g.x) < g.rx + 4 and math.abs(z - OZ - (g.z - 2)) < CHASM_W / 2 + 2 then
		return "chasm"
	end
	return nil
end
function IceCave.inVoid(x: number, y: number, z: number): boolean
	return IceCave.voidAt(x, y, z) ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- The puzzle (the server keeps each player's; the client draws it).

export type State = { have: { [string]: boolean }, lit: { string }, open: boolean }

function IceCave.fresh(): State
	return { have = {}, lit = {}, open = false }
end

local function close(p: { x: number, y: number, z: number }, x: number, y: number, z: number, r: number?): boolean
	local reach = r or IceCave.REACH
	local dx, dy, dz = p.x - x, p.y - y, p.z - z
	return dx * dx + dy * dy * 0.5 + dz * dz <= reach * reach
end

-- Taking crystal id with the player at (x, y, z): "took", or why not.
function IceCave.take(s: State, id: string, x: number, y: number, z: number): string
	local spot = IceCave.CRYSTALS[id]
	if not spot then
		return "none"
	end
	if s.have[id] then
		return "have"
	end
	if not close(spot, x, y + 0, z, IceCave.REACH + 3) then
		return "far"
	end
	s.have[id] = true
	return "took"
end

function IceCave.isLit(s: State, id: string): boolean
	return table.find(s.lit, id) ~= nil
end

-- Setting crystal id on its pedestal: "lit" (right so far), "open" (the last one: the wall
-- breaks), "wrong" (out of order: every pedestal goes dark again, the crystals stay yours), or
-- why not ("need", "far", "done", "none").
function IceCave.place(s: State, id: string, x: number, y: number, z: number): string
	local spot = IceCave.PEDESTALS[id]
	if not spot then
		return "none"
	end
	if s.open then
		return "done"
	end
	if not s.have[id] then
		return "need"
	end
	if IceCave.isLit(s, id) then
		return "done"
	end
	if not close(spot, x, y, z, IceCave.REACH + 3) then
		return "far"
	end
	if IceCave.ORDER[#s.lit + 1] ~= id then
		table.clear(s.lit)
		return "wrong"
	end
	table.insert(s.lit, id)
	if #s.lit == #IceCave.ORDER then
		s.open = true
		return "open"
	end
	return "lit"
end

-- The state as text for the player's "IceCave" attribute ("have=c,v;lit=c;open=0"), and back.
function IceCave.encode(s: State): string
	local have = {}
	for _, id in IceCave.IDS do
		if s.have[id] then
			table.insert(have, id)
		end
	end
	return `have={table.concat(have, ",")};lit={table.concat(s.lit, ",")};open={if s.open then 1 else 0}`
end

function IceCave.decode(text: string?): State
	local s = IceCave.fresh()
	local t = text or ""
	for id in string.gmatch(string.match(t, "have=([%a,]*)") or "", "%a") do
		if COLOURS[id] then
			s.have[id] = true
		end
	end
	for id in string.gmatch(string.match(t, "lit=([%a,]*)") or "", "%a") do
		if COLOURS[id] then
			table.insert(s.lit, id)
		end
	end
	s.open = string.match(t, "open=1") ~= nil
	return s
end

-- ---------------------------------------------------------------------------------------------
-- Rotations (CFrame's: columns are the part's right, up and back directions).

local function rotY(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rotX(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function rotZ(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local function mul(a: Mat, b: Mat): Mat
	local o = table.create(9, 0)
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
		end
	end
	return o
end
local function apply(m: Mat, x: number, y: number, z: number): (number, number, number)
	return m[1] * x + m[2] * y + m[3] * z, m[4] * x + m[5] * y + m[6] * z, m[7] * x + m[8] * y + m[9] * z
end
local ID: Mat = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
-- Turn about up (yaw), then lean about the part's own right (pitch), then roll about its back.
local function ypr(yaw: number, pitch: number?, roll: number?): Mat
	local m = rotY(yaw)
	if pitch and pitch ~= 0 then
		m = mul(m, rotX(pitch))
	end
	if roll and roll ~= 0 then
		m = mul(m, rotZ(roll))
	end
	return m
end
IceCave.ypr = ypr

-- A turn whose X axis points along (dx, dy, dz): a Cylinder (its axis is X) laid from one point
-- to the next.
local function axisX(dx: number, dy: number, dz: number): Mat
	local l = math.sqrt(dx * dx + dy * dy + dz * dz)
	local xx, xy, xz = dx / l, dy / l, dz / l
	local ux, uy, uz = 0, 1, 0
	if math.abs(xy) > 0.95 then
		ux, uy, uz = 1, 0, 0
	end
	-- z = x cross up, y = z cross x.
	local zx, zy, zz = xy * uz - xz * uy, xz * ux - xx * uz, xx * uy - xy * ux
	local zl = math.sqrt(zx * zx + zy * zy + zz * zz)
	zx, zy, zz = zx / zl, zy / zl, zz / zl
	local yx, yy, yz = zy * xz - zz * xy, zz * xx - zx * xz, zx * xy - zy * xx
	return { xx, yx, zx, xy, yy, zy, xz, yz, zz }
end

-- A frame: where a group's pieces are placed from (position + rotation).
type Frame = { x: number, y: number, z: number, r: Mat }

local function hash(a: number, b: number, c: number?): number
	local n = bit32.bxor(math.floor(a * 7919) * 73856093 % 4294967296, math.floor(b * 104729) * 19349663 % 4294967296)
	n = bit32.bxor(n, math.floor((c or 0) * 1299709) * 83492791 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- ---------------------------------------------------------------------------------------------
-- The final chapter (Kegan's approved plan, 2026-12-18): the six lost explorers' keepsakes, the
-- vault's carving that opens once all six are found, and the Deep Freeze behind it: a shaft of ice
-- climbing into the dark, a longer and harder run than the Abyss, with the Glacier frozen at the
-- top. The keepsakes, the tunnel and the shaft are a second list of pieces (IceCave.chapter()),
-- built only for a player who has reached that part of the quest (client/IceCave).

IceCave.KEEP_KEY = "ice.keeps" -- the quest state the server marks once all six are found
IceCave.KEEP_NEAR = 8 -- studs from a keepsake that count as at it
export type Keep = { id: string, who: string, what: string, icon: string, text: string, hint: string, x: number, y: number, z: number }
do
	local function world(lx: number, ly: number, lz: number): (number, number, number)
		return W(lx, ly, lz)
	end
	local h, f, e, l = ROOMS.hall, ROOMS.falls, ROOMS.echo, ROOMS.lake
	local keeps: { Keep } = {}
	local ICONS = { pip = "🥽", holt = "🧭", marta = "🗺️", ames = "🧪", sully = "📻", juno = "⛏️" }
	local function add(id: string, who: string, what: string, hint: string, text: string, x: number, y: number, z: number)
		table.insert(keeps, { id = id, who = who, what = what, icon = ICONS[id], hint = hint, text = text, x = x, y = y, z = z })
	end
	-- Pip's goggles, at the Abyss's finish (already lying there by Pip's page).
	do
		local fin = IceCave.HOPS[#IceCave.HOPS]
		add("pip", "Pip", "Pip's goggles", "Across the Abyss", "Pip made it across the Abyss, left these, and kept going. Deeper.", fin.x - 4.5, fin.y, fin.z + 4)
	end
	-- Captain Holt's compass, on the Frozen Lake's ice by the fishing hole.
	do
		local a = math.pi * 0.25
		local hx, _, hz = world(l.x + math.cos(a) * (LAKE_R - 9), 0, l.z + math.sin(a) * (LAKE_R - 9))
		local ox, _, oz = apply(rotY(a + math.pi / 2), -2.6, 0, 1.8)
		add("holt", "Captain Holt", "Holt's compass", "Out on the Frozen Lake", "Its needle won't point north. It points at the carving in the vault.", hx + ox, OY + 1.3, hz + oz)
	end
	-- Marta's map case, behind the Hall's icicle curtain, beside the Cyan crystal's spot.
	do
		local a = ALCOVE_A + 0.15
		local x, y, z = world(h.x + (h.rx - 6.5) * math.cos(a), 0, h.z + (h.rz - 6.5) * math.sin(a))
		add("marta", "Marta", "Marta's map case", "Behind the Hall's icicles", "Her last map shows a shaft behind the vault, climbing up and up. She wrote THE DEEP FREEZE.", x, y, z)
	end
	-- Doc Ames's specimen jar, at the foot of Old Woolly (the mammoth in the Frozen Falls).
	do
		local mx, mz = f.x + 22, f.z + 20
		local yaw = math.atan2(f.x - mx, f.z - mz) + 0.5
		local ox, _, oz = apply(rotY(yaw), -3.5, 0, 23.5)
		local x, y, z = world(mx, 0, mz)
		add("ames", "Doc Ames", "Doc Ames's jar", "By Old Woolly in the Frozen Falls", "A beetle of living ice, still glowing. The label says: found near the top of the Deep Freeze.", x + ox, y, z + oz)
	end
	-- Sully's radio, on the ledge behind the frozen falls.
	do
		local x, y, z = world(f.x + 15, LEDGE_Y, f.z - f.rz + 8 + 3)
		add("sully", "Sully", "Sully's radio", "Up the stairs behind the frozen falls", "It still crackles: \"...the car's at the top... frozen solid... can't get it down...\"", x, y, z)
	end
	-- Juno's ice axe, driven into the rock beside the Echo Tunnels' stairs.
	do
		local x, y, z = world(e.x + 0.6, 7, e.z - 4 + 4.5 + 0.5)
		add("juno", "Juno", "Juno's ice axe", "Beside the Echo Tunnels' stairs", "A note tied to the handle: \"For the climb. You'll need nerve more than this.\" Juno", x, y, z)
	end
	IceCave.KEEPS = keeps
end
function IceCave.keepIndex(id: string): number?
	for i, k in IceCave.KEEPS do
		if k.id == id then
			return i
		end
	end
	return nil
end

-- The Deep Freeze, in the cave's frame: the shaft's middle, its radius (to its wall), its height
-- (to the roof) and its pit's bottom (black, under the cave's floor).
local FREEZE = { x = 232, z = -200, r = 34, h = 108, bottom = -34 }
IceCave.FREEZE = FREEZE
local FREEZE_RUN = 24 -- the hops' radius round the middle
local R_DOOR = 10.5 -- the summit's way down: out from its middle, in the wall
do
	local v = ROOMS.vault
	-- Where the carving's step counts: on the vault's floor in front of it.
	local cx, cy, cz = W(v.x + 20, 0, v.z)
	IceCave.CARVING = { x = cx, y = cy, z = cz }
	-- Back down from the top: in front of the open carving, looking into the vault.
	IceCave.FREEZE_BACK = { x = cx, y = cy + 3, z = cz, yaw = math.pi / 2 }
	-- The run: kind, size across (w: out from the middle), along (d: round the shaft), the rise from
	-- the last top, and the gap from its edge. It starts on a ledge at the tunnel's mouth (toward
	-- the vault) and climbs round and round, two checkpoints on the way, harder each third: smaller
	-- tops, more slabs that crack and fall, longer gaps (every one still clears at a walk).
	local spec: { { any } } = {
		{ "slab", 6, 6, 2.6, 3 },
		{ "slab", 6, 6, 2.8, 3 },
		{ "shelf", 7, 7, 3, 3 },
		{ "crumble", 6, 6, 2.6, 3 },
		{ "slab", 5.5, 5.5, 3, 3.2 },
		{ "beam", 2, 12, 1, 3 },
		{ "slab", 6, 6, 3, 3 },
		{ "shelf", 7, 7, 3, 3 },
		{ "crumble", 6, 6, 2.8, 3 },
		{ "slab", 5.5, 5.5, 3, 3.4 },
		{ "check", 10, 10, 2.6, 3 },
		{ "slab", 5, 5, 3, 3.3 },
		{ "crumble", 5.5, 5.5, 2.8, 3.3 },
		{ "slab", 5, 5, 3.1, 3.4 },
		{ "beam", 2, 12, 0.8, 3.2 },
		{ "crumble", 5, 5, 2.8, 3.4 },
		{ "shelf", 6, 6, 3.1, 3.3 },
		{ "slab", 4.6, 4.6, 3, 3.5 },
		{ "crumble", 5, 5, 2.8, 3.4 },
		{ "slab", 4.6, 4.6, 3.1, 3.5 },
		{ "shelf", 6, 6, 3, 3.3 },
		{ "check", 10, 10, 2.6, 3.2 },
		{ "crumble", 5, 5, 3, 3.5 },
		{ "slab", 4.4, 4.4, 3.1, 3.6 },
		{ "crumble", 4.6, 4.6, 3, 3.6 },
		{ "beam", 2, 12, 1, 3.4 },
		{ "slab", 4.4, 4.4, 3.2, 3.6 },
		{ "crumble", 4.6, 4.6, 3, 3.6 },
		{ "slab", 4.2, 4.2, 3.2, 3.7 },
		{ "crumble", 4.4, 4.4, 3, 3.6 },
		{ "shelf", 6, 6, 3.1, 3.5 },
		{ "summit", 18, 24, 2.6, 3.4 },
	}
	-- How far a top reaches along the run from its middle.
	local function along(kind: string, w: number, d: number): number
		if kind == "beam" then
			return d / 2
		end
		return math.min(w, d) / 2
	end
	local list: { Hop } = {}
	local function place(kind: string, a: number, rad: number, top: number, w: number, d: number)
		local x, y, z = W(FREEZE.x + math.cos(a) * rad, top, FREEZE.z + math.sin(a) * rad)
		-- (Yaw -a: its X points out from the middle, its Z round the shaft.)
		table.insert(list, { kind = kind, x = x, y = y, z = z, w = w, d = d, yaw = -a })
	end
	local a = math.pi -- (toward the vault: the tunnel comes in there)
	place("start", a, FREEZE.r - 8, 0, 12, 12)
	local top, prev = 0, along("start", 12, 12)
	for _, s in spec do
		local kind, w, d = s[1], s[2], s[3]
		local reach = along(kind, w, d)
		local rad = if kind == "summit" then FREEZE_RUN - 2 else FREEZE_RUN
		local chord = prev + s[5] + reach
		a += 2 * math.asin(chord / (2 * FREEZE_RUN))
		top += s[4]
		place(kind, a, rad, top, w, d)
		prev = reach
	end
	IceCave.FREEZE_HOPS = list
	-- Where you come back after a fall: the start ledge or the last checkpoint, looking along the run.
	local function facing(i: number): { x: number, y: number, z: number, yaw: number }
		local h, nx = list[i], list[i + 1]
		local dx, dz = nx.x - h.x, nx.z - h.z
		return { x = h.x, y = h.y + 3, z = h.z, yaw = math.atan2(-dx, -dz) }
	end
	IceCave.FREEZE_START = facing(1)
	local checks = {}
	for i, h in list do
		if h.kind == "check" then
			table.insert(checks, facing(i))
		end
	end
	IceCave.FREEZE_CHECKS = checks
	local s = list[#list]
	-- On the summit (out: from the middle toward the wall; round: along the run): the Glacier in its
	-- block of ice, the chest where you step up, and the ice tunnel back down in the wall (E).
	local function on(out: number, round: number, up: number): { x: number, y: number, z: number }
		local ox, _, oz = apply(rotY(s.yaw), out, 0, round)
		return { x = s.x + ox, y = s.y + up, z = s.z + oz }
	end
	-- (Where the quest counts the top: by the chest, on the summit itself, not the last shelf.)
	IceCave.FREEZE_SUMMIT = on(-6, -2, 0)
	local car = on(1.5, 3.4, 0)
	-- (yaw: the car's length round the shaft; client/IceCave turns its model the quarter turn.)
	IceCave.FREEZE_CAR = { x = car.x, y = car.y, z = car.z, yaw = s.yaw, model = "glacier" }
	IceCave.FREEZE_CHEST = on(-6.5, 8.5, 0)
	IceCave.FREEZE_DOOR = on(R_DOOR, -8, 4)
end

-- Whether (x, y, z) is in the Deep Freeze's shaft, and whether a fall there has gone too far below
-- base (the start ledge's or the last checkpoint's top): back you go (client/IceCave).
function IceCave.inFreeze(x: number, y: number, z: number): boolean
	local dx, dz = x - OX - FREEZE.x, z - OZ - FREEZE.z
	return dx * dx + dz * dz < (FREEZE.r + 2) ^ 2 and y > OY + FREEZE.bottom - 300 and y < OY + FREEZE.h + 10
end
function IceCave.freezeFell(x: number, y: number, z: number, base: number): boolean
	return IceCave.inFreeze(x, y, z) and y < base - 12
end

-- ---------------------------------------------------------------------------------------------
-- Building blocks.

local ROCK = { "#4f6f8f", "#5b7d9c", "#45637f", "#6a8aa8" }
local ICE_WALL = { "#9fd3ef", "#b5e1f6", "#8cc6e6" }
local FLOOR_SNOW = "#bdd2e2"
local FLOOR_ICE = "#9fc7de"

-- While set, pieces are marked fine: extra detail a phone or low graphics leaves out (client/IceCave).
local FINE = false

local function put(list: { Piece }, f: Frame?, n: string, s: string, lx: number, ly: number, lz: number, r: Mat, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?): Piece
	local x, y, z, rr = lx, ly, lz, r
	if f then
		local ax, ay, az = apply(f.r, lx, ly, lz)
		x, y, z, rr = f.x + ax, f.y + ay, f.z + az, mul(f.r, r)
	end
	local p: Piece = { n = n, s = s, x = x, y = y, z = z, r = rr, w = w, h = h, d = d, c = c, m = m, fine = if FINE then true else nil }
	if o then
		for k, v in o do
			p[k] = v
		end
	end
	table.insert(list, p)
	return p
end

-- A wooden crate at (lx, ly, lz) in frame f (its middle there), turned r: planks, corner posts and
-- braces (shared/PropDetail).
local function crate(list: { Piece }, f: Frame?, lx: number, ly: number, lz: number, r: Mat, w: number, h: number, d: number, c: string, o: { [string]: any }?)
	put(list, f, "Crate", "Block", lx, ly, lz, r, w, h, d, c, "WoodPlanks", o)
	for _, t in PropDetail.crate(w, h, d) do
		local ax, ay, az = apply(r, t.x, t.y, t.z)
		put(list, f, t.n, "Block", lx + ax, ly + ay, lz + az, if t.rz ~= 0 then mul(r, rotZ(t.rz)) else r, t.w, t.h, t.d, PropDetail.POST, "Wood", { fine = true })
	end
end

-- A frame at a world point.
local function frame(x: number, y: number, z: number, r: Mat?): Frame
	return { x = x, y = y, z = z, r = r or ID }
end

-- An explorer's storm lantern standing at (x, y, z) in frame f (its middle there; `s` scales it):
-- iron base, cap and hood, four corner posts, a pane of warm glass, the flame inside giving the
-- light, and a carry handle (phones: base, cap, glass, flame, handle). (A Studio walk, 2026-12-21: the lanterns were plain glowing cubes.)
local function lantern(list: { Piece }, f: Frame?, x: number, y: number, z: number, r: Mat, s: number, light: { [string]: any })
	local lf: Frame
	if f then
		local ax, ay, az = apply(f.r, x, y, z)
		lf = frame(f.x + ax, f.y + ay, f.z + az, mul(f.r, r))
	else
		lf = frame(x, y, z, r)
	end
	local iron, up = "#3b3f45", rotZ(math.pi / 2)
	put(list, lf, "LanternBase", "Cylinder", 0, -0.55 * s, 0, up, 0.18, 0.95 * s, 0.95 * s, iron, "Metal", {})
	put(list, lf, "LanternCap", "Cylinder", 0, 0.55 * s, 0, up, 0.18, 0.95 * s, 0.95 * s, iron, "Metal", {})
	put(list, lf, "LanternHood", "Cylinder", 0, 0.7 * s, 0, up, 0.16, 0.55 * s, 0.55 * s, iron, "Metal", { fine = true })
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put(list, lf, "LanternPost", "Block", c[1] * 0.32 * s, 0, c[2] * 0.32 * s, ID, 0.09, 1.0 * s, 0.09, iron, "Metal", { fine = true })
	end
	put(list, lf, "LanternGlass", "Block", 0, 0, 0, ID, 0.62 * s, 0.92 * s, 0.62 * s, "#fff0c8", "Glass", { t = 0.55 })
	put(list, lf, "LanternFlame", "Egg", 0, -0.08 * s, 0, ID, 0.2 * s, 0.34 * s, 0.2 * s, "#ffb04a", "Neon", { light = light })
	put(list, lf, "LanternHandle", "Block", 0, 0.92 * s, 0, ID, 0.07, 0.36 * s, 0.6 * s, iron, "Metal", {})
end

-- A modelled piece (shared/CaveShapes, or shared/NatureShapes as "rockA:stone"; client/BoneMeshes
-- draws it): mesh stretched to w x h x d, its middle at (x, y, z).
local function sculpt(list: { Piece }, f: Frame?, n: string, mesh: string, x: number, y: number, z: number, r: Mat, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?): Piece
	local p = put(list, f, n, "Mesh", x, y, z, r, w, h, d, c, m, o)
	p.mesh = mesh
	return p
end

-- A crystal: six uneven faces cut to an off-centre point, standing on its foot at the frame's
-- origin. A glowing one is clear, with a lit heart inside it, so its faces still show.
local function crystal(list: { Piece }, f: Frame, h: number, w: number, colour: string, glow: boolean?, o: { [string]: any }?)
	local mesh = if hash(math.floor(h * 97), math.floor(w * 89)) < 0.5 then "crystalA" else "crystalB"
	local opts: { [string]: any } = { t = if glow then 0.5 else 0.08 }
	for k, v in o or {} do
		opts[k] = v
	end
	sculpt(list, f, "Crystal", mesh, 0, h / 2, 0, ID, w * 1.25, h, w * 1.2, colour, "SmoothPlastic", opts)
	if glow then
		-- (Solid, and its shell not Glass: nothing see-through is drawn behind Glass, and the lit ones
		-- came out the darkest, Studio check 2027-01-02.)
		local heart: { [string]: any } = {}
		for k, v in o or {} do
			heart[k] = v
		end
		sculpt(list, f, "CrystalHeart", mesh, 0, h * 0.46, 0, ID, w * 0.92, h * 0.88, w * 0.9, colour, "Neon", heart)
	end
end

-- A crystal cluster growing out of a wall: a dark rock knuckle with four faceted crystals fanning
-- out of it (the biggest lit from inside by a neon core), leaning out of the wall and up. The
-- frame's +z points out of the wall. lit: a small lamp in it, so the facets catch light in the dark.
local function wallCluster(list: { Piece }, x: number, y: number, z: number, outYaw: number, size: number, colour: string, seed: number, lit: boolean?)
	local base = rotY(outYaw)
	local f = frame(x, y, z, base)
	put(list, f, "CrystalRock", "Ball", 0, -0.5 * size, 0.3 * size, ypr(0, 0.3, 0), 3.4 * size, 1.8 * size, 2.8 * size, "#1c2b3a", "Slate")
	put(list, f, "CrystalRock", "Ball", (hash(seed, 1) - 0.5) * 2 * size, -1.1 * size, 0.1 * size, ID, 2.2 * size, 1.4 * size, 2 * size, "#162330", "Slate")
	local spec = {
		{ 0, 0.5, 6, 1.5, 0.5, 0 },
		{ -1.1, 0.3, 4, 1.0, 0.75, 0.45 },
		{ 1.2, 0.4, 3.4, 0.9, 0.85, -0.5 },
		{ 0.3, 1.0, 2.4, 0.7, 1.1, -0.15 },
	}
	for i, c in spec do
		local jit = hash(seed, i + 10)
		local lx, ly, lz = apply(base, c[1] * size, 0, c[2] * size)
		local r = mul(base, ypr(jit * 0.8, c[5] + (jit - 0.5) * 0.2, c[6]))
		local h, w = c[3] * size * (0.85 + 0.3 * jit), c[4] * size
		local cf = frame(x + lx, y + ly, z + lz, r)
		-- (The two small ones are fine detail: phones keep the big two.)
		local was = FINE
		FINE = was or i > 2
		crystal(list, cf, h, w, colour, false)
		FINE = was
		if i == 1 then
			-- (The glowing heart inside the big one.)
			put(list, cf, "CrystalCore", "Block", 0, h * 0.4, 0, ID, w * 0.35, h * 0.62, w * 0.35, colour, "Neon")
		end
	end
	if lit then
		local lx, ly, lz = apply(base, 0, 2 * size, 2.5 * size)
		put(list, nil, "CrystalGlow", "Ball", x + lx, y + ly, z + lz, ID, 0.5, 0.5, 0.5, colour, "Neon", { t = 1, light = { colour = colour, range = 14, brightness = 1.6 } })
	end
end

-- A spike hanging down from (x, y, z) (an icicle), or standing up when up: round, rippled where it
-- froze drip by drip, spreading where it meets the rock.
-- root: how much further up a hanging one starts, into the uneven rock over it (its tip stays put).
local function spike(list: { Piece }, x: number, y: number, z: number, len: number, w: number, yaw: number, colour: string, m: string, up: boolean?, t: number?, root: number?, tag: string?)
	if root then
		y += root
		len += root
	end
	local f = frame(x, y, z, rotY(yaw))
	sculpt(list, f, "Icicle", if (math.floor(len * 10) % 2) == 0 then "icicleA" else "icicleB", 0, if up then len / 2 else -len / 2, 0, if up then rotZ(math.pi) else ID, w, len, w, colour, m, { t = t or (if m == "Slate" then nil else 0.15), tag = tag })
end

-- A row of icicles along an edge from (-len/2) to (len/2) of frame f's x, hanging from y 0.
local function fringe(list: { Piece }, f: Frame, x: number, y: number, z: number, r: Mat, len: number, drop: number, seed: number, o: { [string]: any }?)
	sculpt(list, f, "Fringe", if seed % 2 == 0 then "fringeA" else "fringeB", x, y + 0.2 - drop / 2, z, r, len, drop, 0.9, "#d4f1ff", "Glacier", o)
end

-- A boulder with snow lying on it (shared/NatureShapes' rocks), and a block inside to bump into.
local ROCK_MESHES = { "rockA", "rockB", "rockD" }
local function boulder(list: { Piece }, x: number, y: number, z: number, size: number, seed: number, colour: string?, m: string?)
	local name = ROCK_MESHES[1 + math.floor(hash(seed, 1) * #ROCK_MESHES)]
	local f = frame(x, y, z, rotY(hash(seed, 2) * 6.28))
	for role, look in { stone = { colour or ROCK[1 + math.floor(hash(seed, 3) * #ROCK)], m or "Slate" }, cap = { "#eef5fb", "Snow" } } do
		local b = NatureShapes[name][role]
		sculpt(list, f, if role == "cap" then "RockSnow" else "Rock", `{name}:{role}`, b[1] * size, b[2] * size, b[3] * size, ID, b[4] * size, b[5] * size, b[6] * size, look[1], look[2])
	end
	local b = NatureShapes[name].stone
	put(list, f, "RockBump", "Block", b[1] * size, b[2] * size, b[3] * size, ID, b[4] * size * 0.78, b[5] * size * 0.85, b[6] * size * 0.78, "#4f6f8f", "Slate", { t = 1, solid = true })
end

-- A bank of snow (shared/NatureShapes' drifts), w long, h high, d deep, its foot sunk at y.
local DRIFTS = { "driftA:snow", "driftB:snow", "driftC:snow" }
local function drift(list: { Piece }, f: Frame?, x: number, y: number, z: number, r: Mat, w: number, h: number, d: number, seed: number, o: { [string]: any }?)
	sculpt(list, f, "Drift", DRIFTS[1 + seed % #DRIFTS], x, y + h / 2 - 0.1, z, r, w, h, d, "#eef5fb", "Snow", o)
end

-- What you jump on: a chunk of broken ice, its flat top at y = top and just as wide as the solid
-- block under it, its sides broken back to a keel (tall: how deep, 1 is 4). And the line of light
-- round it (band), which follows the same chipped edge.
local function floeMesh(list: { Piece }, f: Frame, n: string, kind: string, seed: number, round: boolean, top: number, w: number, d: number, tall: number, c: string, m: string, o: { [string]: any }?)
	local mesh = kind .. (if round then "R" elseif seed % 2 == 0 then "A" else "B")
	local sh = CaveShapes.SHAPES[mesh]
	local kx, kz = w / 10, d / 10
	sculpt(list, f, n, mesh, sh.centre.x * kx, top + sh.centre.y * tall, sh.centre.z * kz, ID, sh.size.x * kx, sh.size.y * tall, sh.size.z * kz, c, m, o)
end
local function floe(list: { Piece }, f: Frame, top: number, w: number, d: number, seed: number, round: boolean, tall: number, colour: string, tag: string?)
	floeMesh(list, f, "Floe", "floe", seed, round, top, w, d, tall, colour, "Glacier", { tag = tag })
end
local function band(list: { Piece }, f: Frame, top: number, w: number, d: number, seed: number, round: boolean, tall: number, tag: string?)
	floeMesh(list, f, "Rim", "band", seed, round, top, w, d, tall, "#6fdcff", "Neon", { t = 0.35, tag = tag })
end
-- The broken stack of rock it stands on, its top at y = top (16 deep: under that it's dark).
local function crag(list: { Piece }, f: Frame, top: number, w: number, d: number, seed: number)
	sculpt(list, f, "Crag", if seed % 2 == 0 then "cragA" else "cragB", 0, top - 8, 0, rotY(0), w, 16, d, "#3b5774", "Slate")
end
-- A big ledge to rest on: the same broken ice, under a trodden crust of snow.
local function ledge(list: { Piece }, f: Frame, top: number, w: number, d: number, seed: number)
	put(list, f, "Ledge", "Block", 0, top - 1.5, 0, ID, w, 3, d, "#e4f0f8", "Snow", { t = 1, solid = true })
	floeMesh(list, f, "LedgeSnow", "floe", seed + 1, false, top, w, d, 0.2, "#eef5fb", "Snow")
	floe(list, f, top - 0.25, w, d, seed, false, 1, "#cfe9f7", nil)
end

-- The broken face of a slab of wall or roof: a sheet of layered rock or ice over its near side
-- (-Z; under: its underside), so the cave reads as broken stone, not slabs. The slab stays behind it to stand on or bump into.
local CLIFFS = { "cliffA", "cliffB", "cliffC" }
local function face(list: { Piece }, slab: Piece, seed: number, deep: number, under: boolean?)
	local f: Frame = { x = slab.x, y = slab.y, z = slab.z, r = slab.r }
	local mesh = CLIFFS[1 + math.floor(hash(seed, 41) * #CLIFFS)]
	local turned = if hash(seed, 42) < 0.5 then rotZ(math.pi) else ID
	local sink = deep * 0.3 -- (how far its back goes into the slab)
	if under then
		sculpt(list, f, "Cliff", mesh, 0, -slab.h / 2 - deep / 2 + sink, 0, mul(rotX(-math.pi / 2), turned), slab.w * 1.06, slab.d * 1.06, deep, slab.c, slab.m)
	else
		sculpt(list, f, "Cliff", mesh, 0, 0, -slab.d / 2 - deep / 2 + sink, turned, slab.w * 1.08, slab.h * 1.04, deep, slab.c, slab.m)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The cave.

-- An opening in a room's wall: the angle (from +x, toward +z) of each tunnel that meets it.
local function openings(name: string): { number }
	local r = ROOMS[name]
	local list = {}
	for _, t in TUNNELS do
		local other = if t[1] == name then t[2] elseif t[2] == name then t[1] else nil
		if other then
			local o = ROOMS[other]
			table.insert(list, math.atan2(o.z - r.z, o.x - r.x))
		end
	end
	if name == "hall" then
		-- The way out, back to the falls (+z).
		table.insert(list, math.pi / 2)
	end
	if name == "vault" then
		-- The way on to the Deep Freeze (+x), sealed by the carving until the six keepsakes are found.
		table.insert(list, math.atan2(FREEZE.z - r.z, FREEZE.x - r.x))
	end
	return list
end

local function angleOff(a: number, b: number): number
	local d = (a - b) % (2 * math.pi)
	return math.min(d, 2 * math.pi - d)
end

-- The point on a room's oval edge the way of angle a.
local function edge(r: any, a: number, inset: number?): (number, number)
	local k = inset or 0
	return r.x + (r.rx - k) * math.cos(a), r.z + (r.rz - k) * math.sin(a)
end

-- A room: a floor, walls of leaning slabs (rock with ice between), a domed roof, icicles.
local function room(list: { Piece }, name: string, seed: number, floorColour: string, floorMat: string)
	local r = ROOMS[name]
	local holes = openings(name)
	-- The floor: an oval of overlapping slabs (a disc is a Cylinder lying on its side).
	-- (A pit room has none: shared/IceCave's Abyss.)
	if not r.pit then
		local fx, fy, fz = W(r.x, -1, r.z)
		put(list, nil, "Floor", "Block", fx, fy, fz, ID, r.rx * 2 + 14, 2, r.rz * 2 + 14, floorColour, floorMat, { solid = true })
	end
	-- Walls: two rings of slabs, the upper one leaning further in to close over as a dome.
	local per = math.pi * (r.rx + r.rz)
	local n = math.max(14, math.ceil(per / 11))
	for k = 0, n - 1 do
		local a = k / n * 2 * math.pi + (hash(seed, k, 1) - 0.5) * 0.08
		local hole, beside = false, false
		for _, h in holes do
			local half = math.atan2(TUNNEL_W / 2 + 6, (r.rx + r.rz) / 2)
			if angleOff(a, h) < half then
				hole = true
			end
			beside = beside or angleOff(a, h) < half + 2 * math.pi / n
		end
		-- (Every other slab stands back, so each laps clearly over the next: level, their broken faces
		-- wove through each other and read as holes. Not by a tunnel's mouth, where it'd open a slit.)
		local back = if k % 2 == 1 and not beside then 2.6 else 0
		local ex, ez = edge(r, a)
		local nx, nz = math.cos(a) / r.rx, math.sin(a) / r.rz
		local nl = math.sqrt(nx * nx + nz * nz)
		nx, nz = nx / nl, nz / nl
		-- Yaw that turns a slab's back (+Z) outward along the normal.
		local yaw = math.atan2(nx, nz)
		local width = per / n * 1.45
		-- (Ice in veins two or three slabs wide, wall and roof alike. The slabs run through each other:
		-- pale and dark picked slab by slab, each showed through its neighbour in scraps, like holes.)
		local icy = (k + seed) % 8 < 2 + math.floor(k / 8 + seed) % 2
		local colour = if icy then ICE_WALL[1 + math.floor(k / 8) % #ICE_WALL] else ROCK[1 + math.floor(hash(seed, math.floor(k / 2), 3) * #ROCK)]
		local mat = if icy then "Glacier" else "Slate"
		-- (The Abyss's finish: its ice tunnel's rock face stands there instead: the Abyss below.)
		local door = r.pit and angleOff(a, 0) < 0.12
		if not hole and not door then
			local h1 = r.h * (0.5 + 0.12 * hash(seed, k, 4))
			local lean = -(0.12 + 0.12 * hash(seed, k, 5))
			local x, y, z = W(ex + nx * (3 + back), h1 / 2 - 2, ez + nz * (3 + back))
			face(list, put(list, nil, "Wall", "Block", x, y, z, ypr(yaw, lean, (hash(seed, k, 6) - 0.5) * 0.12), width, h1, 7 + 3 * hash(seed, k, 7), colour, mat, { solid = true }), seed * 50 + k, 3.4)
			-- A second, thinner slab in front now and then: the wall isn't one smooth ring.
			if hash(seed, k, 8) < 0.45 then
				local x2, y2, z2 = W(ex - nx * 2, h1 * 0.3, ez - nz * 2)
				local slab = put(list, nil, "Wall", "Block", x2, y2, z2, ypr(yaw + (hash(seed, k, 9) - 0.5) * 0.5, -0.2, 0), width * 0.6, h1 * 0.6, 4, colour, mat, { solid = true })
				sculpt(list, slab :: any, "Cliff", CLIFFS[1 + k % #CLIFFS], 0, 0.3, -0.7, ID, width * 0.6 + 2.6, h1 * 0.6 + 2, 6, slab.c, slab.m)
			end
		end
		-- The upper ring (over the tunnels too: their roofs meet it).
		local h2 = r.h * 0.62
		local lean2 = -(0.75 + 0.2 * hash(seed, k, 10))
		local inset = r.h * 0.18
		local x, y, z = W(ex - nx * inset, r.h * 0.62, ez - nz * inset)
		if hole then
			y = math.max(y, OY + TUNNEL_H + 3 + h2 * 0.35)
		end
		do
			local turned = ypr(yaw, lean2, (hash(seed, k, 11) - 0.5) * 0.15)
			local bx, by, bz = apply(turned, 0, 0, back)
			face(list, put(list, nil, "Roof", "Block", x + bx, y + by, z + bz, turned, width * 0.95, h2, 7, colour, mat, { solid = true }), seed * 90 + k, 4)
		end
	end
	-- The roof's middle: a few big tilted slabs.
	local cap = math.max(2, math.ceil(math.max(r.rx, r.rz) / 26))
	for i = -cap + 1, cap - 1 do
		for j = -cap + 1, cap - 1 do
			local u, v = i / cap, j / cap
			if u * u + v * v > 0.85 then
				continue
			end
			local x, y, z = W(r.x + u * r.rx * 0.8, r.h + 2 + (if r.pit then 0 else (i + j) % 2 * 2.6) - (u * u + v * v) * r.h * 0.12, r.z + v * r.rz * 0.8)
			face(list, put(list, nil, "Roof", "Block", x, y, z, ypr(hash(seed, i, j) * math.pi, (hash(seed, j, i) - 0.5) * 0.3, (hash(seed, i + 9, j) - 0.5) * 0.3), r.rx * 0.9 / cap + 14, 8, r.rz * 0.9 / cap + 14, if (i + j) % 2 == 0 then "#3e5a76" else "#48678a", "Slate", { solid = true }), seed * 30 + i * 7 + j, 5, true)
		end
	end
	-- Icicles from the roof.
	local count = math.floor(r.rx * r.rz / 70)
	-- (Over a pit they're extra detail: the Abyss has its own long ones.)
	FINE = r.pit == true
	for k = 1, count do
		local u, v = (hash(seed, k, 20) - 0.5) * 1.6, (hash(seed, k, 21) - 0.5) * 1.6
		if u * u + v * v > 0.8 then
			continue
		end
		local x, y, z = W(r.x + u * r.rx, r.h - 2 - (u * u + v * v) * r.h * 0.35, r.z + v * r.rz)
		spike(list, x, y, z, 4 + 9 * hash(seed, k, 22), 1 + 1.4 * hash(seed, k, 23), hash(seed, k, 24) * math.pi, if k % 3 == 0 then "#e6f7ff" else "#bfe8ff", "Glass", nil, nil, 1.9)
	end
	FINE = false
	-- Crystal clusters round the edge (not round a pit: they'd hang over it).
	local clusters = if r.pit then 0 else math.floor(per / 45)
	for k = 1, clusters do
		local a = k / clusters * 2 * math.pi + hash(seed, k, 30)
		local skip = false
		for _, h in holes do
			if angleOff(a, h) < 0.5 then
				skip = true
			end
		end
		if skip then
			continue
		end
		local ex, ez = edge(r, a, if name == "hall" then 6 else 9) -- (clear of the walls' broken faces, and the Hall's crate)
		local x, y, z = W(ex, -0.5, ez)
		local ids = IceCave.IDS
		local col = COLOURS[ids[1 + (seed + k) % #ids]]
		local f = frame(x, y, z, ypr(math.atan2(math.cos(a), math.sin(a)), -0.35, 0))
		for j = 1, 3 + math.floor(hash(seed, k, 31) * 3) do
			local sub = { x = f.x, y = f.y, z = f.z, r = mul(f.r, ypr(hash(seed, k, j) * 6.28, (hash(seed, j, k) - 0.5) * 0.9, (hash(k, seed, j) - 0.5) * 0.9)) }
			local ox, oy, oz = apply(f.r, (hash(seed, k, j + 40) - 0.5) * 6, 0, (hash(seed, k, j + 50) - 0.5) * 4)
			sub.x, sub.y, sub.z = sub.x + ox, sub.y + oy, sub.z + oz
			-- (The cluster's smaller crystals are extra detail a phone leaves out.)
			FINE = j > 2
			crystal(list, sub, 5 + 10 * hash(seed, k, j + 60), 1.6 + 1.4 * hash(seed, k, j + 70), if j == 1 then col.glow else col.c, j == 1)
			FINE = false
		end
		if k % 2 == 1 then
			list[#list].light = { colour = col.glow, range = 26, brightness = 1.6 }
		end
	end
end

-- A tunnel between two rooms: a floor, leaning walls and a roof of slabs, icicles. (Each end
-- reaches inset studs in from its room's edge: 10, into the room, unless told. starred: the one the
-- star wall stands in: nothing hangs or juts in front of the stars.)
local function tunnelBetween(list: { Piece }, ra: any, rb: any, seed: number, insetA: number?, insetB: number?, starred: boolean?)
	local ang = math.atan2(rb.z - ra.z, rb.x - ra.x)
	local ax, az = edge(ra, ang, insetA or 10)
	local bx, bz = edge(rb, ang + math.pi, insetB or 10)
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	local ux, uz = dx / len, dz / len
	local yaw = math.atan2(ux, uz) -- its back (+Z) along the tunnel
	local mx, mz = (ax + bx) / 2, (az + bz) / 2
	-- (A third of a stud under the rooms' floors where the two overlap: level with them, the snow and
	-- the ice flickered through each other.)
	local x, y, z = W(mx, TUNNEL_FLOOR - 1, mz)
	put(list, nil, "Floor", "Block", x, y, z, rotY(yaw), TUNNEL_W + 8, 2, len + 4, FLOOR_ICE, "Ice", { solid = true })
	local n = math.max(2, math.ceil(len / 10))
	for k = 0, n - 1 do
		local t = (k + 0.5) / n
		local px, pz = ax + dx * t, az + dz * t
		for _, side in { -1, 1 } do
			local sx, sz = px + uz * side * (TUNNEL_W / 2 + 3), pz - ux * side * (TUNNEL_W / 2 + 3)
			local wx, wy, wz = W(sx, TUNNEL_H / 2 - 1, sz)
			local mat = if hash(seed, k, side) < 0.3 then "Glacier" else "Slate"
			local col = if mat == "Glacier" then ICE_WALL[1 + k % #ICE_WALL] else ROCK[1 + math.floor(hash(seed, k, side + 3) * #ROCK)]
			-- (Its back toward the tunnel's middle, leaning in at the top.)
			face(list, put(list, nil, "Wall", "Block", wx, wy, wz, ypr(yaw + math.pi / 2 * side, LEAN_SIGN * (0.14 + 0.1 * hash(seed, k, side + 5)), 0), len / n * 1.4, TUNNEL_H + 4, 7, col, mat, { solid = true }), seed * 20 + k * 2 + side, if starred then 1.5 else 2.8)
			-- (The first and last slabs' ends stand out into the rooms: faced too.)
			if k == 0 or k == n - 1 then
				local slab = list[#list - 1]
				local out = if (slab.r[1] * ux + slab.r[7] * uz > 0) == (k == 0) then -1 else 1
				sculpt(list, slab :: any, "Cliff", CLIFFS[1 + (seed + side + 1) % #CLIFFS], out * (slab.w / 2 + 0.3), 0, 0, rotY(-out * math.pi / 2), slab.d + 1.6, slab.h * 1.03, 2.4, slab.c, slab.m)
			end
		end
		local rx, ry, rz = W(px, TUNNEL_H + 1, pz)
		put(list, nil, "Roof", "Block", rx, ry, rz, ypr(yaw, (hash(seed, k, 9) - 0.5) * 0.15, (hash(seed, k, 10) - 0.5) * 0.25), TUNNEL_W + 16, 6, len / n * 1.3, if k % 2 == 0 then "#3e5a76" else "#5a86aa", if k % 2 == 0 then "Slate" else "Glacier", { solid = true })
		face(list, list[#list], seed * 21 + k, if starred then 1.2 else 3.4, true)
		-- Now and then a few frost crystals at a wall's foot.
		if k % 3 == 1 then
			local side = if hash(seed, k, 15) < 0.5 then -1 else 1
			local cx, cy, cz = W(px + uz * side * (TUNNEL_W / 2 - 0.5), -0.4, pz - ux * side * (TUNNEL_W / 2 - 0.5))
			local face = math.atan2(-uz * side, ux * side) -- (leaning in, away from the wall)
			FINE = true
			for j = 1, 3 do
				local f = frame(cx + ux * (j - 2) * 1.6, cy, cz + uz * (j - 2) * 1.6, ypr(face + (hash(seed, k, j + 16) - 0.5), -0.5 + 0.3 * hash(seed, k, j + 17), 0))
				crystal(list, f, 2.4 + 3 * hash(seed, k, j + 18), 0.9 + 0.5 * hash(seed, k, j + 19), if j == 2 then "#7fdcff" else "#c6efff", j == 2)
			end
			FINE = false
		end
		if hash(seed, k, 11) < 0.7 and not starred then
			local ix, iy, iz = W(px + uz * (hash(seed, k, 12) - 0.5) * 12, TUNNEL_H - 2, pz - ux * (hash(seed, k, 12) - 0.5) * 12)
			spike(list, ix, iy, iz, 3 + 5 * hash(seed, k, 13), 1 + hash(seed, k, 14), yaw, "#d4f1ff", "Glass", nil, nil, 0.6)
		end
	end
	-- A glow strip of ice in the floor's middle, lighting the way.
	-- (Inlaid in the tunnel's floor: under the rooms' floors at its ends, so it shows only in the tunnel.)
	local gx, gy, gz = W(mx, TUNNEL_FLOOR + 0.12, mz)
	put(list, nil, "Glow", "Block", gx, gy, gz, rotY(yaw), 0.8, 0.08, len - 6, "#7fdcff", "Neon", { t = 0.7 })
end
local function tunnel(list: { Piece }, a: string, b: string, seed: number)
	tunnelBetween(list, ROOMS[a], ROOMS[b], seed, nil, nil, b == "vault")
end

-- A frozen waterfall falling from (x, top, z), width wide, its front +Z of the way yaw faces:
-- sheets of fluted ice overlapping in two layers over a solid heart, heaped ice where it splashed.
-- back: it's seen from behind as well.
local function frozenFalls(list: { Piece }, x: number, top: number, z: number, yaw: number, width: number, bottom: number, seed: number, back: boolean?)
	local f = frame(x, 0, z, rotY(yaw))
	local high = top - bottom
	put(list, f, "FallsHeart", "Block", 0, bottom + high / 2 - 0.6, 0, ID, width - 1.6, high - 1.6, 1.6, "#9fd6f2", "Glacier", { t = 0.1, solid = true })
	local n = math.max(2, math.ceil(width / 7))
	for _, side in if back then { 1, -1 } else { 1 } do
		local turned = if side == 1 then rotY(math.pi) else ID
		for k = 0, n - 1 do
			local u = -width / 2 + (k + 0.5) * width / n
			local tall = high + 0.6 + 1.6 * hash(seed, k, side + 1)
			sculpt(list, f, "Falls", if (k + seed) % 2 == 0 then "icefallA" else "icefallB", u, bottom + tall / 2, side * (1.9 + 0.5 * hash(seed, k, 2)), turned, width / n * 1.16, tall, 4.2, if k % 2 == 0 then "#d3effc" else "#b9e2f7", "Glacier")
		end
		-- (The front layer: shorter runs that froze later, over the joins. Solid, like the sheets:
		-- see-through, their sunk tops were drawn in front.)
		for k = 1, n - 1 do
			local u = -width / 2 + k * width / n
			local tall = high * (0.45 + 0.4 * hash(seed, k, side + 5))
			sculpt(list, f, "Falls", if (k + seed) % 2 == 0 then "tongueB" else "tongueA", u, bottom + tall / 2, side * 2.1, turned, width / n * 0.9, tall, 5.4, "#e8f8ff", "Glacier")
		end
		for k = 0, n * 2 - 1 do
			local u = -width / 2 + (k + 0.5) * width / (n * 2)
			local s = 1 + 0.6 * hash(seed, k, 9)
			put(list, f, "Splash", "Ball", u, bottom + 0.3, side * (4.2 + hash(seed, k, 8)), rotY(hash(seed, k, 7) * 3), 4.4 * s, 1.9 * s, 3.2 * s, "#e3f5fe", "Glacier", { t = 0.05 })
		end
	end
end

local function buildCave(): { Piece }
	local list: { Piece } = {}
	room(list, "hall", 11, FLOOR_SNOW, "Snow")
	room(list, "gallery", 23, FLOOR_SNOW, "Snow")
	room(list, "falls", 37, FLOOR_ICE, "Ice")
	room(list, "echo", 41, FLOOR_SNOW, "Snow")
	room(list, "lake", 53, FLOOR_SNOW, "Snow")
	room(list, "vault", 67, "#cfe9f7", "Ice")
	-- (The Abyss needs its walls and roof too: without them, from the run you saw out past the cave
	-- into the void. Its pit walls below are drawn with the run.)
	room(list, "void", 71, FLOOR_SNOW, "Snow")
	for i, t in TUNNELS do
		tunnel(list, t[1], t[2], 100 + i)
	end

	-- Frost Hall: the way out (a frosted glow where you came in), the explorer's notes, and an
	-- icicle curtain over the east alcove with the Cyan crystal behind it.
	do
		local h = ROOMS.hall
		local x, y, z = W(h.x, 0, h.z + h.rz + 2)
		put(list, nil, "WayOut", "Block", x, y + 10, z, ID, TUNNEL_W, 20, 2, "#dff6ff", "Neon", { t = 0.35, light = { colour = "#bfefff", range = 30, brightness = 2 } })
		frozenFalls(list, x, y + 21, z - 2, math.pi, TUNNEL_W + 2, y, 3)
		put(list, nil, "Lintel", "Block", x, y + 27, z + 1, ypr(0, -0.15, 0), TUNNEL_W + 16, 14, 8, "#45637f", "Slate", { solid = true })
		face(list, list[#list], 903, 3)
		-- Rock either side of it, closing the slits between the falls and the walls (you could see
		-- out past the cave through them).
		for _, side in { -1, 1 } do
			put(list, nil, "Jamb", "Block", x + side * 19, y + 19, z - 1, ypr(0, 0, side * 0.04), 16, 42, 8, ROCK[2], "Slate", { solid = true })
			face(list, list[#list], 905 + side, 3)
		end
		-- Explorer's notes: a crate, a lantern, a journal on a stand.
		local cx, cy, cz = W(h.x + 18, 0, h.z + 12)
		crate(list, nil, cx, cy + 1.5, cz, rotY(0.3), 4, 3, 3, "#8a5a33", { solid = true })
		lantern(list, nil, cx, cy + 3.6, cz, rotY(0.3), 1, { colour = "#ffb04a", range = 18, brightness = 1.5 })
		put(list, nil, "Stand", "Block", cx - 5, cy + 2, cz - 2, rotY(0.6), 0.5, 4, 0.5, "#6b4426", "Wood", { solid = true })
		-- (A wooden board leaning back on its stand, its face turned to where you arrive.)
		local jyaw = math.atan2(13, -6)
		put(list, nil, "Journal", "Block", cx - 5, cy + 4.7, cz - 2, mul(rotY(jyaw), rotX(0.45)), 3.8, 2.7, 0.3, "#9a6a3c", "WoodPlanks", { text = "Four crystals sleep in these caves. Light them as the stars say.", textFace = "Front", tc = "#2a1708" })
		put(list, nil, "Frame", "Block", cx - 5, cy + 4.7, cz - 2, mul(rotY(jyaw), rotX(0.45)), 4.2, 3.1, 0.1, "#5a3a1e", "Wood")
		-- The alcove's curtain of icicles (from floor to roof, gaps between to slip through).
		-- (A row across the way to the alcove, 11 in from the wall.)
		local ca, sa = math.cos(ALCOVE_A), math.sin(ALCOVE_A)
		local ax, ay, az = W(h.x + (h.rx - 11) * ca, 0, h.z + (h.rz - 11) * sa)
		for k = 0, 8 do
			local u = -9 + k * 2.3
			if k == 4 or k == 5 then
				continue -- the gap
			end
			local r = 1.4 + 0.5 * hash(k, 3)
			-- (A hanging one and a standing one grown together, the post you bump into inside them.)
			local cx, cz = ax - sa * u, az + ca * u
			put(list, nil, "CurtainBump", "Cylinder", cx, ay + 9, cz, rotZ(math.pi / 2), 18, r, r, "#d6f2ff", "Glacier", { t = 1, solid = true })
			local low = 5 + 4 * hash(k, 4)
			spike(list, cx, ay + low - 2.5, cz, low + 2, r * 1.9, k, "#d6f2ff", "Glacier", true, 0.08, nil)
			list[#list].y = ay + (low + 2) / 2 - 0.5
			spike(list, cx, ay + 22, cz, 22 - low + 2.4, r * 2.1, k, "#e6f7ff", "Glacier", nil, 0.08)
		end
	end

	-- Crystal Gallery: a chasm across its middle, an ice bridge over it, steps down at one end;
	-- giant crystals.
	do
		local g = ROOMS.gallery
		local cw = CHASM_W
		-- The chasm: the room's floor is cut by a trench along x, falling away into black (a void
		-- like the Abyss: fall in and you die). Rock for its top few studs, then dark to the bottom.
		local x, y, z = W(g.x, CHASM_Y - 1, g.z - 2)
		put(list, nil, "Void", "Block", x, y, z, ID, g.rx * 2 + 8, 2, cw + 4, "#000000", "SmoothPlastic", { solid = true })
		for _, side in { -1, 1 } do
			-- (Its rock lip stands a little proud of the floor's edge and under its top: level with the
			-- floor, tilted, the two flickered through each other along the chasm.)
			local wx, wy, wz = W(g.x, -4.3, g.z - 2 + side * (cw / 2 + 1.7))
			put(list, nil, "ChasmWall", "Block", wx, wy, wz, ID, g.rx * 2 + 8, 8, 4, "#4a6d8e", "Slate", { solid = true })
			for k = 0, 5 do
				local cwide = (g.rx * 2 + 8) / 6
				sculpt(list, nil, "Cliff", CLIFFS[1 + k % #CLIFFS], wx + (k - 2.5) * cwide, wy - 0.4, wz - side * 2.1, if side == 1 then rotZ(math.pi * (k % 2)) else mul(rotY(math.pi), rotZ(math.pi * (k % 2))), cwide * 1.08, 8, 2, "#4a6d8e", "Slate")
			end
			local dx, dy, dz = W(g.x, (CHASM_Y - 8) / 2, g.z - 2 + side * (cw / 2 + 2.2))
			put(list, nil, "ChasmWall", "Block", dx, dy, dz, ID, g.rx * 2 + 8, -CHASM_Y - 6, 4, "#04070b", "SmoothPlastic", { solid = true })
			-- Its ends, under where the room's walls stand.
			-- (Its top under the floor's, not level with it.)
			local ex, ey, ez = W(g.x + side * (g.rx + 2), (CHASM_Y - 2 - 0.5) / 2, g.z - 2)
			put(list, nil, "ChasmEnd", "Block", ex, ey, ez, ID, 4.4, -CHASM_Y + 1.5, cw + 9, "#04070b", "SmoothPlastic", { solid = true })
		end
		-- Crystal clusters growing out of its walls, glowing in the dark far below the bridge.
		for k = 1, 6 do
			local side = if k % 2 == 0 then -1 else 1
			local cx, cy, cz = W(g.x + ((k - 0.5) / 6 - 0.5) * g.rx * 1.6 + (hash(k, 51) - 0.5) * 6, -11 - 14 * hash(k, 52), g.z - 2 + side * (cw / 2 + 0.2))
			wallCluster(list, cx, cy, cz, if side == 1 then math.pi else 0, 0.8 + 0.5 * hash(k, 53), if k % 3 == 0 then "#9a5cff" else "#3ad8ff", k + 500, true)
		end
		-- The room's floor disc covers the trench: lay two half floors instead (the disc above is
		-- replaced by these: see the "gallery" floor fix below).
		-- The ice bridge.
		-- (Its ends lie on the floor, a little proud of it so the two don't flicker.)
		local bx, by, bz = W(g.x + 4, -0.45, g.z - 2)
		put(list, nil, "Bridge", "Block", bx, by, bz, ID, 9, 1.2, cw + 8, "#cdeeff", "Ice", { solid = true, t = 0.15 })
		sculpt(list, nil, "Crack", "cracksB", bx + 1, by + 0.62, bz - 2, rotY(1), 7, 0.05, 9, "#f2fbff", "Neon", { t = 0.55 })
		for _, side in { -1, 1 } do
			for k = 0, 4 do
				put(list, nil, "Rail", "Cylinder", bx + side * 4.2, by + 1.6, bz - cw / 2 - 2 + k * (cw + 4) / 4, rotZ(math.pi / 2), 3, 0.8, 0.8, "#e6f8ff", "Glacier", { t = 0.2 })
			end
			put(list, nil, "Rail", "Block", bx + side * 4.2, by + 3.2, bz, ID, 0.7, 0.5, cw + 4, "#e6f8ff", "Glacier", { t = 0.2 })
			-- Icicles under the bridge's sides, and along the chasm's lips.
			for k = 0, 1 do
				fringe(list, frame(bx, by - 0.5, bz), side * 4.3, 0, (k - 0.5) * cw / 2, rotY(math.pi / 2), cw / 2 + 0.4, 3.6, k + side)
			end
			for k = 0, 7 do
				local u = (k - 3.5) * g.rx / 4.2
				fringe(list, frame(x, OY - 0.4, z), u, 0, side * (cw / 2 - 0.5), ID, g.rx / 4.2 + 0.6, 3 + 3 * hash(k, side, 54), k)
			end
		end
		-- Giant crystals.
		local giants: { { any } } = { { -30, 22, "v", 22 }, { 32, 24, "c", 18 }, { -26, -30, "p", 16 }, { 30, -28, "g", 20 } }
		for k, spot in giants do
			local cx, cy, cz = W(g.x + spot[1], -0.5, g.z + spot[2])
			local col = COLOURS[spot[3]]
			for j = 1, 4 do
				local f = frame(cx + (hash(k, j) - 0.5) * 8, cy, cz + (hash(j, k) - 0.5) * 8, ypr(hash(k, j, 2) * 6.28, (hash(k, j, 3) - 0.5) * 0.7, (hash(k, j, 4) - 0.5) * 0.7))
				crystal(list, f, spot[4] * (0.5 + 0.5 * hash(k, j, 5)), 2.6 + 2 * hash(k, j, 6), if j == 1 then col.glow else col.c, j == 1)
			end
			list[#list].light = { colour = col.glow, range = 34, brightness = 2 }
		end
	end

	-- Frozen Falls: a great frozen waterfall down the back wall into a frozen pool, ice stairs
	-- climbing behind it to a ledge.
	do
		local f = ROOMS.falls
		local backZ = f.z - f.rz + 8
		local x, _, _ = W(f.x + 6, 0, 0)
		local _, _, z = W(0, 0, backZ + 10)
		frozenFalls(list, x, OY + f.h - 4, z, 0, 34, OY, 9, true)
		-- (Cold light at their foot, raking up the ice, and a little behind them over the ledge.)
		put(list, nil, "FallsGlow", "Ball", x - 7, OY + 7, z + 15, ID, 1, 1, 1, "#a6ecff", "Neon", { t = 1, light = { colour = "#a6ecff", range = 44, brightness = 2.6 } })
		put(list, nil, "FallsGlow", "Ball", x + 4, OY + 26, z + 11, ID, 1, 1, 1, "#8fd8ff", "Neon", { t = 1, light = { colour = "#8fd8ff", range = 40, brightness = 2 } })
		local px, py, pz = W(f.x + 6, -0.6, backZ + 24)
		put(list, nil, "Pool", "Cylinder", px, py, pz, rotZ(math.pi / 2), 1.4, 26, 26, "#a9dcf5", "Ice", { t = 0.15, solid = true })
		-- The ledge behind the falls and the stairs up to it (round the falls' west side).
		-- (Reaching a stud under the stairs' top step, so the two meet without a seam.)
		local lx, ly, lz = W(f.x + 1, LEDGE_Y - 1, backZ + 3)
		put(list, nil, "Ledge", "Block", lx, ly, lz, ID, 38, 2, 8, "#cfe9f7", "Ice", { solid = true })
		put(list, nil, "LedgeRock", "Block", lx, ly - LEDGE_Y / 2, lz - 1, ID, 38, LEDGE_Y - 2, 7, "#45637f", "Slate", { solid = true })
		local steps = 12
		-- (Each tread exactly a step deep and its rock a little narrower and right under it: treads
		-- that overlapped their neighbours, and rock flush with their sides, flickered.)
		-- (The top step, level with the ledge, stops where the ledge starts rather than lying in it.)
		for k = 0, steps - 1 do
			local tw = if k == steps - 1 then 6 else 8
			local sx, sy, sz = W(f.x - 24 + tw / 2, (k + 1) * LEDGE_Y / steps - 0.7, backZ + 33 - k * 2.4)
			put(list, nil, "Stair", "Block", sx, sy, sz, ID, tw, 1.4, 2.4, if k % 2 == 0 then "#d9f1fd" else "#c4e6f8", "Ice", { solid = true })
			put(list, nil, "StairRock", "Block", sx, (OY - 1 + sy - 0.7) / 2, sz, ID, tw - 0.3, sy - 0.7 - (OY - 1), 2.4, "#4f6f8f", "Slate", { solid = true })
			-- Snow banked at the back of each tread, frost down its front edge.
			put(list, nil, "StepSnow", "Block", sx, sy + 0.72, sz - 0.8, ypr(0, 0.25, 0), tw - 0.4, 0.25, 0.8, "#f4f9ff", "Snow")
			put(list, nil, "StepFrost", "Block", sx, sy + 0.2, sz + 1.3, ID, tw - 0.2, 0.9, 0.06, "#eaf7ff", "Glacier", { t = 0.35 })
		end
		-- The expedition's rope handrail up the open side: posts every third step, rope between.
		local tops = {}
		for k = 0, steps - 1, 3 do
			local px, py, pz = W(f.x - 20 + 3.7, (k + 1) * LEDGE_Y / steps - 0.7, backZ + 33 - k * 2.4)
			put(list, nil, "RailPost", "Cylinder", px, py + 2.2, pz, rotZ(math.pi / 2), 3.6, 0.35, 0.35, "#6b4426", "Wood")
			put(list, nil, "PostCap", "Ball", px, py + 4.05, pz, ID, 0.5, 0.5, 0.5, "#f4f9ff", "Snow")
			table.insert(tops, { px, py + 3.7, pz })
		end
		for k = 1, #tops - 1 do
			local a, b = tops[k], tops[k + 1]
			-- (Sagging a little in the middle: two lengths meeting low.)
			local mx, my, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 - 0.35, (a[3] + b[3]) / 2
			for _, seg in { { a, { mx, my, mz } }, { { mx, my, mz }, b } } do
				local p, q = seg[1], seg[2]
				local ex, ey, ez = q[1] - p[1], q[2] - p[2], q[3] - p[3]
				put(list, nil, "Rope", "Cylinder", (p[1] + q[1]) / 2, (p[2] + q[2]) / 2, (p[3] + q[3]) / 2, axisX(ex, ey, ez), math.sqrt(ex * ex + ey * ey + ez * ez) + 0.1, 0.18, 0.18, "#b08a55", "Fabric")
			end
		end
	end

	-- Echo Tunnels: ice stairs up to a ledge, and an ice slide down the far side into a nook.
	do
		local e = ROOMS.echo
		local top = SLIDE_TOP
		-- (The last step ends where the ledge begins, not under it.)
		local bx, _, bz = W(e.x - 12.4, 0, e.z - 4)
		-- (Twelve low steps: about a stud each, so you walk up them. Each tread exactly a step deep
		-- and its rock a little narrower and right under it: treads that overlapped their neighbours,
		-- and rock flush with their sides, flickered pink and blue down the stairs' side.)
		for k = 0, 11 do
			local sy = OY + (k + 1) * top / 12 - 0.7
			put(list, nil, "Stair", "Block", bx + k * 1.6, sy, bz, ID, 1.6, 1.4, 9, if k % 2 == 0 then "#d9f1fd" else "#c4e6f8", "Ice", { solid = true })
			put(list, nil, "StairRock", "Block", bx + k * 1.6, (OY - 1 + sy - 0.7) / 2, bz, ID, 1.6, sy - 0.7 - (OY - 1), 8.7, "#4f6f8f", "Slate", { solid = true })
		end
		local px, py, pz = W(e.x + 10, top - 1, e.z - 4)
		put(list, nil, "Top", "Block", px, py, pz, ID, 8, 2, 10, "#cfe9f7", "Ice", { solid = true })
		put(list, nil, "TopRock", "Block", px, (OY - 1 + py - 1) / 2, pz, ID, 7.7, py - 1 - (OY - 1), 9.7, "#45637f", "Slate", { solid = true })
		-- The slide: a tilted ice chute from the top down to the nook's floor, with low sides.
		local run = 14
		local ang = math.atan2(top, run)
		local cx, cy, cz = W(e.x + 10, top / 2 - 0.5, e.z - 4 + 5 + run / 2)
		-- (Pitched so it falls away from the ledge: high at the ledge's edge, down at the nook. It was
		-- pitched the other way, rising from the ledge's foot into the air, a walkway into a wall.)
		local tilt = ypr(0, ang, 0)
		put(list, nil, "Slide", "Block", cx, cy, cz, tilt, 7, 1, math.sqrt(run * run + top * top) + 1, "#bfe8fb", "Ice", { solid = true, t = 0.1 })
		local len = math.sqrt(run * run + top * top) + 1
		for _, side in { -1, 1 } do
			put(list, nil, "SlideSide", "Block", cx + side * 3.8, cy + 1, cz, tilt, 0.8, 2, len, "#e6f8ff", "Glacier", { solid = true, t = 0.2 })
			-- Rounded rails along the sides' tops.
			local rx, ry, rz = apply(tilt, side * 3.8, 2.05, 0)
			put(list, nil, "SlideRail", "Cylinder", cx + rx, cy + ry, cz + rz, mul(tilt, rotY(math.pi / 2)), len, 0.9, 0.9, "#f2fbff", "Glacier", { t = 0.15 })
		end
		-- A glowing streak of clear ice down its middle, and a snow bank where you land.
		local gx, gy, gz = apply(tilt, 0, 0.6, 0)
		put(list, nil, "SlideGlow", "Block", cx + gx, cy + gy, cz + gz, tilt, 1.6, 0.06, len - 1.5, "#8fe9ff", "Neon", { t = 0.55 })
		local lx, _, lz = W(e.x + 10, 0, e.z - 4 + 5 + run + 3)
		put(list, nil, "LandingSnow", "Ball", lx, OY + 0.1, lz, ID, 9, 1.4, 5, "#f4f9ff", "Snow")
		-- The ledge at the top: a snow cap, icicles under its lip, and a wooden arrow from the
		-- expedition pointing down the chute.
		local tx, ty, tz = W(e.x + 10, top, e.z - 4)
		put(list, nil, "TopSnow", "Block", tx, ty + 0.07, tz - 1, ID, 7.4, 0.08, 7, "#f4f9ff", "Snow")
		for k = 0, 5 do
			spike(list, tx - 3.6 + k * 1.45, ty - 2.1, tz - 5.2, 1.2 + 1.6 * hash(k, 171), 0.55, 0, "#d4f1ff", "Glass")
		end
		local sx, sy, sz = W(e.x + 13.2, top, e.z - 4 - 3)
		put(list, nil, "SignPost", "Block", sx, sy + 1.6, sz, ID, 0.3, 3.2, 0.3, "#6b4426", "Wood")
		put(list, nil, "SlideSign", "Block", sx - 0.2, sy + 2.9, sz + 0.9, rotY(math.pi / 2), 0.2 + 2.6 - 0.2, 0.9, 0.2, "#9a6a3c", "WoodPlanks", { text = "SLIDE THIS WAY >", textFace = "Front", tc = "#2a1708", font = "hand" })
	end

	-- The Frozen Lake: glassy ice over dark water, fish frozen in it, cracks, an aurora across the
	-- roof, four pedestals round it, the ice wall to the vault with the stars on it.
	do
		local l = ROOMS.lake
		local lx, _, lz = W(l.x, -0.4, l.z)
		local lr = LAKE_R
		put(list, nil, "LakeBed", "Cylinder", lx, OY + 0.1, lz, rotZ(math.pi / 2), 0.2, lr * 2 + 2, lr * 2 + 2, "#0f3552", "Slate")
		put(list, nil, "LakeIce", "Cylinder", lx, OY + 0.9, lz, rotZ(math.pi / 2), 0.6, lr * 2, lr * 2, "#8fd8f6", "Ice", { t = 0.4, solid = true })
		-- The snowy shore round it: a ring of low banks (it was a whole snow disc, which hid the dark
		-- water, the frozen fish and the bubbles under the ice).
		local banks = 28
		for k = 0, banks - 1 do
			local a = k / banks * 2 * math.pi
			local rr = lr + 1
			put(list, nil, "LakeRim", "Ball", lx + math.cos(a) * rr, OY + 0.4, lz + math.sin(a) * rr, rotY(math.atan2(-math.cos(a), -math.sin(a))), 2 * math.pi * rr / banks * 1.35, 1.6, 3.6, "#e9f5fc", "Snow", { solid = true })
		end
		local fishColours = { "#ff8a3d", "#ffd24a", "#ff5a7a", "#7cf5b0" }
		for k = 1, 10 do
			local a, d = hash(k, 5) * 6.28, (0.2 + 0.7 * hash(k, 6)) * lr * 1.1
			local fx, fy, fz = lx + math.cos(a) * d * 0.85, OY + 0.45, lz + math.sin(a) * d * 0.85
			local yaw = hash(k, 7) * 6.28
			local col = fishColours[1 + k % #fishColours]
			local fr = frame(fx, fy, fz, rotY(yaw))
			-- (Lying over on its side in the ice, so its shape reads from above.)
			sculpt(list, fr, "Fish", "fish", 0, 0, 0, rotZ(math.pi / 2), 0.7, 2, 3.8, col, "SmoothPlastic")
		end
		for k = 1, 6 do
			local a = (k + 0.6 * hash(k, 8)) / 6 * 6.28
			local d = (0.3 + 0.55 * hash(k, 9)) * lr
			local cx, cy, cz = lx + math.cos(a) * d, OY + 1.26, lz + math.sin(a) * d
			local s = 12 + 12 * hash(k, 11)
			sculpt(list, nil, "Crack", if k % 2 == 0 then "cracksA" else "cracksB", cx, cy, cz, rotY(hash(k, 10) * 6.28), s, 0.06, s, "#d8f1fb", "Neon", { t = 0.68 })
		end
		-- The aurora: three soft bands of light waving across the roof.
		local bands = { "#48ffb0", "#58c8ff", "#b46bff" }
		for b, colour in bands do
			-- (One long ribbon each, hung in folds; client/IceCave drifts them slowly.)
			local wx, wy, wz = W(l.x, l.h - 15 - b * 2.5, l.z - 30 + b * 16)
			sculpt(list, nil, "Aurora", if b % 2 == 0 then "ribbonB" else "ribbonA", wx, wy, wz, ypr((b - 2) * 0.12, 0.25 * (b - 2), 0), l.rx * 1.5, 5, 22, colour, "Neon", { t = 0.5, tag = `aurora:{b}` })
			sculpt(list, nil, "Aurora", if b % 2 == 0 then "ribbonB" else "ribbonA", wx, wy + 3.6, wz, ypr((b - 2) * 0.12, 0.25 * (b - 2), 0), l.rx * 1.5, 12, 22, colour, "Neon", { t = 0.82, tag = `aurora:{b}` })
		end
		-- Big pale light over the lake.
		local tx, ty, tz = W(l.x, l.h - 12, l.z)
		put(list, nil, "Glow", "Ball", tx, ty, tz, ID, 1, 1, 1, "#bfefff", "Neon", { t = 1, light = { colour = "#8fe0ff", range = 60, brightness = 2.2 } })
		-- The pedestals.
		for _, id in IceCave.IDS do
			local p = IceCave.PEDESTALS[id]
			local col = COLOURS[id]
			put(list, nil, "Base", "Cylinder", p.x, p.y + 0.8, p.z, rotZ(math.pi / 2), 1.6, 9.4, 9.4, "#6a7f95", "Slate", { solid = true })
			put(list, nil, "Column", "Cylinder", p.x, p.y + 4.1, p.z, rotZ(math.pi / 2), 5, 5, 5, "#8ea6bd", "Marble", { solid = true })
			put(list, nil, "Bowl", "Cylinder", p.x, p.y + 7.2, p.z, rotZ(math.pi / 2), 1.2, 7, 7, "#5c7189", "Slate", { solid = true })
			-- Its colour, in the ring round its foot (dim until lit) and a gem in its face.
			put(list, nil, "Rune", "Cylinder", p.x, p.y + 1.8, p.z, rotZ(math.pi / 2), 0.25, 10.2, 10.2, col.c, "Glass", { t = 0.3, tag = `dark:{id}` })
			put(list, nil, "Rune", "Cylinder", p.x, p.y + 1.8, p.z, rotZ(math.pi / 2), 0.25, 10.2, 10.2, col.glow, "Neon", { tag = `lit:{id}` })
			-- (The gem faces the lake's middle.)
			local yaw = math.atan2(ROOMS.lake.x + OX - p.x, ROOMS.lake.z + OZ - p.z)
			local fr = frame(p.x, p.y + 4.4, p.z, rotY(yaw))
			put(list, fr, "Gem", "Block", 0, 0, 2.55, rotZ(math.pi / 4), 1.3, 1.3, 0.4, col.glow, "Neon")
			-- Lit: its crystal stands in the bowl, a beam of light up to the roof.
			crystal(list, frame(p.x, p.y + 7.6, p.z), 6, 1.6, col.glow, true, { tag = `lit:{id}` })
			put(list, nil, "Beam", "Cylinder", p.x, p.y + 7.8 + 20, p.z, rotZ(math.pi / 2), 40, 2.4, 2.4, col.glow, "Neon", { t = 0.75, tag = `lit:{id}`, light = { colour = col.glow, range = 30, brightness = 2 } })
		end
	end

	-- The Frozen Vault's ice wall (in the tunnel from the lake), with the four stars in it.
	do
		local l, vr = ROOMS.lake, ROOMS.vault
		local ang = math.atan2(vr.z - l.z, vr.x - l.x)
		local ax, az = edge(l, ang, 6)
		local yaw = math.atan2(math.cos(ang), math.sin(ang)) -- its back toward the vault
		local x, y, z = W(ax + math.cos(ang) * 8, 0, az + math.sin(ang) * 8)
		local fr = frame(x, y, z, rotY(yaw))
		-- The wall: thick glacier ice with frost in it, filling the tunnel.
		put(list, fr, "IceWall", "Block", 0, TUNNEL_H / 2 + 1, 0, ID, TUNNEL_W + 10, TUNNEL_H + 4, 4, "#bfe8fb", "Glacier", { t = 0.25, solid = true, tag = "wall" })
		for k, c in { { -1, 0.2 }, { 1, 0.22 } } do
			-- (Fine cracks standing in its face, either side, clear of the stars over them.)
			sculpt(list, fr, "Frost", if k == 1 then "cracksA" else "cracksB", c[1] * (TUNNEL_W / 2 - 3), TUNNEL_H * c[2], -2.06, rotX(-math.pi / 2), 8, 0.1, 9, "#f4fcff", "Neon", { t = 0.5, tag = "wall" })
		end
		-- The stars: the order to light the pedestals, left to right as you face it, 1 to 4.
		for i, id in IceCave.ORDER do
			local u = (2.5 - i) * 4.1 -- (facing the wall, its -x is on your right)
			-- (Cut in the ice, waiting; then burning in a ring of light once its pedestal is lit, so
			-- the wall shows how far along the order you are.)
			sculpt(list, fr, "Star", "star", u, TUNNEL_H - 5, -2.3, ID, 4.6, 4.6, 0.9, COLOURS[id].glow, "Neon", { tag = `starwait:{id}` })
			sculpt(list, fr, "Star", "star", u, TUNNEL_H - 5, -2.3, ID, 5.4, 5.4, 1.1, COLOURS[id].glow, "Neon", { tag = `starlit:{id}`, light = { colour = COLOURS[id].glow, range = 14, brightness = 1.6 } })
			sculpt(list, fr, "StarRing", "halo", u, TUNNEL_H - 5, -2.3, ID, 5.4, 5.4, 0.3, "#f4fbff", "Neon", { tag = `starlit:{id}` })
			put(list, fr, "Number", "Block", u, TUNNEL_H - 9.4, -2.25, ID, 3.2, 3.2, 0.2, "#ffffff", "Glass", { t = 1, text = tostring(i), textFace = "Front", tag = "wall" })
		end
		-- Once open: shards of the wall lie about the tunnel's floor.
		for k = 1, 16 do
			local u = (hash(k, 13) - 0.5) * TUNNEL_W
			local vv = -2 - hash(k, 14) * 12
			local s = 1 + 2.6 * hash(k, 15)
			sculpt(list, fr, "Shard", if k % 2 == 0 then "crystalA" else "crystalB", u, s * 0.3 + TUNNEL_FLOOR, vv, ypr(hash(k, 16) * 6.28, 1.2 + (hash(k, 17) - 0.5) * 0.7, (hash(k, 18) - 0.5) * 1.2), s * 0.9, s * 1.5, s * 0.7, "#cdefff", "Glacier", { t = 0.1, tag = "shard" })
		end
	end

	-- The Frozen Vault: a plinth with a car frozen in a block of ice (client/IceCave fits the
	-- car), heaps of frozen coins, and the chest.
	do
		local px, py, pz = IceCave.CAR.x, OY, IceCave.CAR.z
		put(list, nil, "Plinth", "Cylinder", px, py + 1, pz, rotZ(math.pi / 2), 2, 28, 28, "#8aa2b8", "Marble", { t = 1, solid = true })
		do
			local sh = CaveShapes.SHAPES.dais
			sculpt(list, nil, "Stand", "dais", px + sh.centre.x, py + sh.centre.y, pz + sh.centre.z, ID, sh.size.x, sh.size.y, sh.size.z, "#8aa2b8", "Marble")
		end
		-- The car frozen in one clean block of ice (Kegan, 2026-12-21: a jumble of slabs and chunks
		-- read as a mess, a single clear box as a glass case). A smooth block of Ice, a layer of snow lying flat on its top (mounds sunk into it, nothing floating), a
		-- row of icicles off its long top edges and frost banked round its foot on the plinth.
		do
			local ib = frame(px, py, pz, rotY(0.5))
			-- (Just over the car: it stands 4.8 high and reaches 7.2 by 4.5 from the middle.)
			local HX, HY, HZ = 7.8, 2.8, 5
			local base = 2 -- (the plinth's top)
			local CY = base + HY
			local ICE = "#a9dcf4"
			put(list, ib, "IceBlock", "Block", 0, CY, 0, ID, HX * 2, HY * 2, HZ * 2, ICE, "Ice", { t = 0.35, solid = true, tag = "carIce" })
			-- Snow lying flat over the top with a small lip over the edges, and two soft mounds sunk into it.
			put(list, ib, "Snow", "Block", 0, CY + HY + 0.3, 0, ID, HX * 2 + 0.7, 0.6, HZ * 2 + 0.7, "#f4fbff", "Snow", { tag = "carIce" })
			for k = 1, 2 do
				put(list, ib, "Snow", "Ball", (k - 1.5) * 6, CY + HY + 0.45, (k - 1.5) * 1.4, ypr(k, 0, 0), 5.5, 0.9, 4, "#f4fbff", "Snow", { tag = "carIce", fine = true })
			end
			-- Icicles hanging from under the snow lip, against the long faces: turned so their point
			-- shows from the front (the thin side lies against the ice), solid pale ice.
			for _, sz in { -1, 1 } do
				for k = 1, 6 do
					local u = -HX + 1.5 + (k - 1) * (HX * 2 - 3) / 5 + (hash(k, sz + 5) - 0.5) * 1.2
					local w = 0.3 + hash(k, sz + 9) * 0.1
					local wx, wy, wz = apply(ib.r, u, CY + HY, sz * (HZ + w / 2))
					local was = FINE
					FINE = true
					spike(list, px + wx, py + wy, pz + wz, 0.9 + hash(k, sz + 7) * 1.1, w, 0.5 + math.pi / 2, "#d3efff", "Ice", nil, 0)
					FINE = was
				end
			end
			-- Frost banked along the long faces: long, low drifts lying along the block, sunk into the plinth.
			for _, sz in { -1, 1 } do
				for _, sx in { -1, 1 } do
					put(list, ib, "Frost", "Ball", sx * 3.6, base, sz * (HZ + 0.2), ID, 8, 0.9, 1.8, "#eef8ff", "Snow", { tag = "carIce", fine = true })
				end
			end
		end
		put(list, nil, "Glow", "Ball", px, py + 22, pz, ID, 1, 1, 1, "#bfefff", "Neon", { t = 1, light = { colour = "#7fd8ff", range = 40, brightness = 2.5 } })
		-- Holt's own car, stuck fast for good (the prize is the Glacier at the top of the Deep Freeze):
		-- his note on a stake by the plinth, facing the chest, so nobody hunts for a way to win it.
		do
			local sx, sz = px - 15.2, pz + 8
			local fr = frame(sx, py, sz, rotY(math.pi / 2))
			put(list, fr, "NoteStake", "Block", 0, 1.6, 0.25, ID, 0.35, 3.2, 0.35, "#6b4a2b", "WoodPlanks")
			put(list, fr, "NoteBoard", "Block", 0, 3.6, 0, rotX(0.15), 4.6, 2.6, 0.22, "#9a6a3c", "WoodPlanks")
			put(list, fr, "Note", "Block", 0, 3.6, -0.12, rotX(0.15), 4.2, 2.2, 0.05, "#efe3c2", "Fabric", { text = "MY WRAITH. Froze solid. Leave her be. THEIR car waits higher up. - Holt", textFace = "Front", tc = "#3a2a14", font = "hand" })
		end
		-- The chest.
		local c = IceCave.CHEST
		local fr = frame(c.x, c.y, c.z, rotY(math.pi + 0.5))
		put(list, fr, "ChestBump", "Block", 0, 2.4, 0, ID, 6.8, 4.8, 4.4, "#7a4a24", "WoodPlanks", { t = 1, solid = true })
		for name, look in { chestwood = { "#7a4a24", "Wood" }, chestiron = { "#e0aa34", "Metal" } } do
			local sh = CaveShapes.SHAPES[name]
			sculpt(list, fr, "Chest", name, sh.centre.x, sh.centre.y, sh.centre.z, ID, sh.size.x, sh.size.y, sh.size.z, look[1], look[2])
		end
		put(list, fr, "Keyhole", "Block", 0, 3.2, -2.58, ID, 0.22, 0.5, 0.05, "#1a120a", "SmoothPlastic")
		-- Holt's gold: struck coins, flat on the floor or heaped (standing on the floor at y).
		local function gold(mesh: string, x: number, y: number, z: number, yaw: number)
			local sh = CaveShapes.SHAPES[mesh]
			local r = rotY(yaw)
			local ax, ay, az = apply(r, sh.centre.x, sh.centre.y, sh.centre.z)
			local up = if mesh == "coin" then sh.size.y / 2 else ay
			sculpt(list, fr, "Gold", mesh, x + ax, y + up, z + az, r, sh.size.x, sh.size.y, sh.size.z, "#ffc93c", "Metal")
		end
		for k = 1, 14 do
			local cx, cz = (hash(k, 21) - 0.5) * 16, -4 - hash(k, 22) * 6
			gold("coin", cx, 0.02, cz, hash(k, 24) * 6)
		end
		-- Heaps spilled against the chest's sides and front, and a few stacks counted out.
		gold("hoardA", -5.2, -0.1, -1.6, 0.4)
		gold("hoardB", 5.1, -0.1, -1.2, 2.1)
		gold("hoardB", -2.2, -0.35, -3.6, 4)
		gold("stackA", 3.2, 0, -4.2, 0)
		gold("stackB", 4.5, 0, -4.7, 1)
		gold("stackA", -7.6, 0, -4, 2)
		for k = 1, 5 do
			sculpt(list, fr, "Gem", if k % 2 == 0 then "crystalA" else "crystalB", (hash(k, 31) - 0.5) * 12, 0.5, -5 - hash(k, 32) * 4, ypr(hash(k, 33) * 3, 1.3, 0.3), 0.8, 1.5, 0.8, "#5ef0ff", "Glass", { t = 0.05 })
		end
	end
	-- The Abyss: Kegan's parkour run over a dark void (IceCave.HOPS). Dark pit walls dropping to
	-- black, layers of dark mist so you can't see the bottom, a few faint crystals deep in the walls
	-- like stars, the ledges and hops each rimmed in a soft glow so you can read the jumps.
	do
		local v = ROOMS.void
		local per = math.pi * (v.rx + v.rz)
		local n = math.ceil(per / 10)
		for k = 0, n - 1 do
			local a = k / n * 2 * math.pi
			local ex, ez = edge(v, a)
			local nx, nz = math.cos(a) / v.rx, math.sin(a) / v.rz
			local nl = math.sqrt(nx * nx + nz * nz)
			nx, nz = nx / nl, nz / nl
			local yaw = math.atan2(nx, nz)
			-- (Rock for the top few studs, then black all the way down: no bottom to be seen.)
			local x, y, z = W(ex + nx * 3, -5, ez + nz * 3)
			put(list, nil, "PitWall", "Block", x, y, z, ypr(yaw, (hash(k, 77) - 0.5) * 0.12, (hash(k, 78) - 0.5) * 0.1), per / n * 1.5, 10, 7 + 3 * hash(k, 79), if k % 2 == 0 then "#1b2a3b" else "#243649", "Slate", { solid = true })
			face(list, list[#list], 700 + k, 2.4)
			local dx, dy, dz = W(ex + nx * 3.4, (VOID_Y - 9) / 2, ez + nz * 3.4)
			put(list, nil, "PitWall", "Block", dx, dy, dz, rotY(yaw), per / n * 1.5, -VOID_Y - 7, 7, "#101f33", "Slate", { solid = true })
			-- Ice running down the wall's top edge, fading into the dark.
			if hash(k, 80) < 0.5 then
				local ix, iy, iz = W(ex - nx * 0.6, -4, ez - nz * 0.6)
				put(list, nil, "Rime", "Block", ix, iy, iz, ypr(yaw, 0, (hash(k, 81) - 0.5) * 0.3), per / n * (0.5 + 0.6 * hash(k, 82)), 8, 0.6, "#9fd3ef", "Glacier", { t = 0.2 })
			end
			-- Now and then a crystal cluster growing out of the wall, glowing far down.
			if hash(k, 83) < 0.32 then
				local cx, cz = edge(v, a, 0.5)
				local cy = -12 - 16 * hash(k, 84)
				local wx, wy, wz = W(cx, cy, cz)
				local col = if hash(k, 85) < 0.5 then "#9a5cff" else "#3ad8ff"
				wallCluster(list, wx, wy, wz, math.atan2(-nx, -nz), 0.9 + 0.6 * hash(k, 87), col, k + 600, hash(k, 86) < 0.6)
			end
		end
		-- The bottom: black, with layers of dark mist over it.
		local bx, by, bz = W(v.x, VOID_Y - 1, v.z)
		put(list, nil, "Void", "Block", bx, by, bz, ID, v.rx * 2 + 6, 2, v.rz * 2 + 6, "#071226", "SmoothPlastic", { solid = true })
		-- (A faint blue light far down, so the columns stand in something and the drop reads.)
		for _, u in { -0.5, 0.5 } do
			local gx, gy, gz = W(v.x + u * v.rx, VOID_Y + 9, v.z)
			put(list, nil, "Glow", "Ball", gx, gy, gz, ID, 1, 1, 1, "#2f6bff", "Neon", { t = 1, light = { colour = "#2f6bff", range = 60, brightness = 1.5 } })
		end
		-- Long icicles hanging down into it from the roof.
		for k = 1, 10 do
			local u, w = (hash(k, 90) - 0.5) * 1.5, (hash(k, 91) - 0.5) * 1.5
			local ix, iy, iz = W(v.x + u * v.rx, v.h - 6 - (u * u + w * w) * v.h * 0.3, v.z + w * v.rz)
			spike(list, ix, iy, iz, 10 + 12 * hash(k, 92), 1.6 + 1.6 * hash(k, 93), hash(k, 94) * 3, "#bfe8ff", "Glass", nil, nil, 3.4)
		end

		-- A hop's soft glowing rim, just under its top's edge (a block w x d, or round).
		local function rim(f: Frame, top: number, w: number, d: number, round: boolean, seed: number, tag: string?)
			band(list, f, top, w, d, seed, round, 1, tag)
		end
		-- Icicles under a hop.
		local function under(f: Frame, top: number, w: number, d: number, seed: number, count: number, tag: string?)
			for k = 1, count do
				local ox, oz = (hash(seed, k, 1) - 0.5) * w * 0.7, (hash(seed, k, 2) - 0.5) * d * 0.7
				local len = 2 + 4 * hash(seed, k, 3)
				local wd = 0.8 + 0.8 * hash(seed, k, 4)
				local fx, fy, fz = apply(f.r, ox, top - 2.4, oz)
				spike(list, f.x + fx, f.y + fy, f.z + fz, len, wd, hash(seed, k, 5) * 3, "#cdeeff", "Glass", nil, nil, nil, tag)
			end
		end
		-- A rock column from a top down into the dark.
		local function column(f: Frame, top: number, w: number, d: number, seed: number)
			local len = top - IceCave.VOID_Y - 2
			put(list, f, "Column", "Block", 0, top - 1 - len / 2 - 1, 0, ypr(0, (hash(seed, 5) - 0.5) * 0.06, (hash(seed, 6) - 0.5) * 0.06), w * 0.58, len, d * 0.58, "#0a1119", "Slate", { solid = true })
			crag(list, f, top - 2.4, w * 0.96, d * 0.96, seed)
		end

		for i, h in IceCave.HOPS do
			local f = frame(h.x, 0, h.z, rotY(h.yaw))
			local top = h.y
			if h.kind == "pillar" then
				-- An ice-capped rock pillar rising out of the dark.
				local len = top - IceCave.VOID_Y
				put(list, f, "Pillar", "Cylinder", 0, top - 1 - len / 2, 0, rotZ(math.pi / 2), len, h.w * 0.6, h.w * 0.6, "#0a1119", "Slate", { solid = true })
				crag(list, f, top - 2, h.w * 0.9, h.w * 0.9, i)
				put(list, f, "Cap", "Cylinder", 0, top - 0.6, 0, rotZ(math.pi / 2), 1.2, h.w, h.w, "#d8f2ff", "Ice", { t = 1, solid = true })
				floe(list, f, top, h.w, h.w, i, true, 0.8, "#d8f2ff", nil)
				put(list, f, "Snow", "Ball", (hash(i, 1) - 0.5) * 0.8, top + 0.05, (hash(i, 2) - 0.5) * 0.8, ID, h.w * 0.75, 0.5, h.w * 0.75, "#f4f9ff", "Snow")
				rim(f, top, h.w, h.w, true, i)
				under(f, top, h.w, h.w, i * 7, 3)
				-- Frost crystals on its side.
				local a = hash(i, 3) * 6.28
				crystal(list, frame(h.x + math.cos(a) * h.w * 0.42, top - 4 - 6 * hash(i, 4), h.z + math.sin(a) * h.w * 0.42, ypr(math.atan2(math.cos(a), math.sin(a)), -1.2, 0)), 2.4, 0.9, "#bff0ff", false)
			elseif h.kind == "slab" or h.kind == "crumble" then
				-- A floating slab of ice; a crumbling one is cracked all over and drops when stood on.
				local tag = if h.kind == "crumble" then `crumble:{i}` else nil
				local colour = if h.kind == "crumble" then "#b9dcef" else "#d3f0ff"
				put(list, f, "Slab", "Block", 0, top - 0.8, 0, ID, h.w, 1.6, h.d, colour, "Glacier", { t = 1, solid = true, tag = tag })
				floe(list, f, top, h.w, h.d, i, false, 1, colour, tag)
				rim(f, top, h.w, h.d, false, i, tag)
				under(f, top, h.w, h.d, i * 7, 5, tag)
				if h.kind == "crumble" then
					sculpt(list, f, "Crack", if i % 2 == 0 then "cracksA" else "cracksB", 0, top + 0.05, 0, ID, h.w * 0.92, 0.08, h.d * 0.92, "#f4fcff", "Neon", { t = 0.25, tag = tag })
				end
			elseif h.kind == "beam" then
				-- A narrow beam of ice, held up by two icicle columns from the dark.
				put(list, f, "Beam", "Block", 0, top - 0.6, 0, ID, h.w, 1.2, h.d, "#d8f2ff", "Ice", { t = 1, solid = true })
				floe(list, f, top, h.w, h.d, i, false, 0.7, "#d8f2ff", nil)
				band(list, f, top, h.w, h.d, i, false, 0.7, nil)
				for _, u in { -h.d * 0.3, h.d * 0.3 } do
					local len = top - IceCave.VOID_Y
					put(list, f, "Prop", "Cylinder", 0, top - 0.9 - len / 2, u, rotZ(math.pi / 2), len, 1.4, 1.4, "#8fc4e0", "Glacier", { t = 0.15 })
				end
				under(f, top, h.w, h.d, i * 7, 3)
			else
				-- A ledge (start, checkpoint, finish) on a rock column.
				ledge(list, f, top, h.w, h.d, i)
				column(f, top, h.w, h.d, i * 3)
				if h.kind ~= "start" then
					rim(f, top - 0.25, h.w, h.d, false, i)
					under(f, top, h.w, h.d, i * 7, 4)
				end
			end
			if h.kind == "start" then
				-- The sign: THE ABYSS, and what happens if you fall.
				local post = frame(h.x, h.y, h.z, rotY(h.yaw))
				for _, u in { -8.5, -3.5 } do
					put(list, post, "Post", "Block", u, 3.2, 4, ID, 0.6, 6.4, 0.6, "#6b4426", "Wood", { solid = true })
				end
				put(list, post, "Sign", "Block", -6, 5.6, 4.35, rotY(math.pi), 6.6, 2.4, 0.4, "#9a6a3c", "WoodPlanks", { text = "THE ABYSS", textFace = "Front", tc = "#2a1708" })
				put(list, post, "Sign", "Block", -6, 3.4, 4.35, ypr(math.pi, 0, 0.05), 5.4, 1.5, 0.35, "#8a5a33", "WoodPlanks", { text = "DON'T FALL ☠", textFace = "Front", tc = "#2a1708" })
				lantern(list, post, 8, 0.6, 3, ID, 1, { colour = "#ffb04a", range = 20, brightness = 1.4 })
				crate(list, post, 8, 0.6, 5, rotY(0.4), 2.4, 1.2, 1.8, "#8a5a33", {})
				-- A frayed rope hanging over the edge: someone didn't make it.
				put(list, post, "Rope", "Cylinder", 2, -4, -7.6, rotZ(math.pi / 2), 9, 0.3, 0.3, "#b08a55", "Fabric", {})
				put(list, post, "Stake", "Cylinder", 2, 0.5, -6.8, rotZ(math.pi / 2), 1.4, 0.5, 0.5, "#6b4426", "Wood", {})
			elseif h.kind == "check" then
				-- The checkpoint: a frost banner on a pole, glowing.
				local fr = frame(h.x, h.y, h.z, rotY(h.yaw))
				put(list, fr, "Pole", "Cylinder", 3.8, 4, 2.8, rotZ(math.pi / 2), 8, 0.5, 0.5, "#e6f2fa", "Metal", { solid = true })
				put(list, fr, "Banner", "Block", 3.8, 6.2, 1.2, rotY(math.pi / 2), 3, 3, 0.2, "#2ad4ff", "Fabric", { text = "✓", textFace = "Front" })
				-- (Its other side: a see-through carrier just proud of it, so the two faces don't fight.)
				put(list, fr, "Banner", "Block", 3.8, 6.2, 1.2, rotY(math.pi / 2), 3, 3, 0.3, "#2ad4ff", "SmoothPlastic", { t = 1, text = "✓", textFace = "Back" })
				put(list, fr, "Orb", "Ball", 3.8, 8.3, 2.8, ID, 0.9, 0.9, 0.9, "#bff3ff", "Neon", { light = { colour = "#7fe3ff", range = 22, brightness = 1.6 } })
			elseif h.kind == "finish" then
				-- The finish: frost crystals round the Violet crystal's spot, and the ice tunnel back.
				for k = 1, 3 do
					local ox, oz = -3 + k * 1.6, (if k % 2 == 0 then -1 else 1) * (4.5 + hash(k, 99))
					crystal(list, frame(h.x + ox, h.y - 0.3, h.z + oz, ypr(hash(k, 98) * 6, (hash(k, 97) - 0.5) * 0.6, (hash(k, 96) - 0.5) * 0.6)), 3 + 2 * hash(k, 95), 1, COLOURS.v.c, false)
				end
				local d = IceCave.VOID_DOOR
				local door = frame(d.x, h.y, d.z, rotY(math.pi / 2)) -- its front (-Z) toward the run
				-- The rock face it's cut into, standing in the wall's place (room: the gap left for it).
				local v = ROOMS.void
				local rx, _, rz = W(v.x + v.rx + 6, 0, v.z)
				put(list, nil, "DoorRock", "Block", rx, OY + 24, rz, ID, 10, 56, 20, "#45637f", "Slate", { solid = true })
				put(list, door, "Mouth", "Block", 0, 4, 0.6, ID, 6, 8, 0.6, "#0b2236", "SmoothPlastic", {})
				put(list, door, "Frost", "Block", 0, 4, -0.2, ID, 6.4, 8.4, 0.3, "#dff6ff", "Neon", { t = 0.55, light = { colour = "#bfefff", range = 16, brightness = 1.4 } })
				for _, u in { -4, 4 } do
					put(list, door, "Jamb", "Block", u, 4.5, 0.4, rotZ((hash(u, 9) - 0.5) * 0.2), 2.6, 10, 3, "#45637f", "Slate", { solid = true })
				end
				put(list, door, "Lintel", "Block", 0, 9.6, 0.4, ypr(0, -0.1, 0.05), 11, 2.4, 3.4, "#3e5a76", "Slate", { solid = true })
				for k = 0, 5 do
					spike(list, d.x + 0.6, h.y + 8.3, d.z - 4 + k * 1.6, 1.4 + 1.6 * hash(k, 93), 0.6, 0, "#d4f1ff", "Glass")
				end
			end
		end
	end

	-- Detail pass (Kegan, 2026-12-14 "Detail pass ice cave"): a woolly mammoth frozen in the Frozen
	-- Falls, snow drifts along the walls, stalagmites, ice chandeliers, the lost explorer's gear, an
	-- ice-fishing spot and frozen bubbles on the lake, the vault dressed with ice pillars and gold.
	do
		local h, g, f, e, l, vr = ROOMS.hall, ROOMS.gallery, ROOMS.falls, ROOMS.echo, ROOMS.lake, ROOMS.vault
		local mam = { x = f.x + 22, z = f.z + 20 }
		-- Spots on the floors kept clear (room frame x, z, radius).
		local clear: { { number } } = {
			{ h.x + 16, h.z + 11, 11 }, { h.x + (h.rx - 9) * math.cos(ALCOVE_A), h.z + (h.rz - 9) * math.sin(ALCOVE_A), 13 }, { h.x, h.z + h.rz, 18 }, { h.x, h.z + 16, 8 },
			{ f.x + 6, f.z - f.rz + 32, 18 }, { f.x - 20, f.z - f.rz + 26, 17 }, { mam.x, mam.z, 17 },
			{ e.x - 3, e.z - 4, 13 }, { e.x + 10, e.z + 7, 14 },
			{ l.x, l.z, 52 }, { vr.x + 4, vr.z - 6, 17 }, { vr.x - 16, vr.z - 8, 10 },
		}
		for _, id in IceCave.IDS do
			local c, p = IceCave.CRYSTALS[id], IceCave.PEDESTALS[id]
			table.insert(clear, { c.x - OX, c.z - OZ, 7 })
			table.insert(clear, { p.x - OX, p.z - OZ, 9 })
		end
		local function free(name: string, lx: number, lz: number, a: number): boolean
			for _, hole in openings(name) do
				if angleOff(a, hole) < 0.5 then
					return false
				end
			end
			for _, c in clear do
				if (lx - c[1]) ^ 2 + (lz - c[2]) ^ 2 < c[3] * c[3] then
					return false
				end
			end
			-- (The Gallery's chasm and its steps; the Falls' ledge along the back wall.)
			if name == "gallery" and math.abs(lz - (g.z - 2)) < 14 then
				return false
			end
			if name == "falls" and lz < f.z - f.rz + 14 then
				return false
			end
			return true
		end

		FINE = true
		for name: string, r: any in ROOMS :: { [string]: any } do
			if r.pit then
				continue
			end
			local seed = #name * 31 + 5
			local per = math.pi * (r.rx + r.rz)
			-- Snow drifts banked against the walls.
			local drifts = math.floor(per / 26)
			for k = 1, drifts do
				local a = (k + hash(seed, k, 1) * 0.6) / drifts * 2 * math.pi
				local ex, ez = edge(r, a, 4 + 2 * hash(seed, k, 2))
				if not free(name, ex, ez, a) then
					continue
				end
				local x, y, z = W(ex, -0.3, ez)
				drift(list, nil, x, y, z, rotY(math.atan2(math.cos(a), math.sin(a))), 11 + 7 * hash(seed, k, 3), 1.8 + 1.4 * hash(seed, k, 4), 6 + 4 * hash(seed, k, 5), k)
			end
			-- Stalagmites: ice and rock spikes standing up near the walls, in twos and threes.
			local mites = math.floor(per / 30)
			for k = 1, mites do
				local a = (k + 0.5 + hash(seed, k, 11) * 0.5) / mites * 2 * math.pi
				local ex, ez = edge(r, a, 8 + 4 * hash(seed, k, 12))
				if not free(name, ex, ez, a) then
					continue
				end
				local ice = hash(seed, k, 13) < 0.55
				for j = 1, 2 + math.floor(hash(seed, k, 14) * 2) do
					local ox, oz = (hash(seed, k, j + 20) - 0.5) * 4, (hash(seed, k, j + 30) - 0.5) * 4
					local x, y, z = W(ex + ox, -0.4, ez + oz)
					local len = (3 + 7 * hash(seed, k, j + 40)) / j
					spike(list, x, y, z, len, (1.6 + 1.6 * hash(seed, k, j + 50)) / math.sqrt(j), hash(seed, k, j + 60) * 3, if ice then "#c6ebff" else ROCK[1 + j % #ROCK], if ice then "Glacier" else "Slate", true)
				end
				local bx, by, bz = W(ex, -0.4, ez)
				put(list, nil, "Mound", "Ball", bx, by, bz, ID, 5, 1.4, 5, if ice then "#e4f4fc" else "#5b7d9c", if ice then "Snow" else "Slate")
			end
		end

		FINE = false

		-- Ice chandeliers: a ring of long icicles round a glowing core, hanging from the roof.
		local lamps: { { any } } = { { "hall", 6, -6, true }, { "gallery", 0, 24, false }, { "falls", -10, 8, true }, { "echo", -14, -12, false } }
		for k, c in lamps do
			local r = ROOMS[c[1]]
			local cx, cy, cz = W(r.x + c[2], r.h - 4, r.z + c[3])
			put(list, nil, "Core", "Ball", cx, cy - 3, cz, ID, 1.8, 1.8, 1.8, "#c9f4ff", "Neon", { light = if c[4] then { colour = "#9fe8ff", range = 30, brightness = 1.6 } else nil })
			put(list, nil, "Crown", "Cylinder", cx, cy + 0.6, cz, rotZ(math.pi / 2), 1.6, 6, 6, "#9fd3ef", "Glacier", { t = 0.2 })
			for j = 0, 7 do
				local a = j / 8 * 2 * math.pi
				spike(list, cx + math.cos(a) * 2.6, cy, cz + math.sin(a) * 2.6, 4 + 3 * hash(k, j, 1), 0.9, a, "#e6f8ff", "Glass")
			end
			spike(list, cx, cy - 3.6, cz, 6, 1.2, 0, "#e6f8ff", "Glass")
			-- Up into the roof.
			put(list, nil, "Stem", "Cylinder", cx, cy + 5, cz, rotZ(math.pi / 2), 8, 1, 1, "#bfe8ff", "Glacier", { t = 0.2 })
		end

		-- A woolly mammoth frozen in a block of ice, in the Frozen Falls.
		do
			local mx, my, mz = W(mam.x, 0, mam.z)
			local fr = frame(mx, my, mz, rotY(math.atan2(f.x - mam.x, f.z - mam.z) + 0.5))
			local fur, dark, ivory = "#6b4a2e", "#553a22", "#efe3c8"
			local function tube(n: string, pts: { { number } }, d0: number, d1: number, colour: string, m: string)
				for i = 1, #pts - 1 do
					local a, b = pts[i], pts[i + 1]
					local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
					local len = math.sqrt(dx * dx + dy * dy + dz * dz)
					local d = d0 + (d1 - d0) * (i - 1) / math.max(1, #pts - 2)
					put(list, fr, n, "Cylinder", (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, axisX(dx, dy, dz), len + d * 0.4, d, d, colour, m)
				end
			end
			-- Body, hump, rump, belly fur.
			put(list, fr, "Body", "Ball", 0, 8.4, 0, ID, 9, 8.6, 14, fur, "Fabric")
			put(list, fr, "Hump", "Ball", 0, 12, 2.4, ID, 7, 5, 7, dark, "Fabric")
			put(list, fr, "Rump", "Ball", 0, 8, -5, ID, 8.4, 7.4, 6.6, fur, "Fabric")
			for k = 0, 4 do
				for _, side in { -1, 1 } do
					put(list, fr, "Fur", "Ball", side * 3.7, 5.4 - hash(k, side, 1) * 0.6, -4.6 + k * 2.4, ypr(0, 0, side * 0.3), 2.4, 3.4, 3, if k % 2 == 0 then dark else fur, "Fabric")
				end
			end
			-- Legs and feet.
			for _, lx in { -2.7, 2.7 } do
				for _, lz in { -4.4, 4 } do
					put(list, fr, "Leg", "Cylinder", lx, 3, lz, rotZ(math.pi / 2), 6, 3.2, 3.2, fur, "Fabric")
					put(list, fr, "Foot", "Cylinder", lx, 0.4, lz, rotZ(math.pi / 2), 0.8, 3.7, 3.7, "#8a7562", "Slate")
				end
			end
			-- Head, brow, ears, eyes.
			put(list, fr, "Head", "Ball", 0, 11, 8.6, ID, 6, 7, 6, fur, "Fabric")
			put(list, fr, "Brow", "Ball", 0, 14, 8, ID, 4.6, 4, 4.6, dark, "Fabric")
			for _, side in { -1, 1 } do
				put(list, fr, "Ear", "Ball", side * 3, 11.6, 7.4, ypr(side * 0.4, 0, 0), 0.8, 3, 2.4, dark, "Fabric")
				put(list, fr, "Eye", "Ball", side * 2.1, 11.8, 10.9, ID, 0.6, 0.6, 0.6, "#111111", "SmoothPlastic")
				-- The tusks: long curves forward, out, then up and in.
				tube("Tusk", { { side * 1.5, 8.8, 10.4 }, { side * 1.9, 7.2, 12.4 }, { side * 2.5, 6.2, 14.4 }, { side * 2.8, 6.4, 16.3 }, { side * 2.3, 7.6, 17.6 }, { side * 1.4, 9, 18 } }, 1.2, 0.5, ivory, "SmoothPlastic")
			end
			-- The trunk, curling at its tip.
			tube("Trunk", { { 0, 10, 11 }, { 0, 7.6, 12.3 }, { 0, 5.2, 12.7 }, { 0, 3.2, 12.3 }, { 0, 2, 11.4 }, { 0, 2.2, 10.4 }, { 0, 3, 10 } }, 2.3, 1, fur, "Fabric")
			tube("Tail", { { 0, 9.4, -8 }, { 0, 7.6, -8.8 }, { 0, 6, -8.9 } }, 0.7, 0.5, dark, "Fabric")
			put(list, fr, "Tuft", "Ball", 0, 5.6, -8.9, ID, 1, 1.4, 1, dark, "Fabric")
			-- The ice round it: a big block, frost on its faces, cracks, snow on top, rime at its foot.
			put(list, fr, "MammothIce", "Block", 0, 8.6, 3.8, ID, 14, 17.6, 31, "#cfefff", "Glass", { t = 0.62, solid = true })
			put(list, fr, "MammothIce", "Block", 0.3, 7.6, 4, ypr(0.08, 0.04, 0.03), 13, 15, 29, "#bfe8fb", "Glass", { t = 0.82 })
			for k = 1, 4 do
				local side = if k % 2 == 0 then -1 else 1
				sculpt(list, fr, "Crack", if k <= 2 then "cracksA" else "cracksB", side * 7.03, 5 + 7 * hash(k, 61), (if k <= 2 then -4 else 11) + 3 * hash(k, 62), rotZ(-side * math.pi / 2), 9, 0.1, 11, "#ffffff", "Neon", { t = 0.45 })
			end
			put(list, fr, "Snow", "Block", 0, 17.7, 3.8, ypr(0, 0.02, 0.03), 13, 1, 29.5, "#f4f9ff", "Snow")
			for k = 1, 8 do
				local a = k / 8 * 2 * math.pi
				put(list, fr, "Rime", "Ball", math.cos(a) * 8.4, 0.4, 3.8 + math.sin(a) * 16.6, rotY(a), 5, 1.6, 3.6, "#e8f6fd", "Snow")
			end
			-- A little wooden plaque.
			put(list, fr, "Post", "Block", 5, 1.6, 21.6, ID, 0.4, 3.2, 0.4, "#6b4426", "Wood", { solid = true })
			put(list, fr, "Plaque", "Block", 5, 3.4, 21.8, rotY(math.pi), 4.4, 1.4, 0.3, "#9a6a3c", "WoodPlanks", { text = "OLD WOOLLY", textFace = "Front", tc = "#2a1708" })
		end

		-- The lost explorer's pack by the Gallery's chasm: a backpack, rope, a tipped lantern.
		do
			local px, py, pz = W(g.x + 16, 0, g.z + 15)
			local fr = frame(px, py, pz, rotY(0.7))
			put(list, fr, "Pack", "Block", 0, 1.3, 0, ypr(0, -0.25, 0), 2.6, 3, 1.6, "#a0522d", "Fabric")
			put(list, fr, "Flap", "Block", 0, 2.5, -0.5, ypr(0, -0.6, 0), 2.7, 0.3, 1.6, "#7a3d1f", "Fabric")
			put(list, fr, "Pocket", "Block", 0, 0.9, -0.95, ID, 1.8, 1.2, 0.4, "#7a3d1f", "Fabric")
			put(list, fr, "Bedroll", "Cylinder", 0, 3, 0.3, ID, 3, 1.2, 1.2, "#3f6b4a", "Fabric")
			for k = 0, 2 do
				put(list, fr, "Rope", "Cylinder", 3, 0.2 + k * 0.35, 1, rotZ(math.pi / 2), 0.35, 2.6 - k * 0.3, 2.6 - k * 0.3, "#b08a55", "Fabric")
			end
			lantern(list, fr, -2.4, 0.4, 1.2, ypr(0.3, 0, math.pi / 2), 0.83, { colour = "#ffb04a", range = 14, brightness = 1 })
			put(list, fr, "Map", "Block", -1, 0.05, -2.4, rotY(0.4), 2.4, 0.06, 1.8, "#e9d9b0", "Fabric")
		end
		-- An ice axe stuck in the rock side of the Echo stairs, near their top (it hung in the air
		-- beside them).
		do
			local ax, ay, az = W(e.x + 0.6, 7, e.z - 4 + 4.5 + 0.5)
			local fr = frame(ax, ay, az, ID)
			-- (Juno's: one of the six keepsakes, gone once taken.)
			put(list, fr, "Handle", "Block", 0, -1.4, 0.6, rotX(-0.5), 0.3, 3.6, 0.3, "#6b4426", "Wood", { tag = "keep:juno" })
			put(list, fr, "Pick", "Block", 0, 0.2, -0.3, rotX(-0.5), 0.3, 0.5, 2.4, "#aab4be", "Metal", { tag = "keep:juno" })
		end

		-- The lake: bubbles frozen in the ice, and someone's ice-fishing spot.
		do
			local lx, _, lz = W(l.x, 0, l.z)
			local lr = LAKE_R
			FINE = true
			for k = 1, 18 do
				local a, d = hash(k, 71) * 6.28, (0.15 + 0.8 * hash(k, 72)) * lr
				local s = 0.4 + 0.6 * hash(k, 73)
				put(list, nil, "Bubble", "Ball", lx + math.cos(a) * d, OY + 0.55 + hash(k, 74) * 0.3, lz + math.sin(a) * d, ID, s, s, s, "#ffffff", "Glass", { t = 0.35 })
			end
			-- A shoal caught in the ice mid turn, and strings of bubbles that never reached the top.
			for k = 1, 9 do
				local t = -1.1 + k * 0.24
				local far = 11 + 2.6 * (hash(k, 106) - 0.5) + (k % 3) * 2.4
				local f = frame(lx - 6 + math.cos(t) * far, OY + 0.5, lz + 7 + math.sin(t) * far, rotY(-t + (hash(k, 107) - 0.5) * 0.3))
				sculpt(list, f, "Fish", "fish", 0, 0, 0, rotZ(math.pi / 2), 0.6, 1.2 + 0.4 * hash(k, 108), 2.3 + 0.7 * hash(k, 108), if k % 4 == 0 then "#ffd24a" else "#9fe6ff", "SmoothPlastic")
			end
			for k = 1, 7 do
				local t, far = k * 2.399, (0.18 + 0.1 * k) * lr
				for q = 1, 5 do
					local s = 0.28 + 0.16 * q
					put(list, nil, "Bubble", "Ball", lx + math.cos(t) * far + q * 0.75, OY + 0.7, lz + math.sin(t) * far + math.sin(q * 1.7 + k) * 0.5, ID, s, s, s, "#ffffff", "Glass", { t = 0.35 })
				end
			end
			FINE = false
			-- The expedition's old sled, gone through the ice and frozen in where it stuck: nose down,
			-- its load still roped on.
			do
				local f = frame(lx - 15, OY + 1.55, lz - 9, ypr(2.2, 0.2, 0.13))
				for _, e in { -1, 1 } do
					put(list, f, "SledRunner", "Block", e * 1.35, -0.2, 0, ID, 0.22, 0.26, 7.4, "#5b3a22", "Wood")
					put(list, f, "SledRunner", "Block", e * 1.35, 0.28, -4.05, rotX(0.85), 0.22, 0.26, 1.5, "#5b3a22", "Wood")
					for _, q in { -2.2, 0.2, 2.6 } do
						put(list, f, "SledPost", "Block", e * 1.35, 0.25, q, ID, 0.2, 0.8, 0.24, "#6b4426", "Wood")
					end
					put(list, f, "SledRail", "Block", e * 1.35, 1.75, 2.6, rotX(-0.2), 0.16, 2.3, 0.2, "#6b4426", "Wood")
				end
				for q = -2, 2 do
					put(list, f, "SledSlat", "Block", q * 0.62, 0.72, 0.1, ID, 0.52, 0.14, 6.2, if q % 2 == 0 then "#8a5a33" else "#7c4f2c", "WoodPlanks", { solid = true })
				end
				put(list, f, "SledBar", "Block", 0, 2.85, 2.38, ID, 3.1, 0.22, 0.26, "#6b4426", "Wood")
				put(list, f, "SledBar", "Block", 0, 0.5, -3.2, ID, 2.9, 0.2, 0.26, "#6b4426", "Wood")
				put(list, f, "SledCrate", "Block", -0.1, 1.55, 1.1, rotY(0.08), 2.1, 1.5, 1.9, "#9a6c3e", "WoodPlanks", { solid = true })
				put(list, f, "SledRoll", "Cylinder", 0, 1.28, -1.1, ID, 2.5, 1, 1, "#a8483a", "Fabric")
				for _, q in { -0.75, 0.75 } do
					put(list, f, "SledRope", "Cylinder", q, 1.28, -1.1, ID, 0.14, 1.1, 1.1, "#e0cda0", "Fabric")
				end
				put(list, f, "SledRope", "Block", -0.1, 1.56, 1.1, rotY(0.08), 0.16, 1.58, 2, "#e0cda0", "Fabric")
				drift(list, f, 0, 2.25, 1.1, rotY(0.08), 2.2, 0.45, 2, 3)
				-- (The ice heaved up round its nose.)
				for k = 1, 6 do
					local t = k / 6 * 6.28
					sculpt(list, frame(lx - 15 + 3.1 * -math.sin(2.2) + math.cos(t) * 2.1, OY + 1.1, lz - 9 + 3.1 * -math.cos(2.2) + math.sin(t) * 1.8, ypr(-t, 0.5, 0.6)), "Shard", if k % 2 == 0 then "crystalB" else "crystalA", 0, 0.45, 0, ID, 0.9, 1.5, 0.5, "#cdefff", "Glacier", { t = 0.1 })
				end
			end
			local a = math.pi * 0.25
			local hx, hz = lx + math.cos(a) * (lr - 9), lz + math.sin(a) * (lr - 9)
			local fr = frame(hx, OY + 1.2, hz, rotY(a + math.pi / 2))
			put(list, fr, "Hole", "Cylinder", 0, 0.14, 0, rotZ(math.pi / 2), 0.1, 4, 4, "#0a2a44", "SmoothPlastic")
			put(list, fr, "Slush", "Cylinder", 0, 0.08, 0, rotZ(math.pi / 2), 0.08, 5, 5, "#e9f5fc", "Snow")
			put(list, fr, "Seat", "Cylinder", 0, 1.8, 4.2, rotZ(math.pi / 2), 0.3, 2, 2, "#8a5a33", "Wood")
			for k = 0, 2 do
				local b = k / 3 * 2 * math.pi
				put(list, fr, "Leg", "Block", math.cos(b) * 0.7, 0.9, 4.2 + math.sin(b) * 0.7, ID, 0.2, 1.8, 0.2, "#6b4426", "Wood")
			end
			put(list, fr, "Bucket", "Cylinder", 2.2, 0.8, 3.4, rotZ(math.pi / 2), 1.6, 1.6, 1.6, "#7d8c99", "Metal")
			put(list, fr, "Fish", "Ball", 2.2, 1.7, 3.4, rotZ(1.2), 0.5, 1.6, 0.5, "#ff8a3d", "SmoothPlastic")
			do
				local rx0, ry0, rz0 = 0.4, 1.6, 3.6
				local rx1, ry1, rz1 = 0.2, 3.4, 0.4
				put(list, fr, "Rod", "Cylinder", (rx0 + rx1) / 2, (ry0 + ry1) / 2, (rz0 + rz1) / 2, axisX(rx1 - rx0, ry1 - ry0, rz1 - rz0), 3.8, 0.18, 0.18, "#3a2a1a", "Wood")
				put(list, fr, "Line", "Cylinder", 0.2, 1.75, 0.4, rotZ(math.pi / 2), 3.3, 0.05, 0.05, "#ffffff", "SmoothPlastic")
			end
		end

		-- The vault: ice pillars with gold caps round it, stacks of coins and gold bars by the chest.
		do
			for _, c in { { -18, -16 }, { 18, -16 }, { -18, 16 }, { 18, 16 } } do
				local x, y, z = W(vr.x + c[1], 0, vr.z + c[2])
				put(list, nil, "Pillar", "Cylinder", x, y + 12, z, rotZ(math.pi / 2), 22, 3, 3, "#cdefff", "Glass", { t = 0.35, solid = true })
				put(list, nil, "Base", "Block", x, y + 0.6, z, ID, 4.4, 1.2, 4.4, "#ffc93c", "Metal", { solid = true })
				put(list, nil, "Cap", "Block", x, y + 23.4, z, ID, 4.4, 1.2, 4.4, "#ffc93c", "Metal")
				put(list, nil, "Glow", "Ball", x, y + 21.6, z, ID, 1.2, 1.2, 1.2, "#7fe3ff", "Neon")
			end
			local c = IceCave.CHEST
			local fr = frame(c.x, c.y, c.z, rotY(math.pi + 0.5))
			for s, spot in { { 6, 1 }, { -6, 0.5 }, { 7, -3 } } do
				for k = 0, 3 + s do
					put(list, fr, "Coins", "Cylinder", spot[1] + (hash(s, k, 1) - 0.5) * 0.3, 0.15 + k * 0.3, spot[2], rotZ(math.pi / 2), 0.28, 1.5, 1.5, "#ffc93c", "Metal")
				end
			end
			for k = 0, 2 do
				put(list, fr, "Bar", "Block", -5.2 + k * 1.3, 0.4, 2.6, rotY(0.1), 1.1, 0.8, 2.4, "#ffd34d", "Metal")
			end
			put(list, fr, "Bar", "Block", -4.55, 1.2, 2.6, rotY(0.25), 1.1, 0.8, 2.4, "#ffd34d", "Metal")
		end
	end

	-- The lost expedition (Kegan, 2026-12-15: "as detailed as possible for maximum engagement and
	-- community lore building"). Six explorers went in after the crystals: their pages, left on
	-- little stands room by room, tell what happened, and the vault's old carving hints at who
	-- was here before them. (Nothing here is solid: none of it gets in the way.)
	local kept: { { number } } = {} -- (world x, z: no boulders dropped here)
	for _, k in IceCave.KEEPS do
		table.insert(kept, { k.x, k.z })
	end
	do
		local function stand(wx: number, wy: number, wz: number, tx: number, tz: number, text: string, nm: string?)
			-- A page clipped to a board on a post, leaning back, its face turned to (tx, tz).
			table.insert(kept, { wx, wz })
			local dx, dz = tx - wx, tz - wz
			local yaw = math.atan2(-dx, -dz)
			local base = frame(wx, wy, wz, rotY(yaw))
			put(list, base, "Post", "Block", 0, 1.25, 0, rotX(0.12), 0.3, 2.5, 0.3, "#6b4426", "Wood")
			put(list, base, "Foot", "Block", 0, 0.1, 0, ID, 1.2, 0.2, 0.9, "#5a3820", "Wood")
			local bx, by, bz = apply(base.r, 0, 2.7, 0)
			local board = frame(wx + bx, wy + by, wz + bz, mul(rotY(yaw), rotX(0.45)))
			put(list, board, "Board", "Block", 0, 0, 0, ID, 3.8, 2.8, 0.2, "#7a4a24", "WoodPlanks")
			put(list, board, "Clip", "Block", 0, 1.3, -0.14, ID, 0.9, 0.3, 0.12, "#aab4be", "Metal")
			put(list, board, nm or "Page", "Block", 0, -0.08, -0.16, rotZ(0.03), 3.4, 2.4, 0.05, "#efe3c2", "Fabric", { text = text, textFace = "Front", tc = "#3a2a14", font = "hand" })
		end
		local hl, gl, fl, el, ll, vl = ROOMS.hall, ROOMS.gallery, ROOMS.falls, ROOMS.echo, ROOMS.lake, ROOMS.vault

		-- The Hall: their supply crate, stencilled.
		do
			local cx, cy, cz = W(hl.x + 18, 0, hl.z + 12)
			table.insert(kept, { cx, cz })
			local fr = frame(cx, cy, cz, rotY(0.3))
			put(list, fr, "Stencil", "Block", 0, 1.6, -1.6, ID, 3.6, 1.3, 0.05, "#b88a5a", "WoodPlanks", { text = "FROSTFALL EXPEDITION", textFace = "Front", tc = "#2a1708" })
			put(list, fr, "Stencil", "Block", 2.1, 1.5, 0, rotY(-math.pi / 2), 2.2, 1.1, 0.05, "#b88a5a", "WoodPlanks", { text = "6 OF US", textFace = "Front", tc = "#2a1708" })
		end
		-- The Gallery, by the pack: day 3.
		do
			local x, y, z = W(gl.x + 20, 0, gl.z + 20)
			local tx, _, tz = W(gl.x + 4, 0, gl.z - 2)
			stand(x, y, z, tx, tz, "Day 3. Pip crossed the bridge first. Says the dark down there hums.")
		end
		-- The Frozen Falls' ledge, by the crystal behind the falls: day 5.
		do
			local backZ = fl.z - fl.rz + 8
			local x, y, z = W(fl.x + 10, LEDGE_Y, backZ + 1)
			stand(x, y, z, x, z + 10, "Day 5. The beast in the ice is older than the mountain. Its eye followed my lamp.")
		end
		-- The Echo Tunnels, under the ice axe: day 7.
		do
			local x, y, z = W(el.x - 2, 0, el.z + 4.5)
			local tx, _, tz = W(el.x - 12, 0, el.z + 16)
			stand(x, y, z, tx, tz, "Day 7. Shout and the walls shout back. Once they answered before we did.")
		end
		-- The lake, by the ice wall to the vault: day 9.
		do
			local ux, uz = vl.x - ll.x, vl.z - ll.z
			local ul = math.sqrt(ux * ux + uz * uz)
			ux, uz = ux / ul, uz / ul
			local x, y, z = W(ll.x + ux * 48 + uz * 9, 0, ll.z + uz * 48 - ux * 9)
			local tx, _, tz = W(ll.x, 0, ll.z)
			stand(x, y, z, tx, tz, "Day 9. Four stones, four colours. The stars in the wall know the order.")
		end
		-- The Abyss: B.'s note at the start, Pip's things at the finish.
		do
			local start, finish = IceCave.HOPS[1], IceCave.HOPS[#IceCave.HOPS]
			local nx = IceCave.HOPS[2]
			local post = frame(start.x, start.y, start.z, rotY(start.yaw))
			local px, _, pz = apply(post.r, 4, 0, 4.5)
			stand(start.x + px, start.y, start.z + pz, nx.x, nx.z, "Pip went across for the violet one. Pip never came back. B.")
			-- Pip made it: goggles, a scarf and a page at the finish.
			stand(finish.x - 2, finish.y, finish.z + 5, finish.x - 14, finish.z, "Made it! Can't jump back. Leaving the violet one for the next brave driver. Pip")
			local g = frame(finish.x - 4.5, finish.y, finish.z + 4, rotY(0.6))
			local from = #list + 1
			for _, u in { -0.45, 0.45 } do
				put(list, g, "Goggle", "Cylinder", u, 0.25, 0, rotZ(math.pi / 2), 0.3, 0.75, 0.75, "#3a3f46", "Metal")
				put(list, g, "Lens", "Cylinder", u, 0.42, 0, rotZ(math.pi / 2), 0.08, 0.6, 0.6, "#ffb347", "Glass", { t = 0.2 })
			end
			put(list, g, "Strap", "Block", 0, 0.1, 0.5, ID, 1.6, 0.12, 0.25, "#5a3820", "Fabric")
			for k = 0, 3 do
				put(list, g, "Scarf", "Block", 1.6 + k * 0.9, 0.12, -0.6 + (hash(k, 151) - 0.5) * 0.6, rotY((hash(k, 152) - 0.5) * 0.8), 1, 0.2, 0.7, if k % 2 == 0 then "#c0392b" else "#f2f2f2", "Fabric")
			end
			-- (Pip's keepsake: the final chapter's first find. Gone once taken.)
			for i = from, #list do
				list[i].tag = "keep:pip"
			end
		end
		-- The vault: the captain's last page, and the old carving on the back wall.
		do
			local x, y, z = W(vl.x - 12, 0, vl.z + 9)
			local tx, _, tz = W(vl.x - 26, 0, vl.z)
			stand(x, y, z, tx, tz, "Last page. The car was here long before us. So were THEY. Capt. B. Holt", "LastPage")
			-- The carving: a slab of dark stone, four stars over a car, tall figures round it, all
			-- cut in glowing lines.
			-- (Cut into the seal over the way on to the Deep Freeze: it goes when the seal opens.)
			local from = #list + 1
			local sx = vl.x + vl.rx + 2
			local wx, _, wz = W(sx, 0, vl.z)
			put(list, nil, "Seal", "Block", wx, OY + 13, wz, ID, 6, 30, 40, "#2b3f55", "Slate", { solid = true })
			put(list, nil, "SealRime", "Block", wx - 3.1, OY + 26.5, wz, rotZ(0.04), 0.5, 3, 38, "#9fd3ef", "Glacier", { t = 0.2 })
			put(list, nil, "SealRime", "Block", wx - 3.1, OY + 0.6, wz, ID, 0.5, 1.6, 38, "#e4f0f8", "Snow")
			local mx, my, mz = W(sx - 3.6, 10, vl.z)
			local mf = frame(mx, my, mz, rotY(math.pi / 2)) -- its face (-Z) toward the door
			put(list, mf, "Carving", "Block", 0, 0, 0, ID, 15, 11, 1, "#1e2d3e", "Slate")
			put(list, mf, "CarvingRim", "Block", 0, 5.6, 0, ID, 15.6, 0.6, 1.3, "#2b3f55", "Slate")
			put(list, mf, "CarvingRim", "Block", 0, -5.6, 0, ID, 15.6, 0.6, 1.3, "#2b3f55", "Slate")
			local line = "#8fe9ff"
			local function seg(x1: number, y1: number, x2: number, y2: number, wd: number?)
				local dx, dy = x2 - x1, y2 - y1
				put(list, mf, "Glyph", "Block", (x1 + x2) / 2, (y1 + y2) / 2, -0.58, rotZ(math.atan2(dy, dx)), math.sqrt(dx * dx + dy * dy) + 0.1, wd or 0.22, 0.06, line, "Neon", { t = 0.15 }) -- (proud of the slab, not in its face)
			end
			-- Four stars across the top.
			for i = 0, 3 do
				local sx, sy = -4.5 + i * 3, 3.6
				seg(sx - 0.8, sy, sx + 0.8, sy, 0.18)
				seg(sx, sy - 0.8, sx, sy + 0.8, 0.18)
				seg(sx - 0.45, sy - 0.45, sx + 0.45, sy + 0.45, 0.14)
				seg(sx - 0.45, sy + 0.45, sx + 0.45, sy - 0.45, 0.14)
			end
			-- The car, side on.
			seg(-3.4, -2.2, 3.4, -2.2)
			seg(-3.4, -2.2, -3.4, -1.0)
			seg(3.4, -2.2, 3.4, -1.2)
			seg(-3.4, -1.0, -1.6, -0.8)
			seg(-1.6, -0.8, -0.8, 0.6)
			seg(-0.8, 0.6, 1.4, 0.6)
			seg(1.4, 0.6, 2.2, -1.0)
			seg(2.2, -1.0, 3.4, -1.2)
			for _, u in { -2, 2 } do
				put(list, mf, "Glyph", "Cylinder", u, -2.4, -0.58, rotY(math.pi / 2), 0.06, 1.4, 1.4, line, "Neon", { t = 0.15 })
				put(list, mf, "Glyph", "Cylinder", u, -2.4, -0.66, rotY(math.pi / 2), 0.06, 0.9, 0.9, "#1e2d3e", "Slate")
			end
			-- Tall thin figures either side, arms up to the stars.
			for _, u in { -6, -4.9, 4.9, 6 } do
				put(list, mf, "Glyph", "Ball", u, 1.3, -0.58, ID, 0.6, 0.6, 0.1, line, "Neon", { t = 0.15 })
				seg(u, 0.9, u, -3.6, 0.2)
				local sx = if u < 0 then 1 else -1
				seg(u, 0.4, u + sx * 0.7, 1.6, 0.14)
				seg(u, 0.4, u - sx * 0.5, 1.4, 0.14)
				seg(u, -3.6, u - 0.4, -4.4, 0.14)
				seg(u, -3.6, u + 0.4, -4.4, 0.14)
			end
			put(list, mf, "CarvingGlow", "Ball", 0, 0, -3, ID, 0.4, 0.4, 0.4, line, "Neon", { t = 1, light = { colour = "#7fe3ff", range = 14, brightness = 1.2 } })
			-- Six notches under it, one for each keepsake.
			for k = 1, 6 do
				put(list, mf, "Notch", "Block", -6.25 + k * 1.8 - 0.05, -4.6, -0.56, ID, 1.1, 0.7, 0.08, "#0b1622", "Slate")
			end
			for i = from, #list do
				list[i].tag = "seal"
			end
		end
	end

	-- (Rocks scattered over the floors.)
	for name: string, r: any in ROOMS :: { [string]: any } do
		if r.pit then
			continue
		end
		local seed = #name * 13
		for k = 1, math.floor(r.rx * r.rz / 600) do
			local a, d = hash(seed, k, 40) * 6.28, 0.55 + 0.35 * hash(seed, k, 41)
			local bx, by, bz = W(r.x + math.cos(a) * r.rx * d, -0.5, r.z + math.sin(a) * r.rz * d)
			local near = false
			for _, h in openings(name) do
				if angleOff(a, h) < 0.45 then
					near = true
				end
			end
			for _, c in kept do
				if (bx - c[1]) ^ 2 + (bz - c[2]) ^ 2 < 81 then
					near = true
				end
			end
			-- (Not out on the lake's ice, nor in a pedestal.)
			if name == "lake" and (bx - OX - r.x) ^ 2 + (bz - OZ - r.z) ^ 2 < (LAKE_R + 7) ^ 2 then
				near = true
			end
			for _, id in IceCave.IDS do
				local p = IceCave.PEDESTALS[id]
				if (bx - p.x) ^ 2 + (bz - p.z) ^ 2 < 100 then
					near = true
				end
			end
			if not near then
				boulder(list, bx, by, bz, 3 + 4 * hash(seed, k, 42), seed * 100 + k)
			end
		end
	end

	-- The four crystals to find.
	for _, id in IceCave.IDS do
		local s = IceCave.CRYSTALS[id]
		local col = COLOURS[id]
		crystal(list, frame(s.x, s.y, s.z, rotY(0.4)), 5, 1.5, col.glow, true, { tag = `crystal:{id}` })
		put(list, nil, "Glint", "Ball", s.x, s.y + 3, s.z, ID, 1, 1, 1, col.glow, "Neon", { t = 1, tag = `crystal:{id}`, light = { colour = col.glow, range = 16, brightness = 3 } })
	end
	-- Snow blown against the rocks, fallen stone and splinters of ice round the rooms' edges, so the
	-- floors aren't one bare sheet. Only where nothing else stands, and never in a tunnel's mouth.
	FINE = true
	local low: { Piece } = {}
	for _, p in list do
		if p.n ~= "Floor" and p.y - p.h / 2 < OY + 5 and p.y + p.h / 2 > OY - 1 and math.max(p.w, p.d) < 40 then
			table.insert(low, p)
		end
	end
	local function clear(x: number, z: number, room: number): boolean
		for _, p in low do
			local reach = room + math.min(p.w, p.d) / 2
			if (p.x - x) ^ 2 + (p.z - z) ^ 2 < reach * reach then
				return false
			end
		end
		return true
	end
	for i, name in { "hall", "gallery", "falls", "echo", "lake" } do
		local r = ROOMS[name]
		local ways = openings(name)
		local want = if name == "lake" then 12 else 7
		local placed = 0
		for k = 1, want * 20 do
			if placed >= want then
				break
			end
			local a = k * 2.399 + i
			local out = (if name == "lake" then 0.82 else 0.45) + (if name == "lake" then 0.16 else 0.34) * hash(i, k, 90)
			local mouth = false
			for _, h in ways do
				mouth = mouth or angleOff(a % (2 * math.pi), h % (2 * math.pi)) < 0.5
			end
			local x, y, z = W(r.x + r.rx * out * math.cos(a), 0, r.z + r.rz * out * math.sin(a))
			-- (Nor over the gallery's chasm.)
			local chasm = name == "gallery" and math.abs(z - OZ - (r.z - 2)) < CHASM_W / 2 + 7
			if mouth or chasm or not clear(x, z, 3.2) then
				continue
			end
			placed += 1
			table.insert(low, { x = x, y = y, z = z, w = 14, h = 1, d = 14 } :: any) -- (spread out)
			local yaw = hash(i, k, 91) * 6.28
			local w = 6 + 4 * hash(i, k, 92)
			drift(list, nil, x, y, z, rotY(yaw), w, 1 + 0.7 * hash(i, k, 93), w * 0.6, k)
			-- (Splinters leaning out of the bank, and a stone at its foot every other time.)
			for s = 1, 3 do
				local t = yaw + s * 2.1
				local sx, sz = x + math.cos(t) * w * 0.24, z + math.sin(t) * w * 0.2
				local tall = 1.6 + 2.2 * hash(i, k, 93 + s)
				local wide = tall * 0.36
				sculpt(list, frame(sx, y + 0.1, sz, ypr(t, 0.35 + 0.35 * hash(k, s, 97), 0)), "Shard", if s == 2 then "crystalB" else "crystalA", 0, tall / 2 - 0.3, 0, ID, wide, tall, wide, ICE_WALL[1 + (k + s) % #ICE_WALL], "Glacier", { t = 0.08 })
			end
			if k % 2 == 0 then
				local b = NatureShapes.rockA
				local size = 0.5 + 0.35 * hash(i, k, 98)
				local f = frame(x + math.cos(yaw) * w * 0.5, y - 0.1, z + math.sin(yaw) * w * 0.4, rotY(yaw * 2))
				for role, look in { stone = { ROCK[1 + k % #ROCK], "Slate" }, cap = { "#eef5fb", "Snow" } } do
					local q = b[role]
					sculpt(list, f, if role == "cap" then "RockSnow" else "Rock", `rockA:{role}`, q[1] * size, q[2] * size, q[3] * size, ID, q[4] * size, q[5] * size, q[6] * size, look[1], look[2])
				end
			end
		end
	end
	FINE = false

	return list
end

-- The Gallery's floor disc would cover its chasm: split it into two halves either side.
local function splitGalleryFloor(list: { Piece })
	local g = ROOMS.gallery
	for i, p in list do
		if p.n == "Floor" and p.s == "Block" and math.abs(p.x - (OX + g.x)) < 0.01 and math.abs(p.z - (OZ + g.z)) < 0.01 then
			table.remove(list, i)
			break
		end
	end
	local cw = 18
	for _, side in { -1, 1 } do
		local depth = g.rz - cw / 2 + 4
		local x, y, z = W(g.x, -1, g.z - 2 + side * (cw / 2 + depth / 2))
		put(list, nil, "Floor", "Block", x, y, z, ID, g.rx * 2 + 6, 2, depth, FLOOR_SNOW, "Snow", { solid = true })
	end
end

local cave: { Piece }? = nil
function IceCave.pieces(): { Piece }
	if not cave then
		local list = buildCave()
		splitGalleryFloor(list)
		cave = list
	end
	return cave :: { Piece }
end

-- ---------------------------------------------------------------------------------------------
-- The final chapter's pieces: the four keepsakes not already lying in the cave (Pip's goggles and
-- Juno's axe are in IceCave.pieces), a glint over each of the six, and the Deep Freeze: the tunnel
-- from the vault, the shaft, its run of hops and the summit with the Glacier. Tags: "keep:<id>"
-- (shown until that keepsake is taken), "fcrumble:<i>" (a cracked slab of FREEZE_HOPS).

local function buildChapter(): { Piece }
	local list: { Piece } = {}
	local K: { [string]: Keep } = {}
	for _, k in IceCave.KEEPS do
		K[k.id] = k
	end

	-- Each keepsake catches the eye: a soft glint over it (fine-free: phones need to find them too).
	for _, k in IceCave.KEEPS do
		put(list, nil, "KeepGlint", "Ball", k.x, k.y + 1.6, k.z, ID, 0.6, 0.6, 0.6, "#fff2c4", "Neon", { t = 0.35, tag = `keep:{k.id}`, light = { colour = "#ffd98a", range = 10, brightness = 1.1 } })
	end
	-- Captain Holt's brass compass, lid open, lying on the ice.
	do
		local k = K.holt
		local f = frame(k.x, k.y, k.z, rotY(0.7))
		local o = { tag = "keep:holt" }
		put(list, f, "Compass", "Cylinder", 0, 0.12, 0, rotZ(math.pi / 2), 0.24, 1.3, 1.3, "#c9a227", "Metal", o)
		put(list, f, "Face", "Cylinder", 0, 0.25, 0, rotZ(math.pi / 2), 0.04, 1.05, 1.05, "#f4ecd8", "SmoothPlastic", o)
		put(list, f, "Needle", "Block", 0.18, 0.29, 0, rotY(0.3), 0.5, 0.04, 0.1, "#c0392b", "SmoothPlastic", o)
		put(list, f, "Needle", "Block", -0.18, 0.29, 0, rotY(0.3), 0.5, 0.04, 0.1, "#2b2b2b", "SmoothPlastic", o)
		put(list, f, "Glass", "Cylinder", 0, 0.3, 0, rotZ(math.pi / 2), 0.05, 1.1, 1.1, "#dff4ff", "Glass", { tag = "keep:holt", t = 0.6 })
		put(list, f, "Lid", "Cylinder", 0, 0.75, -0.72, mul(rotX(-1.25), rotZ(math.pi / 2)), 0.16, 1.3, 1.3, "#b8901e", "Metal", o)
		put(list, f, "Ring", "Cylinder", 0, 0.14, 0.78, rotY(math.pi / 2), 0.08, 0.4, 0.4, "#c9a227", "Metal", o)
	end
	-- Marta's leather map case, a rolled map poking out, propped against the alcove wall.
	do
		local k = K.marta
		local f = frame(k.x, k.y, k.z, rotY(-ALCOVE_A))
		local o = { tag = "keep:marta" }
		-- (Lying along its local X, turned a little: a Cylinder's axis is its X.)
		put(list, f, "Case", "Cylinder", 0, 0.55, 0, rotY(0.3), 3, 1.1, 1.1, "#7a4a24", "Leather", o)
		for _, u in { -1.45, 1.45 } do
			put(list, f, "Cap", "Cylinder", u * math.cos(0.3), 0.55, -u * math.sin(0.3), rotY(0.3), 0.25, 1.2, 1.2, "#c9a227", "Metal", o)
		end
		put(list, f, "Strap", "Block", 0, 0.55, 0, rotY(0.3), 0.25, 1.16, 1.16, "#4a2c14", "Leather", o)
		put(list, f, "Map", "Cylinder", 2.1 * math.cos(0.3), 0.6, -2.1 * math.sin(0.3), rotY(0.3), 1.6, 0.8, 0.8, "#e9d9b0", "Fabric", o)
		put(list, f, "MapEdge", "Block", 2.6 * math.cos(0.3), 0.25, -2.6 * math.sin(0.3) + 0.3, rotY(0.5), 0.9, 0.04, 1.2, "#e9d9b0", "Fabric", o)
	end
	-- Doc Ames's specimen jar: glass, a brass lid, a label, a little beetle of living ice glowing in it.
	do
		local k = K.ames
		local f = frame(k.x, k.y, k.z, rotY(0.4))
		local o = { tag = "keep:ames" }
		put(list, f, "Jar", "Cylinder", 0, 0.8, 0, rotZ(math.pi / 2), 1.6, 1.2, 1.2, "#dff4ff", "Glass", { tag = "keep:ames", t = 0.55 })
		put(list, f, "Lid", "Cylinder", 0, 1.68, 0, rotZ(math.pi / 2), 0.2, 1.3, 1.3, "#b8901e", "Metal", o)
		put(list, f, "Label", "Block", 0, 0.8, -0.6, ID, 0.8, 0.6, 0.04, "#f4ecd8", "SmoothPlastic", o)
		put(list, f, "Beetle", "Ball", 0, 0.45, 0, ID, 0.45, 0.25, 0.6, "#5ee7ff", "Neon", { tag = "keep:ames", light = { colour = "#5ee7ff", range = 8, brightness = 1.2 } })
		put(list, f, "Beetle", "Ball", 0, 0.5, 0.32, ID, 0.28, 0.2, 0.28, "#2ad4ff", "Neon", o)
		put(list, f, "Snow", "Ball", 0, 0.02, 0, ID, 1.8, 0.2, 1.8, "#f4f9ff", "Snow", o)
	end
	-- Sully's field radio: a box, dials, a whip aerial, headphones over it.
	do
		local k = K.sully
		local f = frame(k.x, k.y, k.z, rotY(math.pi + 0.25))
		local o = { tag = "keep:sully" }
		put(list, f, "Radio", "Block", 0, 0.75, 0, ID, 2.2, 1.5, 1.2, "#4b5a3a", "Metal", o)
		put(list, f, "Panel", "Block", 0, 0.8, -0.61, ID, 1.9, 1.1, 0.04, "#2b2b2b", "SmoothPlastic", o)
		put(list, f, "Dial", "Block", -0.45, 0.95, -0.64, ID, 0.75, 0.4, 0.04, "#ffe28a", "Neon", { tag = "keep:sully", t = 0.25 })
		for _, u in { 0.35, 0.7 } do
			put(list, f, "Knob", "Cylinder", u, 0.65, -0.68, rotY(math.pi / 2), 0.16, 0.3, 0.3, "#d0d0d0", "Metal", o)
		end
		put(list, f, "Aerial", "Cylinder", 0.85, 2.6, 0.3, mul(rotZ(math.pi / 2), rotX(0.15)), 3.6, 0.08, 0.08, "#9aa4ae", "Metal", o)
		put(list, f, "Handle", "Block", 0, 1.62, 0, ID, 1.2, 0.12, 0.2, "#2b2b2b", "Leather", o)
		put(list, f, "Phones", "Cylinder", -0.6, 1.55, 0.2, rotY(math.pi / 2), 0.3, 0.5, 0.5, "#2b2b2b", "Leather", o)
		put(list, f, "Phones", "Cylinder", -1.4, 0.2, 0.6, rotY(math.pi / 2 + 0.4), 0.3, 0.5, 0.5, "#2b2b2b", "Leather", o)
	end

	-- The tunnel from the vault to the shaft (its ends at the walls: no further in).
	local shaft = { x = FREEZE.x, z = FREEZE.z, rx = FREEZE.r, rz = FREEZE.r }
	tunnelBetween(list, ROOMS.vault, shaft, 131, 2, 2)

	-- The shaft: rings of rock and ice slabs, black below the cave's floor, a dome of slabs on top.
	local n = 22
	local R = FREEZE.r
	local hole = math.atan2(TUNNEL_W / 2 + 7, R) -- (round the tunnel's mouth: no wall)
	local layer = 14
	local layers = math.ceil((FREEZE.h + 4) / layer)
	for k = 0, n - 1 do
		local a = k / n * 2 * math.pi
		local c, s = math.cos(a), math.sin(a)
		local yaw = math.atan2(c, s) -- (its back, +Z, out from the middle)
		local width = 2 * math.pi * R / n * 1.35
		local mouth = angleOff(a, math.pi) < hole
		-- (The pit: black all the way down; rock at its lip.)
		local px, py, pz = W(FREEZE.x + c * (R + 3.4), (FREEZE.bottom - 4) / 2 - 2, FREEZE.z + s * (R + 3.4))
		put(list, nil, "PitWall", "Block", px, py, pz, rotY(yaw), width, -FREEZE.bottom - 2, 7, "#101f33", "Slate", { solid = true })
		-- (Every other column's slabs start half a slab lower: level all round, their seams drew a grid.
		-- Not by the tunnel's mouth, where it'd leave a gap over it.)
		local lower = k % 2 == 1 and angleOff(a, math.pi) > hole + 0.35
		-- (From two layers under the cave's floor, darker each time, so the wall sinks into the pit.)
		for j = -2, layers - (if lower then 0 else 1) do
			local y0 = -4 + j * layer - (if lower then layer / 2 else 0)
			if mouth and y0 < TUNNEL_H + 6 and y0 > -12 then
				continue
			end
			local seed = k * 31 + j
			-- (The ice runs in veins winding up the shaft the way you climb: scattered, its slabs read
			-- as a checkerboard.)
			local vein = (k - j * 1.6 + 1.2 * hash(j, 7)) % 11
			local sunk = y0 < -10
			local ice = vein < 2.2 and not sunk
			local colour = if sunk then (if y0 < -20 then "#16232f" elseif y0 < -14 then "#2a3f55" else "#37506a") elseif ice then ICE_WALL[1 + (k + j) % #ICE_WALL] else ROCK[1 + math.floor(hash(seed, 3) * #ROCK)]
			local wx, wy, wz = W(FREEZE.x + c * (R + 3), y0 + layer / 2, FREEZE.z + s * (R + 3))
			FINE = y0 < -20
			put(list, nil, "Wall", "Block", wx, wy, wz, ypr(yaw, (hash(seed, 4) - 0.5) * 0.1, (hash(seed, 5) - 0.5) * 0.1), width, layer + 2, 7 + 2 * hash(seed, 6), colour, if ice then "Glacier" else "Slate", { solid = true })
			-- (Broken rock over each slab's face; phones see the slabs.)
			FINE = true
			face(list, list[#list], seed + 500, 3)
			FINE = false
		end
		-- The dome: a ring leaning in over the top.
		local dx, dy, dz = W(FREEZE.x + c * (R - 5), FREEZE.h, FREEZE.z + s * (R - 5))
		put(list, nil, "Roof", "Block", dx, dy, dz, ypr(yaw, -0.85, 0), width, 18, 7, if k % 3 == 0 then ICE_WALL[1] else ROCK[1 + k % #ROCK], if k % 3 == 0 then "Glacier" else "Slate", { solid = true })
		-- Ice running down the wall now and then, catching the light.
		if hash(k, 41) < 0.45 then
			FINE = true
			local ix, iy, iz = W(FREEZE.x + c * (R - 2.2), 12 + 70 * hash(k, 42), FREEZE.z + s * (R - 2.2))
			put(list, nil, "Rime", "Block", ix, iy, iz, ypr(yaw, 0, (hash(k, 43) - 0.5) * 0.2), width * 0.5, 16 + 20 * hash(k, 44), 0.6, "#9fd3ef", "Glacier", { t = 0.25 })
			FINE = false
		end
	end
	for i = -1, 1 do
		for j = -1, 1 do
			local x, y, z = W(FREEZE.x + i * 15, FREEZE.h + 2 - (i * i + j * j) * 2, FREEZE.z + j * 15)
			put(list, nil, "Roof", "Block", x, y, z, ypr(hash(i + 5, j + 5) * math.pi, (hash(j + 5, i + 5) - 0.5) * 0.3, 0), 28, 8, 28, if (i + j) % 2 == 0 then "#3e5a76" else "#6f9ec0", if (i + j) % 2 == 0 then "Slate" else "Glacier", { solid = true })
		end
	end
	do
		local bx, by, bz = W(FREEZE.x, FREEZE.bottom - 1, FREEZE.z)
		put(list, nil, "Void", "Block", bx, by, bz, ID, R * 2 + 8, 2, R * 2 + 8, "#000000", "SmoothPlastic", { solid = true })
	end
	-- Glowing crystals growing from the wall all the way up (the ice beetles' light), cyan low,
	-- violet high, so the climb reads in the dark.
	for k = 1, 8 do
		local a = k * 2.399 + 0.6
		if angleOff(a % (2 * math.pi), math.pi) < hole + 0.2 then
			a += 0.9
		end
		local c, s = math.cos(a), math.sin(a)
		local wx, wy, wz = W(FREEZE.x + c * (R - 1.4), 4 + k * 11, FREEZE.z + s * (R - 1.4))
		wallCluster(list, wx, wy, wz, math.atan2(-c, -s), 0.8 + 0.3 * hash(k, 51), if k < 5 then "#3ad8ff" else "#9a5cff", k + 900, k % 2 == 0)
	end
	-- Ledges broken out of the wall, snow lying on them and icicles under; falls of ice frozen down
	-- the veins; cracks in the bare rock. (Shallow and steep: nothing that looks like a way up, and
	-- clear of the run's own shelves.)
	FINE = true
	do
		local function free(x: number, y: number, z: number, room: number): boolean
			for _, h in IceCave.FREEZE_HOPS do
				if (h.x - x) ^ 2 + (h.z - z) ^ 2 < (room + math.max(h.w, h.d) / 2) ^ 2 and math.abs(h.y - y) < 9 then
					return false
				end
			end
			-- (Nor across the glowing crystals.)
			for _, p in list do
				if p.n == "CrystalCore" and (p.x - x) ^ 2 + (p.y - y) ^ 2 + (p.z - z) ^ 2 < 11 ^ 2 then
					return false
				end
			end
			return true
		end
		for k = 1, 26 do
			local a = k * 2.399 + 0.25
			local y0 = 6 + (k * 37 % 26) * 3.6
			local c, s = math.cos(a), math.sin(a)
			local nearDoor = angleOff(a % (2 * math.pi), math.pi) < hole + 0.25 and y0 < TUNNEL_H + 14
			local wx, wy, wz = W(FREEZE.x + c * (R - 2.6), y0, FREEZE.z + s * (R - 2.6))
			if nearDoor or not free(wx, wy, wz, 5) then
				continue
			end
			local f = frame(wx, wy, wz, rotY(math.atan2(c, s))) -- (+z into the wall)
			local wide = 8 + 6 * hash(k, 101)
			if k % 3 == 0 then
				-- A run of ice down the wall, thick at its foot.
				local tall = 15 + 8 * hash(k, 102)
				sculpt(list, f, "IceRun", if k % 2 == 0 then "tongueA" else "tongueB", 0, 0, -1.5, ID, wide * 0.8, tall, 3.4, "#a9dcf3", "Glacier")
				fringe(list, f, 0, -tall / 2 + 0.5, -1.7, ID, wide * 0.78, 2.6, k)
			else
				sculpt(list, f, "Ledge", CLIFFS[1 + k % #CLIFFS], 0, 0, -0.7, rotZ((hash(k, 103) - 0.5) * 0.16), wide, 3.2 + 1.4 * hash(k, 104), 4.6, ROCK[1 + k % #ROCK], "Slate")
				drift(list, f, 0, 1.2, -0.9, ID, wide * 0.84, 1.3, 3.6, k)
				fringe(list, f, 0, -1.2, -1.9, ID, wide * 0.8, 2.2 + hash(k, 105), k)
			end
		end
	end
	FINE = false
	-- Long icicles hanging from the dome.
	FINE = true
	for k = 1, 10 do
		local u, w = (hash(k, 60) - 0.5) * 1.3, (hash(k, 61) - 0.5) * 1.3
		local ix, iy, iz = W(FREEZE.x + u * R, FREEZE.h - 5, FREEZE.z + w * R)
		-- (Short enough that their tips stay well over the summit's heads.)
		spike(list, ix, iy, iz, 4 + 5 * hash(k, 62), 1.2 + 1.2 * hash(k, 63), hash(k, 64) * 3, "#bfe8ff", "Glass", nil, nil, 1)
	end
	FINE = false

	-- The run's tops: like the Abyss's (soft glowing rims, icicles under, cracked slabs that drop),
	-- but hung in the shaft rather than standing on columns from the pit: a shelf is braced to the
	-- wall, the rest float.
	local function rim(f: Frame, top: number, w: number, d: number, seed: number, tag: string?)
		band(list, f, top, w, d, seed, false, 1, tag)
	end
	local function under(f: Frame, top: number, w: number, d: number, seed: number, count: number, tag: string?)
		FINE = true
		for k = 1, count do
			local ox, oz = (hash(seed, k, 1) - 0.5) * w * 0.7, (hash(seed, k, 2) - 0.5) * d * 0.7
			local len = 2 + 5 * hash(seed, k, 3)
			local wd = 0.8 + 0.8 * hash(seed, k, 4)
			local fx, fy, fz = apply(f.r, ox, top - 2.4, oz)
			spike(list, f.x + fx, f.y + fy, f.z + fz, len, wd, hash(seed, k, 5) * 3, "#cdeeff", "Glass")
			if tag then
				list[#list].tag = tag
				list[#list - 1].tag = tag
			end
		end
		FINE = false
	end
	-- A brace from under a ledge back into the wall: an upside-down wedge of rock, its flat top under
	-- the ledge, its upright face against the wall, sloping down to it.
	local function brace(h: Hop, top: number)
		local rad = math.sqrt((h.x - OX - FREEZE.x) ^ 2 + (h.z - OZ - FREEZE.z) ^ 2)
		local len = R - rad + 1
		local f = frame(h.x, 0, h.z, rotY(h.yaw))
		put(list, f, "Brace", "Wedge", len / 2, top - 5.4, 0, mul(rotY(math.pi / 2), rotZ(math.pi)), math.min(h.d - 1, 5), 4, len, "#3b5774", "Slate", { solid = true })
	end
	for i, h in IceCave.FREEZE_HOPS do
		local f = frame(h.x, 0, h.z, rotY(h.yaw))
		local top = h.y
		if h.kind == "slab" or h.kind == "crumble" then
			local tag = if h.kind == "crumble" then `fcrumble:{i}` else nil
			local colour = if h.kind == "crumble" then "#b9dcef" else "#d3f0ff"
			put(list, f, "Slab", "Block", 0, top - 0.8, 0, ID, h.w, 1.6, h.d, colour, "Glacier", { t = 1, solid = true, tag = tag })
			floe(list, f, top, h.w, h.d, i, false, 1, colour, tag)
			rim(f, top, h.w, h.d, i, tag)
			under(f, top, h.w, h.d, i * 7 + 300, 3, tag)
			if h.kind == "crumble" then
				sculpt(list, f, "Crack", if i % 2 == 0 then "cracksA" else "cracksB", 0, top + 0.05, 0, ID, h.w * 0.92, 0.08, h.d * 0.92, "#f4fcff", "Neon", { t = 0.25, tag = tag })
			end
		elseif h.kind == "beam" then
			put(list, f, "Beam", "Block", 0, top - 0.6, 0, ID, h.w, 1.2, h.d, "#d8f2ff", "Ice", { t = 1, solid = true })
			floe(list, f, top, h.w, h.d, i, false, 0.7, "#d8f2ff", nil)
			band(list, f, top, h.w, h.d, i, false, 0.7, nil)
			under(f, top, h.w, h.d, i * 7 + 300, 3)
		else
			-- A ledge (start, shelf, checkpoint, summit), braced into the wall.
			ledge(list, f, top, h.w, h.d, i)
			brace(h, top)
			if h.kind ~= "start" then
				rim(f, top - 0.25, h.w, h.d, i)
				under(f, top, h.w, h.d, i * 7 + 300, 4)
			end
		end
		if h.kind == "start" then
			-- The sign: THE DEEP FREEZE, and the old ones' rope going up.
			local post = frame(h.x, h.y, h.z, rotY(h.yaw))
			for _, u in { -1.5, 1.5 } do
				put(list, post, "Post", "Block", 4.4, 2.6, u, ID, 0.6, 5.2, 0.6, "#6b4426", "Wood", { solid = true })
			end
			put(list, post, "Sign", "Block", 4.6, 4.6, 0, rotY(-math.pi / 2), 5.6, 1.8, 0.4, "#9a6a3c", "WoodPlanks", { text = "THE DEEP FREEZE", textFace = "Front", tc = "#2a1708" })
			put(list, post, "Sign", "Block", 4.6, 3.1, 0, ypr(-math.pi / 2, 0, 0.04), 4.6, 1.2, 0.35, "#8a5a33", "WoodPlanks", { text = "UP ONLY ☠", textFace = "Front", tc = "#2a1708" })
			lantern(list, post, 3, 0.6, -4, ID, 1, { colour = "#ffb04a", range = 20, brightness = 1.4 })
		elseif h.kind == "check" then
			local fr = frame(h.x, h.y, h.z, rotY(h.yaw))
			put(list, fr, "Pole", "Cylinder", 3.8, 4, 2.8, rotZ(math.pi / 2), 8, 0.5, 0.5, "#e6f2fa", "Metal", { solid = true })
			put(list, fr, "Banner", "Block", 3.8, 6.2, 1.2, rotY(math.pi / 2), 3, 3, 0.2, "#9a5cff", "Fabric", { text = "✓", textFace = "Front" })
			put(list, fr, "Banner", "Block", 3.8, 6.2, 1.2, rotY(math.pi / 2), 3, 3, 0.3, "#9a5cff", "SmoothPlastic", { t = 1, text = "✓", textFace = "Back" })
			put(list, fr, "Orb", "Ball", 3.8, 8.3, 2.8, ID, 0.9, 0.9, 0.9, "#e2ccff", "Neon", { light = { colour = "#b48cff", range = 22, brightness = 1.6 } })
		end
	end

	-- The summit: the Glacier frozen in a block of ice (client/IceCave fits the car), the chest of
	-- the old ones' hoard, gold at its foot, and the ice tunnel back down.
	do
		local s = IceCave.FREEZE_HOPS[#IceCave.FREEZE_HOPS]
		local f = frame(s.x, s.y, s.z, rotY(s.yaw))
		local car = IceCave.FREEZE_CAR
		local cf = frame(car.x, s.y, car.z, rotY(car.yaw))
		put(list, cf, "CarIce", "Block", 0, 4, 0, ID, 8.6, 8, 17.2, "#cfefff", "Glass", { t = 0.62, solid = true })
		put(list, cf, "CarIce", "Block", 0.2, 3.8, 0.1, ypr(0.04, 0.03, 0.02), 8.2, 7.4, 16.6, "#bfe8fb", "Glass", { t = 0.82 })
		put(list, cf, "Snow", "Block", 0, 8.2, 0, ypr(0, 0.02, 0.02), 8.2, 0.6, 16.8, "#f4f9ff", "Snow")
		for k, side in { -1, 1 } do
			sculpt(list, cf, "Crack", if k == 1 then "cracksA" else "cracksB", side * 4.34, 4, 1 - 2 * k, rotZ(-side * math.pi / 2), 6.4, 0.1, 8, "#ffffff", "Neon", { t = 0.5 })
		end
		for k = 1, 6 do
			local a = k / 6 * 2 * math.pi
			put(list, cf, "Rime", "Ball", math.cos(a) * 4.6, 0.3, math.sin(a) * 8.6, rotY(a), 3.4, 1.2, 2.6, "#e8f6fd", "Snow")
		end
		put(list, cf, "CarGlow", "Ball", 0, 3, 0, ID, 0.5, 0.5, 0.5, "#9fe6ff", "Neon", { t = 1, light = { colour = "#9fe6ff", range = 24, brightness = 2 } })
		-- The chest: gold-banded, lid up, coins heaped in it and spilling out.
		local c = IceCave.FREEZE_CHEST
		local ch = frame(c.x, c.y, c.z, rotY(s.yaw + math.pi / 2))
		put(list, ch, "Chest", "Block", 0, 1.1, 0, ID, 3.6, 2.2, 2.2, "#7a4a24", "WoodPlanks", { solid = true })
		for _, u in { -1.2, 1.2 } do
			put(list, ch, "Band", "Block", u, 1.1, 0, ID, 0.3, 2.3, 2.3, "#ffc93c", "Metal")
		end
		put(list, ch, "Lid", "Block", 0, 2.9, 1.4, rotX(-1.1), 3.7, 0.4, 2.2, "#6b3f1f", "WoodPlanks")
		put(list, ch, "Gold", "Ball", 0, 2.25, 0, ID, 3.2, 0.9, 1.9, "#ffd34d", "Metal", { light = { colour = "#ffcf6b", range = 12, brightness = 1 } })
		for k = 0, 7 do
			put(list, ch, "Coin", "Cylinder", -2.4 + hash(k, 171) * 4.8, 0.08, -2 - hash(k, 172) * 1.4, rotZ(math.pi / 2 + (hash(k, 173) - 0.5) * 0.4), 0.15, 0.8, 0.8, "#ffc93c", "Metal")
		end
		-- The way down: a frosted tunnel mouth in the wall behind.
		local d = IceCave.FREEZE_DOOR
		local door = frame(d.x, s.y, d.z, rotY(s.yaw + math.pi / 2)) -- its front (-Z) in toward the middle
		put(list, door, "Mouth", "Block", 0, 4, 0.6, ID, 6, 8, 0.6, "#0b2236", "SmoothPlastic", {})
		put(list, door, "Frost", "Block", 0, 4, -0.2, ID, 6.4, 8.4, 0.3, "#dff6ff", "Neon", { t = 0.55, light = { colour = "#bfefff", range = 16, brightness = 1.4 } })
		for _, u in { -4, 4 } do
			put(list, door, "Jamb", "Block", u, 4.5, 0.4, rotZ((hash(u, 19) - 0.5) * 0.2), 2.6, 10, 3, "#45637f", "Slate", { solid = true })
		end
		put(list, door, "Lintel", "Block", 0, 9.6, 0.4, ypr(0, -0.1, 0.05), 11, 2.4, 3.4, "#3e5a76", "Slate", { solid = true })
		-- Three tall figures cut in the ice behind the car, arms up: THEY were here first.
		for k = -1, 1 do
			local gx, _, gz = apply(f.r, 8, 0, 3.4 + k * 4.5)
			local g = frame(s.x + gx, s.y, s.z + gz, rotY(s.yaw - math.pi / 2))
			-- (Each in the face of its own slab of ice, back against the wall, frost at its foot.)
			put(list, g, "FigureIce", "Block", 0, 5.7, -1.65, ID, 3.9, 11.6, 3.2, "#bfe4f5", "Glacier")
			put(list, g, "FigureIce", "Block", 0.2, 11.2, -1.9, rotZ(0.3 + k * 0.2), 3, 2.6, 2.6, "#cfefff", "Glacier")
			put(list, g, "Rime", "Ball", 0, 0.2, -0.3, ID, 4.4, 1.1, 1.8, "#e8f6fd", "Snow")
			put(list, g, "Figure", "Ball", 0, 9.4, 0, ID, 1.2, 1.4, 0.3, "#8fe9ff", "Neon", { t = 0.3 })
			put(list, g, "Figure", "Block", 0, 5.6, 0, ID, 0.4, 6.4, 0.2, "#8fe9ff", "Neon", { t = 0.3 })
			put(list, g, "Figure", "Block", 0.7, 9.2, 0, rotZ(-0.5), 0.3, 2.4, 0.2, "#8fe9ff", "Neon", { t = 0.3 })
			put(list, g, "Figure", "Block", -0.7, 9.2, 0, rotZ(0.5), 0.3, 2.4, 0.2, "#8fe9ff", "Neon", { t = 0.3 })
		end
	end
	return list
end

local chapter: { Piece }? = nil
function IceCave.chapter(): { Piece }
	if not chapter then
		chapter = buildChapter()
	end
	return chapter :: { Piece }
end

-- ---------------------------------------------------------------------------------------------
-- The entrance on the mountainside: a rock arch in the slope, the frozen falls over it, a frozen
-- pool, frost and ice crystals spreading out, the old camp and its THIN ICE sign.

local function buildEntrance(): { Piece }
	local list: { Piece } = {}
	local fr = frame(EX, EY, EZ)
	local function g(lx: number, lz: number): number
		return Landscape.sample(EX + lx, EZ + lz).h - EY
	end
	-- A rounded rock (a stretched ball), and a cap of snow lying on its top when it's high up.
	local ROCKS = { "#4b4f58", "#575c66", "#43474f", "#62666f" }
	local function stone(lx: number, ly: number, lz: number, w: number, h: number, d: number, seed: number, arch: boolean?)
		-- (arch: round the mouth, kept back behind the falls, turned only a little.)
		local yaw = if arch then (hash(seed, 1) - 0.5) * 0.5 else hash(seed, 1) * math.pi
		local roll = (hash(seed, 2) - 0.5) * 0.24
		-- (A round one to bump into, inside the broken rock you see; that fills a little more, so no gaps.)
		put(list, fr, "RockBump", "Ball", lx, ly, lz, ypr(yaw, 0, roll), w, h, d, ROCKS[1 + seed % #ROCKS], "Rock", { t = 1, solid = true })
		local kit = ROCK_MESHES[1 + seed % #ROCK_MESHES]
		local b, cap = NatureShapes[kit].stone, NatureShapes[kit].cap
		local kx, ky, kz = w * 1.16 / b[4], h * 1.12 / b[5], d * (if arch then 0.86 else 1.16) / b[6]
		local r = rotY(yaw)
		sculpt(list, fr, "Rock", `{kit}:stone`, lx, ly, lz, r, b[4] * kx, b[5] * ky, b[6] * kz, ROCKS[1 + seed % #ROCKS], "Rock")
		-- Its snow, lying where the rock faces up.
		local cx, cy, cz = apply(r, (cap[1] - b[1]) * kx, (cap[2] - b[2]) * ky, (cap[3] - b[3]) * kz)
		sculpt(list, fr, "Snow", `{kit}:cap`, lx + cx, ly + cy, lz + cz, r, cap[4] * kx, cap[5] * ky, cap[6] * kz, "#f3f7fc", "Snow")
	end
	-- An icicle hanging from (lx, ly, lz), its root sunk in the lip.
	local function icicle(lx: number, ly: number, lz: number, len: number, d: number)
		spike(list, EX + lx, EY + ly, EZ + lz, len, d, lx, "#dff4ff", "Glacier", nil, nil, 1)
	end

	-- The rock arch: rounded boulders in two rings round the mouth, the outer ring bigger and set
	-- further back into the slope, boulders at its feet, and big ones behind blending into the hill.
	for k = 0, 10 do
		local t = k / 10 * math.pi
		local s = 12 + 5 * hash(k, 3)
		local y = 3 + math.sin(t) * 34
		stone(math.cos(t) * 21, y, -2 - 3 * hash(k, 4), s, s * (0.8 + 0.2 * hash(k, 5)), 11 + 3 * hash(k, 6), k, true)
	end
	for k = 0, 8 do
		local t = (k + 0.5) / 9 * math.pi
		local s = 20 + 7 * hash(k, 13)
		local y = 2 + math.sin(t) * 42
		stone(math.cos(t) * 31, y, -9 - 3 * hash(k, 14), s, s * 0.85, 16, k + 20)
	end
	for k, b in { { -12, 46, -16, 26 }, { 12, 47, -16, 26 }, { 0, 52, -22, 30 }, { -30, 30, -18, 24 }, { 30, 29, -18, 24 } } do
		stone(b[1], b[2], b[3], b[4], b[4] * 0.8, b[4], k + 40)
	end
	for k, b in { { -27, 2, 1, 11 }, { 27, 2, 1, 11 }, { -36, 1, -3, 13 }, { 36, 1, -3, 13 }, { -21, 1, 5, 7 }, { 22, 1, 5, 6 } } do
		local lx, lz = b[1], b[3]
		stone(lx, g(lx, lz) + b[2], lz, b[4], b[4] * 0.7, b[4] * 0.9, k + 60)
	end

	-- The dark mouth behind the falls (seen between its columns) and a cold glow from inside.
	put(list, fr, "Mouth", "Ball", 0, 16, -5, ID, 30, 38, 8, "#071521", "SmoothPlastic", {})
	put(list, fr, "Glow", "Ball", 0, 10, -2, ID, 1, 1, 1, "#5fd2ff", "Neon", { t = 1, light = { colour = "#5fd2ff", range = 24, brightness = 1.2 } })
	-- The frozen falls, from the arch's lip down to the pool (not solid: you step through).
	local falls: { Piece } = {}
	-- (Out past the cliff's boulders, which broke through its thinner top.)
	frozenFalls(falls, EX, EY + 39, EZ + 4.9, 0, 31, EY - 1, 5)
	for _, p in falls do
		p.solid = nil
		table.insert(list, p)
	end
	-- The lip it pours over: a rounded ice ledge under a cornice of snow, icicles along it.
	put(list, fr, "Lip", "Ball", 0, 40, 1.5, ID, 36, 5, 7, "#dff4ff", "Glacier", { t = 0.05 })
	put(list, fr, "Cornice", "Ball", 0, 42.6, 0, ID, 40, 4, 9, "#f6f9fd", "Snow", {})
	for k = 0, 22 do
		local x = -17 + k * 1.55 + (hash(k, 9) - 0.5) * 0.6
		icicle(x, 39.4 + math.sin(k * 0.9) * 0.6, 4.4 + (hash(k, 10) - 0.5) * 1.2, 2.5 + 6 * hash(k, 11), 0.8 + 0.6 * hash(k, 12))
	end
	-- The frozen pool at its foot, sunk into the ground, with ice heaped where the water froze.
	put(list, fr, "Pool", "Cylinder", 0, g(0, 12) - 0.9, 12, rotZ(math.pi / 2), 3, 26, 26, "#a9dcf5", "Ice", { solid = true })
	for k = 0, 9 do
		local x = -14 + k * 3.1 + (hash(k, 30) - 0.5) * 1.5
		local z = 4.2 + hash(k, 31) * 2
		local w = 4 + 3 * hash(k, 32)
		put(list, fr, "Mound", "Ball", x, g(x, z) + 0.4, z, rotY(hash(k, 33) * 3), w, 2 + 2 * hash(k, 34), w * 0.85, if k % 2 == 0 then "#d9f3ff" else "#c4e9fa", "Glacier", { t = 0.05 })
	end
	-- Frost and ice crystals spreading out round it, and snow drifts.
	for k = 1, 14 do
		local a = hash(k, 20) * math.pi + 0.0
		local d = 20 + 16 * hash(k, 21)
		local lx, lz = math.cos(a) * d * 1.2, 10 + math.sin(a) * d * 0.6
		local col = COLOURS[IceCave.IDS[1 + k % 4]]
		local glow = k % 4 == 0
		-- (None in front of the THIN ICE sign, which stands at -19.5, 22.)
		if (lx + 19.5) ^ 2 + (lz - 22) ^ 2 < 7 ^ 2 then
			continue
		end
		crystal(list, frame(EX + lx, EY + g(lx, lz) - 0.6, EZ + lz, ypr(hash(k, 22) * 6, (hash(k, 23) - 0.5) * 0.6, (hash(k, 24) - 0.5) * 0.6)), 3 + 5 * hash(k, 25), 0.9 + 0.8 * hash(k, 26), if glow then col.glow else "#bff0ff", glow)
	end
	for k = 1, 12 do
		local lx, lz = (hash(k, 30) - 0.5) * 84, 6 + hash(k, 31) * 26
		put(list, fr, "Drift", "Ball", lx, g(lx, lz) - 0.6, lz, rotY(hash(k, 32) * 3), 10 + 8 * hash(k, 33), 3.2, 7 + 5 * hash(k, 34), "#f3f7fd", "Snow", {})
	end

	-- The old explorer's camp: a ridge tent, a crate with a lantern, a campfire ringed with stones,
	-- a sled, a pickaxe and the THIN ICE sign (facing the road). Each thing stands on its own ground.
	do
		local cx, cz = -32, 22
		local base = rotY(0.5)
		local function at(ox: number, oz: number, yaw: number?): Frame
			local wx, _, wz = apply(base, ox, 0, oz)
			local r = if yaw then mul(base, rotY(yaw)) else base
			return frame(EX + cx + wx, EY + g(cx + wx, cz + wz), EZ + cz + wz, r)
		end
		-- The tent: two sloping sides on a ridge pole, closed at the back, open (dark) at the front.
		local tent = at(0, 0)
		put(list, tent, "Groundsheet", "Block", 0.4, 0.05, 0, ID, 8.4, 0.1, 6, "#4b5a3a", "Fabric", {})
		for _, side in { -1, 1 } do
			put(list, tent, "Tent", "Block", 0, 1.6, side * 1.2, rotX(-side * 0.64), 7, 4, 0.15, if side == 1 then "#d2662f" else "#c0582a", "Fabric", { solid = true })
			put(list, tent, "TentEnd", "Wedge", -3.5, 1.6, side * 1.2, if side == 1 then rotY(math.pi) else ID, 0.12, 3.2, 2.4, "#b4512a", "Fabric", {})
			put(list, tent, "Door", "Wedge", 3.45, 1.6, side * 1.2, if side == 1 then rotY(math.pi) else ID, 0.1, 3.2, 2.4, "#2a1308", "Fabric", {})
			put(list, tent, "Flap", "Wedge", 3.9, 1.2, side * 2.0, mul(rotY(side * 0.7), if side == 1 then rotY(math.pi) else ID), 0.1, 2.4, 1.4, "#d2662f", "Fabric", {})
		end
		put(list, tent, "Ridge", "Cylinder", 0, 3.25, 0, ID, 7.8, 0.22, 0.22, "#6b4426", "Wood", {})
		for _, ex in { -3.7, 3.7 } do
			-- (Guy ropes from each end of the ridge to a stake.)
			local sx = ex * 1.7
			put(list, tent, "Rope", "Cylinder", (ex + sx) / 2, 3.25 / 2, 0, axisX(sx - ex, -3.25, 0), math.sqrt((sx - ex) ^ 2 + 3.25 ^ 2), 0.08, 0.08, "#e0d2b0", "Fabric", {})
			put(list, tent, "Stake", "Cylinder", sx, 0.3, 0, rotZ(math.pi / 2), 0.8, 0.2, 0.2, "#6b4426", "Wood", {})
		end
		-- The crate, banded, with a lantern on it and the pickaxe leaning on it.
		local crate = at(7, 2, 0.3)
		put(list, crate, "Crate", "Block", 0, 1.2, 0, ID, 3, 2.4, 2.4, "#8a5a33", "WoodPlanks", { solid = true })
		for _, y in { 0.45, 1.95 } do
			put(list, crate, "Band", "Block", 0, y, 0, ID, 3.16, 0.22, 2.56, "#5a3a1e", "Wood", {})
		end
		put(list, crate, "Base", "Cylinder", 0, 2.5, 0, rotZ(math.pi / 2), 0.2, 0.9, 0.9, "#3b3f45", "Metal", {})
		put(list, crate, "LanternGlass", "Block", 0, 3.05, 0, ID, 0.65, 0.9, 0.65, "#fff0c8", "Glass", { t = 0.55 })
		put(list, crate, "LanternFlame", "Egg", 0, 3.0, 0, ID, 0.18, 0.3, 0.18, "#ffb04a", "Neon", { light = { colour = "#ffb04a", range = 16, brightness = 1.4 } })
		put(list, crate, "Top", "Cylinder", 0, 3.6, 0, rotZ(math.pi / 2), 0.2, 0.9, 0.9, "#3b3f45", "Metal", {})
		put(list, crate, "Handle", "Block", 0, 3.95, 0, ID, 0.08, 0.5, 0.6, "#3b3f45", "Metal", {})
		put(list, crate, "Handle", "Block", -1.9, 1.5, 0.6, rotZ(0.45), 0.25, 3.4, 0.25, "#5a3a1e", "Wood", {})
		put(list, crate, "Pick", "Block", -1.18, 3.05, 0.6, rotZ(0.45), 2.4, 0.35, 0.35, "#9aa3ad", "Metal", {})
		-- The campfire: logs crossed over embers in a ring of stones.
		local fire = at(4, 6)
		for k = 0, 7 do
			local a = k / 8 * 2 * math.pi
			put(list, fire, "Stone", "Ball", math.cos(a) * 1.4, 0.2, math.sin(a) * 1.4, rotY(a), 0.8, 0.55, 0.65, ROCKS[1 + k % #ROCKS], "Rock", {})
		end
		put(list, fire, "Embers", "Ball", 0, 0.15, 0, ID, 1.8, 0.4, 1.8, "#ff7a2a", "Neon", { light = { colour = "#ff8a3a", range = 14, brightness = 1.2 }, heat = true })
		for k = 0, 2 do
			put(list, fire, "Log", "Cylinder", 0, 0.45, 0, mul(rotY(k * 1.05), rotZ(0.2)), 2.4, 0.4, 0.4, "#4a3020", "Wood", {})
		end
		-- The sled, its rope trailing.
		local sled = at(10, -2, 0.4)
		for _, side in { -0.7, 0.7 } do
			put(list, sled, "Runner", "Block", side, 0.2, 0, ID, 0.18, 0.3, 4, "#6b4426", "Wood", {})
			put(list, sled, "Curl", "Cylinder", side, 0.55, -2, ID, 0.18, 0.8, 0.8, "#6b4426", "Wood", {})
		end
		put(list, sled, "Deck", "Block", 0, 0.5, 0.2, ID, 1.7, 0.18, 3.4, "#a8784a", "WoodPlanks", {})
		put(list, sled, "Rope", "Cylinder", 0, 0.1, -3.4, rotY(math.pi / 2), 2.6, 0.1, 0.1, "#e0d2b0", "Fabric", {})
		-- The THIN ICE sign on two posts, a little snow on top; its face turned to the road.
		local sign = at(11, 6)
		for _, x in { -2, 2 } do
			put(list, sign, "Post", "Cylinder", x, 2, 0, rotZ(math.pi / 2), 4, 0.4, 0.4, "#6b4426", "Wood", { solid = true })
		end
		put(list, sign, "Sign", "Block", 0, 3.4, 0.25, rotZ(-0.05), 5.6, 2.2, 0.35, "#9a6a3c", "WoodPlanks", { text = "THIN ICE", textFace = "Back", tc = "#2a1708" })
		put(list, sign, "Snow", "Block", 0, 4.6, 0.25, rotZ(-0.05), 5.7, 0.3, 0.5, "#f6f9fd", "Snow", {})
	end
	-- The prompt's spot: a tall see-through part in the falls (client/IceCave puts the E on it).
	put(list, fr, "FallsDoor", "Block", 0, 6, 2.5, ID, 12, 12, 2, "#ffffff", "SmoothPlastic", { t = 1, tag = "door" })
	return list
end

local entrance: { Piece }? = nil
function IceCave.entrance(): { Piece }
	if not entrance then
		entrance = buildEntrance()
	end
	return entrance :: { Piece }
end

return IceCave
