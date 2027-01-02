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

local WARM = "#ffe0a8" -- what letters light up as after dark, if they've no colour of their own (dark ones read as nothing)
local PRICES = -4.9 -- a granite front's prices, running along its canopy's edge (Storefront.front)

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
		elseif post and #name > 16 and string.find(post, " %a+$") then
			-- ("First Kensington Bank": what it is ends the name.)
			local last = string.match(post, " (%a+)$") :: string
			if string.sub(name, 1, #pre) == pre and string.sub(name, -#post) == post then
				return string.sub(name, 1, #name - #last - 1), last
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

-- How far words reach below the line they stand on and above it, in capital heights (a script's tails
-- hang a long way): a line sits in the middle of its board by these.
function ShopSigns.reach(font: string, words: string): (number, number)
	local foot, top = 0, 1
	for ch in string.gmatch(words, ".") do
		local g = Letters[font][ch]
		if g then
			foot, top = math.min(foot, g[3]), math.max(top, g[3] + g[5])
		end
	end
	return foot, top
end

-- A name in capitals set the way a script or serif wants it ("KEGAN'S CAFE" as "Kegan's Cafe");
-- one typed with small letters of its own stays as typed.
function ShopSigns.title(s: string): string
	if string.find(s, "%l") then
		return s
	end
	local set = string.gsub(s, "(%a)([%a']*)", function(a: string, rest: string)
		return a .. string.lower(rest)
	end)
	-- ("Grill and Chill": the little words stay small, but for the first.)
	return (string.gsub(set, " (%a+)%f[%W]", function(w: string): string?
		return if w == "And" or w == "Of" or w == "The" or w == "In" or w == "To" then " " .. string.lower(w) else nil
	end))
end

-- The colour a neon tube glows for an owner's colours: the board's, as bright as light is; a grey
-- or black board's letters instead (a tube that dark would read as off).
function ShopSigns.tube(tc: string, bg: string): string
	local function rgb(hex: string): { number }
		local n = tonumber(string.sub(hex, 2), 16) :: number
		return { math.floor(n / 65536), math.floor(n / 256) % 256, n % 256 }
	end
	local c = rgb(bg)
	local hi, lo = math.max(c[1], c[2], c[3]), math.min(c[1], c[2], c[3])
	if hi - lo < 40 then
		return tc
	end
	for i = 1, 3 do
		c[i] = math.floor(255 - (255 - c[i] / hi * 255) * 0.8 + 0.5)
	end
	return string.format("#%02x%02x%02x", c[1], c[2], c[3])
end

-- The sign an owner gets on each style of front till they pick one.
ShopSigns.DESIGN = { modern = "raised", stone = "raised", granite = "raised", pagoda = "raised", brick = "painted", timber = "painted", neon = "neon", diner = "marquee", cafe = "slim", boutique = "slim", market = "wood", dock = "wood" } :: { [string]: string }

-- What an owner picks from in the sign editor (client/SignEditor), in its order.
ShopSigns.DESIGNS = {
	{ id = "raised", name = "BOLD" },
	{ id = "painted", name = "CLASSIC" },
	{ id = "neon", name = "NEON" },
	{ id = "marquee", name = "SHOWTIME" },
	{ id = "slim", name = "MODERN" },
	{ id = "wood", name = "TIMBER" },
}
ShopSigns.SYMBOLS = { "none", "tea", "burgers", "bagels", "ramen", "dimsum", "fish", "juice", "bistro", "star", "crown", "heart", "lightning", "car", "paw", "sun" }

-- The design and symbol a player asked for, each nil unless it's one of those (the server checks
-- what it saves with this; the crews' signs too).
function ShopSigns.cleanLook(design: any, symbol: any): (string?, string?)
	local d: string? = nil
	for _, o in ShopSigns.DESIGNS do
		if o.id == design then
			d = o.id
		end
	end
	return d, if type(symbol) == "string" and table.find(ShopSigns.SYMBOLS, symbol) then symbol else nil
end

-- A trade's symbol as a piece, `size` across its longer side and not placed yet (nil if it has none).
function ShopSigns.symbol(kind: string, size: number, d: number, c: string, m: string?): any?
	local g = Letters.icon[kind]
	return if g then { n = "TradeSymbol", s = "Mesh", mesh = `letters:icon:{kind}`, w = g[4] * size, h = g[5] * size, d = d, c = c, m = m or "SmoothPlastic", lod = "fine" } else nil
end

-- A word down a tall hanging sign, in gold letters on both its faces: its middle at (a, b), y.
function ShopSigns.down(put: (any, number, number) -> (), word: string, a: number, b: number, y: number, tall: number, wide: number, thick: number, c: string)
	local n = #word
	local step = (tall - 0.7) / n
	for k = 1, n do
		local ch = string.sub(word, k, k)
		local g = Letters.righteous[ch]
		if g and g[4] > 0 then
			local cap = math.min(step * 0.76, (wide - 0.7) / g[4])
			for _, sd in { -1, 1 } do
				put({ n = "Letter", s = "Mesh", mesh = `letters:righteous:{string.byte(ch)}`, y = y + tall / 2 - 0.35 - (k - 0.5) * step, w = g[4] * cap, h = g[5] * cap, d = 0.14, ry = sd * -math.pi / 2, c = c, m = "Metal", lamp = "#ffc14d", lod = "near" }, a + sd * (thick / 2 + 0.05), b)
			end
		end
	end
end

-- A board inside a city shop (shared/Interiors' pieces with text) in the same raised letters: the
-- board as it should be now, and what goes on its face, each { mesh?, n, x, y, w, h, d, out, c, m } from
-- the board's middle as you read it (x to the right, `out` its middle's way off the face). Nil for a
-- board that stays as text: a menu's small print, or a mark the letters haven't got.
ShopSigns.PANEL_MOST = 26
function ShopSigns.panel(p: any, seed: number, closed: boolean?): (any?, { any }?)
	local text = string.upper(p.text)
	local open = p.n == "OpenSign"
	local font, look = "poppins", { c = p.tc or "#ffffff", m = "SmoothPlastic", d = 0.07, track = 0.06 }
	local board = table.clone(p)
	board.text = nil
	if open then
		-- Script in glass tube on a dark backing, a line of tube over it and under it.
		text, font = "Open", "pacifico"
		look = { c = pick({ "#ff3d7f", "#19d3f0", "#ffb01f", "#58e04a", "#ff5a36" }, seed, 81), m = "Neon", d = 0.08, track = 0 }
		if closed then
			text, look.c = "Closed", "#ff4a3d"
		end
		board.c, board.m = "#17171d", "SmoothPlastic"
	end
	local lines, letters = string.split(text, "\n"), 0
	for _, l in lines do
		for ch in string.gmatch(l, ".") do
			local g = Letters[font][ch]
			if not g then
				return nil, nil
			end
			letters += if g[4] > 0 then 1 else 0
		end
	end
	if letters == 0 or letters > ShopSigns.PANEL_MOST then
		return nil, nil
	end
	local foot, top, widest = 0, 1, 0
	for _, l in lines do
		local a, b = ShopSigns.reach(font, l)
		foot, top = math.min(foot, a), math.max(top, b)
		widest = math.max(widest, ShopSigns.width(font, l, look.track))
	end
	-- (Clear of the board's edges all round, the lines half a capital apart.)
	local step = top - foot + 0.5
	local cap = math.min(p.h * (if open then 0.84 else 0.6) / (step * #lines - 0.5), p.w * 0.84 / widest)
	local out: { any } = {}
	for i, l in lines do
		local y = ((#lines - 1) / 2 - (i - 1)) * step * cap - (top + foot) / 2 * cap
		local x = -ShopSigns.width(font, l, look.track) / 2
		for ch in string.gmatch(l, ".") do
			local g = Letters[font][ch]
			if g[4] > 0 then
				table.insert(out, { n = "Letter", mesh = `letters:{font}:{string.byte(ch)}`, x = (x + g[2] + g[4] / 2) * cap, y = y + (g[3] + g[5] / 2) * cap, w = g[4] * cap, h = g[5] * cap, d = look.d, out = look.d / 2, c = look.c, m = look.m })
			end
			x += g[1] + look.track
		end
	end
	if open then
		for _, e in { -1, 1 } do
			table.insert(out, { n = "Tube", x = 0, y = e * (p.h / 2 - 0.12), w = p.w - 0.3, h = 0.07, d = 0.07, out = 0.035, c = look.c, m = "Neon" })
		end
	end
	return board, out
end

-- Letters with accents as the plain ones they're built on, for names typed in any Latin alphabet.
local PLAIN: { [string]: string } = {}
for plain, marked in {
	A = "ÀÁÂÃÄÅĀĂĄ", C = "ÇĆĈĊČ", D = "ĎĐÐ", E = "ÈÉÊËĒĔĖĘĚ", G = "ĜĞĠĢ", H = "ĤĦ", I = "ÌÍÎÏĨĪĬĮİ", J = "Ĵ", K = "Ķ", L = "ĹĻĽŁ",
	N = "ÑŃŅŇ", O = "ÒÓÔÕÖØŌŎŐ", R = "ŔŖŘ", S = "ŚŜŞŠȘ", T = "ŢŤŦȚ", U = "ÙÚÛÜŨŪŬŮŰŲ", W = "Ŵ", Y = "ÝŶŸ", Z = "ŹŻŽ",
	a = "àáâãäåāăą", c = "çćĉċč", d = "ďđð", e = "èéêëēĕėęě", g = "ĝğġģ", h = "ĥħ", i = "ìíîïĩīĭįı", j = "ĵ", k = "ķ", l = "ĺļľł",
	n = "ñńņň", o = "òóôõöøōŏő", r = "ŕŗř", s = "śŝşšș", t = "ţťŧț", u = "ùúûüũūŭůűų", w = "ŵ", y = "ýÿŷ", z = "źżž",
	AE = "Æ", ae = "æ", OE = "Œ", oe = "œ", ss = "ß", ["'"] = "‘’`´", ["-"] = "–—", [" "] = "\u{A0}",
} do
	for ch in string.gmatch(marked, utf8.charpattern) do
		PLAIN[ch] = plain
	end
end
function ShopSigns.fold(name: string): string
	local plain = string.gsub(name, utf8.charpattern, PLAIN)
	return (string.gsub(string.gsub(plain, "\xCC[\x80-\xBF]", ""), "\xCD[\x80-\xAF]", "")) -- (marks typed on their own)
end

-- A sign of an owner's own for any flat wall, w x h, with no shopfront round it. look: { name, tc, bg,
-- design, symbol?, tube? } as Storefront.ownSign takes it; mark: keep a square clear at the left for
-- a badge the caller puts up. Returns the pieces, each { n, s, mesh?, x, y, out, w, h, d, c, m, lamp?,
-- lod? } from the sign's middle as you read it (x to the right, `out` its middle's way off the wall),
-- and that square { x, y, size, out } (its middle; out is the face it sits on).
-- A name with a mark the letters haven't got is written flat on the board instead, all of it: one
-- piece with text, tc, font, over the words' space.
ShopSigns.BOARD = {
	raised = { font = "poppins", track = 0.04, m = "Metal", d = 0.35, caps = true },
	painted = { font = "playfair", track = 0.05, m = "SmoothPlastic", d = 0.16 },
	neon = { font = "pacifico", track = 0, m = "Metal", d = 0.16 },
	marquee = { font = "limelight", track = 0.05, m = "SmoothPlastic", d = 0.14 },
	slim = { font = "josefin", track = 0.34, m = "SmoothPlastic", d = 0.16, caps = true },
	wood = { font = "alfa", track = 0.05, m = "WoodPlanks", d = 0.3, caps = true },
} :: { [string]: any }
function ShopSigns.board(look: any, w: number, h: number, mark: boolean?): ({ any }, any?)
	local out: { any } = {}
	local function add(n: string, x: number, y: number, back: number, pw: number, ph: number, d: number, c: string, m: string, more: any?)
		local p: any = { n = n, s = "Block", x = x, y = y, out = back + d / 2, w = pw, h = ph, d = d, c = c, m = m }
		for k, v in more or {} do
			p[k] = v
		end
		table.insert(out, p)
	end
	local design = if ShopSigns.BOARD[look.design] then look.design else "raised"
	local set = ShopSigns.BOARD[design]
	local ink, lamp, lm = look.tc, WARM :: string?, "SmoothPlastic"
	local face, edge = 0.4, 0.5 -- (how far the face stands off the wall; clear room inside the board's edge)

	if design == "marquee" then
		face, edge, ink, lamp = 1.56, 0.95, "#16161a", nil
		add("Marquee", 0, 0, 0, w, h, 1.5, look.bg, "SmoothPlastic")
		add("MarqueeFace", 0, 0, 1.44, w - 1, h - 1, 0.12, "#fff6e0", "SmoothPlastic", { lamp = "#ffecd0" })
		local n = math.floor(w / 1.5)
		for k = 0, n - 1 do
			for _, e in { -1, 1 } do
				add("MarqueeBulb", -w / 2 + (k + 0.5) * w / n, e * (h / 2 - 0.25), 1.38, 0.34, 0.34, 0.34, "#fff0c4", "SmoothPlastic", { s = "Ball", lamp = "#ffc94f", lod = "fine" })
			end
		end
	else
		add("SignBoard", 0, 0, 0, w, h, face, if design == "neon" then "#17171d" else look.bg, set.m)
		if design == "painted" then
			edge = 0.7
			for _, e in { -1, 1 } do
				add("SignLine", 0, e * (h / 2 - 0.28), face, w - 0.56, 0.09, 0.03, ink, "Metal", { lod = "fine" })
				add("SignLine", e * (w / 2 - 0.28), 0, face, 0.09, h - 0.65, 0.03, ink, "Metal", { lod = "fine" })
			end
		elseif design == "neon" then
			ink, lamp, lm, edge = ShopSigns.tube(look.tc, look.bg), nil, "Neon", 0.6
			for _, e in { -1, 1 } do
				add("Tube", 0, e * (h / 2 - 0.2), face, w - 0.6, 0.12, 0.12, ink, "Neon")
			end
		elseif design == "wood" then
			lm = "Wood"
		end
	end

	-- The badge or symbol, a square at the left; the words have what's left of the board.
	local tall, left = h - edge * 2, -w / 2 + edge + h * 0.14
	local right, square = w / 2 - edge - h * 0.14, nil :: any
	local sym = if not mark and look.symbol and look.symbol ~= "none" then ShopSigns.symbol(look.symbol, 1, 0.16, ink, lm) else nil
	if mark or sym then
		local size = math.min(tall * 0.86, w * 0.25)
		square = { x = left + size / 2, y = 0, size = size, out = face }
		left += size + tall * 0.16
	end

	local name = ShopSigns.fold(look.name)
	name = string.gsub(string.gsub(name, "%s+", " "), "^ ?(.-) ?$", "%1")
	name = if set.caps then string.upper(name) else ShopSigns.title(name)
	local font, track, known = set.font, set.track, name ~= ""
	for ch in string.gmatch(name, utf8.charpattern) do
		known = known and Letters[font][ch] ~= nil
	end
	local wide = right - left
	if known then
		-- One line, or two split at the space that lets the letters stand tallest.
		local best, lines = 0, {} :: { string }
		local function try(set2: { string }, room: number)
			local foot, top, widest = 0, 1, 0
			for _, l in set2 do
				local a, b = ShopSigns.reach(font, l)
				foot, top, widest = math.min(foot, a), math.max(top, b), math.max(widest, ShopSigns.width(font, l, track))
			end
			local cap = math.min(tall * room / ((top - foot) * #set2 + 0.3 * (#set2 - 1)), wide / widest)
			if cap > best * (if #set2 > 1 then 1.15 else 1) then
				best, lines = cap, set2
			end
		end
		try({ name }, 0.72)
		for at in string.gmatch(name, "() ") do
			try({ string.sub(name, 1, at - 1), string.sub(name, at + 1) }, 0.86)
		end
		local foot, top, widest = 0, 1, 0
		for _, l in lines do
			local a, b = ShopSigns.reach(font, l)
			foot, top, widest = math.min(foot, a), math.max(top, b), math.max(widest, ShopSigns.width(font, l, track) * best)
		end
		-- (Badge and words sit in the middle of the board together.)
		if square then
			local slack = (wide - widest) / 2
			square.x += slack
			left += slack
			wide = widest
		end
		for i, l in lines do
			local y = ((#lines - 1) / 2 - (i - 1)) * (top - foot + 0.3) * best - (top + foot) / 2 * best
			local x = -ShopSigns.width(font, l, track) / 2
			for ch in string.gmatch(l, ".") do
				local g = Letters[font][ch]
				if g[4] > 0 then
					add("Letter", left + wide / 2 + (x + g[2] + g[4] / 2) * best, y + (g[3] + g[5] / 2) * best, face, g[4] * best, g[5] * best, set.d, ink, lm, { s = "Mesh", mesh = `letters:{font}:{string.byte(ch)}`, lamp = lamp })
				end
				x += g[1] + track
			end
		end
	elseif name ~= "" then
		add("SignText", left + wide / 2, 0, face, wide, tall * 0.8, 0.04, if design == "neon" then "#17171d" elseif design == "marquee" then "#fff6e0" else look.bg, "SmoothPlastic", { text = look.name, tc = ink, font = "BuilderSansExtraBold" })
	end
	if sym then
		sym.w, sym.h = sym.w * square.size, sym.h * square.size
		sym.x, sym.y, sym.out, sym.lamp = square.x, 0, face + sym.d / 2, lamp
		table.insert(out, sym)
	end
	return out, if mark then square else nil
end

-- The signs of the towns' shops outside the cities, each town its own: a surfboard with a script name
-- (Port Sol), a riveted plate of rusting steel under a row of bulbs (Cactus Junction), a carved board
-- with gold letters (the snow villages). o: { name, sub? (a smaller line), w, h (the most it may
-- take), bg, tc, icon? }. Pieces as ShopSigns.board's.
ShopSigns.TOWNS = {
	surf = { font = "pacifico", second = "josefin", track = 0, side = 0.13, m = "SmoothPlastic", lm = "SmoothPlastic" },
	rust = { font = "alfa", second = "josefin", track = 0.07, side = 0.07, caps = true, m = "Metal", lm = "Metal" },
	carved = { font = "playfair", second = "josefin", track = 0.05, side = 0.1, m = "Wood", lm = "Metal" },
} :: { [string]: any }
function ShopSigns.town(style: string, o: any): { any }
	local set = ShopSigns.TOWNS[style]
	local out: { any } = {}
	local function add(n: string, s: string, x: number, y: number, back: number, pw: number, ph: number, d: number, c: string, m: string, more: any?)
		local p: any = { n = n, s = s, x = x, y = y, out = back + d / 2, w = pw, h = ph, d = d, c = c, m = m, lod = "near" }
		for k, v in more or {} do
			p[k] = v
		end
		table.insert(out, p)
	end
	local one = if set.caps then string.upper(o.name) else ShopSigns.title(o.name)
	local two = if o.sub then string.upper(o.sub) else nil
	local says = o.name .. (if o.sub then " " .. o.sub else "") -- (what the board reads, for the tests)
	local h = o.h
	local foot, top = ShopSigns.reach(set.font, one)
	local wide1 = ShopSigns.width(set.font, one, set.track)
	local wide2 = if two then ShopSigns.width(set.second, two, 0.2) else 0
	-- (Heights in capitals of the name: the small line is 0.46 of one, 0.3 under it.)
	local all = top - foot + (if two then 0.24 + 0.46 else 0)
	local icon = if o.icon and Letters.icon[o.icon] then o.icon else nil
	local symbol = if icon then h * 0.5 else 0
	local gap = h * 0.16
	local room = o.w * (1 - set.side * 2) - (if icon then (symbol + gap) * 2 else 0)
	local cap = math.min(h * (if two then 0.74 else 0.62) / all, room / math.max(wide1, wide2 * 0.46))
	local words = math.max(wide1, wide2 * 0.46) * cap
	-- The board, no longer than its words want, the symbol at both ends.
	local w = math.min(o.w, (words + (if icon then (symbol + gap) * 2 else 0)) / (1 - set.side * 2))
	local face = 0.3
	if style == "surf" then
		add("SignBoard", "Mesh", 0, 0, 0, w, h, face, o.bg, set.m, { mesh = "letters:board:surf", says = says })
		add("SignRail", "Mesh", 0, 0, 0, w + 0.36, h + 0.36, face * 0.6, o.tc, set.m, { mesh = "letters:board:surf" })
		-- (The stringer: a seam down the board's middle, broken by the words.)
		local from, to = words / 2 + (if icon then symbol + gap * 1.6 else gap), w / 2 - 0.35
		if to - from > 0.5 then
			for _, e in { -1, 1 } do
				add("SignLine", "Block", e * (from + to) / 2, 0, face, to - from, 0.1, 0.03, o.tc, "SmoothPlastic", { lod = "fine" })
			end
		end
	elseif style == "rust" then
		add("SignRust", "Mesh", 0, 0, 0, w, h, face * 0.6, "#8a4b2a", "CorrodedMetal", { mesh = "letters:board:plate" })
		add("SignBoard", "Mesh", 0, 0, 0, w - 0.7, h - 0.7, face, o.bg, set.m, { mesh = "letters:board:plate", says = says })
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				add("SignBolt", "Ball", a * (w / 2 - h * 0.24), b * (h / 2 - h * 0.17), face - 0.12, 0.24, 0.24, 0.24, "#b08a5a", "Metal", { lod = "fine" })
			end
		end
		local n = math.max(5, math.floor(w / 1.5))
		for k = 0, n - 1 do
			add("SignBulb", "Ball", -w / 2 + h * 0.3 + k * (w - h * 0.6) / (n - 1), h / 2 + 0.12, 0.02, 0.32, 0.32, 0.32, "#ffe9bd", "SmoothPlastic", { lamp = "#ffb84d", lod = "fine" })
		end
	else
		add("SignRim", "Mesh", 0, 0, 0, w, h, face * 0.7, o.tc, "Metal", { mesh = "letters:board:plaque" })
		add("SignBoard", "Mesh", 0, 0, 0, w - 0.24, h - 0.24, face, o.bg, set.m, { mesh = "letters:board:plaque", says = says })
	end
	-- The words.
	local function line(font: string, text: string, size: number, track: number, y: number, d: number, lod: string?)
		local x = -ShopSigns.width(font, text, track) / 2
		for ch in string.gmatch(text, ".") do
			local g = Letters[font][ch]
			if g then
				if g[4] > 0 then
					add("Letter", "Mesh", (x + g[2] + g[4] / 2) * size, y + (g[3] + g[5] / 2) * size, face, g[4] * size, g[5] * size, d, o.tc, set.lm, { mesh = `letters:{font}:{string.byte(ch)}`, lamp = WARM, lod = lod or "near" })
				end
				x += g[1] + track
			end
		end
	end
	local base = all * cap / 2 - top * cap
	line(set.font, one, cap, set.track, base, 0.16)
	if two then
		line(set.second, two, cap * 0.46, 0.2, -all * cap / 2, 0.12)
	end
	if icon then
		for _, e in { -1, 1 } do
			local p = ShopSigns.symbol(icon, symbol, 0.12, o.tc, set.lm) :: any
			p.x, p.y, p.out, p.lamp = e * (words / 2 + gap + symbol / 2), 0, face + 0.06, WARM
			table.insert(out, p)
		end
	end
	return out
end

-- Puts a sign's pieces (as ShopSigns.board, town and panel give them) up in a frame where a piece at
-- ry looks toward -z: (a, y, b) is the sign's middle on the wall. put(piece, a, y, b).
function ShopSigns.hang(marks: { any }, a: number, y: number, b: number, ry: number, put: (any, number, number, number) -> ())
	local c, s = math.cos(ry), math.sin(ry)
	for _, q in marks do
		local p = table.clone(q)
		p.x, p.y, p.out = nil, nil, nil
		p.ry = if ry ~= 0 then ry else nil
		put(p, a - q.x * c - q.out * s, y + q.y, b + q.x * s - q.out * c)
	end
end

-- Hangs marks on a list of pieces that stand at (u, y, v), as the towns' builders keep them.
function ShopSigns.onto(out: { any }, marks: { any }, u: number, y: number, v: number, ry: number?)
	ShopSigns.hang(marks, u, y, v, ry or 0, function(p: any, a: number, py: number, b: number)
		p.u, p.y, p.v = a, py, b
		table.insert(out, p)
	end)
end

-- A small board with words (a piece with text, already in the list) in raised letters instead, on
-- both its faces if it's read from both.
function ShopSigns.carve(out: { any }, p: any, seed: number)
	local board, marks = ShopSigns.panel(p, seed)
	if not (board and marks) then
		return
	end
	for _, q in marks do
		q.s, q.lod = if q.mesh then "Mesh" else "Block", p.lod
		q.lamp = if p.glow then WARM else nil
	end
	local ry = p.ry or 0
	for _, turn in if p.both then { 0, math.pi } else { 0 } do
		local r = ry + turn
		ShopSigns.onto(out, marks, p.u - math.sin(r) * p.d / 2, p.y, p.v - math.cos(r) * p.d / 2, r)
	end
	p.says = p.text
	p.text, p.tc, p.font, p.glow, p.both = nil, nil, nil, nil, nil
end

-- o: the front's put, box and sizes (Storefront.front).
-- Trades whose hung symbol steams: a cup, a bowl, a basket.
local HOT: { [string]: boolean } = { tea = true, ramen = true, dimsum = true, chowder = true }

-- One shop in this many of those with neon has a tube on its way out.
ShopSigns.FAULTY = 0.16

-- The colour a shop's sign throws on the sidewalk, from its pieces (from the `from`th on): its tubes',
-- its lit box's, or its letters'. Nil for one that isn't lit.
function ShopSigns.light(pieces: { any }, from: number): string?
	local warm = nil
	for k = from, #pieces do
		local p = pieces[k]
		if p.tube or p.n == "MarqueeFace" then
			return p.lamp
		elseif p.lamp and (not warm or p.n == "Letter") then
			warm = p.lamp
		end
	end
	return warm
end

-- Does this shop shut for the small hours? Half of those nobody needs at three in the morning: never one
-- where people eat, play or sleep, and never one with a job to do in it (a bank, a jeweller). (shut: from midnight till the sky greys.)
local SHUTS: { [string]: boolean } = { boutique = true, gallery = true, shoes = true, optics = true, florist = true, books = true, herbal = true, vinyl = true }
function ShopSigns.shuts(kind: string, seed: number): boolean
	return SHUTS[kind] == true and hash(seed, 92) < 0.6
end
-- (phase: shared/Game/clock.dayPhase, 0.5 the middle of the night.)
function ShopSigns.late(phase: number): boolean
	return phase >= 0.5 and phase < 0.7
end

-- What a shop chalks up on the board it stands out on the sidewalk: a word big, a line small.
ShopSigns.CHALK = {
	tea = { { "Matcha", "FRESHLY WHISKED" }, { "Chai", "POT FOR TWO" }, { "Scones", "WARM ALL DAY" } },
	bagels = { { "Bagels", "HOT FROM SIX" }, { "Sourdough", "BAKED TODAY" }, { "Cinnamon", "ROLLS ARE OUT" } },
	bistro = { { "Soup", "OF THE DAY" }, { "Brunch", "ALL WEEKEND" }, { "Pancakes", "STACK OF FOUR" } },
	juice = { { "Mango", "SMOOTHIES" }, { "Ginger", "SHOTS" }, { "Melon", "ICE COLD" } },
	deli = { { "Pickles", "MADE HERE" }, { "Pastrami", "ON RYE" }, { "Soup", "AND A ROLL" } },
	ramen = { { "Miso", "HOT BOWLS" }, { "Gyoza", "SIX A PLATE" } },
	florist = { { "Peonies", "JUST IN" }, { "Tulips", "BY THE BUNCH" } },
	books = { { "Stories", "READ ALOUD" }, { "Comics", "NEW TODAY" } },
} :: { [string]: { { string } } }
-- (The door of a player's home upstairs is where these shops' boards would stand, shared/HomeTowers;
-- tools/check/cityfit.mjs finds any that isn't here. 647140: a quest's planter, giverclear.mjs.)
ShopSigns.NO_CHALK = { [521413] = true, [521226] = true, [468118] = true, [457241] = true, [521313] = true, [521314] = true, [647140] = true } :: { [number]: boolean }
local CHALKS = { "#ffd35c", "#ff9db0", "#8fe0c2", "#9fd0ff" }
-- A chalkboard on the sidewalk by the door: a slate in a wooden frame leaning on its back legs, the
-- special and the trade's symbol chalked on it. o: kind, seed, floor (the sidewalk's top), a, b (its
-- middle on the ground), turn (to the door), put (ShopSigns.dress's).
function ShopSigns.chalkboard(o: any)
	local list = ShopSigns.CHALK[o.kind]
	if not list or ShopSigns.NO_CHALK[o.seed] then
		return
	end
	local say = pick(list, o.seed, 94)
	local wood, ink = pick({ "#8a5a34", "#5d3b22", "#b98a55" }, o.seed, 95), pick(CHALKS, o.seed, 96)
	local W, H, lean, turn = 2.5, 3.7, 0.2, o.turn
	local sy, cy, sx, cx = math.sin(turn), math.cos(turn), math.sin(lean), math.cos(lean)
	-- A piece x across the board (right as it's read), y up it from its foot, out off its middle plane.
	local function on(p: any, x: number, y: number, out: number)
		local up, z = y * cx + out * sx, y * sx - out * cx - 0.75
		p.y, p.rx, p.ry, p.lod = o.floor + up, lean, turn, p.lod or "fine"
		o.put(p, o.a - x * cy + z * sy, o.b + x * sy + z * cy)
	end
	on({ n = "ChalkBoard", s = "Block", w = W, h = H - 0.4, d = 0.12, c = "#23282a", m = "Slate" }, 0, H / 2 + 0.17, 0) -- (its edges in the rails, not level with them)
	for _, e in { -1, 1 } do
		on({ n = "ChalkFrame", s = "Block", w = 0.2, h = H + 0.12, d = 0.24, c = wood, m = "Wood" }, e * (W / 2), H / 2 + 0.06, 0)
	end
	for _, y in { 0.4, H - 0.02 } do
		on({ n = "ChalkFrame", s = "Block", w = W, h = 0.2, d = 0.2, c = wood, m = "Wood" }, 0, y, 0)
	end
	-- (Its back: the same lean the other way, meeting it at the top.)
	local z = 0.38
	o.put({ n = "ChalkBack", s = "Block", y = o.floor + H / 2 * cx, w = W - 0.3, h = H - 0.1, d = 0.12, rx = -lean, ry = turn, c = wood, m = "Wood", lod = "fine" }, o.a + z * sy, o.b + z * cy)
	local function line(font: string, text: string, y: number, tall: number, track: number, c: string)
		local wide = ShopSigns.width(font, text, track)
		local cap = math.min(tall, (W - 0.55) / wide)
		local x = -wide / 2
		for ch in string.gmatch(text, ".") do
			local g = Letters[font][ch]
			if g[4] > 0 then
				on({ n = "ChalkLetter", s = "Mesh", mesh = `letters:{font}:{string.byte(ch)}`, w = g[4] * cap, h = g[5] * cap, d = 0.04, c = c, m = "SmoothPlastic" }, (x + g[2] + g[4] / 2) * cap, y + (g[3] + g[5] / 2) * cap, 0.08)
			end
			x += g[1] + track
		end
	end
	local p = ShopSigns.symbol(o.kind, 0.95, 0.04, "#f4f4ef")
	if p then
		p.n = "ChalkMark"
		on(p, 0, 2.85, 0.08)
	end
	line("pacifico", say[1], 1.5, 0.62, 0, ink)
	line("josefin", say[2], 0.72, 0.3, 0.1, "#f4f4ef")
end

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
					put({ n = "Letter", s = "Mesh", mesh = `letters:{font}:{string.byte(ch)}`, y = y + (g[3] + g[5] / 2) * cap, w = g[4] * cap, h = g[5] * cap, d = d, c = look.c, m = look.m or "SmoothPlastic", lamp = look.lamp or (if look.unlit then nil else WARM), tube = look.tube, lod = look.lod }, a - (x + g[2] + g[4] / 2) * cap, b - d / 2)
				end
				x += g[1] + track
			end
		end
		return cap, wide * cap
	end
	-- The rail behind capitals standing on an edge, near their tops: it ties them together (and holds up
	-- an apostrophe).
	local function rail(y: number, b: number, cap: number, wide: number, c: string)
		put({ n = "SignRail", s = "Block", y = y + cap * 0.8, w = wide - 0.1, h = 0.12, d = 0.12, c = c, m = "Metal", lod = "fine" }, 0, b + 0.04)
	end
	-- The name, with its smaller line under it when there is one, centred on (a, mid) in a space
	-- `tall` high and `most` wide.
	local function lockup(font: string, font2: string, a: number, mid: number, b: number, tall: number, most: number, look: any, look2: any?): number
		local one = look.case and look.case(head) or head
		if not tail then
			local cap = math.min(tall * (look.one or 0.62), most / ShopSigns.width(font, one, look.track or 0.06))
			local foot, top = ShopSigns.reach(font, one)
			cap = math.min(cap, tall * 0.84 / (top - foot))
			local _, w = words(one, font, a, floor + mid - (top + foot) / 2 * cap, b, cap, most, look)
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
		local p = ShopSigns.symbol(kind, size, d, c, m)
		if p then
			p.y = floor + mid
			for k, v in extra or {} do
				p[k] = v
			end
			put(p, a, b)
		end
	end
	-- A record shop's: a real record hung out on its edge, its label turning.
	local function record(c: string, iron: string)
		if o.side then
			return
		end
		local a = (if hash(seed, 40) < 0.5 then -1 else 1) * (o.W / 2 - o.pierW / 2)
		local b = o.front - 2.6
		local mid = o.bracket(a, b, 2.6, iron, "fine") - 1.6
		local function disc(n: string, w: number, dia: number, col: string, m: string, lod: string)
			put({ n = n, s = "Cylinder", y = floor + mid, w = w, h = dia, d = dia, c = col, m = m, lod = lod }, a, b)
		end
		disc("Record", 0.24, 3.2, "#121214", "SmoothPlastic", "near")
		disc("RecordGroove", 0.28, 2.5, "#26262b", "Metal", "fine")
		disc("RecordLabel", 0.38, 1.5, c, "SmoothPlastic", "fine")
		put({ n = "RecordBand", s = "Block", y = floor + mid, w = 0.42, h = 0.3, d = 1.3, c = "#f6f7f8", m = "SmoothPlastic", lod = "fine", live = "spin" }, a, b)
		disc("RecordHole", 0.46, 0.24, "#121214", "SmoothPlastic", "fine")
	end
	-- A round board hung out over the sidewalk with the trade's symbol on both sides.
	local function roundel(c: string, rim: string, ink: string, iron: string)
		if kind == "vinyl" and not o.look then
			record(rim, iron)
			return
		end
		if not Letters.icon[kind] or o.side then
			return -- (one to a shop: not on a corner shop's second front too)
		end
		local a = (if hash(seed, 40) < 0.5 then -1 else 1) * (o.W / 2 - o.pierW / 2)
		local b = o.front - 2.6
		local top = o.bracket(a, b, 2.6, iron)
		local mid = top - 1.55
		put({ n = "RoundRim", s = "Cylinder", y = floor + mid, w = 0.28, h = 3.1, d = 3.1, c = rim, m = "Metal", lod = "fine", live = if HOT[kind] then "steam" else nil }, a, b)
		put({ n = "RoundBoard", s = "Cylinder", y = floor + mid, w = 0.4, h = 2.75, d = 2.75, c = c, m = "SmoothPlastic", lod = "near" }, a, b)
		for _, sd in { -1, 1 } do
			symbol(a + sd * 0.24, mid, b, 1.65, 0.12, ink, if rim == ink then "Metal" else nil, { ry = sd * -math.pi / 2 })
		end
	end
	-- Lamps on curved necks over a painted board.
	local function goosenecks(w: number, c: string, plane: number?)
		local from = plane or o.front
		local n = math.max(2, math.floor(w / 6.5 + 0.5))
		for k = 0, n - 1 do
			local a = -w / 2 + (k + 0.5) * w / n
			box("SignNeck", a, H - 0.62, from - 1.15, 0.14, 0.14, 1.9, c, "Metal", { lod = "fine" })
			put({ n = "SignNeck", s = "Block", y = floor + H - 0.72, w = 0.14, h = 0.5, d = 0.14, c = c, m = "Metal", lod = "fine" }, a, from - 2.05)
			put({ n = "SignShade", s = "Cylinder", y = floor + H - 1.02, w = 0.32, h = 0.95, d = 0.95, rz = math.pi / 2, c = c, m = "Metal", lod = "fine" }, a, from - 2.05)
			put({ n = "SignBulb", s = "Cylinder", y = floor + H - 1.2, w = 0.1, h = 0.72, d = 0.72, rz = math.pi / 2, c = "#fff1d0", m = "SmoothPlastic", lamp = "#ffcf85", lod = "fine" }, a, from - 2.05)
		end
	end

	-- A thin line painted round a board's edge.
	local function frameLine(w: number, y0: number, h: number, b: number, c: string)
		for _, s in { -1, 1 } do
			box("SignLine", 0, y0 + h / 2 + s * (h / 2 - 0.28) - 0.04, b, w - 0.56, 0.09, 0.06, c, "Metal", { lod = "fine" })
			box("SignLine", s * (w / 2 - 0.28), y0 + 0.24, b, 0.09, h - 0.48, 0.06, c, "Metal", { lod = "fine" })
		end
	end
	-- A picture house's lit box, 1.5 deep, standing on the plane b: bulbs along its head and foot.
	local function marquee(w: number, y0: number, h: number, plane: number, rim: string)
		box("Marquee", 0, y0, plane - 0.75, w, h, 1.5, rim, "SmoothPlastic")
		box("MarqueeFace", 0, y0 + 0.5, plane - 1.5, w - 1, h - 1, 0.12, "#fff6e0", "SmoothPlastic", { lamp = "#ffecd0" })
		local n = math.floor(w / 1.5)
		for k = 0, n - 1 do
			for _, s in { 0.25, h - 0.25 } do
				put({ n = "MarqueeBulb", s = "Ball", y = floor + y0 + s, w = 0.34, h = 0.34, d = 0.34, c = "#fff0c4", m = "SmoothPlastic", lamp = "#ffc94f", lod = "fine" }, -w / 2 + (k + 0.5) * w / n, plane - 1.55)
			end
		end
	end

	-- Glass tube: its colour by day, neon after dark (client/SignLife has it stutter as it comes on).
	local function tubing(c: string, l: any): any
		l.c, l.lamp, l.tube = c, c, true
		return l
	end
	local most = math.min(o.inner - 3, 26)
	local function upper(s: string): string
		return string.upper(s)
	end

	if o.look then
		-- An owner's own sign: their name, colours and style, on any front.
		local look = o.look
		local ink, bg = look.tc, look.bg
		local y0, h, b = TOP + 0.5, 2.9, -o.fasciaOut
		if style == "modern" then
			-- (On the canopy's edge: back on the wall, the canopy hid its foot.)
			y0, h, b = TOP + 0.45, H - TOP - 0.6, -3.85
		elseif style == "stone" then
			y0, b = TOP + 0.35, -2.8
		elseif style == "market" then
			y0, b = TOP + 0.95, -1.4 -- (over and in front of the shutter box)
		elseif style == "granite" then
			y0, h, b = TOP + 0.97, 2.7, PRICES -- (standing on the prices along the canopy's edge)
		end
		local mid, name = y0 + h / 2, o.name
		local function line(font: string, text: string, tall: number, wide: number, track: number, plane: number, l: any)
			local cap = math.min(tall, wide / ShopSigns.width(font, text, track))
			l.track = track
			local foot, top = ShopSigns.reach(font, text)
			cap = math.min(cap, h * 0.8 / (top - foot))
			words(text, font, 0, floor + mid - (top + foot) / 2 * cap, plane, cap, wide, l)
		end
		local design = look.design or ShopSigns.DESIGN[style]
		if design == "painted" then
			local w = math.min(math.clamp(ShopSigns.width("playfair", ShopSigns.title(name), 0.05) * 1.5 + 5, 15, 30), o.inner - 1.2)
			box("SignBoard", 0, y0, b, w, h, 0.35, bg, "SmoothPlastic")
			frameLine(w, y0, h, b - 0.18, ink)
			line("playfair", ShopSigns.title(name), 1.5, w - 3, 0.05, b - 0.16, { c = ink, d = 0.16 })
			goosenecks(w, "#1b1b1b", math.min(o.front, b - 0.1))
		elseif design == "neon" then
			box("SignBoard", 0, y0, b, o.inner - 0.6, h, 0.35, "#17171d", "Metal")
			line("pacifico", ShopSigns.title(name), 1.9, most, 0, b - 0.3, tubing(ShopSigns.tube(ink, bg), { d = 0.16 }))
		elseif design == "marquee" then
			local w = math.min(math.clamp(ShopSigns.width("limelight", ShopSigns.title(name), 0.05) * 1.7 + 4, 15, 24), o.inner - 2)
			marquee(w, y0 - 0.1, h + 0.2, b, bg)
			mid = y0 + h / 2
			line("limelight", ShopSigns.title(name), 1.45, w - 2.6, 0.05, b - 1.56, { c = "#16161a", unlit = true, d = 0.14 })
		elseif design == "slim" then
			box("SignBoard", 0, y0, b, o.inner - 0.6, h, 0.35, bg, "SmoothPlastic")
			line("josefin", upper(name), 1.15, most, 0.34, b - 0.16, { c = ink, d = 0.16 })
		elseif design == "wood" then
			box("SignBoard", 0, y0, b, o.inner - 0.6, h, 0.35, bg, "WoodPlanks")
			line("alfa", upper(name), 1.6, most, 0.05, b - 0.16, { c = ink, m = "Wood", d = 0.3 })
		else
			box("SignFace", 0, y0, b, o.inner - 0.2, h, 0.4, bg, "Metal")
			line("poppins", upper(name), 1.7, most, 0.04, b - 0.2, { c = ink, d = 0.35 })
		end
		if look.symbol ~= "none" then
			kind = look.symbol or kind
			roundel(bg, ink, ink, "#1b1b1b")
		end
	elseif style == "modern" then
		-- Solid letters, lit after dark. Half the shops stand them along the edge of the steel canopy;
		-- the rest fix them to a slatted timber or dark metal face, the trade's symbol beside them.
		if hash(seed, 71) < 0.5 then
			local c = pick({ "#f6f7f8", "#f6f7f8", "#e0a63a", "#e5533d" }, seed, 72)
			local cap, wide = words(upper(o.name), "poppins", 0, floor + TOP + 0.47, -3.85, 2.05, if kind == "lobby" then most else most + 2, { c = c, d = 0.5, lamp = if c == "#f6f7f8" then "#ffe3b0" else c, track = 0.04 })
			rail(floor + TOP + 0.47, -3.85, cap, wide, "#1d2125")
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
			local lit = "#ffe3b0"
			local wide = lockup("poppins", "poppins", -1.5, y0 + h / 2, b - 0.2, h, most - 5, { c = ink, d = 0.3, lamp = lit, track = 0.04, one = 0.5, first = 0.44, second = 0.42, gap = 0.3 })
			symbol(-1.5 + wide / 2 + 1.9, y0 + h / 2, b - 0.35, 2.1, 0.3, ink, nil, { lamp = lit })
		end
	elseif style == "stone" or style == "granite" then
		-- Cast brass capitals fixed straight to the stone, lit softly after dark (on a broker's granite,
		-- standing on the prices along its canopy, which hid them from the street).
		local dark = style == "granite"
		local plane = if dark then PRICES else o.front + 0.2
		local look = { c = if dark then "#efcb72" else "#a5762c", m = "Metal", d = 0.3, track = 0.14, lamp = "#e8b04e" }
		if tail and ShopSigns.width("cinzel", upper(o.name), 0.14) * 1.1 > most then
			-- (Too long for one line of a good size.)
			look.one, look.first, look.second, look.gap, look.track2 = nil, 0.5, 0.46, 0.24, 0.3
			look.case = upper
			local wide = lockup("cinzel", "cinzel", 0, if dark then TOP + 2.35 else 13.1, plane, 2.9, most, look)
			if dark then
				-- (Two lines can't stand on the canopy's edge by themselves: a bronze plate behind them.)
				box("SignBoard", 0, TOP + 0.9, plane + 0.08, wide + 2, 2.9, 0.16, "#1c1815", "Metal")
			end
			return
		end
		local cap, wide = words(upper(o.name), "cinzel", 0, floor + (if dark then TOP + 0.97 else 12.2), plane, if dark then 1.9 else 1.6, most, look)
		if dark then
			rail(floor + TOP + 0.97, plane, cap, wide, "#2a2018")
		end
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
		frameLine(w, y0, h, b - 0.18, gilt)
		lockup(face, "josefin", 0, y0 + h / 2, b - 0.16, h, math.min(w - 3, 24), { c = gilt, d = 0.16, track = 0.05, one = 0.5, first = 0.46, second = 0.36, gap = 0.3 })
		goosenecks(w, "#1b1b1b")
		roundel(board, gilt, gilt, "#1b1b1b")
	elseif style == "neon" then
		-- One line of script in glass tube on black, and what it is in small white capitals.
		local tube = pick({ "#19d3f0", "#ff3da8", "#58e04a", "#ffb01f" }, seed, 5)
		local b = -o.fasciaOut
		local at = #(o.out or {})
		lockup("pacifico", "josefin", 0, (TOP + H) / 2, b - 0.2, 3.8, most, tubing(tube, { d = 0.16, track = 0, one = 0.66, first = 0.64, second = 0.3, gap = 0.55 }), { c = "#f3f3f6", d = 0.2, lamp = "#ffe9cf" })
		if o.out and hash(seed, 90) < ShopSigns.FAULTY then
			-- (One letter of the name, buzzing on and off.)
			local tubes = {}
			for k = at + 1, #o.out do
				if o.out[k].tube then
					table.insert(tubes, o.out[k])
				end
			end
			if #tubes > 2 then
				tubes[1 + math.floor(hash(seed, 91) * #tubes) % #tubes].live = "faulty"
			end
		end
		if kind == "vinyl" then
			record(tube, "#1b1b1b")
		end
	elseif style == "diner" then
		-- A picture-house marquee: a lit white face with black letters, bulbs all round it.
		local w, y0, h, deep = math.min(o.inner - 2, 24), TOP + 0.35, 3.3, 1.5
		local rim = pick({ "#c8202c", "#0f6f78", "#c8202c" }, seed, 77)
		local b = -o.fasciaOut - deep / 2
		marquee(w, y0, h, -o.fasciaOut, rim)
		lockup("limelight", "poppins", 0, y0 + h / 2, b - deep / 2 - 0.06, h - 1, w - 2.6, { c = "#16161a", unlit = true, d = 0.14, track = 0.05, one = 0.66, first = 0.56, second = 0.36, gap = 0.26 }, { c = rim, unlit = true, d = 0.14 })
	elseif style == "cafe" or style == "boutique" then
		-- Small, widely spaced letters with room round them, and a round symbol hung over the door's side.
		local gold = style == "boutique"
		local ink = if gold then "#d9ae4f" else "#f4f4f2"
		local metal = gold
		if o.contrast(ink, o.fascia) < 3 then
			-- (Gold on a gold front read as nothing.)
			ink, metal = if o.contrast("#1b1b1d", o.fascia) >= 4.5 then "#1b1b1d" else "#f4f4f2", false
		end
		-- (A long name's letters closer together rather than small.)
		local track = if ShopSigns.width("josefin", upper(head), 0.34) * 1.1 > most - 4 then 0.16 else 0.34
		words(upper(head), "josefin", 0, floor + 13.1, -o.fasciaOut + 0.38, 1.1, most - 4, { c = ink, m = if metal then "Metal" else nil, d = 0.16, track = track, lamp = if ink == "#1b1b1d" then WARM elseif metal then "#f0c060" else "#fff0d8" })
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
