--!strict
-- The shapes that set Velora's towers apart from each other when you look up at them from the street
-- (Kegan, 2027-01-02: "it should look different from this angle"): each tall one wears one of four
-- looks over its windows, big enough to read from blocks away and drawn from anywhere.
--   ribs    stone or steel piers up the whole height, rising past the roof, tallest in the middle
--   braces  corner columns and big steel crosses over the glass
--   shafts  a broad solid slab up the middle of two sides, standing over the roof
--   belts   bands right round it every few floors, and corner columns
-- Everything stands on the lines between windows or on the bands between floors, never across a
-- window (a brace's slant aside). client/Horizon builds them. Plain arithmetic, so tests can count it.

local function shared(name: string): any
	if script then
		return (require :: any)((script :: any).Parent:WaitForChild(name))
	end
	return (require :: any)("./" .. name)
end
local Facades = shared("Facades")

local TowerLooks = {}

-- Only on lots this tall, and on masses at least this big across and up.
TowerLooks.FROM = 200
local WIDE, TALL = 44, 56

local PROUD = Facades.PROUD
local PALE, SLATE = "#d3dadf", "#39434b"

-- What each style of building may wear.
local BY_STYLE: { [string]: { string } } = {
	glass = { "braces", "belts", "ribs" },
	silver = { "shafts", "ribs" },
	teal = { "belts", "shafts" },
	fins = { "ribs" },
	deco = { "ribs" },
	bronze = { "ribs", "belts" },
	ribbon = { "shafts" },
	office = { "shafts" },
	classic = { "ribs" },
}

-- A tower's look (by its lot's seed and its style's name), or none.
function TowerLooks.of(seed: number, style: string): string?
	local list = BY_STYLE[style]
	return list and list[1 + math.floor(Facades.hash(seed, 83) * #list)]
end

-- One piece on a side: face 1..4 (front, back, left, right, as client/Facades numbers them); x along
-- the side from its middle, y up from the mass's foot, z out of its wall, all to the piece's middle;
-- rz its slant. over: it stands over the roof.
export type Piece = { face: number, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, rz: number?, over: boolean? }

-- The pieces over one mass, w by d and h tall. top: nothing stands on it. homes: there are homes or a
-- lift's rooms in it: nothing wide in front of their windows. low: fewer.
function TowerLooks.pieces(look: string, w: number, d: number, h: number, style: any, hex: string, top: boolean, homes: boolean, low: boolean?): { Piece }
	local out: { Piece } = {}
	if math.min(w, d) < WIDE or h < TALL then
		return out
	end
	local stone = style.crown == "cornice"
	local nV, cv = Facades.fit(h)
	local main = if stone then hex elseif style.name == "bronze" then "#b98d55" elseif style.name == "silver" then SLATE else PALE
	local mat = if stone then style.wall else "Metal"
	if (look == "shafts" or look == "braces") and homes then
		look = "ribs"
	end
	-- (A piece carries on over the roof as one part, unless the roof is somewhere a lift goes: there what's
	-- over it is a part of its own, which client/Lifts can clear.)
	local one = not homes
	local function add(face: number, x: number, y0: number, y1: number, z1: number, pw: number, c: string, m: string, over: boolean?)
		table.insert(out, { face = face, x = x, y = (y0 + y1) / 2, z = (z1 - 0.3) / 2, w = pw, h = y1 - y0, d = z1 + 0.3, c = c, m = m, over = over })
	end
	-- A rib on the line after window i, and over the roof if it's the top.
	local function rib(face: number, across: number, n: number, i: number, rise: number)
		local x = -across / 2 + i * across / n
		local rw = math.max(2, (style.l + 1 - style.r) * across / n * 0.55)
		local up = top and rise > 0
		add(face, x, 0, if up and one then h + rise else h, PROUD + 2.6, rw, main, mat)
		if up and not one then
			add(face, x, h, h + rise, PROUD + 2.6, rw, main, mat, true)
		end
	end
	-- Lines every `every` windows, the same either side of the middle.
	local function ribs(face: number, across: number, every: number, tall: number)
		local n = Facades.fit(across)
		local half = if n % 2 == 0 then 0 else 0.5
		local k = half
		while k < n / 2 - 0.9 do
			local rise = tall * (1 - 0.75 * (k / (n / 2)) ^ 1.5)
			-- (Phones: over the roof the middle ones alone.)
			if low and k >= 1 then
				rise = 0
			end
			rib(face, across, n, n / 2 + k, rise)
			if k > 0 then
				rib(face, across, n, n / 2 - k, rise)
			end
			k += every
		end
	end
	-- Columns round the four corners (on the two long sides' pieces alone).
	local function corners(c: string, m: string, rise: number)
		for face = 1, 2 do
			for _, e in { -1, 1 } do
				local s = PROUD + 2.2
				local function post(y0: number, y1: number, over: boolean?)
					table.insert(out, { face = face, x = e * (w / 2 + s / 2 - 0.2), y = (y0 + y1) / 2, z = s / 2 - 0.2, w = s + 0.4, h = y1 - y0, d = s + 0.4, c = c, m = m, over = over })
				end
				local up = top and rise > 0 and not low
				post(0, if up and one then h + rise else h)
				if up and not one then
					post(h, h + rise, true)
				end
			end
		end
	end
	-- A band right round between floor j - 1 and floor j (four pieces, mitred by the corner columns).
	local function band(j: number, c: string, m: string, tall: number, z1: number)
		local y = j * cv + (style.b - (1 - style.t)) * cv / 2
		for face = 1, 4 do
			local across = if face <= 2 then w else d
			add(face, 0, y - tall / 2, y + tall / 2, z1, across + 0.4, c, m)
		end
	end
	local gap = (style.b + 1 - style.t) * cv -- (wall between one floor's windows and the next's)

	if look == "ribs" then
		for face = 1, 4 do
			local across = if face <= 2 then w else d
			ribs(face, across, if low then 4 else 2, if stone then 20 else 15)
		end
		corners(main, mat, if stone then 5 else 3)
	elseif look == "braces" then
		corners(PALE, "Metal", 6)
		for face = 1, 4 do
			local across = if face <= 2 then w else d
			local n = math.max(1, math.floor(h / (across * 1.15) + 0.5))
			local tall = h / n
			for k = 0, n - 1 do
				local long, turn = math.sqrt(across * across + tall * tall), math.atan2(tall, across)
				for _, e in { -1, 1 } do
					-- (One a little further out than the other, or they'd flicker where they cross.)
					table.insert(out, { face = face, x = 0, y = (k + 0.5) * tall, z = PROUD + 1 + e * 0.12, w = long, h = 4.2, d = 1.8, c = PALE, m = "Metal", rz = e * turn })
				end
			end
			for k = 1, n do
				local j = math.floor(k * nV / n + 0.5)
				if j < nV then
					add(face, 0, j * cv - 1.6, j * cv + 1.6, PROUD + 1.7, across + 0.4, PALE, "Metal")
				end
			end
		end
	elseif look == "shafts" then
		local long = if w >= d then 1 else 3
		for face = 1, 4 do
			local across = if face <= 2 then w else d
			local n, cu = Facades.fit(across)
			if face == long or face == long + 1 then
				local wide = if n % 2 == 0 then 2 else 3
				local pw = wide * cu
				local c, m = if style.wall == "Metal" then SLATE else hex, if style.wall == "Metal" then "Metal" else style.wall
				local up = top and one
				add(face, 0, 0, if up then h + 24 else h, PROUD + 5, pw, c, m)
				if top and not one then
					add(face, 0, h, h + 24, PROUD + 5, pw, c, m, true)
				end
				for _, e in { -1, 0, 1 } do
					add(face, e * (pw / 2 - 1.2), 0, if up then h + 27 else h, PROUD + 6, 1.4, PALE, "Metal")
					if top and not one then
						add(face, e * (pw / 2 - 1.2), h, h + 27, PROUD + 6, 1.4, PALE, "Metal", true)
					end
				end
			elseif not low then
				ribs(face, across, 3, 10)
			end
		end
	elseif look == "belts" then
		local c = if style.name == "bronze" then "#b98d55" else PALE
		corners(c, "Metal", 8)
		local every = math.clamp(math.floor(nV / 4), 5, 9)
		local tall = math.min(gap * 0.8, 3.4)
		for j = every, nV - 2, every do
			band(j, c, "Metal", tall, PROUD + 2)
			band(j - 1, c, "Metal", tall, PROUD + 2)
			if not low then
				band(j + 1, c, "Metal", tall * 0.5, PROUD + 1.2)
			end
		end
	end
	return out
end

return TowerLooks
