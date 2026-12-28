--!strict
-- A kart circuit in the world, as the web game's scene/KartScene.tsx draws it: the tarmac ribbon
-- with its kerbs, white lines, verges and sponsor-board barriers, the chequered line with its grid
-- boxes and the gantry of five start lights, the boost pads and jumps, the theme's ground and
-- scenery round it (the town's shops, trees and towers; the harbour's water, quay, containers,
-- cranes and lighthouse; the canyon's sand, mesas and saguaros), grandstands, tyre walls on the
-- bends and the far hills (KartHorizon.tsx). Built from the converted track (Shared.Game.kart's
-- buildTrack), 10 studs to the web's unit, far from every town; kept between races on the same
-- circuit.
--
-- Also the karts themselves (the racers' own cars at kart size, KART_LEN long) and what a race
-- puts on the road: prize crates, obstacles, dropped hazards and the effects on each kart.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SignText = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SignText")) :: any

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local ModelShelf = require(script.Parent.ModelShelf)
local Detail = require(script.Parent.Detail) :: any
local FlatPaint = require(ReplicatedStorage.Shared.FlatPaint)
local data = require(Game.data) :: any
local K = require(Game.kart) :: any
local obstacles = require(Game.obstacles) :: any
local WINTER = (require(ReplicatedStorage.Shared.Models.Catalog) :: any).SEASON == "winter"
local Paint = require(ReplicatedStorage.Shared.Models.Paint)
local Builder = require(ReplicatedStorage.Shared.Models.Builder) :: any
local Mods = require(ReplicatedStorage.Shared.Models.Mods)
local Panels = require(ReplicatedStorage.Shared.Models.Panels)
local Trim = require(ReplicatedStorage.Shared.Models.Trim)
local Skins = require(ReplicatedStorage.Shared.Models.Skins)

local KartWorld = {}

-- How much bigger a kart is drawn than the race's KART_LEN (see KartWorld.kart).
KartWorld.LOOK = 1.3

KartWorld.S = 10 -- studs per web unit
local S = KartWorld.S
KartWorld.ORIGIN = Vector3.new(-60000, 0, 0) -- far from every town and the drag strip
local ORIGIN = KartWorld.ORIGIN

-- Flat layers' tops, in web units. Roblox's depth buffer can't tell surfaces apart much closer than
-- a quarter stud seen from across the track, so each layer sits 0.025 (a quarter stud) or more
-- over the one below: ground, verge and quay, road, lines, kerbs, and the kerb stripes and the
-- chequered line.
local Y_GROUND, Y_VERGE, Y_ROAD, Y_PAINT, Y_KERB, Y_MARK = -0.035, -0.005, 0.02, 0.045, 0.07, 0.095

-- Each theme's ground, verge, kerbs, barrier and its cap (KartScene THEMES).
local THEMES = {
	town = { ground = "#86d05a", verge = "#86d05a", kerb = { "#e53935", "#fafafa" }, barrier = "#eceff1", cap = "#c62828" },
	docks = { ground = "#9aa3a9", verge = "#b0b6ba", kerb = { "#fbc02d", "#212121" }, barrier = "#cfd8dc", cap = "#fbc02d" },
	-- The town's in winter, when its trees stand snow-laden (Catalog.SEASON).
	townWinter = { ground = "#e8eef3", verge = "#e8eef3", kerb = { "#e53935", "#fafafa" }, barrier = "#cfd8dc", cap = "#c62828" },
	desert = { ground = "#d9a46c", verge = "#c9925a", kerb = { "#e53935", "#fafafa" }, barrier = "#d7ccc8", cap = "#1565c0" },
}
-- The sponsor boards along the barrier, in invented names (KartScene ADS).
local ADS = { "CARTOPIA", "RUSTY'S", "BIG BISON", "TURBO TONIC", "GEARBOX", "NITRO NUTS", "SKYHOPPER", "LUGNUT CO" }
local AD_COLORS = { { "#1565c0", "#ffffff" }, { "#c62828", "#ffeb3b" }, { "#2e7d32", "#ffffff" }, { "#212121", "#ff9100" }, { "#6a1b9a", "#ffffff" }, { "#ffeb3b", "#c62828" }, { "#00838f", "#ffffff" }, { "#ef6c00", "#212121" } }
-- Main Street's shops when the town has none of its own to lend (as the drag strip's).
local FALLBACK = { "pizza", "donut", "burger", "diner", "motel", "carwash", "tires", "gas", "bowling", "icecream", "coffee", "tacos" }
-- The far ridges round each theme (KartHorizon RIDGES).
local RIDGES = {
	town = {
		{ r = 150, depth = 26, lo = 5, hi = 16, seed = 3, base = "#6fa548", top = "#4c8a3a", haze = 0.25 },
		{ r = 182, depth = 30, lo = 22, hi = 50, seed = 7, base = "#5b7f6e", top = "#7e93a8", snow = 40, haze = 0.45 },
	},
	townWinter = {
		{ r = 150, depth = 26, lo = 5, hi = 16, seed = 3, base = "#c9d6da", top = "#e6edf1", haze = 0.25 },
		{ r = 182, depth = 30, lo = 22, hi = 50, seed = 7, base = "#5b7f6e", top = "#7e93a8", snow = 40, haze = 0.45 },
	},
	docks = {
		{ r = 166, depth = 22, lo = 6, hi = 20, seed = 11, base = "#6f9c4f", top = "#4f7f3d", haze = 0.3 },
		{ r = 196, depth = 30, lo = 24, hi = 52, seed = 13, base = "#62806f", top = "#8b9bb0", snow = 44, haze = 0.5 },
	},
	desert = {
		{ r = 150, depth = 24, lo = 6, hi = 22, seed = 17, base = "#c8693a", top = "#a84a2a", steps = 4, haze = 0.22 },
		{ r = 185, depth = 30, lo = 20, hi = 46, seed = 19, base = "#b06a4d", top = "#8a6a7c", haze = 0.45 },
	},
}
KartWorld.FOG = "#d9f2ff"

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

-- A world point from the web's (x, y, z).
local function W(x: number, y: number, z: number): Vector3
	return ORIGIN + Vector3.new(x * S, y * S, z * S)
end
KartWorld.W = W

-- What's painted on the road: how far it stands over the tarmac, and how far up close
-- (shared/FlatPaint), the chequers over the lines and the boost pads' chevrons over the pads.
local LINE_UP = (Y_PAINT - Y_ROAD) * S
local PAINTED: { [string]: { number } } = {
	Line = { LINE_UP, 0.04 },
	GridBox = { LINE_UP + 0.05, 0.06 },
	RacingLine = { LINE_UP + 0.05, 0.05 },
	Checker = { (Y_MARK - Y_ROAD) * S, 0.08 },
	BoostPad = { LINE_UP + 0.05, 0.06 },
	Chevron = { LINE_UP + 0.1, 0.09 },
}

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	local proud = PAINTED[p.Name]
	if proud then
		FlatPaint.mark(p, proud[1], proud[2])
	end
	return p
end
KartWorld.part = part

-- A seeded random 0..1 (RaceVenues rand).
local function rand(seed: number): () -> number
	local s = seed * 9301 + 49297
	return function(): number
		s = (s * 16807) % 2147483647
		return s / 2147483647
	end
end

local function library(kind: string, id: string): Model?
	local src = ModelShelf.find(kind, id)
	if not src then
		return nil
	end
	local m = src:Clone() :: Model
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m
end

-- Detail by distance. A town circuit is lined with a hundred-odd shops of about fifty parts each,
-- far too many for a phone, so a shop or tree further than MID web units from the camera keeps
-- only its biggest few parts (its body and roof; a tree's crown), a shop within MID its biggest
-- SHOP_MID (the sign, awning and windows), and only within NEAR is it whole; the kerbs' stripes
-- are drawn within STRIPES_NEAR. KartWorld.detail(at) sets which are which.
local NEAR, MID, STRIPES_NEAR = 16, 26, 45
local SHOP_KEEP, SHOP_MID, TREE_KEEP = 3, 12, 2
type Far = { at: Vector3, r2: number, extra: { { any } }, shown: boolean }
local fars: { Far } = {}
local function farParts(list: { BasePart }, at: Vector3, near: number)
	local extra = {}
	for _, p in list do
		table.insert(extra, { p, p.Parent })
	end
	table.insert(fars, { at = at, r2 = (near * S) ^ 2, extra = extra, shown = true })
end
local function far(m: Model, keep: number, mid: number?)
	local list = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	-- Lettered parts (a shop's sign) first, as they read from far off, then the biggest.
	local rank = {}
	for _, p in list do
		rank[p] = p.Size.X * p.Size.Y * p.Size.Z + if p:FindFirstChildWhichIsA("SurfaceGui") then 1e12 else 0
	end
	table.sort(list, function(a, b)
		return rank[a] > rank[b]
	end)
	local signs = 0
	for _, p in list do
		if rank[p] >= 1e12 then
			signs += 1
		end
	end
	keep += signs
	mid = if mid then mid + signs else nil
	local at = m:GetPivot().Position
	if mid and mid < #list then
		farParts(table.move(list, keep + 1, mid, 1, {}), at, MID)
		keep = mid
	end
	farParts(table.move(list, keep + 1, #list, 1, {}), at, NEAR)
end

-- Shows each shop's and tree's whole model near `at` (a world position, the camera's) and only
-- its biggest parts further off.
function KartWorld.detail(at: Vector3)
	for _, f in fars do
		local d = f.at - at
		local near = d.X * d.X + d.Z * d.Z < f.r2
		if near ~= f.shown then
			f.shown = near
			for _, e in f.extra do
				e[1].Parent = if near then e[2] else nil
			end
		end
	end
end

-- Lettering on one face of a part (render.mjs draws it too).
local function sign(p: BasePart, text: string, fg: string, bg: string, face: Enum.NormalId?)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundColor3 = hex(bg)
	l.TextColor3 = hex(fg)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.LuckiestGuy
	-- (A clear margin round the words, room for the shift to the middle: shared/SignText.)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
	pad.Parent = l
	SignText.mark(l, "LuckiestGuy")
	l.Parent = g
	g.Parent = p
end

-- ── Track geometry ─────────────────────────────────────────────────────────────────────────────

-- The lap cut into straight runs, from point i0 to point i1 (i1 may be n, the start again), as
-- long as every point between stays within tol of one straight box at each offset across the
-- track in offs. Straights become one long part and bends a few short ones, which keeps a circuit
-- light enough for a phone.
local function chordOk(t: any, i0: number, k: number, m: number, offs: { number }, tol: number): boolean
	local n = t.n
	local j = k % n
	local ax, az = t.x[i0] + t.nx[i0] * m, t.z[i0] + t.nz[i0] * m
	local dx, dz = t.x[j] + t.nx[j] * m - ax, t.z[j] + t.nz[j] * m - az
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		return false
	end
	dx, dz = dx / len, dz / len
	-- The run's own left, the way the track's normals point.
	local lx, lz = -dz, dx
	if lx * t.nx[i0] + lz * t.nz[i0] < 0 then
		lx, lz = -lx, -lz
	end
	for p = i0 + 1, k - 1 do
		local q = p % n
		for _, o in offs do
			local qx, qz = t.x[q] + t.nx[q] * o - ax, t.z[q] + t.nz[q] * o - az
			local along = qx * dx + qz * dz
			if math.abs(qx * lx + qz * lz - (o - m)) > tol or along < -tol or along > len + tol then
				return false
			end
		end
	end
	return true
end

local function runs(t: any, m: number, offs: { number }, tol: number, maxLen: number): { { number } }
	local n = t.n
	local out = {}
	local i0 = 0
	while i0 < n do
		local best = i0 + 1
		local k = i0 + 2
		local s = math.sqrt((t.x[(i0 + 1) % n] - t.x[i0]) ^ 2 + (t.z[(i0 + 1) % n] - t.z[i0]) ^ 2)
		while k <= n do
			s += math.sqrt((t.x[k % n] - t.x[k - 1]) ^ 2 + (t.z[k % n] - t.z[k - 1]) ^ 2)
			if s > maxLen or not chordOk(t, i0, k, m, offs, tol) then
				break
			end
			best = k
			k += 1
		end
		table.insert(out, { i0, best })
		i0 = best
	end
	return out
end

-- One box per run at offset m, w wide, its ends pushed out far enough to close the gap round the
-- outside of each joint (closed: the last run meets the first). Calls make(cframe, size).
local function boxes(t: any, list: { { number } }, m: number, w: number, top: number, thick: number, closed: boolean, make: (CFrame, Vector3) -> ())
	local n = t.n
	local dirs = {}
	for r, run in list do
		local i, j = run[1] % n, run[2] % n
		dirs[r] = math.atan2(t.x[j] + t.nx[j] * m - t.x[i] - t.nx[i] * m, t.z[j] + t.nz[j] * m - t.z[i] - t.nz[i] * m)
	end
	local function gap(a: number?, b: number?): number
		if not a or not b then
			return 0.03
		end
		local d = (b - a + math.pi) % (2 * math.pi) - math.pi
		return w / 2 * math.abs(math.tan(math.clamp(d, -1.3, 1.3) / 2)) + 0.03
	end
	for r, run in list do
		local i, j = run[1] % n, run[2] % n
		local x0, z0 = t.x[i] + t.nx[i] * m, t.z[i] + t.nz[i] * m
		local x1, z1 = t.x[j] + t.nx[j] * m, t.z[j] + t.nz[j] * m
		local dx, dz = x1 - x0, z1 - z0
		local len = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
		local prev, nxt = dirs[r - 1], dirs[r + 1]
		if closed then
			prev, nxt = dirs[(r - 2) % #list + 1], dirs[r % #list + 1]
		end
		local e0, e1 = gap(prev, dirs[r]), gap(dirs[r], nxt)
		local cx, cz = (x0 + x1) / 2 + dx / len * (e1 - e0) / 2, (z0 + z1) / 2 + dz / len * (e1 - e0) / 2
		make(CFrame.new(W(cx, top - thick / 2, cz)) * CFrame.Angles(0, dirs[r], 0), Vector3.new(w * S, thick * S, (len + e0 + e1) * S))
	end
end

-- A strip following the centre line between two offsets across it (+ is left), its top at `top`
-- (web units), in straight runs that keep within tol of the true curve (0.1 units, a stud,
-- unless said). widen: how much further it reaches each side, where a strip laid over it hides
-- the edge, so it can follow the curve more loosely.
local TOL = 0.1
local function ribbon(into: Instance, t: any, a: number, b: number, top: number, thick: number, color: Color3, name: string, material: Enum.Material?, tol: number?, widen: number?)
	local m, w = (a + b) / 2, math.abs(b - a)
	boxes(t, runs(t, m, { a, m, b }, tol or TOL, 150), m, w + 2 * (widen or 0), top, thick, true, function(cf, size)
		part({ Name = name, Size = size, CFrame = cf, Color = color, Material = material or Enum.Material.SmoothPlastic }, into)
	end)
end

-- How far round the lap each point is.
local function laps(t: any): { [number]: number }
	local at, s = {}, 0
	for i = 0, t.n - 1 do
		at[i] = s
		local j = (i + 1) % t.n
		s += math.sqrt((t.x[j] - t.x[i]) ^ 2 + (t.z[j] - t.z[i]) ^ 2)
	end
	return at
end

-- A kerb, striped every unit of the lap: one colour laid in long runs, the other as a stripe on
-- top of it every other unit.
local function kerb(into: Instance, t: any, a: number, b: number, cols: { string })
	local m, w = (a + b) / 2, math.abs(b - a)
	ribbon(into, t, a, b, Y_KERB, 0.3, hex(cols[2]), "Kerb")
	local at = laps(t)
	local stripes = {}
	local i = 0
	while i < t.n do
		local u = math.floor(at[i])
		local j = i + 1
		while j < t.n and math.floor(at[j]) == u do
			j += 1
		end
		if u % 2 == 0 then
			table.insert(stripes, { i, j })
		end
		i = j
	end
	-- Drawn near the camera only, eight stripes at a time.
	local chunk, sum = {}, Vector3.zero
	local function flush()
		if #chunk > 0 then
			farParts(chunk, sum / #chunk, STRIPES_NEAR)
			chunk, sum = {}, Vector3.zero
		end
	end
	boxes(t, stripes, m, w, Y_MARK, 0.3, false, function(cf, size)
		table.insert(chunk, part({ Name = "KerbStripe", Size = size, CFrame = cf, Color = hex(cols[1]) }, into))
		sum += cf.Position
		if #chunk == 8 then
			flush()
		end
	end)
	flush()
end

-- A barrier at offset o: the wall, with the sponsor boards on the side that faces the track (an ad
-- every 2 units of the lap, as the web's texture) and the coloured cap along its top. The wall is
-- one part for each straight run, lettered with as many ads as fit along it.
local function barrier(into: Instance, t: any, o: number, wall: Color3, cap: Color3)
	local sg = if o > 0 then 1 else -1
	local ad = 0
	local list = runs(t, o + sg * 0.095, { o - sg * 0.03, o + sg * 0.22 }, TOL, 16)
	boxes(t, list, o + sg * 0.08, 0.28, 0.68, 0.04, true, function(cf, size)
		part({ Name = "Cap", Size = size, CFrame = cf, Color = cap }, into)
	end)
	boxes(t, list, o + sg * 0.095, 0.25, 0.64, 0.64, true, function(cf, size)
		local count = math.max(1, math.floor(size.Z / (2 * S) + 0.5))
		local p = part({ Name = "Barrier", Size = size, CFrame = cf, Color = wall }, into)
		local g = Instance.new("SurfaceGui")
		-- The lettering faces the track: the part's -X side on the left barrier, +X on the right.
		g.Face = if sg > 0 then Enum.NormalId.Left else Enum.NormalId.Right
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 10
		g:SetAttribute("Strip", count)
		for k = 0, count - 1 do
			local c = ad % #ADS + 1
			ad += 1
			local l = Instance.new("TextLabel")
			l.Position = UDim2.fromScale(k / count, 0)
			l.Size = UDim2.fromScale(1 / count, 1)
			l.BorderSizePixel = 0
			l.BackgroundColor3 = hex(AD_COLORS[c][1])
			l.TextColor3 = hex(AD_COLORS[c][2])
			l.Text = ADS[c]
			l.TextScaled = true
			l.Font = Enum.Font.LuckiestGuy
			-- (A clear margin round the words, room for the shift to the middle: shared/SignText.)
			local pad = Instance.new("UIPadding")
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
			pad.Parent = l
			SignText.mark(l, "LuckiestGuy")
			l.Parent = g
		end
		g.Parent = p
	end)
end

-- Spots beside the track (kartSpots.ts useSpots): clear of it by a margin, along either side,
-- and which side is the outside of a bend.
local function spots(t: any)
	local cell = 8
	local grid: { [string]: { number } } = {}
	for i = 0, t.n - 1 do
		local k = `{math.floor(t.x[i] / cell)},{math.floor(t.z[i] / cell)}`
		local l = grid[k] or {}
		table.insert(l, i)
		grid[k] = l
	end
	-- What's built already (the grandstands): { x, z, ry, half its width, its near side, its far
	-- side }, which nothing after it may stand in.
	local taken: { { number } } = {}
	local function clearOf(x: number, z: number, d: number): boolean
		local room = math.max(0.6, d - t.wall)
		for _, b in taken do
			local at = CFrame.Angles(0, -b[3], 0) * Vector3.new(x - b[1], 0, z - b[2])
			if math.abs(at.X) < b[4] + room and at.Z < b[5] + room and at.Z > b[6] - room then
				return false
			end
		end
		local r = math.ceil(d / cell)
		local cx, cz = math.floor(x / cell), math.floor(z / cell)
		for a = -r, r do
			for b = -r, r do
				for _, i in grid[`{cx + a},{cz + b}`] or {} do
					if (t.x[i] - x) ^ 2 + (t.z[i] - z) ^ 2 < d * d then
						return false
					end
				end
			end
		end
		return true
	end
	local function along(step: number, off: number, side: number, clear: number, seed: number, jitter: number?): { any }
		local r = rand(seed)
		local out = {}
		local s = r() * step
		while s < t.n do
			local i = math.floor(s)
			local o = side * (t.wall + off + r() * (jitter or 0))
			local x, z = t.x[i] + t.nx[i] * o, t.z[i] + t.nz[i] * o
			if clearOf(x, z, t.wall + clear) then
				table.insert(out, { x = x, z = z, ry = math.atan2(-t.nx[i] * side, -t.nz[i] * side), i = i, r = r })
			end
			s += step * (0.75 + r() * 0.5)
		end
		return out
	end
	local function outside(i: number): number
		return if t.curve[i] < 0 then 1 else -1
	end
	return { clearOf = clearOf, along = along, outside = outside, taken = taken }
end

-- A box in a spot's own frame: (lx, ly, lz) from its middle, turned ry.
local function boxAt(into: Instance, x: number, z: number, ry: number, lx: number, ly: number, lz: number, sx: number, sy: number, sz: number, color: string, extra: { [string]: any }?): Part
	local cf = CFrame.new(W(x, 0, z)) * CFrame.Angles(0, ry, 0) * CFrame.new(lx * S, ly * S, lz * S)
	local props: { [string]: any } = { Size = Vector3.new(sx * S, sy * S, sz * S), CFrame = cf, Color = hex(color) }
	for k, v in extra or {} do
		props[k] = v
	end
	return part(props, into)
end

local function cylinderUp(into: Instance, x: number, y: number, z: number, r: number, h: number, color: string): Part
	return part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(h * S, r * 2 * S, r * 2 * S), CFrame = CFrame.new(W(x, y, z)) * CFrame.Angles(0, 0, math.pi / 2), Color = hex(color) }, into)
end

-- The tarmac and everything painted on it or lining it.
local function surface(into: Instance, t: any, th: any)
	local kw = 0.55
	-- The road reaches a little under the kerbs, which hide its edge.
	ribbon(into, t, -t.half, t.half, Y_ROAD, 0.3, hex("#868c93"), "Road", nil, 0.15, 0.15)
	kerb(into, t, t.half, t.half + kw, th.kerb)
	kerb(into, t, -t.half - kw, -t.half, th.kerb)
	-- The verge, where it isn't the ground's own colour already (the town's grass, the quay).
	if th.verge ~= th.ground and t.def.theme ~= "docks" then
		local verge = hex(th.verge)
		ribbon(into, t, t.half + kw, t.wall + 0.3, Y_VERGE, 0.3, verge, "Verge", nil, 0.1, 0.1)
		ribbon(into, t, -t.wall - 0.3, -t.half - kw, Y_VERGE, 0.3, verge, "Verge", nil, 0.1, 0.1)
	end
	local white = hex("#f5f5f5")
	ribbon(into, t, t.half - 0.32, t.half - 0.2, Y_PAINT, 0.3, white, "Line")
	ribbon(into, t, -t.half + 0.2, -t.half + 0.32, Y_PAINT, 0.3, white, "Line")
	barrier(into, t, t.wall, hex(th.barrier), hex(th.cap))
	barrier(into, t, -t.wall, hex(th.barrier), hex(th.cap))
end

-- The chequered line, the six painted grid boxes, and the gantry with its sign and five lights.
-- Returns the lights, left to right.
local function startLine(into: Instance, t: any): { BasePart }
	local h = math.atan2(t.tx[0], t.tz[0])
	local w = t.wall * 2 + 0.6
	local base = CFrame.new(W(t.x[0], 0, t.z[0])) * CFrame.Angles(0, h, 0)
	-- Two rows of squares across the road.
	local cells = math.max(2, math.floor(t.half * 2 / 0.5))
	local cw = t.half * 2 / cells
	for row = 0, 1 do
		for c = 0, cells - 1 do
			part({ Name = "Checker", Size = Vector3.new(cw * S, 0.3, 0.5 * S), CFrame = base * CFrame.new((-t.half + (c + 0.5) * cw) * S, Y_MARK * S - 0.15, (row - 0.5) * 0.5 * S), Color = if (row + c) % 2 == 0 then hex("#ffffff") else hex("#111111") }, into)
		end
	end
	for k = 0, 5 do
		local row, col = k // 2, if k % 2 == 1 then -1 else 1
		local i = (t.n - 6 - row * 4 + t.n) % t.n
		local off = col * t.half * 0.45 + (if row % 2 == 1 then 0.4 else -0.4)
		local bx, bz, bh = t.x[i] + t.nx[i] * off, t.z[i] + t.nz[i] * off, math.atan2(t.tx[i], t.tz[i])
		for _, l in { { -0.55, 0, 0.08, 1.6 }, { 0.55, 0, 0.08, 1.6 }, { 0, 0.78, 1.18, 0.08 } } do
			part({ Name = "GridBox", Size = Vector3.new(l[3] * S, 0.3, l[4] * S), CFrame = CFrame.new(W(bx, Y_PAINT, bz) - Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, bh, 0) * CFrame.new(l[1] * S, 0, l[2] * S), Color = hex("#fafafa") }, into)
		end
	end
	local gantry = Instance.new("Model")
	gantry.Name = "Gantry"
	gantry.Parent = into
	for _, sd in { -1, 1 } do
		part({ Name = "Post", Size = Vector3.new(0.4, 4.6, 0.4) * S, CFrame = base * CFrame.new(sd * w / 2 * S, 2.3 * S, 0), Color = hex("#37474f") }, gantry)
	end
	part({ Name = "Beam", Size = Vector3.new(w + 0.4, 0.9, 0.5) * S, CFrame = base * CFrame.new(0, 4.4 * S, 0), Color = hex("#263238") }, gantry)
	for _, f in { 1, -1 } do
		local p = part({ Name = "Sign", Size = Vector3.new(w * 0.62, 0.7, 0.02) * S, CFrame = base * CFrame.new(0, 4.4 * S, f * 0.26 * S) * CFrame.Angles(0, if f > 0 then math.pi else 0, 0), Color = hex("#c62828") }, gantry)
		sign(p, "CARTOPIA GRAND PRIX", "#ffffff", "#c62828")
	end
	-- Chequered flags either side of the sign, on the side the karts come from.
	for _, sd in { -1, 1 } do
		for cx = 0, 3 do
			for cy = 0, 1 do
				part({ Name = "Flag", Size = Vector3.new(0.35, 0.35, 0.02) * S, CFrame = base * CFrame.new((sd * (w * 0.31 + 0.9) + (cx - 1.5) * 0.35) * S, (4.4 + (cy - 0.5) * 0.35) * S, -0.27 * S), Color = if (cx + cy) % 2 == 0 then hex("#ffffff") else hex("#111111") }, gantry)
			end
		end
	end
	part({ Name = "LightBox", Size = Vector3.new(3.4, 0.6, 0.3) * S, CFrame = base * CFrame.new(0, 3.6 * S, -0.3 * S), Color = hex("#111111") }, gantry)
	part({ Name = "Hanger", Size = Vector3.new(0.1, 0.5, 0.1) * S, CFrame = base * CFrame.new(w * 0.12 * S, 4.15 * S, -0.3 * S), Color = hex("#111111") }, gantry)
	local lamps = {}
	for i = 0, 4 do
		lamps[i + 1] = part({ Name = `Lamp{i + 1}`, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, 0.4, 0.4) * S, CFrame = base * CFrame.new((-1.3 + i * 0.65) * S, 3.6 * S, -0.47 * S) * CFrame.Angles(0, math.pi / 2, 0), Color = hex("#3a1010") }, gantry)
	end
	return lamps
end

-- Boost pads (glowing chevrons) and the jumps.
local function pads(into: Instance, t: any)
	for _, p in t.boosts do
		local cf = CFrame.new(W(p.x, Y_PAINT, p.z)) * CFrame.Angles(0, p.h, 0)
		part({ Name = "BoostPad", Size = Vector3.new(p.w * S, 0.3, p.l * S), CFrame = cf * CFrame.new(0, -0.1, 0), Color = hex("#ff6d00"), Material = Enum.Material.Neon }, into)
		-- Three chevrons pointing the way to go.
		for c = 0, 2 do
			local z = (-p.l / 2 + 0.9 + c * 1.2)
			for _, sd in { -1, 1 } do
				part({ Name = "Chevron", Size = Vector3.new(0.18 * S, 0.3, p.w * 0.55 * S), CFrame = cf * CFrame.new(sd * p.w * 0.2 * S, -0.05, z * S) * CFrame.Angles(0, sd * math.rad(55), 0), Color = hex(if c % 2 == 1 then "#ffe082" else "#fff8e1"), Material = Enum.Material.Neon }, into)
			end
		end
	end
	for _, p in t.ramps do
		local cf = CFrame.new(W(p.x, 0, p.z)) * CFrame.Angles(0, p.h, 0)
		local h = 0.5
		for _, sd in { -1, 1 } do
			local kick = part({ Name = "Ramp", Size = Vector3.new(p.w, 0.06, p.l * 0.4) * S, CFrame = cf * CFrame.new(0, h / 2 * S, sd * p.l * 0.33 * S) * CFrame.Angles(sd * 0.42, 0, 0), Color = hex("#ffd600") }, into)
			-- Black hazard stripes over the yellow.
			for k = 0, math.floor(p.w / 0.8) - 1 do
				part({ Name = "Stripe", Size = Vector3.new(0.3, 0.07, p.l * 0.4) * S, CFrame = kick.CFrame * CFrame.new((-p.w / 2 + 0.4 + k * 0.8) * S, 0.02, 0), Color = hex("#212121") }, into)
			end
		end
		part({ Name = "RampTop", Size = Vector3.new(p.w - 0.02, h - 0.04, p.l * 0.5) * S, CFrame = cf * CFrame.new(0, (h / 2 - 0.02) * S, 0), Color = hex("#455a64") }, into)
		for _, sd in { -1, 1 } do
			part({ Name = "RampRail", Size = Vector3.new(0.12, h + 0.1, p.l * 0.9) * S, CFrame = cf * CFrame.new(sd * (p.w / 2 + 0.06) * S, h / 2 * S, 0), Color = hex("#ffd600") }, into)
		end
	end
end

-- The ghost racing line painted on the road (KartScene RacingLine): dashes along the AI's line,
-- green where it's flat out, through amber to red before a bend that needs braking.
local LINE_COLS = { hex("#39e07a"), hex("#ffc23d"), hex("#ff4d4d") }
local function racingLine(into: Instance, t: any)
	local rl = K.racingLine(t)
	local off, heat = rl.off, rl.heat
	-- Each dash is the run of pieces between two gaps, drawn as one part.
	local s = 0
	local dash: { number }? = nil
	local function draw(i0: number, i1: number)
		local i, j = i0, i1 % t.n
		local h = heat[(i0 + (i1 - i0) // 2) % t.n]
		local c = if h < 0.5 then LINE_COLS[1]:Lerp(LINE_COLS[2], h * 2) else LINE_COLS[2]:Lerp(LINE_COLS[3], (h - 0.5) * 2)
		local x0, z0 = t.x[i] + t.nx[i] * off[i], t.z[i] + t.nz[i] * off[i]
		local x1, z1 = t.x[j] + t.nx[j] * off[j], t.z[j] + t.nz[j] * off[j]
		local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		part({ Name = "RacingLine", Size = Vector3.new(0.32 * S, 0.3, (len + 0.02) * S), CFrame = CFrame.new(W((x0 + x1) / 2, Y_PAINT, (z0 + z1) / 2) - Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, math.atan2(x1 - x0, z1 - z0), 0), Color = c, Transparency = 0.4 }, into)
	end
	for i = 0, t.n - 1 do
		local j = (i + 1) % t.n
		s += math.sqrt((t.x[j] - t.x[i]) ^ 2 + (t.z[j] - t.z[i]) ^ 2)
		if math.floor(s / 1.6) % 2 == 1 then
			if dash then
				draw(dash[1], dash[2])
				dash = nil
			end
		elseif dash then
			dash[2] = i + 1
		else
			dash = { i, i + 1 }
		end
	end
	if dash then
		draw(dash[1], dash[2])
	end
end

-- Large flat plates (Roblox parts stop at 2048 studs) covering `size` web units round the middle.
local function plates(into: Instance, size: number, y: number, thick: number, color: string, name: string, material: Enum.Material?)
	local n = math.ceil(size * S / 2000)
	local each = size / n
	for a = 0, n - 1 do
		for b = 0, n - 1 do
			part({ Name = name, Size = Vector3.new(each * S, thick * S, each * S), CFrame = CFrame.new(W(-size / 2 + (a + 0.5) * each, y - thick / 2, -size / 2 + (b + 0.5) * each)), Color = hex(color), Material = material or Enum.Material.SmoothPlastic }, into)
		end
	end
end

-- Grandstands along the start straight and tyre walls on the outside of tight bends (Trackside).
local function trackside(into: Instance, t: any, sp: any)
	for k, pick in { { (t.n - 22) % t.n, 1 }, { 8, -1 }, { (t.n - 40) % t.n, -1 } } do
		local i0, side = pick[1], pick[2]
		local o = side * (t.wall + 2.6)
		local x, z = t.x[i0] + t.nx[i0] * o, t.z[i0] + t.nz[i0] * o
		if not sp.clearOf(x, z, t.wall + 2) then
			continue
		end
		local h = math.atan2(-t.nx[i0] * side, -t.nz[i0] * side)
		local width, rows = 14, 5
		table.insert(sp.taken, { x, z, h, width / 2 + 0.3, 0.5, -rows * 0.7 - 0.4 })
		for r = 0, rows - 1 do
			boxAt(into, x, z, h, 0, 0.17 + r * 0.2, -r * 0.7, width, 0.35 + r * 0.4, 0.7, if r % 2 == 1 then "#cfd8dc" else "#b0bec5", { Name = "Stand" })
		end
		local roof = if k % 2 == 0 then "#1565c0" else "#c62828"
		local seat = if k % 2 == 0 then "#1e6fd0" else "#d43a34"
		for _, sd in { -1, 1 } do
			boxAt(into, x, z, h, sd * (width / 2 - 0.1), 1.6 + rows * 0.2, -rows * 0.7 + 0.3, 0.12, 3.2 + rows * 0.4, 0.12, "#455a64", { Name = "Post" })
		end
		boxAt(into, x, z, h, 0, 3.3 + rows * 0.4, -rows * 0.35 + 0.2, width + 0.4, 0.15, rows * 0.7 + 0.6, roof, { Name = "Roof" })
		-- Coloured benches with their backs along each row, a stair up each end and a rail in front.
		for r = 0, rows - 1 do
			local y = 0.345 + r * 0.4
			boxAt(into, x, z, h, 0, y + 0.07, -r * 0.7 - 0.02, width - 1.6, 0.14, 0.3, seat, { Name = "Bench" })
			boxAt(into, x, z, h, 0, y + 0.26, -r * 0.7 - 0.27, width - 1.6, 0.2, 0.06, seat, { Name = "BenchBack" })
		end
		boxAt(into, x, z, h, 0, 0.62, 0.42, width, 0.05, 0.05, "#455a64", { Name = "Rail" })
		for q = 0, 7 do
			boxAt(into, x, z, h, -width / 2 + 0.05 + q * (width - 0.1) / 7, 0.4, 0.42, 0.05, 0.45, 0.05, "#455a64", { Name = "Rail" })
		end
		boxAt(into, x, z, h, 0, rows * 0.2 + 0.35, -rows * 0.7 + 0.28, width, rows * 0.4 + 0.7, 0.08, "#263b5e", { Name = "StandBack" })
		-- The crowd: a fan in a bright top along each row, built like the rest of the game's people
		-- (shoulders, arms up on some, a head and hair); half as many on a phone. (They were flat
		-- cut-outs until 2026-12-28.)
		local rr = rand(41 + k)
		local skins = { "#f1c9a5", "#d9a077", "#a86f4a", "#7a4b30" }
		local hairs = { "#2b1b12", "#5a3a22", "#d9a441", "#1c1c1c", "#8a3b1e" }
		local tops = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#ffffff", "#00acc1" }
		local lite = Detail.phone() or Detail.low()
		for r = 0, rows - 1 do
			for c = 0, math.floor((width - 1.8) / 0.62) - 1 do
				local top, skin, hair = tops[math.floor(rr() * #tops) + 1], skins[math.floor(rr() * #skins) + 1], hairs[math.floor(rr() * #hairs) + 1]
				local tall, up = 0.9 + rr() * 0.2, rr() < 0.25
				if (c * 7 + r * 3) % 5 == 0 or (lite and (c + r) % 2 == 0) then
					continue
				end
				local lx = -width / 2 + 1.1 + c * 0.62 + (r % 2) * 0.2
				local y, lz = 0.345 + r * 0.4 + 0.14, -r * 0.7 - 0.02
				boxAt(into, x, z, h, lx, y + 0.17 * tall, lz, 0.25, 0.34 * tall, 0.16, top, { Name = "Fan" })
				boxAt(into, x, z, h, lx, y + 0.45 * tall, lz + 0.01, 0.19, 0.19, 0.18, skin, { Name = "FanHead" })
				boxAt(into, x, z, h, lx, y + 0.55 * tall, lz - 0.015, 0.21, 0.09, 0.2, hair, { Name = "FanHair" })
				if not lite then
					for _, sd in { -1, 1 } do
						boxAt(into, x, z, h, lx + sd * 0.17, y + (if up then 0.46 else 0.2) * tall, lz + (if up then 0 else 0.03), 0.08, 0.3 * tall, 0.1, if up then skin else top, { Name = "FanArm" })
					end
				end
			end
		end
	end
	local i = 0
	while i < t.n do
		if math.abs(t.curve[i]) >= 0.07 then
			local sd = sp.outside(i)
			for k, extra in { 0.55, 1.05 } do
				local o = sd * (t.wall + extra)
				local x, z = t.x[i] + t.nx[i] * o, t.z[i] + t.nz[i] * o
				if sp.clearOf(x, z, t.wall + 0.2) then
					cylinderUp(into, x, 0.35, z, 0.3, 0.7, "#1c1c1c").Name = "Tyres"
					cylinderUp(into, x, 0.47, z, 0.31, 0.06, if (i // 3 + k) % 2 == 1 then "#e53935" else "#fafafa").Name = "TyreBand"
				end
			end
		end
		i += 3
	end
end

-- The player's own town round the outside, a park inside, office towers beyond (TownScenery).
local function townScenery(into: Instance, t: any, sp: any, pool: { string })
	local r = rand(17)
	local shops = {}
	local k = 0
	for _, side in { 1, -1 } do
		for _, p in sp.along(6.5, 4.6, side, 4.2, 5 + side) do
			local def = pool[k % #pool + 1]
			k += 1
			local d = data.buildingDef(def)
			if not d or d.w * data.TILE > 6 or d.h * data.TILE > 6 then
				continue
			end
			table.insert(shops, p)
			local b = library("Buildings", def)
			if b then
				b:PivotTo(CFrame.new(W(p.x, 0, p.z)) * CFrame.Angles(0, p.ry, 0))
				b.Parent = into
				far(b, SHOP_KEEP, SHOP_MID)
			end
		end
	end
	local trees = 0
	for _ = 1, 900 do
		if trees >= 150 then
			break
		end
		local x, z = (r() - 0.5) * 160, (r() - 0.5) * 150
		if not sp.clearOf(x, z, t.wall + 2.5) then
			continue
		end
		local near = false
		for _, s in shops do
			if (s.x - x) ^ 2 + (s.z - z) ^ 2 < 20 then
				near = true
				break
			end
		end
		if near then
			continue
		end
		local roll = r()
		local def = if roll < 0.3 then "pine" elseif r() < 0.15 then "bush" else "tree"
		local scale = 0.9 + r() * 0.5
		local tree = library("Buildings", def)
		if tree then
			tree:ScaleTo(scale)
			tree:PivotTo(CFrame.new(W(x, 0, z)) * CFrame.Angles(0, trees, 0))
			tree.Parent = into
			far(tree, TREE_KEEP)
		end
		trees += 1
	end
	for i = 0, 27 do
		local a, d = (i / 28) * math.pi * 2 + r() * 0.1, 105 + r() * 25
		local w, h = 6 + r() * 6, 10 + r() * 26
		local at = CFrame.new(W(math.cos(a) * d * 1.1, h / 2, math.sin(a) * d))
		part({ Name = "Tower", Size = Vector3.new(w, h, w) * S, CFrame = at, Color = hex(if i % 3 ~= 0 then "#cfd8dc" else "#b0bec5") }, into)
		-- Bands of windows a few storeys deep, a roof's edge and its plant room, as an office tower's.
		local bands = math.max(2, math.floor(h / 3.4))
		local step = (h - 1.6) / bands
		for b = 0, bands - 1 do
			part({ Name = "Windows", Size = Vector3.new(w + 0.12, step * 0.62, w + 0.12) * S, CFrame = at * CFrame.new(0, (-h / 2 + 1.4 + (b + 0.5) * step) * S, 0), Color = hex(if i % 2 == 0 then "#7fa3bd" else "#6d8ea6") }, into)
		end
		part({ Name = "Tower", Size = Vector3.new(w + 0.3, 0.4, w + 0.3) * S, CFrame = at * CFrame.new(0, (h / 2 + 0.1) * S, 0), Color = hex("#90a4ae") }, into)
		part({ Name = "Tower", Size = Vector3.new(w * 0.45, 1.4, w * 0.4) * S, CFrame = at * CFrame.new(w * 0.12 * S, (h / 2 + 0.9) * S, 0), Color = hex("#a4b3bb") }, into)
	end
end

-- A shipping container standing `up` off the quay: the box, its frame (corner posts and rails,
-- proud of the corrugated sides), the ribs down each side, and the doors' locking bars.
local function container(into: Instance, x: number, z: number, ry: number, up: number, color: string)
	local base = hex(color)
	local dark = "#" .. base:Lerp(Color3.new(0, 0, 0), 0.3):ToHex()
	local w, h, l = 1.15, 1.2, 2.8
	boxAt(into, x, z, ry, 0, up + h / 2, 0, w - 0.08, h - 0.04, l - 0.08, color, { Name = "Container" })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			boxAt(into, x, z, ry, sx * (w / 2 - 0.05), up + h / 2, sz * (l / 2 - 0.05), 0.1, h, 0.1, dark, { Name = "Frame" })
		end
		for _, y in { 0.05, h - 0.05 } do
			boxAt(into, x, z, ry, sx * (w / 2 - 0.045), up + y, 0, 0.08, 0.1, l - 0.2, dark, { Name = "Frame" })
		end
		for k = -3, 3 do
			boxAt(into, x, z, ry, sx * (w / 2 - 0.035), up + h / 2, k * 0.36, 0.05, h - 0.2, 0.14, color, { Name = "Rib" })
		end
	end
	for _, sz in { -1, 1 } do
		for _, y in { 0.05, h - 0.05 } do
			boxAt(into, x, z, ry, 0, up + y, sz * (l / 2 - 0.045), w - 0.2, 0.1, 0.08, dark, { Name = "Frame" })
		end
		for _, dx in { -0.3, -0.12, 0.12, 0.3 } do
			boxAt(into, x, z, ry, dx, up + h / 2, sz * (l / 2 - 0.03), 0.04, h - 0.2, 0.05, "#cfd8dc", { Name = "Bar" })
		end
	end
end

-- A harbour: water inside and out, a concrete quay under the circuit, container stacks, cranes
-- and a lighthouse (DocksScenery).
local function docksScenery(into: Instance, t: any, sp: any)
	plates(into, 500, -0.33, 0.2, "#8fd0f5", "Water", Enum.Material.Glass)
	-- The quay: concrete out past the barriers all the way round.
	ribbon(into, t, -t.wall - 3.5, t.wall + 3.5, Y_VERGE, 0.44, hex("#b0b6ba"), "Quay", nil, 0.25)
	local colors = { "#c62828", "#1565c0", "#2e7d32", "#ef6c00", "#00838f", "#6d4c41" }
	for _, side in { 1, -1 } do
		for _, p in sp.along(4.2, 2.6, side, 2.2, 31 + side, 0.8) do
			if p.r() < 0.25 then
				continue
			end
			local n = 1 + math.floor(p.r() * 3)
			local first = math.floor(p.r() * #colors)
			local stack = Instance.new("Model")
			stack.Name = "Stack"
			for k = 0, n - 1 do
				container(stack, p.x, p.z, p.ry + math.pi / 2, k * 1.22, colors[(first + k * 2) % #colors + 1])
			end
			stack.WorldPivot = CFrame.new(W(p.x, 0, p.z))
			stack.Parent = into
			far(stack, n)
			-- The ground under the stack is quay too.
			boxAt(into, p.x, p.z, p.ry, 0, Y_VERGE - 0.22, 0, 3.2, 0.44, 3.2, "#b0b6ba", { Name = "Quay" })
		end
	end
	local cranes = sp.along(70, 7, 1, 6, 37)
	for _, c in sp.along(80, 7, -1, 6, 39) do
		table.insert(cranes, c)
	end
	for _, c in cranes do
		boxAt(into, c.x, c.z, c.ry, 0, Y_VERGE - 0.22, 0.6, 4.6, 0.44, 6.4, "#b0b6ba", { Name = "Pier" })
		for _, dx in { -1.6, 1.6 } do
			for _, dz in { -1.6, 1.6 } do
				boxAt(into, c.x, c.z, c.ry, dx, 4.5, dz, 0.35, 9, 0.35, "#fbc02d", { Name = "Crane" })
			end
		end
		for _, d in { -1.6, 1.6 } do
			-- The legs' braces: a sill along the ground on its bogies, a rail halfway, and a cross.
			boxAt(into, c.x, c.z, c.ry, d, 0.7, 0, 0.3, 0.3, 2.85, "#f9a825", { Name = "Crane" })
			boxAt(into, c.x, c.z, c.ry, d, 5, 0, 0.26, 0.26, 2.85, "#f9a825", { Name = "Crane" })
			boxAt(into, c.x, c.z, c.ry, 0, 5, d, 2.85, 0.26, 0.26, "#f9a825", { Name = "Crane" })
			for _, tilt in { -1, 1 } do
				local at = CFrame.new(W(c.x, 0, c.z)) * CFrame.Angles(0, c.ry, 0) * CFrame.new((d + tilt * 0.05) * S, 6.9 * S, 0)
				part({ Name = "Brace", Size = Vector3.new(0.09, 4.5, 0.14) * S, CFrame = at * CFrame.Angles(tilt * math.atan2(2.85, 3.5), 0, 0), Color = hex("#f9a825") }, into)
			end
			for _, dz in { -1.6, 1.6 } do
				boxAt(into, c.x, c.z, c.ry, d, 0.2, dz, 0.5, 0.36, 0.9, "#37474f", { Name = "Bogie" })
			end
		end
		-- The driver's windows, and the stays that hold the boom up from a mast.
		boxAt(into, c.x, c.z, c.ry, 0, 10.55, 0.21, 1.7, 0.7, 0.06, "#263238", { Name = "Cab" })
		boxAt(into, c.x, c.z, c.ry, 0, 11.7, 1.2, 0.3, 3.4, 0.3, "#fbc02d", { Name = "Crane" })
		for _, reach in { 10.4, -3.4 } do
			local a = CFrame.new(W(c.x, 0, c.z)) * CFrame.Angles(0, c.ry, 0)
			local from, to = (a * CFrame.new(0, 13.3 * S, 1.2 * S)).Position, (a * CFrame.new(0, 10.1 * S, reach * S)).Position
			part({ Name = "Stay", Size = Vector3.new(0.08 * S, 0.08 * S, (to - from).Magnitude), CFrame = CFrame.lookAt((from + to) / 2, to), Color = hex("#455a64") }, into)
		end
		boxAt(into, c.x, c.z, c.ry, 0, 9, 0, 3.6, 0.5, 3.6, "#fbc02d", { Name = "Crane" })
		boxAt(into, c.x, c.z, c.ry, 0, 9.8, 4, 0.7, 0.6, 16, "#fbc02d", { Name = "Crane" })
		boxAt(into, c.x, c.z, c.ry, 0, 10.4, -1, 2, 1.4, 2.4, "#c62828", { Name = "Cab" })
		boxAt(into, c.x, c.z, c.ry, 0, 7.4, 8, 0.05, 4.2, 0.05, "#263238", { Name = "Cable" })
		boxAt(into, c.x, c.z, c.ry, 0, 5.3, 8, 1.3, 0.3, 2.8, "#455a64", { Name = "Spreader" })
	end
	-- The lighthouse on the infield.
	local lx, lz = -20, 10
	cylinderUp(into, lx, 0.5, lz, 2.6, 1, "#9aa3a9").Name = "Lighthouse"
	for i = 0, 4 do
		cylinderUp(into, lx, 1.9 + i * 1.8, lz, 1.15 - i * 0.12, 1.8, if i % 2 == 1 then "#ffffff" else "#c62828").Name = "Lighthouse"
	end
	cylinderUp(into, lx, 10.1, lz, 0.9, 0.2, "#263238").Name = "Lighthouse"
	local lamp = cylinderUp(into, lx, 10.6, lz, 0.55, 0.8, "#fff59d")
	lamp.Material = Enum.Material.Neon
	cylinderUp(into, lx, 11.2, lz, 0.6, 0.4, "#263238").Name = "Lighthouse"
	-- Small boats in the basin.
	for i, b in { { -8, 22, "#c62828" }, { 14, 30, "#1565c0" }, { -30, 18, "#fafafa" }, { 2, 12, "#fbc02d" } } do
		local ry = (i - 1) * 1.7
		boxAt(into, b[1], b[2], ry, 0, 0.2 - 0.3, 0, 1.3, 0.5, 3.4, b[3], { Name = "Boat" })
		boxAt(into, b[1], b[2], ry, 0, 0.48 - 0.3, 0.2, 1.1, 0.06, 2.6, "#d7ccc8", { Name = "Boat" })
		boxAt(into, b[1], b[2], ry, 0, 0.85 - 0.3, -0.3, 0.9, 0.7, 1.1, "#eceff1", { Name = "Boat" })
	end
end

-- Red rock canyon: banded mesas and spires, saguaros and an old water tower (DesertScenery).
local function desertScenery(into: Instance, t: any, sp: any)
	local r = rand(53)
	local strata = { "#b5532f", "#c8693a", "#a84a2a", "#d4844e" }
	local mesas = {}
	for _ = 1, 700 do
		if #mesas >= 60 then
			break
		end
		local x, z = (r() - 0.5) * 220, (r() - 0.5) * 200
		local w = 5 + r() * 9
		if not sp.clearOf(x, z, t.wall + w * 0.8 + 3) then
			continue
		end
		local close = false
		for _, m in mesas do
			if (m.x - x) ^ 2 + (m.z - z) ^ 2 < (w + m.w) ^ 2 * 0.35 then
				close = true
				break
			end
		end
		if close then
			continue
		end
		local m = { x = x, z = z, w = w, d = 4 + r() * 8, h = 3 + r() * 10, ry = r() * 3, spire = r() < 0.25 }
		table.insert(mesas, m)
		if m.spire then
			boxAt(into, x, z, m.ry, 0, m.h * 0.35, 0, m.w * 0.35, m.h * 0.7, m.d * 0.35, strata[1], { Name = "Mesa" })
			boxAt(into, x, z, m.ry, 0, m.h * 0.85, 0, m.w * 0.24, m.h * 0.3, m.d * 0.24, strata[2], { Name = "Mesa" })
			boxAt(into, x, z, m.ry, 0, m.h + 0.12, 0, m.w * 0.3, 0.25, m.d * 0.3, strata[4], { Name = "Mesa" })
		else
			boxAt(into, x, z, m.ry, 0, m.h * 0.2, 0, m.w * 1.08, m.h * 0.4, m.d * 1.08, strata[1], { Name = "Mesa" })
			boxAt(into, x, z, m.ry, 0, m.h * 0.52, 0, m.w, m.h * 0.26, m.d, strata[2], { Name = "Mesa" })
			boxAt(into, x, z, m.ry, 0, m.h * 0.78, 0, m.w * 0.94, m.h * 0.28, m.d * 0.94, strata[3], { Name = "Mesa" })
			boxAt(into, x, z, m.ry, 0, m.h + 0.15, 0, m.w * 0.98, 0.3, m.d * 0.98, strata[4], { Name = "Mesa" })
		end
	end
	for _, side in { 1, -1 } do
		for _, p in sp.along(5, 1.2, side, 1, if side > 0 then 71 else 73, 5) do
			local h, arm = 1.4 + p.r() * 1.2, p.r()
			cylinderUp(into, p.x, h / 2, p.z, 0.14, h, "#4f8a3a").Name = "Saguaro"
			for _, sd in { 1, -1 } do
				if (sd > 0 and arm > 0.25) or (sd < 0 and arm > 0.6) then
					local ax, az = p.x + math.cos(p.ry) * sd * 0.34, p.z - math.sin(p.ry) * sd * 0.34
					cylinderUp(into, ax, h * 0.6, az, 0.085, h * 0.32, "#4f8a3a").Name = "Saguaro"
					boxAt(into, p.x, p.z, p.ry, sd * 0.22, h * 0.45, 0, 0.26, 0.15, 0.15, "#4f8a3a", { Name = "Saguaro" })
				end
			end
		end
	end
	for _, dx in { -0.9, 0.9 } do
		for _, dz in { -0.9, 0.9 } do
			boxAt(into, 2, 2, 0, dx, 2.2, dz, 0.14, 4.4, 0.14, "#6d4c41", { Name = "WaterTower" })
		end
	end
	cylinderUp(into, 2, 5.2, 2, 1.5, 1.8, "#8d6e63").Name = "WaterTower"
	cylinderUp(into, 2, 6.3, 2, 1.2, 0.5, "#6d4c41").Name = "WaterTower"
end

-- The far ridges all the way round (KartHorizon): columns of hill, foot to crest, hazed toward
-- the sky's colour.
local function horizon(into: Instance, theme: string)
	local haze = hex(KartWorld.FOG)
	for _, g in RIDGES[theme] do
		local r = rand(g.seed)
		local waves = {}
		local sum = 0
		for _, f in { 1, 2, 3, 5, 8, 13 } do
			local w = { f = f, p = r() * math.pi * 2, a = 1 / math.sqrt(f) }
			table.insert(waves, w)
			sum += w.a
		end
		local base, top = hex(g.base):Lerp(haze, g.haze), hex(g.top):Lerp(haze, g.haze)
		local snow = hex("#f4f7fb"):Lerp(haze, g.haze * 0.8)
		-- The web draws 90 columns; 48 look the same at this distance in the haze.
		local N = 48
		for i = 0, N - 1 do
			local a = (i + 0.5) / N * math.pi * 2
			local v = 0
			for _, w in waves do
				v += math.sin(a * w.f + w.p) * w.a
			end
			local h = g.lo + (g.hi - g.lo) * (0.5 + (v / sum) * 0.9)
			if g.steps then
				h = math.floor(h / g.steps + 0.5) * g.steps
			end
			local d = g.r + g.depth / 2
			local wid = 2 * math.pi * (g.r + g.depth) / N * 1.08
			local cf = CFrame.new(W(math.cos(a) * d, 0, math.sin(a) * d)) * CFrame.Angles(0, -a + math.pi / 2, 0)
			part({ Name = "Ridge", Size = Vector3.new(wid * S, (h * 0.6) * S, g.depth * S), CFrame = cf * CFrame.new(0, h * 0.3 * S - S, 0), Color = base }, into)
			part({ Name = "Ridge", Size = Vector3.new(wid * S, (h * 0.42) * S, g.depth * 0.6 * S), CFrame = cf * CFrame.new(0, h * 0.79 * S - S, g.depth * 0.15 * S), Color = if g.snow and h > g.snow then snow else top }, into)
		end
	end
end

-- ── The circuit, built once per track and kept ─────────────────────────────────────────────────
local built: Model? = nil
local builtKey, builtWhole = "", false
local builtLamps: { BasePart } = {}

-- The circuit for a track (from K.buildTrack); pool: the shop ids to line a town circuit with.
-- Returns the model and its five start lamps.
function KartWorld.circuit(t: any, pool: { string }?): (Model, { BasePart })
	local key = `{t.def.id}:{t.reverse}`
	-- (One built before the server's model library was in has no shops or trees: it is built again.)
	local lib = ReplicatedStorage:FindFirstChild("ModelLibrary")
	local whole = lib ~= nil and lib:GetAttribute("Ready") == true
	if built and builtKey == key and built.Parent and (builtWhole or not whole) then
		return built, builtLamps
	end
	if built then
		built:Destroy()
	end
	for _, f in fars do
		for _, e in f.extra do
			e[1]:Destroy()
		end
	end
	table.clear(fars)
	local look = if t.def.theme == "town" and WINTER then "townWinter" else t.def.theme
	local th = THEMES[look] or THEMES.town
	local m = Instance.new("Model")
	m.Name = "KartCircuit"
	local sp = spots(t)
	if t.def.theme ~= "docks" then
		plates(m, 460, Y_GROUND, 0.2, th.ground, "Ground", if look == "townWinter" then Enum.Material.Snow elseif look == "town" then Enum.Material.Grass elseif t.def.theme == "desert" then Enum.Material.Sand else nil)
	end
	surface(m, t, th)
	local lamps = startLine(m, t)
	racingLine(m, t)
	pads(m, t)
	trackside(m, t, sp)
	if t.def.theme == "town" then
		townScenery(m, t, sp, if pool and #pool > 0 then pool else FALLBACK)
	elseif t.def.theme == "docks" then
		docksScenery(m, t, sp)
	else
		desertScenery(m, t, sp)
	end
	horizon(m, look)
	-- As seen from the grid, until the race moves the camera.
	KartWorld.detail(W(t.x[0], 0, t.z[0]))
	m.Parent = workspace
	built, builtKey, builtLamps, builtWhole = m, key, lamps, whole
	return m, lamps
end

-- ── Karts ──────────────────────────────────────────────────────────────────────────────────────

export type KartView = {
	model: Model,
	-- The car's own pivot, relative to the kart's centre on the road.
	offset: CFrame,
	parts: { BasePart },
	fx: { [string]: BasePart },
	ghosted: boolean,
}

-- A racer's car at kart size (KART_LEN long), dressed as on the web (KartView: CarModel with its
-- paint, panels, trim, hat, mods and skin), with its effects: the boost flame, drift sparks, the
-- bubble shield, the static cage, the phantom shroud and the rocket.
function KartWorld.kart(look: any, parent: Instance): KartView
	local m = library("Cars", look.model) or Instance.new("Model")
	Paint.apply(m, Paint.jobOf(look), library("Stripes", look.model))
	pcall(function()
		Panels.apply(m, look.model, look.panels, look.finish, Builder.build)
		Trim.apply(m, look.model, look.trim, look.color)
		Paint.wearHat(m, look.model, look.hat, Builder.build)
		Mods.fit(m, look.model, look.mods, Builder.build)
		Skins.apply(m, look.skin, look.modSkin)
	end)
	-- Scaled about its own pivot so it's a kart's length nose to tail.
	local pivot = m:GetPivot()
	local cf, size = m:GetBoundingBox()
	local long = math.max(size.Z, 1)
	-- The web scales a car by its body's frame length (carFrame), which leaves out the bumpers and
	-- trim: nose to tail its karts come out about 1.3 times KART_LEN (the race itself uses KART_LEN).
	local k = K.KART_LEN * KartWorld.LOOK * S / long
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			d.Size *= k
			d.CFrame = pivot * (rel - rel.Position + rel.Position * k)
			d.CastShadow = false
			table.insert(parts, d)
		end
	end
	-- Centred on the road under the middle of the car.
	local mid = pivot:ToObjectSpace(cf).Position * k
	local bottom = (pivot:ToObjectSpace(cf).Position.Y - size.Y / 2) * k
	local offset = CFrame.new(-mid.X, -bottom, -mid.Z)
	m:SetAttribute("WheelsOf", look.model) -- (whose wheels to roll: Wheels.roll)
	m.Parent = parent
	local fx: { [string]: BasePart } = {}
	local function fxPart(name: string, props: { [string]: any }): BasePart
		props.Name = name
		props.Transparency = 1
		local p = part(props, parent)
		fx[name] = p
		return p
	end
	fxPart("flame", { Shape = Enum.PartType.Ball, Size = Vector3.new(0.36, 0.36, 0.36) * S, Color = hex("#ffab40"), Material = Enum.Material.Neon })
	fxPart("sparkL", { Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3) * S, Color = hex("#40c4ff"), Material = Enum.Material.Neon })
	fxPart("sparkR", { Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3) * S, Color = hex("#40c4ff"), Material = Enum.Material.Neon })
	fxPart("shield", { Shape = Enum.PartType.Ball, Size = Vector3.new(2.5, 2.5, 2.5) * S, Color = hex("#80d8ff"), Material = Enum.Material.Glass })
	fxPart("zap", { Shape = Enum.PartType.Ball, Size = Vector3.new(2.3, 2.3, 2.3) * S, Color = hex("#b388ff"), Material = Enum.Material.ForceField })
	fxPart("ghost", { Shape = Enum.PartType.Ball, Size = Vector3.new(2.5, 1.9, 3.4) * S, Color = hex("#b388ff"), Material = Enum.Material.Neon })
	fxPart("rocket", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.5, 0.52, 0.52) * S, Color = hex("#e53935") })
	fxPart("rocketFlame", { Shape = Enum.PartType.Ball, Size = Vector3.new(0.42, 0.42, 0.42) * S, Color = hex("#ffca28"), Material = Enum.Material.Neon })
	fxPart("magnet", { Size = Vector3.new(0.6, 0.25, 0.3) * S, Color = hex("#e53935") })
	fxPart("splat", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, 0.9, 0.9) * S, Color = hex("#ff4081") })
	return { model = m, offset = offset, parts = parts, fx = fx, ghosted = false }
end

-- ── What a race puts on the road ──────────────────────────────────────────────────────────────

-- The prize crates: glowing boxes that bob and turn, gone for three seconds after a pick-up.
function KartWorld.crates(t: any, parent: Instance): { BasePart }
	local out = {}
	for i, c in t.crates do
		out[i] = part({ Name = "Crate", Size = Vector3.new(0.62, 0.62, 0.62) * S, CFrame = CFrame.new(W(c.x, 0.75, c.z)), Color = hex("#9c4dff"), Material = Enum.Material.Neon, Transparency = 0.08 }, parent)
	end
	return out
end

-- The road's obstacles (game/obstacles.ts): a pile of boxes, a pothole, an ice patch, and two
-- workers carrying a pane of glass across the road. Returns each glass crossing's moving parts.
function KartWorld.obstacles(race: any, parent: Instance): { any }
	local t = race.track
	local glass = {}
	for oi, o in race.obstacles do
		local cf = CFrame.new(W(o.x, 0, o.z)) * CFrame.Angles(0, o.h, 0)
		if o.kind == "boxes" then
			for j, b in { { -0.82, 0.35, 0, 0.7 }, { -0.45, 0.35, 0.15, 0.7 }, { -0.1, 0.32, -0.1, 0.62 }, { 0.25, 0.35, 0.05, 0.7 }, { 0.6, 0.32, -0.05, 0.62 }, { 0.88, 0.3, 0.1, 0.58 }, { -0.62, 0.95, 0.05, 0.55 }, { 0.05, 0.92, 0, 0.5 }, { 0.42, 0.95, 0.02, 0.55 }, { -0.2, 1.42, 0, 0.42 } } do
				part({ Name = "Box", Size = Vector3.new(b[4], b[4], b[4]) * S, CFrame = cf * CFrame.new(b[1] * o.w / 2 * S, b[2] * S, b[3] * S) * CFrame.Angles(0, (j - 1) * 0.4, 0), Color = hex(if j % 2 == 0 then "#c8a165" else "#b98b4e") }, parent)
			end
		elseif o.kind == "pothole" then
			part({ Name = "Pothole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, o.w * S, o.w * S), CFrame = CFrame.new(W(o.x, Y_PAINT, o.z) - Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = hex("#26221f") }, parent)
		elseif o.kind == "ice" then
			part({ Name = "Ice", Size = Vector3.new(o.w * S, 0.3, o.l * S), CFrame = cf * CFrame.new(0, Y_PAINT * S - 0.08, 0), Color = hex("#cdeffd"), Transparency = 0.25, Material = Enum.Material.Ice }, parent)
		else
			-- The workers walk across the road, so the crossing faces across it.
			local across = math.atan2(t.nx[o.i], t.nz[o.i])
			local bits = {}
			for _, z in { -1.1, 1.1 } do
				table.insert(bits, { p = part({ Name = "Worker", Size = Vector3.new(0.36, 0.96, 0.36) * S, Color = hex("#ff9800") }, parent), at = CFrame.new(0, 0.55 * S, z * S) })
				table.insert(bits, { p = part({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(0.32, 0.32, 0.32) * S, Color = hex("#f1c27d") }, parent), at = CFrame.new(0, 1.1 * S, z * S) })
				table.insert(bits, { p = part({ Name = "Hat", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 0.4, 0.4) * S, Color = hex("#fdd835") }, parent), at = CFrame.new(0, 1.27 * S, z * S) * CFrame.Angles(0, 0, math.pi / 2) })
			end
			local pane = part({ Name = "Pane", Size = Vector3.new(0.04, 1.2, obstacles.GLASS_W) * S, Color = hex("#b3e5fc"), Transparency = 0.55, Material = Enum.Material.Glass }, parent)
			local shards = {}
			for j = 1, 9 do
				shards[j] = part({ Name = "Shard", Size = Vector3.new(0.22, 0.04, 0.16) * S, Color = hex("#e1f5fe"), Transparency = 1 }, parent)
			end
			glass[oi] = { o = o, across = across, bits = bits, pane = pane, shards = shards }
		end
	end
	return glass
end

-- Moves each glass crossing to where its workers are now (obstacles.glassAt), the pane shattered
-- if a kart has hit it this crossing.
function KartWorld.moveGlass(race: any, glass: { any })
	local t = race.track
	for oi, g in glass do
		local at = obstacles.glassAt(g.o, race.t)
		local shown = at ~= nil
		local broke = shown and race.glassBroke[oi] == at.cycle
		local cf = if at then CFrame.new(W(g.o.x + t.nx[g.o.i] * at.across, 0, g.o.z + t.nz[g.o.i] * at.across)) * CFrame.Angles(0, g.across, 0) else CFrame.new(0, -1e4, 0)
		for _, b in g.bits do
			b.p.CFrame = cf * b.at
			b.p.Transparency = if shown then 0 else 1
		end
		g.pane.CFrame = cf * CFrame.new(0, 0.85 * S, 0)
		g.pane.Transparency = if shown and not broke then 0.55 else 1
		for j, sh in g.shards do
			sh.Transparency = if broke then 0.3 else 1
			if broke then
				sh.CFrame = cf * CFrame.new(math.sin(j * 2.1) * 0.8 * S, 0.06 * S, math.cos(j * 1.3) * 0.4 * S) * CFrame.Angles(j * 0.7, j, 0)
			end
		end
	end
end

-- A pool of hazard parts made as needed: oil slicks, tack strips, smoke puffs, hornets, bombs
-- and their blasts, tow beams and traffic cones.
function KartWorld.pool(parent: Instance, make: () -> BasePart): (number) -> BasePart
	local list: { BasePart } = {}
	return function(i: number): BasePart
		local p = list[i]
		if not p then
			p = make()
			p.Parent = parent
			list[i] = p
		end
		return p
	end
end

return KartWorld
