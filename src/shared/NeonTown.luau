--!strict
-- The Neon town theme (Roblox only; Kegan, 2026-12-26: "Add Neon theme within town color settings",
-- "almost like cyber punk"). It sits with the web game's colour themes (Game/cityLook.COLOR_THEMES),
-- free like them, for the whole town or one building. Where the others mix one paint over a
-- building, this one dresses it:
--   walls     near-black in one of four midnight shades, light parts a little lighter than dark
--             ones, so a building keeps its shapes
--   trim      a glowing line round each roof edge and canopy, and up the corners, in the
--             building's pair of neon colours (PAIRS); strongest at night, when the town is dark
--   signs     dark, with neon letters and a glowing frame
--   windows   lit in the same colours after dark (client/WindowLights reads the model's "Neon")
-- No lamps, no particles: only a few plain Neon parts a building (MAX_TRIM), so it stays light on
-- phones. The colours stay under full brightness, as Neon at full white blooms into a blob.
--
-- plan() works out where the lines go from the building's boxes alone (tests/neontown.luau).

local NeonTown = {}

NeonTown.ID = "neon"
NeonTown.THEME = { id = NeonTown.ID, name = "Neon", c = "#231b45", amount = 0.85 }

-- Each building's two neon colours: its roof line and sign, then its corners.
NeonTown.PAIRS = {
	{ "#f02a98", "#16b9e6" },
	{ "#16b9e6", "#8a50f5" },
	{ "#8a50f5", "#f02a98" },
	{ "#f58a24", "#f02a98" },
	{ "#1fd6a8", "#8a50f5" },
}
NeonTown.WALLS = { "#353062", "#45295e", "#20405c", "#383a55" }
local WATER = "#1b7fa6"
-- The lot under a building: dark paving, as if just rained on.
NeonTown.PAVING = "#4b4766"
-- A sign's face.
NeonTown.BOARD = "#0f0c1e"
-- The most glowing parts one building gets.
NeonTown.MAX_TRIM = 20

local LINE = 0.45 -- studs: how tall and thick a line is
local OUT = 0.22 -- how far a line stands out of its wall
local LEDGE = 0.5 -- the furthest a ledge may stick out for a corner line to run past it
local MAX_RINGS, MAX_BODIES = 4, 3

export type Box = { x: number, y: number, z: number, w: number, h: number, d: number }
export type Line = { kind: "ring" | "post", x: number, y: number, z: number, w: number, h: number, d: number }

-- Puts the theme with the others (server and client, before any town is drawn).
function NeonTown.add(cityLook: any)
	for _, t in cityLook.COLOR_THEMES do
		if t.id == NeonTown.ID then
			return
		end
	end
	table.insert(cityLook.COLOR_THEMES, NeonTown.THEME)
end

-- A building's own copy of the theme: which pair and shade it wears comes from its uid, so
-- neighbours differ and its picture in a menu matches the one in town. Other themes pass through.
function NeonTown.own(theme: any, uid: string?): any
	if not theme or theme.id ~= NeonTown.ID then
		return theme
	end
	local t = table.clone(theme)
	t.seed = uid
	return t
end

-- A lit window's colour after dark, on a building whose "Neon" attribute (dress) is `pair`; h is
-- 0-1, the window's own steady number. A few stay warm, as somebody's lamp.
function NeonTown.window(pair: string, h: number): string
	local a, b = string.match(pair, "^(#%x+),(#%x+)$")
	return if h < 0.42 then a or "#ffc970" elseif h < 0.74 then b or "#ffc970" else "#ffc970"
end

function NeonTown.hash(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 1000003
	end
	return h
end

local function overlap(a0: number, a1: number, b0: number, b1: number): number
	return math.max(0, math.min(a1, b1) - math.max(a0, b0))
end

-- The share of box a's footprint lying on box b's.
local function covered(a: Box, b: Box): number
	local w = overlap(a.x - a.w / 2, a.x + a.w / 2, b.x - b.w / 2, b.x + b.w / 2)
	local d = overlap(a.z - a.d / 2, a.z + a.d / 2, b.z - b.d / 2, b.z + b.d / 2)
	return w * d / (a.w * a.d)
end

local function within(b: Box, x: number, y: number, z: number): boolean
	return math.abs(x - b.x) < b.w / 2 and math.abs(y - b.y) < b.h / 2 and math.abs(z - b.z) < b.d / 2
end

-- A wall block grown to the panes hung on its faces (curtain glass), so its lines stand outside them.
local function skinned(b: Box, boxes: { Box }): Box
	local x0, x1, z0, z1 = b.x - b.w / 2, b.x + b.w / 2, b.z - b.d / 2, b.z + b.d / 2
	local gx0, gx1, gz0, gz1 = x0, x1, z0, z1
	for _, o in boxes do
		if o ~= b and o.h >= b.h * 0.5 and math.min(o.w, o.d) < 1.5 and math.abs(o.y - b.y) < b.h * 0.3 then
			local ox0, ox1, oz0, oz1 = o.x - o.w / 2, o.x + o.w / 2, o.z - o.d / 2, o.z + o.d / 2
			if o.w > o.d and overlap(ox0, ox1, x0, x1) > b.w * 0.5 then
				if oz1 > z1 and oz0 < z1 + 0.5 then
					gz1 = math.max(gz1, oz1)
				elseif oz0 < z0 and oz1 > z0 - 0.5 then
					gz0 = math.min(gz0, oz0)
				end
			elseif o.d > o.w and overlap(oz0, oz1, z0, z1) > b.d * 0.5 then
				if ox1 > x1 and ox0 < x1 + 0.5 then
					gx1 = math.max(gx1, ox1)
				elseif ox0 < x0 and ox1 > x0 - 0.5 then
					gx0 = math.min(gx0, ox0)
				end
			end
		end
	end
	-- (And to the pillars standing at its corners.)
	for _, o in boxes do
		if o.h >= b.h * 0.7 and math.max(o.w, o.d) < 2.5 and math.abs(o.y - b.y) < b.h * 0.2 then
			local nearX = math.min(math.abs(o.x - x0), math.abs(o.x - x1)) < 1.5
			local nearZ = math.min(math.abs(o.z - z0), math.abs(o.z - z1)) < 1.5
			if nearX and nearZ then
				gx0, gx1 = math.min(gx0, o.x - o.w / 2), math.max(gx1, o.x + o.w / 2)
				gz0, gz1 = math.min(gz0, o.z - o.d / 2), math.max(gz1, o.z + o.d / 2)
			end
		end
	end
	return { x = (gx0 + gx1) / 2, y = b.y, z = (gz0 + gz1) / 2, w = gx1 - gx0, h = b.h, d = gz1 - gz0 }
end

-- Where the glowing lines go on a building made of these upright solid boxes.
function NeonTown.plan(boxes: { Box }): { Line }
	local bodies: { Box }, slabs: { Box } = {}, {}
	for _, b in boxes do
		if math.min(b.w, b.d) >= 5 then
			if b.h >= 5 then
				table.insert(bodies, b)
			elseif b.h >= 0.3 and b.y - b.h / 2 >= 5 then
				table.insert(slabs, b)
			end
		end
	end
	local function volume(b: Box): number
		return b.w * b.h * b.d
	end
	table.sort(bodies, function(a, b)
		return volume(a) > volume(b)
	end)
	table.sort(slabs, function(a, b)
		return a.w * a.d > b.w * b.d
	end)
	local out: { Line } = {}
	local rings: { Box } = {}
	-- Lines on the same walls keep well apart, more so the taller they are (a tower with a line
	-- every storey is stripes).
	local function ring(b: Box, y: number, gap: number)
		if #rings >= MAX_RINGS then
			return
		end
		for _, r in rings do
			if math.abs(r.y - y) < gap and (covered(b, r) > 0.6 or covered(r, b) > 0.6) then
				return
			end
		end
		table.insert(rings, { x = b.x, y = y, z = b.z, w = b.w, h = LINE, d = b.d })
		table.insert(out, { kind = "ring", x = b.x, y = y, z = b.z, w = b.w + OUT * 2, h = LINE, d = b.d + OUT * 2 })
	end
	-- The wall blocks worth lighting: not the little ones, nor one inside another.
	local kept: { Box } = {}
	for _, b in bodies do
		if volume(b) < volume(bodies[1]) * 0.12 then
			break
		end
		local hidden = false
		for _, k in kept do
			if covered(b, k) > 0.8 and b.y + b.h / 2 <= k.y + k.h / 2 + 0.5 then
				hidden = true
				break
			end
		end
		if not hidden then
			table.insert(kept, skinned(b, boxes))
		end
	end
	-- Each one's roof edge: the slab lying over it (its eaves), or else the top of its walls.
	-- (Along the slab's lower edge, where the corner posts end, so the two meet.)
	local tops: { [Box]: number } = {}
	for i = 1, math.min(3, #kept) do
		local b = kept[i]
		local top = b.y + b.h / 2
		local eaves: Box? = nil
		for _, s in slabs do
			if math.abs(s.y - top) < 1.5 and covered(b, s) > 0.85 and s.w < b.w + 8 and s.d < b.d + 8 then
				eaves = s
				break
			end
		end
		if eaves then
			local y = eaves.y - math.max(0, eaves.h - LINE) / 2
			ring(eaves, y, 6)
			tops[b] = y
		else
			ring(b, top - 0.6, 6)
		end
	end
	-- Then other big slabs: a canopy on posts, a ledge part-way up.
	-- (Not a floor with balconies all along it: they'd cut its line into dashes.)
	local function broken(s: Box): boolean
		local n = 0
		for _, o in boxes do
			if o ~= s and math.abs(o.y - s.y) < (o.h + LINE) / 2 and math.max(o.w, o.d) < math.max(s.w, s.d) * 0.5 then
				local past = math.max(math.abs(o.x - s.x) + (o.w - s.w) / 2, math.abs(o.z - s.z) + (o.d - s.d) / 2)
				if past > OUT and covered(o, { x = s.x, y = s.y, z = s.z, w = s.w + 1, h = s.h, d = s.d + 1 }) > 0 then
					n += 1
				end
			end
		end
		return n >= 3
	end
	for _, s in slabs do
		if s.w * s.d >= slabs[1].w * slabs[1].d * 0.4 and s.w * s.d >= 60 and not broken(s) then
			ring(s, s.y, math.max(9, (if kept[1] then kept[1].h else 0) * 0.3))
		end
	end
	-- Up the corners of the biggest wall blocks, where a corner isn't inside another block.
	for i = 1, math.min(MAX_BODIES, #kept) do
		local b = kept[i]
		local top = tops[b] or b.y + b.h / 2
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, z = b.x + sx * b.w / 2, b.z + sz * b.d / 2
				local buried = false
				for _, o in boxes do
					if o.h >= b.h * 0.5 and within(o, x + sx * OUT, b.y, z + sz * OUT) then
						buried = true
						break
					end
				end
				if not buried then
					-- (Out past any ledge or plinth wrapped round the corner: they cut it into pieces.)
					local px, pz = 0, 0
					for _, o in boxes do
						if o.h < b.h * 0.5 and math.abs(o.y - b.y) < (o.h + b.h) / 2 and o.y < top then
							local ox, oz = sx * (o.x - x) + o.w / 2, sz * (o.z - z) + o.d / 2
							if ox > -0.05 and oz > -0.05 and ox < LEDGE and oz < LEDGE and o.w > 1 and o.d > 1 then
								px, pz = math.max(px, ox), math.max(pz, oz)
							end
						end
					end
					table.insert(out, { kind = "post", x = x + sx * px, y = (b.y - b.h / 2 + top) / 2, z = z + sz * pz, w = LINE, h = top - (b.y - b.h / 2), d = LINE })
				end
			end
		end
	end
	return out
end

function NeonTown.isTrim(p: Instance): boolean
	return p.Name == "NeonRing" or p.Name == "NeonPost" or p.Name == "NeonSign"
end

local function luma(c: Color3): number
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

local function lineOf(model: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- A green awning, door or board: paint, not a plant (CityTint keeps every green for the greenery's
-- sake). Plants are meshes, balls, or blocks on the ground.
local function painted(p: BasePart): boolean
	return p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Transparency < 0.05 and p.Material ~= Enum.Material.Neon and p.CFrame.Y > 5 and not p:FindFirstChildOfClass("SpecialMesh") and not p:FindFirstChildOfClass("SurfaceGui")
end

-- Dresses a freshly built building (standing square on its lot, turned by quarter turns at most).
-- keeps: whether a part keeps its own colours (shared/CityTint: lit, see-through and lettered
-- parts and greenery).
function NeonTown.dress(model: Instance, seed: string, keeps: (BasePart) -> boolean)
	local h = NeonTown.hash(seed)
	local pick = NeonTown.PAIRS[h % #NeonTown.PAIRS + 1]
	local a, b = Color3.fromHex(pick[1]), Color3.fromHex(pick[2])
	local wall = Color3.fromHex(NeonTown.WALLS[(h // 7) % #NeonTown.WALLS + 1])
	-- (Orange paint on dark walls only makes brown.)
	local paint = if pick[1] == "#f58a24" then b else a
	model:SetAttribute("Neon", `{pick[1]},{pick[2]}`)
	local boxes: { Box } = {}
	local rounds: { Part } = {}
	local towers: { Part } = {}
	local roofs: { Part } = {}
	local rails: { BasePart } = {}
	local signs: { BasePart } = {}
	for _, p in model:GetDescendants() do
		if p:IsA("Texture") and p.Name == "Curtain" then
			p.Color3 = p.Color3:Lerp(wall, 0.6)
			continue
		end
		if not p:IsA("BasePart") then
			continue
		end
		if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Transparency < 0.05 and not p:FindFirstChildOfClass("SpecialMesh") then
			local r = p.CFrame
			if math.abs(r.UpVector.Y) > 0.999 and math.max(math.abs(r.RightVector.X), math.abs(r.RightVector.Z)) > 0.999 then
				local side = math.abs(r.RightVector.X) > 0.5
				local s = p.Size
				table.insert(boxes, { x = r.X, y = r.Y, z = r.Z, w = if side then s.X else s.Z, h = s.Y, d = if side then s.Z else s.X })
			end
		end
		if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and math.abs(p.CFrame.RightVector.Y) > 0.999 and p.Size.X >= 0.3 and p.Size.X <= 4 and p.Size.Y >= 9 and p.CFrame.Y - p.Size.X / 2 >= 5 then
			table.insert(rounds, p)
		end
		if p.Name == "BalconyRail" then
			table.insert(rails, p)
		end
		if p:IsA("Part") and p.Transparency < 0.05 and p.CFrame.Y > 5 then
			local s = p.Size
			if p.Shape == Enum.PartType.Cylinder and math.abs(p.CFrame.RightVector.Y) > 0.999 and s.X >= 8 and s.Y >= 4.5 then
				table.insert(towers, p)
			elseif p.Shape == Enum.PartType.Block and s.Y < 1.2 and s.X >= 5 and s.Z >= 5 and math.abs(p.CFrame.UpVector.Y) > 0.3 and math.abs(p.CFrame.UpVector.Y) < 0.87 then
				table.insert(roofs, p)
			end
		end
		if p:FindFirstChildOfClass("SurfaceGui") then
			table.insert(signs, p)
		elseif not keeps(p) or painted(p) then
			local c = p.Color
			local hue, sat = c:ToHSV()
			if hue > 0.47 and hue < 0.62 and sat > 0.35 and p.CFrame.Y < 5 and math.min(p.Size.X, p.Size.Y, p.Size.Z) < 1 and p.Size.Magnitude > 5 then
				-- (A pool stays water.)
				p.Color = Color3.fromHex(WATER)
				continue
			end
			-- Lighter parts stay lighter, and painted ones (awnings, doors) take some of the neon.
			local k = 0.62 + 0.85 * luma(c)
			local base = Color3.new(math.min(1, wall.R * k), math.min(1, wall.G * k), math.min(1, wall.B * k))
			p.Color = if sat > 0.55 and p.Size.Magnitude < 60 then base:Lerp(paint, 0.28) else base
		elseif p.Transparency < 0.05 and p.Material ~= Enum.Material.Neon then
			-- Plants stay green, but a deep night green; a green parasol is paint.
			local s = p.Size
			local flat = p.CFrame.Y > 4 and s.Y < math.min(s.X, s.Z) * 0.4
			p.Color = if flat then wall:Lerp(paint, 0.35) else p.Color:Lerp(wall, 0.45)
		end
	end
	local lines = NeonTown.plan(boxes)
	-- (The Victorian's roof line would only show as stubs between its gable and its tower, and those two
	-- get lines of their own.)
	local gabled = #towers > 0 and #roofs > 0
	for _, l in lines do
		if gabled and l.kind == "ring" then
			continue
		end
		lineOf(model, if l.kind == "ring" then "NeonRing" else "NeonPost", Vector3.new(l.w, l.h, l.d), CFrame.new(l.x, l.y, l.z), if l.kind == "ring" then a else b)
	end
	-- A round roof's edge (the showroom's, a carousel's): a wider disc through it.
	table.sort(rounds, function(x, y)
		return x.Size.Y > y.Size.Y
	end)
	for i = 1, math.min(1, #rounds) do
		local p = rounds[i]
		local disc = lineOf(model, "NeonRing", Vector3.new(LINE, p.Size.Y + OUT * 2, p.Size.Z + OUT * 2), p.CFrame, a)
		disc.Shape = Enum.PartType.Cylinder
	end
	-- A round tower's top (the Victorian's): a hoop just under its cap.
	for i = 1, math.min(1, #towers) do
		local p = towers[i]
		local top = p.CFrame.Y + p.Size.X / 2 - LINE * 2
		lineOf(model, "NeonRing", Vector3.new(LINE, p.Size.Y + 0.9, p.Size.Z + 0.9), p.CFrame + Vector3.new(0, top - p.CFrame.Y, 0), a).Shape = Enum.PartType.Cylinder
	end
	-- A pitched roof: a line up both ends of each slope, so the gable is drawn in light.
	table.sort(roofs, function(x, y)
		return x.Size.X * x.Size.Z > y.Size.X * y.Size.Z
	end)
	local left = NeonTown.MAX_TRIM - #lines - math.min(1, #rounds) - math.min(1, #towers) - math.min(4, #signs)
	for i = 1, math.min(4, #roofs, left // 2) do
		local p = roofs[i]
		local s, cf = p.Size, p.CFrame
		-- (Whichever of its two long sides climbs.)
		local climbs = math.abs(cf.RightVector.Y) > math.abs(cf.LookVector.Y)
		for _, e in { -1, 1 } do
			lineOf(model, "NeonRing", if climbs then Vector3.new(s.X, LINE, LINE) else Vector3.new(LINE, LINE, s.Z), cf * (if climbs then CFrame.new(0, 0, e * s.Z / 2) else CFrame.new(e * s.X / 2, 0, 0)), a)
		end
	end
	-- An upper balcony of merged flats (shared/Models/Grand): a line along its rail, which read as a
	-- blank black board. The first one carries the name.
	for _, p in rails do
		if left < 1 then
			break
		end
		local named = false
		for _, s in signs do
			named = named or (math.abs(s.CFrame.Y - p.CFrame.Y) < 2 and s.Size.X > 3)
		end
		if not named then
			left -= 1
			lineOf(model, "NeonRing", Vector3.new(p.Size.X, 0.25, p.Size.Z + 0.1), p.CFrame * CFrame.new(0, p.Size.Y / 2, 0), b)
		end
	end
	-- (The biggest signs get the frames.)
	table.sort(signs, function(x, y)
		return x.Size.X * x.Size.Y > y.Size.X * y.Size.Y
	end)
	for i, p in signs do
		local gui = p:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
		local label = gui:FindFirstChildOfClass("TextLabel")
		if label then
			label.BackgroundColor3 = Color3.fromHex(NeonTown.BOARD)
			label.TextColor3 = a:Lerp(Color3.new(1, 1, 1), 0.45)
			p.Color = Color3.fromHex(NeonTown.BOARD)
			-- (In front of any roof line running behind it: a petrol canopy's sign had one through
			-- its letters.)
			local at, face = p.CFrame.Position, -p.CFrame.LookVector
			for _, l in lines do
				if l.kind == "ring" and math.abs(l.y - at.Y) < p.Size.Y / 2 + LINE then
					local reach = Vector3.new(l.x, 0, l.z):Dot(face) + math.abs(face.X) * l.w / 2 + math.abs(face.Z) * l.d / 2
					local short = reach + 0.15 - (Vector3.new(at.X, 0, at.Z):Dot(face) - p.Size.Z / 2)
					if short > 0 and short < 1.5 then
						p.CFrame += face * short
						at = p.CFrame.Position
					end
				end
			end
			if i <= 4 and p:IsA("Part") and p.Size.X >= 3 and p.Size.Z <= 1 then
				-- (Up clear of a roof edge standing in front of its foot, which hid the frame's lower side.)
				local foot = at.Y - p.Size.Y / 2 - 0.25
				local front = Vector3.new(at.X, 0, at.Z):Dot(face)
				local side = math.abs(face.X) > 0.5
				local lift = 0
				for _, o in boxes do
					local top = o.y + o.h / 2
					local before = Vector3.new(o.x, 0, o.z):Dot(face) + (if side then o.w else o.d) / 2 - front
					local across = if side then o.d else o.w
					local apart = if side then math.abs(o.z - at.Z) else math.abs(o.x - at.X)
					if top > foot and top - foot < 1.6 and before > 0 and before < 4 and apart < 2 and across > p.Size.X * 0.7 then
						lift = math.max(lift, top - foot + 0.5)
					end
				end
				p.CFrame += Vector3.new(0, lift, 0)
				-- The frame: a glowing plate just behind the face, showing round its edge.
				local cf = p.CFrame
				p.CFrame = cf * CFrame.new(0, 0, 0.25)
				lineOf(model, "NeonSign", Vector3.new(p.Size.X + 0.5, p.Size.Y + 0.5, 0.2), cf * CFrame.new(0, 0, p.Size.Z / 2 + 0.1), b)
			end
		end
	end
end

return NeonTown
