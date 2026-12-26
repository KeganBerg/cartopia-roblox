--!nocheck
-- Measures the loading screen's layout (edges, centre lines, margins) at several screen sizes and
-- prints what's off by more than a pixel: the wordmark, car and bar on the middle line, the top
-- row's three pieces on one line, equal side margins, the bar's words at its ends.
--   lune run tools/emulate/loadingmeasure.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local folder = emu.game:GetService("ReplicatedFirst").Loading
local Images = emu.require(folder.SplashImages)
local n = 9000
local function fake(t)
	for k, v in t do
		if (k == "id" or k == "sheet") and v == 0 then
			n += 1
			t[k] = n
		elseif type(v) == "table" then
			fake(v)
		end
	end
end
fake(Images)
Images.wordmark = if Images.wordmark == 0 then 8001 else Images.wordmark
Images.glow = if Images.glow == 0 then 8002 else Images.glow
local LoadingScreen = emu.require(folder.LoadingScreen)
local HubEvents = emu.require(emu.game:GetService("ReplicatedStorage").Shared.HubEvents)
local bad = 0
for _, size in { { 1280, 720 }, { 1920, 1080 }, { 844, 390 }, { 667, 375 }, { 1024, 768 }, { 2560, 1080 } } do
	local w, h = size[1], size[2]
	local screen
	screen = LoadingScreen.new(roblox.Instance.new("Folder"), {
		isLoaded = function()
			return true
		end,
		size = roblox.Vector2.new(w, h),
		now = function()
			return 12 * 3600
		end,
		hubEvents = HubEvents,
	})
	screen:setCar("hotshot", "#d32f2f")
	screen:setFriends({ { userId = 1, name = "Mia" }, { userId = 2, name = "Leo" } })
	for _ = 1, 150 do
		screen:step(1 / 30)
	end
	local p = screen.parts
	local function box(g)
		return g.Position.X.Offset, g.Position.Y.Offset, g.Size.X.Offset, g.Size.Y.Offset
	end
	local out = {}
	local function check(what, a, b)
		-- (Lune keeps UDim offsets whole, as Roblox does: up to 1.5 pixels is rounding.)
		local ok = math.abs(a - b) <= 1.5
		if not ok then
			bad += 1
		end
		table.insert(out, string.format("  %s %-34s %8.1f vs %8.1f", if ok then "ok " else "OFF", what, a, b))
	end
	local cx = w / 2
	local wx, wy, ww, wh = box(p.wordmark)
	check("wordmark centre x", wx, cx)
	local bx, by, bw, bh = box(p.bar)
	check("bar centre x", bx + bw / 2, cx)
	local car = screen.player
	local surge = (math.sin(screen.clock * 0.55) * 0.6 + math.sin(screen.clock * 0.23 + 2) * 0.4) * 8 * screen.u
	check("car centre x (less its surge)", car.root.Position.X.Offset + car.root.Size.X.Offset / 2 - surge, cx)
	check("bar bottom margin", h - by - bh, 26 * screen.u)
	check("wordmark top margin", wy - wh / 2, 26 * screen.u)
	local ex, ey, ew, eh = box(p.event)
	check("event strip centre x", ex + ew / 2, cx)
	check("event strip as wide as the logo letters", ew, ww * 0.978)
	check("event strip under the wordmark", ey - (wy + wh / 2), 6 * screen.u)
	local nx = p.eventName.Position.X.Offset
	check("strip name and time on one line", p.eventName.Position.Y.Offset + p.eventName.Size.Y.Offset / 2, p.eventTime.Position.Y.Offset + p.eventTime.Size.Y.Offset / 2)
	check("strip time ends at its right padding", ew - (p.eventTime.Position.X.Offset + p.eventTime.Size.X.Offset), p.eventIcon.Position.X.Offset)
	check("event icon middle on the strip's middle", p.eventIcon.Position.Y.Offset + p.eventIcon.Size.Y.Offset / 2, eh / 2)
	check("strip name clear of time", math.min(0, p.eventTime.Position.X.Offset - (nx + p.eventName.Size.X.Offset)), 0)
	if p.friends.Visible then
		local fx, fy, fw, fh = box(p.friends)
		check("friends left margin", fx, 26 * screen.u)
		check("friends middle on top row", fy + fh / 2, wy)
		check("friends clear of wordmark", math.min(0, wx - ww / 2 - (fx + fw)), 0)
	end
	check("strip clear of the car", math.min(0, car.root.Position.Y.Offset - (ey + eh)), 0)
	local lx, ly, lw, lh = box(p.label)
	check("label starts at bar's left end", lx, bx)
	local px, py, pw, ph = box(p.percent)
	check("percent ends at bar's right end", px + pw, bx + bw)
	check("label and percent on one line", ly + lh, py + ph)
	local ground = car.root.Position.Y.Offset + (car.info.wheels[1].cy + car.info.r) * car.scale
	check("car wheels on the near lane", ground, screen.road.near)
	check("car clear of the bar's words", math.min(0, ly - ground), 0)
	print(`{w}x{h}`)
	print(table.concat(out, "\n"))
end
print(if bad == 0 then "all aligned" else `{bad} off`)
if bad > 0 then
	process.exit(1)
end
