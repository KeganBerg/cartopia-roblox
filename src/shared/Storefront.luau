--!strict
-- A city lot's street floor as a row of walk-in shops, shared by Meridian City (shared/Metro) and
-- Downtown Highvale (shared/Downtown). Each street side of a lot is cut into shop units about UNIT
-- wide and DEPTH deep; each gets a glass front with an open door, walls between it and the next,
-- a fascia with its business's sign and an awning. Behind the shops and at corners where two runs
-- meet, the floor is solid. Inside each shop is client/Interiors' (shared/Interiors), built only
-- right by its door.
--
-- Pieces are in the lot's own frame (u, v from its middle), in shared/FarmProps' shape; floor is
-- the y of the shops' floor in that frame and HEIGHT the storey's height above it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Interiors = shared("Interiors")

local Storefront = {}

type Piece = { [string]: any }
-- lobby: the tower over it is tall enough for a lobby (its first shop on its first street side).
export type Lot = { w: number, d: number, seed: number, faces: { { number } }, lobby: boolean? }
-- One shop: face { fu, fv } (its outward side), theta (its frame's turn: a along its front, b
-- inward), front { u, v } (its front's middle in the lot's frame), w (its width), seed, kind.
export type Unit = { face: { number }, theta: number, front: { number }, w: number, seed: number, kind: string }

Storefront.UNIT = 46 -- about this wide
Storefront.DEPTH = Interiors.DEPTH
Storefront.HEIGHT = 15.6 -- the street floor's storey, floor to the tower's first storey
Storefront.MIN = 22 -- narrower runs are left solid
local GLASS = "#9fc6dc"
local DOOR, TOP = 7, 11.5

local function onStreet(l: Lot, fu: number, fv: number): boolean
	for _, f in l.faces do
		if f[1] == fu and f[2] == fv then
			return true
		end
	end
	return false
end

-- The shop units along a lot's street sides.
function Storefront.units(l: Lot): { Unit }
	local out: { Unit } = {}
	local D = Storefront.DEPTH
	for fi, f in l.faces do
		local fu, fv = f[1], f[2]
		local theta = math.atan2(-fu, -fv)
		local au, av = math.cos(theta), -math.sin(theta) -- along
		local L = if fv ~= 0 then l.w else l.d
		local half = if fv ~= 0 then l.d / 2 else l.w / 2
		-- Where the run starts and ends: short of the corners shared with another street side.
		local function endOf(sign: number): number
			local eu, ev = math.floor(au * sign + 0.5), math.floor(av * sign + 0.5)
			return if onStreet(l, eu, ev) then D else 1
		end
		local from, to = -L / 2 + endOf(-1), L / 2 - endOf(1)
		local n = math.max(1, math.floor((to - from) / Storefront.UNIT + 0.5))
		local uw = (to - from) / n
		if uw < Storefront.MIN then
			continue
		end
		for k = 0, n - 1 do
			local c = from + (k + 0.5) * uw
			local seed = l.seed * 100 + fi * 13 + k
			table.insert(out, {
				face = f,
				theta = theta,
				front = { fu * half + au * c, fv * half + av * c },
				w = uw,
				seed = seed,
				kind = if l.lobby and fi == 1 and k == math.floor((n - 1) / 2) then "lobby" else Interiors.pick(seed),
			})
		end
	end
	return out
end

-- The street floor's pieces, added to out:
--   mid:  one solid block (drawn from far off)
--   near: the solid core behind the shops and corners, and each shop's front: glass either side
--         of an open door, pillars, the walls between shops, a fascia, sign, awning and mat
-- wall: the walls' colour; base: the far block's colour.
function Storefront.floor(out: { Piece }, l: Lot, floor: number, wall: string, base: string)
	local w, d = l.w, l.d
	local H = Storefront.HEIGHT
	local D = Storefront.DEPTH
	local mid = floor + H / 2
	table.insert(out, { n = "Base", s = "Block", u = 0, y = mid, v = 0, w = w, h = H, d = d, c = base, lod = "mid", solid = true })
	local u0 = -w / 2 + (if onStreet(l, -1, 0) then D else 0)
	local u1 = w / 2 - (if onStreet(l, 1, 0) then D else 0)
	local v0 = -d / 2 + (if onStreet(l, 0, -1) then D else 0)
	local v1 = d / 2 - (if onStreet(l, 0, 1) then D else 0)
	if u1 - u0 > 1 and v1 - v0 > 1 then
		table.insert(out, { n = "Core", s = "Block", u = (u0 + u1) / 2, y = mid, v = (v0 + v1) / 2, w = u1 - u0, h = H, d = v1 - v0, c = wall, lod = "near", solid = true })
	end
	-- Where two shop runs meet, a corner block dressed as a lit display window on both streets:
	-- glass over a warm-lit display, a pillar at the corner, the fascia carried round it.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		if onStreet(l, c[1], 0) and onStreet(l, 0, c[2]) then
			local cu, cv = c[1] * (w / 2 - D / 2), c[2] * (d / 2 - D / 2)
			table.insert(out, { n = "Corner", s = "Block", u = cu - c[1] * 0.6, y = mid, v = cv - c[2] * 0.6, w = D - 1.2, h = H, d = D - 1.2, c = wall, lod = "near", solid = true })
			local pane = D - 3
			-- (The face on the u side, then the one on the v side.)
			for _, side in { { c[1], 0 }, { 0, c[2] } } do
				local alongU = side[2] ~= 0
				local fu = if alongU then cu - c[1] * 0.9 else c[1] * (w / 2 - 0.15)
				local fv = if alongU then c[2] * (d / 2 - 0.15) else cv - c[2] * 0.9
				local iu = if alongU then fu else fu - side[1] * 0.5
				local iv = if alongU then fv - side[2] * 0.5 else fv
				table.insert(out, { n = "Display", s = "Block", u = iu, y = floor + TOP / 2, v = iv, w = if alongU then pane else 0.3, h = TOP - 0.6, d = if alongU then 0.3 else pane, c = "#ffe2b0", m = "Neon", t = 0.35, lod = "near" })
				table.insert(out, { n = "Glass", s = "Block", u = fu, y = floor + TOP / 2, v = fv, w = if alongU then pane else 0.3, h = TOP, d = if alongU then 0.3 else pane, c = GLASS, m = "Glass", t = 0.55, lod = "near", solid = true })
				table.insert(out, { n = "Fascia", s = "Block", u = fu, y = floor + TOP + (H - TOP) / 2, v = fv, w = if alongU then D else 0.8, h = H - TOP, d = if alongU then 0.8 else D, c = wall, lod = "near", solid = true })
				table.insert(out, { n = "Sill", s = "Block", u = fu, y = floor + 0.4, v = fv, w = if alongU then pane else 0.9, h = 0.8, d = if alongU then 0.9 else pane, c = wall, lod = "near", solid = true })
			end
			table.insert(out, { n = "Pillar", s = "Block", u = c[1] * (w / 2 - 0.8), y = mid, v = c[2] * (d / 2 - 0.8), w = 1.6, h = H, d = 1.6, c = wall, lod = "near", solid = true })
		end
	end
	-- A run too short for shops is solid wall too (Storefront.units skips it).
	local made: { [string]: boolean } = {}
	local list = Storefront.units(l)
	for _, u in list do
		made[`{u.face[1]},{u.face[2]}`] = true
	end
	for _, f in l.faces do
		if not made[`{f[1]},{f[2]}`] then
			local alongU = f[2] ~= 0
			local du, dv = f[1] * (w / 2 - D / 2), f[2] * (d / 2 - D / 2)
			table.insert(out, { n = "Shut", s = "Block", u = du, y = mid, v = dv, w = if alongU then w else D, h = H, d = if alongU then D else d, c = wall, lod = "near", solid = true })
		end
	end
	for _, u in list do
		local info = Interiors.KINDS[u.kind]
		local th = u.theta
		local au, av = math.cos(th), -math.sin(th)
		local bu, bv = -u.face[1], -u.face[2]
		local function put(p: Piece, a: number, b: number)
			p.u, p.v = u.front[1] + au * a + bu * b, u.front[2] + av * a + bv * b
			p.ry = th + (p.ry or 0)
			p.lod = p.lod or "near"
			table.insert(out, p)
		end
		local pane = (u.w - DOOR - 2.4) / 2
		for _, s in { -1, 1 } do
			-- A glass pane each side of the door, a pillar at each end.
			put({ n = "Glass", s = "Block", y = floor + TOP / 2, w = pane, h = TOP, d = 0.3, c = GLASS, m = "Glass", t = 0.55, solid = true }, s * (DOOR / 2 + pane / 2), 0)
			put({ n = "Pillar", s = "Block", y = mid, w = 1.2, h = H, d = 1.6, c = wall, solid = true }, s * (u.w / 2 - 0.6), 0.2)
			-- The wall between this shop and the next.
			put({ n = "Partition", s = "Block", y = mid, w = 0.6, h = H, d = D - 0.4, c = wall, solid = true }, s * (u.w / 2 - 0.3), D / 2)
		end
		-- Over the glass and door: the fascia, the business's sign on it, an awning over the door.
		put({ n = "Fascia", s = "Block", y = floor + TOP + (H - TOP) / 2, w = u.w - 2.4, h = H - TOP, d = 0.8, c = wall, solid = true }, 0, 0)
		put({ n = "Frame", s = "Block", y = floor + TOP / 2, w = 0.5, h = TOP, d = 0.5, c = "#37474f", m = "Metal" }, -DOOR / 2, 0)
		put({ n = "Frame", s = "Block", y = floor + TOP / 2, w = 0.5, h = TOP, d = 0.5, c = "#37474f", m = "Metal" }, DOOR / 2, 0)
		put({ n = "ShopSign", s = "Block", y = floor + TOP + 2.2, w = math.min(u.w - 8, 26), h = 2.8, d = 0.4, c = info.awning, text = info.label }, 0, -0.6)
		put({ n = "Awning", s = "Block", y = floor + TOP - 0.2, w = math.min(u.w - 6, 16), h = 0.5, d = 4.5, c = info.awning, m = "Fabric" }, 0, -2.4)
		put({ n = "Mat", s = "Block", y = floor + 0.05, w = DOOR - 1, h = 0.1, d = 2.4, c = "#4e342e", m = "Fabric" }, 0, -1.4)
	end
end

-- A lot's shops in world space, for client/Interiors: the lot's middle (x, z), its frame's turn
-- yaw (u = its frame's x), the shops' floor y. Each: { x, y, z, yaw, w, kind, seed }.
function Storefront.world(l: Lot, x: number, z: number, yaw: number, y: number): { { [string]: any } }
	local out = {}
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, u in Storefront.units(l) do
		local fu, fv = u.front[1], u.front[2]
		table.insert(out, { x = x + fu * c + fv * s, y = y, z = z - fu * s + fv * c, yaw = yaw + u.theta, w = u.w, kind = u.kind, seed = u.seed })
	end
	return out
end

return Storefront
