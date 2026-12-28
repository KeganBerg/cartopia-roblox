--!strict
-- Where a race or time trial goes, while you're in one (client/Trials drives it):
--   - slim arrows along the whole route on the road, in the route's colour (the look of
--     client/CityGps's guide line);
--   - an arrow at the left end of the race's bar (client/Trials) that always points at the next gate;
--   - a little map of the route at its right end, with you and the next gate on it.
-- So nobody has to guess which way to turn when the next gate is round a corner.

local Players = game:GetService("Players")

local Ui = require(script.Parent.Ui)

local RouteGuide = {}

RouteGuide.EVERY = 40 -- studs between road arrows
RouteGuide.CLEAR = 48 -- no arrow this close to a corner (they'd cross in the crossroads)
RouteGuide.LIFT = 0.42 -- over the road's top (its paint sits 0.3 over)
RouteGuide.MAP = 68 -- the map's size (px)
RouteGuide.LEFT, RouteGuide.RIGHT = 74, 84 -- the bar's ends (px): the arrow's, and the map's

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

-- The road arrows' spots along the path: { at, dir } about every EVERY studs, CLEAR from each corner
-- (straight on through a gate they keep their step).
function RouteGuide.spots(nodes: { Vector3 }): { { at: Vector3, dir: Vector3 } }
	local out = {}
	local function way(i: number): Vector3?
		local a, b = nodes[i - 1], nodes[i]
		if not a or not b then
			return nil
		end
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		return if flat.Magnitude > 1e-3 then flat.Unit else nil
	end
	local function clear(before: Vector3?, after: Vector3?): number
		return if before and after and before:Dot(after) > 0.97 then RouteGuide.EVERY / 2 else RouteGuide.CLEAR
	end
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		local dir = way(i)
		if dir then
			local len = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
			local from, to = clear(way(i - 1), dir), clear(dir, way(i + 1))
			local room = len - from - to
			if room > 0 then
				local n = math.max(1, math.floor(room / RouteGuide.EVERY + 0.5))
				for k = 0, n do
					table.insert(out, { at = a:Lerp(b, (from + k * room / n) / len), dir = dir })
				end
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
		bar.Size = Vector3.new(0.75, 0.06, 4)
		-- Each bar runs back from the tip (forward of `at`) at 24 degrees off the way ahead: long and
		-- sharp, as from behind the car, low over the road, a wide one flattens to a dash.
		bar.CFrame = face * CFrame.new(0, 0, -2) * CFrame.Angles(0, s * math.rad(24), 0) * CFrame.new(0, 0, 2)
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
	Ui.stroke(1.5, Ui.BLACK).Parent = f
	return f
end

-- The arrow's three bars (shaft and head) for screen angle `deg`, in a box `size` across.
local ARROW = 54 -- (its strokes are for a box 72 across)
local UNIT = ARROW / 72
local function pointArrow(deg: number)
	if #arrowBars < 3 then
		return
	end
	local c = Vector2.new(ARROW / 2, ARROW / 2)
	local r = math.rad(deg)
	local f = Vector2.new(math.cos(r), math.sin(r))
	local shaft, l, rr = arrowBars[1], arrowBars[2], arrowBars[3]
	local back = c - f * 15 * UNIT
	local tip = c + f * 19 * UNIT
	between(shaft, back, tip - f * 4 * UNIT)
	for i, s in { 1, -1 } do
		local h = if i == 1 then l else rr
		local a = r + math.pi + s * math.rad(42)
		between(h, tip, tip + Vector2.new(math.cos(a), math.sin(a)) * 17 * UNIT)
	end
end

-- Shows the guide for a route: points as client/Trials gets them ({ x, y, z, dx, dz }), from
-- `start` (where the car is now), in the route's colour. parent: the race's bar (client/Trials).
-- opts.laps: the points go round a circuit that many times (the raceway): no road arrows (its
-- lines and kerbs show the way) and the map draws one lap (opts.outline: the lap's shape).
-- opts.noRoad: no road arrows (a winding track, where straight lines between the gates miss it).
-- opts.mapOnly: no road arrows either (a ski run, client/SkiRuns).
function RouteGuide.show(parent: Instance?, start: Vector3, points: { any }, c: Color3, opts: { laps: number?, outline: { Vector3 }?, mapOnly: boolean?, noRoad: boolean? }?)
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
	-- The arrow, on a round dark dish at the bar's left end.
	local dish = Ui.new("Frame", { Name = "RouteArrow", ZIndex = 41, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 10 + ARROW / 2, 0.5, 0), Size = UDim2.fromOffset(ARROW, ARROW), BackgroundColor3 = Color3.fromHex("#0d1730"), Parent = parent }, { Ui.corner(ARROW / 2) })
	arrowBars = { bar(dish, 8, 8, c, 42), bar(dish, 8, 8, c, 43), bar(dish, 8, 8, c, 43) }
	arrowCard = dish
	pointArrow(-90)
	-- The map, at its right end.
	local M = RouteGuide.MAP
	local mface = Ui.new("Frame", { Name = "RouteMap", ZIndex = 41, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(M, M), BackgroundColor3 = Color3.fromHex("#0d1730"), Parent = parent }, { Ui.corner(13) })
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
	local pad = 10
	local span = math.max(x1 - x0, z1 - z0, 1)
	local scale = (M - pad * 2) / span
	local ox = pad + ((M - pad * 2) - (x1 - x0) * scale) / 2
	local oz = pad + ((M - pad * 2) - (z1 - z0) * scale) / 2
	local function at(p: Vector3): Vector2
		return Vector2.new(ox + (p.X - x0) * scale, oz + (p.Z - z0) * scale)
	end
	toMap = at
	for i = 2, #drawn do
		between(bar(mface, 3, 3, c, 42), at(drawn[i - 1]), at(drawn[i]))
	end
	-- The finish: a white ring round its spot.
	local fin = at(drawn[#drawn])
	local flag = dot(mface, 9, Ui.WHITE, 43)
	flag.Position = UDim2.fromOffset(fin.X, fin.Y)
	nextDot = dot(mface, 8, c, 44)
	meDot = dot(mface, 9, Color3.fromHex("#ffd23f"), 45)
	mapCard = mface
	RouteGuide.step()
end

-- The next checkpoint to reach (1 = the first after the start).
function RouteGuide.next(i: number)
	nextIdx = i
end

-- Every frame: the arrow turns to the next gate, the dots move.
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
