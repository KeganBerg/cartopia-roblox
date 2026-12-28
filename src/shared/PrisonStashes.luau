--!strict
-- What Blackgull's inmates hid: 15 stashes, one in each of the island's places (Kegan approved them
-- 2026-12-27): find them all for 75,000 coins, 750 gems and the Jailbird Stripes paint.
--
-- A set of finds like 1955's postcards (shared/Finds): server/PrisonStashes decides when a player has
-- reached one, kept with their side quests ("stash.<id>"); client/PrisonStashes draws the ones they
-- haven't found and the counter, only on the island; client/Panels/Stashes is the tracker it opens,
-- client/Popups/Stashes the prize card. Each one's a thing somebody made or took: how it looks is here
-- too (Stashes.pieces). tests/prison checks every one stands clear, over something to stand on.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Finds = shared("Finds")
local Gull = shared("Blackgull")
local Kit = shared("PrisonKit")
local Places = shared("PrisonPlaces")
local Insides = shared("PrisonInsides")
local Deep = shared("PrisonDeep")
local Rooms = shared("PrisonRooms")

local Stashes = {}

Stashes.PRIZE = { coins = 75000, gems = 750, skin = "jailbird", skinName = "Jailbird Stripes" }
Stashes.REACH = 7
Stashes.KEY = "stash."
Stashes.PRIZE_KEY = "stashPrize.paid"
Stashes.PAINT_KEY = "stashPrize.paint"
Stashes.ATTR = "PrisonStashes"
Stashes.REMOTE = "PrisonStash"

Stashes.AREAS = { "On the Way", "In the Yard", "Indoors", "Outside the Wall" }
Stashes.ICONS = { ["On the Way"] = "🌊", ["In the Yard"] = "🏀", ["Indoors"] = "🚪", ["Outside the Wall"] = "⛰️" }

local UP = 2.6 -- a stash's middle over what you stand on
local list = {} :: { any }
-- (name: what it is, once found.)
local function add(area: string, id: string, name: string, hint: string, x: number, y: number, z: number)
	table.insert(list, { id = id, area = area, name = name, hint = hint, kind = id, x = x, y = y + UP, z = z })
end
local function isle(area: string, id: string, name: string, hint: string, u: number, v: number, y: number?)
	local x, z = Gull.fromIsland(u, v)
	add(area, id, name, hint, x, y or Gull.sample(x, z).h, z)
end

do
	local x, z, tx, tz = Gull.at(Gull.ROAD, 1210)
	add("On the Way", "bottle", "Message in a Bottle", "Washed up on the low tide road", x - tz * 7, Gull.ROAD_Y + Places.DECK, z + tx * 7)
end
isle("On the Way", "hubcap", "Hub Cap of Coins", "In an empty space in the staff parking lot", -52, 288, Gull.TOP + 0.3)
isle("On the Way", "book", "The Visitor Book", "By the visitors' shelf at the main gate", 21.4, 230)
isle("In the Yard", "ball", "The Flat Basketball", "In a corner of the basketball court", 148, 104)
isle("In the Yard", "coal", "The Fake Coal", "One lump by the coal store isn't coal", -176, 162)
isle("Indoors", "radio", "The Loaf Radio", "Behind the canteen's counter, with the bread", -147, -22, Insides.FLOOR)
isle("Indoors", "hollow", "The Hollow Book", "In the corner of the library", -190, -93, Insides.FLOOR)
isle("Indoors", "chess", "The Soap Chess Set", "Among Cell Block C's laundry", Rooms.STASH.u, Rooms.STASH.v, Gull.TOP + Rooms.LIP)
isle("Indoors", "plate", "The HI MOM Plate", "By the racks in the plate shop", 82.4, -101, Insides.FLOOR)
isle("Indoors", "tin", "The Cookie Tin", "By the tea table in the control room", 180, -98, Insides.FLOOR)
do
	local at = Deep.at("horn", Deep.HORN_STASH.u, Deep.HORN_STASH.y, Deep.HORN_STASH.v)
	add("Outside the Wall", "plugs", "The Keeper's Earplugs", "At the top of the foghorn's stairs", at.x, at.y, at.z)
end
isle("Outside the Wall", "whistle", "The Golden Whistle", "By the warden's fire", 287, 58, Insides.FLOOR)
isle("Outside the Wall", "spoon", "The Digging Spoon", "Between the beds of the warden's garden", Places.GARDEN.stash.u, Places.GARDEN.stash.v)
isle("Outside the Wall", "brush", "The Painter's Can", "Who painted 313? Look under the water tower", -286, -24)
isle("Outside the Wall", "gulls", "The Gulls' Hoard", "On the gull rocks, when the tide is low", Gull.GULLS.x + 2, Gull.GULLS.z + 3)
Stashes.LIST = list

-- ---- How each looks, about its middle ---------------------------------------------------------------------

type Out = { { [string]: any } }
local box, post, rod = Kit.box, Kit.post, Kit.rod
local HALF_PI = math.pi / 2
local GOLD, STEEL, CREAM, IRON = "#e2b23a", "#aeb8c2", "#f4ead0", "#2a323b"

local MAKE: { [string]: (Out) -> () } = {
	bottle = function(o)
		post(o, "Bottle", 0, -1.3, 0, 1.9, 1.3, "#7fc9a8", "SmoothPlastic", { t = 0.35 })
		box(o, "BottleShoulder", "Egg", 0, 0.6, 0, 1.3, 0.9, 1.3, "#7fc9a8", "SmoothPlastic", { t = 0.35 })
		post(o, "BottleNeck", 0, 0.8, 0, 0.8, 0.5, "#7fc9a8", "SmoothPlastic", { t = 0.35 })
		post(o, "BottleCork", 0, 1.5, 0, 0.5, 0.46, "#b98a5a", "Wood")
		post(o, "BottleMap", 0, -1.1, 0, 1.5, 0.7, CREAM, "SmoothPlastic")
		post(o, "BottleRibbon", 0, -0.4, 0, 0.24, 0.76, "#c43f3a", "Fabric")
	end,
	hubcap = function(o)
		post(o, "HubCap", 0, -0.9, 0, 0.3, 3, STEEL, "Metal")
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			box(o, "HubRim", "Egg", math.cos(a) * 1.45, -0.5, math.sin(a) * 1.45, 0.9, 0.5, 0.9, STEEL, "Metal")
		end
		for k = 0, 13 do
			local a, r = k * 2.4, 0.2 + (k % 7) * 0.13
			box(o, "HubCoin", "Cylinder", math.cos(a) * r, -0.45 + k * 0.06, math.sin(a) * r, 0.14, 0.8, 0.8, if k % 3 == 0 then "#ffd76a" else GOLD, "Metal", { rz = HALF_PI + math.sin(k) * 0.5 })
		end
	end,
	book = function(o)
		box(o, "BookCover", "Block", 0, 0, 0, 2.3, 2.9, 0.7, "#234a3c", "Fabric")
		box(o, "BookPages", "Block", 0.1, 0, 0, 2.2, 2.6, 0.5, CREAM, "SmoothPlastic")
		box(o, "BookSpine", "Block", -1.15, 0, 0, 0.14, 2.94, 0.76, "#183629", "Fabric")
		box(o, "BookTitle", "Block", 0.05, 0.4, -0.37, 1.8, 0.9, 0.05, GOLD, "Metal", { text = "VISITORS", tc = "#1d2530", ts = "none", noFrame = true, dressed = true, pad = 0.08 })
		rod(o, "BookPen", { 0.9, -1.2, -0.5 }, { 1.4, 1.5, -0.5 }, 0.16, "#c43f3a", "SmoothPlastic")
	end,
	ball = function(o)
		box(o, "FlatBall", "Egg", 0, -0.4, 0, 2.7, 1.7, 2.7, "#d9782f", "SmoothPlastic")
		box(o, "BallDent", "Egg", 0.2, 0.42, 0, 1.7, 0.3, 1.6, "#b8611f", "SmoothPlastic")
		for _, q in { 0, HALF_PI } do
			box(o, "BallSeam", "Egg", 0, -0.4, 0, 2.74, 1.74, 0.12, IRON, "SmoothPlastic", { ry = q })
		end
		box(o, "BallNote", "Block", 0.2, 0.9, 0, 1, 0.9, 0.06, CREAM, "SmoothPlastic", { rz = 0.2 })
	end,
	coal = function(o)
		-- A lump of coal in two halves, hollow and full of keys: facets at odd angles, the lid tipped back.
		for _, q in {
			{ 0, -0.75, 0, 2.7, 0.9, 2.1, 0.2, 0.06, 1 },
			{ -0.7, -0.6, 0.1, 1.5, 1.2, 1.9, 0.8, 0.3, 2 },
			{ 0.8, -0.62, -0.05, 1.4, 1.1, 1.8, -0.7, -0.26, 3 },
			{ -0.15, 0.75, 0.95, 2.4, 1.5, 0.8, 0.12, 0.2, 1 },
			{ 0.65, 0.7, 1, 1.3, 1.5, 0.9, -0.5, -0.4, 2 },
			{ -0.85, 0.55, 0.95, 1.1, 1.3, 0.9, 0.6, 0.5, 3 },
		} do
			box(o, "FakeCoal", "Block", q[1], q[2], q[3], q[4], q[5], q[6], ({ "#2b3036", "#20242a", "#373d45" })[q[9]], "Slate", { ry = q[7], rz = q[8] })
		end
		box(o, "CoalHollow", "Egg", 0, -0.2, 0, 1.9, 0.5, 1.4, "#c9962e", "Metal")
		box(o, "CoalHollow", "Egg", 0, 0.75, 0.56, 1.7, 1.2, 0.3, "#c9962e", "Metal")
		for k = -1, 1 do
			local x, z, turn = k * 0.56, -0.1 + math.abs(k) * 0.12, k * 0.3
			box(o, "CoalKeyBow", "Cylinder", x, 0.74, z, 0.12, 0.44, 0.44, "#ffd76a", "Metal", { ry = HALF_PI + turn })
			box(o, "CoalKeyHole", "Cylinder", x, 0.76, z, 0.15, 0.2, 0.2, "#3a2a10", "Metal", { ry = HALF_PI + turn })
			box(o, "CoalKeyStem", "Block", x, 0.26, z, 0.12, 0.6, 0.1, "#ffd76a", "Metal", { ry = turn })
			box(o, "CoalKeyTooth", "Block", x + 0.11 * math.cos(turn), 0.2, z - 0.11 * math.sin(turn), 0.16, 0.12, 0.08, "#ffd76a", "Metal", { ry = turn })
		end
	end,
	radio = function(o)
		box(o, "RadioLoaf", "Egg", 0, 0, 0, 3.2, 1.9, 1.9, "#c98a4a", "SmoothPlastic")
		for k = -1, 1 do
			box(o, "LoafCut", "Egg", k * 0.7, 0.84, 0, 0.24, 0.3, 1.1, "#f0d9a8", "SmoothPlastic", { ry = 0.3 })
		end
		box(o, "RadioFace", "Block", 0, -0.05, -0.8, 1.7, 1, 0.4, "#3a4650", "Metal")
		box(o, "RadioDial", "Block", 0, 0.18, -1.02, 1.3, 0.3, 0.05, "#ffe2a0", "Neon")
		for _, s in { -0.45, 0.45 } do
			box(o, "RadioKnob", "Cylinder", s, -0.3, -1.05, 0.16, 0.36, 0.36, GOLD, "Metal", { ry = HALF_PI })
		end
		rod(o, "RadioAerial", { 0.9, 0.6, 0 }, { 1.7, 2.1, 0 }, 0.1, STEEL, "Metal")
	end,
	hollow = function(o)
		box(o, "HollowBase", "Block", 0, -0.6, 0, 2.7, 0.7, 2, "#8a2f34", "Fabric")
		box(o, "HollowPages", "Block", 0, -0.2, 0, 2.5, 0.3, 1.8, CREAM, "SmoothPlastic")
		box(o, "HollowInside", "Block", 0, -0.04, 0, 1.7, 0.06, 1.1, "#3a2a1c", "SmoothPlastic")
		local lid = box(o, "HollowLid", "Block", 0, 0.6, 1.05, 2.7, 2, 0.24, "#8a2f34", "Fabric")
		lid.rx = 0.25
		rod(o, "HollowFile", { -0.7, 0.1, 0.1 }, { 0.6, 0.1, -0.2 }, 0.22, STEEL, "Metal")
		rod(o, "HollowHandle", { 0.5, 0.1, -0.18 }, { 1, 0.1, -0.3 }, 0.32, "#a86a3a", "Wood")
	end,
	chess = function(o)
		box(o, "ChessBoard", "Block", 0, -0.9, 0, 3, 0.24, 3, "#5f452e", "Wood")
		for a = 0, 3 do
			for b = 0, 3 do
				box(o, "ChessSquare", "Block", -1.05 + a * 0.7, -0.76, -1.05 + b * 0.7, 0.7, 0.06, 0.7, if (a + b) % 2 == 0 then CREAM else "#8a6440", "Wood")
			end
		end
		-- Its men, cut from two bars of soap: a king, a queen, castles and pawns, each wide at the foot.
		local GREEN, PINK = "#8fd0c4", "#f3b8c8"
		for _, q in {
			{ "king", -1.05, -1.05, PINK },
			{ "castle", 1.05, -1.05, GREEN },
			{ "pawn", -0.35, -0.35, GREEN },
			{ "pawn", 1.05, 0.35, PINK },
			{ "queen", 0.35, 1.05, GREEN },
			{ "castle", -1.05, 1.05, PINK },
		} do
			local kind, x, z, c = q[1] :: string, q[2] :: number, q[3] :: number, q[4] :: string
			local big = kind ~= "pawn"
			local y = -0.73
			local function ring(h: number, w: number)
				post(o, "SoapRing", x, y, z, h, w, c, "SmoothPlastic")
				y += h
			end
			ring(0.14, 0.62)
			ring(0.12, 0.52)
			ring(if big then 0.2 else 0.12, 0.4)
			if kind == "castle" then
				ring(0.3, 0.36)
				ring(0.16, 0.54)
				for k = 0, 3 do
					local a = k * HALF_PI + HALF_PI / 2
					box(o, "SoapCrenel", "Block", x + math.cos(a) * 0.19, y + 0.07, z + math.sin(a) * 0.19, 0.14, 0.16, 0.14, c, "SmoothPlastic")
				end
			elseif kind == "pawn" then
				ring(0.07, 0.44)
				box(o, "SoapPawn", "Ball", x, y + 0.14, z, 0.38, 0.38, 0.38, c, "SmoothPlastic")
			else
				ring(0.36, 0.32)
				ring(0.08, 0.5)
				ring(0.14, 0.38)
				ring(0.1, 0.5)
				if kind == "king" then
					box(o, "SoapCross", "Block", x, y + 0.2, z, 0.12, 0.42, 0.12, c, "SmoothPlastic")
					box(o, "SoapCross", "Block", x, y + 0.24, z, 0.36, 0.12, 0.12, c, "SmoothPlastic")
				else
					for k = 0, 5 do
						local a = k * math.pi / 3
						box(o, "SoapCrown", "Block", x + math.cos(a) * 0.2, y + 0.08, z + math.sin(a) * 0.2, 0.1, 0.2, 0.1, c, "SmoothPlastic")
					end
				end
			end
		end
	end,
	plate = function(o)
		box(o, "MumPlate", "Block", 0, 0, 0, 4, 1.9, 0.16, "#f4f0e4", "Metal", { text = "HI MOM", tc = "#1d2530", ts = "none", noFrame = true, dressed = true, pad = 0.12 })
		box(o, "MumBack", "Block", 0, 0, 0.12, 4.2, 2.1, 0.14, "#1d2530", "Metal")
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(o, "MumBolt", "Ball", a * 1.8, b * 0.75, -0.1, 0.22, 0.22, 0.22, STEEL, "Metal")
			end
		end
	end,
	tin = function(o)
		post(o, "BiscuitTin", 0, -0.9, 0, 1.3, 2.6, "#3f6fa8", "Metal")
		post(o, "TinBand", 0, -0.5, 0, 0.4, 2.66, GOLD, "Metal")
		local lid = box(o, "TinLid", "Cylinder", 0.9, 0.7, 0, 0.24, 2.7, 2.7, "#355f92", "Metal")
		lid.rz = 0.5
		for k = 0, 4 do
			box(o, "Biscuit", "Cylinder", math.cos(k * 1.3) * 0.6, 0.45, math.sin(k * 1.3) * 0.6, 0.2, 0.9, 0.9, "#d9a45f", "SmoothPlastic", { rz = HALF_PI + math.sin(k * 2) * 0.4 })
		end
	end,
	plugs = function(o)
		for _, s in { -1, 1 } do
			post(o, "EarPlug", s * 0.7, -0.9, 0, 1.2, 0.8, "#ff9a3c", "SmoothPlastic")
			box(o, "EarPlugTip", "Egg", s * 0.7, 0.3, 0, 0.8, 0.9, 0.8, "#ffb35f", "SmoothPlastic")
		end
		-- (The cord that joins them, hanging in a loop.)
		local last = { -0.7, -0.85, 0 }
		for k = 1, 10 do
			local a = k / 10 * math.pi
			local q = { -0.7 * math.cos(a), -0.85 - 0.8 * math.sin(a), 0 }
			rod(o, "PlugString", last, q, 0.14, "#3f8fd0", "Fabric")
			last = q
		end
	end,
	whistle = function(o)
		box(o, "WhistleBody", "Cylinder", -0.4, 0, 0, 1, 1.8, 1.8, GOLD, "Metal", { ry = HALF_PI })
		box(o, "WhistleMouth", "Block", 0.8, 0.5, 0, 1.8, 0.8, 0.9, GOLD, "Metal")
		box(o, "WhistleSlot", "Block", 0.3, 0.92, 0, 0.5, 0.1, 0.7, "#4a3a14", "SmoothPlastic")
		box(o, "WhistlePea", "Ball", -0.4, 0, -0.5, 0.5, 0.5, 0.5, "#8a6a1c", "Metal")
		-- (Its cord, in a loop through the ring at the back.)
		local last = { -1.25, 0.35, 0 }
		for k = 1, 12 do
			local a = k / 12 * math.pi * 2
			local q = { -1.25 - 0.5 * (1 - math.cos(a)) + 0.35 * math.sin(a), 0.35 + 0.75 * (1 - math.cos(a)) + 0.25 * math.sin(a), 0 }
			rod(o, "WhistleCord", last, q, 0.14, "#c43f3a", "Fabric")
			last = q
		end
	end,
	spoon = function(o)
		rod(o, "SpoonStem", { 0, -0.2, 0 }, { 0, 1.7, 0 }, 0.3, STEEL, "Metal")
		box(o, "SpoonBowl", "Egg", 0, -0.9, 0, 1.2, 1.7, 0.34, STEEL, "Metal")
		box(o, "SpoonDip", "Egg", 0, -0.9, -0.12, 0.8, 1.2, 0.24, "#8f9aa6", "Metal")
		box(o, "SpoonMud", "Egg", 0.1, -1.5, 0, 0.9, 0.6, 0.5, "#5f452e", "Ground")
		post(o, "SpoonGrip", 0, 1, 0, 0.9, 0.42, "#c43f3a", "Fabric")
	end,
	brush = function(o)
		post(o, "PaintTin", -0.3, -1.2, 0, 1.6, 1.7, STEEL, "Metal")
		post(o, "PaintTop", -0.3, 0.36, 0, 0.1, 1.5, "#f4f0e4", "SmoothPlastic")
		box(o, "PaintDrip", "Egg", -0.3, -0.2, -0.84, 0.5, 1.4, 0.14, "#f4f0e4", "SmoothPlastic")
		rod(o, "BrushHandle", { 0.4, 0.8, 0 }, { 1.1, 2.2, 0 }, 0.3, "#c43f3a", "Wood")
		rod(o, "BrushHair", { 0, 0.1, 0 }, { 0.42, 0.84, 0 }, 0.6, "#f4f0e4", "Fabric")
	end,
	gulls = function(o)
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			rod(o, "HoardTwig", { math.cos(a) * 1.5, -0.9, math.sin(a) * 1.5 }, { math.cos(a + 1) * 1.6, -0.4, math.sin(a + 1) * 1.6 }, 0.28, if k % 2 == 0 then "#8a7350" else "#6f5b3d", "Wood")
		end
		box(o, "HoardBed", "Egg", 0, -0.8, 0, 2.8, 0.7, 2.8, "#6b6a45", "Grass")
		for k = 0, 2 do
			box(o, "HoardKeyRing", "Cylinder", -0.6 + k * 0.6, -0.2, 0.3 - k * 0.3, 0.12, 0.8, 0.8, GOLD, "Metal", { rz = HALF_PI + 0.3 * k, ry = k })
		end
		box(o, "HoardWatch", "Cylinder", 0.7, 0, 0.5, 0.2, 0.9, 0.9, "#ffd76a", "Metal", { rz = 1.2 })
		box(o, "HoardGem", "Ball", -0.3, 0.1, -0.5, 0.6, 0.6, 0.6, "#5fd0e8", "Neon")
		rod(o, "HoardSpoon", { 0.2, -0.3, -0.2 }, { 1, 0.9, -0.6 }, 0.18, STEEL, "Metal")
	end,
}
function Stashes.pieces(kind: string): Out
	local out: Out = {}
	MAKE[kind](out)
	return out
end

return Finds.dress(Stashes)
