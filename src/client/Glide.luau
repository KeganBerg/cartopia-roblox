--!strict
-- Reward motion that glides (Kegan, 2026-12-28: "Coin animation should be buttery smooth 60 fps").
-- Roblox rounds a position in pixels to whole ones and draws a square-on picture at whole pixels, so
-- a slow bob or a coin easing to a stop moved in little jumps. A position given as a share of its
-- parent isn't rounded, and a picture turned a hair is drawn between pixels.
--
--   Glide.put(pic, x, y, size)                     -- place a picture at x, y in a parent `size` big
--   Glide.fly(el, size, from, pop, to, delay, done) -- one reward's flight to its counter
--   Glide.count(label, value, delay, opts)          -- a number counting up, its digits staying put

local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local UIMotion = require(script.Parent.UIMotion)

local Glide = {}

-- Too small a turn to see, enough to be drawn between pixels.
Glide.TILT = 0.01

function Glide.put(g: GuiObject, x: number, y: number, size: Vector2)
	g.Position = UDim2.fromScale(x / math.max(1, size.X), y / math.max(1, size.Y))
	if g.Rotation == 0 and not g:IsA("TextLabel") then
		g.Rotation = Glide.TILT
	end
end

-- ── Flights ───────────────────────────────────────────────────────────────────────────────────

-- How long a flight takes, popping out and all.
Glide.FLIGHT = 1.05
local POP = 0.42 -- share of the flight the pop out of the source takes
local AWAY = 0.12 -- share of it gone when the counter starts to pull

-- Where a reward is, k (0..1) of the way through: it pops out in a little fountain and is drawn away
-- to the counter and eases into it, in one unbroken curve. (It used to stop dead between the two, and
-- to speed up all the way: 68 pixels between the last frames, which reads as a jump.)
function Glide.path(from: Vector2, pop: Vector2, to: Vector2, k: number): Vector2
	local out = 1 - (1 - math.clamp(k / POP, 0, 1)) ^ 3
	local u = math.clamp((k - AWAY) / (1 - AWAY), 0, 1)
	local pull = u * u * (3 - 2 * u)
	return (from + (pop - from) * out):Lerp(to, pull)
end

type Flight = { el: GuiObject, size: Vector2, from: Vector2, pop: Vector2, to: Vector2, t: number, done: (() -> ())? }
local flights: { Flight } = {}
local conn: RBXScriptConnection? = nil

-- Moves every flight on by dt seconds.
function Glide.advance(dt: number)
	local i = 1
	while i <= #flights do
		local f = flights[i]
		f.t += dt
		local k = f.t / Glide.FLIGHT
		if k >= 1 or not f.el.Parent then
			flights[i] = flights[#flights]
			flights[#flights] = nil
			f.el:Destroy()
			if f.done then
				task.spawn(f.done)
			end
			continue
		end
		f.el.Visible = k >= 0
		if k >= 0 then
			local p = Glide.path(f.from, f.pop, f.to, k)
			Glide.put(f.el, p.X, p.Y, f.size)
		end
		i += 1
	end
	if #flights == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

-- el (centred on its anchor, in a layer `size` big) flies from `from`, out to `pop`, to `to`, all in the
-- layer's units, `delay` seconds from now; then it's destroyed and done() runs.
function Glide.fly(el: GuiObject, size: Vector2, from: Vector2, pop: Vector2, to: Vector2, delay: number, done: (() -> ())?)
	el.Visible = delay <= 0
	Glide.put(el, from.X, from.Y, size)
	table.insert(flights, { el = el, size = size, from = from, pop = pop, to = to, t = -delay, done = done })
	if not conn then
		-- (A slow frame carries on from where it was, never a leap.)
		conn = RunService.RenderStepped:Connect(function(dt)
			Glide.advance(math.min(dt, 1 / 20))
		end)
	end
end

-- ── Numbers ───────────────────────────────────────────────────────────────────────────────────

-- A centred number shuffled sideways at every new digit: held to where its final text starts, only
-- the digits change.
local function hold(label: TextLabel, final: string)
	if label.TextXAlignment ~= Enum.TextXAlignment.Center or label:FindFirstChild("Face") or label:FindFirstChildOfClass("UIPadding") then
		return
	end
	-- (pcall: the preview emulator has no TextBounds.)
	local ok, share = pcall(function()
		local was = label.Text
		label.Text = final
		local w = label.TextBounds.X
		label.Text = was
		return w / label.AbsoluteSize.X
	end)
	if ok and share > 0 and share < 1 then
		Ui.new("UIPadding", { Name = "CountHold", PaddingLeft = UDim.new((1 - share) / 2, 0), Parent = label })
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
end
Glide.hold = hold

export type CountOpts = { time: number?, prefix: string?, landed: (() -> ())? }

-- Counts label up from 0 to value after `delay` seconds, easing out, and lights it as it lands.
function Glide.count(label: TextLabel, value: number, delay: number, opts: CountOpts?)
	local o = opts or {} :: CountOpts
	local pre = o.prefix or ""
	local final = pre .. Ui.commas(value)
	Ui.setText(label, final)
	if not Motion.live() or value <= 0 then
		return
	end
	Ui.setText(label, pre .. "0")
	local time = o.time or 0.9
	local held, landed = false, false
	Motion.loop(label, function(t: number)
		if landed or t < delay then
			return
		end
		if not held then
			held = true
			hold(label, final)
		end
		local k = math.clamp((t - delay) / time, 0, 1)
		Ui.setText(label, pre .. Ui.commas(math.floor(value * (1 - (1 - k) ^ 4) + 0.5)))
		if k >= 1 then
			landed = true
			UIMotion.bump(label)
			if o.landed then
				o.landed()
			end
		end
	end)
end

return Glide
