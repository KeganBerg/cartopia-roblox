--!strict
-- The story's cards (shared/Story "Velora Nights"):
--   * the STORY card in the top-centre stack ("StoryCard", client/RacewayHud.layout): the face of
--     whoever has the next mission, "STORY", the mission's name and GO. Once a session for each
--     mission not yet begun, after the tutorial, away from its giver, never over a menu or a race.
--     GO warps to Velora City (once it's been found) and draws the GPS line to the giver
--     (client/Story.guide). No HUD button of its own (Kegan: fewer HUD buttons).
--   * a chapter's prize card (Popups/Jackpot) as its last mission's lines end: exactly what it
--     gave (Chapter 1: your car in Cruz Orange, the coins and gems).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryData = require(Shared:WaitForChild("Story")) :: any
local StoryRace = require(Shared:WaitForChild("StoryRace")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Jobs = require(Shared:WaitForChild("Jobs")) :: any
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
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
local Kit = require(script.Parent.Kit) :: any
local Jackpot = require(script.Parent.Jackpot) :: any

local Story = {}

Story.CARD_W = 420
Story.CARD_H = 92
Story.SHOW_FOR = 12
Story.FIRST_AFTER = 75 -- seconds into a session before the first STORY card
Story.AWAY = 260 -- studs: nearer the giver than this, no card (they're right there)

local player = Players.LocalPlayer

local function progressNow(): { [string]: number }
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)
end

local card: Frame? = nil
local shown = 0

local function closeCard()
	if card then
		local c = card
		card = nil
		c.Name = "StoryCardOut"
		Motion.out(c)
		RacewayHud.layout()
	end
end

-- Whether Velora City's been found (server/Prefs: FoundPlaces), so Warp can take you there.
local function meridianFound(): boolean
	local raw = player:GetAttribute("FoundPlaces")
	if type(raw) ~= "string" then
		return false
	end
	local ok, list = pcall(function()
		return game:GetService("HttpService"):JSONDecode(raw)
	end)
	return ok and type(list) == "table" and table.find(list, "meridian") ~= nil
end

local function go(ctx: any, q: any?)
	closeCard()
	pcall(Sfx.click)
	-- (A race out of the city's streets: GO puts you in your car at its start, shared/StoryRace
	-- where: the Raceway's pit lane, the Old Road short of Hollow Peak Tunnel.)
	local race = q and q.race and StoryRace.byId[q.race]
	local where = race and race.where
	if where then
		local Warp = require(script.Parent.Warp) :: any
		Warp.go(if where == "raceway" then "raceway" else "secret:tunnel", race.name)
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local inCity = root ~= nil and Jobs.cityAt(root.Position.X, root.Position.Z) == "meridian"
	if not inCity and meridianFound() then
		local Warp = require(script.Parent.Warp) :: any
		Warp.go("place:meridian", "Velora City")
	elseif not inCity and ctx and ctx.toast then
		ctx.toast("⭐ Drive the highway to Velora City, then follow the violet line")
	end
	pcall(function()
		(require(script.Parent.Parent.Story) :: any).guide()
	end)
end

-- The STORY card for mission q.
function Story.card(root: Instance, ctx: any, q: any): Frame?
	if card then
		card:Destroy()
		card = nil
	end
	shown += 1
	local mine = shown
	local W, H = Story.CARD_W, Story.CARD_H
	local shadow, face = Ui.shadowed({ Name = "StoryCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
	StoryTalk.portrait(q.giver.cast, face, H - 24, UDim2.fromOffset(12, 12), 21)
	local x = H - 2
	Ui.text({ Text = "STORY", TextSize = 24, TextColor3 = Color3.fromHex(StoryData.STAR), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 10), Size = UDim2.new(1, -x - 120, 0, 30), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	local nameL = Ui.text({ Text = q.name, TextSize = 20, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 46), Size = UDim2.new(1, -x - 120, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 14, Parent = nameL })
	Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 44), ZIndex = 22, Parent = face }, "GO", "green", function()
		go(ctx, q)
	end, 22)
	card = shadow
	RacewayHud.layout()
	Motion.pop(shadow)
	pcall(Sfx.notify)
	Juice.sparkles(face, { count = 8 })
	task.delay(Story.SHOW_FOR, function()
		if shown == mine and card == shadow then
			closeCard()
		end
	end)
	return shadow
end

-- What a chapter's prize card shows (the tests and the previews use it too): the hero, the tiles.
function Story.prizeOf(n: number, level: number): (any?, { any })
	local ch = StoryData.CHAPTERS[n]
	if not ch then
		return nil, {}
	end
	local last = nil
	for _, q in StoryData.quests() do
		if q.story.chapter == n then
			last = q
		end
	end
	-- (The last mission's own pay comes with the chapter's: one coins tile with both.)
	local pay = if last then Quests.reward(last, level).coins else 0
	local tiles: { any } = {}
	-- (A title with nothing bigger is the card's hero; else a wide tile.)
	local titleHero = ch.prize.title ~= nil and not (ch.prize.paint or ch.prize.aura or ch.prize.car)
	if ch.prize.title and not titleHero then
		table.insert(tiles, { pic = "title", words = ch.prize.title, weight = 1.8 })
	end
	table.insert(tiles, { pic = "coin", value = ch.prize.coins + pay })
	table.insert(tiles, { pic = "bucks", value = ch.prize.gems })
	local hero = nil
	if ch.prize.paint then
		local p = StoryData.paintById(ch.prize.paint)
		hero = {
			name = `{p.name} Paint`,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				-- Your own car in it (the one DRIVE puts you in) on a pale paint card, the colour's
				-- swatch in its corner: it reads on the card's warm stage.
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
				-- (The server paints the car you're driving, else your race car: one already in
				-- the colour is the one it painted.)
				for _, c in s.cars or {} do
					if string.lower(c.color or "") == string.lower(p.color) then
						model = c.model
					end
				end
				model = model or (s.cars and s.cars[1] and s.cars[1].model)
				local cw, chh = math.min(w, 360), h - 8
				local panel = Ui.new("Frame", { Name = "PaintCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, chh), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = box }, {
					Ui.corner(22),
					Ui.gradient("#ffffff", "#e9eef5"),
					Ui.stroke(4, Color3.fromHex("#ffd23f")),
				})
				local d = math.floor(chh * 0.34)
				if model then
					-- (Right of the swatch, clear of it.)
					local vp = Thumb.new("Cars", model, UDim2.fromOffset(cw - d * 1.4 - 24, chh - 16), Color3.fromHex(p.color), nil, Thumb.centre)
					vp.AnchorPoint = Vector2.new(1, 0.5)
					vp.Position = UDim2.new(1, -12, 0.5, 0)
					vp.ZIndex = 6
					vp.Parent = panel
				end
				Ui.new("Frame", { Name = "Swatch", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, d * 0.5 + 16, 0.5, 0), Size = UDim2.fromOffset(d, d), BackgroundColor3 = Color3.fromHex(p.color), ZIndex = 7, Parent = panel }, {
					Ui.round(),
					Ui.stroke(4, Ui.WHITE),
				})
				return nil
			end,
		}
	end
	if not hero and ch.prize.car then
		-- The car itself, in its own paint, on a dark stage card (Chapter 5's Kingsway GT).
		local model = ch.prize.car
		local name = StoryData.CAR_NAMES[model] or model
		local color = "#2a1238"
		pcall(function()
			local def = (require(ReplicatedStorage.Shared.Game.data) :: any).carDef(model)
			if def and not def.parked then
				name = def.name or name
				color = (def.colors or {})[1] or color
			end
		end)
		hero = {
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
		-- (Its aura beside the coins: the orb, small, and its name.)
		if ch.prize.aura then
			local id = ch.prize.aura
			table.insert(tiles, {
				pic = "aura",
				colors = { "#ffe082", "#d4a017", "#8a6500" },
				label = RollOdds.AURA_NAMES[id] or id,
				draw = function(f: Frame, size: number, at: UDim2): RBXScriptConnection?
					local SecretPrize = require(script.Parent.SecretPrize) :: any
					local _, conn = SecretPrize.orb(f, id, size, at)
					return conn
				end,
			})
		end
	end
	if not hero and ch.prize.aura then
		-- The aura itself, turning in its colours (client/Popups/SecretPrize's orb).
		local id = ch.prize.aura
		local name = RollOdds.AURA_NAMES[id] or id
		hero = {
			name = `{name} Aura`,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local SecretPrize = require(script.Parent.SecretPrize) :: any
				local d = math.floor(math.min(w, h) * 0.86)
				local _, conn = SecretPrize.orb(box, id, d, UDim2.fromScale(0.5, 0.5))
				return conn
			end,
		}
	end
	if not hero and titleHero then
		-- The title on a name plate, as it shows over your head.
		local title = ch.prize.title :: string
		hero = {
			name = "New Title",
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local cw, chh = math.min(w, 380), math.min(h - 16, 120)
				local plate = Ui.new("Frame", { Name = "TitlePlate", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, chh), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = box }, {
					Ui.corner(24),
					Ui.gradient("#3a2163", "#170d2b"),
					Ui.stroke(4, Color3.fromHex("#ffd23f")),
				})
				-- (As big as fits inside the plate: play-test 3 saw "HERO OF VELORA" spill past it.)
				local text = string.upper(title)
				local size = math.floor(chh * 0.42)
				while size > 16 and Ui.textWidth(text, size) > cw - 48 do
					size -= 2
				end
				Ui.text({ Text = text, TextSize = size, Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 3, ZIndex = 6, Parent = plate })
				return nil
			end,
		}
	end
	return hero, tiles
end

function Story.prize(ctx: any, n: number, done: () -> ())
	local ch = StoryData.CHAPTERS[n]
	local lv = 1
	pcall(function()
		lv = store.useGame.getState().level or 1
	end)
	local hero, tiles = Story.prizeOf(n, lv)
	if not ch then
		done()
		return nil
	end
	return Jackpot.show(ctx, {
		head = `Chapter {n} complete!`,
		banner = Jackpot.BANNER.gold,
		hero = hero,
		gems = if hero then nil else ch.prize.gems,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function Story.start(ctx: any)
	local root = ctx.gui and ctx.gui:FindFirstChild("Root") or ctx.gui
	local began = os.clock()
	local seen: { [string]: boolean } = {}

	-- A chapter's last mission done: its prize card, once its people have said their lines.
	local lastNote: any = player:GetAttribute("SideQuestNote")
	player:GetAttributeChangedSignal("SideQuestNote"):Connect(function()
		local raw = player:GetAttribute("SideQuestNote")
		if raw == lastNote or type(raw) ~= "string" then
			return
		end
		lastNote = raw
		local _, id, event = string.match(raw, "^(%d+)|([^|]*)|([^|]*)|")
		local q = id and Quests.byId[id]
		if not q or not q.story or event ~= "finish" or not q.story.chapter then
			return
		end
		local n = q.story.chapter
		Kit.push(ctx, `storyChapter:{n}`, 6, function(done)
			Juice.celebrate(2)
			Story.prize(ctx, n, done)
		end, function()
			local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
			return not StoryTalk.showing() and not Picking.active() and not Kit.menuOpen(ctx) and not RaceLock.active()
		end)
	end)

	-- The STORY card: looked at every few seconds.
	task.spawn(function()
		while true do
			task.wait(4)
			if os.clock() - began < Story.FIRST_AFTER or card then
				continue
			end
			local ok, err = pcall(function()
				local s = store.useGame.getState()
				if s.level == nil or (s.tutorial or 99) < 99 or s.visiting then
					return
				end
				if player:GetAttribute("NeedsPlot") == true or RaceLock.active() or Picking.active() or Kit.menuOpen(ctx) or Kit.showing() then
					return
				end
				-- One card at a time: a tip card (Popups/Tips, "Hop in your car" first) goes before it.
				local Tips = require(script.Parent.Tips) :: any
				if Tips.current() ~= nil then
					return
				end
				local progress = progressNow()
				local q = StoryData.next(progress)
				if not q or seen[q.id] or (progress[q.id] or 0) > 0 or not Quests.offered(q, progress) then
					return
				end
				local character = player.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and Vector2.new(hrp.Position.X - q.giver.x, hrp.Position.Z - q.giver.z).Magnitude < Story.AWAY then
					return
				end
				seen[q.id] = true
				-- (Its turn in the main screen's one spot: client/Notices.)
				Notices.card("story", function()
					return Story.card(root, ctx, q)
				end, { rank = 2 })
			end)
			if not ok then
				warn("Story card:", err)
			end
		end
	end)
end

return Story
