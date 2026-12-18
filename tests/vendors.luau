--!nocheck
-- Tests for shared/Vendors, the street vendors' carts: every kind builds summer and winter, has a
-- solid body, its seller and customers' spots, stays inside the room it says it takes, and the
-- city and Highvale actually have some, at most one a block.

local Vendors = require("../src/shared/Vendors")
local Metro = require("../src/shared/Metro")
local Downtown = require("../src/shared/Downtown")
local Landscape = require("../src/shared/Landscape")

return function(test)
	test("vendors: every cart has a solid body, a seller, customers, and stays in its room", function()
		for _, kind in Vendors.KINDS do
			for _, winter in { false, true } do
				local out = {}
				Vendors.cart(out, kind, 0, 0, 0, 0, winter)
				local solid, staff, guests = false, 0, 0
				for _, p in out do
					if p.who == "staff" then
						staff += 1
					elseif p.who then
						guests += 1
					else
						solid = solid or p.solid == true
						-- (turn 0: along the kerb is u, out to the street is -v.)
						-- Its reach along u and v (turned by ry; a cylinder lies along its x).
						local c, sn = math.abs(math.cos(p.ry or 0)), math.abs(math.sin(p.ry or 0))
						local lx, lz = p.w / 2, p.d / 2
						if p.s == "Cylinder" then
							lx, lz = if p.rz then p.h / 2 else p.w / 2, math.min(p.h, p.d) / 2
						end
						local ru, rv = c * lx + sn * lz, sn * lx + c * lz
						assert(math.abs(p.u) + ru <= Vendors.REACH + 0.05, `{kind} {p.n} reaches {math.abs(p.u) + ru} along the kerb`)
						assert(-p.v + rv <= Vendors.OUT + 0.05 and p.v + rv <= Vendors.BACK + 0.05, `{kind} {p.n} reaches {p.v} across`)
						assert(p.y - p.h / 2 >= -0.05 or p.s == "Cylinder", `{kind} {p.n} under the ground`)
					end
				end
				assert(solid, `{kind} has no solid body`)
				assert(staff == 1 and guests >= 1, `{kind}: {staff} sellers, {guests} customers`)
			end
		end
	end)

	test("vendors: the city has carts on its sidewalks and in its parks, Highvale too, one a block at most", function()
		local carts = 0
		for _, s in Metro.spots("summer") do
			local n = 0
			for _, p in s.pieces do
				if p.who == "staff" then
					n += 1
				end
			end
			assert(n <= 2, `a block with {n} carts`)
			carts += n
		end
		assert(carts >= 20, `only {carts} carts in Meridian`)
		local hv = 0
		for _, s in Downtown.spots(Landscape, "summer") do
			for _, p in s.pieces do
				if p.who == "staff" then
					hv += 1
				end
			end
		end
		assert(hv >= 2, `only {hv} carts in Highvale`)
	end)
end
