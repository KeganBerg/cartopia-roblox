--!strict
-- Words and buttons that arrive as part of a scene: they glide up into place at full size while they
-- fade in. (Kegan 2026-12-28: "the text comes in to choppy, make it elegantly appear with the
-- animation sequence". Growing text through a UIScale steps it from one whole letter size to the
-- next, and a slide in whole pixels stutters as it slows down.)
--
-- Every piece is placed from the time alone, on whatever clock its scene runs on, so it keeps step
-- with the scene, and a menu drawn again halfway through carries on where it was.
--
--   local item = Arrive.new(label, { delay = 0.12, dy = 26, span = 90 })
--   item:pose(seconds since the prize landed, 1)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ease = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrateMotion"))

local Arrive = {}
Arrive.__index = Arrive

export type Opts = {
	delay: number?, -- seconds on its clock before it starts
	len: number?, -- how long it takes
	dy: number?, -- how far below its place it starts (pixels)
	span: number?, -- its parent's height (pixels): it moves by a share of that, never in whole pixels
	solid: boolean?, -- only glides, no fade (a big card coming up from under the screen)
}
type Faded = { inst: Instance, prop: string, base: number, edge: boolean }
export type Item = typeof(setmetatable({} :: {
	gui: GuiObject,
	delay: number,
	len: number,
	dy: number,
	span: number,
	solid: boolean,
	at: UDim2,
	turn: number,
	faded: { Faded }?,
	alpha: number,
	glide: number,
}, Arrive))

function Arrive.new(gui: GuiObject, opts: Opts?): Item
	local o: Opts = opts or {}
	return setmetatable({
		gui = gui,
		delay = o.delay or 0,
		len = o.len or 0.55,
		dy = o.dy or 0,
		span = math.max(1, o.span or 1),
		solid = o.solid == true,
		at = gui.Position,
		turn = gui.Rotation,
		faded = nil,
		alpha = -1,
		glide = -1,
	}, Arrive)
end

-- Everything see-through-able on it, and how see-through each is once it's there.
local function collect(root: Instance): { Faded }
	local list: { Faded } = {}
	local function add(inst: Instance, prop: string, edge: boolean?)
		local base = (inst :: any)[prop]
		if base < 1 then
			table.insert(list, { inst = inst, prop = prop, base = base, edge = edge == true })
		end
	end
	local function walk(g: Instance)
		if g:IsA("CanvasGroup") then
			add(g, "GroupTransparency")
			return
		elseif g:IsA("GuiObject") then
			add(g, "BackgroundTransparency")
			if g:IsA("TextLabel") or g:IsA("TextButton") then
				add(g, "TextTransparency")
			elseif g:IsA("ImageLabel") or g:IsA("ImageButton") or g:IsA("ViewportFrame") then
				add(g, "ImageTransparency")
			end
		elseif g:IsA("UIStroke") then
			local up = g.Parent
			add(g, "Transparency", up ~= nil and (up:IsA("TextLabel") or up:IsA("TextButton")))
		end
		for _, c in g:GetChildren() do
			walk(c)
		end
	end
	walk(root)
	return list
end

-- Where it is `t` seconds into its clock; `keep` (1 to 0) fades it away again.
function Arrive.pose(self: Item, t: number, keep: number?)
	local e = Ease.arrive(t - self.delay, self.len)
	local alpha = (if self.solid then (if e.alpha > 0 then 1 else 0) else e.alpha) * (keep or 1)
	if alpha == self.alpha and e.glide == self.glide then
		return
	end
	local g = self.gui
	g.Visible = alpha > 0
	if self.dy ~= 0 and e.glide ~= self.glide then
		local moving = e.glide > 0
		g.Position = if moving then self.at + UDim2.fromScale(0, self.dy * e.glide / self.span) else self.at
		-- (Roblox lines upright things up with whole pixels; the slightest turn lets them glide.)
		g.Rotation = if moving and self.turn == 0 and not self.solid then 0.01 else self.turn
	end
	if alpha ~= self.alpha and not self.solid then
		local list = self.faded
		if not list then
			list = collect(g)
			self.faded = list
		end
		for _, f in list :: { Faded } do
			-- (A letter's outline waits for the letter to be half there: sooner, it shows dark through it.)
			local late = math.max(0, alpha * 2 - 1)
			local a = if f.edge then late * late * (3 - 2 * late) else alpha
			;(f.inst :: any)[f.prop] = 1 - (1 - f.base) * a
		end
	end
	self.alpha, self.glide = alpha, e.glide
end

return Arrive
