--!strict
-- The tops of Velora's landmark towers, so the skyline has shapes of its own among the blocks
-- (Kegan, 2027-01-01: "towers their own shape"): a round glass drum tower, a tapered glass spire, a
-- stepped brick and stone top, a sunburst of steel arches and a top cut on a slant. client/Horizon
-- builds one on each roof in Crowns.BY, drawn from anywhere like the towers themselves. The towers
-- under them keep their shape: their floors, homes and lifts are fitted to it. (Up on such a roof,
-- client/Lifts hides the crown with everything else there, for the roof terrace.)

local Crowns = {}

-- Which crown a tower wears, by its lot's seed.
Crowns.BY = { [7551] = "round", [3731] = "taper", [3845] = "stepped", [8081] = "sunburst", [6071] = "slant" } :: { [number]: string }

-- A piece, from the middle of the roof's top: x, y, z its middle; w, h, d; s its shape; ry, rx, rz
-- its turn (yaw first, then pitch, then roll); lit: what it glows after dark (plain metal by day).
export type Piece = { s: string, x: number, y: number, z: number, w: number, h: number, d: number, c: string, m: string, ry: number?, rx: number?, rz: number?, lit: string? }

local STEEL, PALE, GLASS, DARK = "#8d979d", "#c3cacf", "#4f7f92", "#27343c"
local WARM, COOL = "#d98a2b", "#3f86c9"

-- The crown for a roof w by d, its building's wall (hex and material). low: fewer of the small parts.
-- And how high its tip is, where its red warning light goes.
function Crowns.pieces(kind: string, w: number, d: number, hex: string, wall: string, low: boolean?): ({ Piece }, number)
	local out: { Piece } = {}
	local tip = 0
	local function add(s: string, x: number, y: number, z: number, pw: number, h: number, pd: number, c: string, m: string, more: { [string]: any }?)
		local p: Piece = { s = s, x = x, y = y, z = z, w = pw, h = h, d = pd, c = c, m = m }
		for k, v in more or {} do
			(p :: any)[k] = v
		end
		table.insert(out, p)
	end
	local function block(y0: number, pw: number, h: number, pd: number, c: string, m: string, more: { [string]: any }?)
		add("Block", 0, y0 + h / 2, 0, pw, h, pd, c, m, more)
	end
	-- An upright drum, dia across.
	local function drum(y0: number, dia: number, h: number, c: string, m: string, more: { [string]: any }?)
		local o = table.clone(more or {})
		o.rz = math.pi / 2
		add("Cylinder", 0, y0 + h / 2, 0, h, dia, dia, c, m, o)
	end
	-- A needle on top, in three lengths.
	local function needle(y0: number, h: number)
		drum(y0, 3.2, h * 0.3, STEEL, "Metal")
		drum(y0 + h * 0.3, 1.9, h * 0.35, STEEL, "Metal")
		drum(y0 + h * 0.65, 0.9, h * 0.35, STEEL, "Metal")
		tip = y0 + h
	end

	if kind == "round" then
		-- Three glass drums one on another, each floor a steel ring and fins down the glass, and a dome.
		local D = math.min(w, d) - 8
		block(-0.4, w - 4, 1.6, d - 4, STEEL, "Metal")
		local y = 1.2
		for i, t in { { D, 3 }, { D * 0.76, 3 }, { D * 0.52, 2 } } do
			local dia, floors = t[1], t[2]
			local h = floors * 11
			drum(y, dia, h, GLASS, "Glass")
			local fins = if low then 4 else 8
			for k = 0, fins - 1 do
				add("Block", 0, y + h / 2, 0, dia + 1.8, h, 0.8, PALE, "Metal", { ry = (k + (i % 2) * 0.5) / fins * math.pi })
			end
			for f = 1, floors - 1 do
				drum(y + f * 11 - 0.6, dia + 1, 1.2, DARK, "Metal")
			end
			drum(y + h, dia + 4, 2, PALE, "Metal")
			drum(y + h - 1.1, dia + 2.6, 1.1, STEEL, "Metal", { lit = COOL })
			y += h + 2
		end
		local dome = D * 0.42
		add("Ball", 0, y - 1, 0, dome, dome, dome, GLASS, "Glass")
		drum(y - 0.6, dome + 1.6, 1.4, PALE, "Metal")
		needle(y - 1.5 + dome / 2, 34)
	elseif kind == "taper" then
		-- A steep glass pyramid: four leaning faces, ribs up the edges, a steel line at every floor.
		local s, h = math.min(w, d) - 3, 88
		block(-0.4, w - 1, 3, d - 1, STEEL, "Metal")
		local y0 = 2.6
		local half = s / 2
		local slope = math.sqrt(h * h + half * half)
		local lean = math.atan2(half, h)
		for k = 0, 3 do
			local ry = k * math.pi / 2
			-- (Each face two right-angled wedges, back to back up its middle.)
			for _, e in { -1, 1 } do
				add("Face", half / 2, y0 + h / 2, e * half / 2, 0.5, slope, half, GLASS, "Glass", { ry = ry, rz = lean, flip = e })
			end
			-- (The rib up the edge.)
			local edge = math.sqrt(h * h + 2 * half * half)
			add("Block", half / 2, y0 + h / 2, half / 2, 1.5, edge, 1.5, PALE, "Metal", { ry = ry, rib = true, tilt = math.atan2(half * math.sqrt(2), h) })
		end
		local n = if low then 5 else 9
		for k = 1, n - 1 do
			local t = k / n
			local across = s * (1 - t) + 1
			block(y0 + h * t - 0.45, across, 0.9, across, if k % 2 == 0 then PALE else STEEL, "Metal", if k % 2 == 0 then { lit = COOL } else nil)
		end
		needle(y0 + h - 6, 52)
	elseif kind == "stepped" then
		-- Five set-backs in the building's own brick, stone piers up each, a lit slot between them.
		local y = -0.3
		for i = 0, 4 do
			local k = 1 - i * 0.165
			local tw, td, h = (w - 5) * k, (d - 5) * k, 17 - i * 1.4
			block(y, tw, h, td, hex, wall)
			block(y + h, tw + 2, 1.5, td + 2, "#d9d2c3", "Limestone")
			for _, e in { -0.36, 0, 0.36 } do
				add("Block", tw * e, y + h / 2 + 0.6, 0, 2.2, h + 1.2, td + 1.6, "#d9d2c3", "Limestone")
				if not low or e == 0 then
					add("Block", 0, y + h / 2 + 0.6, td * e, tw + 1.6, h + 1.2, 2.2, "#d9d2c3", "Limestone")
				end
			end
			for _, e in { -0.18, 0.18 } do
				add("Block", tw * e, y + h / 2, 0, 1.8, h - 5, td + 0.7, DARK, "Metal", { lit = WARM })
				add("Block", 0, y + h / 2, td * e, tw + 0.7, h - 5, 1.8, DARK, "Metal", { lit = WARM })
			end
			y += h + 1.5
		end
		needle(y - 0.2, 46)
	elseif kind == "sunburst" then
		-- Steel arches on all four sides, each tier smaller and higher than the last, its rim lit.
		local s = math.min(w, d) - 1
		block(-0.4, w - 1, 3, d - 1, PALE, "Metal")
		local y = 2.6
		for i = 0, 4 do
			local a = s * (1 - i * 0.17)
			local up = a * (if i == 0 then 0.34 else 0.62)
			block(y, a, up, a, PALE, "Metal")
			local cy = y + up
			for _, ry in { 0, math.pi / 2 } do
				add("Cylinder", 0, cy, 0, a - 0.2 + ry * 0.05, a, a, PALE, "Metal", { ry = ry })
				add("Cylinder", 0, cy, 0, a + 1.2, a * 0.8, a * 0.8, STEEL, "Metal", { ry = ry, lit = WARM })
				add("Cylinder", 0, cy, 0, a + 2.4, a * 0.66, a * 0.66, DARK, "Metal", { ry = ry })
			end
			-- (Only the arch's upper half shows: under it the wall comes out flush.)
			block(y, a + 3.8, cy - y, a * 0.86, PALE, "Metal")
			block(y, a * 0.86, cy - y, a + 3.8, PALE, "Metal")
			-- (The sun's rays in it, lit.)
			if not low and i < 4 then
				for _, ry in { 0, math.pi / 2 } do
					for k = -2, 2 do
						add("Block", 0, cy, 0, a + 3.4, a * 0.17, a * 0.045, PALE, "Metal", { ry = ry, ray = k * 0.56, far = a * 0.225, lit = WARM })
					end
				end
			end
			-- (Steel fins up the plain wall under the arch.)
			if not low and i < 2 then
				for k = -3, 3 do
					local x = k * a * 0.13
					add("Block", x, (y + cy) / 2, 0, a * 0.022, cy - y - 1, a + 4.8, STEEL, "Metal")
					add("Block", 0, (y + cy) / 2, x, a + 4.8, cy - y - 1, a * 0.022, STEEL, "Metal")
				end
			end
			y = cy
		end
		needle(y + s * 0.15, 62)
	elseif kind == "slant" then
		-- The top cut on a slant: a wedge of glass, a steel line at every floor, louvres up the slope.
		local ww, dd, h = w - 6, d - 6, 66
		block(-0.4, w - 1, 3, d - 1, STEEL, "Metal")
		local y0 = 2.6
		add("Wedge", 0, y0 + h / 2, 0, ww, h, dd, GLASS, "Glass")
		local n = if low then 4 else 6
		for k = 1, n - 1 do
			local t = k / n
			local deep = dd * (1 - t) + 1
			add("Block", 0, y0 + h * t, (dd - deep) / 2 + 0.5, ww + 1, 1, deep, PALE, "Metal")
		end
		local long, pitch = math.sqrt(h * h + dd * dd), math.atan2(h, dd)
		for _, e in if low then { -1, 1 } else { -1, -0.5, 0, 0.5, 1 } do
			add("Block", e * ww / 2, y0 + h / 2, 0, 1.6, 1.4, long, PALE, "Metal", { rx = -pitch })
		end
		add("Block", 0, y0 + h, dd / 2 - 0.4, ww + 3, 2, 2.4, STEEL, "Metal", { lit = COOL })
	end
	return out, tip
end

-- A piece's place from the middle of the roof's top, its own turns in.
function Crowns.frame(c: any): CFrame
	local at = CFrame.new(c.x, c.y, c.z)
	if c.s == "Face" then
		-- (Turned round the middle; a wedge stands its full height at its back, so the two halves
		-- meet at their backs up the face's middle line.)
		return CFrame.Angles(0, c.ry, 0) * at * CFrame.Angles(0, 0, c.rz) * CFrame.Angles(0, if c.flip > 0 then math.pi else 0, 0)
	elseif c.ray then
		-- (Out from the arch's middle at its own angle.)
		return at * CFrame.Angles(0, c.ry, 0) * CFrame.Angles(c.ray, 0, 0) * CFrame.new(0, c.far, 0)
	elseif c.rib then
		return CFrame.Angles(0, c.ry, 0) * at * CFrame.Angles(0, -math.pi / 4, 0) * CFrame.Angles(0, 0, c.tilt)
	end
	return at * CFrame.Angles(0, c.ry or 0, 0) * CFrame.Angles(c.rx or 0, 0, 0) * CFrame.Angles(0, 0, c.rz or 0)
end

return Crowns
