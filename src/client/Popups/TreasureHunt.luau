--!strict
-- The Daily Treasure Hunt's prize cards (client/TreasureHunt digs; Kegan's approved prizes,
-- 2026-12-23). Once the chest has risen and opened: the Jackpot card (Popups/Jackpot) with that
-- chest itself, open, big in the middle, and every exact thing in it as a tile (coins counted at
-- the player's level as the server paid them, gems, Lucky Rolls, the crate, the potion). A 7-day
-- hunt streak says so in the heading. Then one card for each milestone reached: the title as it
-- shows over your head, the Gold Dust aura's own orb (button wears it), the Gold Rush car.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local store = require(Game.store) :: any
local Hunt = require(Shared:WaitForChild("TreasureHunt")) :: any
local Advent = require(Shared:WaitForChild("Advent")) :: any
local Kit = require(script.Parent.Kit)
local Picking = require(script.Parent.Parent.Picking)
local Jackpot = require(script.Parent.Jackpot) :: any
local SecretPrize = require(script.Parent.SecretPrize) :: any
local Remote = require(script.Parent.Parent.Remote)
local TreasureHunt = require(script.Parent.Parent.TreasureHunt) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Prize = {}

-- Each chest's banner colours on the card.
Prize.BANNER = { wooden = Jackpot.BANNER.bronze, silver = Jackpot.BANNER.silver, gold = Jackpot.BANNER.gold, diamond = Jackpot.BANNER.blue }

-- A chest's gift as the card's tiles, the exact things in it (shared/Advent.items' order:
-- crate, potion, gems, rolls, coins).
function Prize.tiles(gift: any, level: number): { any }
	local out = {}
	for _, it in Advent.items(gift, level) do
		if it.kind == "coin" or it.kind == "bigcoin" then
			table.insert(out, { pic = it.kind, value = Advent.coinsFor(gift.coins, level), weight = 1.2 })
		elseif it.kind == "bucks" then
			table.insert(out, { pic = "bucks", value = gift.bucks })
		elseif it.kind == "rolls" then
			table.insert(out, { pic = "rolls", emoji = "🎲", value = gift.rolls, colors = { "#7ef0c4", "#1fae7a", "#0f6e4c" } })
		else
			table.insert(out, { pic = it.kind, emoji = it.icon, label = "x1" })
		end
	end
	return out
end

local function level(): number
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	return if ok and s and s.level then s.level else 1
end

-- The chest's card.
function Prize.show(ctx: any, result: any, done: () -> ())
	local tier = Hunt.tier(result.tier) or Hunt.TIERS[1]
	local head = if result.streak then `{result.run} day streak!` else "Treasure found!"
	return Jackpot.show(ctx, {
		head = head,
		banner = Prize.BANNER[tier.id],
		hero = {
			name = tier.name,
			draw = function(box: Frame, _w: number, _h: number): RBXScriptConnection?
				local view = TreasureHunt.chestView(box, tier.id, 5, 1, true)
				view.ZIndex = 5
				return nil
			end,
		},
		tiles = Prize.tiles(tier.gift, level()),
		button = "Collect!",
		sound = Sfx.win,
	}, done)
end

-- A milestone's card (shared/TreasureHunt.MILESTONES[i]).
function Prize.milestone(ctx: any, i: number, done: () -> ())
	local m = Hunt.MILESTONES[i]
	if not m then
		done()
		return
	end
	local head = `{m.at} chests found!`
	if m.car then
		return Jackpot.show(ctx, {
			head = head,
			banner = Jackpot.BANNER.gold,
			cars = { m.car },
			tiles = if m.title then { { pic = "title", words = m.title, weight = 1.8 } } else nil,
			button = "Awesome!",
			sound = Sfx.win,
		}, done)
	elseif m.aura then
		return Jackpot.show(ctx, {
			head = head,
			banner = Jackpot.BANNER.gold,
			hero = {
				name = `{Hunt.AURA_NAME} Aura`,
				draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
					local o, conn = SecretPrize.orb(box, m.aura, math.min(w, h) - 40, UDim2.fromScale(0.5, 0.5))
					o.ZIndex = 5
					return conn
				end,
			},
			button = "Wear it!",
			sound = Sfx.win,
		}, function()
			task.spawn(function()
				pcall(Remote.social, "wear", m.aura, true)
			end)
			done()
		end)
	end
	return Jackpot.show(ctx, {
		head = head,
		banner = Jackpot.BANNER.gold,
		tiles = { { pic = "title", words = m.title, weight = 1.8 } },
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function Prize.start(ctx: any)
	local function when(): boolean
		return not Picking.active() and not Kit.menuOpen(ctx)
	end
	TreasureHunt.start(ctx, function(result: any)
		Kit.push(ctx, "huntPrize", 6, function(done)
			Prize.show(ctx, result, done)
		end, when)
		for k, i in result.milestones or {} do
			Kit.push(ctx, `huntMilestone{k}`, 6, function(done)
				Prize.milestone(ctx, i, done)
			end, when)
		end
	end)
end

return Prize
