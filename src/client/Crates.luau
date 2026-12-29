--!strict
-- The Crate Depot, as the web game's CratesPanel (ui/Crates.tsx, crates.css): the depot in 3D
-- (CrateScene) behind a compact picker docked along the bottom (on a wide screen, standing on the
-- right with the crate on the left): the four crates, their odds (tap a slice for what it holds)
-- and the Open and ×10 buttons. Opening asks the server (server/Crates), which rolls with the web
-- game's own code; the crate shakes on the lift while it waits, then strains, bursts and its prize
-- rises out of it. A single open ends on the prize's card; ×10 opens the first nine quickly, the
-- rarest last, with a strip of the ten along the top, then shows all ten to pick through.
--
-- Where Roblox's rules restrict paid random items (PolicyService, shared/Policy), crates bought
-- with gems are hidden (unless one was won free, which still opens) and a line says why; coin
-- crates are as usual. The odds are always on show. The server checks the same rule
-- (server/Crates), so this is only the menu's side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local crates = require(Game.crates) :: any
local hats = require(Game.hats) :: any
local callCards = require(Game.callCards) :: any
local resto = require(Game.resto) :: any
local cups = require(Game.cups) :: any
local raceCar = require(Game.raceCar) :: any
local Policy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Policy"))
local GemCrates = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GemCrates")) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local Thumb = require(script.Parent.Thumb)
local CallCardArt = require(script.Parent.CallCardArt)
local CrateScene = require(script.Parent.CrateScene)
local Arrive = require(script.Parent.Arrive)
local Motion = require(script.Parent.Motion)
local RarityBg = require(script.Parent.RarityBg)
local TownCamera = require(script.Parent.TownCamera) :: any
local Square = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownSquare")) :: any

-- Whether this player is on foot by the hub's Crate Carousel already.
local function nearHubCrates(): boolean
	local ch = Players.LocalPlayer.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - Square.hubCrates().Position).Magnitude < 90
end

local Crates = {}

-- The dock's dark glass (rgba(24,18,38,.82)) and the prize card's (rgba(20,14,32,.9)).
local DOCK = Color3.fromHex("#181226")
local CARD = Color3.fromHex("#140e20")
local DROP_ICON = { coins = "🪙", dupe = "🪙", skindupe = "🪙", piecedupe = "🪙", mod = "⚙️", skin = "🎨", car = "🚗", hat = "🎩", callcard = "🃏", piece = "🧩" }
local HEADER = 113

-- What the depot is doing, kept between redraws (the Cars page redraws on every new town):
-- the crate picked, the phase, opens still to show, whether the one showing is up, a ×10 run
-- (its prizes, how far it's got, the prize picked in its summary and how the crate on the lift
-- opens), the cars as they were before a part prize and which slice of the odds is open.
type State = {
	pick: string,
	phase: CrateScene.Phase,
	queue: { any },
	shown: boolean,
	ten: { any }?,
	tenAt: number,
	summary: number?,
	tenPace: CrateScene.Pace,
	chained: boolean,
	carsAt: { any },
	odds: string?,
	freeRun: boolean,
}
local state: State = { pick = "street", phase = "idle", queue = {}, shown = false, ten = nil, tenAt = 1, summary = nil, tenPace = "quick", chained = false, carsAt = {}, odds = nil, freeRun = false }
-- The free source that opens every free crate of the picked kind (server/Crates ALL), ten at a time.
local ALL = "*"
local MAX_ALL = 10
-- The open depot's redraw, the draw count (a redraw replaces the last; leaving the tab doesn't),
-- and the ×10 run's next-crate timer.
local live: (() -> ())? = nil
local drawn = 0
local timer = 0

-- This player's Roblox rules (they arrive as Player attributes from the server).
local function rules(): any
	local me = Players.LocalPlayer
	return Policy.fromAttributes(function(name)
		return me:GetAttribute(name)
	end)
end
local NO_BUY = "💎 Gem crates aren't available where you live"

local function redraw()
	if live then
		live()
	end
end

-- ── Little pieces ────────────────────────────────────────────────────────────────────────────────

-- A price: the coin and the amount, or the gem and the amount, side by side.
local function money(parent: Instance, def: any, level: number, n: number, size: number, color: Color3?, props: { [string]: any }?): Frame
	local p = crates.crateCost(def, level)
	local row = Ui.new("Frame", { Size = UDim2.fromOffset(0, size + 2), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 6, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for k, v in (props or {}) :: { [string]: any } do
		(row :: any)[k] = v
	end
	if p.coins > 0 then
		local ic = Icons.draw("coin", row, size)
		ic.LayoutOrder = 1
		ic.ZIndex = 6
		for _, d in ic:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 6
			end
		end
	else
		Ui.text({ Text = "💎", TextSize = size * 0.9, LayoutOrder = 1, Size = UDim2.fromOffset(size, size), ZIndex = 6, Parent = row })
	end
	local amount = if p.coins > 0 then p.coins * n else p.bucks * n
	local label = Ui.compact(amount)
	Ui.text({ Text = label, TextSize = size, TextColor3 = color or Ui.WHITE, LayoutOrder = 2, Size = UDim2.fromOffset(Ui.textWidth(label, size) + 2, size + 2), ZIndex = 6, Parent = row })
	return row
end

local function moneyWidth(def: any, level: number, n: number, size: number): number
	local p = crates.crateCost(def, level)
	return size + 3 + Ui.textWidth(Ui.compact(if p.coins > 0 then p.coins * n else p.bucks * n), size) + 2
end

-- A crate drawn like crates.css .crate-ico: planks, two bands and the glow round it.
local function crateIcon(parent: Instance, def: any, w: number, h: number, props: { [string]: any }): Frame
	local plank = h / 30 * 7
	local f = Ui.new("Frame", { Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromHex(def.look.wood), ClipsDescendants = false, ZIndex = 6, Parent = parent }, {
		Ui.corner(4),
		Ui.stroke(2.5, Color3.fromHex(def.look.glow), 0.35),
	})
	for k, v in props do
		(f :: any)[k] = v
	end
	if def.id == "diamond" then
		Ui.new("UIGradient", { Rotation = 45, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#b3e5fc")),
			ColorSequenceKeypoint.new(0.45, Color3.fromHex("#4fc3f7")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#e1f5fe")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#29b6f6")),
		}), Parent = f })
	else
		if def.id == "gold" then
			f.BackgroundColor3 = Color3.fromHex("#ffd54f")
		end
		-- Plank seams every 7 of 30 units.
		local y = plank - 1
		while y < h - 1 do
			Ui.new("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = if def.id == "gold" then Color3.fromHex("#b8860b") else Ui.BLACK, BackgroundTransparency = if def.id == "gold" then 0 else 0.65, BorderSizePixel = 0, ZIndex = 6, Parent = f })
			y += plank
		end
	end
	local band = Color3.fromHex(def.look.band)
	local bh = math.max(3, h * 4 / 30)
	Ui.new("Frame", { Position = UDim2.new(0, -1, 0, h * 5 / 30), Size = UDim2.new(1, 2, 0, bh), BackgroundColor3 = band, BorderSizePixel = 0, ZIndex = 7, Parent = f }, { Ui.corner(1) })
	Ui.new("Frame", { Position = UDim2.new(0, -1, 1, -h * 5 / 30 - bh), Size = UDim2.new(1, 2, 0, bh), BackgroundColor3 = band, BorderSizePixel = 0, ZIndex = 7, Parent = f }, { Ui.corner(1) })
	Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, bh, 1, 0), BackgroundColor3 = band, BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 7, Parent = f })
	return f
end

-- (Daily Rewards draws its crates with this too: Panels/Login.)
Crates.crateIcon = function(parent: Instance, id: string, w: number, h: number, props: { [string]: any }): Frame?
	local def = crates.crateDef(id)
	return if def then crateIcon(parent, def, w, h, props) else nil
end

-- A dark rounded piece of the dock (rgba(24,18,38,.82), a faint white edge).
local function glass(parent: Instance, props: { [string]: any }, edge: Color3?, edgeAlpha: number?, thick: number?): Frame
	local f = Ui.new("Frame", { BackgroundColor3 = DOCK, BackgroundTransparency = 0.18, ZIndex = 5, Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(thick or 2, edge or Ui.WHITE, edgeAlpha or 0.75),
	})
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

-- The web's white "sell" button: red letters, a red edge (Done).
local function sell(parent: Instance, props: { [string]: any }, text: string, onClick: () -> (), textSize: number?): Frame
	local p = table.clone(props)
	p.Parent = parent
	local shadow = Ui.button(p, "white", onClick, { radius = 12, stroke = 2, drop = 2, dark = 0.2, strokeColor = Color3.fromHex("#d6283b"), text = text, textSize = textSize or 15, textColor = Color3.fromHex("#d6283b") })
	return shadow
end

-- A small green (or blue "alt") button sized to its text.
local function small(parent: Instance, order: number, text: string, kind: string, onClick: () -> (), size: number?, h: number?): Frame
	local ts = size or 15
	local w = Ui.textWidth(text, ts) + 22
	local shadow = Ui.buy({ LayoutOrder = order, Size = UDim2.fromOffset(w, h or 34), ZIndex = 6, Parent = parent }, text, kind, onClick, ts)
	return shadow
end

-- ── What a prize is ──────────────────────────────────────────────────────────────────────────────

-- What a prize is called, the line over it, and its icon (ui/Crates.tsx usePrizeInfo).
local function prizeInfo(d: any, cars: { any }): (string, string, string)
	local k = d.kind
	if k == "coins" then
		-- (Amounts with their coin, not the word "coins": the picture says it.)
		return Ui.commas(d.coins), if d.jackpot then "Jackpot!" else "", "🪙"
	elseif k == "dupe" then
		return `🪙 {Ui.commas(d.coins)}`, `{data.carDef(d.model).name}, already yours`, "🔁"
	elseif k == "skin" or k == "skindupe" then
		local def = crates.skinOf(d.skin, d.part)
		local kind = if d.part then "Mod Paint" elseif d.skin == data.CUSTOM_PAINT.id then "Unlock" else "Car Paint"
		local name = if def then def.name else ""
		if k == "skindupe" then
			return `🪙 {Ui.commas(d.coins)}`, `{name} {kind}, already yours`, "🎨"
		end
		local tier = if def then data.SKIN_TIERS[def.tier].name:lower() else ""
		return `{name} {kind}`, `New {tier} {kind:lower()}!`, "🎨"
	elseif k == "car" then
		return data.carDef(d.model).name, "New car!", "🚗"
	elseif k == "piece" or k == "piecedupe" then
		local piece = resto.RESTO_PIECES[d.piece + 1]
		if k == "piecedupe" then
			return `🪙 {Ui.commas(d.coins)}`, `{piece.name}, already yours`, "🧩"
		elseif d.uid then
			return data.carDef(d.model).name, "Built! Secret car", "🧩"
		end
		local have = #resto.piecesOf(store.useGame.getState().restoParts or {}, d.model)
		return `{piece.icon} {piece.name} piece`, `{data.carDef(d.model).name} {have}/{resto.PIECE_COUNT}`, "🧩"
	elseif k == "hat" then
		local h = hats.hatDef(d.hat)
		return if h then h.name else "Hat", "New hat!", if h then h.icon else "🎩"
	elseif k == "callcard" then
		local c = callCards.callCardDef(d.card)
		return if c then c.name else "Call Card", `🃏 {if c and c.tier then callCards.TIER_NAME[c.tier] else ""} Call Card`, "🃏"
	end
	local mod = data.modDef(d.mod)
	local mine = nil
	for _, c in cars do
		if c.uid == d.car then
			mine = c
		end
	end
	return if mod then mod.name else "Part", if mine then `For your {data.carDef(mine.model).name}` else "New part", "⚙️"
end

-- The game's own coin in the middle of `parent` (Roblox has no 🪙 letter and draws a money bag).
local function coinPic(parent: Instance, size: number)
	local ic = Icons.draw("coin", parent, math.floor(size), nil, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	for _, d in ic:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 7
		end
	end
	ic.ZIndex = 7
end
-- A prize's little picture in the ×10 strip.
local function dropPic(parent: Instance, kind: string)
	local icon = DROP_ICON[kind] or "🪙"
	if icon == "🪙" then
		coinPic(parent, 22)
	else
		Ui.text({ Text = icon, TextSize = 20, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = parent })
	end
end
-- A prize's picture: the car itself for car prizes, a paint's swatch, otherwise its icon.
local function prizeArt(parent: Instance, d: any, w: number, h: number, icon: string, look: CrateScene.CarLook?)
	local model = if d.kind == "car" or d.kind == "dupe" or (d.kind == "piece" and d.uid) then d.model else nil
	if look and (d.kind == "skin" or d.kind == "skindupe" or d.kind == "hat" or d.kind == "mod") then
		model = look.model
	end
	if model and Thumb.has("Cars", model) then
		local color = if look then look.color elseif d.color then d.color else data.carDef(model).colors[1]
		local v = if look
			then Thumb.car(model, UDim2.fromOffset(w, h), { color = look.color, finish = look.finish, stripe = look.stripe }, look.hat, look.mods, nil, nil, look.skin, look.modSkin)
			else Thumb.new("Cars", model, UDim2.fromOffset(w, h), Color3.fromHex(color))
		v.AnchorPoint = Vector2.new(0.5, 0.5)
		v.Position = UDim2.fromScale(0.5, 0.5)
		v.ZIndex = 6
		v.Parent = parent
	elseif d.kind == "skin" or d.kind == "skindupe" then
		local def = crates.skinOf(d.skin, d.part)
		local tier = def and data.SKIN_TIERS[def.tier]
		local sw = math.min(w, h) * 0.8
		local f = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(sw, sw), BackgroundColor3 = Color3.fromHex(if tier then tier.color else "#9575cd"), ZIndex = 6, Parent = parent }, {
			if d.part then Ui.round() else Ui.corner(10),
			Ui.stroke(2, Ui.WHITE),
		})
		Ui.text({ Text = if d.part then "⚙️" else "🚗", TextSize = sw * 0.4, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(sw * 0.5, sw * 0.5), ZIndex = 6, Parent = f })
	elseif icon == "🪙" then
		coinPic(parent, math.min(w, h) * 0.8)
	else
		Ui.text({ Text = icon, TextSize = math.min(w, h) * 0.8, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), ZIndex = 6, Parent = parent })
	end
end

-- What's written over the depot arrives with the scene: each piece waits for its moment on one of
-- three clocks (seconds since the prize landed, since the ×10 results came up, or since a prize was
-- picked in them), glides up and fades in (client/Arrive). All of it is drawn beforehand, as the
-- crate starts to open, so nothing has to be built in the frame the prize lands.
-- And a fourth, "next": since the next crate started to fall, for the menu that comes up with it.
type Beat = "landed" | "results" | "picked" | "next"
local arrivals: { { item: Arrive.Item, beat: Beat, leave: number? } } = {}
-- (`leave`: when it fades away again, for a name in a ×10 run.)
local function arrive(gui: GuiObject, beat: Beat, opts: Arrive.Opts, leave: number?)
	table.insert(arrivals, { item = Arrive.new(gui, opts), beat = beat, leave = leave })
end
-- When the results came up and when one of them was picked, on the scene's clock (nil: not yet, the
-- prize cards are still up over the depot).
local resultsAt: number? = nil
local pickedAt: number? = nil
local nextAt: number? = nil
-- What was written over a prize, fading out as the prize leaves, and since when.
local going: { frame: Frame, items: { { item: Arrive.Item, at: number } }, since: number? }? = nil
-- The "tap to skip" words: there from the start, breathing slowly, gone as the prize lands.
local skipLabel: TextLabel? = nil

-- (How long ago the prize on the lift landed, kept for when it leaves.)
local lastLanded: number? = nil

local function pose(landed: number?, now: number)
	lastLanded = landed or lastLanded
	local still = Motion.reduced()
	local g = going
	if g then
		local since = g.since or now
		g.since = since
		local keep, back = 1 - math.clamp((now - since) / 0.2, 0, 1), 1 - math.clamp((now - since) / 0.34, 0, 1)
		for _, a in g.items do
			local it = a.item
			if it.solid then
				-- (A big card goes back the way it came.)
				it:pose(math.min(a.at, it.delay + it.len * back), 1)
			else
				it:pose(a.at, keep)
			end
		end
		if back <= 0 then
			g.frame:Destroy()
			going = nil
		end
	end
	for _, a in arrivals do
		local t = if a.beat == "landed" then landed elseif a.beat == "results" then resultsAt and now - resultsAt elseif a.beat == "next" then nextAt and now - nextAt else pickedAt and now - pickedAt
		local at = if t == nil then -math.huge elseif still and t >= 0 then math.huge else t
		local keep = if a.leave and t then 1 - math.clamp((t - a.leave) / 0.13, 0, 1) else 1
		a.item:pose(at, keep)
	end
	local s = skipLabel
	if s then
		local k = 1 - math.clamp(((landed or -10) + 0.4) / 0.3, 0, 1)
		-- (After Again: once the last prize's buttons have faded, not over them.)
		if nextAt then
			k *= math.clamp((now - nextAt) / 0.3, 0, 1)
		end
		s.Visible = k > 0
		local clear = 1 - k * (if still then 1 else 0.86 + 0.14 * math.cos(now * 3.2))
		s.TextTransparency = clear
		local edge = s:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Transparency = 1 - (1 - clear) * 0.8
		end
	end
end

-- ── The depot ────────────────────────────────────────────────────────────────────────────────────

-- Back to the crate on the lift, for a fresh visit (a prize already seen isn't shown again).
function Crates.reset()
	if state.phase ~= "wait" then
		state.phase = "idle"
		state.queue = {}
		state.shown = false
		state.ten = nil
		state.summary = nil
		state.odds = nil
		timer += 1
		if CrateScene.active() then
			CrateScene.run(crates.crateDef(state.pick) or crates.CRATES[1], "full")
		end
	end
end

-- The opens showing now: the one on the lift.
local function current(): any?
	local ten = state.ten
	if ten then
		return ten[state.summary or state.tenAt]
	end
	return state.queue[1]
end

-- The car a new paint, part or hat is shown on: your selected car, or else the one you race with.
local function paintCar(owned: { any }?): string?
	local s = store.useGame.getState()
	local cars = owned or state.carsAt
	for _, c in cars do
		if c.uid == s.selectedCar then
			return c.uid
		end
	end
	local rc = raceCar.raceCarOf(cars, s.raceCar)
	return rc and rc.uid
end

local function lookOf(o: any): CrateScene.CarLook?
	return o and CrateScene.prizeLook(o.drop, state.carsAt, paintCar())
end

-- Asks for the parts of the car new parts and paints are shown on, so they're in before a crate opens.
local function fetchPaintCar()
	local cars = store.useGame.getState().cars
	local uid = paintCar(cars)
	for _, c in cars do
		if c.uid == uid then
			task.spawn(Remote.meshesFor, c.model)
			return
		end
	end
end

-- Keeps the crate shaking (HOLD seconds at most) until the prize's car parts are in: without them
-- the car rose out of the crate bare and its new part popped on after.
local HOLD = 3
local function awaitParts(o: any)
	local look = lookOf(o)
	if not look or CrateScene.partsHere(look) then
		return
	end
	task.spawn(CrateScene.fetchParts, look)
	local start = os.clock()
	while not CrateScene.partsHere(look) and os.clock() - start < HOLD do
		task.wait(0.05)
	end
end

-- What stands behind a crate: the best cars it can give you that you don't have yet, best first (a
-- second one only turns into coins). With fewer than three left, its rarest paints on your own car
-- fill in.
local function bestCars(def: any, level: number): { any }
	local have = {}
	for _, c in store.useGame.getState().cars do
		have[c.model] = true
	end
	local list = {}
	for _, o in crates.carOdds(def, level) do
		local car = data.carDef(o.model)
		if car.id == o.model and not have[o.model] then
			table.insert(list, { car = car, worth = crates.carWorth(car) })
		end
	end
	table.sort(list, function(a, b)
		return if a.worth ~= b.worth then a.worth > b.worth else a.car.id < b.car.id
	end)
	-- (Each in the strongest of its own colours that isn't close to one already standing there.)
	local out, hues = {}, {}
	for i = 1, math.min(6, #list) do
		local car = list[i].car
		local color, best = car.colors[1], -1
		for _, c in car.colors do
			local rgb = Color3.fromHex(c)
			local h, s, v = rgb:ToHSV()
			-- (A dark blue disappears against the back wall.)
			local score = s * v * (0.4 + 0.3 * rgb.R + 0.59 * rgb.G + 0.11 * rgb.B)
			for _, other in hues do
				local far = math.abs(h - other)
				if math.min(far, 1 - far) < 0.08 then
					score *= 0.3
				end
			end
			if score > best then
				color, best = c, score
			end
		end
		table.insert(hues, (Color3.fromHex(color):ToHSV()))
		table.insert(out, { model = car.id, color = color })
	end
	if #out < 3 then
		local s = store.useGame.getState()
		local got = {}
		for _, id in crates.crateOwnedSkins(s) do
			got[id] = true
		end
		local paints = {}
		for _, o in crates.skinOdds(def) do
			if not o.part and not got[o.id] and o.id ~= data.CUSTOM_PAINT.id then
				table.insert(paints, o)
			end
		end
		table.sort(paints, function(a, b)
			return if a.p ~= b.p then a.p < b.p else a.id < b.id
		end)
		for i = 1, math.min(3 - #out, #paints) do
			local look = CrateScene.prizeLook({ kind = "skin", skin = paints[i].id }, s.cars, paintCar(s.cars))
			if look then
				table.insert(out, look)
			end
		end
		-- (Then its hats, on your car: a new town's Street Crate holds two or three cars and no paint.)
		local worn = {}
		for _, id in s.hats or {} do
			worn[id] = true
		end
		for _, h in hats.crateHats(def.id) do
			if #out < 3 and not worn[h.id] then
				local look = CrateScene.prizeLook({ kind = "hat", hat = h.id }, s.cars, paintCar(s.cars))
				if look then
					table.insert(out, look)
				end
			end
		end
	end
	return out
end

-- Has the parts of every car these prizes are shown on sent over while the first crate opens.
local function fetchParts(list: { any })
	for _, o in list do
		local look = lookOf(o)
		if look and look.mods and #look.mods > 0 then
			task.spawn(CrateScene.fetchParts, look)
		end
	end
end

-- How long a quick crate's prize stays up in a ×10 run, and the last one's.
local RUN_HOLD, LAST_HOLD = 0.66, 1.6

local function onReveal()
	-- (Its name, buttons and slot in the strip are drawn already, waiting for this.)
	state.shown = true
	local ten = state.ten
	-- (One crate's prize is shown on the turntable, named, with its buttons under it. It used to be
	-- covered straight away by a face-down card of the same prize to flip.)
	if ten and state.summary == nil then
		-- A quick crate's prize stays up long enough to read, then the next one drops in; the last one stays
		-- up a little longer before the summary comes up under it.
		timer += 1
		local my = timer
		task.delay(if state.tenAt == #ten then LAST_HOLD else RUN_HOLD, function()
			if my == timer then
				Crates.tenNext()
			end
		end)
	end
end

-- Puts the open showing now on the lift: a fresh crate drops in (or with `keep`, the one already
-- on the lift opens) and bursts into its prize.
local function showOpen(pace: CrateScene.Pace, keep: boolean?)
	local o = current()
	if not o then
		return
	end
	if not keep then
		CrateScene.run(crates.crateDef(o.crate) or crates.crateDef(state.pick), pace)
	end
	-- (Over the name and the buttons or the ×10 run's strip; the results have the cards too.)
	CrateScene.raise(if state.ten == nil or state.summary == nil then 1 else 1.5)
	CrateScene.update("open", o.drop, lookOf(o), onReveal)
end

-- The ×10 results: all ten prizes as cards under the best one, on one page.
local function toResults()
	local _, now = CrateScene.times()
	resultsAt, pickedAt = now, now
end

-- ×10: the next crate, or after the last one the summary, with the rarest prize on the lift.
function Crates.tenNext()
	local ten = state.ten
	if not ten or state.summary ~= nil then
		return
	end
	timer += 1
	state.shown = false
	if state.tenAt < #ten then
		state.tenAt += 1
		state.tenPace = if state.tenAt == #ten then "full" else "quick"
		showOpen(state.tenPace)
	else
		state.summary = #ten
		CrateScene.raise(1.5)
		toResults()
	end
	redraw()
end

local function tenSkip()
	local ten = state.ten
	if not ten then
		return
	end
	timer += 1
	state.shown = false
	state.summary = #ten
	state.tenPace = "show"
	showOpen("show")
	toResults()
	redraw()
end

local function inspect(i: number)
	if i == state.summary then
		return
	end
	state.summary = i
	state.tenPace = "show"
	showOpen("show")
	local _, now = CrateScene.times()
	pickedAt = now
	redraw()
end

-- Done with what's shown: the next prize handed over late, or back to the crates.
local function nextOne()
	if state.phase ~= "open" then
		return
	end
	timer += 1
	state.shown = false
	if #state.queue > 1 then
		table.remove(state.queue, 1)
		state.phase = "open"
		showOpen("full")
		redraw()
		return
	end
	state.queue = {}
	state.ten = nil
	state.summary = nil
	state.phase = "idle"
	CrateScene.run(crates.crateDef(state.pick) or crates.CRATES[1], "full")
	redraw()
end

-- Opens `count` crates. Again chains straight into the next open: the prizes clear, a fresh crate
-- drops on the lift and shakes while the server rolls, and the menu only comes back if it fails.
local function go(count: number, free: string?, chain: boolean?)
	if state.phase ~= (if chain then "open" else "idle") then
		return
	end
	timer += 1
	local def = crates.crateDef(state.pick)
	local before = store.useGame.getState().cars
	if chain then
		state.chained = true
		state.shown = false
		state.queue = {}
		state.ten = nil
		state.summary = nil
		CrateScene.run(def, "full")
	end
	state.phase = "wait"
	state.freeRun = free == ALL
	CrateScene.update("wait")
	redraw()
	task.spawn(function()
		local got = Remote.crate(def.id, free, count)
		state.chained = false
		if not got or #got == 0 then
			state.phase = "idle"
			CrateScene.update("idle")
			redraw()
			return
		end
		state.shown = false
		if count > 1 and #got > 1 then
			-- The ten were rolled in order; they're shown rarest last, on the cars as they are now.
			state.carsAt = store.useGame.getState().cars
			local order = crates.revealOrder(got)
			fetchParts(order)
			awaitParts(order[1])
			state.ten = order
			state.tenAt = 1
			state.summary = nil
			state.tenPace = "quick"
			state.phase = "open"
			showOpen("quick")
		else
			state.carsAt = before
			awaitParts(got[1])
			state.queue = got
			state.phase = "open"
			showOpen("full", true)
		end
		redraw()
	end)
end

-- A tap on the depot moves things along: the crate opening jumps to its prize, and in a ×10 run a
-- prize shown goes on to the next.
local function tap()
	if state.phase ~= "open" then
		return
	end
	if state.ten and state.summary == nil then
		if state.shown then
			Crates.tenNext()
		else
			CrateScene.skip()
		end
	elseif not state.ten and not state.shown then
		CrateScene.skip()
	end
end

-- The odds a crate shows: coins, hats, Call Cards, parts, paints, cars and resto-mod pieces (rarest
-- last), and on a tap what each can hold.
local function odds(dock: Instance, order: number, def: any, s: any, width: number): number
	local level = s.level
	local ownedHats = {}
	for _, h in s.hats or {} do
		ownedHats[h] = true
	end
	local hatList = {}
	for _, h in hats.crateHats(def.id) do
		table.insert(hatList, { h = h, have = ownedHats[h.id] == true })
	end
	local hatsLeft = 0
	for _, x in hatList do
		if not x.have then
			hatsLeft += 1
		end
	end
	local cardsHave = {}
	for _, c in s.callCards or {} do
		cardsHave[c] = true
	end
	local cardList, cardW = {}, 0
	for _, c in callCards.crateCallCards(def.id) do
		table.insert(cardList, { x = c, have = cardsHave[c.id] == true })
		if not cardsHave[c.id] then
			cardW += callCards.CALL_WEIGHT[c.tier]
		end
	end
	local o = crates.crateOddsShown(def, level, hatsLeft > 0, cardW > 0)
	-- Parts that can drop now first, then the crate's own parts that can't (locked, owned or no fit).
	local now, nowList = {}, {}
	for _, x in crates.modChoices(def, level, s.cars) do
		for _, id in x.mods do
			if not now[id] then
				now[id] = true
				table.insert(nowList, id)
			end
		end
	end
	local noParts = #nowList == 0
	local slices = {
		{ "coins", "🪙", o.coins, "#f9a825", "#c17900" },
		{ "hat", "🎩", o.hat, "#c9a98f", "#8d6e63" },
		{ "card", "🃏", o.card, "#b388ff", "#7c4dff" },
		{ "mod", if noParts then "🔧🪙" else "🔧", o.mod, "#9575cd", "#5e35b1" },
		{ "skin", "✨", o.skin, "#ec407a", "#ad1457" },
		{ "car", "🚗", o.car, "#ff9800", "#e65100" },
		{ "piece", "🧩", o.piece, "#26c6da", "#00838f" },
	}
	-- Every pill is as wide as its label (and its drawn arrow, for the ones a tap opens), and what
	-- room is left goes out evenly, so no pill is squeezed. (The coins' share of the row used to
	-- follow its odds, which left the others cramped; and the "▾" arrow showed as an empty box.)
	local ARROW = 10
	local shown = {}
	for _, sl in slices do
		local pct = (sl[3] :: any) :: number
		if pct > 0 or sl[1] == "car" then
			table.insert(shown, { sl = sl, label = `{sl[2]} {pct}%`, arrow = sl[1] ~= "coins" })
		end
	end
	local inner = width - 14
	local gap = 4
	-- One row when every label fits at full size; else two rows (Garage, Gold and Diamond have
	-- most kinds: one row squeezed their words to 12px). If a row still won't fit, smaller text,
	-- and then every pill in it gives up the same share.
	local rowsOf: { { any } } = { shown }
	local textSize = 17
	local function widths(size: number, pad: number): boolean
		local fits = true
		for _, row in rowsOf do
			local free = inner - gap * (#row - 1)
			local all = 0
			for _, x in row do
				x.need = Ui.textWidth(x.label, size) + pad + (if x.arrow then ARROW + 3 else 0)
				all += x.need
			end
			if all > free then
				fits = false
			end
			for _, x in row do
				x.w = if all > free then x.need * free / all else x.need + (free - all) / #row
			end
		end
		return fits
	end
	if not widths(17, 14) and #shown > 3 then
		local half = math.ceil(#shown / 2)
		local a, b = {}, {}
		for k, x in shown do
			table.insert(if k <= half then a else b, x)
		end
		rowsOf = { a, b }
	end
	if not widths(17, 14) then
		textSize = 14
		widths(14, 8)
	end
	local ROW = 36
	local extra = (#rowsOf - 1) * ROW
	-- A gem crate with every prize won (shared/GemCrates): nothing left to buy. And one with every
	-- car (or Legendary) won has no more to promise.
	local gem = GemCrates.is(def.id)
	local done = gem and GemCrates.left(def.id, GemCrates.ownedOf(s)) == 0
	local left = crates.pityLeft(def, (s.cratePity or {})[def.id] or 0)
	if gem and not GemCrates.promises(def.id, GemCrates.ownedOf(s)) then
		left = nil
	end
	local open = state.odds
	local listH = if open then 148 else 0
	local h = 10 + 32 + extra + (if left or done then 28 else 0) + listH
	local box = glass(dock, { Name = "Odds", LayoutOrder = order, Size = UDim2.new(1, 0, 0, h) })
	local x, rowN, i = 7, 0, 0
	for r, rowList in rowsOf do
		x = 7
		rowN = r - 1
		for _, it in rowList do
			i += 1
			local sl = it.sl
			local pill = Ui.new(if sl[1] == "coins" then "Frame" else "TextButton", { Name = sl[1], LayoutOrder = i, Position = UDim2.fromOffset(x, 5 + rowN * ROW), Size = UDim2.fromOffset(it.w, 32), BackgroundColor3 = Ui.WHITE, ZIndex = 6, Parent = box }, {
				Ui.corner(9),
				Ui.gradient(sl[4] :: string, sl[5] :: string),
			})
			if pill:IsA("TextButton") then
				pill.Text = ""
				pill.AutoButtonColor = false
				pill.Activated:Connect(function()
					state.odds = if state.odds == sl[1] then nil else sl[1]
					redraw()
				end)
			end
			if sl[1] == "mod" and noParts then
				Ui.new("UIStroke", { Thickness = 0, Parent = pill })
				pill.BackgroundTransparency = 0.35
			end
			-- The label and, on a pill that opens, a drawn arrow (down, or up while open), centred together.
			local row = Ui.new("Frame", { Name = "Label", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6, Parent = pill }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			Ui.text({ Text = it.label, TextSize = textSize, LayoutOrder = 1, Size = UDim2.fromOffset(Ui.textWidth(it.label, textSize) + 2, 32), ZIndex = 6, Parent = row })
			if it.arrow then
				local a = Icons.draw(if open == sl[1] then "chevronUp" else "chevronDown", row, ARROW)
				a.LayoutOrder = 2
				a.ZIndex = 6
			end
			x += it.w + gap
		end
	end
	if done then
		Ui.text({ Text = "✔ All won!", TextSize = 17, Position = UDim2.fromOffset(0, 40 + extra), Size = UDim2.new(1, 0, 0, 26), ZIndex = 6, Parent = box })
	elseif left then
		-- When a top prize is certain: the next crate, or within so many.
		local what = if def.pity.tier == "legendary" then "Legendary" elseif def.pity.tier == "car" then "Car" else "Rare paint"
		Ui.text({ Name = "Sure", Text = if left <= 1 then `{what} in the next one!` else `{what} within {left} crates`, TextSize = 17, TextColor3 = Color3.fromHex("#ffd54f"), Position = UDim2.fromOffset(0, 40 + extra), Size = UDim2.new(1, 0, 0, 26), ZIndex = 6, Parent = box })
	end
	if not open then
		return h
	end
	-- What the open slice can hold.
	local list = Ui.scroller({ Position = UDim2.new(0, 6, 1, -listH - 4), Size = UDim2.new(1, -12, 0, listH), ZIndex = 6, Parent = box })
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(66, 62), CellPadding = UDim2.fromOffset(4, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local n = 0
	local function cell(art: (Frame) -> (), text: string, dim: boolean?, tint: string?): Frame
		n += 1
		local c = Ui.new("Frame", { LayoutOrder = n, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.92, ZIndex = 6, Parent = list }, { Ui.corner(8) })
		local top = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, ZIndex = 6, Parent = c })
		art(top)
		Ui.text({ Text = text, TextSize = 14, TextColor3 = Color3.fromHex(tint or "#ffffff"), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(2, 41), Size = UDim2.new(1, -4, 0, 18), ZIndex = 6, Parent = c })
		if dim then
			for _, d in c:GetDescendants() do
				if d:IsA("TextLabel") then
					d.TextTransparency = 0.5
				elseif d:IsA("ViewportFrame") then
					d.ImageTransparency = 0.55
				end
			end
		end
		return c
	end
	local function emoji(t: string): (Frame) -> ()
		return function(f: Frame)
			Ui.text({ Text = t, TextSize = 28, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = f })
		end
	end
	local function pct(p: number): string
		return if p < 0.1 then string.format("%.2f", p) elseif p < 1 then string.format("%.1f", p) else string.format("%d", math.round(p))
	end
	local have = {}
	for _, c in s.cars do
		have[c.model] = true
	end
	local function carArt(model: string): (Frame) -> ()
		return function(f: Frame)
			if Thumb.has("Cars", model) then
				local d = data.carDef(model)
				local v = Thumb.new("Cars", model, UDim2.fromOffset(60, 40), Color3.fromHex(d.colors[1]))
				v.AnchorPoint = Vector2.new(0.5, 0.5)
				v.Position = UDim2.fromScale(0.5, 0.5)
				v.ZIndex = 6
				v.Parent = f
			else
				emoji("🚗")(f)
			end
		end
	end
	if open == "car" then
		local carList = crates.carOdds(def, level)
		table.sort(carList, function(a, b)
			return a.p > b.p
		end)
		for _, c in carList do
			cell(carArt(c.model), if gem and have[c.model] then "✔" elseif have[c.model] then `🪙 {pct(c.p * o.car)}%` else `{pct(c.p * o.car)}%`, have[c.model])
		end
		local locked = {}
		-- (A gem crate's cars come at any level.)
		for _, d in if gem then {} else crates.homeCars(def) do
			if d.unlockLevel > level then
				table.insert(locked, d)
			end
		end
		table.sort(locked, function(a, b)
			return a.unlockLevel < b.unlockLevel
		end)
		for _, d in locked do
			cell(carArt(d.id), `🔒{d.unlockLevel}`, true, "#cfd8dc")
		end
		if #carList == 0 and #locked == 0 then
			cell(emoji("🚫"), "None yet", true)
		end
	elseif open == "mod" then
		local slotIcon = {}
		for _, sl in data.MOD_SLOTS do
			slotIcon[sl.id] = sl.icon
		end
		for _, id in nowList do
			local m = data.modDef(id)
			cell(emoji(slotIcon[m.slot] or "🔧"), m.name, false, "#d1c4e9")
		end
		for _, m in crates.homeMods(def) do
			if not now[m.id] then
				cell(emoji(slotIcon[m.slot] or "🔧"), if m.unlockLevel > level then `🔒{m.unlockLevel}` else m.name, true, "#d1c4e9")
			end
		end
	elseif open == "hat" then
		for _, e in hatList do
			cell(emoji(e.h.icon), if e.have then "✔" else `{pct(o.hat / math.max(1, hatsLeft))}%`, e.have)
		end
	elseif open == "card" then
		for _, e in cardList do
			cell(function(f: Frame)
				-- A still swatch of the card's scene, edged in its tier (the web's crate-cc).
				local sw = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 34), BackgroundColor3 = Ui.WHITE, ZIndex = 6, Parent = f }, {
					Ui.corner(6),
					Ui.stroke(2, Ui.WHITE),
				})
				CallCardArt.chip(sw, e.x.id, 40 / 34)
			end, if e.have then "✔" else `{pct(o.card * callCards.CALL_WEIGHT[e.x.tier] / math.max(1, cardW))}%`, e.have)
		end
	elseif open == "skin" then
		local owned = {}
		local st = { level = level, claimedSets = s.claimedSets, skins = s.skins, modSkins = s.modSkins }
		for _, id in crates.crateOwnedSkins(st) do
			owned["b:" .. id] = true
		end
		for _, id in data.ownedModSkins(st) do
			owned["p:" .. id] = true
		end
		local skinList = crates.skinOdds(def)
		table.sort(skinList, function(a, b)
			return a.p > b.p
		end)
		for _, e in skinList do
			local key = (if e.part then "p:" else "b:") .. e.id
			local tier = data.SKIN_TIERS[e.def.tier]
			cell(function(f: Frame)
				-- The paint itself, in a ring of its tier's colour.
				local c = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Ui.WHITE, ZIndex = 6, Parent = f }, {
					Ui.round(),
					Ui.stroke(3, Color3.fromHex(tier.color)),
				})
				;(require(script.Parent.SkinShop) :: any).swatch(c, e.id, e.def.swatch)
			end, if gem and owned[key] then "✔" else `{pct(e.p * o.skin)}%`, owned[key], "#e1bee7")
		end
	elseif open == "piece" then
		for _, d in resto.restoCars() do
			local got = #resto.piecesOf(s.restoParts or {}, d.id)
			local done = have[d.id] == true
			cell(carArt(d.id), if d.unlockLevel > level then `🔒{d.unlockLevel}` elseif done then "✔" else `{got}/{resto.PIECE_COUNT}`, d.unlockLevel > level, "#80deea")
		end
	end
	return h
end

-- The prize's own buttons: they leave the crates for the Garage with the prize on try-on there,
-- on the car it's for; the Garage's own buttons fit it.
local function prizeActions(row: Instance, d: any, ctx: any, sz: number?, h: number?)
	local car = paintCar()
	local function garage(uid: string?, tab: string)
		if uid then
			ctx.open("cars", { car = uid, tab = tab })
		end
	end
	if d.kind == "callcard" then
		local worn = store.useGame.getState().callCard == d.card
		small(row, 1, if worn then "✔" else "Use it", "garage", function()
			if not worn then
				Remote.act("equipCallCard", d.card)
				redraw()
			end
		end, sz, h)
	elseif d.kind == "mod" then
		small(row, 1, "Fit it", "green", function()
			garage(d.car, "mods")
		end, sz, h)
	elseif d.kind == "skin" and car then
		small(row, 1, "Use it", "garage", function()
			garage(car, if d.part then "mods" else "paint")
		end, sz, h)
	elseif d.kind == "hat" and car then
		small(row, 1, "Wear it", "garage", function()
			garage(car, "hats")
		end, sz, h)
	elseif (d.kind == "car" or (d.kind == "piece" and d.uid)) and d.uid then
		small(row, 1, "Garage", "garage", function()
			garage(d.uid, "tune")
		end, sz, h)
	end
end

-- ── The results look (2026-12-09 "Roblox hit" pass) ───────────────────────────────────────────────
-- Prizes are named the way big hatch screens do it: a rarity ribbon and one huge name under the
-- prize on the lift, big rarity-coloured cards for a ×10, and three big buttons.

local RARITY = { "COMMON", "RARE", "EPIC", "LEGENDARY" }
-- Card faces by tier (top, bottom), and the edge round them.
local RARITY_FACE = { { "#7fd8ff", "#1e88e5" }, { "#c9a7ff", "#7c3aed" }, { "#ff9be8", "#d81b9c" }, { "#ffe680", "#ff9800" } }
local RARITY_EDGE = { "#bfeaff", "#e6d6ff", "#ffd3f4", "#ffe07a" }
local INK = Color3.fromHex("#120c2a")
-- How lively each tier's card window is (client/RarityBg looks).
local CARD_RANK = { "uncommon", "rare", "epic", "legendary" }
-- Kinds that are only ever won once (a car, a built resto car), worth a NEW! tag; turned to coins
-- because they were already yours, a DUPE tag.
local function tagOf(d: any): (string?, string?)
	local k = d.kind
	if k == "car" or (k == "piece" and d.uid) then
		return "NEW!", "#ff3d57"
	elseif k == "dupe" or k == "skindupe" or k == "piecedupe" then
		return "DUPE", "#3a3f63"
	end
	return nil, nil
end

-- The name under the prize: rarity ribbon, the name in big outlined letters, and its short line.
-- Anchored by its bottom at `pos`; `big` is the name's text size. The ribbon arrives first, then the
-- name, then the line under it, on the clock `beat` (`quick`: in a ×10 run, and gone again at `leave`).
local function banner(root: Instance, d: any, pos: UDim2, big: number, maxW: number, beat: Beat, leave: number?, quick: boolean?): Frame
	local tier = crates.dropTier(d) + 1
	local title, sub = prizeInfo(d, state.carsAt)
	-- Coins (and prizes that turned to coins) show the coin itself beside the amount.
	local coin = d.coins ~= nil and (d.kind == "coins" or d.kind == "dupe" or d.kind == "skindupe" or d.kind == "piecedupe")
	if coin then
		title = `+{Ui.commas(d.coins)}`
	end
	local face = RARITY_FACE[tier]
	local size = big
	while size > 22 and Ui.textWidth(title, size) > maxW do
		size -= 2
	end
	local ribH = math.floor(big * 0.5)
	local subH = if sub ~= "" then math.floor(big * 0.42) else 0
	local h = ribH + size + 6 + subH
	local f = Ui.new("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 1), Position = pos, Size = UDim2.fromOffset(maxW, h), BackgroundTransparency = 1, ZIndex = 6, Parent = root })
	local rw = Ui.textWidth(RARITY[tier], ribH - 6) + 34
	local rib = Ui.new("Frame", { Name = "Rarity", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(rw, ribH), Rotation = -3, BackgroundColor3 = Ui.WHITE, ZIndex = 7, Parent = f }, {
		Ui.corner(10),
		Ui.stroke(3, Ui.WHITE),
		Ui.gradient(face[1], face[2]),
	})
	Ui.text({ Text = RARITY[tier], TextSize = ribH - 6, Size = UDim2.fromScale(1, 1), Stroke = 2, StrokeColor = INK, ZIndex = 8, Parent = rib })
	local line = Ui.new("Frame", { Name = "Line", Position = UDim2.fromOffset(0, ribH + 2), Size = UDim2.new(1, 0, 0, size + 4), BackgroundTransparency = 1, ZIndex = 7, Parent = f })
	local name = Ui.text({ Name = "Title", Text = title:upper(), TextSize = size, Size = UDim2.fromScale(1, 1), Stroke = 3.5, StrokeColor = INK, ZIndex = 7, Parent = line })
	if tier == 4 then
		Ui.new("UIGradient", { Rotation = 90, Color = Ui.seq("#ffffff", "#ffd54f"), Parent = name })
	end
	if coin then
		local tw = Ui.textWidth(title:upper(), size)
		local ic = Icons.draw("coin", line, size, nil, nil, UDim2.new(0.5, -tw / 2 - 2, 0.5, 0), Vector2.new(1, 0.5))
		for _, x in ic:GetDescendants() do
			if x:IsA("GuiObject") then
				x.ZIndex = 8
			end
		end
		ic.ZIndex = 8
	end
	if quick then
		arrive(rib, beat, { delay = -0.12, len = 0.3, dy = 14, span = h }, leave)
		arrive(line, beat, { delay = -0.08, len = 0.34, dy = 20, span = h }, leave)
	else
		arrive(rib, beat, { delay = 0, len = 0.6, dy = 22, span = h }, leave)
		arrive(line, beat, { delay = 0.1, len = 0.65, dy = 34, span = h }, leave)
	end
	if subH > 0 then
		local under = Ui.text({ Name = "Under", Text = sub:upper(), TextSize = subH, TextColor3 = Color3.fromHex(RARITY_EDGE[tier]), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, subH + 2), Stroke = 2.5, StrokeColor = INK, ZIndex = 7, Parent = f })
		arrive(under, beat, { delay = if quick then 0 else 0.28, len = if quick then 0.3 else 0.6, dy = if quick then 12 else 20, span = h }, leave)
	end
	return f
end

-- A row's buttons fade in one after the other, left to right, once the name is there.
local function rowArrives(row: Instance, beat: Beat, delay: number)
	local buttons = {}
	for _, b in row:GetChildren() do
		if b:IsA("GuiObject") then
			table.insert(buttons, b)
		end
	end
	table.sort(buttons, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i, b in buttons do
		-- (In a holder that keeps its place in the row: one still to come mustn't shift the others.)
		local holder = Ui.new("Frame", { Name = "Place", LayoutOrder = b.LayoutOrder, Size = b.Size, BackgroundTransparency = 1, ZIndex = 6, Parent = row })
		b.Parent = holder
		arrive(b, beat, { delay = delay + (i - 1) * 0.08, len = 0.55, dy = 16, span = math.max(1, b.Size.Y.Offset) })
	end
end

-- A big button row (centred at `x`): the prize's own action, Again, Done.
local function bigRow(root: Instance, x: number, bottom: number, h: number): Frame
	return Ui.new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 1, -bottom), Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 6, Parent = root }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

-- Green "Again" with its price (or Free/Next), `ts` text size, `h` tall.
local function againButton(row: Instance, order: number, label: string, priced: boolean, def: any, level: number, n: number, ts: number, h: number, onClick: () -> ())
	local w = Ui.textWidth(label, ts) + 36 + (if priced then moneyWidth(def, level, n, ts) else 0)
	local _, face = Ui.buy({ LayoutOrder = order, Size = UDim2.fromOffset(w, h), ZIndex = 6, Parent = row }, if priced then "" else label, "green", onClick, ts)
	if priced then
		local line = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, ts + 6), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 6, Parent = face }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		Ui.text({ Text = label, TextSize = ts, LayoutOrder = 1, Size = UDim2.fromOffset(Ui.textWidth(label, ts), ts + 4), Stroke = 2, StrokeColor = Color3.fromHex("#0f2a12"), ZIndex = 6, Parent = line })
		money(line, def, level, n, ts, nil, { LayoutOrder = 2 })
	end
end

-- One prize as a big card in the ×10 results: rarity face, the prize in a dark window, its name.
local summaryPopped: any = nil
local function prizeCard(parent: Instance, i: number, d: any, x: number, y: number, cw: number, ch: number, sel: boolean, pop: boolean, rise: number, span: number): TextButton
	local tier = crates.dropTier(d) + 1
	local face = RARITY_FACE[tier]
	local card = Ui.new("TextButton", { Name = `Tile{i}`, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + cw / 2, y + ch / 2 - (if sel then 12 else 0)), Size = UDim2.fromOffset(cw, ch), BackgroundTransparency = 1, ZIndex = 6, Parent = parent })
	-- Its solid side, a few px under its face. (Both are pieces of the card: a child always draws over
	-- its parent, and the side darkened the whole face.)
	Ui.new("Frame", { Name = "Side", Position = UDim2.fromOffset(0, 6), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex(face[2]):Lerp(Ui.BLACK, 0.45), ZIndex = 5, Parent = card }, {
		Ui.corner(16),
	})
	Ui.new("Frame", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, ZIndex = 6, Parent = card }, {
		Ui.corner(16),
		Ui.stroke(if sel then 5 else 3, if sel then Ui.WHITE else Color3.fromHex(RARITY_EDGE[tier])),
		Ui.gradient(face[1], face[2]),
	})
	local pad = math.max(5, math.floor(cw * 0.06))
	local winH = math.floor(ch * 0.62)
	local win = Ui.new("Frame", { Name = "Art", Position = UDim2.fromOffset(pad, pad), Size = UDim2.new(1, -pad * 2, 0, winH), BackgroundColor3 = INK, ZIndex = 7, Parent = card }, {
		Ui.corner(12),
		Ui.stroke(2, Ui.WHITE, 0.6),
	})
	local title, _, icon = prizeInfo(d, state.carsAt)
	local coinish = d.kind == "coins" or d.kind == "skindupe" or d.kind == "piecedupe"
	if coinish then
		local ic = Icons.draw("coin", win, math.floor(winH * 0.62), nil, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		for _, x2 in ic:GetDescendants() do
			if x2:IsA("GuiObject") then
				x2.ZIndex = 8
			end
		end
		ic.ZIndex = 8
	else
		local look = if d.kind == "skin" or d.kind == "hat" or d.kind == "mod" then CrateScene.prizeLook(d, state.carsAt, paintCar()) else nil
		prizeArt(win, d, cw - pad * 2 - 4, winH - 4, icon, look)
		for _, x2 in win:GetDescendants() do
			if x2:IsA("GuiObject") then
				x2.ZIndex = 8
			end
		end
	end
	-- Its rarity glowing behind it in the dark window (client/RarityBg, compact): a soft glow for
	-- every prize, slow rays from Rare, a twinkle or two on the rarest.
	RarityBg.new(win, { corner = 12, compact = true, focus = Vector2.new(0.5, 0.5) }):show({ rank = CARD_RANK[tier], color = Color3.fromHex(face[1]) }, not pop)
	-- What kind of prize it is, where the picture alone can't say (a paint, a part, a hat).
	local badge = if d.kind == "mod" then "⚙️" elseif d.kind == "skin" then "🎨" elseif d.kind == "hat" then "🎩" elseif d.kind == "callcard" then "🃏" else nil
	if badge then
		local bs = math.floor(winH * 0.34)
		Ui.text({ Text = badge, TextSize = bs, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2), Size = UDim2.fromOffset(bs + 2, bs + 2), ZIndex = 9, Parent = win })
	end
	-- Coins show their amount in the big face; everything else its name.
	local line = if coinish or d.kind == "dupe" then `+{Ui.compact(d.coins or 0)}` elseif d.kind == "skin" then (crates.skinOf(d.skin, d.part) or { name = title }).name else title
	local nameH = ch - winH - pad * 2
	local ts = if coinish or d.kind == "dupe" then math.min(26, math.floor(nameH * 0.8)) else math.min(17, math.floor(nameH * 0.48))
	-- A long name shrinks until it fits in two lines (it spilled up over the picture).
	while ts > 11 and Ui.textWidth(line, ts) > (cw - 10) * (if coinish or d.kind == "dupe" then 1 else 1.75) do
		ts -= 1
	end
	Ui.text({ Name = "Name", Text = line, TextSize = ts, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, LineHeight = 0.95, Position = UDim2.fromOffset(3, pad + winH + 2), Size = UDim2.new(1, -6, 0, nameH), Stroke = 2, StrokeColor = INK, ZIndex = 7, Parent = card })
	local tag, tagColor = tagOf(d)
	if tag and tagColor then
		local tw = Ui.textWidth(tag, 16) + 16
		local t = Ui.new("Frame", { Name = "Tag", Position = UDim2.fromOffset(-8, -12), Size = UDim2.fromOffset(tw, 24), Rotation = -8, BackgroundColor3 = Color3.fromHex(tagColor), ZIndex = 10, Parent = card }, {
			Ui.corner(8),
			Ui.stroke(2, Ui.WHITE),
		})
		Ui.text({ Text = tag, TextSize = 16, Size = UDim2.fromScale(1, 1), Stroke = 1.5, StrokeColor = INK, ZIndex = 11, Parent = t })
	end
	-- One by one, left to right, up from under the screen at full size.
	arrive(card, "results", { delay = (i - 1) * 0.045, len = 0.75, dy = rise, span = span, solid = true })
	return card
end

function Crates.draw(parent: Instance, ctx: any)
	drawn += 1
	local me = drawn
	local root = Ui.new("Frame", { Name = "Depot", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = parent })
	-- The depot shows through the page (under its header and tabs): fit the 3D view to that.
	local hud = ctx.gui :: GuiObject
	local function area(): { x: number, y: number, w: number, h: number }
		local h = if hud and hud.Size.Y.Offset > 0 then hud.Size.Y.Offset else 800
		return { x = 0, y = HEADER / h, w = 1, h = (h - HEADER) / h }
	end
	local panel = parent:FindFirstAncestor("Panel") or parent
	local fresh = not CrateScene.active()
	CrateScene.enter(area(), hud, panel)
	fetchPaintCar()
	if fresh then
		Crates.reset()
		CrateScene.run(crates.crateDef(state.pick) or crates.CRATES[1], "full")
	end

	local function drawAll()
		local starts = CrateScene.nextAt()
		if starts and starts ~= nextAt then
			-- A prize is leaving: its name, cards and buttons fade out with it.
			if going then
				going.frame:Destroy()
			end
			local over = Ui.new("Frame", { Name = "Going", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6, Parent = root })
			local items = {}
			local landed, now = lastLanded, select(2, CrateScene.times()) :: number
			for _, a in arrivals do
				local top: Instance = a.item.gui
				while top.Parent and top.Parent ~= root and top.Parent ~= over do
					top = top.Parent
				end
				if top.Parent and a.item.gui.Visible and not a.leave then
					top.Parent = over
					local t = if a.beat == "landed" then landed elseif a.beat == "results" then resultsAt and now - resultsAt else pickedAt and now - pickedAt
					table.insert(items, { item = a.item, at = t or math.huge })
				end
			end
			for _, d in over:GetDescendants() do
				if d:IsA("GuiButton") then
					d.Active = false
					d.Interactable = false
				end
			end
			going = { frame = over, items = items, since = nil }
		end
		nextAt = starts
		table.clear(arrivals)
		skipLabel = nil
		for _, c in root:GetChildren() do
			if not (going and c == going.frame) then
				c:Destroy()
			end
		end
		local s = store.useGame.getState()
		local level = s.level
		local free = s.freeCrates or {}
		local function freeOf(id: string): { string }
			local out = {}
			for _, f in free do
				if cups.freeCrateOf(f) == id then
					table.insert(out, f)
				end
			end
			return out
		end
		-- The crates shown: a gem crate that can't be bought here only while one is free.
		local r = rules()
		local restricted = false
		local shownCrates = {}
		for _, c in crates.CRATES do
			if Policy.canBuyCrate(r, c.pay) or #freeOf(c.id) > 0 then
				table.insert(shownCrates, c)
			end
			restricted = restricted or not Policy.canBuyCrate(r, c.pay)
		end
		local def = crates.crateDef(state.pick) or crates.CRATES[1]
		if not table.find(shownCrates, def) then
			def = shownCrates[1]
			if state.phase == "idle" and def.id ~= state.pick then
				state.pick = def.id
				CrateScene.run(def, "full")
			end
		end
		if state.phase == "idle" then
			CrateScene.showPrizes(bestCars(def, level))
		end
		local buyable = Policy.canBuyCrate(r, def.pay)
		local freeHere = freeOf(def.id)
		local wide = CrateScene.wide()
		local W = if hud and hud.Size.X.Offset > 0 then hud.Size.X.Offset else 1280
		local H = (if hud and hud.Size.Y.Offset > 0 then hud.Size.Y.Offset else 800) - HEADER
		local dockW = if wide then 384 else math.min(520, W - 16)
		-- Where things over the crate centre: left of middle on a wide screen.
		local midX = if wide then 0.37 else 0.5

		-- A tap anywhere on the depot moves an opening along.
		if state.phase == "open" then
			local catcher = Ui.new("TextButton", { Name = "Tap", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4, Parent = root })
			catcher.Activated:Connect(tap)
		end

		-- Coins and gems: along the top, or (on a tall screen, where the top is the depot's sign) on
		-- the dock over the crates.
		local function wallet(parentOf: Instance, props: { [string]: any })
			local w = Ui.new("Frame", { Name = "Wallet", Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 6, Parent = parentOf }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for k, v in props do
				(w :: any)[k] = v
			end
			for i, kind in { "coins", "bucks" } do
				local amount = Ui.compact(if kind == "coins" then s.coins else s.bucks)
				local pill = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(24 + Ui.textWidth(amount, 15) + 12, 26), BackgroundColor3 = Color3.fromHex("#120c1c"), BackgroundTransparency = 0.3, ZIndex = 6, Parent = w }, {
					Ui.round(),
					Ui.stroke(2, Ui.WHITE, 0.4),
				})
				if kind == "coins" then
					local ic = Icons.draw("coin", pill, 16, nil, nil, UDim2.fromOffset(5, 5))
					for _, d in ic:GetDescendants() do
						if d:IsA("GuiObject") then
							d.ZIndex = 6
						end
					end
					ic.ZIndex = 6
				else
					Ui.text({ Text = "💎", TextSize = 14, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(18, 18), ZIndex = 6, Parent = pill })
				end
				Ui.text({ Text = amount, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -24, 1, 0), ZIndex = 6, Parent = pill })
			end
		end
		if wide then
			wallet(root, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10) })
		end

		local open = current()
		-- A Call Card prize stands over the lift, full size, with your race car's card art, its middle
		-- `mid` down the page and `ch` tall.
		local function liftCard(mid: number, ch: number)
			local def2 = callCards.callCardDef((open :: any).drop.card)
			local glow = if def2 and def2.tier == "legendary" then "#ffb300" elseif def2 and def2.tier == "epic" then "#b388ff" else "#5aa9ff"
			local cardF = Ui.new("Frame", { Name = "CardOnLift", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(midX, mid), Size = UDim2.fromOffset(ch * 5 / 6, ch), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = root }, {
				Ui.corner(20),
				Ui.stroke(4, Color3.fromHex(glow)),
			})
			-- The card with your race car standing on its ground (the web's CallCardShowcase).
			CallCardArt.showcase(cardF, (open :: any).drop.card, { aspect = 5 / 6 })
			-- (It comes up out of the crate as it bursts; nothing else stands on the lift.)
			local quick = state.ten ~= nil and state.tenPace == "quick"
			if state.summary ~= nil then
				arrive(cardF, "picked", { len = 0.8, dy = 90, span = H })
			else
				arrive(cardF, "landed", { delay = if quick then -0.3 else -0.75, len = if quick then 0.4 else 0.8, dy = 90, span = H })
			end
		end
		if state.phase == "open" and state.ten and open and open.drop.kind == "callcard" then
			local ch = math.min(H * (if wide then 0.52 else 0.4), if wide then 420 else 340)
			if state.summary ~= nil and not wide then
				ch = math.min(H * 0.32, 280)
			end
			liftCard(if wide then 0.5 else (if state.summary ~= nil then 0.32 else 0.37), ch)
		end

		if state.phase == "open" and not state.ten then
			skipLabel = Ui.text({ Name = "Skip", Text = "Tap to skip", TextSize = 22, TextTransparency = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(240, 30), Stroke = 2, StrokeTransparency = 0.2, ZIndex = 6, Parent = root })
		end

		if state.phase == "open" and open and not state.ten then
			-- One prize: its name under it, big, and three big buttons.
			local d = open.drop
			local bh = if wide then 56 else 48
			local ts = if wide then 26 else 22
			local row = bigRow(root, midX, 18, bh)
			prizeActions(row, d, ctx, ts, bh)
			-- (Again only for the crate still picked: a free gem crate, once opened, leaves the dock.)
			local rest = #state.queue > 1
			local againFree = #freeHere > 0
			local againDef = crates.crateDef(open.crate) or def
			if rest or (open.crate == def.id and (againFree or (buyable and level >= def.unlockLevel))) then
				local label = if rest then "Next" elseif againFree then `🎁 Free {#freeHere}` else "Again "
				againButton(row, 2, label, not (rest or againFree), againDef, level, 1, ts, bh, function()
					if rest then
						nextOne()
					else
						go(1, freeHere[1], true)
					end
				end)
			end
			sell(row, { LayoutOrder = 3, Size = UDim2.fromOffset(Ui.textWidth("Done", ts) + 40, bh), ZIndex = 6 }, "Done", nextOne, ts)
			local up = 18 + bh + 22
			local isCard = d.kind == "callcard"
			local size = if isCard then (if wide then 44 else 36) elseif wide then 60 else 44
			local named = banner(root, d, UDim2.new(midX, 0, 1, -up), size, math.min(W * (if wide then 0.6 else 0.92), 760), "landed")
			if isCard then
				-- (The card fills the space over its name.)
				local space = H - up - named.Size.Y.Offset
				liftCard(space / 2 / H, math.min(space - 36, if wide then 420 else 340))
			end
			rowArrives(row, "landed", 0.45)
			return
		end

		local ten = state.ten
		if ten and state.summary == nil then
			-- A ×10 run: a slot per crate along the bottom (clear of the depot's sign), lit with each prize's icon once it's out.
			-- (The slot of the crate on the lift lights up as its prize lands.)
			local at = state.tenAt - 1
			local step = 42
			local long = #ten * step + 12
			-- (Over to the left on a narrow screen, clear of the skip button.)
			local stripX = math.min(midX * W, W - 92 - long / 2)
			local strip = Ui.new("Frame", { Name = "TenStrip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, stripX, 1, -24), Size = UDim2.fromOffset(long, 52), BackgroundColor3 = INK, BackgroundTransparency = 0.2, ZIndex = 5, Parent = root }, {
				Ui.corner(26),
				Ui.stroke(3, Ui.WHITE, 0.5),
			})
			for i, o in ten do
				local tier = crates.dropTier(o.drop) + 1
				local got = i <= at
				local nowOn = i == at + 1
				local dot = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(6 + (i - 1) * step + step / 2, 26), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = if got then Color3.fromHex(RARITY_FACE[tier][2]) else INK, BackgroundTransparency = if got then 0 else 0.3, ZIndex = 6, Parent = strip }, {
					Ui.round(),
					Ui.stroke(3, if got then Color3.fromHex(RARITY_EDGE[tier]) else Ui.WHITE, if got or nowOn then 0 else 0.7),
				})
				if nowOn then
					local lit = Ui.new("Frame", { Name = "Lit", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex(RARITY_FACE[tier][2]), ZIndex = 6, Parent = dot }, {
						Ui.round(),
						Ui.stroke(3, Color3.fromHex(RARITY_EDGE[tier])),
					})
					dropPic(lit, o.drop.kind)
					arrive(lit, "landed", { delay = -0.1, len = 0.35 })
				elseif got then
					dropPic(dot, o.drop.kind)
				end
			end
			if open and open.drop.kind ~= "callcard" then
				-- The name of the prize just shown, for a moment, between it and the strip.
				banner(root, open.drop, UDim2.new(midX, 0, 1, -90), if wide then 48 else 36, math.min(W * (if wide then 0.6 else 0.92), 700), "landed", if state.tenPace == "quick" then RUN_HOLD - 0.18 else LAST_HOLD - 0.12, state.tenPace == "quick")
			end
			local _, skipFace = Ui.button({ Name = "TenSkip", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -22), Size = UDim2.fromOffset(60, 60), ZIndex = 6, Parent = root }, "navy", tenSkip, { radius = 30, stroke = 3, drop = 4, strokeColor = Ui.WHITE, text = "⏭", textSize = 28, flat = true })
			skipFace.Name = "Skip"
			return
		elseif ten and state.summary ~= nil then
			-- The ×10 results: all ten prizes as big rarity cards along the bottom (two rows of five
			-- on a narrow screen), the one on the lift raised and named over them.
			local n = #ten
			local perRow = if wide and W >= 1000 then n else math.ceil(n / 2)
			local rows = math.ceil(n / perRow)
			local gap = 12
			local cw = math.floor(math.min(132, (W - 32 - (perRow - 1) * gap) / perRow))
			local ch = math.floor(cw * 1.2)
			local bh = if wide then 56 else 46
			local ts = if wide then 26 else 21
			local gridW = perRow * cw + (perRow - 1) * gap
			local gridH = rows * ch + (rows - 1) * (gap + 6)
			local grid = Ui.new("Frame", { Name = "Summary", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(16 + bh + 22)), Size = UDim2.fromOffset(gridW, gridH), BackgroundTransparency = 1, ZIndex = 5, Parent = root })
			-- A dark wash up from the bottom so the cards and names stand off the depot floor.
			local wash = Ui.new("Frame", { Name = "Wash", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, gridH + bh + 160), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 4, Parent = root }, {
				Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) }) }),
			})
			arrive(wash, "results", { len = 0.6 })
			local pop = summaryPopped ~= ten
			summaryPopped = ten
			for i, o in ten do
				local col, rowN = (i - 1) % perRow, math.floor((i - 1) / perRow)
				local card = prizeCard(grid, i, o.drop, col * (cw + gap), rowN * (ch + gap + 6), cw, ch, i == state.summary, pop, gridH + bh + 70, gridH)
				card.Activated:Connect(function()
					inspect(i)
				end)
			end
			local picked = ten[state.summary]
			local row = bigRow(root, 0.5, 16, bh)
			if picked then
				prizeActions(row, picked.drop, ctx, ts, bh)
				if picked.drop.kind ~= "callcard" then
					-- (Beside the prize on a wide screen, so it doesn't cover it.)
					banner(root, picked.drop, UDim2.new(if wide then 0.7 else midX, 0, 1, -(16 + bh + 22 + gridH + (if wide then 50 else 26))), if wide then 56 else 36, W * (if wide then 0.46 else 0.92), "picked")
				end
			end
			if state.freeRun and #freeHere > 0 then
				-- More free crates of this kind still waiting: the next ten.
				againButton(row, 2, `🎁 Open all {#freeHere}`, false, def, level, 1, ts, bh, function()
					go(math.min(MAX_ALL, #freeHere), ALL, true)
				end)
			elseif buyable and level >= def.unlockLevel and not state.freeRun then
				againButton(row, 2, "Again ×10 ", true, def, level, 10, ts, bh, function()
					go(10, nil, true)
				end)
			end
			sell(row, { LayoutOrder = 3, Size = UDim2.fromOffset(Ui.textWidth("Done", ts) + 40, bh), ZIndex = 6 }, "Done", nextOne, ts)
			rowArrives(row, "results", 0.7)
			return
		end
		if state.phase == "open" or state.chained then
			return
		end

		-- ── The dock: the crates, their odds and the buttons ─────────────────────────────────────
		-- (Wide, it stands clear of the HUD's right-hand column of buttons, which stays on screen:
		-- tiles 56 wide, centred 52 in from the edge.)
		-- (And below the coins and gems in the corner.)
		local WALLET = if wide then 34 else 0
		local dock = Ui.new("Frame", { Name = "Dock", AnchorPoint = if wide then Vector2.new(1, 0.5) else Vector2.new(0.5, 1), Position = if wide then UDim2.new(1, -94, 0.5, WALLET / 2) else UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(dockW, 0), BackgroundTransparency = 1, ZIndex = 5, Parent = root }, {
			Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local total = 0
		if not wide then
			local holder = Ui.new("Frame", { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, ZIndex = 5, Parent = dock })
			wallet(holder, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0) })
			total += 26 + 6
		end
		-- The crates (all four, unless gem crates can't be bought here): four across, or two by two
		-- on a wide screen.
		local cols = if wide then math.min(2, #shownCrates) else #shownCrates
		local rows = math.ceil(#shownCrates / cols)
		local tabH = if wide then 112 else 92
		local pickH = rows * tabH + (rows - 1) * 6
		local pick = Ui.new("Frame", { Name = "Pick", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, pickH), BackgroundTransparency = 1, ZIndex = 5, Parent = dock })
		local tw = (dockW - 6 * (cols - 1)) / cols
		for i, c in shownCrates do
			local sel = c.id == def.id
			local nFree = #freeOf(c.id)
			local locked = level < c.unlockLevel
			local col, rowN = (i - 1) % cols, math.floor((i - 1) / cols)
			local tab = Ui.new("TextButton", { Name = c.id, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(col * (tw + 6), rowN * (tabH + 6) + (if sel then -3 else 0)), Size = UDim2.fromOffset(tw, tabH), BackgroundColor3 = if sel then Color3.fromHex("#3c285a") else DOCK, BackgroundTransparency = if sel then 0.08 else 0.18, ZIndex = 5, Parent = pick }, {
				Ui.corner(14),
				Ui.stroke(2, Ui.WHITE, if sel then 0 else 0.75),
			})
			if sel then
				-- Its drop shadow and soft glow.
				Ui.new("Frame", { Position = UDim2.fromOffset(0, 4), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.65, ZIndex = 4, Parent = tab }, { Ui.corner(14) })
			end
			-- The crate itself: the depot's own 3D model turning slowly (Kegan, 2026-12-15: the tiles
			-- show the real crates), the flat drawing only if the model can't be made.
			local iconH = if wide then 60 else 48
			-- (Crate, name and price centred up and down in the tile: they sat 4 px high.)
			local iconY = 6
			local icon: GuiObject = Ui.new("Frame", { Name = "Crate", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, iconY), Size = UDim2.fromOffset(math.floor(iconH * 1.25), iconH), BackgroundTransparency = 1, ZIndex = 6, Parent = tab })
			local view = (require(script.Parent.RewardPic) :: any).crate3d(icon, c.id, 6)
			if view then
				if locked then
					view.ImageTransparency = 0.45
				end
			else
				icon:Destroy()
				iconY = if wide then 18 else 12
				icon = crateIcon(tab, c, 34, 30, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, iconY) })
			end
			if sel then
				TweenService:Create(icon, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.new(0.5, 0, 0, iconY - 2) }):Play()
			end
			local nameSize = if wide then 19 else 16
			Ui.text({ Text = (c.name:gsub(" Crate", "")), TextSize = nameSize, Position = UDim2.fromOffset(0, if wide then 66 else 54), Size = UDim2.new(1, 0, 0, nameSize + 2), ZIndex = 6, Parent = tab })
			local priceY, priceSize = if wide then 88 else 72, if wide then 16 else 15
			if nFree > 0 or locked then
				Ui.text({ Text = if nFree > 0 then `🎁 {nFree}` else `🔒 Lv {c.unlockLevel}`, TextSize = priceSize, TextColor3 = Color3.fromHex(if c.pay == "bucks" then "#b3e5fc" else "#ffe082"), Position = UDim2.fromOffset(0, priceY), Size = UDim2.new(1, 0, 0, priceSize + 2), ZIndex = 6, Parent = tab })
			else
				money(tab, c, level, 1, priceSize, Color3.fromHex(if c.pay == "bucks" then "#b3e5fc" else "#ffe082"), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, priceY - 1) })
			end
			if locked then
				tab.BackgroundTransparency = 0.45
				for _, d in tab:GetDescendants() do
					if d:IsA("TextLabel") then
						d.TextTransparency = 0.38
					end
				end
			end
			tab.Activated:Connect(function()
				if state.phase == "idle" and c.id ~= state.pick then
					state.pick = c.id
					state.odds = nil
					CrateScene.run(c, "full")
					redraw()
				end
			end)
		end
		total += pickH + 6
		total += odds(dock, 2, def, s, dockW) + 6

		-- Where gem crates can't be bought: one line saying so.
		if restricted then
			local note = glass(dock, { Name = "NoBuy", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 30) })
			Ui.text({ Text = NO_BUY, TextSize = 14, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = note })
			total += 30 + 6
		end

		-- Open, and ×10 for the price of ten.
		local buttons = Ui.new("Frame", { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, ZIndex = 5, Parent = dock })
		total += 52
		local gem = def.pay == "bucks"
		local waiting = state.phase ~= "idle"
		local lockedNow = #freeHere == 0 and level < def.unlockLevel
		-- Two or more free crates of this kind: "Open all" opens them together (ten a tap), in the
		-- place of ×10.
		local openAll = #freeHere >= 2
		local canTen = openAll or (buyable and level >= def.unlockLevel)
		local allText = "Open all"
		-- (Clear of each other's white outline and drop shadow: at 6 apart they looked joined.)
		local BUTTON_GAP = 14
		local tenW = if openAll then Ui.textWidth(allText, 22) + 40 elseif canTen then math.max(110, 34 + moneyWidth(def, level, 10, 17) + 24) else 0
		local _, openFace = Ui.button({ Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, if canTen then -(tenW + BUTTON_GAP) else 0, 1, -4), ZIndex = 5, Parent = buttons }, if gem then "gem" else "green", function()
			if not waiting then
				go(1, freeHere[1])
			end
		end, { radius = 16, stroke = 3, drop = 4, dark = 0.4, strokeColor = Ui.WHITE })
		openFace.Name = "Open"
		local line = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 6, Parent = openFace }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local openText = if waiting then "Opening…" elseif #freeHere > 0 then `🎁 Free {#freeHere}` elseif lockedNow then `🔒 Level {def.unlockLevel}` else "Open"
		Ui.text({ Text = openText, TextSize = 22, LayoutOrder = 1, Size = UDim2.fromOffset(Ui.textWidth(openText, 22), 26), Stroke = 2, ZIndex = 6, Parent = line })
		if not waiting and #freeHere == 0 and not lockedNow then
			money(line, def, level, 1, 22, nil, { LayoutOrder = 2 })
		end
		if waiting then
			openFace.AutoButtonColor = false
			for _, d in buttons:GetDescendants() do
				if d:IsA("UIGradient") then
					d.Color = Ui.seq("#9aa7a0", "#5f6e66")
				end
			end
		end
		if canTen then
			local _, tenFace = Ui.button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, tenW, 1, -4), ZIndex = 5, Parent = buttons }, if openAll then "green" else "ten", function()
				if not waiting then
					if openAll then
						go(math.min(MAX_ALL, #freeHere), ALL)
					else
						go(10)
					end
				end
			end, { radius = 16, stroke = 3, drop = 4, dark = 0.4, strokeColor = Ui.WHITE })
			if gem and not openAll then
				for _, d in tenFace:GetDescendants() do
					if d:IsA("UIGradient") then
						d.Color = Ui.seq("#7e57c2", "#311b92")
						break
					end
				end
			end
			local tl = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 6, Parent = tenFace }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local tenText = if openAll then allText else "×10"
			Ui.text({ Text = tenText, TextSize = 22, LayoutOrder = 1, Size = UDim2.fromOffset(Ui.textWidth(tenText, 22), 26), Stroke = 2, ZIndex = 6, Parent = tl })
			if not openAll then
				money(tl, def, level, 10, 17, nil, { LayoutOrder = 2 })
			end
			tenFace.Name = if openAll then "OpenAll" else "Ten"
		end
		-- The crates live in the hub (Kegan, 2026-12-10): walk there, to the Crate Carousel.
		if not nearHubCrates() then
			local walk = Ui.new("Frame", { Name = "GoHub", LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, ZIndex = 5, Parent = dock }, {
				Ui.new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			})
			small(walk, 1, "🚶 Go to the Hub crates", "garage", function()
				if waiting then
					return
				end
				task.spawn(function()
					local ok = Remote.social("walk", "crates")
					if ok then
						if ctx.setVisit then
							ctx.setVisit(nil)
						end
						if not TownCamera.isWalking() then
							TownCamera.setWalking(true, true)
						end
						ctx.close()
					end
				end)
			end, 15, 34)
			total += 34 + 6
		end
		dock.Size = UDim2.fromOffset(dockW, total)
		-- On a short window the dock ran off the bottom (the Hub crates button was cut in half):
		-- it shrinks to fit, keeping a margin above and below.
		-- (The room the dock has, in its own units: the depot area's height on screen over the
		-- dock's on-screen size per unit, as Star Pass measures its unit.)
		local room = H - 24 - WALLET
		local unit = if total > 0 then dock.AbsoluteSize.Y / total else 0
		if unit > 0 and root.AbsoluteSize.Y > 0 then
			room = root.AbsoluteSize.Y / unit - 24 - WALLET
		end
		if total > room then
			Ui.new("UIScale", { Scale = room / total, Parent = dock })
		end
		-- It comes up as the next crate falls in, not over the prize that's leaving.
		if nextAt then
			arrive(dock, "next", { delay = 0.1, len = 0.5, dy = 28, span = H })
		end
	end

	local function render()
		drawAll()
		pose(CrateScene.times())
	end
	CrateScene.onFrame = pose
	live = render
	-- The player's rules can arrive after the depot is drawn.
	local player = Players.LocalPlayer
	for _, name in { Policy.ATTR.ready, Policy.ATTR.paidRandomRestricted } do
		local conn = player:GetAttributeChangedSignal(name):Connect(function()
			if state.phase == "idle" and live == render then
				render()
			end
		end)
		root.Destroying:Connect(function()
			conn:Disconnect()
		end)
	end
	-- The window changed size: fit the 3D view and lay the dock out again.
	local cam = workspace.CurrentCamera
	local resize = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		CrateScene.refit(area())
		if live == render then
			render()
		end
	end)
	root.Destroying:Connect(function()
		resize:Disconnect()
		if live == render then
			live = nil
		end
		-- Leaving the tab (or the Cars page) gives the camera back; a redraw draws a new depot first.
		task.defer(function()
			if drawn == me then
				CrateScene.onFrame = nil
				table.clear(arrivals)
				skipLabel = nil
				CrateScene.leave()
			end
		end)
	end)
	render()
	return root
end

-- For tools/emulate/depot: picks a crate and opens it as a tap on Open or ×10 would.
function Crates.debugPick(id: string)
	state.pick = id
end
function Crates.debugOdds(kind: string)
	state.odds = kind
	redraw()
end
-- (Straight to the ×10 results.)
function Crates.debugResults()
	showOpen("show")
	local _, now = CrateScene.times()
	resultsAt, pickedAt = now, now
end
function Crates.debugDone()
	nextOne()
end
-- (Again: straight on into the next one.)
function Crates.debugAgain()
	go(1, nil, true)
end
function Crates.debugOpen(count: number)
	go(count)
end

return Crates
