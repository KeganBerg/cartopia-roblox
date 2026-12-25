--!strict
-- Run your own business (client/Business): starts the carts, hoops, queues and the shift panel
-- once the HUD is up, and opens the BUSINESSES menu (client/Panels/Business) from a FOR LEASE hoop.
-- Also the milestone cards (shared/Business.MILESTONES): when the view's ms gains a bit, a Jackpot
-- card shows exactly what it gave (the title as a tile, the coins and gems, the Midas orb, the limo).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")

local Business = require(script.Parent.Parent.Business) :: any
local Rules = require(Shared:WaitForChild("Business")) :: any
local data = require(Game:WaitForChild("data")) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local Picking = require(script.Parent.Parent.Picking) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Kit = require(script.Parent.Kit) :: any
local Jackpot = require(script.Parent.Jackpot) :: any

local Popup = {}

-- A car really in the game data (data.carDef stands in a "Coming Soon" car for any other id).
local function realCar(id: string?): any
	if not id then
		return nil
	end
	for _, c in data.CARS do
		if c.id == id then
			return c
		end
	end
	return nil
end
Popup.realCar = realCar

local HEAD = { first = "First customer!", taken250 = "250K taken!", fivestar = "Five stars!", taken1m = "1M taken!", tycoon = "You own them all!", magnate = "2.5M taken!" }

local function auraHero(id: string): any
	local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
	local t = RollOdds.tierOf(id, "auras")
	return {
		name = `{RollOdds.AURA_NAMES[id] or id} Aura{if t and t.luck then ` (x{t.luck} luck)` else ""}`,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			local _, conn = SecretPrize.orb(box, id, math.min(w, h) - 30, UDim2.fromScale(0.5, 0.5))
			return conn
		end,
	}
end

-- A milestone's card: exactly what it gives.
function Popup.milestoneCard(ctx: any, key: string, done: () -> ()): Instance?
	local m: any = nil
	for _, x in Rules.MILESTONES do
		if x.key == key then
			m = x
		end
	end
	if not m then
		done()
		return nil
	end
	local car = if realCar(m.car) then m.car else nil
	local hero = if m.aura then auraHero(m.aura) else nil
	-- The hero: the limo, the aura's orb, else the gems; the first customer's bell when there's none.
	local gemHero = car == nil and hero == nil and (m.gems or 0) > 0
	if car == nil and hero == nil and not gemHero then
		hero = {
			name = "New title!",
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local Ui = require(script.Parent.Parent.Ui) :: any
				Ui.emojiIcon({ Name = "Pic", Text = m.icon, TextSize = math.floor(math.min(w, h) * 0.7), Size = UDim2.fromScale(1, 1), ZIndex = box.ZIndex + 1, Parent = box })
				return nil
			end,
		}
	end
	local tiles: { any } = {}
	if m.title then
		table.insert(tiles, { pic = "title", words = m.title, weight = 1.8 })
	end
	if (m.coins or 0) > 0 then
		table.insert(tiles, { pic = "coin", value = m.coins, weight = 1.2 })
	end
	if (m.gems or 0) > 0 and not gemHero then
		table.insert(tiles, { pic = "bucks", value = m.gems })
	end
	return Jackpot.show(ctx, {
		head = HEAD[m.key] or "Milestone!",
		banner = Jackpot.BANNER.gold,
		hero = hero,
		cars = if car then { car } else nil,
		gems = if gemHero then m.gems else nil,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

local seq = 0
function Popup.milestone(ctx: any, key: string)
	seq += 1
	Kit.push(ctx, `biz:ms:{key}:{seq}`, 4, function(done)
		Juice.celebrate(2)
		Popup.milestoneCard(ctx, key, done)
	end, function()
		return not Picking.active() and not Kit.menuOpen(ctx)
	end)
end

-- The milestones given, from the view (nil until the first view arrives).
local function msNow(): number?
	local raw = Players.LocalPlayer:GetAttribute("Biz")
	if type(raw) ~= "string" then
		return nil
	end
	local ok, v = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if ok and type(v) == "table" and type(v.ms) == "number" then
		return v.ms
	end
	return nil
end

function Popup.start(ctx: any)
	Business.start(ctx, {
		menu = function(kind: string?)
			ctx.open("business", { kind = kind })
		end,
	})
	-- A card for each milestone given since the last view (the first view only sets the mark).
	local seen: number? = msNow()
	Players.LocalPlayer:GetAttributeChangedSignal("Biz"):Connect(function()
		local ms = msNow()
		if ms == nil then
			return
		end
		if seen ~= nil then
			for _, m in Rules.MILESTONES do
				if bit32.band(ms, m.bit) ~= 0 and bit32.band(seen, m.bit) == 0 then
					Popup.milestone(ctx, m.key)
				end
			end
		end
		seen = bit32.bor(seen or 0, ms)
	end)
end

return Popup
