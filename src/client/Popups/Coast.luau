--!strict
-- Coast to Coast's end (client/CoastRace calls these):
--   - finish: the result over your car, still rolling (client/WinScreen): the place, the medal and the
--     time, every driver's time, exactly what the race paid, RACE AGAIN or DONE;
--   - then the prize cards, on the Jackpot look every reward uses (Popups/Jackpot), showing exactly what
--     went in: the first Gold's Sunchaser, coins and title; the Sunrise paint, coins and gems for Gold in
--     all four forecasts; the week's best three's title, coins and gems (at home, whenever it's paid).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("CoastRace")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local WinScreen = require(script.Parent.Parent.WinScreen) :: any
local Kit = require(script.Parent.Kit) :: any
local IslandRace = require(script.Parent.IslandRace) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Coast = {}

local ctxRef: any = nil

local PLACE = { "1ST", "2ND", "3RD", "4TH", "5TH", "6TH", "7TH", "8TH" }
local COLOR = { gold = "#e59a00", silver = "#6f8296", bronze = "#b4602a" }

-- ---- The result ------------------------------------------------------------------------------------

-- o: parent, size, result (the server's "done"), all (everyone in order: client/CoastRace), again, close.
function Coast.finish(o: any): any
	local r = o.result
	local place: number = r.place
	local s = WinScreen.open({
		parent = o.parent,
		size = o.size,
		name = "CoastResult",
		won = place == 1,
		heading = if place == 1 then "1ST PLACE!" else `{PLACE[place] or place} PLACE`,
	})
	-- The medal (or the next one's time) beside mine.
	s:custom("Mine", function(f: Frame, _y: number): number
		IslandRace.medal(f, r.medal, 52, UDim2.fromOffset(6, 0), Vector2.new(0, 0))
		local name = if r.medal then string.upper(r.medal) else "NO MEDAL"
		-- (On its own it's level with the medal's disc and the time.)
		local alone = r.medal == "gold" and not r.pb
		Ui.text({ Name = "Medal", Text = name, TextSize = 28, TextColor3 = if r.medal then Color3.fromHex((COLOR :: any)[r.medal]) else Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(76, if alone then 18 else 6), Size = UDim2.new(1, -246, 0, 32), Parent = f })
		-- What to go for next.
		local up = if r.medal == "gold" then nil elseif r.medal == "silver" then "gold" elseif r.medal == "bronze" then "silver" else "bronze"
		if r.pb and r.medal then
			Ui.text({ Name = "Best", Text = "New best!", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Color3.fromHex("#1f9a3a"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(76, 38), Size = UDim2.new(1, -246, 0, 24), Parent = f })
		elseif up then
			local t = (C.times(r.pi) :: any)[up]
			Ui.text({ Name = "Next", Text = `{string.upper(string.sub(up, 1, 1))}{string.sub(up, 2)} {C.short(t)}`, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(76, 38), Size = UDim2.new(1, -246, 0, 24), Parent = f })
		end
		Ui.text({ Name = "Time", Text = C.clock(r.ms), TextSize = 36, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 12), Size = UDim2.fromOffset(170, 44), Stroke = 3, Parent = f })
		return 74
	end)
	local rows = {}
	for i, d in o.all do
		table.insert(rows, {
			place = tostring(i),
			name = if d.me then "You" else d.name,
			-- (Still out on the road: how far they've got.)
			time = if d.ms then C.short(d.ms / 1000) else `{C.miles(d.s)} mi`,
			me = d.me,
			color = `#{d.color:ToHex()}`,
		})
	end
	s:places(rows)
	s:loot({ { pic = "coin", value = r.coins } })
	-- (With a prize to see, there's one way on: to its card.)
	local prize = r.firstGold or r.allGold
	local buttons = {}
	if not prize then
		table.insert(buttons, { text = "Race again", kind = "garage", go = o.again, name = "Again" })
	end
	table.insert(buttons, { text = if prize then "Next" else "Done", go = o.close, name = "Done" })
	s:buttons(buttons)
	s:play()
	Coast.prizes(r)
	return s
end

-- ---- The prizes ------------------------------------------------------------------------------------

local function firstGold(ctx: any, done: () -> ())
	local Jackpot = require(script.Parent.Jackpot) :: any
	local P = C.FIRST_GOLD
	-- (The car's model not in the game yet: the coins are the big picture.)
	local has = data.carDef(P.car) ~= nil
	Jackpot.show(ctx, {
		head = "Coast to Coast Gold!",
		banner = Jackpot.BANNER.gold,
		cars = if has then { P.car } else nil,
		coins = if has then nil else P.coins,
		tiles = if has then { { pic = "coin", value = P.coins }, { pic = "title", words = P.title, weight = 1.8 } } else { { pic = "title", words = P.title, weight = 1.8 } },
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

local function allGold(ctx: any, done: () -> ())
	local Jackpot = require(script.Parent.Jackpot) :: any
	local P = C.ALL_GOLD
	Jackpot.show(ctx, {
		head = "Gold in all 4 forecasts!",
		banner = Jackpot.BANNER.gold,
		gems = P.gems,
		tiles = {
			{ pic = "coin", value = P.coins },
			{ pic = "skin:" .. P.paint, label = P.paintName, weight = 1.4 },
		},
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

local function weekly(ctx: any, e: any, done: () -> ())
	local Jackpot = require(script.Parent.Jackpot) :: any
	Jackpot.show(ctx, {
		head = `{PLACE[e.place] or e.place} in Coast to Coast last week!`,
		banner = if e.place == 1 then Jackpot.BANNER.gold elseif e.place == 2 then Jackpot.BANNER.silver else Jackpot.BANNER.bronze,
		gems = e.gems,
		tiles = {
			{ pic = "coin", value = e.coins },
			{ pic = "title", words = C.WEEKLY_TITLE, weight = 1.8 },
		},
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

local function when(): boolean
	return ctxRef ~= nil and not Kit.menuOpen(ctxRef) and not Kit.racing()
end

-- What a finished race won besides its coins: shown once the result's closed.
function Coast.prizes(r: any)
	local ctx = ctxRef
	if not ctx then
		return
	end
	if r.firstGold then
		Kit.push(ctx, "coastGold", 6, function(done)
			firstGold(ctx, done)
		end, when)
	end
	if r.allGold then
		Kit.push(ctx, "coastAllGold", 6, function(done)
			allGold(ctx, done)
		end, when)
	end
end

function Coast.week(e: any)
	-- (It can come before the HUD's up, joining the game.)
	task.spawn(function()
		while not ctxRef do
			task.wait(1)
		end
		Kit.push(ctxRef, "coastWeek", 6, function(done)
			weekly(ctxRef, e, done)
		end, when)
	end)
end

-- (Previews: the cards straight away.)
Coast._firstGold = firstGold
Coast._allGold = allGold
Coast._weekly = weekly

function Coast.start(ctx: any)
	ctxRef = ctx
	;(require(script.Parent.Parent.CoastRace) :: any).setCtx(ctx)
end

return Coast
