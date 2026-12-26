--!strict
-- A Mango Key race's start menu (client/IslandRaces opens it at the race's arch with
-- Hud.open("islandRace", arg)): the three medal times (the ones you've won lit, your best under
-- them), what Gold wins (10,000 coins, the first time) and what Gold on all three wins (the Dune
-- Runner itself, 50,000 coins, the Island Racer title, with your Golds so far), and a big RACE
-- button. Pictures, big text and few words (Kegan's island menus).
-- The canyon rally's stages open it too (client/DesertRally): arg.races is then shared/DesertRally,
-- whose Championship shows the stages still short of Silver in place of RACE! until it's open.
-- arg: { id = race id, medals = Races.decode(...), go = () -> (), races = the course module? }

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local Icons = require(script.Parent.Parent.Icons) :: any
local Medal = require(script.Parent.Parent.Popups.IslandRace) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandRaces = require(Shared:WaitForChild("IslandRaces")) :: any
local Rentals = require(Shared:WaitForChild("IslandRentals")) :: any
local Paint = require(Shared:WaitForChild("Models"):WaitForChild("Paint")) :: any

local Panel = {}
Panel.id = "islandRace"

local DARK = Color3.fromHex("#13283d")
local GOLD = Color3.fromHex(IslandRaces.MEDAL_COLOR.gold)

local function tile(parent: Instance, name: string, x: UDim, w: UDim): Frame
	local f = Ui.new("Frame", {
		Name = name,
		Position = UDim2.new(x, UDim.new(0, 0)),
		Size = UDim2.new(w, UDim.new(1, 0)),
		BackgroundColor3 = DARK,
		Parent = parent,
	}, { Ui.corner(16) })
	return f
end

-- A coin icon and an amount, centred at y.
local function coins(parent: Instance, n: number, y: number, size: number)
	local text = Ui.commas(n)
	local tw = Ui.textWidth(text, size)
	local row = Ui.new("Frame", {
		Name = "Coins",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.fromOffset(tw + size + 8, size + 6),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	pcall(Icons.draw, "coin", row, size + 2, nil, nil, UDim2.fromOffset(0, 2))
	Ui.text({ Text = text, TextSize = size, TextColor3 = Ui.WHITE, Stroke = 2, Position = UDim2.fromOffset(size + 8, 0), Size = UDim2.new(1, -(size + 8), 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
end

-- The left tile: the three medal times, the ones won lit, your best under them.
-- (These two are client/Panels/SkiRun's too: R is the races' module, for its medals and clock.)
function Panel.times(area: Instance, R: any, race: any, mine: any): Frame
	local times = tile(area, "Medals", UDim.new(0, 0), UDim.new(0.36, -8))
	for i, m in { "gold", "silver", "bronze" } do
		local lit = R.RANK[m] <= mine.rank
		local y = 12 + (i - 1) * 56
		Medal.medal(times, if lit then m else nil, 40, UDim2.fromOffset(24, y), Vector2.new(0, 0))
		Ui.text({
			Name = `{m}Time`,
			Text = if R.goal then R.goal(race, m) else (R.clock((race.times :: any)[m] * 1000):gsub("%.00$", "")),
			TextSize = 32,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromHex(R.MEDAL_COLOR[m]),
			Stroke = 2.5,
			Position = UDim2.fromOffset(80, y + 10),
			Size = UDim2.new(1, -90, 0, 40),
			Parent = times,
		})
	end
	if mine.best then
		Ui.text({
			Name = "Best",
			Text = `BEST {if R.words then R.words(race, mine.best) else R.clock(mine.best)}`,
			TextSize = 20,
			TextColor3 = Ui.WHITE,
			Stroke = 2,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -16, 0, 26),
			Parent = times,
		})
	end
	return times
end

-- The middle tile: what this race's first Gold pays (the medal and the coins, in its middle).
function Panel.first(area: Instance, R: any, mine: any)
	local gold = tile(area, "GoldPrize", UDim.new(0.36, 4), UDim.new(0.26, -8))
	local mid = Ui.new("Frame", { Name = "Middle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, Parent = gold })
	Medal.medal(mid, "gold", 80, UDim2.new(0.5, 0, 0, 0), Vector2.new(0.5, 0))
	if mine.rank >= 3 then
		Ui.text({ Name = "Won", Text = "✔ WON", TextSize = 28, TextColor3 = Color3.fromHex("#7CFC6A"), Stroke = 2.5, Position = UDim2.fromOffset(0, 116), Size = UDim2.new(1, 0, 0, 34), Parent = mid })
	else
		coins(mid, R.FIRST_GOLD, 118, 28)
	end
end

Panel.tile, Panel.coins = tile, coins

function Panel.open(ctx: any, arg: any): Instance
	local Races = (arg and arg.races) or IslandRaces
	local race = Races.get(arg and arg.id)
	local medals = (arg and arg.medals) or Races.decode(nil)
	local overlay, _, body = Ui.panel(ctx.gui, string.upper(if race then race.name else "Race"), { width = 760, height = 440, onClose = ctx.close })
	if not race then
		return overlay
	end
	local mine = medals[race.id] or { rank = 0 }
	local area = Ui.new("Frame", { Name = "Area", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -70), Parent = body })
	local times = Panel.times(area, Races, race, mine)
	Panel.first(area, Races, mine)
	-- Right: Gold on all three, with the Golds you have.
	local all = tile(area, "AllGold", UDim.new(0.62, 4), UDim.new(0.38, -4))
	local P = Races.ALL_GOLD
	local pic = Ui.new("Frame", {
		Name = "Car",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.new(1, -16, 0, 104),
		BackgroundColor3 = Ui.WHITE,
		BackgroundTransparency = 0.88,
		Parent = all,
	}, { Ui.corner(12) })
	-- The Dune Runner itself; until its model is in the game, a dark buggy silhouette with a "?"
	-- (never another car's picture: that would promise the wrong prize).
	local has = Thumb.has("Cars", P.car)
	local ok, vp = pcall(Thumb.car, if has then P.car else Rentals.get("buggy").model, UDim2.fromScale(1, 1), Paint.jobOf({ color = P.color or "#ff7a1a" }), nil, nil, nil, nil, nil, nil, if has
		then nil
		else function(m: Model)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Color = Color3.fromHex("#0b1622")
					d.Material = Enum.Material.SmoothPlastic
					d.MaterialVariant = ""
					if d:IsA("MeshPart") then
						d.TextureID = ""
					end
				elseif d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance") then
					d:Destroy()
				end
			end
		end)
	if ok and vp then
		vp.Parent = pic
		if not has then
			vp.Ambient = Color3.new(0, 0, 0)
			vp.LightColor = Color3.fromHex("#3a5068")
		end
	end
	-- (Its model not in the game yet: a dark shape and a big gold ?, never another car's picture.)
	if not has then
		Ui.text({ Name = "Mystery", Text = "?", TextSize = 56, TextColor3 = GOLD, Stroke = 3, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = pic })
	end
	Ui.text({ Name = "CarName", Text = string.upper(P.carName), TextSize = 22, TextColor3 = Ui.WHITE, Stroke = 2, Position = UDim2.fromOffset(0, 112), Size = UDim2.new(1, 0, 0, 26), Parent = all })
	coins(all, P.coins, 140, 22)
	Ui.text({ Name = "Title", Text = `"{P.title}"`, TextSize = 18, TextColor3 = GOLD, Stroke = 2, Position = UDim2.fromOffset(0, 170), Size = UDim2.new(1, 0, 0, 22), Parent = all })
	-- Your Golds so far: a little medal per race.
	local n = #Races.LIST
	local dots = Ui.new("Frame", { Name = "Golds", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(n * 34 + (n - 1) * 10, 40), BackgroundTransparency = 1, Parent = all })
	for i, r in Races.LIST do
		local m = medals[r.id] or { rank = 0 }
		Medal.medal(dots, if m.rank >= 3 then "gold" else nil, 28, UDim2.fromOffset((i - 1) * 44 + 17, 22))
	end
	-- The dunes dash: everyone in the same rental buggy.
	if race.rental then
		Ui.text({
			Name = "Rental",
			Text = "🛻 FREE BUGGY",
			TextSize = 20,
			TextColor3 = Color3.fromHex("#ffb74d"),
			Stroke = 2,
			Position = UDim2.fromOffset(8, 182),
			Size = UDim2.new(1, -16, 0, 26),
			Parent = times,
		})
	end
	-- Shut until Silver on every stage (the rally's Championship): those stages' medals so far, in
	-- place of RACE!.
	local short = Races.locked and Races.locked(race, medals)
	if short then
		local bar = Ui.new("Frame", {
			Name = "Locked",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -4),
			Size = UDim2.fromOffset(460, 56),
			BackgroundColor3 = DARK,
			Parent = body,
		}, { Ui.corner(16) })
		Ui.text({ Name = "Need", Text = `🔒 {Races.LOCK_WORDS or "SILVER ON EVERY STAGE"}`, TextSize = 24, TextColor3 = Ui.WHITE, Stroke = 2, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -150, 1, 0), Parent = bar })
		local k = 0
		for _, r in Races.LIST do
			if not r.needs then
				local m = medals[r.id] or { rank = 0 }
				Medal.medal(bar, Races.medalOf(m.rank), 30, UDim2.new(1, -118 + k * 40, 0.5, 0))
				k += 1
			end
		end
		return overlay
	end
	Ui.buy({
		Name = "Go",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.fromOffset(240, 56),
		Parent = body,
	}, "RACE!", "green", function()
		ctx.close()
		if arg and arg.go then
			arg.go()
		end
	end, 28)
	return overlay
end

return Panel
