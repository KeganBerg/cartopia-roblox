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
-- over the one below: ground, road, what's painted on it.
local Y_GROUND, Y_ROAD, Y_PAINT = -0.035, 0.02, 0.045

-- Each theme's open ground, and its walls on a plain road (the rest is in the circuit's own model,
-- tools/models/props/kartart.mjs THEMES).
local THEMES: { [string]: { ground: string, material: Enum.Material, wall: string } } = {
	town = { ground = "#79bd52", material = Enum.Material.Grass, wall = "#d9dde0" },
	docks = { ground = "#3f94b4", material = Enum.Material.Glass, wall = "#c9d0d4" },
	-- The town's in winter, when its trees stand snow-laden (Catalog.SEASON).
	townWinter = { ground = "#edf2f7", material = Enum.Material.Snow, wall = "#d0d6da" },
	desert = { ground = "#d6a068", material = Enum.Material.Sand, wall = "#d9cbb9" },
}
-- The sponsor boards along the barrier, in invented names (KartScene ADS).
local ADS = { "CARTOPIA", "RUSTY'S", "BIG BISON", "TURBO TONIC", "GEARBOX", "NITRO NUTS", "SKYHOPPER", "LUGNUT CO" }
local AD_COLORS = { { "#1565c0", "#ffffff" }, { "#c62828", "#ffeb3b" }, { "#2e7d32", "#ffffff" }, { "#212121", "#ff9100" }, { "#6a1b9a", "#ffffff" }, { "#ffeb3b", "#c62828" }, { "#00838f", "#ffffff" }, { "#ef6c00", "#212121" } }
-- Main Street's shops when the town has none of its own to lend (as the drag strip's).
local FALLBACK = { "pizza", "donut", "burger", "diner", "motel", "carwash", "tires", "gas", "bowling", "icecream", "coffee", "tacos" }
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
	RacingLine = { LINE_UP + 0.225, 0.3 },
	Checker = { LINE_UP, 0.12 },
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
local NEAR, MID = 16, 26
-- (A tree far off keeps its trunk and its layers, or its crown floats over a stump.)
local SHOP_KEEP, SHOP_MID, TREE_KEEP, PINE_KEEP = 3, 12, 3, 11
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

-- The sponsor boards bolted along the wall's face, one after another in fours, on the lengths of
-- it straight enough to take a flat board (they'd stand off the wall round a tight bend).
local BOARD, BOARD_Y, BOARD_H = 2.1, 0.36, 0.3 -- a board's length, middle and height (web units)
local function boards(into: Instance, t: any, o: number)
	local sg = if o > 0 then 1 else -1
	local ad = if sg > 0 then 0 else 3
	local m = o + sg * 0.045
	for r, run in runs(t, m, { m }, 0.02, BOARD * 4 + 0.6) do
		local i, j = run[1] % t.n, run[2] % t.n
		local x0, z0 = t.x[i] + t.nx[i] * m, t.z[i] + t.nz[i] * m
		local x1, z1 = t.x[j] + t.nx[j] * m, t.z[j] + t.nz[j] * m
		local count = math.floor(math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / BOARD)
		if count < 1 or r % 5 == 0 then
			continue
		end
		local p = part({ Name = "Board", Size = Vector3.new(0.05, BOARD_H, BOARD * count - 0.1) * S, CFrame = CFrame.new(W((x0 + x1) / 2, BOARD_Y, (z0 + z1) / 2)) * CFrame.Angles(0, math.atan2(x1 - x0, z1 - z0), 0), Color = hex("#eceff1") }, into)
		local g = Instance.new("SurfaceGui")
		-- The lettering faces the track: the part's -X side on the left wall, +X on the right.
		g.Face = if sg > 0 then Enum.NormalId.Left else Enum.NormalId.Right
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 16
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
			local pad = Instance.new("UIPadding")
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
			pad.Parent = l
			SignText.mark(l, "LuckiestGuy")
			l.Parent = g
		end
		g.Parent = p
	end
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

-- A sculpted model of the circuits' own (tools/models/props/kartart.mjs and kartprops.mjs), ready
-- to stand in the world, or nil until all of its meshes are in.
local function sculpted(name: string): Model?
	local m = Builder.take(`race:kart-{name}`)
	if not m or m:GetAttribute("Partial") then
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		end
	end
	return m
end

-- A plain road, edges and walls, for a server whose circuit meshes aren't in yet.
local function plainRoad(into: Instance, t: any, th: any)
	ribbon(into, t, -t.half - 0.3, t.half + 0.3, Y_ROAD, 0.3, hex("#6d7379"), "Road", Enum.Material.Asphalt, 0.15, 0.15)
	ribbon(into, t, t.half - 0.15, t.half - 0.02, Y_PAINT, 0.3, hex("#eceeee"), "Line")
	ribbon(into, t, -t.half + 0.02, -t.half + 0.15, Y_PAINT, 0.3, hex("#eceeee"), "Line")
	for _, sg in { 1, -1 } do
		ribbon(into, t, sg * (t.wall + 0.07), sg * (t.wall + 0.3), 0.64, 0.7, hex(th.wall), "Wall", Enum.Material.Concrete)
	end
end

-- The chequered line, the six painted grid boxes, and the gantry with its sign and five lights.
-- Returns the lights, left to right.
local function startLine(into: Instance, t: any): { BasePart }
	local h = math.atan2(t.tx[0], t.tz[0])
	local base = CFrame.new(W(t.x[0], 0, t.z[0])) * CFrame.Angles(0, h, 0)
	-- Two rows of squares across the road.
	local cells = math.max(2, math.floor(t.half * 2 / 0.5))
	local cw = t.half * 2 / cells
	for row = 0, 1 do
		for c = 0, cells - 1 do
			part({ Name = "Checker", Size = Vector3.new(cw * S, 0.3, 0.5 * S), CFrame = base * CFrame.new((-t.half + (c + 0.5) * cw) * S, Y_PAINT * S - 0.15, (row - 0.5) * 0.5 * S), Color = if (row + c) % 2 == 0 then hex("#ffffff") else hex("#111111") }, into)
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
	local gantry = sculpted(`gantry-{t.def.id}`) or Instance.new("Model")
	gantry.Name = "Gantry"
	gantry:PivotTo(base)
	gantry.Parent = into
	for _, f in { 1, -1 } do
		local p = part({ Name = "Sign", Size = Vector3.new(t.wall * 1.24, 0.72, 0.03) * S, CFrame = base * CFrame.new(0, 4.4 * S, f * 0.295 * S) * CFrame.Angles(0, if f > 0 then math.pi else 0, 0), Color = hex("#c62828") }, gantry)
		sign(p, "CARTOPIA GRAND PRIX", "#ffffff", "#c62828")
	end
	local lamps = {}
	for i = 0, 4 do
		lamps[i + 1] = part({ Name = `Lamp{i + 1}`, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, 0.4, 0.4) * S, CFrame = base * CFrame.new((-1.3 + i * 0.65) * S, 3.6 * S, -0.37 * S) * CFrame.Angles(0, math.pi / 2, 0), Color = hex("#3a1010") }, gantry)
	end
	return lamps
end

-- Boost pads (glowing chevrons). The jumps are the circuit's own (kartart.mjs).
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
end

-- The ghost racing line painted on the road (KartScene RacingLine): dashes along the AI's line,
-- green where it's flat out, through amber to red before a bend that needs braking. Paper thin
-- and just off the tarmac: thicker, they read as slabs lying on the road.
local LINE_COLS = { hex("#39e07a"), hex("#ffc23d"), hex("#ff4d4d") }
local function racingLine(into: Instance, t: any)
	local rl = K.racingLine(t)
	local off, heat = rl.off, rl.heat
	-- No dash over the chequered line or a jump, which have paint of their own.
	local function painted(x: number, z: number, reach: number): boolean
		local function over(ox: number, oz: number, h: number, long: number): boolean
			local dx, dz = x - ox, z - oz
			local ahead, across = dx * math.sin(h) + dz * math.cos(h), dx * math.cos(h) - dz * math.sin(h)
			return math.abs(ahead) < long + reach + 0.05 and math.abs(across) < t.wall
		end
		if over(t.x[0], t.z[0], math.atan2(t.tx[0], t.tz[0]), 0.5) then
			return true
		end
		for _, p in t.ramps do
			if over(p.x, p.z, p.h, p.l / 2) then
				return true
			end
		end
		return false
	end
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
		if painted((x0 + x1) / 2, (z0 + z1) / 2, len / 2) then
			return
		end
		part({ Name = "RacingLine", Size = Vector3.new(0.3 * S, 0.05, (len + 0.02) * S), CFrame = CFrame.new(W((x0 + x1) / 2, Y_PAINT, (z0 + z1) / 2) + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, math.atan2(x1 - x0, z1 - z0), 0), Color = c, Transparency = 0.45 }, into)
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

-- Grandstands along the start straight, with their crowd (Trackside).
local function trackside(into: Instance, t: any, sp: any)
	for k, pick in { { (t.n - 22) % t.n, 1 }, { 8, -1 }, { (t.n - 40) % t.n, -1 } } do
		local i0, side = pick[1], pick[2]
		local o = side * (t.wall + 2.6)
		local x, z = t.x[i0] + t.nx[i0] * o, t.z[i0] + t.nz[i0] * o
		if not sp.clearOf(x, z, t.wall + 2) then
			continue
		end
		local h = math.atan2(-t.nx[i0] * side, -t.nz[i0] * side)
		table.insert(sp.taken, { x, z, h, 7.3, 0.5, -3.9 })
		local stand = sculpted(`stand-{2 - k % 2}`)
		if stand then
			stand.Name = "Stand"
			stand:PivotTo(CFrame.new(W(x, 0, z)) * CFrame.Angles(0, h, 0))
			stand.Parent = into
		end
	end
end

-- The player's own town round the outside, a park inside (TownScenery). The walk, the
-- hedges and the office towers beyond are the circuit's own (kartart.mjs).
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
		if not sp.clearOf(x, z, t.wall + 3.4) then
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
			far(tree, if def == "pine" then PINE_KEEP else TREE_KEEP)
		end
		trees += 1
	end
end

-- ── The circuit, built once per track and kept ─────────────────────────────────────────────────
local built: Model? = nil
local builtKey, builtWhole = "", false
local builtLamps: { BasePart } = {}

-- The circuit for a track (from K.buildTrack); pool: the shop ids to line a town circuit with.
-- Returns the model and its five start lamps.
function KartWorld.circuit(t: any, pool: { string }?): (Model, { BasePart })
	local key = `{t.def.id}:{t.reverse}:{Builder.meshVersion}`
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
	-- The open ground right out to the hills (the desert's lies under its dunes).
	plates(m, 460, if look == "docks" then -0.6 elseif look == "desert" then -0.25 else Y_GROUND, 0.2, th.ground, "Ground", th.material)
	local art = sculpted(t.def.id)
	if art then
		art.Name = "Scenery"
		art:PivotTo(CFrame.new(ORIGIN))
		Detail.lightScenery(art)
		art.Parent = m
		boards(m, t, t.wall)
		boards(m, t, -t.wall)
	else
		plainRoad(m, t, th)
	end
	local lamps = startLine(m, t)
	racingLine(m, t)
	pads(m, t)
	trackside(m, t, sp)
	if t.def.theme == "town" then
		townScenery(m, t, sp, if pool and #pool > 0 then pool else FALLBACK)
	end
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
-- A sculpted set piece that moves about (a prize box, a cone, a worker), or a plain part until its
-- meshes are in. Returns what puts it in place: its middle, how big (1 as modelled; 0 hides it).
export type Prop = (cf: CFrame, k: number) -> ()
function KartWorld.prop(name: string, parent: Instance, plain: { [string]: any }): Prop
	local src = Builder.build(`race:kart-{name}`)
	local bits: { { p: BasePart, at: CFrame, size: Vector3 } } = {}
	if src and not src:GetAttribute("Partial") then
		for _, d in src:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
				table.insert(bits, { p = d, at = d.CFrame, size = d.Size })
			end
		end
		src.Name = plain.Name
		src.Parent = parent
	else
		local p = part(plain, parent)
		table.insert(bits, { p = p, at = CFrame.new(), size = p.Size })
	end
	local was = -1
	return function(cf: CFrame, k: number)
		for _, b in bits do
			if k ~= was then
				b.p.Transparency = if k <= 0 then 1 else 0
				b.p.Size = b.size * math.max(k, 0.05)
			end
			if k > 0 then
				b.p.CFrame = cf * (b.at.Rotation + b.at.Position * k)
			end
		end
		was = k
	end
end

function KartWorld.crates(t: any, parent: Instance): { Prop }
	local out = {}
	for i in t.crates do
		out[i] = KartWorld.prop("prize", parent, { Name = "Crate", Size = Vector3.new(0.62, 0.62, 0.62) * S, Color = hex("#7c3fd6") })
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
				-- (The box is modelled a stud across.)
				local put = KartWorld.prop("carton", parent, { Name = "Box", Size = Vector3.one, Color = hex(if j % 2 == 0 then "#c8a165" else "#b98b4e") })
				put(cf * CFrame.new(b[1] * o.w / 2 * S, b[2] * S, b[3] * S) * CFrame.Angles(0, (j - 1) * 0.4, 0), b[4] * S)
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
				-- (Both face the way they walk; each holds an end of the pane.)
				table.insert(bits, { put = KartWorld.prop("worker", parent, { Name = "Worker", Size = Vector3.new(3.6, 12, 3.6), Color = hex("#f07c1e") }), at = CFrame.new(0, 0, z * S) * CFrame.Angles(0, if z > 0 then math.pi else 0, 0) })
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
			b.put(cf * b.at, if shown then 1 else 0)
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
