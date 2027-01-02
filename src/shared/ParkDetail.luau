--!strict
-- Fine detail on what players place in their parks: real leaves on the bushes, hedge and flower bed,
-- a proper flag that ripples, and the mouldings, fittings and snow the plain models leave out.
-- Part of shared/StreetDetail (its "decor:" kinds), whose kit draws them; everything here is in
-- the decoration's own frame, the ground at y = 0 and its front to +z.
--
-- HIDE names the plain model's pieces a list stands in for (by where their middles are): client/
-- TownDetail takes those off this screen while the list is up.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Nature = shared("Nature")

local ParkDetail = {}

local BUILD: { [string]: (any, boolean, number) -> () } = {}
local HIDE: { [string]: { { number } } } = {}
ParkDetail.BUILD, ParkDetail.HIDE = BUILD, HIDE

local STEEL, IRON, BRASS = "8f999f", "20262d", "c9a24a"

-- What its level adds under or into the plain model: steps below the fountain and the statue (one a
-- level, three at most), floors to the clock tower (four at most). Its list's third argument.
local GRADE: { [string]: number } = { ["decor:fountain"] = 3, ["decor:statue"] = 3, ["decor:clocktower"] = 4 }
function ParkDetail.grade(kind: string, level: number): number
	return math.clamp(level - 1, 0, GRADE[kind] or 0)
end

-- Levels also put plain round trees, balls for flowers and green blocks for hedges about these. For
-- each such piece (its middle, size and colour): leaves and petals instead. The middles of those
-- to take off the screen come second.
ParkDetail.GARDEN = { ["decor:pond"] = true, ["decor:fountain"] = true, ["decor:statue"] = true }
function ParkDetail.garden(K: any, boxes: { any }, winter: boolean, kind: string?): { { number } }
	local gone = {}
	for i, b in boxes do
		local even = math.abs(b.w - b.h) < 0.05 and math.abs(b.h - b.d) < b.h * 0.1
		if b.ball and even and b.h > 1.3 and b.h < 2 and b.y < 1 then
			table.insert(gone, { b.x, b.y, b.z })
			K.plant(function(out)
				Nature.flowers(out, "Garden", b.x, b.y - b.h / 2, b.z, b.h * 1.15, i * 7, "#" .. b.c, if string.sub(b.c, 1, 3) == "FFE" or string.sub(b.c, 1, 3) == "FFF" then "#e08a1e" else "#ffd23f")
			end, true)
		elseif even and b.h >= 3.9 and b.y > 7 and math.abs(b.x) + math.abs(b.z) > 4 then
			table.insert(gone, { b.x, b.y, b.z })
			K.plant(function(out)
				Nature.bush(out, "Garden", b.x, b.y - b.h * 0.5, b.z, b.h * 1.12, b.h * 1.05, i * 11, winter)
			end, true)
			-- (Its underside, seen from the ground.)
			local p = K.ball(b.x, b.y - b.h * 0.2, b.z, b.h * 0.78, if winter then "3f5c3c" else "3f7228", "SmoothPlastic")
			p.h, p.far = b.h * 0.55, true
		elseif kind == "decor:fountain" and b.c == "FFC107" and not b.ball and b.w > 15 and b.h < 0.6 and b.y < 4 then
			-- (The top level's square gold plate, whose corners stuck out from under the round basin.)
			table.insert(gone, { b.x, b.y, b.z })
			K.tube(b.x, b.y - 0.02, b.z, 0.2, 19.05, "d9ae45", "Metal")
		elseif b.c == "2E7D32" and not b.ball and math.abs(math.min(b.w, b.d) - 1.6) < 0.05 and math.max(b.w, b.d) > 6 then
			local long = math.max(b.w, b.d)
			-- (A dark heart instead of the bright block, which showed between the leaves.)
			table.insert(gone, { b.x, b.y, b.z })
			local heart = K.box(b.x, b.y - 0.15, b.z, if b.w > b.d then b.w - 0.3 else b.w * 0.7, b.h - 0.3, if b.w > b.d then b.d * 0.7 else b.d - 0.3, if winter then "27452a" else "24562a", "SmoothPlastic")
			heart.far = true
			local n = math.floor(long / 2.7 + 0.5)
			K.plant(function(out)
				for j = 1, n do
					local o = ((j - 0.5) / n - 0.5) * (long - 0.6)
					local list = {}
					Nature.bush(list, "Garden", b.x + (if b.w > b.d then o else 0), b.y - b.h / 2, b.z + (if b.w > b.d then 0 else o), 3.1, b.h + 0.45, i * 5 + j, winter)
					for _, p in list do
						if string.find(p.mesh, ":leaf") then
							p.c = if winter then "#3c7040" else "#3a8a3e"
							table.insert(out, p)
						end
					end
				end
			end, false)
			for j = 1, math.floor(long / 6 + 0.5) do
				local o = (j - 0.5) * 6 - long / 2 + (j % 2) * 0.8
				K.snow(b.x + (if b.w > b.d then o else 0), b.y + b.h / 2 + 0.2, b.z + (if b.w > b.d then 0 else o), if b.w > b.d then 4.6 else 1.7, if b.w > b.d then 1.7 else 4.6, 0.3)
			end
		end
	end
	return gone
end

-- ---- The flag ------------------------------------------------------------------------------------

-- The flag's cloth hangs in a wave that grows from the pole (x = 0) to the fly: how far it stands
-- out at x, and which way it faces there.
local LONG, TALL, MID = 6.6, 4.4, 24.9
function ParkDetail.ripple(x: number, t: number): (number, number)
	local k, grow = 0.95, 0.34
	local a = grow * math.min(1, x / 2.5)
	local slope = if x < 2.5 then grow / 2.5 else 0
	local s = k * x - t * 2.6
	return a * math.sin(s), -math.atan(a * k * math.cos(s) + slope * math.sin(s))
end

-- (Its picture of the lettering, under the crisp one: the two showed through each other from afar.)
HIDE["prop:sign"] = { { 0, 6.4, -0.195 } }
HIDE["decor:flagpole"] = { { 3.65, MID, 0 } }
BUILD["decor:flagpole"] = function(K)
	local from, n = 0.42, 13
	local step = LONG / n
	local function cloth(x: number, y: number, w: number, h: number, thick: number, c: string, m: string?)
		local p = K.box(from + x, y, 0, w, h, thick, c, m or "Fabric")
		local z, turn = ParkDetail.ripple(x, 0)
		p.z, p.ry, p.far, p.wave, p.from = z, turn, true, x, from
		return p
	end
	for i = 1, n do
		local x = (i - 0.5) * step
		cloth(x, MID, step * 1.12, TALL, 0.06, "1f7a3c")
		for _, s in { -1, 1 } do
			cloth(x, MID + s * 1.52, step * 1.12, 0.42, 0.09, "f4f6f8")
		end
	end
	-- The town's badge: three towers on a green field in a gold ring.
	local mid = LONG / 2
	for _, d in { { 2.1, 0.32, BRASS }, { 1.82, 0.36, "14592b" } } do
		local p = cloth(mid, MID, d[1] :: number, d[1] :: number, d[2] :: number, d[3] :: string)
		p.s = "CylZ"
	end
	for _, b in { { -0.42, 0.66 }, { 0, 1.12 }, { 0.42, 0.82 } } do
		cloth(mid + b[1], MID - 0.52 + b[2] / 2, 0.32, b[2], 0.41, "f4f6f8")
	end
	cloth(mid, MID - 0.58, 1.3, 0.12, 0.41, "f4f6f8")
	-- The canvas edge at the pole, clipped to the rope by two rings.
	cloth(0.06, MID, 0.24, TALL + 0.04, 0.12, "e4e6e4")
	for _, s in { -1, 1 } do
		K.disc(0.42, MID + s * 1.95, 0, 0.26, 0.08, BRASS)
	end
	-- The pole: a collar at each joint, the cleat its rope ties off on, and the foot bolted down.
	for _, y in { 2.2, 10.4, 19 } do
		K.tube(0, y, 0, if y < 3 then 0.9 else 0.34, if y < 3 then 1.3 else 0.96, STEEL)
	end
	K.box(0.42, 5.2, 0, 0.16, 0.3, 0.14, STEEL)
	K.box(0.52, 5.2, 0, 0.14, 1, 0.14, STEEL)
	for i = 0, 7 do
		local a = i * math.pi / 4
		K.tube(math.cos(a) * 1.5, 2.2, math.sin(a) * 1.5, 0.16, 0.26, "d7dde0")
	end
	-- (The step's joints.)
	for i = 0, 7 do
		local a = (i + 0.5) * math.pi / 4
		K.rod(math.cos(a) * 2.8, 1.415, math.sin(a) * 2.8, math.cos(a) * 3.7, 1.415, math.sin(a) * 3.7, 0.07, "9aa4a9", "Concrete")
	end
	K.snow(-1.7, 2.2, -1, 1.6, 1.3, 0.16)
	K.snow(-2.2, 1.4, -2.3, 2.1, 1.4, 0.2)
	K.snow(2.9, 1.4, -1.2, 1.1, 2.2, 0.16)
	K.snow(0, 29.15, 0, 0.8, 0.8, 0.12)
end

-- ---- Plants --------------------------------------------------------------------------------------

-- The nine plants of the flower bed, by row from the back: each one's petals.
local PETALS = {
	{ "e91e63", "ff7043", "ffeb3b" },
	{ "ab47bc", "ffffff", "ab47bc" },
	{ "ff7043", "e91e63", "ff7043" },
}
HIDE["decor:flowers"] = {
	{ 0, 4.2, 5.02 }, { 0, 2.65, 5.02 }, { -0.18, 3.2, 0.35 }, { 2.04, 2.91, -0.19 }, { 0, 2.87, 1.79 },
	{ 0.71, 2.05, 3.33 }, { 0.04, 2.2, 3.78 }, { 0.06, 2.92, -2.08 }, { 0.77, 2.2, -0.44 }, { 0.1, 2.35, 0.01 },
	{ -0.03, 3.4, -0.01 }, { -1.67, 2.91, -0.24 }, { 0.65, 2.05, -4.41 }, { -0.03, 2.2, -3.96 },
}
BUILD["decor:flowers"] = function(K)
	local soil = 1.9
	for r = 1, 3 do
		for c = 1, 3 do
			local x, z = (c - 2) * 3.9, (r - 2) * 3.6 - 0.5
			local salt = r * 31 + c * 17
			local petal = PETALS[r][c]
			K.plant(function(out)
				Nature.fern(out, "Bed", x, soil, z, 2, salt)
				for i = 0, 2 do
					local a = i * 2.1 + salt
					Nature.flowers(out, "Bed", x + math.cos(a) * 0.95, soil, z + math.sin(a) * 0.95, 2.35, salt + i, "#" .. petal, if petal == "ffeb3b" then "#e08a1e" else "#ffd23f")
				end
			end, true)
		end
	end
	-- Lavender along the front.
	K.plant(function(out)
		for i = 0, 7 do
			Nature.weed(out, "Bed", -4.9 + i * 1.4, soil, 4.75 + (i % 2) * 0.35, 2.7, i * 7 + 3, "#5f8f45", "#7e57c2")
		end
	end, true)
	-- The timber box: posts at the corners and along the sides, screwed through.
	for _, a in { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 }, { 0, 1 }, { 0, -1 } } do
		local x, z = a[1] * 6.3, a[2] * 6.95
		K.box(x, 0.95, z, 0.9, 1.9, 0.2, "5f4232", "Wood")
		for _, y in { 0.5, 1.45 } do
			K.disc(x, y, z + a[2] * 0.11, 0.16, 0.05, "c3c8cb")
		end
	end
	for _, s in { -1, 1 } do
		K.box(s * 6.95, 0.95, 0, 0.2, 1.9, 0.9, "5f4232", "Wood")
		K.drift(s * 6.4, 1.9, -1.5, 0.8, 7.5, 0.16)
	end
	K.drift(-1, 1.9, -6.4, 10.5, 0.8, 0.18)
	K.drift(3.2, 1.9, 6.4, 5, 0.7, 0.14)
end

HIDE["decor:hedge"] = { { 0, 6.85, 0 }, { 1.66, 3.6, 0 }, { 1.14, 6.04, -0.11 }, { -0.68, 3.59, 0 }, { -0.21, 3.9, -0.01 } }
BUILD["decor:hedge"] = function(K, winter)
	local p = K.box(0, 3, 0, 16.6, 4.1, 3.2, if winter then "466340" else "42752e", "SmoothPlastic")
	p.far = true
	K.plant(function(out)
		-- (Two tiers, the snow on the upper one.)
		for i = 0, 5 do
			for s = -1, 1, 2 do
				Nature.bush(out, "Hedge", (i - 2.5) * 2.95 + s * 0.3, 0.9, s * 1.35, 4, 3.5, i * 13 + s * 5 + 40, winter, true)
				Nature.bush(out, "Hedge", (i - 2.5) * 2.95 - s * 0.4, 3.3, s * 1.1, 4, 3.2, i * 17 + s * 7 + 90, winter)
			end
		end
	end, true)
	-- The kerb: its joints, and a little snow along it.
	for i = -3, 3 do
		for _, s in { -1, 1 } do
			K.box(i * 2.8, 0.42, s * 3.5, 0.08, 0.8, 0.04, "6f7477", "Concrete")
		end
	end
	K.drift(-3, 0.95, 3.15, 11, 0.5, 0.14)
	K.drift(3, 0.95, -3.15, 10, 0.5, 0.14)
end

HIDE["prop:planter"] = { { 0, 3.1, 0 }, { 0.067, 2.8, 0.02 }, { -0.015, 2.8, -0.031 }, { 0.762, 2.8, 0.219 }, { -0.167, 2.8, -0.354 }, { 0.09, 3.27, 0.085 }, { 0.221, 3.27, 0.007 } }
BUILD["prop:planter"] = function(K, winter)
	K.plant(function(out)
		Nature.bush(out, "Tub", 0, 2.2, 0, 1.75, 1.75, 5, winter)
		for i = -1, 1, 2 do
			Nature.bush(out, "Tub", i * 0.93, 2.2, 0.1, 1.15, 0.95, 9 + i, winter)
			Nature.flowers(out, "Tub", i * 1.05, 2.2, -0.34, 1, 20 + i, if i < 0 then "#ec407a" else "#ffeb3b", if i < 0 then "#ffd23f" else "#e08a1e")
			Nature.flowers(out, "Tub", i * 0.45, 2.2, -0.42, 0.9, 30 + i, if i < 0 then "#ffffff" else "#ec407a", "#ffd23f")
		end
	end, true)
end

-- ---- The pond ------------------------------------------------------------------------------------

local STONES = {
	{ 6.18, 25.02, 2.24 }, { 0.04, 21.88, 1.87 }, { -4.12, 16.38, 2.62 }, { -5.49, 9.62, 2.24 }, { -3.8, 2.94, 1.87 },
	{ 0.63, -2.35, 2.62 }, { 6.92, -5.19, 2.24 }, { 13.82, -5.02, 1.87 }, { 19.96, -1.88, 2.62 }, { 24.12, 3.62, 2.24 },
	{ 25.49, 10.38, 1.87 }, { 23.8, 17.06, 2.62 }, { 19.37, 22.35, 2.24 }, { 13.08, 25.19, 1.87 },
}
local REEDS = { { 20.5, 20.5 }, { 21.5, 19 }, { -3, 5 }, { -1, 1.5 }, { -2, 3 } }
local hide = { { 13, 3, -13 }, { -13, 3, 13 }, { 14, 3, 12 } }
for _, s in STONES do
	table.insert(hide, { s[1] - 10, 0.8, s[2] - 10 })
end
for _, r in REEDS do
	table.insert(hide, { r[1] - 10, 2.5, r[2] - 10 })
end
HIDE["decor:pond"] = hide
BUILD["decor:pond"] = function(K, winter)
	K.from(-10, -10)
	K.plant(function(out)
		for i, s in STONES do
			if s[1] > 11 and s[1] < 15 and s[2] > 20 then
				continue -- (under the jetty)
			end
			Nature.rock(out, s[1], 0.95, s[2], s[3] * 1.05, i * 11, { n = "Pond", stone = if i % 3 == 0 then "#7d8486" elseif i % 3 == 1 then "#8c9193" else "#85807a", cap = if winter then Nature.SNOW else Nature.MOSS, capM = if winter then "Snow" else "Grass", lod = "near" })
		end
		for i, b in { { 23, -3 }, { -3, 23 }, { 24, 22 } } do
			Nature.bush(out, "Pond", b[1], 0, b[2], 6, 4.9, i * 19, winter)
			Nature.bush(out, "Pond", b[1] + 1.5 - i, 0.2, b[2] - 2.2, 3.6, 2.7, i * 7, winter)
		end
	end, true)
	local blade, deep = if winter then "#a89a5e" else "#6f9a42", if winter then "#857744" else "#4b7a34"
	K.plant(function(out)
		for i, r in REEDS do
			Nature.tuft(out, "Reeds", r[1], 1, r[2], 3.2, i * 5, blade, deep)
		end
		-- Grass along the bank.
		for i = 0, 11 do
			local a = i * 0.5236 + 0.3
			if i == 2 then
				continue -- (where one steps onto the jetty)
			end
			Nature.tuft(out, "Bank", 10 + math.cos(a) * 17, 1.02, 10 + math.sin(a) * 17, 1.1 + (i % 3) * 0.25, i * 3 + 50, blade, deep)
		end
		if winter then
			for i = 0, 6 do
				local a = i * 0.9 + 0.75
				Nature.drift(out, "Bank", 10 + math.cos(a) * 16.9, 0.98, 10 + math.sin(a) * 16.9, 4.4, 0.4, -a + math.pi / 2, i * 9)
			end
		end
	end, false)
	-- Bulrushes among the reeds.
	for i, r in REEDS do
		local lean = (i % 2) * 0.5 - 0.25
		K.tube(r[1] + lean, 1, r[2] + 0.2, 3.6, 0.09, if winter then "9a8b55" else "6b8f3c", "SmoothPlastic")
		K.tube(r[1] + lean, 4, r[2] + 0.2, 0.85, 0.26, "5a3a22", "SmoothPlastic")
	end
	-- Water lilies on two of the pads.
	for _, l in { { 7.8, 17.8 }, { 17.2, 4.2 } } do
		for i = 0, 5 do
			local a = i * math.pi / 3
			local p = K.ball(l[1] + math.cos(a) * 0.26, 1.98, l[2] + math.sin(a) * 0.26, 0.5, "f3a6c8", "SmoothPlastic")
			p.h, p.w, p.d = 0.2, 0.5, 0.26
			p.ry = -a
		end
		K.ball(l[1], 2.06, l[2], 0.26, "ffd23f", "SmoothPlastic")
	end
	-- The jetty: beams across under its planks, screws, and two posts with a rope between.
	for _, z in { 20.2, 24.6 } do
		K.box(13, 1.2, z, 3.9, 0.3, 0.4, "5f4232", "Wood")
		for _, x in { 11.8, 13, 14.2 } do
			K.tube(x - 0.28, 2.08, z, 0.04, 0.13, "c3c8cb")
			K.tube(x + 0.28, 2.08, z, 0.04, 0.13, "c3c8cb")
		end
	end
	for _, x in { 11.05, 14.95 } do
		for _, z in { 20, 25 } do
			K.tube(x, 0.4, z, 3.5, 0.42, "6b4a36", "Wood")
			K.tube(x, 3.3, z, 0.2, 0.5, "d9cdb0", "Fabric")
			K.snow(x, 3.9, z, 0.46, 0.46, 0.12)
		end
		K.rod(x, 3.35, 20, x, 2.95, 22.5, 0.13, "d9cdb0", "Fabric")
		K.rod(x, 2.95, 22.5, x, 3.35, 25, 0.13, "d9cdb0", "Fabric")
	end
end

-- ---- The playground ------------------------------------------------------------------------------

HIDE["decor:playground"] = { { 14, 2.8, -13.5 }, { -15, 2.8, -12 }, { 15.5, 2.8, 11 } }
BUILD["decor:playground"] = function(K, winter)
	K.from(-10, -10)
	K.plant(function(out)
		for i, b in { { 24, -3.5 }, { -5, -2 }, { 25.5, 21 } } do
			Nature.bush(out, "Play", b[1], 0.3, b[2], 5, 4, i * 23 + 4, winter)
		end
	end, true)
	local ground = 1.11
	-- The tower: railings on the two closed sides, a low one by the slide, caps and feet.
	for _, y in { 8.1, 9.9 } do
		K.box(2, y, 6.5, 4.6, 0.28, 0.24, "fafafa", "SmoothPlastic")
		K.box(-0.5, y, 4, 0.24, 0.28, 4.6, "fafafa", "SmoothPlastic")
	end
	for i = 0, 3 do
		local c = if i % 2 == 0 then "fdd835" else "43a047"
		K.box(0.5 + i, 9, 6.5, 0.5, 1.6, 0.16, c, "SmoothPlastic")
		K.box(-0.5, 9, 2.5 + i, 0.16, 1.6, 0.5, c, "SmoothPlastic")
	end
	for _, x in { -0.5, 4.5 } do
		for _, z in { 1.5, 6.5 } do
			K.tube(x, ground, z, 0.16, 1.15, STEEL)
			K.box(x, 7, z, 0.78, 0.9, 0.78, "1565c0", "SmoothPlastic")
		end
	end
	K.ball(2, 14.45, 4, 0.8, "fdd835", "SmoothPlastic")
	-- The slide: a prop under it and a landing mat.
	K.tube(9.6, ground, 2.6, 1.4, 0.3, "1e88e5", "SmoothPlastic")
	K.tube(9.6, ground, 5.4, 1.4, 0.3, "1e88e5", "SmoothPlastic")
	K.box(13.4, ground + 0.03, 4, 2.6, 0.08, 3.6, "4c5256", "Rubber")
	-- The swings: a bar across each end, clamps where the chains hang, and the ground worn below.
	for _, x in { 11, 22 } do
		K.box(x, 4.4, 4.5, 0.34, 0.34, 4.9, "e8603a", "SmoothPlastic")
		K.box(x, 10.9, 4.5, 0.8, 0.9, 0.9, "d9542f", "SmoothPlastic")
	end
	for _, x in { 13.5, 15.1, 17.9, 19.5 } do
		K.box(x, 10.72, 4.5, 0.26, 0.74, 0.74, STEEL)
		K.ball(x, 10.3, 4.5, 0.26, STEEL)
		K.box(x, 3.58, 4.5, 0.2, 0.4, 0.72, STEEL)
	end
	for _, x in { 14.3, 18.7 } do
		local p = K.ball(x, ground, 4.5, 1, "d98583", "SmoothPlastic")
		p.w, p.h, p.d = 2.8, 0.06, 2
	end
	-- The roundabout: an upright at the end of every bar, and a dome on the hub.
	for i = 0, 7 do
		local a = i * math.pi / 4
		K.tube(3.5 + math.cos(a) * 3.55, 1.7, 17 + math.sin(a) * 3.55, 2.6, 0.24, "e53935", "SmoothPlastic")
		K.rod(3.5 + math.cos(a + 0.39) * 0.9, 1.71, 17 + math.sin(a + 0.39) * 0.9, 3.5 + math.cos(a + 0.39) * 3.9, 1.71, 17 + math.sin(a + 0.39) * 3.9, 0.1, "e0b81c", "SmoothPlastic")
	end
	K.ball(3.5, 4.5, 17, 0.8, "fdd835", "SmoothPlastic")
	-- The seesaw: a seat and a handle at each end, along its tilted beam.
	local turn, tilt = 0.3, 0.181
	local function beam(along: number, up: number, w: number, h: number, d: number, c: string, m: string?)
		local out = along * math.cos(tilt) - up * math.sin(tilt)
		local p = K.box(16 + out * math.cos(turn), 2.4 + along * math.sin(tilt) + up * math.cos(tilt), 17.5 - out * math.sin(turn), w, h, d, c, m or "SmoothPlastic")
		p.ry, p.rz = turn, tilt
	end
	for _, s in { -1, 1 } do
		beam(s * 4.7, 0.28, 1.3, 0.2, 1.5, "fdd835")
		beam(s * 3.6, 0.85, 0.2, 1.3, 0.2, STEEL, "Metal")
		beam(s * 3.6, 1.5, 0.24, 0.24, 1.5, IRON)
	end
	beam(0, 0, 0.5, 0.56, 1.5, STEEL, "Metal")
	-- (Its floor is swept: patches of snow on it read as white ovals, Studio 2027-01-02.)
	K.snow(16.5, 11.05, 4.5, 9.5, 0.44, 0.1)
end

-- ---- Stone and timber ------------------------------------------------------------------------------

BUILD["decor:fountain"] = function(K, _, steps)
	K.lift(steps)
	-- The basin: a foot, and a flat pier between each pair of its panels.
	K.tube(0, 0, 0, 0.5, 18.9, "c4cbcf", "Concrete")
	for i = 0, 11 do
		local a = (i + 0.5) * math.pi / 6
		local p = K.box(math.sin(a) * 8.9, 1.7, math.cos(a) * 8.9, 1.1, 2.5, 0.5, "cdd4d8", "Concrete")
		p.ry = a
		if i % 2 == 0 then
			local b = i * math.pi / 6
			local s = K.snow(math.sin(b) * 8.7, 3.45, math.cos(b) * 8.7, 3.1, 1, 0.16)
			if s then
				s.ry = b
			end
		end
	end
	-- The pillar's rings, the bowl's lip, and the collar its ball sits in.
	K.tube(0, 3.15, 0, 0.5, 4.5, "cdd4d8", "Concrete")
	K.tube(0, 3.65, 0, 0.25, 4.05, "c4cbcf", "Concrete")
	K.tube(0, 8.15, 0, 0.4, 3.5, "cdd4d8", "Concrete")
	K.tube(0, 9.9, 0, 0.45, 2.7, BRASS)
	-- A brass spout for every jet, and the froth where it lands.
	for i = 0, 7 do
		local a = i * math.pi / 4
		K.rod(math.sin(a) * 3.1, 9.95, math.cos(a) * 3.1, math.sin(a) * 4, 9.65, math.cos(a) * 4, 0.42, BRASS)
		-- (A low heap of little bubbles, no two heaps alike.)
		for j = 1, 8 do
			local turn, off = j * 2.4 + i, 0.17 * math.sqrt(j) * 1.25
			local size = 0.44 - j * 0.028 + ((i * 5 + j * 3) % 4) * 0.05
			local r = 5.95 + math.cos(turn) * off
			local w = math.sin(turn) * off * 1.3 / 6
			local p = K.ball(math.sin(a + w) * r, 3.14 + (8 - j) * 0.02, math.cos(a + w) * r, size, if j % 3 == 0 then "b9dfee" else "dff1f8", "SmoothPlastic")
			p.h = size * 0.7
		end
	end
end

BUILD["decor:statue"] = function(K, _, steps)
	K.lift(steps)
	local DARK, PALE = "7d8184", "b0b4b6"
	-- The plinth: mouldings at its foot and under its top, and pillars at the corners.
	K.box(0, 1.3, 0, 11, 0.6, 11, PALE, "Concrete")
	K.box(0, 1.72, 0, 10.5, 0.26, 10.5, DARK, "Concrete")
	K.box(0, 6.8, 0, 10.34, 0.3, 10.34, DARK, "Concrete")
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			K.box(x * 4.55, 4.25, z * 4.55, 1.1, 4.8, 1.1, PALE, "Concrete")
		end
	end
	for f = 0, 3 do
		local F = K.face(f * math.pi / 2)
		for _, s in { -1, 1 } do
			F(0, 4.25 + s * 1.95, 5.02, 7.3, 0.18, 0.08, DARK, "Concrete")
			F(s * 3.56, 4.25, 5.02, 0.18, 3.72, 0.08, DARK, "Concrete")
		end
	end
	-- The plaque: lettered, in a bronze frame, with a stud at each corner.
	K.box(0, 4, 5.03, 4.8, 2, 0.08, "6d5226")
	local p = K.box(0, 4, 5.09, 4.4, 1.6, 0.04, "d9ae45")
	p.sign = "plaque"
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			K.disc(x * 2.06, 4 + y * 0.66, 5.13, 0.16, 0.06, "f1d27a")
		end
	end
	-- A rope round it on brass posts.
	local R = if steps == 3 then 0 else 7.9 -- (no room on the top step)
	for _, a in if R == 0 then {} else { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local x, z = a[1] * R, a[2] * R
		K.tube(x, 0, z, 0.2, 1.2, BRASS)
		K.tube(x, 0.2, z, 2.9, 0.28, BRASS)
		K.ball(x, 3.3, z, 0.56, BRASS)
		local nx, nz = -z, x -- (the next corner round)
		local last: { number }? = nil
		for i = 0, 6 do
			local t = i / 6
			local here = { x + (nx - x) * t, 2.9 - 1.1 * 4 * t * (1 - t), z + (nz - z) * t }
			if last then
				K.rod(last[1], last[2], last[3], here[1], here[2], here[3], 0.24, "8c1d2c", "Fabric")
			end
			last = here
		end
	end
	K.drift(-1.5, 1, -5.95, 8, 0.45, 0.2)
	K.drift(-5.95, 1, 1, 0.45, 7, 0.2)
	K.snow(4.6, 7.5, 4.7, 1.2, 1, 0.14)
	K.snow(-4.6, 7.5, -4.6, 1.3, 1.1, 0.14)
end

BUILD["decor:gazebo"] = function(K)
	local WHITE, SHADE = "f4f4f2", "d9dcdc"
	local posts = {}
	for i = 0, 5 do
		local a = i * math.pi / 3
		table.insert(posts, { math.cos(a) * 7.2, math.sin(a) * 7.2 })
	end
	for i, p in posts do
		local a = -(i - 1) * math.pi / 3
		for _, b in { { 1.85, 0.5, 1.15 }, { 2.2, 0.24, 0.95 }, { 12.6, 0.24, 0.95 }, { 13.1, 0.5, 1.2 } } do
			local c = K.box(p[1], b[1], p[2], b[3], b[2], b[3], if b[2] > 0.3 then WHITE else SHADE, "SmoothPlastic")
			c.ry = a
		end
		-- A curved brace each way under the eaves.
		for _, j in { i % 6 + 1, (i + 4) % 6 + 1 } do
			local q = posts[j]
			local dx, dz = (q[1] - p[1]) / 7.2, (q[2] - p[2]) / 7.2
			local function at(o: number, y: number): (number, number, number)
				return p[1] + dx * o, y, p[2] + dz * o
			end
			local x1, y1, z1 = at(0.35, 11)
			local x2, y2, z2 = at(0.8, 12.5)
			local x3, y3, z3 = at(2.3, 13.5)
			K.rod(x1, y1, z1, x2, y2, z2, 0.26, WHITE, "SmoothPlastic")
			K.rod(x2, y2, z2, x3, y3, z3, 0.26, WHITE, "SmoothPlastic")
		end
	end
	-- The roof: a rib down each corner to a ball, and a trim round its edge.
	for i = 0, 5 do
		local a, b = (i + 0.5) * math.pi / 3, (i + 1.5) * math.pi / 3
		local x, z = math.sin(a) * 9.75, math.cos(a) * 9.75
		K.rod(x, 14.75, z, math.sin(a) * 0.5, 20.45, math.cos(a) * 0.5, 0.3, SHADE, "SmoothPlastic").far = true
		K.ball(x, 14.75, z, 0.62, BRASS)
		K.rod(x, 14.5, z, math.sin(b) * 9.75, 14.5, math.cos(b) * 9.75, 0.34, WHITE, "SmoothPlastic").far = true
	end
	K.tube(0, 20.3, 0, 0.5, 1.3, BRASS)
	K.snow(-1.2, 0.8, 9.3, 2.1, 1.1, 0.12)
end

BUILD["decor:clocktower"] = function(K, _, floors)
	local up = floors * 6 -- (how far its top has risen)
	local STONE, PALE, DARK = "cfc8bb", "e8e8e4", "2b2f33"
	-- Corner stones, long and short by turns.
	for i = 0, 10 + math.floor(up / 2.08) do
		local y, w = 2.85 + i * 2.08, if i % 2 == 0 then 1.15 else 0.75
		for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			K.box(a[1] * (4.08 - w / 2), y, a[2] * (4.08 - w / 2), w, 1.24, w, STONE, "Concrete")
		end
	end
	if floors == 0 then
		K.box(0, 17.2, 0, 8.6, 0.5, 8.6, STONE, "Concrete").far = true
		K.box(0, 17.55, 0, 8.36, 0.22, 8.36, PALE, "Concrete")
	end
	for f = 0, 3 do
		local F = K.face(f * math.pi / 2)
		-- The dial: a stroke for every hour (longer at the quarters), and a cap on the hands.
		for h = 0, 11 do
			local a = h * math.pi / 6
			local long = h % 3 == 0
			local r = if long then 2.1 else 2.22
			local p = F(math.sin(a) * r, 21.8 + up + math.cos(a) * r, 4.16, if long then 0.26 else 0.14, if long then 0.66 else 0.4, 0.05, "2a211c", "SmoothPlastic")
			p.rz = -a
		end
		F(0, 21.8 + up, 4.24, 0.42, 0.42, 0.08, BRASS, "Metal").s = "CylZ"
		-- The window: a frame, bars, a sill and a head.
		for _, s in { -1, 1 } do
			F(s * 1.28, 9, 4.1, 0.22, 4.5, 0.18, PALE, "SmoothPlastic")
			F(0, 9 + s * 2.16, 4.1, 2.76, 0.2, 0.18, PALE, "SmoothPlastic")
			F(0, 9 + s * 0.72, 4.09, 2.4, 0.11, 0.1, PALE, "SmoothPlastic")
		end
		F(0, 9, 4.09, 0.13, 4.2, 0.1, PALE, "SmoothPlastic")
		F(0, 6.62, 4.2, 3.2, 0.32, 0.5, STONE, "Concrete")
		F(0, 11.5, 4.12, 3.2, 0.5, 0.3, STONE, "Concrete")
		F(0, 11.62, 4.18, 0.56, 0.9, 0.34, PALE, "Concrete")
		-- The same, simpler, for each floor it has gained.
		for i = 0, floors - 1 do
			local y = 19.8 + i * 6
			for _, s in { -1, 1 } do
				F(s * 1.07, y, 4.1, 0.2, 3.3, 0.16, PALE, "SmoothPlastic")
				F(0, y + s * 1.56, 4.1, 2.34, 0.18, 0.16, PALE, "SmoothPlastic")
			end
			F(0, y, 4.09, 0.12, 3, 0.1, PALE, "SmoothPlastic")
			F(0, y + 0.3, 4.09, 2, 0.12, 0.1, PALE, "SmoothPlastic")
			F(0, y - 1.78, 4.18, 2.8, 0.28, 0.46, STONE, "Concrete")
		end
		-- Brackets under the eaves.
		for _, u in { -3.3, -1.1, 1.1, 3.3 } do
			F(u, 25.55 + up, 4.26, 0.42, 0.86, 0.56, STONE, "Concrete")
		end
	end
	-- The door in its foot, for whoever winds it.
	K.box(0, 4.2, 4.08, 2.9, 4.1, 0.16, STONE, "Concrete")
	K.box(0, 4.1, 4.13, 2.3, 3.8, 0.16, "35524a", "Wood")
	for _, x in { -0.55, 0.55 } do
		for _, y in { 3.2, 5 } do
			K.box(x, y, 4.22, 0.8, 1.45, 0.05, "2a433c", "Wood")
		end
	end
	K.ball(0.92, 4, 4.3, 0.24, BRASS)
	-- The roof: a copper rib down each corner.
	for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		K.rod(a[1] * 4.68, 27.15 + up, a[2] * 4.68, a[1] * 0.15, 33.35 + up, a[2] * 0.15, 0.32, "5c8a7c", "Metal").far = true
	end
	K.ball(0, 33.5 + up, 0, 0.9, BRASS)
	K.drift(-2, 1.2, -6, 8, 0.7, 0.2)
	K.drift(-6, 1.2, 1, 0.7, 8, 0.2)
	K.snow(4.6, 2.2, 4.7, 1.3, 1, 0.16)
	for f = 0, 3 do
		local a = f * math.pi / 2
		local s = K.snow(math.sin(a) * 4.26, 6.78, math.cos(a) * 4.26, 2.8, 0.4, 0.14)
		if s then
			s.ry = a
		end
	end
end

BUILD["decor:arch"] = function(K)
	for _, s in { -1, 1 } do
		local x = s * 8.5
		K.box(x, 1.7, 0, 2.3, 0.24, 2.3, "5b6166")
		for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			K.tube(x + a[1] * 1.2, 1.6, a[2] * 1.2, 0.2, 0.34, "c3c8cb")
		end
		-- A white stripe up each post between two black bands, and a brace to the beam.
		for _, f in { -1, 1 } do
			K.box(x, 9.2, f * 0.96, 0.5, 11.2, 0.05, "fafafa", "SmoothPlastic").far = true
		end
		for _, y in { 3.2, 15.2 } do
			K.box(x, y, 0, 1.76, 0.5, 2.05, "1b1d20", "SmoothPlastic")
		end
		K.rod(s * 7.75, 13.6, 0, s * 5.9, 16.75, 0, 0.55, "c9302c", "SmoothPlastic")
		-- The beam's ends.
		K.box(s * 10.04, 18.5, 0, 0.16, 3.5, 1.9, "e53935", "SmoothPlastic")
	end
	K.box(0, 20.24, 0, 20.3, 0.2, 2.3, "e53935", "SmoothPlastic").far = true
	K.box(0, 16.76, 0, 20.3, 0.2, 1.9, "e53935", "SmoothPlastic").far = true
	for i = -2, 2 do
		K.tube(i * 2.5, 16.6, 0.9, 0.34, 0.5, "1b1d20")
	end
	-- The line on the ground, chequered.
	for i = 0, 9 do
		K.box(-6.75 + i * 1.5, 0.345, if i % 2 == 0 then 0.55 else -0.55, 1.5, 0.03, 1.1, "1b1d20", "SmoothPlastic").far = true
	end
	K.drift(0, 20.34, 0, 19.6, 1.8, 0.24)
end

BUILD["decor:fence"] = function(K)
	for _, x in { -9.7, -1.8, 1.8, 9.7 } do
		K.box(x, 0.2, 8.4, 1.25, 0.4, 1.25, "b9bdbf", "Concrete")
		K.box(x, 4.7, 8.4, 1.05, 0.2, 1.05, "d4d8da", "SmoothPlastic")
		K.ball(x, 5.45, 8.4, 0.62, "f5f5f5", "SmoothPlastic")
		K.snow(x, 5.2, 8.4, 1.1, 1.1, 0.16)
	end
	for _, s in { -1, 1 } do
		for _, x in { 2.8, 4.7, 6.6, 8.5 } do
			for _, y in { 1.2, 3 } do
				K.disc(s * x, y, 8.67, 0.13, 0.05, "aeb5b9")
			end
		end
		K.snow(s * 5.75, 3.2, 8.22, 7.2, 0.24, 0.1)
	end
end

BUILD["decor:hotdog"] = function(K)
	-- The umbrella: a striped valance round its edge, and its ribs below.
	for i = 0, 15 do
		local a = (i + 0.5) * math.pi / 8
		local p = K.box(math.sin(a) * 5.86, 12.1, -2 + math.cos(a) * 5.86, 2.34, 0.8, 0.1, if i % 2 == 0 then "d8362f" else "fff3c4", "Fabric")
		p.ry, p.far = a, true
		if i % 2 == 0 then
			K.rod(math.sin(a) * 0.3, 12.1, -2 + math.cos(a) * 0.3, math.sin(a) * 5.5, 12.45, -2 + math.cos(a) * 5.5, 0.1, "aab2b6")
		end
	end
	K.tube(0, 11.7, -2, 0.7, 0.6, "aab2b6")
	K.ball(0, 14.7, -2, 0.5, "d8362f", "SmoothPlastic")
	-- The cart: a steel edge round its top, two hatches behind with their handles.
	for _, s in { -1, 1 } do
		K.box(s * 2.2, 3.9, -2.53, 3.6, 2.6, 0.08, "c3cacd")
		K.box(s * 2.2, 3.9, -2.58, 3.2, 2.2, 0.06, "d9dfe1")
		K.box(s * 0.85, 3.9, -2.68, 0.14, 0.9, 0.14, "59636a")
	end
	K.snow(0, 14.2, -2, 3.2, 3.2, 0.34)
end

-- ---- The bare tree ---------------------------------------------------------------------------------

-- (In winter the plain one is a trunk with a few stumps on a flat white disc: one of the countryside's bare trees.)
ParkDetail.WINTER_HIDE = { ["decor:tree"] = { { 0.24, 13.81, -0.02 }, { 0.24, 8.28, -0.01 }, { 0.19, 7.04, 0.1 }, { 0, 0.2, 0 } } }
BUILD["decor:tree"] = function(K, winter)
	if winter then
		local p = K.box(0, 9, 0, 11, 18, 11, "5a3b26", "Wood")
		p.s, p.far = "Tree", true
	end
end

return ParkDetail
