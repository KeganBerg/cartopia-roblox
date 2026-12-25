--!strict
-- Auto Row: the businesses for cars (shared/Business "row" kinds), on the front suburb street just
-- past the roadside stop's motel, on its outer side, fronts to the street (Kegan's plan,
-- 2026-12-25). The roadside stop's own rows were full (shops from the exits to the suburb street),
-- so the row takes the houses' place along the street's next stretch: shared/MetroEdge leaves
-- out any house in a lot here, and paves each lot.
--
-- Lots in the city's frame (u along the street, v toward the city): `u` the lot's middle, `along`
-- half its length on the street, `deep` half its depth. The lot's front (local +z) faces the
-- street (+v); its back stops short of the suburbs' invisible wall.
--
--   AutoRow.lots()            the lots open so far, by business id
--   AutoRow.frame(id)         world (x, y, z, yaw) of a lot's middle on the ground, +z to the street
--   AutoRow.at(u, v, pad)     the lot (u, v) is in (pad studs round it), or nil
--
-- Plain arithmetic, so the server, the tests and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")

local AutoRow = {}

AutoRow.STREET = 150 -- the suburb street's middle, out from the city's ground (MetroEdge.STREET)
AutoRow.SET_BACK = 21 -- a lot's front, out from the street's middle (past its 16-stud sidewalk)
-- (The suburbs' level: MetroEdge.Y, kept here so MetroEdge can require this module.)
AutoRow.Y = Metro.Y - 0.5

export type Lot = { id: string, u: number, along: number, deep: number }

-- The car wash: client/Centres/CarSpa's express tunnel and vacuum bays on a 2 x 2 lot (80 x 40).
-- The tuning garage (client/BizGarage) the next lot along, the same size, and the dealership
-- (client/BizDealer) the one after.
local LOTS: { Lot } = {
	{ id = "wash", u = 296, along = 40, deep = 20 },
	{ id = "garage", u = 384, along = 40, deep = 20 },
	{ id = "dealer", u = 472, along = 40, deep = 20 },
}
AutoRow.WASH_SX, AutoRow.WASH_SZ = 2, 2 -- CarSpa's sx, sz for the wash lot

function AutoRow.lots(): { Lot }
	return LOTS
end

function AutoRow.lot(id: string): Lot?
	for _, l in LOTS do
		if l.id == id then
			return l
		end
	end
	return nil
end

-- The lot's middle in the city's frame.
function AutoRow.middle(l: Lot): (number, number)
	-- (The front street runs along u under the city's front edge: out from the city is -v.)
	return l.u, Metro.V0 - Metro.EDGE - AutoRow.STREET - AutoRow.SET_BACK - l.deep
end

function AutoRow.frame(id: string): (number?, number, number, number)
	local l = AutoRow.lot(id)
	if not l then
		return nil, 0, 0, 0
	end
	local u, v = AutoRow.middle(l)
	local x, z = Metro.toWorld(u, v)
	-- Its front (+z) toward the street and the city (+v).
	local fx, fz = Metro.toWorld(0, 1)
	return x, AutoRow.Y, z, math.atan2(fx, fz)
end

function AutoRow.at(u: number, v: number, pad: number?): Lot?
	local p = pad or 0
	for _, l in LOTS do
		local mu, mv = AutoRow.middle(l)
		if math.abs(u - mu) <= l.along + p and math.abs(v - mv) <= l.deep + p then
			return l
		end
	end
	return nil
end

return AutoRow
