--!nocheck
-- Measures every menu, tab and pop-up card as Roblox really lays it out (real fonts, TextScaled,
-- UIScale on phones, pictures), for tools/check/alignfit.mjs and tools/check/textfit.mjs. The
-- emulator (tools/emulate) can't do TextScaled, wrapping or Roblox's own text layout, so a check
-- that passes there can still look wrong in the game: this is the same check, on the real thing.
--
-- Not part of the game. For a Studio play test of a local build only:
--   1. Put this LocalScript in StarterPlayer.StarterPlayerScripts of the test place (not the live
--      place), Play Solo (laptop size), and again with the Device emulator on a phone held sideways.
--   2. Once the town has loaded it opens each menu in MENUS in turn, waits for it to settle, and
--      prints its screen as JSON in chunks to the Output (and Studio's log file):
--        MENUAUDIT <shot> <i>/<n> <chunk>          one chunk of a screen
--        MENUAUDIT-DONE <count>
--      tools/studio/menuaudit-collect.mjs <log file> <out dir> puts the chunks back together as
--      <out dir>/shot-st-<size>-m-<menu>-gui.json (same shape as tools/emulate/gui.luau's dumps).
--   3. node tools/check/alignfit.mjs <out dir>/*-gui.json  (and textfit.mjs)
--
-- Player attribute MenuAuditList="a,b,c" (set before Play in the test copy, or edit MENUS) limits
-- which menus; MenuAuditDwell=<seconds> sets how long each stays up (default 2.5, so a screenshot
-- can be taken while "MENUAUDIT-SHOW <menu>" is the last line of the Output).

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

-- Seconds each menu stays up after it's measured (time for a screenshot).
local DWELL = 3

-- Same list as tools/check/textfit.mjs MENUS (name, name:page, name@Tab).
local MENUS = {
	"advent", "arcade", "bank", "bank@Gem Shop", "bank@Boosts", "bank@Luck", "bank@Gems", "bank@Cars",
	"cars", "cars@For Sale", "cars@Rivals", "cars@Collection", "cars@Call Cards", "cars@Crates", "cars@Flair",
	"codes", "crates", "events", "events@This Month", "events@My Trophies", "flat",
	"friends", "friends@Crew", "friends@Meet", "friends@Top Towns", "friends@Leaderboards",
	"garage", "goals", "goals@Daily", "goals@Weekly", "inventory", "keys", "login", "race", "race:hub", "rescue",
	"roll", "roll@Skins", "roll@Auras", "season", "shop", "showroom", "trade", "welcome",
	"menu", "menu@Settings", "menu@Account", "menu@Help", "store", "deals", "mycars",
	"invites", "gifts", "carpacks", "homes", "homes@VISIT", "daily", "business",
}

local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Hud = require(client:WaitForChild("Hud"))
local Ui = require(client:WaitForChild("Ui"))
local gui = player:WaitForChild("PlayerGui")

local function enumName(e)
	return tostring(e):match("%.(%w+)$")
end
local WEIGHTS = { Thin = 100, ExtraLight = 200, Light = 300, Regular = 400, Medium = 500, SemiBold = 600, Bold = 700, ExtraBold = 800, Heavy = 900 }
local function r1(v)
	return math.floor(v * 10 + 0.5) / 10
end
local function child(g, cls)
	return g:FindFirstChildOfClass(cls)
end

-- One object as tools/emulate/gui.luau dumps it, from Roblox's own layout (Absolute*, TextBounds).
local function node(g, k)
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	local n = { abs = { r1(p.X), r1(p.Y), r1(s.X), r1(s.Y) }, visible = g.Visible, name = g.Name, children = {} }
	-- (Defaults left out: the log has to carry every screen.)
	if g.ZIndex ~= 1 then
		n.z = g.ZIndex
	end
	if g.Rotation ~= 0 then
		n.rot = g.Rotation
	end
	if k ~= 1 then
		n.k = k
	end
	n.bgT = g.BackgroundTransparency
	if n.bgT < 1 then
		n.bg = g.BackgroundColor3:ToHex()
	end
	local corner = child(g, "UICorner")
	if corner then
		n.corner = r1((corner.CornerRadius.Offset + corner.CornerRadius.Scale * math.min(s.X, s.Y)) * k)
	end
	local grad = child(g, "UIGradient")
	if grad and grad.Enabled then
		local tk = grad.Transparency.Keypoints
		n.grad = { t0 = tk[1].Value, t1 = tk[#tk].Value, rot = grad.Rotation, stops = {} }
	end
	for _, st in g:GetChildren() do
		if st:IsA("UIStroke") and st.Enabled then
			local info = { st.Thickness * k, st.Color:ToHex(), st.Transparency }
			if enumName(st.ApplyStrokeMode) == "Border" then
				n.stroke = info
			else
				n.textStroke = info
			end
		end
	end
	local lay = child(g, "UIListLayout") or child(g, "UIGridLayout")
	if lay then
		n.lay = { kind = if lay:IsA("UIGridLayout") then "Grid" else enumName(lay.FillDirection), h = enumName(lay.HorizontalAlignment), v = enumName(lay.VerticalAlignment) }
	end
	if g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox") then
		n.text = if g.RichText then (g.ContentText) else g.Text
		if g:IsA("TextBox") and g.Text == "" then
			n.text = g.PlaceholderText
		end
		n.textT = g.TextTransparency
		-- TextBounds is the real drawn size; the size Roblox picked for TextScaled is the bounds'
		-- line height over the face's line box, which textfit works out itself, so keep the set size.
		n.textSize = g.TextSize * k
		-- (TextBounds is in screen pixels already, UIScale and all, unlike TextSize.)
		n.tb = { r1(g.TextBounds.X), r1(g.TextBounds.Y) }
		n.xAlign = enumName(g.TextXAlignment)
		n.yAlign = enumName(g.TextYAlignment)
		n.wrapped = g.TextWrapped
		if g.TextTruncate ~= Enum.TextTruncate.None then
			n.trunc = true
		end
		local f = g.FontFace
		n.font = f.Family:match("families/(%w+)%.json") or "FredokaOne"
		n.weight = WEIGHTS[enumName(f.Weight)] or 400
		if g.TextScaled then
			n.scaled = true
			local lim = child(g, "UITextSizeConstraint")
			if lim then
				n.textMax, n.textMin = lim.MaxTextSize * k, lim.MinTextSize * k
			end
		end
		local tp = child(g, "UIPadding")
		if tp then
			n.textPad = { tp.PaddingLeft.Offset * k, tp.PaddingRight.Offset * k, tp.PaddingTop.Offset * k, tp.PaddingBottom.Offset * k }
		end
		n.textColor = g.TextColor3:ToHex()
	end
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and g.ImageTransparency < 1 and g.Image ~= "" then
		n.picture = true
	end
	if g:IsA("ViewportFrame") then
		n.viewport = { scene = g.BackgroundTransparency < 1 }
	end
	if g.ClipsDescendants or g:IsA("ScrollingFrame") or g:IsA("CanvasGroup") then
		n.clip = true
		n.scroll = g:IsA("ScrollingFrame") or nil
	end
	return n
end

local function walk(g, k)
	local sc = child(g, "UIScale")
	local kk = if sc then k * sc.Scale else k
	local n = node(g, kk)
	if not g.Visible then
		return nil -- hidden branches aren't seen
	end
	for _, c in g:GetChildren() do
		if c:IsA("GuiObject") then
			local cn = walk(c, kk)
			if cn then
				table.insert(n.children, cn)
			end
		end
	end
	return n
end

local function dump()
	local out = {}
	for _, sg in gui:GetChildren() do
		if sg:IsA("ScreenGui") and sg.Enabled then
			local sc = child(sg, "UIScale")
			local k = if sc then sc.Scale else 1
			for _, c in sg:GetChildren() do
				if c:IsA("GuiObject") then
					local cn = walk(c, k)
					if cn then
						table.insert(out, cn)
					end
				end
			end
		end
	end
	return { nodes = out, bubbles = {}, studio = true }
end

local function emit(shot, data)
	local json = HttpService:JSONEncode(data)
	-- (Studio's log cuts a printed line at about 1,000 characters.)
	local CH = 820
	local n = math.ceil(#json / CH)
	for i = 1, n do
		print(`MENUAUDIT {shot} {i}/{n} {string.sub(json, (i - 1) * CH + 1, i * CH)}`)
		if i % 40 == 0 then
			task.wait()
		end
	end
end

-- The button behind a tab, page button or tile whose words start with `tap`, and its action.
local tapWords
function tapWords(tap, within)
	-- (In the open menu first: "Cars" is a HUD button as well as a Store tab.)
	local open = gui:FindFirstChild("Panel", true)
	if not within and open and tapWords(tap, open) then
		return true
	end
	for _, d in (within or gui):GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible and string.find(string.lower(d.Text), string.lower(tap), 1, true) then
			local b = if d:IsA("GuiButton") then d else d:FindFirstAncestorWhichIsA("GuiButton")
			while b do
				local fn = Ui.actionOf and Ui.actionOf(b)
				if fn then
					fn()
					return true
				end
				b = b.Parent and b.Parent:FindFirstAncestorWhichIsA("GuiButton")
			end
		end
	end
	return false
end

-- What a fresh player or a test build puts over every menu: the Flashing Lights warning, pop-up
-- cards, the tutorial, and the load-time box (JOIN, PLACE, TOWN ...). Hidden for the pictures; each
-- one hidden is printed, so a new kind of cover shows up in the log.
local COVERS = { FlashWarning = true, Popup = true, Tutorial = true, Toasts = true }
local function clearCovers()
	for _, d in gui:GetDescendants() do
		local cover: Instance? = nil
		if COVERS[d.Name] and d:IsA("GuiObject") then
			cover = d
		elseif d:IsA("TextLabel") and string.upper(d.Text) == "DOWNLOAD" and d.Parent and d.Parent.Parent and d.Parent.Parent:IsA("GuiObject") then
			cover = d.Parent.Parent
		end
		if cover and (cover :: any).Visible then
			(cover :: any).Visible = false
			print(`MENUAUDIT-HID {cover:GetFullName()}`)
		end
	end
end

task.spawn(function()
	-- The town loaded and the HUD up (not the plot picker or the loading screen).
	repeat
		task.wait(1)
	until Hud.open and player:GetAttribute("NeedsPlot") ~= true and gui:FindFirstChild("Loading") == nil
	task.wait(8)
	local list = MENUS
	local only = player:GetAttribute("MenuAuditList")
	if only then
		list = string.split(only, ",")
	end
	local dwell = player:GetAttribute("MenuAuditDwell") or DWELL
	local cam = workspace.CurrentCamera
	local size = if cam.ViewportSize.X < 1000 or cam.ViewportSize.Y < 500 then "p" else "l"
	print(`MENUAUDIT-START {size} {math.floor(cam.ViewportSize.X)}x{math.floor(cam.ViewportSize.Y)} {#list} screens`)
	clearCovers()
	emit(`{size}-m-hud`, dump())
	local count = 1
	for _, spec in list do
		local name, tap = string.match(spec, "^([^@]+)@?(.*)$")
		local panel, arg = string.match(name, "^([^:]+):?(.*)$")
		if Hud.close then
			pcall(Hud.close)
		end
		clearCovers()
		task.wait(0.4)
		local ok, err = pcall(Hud.open, panel, if arg ~= "" then arg else nil)
		if not ok then
			print(`MENUAUDIT-FAIL {spec} {err}`)
			continue
		end
		task.wait(1.2)
		if tap ~= "" and not tapWords(tap) then
			print(`MENUAUDIT-FAIL {spec} no "{tap}" to tap`)
		end
		task.wait(1.2)
		clearCovers()
		local shot = `{size}-m-{string.gsub(string.gsub(spec, "@", "-"), ":", "-")}`
		-- (SHOW first, then the menu stays still for `dwell` s for a screenshot, then it's measured.)
		print(`MENUAUDIT-SHOW {shot}`)
		task.wait(dwell)
		emit(shot, dump())
		print(`MENUAUDIT-NEXT {shot}`)
		count += 1
	end
	if Hud.close then
		pcall(Hud.close)
	end
	print(`MENUAUDIT-DONE {count}`)
end)
