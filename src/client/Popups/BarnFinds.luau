--!strict
-- Barn finds' cards (client/BarnFinds finds and tows; Kegan's approved prizes, 2026-12-24):
--   • the tarp pulled: the rusty car itself, big, its name, its rarity in the banner's colour,
--     "Tow it home!";
--   • towed home: the car again (now in Rusty's lot) and every exact thing paid as a tile (coins,
--     XP at the player's level as the server paid it, gems; all six in a week adds the Lucky Potion
--     and its gems);
--   • then one card for each milestone reached: the title as it shows over your head, the Rust
--     Dust aura's own orb (button wears it), the Hayloft Special.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Barn = require(Shared:WaitForChild("BarnFinds")) :: any
local Kit = require(script.Parent.Kit)
local Picking = require(script.Parent.Parent.Picking)
local Jackpot = require(script.Parent.Jackpot) :: any
local SecretPrize = require(script.Parent.SecretPrize) :: any
local Remote = require(script.Parent.Parent.Remote)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local BarnFinds = require(script.Parent.Parent.BarnFinds) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Prize = {}

local INK = Ui.LINE

-- Each rarity's banner on the card.
Prize.BANNER = { common = Jackpot.BANNER.silver, scarce = Jackpot.BANNER.blue, rare = Jackpot.BANNER.gold }

-- The car's paint pulled most of the way to rust, as it stands in the barn and in Rusty's lot.
function Prize.rust(model: string): Color3
	local def = data.carDef(model)
	local c = Color3.fromHex(((def and def.colors) or { "#9e9e9e" })[1])
	return c:Lerp(Color3.fromHex("#8a5a3c"), 0.72)
end

local function level(): number
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	return if ok and s and s.level then tonumber(s.level) or 1 else 1
end

-- The rusty car turning on the card's stage, its name under it.
local function hero(model: string): any
	local def = data.carDef(model)
	return {
		name = if def then def.name else model,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local ok, vp = pcall(function()
				return Thumb.car(model, UDim2.fromScale(1, 1), { color = "#" .. Prize.rust(model):ToHex(), finish = "matte" }, nil, nil, nil, nil, nil, nil, function(m: Model)
					local v = m:FindFirstAncestorOfClass("ViewportFrame")
					if v then
						Thumb.pose(v, m, { yaw = 30, pitch = 14, aspect = w / h, fill = 0.96, middle = true })
					end
				end)
			end)
			if ok and vp then
				vp.ZIndex = 5
				vp.Parent = box
			end
			return nil
		end,
	}
end

-- The XP tile's own picture (as the police chase's and the taxi's cards).
local function xpTile(value: number): any
	return {
		pic = "xp",
		value = value,
		colors = { "#b48bff", "#7a4cf0", "#4b2aa0" },
		draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
			Ui.text({ Text = "XP", TextSize = math.floor(size * 0.7), Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), ZIndex = 5, Parent = face })
			return nil
		end,
	}
end

-- The pay as the card's tiles, the exact things paid (XP at the player's level, as the server paid).
function Prize.tiles(pay: any, full: boolean, lvl: number): { any }
	local out = {}
	table.insert(out, { pic = "coin", value = pay.coins, weight = 1.2 })
	if (pay.xp or 0) > 0 then
		table.insert(out, xpTile(data.xpGain(lvl, pay.xp)))
	end
	local gems = (pay.gems or 0) + (if full then Barn.FULL_WEEK.gems else 0)
	if gems > 0 then
		table.insert(out, { pic = "bucks", value = gems })
	end
	if full then
		table.insert(out, { pic = `potion:{Barn.FULL_WEEK.potion}`, emoji = "🧪", label = "x1" })
	end
	return out
end

-- The tarp's off: which car it is.
function Prize.found(ctx: any, result: any, done: () -> ())
	local rarity = Barn.RARITY_NAME[result.rarity] or "Common"
	return Jackpot.show(ctx, {
		head = `{rarity} barn find!`,
		banner = Prize.BANNER[result.rarity] or Jackpot.BANNER.blue,
		hero = hero(result.model),
		button = "Tow it home!",
		sound = function()
			Sfx.rescue.fanfare(result.rarity == "rare")
		end,
	}, done)
end

-- Towed home: the car's in Rusty's lot, and the pay.
function Prize.home(ctx: any, result: any, done: () -> ())
	local pay = result.pay or Barn.PAY[result.rarity] or Barn.PAY.common
	return Jackpot.show(ctx, {
		head = if result.full then "All 6 found this week!" else "Towed home!",
		banner = if result.full then Jackpot.BANNER.gold else Prize.BANNER[result.rarity] or Jackpot.BANNER.blue,
		hero = hero(result.model),
		tiles = Prize.tiles(pay, result.full == true, level()),
		button = "Collect!",
		sound = Sfx.win,
	}, done)
end

-- A milestone's card (shared/BarnFinds.MILESTONES[i]).
function Prize.milestone(ctx: any, i: number, done: () -> ())
	local m = Barn.MILESTONES[i]
	if not m then
		done()
		return
	end
	local head = `{m.at} barn finds!`
	if m.car then
		return Jackpot.show(ctx, {
			head = head,
			banner = Jackpot.BANNER.gold,
			cars = if data.carDef(m.car) then { m.car } else nil,
			tiles = if m.title then { { pic = "title", words = m.title, weight = 1.8 } } else nil,
			button = "Awesome!",
			sound = Sfx.win,
		}, done)
	elseif m.aura then
		return Jackpot.show(ctx, {
			head = head,
			banner = Jackpot.BANNER.gold,
			hero = {
				name = `{Barn.AURA_NAME} Aura`,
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
	BarnFinds.start(ctx, {
		found = function(result: any)
			Kit.push(ctx, "barnFound", 6, function(done)
				Prize.found(ctx, result, done)
			end, when)
		end,
		home = function(result: any)
			Kit.push(ctx, "barnHome", 6, function(done)
				Prize.home(ctx, result, done)
			end, when)
			for k, i in result.milestones or {} do
				Kit.push(ctx, `barnMilestone{k}`, 6, function(done)
					Prize.milestone(ctx, i, done)
				end, when)
			end
		end,
	})
end

return Prize
