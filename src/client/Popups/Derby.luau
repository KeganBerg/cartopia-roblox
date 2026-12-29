--!strict
-- Scrapyard Bowl's cards (shared/Derby, shared/DerbyRules; the matches on this screen: client/Derby):
--   * the DERBY STARTING card in the top-centre stack ("DerbyCard", client/RacewayHud.layout): a
--     match is filling up (someone's on the pad), GO warps you to the pits (server "place:derby").
--     At most once in 10 minutes, after the tutorial, away from the bowl, never over a menu, a race,
--     a job, a story mission or a chase. No HUD button of its own.
--   * arriving: the SCRAPYARD BOWL arrival title (client/PlaceBanner, from shared/Places), and the
--     first time ever, Crash Callahan's rules card (once seen, server/Derby remembers).
--   * talking to Crash Callahan (E): the rules card again: what to do, what you win, and your
--     number (1 to 99) and car (sedan, wagon, pickup, hatch) for your next match. Its 🏆 opens
--     DERBY GOALS: each career milestone, how far you are, and exactly what it gives.
--   * a milestone reached (server/Derby): its prize card, after the match's result card.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DerbyData = require(Shared:WaitForChild("Derby")) :: any
local Rules = require(Shared:WaitForChild("DerbyRules")) :: any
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
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Kit = require(script.Parent.Kit) :: any
local Jackpot = require(script.Parent.Jackpot) :: any
local data = require(Game:WaitForChild("data")) :: any

local Popup = {}

Popup.CARD_W = 420
Popup.CARD_H = 92
Popup.SHOW_FOR = 12
Popup.EVERY = 600 -- seconds between DERBY STARTING cards
Popup.FIRST_AFTER = 60
Popup.AWAY = 700 -- studs from the bowl: nearer than this, no card (you're there)

local AMBER = Color3.fromHex("#ffb300")
local RUST = { "#4a3428", "#1d1410" }
local player = Players.LocalPlayer
local INK = Color3.fromHex("#1b1b1b")
local seq = 0

local function client(): any
	return require(script.Parent.Parent.Derby) :: any
end

local function rootPos(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.CFrame.Position
end

-- ---- DERBY STARTING ----------------------------------------------------------------------------

local card: Frame? = nil
local shown = 0

local function closeCard()
	if card then
		local c = card
		card = nil
		c.Name = "DerbyCardOut"
		Motion.out(c)
		RacewayHud.layout()
	end
end

-- A small drawn derby car for the cards: a box body in amber with a cage and a number board.
local function badge(parent: Instance, size: number, at: UDim2, z: number): Frame
	local f = Ui.new("Frame", { Name = "DerbyBadge", AnchorPoint = Vector2.new(0, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#2a1d16"), ZIndex = z, Parent = parent }, { Ui.corner(math.floor(size * 0.24)), Ui.stroke(2.5, AMBER) })
	Ui.gradient("#5a3c2c", "#1d1410").Parent = f
	Ui.text({ Text = "💥", TextSize = math.floor(size * 0.6), Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = f })
	return f
end

function Popup.card(root: Instance): Frame?
	if card then
		card:Destroy()
		card = nil
	end
	shown += 1
	local mine = shown
	local W, H = Popup.CARD_W, Popup.CARD_H
	local shadow, face = Ui.shadowed({ Name = "DerbyCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	badge(face, H - 24, UDim2.new(0, 12, 0.5, 0), 21)
	local x = H - 2
	Ui.text({ Text = "DERBY STARTING", TextSize = 24, TextColor3 = AMBER, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 10), Size = UDim2.new(1, -x - 120, 0, 30), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	local sub = Ui.text({ Text = DerbyData.NAME, TextSize = 20, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 46), Size = UDim2.new(1, -x - 120, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 14, Parent = sub })
	Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 44), ZIndex = 22, Parent = face }, "GO", "green", function()
		closeCard()
		pcall(Sfx.click)
		local Warp = require(script.Parent.Warp) :: any
		Warp.go("place:derby", DerbyData.NAME)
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

-- ---- Crash Callahan's card ----------------------------------------------------------------------

-- The four kinds as small drawn side views (a picture, not words alone).
local KIND_LOOK = {
	sedan = { body = { 0.08, 0.5, 0.84, 0.26 }, cab = { 0.3, 0.26, 0.38, 0.26 } },
	wagon = { body = { 0.08, 0.5, 0.84, 0.26 }, cab = { 0.3, 0.26, 0.56, 0.26 } },
	pickup = { body = { 0.08, 0.5, 0.84, 0.26 }, cab = { 0.22, 0.24, 0.3, 0.28 } },
	hatch = { body = { 0.14, 0.5, 0.72, 0.26 }, cab = { 0.3, 0.26, 0.44, 0.26 } },
}

local function kindPic(parent: Instance, kind: string, colour: Color3, z: number)
	local lk = KIND_LOOK[kind] or KIND_LOOK.sedan
	local function bit(r: { number }, c: Color3, round: number)
		Ui.new("Frame", { Position = UDim2.fromScale(r[1], r[2]), Size = UDim2.fromScale(r[3], r[4]), BackgroundColor3 = c, ZIndex = z, Parent = parent }, { Ui.corner(round) })
	end
	bit(lk.cab, colour:Lerp(Color3.new(0, 0, 0), 0.15), 6)
	bit({ lk.cab[1] + 0.04, lk.cab[2] + 0.05, lk.cab[3] - 0.08, lk.cab[4] - 0.06 }, Color3.fromHex("#9fd3ff"), 4)
	bit(lk.body, colour, 6)
	for _, wx in { 0.24, 0.76 } do
		local w = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(wx, 0.78), Size = UDim2.fromScale(0.2, 0.3), BackgroundColor3 = Color3.fromHex("#1b1b1b"), ZIndex = z + 1, Parent = parent }, { Ui.round(), Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }) })
		local _ = w
	end
end

-- Your loaner's paint: your car's (server/Derby paints it the same).
local function paint(): string
	local s = store.useGame.getState()
	local col = nil
	pcall(function()
		local uid = (require(script.Parent.Parent.GetIn) :: any).driveUid()
		for _, c in s.cars or {} do
			if c.uid == uid then
				col = c.color
			end
		end
	end)
	col = col or (s.cars and s.cars[1] and s.cars[1].color)
	return if type(col) == "string" and string.match(col, "^#%x%x%x%x%x%x$") then col else "#e53935"
end

local talkCard: Instance? = nil
local closeTalk: (() -> ())? = nil
function Popup.callahan(ctx: any, first: boolean?)
	if talkCard and talkCard.Parent then
		return
	end
	local number = tonumber(player:GetAttribute("DerbyNumber")) or Rules.defaultNumber(player.UserId)
	local kind = tostring(player:GetAttribute("DerbyKind") or Rules.defaultKind(player.UserId))
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		talkCard, closeTalk = nil, nil
		client().send({ op = "pick", number = number, kind = kind, seen = first or nil })
	end
	overlay = Kit.overlay(ctx, false, close)
	talkCard, closeTalk = overlay, close
	local W, H = 460, 456
	local shadow, face = Ui.shadowed({ Name = "DerbyRules", ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = overlay }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient(RUST[1], RUST[2]).Parent = face
	Ui.text({ Text = "CRASH CALLAHAN", TextSize = 20, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 24), TextColor3 = AMBER, Stroke = 1.5, ZIndex = 46, Parent = face })
	Ui.text({ Text = "DEMOLITION DERBY", TextSize = 38, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 44), TextColor3 = Ui.WHITE, Stroke = 3, Shadow = 4, ZIndex = 46, Parent = face })
	-- The rules, three lines with a picture each.
	local lines = {
		{ "🟧", "Drive onto the glowing pad to join" },
		{ "💥", "Ram the others. Doors hurt most!" },
		{ "🏆", "Last car running wins" },
	}
	for i, l in lines do
		local y = 88 + (i - 1) * 34
		Ui.text({ Text = l[1], TextSize = 24, Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(30, 30), ZIndex = 46, Parent = face })
		Ui.text({ Text = l[2], TextSize = 20, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(66, y), Size = UDim2.new(1, -90, 0, 30), TextColor3 = Ui.WHITE, ZIndex = 46, Parent = face })
	end
	-- What a win pays, exactly.
	local winRow = Ui.new("Frame", { Position = UDim2.fromOffset(20, 194), Size = UDim2.new(1, -40, 0, 40), BackgroundTransparency = 1, ZIndex = 46, Parent = face })
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), Parent = winRow })
	local W1 = Rules.PAY.win
	local function amount(kindPicName: string, v: number, order: number, colour: string)
		local pic = Ui.new("Frame", { Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 47, Parent = winRow })
		RewardPic.draw(kindPicName, if kindPicName == "coin" then "💰" else "💎", pic, 32, UDim2.fromScale(0.5, 0.5), 47)
		local s = Ui.commas(v)
		Ui.text({ Text = s, TextSize = 26, Size = UDim2.fromOffset(Ui.textWidth(s, 26) + 12, 36), TextColor3 = Color3.fromHex(colour), Stroke = 2, LayoutOrder = order + 1, ZIndex = 47, Parent = winRow })
	end
	local winWord = "WIN"
	Ui.text({ Text = winWord, TextSize = 24, Size = UDim2.fromOffset(Ui.textWidth(winWord, 24) + 10, 36), TextColor3 = AMBER, Stroke = 2, LayoutOrder = 0, ZIndex = 47, Parent = winRow })
	amount("coin", W1.coins, 1, "#ffd23f")
	local xp = `+{W1.xp} XP`
	Ui.text({ Text = xp, TextSize = 26, Size = UDim2.fromOffset(Ui.textWidth(xp, 26) + 12, 36), TextColor3 = Color3.fromHex("#9ff0ff"), Stroke = 2, LayoutOrder = 3, ZIndex = 47, Parent = winRow })
	amount("bucks", W1.gems, 4, "#ffffff")
	local wreckLine = `Every car you wreck: 💰 {Ui.commas(Rules.PAY.wreckCrew.coins)} or more`
	Ui.text({ Text = wreckLine, TextSize = 17, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 236), Size = UDim2.new(1, -40, 0, 22), TextColor3 = Color3.fromHex("#ffd23f"), ZIndex = 46, Parent = face })
	-- Your number and car.
	local pickY = 270
	local numBox = Ui.new("Frame", { Position = UDim2.fromOffset(24, pickY), Size = UDim2.fromOffset(150, 110), BackgroundColor3 = Color3.fromHex("#000000"), BackgroundTransparency = 0.55, ZIndex = 46, Parent = face }, { Ui.corner(16) })
	Ui.text({ Text = "NUMBER", TextSize = 16, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 20), TextColor3 = AMBER, Stroke = 1.2, ZIndex = 47, Parent = numBox })
	local disc = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 66), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = Ui.WHITE, ZIndex = 47, Parent = numBox }, { Ui.round(), Ui.stroke(3, Color3.fromHex("#212121")) })
	local numL = Ui.text({ Text = tostring(number), TextSize = 28, Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromHex("#212121"), ZIndex = 48, Parent = disc })
	local redraw: () -> () = function() end
	local function stepNum(d: number)
		number = ((number - 1 + d) % 99) + 1
		numL.Text = tostring(number)
		pcall(Sfx.tab)
		redraw()
	end
	Ui.buy({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0, 66), Size = UDim2.fromOffset(34, 40), ZIndex = 48, Parent = numBox }, "<", "navy", function()
		stepNum(-1)
	end, 20)
	Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0, 66), Size = UDim2.fromOffset(34, 40), ZIndex = 48, Parent = numBox }, ">", "navy", function()
		stepNum(1)
	end, 20)
	local kindBox = Ui.new("Frame", { Position = UDim2.fromOffset(186, pickY), Size = UDim2.new(1, -210, 0, 110), BackgroundColor3 = Color3.fromHex("#000000"), BackgroundTransparency = 0.55, ClipsDescendants = true, ZIndex = 46, Parent = face }, { Ui.corner(16) })
	local kindL = Ui.text({ Text = string.upper(Rules.KIND_NAMES[kind] or kind), TextSize = 16, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 20), TextColor3 = AMBER, Stroke = 1.2, ZIndex = 47, Parent = kindBox })
	local picBox = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 66), Size = UDim2.new(1, -96, 0, 78), BackgroundTransparency = 1, ZIndex = 47, Parent = kindBox })
	local function drawKind()
		for _, ch in picBox:GetChildren() do
			ch:Destroy()
		end
		-- The derby car itself (client/DerbyCars) in your paint with your number, turned to show
		-- its front corner; the drawn side view if it can't be built.
		local ok = pcall(function()
			local DerbyCars = require(script.Parent.Parent.DerbyCars) :: any
			local vp = Instance.new("ViewportFrame")
			vp.Name = "KindPicture"
			vp.Size = UDim2.fromScale(1, 1)
			vp.BackgroundTransparency = 1
			vp.Ambient = Color3.fromHex("#b8b8b8")
			vp.LightColor = Color3.new(1, 1, 1)
			vp.LightDirection = Vector3.new(-0.5, -1, -0.4)
			vp.ZIndex = 47
			local car = DerbyCars.build({ id = "pick", kind = kind, color = paint(), number = number, driver = "#263238" }, CFrame.new(), vp)
			local cam = Instance.new("Camera")
			cam.Parent = vp
			vp.CurrentCamera = cam
			-- (On its own floor, never hanging in the air: client/CarStand.)
			local CarStand = require(script.Parent.Parent.CarStand) :: any
			CarStand.put(vp, picBox, { aspect = 1.7, fill = 0.74, left = true, slot = true })
			-- (Its shapes may still be on their way: drawn again once they're in.)
			if car.rough then
				local shown = kind
				task.spawn(function()
					while vp.Parent and not DerbyCars.ready(shown) do
						task.wait(0.5)
					end
					if vp.Parent then
						redraw()
					end
				end)
			end
		end)
		if not ok then
			for _, ch in picBox:GetChildren() do
				ch:Destroy()
			end
			kindPic(picBox, kind, AMBER, 48)
		end
		kindL.Text = string.upper(Rules.KIND_NAMES[kind] or kind)
	end
	drawKind()
	redraw = drawKind
	local function stepKind(d: number)
		local i = table.find(Rules.KINDS, kind) or 1
		kind = Rules.KINDS[((i - 1 + d) % #Rules.KINDS) + 1]
		drawKind()
		pcall(Sfx.tab)
	end
	Ui.buy({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0, 66), Size = UDim2.fromOffset(34, 40), ZIndex = 48, Parent = kindBox }, "<", "navy", function()
		stepKind(-1)
	end, 20)
	Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0, 66), Size = UDim2.fromOffset(34, 40), ZIndex = 48, Parent = kindBox }, ">", "navy", function()
		stepKind(1)
	end, 20)
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(170, 44), ZIndex = 47, Parent = face }, "GOT IT", "green", close, 22)
	-- 🏆: the derby goals (career milestones) and how far you are.
	Ui.button({ Name = "Goals", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(48, 48), ZIndex = 47, Parent = face }, "white", function()
		close()
		task.delay(0.25, function()
			Popup.goals(ctx)
		end)
	end, { text = "🏆", textSize = 24, radius = 14, stroke = 2.5 })
	Motion.pop(shadow)
	pcall(Sfx.notify)
end

-- ---- Career milestones (shared/DerbyRules.MILESTONES) ---------------------------------------------

-- Their career as server/Derby last showed it (player attributes).
local function career(): any
	return Rules.career({ wins = player:GetAttribute("DerbyWins"), wrecks = player:GetAttribute("DerbyWrecks"), ms = player:GetAttribute("DerbyMs") })
end

-- A car really in the game data (data.carDef stands in a "Coming Soon" car for any other id): the
-- Ironjaw, once a publish has drawn it in.
local function realCar(id: string?): any
	if not id then
		return nil
	end
	for _, c in data.CARS do
		if c.id == id then
			return c
		end
	end
	return nil
end

local MILESTONE_HEAD = { demolisher = "25 wrecks!", lastone = "10 derby wins!", sparks = "50 derby wins!", legend = "100 derby wins!" }

local function auraHero(id: string): any
	local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
	local t = RollOdds.tierOf(id, "auras")
	return {
		name = `{RollOdds.AURA_NAMES[id] or id} Aura{if t and t.luck then ` (x{t.luck} luck)` else ""}`,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			local _, conn = SecretPrize.orb(box, id, math.min(w, h) - 30, UDim2.fromScale(0.5, 0.5))
			return conn
		end,
	}
end

-- A milestone's card: exactly what it gives. The title as a tile (as it shows over your head), the
-- gems as the hero, or the aura's orb, or the Ironjaw itself.
function Popup.milestoneCard(ctx: any, key: string, done: () -> ()): Instance?
	local m: any = nil
	for _, x in Rules.MILESTONES do
		if x.key == key then
			m = x
		end
	end
	if not m then
		done()
		return nil
	end
	local tiles: { any } = {}
	if m.title then
		table.insert(tiles, { pic = "title", words = m.title, weight = 1.8 })
	end
	local car = if realCar(m.car) then m.car else nil
	local hero = if m.aura then auraHero(m.aura) else nil
	if car or hero then
		table.insert(tiles, { pic = "bucks", value = m.gems })
	end
	return Jackpot.show(ctx, {
		head = MILESTONE_HEAD[m.key] or "Milestone!",
		banner = Jackpot.BANNER.gold,
		hero = hero,
		cars = if car then { car } else nil,
		gems = if hero == nil and car == nil then m.gems else nil,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function Popup.milestone(ctx: any, key: string)
	seq += 1
	Kit.push(ctx, `derby:ms:{key}:{seq}`, 4, function(done)
		Juice.celebrate(2)
		Popup.milestoneCard(ctx, key, done)
	end, function(): boolean
		return not Picking.active() and not Kit.menuOpen(ctx) and player:GetAttribute("InDerby") ~= true
	end)
end

-- DERBY GOALS: each milestone, how far you are, and exactly what it gives.
local goalsCard: Instance? = nil
function Popup.goals(ctx: any)
	if goalsCard and goalsCard.Parent then
		return
	end
	local rec = career()
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		goalsCard = nil
	end
	overlay = Kit.overlay(ctx, false, close)
	goalsCard = overlay
	local ROW = 84
	local W, H = 520, 96 + #Rules.MILESTONES * (ROW + 8) + 66
	local shadow, face = Ui.shadowed({ Name = "DerbyGoals", ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = overlay }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient(RUST[1], RUST[2]).Parent = face
	Ui.text({ Text = "DERBY GOALS", TextSize = 36, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 40), TextColor3 = AMBER, Stroke = 3, Shadow = 3, ZIndex = 46, Parent = face })
	local stats = `🏁 {rec.wins} wins   💥 {rec.wrecks} wrecks`
	Ui.text({ Text = stats, TextSize = 18, Body = true, Weight = "heavy", Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 24), TextColor3 = Ui.WHITE, ZIndex = 46, Parent = face })
	local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
	for i, m in Rules.MILESTONES do
		local y = 92 + (i - 1) * (ROW + 8)
		local have, need = Rules.goal(rec, m)
		local got = bit32.band(rec.ms, m.bit) ~= 0
		local row = Ui.new("Frame", { Name = m.key, Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, ROW), BackgroundColor3 = Color3.fromHex("#140d09"), BackgroundTransparency = 0.25, ZIndex = 46, Parent = face }, { Ui.corner(16), Ui.stroke(1.5, Color3.fromHex(if got then "#ffd23f" else "#c9a27e"), if got then 0.1 else 0.6) })
		local tile = Ui.new("Frame", { Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(ROW - 18, ROW - 18), BackgroundColor3 = Color3.fromHex("#ffb300"), ZIndex = 47, Parent = row }, { Ui.corner(12), Ui.stroke(2, INK) })
		Ui.text({ Text = m.icon, TextSize = 32, Size = UDim2.fromScale(1, 1), ZIndex = 48, Parent = tile })
		local wl = Ui.text({ Text = string.upper(m.words), TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(ROW + 2, 8), Size = UDim2.new(1, -ROW - 170, 0, 26), Stroke = 2, TextScaled = true, ZIndex = 47, Parent = row })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 12, Parent = wl })
		-- How far: a bar with "7/10" on it, or DONE.
		local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(ROW + 2, 44), Size = UDim2.new(1, -ROW - 170, 0, 26), BackgroundColor3 = Color3.fromHex("#0a0604"), ZIndex = 47, Parent = row }, { Ui.corner(13), Ui.stroke(1.5, INK) })
		Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(have / need, 0, 1), 1), BackgroundColor3 = Color3.fromHex(if got then "#ffd23f" else "#4fd08a"), ZIndex = 48, Parent = bar }, { Ui.corner(13) }), 26)
		Ui.text({ Text = if got then "DONE" else `{have}/{need}`, TextSize = 18, Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 49, Parent = bar })
		-- The prize, exactly: the Ironjaw itself, the aura's orb, or the title; the gems under it.
		local prize = Ui.new("Frame", { Name = "Prize", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(152, ROW - 12), BackgroundColor3 = Color3.fromHex("#3a2a20"), ZIndex = 47, Parent = row }, { Ui.corner(12) })
		local top = Ui.new("Frame", { Name = "What", Size = UDim2.new(1, 0, 0, ROW - 40), BackgroundTransparency = 1, ZIndex = 48, Parent = prize })
		-- (A picture on the left when there is one, its name beside it.)
		local def = realCar(m.car)
		local picW = 0
		if def then
			local Thumb = require(script.Parent.Parent.Thumb) :: any
			local pic = Thumb.car(m.car, UDim2.fromOffset(70, ROW - 40), { color = (def.colors or { "#b71c1c" })[1], finish = "gloss", stripe = false })
			pic.ZIndex = 49
			pic.Parent = top
			picW = 70
		elseif m.aura then
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			SecretPrize.orb(top, m.aura, ROW - 50, UDim2.fromOffset(24, (ROW - 40) / 2 + 2))
			picW = 46
		end
		local name = if m.car then "Ironjaw" elseif m.aura then (RollOdds.AURA_NAMES[m.aura] or m.aura) else m.title
		local tl = Ui.text({ Text = string.upper(name), TextSize = 17, Position = UDim2.fromOffset(picW + 4, 2), Size = UDim2.new(1, -picW - 10, 1, -2), TextColor3 = Color3.fromHex("#ffd27a"), Stroke = 2, TextScaled = true, TextWrapped = true, ZIndex = 49, Parent = top })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 10, Parent = tl })
		Ui.text({ Text = `💎 {m.gems}`, TextSize = 18, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 24), Stroke = 2, ZIndex = 49, Parent = prize })
	end
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(150, 44), ZIndex = 47, Parent = face }, "OK", "green", close, 22)
	local room = ctx.gui and ctx.gui:IsA("GuiObject") and (ctx.gui :: GuiObject).Size or nil
	if room and room.Y.Offset > 0 then
		local sc = math.min(1, (room.Y.Offset - 24) / H, (room.X.Offset - 24) / W)
		if sc < 1 then
			Ui.new("UIScale", { Scale = sc, Parent = shadow })
		end
	end
	Motion.pop(shadow)
	pcall(Sfx.notify)
end

function Popup.start(ctx: any)
	local root = ctx.gui and ctx.gui:FindFirstChild("Root") or ctx.gui
	local began = os.clock()
	local lastCard = -math.huge
	local arrived = false
	local life = require(script.Parent.Parent.DerbyLife) :: any
	local Derby = client()
	Derby.start()
	life.start()
	Derby.onMilestone = function(key: string)
		Popup.milestone(ctx, key)
	end
	life.onCallahan = function()
		if not Kit.menuOpen(ctx) and not RaceLock.active() then
			Popup.callahan(ctx, player:GetAttribute("DerbySeen") ~= true)
		end
	end
	task.spawn(function()
		while true do
			task.wait(2)
			local ok, err = pcall(function()
				local s = store.useGame.getState()
				if s.level == nil or (s.tutorial or 99) < 99 or s.visiting then
					return
				end
				local at = rootPos()
				local d = if at then Vector2.new(at.X - DerbyData.CX, at.Z - DerbyData.CZ).Magnitude else math.huge
				if at and DerbyData.covers(at.X, at.Z, 0) then
					closeCard()
					-- The first time ever: Callahan's rules card, a moment after the arrival title.
					if not arrived then
						arrived = true
						if player:GetAttribute("DerbySeen") ~= true then
							task.delay(3.5, function()
								local p = rootPos()
								if p and DerbyData.covers(p.X, p.Z, 0) and not Kit.menuOpen(ctx) and not RaceLock.active() and not Derby.inMatch() then
									Popup.callahan(ctx, true)
								end
							end)
						end
					end
					return
				end
				arrived = false
				-- (Left the bowl, by warp say, with the rules still up.)
				if at and closeTalk then
					closeTalk()
				end
				local m = ReplicatedStorage:FindFirstChild("DerbyMatch")
				local ph = m and m:GetAttribute("Phase")
				if ph ~= "lobby" then
					closeCard()
					return
				end
				if card or os.clock() - began < Popup.FIRST_AFTER or os.clock() - lastCard < Popup.EVERY or d < Popup.AWAY then
					return
				end
				if player:GetAttribute("NeedsPlot") == true or RaceLock.active() or Picking.active() or Kit.menuOpen(ctx) or Kit.showing() or player:GetAttribute("Racing") == true then
					return
				end
				-- (Not in a job, a heist or a chase; story races hold RaceLock.)
				if player:GetAttribute("JobKind") ~= nil or player:GetAttribute("TaxiJob") ~= nil or player:GetAttribute("Heist") ~= nil or player:GetAttribute("Wanted") ~= nil then
					return
				end
				local cars = m and m:FindFirstChild("Cars")
				local drivers = 0
				if cars then
					for _, c in cars:GetChildren() do
						if (tonumber(c:GetAttribute("Player")) or 0) > 0 then
							drivers += 1
						end
					end
				end
				if drivers == 0 or drivers >= Rules.CARS then
					return
				end
				lastCard = os.clock()
				-- (Its turn in the main screen's one spot: client/Notices.)
				Notices.card("derby", function()
					return Popup.card(root)
				end, { rank = 2 })
			end)
			if not ok then
				warn("Derby card:", err)
			end
		end
	end)
end

return Popup
