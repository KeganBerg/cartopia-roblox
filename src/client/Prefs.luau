--!strict
-- The player's settings apart from sound (the web's lib/prefs.ts and game/flashing.ts): graphics,
-- the FPS counter, reduce motion and flashing, whether the flashing warning has been answered
-- (flashHide), the "Are you sure?" questions (client/Confirm) and the one-time tips already seen (Popups/Tips).
-- The web keeps them on the device; here they're kept with the account (server/Prefs), arriving
-- in the player's UiPrefs attribute and sent back on the Prefs remote a moment after a change.
--
-- What other modules read is also set where they already look:
-- - the player's Graphics attribute ("auto", "high", "saver"): TownWeather draws the phone's
--   lighter rain and snow on Saver; Saver also turns off the town's shadows and glow here, and
--   counts as a low graphics setting everywhere client/Detail is asked (fewer people, cars, props);
-- - ReduceMotion (true or false; Roblox's own Reduced Motion setting until it's picked here): the
--   menus' and buttons' animations (Motion, UIMotion), Juice's effects and the cameras' shaking;
-- - CalmFlashing: Rave Mode and the storm's lightning (Rave, TownWeather). Rave Mode's heads-up
--   sets it too; that choice is kept like the rest.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Confirm = require(script.Parent.Confirm)
local HeadTitles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadTitles")) :: any

local Prefs = {}

export type Graphics = "auto" | "high" | "saver"
export type Ui = {
	graphics: Graphics,
	fps: boolean,
	reduceMotion: boolean?,
	calmFlash: boolean?,
	flashHide: boolean,
	askLeave: boolean,
	askSell: boolean,
	tips: { string },
	-- The language picked in Settings (client/Lang); nil follows the device.
	lang: string?,
	-- Which titles show over their head, for everyone (shared/HeadTitles.clean): "all", "none" or
	-- one title's name.
	title: string,
	-- Their aura's effect drawn (false: only its name shows, for everyone; client/Auras).
	auraFx: boolean,
	-- The day (YYYY-MM-DD, UTC like store.today) Daily Rewards or the Daily Spin last opened by
	-- itself: they pop up on their own once a day, not on every rejoin (Popups/DailySpin).
	autoDay: string?,
	-- Police chases in the cities (client/Police): off, the police never chase them.
	chases: boolean,
	-- Race requests from other players (server/Duels); off, theirs are turned down for them.
	raceAsks: boolean,
	-- Other players' aura effects drawn on this screen (client/Auras).
	otherAuras: boolean,
}

local prefs: Ui = { graphics = "auto", fps = false, reduceMotion = nil, calmFlash = nil, flashHide = false, askLeave = true, askSell = true, tips = {}, lang = nil, title = "all", auraFx = true, chases = true, raceAsks = true, otherAuras = true }
-- The saved settings came in (the flashing warning waits for them, so it never flashes up for a
-- player who has answered it).
Prefs.loaded = false

local changed = Instance.new("BindableEvent")
Prefs.changed = changed.Event

local me = Players.LocalPlayer

local function deviceCalm(): boolean
	local ok, on = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and on == true
end

function Prefs.get(): Ui
	return prefs
end

-- Reduce motion and Reduce flashing as they stand: the player's pick, or the device's.
function Prefs.reduceMotion(): boolean
	if prefs.reduceMotion ~= nil then
		return prefs.reduceMotion
	end
	return deviceCalm()
end
function Prefs.calmFlash(): boolean
	if prefs.calmFlash ~= nil then
		return prefs.calmFlash
	end
	return deviceCalm()
end

local applying = false
local function apply()
	applying = true
	if me then
		me:SetAttribute("Graphics", prefs.graphics)
		-- (true or false, never nil: switched off here wins over the device's own setting.)
		me:SetAttribute("ReduceMotion", Prefs.reduceMotion())
		me:SetAttribute("CalmFlashing", Prefs.calmFlash())
		-- Their own titles change at once here; the server sets it for everyone else. (Not before
		-- the saved pick is in, or a hidden title would flash up.)
		if Prefs.loaded and me:GetAttribute(HeadTitles.ATTR) ~= prefs.title then
			me:SetAttribute(HeadTitles.ATTR, prefs.title)
		end
		local fx = if prefs.auraFx then nil else false
		if Prefs.loaded and me:GetAttribute("AuraFx") ~= fx then
			me:SetAttribute("AuraFx", fx)
		end
	end
	-- Saver: no shadows or glow (lib/prefs.ts). The glow is DayNight's bloom, which it only ever
	-- dims and brightens, so turning it off here sticks.
	local saver = prefs.graphics == "saver"
	pcall(function()
		Lighting.GlobalShadows = not saver
		local glow = Lighting:FindFirstChild("Glow")
		if glow and glow:IsA("BloomEffect") then
			glow.Enabled = not saver
		end
	end)
	Confirm.prefs.askLeave = prefs.askLeave
	Confirm.prefs.askSell = prefs.askSell
	applying = false
end

local function read(raw: any): Ui
	local t = if type(raw) == "table" then raw else {}
	local g = t.graphics
	local tips = {}
	if type(t.tips) == "table" then
		for _, id in t.tips do
			if type(id) == "string" then
				table.insert(tips, id)
			end
		end
	end
	return {
		graphics = if g == "high" or g == "saver" then g else "auto",
		fps = t.fps == true,
		reduceMotion = if type(t.reduceMotion) == "boolean" then t.reduceMotion else nil,
		calmFlash = if type(t.calmFlash) == "boolean" then t.calmFlash else nil,
		flashHide = t.flashHide == true,
		askLeave = t.askLeave ~= false,
		askSell = t.askSell ~= false,
		tips = tips,
		lang = if t.lang == "en" or t.lang == "es" or t.lang == "pt" then t.lang else nil,
		title = HeadTitles.clean(t.title),
		auraFx = t.auraFx ~= false,
		chases = t.chases ~= false,
		raceAsks = t.raceAsks ~= false,
		otherAuras = t.otherAuras ~= false,
		autoDay = if type(t.autoDay) == "string" and string.match(t.autoDay, "^%d%d%d%d%-%d%d%-%d%d$") then t.autoDay else nil,
	}
end

-- What changed before the saved settings came in: put on top of them once they do. (Nothing is sent
-- until then: a tip seen in the first seconds used to send every default with it, and the server
-- kept those over what was saved.)
local early: { [string]: any } = {}

local saving = false
local function save()
	if saving or not Prefs.loaded then
		return
	end
	saving = true
	-- (Soon after a change: the server writes it with the account a few seconds later.)
	task.delay(0.5, function()
		saving = false
		local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
		local remote = remotes and remotes:FindFirstChild("Prefs")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer({ ui = prefs })
		end
	end)
end

-- Prefs.set({ graphics = "saver" }): changes only what's given. (Prefs.reset goes back
-- to following the device for reduceMotion / calmFlash.)
function Prefs.set(patch: { [string]: any })
	local next = table.clone(prefs) :: any
	for k, v in patch do
		next[k] = v
		if not Prefs.loaded then
			early[k] = v
		end
	end
	prefs = read(next)
	apply()
	changed:Fire()
	save()
end

-- Every setting back to how it started. What isn't a setting stays: the tips seen, the flashing
-- warning put away, the day's pop-ups, and the language, so nobody lands in one they can't read.
function Prefs.reset()
	local fresh = read({ tips = prefs.tips, flashHide = prefs.flashHide, autoDay = prefs.autoDay, lang = prefs.lang })
	if not Prefs.loaded then
		for k, v in fresh :: any do
			early[k] = v
		end
	end
	prefs = fresh
	apply()
	changed:Fire()
	save()
end

-- Marks a one-time tip as seen.
function Prefs.seeTip(id: string)
	if table.find(prefs.tips, id) then
		return
	end
	local tips = table.clone(prefs.tips)
	table.insert(tips, id)
	Prefs.set({ tips = tips })
end

function Prefs.seen(id: string): boolean
	return table.find(prefs.tips, id) ~= nil
end

local function loaded()
	local raw = me and me:GetAttribute("UiPrefs")
	if raw == nil then
		return
	end
	if type(raw) ~= "string" then
		return
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if ok then
		-- Tips seen this session before the save arrived stay seen.
		local seenNow = prefs.tips
		prefs = read(data)
		local kept = false
		for _, id in seenNow do
			if not table.find(prefs.tips, id) then
				table.insert(prefs.tips, id)
				kept = true
			end
		end
		-- And anything they changed in that time.
		early.tips = nil
		if next(early) ~= nil then
			local over = table.clone(prefs) :: any
			for k, v in early do
				over[k] = v
			end
			prefs = read(over)
			early = {}
			kept = true
		end
		Prefs.loaded = true
		apply()
		changed:Fire()
		if kept then
			save()
		end
	end
end

-- Reads the UiPrefs attribute again (it does so by itself when the attribute changes).
Prefs.load = loaded

-- "Don't ask again" on an "Are you sure?" card turns its question off for good (Settings turns
-- it back on).
Confirm.onStop = function(pref: string)
	Prefs.set({ [pref] = false })
end

apply()
if me then
	loaded()
	me:GetAttributeChangedSignal("UiPrefs"):Connect(loaded)
	-- Rave Mode's heads-up flips Reduce flashing on the attribute: keep that choice.
	me:GetAttributeChangedSignal("CalmFlashing"):Connect(function()
		if applying then
			return
		end
		local on = me:GetAttribute("CalmFlashing") == true
		if on ~= Prefs.calmFlash() then
			Prefs.set({ calmFlash = on })
		end
	end)
	-- The glow may be made after this runs (DayNight makes it on its first frame).
	Lighting.ChildAdded:Connect(function(c)
		if c.Name == "Glow" then
			task.defer(apply)
		end
	end)
end

return Prefs
