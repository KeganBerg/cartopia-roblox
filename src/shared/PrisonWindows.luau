--!strict
-- What's behind Blackgull's windows where you can't go: the floors over the library and the control
-- room, the gatehouse's guard rooms and visitors' booth, the covered ways and the foghorn keeper's hut.
-- Real rooms, a few studs deep, seen through real holes in the walls (shared/PrisonKit Kit.pierced),
-- built only close by. In the island's own frame. Plain arithmetic, for the tests and previews too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("PrisonKit")
local Fit = shared("PrisonFittings")

local Windows = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash
local HALF_PI = math.pi / 2
local IRON, STEEL = Kit.IRON, Kit.STEEL
local WOOD, WOOD_D = "#8a6440", "#5f452e"
local PAPER = "#c4b793"
local LAMP = { colour = "#ffd79a", range = 18, brightness = 0.9 }
local BLANKETS = { "#7d8a94", "#8a7a5c", "#6d7f6a", "#86706c" }
local BOXES = { "#a68458", "#94744c", "#b08f62" }

-- What a room has in it, about the foot of its back wall: a along the wall, y up, o out from it (put is
-- the back wall's own frame), `long` its width.
local FILL: { [string]: (put: any, y: number, long: number, seed: number) -> () } = {}
-- Shelves of boxed files, one box half out, a step to reach them.
function FILL.store(put, y, long, seed)
	local w = math.min(long - 1.6, 9)
	for k = 0, 3 do
		put("StoreShelf", "Block", 0, y + 1 + k * 2.6, 1, w, 0.25, 1.9, WOOD, "Wood")
		for q = 0, 3 do
			if hash(seed + k * 5, q) > 0.2 then
				put("StoreBox", "Block", (q - 1.5) * w / 4.3, y + 2 + k * 2.6, 1 + hash(seed, q + k) * 0.5, w / 5.4, 1.6, 1.5, BOXES[(q + k + seed) % 3 + 1], "Cardboard")
			end
		end
	end
	for _, s in { -1, 1 } do
		put("StorePost", "Block", s * w / 2, y + 5, 1, 0.3, 10, 1.9, WOOD_D, "Wood")
	end
end
-- An iron bed made up, a locker, a chart on the wall.
function FILL.ward(put, y, long, seed)
	put("WardBed", "Block", -1.4, y + 2, 1.9, 7.4, 0.4, 3.2, STEEL, "Metal")
	put("WardMattress", "Block", -1.4, y + 2.5, 1.9, 7, 0.7, 3, "#d6d2c4", "Fabric")
	put("WardBlanket", "Block", -0.4, y + 2.62, 1.9, 5, 0.7, 3.16, BLANKETS[seed % 4 + 1], "Fabric")
	put("WardPillow", "Egg", -4.1, y + 3.1, 1.9, 1.4, 0.7, 2.2, "#e6e2d4", "Fabric")
	for _, a in { -5.1, 2.3 } do
		put("WardBedEnd", "Block", a, y + 2.4, 1.9, 0.3, if a < 0 then 4.4 else 3.2, 3.2, STEEL, "Metal")
	end
	put("WardLocker", "Block", 4, y + 1.6, 1.1, 2, 3.2, 1.8, "#7fb0a8", "Metal")
	put("WardJug", "Cylinder", 4, y + 3.8, 1.1, 1.1, 0.8, 0.8, "#dfe6e6", "SmoothPlastic", { rz = HALF_PI })
	put("WardChart", "Block", -1.4, y + 7.2, 0.1, 2, 2.6, 0.12, PAPER, "SmoothPlastic")
	put("WardChartLine", "Block", -1.4, y + 7.3, 0.18, 1.5, 0.14, 0.06, "#b5332e", "SmoothPlastic", { rz = 0.25 })
end
-- A clerk's desk with its lamp, a chair pushed back, a wall of pigeonholes.
function FILL.clerk(put, y, long, seed)
	put("ClerkDesk", "Block", 0.6, y + 3, 2.7, 6, 0.4, 2.8, WOOD, "Wood")
	for _, a in { -2, 3.2 } do
		put("ClerkDrawers", "Block", a, y + 1.4, 2.7, 1.5, 2.8, 2.6, WOOD_D, "Wood")
	end
	put("ClerkPapers", "Block", 0.2, y + 3.4, 2.9, 1.8, 0.4, 1.4, PAPER, "SmoothPlastic", { ry = 0.25 })
	put("ClerkLampStem", "Block", 2.6, y + 4, 2.4, 0.16, 1.7, 0.16, "#c9a24a", "Metal")
	put("ClerkLampShade", "Cylinder", 2.6, y + 4.9, 2.5, 1.9, 0.9, 0.9, "#1f6b48", "SmoothPlastic")
	for k = 0, 2 do
		put("Pigeonhole", "Block", 0, y + 6.6 + k * 1.5, 0.5, 7.4, 0.2, 1, WOOD_D, "Wood")
		for q = 0, 4 do
			if hash(seed + q, k) > 0.35 then
				put("PigeonPaper", "Block", -2.9 + q * 1.45, y + 7.1 + k * 1.5, 0.5, 1.1, 0.7, 0.8, if (q + k) % 2 == 0 then PAPER else "#a9b0a0", "SmoothPlastic")
			end
		end
	end
	put("ClerkChair", "Block", -2.6 + hash(seed, 3) * 3, y + 2.1, 4.6, 1.9, 0.3, 1.8, WOOD_D, "Wood", { ry = 0.5 })
	put("ClerkChairLeg", "Block", -2.6 + hash(seed, 3) * 3, y + 1, 4.6, 0.5, 2, 0.5, WOOD_D, "Wood", { ry = 0.5 })
end

-- The rooms along one side of a shell's upper floor: a wall between each two windows, each furnished.
local function gallery(out: Out, b: any, side: string, floor: number, y0: number, y1: number, deep: number, kinds: { string }, wall: { string }, inset: number)
	local put, wide = Kit.face(out, b.u, b.v, b.w / 2 - 2, b.d / 2 - 2, side)
	wide -= inset * 2
	put("UpperFloor", "Block", 0, y0 - 0.1, -deep / 2, wide, 0.2, deep, "#6f5136", "WoodPlanks")
	put("UpperCeiling", "Block", 0, y1 + 0.1, -deep / 2, wide, 0.2, deep, "#a9a594", "Concrete")
	local list = {}
	for _, q in Kit.windowSpots(b, side) do
		if q.floor == floor and math.abs(q.a) < wide / 2 then
			table.insert(list, q)
		end
	end
	for i, q in list do
		local a0 = if i == 1 then -wide / 2 else (list[i - 1].a + q.a) / 2
		local a1 = if i == #list then wide / 2 else (q.a + list[i + 1].a) / 2
		local seed = b.seed * 11 + i * 3 + string.byte(side)
		put("UpperBack", "Block", (a0 + a1) / 2, (y0 + y1) / 2, -deep, a1 - a0, y1 - y0, 0.3, wall[i % #wall + 1], "Concrete")
		put("UpperDado", "Block", (a0 + a1) / 2, y0 + 2, -deep + 0.2, a1 - a0, 4, 0.2, "#6b7a72", "Concrete")
		if i > 1 then
			put("UpperWall", "Block", a0, (y0 + y1) / 2, -deep / 2, 0.4, y1 - y0, deep, wall[1], "Concrete")
		end
		-- (The back wall's own frame, for what stands along it. `mid`: under the window.)
		local mid = q.a
		local function at(n: string, shape: string, a: number, y: number, o: number, w: number, h: number, d: number, c: string, m: string?, e: any?)
			return put(n, shape, mid + a, y, -deep + 0.15 + o, w, h, d, c, m, e)
		end
		FILL[kinds[(i + string.byte(side)) % #kinds + 1]](at, y0, a1 - a0, seed)
		-- A lamp on its cord: lit in some.
		local lit = hash(seed, 5) < 0.45
		put("UpperCord", "Block", mid, y1 - 0.7, -deep / 2, 0.12, 1.4, 0.12, IRON, "Metal")
		put("UpperShade", "Cylinder", mid, y1 - 1.6, -deep / 2, 0.6, 2, 2, "#2f5f50", "Metal", { rz = HALF_PI })
		put("UpperBulb", "Ball", mid, y1 - 1.95, -deep / 2, 0.8, 0.8, 0.8, if lit then "#ffe2a8" else "#8d8a7c", if lit then "Neon" else "SmoothPlastic", if lit then { light = LAMP } else nil)
	end
end

-- Over the library and the infirmary: the archive, the long ward, the clerks.
function Windows.library(b: any, y0: number): Out
	local out: Out = {}
	local y1 = b.y + 33
	local walls = { "#cdbd98", "#b9c4b4", "#c9c0a8" }
	local deep = 5.5
	gallery(out, b, "s", 1, y0, y1, deep, { "clerk", "store", "ward" }, walls, 0)
	gallery(out, b, "n", 1, y0, y1, deep, { "ward", "store" }, walls, 0)
	gallery(out, b, "e", 1, y0, y1, deep, { "ward", "clerk" }, walls, deep)
	gallery(out, b, "w", 1, y0, y1, deep, { "store", "clerk" }, walls, deep)
	return out
end

-- The control room's upper floor: a watch room with glass all round, desks under it, the prison's
-- switchboard in the middle.
function Windows.watch(b: any, y0: number): Out
	local out: Out = {}
	local y1 = b.y + 33
	local hw, hd = b.w / 2 - 2, b.d / 2 - 2
	box(out, "WatchFloor", "Block", b.u, y0 - 0.1, b.v, hw * 2, 0.2, hd * 2, "#4f5a61", "Concrete")
	box(out, "WatchCeiling", "Block", b.u, y1 + 0.1, b.v, hw * 2, 0.2, hd * 2, "#8b9396", "Concrete")
	for _, side in { "s", "n", "e", "w" } do
		local put, wide = Kit.face(out, b.u, b.v, hw, hd, side)
		put("WatchDesk", "Block", 0, y0 + 2.2, -4, wide - 22, 0.4, 3.2, "#46606e", "Metal")
		put("WatchDeskFront", "Block", 0, y0 + 1, -3, wide - 23, 2, 0.4, "#3a505c", "Metal")
		for k = -1, 1 do
			local a = k * (wide - 26) / 2.6
			put("WatchScreen", "Block", a, y0 + 3.6, -3.4, 3.6, 2.4, 1.2, "#2a323b", "Metal")
			put("WatchGlow", "Block", a, y0 + 3.6, -4.04, 3, 1.8, 0.1, if k == 0 then "#7fd0b8" else "#6fa8c8", "Neon")
			put("WatchKeys", "Block", a, y0 + 2.5, -4.9, 2.6, 0.2, 0.9, "#1d2530", "SmoothPlastic")
			put("WatchSeat", "Block", a + 0.6 * k, y0 + 1.9, -7.4, 2.1, 0.4, 2, "#3d464e", "Fabric")
			put("WatchSeatBack", "Block", a + 0.6 * k, y0 + 3.6, -8.4, 2, 2.6, 0.4, "#3d464e", "Fabric")
			put("WatchSeatStem", "Block", a + 0.6 * k, y0 + 0.9, -7.4, 0.4, 1.7, 0.4, IRON, "Metal")
		end
	end
	-- The switchboard: a cabinet as high as the room, its faces full of lamps.
	box(out, "SwitchCabinet", "Block", b.u, (y0 + y1) / 2, b.v, 15, y1 - y0, 9, "#39434d", "Metal")
	for _, side in { "s", "n" } do
		local put = Kit.face(out, b.u, b.v, 7.5, 4.5, side)
		put("SwitchPlan", "Block", 0, y0 + 7.4, 0.1, 13, 5, 0.2, "#1f3a4a", "SmoothPlastic")
		for k = 0, 3 do
			put("SwitchLine", "Block", 0, y0 + 5.6 + k * 1.2, 0.24, 11.6, 0.14, 0.08, "#7fb8d0", "SmoothPlastic")
		end
		for k = 0, 9 do
			local c = if hash(k, 71) < 0.7 then "#7ee08a" elseif hash(k, 72) < 0.6 then "#ffce5c" else "#ff6a4a"
			put("SwitchLamp", "Ball", -5.2 + (k % 5) * 2.6, y0 + 6.2 + math.floor(k / 5) * 2.4, 0.3, 0.5, 0.5, 0.5, c, "Neon")
		end
	end
	for _, q in { { -20, 0 }, { 20, 0 }, { 0, -17 }, { 0, 17 } } do
		local u, v = b.u + q[1], b.v + q[2]
		rod(out, "WatchCord", { u, y1, v }, { u, y1 - 1.6, v }, 0.14, IRON, "Metal")
		post(out, "WatchShade", u, y1 - 2.4, v, 0.8, 3, "#2f5f50", "Metal")
		box(out, "WatchBulb", "Ball", u, y1 - 2.5, v, 1.1, 1.1, 1.1, "#ffe2a8", "Neon", { light = { colour = "#ffd79a", range = 24, brightness = 0.8 } })
	end
	return out
end

-- A gatehouse tower's guard room, in the block (u, v) w by d: a table with a hand of cards on it, lockers,
-- a rack of lanterns, a lamp.
function Windows.guardRoom(out: Out, u: number, v: number, w: number, d: number, y0: number, y1: number)
	local iw, id = w - 4, d - 4
	box(out, "GuardFloor", "Block", u, y0 + 0.1, v, iw, 0.2, id, "#6f5136", "WoodPlanks")
	box(out, "GuardCeiling", "Block", u, y1 - 0.1, v, iw, 0.2, id, "#a9a594", "Concrete")
	for _, s in { -1, 1 } do
		box(out, "GuardLining", "Block", u + s * (iw / 2 - 0.1), (y0 + y1) / 2, v, 0.2, y1 - y0, id, "#c3b89c", "Concrete")
		box(out, "GuardDado", "Block", u + s * (iw / 2 - 0.2), y0 + 2.2, v, 0.2, 4.4, id, "#5d7a6b", "Concrete")
	end
	post(out, "GuardTableLeg", u, y0 + 0.2, v, 3.6, 1, WOOD_D, "Wood")
	post(out, "GuardTable", u, y0 + 3.8, v, 0.4, 6, WOOD, "Wood")
	for k = 0, 5 do
		local a = k * 1.05
		box(out, "GuardCard", "Block", u + math.cos(a) * 1.7, y0 + 4.24, v + math.sin(a) * 1.7, 0.7, 0.06, 1, if k % 2 == 0 then PAPER else "#a83a38", "SmoothPlastic", { ry = a })
	end
	for _, s in { -1, 1 } do
		post(out, "GuardStool", u, y0 + 2.2, v + s * 4.6, 0.4, 2, WOOD, "Wood")
		post(out, "GuardStoolLeg", u, y0 + 0.2, v + s * 4.6, 2, 0.6, IRON, "Metal")
	end
	for k = -1, 1 do
		local x = u - iw / 2 + 1.1
		box(out, "GuardLocker", "Block", x, y0 + 4, v + k * 3, 1.8, 7.6, 2.8, "#5d7a8a", "Metal")
		box(out, "GuardLockerDoor", "Block", x + 0.95, y0 + 4, v + k * 3, 0.1, 7.1, 2.4, "#6e8c9c", "Metal")
		box(out, "GuardHook", "Block", u + iw / 2 - 0.5, y0 + 7.4, v + k * 3, 0.8, 0.2, 0.2, IRON, "Metal")
		post(out, "GuardLantern", u + iw / 2 - 1, y0 + 5.6, v + k * 3, 1.5, 1, if k == 0 then "#c9a24a" else "#b5332e", "Metal")
	end
	rod(out, "GuardCord", { u, y1, v }, { u, y1 - 1.8, v }, 0.14, IRON, "Metal")
	post(out, "GuardShade", u, y1 - 2.5, v, 0.8, 3, "#2f5f50", "Metal")
	box(out, "GuardBulb", "Ball", u, y1 - 2.6, v, 1.1, 1.1, 1.1, "#ffe2a8", "Neon", { light = LAMP })
end

-- Behind the visitors' hatch (its middle at (u, v), the room going back to -v): a clerk's booth with its
-- key board, stamp and lamp.
function Windows.booth(out: Out, u: number, v: number, y0: number, y1: number, long: number)
	box(out, "BoothBack", "Block", u, (y0 + y1) / 2, v - 10, long, y1 - y0, 0.4, "#c3b89c", "Concrete")
	box(out, "BoothStampPad", "Block", u - 0.9, y0 + 3.72, v - 1, 1, 0.24, 0.8, "#a83a38", "SmoothPlastic")
	box(out, "BoothStamp", "Block", u + 0.4, y0 + 4, v - 1, 0.5, 0.8, 0.5, WOOD_D, "Wood")
	box(out, "BoothKeyBoard", "Block", u, y0 + 6.6, v - 9.7, 6.4, 5, 0.2, "#234a3c", "Wood")
	for k = 0, 11 do
		local a, y = u - 2.4 + (k % 4) * 1.6, y0 + 8.2 - math.floor(k / 4) * 1.5
		box(out, "BoothHook", "Ball", a, y, v - 9.5, 0.2, 0.2, 0.2, "#c9a24a", "Metal")
		if hash(k, 33) > 0.3 then
			box(out, "BoothKeyRing", "Cylinder", a, y - 0.35, v - 9.46, 0.1, 0.5, 0.5, "#c9a24a", "Metal", { ry = HALF_PI })
			box(out, "BoothKey", "Block", a, y - 0.85, v - 9.46, 0.14, 0.7, 0.08, "#c9a24a", "Metal")
		end
	end
	rod(out, "BoothCord", { u, y1, v - 4 }, { u, y1 - 1.4, v - 4 }, 0.12, IRON, "Metal")
	post(out, "BoothShade", u, y1 - 2, v - 4, 0.6, 2.2, "#2f5f50", "Metal")
	box(out, "BoothBulb", "Ball", u, y1 - 2.1, v - 4, 0.9, 0.9, 0.9, "#ffe2a8", "Neon", { light = LAMP })
end

-- A covered way's inside: floor, painted walls' line, pipes along the ceiling, a lamp or two. (u, v) its
-- middle, `long` along u or v.
function Windows.passage(out: Out, u: number, v: number, long: number, wide: number, y0: number, y1: number, along: boolean, lamps: number)
	local list: Out = {}
	box(list, "PassageFloor", "Block", 0, y0 + 0.1, 0, long, 0.2, wide, "#7a7f80", "Concrete")
	for _, s in { -1, 1 } do
		box(list, "PassageLine", "Block", 0, y0 + 0.24, s * (wide / 2 - 1.4), long, 0.08, 0.4, "#c9a24a", "SmoothPlastic")
		box(list, "PassageEnd", "Block", s * (long / 2 - 0.2), y0 + 5, 0, 0.3, 9, 6, "#46606e", "Metal")
		box(list, "PassageEndBar", "Block", s * (long / 2 - 0.45), y0 + 5, 0, 0.2, 0.6, 5, "#c9a24a", "Metal")
	end
	for k = 0, 2 do
		rod(list, "PassagePipe", { -long / 2, y1 - 0.7, -2.6 + k * 1.1 }, { long / 2, y1 - 0.7, -2.6 + k * 1.1 }, 0.6, if k == 1 then "#8a4a38" else STEEL, "Metal")
	end
	for k = 1, lamps do
		local a = (k - (lamps + 1) / 2) * long / lamps
		post(list, "PassageRod", a, y1 - 0.6, 1.4, 0.9, 0.2, IRON, "Metal")
		post(list, "PassageShade", a, y1 - 1.2, 1.4, 0.8, 2.2, "#2f5f50", "Metal")
		box(list, "PassageBulb", "Ball", a, y1 - 1.3, 1.4, 0.9, 0.9, 0.9, "#ffe2a8", "Neon", { light = LAMP })
	end
	Kit.place(out, list, u, v, if along then 0 else HALF_PI)
end

-- The landing hut's one room, 8 by 5 about (0, 0) of its own frame, its window at a 2.8 on +v.
function Windows.shed(out: Out, y0: number, y1: number)
	local e = { lod = "near" }
	box(out, "ShedFloor", "Block", 0, y0 + 0.05, 0, 8, 0.1, 5, "#6f5136", "WoodPlanks", e)
	box(out, "ShedShelf", "Block", 1.4, y0 + 3.4, -1.7, 5, 0.25, 1.4, WOOD, "Wood", e)
	for k = 0, 2 do
		post(out, "ShedRope", 0 + k * 1.5, y0 + 3.55, -1.7, 0.5, 1.2, if k == 1 then "#b8a070" else "#a08a5c", "Fabric", e)
	end
	post(out, "ShedLantern", 3, y0 + 3.55, -1.5, 1.1, 0.8, "#b5332e", "Metal", e)
	box(out, "ShedTides", "Block", 1.6, y0 + 6, -2.4, 3.2, 2.2, 0.12, PAPER, "SmoothPlastic", e)
	for k = 0, 3 do
		box(out, "ShedTideLine", "Block", 1.6, y0 + 5.3 + k * 0.45, -2.32, 2.6, 0.1, 0.05, "#2e4a6b", "SmoothPlastic", e)
	end
	rod(out, "ShedOar", { -1.4, y0 + 0.2, -1.8 }, { -1.1, y0 + 7.4, -2.3 }, 0.3, WOOD_D, "Wood", e)
	post(out, "ShedCord", 1.4, y1 - 0.7, 0.4, 1.2, 0.12, IRON, "Metal", e)
	box(out, "ShedBulb", "Ball", 1.4, y1 - 0.9, 0.4, 0.8, 0.8, 0.8, "#ffe2a8", "Neon", { lod = "near", light = { colour = "#ffd79a", range = 12, brightness = 0.8 } })
end

-- A window of the foghorn's tower, facing out at `turn` from its round wall: a boxed bay with the stair's
-- rail and lamp inside it.
function Windows.bay(out: Out, u: number, y: number, v: number, turn: number)
	local c, s = math.cos(turn), math.sin(turn)
	local function put(n: string, a: number, h: number, o: number, w: number, hh: number, d: number, col: string, m: string, e: any?)
		local q = e or {}
		q.lod = "near"
		q.ry = turn
		box(out, n, "Block", u + a * c + o * s, y + h, v - a * s + o * c, w, hh, d, col, m, q)
	end
	put("BayBack", 0, 0, 0.36, 2.8, 4.6, 0.1, "#d8c79a", "Concrete")
	for _, e in { -1, 1 } do
		put("BaySide", e * 1.55, 0, 1.1, 0.3, 5, 2, "#c6cbce", "Concrete")
	end
	put("BayHead", 0, 2.55, 1.2, 3.8, 0.5, 2.5, Kit.CAP, "Concrete")
	put("BayFoot", 0, -2.45, 1.15, 3.7, 0.4, 2.2, Kit.CAP, "Concrete")
	put("BayPane", 0, 0, 1.9, 2.8, 4.6, 0.12, "#ffe9bd", "SmoothPlastic", { t = 0.74 })
	put("BayBar", 0, 0, 2.02, 0.18, 4.6, 0.14, IRON, "Metal")
	put("BayBar", 0, 0.4, 2.02, 2.8, 0.18, 0.14, IRON, "Metal")
	put("BayRail", 0, -0.7, 0.8, 3, 0.2, 0.2, STEEL, "Metal", { rz = 0.5 })
	put("BayStair", -0.5, -1.7, 0.8, 1.6, 0.2, 0.8, IRON, "Metal")
	put("BayBulb", 0.5, 1.5, 0.9, 0.5, 0.5, 0.5, "#ffe2a8", "Neon")
end

-- The lantern room's great lens on its turntable, y its floor.
function Windows.lens(out: Out, u: number, y: number, v: number)
	local e = { lod = "near" }
	post(out, "LensFloor", u, y, v, 0.3, 11.6, IRON, "Metal", e)
	post(out, "LensTable", u, y + 0.3, v, 1.8, 4.4, "#c9a24a", "Metal", e)
	for k = 0, 6 do
		local w = 5.6 - math.abs(k - 3) * 0.9
		post(out, "LensRing", u, y + 2.4 + k * 0.9, v, 0.6, w, if k % 2 == 0 then "#dff1ea" else "#c4e2da", "SmoothPlastic", { lod = "near", t = 0.45 })
	end
	post(out, "LensFlame", u, y + 3.4, v, 4, 1.5, "#ffe2a0", "Neon", e)
	post(out, "LensCap", u, y + 8.8, v, 0.6, 3.2, "#c9a24a", "Metal", e)
end

-- The foghorn keeper's hut: a bed, a stove with the kettle on, charts, a table laid for one.
function Windows.hut(b: any): Out
	local out: Out = {}
	local u, v, y, top = b.u, b.v, b.y, b.y + b.h - 0.4
	box(out, "HutFloor", "Block", u, y + 0.1, v, b.w - 4, 0.2, b.d - 4, "#6f5136", "WoodPlanks")
	box(out, "HutCeiling", "Block", u, top, v, b.w - 4, 0.3, b.d - 4, "#54483a", "WoodPlanks")
	box(out, "HutRug", "Cylinder", u, y + 0.24, v, 0.1, 11, 8, "#2e4a6b", "Fabric", { rz = HALF_PI })
	-- (Bed in the corner, blue blanket.)
	box(out, "HutBed", "Block", u - 11, y + 1.6, v - 7, 8, 0.8, 4.4, WOOD_D, "Wood")
	box(out, "HutMattress", "Block", u - 11, y + 2.3, v - 7, 7.6, 0.8, 4.1, "#d6d2c4", "Fabric")
	box(out, "HutBlanket", "Block", u - 9.8, y + 2.42, v - 7, 5.4, 0.8, 4.3, "#3f6a8a", "Fabric")
	box(out, "HutPillow", "Egg", u - 13.8, y + 3, v - 7, 1.6, 0.9, 3, "#e6e2d4", "Fabric")
	post(out, "HutStove", u + 11.4, y + 0.4, v - 7.4, 4, 3.4, IRON, "Metal")
	post(out, "HutStoveFoot", u + 11.4, y + 0.2, v - 7.4, 0.3, 4.2, "#6d757a", "Slate")
	box(out, "HutStoveFire", "Block", u + 11.4, y + 1.8, v - 5.68, 1.4, 0.9, 0.16, "#ff9a3c", "Neon", { light = { colour = "#ff9a4a", range = 14, brightness = 0.8 } })
	post(out, "HutStovePipe", u + 11.4, y + 4.4, v - 7.8, b.h - 5, 0.8, IRON, "Metal")
	post(out, "HutKettle", u + 11.2, y + 4.4, v - 6.9, 1.1, 1.4, "#c9a24a", "Metal")
	rod(out, "HutKettleSpout", { u + 10.5, y + 4.8, v - 6.7 }, { u + 9.9, y + 5.5, v - 6.5 }, 0.24, "#c9a24a", "Metal")
	-- (The table under the lamp.)
	box(out, "HutTable", "Block", u + 1, y + 3.1, v - 1, 6, 0.4, 4, WOOD, "Wood")
	for _, a in { -1, 1 } do
		for _, q in { -1, 1 } do
			box(out, "HutTableLeg", "Block", u + 1 + a * 2.6, y + 1.6, v - 1 + q * 1.6, 0.4, 2.8, 0.4, WOOD_D, "Wood")
		end
	end
	post(out, "HutPlate", u + 0.4, y + 3.3, v - 0.6, 0.12, 1.6, "#d6dade", "SmoothPlastic")
	post(out, "HutMug", u + 2.2, y + 3.3, v - 0.4, 0.8, 0.7, "#3f6a8a", "SmoothPlastic")
	box(out, "HutChair", "Block", u + 1, y + 2.1, v + 2.6, 2.2, 0.3, 2.1, WOOD_D, "Wood")
	for _, a in { -0.9, 0.9 } do
		for _, b in { -0.85, 0.95 } do
			box(out, "HutChairLeg", "Block", u + 1 + a, y + 1, v + 2.6 + b, 0.3, 2, 0.3, WOOD_D, "Wood")
		end
	end
	box(out, "HutChairBack", "Block", u + 1, y + 3.7, v + 3.6, 2.1, 2.8, 0.3, WOOD_D, "Wood")
	-- (A sea chart in a frame: the island and its shallows, the road out to it, the light, a compass.)
	do
		local at = v - b.d / 2 + 2.1
		local function mark(n: string, s: string, a: number, h: number, o: number, w: number, hh: number, c: string, rz: number?)
			box(out, n, s, u + a, y + 6.9 + h, at + o, w, hh, 0.05, c, "SmoothPlastic", { rz = rz })
		end
		box(out, "HutChartFrame", "Block", u, y + 6.9, at, 6.4, 4.6, 0.2, WOOD_D, "Wood")
		mark("HutChart", "Block", 0, 0, 0.12, 6, 4.2, PAPER)
		mark("HutChartSea", "Block", 0, 0, 0.15, 5.5, 3.7, "#7fa6b8")
		mark("HutChartShoal", "Egg", -0.5, 0.45, 0.18, 3.5, 2.3, "#a9c8cf")
		mark("HutChartLand", "Egg", -0.5, 0.45, 0.21, 2.5, 1.5, "#c9b57c")
		mark("HutChartLand", "Egg", -1.1, 0.75, 0.215, 1.2, 1.1, "#c9b57c", 0.5)
		mark("HutChartPrison", "Block", -0.45, 0.4, 0.25, 1.1, 0.7, "#6b5844")
		mark("HutChartYard", "Block", -0.45, 0.4, 0.27, 0.8, 0.42, "#d8c79a")
		for k = 0, 4 do
			mark("HutChartRoad", "Block", -0.42 + k * 0.05, -0.55 - k * 0.27, 0.24, 0.08, 0.17, "#7a2f2c")
		end
		mark("HutChartLight", "Block", -0.62, 1.05, 0.26, 0.2, 0.2, "#c43f3a", math.pi / 4)
		mark("HutChartCompass", "Block", 1.95, -0.95, 0.19, 0.95, 0.09, "#2e4a6b")
		mark("HutChartCompass", "Block", 1.95, -0.95, 0.2, 0.09, 1.25, "#2e4a6b")
		mark("HutChartCompass", "Block", 1.95, -0.95, 0.22, 0.32, 0.32, "#f1ead8", math.pi / 4)
		for k = -1, 1 do
			mark("HutChartGrid", "Block", k * 1.4, 0, 0.165, 0.03, 3.7, "#5f8798")
			mark("HutChartGrid", "Block", 0, k * 0.95, 0.165, 5.5, 0.03, "#5f8798")
		end
	end
	Fit.clock(out, u, y + 11.5, v - b.d / 2 + 2.3, 0)
	rod(out, "HutCord", { u + 1, top, v - 1 }, { u + 1, top - 2, v - 1 }, 0.14, IRON, "Metal")
	post(out, "HutShade", u + 1, top - 2.8, v - 1, 0.8, 3, "#2f5f50", "Metal")
	box(out, "HutBulb", "Ball", u + 1, top - 2.9, v - 1, 1.1, 1.1, 1.1, "#ffe2a8", "Neon", { light = LAMP })
	for k = 0, 1 do
		box(out, "HutOilskin", "Block", u + 6 + k * 2.4, y + 5.4, v + b.d / 2 - 2.6, 1.9, 4.6, 0.7, if k == 0 then "#d9b23a" else "#2c4257", "Fabric")
		box(out, "HutPeg", "Block", u + 6 + k * 2.4, y + 7.9, v + b.d / 2 - 2.5, 0.3, 0.3, 0.8, WOOD_D, "Wood")
	end
	return out
end

return Windows
