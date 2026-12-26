-- The Comet Vault's loose things (shared/ValeProps): pins, flags, doors, ice.
return function(test)
	local Props = require("../src/shared/ValeProps")
	local Vale = require("../src/shared/Vale")
	local Caves = require("../src/shared/ValeCaves")

	local function named(list, n: string)
		local out = {}
		for _, p in list do
			if p.n == n then
				table.insert(out, p)
			end
		end
		return out
	end
	local function sound(list, what: string)
		assert(#list > 0, what)
		for _, p in list do
			assert(p.w > 0 and p.h > 0 and p.d > 0, `{what}: {p.n} has no size`)
			assert(math.abs(p.u) < 40 and math.abs(p.y) < 40 and math.abs(p.v) < 40, `{what}: {p.n} is far off`)
		end
	end

	test("vale props: each pin says its height, its picture stands proud of its face", function()
		for _, id in Vale.ORDER do
			local pin = Props.pin(id)
			sound(pin, id)
			assert(named(pin, "PinPlate")[1].text == `{Vale.PINS[id].height} M`, id)
			local face = named(pin, "PinFace")[1]
			local art = 0
			for _, p in pin do
				if p.n ~= "PinFace" and p.n ~= "PinRim" and p.n ~= "PinBead" and p.n ~= "PinPlate" then
					art += 1
					-- (The front is -v; the disc lies on its side, its thickness in w.)
					assert(p.v - p.d / 2 < face.v - face.w / 2, `{id}: {p.n} is sunk in the enamel`)
					assert(p.c ~= face.c or p.n == "PinFoot", `{id}: {p.n} can't be seen on its own colour`)
				end
			end
			assert(art >= 3, `{id} has a plain face`)
			-- (A socket's is the same pin, smaller all round.)
			local small = Props.pin(id, 0.52)
			assert(#small == #pin and math.abs(small[1].h - pin[1].h * 0.52) < 1e-6)
		end
	end)

	test("vale props: a flag passed looks different from one still to pass", function()
		local gold, green = named(Props.flag(false), "GoldFlagCloth"), named(Props.flag(true), "GoldFlagCloth")
		assert(#gold == 4 and #green == 4)
		for i, p in gold do
			assert(p.c ~= green[i].c and p.u == green[i].u)
		end
	end)

	test("vale props: the curtain shuts the tunnel's mouth, and fallen ice leaves a way by", function()
		local z0, z1, solid = math.huge, -math.huge, 0
		for _, p in named(Props.curtain(), "CurtainFold") do
			z0, z1 = math.min(z0, p.v - p.d / 2), math.max(z1, p.v + p.d / 2)
			solid += if p.solid then 1 else 0
			assert(p.y - p.w / 2 < 0.01, "hangs clear of the floor")
		end
		assert(z0 <= -13 and z1 >= 13 and solid == 14, `{z0} to {z1}`)
		for k, f in Caves.FALLS do
			local ice = Props.fall(f.size, k)
			sound(ice, "fall")
			local half = 0
			for _, p in ice do
				if p.solid then
					half = math.max(half, math.sqrt(p.w ^ 2 + p.d ^ 2) / 2)
				end
			end
			assert(half > 0, "nothing solid in it")
			local open = Caves.TUNNEL_HALF + math.abs(f.side) - half
			assert(open > 10, `fall {k} leaves {open} studs`)
		end
	end)

	test("vale props: the rest are whole", function()
		for _, k in { "mark", "streamer", "pole", "cellarDoor", "leverArm", "block" } do
			sound(Props[k](), k)
		end
		assert(#Props.spots() == 2 * #Vale.ORDER)
		for _, s in Props.spots() do
			sound(s.make(), s.kind)
		end
	end)
end
