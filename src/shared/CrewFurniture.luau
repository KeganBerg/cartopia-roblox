--!strict
-- The furniture only a crew's headquarters can have (Kegan's plan, 2027-01-02), and how it's drawn: into
-- a kit as shared/HomeFurniture does (the middle of its footprint on the floor, its front facing -z), in
-- the crew's own colour with its emblem. Everything from the players' homes works there too
-- (shared/CrewDecor puts the two together).
--
-- Prices are Kegan's: ask before changing any. Ids are saved: never rename one.

local CrewFurniture = {}

CrewFurniture.ITEMS = {
	{ id = "crew-banner", name = "Crew Banner", cat = "crew", coins = 1200, w = 5, d = 2 },
	{ id = "punching-bag", name = "Punching Bag", cat = "crew", coins = 1500, w = 4, d = 4, tint = true },
	{ id = "tire-stack", name = "Tire Stack", cat = "crew", coins = 800, w = 4, d = 4 },
	{ id = "tool-wall", name = "Tool Wall", cat = "crew", coins = 4000, w = 10, d = 3 },
	{ id = "crew-neon", name = "Crew Neon Sign", cat = "crew", coins = 5000, w = 11, d = 2 },
	{ id = "foosball", name = "Foosball", cat = "crew", coins = 6000, w = 8, d = 6 },
	{ id = "jukebox", name = "Jukebox", cat = "crew", coins = 8000, w = 4, d = 3 },
	{ id = "slot-cars", name = "Slot Car Track", cat = "crew", coins = 12000, w = 12, d = 7 },
}

export type Look = { name: string, emblem: string, color: string }

local DARK, STEEL, CHROME = "#17191f", "#8d939b", "#d3d8de"
local WOOD = "#6b4a34"
local HALF_PI = math.pi / 2

-- Lighter over 1, darker under it.
local function shade(hex: string, f: number): string
	local function c(i: number): string
		local v = tonumber(string.sub(hex, i, i + 1), 16) :: number
		local out = if f <= 1 then v * f else v + (255 - v) * (f - 1)
		return string.format("%02x", math.clamp(math.floor(out + 0.5), 0, 255))
	end
	return "#" .. c(2) .. c(4) .. c(6)
end

local function write(p: any, text: string, colour: string, edge: string?, pad: number?)
	p.text, p.tc, p.ts, p.font, p.pad = text, colour, edge or "none", "LuckiestGuy", pad or 0.06
end
local function fine(p: any): any
	p.tier = "fine"
	return p
end

type Draw = (k: any, w: number, d: number, c: string, look: Look) -> ()
local DRAW: { [string]: Draw } = {}

-- A tall cloth banner hung from a brass-capped stand, forked at the foot.
DRAW["crew-banner"] = function(k, _w, _d, _c, look)
	local c = look.color
	k:box("BannerFoot", 0, 0, 0.3, 3.6, 0.35, 1.4, DARK, "Metal", true)
	k:pole("BannerPole", 0, 0.3, 0.45, 10.4, 0.35, STEEL, "Metal", true)
	k:ball("BannerCap", 0, 10.9, 0.45, 0.8, "#d9a520", "Metal")
	k:rod("BannerBar", 0, 10.1, 0.2, 4.8, 0.3, "#d9a520", "Metal")
	k:box("BannerCloth", 0, 2.6, 0, 4, 7.4, 0.12, c, "Fabric")
	for _, e in { -1, 1 } do
		k:box("BannerTail", e * 1.25, 1.4, 0, 1.5, 1.3, 0.12, c, "Fabric")
		k:box("BannerHem", e * 1.86, 1.4, -0.04, 0.22, 8.6, 0.12, shade(c, 1.55), "Fabric")
	end
	write(k:box("BannerEmblem", 0, 5.7, -0.1, 3.3, 3.3, 0.06, shade(c, 0.55), "SmoothPlastic"), look.emblem, "#ffffff", nil, 0.04)
	write(k:box("BannerName", 0, 3.5, -0.1, 3.4, 1.2, 0.06, shade(c, 0.55), "SmoothPlastic"), string.upper(look.name), "#ffffff")
end

-- A heavy bag on a chain from its own steel frame.
DRAW["punching-bag"] = function(k, _w, _d, c)
	k:box("BagFoot", 0, 0, 1.5, 3.6, 0.3, 0.6, DARK, "Metal", true)
	for _, e in { -1, 1 } do
		k:box("BagFoot", e * 1.5, 0, 0, 0.5, 0.3, 3.6, DARK, "Metal", true)
	end
	k:box("BagPost", 0, 0.3, 1.5, 0.5, 10, 0.5, DARK, "Metal", true)
	k:box("BagArm", 0, 9.9, 0.6, 0.45, 0.45, 2.4, DARK, "Metal")
	local brace = k:box("BagBrace", 0, 8.5, 0.95, 0.3, 2.1, 0.3, DARK, "Metal")
	brace.rx = -0.75
	fine(k:pole("BagChain", 0, 8.1, -0.2, 1.8, 0.14, CHROME, "Metal"))
	k:pole("BagTop", 0, 7.7, -0.2, 0.45, 1.5, "#22242a", "Fabric")
	k:pole("Bag", 0, 2.6, -0.2, 5.1, 1.9, c, "Fabric", true)
	k:pole("BagBand", 0, 6.7, -0.2, 0.5, 1.96, "#f4f2f6", "Fabric")
	k:pole("BagBand", 0, 3.3, -0.2, 0.5, 1.96, "#f4f2f6", "Fabric")
	k:pole("BagEnd", 0, 2.35, -0.2, 0.3, 1.7, "#22242a", "Fabric")
end

-- Five race tyres, each a little out of line, a clean rim on the top one.
DRAW["tire-stack"] = function(k, _w, _d, _c, look)
	for i = 0, 4 do
		local x, z = math.sin(i * 2.3) * 0.16, math.cos(i * 1.7) * 0.16
		k:pole("Tyre", x, i * 1.15, z, 1.1, 3.3, "#1d1d20", "Rubber", true)
		k:pole("TyreWall", x, i * 1.15 + 0.2, z, 0.7, 3.42, "#26262a", "Rubber")
		fine(k:pole("TyreStripe", x, i * 1.15 + 0.48, z, 0.14, 3.47, if i % 2 == 0 then look.color else "#f4f2f6", "SmoothPlastic"))
	end
	local x, z = math.sin(4 * 2.3) * 0.16, math.cos(4 * 1.7) * 0.16
	k:pole("Rim", x, 5.68, z, 0.08, 2.1, "#3a3d46", "Metal")
	for i = 0, 4 do
		local s = k:box("Spoke", x + math.sin(i * 1.2566) * 0.5, 5.74, z + math.cos(i * 1.2566) * 0.5, 0.3, 0.08, 0.95, CHROME, "Metal")
		s.ry += i * 1.2566
	end
	k:pole("Hub", x, 5.76, z, 0.14, 0.55, look.color, "Metal")
end

-- A red roll cabinet under a board hung with tools.
DRAW["tool-wall"] = function(k, w)
	k:box("ToolCab", 0, 0.4, 0, w, 3.2, 2.5, "#b3271f", "Metal", true)
	k:box("ToolCabKick", 0, 0, 0.1, w - 0.6, 0.4, 2, DARK, "Metal")
	for i = 0, 3 do
		for j = 0, 2 do
			local x = -w / 2 + (i + 0.5) * w / 4
			k:box("ToolDrawer", x, 0.6 + j * 1, -1.28, w / 4 - 0.2, 0.9, 0.08, "#c8372d", "Metal")
			fine(k:box("DrawerPull", x, 1.22 + j * 1, -1.38, w / 4 - 0.7, 0.14, 0.14, CHROME, "Metal"))
		end
	end
	k:box("ToolTop", 0, 3.6, 0, w, 0.3, 2.6, WOOD, "WoodPlanks", true)
	k:box("ToolBack", 0, 3.9, 1.1, w, 6.2, 0.3, "#31353f", "Metal", true)
	k:box("ToolLight", 0, 10, 0.75, w - 1, 0.25, 0.8, DARK, "Metal")
	local tube = k:box("ToolTube", 0, 9.9, 0.65, w - 1.6, 0.12, 0.35, "#fff4dd", "Neon")
	tube.light = { colour = "#ffe9c9", range = 11, brightness = 0.8 }
	-- Spanners, a row of them getting longer.
	for i = 0, 5 do
		local x, len = -w / 2 + 1 + i * 0.72, 1.4 + i * 0.22
		fine(k:box("Spanner", x, 9.3 - len, 0.88, 0.2, len, 0.12, CHROME, "Metal"))
		for _, y in { 9.3 - len, 9.3 } do
			local jaw = fine(k:rod("SpannerJaw", x, y, 0.88, 0.14, 0.46, CHROME, "Metal"))
			jaw.ry += HALF_PI
		end
	end
	-- Hammers and a saw.
	for i = 0, 1 do
		k:box("HammerShaft", 0.6 + i * 1.1, 6.3, 0.85, 0.2, 2.6, 0.2, "#c08a52", "Wood")
		k:box("HammerHead", 0.6 + i * 1.1, 8.7, 0.8, 0.9, 0.45, 0.4, "#4a4f59", "Metal")
	end
	k:box("SawBlade", 3.5, 8.1, 0.9, 2.3, 0.8, 0.06, CHROME, "Metal")
	k:box("SawGrip", 2, 7.95, 0.85, 0.8, 1.1, 0.25, "#ffb300", "SmoothPlastic")
	-- Screwdrivers under them, and two cans on the top.
	for i = 0, 5 do
		local x = 2.2 + i * 0.45
		fine(k:box("DriverShaft", x, 5.5, 0.88, 0.1, 1, 0.1, CHROME, "Metal"))
		fine(k:box("DriverGrip", x, 6.4, 0.85, 0.26, 0.8, 0.26, ({ "#e23b2e", "#1e88e5", "#ffb300" })[i % 3 + 1], "SmoothPlastic"))
	end
	for i, x in { -3.8, -2.9 } do
		k:pole("SprayCan", x, 3.9, 0, 1.2, 0.6, ({ "#1e88e5", "#43a047" })[i], "Metal")
		fine(k:pole("SprayCap", x, 5.1, 0, 0.25, 0.4, "#f4f2f6", "SmoothPlastic"))
	end
	k:box("ToolVise", 3.8, 3.9, -0.5, 1.1, 0.9, 1.2, "#3c5a7d", "Metal")
end

-- The crew's emblem and name in glowing tube on two posts.
DRAW["crew-neon"] = function(k, w, _d, _c, look)
	local c = look.color
	local glow = shade(c, 1.35)
	for _, e in { -1, 1 } do
		k:box("NeonPost", e * (w / 2 - 1), 0, 0.3, 0.4, 7, 0.4, DARK, "Metal", true)
		k:box("NeonFoot", e * (w / 2 - 1), 0, 0.1, 0.9, 0.25, 1.8, DARK, "Metal", true)
	end
	k:box("NeonBoard", 0, 4.4, 0, w, 4.4, 0.3, "#14161d", "SmoothPlastic", true)
	for _, y in { 4.5, 8.5 } do
		k:box("NeonTube", 0, y, -0.22, w - 0.4, 0.16, 0.16, glow, "Neon")
	end
	for _, e in { -1, 1 } do
		k:box("NeonTube", e * (w / 2 - 0.2), 4.5, -0.22, 0.16, 4.16, 0.16, glow, "Neon")
	end
	write(k:box("NeonEmblem", w / 2 - 2.1, 5, -0.2, 3.2, 3.2, 0.06, "#14161d", "SmoothPlastic"), look.emblem, "#ffffff", nil, 0.02)
	local name = k:box("NeonName", -1.6, 5.1, -0.2, w - 4.4, 3, 0.06, "#14161d", "SmoothPlastic")
	write(name, string.upper(look.name), shade(c, 1.75), c, 0.04)
	name.glow = true
	name.light = { colour = glow, range = 14, brightness = 1 }
end

-- Eight rods of players over a green pitch.
DRAW["foosball"] = function(k)
	local w, d = 6.6, 3.6
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:box("FoosLeg", x * (w / 2 - 0.4), 0, z * (d / 2 - 0.4), 0.55, 2.4, 0.55, DARK, "Wood", true)
		end
	end
	k:box("FoosBox", 0, 2.3, 0, w, 0.5, d, WOOD, "Wood", true)
	k:box("FoosPitch", 0, 2.8, 0, w - 0.5, 0.06, d - 0.5, "#2e9e4f", "SmoothPlastic")
	fine(k:box("FoosLine", 0, 2.86, 0, 0.08, 0.02, d - 0.5, "#f4f2f6", "SmoothPlastic"))
	fine(k:pole("FoosSpot", 0, 2.85, 0, 0.03, 0.9, "#f4f2f6", "SmoothPlastic"))
	for _, e in { -1, 1 } do
		k:box("FoosSide", 0, 2.8, e * (d / 2 - 0.13), w, 1, 0.26, WOOD, "Wood", true)
		k:box("FoosEnd", e * (w / 2 - 0.13), 2.8, 0, 0.26, 1, d - 0.5, WOOD, "Wood", true)
		k:box("FoosGoal", e * (w / 2 - 0.28), 2.86, 0, 0.06, 0.6, 1.2, "#101216", "SmoothPlastic")
		for i = 0, 4 do
			fine(k:box("FoosScore", -1 + i * 0.5, 3.8, e * (d / 2 - 0.13), 0.34, 0.2, 0.2, if e < 0 then "#e23b2e" else "#1e88e5", "SmoothPlastic"))
		end
	end
	for i = 0, 7 do
		local x = -2.63 + i * 0.75
		local red = i == 0 or i == 1 or i == 3 or i == 5
		local rod = k:rod("FoosRod", x, 3.55, 0, d + 1.5, 0.12, CHROME, "Metal")
		rod.ry += HALF_PI
		local grip = k:rod("FoosGrip", x, 3.55, (if red then -1 else 1) * (d / 2 + 0.95), 0.75, 0.3, DARK, "Rubber")
		grip.ry += HALF_PI
		local men = ({ 1, 2, 3, 5, 5, 3, 2, 1 })[i + 1]
		for j = 1, men do
			local z = (j - (men + 1) / 2) * (if men >= 5 then 0.58 elseif men == 3 then 0.9 else 1.3)
			k:box("FoosMan", x, 2.95, z, 0.22, 0.8, 0.28, if red then "#e23b2e" else "#1e88e5", "SmoothPlastic")
			fine(k:ball("FoosHead", x, 3.72, z, 0.28, "#e9b98f", "SmoothPlastic"))
		end
	end
	k:ball("FoosBall", 0.35, 2.86, 0.3, 0.24, "#ffffff", "SmoothPlastic")
end

-- A round-topped jukebox: glowing arch, record window, grille.
DRAW["jukebox"] = function(k, _w, _d, _c, look)
	local c = look.color
	k:box("JukeBase", 0, 0, 0.1, 3.7, 0.5, 2.3, DARK, "Metal", true)
	k:box("JukeBody", 0, 0.5, 0.1, 3.4, 4.2, 2.1, "#7a3420", "Wood", true)
	-- (A drum lying on its side: its round end faces the front.)
	local function arch(n: string, size: number, z: number, deep: number, hex: string, m: string): any
		local p = k:rod(n, 0, 4.7, z, deep, size, hex, m)
		p.ry += HALF_PI
		return p
	end
	arch("JukeTop", 3.4, 0.1, 2.1, "#7a3420", "Wood")
	local ring = arch("JukeArch", 3.3, -0.98, 0.14, "#ffc46b", "Neon")
	ring.light = { colour = "#ffcf8a", range = 12, brightness = 0.9 }
	arch("JukeArchIn", 2.75, -1.04, 0.14, shade(c, 1.3), "Neon")
	arch("JukeFace", 2.3, -1.1, 0.14, "#22161a", "SmoothPlastic")
	arch("JukeRecord", 1.7, -1.16, 0.14, "#0f0f12", "SmoothPlastic")
	arch("JukeLabel", 0.6, -1.2, 0.14, c, "SmoothPlastic")
	for _, e in { -1, 1 } do
		k:box("JukeTube", e * 1.52, 0.6, -0.99, 0.3, 4.1, 0.16, "#ffc46b", "Neon")
		k:box("JukeTubeIn", e * 1.22, 0.6, -1.02, 0.24, 4.1, 0.16, shade(c, 1.3), "Neon")
	end
	k:box("JukeList", 0, 3, -1.08, 2.1, 0.75, 0.16, "#fff4dd", "Neon")
	for i = 0, 5 do
		fine(k:box("JukeKey", -0.85 + i * 0.34, 2.65, -1.16, 0.24, 0.2, 0.16, if i % 2 == 0 then "#e23b2e" else "#f4f2f6", "SmoothPlastic"))
	end
	k:box("JukeGrille", 0, 0.7, -1, 2.1, 1.75, 0.14, "#2a1a14", "Fabric")
	for i = 0, 4 do
		fine(k:box("JukeBar", -0.8 + i * 0.4, 0.7, -1.09, 0.1, 1.75, 0.08, "#d9a520", "Metal"))
	end
end

-- A looped two-lane slot car track on a green board, two cars, two hand sets and a timing gate.
DRAW["slot-cars"] = function(k, w, d, _c, look)
	local tw, td = w - 1, d - 1
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:box("TrackLeg", x * (tw / 2 - 0.5), 0, z * (td / 2 - 0.5), 0.5, 2.4, 0.5, WOOD, "Wood", true)
		end
	end
	k:box("TrackTable", 0, 2.4, 0, tw, 0.4, td, WOOD, "WoodPlanks", true)
	k:box("TrackGrass", 0, 2.8, 0, tw - 0.3, 0.05, td - 0.3, "#3f8f4a", "Grass")
	-- The loop: two straights and two round ends, a slot down each lane.
	local r, half = 1.75, tw / 2 - 2.5
	local function ring(rad: number, wide: number, up: number, hex: string, n: string, high: number)
		for _, e in { -1, 1 } do
			k:box(n, 0, 2.85 + up, e * rad, 2 * half + 0.05, high, wide, hex, "SmoothPlastic")
			for i = 0, 7 do
				local a = (i + 0.5) * math.pi / 8
				local p = k:box(n, e * (half + math.sin(a) * rad), 2.85 + up, math.cos(a) * rad, (rad + wide / 2) * math.pi / 8 + 0.06, high, wide, hex, "SmoothPlastic")
				p.ry += e * a
				if wide < 0.3 then
					fine(p)
				end
			end
		end
	end
	ring(r, 1.3, 0, "#2b2e36", "TrackRoad", 0.08)
	ring(r - 0.32, 0.07, 0.03, CHROME, "TrackSlot", 0.07)
	ring(r + 0.32, 0.07, 0.03, CHROME, "TrackSlot", 0.07)
	-- The line, under a gate in the crew's colour.
	k:box("TrackLine", 0, 2.94, -r, 0.25, 0.03, 1.3, "#ffffff", "SmoothPlastic")
	for _, z in { -r - 0.75, -r + 0.75 } do
		k:box("GatePost", 0, 2.85, z, 0.14, 1.2, 0.14, DARK, "Metal")
	end
	k:box("GateTop", 0, 3.95, -r, 0.25, 0.4, 1.75, look.color, "SmoothPlastic")
	for i, q in { { -1.3, -r - 0.32, look.color }, { 1.5, r + 0.32, "#f4f2f6" } } do
		local x, z, hex = q[1] :: number, q[2] :: number, q[3] :: string
		k:box("SlotCar", x, 2.97, z, 0.95, 0.2, 0.42, hex, "SmoothPlastic")
		k:box("SlotCabin", x + (if i == 1 then 0.05 else -0.05), 3.17, z, 0.42, 0.14, 0.34, "#1a1d24", "Glass")
		for _, ex in { -0.3, 0.3 } do
			fine(k:box("SlotWheels", x + ex, 2.93, z, 0.2, 0.2, 0.48, "#121316", "Rubber"))
		end
	end
	for _, x in { -1.6, 1.6 } do
		k:box("HandSet", x, 2.85, -td / 2 + 0.45, 0.35, 0.3, 0.55, "#e23b2e", "SmoothPlastic")
		fine(k:box("HandTrigger", x, 3.15, -td / 2 + 0.5, 0.12, 0.2, 0.2, DARK, "Metal"))
	end
	-- Trees in the middle, and a stand with a crowd of dots.
	for i, x in { -half + 0.3, half - 0.3 } do
		fine(k:pole("TinyTrunk", x, 2.85, 0, 0.35, 0.14, WOOD, "Wood"))
		k:ball("TinyTree", x, 3.15, 0, 0.75 + i * 0.1, "#2f7d3b", "Grass")
	end
	k:box("TinyStand", 0, 2.85, 0.1, 2, 0.5, 0.7, "#c9ced6", "SmoothPlastic")
	k:box("TinyRoof", 0, 3.75, 0.25, 2.1, 0.08, 0.8, look.color, "SmoothPlastic")
	for i = 0, 6 do
		fine(k:ball("TinyFan", -0.84 + i * 0.28, 3.33, 0, 0.2, ({ "#ffb300", "#e23b2e", "#1e88e5", "#ffffff" })[i % 4 + 1], "SmoothPlastic"))
	end
	for _, e in { -0.95, 0.95 } do
		fine(k:box("TinyPost", e, 3.3, 0.5, 0.08, 0.48, 0.08, DARK, "Metal"))
	end
end

function CrewFurniture.has(id: string): boolean
	return DRAW[id] ~= nil
end

-- Draws one of them into kit k. c: its paint, for those that take one.
function CrewFurniture.draw(k: any, it: any, c: string?, look: Look)
	local f = DRAW[it.id]
	if f then
		f(k, it.w, it.d, c or look.color, look)
	end
end

return CrewFurniture
