--!strict
-- After Dark's cards (shared/AfterDark; the meet itself: client/AfterDark, its drift battles:
-- client/AfterDarkBattle):
--   * the AFTER DARK card in the top-centre stack ("AfterDarkCard", client/RacewayHud.layout):
--     Nova's face, AFTER DARK, tonight's spot and GO. Once a night, after the tutorial, away from
--     the meet, never over a menu, a race or a drift battle. GO draws the GPS line to the meet's
--     way in when you're in Velora and it's on Velora's streets, else warps you there (server
--     "place:afterdark"). No HUD button of its own (Kegan: fewer HUD buttons).
--   * arriving at the meet: the AFTER DARK arrival title (client/PlaceBanner), and the first time
--     ever, Nova's hello on the story's talk card (who they are, what to do, what you win).
--   * talking to Nova (E): your Street Rep card: your rank, the bar to the next one and exactly
--     what it pays.
--   * a rank's prize card (Popups/Jackpot) the moment it goes in: the exact item; and beating
--     Nova's (the Nocturne itself, the title and the gems).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local ADR = require(Shared:WaitForChild("AfterDarkRace")) :: any
local Jobs = require(Shared:WaitForChild("Jobs")) :: any
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
local StoryData = require(Shared:WaitForChild("Story")) :: any
local Game = Shared:WaitForChild("Game")
local store = require(Game:WaitForChild("store")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Notices = require(script.Parent.Parent.Notices) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Picking = require(script.Parent.Parent.Picking) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Thumb = require(script.Parent.Parent.Thumb) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Kit = require(script.Parent.Kit) :: any
local Jackpot = require(script.Parent.Jackpot) :: any

local Popup = {}

Popup.CARD_W = 420
Popup.CARD_H = 92
Popup.SHOW_FOR = 12
Popup.FIRST_AFTER = 45 -- seconds into a session before the first card
Popup.AWAY = 260 -- studs past the meet's reach: nearer than this, no card (you're there)

local CYAN = Color3.fromHex(AD.CYAN)
local player = Players.LocalPlayer

local function meet(): any
	return require(script.Parent.Parent.AfterDark) :: any
end

local function rootPos(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

-- ---- The GPS line -------------------------------------------------------------------------------

local gpsOn = false
local function clearGps()
	if not gpsOn then
		return
	end
	gpsOn = false
	pcall(function()
		local CityGps = require(script.Parent.Parent.CityGps) :: any
		local cur = CityGps.target()
		if cur and cur.id == "afterdark" then
			CityGps.setWay(nil)
		end
	end)
end

-- The violet line along Velora's streets to the meet's way in. False if it can't be drawn (the
-- diner's out on the highway's frontage road, past the city's streets).
local function gpsTo(spot: any): boolean
	if Jobs.cityAt(spot.stop.x, spot.stop.z) == nil then
		return false
	end
	local ok = pcall(function()
		local Story = require(script.Parent.Parent.Story) :: any
		local CityGps = require(script.Parent.Parent.CityGps) :: any
		local stop = Story.kerbStop(spot.stop.x, spot.stop.z, spot.name)
		CityGps.setWay({
			id = "afterdark",
			name = spot.name,
			icon = "🌙",
			kind = "story",
			x = stop.cx,
			y = stop.cy,
			z = stop.cz,
			way = function(px: number, pz: number): { { number } }
				return Jobs.way(px, pz, stop)
			end,
			near = function(at: Vector3): boolean
				return Jobs.cityAt(at.X, at.Z) ~= nil
			end,
		})
	end)
	gpsOn = ok
	return ok
end

-- ---- The AFTER DARK card ------------------------------------------------------------------------

local card: Frame? = nil
local shown = 0

local function closeCard()
	if card then
		local c = card
		card = nil
		c.Name = "AfterDarkCardOut"
		Motion.out(c)
		RacewayHud.layout()
	end
end

local function go(ctx: any, spot: any)
	closeCard()
	pcall(Sfx.click)
	local at = rootPos()
	local inCity = at ~= nil and Jobs.cityAt(at.X, at.Z) == "meridian"
	if inCity and gpsTo(spot) then
		if ctx and ctx.toast then
			ctx.toast(`🌙 Follow the violet line to {spot.name}`)
		end
		return
	end
	local Warp = require(script.Parent.Warp) :: any
	Warp.go("place:afterdark", spot.name)
end

function Popup.card(root: Instance, ctx: any, spot: any): Frame?
	if card then
		card:Destroy()
		card = nil
	end
	shown += 1
	local mine = shown
	local W, H = Popup.CARD_W, Popup.CARD_H
	local shadow, face = Ui.shadowed({ Name = "AfterDarkCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
	StoryTalk.portrait("nova", face, H - 24, UDim2.fromOffset(12, 12), 21)
	local x = H - 2
	-- (The two lines stand as one group in the middle of the card, level with the portrait and GO.)
	Ui.text({ Text = AD.NAME, TextSize = 24, TextColor3 = CYAN, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 15), Size = UDim2.new(1, -x - 120, 0, 30), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	-- (The moon is its own label: Roblox draws an emoji's shadow in full colour, a second moon. It's
	-- as tall as the name's capitals and level with their middle, its left edge under AFTER DARK's:
	-- in Roblox the crescent is 0.81 of its text size, smaller than in the previews. The name has a
	-- set size, never TextScaled: that limit is in screen pixels, so on a big screen the name stayed
	-- small and out of line while the card and the moon grew. Kegan, 2026-12-29: "Alignment".)
	local mid = 63 -- the line's middle
	local moon = Ui.new("Frame", { Name = "Moon", BackgroundTransparency = 1, Position = UDim2.fromOffset(x - 4, mid - 12), Size = UDim2.fromOffset(24, 24), ZIndex = 21, Parent = face })
	Ui.glyph(moon, "🌙", 18, 21)
	local nameX = x + 21
	local nameSize = Ui.fitSize(string.upper(spot.name), 20, W - nameX - 120, 14, Ui.TITLE_ENUM)
	local nameL = Ui.text({ Text = spot.name, TextSize = nameSize, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(nameX, mid - 14), Size = UDim2.new(1, -nameX - 120, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	nameL:SetAttribute("TitleFace", true)
	Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 44), ZIndex = 22, Parent = face }, "GO", "green", function()
		go(ctx, spot)
	end, 22)
	card = shadow
	RacewayHud.layout()
	Motion.pop(shadow)
	pcall(Sfx.notify)
	Juice.sparkles(face, { count = 8 })
	task.delay(Popup.SHOW_FOR, function()
		if shown == mine and card == shadow then
			closeCard()
		end
	end)
	return shadow
end

-- ---- Prizes -------------------------------------------------------------------------------------

-- Your car (the one DRIVE puts you in, else your first) for a prize's picture: its model id.
local function myCarModel(): string?
	local s = store.useGame.getState()
	local model = nil
	pcall(function()
		local uid = (require(script.Parent.Parent.GetIn) :: any).driveUid()
		for _, c in s.cars or {} do
			if c.uid == uid then
				model = c.model
			end
		end
	end)
	return model or (s.cars and s.cars[1] and s.cars[1].model)
end

-- A car picture on a pale card, with an optional swatch (a paint) or a glow under it (Owl Violet).
local function carCard(box: Frame, w: number, h: number, paint: string?, glow: string?, swatch: string?)
	local cw, chh = math.min(w, 380), h - 8
	local panel = Ui.new("Frame", { Name = "PrizeCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, chh), BackgroundColor3 = Ui.WHITE, ZIndex = 5, ClipsDescendants = true, Parent = box }, {
		Ui.corner(22),
		Ui.gradient(if glow then "#2a2350" else "#ffffff", if glow then "#120f26" else "#e9eef5"),
		Ui.stroke(4, Color3.fromHex("#ffd23f")),
	})
	local d = if swatch then math.floor(chh * 0.34) else 0
	if glow then
		-- The underglow's pool of light on the ground under the car: a soft violet oval.
		local pool = Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.72, 0), Size = UDim2.new(0.86, 0, 0.3, 0), BackgroundColor3 = Color3.fromHex(glow), ZIndex = 5, Parent = panel }, { Ui.round() })
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = pool
	end
	local model = myCarModel()
	if model then
		local vp = Thumb.new("Cars", model, UDim2.fromOffset(cw - (if swatch then d * 1.4 + 24 else 24), chh - 16), if paint then Color3.fromHex(paint) else nil, nil, Thumb.centre)
		vp.AnchorPoint = Vector2.new(1, 0.5)
		vp.Position = UDim2.new(1, -12, 0.5, 0)
		vp.ZIndex = 6
		vp.Parent = panel
	end
	if swatch then
		local sw = Ui.new("Frame", { Name = "Swatch", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, d * 0.5 + 16, 0.5, 0), Size = UDim2.fromOffset(d, d), BackgroundColor3 = Ui.WHITE, ZIndex = 7, Parent = panel }, {
			Ui.round(),
			Ui.stroke(4, Ui.WHITE),
		})
		-- (A chrome finish shines: a bright sweep across the colour, as the paint shop draws it.)
		local base = Color3.fromHex(swatch)
		local shine = base:Lerp(Color3.new(1, 1, 1), 0.7)
		local g = Instance.new("UIGradient")
		g.Rotation = 35
		g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, base), ColorSequenceKeypoint.new(0.42, shine), ColorSequenceKeypoint.new(0.58, base:Lerp(shine, 0.4)), ColorSequenceKeypoint.new(1, base) })
		g.Parent = sw
	end
end

-- What a rank's prize card shows (the previews use it too): the hero (the exact item) and tiles.
function Popup.prizeOf(n: number): (any?, { any })
	local r = AD.RANKS[n]
	if not r then
		return nil, {}
	end
	local p = r.prize
	local tiles: { any } = { { pic = "bucks", value = p.gems } }
	local hero = nil
	if p.title then
		hero = {
			name = "New Title",
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local cw, chh = math.min(w, 380), math.min(h - 16, 120)
				local plate = Ui.new("Frame", { Name = "TitlePlate", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, chh), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = box }, {
					Ui.corner(24),
					Ui.gradient("#1a2a4a", "#0b0f1c"),
					Ui.stroke(4, Color3.fromHex("#ffd23f")),
				})
				Ui.text({ Text = string.upper(p.title), TextSize = math.floor(chh * 0.42), Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), TextColor3 = CYAN, Stroke = 3, ZIndex = 6, Parent = plate })
				return nil
			end,
		}
	elseif p.glow then
		hero = {
			name = `{AD.GLOW.name} Underglow`,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				carCard(box, w, h, nil, AD.GLOW.color, nil)
				return nil
			end,
		}
	elseif p.paint then
		local paint = StoryData.paintById(p.paint)
		hero = {
			name = `{paint.name} Paint`,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				carCard(box, w, h, paint.color, nil, paint.color)
				return nil
			end,
		}
	elseif p.aura then
		hero = {
			name = `{RollOdds.AURA_NAMES[p.aura] or p.aura} Aura`,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local SecretPrize = require(script.Parent.SecretPrize) :: any
				local d = math.floor(math.min(w, h) * 0.86)
				local _, conn = SecretPrize.orb(box, p.aura, d, UDim2.fromScale(0.5, 0.5))
				return conn
			end,
		}
	end
	return hero, tiles
end

function Popup.prize(ctx: any, n: number, done: () -> ())
	local r = AD.RANKS[n]
	if not r then
		done()
		return nil
	end
	local hero, tiles = Popup.prizeOf(n)
	return Jackpot.show(ctx, {
		head = `Street Rep: {r.name}!`,
		banner = Jackpot.BANNER.blue,
		hero = hero,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

-- What Nova's prize card shows (the previews use it too): the Nocturne in its own paint on a pale
-- stage, the title and the gems beside it.
function Popup.novaOf(): (any, { any })
	local p = ADR.NOVA_PRIZE
	local model = p.car
	local name = ADR.CAR_NAME
	local color = ADR.NOVA.paint
	pcall(function()
		local def = (require(Game:WaitForChild("data")) :: any).carDef(model)
		if def then
			name = def.name or name
			color = (def.colors or {})[1] or color
		end
	end)
	local hero = {
		name = name,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local cw, chh = math.min(w, 420), h - 8
			local panel = Ui.new("Frame", { Name = "CarCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, chh), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = box }, {
				Ui.corner(22),
				Ui.gradient("#ffffff", "#e9eef5"),
				Ui.stroke(4, Color3.fromHex("#ffd23f")),
			})
			local vp = Thumb.new("Cars", model, UDim2.fromOffset(cw - 24, chh - 16), Color3.fromHex(color), nil, Thumb.centre)
			vp.AnchorPoint = Vector2.new(0.5, 0.5)
			vp.Position = UDim2.fromScale(0.5, 0.5)
			vp.ZIndex = 6
			vp.Parent = panel
			return nil
		end,
	}
	local tiles = {
		{ pic = "title", words = p.title, weight = 1.8 },
		{ pic = "bucks", value = p.gems },
	}
	return hero, tiles
end

function Popup.nova(ctx: any, done: () -> ())
	local hero, tiles = Popup.novaOf()
	return Jackpot.show(ctx, {
		head = "You beat Nova!",
		banner = Jackpot.BANNER.gold,
		hero = hero,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

-- ---- The Street Rep card (talk to Nova) ---------------------------------------------------------

-- The words for a rank's prize: "Owl Violet underglow", "Night Owl title".
local function prizeWords(p: any): string
	if p.title then
		return `"{p.title}" title`
	elseif p.glow then
		return `{AD.GLOW.name} underglow`
	elseif p.paint then
		return `{StoryData.paintById(p.paint).name} paint`
	elseif p.aura then
		return `{RollOdds.AURA_NAMES[p.aura] or p.aura} aura`
	end
	return ""
end

local repCard: Instance? = nil
function Popup.rep(ctx: any)
	if repCard and repCard.Parent then
		return
	end
	local rep = player:GetAttribute("AfterDarkRep")
	rep = if type(rep) == "number" then rep else 0
	local wins = player:GetAttribute("AfterDarkWins")
	wins = if type(wins) == "number" then wins else 0
	local n, nxt = AD.rankOf(rep)
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		repCard = nil
	end
	overlay = Kit.overlay(ctx, false, close)
	repCard = overlay
	local W, H = 460, 360
	local shadow, face = Ui.shadowed({ Name = "AfterDarkRep", ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = overlay }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#1a2a4a", "#0b0f1c").Parent = face
	local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
	StoryTalk.portrait("nova", face, 76, UDim2.fromOffset(20, 18), 46)
	Ui.text({ Text = "STREET REP", TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(112, 20), Size = UDim2.new(1, -132, 0, 26), TextColor3 = CYAN, Stroke = 1.5, ZIndex = 46, Parent = face })
	Ui.text({ Text = string.upper(AD.rankName(n)), TextSize = 44, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(112, 46), Size = UDim2.new(1, -132, 0, 50), TextColor3 = Color3.fromHex(AD.AMBER), Stroke = 3, Shadow = 4, ZIndex = 46, Parent = face })
	-- The bar to the next rank, with the Rep on it.
	local bar = Ui.new("Frame", { Position = UDim2.fromOffset(20, 112), Size = UDim2.new(1, -40, 0, 30), BackgroundColor3 = Color3.fromHex("#070a14"), ZIndex = 46, Parent = face }, { Ui.round() })
	local fill = Ui.new("Frame", { Size = UDim2.new(AD.rankFill(rep), 0, 1, 0), BackgroundColor3 = Color3.fromHex(AD.AMBER), ZIndex = 47, Parent = bar }, { Ui.round() })
	Ui.gradient("#ffe08a", "#f59f12").Parent = fill
	Ui.text({ Text = if nxt then `{Ui.commas(rep)} / {Ui.commas(nxt.rep)}` else `{Ui.commas(rep)} REP`, TextSize = 22, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.WHITE, Stroke = 2, ZIndex = 48, Parent = bar })
	if nxt then
		-- Next rank: its name and exactly what it pays.
		Ui.text({ Text = `NEXT: {string.upper(nxt.name)}`, TextSize = 20, Position = UDim2.fromOffset(0, 154), Size = UDim2.new(1, 0, 0, 24), TextColor3 = Color3.fromHex("#cfe0f0"), Stroke = 1.5, ZIndex = 46, Parent = face })
		local row = Ui.new("Frame", { Position = UDim2.fromOffset(20, 182), Size = UDim2.new(1, -40, 0, 48), BackgroundTransparency = 1, ZIndex = 46, Parent = face })
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), Parent = row })
		local gem = Ui.new("Frame", { Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, LayoutOrder = 1, Parent = row })
		RewardPic.draw("bucks", "💎", gem, 40, UDim2.fromScale(0.5, 0.5), 47)
		local gw = Ui.textWidth(Ui.commas(nxt.prize.gems), 28) + 8
		Ui.text({ Text = Ui.commas(nxt.prize.gems), TextSize = 28, Size = UDim2.fromOffset(gw, 40), TextColor3 = Ui.WHITE, Stroke = 2, LayoutOrder = 2, ZIndex = 47, Parent = row })
		local words = `+ {prizeWords(nxt.prize)}`
		Ui.text({ Text = words, TextSize = 24, Size = UDim2.fromOffset(Ui.textWidth(words, 24) + 8, 40), TextColor3 = CYAN, Stroke = 2, LayoutOrder = 3, ZIndex = 47, Parent = row })
	else
		Ui.text({ Text = "Top rank! The Night Owls fear you.", TextSize = 22, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 170), Size = UDim2.new(1, -40, 0, 30), TextColor3 = Color3.fromHex("#cfe0f0"), ZIndex = 46, Parent = face })
	end
	-- Tonight's paid wins.
	local paid = math.min(wins, AD.PAID_A_NIGHT)
	Ui.text({ Text = `Paid drift wins tonight: {paid} of {AD.PAID_A_NIGHT}`, TextSize = 18, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 236), Size = UDim2.new(1, -40, 0, 24), TextColor3 = Color3.fromHex("#ffd23f"), ZIndex = 46, Parent = face })
	-- Who you race next from the box (shared/AfterDarkRace: the Owls in order, then Nova).
	local up = player:GetAttribute("AfterDarkUp")
	local rv = ADR.RIVALS[if type(up) == "number" then up else 1]
	local beat = player:GetAttribute("AfterDarkBeat")
	local nextWords = if rv.id == "nova" and player:GetAttribute("AfterDarkNova") ~= true
		then `Next race: NOVA, for the {ADR.CAR_NAME}!`
		else `Next race: {string.upper(rv.name)}`
	if type(beat) == "number" and beat < #AD.OWLS then
		nextWords = `{nextWords}  ({beat} of {#AD.OWLS} Owls beaten)`
	end
	Ui.text({ Text = nextWords, TextSize = 18, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 262), Size = UDim2.new(1, -40, 0, 24), TextColor3 = CYAN, ZIndex = 46, Parent = face })
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(150, 44), ZIndex = 47, Parent = face }, "OK", "green", close, 22)
	Motion.pop(shadow)
	pcall(Sfx.notify)
end

-- ---- In the game ---------------------------------------------------------------------------------

function Popup.start(ctx: any)
	local root = ctx.gui and ctx.gui:FindFirstChild("Root") or ctx.gui
	local began = os.clock()
	local carded: { [number]: boolean } = {}
	local arrived: { [number]: boolean } = {}

	meet().onNova = function()
		if not Kit.menuOpen(ctx) and not RaceLock.active() then
			Popup.rep(ctx)
		end
	end
	local Battle = require(script.Parent.Parent.AfterDarkBattle) :: any
	local Race = require(script.Parent.Parent.AfterDarkRace) :: any
	Race.onNova = function()
		Kit.push(ctx, "afterDarkNova", 7, function(done)
			Juice.celebrate(3)
			Popup.nova(ctx, done)
		end, function()
			local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
			return not StoryTalk.showing() and not Picking.active() and not Kit.menuOpen(ctx) and not RaceLock.active() and not Battle.active() and not Race.active()
		end)
	end
	Battle.onRank = function(n: number)
		Kit.push(ctx, `afterDarkRank:{n}`, 6, function(done)
			Juice.celebrate(2)
			Popup.prize(ctx, n, done)
		end, function()
			local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
			return not StoryTalk.showing() and not Picking.active() and not Kit.menuOpen(ctx) and not RaceLock.active() and not Battle.active() and not Race.active()
		end)
	end

	task.spawn(function()
		while true do
			task.wait(2)
			local ok, err = pcall(function()
				local s = store.useGame.getState()
				if s.level == nil or (s.tutorial or 99) < 99 or s.visiting then
					return
				end
				local now = workspace:GetServerTimeNow() * 1000
				local open, spot, _, left = meet().state(now)
				local night = AD.nightOf(now + left * 1000)
				local at = rootPos()
				if not open then
					closeCard()
					clearGps()
					return
				end
				local d = if at then Vector2.new(at.X - spot.x, at.Z - spot.z).Magnitude else math.huge
				-- Arriving: the title, and Nova's hello the first time ever.
				if at and AD.at(spot, at.X, at.Z) and math.abs(at.Y - spot.y) < 30 then
					closeCard()
					clearGps()
					if not arrived[night] then
						arrived[night] = true
						local PlaceBanner = require(script.Parent.Parent.PlaceBanner) :: any
						PlaceBanner.show(AD.NAME, "The Night Owls' street meet", "🌙")
						if player:GetAttribute("AfterDarkHello") ~= true then
							task.delay(3.5, function()
								local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
								StoryTalk.play(AD.HELLO, function()
									local rem = ReplicatedStorage:FindFirstChild("Cartopia")
									local e = rem and rem:FindFirstChild("AfterDark") :: RemoteEvent?
									if e then
										e:FireServer("hello")
									end
								end)
							end)
						end
					end
					return
				end
				-- The card: once a night, away from the meet.
				if carded[night] or card or os.clock() - began < Popup.FIRST_AFTER then
					return
				end
				if d < spot.reach + Popup.AWAY or Battle.active() or Race.active() then
					return
				end
				if player:GetAttribute("NeedsPlot") == true or RaceLock.active() or Picking.active() or Kit.menuOpen(ctx) or Kit.showing() or player:GetAttribute("Racing") == true then
					return
				end
				carded[night] = true
				-- (Its turn in the main screen's one spot: client/Notices.)
				Notices.card("afterdark", function()
					return Popup.card(root, ctx, spot)
				end, { rank = 2 })
			end)
			if not ok then
				warn("AfterDark card:", err)
			end
		end
	end)
end

return Popup
