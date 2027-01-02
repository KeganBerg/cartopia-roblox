--!strict
-- Crew Row: a block of six brick warehouses in Velora's old town, beside the Seaport, where the crews
-- have their headquarters (Kegan's approved plan, 2027-01-02; rules in shared/CrewHQ). Three face each
-- street. A warehouse belongs to a crew while its members are on the server (server/CrewRow hands them
-- out); inside, every headquarters has the same rooms, more of them at each level, in the crew's colour:
--   1 Garage     show cars down both sides, the crew wall of faces round the door, the emblem on the floor
--   2 Workshop   the car lift, the planning table under its green lamp, the war screen
--   3 Clubhouse  the trophy hall at the back and the lounge upstairs over it
--   4 Rooftop    hot tub, fire pit, bar, pool table and the crew's flag
--
-- Block space: a across the block (the city's u), l along it (the city's v), y over the street's top; the
-- block's middle at a = l = 0. Unit space: x across a warehouse, z in from its front wall, y as above, its
-- front looking out along -z.
--
-- Plain arithmetic: shared/Metro (the block it takes), shared/Places, the tests and the preview tools use
-- it; client/CrewRow builds it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local CrewRow = {}

type Piece = { [string]: any }
export type Look = {
	name: string,
	tag: string,
	emblem: string,
	color: string,
	level: number,
	-- The crew's drivers, Leader first: { id, name, role }.
	drivers: { any }?,
	-- Whose show car stands in each space: their names.
	cars: { string }?,
	-- The war screen: { us, them, emblem, color } (nil: no war this week).
	war: any?,
	-- What the trophy cases hold: { wins, league, goals, heists }.
	trophies: any?,
}

CrewRow.NAME = "Crew Row"
CrewRow.I, CrewRow.J = 17, 6
CrewRow.KEY = "2660,6" -- shared/Metro.LANDMARKS' key ("<u line>,<j>")
CrewRow.BU, CrewRow.BV = 2850, 11510 -- the block's middle (city u, v)
CrewRow.YAW = -3 * math.pi / 4 -- shared/Metro.YAW
CrewRow.STREET_Y = 21 -- shared/Metro.Y
CrewRow.G = 0.4 -- every floor here: the sidewalks' height, so cars roll straight in
CrewRow.LOT = 166 -- the block's edge (inside the sidewalks)
CrewRow.NEAR, CrewRow.FINE = 760, 260

-- A warehouse: how wide and deep it is outside, its walls, its front wall's distance from the block's middle.
CrewRow.W, CrewRow.D, CrewRow.T, CrewRow.FRONT = 104, 148, 1.6, 158
CrewRow.EAVE = 33 -- the roof's top
CrewRow.DOOR = { x0 = -12, x1 = 12, h = 15 } -- the roll-up door's opening
CrewRow.LOFT = { z = 122, y = 16.4 } -- the lounge: from here to the back wall, its floor
-- The stairs up to it, and the ones on from it to the roof.
CrewRow.STAIRS = { x = -24, w = 7, z0 = 94, z1 = 122 }
CrewRow.ROOF_STAIRS = { x0 = -46, x1 = -18, z0 = 139, z1 = 146 }

local G, W, D, T, EAVE = CrewRow.G, CrewRow.W, CrewRow.D, CrewRow.T, CrewRow.EAVE
local DOOR, LOFT, STAIRS, RS = CrewRow.DOOR, CrewRow.LOFT, CrewRow.STAIRS, CrewRow.ROOF_STAIRS
local X = W / 2 - T -- the inside walls' faces
local BACK = D - T
local HALF_PI = math.pi / 2

-- ---- Where things are -----------------------------------------------------------------------------

export type Unit = { n: number, a: number, l: number, turn: number, brick: string, trim: string }
-- The six: No. 1 to 3 on the +l street, 4 to 6 on the -l one, left to right as you face them.
CrewRow.UNITS = {
	{ n = 1, a = 108, l = 158, turn = math.pi, brick = "#4b4651", trim = "#8d8894" },
	{ n = 2, a = 0, l = 158, turn = math.pi, brick = "#8a3f2d", trim = "#d3c3b4" },
	{ n = 3, a = -108, l = 158, turn = math.pi, brick = "#a0563a", trim = "#cdbba6" },
	{ n = 4, a = -108, l = -158, turn = 0, brick = "#7a3b2a", trim = "#cbb9a8" },
	{ n = 5, a = 0, l = -158, turn = 0, brick = "#5b5560", trim = "#a39ea8" },
	{ n = 6, a = 108, l = -158, turn = 0, brick = "#96492f", trim = "#d3c3b4" },
} :: { Unit }

-- Unit (x, z) to block (a, l), and back.
function CrewRow.toBlock(u: Unit, x: number, z: number): (number, number)
	local c, s = math.cos(u.turn), math.sin(u.turn)
	return u.a + x * c + z * s, u.l - x * s + z * c
end
function CrewRow.toUnit(u: Unit, a: number, l: number): (number, number)
	local c, s = math.cos(u.turn), math.sin(u.turn)
	local da, dl = a - u.a, l - u.l
	return da * c - dl * s, da * s + dl * c
end

local COS, SIN = math.cos(CrewRow.YAW), math.sin(CrewRow.YAW)
function CrewRow.toWorld(a: number, l: number): (number, number)
	local u, v = CrewRow.BU + a, CrewRow.BV + l
	return u * COS + v * SIN, -u * SIN + v * COS
end
function CrewRow.fromWorld(x: number, z: number): (number, number)
	local u, v = x * COS - z * SIN, x * SIN + z * COS
	return u - CrewRow.BU, v - CrewRow.BV
end
-- A spot in the world: { x, y (its floor), z, yaw (the way a person there faces) } from a warehouse's
-- (x, z), standing at height y, facing (dx, dz).
function CrewRow.spot(u: Unit, x: number, z: number, y: number?, dx: number?, dz: number?): { [string]: number }
	local a, l = CrewRow.toBlock(u, x, z)
	local wx, wz = CrewRow.toWorld(a, l)
	local a2, l2 = CrewRow.toBlock(u, x + (dx or 0), z + (dz or 1))
	local fx, fz = CrewRow.toWorld(a2, l2)
	return { x = wx, y = CrewRow.STREET_Y + (y or G), z = wz, yaw = math.atan2(-(fx - wx), -(fz - wz)) }
end
-- Which warehouse a world point is inside (margin: that much out past its walls), and where in it.
function CrewRow.at(x: number, z: number, margin: number?): (Unit?, number, number)
	local a, l = CrewRow.fromWorld(x, z)
	local m = margin or 0
	for _, u in CrewRow.UNITS do
		local ux, uz = CrewRow.toUnit(u, a, l)
		if math.abs(ux) <= W / 2 + m and uz >= -m and uz <= D + m then
			return u, ux, uz
		end
	end
	return nil, 0, 0
end
function CrewRow.onBlock(x: number, z: number, margin: number?): boolean
	local a, l = CrewRow.fromWorld(x, z)
	local m = CrewRow.LOT + (margin or 0)
	return math.abs(a) <= m and math.abs(l) <= m
end

-- The show car spaces, in order (odd on the left as you come in, even on the right): the car's middle
-- and the way it points (across, its nose to the aisle).
CrewRow.SPACE = { w = 11.6, d = 22 }
function CrewRow.space(n: number): { x: number, z: number, side: number }
	local row = (n - 1) // 2
	local side = if n % 2 == 1 then -1 else 1
	return { x = side * (X - 1.5 - CrewRow.SPACE.d / 2), z = 14 + CrewRow.SPACE.w * (row + 0.5), side = side }
end

-- How far in from the door the floor reaches at each level: past it a boarded wall, with what opens next.
function CrewRow.reach(level: number): number
	return if level <= 1 then 74 elseif level == 2 then 112 else BACK
end

-- ---- Drawing ---------------------------------------------------------------------------------------

local function shade(hex: string, f: number): string
	local function c(i: number): string
		local v = tonumber(string.sub(hex, i, i + 1), 16) :: number
		-- (f over 1 goes towards white, so a dark colour still lightens.)
		local out = if f <= 1 then v * f else v + (255 - v) * (f - 1)
		return string.format("%02x", math.clamp(math.floor(out + 0.5), 0, 255))
	end
	return "#" .. c(2) .. c(4) .. c(6)
end

local STEEL, DARK, INK = "#23262d", "#15171c", "#1b2233"
local CONCRETE = "#a9a6a3"
local WARM = "#ffd9a0"
local WOOD = "#6b4a34"

local function kitFor(out: { Piece }, u: Unit): any
	return (shared("HomeRooms") :: any).kit(out, u.a, u.l, u.turn, 7 * u.n)
end

-- Words on a thin board. They read from the side the board's front faces: turn 0 looks out to -z (the
-- street), math.pi into the warehouse, HALF_PI to -x.
local function words(k: any, n: string, x: number, y: number, z: number, w: number, h: number, board: string, text: string, props: any?): Piece
	local p = k:box(n, x, y - h / 2, z, w, h, 0.12, board, "SmoothPlastic")
	p.text, p.tc, p.ts, p.font, p.pad = text, "#ffffff", "none", "LuckiestGuy", 0.1
	for key, v in props or {} do
		if key == "turn" then
			p.ry += v
		else
			p[key] = v
		end
	end
	return p
end

-- Words painted on the floor, read walking in from the door.
local function painted(k: any, n: string, x: number, y: number, z: number, size: number, ground: string, text: string, colour: string)
	local p = k:box(n, x, y - size / 2, z, size, size, 0.05, ground, "SmoothPlastic")
	p.rx, p.text, p.tc, p.ts, p.font, p.pad = HALF_PI, text, colour, "none", "LuckiestGuy", 0.02
end

-- A steel window: its glass, lit warm at night, and its bars, on a wall's face. out: -1 on a face that
-- looks out to -z, 1 to +z.
local function window(k: any, x: number, y0: number, z: number, w: number, h: number, out: number, lamp: string?, glass: string)
	local pane = k:box("Pane", x, y0, z + out * 0.06, w, h, 0.12, glass, "SmoothPlastic")
	pane.lamp = lamp
	for _, e in { -1, 1 } do
		k:box("WindowFrame", x + e * (w / 2), y0 - 0.25, z + out * 0.2, 0.5, h + 0.5, 0.4, DARK, "Metal")
	end
	for _, y in { y0 - 0.25, y0 + h - 0.25 } do
		k:box("WindowFrame", x, y, z + out * 0.2, w, 0.5, 0.4, DARK, "Metal")
	end
	local n = math.max(2, math.floor(w / 3 + 0.5))
	for i = 1, n - 1 do
		k:box("WindowBar", x - w / 2 + w * i / n, y0, z + out * 0.18, 0.2, h, 0.3, DARK, "Metal").tier = "near"
	end
	for i = 1, 2 do
		k:box("WindowBar", x, y0 + h * i / 3 - 0.1, z + out * 0.18, w, 0.2, 0.3, DARK, "Metal").tier = "near"
	end
end

-- The front wall's windows: middle and width.
local PANES = { { -43, 8 }, { 25.6, 11 }, { 40, 11 } }
CrewRow.PANES = PANES
local SIDE_DOOR = -29 -- the painted door beside the roll-up one

-- A warehouse's walls, roof and front: the same whoever has it.
local function building(out: { Piece }, u: Unit)
	local k = kitFor(out, u)
	local brick, trim = u.brick, u.trim
	local H = EAVE - 1
	local first = #out + 1
	-- The floor: poured concrete, in big slabs.
	k:span("Floor", -W / 2, W / 2, -0.6, 0, D, G + 0.6, CONCRETE, "Concrete", true)
	-- Side and back walls, and the front's pieces round the door.
	for _, e in { -1, 1 } do
		k:box("Wall", e * (W / 2 - T / 2), G, D / 2, T, H, D, brick, "Brick", true).shadow = true
	end
	k:box("Wall", 0, G, D - T / 2, W - 2 * T, H, T, brick, "Brick", true)
	k:span("Wall", -X, DOOR.x0, G, 0, T, H, brick, "Brick", true)
	k:span("Wall", DOOR.x1, X, G, 0, T, H, brick, "Brick", true)
	k:span("Wall", DOOR.x0, DOOR.x1, G + DOOR.h, 0, T, H - DOOR.h, brick, "Brick", true)
	-- The roof, open over the stairs up to it (covered by a hatch until the rooftop opens).
	k:span("Roof", -X, X, EAVE - 0.6, T, RS.z0, 1, "#3c4148", "Slate", true)
	k:span("Roof", -X, RS.x0, EAVE - 0.6, RS.z0, BACK, 1, "#3c4148", "Slate", true)
	k:span("Roof", RS.x1, X, EAVE - 0.6, RS.z0, BACK, 1, "#3c4148", "Slate", true)
	k:span("Roof", RS.x0, RS.x1, EAVE - 0.6, RS.z1, BACK, 1, "#3c4148", "Slate", true)
	-- The parapet and its stone cap.
	for _, e in { -1, 1 } do
		k:box("Parapet", e * (W / 2 - T / 2), G + H, D / 2, T, 4.2, D, brick, "Brick", true)
		k:box("Cap", e * (W / 2 - T / 2), G + H + 4.2, D / 2, T + 0.8, 0.7, D + 0.8, trim, "Concrete")
	end
	for _, z in { T / 2, D - T / 2 } do
		k:box("Parapet", 0, G + H, z, W - 2 * T, 4.2, T, brick, "Brick", true)
		k:box("Cap", 0, G + H + 4.2, z, W - 2 * T, 0.7, T + 0.8, trim, "Concrete")
	end
	for i = first, #out do
		out[i].tier = "far"
	end

	-- ---- The street side ----
	first = #out + 1
	-- Brick piers, each with a stone block on top, a cornice on dentils and the plinth.
	local dark = shade(brick, 0.82)
	for _, x in { -W / 2 + 2, -17, 17, W / 2 - 2 } do
		k:box("Pier", x, G, -0.5, 4, EAVE + 1.6, 1, dark, "Brick")
		k:box("PierCap", x, EAVE + 2, -0.55, 5, 3.4, 1.8, trim, "Concrete")
	end
	k:box("Cornice", 0, EAVE - 1.2, -0.6, W + 0.3, 1.2, 1.3, trim, "Concrete")
	k:box("CorniceLip", 0, EAVE, -0.8, W + 0.6, 0.5, 1.8, trim, "Concrete")
	for i = 0, 21 do
		local x = -W / 2 + 4.6 + i * (W - 9.2) / 21
		if math.abs(math.abs(x) - 17) < 2.6 then
			continue -- (a pier's there)
		end
		k:box("Dentil", x, EAVE - 2.1, -0.45, 1.2, 0.9, 0.9, trim, "Concrete").tier = "fine"
	end
	for _, r in { { -W / 2, DOOR.x0 - 1.2 }, { DOOR.x1 + 1.2, W / 2 } } do
		k:span("Plinth", r[1], r[2], G, -0.35, 0, 2.6, "#4a4b50", "Concrete")
	end
	-- The roll-up door's steel frame, its striped guards and the drum its shutter rolls into.
	for _, e in { -1, 1 } do
		k:box("DoorPost", e * (DOOR.x1 + 0.6), G, T / 2, 1.2, DOOR.h + 1.2, T + 1, DARK, "Metal", true)
		for i = 0, 7 do
			k:box("Hazard", e * (DOOR.x1 + 0.6), G + i * 0.9, -0.56, 1.22, 0.9, 0.16, if i % 2 == 0 then "#ffc42e" else DARK, "SmoothPlastic")
		end
	end
	k:span("DoorHead", DOOR.x0 - 1.2, DOOR.x1 + 1.2, G + DOOR.h - 0.05, -0.5, T + 0.5, 1.25, DARK, "Metal")
	k:rod("Drum", 0, G + DOOR.h - 0.9, T + 1.4, DOOR.x1 - DOOR.x0 + 1.6, 2.4, "#8b9198", "Metal")
	-- Windows, each on a stone sill; the painted door under its little roof is the crew's (front()).
	for _, p in PANES do
		window(k, p[1], G + 5, 0, p[2], 9.5, -1, WARM, "#4d5a6b")
		k:box("Sill", p[1], G + 4.1, -0.6, p[2] + 1.6, 0.6, 1.3, trim, "Concrete")
		k:box("Lintel", p[1], G + 15, -0.2, p[2] + 1.6, 1.1, 0.5, trim, "Concrete")
		window(k, p[1], G + 5, T, p[2], 9.5, 1, nil, "#5d6b7c")
		-- A planter under it, clipped round.
		k:box("Planter", p[1], G, -2, p[2], 1.9, 2.4, "#5a3a29", "Wood", true)
		k:box("PlanterSoil", p[1], G + 1.8, -2, p[2] - 0.5, 0.2, 1.9, "#3b2a20", "Ground")
		local n = math.floor(p[2] / 2.6)
		for i = 1, n do
			k:ball("Bush", p[1] + (i - (n + 1) / 2) * 2.5, G + 2.7, -2, 2.5, if i % 2 == 0 then "#3f7d3a" else "#4a8c42", "Grass")
		end
	end
	-- A drain pipe down from the roof, and the number over the door.
	k:pole("Pipe", 47, G, -0.5, EAVE - 2, 0.9, "#2e3138", "Metal")
	for _, y in { 8, 20 } do
		k:box("PipeClip", 47, G + y, -0.4, 1.4, 0.4, 0.9, "#22252b", "Metal").tier = "fine"
	end
	-- Steel windows high in the side walls, seen from inside.
	for _, e in { -1, 1 } do
		for z = 26, 98, 24 do
			for _, face in { { e * X, -e } } :: { { number } } do
				local p = k:box("Pane", face[1] + face[2] * 0.06, G + 18, z, 0.12, 8, 13, "#26324a", "SmoothPlastic")
				p.lamp = nil
				for _, o in { -1, 1 } do
					k:box("WindowFrame", face[1] + face[2] * 0.2, G + 17.7, z + o * 6.5, 0.4, 8.6, 0.5, DARK, "Metal")
					k:box("WindowFrame", face[1] + face[2] * 0.2, G + 21.7 + o * 4.1, z, 0.4, 0.5, 13, DARK, "Metal")
				end
				k:box("WindowBar", face[1] + face[2] * 0.18, G + 21.9, z, 0.3, 0.2, 13, DARK, "Metal").tier = "fine"
				for o = -1, 1 do
					k:box("WindowBar", face[1] + face[2] * 0.18, G + 18, z + o * 3.25, 0.3, 8, 0.2, DARK, "Metal").tier = "fine"
				end
			end
		end
	end
	for i = first, #out do
		out[i].tier = out[i].tier or "near"
	end
end

-- The block: its paving and the six warehouses. Tiers as shared/Reserve's ("far", "near", "fine").
function CrewRow.pieces(): { Piece }
	local out: { Piece } = {}
	local L = CrewRow.LOT
	local function slab(n: string, a0: number, a1: number, l0: number, l1: number, c: string, m: string)
		table.insert(out, { n = n, s = "Block", u = (a0 + a1) / 2, y = G / 2 - 0.3, v = (l0 + l1) / 2, w = a1 - a0, h = G + 0.6, d = l1 - l0, c = c, m = m, solid = true, tier = "far" })
	end
	-- The aprons before the doors, and the alleys between and behind.
	for _, s in { -1, 1 } do
		slab("Apron", -L, L, if s < 0 then -L else 158, if s < 0 then -158 else L, "#8f8b86", "Concrete")
		slab("Alley", 52, 56, if s < 0 then -158 else 10, if s < 0 then -10 else 158, "#5f5d5b", "Asphalt")
		slab("Alley", -56, -52, if s < 0 then -158 else 10, if s < 0 then -10 else 158, "#5f5d5b", "Asphalt")
		slab("Edge", if s < 0 then -L else 160, if s < 0 then -160 else L, -158, 158, "#8f8b86", "Concrete")
	end
	slab("Yard", -160, 160, -10, 10, "#5f5d5b", "Asphalt")
	for _, u in CrewRow.UNITS do
		building(out, u)
		local k = kitFor(out, u)
		words(k, "DoorNumber", 0, G + DOOR.h + 0.62, -0.58, 3, 1, DARK, tostring(u.n), { tc = "#ffca28" }).tier = "fine"
	end
	-- The yard's bits: bins and pallets along the back walls.
	for i, a in { -140, -84, -20, 36, 90, 138 } :: { number } do
		local s = if i % 2 == 0 then 1 else -1
		local function add(n: string, da: number, y: number, dl: number, w: number, h: number, d: number, c: string, m: string, solid: boolean?)
			table.insert(out, { n = n, s = "Block", u = a + da, y = G + y + h / 2, v = s * 6.6 + dl, w = w, h = h, d = d, c = c, m = m, solid = solid == true, tier = "near" })
		end
		add("Dumpster", 0, 0, 0, 9, 5, 5, "#2f5d4a", "Metal", true)
		add("DumpsterLid", 0, 5, 0, 9.3, 0.4, 5.3, "#1f2a26", "SmoothPlastic")
		for j = 0, 2 do
			add("Pallet", 10, j * 0.8, 0, 5, 0.6, 5, "#a9825a", "WoodPlanks", j == 0)
		end
	end
	return out
end

-- ---- A crew's own: its front, and the rooms its level has opened -----------------------------------

-- The shutter in the doorway: down (up = 0) to rolled right up (1).
function CrewRow.shutter(u: Unit, up: number): { Piece }
	local out: { Piece } = {}
	local k = kitFor(out, u)
	local h = DOOR.h * (1 - math.clamp(up, 0, 1))
	local n = math.ceil(h / 1.25)
	for i = 1, n do
		local top = G + DOOR.h - (i - 1) * 1.25 - DOOR.h * math.clamp(up, 0, 1)
		local y0 = math.max(G, top - 1.2)
		if top - y0 > 0.1 then
			k:span("Slat", DOOR.x0, DOOR.x1, y0, 0.7, 1, top - y0, if i % 2 == 0 then "#8b9198" else "#7f858c", "Metal", true)
		end
	end
	return out
end

-- The front in the crew's colour: the painted side door and its little roof. The sign over the
-- roll-up door is the crew's own (shared/ShopSigns, client/CrewRow); SIGN is where it hangs.
CrewRow.SIGN = { x = 0, y = 23.4, w = 44, h = 7 }
function CrewRow.front(u: Unit, look: Look): { Piece }
	local out: { Piece } = {}
	local k = kitFor(out, u)
	local c = look.color
	k:box("SideDoor", SIDE_DOOR, G, -0.15, 6, 10, 0.5, shade(c, 0.85), "Wood")
	for _, e in { -1, 1 } do
		k:box("SideDoorFrame", SIDE_DOOR + e * 3.3, G, -0.25, 0.6, 10.6, 0.8, DARK, "Metal")
	end
	k:box("SideDoorFrame", SIDE_DOOR, G + 10, -0.25, 7.2, 0.6, 0.8, DARK, "Metal")
	k:box("SideDoorGlass", SIDE_DOOR, G + 6, -0.45, 2.6, 2.8, 0.1, "#dfe9ee", "SmoothPlastic").lamp = WARM
	k:box("SideDoorHandle", SIDE_DOOR + 2.2, G + 4.3, -0.6, 0.3, 1.2, 0.4, "#d4a72c", "Metal")
	local hood = k:box("Hood", SIDE_DOOR, G + 11.1, -1.9, 9, 0.35, 4, c, "Metal")
	hood.rx = 0.2
	for _, e in { -1, 1 } do
		k:box("HoodArm", SIDE_DOOR + e * 3.8, G + 10.9, -1.5, 0.25, 0.25, 3, DARK, "Metal")
	end
	-- Gooseneck lamps over the sign.
	for _, x in { -16.5, -5.5, 5.5, 16.5 } do
		local y = CrewRow.SIGN.y + CrewRow.SIGN.h / 2
		k:box("LampArm", x, y + 1.5, -1.5, 0.3, 0.3, 3, DARK, "Metal")
		k:pole("LampShade", x, y + 0.5, -2.9, 1.1, 2, DARK, "Metal")
		local bulb = k:pole("LampBulb", x, y + 0.35, -2.9, 0.2, 1.5, "#fff2d0", "Neon")
		bulb.light = { colour = WARM, range = 15, brightness = 0.7 }
	end
	return out
end

-- The steel frame, the lamps and the strips of light down both walls.
local function frame(k: any, look: Look, reach: number)
	local c, glow = look.color, shade(look.color, 1.35)
	for z = 14, BACK - 2, 2 * CrewRow.SPACE.w do -- (between the cars' names)
		if z > reach then
			break
		end
		for _, e in { -1, 1 } do
			k:box("Column", e * (X - 0.7), G, z, 1.4, EAVE - 1, 1.8, STEEL, "Metal", true)
		end
		if reach > LOFT.z and z > LOFT.z then
			continue -- (not across the lounge's own sign)
		end
		for _, y in { EAVE - 2.2, EAVE - 5.4 } do
			k:box("Truss", 0, y, z, 2 * X - 2.8, 0.6, 0.8, STEEL, "Metal")
		end
		for i = 0, 9 do
			local b = k:box("TrussBrace", -X + 9 + i * (2 * X - 18) / 9, EAVE - 5.2, z, 0.4, 3.8, 0.4, STEEL, "Metal")
			b.rz = if i % 2 == 0 then 0.6 else -0.6
			b.tier = "fine"
		end
	end
	for _, e in { -1, 1 } do
		k:span("DarkBand", e * X, e * (X - 0.25), G, T, reach, 4, "#1c1e25", "SmoothPlastic")
		k:span("LightStrip", e * X, e * (X - 0.35), G + 4, T, reach, 0.4, c, "Neon")
		k:span("LightRail", e * X, e * (X - 0.5), G + 15.1, T, reach, 0.5, DARK, "Metal")
		k:span("LightStrip", e * X, e * (X - 0.4), G + 15.6, T, reach, 0.35, glow, "Neon")
	end
	for z = 26, reach - 6, 24 do
		k:pole("LampCord", 0, EAVE - 4.4, z, 3.9, 0.16, DARK, "Metal")
		k:pole("LampDrum", 0, EAVE - 7, z, 2.6, 6, "#1d1f26", "Metal")
		k:pole("LampRim", 0, EAVE - 7.15, z, 0.3, 6.3, "#3a3d46", "Metal")
		local bulb = k:pole("LampBulb", 0, EAVE - 7.3, z, 0.2, 5.2, "#fff4dd", "Neon")
		bulb.light = { colour = "#ffe9c9", range = 46, brightness = 1.1 }
	end
end

-- The floor's markings: slab joints, the crew's two lines from the door, its emblem, the spaces.
local function markings(k: any, look: Look, reach: number, spaces: number)
	local c = look.color
	for z = 24, reach - 4, 24 do
		k:box("Joint", 0, G, z, 2 * X, 0.03, 0.18, "#7f7c79", "Concrete")
	end
	for _, x in { -18, 0, 18 } do
		k:span("Joint", x - 0.09, x + 0.09, G, T, reach, 0.03, "#7f7c79", "Concrete")
	end
	local far = math.min(reach - 8, 66)
	for _, e in { -1, 1 } do
		k:span("CrewLine", e * 8.6, e * 9.6, G, T + 0.6, far, 0.06, c, "SmoothPlastic")
	end
	-- The emblem, painted on the floor facing whoever comes in.
	local ring = k:pole("EmblemRing", 0, G, 36, 0.08, 17, c, "SmoothPlastic")
	ring.tier = "near"
	k:pole("EmblemFace", 0, G, 36, 0.11, 15.6, "#f4f2f6", "SmoothPlastic")
	painted(k, "Emblem", 0, G + 0.11, 36, 10.8, "#f4f2f6", look.emblem, "#ffffff")
	for n = 1, spaces do
		local s = CrewRow.space(n)
		if s.z + 6 > reach then
			break
		end
		local z0, z1 = s.z - CrewRow.SPACE.w / 2, s.z + CrewRow.SPACE.w / 2
		local lines: { number } = if n <= 2 then { z0, z1 } else { z1 }
		for _, z in lines do
			k:box("SpaceLine", s.x, G, z, CrewRow.SPACE.d, 0.05, 0.35, "#f2f0ee", "SmoothPlastic")
		end
		painted(k, "SpaceNumber", s.x - s.side * (CrewRow.SPACE.d / 2 + 2.4), G + 0.01, s.z, 3.4, CONCRETE, tostring(n), "#ffffff")
		-- Whose car it is, on the wall behind it.
		local name = look.cars and look.cars[n]
		if name then
			words(k, "SpaceName", s.side * (X - 0.05), G + 9.6, s.z, 8.6, 2.5, "#14161d", string.upper(name), { turn = s.side * HALF_PI, pad = 0.14 })
			k:box("SpaceNameEdge", s.side * (X - 0.06), G + 8.1, s.z, 0.14, 0.25, 8.6, c, "Neon")
		end
	end
end

-- The crew wall: two boards of faces inside, either side of the door (client/CrewRow puts each
-- driver's picture on its "Face").
local function crewWall(k: any, look: Look)
	local drivers = look.drivers or {}
	for b = 0, 1 do
		local cx = if b == 0 then -31 else 31
		k:box("FaceBoard", cx, G + 16.6, T + 0.2, 32, 13.4, 0.4, "#14161d", "SmoothPlastic")
		for _, e in { -1, 1 } do
			k:box("FaceBoardEdge", cx, G + 23.3 + e * 6.7 - 0.15, T + 0.25, 32.3, 0.3, 0.5, look.color, "Neon")
		end
		for i = 0, 9 do
			local d = drivers[b * 10 + i + 1]
			-- (Read from inside, the first on the left.)
			local x, y = cx - 12.4 + (i % 5) * 6.2, G + 26.4 - (i // 5) * 6.3
			local officer = d and (d.role == "leader" or d.role == "co_leader")
			k:box("FaceTile", x, y - 3, T + 0.44, 5.8, 6, 0.1, if officer then shade(look.color, 0.8) else "#232733", "SmoothPlastic")
			if d then
				local face = k:box("Face", x, y - 1.3, T + 0.54, 3.9, 3.9, 0.1, if officer then shade(look.color, 1.25) else "#3a4052", "SmoothPlastic")
				face.face = d.id
				words(k, "FaceName", x, y - 2, T + 0.54, 5.4, 1.1, if officer then shade(look.color, 0.8) else "#232733", string.upper(d.name), { turn = math.pi, pad = 0.04 })
			end
		end
	end
end

-- The crew photo: its frame over the door (client/CrewPhoto draws the picture on the "CrewPhoto"
-- board), and the camera on its tripod. People stand on the emblem for it (PHOTO.r from its middle).
CrewRow.PHOTO = { x = 0, z = 36, r = 9, cam = { x = 14.5, z = 19 }, y = 24.2, w = 26, h = 11.4 }
local function photoWall(k: any, look: Look)
	local P = CrewRow.PHOTO
	k:box("PhotoFrame", P.x, P.y - P.h / 2 - 0.5, T + 0.2, P.w + 1, P.h + 1, 0.4, "#14161d", "SmoothPlastic")
	for _, e in { -1, 1 } do
		k:box("PhotoEdge", P.x, P.y + e * (P.h / 2 + 0.35) - 0.15, T + 0.25, P.w + 1.3, 0.3, 0.5, look.color, "Neon")
		k:box("PhotoEdge", P.x + e * (P.w / 2 + 0.5), P.y - P.h / 2 - 0.5, T + 0.25, 0.3, P.h + 1, 0.5, look.color, "Neon")
	end
	local board = k:box("CrewPhoto", P.x, P.y - P.h / 2, T + 0.44, P.w, P.h, 0.1, "#232733", "SmoothPlastic")
	board.ry += math.pi
	words(k, "PhotoTitle", P.x, P.y + 3.4, T + 0.54, P.w - 2, 4.4, "#232733", "CREW PHOTO", { turn = math.pi, pad = 0.05 })
	words(k, "PhotoHow", P.x, P.y - 1.9, T + 0.54, P.w - 2, 2.2, "#232733", "STAND ON THE EMBLEM, THEN PRESS THE CAMERA", { turn = math.pi, pad = 0.05, tc = "#ffc42e" })
	-- The camera: three legs, its head, body, lens and flash, turned to the emblem.
	local C = P.cam
	local turn = math.atan2(-(P.x - C.x), -(P.z - C.z))
	local fx, fz = -math.sin(turn), -math.cos(turn)
	for i = 0, 2 do
		local t = turn + math.pi + i * 2 * math.pi / 3
		local leg = k:box("TripodLeg", C.x - math.sin(t) * 0.85, G, C.z - math.cos(t) * 0.85, 0.22, 4.5, 0.22, DARK, "Metal")
		leg.ry += t
		leg.rx = 0.36
		k:ball("TripodFoot", C.x - math.sin(t) * 1.66, G + 0.14, C.z - math.cos(t) * 1.66, 0.34, "#3a3d46", "SmoothPlastic")
	end
	k:pole("TripodPost", C.x, G + 2.6, C.z, 2.3, 0.3, "#3a3d46", "Metal")
	k:pole("TripodHead", C.x, G + 4.75, C.z, 0.3, 0.9, DARK, "Metal")
	local function part(n: string, f: number, side: number, y: number, w: number, h: number, d: number, c: string, m: string?): Piece
		local p = k:box(n, C.x + fx * f - fz * side, y, C.z + fz * f + fx * side, w, h, d, c, m or "SmoothPlastic")
		p.ry += turn
		return p
	end
	part("CameraBody", 0, 0, G + 5.05, 1.9, 1.25, 0.8, "#1d1f26")
	part("CameraBand", 0, 0, G + 5.3, 1.94, 0.55, 0.84, look.color)
	part("CameraPrism", 0, 0, G + 6.3, 0.75, 0.38, 0.66, "#1d1f26")
	part("CameraGrip", 0.12, -0.8, G + 5.05, 0.36, 1.15, 0.9, "#2b2e37")
	part("CameraShutter", 0, -0.72, G + 6.3, 0.26, 0.12, 0.26, "#e53935")
	part("CameraScreen", -0.42, 0, G + 5.3, 1.2, 0.75, 0.04, "#bfe6ff", "Neon").tier = "fine"
	for i, l in { { 0.65, 1.02, 0.5, "#15171c" }, { 1.0, 0.92, 0.3, "#3a3d46" }, { 1.16, 0.7, 0.06, "#6fa8dc" } } do
		local lens = k:rod("CameraLens", C.x + fx * l[1], G + 5.65, C.z + fz * l[1], l[3], l[2], l[4], if i == 3 then "Glass" else "SmoothPlastic")
		lens.ry += turn + HALF_PI
	end
end

-- The boarded wall where the next level will be.
local function boards(k: any, z: number, up: any, x: number)
	local n = 16
	local w = 2 * X / n
	for i = 1, n do
		k:box("Board", -X + (i - 0.5) * w, G, z + 0.4, w - 0.12, 14, 0.5, if i % 3 == 0 then "#b58c5f" elseif i % 3 == 1 then "#c19a6c" else "#bb9265", "WoodPlanks", true)
	end
	for _, y in { 2.2, 11 } do
		k:box("BoardRail", 0, G + y, z - 0.05, 2 * X, 1, 0.4, "#9c7650", "WoodPlanks")
	end
	k:box("BoardSignBack", x, G + 6.6, z - 0.3, 30, 5.6, 0.3, DARK, "Metal")
	words(k, "BoardSign", x, G + 10.5, z - 0.52, 28.6, 2.6, "#ffc42e", `NEXT: {up.name}`, { tc = INK, pad = 0.08 })
	words(k, "BoardCost", x, G + 8, z - 0.52, 28.6, 1.9, "#ffc42e", `{up.commas} COINS IN THE CREW FUND`, { tc = INK, pad = 0.06 })
end

local function furnish(k: any, id: string, x: number, y: number, z: number, turn: number, tint: string?)
	local Rooms, Homes, Furniture = shared("HomeRooms") :: any, shared("Homes") :: any, shared("HomeFurniture") :: any
	local it = Homes.item(id)
	local from = #k.out + 1
	local c, s = math.cos(k.th), math.sin(k.th)
	local sub = Rooms.kit(k.out, k.oa + x * c + z * s, k.ob - x * s + z * c, k.th + turn, k.seed)
	Furniture.draw(sub, it, tint)
	for i = from, #k.out do
		k.out[i].y += y
	end
end

-- The workshop: the two-post lift (the top war racer's car stands on it: CrewRow.LIFT), the bench and
-- its tool wall, the planning table under the green lamp, and the war screen.
CrewRow.LIFT = { x = 15, z = 88, y = 9.2 }
CrewRow.TABLE = { x = -15, z = 84 }
CrewRow.SCREEN = { x = -32, y = 22.5, z = 104, w = 22, h = 9.5 }
local function workshop(k: any, look: Look, reach: number)
	local L = CrewRow.LIFT
	k:box("LiftPad", L.x, G, L.z, 20, 0.08, 24, "#1b1c20", "Rubber")
	for i = 0, 7 do
		for _, e in { -1, 1 } do
			k:box("LiftHazard", L.x - 8.75 + i * 2.5, G, L.z + e * 11.6, 1.25, 0.1, 0.8, "#ffc42e", "SmoothPlastic").tier = "fine"
		end
	end
	for _, e in { -1, 1 } do
		k:box("LiftFoot", L.x + e * 8.4, G, L.z, 2.6, 0.5, 5, "#164a8f", "Metal", true)
		k:box("LiftPost", L.x + e * 8.4, G, L.z, 1.8, 15, 2.2, "#1f63b8", "Metal", true)
		k:box("LiftSlot", L.x + e * 7.45, G + 1, L.z, 0.14, 13, 0.7, "#0f2c55", "Metal")
		k:box("LiftCarriage", L.x + e * 7.5, G + L.y - 2.2, L.z, 1, 2.4, 4.2, "#164a8f", "Metal")
		for _, o in { -1, 1 } do
			local arm = k:box("LiftArm", L.x + e * 5.4, G + L.y - 1.3, L.z + o * 2.9, 5.6, 0.5, 0.8, "#ffc42e", "Metal")
			arm.ry += e * o * 0.75
			k:pole("LiftPadTop", L.x + e * 3.5, G + L.y - 0.9, L.z + o * 4.6, 0.5, 1.1, "#24262c", "Rubber")
		end
	end
	k:box("LiftHead", L.x, G + 15, L.z, 18.6, 1.3, 1.6, "#1f63b8", "Metal")
	-- The bench with its drawers, and the tools hung over it.
	local bz = reach - 2
	k:box("BenchTop", 15, G + 3.4, bz, 24, 0.5, 3.4, WOOD, "WoodPlanks", true)
	for i = 0, 5 do
		local cab = k:box("BenchDrawers", 5 + i * 4, G, bz, 3.8, 3.4, 3, if i % 2 == 0 then "#2b2f38" else "#c8372d", "Metal", true)
		cab.tier = "near"
		for j = 0, 2 do
			k:box("DrawerPull", 5 + i * 4, G + 0.8 + j * 1, bz - 1.56, 2, 0.2, 0.12, "#c9ced6", "Metal").tier = "fine"
		end
	end
	for _, e in { -1, 1 } do
		k:box("ToolPost", 15 + e * 11.4, G, bz + 1.82, 0.5, 12.2, 0.3, DARK, "Metal")
	end
	k:box("ToolBoard", 15, G + 4.6, bz + 1.6, 24, 7.6, 0.3, "#c9a36f", "WoodPlanks")
	for i = 0, 10 do
		local x, len = 4.6 + i * 2.08, 2.2 + (i * 7 % 5) * 0.55
		k:box("Tool", x, G + 10.6 - len, bz + 1.35, 0.42, len, 0.22, "#aab2bc", "Metal").tier = "fine"
		k:box("ToolGrip", x, G + 10.2 - len, bz + 1.3, 0.6, 1, 0.34, ({ "#e23b2e", "#ffb300", "#1e88e5" })[i % 3 + 1], "SmoothPlastic").tier = "fine"
	end
	for i, x in { 6.5, 8.4, 10.3 } do
		k:pole("Can", x, G + 3.9, bz - 0.4, 1.5, 1.2, ({ "#e23b2e", "#1e88e5", "#ffb300" })[i], "Metal")
	end
	k:box("Vise", 24, G + 3.9, bz - 0.7, 1.6, 1.1, 1.8, "#3c5a7d", "Metal")
	-- Tyres stacked by the lift, and an oil drum.
	for s = 0, 1 do
		for i = 0, 3 do
			k:pole("Tyre", 2.6 + s * 3.6, G + i * 1.25, L.z - 13, 1.2, 3.5, "#1e1e21", "Rubber", true)
			k:pole("TyreHole", 2.6 + s * 3.6, G + i * 1.25 + 1, L.z - 13, 0.22, 1.9, "#0d0d0f", "Rubber").tier = "fine"
		end
	end
	k:pole("OilDrum", 27.5, G, 100, 5, 3.4, "#1e5fa8", "Metal", true)
	for _, y in { 1.6, 3.3 } do
		k:pole("OilDrumRib", 27.5, G + y, 100, 0.2, 3.55, "#174a84", "Metal").tier = "fine"
	end
	-- The planning table: a blueprint pinned under a green lamp, stools round it.
	local P = CrewRow.TABLE
	k:box("PlanTop", P.x, G + 3.6, P.z, 11, 0.5, 6.4, WOOD, "WoodPlanks", true)
	for _, ex in { -1, 1 } do
		for _, ez in { -1, 1 } do
			k:box("PlanLeg", P.x + ex * 4.9, G, P.z + ez * 2.6, 0.7, 3.6, 0.7, shade(WOOD, 0.8), "Wood", true)
		end
	end
	k:box("Blueprint", P.x, G + 4.1, P.z, 7.6, 0.06, 4.8, "#1565c0", "SmoothPlastic")
	for i = 0, 3 do
		k:box("BlueprintLine", P.x - 2.4 + i * 1.5, G + 4.16, P.z + (i % 2) * 0.6 - 0.3, 0.1, 0.03, 3, "#d7e8fb", "SmoothPlastic").tier = "fine"
		k:box("BlueprintLine", P.x, G + 4.16, P.z - 1.6 + i * 1, 5.4, 0.03, 0.1, "#d7e8fb", "SmoothPlastic").tier = "fine"
	end
	k:pole("Mug", P.x + 4.6, G + 4.1, P.z - 1.8, 0.9, 0.7, "#e23b2e", "SmoothPlastic")
	for _, e in { { -3.6, -4.8 }, { 3.6, -4.8 }, { -3.6, 4.8 }, { 3.6, 4.8 } } do
		k:pole("StoolSeat", P.x + e[1], G + 2.4, P.z + e[2], 0.5, 2.2, shade(WOOD, 0.75), "Wood", true)
		k:pole("StoolPost", P.x + e[1], G, P.z + e[2], 2.4, 0.4, "#8d939b", "Metal")
		k:pole("StoolFoot", P.x + e[1], G, P.z + e[2], 0.2, 1.9, "#8d939b", "Metal")
	end
	k:pole("GreenCord", P.x, G + 12, P.z, EAVE - 0.5 - G - 12, 0.14, DARK, "Metal")
	k:pole("GreenShade", P.x, G + 10.6, P.z, 1.5, 4.6, "#1b5e20", "Metal")
	local lamp = k:pole("GreenBulb", P.x, G + 10.4, P.z, 0.2, 3.8, "#eaffd6", "Neon")
	lamp.light = { colour = "#d9ffc4", range = 18, brightness = 0.9 }
	-- The war screen hangs from the trusses, facing the door.
	local S = CrewRow.SCREEN
	local sz = math.min(S.z, reach - 2)
	for _, e in { -1, 1 } do
		k:pole("ScreenRod", S.x + e * 8, S.y + S.h / 2, sz + 0.4, EAVE - 0.5 - S.y - S.h / 2, 0.3, DARK, "Metal")
	end
	k:box("ScreenCase", S.x, S.y - S.h / 2 - 0.4, sz + 0.4, S.w + 0.8, S.h + 0.8, 0.8, DARK, "Metal")
	k:box("ScreenFace", S.x, S.y - S.h / 2, sz - 0.05, S.w, S.h, 0.12, shade(look.color, 0.35), "SmoothPlastic").screen = "war"
	local war = look.war
	words(k, "ScreenTitle", S.x, S.y + 3.1, sz - 0.14, S.w - 2, 2, shade(look.color, 0.35), "CREW WAR", { pad = 0.04 })
	if war then
		words(k, "ScreenScore", S.x, S.y - 0.2, sz - 0.14, S.w - 9, 4, shade(look.color, 0.35), `{war.us} vs {war.them}`, { pad = 0.02 })
		words(k, "ScreenUs", S.x + S.w / 2 - 2.6, S.y - 0.2, sz - 0.16, 3.6, 3.6, shade(look.color, 0.35), look.emblem, { pad = 0 })
		words(k, "ScreenThem", S.x - S.w / 2 + 2.6, S.y - 0.2, sz - 0.16, 3.6, 3.6, shade(look.color, 0.35), war.emblem, { pad = 0 })
		local total = math.max(1, war.us + war.them)
		local wide = S.w - 3
		local mine = wide * (if war.us + war.them > 0 then war.us / total else 0.5)
		k:span("ScreenBarThem", S.x - wide / 2, S.x + wide / 2, S.y - 3.9, sz - 0.2, sz - 0.1, 0.9, war.color or "#ffb300", "Neon")
		k:span("ScreenBarUs", S.x + wide / 2 - mine, S.x + wide / 2, S.y - 3.95, sz - 0.28, sz - 0.12, 1, shade(look.color, 1.2), "Neon")
	else
		words(k, "ScreenScore", S.x, S.y - 1, sz - 0.14, S.w - 2, 3, shade(look.color, 0.35), "RACE TO START ONE", { pad = 0.06 })
	end
end

-- The trophy hall under the lounge: four glass cases, each filling up with what the crew has done.
CrewRow.CASES = { "wins", "league", "goals", "heists" }
local function trophyHall(k: any, look: Look)
	local t = look.trophies or {}
	local cases: { { any } } = {
		{ "WAR WINS", tostring(t.wins or 0), "#8e24aa", (t.wins or 0) > 0 },
		{ "WAR LEAGUE", string.upper(t.league or "NONE"), "#9fe8ff", t.league ~= nil },
		{ "WEEKLY GOALS", tostring(t.goals or 0), "#ffc42e", (t.goals or 0) > 0 },
		{ "HEISTS", tostring(t.heists or 0), "#ffca28", (t.heists or 0) > 0 },
	}
	for i, q in cases do
		local x, z = 30 - i * 12, BACK - 4.4
		k:box("CaseBase", x, G, z, 10, 3, 4.6, DARK, "Metal", true)
		k:box("CaseTop", x, G + 3, z, 10, 0.3, 4.6, shade(look.color, 1.7), "SmoothPlastic")
		words(k, "CasePlate", x, G + 2.3, z - 2.37, 9, 1.5, "#d9a520", `{q[1]} {q[2]}`, { tc = INK, pad = 0.06 })
		local glass = k:box("CaseGlass", x, G + 3.3, z, 9.6, 7, 4.2, "#dbeeff", "Glass")
		glass.t = 0.82
		k:box("CaseLid", x, G + 10.3, z, 10, 0.4, 4.6, DARK, "Metal")
		local glow = k:box("CaseLight", x, G + 10.15, z, 8, 0.15, 3, "#fff4dd", "Neon")
		glow.light = if i % 2 == 1 then { colour = "#ffe9c9", range = 12, brightness = 0.6 } else nil
		if q[4] then
			k:pole("TrophyFoot", x, G + 3.3, z, 0.7, 2.6, "#3a2a20", "Wood")
			if i == 1 then
				-- A shield on crossed swords.
				for _, e in { -1, 1 } do
					local blade = k:box("Sword", x, G + 4, z + 0.3, 0.3, 5.4, 0.14, "#cfd6de", "Metal")
					blade.rz = e * 0.7
				end
				k:box("Shield", x, G + 5.3, z - 0.1, 2.7, 2.5, 0.5, q[3], "Metal")
				local tip = k:box("ShieldTip", x, G + 4.35, z - 0.1, 1.9, 1.9, 0.5, q[3], "Metal")
				tip.rz = math.pi / 4
			elseif i == 2 then
				for j, w in { 1.4, 2.6, 3.2, 2.2 } do
					local gem = k:box("LeagueGem", x, G + 3.9 + j * 0.75, z, w, 0.75, w, if j % 2 == 0 then "#b9f0ff" else q[3], "Glass")
					gem.ry += math.pi / 4
				end
			elseif i == 3 then
				k:pole("StarPost", x, G + 4, z, 2, 0.5, "#d9a520", "Metal")
				-- Five points, each tapering in three steps.
				for j = 0, 4 do
					local turn = j * 2 * math.pi / 5
					for step, q2 in { { 0.55, 1.35 }, { 1.15, 0.9 }, { 1.7, 0.42 } } do
						local arm = k:box("Star", x - math.sin(turn) * q2[1], G + 6.85 + math.cos(turn) * q2[1], z, q2[2], 0.7, 0.6 - step * 0.08, q[3], "Metal")
						arm.rz = turn
					end
				end
				k:ball("StarHeart", x, G + 7.2, z, 1.2, q[3], "Metal")
			else
				for row = 0, 2 do
					for j = 1, 3 - row do
						k:box("GoldBar", x + (j - (4 - row) / 2) * 1.9, G + 4 + row * 0.8, z, 1.7, 0.75, 1.2, q[3], "Metal")
					end
				end
			end
		end
	end
end

-- The stairs: open treads on two steel stringers, rails up both sides. Along z (x middle) or along x.
local function stairs(k: any, x0: number, z0: number, x1: number, z1: number, y0: number, y1: number, wide: number)
	local alongZ = math.abs(z1 - z0) > math.abs(x1 - x0)
	local run = if alongZ then z1 - z0 else x1 - x0
	local n = math.ceil((y1 - y0) / 0.95)
	local len = math.abs(run) / n
	for i = 1, n do
		local f = (i - 0.5) / n
		local x, z = x0 + (x1 - x0) * f, z0 + (z1 - z0) * f
		k:box("Tread", x, y0 + (y1 - y0) * i / n - 0.38, z, if alongZ then wide else len + 0.25, 0.35, if alongZ then len + 0.25 else wide, WOOD, "WoodPlanks")
	end
	-- (Walked on as one smooth ramp under the treads.)
	local long = math.sqrt(run * run + (y1 - y0) ^ 2)
	local angle = math.atan2(y1 - y0, math.abs(run))
	local mx, mz, my = (x0 + x1) / 2, (z0 + z1) / 2, (y0 + y1) / 2
	local function slope(n2: string, off: number, up: number, w: number, h: number, c: string, solid: boolean?): Piece
		local p = if alongZ
			then k:box(n2, mx + off, my + up - h / 2, mz, w, h, long, c, "Metal", solid)
			else k:box(n2, mx, my + up - h / 2, mz + off, long, h, w, c, "Metal", solid)
		if alongZ then
			p.rx = -angle * (if run > 0 then 1 else -1)
		else
			p.rz = angle * (if run > 0 then 1 else -1)
		end
		return p
	end
	local ramp = slope("Ramp", 0, -0.1, wide, 0.3, DARK, true)
	ramp.t = 1
	for _, e in { -1, 1 } do
		slope("Stringer", e * (wide / 2), -0.5, 0.35, 1.3, DARK)
		slope("Rail", e * (wide / 2), 3.3, 0.3, 0.3, "#c9ced6")
		local guard = slope("RailGuard", e * (wide / 2), 1.8, 0.25, 3, "#c9ced6", true)
		guard.t = 1
		for i = 0, 4 do
			local f = (i + 0.3) / 4.6
			k:box("RailPost", x0 + (x1 - x0) * f + (if alongZ then e * wide / 2 else 0), y0 + (y1 - y0) * f, z0 + (z1 - z0) * f + (if alongZ then 0 else e * wide / 2), 0.25, 3.3, 0.25, "#c9ced6", "Metal")
		end
	end
end

local function railing(k: any, x0: number, x1: number, z: number, y: number)
	k:span("RailTop", x0, x1, y + 3.4, z - 0.15, z + 0.15, 0.3, "#c9ced6", "Metal")
	local glass = k:span("RailGlass", x0, x1, y + 0.3, z - 0.06, z + 0.06, 2.9, "#dbeeff", "Glass", true)
	glass.t = 0.75
	local n = math.max(1, math.floor((x1 - x0) / 8))
	for i = 0, n do
		k:box("RailPost", x0 + (x1 - x0) * i / n, y, z, 0.3, 3.4, 0.3, "#c9ced6", "Metal")
	end
end

-- The lounge over the trophy hall.
local function lounge(k: any, look: Look)
	local c, y, z0 = look.color, LOFT.y, LOFT.z
	local glow = shade(c, 1.45)
	k:span("LoftFloor", -X, X, y - 1, z0, BACK, 1, "#7d5a40", "WoodPlanks", true)
	k:span("LoftBeam", -X, X, y - 2, z0 - 0.3, z0 + 0.8, 2, STEEL, "Metal")
	k:span("LoftLight", -X, X, y - 0.75, z0 - 0.45, z0 - 0.3, 0.3, glow, "Neon")
	for _, x in { -36, -12, 12, 36 } do
		k:box("LoftPost", x, G, z0 + 0.4, 1.2, y - 2, 1.2, STEEL, "Metal", true)
	end
	stairs(k, STAIRS.x, STAIRS.z0, STAIRS.x, STAIRS.z1, G, y, STAIRS.w)
	railing(k, -X, STAIRS.x - STAIRS.w / 2 - 0.3, z0 + 0.4, y)
	railing(k, STAIRS.x + STAIRS.w / 2 + 0.3, X, z0 + 0.4, y)
	-- The crew's name in lights on the back wall.
	words(k, "LoungeName", 8, G + 25.6, BACK - 0.1, 52, 6, "#2a1c20", string.upper(look.name), { tc = shade(c, 1.75), ts = c, pad = 0.05, glow = true })
	local wash = k:box("LoungeWash", 8, G + 22, BACK - 0.4, 50, 0.25, 0.3, c, "Neon")
	wash.light = { colour = glow, range = 30, brightness = 1 }
	-- Right as you look at it from the door: the dance floor and the DJ; left: the games.
	local DX = 36
	for i = 0, 4 do
		for j = 0, 2 do
			k:box("DanceTile", DX - 8 + i * 4, y, z0 + 5 + j * 4, 3.9, 0.15, 3.9, if (i + j) % 2 == 0 then glow else shade(c, 1.75), "Neon").t = 0.25
		end
	end
	furnish(k, "dj-booth", DX, y, BACK - 3.4, 0, c)
	for _, e in { -1, 1 } do
		k:box("Speaker", DX + e * 6.6, y, BACK - 2.4, 3.4, 7, 3, "#17181d", "SmoothPlastic", true)
		for _, q in { { 1.9, 2.5 }, { 5, 1.7 } } do
			local cone = k:rod("SpeakerCone", DX + e * 6.6, y + q[1], BACK - 3.95, 0.14, q[2], "#3a3d46", "Metal")
			cone.ry += HALF_PI
		end
	end
	-- The jukebox and the snack machine.
	k:box("Snacks", 24, y, BACK - 2, 4.6, 8, 3, shade(c, 0.8), "Metal", true)
	k:box("SnackGlass", 23.5, y + 2.2, BACK - 3.55, 3.2, 5, 0.1, "#1a1f2b", "SmoothPlastic")
	for row = 0, 3 do
		for j = 0, 3 do
			k:box("Snack", 22.5 + j * 0.68, y + 2.6 + row * 1.15, BACK - 3.65, 0.5, 0.75, 0.12, ({ "#e23b2e", "#ffb300", "#43a047", "#1e88e5" })[(row + j) % 4 + 1], "SmoothPlastic").tier = "fine"
		end
	end
	do
		local Crew = shared("CrewFurniture") :: any
		local c2, s2 = math.cos(k.th), math.sin(k.th)
		local x, z = 18, BACK - 1.9
		local from = #k.out + 1
		for _, it in Crew.ITEMS do
			if it.id == "jukebox" then
				Crew.draw((shared("HomeRooms") :: any).kit(k.out, k.oa + x * c2 + z * s2, k.ob - x * s2 + z * c2, k.th, k.seed), it, nil, look)
			end
		end
		for i = from, #k.out do
			k.out[i].y += y
		end
	end
	-- The bar and its stools, sofas round a rug, arcade machines, pool and foosball.
	furnish(k, "home-bar", 6, y, BACK - 2, 0, nil)
	for i = -1, 1 do
		furnish(k, "bar-stool", 6 + i * 3, y, BACK - 7.4, math.pi, c)
	end
	furnish(k, "rug", -9, y, z0 + 9, 0, c)
	furnish(k, "sofa", -9, y, z0 + 13.6, 0, c)
	furnish(k, "sofa", -9, y, z0 + 3.9, math.pi, c)
	furnish(k, "coffee-table", -9, y, z0 + 8.8, 0, nil)
	for i = 0, 2 do
		furnish(k, "arcade-machine", -47.6, y, z0 + 4 + i * 3.6, -HALF_PI, nil)
	end
	furnish(k, "pool-table", -34, y, z0 + 8, 0, nil)
end

-- The roof: a timber deck under strings of bulbs, and the crew's flag over the street.
local function rooftop(k: any, look: Look)
	local y, c = EAVE + 0.4, look.color
	-- The stair house over the way up, open to the front.
	k:span("StairHouse", RS.x0 - 0.8, RS.x0, y, RS.z0 - 0.8, RS.z1 + 0.6, 9, "#4a3a34", "Brick", true)
	k:span("StairHouse", RS.x0, RS.x1, y, RS.z1 - 0.2, RS.z1 + 0.6, 9, "#4a3a34", "Brick", true)
	k:span("StairHouse", RS.x0, RS.x1, y, RS.z0 - 0.8, RS.z0, 9, "#4a3a34", "Brick", true)
	k:span("StairHouseRoof", RS.x0 - 1.4, RS.x1 + 1, y + 9, RS.z0 - 1.4, RS.z1 + 1, 0.6, DARK, "Slate", true)
	local lamp = k:box("StairLamp", (RS.x0 + RS.x1) / 2, y + 8.5, (RS.z0 + RS.z1) / 2, 3, 0.3, 1, "#fff4dd", "Neon")
	lamp.light = { colour = WARM, range = 20, brightness = 0.8 }
	-- The deck.
	local x0, x1, z0, z1 = -38, 38, 8, 62
	k:span("DeckBase", x0, x1, y, z0, z1, 0.5, "#6e4c33", "Wood", true)
	for i = 0, 17 do
		k:span("DeckPlank", x0 + 0.1, x1 - 0.1, y + 0.5, z0 + i * 3 + 0.08, z0 + i * 3 + 2.92, 0.12, if i % 2 == 0 then "#a0714a" else "#976a45", "WoodPlanks")
	end
	local f = y + 0.6
	furnish(k, "hot-tub", 26, f, 20, 0, nil)
	furnish(k, "pool-table", 26, f, 44, HALF_PI, nil)
	furnish(k, "home-bar", -30, f, 48, -HALF_PI, nil)
	-- (Its shelves hang on a timber screen.)
	k:box("BarScreen", -32.15, f, 48, 0.3, 8.4, 9.4, "#6e4c33", "WoodPlanks", true)
	k:box("BarScreenCap", -32.15, f + 8.4, 48, 0.7, 0.3, 9.8, DARK, "Metal")
	for i = -1, 1 do
		furnish(k, "bar-stool", -25, f, 48 + i * 3, HALF_PI, c)
	end
	-- The fire pit, and sofas on three sides of it.
	local px, pz = -18, 24
	for i = 0, 11 do
		local a = i * math.pi / 6
		local stone: Piece = k:box("PitStone", px + math.cos(a) * 3.4, f, pz + math.sin(a) * 3.4, 1.9, if i % 2 == 0 then 1.6 else 1.45, 1.2, if i % 2 == 0 then "#77736e" else "#85807a", "Slate", true)
		stone.ry += HALF_PI - a
	end
	k:pole("PitCoals", px, f, pz, 1, 5.6, "#2a1a14", "Slate")
	for i = 0, 2 do
		local log = k:rod("PitLog", px, f + 1.2, pz, 4, 0.7, "#4a2e1d", "Wood")
		log.ry += i * math.pi / 3
	end
	local fire = k:ball("PitFire", px, f + 1.3, pz, 1.4, "#ff8a1f", "Neon")
	fire.fire = true
	fire.light = { colour = "#ffa24d", range = 24, brightness = 1.3 }
	furnish(k, "sofa", px, f, pz + 9, 0, c)
	furnish(k, "sofa", px, f, pz - 9, math.pi, c)
	furnish(k, "sofa", px - 9, f, pz, -HALF_PI, c)
	-- Bulbs strung between posts round the deck.
	local posts = { { x0, z0 }, { 0, z0 }, { x1, z0 }, { x1, z1 }, { 0, z1 }, { x0, z1 } }
	for _, p in posts do
		k:pole("StringPost", p[1], y, p[2], 11, 0.5, DARK, "Metal", true)
	end
	for _, line in { { 1, 5 }, { 2, 4 }, { 6, 2 }, { 5, 3 } } do
		local p, q = posts[line[1]], posts[line[2]]
		local n = 12
		local lastX, lastY, lastZ = nil :: number?, nil :: number?, nil :: number?
		for i = 0, n do
			local t = i / n
			local x, z = p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t
			local yy = y + 10.8 - 2.6 * 4 * t * (1 - t)
			if lastX and lastY and lastZ then
				-- The wire from the last bulb to this one.
				local dx, dy, dz = x - lastX, yy - lastY, z - lastZ
				local wire = k:rod("StringWire", (x + lastX) / 2, (yy + lastY) / 2, (z + lastZ) / 2, math.sqrt(dx * dx + dy * dy + dz * dz), 0.1, DARK, "SmoothPlastic")
				wire.ry += math.atan2(-dz, dx)
				wire.rz = math.atan2(dy, math.sqrt(dx * dx + dz * dz))
			end
			if i > 0 and i < n then
				k:ball("StringBulb", x, yy - 0.35, z, 0.5, "#ffe7b0", "Neon")
			end
			lastX, lastY, lastZ = x, yy, z
		end
	end
	-- The flag, out over the front corner.
	k:pole("FlagPole", -44, y, 5, 24, 0.7, "#d5d9df", "Metal", true)
	k:ball("FlagBall", -44, y + 24.4, 5, 1.3, "#d9a520", "Metal")
	local flag = k:box("Flag", -36.4, y + 14, 5, 14.5, 9, 0.16, c, "Fabric")
	flag.text, flag.ts, flag.tc, flag.pad, flag.font, flag.both = look.emblem, "none", "#ffffff", 0.1, "LuckiestGuy", true
end

local function commas(n: number): string
	local s = tostring(n)
	local out = string.gsub(string.reverse(s), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(out), "^,", ""))
end

-- Everything inside one crew's warehouse at its level (and on its roof).
function CrewRow.inside(u: Unit, look: Look): { Piece }
	local Rules = shared("CrewHQ") :: any
	local out: { Piece } = {}
	local k = kitFor(out, u)
	local level = math.clamp(look.level, 1, #Rules.LEVELS)
	local reach = CrewRow.reach(level)
	frame(k, look, reach)
	markings(k, look, reach, Rules.LEVELS[level].cars)
	crewWall(k, look)
	photoWall(k, look)
	if level >= 2 then
		workshop(k, look, if level >= 3 then 104 else reach)
	end
	if level >= 3 then
		trophyHall(k, look)
		lounge(k, look)
	else
		local up = Rules.LEVELS[level + 1]
		boards(k, reach, { name = up.name, commas = commas(up.cost) }, if level == 2 then -22 else 0)
	end
	if level >= 4 then
		stairs(k, RS.x1, (RS.z0 + RS.z1) / 2, RS.x0 + 3, (RS.z0 + RS.z1) / 2, LOFT.y, EAVE + 0.4, 6)
		rooftop(k, look)
	else
		k:span("Hatch", RS.x0, RS.x1, EAVE - 0.6, RS.z0, RS.z1, 1, "#3c4148", "Slate", true)
	end
	return out
end

-- One warehouse by itself, its walls and its rooms, at x across and z in: for a picture of it.
function CrewRow.room(look: Look): { Piece }
	local u: Unit = { n = 2, a = 0, l = 0, turn = 0, brick = "#8a3f2d", trim = "#d3c3b4" }
	local out: { Piece } = {}
	building(out, u)
	for _, p in CrewRow.inside(u, look) do
		table.insert(out, p)
	end
	return out
end

-- A notice hung on a shutter that stays down: one line, or two (the second smaller).
function CrewRow.notice(u: Unit, line: string, under: string?, board: string?): { Piece }
	local out: { Piece } = {}
	local k = kitFor(out, u)
	local c = board or "#ffc42e"
	k:box("NoticeBack", 0, G + 4.6, 0.55, 18.6, if under then 5.4 else 3.9, 0.2, DARK, "Metal")
	words(k, "Notice", 0, if under then G + 9.6 else G + 8.1, 0.4, 17.8, if under then 2.7 else 3.1, c, line, { tc = INK, pad = 0.1 })
	if under then
		words(k, "NoticeUnder", 0, G + 6.9, 0.4, 17.8, 1.9, c, under, { tc = INK, pad = 0.08 })
	end
	return out
end

-- Where people can sit down at each level: { x, y (the top of the seat), z, turn } (facing -z at 0, as
-- the furniture does).
function CrewRow.seats(level: number): { { x: number, y: number, z: number, turn: number } }
	local out = {}
	local function at(x: number, y: number, z: number, turn: number)
		table.insert(out, { x = x, y = y, z = z, turn = turn })
	end
	-- A sofa's two cushions; a stool.
	local function sofa(x: number, y: number, z: number, turn: number)
		local c, s = math.cos(turn), math.sin(turn)
		for _, e in { -1.8, 1.8 } do
			at(x + e * c - 0.4 * s, y + 2.1, z - e * s - 0.4 * c, turn)
		end
	end
	if level >= 2 then
		local P = CrewRow.TABLE
		for _, e in { { -3.6, -4.8 }, { 3.6, -4.8 }, { -3.6, 4.8 }, { 3.6, 4.8 } } do
			at(P.x + e[1], G + 2.9, P.z + e[2], if e[2] > 0 then 0 else math.pi)
		end
	end
	if level >= 3 then
		local y, z0 = LOFT.y, LOFT.z
		for i = -1, 1 do
			at(6 + i * 3, y + 3.85, BACK - 7.4, math.pi)
		end
		sofa(-9, y, z0 + 13.6, 0)
		sofa(-9, y, z0 + 3.9, math.pi)
	end
	if level >= 4 then
		local f = EAVE + 1
		for i = -1, 1 do
			at(-25, f + 3.85, 48 + i * 3, HALF_PI)
		end
		sofa(-18, f, 33, 0)
		sofa(-18, f, 15, math.pi)
		sofa(-27, f, 24, -HALF_PI)
		-- The hot tub's benches, facing in.
		for i = 0, 3 do
			local t = i * HALF_PI
			at(26 + math.sin(t) * 3.1, f + 2.3, 20 + math.cos(t) * 3.1, t)
		end
	end
	return out
end

-- An empty warehouse: the hatch on its roof and its shutter down.
function CrewRow.empty(u: Unit): { Piece }
	local out = CrewRow.shutter(u, 0)
	kitFor(out, u):span("Hatch", RS.x0, RS.x1, EAVE - 0.6, RS.z0, RS.z1, 1, "#3c4148", "Slate", true)
	return out
end

return CrewRow
