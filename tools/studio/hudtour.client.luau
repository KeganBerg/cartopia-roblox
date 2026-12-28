--!nocheck
-- The main screen's Studio check (built by hudbuild.py). A TEST BUILD tag shows the whole time.
-- Once the town is drawn it runs "all" by itself. Set on the player, from the client:
--   HuRun  "all"            town, the new pages, walking, driving, a race, then a police chase
--          "town" | "walk" | "drive" | "racing" | "chase"   one of them
--          "open:<menu>"    opens a menu: rewards, goals:quests, cars:shop, map, race ...
--          "tap:<name>"     presses the button of that name, or with those words on it, as a tap does
--          "check"          checks the screen as it is
--          "shut"           closes the open menu
-- Each one prints, once it has settled:
--   HUBTN <state> <button> x y w h ok|COVERED by <what>|OFF SCREEN     every button that shows
--   HUHIT <state> <button> x <button>                                  two buttons that touch
--   HUPRESS <state> <button> opened <page>                             what a press brought up
--   HUSHOW <state> <screen size> buttons=<n> bad=<n>                   it now holds still for a picture
if not game:GetService("RunService"):IsStudio() then
	return
end
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Hud = require(Client:WaitForChild("Hud"))
local Ui = require(Client:WaitForChild("Ui"))
local TownCamera = require(Client:WaitForChild("TownCamera"))
local Warp = require(Client:WaitForChild("Popups"):WaitForChild("Warp"))
local HOLD = 4

local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
tag.Parent = gui

local function shown(g)
	while g and not g:IsA("LayerCollector") do
		if g:IsA("GuiObject") and not g.Visible then
			return false
		end
		g = g.Parent
	end
	return g ~= nil and g.Enabled
end
-- (ASCII only: Studio's tools choke on a cut emoji.)
local function plain(s)
	return (string.gsub(string.gsub(s, "[^\32-\126]", ""), "^%s+", ""))
end
local function nameOf(b)
	local t = if b:IsA("TextButton") and plain(b.Text) ~= "" then b else nil
	if not t then
		for _, d in b:GetDescendants() do
			if d:IsA("TextLabel") and d.Visible and plain(d.Text) ~= "" then
				t = d
				break
			end
		end
	end
	local up = b.Parent
	return string.sub(`{up and up.Name or ""}/{b.Name}{if t then "'" .. string.sub(plain(t.Text), 1, 18) .. "'" else ""}`, 1, 70)
end
local function check(state)
	local screen = workspace.CurrentCamera.ViewportSize
	local list, bad = {}, 0
	for _, b in gui:GetDescendants() do
		if b:IsA("GuiButton") and Ui.actionOf(b) and shown(b) and b.AbsoluteSize.X > 4 and b.AbsoluteSize.X < screen.X * 0.8 then
			-- (AbsolutePosition starts under Roblox's top bar, also on a layer that goes behind it.)
			local p, s = b.AbsolutePosition + game:GetService("GuiService"):GetGuiInset(), b.AbsoluteSize
			local mid = b.AbsolutePosition + s / 2
			-- (Clipped away in a scrolling list: not on the screen.)
			local clip = b:FindFirstAncestorWhichIsA("ScrollingFrame")
			if clip and (mid.Y < clip.AbsolutePosition.Y or mid.Y > clip.AbsolutePosition.Y + clip.AbsoluteSize.Y or mid.X < clip.AbsolutePosition.X or mid.X > clip.AbsolutePosition.X + clip.AbsoluteSize.X) then
				continue
			end
			local say = "ok"
			for _, o in gui:GetGuiObjectsAtPosition(mid.X, mid.Y) do
				if o == b or o:IsDescendantOf(b) then
					break
				elseif o.Active or o:IsA("GuiButton") then
					say = "COVERED by " .. nameOf(o)
					break
				end
			end
			if p.X < -1 or p.Y < -1 or p.X + s.X > screen.X + 1 or p.Y + s.Y > screen.Y + 1 then
				say = "OFF SCREEN"
			end
			bad += if say == "ok" then 0 else 1
			print(string.format("HUBTN %s %s %d %d %d %d %s", state, nameOf(b), p.X, p.Y, s.X, s.Y, say))
			if say == "ok" then
				table.insert(list, { b = b, p = p, s = s })
			end
		end
	end
	for i, a in list do
		for j = i + 1, #list do
			local c = list[j]
			if not c.b:IsDescendantOf(a.b) and not a.b:IsDescendantOf(c.b) and a.p.X < c.p.X + c.s.X - 1 and c.p.X < a.p.X + a.s.X - 1 and a.p.Y < c.p.Y + c.s.Y - 1 and c.p.Y < a.p.Y + a.s.Y - 1 then
				bad += 1
				print("HUHIT", state, nameOf(a.b), "x", nameOf(c.b))
			end
		end
	end
	print(string.format("HUSHOW %s %dx%d buttons=%d bad=%d", state, screen.X, screen.Y, #list, bad))
end

local function tap(want, within)
	want = string.lower(want)
	for _, exact in { true, false } do
		for _, b in (within or gui):GetDescendants() do
			if b:IsA("GuiButton") and Ui.actionOf(b) and shown(b) then
				local n = string.lower(nameOf(b))
				local up = b
				for _ = 1, if exact then 3 else 0 do
					if string.lower(up.Name) == want then
						break
					end
					up = up.Parent or up
				end
				if (exact and string.lower(up.Name) == want) or (not exact and string.find(n, want, 1, true)) then
					print("HUTAP", nameOf(b))
					Ui.actionOf(b)()
					return
				end
			end
		end
	end
	print("HUTAP no button called", want)
end
local function mapUp()
	return gui:FindFirstChild("WorldMap", true) ~= nil
end
local function shut()
	if mapUp() then
		Warp.map()
	end
	pcall(Hud.close)
	task.wait(0.6)
end
local function open(name)
	shut()
	if name == "map" then
		Warp.map({ zoom = 1 })
	else
		local panel, arg = string.match(name, "^([^:]+):?(.*)$")
		Hud.open(panel, if arg ~= "" then arg else nil)
	end
	task.wait(1.6)
	check(name)
end
-- Presses each button of a state and says which page came up (each one was checked to be on top).
local function press(state, names)
	local rootGui = gui:FindFirstChild("Dock", true).Parent
	for _, n in names do
		shut()
		tap(n)
		task.wait(1.2)
		print("HUPRESS", state, n, "opened", if mapUp() then "map" else tostring(rootGui:GetAttribute("MenuName")))
	end
	shut()
end
local put = game:GetService("ReplicatedStorage"):WaitForChild("CkPut", 30)
local function world(car)
	shut()
	TownCamera.setWalking(true, not car)
	task.wait(1)
	print("HUPUT", put:InvokeServer(CFrame.new(0, 6, 190), car))
	task.wait(5)
end
local STEPS
STEPS = {
	town = function()
		shut()
		TownCamera.setWalking(false)
		task.wait(3)
		check("town")
		task.wait(HOLD)
		press("town", { "Rewards", "SHOP", "CARS", "MAP", "SOCIAL", "Store", "GoalTracker", "Race" })
	end,
	walk = function()
		world(false)
		check("walk")
		task.wait(HOLD)
		press("walk", { "CARS", "MAP", "SOCIAL", "GoalTracker", "Race" })
	end,
	drive = function()
		world(true)
		check("drive")
		task.wait(HOLD)
		press("drive", { "MapTile", "GoalTracker", "Race" })
	end,
	racing = function()
		shut()
		Hud.open("race", "quick")
		task.wait(5)
		tap("race ", gui:FindFirstChild("Panel", true))
		task.wait(2)
		tap("go!", gui:FindFirstChild("Panel", true))
		task.wait(12)
		check("racing")
	end,
	chase = function()
		shut()
		player:SetAttribute("CkRun", "car")
		task.wait(9)
		check("chase")
		task.wait(HOLD)
		player:SetAttribute("CkRun", "stop")
		task.wait(3)
	end,
}
local function run(v)
	if STEPS[v] then
		STEPS[v]()
	elseif v == "all" then
		for _, s in { "town", "rewards", "map", "goals:quests", "cars:garage", "cars:shop", "cars:cards", "cars:crates", "walk", "map", "drive", "map", "race", "chase", "racing" } do
			if STEPS[s] then
				local ok, why = pcall(STEPS[s])
				if not ok then
					print("HUFAIL", s, plain(tostring(why)))
				end
			else
				local ok, why = pcall(open, s)
				if not ok then
					print("HUFAIL", s, plain(tostring(why)))
				end
			end
			task.wait(HOLD)
		end
		print("HUDONE")
	elseif v == "check" then
		check("now")
	elseif v == "shut" then
		shut()
	elseif string.sub(v, 1, 5) == "open:" then
		open(string.sub(v, 6))
	elseif string.sub(v, 1, 4) == "tap:" then
		tap(string.sub(v, 5))
		task.wait(1.6)
		check("after " .. v)
	end
end
player:GetAttributeChangedSignal("HuRun"):Connect(function()
	local v = player:GetAttribute("HuRun")
	if v then
		player:SetAttribute("HuRun", nil)
		task.spawn(function()
			local ok, why = pcall(run, v)
			if not ok then
				print("HUFAIL", v, plain(tostring(why)))
			end
		end)
	end
end)
print("HU ready")
while not player:GetAttribute("CoverLifted") do
	task.wait(0.5)
end
task.wait(8)
player:SetAttribute("HuRun", "all")
