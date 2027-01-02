-- shared/ShopSigns: the signs hung out over the sidewalk, the brackets that hold them, and every
-- shop's letters.
return function(test)
	local Storefront = require("../src/shared/Storefront")
	local Interiors = require("../src/shared/Interiors")
	local ShopSigns = require("../src/shared/ShopSigns") :: any
	local Letters = require("../src/shared/Letters") :: any
	local Metro = require("../src/shared/Metro") :: any
	local Downtown = require("../src/shared/Downtown") :: any
	local Business = require("../src/shared/Business") :: any
	local ShopNames = require("../src/shared/ShopNames") :: any

	-- Every style of front that hangs out a sign, on a few shops of each.
	local fronts = {}
	do
		local count = {}
		for kind in Interiors.KINDS do
			for _, district in { "old", "harbour" } do
				for seed = 1, 60 do
					local style = Storefront.style(kind, seed, district)
					local hung = (style == "brick" or style == "timber" or style == "cafe" or style == "boutique" or style == "dock") and Letters.icon[kind]
					if hung and (count[style] or 0) < 6 then
						count[style] = (count[style] or 0) + 1
						local pieces = {}
						Storefront.front(pieces, { face = { 0, -1 }, theta = 0, front = { 0, 0 }, w = 28, seed = seed, kind = kind, district = district }, 0)
						table.insert(fronts, { style = style, pieces = pieces })
					end
				end
			end
		end
	end

	local function find(pieces, name)
		for _, p in pieces do
			if p.n == name then
				return p
			end
		end
		return nil
	end
	-- Is (u, y, v) inside an unturned block?
	local function inside(p, u, y, v)
		return math.abs(u - p.u) < p.w / 2 and math.abs(y - p.y) < p.h / 2 and math.abs(v - p.v) < p.d / 2
	end

	test("shop signs: each city shop throws one light on its own sidewalk, and only quiet shops shut late", function()
		for i, u in Metro.units() do
			if i % 9 == 0 then
				local pieces, lights = {}, 0
				Storefront.front(pieces, { face = { 0, -1 }, theta = 0, front = { 0, 0 }, w = u.w, seed = u.seed, kind = u.kind, district = u.district, nth = u.nth }, 0)
				for _, p in pieces do
					if p.signGlow then
						lights += 1
						assert(p.signGlow.v == -7 and p.signGlow.u == 0 and p.lod ~= "fine", "in the middle of the sidewalk")
					end
				end
				assert(lights == 1, `{u.name}: {lights} lights`)
			end
		end
		for seed = 1, 200 do
			for _, kind in { "tea", "burgers", "hotel", "bank", "games", "pharmacy" } do
				assert(not ShopSigns.shuts(kind, seed), `{kind} never shuts`)
			end
		end
		assert(ShopSigns.late(0.55) and not ShopSigns.late(0.3) and not ShopSigns.late(0.9), "shut in the small hours only")
		local _, open = ShopSigns.panel({ n = "OpenSign", text = "OPEN", w = 3, h = 1.2, d = 0.1 }, 3)
		local _, closed = ShopSigns.panel({ n = "OpenSign", text = "OPEN", w = 3, h = 1.2, d = 0.1 }, 3, true)
		assert(#closed == #open + 2, "CLOSED has two letters more")
	end)

	test("shop signs: in Highvale the sign's light and the chalkboards sit on its own, lower sidewalk", function()
		local lights, frames = 0, 0
		for _, s in Downtown.spots(require("../src/shared/Landscape") :: any, "summer") do
			for _, p in s.pieces do
				if p.signGlow then
					lights += 1
					assert(math.abs(p.signGlow.y - 0.6) < 0.001, `a light {p.signGlow.y} up, not on the sidewalk at 0.6`)
				elseif p.n == "ChalkBoard" then
					frames += 1
				end
			end
		end
		assert(lights > 50 and frames > 5, `{lights} lights, {frames} chalkboards`)
	end)

	test("shop signs: a chalkboard stands by the door, clear of it and of everything else out there", function()
		local boards = 0
		for _, u in Metro.units() do
			if ShopSigns.CHALK[u.kind] then
				local pieces = {}
				Storefront.front(pieces, { face = { 0, -1 }, theta = 0, front = { 0, 0 }, w = u.w, seed = u.seed, kind = u.kind, district = u.district, nth = u.nth }, 0)
				local board = find(pieces, "ChalkBoard")
				if board then
					boards += 1
					assert(math.abs(board.u) - board.w / 2 > 3.5 and math.abs(board.u) + 1.3 < u.w / 2, `{u.name}: in the doorway, or past the shop`)
					for _, p in pieces do
						if string.sub(p.n, 1, 5) == "Chalk" then
							assert(p.y - p.h / 2 > 0.3 and p.v > -4.2 and p.v < -1, `{u.name}: {p.n} off the sidewalk`)
						else
							assert(p.y > 4.6 or math.abs(p.u - board.u) > p.w / 2 + 1.3 or math.abs(p.v + 2.4) > p.d / 2 + 1.1, `{u.name}: {p.n} in the chalkboard's way`)
						end
					end
				end
			end
		end
		assert(boards > 200, `{boards} chalkboards`)
		for kind, list in ShopSigns.CHALK do
			for _, say in list do
				for ch in string.gmatch(say[1], ".") do
					assert(Letters.pacifico[ch], `{kind}: no {ch}`)
				end
				for ch in string.gmatch(say[2], ".") do
					assert(Letters.josefin[ch], `{kind}: no {ch}`)
				end
			end
		end
	end)

	test("shop signs: every style that hangs one out is looked at", function()
		local seen = {}
		for _, f in fronts do
			seen[f.style] = true
		end
		for _, style in { "brick", "timber", "cafe", "boutique", "dock" } do
			assert(seen[style], `no {style} front with a hung sign`)
		end
	end)

	test("shop signs: a bracket's strut runs whole from its plate to its arm, through nothing else", function()
		for _, f in fronts do
			local strut, plate, arm = find(f.pieces, "BracketStrut"), find(f.pieces, "BracketPlate"), find(f.pieces, "Bracket")
			assert(strut and plate and arm, `{f.style}: no bracket`)
			local c, s = math.cos(strut.rx), math.sin(strut.rx)
			local function at(k) -- k: -1 its head, out over the street; 1 its foot
				return strut.u, strut.y - s * strut.d / 2 * k, strut.v + c * strut.d / 2 * k
			end
			assert(inside(plate, at(1)), `{f.style}: the strut's foot is off its plate`)
			assert(inside(arm, at(-1)), `{f.style}: the strut's head is off its arm`)
			for i = -20, 20 do
				local u, y, v = at(i / 20)
				for _, p in f.pieces do
					if p.s == "Block" and not p.rx and not p.ry and string.sub(p.n, 1, 7) ~= "Bracket" then
						assert(not inside(p, u, y, v), `{f.style}: the strut runs through the {p.n}`)
					end
				end
			end
		end
	end)

	test("shop signs: sign and bracket hang clear under the cornice and the wall above", function()
		for _, f in fronts do
			local cornice = find(f.pieces, "Cornice")
			local under = if cornice then cornice.y - cornice.h / 2 else Storefront.HEIGHT
			for _, p in f.pieces do
				if string.sub(p.n, 1, 7) == "Bracket" or p.n == "RoundBoard" or p.n == "RoundRim" then
					local half = if p.rx then (math.abs(math.sin(p.rx)) * p.d + math.cos(p.rx) * p.h) / 2 else p.h / 2
					assert(p.y + half <= under + 1e-6, `{f.style}: {p.n} runs up into what's over it`)
					assert(p.y - half > 9, `{f.style}: {p.n} hangs too low over the sidewalk`)
				end
			end
		end
	end)

	-- A sign's letters on one front (ShopSigns' local frame): { left, right, foot, top, out } of each.
	local function letters(pieces)
		local out = {}
		for _, p in pieces do
			if p.n == "Letter" and p.sign and not (p.ry and math.abs(p.ry) > 1) then
				table.insert(out, { l = p.u - p.w / 2, r = p.u + p.w / 2, b = p.y - p.h / 2, t = p.y + p.h / 2, v = p.v, d = p.d, p = p })
			end
		end
		return out
	end
	local function flat(u, look)
		local pieces = {}
		Storefront.front(pieces, { face = { 0, -1 }, theta = 0, front = { 0, 0 }, w = u.w, seed = u.seed, kind = u.kind, district = u.district, nth = u.nth, look = look }, 0)
		return pieces
	end
	local function fits(u, pieces, what, chars, least)
		local list = letters(pieces)
		assert(#list == chars, `{what}: {#list} letters for {chars}`)
		local big = 0
		for _, q in list do
			assert(math.max(-q.l, q.r) <= u.w / 2 - 1, `{what}: runs off its front`)
			assert(q.b >= 11.5 and q.t <= 15.6, `{what}: a letter from {q.b} to {q.t}`)
			big = math.max(big, q.t - q.b)
			-- Nothing of the front stands over it (in front of a letter's face, by more than a lamp).
			for _, p in pieces do
				if p.s == "Block" and not p.rx and not (p.ry and math.abs(p.ry) > 1e-3) and p.t == nil and p.n ~= "SignNeck" then
					local hide = p.v - p.d / 2 < q.v - q.d / 2 - 0.02 and math.min(p.u + p.w / 2, q.r) - math.max(p.u - p.w / 2, q.l) > 0.02 and math.min(p.y + p.h / 2, q.t) - math.max(p.y - p.h / 2, q.b) > 0.02
					assert(not hide, `{what}: the {p.n} hides a letter`)
				end
			end
		end
		assert(big >= (least or 0.75), `{what}: letters only {big} high`)
	end
	local function fitAll(list)
		local bad = {}
		for _, one in list do
			local ok, err = pcall(fits, table.unpack(one))
			if not ok then
				table.insert(bad, (string.gsub(tostring(err), "^.-:%d+: ", "")))
			end
		end
		assert(#bad == 0, `{#bad} of {#list} signs:\n       ` .. table.concat(bad, "\n       ", 1, math.min(#bad, 12)))
	end
	local function count(name)
		return #string.gsub(name, " ", "")
	end

	test("shop signs: every shop's whole name is on its front, big enough, inside it and uncovered", function()
		local all = {}
		for _, list in { Metro.units(), Downtown.units(require("../src/shared/Landscape")), Metro.corners() } do
			for _, u in list do
				table.insert(all, { u, flat(u), `{u.name} ({Storefront.style(u.kind, u.seed, u.district)})`, count(Storefront.name(u.kind, u.seed, u.nth)) })
			end
		end
		assert(#all > 1000, `only {#all} shops`)
		fitAll(all)
	end)

	test("shop signs: a big and a small line together are the whole name", function()
		for kind, patterns in ShopNames.PATTERNS do
			for _, p in patterns do
				for _, w in p[2] do
					local name = string.gsub(p[1], "%%", (string.gsub(w, "%%", "%%%%")))
					local head, tail = ShopSigns.split(kind, name)
					assert(name == (if tail then `{head} {tail}` else head), `{name}: {head} / {tail}`)
				end
			end
		end
	end)

	test("shop signs: an owner's name fits every style on every front, in letters that read", function()
		local fronts2 = {}
		for _, u in Metro.units() do
			local style = Storefront.style(u.kind, u.seed, u.district)
			if u.w >= 22 and not fronts2[style] then
				fronts2[style] = u
			end
		end
		local all = {}
		for style, u in fronts2 do
			for _, design in { "raised", "painted", "neon", "marquee", "slim", "wood" } do
				for _, name in { "A", "WWWWWWWWWWWWWWWWWW", "Jiggy's Grill & Co", "KEGAN'S CAFE", "9-5!" } do
					table.insert(all, { u, flat(u, { name = name, design = design, tc = "#ffffff", bg = "#1e5bd8" }), `{name} as {design} on {style}`, count(name), 0.5 })
				end
			end
		end
		fitAll(all)
		for _, c in Business.COLORS do
			assert(Storefront.contrast(c.tc, c.bg) >= 3, `{c.id}: {c.tc} on {c.bg}`)
		end
		for font, set in Letters do
			if font ~= "icon" and font ~= "board" then
				for ch in string.gmatch("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789&'-.! ", ".") do
					assert(set[ch], `{font} has no "{ch}"`)
				end
			end
		end
	end)

	test("shop signs: the signs inside a shop are lettered inside their boards, OPEN among them", function()
		local boards, left = 0, 0
		for kind in Interiors.KINDS do
			for _, w in { 23, 42 } do
				local ok, pieces = pcall(Interiors.unit, kind, w, 777)
				for _, p in if ok then pieces else {} do
					if p.text then
						local board, marks = ShopSigns.panel(p, 777)
						assert(board or p.n ~= "OpenSign", `{kind}: OPEN isn't lettered`)
						if board then
							boards += 1
							assert(board.text == nil, "both lettered and written on")
							for _, q in marks do
								assert(math.abs(q.x) + q.w / 2 <= p.w / 2 and math.abs(q.y) + q.h / 2 <= p.h / 2, `{kind}: {p.text} runs off its board`)
							end
						else
							left += 1
						end
					end
				end
			end
		end
		assert(boards > left, `only {boards} boards lettered, {left} left as text`)
	end)

	test("shop signs: a sign for any wall keeps every name inside its board, or writes all of it flat", function()
		assert(ShopSigns.fold("Éclair Señor Łódź") == "Eclair Senor Lodz", ShopSigns.fold("Éclair Señor Łódź"))
		assert(ShopSigns.fold("E\u{0301}lan") == "Elan", "a mark typed on its own")
		for design in ShopSigns.BOARD do
			for _, size in { { 40, 7 }, { 24, 3 } } do
				local w, h = size[1], size[2]
				for _, name in { "Ace", "MIDNIGHT RACING COLLECTI", "WWWWWWWWWWWWWWWWWWWWWWWW", "Équipe Señor Gypsy Jag's", "Гонщики", "夜の峠 Crew" } do
					for _, mark in { true, false } do
						local out, sq = ShopSigns.board({ name = name, tc = "#ffffff", bg = "#1f3b34", design = design, symbol = "cafe" }, w, h, mark)
						assert((sq ~= nil) == mark, "the badge's square")
						local letters, flat, lo = 0, 0, math.huge
						for _, p in out do
							assert(math.abs(p.x) + p.w / 2 <= w / 2 + 0.01 and math.abs(p.y) + p.h / 2 <= h / 2 + 0.01, `{design}: {name}: {p.n} runs off the board`)
							if p.n == "Letter" then
								letters += 1
								lo = math.min(lo, p.x - p.w / 2)
							elseif p.text then
								flat += 1
								lo = math.min(lo, p.x - p.w / 2)
								assert(p.text == name, "the whole name")
							end
						end
						local plain = ShopSigns.fold(name)
						if string.find(plain, "[\x80-\xFF]") then
							assert(flat == 1 and letters == 0, `{name}: not written flat`)
						else
							assert(flat == 0 and letters == #string.gsub(plain, " ", ""), `{design}: {name}: {letters} letters`)
						end
						assert(not sq or sq.x + sq.size / 2 < lo, `{design}: {name}: words over the badge`)
						assert(not sq or sq.x - sq.size / 2 > -w / 2, "badge off the board")
					end
				end
			end
		end
	end)

	test("shop signs: the towns' signs keep their words and symbols on the board, clear of each other", function()
		for style in ShopSigns.TOWNS do
			for _, n in { { "TIKI BOOKS" }, { "REEL DEAL", "BAIT AND TACKLE" }, { "THE SALTY PELICAN" }, { "SLEEPY MARMOT INN" }, { "ISLAND", "RENTALS" }, { "PRICKLY PETE'S" } } do
				local out = ShopSigns.town(style, { name = n[1], sub = n[2], icon = "tea", w = 23, h = 3, bg = "#123456", tc = "#ffffff" })
				local w, letters, l, r, sl, sr = 0, 0, math.huge, -math.huge, -math.huge, math.huge
				for _, p in out do
					if p.n == "SignBoard" then
						w = p.w
					end
				end
				for _, p in out do
					assert(math.abs(p.x) + p.w / 2 <= 23 / 2 + 0.2, `{style}: {p.n} too wide`)
					if p.n == "Letter" then
						letters += 1
						l, r = math.min(l, p.x - p.w / 2), math.max(r, p.x + p.w / 2)
						assert(math.abs(p.y) + p.h / 2 < 1.4, `{style}: {n[1]}: a letter off the board`)
					elseif p.n == "TradeSymbol" then
						assert(math.abs(p.x) + p.w / 2 < w / 2 * 0.95, `{style}: {n[1]}: the symbol off the board`)
						if p.x < 0 then
							sl = p.x + p.w / 2
						else
							sr = p.x - p.w / 2
						end
					end
				end
				assert(letters == #string.gsub(n[1] .. (n[2] or ""), " ", ""), `{style}: {n[1]}: {letters} letters`)
				assert(sl < l and sr > r, `{style}: {n[1]}: a symbol over the words`)
			end
		end
	end)

	test("shop signs: every town shop wears one, with every word of its name", function()
		local Island, Desert, Snow = (require :: any)("../src/shared/IslandTown"), (require :: any)("../src/shared/DesertTown"), (require :: any)("../src/shared/SnowTown")
		for _, shop in Island.SHOPS do
			local s = Island.SIGNS[shop.name]
			assert(s and s[1] .. (if s[2] then " " .. s[2] else "") == shop.name, `{shop.name}'s sign`)
			assert(Letters.icon[s[3]], `{shop.name}'s symbol`)
		end
		for _, list in { Desert.SHOPS, Snow.SHOPS } do
			for _, shop in list do
				assert(Letters.icon[shop.kind], `{shop.name} ({shop.kind}) has no symbol`)
			end
		end
	end)
end
