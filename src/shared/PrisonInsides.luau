--!strict
-- Inside Blackgull's other buildings (shared/PrisonPlaces has their outsides): the canteen, the library
-- and the infirmary beside it, the plate shop, the control room and the warden's house. Pieces in the
-- island's own frame with their real heights; client/Farmland builds each once you're close. (Cell
-- Block C's inside is shared/PrisonRooms.) Plain arithmetic, for the tests and previews too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Gull = shared("Blackgull")
local Kit = shared("PrisonKit")
local Prison = shared("Prison")
local Fit = shared("PrisonFittings")
local Windows = shared("PrisonWindows")

local Insides = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash
local HALF_PI = math.pi / 2
local TOP = Gull.TOP
local FLOOR = TOP + 0.35 -- every floor's top
Insides.FLOOR = FLOOR
local IRON, STEEL, CREAM = Kit.IRON, Kit.STEEL, Kit.CREAM
local PAPER = "#c4b793" -- (cream itself glares white under these lamps, Studio 2026-12-28)
local WOOD, WOOD_D = "#8a6440", "#5f452e"

-- The buildings' shells (shared/PrisonPlaces draws them from outside; their windows show in here too).
Insides.SHELLS = {
	canteen = { u = -140, v = 14, w = 96, d = 82, y = TOP, h = 26, c = "#7f8a83", floors = 1, first = 12, step = 14, win = { 7, 9 }, lit = 0.45, seed = 2, bay = 14, doors = { { side = "s", a = -26, w = 12, h = 13 } },
		look = function(side: string): string
			return if side == "n" then "blind" else "open" -- (the kitchen's hatch and shelves)
		end },
	library = { u = -132, v = -116, w = 134, d = 62, y = TOP, h = 40, c = Kit.TAN, floors = 2, first = 9, step = 17, win = { 5, 8 }, lit = 0.3, seed = 3, bay = 13, doors = { { side = "s", a = -36, w = 11, h = 13 }, { side = "s", a = 36, w = 11, h = 13 } },
		look = function(side: string, u: number, v: number, floor: number): string
			-- (Upstairs all are open: shared/PrisonWindows. Below, bookcases and cupboards stand at some.)
			if floor > 0 or side == "s" then
				return "open"
			elseif side == "n" then
				return if u > -128 and math.abs(u + 100) >= 6.5 then "open" else "blind"
			end
			return if side == "e" and math.abs(v + 116) > 8 then "open" else "blind"
		end },
	plates = { u = 48, v = -124, w = 112, d = 62, y = TOP, h = 26, c = Kit.GREYBRICK, floors = 1, first = 13, step = 14, win = { 8, 9 }, lit = 0.5, seed = 4, bay = 16, doors = { { side = "s", a = 0, w = 16, h = 15 } },
		look = function(side: string, u: number, v: number): string
			if side == "s" then
				return if u < 64 then "open" else "blind"
			elseif side == "n" then
				return "blind"
			end
			return if math.abs(v + 124) > (if side == "e" then 8 else 4) and not (side == "w" and v > -116) then "open" else "blind"
		end },
	control = { u = 166, v = -124, w = 72, d = 66, y = TOP, h = 36, c = "#88909a", floors = 1, first = 9, step = 16, win = { 5, 7 }, lit = 0.6, seed = 5, bay = 13, doors = { { side = "s", a = -14, w = 10, h = 12 } }, band = { y = TOP + 26, h = 8, inset = 9.4 },
		look = function(side: string, u: number, v: number): string
			if side == "s" then
				return if u < 164 or u > 178 then "open" else "blind"
			end
			return if side == "w" and v < -140 then "open" else "blind"
		end },
	house = { u = 300, v = 70, w = 44, d = 36, y = TOP, h = 24, c = "#a08a76", floors = 1, first = 9, step = 14, win = { 5, 8 }, lit = 0.8, seed = 8, bay = 12, plain = true, doors = { { side = "w", a = 0, w = 7, h = 11 } },
		look = function(side: string, u: number): string
			return if side == "e" or (side == "n" and math.abs(u - 300) > 6) then "open" else "blind"
		end },
}

-- What the prompts are at (the island's frame, y the world's).
Insides.GRATE = { u = -1, y = FLOOR, v = -112 } -- where you climb out from between the walls
Insides.LINE = { u = 48, y = FLOOR, v = -127 } -- the press line's desk
Insides.LOCK_DOOR = { u = 184, y = FLOOR, v = -152.6 } -- the door to the Lockdown corridor
Insides.PORTRAIT = { u = 318.58, y = FLOOR + 13.4, v = 70 }

local LAMP = { colour = "#ffd79a", range = 40, brightness = 1.1 }

-- A room's floor, skirting, dado and ceiling inside a shell (u0..u1, v0..v1 its walls' inner faces).
local function dress(out: Out, u0: number, u1: number, v0: number, v1: number, high: number, floor: string, m: string, wall: string, low: string, doors: { { side: string, a: number, w: number, h: number } }, shell: any)
	local holes = Kit.holes(shell)
	local u, v, w, d = (u0 + u1) / 2, (v0 + v1) / 2, u1 - u0, v1 - v0
	box(out, "RoomFloor", "Block", u, FLOOR - 0.5, v, w, 1, d, floor, m, { solid = true })
	box(out, "RoomCeiling", "Block", u, FLOOR + high + 0.3, v, w, 0.6, d, "#c9c6ba", "Concrete", { solid = true })
	for _, side in { "s", "n", "e", "w" } do
		local along = side == "s" or side == "n"
		local long = if along then w else d
		-- (In lengths between its doorways.)
		local cuts = {}
		for _, q in doors do
			if q.side == side then
				table.insert(cuts, q)
			end
		end
		table.sort(cuts, function(a, b)
			return a.a < b.a
		end)
		local function strip(a0: number, a1: number, y0: number, y1: number, c: string, thick: number, n: string)
			if a1 - a0 < 0.1 then
				return
			end
			local a, r = (a0 + a1) / 2, thick / 2 + (if n == "RoomRail" then 0.05 else 0)
			if along then
				box(out, n, "Block", a, (y0 + y1) / 2, if side == "s" then v1 - r else v0 + r, a1 - a0, y1 - y0, thick, c, "Concrete")
			else
				box(out, n, "Block", if side == "e" then u1 - r else u0 + r, (y0 + y1) / 2, a, thick, y1 - y0, a1 - a0, c, "Concrete")
			end
		end
		local mid = if along then u else v
		local from = mid - long / 2
		for k = 1, #cuts + 1 do
			local q = cuts[k]
			local to = if q then q.a - q.w / 2 else mid + long / 2
			for _, r in Kit.cut(from, to, FLOOR, FLOOR + high, holes[side]) do
				strip(r[1], r[2], r[3], r[4], wall, 0.3, "RoomWall")
			end
			strip(from, to, FLOOR, FLOOR + 4.6, low, 0.5, "RoomDado")
			strip(from + 0.05, to - 0.05, FLOOR + 4.6, FLOOR + 5, IRON, 0.6, "RoomRail")
			strip(from, to, FLOOR, FLOOR + 0.8, IRON, 0.7, "RoomSkirting")
			if q then
				strip(q.a - q.w / 2, q.a + q.w / 2, TOP + q.h, FLOOR + high, wall, 0.3, "RoomWall")
				from = q.a + q.w / 2
			end
		end
	end
end
-- A lamp hanging on its chain.
local function lamp(out: Out, u: number, v: number, high: number, drop: number, lit: boolean?)
	local y = FLOOR + high - drop
	rod(out, "LampChain", { u, FLOOR + high, v }, { u, y + 1, v }, 0.2, IRON, "Metal")
	post(out, "LampShade", u, y, v, 1, 4.4, "#2f5f50", "Metal")
	box(out, "LampBulb", "Ball", u, y - 0.1, v, 1.5, 1.5, 1.5, "#ffe2a8", "Neon", if lit == false then nil else { light = LAMP })
end
local function board(out: Out, text: string, u: number, y: number, v: number, w: number, h: number, ry: number, c: string, tc: string)
	box(out, "WallBoardFrame", "Block", u, y, v, w + 0.6, h + 0.6, 0.2, WOOD_D, "Wood", { ry = ry })
	local o = 0.14
	box(out, "WallBoard", "Block", u - math.sin(ry) * o, y, v - math.cos(ry) * o, w, h, 0.2, c, "SmoothPlastic", { ry = ry, text = text, tc = tc, ts = "none", pad = 0.1 })
end
local function chair(out: Out, u: number, v: number, turn: number, c: string)
	local list: Out = {}
	box(list, "ChairSeat", "Block", 0, FLOOR + 2.1, 0, 2.2, 0.35, 2.2, c, "Wood")
	box(list, "ChairBack", "Block", 0, FLOOR + 3.9, -1, 2.1, 1.5, 0.3, c, "Wood")
	for _, a in { -1, 1 } do
		box(list, "ChairPost", "Block", a * 0.95, FLOOR + 2.4, -1, 0.3, 4.6, 0.36, WOOD_D, "Wood")
		box(list, "ChairLeg", "Block", a * 0.95, FLOOR + 1, 0.95, 0.3, 2, 0.3, WOOD_D, "Wood")
	end
	Kit.place(out, list, u, v, turn)
end

-- A banker's lamp: a brass foot and stem, a long green glass shade, its light under it. `along` v or u.
local function bankers(out: Out, u: number, y: number, v: number, along: boolean, light: any?)
	local ry = if along then HALF_PI else 0
	post(out, "LampFoot", u, y, v, 0.22, 1.5, "#c9a24a", "Metal", { lod = "near" })
	post(out, "LampFootRing", u, y + 0.2, v, 0.2, 0.9, "#a8843a", "Metal", { lod = "fine" })
	post(out, "LampStem", u, y + 0.3, v, 1.8, 0.2, "#c9a24a", "Metal", { lod = "near" })
	box(out, "LampShade", "Cylinder", u, y + 2.35, v, 2.8, 1.15, 1.15, "#1f6b48", "SmoothPlastic", { lod = "near", ry = ry })
	box(out, "LampShadeRim", "Block", u, y + 1.86, v, 2.84, 0.12, 1.2, "#c9a24a", "Metal", { lod = "near", ry = ry })
	box(out, "LampTube", "Block", u, y + 1.76, v, 2.3, 0.14, 0.5, "#ffe2a8", "Neon", { lod = "near", ry = ry, light = light })
	for _, s in { -1, 1 } do
		box(out, "LampCap", "Cylinder", u + (if along then 0 else s * 1.44), y + 2.35, v + (if along then s * 1.44 else 0), 0.12, 1.2, 1.2, "#c9a24a", "Metal", { lod = "near", ry = ry })
	end
	box(out, "LampFinial", "Ball", u, y + 3, v, 0.3, 0.3, 0.3, "#c9a24a", "Metal", { lod = "fine" })
end

-- ---- The canteen ----------------------------------------------------------------------------------------------

function Insides.canteen(): Out
	local out: Out = {}
	local u0, u1, v0, v1 = -186, -94, -25, 53
	local H = 22
	dress(out, u0, u1, v0, v1, H, "#8b8f86", "Marble", "#c9cdb8", "#5f8a78", { { side = "s", a = -166, w = 12, h = 13 } }, Insides.SHELLS.canteen)
	-- (A chequered floor.)
	for a = 0, 11 do
		for b = 0, 9 do
			if (a + b) % 2 == 0 then
				box(out, "FloorTile", "Block", u0 + 4 + a * 7.6, FLOOR + 0.02, v0 + 4 + b * 7.6, 7.5, 0.06, 7.5, "#6f7c74", "Marble", { lod = "near" })
			end
		end
	end
	for a = 0, 2 do
		for b = 0, 1 do
			lamp(out, -168 + a * 28, 2 + b * 30, H, 4)
		end
	end
	-- Five long tables with benches, trays laid on some.
	for a = 0, 1 do
		for b = 0, 2 do
			if not (a == 0 and b == 2) then
				local u, v = -158 + a * 38, 4 + b * 16
				box(out, "TableTop", "Block", u, FLOOR + 3.2, v, 28, 0.5, 4.6, "#a9875f", "Wood", { solid = true })
				box(out, "TableEdge", "Block", u, FLOOR + 3.15, v, 28.3, 0.3, 4.9, STEEL, "Metal")
				for _, s in { -1, 1 } do
					box(out, "TableLeg", "Block", u + s * 11, FLOOR + 1.5, v, 0.7, 3, 3.8, IRON, "Metal")
					box(out, "BenchTop", "Block", u, FLOOR + 1.9, v + s * 4.4, 28, 0.4, 1.9, "#8f6f4c", "Wood", { solid = true })
					for _, q in { -1, 1 } do
						box(out, "BenchLeg", "Block", u + q * 11, FLOOR + 0.9, v + s * 4.4, 0.6, 1.8, 1.6, IRON, "Metal")
					end
				end
				for k = 0, 3 do
					if hash(a * 7 + b * 3 + k, 11) > 0.35 then
						local tu, tv = u - 10 + k * 6.6, v + (if k % 2 == 0 then 1.1 else -1.1)
						box(out, "Tray", "Block", tu, FLOOR + 3.55, tv, 2.8, 0.18, 2, "#87929a", "Metal", { lod = "near" })
						post(out, "Bowl", tu - 0.7, FLOOR + 3.6, tv, 0.4, 1, "#c4bda6", "SmoothPlastic", { lod = "near" })
						post(out, "Mug", tu + 0.8, FLOOR + 3.6, tv + 0.3, 0.7, 0.6, "#a3abb0", "Metal", { lod = "near" })
						box(out, "Spoon", "Block", tu + 0.7, FLOOR + 3.68, tv - 0.5, 1, 0.06, 0.2, STEEL, "Metal", { lod = "fine" })
					end
				end
			end
		end
	end
	-- The serving hatch along the back, its shutters up, pans and ladles behind it.
	box(out, "HatchCounter", "Block", -140, FLOOR + 2, v0 + 8, 62, 4, 4, "#7f9a8c", "Metal", { solid = true })
	box(out, "HatchTop", "Block", -140, FLOOR + 4.15, v0 + 8, 63, 0.4, 5, STEEL, "Metal", { solid = true })
	for _, u in { -171, -140, -109 } do
		box(out, "HatchPost", "Block", u, FLOOR + 8, v0 + 7, 1.2, 8, 1.2, "#7f9a8c", "Metal")
	end
	box(out, "HatchHead", "Block", -140, FLOOR + 14.4, v0 + 7, 63.4, 5, 1.6, "#7f9a8c", "Metal")
	for k = 0, 2 do
		box(out, "HatchRoll", "Cylinder", -140, FLOOR + 11.6 - k * 0.5, v0 + 7, 61, 1, 1, "#5f7a6c", "Metal", { lod = "near" })
	end
	board(out, "TODAY: FISH. TOMORROW: FISH.", -140, FLOOR + 14.4, v0 + 8, 40, 2.8, math.pi, "#1f2b26", "#f4ead0")
	for k = 0, 5 do
		local u = -164 + k * 9.6
		box(out, "ServingPan", "Block", u, FLOOR + 4.6, v0 + 8, 6, 0.7, 3.4, "#c6ced3", "Metal", { lod = "near" })
		box(out, "ServingFood", "Egg", u, FLOOR + 4.95, v0 + 8, 5.2, 0.8, 2.8, ({ "#b98a4a", "#7f9a4f", "#d8c9a0", "#a8542f", "#c9a24a", "#8f9a5f" })[k + 1], "Sand", { lod = "near" })
		rod(out, "Ladle", { u + 1.2, FLOOR + 5, v0 + 8 }, { u + 2.6, FLOOR + 7, v0 + 9 }, 0.2, STEEL, "Metal", { lod = "fine" })
	end
	-- The kitchen: a range with pots, a shelf of loaves.
	box(out, "Range", "Block", -124, FLOOR + 2, v0 + 2.4, 18, 4, 3.8, "#2f363d", "Metal", { solid = true })
	for k = 0, 2 do
		post(out, "Pot", -130 + k * 6, FLOOR + 4, v0 + 2.4, 2 + k % 2, 3.4, if k == 1 then "#b8763f" else STEEL, "Metal", { lod = "near" })
		post(out, "PotLid", -130 + k * 6, FLOOR + 6 + k % 2, v0 + 2.4, 0.3, 3.6, STEEL, "Metal", { lod = "near" })
		box(out, "OvenDoor", "Block", -130 + k * 6, FLOOR + 2, v0 + 4.4, 5, 3, 0.2, "#3d464e", "Metal", { lod = "near" })
		box(out, "OvenGlow", "Block", -130 + k * 6, FLOOR + 1.4, v0 + 4.55, 3, 0.5, 0.1, "#ff9a4a", "Neon", { lod = "near" })
	end
	for h = 0, 1 do
		box(out, "BreadShelf", "Block", -158, FLOOR + 7 + h * 3, v0 + 1.6, 22, 0.3, 2.4, WOOD, "Wood")
		for k = 0, 5 do
			if not (h == 0 and k == 3) then
				box(out, "Loaf", "Egg", -166.6 + k * 3.5, FLOOR + 8 + h * 3, v0 + 1.7, 3, 1.7, 1.8, if k % 2 == 0 then "#c98a4a" else "#b97a3c", "SmoothPlastic", { lod = "near" })
			end
		end
	end
	board(out, "NO SECONDS", u0 + 0.6, FLOOR + 19.2, 14, 14, 2.6, -HALF_PI, "#8a2f34", CREAM)
	board(out, "CLEAN YOUR PLATE", u1 - 0.6, FLOOR + 19.2, 14, 20, 2.6, HALF_PI, "#2f5f50", CREAM)
	Fit.windows(out, Insides.SHELLS.canteen)
	Fit.clock(out, -140, FLOOR + 19.4, v1 - 0.5, math.pi)
	-- A stand of clean trays by the hatch, a tea urn on its table, a mop left out.
	box(out, "TrayStand", "Block", -180, FLOOR + 1.6, -10, 5, 3.2, 4, "#46606e", "Metal", { solid = true })
	for k = 0, 7 do
		box(out, "TrayPile", "Block", -180 + (hash(k, 4) - 0.5) * 0.3, FLOOR + 3.32 + k * 0.24, -10, 3.2, 0.18, 2.4, if k % 2 == 0 then "#87929a" else "#737e86", "Metal", { ry = (hash(k, 5) - 0.5) * 0.12 })
	end
	box(out, "UrnTable", "Block", -181, FLOOR + 3, 4, 5, 0.4, 9, WOOD, "Wood", { solid = true })
	for _, q in { -3.8, 3.8 } do
		box(out, "UrnTableLeg", "Block", -181, FLOOR + 1.4, 4 + q, 4, 2.8, 0.4, WOOD_D, "Wood")
	end
	post(out, "Urn", -181.4, FLOOR + 3.2, 2, 3.2, 2.4, "#c6ced3", "Metal")
	post(out, "UrnBand", -181.4, FLOOR + 3.6, 2, 0.3, 2.5, "#c9a24a", "Metal")
	post(out, "UrnLid", -181.4, FLOOR + 6.4, 2, 0.4, 2.1, "#c9a24a", "Metal")
	box(out, "UrnKnob", "Ball", -181.4, FLOOR + 7, 2, 0.5, 0.5, 0.5, IRON, "SmoothPlastic")
	box(out, "UrnTap", "Block", -179.9, FLOOR + 4, 2, 0.8, 0.3, 0.3, "#c9a24a", "Metal")
	for k = 0, 5 do
		post(out, "UrnMug", -180.2 - (k % 2) * 1.2, FLOOR + 3.2, 4.4 + math.floor(k / 2) * 1.2, 0.8, 0.8, "#8f9aa0", "Metal")
	end
	Fit.mop(out, -100, FLOOR, 40, 0.6)
	post(out, "SlopBin", u1 - 4, FLOOR, v1 - 5, 4.4, 3.4, "#4f7a66", "Metal", { solid = true })
	post(out, "SlopLid", u1 - 4, FLOOR + 4.4, v1 - 5, 0.4, 3.7, STEEL, "Metal")
	return out
end

-- ---- The library, and visiting ----------------------------------------------------------------------------------

local BOOKS = { "#a8432f", "#3f6f8f", "#4f8a5a", "#c9a24a", "#6d4f7a", "#8a5f3f", "#2f5f6f", "#b8763f" }
local function shelves(out: Out, u: number, v: number, w: number, turn: number, seed: number)
	local list: Out = {}
	box(list, "BookcaseBack", "Block", 0, FLOOR + 6, 0, w, 12, 0.4, WOOD_D, "Wood", { solid = true })
	for _, s in { -1, 1 } do
		box(list, "BookcaseSide", "Block", s * (w / 2), FLOOR + 6, 0.9, 0.5, 12, 2.4, WOOD, "Wood", { solid = true })
	end
	box(list, "BookcaseTop", "Block", 0, FLOOR + 12.2, 0.9, w + 1, 0.6, 2.8, WOOD, "Wood")
	for k = 0, 3 do
		box(list, "Bookshelf", "Block", 0, FLOOR + 0.6 + k * 2.9, 1, w, 0.3, 2.2, WOOD, "Wood", { solid = k == 0 })
		-- (Books in runs of a colour, a gap or a leaning one here and there.)
		local a = -w / 2 + 0.5
		local n = 0
		while a < w / 2 - 1.2 do
			n += 1
			local r = hash(seed * 40 + k * 13 + n, 21)
			local long = 0.9 + r * 1.6
			if r > 0.14 then
				local h = 1.6 + hash(seed + n, k + 3) * 0.7
				box(list, "Books", "Block", a + long / 2, FLOOR + 0.75 + k * 2.9 + h / 2, 1, long - 0.08, h, 1.5, BOOKS[(n + k * 3 + seed) % #BOOKS + 1], "Fabric", { lod = "near" })
				box(list, "BookBand", "Block", a + long / 2, FLOOR + 0.75 + k * 2.9 + h * 0.75, 1.78, long - 0.2, 0.14, 0.06, "#e9d9a0", "SmoothPlastic", { lod = "fine" })
			end
			a += long
		end
	end
	Kit.place(out, list, u, v, turn)
end

function Insides.library(): Out
	local out: Out = {}
	local u0, u1, v0, v1 = -197, -133, -145, -87
	local H = 20
	dress(out, u0, u1, v0, v1, H, "#6f4f36", "WoodPlanks", "#cdbd98", "#6b4a32", { { side = "s", a = -168, w = 11, h = 13 } }, Insides.SHELLS.library)
	for a = 0, 1 do
		for b = 0, 1 do
			lamp(out, -182 + a * 32, -130 + b * 26, H, 6)
		end
	end
	for k = 0, 3 do
		shelves(out, -188.6 + k * 15.6, v0 + 0.8, 14.6, 0, k + 1)
	end
	for k = 0, 1 do
		shelves(out, u0 + 0.8, -128 + k * 17, 15.4, HALF_PI, k + 6)
		shelves(out, u1 - 0.8, -128 + k * 17, 15.4, -HALF_PI, k + 9)
	end
	-- Reading tables under green lamps.
	for _, u in { -178, -152 } do
		box(out, "ReadingTable", "Block", u, FLOOR + 3.1, -120, 14, 0.5, 7, "#7a5636", "Wood", { solid = true })
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(out, "ReadingLeg", "Block", u + a * 6.2, FLOOR + 1.5, -120 + b * 2.8, 0.6, 3, 0.6, WOOD_D, "Wood")
			end
			chair(out, u + a * 3.4, -114.6, math.pi, "#7a5636")
			chair(out, u + a * 3.4, -125.4, 0, "#7a5636")
		end
		bankers(out, u, FLOOR + 3.35, -120, false)
		for k = -1, 1, 2 do
			box(out, "OpenBook", "Block", u + k * 3.6, FLOOR + 3.45, -121.6, 1.3, 0.16, 1.7, PAPER, "SmoothPlastic", { lod = "near", rz = 0.12 })
			box(out, "OpenBook", "Block", u + k * 3.6 + 1.25, FLOOR + 3.45, -121.6, 1.3, 0.16, 1.7, PAPER, "SmoothPlastic", { lod = "near", rz = -0.12 })
		end
	end
	-- The visiting booths by the door: a counter, glass between, telephones.
	box(out, "BoothCounter", "Block", -146, FLOOR + 3, -99, 22, 0.5, 4, "#7a5636", "Wood", { solid = true })
	box(out, "BoothFront", "Block", -146, FLOOR + 1.4, -99, 22, 2.8, 0.5, WOOD_D, "Wood", { solid = true })
	box(out, "BoothGlass", "Block", -146, FLOOR + 6, -99, 22, 5.4, 0.16, "#bfe0ea", "SmoothPlastic", { t = 0.65 })
	for k = 0, 3 do
		box(out, "BoothSide", "Block", -157 + k * 7.33, FLOOR + 6, -99, 0.4, 6, 4.2, WOOD, "Wood", { solid = true })
		if k < 3 then
			for _, s in { -1, 1 } do
				box(out, "BoothPhone", "Block", -156.58 + k * 7.33, FLOOR + 5.4, -99 + s * 1.5, 0.5, 1.8, 0.5, "#1d2530", "SmoothPlastic", { lod = "near" })
				post(out, "BoothStool", -153.3 + k * 7.33, FLOOR, -99 + s * 4, 2.2, 1.8, IRON, "Metal", { lod = "near" })
			end
		end
	end
	Fit.windows(out, Insides.SHELLS.library, function(u)
		return u < u1
	end)
	-- A long rug under the tables, a card index, newspapers on their poles.
	box(out, "LibraryRug", "Block", -165, FLOOR + 0.05, -120, 44, 0.1, 17, "#2f5f50", "Fabric")
	box(out, "RugBorder", "Block", -165, FLOOR + 0.08, -120, 42, 0.1, 15, "#c9a24a", "Fabric")
	box(out, "RugInner", "Block", -165, FLOOR + 0.11, -120, 41.2, 0.1, 14.2, "#2f5f50", "Fabric")
	do
		local list: Out = {}
		box(list, "CardIndex", "Block", 0, FLOOR + 3.1, 0, 9, 3.8, 2.8, "#7a5636", "Wood", { solid = true })
		box(list, "CardIndexTop", "Block", 0, FLOOR + 5.15, 0, 9.5, 0.4, 3.2, WOOD_D, "Wood")
		for _, s in { -1, 1 } do
			box(list, "CardIndexLeg", "Block", s * 4, FLOOR + 0.6, 0, 0.6, 1.2, 2.4, WOOD_D, "Wood")
		end
		for a = 0, 4 do
			for b = 0, 2 do
				box(list, "CardDrawer", "Block", -3.5 + a * 1.75, FLOOR + 1.95 + b * 1.16, 1.44, 1.6, 1, 0.14, "#8a6440", "Wood")
				box(list, "CardPull", "Block", -3.5 + a * 1.75, FLOOR + 1.9 + b * 1.16, 1.56, 0.6, 0.26, 0.14, "#c9a24a", "Metal", { lod = "fine" })
			end
		end
		Kit.place(out, list, -182, v1 - 2.2, math.pi)
	end
	for k = 0, 2 do
		rod(out, "PaperPole", { -159.4, FLOOR + 4 + k * 1.7, -89.2 }, { -152.6, FLOOR + 4 + k * 1.7, -89.2 }, 0.24, WOOD_D, "Wood")
		box(out, "Newspaper", "Block", -156, FLOOR + 3.3 + k * 1.7, -89.3 - k * 0.1, 5.4, 1.5, 0.12, if k == 1 then "#b5ac92" else PAPER, "SmoothPlastic")
		box(out, "NewsHeadline", "Block", -156, FLOOR + 3.76 + k * 1.7, -89.4 - k * 0.1, 4.4, 0.3, 0.06, "#2a2f35", "SmoothPlastic", { lod = "fine" })
	end
	for _, s in { -1, 1 } do
		box(out, "PaperRack", "Block", -156 + s * 3.6, FLOOR + 4.4, -88.8, 0.4, 8.8, 1.4, WOOD, "Wood")
	end
	board(out, "SHHH!", -165, FLOOR + 15.6, v0 + 0.38, 12, 3, math.pi, "#234a3c", CREAM)
	-- A globe and a wheeled ladder.
	post(out, "GlobeStand", -140, FLOOR, -106, 2.4, 0.5, WOOD_D, "Wood")
	box(out, "Globe", "Ball", -140, FLOOR + 3.8, -106, 3, 3, 3, "#3f7f9f", "SmoothPlastic")
	return out
end

-- ---- The infirmary ------------------------------------------------------------------------------------------------

function Insides.infirmary(): Out
	local out: Out = {}
	local u0, u1, v0, v1 = -131, -67, -145, -87
	local H = 20
	box(out, "PartyWall", "Block", -132, FLOOR + 10, -116, 2, 21, 58, "#b9b5a4", "Concrete", { solid = true })
	dress(out, u0, u1, v0, v1, H, "#a9b5b0", "Marble", "#e4e6dc", "#7fb0a8", { { side = "s", a = -96, w = 11, h = 13 } }, Insides.SHELLS.library)
	for a = 0, 1 do
		for b = 0, 1 do
			lamp(out, -115 + a * 32, -130 + b * 26, H, 6)
		end
	end
	-- Six iron beds with curtains on rails.
	for side = 0, 1 do
		for k = 0, 2 do
			local u = -120 + k * 20
			local v = if side == 0 then v0 + 7 else v1 - 7
			if side == 1 and k == 1 then
				continue
			end
			local s = if side == 0 then -1 else 1
			box(out, "BedMattress", "Block", u, FLOOR + 2.6, v, 6, 1, 11, "#f1f0ea", "Fabric", { solid = true })
			box(out, "BedBlanket", "Block", u, FLOOR + 2.8, v - s * 2.4, 6.2, 0.9, 6, "#a83a38", "Fabric")
			box(out, "BedFold", "Block", u, FLOOR + 3.26, v + s * 0.9, 6.2, 0.2, 1.2, "#f7f6f0", "Fabric")
			box(out, "BedPillow", "Egg", u, FLOOR + 3.5, v + s * 4, 4, 1, 2.2, "#ffffff", "Fabric")
			for _, e in { -1, 1 } do
				for _, a in { -1, 1 } do
					box(out, "BedPost", "Block", u + a * 3, FLOOR + 2.4, v + e * 5.6, 0.35, 4.8, 0.35, "#dfe6e6", "Metal")
				end
				box(out, "BedRail", "Block", u, FLOOR + 4.6, v + e * 5.6, 6, 0.35, 0.35, "#dfe6e6", "Metal")
				box(out, "BedRail", "Block", u, FLOOR + 3.4, v + e * 5.6, 6, 0.25, 0.25, "#dfe6e6", "Metal", { lod = "near" })
			end
			box(out, "CurtainRail", "Block", u + 7, FLOOR + 11, v, 0.25, 0.25, 13, STEEL, "Metal", { lod = "near" })
			for _, e in { -1, 1 } do
				-- (Hung from the ceiling.)
				rod(out, "RailHanger", { u + 7, FLOOR + H, v + e * 5.8 }, { u + 7, FLOOR + 11, v + e * 5.8 }, 0.22, STEEL, "Metal", { lod = "near" })
				post(out, "RailRose", u + 7, FLOOR + H - 0.3, v + e * 5.8, 0.3, 0.9, STEEL, "Metal", { lod = "near" })
			end
			for q = 0, 5 do
				box(out, "Curtain", "Block", u + 7 + (q % 2) * 0.35, FLOOR + 6.4, v + s * (1.4 + q * 0.88), 0.4, 9, 1, if q % 2 == 0 then "#bfe0d8" else "#aed4cb", "Fabric", { lod = "near" })
			end
			box(out, "BedChart", "Block", u, FLOOR + 3.6, v - s * 5.85, 2, 1.4, 0.12, PAPER, "SmoothPlastic", { lod = "near" })
		end
	end
	-- The medicine cabinet, scales, an eye chart.
	box(out, "Cabinet", "Block", u1 - 1.6, FLOOR + 6, -116, 2.6, 11, 9, "#eef1ee", "Metal", { solid = true })
	for h = 0, 2 do
		box(out, "CabinetShelf", "Block", u1 - 3, FLOOR + 3 + h * 3, -116, 0.6, 0.2, 8.4, STEEL, "Metal", { lod = "near" })
		for k = 0, 5 do
			post(out, "PillBottle", u1 - 3, FLOOR + 3.1 + h * 3, -119.4 + k * 1.35, 1.2 + (k % 3) * 0.3, 0.8, ({ "#b8763f", "#3f8f6f", "#3f6fa8", "#e8e4d6" })[(k + h) % 4 + 1], "SmoothPlastic", { lod = "near" })
		end
	end
	box(out, "CabinetCross", "Block", u1 - 2.95, FLOOR + 12.4, -116, 0.1, 1.8, 0.6, "#c43f3a", "SmoothPlastic")
	box(out, "CabinetCross", "Block", u1 - 2.95, FLOOR + 12.4, -116, 0.1, 0.6, 1.8, "#c43f3a", "SmoothPlastic")
	-- (One card, its rows getting smaller with the same gap between them.)
	box(out, "EyeFrame", "Block", -100, FLOOR + 10.2, v0 + 0.33, 7.2, 8.2, 0.1, WOOD_D, "Wood", { lod = "near" })
	box(out, "EyeCard", "Block", -100, FLOOR + 10.2, v0 + 0.42, 6.6, 7.6, 0.1, "#c9c7ba", "SmoothPlastic", { lod = "near" })
	do
		local top = FLOOR + 13.6
		for i, t in { "E", "G U L", "L S A T", "E M Y C H" } do
			local h = ({ 2.3, 1.6, 1.2, 0.9 })[i]
			box(out, "EyeChart", "Block", -100, top - h / 2, v0 + 0.5, 6, h, 0.1, "#c9c7ba", "SmoothPlastic", { lod = "near", t = 1, ry = math.pi, text = t, tc = "#1d2530", ts = "none", pad = 0.02, noFrame = true, dressed = true })
			top -= h + 0.27
		end
	end
	box(out, "ScaleBase", "Block", -74, FLOOR + 0.4, -96, 3, 0.7, 4, "#dfe6e6", "Metal")
	post(out, "ScaleStem", -74, FLOOR + 0.7, -97.4, 6, 0.5, "#dfe6e6", "Metal")
	for a = 0, 7 do
		for b = 0, 7 do
			if (a + b) % 2 == 0 then
				box(out, "FloorTile", "Block", u0 + 4 + a * 8, FLOOR + 0.02, v0 + 3.6 + b * 7.25, 7.9, 0.06, 7.15, "#8fa39c", "Marble")
			end
		end
	end
	Fit.windows(out, Insides.SHELLS.library, function(u)
		return u > u0
	end)
	-- The doctor's desk under a green lamp, a screen, a wheelchair, drips by the beds, a basin, and the
	-- one patient who's never been seen.
	Fit.desk(out, -92, FLOOR, -117, 0, 13, "#6d8f88", "#a9875f")
	chair(out, -92, -121, 0, "#5f7a72")
	bankers(out, -88, FLOOR + 3.5, -117, false)
	box(out, "DoctorNotes", "Block", -92.4, FLOOR + 3.6, -117.4, 2, 0.12, 2.6, PAPER, "SmoothPlastic", { ry = 0.15 })
	box(out, "DoctorPen", "Block", -91, FLOOR + 3.62, -117.4, 0.14, 0.12, 1.4, "#1d2530", "SmoothPlastic", { lod = "fine", ry = 0.5 })
	post(out, "DoctorJar", -96.6, FLOOR + 3.52, -116.4, 1.7, 1.1, "#bfe0d8", "SmoothPlastic")
	post(out, "DoctorJarLid", -96.6, FLOOR + 5.2, -116.4, 0.24, 1.2, STEEL, "Metal")
	Fit.screen(out, -112, FLOOR, -116, 0.25)
	Fit.wheelchair(out, -78, FLOOR, -106, -0.7)
	Fit.skeleton(out, -127.6, FLOOR, -115, HALF_PI)
	Fit.basin(out, u0 + 0.4, FLOOR, -106, HALF_PI)
	for _, u in { -115.6, -95.6, -75.6 } do
		post(out, "DripStand", u, FLOOR + 0.3, v0 + 2.6, 8.4, 0.22, "#dfe6e6", "Metal")
		post(out, "DripFoot", u, FLOOR, v0 + 2.6, 0.3, 1.9, "#dfe6e6", "Metal")
		box(out, "DripArm", "Block", u, FLOOR + 8.6, v0 + 2.6, 1.6, 0.2, 0.2, "#dfe6e6", "Metal")
		box(out, "DripBag", "Block", u + 0.7, FLOOR + 7.6, v0 + 2.6, 0.9, 1.5, 0.4, "#9fd0e0", "SmoothPlastic")
		rod(out, "DripTube", { u + 0.7, FLOOR + 6.9, v0 + 2.6 }, { u - 1.6, FLOOR + 3.6, v0 + 4 }, 0.1, "#cfe6ec", "SmoothPlastic", { lod = "fine" })
	end
	board(out, "WASH YOUR HANDS", u0 + 0.7, FLOOR + 12.6, -106, 9, 2, -HALF_PI, "#3f7f78", CREAM)
	box(out, "ScaleBar", "Block", -74, FLOOR + 6.8, -97.4, 3.4, 0.4, 0.5, "#dfe6e6", "Metal")
	return out
end

-- ---- The plate shop --------------------------------------------------------------------------------------------------

local LINE_V = -143
Insides.PRESS_AT = { 21, 39, 57, 75 } -- each machine's u, in the order they stand on the line
-- One of the four machines, about its place on the floor.
local function press(out: Out, u: number, k: number)
	local P = Prison.PRESSES[k]
	local c = P.colour
	for _, s in { -1, 1 } do
		box(out, "PressColumn", "Block", u + s * 5, FLOOR + 6, LINE_V, 2.2, 12, 7, c, "Metal", { solid = true })
		box(out, "PressFoot", "Block", u + s * 5, FLOOR + 0.6, LINE_V, 3, 1.2, 8, IRON, "Metal")
		for q = 0, 2 do
			box(out, "PressBolt", "Ball", u + s * 5, FLOOR + 3 + q * 3.4, LINE_V + 3.55, 0.6, 0.6, 0.6, STEEL, "Metal", { lod = "fine" })
		end
	end
	box(out, "PressHead", "Block", u, FLOOR + 13.4, LINE_V, 13, 4, 8, c, "Metal", { solid = true })
	box(out, "PressBed", "Block", u, FLOOR + 1.6, LINE_V, 8, 3.2, 7, "#4b5863", "Metal", { solid = true })
	post(out, "PressRam", u, FLOOR + 8.4, LINE_V, 3.4, 2.4, STEEL, "Metal")
	if P.id == "bend" then
		box(out, "PressTool", "Wedge", u, FLOOR + 7.4, LINE_V, 7, 2, 4, STEEL, "Metal", { rx = math.pi })
	elseif P.id == "turn" then
		post(out, "PressTurntable", u, FLOOR + 3.2, LINE_V, 0.6, 6.8, "#c6ced3", "Metal")
		post(out, "PressTool", u, FLOOR + 7.4, LINE_V, 1, 4, "#1d2530", "SmoothPlastic")
	elseif P.id == "cut" then
		box(out, "PressTool", "Block", u, FLOOR + 7.4, LINE_V, 7, 2.4, 0.4, "#dfe6ea", "Metal", { rz = 0.14 })
	else
		box(out, "PressTool", "Block", u, FLOOR + 7.4, LINE_V, 5, 2, 5, "#c9a24a", "Metal")
	end
	box(out, "PressName", "Block", u, FLOOR + 13.4, LINE_V + 4.1, 11, 2.8, 0.2, "#39434d", "Metal", { ry = math.pi, text = P.name, tc = CREAM, ts = "none", pad = 0.08 })
	box(out, "PressLight", "Ball", u, FLOOR + 16, LINE_V + 2, 1.3, 1.3, 1.3, "#ffcb6e", "Neon")
end

function Insides.plateShop(): Out
	local out: Out = {}
	local u0, u1, v0, v1 = -6, 102, -153, -95
	local H = 24
	dress(out, u0, u1, v0, v1, H, "#5d646a", "Concrete", "#b4bab4", "#566a78", { { side = "s", a = 48, w = 16, h = 15 } }, Insides.SHELLS.plates)
	for a = 0, 3 do
		for b = 0, 1 do
			lamp(out, 8 + a * 27, -134 + b * 26, H, 4, (a + b) % 2 == 0)
		end
	end
	for k, u in Insides.PRESS_AT do
		press(out, u, k)
	end
	-- The belt running through them, with a panel on it.
	box(out, "BeltFrame", "Block", 48, FLOOR + 2.4, LINE_V, 92, 1.2, 5, "#3d464e", "Metal", { solid = true })
	box(out, "Belt", "Block", 48, FLOOR + 3.15, LINE_V, 91, 0.4, 4.2, "#202427", "Fabric")
	for k = 0, 22 do
		box(out, "BeltSlat", "Block", 4 + k * 4, FLOOR + 3.38, LINE_V, 0.3, 0.1, 4.2, "#3d464e", "Metal", { lod = "fine" })
	end
	for k = 0, 5 do
		box(out, "BeltLeg", "Block", 4 + k * 17.6, FLOOR + 1, LINE_V + 2.2, 0.8, 2, 0.8, IRON, "Metal")
	end
	box(out, "BlankSheet", "Block", 8, FLOOR + 3.6, LINE_V, 6, 0.24, 3.8, "#dfe6ea", "Metal")
	-- The desk the line's run from, the sketch pinned on it.
	local L = Insides.LINE
	box(out, "LineDesk", "Block", L.u, FLOOR + 1.7, L.v - 4, 12, 3.4, 3.4, "#46606e", "Metal", { solid = true })
	box(out, "LineDeskTop", "Block", L.u, FLOOR + 3.6, L.v - 3.8, 12.4, 0.4, 4, "#5d7a8a", "Metal", { rx = 0.14 })
	for k = 0, 3 do
		post(out, "LineButton", L.u + 1.4 + k * 1.3, FLOOR + 3.7, L.v - 3.8, 0.34, 0.9, Prison.PRESSES[k + 1].colour, "SmoothPlastic", { lod = "near" })
	end
	box(out, "LineSketch", "Block", L.u - 3, FLOOR + 3.86, L.v - 3.7, 4.4, 0.08, 3, "#2a5a86", "SmoothPlastic", { lod = "near", rx = 0.14 })
	for k = 0, 2 do
		box(out, "SketchLine", "Block", L.u - 3, FLOOR + 3.94 + (k - 1) * 0.11, L.v - 3.7 - (k - 1) * 0.8, 3.4, 0.06, 0.12, "#dfeffc", "SmoothPlastic", { lod = "fine", rx = 0.14 })
	end
	-- The grating out from between the walls.
	local G = Insides.GRATE
	box(out, "GrateHole", "Block", u0 + 0.54, FLOOR + 3.6, G.v, 0.4, 7, 5.6, "#07090b", "SmoothPlastic")
	for k = -2, 2 do
		box(out, "GrateBar", "Block", u0 + 1.4, FLOOR + 0.3, G.v + k * 1.1 + 4.6, 0.3, 0.3, 0.3, IRON, "Metal", { lod = "fine" })
	end
	local g = box(out, "GrateCover", "Block", u0 + 1.7, FLOOR + 3.2, G.v + 6.4, 0.4, 6.8, 5.4, "#3d464e", "DiamondPlate")
	g.rz = 0.16
	for _, s in { -1, 1 } do
		box(out, "GrateFrame", "Block", u0 + 0.7, FLOOR + 3.6 + s * 3.7, G.v, 0.8, 0.6, 6.8, IRON, "Metal")
		box(out, "GrateFrame", "Block", u0 + 0.7, FLOOR + 3.6, G.v + s * 3.1, 0.8, 7.6, 0.6, IRON, "Metal")
	end
	-- Racks of finished plates.
	local names = { "BG 1021", "FOG 40", "TIDE 3", "GULL 7", "SEA 88", "BG 2204", "HORN 22", "ROCK 5", "WAVE 9", "BG 313" }
	for r = 0, 1 do
		local u = 74 + r * 16
		box(out, "RackBack", "Block", u, FLOOR + 6, v1 - 1.2, 15, 11, 0.3, "#4b5863", "Metal", { solid = true })
		for h = 0, 3 do
			box(out, "RackShelf", "Block", u, FLOOR + 1.2 + h * 2.9, v1 - 2, 15, 0.25, 1.86, STEEL, "Metal", { lod = "near" })
			for k = 0, 2 do
				local n = names[(r * 5 + h * 3 + k) % #names + 1]
				-- (Two places are left free behind the plate on its stand: shared/PrisonStashes.)
				if not (r == 0 and h == 1 and k == 1) and not (h == 0 and k == 2 - r * 2) then
					local yellow = (r + h + k) % 3 == 0
					box(out, "RackPlate", "Block", u - 4.8 + k * 4.8, FLOOR + 2.4 + h * 2.9, v1 - 1.9, 4.4, 2, 0.16, if yellow then "#d9b23a" else "#e8e4d6", "Metal", { lod = "near", rx = -0.12, text = n, tc = "#1d2530", ts = "none", pad = 0.12, noFrame = true, dressed = true })
				end
			end
		end
	end
	for k = 0, 3 do
		box(out, "SheetStack", "Block", 14, FLOOR + 0.4 + k * 0.5, -101 + (k % 2) * 0.4, 12, 0.36, 8, if k % 2 == 0 then "#c6ced3" else "#aab4ba", "Metal", { solid = k == 0, ry = (k % 2) * 0.04 })
	end
	-- A striped walkway round the line, a bench of tools, trolleys.
	for k = 0, 21 do
		box(out, "FloorStripe", "Block", 5 + k * 4.2, FLOOR + 0.03, LINE_V + 7, 2.6, 0.06, 0.7, "#d9b23a", "SmoothPlastic", { lod = "near", ry = 0.5 })
	end
	for k = 0, 1 do
		local u = 24 + k * 50
		box(out, "TrolleyTop", "Block", u, FLOOR + 2.6, -116, 9, 0.4, 5, "#3a6c8a", "Metal", { solid = true })
		box(out, "TrolleyShelf", "Block", u, FLOOR + 1.1, -116, 8.6, 0.3, 4.6, "#3a6c8a", "Metal")
		for _, a in { -1, 1 } do
			rod(out, "TrolleyHandle", { u + 4.4, FLOOR + 2.6, -116 + a * 2.2 }, { u + 5.6, FLOOR + 4.6, -116 + a * 2.2 }, 0.3, STEEL, "Metal")
			for _, b in { -1, 1 } do
				box(out, "TrolleyPost", "Block", u + b * 4.1, FLOOR + 1.7, -116 + a * 2.2, 0.3, 2, 0.3, STEEL, "Metal")
				box(out, "TrolleyWheel", "Cylinder", u + b * 3.8, FLOOR + 0.5, -116 + a * 2.2, 0.4, 1, 1, "#1d2530", "SmoothPlastic", { ry = HALF_PI })
			end
		end
		rod(out, "TrolleyHandle", { u + 5.6, FLOOR + 4.6, -118.2 }, { u + 5.6, FLOOR + 4.6, -113.8 }, 0.3, STEEL, "Metal")
		for q = 0, 3 do
			box(out, "TrolleySheet", "Block", u - 0.4, FLOOR + 2.95 + q * 0.22, -116, 7, 0.18, 4, if q % 2 == 0 then "#c6ced3" else "#aab4ba", "Metal", { lod = "near", ry = (q % 2) * 0.05 })
		end
	end
	Fit.windows(out, Insides.SHELLS.plates)
	-- The bench side: a bench with its vice, a grinder, steel cupboards, crates of blanks.
	Fit.bench(out, 27, FLOOR, v1 - 3, math.pi, 15)
	Fit.grinder(out, 14, FLOOR, -119, HALF_PI)
	Fit.cupboard(out, u1 - 1.9, FLOOR, -113, -HALF_PI, "#5d7a8a")
	Fit.cupboard(out, u1 - 1.9, FLOOR, -106.4, -HALF_PI, "#5d7a8a")
	Kit.crate(out, 97, FLOOR, -132, 5, 0.1 - HALF_PI, "BLANKS")
	Kit.crate(out, 97.4, FLOOR, -126.4, 4.4, -0.12 - HALF_PI, "BLANKS")
	Kit.crate(out, 97, FLOOR + 5, -131.6, 3.8, 0.24 - HALF_PI, "BLANKS")
	-- A crane on a rail over the line, a sheet of steel in its hook; pipes across the ceiling.
	box(out, "CraneRail", "Block", 48, FLOOR + 22.6, -124, 104, 1, 1.2, "#d9b23a", "Metal")
	for k = 0, 5 do
		box(out, "CraneBracket", "Block", 3 + k * 18, FLOOR + 23.6, -124, 0.8, 1.2, 1.8, IRON, "Metal")
	end
	-- (Its trolley and load, which sway: shared/PrisonLife.)
	for k, q in { { -106, "#8a4a38" }, { -103.6, STEEL } } do
		rod(out, "CeilingPipe", { u0 + 0.4, FLOOR + 22.8 - k * 0.2, q[1] :: number }, { u1 - 0.4, FLOOR + 22.8 - k * 0.2, q[1] :: number }, 0.9, q[2] :: string, "Metal")
	end
	-- The working bay, marked out on the floor.
	for _, s in { -1, 1 } do
		box(out, "BayLine", "Block", 48, FLOOR + 0.03, -118 + s * 9, 34, 0.06, 0.5, "#d9d5c6", "SmoothPlastic")
		box(out, "BayLine", "Block", 48 + s * 17, FLOOR + 0.03, -118, 0.5, 0.06, 18.5, "#d9d5c6", "SmoothPlastic")
	end
	board(out, "MIND YOUR FINGERS", 48, FLOOR + 21.2, v0 + 0.38, 34, 3.4, math.pi, "#2b3036", "#ffcf4a")
	return out
end

-- ---- The control room --------------------------------------------------------------------------------------------------

function Insides.control(): Out
	local out: Out = {}
	local u0, u1, v0, v1 = 132, 200, -155, -93
	local H = 20
	dress(out, u0, u1, v0, v1, H, "#59646c", "Concrete", "#a9b8b4", "#4a6470", { { side = "s", a = 152, w = 10, h = 12 } }, Insides.SHELLS.control)
	for a = 0, 1 do
		for b = 0, 1 do
			lamp(out, 150 + a * 32, -138 + b * 28, H, 5)
		end
	end
	-- A curved bank of screens showing the yard, the cells, the sea; a map of the island over it.
	for k = -2, 2 do
		local a = k * 0.3
		local u, v = 152 + math.sin(a) * 26, -118 - math.cos(a) * 26
		local list: Out = {}
		box(list, "Console", "Block", 0, FLOOR + 1.8, 0, 7.6, 3.6, 3.6, "#46606e", "Metal", { solid = true })
		box(list, "ConsoleTop", "Block", 0, FLOOR + 3.8, 0.6, 7.72, 0.4, 3, "#5d7a8a", "Metal", { rx = 0.2 })
		for q = 0, 4 do
			post(list, "ConsoleKnob", -2.8 + q * 1.4, FLOOR + 3.9, 0.9, 0.4, 0.7, ({ "#c43f3a", "#d9b23a", "#57d16b", "#e8e4d6", "#3f8fd0" })[(q + k + 2) % 5 + 1], "SmoothPlastic", { lod = "near" })
		end
		for h = 0, 1 do
			box(list, "ScreenCase", "Block", 0, FLOOR + 6.4 + h * 4.4, -0.8, 7, 4.2, 3, "#2f3d47", "Metal")
			local scene = (k + 2 + h * 2) % 3
			box(list, "Screen", "Block", 0, FLOOR + 6.4 + h * 4.4, 0.75, 5.8, 3.2, 0.12, if scene == 0 then "#2f6f66" elseif scene == 1 then "#36586f" else "#4f6a52", "Neon", { t = 0.1 })
			-- (What each shows, in a few light lines.)
			if scene == 0 then
				box(list, "ScreenWall", "Block", 0, FLOOR + 5.8 + h * 4.4, 0.86, 5.6, 0.5, 0.05, "#a8e6d8", "Neon", { lod = "near" })
				box(list, "ScreenTower", "Block", -1.6, FLOOR + 6.7 + h * 4.4, 0.86, 0.7, 2, 0.05, "#a8e6d8", "Neon", { lod = "near" })
				box(list, "ScreenRoof", "Block", -1.6, FLOOR + 7.7 + h * 4.4, 0.86, 1.2, 0.3, 0.05, "#a8e6d8", "Neon", { lod = "near" })
			elseif scene == 1 then
				for q = 0, 2 do
					box(list, "ScreenWave", "Block", -1.2 + q * 1.2, FLOOR + 5.6 + q * 0.7 + h * 4.4, 0.86, 2.6, 0.2, 0.05, "#bfe0f0", "Neon", { lod = "near" })
				end
			else
				for q = -3, 3 do
					box(list, "ScreenBar", "Block", q * 0.75, FLOOR + 6.4 + h * 4.4, 0.86, 0.16, 2.8, 0.05, "#d8f0c0", "Neon", { lod = "near" })
				end
			end
		end
		Kit.place(out, list, u, v, -a)
		chair(out, 152 + math.sin(a) * 18, -118 - math.cos(a) * 18, math.pi - a, "#3d464e")
	end
	Fit.windows(out, Insides.SHELLS.control)
	-- The watch officer's table: the island in little, its towers flagged, under the room's middle lamps.
	do
		local mu, mv = 172, -116
		box(out, "PlotTable", "Block", mu, FLOOR + 2.8, mv, 16, 0.6, 12, "#46606e", "Metal", { solid = true })
		box(out, "PlotSea", "Block", mu, FLOOR + 3.16, mv, 15, 0.16, 11, "#28586f", "SmoothPlastic")
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(out, "PlotLeg", "Block", mu + a * 7, FLOOR + 1.3, mv + b * 5, 0.7, 2.6, 0.7, IRON, "Metal")
			end
			box(out, "PlotRim", "Block", mu, FLOOR + 3.3, mv + a * 5.9, 16.2, 0.5, 0.4, WOOD_D, "Wood")
			box(out, "PlotRim", "Block", mu + a * 7.9, FLOOR + 3.3, mv, 0.4, 0.5, 11.6, WOOD_D, "Wood")
		end
		box(out, "PlotIsle", "Egg", mu, FLOOR + 3.24, mv, 11, 0.7, 8.6, "#5d7850", "Grass")
		box(out, "PlotYard", "Block", mu, FLOOR + 3.6, mv, 6.4, 0.14, 5, "#8d938f", "Concrete")
		for _, q in { { 0.8, -0.2, 2.9, 1, 1, "#8b7468" }, { -1.9, 0.4, 1.4, 0.5, 1.2, "#7f8a83" }, { -1.7, -1.7, 1.9, 0.7, 0.9, Kit.TAN }, { 0.6, -1.8, 1.6, 0.5, 0.9, Kit.GREYBRICK }, { 2.3, -1.8, 1, 0.7, 0.9, "#88909a" } } do
			box(out, "PlotBlock", "Block", mu + (q[1] :: number), FLOOR + 3.67 + (q[4] :: number) / 2, mv + (q[2] :: number), q[3] :: number, q[4] :: number, q[5] :: number, q[6] :: string, "Concrete")
		end
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(out, "PlotTower", "Block", mu + a * 3.2, FLOOR + 4.2, mv + b * 2.5, 0.5, 1.2, 0.5, Kit.STONE, "Concrete")
				post(out, "PlotPin", mu + a * 3.2, FLOOR + 4.8, mv + b * 2.5, 0.9, 0.08, STEEL, "Metal", { lod = "fine" })
				box(out, "PlotFlag", "Block", mu + a * 3.2 + 0.32, FLOOR + 5.5, mv + b * 2.5, 0.6, 0.4, 0.06, "#c43f3a", "Fabric", { lod = "fine" })
			end
			box(out, "PlotWall", "Block", mu, FLOOR + 3.86, mv + a * 2.5, 6.4, 0.5, 0.2, Kit.STONE, "Concrete")
			box(out, "PlotWall", "Block", mu + a * 3.2, FLOOR + 3.86, mv, 0.2, 0.5, 5, Kit.STONE, "Concrete")
		end
		for k = 0, 1 do
			rod(out, "RolledChart", { mu - 6.6 + k * 0.8, FLOOR + 3.55, mv + 1.6 }, { mu - 6.4 + k * 0.9, FLOOR + 3.55, mv + 5 }, 0.6, if k == 0 then PAPER else "#b5ac92", "SmoothPlastic")
		end
	end
	-- Files, a cupboard, the clock, a run of cable trunking, a mat round the screens.
	for k = 0, 2 do
		Fit.cabinet(out, u0 + 2.4, FLOOR, -130 + k * 3.7, HALF_PI, "#5f7480")
	end
	Fit.cupboard(out, u0 + 2.1, FLOOR, -97.4, HALF_PI, "#5f7480")
	Fit.clock(out, 166, FLOOR + 16.4, v1 - 0.5, math.pi)
	box(out, "FloorMat", "Block", 152, FLOOR + 0.04, -134.5, 32, 0.08, 9, "#3a444c", "Fabric")
	for k = 0, 1 do
		box(out, "CableTray", "Block", 166, FLOOR + 18.4 - k * 0.9, v0 + 1, 67, 0.5, 1.2, if k == 0 then "#6d7f86" else IRON, "Metal")
	end
	for _, u in { 140, 152, 164 } do
		box(out, "CableDrop", "Block", u, FLOOR + 15.3, v0 + 0.7, 0.8, 5.6, 0.5, "#6d7f86", "Metal")
	end
	-- The map of the island on the west wall.
	box(out, "MapBoard", "Block", u0 + 0.42, FLOOR + 11, -108, 0.3, 9, 14, "#1f3a4a", "SmoothPlastic")
	box(out, "MapIsle", "Egg", u0 + 0.62, FLOOR + 11, -108, 0.3, 7, 10, "#5d7850", "SmoothPlastic", { lod = "near" })
	for _, q in { { 1.4, -1 }, { -1, 1.5 }, { -1.6, -1.8 }, { 1.2, 1.8 }, { 0, 0 } } do
		box(out, "MapPlace", "Block", u0 + 0.82, FLOOR + 11 + q[1], -108 + q[2], 0.2, 1, 1.4, CREAM, "SmoothPlastic", { lod = "near" })
	end
	-- The steel door to the Lockdown corridor, striped, a lamp over it.
	local D = Insides.LOCK_DOOR
	box(out, "LockDoor", "Block", D.u, FLOOR + 6, v0 + 0.7, 11, 12, 0.8, "#8f3f38", "Metal", { solid = true })
	for k = 0, 4 do
		box(out, "LockDoorRib", "Block", D.u, FLOOR + 1.4 + k * 2.4, v0 + 1.2, 10.6, 0.4, 0.3, "#a04a40", "Metal", { lod = "near" })
	end
	for _, s in { -1, 1 } do
		box(out, "LockDoorPost", "Block", D.u + s * 6.2, FLOOR + 6.4, v0 + 1, 1.4, 12.8, 1.8, "#3d5663", "Metal", { solid = true })
		for k = 0, 4 do
			box(out, "LockDoorHazard", "Block", D.u + s * 6.2, FLOOR + 1.6 + k * 2.5, v0 + 1.95, 1.2, 0.9, 0.1, "#d9b23a", "SmoothPlastic", { lod = "near", rz = 0.5 })
		end
	end
	box(out, "LockDoorHead", "Block", D.u, FLOOR + 13.8, v0 + 1, 13.8, 2.6, 1.8, "#3d5663", "Metal", { ry = math.pi, text = "LOCKDOWN", tc = "#ff8a6a", ts = "none", pad = 0.1 })
	box(out, "LockDoorLamp", "Ball", D.u, FLOOR + 16.4, v0 + 1.4, 1.6, 1.6, 1.6, "#ff5a4a", "Neon", { light = { colour = "#ff5a4a", range = 18, brightness = 1 } })
	-- The big switchgear on the east wall, a rack of keys, a tea trolley.
	for k = 0, 2 do
		local v = -138 + k * 10
		box(out, "Switchgear", "Block", u1 - 2, FLOOR + 5, v, 3, 10, 9, "#6d7f86", "Metal", { solid = true })
		for q = 0, 1 do
			box(out, "GearDial", "Cylinder", u1 - 3.6, FLOOR + 7.4, v - 2 + q * 4, 0.2, 2.4, 2.4, PAPER, "SmoothPlastic", { lod = "near" })
			box(out, "GearNeedle", "Block", u1 - 3.75, FLOOR + 7.7, v - 2 + q * 4, 0.08, 1, 0.16, "#c43f3a", "SmoothPlastic", { lod = "near", rx = (k + q) * 0.7 - 1 })
			rod(out, "GearLever", { u1 - 3.5, FLOOR + 3, v - 2 + q * 4 }, { u1 - 4.6, FLOOR + 4.6, v - 2 + q * 4 }, 0.3, "#c43f3a", "Metal", { lod = "near" })
		end
	end
	box(out, "KeyRack", "Block", 170, FLOOR + 8, v1 - 0.8, 12, 5, 0.4, WOOD_D, "Wood")
	for k = 0, 9 do
		box(out, "RackKey", "Block", 165 + (k % 5) * 2.4, FLOOR + 9 - math.floor(k / 5) * 2.2, v1 - 1.1, 0.3, 1.3, 0.12, "#d9b23a", "Metal", { lod = "near" })
	end
	box(out, "TeaTable", "Block", 188, FLOOR + 3, v1 - 4, 9, 0.4, 4, WOOD, "Wood", { solid = true })
	for _, a in { -1, 1 } do
		box(out, "TeaTableLeg", "Block", 188 + a * 4, FLOOR + 1.5, v1 - 4, 0.5, 3, 3.6, WOOD_D, "Wood")
	end
	box(out, "TeaPot", "Egg", 190, FLOOR + 4.1, v1 - 4.4, 1.9, 1.7, 1.6, "#3f7f9f", "SmoothPlastic", { lod = "near" })
	rod(out, "TeaSpout", { 190.8, FLOOR + 4, v1 - 4.4 }, { 191.8, FLOOR + 4.8, v1 - 4.4 }, 0.35, "#3f7f9f", "SmoothPlastic", { lod = "near" })
	box(out, "TeaLid", "Egg", 190, FLOOR + 4.95, v1 - 4.4, 1.1, 0.4, 1, "#356f8c", "SmoothPlastic", { lod = "near" })
	box(out, "TeaLidKnob", "Ball", 190, FLOOR + 5.25, v1 - 4.4, 0.34, 0.34, 0.34, "#d9b23a", "Metal", { lod = "near" })
	rod(out, "TeaHandle", { 189.2, FLOOR + 4.7, v1 - 4.4 }, { 188.4, FLOOR + 4.5, v1 - 4.4 }, 0.24, "#3f7f9f", "SmoothPlastic", { lod = "near" })
	rod(out, "TeaHandle", { 188.4, FLOOR + 4.5, v1 - 4.4 }, { 188.5, FLOOR + 3.8, v1 - 4.4 }, 0.24, "#3f7f9f", "SmoothPlastic", { lod = "near" })
	rod(out, "TeaHandle", { 188.5, FLOOR + 3.8, v1 - 4.4 }, { 189.25, FLOOR + 3.6, v1 - 4.4 }, 0.24, "#3f7f9f", "SmoothPlastic", { lod = "near" })
	for k = 0, 1 do
		post(out, "TeaCup", 186.6, FLOOR + 3.2, v1 - 5 + k * 1.6, 0.8, 0.9, PAPER, "SmoothPlastic", { lod = "near" })
		post(out, "TeaIn", 186.6, FLOOR + 3.98, v1 - 5 + k * 1.6, 0.04, 0.72, "#7a4a2a", "SmoothPlastic", { lod = "fine" })
		box(out, "TeaCupBand", "Cylinder", 186.6, FLOOR + 3.78, v1 - 5 + k * 1.6, 0.1, 0.94, 0.94, "#3f7f9f", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		for _, y in { 3.42, 3.76 } do
			box(out, "TeaCupEar", "Block", 186.02, FLOOR + y, v1 - 5 + k * 1.6, 0.36, 0.12, 0.16, PAPER, "SmoothPlastic", { lod = "near" })
		end
		box(out, "TeaCupEar", "Block", 185.86, FLOOR + 3.59, v1 - 5 + k * 1.6, 0.12, 0.44, 0.16, PAPER, "SmoothPlastic", { lod = "near" })
	end
	return out
end

-- ---- The warden's house ------------------------------------------------------------------------------------------------

function Insides.house(): Out
	local out: Out = {}
	local u0, u1, v0, v1 = 280, 320, 54, 86
	local H = 18
	dress(out, u0, u1, v0, v1, H, "#6b4630", "WoodPlanks", "#3f6a58", "#5a3a28", { { side = "w", a = 70, w = 7, h = 11 } }, Insides.SHELLS.house)
	box(out, "Rug", "Block", 298, FLOOR + 0.06, 70, 20, 0.12, 15, "#8a2f34", "Fabric")
	box(out, "RugInner", "Block", 298, FLOOR + 0.09, 70, 17, 0.12, 12, "#c9a24a", "Fabric", { lod = "near" })
	box(out, "RugInner", "Block", 298, FLOOR + 0.12, 70, 16, 0.12, 11, "#8a2f34", "Fabric", { lod = "near" })
	lamp(out, 298, 70, H, 5)
	-- The desk, its green lamp, a model of the prison in a bottle.
	box(out, "WardenDesk", "Block", 311, FLOOR + 3.2, 70, 6, 0.6, 14, "#6b3f24", "Wood", { solid = true })
	for _, s in { -1, 1 } do
		box(out, "DeskDrawers", "Block", 311, FLOOR + 1.5, 70 + s * 5, 5, 3, 3.4, "#5a3420", "Wood", { solid = true })
		for h = 0, 1 do
			box(out, "DeskKnob", "Ball", 308.4, FLOOR + 1 + h * 1.3, 70 + s * 5, 0.4, 0.4, 0.4, "#c9a24a", "Metal", { lod = "fine" })
		end
	end
	box(out, "WardenChair", "Block", 315, FLOOR + 2.2, 70, 3.4, 0.8, 3.8, "#8a2f34", "Leather", { solid = true })
	post(out, "WardenChairFoot", 315, FLOOR, 70, 1.9, 1.2, "#c9a24a", "Metal", { lod = "near" })
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		rod(out, "WardenChairLeg", { 315, FLOOR + 0.6, 70 }, { 315 + math.cos(a) * 1.8, FLOOR + 0.3, 70 + math.sin(a) * 1.8 }, 0.3, "#c9a24a", "Metal", { lod = "near" })
	end
	box(out, "WardenChairBack", "Block", 316.5, FLOOR + 4, 70, 0.8, 3.2, 3.8, "#8a2f34", "Leather")
	box(out, "WardenChairHead", "Cylinder", 316.4, FLOOR + 5.7, 70, 3.9, 1, 1, "#7a282d", "Leather", { ry = HALF_PI })
	for h = 0, 2 do
		for q = -1, 1 do
			box(out, "WardenChairStud", "Ball", 316.06, FLOOR + 3.3 + h * 0.85, 70 + q * 1.1, 0.24, 0.24, 0.24, "#c9a24a", "Metal", { lod = "fine" })
		end
	end
	for _, s in { -1, 1 } do
		box(out, "WardenChairArm", "Block", 315, FLOOR + 4, 70 + s * 1.95, 3, 0.4, 0.6, "#6b3f24", "Wood", { lod = "near" })
		box(out, "WardenChairArmPost", "Block", 313.9, FLOOR + 3.2, 70 + s * 1.95, 0.4, 1.3, 0.4, "#6b3f24", "Wood", { lod = "near" })
	end
	bankers(out, 311, FLOOR + 3.5, 75, true, { colour = "#ffe2a8", range = 14, brightness = 0.8 })
	box(out, "Blotter", "Block", 310.4, FLOOR + 3.54, 70, 3, 0.08, 4.4, "#234a3c", "Fabric", { lod = "near" })
	box(out, "WardenLetter", "Block", 310.4, FLOOR + 3.6, 69.6, 1.8, 0.06, 1.4, PAPER, "SmoothPlastic", { lod = "near", ry = 0.2 })
	-- The fireplace, lit, with a clock on it.
	for _, s in { -1, 1 } do
		box(out, "FireJamb", "Block", 298 + s * 5, FLOOR + 3.6, v0 + 1.6, 2.4, 7.2, 3, "#8b7468", "Brick", { solid = true })
	end
	box(out, "FireBack", "Block", 298, FLOOR + 3.4, v0 + 0.6, 8, 7, 0.4, "#1d1a18", "Brick")
	box(out, "FireBreast", "Block", 298, FLOOR + 12.6, v0 + 1.2, 11, 10.8, 2.2, "#8b7468", "Brick", { solid = true })
	box(out, "Mantel", "Block", 298, FLOOR + 7.4, v0 + 1.9, 12.8, 0.7, 4, "#5a3420", "Wood", { solid = true })
	for k = 0, 2 do
		rod(out, "FireLog", { 295.6 + k * 1.4, FLOOR + 0.8, v0 + 1.4 }, { 297.4 + k * 1.4, FLOOR + 1.2, v0 + 2.6 }, 0.8, "#4f3524", "Wood", { lod = "near" })
	end
	for k, f in { { -1.5, 1.5, 0.9, "#e0561f" }, { -0.6, 2.4, 1.2, "#f0782a" }, { 0.5, 2.9, 1.3, "#e0561f" }, { 1.4, 1.8, 1, "#f0782a" }, { -0.2, 1.6, 0.8, "#ffc04a" }, { 0.9, 1.4, 0.7, "#ffc04a" } } do
		-- (Tongues of flame, the brighter ones in front.)
		box(out, "Flame", "Egg", 298 + f[1], FLOOR + 1.1 + f[2] / 2, v0 + (if k > 4 then 2.5 else 1.9), f[3], f[2], 0.6, f[4], "Neon", { lod = "near", t = 0.1, rz = -f[1] * 0.1 })
	end
	for k = 0, 6 do
		rod(out, "FireGrate", { 295.3 + k * 0.9, FLOOR + 0.1, v0 + 3 }, { 295.3 + k * 0.9, FLOOR + 1.3, v0 + 3 }, 0.16, IRON, "Metal", { lod = "near" })
	end
	box(out, "FireGrateBar", "Block", 298, FLOOR + 1.35, v0 + 3, 6.2, 0.2, 0.24, IRON, "Metal", { lod = "near" })
	box(out, "FireGlow", "Block", 298, FLOOR + 0.35, v0 + 1.8, 4.6, 0.4, 1.4, "#c9441c", "Neon", { fire = true, light = { colour = "#ff9a4a", range = 26, brightness = 1.6 } })
	box(out, "MantelClock", "Block", 298, FLOOR + 9.2, v0 + 1.8, 2.8, 2.8, 1.4, "#5a3420", "Wood", { lod = "near" })
	box(out, "MantelClockFace", "Cylinder", 298, FLOOR + 9.3, v0 + 2.55, 0.12, 2, 2, PAPER, "SmoothPlastic", { lod = "near", ry = HALF_PI })
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		box(out, "MantelClockHour", "Block", 298 + math.sin(a) * 0.82, FLOOR + 9.3 + math.cos(a) * 0.82, v0 + 2.63, 0.09, if k % 3 == 0 then 0.26 else 0.14, 0.05, "#1d2530", "SmoothPlastic", { lod = "fine", rz = -a })
	end
	box(out, "MantelClockTop", "Block", 298, FLOOR + 10.75, v0 + 1.8, 3.3, 0.3, 1.7, "#4a2c1a", "Wood", { lod = "near" })
	for _, a in { -1, 1 } do
		post(out, "MantelStick", 298 + a * 4.6, FLOOR + 7.75, v0 + 3.1, 1.4, 0.4, "#c9a24a", "Metal", { lod = "near" })
		post(out, "MantelCandle", 298 + a * 4.6, FLOOR + 9.15, v0 + 3.1, 1, 0.34, PAPER, "SmoothPlastic", { lod = "near" })
	end
	-- The first warden's portrait (its eyes are client/Prison's: they follow you).
	local P = Insides.PORTRAIT
	box(out, "PortraitFrame", "Block", u1 - 0.7, P.y, P.v, 0.5, 9.4, 7.4, "#c9a24a", "Metal")
	box(out, "PortraitCanvas", "Block", u1 - 1, P.y, P.v, 0.3, 8.2, 6.2, "#8a7f5c", "Fabric")
	-- (All of it inside the frame: a coat of round shoulders and a straight hem at the frame's foot.)
	box(out, "PortraitCoat", "Block", u1 - 1.2, P.y - 3.1, P.v, 0.4, 1.9, 4.9, "#2c4257", "Fabric")
	box(out, "PortraitShoulders", "Egg", u1 - 1.21, P.y - 2.15, P.v, 0.4, 2, 4.9, "#2c4257", "Fabric")
	for _, s in { -1, 1 } do
		box(out, "PortraitEpaulette", "Block", u1 - 1.4, P.y - 1.55, P.v + s * 1.6, 0.2, 0.3, 1.1, "#d9b23a", "Metal", { lod = "near", rx = s * 0.3 })
		box(out, "PortraitCollar", "Block", u1 - 1.42, P.y - 1.25, P.v + s * 0.4, 0.2, 0.8, 0.3, "#c4b793", "Fabric", { lod = "near", rx = s * 0.5 })
	end
	for k = 0, 2 do
		box(out, "PortraitButton", "Ball", u1 - 1.45, P.y - 2 - k * 0.75, P.v, 0.2, 0.36, 0.36, "#d9b23a", "Metal", { lod = "near" })
	end
	box(out, "PortraitHead", "Egg", u1 - 1.25, P.y + 0.9, P.v, 0.4, 3.4, 2.7, "#d8a888", "SmoothPlastic")
	box(out, "PortraitCap", "Block", u1 - 1.35, P.y + 2.5, P.v, 0.4, 1, 2.9, "#26313d", "Fabric")
	box(out, "PortraitPeak", "Block", u1 - 1.5, P.y + 2, P.v, 0.4, 0.24, 2.6, "#17130f", "SmoothPlastic")
	for _, s in { -1, 1 } do
		box(out, "PortraitEye", "Egg", u1 - 1.42, P.y + 1.2, P.v + s * 0.55, 0.16, 0.36, 0.6, "#e6ddca", "SmoothPlastic")
		-- (Its pupil is client/PrisonDeep's: it follows you.)
		box(out, "PortraitBrow", "Block", u1 - 1.45, P.y + 1.5, P.v + s * 0.57, 0.16, 0.14, 0.8, "#8f8f8f", "Fabric", { lod = "near", rx = s * 0.15 })
		box(out, "PortraitMoustache", "Egg", u1 - 1.46, P.y + 0.1, P.v + s * 0.55, 0.2, 0.5, 1.3, "#8f8f8f", "Fabric", { rx = s * 0.25 })
	end
	board(out, "THE FIRST WARDEN", u1 - 0.7, P.y - 5.9, P.v, 7, 1.2, HALF_PI, "#3a2a1c", "#ffd98a")
	Fit.windows(out, Insides.SHELLS.house, nil, "#8a2f34")
	-- Armchairs by the fire, a bookcase, a coat stand, a brass telescope at the back.
	for _, s in { -1, 1 } do
		local list: Out = {}
		box(list, "ArmchairSeat", "Block", 0, FLOOR + 1.6, 0, 4, 1.6, 4, "#3f6a58", "Fabric", { solid = true })
		box(list, "ArmchairBack", "Block", 0, FLOOR + 4, -1.8, 4, 4.4, 1, "#3f6a58", "Fabric")
		for _, a in { -1, 1 } do
			box(list, "ArmchairArm", "Block", a * 2.2, FLOOR + 2.36, 0, 0.9, 2.2, 4.16, "#365c4c", "Fabric")
		end
		Kit.place(out, list, 298 + s * 8.6, 62.6, math.pi - s * 0.5)
	end
	shelves(out, 290, v1 - 0.8, 15, math.pi, 14)
	shelves(out, 308, v1 - 0.8, 15, math.pi, 15)
	do
		local cu, cv = 283, 60
		post(out, "CoatStand", cu, FLOOR + 0.5, cv, 8.6, 0.4, WOOD_D, "Wood")
		box(out, "CoatStandKnob", "Ball", cu, FLOOR + 9.3, cv, 0.7, 0.7, 0.7, "#c9a24a", "Metal", { lod = "near" })
		for k = 0, 3 do
			local a = k * HALF_PI + 0.4
			local x, z = math.cos(a), math.sin(a)
			rod(out, "CoatStandFoot", { cu, FLOOR + 1.3, cv }, { cu + x * 1.6, FLOOR + 0.2, cv + z * 1.6 }, 0.34, WOOD_D, "Wood", { lod = "near" })
			rod(out, "CoatHook", { cu, FLOOR + 7.8, cv }, { cu + x * 1.1, FLOOR + 8.6, cv + z * 1.1 }, 0.22, "#c9a24a", "Metal", { lod = "near" })
		end
		-- His greatcoat, brass buttons and all, and his cap over it.
		box(out, "CoatBody", "Block", cu + 1, FLOOR + 5, cv, 1, 4.6, 2.4, "#2c4257", "Fabric")
		box(out, "CoatShoulders", "Egg", cu + 1, FLOOR + 7.2, cv, 1.1, 1.3, 2.8, "#2c4257", "Fabric")
		for _, a in { -1, 1 } do
			box(out, "CoatSleeve", "Block", cu + 1, FLOOR + 5.3, cv + a * 1.5, 0.8, 3.8, 0.7, "#26394b", "Fabric", { lod = "near", rx = -a * 0.08 })
			box(out, "CoatCuff", "Block", cu + 1, FLOOR + 3.6, cv + a * 1.64, 0.9, 0.4, 0.8, "#d9b23a", "Fabric", { lod = "near", rx = -a * 0.08 })
			box(out, "CoatLapel", "Block", cu + 1.54, FLOOR + 6.5, cv + a * 0.4, 0.1, 1.2, 0.4, "#1f3040", "Fabric", { lod = "near", rx = a * 0.35 })
		end
		for k = 0, 2 do
			box(out, "CoatButton", "Ball", cu + 1.52, FLOOR + 5.6 - k * 0.9, cv, 0.2, 0.3, 0.3, "#d9b23a", "Metal", { lod = "fine" })
		end
		box(out, "CoatCap", "Egg", cu - 0.5, FLOOR + 9, cv - 0.9, 1.9, 0.9, 1.9, "#2c4257", "Fabric", { lod = "near" })
	end
	return out
end

-- Upstairs, where only the windows show it.
local UP = FLOOR + 20.8
Insides.ROOMS = {
	{ kind = "libraryupstairs", u = -132, v = -116, make = function()
		return Windows.library(Insides.SHELLS.library, UP)
	end },
	{ kind = "watchroom", u = 166, v = -124, make = function()
		return Windows.watch(Insides.SHELLS.control, UP)
	end },
	{ kind = "canteenroom", u = -140, v = 14, make = Insides.canteen },
	{ kind = "libraryroom", u = -165, v = -116, make = Insides.library },
	{ kind = "infirmaryroom", u = -99, v = -116, make = Insides.infirmary },
	{ kind = "plateroom", u = 48, v = -124, make = Insides.plateShop },
	{ kind = "controlinside", u = 166, v = -124, make = Insides.control },
	{ kind = "wardenroom", u = 300, v = 70, make = Insides.house },
}

-- Whether someone at (u, y, v) is indoors in one of them.
local BOXES = { { -187, -93, -26, 54, 24 }, { -198, -66, -146, -86, 22 }, { -7, 103, -154, -94, 26 }, { 131, 201, -156, -92, 22 }, { 279, 321, 53, 87, 20 } }
function Insides.inside(u: number, y: number, v: number): boolean
	if y < TOP - 2 then
		return false
	end
	for _, b in BOXES do
		if u > b[1] and u < b[2] and v > b[3] and v < b[4] and y < TOP + b[5] then
			return true
		end
	end
	return false
end

return Insides
