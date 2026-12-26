--!strict
-- The Temple of the Sun: Mango Key's secret (step 5 of the island plan, Kegan's approved chain).
--
--   1. Old Kimo fishing off Port Sol's pier mumbles about a temple sealed inside Mount Ember, and the
--      smugglers who knew the way in. (Walking up to him starts the secret Side Quest "temple".)
--   2. Behind Emerald Falls (E at the pool's back) is the smugglers' cave: their torn map, and the
--      carving that gives the masks' order (the sun's day: it wakes, climbs, sinks and sleeps).
--   3. Four stone masks: the Dusk Mask up the jungle ruins, the Moon Mask in Old Margaret's flooded
--      stern, the Noon Mask on Lighthouse Point's gallery (E at its door climbs up), the Dawn Mask on
--      top of the first sea stack (stepping stones out from the beach, then ledges up its side).
--   4. The Sun Altar on the crater rim beside the viewing platform: set the masks in the carving's
--      order (a wrong one and every mask set so far drops back out). The Sun Door below it, in the
--      crater's slope, opens.
--   5. Through the door: the Ember Shaft, a lava parkour climb down inside the volcano (checkpoints,
--      stones that crumble under you, a soft fade back to the checkpoint for any fall or any touch of
--      the lava, never a death), to the Sun Vault at the bottom: the prize car on its plinth, and
--      the chest that finishes the quest (shared/SideQuests "temple" pays it, once).
--
-- The cave, the shaft and the vault are built inside the island's hollow ground (the island's
-- Terrain is a crust about 12 studs thick: server/Island), reached by stepping through (a soft
-- flash, as the cove's grotto). Everything here is plain arithmetic and piece lists (no Roblox
-- calls), so the tests and the preview tools use it as the game does: client/Farmland draws the
-- still pieces (Temple.spots), client/IslandTemple the ones that change (masks, the seal, the
-- crumbling stones) and the prompts; server/IslandTemple keeps each player's masks.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Spots = shared("IslandSpots")
local Jungle = shared("IslandJungle")
local Town = shared("IslandTown")

local Temple = {}

type Piece = { [string]: any }
type Out = { Piece }
type P3 = { x: number, y: number, z: number, face: number? }

local HALF_PI = math.pi / 2
local SINK = 0.6
local hash = Kit.hash
local box = Kit.box

Temple.QUEST = "temple"
Temple.TITLE = "Keeper of the Sun"
-- How close (studs, in 3D from the character's middle) counts as at a mask, the altar or the door.
Temple.REACH = 8

-- ---- The masks -----------------------------------------------------------------------------------

-- Each mask's face: the sun at a time of day (the carving's four glyphs). ids are saved: never rename.
Temple.MASKS = {
	dawn = { name = "Dawn Mask", icon = "🌅", where = "the first sea stack", colour = "#ffb36b" },
	noon = { name = "Noon Mask", icon = "☀️", where = "the top of Lighthouse Point", colour = "#ffd84a" },
	dusk = { name = "Dusk Mask", icon = "🌇", where = "the jungle ruins", colour = "#ff7a4a" },
	moon = { name = "Moon Mask", icon = "🌙", where = "Old Margaret's wreck", colour = "#9fb6ff" },
}
-- The order they go on the altar: the sun's day, as the cave's carving says.
Temple.ORDER = { "dawn", "noon", "dusk", "moon" }
Temple.IDS = { "dawn", "noon", "dusk", "moon" }
Temple.CARVING = "THE SUN WAKES, CLIMBS, SINKS AND SLEEPS"

-- The saved keys (server/SideQuests keeps "name.part" keys, each above 0 a flag of its own name):
-- one per mask, "temple.masks" once all four are held (the altar's step needs it), "temple.open"
-- once the altar's done (the Sun Door's step needs it).
function Temple.key(id: string): string
	return `temple.{id}`
end
Temple.MASKS_KEY = "temple.masks"
Temple.OPEN_KEY = "temple.open"

-- ---- Where things are ----------------------------------------------------------------------------

local function frameWorld(F: any, u: number, v: number): (number, number)
	return Spots.toWorld(F, u, v)
end

-- Old Kimo: on the pier's west rail, halfway out, facing out over the water (-u).
do
	local x, z = Town.pierWorld(-9.4, 150)
	local ox, oz = Town.pierWorld(-20, 150)
	Temple.KIMO = { x = x, y = Town.FLOOR, z = z, yaw = math.atan2(ox - x, oz - z) }
end

-- Emerald Falls: the step-through spot at the pool's back, beside the falling water, and where you
-- come back out (on the bank, facing the pool).
do
	local F = Island.FALLS
	local px, pz = Island.fallsWorld(7, -40)
	Temple.FALLS_PROMPT = { x = px, y = F.land + 3, z = pz }
	local ox, oz = Island.fallsWorld(16, -30)
	local lx, lz = Island.fallsWorld(0, -18)
	Temple.FALLS_OUT = { x = ox, y = Island.sample(ox, oz).h + 3, z = oz, yaw = math.atan2(lx - ox, lz - oz) }
end

-- The smugglers' cave: inside the hill behind the falls. Its frame: origin the cave's middle on its
-- floor, +v toward the falls (its mouth), +u across. FLOOR its floor's top.
do
	local x, z = Island.fallsWorld(0, -66)
	local F = Island.FALLS
	-- (+v = the falls' +b: the frame's yaw turns local +z onto (ox, oz).)
	Temple.CAVE = { x = x, z = z, y = F.land + 1, yaw = math.atan2(F.ox, F.oz), half = 11, len = 17, high = 13 }
end
local function caveWorld(u: number, v: number): (number, number)
	local C = Temple.CAVE
	local c, s = math.cos(C.yaw), math.sin(C.yaw)
	return C.x + u * c + v * s, C.z - u * s + v * c
end
Temple.caveWorld = caveWorld
do
	local C = Temple.CAVE
	local ax, az = caveWorld(0, 11)
	local lx, lz = caveWorld(0, 0)
	Temple.CAVE_ARRIVE = { x = ax, y = C.y + 3, z = az, yaw = math.atan2(lx - ax, lz - az) }
	local ex, ez = caveWorld(0, 14.5)
	Temple.CAVE_EXIT = { x = ex, y = C.y + 3, z = ez }
	local mx, mz = caveWorld(-5.5, -5)
	Temple.MAP = { x = mx, y = C.y + 3.2, z = mz }
end

-- Inside the cave? (Its box, a little wider.)
function Temple.inCave(x: number, y: number, z: number): boolean
	local C = Temple.CAVE
	if y < C.y - 4 or y > C.y + C.high + 4 then
		return false
	end
	local dx, dz = x - C.x, z - C.z
	local c, s = math.cos(C.yaw), math.sin(C.yaw)
	local u, v = dx * c - dz * s, dx * s + dz * c
	return math.abs(u) <= C.half + 3 and math.abs(v) <= C.len + 3
end

-- Lighthouse Point: E at the light's door climbs to its gallery (and back down).
local LIGHT_U, LIGHT_V, LIGHT_T = 6, 180, 14 -- (shared/IslandSpots' light and headland top)
local GALLERY = LIGHT_T + 4 + 70 + 0.8 -- the gallery floor's top (10 bands of 7 over the base)
do
	local F = Spots.frame("lighthousepoint")
	local dx, dz = frameWorld(F, LIGHT_U, LIGHT_V - 9.2)
	local lx, lz = frameWorld(F, LIGHT_U, LIGHT_V)
	Temple.LIGHT_DOOR = { x = dx, y = LIGHT_T + 3, z = dz }
	local fx, fz = frameWorld(F, LIGHT_U, LIGHT_V - 11)
	Temple.LIGHT_FOOT = { x = fx, y = LIGHT_T + 3, z = fz, yaw = math.atan2(fx - lx, fz - lz) }
	local tx, tz = frameWorld(F, LIGHT_U, LIGHT_V - 5.2)
	Temple.LIGHT_TOP = { x = tx, y = GALLERY + 3, z = tz, yaw = math.atan2(tx - lx, tz - lz) }
	Temple.LIGHT_DOWN = { x = tx, y = GALLERY + 3, z = tz }
end

-- Old Margaret's wreck is a long swim out: a rowboat on the beach straight in from her (E rows out
-- to her deck), and one tied up alongside her (E rows back). The reef's frame: u along the shore,
-- v out to sea; her middle at (30, 330), the waterline about v 155.
do
	local F = Island.REEF_FRAME
	local W = Island.REEF.wreck
	local function at(u: number, v: number): (number, number)
		return Island.frameWorld(F, u, v)
	end
	local sx, sz = at(W.u, W.v)
	local bx, bz = at(W.u, 146)
	local seaYaw = math.atan2(sx - bx, sz - bz)
	local g = Island.sample(bx, bz).h
	Temple.ROW_BEACH = { x = bx, y = g + 0.1, z = bz, yaw = seaYaw }
	local ax, az = at(W.u, 140)
	Temple.ROW_SHORE = { x = ax, y = Island.sample(ax, az).h + 3, z = az, yaw = seaYaw }
	local mx, mz = at(W.u, W.v - 11)
	Temple.ROW_MOORED = { x = mx, y = 0, z = mz, yaw = seaYaw + 0.25 }
	local px, pz = at(W.u, W.v - 6.5)
	Temple.ROW_BACK = { x = px, y = 1.5, z = pz }
	local dx, dz = at(W.u, W.v - 3)
	Temple.ROW_ARRIVE = { x = dx, y = 2.6, z = dz, yaw = seaYaw }
end

-- The sea stack: the first (nearest the beach) of the Sea Stacks' five.
local STACK_U, STACK_V, STACK_TOP = -52, 215, 34.0
Temple.STACK = (function(): P3
	local x, z = frameWorld(Spots.frame("seastacks"), STACK_U, STACK_V)
	return { x = x, y = STACK_TOP, z = z }
end)()

-- The crater: the car park's frame (shared/Island.EMBER_PARK: u across, + toward the crater).
local function parkWorld(u: number, v: number): (number, number)
	local P = Island.EMBER_PARK
	local c, s = math.cos(P.yaw), math.sin(P.yaw)
	return P.x + u * c + v * s, P.z - u * s + v * c
end
local TERRACE = 214.2 -- the rim's flat cut beside the viewing platform
do
	local V = Island.VOLCANO
	local ax, az = parkWorld(31, -27)
	-- The altar faces the car park, the crater behind it.
	Temple.ALTAR = { x = ax, y = TERRACE, z = az, yaw = math.atan2(ax - V.x, az - V.z) }
	-- The Sun Door: in the crater's slope toward the altar, facing it (shared/Island.TEMPLE_DOOR,
	-- whose stairway the ground cuts). Its floor level with the slope's at its door (the cut's).
	local TD = Island.TEMPLE_DOOR
	local dx, dz = TD.dx, TD.dz
	local sx, sz = V.x + dx * TD.r, V.z + dz * TD.r
	local fx, fz = V.x + dx * TD.front, V.z + dz * TD.front
	Temple.DOOR = { x = sx, y = Island.sample(fx, fz).h + 0.1, z = sz, yaw = math.atan2(dx, dz), dx = dx, dz = dz }
	local px, pz = V.x + dx * 55.5, V.z + dz * 55.5
	Temple.DOOR_PROMPT = { x = px, y = Island.sample(px, pz).h + 3, z = pz }
	-- Back out of the vault: on the terrace in front of the altar, facing it.
	local ox, oz = ax + dx * 9, az + dz * 9
	Temple.RIM_OUT = { x = ox, y = TERRACE + 3, z = oz, yaw = math.atan2(-dx, -dz) }
end

-- ---- The masks' spots ----------------------------------------------------------------------------

-- Where each mask sits (the middle of its face; the stone it stands on just under it).
Temple.SPOTS = {} :: { [string]: P3 }
do
	-- Dusk: up the ruins' steps, on a little altar stone at the back of the top tier.
	local R = Jungle.RUINS
	local c, s = math.cos(R.yaw), math.sin(R.yaw)
	local u, v = 0, -11
	Temple.SPOTS.dusk = { x = R.x + u * c + v * s, y = 20.3 + 1.6 + 1.2, z = R.z - u * s + v * c }
	-- Moon: in Old Margaret's flooded stern, on her deck under the water.
	local mx, mz = Island.frameWorld(Island.REEF_FRAME, 30 - 6, 330)
	Temple.SPOTS.moon = { x = mx, y = -1.2 + 1.2, z = mz }
	-- Noon: on the lighthouse's gallery, on its sea side.
	local F = Spots.frame("lighthousepoint")
	local nx, nz = frameWorld(F, LIGHT_U, LIGHT_V + 4.7)
	-- (It sways facing the sea instead of turning, so its rays keep clear of the railing.)
	local lx, lz = frameWorld(F, LIGHT_U, LIGHT_V)
	Temple.SPOTS.noon = { x = nx, y = GALLERY + 1.2 + 0.5, z = nz, face = math.atan2(nx - lx, nz - lz) }
	-- Dawn: on the sea stack's grassy top, clear of its palms.
	local Fs = Spots.frame("seastacks")
	local dx, dz = frameWorld(Fs, STACK_U + 2.5, STACK_V - 3.5)
	Temple.SPOTS.dawn = { x = dx, y = STACK_TOP + 1.2 + 0.6, z = dz }
end

-- The stepping stones out to the stack and the ledges up its side: { x, y (top), z, w, d, yaw }.
-- Each a hop a player can make on foot (rise <= 4.5, gap edge to edge <= 6: tests/island checks).
Temple.STONES = {} :: { { x: number, y: number, z: number, w: number, d: number, yaw: number, ledge: boolean? } }
do
	local Fs = Spots.frame("seastacks")
	for i, sv in { 162, 170, 178, 186, 194 } do
		local su = STACK_U + (if i % 2 == 0 then 2.4 else -2.2)
		local x, z = frameWorld(Fs, su, sv)
		table.insert(Temple.STONES, { x = x, y = 1.6 + i * 0.25, z = z, w = 5.2, d = 4.6, yaw = hash(i, 811) * math.pi })
	end
	-- Ledges round the stack, from its foot on the beach side up to its top: a turn and a bit.
	local cx, cz = Temple.STACK.x, Temple.STACK.z
	local tx, tz = frameWorld(Fs, STACK_U, STACK_V - 30)
	local a0 = math.atan2(tx - cx, tz - cz) -- (toward the beach)
	local N = 10
	local LEDGE_R = { 10.25, 14.75, 10.25, 12.5, 10.75, 8.5, 9.75, 6.75, 6.75, 7.5 }
	for k = 1, N do
		local h = 2 + k * (STACK_TOP - 2) / (N + 0.4)
		-- (The rock pile's face at each ledge's height and angle, shared/IslandSpots' seastacks, each
		-- ledge's inner edge a stud into it: measured, tests/temple checks they stand clear.)
		local r = LEDGE_R[k] + 1
		local a = a0 + 0.15 + (k - 1) * 0.62
		table.insert(Temple.STONES, { x = cx + math.sin(a) * r, y = h, z = cz + math.cos(a) * r, w = 5.6, d = 4.2, yaw = a, ledge = true })
	end
end

-- ---- The Ember Shaft and the Sun Vault (inside the volcano) --------------------------------------

Temple.SHAFT = { x = Island.VOLCANO.x, z = Island.VOLCANO.z, r = 36, top = 160, lava = 40 }
local SH = Temple.SHAFT
local HOP_R = 30 -- the ledges' middles out from the shaft's axis

export type Hop = { x: number, y: number, z: number, w: number, d: number, yaw: number, kind: string, round: boolean? }

-- The course down: ledges jutting from the shaft's wall in a spiral, each a little lower than the
-- last. kind: "start" (the landing under the door), "hop", "crumble" (shakes, falls, comes back),
-- "check" (a checkpoint: its sun glyph lights), "finish" (the ledge by the vault's gate).
Temple.COURSE = {} :: { Hop }
do
	local start = math.atan2(Temple.DOOR.dx, Temple.DOOR.dz)
	local n = 30
	local y0, y1 = SH.top - 4, SH.lava + 9
	for i = 0, n do
		local a = start + i * 0.33
		local y = y0 + (y1 - y0) * i / n
		local kind = if i == 0 then "start" elseif i == n then "finish" elseif i == 10 or i == 20 then "check" elseif i % 3 == 2 then "crumble" else "hop"
		local wide = if kind == "start" or kind == "finish" then 9 elseif kind == "check" then 8 else 6.2 - 1.2 * i / n
		table.insert(Temple.COURSE, {
			x = SH.x + math.sin(a) * HOP_R,
			y = y,
			z = SH.z + math.cos(a) * HOP_R,
			w = wide,
			d = if kind == "start" or kind == "finish" or kind == "check" then 10 else 7,
			yaw = a,
			kind = kind,
		})
	end
end
-- Where you start (on the landing, facing along the course) and each checkpoint's spot.
function Temple.backTo(check: number?): { x: number, y: number, z: number, yaw: number }
	local i = check or 1
	local h = Temple.COURSE[i]
	local nxt = Temple.COURSE[math.min(i + 1, #Temple.COURSE)]
	return { x = h.x, y = h.y + 3, z = h.z, yaw = math.atan2(nxt.x - h.x, nxt.z - h.z) }
end

-- The vault: a chamber off the shaft's foot, past the finish ledge. Its frame: origin its middle on
-- its floor, +v away from the shaft (its back wall), +u across.
do
	local f = Temple.COURSE[#Temple.COURSE]
	local a = f.yaw + 0.42
	local dx, dz = math.sin(a), math.cos(a)
	local r = SH.r + 17
	Temple.VAULT = { x = SH.x + dx * r, z = SH.z + dz * r, y = f.y, yaw = math.atan2(dx, dz), half = 13, len = 15, high = 18, a = a }
end
local function vaultWorld(u: number, v: number): (number, number)
	local W = Temple.VAULT
	local c, s = math.cos(W.yaw), math.sin(W.yaw)
	return W.x + u * c + v * s, W.z - u * s + v * c
end
Temple.vaultWorld = vaultWorld
do
	local W = Temple.VAULT
	local cx, cz = vaultWorld(0, 9.5)
	Temple.CHEST = { x = cx, y = W.y + 1.6, z = cz }
	local px, pz = vaultWorld(0, 0)
	local fx, fz = vaultWorld(0, -10)
	Temple.CAR = { x = px, y = W.y + 2.6, z = pz, yaw = math.atan2(fx - px, fz - pz) + 0.6 }
	local ex, ez = vaultWorld(-8, -12)
	Temple.VAULT_EXIT = { x = ex, y = W.y + 3, z = ez }
end

-- Inside the shaft (or the vault)?
function Temple.inShaft(x: number, y: number, z: number): boolean
	if y < SH.lava - 12 or y > SH.top + 14 then
		return false
	end
	local dx, dz = x - SH.x, z - SH.z
	return dx * dx + dz * dz <= (SH.r + 4) ^ 2
end
function Temple.inVault(x: number, y: number, z: number): boolean
	local W = Temple.VAULT
	if y < W.y - 4 or y > W.y + W.high + 4 then
		return false
	end
	local dx, dz = x - W.x, z - W.z
	local c, s = math.cos(W.yaw), math.sin(W.yaw)
	local u, v = dx * c - dz * s, dx * s + dz * c
	-- (Its gate passage too, back to the shaft.)
	return math.abs(u) <= W.half + 3 and v >= -W.len - 12 and v <= W.len + 3
end
-- Anywhere inside the mountain (the cave, the shaft, the vault).
function Temple.inside(x: number, y: number, z: number): boolean
	return Temple.inCave(x, y, z) or Temple.inShaft(x, y, z) or Temple.inVault(x, y, z)
end
-- Down in the lava (or fallen past it)?
function Temple.inLava(x: number, y: number, z: number): boolean
	return Temple.inShaft(x, y, z) and y < SH.lava + 3.2
end

-- Near enough to build (client/IslandTemple: its prompts and masks).
function Temple.near(x: number, z: number, r: number?): boolean
	local R = r or 400
	for _, p in { Temple.KIMO, Temple.FALLS_PROMPT, Temple.LIGHT_DOOR, Temple.STACK, Temple.ALTAR, Temple.SPOTS.dusk, Temple.SPOTS.moon, Temple.ROW_BEACH } do
		if (x - p.x) ^ 2 + (z - p.z) ^ 2 < R * R then
			return true
		end
	end
	return false
end

-- ---- Each player's masks -------------------------------------------------------------------------

export type State = { have: { [string]: boolean }, set: { string }, open: boolean }

function Temple.fresh(): State
	return { have = {}, set = {}, open = false }
end

local function close(p: P3, x: number, y: number, z: number, r: number): boolean
	local dx, dy, dz = p.x - x, p.y - y, p.z - z
	return dx * dx + dy * dy * 0.5 + dz * dz <= r * r
end
Temple.close = close

function Temple.count(s: State): number
	local n = 0
	for _, id in Temple.IDS do
		if s.have[id] then
			n += 1
		end
	end
	return n
end

-- Taking mask id with the character's middle at (x, y, z): "took", or why not ("have", "far",
-- "none").
function Temple.take(s: State, id: string, x: number, y: number, z: number): string
	local spot = Temple.SPOTS[id]
	if not spot or not Temple.MASKS[id] then
		return "none"
	end
	if s.have[id] then
		return "have"
	end
	if not close(spot, x, y, z, Temple.REACH + 3) then
		return "far"
	end
	s.have[id] = true
	return "took"
end

-- Setting mask id on the altar from (x, y, z): "set" (right, more to go), "open" (the fourth, in
-- order: the Sun Door opens), "wrong" (out of turn: every mask set drops back out), or why not
-- ("far", "none": not held, "have": on the altar already, "done": open already).
function Temple.place(s: State, id: string, x: number, y: number, z: number): string
	if s.open then
		return "done"
	end
	if not close(Temple.ALTAR, x, y, z, Temple.REACH + 6) then
		return "far"
	end
	if not s.have[id] then
		return "none"
	end
	if table.find(s.set, id) then
		return "have"
	end
	if Temple.ORDER[#s.set + 1] ~= id then
		table.clear(s.set)
		return "wrong"
	end
	table.insert(s.set, id)
	if #s.set >= #Temple.ORDER then
		s.open = true
		return "open"
	end
	return "set"
end

function Temple.encode(s: State): string
	local have = {}
	for _, id in Temple.IDS do
		if s.have[id] then
			table.insert(have, id)
		end
	end
	return `have={table.concat(have, ",")};set={table.concat(s.set, ",")};open={if s.open then 1 else 0}`
end

function Temple.decode(text: string?): State
	local s = Temple.fresh()
	local t = text or ""
	for id in string.gmatch(string.match(t, "have=([%w,]*)") or "", "%w+") do
		if Temple.MASKS[id] then
			s.have[id] = true
		end
	end
	for id in string.gmatch(string.match(t, "set=([%w,]*)") or "", "%w+") do
		if s.have[id] and not table.find(s.set, id) then
			table.insert(s.set, id)
		end
	end
	s.open = string.match(t, "open=1") ~= nil
	return s
end

-- From the player's saved quest state (server/SideQuests: "temple.<id>" keys).
function Temple.fromState(st: { [string]: number }?): State
	local s = Temple.fresh()
	for _, id in Temple.IDS do
		if st and (st[Temple.key(id)] or 0) > 0 then
			s.have[id] = true
		end
	end
	s.open = st ~= nil and (st[Temple.OPEN_KEY] or 0) > 0
	return s
end

-- ---- The pieces ----------------------------------------------------------------------------------

local STONE = { "#8f8576", "#7d7466", "#a39885", "#6e665a" }
local MOSS = "#4f7a35"
local GOLD = "#e0a92a"
local GOLD_D = "#b07e14"
local BASALT = { "#4f4540", "#5c514a", "#463d38", "#675a50" } -- (warm, light enough to read by the lava's glow)
local LAVA = "#ff5a1f"
local LAVA_HOT = "#ffb03a"

-- A spot with world-aligned pieces round (x, z): u = world x - x, v = world z - z.
local function spotAt(x: number, z: number, kind: string, make: () -> Out): { [string]: any }
	return { x = x, y = SINK, z = z, yaw = 0, kind = kind, make = make }
end

-- A box placed at world (x, y, z) within a spot round (ox, oz).
local function wbox(out: Out, ox: number, oz: number, n: string, s: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
	return box(out, n, s, x - ox, y, z - oz, w, h, d, c, m, extra)
end

-- A stone mask (its face toward +z of yaw): an oval slab, brow, eyes, nose, mouth, and a crown of
-- rays (the dawn's half, the noon's whole, the dusk's sinking, the moon's crescent). Pieces round
-- (0, 0, 0) for the client to place; tag "mask:<id>".
function Temple.maskPieces(id: string): Out
	local out: Out = {}
	local M = Temple.MASKS[id]
	local face = if id == "moon" then "#8f97a8" else "#b89a6a"
	local dark = if id == "moon" then "#5d6578" else "#7c6238"
	local glow = M.colour
	box(out, "MaskFace", "Egg", 0, 0, 0, 2.2, 2.8, 0.7, face, "Slate")
	box(out, "MaskBrow", "Block", 0, 0.55, 0.3, 1.9, 0.32, 0.3, dark, "Slate")
	for _, e in { -1, 1 } do
		box(out, "MaskEye", "Ball", e * 0.48, 0.2, 0.33, 0.42, 0.42, 0.42, glow, "Neon")
		box(out, "MaskCheek", "Block", e * 0.62, -0.35, 0.3, 0.42, 0.18, 0.18, dark, "Slate", { rz = e * 0.35 })
	end
	box(out, "MaskNose", "Wedge", 0, -0.12, 0.38, 0.36, 0.6, 0.3, dark, "Slate")
	box(out, "MaskMouth", "Block", 0, -0.75, 0.33, 0.9, 0.18, 0.2, dark, "Slate")
	-- The crown of rays round its top.
	local rays: { number } = {}
	if id == "dawn" then
		rays = { -0.9, -0.45, 0, 0.45, 0.9 }
	elseif id == "noon" then
		rays = { -2.4, -1.8, -1.2, -0.6, 0, 0.6, 1.2, 1.8, 2.4 }
	elseif id == "dusk" then
		rays = { 1.0, 1.5, 2.0, 2.5 }
	end
	for _, a in rays do
		local p = box(out, "MaskRay", "Wedge", math.sin(a) * 1.5, 0.2 + math.cos(a) * 1.7, -0.05, 0.36, 0.7, 0.3, GOLD, "Metal")
		p.rz = -a
	end
	if id == "moon" then
		-- A crescent over the brow.
		for k = -3, 3 do
			local a = k * 0.32
			box(out, "MaskCrescent", "Block", math.sin(a) * 1.35, 0.45 + math.cos(a) * 1.35, -0.05, 0.5, 0.26, 0.28, "#dfe6ff", "Neon", { rz = -a })
		end
	end
	return out
end

-- A mask's stand at its spot: a little stone plinth with a gold rim (the mask floats over it,
-- turning: client/IslandTemple).
local function plinth(out: Out, ox: number, oz: number, p: P3, low: number)
	local foot = p.y - 1.2 - low
	wbox(out, ox, oz, "MaskPlinth", "Block", p.x, foot + low / 2, p.z, 1.8, low, 1.8, STONE[2], "Slate", { lod = "near", solid = true })
	wbox(out, ox, oz, "MaskPlinthTop", "Block", p.x, foot + low + 0.1, p.z, 2.2, 0.2, 2.2, GOLD_D, "Metal", { lod = "near" })
end

-- Old Kimo's corner of the pier: an upturned crate for a seat, a bucket of bait, a tackle box, a
-- lantern on a post and his coiled net.
local function kimoPieces(): Out
	local out: Out = {}
	local K = Temple.KIMO
	local ox, oz = K.x, K.z
	local c, s = math.cos(K.yaw), math.sin(K.yaw)
	local function at(u: number, v: number): (number, number)
		return K.x + u * c + v * s, K.z - u * s + v * c
	end
	local y = K.y
	local bx, bz = at(0, -2.2)
	wbox(out, ox, oz, "KimoCrate", "Block", bx, y + 0.9, bz, 2.2, 1.8, 2.2, "#8a6a45", "WoodPlanks", { lod = "near", ry = K.yaw })
	local tx, tz = at(2.4, -1.6)
	wbox(out, ox, oz, "KimoTackle", "Block", tx, y + 0.45, tz, 1.4, 0.9, 0.8, "#2e7d32", "Metal", { lod = "near", ry = K.yaw + 0.3 })
	wbox(out, ox, oz, "KimoTackleLid", "Block", tx, y + 0.95, tz, 1.45, 0.12, 0.85, "#1b5e20", "Metal", { lod = "fine", ry = K.yaw + 0.3 })
	local ux, uz = at(-2.2, -1.2)
	wbox(out, ox, oz, "KimoBucket", "Cylinder", ux, y + 0.6, uz, 1.2, 1.1, 1.1, "#9e9e9e", "Metal", { lod = "near", rz = HALF_PI })
	wbox(out, ox, oz, "KimoBait", "Cylinder", ux, y + 1.1, uz, 0.1, 0.95, 0.95, "#5d4037", "Sand", { lod = "fine", rz = HALF_PI })
	local nx, nz = at(-1.4, -3.6)
	wbox(out, ox, oz, "KimoNet", "Cylinder", nx, y + 0.25, nz, 0.5, 2.4, 2.4, "#c9b98f", "Fabric", { lod = "near", rz = HALF_PI })
	wbox(out, ox, oz, "KimoNetFloat", "Ball", nx + 0.9, y + 0.6, nz, 0.5, 0.5, 0.5, "#ff7043", "SmoothPlastic", { lod = "fine" })
	local lx, lz = at(3.4, -0.6)
	Kit.post(out, "KimoLanternPost", lx - ox, y, lz - oz, 4.2, 0.25, "#3e2a1a", "Wood", { lod = "near" })
	box(out, "KimoLantern", "Block", lx - ox, y + 4.5, lz - oz, 0.7, 0.9, 0.7, "#ffcf6e", "Neon", { lod = "near", lamp = "#ffcf6e" })
	box(out, "KimoLanternCap", "Block", lx - ox, y + 5.05, lz - oz, 0.9, 0.2, 0.9, "#2b2f33", "Metal", { lod = "fine" })
	return out
end

-- The cave mouth on the falls' back wall: a dark arch behind the falling water, rough rocks round it.
local function mouthPieces(): Out
	local out: Out = {}
	local F = Island.FALLS
	local ox, oz = Island.fallsWorld(4, -42)
	local yaw = math.atan2(F.ox, F.oz)
	local function at(a: number, b: number): (number, number)
		return Island.fallsWorld(a, b)
	end
	local floor = F.land
	local mx, mz = at(4, -42.4)
	wbox(out, ox, oz, "CaveMouth", "Block", mx, floor + 5, mz, 7, 10, 0.6, "#0b0a09", "Slate", { lod = "both", ry = yaw })
	for k = 0, 8 do
		local a = -HALF_PI + k / 8 * math.pi
		local r = 5.2
		local rx, rz = at(4 + math.sin(a) * r, -42)
		local ry = floor + 1 + math.cos(a) * 6 + 4
		local w = 2.6 + 1.4 * hash(k, 61)
		wbox(out, ox, oz, "MouthRock", "Block", rx, ry, rz, w, w * 0.9, 2.4, STONE[k % #STONE + 1], "Slate", { lod = "near", ry = yaw + hash(k, 62) - 0.5, rz = hash(k, 63) - 0.5 })
	end
	-- Moss and a few ferns over the arch, and wet stones at its foot.
	for k = 0, 3 do
		local fx, fz = at(1 + k * 2, -41.6)
		wbox(out, ox, oz, "MouthMoss", "Block", fx, floor + 10.6 + hash(k, 64) * 0.8, fz, 2.2, 0.5, 1.4, MOSS, "Grass", { lod = "fine", ry = yaw })
	end
	for k = 0, 2 do
		local sx, sz = at(2 + k * 2.4, -40.6)
		wbox(out, ox, oz, "MouthStep", "Block", sx, floor + 0.4, sz, 2.2, 0.8, 1.8, STONE[k + 1], "Slate", { lod = "near", solid = true, ry = yaw + hash(k, 65) * 0.6 })
	end
	return out
end

-- The smugglers' cave. All in its own frame (caveWorld).
local function cavePieces(): Out
	local out: Out = {}
	local C = Temple.CAVE
	local ox, oz = C.x, C.z
	local yaw = C.yaw
	local y0 = C.y
	local H = C.high
	local function cb(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		local x, z = caveWorld(u, v)
		local p = wbox(out, ox, oz, n, s, x, y, z, w, h, d, c, m, extra)
		p.ry = yaw + (p.ry or 0)
		p.lod = p.lod or "near"
		return p
	end
	-- Floor, walls and roof: rough rock, overlapping blocks of different depths so the faces aren't flat.
	cb("CaveFloor", "Block", 0, y0 - 1, 0, C.half * 2 + 6, 2, C.len * 2 + 6, "#4a4038", "Slate", { solid = true })
	for k = 0, 11 do
		local v = -C.len + (k + 0.5) * (C.len * 2 / 12)
		for _, sd in { -1, 1 } do
			local inset = hash(k * 2 + (sd + 1) / 2, 70) * 1.6
			cb("CaveWall", "Block", sd * (C.half + 1.5 - inset), y0 + H / 2, v, 3, H + 2, C.len * 2 / 12 + 1.2, STONE[(k + sd + 2) % #STONE + 1], "Slate", { solid = true, rz = sd * (hash(k, 71) - 0.5) * 0.12 })
			-- (Lumps low down along each wall.)
			cb("CaveLump", "Block", sd * (C.half - 0.4 - inset), y0 + 1 + hash(k, 72) * 1.5, v, 2 + hash(k, 73) * 1.5, 2 + hash(k, 74) * 2, 3 + hash(k, 75) * 2, STONE[(k + 1) % #STONE + 1], "Slate", { solid = true, ry = hash(k, 76) - 0.5 })
		end
		cb("CaveRoof", "Block", 0, y0 + H + 0.8 - hash(k, 77) * 1.4, v, C.half * 2 + 6.4, 2.4, C.len * 2 / 12 + 1.7 + (k % 2) * 0.3, STONE[(k + 3) % #STONE + 1], "Slate", { solid = true, rx = (hash(k, 78) - 0.5) * 0.08 })
		-- Stalactites.
		for j = 0, 1 do
			local u = (hash(k * 3 + j, 79) - 0.5) * C.half * 1.6
			local len = 1.2 + hash(k * 3 + j, 80) * 2
			local p = cb("Stalactite", "Wedge", u, y0 + H - len / 2 - 0.2, v, 0.8, len, 0.8, STONE[4], "Slate")
			p.rx = math.pi
		end
	end
	-- The back wall (the carving's) and the mouth end with the passage out (water-light beyond).
	cb("CaveBack", "Block", 0, y0 + H / 2, -C.len - 1, C.half * 2 + 4, H + 2, 3, STONE[1], "Slate", { solid = true })
	for _, sd in { -1, 1 } do
		cb("CaveFront", "Block", sd * (C.half / 2 + 2.6), y0 + H / 2, C.len + 1, C.half - 2, H + 2, 3, STONE[2], "Slate", { solid = true })
	end
	cb("CaveFrontTop", "Block", 0, y0 + H - 2, C.len + 1, 8, 6, 3, STONE[3], "Slate", { solid = true })
	-- The water's light through the passage: a bright sheet, a blue glow.
	cb("FallsLight", "Block", 0, y0 + 4, C.len + 2.4, 7, 8, 0.4, "#cfeefa", "Glass", { t = 0.15, lamp = "#9fdcff" })
	cb("FallsGlow", "Block", 0, y0 + 4, C.len + 2.0, 6.6, 7.6, 0.2, "#7fd0f0", "Neon", { t = 0.55, light = { range = 18, brightness = 1.6, colour = "#8fd8ff" } })
	-- The carving on the back wall: a dark stone panel, the sun's four glyphs, the words under them.
	local bv = -C.len + 0.6
	cb("CarvingPanel", "Block", 0, y0 + 6.5, bv, 15, 7, 0.4, "#5e554a", "Slate")
	cb("CarvingFrame", "Block", 0, y0 + 10.2, bv + 0.1, 15.6, 0.5, 0.5, GOLD_D, "Metal")
	cb("CarvingFrame", "Block", 0, y0 + 2.8, bv + 0.1, 15.6, 0.5, 0.5, GOLD_D, "Metal")
	for k, id in Temple.ORDER do
		local u = -5.4 + (k - 1) * 3.6
		local gy = y0 + 7.6
		-- (Each glyph faces into the cave: the panel's +v side.)
		if id == "moon" then
			cb("GlyphMoon", "Cylinder", u, gy, bv + 0.3, 0.2, 1.8, 1.8, "#dfe6ff", "Neon", { rz = 0, ry = HALF_PI })
			cb("GlyphMoonCut", "Cylinder", u + 0.5, gy + 0.2, bv + 0.35, 0.2, 1.6, 1.6, "#5e554a", "Slate", { ry = HALF_PI })
		else
			local lift = if id == "dawn" then -0.7 elseif id == "noon" then 0.4 else -1.0
			cb("GlyphSun", "Cylinder", u, gy + lift, bv + 0.3, 0.2, 1.6, 1.6, "#ffcf4a", "Neon", { ry = HALF_PI })
			cb("GlyphHorizon", "Block", u, gy - 0.9, bv + 0.38, 2.8, 0.18, 0.12, "#2a2420", "Slate")
			local n = if id == "noon" then 8 else 4
			for r = 0, n - 1 do
				local a = if id == "noon" then r / n * math.pi * 2 else -1.1 + r / (n - 1) * 2.2
				local p = cb("GlyphRay", "Block", u + math.sin(a) * 1.25, gy + lift + math.cos(a) * 1.25, bv + 0.25, 0.18, 0.6, 0.1, "#ffcf4a", "Neon")
				p.rz = -a
			end
			if id == "dusk" then
				cb("GlyphArrow", "Wedge", u, gy - 1.6, bv + 0.35, 0.5, 0.5, 0.1, "#ffcf4a", "Neon", { rx = math.pi })
			end
		end
	end
	local words = cb("CarvingWords", "Block", 0, y0 + 4.2, bv + 0.25, 13.6, 1.4, 0.1, "#5e554a", "Slate")
	words.text, words.tc, words.ts, words.font = Temple.CARVING, "#f4d48a", "#2a2420", "LuckiestGuy"
	words.ry = yaw + math.pi -- (its front toward the cave: +v)
	-- The smugglers' things: the table with the torn map, crates, barrels, a rowboat, rope, lanterns.
	-- Glow mushrooms in clumps on mossy pads along the walls.
	for k = 0, 3 do
		local sd = if k == 1 or k == 2 then 1 else -1 -- (the rowboat lies on the +u side at the far end)
		local v = -C.len + 4 + k * 6.5
		local u = sd * (C.half - 5.6 + hash(k, 130) * 0.3)
		cb("ShroomPad", "Cylinder", u, y0 + 0.04, v, 0.08, 2.4, 2.4, "#3f5f2e", "Grass", { lod = "fine", rz = HALF_PI })
		cb("ShroomMoss", "Cylinder", u + 0.5, y0 + 0.05, v - 0.7, 0.1, 1.2, 1.2, "#4a6e34", "Grass", { lod = "fine", rz = HALF_PI })
		for j = 0, 3 do
			local mu, mv = u + (hash(k * 4 + j, 131) - 0.5) * 0.8, v + (j - 1.5) * 0.5
			local st = 0.3 + hash(k * 4 + j, 132) * 0.5
			cb("ShroomStem", "Cylinder", mu, y0 + 0.06 + st / 2, mv, st, 0.16, 0.16, "#e8e1cf", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
			cb("ShroomCap", "Egg", mu, y0 + 0.06 + st + 0.06, mv, 0.55, 0.22, 0.55, "#5fe0d0", "Neon", { lod = "fine" })
		end
	end
	local tu, tv = -5.5, -5
	cb("MapTable", "Block", tu, y0 + 2.7, tv, 4.6, 0.3, 3, "#6b4a2b", "WoodPlanks", { solid = true })
	for _, e in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		cb("MapTableLeg", "Block", tu + e[1] * 2, y0 + 1.3, tv + e[2] * 1.2, 0.3, 2.6, 0.3, "#4e3420", "Wood")
	end
	for k, q in { { -0.9, 0.2, 0.15 }, { 0.6, -0.3, -0.25 }, { 1.2, 0.5, 0.4 } } do
		cb("MapPiece", "Block", tu + q[1], y0 + 2.88 + k * 0.01, tv + q[2], 1.8, 0.04, 1.4, "#e8d3a0", "Fabric", { ry = q[3] })
	end
	cb("MapX", "Block", tu + 0.6, y0 + 2.93, tv - 0.3, 0.5, 0.03, 0.1, "#b3261e", "SmoothPlastic", { ry = 0.8 })
	cb("MapX", "Block", tu + 0.6, y0 + 2.93, tv - 0.3, 0.5, 0.03, 0.1, "#b3261e", "SmoothPlastic", { ry = -0.8 })
	cb("MapCandle", "Cylinder", tu - 1.8, y0 + 3.2, tv + 1, 0.7, 0.3, 0.3, "#f2e6c9", "SmoothPlastic", { rz = HALF_PI })
	cb("MapFlame", "Ball", tu - 1.8, y0 + 3.7, tv + 1, 0.25, 0.25, 0.25, "#ffcf6e", "Neon", { light = { range = 14, brightness = 2, colour = "#ffb347" } })
	cb("MapStool", "Cylinder", tu + 2.6, y0 + 1, tv + 0.3, 2, 1.2, 1.2, "#5d4037", "Wood", { rz = HALF_PI, solid = true })
	for k, q in { { 7.5, -12, 0.2 }, { 8.2, -9.4, -0.3 }, { 7.6, -12, 0.1, 1 }, { -8, 8, 0.4 }, { -8.4, 10.6, 0 } } do
		local yy = y0 + 1.1 + (q[4] or 0) * 2.2
		cb("SmuggleCrate", "Block", q[1], yy, q[2], 2.2, 2.2, 2.2, if (k % 2) == 0 then "#8a6a45" else "#9c7a50", "WoodPlanks", { solid = true, ry = q[3] })
		cb("CrateBand", "Block", q[1], yy, q[2], 2.3, 0.25, 2.3, "#3e2a1a", "Wood", { ry = q[3], lod = "fine" })
	end
	for k, q in { { 8.4, -4 }, { 8.6, -1.8 }, { -8.6, 2.6 } } do
		cb("SmuggleBarrel", "Cylinder", q[1], y0 + 1.3, q[2], 2.6, 2, 2, "#7a5634", "Wood", { rz = HALF_PI, solid = true })
		for _, dy in { -0.8, 0.8 } do
			cb("BarrelHoop", "Cylinder", q[1], y0 + 1.3 + dy, q[2], 0.2, 2.08, 2.08, "#3a3a3a", "Metal", { rz = HALF_PI, lod = "fine" })
		end
		if k == 1 then
			cb("BarrelCoins", "Cylinder", q[1], y0 + 2.62, q[2], 0.12, 1.7, 1.7, GOLD, "Metal", { rz = HALF_PI })
		end
	end
	-- The rowboat pulled up by the mouth, an oar, a coil of rope.
	local rb = cb("Rowboat", "Block", 5.2, y0 + 0.7, 9.5, 3, 1.4, 7, "#6d4c33", "WoodPlanks", { ry = 0.25, solid = true })
	rb.n = "Rowboat"
	cb("RowboatInside", "Block", 5.2, y0 + 1.2, 9.5, 2.3, 0.6, 6.2, "#4e3420", "Wood", { ry = 0.25 })
	cb("RowboatBow", "Wedge", 5.2 + math.sin(0.25) * 4.2, y0 + 0.7, 9.5 + math.cos(0.25) * 4.2, 3, 1.4, 1.6, "#6d4c33", "WoodPlanks", { ry = 0.25 })
	cb("Oar", "Block", 3.4, y0 + 0.3, 6.2, 0.3, 0.2, 5, "#a77b4f", "Wood", { ry = -0.4 })
	cb("RopeCoil", "Cylinder", -7.6, y0 + 0.3, -1, 0.5, 2, 2, "#c9b98f", "Fabric", { rz = HALF_PI })
	-- Lanterns on the walls and a skull-and-crossbones flag pinned up.
	for _, q in { { -C.half + 0.6, 4 }, { C.half - 0.6, -8 }, { C.half - 0.6, 8 } } do
		cb("WallLantern", "Block", q[1], y0 + 6, q[2], 0.8, 1.1, 0.8, "#ffcf6e", "Neon", { light = { range = 20, brightness = 1.8, colour = "#ffb347" } })
		cb("WallLanternCap", "Block", q[1], y0 + 6.7, q[2], 1, 0.2, 1, "#2b2f33", "Metal", { lod = "fine" })
	end
	local flag = cb("SmuggleFlag", "Block", -C.half + 0.5, y0 + 8, -9, 0.1, 3, 4.6, "#141414", "Fabric")
	flag.text, flag.tc, flag.ts = "☠", "#f4f4f4", "none"
	flag.ry = yaw + HALF_PI
	return out
end

-- The mask stands at their spots (the masks themselves: client/IslandTemple).
local function standPieces(id: string): () -> Out
	return function(): Out
		local out: Out = {}
		local p = Temple.SPOTS[id]
		if id == "dusk" then
			plinth(out, p.x, p.z, p, 1.6)
		elseif id == "noon" then
			plinth(out, p.x, p.z, p, 0.5)
		elseif id == "dawn" then
			plinth(out, p.x, p.z, p, 0.6)
			-- A small cairn of stones beside it, so it shows from the beach.
			for k = 0, 3 do
				wbox(out, p.x, p.z, "Cairn", "Block", p.x + 2.4, STACK_TOP + 0.4 + k * 0.7, p.z + 1.2, 1.6 - k * 0.3, 0.7, 1.4 - k * 0.25, STONE[k % #STONE + 1], "Slate", { lod = "near", ry = k * 0.7 })
			end
		elseif id == "moon" then
			plinth(out, p.x, p.z, p, 0.3)
		end
		return out
	end
end

-- The stepping stones and ledges to the sea stack.
local function stonePieces(): Out
	local out: Out = {}
	local S = Temple.STACK
	for i, s in Temple.STONES do
		local foot = if s.ledge then s.y - 2.8 else -4
		-- (A ledge runs on back into the rock pile, so it's held by it.)
		local back = if s.ledge then 1.8 else 0
		local bx, bz = s.x - math.sin(s.yaw) * back / 2, s.z - math.cos(s.yaw) * back / 2
		local p = wbox(out, S.x, S.z, if s.ledge then "StackLedge" else "SteppingStone", "Block", bx, (s.y + foot) / 2, bz, s.w, s.y - foot, s.d + back, STONE[i % #STONE + 1], "Slate", { lod = "near", solid = true, ry = s.yaw })
		p.lod = "both"
		wbox(out, S.x, S.z, "StoneTop", "Block", s.x, s.y + 0.05, s.z, s.w - 0.6, 0.1, s.d - 0.6, if s.ledge then MOSS else STONE[3], if s.ledge then "Grass" else "Slate", { lod = "fine", ry = s.yaw })
		if s.ledge then
			-- A tuft of sea grass and a pebble on it, back against the rock.
			local tx, tz = s.x - math.sin(s.yaw) * 1.2 + math.cos(s.yaw) * 1.6, s.z - math.cos(s.yaw) * 1.2 - math.sin(s.yaw) * 1.6
			wbox(out, S.x, S.z, "LedgeTuft", "Wedge", tx, s.y + 0.45, tz, 0.9, 0.8, 0.6, "#5f8f3a", "Grass", { lod = "fine", ry = s.yaw })
			local px, pz = s.x - math.sin(s.yaw) * 1 - math.cos(s.yaw) * 1.7, s.z - math.cos(s.yaw) * 1 + math.sin(s.yaw) * 1.7
			wbox(out, S.x, S.z, "LedgePebble", "Block", px, s.y + 0.25, pz, 0.8, 0.5, 0.7, STONE[4], "Slate", { lod = "fine", ry = s.yaw + 0.7 })
		else
			wbox(out, S.x, S.z, "StoneFoam", "Cylinder", s.x, Island.WATER + 0.05, s.z, 0.2, s.w + 1.4, s.w + 1.4, "#f4fbfb", "SmoothPlastic", { lod = "near", rz = HALF_PI, t = 0.4 })
		end
	end
	return out
end

-- The Sun Altar on the rim: a stepped stone dais, four pedestals in an arc facing the crater, a sun
-- disc standing behind them, braziers either side, and steps down the slope to the Sun Door.
local function altarPieces(): Out
	local out: Out = {}
	local A = Temple.ALTAR
	local ox, oz = A.x, A.z
	local c, s = math.cos(A.yaw), math.sin(A.yaw)
	local function at(u: number, v: number): (number, number)
		return A.x + u * c + v * s, A.z - u * s + v * c
	end
	local function ab(n: string, sh: string, u: number, y: number, v: number, w: number, h: number, d: number, col: string, m: string?, extra: { [string]: any }?): Piece
		local x, z = at(u, v)
		local p = wbox(out, ox, oz, n, sh, x, y, z, w, h, d, col, m, extra)
		p.ry = A.yaw + (p.ry or 0)
		p.lod = p.lod or "near"
		return p
	end
	local y = A.y
	ab("AltarDais", "Block", 0, y + 0.3, 0, 15, 1.6, 9, STONE[2], "Cobblestone", { solid = true, lod = "both" })
	ab("AltarDaisTop", "Block", 0, y + 1.6, -0.8, 13, 1, 7, STONE[3], "Cobblestone", { solid = true, lod = "both" })
	ab("AltarStep", "Block", 0, y + 0.55, 5.0, 6, 0.5, 1.2, STONE[1], "Slate", { solid = true })
	ab("AltarStep", "Block", 0, y + 1.15, 3.85, 6, 0.5, 1.2, STONE[4], "Slate", { solid = true })
	-- The four pedestals (their order left to right as the player faces them: the slots).
	for k = 1, 4 do
		local u = -4.5 + (k - 1) * 3
		ab("Pedestal", "Block", u, y + 2.1 + 1.1, -1.4, 1.6, 2.2, 1.6, STONE[1], "Slate", { solid = true })
		ab("PedestalCap", "Block", u, y + 2.1 + 2.3, -1.4, 2.1, 0.3, 2.1, GOLD_D, "Metal")
		ab("PedestalGlyph", "Block", u, y + 2.1 + 1.1, -0.58, 1, 1, 0.08, STONE[4], "Slate", { lod = "fine" })
	end
	-- The sun disc behind them: a gold ring of rays round a dark stone face.
	local dy = y + 2.1 + 5.2
	ab("SunDiscStand", "Block", 0, y + 2.1 + 1.6, -3.4, 2, 3.2, 1, STONE[4], "Slate", { solid = true })
	ab("SunDisc", "Cylinder", 0, dy, -3.4, 0.6, 5.4, 5.4, STONE[4], "Slate", { ry = HALF_PI })
	ab("SunDiscRing", "Cylinder", 0, dy, -3.15, 0.3, 4.4, 4.4, GOLD, "Metal", { ry = HALF_PI })
	ab("SunDiscFace", "Cylinder", 0, dy, -3.0, 0.2, 3.4, 3.4, STONE[2], "Slate", { ry = HALF_PI })
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		if k == 6 then
			continue -- (its stand there)
		end
		local p = ab("SunDiscRay", "Wedge", math.sin(a) * 3.3, dy + math.cos(a) * 3.3, -3.3, 0.6, 1.2, 0.4, GOLD, "Metal")
		p.rz = -a
	end
	-- Braziers either side, burning.
	for _, e in { -1, 1 } do
		ab("Brazier", "Cylinder", e * 7, y + 2.2, -1.5, 1.6, 0.9, 0.9, STONE[4], "Slate", { rz = HALF_PI, solid = true })
		ab("BrazierBowl", "Cylinder", e * 7, y + 3.2, -1.5, 0.6, 2, 2, "#3a3532", "Metal", { rz = HALF_PI })
		ab("BrazierFire", "Ball", e * 7, y + 3.7, -1.5, 1.4, 1.2, 1.4, "#ff9a2f", "Neon", { light = { range = 16, brightness = 2, colour = "#ff9a2f" }, fire = true })
	end
	-- Detail: paving on its top, carved panels along the dais' front, mouldings round each pedestal,
	-- the sun's face, a fluted stand, offerings (fruit, candles), vines, tiki torches round the terrace.
	ab("AltarPaving", "Block", 0, y + 2.18, -0.8, 13.4, 0.16, 7.4, STONE[1], "Slate")
	for _, pu in { -6.2, -4.4, 4.4, 6.2 } do
		ab("DaisPanel", "Block", pu, y + 0.4, 4.55, 1.3, 1, 0.12, STONE[4], "Slate", { lod = "fine" })
		ab("DaisPanelSun", "Cylinder", pu, y + 0.45, 4.63, 0.06, 0.5, 0.5, GOLD, "Metal", { lod = "fine", ry = HALF_PI })
	end
	for k = 1, 4 do
		local u = -4.5 + (k - 1) * 3
		ab("PedestalFoot", "Block", u, y + 2.26 + 0.2, -1.4, 2, 0.4, 2, STONE[3], "Slate")
		ab("PedestalBand", "Block", u, y + 2.1 + 1.75, -1.4, 1.75, 0.22, 1.75, STONE[4], "Slate", { lod = "fine" })
		-- (Carved rays on its face, round the glyph square.)
		for _, rr in { -0.6, 0.6 } do
			local p = ab("PedestalRay", "Block", u + rr, y + 2.1 + 1.1, -0.58, 0.12, 0.7, 0.08, STONE[2], "Slate", { lod = "fine" })
			p.rz = rr * 0.6
		end
	end
	ab("SunDiscStandBase", "Block", 0, y + 2.1 + 0.25 + 0.16, -3.4, 2.6, 0.5, 1.5, STONE[3], "Slate")
	ab("SunDiscStandCap", "Block", 0, y + 2.1 + 3.25, -3.4, 2.5, 0.4, 1.4, STONE[3], "Slate")
	for _, fu in { -0.55, 0, 0.55 } do
		ab("SunDiscFlute", "Block", fu, y + 2.1 + 1.7, -2.88, 0.18, 2.6, 0.06, STONE[2], "Slate", { lod = "fine" })
	end
	for _, e in { -1, 1 } do
		ab("SunEye", "Block", e * 0.6, dy + 0.35, -2.86, 0.5, 0.22, 0.1, GOLD, "Metal", { lod = "near" })
	end
	ab("SunMouth", "Block", 0, dy - 0.55, -2.86, 1, 0.16, 0.1, GOLD, "Metal", { lod = "near" })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		ab("SunStud", "Ball", math.sin(a) * 2.45, dy + math.cos(a) * 2.45, -3.0, 0.3, 0.3, 0.3, GOLD_D, "Metal", { lod = "fine" })
	end
	for _, e in { -1, 1 } do
		-- A bowl of fruit and a cluster of candles at each front corner of the dais top.
		local fu = e * 5.6
		ab("OfferingBowl", "Cylinder", fu, y + 2.42, 1.9, 0.3, 1.3, 1.3, "#7a4a22", "Wood", { rz = HALF_PI })
		for j, fc in { "#f2a93b", "#d9452b", "#f6d743" } do
			ab("OfferingFruit", "Ball", fu + (j - 2) * 0.32, y + 2.72 + (if j == 2 then 0.12 else 0), 1.9 + (j - 2) * 0.1, 0.42, 0.42, 0.42, fc, "SmoothPlastic", { lod = "fine" })
		end
		for j = 0, 2 do
			local cu, cv = fu - e * (1.1 + j * 0.35), 2.4 - j * 0.3
			local ch = 0.5 + j * 0.2
			ab("Candle", "Cylinder", cu, y + 2.26 + ch / 2, cv, ch, 0.22, 0.22, "#f4ead0", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
			ab("CandleFlame", "Ball", cu, y + 2.26 + ch + 0.09, cv, 0.14, 0.22, 0.14, "#ffcf6e", "Neon", { lod = "fine" })
		end
		-- Vines up the dais corners.
		for j = 0, 2 do
			local p = ab("AltarVine", "Wedge", e * (7.35 - j * 0.05), y + 0.1 + j * 0.55, 4.1 - j * 0.9, 0.12, 0.7, 0.9, MOSS, "Grass", { lod = "fine" })
			p.rx = 0.3 * j
		end
	end
	for _, c4 in { { -9, -3 }, { 9, -3 }, { -11.5, 1 }, { 9, 5.5 } } do
		local tx, tz = at(c4[1], c4[2])
		Kit.torch(out, tx - ox, y, tz - oz)
	end
	-- A sign (the game's style): the altar's name.
	local sx, sz = at(-9.5, 4.5)
	-- (On the ground where it stands, which rises off the terrace there.)
	local sy = math.max(y, Island.sample(sx, sz).h, Island.drawnHeight(sx, sz))
	local sign = wbox(out, ox, oz, "AltarSign", "Block", sx, sy + 3.2, sz, 4.6, 1.6, 0.3, "#5e3b1d", "Wood", { lod = "near", ry = A.yaw })
	sign.text, sign.tc, sign.ts, sign.font, sign.both = "SUN ALTAR", "#ffd27a", "none", "LuckiestGuy", true
	Kit.post(out, "AltarSignPost", sx - ox, sy - 0.6, sz - oz, 3, 0.3, "#3e2a1a", "Wood", { lod = "near" })
	return out
end

-- A wooden rowboat at (x, y, z) (y its keel's bottom), its bow toward yaw, oars shipped across it;
-- its pieces touch (one object). `sign`: a little board on a post beside it saying where it goes.
local function rowboat(out: Out, x: number, y: number, z: number, yaw: number, sign: string?)
	local c, s = math.cos(yaw), math.sin(yaw)
	local function at(u: number, v: number): (number, number)
		return x + u * c + v * s, z - u * s + v * c
	end
	local HULL, DARK, SEAT = "#8a5a33", "#5e3c22", "#b0855a"
	local function pb(n: string, sh: string, u: number, py: number, v: number, w: number, h: number, d: number, col: string, m: string, extra: { [string]: any }?): Piece
		local bx, bz = at(u, v)
		local p = box(out, n, sh, bx, py, bz, w, h, d, col, m, extra)
		p.ry = yaw + (p.ry or 0)
		p.lod = p.lod or "near"
		return p
	end
	pb("BoatBottom", "Block", 0, y + 0.2, -0.3, 2.2, 0.4, 5.4, DARK, "WoodPlanks", { solid = true })
	for _, e in { -1, 1 } do
		local side = pb("BoatSide", "Block", e * 1.2, y + 0.75, -0.3, 0.3, 1.1, 5.6, HULL, "WoodPlanks", { solid = true })
		side.rz = e * 0.18
		pb("BoatRail", "Block", e * 1.3, y + 1.35, -0.3, 0.4, 0.18, 5.6, DARK, "Wood")
		pb("BoatStrake", "Block", e * 1.33, y + 0.85, -0.3, 0.06, 0.14, 5.4, "#f2e6c9", "SmoothPlastic", { lod = "fine" })
	end
	-- (The bow: two wedges on their sides meeting in a point.)
	for _, e in { -1, 1 } do
		pb("BoatBow", "Wedge", e * 0.675, y + 0.8, 3.15, 1.2, 1.35, 1.6, HULL, "WoodPlanks", { solid = true, rz = e * math.pi / 2 })
	end
	pb("BoatStern", "Block", 0, y + 0.8, -3.1, 2.6, 1.2, 0.3, DARK, "WoodPlanks", { solid = true })
	for _, v in { -1.9, 0.2, 1.9 } do
		pb("BoatSeat", "Block", 0, y + 1.0, v, 2.3, 0.15, 0.6, SEAT, "WoodPlanks")
	end
	for _, e in { -1, 1 } do
		pb("Oarlock", "Block", e * 1.3, y + 1.55, 0.2, 0.2, 0.3, 0.2, "#3a3532", "Metal", { lod = "fine" })
		local oar = pb("Oar", "Block", e * 0.5, y + 1.2, 0.2, 0.16, 0.12, 5.2, "#c9a46a", "Wood")
		oar.ry = yaw + e * 0.12
		pb("OarBlade", "Block", e * 0.5 + e * 0.3, y + 1.2, -2.5, 0.5, 0.08, 1.1, "#c9a46a", "Wood", { ry = e * 0.12 })
	end
	pb("BoatRope", "Cylinder", 0, y + 1.1, 2.6, 0.25, 0.6, 0.6, "#c2a878", "Fabric", { rz = math.pi / 2, lod = "fine" })
	if sign then
		local sx, sz = at(-3.2, 2.2)
		Kit.post(out, "RowSignPost", sx, y - 1, sz, 4.6, 0.3, "#3e2a1a", "Wood", { lod = "near", solid = true })
		local b = box(out, "RowSign", "Block", sx, y + 3, sz, 4.4, 1.4, 0.25, "#5e3b1d", "Wood", { lod = "near" })
		b.ry = yaw -- (its words face up the beach)
		b.text, b.tc, b.ts, b.font, b.both = sign, "#ffd27a", "none", "LuckiestGuy", true
	end
end

local function rowPieces(): Out
	local out: Out = {}
	local B = Temple.ROW_BEACH
	rowboat(out, 0, B.y, 0, B.yaw, "TO THE WRECK")
	return out
end

-- (The one at the wreck floats, its keel under the waterline.)
local function mooredPieces(): Out
	local out: Out = {}
	local M, A, moon = Temple.ROW_MOORED, Temple.ROW_ARRIVE, Temple.SPOTS.moon
	rowboat(out, 0, -0.6, 0, M.yaw)
	-- Old Margaret's hull lets you through (it's only to look at), and her deck here is awash: an
	-- unseen floor just over the water from where you climb aboard to the Moon Mask, so you stand
	-- on her deck instead of swimming.
	local dx, dz = moon.x - A.x, moon.z - A.z
	local len = math.sqrt(dx * dx + dz * dz)
	local cx, cz = (A.x + moon.x) / 2, (A.z + moon.z) / 2
	local floor = box(out, "WreckDeckFloor", "Block", cx - M.x, -0.05, cz - M.z, 7, 0.4, len + 7, "#8a7358", "WoodPlanks", { t = 1, solid = true, lod = "near" })
	floor.ry = math.atan2(dx, dz)
	return out
end

-- The Sun Door: a stepped stone shrine half sunk in the crater's slope, facing the altar, its round
-- doorway sealed by a gold sun disc (client/IslandTemple draws the seal and opens it), stone steps
-- down to it from the terrace.
local function doorPieces(): Out
	local out: Out = {}
	local D = Temple.DOOR
	local ox, oz = D.x, D.z
	local c, s = math.cos(D.yaw), math.sin(D.yaw)
	local function at(u: number, v: number): (number, number)
		return D.x + u * c + v * s, D.z - u * s + v * c
	end
	local function db(n: string, sh: string, u: number, y: number, v: number, w: number, h: number, d: number, col: string, m: string?, extra: { [string]: any }?): Piece
		local x, z = at(u, v)
		local p = wbox(out, ox, oz, n, sh, x, y, z, w, h, d, col, m, extra)
		p.ry = D.yaw + (p.ry or 0)
		p.lod = p.lod or "both"
		return p
	end
	local g = D.y
	-- (Its back half is in the slope: built from well under the ground.)
	db("ShrineBase", "Block", 0, g - 3, -2, 16, 18, 12, STONE[2], "Cobblestone", { solid = true })
	db("ShrinePlinth", "Block", 0, g - 1.5, -2, 17.2, 1.2, 13.2, STONE[4], "Slate", { solid = true })
	for _, e in { -1, 1 } do
		-- Corner pillars and the band of carved blocks along its sides.
		db("ShrinePillar", "Block", e * 7.4, g + 2.6, 3.4, 1.8, 7.2, 1.8, STONE[3], "Slate", { solid = true })
		db("ShrinePillarCap", "Block", e * 7.4, g + 6.35, 3.4, 2.3, 0.5, 2.3, GOLD_D, "Metal")
		for k = 0, 3 do
			db("ShrineCarve", "Block", e * 8.05, g + 3.4, 1.5 - k * 2.6, 0.2, 1.6, 1.6, STONE[4], "Slate", { lod = "near" })
		end
	end
	db("ShrineBand", "Block", 0, g + 5.3, 4.05, 13, 0.6, 0.3, GOLD_D, "Metal", { lod = "near" })
	-- Stone courses across its front and lips along each tier's top edge.
	for k = 1, 3 do
		db("ShrineCourse", "Block", 0, g + k * 1.3 - 0.4, 4.03, 14.6, 0.14, 0.12, STONE[4], "Slate", { lod = "near" })
	end
	db("ShrineLip", "Block", 0, g + 5.05, -2.1, 16.9, 0.45, 12.2, STONE[4], "Slate")
	db("ShrineLip", "Block", 0, g + 8.05, -3, 13.6, 0.4, 10.6, STONE[4], "Slate")
	db("ShrineLip", "Block", 0, g + 10.45, -3.6, 10.1, 0.35, 8.6, STONE[2], "Slate")
	-- A gold sun crowning it, facing the altar.
	db("CrownStand", "Block", 0, g + 12.2, -4, 1.4, 1.4, 1.4, STONE[3], "Slate")
	db("CrownSun", "Cylinder", 0, g + 14.2, -4, 0.4, 3, 3, GOLD, "Metal", { ry = HALF_PI })
	db("CrownFace", "Cylinder", 0, g + 14.2, -3.75, 0.12, 1.8, 1.8, "#ffd84a", "Neon", { ry = HALF_PI, lod = "near" })
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		if k == 5 then
			continue -- (its stand there)
		end
		local p = db("CrownRay", "Wedge", math.sin(a) * 1.95, g + 14.2 + math.cos(a) * 1.95, -4, 0.45, 1, 0.3, GOLD, "Metal", { lod = "near" })
		p.rz = -a
	end
	-- Fire bowls on short columns either side of the door.
	for _, e in { -1, 1 } do
		db("DoorColumn", "Block", e * 5.2, g + 0.7, 5.6, 1.3, 1.4, 1.3, STONE[3], "Slate", { solid = true })
		db("DoorBowl", "Cylinder", e * 5.2, g + 1.65, 5.6, 0.5, 1.8, 1.8, "#3a3532", "Metal", { rz = HALF_PI })
		db("DoorFire", "Ball", e * 5.2, g + 2.1, 5.6, 1.1, 1, 1.1, "#ff9a2f", "Neon", { lod = "near", light = { range = 14, brightness = 1.6, colour = "#ff9a2f" }, fire = true })
	end
	db("ShrineTier", "Block", 0, g + 6.5, -2.8, 13, 3, 10, STONE[1], "Cobblestone", { solid = true })
	db("ShrineTier", "Block", 0, g + 9.2, -3.6, 9.5, 2.4, 8, STONE[3], "Cobblestone", { solid = true })
	-- (A frieze of carved step-frets across the upper tier's front.)
	for k = -2, 2 do
		db("TierGlyph", "Block", k * 1.75, g + 9.2, 0.46, 1.2, 1.2, 0.12, STONE[4], "Slate", { lod = "near" })
		db("TierGlyphStep", "Block", k * 1.75 - 0.15, g + 9.05, 0.54, 0.5, 0.5, 0.06, STONE[2], "Slate", { lod = "fine" })
		db("TierGlyphDot", "Block", k * 1.75 + 0.3, g + 9.45, 0.54, 0.22, 0.22, 0.06, GOLD, "Metal", { lod = "fine" })
	end
	db("ShrineCap", "Block", 0, g + 11, -4, 6, 1.2, 6, STONE[4], "Slate", { solid = true })
	-- The doorway: a dark round arch in its front, a gold rim.
	db("DoorDark", "Cylinder", 0, g + 3.6, 4.2, 0.2, 6, 6, "#120c08", "Slate", { ry = HALF_PI })
	db("DoorRim", "Cylinder", 0, g + 3.6, 4.0, 0.3, 7, 7, GOLD_D, "Metal", { ry = HALF_PI })
	-- Carved suns along its lintel and two stone faces (masks) either side of the door.
	for k = -2, 2 do
		db("LintelSun", "Cylinder", k * 2.4, g + 7.1, 2.25, 0.2, 1.2, 1.2, "#ffcf4a", "Neon", { ry = HALF_PI, lod = "near" })
	end
	for _, e in { -1, 1 } do
		db("DoorFace", "Block", e * 5.6, g + 3.6, 4.05, 2.6, 3.4, 0.4, STONE[4], "Slate", { lod = "near" })
		db("DoorFaceEyes", "Block", e * 5.6, g + 4.3, 4.29, 1.6, 0.4, 0.1, "#ff7a2f", "Neon", { lod = "near" })
		db("DoorFaceMouth", "Block", e * 5.6, g + 2.8, 4.29, 1.2, 0.3, 0.1, "#1a1410", "Slate", { lod = "near" })
	end
	-- The forecourt in front of the door, then steps up the slope toward the terrace: each a flat
	-- tread 0.9 above the last, as deep as the slope allows, sunk into the ground under it.
	local V = Island.VOLCANO
	db("Threshold", "Block", 0, g - 1.4, 4.4, 8, 2.8, 1.2, STONE[3], "Cobblestone", { solid = true })
	-- Moss and vines down its tiers, and a sun-headed guardian either side of the door.
	for k, vu in { -4.5, -1.5, 1.5, 4.5 } do
		-- (Thin strands between the sun discs, each a few stems with a leaf or two.)
		local len = 1.2 + hash(k, 122) * 0.5
		db("ShrineVine", "Block", vu, g + 8 - len / 2, 2.2, 0.14, len, 0.1, MOSS, "Grass", { lod = "fine" })
		for j = 1, 1 do
			local p = db("ShrineLeaf", "Block", vu, g + 7.75, 2.18, 0.3, 0.2, 0.06, "#5f9640", "Grass", { lod = "fine" })
			p.rz = (j - 1.5) * 1.2
		end
	end
	for _, e in { -1, 1 } do
		db("ShrineMoss", "Block", e * 4.5, g + 8.31, 1.9, 3 + hash(e + 3, 126) * 2, 0.12, 0.6, MOSS, "Grass", { lod = "fine" })
		local gu = e * 9.6
		db("GuardBase", "Block", gu, g + 0.6, 5.2, 2.4, 1.2, 2.4, STONE[4], "Slate", { solid = true })
		db("GuardBody", "Block", gu, g + 2.6, 5.2, 1.6, 2.8, 1.3, STONE[3], "Slate", { solid = true })
		db("GuardArms", "Block", gu, g + 3.1, 5.55, 1.9, 0.5, 0.7, STONE[2], "Slate")
		db("GuardHead", "Cylinder", gu, g + 4.9, 5.2, 0.9, 1.7, 1.7, STONE[3], "Slate", { ry = HALF_PI })
		db("GuardFace", "Cylinder", gu, g + 4.9, 5.7, 0.1, 1.1, 1.1, GOLD, "Metal", { ry = HALF_PI, lod = "near" })
		db("GuardEyes", "Block", gu, g + 5.05, 5.76, 0.7, 0.16, 0.06, "#ff7a2f", "Neon", { lod = "near" })
		for r = 0, 6 do
			local a = -1.2 + r * 0.4
			local p = db("GuardRay", "Wedge", gu + math.sin(a) * 1.05, g + 4.9 + math.cos(a) * 1.05, 5.2, 0.3, 0.55, 0.3, GOLD_D, "Metal", { lod = "near" })
			p.rz = -a
		end
	end
	-- The stairway up to the terrace (the ground's trench under it, shared/Island.TEMPLE_DOOR): each
	-- tread a step up from the last, its back edge just over the trench's floor.
	local TD = Island.TEMPLE_DOOR
	local V = Island.VOLCANO
	local RUN, K = 1.06, 0.85
	local function floor(r: number): number
		return g - 0.1 + (r - TD.front) * K
	end
	for k = 0, 30 do
		local r0 = TD.front + k * RUN
		local top = floor(r0 + RUN) + 0.35
		local mid = r0 + RUN / 2
		local x, z = V.x + D.dx * mid, V.z + D.dz * mid
		-- (Up to where the terrace's ground meets it.)
		if top > TERRACE + 0.3 or Island.sample(x, z).h > top - 0.3 then
			break
		end
		wbox(out, ox, oz, "ShrineStep", "Block", x, top - 1.8, z, 6, 3.6, RUN + 0.02, STONE[k % #STONE + 1], "Slate", { lod = "both", solid = true, ry = D.yaw })
		local nx, nz = V.x + D.dx * (r0 + 0.12), V.z + D.dz * (r0 + 0.12)
		wbox(out, ox, oz, "ShrineStepNose", "Block", nx, top - 0.06, nz, 6.1, 0.16, 0.3, STONE[4], "Slate", { lod = "near", ry = D.yaw })
		-- (Low cheek walls either side, each block a step's length.)
		for _, e in { -1, 1 } do
			local cx, cz = x - D.dz * e * 3.4, z + D.dx * e * 3.4
			wbox(out, ox, oz, "StairCheek", "Block", cx, top - 1.2, cz, 0.8, 3.2, RUN + 0.04, STONE[(k + 2) % #STONE + 1], "Slate", { lod = "near", solid = true, ry = D.yaw })
		end
	end
	return out
end

-- The Ember Shaft: its wall (basalt slabs round it, in tiers), the roof, the lava lake at its foot
-- with lava pouring down the wall, the ledges of the course (crumbling ones: client/IslandTemple).
local function shaftPieces(): Out
	local out: Out = {}
	local ox, oz = SH.x, SH.z
	local VW = Temple.VAULT
	local N = 22
	local tiers = 5
	local tierH = (SH.top + 10 - (SH.lava - 6)) / tiers
	for t = 0, tiers - 1 do
		local yc = SH.lava - 6 + (t + 0.5) * tierH
		for k = 0, N - 1 do
			local a = (k + (t % 2) * 0.5) / N * math.pi * 2
			local r = SH.r + 2 + hash(k + t * 31, 91) * 1.6
			local w = 2 * math.pi * (SH.r + 2) / N + 2
			local col = BASALT[(k + t) % #BASALT + 1]
			local lo, hi = yc - (tierH + 1) / 2, yc + (tierH + 1) / 2
			-- (Open where the Sun Vault's gate and front wall are: wall only above and below it.)
			local da = math.abs(((a - VW.a + math.pi) % (2 * math.pi)) - math.pi)
			if da < 0.56 and hi > VW.y - 2 and lo < VW.y + VW.high + 3 then
				for _, span in { { lo, VW.y - 2 }, { VW.y + VW.high, hi } } do
					if span[2] - span[1] > 0.5 then
						box(out, "ShaftWall", "Block", math.sin(a) * r, (span[1] + span[2]) / 2, math.cos(a) * r, w, span[2] - span[1], 4, col, "Basalt", { lod = "near", solid = true, ry = a })
					end
				end
				-- (Where this slab reaches past the vault's front wall, wall in that part at the
				-- vault's height too, in narrow pieces, so no gap shows the sky beside the vault.)
				local front = math.atan2(VW.half + 2, SH.r + 1) -- (the vault's front wall's half-width)
				local half = w / 2 / r
				local y0, y1 = math.max(lo, VW.y - 2), math.min(hi, VW.y + VW.high)
				local n = 4
				for j = 0, n - 1 do
					local b = a - half + (j + 0.5) * (2 * half / n)
					local db = math.abs(((b - VW.a + math.pi) % (2 * math.pi)) - math.pi)
					if db + half / n > front + 0.02 and y1 - y0 > 0.5 then
						box(out, "ShaftWall", "Block", math.sin(b) * r, (y0 + y1) / 2, math.cos(b) * r, w / n + 0.2, y1 - y0, 4, col, "Basalt", { lod = "near", solid = true, ry = b })
					end
				end
				continue
			end
			box(out, "ShaftWall", "Block", math.sin(a) * r, yc, math.cos(a) * r, w, tierH + 1, 4, col, "Basalt", { lod = "near", solid = true, ry = a, rz = (hash(k, t + 92) - 0.5) * 0.08 })
		end
	end
	-- The roof: a ring of slabs leaning in, and a stone lid.
	for k = 0, N - 1 do
		local a = k / N * math.pi * 2
		box(out, "ShaftRoof", "Block", math.sin(a) * (SH.r - 6), SH.top + 10, math.cos(a) * (SH.r - 6), 2 * math.pi * SH.r / N + 2, 3, 16, BASALT[k % #BASALT + 1], "Basalt", { lod = "near", ry = a, rx = -0.35 })
	end
	box(out, "ShaftLid", "Cylinder", 0, SH.top + 13, 0, 3, SH.r * 1.4, SH.r * 1.4, BASALT[3], "Basalt", { lod = "near", rz = HALF_PI })
	-- The lava lake and its glow, dark crust plates on it.
	box(out, "ShaftLava", "Cylinder", 0, SH.lava, 0, 1, SH.r * 2 + 4, SH.r * 2 + 4, LAVA, "Neon", { lod = "near", rz = HALF_PI, light = { range = 60, brightness = 3, colour = "#ff6a1f" }, heat = true })
	box(out, "ShaftLavaHeart", "Cylinder", 0, SH.lava + 0.55, 0, 0.2, SH.r, SH.r, LAVA_HOT, "Neon", { lod = "near", rz = HALF_PI })
	box(out, "ShaftFloor", "Cylinder", 0, SH.lava - 3, 0, 5, SH.r * 2 + 6, SH.r * 2 + 6, BASALT[3], "Basalt", { lod = "near", rz = HALF_PI, solid = true })
	for i = 0, 9 do
		local a = i * 2.39996
		local d = SH.r * (0.2 + 0.6 * hash(i, 93))
		local sz = 3 + 4 * hash(i, 94)
		box(out, "ShaftCrust", "Block", math.sin(a) * d, SH.lava + 0.55, math.cos(a) * d, sz, 0.4, sz * 0.7, "#2a2422", "Basalt", { lod = "near", ry = a })
		-- (A glowing seam round its edge, and a knob of cooled rock on it.)
		box(out, "CrustSeam", "Block", math.sin(a) * d, SH.lava + 0.45, math.cos(a) * d, sz + 0.5, 0.3, sz * 0.7 + 0.5, LAVA_HOT, "Neon", { lod = "near", ry = a })
		box(out, "CrustKnob", "Block", math.sin(a) * d, SH.lava + 0.9, math.cos(a) * d, sz * 0.35, 0.5, sz * 0.3, "#3a302c", "Basalt", { lod = "near", ry = a + 0.6 })
	end
	-- Lavafalls down the wall, between the course's turns (clear of every ledge).
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.4
		local clear = true
		for _, h in Temple.COURSE do
			local da = math.abs(((h.yaw - a + math.pi) % (2 * math.pi)) - math.pi)
			if da < 0.45 then
				clear = false
				break
			end
		end
		if clear then
			local top = SH.top - 20 - hash(k, 95) * 40
			local len = top - SH.lava
			box(out, "Lavafall", "Block", math.sin(a) * (SH.r - 0.2), SH.lava + len / 2, math.cos(a) * (SH.r - 0.2), 3, len, 0.6, LAVA, "Neon", { lod = "near", ry = a, light = { range = 24, brightness = 1.6, colour = "#ff7a2f" } })
			box(out, "LavafallLip", "Block", math.sin(a) * (SH.r - 0.8), top + 0.6, math.cos(a) * (SH.r - 0.8), 4, 1.4, 2, BASALT[1], "Basalt", { lod = "near", ry = a })
		end
	end
	-- Glowing cracks in the wall all the way up, across the shaft from the course at each height,
	-- so the climb down is lit (and the ledges stand out against the wall).
	local C = Temple.COURSE
	for k = 0, 7 do
		local y = SH.lava + 14 + k * 14
		local t = math.clamp((C[1].y - y) / (C[1].y - C[#C].y), 0, 1)
		local a = C[1].yaw + t * (#C - 1) * 0.33 + math.pi + (hash(k, 97) - 0.5) * 0.6
		box(out, "WallCrack", "Block", math.sin(a) * (SH.r + 0.1), y, math.cos(a) * (SH.r + 0.1), 0.9, 7 + hash(k, 98) * 4, 0.5, LAVA, "Neon", { lod = "near", ry = a, rz = (hash(k, 99) - 0.5) * 0.5, light = { range = 46, brightness = 2.2, colour = "#ff8a3a" } })
		box(out, "WallCrackBranch", "Block", math.sin(a + 0.04) * (SH.r + 0.1), y - 2.5, math.cos(a + 0.04) * (SH.r + 0.1), 0.6, 3.5, 0.45, LAVA_HOT, "Neon", { lod = "near", ry = a, rz = 0.7 })
	end
	-- The ledges (crumbling ones are the client's own: tag "crumble:<i>").
	for i, h in Temple.COURSE do
		if h.kind == "crumble" then
			continue
		end
		Temple.hopPieces(out, ox, oz, h, i)
	end
	return out
end

-- One ledge of the course into out (round the shaft's spot at (ox, oz)): a slab jutting from the
-- wall, its underside stepped back into the rock, a glowing sun glyph on a checkpoint.
function Temple.hopPieces(out: Out, ox: number, oz: number, h: Hop, i: number)
	local reach = SH.r + 2 - (HOP_R - h.d / 2) -- (from its outer edge back into the wall)
	local cx = SH.x + math.sin(h.yaw) * (HOP_R + (reach - h.d) / 2)
	local cz = SH.z + math.cos(h.yaw) * (HOP_R + (reach - h.d) / 2)
	local col = if h.kind == "crumble" then "#6a4a36" else BASALT[i % #BASALT + 1]
	local top = wbox(out, ox, oz, "Ledge", "Block", cx, h.y - 0.75, cz, h.w, 1.5, reach, col, "Basalt", { lod = "near", solid = true, ry = h.yaw })
	top.tag = if h.kind == "crumble" then `crumble:{i}` else nil
	local under = wbox(out, ox, oz, "LedgeUnder", "Wedge", cx + math.sin(h.yaw) * 1.2, h.y - 2.6, cz + math.cos(h.yaw) * 1.2, h.w - 0.8, 2.2, reach - 2.4, BASALT[(i + 2) % #BASALT + 1], "Basalt", { lod = "near", ry = h.yaw + math.pi, rx = math.pi })
	under.tag = top.tag
	-- A lip of darker rock along its outer edge and a lump of rubble back against the wall.
	local ex, ez = h.x + math.sin(h.yaw) * (h.d / 2 - 0.3), h.z + math.cos(h.yaw) * (h.d / 2 - 0.3)
	local lip = wbox(out, ox, oz, "LedgeLip", "Block", ex, h.y - 0.7, ez, h.w + 0.2, 1.3, 0.7, BASALT[(i + 1) % #BASALT + 1], "Basalt", { lod = "near", ry = h.yaw })
	lip.tag = top.tag
	local rx, rz = h.x - math.sin(h.yaw) * (h.d / 2 - 0.6) + math.cos(h.yaw) * (h.w / 2 - 0.9), h.z - math.cos(h.yaw) * (h.d / 2 - 0.6) - math.sin(h.yaw) * (h.w / 2 - 0.9)
	local rub = wbox(out, ox, oz, "LedgeRubble", "Block", rx, h.y + 0.3, rz, 1.1, 0.7, 0.9, BASALT[(i + 3) % #BASALT + 1], "Basalt", { lod = "fine", ry = h.yaw + 0.5 })
	rub.tag = top.tag
	if h.kind == "crumble" then
		-- Cracks across its top (glowing: it's about to go).
		local k = wbox(out, ox, oz, "LedgeCrack", "Block", h.x, h.y + 0.02, h.z, h.w * 0.8, 0.04, 0.25, "#ff7a2f", "Neon", { lod = "near", ry = h.yaw + 0.5 })
		k.tag = top.tag
	elseif h.kind == "check" or h.kind == "start" then
		local g = wbox(out, ox, oz, "CheckGlyph", "Cylinder", h.x, h.y + 0.05, h.z, 0.1, 3.2, 3.2, "#ffcf4a", "Neon", { lod = "near", rz = HALF_PI, light = { range = 14, brightness = 1.4, colour = "#ffcf4a" } })
		g.tag = `check:{i}`
	end
end

-- The Sun Vault: off the shaft past the finish ledge, a gate passage, then the chamber: gold sun on
-- its back wall, sun idols, gold heaped round, braziers, the car's round plinth, the chest.
local function vaultPieces(): Out
	local out: Out = {}
	local W = Temple.VAULT
	local ox, oz = W.x, W.z
	local yaw = W.yaw
	local y0 = W.y
	local function vb(n: string, sh: string, u: number, y: number, v: number, w: number, h: number, d: number, col: string, m: string?, extra: { [string]: any }?): Piece
		local x, z = vaultWorld(u, v)
		local p = wbox(out, ox, oz, n, sh, x, y, z, w, h, d, col, m, extra)
		p.ry = yaw + (p.ry or 0)
		p.lod = p.lod or "near"
		return p
	end
	local H = W.high
	-- The passage from the finish ledge: a bridge over the lava, the gate's posts and lintel.
	vb("VaultBridge", "Block", 0, y0 - 0.75, -W.len - 7, 6, 1.5, 14, STONE[2], "Cobblestone", { solid = true })
	-- (A landing joining the finish ledge to the bridge, so the last step is a walk.)
	do
		local f = Temple.COURSE[#Temple.COURSE]
		local c, sn = math.cos(yaw), math.sin(yaw)
		local fu, fv = (f.x - W.x) * c - (f.z - W.z) * sn, (f.x - W.x) * sn + (f.z - W.z) * c
		local u0 = fu + 4
		vb("VaultLanding", "Block", (u0 + 0.5) / 2, y0 - 0.75, fv, 0.5 - u0, 1.5, 5, STONE[3], "Cobblestone", { solid = true })
	end
	for _, e in { -1, 1 } do
		vb("BridgeRail", "Block", e * 3.2, y0 + 0.4, -W.len - 7, 0.6, 1, 14, STONE[4], "Slate", { solid = true })
		vb("GatePost", "Block", e * 4.2, y0 + 5, -W.len - 0.5, 2.4, 10, 2.4, GOLD_D, "Metal", { solid = true })
	end
	vb("GateLintel", "Block", 0, y0 + 10.6, -W.len - 0.5, 11, 1.6, 2.6, GOLD_D, "Metal")
	local sign = vb("GateSign", "Block", 0, y0 + 12.6, -W.len - 1.9, 8, 2, 0.3, "#5e3b1d", "Wood")
	sign.text, sign.tc, sign.ts, sign.font = "SUN VAULT", "#ffd27a", "none", "LuckiestGuy"
	sign.ry = yaw + math.pi
	-- Floor, walls, roof (gold-veined stone).
	vb("VaultFloor", "Block", 0, y0 - 1, 0.3, W.half * 2 + 4, 2, W.len * 2 + 3.4, "#6b5a3c", "Marble", { solid = true })
	vb("VaultRug", "Block", 0, y0 + 0.02, -2, 6, 0.04, W.len * 2 - 6, "#9c2a1a", "Fabric")
	vb("VaultRugEdge", "Block", 0, y0 + 0.012, -2, 6.6, 0.024, W.len * 2 - 5.4, "#e0a92a", "Fabric", { lod = "fine" })
	-- A gold border inlaid round the floor, and squares of it in a grid.
	for _, e in { -1, 1 } do
		vb("FloorInlay", "Block", e * (W.half - 2.2), y0 + 0.015, 0, 0.3, 0.03, W.len * 2 - 2, GOLD_D, "Metal", { lod = "fine" })
		vb("FloorInlay", "Block", 0, y0 + 0.015, e * (W.len - 1.2), W.half * 2 - 4.4, 0.03, 0.3, GOLD_D, "Metal", { lod = "fine" })
	end
	-- Torches in sconces on the side walls, between the pillars.
	for _, e in { -1, 1 } do
		for k = 0, 2 do
			local tv = -W.len + 8 + k * 8
			vb("Sconce", "Block", e * (W.half - 0.35), y0 + 7.5, tv, 0.7, 1.2, 1, GOLD_D, "Metal")
			vb("SconceCup", "Cylinder", e * (W.half - 0.8), y0 + 8.2, tv, 0.6, 0.9, 0.9, "#3a3532", "Metal", { rz = HALF_PI })
			vb("SconceFire", "Ball", e * (W.half - 0.8), y0 + 8.75, tv, 0.7, 0.9, 0.7, "#ff9a2f", "Neon", { light = if k == 1 then { range = 18, brightness = 0.22, colour = "#ffb04a" } else nil, fire = k == 1 })
		end
	end
	-- Treasure chests either side of the car, lids open, gold and gems inside.
	for _, e in { -1, 1 } do
		local cu, cv = e * 8.6, -3
		vb("TreasureChest", "Block", cu, y0 + 0.75, cv, 2.6, 1.5, 1.7, "#6b3f1f", "WoodPlanks", { solid = true })
		vb("TreasureBand", "Block", cu, y0 + 0.75, cv, 2.7, 0.25, 1.8, GOLD_D, "Metal")
		vb("TreasureGold", "Egg", cu, y0 + 1.55, cv, 2.3, 0.6, 1.4, "#ffd84a", "Metal")
		vb("TreasureGem", "Ball", cu - 0.5, y0 + 1.8, cv + 0.2, 0.4, 0.4, 0.4, if e < 0 then "#ff3b5c" else "#3bd1ff", "Neon", { lod = "fine" })
		vb("TreasureLid", "Block", cu, y0 + 2.25, cv + 0.7, 2.6, 1.5, 0.3, "#7a4a22", "WoodPlanks")
	end
	for _, e in { -1, 1 } do
		vb("VaultWall", "Block", e * (W.half + 1), y0 + H / 2, 0, 2, H + 2, W.len * 2 + 4, STONE[2], "Cobblestone", { solid = true })
		for k = 0, 3 do
			local pv = -W.len + 4 + k * 8
			vb("VaultPillar", "Block", e * (W.half - 0.6), y0 + H / 2, pv, 1.6, H, 1.6, GOLD_D, "Metal")
			vb("VaultPillarBase", "Block", e * (W.half - 0.6), y0 + 0.5, pv, 2.3, 1, 2.3, STONE[4], "Slate")
			vb("VaultPillarCap", "Block", e * (W.half - 0.6), y0 + H - 0.5, pv, 2.3, 1, 2.3, STONE[4], "Slate")
			vb("VaultPillarBand", "Block", e * (W.half - 0.6), y0 + H * 0.62, pv, 1.9, 0.5, 1.9, GOLD, "Metal", { lod = "fine" })
		end
	end
	vb("VaultBack", "Block", 0, y0 + H / 2, W.len + 1, W.half * 2 + 4, H + 2, 2, STONE[1], "Cobblestone", { solid = true })
	for _, e in { -1, 1 } do
		vb("VaultFront", "Block", e * (W.half / 2 + 2.8), y0 + H / 2, -W.len - 1, W.half - 1.4, H + 2, 2, STONE[1], "Cobblestone", { solid = true })
	end
	vb("VaultFrontTop", "Block", 0, y0 + H - 2.5, -W.len - 1, 8.4, 7, 2, STONE[1], "Cobblestone", { solid = true })
	vb("VaultRoof", "Block", 0, y0 + H + 1, 0, W.half * 2 + 4, 2, W.len * 2 + 4, STONE[4], "Slate", { solid = true })
	-- The great sun on the back wall.
	local sy = y0 + 10
	vb("VaultSun", "Cylinder", 0, sy, W.len - 0.2, 0.6, 7, 7, GOLD, "Metal", { ry = HALF_PI, light = { range = 30, brightness = 0.2, colour = "#ffcf6e" } })
	vb("VaultSunFace", "Cylinder", 0, sy, W.len - 0.5, 0.2, 5, 5, "#ffd84a", "Neon", { ry = HALF_PI })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		local len = if k % 2 == 0 then 3 else 2
		local p = vb("VaultSunRay", "Wedge", math.sin(a) * (3.4 + len / 2), sy + math.cos(a) * (3.4 + len / 2), W.len - 0.3, 0.8, len, 0.3, GOLD, "Metal")
		p.rz = -a
	end
	-- Sun idols either side of the back wall, gold heaped round their feet, braziers.
	for _, e in { -1, 1 } do
		local u = e * (W.half - 3.5)
		vb("IdolBase", "Block", u, y0 + 1, W.len - 2.5, 3, 2, 3, STONE[4], "Slate", { solid = true })
		vb("IdolBody", "Block", u, y0 + 4.5, W.len - 2.5, 2.2, 5, 1.8, GOLD, "Metal", { solid = true })
		vb("IdolHead", "Block", u, y0 + 8, W.len - 2.5, 2.6, 2.2, 2, GOLD, "Metal")
		vb("IdolEyes", "Block", u, y0 + 8.2, W.len - 3.52, 1.6, 0.35, 0.05, "#ff7a2f", "Neon")
		vb("IdolMouth", "Block", u, y0 + 7.4, W.len - 3.52, 1.2, 0.25, 0.05, "#5a3a10", "Metal")
		vb("IdolBelt", "Block", u, y0 + 3.4, W.len - 2.5, 2.4, 0.5, 2, GOLD_D, "Metal")
		vb("IdolChest", "Cylinder", u, y0 + 5.6, W.len - 3.42, 0.1, 1.2, 1.2, "#ffd84a", "Neon", { ry = HALF_PI })
		for _, s2 in { -1, 1 } do
			vb("IdolArm", "Block", u + s2 * 1.45, y0 + 4.8, W.len - 2.7, 0.7, 3.4, 0.8, GOLD, "Metal")
			vb("IdolHand", "Block", u + s2 * 1.45, y0 + 3.0, W.len - 3.0, 0.8, 0.6, 0.9, GOLD_D, "Metal")
			vb("IdolEar", "Block", u + s2 * 1.4, y0 + 8.1, W.len - 2.5, 0.3, 1.1, 0.6, GOLD_D, "Metal")
		end
		vb("IdolBaseTrim", "Block", u, y0 + 2.05, W.len - 2.5, 3.3, 0.3, 3.3, GOLD_D, "Metal")
		for k = 0, 4 do
			local p = vb("IdolRay", "Wedge", u + (k - 2) * 0.6, y0 + 9.4 + (2 - math.abs(k - 2)) * 0.1, W.len - 2.5, 0.4, 1.1, 0.4, GOLD, "Metal")
			p.rz = (k - 2) * -0.35
		end
		for k = 0, 6 do
			local cu = u + (hash(k, 96 + e) - 0.5) * 6
			local cv = W.len - 6 - hash(k, 98 + e) * 6
			local ph = 1 + hash(k, 100) * 0.9
			vb("GoldPile", "Egg", cu, y0 + 0.4, cv, 2.4 + hash(k, 99) * 1.6, ph, 2 + hash(k, 101) * 1.4, GOLD, "Metal", { lod = if k < 3 then "near" else "fine" })
			-- (Coins spilled over its top.)
			vb("GoldCoin", "Cylinder", cu + 0.3, y0 + 0.4 + ph / 2 - 0.05, cv - 0.2, 0.15, 0.8, 0.8, "#ffd84a", "Metal", { lod = "fine", rz = HALF_PI + 0.2 })
			vb("GoldCoin", "Cylinder", cu - 0.4, y0 + 0.4 + ph / 2 - 0.15, cv + 0.3, 0.15, 0.8, 0.8, "#ffd84a", "Metal", { lod = "fine", rz = HALF_PI - 0.3 })
		end
		vb("VaultBrazier", "Cylinder", e * (W.half - 2), y0 + 1.6, -W.len + 3, 3.2, 1.2, 1.2, STONE[4], "Slate", { rz = HALF_PI, solid = true })
		vb("VaultFire", "Ball", e * (W.half - 2), y0 + 3.8, -W.len + 3, 1.6, 1.4, 1.6, "#ff9a2f", "Neon", { light = { range = 20, brightness = 0.32, colour = "#ff9a2f" }, fire = true })
	end
	-- The car's round plinth: gold-rimmed, two steps, a ring of light.
	vb("CarPlinth", "Cylinder", 0, y0 + 0.6, 0, 1.2, 14, 14, STONE[3], "Marble", { rz = HALF_PI, solid = true })
	vb("CarPlinthTop", "Cylinder", 0, y0 + 1.6, 0, 0.8, 12, 12, "#e9dcc0", "Marble", { rz = HALF_PI, solid = true })
	vb("CarPlinthRim", "Cylinder", 0, y0 + 2.02, 0, 0.1, 12.4, 12.4, GOLD, "Metal", { rz = HALF_PI })
	vb("CarPlinthGlow", "Cylinder", 0, y0 + 2.1, 0, 0.06, 11.6, 11.6, "#8f6a2e", "Neon", { rz = HALF_PI, t = 0.4 })
	-- The chest's stand (the chest itself, shut or open: client/IslandTemple).
	vb("ChestStand", "Block", 0, y0 + 0.4, 9.5, 5, 0.8, 3.4, STONE[4], "Slate", { solid = true })
	return out
end

-- The still pieces as spots for client/Farmland (and the preview tools).
function Temple.spots(): { { [string]: any } }
	local out = {}
	local K = Temple.KIMO
	table.insert(out, spotAt(K.x, K.z, "templekimo", kimoPieces))
	local mx, mz = Island.fallsWorld(4, -42)
	table.insert(out, spotAt(mx, mz, "templemouth", mouthPieces))
	local C = Temple.CAVE
	table.insert(out, spotAt(C.x, C.z, "templecave", cavePieces))
	for _, id in Temple.IDS do
		local p = Temple.SPOTS[id]
		table.insert(out, spotAt(p.x, p.z, `templemask{id}`, standPieces(id)))
	end
	local S = Temple.STACK
	table.insert(out, spotAt(S.x, S.z, "templestones", stonePieces))
	local A = Temple.ALTAR
	table.insert(out, spotAt(A.x, A.z, "templealtar", altarPieces))
	local D = Temple.DOOR
	table.insert(out, spotAt(D.x, D.z, "templedoor", doorPieces))
	table.insert(out, spotAt(SH.x, SH.z, "templeshaft", shaftPieces))
	local W = Temple.VAULT
	table.insert(out, spotAt(W.x, W.z, "templevault", vaultPieces))
	local B = Temple.ROW_BEACH
	table.insert(out, spotAt(B.x, B.z, "templerow", rowPieces))
	local M = Temple.ROW_MOORED
	table.insert(out, spotAt(M.x, M.z, "templemoored", mooredPieces))
	return Kit.dressSpots(out)
end

return Temple
