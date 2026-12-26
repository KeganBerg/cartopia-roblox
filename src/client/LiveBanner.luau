--!strict
-- Live events on the client, as the web game's lib/liveEventsSync.ts and ui/LiveBanner.tsx. The
-- server (server/LiveEvents, started from the owner's admin panel) puts the live list in
-- Workspace's LiveEvents attribute; this hands it to the converted game/liveEvents.ts, which the
-- rest already follows: the town clock for night and day (clock.ts, DayNight), the sky for
-- weather (weather.ts, TownWeather), Rave Mode for rave (techno.ts, client/Rave). It also:
--   - shows a 'banner' event's message on the event tag (client/HubEvents' pill) until it ends;
--   - shows a 'season' event's season on everyone's town (client/SeasonLook.pin);
--   - shows an event's optional message once as a toast when it starts.
-- The server's times are moved onto this device's clock, as client/Rave does with RaveFrom.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local liveEvents = require(Game:WaitForChild("liveEvents")) :: any
local Js = require(Game:WaitForChild("__js")) :: any

local LiveBanner = {}

-- The game code's clock (Date.now() in the converted code: this device's).
local function nowMs(): number
	return Js.JsDate.now(Js.JsDate)
end

local function messageOf(e: any): string
	local m = type(e) == "table" and type(e.payload) == "table" and e.payload.message
	return if type(m) == "string" then string.sub(m, 1, 120) else ""
end

-- ---------- The banner ----------
-- live-banner.css pinned the message at the top of the screen until the event ended. Here it
-- shares the event tag under the top-left corner with the Hub's events (client/HubEvents' pill),
-- so a running event never covers the screen (Kegan, 2026-12-26). Its start still comes up once
-- as news (announce below).
local function show(text: string)
	if text == "" then
		return
	end
	(require(script.Parent.HubEvents) :: any).liveLine = text
end

local function hide()
	(require(script.Parent.HubEvents) :: any).liveLine = nil
end

liveEvents.registerLiveKind("banner", {
	start = function(e: any)
		show(messageOf(e))
	end,
	stop = hide,
})

-- A live rave goes through client/Rave, so the music, heads-up and countdown come with it (the
-- converted techno.ts handler would start only the lights).
local Rave = require(script.Parent.Rave) :: any
for _, kind in { "rave", "techno" } do
	liveEvents.registerLiveKind(kind, {
		start = function(e: any)
			Rave.startTest(e.from, e.to)
		end,
		stop = function()
			Rave.stop()
		end,
	})
end

-- A live season: one season's look for everyone, back to the real one when it ends.
local SeasonLook = require(script.Parent.SeasonLook) :: any
liveEvents.registerLiveKind("season", {
	start = function(e: any)
		local name = type(e.payload) == "table" and e.payload.season
		if type(name) == "string" then
			pcall(SeasonLook.pin, name)
		end
	end,
	stop = function()
		pcall(SeasonLook.pin, nil)
	end,
})

-- ---------- Start toasts ----------
local seen: { [number]: boolean } = {}
local function toast(text: string)
	-- (The world's news: its turn in the main screen's one spot, client/Notices.)
	(require(script.Parent.Notices) :: any).toast(`📢 {text}`, "news", "live")
end

-- liveEventsSync.ts announce: an event's message once, when it starts (or now, if it's on).
local function announce(list: { any }, now: number)
	for _, e in list do
		local text = messageOf(e)
		if text ~= "" and not seen[e.id] and e.from <= now and now < e.to then
			seen[e.id] = true
			toast(text)
		end
	end
end

-- ---------- Following the server ----------
local list: { any } = {}

-- The attribute's list on this device's clock.
function LiveBanner.read(json: any, skew: number): { any }
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, if type(json) == "string" then json else "[]")
	local out = {}
	if not ok or type(raw) ~= "table" then
		return out
	end
	for _, e in raw do
		if type(e) == "table" and type(e.id) == "number" and type(e.kind) == "string" and type(e.from) == "number" and type(e.to) == "number" then
			table.insert(out, { id = e.id, kind = e.kind, payload = if type(e.payload) == "table" then e.payload else {}, from = e.from + skew, to = e.to + skew })
		end
	end
	return out
end

local function skew(): number
	local ok, server = pcall(function()
		return workspace:GetServerTimeNow() * 1000
	end)
	return if ok then nowMs() - server else 0
end

local function refresh()
	list = LiveBanner.read(workspace:GetAttribute("LiveEvents"), skew())
	liveEvents.setLiveEvents(list)
	liveEvents.syncHandlers(nowMs())
	announce(list, nowMs())
end

-- For the emulator, where attribute signals never fire.
LiveBanner._refresh = refresh

local started = false
function LiveBanner.start()
	if started then
		return
	end
	started = true
	refresh()
	workspace:GetAttributeChangedSignal("LiveEvents"):Connect(refresh)
	-- Scheduled starts and ends on time (liveEventsSync.ts runs syncHandlers once a second).
	task.spawn(function()
		while true do
			task.wait(1)
			local now = nowMs()
			liveEvents.syncHandlers(now)
			announce(list, now)
		end
	end)
end

return LiveBanner
