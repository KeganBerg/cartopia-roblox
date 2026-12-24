--!strict
-- Player Tracks (build-your-own tracks, part 2): race a track another player built in the Track
-- Lab. Opened from the Race menu's Tracks page (its PLAYER TRACKS door). Tabs HOT (most raced this
-- week), TOP (best rated), NEW, FRIENDS, MINE, and a track's 5-letter code. Each track is a
-- picture of its lap from above in its look, its name, its stars and how often it's been raced;
-- a tap goes to the Ready card (two laps against five AI drivers on its own stage). After a race
-- on someone else's track, the result card asks for 1 to 5 stars. The server side is
-- server/Modes/Track and server/TrackLab.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local TrackKit = require(Shared:WaitForChild("TrackKit")) :: any
local TrialRoutes = require(Shared:WaitForChild("TrialRoutes")) :: any
local Remote = require(script.Parent.Parent.Remote)
local Ui = require(script.Parent.Parent.Ui)
local DragStrip = require(script.Parent.Parent.DragStrip)

local Track = {}
Track.id = "track"
Track.title = "Player Tracks"

local TABS = {
	{ id = "hot", icon = "🔥", label = "HOT" },
	{ id = "top", icon = "⭐", label = "TOP" },
	{ id = "new", icon = "✨", label = "NEW" },
	{ id = "friends", icon = "👥", label = "FRIENDS" },
	{ id = "mine", icon = "🛠️", label = "MINE" },
}

-- Each look's picture colours: the ground, the road, its edge.
local LOOKS: { [string]: { string } } = {
	raceway = { "#7ccf5a", "#3c4049", "#ffffff" },
	snow = { "#eaf3fb", "#4a5262", "#ff6b6b" },
	desert = { "#e8bf72", "#5d4c3c", "#fff1cf" },
	neon = { "#1b1038", "#2a1b55", "#ff4fd8" },
}

local EMPTY: { [string]: string } = {
	hot = "No tracks raced this week yet. Build one in the Track Lab!",
	top = "No rated tracks yet. Race one and give it stars!",
	new = "No shared tracks yet. Build one in the Track Lab!",
	friends = "Your friends haven't shared a track yet",
	mine = "Share a track from the Track Lab and it shows here",
	none = "No track has that code",
	store = "Couldn't load the tracks. Try again in a moment",
}

local tab = "hot"
local found: any = nil -- the track a code found

-- The lap from above, drawn into `into` (a frame of w x h), in the track's look.
local function picture(into: Frame, p: string, th: string?, w: number, h: number)
	local look = LOOKS[th or "raceway"] or LOOKS.raceway
	into.BackgroundColor3 = Color3.fromHex(look[1])
	local pieces = TrackKit.decode(p)
	if not pieces then
		return
	end
	local walk = TrackKit.walk(pieces)
	if not walk.closed or walk.problem then
		return
	end
	local line = TrackKit.line(pieces, walk)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, pt in line.points do
		x0, x1 = math.min(x0, pt.x), math.max(x1, pt.x)
		z0, z1 = math.min(z0, pt.z), math.max(z1, pt.z)
	end
	local pad = 14
	-- (The road and its kerb stand out from the middle line by about HALF and a bit: room for them
	-- too, or a big picture loses its sides. Studio play-test 2026-12-24.)
	local edge = TrackKit.HALF * 1.4
	local k = math.min((w - 2 * pad) / math.max(x1 - x0 + 2 * edge, 1), (h - 2 * pad) / math.max(z1 - z0 + 2 * edge, 1))
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	-- (Seen from above with +z up the picture, the way the builder looks at it: +x is to the left.)
	local function at(x: number, z: number): (number, number)
		return w / 2 - (x - cx) * k, h / 2 - (z - cz) * k
	end
	local thick = math.max(6, TrackKit.HALF * 2 * k)
	local step = math.max(TrackKit.STEP, 24)
	local function road(width: number, colour: string, z: number)
		local s = 0
		while s < line.length do
			local ax, _, az = TrackKit.at(line, s)
			local bx, _, bz = TrackKit.at(line, math.min(s + step, line.length))
			local px, py = at(ax, az)
			local qx, qy = at(bx, bz)
			local len = math.sqrt((qx - px) ^ 2 + (qy - py) ^ 2)
			local seg = Instance.new("Frame")
			seg.BorderSizePixel = 0
			seg.AnchorPoint = Vector2.new(0.5, 0.5)
			seg.Position = UDim2.fromOffset((px + qx) / 2, (py + qy) / 2)
			seg.Size = UDim2.fromOffset(len + width, width)
			seg.Rotation = math.deg(math.atan2(qy - py, qx - px))
			seg.BackgroundColor3 = Color3.fromHex(colour)
			seg.ZIndex = z
			Ui.round().Parent = seg
			seg.Parent = into
			s += step
		end
	end
	road(thick + 4, look[3], 2)
	road(thick, look[2], 3)
	-- Its stunts, as little pictures where they are.
	local MARK: { [string]: string } = { loop = "🌀", jump = "🚀", boost = "⚡" }
	for _, q in pieces do
		local m = MARK[q.k]
		if m then
			local mx, mz = TrackKit.middle(q.x, q.z)
			local cells = TrackKit.cells(q)
			if #cells > 1 then
				local ex, ez = TrackKit.middle(cells[#cells][1], cells[#cells][2])
				mx, mz = (mx + ex) / 2, (mz + ez) / 2
			end
			local px, py = at(mx, mz)
			Ui.emojiIcon({ Name = q.k, Text = m, TextSize = 20, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(26, 26), ZIndex = 5, Parent = into })
		end
	end
	-- The start: a chequered flag where the line is.
	local sx, _, sz = TrackKit.at(line, 0)
	local fx, fy = at(sx, sz)
	Ui.emojiIcon({ Name = "Start", Text = "🏁", TextSize = 22, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(fx, fy), Size = UDim2.fromOffset(28, 28), ZIndex = 5, Parent = into })
end

-- A pill: an icon and a number or a word.
local function pill(parent: Instance, text: string, order: number)
	local w = math.ceil(Ui.textWidth(text, 16) * 1.02) + 22
	local c = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromOffset(w, 28), BackgroundColor3 = Ui.WHITE, Parent = parent }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
	Ui.text({ Text = text, TextSize = 16, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = c })
end

local function ready(api: any, info: any, t: any)
	local lines = {}
	if t.best then
		table.insert(lines, `⏱️ {TrialRoutes.format(t.best.ms)}`)
	end
	if t.stars then
		table.insert(lines, `⭐ {string.format("%.1f", t.stars)}`)
	end
	table.insert(lines, 1, "🤖 VS 5 AI")
	local prize = if t.mine or (info.left or 0) <= 0 then nil else info.prize
	api.start("track", { code = t.code }, {
		title = t.name,
		lines = lines,
		prize = prize,
		-- The Ready card's other side: the track's own map and who built it (client/RaceMenu).
		chips = { if t.mine then "🛠️ YOURS" else `🛠️ {t.maker or "Player"}` },
		draw = function(into: Frame, w: number, h: number)
			-- Drawn to the box's real size once it's laid out (Studio play-test 2026-12-24: on a
			-- laptop the menu's own units and the box's size differed and the map lost its sides),
			-- and again if the screen changes.
			local art: Frame? = nil
			local drawnAt = Vector2.zero
			local function paint()
				local k = 1
				local q: Instance? = into
				while q do
					local sc = q:FindFirstChildOfClass("UIScale")
					if sc and sc.Scale > 0 then
						k *= sc.Scale
					end
					q = q.Parent
				end
				local size = into.AbsoluteSize / k
				local bw, bh = if size.X > 20 then size.X else w, if size.Y > 20 then size.Y else h
				if art and (Vector2.new(bw, bh) - drawnAt).Magnitude < 2 then
					return
				end
				if art then
					art:Destroy()
				end
				drawnAt = Vector2.new(bw, bh)
				local a = Ui.new("Frame", { Name = "Art", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = into.ZIndex, Parent = into }, { Ui.corner(12) })
				art = a
				picture(a, t.p, t.th, bw, bh)
			end
			paint()
			into:GetPropertyChangedSignal("AbsoluteSize"):Connect(paint)
		end,
	})
end

local function draw(page: Frame, api: any, info: any, reload: () -> ())
	local W, H = page.AbsoluteSize.X, page.AbsoluteSize.Y
	if api.measure then
		W, H = api.measure(page)
	end
	W, H = math.max(W, 300), math.max(H, 200)
	-- The tabs and the code button along the top.
	local bar = Ui.new("Frame", { Name = "Tabs", Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, Parent = page }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local narrow = W < 640
	local tabW = math.floor((W - 6 * 6 - (if narrow then 58 else 120)) / #TABS)
	for i, t in TABS do
		local on = tab == t.id and not found
		local tabShadow, face = Ui.button({ Name = `Tab{t.id}`, LayoutOrder = i, Size = UDim2.fromOffset(tabW, 44) }, if on then "garage" else "white", function()
			tab, found = t.id, nil
			reload()
		end, { radius = 14, drop = 3 })
		tabShadow.Parent = bar
		local label = if narrow then t.icon else `{t.icon} {t.label}`
		Ui.text({ Text = label, TextSize = if narrow then 22 else 17, TextColor3 = if on then Ui.WHITE else Ui.INK, Stroke = if on then 1.5 else 0, Size = UDim2.fromScale(1, 1), Parent = face })
	end
	-- Code: type a track's 5 letters.
	local codeShadow, codeFace = Ui.button({ Name = "Code", LayoutOrder = 10, Size = UDim2.fromOffset(if narrow then 52 else 114, 44) }, if found then "garage" else "edit", function() end, { radius = 14, drop = 3 })
	codeShadow.Parent = bar
	local box = Instance.new("TextBox")
	box.Name = "CodeBox"
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundTransparency = 1
	box.ClearTextOnFocus = true
	box.PlaceholderText = if narrow then "🔎" else "🔎 CODE"
	box.PlaceholderColor3 = Ui.INK
	box.Text = ""
	box.TextColor3 = Ui.INK
	box.FontFace = Ui.TITLE
	box.TextSize = if narrow then 18 else 20
	box.Parent = codeFace
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = string.sub(string.gsub(string.upper(box.Text), "[^A-Z]", ""), 1, 5)
		if clean ~= box.Text then
			box.Text = clean
		end
	end)
	box.FocusLost:Connect(function()
		local code = box.Text
		if #code == 5 then
			found = code
			reload()
		end
	end)

	-- The tracks.
	local list = Ui.scroller({ Name = "Tracks", Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -56), Parent = page })
	local tracks = table.clone(info.tracks or {})
	-- HOT starts with last week's Track of the Week.
	if info.champ and not found then
		for i = #tracks, 1, -1 do
			if tracks[i].code == info.champ.code then
				table.remove(tracks, i)
			end
		end
		table.insert(tracks, 1, info.champ)
	end
	-- MINE starts with how your tracks are doing: races by others (BUILDER at 100) and coins today.
	local top = 4
	local made = info.made
	if made and not found then
		local stripH = 58
		local strip = Ui.new("Frame", { Name = "Made", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, -14, 0, stripH), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(16), Ui.stroke(2.5, Ui.LINE) })
		Ui.gradient("#24345c", "#14213d").Parent = strip
		-- Races: a bar to BUILDER, then on to the Blueprint wrap (its own swatch beside the count),
		-- then both earned.
		local builderAt, wrapAt = made.builder or 100, made.wrap or 1000
		local goal = if made.n < builderAt then builderAt else wrapAt
		local done = made.n >= wrapAt
		local half = math.floor((W - 14) * 0.58)
		local size = if narrow then 16 else 19
		local words = if done then `🏁 {Ui.commas(made.n)} RACES ✓` elseif made.n < builderAt then `🏁 {made.n}/{goal} RACES  🛠️ BUILDER` else `🏁 {Ui.commas(made.n)}/{Ui.commas(goal)} RACES`
		Ui.text({ Name = "Races", Text = words, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(half - 20, 30), Stroke = 1.5, Parent = strip })
		if made.n >= builderAt then
			local disc = Ui.new("Frame", { Name = "Wrap", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(14 + math.min(Ui.textWidth(words, size), half - 60) + 10, 19), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Color3.fromHex("#10307a"), Parent = strip }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
			local def = data.skinDef("blueprint")
			pcall(function()
				(require(script.Parent.Parent.SkinShop) :: any).swatch(disc, "blueprint", def and def.swatch)
			end)
		end
		local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(14, 36), Size = UDim2.fromOffset(half - 28, 10), BackgroundColor3 = Color3.fromHex("#0b1530"), Parent = strip }, { Ui.round() })
		Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(if done then 1 else made.n / goal, 0, 1), 1), BackgroundColor3 = Color3.fromHex("#ffd84a"), Parent = bar }, { Ui.round() })
		-- Coins your tracks earned today, of the day's most.
		Ui.text({ Name = "Coins", Text = `💰 {Ui.commas(made.coins or 0)}/{Ui.commas(made.cap or 1000)}`, TextSize = if narrow then 16 else 19, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 4), Size = UDim2.fromOffset(W - 14 - half - 10, 30), Stroke = 1.5, Parent = strip })
		Ui.text({ Name = "Today", Text = "TODAY", Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Color3.fromHex("#9fb3d9"), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 32), Size = UDim2.fromOffset(120, 16), Parent = strip })
		top = 4 + stripH + 10
	end
	if #tracks == 0 then
		Ui.text({ Text = EMPTY[info.why or (if found then "none" else tab)] or EMPTY[tab], Body = true, Weight = "heavy", TextSize = 20, TextWrapped = true, TextColor3 = Ui.MUTED, Size = UDim2.new(1, -40, 0, 120), Position = UDim2.fromOffset(20, top + 36), Parent = list })
		return
	end
	local G = 12
	local cols = if W >= 700 then 3 else 2
	local tw = math.floor((W - 14 - G * (cols - 1)) / cols)
	local short = H < 320
	local picH = if short then 96 else 132
	local TH = picH + 90
	for i, t in tracks do
		local c, r = (i - 1) % cols, (i - 1) // cols
		local shadow, face = Ui.shadowed({ Name = `Track{t.code}`, Position = UDim2.fromOffset(c * (tw + G), top + r * (TH + G)), Size = UDim2.fromOffset(tw, TH) }, { radius = 18, stroke = 3, drop = 5, dark = 0.35, class = "TextButton", color = Ui.WHITE })
		-- (Track of the Week in gold.)
		if t.champ then
			Ui.gradient("#ffe066", "#f0a400").Parent = face
		else
			Ui.gradient("#5cc8ff", "#1f5fd6").Parent = face
		end
		shadow.Parent = list
		local pic = Ui.new("Frame", { Name = "Map", Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, picH), ClipsDescendants = true, Parent = face }, { Ui.corner(12), Ui.stroke(2, Ui.LINE) })
		picture(pic, t.p, t.th, tw - 20, picH)
		Ui.text({ Name = "Name", Text = string.upper(t.name), TextSize = 22, Position = UDim2.fromOffset(12, picH + 16), Size = UDim2.new(1, -24, 0, 28), Stroke = 2, TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
		local row = Ui.new("Frame", { Name = "Facts", Position = UDim2.fromOffset(12, picH + 50), Size = UDim2.new(1, -24, 0, 28), BackgroundTransparency = 1, Parent = face }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		if t.champ then
			pill(row, "🏆 WEEK", 0)
		end
		pill(row, if t.stars then `⭐ {string.format("%.1f", t.stars)}` else "⭐ NEW", 1)
		pill(row, `🏁 {t.plays}`, 2)
		if t.mine then
			pill(row, "🛠️ YOURS", 3)
		end
		;(face :: any).Activated:Connect(function()
			ready(api, info, t)
		end)
	end
	local rows = math.ceil(#tracks / cols)
	list.CanvasSize = UDim2.fromOffset(0, top + 4 + rows * (TH + G))
end

function Track.draw(page: Frame, _ctx: any, api: any)
	local function load()
		page:ClearAllChildren()
		Ui.text({ Text = "Finding tracks...", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
		task.spawn(function()
			local which = if found then { code = found } else { tab = tab }
			local ok, info = Remote.race("list", { mode = "track", which = which }, true)
			if not page.Parent then
				return
			end
			page:ClearAllChildren()
			draw(page, api, if ok and info then info else { tracks = {}, why = "store" }, load)
		end)
	end
	load()
end

-- For the preview harness (tools/emulate/trackgallery.luau): the page drawn from an answer.
function Track._draw(page: Frame, api: any, info: any, which: string?)
	tab = which or "hot"
	found = nil
	draw(page, api, info, function() end)
end

-- The result card: after a race on someone else's track, its stars (1 to 5, again to change them).
function Track.extras(ctx: any, which: any, started: any, again: (string, any) -> () -> ()): DragStrip.Extras
	local e = started.extra or {}
	return {
		title = `🛠️ {e.trackName or "Player track"}`,
		icon = "🛠️",
		view = function(card: Frame, res: any, y: number): number
			local t = res.track
			if not t or t.mine then
				return y
			end
			local row = Ui.new("Frame", { Name = "Stars", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, Parent = card }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local buttons = {}
			local function paint(n: number)
				for i, b in buttons do
					b.TextTransparency = if i <= n then 0 else 0.65
				end
			end
			for i = 1, 5 do
				local b = Ui.new("TextButton", { Name = `Star{i}`, LayoutOrder = i, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(46, 46), Parent = row })
				local icon = Ui.emojiIcon({ Text = "⭐", TextSize = 38, Size = UDim2.fromScale(1, 1), Parent = b })
				icon.TextTransparency = 0.65
				table.insert(buttons, icon)
				;(b :: TextButton).Activated:Connect(function()
					paint(i)
					local ok = Remote.race("act", { mode = "track", which = { rate = { code = t.code, stars = i } } })
					if ok then
						ctx.toast("Thanks for the stars!")
					end
				end)
			end
			return y + 58
		end,
		buttons = function(_res: any): { DragStrip.Button }?
			return { { text = "Back", kind = "garage" }, { text = `↻ Again   ⛽{data.RACE_FUEL}`, go = again("track", which) } }
		end,
	}
end

return Track
