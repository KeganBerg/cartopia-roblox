--!strict
-- Velora City's map (Kegan, 2026-12-14: "Add mini map when entering meridian city limits and m
-- to access the full view", "press m again to close").
--
--   The minimap   in the HUD's top-right corner, under the coins row, while you're inside the
--                 city limits (shared/CityMap.inLimits): the streets round you, the parts of town,
--                 the square, the Raceway's stadium, the subway stations, and your arrow in the
--                 middle. It stays left of the right-hand button column when that reaches up to
--                 it (short screens). Gone in the town view, in races and under the streets.
--   The full map  M (or a tap on the minimap, for phones) opens the whole city in a menu, with the
--                 parts of town named; M again, the X or a tap outside closes it.
--
-- No secrets on either (no sewer grate, no manholes): shared/CityMap only lists what's public.
--
-- GPS (Kegan, 2026-12-15: "users should be able to select POI and a directional arrow and
-- directional line will appear in front of the users car throughout the city to the location"):
-- the full map's places (shared/CityRoute.places: the Raceway, City Hall, the hospital, the fire
-- station, the subway stations, the car parks) are pins to tap. A tap picks one (it grows, and the
-- map's title bar shows its name with GO); GO closes the map and client/CityGps draws the way.
-- The search (client/Popups/MapFind, 2027-01-02) finds every shop too: its card is a clue's, with GUIDE ME.
-- The way shows on both maps too, with the place's pin; tap it again on the full map to STOP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local TownCamera = require(script.Parent.Parent.TownCamera) :: any
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local CityGps = require(script.Parent.Parent.CityGps) :: any
local GuideMe = require(script.Parent.Parent.GuideMe) :: any
local MapFind = require(script.Parent.MapFind) :: any
local RouteLine = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RouteLine")) :: any

local Map: any = nil
local Route: any = nil
local function map(): any
	if not Map then
		Map = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CityMap")) :: any
		Route = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CityRoute")) :: any
	end
	return Map
end

local CityMapUi = {}

-- The minimap's size and scale (HUD units: phones see it at 0.66).
CityMapUi.MINI = 196 -- its card, rim included
CityMapUi.RIM = 5 -- the white rim round the map (the map's square corners sit inside the card's rounding)
CityMapUi.SCALE = 0.17 -- HUD units per stud: about 1,100 studs (three blocks) across
CityMapUi.TOP = 112 -- with the top-right keys away (a phone in a car: under its EXIT/📸 row)
-- Under the top-right keys row: its tiles end at ~107 with their outline and drop, so 10 clear of
-- them, as the HUD's other gaps (Kegan, 2026-12-21: "little too tight" at 112).
CityMapUi.TOP_KEYS = 120
CityMapUi.lastKey = -1 -- when M last went to this map (client/Popups/Warp leaves that press alone)
CityMapUi.EDGE = 10 -- from the screen's right edge, as the HUD's other top-right items
-- Police cars chasing you (client/Police): where they are, drawn on the minimap as red and blue
-- dots with a white edge.
CityMapUi.dots = nil :: (() -> { Vector3 })?
-- Wanted players, for a player on duty as police (client/Police.wantedDots): gold stars.
CityMapUi.stars = nil :: (() -> { Vector3 })?

-- The map's colours: light streets between blocks tinted by their part of town, darker buildings.
local LAND = "#d3e1c6"
local STREET = "#f6f7f9"
local BLOCK = { downtown = "#b8c4d6", market = "#ffc98a", old = "#e3c2b2", mixed = "#cfd4db" }
local BUILDING = { downtown = "#7489a8", market = "#dc9f5c", old = "#c4806a", mixed = "#9aa5b4" }
local PARK = "#a7d98b"
local PLAZA = "#e3e8ef"
local ARENA = "#6e7d8b"
local TRACK = "#3b4451"
local INFIELD = "#93cf78"
local SUBWAY = "#1f7a4a"
local INK = Ui.LINE

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

-- The player's arrow: a blue disc with a white rim and a white arrowhead pointing the way you face.
local function arrow(parent: Instance, size: number): Frame
	local holder = Ui.new("Frame", { Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = 20, Parent = parent })
	Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.7, 1.7), BackgroundColor3 = hex("#2f6fd6"), BackgroundTransparency = 0.72, ZIndex = 20, Parent = holder }, { Ui.round() })
	Ui.new("Frame", { Name = "Disc", Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("#2f6fd6"), ZIndex = 21, Parent = holder }, { Ui.round(), Ui.stroke(3, Ui.WHITE) })
	-- The arrowhead (two rounded bars meeting at the tip) on a stem: an arrow pointing up.
	local thick = math.max(3, math.floor(size * 0.15 + 0.5))
	local L = size * 0.4
	for _, side in { -1, 1 } do
		Ui.new("Frame", {
			Name = "Head",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * L * 0.35, 0.5, -size * 0.3 + L * 0.35),
			Size = UDim2.fromOffset(thick, L),
			Rotation = -side * 45,
			BackgroundColor3 = Ui.WHITE,
			BorderSizePixel = 0,
			ZIndex = 22,
			Parent = holder,
		}, { Ui.round() })
	end
	Ui.new("Frame", { Name = "Stem", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(thick, size * 0.58), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 22, Parent = holder }, { Ui.round() })
	return holder
end

-- A round marker: a coloured disc with an emoji, a white rim.
local function marker(parent: Instance, name: string, x: number, y: number, size: number, color: string, icon: string, z: number): Frame
	local disc = Ui.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundColor3 = hex(color), ZIndex = z, Parent = parent }, {
		Ui.round(),
		Ui.stroke(2.5, Ui.WHITE),
	})
	Ui.glyph(disc, icon, math.floor(size * 0.62), z + 1)
	return disc
end

-- The whole city drawn at `S` HUD units per stud, in a frame of its own (its top-left is the map's).
-- full: the full map's names (parts of town, the square, the Raceway) and bigger markers.
CityMapUi.FERRY_NAME = "Mango Key Ferry"
local function drawCity(parent: Instance, S: number, full: boolean): Frame
	local M = map()
	local canvas = Ui.new("Frame", { Name = "Canvas", Size = UDim2.fromOffset(M.W * S, M.H * S), BackgroundColor3 = hex(LAND), BorderSizePixel = 0, ZIndex = 2, Parent = parent })
	if full then
		Ui.corner(14).Parent = canvas -- (clipping is square: its corners poked out past the frame's round ones)
	end
	local square: { [string]: number }? = nil
	for _, r in M.rects() do
		local color, z = STREET, 3
		if r.kind == "block" then
			color, z = BLOCK[r.district or "mixed"] or BLOCK.mixed, 4
		elseif r.kind == "building" then
			color, z = BUILDING[r.district or "mixed"] or BUILDING.mixed, 5
		elseif r.kind == "park" or r.kind == "square" then
			color, z = PARK, 4
		elseif r.kind == "arena" then
			color, z = ARENA, 4
		end
		local f = Ui.new("Frame", {
			Name = r.kind,
			Position = UDim2.fromOffset(r.x * S, r.y * S),
			Size = UDim2.fromOffset(math.max(1, r.w * S), math.max(1, r.h * S)),
			BackgroundColor3 = hex(color),
			BorderSizePixel = 0,
			ZIndex = z,
			Parent = canvas,
		})
		if r.kind ~= "city" and r.kind ~= "highway" then
			Ui.corner(math.max(2, math.min(r.w, r.h) * S * 0.08)).Parent = f
		elseif full and r.kind == "city" then
			Ui.corner(12).Parent = f -- (inside the map's own round corners)
		end
		if r.kind == "square" then
			square = { x = r.x + r.w / 2, y = r.y + r.h / 2, r = math.min(r.w, r.h) * 0.34 }
		end
		if r.kind == "arena" then
			-- The infield's grass inside the stadium's stands.
			local inset = 70 * S
			Ui.new("Frame", { Name = "Infield", Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2), BackgroundColor3 = hex(INFIELD), BorderSizePixel = 0, ZIndex = 5, Parent = f }, { Ui.corner(math.max(2, 60 * S)) })
		end
	end
	-- The city square's round plaza, with its fountain.
	if square then
		local d = square.r * 2 * S
		local plaza = Ui.new("Frame", { Name = "Plaza", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(square.x * S, square.y * S), Size = UDim2.fromOffset(d, d), BackgroundColor3 = hex(PLAZA), ZIndex = 5, Parent = canvas }, { Ui.round() })
		Ui.new("Frame", { Name = "Fountain", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.32, 0.32), BackgroundColor3 = hex("#6ec3f0"), ZIndex = 6, Parent = plaza }, { Ui.round(), Ui.stroke(1.5, Ui.WHITE) })
	end
	-- The Raceway's lap: short rounded pieces end to end round its middle line.
	local pts = M.track(40)
	local width = math.max(3, 40 * S)
	for k = 1, #pts do
		local a, b = pts[k], pts[k % #pts + 1]
		local dx, dy = (b[1] - a[1]) * S, (b[2] - a[2]) * S
		local len = math.sqrt(dx * dx + dy * dy)
		Ui.new("Frame", {
			Name = "Track",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset((a[1] + b[1]) / 2 * S, (a[2] + b[2]) / 2 * S),
			Size = UDim2.fromOffset(len + width, width),
			Rotation = math.deg(math.atan2(dy, dx)),
			BackgroundColor3 = hex(TRACK),
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = canvas,
		}, { Ui.round() })
	end
	-- The marks: subway stations, the Raceway's flag, Velora Arena's ball, and (full map) the names.
	local disc = if full then 30 else 22
	for _, m in M.marks() do
		local x, y = m.x * S, m.y * S
		if m.kind == "station" then
			-- (On the full map the stations are places to tap: drawn as pins by openFull.)
			if not full then
				marker(canvas, "Subway", x, y, disc, SUBWAY, "🚇", 10)
			end
		elseif m.kind == "raceway" then
			if not full then
				marker(canvas, "Raceway", x, y, disc + 4, "#e53935", "🏁", 10)
			end
			if full then
				Ui.text({ Name = "RacewayName", Text = m.name, TextSize = 20, Stroke = 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + disc / 2 + 6), Size = UDim2.fromOffset(200, 22), ZIndex = 12, Parent = canvas })
			end
		elseif m.kind == "arena" then
			if not full then
				marker(canvas, "Arena", x, y, disc + 4, "#ff8a00", "🏀", 10)
			else
				Ui.text({ Name = "ArenaName", Text = m.name, TextSize = 20, Stroke = 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + disc / 2 + 6), Size = UDim2.fromOffset(200, 22), ZIndex = 12, Parent = canvas })
			end
		elseif m.kind == "square" and full then
			Ui.text({ Name = "SquareName", Text = m.name, TextSize = 18, Stroke = 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + (map().STREET + 190) * S + 6), Size = UDim2.fromOffset(240, 20), ZIndex = 12, Parent = canvas })
		elseif m.kind == "district" and full then
			Ui.text({ Name = "District", Text = m.name, TextSize = 22, Stroke = 2.5, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(220, 26), ZIndex = 12, Parent = canvas })
		end
	end
	-- (The ferry's name under its pin, kept inside the map's edge: it's the way to Mango Key, and a
	-- bare pin didn't say so till it was tapped. Kegan, 2026-12-28.)
	if full then
		local ferry = Route.get("ferry")
		if ferry then
			local px, py = M.fromWorld(ferry.x, ferry.z)
			local w = Ui.textWidth(CityMapUi.FERRY_NAME, 20) + 8
			local x = math.clamp(px * S, w / 2 + 6, M.W * S - w / 2 - 6)
			local below = py * S + disc / 2 + 6
			local y = if below + 22 > M.H * S - 6 then py * S - disc / 2 - 28 else below
			Ui.text({ Name = "FerryName", Text = CityMapUi.FERRY_NAME, TextSize = 20, Stroke = 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 22), ZIndex = 12, Parent = canvas })
		end
	end
	return canvas
end
CityMapUi.drawCity = drawCity

-- The pins' colours by kind of place (shared/CityRoute.places).
local PIN = { station = SUBWAY, raceway = "#e53935", arena = "#ff8a00", civic = "#ef6c00", garage = "#1976d2", ferry = "#00897b", taxi = "#f9a825", parcel = "#c62828" }
CityMapUi.PIN = PIN

-- The GPS's way on a map drawn at `S` (client/CityGps.way): a violet line with a white edge, from
-- where you are to the place, and the place's pin in violet (`pin`: its size; 0: none, the full map
-- has its own). Its pieces are made once, when the way's new, and only where it's on the map; as you
-- go the piece you're on shortens and the ones behind you hide (shared/RouteLine).
type Bar = { edge: Frame, fill: Frame, x: number, y: number }
type Drawn = { line: any, target: any, pts: { { number } }, kept: { number }, bars: { [number]: Bar }, at: number }
local drawn: { [Instance]: Drawn } = setmetatable({}, { __mode = "k" }) :: any

local function layBar(b: Bar, x: number, y: number, to: { number }, width: number)
	if b.x == x and b.y == y then
		return
	end
	b.x, b.y = x, y
	local dx, dy = to[1] - x, to[2] - y
	local len = math.sqrt(dx * dx + dy * dy)
	for f, w in { [b.edge] = width + 4, [b.fill] = width } do
		f.Position = UDim2.fromOffset((x + to[1]) / 2, (y + to[2]) / 2)
		f.Size = UDim2.fromOffset(len + w, w)
		f.Rotation = math.deg(math.atan2(dy, dx))
	end
end

local function drawRoute(canvas: Instance, S: number, width: number, pin: number)
	local target = CityGps.target()
	local line, leg, hx, hz = CityGps.way()
	local M = map()
	local d = drawn[canvas]
	if not d or d.line ~= line or d.target ~= target then
		for _, k in canvas:GetChildren() do
			if k:GetAttribute("Route") then
				k:Destroy()
			end
		end
		drawn[canvas] = nil
		if not target then
			return
		end
		local pts = {}
		for k, p in line do
			local x, y = M.fromWorld(p[1], p[3])
			pts[k] = { x * S, y * S }
		end
		local new: Drawn = { line = line, target = target, pts = pts, kept = RouteLine.thin(pts, 0.4), bars = {}, at = 1 }
		drawn[canvas], d = new, new
		local function part(color: Color3, z: number): Frame
			local f = Ui.new("Frame", { Name = "RouteLine", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z, Parent = canvas }, { Ui.round() })
			f:SetAttribute("Route", true)
			return f
		end
		for j = 1, #new.kept - 1 do
			local a, b = pts[new.kept[j]], pts[new.kept[j + 1]]
			if RouteLine.on(a, b, M.W * S, M.H * S, width + 4) then
				local e: Bar = { edge = part(Ui.WHITE, 7), fill = part(CityGps.COLOR, 8), x = math.huge, y = 0 }
				layBar(e, a[1], a[2], b, width)
				new.bars[j] = e
			end
		end
		if pin > 0 then
			local x, y = M.fromWorld(target.x, target.z)
			local m = marker(canvas, "RouteDest", x * S, y * S, pin, CityGps.HEX, target.icon, 11)
			m:SetAttribute("Route", true)
		end
	end
	local now = d :: Drawn
	if #now.kept < 2 then
		return
	end
	local on = RouteLine.piece(now.kept, leg)
	-- (Back a piece, after a wrong turn: those between are whole again.)
	for j = math.min(on, now.at), math.max(on, now.at) do
		local b = now.bars[j]
		if b then
			b.edge.Visible, b.fill.Visible = j >= on, j >= on
			if j > on then
				local a = now.pts[now.kept[j]]
				layBar(b, a[1], a[2], now.pts[now.kept[j + 1]], width)
			end
		end
	end
	now.at = on
	local first = now.bars[on]
	if first then
		local x, y = M.fromWorld(hx, hz)
		layBar(first, x * S, y * S, now.pts[now.kept[on + 1]], width)
	end
end
CityMapUi.drawRoute = drawRoute

-- Where you are and which way you face: the character's root (it rides in the car while driving).
local function where(): (Vector3?, Vector3?)
	local me = Players.LocalPlayer
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, nil
	end
	local cf = root.CFrame
	return cf.Position, cf.LookVector
end

-- Whether the minimap belongs on screen now.
local function wanted(): boolean
	local me = Players.LocalPlayer
	if me:GetAttribute("NeedsPlot") == true or not TownCamera.isWalking() or RaceLock.active() then
		return false
	end
	local at = where()
	return at ~= nil and map().inLimits(at.X, at.Y, at.Z)
end

function CityMapUi.start(ctx: any)
	local root: Frame = ctx.gui
	local M = map()
	local S = CityMapUi.SCALE
	local size = CityMapUi.MINI
	local rim = CityMapUi.RIM
	-- The card: white, rounded, a dark edge and a drop like the HUD's tiles; the whole card is a
	-- button that opens the full map.
	local holder, face = Ui.shadowed({ Name = "CityMinimap", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -CityMapUi.EDGE, 0, CityMapUi.TOP), Size = UDim2.fromOffset(size, size), Visible = false, Parent = root }, { radius = 16, stroke = 3, drop = 4, dark = 0.3, class = "TextButton", color = Ui.WHITE })
	holder.Parent = root
	local pop = Ui.new("UIScale", { Name = "Pop", Scale = 1, Parent = holder })
	local clip = Ui.new("Frame", { Name = "Clip", Position = UDim2.fromOffset(rim, rim), Size = UDim2.new(1, -rim * 2, 1, -rim * 2), BackgroundColor3 = hex(LAND), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2, Parent = face })
	local canvas = drawCity(clip, S, false)
	local you = arrow(clip, 26)
	you.Position = UDim2.fromScale(0.5, 0.5)
	-- What opens the full map: M on a keyboard, a tap on phones (the card itself; the chip says so).
	local keys = UserInputService.KeyboardEnabled
	local chip = Ui.new("Frame", { Name = "Key", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 4, 1, 4), Size = UDim2.fromOffset(if keys then 30 else 34, if keys then 30 else 34), BackgroundColor3 = Ui.WHITE, ZIndex = 30, Parent = face }, {
		Ui.corner(9),
		Ui.stroke(2.5, INK),
	})
	Ui.text({ Name = "Label", Text = if keys then "M" else "🗺️", TextSize = 20, TextColor3 = INK, Size = UDim2.fromScale(1, 1), ZIndex = 31, Parent = chip })

	local full: Instance? = nil
	local fullYou: Frame? = nil
	local fullFrame: Frame? = nil
	local fullS = 0.15
	local picked: string? = nil -- the place tapped on the full map (not yet routed to)
	local refreshCard: () -> () = function() end
	local function closeFull()
		local o = full
		full, fullYou, fullFrame = nil, nil, nil
		picked = nil
		if o and o.Parent then
			Motion.panelOut(o)
		end
	end
	-- found: a place they searched for, to open on.
	local openFull: (found: any?) -> ()
	function openFull(found: any?)
		if full and full.Parent then
			return
		end
		local overlay, _sheet, body, extras = Ui.panel(root, "🗺️ Velora City", { width = 1240, height = 780, keepWidth = true, onClose = closeFull })
		overlay.Name = "CityMapFull"
		full = overlay
		pcall(Sfx.menuOpen)
		if keys then
			local k = Ui.new("Frame", { Name = "Key", LayoutOrder = 2, Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Ui.WHITE, Parent = extras }, { Ui.corner(10), Ui.stroke(2.5, INK) })
			Ui.text({ Text = "M", TextSize = 22, TextColor3 = INK, Size = UDim2.fromScale(1, 1), Parent = k })
		end
		-- Fit the whole city in the body, at one scale both ways (as Ui.panel sizes its sheet).
		local _, top = Ui.topbarInset()
		local rw, rh = root.Size.X.Offset, root.Size.Y.Offset
		-- (The sheet keeps 100 clear each side for the HUD's columns: at 40 the map ran out past it on
		-- a laptop. The top bar is in screen pixels, the rest in the HUD's scaled units.)
		local bw = math.min(rw - 200, 1240) - 28
		local bh = math.min(rh - 40 - (if top > 0 then top / Ui.scaleOf(root) + 4 else 0), 780) - 61 - 10 - 14
		fullS = math.min(bw / M.W, bh / M.H)
		local frame = Ui.new("Frame", { Name = "Map", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(M.W * fullS, M.H * fullS), BackgroundColor3 = hex(LAND), ClipsDescendants = true, Parent = body }, {
			Ui.corner(14),
			Ui.stroke(3, INK),
		})
		local canvas = drawCity(frame, fullS, true)
		fullFrame = canvas
		fullYou = arrow(frame, 30)
		drawRoute(canvas, fullS, 6, 0)

		-- The secrets under way in the city (and under it): the world map's soft purple search
		-- circle round where the next clue is (shared/SideQuests searchArea, client/Popups/Warp), with
		-- a 🔍 to tap for the clue's card. Only once that secret's started; under the places' pins.
		-- (The one tapped: its card, client/Popups/ClueCard, at the end of the map away from it.)
		local clueSpots: { Vector2 } = {}
		local clueCard: Instance? = nil
		-- What on the map a card or a found place's pin would cover makes way for it: the city's pins, its
		-- names and the clues' badges. by: whose turn it is; no box: they're all back.
		local hid: { [string]: { GuiObject } } = {}
		local function makeWay(by: string, box: Rect?, spare: Instance?)
			local was = hid[by] or {}
			hid[by] = {}
			for _, g in was do
				local still = false
				for _, list in hid do
					still = still or table.find(list, g) ~= nil
				end
				g.Visible = not still
			end
			if not box then
				return
			end
			for _, g in canvas:GetChildren() do
				if g == spare or not g:IsA("GuiObject") then
					continue
				end
				local x, y = g.Position.X.Offset, g.Position.Y.Offset
				local out: GuiObject? = nil
				local x0, y0, x1, y1 = 0, 0, 0, 0
				if g.Name == "Place" then
					out, x0, y0, x1, y1 = g, x - 19, y - 19, x + 19, y + 19
				elseif g:IsA("TextLabel") then
					local w, t = Ui.textWidth(g.Text, g.TextSize) + 6, g.Size.Y.Offset
					local ax = if g.TextXAlignment == Enum.TextXAlignment.Left then x - g.AnchorPoint.X * g.Size.X.Offset else x - g.AnchorPoint.X * g.Size.X.Offset + (g.Size.X.Offset - w) / 2
					out, x0, y0, x1, y1 = g, ax, y - g.AnchorPoint.Y * t, ax + w, y - g.AnchorPoint.Y * t + t
				elseif string.sub(g.Name, 1, 6) == "Search" then
					local b = g:FindFirstChild("Clue") :: GuiObject?
					if b then
						local bx, by2 = x - g.Size.X.Offset / 2 + b.Position.X.Offset, y - g.Size.Y.Offset / 2 + b.Position.Y.Offset
						out, x0, y0, x1, y1 = b, bx - 17, by2 - 17, bx + 17, by2 + 17
					end
				end
				if out and x0 < box.Max.X + 3 and x1 > box.Min.X - 3 and y0 < box.Max.Y + 3 and y1 > box.Min.Y - 3 then
					out.Visible = false
					table.insert(hid[by], out)
				end
			end
		end
		local function chooseClue(h: any?, at: number?)
			if clueCard then
				clueCard:Destroy()
				clueCard = nil
			end
			if not h then
				makeWay("card")
				return
			end
			local ClueCard = require(script.Parent.ClueCard)
			local Warp = require(script.Parent.Warp) :: any
			local mw, mh = M.W * fullS, M.H * fullS
			local w = math.min(ClueCard.MAX_W, mw - 24)
			local low = (at or 0) > mh / 2
			local pos = where()
			local tall = ClueCard.height(h, w)
			makeWay("card", Rect.new((mw - w) / 2, if low then 12 else mh - 14 - tall, (mw + w) / 2, if low then 12 + tall else mh - 14))
			clueCard = ClueCard.draw(h, w, { AnchorPoint = Vector2.new(0.5, if low then 0 else 1), Position = UDim2.new(0.5, 0, if low then 0 else 1, if low then 12 else -14), ZIndex = 40, Parent = frame }, ClueCard.offer(h, Warp.found, if pos then Vector2.new(pos.X, pos.Z) else nil), function(to: string, name: string)
				if Warp.go(to, name) then
					closeFull()
				end
			end, function()
				chooseClue(nil)
			end, closeFull)
		end
		pcall(function()
			local Quests = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SideQuests")) :: any
			local Hints = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapHints")) :: any
			local progress = Quests.decode(Players.LocalPlayer:GetAttribute("SideQuests") :: string?)
			local taken: { Vector2 } = {}
			for _, p in Route.places() do
				local px, py = M.fromWorld(p.x, p.z)
				table.insert(taken, Vector2.new(px * fullS, py * fullS))
			end
			-- (And the names that stay put: the square's, the Raceway's, the Arena's.)
			local names: { { number } } = {}
			for _, l in canvas:GetChildren() do
				if l:IsA("TextLabel") and l.Name ~= "District" then
					local w = Ui.textWidth(l.Text, l.TextSize) + 8
					local lx = l.Position.X.Offset - l.AnchorPoint.X * w
					local ly = l.Position.Y.Offset - l.AnchorPoint.Y * l.Size.Y.Offset
					table.insert(names, { lx, ly, lx + w, ly + l.Size.Y.Offset })
				end
			end
			local clues = Hints.clues(progress, function(name: string): any
				return Players.LocalPlayer:GetAttribute(name)
			end)
			-- (And the Breakaway, while it's in the city.)
			pcall(function()
				local wild = (require(script.Parent.Warp) :: any).wild()
				if wild then
					table.insert(clues, wild)
				end
			end)
			for _, h in clues do
				local r = h.r
				local x, y = M.fromWorld(h.x, h.z)
				if x < 0 or y < 0 or x > M.W or y > M.H then
					continue
				end
				local ring = Ui.new("Frame", { Name = `Search{h.id}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x * fullS, y * fullS), Size = UDim2.fromOffset(2 * r * fullS, 2 * r * fullS), BackgroundColor3 = hex("#9575cd"), BackgroundTransparency = 0.5, ZIndex = 10, Parent = canvas }, {
					Ui.round(),
					Ui.stroke(3, hex("#673ab7"), 0.05),
				})
				TweenService:Create(ring, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.68 }):Play()
				-- (Its 🔍 sits in the circle clear of the places' pins and the other 🔍s.)
				local R = r * fullS
				local bx, by = R, R
				for _, o in { { 0, 0 }, { 0.45, 0 }, { -0.45, 0 }, { 0, 0.45 }, { 0, -0.45 }, { 0.32, 0.32 }, { -0.32, 0.32 }, { 0.32, -0.32 }, { -0.32, -0.32 }, { 0.6, 0 }, { -0.6, 0 }, { 0, 0.6 }, { 0, -0.6 }, { 0.8, 0 }, { -0.8, 0 }, { 0, -0.8 }, { 0.6, -0.6 }, { -0.6, -0.6 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { 0.8, -0.8 }, { -0.8, -0.8 }, { 1.3, 0 }, { -1.3, 0 }, { 0, -1.3 }, { 1.1, -0.9 }, { -1.1, -0.9 } } do
					local tx, ty = x * fullS + o[1] * R, y * fullS + o[2] * R
					local ok = tx > 18 and ty > 18 and tx < M.W * fullS - 18 and ty < M.H * fullS - 18
					for _, b in taken do
						ok = ok and (b.X - tx) ^ 2 + (b.Y - ty) ^ 2 > 36 * 36
					end
					for _, l in names do
						ok = ok and not (tx + 17 > l[1] and tx - 17 < l[3] and ty + 17 > l[2] and ty - 17 < l[4])
					end
					if ok then
						bx, by = R + o[1] * R, R + o[2] * R
						table.insert(taken, Vector2.new(tx, ty))
						table.insert(clueSpots, Vector2.new(tx, ty))
						break
					end
				end
				local badge = Ui.new("TextButton", { Name = "Clue", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = hex("#ede7f6"), ZIndex = 11, Parent = ring }, {
					Ui.round(),
					Ui.stroke(2.5, hex("#5e35b1")),
				})
				Ui.glyph(badge, h.icon, 16, 11)
				Ui.onTap(badge :: any, function()
					pcall(Sfx.tab)
					chooseClue(h, y * fullS)
				end)
			end
		end)

		-- The places: a pin each, to tap. The one tapped grows with a white ring; the one being
		-- routed to wears the route's violet.
		local pins: { [string]: { holder: Frame, scale: UIScale, ring: Frame } } = {}
		local PIN_SIZE = 34
		local function paintPins()
			local t = CityGps.target()
			for id, e in pins do
				local on = id == picked
				local going = t ~= nil and t.id == id
				e.ring.Visible = on or going
				e.ring.BackgroundColor3 = if going then CityGps.COLOR else Ui.WHITE
				local want = if on then 1.3 elseif going then 1.15 else 1
				if e.scale.Scale ~= want then
					Motion.tween(e.scale, 0.18, { Scale = want }, "Back")
				end
				e.holder.ZIndex = if on or going then 14 else 12
			end
		end
		for _, p in Route.places() do
			local x, y = M.fromWorld(p.x, p.z)
			-- (Whole, inside the map's edge: the ferry's was cut in half by it.)
			local edge = (PIN_SIZE / 2 + 7) / fullS
			x, y = math.clamp(x, edge, M.W - edge), math.clamp(y, edge, M.H - edge)
			local h = Ui.new("TextButton", { Name = "Place", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x * fullS, y * fullS), Size = UDim2.fromOffset(PIN_SIZE, PIN_SIZE), BackgroundTransparency = 1, ZIndex = 12, Parent = canvas })
			h:SetAttribute("Place", p.id)
			local sc = Ui.new("UIScale", { Scale = 1, Parent = h })
			-- (A soft ring round it when it's picked or being routed to.)
			local ring = Ui.new("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.55, 1.55), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.35, Visible = false, ZIndex = 12, Parent = h }, { Ui.round() })
			local disc = marker(h, "Pin", PIN_SIZE / 2, PIN_SIZE / 2, PIN_SIZE, PIN[p.kind] or SUBWAY, p.icon, 13)
			disc.Active = false
			pins[p.id] = { holder = h, scale = sc, ring = ring }
			Ui.onTap(h :: any, function()
				picked = if picked == p.id then nil else p.id
				pcall(Sfx.tab)
				paintPins()
				refreshCard()
			end)
		end

		-- The parts of town's names keep clear of the pins: a name on a pin moves half a block
		-- (or a block) to the first spot clear of every pin and the names already placed.
		do
			local boxes: { { number } } = {}
			for _, c in clueSpots do
				table.insert(boxes, { c.X - 19, c.Y - 19, c.X + 19, c.Y + 19 })
			end
			for _, p in Route.places() do
				local x, y = M.fromWorld(p.x, p.z)
				table.insert(boxes, { x * fullS - PIN_SIZE / 2 - 4, y * fullS - PIN_SIZE / 2 - 4, x * fullS + PIN_SIZE / 2 + 4, y * fullS + PIN_SIZE / 2 + 4 })
			end
			local ferryName = canvas:FindFirstChild("FerryName") :: TextLabel?
			if ferryName then
				local at, size = ferryName.Position, ferryName.Size
				table.insert(boxes, { at.X.Offset - size.X.Offset / 2, at.Y.Offset, at.X.Offset + size.X.Offset / 2, at.Y.Offset + size.Y.Offset })
			end
			local function clear(b: { number }): boolean
				for _, o in boxes do
					if b[1] < o[3] and b[3] > o[1] and b[2] < o[4] and b[4] > o[2] then
						return false
					end
				end
				return true
			end
			local B = 380 * fullS -- a block (shared/Metro.STEP)
			for _, l in canvas:GetChildren() do
				if l.Name ~= "District" or not l:IsA("TextLabel") then
					continue
				end
				local at = l.Position
				local hw, hh = Ui.textWidth(l.Text, 22) / 2 + 4, 15
				for _, o in { { 0, 0 }, { 0, 0.5 }, { 0, -0.5 }, { 0.5, 0 }, { -0.5, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local x, y = at.X.Offset + o[1] * B, at.Y.Offset + o[2] * B
					local b = { x - hw, y - hh, x + hw, y + hh }
					if clear(b) then
						l.Position = UDim2.fromOffset(x, y)
						table.insert(boxes, b)
						break
					end
				end
			end
		end

		-- The title bar's card: what to do, or the place picked with GO (STOP if it's the one
		-- you're already being routed to).
		local card = Ui.new("Frame", { Name = "Gps", LayoutOrder = 0, Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = extras }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		refreshCard = function()
			for _, k in card:GetChildren() do
				if k:IsA("GuiObject") then
					k:Destroy()
				end
			end
			local t = CityGps.target()
			local id = picked or (t and t.id)
			local p = if id then Route.get(id) else nil
			if not p then
				local hint = "TAP A PLACE FOR DIRECTIONS"
				Ui.text({ Name = "Hint", Text = hint, TextSize = 20, Stroke = 2, StrokeColor = INK, LayoutOrder = 1, Size = UDim2.fromOffset(Ui.textWidth(hint, 20) + 8, 40), Parent = card })
				return
			end
			local going = t ~= nil and t.id == p.id
			local disc = marker(card, "Pin", 0, 0, 38, if going then CityGps.HEX else (PIN[p.kind] or SUBWAY), p.icon, 2)
			disc.AnchorPoint = Vector2.new(0, 0)
			disc.LayoutOrder = 1
			local name = string.upper(p.name)
			Ui.text({ Name = "PlaceName", Text = name, TextSize = 24, Stroke = 2.5, StrokeColor = INK, LayoutOrder = 2, Size = UDim2.fromOffset(Ui.textWidth(name, 24) + 8, 40), Parent = card })
			if going then
				Ui.buy({ Name = "Stop", LayoutOrder = 3, Size = UDim2.fromOffset(104, 40) }, "STOP", "broke", function()
					CityGps.set(nil)
					picked = nil
					pcall(Sfx.click)
					paintPins()
					refreshCard()
				end, 20).Parent = card
			else
				Ui.buy({ Name = "Go", LayoutOrder = 3, Size = UDim2.fromOffset(104, 40) }, "GO", "green", function()
					CityGps.set(p.id)
					pcall(Sfx.equip)
					closeFull()
				end, 20).Parent = card
			end
		end
		paintPins()
		refreshCard()

		-- The search: what it finds in the city gets a gold pin and its name here, and its card; anything
		-- else opens the world map on it. (A place being guided to keeps its pin.)
		local findPin: GuiObject? = nil
		local function pinFind(h: any): number
			if findPin then
				findPin:Destroy()
				findPin = nil
			end
			local mw = M.W * fullS
			local px, py = M.fromWorld(h.x, h.z)
			local x, y = px * fullS, py * fullS
			-- (By the map's top edge it hangs under its spot.)
			local under = y < 58
			local discY = if under then 6 else 0
			local holderPin = Ui.new("TextButton", { Name = "Found", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, if under then 0 else 1), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(44, 50), BackgroundTransparency = 1, ZIndex = 16, Parent = canvas })
			Ui.new("Frame", { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(22, if under then 7 else 43), Size = UDim2.fromOffset(11, 11), Rotation = 45, BackgroundColor3 = hex("#5e35b1"), BorderSizePixel = 0, ZIndex = 16, Parent = holderPin })
			local disc = Ui.new("Frame", { Name = "Disc", Position = UDim2.fromOffset(0, discY), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = hex("#ffd23f"), ZIndex = 17, Parent = holderPin }, { Ui.round(), Ui.stroke(3, hex("#5e35b1")) })
			Ui.glyph(disc, h.icon, 26, 18)
			-- (Its name on the side with room that isn't under your own arrow, or else below it.)
			local w = Ui.textWidth(h.name, 20) + 8
			local at = where()
			local yx, yy = -1000, -1000
			if at then
				yx, yy = M.fromWorld(at.X, at.Z)
				yx, yy = yx * fullS, yy * fullS
			end
			local level = math.abs(yy - (if under then y + 27 else y - 29)) < 34
			local fitsR, fitsL = x + 28 + w < mw - 8, x - 28 - w > 8
			local clearR = fitsR and not (level and yx > x and yx < x + 28 + w + 20)
			local clearL = fitsL and not (level and yx < x and yx > x - 28 - w - 20)
			local right = clearR or not clearL and fitsR
			local below = not clearR and not clearL and not under and y + 30 < M.H * fullS and x - w / 2 > 8 and x + w / 2 < mw - 8
			Ui.text({
				Name = "Name",
				Text = h.name,
				TextSize = 20,
				Stroke = 2.5,
				StrokeColor = INK,
				AnchorPoint = Vector2.new(if below then 0.5 elseif right then 0 else 1, 0.5),
				Position = UDim2.fromOffset(if below then 22 elseif right then 50 else -6, if below then 64 else discY + 21),
				Size = UDim2.fromOffset(w, 24),
				TextXAlignment = if below then Enum.TextXAlignment.Center elseif right then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
				ZIndex = 17,
				Parent = holderPin,
			})
			findPin = holderPin
			Ui.onTap(holderPin :: any, function()
				pcall(Sfx.tab)
				chooseClue(h, y)
			end)
			local x0 = if below then x - math.max(24, w / 2) elseif right then x - 24 else x - 28 - w
			local x1 = if below then x + math.max(24, w / 2) elseif right then x + 28 + w else x + 24
			makeWay("find", Rect.new(x0, if under then y else y - 53, x1, if under then y + 53 elseif below then y + 28 else y), holderPin)
			return y
		end
		local function inCity(h: any): boolean
			local px, py = M.fromWorld(h.x, h.z)
			return h.region == "main" and px > 0 and py > 0 and px < M.W and py < M.H
		end
		-- (Its own menu, in the map's place: its X comes back here.)
		local function search(): any
			closeFull()
			return MapFind.open(root, {
				onPick = function(e: any)
					local h = MapFind.spot(e)
					if inCity(h) then
						openFull(h)
					else
						(require(script.Parent.Warp) :: any).map({ find = e })
					end
				end,
				onBack = function()
					openFull()
				end,
			})
		end
		MapFind.button(extras, 1, search) -- (with the other buttons, the words before them)
		CityMapUi._search = search
		local to = GuideMe.spot()
		if to and string.sub(to.id, 1, #MapFind.PREFIX) == MapFind.PREFIX and inCity(to) then
			pinFind(to)
		end
		if found then
			chooseClue(found, pinFind(found))
		end
		CityMapUi._pins = pins
		CityMapUi._pick = function(id: string?)
			picked = id
			paintPins()
			refreshCard()
		end
	end
	local function toggleFull()
		if full and full.Parent then
			closeFull()
		elseif holder.Visible then
			openFull()
		end
	end
	-- The GPS's way on both maps, redrawn when it changes and as you go.
	local lastDrawn = -1
	local lastAt = 0
	local function redrawRoutes()
		lastDrawn = CityGps.version
		lastAt = os.clock()
		drawRoute(canvas, S, 7, 26)
		local ff = fullFrame
		if ff and ff.Parent then
			drawRoute(ff, fullS, 6, 0)
		end
	end
	-- (Out of the city with no map up there's nothing to draw on: it catches up when one shows.)
	local shown = false
	local function mapUp(): boolean
		return shown or (fullFrame ~= nil and (fullFrame :: Frame).Parent ~= nil)
	end
	CityGps.changed.Event:Connect(function()
		if mapUp() or not CityGps.target() then
			redrawRoutes()
		end
	end)
	CityGps.onArrive = function(p: any)
		pcall(Sfx.notify)
		if ctx.toast then
			ctx.toast(`{p.icon} You've arrived at {p.name}!`)
		end
	end
	CityGps.start()
	Ui.onTap(face :: any, toggleFull)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.M then
			return
		end
		if holder.Visible or (full and full.Parent) then
			CityMapUi.lastKey = os.clock()
		end
		MapFind.close()
		toggleFull()
	end)

	-- While it shows, the top-centre cards and toasts keep clear of it (a quest's or the Grand
	-- Prix's banner reached under it on a phone, where it sits left of the button column):
	-- client/RacewayHud corner blocks.
	local function stack(on: boolean)
		holder:SetAttribute("CornerBlock", on)
		root:SetAttribute("CityMapUp", on) -- (M is this map's now: client/Hud takes its key cap off MAP.)
		local ok, RacewayHud = pcall(require, script.Parent.Parent.RacewayHud)
		if ok and RacewayHud then
			(RacewayHud :: any).layout()
		end
	end
	-- Its spot: the top right, or left of the button column where that reaches up to it.
	local function keysUp(): boolean
		local right = root:FindFirstChild("Right")
		local keys = right and right:FindFirstChild("Keys")
		return right ~= nil and keys ~= nil and (right :: GuiObject).Visible and (keys :: GuiObject).Visible and keys:GetAttribute("DriveHidden") ~= true
	end
	-- How much lower the keys row ends than at its laptop size: a phone draws it bigger and a little
	-- lower (Hud's KeysFit), and the map sat over the bottoms of its tiles (phone play-through
	-- 2026-12-26).
	local function keysGrown(): number
		local right = root:FindFirstChild("Right")
		local keys = right and right:FindFirstChild("Keys") :: GuiObject?
		local fit = keys and keys:FindFirstChild("KeysFit") :: UIScale?
		if not keys or not fit then
			return 0
		end
		return math.max(0, math.ceil(keys.Position.Y.Offset - 48 + Ui.HUD_TILE * (fit.Scale - 1)))
	end
	local function place()
		local rh = root.Size.Y.Offset
		local top = if keysUp() then CityMapUi.TOP_KEYS + keysGrown() else CityMapUi.TOP
		local colTop = if ctx.columnTop then ctx.columnTop() else 0
		local clear = rh - colTop > top + size + 4 + 12
		local right = if clear then CityMapUi.EDGE else (ctx.columnLeft or 82) + 12
		local want = UDim2.new(1, -right, 0, top)
		if holder.Position ~= want then
			holder.Position = want
			if holder:GetAttribute("CornerBlock") == true then
				stack(true)
			end
		end
	end

	-- The police dots (CityMapUi.dots): a pool of small discs, split red and blue, on the canvas.
	local pool: { Frame } = {}
	local starPool: { TextLabel } = {}
	local function copDots(on: Instance)
		local f = CityMapUi.dots
		local list = if f then f() else {}
		for i, p in list do
			local d = pool[i]
			if not d then
				d = Ui.new("Frame", { Name = "Cop", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(15, 15), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 14, Parent = on }, {
					Ui.round(),
					Ui.stroke(2.5, Ui.WHITE),
					Ui.new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("#ff2b2b")), ColorSequenceKeypoint.new(0.49, Color3.fromHex("#ff2b2b")), ColorSequenceKeypoint.new(0.51, Color3.fromHex("#2f6bff")), ColorSequenceKeypoint.new(1, Color3.fromHex("#2f6bff")) }) }),
				})
				pool[i] = d
			end
			local x, y = M.fromWorld(p.X, p.Z)
			d.Position = UDim2.fromOffset(math.floor(x * S + 0.5), math.floor(y * S + 0.5))
			d.Visible = true
		end
		for i = #list + 1, #pool do
			pool[i].Visible = false
		end
		-- Wanted players (for a cop): gold stars that pulse.
		local g = CityMapUi.stars
		local wanted = if g then g() else {}
		local pulse = 1 + 0.15 * math.sin(os.clock() * 8)
		for i, p in wanted do
			local st = starPool[i]
			if not st then
				st = Ui.text({ Name = "Wanted", Text = "★", TextSize = 24, Body = true, Weight = "heavy", TextColor3 = Color3.fromHex("#ffcc33"), Stroke = 2.5, StrokeColor = Color3.fromHex("#10131c"), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), ZIndex = 15, Parent = on })
				Ui.new("UIScale", { Parent = st })
				starPool[i] = st
			end
			local x, y = M.fromWorld(p.X, p.Z)
			st.Position = UDim2.fromOffset(math.floor(x * S + 0.5), math.floor(y * S + 0.5))
			local sc = st:FindFirstChildOfClass("UIScale")
			if sc then
				sc.Scale = pulse
			end
			st.Visible = true
		end
		for i = #wanted + 1, #starPool do
			starPool[i].Visible = false
		end
	end

	local nextCheck = 0
	local function update()
		local now = os.clock()
		if now >= nextCheck then
			nextCheck = now + 0.25
			local want = wanted()
			if want ~= shown then
				shown = want
				if want then
					place()
					holder.Visible = true
					stack(true)
					-- It grows in from its corner (Motion.pop would re-anchor it to its middle).
					if not Motion.reduced() then
						pop.Scale = 0.8
						Motion.tween(pop, 0.25, { Scale = 1 }, "Back")
					end
				else
					holder.Visible = false
					stack(false)
				end
			elseif shown then
				place()
			end
		end
		local at, look = where()
		if not at or not look then
			return
		end
		local px, py = M.fromWorld(at.X, at.Z)
		local rot = M.heading(look.X, look.Z)
		if shown then
			local w, h = size - rim * 2, size - rim * 2
			-- (Only when it moved a whole unit: the map is hundreds of frames.)
			local cx, cy = math.floor(w / 2 - px * S + 0.5), math.floor(h / 2 - py * S + 0.5)
			local was = canvas.Position
			if was.X.Offset ~= cx or was.Y.Offset ~= cy then
				canvas.Position = UDim2.fromOffset(cx, cy)
			end
			if math.abs(you.Rotation - rot) > 0.5 then
				you.Rotation = rot
			end
			copDots(canvas)
		end
		-- (The line's start follows you: redraw it every so often while a route is set.)
		if mapUp() and CityGps.target() and (CityGps.version ~= lastDrawn or now - lastAt > 0.5) then
			redrawRoutes()
		end
		local fy = fullYou
		if fy and full and full.Parent then
			fy.Position = UDim2.fromOffset(px * fullS, py * fullS)
			fy.Rotation = rot
		end
	end
	update()
	RunService.RenderStepped:Connect(update)
	CityMapUi.toggle = toggleFull
	-- (Whether M is this map's: client/Popups/Warp opens the world map with it everywhere else.)
	CityMapUi.shown = function(): boolean
		return holder.Visible or (full ~= nil and full.Parent ~= nil)
	end
	CityMapUi.redraw = redrawRoutes
	CityMapUi.update = update
	CityMapUi.place = place
end

return CityMapUi
