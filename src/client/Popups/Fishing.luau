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

local function rodHero(): any
	return {
		name = Rules.rod("starter").name,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			-- Laid across the stage, tip up to the right.
			local m = FishModels.rod("starter", CFrame.new(0, -3.6, 0), workspace)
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
	table.insert(out, { pic = "coin", value = result.coins, weight = 1.2 })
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
	return Jackpot.show(ctx, {
		head = if s then `Every {s.name} fish!` else "100 fish caught!",
		banner = Jackpot.BANNER.gold,
		gems = if (ms.gems or 0) > 0 then ms.gems else nil,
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
