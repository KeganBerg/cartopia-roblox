--!strict
-- Sandglass City's cards (shared/Sandglass has the places, the clues and the rules; client/Sandglass
-- opens these): Dusty Mae's torn map, with the five shards' places on it and what to do at each;
-- the bank vault's three dials; and the canyon's song.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sand = require(Shared:WaitForChild("Sandglass")) :: any
local Desert = require(Shared:WaitForChild("Desert")) :: any

local Ui = require(script.Parent.Parent.Ui) :: any
local Kit = require(script.Parent.Kit) :: any
local Manor = require(script.Parent.Mansion) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Popup = {}

local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
local BROWN = Color3.fromHex("#4a2f1a")
local INKY = Color3.fromHex("#6d4526")

local saved: any = nil
local showing = false
local function done()
	showing = false
end
local function open(): any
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

-- ---- Mae's map --------------------------------------------------------------------------------------

local MW, MH = 620, 268
-- A spot of the desert on the map (north-west at the top, as the desert's own map).
local function onMap(x: number, z: number): (number, number)
	local u, v = Desert.frame(x, z)
	return 44 + (1640 - u) / (1640 + 1240) * (MW - 88), 30 + (v - 9480) / (12240 - 9480) * (MH - 62)
end

local function dot(parent: Instance, x: number, y: number, s: number, c: Color3, z: number): Frame
	return Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(s, s), BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = z, Parent = parent }, { Ui.round() }) :: Frame
end
-- Mae's dotted ink line from one spot to another, with a little bend in it.
local function trail(parent: Instance, x0: number, y0: number, x1: number, y1: number, bend: number)
	local dx, dy = x1 - x0, y1 - y0
	local l = math.sqrt(dx * dx + dy * dy)
	local n = math.max(2, math.floor(l / 13))
	for i = 2, n - 2 do
		local t = i / n
		local b = math.sin(t * math.pi) * bend
		dot(parent, x0 + dx * t - dy / l * b, y0 + dy * t + dx / l * b, 4, INKY, 3).BackgroundTransparency = 0.35
	end
end

-- (Mae drew them a little apart, so their names don't run into each other.)
local NUDGE: { [string]: { number } } = { safe = { 30, -14 }, mine = { -4, -24 }, mesa = { -46, -4 }, salt = { -26, 0 }, slot = { 58, 42 } }

-- What to do now, for a state with every shard in hand (nil: still shards to find).
function Popup.nextWords(s: any, stormLeft: string?): string?
	if s.have.out then
		return "Sandglass City is yours, Keeper of the Sands."
	elseif s.have.gate then
		return "You've found the city! Its gate stays open for you now, out on the Dune Sea."
	elseif s.have.dial then
		return `Follow the beam to the Dune Sea in a sandstorm, and the gate rises. {stormLeft or ""}`
	elseif s.have.shards then
		return "All five! Set them in the great sun dial in Hoodoo Valley at sunset."
	end
	return nil
end

-- s: the state (shared/Sandglass decode). storm: words about the next one.
function Popup.mapCard(ctx: any, s: any, storm: string?)
	local W, H = 660, 480
	local c = Manor._card(ctx, nil, W, H, "Dusty Mae's Map", nil, done)
	c.line.Visible = false
	local paper = Ui.new("Frame", { Name = "Paper", Position = UDim2.fromOffset((W - MW) / 2, 56), Size = UDim2.fromOffset(MW, MH), BackgroundColor3 = Color3.fromHex("#e9d3a2"), ClipsDescendants = true, Parent = c.face }, {
		Ui.corner(10),
		Ui.stroke(3, Color3.fromHex("#8a6238")),
		Ui.gradient("#f4e3b8", "#d9b77c"),
	})
	-- The Dune Sea along the bottom: round dunes one behind the other.
	for row = 0, 2 do
		for k = 0, 9 do
			local w = 118 - row * 8
			Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(-20 + k * 74 + row * 31, MH - 62 + row * 21),
				Size = UDim2.fromOffset(w, w),
				BackgroundColor3 = Color3.fromHex(({ "#e3c288", "#dab474", "#cfa561" })[row + 1]),
				BorderSizePixel = 0,
				ZIndex = 2,
				Parent = paper,
			}, { Ui.round(), Ui.stroke(1.5, Color3.fromHex("#b98d52")) })
		end
	end
	local mx, my = onMap(Sand.MAE.x, Sand.MAE.z)
	local dx, dy = onMap(Sand.DIAL.x, Sand.DIAL.z)
	local held = Sand.shardsHeld(s)

	local clue = Ui.text({ Name = "Clue", Text = "", Body = true, Weight = "heavy", TextSize = 20, TextColor3 = BROWN, TextWrapped = true, Position = UDim2.fromOffset(28, 330), Size = UDim2.new(1, -56, 0, 78), Parent = c.face })
	local rings: { [string]: Frame } = {}
	local function choose(id: string)
		for k, r in rings do
			r.Visible = k == id
		end
		local d = Sand.SHARD[id]
		if d then
			clue.Text = if s.have[id] then `You have the {d.name}! {d.icon}` else d.clue
			clue.TextColor3 = if s.have[id] then GREEN else BROWN
		elseif id == "dial" then
			clue.Text = Popup.nextWords(s, storm) or `The great sun dial in Hoodoo Valley. Bring it all five shards. {held} / 5`
			clue.TextColor3 = BROWN
		else
			clue.Text = Popup.nextWords(s, storm) or ""
			clue.TextColor3 = BROWN
		end
	end
	-- One place: its picture in a round, its name under it.
	local function place(id: string, icon: string, name: string, x: number, y: number, colour: string, got: boolean)
		x = math.clamp(x, 82, MW - 82)
		local ring = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(62, 62), BackgroundColor3 = Color3.fromHex("#fff4cf"), ZIndex = 4, Visible = false, Parent = paper }, { Ui.round(), Ui.stroke(3, Color3.fromHex("#c0392b")) }) :: Frame
		rings[id] = ring
		local b = Ui.new("TextButton", { Name = id, Text = "", AutoButtonColor = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = Color3.fromHex(if got then colour else "#fbeecb"), ZIndex = 5, Parent = paper }, { Ui.round(), Ui.stroke(3, BROWN) })
		Ui.emojiIcon({ Text = icon, TextSize = 26, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = b })
		if got then
			local tick = dot(paper, x + 20, y - 18, 22, GREEN, 7)
			Ui.stroke(2, Color3.new(1, 1, 1)).Parent = tick
			Ui.text({ Text = "✓", TextSize = 15, Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = tick })
		end
		Ui.text({ Text = name, TextSize = 17, TextColor3 = BROWN, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + 27), Size = UDim2.fromOffset(170, 20), ZIndex = 6, Parent = paper })
		b.Activated:Connect(function()
			play("click")
			choose(id)
		end)
	end
	-- (Her own trails, from the junction to each place, and on to the dial.)
	dot(paper, mx, my, 16, Color3.fromHex("#c0392b"), 5)
	Ui.text({ Text = "The Rusty Spur", TextSize = 17, TextColor3 = BROWN, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(mx + 14, my), Size = UDim2.fromOffset(150, 20), ZIndex = 6, Parent = paper })
	local first: string? = nil
	for i, id in Sand.SHARDS do
		local d = Sand.SHARD[id]
		local at = Popup.where(id)
		local x, y = onMap(at.x, at.z)
		local n = NUDGE[id]
		x, y = x + n[1], y + n[2]
		trail(paper, mx, my, x, y, if i % 2 == 0 then 16 else -16)
		place(id, d.icon, d.map or d.where, x, y, d.colour, s.have[id] == true)
		if not s.have[id] and not first then
			first = id
		end
	end
	trail(paper, mx, my, dx, dy, 10)
	place("dial", "☀️", "The Sun Dial", dx, dy, "#ffd36b", s.have.dial == true)
	if s.have.dial then
		local gx, gy = onMap(Sand.GATE.x, Sand.GATE.z)
		trail(paper, dx, dy, gx, gy, 0)
		place("gate", "⏳", "The City", gx, math.min(gy, MH - 54), "#ffc56a", s.have.gate == true)
	end
	choose(if s.have.dial then "gate" else first or "dial")
	Kit.buttons(c.face, H - 60, { { text = "Close", kind = "grey", go = c.close } })
end
-- Where each shard's place is marked.
function Popup.where(id: string): any
	return ({ safe = Sand.SAFE, mine = Sand.MINE_IN, mesa = Sand.MESA_FOOT, salt = Sand.MIRAGES[1], slot = Sand.GLYPHS[5] } :: any)[id]
end

-- ---- The bank vault's dials ----------------------------------------------------------------------------

function Popup.safeCard(ctx: any, remote: RemoteEvent?)
	local W, H = 500, 430
	local c = Manor._card(ctx, remote, W, H, "The Bank Vault", "Three dials: the sun, the moon and the star.", done)
	local digits = { 0, 0, 0 }
	local shown: { TextLabel } = {}
	local DW, G = 90, 26
	local x0 = (W - (DW * 3 + G * 2)) / 2
	for i, q in Sand.CLUES do
		local x = x0 + (i - 1) * (DW + G)
		Ui.emojiIcon({ Text = q.icon, TextSize = 30, Position = UDim2.fromOffset(x, 82), Size = UDim2.fromOffset(DW, 36), Parent = c.face })
		Manor._knob(c.face, "▲", x, 122, DW, 40, function()
			digits[i] = (digits[i] + 1) % 10
			shown[i].Text = tostring(digits[i])
		end)
		local wheel = Ui.new("Frame", { Position = UDim2.fromOffset(x, 170), Size = UDim2.fromOffset(DW, 78), BackgroundColor3 = Color3.new(1, 1, 1), Parent = c.face }, {
			Ui.corner(12),
			Ui.stroke(4, Color3.fromHex("#6a5414")),
			Ui.gradient("#ffeaa8", "#d3a13a"),
		})
		shown[i] = Ui.text({ Text = "0", TextSize = 58, TextColor3 = BROWN, Size = UDim2.fromScale(1, 1), Parent = wheel })
		Manor._knob(c.face, "▼", x, 256, DW, 40, function()
			digits[i] = (digits[i] + 9) % 10
			shown[i].Text = tostring(digits[i])
		end)
	end
	c.on(function(action: string, _a: any, result: string)
		if action ~= "safe" then
			return
		end
		if result == "right" then
			Manor._say(c, "Clunk. The old vault swings open!", GREEN)
			play("unlock")
			task.delay(1, c.close)
		elseif result == "wrong" then
			Manor._say(c, "It won't budge. The answers are painted on the town's walls.", RED)
			play("error")
		end
	end)
	Kit.buttons(c.face, H - 62, {
		{ text = "Close", kind = "grey", go = c.close },
		{
			text = "Turn",
			kind = "green",
			go = function()
				if remote then
					remote:FireServer("safe", `{digits[1]}{digits[2]}{digits[3]}`)
				end
			end,
		},
	})
end

-- ---- The canyon's song ------------------------------------------------------------------------------------

function Popup.songCard(ctx: any)
	local W, H = 540, 360
	local c = Manor._card(ctx, nil, W, H, "The Canyon's Song", nil, done)
	c.line.Visible = false
	local slab = Ui.new("Frame", { Position = UDim2.fromOffset(24, 60), Size = UDim2.new(1, -48, 0, H - 140), BackgroundColor3 = Color3.fromHex("#7f3b23"), Parent = c.face }, {
		Ui.corner(14),
		Ui.stroke(4, Color3.fromHex("#4d2214")),
		Ui.gradient("#9a5234", "#6b3220"),
	})
	Ui.text({ Name = "Song", Text = Sand.SONG, Body = true, Weight = "heavy", TextSize = 24, TextColor3 = Color3.fromHex("#ffe9c9"), TextWrapped = true, LineHeight = 1.2, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 1, -20), Parent = slab })
	Kit.buttons(c.face, H - 62, { { text = "Close", kind = "grey", go = c.close } })
end

-- ---- Opened from client/Sandglass ----------------------------------------------------------------------------

function Popup.map()
	local ctx = open()
	if ctx then
		local text = Players.LocalPlayer:GetAttribute("Sandglass") :: string?
		local k, left = Sand.storm(workspace:GetServerTimeNow())
		local storm = if k > 0 then "One is blowing right now!" else `Next storm: {math.max(1, math.ceil(left / 60))} min.`
		Popup.mapCard(ctx, Sand.decode(text), storm)
	end
end
function Popup.safe(remote: RemoteEvent?)
	local ctx = open()
	if ctx then
		Popup.safeCard(ctx, remote)
	end
end
function Popup.song()
	local ctx = open()
	if ctx then
		Popup.songCard(ctx)
	end
end

function Popup.start(ctx: any)
	saved = ctx
end

return Popup
