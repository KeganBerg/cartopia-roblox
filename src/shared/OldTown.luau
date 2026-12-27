--!strict
-- The Old Town park in today's Velora where the 1955 mystery starts and where solving it shows
-- (shared/Past, shared/PastMarks): a statue base nobody ever put a statue on, its name scratched off,
-- with Nana June on the bench beside it, and the Starlight Diner across the path, boarded up since
-- 1956. For a player who's solved it the statue's there (Dottie Quill and the Tomorrow, cast in
-- bronze: client/OldTown stands them on it), the diner's open in the neon they picked, the sapling
-- they planted is a giant oak, and their name is still in the cement.
--
-- Every player sees their own: the pieces are drawn from Marks.mine and made again when it changes
-- (client/Farmland: a spot's `version`). Nothing of it shows until the secret's open (Past.OPEN).
-- Plain arithmetic, so the tests and previews can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Past = shared("Past")
local Marks = shared("PastMarks")
local Places = shared("PastPlaces")
local Props = shared("IslandKit")

local OldTown = {}

type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local HALF_PI = math.pi / 2
local box, post, rod = Props.box, Props.post, Props.rod
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)

-- The park: a Metro block's middle in the city, and its lawn's top over the streets.
OldTown.BLOCK = { i = 18, j = 2 }
OldTown.U, OldTown.V = 3230, 9990
OldTown.LAWN = 1.4
-- What stands on it, from its middle (each faces the path along u through the fountain).
OldTown.BASE = { u = -50, v = 50 }
OldTown.DINER = { u = 48, v = 44 }
OldTown.OAK = { u = -52, v = -54 }
-- Nana June on her bench, from the base's middle: { u, v }, facing `turn`.
OldTown.JUNE = { u = 13.4, v = -7.6, turn = math.pi + 0.45 }
-- The plinth's top, over the lawn, and where the bronze stands on it (from the base's middle).
OldTown.TOP = 5.3
OldTown.CAR = { u = 0, v = 1.4 }
OldTown.DOTTIE = { u = -6.2, v = -3.5 }

-- Nana June, and Dottie Quill as she's cast in bronze (client/QuestFolk's looks).
OldTown.LOOKS = {
	june = { skin = "#8d5524", shirt = "#f3e6d0", pants = "#6a5a78", top = "jacket", coat = "#8f7fb8", hair = "bun", hairColour = "#ece8e4", glasses = true, pose = "sit" },
	dottie = { skin = "#a88350", shirt = "#a88350", pants = "#3f2f1c", top = "jacket", coat = "#8f6d3e", hair = "bun", hairColour = "#3f2f1c", pose = "wave" },
}

-- Whether a park tree at (u, v) from the block's middle would be in the way (Metro.furniture).
function OldTown.clear(i: number, j: number, u: number, v: number): boolean
	if not Past.OPEN or i ~= OldTown.BLOCK.i or j ~= OldTown.BLOCK.j then
		return true
	end
	local a, b = math.abs(u), math.abs(v)
	return a > 100 or b > 100 or (u > 0 and v < 0)
end

-- (u, v) from the park's middle in the world: x, y (the lawn's top), z.
function OldTown.world(u: number, v: number): (number, number, number)
	local x, z = Metro.toWorld(OldTown.U + u, OldTown.V + v)
	return x, Metro.Y + OldTown.LAWN, z
end

-- Nana June, sat on her bench: x, y (its foot), z and the yaw she faces.
function OldTown.june(): (number, number, number, number)
	local J = OldTown.JUNE
	local x, y, z = OldTown.world(OldTown.BASE.u + J.u, OldTown.BASE.v + J.v)
	return x, y + 0.32, z, Metro.YAW + J.turn
end
-- Where someone who's just solved it is set down: on the path up to the statue, facing it.
function OldTown.home(): (number, number, number, number)
	local x, y, z = OldTown.world(OldTown.BASE.u, 12)
	return x, y, z, Metro.YAW
end

local function NEAR(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = "near"
	return x
end
local function FINE(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = "fine"
	return x
end
local function BOTH(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = "both"
	return x
end
local function SOLID(e: Extra?): Extra
	local x: Extra = e or {}
	x.lod, x.solid = "both", true
	return x
end
local function words(e: Extra): Extra
	e.noFrame, e.dressed = true, true
	e.ts = "none"
	e.font = "LuckiestGuy"
	e.lod = e.lod or "both"
	return e
end

local PAVE, RIM = "#cfc8bd", "#a79e8d"
local STONE, STONE_DARK = "#d9d0bd", "#b8ae99"
local BRONZE, BRONZE_DARK, BRASS = "#8a6a3f", "#5a452b", "#d9b45a"

-- ---- The statue's base ----------------------------------------------------------------------------

-- A path from the park's own (its edge 6 from the middle) up to v1 of a spot v from the middle.
local function path(out: Out, v: number, v1: number, w: number)
	local v0 = 6.1 - v
	box(out, "ParkPath", "Block", 0, -0.1, (v0 + v1) / 2, w, 0.42, v1 - v0, PAVE, "Pavement", NEAR())
	for _, s in { -1, 1 } do
		box(out, "PathEdge", "Block", s * (w / 2 + 0.2), -0.1, (v0 + v1) / 2, 0.4, 0.56, v1 - v0, RIM, "Concrete", NEAR())
	end
end

local R = 19 -- the paved round it stands on
function OldTown.base(): Out
	local out: Out = {}
	local home = Marks.mine.home
	path(out, OldTown.BASE.v, -R + 0.6, 8)
	post(out, "PlazaRim", 0, -0.4, 0, 0.62, 2 * R + 1.2, RIM, "Concrete", NEAR())
	post(out, "Plaza", 0, -0.4, 0, 0.66, 2 * R, PAVE, "Pavement", BOTH())
	post(out, "PlazaRing", 0, -0.4, 0, 0.69, 2 * R - 5, "#b9ad98", "Brick", NEAR())
	post(out, "PlazaFloor", 0, -0.4, 0, 0.72, 2 * R - 7.4, PAVE, "Pavement", NEAR())
	local Y = 0.32
	-- Two steps, the plinth with a moulding at its foot and its head.
	local W, D = 17.5, 10.5
	local foot = if home then STONE else STONE_DARK
	local body = if home then "#e6dfce" else "#c4baa5"
	box(out, "BaseStep", "Block", 0, Y + 0.3, 0, W + 4, 0.6, D + 4, foot, "Limestone", SOLID())
	box(out, "BaseStep", "Block", 0, Y + 0.85, 0, W + 2, 0.5, D + 2, body, "Limestone", SOLID())
	box(out, "PlinthFoot", "Block", 0, Y + 1.35, 0, W + 0.9, 0.5, D + 0.9, foot, "Limestone", NEAR())
	box(out, "Plinth", "Block", 0, Y + 2.8, 0, W, 3.4, D, body, "Limestone", SOLID())
	box(out, "PlinthNeck", "Block", 0, Y + 4.36, 0, W + 0.6, 0.3, D + 0.6, foot, "Limestone", NEAR())
	box(out, "PlinthHead", "Block", 0, Y + 4.74, 0, W + 1.4, 0.48, D + 1.4, body, "Limestone", SOLID())
	for _, su in { -1, 1 } do
		-- A sunk panel on each end, corner blocks down the edges.
		box(out, "PlinthPanel", "Block", su * (W / 2 + 0.02), Y + 2.9, 0, 0.1, 2.1, D - 3, foot, "Limestone", FINE())
		for _, sv in { -1, 1 } do
			for k = 0, 2 do
				box(out, "PlinthQuoin", "Block", su * (W / 2 - 0.4), Y + 1.95 + k * 0.98, sv * (D / 2 - 0.4), if k % 2 == 0 then 1.5 else 1.1, 0.8, if k % 2 == 0 then 1.1 else 1.5, foot, "Limestone", FINE())
			end
		end
	end
	-- The plaque.
	local f = -D / 2
	box(out, "PlaqueRim", "Block", 0, Y + 2.85, f - 0.1, 11, 2.9, 0.24, if home then BRASS else BRONZE_DARK, "Metal", BOTH())
	if home then
		box(out, "Plaque", "Block", 0, Y + 2.85, f - 0.2, 10.4, 2.4, 0.24, "#4a3a26", "Metal", words({ text = "DOTTIE QUILL\nAND THE TOMORROW, 1955", tc = "#ffe2a0", pad = 0.1 }))
	else
		box(out, "Plaque", "Block", 0, Y + 2.85, f - 0.2, 10.4, 2.4, 0.24, "#6d5a3c", "Metal", NEAR())
		box(out, "PlaqueYear", "Block", 0, Y + 2.2, f - 0.33, 9, 0.85, 0.06, "#6d5a3c", "Metal", words({ text = "VELORA, 1955", tc = "#c9b483", lod = "near", pad = 0 }))
		-- (Where the name was: gouged over and over.)
		box(out, "ScratchPatch", "Block", 0, Y + 3.35, f - 0.31, 8.6, 1, 0.08, "#54452e", "Metal", NEAR())
		for k = 0, 17 do
			local h = Props.hash(k * 7 + 3, 55)
			local g = Props.hash(k * 5 + 1, 56)
			local p = box(out, "Scratch", "Block", -3.6 + k * 0.425, Y + 3.35 + (g - 0.5) * 0.3, f - 0.36 - (k % 3) * 0.012, 1.1 + h * 1.1, 0.07, 0.03, if k % 3 == 0 then "#d8c08c" else "#a58d5e", "Metal", if k % 2 == 0 then NEAR() else FINE())
			p.rz = (if k % 2 == 0 then 0.55 else -0.6) + (h - 0.5) * 0.5
		end
	end
	if home then
		-- Flowers along its foot, a light at each corner of the round.
		for _, sv in { -1, 1 } do
			for k = 0, 9 do
				local u = (k - 4.5) * 1.95
				if sv < 0 and math.abs(u) < 5 then
					continue -- (so the name in the cement can be read)
				end
				box(out, "Leaf", "Ball", u, Y + 0.55, sv * (D / 2 + 2.9), 1.7, 1, 1.3, "#4a7a3a", "Grass", NEAR())
				box(out, "Bloom", "Ball", u, Y + 1.05, sv * (D / 2 + 2.9), 0.9, 0.8, 0.9, ({ "#e5484d", "#f7f1e1", "#f2b632" })[k % 3 + 1], "SmoothPlastic", NEAR())
			end
		end
		for _, su in { -1, 1 } do
			for _, sv in { -1, 1 } do
				local u, v = su * (if sv < 0 then 6.6 else 11.6), if sv < 0 then -13.4 else 9.6
				post(out, "SpotFoot", u, Y, v, 0.5, 1.5, "#2b2f33", "Metal", NEAR())
				local p = box(out, "SpotHead", "Block", u, Y + 0.95, v, 1.2, 0.8, 0.8, "#2b2f33", "Metal", NEAR())
				p.ry, p.rx = math.atan2(-su, -sv), -0.6
				box(out, "SpotGlass", "Ball", u - su * 0.35, Y + 1.25, v - sv * 0.35, 0.7, 0.5, 0.7, "#fff1d0", "Glass", NEAR({ lamp = "#ffe3a8" }))
			end
		end
	else
		-- Bolts that never held anything, stains down the stone, a crack, weeds round the foot.
		for _, su in { -1, 1 } do
			for _, sv in { -1, 1 } do
				post(out, "EmptyBolt", su * 5.2, Y + 4.95, sv * 2.4, 0.5, 0.34, "#6b4a34", "CorrodedMetal", NEAR())
				post(out, "BoltPlate", su * 5.2, Y + 4.95, sv * 2.4, 0.08, 1.1, "#7a5a40", "CorrodedMetal", FINE())
			end
		end
		for k, q in { { -7.6, 2.2 }, { -6.9, 1.4 }, { 6.6, 2.5 }, { 7.5, 1.6 } } do
			box(out, "RustStain", "Block", q[1], Y + 4.45 - q[2] / 2 - 0.25, f - 0.03, 0.35 + (k % 2) * 0.2, q[2], 0.08, "#a08a6c", "Limestone", NEAR())
		end
		local at = { 7.4, Y + 1.6 }
		for k, q in { { 6.9, 2.3 }, { 7.3, 2.9 }, { 6.6, 3.5 }, { 7, 4.2 } } do
			rod(out, "Crack", { at[1], at[2], f - 0.02 }, { q[1], Y + q[2], f - 0.02 }, 0.12 - k * 0.012, "#7d735f", "Limestone", FINE())
			at = { q[1], Y + q[2] }
		end
		for k = 0, 15 do
			local h, g = Props.hash(k, 71), Props.hash(k, 72)
			local side = k % 4
			local along = (h - 0.5) * (if side < 2 then W + 2 else D + 2)
			local u = if side == 0 or side == 1 then along elseif side == 2 then -(W / 2 + 2.3) else W / 2 + 2.3
			local v = if side == 0 then -(D / 2 + 2.3) elseif side == 1 then D / 2 + 2.3 else along
			if side == 0 and math.abs(u) < 5 then
				continue -- (the cement slab's there)
			end
			for b = -1, 1 do
				rod(out, "Weed", { u + b * 0.12, Y, v }, { u + b * 0.5, Y + 0.9 + g * 0.8 - math.abs(b) * 0.3, v + (h - 0.5) * 0.6 }, 0.13, if b == 0 then "#7f8f4a" else "#6d7f42", "Grass", FINE())
			end
		end
	end
	-- The footing's cement in front, poured in 1955.
	local cv = -(D / 2 + 4.1)
	box(out, "OldCement", "Block", 0, Y + 0.08, cv, 8, 0.3, 3.6, "#b3aea4", "Concrete", NEAR())
	if home and Marks.mine.name then
		local p = box(out, "CementName", "Block", 0, Y + 0.235, cv, 7.2, 2.6, 0.05, "#b3aea4", "Concrete", words({ text = Marks.player, tc = "#6a655c", lod = "near", pad = 0.08 }))
		p.rx = HALF_PI
	end
	-- Nana June's bench, turned to look at it.
	Props.bench(out, OldTown.JUNE.u, Y, OldTown.JUNE.v, OldTown.JUNE.turn)
	return out
end

-- ---- The Starlight Diner ----------------------------------------------------------------------------

-- Seventy years of weather on a colour.
local OLD = { ["#d5dde2"] = "#98a09c", ["#c4303a"] = "#7d4c44", ["#b9c4ca"] = "#868d89", ["#c9d2d7"] = "#8f9692", ["#eef3f5"] = "#a3aaa5", ["#4f8a3f"] = "#8a7a4c", ["#a9a08f"] = "#8f8878", ["#8d979d"] = "#777d7a" }
local function shut(p: Piece): Piece?
	if p.n == "Blind" or p.n == "DoorPorthole" or p.n == "ArrowBulb" and Props.hash(math.floor(p.y * 10), math.floor(p.v * 10)) < 0.4 then
		return nil
	end
	if p.m == "Neon" or p.lamp then
		p.c = if p.m == "Glass" then "#7b8a88" else "#5e6a6a"
		p.m, p.lamp = if p.m == "Glass" then "Glass" else "SmoothPlastic", nil
	elseif p.m == "Glass" then
		p.c, p.t = "#2b3130", 0
		p.m = "SmoothPlastic"
	else
		p.c = OLD[p.c] or p.c
	end
	if p.text then
		p.glow = nil
		p.tc = "#8c938c"
		if p.n == "OpenSign" then
			p.text, p.tc = "CLOSED", "#c9bfa4"
		end
	end
	return p
end
function OldTown.diner(): Out
	local out: Out = {}
	local home = Marks.mine.home
	path(out, OldTown.DINER.v, -7.4, 8)
	-- Its forecourt.
	box(out, "Forecourt", "Block", 3.4, -0.12, -3.9, 70, 0.36, 8, PAVE, "Pavement", NEAR())
	box(out, "DinerFloor", "Block", 0, -0.12, 15.3, 58, 0.36, 30, "#b8ae99", "Concrete", BOTH())
	local n = #out
	Places.diner(out)
	if home then
		return out
	end
	local shell = table.move(out, n + 1, #out, 1, {})
	for i = #out, n + 1, -1 do
		out[i] = nil
	end
	for _, p in shell do
		local q = shut(p)
		if q then
			table.insert(out, q)
		end
	end
	-- Boards nailed over every window and the door.
	local PLY = { "#b39468", "#a5865c", "#bea077", "#97794f" }
	local pane = (Places.DINER.room / 2 - 3.6) / 4
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			local c = s * (3.6 + (k + 0.5) * pane)
			for b = 0, 2 do
				local h = Props.hash(k * 3 + b, 90 + s)
				local p = box(out, "WindowBoard", "Block", c + (h - 0.5) * 0.3, 5.5 + b * 2.15, -0.72 - (b % 2) * 0.12, pane - 0.1, 1.75, 0.2, PLY[(k + b * 2 + s) % 4 + 1], "WoodPlanks", BOTH())
				p.rz = (h - 0.5) * 0.09
				for _, e in { -1, 1 } do
					box(out, "BoardNail", "Ball", c + e * (pane / 2 - 0.5), 5.5 + b * 2.15, -0.9, 0.16, 0.16, 0.16, "#4a4f4c", "Metal", FINE())
				end
			end
		end
	end
	box(out, "DoorBoard", "Block", 0, 5.2, -0.5, 6.2, 9.8, 0.3, "#a5865c", "WoodPlanks", SOLID())
	for b, q in { { 3, 0.1 }, { 8.4, -0.12 } } do
		local p = box(out, "DoorBar", "Block", 0, q[1], -0.98 - b * 0.02, 8, 1, 0.24, "#8f7148", "Wood", BOTH())
		p.rz = q[2]
	end
	box(out, "ShutNotice", "Block", 0, 5.8, -0.8, 4.8, 2.7, 0.12, "#efe6d2", "SmoothPlastic", words({ text = "CLOSED\nSINCE 1956", tc = "#8a2f2a", lod = "near", pad = 0.1 }))
	for _, e in { -1, 1 } do
		box(out, "NoticePin", "Ball", e * 2.1, 6.9, -0.9, 0.2, 0.2, 0.2, "#4a4f4c", "Metal", FINE())
	end
	-- Weeds in the forecourt's cracks and along the wall.
	for k = 0, 21 do
		local h, g = Props.hash(k, 81), Props.hash(k, 82)
		local u = (k - 10.5) * 2.6 + (h - 0.5) * 1.6
		if math.abs(u) < 4.4 then
			continue
		end
		for b = -1, 1 do
			rod(out, "Weed", { u + b * 0.14, 0.1, -1 - g * 0.5 }, { u + b * 0.6, 1 + g * 1.1 - math.abs(b) * 0.3, -1.2 - g }, 0.14, if b == 0 then "#7f8f4a" else "#6d7f42", "Grass", FINE())
		end
	end
	return out
end

-- ---- The oak ----------------------------------------------------------------------------------------

function OldTown.oak(): Out
	local out: Out = {}
	if not (Marks.mine.home and Marks.mine.oak) then
		return out
	end
	local S = 3.2
	box(out, "GiantOak", "Model", 0, 0, 0, 1, 1, 1, "#4c7a3a", nil, { tree = "oak", sc = S, ry = 0.6, lod = "both", solid = true })
	-- Roots spreading out from its trunk, and a round of stones with a bench on the path's side.
	for k = 0, 6 do
		local an = k / 7 * math.pi * 2 + 0.3
		local len = 5.6 + Props.hash(k, 61) * 1.8
		rod(out, "OakRoot", { math.sin(an) * 2, 1.5, math.cos(an) * 2 }, { math.sin(an) * len, -0.2, math.cos(an) * len }, 1.25, "#6b4a30", "Wood", NEAR())
	end
	for k = 0, 31 do
		local an = k / 32 * math.pi * 2
		local p = box(out, "RingStone", "Block", math.sin(an) * 10, 0.3, math.cos(an) * 10, 1.86, 0.9 + (k % 3) * 0.08, 1.2, if k % 2 == 0 then STONE else STONE_DARK, "Limestone", NEAR({ solid = true }))
		p.ry = an
	end
	Props.bench(out, -8.5, 0, 14.5, 0)
	Props.bench(out, 8.5, 0, 14.5, 0)
	-- Its plaque on a stone.
	box(out, "OakStone", "Block", 0, 1.1, 13.2, 6.6, 2.6, 1.6, STONE_DARK, "Limestone", NEAR({ solid = true }))
	box(out, "OakPlaqueRim", "Block", 0, 1.3, 14.02, 5.9, 1.9, 0.16, BRASS, "Metal", NEAR())
	local p = box(out, "OakPlaque", "Block", 0, 1.3, 14.1, 5.6, 1.6, 0.16, "#4a3a26", "Metal", words({ text = `PLANTED IN 1955 BY\n{string.upper(Marks.player)}`, tc = "#ffe2a0", lod = "near", pad = 0.08 }))
	p.ry = math.pi
	-- Lanterns on iron crooks round the stones, hung in toward the trunk.
	for k = 0, 5 do
		local an = (k + 0.5) / 6 * math.pi * 2
		local su, sv = math.sin(an), math.cos(an)
		local function at(r: number, y: number): { number }
			return { su * r, y, sv * r }
		end
		post(out, "CrookFoot", su * 11.4, -0.1, sv * 11.4, 0.5, 1.1, "#2b2f33", "Metal", NEAR())
		post(out, "CrookPost", su * 11.4, 0, sv * 11.4, 8.2, 0.36, "#2b2f33", "Metal", SOLID())
		local last = at(11.4, 8.2)
		for q = 1, 5 do
			local t = q / 5 * math.pi
			local now = at(10.3 + math.cos(t) * 1.1, 8.2 + math.sin(t) * 1.1)
			rod(out, "CrookBend", last, now, 0.3, "#2b2f33", "Metal", NEAR())
			last = now
		end
		post(out, "LanternRing", su * 9.2, 7.6, sv * 9.2, 0.75, 0.14, "#2b2f33", "Metal", FINE())
		post(out, "LanternCap", su * 9.2, 7.25, sv * 9.2, 0.4, 1.1, BRONZE, "Metal", NEAR())
		box(out, "OakLantern", "Ball", su * 9.2, 6.6, sv * 9.2, 1.3, 1.6, 1.3, "#fff0c4", "Glass", BOTH({ lamp = "#ffd27a" }))
	end
	return out
end

-- ---- Everything -------------------------------------------------------------------------------------

function OldTown.spots(): { { [string]: any } }
	local list: { { [string]: any } } = {}
	if not Past.OPEN then
		return list
	end
	local function add(kind: string, at: { u: number, v: number }, make: () -> Out)
		local x, y, z = OldTown.world(at.u, at.v)
		table.insert(list, { kind = kind, x = x, y = y + SINK, z = z, yaw = Metro.YAW, make = make, wide = true, close = 300, version = Marks.version, tag = `oldtown:{kind}` })
	end
	add("base", OldTown.BASE, OldTown.base)
	add("diner", OldTown.DINER, OldTown.diner)
	add("oak", OldTown.OAK, OldTown.oak)
	return list
end

-- The diner's room, once it's open again (client/Interiors).
function OldTown.units(): { { [string]: any } }
	if not Past.OPEN then
		return {}
	end
	local x, y, z = OldTown.world(OldTown.DINER.u, OldTown.DINER.v)
	return { { x = x, y = y + 0.1, z = z, yaw = Metro.YAW, w = Places.DINER.room - 0.8, kind = "55starlight", seed = 95481, name = "STARLIGHT DINER", shown = function(): boolean
		return Marks.mine.home
	end } }
end

return OldTown
