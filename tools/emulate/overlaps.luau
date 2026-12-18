--!nocheck
-- Finds on-screen pieces that sit on top of each other (tools/emulate/clicks.luau OVERLAPS=1).
--
-- Every drawn box (a background, words or a picture) on the screens given is laid out as Roblox
-- would (tools/emulate/gui), then each one is owned by the group it belongs to: a direct child of
-- the HUD's Root, or of another ScreenGui. Two boxes of different groups that cross by more than
-- SLACK pixels both ways are an overlap. A full-screen backdrop (a menu's or a pop-up's dim) hides
-- what is under it, so nothing under one counts.

local Gui = require("./gui")

local Overlaps = {}

Overlaps.SLACK = 2
-- Passing reward effects, not screens: coins and words flying to a counter (Popups/Fly's layer;
-- the harness leaves them where they start, as its tweens don't run) and sparkles.
Overlaps.PASSING = { ["Cartopia/Fly"] = true, ["Cartopia/Sparkle"] = true, ["Cartopia/Gain"] = true }

local function drawn(g, n)
	if not n.visible then
		return false
	end
	if n.abs[3] < 1 or n.abs[4] < 1 then
		return false
	end
	if (n.bgT or 1) < 0.95 then
		return true
	end
	if n.text and n.text ~= "" and (n.textT or 0) < 0.95 then
		return true
	end
	if n.image and n.image ~= "" and (n.imageT or 0) < 0.95 then
		return true
	end
	return false
end

-- Whether g and every parent up to its ScreenGui are visible.
local function shown(g)
	local p = g
	while p and not p:IsA("ScreenGui") do
		if p:IsA("GuiObject") and not p.Visible then
			return false
		end
		if p:IsA("CanvasGroup") and p.GroupTransparency > 0.95 then
			return false
		end
		p = p.Parent
	end
	return p == nil or p.Enabled
end

-- The group a piece belongs to: the HUD Root's child (or a ScreenGui's top child) above it.
local function groupOf(g)
	local p = g
	while p.Parent do
		local up = p.Parent
		if up:IsA("ScreenGui") then
			return up.Name .. "/" .. p.Name, up
		end
		if up.Name == "Root" and up.Parent and up.Parent:IsA("ScreenGui") then
			return up.Parent.Name .. "/" .. p.Name, up.Parent
		end
		p = up
	end
	return p.Name, nil
end

local function path(g)
	local bits = {}
	local p = g
	while p and not p:IsA("ScreenGui") and #bits < 5 do
		table.insert(bits, 1, p.Name)
		p = p.Parent
	end
	return table.concat(bits, ".")
end

-- screens: { ScreenGui }; ignore: { [groupName]: true } groups to leave out (a menu's own sheet is
-- checked against the HUD, but not the HUD against itself, when asked).
-- Returns a list of { a, b, area } and prints them under label.
function Overlaps.check(label: string, screens, w: number, h: number, opts)
	opts = opts or {}
	local boxes = {}
	for _, sg in screens do
		if sg.Enabled then
			local order = sg.DisplayOrder
			local seq = 0
			-- (onNode is called before the node's colours and words are filled in: read them after.)
			local got = {}
			Gui.onNode = function(g, n)
				table.insert(got, { g, n })
			end
			Gui.dump(sg, w, h, true)
			-- (Where each piece is, by an attribute: Lune hands out a new table for an instance
			-- each time, so a parent can't be looked up by itself.)
			local at = {}
			for i, gn in got do
				gn[1]:SetAttribute("__ovi", i)
				at[i] = gn[2].abs
			end
			for _, gn in got do
				local g, n = gn[1], gn[2]
				seq += 1
				-- Cut to every parent that clips what's inside it (a minimap's city, a scroll list).
				local x0, y0, x1, y1 = n.abs[1], n.abs[2], n.abs[1] + n.abs[3], n.abs[2] + n.abs[4]
				local p = g.Parent
				while p and not p:IsA("ScreenGui") do
					local r = p:IsA("GuiObject") and (p.ClipsDescendants or p:IsA("ScrollingFrame") or p:IsA("CanvasGroup")) and at[p:GetAttribute("__ovi") or -1]
					if r then
						x0, y0 = math.max(x0, r[1]), math.max(y0, r[2])
						x1, y1 = math.min(x1, r[1] + r[3]), math.min(y1, r[2] + r[4])
					end
					p = p.Parent
				end
				if x1 - x0 >= 1 and y1 - y0 >= 1 and g:IsA("GuiObject") and drawn(g, n) and shown(g) then
					-- Drawing order with Sibling ZIndex: by ZIndex among brothers and sisters, then
					-- by their order, all the way down (a key that sorts as text).
					local bits = {}
					local q = g
					while q and not q:IsA("ScreenGui") do
						local up = q.Parent
						local idx = 0
						if up then
							local me = q:GetAttribute("__ovi")
							for k, c in up:GetChildren() do
								if c:GetAttribute("__ovi") == me then
									idx = k
									break
								end
							end
						end
						local zi = if q:IsA("GuiObject") then q.ZIndex else 0
						table.insert(bits, 1, string.format("%06d%05d", zi + 100000, idx))
						q = up
					end
					local okey = string.format("%07d|", order + 1000000) .. table.concat(bits, "|")
					local group = groupOf(g)
					table.insert(boxes, {
						g = g,
						group = group,
						x0 = x0,
						y0 = y0,
						x1 = x1,
						y1 = y1,
						z = okey,
						full = x1 - x0 >= w * 0.9 and y1 - y0 >= h * 0.9,
					})
				end
			end
			Gui.onNode = nil
		end
	end
	-- Backdrops: everything under the topmost full-screen box (of another group) is hidden.
	local cover = nil
	for _, b in boxes do
		if b.full and (cover == nil or b.z > cover.z) then
			cover = b
		end
	end
	local live = {}
	for _, b in boxes do
		if not b.full and (cover == nil or b.group == cover.group or b.z > cover.z) then
			if not (opts.ignore and opts.ignore[b.group]) and not Overlaps.PASSING[b.group] then
				table.insert(live, b)
			end
		end
	end
	local found = {}
	local seen = {}
	for i = 1, #live do
		local a = live[i]
		for j = i + 1, #live do
			local b = live[j]
			if a.group ~= b.group then
				local ox = math.min(a.x1, b.x1) - math.max(a.x0, b.x0)
				local oy = math.min(a.y1, b.y1) - math.max(a.y0, b.y0)
				if ox > Overlaps.SLACK and oy > Overlaps.SLACK then
					local key = if a.group < b.group then a.group .. " x " .. b.group else b.group .. " x " .. a.group
					local area = ox * oy
					if not seen[key] or seen[key].area < area then
						seen[key] = { a = path(a.g), b = path(b.g), area = area, ox = ox, oy = oy, key = key, ra = a, rb = b }
					end
				end
			end
		end
	end
	for _, v in seen do
		table.insert(found, v)
	end
	table.sort(found, function(x, y)
		return x.key < y.key
	end)
	for _, f in found do
		print(string.format("[overlap] %s: %s  x  %s  (%dx%d px)", label, f.a, f.b, math.floor(f.ox), math.floor(f.oy)))
		if Overlaps.verbose then
			for _, r in { f.ra, f.rb } do
				print(string.format("[overlap]     %s at %d,%d to %d,%d", path(r.g), r.x0, r.y0, r.x1, r.y1))
			end
		end
	end
	-- OVERLAP_SHOTS=<words>: also writes build/ov-<label>-gui.json (every screen, for render.mjs)
	-- for each check with one of those labels (comma separated).
	local hit = false
	for _, word in string.split(opts.shots or "", ",") do
		if word ~= "" and label == word then
			hit = true
		end
	end
	if hit then
		local nodes = {}
		local list = table.clone(screens)
		table.sort(list, function(a, b)
			return a.DisplayOrder < b.DisplayOrder
		end)
		for _, sg in list do
			if sg.Enabled then
				for _, n in Gui.dump(sg, w, h) do
					table.insert(nodes, n)
				end
			end
		end
		local name = string.gsub(string.gsub(label, "[^%w]+", "-"), "%-+$", "")
		require("@lune/fs").writeFile(`build/ov-{name}-gui.json`, require("@lune/serde").encode("json", { nodes = nodes, bubbles = {} }))
		print(`[overlap] wrote build/ov-{name}-gui.json`)
	end
	print(string.format("[overlap] %s: %d overlaps, %d boxes%s", label, #found, #live, if cover then " (under " .. path(cover.g) .. ")" else ""))
	return found
end

-- The HUD Root's children with where they are, for the report.
function Overlaps.list(root, w, h)
	-- (Lune's instances aren't the same table each time they're handed out: keyed by an attribute.)
	local rel, k = {}, 0
	Gui.onNode = function(g, n)
		k += 1
		g:SetAttribute("__ov", k)
		rel[k] = n
	end
	Gui.dump(root:FindFirstAncestorOfClass("ScreenGui"), w, h, true)
	Gui.onNode = nil
	for _, c in root:GetChildren() do
		if c:IsA("GuiObject") then
			local n = rel[c:GetAttribute("__ov") or -1]
			if n then
				print(string.format("[root] %-22s %s  %4d,%4d %4dx%4d", c.Name, if c.Visible then "shown " else "hidden", n.abs[1], n.abs[2], n.abs[3], n.abs[4]))
			end
		end
	end
end

return Overlaps
