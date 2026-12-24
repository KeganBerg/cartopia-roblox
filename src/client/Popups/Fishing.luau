--!strict
-- Fishing's cards (client/Fishing fishes; Kegan's approved prizes, 2026-12-24):
--   • Old Pete's free rod: the Starter Rod itself, turning;
--   • a catch: the fish itself, big, its name, its rarity in the banner's colour, its weight (and
--     NEW for a first catch, BIGGEST for a new record), and every exact thing paid as a tile
--     (coins, XP at the player's level as the server paid it, gems);
--   • then one card for each milestone reached: the title as it shows over your head, with its
--     coins and gems.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Rules = require(Shared:WaitForChild("Fishing")) :: any
local FishModels = require(Shared:WaitForChild("FishModels")) :: any
local Kit = require(script.Parent.Kit)
local Picking = require(script.Parent.Parent.Picking)
local Jackpot = require(script.Parent.Jackpot) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local Fishing = require(script.Parent.Parent.Fishing) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local RewardPic = require(script.Parent.Parent.RewardPic) :: any

local Prize = {}

local INK = Ui.LINE

-- Each rarity's banner on the card: its own colours (top, bottom, side), as the reel bar's fish.
function Prize.banner(rarity: string): { string }
	if rarity == "legendary" then
		return Jackpot.BANNER.gold
	elseif rarity == "junk" or rarity == "common" then
		return Jackpot.BANNER.silver
	end
	local r = Rules.rarity(rarity)
	local c = Color3.fromHex(r.color)
	local top = c:Lerp(Color3.new(1, 1, 1), 0.35)
	return { "#" .. top:ToHex(), r.color, r.dark }
end

local function level(): number
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	return if ok and s and s.level then tonumber(s.level) or 1 else 1
end

-- A model turning slowly in a ViewportFrame filling `box` (w x h), framed so its `size` x `tall`
-- studs (seen side-on) fill most of the box.
local function stage(box: Frame, model: Model, size: number, tall: number, w: number, h: number): RBXScriptConnection?
	local vp = Ui.new("ViewportFrame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromHex("#c8d4e0"), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.4, -1, -0.6), ZIndex = 5, Parent = box })
	local world = Instance.new("WorldModel")
	world.Parent = vp
	model.Parent = world
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	-- Far enough back that `size` fills ~85% of the box's width (or its height, if narrower).
	local aspect = w / math.max(1, h)
	local half = math.tan(math.rad(15))
	local dist = math.max(size / 0.92 / 2 / (half * aspect), tall / 0.9 / 2 / half)
	cam.CFrame = CFrame.lookAt(Vector3.new(0, size * 0.08, dist), Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam
	local pivot = model:GetPivot()
	if not Motion.live() then
		model:PivotTo(CFrame.Angles(0, math.rad(-12), 0) * pivot)
		return nil
	end
	local t0 = os.clock()
	return RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		model:PivotTo(CFrame.Angles(math.sin(t * 1.3) * 0.06, math.sin(t * 0.7) * 0.45, 0) * pivot)
	end)
end

-- The fish itself on the card's stage, head to the left.
local function fishHero(fishId: string): any
	local f = Rules.fish(fishId)
	return {
		name = if f then f.name else fishId,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local len = if f then f.look.len or 3 else 3
			local m = FishModels.fish(fishId, CFrame.Angles(0, math.pi / 2, 0), workspace, 4 / len)
			-- (Its tail fin, a bill or a lure reach past its body; junk like the boot stands taller.)
			local junk = f ~= nil and f.rarity == "junk"
			return stage(box, m, 4.6, if junk then 3.4 else 2.2, w, h)
		end,
	}
end

local function rodHero(id: string?): any
	local rodId = id or "starter"
	return {
		name = Rules.rod(rodId).name,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			-- Laid across the stage, tip up to the right.
			local m = FishModels.rod(rodId, CFrame.new(0, -3.6, 0), workspace)
			local holder = Instance.new("Model")
			m.Parent = holder
			holder.WorldPivot = CFrame.new()
			holder:PivotTo(CFrame.Angles(0, 0, -math.rad(68)))
			return stage(box, holder, 8.2, 3.6, w, h)
		end,
	}
end

-- The XP tile's own picture (as the police chase's, the taxi's and the barn finds' cards).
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

-- A catch's tiles: its weight first, then exactly what was paid.
function Prize.tiles(result: any, lvl: number): { any }
	local out = {}
	local tag = if result.first then "NEW!" elseif result.best then "BIGGEST!" else nil
	table.insert(out, {
		pic = "weight",
		label = Rules.kgText(result.kg),
		colors = { "#7fd6ff", "#2f8bd6", "#1d5a96" },
		weight = 1.3,
		draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
			-- A weight: an iron block with KG on it.
			local w = Ui.new("Frame", { Name = "Weight", AnchorPoint = Vector2.new(0.5, 0.5), Position = at + UDim2.fromOffset(0, 4), Size = UDim2.fromOffset(math.floor(size * 0.82), math.floor(size * 0.62)), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = face }, { Ui.corner(10), Ui.gradient("#5d6b78", "#2e3740"), Ui.stroke(2.5, INK) })
			Ui.new("Frame", { Name = "Handle", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(math.floor(size * 0.34), math.floor(size * 0.2)), BackgroundTransparency = 1, ZIndex = 5, Parent = w }, { Ui.corner(8), Ui.stroke(4, Color3.fromHex("#2e3740")) })
			Ui.text({ Text = "KG", TextSize = math.floor(size * 0.3), Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = w })
			if tag then
				local pill = Ui.new("Frame", { Name = "Tag", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(Ui.textWidth(tag, 14) + 18, 22), BackgroundColor3 = Color3.fromHex("#ff3d57"), ZIndex = 6, Parent = face }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
				Ui.text({ Text = tag, TextSize = 14, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = pill })
			end
			return nil
		end,
	})
	-- A spot that pays more (Snapper Bay x1.25, Frostfall Pool x1.5) says so on the coins, so the
	-- extra is plain: the coins already include it.
	local spot = result.spot and Rules.spot(result.spot)
	local boost = if spot and (spot.bonus or 1) > 1 then "x" .. tostring(spot.bonus) else nil
	table.insert(out, {
		pic = "coin",
		value = result.coins,
		weight = 1.2,
		draw = if boost
			then function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
				RewardPic.draw("coin", "🎁", face, size, at, 5)
				local pill = Ui.new("Frame", { Name = "Boost", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(Ui.textWidth(boost, 14) + 18, 22), BackgroundColor3 = Color3.fromHex("#2fb5ff"), ZIndex = 6, Parent = face }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
				Ui.text({ Text = boost, TextSize = 14, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = pill })
				return nil
			end
			else nil,
	})
	if (result.xp or 0) > 0 then
		table.insert(out, xpTile(data.xpGain(lvl, result.xp)))
	end
	if (result.gems or 0) > 0 then
		table.insert(out, { pic = "bucks", value = result.gems })
	end
	return out
end

function Prize.rod(ctx: any, done: () -> ())
	return Jackpot.show(ctx, {
		head = "Free rod!",
		banner = Jackpot.BANNER.blue,
		hero = rodHero(),
		button = "Go fishing!",
		sound = Sfx.win,
	}, function()
		ctx.toast("🎣 Stand on a glowing ring and press Fish!")
		done()
	end)
end

-- A rod bought from Old Pete: the rod itself, in hand now.
function Prize.bought(ctx: any, rodId: string, done: () -> ())
	return Jackpot.show(ctx, {
		head = "New rod!",
		banner = Jackpot.BANNER.gold,
		hero = rodHero(rodId),
		button = "Go fishing!",
		sound = Sfx.win,
	}, done)
end

-- Old Pete's rods (shared/Fishing.RODS): each one drawn, its luck, and one button: its price in
-- coins to buy it, USE for one you own, IN HAND for the one you're holding.
local shopOpen: TextButton? = nil
function Prize.shop(ctx: any)
	if shopOpen and shopOpen.Parent then
		return
	end
	local overlay: TextButton
	local function close()
		if overlay then
			overlay:Destroy()
		end
		shopOpen = nil
	end
	local TW, TH, GAP = 156, 250, 14
	local W = #Rules.RODS * TW + (#Rules.RODS - 1) * GAP + 48
	local body: Frame
	overlay, _, body = Ui.panel(ctx.gui, "Rods", { width = W, keepWidth = true, height = TH + 112, onClose = close })
	shopOpen = overlay
	local row = Ui.new("Frame", { Name = "Rods", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W - 48, TH), Parent = body })
	-- The four tiles grow or shrink together to fill the sheet's body (on a phone the sheet is
	-- wider than they are: Studio play-test 2026-12-24 found them small in a big empty sheet).
	-- Both sizes in screen pixels: the row's at scale 1 is its size now over the scale it has.
	local fit = Instance.new("UIScale")
	fit.Name = "ShopFit"
	fit.Parent = row
	local function scale()
		local s = body.AbsoluteSize
		local r = row.AbsoluteSize
		if s.X > 0 and s.Y > 0 and r.X > 0 and r.Y > 0 and fit.Scale > 0 then
			local baseX, baseY = r.X / fit.Scale, r.Y / fit.Scale
			fit.Scale = math.clamp(math.min((s.X - 24) / baseX, (s.Y - 20) / baseY), 0.5, 1.5)
		end
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(scale)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(scale)
	task.defer(scale)
	local busy = false
	local function draw()
		for _, c in row:GetChildren() do
			if not c:IsA("UIScale") then
				c:Destroy()
			end
		end
		local rec = Fishing.record()
		for i, rod in Rules.RODS do
			local owned = rod.id == "starter" or rec.rods[rod.id] == true
			local inHand = rec.rod == rod.id
			local shadow, face = Ui.shadowed({ Name = rod.id, Position = UDim2.fromOffset((i - 1) * (TW + GAP), 0), Size = UDim2.fromOffset(TW, TH), Parent = row }, { radius = 16, stroke = 3, drop = 4, colors = "navy" })
			local _ = shadow
			-- The rod, across the tile, tip up to the right.
			local box = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 118), Parent = face })
			local m = FishModels.rod(rod.id, CFrame.new(0, -3.6, 0), workspace)
			local holder = Instance.new("Model")
			m.Parent = holder
			holder.WorldPivot = CFrame.new()
			holder:PivotTo(CFrame.Angles(0, 0, -math.rad(58)))
			stage(box, holder, 6.2, 5.2, TW - 12, 118)
			Ui.text({ Name = "Name", Text = rod.name, TextSize = 21, Stroke = 2.5, StrokeColor = INK, Position = UDim2.fromOffset(4, 126), Size = UDim2.new(1, -8, 0, 26), ZIndex = 6, Parent = face })
			Ui.text({ Name = "Luck", Text = `🍀 x{rod.luck}`, TextSize = 22, Stroke = 2.5, StrokeColor = INK, TextColor3 = Color3.fromHex("#8ef05c"), Position = UDim2.fromOffset(4, 154), Size = UDim2.new(1, -8, 0, 28), ZIndex = 6, Parent = face })
			local label, kind = `💰 {Ui.commas(rod.price)}`, "green"
			if inHand then
				label, kind = "IN HAND", "grey"
			elseif owned then
				label, kind = "USE", "garage"
			end
			Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(TW - 20, 46), ZIndex = 6, Parent = face }, label, kind, function()
				if busy or inHand then
					return
				end
				busy = true
				task.spawn(function()
					local res = Fishing.ask(if owned then "equip" else "buy", rod.id)
					busy = false
					if res.ok and not owned then
						close()
						-- (A "need more coins" panel left from a try before goes too.)
						pcall(ctx.close)
						Kit.push(ctx, `fishBought{rod.id}`, 6, function(done)
							Prize.bought(ctx, rod.id, done)
						end)
					elseif res.ok then
						pcall(Sfx.equip)
						draw()
					elseif res.why == "far" then
						ctx.toast("🎣 Talk to Old Pete at the lake to buy rods")
					elseif res.why == "coins" then
						-- The game's own "need more coins" panel opens instead.
						close()
					else
						ctx.toast("🎣 Old Pete is busy, try again")
					end
				end)
			end, 20)
		end
	end
	draw()
end

function Prize.catch(ctx: any, result: any, done: () -> ())
	local r = Rules.rarity(result.rarity)
	local junk = result.rarity == "junk"
	return Jackpot.show(ctx, {
		head = if junk then "Just junk!" else `{r.name} catch!`,
		banner = Prize.banner(result.rarity),
		hero = fishHero(result.fish),
		tiles = Prize.tiles(result, level()),
		button = "Keep fishing!",
		sound = if junk or result.rarity == "common" then Sfx.reward else Sfx.win,
	}, done)
end

function Prize.milestone(ctx: any, ms: any, done: () -> ())
	-- The gems are the card's hero (a heap with its count), the title and coins its tiles.
	local tiles: { any } = { { pic = "title", words = ms.title, weight = 1.8 } }
	if (ms.coins or 0) > 0 then
		table.insert(tiles, { pic = "coin", value = ms.coins })
	end
	local spot = string.match(ms.key or "", "^spot:(%w+)$")
	local s = spot and Rules.spot(spot)
	-- MASTER ANGLER: the aura is the hero (its orb turning, its name and luck under it).
	local hero: any = nil
	if ms.aura then
		local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
		local t = RollOdds.tierOf(ms.aura, "auras")
		hero = {
			name = `{RollOdds.AURA_NAMES[ms.aura] or ms.aura} Aura{if t and t.luck then ` (x{t.luck} luck)` else ""}`,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local SecretPrize = require(script.Parent.SecretPrize) :: any
				local _, conn = SecretPrize.orb(box, ms.aura, math.min(w, h) - 30, UDim2.fromScale(0.5, 0.5))
				return conn
			end,
		}
	end
	-- With the Reel Rover in the game, the truck is the hero and the aura a tile beside the title.
	local car = if ms.car and data.carDef(ms.car) then ms.car else nil
	if car and ms.aura then
		local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
		local t = RollOdds.tierOf(ms.aura, "auras")
		table.insert(tiles, { pic = `aura:{ms.aura}`, emoji = "🌊", label = `{RollOdds.AURA_NAMES[ms.aura] or ms.aura}{if t and t.luck then ` x{t.luck}` else ""}`, weight = 1.3 })
		hero = nil
	end
	return Jackpot.show(ctx, {
		head = if s then `Every {s.name} fish!` elseif ms.key == "master" then "All 24 fish!" else "100 fish caught!",
		banner = Jackpot.BANNER.gold,
		hero = hero,
		cars = if car then { car } else nil,
		gems = if hero == nil and car == nil and (ms.gems or 0) > 0 then ms.gems else nil,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function Prize.start(ctx: any)
	-- (Over the fishing panel, never over another menu or the plot picker.)
	local function when(): boolean
		return not Picking.active() and not Kit.menuOpen(ctx)
	end
	Fishing.start(ctx, {
		rod = function()
			Kit.push(ctx, "fishRod", 6, function(done)
				Prize.rod(ctx, done)
			end, when)
		end,
		shop = function()
			Prize.shop(ctx)
		end,
		caught = function(result: any)
			Kit.push(ctx, `fishCatch{result.total}`, 6, function(done)
				Prize.catch(ctx, result, done)
			end, when)
			for k, ms in result.milestones or {} do
				Kit.push(ctx, `fishMilestone{ms.key}{k}`, 6, function(done)
					Prize.milestone(ctx, ms, done)
				end, when)
			end
		end,
	})
end

return Prize
