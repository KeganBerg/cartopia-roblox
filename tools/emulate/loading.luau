--!nocheck
-- Builds the loading screen (ReplicatedFirst.Loading.LoadingScreen) as it looks a few seconds in,
-- on a laptop, a phone on its side and a tall screen, and writes its layout for render.mjs, which
-- draws the pictures from build/splash (run tools/splash/build.mjs first). FRIENDS=n shows n
-- friends playing; the clock is 12:07:20 UTC (the Grand Prix 12:40 away) unless AT=hh:mm.
--
--   node tools/splash/build.mjs <web repo> && rojo build -o build/place.rbxl
--   lune run tools/emulate/loading.luau build/place.rbxl [car] [#paint] [seconds] [standin|go]
-- GARAGE=civic=#1565c0,miata=#ffb300 parks those along the kerb; DAY=12-24 shows that day's street.
-- "standin" draws it before any picture has downloaded; "late" with the pictures arriving after
-- the layout has settled; "go" half way through the last move in.
--   node tools/emulate/render.mjs <web repo> build/empty.json out.png build/loading-wide-gui.json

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
local garage = {}
for id, colour in string.gmatch(process.env.GARAGE or "", "([%w_]+)=([^,]*)") do
	table.insert(garage, { model = id, paint = colour })
end
for _, size in { { "wide", 1280, 720 }, { "phone", 844, 390 }, { "tall", 390, 844 }, { "ipad", 1024, 768 } } do
	local screen
	screen = LoadingScreen.new(roblox.Instance.new("Folder"), {
		isLoaded = function()
			if mode == "late" then
				return screen.clock > 3
			end
			return mode ~= "standin"
		end,
		size = roblox.Vector2.new(size[2], size[3]),
		now = function()
			return now + screen.clock
		end,
		hubEvents = HubEvents,
		day = { month = tonumber(string.match(process.env.DAY or "1-2", "^%d+")), day = tonumber(string.match(process.env.DAY or "1-2", "%d+$")) },
	})
	screen:setCar(car, paint)
	screen:setGarage(garage)
	if #friends > 0 then
		screen:setFriends(friends)
	end
	screen:set("Loading your town…", 0.45)
	for _ = 1, math.floor(at * 30) do
		screen:step(1 / 30)
	end
	if mode == "go" then
		screen.goSince = screen.clock
		for _ = 1, 12 do
			screen:step(1 / 30)
		end
	end
	fs.writeFile(`build/loading-{size[1]}-gui.json`, serde.encode("json", { nodes = Gui.dump(screen.gui, size[2], size[3]), bubbles = {} }))
end
print("wrote build/loading-*-gui.json")
