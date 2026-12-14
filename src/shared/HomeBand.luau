--!strict
-- Which tall towers are home towers (players' flats, shared/Homes), and which of their storeys are
-- homes. Plain arithmetic with no other modules, so shared/Floors can ask it while planning a
-- tower's storeys and shared/HomeTowers can lay out the flats on the same storeys.
--
-- A home tower is a lobby tower (shared/Metro.lobbies, shared/Downtown.lobbies) whose top mass is
-- deep enough for two rows of flats with corridors and the lift hall between them, wide enough for
-- a penthouse, and at least MIN storeys tall. Every storey of that top mass is homes: the first two
-- over the podium are Shop Lofts, the top one is the Sky Penthouse and the rest are City
-- Apartments. (Storeys in the podium under it stay ordinary tower floors.)

local HomeBand = {}

HomeBand.STOREY = 14 -- shared/Floors.STOREY: floor to floor
HomeBand.MIN_DEEP = 96 -- the top mass along b (two rows of flats, corridors and the lift hall)
HomeBand.MIN_WIDE = 76 -- the top mass along a (a penthouse's plan and its glass)
HomeBand.MIN = 6 -- storeys of homes at least
HomeBand.LOFTS = 2 -- the first storeys over the podium are lofts
HomeBand.MOST = 60 -- shared/Floors.MOST: only a tower's top storeys are listed in its lift

export type Band = { first: number, last: number }

-- The tower's home storeys (shared/Floors' numbering: storey k's floor at base + (k - 1) * STOREY),
-- or nil when it isn't a home tower. tower: { base, top, segs { y0, y1, x, z, w, d } } (world y).
function HomeBand.of(tower: { [string]: any }): Band?
	local segs = tower.segs
	if type(segs) ~= "table" or #segs == 0 then
		return nil
	end
	local s = segs[#segs]
	if s[6] < HomeBand.MIN_DEEP or s[5] < HomeBand.MIN_WIDE then
		return nil
	end
	local S = HomeBand.STOREY
	-- The tower's storeys as shared/Floors counts them, and the first whose floor is up in the top mass.
	local n = math.floor((tower.top - tower.base - 2) / S)
	local first = math.max(1, math.ceil((s[1] - tower.base - 0.5) / S - 1e-6) + 1, n - HomeBand.MOST + 1)
	if n - first + 1 < HomeBand.MIN then
		return nil
	end
	return { first = first, last = n }
end

-- The tier of storey k in a band: "loft", "apartment" or "penthouse".
function HomeBand.tier(band: Band, k: number): string?
	if k < band.first or k > band.last then
		return nil
	end
	if k == band.last then
		return "penthouse"
	elseif k < band.first + HomeBand.LOFTS then
		return "loft"
	end
	return "apartment"
end

return HomeBand
