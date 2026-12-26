--!strict
-- The Smugglers' Grotto under the cove's ridge (shared/Cove has its layout, course and rules): the
-- Landing behind the falls, the Drowned Grotto's long climb over its black tide pool, the Glowworm
-- Cavern with the Lantern Ledge, and the Saltwind Vault with the captain's hoard.
--
-- Pieces in shared/IceCave's shape. Each hop's solid "Hit" is the hop's own box or disc (its top the
-- hop's top), as in shared/CoveWreck. Tags: "crumble:grotto:<i>", "item:d3", "vaultdoor" (the
-- vault's round door, while shut), "vaultopen" (swung open), "slot:<n>" (a doubloon in the door's
-- nth slot: shown once you hold that many), "chest" (the hoard's chest, its lid shut), "falls"
-- (the falls' back: client/Cove adds water particles), "glow" (glowworms: a soft twinkle).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Cove = shared("Cove")
local Wreck = shared("CoveWreck")
local BoneShapes = shared("BoneShapes")

local K = Cove.kit
local put, beam, rope, hash = K.put, K.beam, K.rope, K.hash
local rotX, rotY, rotZ, ypr = K.rotX, K.rotY, K.rotZ, K.ypr
local ID = K.ID
local UP = rotZ(math.pi / 2)

type Piece = { [string]: any }

local Grotto = {}

local G = Cove.GROTTO
local W = Cove.gw
local ROCK = { "#4b4f54", "#43474c", "#55595d", "#5c5852", "#3d4145" }
local WET = { "#2e3438", "#353b3f", "#2a2f33" }
local ALGAE = "#3a4a36"
local IRON = "#2b2b2e"
local BRASS = "#b8913f"
local GOLD = "#ffcf3a"
local WOOD = "#5a4026"
local POOL = Cove.POOL_LOCAL
local BED = POOL - 10 -- the pool's bed (local)

local function fine(on: boolean)
	K.FINE = on
end

-- A piece placed in grotto-local coordinates (world rotation r).
local function gput(list: { Piece }, n: string, s: string, lx: number, ly: number, lz: number, r: { number }, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?): Piece
	local x, y, z = W(lx, ly, lz)
	return put(list, nil, n, s, x, y, z, r, w, h, d, c, m, o)
end

local function rockColour(seed: number, k: number): string
	return ROCK[1 + math.floor(hash(seed, k, 3) * #ROCK)]
end

-- ---------------------------------------------------------------------------------------------
-- Rooms and tunnels: rings of leaning rock slabs closing over as a dome (shared/IceCave's way).

local function angleOff(a: number, b: number): number
	local d = (a - b) % (2 * math.pi)
	return math.min(d, 2 * math.pi - d)
end

-- The tunnels meeting a room: the angle each leaves at, its width and floor.
local function openings(r: any): { { a: number, w: number, y: number } }
	local out = {}
	for _, t in Cove.TUNNELS do
		for _, e in { { t.x0, t.z0, t.y0 }, { t.x1, t.z1, t.y1 } } do
			local dx, dz = (e[1] - r.x) / r.rx, (e[2] - r.z) / r.rz
			local q = dx * dx + dz * dz
			if q > 0.55 and q < 1.6 then
				table.insert(out, { a = math.atan2(e[2] - r.z, e[1] - r.x), w = t.w, y = e[3] })
			end
		end
	end
	return out
end

local function edge(r: any, a: number): (number, number)
	return r.x + math.cos(a) * r.rx, r.z + math.sin(a) * r.rz
end

local function room(list: { Piece }, name: string, seed: number)
	local r = Cove.ROOMS[name]
	local holes = openings(r)
	local foot = if r.pit then BED - 2 else -2
	if not r.pit then
		gput(list, "Floor", "Block", r.x, -1, r.z, ID, r.rx * 2 + 12, 2, r.rz * 2 + 12, ROCK[2], "Slate", { solid = true })
		-- Loose stones and a darker wash over the floor.
		fine(true)
		for k = 1, math.floor((r.rx + r.rz) / 3) do
			local a, d = hash(seed, k, 20) * math.pi * 2, math.sqrt(hash(seed, k, 21)) * 0.8
			local x, z = r.x + math.cos(a) * r.rx * d, r.z + math.sin(a) * r.rz * d
			local sz = 0.6 + hash(seed, k, 22) * 1.4
			gput(list, "Stone", "Ball", x, sz * 0.2, z, ypr(hash(seed, k, 23) * 6), sz * 1.4, sz * 0.7, sz, rockColour(seed, k), "Slate")
		end
		fine(false)
	end
	local per = math.pi * (r.rx + r.rz)
	local n = math.max(16, math.ceil(per / 10))
	for k = 0, n - 1 do
		local a = k / n * 2 * math.pi + (hash(seed, k, 1) - 0.5) * 0.06
		local width = per / n * 1.5
		local hole: any = nil
		for _, h in holes do
			-- (Clear of the tunnel by a slab's half-width: the ellipse's own radius there turns
			-- studs along the wall into an angle.)
			local rt = math.sqrt((r.rx * math.sin(h.a)) ^ 2 + (r.rz * math.cos(h.a)) ^ 2)
			local half = (h.w / 2 + width / 2 + 1) / rt
			if angleOff(a, h.a) < half then
				hole = h
			end
		end
		local ex, ez = edge(r, a)
		local nx, nz = math.cos(a) / r.rx, math.sin(a) / r.rz
		local nl = math.sqrt(nx * nx + nz * nz)
		nx, nz = nx / nl, nz / nl
		local yaw = math.atan2(nx, nz)
		local colour = rockColour(seed, k)
		if r.pit and hash(seed, k, 2) < 0.5 then
			colour = WET[1 + k % #WET]
		end
		local top = r.h * (0.55 + 0.12 * hash(seed, k, 4))
		if hole then
			-- Under a tunnel that leaves high up: the wall stands up to its floor.
			if hole.y > 1 then
				local hgt = hole.y - foot
				local x, y, z = W(ex + nx * 3, foot + hgt / 2 - 0.5, ez + nz * 3)
				put(list, nil, "Wall", "Block", x, y, z, ypr(yaw, -0.05, 0), width, hgt, 8, colour, "Slate", { solid = true })
			end
		else
			local hgt = top - foot
			local lean = -(0.1 + 0.1 * hash(seed, k, 5))
			local x, y, z = W(ex + nx * 3.5, foot + hgt / 2, ez + nz * 3.5)
			put(list, nil, "Wall", "Block", x, y, z, ypr(yaw, lean, (hash(seed, k, 6) - 0.5) * 0.1), width, hgt, 7 + 3 * hash(seed, k, 7), colour, "Slate", { solid = true })
			if hash(seed, k, 8) < 0.5 then
				-- A jutting slab in front now and then: the wall isn't one smooth ring.
				local h2 = hgt * (0.35 + 0.2 * hash(seed, k, 9))
				-- (Four broken columns side by side, tallest in the middle, their tops tilted: a
				-- crag, not a box.)
				local tx, tz = -nz, nx -- along the wall
				local step = width * 0.17
				for c = 0, 3 do
					local ch = h2 * ((if c == 1 or c == 2 then 0.86 else 0.5) + 0.26 * hash(seed, k + c, 12))
					local along = (c - 1.5) * step
					local out_ = 0.2 + 1.4 * hash(seed, k + c, 13)
					local cx, cy, cz = W(ex - nx * out_ + tx * along, foot + ch / 2 - 0.6, ez - nz * out_ + tz * along)
					put(list, nil, "Crag", "Block", cx, cy, cz, ypr(yaw + (hash(seed, k + c, 14) - 0.5) * 1.1, -0.12 - 0.16 * hash(seed, k + c, 15), (hash(seed, k + c, 16) - 0.5) * 0.34), step * (1.25 + 0.35 * hash(seed, k + c, 17)), ch, 4 + hash(seed, k + c, 18), rockColour(seed, k + c), "Slate", { solid = true })
				end
			end
		end
		-- The upper ring leaning in (over the tunnels too).
		local h2 = r.h * 0.6
		local inset = r.h * 0.16
		local y = r.h * 0.66
		if hole then
			y = math.max(y, hole.y + 12 + h2 * 0.3)
		end
		local x, yy, z = W(ex - nx * inset, y, ez - nz * inset)
		put(list, nil, "Roof", "Block", x, yy, z, ypr(yaw, -(0.75 + 0.2 * hash(seed, k, 10)), (hash(seed, k, 11) - 0.5) * 0.15), width, h2, 7, ROCK[1 + (k + 1) % #ROCK], "Slate", { solid = true })
	end
	-- The roof's middle: big tilted slabs.
	local capX, capZ = math.max(2, math.ceil(r.rx / 22)), math.max(2, math.ceil(r.rz / 22))
	for i = -capX + 1, capX - 1 do
		for j = -capZ + 1, capZ - 1 do
			local u, v = i / capX, j / capZ
			local x, y, z = r.x + u * r.rx * 0.8, r.h * (0.97 - 0.12 * (u * u + v * v)), r.z + v * r.rz * 0.8
			gput(list, "Roof", "Block", x, y, z, ypr(hash(seed, i + 9, j + 9) * 6, (hash(seed, i, j) - 0.5) * 0.25, (hash(seed, j, i) - 0.5) * 0.25), r.rx * 1.5 / capX + 4, 5, r.rz * 1.5 / capZ + 4, ROCK[1 + (i + j + 9) % #ROCK], "Slate", { solid = true })
		end
	end
	-- Stalactites hanging from the roof.
	local count = math.floor(r.rx * r.rz / 90)
	for k = 1, count do
		fine(k % 3 ~= 0)
		local a, d = hash(seed, k, 30) * math.pi * 2, math.sqrt(hash(seed, k, 31)) * 0.75
		local x, z = r.x + math.cos(a) * r.rx * d, r.z + math.sin(a) * r.rz * d
		local len = 3 + hash(seed, k, 32) * 7
		local top = r.h * (0.92 - 0.25 * d * d)
		local w = 0.9 + hash(seed, k, 33) * 1.2
		for s = 0, 2 do
			local f = 1 - s / 3
			gput(list, "Stalactite", "Cylinder", x, top - len * (s + 0.5) / 3, z, UP, len / 3 + 0.1, w * f, w * f, rockColour(seed, k + s), "Slate")
		end
	end
	fine(false)
end

-- Whether (lx, lz) (grotto-local) is inside a tunnel's way other than t's.
local function crossing(t: any, lx: number, lz: number): boolean
	for _, o in Cove.TUNNELS do
		if o ~= t then
			local dx, dz = o.x1 - o.x0, o.z1 - o.z0
			local len = math.sqrt(dx * dx + dz * dz)
			local ux, uz = dx / len, dz / len
			local px, pz = lx - o.x0, lz - o.z0
			local along = px * ux + pz * uz
			local across = math.abs(-px * uz + pz * ux)
			if along > -o.w / 2 - 2 and along < len + o.w / 2 + 2 and across < o.w / 2 + 1 then
				return true
			end
		end
	end
	return false
end

-- A tunnel: floor, two walls, a roof, mine timbers every few studs (the smugglers shored it up).
local function tunnel(list: { Piece }, t: any, seed: number)
	local dx, dz = t.x1 - t.x0, t.z1 - t.z0
	local len = math.sqrt(dx * dx + dz * dz)
	local yaw = math.atan2(dx, dz) -- its +z runs along the tunnel
	local f = K.frame(G.x + t.x0, G.y + t.y0, G.z + t.z0, rotY(yaw))
	local function sub(lz: number, n: string, s: string, lx: number, ly: number, r: { number }, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?)
		put(list, f, n, s, lx, ly, lz, r, w, h, d, c, m, o)
	end
	sub(len / 2, "Floor", "Block", 0, -1, ID, t.w + 2, 2, len + 2, ROCK[2], "Slate", { solid = true })
	local step = 6
	local n = math.max(1, math.ceil(len / step))
	for k = 0, n - 1 do
		local z0 = k * len / n + len / n / 2
		local seg = len / n + 1.5
		for _, side in { -1, 1 } do
			-- (Not across another tunnel's way, where two meet.)
			local wx, _, wz = K.at(f, side * (t.w / 2 + 2), 0, z0)
			if crossing(t, wx - G.x, wz - G.z) then
				continue
			end
			sub(z0, "Wall", "Block", side * (t.w / 2 + 2), t.h / 2 - 0.5, ypr(0, 0, side * (0.04 + 0.05 * hash(seed, k, side))), 4 + (k % 2) * 0.3, t.h + 2, seg, rockColour(seed, k + side), "Slate", { solid = true })
		end
		sub(z0, "Roof", "Block", (hash(seed, k, 5) - 0.5) * 1.2, t.h + 1.5, ypr(0, (hash(seed, k, 6) - 0.5) * 0.08, 0), t.w + 6 + (k % 2) * 0.3, 3.5 + (k % 2) * 0.2, seg, rockColour(seed, k + 3), "Slate", { solid = true })
		-- Timbers: two posts and a cap beam.
		if k % 2 == 0 then
			for _, side in { -1, 1 } do
				sub(z0, "Post", "Block", side * (t.w / 2 - 0.5), t.h / 2 - 0.2, ID, 0.9, t.h - 0.2, 0.9, "#4e3a28", "Wood", { solid = true })
			end
			sub(z0, "Cap", "Block", 0, t.h - 0.5, ID, t.w, 0.9, 1.1, "#4e3a28", "Wood")
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Little things.

local function lantern(list: { Piece }, lx: number, ly: number, lz: number, hung: (boolean | number)?)
	-- (hung: a rope up from it; a number is how far over it the rock it hangs from is.)
	local x, y, z = W(lx, ly, lz)
	Wreck.lantern(list, x, y, z)
	if hung then
		rope(list, nil, x, y + 1.6, z, x, y + (if type(hung) == "number" then hung else 5), z, 0.12, true)
	end
end

local function crate(list: { Piece }, lx: number, ly: number, lz: number, size: number, h: number, yaw: number, seed: number)
	local x, y, z = W(lx, ly + h, lz)
	Wreck.crate(list, K.frame(x, y, z, rotY(yaw)), size, h, seed, nil, true)
end

local function barrel(list: { Piece }, lx: number, ly: number, lz: number, dia: number, h: number)
	local x, y, z = W(lx, ly + h, lz)
	Wreck.barrel(list, x, y, z, dia, h, nil, true)
end

-- A chain from (a) to (b): dark iron links (a thin bar, fine links over it).
local function chain(list: { Piece }, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, tag: string?)
	local p = beam(list, nil, "Chain", "Block", x1, y1, z1, x2, y2, z2, 0.25, IRON, "Metal")
	p.tag = tag
	local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2 + (z2 - z1) ^ 2)
	fine(true)
	for k = 0, math.floor(len / 1.4) - 1 do
		local t = (k + 0.5) / math.floor(len / 1.4)
		local q = put(list, nil, "Link", "Block", x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, z1 + (z2 - z1) * t, ypr(k * 1.5708, 0, 0), 0.5, 0.9, 0.18, IRON, "Metal")
		q.tag = tag
	end
	fine(false)
end

-- A rock column from the pool's bed up to top (local), craggy.
local function column(list: { Piece }, lx: number, lz: number, top: number, w: number, seed: number, tag: string?)
	local bot = BED
	local hgt = top - bot
	gput(list, "Column", "Cylinder", lx, bot + hgt / 2 - 0.2, lz, UP, hgt - 0.4, w + 0.4, w + 0.4, WET[1 + seed % #WET], "Slate", { tag = tag })
	for k = 0, 3 do
		local a = k * 1.7 + seed
		local cw = w * (0.45 + 0.2 * hash(seed, k, 1))
		local ch = hgt * (0.35 + 0.4 * hash(seed, k, 2))
		gput(list, "Crag", "Block", lx + math.cos(a) * w * 0.38, bot + ch / 2, lz + math.sin(a) * w * 0.38, ypr(a, (hash(seed, k, 3) - 0.5) * 0.2, (hash(seed, k, 4) - 0.5) * 0.2), cw, ch, cw, rockColour(seed, k), "Slate")
	end
	-- Weed at the water line, barnacles.
	fine(true)
	gput(list, "Weed", "Cylinder", lx, POOL + 0.3, lz, UP, 1.2, w + 0.7, w + 0.7, ALGAE, "Grass")
	for k = 1, 3 do
		local a = k * 2.3 + seed
		gput(list, "Barnacle", "Ball", lx + math.cos(a) * (w / 2 + 0.2), POOL + 1.4 + k * 0.5, lz + math.sin(a) * (w / 2 + 0.2), ID, 0.5, 0.4, 0.5, "#cfc7b4", "Slate")
	end
	fine(false)
end

-- ---------------------------------------------------------------------------------------------
-- The course's looks.

local ROOF_Y = G.y + 40 -- where the hanging things' chains reach up to

local function hops(list: { Piece })
	for i, h in Cove.GROTTO_HOPS do
		local tag = if h.kind == "crumble" then `crumble:grotto:{i}` else nil
		local look = h.look or h.kind
		local lx, ly, lz = h.x - G.x, h.y - G.y, h.z - G.z
		local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
		if look == "ledge" then
			-- The start: a rock shelf out from the tunnel's mouth.
			local p = Wreck.hit(list, h, "grotto", i, ROCK[2], "Slate", ly - BED)
			p.n = "Ledge"
			gput(list, "LedgeLip", "Wedge", lx + h.d / 2 + 0.6, ly - 3, lz, rotY(math.pi / 2), h.w, 6, 1.2, ROCK[3], "Slate")
		elseif look == "rock" or look == "pillar" then
			local p = Wreck.hit(list, h, "grotto", i, WET[1], "Slate", 1)
			p.n = "RockTop"
			column(list, lx, lz, ly - 0.5, h.w - 0.2, i)
			-- Glowing moss round its top: the way across shows in the dark.
			put(list, f, "GlowMoss", "Cylinder", 0, -0.9, 0, UP, 0.3, h.w + 0.15, h.w + 0.15, "#4fbf8f", "Neon", { t = 0.35 })
			if look == "pillar" then
				-- A rope bridge's anchor post on it.
				fine(true)
				put(list, f, "BridgePost", "Cylinder", h.w / 2 - 0.6, 1.4, 0, UP, 2.8, 0.5, 0.5, WOOD, "Wood")
				fine(false)
			end
		elseif look == "spike" then
			-- A stalagmite worn flat on top.
			Wreck.hit(list, h, "grotto", i, WET[2], "Slate", 0.8)
			column(list, lx, lz, ly - 0.4, h.w, i)
			put(list, f, "GlowMoss", "Cylinder", 0, -0.7, 0, UP, 0.3, h.w + 0.15, h.w + 0.15, "#4fbf8f", "Neon", { t = 0.35 })
		elseif look == "jetty" then
			-- A rotten bit of the smugglers' old jetty on two posts: its boards give way.
			Wreck.hit(list, h, "grotto", i, "#5c4a36", "Wood", 0.5)
			fine(true)
			for u = -h.w / 2 + 0.55, h.w / 2 - 0.5, 1.05 do
				put(list, f, "Board", "Block", u, 0.04, 0, ID, 0.9, 0.1, h.d - 0.2, "#4a3a2a", "Wood", { tag = tag })
			end
			fine(false)
			for _, u in { -1, 1 } do
				local px, _, pz = K.at(f, u * (h.w / 2 - 0.3), 0, 0)
				put(list, nil, "JettyPost", "Cylinder", px, (h.y - 0.5 + G.y + BED) / 2, pz, UP, h.y - 0.5 - (G.y + BED), 0.8, 0.8, "#3a2c1e", "Wood")
			end
		elseif look == "cask" then
			local p = Wreck.hit(list, h, "grotto", i, "#6e4d2c", "Wood", 0.3)
			p.t = 1
			put(list, f, "Cask", "Cylinder", 0, -1.4, 0, UP, 2.8, h.w, h.w, "#6e4d2c", "Wood")
			put(list, f, "Hoop", "Cylinder", 0, -0.4, 0, UP, 0.25, h.w + 0.1, h.w + 0.1, IRON, "Metal")
			put(list, f, "Hoop", "Cylinder", 0, -2.4, 0, UP, 0.25, h.w + 0.1, h.w + 0.1, IRON, "Metal")
			put(list, f, "CaskLid", "Cylinder", 0, -0.02, 0, UP, 0.06, h.w - 0.3, h.w - 0.3, "#5a3e22", "Wood")
			chain(list, h.x, h.y, h.z, h.x, ROOF_Y, h.z)
		elseif look == "cage" then
			-- A hanging iron cage, its flat roof to stand on.
			local p = Wreck.hit(list, h, "grotto", i, IRON, "Metal", 0.3)
			p.n = "CageRoof"
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				put(list, f, "Bar", "Block", math.cos(a) * (h.w / 2 - 0.15), -2.2, math.sin(a) * (h.d / 2 - 0.15), ID, 0.18, 4.2, 0.18, IRON, "Metal")
			end
			put(list, f, "CageFloor", "Block", 0, -4.3, 0, ID, h.w, 0.25, h.d, IRON, "Metal")
			-- A skull on the cage's floor (a modelled one, shared/BoneShapes; client/BoneMeshes).
			local sk = BoneShapes.SHAPES.skull
			local sp = put(list, f, "Skull", "Mesh", 0.3, -4.17 + sk.size.y * 0.4, 0.2, rotY(0.6), sk.size.x * 0.8, sk.size.y * 0.8, sk.size.z * 0.8, "#e8dfc8", "SmoothPlastic")
			sp.mesh = "skull"
			chain(list, h.x, h.y, h.z, h.x, ROOF_Y, h.z)
		elseif look == "bridge" then
			-- The rope bridge's surviving planks (the rest long gone): each its own hop.
			Wreck.hit(list, h, "grotto", i, "#6b5236", "WoodPlanks", 0.35)
			fine(true)
			for a = -h.d / 2 + 0.4, h.d / 2 - 0.3, 0.75 do
				put(list, f, "Slat", "Block", 0, 0.03, a, ID, h.w + 0.3, 0.08, 0.55, "#5a4430", "Wood")
			end
			fine(false)
		elseif look == "island" then
			-- The checkpoint: a rock island, the smugglers' flag on it.
			local p = Wreck.hit(list, h, "grotto", i, ROCK[3], "Slate", ly - BED)
			p.n = "Island"
			for k = 0, 5 do
				local a = k / 6 * math.pi * 2 + 0.3
				local bw = 2 + hash(i, k, 1) * 2
				gput(list, "Boulder", "Ball", lx + math.cos(a) * (h.w / 2 + 0.4), ly - 2 - hash(i, k, 2) * 1.5, lz + math.sin(a) * (h.d / 2 + 0.4), ypr(a), bw * 1.4, bw, bw, rockColour(i, k), "Slate", { solid = true })
			end
			Wreck.flag(list, h)
			barrel(list, lx - 2, ly, lz + 2.2, 1.8, 2.4)
			fine(true)
			gput(list, "Weed", "Cylinder", lx, POOL + 0.3, lz, UP, 1.2, h.w + 2.5, h.w + 2.5, ALGAE, "Grass")
			fine(false)
		elseif look == "cutter" then
			-- The second checkpoint: the smugglers' cutter, sunk by the stern, her foredeck dry.
			local p = Wreck.hit(list, h, "grotto", i, "#6e573f", "WoodPlanks", 0.5)
			p.n = "CutterDeck"
			-- Her hull under the deck, down into the water.
			local hull = K.sub(f, 0, -3.2, 0)
			for _, side in { -1, 1 } do
				put(list, hull, "CutterSide", "Block", side * (h.w / 2 + 0.2), 0.6, 0, ypr(0, 0, side * 0.15), 0.5, 6, h.d + 1.5, "#4e3a28", "Wood", { solid = true })
			end
			put(list, hull, "CutterStem", "Wedge", 0, 0.6, h.d / 2 + 1.6, ID, h.w, 6, 2.2, "#4e3a28", "Wood")
			put(list, hull, "CutterBottom", "Block", 0, -2.4, 0, ID, h.w, 1, h.d + 1, "#3e2f22", "Wood")
			put(list, f, "Mast", "Cylinder", 0.1, 3.7, -0.8, ypr(0, 0, math.pi / 2 + 0.25), 8.6, 0.6, 0.6, WOOD, "Wood")
			put(list, f, "Sail", "Block", 0.5, 4.2, 0.3, ypr(0.3, 0, 0.25), 0.1, 4.5, 2.4, "#cfc4a6", "Fabric")
			Wreck.flag(list, h)
			-- Her stern, under water behind her.
			put(list, f, "CutterStern", "Block", 0, -2.5, -h.d / 2 - 2.5, ypr(0, -0.35, 0), h.w, 1, 5, "#3e2f22", "Wood")
		elseif look == "beam" then
			-- An old mine timber laid across to the tunnel's mouth.
			local p = Wreck.hit(list, h, "grotto", i, "#5a4026", "Wood", 1.2)
			p.n = "Timber"
			put(list, f, "TimberBand", "Block", 0, -0.6, h.d * 0.3, ID, h.w + 0.15, 1.25, 0.3, IRON, "Metal")
			-- (Its far end runs on into the notch cut for it in the tunnel's sill.)
			put(list, f, "TimberEnd", "Block", 0, -0.62, h.d / 2 + 0.6, ID, h.w - 0.1, 1.16, 1.4, "#5a4026", "Wood", { solid = true })
		elseif look == "tunnel" then
			-- The finish: the "up" tunnel's own floor (an invisible top, to be sure of it).
			local p = Wreck.hit(list, h, "grotto", i, ROCK[2], "Slate", 1)
			p.t = 1
		end
	end
	-- The rope bridge's ropes: from the pillar to the island, sagging over the missing planks.
	do
		local a, b = Cove.GROTTO_HOPS[7], Cove.GROTTO_HOPS[10]
		for _, side in { -1, 1 } do
			local off = side * 1.3
			local x1, z1 = a.x + 1.2, a.z + off
			local x2, z2 = b.x - 3.2, b.z + off
			-- Hand ropes and foot ropes, each in two sagging runs.
			for _, yy in { 2.6, -0.2 } do
				local mid = (x1 + x2) / 2
				rope(list, nil, x1, a.y + yy, z1, mid, a.y + yy - 0.8, (z1 + z2) / 2, 0.18, true)
				rope(list, nil, mid, a.y + yy - 0.8, (z1 + z2) / 2, x2, b.y + yy, z2, 0.18, true)
			end
		end
		-- A snapped plank or two dangling.
		fine(true)
		local mx = (Cove.GROTTO_HOPS[8].x + Cove.GROTTO_HOPS[9].x) / 2
		put(list, nil, "Dangle", "Block", mx, a.y - 1.6, a.z + 1.1, ypr(0, 0, 1.3), 2.2, 0.1, 0.55, "#5a4430", "Wood")
		-- (Still tied by one end to the foot rope over it.)
		local t = math.clamp((mx + 0.29 - (a.x + 1.2)) / (b.x - 3.2 - (a.x + 1.2)), 0, 1)
		local footY = if t < 0.5 then a.y - 0.2 - 1.6 * t else a.y - 1 + (b.y - 0.2 - (a.y - 1)) * (t - 0.5) * 2
		rope(list, nil, mx + 0.29, a.y - 0.6, a.z + 1.1, mx + 0.29, footY, a.z + 1.3 + (b.z - a.z) * t, 0.14)
		fine(false)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The pool.

local function pool(list: { Piece })
	local r = Cove.ROOMS.drowned
	gput(list, "Pool", "Block", r.x, POOL - 0.5, r.z, ID, r.rx * 2 + 6, 1, r.rz * 2 + 6, "#0d2230", "Glass", { t = 0.15, tag = "tide:grotto" })
	gput(list, "PoolBed", "Block", r.x, BED - 1, r.z, ID, r.rx * 2 + 10, 2, r.rz * 2 + 10, "#141a1e", "Slate")
	-- Pale glowing weed under the surface and a few drifting bits on it.
	fine(true)
	for k = 1, 26 do
		local a, d = hash(7, k, 1) * math.pi * 2, math.sqrt(hash(7, k, 2)) * 0.85
		local x, z = r.x + math.cos(a) * r.rx * d, r.z + math.sin(a) * r.rz * d
		gput(list, "GlowWeed", "Cylinder", x, POOL - 2.5, z, UP, 3 + hash(7, k, 3) * 3, 0.5, 0.5, "#5fe3c0", "Neon", { t = 0.35 })
	end
	for k = 1, 8 do
		local a, d = hash(8, k, 1) * math.pi * 2, math.sqrt(hash(8, k, 2)) * 0.8
		local x, z = r.x + math.cos(a) * r.rx * d, r.z + math.sin(a) * r.rz * d
		gput(list, "Flotsam", "Block", x, POOL + 0.05, z, ypr(hash(8, k, 3) * 6), 2.4, 0.3, 0.7, "#4a3a2a", "Wood", { tag = "tide:grotto" })
	end
	fine(false)
end

-- ---------------------------------------------------------------------------------------------
-- Smugglers' Landing: the falls' back, the jetty, the smugglers' camp, the signs.

local function landing(list: { Piece })
	local r = Cove.ROOMS.landing
	-- The falls, seen from behind: sheets of water over the cave's mouth on the west wall, light
	-- coming through.
	local fx = r.x - r.rx + 1.5
	gput(list, "Mouth", "Block", fx - 3, 9, 0, ID, 2, 20, 18, "#cfe8f0", "Neon", { t = 0.55, light = { colour = "#bfe6ff", range = 40, brightness = 1.4 } })
	for k = -3, 3 do
		gput(list, "FallsBack", "Block", fx, 9, k * 2.6, ypr(0, 0, (hash(k, 1) - 0.5) * 0.03), 0.6, 20, 2.8, if k % 2 == 0 then "#d4ecf5" else "#bfe0ec", "Glass", { t = 0.35, tag = "falls" })
	end
	gput(list, "Splash", "Block", fx + 1.5, 0.2, 0, ID, 3, 0.4, 16, "#e8f6fb", "Glass", { t = 0.3, tag = "splash" })
	-- The arch round the mouth.
	for _, side in { -1, 1 } do
		gput(list, "Arch", "Block", fx + 0.5, 10, side * 10, ypr(0, 0, side * 0.1), 4, 22, 3, ROCK[1], "Slate", { solid = true })
	end
	gput(list, "Arch", "Block", fx + 0.5, 20.5, 0, ID, 4, 3, 22, ROCK[3], "Slate", { solid = true })
	-- The way out (E at the falls).
	-- The jetty along the south side over a little inlet.
	gput(list, "Inlet", "Block", r.x - 4, -0.9, 9, ID, 22, 0.3, 7, "#0d2230", "Glass", { t = 0.15 })
	for k = 0, 5 do
		gput(list, "JettyBoard", "Block", r.x - 12 + k * 3.2, 0.2, 5.2, ID, 3, 0.35, 4, if k % 2 == 0 then "#6b5236" else "#5e4830", "Wood", { solid = true })
	end
	-- A rowboat tied to it.
	do
		local bx, bz = r.x - 4, 9.5
		for _, side in { -1, 1 } do
			gput(list, "BoatSide", "Block", bx, -0.2, bz + side * 1.5, ypr(0, 0, side * 0.25), 7, 1.2, 0.3, "#7a3b2a", "Wood")
		end
		gput(list, "BoatBow", "Wedge", bx + 4.2, -0.2, bz, rotY(math.pi / 2), 3, 1.2, 1.6, "#7a3b2a", "Wood")
		gput(list, "BoatSeat", "Block", bx, 0.1, bz, ID, 0.8, 0.2, 2.8, "#8a6a45", "Wood")
		gput(list, "Oar", "Block", bx - 1, 0.3, bz + 0.6, rotY(0.3), 6, 0.15, 0.4, "#8a6a45", "Wood")
		local x1, y1, z1 = W(bx + 4.5, 0.4, bz)
		local x2, y2, z2 = W(bx + 6, 0.6, 7.2)
		rope(list, nil, x1, y1, z1, x2, y2, z2, 0.15, true)
	end
	-- The smugglers' camp: a table with their map, crates, kegs, a hammock, lanterns.
	do
		local tx, tz = r.x + 2, -8
		gput(list, "Table", "Block", tx, 2.6, tz, ID, 5, 0.35, 3, "#6e4d2c", "Wood", { solid = true })
		for _, c in { { -2.2, -1.2 }, { 2.2, -1.2 }, { -2.2, 1.2 }, { 2.2, 1.2 } } do
			gput(list, "TableLeg", "Block", tx + c[1], 1.2, tz + c[2], ID, 0.35, 2.6, 0.35, "#4e3a28", "Wood")
		end
		gput(list, "Map", "Block", tx, 2.8, tz, rotY(0.1), 3.4, 0.05, 2.2, "#e6d6a8", "Fabric", { text = "SALTWIND HOARD: 3 DOUBLOONS OPEN THE DOOR", textFace = "Top", tc = "#5a3a1a", font = "hand" })
		local lx, ly, lz = W(tx + 1.8, 3.1, tz - 1)
		Wreck.lantern(list, lx, ly, lz)
		gput(list, "Stool", "Cylinder", tx - 1, 1.1, tz + 2.4, UP, 2.2, 1.4, 1.4, "#5a3e22", "Wood", { solid = true })
		gput(list, "Mug", "Cylinder", tx - 1.3, 3.1, tz + 0.4, UP, 0.6, 0.45, 0.45, "#8a8a8a", "Metal")
		gput(list, "Dagger", "Block", tx + 0.6, 2.82, tz + 0.7, rotY(0.8), 1.4, 0.08, 0.22, "#9a9a9a", "Metal")
	end
	crate(list, r.x + 9, 0, -11, 3, 3, 0.3, 61)
	crate(list, r.x + 11.5, 0, -8.5, 2.6, 2.6, -0.2, 62)
	crate(list, r.x + 10, 3, -10.5, 2.4, 2.4, 0.6, 63)
	barrel(list, r.x + 6, 0, -13, 2.2, 3)
	barrel(list, r.x + 3.5, 0, -13.5, 2.2, 3)
	fine(true)
	-- A hammock slung between two posts.
	do
		local x1, y1, z1 = W(r.x - 10, 4.5, -10)
		local x2, y2, z2 = W(r.x - 3, 4.5, -12)
		for _, p in { { x1, z1 }, { x2, z2 } } do
			put(list, nil, "HammockPost", "Cylinder", p[1], G.y + 2.5, p[2], UP, 5, 0.5, 0.5, WOOD, "Wood")
		end
		beam(list, nil, "Hammock", "Block", x1, y1 - 1.6, z1, x2, y2 - 1.6, z2, 1.8, "#b9a77e", "Fabric", nil, 0.15)
		rope(list, nil, x1, y1, z1, x1 + (x2 - x1) * 0.12, y1 - 1.5, z1 + (z2 - z1) * 0.12)
		rope(list, nil, x2, y2, z2, x2 - (x2 - x1) * 0.12, y2 - 1.5, z2 - (z2 - z1) * 0.12)
	end
	-- Coils of rope, a pick, a spade, old bottles.
	gput(list, "Coil", "Cylinder", r.x - 6, 0.35, -6, UP, 0.7, 2.6, 2.6, "#6b5a3e", "Fabric")
	gput(list, "Pick", "Block", r.x + 13, 2, -3, ypr(0, 0, 0.35), 0.3, 4, 0.3, "#6e4d2c", "Wood")
	gput(list, "PickHead", "Block", r.x + 13.6, 3.9, -3, ypr(0, 0, 0.35), 2.6, 0.35, 0.35, IRON, "Metal")
	for k = 0, 3 do
		gput(list, "Bottle", "Cylinder", r.x + 4 + k * 0.6, 0.5, -14.5 + (k % 2) * 0.5, UP, 1, 0.4, 0.4, if k % 2 == 0 then "#2f5a3a" else "#5a3a1f", "Glass", { t = 0.2 })
	end
	fine(false)
	-- Lanterns round the walls.
	lantern(list, r.x + 6, 4, -14.5, 6.8)
	lantern(list, r.x - 14, 5, 6, 8)
	lantern(list, r.x + 14, 5, 8, 6.5)
	-- The signs, on a post by the tunnel's mouth, read as you walk in from the falls: where this is,
	-- the way on, and a note on where the vault is. (They were sunk in the rock, facing into it.)
	local sx, sz = r.x + 15.4, -5.6
	local lean = -math.pi / 2 - 0.3
	gput(list, "SignPost", "Block", sx + 0.42, 3.8, sz + 0.1, ypr(lean, 0, 0), 0.5, 7.6, 0.4, "#3f2c1a", "Wood")
	gput(list, "Sign", "Block", sx, 6.7, sz, ypr(lean, 0, 0.03), 5.6, 1.7, 0.3, "#5a4026", "Wood", { text = "SMUGGLERS' LANDING", textFace = "Back", tc = "#f2d27a" })
	gput(list, "Arrow", "Block", sx, 5.3, sz, ypr(lean, 0, -0.03), 2.6, 0.9, 0.2, "#6e1e1e", "Wood", { text = "→", textFace = "Back", tc = "#d8c08a" })
	gput(list, "Note", "Block", sx + 0.05, 3.5, sz, ypr(lean, 0, -0.04), 4, 2.2, 0.06, "#efe3c2", "Fabric", { text = "Over the black water to the lantern. Three doubloons open the vault. - R.H.", textFace = "Back", tc = "#3a2a14", font = "hand" })
end

-- ---------------------------------------------------------------------------------------------
-- The Glowworm Cavern: the Lantern Ledge, the glowworms, the stair up to the back tunnel.

local function cavern(list: { Piece })
	local r = Cove.ROOMS.cavern
	local L = Cove.LEDGE
	local lx, ly, lz = L.x - G.x, L.y - G.y, L.z - G.z
	-- The ledge: a rock shelf from the "up" tunnel's mouth along the west wall, on struts.
	gput(list, "Ledge", "Block", lx - 2, ly - 1, lz, ID, 10, 2, 10, ROCK[3], "Slate", { solid = true })
	gput(list, "LedgeUnder", "Wedge", lx - 2, ly - 6, lz, ypr(-math.pi / 2, 0, 0), 10, 8, 6, ROCK[1], "Slate")
	-- The smugglers' old lantern on a barrel, the doubloon by it, a rope rail.
	barrel(list, lx + 1.5, ly, lz - 2.5, 2, 2.6)
	local d = Cove.SPOTS.d3
	Wreck.coin(list, d.x, d.y + 2.65, d.z, "d3")
	local ax, ay, az = W(lx + 1, ly + 2.65, lz - 4)
	Wreck.lantern(list, ax, ay, az)
	gput(list, "SignPost", "Block", lx - 0.7, ly + 1.9, lz - 4.98, ID, 0.4, 3.8, 0.3, "#3f2c1a", "Wood")
	gput(list, "LedgeSign", "Block", lx - 0.7, ly + 3, lz - 4.7, ypr(0, 0, 0.04), 4, 1.6, 0.25, "#5a4026", "Wood", { text = "LANTERN LEDGE", textFace = "Back", tc = "#f2d27a" })
	for _, zz in { -4.6, 4.6 } do
		local x1, y1, z1 = W(lx + 2.6, ly + 2.4, lz + zz)
		gput(list, "RailPost", "Cylinder", lx + 2.6, ly + 1.2, lz + zz, UP, 2.4, 0.4, 0.4, WOOD, "Wood")
		if zz > 0 then
			local x2, y2, z2 = W(lx + 2.6, ly + 2.4, lz - 4.6)
			rope(list, nil, x1, y1, z1, x2, y2 - 0.5, z2, 0.18, true)
		end
	end
	-- Glowworms: soft blue-green dots all over the roof (they twinkle, client/Cove).
	fine(true)
	for k = 1, 90 do
		local a, dd = hash(41, k, 1) * math.pi * 2, math.sqrt(hash(41, k, 2)) * 0.85
		local x, z = r.x + math.cos(a) * r.rx * dd, r.z + math.sin(a) * r.rz * dd
		local y = r.h * (0.86 - 0.3 * dd * dd) - 0.6
		gput(list, "Glowworm", "Ball", x, y, z, ID, 0.35, 0.35, 0.35, if k % 3 == 0 then "#9ff5ff" else "#6ff0c8", "Neon", { tag = "glow" })
		if k % 4 == 0 then
			gput(list, "Thread", "Cylinder", x, y - 1, z, UP, 2, 0.06, 0.06, "#bff7ff", "Neon", { t = 0.5 })
		end
	end
	fine(false)
	gput(list, "GlowLight", "Ball", r.x, r.h * 0.6, r.z, ID, 0.4, 0.4, 0.4, "#6ff0c8", "Neon", { t = 1, light = { colour = "#6ff0c8", range = 40, brightness = 1.2 } })
	-- A shallow pool on the floor, glowing a little.
	gput(list, "Puddle", "Cylinder", r.x + 4, 0.05, r.z + 3, UP, 0.1, 9, 9, "#163a44", "Glass", { t = 0.2 })
	-- Rock steps up to the back tunnel (south side, from the floor to its mouth at 10).
	for k = 0, 7 do
		local z = 4 + k * 1.7
		local top = (k + 1) * 1.25
		gput(list, "Step", "Block", r.x, top / 2, z, ID, 8 + (k % 2) * 0.3, top, 1.9, rockColour(43, k), "Slate", { solid = true })
	end
	lantern(list, r.x + 5, 11.5, 15.5, 10.5)
	-- Stalagmites on the floor.
	for k = 1, 6 do
		local a = k * 1.05 + 0.4
		local x, z = r.x + math.cos(a) * r.rx * 0.7, r.z + math.sin(a) * r.rz * 0.7
		if z < 2 or x > r.x + 6 then
			local hgt = 2 + hash(44, k, 1) * 4
			for s = 0, 2 do
				gput(list, "Stalagmite", "Cylinder", x, hgt * (s + 0.5) / 3, z, UP, hgt / 3 + 0.1, (1.6 - s * 0.45), (1.6 - s * 0.45), rockColour(44, k + s), "Slate", { solid = s == 0 })
			end
		end
	end
	-- A carved warning over the vault's door.
	local v = Cove.VAULT_DOOR
	gput(list, "Carving", "Block", v.x - G.x, 13.5, v.z - G.z + 1.95, ID, 12, 2.2, 0.3, "#3a3f44", "Slate", { text = "THREE DOUBLOONS OF THE SALTWIND", textFace = "Back", tc = "#e0c070" })
	lantern(list, v.x - G.x - 4.1, 6, v.z - G.z + 1.7, 6.3)
	lantern(list, v.x - G.x + 4.1, 6, v.z - G.z + 1.7, 6.3)
end

-- ---------------------------------------------------------------------------------------------
-- The Saltwind Vault: the round door with three slots, the hoard, the Tidebreaker on show.

local function vault(list: { Piece })
	local v = Cove.VAULT_DOOR
	local dx, dz = v.x - G.x, v.z - G.z - 2.6
	-- The door's frame.
	-- The door's frame: an iron ring of segments round the opening.
	for k = 0, 15 do
		local a = (k + 0.5) / 16 * math.pi * 2
		gput(list, "DoorFrame", "Block", dx + math.cos(a) * 5.6, 5.6 + math.sin(a) * 5.6, dz, rotZ(a + math.pi / 2), 2.3, 1, 1.4, "#4a4a4c", "Metal")
	end
	for _, side in { -1, 1 } do
		gput(list, "DoorJamb", "Block", dx + side * 6.5, 5.6, dz, ID, 2, 12, 2, ROCK[1], "Slate", { solid = true })
	end
	-- The door itself (shut): a brass disc, studs, three slots for the doubloons.
	gput(list, "VaultDoor", "Cylinder", dx, 5.6, dz + 0.8, rotY(math.pi / 2), 0.9, 10, 10, BRASS, "Metal", { solid = true, tag = "vaultdoor" })
	gput(list, "DoorRing", "Cylinder", dx, 5.6, dz + 1.3, rotY(math.pi / 2), 0.2, 8, 8, "#8a6a2a", "Metal", { tag = "vaultdoor" })
	gput(list, "DoorHub", "Cylinder", dx, 5.6, dz + 1.45, rotY(math.pi / 2), 0.3, 3, 3, IRON, "Metal", { tag = "vaultdoor" })
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		gput(list, "Stud", "Ball", dx + math.cos(a) * 4.5, 5.6 + math.sin(a) * 4.5, dz + 1.3, ID, 0.45, 0.45, 0.45, IRON, "Metal", { tag = "vaultdoor" })
	end
	for k = 1, 3 do
		local a = math.pi / 2 - (k - 2) * 0.9 -- (filled left to right, as the vault's card shows them)
		local sx, sy = dx + math.cos(a) * 2.6, 5.6 + math.sin(a) * 2.6
		gput(list, "Slot", "Cylinder", sx, sy, dz + 1.4, rotY(math.pi / 2), 0.2, 1.4, 1.4, "#1a1a1a", "Metal", { tag = "vaultdoor" })
		gput(list, "SlotCoin", "Cylinder", sx, sy, dz + 1.5, rotY(math.pi / 2), 0.16, 1.1, 1.1, GOLD, "Neon", { tag = `slot:{k}` })
	end
	-- Swung open (once opened): the door turned back against the tunnel wall.
	gput(list, "VaultDoorOpen", "Cylinder", dx - 5.4, 5.6, dz - 4.6, ID, 0.9, 10, 10, BRASS, "Metal", { tag = "vaultopen" })
	-- The hoard room.
	local r = Cove.ROOMS.vault
	local light = { colour = "#ffcf6a", range = 30, brightness = 1.6 }
	gput(list, "HoardLight", "Ball", r.x, 12, r.z, ID, 0.4, 0.4, 0.4, "#ffcf6a", "Neon", { t = 1, light = light })
	-- Gold heaped round the walls.
	for k = 1, 14 do
		local a = k / 14 * math.pi * 2
		local x, z = r.x + math.cos(a) * r.rx * 0.78, r.z + math.sin(a) * r.rz * 0.78
		if z < r.z + 6 then
			local s = 2.4 + hash(51, k, 1) * 2
			gput(list, "Gold", "Ball", x, s * 0.2, z, ypr(a), s * 1.6, s * 0.7, s * 1.3, GOLD, "Metal")
			fine(true)
			for j = 1, 4 do
				gput(list, "Coin", "Cylinder", x + (hash(52, k, j) - 0.5) * s, s * 0.45 + hash(53, k, j) * 0.4, z + (hash(54, k, j) - 0.5) * s, ypr(hash(55, k, j) * 6, 0, math.pi / 2 + (hash(56, k, j) - 0.5)), 0.12, 0.9, 0.9, "#ffd84a", "Metal")
			end
			fine(false)
		end
	end
	-- Goblets, a crown, gem-studded chests round the room.
	crate(list, r.x + 9, 0, r.z - 4, 2.8, 2.2, 0.4, 71)
	gput(list, "Goblet", "Cylinder", r.x + 9, 2.9, r.z - 4, UP, 1.2, 0.7, 0.7, GOLD, "Metal")
	gput(list, "Crown", "Cylinder", r.x - 9.5, 2.6, r.z - 5, UP, 0.8, 1.4, 1.4, GOLD, "Metal")
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		gput(list, "Gem", "Ball", r.x - 9.5 + math.cos(a) * 0.55, 3, r.z - 5 + math.sin(a) * 0.55, ID, 0.3, 0.3, 0.3, if k % 2 == 0 then "#e0245e" else "#2ec4ff", "Neon")
	end
	gput(list, "CrownStand", "Block", r.x - 9.5, 1.1, r.z - 5, ID, 2.4, 2.2, 2.4, "#5a3a20", "Wood", { solid = true })
	-- The Tidebreaker's plinth (client/Cove puts the car on it), two lamps on it.
	local c = Cove.CAR
	local cx, cz = c.x - G.x, c.z - G.z
	gput(list, "Plinth", "Block", cx, 0.3, cz, rotY(c.yaw), 9, 0.6, 16, "#3a2a1c", "WoodPlanks", { solid = true })
	gput(list, "PlinthTrim", "Block", cx, 0.62, cz, rotY(c.yaw), 9.4, 0.1, 16.4, BRASS, "Metal")
	-- (Its name on both long sides, facing out.)
	for _, e in { -1, 1 } do
		gput(list, "PlinthSign", "Block", cx + math.cos(c.yaw) * e * 4.85, 0.85, cz - math.sin(c.yaw) * e * 4.85, rotY(c.yaw), 0.2, 1.3, 4.6, "#2a1c10", "Wood", { text = "TIDEBREAKER", textFace = if e > 0 then "Right" else "Left", tc = "#f2d27a" })
	end
	-- The captain's hoard chest (finishes the quest).
	local h = Cove.CHEST
	local hx, hz = h.x - G.x, h.z - G.z
	gput(list, "Chest", "Block", hx, 1.1, hz, ID, 4.2, 2.2, 2.6, "#5a3a20", "Wood", { solid = true })
	gput(list, "ChestLid", "Block", hx, 2.6, hz, ID, 4.3, 0.9, 2.7, "#6b4526", "Wood", { tag = "chest" })
	gput(list, "ChestLidOpen", "Block", hx, 3.6, hz - 1.7, ypr(0, -1.2, 0), 4.3, 0.9, 2.7, "#6b4526", "Wood", { tag = "chestopen" })
	for _, u in { -1.5, 1.5 } do
		gput(list, "ChestBand", "Block", hx + u, 1.6, hz, ID, 0.3, 3.2, 2.75, BRASS, "Metal")
	end
	gput(list, "ChestLock", "Block", hx, 2.2, hz + 1.4, ID, 0.8, 0.9, 0.25, BRASS, "Metal")
	gput(list, "ChestGlow", "Block", hx, 2.25, hz, ID, 3.6, 0.2, 2.1, GOLD, "Neon", { t = 0.1, tag = "chestopen" })
	-- The captain's portrait over it.
	gput(list, "Portrait", "Block", hx, 8, r.z - r.rz + 1.2, ID, 5, 6, 0.3, "#3a2a1c", "Wood")
	gput(list, "PortraitFace", "Block", hx, 8.2, r.z - r.rz + 1.4, ID, 4, 4.4, 0.1, "#7a5a44", "SmoothPlastic")
	gput(list, "PortraitHat", "Wedge", hx, 9.9, r.z - r.rz + 1.5, ID, 3.2, 1, 0.1, "#1b1b1b", "SmoothPlastic")
	gput(list, "PortraitPlate", "Block", hx, 5.3, r.z - r.rz + 1.5, ID, 3.6, 0.7, 0.1, BRASS, "Metal", { text = "CAPT. R. HALE", textFace = "Back", tc = "#2a1c10" })
	lantern(list, r.x - 6, 5, r.z - r.rz + 3, true)
	lantern(list, r.x + 6, 5, r.z - r.rz + 3, true)
end

function Grotto.pieces(): { Piece }
	local list: { Piece } = {}
	K.FINE = false
	for name, seed in { landing = 11, drowned = 12, cavern = 13, vault = 14 } do
		room(list, name, seed)
	end
	for k, t in Cove.TUNNELS do
		tunnel(list, t, 20 + k)
	end
	pool(list)
	hops(list)
	landing(list)
	cavern(list)
	vault(list)
	-- Pale light falling through cracks in the Drowned Grotto's roof.
	for k, x in { -40, -14, 12, 38 } do
		local z = if k % 2 == 0 then -6 else 5
		gput(list, "Crack", "Ball", x, 30, z, ID, 0.4, 0.4, 0.4, "#9fd0e8", "Neon", { t = 1, light = { colour = "#8fc4dc", range = 50, brightness = 1.5 } })
		-- (No shaft: a see-through neon box read as a hard-edged white column standing on the
		-- floor; Studio walk 2026-12-21. The crack's light does the work.)
	end
	-- Lanterns along the Drowned Grotto's walls, and the back tunnel's.
	lantern(list, -34.7, 8, -21.4, 7.2)
	lantern(list, -5, 10, 27, 9.2)
	lantern(list, 27.3, 14, -22.4, 7.6)
	lantern(list, 41.4, 17, 17.1, 7)
	for x = 60, -80, -35 do
		lantern(list, x, 16, 46 - 3.5, true)
	end
	K.FINE = false
	return list
end

return Grotto
