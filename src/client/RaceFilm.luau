--!strict
-- The moving pictures on the Race menu's front page: real cars, driven by real tyres and springs,
-- filmed by moving cameras in the place each card is about (shared/RaceFilms has the drives, shots
-- and sets; shared/CardDrive the driving). Each is a ViewportFrame over a painted sky.
--
--   RaceFilm.put(parent, "career", { w = 340, h = 190, center = { 0.6, 0.42 } })
--
-- It fades in over whatever the card already shows once it's built, a slice of a frame at a time,
-- and stops with the page. A drive is worked out once and kept; a set is kept while the menu's open
-- (RaceFilm.park before a page is cleared away).
--
-- A phone plays one card at a time, a shot each, and holds the others still in the middle of theirs.
-- So does a computer the films themselves slow down (three first, then one), until it has had some
-- good seconds. With Reduced Motion they're all stills.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RaceFilms = require(Shared:WaitForChild("RaceFilms")) :: any
local CardFilms = require(Shared:WaitForChild("CardFilms")) :: any
local CardDrive = require(Shared:WaitForChild("CardDrive")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Paint = require(Shared.Models:WaitForChild("Paint")) :: any
local venues = require(Shared:WaitForChild("Game"):WaitForChild("scene_venues")) :: any
local CardFilm = require(script.Parent:WaitForChild("CardFilm")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local DragStrip = require(script.Parent:WaitForChild("DragStrip")) :: any
local Farmland = require(script.Parent:WaitForChild("Farmland")) :: any
local ModelShelf = require(script.Parent:WaitForChild("ModelShelf")) :: any
local Motion = require(script.Parent:WaitForChild("Motion")) :: any
local Thumb = require(script.Parent:WaitForChild("Thumb")) :: any

local RaceFilm = {}

export type Look = { model: string, color: string, [string]: any } -- a car as the save has it
export type Options = {
	w: number, -- the picture's size, in the menu's units
	h: number,
	center: { number }?, -- where in the picture the cameras hold the car (0 to 1 across, and down)
	mine: Look?, -- your car, and the rival's
	rival: Look?,
	venue: string?, -- the race venue, for the films on a strip
	shape: number?, -- how wide a picture to keep the shots framed for (SHAPE)
	zindex: number?,
	under: { GuiObject }?, -- what it covers, hidden once it's in
}

-- The shape of picture the shots are framed for: a narrower one is filmed from wider, so the car
-- still fits across it.
local SHAPE = 1.6

type Scene = {
	key: string,
	id: string,
	smoke: string,
	shape: number?, -- the shape of picture its shots are framed for
	world: WorldModel,
	films: { any },
	rigs: { any },
	look: any,
	parts: { BasePart },
	cfs: { CFrame },
	puffs: { any },
	quads: { { part: BasePart, tex: Texture, at: number } },
	blobs: { BasePart },
	marks: { { part: BasePart, at: number } }, -- the rubber laid down, in order, and how much of it is so far
	laid: number,
	t: number,
}
type View = { scene: Scene?, frame: Frame, port: ViewportFrame, cam: Camera, o: Options, playing: boolean }

local scenes: { [string]: Scene } = {}
local shot: { [string]: { any } } = {} -- the drives, by film and cars' sizes

-- ---- Building it ---------------------------------------------------------------------------------

local function signature(q: Look?): string
	if not q then
		return "-"
	end
	local parts = { q.model, q.color }
	for _, k in { "finish", "stripe", "skin", "modSkin", "hat" } do
		table.insert(parts, tostring(q[k]))
	end
	for _, m in q.mods or {} do
		table.insert(parts, tostring(m))
	end
	return table.concat(parts, "/")
end

-- The venue whose strip there is: its own, or the one it's drawn over (scene/venues.ts base).
local function venueOf(id: string?): string
	local v = id or "main"
	if Builder.has(`race:{v}`) then
		return v
	end
	for _, q in venues.VENUES or {} do
		if q.id == v and q.base and Builder.has(`race:{q.base}`) then
			return q.base
		end
	end
	return "main"
end
RaceFilm.venueOf = venueOf

local function still(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
end

-- A flat picture lying in the world: a puff of smoke, the shade under a car.
local function sheet(name: string, key: string, size: Vector3, color: Color3, clear: number, face: Enum.NormalId): (BasePart, Texture)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	still(p)
	local tex = Instance.new("Texture")
	tex.Face = face
	tex.Color3 = color
	tex.Transparency = clear
	tex.StudsPerTileU, tex.StudsPerTileV = size.X, if face == Enum.NormalId.Top then size.Z else size.Y
	tex:SetAttribute("Key", `auratex:{key}`)
	local art = AuraTextures[key]
	if art and art.id ~= 0 then
		Pictures.set(tex, "Texture", art.id)
	end
	tex.Parent = p
	return p, tex
end

-- How far each piece is from where the cameras go, at its nearest: what melts into the distance.
local function eyes(film: any): { vector }
	local out = {}
	for i = 1, #film.view, 40 do
		table.insert(out, film.view[i].p)
	end
	return out
end
local function haze(p: BasePart, look: any, list: { vector })
	local at = vector.create(p.CFrame.X, p.CFrame.Y, p.CFrame.Z)
	local d = math.huge
	for _, e in list do
		d = math.min(d, vector.magnitude(at - e))
	end
	-- (A thing as wide as the land itself has its near side here.)
	if math.max(p.Size.X, p.Size.Z) > 500 then
		return
	end
	local k = RaceFilms.haze(look, d)
	if k > 0.01 then
		p.Color = p.Color:Lerp(Color3.fromHex(look.fog), k)
		if k > 0.4 then
			p.Material = Enum.Material.SmoothPlastic
		end
	end
end

-- Capital letters as strokes: from and to, in halves of the letter's width and height.
local STROKES: { [string]: { { number } } } = {
	A = { { 0, 0, 1, 2 }, { 1, 2, 2, 0 }, { 0.45, 0.7, 1.55, 0.7 } },
	B = { { 0, 0, 0, 2 }, { 0, 2, 1.7, 2 }, { 0, 1, 1.8, 1 }, { 0, 0, 1.8, 0 }, { 1.7, 1, 1.7, 2 }, { 1.9, 0, 1.9, 1 } },
	C = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 0, 2, 0 } },
	D = { { 0, 0, 0, 2 }, { 0, 2, 1.5, 2 }, { 0, 0, 1.5, 0 }, { 1.5, 2, 2, 1.4 }, { 2, 1.4, 2, 0.6 }, { 2, 0.6, 1.5, 0 } },
	E = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 1, 1.6, 1 }, { 0, 0, 2, 0 } },
	F = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 1, 1.6, 1 } },
	G = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 0, 2, 0 }, { 2, 0, 2, 0.95 }, { 1.1, 0.95, 2, 0.95 } },
	H = { { 0, 0, 0, 2 }, { 2, 0, 2, 2 }, { 0, 1, 2, 1 } },
	I = { { 1, 0, 1, 2 } },
	J = { { 2, 0, 2, 2 }, { 0, 0, 2, 0 }, { 0, 0, 0, 0.7 } },
	K = { { 0, 0, 0, 2 }, { 0, 0.9, 2, 2 }, { 0.5, 1.2, 2, 0 } },
	L = { { 0, 0, 0, 2 }, { 0, 0, 2, 0 } },
	M = { { 0, 0, 0, 2 }, { 0, 2, 1, 0.8 }, { 1, 0.8, 2, 2 }, { 2, 0, 2, 2 } },
	N = { { 0, 0, 0, 2 }, { 0, 2, 2, 0 }, { 2, 0, 2, 2 } },
	O = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 0, 2, 0 }, { 2, 0, 2, 2 } },
	P = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 0.9, 2, 0.9 }, { 2, 0.9, 2, 2 } },
	Q = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 0, 2, 0 }, { 2, 0, 2, 2 }, { 1.2, 0.8, 2.2, -0.2 } },
	R = { { 0, 0, 0, 2 }, { 0, 2, 2, 2 }, { 0, 0.9, 2, 0.9 }, { 2, 0.9, 2, 2 }, { 0.8, 0.9, 2, 0 } },
	S = { { 0, 2, 2, 2 }, { 0, 1, 0, 2 }, { 0, 1, 2, 1 }, { 2, 0, 2, 1 }, { 0, 0, 2, 0 } },
	T = { { 1, 0, 1, 2 }, { 0, 2, 2, 2 } },
	U = { { 0, 0, 0, 2 }, { 0, 0, 2, 0 }, { 2, 0, 2, 2 } },
	V = { { 0, 2, 1, 0 }, { 1, 0, 2, 2 } },
	W = { { 0, 2, 0.5, 0 }, { 0.5, 0, 1, 1.4 }, { 1, 1.4, 1.5, 0 }, { 1.5, 0, 2, 2 } },
	X = { { 0, 0, 2, 2 }, { 0, 2, 2, 0 } },
	Y = { { 0, 2, 1, 1 }, { 2, 2, 1, 1 }, { 1, 0, 1, 1 } },
	Z = { { 0, 2, 2, 2 }, { 0, 0, 2, 2 }, { 0, 0, 2, 0 } },
	["!"] = { { 1, 0.75, 1, 2 }, { 1, 0, 1, 0.02 } },
}
-- Writes `text` on a board's back face (its +z), or on a face of `size` whose middle and way out (+z)
-- are `at`. False if it holds something there's no letter for.
local function letter(board: BasePart, text: string, ink: Color3, into: Instance, at: CFrame?, face: Vector3?): boolean
	local words = string.upper(text)
	for c in string.gmatch(words, ".") do
		if c ~= " " and not STROKES[c] then
			return false
		end
	end
	local size = face or Vector3.new(board.Size.X, board.Size.Y, 0)
	local front = at or board.CFrame * CFrame.new(0, 0, board.Size.Z / 2)
	local tall = math.min(size.Y * 0.56, size.X * 0.86 / (#words * 0.86))
	local wide, thick = tall * 0.56, tall * 0.21
	local x = -(#words * tall * 0.86 - tall * 0.3) / 2
	for c in string.gmatch(words, ".") do
		for k, q in STROKES[c] or {} do
			local x0, y0, x1, y1 = x + q[1] * wide / 2, (q[2] / 2 - 0.5) * tall, x + q[3] * wide / 2, (q[4] / 2 - 0.5) * tall
			local p = Instance.new("Part")
			p.Name = "Letter"
			p.Size = Vector3.new(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + thick, thick, 0.12)
			p.Color = ink
			p.Material = Enum.Material.SmoothPlastic
			-- (Each stroke a hair further out than the last, so crossing ones don't flicker.)
			p.CFrame = front * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, k * 0.012) * CFrame.Angles(0, 0, math.atan2(y1 - y0, x1 - x0))
			still(p)
			p.Parent = into
		end
		x += tall * 0.86
	end
	return true
end

-- Which way each side of a part faces: turns a frame's +z out of it, the words the right way up.
local SIDES: { [string]: CFrame } = {
	Back = CFrame.new(),
	Front = CFrame.Angles(0, math.pi, 0),
	Right = CFrame.Angles(0, math.pi / 2, 0),
	Left = CFrame.Angles(0, -math.pi / 2, 0),
}
-- Lays the words on every sign in `root` that can be read from `eye`, up to `far` studs off, for a
-- picture in a ViewportFrame (which draws no writing on things).
function RaceFilm.words(root: Instance, eye: Vector3, far: number)
	for _, gui in root:GetDescendants() do
		local p = gui.Parent
		if not gui:IsA("SurfaceGui") or not p or not p:IsA("BasePart") or not SIDES[gui.Face.Name] then
			continue
		end
		local label = gui:FindFirstChildWhichIsA("TextLabel", true)
		if not label or label.Text == "" then
			continue
		end
		local side = gui.Face == Enum.NormalId.Left or gui.Face == Enum.NormalId.Right
		local size = Vector3.new(if side then p.Size.Z else p.Size.X, p.Size.Y, if side then p.Size.X else p.Size.Z)
		local at = p.CFrame * SIDES[gui.Face.Name] * CFrame.new(0, 0, size.Z / 2)
		local off = eye - at.Position
		-- (Further off, the words stand further out: too close to their board they flicker into it.)
		at *= CFrame.new(0, 0, off.Magnitude * 0.0008)
		if off.Magnitude < far and off:Dot(-at.LookVector) > off.Magnitude * 0.12 then
			-- (A name with a number in it has no letters here: its board cheers without it.)
			local text = label.Text
			if letter(p, text, label.TextColor3, root, at, size) or (string.sub(text, 1, 3) == "GO " and letter(p, "GO!", label.TextColor3, root, at, size)) then
				if label.BackgroundTransparency < 1 then
					p.Color = label.BackgroundColor3
				end
				p:SetAttribute("Lettered", true)
				gui:Destroy()
			end
		end
	end
end

-- The car a racer drives, dressed.
local function carOf(who: any, o: Options, venue: string): Model?
	local q: Look? = if who.who == "mine" then o.mine elseif who.who == "rival" then o.rival else nil
	if not q then
		q = { model = who.car, color = who.color }
	end
	local look = q :: Look
	local src = ModelShelf.find("Cars", look.model)
	if not src then
		return nil
	end
	local m = (src :: Model):Clone()
	Thumb.dress(m, look.model, Paint.jobOf(look), look.hat, look.mods, look.panels, look.trim, look.skin, look.modSkin)
	if Builder.boxed(m) then
		m:Destroy()
		return nil
	end
	return m
end

-- Everything in one film, built. `rest` is called often (it waits for the next frame, or gives up).
function RaceFilm.build(id: string, key: string, o: Options, rest: () -> ()): Scene?
	local def = RaceFilms.get(id)
	local low = Detail.low()
	local venue = venueOf(o.venue)
	local look = def.look or RaceFilms.VENUES[venue] or RaceFilms.VENUES.main
	local smoke = def.smoke
	local racers = def.racers
	local card = RaceFilms.CARD[id]
	if card == "week" then
		local list = if id == "week" then RaceFilms.WEEK else RaceFilms.WEEK2
		local pick = list[venue] or list.main
		racers = { { car = pick.car, color = pick.color, drives = def.racers[1].drives } }
		smoke = pick.smoke
	elseif card == "next" then
		smoke = (RaceFilms.WEEK[venue] or RaceFilms.WEEK.main).smoke
	end
	-- (The strip's own shapes first: without them there's no place to drive in.)
	if def.venue and not Builder.complete(`race:{venue}`) then
		return nil
	end
	local rigs, cars, names, drives = {}, {}, {}, {}
	local models: { Model } = {}
	local function drop()
		for _, m in models do
			m:Destroy()
		end
	end
	for n, r in racers do
		local m = carOf(r, o, venue)
		if not m then
			drop()
			return nil
		end
		table.insert(models, m)
		local model = if r.who == "mine" then (o.mine :: Look).model elseif r.who == "rival" and o.rival then o.rival.model else r.car
		rigs[n] = CardFilm.rig(m, model)
		cars[n] = rigs[n].car
		names[n] = model
		drives[n] = r.drives
		rest()
	end
	local k = `{id}|{table.concat(names, "|")}`
	local films = shot[k]
	if not films then
		films = RaceFilms.shoot({ racers = racers, legs = def.legs }, cars, rest)
		shot[k] = films
	end
	local lead = films[1]
	local world = Instance.new("WorldModel")
	world.Name = "Film"
	local from = eyes(lead)
	-- What this very picture shows of the place, from end to end: only that is built.
	local aspect = o.w / math.max(1, o.h) * 1.1
	local small = if low then def.least or 0.05 else def.small or 0.03
	local eye = { view = table.create(#lead.view) }
	for i, v in lead.view do
		local at, fov = RaceFilm.camera(lead, (i - 1) / CardDrive.FPS, o.w, o.h, o.center or { 0.5, 0.5 }, o.shape or def.shape)
		local look = at.LookVector
		eye.view[i] = { p = v.p, a = v.p + vector.create(look.X, look.Y, look.Z), fov = fov, tilt = v.tilt }
	end
	-- (A tall picture is filmed from wider: as small a thing is smaller in it.)
	small *= math.tan(math.rad(lead.view[1].fov) / 2) / math.tan(math.rad(eye.view[1].fov) / 2)
	local function place(p: BasePart)
		still(p)
		-- (A ViewportFrame draws no writing on things: a sign's words are laid on it in strokes.)
		local gui = p:FindFirstChildWhichIsA("SurfaceGui")
		if gui then
			local label = gui:FindFirstChildWhichIsA("TextLabel", true)
			if label and gui.Face == Enum.NormalId.Back and p.Size.Y > 2.9 then
				local ink = label.TextColor3
				if low or not letter(p, label.Text, ink, world) then
					p.Color = ink:Lerp(p.Color, 0.15)
				end
			end
			gui:Destroy()
		end
		haze(p, look, from)
		p.Parent = world
	end
	local marks = {}
	if def.set or def.venue then
		local list = if def.set then def.set(lead) else {}
		rest()
		-- The rubber they lay down.
		for n, film in films do
			if card ~= "garage" and (n == 1 or not low) then
				local lines = { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = {} }
				RaceFilms.rubber(lines.pieces, film, cars[n], 0.05 + n * 0.01, look.mark)
				table.insert(list, lines)
			end
		end
		for _, q in (CardFilms.seen(eye, list, nil, aspect, small, rest)) do
			local at = CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw, 0) * CFrame.Angles(0, 0, q.tilt)
			for _, p in q.pieces do
				if p.s == "Model" then
					local m = CardFilm.prop(p, at)
					if m then
						for _, d in m:GetDescendants() do
							if d:IsA("BasePart") then
								place(d)
							end
						end
						m:Destroy()
					end
				elseif not p.text and not p.wire then
					local made = Farmland.make(p, at)
					place(made)
					if p.at then
						made.Transparency = 1
						table.insert(marks, { part = made, at = p.at })
					end
				end
				rest()
			end
		end
	end
	if def.venue then
		-- The race's own strip and scenery (client/DragStrip), only what the cameras ever see of it.
		local found: { any } = {}
		local holder = Instance.new("Model")
		local scene, far = Builder.venue(venue)
		if scene then
			scene:PivotTo(CFrame.new())
			scene.Parent = holder
		end
		rest()
		if far then
			-- (In a race the horizon rides along with the camera.)
			far:PivotTo(CFrame.new(0, 0, 270))
			far.Parent = holder
		end
		rest()
		if venue == "main" then
			DragStrip.mainStreet(holder, 70, Vector3.zero)
			rest()
		end
		for _, d in holder:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local at = d.CFrame
				local size = d.Size
				local long = math.max(size.X, size.Y, size.Z)
				-- (A thin post counts for more than it's wide, or what it holds up is left in the air.)
				local post = if long < 9 and at.Y - long / 2 < 1 then long * 0.5 else 0
				table.insert(found, { n = d.Name, s = "Part", u = at.X, y = at.Y, v = at.Z, w = size.X, h = size.Y, d = size.Z, whole = post, part = d })
			end
		end
		rest()
		for _, q in (CardFilms.seen(eye, { { x = 0, y = 0, z = 0, yaw = 0, tilt = 0, pieces = found } }, nil, aspect, small, rest)) do
			for _, p in q.pieces do
				place(p.part)
				rest()
			end
		end
		holder:Destroy()
	end
	local parts: { BasePart } = {}
	local blobs: { BasePart } = {}
	for n, m in models do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				still(d)
			end
		end
		for _, p in rigs[n].parts do
			table.insert(parts, p)
		end
		m.Parent = world
		local c = cars[n]
		local blob = sheet("Shade", "glow", Vector3.new(c.width * 1.75, 0.05, c.length * 1.55), Color3.new(0, 0, 0), 0.12, Enum.NormalId.Top)
		blob.Parent = world
		blobs[n] = blob
	end
	local puffs = if card == "garage" then {} else RaceFilms.puffs(films, cars, drives)
	local quads = {}
	if #puffs > 0 then
		-- (The pictures are of grey smoke; a picture can be tinted past white.)
		local tone = Color3.fromHex(smoke)
		local bright = Color3.new(tone.R * 1.5, tone.G * 1.5, tone.B * 1.5)
		for _ = 1, RaceFilms.PUFFS do
			local p, tex = sheet("Smoke", "smoke", Vector3.new(4, 4, 0.05), bright, 1, Enum.NormalId.Front)
			p.Parent = world
			table.insert(quads, { part = p, tex = tex, at = 0 })
		end
	end
	table.sort(marks, function(a, b)
		return a.at < b.at
	end)
	return { marks = marks, laid = 0, key = key, id = id, smoke = smoke, shape = def.shape, world = world, films = films, rigs = rigs, look = look, parts = parts, cfs = table.create(#parts), puffs = puffs, quads = quads, blobs = blobs, t = 0 }
end

-- ---- Playing it ----------------------------------------------------------------------------------

-- Where the camera is at `t` seconds, for a picture `w` by `h` with the car held at `center`.
function RaceFilm.camera(film: any, t: number, w: number, h: number, center: { number }, framed: number?): (CFrame, number)
	local i, j, f = CardDrive.at(film, t)
	local a, b = film.view[i], film.view[j]
	local p: vector, aim: vector = a.p + (b.p - a.p) * f, a.a + (b.a - a.a) * f
	local shape = w / math.max(1, h)
	if shape < 1 then
		-- (A tall picture has no room for the road behind: aimed nearer the car itself.)
		local c = film.car[i].p + (film.car[j].p - film.car[i].p) * f
		aim += (c + vector.create(0, 2, 0) - aim) * 0.65
	end
	-- (Held off the middle there's less room on the near side: filmed from a little wider.)
	local room = math.min(center[1], 1 - center[1]) * 2
	local wide = math.max(1, (framed or SHAPE) / (shape * (0.45 + 0.55 * room)))
	local th = math.tan(math.rad(a.fov + (b.fov - a.fov) * f) / 2) * wide
	local d = aim - p
	-- (Aimed about the origin, then moved: lookAt from far out rounds the aim and stutters.)
	local rot = CFrame.lookAt(Vector3.zero, Vector3.new(d.x, d.y, d.z))
	local yaw = CFrame.Angles(0, math.atan((center[1] * 2 - 1) * th * shape), 0)
	local pitch = CFrame.Angles(math.atan((center[2] * 2 - 1) * th), 0, 0)
	return CFrame.new(p.x, p.y, p.z) * yaw * rot * pitch * CFrame.Angles(0, 0, a.tilt + (b.tilt - a.tilt) * f), math.deg(math.atan(th)) * 2
end

-- Puts everything in a scene where it is at `t` seconds. Returns the camera.
function RaceFilm.show(s: Scene, t: number, o: Options): (CFrame, number)
	local lead = s.films[1]
	t %= lead.time
	s.t = t
	local at, fov = RaceFilm.camera(lead, t, o.w, o.h, o.center or { 0.5, 0.5 }, o.shape or s.shape)
	local i, j, f = CardDrive.at(lead, t)
	local n = 0
	for k, film in s.films do
		for _, cf in CardFilm.pose(s.rigs[k], film, i, j, f) do
			n += 1
			s.cfs[n] = cf
		end
		local body = CardFilm.frame(film, i, j, f)
		local look = body.LookVector
		s.blobs[k].CFrame = CFrame.new(body.X, 0.12 + k * 0.01, body.Z) * CFrame.Angles(0, math.atan2(look.X, look.Z), 0)
	end
	-- (The road's clean again when the film comes round.)
	local gone = t * CardDrive.FPS - 3
	while s.laid < #s.marks and s.marks[s.laid + 1].at <= gone do
		s.laid += 1
		s.marks[s.laid].part.Transparency = 0
	end
	while s.laid > 0 and s.marks[s.laid].at > gone do
		s.marks[s.laid].part.Transparency = 1
		s.laid -= 1
	end
	if #s.quads > 0 then
		local now = t * CardDrive.FPS + 1
		local used = 0
		for _, q in s.puffs do
			if q.at > now then
				break
			end
			local age = (now - q.at) / CardDrive.FPS
			if age < q.life and used < #s.quads then
				used += 1
				local quad = s.quads[used]
				local p, size, clear = RaceFilms.puff(q, age)
				local spot = Vector3.new(p.x, p.y, p.z)
				-- (Faded out as it comes up to the lens, never a grey sheet across the picture.)
				local near = math.clamp((spot - at.Position).Magnitude / 9 - 0.55, 0, 1)
				quad.part.Size = Vector3.new(size, size, 0.05)
				quad.part.CFrame = (at.Rotation * CFrame.Angles(0, math.pi, 0)) + spot
				-- (The picture is sixteen in a square, a billow ageing.)
				local cell = math.clamp(math.floor(age / q.life * 16), 0, 15)
				quad.tex.StudsPerTileU, quad.tex.StudsPerTileV = size * 4, size * 4
				quad.tex.OffsetStudsU, quad.tex.OffsetStudsV = (cell % 4) * size, (cell // 4) * size
				quad.tex.Transparency = 1 - (1 - clear) * near
			end
		end
		for k = used + 1, #s.quads do
			if s.quads[k].tex.Transparency < 1 then
				s.quads[k].tex.Transparency = 1
			end
		end
	end
	return at, fov
end

local views: { View } = {}
local busy = false -- a set's being built
local running: RBXScriptConnection? = nil
local turn, turnLeft = 1, 0 -- whose go it is when they don't all play, and for how long
local TURN = 2.75
-- How many play at once, by how the frames come. A computer that's slow with no films on (a busy town
-- behind the menu) isn't slow because of them: `usual` is its pace without, and only frames well
-- behind that count. After WAIT good seconds it tries more again, waiting longer each time it has to
-- go back.
local ALL = 99
local STEPS = { ALL, 3, 1 }
local level = 1
local usual, pace = 1 / 60, 1 / 60
local slow, good, wait = 0, 0, 12

local function keepUp(dt: number)
	pace += (math.min(dt, 0.1) - pace) * math.min(1, dt / 0.7)
	if pace > math.max(0.0235, usual * 1.35) then
		slow += dt
		good = 0
		if slow > 3 and level < #STEPS then
			level += 1
			slow = 0
		end
	else
		slow = math.max(0, slow - dt)
		good += dt
		if level > 1 and good > wait then
			level -= 1
			good = 0
			wait = math.min(wait * 2, 120)
		end
	end
end
-- How frames come while no film's on, a light watch kept all the time.
RunService.RenderStepped:Connect(function(dt)
	if not running and dt < 0.2 then
		usual += (dt - usual) * math.min(1, dt / 3)
	end
end)

local function draw(v: View, dt: number)
	local s = v.scene :: Scene
	local at, fov = RaceFilm.show(s, s.t + dt, v.o)
	if s.world:IsA("WorldModel") then
		s.world:BulkMoveTo(s.parts, s.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	v.cam.CFrame = at
	v.cam.FieldOfView = fov
end

local function shown(v: View): boolean
	return v.frame:IsDescendantOf(game) and v.scene ~= nil
end

local function step(dt: number)
	for i = #views, 1, -1 do
		if not views[i].frame.Parent then
			table.remove(views, i)
		end
	end
	if #views == 0 then
		if running then
			running:Disconnect()
			running = nil
		end
		return
	end
	-- (Not while the sets are still being built.)
	if not busy then
		keepUp(dt)
	end
	-- (A stall holds the film rather than skipping it on.)
	local by = math.min(dt, 0.05)
	local most = RaceFilm.force or if Detail.low() then 1 else STEPS[level]
	if most < #views then
		turnLeft -= by
		if turnLeft <= 0 then
			turn += most
			turnLeft = TURN
		end
	end
	local on = 0
	for k = 0, #views - 1 do
		local v = views[(turn + k - 1) % #views + 1]
		if on < most and shown(v) then
			on += 1
			draw(v, by)
		end
	end
end
-- For the Studio check: how many may play at once now, and the pace it goes by; `force` sets how many.
RaceFilm.force = nil :: number?
function RaceFilm.pace(): (number, number, number)
	return if Detail.low() then 1 else STEPS[level], pace, usual
end

-- Which of each card's films is on (RaceFilms.TAKES): the next one every time the menu's opened.
local visit = math.random(0, 1)
-- Takes the sets off a page about to be cleared, so the next one needn't build them again.
function RaceFilm.park()
	for _, v in views do
		if v.scene then
			v.scene.world.Parent = nil
			v.scene = nil
		end
		v.playing = false
	end
	table.clear(views)
end
-- The menu's closing: lets go of them.
function RaceFilm.drop()
	visit += 1
	RaceFilm.park()
	for k, s in scenes do
		s.world:Destroy()
		scenes[k] = nil
	end
end

-- A film in `parent`, from its top left corner. It shows nothing (the sky neither) until it's ready.
function RaceFilm.put(parent: GuiObject, card: string, o: Options): Frame
	local id = RaceFilms.take(card, visit)
	local frame = Instance.new("Frame")
	frame.Name = "Film"
	frame.Size = UDim2.fromOffset(o.w, o.h)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	frame.ZIndex = o.zindex or 2
	frame:SetAttribute("Flat", true)
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Parent = frame
	local port = Instance.new("ViewportFrame")
	port.Name = "Picture"
	port.Size = UDim2.fromScale(1, 1)
	port.BackgroundTransparency = 1
	port.ImageTransparency = 1
	port.ZIndex = frame.ZIndex
	port:SetAttribute("Film", card)
	local cam = Instance.new("Camera")
	cam.Parent = port
	port.CurrentCamera = cam
	port.Parent = frame
	frame.Parent = parent
	local v: View = { scene = nil, frame = frame, port = port, cam = cam, o = o, playing = false }
	table.insert(views, v)

	local venue = venueOf(o.venue)
	local key = `{id}|{venue}|{math.floor(o.w / math.max(1, o.h) * 10)}|{if card == "next" or card == "garage" then signature(o.mine) else ""}|{if card == "next" then signature(o.rival) else ""}`
	local function ready(s: Scene, now: boolean)
		v.scene = s
		local look = s.look
		sky.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex(look.top)), ColorSequenceKeypoint.new(0.62, Color3.fromHex(look.low)), ColorSequenceKeypoint.new(1, Color3.fromHex(look.low)) })
		port.Ambient = Color3.fromHex(look.ambient)
		port.LightColor = Color3.fromHex(look.light)
		port.LightDirection = Vector3.new(look.dir[1], look.dir[2], look.dir[3])
		s.world.Parent = port
		if s.t == 0 then
			-- (Not all from the top at once, and a still is of the middle of a slide.)
			s.t = 1.3
		end
		draw(v, 0)
		local function covered()
			for _, g in o.under or {} do
				g.Visible = false
			end
		end
		if now then
			frame.BackgroundTransparency, port.ImageTransparency = 0, 0
			covered()
		else
			local info = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
			local tw = TweenService:Create(frame, info, { BackgroundTransparency = 0 })
			tw.Completed:Once(covered)
			tw:Play()
			TweenService:Create(port, info, { ImageTransparency = 0 }):Play()
		end
		if not Motion.reduced() and not running then
			running = RunService.RenderStepped:Connect(step)
		end
	end
	local kept = scenes[key]
	if kept and pcall(function()
		kept.world.Parent = nil
	end) then
		ready(kept, true)
		return frame
	end
	scenes[key] = nil
	task.spawn(function()
		-- One set at a time, in the order the cards are drawn; and not while the menu's still
		-- sliding in.
		task.wait(0.3)
		while busy and frame.Parent do
			task.wait()
		end
		if not frame:IsDescendantOf(game) then
			return
		end
		busy = true
		local budget = if Detail.low() then 0.0025 else 0.005
		local from = os.clock()
		local function rest()
			if os.clock() - from > budget then
				task.wait()
				from = os.clock()
				if not frame:IsDescendantOf(game) then
					error("closed", 0)
				end
			end
		end
		local got: Scene? = nil
		-- (A car's or a strip's shapes may still be on their way just after joining.)
		for _ = 1, 20 do
			local ok, s = pcall(RaceFilm.build, id, key, o, rest)
			if not ok then
				if s ~= "closed" then
					warn(`RaceFilm {id}: {s}`)
				end
				break
			end
			if s then
				got = s
				break
			end
			busy = false
			task.wait(1)
			if not frame:IsDescendantOf(game) then
				return
			end
			busy = true
		end
		busy = false
		if got then
			if frame:IsDescendantOf(game) then
				-- (Your car changed: the set with the one before goes.)
				for k, old in scenes do
					if RaceFilms.CARD[old.id] == card and k ~= key then
						old.world:Destroy()
						scenes[k] = nil
					end
				end
				scenes[key] = got
				ready(got, false)
			else
				got.world:Destroy()
			end
		end
	end)
	return frame
end

return RaceFilm
