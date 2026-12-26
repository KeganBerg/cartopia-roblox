-- shared/Interiors: every business on Meridian City's streets is furnished, inside its own walls.
return function(test)
	local Interiors = require("../src/shared/Interiors")
	local Metro = require("../src/shared/Metro")
	local IslandTown = require("../src/shared/IslandTown")
	local DesertTown = require("../src/shared/DesertTown")
	local SnowTown = require("../src/shared/SnowTown")

	-- (Cactus Junction's and Alpenglow Village's shops are each built once, in one place.)
	local ONE_OFF = { gasshop = true, diner = true, general = true, fondue = true, skirent = true, tickets = true, gear = true, bakery = true, inn = true, snowmart = true, lodgelobby = true, lodgedine = true, lodgelibrary = true, rescuehut = true, bathhouse = true, warmhut = true, summitcafe = true, halfway = true }
	-- (Laid out for the one width they're built at: checked at that.)
	local BUILT = {}
	for _, u in require("../src/shared/SnowSlopes").units() do
		BUILT[u.kind] = { u.w }
	end

	test("interiors: every kind is furnished, at every shop width", function()
		for _, kind in Interiors.ALL do
			assert(Interiors.KINDS[kind], `{kind} has no sign`)
			for _, W in BUILT[kind] or { 22, 30, 46, 60, 100 } do
				local pieces = Interiors.unit(kind, W, 12345)
				assert(#pieces > 30, `{kind} at {W} wide has only {#pieces} pieces`)
				-- (Cactus Junction's three are each built once, in one place, so they may carry more
				-- detail than the shop kinds repeated down every Meridian street.)
				local limit = if kind == "gasshop" or kind == "diner" or kind == "general" or kind == "snowmart" or string.find(kind, "^lodge") then 1100 elseif ONE_OFF[kind] then 800 else 450
				assert(#pieces < limit, `{kind} at {W} wide has {#pieces} pieces`)
				for _, p in pieces do
					assert(p.w > 0 and p.h > 0 and p.d > 0, `{kind}: {p.n} has no size`)
					-- Inside the shop: between its side walls, behind the glass, under the ceiling.
					local reach = math.max(p.w, p.d) / 2
					if p.s == "Block" and not p.ry and not p.rz then
						assert(math.abs(p.u) + p.w / 2 <= W / 2 + 0.05, `{kind} at {W}: {p.n} pokes through a side wall`)
						assert(p.v - p.d / 2 >= -0.05 and p.v + p.d / 2 <= Interiors.DEPTH + 0.05, `{kind} at {W}: {p.n} pokes out front or back`)
					else
						assert(math.abs(p.u) <= W / 2 + 0.05 and p.v >= -0.05 and p.v <= Interiors.DEPTH + 0.05, `{kind} at {W}: {p.n} outside the shop ({p.u}, {p.v}, {reach})`)
					end
					assert(p.y - p.h / 2 >= -0.05 or p.rz or p.ry, `{kind}: {p.n} sunk in the floor`)
					assert(p.y + p.h / 2 <= Interiors.HEIGHT + 0.05 or p.rz, `{kind}: {p.n} through the ceiling`)
				end
			end
		end
	end)

	test("interiors: the door is never blocked", function()
		for _, kind in Interiors.ALL do
			for _, W in { 22, 46, 80 } do
				for _, p in Interiors.unit(kind, W, 777) do
					if p.solid then
						local half = (if p.ry or p.rz then math.max(p.w, p.h, p.d) else p.w) / 2
						local dhalf = (if p.ry or p.rz then math.max(p.w, p.h, p.d) else p.d) / 2
						local inDoor = math.abs(p.u) - half < 3.5 and p.v - dhalf < 4
						assert(not inDoor or p.y - p.h / 2 > 7, `{kind} at {W}: {p.n} stands in the doorway`)
					end
				end
			end
		end
	end)

	test("interiors: every kind shows up in the city, Port Sol, Cactus Junction or Alpenglow, a sign over each door", function()
		local seen = {}
		local units = Metro.units()
		assert(#units > 1500, `only {#units} shops`)
		-- (Port Sol, on Mango Key, has the beach shops the city doesn't: surf, rentals and so on.)
		for _, u in IslandTown.units() do
			table.insert(units, u)
		end
		-- (Cactus Junction, in the Sundown Badlands: the mini mart, the diner, the general store.)
		for _, u in DesertTown.units() do
			table.insert(units, u)
		end
		-- (Alpenglow Village, in Snowcrest Peaks: the fondue cafe, ski rentals, ticket hall and so on.)
		for _, u in SnowTown.units() do
			table.insert(units, u)
		end
		-- (Its lodge, bathhouse and huts.)
		for _, u in require("../src/shared/SnowPlaces").units() do
			table.insert(units, u)
		end
		-- (Halfway Station and the Summit Cafe.)
		for _, u in require("../src/shared/SnowSlopes").units() do
			table.insert(units, u)
		end
		for _, u in units do
			seen[u.kind] = true
			assert(u.w >= 22, "a shop too narrow to walk round")
		end
		for _, kind in Interiors.ALL do
			assert(seen[kind], `no {kind} anywhere in the city`)
		end
	end)

	test("interiors: tall towers have a lobby with a clear way to the lifts", function()
		local lobbies = 0
		for _, u in Metro.units() do
			if u.kind == "lobby" then
				lobbies += 1
			end
		end
		assert(lobbies >= 20, `only {lobbies} tower lobbies in Meridian`)
		for _, W in { 22, 30, 46, 60 } do
			for _, p in Interiors.unit("lobby", W, 99) do
				-- Nothing solid stands in the aisle from the door to the lifts, except the turnstiles.
				if p.solid and p.n ~= "Turnstile" then
					assert(math.abs(p.u) - p.w / 2 >= 2.9 or p.y - p.h / 2 > 7, `lobby at {W}: {p.n} blocks the aisle`)
				end
			end
		end
	end)

	test("interiors: someone works in every business, and people have room to stand", function()
		for _, kind in Interiors.ALL do
			for _, W in BUILT[kind] or { 22, 46, 80 } do
				local pieces, spots = Interiors.unit(kind, W, 31)
				local staff = 0
				for _, sp in spots do
					if sp.role == "staff" then
						staff += 1
					end
					assert(math.abs(sp.a) <= W / 2 and sp.b >= 0 and sp.b <= Interiors.DEPTH, `{kind} at {W}: someone outside the shop`)
					if not sp.seat then
						for _, p in pieces do
							if p.solid and not p.ry and not p.rz and p.y - p.h / 2 < 5 then
								assert(not (math.abs(sp.a - p.u) < p.w / 2 + 0.5 and math.abs(sp.b - p.v) < p.d / 2 + 0.5), `{kind} at {W}: someone stands in {p.n}`)
							end
						end
					end
				end
				assert(staff >= 1, `nobody works in {kind} at {W}`)
				assert(#spots >= 3, `{kind} at {W}: only {#spots} people spots`)
			end
		end
	end)
end
