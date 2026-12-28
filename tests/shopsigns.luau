-- shared/Storefront: the signs hung out over the sidewalk, and the brackets that hold them.
return function(test)
	local Storefront = require("../src/shared/Storefront")
	local Interiors = require("../src/shared/Interiors")

	-- Every style of front that hangs out a sign, on a few shops of each.
	local fronts = {}
	do
		local count = {}
		for kind in Interiors.KINDS do
			for _, district in { "old", "harbour" } do
				for seed = 1, 60 do
					local style = Storefront.style(kind, seed, district)
					local sign = Storefront.sign(kind, seed, style)
					if (sign.blade or sign.box) and (count[style] or 0) < 6 then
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

	test("shop signs: every style that hangs one out is looked at", function()
		local seen = {}
		for _, f in fronts do
			seen[f.style] = true
		end
		for _, style in { "brick", "cafe", "boutique", "dock", "diner" } do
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
				if string.sub(p.n, 1, 7) == "Bracket" or p.n == "BladeSign" or p.n == "SignBox" or p.n == "SignBoxRim" then
					local half = if p.rx then (math.abs(math.sin(p.rx)) * p.d + math.cos(p.rx) * p.h) / 2 else p.h / 2
					assert(p.y + half <= under + 1e-6, `{f.style}: {p.n} runs up into what's over it`)
					assert(p.y - half > 9, `{f.style}: {p.n} hangs too low over the sidewalk`)
				end
			end
		end
	end)
end
