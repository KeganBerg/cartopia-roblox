--!strict
-- Decorating a crew's headquarters (shared/CrewHQ): what can go in, which floors there are, where things
-- fit, and the pieces to draw. All the furniture of the players' homes (shared/Homes) and the crew's own
-- (shared/CrewFurniture), on the same half-stud grid with the same rules of what fits.
--
-- Saved in the headquarters: items = { [id] = how many the crew owns }, decor = a list of
-- { i = id, f = floor, x, z (the warehouse's own: x across, z in from the door), r = quarter turns,
-- c = paint }. Plain arithmetic, the same on the server (which checks it) and every screen.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Homes = shared("Homes")
local HomeRooms = shared("HomeRooms")
local HomeFurniture = shared("HomeFurniture")
local CrewFurniture = shared("CrewFurniture")
local CrewRow = shared("CrewRow")

local CrewDecor = {}

export type Placed = { i: string, f: number, x: number, z: number, r: number, c: number }

-- ---- What there is ----------------------------------------------------------------------------------

CrewDecor.CATS = { { id = "crew", name = "CREW", icon = "🏁" } }
for _, c in Homes.CATS do
	table.insert(CrewDecor.CATS, c)
end

CrewDecor.ITEMS = table.clone(CrewFurniture.ITEMS) :: { any }
-- (What a player earns for their own home stays there.)
for _, it in Homes.ITEMS do
	if not it.earn and not it.wall then
		table.insert(CrewDecor.ITEMS, it)
	end
end
local BY_ID: { [string]: any } = {}
for _, it in CrewDecor.ITEMS do
	BY_ID[it.id] = it
end
function CrewDecor.item(id: any): any?
	return if type(id) == "string" then BY_ID[id] else nil
end

-- What selling one gives the crew's fund: half, as at home. Nothing for a gem piece: it was a present.
function CrewDecor.sellValue(id: string): number
	local it = BY_ID[id]
	return if it then math.floor((it.coins or 0) * Homes.SELL_BACK) else 0
end

-- ---- The floors -------------------------------------------------------------------------------------

-- y: the floor's height (shared/CrewRow's), level: what opens it.
CrewDecor.FLOORS = {
	{ id = 1, name = "GARAGE", level = 1, y = CrewRow.G },
	{ id = 2, name = "LOUNGE", level = 3, y = CrewRow.LOFT.y },
	{ id = 3, name = "ROOFTOP", level = 4, y = CrewRow.EAVE + 1 },
}
local TALL = 8 -- what's under this much headroom over a floor is in the way there
local X = CrewRow.W / 2 - CrewRow.T

-- Everything built in on a floor at a level, as rectangles on it.
local function blockedOn(floor: any, level: number): { any }
	local out: { any } = {}
	local u = { n = 1, a = 0, l = 0, turn = 0, brick = "#8a3f2d", trim = "#d3c3b4" }
	local function add(x0: number, x1: number, z0: number, z1: number)
		table.insert(out, { x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
	end
	for _, p in CrewRow.inside(u, { name = "", tag = "", emblem = "", color = "#808080", level = level }) do
		-- (Small bits stand on bigger ones that are here too.)
		if p.tier == "fine" or p.fire then
			continue
		end
		local pw, ph = p.w, p.h
		if p.s == "Cylinder" and p.rz and not p.rx then
			pw, ph = p.h, p.w -- (a pole, standing up)
		end
		local y0, y1 = p.y - ph / 2, p.y + ph / 2
		if p.rx or (p.rz and p.s ~= "Cylinder") then
			-- (Leaning: its longest side either way.)
			local long = math.max(p.w, p.h, p.d) / 2
			if p.n == "Ramp" or p.n == "Stringer" or p.n == "Rail" or p.n == "RailGuard" then
				continue -- (the stairs are blocked whole, below)
			end
			y0, y1 = p.y - long, p.y + long
		end
		if p.n == "Tread" or p.n == "RailPost" or p.n == "DeckPlank" or p.n == "DeckBase" or p.n == "DanceTile" or y1 < floor.y + 0.4 or y0 > floor.y + TALL then
			continue
		end
		local c, s = math.abs(math.cos(p.ry or 0)), math.abs(math.sin(p.ry or 0))
		local hx, hz = (pw * c + p.d * s) / 2, (pw * s + p.d * c) / 2
		if p.u + hx > -X and p.u - hx < X and hx * hz > 0.02 then
			add(p.u - hx, p.u + hx, p.v - hz, p.v + hz)
		end
	end
	local S, RS = CrewRow.STAIRS, CrewRow.ROOF_STAIRS
	if floor.id == 1 then
		-- The way in and the aisle the cars drive down, and every space for a show car.
		add(CrewRow.DOOR.x0, CrewRow.DOOR.x1, -2, 20)
		-- (Room to stand on the emblem for the crew photo, and to get to its camera.)
		local P = CrewRow.PHOTO
		add(P.x - P.r, P.x + P.r, P.z - P.r, P.z + P.r)
		add(P.cam.x - 2.5, P.cam.x + 2.5, P.cam.z - 2.5, P.cam.z + 2.5)
		local Rules = shared("CrewHQ")
		for n = 1, Rules.LEVELS[level].cars do
			local p = CrewRow.space(n)
			add(p.x - CrewRow.SPACE.d / 2 - 0.5, p.x + CrewRow.SPACE.d / 2 + 0.5, p.z - CrewRow.SPACE.w / 2, p.z + CrewRow.SPACE.w / 2)
		end
		if level >= 2 then
			add(CrewRow.LIFT.x - 10, CrewRow.LIFT.x + 10, CrewRow.LIFT.z - 12, CrewRow.LIFT.z + 12)
		end
		if level >= 3 then
			add(S.x - S.w / 2 - 0.5, S.x + S.w / 2 + 0.5, S.z0 - 5, S.z1 + 1)
			-- (In front of the trophy cases.)
			add(-24, 24, CrewRow.D - 12, CrewRow.D)
		end
	elseif floor.id == 2 then
		add(S.x - S.w / 2, S.x + S.w / 2, S.z1 - 1, S.z1 + 4)
		if level >= 4 then
			add(RS.x0, RS.x1 + 4, RS.z0 - 0.5, RS.z1 + 0.5)
		end
	else
		add(RS.x1, RS.x1 + 5, RS.z0 - 1, RS.z1 + 1)
	end
	return out
end

-- A floor's plan at a level, as shared/Homes.fits takes it; nil when that floor isn't open. x0, z0 is
-- added to a place in the plan to get the warehouse's own. Worked out once.
local plans: { [string]: any } = {}
function CrewDecor.plan(id: number, level: number): any?
	local floor = CrewDecor.FLOORS[id]
	if not floor or level < floor.level then
		return nil
	end
	local key = `{id}:{level}`
	local plan = plans[key]
	if not plan then
		-- (The roof's rooms: its timber deck. The lounge: from its railing to the back wall.)
		local z0, z1, w = 2, CrewRow.reach(level) - 1, 2 * X
		if id == 2 then
			z0, z1 = CrewRow.LOFT.z + 1, CrewRow.D - CrewRow.T
		elseif id == 3 then
			z0, z1, w = 8, 62, 76
		end
		z0, z1 = math.ceil(z0 * 2) / 2, math.floor(z1 * 2) / 2
		local blocked = blockedOn(floor, level)
		for _, b in blocked do
			b.z0 -= z0
			b.z1 -= z0
		end
		plan = { w = w, d = z1 - z0, blocked = blocked, z0 = z0, y = floor.y, items = BY_ID }
		plans[key] = plan
	end
	return plan
end

-- What stands on one floor, in its plan's own frame. skip: an index in decor to leave out.
function CrewDecor.onFloor(decor: { Placed }, id: number, z0: number, skip: number?): { any }
	local out = {}
	for k, p in decor do
		if p.f == id and k ~= skip then
			table.insert(out, { i = p.i, x = p.x, z = p.z - z0, r = p.r, c = p.c })
		end
	end
	return out
end

-- Whether a piece fits at (x, z) of the warehouse on a floor; or false and why not.
function CrewDecor.fits(decor: { Placed }, level: number, id: string, floor: number, x: number, z: number, r: number, skip: number?): (boolean, string?)
	local it, plan = BY_ID[id], CrewDecor.plan(floor, level)
	if not it or not plan then
		return false, "Doesn't fit here"
	end
	return Homes.fits(plan, CrewDecor.onFloor(decor, floor, plan.z0, skip), it, x, z - plan.z0, r)
end

-- ---- A headquarters' furniture --------------------------------------------------------------------

function CrewDecor.placed(hq: any, id: string): number
	local n = 0
	for _, p in hq.decor do
		if p.i == id then
			n += 1
		end
	end
	return n
end
-- How many of a piece are in the crew's storage.
function CrewDecor.spare(hq: any, id: string): number
	return math.max(0, (hq.items[id] or 0) - CrewDecor.placed(hq, id))
end

-- Keeps what still fits (a new level builds rooms where things stood); the rest goes to storage.
function CrewDecor.settle(hq: any)
	local kept: { Placed } = {}
	for _, p in hq.decor do
		if CrewDecor.fits(kept, hq.level, p.i, p.f, p.x, p.z, p.r) then
			table.insert(kept, p)
		end
	end
	hq.decor = kept
end

local function num(v: any): number?
	return if type(v) == "number" and v == v and math.abs(v) < 1000 then v else nil
end
local function paint(v: any): number
	return math.clamp(math.floor(num(v) or 1), 1, #Homes.PAINT)
end

-- One change to a headquarters' furniture. op: "place" { i, f, x, z, r, c } (from storage, or bought with
-- the crew's fund), "move" { k, i, f, x, z, r }, "paint" { k, i, c }, "store" { k, i }, "sell" { k, i }.
-- k is its place in the list and i its id, so a list someone else has just changed isn't muddled.
-- Returns true, or false and why not. cap: how many pieces may stand there.
function CrewDecor.change(hq: any, op: string, a: any, cap: number): (boolean, string?)
	if type(a) ~= "table" then
		return false, "try again"
	end
	if op == "place" or op == "move" then
		local f, x, z, r = num(a.f), num(a.x), num(a.z), num(a.r)
		local it = CrewDecor.item(a.i)
		if not it or not f or not x or not z or not r then
			return false, "try again"
		end
		f, r = math.floor(f), math.floor(r) % 4
		local k: number? = nil
		if op == "move" then
			k = num(a.k)
			if not k or not hq.decor[k] or hq.decor[k].i ~= a.i then
				return false, "try again"
			end
		elseif #hq.decor >= cap then
			return false, "hq full up"
		end
		local ok, why = CrewDecor.fits(hq.decor, hq.level, it.id, f, x, z, r, k)
		if not ok then
			return false, why
		end
		if k then
			local p = hq.decor[k]
			p.f, p.x, p.z, p.r = f, x, z, r
			return true, nil
		end
		if CrewDecor.spare(hq, it.id) < 1 then
			if it.gems then
				return false, "hq gift"
			elseif hq.fund < it.coins then
				return false, "hq broke"
			end
			hq.fund -= it.coins
			hq.items[it.id] = (hq.items[it.id] or 0) + 1
		end
		table.insert(hq.decor, { i = it.id, f = f, x = x, z = z, r = r, c = paint(a.c) })
		return true, nil
	end
	local k = num(a.k)
	local p = k and hq.decor[k]
	if not p or p.i ~= a.i then
		return false, "try again"
	end
	if op == "paint" then
		p.c = paint(a.c)
	elseif op == "store" then
		table.remove(hq.decor, k :: number)
	elseif op == "sell" then
		local back = CrewDecor.sellValue(p.i)
		if back <= 0 then
			return false, "hq present"
		end
		table.remove(hq.decor, k :: number)
		hq.items[p.i] = math.max(0, (hq.items[p.i] or 1) - 1)
		if hq.items[p.i] == 0 then
			hq.items[p.i] = nil
		end
		hq.fund += back
	else
		return false, "try again"
	end
	return true, nil
end

-- ---- Drawing ----------------------------------------------------------------------------------------

-- A piece into a kit, in paint c (a colour).
function CrewDecor.sketch(k: any, it: any, c: string?, look: any)
	if CrewFurniture.has(it.id) then
		CrewFurniture.draw(k, it, c, look)
	else
		HomeFurniture.draw(k, it, c)
	end
end

-- One piece into a list, in the frame (a, l, turn) it stands in. look: { name, emblem, color }.
function CrewDecor.draw(out: { any }, id: string, a: number, y: number, l: number, turn: number, c: number?, look: any)
	local it = BY_ID[id]
	if not it then
		return
	end
	local from = #out + 1
	local k = HomeRooms.kit(out, a, l, turn, 1)
	CrewDecor.sketch(k, it, if it.tint then Homes.PAINT[c or 11] else nil, look)
	for i = from, #out do
		out[i].y += y
	end
end

-- Every piece standing in warehouse u (its index as `item`, for picking one). floors: { [floor] = true },
-- or nil for all of them.
function CrewDecor.pieces(u: any, look: any, floors: { [number]: boolean }?): { any }
	local out = {}
	for n, p in look.decor or {} do
		local floor = CrewDecor.FLOORS[p.f]
		if floor and (not floors or floors[p.f]) then
			local a, l = CrewRow.toBlock(u, p.x, p.z)
			local from = #out + 1
			CrewDecor.draw(out, p.i, a, floor.y, l, u.turn + p.r * math.pi / 2, p.c, look)
			for i = from, #out do
				out[i].item = n
			end
		end
	end
	return out
end

return CrewDecor
