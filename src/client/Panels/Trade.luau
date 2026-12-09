--!strict
-- The Trading Post (Roblox only; the rules and swaps are server/Trades, the hub booth
-- shared/TradingPost): swap cars with another player in this server, shinies too.
--
-- Opened by the hub booth's prompt (attribute TradingPost), the 🤝 Trade button on a player's
-- card (Social/Card), or the 🤝 button that shows in the HUD while a request waits. With no trade
-- on, it lists the requests waiting and the players here. In a trade it shows both offers side by
-- side with each car's rarity and value, the player's garage to add cars from, and Ready, then
-- (after a countdown) Confirm. Closing the menu leaves the trade.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Thumb = require(script.Parent.Parent.Thumb)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Juice = require(script.Parent.Parent.Juice)
local RollOdds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RollOdds")) :: any
local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("data")) :: any

local Trade = {}
Trade.id = "trade"
Trade.hudOrder = 7

local MAX = 4 -- cars a side (server/Trades MAX)
local TEAL = Color3.fromHex("#16a3a0")
local TEAL_DARK = Color3.fromHex("#0d5f63")
local GOLD = Color3.fromHex("#ffc531")
local RED = Color3.fromHex("#c62828")
local GREEN = Color3.fromHex("#2e7d32")
local DARK = Color3.fromHex("#141b3a")
local GOLD_DARK = Color3.fromHex("#b07400")
-- A locked car's short tag in the garage.
local LOCK_TAG: { [string]: string } = { pack = "Robux pack car", gems = "Gem car", pass = "Star Pass car", parked = "Coming soon", unknown = "Locked" }

local WHY: { [string]: string } = {
	["not here"] = "They've left this server",
	["in a trade"] = "Finish your trade first",
	["they're trading"] = "They're in another trade right now",
	["trade wait"] = "Wait a few seconds between trades",
	wait = "Give them a moment before asking again",
	expired = "That trade request has run out",
	["too many"] = `Up to {MAX} cars each`,
	gone = "That car isn't in the garage any more",
	pack = "Robux pack cars can't be traded",
	gems = "Gem cars can't be traded",
	pass = "Star Pass cars can't be traded",
	parked = "That car can't be traded yet",
	["add a car"] = "Add at least one car first",
	["not yet"] = "Wait for the countdown",
	busy = "Couldn't trade right now. Try again.",
	failed = "The trade didn't go through. Nothing changed.",
	["no trade"] = "That trade has ended",
	["town not loaded"] = "Your town is still loading",
	["slow down"] = "Slow down a little",
}

local CLOSED: { [string]: string } = {
	cancelled = "cancelled the trade",
	timeout = "The trade closed after 5 quiet minutes",
	failed = "The trade didn't go through. Nothing changed.",
	["not here"] = "The other player left, so the trade closed",
	gone = "A car left a garage, so the trade closed",
}

-- What the menu shows now (the server's last word): { kind = "lobby" | "trade", ... }.
local state: any = nil
local redraw: (() -> ())? = nil
local invites: { any } = {}
local invitesAt = 0
local inviteChanged = Instance.new("BindableEvent")

local function tierOf(model: string): any?
	return RollOdds.tierOf(model)
end

-- Why a car can't be traded (server/Trades.tradable), or nil.
local function lockOf(def: any): string?
	if type(def) ~= "table" then
		return "unknown"
	end
	if def.pack then
		return "pack"
	end
	if type(def.bucks) == "number" and def.bucks > 0 then
		return "gems"
	end
	if def.season then
		return "pass"
	end
	if def.parked then
		return "parked"
	end
	return nil
end
Trade.lockOf = lockOf

local function commas(n: number): string
	return RollOdds.commas(math.floor(n))
end

-- A car's tag line: its shiny finish and rarity, e.g. "💎 Diamond · Epic".
local function tagOf(car: any): (string, Color3)
	local parts = {}
	local color = Ui.MUTED
	local shiny = RollOdds.shiny(car.finish)
	if shiny then
		table.insert(parts, `{shiny.icon} {shiny.name}`)
		color = Color3.fromHex(shiny.color)
	end
	local t = tierOf(car.model)
	if t then
		table.insert(parts, t.name)
		if not shiny then
			color = Color3.fromHex(t.color)
		end
	end
	return table.concat(parts, " · "), color
end

-- The requests still open, counted down since they came.
local function waiting(): { any }
	local gone = os.clock() - invitesAt
	local out = {}
	for _, inv in invites do
		if (inv.left or 0) - gone > 0 then
			table.insert(out, inv)
		end
	end
	return out
end

local heard: (any, any) -> ()

local function say(ctx: any, why: any)
	ctx.toast(WHY[why] or "That didn't work. Try again.")
end

-- Asks another player here to trade (the player card's 🤝 Trade button).
function Trade.ask(ctx: any, userId: number, name: string): boolean
	local ok, why = Remote.social("tradeAsk", userId, true)
	if ok then
		ctx.toast(`🤝 Trade request sent to {name}`)
		Sfx.send()
	else
		say(ctx, why)
	end
	return ok
end

local function answer(ctx: any, id: string, yes: boolean)
	for i, inv in invites do
		if inv.id == id then
			table.remove(invites, i)
			break
		end
	end
	inviteChanged:Fire()
	local ok, why = Remote.social("tradeAnswer", { id = id, yes = yes }, true)
	if not ok then
		say(ctx, why)
	elseif yes then
		ctx.open("trade")
	end
end

-- One car tile in an offer: its picture, name, tag and value.
local function offerTile(parent: Instance, car: any, order: number)
	local def = Data.carDef(car.model)
	local tag, tagColor = tagOf(car)
	local tile = Ui.new("Frame", { Name = "Car", LayoutOrder = order, BackgroundColor3 = Ui.WHITE, Parent = parent }, { Ui.corner(10), Ui.stroke(2, tagColor) })
	local pic = Ui.new("Frame", { Name = "Pic", Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 0, 54), BackgroundTransparency = 1, Parent = tile })
	pcall(function()
		local vp = Thumb.car(car.model, UDim2.fromScale(1, 1), { color = car.color or "#e53935", finish = car.finish or "gloss" } :: any, nil, nil, nil, car.trim, car.skin)
		vp.Parent = pic
	end)
	Ui.text({ Name = "CarName", Text = if def then def.name else car.model, TextSize = 13, TextScaled = true, TextColor3 = Ui.INK, Position = UDim2.fromOffset(4, 56), Size = UDim2.new(1, -8, 0, 16), Parent = tile })
	Ui.text({ Name = "Tag", Text = if tag ~= "" then tag else "Car", Body = true, Weight = "heavy", TextSize = 11, TextScaled = true, TextColor3 = tagColor, Position = UDim2.fromOffset(4, 72), Size = UDim2.new(1, -8, 0, 13), Parent = tile })
	Ui.text({ Name = "Value", Text = `🪙 {commas(def and def.price or 0)}`, Body = true, TextSize = 11, TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(4, 85), Size = UDim2.new(1, -8, 0, 13), Parent = tile })
end

-- One side's offer box.
local function offerBox(parent: Instance, title: string, side: any, x: number, accent: Color3)
	local box = Ui.new("Frame", { Name = "Offer", Position = UDim2.new(x, if x > 0 then 4 else 0, 0, 0), Size = UDim2.new(0.5, -4, 1, 0), BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(if side.ready then 3 else 2, if side.confirm then GREEN elseif side.ready then GOLD else Ui.EDGE),
	})
	local head = Ui.new("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = accent, Parent = box }, { Ui.corner(14) })
	Ui.text({ Text = title, TextSize = 15, TextScaled = true, Stroke = 1.2, StrokeColor = Ui.BLACK, Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -16, 1, -6), Parent = head })
	local badge = if side.confirm then "✅ Confirmed" elseif side.ready then "⭐ Ready" else "Picking…"
	Ui.text({ Name = "Status", Text = badge, Body = true, Weight = "heavy", TextSize = 12, TextColor3 = if side.confirm then GREEN elseif side.ready then GOLD_DARK else Ui.MUTED, Position = UDim2.new(0, 0, 1, -18), Size = UDim2.new(1, 0, 0, 16), Parent = box })
	local grid = Ui.new("Frame", { Name = "Cars", Position = UDim2.fromOffset(6, 36), Size = UDim2.new(1, -12, 1, -56), BackgroundTransparency = 1, Parent = box }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 0.5, -3), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, car in side.offer or {} do
		offerTile(grid, car, i)
	end
	if #(side.offer or {}) == 0 then
		Ui.text({ Text = "No cars yet", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, Size = UDim2.new(1, 0, 0, 20), Parent = grid })
	end
	-- The offer's total value.
	local total = 0
	for _, car in side.offer or {} do
		local def = Data.carDef(car.model)
		total += if def then def.price or 0 else 0
	end
	return total
end

function Trade.open(ctx: any): Instance
	local overlay, _sheet, body = Ui.panel(ctx.gui, "🤝 Trading Post", { width = 620, height = 740, onClose = ctx.close })
	local alive = true
	local inTrade = false
	overlay.Destroying:Connect(function()
		alive = false
		redraw = nil
		-- Closing the menu leaves the trade (the other player is told).
		if inTrade and state and state.kind == "trade" and state.stage ~= "commit" then
			task.spawn(Remote.social, "tradeCancel", nil, true)
		end
		state = nil
	end)
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	-- The cars picked for this player's offer (uids), kept in step with the server's view.
	local picked: { string } = {}
	local sending = false

	local function clear()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end

	local function sendOffer()
		if sending then
			return
		end
		sending = true
		local ok, why = Remote.social("tradeOffer", picked, true)
		sending = false
		if not ok then
			say(ctx, why)
		end
	end

	local function lobby()
		clear()
		local rules = Ui.new("Frame", { Name = "Rules", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(14), Ui.stroke(3, TEAL), Ui.gradient("#13827f", "#0b4b50") })
		Ui.text({ Text = "Swap cars with players here!", TextSize = 20, TextScaled = true, Stroke = 1.5, StrokeColor = Ui.BLACK, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 26), Parent = rules })
		Ui.text({
			Text = `Cars for cars, up to {MAX} each. Shinies welcome! Robux pack, gem and Star Pass cars stay in your garage. Both press Ready, then Confirm.`,
			Body = true,
			TextSize = 14,
			TextWrapped = true,
			TextColor3 = Color3.fromHex("#e6fffd"),
			Position = UDim2.fromOffset(12, 38),
			Size = UDim2.new(1, -24, 0, 52),
			Parent = rules,
		})
		local n = 1
		local function heading(text: string)
			n += 1
			Ui.text({ Text = text, TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 24), Parent = list })
		end
		local function row(text: string, sub: string?): Frame
			n += 1
			local r = Ui.new("Frame", { Name = "Row", LayoutOrder = n, Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(12), Ui.stroke(2, Ui.EDGE) })
			Ui.text({ Text = text, TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -220, 0, 22), Parent = r })
			if sub then
				Ui.text({ Text = sub, Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -220, 0, 16), Parent = r })
			end
			return r
		end
		local asks = waiting()
		if #asks > 0 then
			heading("Trade requests")
			for _, inv in asks do
				local r = row(`🤝 {inv.name}`, "wants to trade cars with you")
				Ui.buy({ Name = "Accept", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -112, 0.5, 0), Size = UDim2.fromOffset(96, 38), Parent = r }, "Accept", "green", function()
					task.spawn(answer, ctx, inv.id, true)
				end, 15)
				Ui.buy({ Name = "Decline", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(96, 38), Parent = r }, "No thanks", "grey", function()
					task.spawn(answer, ctx, inv.id, false)
				end, 14)
			end
		end
		heading("Players here")
		local players = if state and state.players then state.players else {}
		table.sort(players, function(a, b)
			if (a.friend == true) ~= (b.friend == true) then
				return a.friend == true
			end
			return tostring(a.name) < tostring(b.name)
		end)
		if #players == 0 then
			n += 1
			Ui.text({ Text = "Nobody else is here yet. Invite friends from the Friends menu!", Body = true, TextSize = 14, TextWrapped = true, TextColor3 = Ui.MUTED, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 40), Parent = list })
		end
		for _, p in players do
			local r = row(`{if p.friend then "⭐ " else ""}{p.name}`, `Level {p.level or 1}`)
			if p.busy then
				Ui.buy({ Name = "Busy", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(120, 38), Parent = r }, "Trading…", "grey", nil, 14)
			else
				Ui.buy({ Name = "Ask", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(120, 38), Parent = r }, "🤝 Trade", "green", function()
					task.spawn(Trade.ask, ctx, p.id, p.name)
				end, 15)
			end
		end
	end

	local function trade()
		clear()
		local s = state
		picked = {}
		for _, c in s.me.offer or {} do
			table.insert(picked, c.uid)
		end
		-- The two offers side by side.
		local offers = Ui.new("Frame", { Name = "Offers", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 260), BackgroundTransparency = 1, Parent = list })
		local mine = offerBox(offers, "You give", s.me, 0, Color3.fromHex("#ff8a1f"))
		local theirs = offerBox(offers, `{s.them.name} gives`, s.them, 0.5, TEAL)
		-- A swap badge between them.
		local swap = Ui.new("Frame", { Name = "Swap", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = GOLD, ZIndex = 3, Parent = offers }, { Ui.round(), Ui.stroke(3, Ui.WHITE) })
		Ui.text({ Text = "⇄", TextSize = 24, ZIndex = 4, Size = UDim2.fromScale(1, 1), TextColor3 = DARK, Parent = swap })

		-- What's happening and the buttons.
		local bar = Ui.new("Frame", { Name = "Bar", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(14), Ui.stroke(2, Ui.EDGE) })
		local status = ""
		if s.stage == "commit" then
			status = "🔄 Swapping cars…"
		elseif s.stage == "confirm" then
			status = if s.me.confirm then `Waiting for {s.them.name} to confirm…` else "Check both sides, then press CONFIRM to swap!"
		elseif s.stage == "count" then
			status = `Check both offers carefully! Confirm opens in {math.ceil(s.left or 0)}…`
		elseif s.me.ready then
			status = `Waiting for {s.them.name} to press Ready…`
		elseif #picked == 0 then
			status = "Tap cars in your garage below to add them"
		else
			status = "Happy with both sides? Press READY"
		end
		Ui.text({ Name = "Status", Text = status, TextSize = 16, TextScaled = true, TextColor3 = Ui.INK, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 22), Parent = bar })
		local diff = theirs - mine
		Ui.text({
			Name = "Values",
			Text = `Value: you give 🪙 {commas(mine)}, you get 🪙 {commas(theirs)}{if diff < 0 and mine > 0 then "  ⚠️ you give more" else ""}`,
			Body = true,
			TextSize = 13,
			TextColor3 = if diff < 0 and mine > 0 then RED else Ui.MUTED,
			Position = UDim2.fromOffset(12, 28),
			Size = UDim2.new(1, -24, 0, 18),
			Parent = bar,
		})
		local busy = s.stage == "commit"
		local mainText, mainKind, mainFn
		if s.stage == "confirm" then
			mainText = if s.me.confirm then "Confirmed ✅" else "CONFIRM TRADE"
			mainKind = if s.me.confirm then "grey" else "green"
			mainFn = if s.me.confirm then nil else function()
				local ok, why = Remote.social("tradeConfirm", nil, true)
				if not ok and why ~= "failed" then
					say(ctx, why)
				end
			end
		elseif s.stage == "count" then
			mainText = `Confirm in {math.ceil(s.left or 0)}…`
			mainKind = "grey"
		else
			mainText = if s.me.ready then "Not ready" else "READY"
			mainKind = if s.me.ready then "garage" else "green"
			mainFn = function()
				local ok, why = Remote.social("tradeReady", not s.me.ready, true)
				if not ok then
					say(ctx, why)
				end
			end
		end
		Ui.buy({ Name = "Main", Position = UDim2.fromOffset(12, 54), Size = UDim2.new(0.62, -18, 0, 42), Parent = bar }, mainText, if busy then "grey" else mainKind, if busy then nil else mainFn, 18)
		-- Un-ready during the countdown too (any change to an offer does the same).
		Ui.buy({ Name = "Cancel", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 54), Size = UDim2.new(0.38, -6, 0, 42), Parent = bar }, if s.stage == "count" then "Wait, stop!" else "Leave trade", if busy then "grey" else "broke", if busy then nil else function()
			if s.stage == "count" then
				task.spawn(Remote.social, "tradeReady", false, true)
			else
				task.spawn(Remote.social, "tradeCancel", nil, true)
				inTrade = false
				ctx.close()
			end
		end, 15)

		-- The garage: tap a car to add it to the offer or take it off.
		Ui.text({ Text = `Your garage ({#picked}/{MAX} picked)`, TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 24), Parent = list })
		local cars = {}
		local snap = Remote.last
		for _, c in (snap and snap.save and snap.save.cars) or {} do
			table.insert(cars, c)
		end
		local inOffer: { [string]: boolean } = {}
		for _, uid in picked do
			inOffer[uid] = true
		end
		-- Tradable first, the most valuable first.
		table.sort(cars, function(a, b)
			local da, db = Data.carDef(a.model), Data.carDef(b.model)
			local la, lb = lockOf(da) ~= nil, lockOf(db) ~= nil
			if la ~= lb then
				return lb
			end
			local pa, pb = (da and da.price or 0), (db and db.price or 0)
			if pa ~= pb then
				return pa > pb
			end
			return tostring(a.uid) < tostring(b.uid)
		end)
		local rows = math.max(1, math.ceil(#cars / 3))
		local garage = Ui.new("Frame", { Name = "Garage", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, rows * 70 + (rows - 1) * 6), BackgroundTransparency = 1, Parent = list }, {
			Ui.new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -4, 0, 70), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for i, c in cars do
			local def = Data.carDef(c.model)
			local lock = lockOf(def)
			local on = inOffer[c.uid] == true
			local tag, tagColor = tagOf(c)
			local cell = Ui.new("TextButton", {
				Name = "Car",
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = i,
				BackgroundColor3 = if on then Color3.fromHex("#fff4cc") elseif lock then Color3.fromHex("#eef1f5") else Ui.WHITE,
				Parent = garage,
			}, { Ui.corner(10), Ui.stroke(if on then 3 else 2, if on then GOLD elseif lock then Ui.EDGE else tagColor) })
			local dot = Ui.new("Frame", { Name = "Paint", Position = UDim2.fromOffset(8, 10), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromHex(c.color or "#e53935"), Parent = cell }, { Ui.round(), Ui.stroke(1.5, Ui.WHITE) })
			local _ = dot
			Ui.text({ Text = if def then def.name else c.model, TextSize = 13, TextScaled = true, TextColor3 = if lock then Ui.MUTED else Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(30, 6), Size = UDim2.new(1, -36, 0, 22), Parent = cell })
			Ui.text({
				Text = if lock then `🔒 {LOCK_TAG[lock] or "Locked"}` elseif tag ~= "" then tag else `🪙 {commas(def and def.price or 0)}`,
				Body = true,
				Weight = "heavy",
				TextSize = 11,
				TextScaled = true,
				TextColor3 = if lock then Ui.MUTED else tagColor,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(8, 30),
				Size = UDim2.new(1, -16, 0, 14),
				Parent = cell,
			})
			Ui.text({ Text = if on then "✓ In your offer" elseif lock then "" else "Tap to add", Body = true, TextSize = 11, TextColor3 = if on then GREEN else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(8, 48), Size = UDim2.new(1, -16, 0, 14), Parent = cell })
			cell.Activated:Connect(function()
				if busy then
					return
				end
				if lock then
					ctx.toast(WHY[lock] or "That car can't be traded")
					return
				end
				if on then
					for k, uid in picked do
						if uid == c.uid then
							table.remove(picked, k)
							break
						end
					end
				elseif #picked >= MAX then
					ctx.toast(WHY["too many"])
					return
				else
					table.insert(picked, c.uid)
				end
				Sfx.trade.put()
				task.spawn(sendOffer)
			end)
		end
	end

	redraw = function()
		if not alive or not overlay.Parent then
			alive = false
			return
		end
		if state and state.kind == "trade" then
			inTrade = true
			trade()
		else
			inTrade = false
			lobby()
		end
	end

	Ui.text({ Name = "Loading", Text = "Loading…", Body = true, TextSize = 16, TextColor3 = Ui.MUTED, Size = UDim2.new(1, 0, 0, 30), Parent = list })
	task.spawn(function()
		local ok, got = Remote.social("tradeState", nil, true)
		if not alive then
			return
		end
		if ok and type(got) == "table" then
			if got.kind == "lobby" then
				invites, invitesAt = got.invites or {}, os.clock()
				inviteChanged:Fire()
			end
			-- (A pushed trade view may have come first: keep it.)
			if not (state and state.kind == "trade" and got.kind == "lobby") then
				state = got
			end
		else
			state = { kind = "lobby", players = {} }
		end
		if redraw then
			redraw()
		end
	end)
	-- The countdown ticks on screen between the server's messages.
	task.spawn(function()
		while alive do
			task.wait(1)
			if state and state.kind == "trade" and state.stage == "count" and state.left and state.left > 0 then
				state.left = math.max(0, state.left - 1)
				Sfx.trade.tick()
				if redraw then
					redraw()
				end
			end
		end
	end)
	return overlay
end

-- Sounds for what changed between two of the server's trade messages: a car put in or taken out,
-- Ready or Confirm pressed (by either side), the countdown starting.
heard = function(before: any, after: any)
	if not (before and before.kind == "trade" and after.me and after.them and before.me and before.them) then
		return
	end
	local ready = nil
	for _, k in { "me", "them" } do
		local a, b = after[k], before[k]
		if #(a.offer or {}) ~= #(b.offer or {}) and k == "them" then
			Sfx.trade.put()
		end
		if (a.ready and true or false) ~= (b.ready and true or false) then
			ready = a.ready and true or false
		end
		if a.confirm and not b.confirm then
			ready = true
		end
	end
	if ready ~= nil then
		Sfx.trade.ready(ready)
	end
end

-- A small banner at the top of the screen for a trade request, with Accept and No thanks.
local bannerFrame: Frame? = nil
local function inviteBanner(ctx: any, inv: any)
	if bannerFrame then
		bannerFrame:Destroy()
	end
	local b = Ui.new("Frame", {
		Name = "TradeAsk",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -110),
		Size = UDim2.new(0.92, 0, 0, 92),
		BackgroundColor3 = DARK,
		ZIndex = 50,
		Parent = ctx.gui,
	}, { Ui.corner(16), Ui.stroke(3, TEAL), Ui.new("UISizeConstraint", { MaxSize = Vector2.new(460, 92) }) })
	bannerFrame = b
	Ui.text({ Text = `🤝 {inv.name} wants to trade cars!`, TextSize = 18, TextScaled = true, ZIndex = 51, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 28), Stroke = 1.5, StrokeColor = Ui.BLACK, Parent = b })
	local function done()
		if b.Parent then
			b:Destroy()
		end
	end
	local _, yes = Ui.buy({ Name = "Accept", ZIndex = 51, Position = UDim2.new(0, 12, 0, 42), Size = UDim2.new(0.5, -18, 0, 40), Parent = b }, "Accept", "green", function()
		done()
		task.spawn(answer, ctx, inv.id, true)
	end, 16)
	local _2, no = Ui.buy({ Name = "Decline", ZIndex = 51, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 42), Size = UDim2.new(0.5, -18, 0, 40), Parent = b }, "No thanks", "grey", function()
		done()
		task.spawn(answer, ctx, inv.id, false)
	end, 15)
	for _, x in { yes, no } do
		for _, d in x:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 52
			end
		end
		x.ZIndex = 52
	end
	Sfx.trade.request()
	TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
	task.delay(inv.left or 30, done)
end

-- The 🤝 button in the top-right row: only there while a trade request waits (with a count).
-- Also listens for the booth's prompt and the server's trade messages.
function Trade.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot = Ui.new("Frame", { Name = "Trade", Size = UDim2.fromOffset(40, 43), BackgroundTransparency = 1, LayoutOrder = Trade.hudOrder, Visible = false, Parent = row })
	local _, face = Ui.button({ Name = "TradeButton", Position = UDim2.fromOffset(2.5, 5.5), Size = UDim2.fromOffset(35, 35), Parent = slot }, "green", function()
		ctx.open("trade")
	end, { radius = 12, stroke = 2.5, drop = 3, split = 0.5, flat = true })
	Ui.text({ Text = "🤝", TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = face })
	local badge = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -6), Size = UDim2.fromOffset(20, 18), BackgroundColor3 = Color3.fromHex("#e53935"), ZIndex = 3, Parent = face }, { Ui.corner(9), Ui.stroke(2, Ui.WHITE) })
	local badgeText = Ui.text({ Text = "", TextSize = 11, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = badge })
	local tutorialDone = false
	local function show()
		local n = #waiting()
		slot.Visible = tutorialDone and n > 0
		Ui.setText(badgeText, tostring(n))
	end
	inviteChanged.Event:Connect(show)
	-- (pcall: the preview emulator has no prompts.)
	pcall(function()
		ProximityPromptService.PromptTriggered:Connect(function(prompt)
			if prompt:GetAttribute("TradingPost") then
				ctx.open("trade")
			end
		end)
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
		local ev = remotes and remotes:WaitForChild("Trade", 30)
		if not ev then
			return
		end
		(ev :: RemoteEvent).OnClientEvent:Connect(function(msg: any)
			if type(msg) ~= "table" then
				return
			end
			if msg.kind == "invite" then
				-- Keep the list counted from now.
				local kept = waiting()
				local gone = os.clock() - invitesAt
				for _, inv in kept do
					inv.left = (inv.left or 0) - gone
				end
				table.insert(kept, msg)
				invites, invitesAt = kept, os.clock()
				inviteChanged:Fire()
				if ctx.panel() == "trade" and state and state.kind == "lobby" then
					if redraw then
						redraw()
					end
				else
					inviteBanner(ctx, msg)
				end
			elseif msg.kind == "trade" then
				pcall(heard, state, msg)
				state = msg
				if ctx.panel() ~= "trade" then
					ctx.open("trade")
				elseif redraw then
					redraw()
				end
			elseif msg.kind == "done" then
				state = nil
				if ctx.panel() == "trade" then
					ctx.close()
				end
				ctx.toast(`🤝 Trade done with {msg.name}! {msg.got} new car{if msg.got == 1 then "" else "s"} in your garage.`)
				Sfx.trade.done()
				pcall(Juice.celebrate, 1)
			elseif msg.kind == "closed" then
				local was = state and state.kind == "trade"
				state = nil
				if was and ctx.panel() == "trade" then
					ctx.close()
				end
				local text = CLOSED[msg.why] or WHY[msg.why] or "The trade closed"
				if was then
					Sfx.trade.cancel()
				end
				ctx.toast(if msg.why == "cancelled" then `{msg.name or "They"} {text}` else text)
			elseif msg.kind == "declined" then
				ctx.toast(`{msg.name} said no thanks to trading`)
			end
		end)
	end)
	return function(s: any)
		tutorialDone = (s.tutorial or 99) >= require(ReplicatedStorage.Shared.Tutorial).DONE
		show()
	end
end

local _ = Players
return Trade
