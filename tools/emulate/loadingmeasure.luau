--!nocheck
-- Measures the loading screen's layout (edges, centre lines, margins) at several screen sizes and
-- prints what's off by more than a pixel: the wordmark, every car and the bar on the middle line, the
-- words on one line at the bar's ends, the street covering the screen, no car under the words or the
-- wordmark by much.
--   lune run tools/emulate/loadingmeasure.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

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
local solid = serde.decode("json", fs.readFile("tools/splash/art/street/cars.json"))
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
		day = { month = 1, day = 2 },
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
	local side = bx
	check("bar bottom margin", h - by - bh, 32 * screen.u)
	check("wordmark top margin", wy - wh / 2, 26 * screen.u)
	-- The street covers the screen at the widest of its slow move, and so at every other moment.
	local v = screen.view
	check("street covers the left", math.max(0, v.x), 0)
	check("street covers the top", math.max(0, v.y), 0)
	check("street covers the right", math.min(0, v.x + v.w - w), 0)
	check("street covers the bottom", math.min(0, v.y + v.h - h), 0)
	-- The words: on one line, the event ending at the bar's right end, clear of each other.
	local lx, ly, lw, lh = box(p.label)
	check("label starts at bar's left end", lx, bx)
	local nx, ny, nw, nh = box(p.eventName)
	local tx, ty, tw, th = box(p.eventTime)
	check("countdown ends at bar's right end", tx + tw, bx + bw)
	check("label and event on one line", ly + lh / 2, ny + nh / 2)
	check("name and countdown on one line", ny + nh / 2, ty + th / 2)
	check("name clear of the countdown", math.min(0, tx - (nx + nw)), 0)
	local ix, iy, iw, ih = box(p.eventIcon)
	check("icon level with the capitals", iy + ih / 2, ny + nh / 2 - 0.2 * p.eventName.TextSize)
	check("event clear of the label", math.min(0, ix - (lx + lw)), 0)
	if p.friends.Visible then
		local fx, fy, fw, fh = box(p.friends)
		check("friends left margin", fx, side)
		check("friends middle on top row", fy + fh / 2, wy)
		check("friends clear of wordmark", math.min(0, wx - ww / 2 - (fx + fw)), 0)
	end
	-- Every car (without its shadow): on the middle line, its roof clear of the wordmark's letters,
	-- its tyres over the words.
	for id in Images.cars do
		local at = solid[id].solid
		local mid = v.x + (at[1] + at[3] / 2) * v.w
		if math.abs(mid - cx) > 0.01 * v.w then
			check(`{id} on the middle line`, mid, cx)
		end
		local roof = v.y + at[2] * v.h
		if roof < wy + wh / 2 - 0.1 * h then
			check(`{id} clear of the wordmark`, roof, wy + wh / 2)
		end
		local tyres = v.y + (at[2] + at[4]) * v.h
		if tyres > ly + 0.5 then
			check(`{id}'s tyres clear of the words`, tyres, ly)
		end
	end
	print(`{w}x{h}`)
	print(table.concat(out, "\n"))
end
print(if bad == 0 then "all aligned" else `{bad} off`)
if bad > 0 then
	process.exit(1)
end
