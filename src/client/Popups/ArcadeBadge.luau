--!strict
-- The joystick over each Pixel Palace (ui/Badges.tsx ArcadeBadge): the arcade games live there,
-- and tapping it opens the Arcade. A merged block gets one, over its anchor. It stands on the
-- building's job bubble, bobbing gently: a few pixels over it from any distance (a set number of studs
-- over it, its tail covered the fuel bubble from the town camera, 2026-12-29).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local merge = require(Game.merge) :: any
local Jobs = require(script.Parent.Parent.Jobs)
local Town = require(script.Parent.Parent.Town)
local BubbleRow = require(script.Parent.Parent.BubbleRow)
local Ui = require(script.Parent.Parent.Ui)
local TapPop = require(script.Parent.Parent.TapPop)
local Placement = require(script.Parent.Parent.Placement)

local ArcadeBadge = {}

local MAX_DISTANCE = 900
local H = 44 -- the pill and its tail
local GAP = 3 -- pixels between its tail and the job bubble

type Badge = { gui: BillboardGui, face: Frame }
local badges: { [string]: Badge } = {}

local function make(model: Model, parent: Instance, open: () -> ()): Badge
	local gui = Ui.new("BillboardGui", {
		Name = "Arcade",
		Adornee = model.PrimaryPart or model,
		AlwaysOnTop = true,
		-- (Else the joystick, in front of nothing but its own white, is drawn behind it.)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Active = true,
		LightInfluence = 0,
		-- (Centred on the job bubble's own spot and twice as tall as it reaches over it: `seat`.)
		Size = UDim2.fromOffset(46, 2 * H),
		StudsOffsetWorldSpace = Vector3.new(0, Town.overRoof(model, 4), 0),
		MaxDistance = MAX_DISTANCE,
		ResetOnSpawn = false,
		Parent = parent,
	})
	-- .badge-arcade: a white pill with the dark outline and a little tail, as every bubble over the
	-- town (Kegan, 2026-12-29; the web's is purple).
	local face = Ui.new("TextButton", { Name = "Joystick", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(40, 32), BackgroundColor3 = Ui.WHITE, ZIndex = 2, Parent = gui }, {
		Ui.corner(16),
		Ui.stroke(3),
	})
	BubbleRow.new(face, { h = 32, size = 14, icon = 20 }).set("🕹️")
	Ui.new("Frame", { Name = "Tail", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 1, Parent = gui }, {
		Ui.corner(2),
		Ui.stroke(3),
	})
	face.Activated:Connect(open)
	TapPop.wrap(gui, { face })
	return { gui = gui, face = face :: any }
end

-- Puts it on top of its building's job bubble, wherever that's been nudged to.
local function seat(uid: string, badge: Badge)
	local at, reach, on = Jobs.carry(uid, H + GAP)
	local size = UDim2.fromOffset(46, 2 * (H + if at then reach + GAP else 0))
	if badge.gui.Size ~= size then
		badge.gui.Size = size
	end
	if at and badge.gui.StudsOffsetWorldSpace ~= at then
		badge.gui.StudsOffsetWorldSpace = at
	end
	local show = on and not Placement.active()
	if badge.gui.Enabled ~= show then
		badge.gui.Enabled = show
	end
end

local function update(holder: Instance, open: () -> ())
	local s = store.useGame.getState()
	local f = Town.folder()
	local list = f and f:FindFirstChild("Buildings")
	local seen: { [string]: boolean } = {}
	if s.buildings and list then
		local merges = merge.mergeGroups(s.buildings)
		for _, b in s.buildings do
			if b.def ~= "arcade" or (merges.owner:has(b.uid) and not merges.groups:has(b.uid)) then
				continue
			end
			local m = list:FindFirstChild(b.uid)
			if not m or not m:IsA("Model") then
				continue
			end
			seen[b.uid] = true
			local badge: Badge? = badges[b.uid]
			if badge and badge.gui.Adornee ~= (m.PrimaryPart or m) then
				badge.gui:Destroy()
				badge = nil
			end
			local shownBadge = badge or make(m, holder, open)
			badges[b.uid] = shownBadge
			seat(b.uid, shownBadge)
		end
	end
	for uid, badge in badges do
		if not seen[uid] then
			badge.gui:Destroy()
			badges[uid] = nil
		end
	end
end

function ArcadeBadge.refresh()
	for uid, b in badges do
		seat(uid, b)
	end
end

function ArcadeBadge.start(ctx: any)
	local root: Frame = ctx.gui
	local holder = Ui.new("Folder", { Name = "ArcadeBadges", Parent = root:FindFirstAncestorOfClass("ScreenGui").Parent })
	local function open()
		ctx.open("arcade")
	end
	update(holder, open)
	-- The bob (arc-bob: 3px up and back every 2.4 s).
	RunService.RenderStepped:Connect(function()
		local y = 2 - 3 * (0.5 - 0.5 * math.cos(os.clock() / 2.4 * math.pi * 2))
		ArcadeBadge.refresh()
		for _, b in badges do
			b.face.Position = UDim2.new(0.5, 0, 0, y)
		end
	end)
	while true do
		task.wait(0.5)
		update(holder, open)
	end
end

return ArcadeBadge
