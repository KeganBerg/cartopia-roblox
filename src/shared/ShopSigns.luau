--!strict
-- The signs on Velora's and Highvale's shopfronts (shared/Storefront): raised letters, painted boards,
-- neon, bulb marquees and hanging trade symbols, by the front's style. Every letter is a solid piece
-- (shared/Letters has their sizes), so it stays sharp however close you stand.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Letters = shared("Letters")
local ShopNames = shared("ShopNames")

local ShopSigns = {}

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
local function pick<T>(list: { T }, seed: number, k: number): T
	return list[1 + math.floor(hash(seed, k) * #list)]
end

-- A name as a sign painter would set it: the name itself, and what the shop is as a smaller line
-- ("Copper Kettle" over "VISION CARE"). Short names, and ones that don't split, stay on one line.
function ShopSigns.split(kind: string, name: string): (string, string?)
	if #name <= 11 then
		return name, nil
	end
	for _, p in ShopNames.PATTERNS[kind] or {} do
		local pre, post = string.match(p[1], "^(.-)%%(.*)$")
		if pre == "" and post and post ~= "" and string.sub(name, -#post) == post then
			local own = string.match(post, "^('s)") or ""
			local rest = string.gsub(string.sub(post, #own + 1), "^ ", "")
			local head = string.sub(name, 1, #name - #post) .. own
			for _, w in p[2] do
				if w .. own == head then
					return head, rest
				end
			end
		end
	end
	return name, nil
end

-- How wide words are in capital heights, with `track` between letters.
function ShopSigns.width(font: string, words: string, track: number): number
	local set, x = Letters[font], 0
	for ch in string.gmatch(words, ".") do
		local g = set[ch]
		if g then
			x += g[1] + track
		end
	end
	return x - track
end

-- o: the front's put, box and sizes (Storefront.front).
function ShopSigns.dress(o: any)
	local seed, style, kind = o.seed, o.style, o.kind
	local put, box, floor, TOP, H = o.put, o.box, o.floor, o.TOP, o.H
	local head, tail = ShopSigns.split(kind, o.name)

	-- Raised words, their middle at a, feet at y, backs at b: capitals `cap` high, or less to fit
	-- `most` wide. Returns the capitals' height and the words' width.
	local function words(text: string, font: string, a: number, y: number, b: number, cap: number, most: number, look: any): (number, number)
		local track = look.track or 0.06
		local wide = ShopSigns.width(font, text, track)
		cap = math.min(cap, most / wide)
		local x, d = -wide / 2, look.d or 0.3
		for ch in string.gmatch(text, ".") do
			local g = Letters[font][ch]
			if g then
				if g[4] > 0 then
					-- (Read from the street, left is +a.)
					put({ n = "Letter", s = "Block", glyph = `{font}|{ch}`, y = y + (g[3] + g[5] / 2) * cap, w = g[4] * cap, h = g[5] * cap, d = d, c = look.c, m = look.m or "SmoothPlastic", lamp = look.lamp, lod = look.lod }, a - (x + g[2] + g[4] / 2) * cap, b - d / 2)
				end
				x += g[1] + track
			end
		end
		return cap, wide * cap
	end
	-- The name, with its smaller line under it when there is one, centred on (a, mid) in a space
	-- `tall` high and `most` wide.
	local function lockup(font: string, font2: string, a: number, mid: number, b: number, tall: number, most: number, look: any, look2: any?): number
		local one = look.case and look.case(head) or head
		if not tail then
			local cap = math.min(tall * (look.one or 0.62), most / ShopSigns.width(font, one, look.track or 0.06))
			local _, w = words(one, font, a, floor + mid - cap / 2, b, cap, most, look)
			return w
		end
		local two = string.upper(tail :: string)
		local l2 = look2 or look
		local cap = math.min(tall * (look.first or 0.5), most / ShopSigns.width(font, one, look.track or 0.06))
		local w1 = ShopSigns.width(font, one, look.track or 0.06) * cap
		-- (The small line no wider than the name over it, or than 60% of the space if the name's short.)
		local t2 = l2.track2 or 0.22
		local cap2 = math.min(cap * (look.second or 0.46), math.max(w1 * 0.94, most * 0.5) / ShopSigns.width(font2, two, t2))
		-- (Clear of any tail hanging under the name: a y, a g.)
		local drop = 0
		for ch in string.gmatch(one, ".") do
			local g = Letters[font][ch]
			drop = math.max(drop, if g then -g[3] else 0)
		end
		local gap = math.max(look.gap or 0.34, drop * cap + 0.14)
		local all = cap + gap + cap2
		local fit = math.min(1, tall * 0.74 / all) -- (room over and under it)
		cap, cap2, gap, all, w1 = cap * fit, cap2 * fit, gap * fit, all * fit, w1 * fit
		words(one, font, a, floor + mid + all / 2 - cap, b, cap, most, look)
		local s = table.clone(l2)
		s.track, s.lod = t2, "fine"
		s.d = (l2.d or 0.3) * 0.7
		words(two, font2, a, floor + mid - all / 2, b, cap2, most, s)
		return math.max(w1, ShopSigns.width(font2, two, t2) * cap2)
	end
	-- The trade's symbol, `size` across its longer side, facing the street (or along it, ry).
	local function symbol(a: number, mid: number, b: number, size: number, d: number, c: string, m: string?, extra: any?)
		local g = Letters.icon[kind]
		if g then
			local p: any = { n = "TradeSign", s = "Block", glyph = `icon|{kind}`, y = floor + mid, w = g[4] * size, h = g[5] * size, d = d, c = c, m = m or "SmoothPlastic", lod = "near" }
			for k, v in extra or {} do
				p[k] = v
			end
			put(p, a, b)
		end
	end
	-- A round board hung out over the sidewalk with the trade's symbol on both sides.
	local function roundel(c: string, rim: string, ink: string, iron: string)
		if not Letters.icon[kind] then
			return
		end
		local a = (if hash(seed, 40) < 0.5 then -1 else 1) * (o.W / 2 - o.pierW / 2)
		local b = o.front - 2.6
		local top = o.bracket(a, b, 2.6, iron)
		local mid = top - 1.55
		put({ n = "BladeRim", s = "Cylinder", y = floor + mid, w = 0.28, h = 3.1, d = 3.1, c = rim, m = "Metal", lod = "near" }, a, b)
		put({ n = "BladeSign", s = "Cylinder", y = floor + mid, w = 0.4, h = 2.75, d = 2.75, c = c, m = "SmoothPlastic", lod = "near" }, a, b)
		for _, sd in { -1, 1 } do
			symbol(a + sd * 0.24, mid, b, 1.65, 0.12, ink, if rim == ink then "Metal" else nil, { ry = sd * -math.pi / 2 })
		end
	end
	-- Lamps on curved necks over a painted board.
	local function goosenecks(w: number, c: string)
		local n = math.max(2, math.floor(w / 6.5 + 0.5))
		for k = 0, n - 1 do
			local a = -w / 2 + (k + 0.5) * w / n
			box("SignNeck", a, H - 0.62, o.front - 1.15, 0.14, 0.14, 1.9, c, "Metal", { lod = "fine" })
			put({ n = "SignNeck", s = "Block", y = floor + H - 0.72, w = 0.14, h = 0.5, d = 0.14, c = c, m = "Metal", lod = "fine" }, a, o.front - 2.05)
			put({ n = "SignShade", s = "Cylinder", y = floor + H - 1.02, w = 0.32, h = 0.95, d = 0.95, rz = math.pi / 2, c = c, m = "Metal", lod = "fine" }, a, o.front - 2.05)
			put({ n = "SignBulb", s = "Cylinder", y = floor + H - 1.2, w = 0.1, h = 0.72, d = 0.72, rz = math.pi / 2, c = "#fff1d0", m = "SmoothPlastic", lamp = "#ffcf85", lod = "fine" }, a, o.front - 2.05)
		end
	end

	local most = math.min(o.inner - 3, 26)
	local function upper(s: string): string
		return string.upper(s)
	end

	if style == "modern" then
		-- Solid letters, lit after dark. Half the shops stand them along the edge of the steel canopy;
		-- the rest fix them to a slatted timber or dark metal face, the trade's symbol beside them.
		if hash(seed, 71) < 0.5 then
			local c = pick({ "#f6f7f8", "#f6f7f8", "#e0a63a", "#e5533d" }, seed, 72)
			words(upper(o.name), "poppins", 0, floor + TOP + 0.45, -3.75, 2.05, most + 2, { c = c, d = 0.4, lamp = if c == "#f6f7f8" then "#ffe3b0" else c, track = 0.04 })
		else
			local face = pick({ { "#23282c", "Metal" }, { "#7a5236", "WoodPlanks" }, { "#1f3b34", "Metal" }, { "#8c4a34", "WoodPlanks" }, { "#e9e9e6", "Concrete" } }, seed, 73)
			local ink = if face[1] == "#e9e9e6" then "#1f2326" else "#fbfbf8"
			-- (Standing on the canopy's edge as one long box: back on the wall, the canopy hid its foot.)
			local y0, h, b = TOP + 0.45, H - TOP - 0.6, -4.05
			box("SignFace", 0, y0, b, o.inner - 0.2, h, 0.4, face[1], face[2])
			if face[2] == "WoodPlanks" then
				for k = 1, 5 do
					box("SignSlat", 0, y0 + k * h / 6 - 0.05, b - 0.21, o.inner - 0.2, 0.1, 0.06, "#4f3422", "WoodPlanks", { lod = "fine" })
				end
			end
			local lit = if ink == "#1f2326" then nil else "#ffe3b0"
			local wide = lockup("poppins", "poppins", -1.5, y0 + h / 2, b - 0.2, h, most - 5, { c = ink, d = 0.3, lamp = lit, track = 0.04, one = 0.5, first = 0.44, second = 0.42, gap = 0.3 })
			symbol(-1.5 + wide / 2 + 1.9, y0 + h / 2, b - 0.35, 2.1, 0.3, ink, nil, { lamp = lit })
		end
	elseif style == "stone" or style == "granite" then
		-- Cast brass capitals fixed straight to the stone, lit softly after dark.
		local dark = style == "granite"
		words(upper(o.name), "cinzel", 0, floor + (if dark then 12.85 else 12.25), o.front + (if dark then 0.15 else 0.2), 1.5, most, { c = if dark then "#d9b25a" else "#a5762c", m = "Metal", d = 0.3, track = 0.14, lamp = "#e8b04e" })
	elseif style == "brick" or style == "timber" then
		-- A painted board in a thin gilt line, gold serif letters, lamps on curved necks over it, and the
		-- trade's symbol hung out on an iron bracket.
		local face = if hash(seed, 76) < 0.5 then "playfair" else "abril"
		-- (As wide as its name asks for, not the whole front: every board its own length.)
		local w, y0, h = math.clamp(ShopSigns.width(face, head, 0.05) * 1.4 + 9, 15, 30), TOP + 0.5, 2.85
		w = math.min(w, o.inner - 1.2)
		local b = -o.fasciaOut + 0.05
		local board = pick({ "#173d33", "#14263f", "#4a1620", "#1c1c1e", "#3a2450" }, seed, 74)
		local gilt = pick({ "#f0c565", "#f0c565", "#f4f1ea" }, seed, 75)
		box("SignBoard", 0, y0, b, w, h, 0.35, board, "SmoothPlastic")
		for _, s in { -1, 1 } do
			box("SignLine", 0, y0 + h / 2 + s * (h / 2 - 0.28) - 0.04, b - 0.18, w - 0.56, 0.09, 0.06, gilt, "Metal", { lod = "fine" })
			box("SignLine", s * (w / 2 - 0.28), y0 + 0.24, b - 0.18, 0.09, h - 0.48, 0.06, gilt, "Metal", { lod = "fine" })
		end
		lockup(face, "josefin", 0, y0 + h / 2, b - 0.16, h, math.min(w - 3, 24), { c = gilt, d = 0.16, track = 0.05, one = 0.5, first = 0.46, second = 0.36, gap = 0.3 })
		goosenecks(w, "#1b1b1b")
		roundel(board, gilt, gilt, "#1b1b1b")
	elseif style == "neon" then
		-- One line of script in glass tube on black, and what it is in small white capitals.
		local tube = pick({ "#19d3f0", "#ff3da8", "#58e04a", "#ffb01f" }, seed, 5)
		local b = -o.fasciaOut
		lockup("pacifico", "josefin", 0, (TOP + H) / 2, b - 0.2, 3.8, most, { c = tube, m = "Neon", d = 0.16, track = 0, one = 0.62, first = 0.56, second = 0.34, gap = 0.7 }, { c = "#f3f3f6", d = 0.2, lamp = "#ffe9cf" })
	elseif style == "diner" then
		-- A picture-house marquee: a lit white face with black letters, bulbs all round it.
		local w, y0, h, deep = math.min(o.inner - 2, 24), TOP + 0.35, 3.3, 1.5
		local rim = pick({ "#c8202c", "#0f6f78", "#c8202c" }, seed, 77)
		local b = -o.fasciaOut - deep / 2
		box("Marquee", 0, y0, b, w, h, deep, rim, "SmoothPlastic")
		box("MarqueeFace", 0, y0 + 0.5, b - deep / 2, w - 1, h - 1, 0.12, "#fff6e0", "SmoothPlastic", { lamp = "#ffdf9c" })
		lockup("limelight", "poppins", 0, y0 + h / 2, b - deep / 2 - 0.06, h - 1, w - 2.6, { c = "#16161a", d = 0.14, track = 0.05, one = 0.66, first = 0.56, second = 0.36, gap = 0.26 }, { c = rim, d = 0.14 })
		local n = math.floor(w / 1.5)
		for k = 0, n - 1 do
			for _, s in { 0.25, h - 0.25 } do
				put({ n = "MarqueeBulb", s = "Ball", y = floor + y0 + s, w = 0.34, h = 0.34, d = 0.34, c = "#fff0c4", m = "SmoothPlastic", lamp = "#ffc94f", lod = "fine" }, -w / 2 + (k + 0.5) * w / n, b - deep / 2 - 0.05)
			end
		end
	elseif style == "cafe" or style == "boutique" then
		-- Small, widely spaced letters with room round them, and a round symbol hung over the door's side.
		local gold = style == "boutique"
		local ink = if gold then "#d9ae4f" else "#f4f4f2"
		local metal = gold
		if o.contrast(ink, o.fascia) < 3 then
			-- (Gold on a gold front read as nothing.)
			ink, metal = if o.contrast("#1b1b1d", o.fascia) >= 4.5 then "#1b1b1d" else "#f4f4f2", false
		end
		words(upper(head), "josefin", 0, floor + 13.1, -o.fasciaOut + 0.38, 1.1, most - 4, { c = ink, m = if metal then "Metal" else nil, d = 0.16, track = 0.34, lamp = if ink == "#1b1b1d" then nil elseif metal then "#f0c060" else "#fff0d8" })
		if tail then
			words(upper(tail), "josefin", 0, floor + 12.2, -o.fasciaOut + 0.38, 0.5, most - 6, { c = ink, m = if metal then "Metal" else nil, d = 0.1, track = 0.5, lod = "fine" })
		end
		roundel(if gold then "#f4f4f2" else "#1b1b1d", if gold then "#c9a24a" else "#f4f4f2", if gold then "#1b1b1d" else "#f4f4f2", "#1b1b1b")
	elseif style == "market" or style == "dock" then
		-- Fat cut-out wooden letters, painted, pinned to the boards.
		local ink = if style == "dock" then pick({ "#1d3346", "#b3261e", "#1f6a5c" }, seed, 78) else pick({ "#b3261e", "#1f5a3c", "#1d3a63", "#c25a14" }, seed, 78)
		-- (A grocer's board stands over and in front of its shutter box.)
		local b = if style == "dock" then -o.fasciaOut + 0.05 else -1.5
		local y0, h = if style == "dock" then TOP + 0.55 else TOP + 0.95, if style == "dock" then 2.9 else 2.95
		box("SignBoard", 0, y0, b, o.inner - 0.6, h, 0.35, "#eef0f0", "WoodPlanks")
		lockup("alfa", "poppins", 0, y0 + h / 2, b - 0.16, h, most - 1, { c = ink, m = "Wood", d = 0.3, track = 0.05, one = 0.5, first = 0.46, second = 0.36, gap = 0.3, case = upper }, { c = "#22262a", d = 0.2 })
		if style == "dock" then
			roundel("#1d3346", "#f4f1ea", "#f4f1ea", "#1b1b1b")
		end
	elseif style == "pagoda" then
		local b = -o.fasciaOut - 0.1
		box("SignBoard", 0, TOP + 0.5, b, o.inner - 1.6, 2.9, 0.35, "#1b1210", "SmoothPlastic")
		lockup("righteous", "josefin", 0, TOP + 1.95, b - 0.16, 2.9, most - 2, { c = "#e9b94a", m = "Metal", d = 0.25, lamp = "#ffc14d", track = 0.06, case = upper }, { c = "#f1e4c8", d = 0.2 })
	end
end

return ShopSigns
