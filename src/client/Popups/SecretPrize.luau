--!strict
-- The prize card for a secret's prize bundle (Kegan's OP secret prizes, 2026-12-18): a quest in
-- shared/SideQuests whose prize has an aura. Once it's paid, server/SideQuests sets
-- "SideQuestNote" "<n>|<quest id>|finish|..." (finished now) or "<n>|<quest id>|bundle|" (finished
-- before the bundle was added: it's paid on their next visit). The card shows exactly what went in:
-- the car itself (its real model, turning), the aura (its orb and its luck), the coins, the gems,
-- the title as it shows over your head and, for the Catacombs' Hell Gate, the trophy and the
-- Inferno town theme. The "Showcase" look Kegan picked (2026-12-18): a gold frame round a stage
-- glowing in the secret's colour (client/RarityBg), the heading on a banner across the top, the car
-- big in the middle with its name and PI, every other reward as a chunky tile in one row, and a big
-- CLAIM button. Shrunk to fit a phone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Quests = require(ReplicatedStorage.Shared:WaitForChild("SideQuests")) :: any
local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
local Defs = require(ReplicatedStorage.Shared:WaitForChild("EventDefs")) :: any
local Pictures = require(ReplicatedStorage.Shared:WaitForChild("Pictures")) :: any
local AuraTextures = require(ReplicatedStorage.Shared:WaitForChild("AuraTextures")) :: any
local Serpent = require(ReplicatedStorage.Shared:WaitForChild("Serpent")) :: any
local CliffLab = require(ReplicatedStorage.Shared:WaitForChild("CliffLab")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local TrophyPic = require(script.Parent.Parent.TrophyPic) :: any
local Auras = require(script.Parent.Parent.Auras) :: any
local Juice = require(script.Parent.Parent.Juice)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local CataPrize = require(script.Parent.CataPrize) :: any
local RarityBg = require(script.Parent.Parent.RarityBg) :: any
local SceneBg = require(script.Parent.Parent.SceneBg) :: any
local ModelShelf = require(script.Parent.Parent.ModelShelf) :: any
local Preload = require(script.Parent.Parent.Preload) :: any
local CardFilm = require(script.Parent.Parent.CardFilm) :: any
local Motion = require(script.Parent.Parent.Motion) :: any

local SecretPrize = {}

-- The middle of each aura's orb until its picture is uploaded.
SecretPrize.EMOJI = {
	hellfire = "🔥",
	nightsignal = "🚦",
	toxic = "☣️",
	permafrost = "🧊",
	shootingstar = "🌠",
	brass = "🗝️",
	wisp = "🕯️",
	lamplight = "🏮",
	taillights = "🏁",
	abyssal = "🕳️",
	undertow = "🌊",
	deepglow = "🔦",
	eventhorizon = "🌌",
	wayfinder = "🧭",
	towncrown = "👑",
	ev_fireworks = "🎆",
	golddust = "💰",
	rustdust = "🔧",
	sewerglow = "🟢",
	kingscrown = "👑",
	owleyes = "🦉",
	scrapsparks = "✨",
	flyingsparks = "🎇",
	stormeye = "🌀",
	midas = "💸",
} :: { [string]: string }

-- The aura's orb: a disc in its colours whose light turns, its picture (or emoji) in the middle.
local function orb(parent: Instance, id: string, size: number, at: UDim2): (Frame, RBXScriptConnection?)
	local look = Auras.LOOKS[id]
	local colors = if look then look.colors else { "#ffffff" }
	local tier = RollOdds.tierOf(id, "auras")
	local ring = Color3.fromHex(if tier then tier.color else colors[1])
	local root = Ui.new("Frame", { Name = "Aura", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	Ui.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 1.3), BackgroundColor3 = Color3.fromHex(colors[1]), BackgroundTransparency = 0.72, Parent = root }, { Ui.round() })
	local core = Ui.new("Frame", { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, Parent = root }, {
		Ui.round(),
		Ui.stroke(3, ring),
	})
	local grad = Ui.new("UIGradient", { Color = Auras.seq(colors), Rotation = 45, Parent = core })
	local pic = look and look.icon and Auras.TEXTURES[look.icon]
	if id == "eventhorizon" then
		-- A black hole: the dark disc, its burning rim, and the bright ring lying tilted across it.
		local mid = UDim2.fromScale(0.5, 0.5)
		local half = Vector2.new(0.5, 0.5)
		Ui.new("Frame", { Name = "Hole", AnchorPoint = half, Position = mid, Size = UDim2.fromScale(0.58, 0.58), BackgroundColor3 = Color3.fromHex("#0a0414"), Parent = core }, {
			Ui.round(),
			Ui.stroke(math.max(2, size * 0.06), Color3.fromHex("#fff4dc")),
		})
		Ui.new("Frame", { Name = "Ring", AnchorPoint = half, Position = mid, Size = UDim2.fromScale(1.24, 0.13), Rotation = -20, BackgroundColor3 = Color3.fromHex("#fff4dc"), ZIndex = 2, Parent = core }, {
			Ui.round(),
			Ui.stroke(math.max(1, size * 0.03), Color3.fromHex("#ff9a3c")),
		})
	elseif id == "owleyes" then
		-- The Night Owls' eyes (After Dark's Feared rank): a night-blue disc, two amber eyes with dark
		-- pupils and a glint, as the aura's eyes circling you.
		local half = Vector2.new(0.5, 0.5)
		Ui.new("Frame", { Name = "Night", AnchorPoint = half, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86), BackgroundColor3 = Color3.fromHex("#0f1424"), Parent = core }, { Ui.round() })
		for _, sd in { -1, 1 } do
			local eye = Ui.new("Frame", { Name = "Eye", AnchorPoint = half, Position = UDim2.fromScale(0.5 + sd * 0.19, 0.5), Size = UDim2.fromScale(0.3, 0.3), BackgroundColor3 = Color3.fromHex("#ffb020"), ZIndex = 2, Parent = core }, {
				Ui.round(),
				Ui.stroke(math.max(1, size * 0.02), Color3.fromHex("#ffe2a0")),
			})
			Ui.gradient("#ffe2a0", "#ff8a00").Parent = eye
			Ui.new("Frame", { Name = "Pupil", AnchorPoint = half, Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.44, 0.44), BackgroundColor3 = Color3.fromHex("#0b0b10"), ZIndex = 3, Parent = eye }, { Ui.round() })
			Ui.new("Frame", { Name = "Glint", AnchorPoint = half, Position = UDim2.fromScale(0.36, 0.34), Size = UDim2.fromScale(0.16, 0.16), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = eye }, { Ui.round() })
		end
	elseif id == "scrapsparks" then
		-- Scrap Sparks (the Scrapyard Bowl's 50 wins): a dark steel disc, a white-hot spot in the
		-- middle and orange sparks bursting out of it.
		local half = Vector2.new(0.5, 0.5)
		Ui.new("Frame", { Name = "Steel", AnchorPoint = half, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86), BackgroundColor3 = Color3.fromHex("#2b2f36"), Parent = core }, { Ui.round() })
		for k = 0, 7 do
			local long = if k % 2 == 0 then 0.36 else 0.24
			local a = k * 45 + 12
			local rad = math.rad(a)
			Ui.new("Frame", { Name = "Spark", AnchorPoint = half, Position = UDim2.fromScale(0.5 + math.cos(rad) * long * 0.55, 0.5 + math.sin(rad) * long * 0.55), Size = UDim2.fromScale(long, 0.05), Rotation = a, BackgroundColor3 = Color3.fromHex(if k % 2 == 0 then "#ffb347" else "#ffe08a"), ZIndex = 2, Parent = core }, { Ui.round() })
		end
		Ui.new("Frame", { Name = "Hot", AnchorPoint = half, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.26, 0.26), BackgroundColor3 = Color3.fromHex("#fff3c4"), ZIndex = 3, Parent = core }, {
			Ui.round(),
			Ui.stroke(math.max(1, size * 0.03), Color3.fromHex("#ff8a1a")),
		})
	elseif id == "timeslip" then
		-- Time Slip (Velora, 1955): the clock at your feet, a night-blue dial with its hours in gold and
		-- the minute hand glowing teal, swept back past the hour.
		local half = Vector2.new(0.5, 0.5)
		local mid = UDim2.fromScale(0.5, 0.5)
		Ui.new("Frame", { Name = "Dial", AnchorPoint = half, Position = mid, Size = UDim2.fromScale(0.84, 0.84), BackgroundColor3 = Color3.fromHex("#12203a"), Parent = core }, { Ui.round() })
		for k = 0, 11 do
			local rad = math.rad(k * 30)
			local long = if k % 3 == 0 then 0.09 else 0.05
			Ui.new("Frame", { Name = "Hour", AnchorPoint = half, Position = UDim2.fromScale(0.5 + math.sin(rad) * 0.33, 0.5 - math.cos(rad) * 0.33), Size = UDim2.fromScale(0.04, long), Rotation = k * 30, BackgroundColor3 = Color3.fromHex("#ffd98a"), ZIndex = 2, Parent = core }, { Ui.round() })
		end
		for _, hand in { { turn = -60, long = 0.2, wide = 0.07, color = "#fff3d0" }, { turn = -20, long = 0.29, wide = 0.05, color = "#5cf2e4" } } do
			local rad = math.rad(hand.turn)
			local long = hand.long
			Ui.new("Frame", { Name = "Hand", AnchorPoint = half, Position = UDim2.fromScale(0.5 + math.sin(rad) * long / 2, 0.5 - math.cos(rad) * long / 2), Size = UDim2.fromScale(hand.wide, long), Rotation = hand.turn, BackgroundColor3 = Color3.fromHex(hand.color), ZIndex = 3, Parent = core }, { Ui.round() })
		end
		Ui.new("Frame", { Name = "Pin", AnchorPoint = half, Position = mid, Size = UDim2.fromScale(0.11, 0.11), BackgroundColor3 = Color3.fromHex("#ffd98a"), ZIndex = 4, Parent = core }, { Ui.round() })
	elseif pic and pic.id ~= 0 then
		local img = Ui.new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Parent = core }) :: ImageLabel
		if pic.grid then
			img.ImageRectSize = Vector2.new(1024 / pic.grid, 1024 / pic.grid)
		end
		Pictures.set(img, "Image", pic.id)
	else
		Ui.text({ Text = SecretPrize.EMOJI[id] or "✨", TextSize = math.floor(size * 0.46), Size = UDim2.fromScale(1, 1), Parent = core })
	end
	local born = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		grad.Rotation = ((os.clock() - born) * 90) % 360
	end)
	return root, conn
end
SecretPrize.orb = orb

-- A gloss fading out downwards.
local FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })

-- A reward tile: a chunky coloured block (face on a darker side) holding the item's picture, with
-- its amount in big outlined letters under it.
local TILE = {
	coin = { "#ffd75a", "#f0a21a", "#b26b08" },
	gem = { "#6fd2ff", "#2a8fe0", "#1a5fa6" },
	title = { "#b688ff", "#6b3fd6", "#45249a" },
	trophy = { "#ff9a6a", "#e0522a", "#9c3212" },
	theme = { "#ff7a5a", "#c22a1a", "#801208" },
}
local function tile(parent: Instance, kind: string, x: number, y: number, w: number, h: number, accent: Color3): Frame
	local c = TILE[kind] or TILE.title
	if kind == "aura" then
		-- The aura's tile wears the aura's own colour.
		c = { accent:Lerp(Ui.WHITE, 0.25):ToHex(), accent:Lerp(Ui.BLACK, 0.3):ToHex(), accent:Lerp(Ui.BLACK, 0.55):ToHex() }
	end
	local _, face = Ui.shadowed({ Name = "Tile_" .. kind, Position = UDim2.fromOffset(x, y + 6), Size = UDim2.fromOffset(w, h - 6), ZIndex = 3, Parent = parent }, {
		radius = 18,
		drop = 6,
		color = Ui.WHITE,
		baseColor = Color3.fromHex(c[3]),
	})
	face.ZIndex = 3
	Ui.gradient(c[1], c[2]).Parent = face
	Ui.stroke(3, Ui.WHITE, 0.65).Parent = face
	-- The soft gloss across its top.
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 30), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 1, Parent = face }, {
		Ui.corner(14),
		Ui.new("UIGradient", { Rotation = 90, Transparency = FADE }),
	})
	return face
end

-- Big white words with a thick dark outline (the game's Roblox-style labels).
local function outlined(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Text = text, TextSize = size, TextColor3 = Ui.WHITE, Stroke = math.max(2, math.floor(size / 9)), StrokeColor = Ui.LINE, ZIndex = 4, Parent = parent }
	for k, v in props or {} do
		p[k] = v
	end
	return Ui.text(p)
end

local W_CARD = 760
local CAR_W, CAR_H = 480, 236 -- the car's picture
-- What a card shows: head (the banner), name (the tag under it), the prizes that went in, and for
-- one without a car, what stands in its place: hero ("title": the title itself, big; or an emoji)
-- and heroName (the line under it).
export type Spec = {
	head: string,
	name: string,
	car: string?,
	aura: string?,
	coins: number,
	gems: number,
	title: string?,
	trophy: string?,
	theme: any?,
	accent: string?,
	film: string?, -- its car driving its own place, filmed for real (shared/CardFilms)
	scene: string?, -- a moving scene of its own behind the car (SCENES)
	hero: string?,
	heroName: string?,
	plain: boolean?, -- pictures and amounts only: no name tag, no PI tag, no words under a picture
}
-- The film's window in the card: the picture's middle and height (the rest of the card's top shows
-- more of the same place).
local PICTURE = { x = 8, y = 72, h = 240 }

-- Turns the card's top into a window onto the film: its gold becomes a ring round it, its stage
-- clears towards the top, and the screen goes dark all round. The film itself is the game's own
-- picture, behind everything.
local function open(overlay: any, holder: Instance, box: any, face: any, stage: any, W: number, h: number, deep: Color3): Frame
	overlay.BackgroundTransparency = 1
	-- (One frame's very thick outline: dark everywhere but the card, round its corners too.)
	local dim = Ui.new("Frame", { Name = "FilmDim", Position = UDim2.fromOffset(3, -7), Size = UDim2.new(1, -6, 1, -6), BackgroundTransparency = 1, ZIndex = 0, Parent = box }, { Ui.corner(27) })
	Ui.stroke(4000, Color3.fromHex("#070b18"), 0.1).Parent = dim
	-- The gold side it stands on, only under its foot.
	local foot = Ui.new("Frame", { Name = "FilmFoot", Position = UDim2.new(0, 0, 1, -70), Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1, Parent = box })
	Ui.new("Frame", { Name = "Side", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = box.BackgroundColor3, BorderSizePixel = 0, Parent = foot }, { Ui.corner(30) })
	box.BackgroundTransparency = 1
	face.BackgroundTransparency = 1
	face.ZIndex = 2
	local ring = Ui.new("Frame", { Name = "FilmRing", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1, ZIndex = 3, Parent = face }, { Ui.corner(22) })
	local gold = Ui.stroke(8, Ui.WHITE)
	gold.Parent = ring
	local g = face:FindFirstChildOfClass("UIGradient")
	if g then
		g:Clone().Parent = gold
	end
	for _, c in stage:GetChildren() do
		if c:IsA("UICorner") then
			c.CornerRadius = UDim.new(0, 22)
		end
	end
	local shade = stage:FindFirstChildOfClass("UIGradient")
	-- (What was behind the still picture stays behind it until the film takes over.)
	local still = Ui.new("Frame", { Name = "FilmStill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = -1, Parent = stage }, { Ui.corner(22) })
	if shade then
		shade:Clone().Parent = still
		shade.Color = ColorSequence.new(deep, Color3.fromHex("#080b1d"))
		shade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.44, 1),
			NumberSequenceKeypoint.new(0.52, 0.45),
			NumberSequenceKeypoint.new(0.62, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
	end
	_ = holder
	_ = W
	return still
end
SecretPrize.openWindow = open

local function card(ctx: any, prize: Spec, done: () -> ())
	local coins, gems = prize.coins, prize.gems
	local def = prize.car and data.carDef(prize.car)
	local tier = prize.aura and RollOdds.tierOf(prize.aura, "auras")
	-- The prize's own colour (its aura's): the stage glows in it and the car's name wears it.
	local accent = Color3.fromHex(prize.accent or (if tier and tier.color then tier.color else "#7cff3a"))

	-- Every reward in one row of tiles: the aura, the coins, the gems, the title, and for the
	-- Catacombs' Hell Gate the trophy and the Inferno town theme (only when it's just been finished).
	local tiles = {}
	if tier then
		table.insert(tiles, "aura")
	end
	if coins > 0 then
		table.insert(tiles, "coin")
	end
	if gems > 0 then
		table.insert(tiles, "gem")
	end
	if prize.title and prize.hero ~= "title" then
		table.insert(tiles, "title")
	end
	if prize.trophy then
		table.insert(tiles, "trophy")
	end
	if prize.theme then
		table.insert(tiles, "theme")
	end

	-- (Wider for a long row of rewards: a phone fits the card by its height, so that costs nothing.)
	local W = if #tiles > 4 then W_CARD + 140 else W_CARD
	local h = 616
	local RIBBON = 30 -- how far the heading's banner stands above the card
	local overlay = Kit.overlay(ctx, false)
	-- Shrunk to fit the screen (a phone), never grown.
	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local hs = if hud then hud.Scale else 1
	local fit = math.min(1, (view.X / hs - 24) / W, (view.Y / hs - 40) / (h + RIBBON + 10))
	local holder = Ui.new("Frame", { Name = "PrizeFit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, math.floor(RIBBON * fit / 2)), Size = UDim2.fromOffset(W, h), BackgroundTransparency = 1, ZIndex = 2, Parent = overlay })
	Ui.new("UIScale", { Scale = fit, Parent = holder })
	-- The gold frame, standing on its darker side.
	local box, face = Ui.shadowed({ Name = "Prize", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = holder }, {
		radius = 30,
		drop = 10,
		color = Ui.WHITE,
		colors = "gold",
		baseColor = Color3.fromHex("#b9771a"),
		class = "TextButton",
	})
	face.Selectable = false
	Kit.popIn(box)

	-- The stage inside it: deep and glowing in the secret's colour, rays turning behind the car.
	local stage = Ui.new("Frame", { Name = "Stage", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = face }, {
		Ui.corner(24),
	})
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#141b3a"):Lerp(accent, 0.3), Color3.fromHex("#080b1d")), Parent = stage })
	-- (A card with a film melts from this into the real place; one without keeps its drawn scene.)
	local filmed = prize.film ~= nil and CardFilm.has(prize.film) and not Motion.reduced()
	local scene: any
	if SceneBg.ready(prize.scene) and not filmed then
		scene = SceneBg.new(stage, prize.scene, { corner = 24, focus = Vector2.new(0.5, 0.27) })
		scene:show({ color = accent })
	else
		scene = RarityBg.new(stage, { corner = 24, focus = Vector2.new(0.5, 0.36) })
		-- (Settled: as bright on its first frame as it stays.)
		scene:show({ rank = "mythic", color = accent }, true)
	end

	-- The heading on an orange banner across the top edge.
	local head = prize.head
	local bw = math.max(360, Ui.textWidth(head, 42) + 90)
	local _, banner = Ui.shadowed({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -RIBBON), Size = UDim2.fromOffset(bw, 70), ZIndex = 6, Parent = face }, {
		radius = 18,
		drop = 6,
		color = Ui.WHITE,
		baseColor = Color3.fromHex("#c46a0a"),
	})
	banner.ZIndex = 6
	Ui.gradient("#ffd54a", "#ff9f1c").Parent = banner
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 26), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 6, Parent = banner }, {
		Ui.corner(12),
		Ui.new("UIGradient", { Rotation = 90, Transparency = FADE }),
	})
	outlined(banner, head, 42, { Name = "Title", Size = UDim2.fromScale(1, 1), ZIndex = 7 })

	-- The secret's name on a dark tag under the banner.
	if not prize.plain then
		local qn = string.upper(prize.name)
		local qw = math.min(W - 120, Ui.textWidth(qn, 20) + 56)
		local tag = Ui.new("Frame", { Name = "Quest", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(qw, 34), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = face }, {
			Ui.corner(17),
			Ui.gradient("#2a3350", "#161c30"),
		})
		outlined(tag, qn, 20, { Name = "QuestName", TextColor3 = accent:Lerp(Ui.WHITE, 0.35), Size = UDim2.fromScale(1, 1), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
	end

	-- The car itself, its real model, big in the middle of the glow.
	local carBox = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.fromOffset(CAR_W, CAR_H), BackgroundTransparency = 1, ZIndex = 4, Parent = face })
	if def then
		local ok, vp = pcall(function()
			-- Posed big: three-quarter front view, filling its box (Kegan wants the car the hero).
			return Thumb.car(prize.car, UDim2.fromScale(1, 1), { color = (def.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, function(m: Model)
				local vpNow = m:FindFirstAncestorOfClass("ViewportFrame")
				if vpNow then
					Thumb.pose(vpNow, m, { yaw = 30, pitch = 14, aspect = CAR_W / CAR_H, fill = 0.96, middle = true })
				end
			end)
		end)
		if ok and vp then
			vp.ZIndex = 4
			vp.Parent = carBox
		end
		-- Its name in the secret's colour, with its PI beside it, centred together.
		local name = string.upper(def.name)
		local pi = data.performance(def, { engine = 0, turbo = 0, tires = 0, weight = 0 })
		local piText = `PI {pi}`
		local nameSize = 46
		while nameSize > 30 and Ui.textWidth(name, nameSize) > W - 260 do
			nameSize -= 2
		end
		local nw = Ui.textWidth(name, nameSize)
		local pw = Ui.textWidth(piText, 22) + 30
		local total = if prize.plain then nw else nw + 14 + pw
		local x0 = (W - total) / 2
		outlined(face, name, nameSize, { Name = "CarName", TextColor3 = accent, Position = UDim2.fromOffset(x0, 322), Size = UDim2.fromOffset(nw + 8, 50), TextXAlignment = Enum.TextXAlignment.Left })
		if not prize.plain then
			local _, piFace = Ui.shadowed({ Name = "Pi", Position = UDim2.fromOffset(x0 + nw + 14, 334), Size = UDim2.fromOffset(pw, 32), ZIndex = 4, Parent = face }, {
				radius = 16,
				drop = 4,
				color = Ui.WHITE,
				baseColor = Color3.fromHex("#9c2c05"),
			})
			piFace.ZIndex = 4
			Ui.gradient("#ff7a3d", "#e8480f").Parent = piFace
			outlined(piFace, piText, 22, { Size = UDim2.fromScale(1, 1), ZIndex = 5 })
		end
	elseif prize.hero then
		if prize.hero == "title" then
			-- The title itself, as it shows over your head, big.
			local words = string.upper(prize.title or "")
			local size = 64
			while size > 30 and Ui.textWidth(words, size) > CAR_W - 80 do
				size -= 2
			end
			local pill = Ui.new("Frame", { Name = "HeroTitle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(Ui.textWidth(words, size) + 90, size + 48), BackgroundColor3 = Color3.fromHex("#0b3954"), ZIndex = 4, Parent = carBox }, {
				Ui.round(),
				Ui.stroke(5, Kit.GOLD),
			})
			outlined(pill, words, size, { TextColor3 = Color3.fromHex("#9be7ff"), StrokeColor = Color3.fromHex("#06202f"), Size = UDim2.fromScale(1, 1), ZIndex = 5 })
		else
			Ui.text({ Name = "Hero", Text = prize.hero, TextSize = 150, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = carBox })
		end
		outlined(face, prize.heroName or "", 40, { Name = "HeroName", TextColor3 = accent, Position = UDim2.fromOffset(20, 322), Size = UDim2.new(1, -40, 0, 50) })
	else
		-- (Its model isn't in this build yet.)
		Ui.text({ Text = "🚗", TextSize = 110, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = carBox })
	end

	-- The reward tiles, one row, centred.
	local conn: RBXScriptConnection? = nil
	local n = math.max(1, #tiles)
	local gap = if n > 4 then 12 else 18
	-- Equal tiles, up to 152 wide; in a long row (the Hell Gate's six) the title's tile is wider,
	-- so a long title still reads at a good size.
	local weight = {}
	local units = 0
	for i, kind in tiles do
		weight[i] = if kind == "title" and n > 4 then 1.8 else 1
		units += weight[i]
	end
	local unit = math.min(152, math.floor((W - 60 - gap * (n - 1)) / units))
	local rowW = gap * (n - 1)
	for i in tiles do
		rowW += math.floor(unit * weight[i])
	end
	local th = 124
	local ty = 382
	local pic = math.min(66, math.floor(unit * 0.46))
	local x = (W - rowW) / 2
	for i, kind in tiles do
		local tw = math.floor(unit * weight[i])
		local t = tile(face, kind, x, ty, tw, th, accent)
		x += tw + gap
		-- (A title or a trophy with no word under it sits in the middle of its tile.)
		local bare = prize.plain and (kind == "title" or kind == "trophy")
		local mid = UDim2.new(0.5, 0, 0, if bare then 58 else 44)
		local label: string? = nil
		if kind == "aura" then
			local o, c = orb(t, prize.aura, pic - 4, mid)
			o.ZIndex = 4
			conn = c
			label = `x{tier.luck}`
		elseif kind == "coin" then
			local icon = Icons.picture("coin", t, pic)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = mid
			icon.ZIndex = 4
			label = Ui.commas(coins)
		elseif kind == "gem" then
			local icon = Icons.picture("bucks", t, pic)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = mid
			icon.ZIndex = 4
			label = Ui.commas(gems)
		elseif kind == "title" then
			-- The title as it shows over your head.
			local words = string.upper(prize.title or "")
			local size = 17
			while size > 13 and Ui.textWidth(words, size) > tw - 42 do
				size -= 1
			end
			-- (A title too long for one line at 13 takes two.)
			local two = Ui.textWidth(words, size) > tw - 42
			local pill = Ui.new("Frame", { Name = "TitlePill", AnchorPoint = Vector2.new(0.5, 0.5), Position = mid, Size = UDim2.fromOffset(tw - 22, if two then 52 else 40), BackgroundColor3 = Color3.fromHex("#0b3954"), ZIndex = 4, Parent = t }, {
				Ui.corner(20),
				Ui.stroke(3, Kit.GOLD),
			})
			outlined(pill, words, size, { TextColor3 = Color3.fromHex("#9be7ff"), StrokeColor = Color3.fromHex("#06202f"), Stroke = 2, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), TextWrapped = two, TextTruncate = if two then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd, ZIndex = 5 })
			label = "TITLE"
		elseif kind == "trophy" then
			TrophyPic.draw(t, prize.trophy, 4, if bare then pic + 20 else pic, mid, { tile = true, z = 4 })
			label = "TROPHY"
		elseif kind == "theme" then
			CataPrize.theme(t, pic, mid)
			label = "THEME"
		end
		if label and not bare then
			local size = if n > 4 then 22 else 26
			while size > 14 and Ui.textWidth(label, size) > tw - 16 do
				size -= 1
			end
			local lab = outlined(t, label, size, { Name = "Amount", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.new(1, -8, 0, 30) })
			if kind == "aura" then
				-- The clover sits beside the luck, its own colours (no outline over an emoji).
				local lw = Ui.textWidth(label, size)
				lab.Size = UDim2.fromOffset(lw + 6, 30)
				lab.Position = UDim2.new(0.5, -14, 0, 82)
				Ui.text({ Name = "Clover", Text = "🍀", TextSize = size - 4, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, lw / 2 - 10, 0, 82), Size = UDim2.fromOffset(28, 30), ZIndex = 4, Parent = t })
			end
		end
	end

	-- The film: worked out and built while the card's up with its still picture, which melts into it
	-- once it can roll. (Reduced motion, or a car that hasn't come, keeps the still.)
	local film: any = nil
	if filmed then
		local born = os.clock()
		film = CardFilm.load(prize.film, function()
			local o = (overlay :: any).AbsolutePosition
			local p, z = stage.AbsolutePosition - o, stage.AbsoluteSize
			local k = z.X / (W - 16)
			return { x = p.X + (PICTURE.x - 8) * k, y = p.Y + (PICTURE.y - 8) * k, w = z.X, h = PICTURE.h * k }
		end, ctx.gui, overlay, function()
			-- (Once the card has finished popping in.)
			task.wait(math.max(0, 0.7 - (os.clock() - born)))
			if Kit.closing(overlay) then
				return
			end
			-- The still picture stays up, bright, while the camera gets to the set and its lamps come
			-- on; then it melts into the film, which starts to roll as it does.
			local back = open(overlay, holder, box, face, stage, W, h, Color3.fromHex("#141b3a"):Lerp(accent, 0.22))
			film.start()
			while not film.rolling() and not Kit.closing(overlay) do
				task.wait()
			end
			if Kit.closing(overlay) then
				return
			end
			scene:hide()
			Motion.tween(back, 0.35, { BackgroundTransparency = 1 })
			local still = carBox:FindFirstChildWhichIsA("ViewportFrame")
			if still then
				Motion.tween(still, 0.3, { ImageTransparency = 1 })
			end
			task.wait(0.5)
			if still then
				still:Destroy()
			end
			for _, c in stage:GetChildren() do
				if c:IsA("GuiObject") then
					c:Destroy()
				end
			end
		end, function() end)
		-- (Gone some other way than CLAIM: the camera still has to come back.)
		overlay.Destroying:Connect(function()
			film.close()
		end)
	end

	local function close()
		if conn then
			conn:Disconnect()
		end
		if film then
			-- (The card fades over the town again, so its window goes dark first.)
			if film.playing() then
				stage.BackgroundTransparency = 0
				local shade = stage:FindFirstChildOfClass("UIGradient")
				if shade then
					shade.Transparency = NumberSequence.new(0)
				end
				local dim = box:FindFirstChild("FilmDim")
				if dim then
					dim:Destroy()
				end
				overlay.BackgroundTransparency = 0.1
			end
			film.close()
		end
		Kit.dismiss(overlay)
		done()
	end
	local claim = Ui.buy({ Name = "Claim", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 528), Size = UDim2.fromOffset(260, 62), ZIndex = 5, Parent = face }, "Claim!", "green", close, 34)
	claim.ZIndex = 5
	Sfx.win()
	task.delay(0.25, function()
		local at = Juice.centerOf(carBox)
		if at then
			Juice.confetti(at, { count = 60, power = 1 })
			Juice.sparkles(at, { count = 12, spread = 2.5 })
		end
		Juice.celebrate(2)
	end)
end
SecretPrize.card = card

-- The secrets whose card has a moving scene of its own behind the car (the rest have RarityBg's rays).
local SCENES: { [string]: string } = {
	station13 = "tunnel",
	skyclimb = "clouds",
	cata4 = "inferno",
	[Serpent.QUEST] = "serpent",
	past55 = "route55",
	[CliffLab.QUEST] = "lab",
	canarydeep = "mine",
	nightmuseum = "gallery",
}

-- Fetches what secret `id`'s card is painted with (its scene or its rays, and its car), and says when
-- it's all in. The card waits for that: it used to come up first, dark navy where its picture goes,
-- and turned bright a moment later.
local WARM = 4 -- seconds it waits at most
local function warm(id: string): () -> boolean
	local q = Quests.byId[id]
	local prize = q and q.prize or {}
	local from = os.clock()
	local fetched = false
	local bin = Instance.new("Frame")
	local scene = SCENES[id]
	for _, key in if SceneBg.ready(scene) then SceneBg.pictures(scene) else RarityBg.PICTURES do
		local t = AuraTextures[key]
		if t and t.id ~= 0 then
			local img = Instance.new("ImageLabel")
			Pictures.set(img, "Image", t.id)
			img.Parent = bin
		end
	end
	if prize.car then
		ModelShelf.want("Cars", prize.car)
	end
	task.spawn(function()
		local car = prize.car and ModelShelf.find("Cars", prize.car)
		Preload.run({ bin, car }, WARM)
		fetched = true
		bin:Destroy()
		Kit.pump()
	end)
	return function(): boolean
		return fetched or os.clock() - from > WARM
	end
end
SecretPrize.warm = warm

-- A secret's card: what quest `id` paid at `level`.
local function show(ctx: any, id: string, bundleOnly: boolean, level: number, done: () -> ())
	local q = Quests.byId[id]
	local prize = q.prize or {}
	local pay = if bundleOnly then { coins = 0, bucks = 0 } else Quests.reward(q, level)
	card(ctx, {
		head = if bundleOnly then "PRIZE UPGRADE!" elseif q.roams then "YOU CAUGHT IT!" else "SECRET SOLVED!",
		name = q.name,
		car = prize.car,
		aura = prize.aura,
		coins = (pay.coins or 0) + (prize.coins or 0),
		gems = (pay.bucks or 0) + (prize.gems or 0),
		title = q.title,
		trophy = if bundleOnly then nil else prize.trophy,
		theme = if bundleOnly then nil else prize.theme,
		scene = SCENES[id],
		film = id,
	}, done)
end
SecretPrize.show = show

-- A quest this card shows (its prize has an aura). Not a story chapter's: that has its own
-- chapter card (Popups/Story).
function SecretPrize.handles(id: string?): boolean
	local q = id and Quests.byId[id]
	return q ~= nil and q.prize ~= nil and q.prize.aura ~= nil and not q.story
end

function SecretPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen = player:GetAttribute("SideQuestNote")
	local ranAt = -math.huge -- when the temple's drive last started or ended
	player:GetAttributeChangedSignal("SideQuestNote"):Connect(function()
		local raw = player:GetAttribute("SideQuestNote")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		local id, event = string.match(raw, "^%d+|([^|]*)|([^|]*)|")
		if not id or (event ~= "finish" and event ~= "bundle") or not SecretPrize.handles(id) then
			return
		end
		-- The level they were paid at (the pay went in just before this note).
		local level = tonumber(store.useGame.getState().level) or 1
		local ready = warm(id)
		Kit.push(ctx, `secretPrize:{id}`, 0, function(done)
			-- (A new book page's little card would peek out over the top of this one.)
			pcall(function()
				(require(script.Parent.Parent.Notices) :: any).dropCard()
			end)
			show(ctx, id, event == "bundle", level, done)
		end, function()
			-- (The temple's leap plays first, and the forge's: client/SerpentDrive, ForgeDrive.)
			-- (And Leroy's last line is read first: client/StationTraps.)
			return player:GetAttribute("LeroyTalking") == nil and player:GetAttribute("SerpentRun") == nil and player:GetAttribute("ForgeRun") == nil and player:GetAttribute("Leaping") ~= true and os.clock() - ranAt > 0.5 and ready()
		end)
	end)
	-- (The drive's end and the leap's start reach us a moment apart.)
	for _, run in { "SerpentRun", "ForgeRun" } do
		player:GetAttributeChangedSignal(run):Connect(function()
			ranAt = os.clock()
			task.delay(0.6, Kit.pump)
		end)
	end
	player:GetAttributeChangedSignal("LeroyTalking"):Connect(function()
		task.delay(0.1, Kit.pump)
	end)
	player:GetAttributeChangedSignal("Leaping"):Connect(function()
		task.delay(0.1, Kit.pump)
	end)
end

return SecretPrize
