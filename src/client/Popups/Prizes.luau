--!strict
-- The prize cards a race leaves behind (index.css .prize): a campaign chapter cleared or starred
-- (Race.tsx CampaignPrizePopup), a paint rival beaten (PaintRivals.tsx), a tuner trial won
-- (TunerTrials.tsx), a mastery step (ClassCups.tsx MasteryPrizePopup) and a class cup's free
-- crate (CupPrizePopup), a Pro Tour leg's boss beaten (Race.tsx TourPrizePopup), a weekly event
-- cleared (EventPrizePopup: its skin on your best car), and a Grand Prix series won (Race.tsx
-- PrizePopup: a mystery box to open, then the car inside). They come in the snapshot's popups and
-- show once the race screen is gone, before the Race menu comes back (Kit.backToMenu). The World
-- Tour's prize belongs to its own race page.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local raceCar = require(Game.raceCar) :: any
local paintRivals = require(Game.paintRivals) :: any
local tuner = require(Game.tuner) :: any
local mastery = require(Game.mastery) :: any
local classes = require(Game.classes) :: any
local cups = require(Game.cups) :: any
local crates = require(Game.crates) :: any
local tour = require(Game.tour) :: any
local events = require(Game.events) :: any
local venues = require(Game.scene_venues) :: any
local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Kit = require(script.Parent.Kit)
local Jackpot = require(script.Parent.Jackpot) :: any
local Motion = require(script.Parent.Parent.Motion)
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local TrophyPic = require(script.Parent.Parent.TrophyPic) :: any
local RaceUnlocks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaceUnlocks")) :: any

local Prizes = {}

local PURPLE = { "#b688ff", "#6b3fd6", "#45249a" } -- a trophy tile

-- Every one is the Jackpot card (Kegan's reward look) with its buttons inside it: the prize itself
-- big in the middle, what came with it as tiles.
local function prize(ctx: any, o: any, close: () -> ())
	o.inside = true
	o.sound = Sfx.win
	o.banner = o.banner or Jackpot.BANNER.gold
	Jackpot.show(ctx, o, close)
end

-- The hero for prizes that are a mark rather than a thing (a tour rank): its picture, large.
local function mark(icon: string): (box: Frame, w: number, h: number) -> RBXScriptConnection?
	return function(box: Frame, _w: number, h: number): RBXScriptConnection?
		Ui.text({ Name = "Mark", Text = icon, TextSize = math.floor(h * 0.72), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = box })
		return nil
	end
end

local function coins(n: number?): { any }
	return if (n or 0) > 0 then { { pic = "coin", value = n } } else {}
end

-- The car that raced: the picked race car, else the best one (as Race.tsx does).
local function raced(): any?
	local s = store.useGame.getState()
	return raceCar.raceCarOf(s.cars, s.raceCar)
end

local SHOW: { [string]: (ctx: any, p: any, close: () -> ()) -> () } = {}

-- A chapter cleared (or its last stars won): the Jackpot card (Kegan's reward look) with the
-- chapter's trophy as the hero, the boss's car now for sale in the Cars menu's Rivals tab, and the
-- chapter's prize as it always was (shared/RaceUnlocks; Kegan's pick, 2026-12-22).
SHOW.campaignPrize = function(ctx, prize, close)
	local ch, ci = nil, 0
	for i, c in data.CAMPAIGN do
		if c.id == prize.chapter then
			ch, ci = c, i
		end
	end
	if not ch or not RaceUnlocks.BOSSES[ci] then
		close()
		return
	end
	local s = store.useGame.getState()
	local b = RaceUnlocks.BOSSES[ci]
	local grade = math.max(1, RaceUnlocks.grade(data, s.campaign, ci))
	local bossName, model = RaceUnlocks.boss(data, ci)
	local tiles: { any } = {}
	if prize.cleared then
		-- The boss's car, in their paint: on sale now.
		table.insert(tiles, {
			pic = "car",
			label = RaceUnlocks.carTitle(data, ci),
			weight = 1.9,
			colors = { "#4a72ff", "#1f3fae", "#14246b" },
			draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
				local holder = Ui.new("Frame", { Name = "RivalCar", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(math.floor(size * 2.6), math.floor(size * 1.35)), BackgroundTransparency = 1, ZIndex = 5, Parent = face })
				local v = Kit.carThumb(model, UDim2.fromScale(1, 1), b.paint)
				v.ZIndex = 5
				v.Parent = holder
				return nil
			end,
		})
	end
	if (prize.coins or 0) > 0 then
		table.insert(tiles, { pic = "coin", value = prize.coins })
	end
	if (prize.bucks or 0) > 0 then
		table.insert(tiles, { pic = "bucks", value = prize.bucks })
	end
	if (prize.trophies or 0) > 0 then
		table.insert(tiles, { pic = "trophy", emoji = "🏆", label = `+{prize.trophies}`, colors = PURPLE })
	end
	local bannerOf = { Jackpot.BANNER.bronze, Jackpot.BANNER.silver, Jackpot.BANNER.gold }
	Jackpot.show(ctx, {
		head = if prize.cleared then `{bossName} beaten!` else `{ch.name}: all three stars!`,
		banner = bannerOf[grade],
		hero = {
			name = `{ch.name} {RaceUnlocks.GRADES[grade]} Trophy`,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				TrophyPic.draw(box, b.kind, grade, math.min(w, h) + 40, UDim2.fromScale(0.5, 0.55), { z = 5 })
				return nil
			end,
		},
		tiles = tiles,
		button = if prize.cleared and RaceUnlocks.BOSSES[ci + 1] then "Next chapter!" else "Awesome!",
		inside = true,
		sound = Sfx.win,
	}, close)
end

SHOW.tourPrize = function(ctx, p, close)
	local rankUp = tour.tourRankOf(p.leg + 1) > tour.tourRankOf(p.leg)
	local nextLeg = tour.tourLeg(p.leg + 1)
	local nv = venues.venue(nextLeg.venue)
	local rank = tour.tourRank(p.leg + 1)
	prize(ctx, {
		head = `Leg {p.leg + 1} cleared!`,
		-- (No new rank: the coins are the prize.)
		hero = if rankUp then { name = `{rank.name} rank!`, draw = mark(rank.icon) } else nil,
		coins = if rankUp then nil else p.coins,
		tiles = if rankUp then coins(p.coins) else nil,
		note = `Next up: {if nextLeg.night then `{nv.name} at Midnight` else `{nv.name} {nextLeg.name}`}`,
		button = "Keep going!",
	}, close)
end

SHOW.eventPrize = function(ctx, p, close)
	local e = nil
	for _, x in events.WEEKLY_EVENTS do
		if x.id == p.id then
			e = x
		end
	end
	local skin = e and data.skinDef(e.skin)
	if not e or not skin then
		close()
		return
	end
	-- Shown on your best car (EventPrizePopup).
	local top = raceCar.bestCar(store.useGame.getState().cars or {})
	local d = if top then data.carDef(top.model) else data.CARS[1]
	prize(ctx, {
		head = `{e.name} cleared!`,
		hero = {
			name = if p.skin then `{skin.name} skin` else `You already have {skin.name}`,
			draw = Jackpot.carHero(d.id, { color = if top then top.color else d.colors[1], finish = top and top.finish, stripe = top and top.stripe, mods = top and top.mods, skin = e.skin }),
		},
		tiles = coins(p.coins),
		note = `Next week: {events.eventFor(events.nextEventWeek()).name}`,
		button = "Awesome!",
	}, close)
end

SHOW.paintPrize = function(ctx, id, close)
	local r = paintRivals.paintRival(id)
	if not r then
		close()
		return
	end
	local own = raced()
	local d = if own then data.carDef(own.model) else data.CARS[1]
	local name = "Paint"
	for _, p in data.PAINTS do
		if p.color == r.paint then
			name = p.name
			break
		end
	end
	prize(ctx, {
		head = `{r.name} beaten!`,
		hero = {
			name = `{name} unlocked`,
			swatch = r.paint,
			draw = Jackpot.carHero(d.id, { color = r.paint, finish = own and own.finish, stripe = own and own.stripe, mods = own and own.mods }),
		},
		buttons = if own
			then {
				{ text = "Nice!", kind = "garage" },
				{ text = "🎨 Paint it", go = function()
					ctx.open("garage", { car = own.uid, paint = r.paint })
				end },
			}
			else { { text = "Nice!" } },
	}, close)
end

SHOW.tunerPrize = function(ctx, id, close)
	local t = tuner.tunerTrial(id)
	local pat = t and t.pattern and data.patternDef(t.pattern)
	if not t or not pat then
		close()
		return
	end
	local own = raced()
	local d = if own then data.carDef(own.model) else data.CARS[1]
	prize(ctx, {
		head = `{t.name} won!`,
		hero = {
			name = `{pat.name} unlocked`,
			draw = Jackpot.carHero(d.id, { color = if own then own.color else t.color, finish = own and own.finish, stripe = own and own.stripe, mods = own and own.mods, panels = { body = { pattern = pat.id } } }),
		},
		buttons = if own
			then {
				{ text = "Nice!", kind = "garage" },
				{ text = "🎨 Paint it", go = function()
					ctx.open("garage", { car = own.uid, tab = "custom" })
				end },
			}
			else { { text = "Nice!" } },
	}, close)
end

SHOW.cupPrize = function(ctx, id, close)
	local r = cups.cupRace(id)
	if not r then
		close()
		return
	end
	local cls = classes.carClass(r.cls)
	local crate = crates.crateDef(cups.CUP_CRATE)
	prize(ctx, {
		head = `{cls.name} Cup {string.rep("🏆", r.tier)} won!`,
		hero = {
			name = `Free {if crate then crate.name else "crate"}`,
			draw = function(box: Frame, _w: number, h: number): RBXScriptConnection?
				RewardPic.draw(`crate:{cups.CUP_CRATE}`, "📦", box, h, UDim2.fromScale(0.5, 0.5), 5)
				return nil
			end,
		},
		buttons = {
			{ text = "Later", kind = "garage" },
			{ text = "Open it", go = function()
				ctx.open("crates")
			end },
		},
	}, close)
end

-- A step up a car's mastery, or a class's medal: the car wearing what it brought.
SHOW.masteryPrize = function(ctx, p, close)
	local t = if p.tier > 0 then mastery.MASTERY_TIERS[math.min(p.tier, #mastery.MASTERY_TIERS)] else nil
	local top: any = nil
	for _, c in p.classes or {} do
		if not top or c.tier > top.tier then
			top = c
		end
	end
	local d = data.carDef(p.model)
	local own = nil
	for _, c in store.useGame.getState().cars do
		if c.model == p.model then
			own = c
			break
		end
	end
	local first = p.first or {}
	local tiles: { any } = {}
	if t then
		table.insert(tiles, { pic = "bucks", value = t.bucks })
		if (t.trophies or 0) > 0 then
			table.insert(tiles, { pic = "trophy", emoji = "🏆", label = `+{t.trophies}`, colors = PURPLE })
		end
	end
	if (p.xp or 0) > 0 then
		table.insert(tiles, { pic = "xp", emoji = "⭐", label = `{Ui.commas(p.xp)} XP`, colors = { "#8fe28a", "#3d9c45", "#23692b" } })
	end
	for _, c in first do
		-- A class's own colour, won with its first medal.
		table.insert(tiles, {
			pic = "paint",
			label = classes.carClass(c).name,
			colors = { "#9fb7dc", "#5672a6", "#33486f" },
			draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
				Ui.new("Frame", { Name = "Swatch", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size - 10, size - 10), BackgroundColor3 = Color3.fromHex(mastery.firstPaint(c)), ZIndex = 5, Parent = face }, { Ui.round(), Ui.stroke(4, Ui.WHITE) })
				return nil
			end,
		})
	end
	prize(ctx, {
		head = if p.galaxy
			then `{mastery.CLASS_TIERS[3].name}!`
			elseif top then `{classes.carClass(top.cls).name} {mastery.CLASS_TIERS[top.tier].name}!`
			elseif t then `{t.name} mastery!`
			else "New colour!",
		hero = {
			name = d.name,
			draw = Jackpot.carHero(d.id, {
				color = if #first > 0 then mastery.firstPaint(first[1]) elseif own then own.color else d.colors[1],
				finish = if p.galaxy then "galaxy" elseif top then (if top.tier >= 2 then "diamond" else "gold") else (own and own.finish),
				stripe = own and own.stripe,
				mods = own and own.mods,
				panels = if not p.galaxy and not top and t and t.id == "signature" then { body = { pattern = "signature" } } else nil,
			}),
		},
		tiles = tiles,
		button = "Nice!",
	}, close)
end

-- A Grand Prix series won (Race.tsx PrizePopup): the series' mystery box, wobbling until it's
-- opened, then the car that was inside with its PI and the five trophies, and a way to see it.
SHOW.gpPrize = function(ctx, p, close)
	local series = nil
	for _, sr in data.GP_SERIES do
		if sr.id == p.series then
			series = sr
		end
	end
	local def = data.carDef(p.model)
	if not series or not def then
		close()
		return
	end
	local head = `{series.name} champion!`
	prize(ctx, {
		head = head,
		hero = {
			name = "Mystery car",
			draw = function(box: Frame, _w: number, h: number): RBXScriptConnection?
				local gift = Ui.text({ Name = "Mystery", Text = "🎁", TextSize = math.floor(h * 0.7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = box })
				-- .mystery-box's boxwiggle: a tilt one way, back, the other way, a second round.
				Motion.loop(gift, function(at: number)
					local u = (at % 1) * 4
					gift.Rotation = -8 * (if u < 1 then u elseif u < 3 then 2 - u else u - 4)
				end)
				return nil
			end,
		},
		button = "Open it!",
	}, function()
		prize(ctx, {
			head = head,
			hero = { name = def.name, draw = Jackpot.carHero(def.id, { color = p.color }) },
			tiles = {
				{ pic = "pi", emoji = "🏁", label = `PI {data.performance(def, { engine = 0, turbo = 0, tires = 0, weight = 0 })}`, colors = { "#ffd75a", "#f0a21a", "#b26b08" } },
				{ pic = "trophy", emoji = "🏆", label = "+5", colors = PURPLE },
			},
			buttons = {
				{ text = "Nice!", kind = "garage" },
				{ text = "See it", go = function()
					ctx.open("garage")
				end },
			},
		}, close)
	end)
end

-- The store's close action for each.
local CLOSE = {
	campaignPrize = "closeCampaignPrize",
	paintPrize = "closePaintPrize",
	tunerPrize = "closeTunerPrize",
	masteryPrize = "closeMasteryPrize",
	cupPrize = "closeCupPrize",
	gpPrize = "closePrize",
	tourPrize = "closeTourPrize",
	eventPrize = "closeEventPrize",
}
local ORDER = { "masteryPrize", "campaignPrize", "tourPrize", "eventPrize", "paintPrize", "tunerPrize", "cupPrize", "gpPrize" }

function Prizes.start(ctx: any)
	local function look()
		local s = store.useGame.getState()
		for i, key in ORDER do
			if s[key] ~= nil then
				Kit.push(ctx, key, 1 + i, function(done)
					local p = store.useGame.getState()[key]
					if p == nil then
						done()
						return
					end
					local function close()
						-- A newer prize of the same kind that came while this showed gets its own turn.
						if store.useGame.getState()[key] == p then
							store.useGame.getState()[CLOSE[key]]()
						end
						done()
					end
					SHOW[key](ctx, p, close)
				end, function()
					-- On its own: never over a menu or a race. After a race it comes before the Race
					-- menu does (Kit.backToMenu).
					return not Kit.menuOpen(ctx) and not Kit.racing()
				end)
			end
		end
	end
	Remote.changed:Connect(look)
	look()
end

-- (For previews: tools/emulate/racecards.luau.)
Prizes.SHOW = SHOW

return Prizes
