--!strict
-- GPS round Velora City (Kegan, 2026-12-15: "users should be able to select POI and a directional
-- arrow and directional line will appear in front of the users car throughout the city to the
-- location"). Pick a place on the city's full map (client/Popups/CityMap: tap its pin, then GO) and,
-- while you're inside the city limits:
--
--   - a glowing line runs along the road ahead of you, in the right-hand lane, round the corners
--     to the place, with white chevrons gliding along it the way to go; it fades out far ahead;
--   - an arrow floats in front of your car (or you, on foot), turning to point the way: round the
--     next corner as you come up to it, back the way you came if you've passed the turn;
--   - a beam of light stands over the place's stop, with its icon and name, so you can see it over
--     the rooftops;
--   - miss a turn and it finds a new way from where you are; get there and it says so and stops.
--
-- The way follows the streets (shared/CityRoute): never through the Raceway's closed streets.
-- Client-only parts (nobody else sees your route), no collisions, no shadows, nothing to hit or
-- query; hidden in the town view, in races, outside the city and up in the towers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TownCamera = require(script.Parent.TownCamera) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local HudClear = require(script.Parent.HudClear) :: any
local Ui = require(script.Parent.Ui)

local CityGps = {}

CityGps.HEX = "#9b5cff" -- the route's violet (the line, the arrow, the beam, the maps)
CityGps.COLOR = Color3.fromHex(CityGps.HEX)
CityGps.AHEAD = 420 -- how far ahead the line is drawn (studs)
CityGps.FADE = 160 -- ... fading out over its last this many
CityGps.WIDTH = 3.4 -- the line's width
CityGps.LIFT = 0.45 -- the line's middle over the road's top (its paint and zebras are lower)
CityGps.CHUNK = 30 -- the line's longest piece on a straight
CityGps.CHEVRON_GAP = 16 -- between the chevrons gliding along the line
CityGps.CHEVRONS = 10
CityGps.GLIDE = 9 -- studs a second they glide
CityGps.OFF_ROUTE = 26 -- this far off the line for a moment: find a new way from here
CityGps.ARRIVE = 24 -- this close to the stop: you're there

local player = Players.LocalPlayer

local Route: any = nil
local Map: any = nil
local Metro: any = nil
local function route(): any
	if not Route then
		local shared = ReplicatedStorage:WaitForChild("Shared")
		Route = require(shared:WaitForChild("CityRoute")) :: any
		Map = require(shared:WaitForChild("CityMap")) :: any
		Metro = require(shared:WaitForChild("Metro")) :: any
	end
	return Route
end

-- What's going on: the place, the way there (world polyline from CityRoute.lane), how far along it
-- you are, and a count that goes up whenever the maps should redraw the line.
local target: any = nil
local line: { { number } } = {}
local cum: { number } = {}
local total = 0
local progress = 0
local leg = 1
CityGps.version = 0
CityGps.changed = Instance.new("BindableEvent")
-- Called with the place when you get there (client/Popups/CityMap toasts it).
CityGps.onArrive = nil :: ((any) -> ())?

local function bump()
	CityGps.version += 1
	CityGps.changed:Fire()
end

-- ── Where you are ─────────────────────────────────────────────────────────────────────────────

local function rootPart(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function driving(): boolean
	return player:GetAttribute("Driving") == true
end

-- Whether the guide belongs on screen now (the route stays set while it's hidden).
local function showing(at: Vector3): boolean
	if player:GetAttribute("NeedsPlot") == true or not TownCamera.isWalking() or RaceLock.active() then
		return false
	end
	route()
	-- (A way of its own, client/Taxi's fares: shown wherever its owner says, Highvale and the
	-- highway too.)
	if target and target.way then
		return target.near == nil or target.near(at) == true
	end
	if not Map.inLimits(at.X, at.Y, at.Z) then
		return false
	end
	-- (Up a tower's lift, on a car park's top deck: not on the streets.)
	return at.Y < Metro.Y + 40
end

-- ── The way ───────────────────────────────────────────────────────────────────────────────────

local function setLine(pts: { { number } })
	line = pts
	cum = { 0 }
	for k = 2, #pts do
		local a, b = pts[k - 1], pts[k]
		cum[k] = cum[k - 1] + math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
	end
	total = cum[#cum] or 0
	progress, leg = 0, 1
end

-- A new way from where you stand (facing the way you face).
local function reroute(): boolean
	local R = route()
	local r = rootPart()
	if not (r and target) then
		return false
	end
	local p, look = r.CFrame.Position, r.CFrame.LookVector
	if target.way then
		local own = target.way(p.X, p.Z)
		if #own < 2 then
			if #line > 0 then
				setLine({})
				bump()
			end
			return false
		end
		setLine(own)
		bump()
		return true
	end
	local u, v = Metro.toCity(p.X, p.Z)
	local du, dv = Metro.toCity(look.X, look.Z)
	local pts = R.find(u, v, du, dv, target)
	if not pts then
		-- (Off the streets: try again from wherever you come out. Only redraw the maps once.)
		if #line > 0 then
			setLine({})
			bump()
		end
		return false
	end
	setLine(R.lane(pts))
	bump()
	return true
end

-- The point `s` studs along the line, and its leg.
local function pointAt(s: number): (Vector3, number)
	local k = leg
	while k > 1 and cum[k] > s do
		k -= 1
	end
	while k < #line - 1 and cum[k + 1] < s do
		k += 1
	end
	local a, b = line[k], line[k + 1] or line[k]
	local len = (cum[k + 1] or cum[k]) - cum[k]
	local f = if len > 1e-6 then math.clamp((s - cum[k]) / len, 0, 1) else 0
	return Vector3.new(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f), k
end

-- ── Parts ─────────────────────────────────────────────────────────────────────────────────────

local folder: Folder? = nil
local function bare(p: BasePart, color: Color3, material: Enum.Material)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

local function holder(): Folder
	if folder and folder.Parent then
		return folder :: Folder
	end
	local f = Instance.new("Folder")
	f.Name = "CityGps"
	f.Parent = workspace
	folder = f
	return f
end

-- The line: one part per piece, kept by its spot along the way ("leg:chunk"), so moving on only
-- trims the first and last pieces and adds or drops a few.
local pieces: { [string]: { part: BasePart, a: number, b: number, t: number } } = {}
local spare: { BasePart } = {}

local function piecePart(): BasePart
	local p = table.remove(spare)
	if p then
		return p
	end
	local n = Instance.new("Part")
	n.Name = "RouteLine"
	bare(n, CityGps.COLOR, Enum.Material.Neon)
	return n
end

local function dropPieces()
	for key, e in pieces do
		e.part.Parent = nil
		table.insert(spare, e.part)
		pieces[key] = nil
	end
end

-- The way's pieces from s0 to s1: { key, a, b } (a, b distances along it).
local function wanted(s0: number, s1: number): { { any } }
	local out = {}
	for k = 1, #line - 1 do
		local a, b = cum[k], cum[k + 1]
		if b <= s0 or a >= s1 or b - a < 1e-3 then
			continue
		end
		local n = math.max(1, math.ceil((b - a) / CityGps.CHUNK))
		local step = (b - a) / n
		for c = 0, n - 1 do
			local pa, pb = a + c * step, a + (c + 1) * step
			if pb <= s0 or pa >= s1 then
				continue
			end
			table.insert(out, { `{k}:{c}`, math.max(pa, s0), math.min(pb, s1), k })
		end
	end
	return out
end

-- How see-through the line is d studs ahead of you (fading out far ahead), in steps of 0.05.
local function fade(d: number): number
	local f = math.clamp((d - (CityGps.AHEAD - CityGps.FADE)) / CityGps.FADE, 0, 1)
	f = f * f * (3 - 2 * f)
	return math.floor((0.08 + f * 0.9) * 20 + 0.5) / 20
end

local function placeBar(part: BasePart, a: Vector3, b: Vector3, width: number, thick: number, lift: number, extend: number)
	local d = b - a
	local flatLen = math.sqrt(d.X * d.X + d.Z * d.Z)
	local len = math.sqrt(flatLen * flatLen + d.Y * d.Y)
	local mid = (a + b) / 2 + Vector3.new(0, lift, 0)
	part.Size = Vector3.new(width, thick, len + extend)
	-- (Turned by heading and slope, not CFrame.lookAt, which the previews' Lune turns the other way.)
	part.CFrame = CFrame.new(mid) * CFrame.Angles(0, math.atan2(-d.X, -d.Z), 0) * CFrame.Angles(math.atan2(d.Y, flatLen), 0, 0)
end

local function drawLine(f: Folder)
	local s0, s1 = progress - 6, math.min(total, progress + CityGps.AHEAD)
	local keep: { [string]: boolean } = {}
	for _, w in wanted(s0, s1) do
		local key, a, b, k = w[1], w[2], w[3], w[4]
		keep[key] = true
		local e = pieces[key]
		local t = fade((a + b) / 2 - progress)
		if not e then
			e = { part = piecePart(), a = -1, b = -1, t = -1 }
			pieces[key] = e
		end
		local pe = e :: any
		if math.abs(pe.a - a) > 0.05 or math.abs(pe.b - b) > 0.05 then
			pe.a, pe.b = a, b
			local pa = pointAt(a)
			local pb = pointAt(b)
			-- Round the bends the pieces are short; a little overlap closes the gap on their outside.
			local bend = (cum[k + 1] - cum[k]) < CityGps.CHUNK * 0.5
			placeBar(pe.part, pa, pb, CityGps.WIDTH, 0.1, CityGps.LIFT, if bend then 0.6 else 0)
		end
		if pe.t ~= t then
			pe.t = t
			pe.part.Transparency = t
		end
		if pe.part.Parent ~= f then
			pe.part.Parent = f
		end
	end
	for key, e in pieces do
		if not keep[key] then
			e.part.Parent = nil
			table.insert(spare, e.part)
			pieces[key] = nil
		end
	end
end

-- The chevrons: two white bars each, gliding along the near part of the line.
local chevrons: { { BasePart } } = {}
local function drawChevrons(f: Folder, now: number)
	local phase = (now * CityGps.GLIDE) % CityGps.CHEVRON_GAP
	for k = 1, CityGps.CHEVRONS do
		local c = chevrons[k]
		if not c then
			c = {}
			for _ = 1, 2 do
				local p = Instance.new("Part")
				p.Name = "RouteChevron"
				bare(p, Color3.new(1, 1, 1), Enum.Material.Neon)
				-- (Long and sharp: from the chase camera, low over the road, a wide one flattens to a dash.)
				p.Size = Vector3.new(0.75, 0.06, 3.6)
				table.insert(c, p)
			end
			chevrons[k] = c
		end
		local s = progress + 8 + phase + (k - 1) * CityGps.CHEVRON_GAP
		local ok = s < total - 4
		for _, p in c do
			if (p.Parent ~= nil) ~= ok then
				p.Parent = if ok then f else nil
			end
		end
		if ok then
			local at = pointAt(s)
			local ahead = pointAt(s + 1.5)
			local d = ahead - at
			local heading = math.atan2(-d.X, -d.Z)
			local base = CFrame.new(at + Vector3.new(0, CityGps.LIFT + 0.08, 0)) * CFrame.Angles(0, heading, 0)
			-- A "^" pointing ahead (-z): each bar's front end leans in to meet at the tip.
			local t = math.clamp(fade(s - progress) + 0.05, 0, 1)
			for side, p in c do
				local sx = if side == 1 then -1 else 1
				p.CFrame = base * CFrame.new(sx * 0.66, 0, 0.1) * CFrame.Angles(0, sx * math.rad(22), 0)
				if p.Transparency ~= t then
					p.Transparency = t
				end
			end
		end
	end
end

local function hideChevrons()
	for _, c in chevrons do
		for _, p in c do
			p.Parent = nil
		end
	end
end

-- The arrow: a flat violet arrow with an even white rim, floating ahead of you, leaning back toward
-- the camera at a fixed tilt. (Kegan, 2026-12-17: "looks weird and acts odd, not polished or
-- smooth". It used to turn its face 70% toward the camera every frame, so it stood up like a
-- billboard filling the screen on foot and wobbled with every camera move; its rim was lit plastic
-- that went grey at night and was thicker at the bottom than round the head; it was rebuilt (a
-- pop) whenever you got in or out of a car; and after being hidden it flew back across the city
-- from wherever it was last.)
CityGps.ARROW_CAR = 1.3 -- its size driving
CityGps.ARROW_FOOT = 0.42 -- ... and on foot (about as long as you are tall)
CityGps.ARROW_TILT = math.rad(42) -- how far its face leans up off flat, toward the camera
local arrow: Model? = nil
local arrowParts: { { part: BasePart, size: Vector3, at: CFrame } } = {}
local arrowAim: number? = nil -- its heading now (eases toward the way)
local arrowPos: Vector3? = nil -- where it floats now (eases toward its spot ahead of you)
local arrowFwd: Vector3? = nil -- the way you face, smoothed (so turning on foot swings it round, not jumps)
local arrowView: Vector3? = nil -- the flat way back toward the camera, smoothed
local arrowSize = 0 -- its size now (eases between car and foot)
local arrowGrow = 0 -- 0..1 as it pops in after being hidden
local arrowApplied = -1 -- the size its parts were last made at

local function buildArrow(f: Folder)
	if arrow then
		if arrow.Parent ~= f then
			arrow.Parent = f
		end
		return
	end
	arrowParts = {}
	arrowApplied = -1
	local m = Instance.new("Model")
	m.Name = "RouteArrow"
	local function add(shape: string, color: Color3, material: Enum.Material, size: Vector3, at: CFrame)
		local p: BasePart = if shape == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
		p.Name = "Arrow"
		bare(p, color, material)
		p.Size = size
		p.Parent = m
		table.insert(arrowParts, { part = p, size = size, at = at })
	end
	-- In the arrow's own frame (size 1): its tip toward -z, flat in x-z. The head is two wedges
	-- turned on their sides (a wedge's slope runs top-back to bottom-front; a quarter turn about z
	-- lays it flat), each half of the triangle; the shaft runs back from the head's base.
	local T, Tr = 0.6, 0.4 -- the arrow's thickness, and its rim's (sitting a little lower)
	local HALF, HEAD, SHAFT_W, SHAFT_L = 3.6, 4.6, 2.5, 4.8
	local RIM = 0.55 -- the rim's width, the same all the way round
	local RIM_Y = -0.16
	local function head(w: number, l: number, back: number, color: Color3, material: Enum.Material, thick: number, y: number)
		-- Left half: the wedge's right angle at the base's middle, so turned +90 about z.
		add("Wedge", color, material, Vector3.new(thick, w, l), CFrame.new(-w / 2, y, back - l / 2) * CFrame.Angles(0, 0, math.rad(90)))
		add("Wedge", color, material, Vector3.new(thick, w, l), CFrame.new(w / 2, y, back - l / 2) * CFrame.Angles(0, 0, math.rad(-90)))
	end
	-- The rim's head: the head's triangle grown about its incentre, which moves every edge out by
	-- exactly RIM (its base ends up RIM behind the head's).
	local inr = HALF * HEAD / (HALF + math.sqrt(HALF * HALF + HEAD * HEAD))
	local k = (inr + RIM) / inr
	-- Lit by its own glow (neon), so it stays clean white at night as well as by day.
	local rim = Color3.fromHex("#f6f0ff")
	head(HALF * k, HEAD * k, RIM, rim, Enum.Material.Neon, Tr, RIM_Y)
	add("Part", rim, Enum.Material.Neon, Vector3.new(SHAFT_W + RIM * 2, Tr, SHAFT_L + RIM), CFrame.new(0, RIM_Y, (SHAFT_L + RIM) / 2))
	-- The arrow.
	head(HALF, HEAD, 0, CityGps.COLOR, Enum.Material.Neon, T, 0)
	add("Part", CityGps.COLOR, Enum.Material.Neon, Vector3.new(SHAFT_W, T, SHAFT_L + 0.2), CFrame.new(0, 0, SHAFT_L / 2 - 0.1))
	m.Parent = f
	arrow = m
end

local function placeArrow(pose: CFrame, scale: number)
	-- (Resized only when its size moves: while it pops in, or eases between car and foot.)
	local resize = math.abs(scale - arrowApplied) > 0.002
	if resize then
		arrowApplied = scale
	end
	local list, cfs = {}, {}
	for _, e in arrowParts do
		if resize then
			e.part.Size = e.size * scale
		end
		table.insert(list, e.part)
		table.insert(cfs, pose * (CFrame.new(e.at.Position * scale) * e.at.Rotation))
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Forget where the arrow was, so it pops in fresh where you are next time it shows.
local function resetArrow()
	arrowAim, arrowPos, arrowFwd, arrowView = nil, nil, nil, nil
	arrowGrow = 0
end

-- The beam over the stop, with the place's icon and name.
local beam: Folder? = nil
local beamFor: string? = nil
local beamLabel: BillboardGui? = nil

local function buildBeam(f: Folder)
	if beam and beamFor == target.id then
		if beam.Parent ~= f then
			beam.Parent = f
		end
		return
	end
	if beam then
		beam:Destroy()
	end
	local R = route()
	local b = Instance.new("Folder")
	b.Name = "RouteBeam"
	beamFor = target.id
	local x, z, y
	if target.way then
		x, y, z = target.x, target.y, target.z
	else
		x, z = Metro.toWorld(target.u, target.v)
		y = R.groundY(target.u, target.v)
	end
	-- (Its owner has a light of its own over it: only the ring on the road.)
	local bareWay = target.ringOnly == true
	-- A soft column of light, and a glowing ring on the road under it.
	local col = Instance.new("Part")
	col.Name = "Column"
	col.Shape = Enum.PartType.Cylinder
	bare(col, CityGps.COLOR, Enum.Material.Neon)
	col.Transparency = 0.72
	col.Size = Vector3.new(240, 9, 9)
	col.CFrame = CFrame.new(x, y + 120, z) * CFrame.Angles(0, 0, math.rad(90))
	col.Parent = if bareWay then nil else b
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Shape = Enum.PartType.Cylinder
	bare(core, Color3.fromHex("#e9ddff"), Enum.Material.Neon)
	core.Transparency = 0.5
	core.Size = Vector3.new(240, 3, 3)
	core.CFrame = col.CFrame
	core.Parent = if bareWay then nil else b
	local ring = Instance.new("Part")
	ring.Name = "Ring"
	ring.Shape = Enum.PartType.Cylinder
	bare(ring, CityGps.COLOR, Enum.Material.Neon)
	ring.Transparency = 0.45
	ring.Size = Vector3.new(0.1, 26, 26)
	ring.CFrame = CFrame.new(x, y + CityGps.LIFT, z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = b
	if bareWay then
		beamLabel = nil
		b.Parent = f
		beam = b
		return
	end
	-- The place's tag: its icon on a violet disc over its name, a little way up the beam.
	local anchor = Instance.new("Part")
	anchor.Name = "Tag"
	bare(anchor, CityGps.COLOR, Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(x, y + 34, z)
	anchor.Parent = b
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.fromOffset(260, 96)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 6000
	gui.Adornee = anchor
	gui.Parent = anchor
	local disc = Ui.new("Frame", { Name = "Disc", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(50, 50), BackgroundColor3 = CityGps.COLOR, Parent = gui }, {
		Ui.round(),
		Ui.stroke(3, Ui.WHITE),
	})
	Ui.text({ Name = "Icon", Text = target.icon, TextSize = 30, Size = UDim2.fromScale(1, 1), Parent = disc })
	Ui.text({ Name = "Name", Text = string.upper(target.name), TextSize = 24, Stroke = 2.5, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.new(1, 0, 0, 30), Parent = gui })
	beamLabel = gui
	b.Parent = f
	beam = b
end

local function hideAll()
	if folder then
		folder.Parent = nil
	end
	resetArrow()
end

local function clearParts()
	dropPieces()
	hideChevrons()
	if beam then
		beam:Destroy()
		beam, beamFor, beamLabel = nil, nil, nil
	end
	resetArrow()
end

-- ── Public ────────────────────────────────────────────────────────────────────────────────────

-- The place being routed to (shared/CityRoute's), or nil.
function CityGps.target(): any
	return target
end

-- Whether the line's on screen now (client/GuidePill).
function CityGps.visible(): boolean
	local r = rootPart()
	return target ~= nil and #line >= 2 and r ~= nil and showing(r.CFrame.Position)
end

-- Route to the place with this id (nil stops). Returns whether a way was found from here.
function CityGps.set(id: string?): boolean
	local R = route()
	local p = if id then R.get(id) else nil
	clearParts()
	target = p
	setLine({})
	if not p then
		bump()
		return true
	end
	return reroute()
end

-- Route along a way of its own (client/Taxi's fares, in either city and on the highway): `t` is
-- { id, name, icon, x, y, z (the stop, for the beam and the maps), way = function(x, z) giving world
-- { x, y, z } points from there, near = function(at) whether to show it there (nil: anywhere),
-- ringOnly = true for just the ring on the road, no beam or tag (it has a light of its own),
-- bare = true for neither (client/GuideMe's clue circles: the exact spot stays the player's to find) }.
-- It never ends by itself: its owner sets nil (or another) when the stop is reached.
function CityGps.setWay(t: any?): boolean
	route()
	clearParts()
	target = t
	setLine({})
	if not t then
		bump()
		return true
	end
	return reroute()
end

-- The rest of the way, from where you are (world { x, z } points), for the maps.
function CityGps.remaining(): { { number } }
	local out = {}
	if #line < 2 then
		return out
	end
	local here = pointAt(progress)
	table.insert(out, { here.X, here.Z })
	for k = leg + 1, #line do
		table.insert(out, { line[k][1], line[k][3] })
	end
	return out
end

-- The whole way and where you are on it: its world { x, y, z } points (a new table only when the way is
-- new), the leg you're on, and your x and z along it.
function CityGps.way(): ({ { number } }, number, number, number)
	if #line < 2 then
		return line, 1, 0, 0
	end
	-- (`leg` itself is only looked at a few times a second.)
	local here, k = pointAt(progress)
	return line, k, here.X, here.Z
end

-- ── Every frame ───────────────────────────────────────────────────────────────────────────────

local lastCheck = 0
local offSince: number? = nil

local function step(dt: number)
	if not target then
		hideAll()
		return
	end
	local r = rootPart()
	if not r then
		hideAll()
		return
	end
	local at = r.CFrame.Position
	local now = os.clock()
	-- Every so often: are you still on the way, or did you miss a turn?
	if now - lastCheck > 0.25 then
		lastCheck = now
		if #line < 2 then
			if showing(at) then
				reroute()
			end
		else
			local R = route()
			local s, d, k = R.along(line, at.X, at.Z, math.max(1, leg - 2), leg + 12)
			if d > CityGps.OFF_ROUTE then
				-- (Maybe further along than we thought: look along all of it.)
				local s2, d2, k2 = R.along(line, at.X, at.Z)
				s, d, k = s2, d2, k2
			end
			if d > CityGps.OFF_ROUTE then
				offSince = offSince or now
				if now - (offSince :: number) > 0.6 and showing(at) then
					offSince = nil
					reroute()
				end
			else
				offSince = nil
				if k ~= leg then
					leg = k
					bump()
				end
				progress = s
				local stop = line[#line]
				local left = math.sqrt((stop[1] - at.X) ^ 2 + (stop[3] - at.Z) ^ 2)
				-- (A way of its own ends when its owner says: client/Taxi waits for the pickup.)
				if not target.way and total - progress < CityGps.ARRIVE and left < CityGps.ARRIVE + 6 then
					local was = target
					CityGps.set(nil)
					if CityGps.onArrive then
						task.spawn(CityGps.onArrive :: any, was)
					end
					hideAll()
					return
				end
			end
		end
	end
	if not showing(at) or #line < 2 then
		hideAll()
		return
	end
	-- Between checks, glide along with you (the line's start follows you smoothly).
	do
		local R = route()
		local s, d = R.along(line, at.X, at.Z, math.max(1, leg - 1), leg + 2)
		if d <= CityGps.OFF_ROUTE then
			progress = s
		end
	end
	local f = holder()
	f.Parent = workspace
	drawLine(f)
	drawChevrons(f, now)
	if not target.bare then
		buildBeam(f)
	end
	if beamLabel then
		-- (Not behind the HUD's top pills.)
		local tag = beamLabel.Adornee :: BasePart?
		beamLabel.Enabled = not (tag and HudClear.behind(tag.CFrame.Position, 130, 48))
	end
	-- The arrow: ahead of the car (or you), pointing at the way a little further on.
	local car = driving()
	buildArrow(f)
	-- Smoothing rates (per second, frame-rate independent): 1 - e^(-rate * dt) of the way each frame.
	local function ease(rate: number): number
		return 1 - math.exp(-rate * dt)
	end
	local look = r.CFrame.LookVector
	local fwdNow = Vector3.new(look.X, 0, look.Z)
	fwdNow = if fwdNow.Magnitude > 1e-3 then fwdNow.Unit else Vector3.new(0, 0, -1)
	-- (On foot you turn on the spot in a frame: the arrow swings round you instead of jumping.)
	local fwd = if arrowFwd then (arrowFwd :: Vector3):Lerp(fwdNow, ease(if car then 9 else 5)) else fwdNow
	fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else fwdNow
	arrowFwd = fwd
	-- (On foot it floats above head height: any lower and, from the camera behind you, your own
	-- head hid it. In a car it's up over the road's far end: lower, it covered the line and its
	-- chevrons on every straight, Kegan 2026-12-28: "the guide line in front of the car with arrows".)
	local ahead = if car then 24 else 12
	local high = if car then 15.5 else 5.5
	local want = Vector3.new(at.X, 0, at.Z) + fwd * ahead
	local road = if target.way then pointAt(progress).Y else route().groundY(Metro.toCity(at.X, at.Z))
	want = Vector3.new(want.X, math.max(road, at.Y - 3) + high, want.Z)
	-- (The way the line runs a little ahead, not the line toward a point on it: so a straight road
	-- gives a straight arrow wherever you are across it, and it swings round as the bend comes up.)
	local function tangent(s: number): Vector3
		local a, b = pointAt(s - 1.5), pointAt(s + 1.5)
		local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		return if d.Magnitude > 1e-4 then d.Unit else Vector3.zero
	end
	local lookS = if car then 34 else 14
	local to = tangent(progress + lookS) + tangent(progress + lookS * 0.5) * 0.6
	if to.Magnitude < 1e-3 then
		to = fwd
	end
	local aim = math.atan2(-to.X, -to.Z)
	-- Ease its turn and its glide (critically damped feel, no snapping).
	if arrowAim then
		local d = (aim - arrowAim + math.pi) % (2 * math.pi) - math.pi
		arrowAim = (arrowAim :: number) + d * ease(7)
	else
		arrowAim = aim
	end
	-- (Teleported, or back after being hidden: start where it belongs, don't fly across the city.)
	if arrowPos and ((arrowPos :: Vector3) - want).Magnitude > 60 then
		arrowPos = nil
		arrowGrow = 0
	end
	arrowPos = if arrowPos then (arrowPos :: Vector3):Lerp(want, ease(10)) else want
	-- Its size eases between car and foot; it pops in (a little overshoot) when it first shows.
	local sizeWant = if car then CityGps.ARROW_CAR else CityGps.ARROW_FOOT
	arrowSize = if arrowSize > 0 then arrowSize + (sizeWant - arrowSize) * ease(6) else sizeWant
	arrowGrow = math.min(1, arrowGrow + dt / 0.35)
	local g = arrowGrow - 1
	local pop = 1 + 2.2 * g * g * g + 1.2 * g * g -- back-out: 0 → ~1.06 → 1
	local scale = arrowSize * math.max(0.02, pop)
	local bob = math.sin(now * 2.2) * 0.22 * arrowSize
	local pos = (arrowPos :: Vector3) + Vector3.new(0, bob, 0)
	-- Its face leans a fixed way up off flat toward the camera (from straight on, an arrow leaning
	-- ahead; on a turn, one pointing round it), and that lean only follows the camera slowly and
	-- only round, never up and down: so it reads from behind the car without standing up like a
	-- billboard, and it doesn't wobble as the camera moves. (Lying flat it was seen edge on.)
	local cam = workspace.CurrentCamera
	local viewNow = -fwd
	if cam then
		local toCam = cam.CFrame.Position - pos
		toCam = Vector3.new(toCam.X, 0, toCam.Z)
		if toCam.Magnitude > 1e-3 then
			viewNow = toCam.Unit
		end
	end
	local view = if arrowView then (arrowView :: Vector3):Lerp(viewNow, ease(4)) else viewNow
	view = if view.Magnitude > 1e-3 then view.Unit else viewNow
	arrowView = view
	local face = Vector3.yAxis * math.cos(CityGps.ARROW_TILT) + view * math.sin(CityGps.ARROW_TILT)
	local dir = Vector3.new(-math.sin(arrowAim :: number), 0, -math.cos(arrowAim :: number))
	-- (The way in the face's plane: never zero, as the face never leans further than ARROW_TILT.)
	local way = (dir - face * dir:Dot(face)).Unit
	placeArrow(CFrame.fromMatrix(pos, way:Cross(face), face, -way), scale)
end

function CityGps.start()
	RunService.RenderStepped:Connect(step)
end
CityGps._step = step

return CityGps
