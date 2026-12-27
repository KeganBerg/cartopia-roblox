--!strict
-- The cards of the 1955 mystery (shared/PastCase has the clues and the rules, server/PastCase checks
-- every answer; client/PastCase opens these from its prompts): someone talking; a truck's tyre
-- held against the marks on Dottie's floor; the slips off the diner's spike and its jukebox; the cut
-- newsreel; the Herald's photographs, developed and put in order; the telephone switchboard; 
-- VLRA's tape machine; the dial of Steele's safe; the Tomorrow's engine; and naming the thief.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Case = require(Shared:WaitForChild("PastCase")) :: any
local Marks = require(Shared:WaitForChild("PastMarks")) :: any

local Ui = require(script.Parent.Parent.Ui) :: any
local Kit = require(script.Parent.Kit) :: any
local Manor = require(script.Parent.Mansion) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Popup = {}

local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
local PAPER = "#fbf4e0"
local INK = Color3.fromHex("#3a2c22")
local NAVY = "#1b2a4a"

local saved: any = nil
local showing = false
local function done()
	showing = false
end
-- The context to draw in, if no other of these cards is up.
function Popup.open(): any
	if not saved or showing then
		return nil
	end
	showing = true
	return saved
end

local function play(name: string)
	pcall(function()
		(Sfx :: any)[name]()
	end)
end

local function hex(c: string): Color3
	return Color3.fromHex(c)
end
-- Each new thing goes on top of what's in `parent` already.
local function above(parent: Instance): number
	return #parent:GetChildren() + 1
end
-- A plain shape at (x, y), w by h, its corners rounded by r.
local function shape(parent: Instance, x: number, y: number, w: number, h: number, c: string, r: number?, turn: number?): Frame
	return Ui.new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = hex(c), BorderSizePixel = 0, Rotation = turn or 0, ZIndex = above(parent), Parent = parent }, { if r then Ui.corner(r) else nil }) :: Frame
end
local function words(parent: Instance, text: string, x: number, y: number, w: number, h: number, size: number, c: Color3, heavy: boolean?): TextLabel
	return Ui.text({ Text = text, Body = true, Weight = if heavy then "heavy" else nil, TextSize = size, TextColor3 = c, TextWrapped = true, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = above(parent), Parent = parent })
end
-- A tappable paper card.
local function sheet(parent: Instance, x: number, y: number, w: number, h: number, top: string, bottom: string, go: () -> ()): TextButton
	local b = Ui.new("TextButton", { Text = "", AutoButtonColor = true, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = above(parent), Parent = parent }, {
		Ui.corner(10),
		Ui.stroke(3, hex("#8a6a4a")),
		Ui.gradient(top, bottom),
	}) :: TextButton
	b.Activated:Connect(function()
		play("click")
		go()
	end)
	return b
end
local function rim(b: Instance, c: Color3, thick: number)
	local s = b:FindFirstChildOfClass("UIStroke")
	if s then
		s.Color, s.Thickness = c, thick
	end
end

-- One of the cards, let down on a small phone until it's clear of Roblox's own buttons in the top
-- corner (as far as the screen has room under it).
local ROOM = 8 -- pixels of screen left under it
local function newCard(ctx: any, remote: RemoteEvent?, w: number, h: number, ...: any): any
	local c = Manor._card(ctx, remote, w, h, ...)
	local shadow = c.face:FindFirstAncestor("Card") :: GuiObject?
	local overlay = shadow and shadow.Parent :: GuiObject?
	if shadow and overlay then
		local left, top = Ui.topbarInset()
		local k = Ui.scaleOf(overlay)
		local cam = workspace.CurrentCamera
		local room = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local over = top + 4 - (room.Y - h * k) / 2
		if top > 0 and over > 0 and (room.X - w * k) / 2 < left then
			local down = math.min(over, (room.Y - h * k) / 2 - ROOM)
			shadow.Position += UDim2.fromOffset(0, math.max(0, down) / k)
		end
	end
	return c
end

-- ---- Someone talking ------------------------------------------------------------------------------

-- Their lines a page at a time; `after` once the last is read.
function Popup.talkCard(ctx: any, who: string, lines: { string }, after: (() -> ())?)
	local W, H = 580, 300
	local read = false
	local c = newCard(ctx, nil, W, H, who, nil, function()
		done()
		if read and after then
			after()
		end
	end)
	c.line.Visible = false
	local box = Ui.new("Frame", { Position = UDim2.fromOffset(24, 66), Size = UDim2.fromOffset(W - 48, 150), BackgroundColor3 = Color3.new(1, 1, 1), Parent = c.face }, { Ui.corner(16), Ui.gradient("#f8edd2", "#efdfba") })
	local text = words(box, "", 18, 8, W - 84, 134, 24, INK, true)
	local page = 0
	local row: Frame? = nil
	local function turn()
		page += 1
		text.Text = lines[page]
		if row then
			row:Destroy()
		end
		local r = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = c.face }) :: Frame
		row = r
		local last = page >= #lines
		read = last
		Kit.buttons(r, H - 66, { { text = if last then "Got it" else "Next", kind = "green", go = if last then c.close else turn } }, 48)
	end
	turn()
end

-- ---- The tyre marks -------------------------------------------------------------------------------

-- One tread's marks, drawn in a panel w by h.
local function tread(parent: Instance, mark: any, w: number, h: number)
	local W = 44 + mark.wide * 34
	local cx, step = w / 2, 25
	local C = "#2b2624"
	local n = math.floor((h - 8) / step)
	for k = 0, n - 1 do
		local y = 4 + (h - 8 - n * step) / 2 + k * step
		for _, s in { -1, 1 } do
			local gone = mark.nick == (if s < 0 then "left" else "right") and k % 3 == 1
			local half = W / 2 - 4
			local len = if gone then half * 0.42 else half
			local x = if s < 0 then cx - 4 - len else cx + 4
			if mark.tread == "zigzag" then
				-- (Its slant is drawn about its own middle, so the two halves still meet.)
				shape(parent, x, y + 5, len, 11, C, 3, s * 24)
			elseif mark.tread == "bars" then
				shape(parent, x, y + 5, len, 13, C, 3)
			elseif mark.tread == "blocks" then
				if not gone then
					shape(parent, if s < 0 then cx - W / 2 else cx + W / 2 - half * 0.76, y + 3, half * 0.76, 18, C, 4)
				end
			elseif not gone then
				shape(parent, if s < 0 then cx - W / 2 else cx + W / 2 - 14, y, 14, step - 1, C, 2)
			end
		end
		if mark.tread == "ribs" then
			shape(parent, cx - 7, y, 14, step - 1, C, 2)
		end
	end
end

function Popup.tireCard(ctx: any, remote: RemoteEvent?, k: number)
	local W, H = 580, 470
	local truck = Case.TRUCKS[k]
	local c = newCard(ctx, remote, W, H, "Do the Tires Match?", nil, done)
	for i, q in { { "Dottie's marks", Case.MARKS }, { string.upper(string.sub(truck.name, 1, 1)) .. string.sub(truck.name, 2), truck.mark } } :: { { any } } do
		local x = 34 + (i - 1) * 266
		words(c.face, q[1], x, 58, 246, 26, 21, INK, true)
		local p = Ui.new("Frame", { Position = UDim2.fromOffset(x, 90), Size = UDim2.fromOffset(246, 264), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, Parent = c.face }, {
			Ui.corner(14),
			Ui.stroke(3, hex(if i == 1 then "#8a6a4a" else "#5f666b")),
			Ui.gradient(if i == 1 then "#d6d0c4" else "#c9d2d7", if i == 1 then "#b9b2a4" else "#a7b2b8"),
		})
		tread(p, q[2], 246, 264)
	end
	c.on(function(action: string, a: any, result: string)
		if action ~= "truck" or a ~= k then
			return
		end
		if result == "right" then
			Manor._say(c, "That's the one!", GREEN)
			play("unlock")
			task.delay(1.2, c.close)
		else
			Manor._say(c, Case.wrongAbout(k) or "Not this one", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Not this one", kind = "grey", go = c.close },
		{
			text = "It's a match",
			kind = "green",
			go = function()
				if remote then
					remote:FireServer("truck", k)
				end
			end,
		},
	})
	return c
end

-- ---- The diner --------------------------------------------------------------------------------------

function Popup.slipsCard(ctx: any, userId: number)
	local W, H = 640, 480
	local c = newCard(ctx, nil, W, H, "Tonight's Slips", "The napkin says: black coffee and cherry pie.", done)
	c.line.Visible = false
	for i, s in Case.slips(userId) do
		local x, y = 26 + ((i - 1) % 3) * 200, 88 + math.floor((i - 1) / 3) * 162
		local p = Ui.new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(188, 150), BackgroundColor3 = Color3.new(1, 1, 1), Parent = c.face }, {
			Ui.corner(8),
			Ui.stroke(2.5, hex("#c9b48a")),
			Ui.gradient("#fffdf4", if i % 2 == 0 then "#dff0dc" else "#f6e9c8"),
		})
		words(p, s.time, 8, 8, 172, 26, 22, hex("#a32a32"), true)
		words(p, s.items[1], 8, 38, 172, 24, 18, INK, true)
		words(p, s.items[2], 8, 62, 172, 24, 18, INK, true)
		local tag = Ui.new("Frame", { Position = UDim2.fromOffset(10, 98), Size = UDim2.fromOffset(168, 40), BackgroundColor3 = hex(NAVY), Parent = p }, { Ui.corner(8) })
		words(tag, `♪ {Case.SONGS[s.song]}`, 4, 0, 160, 40, 17, hex("#ffe2a0"), true)
	end
	Kit.buttons(c.face, H - 62, { { text = "Close", kind = "grey", go = c.close } })
end

function Popup.jukeCard(ctx: any, remote: RemoteEvent?, preset: { number }?)
	local W, H = 640, 478
	local c = newCard(ctx, remote, W, H, "The Jukebox", "Pick his three songs, first to last.", done)
	local picked: { number } = preset or {}
	local buttons: { any } = {}
	local function draw()
		for k, b in buttons do
			local at = table.find(picked, k)
			b.badge.Visible = at ~= nil
			b.number.Text = if at then tostring(at) else ""
			rim(b.face, if at then hex("#ff9d2e") else hex("#8a6a4a"), if at then 5 else 3)
		end
	end
	for k, name in Case.SONGS do
		local x, y = 30 + ((k - 1) % 2) * 296, 90 + math.floor((k - 1) / 2) * 58
		local b = sheet(c.face, x, y, 284, 50, "#fffdf4", "#f3dfb4", function()
			local at = table.find(picked, k)
			if at then
				table.remove(picked, at)
			elseif #picked < 3 then
				table.insert(picked, k)
			else
				Manor._say(c, "That's three. Tap one to take it back.")
			end
			draw()
		end)
		shape(b, 0, 23, 284, 4, "#d9576b")
		-- (A button either end, as on the machine; the left one lights with its number.)
		for _, e in { 6, 250 } do
			shape(b, e, 11, 28, 28, "#e2c48a", 14)
		end
		local label = Ui.new("Frame", { Position = UDim2.fromOffset(38, 8), Size = UDim2.fromOffset(208, 34), BackgroundColor3 = hex(PAPER), ZIndex = above(b), Parent = b }, { Ui.corner(6) })
		words(label, name, 2, 0, 204, 34, 19, INK, true)
		local badge = Ui.new("Frame", { Position = UDim2.fromOffset(6, 11), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = hex("#ff9d2e"), ZIndex = above(b), Parent = b }, { Ui.round() })
		local number = Ui.text({ Text = "", TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = badge })
		buttons[k] = { face = b, badge = badge, number = number }
	end
	c.on(function(action: string, _a: any, result: string)
		if action ~= "songs" then
			return
		end
		if result == "right" then
			Manor._say(c, "The cook looks up from the grill...", GREEN)
			play("unlock")
			task.delay(1.4, c.close)
		else
			Manor._say(c, "Nobody turns round. Not those, or not in that order.", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Play",
			kind = "green",
			go = function()
				if #picked < 3 then
					Manor._say(c, "Pick three songs first.", RED)
				elseif remote then
					remote:FireServer("songs", table.concat(picked, "-"))
				end
			end,
		},
	})
	draw()
end

-- ---- Things to put in order ------------------------------------------------------------------------

-- Pictures to swap about by tapping two of them: `make(parent, id)` draws one. Returns their order now.
local function swapper(c: any, order: { number }, place: (i: number) -> (number, number, number, number), top: string, bottom: string, make: (parent: Instance, id: number) -> ()): () -> string
	local faces: { TextButton } = {}
	local held: number? = nil
	local function draw(i: number)
		local b = faces[i]
		for _, x in b:GetChildren() do
			if x:IsA("GuiObject") then
				x:Destroy()
			end
		end
		make(b, order[i])
		rim(b, hex(if held == i then "#ff9d2e" else "#8a6a4a"), if held == i then 5 else 3)
	end
	for i in order do
		local x, y, w, h = place(i)
		faces[i] = sheet(c.face, x, y, w, h, top, bottom, function()
			local from = held
			if not from then
				held = i
				draw(i)
				return
			end
			held = nil
			order[from], order[i] = order[i], order[from]
			draw(from)
			draw(i)
		end)
	end
	for i in order do
		draw(i)
	end
	return function(): string
		local out = {}
		for i, id in order do
			out[i] = tostring(id)
		end
		return table.concat(out)
	end
end

-- A little picture the sepia way: a clipped box to draw a street in.
local function picture(parent: Instance, x: number, y: number, w: number, h: number, top: string, bottom: string): Frame
	return Ui.new("Frame", { Name = "CardArt", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = above(parent), Parent = parent }, { Ui.gradient(top, bottom) }) :: Frame
end
-- The ice truck from the side, its middle at x, its wheels on y; `trim` is its glass and stripe.
local function drawTruck(p: Instance, x: number, y: number, k: number, c: string, trim: string)
	shape(p, x - 27 * k, y - 30 * k, 36 * k, 26 * k, c, 3 * k)
	shape(p, x - 27 * k, y - 20 * k, 36 * k, 4 * k, trim)
	shape(p, x + 8 * k, y - 22 * k, 13 * k, 18 * k, c, 4 * k)
	shape(p, x + 11 * k, y - 19 * k, 8 * k, 7 * k, trim, 2 * k)
	shape(p, x + 14 * k, y - 13 * k, 15 * k, 9 * k, c, 4 * k)
	shape(p, x + 26 * k, y - 11 * k, 3 * k, 3 * k, trim, 2 * k)
	for _, e in { -16, 18 } do
		shape(p, x + (e - 6) * k, y - 10 * k, 12 * k, 12 * k, "#14110f", 6 * k)
		shape(p, x + (e - 2.5) * k, y - 6.5 * k, 5 * k, 5 * k, trim, 3 * k)
	end
end
-- Someone standing, their feet on y: a man in a hat, a woman in a full skirt, or a child.
local function person(p: Instance, x: number, y: number, k: number, c: string, kind: string?, skin: string?)
	local flesh = skin or c
	if kind == "skirt" then
		for _, e in { -3.5, 1 } do
			shape(p, x + e * k, y - 7 * k, 2.5 * k, 7 * k, flesh, 1)
		end
		shape(p, x - 7 * k, y - 15 * k, 14 * k, 9 * k, c, 3 * k)
		shape(p, x - 4 * k, y - 23 * k, 8 * k, 11 * k, c, 3 * k)
	else
		for _, e in { -4.5, 0.5 } do
			shape(p, x + e * k, y - 11 * k, 4 * k, 11 * k, c, 1)
		end
		shape(p, x - 5.5 * k, y - 23 * k, 11 * k, 14 * k, c, 3 * k)
	end
	shape(p, x - 3.5 * k, y - 31 * k, 7 * k, 8 * k, flesh, 3.5 * k)
	if kind == "hat" then
		shape(p, x - 6.5 * k, y - 30 * k, 13 * k, 2.5 * k, c, 1)
		shape(p, x - 4 * k, y - 34 * k, 8 * k, 5 * k, c, 2 * k)
	elseif kind == "skirt" then
		shape(p, x - 4.5 * k, y - 32.5 * k, 9 * k, 5 * k, c, 3 * k)
	end
end

function Popup.reelCard(ctx: any, remote: RemoteEvent?, userId: number, right: boolean?)
	local W, H = 700, 380
	local c = newCard(ctx, remote, W, H, "The Cut Newsreel", "Tap two frames to swap them. Make the parade run smoothly.", done)
	-- The strip itself, sprocket holes along both edges.
	local strip = Ui.new("Frame", { Position = UDim2.fromOffset(16, 96), Size = UDim2.fromOffset(W - 32, 176), BackgroundColor3 = hex("#241d1a"), Parent = c.face }, { Ui.corner(8) })
	for k = 0, 21 do
		for _, y in { 8, 156 } do
			shape(strip, 12 + k * 30, y, 14, 12, "#efe3c4", 3)
		end
	end
	local order = if right then { 1, 2, 3, 4, 5, 6 } else Case.reel(userId)
	local text = swapper(c, order, function(i: number)
		return 26 + (i - 1) * 109, 126, 103, 116
	end, "#f3e6c8", "#d8c496", function(b: Instance, id: number)
		local f = Case.frame(id)
		local p = picture(b, 3, 5, 97, 106, "#e9d9b0", "#cdb68a")
		-- (The shops behind, the road, the float with its flags, the balloon let go, and the truck.)
		for k, h in { 34, 46, 28, 40 } do
			shape(p, (k - 1) * 26 - 3, 72 - h, 24, h, "#a8906a")
			for r = 0, 1 do
				shape(p, (k - 1) * 26 + 3, 78 - h + r * 13, 6, 7, "#e9d9b0", 1)
			end
		end
		shape(p, 0, 72, 97, 34, "#8f7a5a")
		if f.truck then
			drawTruck(p, f.truck * 97, 82, 0.72, "#40342a", "#e9d9b0")
		end
		local x = f.float * 97
		shape(p, x - 17, 84, 34, 11, "#5a4632", 4)
		shape(p, x - 11, 77, 22, 8, "#f6ecd2", 3)
		person(p, x, 78, 0.62, "#5a4632", "skirt", "#8a6a4a")
		for _, e in { -11, 9 } do
			shape(p, x + e, 92, 7, 7, "#241d1a", 4)
		end
		local by = 66 - f.balloon * 60
		shape(p, 72, by + 11, 1, 12, "#5a4632")
		shape(p, 67, by, 11, 13, "#6b3a2c", 6)
	end)
	c.on(function(action: string, _a: any, result: string)
		if action ~= "reel" then
			return
		end
		if result == "right" then
			Manor._say(c, "It runs! And look behind the float...", GREEN)
			play("unlock")
			task.delay(1.6, c.close)
		else
			Manor._say(c, "It jumps. Watch the float and the balloon.", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Run the film",
			kind = "green",
			go = function()
				if remote then
					remote:FireServer("reel", text())
				end
			end,
		},
	})
end

-- One of the Herald's photographs, w by h: the light in it is as good as a clock.
local function photo(parent: Instance, x: number, y: number, w: number, h: number, id: number)
	local s = Case.PHOTOS[id]
	local function grey(v: number): string
		local g = math.clamp(math.floor(v + 0.5), 0, 255)
		return "#" .. Color3.fromRGB(g, g, math.floor(g * 0.96)):ToHex()
	end
	local g = 58 + 160 * s.sun -- how light the sky is
	local p = picture(parent, x, y, w, h, grey(g), grey(g + 26))
	local ground = h - 34
	-- The sun sinking on the left, or the moon climbing on the right.
	if s.moon then
		local my = ground - 24 - s.moon * (ground - 30)
		shape(p, w - 34, my, 18, 18, "#f6f3ea", 9)
		shape(p, w - 30, my + 5, 4, 4, "#d8d4c6", 2)
		shape(p, w - 25, my + 10, 3, 3, "#d8d4c6", 2)
		for k, e in { { 0.12, 0.2 }, { 0.3, 0.1 }, { 0.62, 0.24 }, { 0.46, 0.34 } } do
			if k <= 1 + s.moon * 5 then
				shape(p, e[1] * w, e[2] * h, 2, 2, "#e8e4d8")
			end
		end
	else
		local sy = 6 + (1 - s.sun) * (ground - 30)
		shape(p, 8, sy - 4, 28, 28, "#ffffff", 14).BackgroundTransparency = 0.65
		shape(p, 12, sy, 20, 20, "#ffffff", 10)
	end
	-- The far side of the street, its windows lit after dark.
	local wall, pane = grey(g * 0.7), if s.sun < 0.3 then "#e8dfc4" else grey(g * 0.5)
	for k, b in { { 0, 30, 24 }, { 25, 40, 26 }, { 52, 28, 30 }, { w - 78, 32, 28 }, { w - 49, 44, 24 }, { w - 24, 26, 24 } } do
		shape(p, b[1], ground - b[2], b[3], b[2] + 1, wall)
		for r = 0, 1 do
			for q = 0, 1 do
				if (k + r * 2 + q) % 3 > 0 then
					shape(p, b[1] + 5 + q * 10, ground - b[2] + 6 + r * 11, 5, 6, pane)
				end
			end
		end
	end
	shape(p, 0, ground, w, 7, grey(g * 0.5 + 60))
	shape(p, 0, ground + 7, w, 27, grey(g * 0.45 + 38))
	-- What it's of, throwing its shadow away from the sun.
	local cx, y0 = w / 2, h - 12
	local function shade(from: number, wide: number)
		if s.shadow > 0 then
			shape(p, from, y0 - 2, wide + s.shadow * 40, 5, "#1a1816", 2).BackgroundTransparency = 0.5
		end
	end
	local dark, light = "#1f1d1b", "#f1ece0"
	if id == 1 then
		-- (The Tomorrow: long, low, a bubble top and a fin; Dottie at its nose with a cloth.)
		shade(cx - 40, 74)
		shape(p, cx - 14, y0 - 27, 32, 18, "#8f9696", 9)
		shape(p, cx - 10, y0 - 24, 12, 8, light, 4)
		shape(p, cx - 38, y0 - 24, 14, 14, "#4a4a48", 4, 24)
		shape(p, cx - 38, y0 - 16, 80, 13, "#4a4a48", 6)
		shape(p, cx - 34, y0 - 11, 72, 2, light)
		for _, e in { -22, 24 } do
			shape(p, cx + e - 7, y0 - 11, 14, 14, "#0f0e0d", 7)
			shape(p, cx + e - 3, y0 - 7, 6, 6, light, 3)
		end
		person(p, cx + 54, y0 + 3, 1.15, dark, "skirt", light)
		shape(p, cx + 41, y0 - 20, 11, 3, light, 1, -14)
	elseif id == 2 then
		-- (The stage with its bunting, the children before it.)
		shade(cx - 42, 84)
		shape(p, cx - 40, y0 - 26, 80, 23, light, 2)
		for k = 0, 7 do
			shape(p, cx - 38 + k * 10, y0 - 25, 6, 6, if k % 2 == 0 then "#55524d" else "#a29d92", 3)
		end
		for _, e in { -40, 37 } do
			shape(p, cx + e, y0 - 50, 3, 34, dark)
		end
		shape(p, cx - 40, y0 - 54, 80, 9, dark, 2)
		for k = 0, 3 do
			person(p, cx - 27 + k * 18, y0 + 7, 0.8, dark, if k % 2 == 0 then "skirt" else nil, "#cfc8b8")
		end
	elseif id == 3 then
		-- (The picture house's canopy over the queue.)
		shade(cx - 44, 80)
		shape(p, cx - 42, y0 - 62, 76, 60, "#4c4945", 2)
		shape(p, cx - 48, y0 - 54, 88, 15, light, 2)
		for k = 0, 9 do
			shape(p, cx - 45 + k * 8.6, y0 - 39, 4, 4, "#ffffff", 2)
		end
		for k = 0, 2 do
			shape(p, cx - 40 + k * 28, y0 - 51, 22, 8, "#6b675f", 1)
		end
		shape(p, cx - 18, y0 - 32, 28, 30, "#8f897e", 1)
		for k = 0, 4 do
			person(p, cx - 40 + k * 18, y0 + 5, 0.95, dark, if k % 2 == 0 then "hat" else "skirt", "#d8d2c2")
		end
	elseif id == 4 then
		for _, e in { -46, 22 } do
			shape(p, cx + e - 22, y0 - 74, 44, 44, "#ffffff", 22).BackgroundTransparency = 0.85
			shape(p, cx + e - 13, y0 - 65, 26, 26, "#ffffff", 13).BackgroundTransparency = 0.6
			shape(p, cx + e - 1.5, y0 - 46, 3, 46, dark)
			shape(p, cx + e - 5, y0 - 5, 10, 6, dark, 2)
			shape(p, cx + e - 6, y0 - 58, 12, 12, "#ffffff", 6)
			shape(p, cx + e - 5, y0 - 61, 10, 4, dark, 1)
			shape(p, cx + e - 20, y0 + 1, 40, 5, "#ffffff", 3).BackgroundTransparency = 0.75
		end
		person(p, cx - 18, y0 + 4, 0.95, dark, "hat", "#cfc8b8")
		person(p, cx - 3, y0 + 4, 0.9, dark, "skirt", "#cfc8b8")
	elseif id == 5 then
		cx -= 10
		-- (Quill Motor Works, its big door up, the truck backed to it.)
		shape(p, cx - 46, y0 - 62, 86, 60, "#57534d", 2)
		shape(p, cx - 40, y0 - 57, 74, 11, light, 2)
		words(p, "QUILL", cx - 40, y0 - 57, 74, 11, 10, hex(dark), true)
		shape(p, cx - 36, y0 - 40, 50, 38, "#d9d0b6", 1)
		drawTruck(p, cx + 2, y0 + 5, 1.15, "#151311", "#c9c2b2")
	else
		-- (The phone booth, lit, a big man in a hat inside with his back to us.)
		shape(p, cx - 40, y0 - 70, 80, 76, "#ffffff", 30).BackgroundTransparency = 0.88
		shape(p, cx - 18, y0 - 66, 36, 70, "#2a2724", 3)
		shape(p, cx - 14, y0 - 64, 28, 8, light, 1)
		words(p, "PHONE", cx - 14, y0 - 64, 28, 8, 7, hex(dark), true)
		shape(p, cx - 14, y0 - 53, 28, 54, "#e8dfc4", 1)
		person(p, cx, y0 + 1, 1.35, "#151311", "hat", "#8f897e")
		shape(p, cx - 1, y0 - 53, 2, 54, "#2a2724")
		shape(p, cx - 14, y0 - 24, 28, 2, "#2a2724")
	end
	-- A clock on a wall in some.
	if s.clock then
		local H0, M0 = string.match(s.clock, "(%d+):(%d+)")
		local hh, mm = tonumber(H0) :: number, tonumber(M0) :: number
		local dial = shape(p, if s.moon then 8 else w - 42, 6, 34, 34, "#f6f3ea", 17)
		Ui.stroke(3, hex("#1d1b19")).Parent = dial
		for i, q in { { (hh + mm / 60) * 30, 9, 4 }, { mm * 6, 14, 2.5 } } do
			local hand = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(q[3], q[2] * 2), BackgroundTransparency = 1, Rotation = q[1], ZIndex = i, Parent = dial })
			Ui.new("Frame", { Size = UDim2.new(1, 0, 0.5, 1), BackgroundColor3 = hex("#1d1b19"), BorderSizePixel = 0, Parent = hand })
		end
	end
end

local prints: { [number]: boolean } = {} -- the ones developed so far (kept if the card's put away)

function Popup.printsCard(ctx: any, remote: RemoteEvent?, userId: number, preset: string?)
	local W, H = 640, 490
	local order = Case.prints(userId)
	local n = 0
	for _, id in order do
		if prints[id] or preset == "order" then
			n += 1
		end
	end
	if n < #order then
		-- One at a time in the tray: it comes up out of the white, and goes black if it's left.
		local c = newCard(ctx, remote, W, H, "In the Darkroom", "Lift each photo out while the bar is green.", done)
		local tray = Ui.new("Frame", { Position = UDim2.fromOffset(W / 2 - 170, 92), Size = UDim2.fromOffset(340, 216), BackgroundColor3 = Color3.new(1, 1, 1), Parent = c.face }, { Ui.corner(16), Ui.stroke(4, hex("#8a2a22")), Ui.gradient("#d8483c", "#9c2b24") })
		local bath = Ui.new("Frame", { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(308, 184), BackgroundColor3 = Color3.new(1, 1, 1), Parent = tray }, { Ui.corner(10), Ui.gradient("#7c3a38", "#5a2624") })
		local page = Ui.new("Frame", { Position = UDim2.fromOffset(64, 14), Size = UDim2.fromOffset(180, 156), BackgroundColor3 = hex("#f3efe4"), Parent = bath }, { Ui.corner(4) })
		local over: Frame? = nil
		-- The bar: the green stretch is when it's ready.
		local BW = 420
		local bar = Ui.new("Frame", { Position = UDim2.fromOffset((W - BW) / 2, 326), Size = UDim2.fromOffset(BW, 26), BackgroundColor3 = hex("#3a2a26"), Parent = c.face }, { Ui.round() })
		local full = Case.SPOILT + 1
		shape(bar, BW * Case.DEVELOP / full, 3, BW * (Case.SPOILT - Case.DEVELOP) / full, 20, "#5fd068", 8)
		local mark = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(10, 38), BackgroundColor3 = hex("#fff6df"), Parent = bar }, { Ui.corner(5), Ui.stroke(2.5, hex("#3a2a26")) })
		local from = 0
		local function fresh(): number?
			n = 0
			local id: number? = nil
			for _, k in order do
				if prints[k] then
					n += 1
				elseif not id then
					id = k
				end
			end
			if not id then
				-- (All six: up on the wall with them.)
				task.delay(0.5, function()
					c.close()
					local again = Popup.open()
					if again then
						Popup.printsCard(again, remote, userId)
					end
				end)
				return nil
			end
			for _, x in page:GetChildren() do
				if x:IsA("GuiObject") then
					x:Destroy()
				end
			end
			photo(page, 8, 8, 164, 140, id)
			over = shape(page, 0, 0, 180, 156, "#f3efe4", 4)
			from = os.clock()
			Manor._say(c, `Photo {n + 1} of {#order}`)
			return id
		end
		local id = fresh()
		local function step(seconds: number)
			mark.Position = UDim2.new(math.min(1, seconds / full), 0, 0.5, 0)
			local o = over
			if o then
				if seconds <= Case.SPOILT then
					o.BackgroundColor3 = hex("#f3efe4")
					o.BackgroundTransparency = math.clamp(seconds / Case.DEVELOP, 0, 1) ^ 1.6
				else
					o.BackgroundColor3 = hex("#171312")
					o.BackgroundTransparency = math.clamp(1 - (seconds - Case.SPOILT) / 0.8, 0.05, 1)
				end
			end
		end
		if preset then
			step(3.4)
		else
			local conn: RBXScriptConnection? = nil
			conn = RunService.Heartbeat:Connect(function()
				if c.closed() then
					if conn then
						conn:Disconnect()
					end
					return
				end
				local t = os.clock() - from
				step(t)
				if t > Case.SPOILT + 1.4 and id then
					id = fresh()
					Manor._say(c, "Too long, it went black. Here's another print.", RED)
				end
			end)
		end
		Kit.buttons(c.face, H - 62, {
			{ text = "Close", kind = "grey", go = c.close },
			{
				text = "Lift it out",
				kind = "green",
				go = function()
					local now = Case.developed(os.clock() - from)
					if not id then
						return
					elseif now == "ready" then
						prints[id] = true
						play("sparkle")
						id = fresh()
					elseif now == "early" then
						Manor._say(c, "Not yet. Wait for the green.", RED)
						play("error")
					end
				end,
			},
		})
		return
	end
	local c = newCard(ctx, remote, W, H, "The Herald's Photos", "Earliest first: read the clocks, the shadows and the sky.", done)
	local text = swapper(c, order, function(i: number)
		return 32 + ((i - 1) % 3) * 196, 86 + math.floor((i - 1) / 3) * 152, 184, 146
	end, "#fffdf4", "#ece4d0", function(b: Instance, id: number)
		photo(b, 8, 8, 168, 130, id)
	end)
	Manor._say(c, "Tap two photos to swap them.")
	for i = 1, #order do
		-- (Which place each is in, on its corner.)
		local badge = Ui.new("Frame", { Position = UDim2.fromOffset(24 + ((i - 1) % 3) * 196, 78 + math.floor((i - 1) / 3) * 152), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = hex("#ff9d2e"), ZIndex = above(c.face), Parent = c.face }, { Ui.round(), Ui.stroke(2.5, INK) })
		Ui.text({ Text = tostring(i), TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = badge })
	end
	c.on(function(action: string, _a: any, result: string)
		if action ~= "prints" then
			return
		end
		if result == "right" then
			Manor._say(c, "That's the whole evening, start to finish!", GREEN)
			play("unlock")
			task.delay(1.4, c.close)
		else
			Manor._say(c, "Something's out of order. Long shadows come later.", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "That's the order",
			kind = "green",
			go = function()
				if remote then
					remote:FireServer("prints", text())
				end
			end,
		},
	})
end

-- ---- The switchboard --------------------------------------------------------------------------------

local ASKS = { "Get me the %s, please!", "%s, and hurry!", "Operator? The %s.", "Put me through to the %s." }

function Popup.boardCard(ctx: any, remote: RemoteEvent?, preset: number?)
	local W, H = 640, 480
	local c = newCard(ctx, remote, W, H, "Number, Please", nil, done)
	local panel = Ui.new("Frame", { Position = UDim2.fromOffset(24, 62), Size = UDim2.fromOffset(W - 48, 84), BackgroundColor3 = Color3.new(1, 1, 1), Parent = c.face }, { Ui.corner(14), Ui.gradient("#f8edd2", "#efdfba") })
	local ask = words(panel, "Three wrong or lost calls and you start again.", 16, 3, W - 80, 48, 25, INK, true)
	local rail = Ui.new("Frame", { Position = UDim2.fromOffset(16, 56), Size = UDim2.fromOffset(W - 80, 12), BackgroundColor3 = hex("#d8c49a"), Parent = panel }, { Ui.round() })
	local wait = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("#3fae5a"), Parent = rail }, { Ui.round() })
	local lost: { Frame } = {}
	for k = 1, Case.LIVES do
		lost[k] = Ui.new("Frame", { Position = UDim2.fromOffset(W - 30 - k * 30, 22), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = hex("#ffe07a"), Parent = c.face }, { Ui.round(), Ui.stroke(2.5, INK) }) :: Frame
	end
	local state = { seed = 0, want = {} :: { number }, k = 0, at = 0, got = {} :: { string }, missed = 0, live = false }
	local function count()
		for k, f in lost do
			f.BackgroundColor3 = hex(if k <= state.missed then "#4a3a34" else "#ffe07a")
		end
	end
	local jacks: { TextButton } = {}
	local begin: () -> ()
	local function ring()
		state.k += 1
		state.at = os.clock()
		state.live = true
		local name = Case.LINES[state.want[state.k]]
		if state.k == Case.CALLS then
			ask.Text = `A low voice: "The {name}. Now."`
		else
			ask.Text = string.format(ASKS[(state.k + state.seed) % #ASKS + 1], name)
		end
		Manor._say(c, `Call {state.k} of {Case.CALLS}`)
	end
	local function answer(line: number)
		if not state.live then
			return
		end
		state.live = false
		local right = line == state.want[state.k]
		table.insert(state.got, tostring(line))
		if right then
			play("click")
		else
			state.missed += 1
			play("error")
			count()
		end
		if jacks[line] then
			local b = jacks[line]
			rim(b, if right then hex("#3fae5a") else RED, 6)
			task.delay(0.4, function()
				rim(b, hex("#8a6a4a"), 3)
			end)
		end
		if state.missed >= Case.LIVES or state.k >= Case.CALLS then
			if not right and state.k >= Case.CALLS then
				state.missed = Case.LIVES
			end
			if state.missed >= Case.LIVES then
				ask.Text = if state.k >= Case.CALLS then "That was his call, and it's gone. Try again." else "Too many crossed wires. Try again."
				begin()
			elseif remote then
				ask.Text = "You leave your key open and listen..."
				remote:FireServer("board", table.concat(state.got))
			end
			return
		end
		task.delay(Case.RUNG, function()
			if not c.closed() then
				ring()
			end
		end)
	end
	for k, name in Case.LINES do
		local x, y = 24 + ((k - 1) % 4) * 150, 160 + math.floor((k - 1) / 4) * 106
		local b = sheet(c.face, x, y, 142, 96, "#4a3a2e", "#2f241d", function()
			answer(k)
		end)
		-- (A brass jack over the line's name.)
		local jack = shape(b, 53, 13, 36, 36, "#d9b45a", 18)
		shape(jack, 9, 9, 18, 18, "#1f1a17", 9)
		Ui.text({ Text = name, TextSize = 24, Position = UDim2.fromOffset(4, 56), Size = UDim2.fromOffset(134, 34), Parent = b })
		jacks[k] = b
	end
	local row = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = above(c.face), Parent = c.face }) :: Frame
	begin = function()
		for _, x in row:GetChildren() do
			x:Destroy()
		end
		state.live = false
		Kit.buttons(row, H - 62, {
			{ text = "Close", kind = "grey", go = c.close },
			{
				text = "Start",
				kind = "green",
				go = function()
					if remote then
						remote:FireServer("sit")
					end
				end,
			},
		})
	end
	begin()
	local function sit(seed: number)
		for _, x in row:GetChildren() do
			x:Destroy()
		end
		Kit.buttons(row, H - 62, { { text = "Close", kind = "grey", go = c.close } })
		state.seed, state.want, state.k, state.got, state.missed = seed, Case.board(seed), 0, {}, 0
		count()
		ring()
	end
	c.on(function(action: string, _a: any, result: string, extra: any)
		if action == "sit" and result == "ok" and type(extra) == "number" then
			sit(extra)
		elseif action == "board" then
			if result == "right" then
				Manor._say(c, "Got him!", GREEN)
				play("unlock")
				task.delay(1, c.close)
			else
				ask.Text = "The line went dead. Try again."
				begin()
			end
		end
	end)
	if preset then
		sit(preset)
		state.missed = 1
		count()
		wait.Size = UDim2.fromScale(0.6, 1)
		return
	end
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		if c.closed() then
			if conn then
				conn:Disconnect()
			end
			return
		end
		if state.live then
			local left = 1 - (os.clock() - state.at) / Case.patience(state.k)
			wait.Size = UDim2.fromScale(math.clamp(left, 0, 1), 1)
			wait.BackgroundColor3 = hex(if left > 0.35 then "#3fae5a" else "#e0572e")
			if left <= 0 then
				answer(0)
			end
		end
	end)
end

-- ---- VLRA's tape machine ----------------------------------------------------------------------------

local PIECE, PITCH = 150, 172 -- a word's length of tape, and from one to the next

-- His words go by under the blade; `preset` (previews): how many are cut, and where the tape is.
function Popup.tapeCard(ctx: any, remote: RemoteEvent?, preset: { number }?)
	local W, H = 660, 420
	local c = newCard(ctx, remote, W, H, "Lou's Tape Machine", "Cut four pieces to tell his driver what to do, and when.", done)
	local IN = W - 48
	local deck = Ui.new("Frame", { Name = "CardArt", Position = UDim2.fromOffset(24, 96), Size = UDim2.fromOffset(IN, 124), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, Parent = c.face }, { Ui.corner(14), Ui.gradient("#3a4248", "#262c30") }) :: Frame
	shape(deck, 0, 34, IN, 60, "#5a3a26")
	shape(deck, 0, 34, IN, 3, "#7a5236")
	shape(deck, 0, 91, IN, 3, "#432a1a")
	local n = #Case.TAPE
	local LOOP = n + 1.5 -- (a stretch of nothing before it comes round again)
	local pieces: { Frame } = {}
	for k, text in Case.TAPE do
		local p = shape(deck, 0, 42, PIECE, 44, "#fbf4e0", 6)
		Ui.text({ Text = text, TextSize = 20, TextColor3 = INK, Stroke = 0, Size = UDim2.fromScale(1, 1), Parent = p })
		pieces[k] = p
	end
	-- (The blade, over the middle.)
	shape(deck, IN / 2 - 2, 14, 4, 96, "#ff5a4a", 2)
	shape(deck, IN / 2 - 11, 6, 22, 16, "#ff5a4a", 5)
	local slots: { Frame } = {}
	for i = 1, #Case.CUT do
		slots[i] = shape(c.face, 24 + (i - 1) * 155, 236, 147, 54, "#d8c49a", 10)
	end
	local kept: { number } = {}
	local at = 0
	local waiting = false
	local function place()
		for k, p in pieces do
			local d = (k - at + LOOP / 2) % LOOP - LOOP / 2
			p.Position = UDim2.fromOffset(IN / 2 + d * PITCH - PIECE / 2, 42)
		end
	end
	local function fill()
		for i, s in slots do
			s:ClearAllChildren()
			Ui.corner(10).Parent = s
			local k = kept[i]
			s.BackgroundColor3 = hex(if k then "#ffe7a3" else "#d8c49a")
			if k then
				Ui.text({ Text = Case.TAPE[k], TextSize = 22, TextColor3 = INK, Stroke = 0, Size = UDim2.fromScale(1, 1), Parent = s })
			end
		end
	end
	local function under(): number?
		for k = 1, n do
			local d = (k - at + LOOP / 2) % LOOP - LOOP / 2
			if math.abs(d) * PITCH <= PIECE / 2 then
				return k
			end
		end
		return nil
	end
	local function cut()
		if waiting then
			return
		end
		local k = under()
		if not k then
			Manor._say(c, "Nothing but hiss there. Try again.", RED)
			play("error")
			return
		end
		table.insert(kept, k)
		play("click")
		fill()
		if #kept < #Case.CUT then
			Manor._say(c, `{#Case.CUT - #kept} to go. The tape's getting faster.`)
			return
		end
		waiting = true
		if remote then
			remote:FireServer("air", table.concat(kept, "-"))
		end
	end
	local function again()
		if #kept > 0 and not waiting then
			table.clear(kept)
			fill()
			Manor._say(c, "Fresh copy on the machine.")
		end
	end
	c.on(function(action: string, _a: any, result: string)
		if action ~= "air" then
			return
		end
		if result == "right" then
			Manor._say(c, "You're on the air!", GREEN)
			play("unlock")
			task.delay(1.4, c.close)
		else
			waiting = false
			again()
			Manor._say(c, "No driver would make sense of that. Try again.", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{ text = "Start over", kind = "grey", go = again },
		{ text = "Cut!", kind = "green", go = cut },
	})
	if preset then
		at = preset[2]
		for i = 1, preset[1] do
			kept[i] = Case.CUT[i]
		end
		place()
		fill()
		return
	end
	place()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if c.closed() then
			if conn then
				conn:Disconnect()
			end
			return
		end
		if not waiting then
			at = (at + dt * Case.tapeSpeed(#kept)) % LOOP
			place()
		end
	end)
end

-- ---- The safe ---------------------------------------------------------------------------------------

-- Hold a button to turn the dial; the lock ticks louder the nearer it is to the number it wants.
-- `preset` (previews): numbers found so far, and where the dial is.
function Popup.safeCard(ctx: any, remote: RemoteEvent?, userId: number, preset: { number }?)
	local W, H = 620, 470
	local c = newCard(ctx, remote, W, H, "Steele's Safe", "Turn the dial. Stop where it ticks loudest.", done)
	local want = Case.combo(userId)
	local got: { number } = {}
	local at, turn, waiting = 0, 0, false
	local R = 118
	local cx, cy = W / 2, 96 + R
	local art = Ui.new("Frame", { Name = "CardArt", BackgroundTransparency = 1, Position = UDim2.fromOffset(cx - R, cy - R), Size = UDim2.fromOffset(R * 2, R * 2), ZIndex = above(c.face), Parent = c.face }) :: Frame
	shape(art, 0, 0, R * 2, R * 2, "#c9d0d4", R)
	shape(art, 7, 7, R * 2 - 14, R * 2 - 14, "#23272b", R)
	local dial = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = above(art), Parent = art }) :: Frame
	for i = 0, Case.DIAL - 1 do
		local an = i / Case.DIAL * math.pi * 2
		local big = i % 5 == 0
		local long = if big then 18 else 10
		local r = R - 13 - long / 2
		shape(dial, R + math.sin(an) * r - 1.5, R - math.cos(an) * r - long / 2, 3, long, if big then "#ffffff" else "#9aa3a9", 1, math.deg(an))
		if big then
			local q = R - 47
			Ui.text({ Text = tostring(i), TextSize = 22, Stroke = 0, Rotation = math.deg(an), Position = UDim2.fromOffset(R + math.sin(an) * q - 20, R - math.cos(an) * q - 14), Size = UDim2.fromOffset(40, 28), ZIndex = above(dial), Parent = dial })
		end
	end
	shape(dial, R - 36, R - 36, 72, 72, "#c9d0d4", 36)
	shape(dial, R - 28, R - 28, 56, 56, "#8f999f", 28)
	shape(dial, R - 4, R - 32, 8, 30, "#3a4248", 4)
	-- (The mark it's read at.)
	shape(art, R - 6, -8, 12, 26, "#ff5a4a", 5)
	-- How loud it's ticking, up the side; the numbers found, down the other.
	local ear = shape(c.face, 46, 108, 30, 212, "#d8c49a", 15)
	local loud = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.1), BackgroundColor3 = hex("#3fae5a"), BorderSizePixel = 0, Parent = ear }, { Ui.corner(15) }) :: Frame
	local slots: { Frame } = {}
	for i = 1, 3 do
		slots[i] = shape(c.face, W - 118, 108 + (i - 1) * 74, 72, 64, "#d8c49a", 12)
	end
	local function number(): number
		return math.floor(at + 0.5) % Case.DIAL
	end
	local function draw()
		dial.Rotation = -at / Case.DIAL * 360
		local w = want[#got + 1]
		local k = if w then Case.tick(number(), w) else 0
		loud.Size = UDim2.fromScale(1, 0.15 + 0.85 * k)
		loud.BackgroundColor3 = hex(if k >= 1 then "#ff9d2e" elseif k > 0.45 then "#f0c63a" else "#3fae5a")
	end
	local function fill()
		for i, s in slots do
			s:ClearAllChildren()
			Ui.corner(12).Parent = s
			s.BackgroundColor3 = hex(if got[i] then "#ffe7a3" else "#d8c49a")
			if got[i] then
				Ui.text({ Text = tostring(got[i]), TextSize = 32, TextColor3 = INK, Stroke = 0, Size = UDim2.fromScale(1, 1), Parent = s })
			end
		end
	end
	local function stop()
		if waiting or #got >= 3 then
			return
		end
		local n = number()
		if n ~= want[#got + 1] then
			table.clear(got)
			fill()
			draw()
			Manor._say(c, "The bolts slip back. Start again from the first.", RED)
			play("error")
			return
		end
		table.insert(got, n)
		fill()
		draw()
		play("click")
		if #got < 3 then
			Manor._say(c, `Clunk! {3 - #got} more.`, GREEN)
			return
		end
		waiting = true
		if remote then
			remote:FireServer("safe", table.concat(got, "-"))
		end
	end
	c.on(function(action: string, _a: any, result: string)
		if action ~= "safe" then
			return
		end
		if result == "right" then
			Manor._say(c, "It swings open!", GREEN)
			play("unlock")
			task.delay(1.2, c.close)
		else
			waiting = false
			table.clear(got)
			fill()
			draw()
		end
	end)
	-- (Held down, a turn button keeps turning; a tap moves it one.)
	for _, s in { -1, 1 } do
		local b = Ui.new("TextButton", { Text = "", AutoButtonColor = true, Position = UDim2.fromOffset(if s < 0 then 24 else W - 24 - 130, H - 68), Size = UDim2.fromOffset(130, 45), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = above(c.face), Parent = c.face }, { Ui.corner(14), Ui.stroke(3, INK), Ui.gradient("#ffc45a", "#ff9d2e") }) :: TextButton
		Ui.text({ Text = if s < 0 then "Left" else "Right", TextSize = 24, Size = UDim2.fromScale(1, 1), Parent = b })
		b.MouseButton1Down:Connect(function()
			at = (math.floor(at + 0.5) + s) % Case.DIAL
			turn = s
			draw()
			play("click")
		end)
		local function up()
			if turn == s then
				turn = 0
				at = number()
				draw()
			end
		end
		b.MouseButton1Up:Connect(up)
		b.MouseLeave:Connect(up)
	end
	local row = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(160, 0), Size = UDim2.fromOffset(W - 320, H), ZIndex = above(c.face), Parent = c.face })
	Kit.buttons(row, H - 66, { { text = "Close", kind = "grey", go = c.close }, { text = "Stop here", kind = "green", go = stop } })
	if preset then
		for i = 1, preset[1] do
			got[i] = want[i]
		end
		at = preset[2]
		fill()
		draw()
		return
	end
	fill()
	draw()
	local held, last = 0, number()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if c.closed() then
			if conn then
				conn:Disconnect()
			end
			return
		end
		if turn == 0 or waiting then
			held = 0
			last = number()
			return
		end
		held += dt
		if held > 0.28 then
			at = (at + turn * dt * 9) % Case.DIAL
			draw()
			if number() ~= last then
				last = number()
				local w = want[#got + 1]
				-- (The tick itself: every number a small one, the right one a proper clunk.)
				if w and last == w then
					play("click")
				end
			end
		end
	end)
end

-- ---- Waking the engine ----------------------------------------------------------------------------

-- Three gauges, one after another: the needle swings, stop it in the green. preset: how many are
-- done, and where the needle stands.
function Popup.wakeCard(ctx: any, remote: RemoteEvent?, preset: { number }?)
	local W, H = 600, 380
	local c = newCard(ctx, remote, W, H, "The Tomorrow", "Stop each needle in the green.", done)
	local n, t, waiting = 0, 0, false
	local BW, BX, BH = 380, 158, 46
	local rows: { { needle: Frame, lamp: Frame, bar: Frame } } = {}
	for i, w in Case.WAKE do
		local y = 104 + (i - 1) * 64
		words(c.face, w.name, 28, y, 120, BH, 26, INK, true).TextXAlignment = Enum.TextXAlignment.Left
		local bar = shape(c.face, BX, y, BW, BH, "#23272b", 14)
		shape(bar, (w.at - w.half) * BW, 6, w.half * 2 * BW, BH - 12, "#3fae5a", 8)
		local needle = shape(bar, -4, 2, 8, BH - 4, "#ff5a4a", 4)
		local lamp = shape(c.face, BX + BW + 12, y + 10, 26, 26, "#d8c49a", 13)
		rows[i] = { needle = needle, lamp = lamp, bar = bar }
	end
	local function draw()
		for i, r in rows do
			local x = if i <= n then Case.WAKE[i].at elseif i == n + 1 then Case.needle(Case.WAKE[i], t) else 0
			r.needle.Position = UDim2.fromOffset(x * BW - 4, 2)
			r.needle.Visible = i <= n + 1
			r.bar.BackgroundTransparency = if i <= n + 1 then 0 else 0.6
			r.lamp.BackgroundColor3 = hex(if i <= n then "#ffd23f" else "#d8c49a")
		end
	end
	local function stop()
		local w = Case.WAKE[n + 1]
		if waiting or not w then
			return
		end
		if not Case.caught(w, Case.needle(w, t)) then
			n, t = 0, 0
			draw()
			Manor._say(c, "She coughs and dies. Start again from the fuel.", RED)
			play("error")
			return
		end
		n += 1
		t = 0
		draw()
		play("click")
		if n < #Case.WAKE then
			Manor._say(c, if n == 1 then "She's drinking it in." else "There's the spark!", GREEN)
			return
		end
		waiting = true
		Manor._say(c, "She's awake!", GREEN)
		play("unlock")
		if remote then
			remote:FireServer("wake")
		end
		task.delay(1, c.close)
	end
	Kit.buttons(c.face, H - 66, { { text = "Close", kind = "grey", go = c.close }, { text = "Stop", kind = "green", go = stop } })
	if preset then
		n, t = preset[1], preset[2]
		draw()
		return
	end
	draw()
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if c.closed() then
			if conn then
				conn:Disconnect()
			end
			return
		end
		t += dt
		draw()
	end)
end

-- ---- Naming the thief -----------------------------------------------------------------------------

-- A suspect from the shoulders up, in a frame w by h.
local function portrait(parent: Instance, x: number, y: number, w: number, h: number, s: any)
	local p = Ui.new("Frame", { Name = "CardArt", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, ZIndex = above(parent), Parent = parent }, { Ui.corner(10), Ui.gradient("#9fc3cf", "#5f8fa3") }) :: Frame
	local cx = w / 2
	if s.long then
		shape(p, cx - 28, 26, 56, 62, s.hair, 24)
	end
	shape(p, cx - 9, 66, 18, 24, s.skin, 6)
	shape(p, cx - 42, h - 34, 84, 60, s.suit, 22)
	shape(p, cx - 9, h - 38, 18, 20, "#f7f2e6", 6)
	if not s.long then
		shape(p, cx - 4, h - 30, 8, 34, s.tie, 3)
	else
		shape(p, cx - 12, h - 26, 24, 9, s.tie, 4)
	end
	shape(p, cx - 21, 28, 42, 48, s.skin, 20)
	shape(p, cx - 22, 23, 44, if s.long then 17 else 14, s.hair, 8)
	for _, e in { -1, 1 } do
		shape(p, cx + e * 9 - 3, 49, 6, 7, "#2b211c", 3)
		shape(p, cx + e * 9 - 6, 43, 12, 3, s.hair, 1)
	end
	if s.tash then
		shape(p, cx - 10, 62, 20, 5, s.hair, 2)
	else
		shape(p, cx - 7, 65, 14, 4, "#7d2f2a", 2)
	end
	if s.hat then
		shape(p, cx - 32, 24, 64, 7, s.suit, 3)
		shape(p, cx - 21, 6, 42, 22, s.suit, 7)
		shape(p, cx - 21, 20, 42, 5, "#9c2b3a", 0)
	end
end

-- First who, then the three things that prove it. preset: who's picked, and which proofs.
function Popup.stageCard(ctx: any, remote: RemoteEvent?, userId: number, preset: { number }?)
	local W, H = 640, 430
	local c = newCard(ctx, remote, W, H, "Who took the Tomorrow?", "Point to the thief, then to the proof.", done)
	local page: Frame? = nil
	local who = 0
	local picked: { number } = {}
	local waiting = false
	local function fresh(): Frame
		if page then
			page:Destroy()
		end
		local p = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = above(c.face), Parent = c.face }) :: Frame
		page = p
		return p
	end
	local proofs: () -> ()
	local function suspects()
		who = 0
		table.clear(picked)
		Manor._say(c, "", INK)
		local p = fresh()
		local w, gap = 138, 12
		local x0 = (W - w * 4 - gap * 3) / 2
		for i, s in Case.SUSPECTS do
			local b = sheet(p, x0 + (i - 1) * (w + gap), 112, w, 216, "#fffaf0", "#f0e2c4", function()
				who = i
				proofs()
			end)
			portrait(b, 10, 10, w - 20, 112, s)
			words(b, s.name, 4, 126, w - 8, 44, 18, INK, true)
			words(b, s.who, 6, 170, w - 12, 40, 15, INK)
		end
		Kit.buttons(p, H - 66, { { text = "Close", kind = "grey", go = c.close } })
	end
	function proofs()
		local s = Case.SUSPECTS[who]
		local p = fresh()
		local function ask()
			Manor._say(c, `Which {Case.NEEDED} prove it was {s.name}, not just a driver?`, INK)
		end
		ask()
		local w, h, gap = 284, 60, 12
		local x0 = (W - w * 2 - gap) / 2
		for i, id in Case.table(userId) do
			local b: TextButton
			local function mark()
				rim(b, if table.find(picked, id) then hex("#3fae5a") else hex("#8a6a4a"), if table.find(picked, id) then 5 else 3)
			end
			b = sheet(p, x0 + ((i - 1) % 2) * (w + gap), 104 + math.floor((i - 1) / 2) * (h + 10), w, h, "#fffaf0", "#f0e2c4", function()
				local at = table.find(picked, id)
				if at then
					table.remove(picked, at)
				elseif #picked < Case.NEEDED then
					table.insert(picked, id)
				end
				mark()
			end)
			words(b, Case.PROOFS[id], 10, 2, w - 20, h - 4, 19, INK, true)
			mark()
		end
		Kit.buttons(p, H - 66, {
			{ text = "Back", kind = "grey", go = suspects },
			{
				text = "That's the thief!",
				kind = "green",
				go = function()
					if waiting then
						return
					elseif #picked < Case.NEEDED then
						Manor._say(c, `Pick {Case.NEEDED - #picked} more.`, RED)
						play("error")
						return
					end
					waiting = true
					table.sort(picked)
					if remote then
						remote:FireServer("accuse", `{who}:{table.concat(picked, "-")}`)
					end
				end,
			},
		})
	end
	c.on(function(action: string, _a: any, result: string)
		if action ~= "accuse" then
			return
		end
		if result == "right" then
			Manor._say(c, "The whole square gasps!", GREEN)
			play("unlock")
		else
			Manor._say(c, "The crowd shakes its head. That doesn't prove it.", RED)
			play("error")
		end
		task.delay(1.2, c.close)
	end)
	if preset then
		who = preset[1]
		for i = 2, #preset do
			table.insert(picked, preset[i])
		end
		if who > 0 then
			proofs()
			return
		end
	end
	suspects()
end

-- ---- What they leave behind --------------------------------------------------------------------------

-- Sal's tubes for the Starlight's sign: tap one and the sign over the card's window lights up in it.
function Popup.neonCard(ctx: any, remote: RemoteEvent?, preset: number?)
	local W, H = 600, 430
	local c = newCard(ctx, nil, W, H, "The Starlight's neon", "Which color should it glow?", done)
	c.line.Visible = false
	local pick = preset or Marks.mine.neon or 1
	local night = shape(c.face, 28, 100, W - 56, 130, "#141c33", 16)
	local sign = shape(night, (W - 56 - 400) / 2, 24, 400, 82, "#1b2a4a", 18)
	local tube = Ui.stroke(6, hex(Marks.NEON[pick].c))
	tube.Parent = sign
	local name = words(sign, "STARLIGHT DINER", 10, 6, 380, 82, 40, hex("#d4fff5"), true)
	name.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	local tiles: { TextButton } = {}
	local w, gap = 82, 10
	local x0 = (W - w * #Marks.NEON - gap * (#Marks.NEON - 1)) / 2
	local function draw()
		tube.Color = hex(Marks.NEON[pick].c)
		for i, b in tiles do
			rim(b, if i == pick then hex("#ffd23f") else hex("#8a6a4a"), if i == pick then 5 else 3)
		end
	end
	for i, q in Marks.NEON do
		local b = sheet(c.face, x0 + (i - 1) * (w + gap), 248, w, 96, "#22304f", "#141c33", function()
			pick = i
			draw()
		end)
		shape(b, w / 2 - 6, 12, 12, 48, q.c, 6)
		words(b, q.name, 2, 64, w - 4, 26, 18, Color3.new(1, 1, 1), true)
		tiles[i] = b
	end
	draw()
	Kit.buttons(c.face, H - 66, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Light it up!",
			kind = "green",
			go = function()
				if remote then
					remote:FireServer("neon", pick)
				end
				play("sparkle")
				c.close()
			end,
		},
	})
end

-- June's photograph of Route 55, and where it is.
function Popup.photoCard(ctx: any)
	local W, H = 600, 440
	local c = newCard(ctx, nil, W, H, "June's photograph", nil, done)
	c.line.Visible = false
	local PW, PH = 440, 196
	local print = shape(c.face, (W - PW) / 2, 70, PW, PH, "#f7efdc", 6, -1.5)
	local pic = shape(print, 12, 12, PW - 24, PH - 44, "#d8c39a")
	pic.ClipsDescendants = true
	local w = PW - 24
	Ui.gradient("#e9d9b4", "#c9ae7e").Parent = pic
	pic.BackgroundColor3 = Color3.new(1, 1, 1)
	-- (The sun, the canyon's walls stepping down either side, the road running in to the rock.)
	shape(pic, w / 2 - 23, 18, 46, 46, "#f6ead0", 23)
	local rocks: { any } = { { -30, 34, 130, 140, "#a98a5e" }, { 70, 58, 74, 120, "#b89a6c" }, { w - 100, 30, 130, 140, "#a07f54" }, { w - 146, 56, 74, 120, "#b39365" }, { w / 2 - 74, 66, 148, 60, "#c0a477" } }
	for _, q in rocks do
		shape(pic, q[1], q[2], q[3], q[4], q[5], 10)
	end
	shape(pic, -10, 104, w + 20, 60, "#9a7d54")
	for k = 0, 47 do
		local rw = 26 + k * 3.2
		shape(pic, w / 2 - rw / 2, 104 + k, rw, 2, "#6e5a40")
		if math.floor((k / 48) ^ 0.6 * 11) % 2 == 0 then
			local lw = 2 + k * 0.1
			shape(pic, w / 2 - lw / 2, 104 + k, lw, 2, "#efe0bd")
		end
	end
	local post = shape(pic, 58, 84, 6, 62, "#5a4630")
	post.ZIndex += 1
	local sign = shape(pic, 26, 58, 70, 46, "#f3e6c8", 8)
	Ui.stroke(3, hex("#5a4630")).Parent = sign
	words(sign, "ROUTE", 0, 3, 70, 16, 14, hex("#5a4630"), true)
	words(sign, "55", 0, 16, 70, 28, 28, hex("#5a4630"), true)
	words(print, "Route 55, summer 1955", 0, PH - 32, PW, 30, 18, hex("#6a563c"), true)
	words(c.face, "Find the broken fence behind Velora's back yards, then hit 155 MPH before the rock wall!", 40, 280, W - 80, 84, 22, INK, true)
	Kit.buttons(c.face, H - 66, { { text = "Got it", kind = "green", go = c.close } }, 48)
end

function Popup.start(ctx: any)
	saved = ctx
end

return Popup
