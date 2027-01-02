--!strict
-- The HEADQUARTERS page of the Crew tab (shared/CrewHQ has the rules, server/HQDesk answers): a picture of
-- the crew's own headquarters with GO IN, what's in it, what the crew is saving for and its prizes, CHIP IN
-- and MY CAR. HQ.card is its card on the Crew tab's HOME. Drawn with the Crew tab's own cards and buttons
-- (Crew.look), so both change together.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local store = require(Game.store) :: any
local Rules = require(Shared:WaitForChild("CrewHQ")) :: any
local Decor = require(Shared:WaitForChild("CrewDecor")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Icons = require(script.Parent.Parent.Icons) :: any
local Remote = require(script.Parent.Parent.Remote) :: any
local HomePics = require(script.Parent.Parent.HomePics) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Juice = require(script.Parent.Parent.Juice) :: any

local HQ = {}

-- The last picture drawn: the page is drawn again at every tap, the rooms only when they've changed.
local last: { key: string, vp: ViewportFrame }? = nil

local CENTRE = Enum.TextXAlignment.Center

-- A baked picture and an amount side by side; returns their frame and how wide it is.
local function amount(L: any, parent: Instance, kind: string, text: string, size: number, props: { [string]: any }?, white: boolean?): (Frame, number)
	local pic = size + 6
	local tw = math.ceil(Ui.textWidth(text, size)) + 4
	local p: { [string]: any } = { Name = "Amount", BackgroundTransparency = 1, Size = UDim2.fromOffset(pic + 5 + tw, size + 10), Parent = parent }
	for k, v in (props or {}) :: { [string]: any } do
		p[k] = v
	end
	local f = Ui.new("Frame", p)
	local i = Icons.picture(kind, f, pic)
	i.AnchorPoint = Vector2.new(0, 0.5)
	i.Position = UDim2.fromScale(0, 0.5)
	local draw = if white then L.bold else L.words
	draw(f, text, size, { Name = "Text", Position = UDim2.fromOffset(pic + 5, 0), Size = UDim2.new(0, tw, 1, 0) })
	return f, pic + 5 + tw
end

-- ---- Its card on HOME -------------------------------------------------------------------------------

-- o: { look, crew, hq = { level, fund }?, officer, next, show }
function HQ.card(list: Instance, o: any)
	local hq = o.hq
	if not hq then
		return
	end
	local L = o.look
	local up = Rules.LEVELS[hq.level + 1]
	local full = up ~= nil and hq.fund >= up.cost
	local c = L.card(list, o.next(), 104, "HQ", if full then Color3.fromHex("#43a047") else nil)
	Ui.text({ Text = "🏠", TextSize = 46, Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(60, 104), Parent = c })
	L.words(c, "HEADQUARTERS", 26, { Position = UDim2.fromOffset(88, if up then 12 else 20), Size = UDim2.new(1, -300, 0, 34) })
	if up then
		L.bar(c, "Fund", UDim2.fromOffset(88, 54), UDim2.new(1, -290, 0, 34), hq.fund / up.cost, if full then L.LIME else L.ORANGE, `{Ui.commas(math.min(hq.fund, up.cost))} / {Ui.commas(up.cost)}`)
	else
		L.words(c, `{Rules.LEVELS[hq.level].name}, TOP LEVEL`, 20, { TextColor3 = L.GREEN, Position = UDim2.fromOffset(88, 54), Size = UDim2.new(1, -300, 0, 28) })
	end
	local _, face = L.button(c, "ToHQ", if hq.level == 0 then "SEE IT" else "OPEN", "garage", UDim2.fromOffset(160, 60), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
		Sfx.click()
		o.show("hq")
	end, 26)
	if full and o.officer then
		Ui.shine(face, 3)
	end
end

-- ---- The page ---------------------------------------------------------------------------------------

-- The prize of a level, as the exact things: gems, then its title or its car. Returns the width used.
local function prize(L: any, parent: Instance, level: any, size: number, x: number, y: number): number
	local _, w = amount(L, parent, "bucks", Ui.commas(level.gems), size, { Name = "Gems", Position = UDim2.fromOffset(x, y) })
	return w
end

-- Brings a card into sight, when it's below the edge of the list.
local function reveal(list: Instance, name: string)
	task.defer(function()
		task.wait()
		local c = list:FindFirstChild(name) :: GuiObject?
		if c and list:IsA("ScrollingFrame") then
			local over = c.AbsolutePosition.Y + c.AbsoluteSize.Y + 14 - (list.AbsolutePosition.Y + list.AbsoluteSize.Y)
			if over > 0 then
				list.CanvasPosition += Vector2.new(0, over)
			end
		end
	end)
end

-- o: { look, crest, crew, officer, me, state, kit, next, show, redraw, short }
function HQ.page(list: Instance, o: any)
	local L, crew, state = o.look, o.crew, o.state
	local view = state.hq
	local busy = false
	-- Asks the server for something; its answer is the page as it is now.
	local function ask(op: string, arg: any, after: ((any) -> ())?)
		if busy then
			return
		end
		busy = true
		task.spawn(function()
			local ok, r = Remote.social(op, arg)
			busy = false
			if ok and type(r) == "table" and r.level then
				state.hq = r
				for _, n in r.paid or {} do
					local lv = Rules.LEVELS[n]
					o.kit.toast(`🏠 {lv.name} prize: {Ui.commas(lv.gems)} gems{if lv.title then ` and the title {lv.title}` else ""}!`)
				end
				if #(r.paid or {}) > 0 then
					Sfx.reward()
					Juice.celebrate(1)
				end
				if after then
					after(r)
				end
			elseif op == "hq" then
				state.hqFailed = true
			end
			state.cached = true
			o.redraw()
		end)
	end

	-- The way back, and the page's name: a row of their own, or over the picture on a phone's short screen.
	local function head(into: Instance, over: boolean)
		L.button(into, "Back", "◀ BACK", "white", UDim2.fromOffset(130, 52), UDim2.fromOffset(if over then 14 else 0, if over then 18 else 7), Vector2.zero, function()
			Sfx.click()
			state.hq, state.hqPick, state.hqFailed = nil, nil, nil
			o.show("home")
		end, 22);
		(if over then L.bold else L.words)(into, "HEADQUARTERS", 34, { Name = "Title", TextXAlignment = CENTRE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if over then 14 else 8), Size = UDim2.new(1, -300, 0, 46) })
	end
	if not (o.short and view) then
		head(Ui.new("Frame", { Name = "Head", LayoutOrder = o.next(), Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1, Parent = list }), false)
	end

	if not view then
		if state.hqFailed then
			o.kit.note(list, o.next(), "Couldn't reach your headquarters. Try again in a moment.")
		else
			ask("hq", nil)
		end
		return
	end

	local level: number = view.level
	local up = Rules.LEVELS[level + 1]
	local full = up ~= nil and view.fund >= up.cost
	local have = Rules.LEVELS[math.max(1, level)]

	-- Their own headquarters, as it looks now (before the first level: as it will).
	local H = if o.short then 190 else 250
	local pic = Ui.new("Frame", { Name = "Picture", LayoutOrder = o.next(), Size = UDim2.new(1, 0, 0, H), BackgroundColor3 = Color3.fromHex("#2a2530"), ClipsDescendants = true, Parent = list }, {
		Ui.corner(20),
		Ui.stroke(3, Ui.LINE),
	})
	pic:SetAttribute("Flat", true)
	local names, parked = {}, {}
	for i, c in view.cars or {} do
		names[i], parked[i] = c.name, c.car
	end
	local key = `{crew.name}|{crew.color}|{crew.emblem}|{level}|{game:GetService("HttpService"):JSONEncode({ names, parked })}`
	local ok, vp = true, nil :: ViewportFrame?
	if last and last.key == key then
		vp = last.vp:Clone()
		local camera = (vp :: ViewportFrame):FindFirstChildOfClass("Camera");
		(vp :: ViewportFrame).CurrentCamera = camera;
		(vp :: ViewportFrame).Parent = pic
	else
		ok, vp = pcall(HomePics.headquarters, pic, { name = crew.name, tag = crew.tag, emblem = crew.emblem, color = crew.color, level = math.max(1, level), drivers = {}, cars = names, trophies = {} }, parked)
		if ok and vp then
			Ui.corner(20).Parent = vp
			if last then
				last.vp:Destroy()
			end
			last = { key = key, vp = vp:Clone() }
		end
	end
	local shade = Ui.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2, Parent = pic }, {
		Ui.corner(20),
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.25) }) }),
	})
	shade:SetAttribute("Flat", true)
	local top = Ui.new("Frame", { Name = "Over", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = pic })
	if o.short then
		head(top, true)
	end
	o.crest(top, crew, 62, UDim2.new(0, 18, 1, -80))
	L.bold(top, crew.name, Ui.fitSize(crew.name, 34, 420, 20), { Name = "CrewName", Position = UDim2.new(0, 94, 1, -84), Size = UDim2.new(1, -330, 0, 42) })
	L.bold(top, if level > 0 then `LEVEL {level} {have.name}` else "NOT OPEN YET", 20, { Name = "Level", TextColor3 = L.GOLD, Position = UDim2.new(0, 94, 1, -44), Size = UDim2.new(1, -330, 0, 28) })
	if level > 0 then
		L.button(top, "GoIn", "GO IN", "garage", UDim2.fromOffset(190, 66), UDim2.new(1, -18, 1, -16), Vector2.new(1, 1), function()
			Sfx.click()
			task.spawn(function()
				local went = Remote.social("hqGo")
				if went then
					o.kit.ctx.close()
				end
			end)
		end, 32)
	end

	-- What's in it.
	local d = view.done or {}
	local trophies = (d.goal or 0) + (d.war or 0) + (d.heist or 0)
	local row = Ui.new("Frame", { Name = "Stats", LayoutOrder = o.next(), Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, Parent = list })
	for i, it in {
		{ "🚗", `{#(view.cars or {})}/{have.cars}`, "Show cars" },
		{ "🛋️", `{view.items or 0}/{have.items}`, "Furniture" },
		{ "🏆", Ui.commas(trophies), "Goals reached, wars won and heists pulled off" },
	} do
		local t = Ui.new("Frame", { Name = `Stat{i}`, Position = UDim2.new((i - 1) / 3, if i == 1 then 0 else (i - 1) * 4, 0, 0), Size = UDim2.new(1 / 3, -8, 0, 62), BackgroundColor3 = Ui.WHITE, Parent = row }, { Ui.corner(18), Ui.stroke(3, Ui.EDGE) })
		t:SetAttribute("Tip", it[3])
		local w = math.ceil(Ui.textWidth(it[2], 26)) + 4
		local inner = Ui.new("Frame", { Name = "In", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 46 + w, 1, 0), BackgroundTransparency = 1, Parent = t })
		Ui.text({ Text = it[1], TextSize = 32, Size = UDim2.new(0, 38, 1, 0), Parent = inner })
		L.words(inner, it[2], 26, { Name = "Count", Position = UDim2.fromOffset(46, 0), Size = UDim2.new(0, w, 1, 0) })
	end

	-- What there is to do with it: furnish it (its officers), and give it a gem piece (anyone).
	if level > 0 then
		local acts = Ui.new("Frame", { Name = "Acts", LayoutOrder = o.next(), Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, Parent = list })
		local wide = if o.officer then UDim2.new(1 / 3, -8, 0, 56) else UDim2.new(0.5, -6, 0, 56)
		if o.officer then
			L.button(acts, "Decorate", "🛋️ DECORATE", "garage", wide, UDim2.fromOffset(0, 4), Vector2.zero, function()
				Sfx.click()
				o.kit.ctx.close()
				task.spawn(function()
					(require(script.Parent.Parent.CrewDecor) :: any).go()
				end)
			end, 26)
		end
		L.button(acts, "Give", "🎁 PRESENT", "friends", wide, if o.officer then UDim2.new(0.5, -2, 0, 4) else UDim2.fromOffset(0, 4), if o.officer then Vector2.new(0.5, 0) else Vector2.zero, function()
			HQ.pick(o, "give", level)
		end, 24)
		L.button(acts, "TopHQs", "🏆 TOP HQS", "gold", wide, UDim2.new(1, -4, 0, 4), Vector2.new(1, 0), function()
			Sfx.click()
			o.show("tophqs")
		end, 24)
	end

	-- What the crew is saving for, and this player's part of it.
	if up then
		local opens = full and o.officer
		local min, mine = up.min, view.mine or 0
		local done = mine >= min
		local g = L.card(list, o.next(), 262, "Next", if full then Color3.fromHex("#43a047") else nil)
		L.words(g, if level == 0 then "OPEN THE GARAGE" else `NEXT: {up.name}`, 28, { Name = "NextName", Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 36) })
		Ui.text({ Name = "Adds", Text = up.adds, Body = true, Weight = "heavy", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 46), Size = UDim2.new(1, -36, 0, 26), Parent = g })
		L.bar(g, "Fund", UDim2.fromOffset(18, 82), UDim2.new(1, -36, 0, 38), view.fund / up.cost, if full then L.LIME else L.ORANGE, `{Ui.commas(math.min(view.fund, up.cost))} / {Ui.commas(up.cost)}`)
		-- Their share, and the prize it earns when the level opens.
		L.words(g, "YOUR SHARE", 20, { Position = UDim2.fromOffset(18, 138), Size = UDim2.fromOffset(136, 30) })
		local pw = 0
		local right = Ui.new("Frame", { Name = "Prize", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 137), Size = UDim2.fromOffset(0, 32), Parent = g })
		pw = prize(L, right, up, 22, 0, 0)
		if up.title then
			local word = string.upper(up.title)
			local _, cw = L.chip(right, nil, word, 16, { Name = "TitlePrize", Position = UDim2.fromOffset(pw + 10, -1), Tip = nil })
			pw += 10 + cw
		end
		right.Size = UDim2.fromOffset(pw, 32)
		L.bar(g, "Mine", UDim2.fromOffset(156, 137), UDim2.new(1, -(156 + pw + 34), 0, 32), mine / math.max(1, min), L.LIME, if done then "✔ PRIZE EARNED" else `{Ui.commas(mine)} / {Ui.commas(min)}`)
		-- The buttons: opening it takes the first place once the fund is full.
		local by = 190
		if opens then
			local _, face = L.button(g, "OpenLevel", `OPEN THE {up.name}`, "gold", UDim2.new(0.62, -24, 0, 56), UDim2.fromOffset(18, by), Vector2.zero, function()
				ask("hqOpen", level + 1, function()
					Sfx.reward()
					Juice.celebrate(1)
				end)
			end, 26)
			Ui.shine(face, 3)
			L.button(g, "MyCar", "🚗 MY CAR", if level > 0 then "garage" else "grey", UDim2.new(0.38, -24, 0, 56), UDim2.new(1, -18, 0, by), Vector2.new(1, 0), function()
				HQ.pick(o, "car", level)
			end, 22)
		else
			L.button(g, "ChipIn", if full then "READY! ASK YOUR LEADER" else "💰 CHIP IN", if full then "white" else "green", UDim2.new(0.62, -24, 0, 56), UDim2.fromOffset(18, by), Vector2.zero, function()
				if not full then
					HQ.pick(o, "chip", level)
				end
			end, if full then 20 else 26)
			L.button(g, "MyCar", "🚗 MY CAR", if level > 0 then "garage" else "grey", UDim2.new(0.38, -24, 0, 56), UDim2.new(1, -18, 0, by), Vector2.new(1, 0), function()
				HQ.pick(o, "car", level)
			end, 22)
		end
	else
		local g = L.card(list, o.next(), 92, "Next")
		amount(L, g, "coin", `{Ui.commas(view.fund)} IN THE FUND`, 24, { Name = "FundNow", Position = UDim2.fromOffset(18, 28) })
		L.button(g, "MyCar", "🚗 MY CAR", "garage", UDim2.fromOffset(180, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
			HQ.pick(o, "car", level)
		end, 22)
		L.button(g, "ChipIn", "💰 CHIP IN", "green", UDim2.fromOffset(180, 56), UDim2.new(1, -212, 0.5, 2), Vector2.new(1, 0.5), function()
			HQ.pick(o, "chip", level)
		end, 22)
	end

	if state.hqPick == "chip" and not full then
		HQ.chipCard(list, o, ask)
	elseif state.hqPick == "car" then
		HQ.carCard(list, o, view, ask)
	elseif state.hqPick == "give" then
		HQ.giveCard(list, o, ask)
	end

	if state.hqSee then
		state.hqSee = nil
		reveal(list, if state.hqPick == "chip" then "ChipCard" elseif state.hqPick == "give" then "GiveCard" else "CarCard")
	end

	-- Every level's prize, and how near this player is to it.
	local prizes = L.card(list, o.next(), 196, "Prizes")
	L.words(prizes, "🎁 PRIZES FOR CHIPPING IN", 24, { Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 0, 32) })
	local grid = Ui.new("Frame", { Name = "Grid", Position = UDim2.fromOffset(12, 58), Size = UDim2.new(1, -24, 0, 126), BackgroundTransparency = 1, Parent = prizes })
	for n, lv in Rules.LEVELS do
		local got = (view.got or {})[tostring(n)] == true
		local now = n == level + 1
		local t = Ui.new("Frame", { Name = `Prize{n}`, Position = UDim2.new((n - 1) / 4, 6, 0, 2), Size = UDim2.new(1 / 4, -12, 0, 118), BackgroundColor3 = if got then Color3.fromHex("#e8f8e6") else Color3.fromHex("#f3f7fd"), Parent = grid }, {
			Ui.corner(16),
			Ui.stroke(3, if got then Color3.fromHex("#43a047") elseif now then Color3.fromHex("#ffb300") else Ui.EDGE),
		})
		t:SetAttribute("Flat", true)
		L.words(t, lv.name, 18, { TextXAlignment = CENTRE, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 26) })
		local a, aw = amount(L, t, "bucks", Ui.commas(lv.gems), 24, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 32) })
		a.Size = UDim2.fromOffset(aw, 34)
		local extra = if lv.car then "+ CAR AND TITLE" elseif lv.title then "+ TITLE" else nil
		if extra then
			L.words(t, extra, 16, { Name = "Extra", TextXAlignment = CENTRE, Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 22) })
			t:SetAttribute("Tip", if lv.car then `The Flagship car and the title {lv.title}` else `The title {lv.title}`)
		end
		if got then
			L.words(t, "✔ YOURS", 16, { Name = "Got", TextColor3 = L.GREEN, TextXAlignment = CENTRE, Position = UDim2.fromOffset(0, 90), Size = UDim2.new(1, 0, 0, 22) })
		else
			-- (What it takes: "CHIP IN", the coin and how many, in the middle together.)
			local cw = math.ceil(Ui.textWidth("CHIP IN", 14)) + 6
			local need = Ui.new("Frame", { Name = "Need", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(0, 24), Parent = t })
			L.words(need, "CHIP IN", 14, { TextColor3 = Ui.MUTED, Size = UDim2.fromOffset(cw, 24) })
			local _, nw = amount(L, need, "coin", Ui.commas(lv.min), 14, { Position = UDim2.fromOffset(cw, 0) })
			need.Size = UDim2.fromOffset(cw + nw, 24)
		end
	end

	-- Who's put in the most.
	local givers = view.top or {}
	if #givers > 0 then
		local shown = math.min(5, #givers)
		local tc = L.card(list, o.next(), 62 + shown * 40, "Givers")
		L.words(tc, "💰 BIGGEST CHIPPERS", 24, { Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 0, 32) })
		for i = 1, shown do
			local y = 54 + (i - 1) * 40
			L.words(tc, `{i}`, 20, { TextColor3 = if i == 1 then Color3.fromHex("#c77f00") else Ui.MUTED, Position = UDim2.fromOffset(22, y + 3), Size = UDim2.fromOffset(28, 30) })
			L.words(tc, givers[i].name, 20, { Name = "Who", TextColor3 = if givers[i].id == o.me then L.GREEN else Ui.INK, Position = UDim2.fromOffset(56, y + 3), Size = UDim2.new(1, -260, 0, 30) })
			local a, aw = amount(L, tc, "coin", Ui.commas(givers[i].coins), 20, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, y + 3) })
			a.Size = UDim2.fromOffset(aw, 30)
		end
	end

	-- Who may come in, for the Leader and Co-Leaders.
	if o.officer and level > 0 then
		local dc = L.card(list, o.next(), 84, "Door")
		L.words(dc, "🚪 WHO CAN COME IN", 22, { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(0.45, -18, 1, 0) })
		Ui.seg(dc, { Name = "DoorSeg", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.new(0.55, -18, 0, 46), TextSize = 19 }, {
			{ id = "open", label = "EVERYONE" },
			{ id = "crew", label = "CREW ONLY" },
		}, view.door, function(id: string)
			ask("hqDoor", id)
		end)
	end
end

-- TOP HQS: the week's best liked headquarters (server/TopHQs), what the first three win, and a VISIT
-- button to each. Open to everyone, in a crew or not. o: { look, crest, banner, crew?, state, kit,
-- next, redraw, back }
function HQ.top(list: Instance, o: any)
	local L, state = o.look, o.state
	local head = Ui.new("Frame", { Name = "Head", LayoutOrder = o.next(), Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1, Parent = list })
	L.button(head, "Back", "◀ BACK", "white", UDim2.fromOffset(130, 52), UDim2.fromOffset(0, 7), Vector2.zero, function()
		Sfx.click()
		state.top, state.topFailed = nil, nil
		o.back()
	end, 22)
	L.words(head, "TOP HQS", 34, { Name = "Title", TextXAlignment = CENTRE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(1, -300, 0, 46) })
	local view = state.top
	if not view then
		if state.topFailed then
			o.kit.note(list, o.next(), "Couldn't reach the board. Try again in a moment.")
			return
		end
		task.spawn(function()
			local ok, r = Remote.social("hqTop")
			state.top = if ok and type(r) == "table" then r else nil
			state.topFailed = state.top == nil
			state.cached = true
			o.redraw()
		end)
		return
	end
	local pays = L.card(list, o.next(), 112, "TopPrizes")
	L.words(pays, "❤️ MOST LIKES THIS WEEK WINS", 24, { Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 32) })
	for i, coins in Rules.TOP do
		local t = Ui.new("Frame", { Name = `Place{i}`, Position = UDim2.new((i - 1) / 3, 18 - (i - 1) * 8, 0, 52), Size = UDim2.new(1 / 3, -20, 0, 46), BackgroundColor3 = Color3.fromHex("#f3f7fd"), Parent = pays }, { Ui.corner(14), Ui.stroke(2.5, Ui.EDGE) })
		t:SetAttribute("Flat", true)
		local medal = ({ "🥇", "🥈", "🥉" })[i]
		local a, aw = amount(L, t, "coin", Ui.commas(coins), 22, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 18, 0.5, 0) })
		a.Size = UDim2.fromOffset(aw, 32)
		Ui.text({ Name = "Medal", Text = medal, TextSize = 26, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, 18 - aw / 2 - 4, 0.5, 0), Size = UDim2.fromOffset(34, 40), Parent = t })
		t:SetAttribute("Tip", "Coins for the crew's HQ fund")
	end
	if #view.rows == 0 then
		local none = L.card(list, o.next(), 92, "NoHQs")
		L.words(none, "NO HQS YET. OPEN THE FIRST ONE!", 24, { TextXAlignment = CENTRE, Size = UDim2.fromScale(1, 1) })
	end
	local busy = false
	for i, r in view.rows do
		local mine = o.crew ~= nil and o.crew.id == r.id
		local row = L.card(list, o.next(), 92, `Top{i}`, if mine then Color3.fromHex("#43a047") else nil, if mine then Color3.fromHex("#f0fbef") else nil)
		L.words(row, tostring(i), 30, { Name = "Place", TextColor3 = if i <= 3 then Color3.fromHex("#c77f00") else Ui.MUTED, TextXAlignment = CENTRE, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 42, 1, 0) })
		local plate = Ui.new("Frame", { Name = "Plate", Position = UDim2.fromOffset(56, 8), Size = UDim2.fromOffset(76, 76), BackgroundColor3 = Color3.fromHex(r.color or "#ff7043"):Lerp(Color3.new(0, 0, 0), 0.15), Parent = row }, { Ui.corner(14) })
		plate:SetAttribute("Flat", true)
		o.banner(plate, r.banner, 76, 14)
		o.crest(row, r, 56, UDim2.fromOffset(66, 18)).ZIndex = 2
		L.words(row, r.name, 24, { Name = "CrewName", Position = UDim2.fromOffset(146, 7), Size = UDim2.new(1, -146 - 186, 0, 32) }):SetAttribute("NoI18n", true)
		local x = 146
		for _, it in { { "❤️", Ui.commas(r.likes) }, { "👣", Ui.commas(r.visits) }, { "🏠", `LEVEL {r.level}` } } do
			local _, w = L.chip(row, it[1], it[2], 16, { Position = UDim2.fromOffset(x, 44) })
			x += w + 8
		end
		if view.champ == r.id then
			L.chip(row, "👑", "LAST WEEK'S BEST", 16, { Name = "Champ", Position = UDim2.fromOffset(x, 44), BackgroundColor3 = Color3.fromHex("#ffe9a8"), Edge = Color3.fromHex("#e0a100") })
		end
		local shut = r.shut and not mine
		L.button(row, "Visit", if shut then "🔒 CREW" elseif mine then "GO IN" else "VISIT", if shut then "grey" else "garage", UDim2.fromOffset(150, 56), UDim2.new(1, -18, 0.5, 2), Vector2.new(1, 0.5), function()
			Sfx.click()
			if shut then
				o.kit.toast("That crew keeps its headquarters to itself")
				return
			end
			if busy then
				return
			end
			busy = true
			task.spawn(function()
				local went = Remote.social(if mine then "hqGo" else "hqVisit", if mine then nil else r.id)
				busy = false
				if went then
					o.kit.ctx.close()
				end
			end)
		end, 24)
	end
end

-- Opens (or shuts) the card under the buttons.
function HQ.pick(o: any, which: string, level: number)
	Sfx.click()
	if which == "car" and level < 1 then
		o.kit.toast("Open the garage first")
		return
	end
	o.state.hqPick = if o.state.hqPick == which then nil else which
	o.state.hqSee = o.state.hqPick ~= nil
	o.state.cached = true
	o.redraw()
end

-- CHIP IN: an amount a button, and that it stays there.
function HQ.chipCard(list: Instance, o: any, ask: (string, any, ((any) -> ())?) -> ())
	local L = o.look
	local coins = store.useGame.getState().coins or 0
	local c = L.card(list, o.next(), 158, "ChipCard", Color3.fromHex("#43a047"), Color3.fromHex("#f3fff0"))
	L.words(c, "HOW MUCH?", 24, { Position = UDim2.fromOffset(18, 12) })
	local a, aw = amount(L, c, "coin", Ui.compact(coins), 20, { Name = "Have", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 13) })
	a.Size = UDim2.fromOffset(aw, 30)
	for i, n in Rules.CHIPS do
		local can = coins >= n
		local holder = Ui.new("Frame", { Name = `Chip{n}`, Position = UDim2.new((i - 1) / 4, 18 - (i - 1) * 6, 0, 50), Size = UDim2.new(1 / 4, -18, 0, 60), BackgroundTransparency = 1, Parent = c })
		local _, face = L.button(holder, `Pay{n}`, "", if can then "green" else "grey", UDim2.new(1, 0, 0, 56), UDim2.fromOffset(0, 5), Vector2.zero, function()
			if not can then
				o.kit.toast("Not enough coins")
				return
			end
			ask("hqChip", n, function()
				Sfx.play("coin")
				o.kit.toast(`💰 {Ui.commas(n)} in the crew fund!`)
			end)
		end, 22)
		local p, pw = amount(L, face, "coin", Ui.commas(n), 22, { Name = "Price", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 }, true)
		p.Size = UDim2.fromOffset(pw, 32)
	end
	Ui.text({ Name = "Stays", Text = "Coins you chip in belong to the crew. You can't take them back.", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 122), Size = UDim2.new(1, -36, 0, 24), Parent = c })
end

-- GIVE A PRESENT: the gem pieces, each with its picture; one tap puts it in the crew's storage.
function HQ.giveCard(list: Instance, o: any, ask: (string, any, ((any) -> ())?) -> ())
	local L = o.look
	local gems = store.useGame.getState().bucks or 0
	local pieces = {}
	for _, it in Decor.ITEMS do
		if it.gems then
			table.insert(pieces, it)
		end
	end
	table.sort(pieces, function(a, b)
		return a.gems < b.gems
	end)
	local cols = 3
	local rows = math.ceil(#pieces / cols)
	local c = L.card(list, o.next(), 100 + rows * 164, "GiveCard", Color3.fromHex("#8e24aa"), Color3.fromHex("#fbf4ff"))
	L.words(c, "GIVE THE HQ A PRESENT", 24, { Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -200, 0, 34) })
	local a, aw = amount(L, c, "bucks", Ui.commas(gems), 20, { Name = "Have", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 13) })
	a.Size = UDim2.fromOffset(aw, 30)
	for i, it in pieces do
		local col, r = (i - 1) % cols, (i - 1) // cols
		local can = gems >= it.gems
		local t = Ui.new("Frame", { Name = `Piece{i}`, Position = UDim2.new(col / cols, 18 - col * 6, 0, 52 + r * 164), Size = UDim2.new(1 / cols, -24, 0, 154), BackgroundColor3 = Ui.WHITE, Parent = c }, { Ui.corner(16), Ui.stroke(3, Ui.EDGE) })
		t:SetAttribute("Flat", true)
		local pic = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 72), Parent = t })
		HomePics.crewItem(pic, it.id, { name = o.crew.name, emblem = o.crew.emblem, color = o.crew.color })
		L.words(t, string.upper(it.name), 16, { TextXAlignment = CENTRE, Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 24) })
		local _, face = L.button(t, "GiveIt", "", if can then "green" else "grey", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 104), Vector2.zero, function()
			if not can then
				o.kit.toast("Not enough gems")
				return
			end
			ask("hqGive", it.id, function()
				Sfx.reward()
				o.kit.toast(`🎁 {it.name} is in your crew's storage!`)
			end)
		end, 20)
		local p, pw = amount(L, face, "bucks", tostring(it.gems), 20, { Name = "Price", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 }, true)
		p.Size = UDim2.fromOffset(pw, 30)
	end
	Ui.text({ Name = "Stays", Text = "It belongs to the crew. Your Leader puts it on show with DECORATE.", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 62 + rows * 164), Size = UDim2.new(1, -36, 0, 24), Parent = c })
end

-- MY CAR: the garage, one tap puts a car on show (the one there now has a tick, and goes home).
function HQ.carCard(list: Instance, o: any, view: any, ask: (string, any, ((any) -> ())?) -> ())
	local L = o.look
	local cars = {}
	for _, c in store.useGame.getState().cars or {} do
		table.insert(cars, { car = c, pi = data.performance(data.carDef(c.model), c.upgrades, c.mods) })
	end
	table.sort(cars, function(a, b)
		return a.pi > b.pi
	end)
	local there = nil
	for _, c in view.cars or {} do
		if c.id == o.me then
			there = c.uid
		end
	end
	local cols = 4
	local shown = math.min(#cars, 24)
	local rows = math.max(1, math.ceil(shown / cols))
	local c = L.card(list, o.next(), 66 + rows * 84, "CarCard", Color3.fromHex("#2f7de1"), Color3.fromHex("#f2f8ff"))
	L.words(c, "WHICH CAR GOES ON SHOW?", 24, { Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 0, 32) })
	if #cars == 0 then
		L.words(c, "YOUR GARAGE IS EMPTY", 20, { TextXAlignment = CENTRE, Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 40) })
		return
	end
	local grid = Ui.new("Frame", { Name = "Grid", Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 0, rows * 84), BackgroundTransparency = 1, Parent = c })
	for i = 1, shown do
		local car = cars[i].car
		local on = there ~= nil and car.uid == there
		local col, r = (i - 1) % cols, (i - 1) // cols
		local tile = Ui.new("TextButton", { Name = `Car{i}`, Text = "", AutoButtonColor = false, Position = UDim2.new(col / cols, 6, 0, r * 84 + 2), Size = UDim2.new(1 / cols, -12, 0, 72), BackgroundColor3 = if on then Color3.fromHex("#e8f8e6") else Ui.WHITE, Parent = grid }, {
			Ui.corner(16),
			Ui.stroke(3, if on then Color3.fromHex("#43a047") else Ui.EDGE),
		})
		tile:SetAttribute("Flat", true)
		L.carDisc(tile, car.model, car.color, 54, UDim2.fromOffset(9, 9))
		local name = data.carDef(car.model).name
		local label = L.words(tile, name, Ui.fitSize(name, 18, 92, 12, Ui.TITLE_ENUM), { Position = UDim2.fromOffset(72, 8), Size = UDim2.new(1, -78, 0, 28) })
		label:SetAttribute("TitleFace", true)
		L.words(tile, if on then "✔ ON SHOW" else `PI {math.floor(cars[i].pi)}`, 17, { Name = "Pi", TextColor3 = if on then L.GREEN else Ui.MUTED, Position = UDim2.fromOffset(72, 38), Size = UDim2.new(1, -78, 0, 26) })
		tile.Activated:Connect(function()
			Sfx.click()
			ask("hqCar", if on then false else car.uid, function()
				o.kit.toast(if on then `🚗 {name} is home again` else `🚗 {name} is on show at the HQ!`)
			end)
		end)
	end
end

return HQ
