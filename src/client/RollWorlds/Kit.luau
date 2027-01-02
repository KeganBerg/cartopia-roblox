--!strict
-- What the Lucky Roll's places are built from (client/RollWorld and its sets, client/RollWorlds/*):
-- a road worked out from its bends and hills, and parts, words, soft pictures and cars set along it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local Thumb = require(script.Parent.Parent.Thumb) :: any

local Kit = {}

function Kit.hex(c: string): Color3
	return Color3.fromHex(c)
end
-- A steady scatter, the same every time: 0..1 for piece i.
function Kit.hash(i: number, k: number): number
	return (math.sin(i * 12.9898 + k * 78.233) * 43758.5453) % 1
end
function Kit.seg(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
function Kit.smooth(x: number): number
	return x * x * (3 - 2 * x)
end
function Kit.lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- ---- The way ----------------------------------------------------------------------------------------

export type Path = {
	at: (s: number) -> CFrame, -- where the road is `s` studs along: looking down it, leaning with it
	road: (s: number) -> CFrame, -- the same without the lean
	flat: (s: number) -> CFrame, -- the same, standing upright
	length: number,
}
-- From its stretches in turn: how long, how far it turns (degrees, left is positive), how steep it
-- is by its end, and how far it has rolled by then.
export type Stretch = { long: number, turn: number?, climb: number?, roll: number? }

local STEP = 2
function Kit.path(list: { Stretch }): Path
	local spots: { Vector3 } = { Vector3.zero }
	local turns: { Vector3 } = { Vector3.zero } -- yaw, pitch, roll
	local yaw, pitch, roll = 0, 0, 0
	for _, w in list do
		local n = math.max(1, math.floor(w.long / STEP + 0.5))
		local yaw0, pitch0, roll0 = yaw, pitch, roll
		local climb, rolled = math.rad(w.climb or math.deg(pitch0)), math.rad(w.roll or math.deg(roll0))
		for i = 1, n do
			local k = Kit.smooth(i / n)
			yaw = yaw0 + math.rad(w.turn or 0) * k
			pitch = pitch0 + (climb - pitch0) * k
			roll = roll0 + (rolled - roll0) * k
			local way = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0).LookVector
			table.insert(spots, spots[#spots] + way * STEP)
			-- (It leans into its bends.)
			local bend = math.rad(w.turn or 0) * math.sin(math.pi * i / n)
			table.insert(turns, Vector3.new(yaw, pitch, roll + bend * 0.32))
		end
	end
	local length = (#spots - 1) * STEP
	local function read(s: number): (Vector3, Vector3)
		local k = math.max(0, s) / STEP
		local i = math.min(math.floor(k), #spots - 2)
		local f = k - i
		if f > 1 then
			-- (Past the end: straight on.)
			return spots[i + 2] + (spots[i + 2] - spots[i + 1]) * (f - 1), turns[i + 2]
		end
		return spots[i + 1]:Lerp(spots[i + 2], f), turns[i + 1]:Lerp(turns[i + 2], f)
	end
	return {
		at = function(s: number): CFrame
			local p, a = read(s)
			return CFrame.new(p) * CFrame.fromEulerAnglesYXZ(a.Y, a.X, a.Z)
		end,
		road = function(s: number): CFrame
			local p, a = read(s)
			return CFrame.new(p) * CFrame.fromEulerAnglesYXZ(a.Y, a.X, 0)
		end,
		flat = function(s: number): CFrame
			local p, a = read(s)
			return CFrame.new(p) * CFrame.Angles(0, a.X, 0)
		end,
		length = length,
	}
end

-- ---- Building ---------------------------------------------------------------------------------------

export type Group = { parts: { BasePart }, rel: { CFrame } }
export type Build = {
	low: boolean,
	part: (shape: string, size: Vector3, cf: CFrame, color: string, material: string?, t: number?) -> BasePart,
	-- Words on a part's face, in the game's own lettering.
	words: (p: BasePart, text: string, color: string, face: Enum.NormalId, ppi: number?) -> (),
	-- A soft picture (shared/AuraTextures): always facing the camera, or lying on the ground.
	puff: (key: string, cf: CFrame, w: number, h: number, color: Color3, t: number) -> Picture,
	pool: (key: string, cf: CFrame, w: number, d: number, color: Color3, t: number) -> Picture,
	car: (id: string, cf: CFrame, color: string?) -> Group?,
	group: (cf: CFrame, make: () -> ()) -> Group, -- everything `make` builds, to be moved as one
	glows: (p: BasePart) -> BasePart, -- takes the colour the roll has climbed to
}
export type Picture = { part: BasePart, img: ImageLabel }

local MATERIAL: { [string]: Enum.Material } = {
	plastic = Enum.Material.SmoothPlastic,
	neon = Enum.Material.Neon,
	metal = Enum.Material.Metal,
	concrete = Enum.Material.Concrete,
	brick = Enum.Material.Brick,
	asphalt = Enum.Material.Asphalt,
	slate = Enum.Material.Slate,
	rock = Enum.Material.Rock,
	glass = Enum.Material.Glass,
	lava = Enum.Material.CrackedLava,
}

-- Builds into `folder` at `origin`; `rest` is called between pieces (it may wait for the next frame).
function Kit.builder(folder: Instance, origin: CFrame, low: boolean, rest: () -> ()): (Build, { BasePart })
	local glowing: { BasePart } = {}
	local taking: { BasePart }? = nil
	local function add(p: BasePart)
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = false
		p.Parent = folder
		if taking then
			table.insert(taking, p)
		end
	end
	local function part(shape: string, size: Vector3, cf: CFrame, color: string, material: string?, t: number?): BasePart
		local p: BasePart
		if shape == "Wedge" then
			p = Instance.new("WedgePart")
		elseif shape == "Corner" then
			p = Instance.new("CornerWedgePart")
		else
			local q = Instance.new("Part")
			if shape == "Ball" then
				q.Shape = Enum.PartType.Ball
			elseif shape == "Cylinder" then
				q.Shape = Enum.PartType.Cylinder
			end
			p = q
		end
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size = size
		p.CFrame = origin * cf
		p.Color = Color3.fromHex(color)
		p.Material = MATERIAL[material or "plastic"]
		p.Transparency = t or 0
		add(p)
		rest()
		return p
	end
	local function picture(gui: any, key: string, color: Color3, t: number): ImageLabel
		local img = Instance.new("ImageLabel")
		img.Name = "Show_" .. key
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ImageColor3 = color
		img.ImageTransparency = t
		local tex = Tex[key]
		if tex and tex.id ~= 0 then
			Pictures.set(img, "Image", tex.id)
		end
		img.Parent = gui
		return img
	end
	local b: Build
	b = {
		low = low,
		part = part,
		words = function(p: BasePart, text: string, color: string, face: Enum.NormalId, ppi: number?)
			local g = Instance.new("SurfaceGui")
			g.Face = face
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = ppi or 24
			g.LightInfluence = 0
			g.Brightness = 1.6
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundTransparency = 1
			t.Text = text
			t.TextColor3 = Color3.fromHex(color)
			t.TextScaled = true
			t.Font = Enum.Font.LuckiestGuy
			local pad = Instance.new("UIPadding")
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
			pad.Parent = t
			t.Parent = g
			g.Parent = p
			SignText.centre(t)
		end,
		puff = function(key: string, cf: CFrame, w: number, h: number, color: Color3, t: number): Picture
			local p = part("Block", Vector3.one * 0.2, cf, "#000000", "plastic", 1)
			local g = Instance.new("BillboardGui")
			g.Size = UDim2.fromScale(w, h)
			g.LightInfluence = 0
			g.Parent = p
			return { part = p, img = picture(g, key, color, t) }
		end,
		pool = function(key: string, cf: CFrame, w: number, d: number, color: Color3, t: number): Picture
			local p = part("Block", Vector3.new(w, 0.05, d), cf, "#000000", "plastic", 1)
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Top
			g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			g.CanvasSize = Vector2.new(128, 128)
			g.LightInfluence = 0
			g.Parent = p
			return { part = p, img = picture(g, key, color, t) }
		end,
		car = function(id: string, cf: CFrame, color: string?): Group?
			local def = data.carDef(id)
			local ok, m = pcall(Thumb.carModel, id, { color = color or (def and def.colors or { "#ffffff" })[1], finish = "gloss" })
			if not ok or not m or Builder.boxed(m) then
				return nil
			end
			-- (A car's own front is +Z; here everything faces down the road, -Z.)
			local g: Group = { parts = {}, rel = {} }
			local pivot = m:GetPivot()
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(g.parts, d)
					table.insert(g.rel, CFrame.Angles(0, math.pi, 0) * pivot:ToObjectSpace(d.CFrame))
				end
			end
			for i, p in g.parts do
				p.CFrame = origin * cf * g.rel[i]
				add(p)
			end
			m:Destroy()
			rest()
			return g
		end,
		group = function(cf: CFrame, make: () -> ()): Group
			local list: { BasePart } = {}
			taking = list
			make()
			taking = nil
			local rel = table.create(#list)
			local at = origin * cf
			for i, p in list do
				rel[i] = at:ToObjectSpace(p.CFrame)
			end
			return { parts = list, rel = rel }
		end,
		glows = function(p: BasePart): BasePart
			table.insert(glowing, p)
			return p
		end,
	}
	return b, glowing
end

-- ---- Pieces more than one place has ------------------------------------------------------------------

function Kit.shade(c: string, k: number): string -- lighter (up to 1) or darker (down to -1)
	return "#" .. Color3.fromHex(c):Lerp(if k < 0 then Color3.new(0, 0, 0) else Color3.new(1, 1, 1), math.abs(k)):ToHex()
end
-- A four-sided peak standing on `at`, its sides in turn from `colors`.
function Kit.peak(b: Build, at: CFrame, w: number, h: number, colors: { string }, material: string?, t: number?)
	for k = 0, 3 do
		b.part("Corner", Vector3.new(w / 2, h, w / 2), at * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(-w / 4, h / 2, w / 4), colors[k % #colors + 1], material, t)
	end
end
-- A mountain: a peak and its shoulders, capped with `cap` if it's given.
function Kit.mountain(b: Build, at: CFrame, w: number, h: number, colors: { string }, k: number, cap: { string }?)
	Kit.peak(b, at, w, h, colors, "slate")
	if cap then
		Kit.peak(b, at * CFrame.new(0, h * 0.62, 0), w * 0.42, h * 0.405, cap, "plastic")
	end
	for i = 1, 3 do
		local a = k + i * 2.1
		local tall = h * (0.42 + 0.3 * Kit.hash(k * 7 + i, 3))
		local wide = w * (0.5 + 0.25 * Kit.hash(k * 7 + i, 4))
		local foot = at * CFrame.new(math.cos(a) * w * 0.3, 0, math.sin(a) * w * 0.3) * CFrame.Angles(0, a, 0)
		Kit.peak(b, foot, wide, tall, colors, "slate")
		if cap then
			Kit.peak(b, foot * CFrame.new(0, tall * 0.68, 0), wide * 0.35, tall * 0.345, cap, "plastic")
		end
	end
end
-- A boulder: two blocks and a wedge through one another, no two alike.
function Kit.rock(b: Build, at: CFrame, size: Vector3, color: string, k: number)
	local h = Kit.hash
	b.part("Block", size, at * CFrame.Angles(0.2 * (h(k, 201) - 0.5), h(k, 202) * 6, 0.24 * (h(k, 203) - 0.5)), color, "slate")
	b.part("Block", size * Vector3.new(0.82, 0.86, 0.82), at * CFrame.Angles(0.3, h(k, 202) * 6 + 0.8, 0.2), Kit.shade(color, 0.08), "slate")
	b.part("Wedge", size * Vector3.new(0.7, 0.6, 0.8), at * CFrame.new(0, size.Y * 0.42, 0) * CFrame.Angles(0, h(k, 204) * 6, 0), Kit.shade(color, -0.1), "slate")
end
-- A crag standing on `at`: rough courses of rock drawing in as they go up, broken off at the top.
-- `cap` (grass, snow, ash) lies on its shoulders.
function Kit.crag(b: Build, at: CFrame, w: number, h: number, color: string, k: number, cap: string?)
	local hh = Kit.hash
	local n = if b.low then 3 else 4
	for i = 0, n - 1 do
		local wide = w * (1.08 - 0.17 * i - 0.1 * hh(k, 211 + i))
		local tall = h / n * 1.25
		local y = h * (i + 0.5) / n
		local turn = CFrame.Angles(0.05 * (hh(k, 214 + i) - 0.5), hh(k, 217 + i) * 6, 0.09 * (hh(k, 220 + i) - 0.5))
		local shift = CFrame.new((hh(k, 223 + i) - 0.5) * w * 0.14, y, (hh(k, 226 + i) - 0.5) * w * 0.14)
		b.part("Block", Vector3.new(wide, tall, wide * 0.8), at * shift * turn, Kit.shade(color, 0.05 * (i % 2)), "slate")
		b.part("Block", Vector3.new(wide * 0.84, tall * 0.9, wide * 0.9), at * shift * turn * CFrame.Angles(0, 0.75, 0), Kit.shade(color, -0.07 + 0.03 * i), "slate")
		if cap and i > 0 then
			b.part("Block", Vector3.new(wide * 0.92, h * 0.02 + 1.5, wide * 0.76), at * shift * turn * CFrame.new(0, tall / 2 + 0.4, 0), cap, "plastic")
		end
	end
	local top = w * 0.46
	Kit.peak(b, at * CFrame.new(w * 0.05, h, 0) * CFrame.Angles(0, k, 0), top, h * 0.16, { color, Kit.shade(color, -0.1), Kit.shade(color, 0.08) }, "slate")
end
-- A fir, its boughs in tiers, with snow on them if `snow`.
function Kit.fir(b: Build, at: CFrame, h: number, color: string, k: number, snow: boolean?)
	b.part("Block", Vector3.new(h * 0.06, h * 0.3, h * 0.06), at * CFrame.new(0, h * 0.12, 0), "#4a3830", "plastic")
	local tiers = if b.low then 2 else 3
	for i = 1, tiers do
		local w = h * (0.52 - 0.12 * i)
		local tier = at * CFrame.new(0, h * (0.16 + 0.24 * (i - 1)), 0) * CFrame.Angles(0, k + i * 0.7, 0)
		Kit.peak(b, tier, w, h * 0.42, { color, Kit.shade(color, 0.07), Kit.shade(color, -0.12) }, "plastic")
		if snow and (i == tiers or not b.low) then
			Kit.peak(b, tier * CFrame.new(0, h * 0.17, 0), w * 0.62, h * 0.262, { "#e9f2ff", "#cfdff5" }, "plastic")
		end
	end
end
-- Things in the air that rush past as you go (rain, snow, embers, bubbles): where piece `i` is now
-- in a box of `size` that goes along with the camera, when they drift by `drift` studs a second.
function Kit.air(i: number, eye: Vector3, t: number, drift: Vector3, size: Vector3, near: number): Vector3
	local h = Kit.hash
	local at = Vector3.new(
		(h(i, 61) * size.X + drift.X * t - eye.X) % size.X - size.X / 2,
		(h(i, 62) * size.Y + drift.Y * t - eye.Y) % size.Y - size.Y / 2,
		(h(i, 63) * size.Z + drift.Z * t - eye.Z) % size.Z - size.Z / 2
	)
	-- (None right against the lens.)
	if at.Magnitude < near then
		at = at.Unit * near
	end
	return eye + at
end
-- The road itself: tarmac from s0 to s1 with its lines, `wide` across, a piece every `step`.
function Kit.road(b: Build, path: Path, s0: number, s1: number, wide: number, color: string, line: string)
	local step = 10
	for i = math.floor(s0 / step), math.floor(s1 / step) - 1 do
		local s = i * step + step / 2
		local at = path.road(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		b.part("Block", Vector3.new(wide, 2, step + 1.4), at * CFrame.new(0, -1, 0), color, "plastic")
		for side = -1, 1, 2 do
			b.part("Block", Vector3.new(0.5, 0.06, step + 1), at * CFrame.new(side * (wide / 2 - 2.4), 0.02, 0), "#eef0fa", "plastic")
		end
		if i % 2 == 0 then
			for x = -0.9, 0.9, 1.8 do
				b.part("Block", Vector3.new(0.7, 0.06, step - 1), at * CFrame.new(x, 0.03, 0), line, "plastic")
			end
		end
	end
end

-- A cog lying in the plane of `at` (its axle along Z), `r` to the tips of its teeth.
function Kit.cog(b: Build, at: CFrame, r: number, teeth: number, thick: number, color: string, dark: string)
	local body = r * 0.86
	-- (A rim of straight pieces round a hub on spokes: you see through it.)
	local n = math.max(8, math.floor(teeth / 2))
	local long = 2 * body * math.tan(math.pi / n)
	for i = 1, n do
		local turn = at * CFrame.Angles(0, 0, i * 2 * math.pi / n)
		b.part("Block", Vector3.new(long + 0.4, r * 0.2, thick), turn * CFrame.new(0, body - r * 0.1, 0), if i % 2 == 0 then color else Kit.shade(color, -0.08), "metal")
	end
	for i = 1, teeth do
		b.part("Block", Vector3.new(math.pi * r / teeth * 0.95, r * 0.17, thick * 0.9), at * CFrame.Angles(0, 0, i * 2 * math.pi / teeth) * CFrame.new(0, r * 0.92, 0), color, "metal")
	end
	for i = 0, if r > 24 then 2 else 1 do
		b.part("Block", Vector3.new(body * 1.8, r * 0.13, thick * 0.6), at * CFrame.Angles(0, 0, i * math.pi / (if r > 24 then 3 else 2)), dark, "metal")
	end
	b.part("Cylinder", Vector3.new(thick * 1.5, r * 0.46, r * 0.46), at * CFrame.Angles(0, math.pi / 2, 0), dark, "metal")
	b.part("Cylinder", Vector3.new(thick * 1.9, r * 0.2, r * 0.2), at * CFrame.Angles(0, math.pi / 2, 0), Kit.shade(color, 0.25), "metal")
end
-- A feather pointing up from `at`, `long` tall: a vane that narrows to its tip, and its quill.
function Kit.feather(b: Build, at: CFrame, long: number, wide: number, color: string, quill: string, material: string?)
	local thick = math.max(0.3, wide * 0.1)
	b.part("Block", Vector3.new(wide, long * 0.62, thick), at * CFrame.new(0, long * 0.35, 0), color, material)
	for side = -1, 1, 2 do
		b.part("Wedge", Vector3.new(thick, long * 0.34, wide / 2), at * CFrame.new(side * wide / 4, long * 0.83, 0) * CFrame.Angles(0, -side * math.pi / 2, 0), Kit.shade(color, 0.06), material)
	end
	b.part("Block", Vector3.new(wide * 0.12, long * 0.94, thick * 1.5), at * CFrame.new(0, long * 0.44, 0), quill, "metal")
end

-- What a moment of the ride looks like, handed to a set to pose what moves in it.
export type Moment = {
	t: number, -- seconds since the door went (it can be negative: still behind the door)
	d: number, -- how far along the road the camera is
	speed: number,
	u: number, -- 0..1 through the ride
	since: number, -- seconds since it arrived (negative on the way)
	cam: CFrame, -- in the place's own frame
	tint: Color3,
	calm: boolean, -- Settings > Reduce flashing
	low: boolean,
	-- Whether number `i` of many small things gets its turn this frame: each does every other one.
	due: (i: number) -> boolean,
	move: (p: BasePart, cf: CFrame) -> (),
	carry: (g: Group, cf: CFrame) -> (),
}
export type Set = {
	time: number, -- how long the ride takes
	speed: { number }, -- studs a second at its start and its end
	fov: { number },
	height: number,
	look: any, -- its light (client/DayNight's Indoor)
	shake: number,
	new: (b: Build, run: number) -> (Path, (m: Moment) -> (), ((d: number) -> number)?),
}

return Kit
