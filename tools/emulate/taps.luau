-- Tap audit (clicks.luau TAPS=1): which on-screen thing takes a tap at a point, as Roblox picks it:
-- ScreenGuis by DisplayOrder, then each frame's children by ZIndex (Sibling), later on top; only
-- visible things inside every clipping ancestor; a GuiButton or an Active object takes the tap.
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

local Taps = {}

-- Where each object is on screen: filled from Gui.dump's layout (the emulator has no real
-- AbsolutePosition).
function Taps.measure(Gui, playerGui, w, h)
	for _, d in playerGui:GetDescendants() do
		if d:IsA("GuiObject") then
			d:SetAttribute("TapBox", nil)
		end
	end
	local was = Gui.onNode
	Gui.onNode = function(g, n)
		-- (Lune's instances aren't the same table key twice: kept on the object.)
		g:SetAttribute("TapBox", `{n.abs[1]},{n.abs[2]},{n.abs[3]},{n.abs[4]}`)
		if was then
			was(g, n)
		end
	end
	for _, sg in playerGui:GetChildren() do
		if sg:IsA("ScreenGui") then
			pcall(Gui.dump, sg, w, h, true)
		end
	end
	Gui.onNode = was
end
local function box(g)
	local t = g:GetAttribute("TapBox")
	if type(t) ~= "string" then
		return nil
	end
	local a = {}
	for _, v in string.split(t, ",") do
		table.insert(a, tonumber(v))
	end
	return Vector2.new(a[1], a[2]), Vector2.new(a[3], a[4])
end

local function inside(p, g)
	local a, s = box(g)
	if not a then
		return false
	end
	return p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y
end

-- Every visible GuiObject under `root` in draw order (back to front), skipping clipped ones at p.
local function walk(node, p, out, clipOk)
	local kids = {}
	for i, c in node:GetChildren() do
		if c:IsA("GuiObject") then
			table.insert(kids, { c = c, i = i })
		end
	end
	table.sort(kids, function(a, b)
		if a.c.ZIndex ~= b.c.ZIndex then
			return a.c.ZIndex < b.c.ZIndex
		end
		return a.i < b.i
	end)
	for _, k in kids do
		local g = k.c
		if g.Visible then
			local ok = clipOk
			table.insert(out, { g = g, ok = ok })
			local clips = g.ClipsDescendants or g:IsA("ScrollingFrame")
			walk(g, p, out, ok and (not clips or inside(p, g)))
		end
	end
end

function Taps.topAt(playerGui, p)
	local guis = {}
	for _, sg in playerGui:GetChildren() do
		if sg:IsA("ScreenGui") and sg.Enabled ~= false then
			table.insert(guis, sg)
		end
	end
	table.sort(guis, function(a, b)
		return (a.DisplayOrder or 0) < (b.DisplayOrder or 0)
	end)
	local top = nil
	for _, sg in guis do
		local list = {}
		walk(sg, p, list, true)
		for _, e in list do
			local g = e.g
			local sinks = g:IsA("GuiButton") or g.Active == true
			local interactable = true
			pcall(function()
				interactable = g.Interactable ~= false
			end)
			if e.ok and sinks and interactable and inside(p, g) then
				top = g
			end
		end
	end
	return top
end

local function path(g)
	local bits = {}
	local n = g
	while n and not n:IsA("ScreenGui") do
		table.insert(bits, 1, n.Name)
		n = n.Parent
	end
	return table.concat(bits, "/")
end
Taps.path = path

-- Each button under `area`: its middle and 5 px in from each edge must land on it (or inside it).
function Taps.audit(Gui, playerGui, area, label, w, h)
	Taps.measure(Gui, playerGui, w, h)
	local bad, n = 0, 0
	for _, b in area:GetDescendants() do
		local bp, bs = box(b)
		if b:IsA("GuiButton") and b.Visible and bp and bs.X > 8 and bs.Y > 8 then
			local shown = true
			local a = b.Parent
			while a and a:IsA("GuiObject") do
				if not a.Visible then
					shown = false
				end
				a = a.Parent
			end
			if shown and not b:FindFirstAncestor("TapTip") then
				n += 1
				local pos, size = bp, bs
				local c = pos + size / 2
				local probes = { c, Vector2.new(pos.X + 5, c.Y), Vector2.new(pos.X + size.X - 5, c.Y), Vector2.new(c.X, pos.Y + 5), Vector2.new(c.X, pos.Y + size.Y - 5) }
				for _, p in probes do
					local top = Taps.topAt(playerGui, p)
					if top and top ~= b and not top:IsDescendantOf(b) and not b:IsDescendantOf(top) then
						bad += 1
						print(`[taps:{label}] {path(b)} at {math.floor(p.X)},{math.floor(p.Y)} is covered by {path(top)} ({top.ClassName})`)
						break
					end
				end
			end
		end
	end
	local all = 0
	for _, b in area:GetDescendants() do
		if b:IsA("GuiButton") then
			all += 1
		end
	end
	print(`[taps:{label}] {all} buttons in all; {n} buttons checked, {bad} covered`)
	return bad
end

return Taps
