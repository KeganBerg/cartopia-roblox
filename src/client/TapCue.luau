--!strict
-- "Press this next": the cue the tutorial and the tips put on whatever to tap (Popups/Tutorial,
-- Popups/Tips, Panels/Login): the button itself does a small smooth bounce, a hop and a softer
-- second one, then rests a moment. Nothing is drawn round it. (Kegan, 2026-12-28: "Remove the glow
-- rings they look terrible just make the visual cue a slight smooth buttery bounce on the button".)
--
-- It moves, it never grows: Roblox draws a button at whole pixels and its words at whole sizes, so
-- a slow swell steps (UIMotion.bindButton). Everything the button is made of (face, side, shadow,
-- words, a badge on it) moves by the same whole number of screen pixels each frame, and the hop is
-- quick enough to move about a pixel a frame, so it stays one solid piece and doesn't creep. It
-- never leaves the card it's on or touches what's above it. Reduce Motion: it holds still.

local Motion = require(script.Parent.Motion)
local UIMotion = require(script.Parent.UIMotion) :: any

local TapCue = {}

-- The hop, the softer one after it and the whole round, in seconds; the second one's share of the
-- first's height; how high the first goes (a share of the screen's height, in pixels at most and
-- least, and never more than a share of the button's own height).
TapCue.HOP = 0.42
TapCue.HOP2 = 0.28
TapCue.ROUND = 1.6
TapCue.SECOND = 0.35
TapCue.TALL = 0.007
TapCue.MOST = 8
TapCue.LEAST = 4
TapCue.SHARE = 0.18
-- A moment before the first hop: a menu's own opening finishes first.
TapCue.WAIT = 0.6
-- How long a button stays still after it's let go, and how fast one that's no longer the target
-- comes to rest (a share of the way each second).
local QUIET = 0.35
local SETTLE = 14
-- Outlines are drawn outside a button's box, and a card's own edge has one as well, in the HUD's units;
-- and the least it hops, in pixels.
local OUTLINE, EDGE = 3, 4
local SMALL = 3

-- How far up it is, 0 to 1, `t` seconds into the cue.
function TapCue.height(t: number): number
	local u = t % TapCue.ROUND
	if t < 0 then
		return 0
	elseif u < TapCue.HOP then
		return math.sin(math.pi * u / TapCue.HOP) ^ 1.2
	elseif u < TapCue.HOP + TapCue.HOP2 then
		return TapCue.SECOND * math.sin(math.pi * (u - TapCue.HOP) / TapCue.HOP2) ^ 1.2
	end
	return 0
end

-- ── What moves ─────────────────────────────────────────────────────────────────────────────────

local function pieces(of: Instance): { GuiObject }
	local out: { GuiObject } = {}
	for _, c in of:GetChildren() do
		if c:IsA("GuiObject") then
			table.insert(out, c)
		end
	end
	return out
end

local function hasLayout(g: Instance): boolean
	return g:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
end

-- A layout owns its children's Position, so a button in one stands in a see-through slot of its
-- size from now on, and moves inside that.
local function slotted(host: GuiObject): GuiObject?
	local parent = host.Parent
	if not parent or not hasLayout(parent) then
		return host
	end
	if host.AutomaticSize ~= Enum.AutomaticSize.None then
		return nil
	end
	local slot = Instance.new("Frame")
	slot.Name = host.Name
	slot.BackgroundTransparency = 1
	slot.Size = host.Size
	slot.LayoutOrder = host.LayoutOrder
	slot.ZIndex = host.ZIndex
	slot.Visible = host.Visible
	-- (Not a card of its own to raise or pop in: Ui.autoLift.)
	slot:SetAttribute("Flat", true)
	for _, c in host:GetChildren() do
		if c:IsA("UIFlexItem") or c:IsA("UISizeConstraint") then
			c.Parent = slot
		end
	end
	slot.Parent = parent
	host.Parent = slot
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.Position = UDim2.fromScale(0.5, 0.5)
	host.Size = UDim2.fromScale(1, 1)
	return host
end

-- The pieces that make up the button the eye sees: a see-through button's drawn parts; a raised
-- face's base, with its name or badge where a small see-through tile holds just them.
local function moversOf(el: GuiObject): { GuiObject }
	if el.BackgroundTransparency >= 0.95 and not hasLayout(el) and #pieces(el) > 0 then
		return pieces(el)
	end
	local host: GuiObject = el
	local base = el.Parent
	if el.Name == "Face" and base and base:IsA("GuiObject") and el.Size == UDim2.fromScale(1, 1) then
		host = base
	end
	local tile = host.Parent
	if tile and tile:IsA("Frame") and tile.BackgroundTransparency >= 0.95 and not tile.ClipsDescendants and not hasLayout(tile) then
		local a, b = tile.AbsoluteSize, host.AbsoluteSize
		if a.X <= b.X * 1.6 and a.Y <= b.Y * 1.9 then
			return pieces(tile)
		end
	end
	local own = slotted(host)
	return if own then { own } else {}
end

-- Pixels per unit of the HUD here (it's shrunk on a phone).
local function scaleOver(g: Instance): number
	local k = 1
	local p: Instance? = g
	while p and p:IsA("GuiObject") do
		local s = p:FindFirstChildOfClass("UIScale")
		k *= if s then s.Scale else 1
		p = p.Parent
	end
	return k
end

-- Pixels free over and under the button: up to the edge of the card it's on (or whatever clips
-- it) and to anything beside it in there.
local function room(movers: { GuiObject }, k: number): (number, number)
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	-- (With whatever sticks out of it: the START HERE ribbon over its card was cut by the list's edge.)
	local function add(g: GuiObject)
		if not g.Visible then
			return
		end
		local p, s = g.AbsolutePosition, g.AbsoluteSize
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X + s.X)
		y0, y1 = math.min(y0, p.Y), math.max(y1, p.Y + s.Y)
		if not g.ClipsDescendants then
			for _, c in g:GetChildren() do
				if c:IsA("GuiObject") then
					add(c)
				end
			end
		end
	end
	for _, m in movers do
		add(m)
	end
	local up, down = math.huge, math.huge
	local skip: { [Instance]: boolean } = {}
	for _, m in movers do
		skip[m] = true
	end
	local p: Instance? = movers[1].Parent
	while p and p:IsA("GuiObject") do
		for _, c in p:GetChildren() do
			if c:IsA("GuiObject") and c.Visible and not skip[c] then
				local a, s = c.AbsolutePosition, c.AbsoluteSize
				if a.X < x1 and a.X + s.X > x0 then
					if a.Y + s.Y <= y0 then
						up = math.min(up, y0 - a.Y - s.Y)
					elseif a.Y >= y1 then
						down = math.min(down, a.Y - y1)
					end
				end
			end
		end
		if p.ClipsDescendants or p.BackgroundTransparency < 0.95 then
			-- (Short of the card's own outline too.)
			up = math.min(up, y0 - p.AbsolutePosition.Y - EDGE * k)
			down = math.min(down, p.AbsolutePosition.Y + p.AbsoluteSize.Y - y1 - EDGE * k)
			break
		end
		skip[p] = true
		p = p.Parent
	end
	return up, down
end

-- ── The bounce ─────────────────────────────────────────────────────────────────────────────────

type Bounce = {
	el: GuiObject,
	button: GuiButton?,
	movers: { GuiObject },
	board: BillboardGui?,
	homes: { [GuiObject]: UDim2 },
	wrote: { [GuiObject]: UDim2 },
	from: number,
	reach: number, -- pixels, up is negative
	at: number,
}

local function begin(el: GuiObject, t: number): Bounce
	local board = el:FindFirstAncestorOfClass("BillboardGui")
	return {
		el = el,
		button = if el:IsA("GuiButton") then el else el:FindFirstChildWhichIsA("GuiButton", true),
		movers = {},
		board = board,
		homes = {},
		wrote = {},
		from = t + TapCue.WAIT,
		reach = 0,
		at = 0,
	}
end

-- Works out what moves and how far, once it's about to (and again each round: menus relayout).
local function measure(b: Bounce)
	local cam = workspace.CurrentCamera
	local want = math.clamp((if cam then cam.ViewportSize.Y else 800) * TapCue.TALL, TapCue.LEAST, TapCue.MOST)
	want = math.clamp(b.el.AbsoluteSize.Y * TapCue.SHARE, math.min(3, want), want)
	if b.board then
		-- A bubble over the town moves as a whole, over nothing.
		b.reach = -math.round(want)
		return
	end
	if #b.movers == 0 then
		b.movers = moversOf(b.el)
		for _, m in b.movers do
			if m:IsA("GuiButton") then
				-- (Its press starts from where it rests, never from mid hop.)
				UIMotion.homeOf(m)
			end
		end
	end
	if #b.movers == 0 then
		return
	end
	local k = scaleOver(b.el)
	local up, down = room(b.movers, k)
	up, down = up - OUTLINE * k, down - OUTLINE * k
	-- (A tight spot still gets a small hop: under this nobody would see it.)
	if up >= SMALL or up >= down then
		b.reach = -math.floor(math.clamp(up, SMALL, want))
	else
		b.reach = math.floor(math.clamp(down, SMALL, want))
	end
end

local function set(b: Bounce, px: number)
	b.at = px
	local board = b.board
	if board then
		board.SizeOffset = Vector2.new(0, -px / math.max(1, board.AbsoluteSize.Y))
		return
	end
	for _, m in b.movers do
		local parent = m.Parent
		if parent and parent:IsA("GuiObject") then
			-- Someone else placed it since (the HUD making room): that's its home now.
			local home = b.homes[m]
			if not home or m.Position ~= b.wrote[m] then
				home = m.Position
				b.homes[m] = home
			end
			-- (By scale: offsets are rounded, and on a phone the HUD's units aren't pixels.)
			UIMotion.place(m, home + UDim2.fromScale(0, px / math.max(1, parent.AbsoluteSize.Y)))
			b.wrote[m] = m.Position
		end
	end
end

-- A button that moves itself is moved by its own press too: not both at once.
local function pressing(b: Bounce): boolean
	return b.button ~= nil and UIMotion.held(b.button)
end

-- A bouncer keeps one button bouncing: call it every frame with the target (nil for none). The old
-- target eases back to rest. Returns how far down the target is drawn from its place, in pixels.
function TapCue.bouncer(): (el: GuiObject?, t: number) -> number
	local now: Bounce? = nil
	local leaving: { Bounce } = {}
	local last: number? = nil
	local round = -1

	local function rest(b: Bounce, dt: number): boolean
		if b.at == 0 then
			return true
		end
		if not pressing(b) or b.movers[1] ~= b.button then
			set(b, if math.abs(b.at) <= 1 then 0 else math.round(b.at * math.max(0, 1 - SETTLE * dt)))
		end
		return b.at == 0
	end

	return function(el: GuiObject?, t: number): number
		local dt = math.clamp(t - (last or t), 1 / 240, 0.1)
		last = t
		local want = if el and el.Parent and not Motion.reduced() then el else nil
		if (now and now.el) ~= want then
			if now and now.el.Parent then
				table.insert(leaving, now)
			end
			now, round = if want then begin(want, t) else nil, -1
			-- Back to one still settling: carry on with it, or its half-way spot would become its home.
			for i = #leaving, 1, -1 do
				if now and leaving[i].el == want then
					now = table.remove(leaving, i) :: Bounce
					now.from = t + TapCue.WAIT
				end
			end
		end
		for i = #leaving, 1, -1 do
			if not leaving[i].el.Parent or rest(leaving[i], dt) then
				table.remove(leaving, i)
			end
		end
		local b = now
		if not b then
			return 0
		end
		if pressing(b) then
			b.from = t + QUIET
		end
		local into = t - b.from
		if into < 0 then
			rest(b, dt)
			return b.at
		end
		local r = math.floor(into / TapCue.ROUND)
		if r ~= round and b.at == 0 then
			round = r
			measure(b)
		end
		local px = math.round(b.reach * TapCue.height(into))
		if px ~= b.at then
			set(b, px)
		end
		return b.at
	end
end

return TapCue
