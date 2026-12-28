--!strict
-- The way round the outside of a car, as if it were a block of houses: straight along its sides and ends,
-- with a round bend at each corner (the Night Parade aura's little cars, client/Auras).

local RoundCar = {}

RoundCar.GAP = 3 -- studs from the car's side to the way round it
RoundCar.TURN = 5.5 -- how wide each bend is

-- u goes once round from 0 to 1 at an even speed, starting beside the car (+X, then +Z). x, z: half the
-- block, middle to edge, GAP included.
function RoundCar.at(x: number, z: number, u: number): (number, number)
	local turn = math.min(RoundCar.TURN, x, z)
	local sx, sz, bend = x - turn, z - turn, turn * math.pi / 2
	local quarter = sz + bend + sx
	local q = (u % 1) * 4
	local side = math.floor(q)
	local along = (q - side) * quarter
	-- (Every other quarter is the same corner the other way round.)
	if side % 2 == 1 then
		along = quarter - along
	end
	local px, pz
	if along < sz then
		px, pz = x, along
	elseif along < sz + bend then
		local a = (along - sz) / turn
		px, pz = sx + math.cos(a) * turn, sz + math.sin(a) * turn
	else
		px, pz = quarter - along, z
	end
	return if side == 1 or side == 2 then -px else px, if side >= 2 then -pz else pz
end

return RoundCar
