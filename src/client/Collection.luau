--!strict
-- The collection book, as the web game's CollectionBook (ui/Collection.tsx): every car grouped
-- into sets. Owned cars show in their colours, missing ones as dark silhouettes with a chip for
-- where to find them. A full set pays a one-time reward, claimed here.
-- Drawn in the bold menu look (GarageKit): big titles, chunky bars with the count inside, amounts
-- as drawn icon + number, no grey subtitles and no emoji in the car tiles.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local resto = require(Game.resto) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local TownRanks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TownRanks")) :: any
local Thumb = require(script.Parent.Thumb)
local BuildArt = require(script.Parent.BuildArt)
local Kit = require(script.Parent.GarageKit)

local Collection = {}

local LINE = Ui.LINE
local GREY = Color3.fromHex("#78909c")

local TILE_W, TILE_H = 132, 172
local HEAD_H = 64
local PER_ROW = 5

-- The cars won in the Catacombs, under the sewer maze (shared/SideQuests).
local CATACOMBS: { [string]: boolean } = { bonecrusher = true, hellhound = true }
-- The Endless Depths' milestone cars: the floor that wins each (shared/Depths.MILESTONES).
local DEPTHS: { [string]: number } = {}
do
	local ok, Depths = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("Depths")) :: any
	end)
	if ok then
		for _, m in Depths.MILESTONES do
			if m.car then
				DEPTHS[m.car] = m.floor
			end
		end
	end
end
-- Every other secret's prize car (shared/SideQuests prize.car; Kegan's OP secret prizes).
local SECRETS: { [string]: boolean } = {}
do
	local ok, Quests = pcall(function()
		return require(ReplicatedStorage.Shared:WaitForChild("SideQuests")) :: any
	end)
	if ok then
		for _, q in Quests.LIST do
			if q.secret and q.prize and q.prize.car and not CATACOMBS[q.prize.car] then
				SECRETS[q.prize.car] = true
			end
		end
	end
end

-- The cars Town Ranks give, and the rank that does.
local RANKS: { [string]: string } = {}
for _, r in TownRanks.LIST do
	if r.car then
		RANKS[r.car] = r.name
	end
end
function Collection.rankCar(id: string): boolean
	return RANKS[id] ~= nil
end

-- Where a missing car comes from, as a chip: an icon and a short word or number, no dots.
local function source(def: any, restoParts: { string }): ({ Kit.Item }, string, string)
	if def.season then
		return { { kind = "flag", text = `SEASON {def.season}` } }, "#e8f5e9", "#1b5e20"
	elseif def.secret then
		return { { kind = "parts", text = `{#resto.piecesOf(restoParts, def.id)}/{resto.PIECE_COUNT}` } }, "#e0f7fa", "#006064"
	elseif DEPTHS[def.id] then
		return { { kind = "star", text = `FLOOR {DEPTHS[def.id]}` } }, "#1c0c2e", "#c9a6ff"
	elseif CATACOMBS[def.id] then
		-- The Catacombs' prizes (shared/SideQuests cata2, cata4): deep under the sewer.
		return { { kind = "star", text = "SECRET" } }, "#2a1210", "#ffb04a"
	elseif SECRETS[def.id] then
		-- A secret's prize (where stays a secret: Warp's rumours hint at them).
		return { { kind = "star", text = "SECRET" } }, "#0b3954", "#9be7ff"
	elseif RANKS[def.id] then
		-- A Town Rank's prize (shared/TownRanks).
		return { { kind = "star", text = string.upper(RANKS[def.id]) } }, "#ffe3d3", "#7a2a0c"
	elseif def.event then
		-- An event's prize (Panels/Events).
		return { { kind = "star", text = "EVENT" } }, "#efe3ff", "#3b0a6b"
	elseif def.roll then
		-- Only ever pulled from the Lucky Roll.
		return { { kind = "star", text = "ROLL" } }, "#f3e5f5", "#4a148c"
	elseif def.pack then
		return { { kind = "star", text = "PACK" } }, "#ffe07a", "#7a4a00"
	elseif def.rescueOnly then
		return { { kind = "tune", text = "RUSTY'S" } }, "#ffc07a", "#8d4b00"
	elseif def.bucks then
		return { { kind = "bucks", text = Ui.commas(def.bucks) } }, "#ede7f6", "#4a148c"
	end
	return { { kind = "lock", text = `LV {def.unlockLevel}` } }, "#1b2a4a", "#ffffff"
end

-- Where to find a car, in words (a toast when it can't be opened here).
function Collection.where(def: any): string
	if DEPTHS[def.id] then
		return `The Endless Depths, floor {DEPTHS[def.id]}`
	end
	if CATACOMBS[def.id] then
		return "A secret, deep under the sewer"
	end
	if SECRETS[def.id] then
		return "A secret prize. Listen to the rumours"
	end
	if RANKS[def.id] then
		return `Town Rank {RANKS[def.id]}`
	end
	if def.event then
		return "Events"
	end
	if def.roll then
		return "Lucky Roll"
	end
	local src = data.carSource(def)
	return (string.gsub(src.text, " · ", " "))
end

-- A chunky bar with its count inside (the Goals bars), filled `pct`.
local function bar(parent: Instance, props: { [string]: any }, pct: number, label: string, fill: { string }, textSize: number)
	local b = Ui.new("Frame", { Name = "Bar", BackgroundColor3 = Color3.fromHex("#d3e2f5"), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 3, Parent = parent }, {
		Ui.round(),
		Ui.stroke(2, Color3.fromHex("#a9bfdd")),
	})
	for k, v in props do
		(b :: any)[k] = v
	end
	Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(pct, 0, 1), 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Visible = pct > 0, ZIndex = 3, Parent = b }, {
		Ui.round(),
		Ui.gradient(fill[1], fill[2]),
	}), b.Size.Y.Offset)
	Ui.text({ Name = "Count", Text = label, TextSize = textSize, Size = UDim2.fromScale(1, 1), ZIndex = 4, Stroke = 2, StrokeColor = Color3.fromHex("#29414f"), Parent = b })
	return b
end

local function car(parent: Instance, order: number, model: string, mine: any, restoParts: { string }, onFind: (string) -> ())
	local def = data.carDef(model)
	local b = Ui.new(if mine then "Frame" else "TextButton", {
		Name = model,
		LayoutOrder = order,
		BackgroundColor3 = if mine then Ui.WHITE else Color3.fromHex("#f3f6f9"),
		ZIndex = 3,
		Parent = parent,
	}, { Ui.corner(14), Ui.stroke(2, Color3.fromHex(if mine then "#a9bfdd" else "#d5dde5")) })
	-- A raised tile, as the garage's.
	Ui.lift(b, 3)
	if not mine then
		(b :: TextButton).Text = "";
		(b :: TextButton).AutoButtonColor = false;
		(b :: TextButton).Activated:Connect(function()
			onFind(model)
		end)
	end
	local box = Ui.new("Frame", {
		Name = "Pic",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 7),
		Size = UDim2.fromOffset(TILE_W - 14, 92),
		BackgroundColor3 = if mine then Color3.fromHex("#e3eefb") else Color3.fromHex("#e4e9ee"),
		ZIndex = 3,
		Parent = b,
	}, { Ui.corner(10) })
	if not mine and def.secret then
		-- A resto-mod still to build: its puzzle, with the pieces held in colour.
		BuildArt.new(box, model, resto.piecesOf(restoParts, model), UDim2.fromScale(1, 1), { z = 3 })
	else
		local pic = Thumb.new("Cars", model, UDim2.fromScale(1, 1), Color3.fromHex(if mine then mine.color else "#37474f"))
		pic.ZIndex = 3
		if not mine then
			-- A silhouette: the car drawn black and faint.
			pic.ImageColor3 = Ui.BLACK
			pic.ImageTransparency = 0.72
		end
		pic.Parent = box
	end
	-- The whole name, shrunk a little or on two lines rather than cut off.
	local w = TILE_W - 10
	local size = Kit.fitSize(def.name, 15, w)
	local two = size < 13
	if two then
		size = 14
	end
	Ui.text({
		Name = "Name",
		Text = def.name,
		Body = true,
		Weight = "heavy",
		TextSize = size,
		TextColor3 = if mine then LINE else GREY,
		TextWrapped = two,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(5, 105),
		Size = UDim2.new(1, -10, 0, if two then 34 else 20),
		ZIndex = 3,
		Parent = b,
	})
	if mine then
		Kit.icon("check", b, 26, { Name = "Got", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -4), ZIndex = 5 })
	else
		local items, bg, fg = source(def, restoParts)
		local chip = Kit.chip(b, items, bg, fg, { Name = "Where", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -7), ZIndex = 3 }, 13)
		chip.Size = UDim2.fromOffset(math.min(chip.Size.X.Offset, TILE_W - 10), chip.Size.Y.Offset)
	end
end

-- Draws the book into `parent` (the Cars page's content area). onFind: a missing car was tapped.
function Collection.draw(parent: Instance, ctx: any, onFind: (string) -> ())
	local s = store.useGame.getState()
	local owned: { [string]: any } = {}
	for _, c in s.cars do
		owned[c.model] = owned[c.model] or c
	end
	local claimed: { [string]: boolean } = {}
	for _, id in s.claimedSets or {} do
		claimed[id] = true
	end
	local total = 0
	for _, def in data.CARS do
		if owned[def.id] then
			total += 1
		end
	end
	local doneSets = 0
	for _, set in data.CAR_SETS do
		if claimed[set.id] then
			doneSets += 1
		end
	end

	-- A light sheet over the showroom, like the web's book page, standing on a blue side.
	local holder = Ui.new("Frame", { Name = "Book", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(1, -24, 1, -20), BackgroundTransparency = 1, ZIndex = 2, Parent = parent }, {
		Ui.new("UISizeConstraint", { MaxSize = Vector2.new(920, math.huge) }),
	})
	Ui.new("Frame", { Name = "Side", Position = UDim2.fromOffset(0, 5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2b5cb5"), ZIndex = 2, Parent = holder }, { Ui.corner(18) })
	local sheet = Ui.new("Frame", { Name = "Sheet", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#eef4fb"), ZIndex = 2, Parent = holder }, {
		Ui.corner(18),
		Ui.stroke(2.5, Color3.fromHex("#2b5cb5")),
	})

	-- Progress: cars found (a big bar with the count inside) and sets done.
	local head = Ui.new("Frame", { Name = "Head", Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 44), BackgroundTransparency = 1, ZIndex = 3, Parent = sheet })
	Kit.icon("car", head, 44, { Position = UDim2.fromOffset(0, 0) })
	local setsChip = Kit.chip(head, { { kind = "check", text = `{doneSets} / {#data.CAR_SETS}` } }, "#ffffff", "#1b2a4a", { Name = "Sets", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) }, 20)
	Ui.stroke(2, Color3.fromHex("#a9bfdd")).Parent = setsChip
	local chipW = setsChip.Size.X.Offset
	bar(head, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 56, 0.5, 0), Size = UDim2.new(1, -(56 + chipW + 14), 0, 32) }, total / math.max(1, #data.CARS), `{total} / {#data.CARS}`, { "#ffd54f", "#ff9800" }, 22)

	local list = Ui.scroller({ Name = "Sets", Position = UDim2.fromOffset(6, 66), Size = UDim2.new(1, -18, 1, -76), ZIndex = 3, Parent = sheet })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	Ui.new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), Parent = list })

	for i, set in data.CAR_SETS do
		local have = data.setOwned(set, s.cars)
		local done = claimed[set.id] == true
		local ready = not done and have == #set.cars
		local edge = Color3.fromHex(if ready then "#ffb300" elseif done then "#7cb342" else "#a9bfdd")
		-- Five cars to a row (fits every screen's sheet), so each card has a known height: no
		-- AutomaticSize under a raised card's scale-sized side.
		local rows = math.ceil(#set.cars / PER_ROW)
		local box = Ui.new("Frame", {
			Name = set.id,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 10 + HEAD_H + 10 + rows * TILE_H + (rows - 1) * 10 + 14),
			BackgroundColor3 = if ready then Ui.GILT elseif done then Color3.fromHex("#f1f8e9") else Ui.WHITE,
			ZIndex = 3,
			Parent = list,
		}, {
			Ui.corner(16),
			Ui.stroke(if ready then 3 else 2, edge),
		})
		-- A raised card: a solid side in the outline's colour under it. (Its side and fill are
		-- children, so what's on the card goes in a body of its own, out of any list layout.)
		Ui.lift(box, 4, edge)
		local body = Ui.new("Frame", { Name = "Body", Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1, ZIndex = 3, Parent = box }, {
			Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})

		-- Header: the set's picture in a tile, its name and a bar of cars found under it, the
		-- reward on the right, then Claim (ready) or a big tick (done).
		local header = Ui.new("Frame", { Name = "Header", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, HEAD_H), BackgroundTransparency = 1, ZIndex = 3, Parent = body })
		local tile = Ui.new("Frame", {
			Name = "Tile",
			Size = UDim2.fromOffset(HEAD_H, HEAD_H),
			BackgroundColor3 = Color3.fromHex(if ready then "#ffe082" elseif done then "#c5e1a5" else "#dbe8f8"),
			ZIndex = 3,
			Parent = header,
		}, { Ui.corner(14) })
		Ui.text({ Text = set.icon, TextSize = 36, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = tile })

		local rewards = Kit.chip(header, {
			{ kind = "coin", text = Ui.commas(set.coins) },
			{ kind = "bucks", text = Ui.commas(set.bucks) },
			{ kind = "trophy", text = Ui.commas(set.trophies) },
		}, if done then "#e3eedb" else "#eef3fa", "#14213d", { Name = "Reward" }, 18)
		local rw = rewards.Size.X.Offset
		local actionW = if ready then 136 elseif done then 48 else 0
		rewards.AnchorPoint = Vector2.new(1, 0.5)
		rewards.Position = UDim2.new(1, -(actionW + (if actionW > 0 then 12 else 0)), 0.5, 0)
		if done then
			-- Already paid: the reward fades, a big tick stands at the end.
			for _, d in rewards:GetDescendants() do
				if d:IsA("TextLabel") then
					d.TextTransparency = 0.45
				elseif d:IsA("ImageLabel") then
					d.ImageTransparency = 0.45
				end
			end
			Kit.icon("check", header, 48, { Name = "Done", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
		elseif ready then
			local _shadow, face = Kit.button({ Name = "Claim", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 2), Size = UDim2.fromOffset(136, 52), Parent = header }, "green", { { text = "CLAIM" } }, function()
				-- (The game's own toast says it, with the prizes: a second one here stacked on top of it.)
				Remote.act("claimSet", set.id)
			end, 22)
			Ui.shine(face)
		end

		local left = HEAD_H + 14
		local room = UDim2.new(1, -(left + rw + actionW + 36), 0, 0)
		local title = Ui.text({
			Name = "Title",
			Text = set.name,
			TextSize = 26,
			TextColor3 = LINE,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(left, 0),
			Size = UDim2.new(room.X.Scale, room.X.Offset, 0, 32),
			ZIndex = 3,
			Parent = header,
		})
		-- (A long name on a narrow screen shrinks rather than being cut off.)
		Ui.new("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 16, Parent = title })
		title.TextScaled = true
		bar(header, { Position = UDim2.fromOffset(left, 36), Size = UDim2.fromOffset(180, 26) }, have / math.max(1, #set.cars), `{have} / {#set.cars}`, if done or ready then { "#7ccf5a", "#3f9a2e" } else { "#64b5f6", "#1e88e5" }, 18)

		local grid = Ui.new("Frame", { Name = "Cars", LayoutOrder = 2, Size = UDim2.fromOffset(PER_ROW * TILE_W + (PER_ROW - 1) * 10, rows * TILE_H + (rows - 1) * 10), BackgroundTransparency = 1, ZIndex = 3, Parent = body }, {
			Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(TILE_W, TILE_H), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for j, model in set.cars do
			car(grid, j, model, owned[model], s.restoParts or {}, onFind)
		end
	end
end

return Collection
