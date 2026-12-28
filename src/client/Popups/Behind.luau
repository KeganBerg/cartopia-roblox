--!strict
-- The top middle of the screen under a big pop-up. A pop-up only dims the HUD behind it, and its
-- badge or title reaches right up to where the top-centre cards sit: a Level Up's round badge landed
-- on the WANTED stars (Kegan, 2026-12-28). So while a pop-up is up, everything hung from the top
-- centre (the stars, the ON DUTY bar, lap clocks, quest cards, the goal) steps aside, and comes back
-- as its own code wants it once the pop-up has faded.
--
-- Kit.overlay calls Behind.cover, so every pop-up made with the kit gets this. A new top-centre card
-- needs nothing: it's found by where it hangs, not by name.

local RacewayHud = require(script.Parent.Parent.RacewayHud)

local Behind = {}

-- Pop-ups and layers over them, and the toasts (client/Hud keeps those waiting itself).
local KEEP: { [string]: boolean } = {
	Panel = true, Popup = true, PopupClosing = true, FlashWarning = true, Toasts = true,
	GpPick = true,
	Tutorial = true, Tip = true, Fly = true, Sparkle = true, Gain = true,
}

type Held = { wanted: boolean, ours: number, link: RBXScriptConnection? }

type Store = { [GuiObject]: Held }

local held: Store = {}
local coveredRoot: Instance? = nil
local added: RBXScriptConnection? = nil

-- Hung from the top centre, and not a full-width layer.
local function topCentre(g: Instance): boolean
	if not g:IsA("GuiObject") or KEEP[g.Name] then
		return false
	end
	local p, s = g.Position, g.Size
	return p.X.Scale == 0.5 and p.Y.Scale == 0 and g.AnchorPoint.X == 0.5 and s.Y.Scale < 1
end

local function hide(g: GuiObject, h: Held)
	if g.Visible then
		h.ours += 1
		g.Visible = false
	end
end

local function hold(store: Store, g: GuiObject)
	if store[g] then
		return
	end
	local h: Held = { wanted = g.Visible, ours = 0, link = nil }
	store[g] = h
	-- What its own code asks for meanwhile is kept for later (our own hides told apart by count:
	-- the signal can arrive a moment after).
	h.link = g:GetPropertyChangedSignal("Visible"):Connect(function()
		if store[g] ~= h then
			return
		end
		if g.Visible then
			h.wanted = true
			hide(g, h)
		elseif h.ours > 0 then
			h.ours -= 1
		else
			h.wanted = false
		end
	end)
	hide(g, h)
end

-- Everything in the store as its own code wants it again. Whether there was anything.
local function free(store: Store): boolean
	local any = false
	for g, h in table.clone(store) do
		any = true
		store[g] = nil
		if h.link then
			h.link:Disconnect()
		end
		if h.wanted and g.Parent then
			g.Visible = true
		end
	end
	return any
end

local function release()
	if added then
		added:Disconnect()
		added = nil
	end
	coveredRoot = nil
	-- (The stack is laid out again for what came back.)
	if free(held) then
		RacewayHud.layout()
	end
end

-- A pop-up on the root: the kit's own (still up, or fading), and the two that draw their own dim.
local UP = { "Popup", "PopupClosing", "GpPick", "FlashWarning" }

-- Looks at what's on the HUD's root now: a pop-up up (or still fading) covers the top centre.
function Behind.sync(root: Instance)
	local up = false
	for _, name in UP do
		up = up or (root.Parent ~= nil and root:FindFirstChild(name) ~= nil)
	end
	if coveredRoot and (coveredRoot ~= root or not up) then
		release()
	end
	if not up or coveredRoot then
		return
	end
	coveredRoot = root
	for _, g in root:GetChildren() do
		if topCentre(g) then
			hold(held, g :: GuiObject)
		end
	end
	-- (A card that turns up under the pop-up: a chase starting, a quest's next step.)
	added = root.ChildAdded:Connect(function(g: Instance)
		if coveredRoot == root and topCentre(g) then
			hold(held, g :: GuiObject)
		end
	end)
end

-- A pop-up just made on `root`: covered now, looked at again once it has gone.
function Behind.cover(root: Instance, overlay: Instance)
	Behind.sync(root)
	overlay.Destroying:Connect(function()
		task.defer(Behind.sync, root)
	end)
end

-- A police chase (client/Popups/Chase): the goal pill ("Build Rusty's Rescue") waits till it's over,
-- as it does in a race; it sat jammed on top of the WANTED stars (Kegan, 2026-12-28).
local chaseHeld: Store = {}
function Behind.chase(root: Instance, on: boolean)
	free(chaseHeld)
	local center = root:FindFirstChild("Center")
	local goal = center and center:FindFirstChild("GoalTracker")
	if on and goal and goal:IsA("GuiObject") then
		hold(chaseHeld, goal)
	end
end

return Behind
