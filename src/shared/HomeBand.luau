--!strict
-- Which tall towers are home towers (players' flats, shared/Homes), and which of their storeys are
-- homes. Plain arithmetic with no other modules, so shared/Floors can ask it while planning a
-- tower's storeys and shared/HomeTowers can lay out the flats on the same storeys.
--
-- A home tower is a lobby tower (shared/Metro.lobbies, shared/Downtown.lobbies) whose top mass is
-- deep enough for two rows of flats with corridors and the lift hall between them, wide enough for
-- a penthouse, and at least MIN storeys tall. Every storey of that top mass is homes: the first two
-- over the podium are Shop Lofts, the top one is the Sky Penthouse (or on the tallest the Sky
-- Villa or Crown Suite: HomeBand.top) and the rest are City Apartments. (Storeys in the podium under it stay ordinary tower floors.)

local HomeBand = {}

HomeBand.STOREY = 14 -- shared/Floors.STOREY: floor to floor
HomeBand.MIN_DEEP = 110 -- the top mass both ways at least (two rows of City Apartments, corridors and the lift hall)
HomeBand.MIN_WIDE = 80 -- the top mass along a (a penthouse's plan and its glass)
HomeBand.MIN = 6 -- storeys of homes at least
HomeBand.LOFTS = 2 -- the first storeys over the podium are lofts
HomeBand.MOST = 60 -- shared/Floors.MOST: only a tower's top storeys are listed in its lift

export type Band = { first: number, last: number, top: string }

-- The top storey's home, by how tall the tower is (its home storeys) and how deep its top mass is
-- (the pool and the car showroom need the room in front of the media wall): the Crown Suite on the
-- very tallest, the Sky Villa on the tall ones, the Sky Penthouse on the rest.
HomeBand.CROWN, HomeBand.VILLA = 16, 9 -- home storeys at least
HomeBand.TOP_DEEP = 110 -- the top mass's shorter side at least (villa, crown)

-- The tower's home storeys (shared/Floors' numbering: storey k's floor at base + (k - 1) * STOREY),
-- or nil when it isn't a home tower. tower: { base, top, segs { y0, y1, x, z, w, d } } (world y).
function HomeBand.of(tower: { [string]: any }): Band?
	local segs = tower.segs
	if type(segs) ~= "table" or #segs == 0 then
		return nil
	end
	local s = segs[#segs]
	if math.min(s[5], s[6]) < HomeBand.MIN_DEEP or s[5] < HomeBand.MIN_WIDE then
		return nil
	end
	local S = HomeBand.STOREY
	-- The tower's storeys as shared/Floors counts them, and the first whose floor is up in the top mass.
	local n = math.floor((tower.top - tower.base - 2) / S)
	local first = math.max(2, math.ceil((s[1] - tower.base - 0.5) / S - 1e-6) + 1, n - HomeBand.MOST + 1)
	if n - first + 1 < HomeBand.MIN then
		return nil
	end
	local storeys = n - first + 1
	local deep = math.min(s[5], s[6]) >= HomeBand.TOP_DEEP
	local top = if deep and storeys >= HomeBand.CROWN then "crown" elseif deep and storeys >= HomeBand.VILLA then "villa" else "penthouse"
	return { first = first, last = n, top = top }
end

-- The tier of storey k in a band: "loft", "apartment", or the top's ("penthouse", "villa", "crown").
function HomeBand.tier(band: Band, k: number): string?
	if k < band.first or k > band.last then
		return nil
	end
	if k == band.last then
		return band.top or "penthouse"
	elseif k < band.first + HomeBand.LOFTS then
		return "loft"
	end
	return "apartment"
end

return HomeBand
