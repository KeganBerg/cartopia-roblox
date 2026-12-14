--!strict
-- Meridian City's map (Kegan, 2026-12-14: "Add mini map when entering meridian city limits and m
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

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local TownCamera = require(script.Parent.Parent.TownCamera) :: any
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Map: any = nil
local function map(): any
	if not Map then
		Map = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CityMap")) :: any
	end
	return Map
end

local CityMapUi = {}

-- The minimap's size and scale (HUD units: phones see it at 0.66).
CityMapUi.MINI = 196 -- its card, rim included
CityMapUi.RIM = 5 -- the white rim round the map (the map's square corners sit inside the card's rounding)
CityMapUi.SCALE = 0.17 -- HUD units per stud: about 1,100 studs (three blocks) across
CityMapUi.TOP = 112 -- under the coins/keys row at the top right
CityMapUi.EDGE = 10 -- from the screen's right edge, as the HUD's other top-right items

-- The map's colours: light streets between blocks tinted by their part of town, darker buildings.
local LAND = "#d3e1c6"
local STREET = "#f6f7f9"
local BLOCK = { downtown = "#b8c4d6", market = "#ecd2ad", old = "#e3c2b2", mixed = "#cfd4db" }
local BUILDING = { downtown = "#7489a8", market = "#dc9f5c", old = "#c4806a", mixed = "#9aa5b4" }
local PARK = "#a7d98b"
local PLAZA = "#f1e8d4"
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
	Ui.text({ Name = "Icon", Text = icon, TextSize = math.floor(size * 0.62), Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = disc })
	return disc
end

-- The whole city drawn at `S` HUD units per stud, in a frame of its own (its top-left is the map's).
-- full: the full map's names (parts of town, the square, the Raceway) and bigger markers.
local function drawCity(parent: Instance, S: number, full: boolean): Frame
	local M = map()
	local canvas = Ui.new("Frame", { Name = "Canvas", Size = UDim2.fromOffset(M.W * S, M.H * S), BackgroundColor3 = hex(LAND), BorderSizePixel = 0, ZIndex = 2, Parent = parent })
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
	-- The marks: subway stations, the Raceway's flag, and (full map) the names.
	local disc = if full then 30 else 22
	for _, m in M.marks() do
		local x, y = m.x * S, m.y * S
		if m.kind == "station" then
			marker(canvas, "Subway", x, y, disc, SUBWAY, "🚇", 10)
		elseif m.kind == "raceway" then
			marker(canvas, "Raceway", x, y, disc + 4, "#e53935", "🏁", 10)
			if full then
				Ui.text({ Name = "RacewayName", Text = m.name, TextSize = 20, Stroke = 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + disc / 2 + 6), Size = UDim2.fromOffset(200, 22), ZIndex = 12, Parent = canvas })
			end
		elseif m.kind == "square" and full then
			Ui.text({ Name = "SquareName", Text = m.name, TextSize = 18, Stroke = 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + (map().STREET + 190) * S + 6), Size = UDim2.fromOffset(240, 20), ZIndex = 12, Parent = canvas })
		elseif m.kind == "district" and full then
			Ui.text({ Name = "District", Text = m.name, TextSize = 22, Stroke = 2.5, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(220, 26), ZIndex = 12, Parent = canvas })
		end
	end
	return canvas
end
CityMapUi.drawCity = drawCity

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
	local fullS = 0.15
	local function closeFull()
		local o = full
		full, fullYou = nil, nil
		if o and o.Parent then
			Motion.panelOut(o)
		end
	end
	local function openFull()
		if full and full.Parent then
			return
		end
		local overlay, _sheet, body, extras = Ui.panel(root, "🗺️ Meridian City", { width = 1240, height = 780, keepWidth = true, onClose = closeFull })
		overlay.Name = "CityMapFull"
		full = overlay
		pcall(Sfx.menuOpen)
		if keys then
			local k = Ui.new("Frame", { Name = "Key", LayoutOrder = 1, Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Ui.WHITE, Parent = extras }, { Ui.corner(10), Ui.stroke(2.5, INK) })
			Ui.text({ Text = "M", TextSize = 22, TextColor3 = INK, Size = UDim2.fromScale(1, 1), Parent = k })
		end
		-- Fit the whole city in the body, at one scale both ways (as Ui.panel sizes its sheet).
		local _, top = Ui.topbarInset()
		local rw, rh = root.Size.X.Offset, root.Size.Y.Offset
		local bw = math.min(rw - 40, 1240) - 28
		local bh = math.min(rh - 40 - top, 780) - 61 - 10 - 14
		fullS = math.min(bw / M.W, bh / M.H)
		local frame = Ui.new("Frame", { Name = "Map", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(M.W * fullS, M.H * fullS), BackgroundColor3 = hex(LAND), ClipsDescendants = true, Parent = body }, {
			Ui.corner(14),
			Ui.stroke(3, INK),
		})
		drawCity(frame, fullS, true)
		fullYou = arrow(frame, 30)
	end
	local function toggleFull()
		if full and full.Parent then
			closeFull()
		elseif holder.Visible then
			openFull()
		end
	end
	Ui.onTap(face :: any, toggleFull)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.M then
			return
		end
		toggleFull()
	end)

	-- Its spot: the top right, or left of the button column where that reaches up to it.
	local function place()
		local rh = root.Size.Y.Offset
		local colTop = if ctx.columnTop then ctx.columnTop() else 0
		local clear = rh - colTop > CityMapUi.TOP + size + 4 + 12
		local right = if clear then CityMapUi.EDGE else (ctx.columnLeft or 82) + 12
		local want = UDim2.new(1, -right, 0, CityMapUi.TOP)
		if holder.Position ~= want then
			holder.Position = want
		end
	end

	local shown = false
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
					-- It grows in from its corner (Motion.pop would re-anchor it to its middle).
					if not Motion.reduced() then
						pop.Scale = 0.8
						Motion.tween(pop, 0.25, { Scale = 1 }, "Back")
					end
				else
					holder.Visible = false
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
	CityMapUi.update = update
	CityMapUi.place = place
end

return CityMapUi
