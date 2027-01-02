--!strict
-- The rank up moment (shared/TownRanks; the look Kegan approved 2027-01-02): when a town has earned
-- its next rank, the screen clears, the camera comes down low and glides round the town, and "YOUR
-- TOWN IS NOW A BIG TOWN" stands over it with what it pays. COLLECT takes it. It waits until the
-- player is looking at their own town with nothing else open. A town from before ranks gets every
-- rank it has earned in one go, and one that was a City before the parade car was made gets that alone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Remote = require(script.Parent.Parent.Remote)
local Juice = require(script.Parent.Parent.Juice)
local Town = require(script.Parent.Parent.Town)
local TownCamera = require(script.Parent.Parent.TownCamera) :: any
local Placement = require(script.Parent.Parent.Placement) :: any
local ShotMode = require(script.Parent.Parent.ShotMode) :: any
local RankTiles = require(script.Parent.Parent.RankTiles)
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Kit = require(script.Parent.Kit)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TownRanks = require(Shared:WaitForChild("TownRanks")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local store = require(Shared.Game:WaitForChild("store")) :: any

local TownRank = {}

-- The camera's path: how low it looks (radians over the ground), how fast it goes round (radians a
-- second), and its lens.
local LOW, TURN, FOV = math.rad(33), math.rad(5), 46
local ARRIVE = 2.2

local function when(ctx: any): boolean
	local s = store.useGame.getState()
	return (s.tutorial or 0) >= 99
		and not s.visiting
		and not ctx.visiting
		and not TownCamera.isWalking()
		and not TownCamera.isPaused()
		and not TownCamera.isFree()
		and TownCamera.focus() == nil
		and not Placement.active()
		and not ShotMode.hiding()
		and not Kit.menuOpen(ctx)
		and not Kit.racing()
		and Town.folder() ~= nil
end

-- The middle of what's built, and how far it reaches (studs).
local function townSpan(s: any): (Vector3?, number)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local any = false
	for _, b in s.buildings or {} do
		local d = data.buildingDef(b.def)
		if d and d.kind ~= "obstacle" then
			local p = Town.tileToWorld(b.x, b.z)
			if p then
				lo, hi, any = lo:Min(p), hi:Max(p), true
			end
		end
	end
	if not any then
		local f = Town.folder()
		return if f then f:GetAttribute("Origin") :: any else nil, 120
	end
	local size = hi - lo
	return (lo + hi) / 2, math.clamp(math.max(size.X, size.Z) / 2, 60, 420)
end
TownRank._span = townSpan

-- Where the camera is `t` seconds in: it starts high and comes down as it goes round.
function TownRank.pose(mid: Vector3, reach: number, t: number): CFrame
	local k = math.clamp(t / ARRIVE, 0, 1)
	k = 1 - (1 - k) ^ 3
	local pitch = math.rad(58) + (LOW - math.rad(58)) * k
	local dist = (reach * 1.55 + 90) * (1.35 - 0.35 * k)
	local yaw = math.rad(20) + TURN * t
	local away = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
	return CFrame.lookAt(mid + away * dist, mid + Vector3.new(0, 12, 0))
end

-- Draws the screen into `gui` (the previews draw it too). Returns the COLLECT button's holder.
function TownRank.draw(gui: Instance, scale: number, view: Vector2, from: number, to: number, onCollect: () -> ()): Frame
	local w, h = view.X / scale, view.Y / scale
	local root = Ui.new("TextButton", { Name = "TownRankUp", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(w, h), Parent = gui })
	root:SetAttribute("NoMotion", true)
	root.Selectable = false
	Ui.new("UIScale", { Scale = scale, Parent = root })
	-- The town darkens softly behind the words and the prizes, and stays clear in the middle.
	local shade = Ui.new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#081022"), BorderSizePixel = 0, Parent = root })
	Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.52, 1),
		NumberSequenceKeypoint.new(1, 0.2),
	}), Parent = shade })

	local low = h < 640 -- (a phone on its side)
	local nameSize = if low then 92 else 124
	local name = string.upper(TownRanks.name(to))
	nameSize = Ui.fitSize(name, nameSize, w - 120, 48)
	local headTop = if low then 40 else 58
	local head = Ui.new("Frame", { Name = "Head", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, headTop), Size = UDim2.new(1, 0, 0, 44 + nameSize), Parent = root })
	Ui.text({ Name = "Lead", Text = if from == to then "NEW FOR YOUR" else "YOUR TOWN IS NOW A", TextSize = if low then 30 else 36, Stroke = 3, StrokeColor = Ui.LINE, Size = UDim2.new(1, 0, 0, 40), Parent = head })
	local nameBox = Ui.new("Frame", { Name = "NameBox", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, nameSize), Parent = head })
	Ui.text({ Name = "RankName", Text = name, TextSize = nameSize, TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 6, StrokeColor = Ui.LINE, Shadow = 6, Size = UDim2.fromScale(1, 1), Parent = nameBox })

	local prizes = RankTiles.prizes(from, to)
	local tileW, tileH = if low then 158 else 176, if low then 132 else 152
	local BTN = if low then 58 else 64
	local foot = if low then 26 else 40
	if #prizes == 1 then
		-- (The car by itself: a big card.)
		tileW, tileH = math.floor(tileW * 1.4), math.floor(tileH * 1.4)
	end
	local most = math.floor((w - 80 - 16 * (#prizes - 1)) / RankTiles.rowWidth(prizes, 1, 0))
	tileW = math.min(tileW, most)
	local rowW = RankTiles.rowWidth(prizes, tileW, 16)
	local row = Ui.new("Frame", { Name = "Prizes", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -foot - BTN - 20), Size = UDim2.fromOffset(rowW, tileH), Parent = root })
	local cards = RankTiles.row(row, prizes, rowW, tileH, 16, tileW)
	local btn = Ui.buy({ Name = "Collect", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -foot), Size = UDim2.fromOffset(290, BTN), Parent = root }, "COLLECT", "green", onCollect, 32)

	if Motion.live() then
		shade.BackgroundTransparency = 1
		Motion.tween(shade, 0.6, { BackgroundTransparency = 0 })
		local function pop(g: GuiObject, at: number, size: number)
			local s = Motion.scaleOf(g)
			g.Visible = false
			task.delay(at, function()
				if g.Parent then
					s.Scale = size
					g.Visible = true
					Motion.tween(s, 0.5, { Scale = 1 }, "Back")
				end
			end)
		end
		pop(head:FindFirstChild("Lead") :: GuiObject, 0.9, 0.7)
		pop(nameBox, 1.15, 1.6)
		for i, c in cards do
			pop(c, 1.75 + (i - 1) * 0.16, 0.5)
		end
		pop(btn, 1.95 + #cards * 0.16, 0.6)
	end
	return btn
end

local retryAt = 0
-- Ends the moment that's on screen, if any (the player went off to drive or race).
local endNow: (() -> ())? = nil

local function show(ctx: any, done: () -> ())
	local s = store.useGame.getState()
	local from, to = TownRanks.rank(s), TownRanks.ready(s)
	local hud = (ctx.gui :: Instance):FindFirstAncestorOfClass("ScreenGui") :: ScreenGui?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not TownRanks.waiting(s) or not hud or not pg then
		done()
		return
	end
	local mid, reach = townSpan(s)
	local cam = workspace.CurrentCamera
	local hudScale = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local gui = Ui.new("ScreenGui", { Name = "TownRankUp", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
	hud.Enabled = false
	ShotMode.clear = true
	TownCamera.setPaused(true, true)
	local t = 0
	local moving = Motion.live()
	local step = RunService.RenderStepped:Connect(function(dt: number)
		if not mid then
			return
		end
		t += if moving then dt else 0
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = FOV
		cam.CFrame = TownRank.pose(mid, reach, if moving then t else ARRIVE)
		cam.Focus = CFrame.new(mid)
	end)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		endNow = nil
		ShotMode.clear = false
		step:Disconnect()
		gui:Destroy()
		TownCamera.setPaused(false)
		hud.Enabled = true
		done()
	end
	local sent = false
	TownRank.draw(gui, if hudScale then hudScale.Scale else 1, cam.ViewportSize, from, to, function()
		if sent then
			return
		end
		sent = true
		Sfx.coin()
		task.spawn(function()
			local ok, got = Remote.act("claimTownRank")
			if not ok or not got then
				retryAt = os.clock() + 30
			end
			close()
		end)
	end)
	task.delay(if moving then 1.2 else 0, function()
		if not closed then
			Sfx.rescue.fanfare(true)
			Juice.celebrate(2)
		end
	end)
	endNow = close
end

-- Queues the moment when a rank is ready. now: asked for from the page, so a try that just failed
-- doesn't hold it back.
function TownRank.offer(ctx: any, now: boolean?)
	if not now and os.clock() < retryAt then
		return
	end
	local s = store.useGame.getState()
	if (s.tutorial or 0) < 99 or not TownRanks.waiting(s) then
		return
	end
	Kit.push(ctx, "townrank", 6, function(done)
		show(ctx, done)
	end, function()
		return when(ctx)
	end)
end

function TownRank.start(ctx: any)
	-- (Leaving the town some other way, as being called to a race, puts everything back.)
	TownCamera.onWalking(function(on: boolean)
		if on and endNow then
			endNow()
		end
	end)
	Remote.changed:Connect(function()
		TownRank.offer(ctx)
	end)
	if Remote.last then
		TownRank.offer(ctx)
	end
end

return TownRank
