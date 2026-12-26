--!strict
-- The top-right keys, grouped (Kegan, 2026-12-26: "Laptop top right is way too busy, optimize
-- menu navigation for few buttons and combine submenus for like features"). Keys for alike
-- menus fold into one key each, and tapping it drops a small card down under it listing them:
--   🎁 Rewards: Daily Rewards, Advent, Codes
--   ⭐ Star Pass: Star Pass, Daily Deals
--   🔥 Events: Events, Golden Keys (🔥, not 🏆: the trophy pill beside it has the trophy)
-- Lucky Roll keeps its own key (its free rolls are the row's busiest badge), and the trade key
-- still only turns up while someone has asked you to trade.
--
-- The menus' own keys (each Panels module's hudButton) stay exactly as they were, with their
-- badges and showing rules: they just live in the card now. A group key shows while any of its
-- keys would; with only one of them showing, a tap opens that menu straight away. Its badge adds
-- up its keys' badges ("!" where one isn't a number), so news still shows on the row.
--
-- The card is under the key it came from, inside the keys row (it scales and hides with it);
-- Hud reads ctx.keyMenu() as it does an open menu's sheet, so the pieces it reaches over (the
-- right-hand column's top on a short screen) step aside while it's down.

local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)
local TapTip = require(script.Parent.TapTip)

local KeyGroups = {}
KeyGroups._refresh = {} :: { [string]: () -> () }
KeyGroups._open = {} :: { [string]: () -> () }

export type Group = { name: string, icon: string, tip: string, keys: { string }, labels: { string } }

KeyGroups.GROUPS = {
	{ name = "Rewards", icon = "🎁", tip = "Rewards", keys = { "Login", "Advent", "Codes" }, labels = { "Daily Rewards", "Advent", "Codes" } },
	{ name = "Pass", icon = "⭐", tip = "Star Pass", keys = { "Season", "Deals" }, labels = { "Star Pass", "Deals" } },
	{ name = "Challenges", icon = "🔥", tip = "Events", keys = { "Events", "Keys" }, labels = { "Events", "Golden Keys" } },
} :: { Group }

local ROW_H = Ui.HUD_TILE + 8 -- a key slot's height (Ui.hudTile)
local PAD = 8
local GAP = 4
local LABEL = 18 -- Luckiest Guy (Ui.text picks it from 16 up)

-- The open card (one at a time) and how to fold it.
local openCard: Frame? = nil
local closeOpen: (() -> ())? = nil

function KeyGroups.close()
	if closeOpen then
		closeOpen()
	end
end

function KeyGroups.isOpen(): boolean
	return openCard ~= nil and openCard.Visible
end

local function badgeOf(slot: Instance): (boolean, number?)
	for _, d in slot:GetDescendants() do
		if d.Name == "Badge" and d:IsA("GuiObject") and d.Visible then
			local l = d:FindFirstChildWhichIsA("TextLabel")
			return true, if l then tonumber(l.Text) else nil
		end
	end
	return false, nil
end

-- Folds the row's keys into their groups. Call once the Panels' hudButtons have made theirs.
function KeyGroups.build(row: Frame, ctx: any)
	-- For Hud's cover: where the open card is, in screen pixels, or nothing.
	ctx.keyMenu = function(): (Vector2?, Vector2?)
		local c = openCard
		if not c or not c.Visible then
			return nil, nil
		end
		-- (The keys row hidden for a drive, a menu or the explore mode takes the card with it.)
		local o: Instance? = c
		while o and o:IsA("GuiObject") do
			if not (o :: GuiObject).Visible then
				return nil, nil
			end
			o = o.Parent
		end
		return c.AbsolutePosition, c.AbsoluteSize
	end

	for _, g in KeyGroups.GROUPS do
		local members: { Frame } = {}
		local labels: { string } = {}
		local order = math.huge
		for i, name in g.keys do
			local slot = row:FindFirstChild(name)
			if slot and slot:IsA("Frame") then
				table.insert(members, slot)
				table.insert(labels, g.labels[i])
				order = math.min(order, slot.LayoutOrder)
			end
		end
		if #members == 0 then
			continue
		end
		local slot, face = Ui.hudTile(row, g.name, order, g.icon)
		slot.Visible = false
		face:SetAttribute("Tip", g.tip)
		local badge, badgeText = Ui.badge(face)

		-- The card: a navy pill under the key, its right edge on the key's, one line per menu:
		-- its name, then its own key. As wide as the longest name that shows (layout).
		local KEY_W = 10 + Ui.HUD_TILE + 5
		local cardW = PAD + 100 + KEY_W + PAD
		local card, cardFace = Ui.pill({
			Name = "KeyMenu",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 1, 6),
			Size = UDim2.fromOffset(cardW, PAD * 2 + #members * ROW_H),
			ZIndex = 20,
			Visible = false,
			Parent = slot,
		}, 16)
		local lines: { Frame } = {}
		for i, m in members do
			local line = Ui.new("Frame", { Name = m.Name .. "Line", Size = UDim2.new(1, -PAD * 2, 0, ROW_H), BackgroundTransparency = 1, Parent = cardFace })
			Ui.text({ Name = "Label", Text = labels[i], TextSize = LABEL, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, -KEY_W, 1, 0), Stroke = 1.5, Shadow = 2, Parent = line })
			-- The name opens its menu too, not just the key beside it.
			local tap = Ui.new("TextButton", { Name = "Tap", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, ZIndex = 3, Size = UDim2.new(1, -KEY_W, 1, 0), Parent = line })
			tap:SetAttribute("NoMotion", true)
			local panel = string.lower(m.Name)
			Ui.onTap(tap, function()
				KeyGroups.close()
				ctx.open(panel)
			end)
			m.LayoutOrder = i
			m.AnchorPoint = Vector2.new(1, 0)
			m.Position = UDim2.fromScale(1, 0)
			m.Parent = line
			lines[i] = line
		end

		local function shownKeys(): { Frame }
			local out = {}
			for _, m in members do
				if m.Visible then
					table.insert(out, m)
				end
			end
			return out
		end
		-- Lines for the keys that show, top down; the card's height follows.
		local function layout()
			local y, w = PAD, 0
			for i, m in members do
				if m.Visible then
					-- (Measured each time: the language can change in the Menu.)
					w = math.max(w, math.ceil(Ui.textWidth(labels[i], LABEL)))
				end
			end
			cardW = PAD + 6 + w + KEY_W + PAD
			for i, m in members do
				local line = lines[i]
				line.Visible = m.Visible
				if m.Visible then
					line.Position = UDim2.fromOffset(PAD, y)
					y += ROW_H
				end
			end
			-- (A slot has a little air under its key already: as much shows below as above.)
			local want = UDim2.fromOffset(cardW, y + PAD - 4)
			if card.Size ~= want then
				card.Size = want
			end
		end
		local function setOpen(on: boolean)
			if on then
				if openCard and openCard ~= card then
					KeyGroups.close()
				end
				layout()
				card.Visible = true
				openCard = card
				closeOpen = function()
					card.Visible = false
					if openCard == card then
						openCard, closeOpen = nil, nil
					end
					if ctx.coverHud then
						ctx.coverHud()
					end
				end
			elseif closeOpen and openCard == card then
				closeOpen()
			end
			if ctx.coverHud then
				ctx.coverHud()
			end
		end
		Ui.onTap(face, function()
			-- (Tapped through an open menu's backdrop: that menu goes first, as for any other key.)
			if Ui.tapThrough ~= nil and ctx.close then
				ctx.close()
			end
			local keys = shownKeys()
			if #keys == 1 then
				-- One menu in the group: no card, that menu.
				KeyGroups.close()
				if ctx.open then
					ctx.open(string.lower(keys[1].Name))
				end
				return
			end
			setOpen(not card.Visible)
		end)
		TapTip.hold(face, g.tip)
		-- Picking a menu in the card folds it away (its own key opens the menu as ever).
		for _, m in members do
			for _, d in m:GetDescendants() do
				if d:IsA("GuiButton") then
					(d :: GuiButton).Activated:Connect(function()
						task.defer(setOpen, false)
					end)
				end
			end
		end

		local function refresh()
			local any, total, word = false, 0, false
			for _, m in members do
				if m.Visible then
					any = true
					local has, n = badgeOf(m)
					if has then
						if n then
							total += n
						else
							word = true
						end
					end
				end
			end
			if slot.Visible ~= any then
				slot.Visible = any
			end
			if not any and card.Visible then
				setOpen(false)
			end
			local text = if word then "!" elseif total > 99 then "99+" else tostring(total)
			badge.Visible = word or total > 0
			if badgeText.Text ~= text then
				Ui.setText(badgeText, text)
			end
			-- (Laid out while it's shut too, so it opens at its right size.)
			layout()
			-- The keys row going away (a drive, a menu) folds the card, so it isn't there on return.
			if card.Visible and not ctx.keyMenu() then
				setOpen(false)
			end
		end
		for _, m in members do
			m:GetPropertyChangedSignal("Visible"):Connect(refresh)
			for _, d in m:GetDescendants() do
				if d.Name == "Badge" and d:IsA("GuiObject") then
					d:GetPropertyChangedSignal("Visible"):Connect(refresh)
					local l = d:FindFirstChildWhichIsA("TextLabel")
					if l then
						l:GetPropertyChangedSignal("Text"):Connect(refresh)
					end
				end
			end
		end
		-- (Also on the HUD's half-second beat: the preview emulator's signals don't fire.)
		KeyGroups._refresh[g.name] = refresh
		-- (Previews open a card by name: tools/emulate/clicks.luau KEYMENU.)
		KeyGroups._open[g.name] = function()
			setOpen(true)
		end
		refresh()
	end

	-- A tap anywhere off the card folds it (a tap on its own group key toggles it there).
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		local c = openCard
		if not c or not c.Visible then
			return
		end
		-- (Ui.tapPoint: the HUD runs under Roblox's top bar, an input's position starts below it.)
		local p = Ui.tapPoint(input, c)
		if not p then
			return
		end
		local key = c.Parent :: GuiObject
		for _, box in { c :: GuiObject, key } do
			local at, size = box.AbsolutePosition, box.AbsoluteSize
			if p.X >= at.X and p.X <= at.X + size.X and p.Y >= at.Y and p.Y <= at.Y + size.Y then
				return
			end
		end
		task.defer(KeyGroups.close)
	end)
end

function KeyGroups.refreshAll()
	for _, f in KeyGroups._refresh do
		f()
	end
end

return KeyGroups
