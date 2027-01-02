--!nocheck
-- Films the loading screen (ReplicatedFirst.Loading.LoadingScreen) frame by frame: writes
-- build/film/0001.json ... for render.mjs, every picture loaded. W, H (1280x720), FPS (20),
-- START (seconds skipped first), FRAMES (40), GO (seconds in when the last move in starts, as finish()).
--
--   node tools/splash/build.mjs <web repo> && rojo build -o build/place.rbxl
--   FRAMES=120 GO=5 lune run tools/emulate/loadingfilm.luau build/place.rbxl [car] [#paint]
--   for f in build/film/*.json; do node tools/emulate/render.mjs <web repo> build/empty.json ${f%.json}.png $f; done

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local Gui = require("./gui")
local roblox = require("@lune/roblox")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local car, paint, at = process.args[2] or "hotshot", process.args[3] or "#d32f2f", tonumber(process.args[4]) or 2.5
local mode = process.args[5]
local folder = emu.game:GetService("ReplicatedFirst").Loading
-- Pretend every picture is uploaded and downloaded.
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
if Images.wordmark == 0 then
	Images.wordmark = 8001
end
if Images.glow == 0 then
	Images.glow = 8002
end
local LoadingScreen = emu.require(folder.LoadingScreen)
fs.writeFile("build/empty.json", "{\"parts\": []}")
local HubEvents = emu.require(emu.game:GetService("ReplicatedStorage").Shared.HubEvents)
local at_ = process.env.AT
local now = 12 * 3600 + 7 * 60 + 20
if at_ then
	local hh, mm = string.match(at_, "(%d+):(%d+)")
	now = tonumber(hh) * 3600 + tonumber(mm) * 60
end
local friends = {}
for i = 1, tonumber(process.env.FRIENDS or "3") do
	table.insert(friends, { userId = i, name = ({ "Mia", "Leo", "Zara", "Kai" })[i] or "Sam" })
end
local size = { "wide", tonumber(process.env.W or "1280"), tonumber(process.env.H or "720") }
local screen
screen = LoadingScreen.new(roblox.Instance.new("Folder"), {
	isLoaded = function()
		return true
	end,
	size = roblox.Vector2.new(size[2], size[3]),
	now = function()
		return now + screen.clock
	end,
	hubEvents = HubEvents,
	day = { month = 1, day = 2 },
})
screen:setCar(car, paint)
screen:setFriends(friends)
local FPS = tonumber(process.env.FPS or "20")
local frames = tonumber(process.env.FRAMES or "40")
local start = tonumber(process.env.START or "0")
local i = 0
for f = 1, math.floor((start + frames / FPS) * FPS) do
	if not screen.goSince then
		screen:set("Loading your town…", math.min(0.98, f / FPS / 6))
	end
	if process.env.GO and f / FPS >= tonumber(process.env.GO) and not screen.goSince then
		screen.goSince = screen.clock
		screen:set("Let's go!", 1)
	end
	screen:step(1 / FPS)
	if f / FPS > start then
		i += 1
		fs.writeFile(`build/film/{string.format("%04d", i)}.json`, serde.encode("json", { nodes = Gui.dump(screen.gui, size[2], size[3]), bubbles = {} }))
	end
end
print("frames", i)
