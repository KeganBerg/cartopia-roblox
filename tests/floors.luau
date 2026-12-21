-- shared/Floors: the tall towers' floors over the lobbies, ridden to by lift (client/Lifts).
return function(test)
	local Floors = require("../src/shared/Floors")
	local Metro = require("../src/shared/Metro")
	local Downtown = require("../src/shared/Downtown")
	local Landscape = require("../src/shared/Landscape")

	local function towers()
		local all = Metro.lobbies()
		for _, t in Downtown.lobbies(Landscape) do
			table.insert(all, t)
		end
		return all
	end

	test("floors: every lobby has a tower with floors and a roof, inside its walls", function()
		local all = towers()
		assert(#all >= 100, `only {#all} towers with lobbies`)
		local kinds = {}
		local total = 0
		for _, t in all do
			assert(t.top > t.base + 40, "a lobby under a short tower")
			local list = Floors.plan(t, t.unit.seed)
			assert(#list >= 2, `a tower with only {#list} floors`)
			total += #list
			assert(list[#list].kind == "roof" and math.abs(list[#list].y - (t.top + 0.15)) < 1e-6, "no roof on top (its deck 0.15 over the tower's top)")
			local last = -math.huge
			for _, f in list do
				kinds[f.kind] = true
				assert(f.y > last, "floors out of order")
				last = f.y
				assert(f.y >= t.base and f.y <= t.top + 0.15, "a floor outside its tower")
				if f.kind ~= "roof" then
					assert(f.y + Floors.H <= t.top, "a floor through the roof")
				end
				-- Inside a segment's footprint, clear of its faces.
				local inside = false
				for _, s in t.segs do
					-- (A home tower's home storeys are its whole top block: their glass is its faces.)
					local inset = if f.homes and f.kind ~= "roof" then 0 elseif f.kind == "roof" then 1 else Floors.INSET
					if f.y >= s[1] - 0.01 and f.y <= s[2] + (if f.kind == "roof" then 0.16 else 0.01) and f.W <= s[5] - 2 * inset + 0.01 and f.D <= s[6] - 2 * inset + 0.01 then
						inside = true
					end
				end
				assert(inside, `floor {f.label} pokes out of its tower`)
			end
		end
		for kind in Floors.KINDS do
			assert(kinds[kind], `no {kind} floor anywhere`)
		end
		assert(total / #all >= 8, `only {total / #all} floors a tower on average`)
	end)

	test("floors: each floor furnished, inside its room, the way out of the lift clear", function()
		for kind in Floors.KINDS do
			for _, size in { { 50, 50 }, { 64, 52 }, { 140, 140 } } do
				local f = { label = "9", name = "x", kind = kind, y = 0, x = 0, z = 0, yaw = 0, W = size[1], D = size[2], seed = 4242 }
				local pieces = Floors.room(f)
				assert(#pieces < 900, `{kind} {size[1]}x{size[2]}: {#pieces} pieces`)
				local calls = 0
				for _, p in pieces do
					assert(p.w > 0 and p.h > 0 and p.d > 0, `{kind}: {p.n} has no size`)
					assert(math.abs(p.u) <= f.W / 2 + 0.05 and math.abs(p.v) <= f.D / 2 + 0.05, `{kind}: {p.n} outside the floor`)
					if p.n == "LiftCall" then
						calls += 1
					end
					-- Nothing solid where you step out of the lift (in front of the doors; the ceiling is overhead).
					if p.solid and p.n ~= "Floor" and p.n ~= "Core" and p.y < 7 and p.h > 0.3 then
						local hw, hd = p.w / 2, p.d / 2
						if (p.ry and p.ry % math.pi ~= 0) or p.rz then
							hw, hd = math.max(p.w, p.h, p.d) / 2, math.max(p.w, p.h, p.d) / 2
						end
						local a, b = Floors.SPAWN[1], Floors.SPAWN[2]
						assert(not (math.abs(p.u - a) < hw + 2 and math.abs(p.v - b) < hd + 3), `{kind}: {p.n} blocks the lift`)
					end
				end
				assert(calls == 1, "no lift call panel")
				if kind ~= "roof" then
					assert(#pieces > (if size[1] >= 60 then 95 else 80), `{kind} {size[1]}x{size[2]} has only {#pieces} pieces`)
				end
			end
		end
	end)

	test("floors: apartment storeys are separate flats behind shut doors, one show home, nobody inside", function()
		for _, kind in { "apartments", "lofts" } do
			for _, size in { { 140, 140 }, { 150, 112 }, { 112, 150 } } do
				local f = { label = "9", name = "x", kind = kind, y = 0, x = 0, z = 0, yaw = 0, W = size[1], D = size[2], seed = 77 }
				local pieces, people = Floors.room(f)
				local doors, shows, walls = 0, 0, 0
				for _, p in pieces do
					assert(p.m ~= "Fabric", `{kind}: {p.n} in {p.m}`)
					doors += if p.n == "FlatDoor" then 1 else 0
					walls += if p.n == "FlatWall" then 1 else 0
					shows += if p.n == "FlatPlate" and p.text == "SHOW HOME" then 1 else 0
				end
				assert(doors >= 3 and walls >= 3 * (doors + 1), `{kind} {size[1]}x{size[2]}: {doors} doors, {walls} walls`)
				assert(shows == 1, `{kind}: {shows} show homes`)
				assert(#people == 0, `{kind}: people in private flats`)
			end
		end
		-- A floor too shallow for two rows of flats is planned as offices instead.
		assert(Floors.flatsTier(140, 60) == nil and Floors.flatsTier(140, 92) == "loft" and Floors.flatsTier(110, 140) == "apartment")
	end)

	test("roofs: every tower's roof reaches its edge, a parapet round it, the sign clear of the eave", function()
		local Rooftops = require("../src/shared/Rooftops")
		local most = 0
		for _, t in towers() do
			local plan = Floors.plan(t, t.unit.seed)
			local f = plan[#plan]
			local s = t.segs[#t.segs]
			-- (Right to the tower's edge, a stud in: no roof stops partway across.)
			assert(math.abs(f.W - (s[5] - 2)) < 0.01 and math.abs(f.D - (s[6] - 2)) < 0.01, `roof {f.W}x{f.D} on a {s[5]}x{s[6]} top`)
			local pieces = Floors.room(f)
			most = math.max(most, #pieces)
			assert(#pieces < 950, `roof {f.W}x{f.D}: {#pieces} pieces`)
			local parapet, sign, fascia, tower = 0, nil, nil, false
			for _, p in pieces do
				if p.n == "Parapet" then
					parapet += 1
				elseif p.n == "FloorSign" then
					sign = p
				elseif p.n == "HutFascia" then
					fascia = p
				elseif p.n == "WaterTank" then
					tower = true
				end
				-- Everything on the roof stands inside its parapet.
				assert(math.abs(p.u) <= f.W / 2 + 0.05 and math.abs(p.v) <= f.D / 2 + 0.05, `{p.n} off the roof`)
				local up = if p.s == "Cylinder" and p.rz and math.abs(p.rz - math.pi / 2) < 0.01 then p.w else p.h
				if not p.rz or up == p.w then
					assert(p.y - up / 2 >= -0.61, `{p.n} sunk into the roof`)
				end
			end
			assert(parapet == 4, "no parapet")
			assert(sign and sign.text == "ROOFTOP", "no sign")
			assert(fascia and sign.y + sign.h / 2 <= fascia.y - fascia.h / 2 + 0.01, "the sign runs into the eave")
			assert(sign.y - sign.h / 2 >= 8.6, "the sign over the doors")
			if f.W >= 90 and f.D >= 90 then
				assert(tower, `a {f.W}x{f.D} roof with no water tower`)
			end
		end
		assert(most > 300, "roofs barely dressed")
		-- The hut is tall enough for a 5-stud avatar to walk out under its canopy.
		assert(Rooftops.HUT_H >= 12)
	end)

	test("floors: no two neighbouring towers' plans are the same", function()
		local all = towers()
		local seen, same = {}, 0
		for _, t in all do
			local key = {}
			for _, f in Floors.plan(t, t.unit.seed) do
				table.insert(key, f.kind)
			end
			local k = table.concat(key, ",")
			if seen[k] then
				same += 1
			end
			seen[k] = true
		end
		assert(same < #all / 10, `{same} towers share a plan`)
	end)
end
