--!strict
-- Rewards flying to the counters (ui/Fly.tsx), a light version: when jobs are collected, coins
-- (and gems, parts and XP stars) pop out of the buildings that paid, hang for a beat, then whoosh
-- into their HUD counters, and a "+120" floats up from the first building.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local Ui = require(script.Parent.Parent.Ui)
local Icons = require(script.Parent.Parent.Icons)
local Remote = require(script.Parent.Parent.Remote)
local Kit = require(script.Parent.Kit)
local Juice = require(script.Parent.Parent.Juice)
local Town = require(script.Parent.Parent.Town)

local Fly = {}

local FLIGHT = 0.9
local FALLBACK = { coins = Vector2.new(140, 26), bucks = Vector2.new(140, 59), parts = Vector2.new(140, 92), xp = Vector2.new(54, 54) }
local FACE = { coins = "$", parts = "⚙", xp = "★", bucks = "💎" }

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

-- Screen pixels to the fly layer's own units, measured with a probe frame 100 units square inside
-- the layer (as client/PassStreet: the HUD's UIScale, the screen's safe area and the layer's own
-- place all come out right, where dividing by the UIScale by hand landed things off-centre).
local function measure(layer: GuiObject): (Vector2?, number)
	local probe = layer:FindFirstChild("Probe") :: GuiObject?
	if not probe then
		probe = Ui.new("Frame", { Name = "Probe", Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1, Visible = true, Parent = layer })
	end
	local ok, origin, unit = pcall(function()
		local p = probe :: GuiObject
		return p.AbsolutePosition, p.AbsoluteSize.X / 100
	end)
	-- (Before the first layout, or in the emulator, AbsoluteSize can still be zero.)
	if not ok or unit <= 0 then
		return nil, 0
	end
	return origin, unit
end

-- The layer's size in its own units.
local function layerSize(layer: GuiObject, unit: number): Vector2
	local ok, size = pcall(function()
		return layer.AbsoluteSize / unit
	end)
	return if ok and size.X > 0 and size.Y > 0 then size else Vector2.new(1280, 800)
end

-- Where a building is on screen, in the layer's units.
local function source(layer: GuiObject, uid: string): Vector2?
	local towns = workspace:FindFirstChild("Towns")
	local mine = towns and towns:FindFirstChild(Players.LocalPlayer.Name)
	local cam = workspace.CurrentCamera
	local origin, unit = measure(layer)
	if not mine or not cam or not origin then
		return nil
	end
	for _, d in mine:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Uid") == uid then
			-- (The HUD ignores the top bar, so screen pixels and the camera's viewport agree.)
			local p, on = cam:WorldToViewportPoint(d:GetPivot().Position + Vector3.new(0, 6, 0))
			if not on then
				return nil
			end
			local size = layerSize(layer, unit :: number)
			local at = (Vector2.new(p.X, p.Y) - origin :: Vector2) / (unit :: number)
			local m = 30
			return Vector2.new(math.clamp(at.X, m, size.X - m), math.clamp(at.Y, m, size.Y - m))
		end
	end
	return nil
end

-- The exact thing each reward lands on: the coin (gem, part) icon in its HUD counter, or the
-- middle of the speedometer's dial for XP.
local function targetOf(root: GuiObject, res: string): GuiObject?
	local left = root:FindFirstChild("Left")
	if res == "xp" then
		local speedo = left and left:FindFirstChild("Speedo")
		return speedo and (speedo:FindFirstChild("Dial") or speedo) :: GuiObject?
	end
	local pills = left and left:FindFirstChild("Pills")
	local order = if res == "coins" then 1 elseif res == "bucks" then 2 else 3
	if pills then
		for _, c in pills:GetChildren() do
			if c:IsA("GuiObject") and c.LayoutOrder == order then
				local row = c:FindFirstChild("Row")
				return (row and row:FindFirstChild("Icon") or c) :: GuiObject
			end
		end
	end
	return nil
end

-- The middle of what a reward lands on, in the layer's units.
local function target(root: GuiObject, layer: GuiObject, res: string): Vector2?
	local el = targetOf(root, res)
	local origin, unit = measure(layer)
	if not el or not origin then
		return (FALLBACK :: any)[res]
	end
	local ok, at = pcall(function()
		return ((el :: GuiObject).AbsolutePosition + (el :: GuiObject).AbsoluteSize / 2 - origin :: Vector2) / (unit :: number)
	end)
	-- Where the HUD lays them out, when the layout isn't measured yet.
	return if ok and (at :: Vector2).Magnitude > 1 then at else (FALLBACK :: any)[res]
end

-- One flying reward: the same baked icon as its counter (Icons.picture), the size it is there,
-- centred on its spot; a gold star for XP.
local function piece(layer: Instance, res: string): GuiObject
	if res ~= "xp" then
		local pic = Icons.picture(if res == "coins" then "coin" elseif res == "bucks" then "bucks" else "parts", layer, 24)
		pic.Name = "FlyIcon"
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.ZIndex = 46
		return pic
	end
	return Ui.text({ Text = FACE[res], TextSize = 22, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), ZIndex = 46, TextColor3 = Color3.fromHex("#ffd54f"), Stroke = 1.5, Parent = layer })
end

local function launch(layer: Instance, from: Vector2, to: Vector2, res: string, n: number, delay: number)
	for i = 1, n do
		task.delay(delay + (i - 1) * 0.045, function()
			if layer.Parent == nil then
				return
			end
			local el = piece(layer, res)
			el.Position = UDim2.fromOffset(from.X, from.Y)
			local a = math.pi * (0.15 + 0.7 * math.random()) + math.pi
			local spread = 30 + math.random() * 34
			local b = from + Vector2.new(math.cos(a) * spread, math.sin(a) * spread * 0.9)
			-- Pop out in a little fountain, then whoosh to the counter.
			TweenService:Create(el, TweenInfo.new(FLIGHT * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(b.X, b.Y) }):Play()
			task.delay(FLIGHT * 0.45, function()
				if el.Parent then
					TweenService:Create(el, TweenInfo.new(FLIGHT * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(to.X, to.Y) }):Play()
				end
			end)
			task.delay(FLIGHT, function()
				el:Destroy()
			end)
		end)
	end
end

-- "+120" floating up from the building.
local function label(layer: Instance, from: Vector2, text: string)
	local l = Ui.text({ Name = "FlyLabel", Text = text, TextSize = 22, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(from.X, from.Y), Size = UDim2.fromOffset(Ui.textWidth(text, 22) + 10, 26), ZIndex = 47, Stroke = 2, Shadow = 3, Parent = layer })
	TweenService:Create(l, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(from.X, from.Y - 60) }):Play()
	task.delay(1.3, function()
		l:Destroy()
	end)
end

-- Bursts rewards from points (HUD coordinates) to the counters.
function Fly.burst(ctx: any, froms: { Vector2 }, e: { coins: number?, bucks: number?, parts: number?, xp: number? })
	local root = ctx.gui :: GuiObject
	local layer = (root:FindFirstChild("Fly") or Ui.new("Frame", { Name = "Fly", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 45, Parent = root })) :: GuiObject
	if #froms == 0 then
		local _, unit = measure(layer)
		table.insert(froms, layerSize(layer, if unit > 0 then unit else 1) / 2)
	end
	-- Fewer coins each when many buildings pay out at once.
	local each = math.max(2, math.floor(8 / math.sqrt(#froms) + 0.5))
	for i, p in froms do
		local d = (i - 1) * 0.07
		for _, r in { { "coins", each, 0 }, { "bucks", math.max(1, each // 2), 0.08 }, { "parts", math.max(1, each // 3), 0.12 }, { "xp", math.max(1, each // 3), 0.2 } } do
			local res = r[1] :: string
			if ((e :: any)[res] or 0) > 0 then
				local to = target(root, layer, res)
				if to then
					launch(layer, p, to, res, r[2] :: number, d + (r[3] :: number))
				end
			end
		end
	end
	local bits = {}
	if (e.coins or 0) > 0 then
		table.insert(bits, `+{Ui.commas(e.coins :: number)}`)
	end
	if (e.bucks or 0) > 0 then
		table.insert(bits, `+{e.bucks}💎`)
	end
	if (e.parts or 0) > 0 then
		table.insert(bits, `+{e.parts}⚙`)
	end
	if (e.xp or 0) > 0 then
		table.insert(bits, `+{e.xp} XP`)
	end
	if #bits > 0 then
		label(layer, froms[1], table.concat(bits, "  "))
	end
end

function Fly.start(ctx: any)
	local last: any = nil
	local function look()
		local s = store.useGame.getState()
		if s.level == nil then
			return
		end
		local prev = last
		local ends: { [string]: number? } = {}
		for _, b in s.buildings do
			ends[b.uid] = b.jobEndsAt
		end
		last = { coins = s.coins, bucks = s.bucks, parts = s.parts, xp = s.xp, level = s.level, ends = ends }
		if not prev or not Kit.hudUp() then
			return
		end
		-- The buildings whose finished job was just collected.
		local t = now()
		local paid = {}
		for uid, was in prev.ends do
			if was ~= nil and was <= t + 1000 and ends[uid] ~= was then
				table.insert(paid, uid)
			end
		end
		if #paid == 0 then
			return
		end
		local gain = {
			coins = math.max(0, s.coins - prev.coins),
			bucks = math.max(0, s.bucks - prev.bucks),
			parts = math.max(0, s.parts - prev.parts),
			xp = if s.level == prev.level then math.max(0, s.xp - prev.xp) else 0,
		}
		if gain.coins + gain.bucks + gain.parts + gain.xp == 0 then
			return
		end
		local root = ctx.gui :: GuiObject
		local layer = (root:FindFirstChild("Fly") or Ui.new("Frame", { Name = "Fly", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 45, Parent = root })) :: GuiObject
		-- Gold sparkles and a ring burst off the roofs that paid (client/Juice), a few at most.
		local towns = workspace:FindFirstChild("Towns")
		local mine = towns and towns:FindFirstChild(Players.LocalPlayer.Name)
		if mine then
			local want: { [string]: boolean } = {}
			for i, uid in paid do
				if i <= 4 then
					want[uid] = true
				end
			end
			for _, d in mine:GetDescendants() do
				local uid = d:IsA("Model") and d:GetAttribute("Uid")
				if uid and want[uid] then
					want[uid] = nil
					Juice.world(d:GetPivot().Position + Vector3.new(0, Town.overRoof(d :: Model, 2), 0), { big = gain.coins >= 1000 })
				end
			end
		end
		local froms = {}
		for _, uid in paid do
			local p = source(layer, uid)
			if p and #froms < 6 then
				table.insert(froms, p)
			end
		end
		Fly.burst(ctx, froms, gain)
	end
	Remote.changed:Connect(look)
	look()
end

return Fly
