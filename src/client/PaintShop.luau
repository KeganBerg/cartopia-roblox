--!strict
-- The garage's Paint tab (the web's PaintShop): tap a finish, colour or stripe to try it on the
-- car on the turntable, then buy the lot from the bar on top. Locked colours can be tried on too;
-- the bar then names the paint rival who has it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local mastery = require(Game.mastery) :: any
local paintRivals = require(Game.paintRivals) :: any
local Paint = require(ReplicatedStorage.Shared.Models.Paint)
local ColourPicker = require(script.Parent.ColourPicker)
local Remote = require(script.Parent.Remote)
local CrewPaint = require(ReplicatedStorage.Shared:WaitForChild("CrewPaint")) :: any
local Ui = require(script.Parent.Ui)
local Kit = require(script.Parent.GarageKit)
local Story = require(ReplicatedStorage.Shared.Story) :: any
local Quests = require(ReplicatedStorage.Shared.SideQuests) :: any

local PaintShop = {}

local LINE = Ui.LINE
local SOFT = Color3.fromHex("#607d8b")

-- How a swatch shows each finish (the web's SHEEN): light and dark bands over the colour, top
-- left to bottom right.
local SHEEN: { [string]: { { number } } } = {
	gloss = { { 0, 0.4 }, { 0.32, 1 }, { 1, 1 } },
	matte = {},
	chrome = { { 0, 0.35 }, { 0.38, 1 }, { 0.55, 0.6 }, { 0.78, 1 }, { 1, 0.45 } },
	gold = { { 0, 0.45 }, { 0.45, 1 }, { 0.7, 0.65 }, { 1, 1 } },
	diamond = { { 0, 0.3 }, { 0.35, 0.85 }, { 0.5, 0.45 }, { 0.7, 0.85 }, { 1, 0.35 } },
	galaxy = { { 0, 1 }, { 0.5, 0.75 }, { 1, 1 } },
	void = { { 0, 1 }, { 0.45, 0.8 }, { 0.55, 0.55 }, { 0.65, 0.8 }, { 1, 1 } },
	cosmic = { { 0, 0.5 }, { 0.3, 1 }, { 0.6, 0.6 }, { 1, 1 } },
}

local function sheen(parent: GuiObject, finish: string)
	local bands: { { number } } = SHEEN[finish] or {}
	if #bands == 0 then
		return
	end
	local glow = Ui.new("Frame", { Name = "Sheen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = parent.ZIndex, Parent = parent })
	local corner = parent:FindFirstChildOfClass("UICorner")
	if corner then
		Ui.new("UICorner", { CornerRadius = corner.CornerRadius, Parent = glow })
	end
	local keys = {}
	for _, b in bands do
		table.insert(keys, NumberSequenceKeypoint.new(b[1], b[2]))
	end
	Ui.new("UIGradient", { Rotation = 45, Transparency = NumberSequence.new(keys), Parent = glow })
	if finish == "galaxy" or finish == "cosmic" then
		-- A few stars.
		for _, at in { { 0.3, 0.3 }, { 0.7, 0.6 }, { 0.55, 0.2 } } do
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(at[1], at[2]), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = parent.ZIndex, Parent = parent }, { Ui.round() })
		end
	end
end

local header = Kit.header

local function grid(parent: Instance, order: number, cell: UDim2, pad: number): Frame
	return Ui.new("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 3, Parent = parent }, {
		Ui.new("UIGridLayout", { CellSize = cell, CellPadding = UDim2.fromOffset(pad, pad), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }),
	})
end

-- A round colour swatch (.dot.big) with the white ring and grey edge, an orange ring when picked.
local function dot(parent: Instance, order: number, name: string, color: Color3, sel: boolean, premium: boolean, onTap: () -> ()): TextButton
	local d = Ui.new("TextButton", { Name = name, Text = "", AutoButtonColor = false, LayoutOrder = order, BackgroundColor3 = color, ZIndex = 3, Parent = parent }, {
		Ui.round(),
		Ui.stroke(if sel then 3 else if premium then 2 else 1, if sel then Color3.fromHex("#ff9f1a") elseif premium then Color3.fromHex("#ffd54f") else Color3.fromHex("#90a4ae")),
	})
	Ui.new("Frame", { Name = "Ring", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = d }, { Ui.round(), Ui.stroke(2.5, Ui.WHITE) })
	d.Activated:Connect(onTap)
	return d
end

-- `parent` is the detail card's space under the tabs; `job` is the paint job being tried (the
-- car's own when nothing is); `setJob(nil)` stops trying. `top(list)` adds to the top of the page
-- (the skin picker).
function PaintShop.draw(parent: Instance, ctx: any, car: any, job: Paint.Job, setJob: (Paint.Job?) -> (), top: ((Instance) -> ())?)
	local s = store.useGame.getState()
	local gate = store.gateLevel(s)
	local tier = mastery.carClassTier(s.mastery, car.model)
	local now = Paint.jobOf(car)
	-- The story's own colours (shared/Story.PAINTS: Cruz Orange), open once their chapter's done.
	local storyBy: { [string]: any } = {}
	for _, p in Story.PAINTS do
		storyBy[p.color] = p
	end
	local function storyOpen(p: any): boolean
		local me = game:GetService("Players").LocalPlayer
		local progress = Quests.decode(me:GetAttribute("SideQuests") :: any)
		local rank = me:GetAttribute("AfterDarkRank")
		return Story.paintOpen(p, progress, if type(rank) == "number" then rank else 0)
	end
	local function open(color: string): boolean
		if storyBy[color] then
			return color == now.color or storyOpen(storyBy[color])
		end
		return color == now.color or paintRivals.paintOpen(s, color)
	end
	local function pick(p: { [string]: any })
		local next: Paint.Job = { color = p.color or job.color, finish = p.finish or job.finish, stripe = if p.stripe ~= nil then p.stripe else job.stripe }
		setJob(if Paint.same(next, now) then nil else next)
	end
	local paintBy: { [string]: any } = {}
	for _, p in data.PAINTS do
		paintBy[p.color] = p
	end

	local body = Ui.scroller({ Name = "PaintShop", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = parent })
	Ui.keepScroll(body, `paint:{car.uid}`)
	Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })
	if top then
		top(body)
	end

	-- The bar: what's being tried, Undo, and the price (or the rival who has a locked colour).
	if not Paint.same(job, now) then
		local bits = {}
		if job.finish ~= now.finish then
			table.insert(bits, data.finishDef(job.finish).name)
		end
		if job.color ~= now.color then
			table.insert(bits, if paintBy[job.color] then paintBy[job.color].name elseif storyBy[job.color] then storyBy[job.color].name else "Custom colour")
		end
		if job.stripe ~= now.stripe then
			table.insert(bits, if job.stripe then "stripes" else "no stripes")
		end
		local bar, go = Kit.tryBar(body, table.concat(bits, " · "), function()
			setJob(nil)
		end)
		local lockedBy = if open(job.color) or storyBy[job.color] then nil else paintRivals.rivalForPaint(job.color)
		local _shadow, button
		if lockedBy then
			-- Won by beating a paint rival: a flag and the rival's first name.
			local first = string.split(lockedBy.name, " ")[1]
			_shadow, button = Kit.button(go, "green", { { kind = "flag", text = first } }, function()
				ctx.toast(`Beat {lockedBy.name} in the Race menu to win {paintBy[job.color].name}`)
				ctx.open("race")
			end, 16)
		elseif not open(job.color) then
			local p = paintBy[job.color]
			_shadow, button = Kit.button(go, "navy", { { kind = "lock" } }, function()
				local sp = storyBy[job.color]
				ctx.toast(if sp then `{sp.name}: finish Chapter {sp.chapter} of the story` elseif p and p.earn then `{p.name}: {paintRivals.earnHint(job.color)}` else "That colour is locked")
			end, 18)
		else
			local cost = store.paintPrice(s, car, job)
			local function buy()
				local ok = Remote.act("paintCar", car.uid, { color = job.color, finish = job.finish or "gloss", stripe = job.stripe or false })
				if ok then
					ctx.toast("Fresh paint!")
					setJob(nil)
				end
			end
			_shadow, button = Kit.price(go, if cost.free then {} else { coins = cost.coins, bucks = cost.bucks }, buy)
			if cost.deal and not cost.free then
				Kit.dealTag(button)
			end
		end
		button.Name = "Go"
		button.ZIndex = 3
		Ui.sticky(bar, body)
	end

	-- Crew colours: the crew's colour all over and its emblem on the doors, on or off, for nothing
	-- (shared/CrewPaint; the server tells this player's crew's look in "CrewLook").
	local look = game:GetService("Players").LocalPlayer:GetAttribute("CrewLook")
	local crew = if type(look) == "string" then string.split(look, "|") else nil
	if crew and #crew == 3 then
		local on = CrewPaint.of(car) ~= nil
		-- (Set in a little, so the list doesn't cut its edge off.)
		local room = Ui.new("Frame", { Name = "CrewColours", LayoutOrder = -1, Size = UDim2.new(1, -8, 0, 70), BackgroundTransparency = 1, ZIndex = 3, Parent = body })
		local card = Ui.new("Frame", { Name = "Card", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = room }, {
			Ui.corner(14),
			Ui.stroke(if on then 2.5 else 1.5, if on then Ui.BLUE else Color3.fromHex("#dfe5ea")),
		})
		local chip = Ui.new("Frame", { Name = "Look", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.fromHex(crew[2]), ZIndex = 3, Parent = card }, { Ui.corner(12) })
		sheen(chip, job.finish or "gloss")
		Ui.text({ Name = "Emblem", Text = crew[1], TextSize = 26, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = chip })
		Ui.text({ Name = "Name", Text = "Crew colours", TextSize = 20, TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(68, 0), Size = UDim2.new(1, -218, 1, 0), ZIndex = 3, Parent = card })
		local busy = false
		local _s, button = Kit.button({ Name = "Crew", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(136, 46), Parent = card }, if on then "white" else "green", { { text = if on then "TAKE OFF" else "PUT ON" } }, function()
			if busy then
				return
			end
			busy = true
			local ok = Remote.social("crewPaint", { uid = car.uid, on = not on })
			busy = false
			if ok then
				ctx.toast(if on then "Your own paint is back" else `{crew[1]} In crew colours!`)
				setJob(nil)
			end
		end, 20)
		button.ZIndex = 3
	end

	-- Finishes: a chip of the colour in each one, its name, and its price or lock.
	header(body, 2, "Finish")
	local fins = grid(body, 3, UDim2.fromOffset(112, 78), 6)
	for i, f in data.FINISHES do
		local earn = if f.mastery then mastery.CLASS_TIERS[f.mastery] else nil
		local shut = earn ~= nil and tier < f.mastery and now.finish ~= f.id
		local locked = (gate < f.unlockLevel and now.finish ~= f.id) or shut
		local sel = job.finish == f.id
		local b = Ui.new("TextButton", { Name = f.id, Text = "", AutoButtonColor = false, LayoutOrder = i, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = if locked then 0.45 else 0, ZIndex = 3, Parent = fins }, {
			Ui.corner(12),
			Ui.stroke(if sel then 2.5 else 1.5, if sel then Ui.BLUE else Color3.fromHex("#dfe5ea")),
		})
		local chip = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 7), Size = UDim2.fromOffset(34, 22), BackgroundColor3 = Paint.color(job.color, f.id), ZIndex = 3, Parent = b }, {
			Ui.corner(8),
			Ui.stroke(2, Ui.WHITE),
		})
		sheen(chip, f.id)
		Ui.text({ Text = f.name, TextSize = 16, TextColor3 = LINE, TextTransparency = if locked then 0.4 else 0, Position = UDim2.fromOffset(0, 33), Size = UDim2.new(1, 0, 0, 20), ZIndex = 3, Parent = b })
		-- Its price, lock or tick, as an icon and a number.
		local note: { Kit.Item }
		if shut then
			note = { { kind = "lock", text = earn.name } }
		elseif locked then
			note = { { kind = "lock", text = `LV {f.unlockLevel}` } }
		elseif now.finish == f.id then
			note = { { kind = "check" } }
		elseif earn then
			note = { { text = "FREE" } }
		else
			local deal = store.liveDeal(s, "paint", f.id)
			note = { { kind = "coin", text = Ui.commas(if deal then data.dealOffer(deal).now.coins else f.coins) } }
		end
		Kit.foot(b, note, { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 18) }, 14, if locked then Color3.fromHex("#5f6f86") else LINE)
		b.Activated:Connect(function()
			if locked then
				ctx.toast(if shut then f.blurb else `{f.name} unlocks at level {f.unlockLevel}`)
				return
			end
			pick({ finish = f.id })
		end)
	end

	-- Colours: the chart, locked ones dimmed with a lock (won from paint rivals and prizes).
	header(body, 4, "Colour", { { kind = "paint", text = `{paintRivals.paintsOpen(s)}/{paintRivals.PAINTS_TO_COLLECT}` } })
	local dots = grid(body, 5, UDim2.fromOffset(32, 32), 8)
	for i, p in data.PAINTS do
		local locked = not open(p.color)
		local d = dot(dots, i, p.color, Paint.color(p.color, job.finish), p.color == job.color, (p.bucks or 0) > 0, function()
			pick({ color = p.color })
		end)
		sheen(d, job.finish or "gloss")
		if locked and p.color ~= job.color then
			d.BackgroundTransparency = 0.35
		end
		if locked then
			Kit.lockBadge(d)
		end
	end
	-- The story's colours after the chart (Cruz Orange: Chapter 1's prize).
	for i, p in Story.PAINTS do
		local locked = not open(p.color)
		local d = dot(dots, #data.PAINTS + i, p.color, Paint.color(p.color, job.finish), p.color == job.color, true, function()
			pick({ color = p.color })
		end)
		sheen(d, job.finish or "gloss")
		if locked and p.color ~= job.color then
			d.BackgroundTransparency = 0.35
		end
		if locked then
			Kit.lockBadge(d)
		end
	end
	-- Custom Colour at the end of the row: any colour, once won.
	ColourPicker.draw(dots, #data.PAINTS + #Story.PAINTS + 1, body, 6, {
		key = "paint",
		color = job.color,
		custom = paintBy[job.color] == nil and storyBy[job.color] == nil,
		onPick = function(c: string)
			pick({ color = c })
		end,
		ctx = ctx,
	})

	-- Stripes: none, then each stripe colour shown as two bars down the car's colour.
	header(body, 7, "Racing stripes", { { kind = "coin", text = Ui.commas(data.STRIPE_COST) } })
	local stripes = grid(body, 8, UDim2.fromOffset(32, 32), 8)
	for i, st in data.STRIPES do
		local d = dot(stripes, i, if st then `stripe{i}` else "nostripe", Color3.fromHex(job.color), job.stripe == st, false, function()
			pick({ stripe = st })
		end)
		d.ClipsDescendants = true
		if st then
			for _, x in { 0.35, 0.55 } do
				Ui.new("Frame", { Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(0.1, 1), BackgroundColor3 = Color3.fromHex(st), BorderSizePixel = 0, ZIndex = 3, Parent = d })
			end
		else
			Ui.text({ Text = "∅", TextSize = 14, TextColor3 = SOFT, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = d })
		end
	end
	Ui.new("Frame", { LayoutOrder = 9, Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, Parent = body })
end

return PaintShop
