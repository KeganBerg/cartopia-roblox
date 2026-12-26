--!strict
-- A ski run's start menu (client/SkiRuns opens it at the run's gate with Hud.open("skiRun", arg)),
-- as a Mango Key race's (client/Panels/IslandRace, whose tiles these are): the three medal times
-- (the ones you've won lit, your best under them), what the first Gold pays (5,000 coins), what Gold
-- on all three pays (25,000 coins and the Powder Pro title, with your Golds so far), and two START
-- buttons: on skis, or on a snowboard.
-- arg: { id = run id, medals = shared/SkiRaces.decode(...), go = (gear: "ski" | "board") -> () }

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Medal = require(script.Parent.Parent.Popups.IslandRace) :: any
local Tiles = require(script.Parent.IslandRace) :: any
local Races = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkiRaces")) :: any

local Panel = {}
Panel.id = "skiRun"

local GOLD = Color3.fromHex(Races.MEDAL_COLOR.gold)

function Panel.open(ctx: any, arg: any): Instance
	local race = Races.get(arg and arg.id)
	local medals = (arg and arg.medals) or Races.decode(nil)
	local overlay, _, body = Ui.panel(ctx.gui, string.upper(if race then race.name else "Ski run"), { width = 760, height = 440, onClose = ctx.close })
	if not race then
		return overlay
	end
	local mine = medals[race.id] or { rank = 0 }
	local area = Ui.new("Frame", { Name = "Area", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -70), Parent = body })
	Tiles.times(area, Races, race, mine)
	Tiles.first(area, Races, mine)
	-- Right: Gold on all three: your Golds so far, one medal to a run, then what they win.
	local all = Tiles.tile(area, "AllGold", UDim.new(0.62, 4), UDim.new(0.38, -4))
	local P = Races.ALL_GOLD
	local mid = Ui.new("Frame", { Name = "Middle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 214), BackgroundTransparency = 1, Parent = all })
	local have = 0
	for i, r in Races.LIST do
		local m = medals[r.id] or { rank = 0 }
		local won = m.rank >= 3
		have += if won then 1 else 0
		local at = UDim2.new(0.5, (i - 2) * 72, 0, 0)
		Medal.medal(mid, if won then "gold" else nil, 52, at, Vector2.new(0.5, 0))
		-- (Each run's own colour under its medal.)
		Ui.new("Frame", { Name = "Run", AnchorPoint = Vector2.new(0.5, 0), Position = at + UDim2.fromOffset(0, 80), Size = UDim2.fromOffset(44, 10), BackgroundColor3 = Color3.fromHex(r.color), Parent = mid }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	end
	if have == #Races.LIST then
		Ui.text({ Name = "Won", Text = "✔ WON", TextSize = 28, TextColor3 = Color3.fromHex("#7CFC6A"), Stroke = 2.5, Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 34), Parent = mid })
	else
		Tiles.coins(mid, P.coins, 104, 28)
	end
	local plate = Ui.new("Frame", {
		Name = "TitlePrize",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 152),
		Size = UDim2.fromOffset(Ui.textWidth(string.upper(P.title), 24) + 44, 46),
		BackgroundColor3 = Color3.fromHex("#6b3fd6"),
		Parent = mid,
	}, { Ui.corner(14), Ui.stroke(2.5, Ui.LINE) })
	Ui.text({ Name = "Title", Text = string.upper(P.title), TextSize = 24, TextColor3 = GOLD, Stroke = 2, Size = UDim2.fromScale(1, 1), Parent = plate })
	-- SKIS or SNOWBOARD: either starts the run.
	for i, g in { { "ski", "⛷ SKIS" }, { "board", "🏂 SNOWBOARD" } } do
		Ui.buy({
			Name = if i == 1 then "GoSki" else "GoBoard",
			AnchorPoint = Vector2.new(if i == 1 then 1 else 0, 1),
			Position = UDim2.new(0.5, if i == 1 then -8 else 8, 1, -4),
			Size = UDim2.fromOffset(240, 56),
			Parent = body,
		}, g[2], "green", function()
			ctx.close()
			if arg and arg.go then
				arg.go(g[1])
			end
		end, 26)
	end
	return overlay
end

return Panel
