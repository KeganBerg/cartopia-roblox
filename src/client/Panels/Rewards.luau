--!strict
-- The Rewards page (Kegan's pick, 2026-12-28, "Build all five"): one 🎁 key in the top-right row
-- opens it, and everything that gives you something is a big picture button on it, two taps from
-- anywhere: Daily Rewards, the Daily Spin, the Treasure Hunt, the Star Pass, Advent (December),
-- Events, Golden Keys, Daily Deals and Codes.
--
-- The menus' own HUD keys (each Panels module's hudButton) are still made, in a holder nobody sees
-- (Rewards.fold): their showing rules and badges are what each tile here, and this key's number, say.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Ui = require(Client.Ui)
local TapTip = require(Client.TapTip)
local PicTile = require(Client.PicTile)
local TreasureHunt = require(Client.TreasureHunt) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
local Tutorial = require(Shared:WaitForChild("Tutorial")) :: any

local Rewards = {}
Rewards.id = "rewards"
Rewards.hudOrder = -1

type Item = { panel: string, key: string?, label: string, pic: string, colors: { string }, verb: string? }

-- In reading order. key: the menu's own HUD key (its Panels hudButton's name). verb: what its
-- pill says when it's ready, in place of a number.
Rewards.ITEMS = {
	{ panel = "login", key = "Login", label = "Daily", pic = "gift", colors = { "#5cc0ff", "#1b63dc" }, verb = "CLAIM" },
	{ panel = "daily", label = "Daily Spin", pic = "wheel", colors = { "#ffb35c", "#f0541e" } },
	{ panel = "hunt", label = "Treasure Hunt", pic = "chest", colors = { "#8be85a", "#1f9a3c" } },
	{ panel = "season", key = "Season", label = "Star Pass", pic = "pass", colors = { "#ffe05a", "#ff9a1a" } },
	{ panel = "advent", key = "Advent", label = "Advent", pic = "tree", colors = { "#ff7a7a", "#cf1f38" }, verb = "OPEN" },
	{ panel = "events", key = "Events", label = "Events", pic = "cup", colors = { "#b98aff", "#6230d2" }, verb = "NEW" },
	{ panel = "keys", key = "Keys", label = "Golden Keys", pic = "goldkey", colors = { "#5fe6d6", "#0f8a8c" } },
	{ panel = "deals", key = "Deals", label = "Deals", pic = "tag", colors = { "#8f9bff", "#3a3fd0" } },
	{ panel = "codes", key = "Codes", label = "Codes", pic = "ticket", colors = { "#ff93c6", "#dc2f7c" } },
} :: { Item }

local SEASON_LEVEL = 3 -- (shared/Tutorial UNLOCKS.season)

local holder: Frame? = nil

-- The menu's own key: whether it shows, and what its badge says.
local function keyOf(name: string): (boolean, string?)
	local slot = holder and holder:FindFirstChild(name) :: GuiObject?
	if not slot or not slot.Visible then
		return false, nil
	end
	for _, d in slot:GetDescendants() do
		if (d.Name == "Badge" or d.Name == "Count") and d:IsA("GuiObject") and d.Visible then
			local l = d:FindFirstChildWhichIsA("TextLabel")
			return true, if l then l.Text else nil
		end
	end
	return true, nil
end

local function townReady(s: any): boolean
	return (s.tutorial or 99) >= Tutorial.DONE
end

-- What a tile's corner says now: PicTile's status kind and words. nil, nil: nothing.
-- free: how many things wait there to be taken for nothing (the HUD key adds these up).
function Rewards.look(it: Item, s: any): (string?, string?, number)
	if it.panel == "daily" then
		if s.lastDaily == store.today() then
			return "done", nil, 0
		end
		return "go", "SPIN", 1
	elseif it.panel == "hunt" then
		-- (Not counted on the HUD key: it's a drive, not a gift that's waiting.)
		if TreasureHunt.state().dug then
			return "done", nil, 0
		end
		return "go", "GO", 0
	end
	local shows, badge = keyOf(it.key :: string)
	if it.panel == "season" or it.panel == "deals" then
		if not shows then
			return "lock", `LEVEL {SEASON_LEVEL}`, 0
		elseif not badge then
			return nil, nil, 0
		end
		-- (Deals are for sale, not free: a number on their tile, none on the HUD key.)
		return "count", badge, if it.panel == "season" then tonumber(badge) or 1 else 0
	elseif it.panel == "keys" then
		return if badge then "info" else nil, badge, 0
	elseif not badge then
		return if it.panel == "login" and shows then "done" else nil, nil, 0
	elseif it.verb then
		return "go", it.verb, tonumber(badge) or 1
	end
	return "count", badge, tonumber(badge) or 1
end

-- The tiles to show: Advent only in December.
local function items(): { Item }
	local out = {}
	for _, it in Rewards.ITEMS do
		if it.panel ~= "advent" or keyOf("Advent") then
			table.insert(out, it)
		end
	end
	return out
end

local GAP = 14
local COLS = 3
local WIDTH = 860

function Rewards.open(ctx: any): Instance
	-- On a phone the tiles are wide and low: the picture sits beside the name.
	local h = ctx.gui.Size.Y.Offset
	local short = h > 0 and h < 700
	local tileH = if short then 124 else 166
	local overlay, _, body = Ui.panel(ctx.gui, "Rewards", { width = WIDTH, height = Ui.PANEL_CHROME + tileH * 3 + GAP * 2 + 8, onClose = ctx.close })
	local grid = Ui.new("Frame", { Name = "Tiles", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -4), BackgroundTransparency = 1, Parent = body })
	local wide = (Ui.panelWidth(ctx.gui, WIDTH) - 28 - 8 - GAP * (COLS - 1)) / COLS

	local list = items()
	local paint: { () -> () } = {}
	-- (Eight of them outside December: Daily takes two places, so no hole is left.)
	local col, rowN = 0, 0
	for i, it in list do
		local span = if i == 1 and #list == COLS * 3 - 1 then 2 else 1
		local w = wide * span + GAP * (span - 1)
		local tile, _, status = PicTile.new({
			Name = it.panel,
			Position = UDim2.new(col / COLS, col * GAP / COLS, rowN / 3, rowN * GAP / 3),
			Size = UDim2.new(span / COLS, -GAP * (COLS - span) / COLS, 1 / 3, -GAP * 2 / 3 - 5),
			Parent = grid,
		}, {
			pic = it.pic,
			label = it.label,
			colors = it.colors,
			picSize = if short then 88 else 104,
			textSize = if short then 25 else 27,
			width = w,
			beside = short,
		}, function()
			local s = store.useGame.getState()
			if (it.panel == "season" or it.panel == "deals") and not keyOf(it.key :: string) then
				ctx.toast(`{it.label} opens at level {SEASON_LEVEL}`)
				return
			elseif it.panel == "daily" and s.lastDaily == store.today() then
				-- (Said here: the wheel itself would close this page to say it.)
				ctx.toast("Spun today. Back tomorrow!")
				return
			end
			ctx.open(it.panel)
		end)
		tile:SetAttribute("Reward", it.panel)
		table.insert(paint, function()
			local kind, words = Rewards.look(it, store.useGame.getState())
			status(kind, words)
		end)
		col += span
		if col >= COLS then
			col, rowN = 0, rowN + 1
		end
	end
	local function refresh()
		for _, f in paint do
			f()
		end
	end
	refresh()
	task.spawn(function()
		while overlay.Parent do
			task.wait(0.5)
			if overlay.Parent then
				refresh()
			end
		end
	end)
	return overlay
end

-- The 🎁 key: its number is how many free things wait on the page.
function Rewards.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot, face = Ui.hudTile(row, "Rewards", Rewards.hudOrder, "🎁", function()
		ctx.open("rewards")
	end)
	slot.Visible = false
	face:SetAttribute("Tip", "Rewards")
	TapTip.hold(face, "Rewards")
	local badge, badgeText = Ui.badge(face)
	return function(s: any)
		slot.Visible = townReady(s)
		local n = 0
		if slot.Visible then
			for _, it in Rewards.ITEMS do
				local _, _, free = Rewards.look(it, s)
				n += free
			end
		end
		badge.Visible = n > 0
		local words = if n > 99 then "99+" else tostring(n)
		Ui.setText(badgeText, words)
		badge.Size = UDim2.fromOffset(math.max(20, math.ceil(Ui.textWidth(words, 12)) + 10), 20)
	end
end

-- Takes the page's menus' own keys out of the row (once every Panels hudButton has made its).
function Rewards.fold(row: Instance)
	local h = Ui.new("Frame", { Name = "RewardKeys", Visible = false, Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Parent = row.Parent })
	holder = h
	for _, it in Rewards.ITEMS do
		local slot = it.key and row:FindFirstChild(it.key)
		if slot then
			slot.Parent = h
		end
	end
end

return Rewards
