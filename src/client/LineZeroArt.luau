--!strict
-- The Citywide Mystery's flat drawings (shared/LineZero), each on a canvas of its own size, so the
-- same one is drawn on the thing in the world (client/LineZero, a SurfaceGui) and on its card
-- (client/Popups/LineZero, under a UIScale):
--
--   Art.board(parent, state, onPhoto)  what's pinned to the case board's cork: the newspaper, the
--                                      note with the wait, Station 13's photo, the four clues'
--                                      photos, red string between them
--   Art.map(parent, state)             a subway station's route map, the 13th dot flickering on it
--   Art.ticket / Art.logbook           what clues 1 and 2 leave you
--   Art.photo(parent, k, w, h)         clue k's little picture

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LineZero = require(Shared:WaitForChild("LineZero")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Ui = require(script.Parent.Ui) :: any

local Art = {}

Art.BOARD = { w = 1120, h = 660 } -- the same shape as shared/CaseBoard.FACE
Art.MAP = { w = 880, h = 680 } -- and as shared/StreetKit's SubwayMap

local MARKER = Font.fromEnum(Enum.Font.PermanentMarker)
local OSWALD = Font.fromEnum(Enum.Font.Oswald)
local NEWS = Font.fromEnum(Enum.Font.Merriweather)
Art.MARKER, Art.OSWALD, Art.NEWS = MARKER, OSWALD, NEWS

local function hex(c: string): Color3
	return Color3.fromHex(c)
end
local INK = hex("#26221c")
local PAPER = hex("#f3ead2")
local RED = hex("#c62828")
local STRING = hex("#c22626")
local GREEN = hex("#2e7d32")

-- A plain box, x and y from its parent's top left.
local function box(parent: Instance, x: number, y: number, w: number, h: number, c: string, o: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = hex(c)
	f:SetAttribute("Flat", true)
	f.ZIndex = #parent:GetChildren() + 1 -- (drawn in the order they're made)
	for k, v in o or {} do
		if k == "round" then
			Ui.corner(v).Parent = f
		elseif k == "grad" then
			Ui.gradient(v[1], v[2]).Parent = f
		elseif k == "stroke" then
			Ui.stroke(v[1], hex(v[2])).Parent = f
		else
			(f :: any)[k] = v
		end
	end
	f.Parent = parent
	return f
end

-- Words in a box, as big as `size` or smaller where they wouldn't fit.
local function words(parent: Instance, text: string, x: number, y: number, w: number, h: number, size: number, font: Font, c: Color3, o: { [string]: any }?): TextLabel
	local l = Ui.text({ Text = text, FontFace = font, TextSize = size, TextColor3 = c, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) })
	l.TextScaled = true
	l.ZIndex = #parent:GetChildren() + 1
	Ui.new("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 8, Parent = l })
	for k, v in o or {} do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end
Art.box, Art.words = box, words

-- A line between two points.
local function line(parent: Instance, x0: number, y0: number, x1: number, y1: number, w: number, c: Color3): Frame
	local dx, dy = x1 - x0, y1 - y0
	local f = box(parent, (x0 + x1) / 2, (y0 + y1) / 2, math.sqrt(dx * dx + dy * dy) + w, w, "#ffffff", { round = w / 2 })
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Rotation = math.deg(math.atan2(dy, dx))
	f.BackgroundColor3 = c
	return f
end

local function disc(parent: Instance, x: number, y: number, d: number, c: string): Frame
	local f = box(parent, x - d / 2, y - d / 2, d, d, c, { round = math.ceil(d / 2) })
	return f
end

-- A round-headed pin, its shine.
local function pin(parent: Instance, x: number, y: number, c: string?)
	disc(parent, x + 3, y + 5, 22, "#3a2a18").BackgroundTransparency = 0.65
	disc(parent, x, y, 22, c or "#d63a2f")
	disc(parent, x - 4, y - 4, 7, "#ffffff").BackgroundTransparency = 0.25
end

-- ---------------------------------------------------------------------------------------------
-- Little pictures.

-- Station 13: a bricked-up arch in white tiles.
local function archPicture(p: Instance, w: number, h: number)
	local back = box(p, 0, 0, w, h, "#cfd4cf", { grad = { "#d9ddd6", "#8f978f" } })
	-- (Tiles: thin grout lines.)
	for k = 1, 6 do
		box(back, 0, h * k / 7, w, 1.5, "#7f877f").BackgroundTransparency = 0.45
	end
	for k = 1, 9 do
		box(back, w * k / 10, 0, 1.5, h, "#7f877f").BackgroundTransparency = 0.45
	end
	local aw, ah = w * 0.4, h * 0.74
	local ax, r = (w - aw) / 2, aw / 2
	-- (Round on top, straight to the floor: its stone surround, then the dark joints.)
	for _, e in { { w * 0.03, "#5a6660" }, { 0, "#5f3324" } } do
		local more = e[1] :: number
		disc(back, w / 2, h - ah + r, aw + more * 2, e[2] :: string)
		box(back, ax - more, h - ah + r, aw + more * 2, ah - r, e[2] :: string)
	end
	local rows, bw = 9, aw / 4
	local bh = ah / rows
	for row = 0, rows - 1 do
		-- (Each row as wide as the arch is there.)
		local top = row * bh + 1.5
		local half = if top < r then math.sqrt(math.max(0, r * r - (r - top) ^ 2)) else r
		for c = -1, 4 do
			local x0 = math.max(r - half + 2, c * bw + (if row % 2 == 0 then 0 else bw / 2) + 1.5)
			local x1 = math.min(r + half - 2, (c + 1) * bw + (if row % 2 == 0 then 0 else bw / 2) - 1.5)
			if x1 - x0 > 4 then
				box(back, ax + x0, h - ah + top, x1 - x0, bh - 3, ({ "#a2543a", "#8f4630", "#b0624a" })[(row * 3 + c + 1) % 3 + 1])
			end
		end
	end
	-- (Its sign, green enamel.)
	local s = box(back, w * 0.3, h * 0.05, w * 0.4, h * 0.17, "#0f3d26", { round = 4, stroke = { 2, "#e9e2c8" } })
	words(s, "13", 0, 0, w * 0.4, h * 0.17, h * 0.15, OSWALD, hex("#fff4da"))
end

-- Clue 1: a corner of a subway map, one dot too many on it.
local function dotPicture(p: Instance, w: number, h: number)
	local back = box(p, 0, 0, w, h, "#eef2ee", { grad = { "#f7f9f4", "#cfd8cf" } })
	local y = h * 0.68
	line(back, w * 0.08, y, w * 0.92, y, h * 0.06, hex("#2f6fd6"))
	line(back, w * 0.3, h * 0.12, w * 0.3, y, h * 0.06, hex("#2e9d57"))
	for _, x in { 0.12, 0.3, 0.56, 0.86 } do
		disc(back, w * x, y, h * 0.13, "#1b2a4a")
		disc(back, w * x, y, h * 0.07, "#ffffff")
	end
	for k = 0, 4 do
		local t = k / 4
		disc(back, w * (0.56 + 0.16 * t), y - h * 0.4 * t, h * 0.03, "#8b8f94")
	end
	disc(back, w * 0.74, h * 0.25, h * 0.3, "#ff5a4a").BackgroundTransparency = 0.65
	disc(back, w * 0.74, h * 0.25, h * 0.17, "#e53126")
end

-- Clue 2: the carriage in its field.
local function carriagePicture(p: Instance, w: number, h: number)
	local back = box(p, 0, 0, w, h, "#e9d9ae", { grad = { "#d9e2dc", "#efe0b4" } })
	box(back, 0, h * 0.66, w, h * 0.34, "#8f9a55", { grad = { "#a4ac66", "#77803f" } })
	-- (The barn behind, purple.)
	box(back, w * 0.7, h * 0.32, w * 0.2, h * 0.36, "#7a5a9c")
	box(back, w * 0.68, h * 0.27, w * 0.24, h * 0.07, "#4d3a63", { round = 3 })
	box(back, w * 0.77, h * 0.48, w * 0.06, h * 0.2, "#e8e2ee")
	local cw, ch = w * 0.68, h * 0.34
	local x, y = w * 0.06, h * 0.4
	box(back, x, y - h * 0.05, cw, h * 0.1, "#6d7478", { round = 8 })
	local car = box(back, x, y, cw, ch, "#a7aeb0", { grad = { "#c3c9ca", "#858d90" } })
	box(car, 0, ch * 0.62, cw, ch * 0.13, "#2e7d4f")
	for k = 0, 4 do
		box(car, cw * (0.05 + k * 0.19), ch * 0.16, cw * 0.13, ch * 0.34, "#33424a", { round = 2 })
	end
	for _, u in { 0.16, 0.3, 0.7, 0.84 } do
		disc(back, x + cw * u, y + ch + h * 0.03, h * 0.11, "#2b2b2b")
	end
	box(back, 0, y + ch + h * 0.075, w * 0.84, h * 0.025, "#6a4a34")
end

-- Clue k's picture, filling a box; nil for one that isn't in the game yet.
function Art.photo(parent: Instance, k: number, w: number, h: number)
	local f = box(parent, 0, 0, w, h, "#2c3036")
	if k == 1 then
		dotPicture(f, w, h)
	elseif k == 2 then
		carriagePicture(f, w, h)
	else
		words(f, "?", 0, 0, w, h, h * 0.7, MARKER, hex("#8a929c"))
	end
	return f
end

-- ---------------------------------------------------------------------------------------------
-- The case board.

export type BoardState = {
	view: any, -- LineZero.View
	now: number,
	solves: { number }?, -- how many players solved each clue
}

-- What the note says: its head, and the wait under it.
local function noteOf(now: number): (string, string)
	local left = LineZero.untilNext(now)
	local k = LineZero.live(now) + 1
	if left and left > 0 then
		return if k == 1 then "FIRST CLUE" else "NEXT CLUE", LineZero.wait(left)
	elseif left then
		return "NEXT CLUE", "SOON"
	end
	return "STATION 13", LineZero.wait(math.max(0, LineZero.OPENING - now))
end

-- Returns a function that keeps the waits going: call it with a new time (or a new state, to
-- draw it all again).
function Art.board(parent: Instance, state: BoardState, onPhoto: ((k: number) -> ())?): (now: number) -> ()
	local ticks: { (now: number) -> () } = {}
	local view = state.view or { live = 0, solved = {}, seen = 0 }
	local now = state.now

	-- A paper with its soft shadow, turned a little.
	local function paper(x: number, y: number, w: number, h: number, turn: number, c: string): Frame
		local hold = box(parent, x + w / 2, y + h / 2, w, h, "#000000", { BackgroundTransparency = 1, Rotation = turn })
		hold.AnchorPoint = Vector2.new(0.5, 0.5)
		box(hold, 5, 8, w, h, "#2a1a08", { round = 4 }).BackgroundTransparency = 0.7
		return box(hold, 0, 0, w, h, c, { round = 3 })
	end

	-- The newspaper, top left.
	local news = paper(34, 30, 330, 250, -3, "#efe6cf")
	words(news, "THE VELORA POST", 14, 12, 302, 32, 28, NEWS, INK)
	box(news, 14, 46, 302, 3, "#26221c")
	words(news, "LAST TRAIN VANISHES", 14, 54, 302, 40, 34, OSWALD, INK)
	local pic = box(news, 14, 102, 180, 112, "#b9b09a", { grad = { "#cfc7b2", "#8d8571" } })
	-- (The train's face, coming out of its tunnel.)
	box(pic, 30, 8, 120, 104, "#3b372f", { round = 50 })
	box(pic, 52, 28, 76, 84, "#a59d88", { round = 10 })
	box(pic, 60, 40, 26, 28, "#2f2c26", { round = 3 })
	box(pic, 94, 40, 26, 28, "#2f2c26", { round = 3 })
	disc(pic, 90, 88, 22, "#fff8dc")
	for k = 0, 4 do
		box(news, 206, 106 + k * 23, if k == 4 then 74 else 110, 8, "#8d8674").BackgroundTransparency = 0.25
	end
	words(news, "1978", 14, 217, 302, 28, 24, NEWS, INK)

	-- The note, top right: how long till the next one.
	local note = paper(812, 34, 258, 236, 3, "#ffe36b")
	Ui.gradient("#ffec8a", "#fbd44a").Parent = note
	local headL = words(note, "", 14, 18, 230, 56, 40, MARKER, INK)
	local waitL = words(note, "", 14, 78, 230, 90, 66, MARKER, RED)
	local dayL = words(note, "Every Monday", 14, 176, 230, 40, 28, MARKER, INK)
	table.insert(ticks, function(t: number)
		local h, w = noteOf(t)
		headL.Text, waitL.Text = h, w
		dayL.Visible = h ~= "STATION 13"
	end)

	-- Station 13, top middle: the photo it all leads to, and when it opens.
	local top = paper(412, 22, 316, 288, 0, "#f6f3ea")
	local tp = box(top, 14, 14, 288, 176, "#2c3036")
	archPicture(tp, 288, 176)
	words(top, "STATION 13", 10, 192, 296, 40, 34, MARKER, INK)
	local openL = words(top, "", 10, 230, 296, 32, 26, MARKER, RED)
	table.insert(ticks, function(t: number)
		openL.Text = if t < LineZero.OPENING then `Opens in {LineZero.wait(LineZero.OPENING - t)}` else "Opening soon"
	end)

	-- The four clues along the bottom, a string from each up to Station 13.
	local PW, PH = 244, 296
	for k, clue in LineZero.CLUES do
		local x = 40 + (k - 1) * 264
		local y = 344 + (if k % 2 == 0 then 6 else -4)
		local turn = ({ -2.5, 1.5, -1.5, 2.5 })[k]
		local open = k <= view.live
		local solved = view.solved[k] == true
		local card = paper(x, y, PW, PH, turn, "#f6f3ea")
		local pw, ph = PW - 28, 196
		local frame = box(card, 14, 14, pw, ph, "#2c3036")
		if open then
			Art.photo(frame, k, pw, ph)
		else
			words(frame, "?", 0, 0, pw, ph, 130, MARKER, hex("#7d8590"))
		end
		if solved then
			-- (A green tick stamped across it.)
			local stamp = box(card, PW - 92, 124, 92, 92, "#2e7d32", { round = 46, stroke = { 6, "#ffffff" }, Rotation = -8 })
			line(stamp, 24, 48, 40, 64, 11, Color3.new(1, 1, 1))
			line(stamp, 40, 64, 70, 30, 11, Color3.new(1, 1, 1))
		end
		if open then
			words(card, clue.name, 8, ph + 18, PW - 16, 42, 32, MARKER, INK)
			words(card, if solved then "SOLVED" else "UNSOLVED", 8, ph + 58, PW - 16, 34, 27, MARKER, if solved then GREEN else RED)
		else
			words(card, `Clue {k}`, 8, ph + 18, PW - 16, 42, 32, MARKER, INK)
			local w = words(card, "", 8, ph + 58, PW - 16, 34, 27, MARKER, hex("#6b6558"))
			table.insert(ticks, function(t: number)
				local left = LineZero.opensAt(k) - t
				w.Text = if left > 0 then `In {LineZero.wait(left)}` else "Soon"
			end)
		end
		if onPhoto and open then
			local b = Instance.new("TextButton")
			b.Name = `Clue{k}`
			b.Text = ""
			b.BackgroundTransparency = 1
			b.AutoButtonColor = false
			b.Size = UDim2.fromOffset(PW, PH)
			b.Position = UDim2.fromOffset(x, y)
			b.ZIndex = 200
			b.Parent = parent
			b.Activated:Connect(function()
				onPhoto(k)
			end)
		end
	end
	-- The strings over them, and every pin.
	local function pinOf(k: number): (number, number)
		return 40 + (k - 1) * 264 + PW / 2, 356 + (if k % 2 == 0 then 6 else -4)
	end
	for k = 1, #LineZero.CLUES do
		local x, y = pinOf(k)
		line(parent, x, y, 570, 296, 5, STRING)
	end
	for k = 1, #LineZero.CLUES do
		pin(parent, pinOf(k))
	end
	pin(parent, 570, 296, "#e0a92e")
	pin(parent, 199, 30)
	pin(parent, 941, 36)

	local function tick(t: number)
		for _, f in ticks do
			f(t)
		end
	end
	tick(now)
	return tick
end

-- ---------------------------------------------------------------------------------------------
-- The subway map.

-- Where each station's dot sits on the drawing (shared/Metro.stations' order), and its name: below
-- its dot unless `up` or `side` says so.
local STOPS = {
	{ x = 120, y = 190, side = 1 },
	{ x = 120, y = 330, side = 1 },
	{ x = 180, y = 480 },
	{ x = 322, y = 480, up = true },
	{ x = 470, y = 170, side = -1 },
	{ x = 470, y = 480 },
	{ x = 628, y = 480, up = true },
	{ x = 760, y = 480 },
	{ x = 760, y = 330, side = -1 },
	{ x = 760, y = 190, side = -1 },
}
Art.STOPS = STOPS
Art.GHOST = { x = 578, y = 306 } -- the 13th dot
local LOOP = { 1, 2, 3, 4, 6, 7, 8, 9, 10 }

export type MapState = {
	here: number, -- the station it hangs in
	ghost: string, -- "off": wiped clean; "flicker": clue 1 is open; "on": solved, and named
}

-- Returns a function that flickers the 13th dot: call it with the time.
function Art.map(parent: Instance, state: MapState): (t: number) -> ()
	local W, H = Art.MAP.w, Art.MAP.h
	local card = box(parent, 0, 0, W, H, "#fbfaf4")
	box(card, 0, 0, W, 92, "#16294a")
	-- (The line's badge.)
	disc(card, 58, 46, 60, "#ffffff")
	disc(card, 58, 46, 48, "#2e9d57")
	words(card, "M", 30, 18, 56, 56, 36, OSWALD, Color3.new(1, 1, 1))
	words(card, "VELORA SUBWAY", 104, 14, 500, 64, 50, OSWALD, Color3.new(1, 1, 1), { TextXAlignment = Enum.TextXAlignment.Left })

	-- Line Zero: rubbed out, its dashes still showing through, and its last dot.
	local G = Art.GHOST
	local S6 = STOPS[6]
	local smear = box(card, (S6.x + G.x) / 2, (S6.y + G.y) / 2, math.sqrt((G.x - S6.x) ^ 2 + (G.y - S6.y) ^ 2) + 100, 100, "#dcd9cd", { round = 50, Rotation = math.deg(math.atan2(G.y - S6.y, G.x - S6.x)) })
	smear.AnchorPoint = Vector2.new(0.5, 0.5)
	smear.BackgroundTransparency = 0.35
	-- The two lines, corners rounded by their joints.
	local BLUE, GRN = hex("#2f6fd6"), hex("#2e9d57")
	line(card, STOPS[5].x, STOPS[5].y, STOPS[6].x, STOPS[6].y, 18, GRN)
	for i = 2, #LOOP do
		local a, b = STOPS[LOOP[i - 1]], STOPS[LOOP[i]]
		line(card, a.x, a.y, b.x, b.y, 18, BLUE)
	end
	for k = 1, 8 do
		local t = k / 10
		disc(card, S6.x + (G.x - S6.x) * t, S6.y + (G.y - S6.y) * t, 9, "#a9a698")
	end
	local halo = disc(card, G.x, G.y, 78, "#ff5a4a")
	local dot = disc(card, G.x, G.y, 40, "#e53126")
	local core = disc(card, G.x, G.y, 18, "#ffffff")
	local function show(a: number)
		halo.BackgroundTransparency = 1 - 0.45 * a
		dot.BackgroundTransparency = 1 - a
		core.BackgroundTransparency = 1 - a
	end
	if state.ghost == "on" then
		words(card, "Ashgate", G.x - 90, G.y - 84, 180, 40, 31, MARKER, RED)
	end

	for i, st in Metro.stations() do
		local p = STOPS[i]
		if not p then
			break
		end
		local mine = i == state.here
		if mine then
			disc(card, p.x, p.y, 62, "#ffc928")
		end
		disc(card, p.x, p.y, 38, "#16294a")
		disc(card, p.x, p.y, 22, "#ffffff")
		local w = 220
		local x, y, align = p.x - w / 2, p.y + 32, Enum.TextXAlignment.Center
		if p.up then
			y = p.y - 76
		elseif p.side then
			y = p.y - 22
			x = if p.side > 0 then p.x + 40 else p.x - 40 - w
			align = if p.side > 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		end
		words(card, st.name, x, y, w, 44, 34, OSWALD, INK, { TextXAlignment = align })
	end

	-- Where this one hangs.
	box(card, 24, H - 84, W - 48, 60, "#ffc928", { round = 12 })
	disc(card, 62, H - 54, 34, "#16294a")
	disc(card, 62, H - 54, 18, "#ffffff")
	words(card, "YOU ARE HERE", 92, H - 80, 330, 52, 38, OSWALD, hex("#16294a"), { TextXAlignment = Enum.TextXAlignment.Left })
	local here = Metro.stations()[state.here]
	words(card, if here then here.name else "", W - 420, H - 80, 376, 52, 38, OSWALD, hex("#16294a"), { TextXAlignment = Enum.TextXAlignment.Right })

	local function tick(t: number)
		if state.ghost == "on" then
			show(1)
		elseif state.ghost == "flicker" then
			-- (A bad bulb: mostly on, dropping out in little runs; soft, never a hard flash.)
			local a = 0.62 + 0.38 * math.sin(t * 2.1)
			local drop = math.max(0, math.sin(t * 7.3) * math.sin(t * 3.1 + 1) - 0.45) * 1.6
			show(math.clamp(a - drop, 0.06, 1))
		else
			show(0)
		end
	end
	tick(0)
	return tick
end

-- ---------------------------------------------------------------------------------------------
-- The evidence.

-- Clue 1's: half a train ticket, torn down its right side (420 x 210).
function Art.ticket(parent: Instance, x: number, y: number): Frame
	local W, H = 420, 210
	local hold = box(parent, x, y, W, H, "#000000", { BackgroundTransparency = 1 })
	local t = box(hold, 0, 0, W - 26, H, "#e8d3a0", { grad = { "#f3e2b8", "#dbc28a" } })
	-- (The torn edge: little steps.)
	local steps = { 20, 10, 24, 14, 6, 18, 26, 12, 20, 8, 16 }
	for k, w in steps do
		box(hold, W - 27, (k - 1) * H / #steps, w, H / #steps + 1, "#dfc892")
	end
	box(t, 12, 12, W - 60, H - 24, "#000000", { BackgroundTransparency = 1, stroke = { 3, "#8c1c1c" } })
	words(t, "LINE ZERO", 24, 22, 250, 44, 38, OSWALD, hex("#8c1c1c"), { TextXAlignment = Enum.TextXAlignment.Left })
	words(t, "ONE WAY TO", 24, 70, 250, 32, 24, OSWALD, INK, { TextXAlignment = Enum.TextXAlignment.Left })
	words(t, "ASHGATE", 24, 98, 260, 60, 54, OSWALD, INK, { TextXAlignment = Enum.TextXAlignment.Left })
	words(t, "1978", 24, 158, 200, 32, 26, OSWALD, INK, { TextXAlignment = Enum.TextXAlignment.Left })
	-- (Punched, and stamped with the hour.)
	disc(t, 344, 56, 30, "#5b4a2a")
	local s = box(t, 286, 100, 92, 74, "#000000", { BackgroundTransparency = 1, round = 37, stroke = { 4, "#8c1c1c" }, Rotation = -12 })
	words(s, "12:00", 6, 14, 80, 46, 30, OSWALD, hex("#8c1c1c"))
	return hold
end

-- Clue 2's: the driver's logbook, open at its last page (420 x 250).
function Art.logbook(parent: Instance, x: number, y: number): Frame
	local W, H = 420, 250
	local hold = box(parent, x, y, W, H, "#4a2c1c", { round = 14 })
	box(hold, 10, 10, W / 2 - 12, H - 20, "#f1e4c3", { round = 6, grad = { "#f6ecd2", "#e2d1a6" } })
	local r = box(hold, W / 2 + 2, 10, W / 2 - 12, H - 20, "#f1e4c3", { round = 6, grad = { "#f6ecd2", "#e2d1a6" } })
	box(hold, W / 2 - 4, 10, 8, H - 20, "#b79f6c")
	for k = 0, 6 do
		box(hold, 28, 40 + k * 28, 154, 3, "#b7a57c")
	end
	words(hold, "LINE ZERO", 24, 16, 162, 26, 22, OSWALD, hex("#8c1c1c"))
	-- (Entries ticked off in ink.)
	for k = 0, 5 do
		box(hold, 34, 50 + k * 28, 60 + (k * 37) % 70, 7, "#3b3a52", { round = 3 }).BackgroundTransparency = 0.25
	end
	words(r, "Listen\nfor the\nphones\nat night", 10, 14, W / 2 - 32, H - 50, 32, MARKER, hex("#2b2a48"), { Rotation = -4, TextWrapped = false })
	return hold
end

return Art
