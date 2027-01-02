--!strict
-- DECORATE: a crew's headquarters furnished with the same screen as a player's home (client/HomeFurnish),
-- by its Leader and Co-Leaders. Coin pieces are paid from the crew's fund as they're put down; a gem
-- piece is a present from whoever gives it. shared/CrewDecor has the rules, server/HQDesk does the work.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local store = require(Game.store) :: any
local Decor = require(Shared:WaitForChild("CrewDecor")) :: any
local Row = require(Shared:WaitForChild("CrewRow")) :: any
local CrewRow = require(script.Parent.CrewRow) :: any
local HomeFurnish = require(script.Parent.HomeFurnish) :: any
local HomePics = require(script.Parent.HomePics) :: any
local Remote = require(script.Parent.Remote) :: any
local Ui = require(script.Parent.Ui) :: any

local CrewDecor = {}

local player = Players.LocalPlayer

local floor = 1
-- What the server last said: { decor, items, fund, level, cap }.
local now: any = nil
-- Which of decor each piece of this floor's list is.
local index: { number } = {}
local flat: any = nil

local function planNow(): any?
	return Decor.plan(floor, if now then now.level else 1)
end

-- The screen's view of what the server said: this floor's pieces in its own frame, and what's in storage.
local function viewOf(): any
	local plan = planNow()
	index = {}
	local spare = {}
	for id, n in now.items do
		spare[id] = n
	end
	for k, p in now.decor do
		spare[p.i] = (spare[p.i] or 0) - 1
		if p.f == floor then
			table.insert(index, k)
		end
	end
	for id, n in spare do
		spare[id] = math.max(0, n)
	end
	return { layout = if plan then Decor.onFloor(now.decor, floor, plan.z0) else {}, spare = spare, items = {} }
end

local function call(op: string, arg: any?): (any, string?)
	local ok, r = Remote.social(op, arg, true)
	if ok and type(r) == "table" and r.decor then
		now = r
		return viewOf(), nil
	end
	-- (Its words, said on the furnish screen: the HUD is put away.)
	return nil, Remote.words(r)
end

local function ask(op: string, a: any?, b: any?): (any, string?)
	local plan = planNow()
	if op == "state" then
		return call("hqDecor")
	elseif op == "buyItem" then
		-- (A gem piece: theirs to give, into the crew's storage.)
		local ok, r = Remote.social("hqGive", a, true)
		if not ok or type(r) ~= "table" then
			return nil, Remote.words(r)
		end
		return call("hqDecor")
	elseif not plan then
		return nil, "Try again"
	elseif op == "place" then
		return call("hqPlace", { i = a, f = floor, x = b.x, z = b.z + plan.z0, r = b.r, c = b.c })
	end
	local k = index[a]
	local p = k and now.decor[k]
	if not p then
		return nil, "Try again"
	elseif op == "move" then
		return call("hqMove", { k = k, i = p.i, f = floor, x = b.x, z = b.z + plan.z0, r = b.r })
	elseif op == "paint" then
		return call("hqPaint", { k = k, i = p.i, c = b })
	elseif op == "store" then
		return call("hqStore", { k = k, i = p.i })
	end
	return nil, "Try again"
end

-- Your headquarters here as the furnish screen wants it: this floor as one flat.
local function mine(): (any, any, CFrame?, boolean)
	local hq = CrewRow.mine()
	if not hq then
		return nil, nil, nil, false
	end
	local level = if now then now.level else hq.look.level
	local plan = Decor.plan(floor, level)
	if not plan then
		floor = 1
		plan = Decor.plan(1, level)
	end
	if not flat or flat.plan ~= plan or flat.n ~= hq.u.n then
		flat = { w = plan.w, d = plan.d, oa = 0, ob = plan.z0, yaw = 0, plan = plan, n = hq.u.n }
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local inside = false
	if root then
		local u = Row.at(root.Position.X, root.Position.Z, 1)
		inside = u ~= nil and u.n == hq.u.n
	end
	return { y = 0 }, flat, hq.frame * CFrame.new(0, plan.y, 0), inside
end

-- What stands between the camera and the floor: everything high over it, and the walls. (The words on a
-- hidden board show on their own, so they're put out too.)
local signs: { [SurfaceGui]: boolean } = {}
local function hide(_f: any, _flat: any, frame: CFrame, one: (BasePart) -> ())
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any, workspace:FindFirstChild("FurnishGhost") :: any }
	local mid = frame * CFrame.new(0, 60, Row.D / 2)
	for _, part in workspace:GetPartBoundsInBox(mid, Vector3.new(Row.W + 1, 140, Row.D + 8), params) do
		if part:IsA("BasePart") and not part:IsA("Terrain") then
			-- (Its height as it stands: a pole is a cylinder on its side, turned up.)
			local s, c = part.Size, part.CFrame
			local high = math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z
			local low = frame:PointToObjectSpace(part.Position).Y - high / 2
			if low > 9 or (high > 18 and low + high > 12) then
				one(part)
				for _, d in part:GetChildren() do
					if d:IsA("SurfaceGui") and d.Enabled then
						signs[d] = true
						d.Enabled = false
					end
				end
			end
		end
	end
end
local function unhide()
	for g in signs do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(signs)
end

local function look(): any
	local hq = CrewRow.mine()
	return if hq then hq.look else { name = "CREW", emblem = "🏁", color = "#ff6d00" }
end

local SOURCE = {
	title = "DECORATE",
	first = "Click a piece in your HQ first",
	outside = "🏠 Step inside your HQ first",
	ask = ask,
	mine = mine,
	plan = function(_f: any, f: any): any
		return f.plan
	end,
	item = Decor.item,
	items = Decor.ITEMS,
	cats = Decor.CATS,
	needs = function(): string?
		return nil
	end,
	lock = function(): string
		return ""
	end,
	draw = function(k: any, it: any, c: string?)
		Decor.sketch(k, it, c, look())
	end,
	picture = function(parent: GuiObject, id: string)
		HomePics.crewItem(parent, id, look())
	end,
	parts = function(k: number): { BasePart }
		local out = {}
		local hq = CrewRow.mine()
		for _, d in if hq then hq.root:GetChildren() else {} do
			if d:IsA("BasePart") and d:GetAttribute("Item") == index[k] then
				table.insert(out, d)
			end
		end
		return out
	end,
	index = function(part: BasePart): number?
		local k = part:GetAttribute("Item")
		return if type(k) == "number" then table.find(index, k) else nil
	end,
	folder = function(): Instance?
		local hq = CrewRow.mine()
		return hq and hq.root
	end,
	hide = hide,
	focus = function() end,
	prompts = function() end,
	purse = function(): string
		local s = store.useGame.getState()
		return `🛋️ {if now then #now.decor else 0}/{if now then now.cap else 0}   CREW FUND 💰 {Ui.commas(if now then now.fund else 0)}   💎 {Ui.commas(s.bucks or 0)}`
	end,
	buyFirst = function(it: any): boolean
		return it.gems ~= nil
	end,
	sell = function(k: number, id: string): (any, string?)
		return call("hqSell", { k = index[k], i = id })
	end,
	rooms = false,
	floors = function(): { any }
		local out = {}
		for _, f in Decor.FLOORS do
			if now and now.level >= f.level then
				table.insert(out, f)
			end
		end
		return out
	end,
	floor = function(id: number?): number
		if id then
			floor = id
			CrewRow.showing = id
			unhide()
		end
		return floor
	end,
	stopped = function()
		CrewRow.showing = nil
		unhide()
	end,
}

-- DECORATE: in there first when you aren't, then the screen. Yields. False when it couldn't.
function CrewDecor.go(): boolean
	if HomeFurnish.active() then
		return true
	end
	local _, _, _, inside = mine()
	if not inside then
		if not Remote.social("hqGo") then
			return false
		end
		for _ = 1, 60 do
			task.wait(0.25)
			_, _, _, inside = mine()
			if inside then
				break
			end
		end
		if not inside then
			return false
		end
		task.wait(0.6)
	end
	floor, now, flat = 1, nil, nil
	if not ask("state") then
		return false
	end
	CrewRow.showing = 1
	HomeFurnish.at(SOURCE)
	return true
end

return CrewDecor
