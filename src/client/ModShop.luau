--!strict
-- The garage's Mods tab (the web's ModShop): pick a slot, tap a part to try it on the car on the
-- turntable, then fit it. A part bought once for a car goes back on for free.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Remote = require(script.Parent.Remote)
local SkinShop = require(script.Parent.SkinShop)
local Ui = require(script.Parent.Ui)
local Kit = require(script.Parent.GarageKit)

local ModShop = {}

local LINE = Ui.LINE

local STAT_NAME = { power = "Power", grip = "Grip", weight = "Weight" }
local TREAD_NAME = { wet = "Rain", snow = "Snow", dust = "Sand" }

-- The slot the tab is on (kept while the garage stays open).
local slot = "spoiler"

-- The car's mods with `tryId` swapped into its slot, for previewing before buying.
function ModShop.withMod(mods: { string }?, tryId: string?): { string }
	local m = tryId and data.modDef(tryId)
	if not m then
		return mods or {}
	end
	local out = {}
	local have: { string } = mods or {}
	for _, id in have do
		local d = data.modDef(id)
		if not d or d.slot ~= m.slot then
			table.insert(out, id)
		end
	end
	table.insert(out, m.id)
	return out
end

-- Back to the first slot, for a fresh visit.
function ModShop.reset()
	slot = "spoiler"
end

-- What a part does, one chip each ("+2 Grip", "Rain 80%").
local function statBits(m: any): { string }
	local bits = {}
	if m.tread then
		-- Tires add no PI; they hold the strip in bad weather.
		for _, k in { "wet", "snow", "dust" } do
			local v = m.tread[k]
			if v then
				table.insert(bits, if v < 1 then `{TREAD_NAME[k]} {math.round(v * 100)}%` else TREAD_NAME[k])
			end
		end
	else
		for _, k in { "power", "grip", "weight" } do
			local v = m[k]
			if v and v ~= 0 then
				table.insert(bits, `{if v > 0 then "+" else ""}{v} {STAT_NAME[k]}`)
			end
		end
	end
	return bits
end

-- Cheapest first, coin parts before gem parts, so each card down the list is a step up.
local function byPrice(a: any, b: any): boolean
	local ga, gb = math.sign(a.bucks), math.sign(b.bucks)
	if ga ~= gb then
		return ga < gb
	end
	if a.bucks ~= b.bucks then
		return a.bucks < b.bucks
	end
	return a.coins < b.coins
end

-- `parent` is the detail card's space under the tabs. `trying`: the part being tried on, or nil.
-- `skinTry`: the mod skin being tried on a slot's part (see SkinShop.Trying).
function ModShop.draw(parent: Instance, ctx: any, car: any, trying: string?, setTrying: (string?) -> (), skinTry: { slot: string, skin: SkinShop.Trying }?, setSkinTry: ({ slot: string, skin: SkinShop.Trying }?) -> ())
	local s = store.useGame.getState()
	local gate = store.gateLevel(s)
	local def = data.carDef(car.model)
	local slots = data.modSlotsFor(def.body)
	local here = false
	for _, x in slots do
		if x.id == slot then
			here = true
		end
	end
	if not here then
		slot = if #slots > 0 then slots[1].id else "spoiler"
	end
	local fit = data.fittedMods(car.mods, def.body)
	local owned: { [string]: boolean } = {}
	for _, id in data.ownedMods(car) do
		owned[id] = true
	end
	local basePi = data.performance(def, car.upgrades, car.mods)
	local info = data.slotInfo(slot, def.body)

	local body = Ui.scroller({ Name = "ModShop", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = parent })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })

	-- The slots: big drawn icons (tank slots use their wheel, pad and hood ones), the picked
	-- slot's name as the heading under them.
	local tabs = Ui.new("Frame", { Name = "Slots", LayoutOrder = 1, Size = UDim2.new(1, -8, 0, 48), BackgroundTransparency = 1, ZIndex = 3, Parent = body }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, x in slots do
		local on = x.id == slot
		local t = Ui.new("TextButton", { Name = x.id, Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.fromOffset(30, 48), BackgroundColor3 = if on then Color3.fromHex("#fff3d6") else Ui.WHITE, ZIndex = 3, Parent = tabs }, {
			Ui.corner(11),
			Ui.stroke(if on then 3 else 2, if on then Color3.fromHex("#ff9f1a") else Kit.CARD_EDGE),
		})
		t:SetAttribute("MaxGrow", 0)
		Kit.icon(if x.id == "spoiler" then "mods" else x.id, t, 32, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		if fit[x.id] then
			Kit.icon("check", t, 16, { Name = "Dot", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 3, 0, -3), ZIndex = 4 })
		end
		t.Activated:Connect(function()
			slot = x.id
			setTrying(nil)
		end)
	end
	Kit.header(body, 2, info.name)

	local list = {}
	-- (A Sparkplug Customs build with a ducktail, light bar or wing on its back has its spoiler
	-- already: shared/Workshop. Its Clean back takes one.)
	local backed = false
	if def.custom and slot == "spoiler" then
		local cc = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CustomCars")) :: any).build(car.model)
		backed = cc ~= nil and cc.back ~= "clean"
	end
	for _, m in data.MODS do
		if m.slot == slot and data.modFits(m, def.body) and not backed then
			table.insert(list, m)
		end
	end
	if backed then
		Ui.text({ Name = "Backed", Text = "This build's back is its spoiler. Fit the Clean back at Sparkplug Customs to add one here.", Body = true, Weight = "heavy", TextSize = 17, TextWrapped = true, TextColor3 = LINE, LayoutOrder = 10, Size = UDim2.new(1, -8, 0, 64), ZIndex = 3, Parent = body })
	end
	table.sort(list, byPrice)
	for i, m in list do
		local fitted = fit[slot] == m.id
		local have = owned[m.id] == true
		local locked = not have and gate < m.unlockLevel
		local pi = data.performance(def, car.upgrades, ModShop.withMod(car.mods, m.id))
		local gain = pi - basePi
		local deal = store.modPrice(s, m.id)
		local isTrying = trying == m.id
		local card = Ui.new("TextButton", {
			Name = m.id,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = 10 + i,
			Size = UDim2.new(1, -8, 0, 78),
			BackgroundColor3 = if fitted then Color3.fromHex("#f1f8e9") elseif isTrying then Color3.fromHex("#e3f2fd") elseif locked then Color3.fromHex("#eef2f6") else Ui.WHITE,
			ZIndex = 3,
			Parent = body,
		}, {
			Ui.corner(14),
			Ui.stroke(if fitted or isTrying then 2.5 else 2, if fitted then Color3.fromHex("#66bb6a") elseif isTrying then Color3.fromHex("#42a5f5") else Kit.CARD_EDGE),
		})
		local fade = if locked then 0.35 else 0
		Ui.text({ Text = data.modName(m, def.body), TextSize = 19, TextColor3 = LINE, TextTransparency = fade, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -150, 0, 26), ZIndex = 3, Parent = card })
		-- What it does, then how much PI it adds: chips, not a grey line.
		local chips = Ui.new("Frame", { Name = "Chips", Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -150, 0, 28), BackgroundTransparency = 1, ZIndex = 3, Parent = card }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
		})
		for k, bit in statBits(m) do
			Kit.chip(chips, { { text = bit } }, if locked then "#e3e9f0" else "#e3f5e1", if locked then "#5f6f86" else "#1b5e20", { LayoutOrder = k }, 14)
		end
		if not fitted and gain > 0 then
			Kit.chip(chips, { { text = `PI +{gain}` } }, if locked then "#e3e9f0" else "#dceaff", if locked then "#5f6f86" else "#123d8a", { LayoutOrder = 9 }, 14)
		end
		card.Activated:Connect(function()
			setTrying(if isTrying or fitted then nil else m.id)
		end)

		local go = { Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(130, 48), Parent = card }
		local function fitIt()
			local ok, done = Remote.act("modCar", car.uid, m.id)
			if ok and done then
				setTrying(nil)
			end
		end
		local button: TextButton
		if fitted then
			-- On the car: a tap takes it off.
			local _shadow, b = Kit.button(go, "white", { { kind = "check", text = "ON" } }, function()
				Remote.act("modCar", car.uid, m.id, true)
				setTrying(nil)
			end, 18)
			button = b
		elseif have then
			local _shadow, b = Kit.button(go, "green", { { text = "EQUIP" } }, fitIt, 18)
			button = b
		elseif locked then
			local _shadow, b = Kit.locked(go, m.unlockLevel, function()
				Remote.act("modCar", car.uid, m.id)
			end)
			button = b
		elseif m.bucks > 0 then
			local _shadow, b = Kit.price(go, { bucks = deal.bucks }, fitIt)
			button = b
		else
			local _shadow, b = Kit.price(go, { coins = deal.coins, parts = if m.parts > 0 then deal.parts else 0 }, fitIt)
			button = b
		end
		button.Name = "Go"
		button.ZIndex = 3
		if deal.deal and not fitted and not have then
			local tag = Ui.new("Frame", { Name = "Deal", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -86, 0, -2), Size = UDim2.fromOffset(52, 22), BackgroundColor3 = Color3.fromHex("#e53935"), ZIndex = 5, Parent = card }, { Ui.corner(7), Ui.stroke(2, Ui.WHITE) })
			Ui.text({ Text = "DEAL", TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = tag })
		end
	end
	-- The fitted part's mod skin, in the slots that take one.
	if table.find(data.SKINNED_SLOTS, slot) then
		if fit[slot] then
			SkinShop.mod(body, 900, car, slot, if skinTry and skinTry.slot == slot then skinTry.skin else nil, function(skin: SkinShop.Trying)
				setSkinTry(if skin == nil then nil else { slot = slot, skin = skin })
			end)
		else
			Kit.line(body, { { kind = "paint", text = "Fit one to give it a skin" } }, 16, { color = LINE, align = "left" }, { LayoutOrder = 900, Size = UDim2.new(1, -8, 0, 30) })
		end
	end
	-- A tank's tracks take a track skin, under its Tracks (rims) slot.
	if slot == "rims" and def.body == "tank" then
		SkinShop.tracks(body, 901, car, if skinTry and skinTry.slot == "tracks" then skinTry.skin else nil, function(skin: SkinShop.Trying)
			setSkinTry(if skin == nil then nil else { slot = "tracks", skin = skin })
		end)
	end
	Ui.new("Frame", { LayoutOrder = 999, Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, Parent = body })
end

return ModShop
