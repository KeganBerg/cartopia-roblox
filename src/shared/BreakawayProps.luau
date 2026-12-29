--!strict
-- What stands in the world for the Breakaway (shared/Breakaway): the ditches it leaps in the Farms, the
-- broken bridge it jumps over Coyote Gorge, and the posters by the road that say what it is and how it's
-- beaten. Pieces as shared/QuestProps' (u across, y up, v the way it's going), which stands them.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local B = shared("Breakaway")
local WorldRoute = shared("WorldRoute")

local Props = {}

type Piece = { [string]: any }
type Add = (out: { Piece }, n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?) -> Piece

local HALF_PI = math.pi / 2

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- ---- A ditch ---------------------------------------------------------------------------------------

-- d studs along the way from the ditch's middle to the ground there, over the middle's.
local function ditch(add: Add, P: { Piece }, k: number, y: (d: number) -> number, winter: boolean)
	local half, bank, inside, high = B.DITCH / 2, B.BANK, B.BANK_IN, B.BANK_H
	local W = B.DITCH_HALF * 2
	local earth, wet = if winter then "#e9eff3" else "#7a5b3e", "#5d4430"
	local top, soil = if winter then "Snow" else "Grass", if winter then "Snow" else "Ground"
	local grass, tuft = if winter then "#eef3f6" else "#6f8f3c", if winter then "#b9b08c" else "#7fa043"
	for _, e in { -1, 1 } do
		-- (A wedge is low at its -v end and high at its +v end; turned round, the other way.)
		local crest, foot, mouth = e * half, e * (half + bank), e * (half - inside)
		local rise = y(crest) - y(foot)
		local a = math.atan(rise * -e / bank) -- (the ground's own slope under it, uphill the way it faces)
		add(P, "Bank", "Wedge", 0, (y(crest) + y(foot)) / 2 + high / 2, (crest + foot) / 2, W, high, bank, earth, { m = soil, solid = true, ramp = true, ry = if e < 0 then 0 else math.pi, rx = -a })
		add(P, "BankInside", "Wedge", 0, (y(crest) + y(mouth)) / 2 + high / 2, (crest + mouth) / 2, W, high, inside, wet, { m = "Mud", solid = true, ramp = true, ry = if e < 0 then math.pi else 0 })
		-- Its ends slope away into the field.
		for _, side in { -1, 1 } do
			-- (Long low mounds of the field's own grass, mostly under it, and tufts where the earth meets it.)
			add(P, "BankEnd", "Ball", side * (W / 2 + 0.4), y(crest) - 0.9, crest + e * 2, 13, high * 2.3, bank + inside + 2, grass, { s = "Egg", m = top })
			for j = 1, 6 do
				local h, h2 = hash(k * 31 + j, side * 7 + e + 20), hash(k * 11 + j, side + e * 3 + 40)
				-- (Rooted on the mound itself.)
				local gu, gd = h * 4 - 1, h2 * 9 - 4.5
				local dome = math.sqrt(math.max(0, 1 - (gu / 6.5) ^ 2 - (gd / 11.5) ^ 2)) * high * 1.15
				add(P, "BankGrass", "Block", side * (W / 2 + 0.4 + gu), y(crest) - 0.9 + dome + 0.05, crest + e * (2 + gd), 0.16, 1.3 + h, 0.5, tuft, { m = "Grass", lod = "fine", ry = h2 * 3, rz = (h - 0.5) * 0.6 })
			end
		end
		-- Ruts up over the crest, where it's come before.
		for _, u in { -3.1, 3.1 } do
			add(P, "Rut", "Block", u, (y(crest) + y(foot)) / 2 + high / 2 + 0.05, (crest + foot) / 2, 1.5, 0.08, math.sqrt(bank * bank + high * high) - 0.6, "#3c2c20", { m = "Mud", rx = e * math.atan((high + rise) / bank) })
		end
	end
	-- Clods thrown up on the banks, and tufts along their feet.
	for j = 1, 14 do
		local h, h2 = hash(k * 41 + j, 3), hash(k * 23 + j, 8)
		local e = if j % 2 == 0 then 1 else -1
		local f = 0.15 + h2 * 0.75 -- (up the bank)
		local d = e * (half + bank * (1 - f))
		local u = (h - 0.5) * (W - 3)
		if j <= 8 then
			add(P, "Clod", "Ball", u, y(d) + high * f, d, 0.8 + h2 * 0.9, 0.5 + h2 * 0.3, 0.8 + h * 0.5, if h > 0.5 then "#6b4f35" else "#8a6a4a", { s = "Egg", m = soil, lod = "fine" })
		else
			local foot = e * (half + bank - 0.2 - h2 * 1.2)
			add(P, "FootGrass", "Block", u, y(foot) + 0.55, foot, 0.16, 1.2 + h2 * 0.6, 0.6, tuft, { m = "Grass", lod = "fine", ry = h * 3, rz = (h2 - 0.5) * 0.6 })
		end
	end
	-- The water in the bottom, stones along it and rushes at its ends.
	local wide = (half - inside) * 2
	add(P, "DitchMud", "Block", 0, y(0) - 0.35, 0, W + 5, 0.9, wide + 1, "#46331f", { m = "Mud", solid = true })
	add(P, "DitchWater", "Block", 0, y(0) + 0.14, 0, W + 4, 0.12, wide - 0.6, if winter then "#cfe3ec" else "#5b6f63", { m = if winter then "Ice" else "Glass", t = if winter then 0 else 0.12 })
	for j = 1, 9 do
		local h = hash(k * 17 + j, 5)
		add(P, "DitchStone", "Ball", (j - 5) * 3.6 + h * 1.4, y(0) + 0.15, (if j % 2 == 0 then 1 else -1) * (wide / 2 - 0.5), 0.9 + h, 0.6, 0.8 + h * 0.6, if h > 0.5 then "#8b8477" else "#756f66", { s = "Egg", m = "Slate", lod = "fine" })
	end
	for _, side in { -1, 1 } do
		for j = 1, 6 do
			local h = hash(k * 13 + j, side + 9)
			add(P, "Rush", "Block", side * (W / 2 + 0.6 + h * 1.6), y(0) + 1.5 + h * 0.5, (h - 0.5) * wide + (j - 3.5) * 0.3, 0.14, 3 + h, 0.14, if winter then "#a99a6c" else "#5f7f35", { m = "Grass", lod = "fine", rz = (h - 0.5) * 0.35 })
			if j % 2 == 0 then
				add(P, "RushHead", "Cylinder", side * (W / 2 + 0.6 + h * 1.6), y(0) + 3 + h, (h - 0.5) * wide + (j - 3.5) * 0.3, 0.9, 0.28, 0.28, "#5a3a22", { m = "Fabric", lod = "fine", rz = HALF_PI + (h - 0.5) * 0.35 })
			end
		end
	end
end

-- ---- The broken bridge -----------------------------------------------------------------------------

local WOOD = { "#8a6a48", "#7d5f40", "#967552", "#73563a" }
local OLD = "#5b4430"

-- One end of it, from its foot (d = -R) out to its broken lip, e = -1 the end it jumps from.
local function bridgeEnd(add: Add, P: { Piece }, e: number, base: (d: number) -> number, floor: (d: number) -> number)
	local R, lip, W = B.BRIDGE_REACH, B.GAP / 2, B.BRIDGE_HALF * 2
	local n = 11
	local long = (R - lip) / n
	local function top(d: number): number
		return base(d) + B.deck(d)
	end
	for j = 1, n do
		local a, b = e * (R - (j - 1) * long), e * (R - j * long)
		local ya, yb = top(a), top(b)
		if j == n then
			yb = top(b + e * 0.01)
		end
		local lo, hi = if a < b then a else b, if a < b then b else a
		local yl, yh = if a < b then ya else yb, if a < b then yb else ya
		local tilt = -math.atan((yh - yl) / (hi - lo))
		local run = math.sqrt((yh - yl) ^ 2 + (hi - lo) ^ 2)
		-- The deck's slab, solid, with its planks over it, each its own shade and a little askew.
		add(P, "Deck", "Block", 0, (ya + yb) / 2 - 0.62, (a + b) / 2, W, 0.8, run + 0.5, OLD, { m = "Wood", solid = true, rx = tilt })
		for q = 0, 1 do
			local h = hash(j * 7 + q, e + 3)
			local f = (q + 0.5) / 2
			add(P, "Plank", "Block", (h - 0.5) * 0.7, yl + (yh - yl) * f - 0.12, lo + (hi - lo) * f, W + 0.5 - h, 0.24, run / 2 - 0.16, WOOD[math.floor(h * 4) + 1], { m = "WoodPlanks", solid = true, rx = tilt, ry = (h - 0.5) * 0.02 })
		end
		-- Beams under its sides.
		for _, side in { -1, 1 } do
			add(P, "Beam", "Block", side * (W / 2 - 1.2), (ya + yb) / 2 - 1.5, (a + b) / 2, 0.9, 1.1, run + 0.3, OLD, { m = "Wood", rx = tilt })
		end
		-- Posts down to the ground (or the gorge's wall) with a brace between them, a rail between their tops.
		if j % 3 == 0 then
			local down = floor(b)
			local y = yb - 1.4
			local deep = math.clamp(y - down + 1, 2, 48)
			for _, side in { -1, 1 } do
				add(P, "Pier", "Block", side * (W / 2 - 1.2), y - deep / 2, b, 1.3, deep, 1.3, OLD, { m = "Wood", solid = true })
				add(P, "RailPost", "Block", side * (W / 2 + 0.1), yb + 1.5, b, 0.5, 3.4, 0.5, "#6b4f35", { m = "Wood" })
			end
			if deep > 5 then
				local across = W - 2.4
				for _, s in { -1, 1 } do
					add(P, "Brace", "Block", 0, y - math.min(deep, 16) / 2, b + s * 0.75, math.sqrt(across ^ 2 + math.min(deep, 16) ^ 2) - 1, 0.5, 0.3, OLD, { m = "Wood", rz = s * math.atan(math.min(deep, 16) / across) })
				end
			end
		end
		if j > 2 and j < n - 1 then
			for _, side in { -1, 1 } do
				if hash(j, side + e * 5 + 11) > 0.22 then
					add(P, "Rail", "Block", side * (W / 2 + 0.1), (ya + yb) / 2 + 2.7, (a + b) / 2, 0.3, 0.45, run + 0.1, WOOD[j % 4 + 1], { m = "Wood", rx = tilt })
				end
			end
		end
	end
	-- Its snapped end: planks of every length sticking out over the drop, one hanging down.
	local at, yl = e * lip, top(e * (lip + 0.01))
	for j = 0, 9 do
		local h = hash(j + 40, e + 7)
		local out = 0.6 + h * 2.4
		add(P, "Splinter", "Block", -W / 2 + 1.1 + j * (W - 2.2) / 9, yl - 0.5 - h * 0.25, at - e * out / 2, 1.5, 0.3, out + 0.6, WOOD[math.floor(h * 4) + 1], { m = "WoodPlanks", rx = e * (h * 0.12) })
	end
	add(P, "HangingPlank", "Block", W / 2 - 2.6, yl - 3.1, at - e * 0.5, 1.7, 5, 0.3, WOOD[2], { m = "WoodPlanks", rz = 0.22 })
	add(P, "HangingRope", "Cylinder", W / 2 - 3.4, yl - 1.4, at - e * 0.4, 2.6, 0.16, 0.16, "#c2a878", { m = "Fabric", rz = HALF_PI, lod = "fine" })
end

-- ---- The posters -----------------------------------------------------------------------------------

local RED, DARK = "#b01c12", "#17130f"

local function poster(add: Add, P: { Piece }, winter: boolean)
	for _, u in { -5.2, 5.2 } do
		add(P, "PosterPost", "Block", u, 2.4, 0, 0.7, 14, 0.7, "#6b4f35", { m = "Wood", solid = true })
		add(P, "PosterCap", "Block", u, 9.5, 0, 1, 0.3, 1, "#553d28", { m = "Wood" })
	end
	add(P, "PosterFrame", "Block", 0, 5.7, 0, 11.6, 6.9, 0.5, "#553d28", { m = "WoodPlanks", solid = true })
	for _, side in { -1, 1 } do
		local face: { Piece } = {}
		-- (Its sheet, torn at a corner and nailed at the others; the words over and under the car.)
		add(face, "PosterSheet", "Block", 0, 5.7, -0.29, 10.9, 6.3, 0.08, "#e6eaee", { m = "SmoothPlastic" })
		add(face, "PosterTitle", "Block", 0, 7.86, -0.35, 10.3, 1.5, 0.05, "#e6eaee", { text = "SEEN THIS CAR?", tc = RED, ts = "none", font = "LuckiestGuy", pad = 0.04 })
		add(face, "PosterWords", "Block", 0, 3.98, -0.35, 10.3, 0.82, 0.05, "#e6eaee", { text = "NO DRIVER. NOBODY CAN CATCH IT.", tc = DARK, ts = "none", font = "LuckiestGuy", pad = 0.04 })
		add(face, "PosterHow", "Block", 0, 3.12, -0.35, 10.3, 0.76, 0.05, RED, { text = "KEEP UP UNTIL ITS TANK RUNS DRY!", tc = "#ffffff", ts = "none", font = "LuckiestGuy", pad = 0.1 })
		for _, n in { { -5.2, 8.6 }, { 5.2, 8.6 }, { -5.2, 2.8 }, { 5.2, 2.8 } } do
			add(face, "Nail", "Ball", n[1], n[2], -0.36, 0.22, 0.22, 0.14, "#8d949b", { m = "Metal", lod = "fine" })
		end
		add(face, "PosterPhoto", "Block", 0, 5.62, -0.35, 9.8, 2.44, 0.05, "#4a4650", { photo = { car = B.CAR, color = "#a3170e" } })
		for _, p in face do
			if side > 0 then
				-- (Turned right round for the back.)
				p.u, p.v = -p.u, -p.v
				p.ry = (p.ry or 0) + math.pi
			end
			table.insert(P, p)
		end
	end
	if winter then
		add(P, "PosterSnow", "Block", 0, 9.28, 0, 11.4, 0.3, 0.8, "#eef3f6", { m = "Snow" })
	end
end

-- Where the posters stand: by each place's way (its place, how far along, how far to the side).
Props.POSTERS = {
	{ 1, 700, 34 },
	{ 1, 16400, 34 },
	{ 2, 1500, 34 },
	{ 2, 25300, 34 },
	{ 3, 300, 30 },
	{ 4, 420, 34 },
	{ 5, 500, 34 },
}

export type Group = { id: string, x: number, y: number, z: number, yaw: number, pieces: { Piece } }

function Props.groups(add: Add, winter: boolean): { Group }
	local out: { Group } = {}
	local n = 0
	for k in B.PLACES do
		local w = B.way(k)
		for _, m in w.marks do
			if m.what ~= "leap" and m.what ~= "jump" then
				continue
			end
			local x, y, z, dx, dz = B.at(w, m.s)
			local g: Group = { id = "", x = x, y = y, z = z, yaw = math.atan2(dx, dz), pieces = {} }
			local function floor(d: number): number
				return WorldRoute.ground(x + dx * d, z + dz * d) - y
			end
			if m.what == "leap" then
				n += 1
				g.id = `breakDitch:{n}`
				ditch(add, g.pieces, n, floor, winter)
				table.insert(out, g)
			else
				local function base(d: number): number
					local _, yy = B.at(w, m.s + d)
					return yy - y
				end
				for _, e in { -1, 1 } do
					local h: Group = { id = `breakBridge:{if e < 0 then "jump" else "land"}`, x = x, y = y, z = z, yaw = g.yaw, pieces = {} }
					bridgeEnd(add, h.pieces, e, base, floor)
					table.insert(out, h)
				end
			end
		end
	end
	for i, p in Props.POSTERS do
		local w = B.way(p[1])
		local x, _, z, dx, dz = B.at(w, p[2])
		x, z = x - dz * p[3], z + dx * p[3]
		-- (Square to the road, so it's read coming either way.)
		local g: Group = { id = `breakPoster:{i}`, x = x, y = WorldRoute.ground(x, z), z = z, yaw = math.atan2(dx, dz), pieces = {} }
		poster(add, g.pieces, winter)
		table.insert(out, g)
	end
	return out
end

return Props
