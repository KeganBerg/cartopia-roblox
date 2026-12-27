--!strict
-- What lies round the old town's streets (shared/PastTown): the parking lots and lanes behind the
-- shops, back gardens with their washing lines and sheds, the fields and farm lanes, stands of
-- trees, and the hills that close it all in. In the town's own frame (shared/Past). Plain
-- arithmetic, so the tests can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Props = shared("IslandKit")
local Kit = shared("PastKit")

local Land = {}

type Piece = { [string]: any }
type Out = { Piece }
type AddSpot = (string, number, number, number, number?, () -> Out, number?) -> any

local box, post, rod, hash = Props.box, Props.post, Props.rod, Props.hash
local DIRT, GRAVEL = "#a08e6f", "#9a927f"

local function tree(out: Out, u: number, v: number, seed: number, sc: number, kind: string?)
	box(out, "Tree", "Model", u, 0, v, 1, 1, 1, "#4c7a3a", nil, { tree = kind or "oak", sc = sc * (0.85 + 0.4 * hash(seed, 5)), ry = hash(seed, 6) * 6, lod = "both", solid = true, season = "summer" })
end

local function slab(out: Out, n: string, u0: number, u1: number, v0: number, v1: number, top: number, c: string, m: string)
	return box(out, n, "Block", (u0 + u1) / 2, top - 0.3, (v0 + v1) / 2, math.abs(u1 - u0), 0.6, math.abs(v1 - v0), c, m, { lod = "both", solid = true })
end

-- The lot behind a block's shops (su, sv: which quarter of town): its lane, bays, a lamp, bins, a
-- board fence between it and the back gardens.
local function lot(out: Out, su: number, sv: number)
	-- (The spot's middle is (su * 172, sv * 92).)
	slab(out, "BackLot", -88, 88, -20, 18, -0.02, "#77787c", "Asphalt")
	slab(out, "LotWay", su * 88, su * 104, -8, 8, -0.03, "#77787c", "Asphalt")
	for k = 0, 14 do
		if k ~= 7 then
			box(out, "BayLine", "Block", -78 + k * 11, 0.03, sv * 10, 0.35, 0.1, 15, "#efe9da", "SmoothPlastic", { lod = "near" })
		end
	end
	for k = 0, 13 do
		if k ~= 6 and k ~= 7 then
			box(out, "WheelStop", "Block", -72.5 + k * 11, 0.25, sv * 16.4, 6, 0.5, 0.8, "#c3b9a6", "Concrete", { lod = "near" })
		end
	end
	for _, u in { -46, 40 } do
		post(out, "LotLampPost", u, 0, sv * 18.6, 17, 0.6, "#5f4632", "Wood", { lod = "both", solid = true })
		rod(out, "LotLampArm", { u, 16.4, sv * 18.6 }, { u, 17.2, sv * 14 }, 0.25, Kit.IRON, "Metal", { lod = "near" })
		post(out, "LotLampShade", u, 16.4, sv * 14, 0.7, 2.6, Kit.IRON, "Metal", { lod = "near" })
		box(out, "LotLampBulb", "Ball", u, 16.3, sv * 14, 1.1, 1.1, 1.1, "#fff1cf", "Neon", { lod = "both", lamp = "#ffdf9e" })
	end
	-- The board fence, a cap rail along it.
	for k = 0, 10 do
		local u = -80 + k * 16
		box(out, "BoardFence", "Block", u, 2.8, sv * 20, 15.8, 5.6, 0.35, if k % 2 == 0 then "#8f7455" else "#866b4e", "WoodPlanks", { lod = "both", solid = true })
		box(out, "FenceCap", "Block", u, 5.75, sv * 20, 16, 0.3, 0.8, "#6f573e", "Wood", { lod = "near" })
		box(out, "FencePost", "Block", u - 8, 3, sv * 20.3, 0.7, 6.2, 0.7, "#6f573e", "Wood", { lod = "near" })
	end
	-- (Closer together in the lot that the back of the picture house reaches into.)
	local step = if su < 0 and sv > 0 then 35 else 52
	for k = 0, 2 do
		Props.crates(out, -60 + k * step, 0, -sv * 16.5, 2 + k, 31 + k + su * 3 + sv)
	end
end

-- A house's back garden: its frame is the house's own (shared/PastKit.house: 24 by 20, front at
-- -v), so this lies past v = 20.
local function garden(out: Out, i: number)
	local s = if i % 2 == 0 then 1 else -1
	-- The washing line, its sheets and shirts.
	for _, e in { -7, 7 } do
		post(out, "LinePost", e - s * 2, 0, 27, 6.4, 0.35, "#e9e2d0", "Metal", { lod = "near" })
		box(out, "LineArm", "Block", e - s * 2, 6.3, 27, 0.25, 0.25, 3, "#e9e2d0", "Metal", { lod = "near" })
	end
	for _, v in { 25.8, 28.2 } do
		rod(out, "WashLine", { -7 - s * 2, 6.3, v }, { 7 - s * 2, 6.3, v }, 0.08, "#f3efe4", "Fabric", { lod = "fine" })
	end
	for k = 0, 4 do
		local w = if k % 2 == 0 then 2.4 else 1.6
		box(out, "Washing", "Block", -5.4 - s * 2 + k * 2.7, 6.2 - (if k % 2 == 0 then 1.7 else 1.1), 25.8, w, if k % 2 == 0 then 3.4 else 2.2, 0.1, ({ "#f6f2e6", "#8fc1d4", "#f6f2e6", "#e9a0a0", "#f2d9a0" })[(k + i) % 5 + 1], "Fabric", { lod = "near" })
	end
	-- A shed or a vegetable patch, and a tree.
	if i % 3 == 0 then
		local u, v = s * 13, 30
		box(out, "ShedWalls", "Block", u, 3.4, v, 8, 6.8, 7, "#9a8566", "WoodPlanks", { lod = "both", solid = true })
		for _, e in { -1, 1 } do
			box(out, "ShedRoof", "Block", u + e * 2.4, 7.6, v, 5.6, 0.4, 8.2, "#5d5a58", "RoofShingles", { lod = "both", rz = -e * 0.4 })
			local g = box(out, "ShedGable", "Wedge", u + e * 2, 7.6, v, 6.8, 1.6, 4, "#9a8566", "WoodPlanks", { lod = "near" })
			g.ry = -e * math.pi / 2
		end
		box(out, "ShedDoor", "Block", u, 3.2, v - 3.6, 3.4, 6.2, 0.25, "#6b4a30", "WoodPlanks", { lod = "near" })
	else
		local u, v = s * 12.5, 30
		box(out, "VegBed", "Block", u, 0.2, v, 9, 0.5, 8, "#5a4633", "Ground", { lod = "both" })
		for r = 0, 3 do
			for k = 0, 4 do
				box(out, "Lettuce", "Ball", u - 3.4 + k * 1.7, 0.8, v - 2.8 + r * 1.9, 1.1, 0.8, 1.1, ({ "#6fa53f", "#8fbf55", "#b8482f" })[(r + i) % 3 + 1], "Grass", { lod = "near" })
			end
		end
	end
	tree(out, -s * 14, 33, i * 7, 1.1)
end

-- A stand of trees round (0, 0), n of them within r.
local function copse(out: Out, n: number, r: number, seed: number)
	for k = 1, n do
		local a, q = hash(seed, k) * math.pi * 2, math.sqrt(hash(seed, k + 50)) * r
		tree(out, math.sin(a) * q, math.cos(a) * q, seed * 31 + k, 1.25, if hash(seed, 99) < 0.35 then "pine" else "oak")
	end
	for k = 1, 5 do
		local a, q = hash(seed, k + 100) * math.pi * 2, (0.5 + 0.6 * hash(seed, k + 150)) * r
		box(out, "Bush", "Ball", math.sin(a) * q, 1, math.cos(a) * q, 4.4, 3, 4, "#4f7a3a", "Grass", { lod = "near" })
	end
end

-- A field w by d of corn or stubble with bales, a rail fence round it.
local function field(out: Out, w: number, d: number, kind: string, seed: number)
	if kind == "corn" then
		slab(out, "FieldSoil", -w / 2, w / 2, -d / 2, d / 2, 0, "#6f5638", "Ground")
		local n = math.floor(d / 7)
		for k = 0, n - 1 do
			local v = -d / 2 + (k + 0.5) * d / n
			-- (Rows: a leafy hedge's worth of green, tasselled gold on top.)
			box(out, "CornRow", "Block", 0, 2.7, v, w - 4, 5.4, 2.4, if k % 2 == 0 then "#5f8f3a" else "#578537", "Grass", { lod = "both" })
			box(out, "CornTassel", "Block", 0, 5.7, v, w - 4.4, 0.9, 1.2, "#c9a24a", "Grass", { lod = "both" })
			for q = 0, 7 do
				local u = -w / 2 + 6 + q * (w - 12) / 7 + hash(seed, k * 9 + q) * 3
				box(out, "CornEar", "Ball", u, 3.6, v - 1.3, 0.7, 1.6, 0.7, "#f2c230", "SmoothPlastic", { lod = "fine" })
			end
		end
	else
		slab(out, "FieldStubble", -w / 2, w / 2, -d / 2, d / 2, 0, "#c2a45a", "Grass")
		for k = 1, 9 do
			local u, v = (hash(seed, k) - 0.5) * (w - 20), (hash(seed, k + 20) - 0.5) * (d - 20)
			local b = box(out, "HayRoll", "Cylinder", u, 2.6, v, 5, 5.4, 5.4, "#d9b45a", "Fabric", { lod = "both", solid = true, ry = hash(seed, k + 40) * 3 })
			local c = box(out, "HayCore", "Cylinder", u, 2.6, v, 5.1, 3, 3, "#b8923f", "Fabric", { lod = "near" })
			c.ry = b.ry
		end
	end
	for _, s in { -1, 1 } do
		for _, y in { 1.6, 3.1 } do
			box(out, "FieldRail", "Block", 0, y, s * (d / 2 + 3), w + 6, 0.4, 0.3, "#8f7a5c", "Wood", { lod = "near" })
			box(out, "FieldRail", "Block", s * (w / 2 + 3), y, 0, 0.3, 0.4, d + 6, "#8f7a5c", "Wood", { lod = "near" })
		end
		for k = 0, math.floor(w / 14) do
			box(out, "FieldPost", "Block", -w / 2 + k * w / math.floor(w / 14), 1.9, s * (d / 2 + 3), 0.6, 3.9, 0.6, "#7a6548", "Wood", { lod = "near" })
		end
		for k = 0, math.floor(d / 14) do
			box(out, "FieldPost", "Block", s * (w / 2 + 3), 1.9, -d / 2 + k * d / math.floor(d / 14), 0.6, 3.9, 0.6, "#7a6548", "Wood", { lod = "near" })
		end
	end
end

-- The hills all round, in two ranks, the far one paler (the evening's haze).
Land.HILLS = {} :: { { a: number, b: number, w: number, h: number, d: number, far: boolean } }
for rank = 0, 1 do
	local n = if rank == 0 then 26 else 22
	for k = 0, n - 1 do
		local an = (k + 0.4 * hash(k, 200 + rank)) / n * math.pi * 2
		local ra, rb = if rank == 0 then 1010 else 1420, if rank == 0 then 860 else 1280
		local w = 420 + 200 * hash(k, 210 + rank)
		-- (Pushed back from the cannery's sheds: one of them's hollow.)
		local a, b = math.sin(an) * ra, -80 + math.cos(an) * rb
		while math.sqrt((a - 594) ^ 2 + (b - 366) ^ 2) < w / 2 + 90 do
			a += math.sin(an) * 10
			b += math.cos(an) * 10
		end
		table.insert(Land.HILLS, {
			a = a,
			b = b,
			w = w,
			h = (if rank == 0 then 190 else 420) * (0.75 + 0.6 * hash(k, 220 + rank)),
			d = 300 + 120 * hash(k, 230 + rank),
			far = rank == 1,
		})
	end
end

local FIELDS: { { any } } = {
	{ -420, 130, 190, 120, "corn" }, { -640, 150, 170, 150, "hay" }, { -230, 370, 200, 110, "hay" }, { 60, 380, 220, 110, "corn" },
	{ 330, -330, 170, 150, "corn" }, { 560, -240, 200, 170, "hay" }, { -200, -420, 190, 140, "hay" }, { 210, -470, 200, 120, "hay" }, { -640, -130, 120, 70, "corn" },
}

function Land.spots(add: AddSpot, houses: { { [string]: any } })
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			add("lot", su * 168, sv * 88, 0, 220, function()
				local out: Out = {}
				lot(out, su, sv)
				return out
			end)
		end
	end
	for i, h in houses do
		add("garden", h.a, h.b, h.yaw, 200, function()
			local out: Out = {}
			garden(out, i)
			return out
		end, -0.15)
	end
	for i, f in FIELDS do
		add("field", f[1], f[2], 0, 240, function()
			local out: Out = {}
			field(out, f[3], f[4], f[5], i)
			return out
		end, -0.1).wide = true
	end
	-- The lanes to the Steele house (off the ring road's north-west corner) and the cannery (off its
	-- south-east one): packed dirt, in straight stretches.
	for _, l in { { -304, -169, -420, -196 }, { -420, -196, -560, -232 }, { -560, -232, -600, -262 }, { 304, 169, 400, 236 }, { 400, 236, 590, 276 }, { 0, -487, 0, -500 }, { -560, -18, -560, -22 } } do
		local du, dv = l[3] - l[1], l[4] - l[2]
		local len = math.sqrt(du * du + dv * dv)
		add("track", (l[1] + l[3]) / 2, (l[2] + l[4]) / 2, math.atan2(du, dv), 240, function()
			local out: Out = {}
			slab(out, "Track", -9, 9, -len / 2 - 5, len / 2 + 5, -0.01 - (l[1] % 3) * 0.01, DIRT, "Ground")
			for _, s in { -1, 1 } do
				slab(out, "Rut", s * 3.4 - 0.9, s * 3.4 + 0.9, -len / 2, len / 2, 0.03, GRAVEL, "Ground").solid = false
			end
			return out
		end)
	end
	-- Trees: down the back of the blocks, along the lanes, out in the meadows.
	local n = 0
	local function wood(a: number, b: number, count: number, r: number)
		n += 1
		local seed = 400 + n
		add("wood", a, b, 0, 220, function()
			local out: Out = {}
			copse(out, count, r, seed)
			return out
		end, -0.15)
	end
	for _, q in { { -480, -100, 6, 22 }, { -330, -300, 9, 34 }, { -110, -330, 7, 28 }, { 110, -350, 8, 30 }, { 420, -170, 7, 26 }, { 690, -120, 9, 34 }, { 690, 120, 8, 30 }, { 380, 330, 9, 34 }, { -90, 300, 5, 20 }, { -400, 260, 9, 34 }, { -520, 330, 9, 36 }, { -700, 300, 8, 34 }, { -480, -420, 9, 36 }, { -720, -330, 9, 34 }, { -90, -560, 8, 28 }, { 120, -590, 8, 30 }, { 400, -520, 9, 36 }, { 640, -420, 9, 36 }, { 250, 330, 7, 24 }, { 700, 420, 8, 30 }, { -330, 60, 4, 16 }, { -340, -80, 4, 16 } } do
		wood(q[1], q[2], q[3], q[4])
	end
	for i, h in Land.HILLS do
		local s = add("hill", h.a, h.b, (i * 1.7) % 1.2 - 0.6 + math.atan2(h.a, h.b), nil, function()
			local out: Out = {}
			box(out, "Hill", "Ball", 0, -h.h * 0.12, 0, h.w, h.h, h.d, if h.far then "#6f7f86" else "#54783f", if h.far then "SmoothPlastic" else "Grass", { lod = "both" })
			if not h.far then
				-- (Its woods from here: rounded tree tops on the side towards the town.)
				for k = 1, 16 do
					local u = (hash(i, k) - 0.5) * h.w * 0.7
					local t = 0.15 + 0.7 * hash(i, k + 30) -- up the slope
					local r = math.sqrt(math.max(0, 1 - (2 * u / h.w) ^ 2 - t * t))
					local v = -h.d / 2 * r
					box(out, "HillTree", "Ball", u, -h.h * 0.12 + h.h / 2 * t + 6, v, 26, 22 + 8 * hash(i, k + 60), 26, if k % 3 == 0 then "#41672f" else "#4a7035", "Grass", { lod = "both" })
				end
			end
			return out
		end)
		s.hill = true
	end
end

return Land
