--!strict
-- Which pieces a simple pine keeps (client/TownTrees "lite": pines seen from far off): all its snow,
-- and only as many of its overlapping green tiers as it takes to be green from the bottom boughs to
-- the tip with no gap, plus its trunk if asked. Plain arithmetic, so the tests can use it.

local PineTiers = {}

-- A piece: its middle's height over the foot, its height, its width, whether it's snow.
export type Piece = { y: number, h: number, w: number, snow: boolean }

-- A trunk's pieces are this much narrower than the widest boughs.
local TRUNK = 0.3
local LAP = 0.4 -- studs two tiers overlap by, at least

function PineTiers.keep(list: { Piece }, trunk: boolean?): { [number]: boolean }
	local keep: { [number]: boolean } = {}
	local widest = 0
	for _, p in list do
		widest = math.max(widest, p.w)
	end
	local tiers: { number } = {}
	for i, p in list do
		if p.snow then
			keep[i] = true
		elseif p.w < widest * TRUNK then
			-- (The trunk itself, not the roots at its foot.)
			keep[i] = trunk == true and p.h > p.w or nil :: any
		else
			table.insert(tiers, i)
		end
	end
	-- From the lowest tier up: of those that start below this one's top, the one that reaches highest.
	local at: number? = nil
	for _, i in tiers do
		local low = if at then list[at].y - list[at].h / 2 else math.huge
		if list[i].y - list[i].h / 2 < low then
			at = i
		end
	end
	while at do
		keep[at] = true
		local top = list[at].y + list[at].h / 2
		local best: number? = nil
		local reach = top + 0.2
		for _, i in tiers do
			local p = list[i]
			if p.y - p.h / 2 <= top - LAP and p.y + p.h / 2 > reach then
				best, reach = i, p.y + p.h / 2
			end
		end
		at = best
	end
	return keep
end

return PineTiers
