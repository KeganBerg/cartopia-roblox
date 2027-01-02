--!nocheck
-- Writes, as JSON for tools/check/signtext.mjs: shared/SignText's font metrics and shifts, and
-- every lettered piece client/Farmland draws (Velora, Downtown Highvale, the outskirts, shop
-- floors, tower floors, farmsteads, the rim camps and their road posts) with the padding Farmland
-- gives it (SignText.inset).
--
--   luau tools/check/signtext.luau [season]

local SignText = require("../../src/shared/SignText")
local Metro = require("../../src/shared/Metro")
local Downtown = require("../../src/shared/Downtown")
local Landscape = require("../../src/shared/Landscape")
local MetroEdge = require("../../src/shared/MetroEdge")
local Interiors = require("../../src/shared/Interiors")
local Floors = require("../../src/shared/Floors")
local FarmProps = require("../../src/shared/FarmProps")

local season = ({ ... } :: any)[1] or "winter"

local function str(v: string): string
	return '"' .. v:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
end

local out = {}
for name, m in SignText.METRICS do
	if type(m) == "table" then
		table.insert(out, string.format('%s:{"upm":%d,"asc":%d,"desc":%d,"gap":%d,"capTop":%d,"capFoot":%d,"upper":%.3f,"lower":%.3f,"space":%.3f,"shift":%.6f}', str(name), m.upm, m.asc, m.desc, m.gap, m.capTop, m.capFoot, m.upper, m.lower, m.space, SignText.shift(name)))
	else
		table.insert(out, string.format('%s:{"plain":true,"shift":%.6f}', str(name), SignText.shift(name)))
	end
end

-- Every lettered piece, once per (kind, text, font, size): where it's from, as Farmland pads it.
-- Sign-shaped pieces with no words on them (named ...Sign, ...Plaque, ...Nameplate, ...Name):
-- a blank board reads as an unfinished, default sign (Kegan, 2026-12-24). (says: its words are raised letters, shared/ShopSigns.)
local pieces, seen, blank = {}, {}, {}
local function walk(v: any, where: string, depth: number)
	if type(v) ~= "table" or depth > 8 then
		return
	end
	if type(v.n) == "string" and type(v.w) == "number" and v.text == nil and v.says == nil and (v.t or 0) < 1 then
		local n = v.n
		if string.match(n, "Sign$") or string.match(n, "Plaque$") or string.match(n, "Nameplate$") or string.match(n, "Name$") then
			local key = `{where}|{n}`
			if not seen[key] then
				seen[key] = true
				table.insert(blank, string.format('{"where":%s,"n":%s}', str(where), str(n)))
			end
		end
	end
	if type(v.text) == "string" and v.text ~= "" and type(v.w) == "number" and type(v.h) == "number" then
		local font = v.font or "LuckiestGuy"
		local outline = if v.ts == "none" then 0 else SignText.outline(v.h * 20, v.tw or (if v.ts then 2 else 6))
		local key = `{v.n}|{v.text}|{font}|{v.w}|{v.h}|{v.pad}|{outline}`
		if not seen[key] then
			seen[key] = true
			local px, py = SignText.inset(v.w * 20, v.h * 20, v.pad, outline)
			table.insert(pieces, string.format('{"where":%s,"n":%s,"text":%s,"font":%s,"w":%.4f,"h":%.4f,"outline":%d,"px":%d,"py":%d,"ticker":%s,"rich":%s}', str(where), str(tostring(v.n)), str(v.text), str(font), v.w * 20, v.h * 20, outline, px, py, tostring(v.ticker == true), tostring(v.rich == true)))
		end
		return
	end
	for _, x in v do
		walk(x, where, depth + 1)
	end
end

walk(Metro.spots(season), "Velora", 0)
walk(Metro.fixed(season), "Velora", 0)
walk(Downtown.spots(Landscape, season), "Highvale", 0)
walk(MetroEdge.fixed(season), "outskirts", 0)
for _, kind in Interiors.ALL do
	for _, w in { 22, 34, 48 } do
		walk((Interiors.unit(kind, w, 7)), `{kind} shop`, 0)
	end
end
local lobbies = Metro.lobbies()
for i = 1, #lobbies, 4 do
	local plan = Floors.plan(lobbies[i], i)
	for k = 1, #plan do
		walk((Floors.room(plan[k])), `{plan[k].kind} floor`, 0)
	end
end
for _, k in { "farm", "orchard", "windmill", "dairy", "vineyard", "ranch" } do
	walk(FarmProps.pieces(k, 3, season), `{k} farmstead`, 0)
end
for _, c in Landscape.CAMPS do
	walk(FarmProps.camp(c.kind, c.name, c.seed, season), `camp {c.name}`, 0)
	walk(FarmProps.campPost(c.name, season), `camp post {c.name}`, 0)
end

-- The heists' landmarks (client/Reserve.landmark draws them through Farmland.make): the Velora
-- Reserve with The Hideout behind it, and the Diamond Exchange (Kegan, 2026-12-24: "I can still
-- see default signage").
-- A lettered face must face out into the open: a point just in front of its words inside another
-- solid piece means the words face into the wall or plinth they're fixed to, and the players see
-- the blank back (the Exchange's names, 2026-12-24). In the block's own frame (u, v, turned ry; y
-- the piece's middle).
local facing = {}
local function faceCheck(list: { any }, where: string)
	for _, s in list do
		if type(s.text) == "string" and s.text ~= "" and not s.rx and not s.rz then
			local ry = s.ry or 0
			-- Farmland's front: the piece's -Z turned ry about up.
			local fu, fv = -math.sin(ry), -math.cos(ry)
			local pu, pv, py = s.u + fu * (s.d / 2 + 0.25), s.v + fv * (s.d / 2 + 0.25), s.y
			for _, p in list do
				if p ~= s and p.w and p.h and p.d and (p.t or 0) < 0.5 and not p.text and p.s == "Block" and math.abs(p.rx or 0) < 0.3 and math.abs(p.rz or 0) < 0.3 then
					local c, sn = math.cos(-(p.ry or 0)), math.sin(-(p.ry or 0))
					local du, dv = pu - p.u, pv - p.v
					local lu, lv = du * c + dv * sn, -du * sn + dv * c
					if math.abs(lu) < p.w / 2 and math.abs(lv) < p.d / 2 and math.abs(py - p.y) < p.h / 2 then
						table.insert(facing, string.format('{"where":%s,"n":%s,"text":%s,"into":%s}', str(where), str(s.n), str(s.text), str(p.n or "Piece")))
						break
					end
				end
			end
		end
	end
end
local Reserve = require("../../src/shared/Reserve")
local Exchange = require("../../src/shared/Exchange")
walk(Reserve.pieces(), "Velora Reserve", 0)
walk(Exchange.pieces(), "Diamond Exchange", 0)
faceCheck(Reserve.pieces(), "Velora Reserve")
faceCheck(Exchange.pieces(), "Diamond Exchange")
local MotorHalls = require("../../src/shared/MotorHalls")
walk(MotorHalls.building(), "Velora Motor Museum", 0)
walk(MotorHalls.exhibits(20815), "Velora Motor Museum", 0)
faceCheck(MotorHalls.building(), "Velora Motor Museum")

-- Cactus Junction in the Sundown Badlands (shared/DesertTown, drawn by client/Farmland): every
-- spot's lettering, each lettered face facing out.
local DesertTown = require("../../src/shared/DesertTown")
for _, sp in DesertTown.spots(season) do
	local list = if sp.make then sp.make() else sp.pieces
	walk(list, `Cactus Junction {sp.kind}`, 0)
	faceCheck(list, `Cactus Junction {sp.kind}`)
end

-- Alpenglow Village and Peak Fuel in Snowcrest Peaks (shared/SnowTown, drawn by client/Farmland):
-- every spot's lettering, each lettered face facing out.
local SnowTown = require("../../src/shared/SnowTown")
for _, sp in SnowTown.spots(season) do
	local list = if sp.make then sp.make() else sp.pieces
	walk(list, `Alpenglow Village {sp.kind}`, 0)
	faceCheck(list, `Alpenglow Village {sp.kind}`)
end
-- The resort's other places, its lifts and what stands along its ski runs.
for _, from in { "SnowPlaces", "SnowLifts", "SnowSlopes", "IceRaces", "SnowLake", "SnowLeapSite", "ValePlaces", "ValeCaves", "ValeProps" } do
	for _, sp in (require :: any)(`../../src/shared/{from}`).spots() do
		local list = sp.make()
		walk(list, `Snowcrest {sp.kind}`, 0)
		faceCheck(list, `Snowcrest {sp.kind}`)
	end
end

-- The Lost Valley and its temple's rooms (shared/ValleyPlaces, SerpentRooms).
for _, sp in require("../../src/shared/ValleyPlaces").spots() do
	local list = sp.make()
	walk(list, `Lost Valley {sp.kind}`, 0)
	faceCheck(list, `Lost Valley {sp.kind}`)
end
local SerpentRooms = require("../../src/shared/SerpentRooms")
for id in SerpentRooms.ROOMS do
	local list = SerpentRooms.pieces(id)
	walk(list, `Stone Serpent {id}`, 0)
	faceCheck(list, `Stone Serpent {id}`)
end

-- The Ember Forge under Mount Ember (shared/ForgeRooms, ForgeTunnel) and its door.
local ForgeRooms = require("../../src/shared/ForgeRooms")
for id in ForgeRooms.ROOMS do
	local list = ForgeRooms.pieces(id, 7)
	walk(list, `Ember Forge {id}`, 0)
	faceCheck(list, `Ember Forge {id}`)
end
do
	local list = require("../../src/shared/ForgePlaces").door()
	walk(list, "Ember Forge door", 0)
	faceCheck(list, "Ember Forge door")
end

-- Fathom, the town on the sea floor, and its tunnel's mouth in the Seaport (shared/FathomTown,
-- FathomGate).
for _, list in { require("../../src/shared/FathomTown").spots(), require("../../src/shared/FathomGate").all() } do
	for _, sp in list do
		local made = sp.make()
		walk(made, `Fathom {sp.kind}`, 0)
		faceCheck(made, `Fathom {sp.kind}`)
	end
end

-- (Where it comes up on Mango Key, and the old tunnel's flood doors.)
for _, sp in require("../../src/shared/FathomExit").all() do
	local made = sp.make()
	walk(made, `Fathom {sp.kind}`, 0)
	faceCheck(made, `Fathom {sp.kind}`)
end
for n = 1, 3 do
	local made = require("../../src/shared/FathomEscape").frame(n, n == 3)
	walk(made, "Fathom flood door", 0)
	faceCheck(made, "Fathom flood door")
end
-- Blackgull Prison and the rooms under it (shared/PrisonPlaces, PrisonDeep).
for _, sp in require("../../src/shared/PrisonPlaces").spots() do
	local made = sp.make()
	walk(made, `Blackgull {sp.kind}`, 0)
	faceCheck(made, `Blackgull {sp.kind}`)
end
local PrisonDeep = require("../../src/shared/PrisonDeep")
for id in PrisonDeep.ROOMS do
	local made = if id == "lockdown" then PrisonDeep.lockPieces(7) else PrisonDeep.PIECES[id]()
	walk(made, `Prison {id}`, 0)
	faceCheck(made, `Prison {id}`)
end
-- Canary Deep: its mouth, its rooms, and every fork of the Deep Line a player could be dealt.
local Mine, MineRooms, MineDeep = require("../../src/shared/Mine"), require("../../src/shared/MineRooms"), require("../../src/shared/MineDeep")
for id in Mine.ROOMS do
	local made = MineRooms.pieces(id)
	walk(made, `Mine {id}`, 0)
	faceCheck(made, `Mine {id}`)
end
do
	local made = require("../../src/shared/MineGate").pieces(true, true)
	walk(made, "Mine mouth", 0)
	faceCheck(made, "Mine mouth")
end
for n = 1, Mine.FORKS do
	for seed = 1, 6 do
		local made = MineDeep.fork(Mine.fork(7, seed, n))
		walk(made, "Mine fork", 0)
		faceCheck(made, "Mine fork")
	end
end

-- The Old Velora Road's lettering (server/Landscape builds it: no outline, padded the same way),
-- each as its lettered face.
local OldRoad = require("../../src/shared/OldRoad")
for _, p in OldRoad.pieces(season) do
	if p.text then
		local w, h = OldRoad.face(p)
		walk({ n = p.n, text = p.text, w = w, h = h, ts = "none" }, "Old Velora Road", 0)
	end
end

-- Under Velora: the sewer maze, Gus's pipes and quarters, Rat Joe's cistern and the Catacombs
-- (Kegan, 2026-12-21: the sewer's GOING DOWN board had its words touching its edges). Each piece's
-- lettered face, padded as client/Sewer and client/Catacombs pad it (SignText.face + SignText.pad):
-- the sewer's painted words have no outline, the Catacombs' light carved ones (no `tc`) a 3 px one.
local UNDER_FONTS = { hand = "PermanentMarker", serif = "Fondamento" }
local function lettered(where: string, n: string, text: string, font: string, fw: number, fh: number, outline: number)
	local key = `{where}|{n}|{text}|{font}|{fw}|{fh}|{outline}`
	if seen[key] then
		return
	end
	seen[key] = true
	local px, py = SignText.boardInset(fw, fh, nil, outline)
	table.insert(pieces, string.format('{"where":%s,"n":%s,"text":%s,"font":%s,"w":%.4f,"h":%.4f,"outline":%d,"px":%d,"py":%d,"ppu":40,"ticker":false,"rich":false}', str(where), str(n), str(text), str(font), fw, fh, outline, px, py))
end
local function under(list: { any }, where: string, carved: boolean)
	for _, p in list do
		if type(p.text) == "string" and p.text ~= "" then
			local fw, fh = SignText.face(p.w, p.h, p.d, p.textFace)
			local outline = if carved and not p.tc then SignText.outline(fh * 40, 3) else 0
			lettered(where, p.n or "Piece", p.text, UNDER_FONTS[p.font or ""] or "LuckiestGuy", fw * 40, fh * 40, outline)
		end
	end
end
local Sewer = require("../../src/shared/Sewer")
for i = 0, Sewer.N - 1 do
	for j = 0, Sewer.N - 1 do
		under(Sewer.cell(i, j), "sewer", false)
	end
end
under(Sewer.shell(), "sewer", false)
for _, seg in require("../../src/shared/GusPipes").segments() do
	under(seg.pieces, "Gus's pipes", false)
end
local Catacombs = require("../../src/shared/Catacombs")
for level = 1, #Catacombs.LEVELS do
	under(Catacombs.pieces(level), `Catacombs {level}`, true)
end
under(Catacombs.silasPieces(), "Catacombs", true)
under(Catacombs.shackPieces(), "Catacombs", true)
-- The boards client/Sewer and client/RatJoe letter by hand (SewerClient.sign: Luckiest Guy, a
-- 4 px dark outline round light letters), at 40 px a stud, and Gus's last page.
local function board(where: string, text: string, w: number, h: number, light: boolean)
	lettered(where, "Board", text, "LuckiestGuy", w * 40, h * 40, if light then SignText.outline(h * 40, 4) else 0)
end
board("sewer valve plate", "III", 2.8, 1.5, true)
board("sewer lift", "GOING DOWN", 5.6, 2.2, true)
board("sewer lift", "NO POWER", 5.6, 2.2, true)
board("sewer flood gate", "FLOOD GATE", 7, 1.4, false)
board("Rat Joe vault door", "JOE'S VAULT", 19.2, 2.4, true)
board("Rat Joe cistern lift", "LIFT UP", 7.4, 2.4, true)
board("Rat Joe crown room", "KING JOE", 12, 2.2, true)
board("Rat Joe crown room", "SLUDGECAT", 6.4, 1.6, true)
board("Rat Joe vault", "SEWER KING", 12, 2.2, true)
lettered("Rat Joe vault", "GusPage", "If you're reading this, you beat Joe. Don't be hard on him. He was only ever hungry. Gus", "PermanentMarker", 3.4 * 40, 2.5 * 40, 0)

print(`\{"metrics":\{{table.concat(out, ",")}},"pieces":[{table.concat(pieces, ",")}],"blank":[{table.concat(blank, ",")}],"facing":[{table.concat(facing, ",")}]}`)
