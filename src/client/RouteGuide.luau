--!strict
-- Where a race or time trial goes, while you're in one (client/Trials drives it):
--   - arrows painted along the whole route on the road, in the route's colour;
--   - a big arrow under the timer that always points at the next ring;
--   - a little map of the route beside the timer, with you and the next ring on it.
-- So nobody has to guess which way to turn when the next ring is round a corner.

local Players = game:GetService("Players")

local Ui = require(script.Parent.Ui)

local RouteGuide = {}

RouteGuide.EVERY = 40 -- studs between road arrows
RouteGuide.CLEAR = 48 -- no arrow this close to a corner (they'd cross in the crossroads)
RouteGuide.LIFT = 0.6 -- over the road's top (its paint sits 0.3 over; flat layers 0.25 apart)
RouteGuide.MAP = 112 -- the map card's size (px)

local player = Players.LocalPlayer

local path: { Vector3 } = {} -- start, then every checkpoint (the last is the finish)
local nextIdx = 1 -- the checkpoint to reach next (index into the checkpoints, so path[nextIdx + 1])
local color = Color3.new(1, 1, 1)
local arrows: Folder? = nil
local arrowCard: Frame? = nil
local arrowBars: { Frame } = {}
local mapCard: Frame? = nil
local meDot: Frame? = nil
local nextDot: Frame? = nil
local toMap: ((Vector3) -> Vector2)? = nil

-- The road arrows' spots along the path: { at, dir } every EVERY studs, CLEAR from each corner.
function RouteGuide.spots(nodes: { Vector3 }): { { at: Vector3, dir: Vector3 } }
	local out = {}
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local len = flat.Magnitude
		if len > RouteGuide.CLEAR * 2 then
			local dir = flat.Unit
			local n = math.max(1, math.floor((len - RouteGuide.CLEAR * 2) / RouteGuide.EVERY))
			local gap = (len - RouteGuide.CLEAR * 2) / n
			for k = 0, n do
				local d = RouteGuide.CLEAR + k * gap
				local f = d / len
				table.insert(out, { at = a:Lerp(b, f), dir = dir })
			end
		end
	end
	return out
end

-- The screen angle (degrees, clockwise from +x, so -90 is straight up) of the way to `target`
-- for a camera looking along `look`, from `from`.
function RouteGuide.angle(from: Vector3, target: Vector3, look: Vector3): number
	local d = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
	local l = Vector3.new(look.X, 0, look.Z)
	if d.Magnitude < 1e-3 or l.Magnitude < 1e-3 then
		return -90
	end
	d, l = d.Unit, l.Unit
	local fwd = d:Dot(l)
	local right = d:Dot(Vector3.new(-l.Z, 0, l.X))
	return math.deg(math.atan2(-fwd, right))
end

-- A ">" on the road at `at`, pointing along `dir`: two flat bars meeting at its tip.
local function chevron(parent: Instance, at: Vector3, dir: Vector3)
	-- Turned by its heading (not CFrame.lookAt, which the previews' Lune turns the other way).
	local face = CFrame.new(at) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0)
	for _, s in { -1, 1 } do
		local bar = Instance.new("Part")
		bar.Name = "RouteArrow"
		bar.Anchored = true
		bar.CanCollide = false
		bar.CanQuery = false
		bar.CanTouch = false
		bar.CastShadow = false
		bar.Material = Enum.Material.SmoothPlastic
		bar.Color = color
		bar.Size = Vector3.new(2.2, 0.2, 10)
		-- Each bar runs back from the tip (forward of `at`) at 40 degrees off the way ahead.
		bar.CFrame = face * CFrame.new(0, 0, -3) * CFrame.Angles(0, s * math.rad(40), 0) * CFrame.new(0, 0, 5)
		bar.Parent = parent
	end
end

local function bar(parent: Instance, w: number, h: number, c: Color3, z: number): Frame
	return Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(w, h), BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = z, Parent = parent }, { Ui.corner(math.floor(h / 2)) })
end

-- Lays a bar from a to b (px, in its parent).
local function between(f: Frame, a: Vector2, b: Vector2)
	local d = b - a
	f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.fromOffset(d.Magnitude + f.Size.Y.Offset, f.Size.Y.Offset)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
end

local function dot(parent: Instance, size: number, c: Color3, z: number): Frame
	local f = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = z, Parent = parent }, { Ui.corner(math.floor(size / 2)) })
	Ui.stroke(2.5, Ui.BLACK).Parent = f
	return f
end

-- The arrow's three bars (shaft and head) for screen angle `deg`, in a box `size` across.
local ARROW = 72
local function pointArrow(deg: number)
	if #arrowBars < 3 then
		return
	end
	local c = Vector2.new(ARROW / 2, ARROW / 2)
	local r = math.rad(deg)
	local f = Vector2.new(math.cos(r), math.sin(r))
	local shaft, l, rr = arrowBars[1], arrowBars[2], arrowBars[3]
	local back = c - f * 15
	local tip = c + f * 19
	between(shaft, back, tip - f * 4)
	for i, s in { 1, -1 } do
		local h = if i == 1 then l else rr
		local a = r + math.pi + s * math.rad(42)
		between(h, tip, tip + Vector2.new(math.cos(a), math.sin(a)) * 17)
	end
end

-- Shows the guide for a route: points as client/Trials gets them ({ x, y, z, dx, dz }), from
-- `start` (where the car is now), in the route's colour. parent: the HUD's Root.
-- opts.laps: the points go round a circuit that many times (the raceway): no road arrows (its
-- lines and kerbs show the way) and the map draws one lap (opts.outline: the lap's shape).
-- opts.noRoad: no road arrows (a winding track, where straight lines between the rings miss it).
-- opts.mapOnly: just the map (a ski run, client/SkiRuns: its gates show the way).
function RouteGuide.show(parent: Instance?, start: Vector3, points: { any }, c: Color3, opts: { laps: number?, outline: { Vector3 }?, mapOnly: boolean?, noArrow: boolean?, noRoad: boolean? }?)
	RouteGuide.hide()
	color = c
	path = { start }
	for _, p in points do
		table.insert(path, Vector3.new(p[1], p[2] or start.Y, p[3]))
	end
	nextIdx = 1
	if #path < 2 then
		return
	end
	local laps = opts and opts.laps or 1
	if laps <= 1 and not (opts and (opts.mapOnly or opts.noRoad)) then
		-- Arrows on the road (the start's piece at the first checkpoint's height).
		local nodes = table.clone(path)
		nodes[1] = Vector3.new(start.X, path[2].Y, start.Z)
		local f = Instance.new("Folder")
		f.Name = "RouteGuide"
		for _, s in RouteGuide.spots(nodes) do
			chevron(f, s.at + Vector3.new(0, RouteGuide.LIFT, 0), s.dir)
		end
		f.Parent = workspace
		arrows = f
	end
	if not parent then
		return
	end
	-- The arrow: under the timer (client/Trials: top 136, 92 tall).
	if not (opts and (opts.mapOnly or opts.noArrow)) then
		local shadow, face = Ui.shadowed({ Name = "RouteArrow", ZIndex = 40, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 240), Size = UDim2.fromOffset(ARROW, ARROW), Parent = parent }, { radius = ARROW / 2, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
		Ui.gradient("#24345c", "#14213d").Parent = face
		arrowBars = { bar(face, 10, 10, c, 42), bar(face, 10, 10, c, 43), bar(face, 10, 10, c, 43) }
		arrowCard = shadow
		pointArrow(-90)
	end
	-- The map: right of the timer (280 wide, centred), same top.
	local M = RouteGuide.MAP
	local mshadow, mface = Ui.shadowed({ Name = "RouteMap", ZIndex = 40, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, 140 + 24, 0, 136), Size = UDim2.fromOffset(M, M), Parent = parent }, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = mface
	-- What the map draws: the whole route, or the start and one lap.
	local drawn = path
	if opts and opts.outline and #opts.outline > 1 then
		drawn = opts.outline
	elseif laps > 1 then
		drawn = { path[1] }
		for i = 2, 1 + math.max(2, (#path - 1) // laps) do
			table.insert(drawn, path[i])
		end
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in drawn do
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
		z0, z1 = math.min(z0, p.Z), math.max(z1, p.Z)
	end
	local pad = 16
	local span = math.max(x1 - x0, z1 - z0, 1)
	local scale = (M - pad * 2) / span
	local ox = pad + ((M - pad * 2) - (x1 - x0) * scale) / 2
	local oz = pad + ((M - pad * 2) - (z1 - z0) * scale) / 2
	local function at(p: Vector3): Vector2
		return Vector2.new(ox + (p.X - x0) * scale, oz + (p.Z - z0) * scale)
	end
	toMap = at
	for i = 2, #drawn do
		between(bar(mface, 5, 5, c, 42), at(drawn[i - 1]), at(drawn[i]))
	end
	-- The finish: a white ring round its spot.
	local fin = at(drawn[#drawn])
	local flag = dot(mface, 14, Ui.WHITE, 43)
	flag.Position = UDim2.fromOffset(fin.X, fin.Y)
	nextDot = dot(mface, 11, c, 44)
	meDot = dot(mface, 12, Color3.fromHex("#ffd23f"), 45)
	mapCard = mshadow
	RouteGuide.step()
end

-- The next checkpoint to reach (1 = the first after the start).
function RouteGuide.next(i: number)
	nextIdx = i
end

-- Every frame: the arrow turns to the next ring, the dots move.
function RouteGuide.step()
	local target = path[nextIdx + 1]
	if not target then
		return
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera
	if hrp and cam then
		pointArrow(RouteGuide.angle(hrp.CFrame.Position, target, cam.CFrame.LookVector))
	end
	if toMap and meDot and nextDot then
		local n = toMap(target)
		nextDot.Position = UDim2.fromOffset(n.X, n.Y)
		if hrp then
			local m = toMap(hrp.CFrame.Position)
			local M = RouteGuide.MAP
			meDot.Position = UDim2.fromOffset(math.clamp(m.X, 6, M - 6), math.clamp(m.Y, 6, M - 6))
		end
	end
end

function RouteGuide.hide()
	if arrows then
		arrows:Destroy()
		arrows = nil
	end
	for _, g in { arrowCard, mapCard } do
		if g then
			g:Destroy()
		end
	end
	arrowCard, mapCard, meDot, nextDot, toMap = nil, nil, nil, nil, nil
	arrowBars = {}
	path = {}
end

return RouteGuide
