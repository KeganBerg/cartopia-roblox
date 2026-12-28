--!strict
-- Mango Key's race cards (server/IslandRaces, shared/IslandRaces; client/IslandRaces runs the race
-- and calls these):
--   - the result card when a run ends: the medal won (drawn, in its colour), the time, NEW BEST, the
--     three medal times with the next one to beat, and AGAIN (back to the start line) or OK;
--   - then the prize cards, on the Jackpot look every reward uses (Popups/Jackpot), showing exactly
--     what went in: 10,000 coins for a race's first Gold; for Gold on all three, the Dune Runner
--     itself, 50,000 coins and the Island Racer title.
-- client/SkiRuns shows Snowcrest Peaks' ski runs on the same cards: its results come with
-- their own module (e.races, shared/SkiRaces) and the gates missed.
-- Also IslandRace.medal, the drawn medal (Panels/IslandRace and the boards use it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Races = require(Shared:WaitForChild("IslandRaces")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local IslandRace = {}

local ctxRef: any = nil

local GREY = Color3.fromHex("#9aa7b4")

-- A medal: a ribbon over a disc in the medal's colour (gold, silver, bronze; nil: an empty grey
-- ring, not won yet), its rank's stars stamped in the middle. size: the disc's width.
function IslandRace.medal(parent: Instance, kind: string?, size: number, at: UDim2, anchor: Vector2?): Frame
	local holder = Ui.new("Frame", {
		Name = "Medal",
		-- (Centred: the disc's middle on `at`, the ribbon above it.)
		AnchorPoint = anchor or Vector2.new(0.5, 0.62),
		Position = at,
		Size = UDim2.fromOffset(size, size * 1.32),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local won = kind ~= nil
	local c = if kind then Color3.fromHex(Races.MEDAL_COLOR[kind]) else GREY
	-- The ribbon: two straps in a V behind the disc.
	if won then
		for _, sd in { -1, 1 } do
			Ui.new("Frame", {
				Name = "Strap",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(size / 2 + sd * size * 0.17, -size * 0.02),
				Size = UDim2.fromOffset(size * 0.3, size * 0.62),
				Rotation = -sd * 18,
				BackgroundColor3 = if sd < 0 then Color3.fromHex("#2f80ed") else Color3.fromHex("#e8394d"),
				BorderSizePixel = 0,
				Parent = holder,
			}, { Ui.corner(3), Ui.stroke(2, Ui.LINE) })
		end
	end
	local disc = Ui.new("Frame", {
		Name = "Disc",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = if won then Ui.WHITE else c,
		BackgroundTransparency = if won then 0 else 0.55,
		ZIndex = 2,
		Parent = holder,
	}, { Ui.round(), Ui.stroke(math.max(2, size / 22), Ui.LINE) })
	if won then
		local h, s, v = c:ToHSV()
		Ui.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.fromHSV(h, s * 0.55, math.min(1, v * 1.12)), Color3.fromHSV(h, math.min(1, s * 1.15), v * 0.78)),
			Parent = disc,
		})
		-- An inner ring and the rank's stars.
		Ui.new("Frame", {
			Name = "Inner",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.72, 0.72),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Parent = disc,
		}, { Ui.round(), Ui.stroke(math.max(1.5, size / 30), Color3.fromHSV(h, s, v * 0.7), 0.25) })
		local rank = Races.RANK[kind :: string] or 1
		Ui.text({
			Name = "Stars",
			Text = string.rep("★", rank),
			TextSize = math.floor(size * (if rank == 3 then 0.26 else 0.32)),
			TextColor3 = Ui.WHITE,
			Stroke = math.max(1, size / 30),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Parent = disc,
		})
	end
	return holder
end

-- ---- The result card ------------------------------------------------------------------------------

local W, H = 460, 400

local function resultCard(ctx: any, e: any, again: (() -> ())?, done: () -> ())
	-- (The canyon rally's results come with its course module: client/IslandRaces sets e.races.)
	local Races = e.races or Races
	local race = Races.get(e.id)
	if not race then
		done()
		return
	end
	local overlay = Kit.overlay(ctx, e.medal ~= nil)
	local close = function()
		Kit.dismiss(overlay)
		done()
	end
	local _, face = Kit.card(overlay, W, H)
	-- The race's name on a band in its colour.
	local band = Ui.new("Frame", {
		Name = "Band",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.new(1, -60, 0, 38),
		BackgroundColor3 = Color3.fromHex(race.color),
		Parent = face,
	}, { Ui.round(), Ui.stroke(2.5, Ui.LINE) })
	Ui.text({ Text = string.upper(race.name), TextSize = 22, Size = UDim2.fromScale(1, 1), Stroke = 2, Parent = band })
	-- The medal (or an empty one) and the time beside it.
	local medal = e.medal
	local won = IslandRace.medal(face, medal, 96, UDim2.fromOffset(40, 70), Vector2.new(0, 0))
	local headColor = if medal then Color3.fromHex(Races.MEDAL_COLOR[medal]) else Ui.WHITE
	Ui.text({
		Name = "Head",
		Text = if medal then Races.MEDAL_NAME[medal] .. "!" else "NO MEDAL",
		TextSize = 44,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = headColor,
		Stroke = 3,
		Shadow = 4,
		Position = UDim2.fromOffset(160, 74),
		Size = UDim2.new(1, -180, 0, 50),
		Parent = face,
	})
	Ui.text({
		Name = "Time",
		Text = if Races.words then `{Races.words(race, e.ms)}{if race.points then " PTS" else ""}` else Races.clock(e.ms),
		TextSize = 40,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Ui.WHITE,
		Stroke = 3,
		Position = UDim2.fromOffset(160, 124),
		Size = UDim2.new(1, -180, 0, 44),
		Parent = face,
	})
	if e.pb then
		local tag = Ui.new("Frame", {
			Name = "NewBest",
			Position = UDim2.fromOffset(160, 172),
			Size = UDim2.fromOffset(Ui.textWidth("NEW BEST", 18) + 28, 30),
			BackgroundColor3 = Color3.fromHex("#2ecc71"),
			Parent = face,
		}, { Ui.round(), Ui.stroke(2, Ui.LINE) })
		Ui.text({ Text = "NEW BEST", TextSize = 18, Size = UDim2.fromScale(1, 1), Stroke = 1.5, Parent = tag })
	elseif (e.missed or 0) > 0 then
		-- (What the gates gone round added.)
		Ui.text({
			Name = "Missed",
			Text = `{e.missed} GATE{if e.missed == 1 then "" else "S"} MISSED  +{e.missed * Races.MISS} s`,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromHex("#c8452f"),
			Position = UDim2.fromOffset(160, 172),
			Size = UDim2.new(1, -180, 0, 28),
			Parent = face,
		})
	elseif e.best and e.best ~= e.ms then
		Ui.text({
			Name = "Best",
			Text = `BEST {if Races.words then Races.words(race, e.best) else Races.clock(e.best)}`,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Kit.SUB,
			Position = UDim2.fromOffset(160, 172),
			Size = UDim2.new(1, -180, 0, 28),
			Parent = face,
		})
	end
	-- The three medal times, the one won lit, the next to beat ringed.
	local row = Ui.new("Frame", {
		Name = "Targets",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 222),
		Size = UDim2.new(1, -60, 0, 78),
		BackgroundColor3 = Color3.fromHex("#13283d"),
		Parent = face,
	}, { Ui.corner(16) })
	local got = if medal then Races.RANK[medal] else 0
	for i, m in { "bronze", "silver", "gold" } do
		local cell = Ui.new("Frame", {
			Name = m,
			Position = UDim2.new((i - 1) / 3, 0, 0, 0),
			Size = UDim2.new(1 / 3, 0, 1, 0),
			BackgroundTransparency = 1,
			Parent = row,
		})
		local lit = Races.RANK[m] <= got
		IslandRace.medal(cell, if lit then m else nil, 34, UDim2.new(0.5, -32, 0.5, 0))
		Ui.text({
			Text = if Races.goal then Races.goal(race, m) else (Races.clock((race.times :: any)[m] * 1000):gsub("%.00$", "")),
			TextSize = 22,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if lit then Color3.fromHex(Races.MEDAL_COLOR[m]) elseif Races.RANK[m] == got + 1 then Ui.WHITE else GREY,
			Stroke = 2,
			Position = UDim2.new(0.5, -8, 0, 0),
			Size = UDim2.new(0.5, 8, 1, 0),
			Parent = cell,
		})
	end
	local buttons = { { text = "OK", kind = if again then "garage" else "green", go = close } }
	if again then
		table.insert(buttons, 1, {
			text = "AGAIN",
			kind = "green",
			go = function()
				close()
				again()
			end,
		})
	end
	Kit.buttons(face, H - 74, buttons, 48)
	;(require(script.Parent.Parent.WinScreen) :: any).reveal(face, { head = { won } })
	task.delay(20, function()
		if not Kit.closing(overlay) then
			close()
		end
	end)
end

-- ---- The prizes -----------------------------------------------------------------------------------

local function firstGold(ctx: any, e: any, done: () -> ())
	local Races = e.races or Races
	local race = Races.get(e.id)
	local Jackpot = require(script.Parent.Jackpot) :: any
	Jackpot.show(ctx, {
		head = `{if race then race.name else "Race"}: Gold!`,
		banner = Jackpot.BANNER and Jackpot.BANNER.gold,
		coins = Races.FIRST_GOLD,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

local function allGold(ctx: any, e: any, done: () -> ())
	local Races = e.races or Races
	local Jackpot = require(script.Parent.Jackpot) :: any
	local P = Races.ALL_GOLD
	-- (No car, as on the ski runs, or its model not in the game yet: the coins are the big picture.)
	local car = P.car and data.carDef(P.car)
	Jackpot.show(ctx, {
		head = Races.ALL_HEAD or "Gold on all 3 races!",
		banner = Jackpot.BANNER and Jackpot.BANNER.gold,
		cars = if car then { P.car } else nil,
		coins = if car then nil else P.coins,
		tiles = if car
			then { { pic = "coin", value = P.coins }, { pic = "title", words = P.title, weight = 1.8 } }
			else { { pic = "title", words = P.title, weight = 1.8 } },
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

local function when(): boolean
	return ctxRef ~= nil and not Kit.menuOpen(ctxRef) and not Kit.racing()
end

-- A run's end (server/IslandRaces "done"): the result, then any prizes. again: back to the start.
function IslandRace.result(e: any, again: (() -> ())?)
	local ctx = ctxRef
	if not ctx then
		return
	end
	local n = math.floor(os.clock() * 1000)
	Kit.push(ctx, `islandRace{n}`, 6, function(done)
		resultCard(ctx, e, again, done)
	end, when)
	if e.firstGold then
		Kit.push(ctx, `islandGold{n}`, 6, function(done)
			firstGold(ctx, e, done)
		end, when)
	end
	if e.allGold then
		Kit.push(ctx, `islandAllGold{n}`, 6, function(done)
			allGold(ctx, e, done)
		end, when)
	end
end

-- (Previews: the cards straight away.)
IslandRace._result = resultCard
IslandRace._firstGold = firstGold
IslandRace._allGold = allGold

function IslandRace.start(ctx: any)
	ctxRef = ctx
end

return IslandRace
