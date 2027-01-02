--!strict
-- Side Quests: missions out past the mountains, in the farmland and Downtown Highvale (shared/
-- Landscape, shared/Downtown). Plain arithmetic, so the tests and the server share it:
-- server/SideQuests checks where players are and pays; client/SideQuests draws the quest givers,
-- the markers and the tracker.
--
-- A Side Quest starts when you walk or drive up to its giver (a ❗ over their head) and is a few
-- spots to reach in order, then back to the giver. A secret Side Quest has no giver: it starts at
-- a clue you happen on, and each spot's note sends you to the next; the last one earns a title.
--
-- Rewards (Kegan, 2026-12-11, "like a daily goals chest"): each pays once, 600 coins + 200 per
-- level; a secret one also pays 15 gems and its title. Ids are saved: never rename them.

local roblox: any = (getfenv(1) :: any).game
local Landscape = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Landscape"))
		else (require :: any)("./Landscape")
) :: any

local Story = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Story"))
		else (require :: any)("./Story")
) :: any
local Sewer = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Sewer"))
		else (require :: any)("./Sewer")
) :: any

local GusPipes = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GusPipes"))
		else (require :: any)("./GusPipes")
) :: any

local IceCave = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IceCave"))
		else (require :: any)("./IceCave")
) :: any

local Catacombs = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Catacombs"))
		else (require :: any)("./Catacombs")
) :: any

local Cove = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Cove"))
		else (require :: any)("./Cove")
) :: any

local Baked = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Baked"))
		else (require :: any)("./Baked")
) :: any

local FarmProps = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FarmProps"))
		else (require :: any)("./FarmProps")
) :: any

local Skyframe = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Skyframe"))
		else (require :: any)("./Skyframe")
) :: any
local SkyRun = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SkyRun"))
		else (require :: any)("./SkyRun")
) :: any
local CityKey = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CityKey"))
		else (require :: any)("./CityKey")
) :: any
local Lantern = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Lantern"))
		else (require :: any)("./Lantern")
) :: any
local StarCircle = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StarCircle"))
		else (require :: any)("./StarCircle")
) :: any
local ThemePark = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ThemePark"))
		else (require :: any)("./ThemePark")
) :: any

local CityQuests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CityQuests"))
		else (require :: any)("./CityQuests")
) :: any

local CampQuests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CampQuests"))
		else (require :: any)("./CampQuests")
) :: any

local Museum = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Museum"))
		else (require :: any)("./Museum")
) :: any

local Phantom = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Phantom"))
		else (require :: any)("./Phantom")
) :: any

local Bunker = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Bunker"))
		else (require :: any)("./Bunker")
) :: any

local MidnightRun = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MidnightRun"))
		else (require :: any)("./MidnightRun")
) :: any

local DesertQuests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DesertQuests"))
		else (require :: any)("./DesertQuests")
) :: any
local SnowQuests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SnowQuests"))
		else (require :: any)("./SnowQuests")
) :: any
local IslandQuests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IslandQuests"))
		else (require :: any)("./IslandQuests")
) :: any

local Vale = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Vale"))
		else (require :: any)("./Vale")
) :: any
local CliffLab = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CliffLab"))
		else (require :: any)("./CliffLab")
) :: any
local ValePlaces = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ValePlaces"))
		else (require :: any)("./ValePlaces")
) :: any
local ValleyPlaces = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ValleyPlaces"))
		else (require :: any)("./ValleyPlaces")
) :: any
local Gull = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Blackgull"))
		else (require :: any)("./Blackgull")
) :: any
local Prison = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Prison"))
		else (require :: any)("./Prison")
) :: any
local Mine = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Mine"))
		else (require :: any)("./Mine")
) :: any
local Motor = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MotorMuseum"))
		else (require :: any)("./MotorMuseum")
) :: any
local Breakaway = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Breakaway"))
		else (require :: any)("./Breakaway")
) :: any
local MotorNight = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MotorNight"))
		else (require :: any)("./MotorNight")
) :: any
local Serpent = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Serpent"))
		else (require :: any)("./Serpent")
) :: any
local Forge = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Forge"))
		else (require :: any)("./Forge")
) :: any
local ForgePlaces = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ForgePlaces"))
		else (require :: any)("./ForgePlaces")
) :: any
local ValeCaves = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ValeCaves"))
		else (require :: any)("./ValeCaves")
) :: any
local ValeWing = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ValeWing"))
		else (require :: any)("./ValeWing")
) :: any
local IslandTemple = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IslandTemple"))
		else (require :: any)("./IslandTemple")
) :: any

local Sandglass = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Sandglass"))
		else (require :: any)("./Sandglass")
) :: any
local SandglassCity = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SandglassCity"))
		else (require :: any)("./SandglassCity")
) :: any

local function one(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Mansion = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Mansion"))
		else (require :: any)("./Mansion")
) :: any
local MansionRooms = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MansionRooms"))
		else (require :: any)("./MansionRooms")
) :: any
local MansionPuzzles = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MansionPuzzles"))
		else (require :: any)("./MansionPuzzles")
) :: any
local Past = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Past"))
		else (require :: any)("./Past")
) :: any
local Route55 = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Route55"))
		else (require :: any)("./Route55")
) :: any
local Metro = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Metro"))
		else (require :: any)("./Metro")
) :: any
local OldTown = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("OldTown"))
		else (require :: any)("./OldTown")
) :: any
-- (Fathom's shared modules by name.)
local function fathomPart(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end
local Fathom = fathomPart("Fathom")

local SideQuests = {}

SideQuests.PAY = { coins = 600, coinsPerLevel = 200, secretBucks = 15 }
SideQuests.REACH = 16 -- studs from a spot (across the ground) that count as reaching it
SideQuests.DONE = 99 -- the step a finished quest is on

-- band: for a spot above or below another place (the sewer under Velora, the ice cave in the pass), the
-- heights the player's middle (HumanoidRootPart) must be between to count as there.
-- needs: a flag the server must have set for the player first (e.g. "IceVault": the ice cave's vault is open).
-- hidden: no sparkle clue at it until you're right by it (a spot that's the secret to find).
-- reach: closer than REACH (a strongbox inside a crane cab: not from the deck outside it).
-- timed: seconds to get here from the step before (a fare before the meter runs out); the server
-- starts the clock as the step before is reached (or, run out, as you go back to where the run
-- starts: restart) and the step needs its flag "Leg:<quest id>" (server/SideQuests).
-- late: what the tracker says once a timed step's time has run out. restart: "giver" (back to the
-- giver for another go: Auntie Mei's hot basket) or, by default, the step before.
-- quiet: no glowing column at it (a spot to search for: the desert's lost bones, the lost hiker).
-- finder: a card of its own (the bone finder's, client/DesertQuests; the snowplough's,
-- client/SnowQuests) stands in for the tracker on this step.
-- track: how far from it the tracker shows, in the desert and at the resort (places further apart).
export type Step = { x: number, y: number, z: number, text: string, band: { number }?, valve: string?, needs: string?, hidden: boolean?, reach: number?, timed: number?, late: string?, restart: string?, anywhere: boolean?, early: boolean?, chase: boolean?, quiet: boolean?, finder: boolean?, track: number? }
export type Quest = {
	id: string,
	name: string,
	secret: boolean,
	giver: { name: string, x: number, y: number, z: number, say: string }?,
	steps: { Step },
	finish: string, -- said when it's done
	title: string?, -- a secret one's title
	pay: { coins: number, coinsPerLevel: number, bucks: number? }?, -- its own reward (Kegan's), not PAY
	stay: boolean?, -- a giver's quest that ends at its last spot (no going back to the giver)
	driving: boolean?, -- starts only with the player in their car (its first step's clock runs at once)
	covers: string?, -- shared/Story: the townsperson's quest whose giver this mission's stands in for
	roams: boolean?, -- it has no spot of its own to point at (the Breakaway: shared/MapHints says where)
	-- A giver's quest they only offer once another's come this far (Old Silas's errands, once
	-- you've opened his shack's chest: walking up to him starts his secret first).
	after: { id: string, step: number }?,
	-- What else it gives (server pays it). A secret's prize bundle (Kegan's OP prizes, 2026-12-18:
	-- its own car, big coins and gems, its title and a luck aura) has an aura: the server pays the
	-- bundle once, also to players who finished the quest before the bundle was added.
	prize: { car: string?, trophy: string?, theme: string?, aura: string?, coins: number?, gems: number? }?,
}

local function ground(x: number, z: number): number
	return Landscape.sample(x, z).h
end

local function spot(x: number, z: number, text: string): Step
	return { x = x, y = ground(x, z), z = z, text = text }
end

-- A farm's gate (where its drive meets the road) and a point in its yard, u along and v back.
local function farmAt(f: any, u: number, v: number): (number, number)
	return f.x + f.ax * u + f.ox * v, f.z + f.az * u + f.oz * v
end

-- A farm as the quests name it, so you can find it (Kegan, 2026-12-18): its name and how to know
-- it from the road, "Quill Field Dairy (green barn, giant sheep at the gate)" (shared/FarmProps).
local function farmWords(f: any): string
	return FarmProps.words(f.kind, f.seed)
end
SideQuests.farmWords = farmWords

-- The farm of a kind nearest the way (dx, dz) from the world's middle.
local function farmToward(kind: string, dx: number, dz: number): any
	local best, bestD = nil, -math.huge
	for _, f in Landscape.FARMS do
		if f.kind == kind then
			local r = math.sqrt(f.x * f.x + f.z * f.z)
			local d = (f.x * dx + f.z * dz) / r
			if d > bestD then
				best, bestD = f, d
			end
		end
	end
	return best or Landscape.FARMS[1]
end

-- A point in the middle of the field out beyond a farm, at (u, v) from its yard.
-- (Never in the rim's rock at the world's edge: brought back toward the farm onto the open scree
-- in front of the cliffs.)
local function field(f: any, u: number, v: number): (number, number)
	local x, z = farmAt(f, u, v)
	while v > 0 and Landscape.inRock(x, z, 30) do
		v -= 10
		x, z = farmAt(f, u, v)
	end
	return x, z
end

-- Whether a circle r across round (u, v) in a farm's yard is clear of what stands there
-- (FarmProps.pieces: its house, barn, tractor, fences, trees... anything on the ground).
local farmPieces: { [any]: { any } } = {}
local function clearIn(f: any, u: number, v: number, r: number): boolean
	local list = farmPieces[f]
	if not list then
		list = FarmProps.pieces(f.kind, f.seed, nil)
		farmPieces[f] = list
	end
	for _, p in list do
		if p.lod ~= "mid" and p.y - p.h / 2 < 5 and p.y + p.h / 2 > 0.3 then
			local ry = p.ry or 0
			local c, s = math.cos(ry), math.sin(ry)
			local du, dv = u - p.u, v - p.v
			-- (A piece's own (a, b) sits at (a c + b s, -a s + b c) in the yard: FarmProps' put.)
			local a, b = du * c - dv * s, du * s + dv * c
			if math.abs(a) < p.w / 2 + r and math.abs(b) < p.d / 2 + r then
				return false
			end
		end
	end
	return true
end

-- The nearest clear spot (r across) to (u, v) in a farm's yard, trying a little to each side.
local function clearNear(f: any, u: number, v: number, r: number): (number, number)
	for ring = 0, 8 do
		for _, du in (if ring == 0 then { 0 } else { ring * 3, -ring * 3 }) do
			for _, dv in { 0, -3, 3, -6 } do
				if clearIn(f, u + du, v + dv, r) then
					return u + du, v + dv
				end
			end
		end
	end
	return u, v
end

-- A giver stands at their farm's yard front, on a clear spot. (ax, az, ox, oz: their farm's way
-- along the road and into the yard; u, v: where in it they stand; for what stands round them:
-- shared/QuestProps, SideQuests.clear.)
local function giverAt(f: any, name: string, say: string, thanks: string): any
	local u, v = clearNear(f, 0, -46, 8)
	local x, z = farmAt(f, u, v)
	return { name = name, x = x, y = f.y, z = z, say = say, thanks = thanks, ax = f.ax, az = f.az, ox = f.ox, oz = f.oz, farm = f, u = u, v = v }
end

SideQuests.clearInFarm = clearNear

-- Whether (du, dv) from a giver (in their farm's frame) is clear r across, and the nearest that is.
function SideQuests.clearNear(giver: any, du: number, dv: number, r: number): (number, number)
	if not giver.farm then
		return du, dv
	end
	local u, v = clearNear(giver.farm, giver.u + du, giver.v + dv, r)
	return u - giver.u, v - giver.v
end

local function build(): { Quest }
	local quests: { Quest } = {}
	local lines = Landscape.CITY_LINES
	local cy = Landscape.CITY_Y
	-- Downtown's corners of blocks, by line index (i, j), a little in off the street.
	local function corner(i: number, j: number, du: number, dv: number): (number, number)
		return lines[i] + du, lines[j] + dv
	end

	-- 1. Runaway cows: three cows got out of a dairy; find each, then tell the farmer.
	do
		local f = farmToward("dairy", 1, 0)
		local ax, az = field(f, 260, 180)
		local bx, bz = field(f, -300, 240)
		local cx, cz = field(f, 40, 420)
		table.insert(quests, {
			id = "cows",
			name = "Runaway Cows",
			secret = false,
			giver = giverAt(f, "Farmer Mabel", "Three of my cows pushed through the fence! Can you find them?", "Daisy, Clover and Biscuit haven't left my side since. Thank you, dear!"),
			steps = {
				spot(ax, az, "Daisy's mooing over by the hedgerow."),
				spot(bx, bz, "Clover wandered off the other way."),
				spot(cx, cz, "Last one: Biscuit, out past the far field."),
			},
			finish = "All three home! You're a natural farmhand.",
		})
	end
	-- 2. Pie delivery: from an orchard to the fountain in Highvale Square.
	do
		local f = farmToward("orchard", -1, -0.2)
		-- (Where the mayor waits: on the lawn by the fountain, clear of the paths, benches and the
		-- season's snowmen or tulips at (16, 16) and (-16, -16): shared/Downtown.)
		local sx, sz = (lines[1] + lines[2]) / 2 + 16, (lines[1] + lines[2]) / 2 - 9
		table.insert(quests, {
			id = "pie",
			name = "Still Warm",
			secret = false,
			giver = giverAt(f, "Gran Otto", "My apple pie for the mayor! Get it to Highvale Square while it's warm.", "The mayor wants the recipe now. Ha! Never."),
			steps = { { x = sx, y = cy, z = sz, text = "Take the pie to Mayor Bellweather, by the fountain in Highvale Square." } },
			finish = "The mayor loved it. Here's a slice of the thanks.",
		})
	end
	-- 3. Scarecrow hats: four hats blown off along the Farm Loop.
	do
		local f = farmToward("windmill", 0, 1)
		local road = Landscape.ROADS[Landscape.FARM_ROAD]
		local steps = {}
		local n = #road
		local start = 1
		local best = math.huge
		for i, p in road do
			local d = (p[1] - f.x) ^ 2 + (p[2] - f.z) ^ 2
			if d < best then
				best, start = d, i
			end
		end
		local texts = { "One hat landed down the road.", "Another, further along the loop.", "The wind took one past the bend.", "The last hat, by the verge." }
		for k = 1, 4 do
			local p = road[(start - 1 + k * 70) % (n - 1) + 1]
			-- On the verge beside the road.
			table.insert(steps, spot(p[1] + 26 * math.sign(p[1]), p[2], texts[k]))
		end
		table.insert(quests, {
			id = "hats",
			name = "Hats Off",
			secret = false,
			giver = giverAt(f, "Pip the Miller", "The gale blew my scarecrows' hats all down the Farm Loop!", "Not a crow in sight since those hats went back on."),
			steps = steps,
			finish = "My scarecrows look proper again. Thank you!",
		})
	end
	-- 4. Courier: three parcels to downtown doors.
	do
		local gx, gz = (lines[1] + lines[2]) / 2 - 30, lines[1] - 22
		table.insert(quests, {
			id = "courier",
			name = "Rush Hour",
			secret = false,
			giver = { name = "Dex the Courier", x = gx, y = cy, z = gz, say = "I'm swamped! Three parcels, three doors downtown.", thanks = "Not one parcel late all week. Come drive for us any time!", ax = 1, az = 0, ox = 0, oz = 1 },
			steps = {
				(function(): Step
					local x, z = corner(3, 2, -24, 30)
					return { x = x, y = cy, z = z, text = "Parcel one: the green tower on 3rd." }
				end)(),
				(function(): Step
					local x, z = corner(4, 4, 30, -24)
					return { x = x, y = cy, z = z, text = "Parcel two: deep downtown, by the tallest towers." }
				end)(),
				(function(): Step
					local x, z = corner(2, 4, -24, -30)
					return { x = x, y = cy, z = z, text = "Last parcel: the corner shop on 2nd." }
				end)(),
			},
			finish = "Every parcel on time. You should drive for us!",
		})
	end
	-- 5. Hay run: bales to three farms round the loop.
	do
		local f = farmToward("hay", 0, -1)
		local others = {}
		for _, g in Landscape.FARMS do
			if g ~= f and g.kind ~= "hay" then
				table.insert(others, g)
			end
		end
		table.sort(others, function(a, b)
			return (a.x - f.x) ^ 2 + (a.z - f.z) ^ 2 < (b.x - f.x) ^ 2 + (b.z - f.z) ^ 2
		end)
		local steps = {}
		for k = 1, 3 do
			local g = others[k * 2 - 1] or others[k]
			local x, z = farmAt(g, 0, -44)
			local text = if k == 1 then `First load to the neighbours: {farmWords(g)}.` elseif k == 2 then `Next, {farmWords(g)} wants some too.` else `Last load, a bit further on: {farmWords(g)}.`
			table.insert(steps, { x = x, y = g.y, z = z, text = text, farm = g } :: any)
		end
		table.insert(quests, {
			id = "hay",
			name = "Hay Day",
			secret = false,
			giver = giverAt(f, "Farmer Juno", "Winter's here and my neighbours are short of hay. Run some over?", "Every barn on the loop's full thanks to you."),
			steps = steps,
			finish = "Every barn's full. Good hauling!",
		})
	end
	-- 6. Photo tour: the four gorges' farmland mouths.
	do
		local steps = {}
		local names = { "the north gorge", "the east gorge", "the south gorge", "the west gorge" }
		for k = 1, 4 do
			local g = Landscape.ROADS[Landscape.FARM_ROAD + k]
			local p = g[math.floor(#g * 0.85)]
			table.insert(steps, { x = p[1], y = p[3], z = p[2], text = `Snap the view from {names[k]}.` })
		end
		local f = farmToward("barn", -1, 0)
		table.insert(quests, {
			id = "photos",
			name = "Picture Perfect",
			secret = false,
			giver = giverAt(f, "Lu the Photographer", "I'm making a postcard set: one shot from every gorge!", "The postcards are selling out! Your shots are the best ones."),
			steps = steps,
			finish = "Four perfect postcards. Thank you!",
		})
	end

	-- Velora City's everyday quests (Kegan's approved plan, 2026-12-18; where everything is:
	-- shared/CityQuests). Each stop is on the street's sidewalk (band: not from the sewer under it).
	local function city(st: any, text: string, extra: { [string]: any }?): Step
		local out: Step = { x = st.x, y = st.y, z = st.z, text = text, band = CityQuests.BAND }
		for k, v in extra or {} do
			(out :: any)[k] = v
		end
		return out
	end
	local function cityGiver(st: any, name: string, say: string, thanks: string): any
		-- (Their frame: o out to the street the way they face, a along the shop front.)
		local ox, oz = math.sin(st.yaw), math.cos(st.yaw)
		return { name = name, x = st.x, y = st.y, z = st.z, say = say, thanks = thanks, ax = oz, az = -ox, ox = -ox, oz = -oz, city = true }
	end
	-- 7. Rush Hour Fares: Sal's cab is in the shop; drive his five fares, each before the meter runs out.
	do
		local f = CityQuests.fares()
		local steps: { Step } = {}
		for k, fare in f.fares do
			local lead = if k == 1 then "" else "At the kerb, the next fare waves you down. "
			table.insert(steps, city(fare.stop, `{lead}Fare {k} of 5: {fare.who} {fare.does} {fare.stop.name}. Drive there before the meter runs out!`, {
				timed = fare.time,
				late = `The meter ran out and {fare.who} got out to walk! Go back to where they got in to pick them up again.`,
			}))
		end
		table.insert(quests, {
			id = "fares",
			name = "Rush Hour Fares",
			secret = false,
			giver = cityGiver(f.sal, "Sal the Cabbie", "My cab's in the shop and five fares are waiting! Take them in your car, and beat the meter every time.", "Five fares, five big tips. You ever want to drive a cab, kid, you call me!"),
			steps = steps,
			finish = "Every fare on time! Sal hands over the tips.",
		})
	end
	-- 8. Dumpling Dash: Auntie Mei's four orders round Chinatown, each before it goes cold.
	do
		local d = CityQuests.dumplings()
		local steps: { Step } = {}
		for k, o in d.orders do
			table.insert(steps, city(o.stop, `Basket {k} of 4: hot dumplings for {o.name}. Quick, before they go cold!`, {
				timed = o.time,
				restart = "giver",
				late = "Too slow! The dumplings went cold. Back to Auntie Mei's for a hot basket.",
			}))
		end
		table.insert(quests, {
			id = "dumplings",
			name = "Dumpling Dash",
			secret = false,
			giver = cityGiver(d.mei, "Auntie Mei", "Four orders and my delivery boy is off sick! Hot dumplings, quick, before they go cold!", "Every basket got there steaming. You're family now!"),
			steps = steps,
			finish = "Four hot baskets, four happy shops! Mei pays you in coins and dumplings.",
		})
	end
	-- 9. Dockside Crates: five crates off Foreman Hank's pallet, each to its boat before the horn.
	do
		local c = CityQuests.crates()
		local WHERE = {
			"the trawler SALTY SUE, on the west quay",
			"the tug BIG BERTHA, along the lighthouse pier",
			"the tug LITTLE TOOT, at the end of the south quay",
			"the yacht SEA BREEZE, down the jetty",
			"the lighthouse, at the end of the pier",
		}
		local steps: { Step } = {}
		for k, b in c.boats do
			table.insert(steps, city(c.yard, `Crate {k} of 5: grab the crate stencilled {b.name} off Hank's pallet.`, { reach = 10 }))
			table.insert(steps, city(b.stop, `Carry it to {WHERE[k]}, before the horn!`, {
				timed = b.time,
				reach = 10,
				late = "HONK! The horn went and the crate missed its boat. Back to Hank's pallet for another go.",
			}))
		end
		table.insert(quests, {
			id = "crates",
			name = "Dockside Crates",
			secret = false,
			giver = cityGiver(c.hank, "Foreman Hank", "Tide's turning and five boats are waiting on their crates! Each one's stencilled with its boat. Beat the horn!", "Not one boat sailed short. Best hand on the docks!"),
			steps = steps,
			finish = "Five crates, five boats, no horns! Hank pays you off.",
		})
	end

	-- 10. Where's Biscuit?: Tess's dog's trail from the city's square, shop to shop.
	do
		local b = CityQuests.biscuit()
		local t = b.trail
		table.insert(quests, {
			id = "biscuit",
			name = "Where's Biscuit?",
			secret = false,
			giver = cityGiver(b.tess, "Tess", "My dog Biscuit slipped his lead and ran off after a smell! Can you follow his trail?", "Biscuit hasn't left my side since. Who's a good boy? You are!"),
			steps = {
				city(t[1].stop, `Muddy paw prints lead off the square. Follow them to {t[1].name}.`),
				city(t[2].stop, `Half a bagel and more paw prints! They head for {t[2].name}, where something smells of sausages.`),
				city(t[3].stop, `A bin knocked over and the sausages gone! Barking, over by {t[3].name}.`),
				city(t[4].stop, `A planter dug up and petals everywhere... and a happy bark from outside {t[4].name}. There he is!`),
			},
			finish = "Biscuit's home, wagging like mad!",
		})
	end
	-- 11. Busker's Blues: Leroy's guitar, its case and his strings, round the square.
	do
		local b = CityQuests.busker()
		local l = b.lost
		table.insert(quests, {
			id = "busker",
			name = "Busker's Blues",
			secret = false,
			giver = cityGiver(b.leroy, "Leroy", "Somebody walked off with my guitar while I got a coffee! The case and my new strings too. Help me find them?", "Sounds sweeter than ever. This next song's for you!"),
			steps = {
				city(l[1].stop, `Leroy's guitar was spotted leaning outside {l[1].name}. Go get it!`),
				city(l[2].stop, `Guitar back! Its case is under a table outside {l[2].name}.`),
				city(l[3].stop, `The case too! Last, his new strings: someone saw a pack outside {l[3].name}.`),
			},
			finish = "Leroy's playing again, and the crowd's throwing coins!",
		})
	end
	-- 12. Paint the Town: four colours from the shops for Zia's mural.
	do
		local p = CityQuests.paint()
		local sh = p.shops
		local C = CityQuests.COLOURS
		table.insert(quests, {
			id = "paint",
			name = "Paint the Town",
			secret = false,
			giver = cityGiver(p.zia, "Zia", "This big blank wall is crying out for a mural! I need four colours from the shops round here.", "Every time you pass that wall, it's your mural too!"),
			steps = {
				city(sh[1].stop, `{C[1].name} first: {sh[1].name} mixes it from crushed petals.`),
				city(sh[2].stop, `{C[2].name}: {sh[2].name} squeezes it fresh.`),
				city(sh[3].stop, `{C[3].name}: {sh[3].name} brews it strong.`),
				city(sh[4].stop, `Last, {C[4].name}: {sh[4].name} keeps a pot by the turntables. Then back to Zia!`),
			},
			finish = "The mural's up! The whole block's stopping to look.",
		})
	end
	-- 13. Mascot Mix-Up: Comet's costume, round downtown before tip-off.
	do
		local m = CityQuests.mascot()
		local pt = m.parts
		table.insert(quests, {
			id = "mascot",
			name = "Mascot Mix-Up",
			secret = false,
			giver = cityGiver(m.comet, "Comet", "Tip-off's soon and my costume's all over downtown! My head, my gloves, my tail and my shoes. Help!", "GO METEORS! Best game day ever, thanks to you."),
			steps = {
				city(pt[1].stop, `His big foam head was last seen outside {pt[1].name}.`),
				city(pt[2].stop, `Head found! His gloves are at {pt[2].name}: someone thought they were boxing gloves.`),
				city(pt[3].stop, `Gloves too! His tail's poking out of a bin by {pt[3].name}.`),
				city(pt[4].stop, `Last, his giant shoes, on the step at {pt[4].name}!`),
			},
			finish = "Comet's suited up just in time for tip-off!",
		})
	end
	-- 14. Cat Up a Tree: three cats up park trees, each to fetch from its bough (up a ladder, up a
	-- stack of crates, up a ladder a firefighter holds).
	do
		local c = CityQuests.cats()
		local HOW = {
			ladder = "Climb the ladder up to the bough and bring the cat down!",
			crates = "No ladder here: hop up the stack of crates to the bough!",
			crew = "Firefighter Jo's holding the ladder steady. Up you go!",
		}
		local steps: { Step } = {}
		for k, t in c.trees do
			local b = t.bough
			-- (On the bough: the player's middle a little over its top.)
			table.insert(steps, { x = b.x, y = b.y, z = b.z, reach = 5, band = { b.y + 0.5, b.y + 9 }, text = `Cat {k} of 3 is stuck up a tree in the park. {HOW[t.how]}` })
		end
		table.insert(quests, {
			id = "cats",
			name = "Cat Up a Tree",
			secret = false,
			giver = cityGiver(c.reyes, "Captain Reyes", "Three cats up three trees, and my crew's out on a call! You're a good climber, right?", "Three cats, not a scratch on them. We'll make a firefighter of you yet!"),
			steps = steps,
			finish = "All three cats safe and sound! Reyes gives you a fire helmet salute.",
		})
	end
	-- 15. Lost Hikers: Ranger Dale's three hikers, lost in the land round Ironcrag Ranger Station,
	-- each brought back in turn (the last one with you, back to Dale).
	do
		local h = CampQuests.hikers()
		local c = h.camp
		local function campGiver(st: any, name: string, say: string, thanks: string): any
			-- (Facing out of the camp, toward the farmland: QuestProps turns them to -o.)
			return { name = name, x = st.x, y = st.y, z = st.z, say = say, thanks = thanks, ax = c.ax, az = c.az, ox = c.ox, oz = c.oz, camp = c.kind }
		end
		local function wildStep(st: any, text: string): Step
			return { x = st.x, y = st.y, z = st.z, text = text, reach = 12 }
		end
		local home = h.home[1]
		local back = { x = home.x, y = home.y, z = home.z, reach = 12 }
		table.insert(quests, {
			id = "hikers",
			name = "Lost Hikers",
			secret = false,
			giver = campGiver(h.dale, "Ranger Dale", "Three hikers signed out on the trails yesterday and never signed back in. Find them before dark, will you?", "Everybody home, and nobody's ankle broken for good. You'd make a fine ranger."),
			steps = {
				wildStep(h.lost[1], "Bea's tent is pitched out west of the station, and she's lost her map. Find her!"),
				{ x = back.x, y = back.y, z = back.z, reach = back.reach, text = "Bea's twisted her ankle! She'll follow your lights. Bring her back to the station." },
				wildStep(h.lost[2], "Bea's safe by the stove. Marco climbed a rock out east to look for the trail. Go and find him!"),
				{ x = back.x, y = back.y, z = back.z, reach = back.reach, text = "Marco scrambles down off his rock, very glad to see you. Lead him back to the station." },
				wildStep(h.lost[3], "Two home! Juniper went south, chasing photos of the sunset. Follow the smoke of her campfire."),
			},
			finish = "Juniper packs up her camera and walks back in with you. All three hikers home!",
		})
	end
	-- 16. Birdwatch: Professor Wren's four rare birds, the golden eagle from the lookout tower's
	-- catwalk, then three round the lake's shore. Each one snapped as you reach it.
	do
		local b = CampQuests.birds()
		local c = b.camp
		local cw = b.catwalk
		local steps: { Step } = {
			{ x = cw.x, y = cw.y, z = cw.z, reach = 6, band = { cw.y + 0.5, cw.y + 10 }, text = "Climb the lookout tower. From the catwalk at its back, snap the golden eagle on the dead pine by the cliff!" },
		}
		local words = {
			"Snap! The eagle spreads its wings. Next, the great blue heron wading on the lake's west shore.",
			"Got the heron mid-step! A kingfisher's been seen perched on an old post further down the shore.",
			"A flash of blue, and the kingfisher's on film! Last one: the snowy owl, on a stump on the lake's south-west shore.",
		}
		for k, s in b.shore do
			table.insert(steps, { x = s.x, y = s.y, z = s.z, reach = 12, text = words[k] })
		end
		table.insert(quests, {
			id = "birds",
			name = "Birdwatch",
			secret = false,
			giver = { name = "Professor Wren", x = b.wren.x, y = b.wren.y, z = b.wren.z, say = "Four of the rarest birds in the land are about this week! Photograph them all for my book, would you?", thanks = "An eagle, a heron, a kingfisher AND a snowy owl! My book's going to be famous.", ax = c.ax, az = c.az, ox = c.ox, oz = c.oz, camp = c.kind },
			steps = steps,
			finish = "Four of the rarest birds in the land, all on film! Professor Wren is over the moon.",
		})
	end
	-- 17. Silas's Errands: his post from a Highvale hotel, lamp oil from a farm's gate and Gran
	-- Otto's pie, back to him at the quarry. (He's drawn by client/Catacombs; he offers this once
	-- you've opened his shack's chest, so walking up to him starts his secret first.)
	do
		local e = CampQuests.errands()
		local s = Catacombs.SILAS
		local otto: any = nil
		for _, q in quests do
			if q.id == "pie" then
				otto = q.giver
			end
		end
		local ou, ov = clearNear(otto.farm, otto.u + 9, otto.v + 2, 3.5)
		local px, pz = farmAt(otto.farm, ou, ov)
		local oil = farmToward("hay", -1, -0.3)
		local lu, lv = clearNear(oil, 14, -44, 3.5)
		local lx, lz = farmAt(oil, lu, lv)
		table.insert(quests, {
			id = "errands",
			name = "Silas's Errands",
			secret = false,
			giver = { name = "Old Silas", x = s.x, y = s.y, z = s.z, say = "My knees won't take the drive to town any more. Fetch my post, some lamp oil and a pie, and I'll owe you.", thanks = "Letters, oil and Otto's apple pie. You're a good sort. Elias would have liked you.", drawn = true },
			after = { id = "cata1", step = 2 },
			steps = {
				{ x = e.clerk.x, y = e.clerk.y, z = e.clerk.z, text = `First, Silas's post: the clerk out front of the {e.hotel.name} in Highvale keeps it for him.` },
				{ x = lx, y = oil.y, z = lz, text = `A bundle of letters, tied with string. Next, lamp oil: the farmer at {farmWords(oil)} leaves a can out by the gate for Silas.` },
				{ x = px, y = otto.farm.y, z = pz, text = `The can sloshes, full. Last of all, Gran Otto's apple pie: she's left one cooling by her porch at {farmWords(otto.farm)}.` },
			},
			finish = "Silas fills his lamp, reads his letters and cuts the pie in two. Half is yours.",
		})
	end
	-- 18. Night Sky Survey: Dr. Orla Venn's three comets through Stargazer Point's telescope, one a
	-- night (each needs a night after the last: server/SideQuests).
	do
		local sv = CampQuests.survey()
		local c = sv.camp
		local t = sv.scope
		local steps: { Step } = {}
		local words = {
			"There it is through the eyepiece: Comet Venn, its tail a pale blue streak. Come back tomorrow night for the next one.",
			"Comet Halberd, a violet smudge with a long thin tail! One more, the brightest of all, due tomorrow night.",
		}
		for k = 1, 3 do
			table.insert(steps, { x = t.x, y = t.y, z = t.z, reach = 10, needs = "NewNight:survey", text = if k == 1 then `At night, look through the telescope at Stargazer Point for {CampQuests.COMETS[1].name}.` else words[k - 1] })
		end
		table.insert(quests, {
			id = "survey",
			name = "Night Sky Survey",
			secret = false,
			giver = { name = "Dr. Orla Venn", x = sv.orla.x, y = sv.orla.y, z = sv.orla.z, say = "Three comets are passing over us, one each night. Look through my telescope after dark and log them for me!", thanks = "Three comets in three nights! I'll name the next one after you.", ax = c.ax, az = c.az, ox = c.ox, oz = c.oz, camp = c.kind },
			steps = steps,
			finish = "Comet Venn, Comet Halberd and the Great Comet, all three logged in Dr. Venn's book!",
		})
	end

	-- Secret: Strange Signals (shared/StarCircle), the Star Circle's long chain (Kegan's plan,
	-- 2026-12-18): a crop circle and the silo's radio (the chain's first two steps, as before), then
	-- three more circles on other farms, one a night, each with a star sign burned in; the radios at
	-- three cliff camps, each tuned to its frequency for one number; Stargazer Point's telescope at
	-- night, aimed by those numbers, with the four signs matched to their stars; and the falling
	-- star's crater in the south woods (its own clearing, shared/Landscape.CLEARINGS).
	-- (Steps 1 to 3 kept their places from the short chain: a player part way keeps their step.)
	do
		local f = farmToward("barn", 1, 1)
		local cx, cz = field(f, 0, 330)
		local g = farmToward("dairy", 0.3, 1)
		local rx, rz = farmAt(g, -50, 30)
		-- (The three later circles' farms, named in the clue before each.)
		local h1, h2, h3 = farmToward("windmill", 1, 0.3), farmToward("orchard", -1, 0.4), farmToward("hay", 0.6, -1)
		local steps: { Step } = {
			spot(cx, cz, `A perfect ring pressed into the field, a star sign burned in its middle... and static, coming from the silo at {farmWords(g)}.`),
			spot(rx, rz, `The old radio on the silo crackles: 'the numbers are on the old sets... between the stations... listen close'. Then: 'watch the fields at night'. The fields out behind {farmWords(h1)}, perhaps?`),
		}
		-- Three more circles, one a night (each needs a night after the last step: server/SideQuests).
		local more = {
			{ h1, `Another circle, burned into the field overnight: a second star sign. Tomorrow night, look for the next one behind {farmWords(h2)}.` },
			{ h2, `A third circle and a third sign. The last one will come tomorrow night, out behind {farmWords(h3)}.` },
			{ h3, "The fourth circle! Four star signs now. The silo said the numbers are on the old sets: find the voice on the old radios at the cliff camps, starting at Ironcrag Ranger Station. Sweep their dials slowly." },
		}
		for _, m in more do
			local h = m[1]
			local x, z = field(h, 0, 300)
			local st = spot(x, z, m[2])
			st.needs = "NewNight:circle"
			table.insert(steps, st)
		end
		-- The camps' radios, each tuned for its number (shared/StarCircle.RADIOS, in order).
		local campAt: { [string]: any } = {}
		for _, c in Landscape.CAMPS do
			campAt[c.kind] = c
		end
		local nextWords = {
			ranger = "Next, Eagle Rock Lookout's radio.",
			lookout = "One more: the radio at the Old Granite Quarry.",
			quarry = "Three numbers: a place in the sky. Take them to Stargazer Point's telescope, at night.",
		}
		for _, r in StarCircle.RADIOS do
			local c = campAt[r.kind]
			local u, v = StarCircle.RADIO_AT[1], StarCircle.RADIO_AT[2]
			local x, z = c.x + c.ax * u + c.ox * v, c.z + c.az * u + c.oz * v
			table.insert(steps, {
				x = x,
				y = c.y,
				z = z,
				needs = StarCircle.tuneKey(r.kind),
				reach = StarCircle.NEAR,
				text = `{r.camp}'s radio, on {r.freq}: '{string.lower(r.what)}... {r.words}'. {r.what} {r.number}. {nextWords[r.kind]}`,
			})
		end
		-- (Stargazer Point's telescope, at the foot of the rim's cliffs: shared/Landscape.CAMPS,
		-- shared/FarmProps.camp.)
		local sg = campAt.stargazer
		local hx, hz = sg.x + sg.ax * 16 + sg.ox * 4, sg.z + sg.az * 16 + sg.oz * 4
		table.insert(steps, {
			x = hx,
			y = sg.y,
			z = hz,
			needs = StarCircle.SCOPE_KEY,
			reach = StarCircle.NEAR,
			text = "The four signs shine in the telescope... and one star falls, burning, into the south woods!",
		})
		local cr = Landscape.STAR_CRATER
		table.insert(steps, { x = cr.x, y = ground(cr.x, cr.z), z = cr.z, text = "A smoking crater, a glowing star at its heart... and a car, made of the night sky." })
		table.insert(quests, {
			id = "circle",
			name = "Strange Signals",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = "Stargazer",
			prize = { car = "starseeker", aura = "shootingstar", coins = 200000, gems = 2000 },
		})
	end
	-- Secret: Highvale's lost key. A note on the sign, an alley, a bench in the square.
	do
		-- Behind the sign in Highvale Square (shared/Downtown: at the square's +x, +z corner).
		local mid = (lines[1] + lines[2]) / 2
		local inner = math.abs(lines[1] - lines[2]) / 2 - 24
		local sx, sz = mid + inner - 16 - 8, mid + inner - 16 - 8
		-- (On the last street's sidewalk, on the city's side, halfway along a block.)
		local mid0 = (lines[1] + lines[2]) / 2
		local inward = if mid0 < lines[5] then -1 else 1
		local ax, az = lines[5] + 19 * inward, (lines[2] + lines[3]) / 2
		local bx, bz = (lines[1] + lines[2]) / 2 + 22, (lines[1] + lines[2]) / 2
		-- Then the long chain (shared/CityKey, Kegan's plan 2026-12-18): seven clues across
		-- Highvale and Velora City, four with a number, and the vault under the fountain.
		-- (Steps 1 to 3 kept their places: a player part way keeps their step.)
		local k = CityKey.spots()
		local function at(p: any, text: string, extra: { [string]: any }?): Step
			local st: Step = { x = p.x, y = p.y, z = p.z, text = text }
			for key, v in extra or {} do
				(st :: any)[key] = v
			end
			return st
		end
		table.insert(quests, {
			id = "cityKey",
			name = "The Founder's Key",
			secret = true,
			steps = {
				{ x = sx, y = cy, z = sz, text = "Scratched on the back of the HIGHVALE sign: 'the key sleeps where the city ends'." },
				{ x = ax, y = cy, z = az, text = "At the last street, a chalk arrow: 'rest where it all began'." },
				{ x = bx, y = cy, z = bz, text = "Under the square's bench, an old brass key, the founder's! Its bow is stamped with a little weather vane, like the one on the square's lawn." },
				at(k.vane, "The old weather vane creaks round. Something is cut into its tail: look closely and remember it. Its arrow points down the street, to where the books sleep."),
				at(k.books, "In the shop's book return, a slip a hundred years overdue: 'Return to where the wheels wait, the stop in Velora City nearest Highvale'."),
				at(k.bus, "The bus stop's route map. One pin is still stuck in it, with something written by it. It points to the street corner just along: there's writing on the drain cover there."),
				at(k.manhole, "Cast in the drain cover: 'Where rings in windows shine and glow, ask the jeweller what they know'. The nearest one, then."),
				at(k.jeweller, "The jeweller's board: 'WE BUY OLD KEYS'. Note the lot they want. Scrawled under it: 'the bird in Highvale's square that never flies remembers'."),
				at(k.pigeon, "Something is carved into the stone pigeon's plinth. Its beak points at the bench across the lawn."),
				at(k.plaque, `The bench's brass plaque: 'For the founder, who kept his gold under the water. {CityKey.RIDDLE}' Four plain dials wait on the hatch by the fountain.`),
				at(k.hatch, "The dials click round and the hatch by the fountain swings open: the founder's vault!", { needs = CityKey.VAULT_KEY, reach = CityKey.NEAR }),
			},
			finish = "Secret Side Quest found!",
			title = "City Sleuth",
			prize = { car = "skeletonkey", aura = "brass", coins = 175000, gems = 1750 },
		})
	end
	-- Secret: the lantern trail (shared/Lantern). A lantern in a hedgerow, a note behind a far barn,
	-- then by night a pale ghost light down the west farms, a page of the old miller's diary at
	-- each, and at midnight his ghost at the windmill: his five field lamps, lit in the diary's
	-- order before dawn.
	do
		local f = farmToward("orchard", 0, -1)
		local lx, lz = field(f, 200, 120)
		local g = farmToward("hay", -1, 1)
		local gx, gz = farmAt(g, 60, 50)
		local w = farmToward("windmill", -1, -1)
		-- (By the windmill's door: FarmProps' windmill stands at (-36 flip, 10) in the yard.)
		local mu, mv = clearNear(w, -36 * FarmProps.flip(w.seed), -6, 5)
		local wx, wz = farmAt(w, mu, mv)
		-- (The light keeps off the Star Circle's fields.)
		local avoid = {}
		for _, other in quests do
			if other.id == "circle" then
				for _, st in other.steps do
					table.insert(avoid, st)
				end
			end
		end
		local lay = Lantern.layout(g, w, avoid)
		local steps: { Step } = {
			spot(lx, lz, `A lantern, still warm, left in the hedgerow. Boot prints lead off down the loop, to {farmWords(g)}.`),
			spot(gx, gz, `Behind the barn, the same boot prints, and a note: 'Follow the pale light over the fields. It only comes out at night.' It starts in the fields behind {farmWords(lay.farms[1])}.`),
		}
		for k, lt in lay.lights do
			local page = Lantern.FOUND[k]
			local after = if k < #lay.lights
				then `The pale light drifts on down the road, to the fields behind {farmWords(lay.farms[k + 1])}.`
				else `The pale light sinks toward the old windmill at {farmWords(w)}. The miller walks at midnight: be there.`
			table.insert(steps, { x = lt.x, y = lt.y, z = lt.z, needs = "Night", text = `Where the pale light hung, a torn page of the miller's diary. Page {page}: '{Lantern.PAGES[page]}' {after}` })
		end
		table.insert(steps, { x = wx, y = ground(wx, wz), z = wz, needs = "Midnight", text = "Midnight. The miller's ghost, by his windmill: 'Light my five field lamps the way my diary says, before dawn. One wrong, and they all go out.'" })
		local last = lay.lamps[#lay.lamps]
		table.insert(steps, { x = last.x, y = last.y, z = last.z, needs = Lantern.LIT_KEY, reach = 16, text = "All five lamps burn. Across the field the miller smiles, tips his hat and fades away. His lantern's yours." })
		table.insert(quests, {
			id = "lantern",
			name = "The Lantern Trail",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = "Night Owl",
			prize = { car = "wisp", aura = "wisp", coins = 150000, gems = 1500 },
		})
	end
	-- Secret: Under Velora (shared/Sewer). A squeaking drain in the city's square, three valves
	-- deep in the maze under it, then Rat Joe's vault, opened by beating him in his cistern.
	do
		local g = Sewer.GRATE
		local deep = { Sewer.FLOOR - 4, Sewer.FLOOR + 14 }
		local steps = {
			{ x = g.x, y = g.y, z = g.z, band = { g.y - 4, g.y + 30 }, text = "A rusty drain in the square, squeaking and dripping. Climb down: three old valves hold the water back somewhere below. Find each wheel and hold it till it gives." },
		}
		local names = { "I", "II", "III" }
		local after = {
			"Valve I turns with a groan and water gurgles away. Find valve II.",
			"Valve II gives. One more: valve III.",
			"Valve III! Joe's Cistern drains. Take the lift in the maze's heart down to face Rat Joe.",
		}
		for k, v in Sewer.valves() do
			table.insert(steps, { x = v.x, y = v.y, z = v.z, band = deep, text = after[k], valve = names[k], needs = Sewer.valveKey(k) })
		end
		local vault = Sewer.VAULT
		table.insert(steps, { x = vault.x, y = vault.y, z = vault.z, band = { vault.y - 4, vault.y + 20 }, text = "Rat Joe's vault! Gold everywhere, but not his real treasure. By Gus's stool, a note: 'I tore my log up and hid eight pages round the maze. Find them all before Joe comes back.'" })
		-- The chapter after (Kegan's approved plan, 2026-12-18): Gus's eight lost pages round the
		-- maze (server/SewerLog marks them), back to the lift for Rat Joe's rematch in a flooding
		-- cistern (client/RatJoe), and the King's Crown room behind his vault.
		local lift = Sewer.LIFT
		table.insert(steps, { x = lift.x, y = lift.y, z = lift.z, band = deep, needs = Sewer.LOG_KEY, text = "All eight of Gus's pages! Joe's back to guard the King's Crown room behind his vault, and he's opened the big pipes. Ride the lift down and beat him before the cistern floods!" })
		local crown = Sewer.CROWN_ROOM
		table.insert(steps, { x = crown.x, y = crown.y, z = crown.z, band = { crown.y - 4, crown.y + 20 }, text = "The King's Crown room! Joe's throne, his gold, and the Sewer King's crown are yours." })
		table.insert(quests, {
			id = "sewer",
			name = "Down the Drain",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = "Sewer King",
			prize = { car = "sludgecat", aura = "toxic", coins = 350000, gems = 3500 },
		})
	end
	-- Secret: the Keeper's Pipes (shared/GusPipes). A rusted vent low on the end wall of the sewer
	-- maze's far south corner pries open onto the Water Works' old mains; Gus's chalkboard gives the
	-- order to shut the three valves in, against the clock and past the steam jets, and the steam in
	-- the burst main dies, so Gus's door opens: his home, his chest and his truck. Kegan's pick (2026-12-21): the full prize, the Gusher (PI 123), Lamplight (x1.5),
	-- 175,000 coins, 1,750 gems and the Keeper's Friend title.
	do
		local spots = GusPipes.spots()
		local deep = { Sewer.FLOOR - 4, Sewer.FLOOR + 14 }
		local function band(p: any): { number }
			return { p.y - 3, p.y + 10 }
		end
		local v, board, mouth, door, c = spots[1], spots[2], spots[3], spots[4], spots[5]
		-- (Kegan's "real challenge" pick, 2026-12-21: the board gives the order, server/GusPipes
		-- keeps the run, a wrong main or the clock running out opens them all again.)
		local order = {}
		for _, k in GusPipes.ORDER do
			table.insert(order, GusPipes.PAINT_NAME[k])
		end
		local steps: { Step } = {
			{ x = v.x, y = v.y, z = v.z, band = deep, reach = 10, text = "A rusted vent low in the wall, a warm draft breathing out of it and Gus's chalk mark beside it. Pry it open and follow the pipes to his pump room." },
			{ x = board.x, y = board.y, z = board.z, band = band(board), reach = 8, hidden = true, text = `Gus's chalkboard: three coloured rings, {table.concat(order, ", ")}. Every main's wheel has its own paint. Shut them in the board's order: a wrong one blows them all open, and once the first is shut you've one minute for the rest. Mind the steam jets in the mains!` },
			{ x = mouth.x, y = mouth.y, z = mouth.z, band = band(mouth), reach = 8, hidden = true, needs = GusPipes.SHUT_KEY, text = "All three mains shut in time! The steam in the burst main dies away. Gus's door is at its far end." },
			{ x = door.x, y = door.y, z = door.z, band = band(door), reach = 7, hidden = true, text = "Gus's quarters, lived in for years: his bed, his maps, his truck in its bay. His chest is by the bed." },
			{ x = c.x, y = c.y, z = c.z, band = band(c), reach = 6, hidden = true, text = "Gus's chest! His truck the Gusher, his Lamplight and his savings are yours, Keeper's Friend." },
		}
		table.insert(quests, {
			id = "gus",
			name = "The Keeper's Pipes",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = "Keeper's Friend",
			prize = { car = "gusher", aura = "lamplight", coins = 175000, gems = 1750 },
		})
	end
	-- Secret: the Midnight Run (shared/MidnightRun). The Hollow Peak Tunnel's old night-racing
	-- board stands dark by the road short of the west portal; its three fuses are where Mack's
	-- notes say, and with them back the board lights up for the run: the start gantry at the ring
	-- road's end, the tunnel gate inside GATE_PAR seconds, the finish arch at the Farm Loop end
	-- inside FINISH_PAR more. Kegan's picks (2026-12-21): a real challenge, and the small secret
	-- bundle: the Night Runner (PI 121), Tail Lights (x1.5), 150,000 coins, 1,500 gems, Night Driver.
	do
		local sp = MidnightRun.spots()
		local function at(k: number, text: string, o: { [string]: any }?): Step
			local p = sp[k]
			local st: Step = { x = p.x, y = p.y, z = p.z, reach = p.reach, band = p.band, text = text }
			for key, x in o or {} do
				(st :: any)[key] = x
			end
			return st
		end
		local gate, finish = MidnightRun.GATE_PAR, MidnightRun.FINISH_PAR
		table.insert(quests, {
			id = "midnight",
			name = "The Midnight Run",
			secret = true,
			steps = {
				at(1, "An old timing board by the road, dark: MIDNIGHT RUN, BEAT THE BOARD. Its three fuses are gone. Scratched on the fuse box: \"SPARE IN THE BOX BY THE FIRST SOS CABINET. MACK.\""),
				at(2, "A spare fuse! Tucked behind it, Mack's card: \"THE TRUCK QUIT ON THE CITY SIDE OF THE PEAK, OFF THE ROAD ON THE LEFT. THE OTHER FUSE IS STILL IN IT.\"", { hidden = true }),
				at(3, "The crew's old timing truck, HOLLOW PEAK RACING on its doors, and a fuse still in its box! Under the seat, a note: \"LAST ONE'S IN THE LAMP POST THAT FELL, PAST THE FAR END, TOWARD THE FARMS.\"", { hidden = true }),
				at(4, "The last fuse, in the fallen lamp post's panel! Take all three back to the timing board.", { hidden = true }),
				at(5, `The board lights up! Start under the gantry at the ring road's end, through the tunnel gate in {gate} seconds, then the finish arch at the Farm Loop end in {finish} more. Boost all the way!`),
				at(6, `GO! {gate} seconds to the tunnel gate!`),
				at(7, `Through the gate! {finish} seconds to the finish arch at the far end!`, {
					timed = gate,
					late = "Too slow! Back under the start gantry for another go.",
				}),
				at(8, "You beat the board! The Night Runner, Tail Lights and the crew's prize purse are yours, Night Driver.", {
					timed = finish,
					late = "Too slow! Back to the tunnel gate and run the rest again.",
				}),
			},
			finish = "Secret Side Quest found!",
			title = "Night Driver",
			prize = { car = "nightrunner", aura = "taillights", coins = 150000, gems = 1500 },
		})
	end
	-- Secret: Frostfall Cavern (shared/IceCave). The frozen falls at the top of the mountain pass,
	-- then the chest in the Frozen Vault, once its ice wall is broken (the crystal puzzle), then the
	-- six keepsakes, the carving and the Deep Freeze's climb to the Glacier (the prize at the top).
	-- Kegan, 2026-12-14: easier to find than the sewer, so a smaller prize (400 + 150 a level,
	-- 10 gems) and the Ice Breaker title.
	do
		local e = IceCave.ENTRANCE
		local c = IceCave.CHEST
		local k = IceCave.CARVING
		local checks = IceCave.FREEZE_CHECKS
		local top = IceCave.FREEZE_SUMMIT
		-- The final chapter (Kegan's approved plan, 2026-12-18): the six lost explorers' keepsakes
		-- open the carving (server/IceKeep marks KEEP_KEY), then the Deep Freeze's climb to the
		-- Glacier. (Steps 4 and 5: its checkpoints, on the ledges themselves.)
		local function ledge(p: any, text: string, reach: number): Step
			return { x = p.x, y = p.y - 3, z = p.z, band = { p.y - 6, p.y + 6 }, reach = reach, hidden = true, text = text }
		end
		table.insert(quests, {
			id = "icecave",
			name = "Frostfall Cavern",
			secret = true,
			steps = {
				{ x = e.x, y = e.y, z = e.z + 10, text = "A waterfall frozen solid... and cold air breathing out from behind it. Step through the ice!" },
				{ x = c.x, y = c.y, z = c.z, band = { c.y - 4, c.y + 16 }, needs = "IceVault", text = "The ice wall shatters! In the chest, Captain Holt's list: Pip, Marta, Doc Ames, Sully, Juno and Holt. Each left a keepsake in these caves. Find all six for the carving: behind it waits the prize, the Glacier." },
				{ x = k.x, y = k.y, z = k.z, band = { k.y - 4, k.y + 16 }, reach = 12, needs = IceCave.KEEP_KEY, hidden = true, text = "Six keepsakes laid under the carving... its lines blaze and the stone grinds aside. Behind it, a shaft of ice climbing into the dark: the Deep Freeze." },
				ledge(checks[1], "First checkpoint in the Deep Freeze. Fall now and you're back here. Keep climbing.", 7),
				ledge(checks[2], "Second checkpoint! Sully's radio crackles from far above: \"...frozen solid... at the very top...\"", 7),
				{ x = top.x, y = top.y, z = top.z, band = { top.y - 4, top.y + 10 }, reach = 8, hidden = true, text = "The top of the Deep Freeze! The Glacier, frozen solid where THEY left it, and the old ones' hoard. It's yours, Ice Breaker!" },
			},
			finish = "Secret Side Quest found!",
			title = "Ice Breaker",
			prize = { car = "glacier", aura = "permafrost", coins = 325000, gems = 3250 },
			pay = { coins = 400, coinsPerLevel = 150, bucks = 10 },
		})
	end
	-- Secret: Shipwreck Cove (shared/Cove). The Saltwind's wreck on the lake's east shore: her crow's
	-- nest (the Brass Key), her cabin (the captain's log), the grotto behind the falls (the third
	-- doubloon), then the vault's chest once its door is open (three doubloons). Kegan's prize bundle
	-- (2026-12-18: "Yes, as proposed").
	do
		local sign = Cove.SIGN
		local key = Cove.SPOTS.key
		local desk = Cove.SPOTS.d2
		local d3 = Cove.SPOTS.d3
		local c = Cove.CHEST
		table.insert(quests, {
			id = "cove",
			name = "The Saltwind's Hoard",
			secret = true,
			steps = {
				{ x = sign.x, y = sign.y, z = sign.z, text = "The Saltwind, lost 1887. A lantern burns in her crow's nest... climb her rigging and see what's up there." },
				{ x = key.x, y = key.y, z = key.z, band = { key.y - 3, key.y + 8 }, needs = "CoveKey", hidden = true, text = "Young Tam's hiding place! The Brass Key opens the captain's cabin at her stern. Cross the flooded hold to reach it, and mind the tide: every two minutes it floods the low way." },
				{ x = desk.x, y = desk.y, z = desk.z, band = { desk.y - 3, desk.y + 8 }, needs = "CoveKey", hidden = true, text = "The captain's log: set the three doubloons in her vault as she sailed: what showed the way, what held her fast, what lit her home. The vault is behind the white water." },
				{ x = d3.x, y = d3.y, z = d3.z, band = { d3.y - 3, d3.y + 8 }, hidden = true, text = "The smugglers' lantern, and the last doubloon! Now to the vault's round door, and set them in the log's order." },
				{ x = c.x, y = c.y, z = c.z, band = { c.y - 4, c.y + 14 }, needs = "CoveVault", hidden = true, text = "The Saltwind Vault! The Tidebreaker, the captain's hoard and the Tidecaller aura are yours, Cove Raider!" },
			},
			finish = "Secret Side Quest found!",
			title = "Cove Raider",
			prize = { car = "tidebreaker", aura = "tidecaller", coins = 250000, gems = 2500 },
		})
	end
	-- Secret: the Catacombs (shared/Catacombs), four quests, one a level. Old Silas at the quarry
	-- camp gives a rusty key and a riddle; it opens a chest in a shack hidden in the south-east
	-- woods, which holds the Bone Key and an old sewer map with an X: the sealed gate at the sewer
	-- maze's far corner. Each level's way down is the next quest. Kegan's prizes (2026-12-15).
	do
		local s = Catacombs.SILAS
		local c = Catacombs.CHEST
		local g = Catacombs.GATE_PROMPT
		local deep = { Sewer.FLOOR - 4, Sewer.FLOOR + 14 }
		local function band(level: number): { number }
			local L = Catacombs.LEVELS[level]
			return { L.y + L.bottom, L.y + L.top }
		end
		local function at(p: any, level: number, text: string, needs: string?): Step
			return { x = p.x, y = p.y, z = p.z, band = band(level), text = text, needs = needs, hidden = true }
		end
		table.insert(quests, {
			id = "cata1",
			name = "The Bone Halls",
			secret = true,
			giver = {
				name = "Old Silas",
				x = s.x,
				y = s.y,
				z = s.z,
				say = "My brother went under the city and never came up. Take this rusty key. 'South and east, where the tall pines grow, a roof of tin and the skull lamps glow.'",
			},
			steps = {
				{ x = c.x, y = c.y, z = c.z, hidden = true, text = "The rusty key fits! Inside: a Bone Key and an old sewer map. The X marks the maze's far corner, a long way from Rat Joe." },
				{ x = g.x, y = g.y, z = g.z, band = deep, hidden = true, text = "A gate of bones and iron. The Bone Key turns... stairs lead down into the Catacombs. Find the way through the Bone Halls." },
				at(Catacombs.L1_DOWN, 1, "A shaft drops deeper into the dark. The Bone Halls are behind you."),
			},
			finish = "Secret Side Quest found!",
			title = "Bone Collector",
			stay = true,
			pay = { coins = 600, coinsPerLevel = 200, bucks = 10 },
		})
		table.insert(quests, {
			id = "cata2",
			name = "The Drowned Crypts",
			secret = true,
			steps = {
				at(Catacombs.L2_ARRIVE, 2, "Black water and coffins swinging on chains. Cross the Drowned Crypts.", "Cata1"),
				at(Catacombs.L2_DOWN, 2, "You made it over the water. The Bonecrusher hearse is yours!"),
			},
			finish = "Level 2 cleared!",
			pay = { coins = 800, coinsPerLevel = 250, bucks = 15 },
			prize = { car = "bonecrusher" },
		})
		table.insert(quests, {
			id = "cata3",
			name = "The Dungeons",
			secret = true,
			steps = {
				at(Catacombs.L3_ARRIVE, 3, "Cells, spikes and fire, and something in armour walking the halls. Pull three levers to raise the portcullis.", "Cata2"),
				at(Catacombs.L3_DOWN, 3, "The portcullis is up. The Iron Skull trophy is yours!"),
			},
			finish = "Level 3 cleared!",
			pay = { coins = 1000, coinsPerLevel = 300, bucks = 25 },
			prize = { trophy = "ironskull" },
		})
		table.insert(quests, {
			id = "cata4",
			name = "The Inferno Gate",
			secret = true,
			steps = {
				at(Catacombs.L4_ARRIVE, 4, "Rivers of lava and a gate shaped like a skull. Cross the fire to the Hell Gate's vault.", "Cata3"),
				at(Catacombs.HELL_CHEST, 4, "The Hellhound, the Hellfire trophy and the Inferno town theme are yours, Lord of the Catacombs!"),
			},
			finish = "The Catacombs are conquered!",
			title = "Lord of the Catacombs",
			pay = { coins = 1500, coinsPerLevel = 400, bucks = 50 },
			prize = { car = "hellhound", trophy = "hellfire", theme = "inferno", aura = "hellfire", coins = 750000, gems = 7500 },
		})
	end
	-- Secret: the Skyframe (shared/Skyframe), the half-built skyscraper by the Seaport. In through
	-- the loose hoarding panel, the hoist key off the foreman's desk, up the scaffold and the
	-- concrete floors to the hoist on Floor 12, up the bare steel to Floor 40, the crane's mast to
	-- its cab. Kegan's prize (2026-12-18): the Highrise (135 PI), the Steelstorm aura (x2 luck),
	-- 1,000 gems, 50,000 coins + 2,500 a level, the Skywalker title.
	do
		local function at(a: number, y: number, l: number, text: string, band: { number }, reach: number?): Step
			local x, _, z = Skyframe.at(a, y, l)
			return { x = x, y = y, z = z, band = band, text = text, hidden = true, reach = reach }
		end
		local G = Skyframe.G
		local function floor(k: number): { number }
			local y = Skyframe.floorY(k)
			return { y + 0.5, y + 9 }
		end
		local gap, desk, sw, ch = Skyframe.GAP, Skyframe.DESK, Skyframe.SWITCH, Skyframe.CHEST
		local C = Skyframe.CHECKS
		-- (The switch only turns once Sal's safe is open: server/Skyframe marks it.)
		local switch = at(sw.a, sw.y, sw.l, "The key turns and the hoist hums into life. Ride the cage up to Floor 24. Up on the bare steel, watch the flags: when they whip, get by a column!", floor(12), 10)
		switch.needs = Skyframe.SAFE_KEY
		table.insert(quests, {
			id = "skyframe",
			name = "The Skyframe",
			secret = true,
			steps = {
				at(gap.a + 22, G, gap.l, "Behind the hoarding: a whole building site, left as it was. The site office might say where the way up starts.", { G - 2, G + 9 }),
				at(desk.a, desk.y, desk.l, "No key on the desk. Sal's whiteboard: it's locked in a safe on Floor 12, and the code is Sal's BOXED numbers on Floors 4, 8 and 12. Up the scaffold, and look closely.", { desk.y + 0.5, desk.y + 7 }, 8),
				switch,
				at(C[4].a, Skyframe.floorY(24), C[4].l, "The concrete ends at Floor 24. Bare steel from here: beams, ladders, the crane's swinging load.", floor(24)),
				at(C[5].a, Skyframe.floorY(32), C[5].l, "Floor 32. The goods hoist on the far side runs up to 36. Mind the loose planks.", floor(32)),
				at(C[6].a, Skyframe.floorY(40), C[6].l, "Topped out, Floor 40! Across the crane's tie and up its mast to the cab.", floor(40)),
				at(ch.a, Skyframe.SLEW_Y, ch.l, "The foreman's strongbox! The Highrise, the Steelstorm aura, a pile of gems and coins, and the Skywalker title are yours.", { Skyframe.SLEW_Y + 0.5, Skyframe.SLEW_Y + 8 }, 5),
			},
			finish = "Secret Side Quest found!",
			title = "Skywalker",
			-- Kegan's pick (2026-12-18): 50,000 coins + 2,500 per level, 1,000 gems. The flat part is
			-- the prize bundle (paid once, also to anyone who finished before); the per-level part is pay.
			pay = { coins = 0, coinsPerLevel = 2500 },
			prize = { car = "highrise", aura = "steelstorm", coins = 50000, gems = 1000 },
		})
	end
	-- Secret: the Rooftop Run and the Sky Climb (shared/SkyRun). A fire escape behind a podium in
	-- downtown Velora goes up and up: over billboards, a crane, scaffolds and window cradles to a
	-- crow's nest on the tallest spire, each checkpoint a step. From the crow's nest the Sky Climb
	-- goes on, way above the map, over floating cars, shops, a funfair, a storm and space, to the
	-- Summit. Kegan's prizes (2026-12-18): the spire 50,000 coins, 500 gems and Rooftop Runner; the
	-- Summit 1,000,000 coins, 10,000 gems, Above the Clouds, the Stratos and the Stratosphere aura.
	do
		local function at(c: any, text: string, extra: { [string]: any }?): Step
			local s: Step = { x = c.x, y = c.y, z = c.z, band = { c.y - 1, c.y + 9 }, text = text }
			for k, v in extra or {} do
				(s :: any)[k] = v
			end
			return s
		end
		SkyRun.stands() -- (laid out first: the spots below are its own)
		local f = SkyRun.FIRE_ESCAPE
		local steps: { Step } = {
			{ x = f.x, y = f.y, z = f.z, band = { f.y - 2, f.y + 16 }, hidden = true, text = "A fire escape that keeps going up, and someone's scrawled on the bin: \"UP IS THE ONLY WAY\". Climb!" },
		}
		local rooftop = SkyRun.rooftopChecks()
		for i, c in rooftop do
			if i < #rooftop then
				table.insert(steps, at(c, `{c.label}! Keep climbing: the tallest spire is the top.`))
			else
				table.insert(steps, at(c, "The crow's nest, the very top of Velora! 50,000 coins, 500 gems and the Rooftop Runner title are yours. And over your head... things floating in the sky?"))
			end
		end
		table.insert(quests, {
			id = "rooftop",
			name = "The Rooftop Run",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = "Rooftop Runner",
			pay = { coins = 50000, coinsPerLevel = 0, bucks = 500 },
		})
		local nest = rooftop[#rooftop]
		local sky: { Step } = {
			at(nest, "Over the crow's nest, a road of floating cars climbs into the clouds. Only up from here!", { needs = "Rooftop" }),
		}
		local up = SkyRun.skyChecks()
		for i, c in up do
			if i < #up then
				table.insert(sky, at(c, `{c.label}! Higher and higher: the Summit is above the clouds.`))
			else
				table.insert(sky, at(c, "The Summit, above the clouds! 1,000,000 coins, 10,000 gems, the Stratos, the Stratosphere aura and the Above the Clouds title are yours."))
			end
		end
		table.insert(quests, {
			id = "skyclimb",
			name = "The Sky Climb",
			secret = true,
			steps = sky,
			finish = "You beat the Sky Climb!",
			title = "Above the Clouds",
			-- (All of it in the prize bundle: Kegan's 1,000,000 coins and 10,000 gems, nothing on top.)
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 },
			prize = { car = "stratos", aura = "stratosphere", coins = 1000000, gems = 10000 },
		})
	end
	-- Secret: Hollow Pines Funland (shared/ThemePark), the fairground left to the woods in 1987.
	-- Madame Zara's fortune machine on the midway wants three Golden Tickets (the Thunder Pine's
	-- summit, the funhouse's mirror maze, the carousel's roof); with them the power comes back and
	-- the Big Wheel's gate opens: the chest is in the top gondola. Kegan's prize (2026-12-18, "Build
	-- it as shown"): the Midway Phantom, 25,000 + 2,500 a level, 750 gems, Last Rider, and the
	-- Carnival Lights aura (x2 luck while worn).
	do
		local z = ThemePark.ZARA_AT
		local c = ThemePark.CHEST
		local a = ThemePark.WHEEL_AXLE
		table.insert(quests, {
			id = "funland",
			name = "Hollow Pines Funland",
			secret = true,
			steps = {
				{ x = z.x, y = z.y, z = z.z, text = "Madame Zara's fortune machine flickers: \"Three GOLDEN TICKETS wake the park. One on the Thunder Pine's summit, one lost in Laughing Jack's mirror maze, where the mirrors move, one on top of the carousel.\"" },
				{ x = z.x, y = z.y, z = z.z, needs = "ParkPower", text = "Zara takes the tickets and the lights blaze back on! The Big Wheel turns again and its cage swings open. The last riders' chest rides in the gold car: its door only opens at the top, by the gangway. Climb up and jump in as it passes." },
				-- (The chest goes round with the wheel: server/ParkChest marks "park.chest" when they
				-- open it in the car; anywhere on the wheel then counts.)
				{ x = a.x, y = c.y, z = a.z, reach = ThemePark.WHEEL.r + 14, band = { a.y - 70, c.y + 16 }, needs = "park.chest", text = "The last riders' chest! The Midway Phantom, the Carnival Lights aura and a fortune in coins and gems are yours." },
			},
			finish = "Secret Side Quest found!",
			title = "Last Rider",
			-- (25,000 + 2,500 a level: the level part as its pay, the rest in the bundle.)
			pay = { coins = 0, coinsPerLevel = 2500 },
			prize = { car = "phantom", aura = "carnival", coins = 25000, gems = 750 },
		})
	end
	-- Secret: the Midnight Museum (shared/Museum). The Velora Museum's famous painting is gone from
	-- its frame, torn in five round the city (shared/CityQuests.torn); the night guard's riddle
	-- names the one side door that opens after dark, into the heist wing: the Laser Hall, the
	-- Sleeping Guard, the Spinning Floor, the plates (in the pieces' order: server/Museum) and the
	-- vault. Kegan's prize (2026-12-18, "Build it as proposed"): the Nightglass (138 PI), the
	-- Moonlight aura (x1.85 luck), 650,000 coins, 6,500 gems and the Master Thief title.
	do
		local sp = Museum.spots()
		local t = CityQuests.torn()
		local inside = { Museum.worldY(Museum.P) - 1, Museum.worldY(Museum.P) + 9 }
		local function at(p: any, text: string, extra: { [string]: any }?): Step
			local st: Step = { x = p.x, y = p.y, z = p.z, text = text, band = CityQuests.BAND }
			for k, v in (extra or {}) :: { [string]: any } do
				(st :: any)[k] = v
			end
			return st
		end
		local function back(k: number): string
			return `On its back: a {string.upper(t[k].symbol)} and the number {t[k].number}.`
		end
		local order = {}
		for _, i in Museum.ORDER do
			table.insert(order, Museum.SYMBOLS[i])
		end
		table.insert(quests, {
			id = "museum",
			name = "The Midnight Museum",
			secret = true,
			steps = {
				at(sp.frame, `{Museum.PAINTING} is gone, its frame empty! The card says the thief tore it in five and scattered the pieces round the city. One was seen in the steamer at {t[1].name}, in Chinatown.`),
				at(t[1].stop, `A torn piece of the painting! {back(1)} The next is stuck in the crate stack outside {t[2].name}, in the Seaport.`),
				at(t[2].stop, `Another piece! {back(2)} The next is caught in the revolving door of {t[3].name}, in the Financial district.`),
				at(t[3].stop, `A third piece! {back(3)} Someone handed the next in to Velora Arena's lost-and-found box.`),
				at(t[4].stop, `A fourth piece! {back(4)} The last is in a crate of records outside {t[5].name}.`),
				at(t[5].stop, `All five pieces! {back(5)} Old Mo, the museum's night guard, keeps its front steps after dark. Ask him about the thief.`),
				at(sp.guard, `Old Mo yawns: "The thief knew my doors. Only one opens at night: the one the stone lion watches, the lion that turns its back on the street."`, { needs = "Night" }),
				at(sp.door, "The staff door creaks open. THE LASER HALL: jump the low red beams and wait for the sweeping ones to pass. Touch one and the alarm sends you back.", { needs = "Night" }),
				at(sp.room1, "Past the lasers! THE SLEEPING GUARD: the dark, warped boards creak. Step only on the pale ones, or he wakes.", { band = inside }),
				at(sp.room2, "Not a creak! THE SPINNING FLOOR: hop the stones over the drop, and jump the turning lasers.", { band = inside }),
				at(sp.room3, `Over the drop! THE PLATES: step on them in your pieces' order: {table.concat(order, ", ")}.`, { band = inside }),
				at(sp.room4, "Click, click, click... the vault door rolls aside! On its stand, slowly turning: a car made of night.", { band = inside, needs = Museum.PLATES_KEY }),
				at(sp.room5, "The Nightglass! The Moonlight aura, 650,000 coins, 6,500 gems and the Master Thief title are yours.", { band = inside, reach = Museum.STAND.r }),
			},
			finish = "Secret Side Quest found!",
			title = "Master Thief",
			-- (All of it in the prize bundle: Kegan's 650,000 coins and 6,500 gems, nothing on top.)
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 },
			prize = { car = "nightglass", aura = "moonlight", coins = 650000, gems = 6500 },
		})
	end
	-- Secret: the Phantom of the Highway (shared/Phantom). A pale car races past on the highway at
	-- night; four roadside memorials tell Danny Vale's story; at midnight flash your lights at his
	-- car by his memorial and race it, three nights, three routes (server/Phantom keeps the clock).
	-- Kegan's prize (2026-12-18, "Build it as proposed"): the Highway Phantom (134 PI), the Spectre
	-- aura (x1.75 luck), 550,000 coins, 5,500 gems and the Ghost Racer title.
	do
		local sp = Phantom.spots()
		local function at(p: any, text: string, extra: { [string]: any }?): Step
			local st: Step = { x = p.x, y = p.y, z = p.z, text = text }
			for k, v in (extra or {}) :: { [string]: any } do
				(st :: any)[k] = v
			end
			return st
		end
		local mx, my, mz = Phantom.hw(Phantom.MID_V)
		local function finish(k: number): any
			local path = Phantom.ROUTES[k].path
			local e = path[#path]
			return { x = e[1], y = e[3], z = e[2] }
		end
		local car = Phantom.carAt()
		table.insert(quests, {
			id = "phantom",
			name = Phantom.NAME,
			secret = true,
			steps = {
				at({ x = mx, y = my, z = mz }, "A pale, glowing car tore past you and was gone! Highvale's old folk tell of a racer lost on this highway. Flowers mark a street corner in Highvale, two streets in from the highway.", { needs = "Night", reach = 30 }),
				at(sp.rosa, "A roadside memorial: ROSA BELL, 1979. \"She raced the pale car through these streets.\" More flowers stand by the Farm Loop, up Highvale's west avenue.", { reach = 20 }),
				at(sp.ray, "Another memorial: RAY OKORO, 1983. \"He chased it home and never caught it.\" One more stands along the Farm Loop's south side, east of Highvale.", { reach = 20 }),
				at(sp.lucy, "LUCY HART, 1985. \"She flashed her lights and it raced her.\" The last memorial is on the highway itself, near the city.", { reach = 20 }),
				at(sp.danny, `{Phantom.DRIVER}, 1958 to 1987. Fastest in Highvale. Still racing. Come back at MIDNIGHT: his car waits here. Stop in the box beside it and flash your lights to race it.`, { reach = 26 }),
				at(finish(1), `You beat the Phantom! It howls away into the dark. Come back next midnight: it'll race you further.`, { needs = Phantom.KEYS[1], reach = 44 }),
				at(finish(2), "Beaten twice! Next midnight it races you the longest way, out along the Farm Loop's south side.", { needs = Phantom.KEYS[2], reach = 44 }),
				at(finish(3), `Three nights, three wins! The Phantom slows, fades... and leaves its car by {Phantom.DRIVER}'s memorial on the highway.`, { needs = Phantom.KEYS[3], reach = 44 }),
				at(car, `The {Phantom.CAR_NAME} is yours! The Spectre aura, 550,000 coins, 5,500 gems and the Ghost Racer title too.`, { needs = Phantom.KEYS[3], reach = 22 }),
			},
			finish = "Secret Side Quest found!",
			title = "Ghost Racer",
			-- (All of it in the prize bundle: Kegan's 550,000 coins and 5,500 gems, nothing on top.)
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 },
			prize = { car = Phantom.CAR, aura = "spectre", coins = 550000, gems = 5500 },
		})
	end
	-- Secret: Bunker 9 (shared/Bunker). A hatch in Gull Island's boathouse takes three codes, read
	-- out by three old radio masts on the hills, each at its own hour; under it, three levels of a
	-- Cold War bunker (the generator, the wiring, the command door's code, the two launch keys) and
	-- the missile silo. Kegan's prize (2026-12-18, "Build it as proposed"): the Iron Curtain (137 PI),
	-- the Static aura (x1.8 luck), 600,000 coins, 6,000 gems and the Code Breaker title.
	do
		local sp = Bunker.spots()
		local function at(p: any, text: string, extra: { [string]: any }?): Step
			local st: Step = { x = p.x, y = p.y, z = p.z, text = text }
			for k, v in (extra or {}) :: { [string]: any } do
				(st :: any)[k] = v
			end
			return st
		end
		local function level(f: number): { number }
			local y = Bunker.floorY(f)
			return { y - 2, y + Bunker.ROOM_H }
		end
		local M = Bunker.MASTS
		local function heard(k: number, next: string): string
			return `📻 "...{string.lower(M[k].words)}..." {M[k].name}'s code is {Bunker.codeText(k)}. {next}`
		end
		local S = Bunker.SILO
		table.insert(quests, {
			id = "bunker",
			name = Bunker.NAME,
			secret = true,
			steps = {
				at(sp.hatch, `A steel hatch in the boathouse floor: CIVIL DEFENCE STATION 9, three code dials. A note: "The masts still talk." {M[1].name}, on the northern hills, broadcasts at {string.upper(M[1].hour)}.`, { reach = 12 }),
				at(sp.masts[1], heard(1, `Next: {M[2].name} in the western hills, at {string.upper(M[2].hour)}.`), { needs = Bunker.HEARD[1], reach = 30 }),
				at(sp.masts[2], heard(2, `Last: {M[3].name} in the southern hills, at {string.upper(M[3].hour)}.`), { needs = Bunker.HEARD[2], reach = 30 }),
				at(sp.masts[3], heard(3, "Back to Gull Island's boathouse: put the three codes into the hatch."), { needs = Bunker.HEARD[3], reach = 30 }),
				at(sp.hatch, "The hatch grinds open. A ladder drops into the dark. LEVEL 1 has no power: find two cans of fuel for the generator.", { needs = Bunker.HATCH_KEY, reach = 12 }),
				at(sp.gen, "The generator coughs and roars! The lights come on and the stair door unlocks. LEVEL 2: Level 3's power is cut. Fix the wiring in the junction room.", { needs = Bunker.POWER_KEY, band = level(1), reach = 14 }),
				at(sp.wire, "Sparks, then a hum: the floor hatch slides open. LEVEL 3's command door needs a four-figure code. Four officers each left one figure on a note on Level 2.", { needs = Bunker.WIRED_KEY, band = level(2), reach = 14 }),
				at(sp.cmd, `The command room! Two launch keys, too far apart for one person... unless you're quick. Turn both within {Bunker.KEY_WINDOW} seconds.`, { needs = Bunker.CMD_KEY, band = level(3), reach = 12 }),
				at(sp.keys, "Both keys! Klaxons, red lights... the silo door rolls open. Something's waiting at the bottom of the silo.", { needs = Bunker.SILO_KEY, band = level(3), reach = 16 }),
				at(sp.car, `The {Bunker.CAR_NAME} is yours! The Static aura, 600,000 coins, 6,000 gems and the Code Breaker title too.`, { needs = Bunker.SILO_KEY, band = { S.floor - 2, S.floor + 10 }, reach = 10 }),
			},
			finish = "Secret Side Quest found!",
			title = "Code Breaker",
			-- (All of it in the prize bundle: Kegan's 600,000 coins and 6,000 gems, nothing on top.)
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 },
			prize = { car = Bunker.CAR, aura = "staticfield", coins = 600000, gems = 6000 },
		})
	end
	-- Mango Key's everyday quests (shared/IslandQuests; step 4 of the island plan, the usual pay).
	do
		local function at(p: any, text: string, extra: { [string]: any }?): Step
			local st: any = { x = p.x, y = p.y, z = p.z, text = text }
			for k, v in extra or {} do
				st[k] = v
			end
			return st
		end
		local function giver(g: any, name: string, say: string, thanks: string): any
			return { name = name, x = g.x, y = g.y, z = g.z, say = say, thanks = thanks, ax = g.ax, az = g.az, ox = g.ox, oz = g.oz, island = true }
		end
		-- Coconut Run: a crate from the plantation back to the smoothie bar before it gets warm.
		local c = IslandQuests.coconut()
		table.insert(quests, {
			id = "coconuts",
			name = "Coconut Run",
			secret = false,
			giver = giver(c.giver, "Mama Mango", "We're out of coconuts! Grab a crate at the Coconut Plantation and rush it back here before it gets warm!", "Ice cold and just in time! Have a Mango Tango on me."),
			steps = {
				at(c.pick, "Grab a crate of coconuts at the Coconut Plantation: along the Coast Road past the Coral Sands Resort, at the 🥥 sign.", { reach = 12 }),
				at(c.bar, "Rush the coconuts back to Mango Tango Smoothies in Port Sol before they get warm!", {
					timed = c.time,
					reach = 12,
					late = "Too slow! The coconuts got warm. Back to the plantation for a cold crate.",
				}),
			},
			stay = true,
			finish = "Cold coconuts, just in time! Mama Mango pays you in coins and smoothies.",
		})
		-- Lost Board: Kai's lucky board, round the coast on the current, one clue at a time.
		local b = IslandQuests.board()
		table.insert(quests, {
			id = "surfboard",
			name = "Lost Board",
			secret = false,
			giver = giver(b.giver, "Kai", "A wave stole my lucky board at Surf Point! The current took it round the island. Help me track it down?", "My lucky board! Not a scratch on it. Surf's up, friend!"),
			steps = {
				at(b.lani, "Ask Lani, the lifeguard under the tower at Surf Point."),
				at(b.bo, "Lani saw it drift west on the current. Ask old Bo, fishing off the Snapper Bay jetty."),
				at(b.iris, "Bo saw it float past the jetty, heading north. Iris the lighthouse keeper sees the whole coast: find her at Lighthouse Point."),
				at(b.board, "Iris spotted it from the lamp room: washed up on the beach by the Sea Stacks. Search the sand!", { hidden = true, reach = 10 }),
			},
			finish = "Kai's lucky board is home! He pays you a finder's fee.",
		})
		-- Turtle Night: after dark, on foot, three nests' hatchlings walked down to the sea.
		local t = IslandQuests.turtles()
		local steps: { Step } = {}
		local NTH = { "first", "second", "last" }
		for k = 1, 3 do
			table.insert(steps, at(t.nests[k], if k == 1
				then "After dark, walk to the roped-off nests at Turtle Beach. Leave your car on the road: its lights send the babies the wrong way!"
				else `Off they swim! Now the {NTH[k]} nest: walk up to it, slowly.`, { needs = "NightWalk", reach = 8 }))
			table.insert(steps, at(t.seas[k], "They're hatching! Walk down into the shallows and the babies will follow you.", { needs = "NightWalk", reach = 9 }))
		end
		table.insert(quests, {
			id = "turtles",
			name = "Turtle Night",
			secret = false,
			giver = giver(t.giver, "Tali", "The turtle eggs are hatching tonight! After dark, walk the babies down to the sea. On foot: car lights confuse them.", "Every hatchling made it to the sea. You're a turtle hero!"),
			steps = steps,
			finish = "Three nests of baby turtles, safe in the sea! Tali pays you from the rescue's tip jar.",
		})
	end
	-- The Sundown Badlands' everyday quests (shared/DesertQuests; step 4 of the desert plan, the
	-- usual pay).
	do
		local TRACK = 3600
		local function at(p: any, text: string, extra: { [string]: any }?): Step
			local st: any = { x = p.x, y = p.y, z = p.z, text = text, track = TRACK }
			for k, v in extra or {} do
				st[k] = v
			end
			return st
		end
		local function giver(g: any, name: string, say: string, thanks: string): any
			return { name = name, x = g.x, y = g.y, z = g.z, say = say, thanks = thanks, ax = g.ax, az = g.az, ox = g.ox, oz = g.oz, desert = true }
		end
		-- Fossil Dig: four lost bones, found by the bone finder's beeps, dug up and brought back.
		local f = DesertQuests.fossils()
		local steps: { Step } = {}
		for k, b in f.bones do
			local B = DesertQuests.BONES[k]
			local before = if k == 1 then "Follow your bone finder! The first bone, a" else `Got the {DesertQuests.BONES[k - 1].name}! Next, a`
			table.insert(steps, at(b, `{before} {B.name}, is buried {B.where}. The quicker it beeps, the closer you are.`, {
				needs = DesertQuests.dugKey(k),
				reach = DesertQuests.DIG_REACH + 5,
				quiet = true,
				finder = true,
			}))
		end
		table.insert(quests, {
			id = "fossils",
			name = "Fossil Dig",
			secret = false,
			giver = giver(f.giver, "Dr. Flint", "My giant is missing four bones, scattered all over the badlands! Take this bone finder, dig them up and bring them back?", "Look at that: every last bone back in place! She's the finest skeleton in the desert."),
			steps = steps,
			finish = "The skeleton is whole again! Dr. Flint pays you from the museum's fund.",
		})
		-- Water for the Spur: barrels from Gulch City's windmill well, back before the timer's out.
		local w = DesertQuests.water()
		table.insert(quests, {
			id = "water",
			name = "Water for the Spur",
			secret = false,
			giver = giver(w.giver, "Cookie Bea", "The taps ran dry and the lunch crowd's coming! Fill my barrels at Gulch City's windmill well and race them back, quick!", "Cold water, right on time! The chili's on me, partner."),
			steps = {
				at(w.well, "Fill the barrels at the Windmill Well: out along the Gulch Road, at the far end of Gulch City.", { reach = 14 }),
				at(w.spur, "Barrels full! Race them back to the Rusty Spur before the lunch crowd gets there!", {
					timed = w.time,
					reach = 14,
					late = "Too slow! The barrels leaked dry. Back to the Windmill Well to fill them up again.",
				}),
			},
			stay = true,
			finish = "Just in time for the lunch crowd! Bea pays you from the tip jar.",
		})
		-- Lost Hiker: after dark, a flashlight flashing up out of Rattlesnake Canyon.
		local h = DesertQuests.hiker()
		table.insert(quests, {
			id = "losthiker",
			name = "Lost in the Canyon",
			secret = false,
			giver = giver(h.giver, "Ranger Reyes", "A hiker never came back from Rattlesnake Canyon! After dark, watch for their flashlight, then drive them to the motel.", "Safe and sound, thanks to you. That's how we look after folks out here."),
			steps = {
				at(h.hiker, "After dark, look for a flashlight flashing up out of Rattlesnake Canyon, past Gulch City. Follow the light down to the hiker.", { needs = "Night", reach = 16, quiet = true }),
				at(h.motel, "Found them! Drive the hiker back to the Starlite Motor Inn in Cactus Junction.", { needs = "Driving", reach = 16 }),
			},
			stay = true,
			finish = "The hiker's safe at the Starlite Motor Inn! Ranger Reyes pays you the rescue fund's reward.",
		})
	end
	-- Snowcrest Peaks' everyday quests (shared/SnowQuests; step 5 of the resort plan, the usual pay).
	do
		local TRACK = 3600
		local function at(p: any, text: string, extra: { [string]: any }?): Step
			local st: any = { x = p.x, y = p.y, z = p.z, text = text, track = TRACK }
			for k, v in extra or {} do
				st[k] = v
			end
			return st
		end
		local function giver(g: any, name: string, say: string, thanks: string): any
			return { name = name, x = g.x, y = g.y, z = g.z, say = say, thanks = thanks, ax = g.ax, az = g.az, ox = g.ox, oz = g.oz, snow = true }
		end
		-- Lost Skier: a pole and a glove down the slope, then a red flare in the pines after dark.
		local k = SnowQuests.skier()
		table.insert(quests, {
			id = "lostskier",
			name = "Lost Skier",
			secret = false,
			giver = giver(k.giver, "Ranger Kari", "One of our skiers never made it back! They went down the slope below this hut. Look for anything they dropped, please hurry!", "You found them! Rescue Hut 7 owes you one."),
			steps = {
				at(k.pole, "Search the slope just below Rescue Hut 7 for anything the lost skier dropped.", { reach = 14, quiet = true }),
				at(k.glove, "A ski pole! They fell here and slid on down. Keep going down the slope.", { reach = 14, quiet = true }),
				at(k.skier, "A glove, still warm! After dark, look for the red glow of a flare down the slope.", { needs = "Night", reach = 16, quiet = true }),
				at(k.hut, "Found them, cold but fine! Get your car and drive them back up the blue-flag trail to Rescue Hut 7.", { needs = "Driving", reach = 18 }),
			},
			stay = true,
			finish = "Safe by the fire at Rescue Hut 7! Ranger Kari pays you the rescue fund's reward.",
		})
		-- Cocoa Run: three hot cocoas up to the patrol at Halfway Station while they're hot.
		local c = SnowQuests.cocoa()
		table.insert(quests, {
			id = "cocoarun",
			name = "Cocoa Run",
			secret = false,
			giver = giver(c.giver, "Greta", "The ski patrol up at Halfway Station is freezing! Take them these three cocoas before they go cold. The chairlift's quickest!", "Still steaming! You're the best waiter on the mountain."),
			steps = {
				at(c.patrol, "Ride the chairlift behind the village up to Halfway Station and give Ivo the cocoas while they're hot!", {
					timed = SnowQuests.COCOA_TIME,
					reach = 9,
					restart = "giver",
					late = "Too slow! The cocoas went cold. Back to Greta at Fondue & Fireside for a hot tray.",
				}),
			},
			stay = true,
			finish = "Three hot cocoas for a cold patrol! Greta pays you from the cafe's tip jar.",
		})
		-- Plough the Pass: Snowcat 4 down Whitepine Pass, through its 12 drifts.
		local p = SnowQuests.plough()
		local d = SnowQuests.drifts()
		table.insert(quests, {
			id = "ploughpass",
			name = "Plough the Pass",
			secret = false,
			giver = giver(p.giver, "Moe", "Fresh snow's blocked Whitepine Pass, and my back's gone out! Take Snowcat 4 and clear all 12 drifts, would you?", "Smooth as a ribbon! You can drive a snowcat for me any day."),
			steps = {
				at(p.cat, "Climb into Snowcat 4, the yellow one outside the Snowcat Depot.", { needs = "Snowcat", reach = 60 }),
				at(d[1], "Drive Snowcat 4 down Whitepine Pass, through the avalanche gallery, and plough all 12 drifts.", { needs = SnowQuests.DONE_KEY, anywhere = true, quiet = true, finder = true }),
			},
			stay = true,
			finish = "Whitepine Pass is clear from top to bottom! Moe pays you over the radio.",
		})
	end
	-- Secret: Mango Key's Temple of the Sun (shared/IslandTemple; step 5 of the island plan). Old
	-- Kimo on Port Sol's pier, the smugglers' cave behind Emerald Falls (their map and the carving),
	-- four masks round the island, the Sun Altar on the crater rim, then down the Ember Shaft to the
	-- Sun Vault. Kegan's approved prize (2026-12-23).
	do
		local T = IslandTemple
		local k, m, a, d, c = T.KIMO, T.MAP, T.ALTAR, T.DOOR_PROMPT, T.CHEST
		table.insert(quests, {
			id = "temple",
			name = "The Temple of the Sun",
			secret = true,
			steps = {
				{ x = k.x, y = k.y, z = k.z, band = { k.y - 3, k.y + 8 }, reach = 12, text = "Old Kimo mumbles: \"There's a temple sealed inside Mount Ember. The old smugglers knew the way in... they hid behind Emerald Falls.\"" },
				{ x = m.x, y = m.y, z = m.z, band = { m.y - 5, m.y + 8 }, reach = 7, hidden = true, text = "The smugglers' torn map! Four stone masks: up the jungle ruins, in Old Margaret's wreck, on top of Lighthouse Point and on the first sea stack. They open the Sun Altar on the crater rim." },
				{ x = a.x, y = a.y, z = a.z, band = { a.y - 4, a.y + 10 }, reach = 10, needs = T.MASKS_KEY, hidden = true, text = "All four masks! Set them on the Sun Altar in the carving's order: the sun wakes, climbs, sinks and sleeps." },
				{ x = d.x, y = d.y, z = d.z, band = { d.y - 6, d.y + 8 }, reach = 9, needs = T.OPEN_KEY, hidden = true, text = "The Sun Door is open! Climb down through Mount Ember to the Sun Vault. Mind the crumbling stones and the lava." },
				{ x = c.x, y = c.y, z = c.z, band = { c.y - 4, c.y + 10 }, reach = 8, hidden = true, text = "The Sun Vault! The Sunscale, the temple's gold and the Solar Flare aura are yours, Keeper of the Sun!" },
			},
			finish = "Secret Side Quest found!",
			title = T.TITLE,
			prize = { car = "sunscale", aura = "solarflare", coins = 400000, gems = 4000 },
		})
	end
	-- Secret: Sandglass City under the desert's Dune Sea (shared/Sandglass, shared/SandglassCity,
	-- server and client Sandglass). Dusty Mae's rumour, five sun-glass shards round the desert, the
	-- sun dial at sunset, the gate a sandstorm uncovers, then the city's rooms and the run out.
	-- Kegan's approved prize (2026-12-25).
	do
		local S, City = Sandglass, SandglassCity
		-- (Every flag is set by the server at its own spot: held, the step's done wherever you are, so
		-- the prize always comes. The gate's waits till you stand in the street, once the screen clears.)
		local function step(sp: any, reach: number, needs: string?, text: string): Step
			local far = if needs and needs ~= "gate" then true else nil
			return { x = sp.x, y = sp.y, z = sp.z, band = { sp.y - 5, sp.y + 9 }, reach = reach, needs = if needs then S.key(needs) else nil, hidden = if needs then true else nil, anywhere = far, early = far, text = text }
		end
		table.insert(quests, {
			id = S.QUEST,
			name = S.NAME,
			secret = true,
			steps = {
				step(S.MAE, 12, nil, "Dusty Mae whispers: \"A whole city sank under the Dune Sea in one night. Five shards of sun-glass open the way. I marked them all on my map... it's yours now.\""),
				step(S.DIAL, 14, "shards", "All five shards, and they're humming! Set them in the great sun dial in Hoodoo Valley when the sun goes down."),
				step(S.DIAL, 14, "dial", "A beam of light points out across the Dune Sea! The city's gate lies at its end, but the dunes only uncover it in a sandstorm."),
				step(City.START.street, 16, "gate", "Sandglass City! Three stone signs are carved in its walls. Remember them, and get across the Hall of Falling Sand."),
				step(City.HALL_END, 14, "hall", "Across! The Mirror Court's sunbeam must come down all four floors to open the inner gate."),
				step(City.COURT_SWITCH, 40, "court", "The inner gate sinks away. Turn the Ring Gallery's three great rings to the signs carved in the city."),
				step(City.RING_SPOT, 26, "rings", "The rings lock and a stair slides out. The Hourglass Vault is open!"),
				step(City.OUT, 14, "out", "Out, with the city sinking behind you! The Dune Wraith, the vault's gold and the Sand Veil aura are yours, Keeper of the Sands!"),
			},
			finish = "Secret Side Quest found!",
			title = S.TITLE,
			prize = { car = "dunewraith", aura = "sandveil", coins = 450000, gems = 4500 },
		})
	end
	-- Secret: the Comet Vault under Hollowmere Lodge (shared/Vale, ValePlaces, ValeCaves; server/Vale,
	-- client/Vale). Old Bertil at the front desk, five ski pins round the mountain, the lobby's
	-- altitude clock, the shut ballroom's piano, the crevasses, and the Silver Comet's minute out of
	-- the glacier. Kegan's approved prize (2026-12-26).
	do
		local V, P, C, W = Vale, ValePlaces, ValeCaves, ValeWing
		local d, k, p, l, e, o = P.DESK, P.CLOCK, W.PIANO_PROMPT, C.LEVER, C.CREV_IN, P.SNOUT_OUT
		table.insert(quests, {
			id = V.QUEST,
			name = "The Comet Vault",
			secret = true,
			steps = {
				{ x = d.x, y = d.y, z = d.z, band = { d.y - 5, d.y + 8 }, reach = 11, text = "Old Bertil: \"Mr. Vale's clock wants his five pins back. Under the lake at night, past Steamvale's steam, out on the Old Line, twelve gold flags down Devil's Drop, and the end of the summit's windy ridge.\"" },
				{ x = k.x, y = k.y, z = k.z, band = { k.y - 6, k.y + 8 }, reach = 14, needs = V.PINS_KEY, hidden = true, text = "All five pins! Each has its height stamped on it. Set them in the lobby's altitude clock the way you'd climb: lowest first." },
				{ x = k.x, y = k.y, z = k.z, band = { k.y - 6, k.y + 8 }, reach = 14, needs = V.CLOCK_KEY, hidden = true, text = "The east wing is open! Vale's piano waits in the ballroom. Six old posters in the village each hold a year and a note: play them oldest first." },
				{ x = p.x, y = p.y, z = p.z, band = { p.y - 6, p.y + 8 }, reach = 10, needs = V.SONG_KEY, hidden = true, text = "Vale's own song! The cellar door by the bandstand swings open. An old service lift goes down from there, into the glacier." },
				{ x = e.x, y = e.y, z = e.z, band = { e.y - 5, e.y + 8 }, reach = 14, needs = V.SONG_KEY, hidden = true, text = "The crevasses, deep in the ice. Vale came this way in 1931: his lanterns and his journal lead on." },
				{ x = l.x, y = l.y, z = l.z, band = { l.y - 6, l.y + 8 }, reach = 14, needs = V.SONG_KEY, hidden = true, text = "The Silver Comet, frozen since 1931! Pull the ice gate's lever, then drive it up the tunnel. You have 75 seconds." },
				{ x = o.x, y = o.y, z = o.z, band = { o.y - 6, o.y + 14 }, reach = 40, needs = V.OUT_KEY, hidden = true, text = "Out of the glacier! The Silver Comet, Vale's fortune and the Frost Halo are yours, Keeper of the Peak!" },
			},
			finish = "Secret Side Quest found!",
			title = V.TITLE,
			prize = { car = "silvercomet", aura = "frosthalo", coins = 450000, gems = 4500 },
		})
	end
	-- Secret: Halloran's Lab in the south cliffs (shared/CliffLab, CliffHall, LabRooms; server/CliffLab,
	-- client/CliffLab). Tyre tracks into the rock, the slate truck's light signal, five experiments
	-- that change your car, the gravity wheel, one last run up to the ceiling, and the sixth car's
	-- way out. Kegan's approved prize (2026-12-27).
	do
		local L = CliffLab
		local s, k, d, o = L.SPOT, L.DESK, L.DOWN, L.OUTSIDE
		local ix, iy, iz = L.world(0, 3, 90)
		table.insert(quests, {
			id = L.QUEST,
			name = L.NAME,
			secret = true,
			steps = {
				{ x = s.x, y = s.y, z = s.z, band = { s.y - 6, s.y + 14 }, reach = 30, text = "A worn track runs straight into the cliff! A slate-grey truck drives in here at night. Tail it from a distance, watch how its lights flash at the rock, then park here and flash the same back." },
				{ x = ix, y = iy, z = iz, band = { iy - 8, iy + 12 }, reach = 40, needs = L.DOOR_KEY, hidden = true, text = "Dr. Halloran's gravity works, shut since 1986. Five gates, five experiments, five power cores. Drive your car into any gate, and look out for the clock that stopped in each." },
				{ x = k.x, y = k.y, z = k.z, band = { k.y - 8, k.y + 10 }, reach = 60, needs = L.CORES_KEY, hidden = true, text = "All five cores! Set them in the gravity wheel in the order the five clocks stopped, the earliest first." },
				{ x = k.x, y = k.y, z = k.z, band = { k.y - 8, k.y + 10 }, reach = 60, needs = L.WHEEL_KEY, hidden = true, text = "The wheel is awake! One last run: all five experiments in one drive, then up the wall to the car on the ceiling. You have 90 seconds." },
				{ x = d.x, y = d.y, z = d.z, band = { d.y - 6, d.y + 12 }, reach = 90, needs = L.UP_KEY, hidden = true, text = "The sixth car is down, for the first time since 1986. Drive her out through the tunnel!" },
				{ x = o.x, y = o.y, z = o.z, band = { o.y - 6, o.y + 14 }, reach = 80, needs = L.OUT_KEY, hidden = true, text = "Out into the light! The Upside, the lab's fortune and the Free Fall aura are yours, Test Driver!" },
			},
			finish = "Secret Side Quest found!",
			title = L.TITLE,
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 }, -- (the prize is all of it)
			prize = L.PRIZE,
		})
	end
	-- Secret: the Temple of the Stone Serpent in the Lost Valley (shared/Serpent, SerpentRooms,
	-- LostValley; server/Serpent, client/Serpent). Pilar Sorrel at the camp, the temple's seven rooms,
	-- and the leap off its roof in the Basilisk. Kegan's approved prize (2026-12-27).
	-- (Every room counts by what the server saved, wherever you are; someone who walks straight past
	-- Pilar starts it at the first room they beat.)
	do
		local Q = ValleyPlaces.QUILL
		local M = ValleyPlaces.MOUTH_OUT
		local steps: { Step } = {
			{ x = Q.x, y = Q.y + 3, z = Q.z, band = { Q.y - 4, Q.y + 10 }, reach = 14, text = "Pilar Sorrel: \"The front door is a trick! The real way in is the stone serpent's mouth, down in the gorge. Swing over on the vines.\"" },
		}
		local words = {
			"The Breathing Walls are behind you! Six rooms to go.",
			"You fooled the Golden Idol! Five rooms to go.",
			"You outran the boulder! Four rooms to go.",
			"Four and four! The water floats you up. Three rooms to go.",
			"The Watchers never saw you! Two rooms to go.",
			"Out of the Shifting Halls! One room to go.",
			"The Serpent's Heart beats again! Take the wheel of the Basilisk and drive it out.",
		}
		for i, r in Serpent.ROOMS do
			table.insert(steps, { x = M.x, y = M.y + 3, z = M.z, needs = Serpent.key(r.id), anywhere = true, early = true, hidden = true, text = words[i] })
		end
		local L = ValleyPlaces.LANDING
		table.insert(steps, { x = L.x, y = L.y + 3, z = L.z, needs = Serpent.OUT_KEY, anywhere = true, early = true, hidden = true, text = "What a leap! The Basilisk, the temple's gold and the Emerald Coil are yours, Serpent Keeper!" })
		table.insert(quests, {
			id = Serpent.QUEST,
			name = "Temple of the Stone Serpent",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = Serpent.TITLE,
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 }, -- (the prize is all of it)
			prize = { car = "basilisk", aura = "emeraldcoil", coins = 700000, gems = 7000 },
		})
	end
	-- Secret: the Ember Forge under Mount Ember (shared/Forge, ForgeRooms, ForgePlaces; server/ and client/
	-- Forge). Nobody gives it: it starts once they've outrun the lava down the mountain (shared/Eruption). Three
	-- rooms, then the Caldera's drive into the sea. Kegan's approved prize (2026-12-29).
	if Forge.OPEN then
		local D, S = ForgePlaces.DOOR, ForgePlaces.SHORE
		local steps: { Step } = {
			{ x = D.x, y = D.y + 3, z = D.z, needs = Forge.DOOR_KEY, anywhere = true, early = true, hidden = true, text = "The lava split the rock by Mount Ember's road, just up from the foot. There's an iron door behind it!" },
		}
		local words = {
			"Across the Cooling Hall! Two rooms to go. The needle at the Ember Observatory will help with the next one.",
			"The furnaces are roaring! One room to go.",
			"You poured the Caldera! Take its wheel and drive it out.",
		}
		for i, r in Forge.ROOMS do
			table.insert(steps, { x = D.x, y = D.y + 3, z = D.z, needs = Forge.key(r.id), anywhere = true, early = true, hidden = true, text = words[i] })
		end
		table.insert(steps, { x = S.x, y = S.y + 3, z = S.z, needs = Forge.OUT_KEY, anywhere = true, early = true, hidden = true, text = "Splashdown! The Caldera, the forge's gold and the Firefall aura are yours!" })
		table.insert(quests, {
			id = Forge.QUEST,
			name = "The Ember Forge",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = Forge.TITLE,
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 }, -- (the prize is all of it)
			prize = Forge.PRIZE,
		})
	end
	-- Secret: Blackgull Prison, out at sea behind the north cliffs (shared/Blackgull, Prison; server/ and
	-- client/Prison). Nobody gives it: it starts at the chained gate. Six challenges, each a part of
	-- Ferris Vane's car, then the garage and the Dark Drive. Kegan's approved prize (2026-12-27).
	if Gull.OPEN then
		local L = Gull.LANDING
		local steps: { Step } = {}
		for _, s in {
			{ Prison.GATE_KEY, "The gate's open! The old prison road only comes up at low tide. Six parts of a hidden car are out there." },
			{ Prison.key("yard"), "Headlights! They sat behind the red sensor all along. Inmate 313 slept somewhere in Cell Block C." },
			{ Prison.key("block"), "The grille was under Vane's bunk! Somebody is still knocking on the pipes in Cell 313." },
			{ Prison.key("cell"), "Two leather seats, folded in the wall! There's a hole behind the washstand." },
			{ Prison.key("walls"), "The exhaust was hidden behind the last bricks! You're in the Plate Shop." },
			{ Prison.key("plates"), "Body panels, made of number plates! The engine is past the lockdown gates." },
			{ Prison.key("lockdown"), "The engine! That's all six parts. Now build Vane's car." },
			{ Prison.CAR_KEY, "The Contraband runs! Keep its lights off and drive it out through the front gate." },
			{ Prison.OUT_KEY, "You broke out of Blackgull! The Contraband, Vane's money and the Searchlight are yours, Escape Artist!" },
		} do
			table.insert(steps, { x = L.x, y = Gull.LAND_Y + 3, z = L.z, needs = s[1], anywhere = true, early = true, hidden = true, text = s[2] })
		end
		table.insert(quests, {
			id = Prison.QUEST,
			name = "Blackgull Prison",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = Prison.TITLE,
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 }, -- (the prize is all of it)
			prize = { car = "contraband", aura = "searchlight", coins = 700000, gems = 7000 },
		})
	end
	-- Secret: Canary Deep, the abandoned mine behind the Old Granite Quarry (shared/Mine; server/ and
	-- client/Mine). Nobody gives it: it starts at the boards, once the tipped cart has gone through
	-- them. The canary, four galleries, the Deep Line, the buried car and the ride out. Kegan's
	-- approved prize (2026-12-28).
	if Mine.OPEN then
		local steps: { Step } = {}
		for _, s in {
			{ Mine.DOOR_KEY, "The boards are down! Something is still singing in the old mine." },
			{ Mine.BIRD_KEY, "Birdie's canary is singing again! She goes quiet when the air ahead is bad." },
			{ Mine.key("violet"), "The Violet Cut, done! Another gallery is lit on the map in the Lamp Room." },
			{ Mine.key("mill"), "Through the Stamp Mill! Two galleries to go." },
			{ Mine.key("sump"), "Out of the Sump! One gallery left, and it's dark in there." },
			{ Mine.key("black"), "All four galleries ridden! Birdie's notes say which signs to trust on the Deep Line." },
			{ Mine.key("deep"), "The end of the Deep Line! There's something big under those beams." },
			{ Mine.key("car"), "The Motherlode, after a hundred years! Hold on, the roof won't last." },
			{ Mine.OUT_KEY, "You rode out of Canary Deep! The Motherlode and the Gem Vein are yours, Runaway Legend!" },
		} do
			table.insert(steps, { x = Mine.CAMP.x, y = Mine.CAMP.y + 3, z = Mine.CAMP.z, needs = s[1], anywhere = true, early = true, hidden = true, text = s[2] })
		end
		table.insert(quests, {
			id = Mine.QUEST,
			name = Mine.NAME,
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = Mine.TITLE,
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 }, -- (the prize is all of it)
			prize = Mine.PRIZE,
		})
	end
	-- Secret: the Breakaway, the car nobody can catch (shared/Breakaway; server/ and client/Breakaway).
	-- Nobody gives it: it starts the first time they get near it. A link of its chain from each of five
	-- places, one a day, then the last chase. Kegan's approved prize (2026-12-29).
	do
		local steps: { Step } = {}
		local n = #Breakaway.PLACES
		local x, z = 0, -Landscape.COUNTRY - 400
		for i = 0, n + 1 do
			local key = if i == 0 then Breakaway.SEEN_KEY elseif i <= n then Breakaway.countKey(i) else Breakaway.WON_KEY
			local text = if i == 0
				then "That's the Breakaway! Keep up with it until its tank runs dry."
				elseif i < n - 1 then `A link of its chain! {n - i} to go, one a day. The map marks where it was last seen.`
				elseif i == n - 1 then "Four links! One more and you can catch it for good."
				elseif i == n then "All five links! Next chase, pull alongside and leap into its seat."
				else "You caught the car nobody can catch! The Breakaway and Flying Sparks are yours!"
			table.insert(steps, { x = x, y = 0, z = z, needs = key, anywhere = true, early = true, hidden = true, text = text })
		end
		table.insert(quests, {
			id = "breakaway",
			name = Breakaway.NAME,
			secret = true,
			roams = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = Breakaway.TITLE,
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 }, -- (the prize is all of it)
			prize = Breakaway.PRIZE,
		})
	end
	-- Secret: the night at the Velora Motor Museum (shared/MotorMuseum, MotorNight; server/ and
	-- client/MotorNight). Nobody gives it: it starts for whoever hides while Marge locks up. Its four
	-- halls go in any order and have words of their own (Popups/MotorBook), so they're not steps here.
	-- Kegan's approved prize (2026-12-28).
	if Motor.NIGHT_OPEN then
		local x, z = Motor.toWorld(MotorNight.DOOR.a, MotorNight.DOOR.l)
		local y = Motor.worldY(Motor.PLAZA) + 3
		local steps: { Step } = {}
		for _, s in {
			{ MotorNight.CLOSING_KEY, "Marge has gone, and the cars are waking up! One of them is a fake with a priceless car inside." },
			{ MotorNight.FAKE_KEY, "You found the Masquerade, hidden since 1974! Get it out before the sun comes up." },
			{ MotorNight.OUT_KEY, "You beat the sunrise! The Masquerade and the Night Parade are yours, Night Curator!" },
		} do
			table.insert(steps, { x = x, y = y, z = z, needs = s[1], anywhere = true, early = true, hidden = true, text = s[2] })
		end
		table.insert(quests, {
			id = MotorNight.QUEST,
			name = "Night at the Museum",
			secret = true,
			steps = steps,
			finish = "Secret Side Quest found!",
			title = MotorNight.TITLE,
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 }, -- (the prize is all of it)
			prize = MotorNight.PRIZE,
		})
	end
	-- Secret: Grimsworth Manor (shared/Mansion, MansionRooms, MansionPuzzles; server/client
	-- Mansion). Mortimer at the chained gates, the bent bar by the graveyard, Little Rose's grave,
	-- the crypt's candles, the front door at midnight, then the house's nine rooms in order, the
	-- Vanishing Cabinet and the Lord's hidden garage under the hill. Kegan's approved prize
	-- (2026-12-25). Each step's words are what the player learns there.
	do
		local P, R, S = MansionPuzzles, MansionRooms, MansionRooms.SPOT
		local Y = Mansion.CENTRE.y
		local PL = Mansion.PLAN
		local function step(sp: any, text: string, needs: string?, opts: { [string]: any }?): Step
			local o = opts or {}
			local lo, hi = o.lo or -4, o.hi or 9
			return { x = sp.x, y = sp.y, z = sp.z, band = { sp.y + lo, sp.y + hi }, reach = o.reach or 8, needs = if needs then P.key(needs) else nil, hidden = o.hidden, text = text }
		end
		local m = Mansion.MORTIMER
		local grave = Mansion.graveAt(Mansion.LEVER_GRAVE)
		local box = Mansion.candleAt(2)
		local deep = Y + R.DEEP
		local car = S.car
		table.insert(quests, {
			id = P.QUEST,
			name = "Grimsworth Manor",
			secret = true,
			steps = {
				step(m, "Old Mortimer, at the chained gates: \"Nobody goes in. The master's orders... though the graveyard fence was never mended. The one who never grew old sleeps between the two who quarrelled.\"", nil, { reach = 12 }),
				step(Mansion.GAP, "A bent bar in the graveyard fence! Squeeze through, and find the one who never grew old, sleeping between the two who quarrelled.", nil, { hidden = true }),
				step(grave, "A lever under Little Rose's stone! Stone grinds on stone: the crypt is open. Light its candles in the order the gate's crests are carved.", "lever", { hidden = true }),
				step(box, "The Front Door Key, and a page of the Lord's diary: \"The front door will open for no one but at midnight.\"", "key", { hidden = true, reach = 9 }),
				step(S.door, "Midnight. The front door creaks open. In the Foyer the grandfather clock has stopped: set it to the hour the family sat for their portraits.", "door", { hidden = true }),
				step(S.clock, "The clock strikes, and the Library doors unlock. A poem hangs over its fire: pull its five books, in order.", "clock", { hidden = true }),
				step(S.bookcase, "The bookcase swings aside! The servants' passage runs to the Dining Hall, where six place cards wait for six ghosts.", "books", { hidden = true }),
				step(S.dinner, "The ghosts take their seats, and the Greenhouse door unlocks. Find Old Silas's four seeds and plant them round the sundial.", "dinner", { hidden = true }),
				step(S.sundial, "The sundial's flowers bloom, and the kitchen door unlocks. Down in the dark Wine Cellar, three bottles hold the rack's code.", "seeds", { hidden = true }),
				step(S.rack, "The rack swings open on the servants' stair: the gallery gate is unlocked. Upstairs, the Music Room's music box waits.", "cellar", { hidden = true, reach = 9 }),
				step(S.organ, "The organ's last note rings through the house, and the Nursery door clicks open.", "organ", { hidden = true }),
				step(S.photo, "Little Rose's photo is whole again, and the attic hatch drops open. Mind the rotten boards up there.", "photo", { hidden = true }),
				step(R.MOVES.seanceIn.from, "Across the attic! A narrow door opens into the round tower, where someone waits at a table.", "attic", { hidden = true }),
				step(S.seance, "The spirits are answered. The Vanishing Cabinet's doors swing open... step inside.", "seance", { hidden = true }),
				step(car, "Lord Grimsworth's secret garage! The Phantasm, his fortune and the Poltergeist aura are yours, Master of Grimsworth!", "seance", { hidden = true, reach = 12, lo = -4, hi = 12 }),
			},
			finish = "Secret Side Quest found!",
			title = P.TITLE,
			prize = { car = "phantasm", aura = "poltergeist", coins = 600000, gems = 6000 },
		})
		local _ = deep
		local _pl = PL
	end
	-- Station 13 (shared/StationThirteen; Kegan's approved plan and prizes, 2026-12-27): the end of
	-- the Citywide Mystery's first case. Each room is server/StationThirteen's to call done.
	do
		local Station = one("StationThirteen")
		local Rooms = one("StationRooms")
		local function step(room: string, at: any, text: string, needs: string?, reach: number, last: boolean?): any
			local w = Rooms.at(room, at.u, at.y, at.v)
			return { x = w.x, y = w.y, z = w.z, band = { w.y - 9, w.y + 13 }, reach = reach, needs = if needs then Station.key(needs) else nil, hidden = true, text = text }
		end
		table.insert(quests, {
			id = Station.QUEST,
			name = "Station 13",
			secret = true,
			steps = {
				step("hall", Rooms.IN.hall, "Ashgate, shut since 1978. The gate to the tracks has four wheels: everything you found points at a number in this hall.", nil, 14),
				step("tunnel", Rooms.IN.tunnel, "The gate swings open. The live rail still sparks down there: go while its lamps are green.", "hall", 14),
				step("train", Rooms.IN.train, "The last train, and she's rolling! Get to the driver's cab: over the roofs, and through the carriages.", "tunnel", 14),
				step("cab", Rooms.IN.cab, "Nobody's driving. One pull on the brake, at the right moment, stops her in the hidden depot.", "train", 14),
				step("depot", Rooms.IN.depot, "She's home. Somebody is playing a guitar down here.", "cab", 16),
				-- (Anywhere in the depot, once Leroy's said his last: the prize comes as he gives it.)
				step("depot", Rooms.LEROY, "The last ride is finished. The Express Zero and the Night Signal aura are yours. Case closed!", "depot", 90),
			},
			finish = "Secret Side Quest found!",
			title = Station.TITLE,
			prize = { car = "expresszero", aura = "nightsignal", coins = 500000, gems = 5000 },
		})
	end
	-- Secret: Velora, 1955 (shared/Past..., server/Past, server/PastCase): Nana June by the empty statue
	-- base in Old Town, Route 55 behind the back yards, and the mystery there, which ends with the drive
	-- home in the Tomorrow. (Its eight clues are shared/PastCase's own.) Every flag is set by the server at
	-- its own spot, so a held one's done wherever you are. Kegan's approved prize (2026-12-27).
	if Past.OPEN then
		local jx, jy, jz = OldTown.june()
		local u, v = Route55.point(Route55.HOUSE_WALL)
		local rx, rz = Metro.toWorld(u, v)
		local ry = Route55.Y
		table.insert(quests, {
			id = "past55",
			name = "Velora, 1955",
			secret = true,
			steps = {
				{ x = jx, y = jy, z = jz, band = { jy - 5, jy + 9 }, reach = 12, needs = "past55.june", anywhere = true, early = true, text = "Nana June's photograph: Route 55, summer 1955. It starts behind Velora's back yards, through a broken fence. Hit 155 MPH before the rock wall!" },
				{ x = rx, y = ry, z = rz, band = { ry - 5, ry + 12 }, reach = 30, needs = "past55.in", anywhere = true, early = true, text = "You made it to 1955! Find out who took the Tomorrow. Take Route 55 at 155 MPH whenever you want to go back." },
				{ x = rx, y = ry, z = rz, band = { ry - 5, ry + 12 }, reach = 30, needs = "past55.home", anywhere = true, early = true, text = "Home, and the Tomorrow never vanished! She's yours now, with Dottie's reward and the Time Slip aura, Time Traveler!" },
			},
			finish = "Secret Side Quest found!",
			title = "Time Traveler",
			prize = { car = "tomorrow", aura = "timeslip", coins = 650000, gems = 6500 },
		})
	end
	-- Secret: Fathom, the town on the sea floor (shared/Fathom..., server/Fathom): the toll machine at the
	-- Seaport's shuttered road tunnel, four brass gears, the Sea Gate's switch past the Sleeper, and the
	-- drive out ahead of the sea. The server sets every flag at its own spot. Kegan's approved prize
	-- (2026-12-27).
	if Fathom.OPEN then
		local Gate, Exit = fathomPart("FathomGate"), fathomPart("FathomExit")
		local gx, gz = Gate.toWorld(Gate.OUT.u, Gate.OUT.v)
		local ex, ez = Exit.toWorld(Exit.OUT.u, Exit.OUT.v)
		local function step(x: number, y: number, z: number, flag: string, text: string)
			return { x = x, y = y, z = z, band = { y - 5, y + 12 }, reach = 30, needs = flag, anywhere = true, early = true, text = text }
		end
		table.insert(quests, {
			id = Fathom.QUEST,
			name = "Fathom",
			secret = true,
			steps = {
				step(gx, Gate.Y, gz, Fathom.PAID, "The old tunnel to Mango Key is open again! Drive in and down. Your air lasts a minute: bubbles fill it up."),
				step(gx, Gate.Y, gz, Fathom.SWITCH, "The Sea Gate is open, and something's uncovered in Town Square. Take it, and get out before the sea does!"),
				step(ex, Exit.Y, ez, Fathom.WON, "You outran the sea! The Maelstrom and the Lantern Tide aura are yours, and the tunnel's a road again. Well driven, Sea Warden!"),
			},
			finish = "Secret Side Quest found!",
			title = "Sea Warden",
			pay = { coins = 0, coinsPerLevel = 0, bucks = 0 },
			prize = { car = "maelstrom", aura = "lanterntide", coins = 700000, gems = 7000 },
		})
	end
	return quests
end

-- (Worked out when the game is published: shared/Baked.)
SideQuests.LIST = Baked.get("quests", build) :: { Quest }
-- The story missions, "Velora Nights" (shared/Story): Maya, Jett and the Chrome Kings.
for _, q in Story.quests() do
	table.insert(SideQuests.LIST, q)
end

-- How the quest givers (and the people in their quests) look: client/QuestFolk dresses a
-- townsperson (client/TownLife) in it; shared/QuestProps says where each stands.
SideQuests.LOOKS = {
	cows = { skin = "#f1c27d", shirt = "#c0392b", pants = "#3b5b8c", top = "stripe", hair = "long", hairColour = "#b0703a", hat = "sun", hatColour = "#e8cf8a", apron = "#3b5b8c", hold = "pail", pose = "wave" },
	pie = { skin = "#ffdbac", shirt = "#8e6fa8", pants = "#5d4037", top = "jacket", coat = "#a1887f", hair = "bun", hairColour = "#d9d9d9", glasses = true, apron = "#fafafa", hold = "pie", pose = "wave" },
	hats = { skin = "#e0ac69", shirt = "#f5f0e1", pants = "#6d4c41", top = "tee", hair = "short", hairColour = "#4e342e", hat = "flat", hatColour = "#5d4a3a", apron = "#ece4cf", beard = "#4e342e", hold = "hat", pose = "wave" },
	courier = { skin = "#8d5524", shirt = "#ef6c00", pants = "#263238", top = "polo", hair = "cap", hairColour = "#1b1b1b", hatColour = "#ef6c00", bag = "#5d4037", hold = "clipboard", pose = "wave" },
	hay = { skin = "#c68642", shirt = "#2e7d32", pants = "#3e4a59", top = "jacket", coat = "#2e7d32", hair = "ponytail", hairColour = "#2b1d17", hat = "beanie", hatColour = "#c62828", hold = "pitchfork", pose = "wave" },
	photos = { skin = "#ffdbac", shirt = "#263238", pants = "#795548", top = "hoodie", coat = "#455a64", hair = "curly", hairColour = "#c0392b", hat = "beret", hatColour = "#212121", glasses = true, hold = "camera", pose = "wave" },
	mayor = { skin = "#e0ac69", shirt = "#fafafa", pants = "#212121", top = "jacket", coat = "#1f2a44", hair = "short", hairColour = "#9e9e9e", hat = "top", hatColour = "#1b1b1b", sash = "#d4a72c", beard = "#9e9e9e", pose = "hold" },
	courierA = { skin = "#c68642", shirt = "#ad1457", pants = "#37474f", top = "tee", hair = "ponytail", hairColour = "#1b1b1b", pose = "wave" },
	courierB = { skin = "#ffdbac", shirt = "#546e7a", pants = "#424242", top = "jacket", coat = "#6d4c41", hair = "buzz", hairColour = "#bdbdbd", glasses = true, pose = "wave" },
	courierC = { skin = "#8d5524", shirt = "#1565c0", pants = "#455a64", top = "hoodie", coat = "#00838f", hair = "curly", hairColour = "#2b1d17", pose = "wave" },
	-- Velora City's quests (shared/CityQuests).
	fares = { skin = "#e0ac69", shirt = "#fdd835", pants = "#37474f", top = "jacket", coat = "#212121", hair = "short", hairColour = "#4e342e", hat = "flat", hatColour = "#212121", beard = "#4e342e", hold = "clipboard", pose = "wave" },
	fare1 = { skin = "#ffdbac", shirt = "#f8bbd0", pants = "#5d4037", top = "jacket", coat = "#7b1fa2", hair = "bun", hairColour = "#cfcfcf", glasses = true, hold = "shopping", pose = "wave" },
	fare2 = { skin = "#c68642", shirt = "#ffb300", pants = "#263238", top = "hoodie", coat = "#00897b", hair = "curly", hairColour = "#1b1b1b", hat = "beret", hatColour = "#c62828", hold = "canvas", pose = "wave" },
	fare3 = { skin = "#8d5524", shirt = "#d32f2f", pants = "#212121", top = "tee", hair = "cap", hairColour = "#1b1b1b", hatColour = "#1565c0", hold = "duffel", pose = "wave" },
	fare4 = { skin = "#f1c27d", shirt = "#fafafa", pants = "#1f2a44", top = "jacket", coat = "#1f2a44", hair = "short", hairColour = "#5d4037", glasses = true, hold = "briefcase", pose = "wave" },
	fare5 = { skin = "#e0ac69", shirt = "#212121", pants = "#37474f", top = "hoodie", coat = "#6a1b9a", hair = "ponytail", hairColour = "#ec407a", hold = "records", pose = "wave" },
	dumplings = { skin = "#f1c27d", shirt = "#c62828", pants = "#212121", top = "jacket", coat = "#b71c1c", hair = "bun", hairColour = "#9e9e9e", apron = "#fafafa", glasses = true, hold = "steamer", pose = "wave" },
	orderA = { skin = "#f1c27d", shirt = "#2e7d32", pants = "#37474f", top = "polo", hair = "short", hairColour = "#1b1b1b", glasses = true, pose = "wave" },
	orderB = { skin = "#ffdbac", shirt = "#8d6e63", pants = "#4e342e", top = "tee", hair = "ponytail", hairColour = "#3e2723", apron = "#a5d6a7", pose = "wave" },
	orderC = { skin = "#c68642", shirt = "#3949ab", pants = "#212121", top = "hoodie", coat = "#7e57c2", hair = "cap", hairColour = "#1b1b1b", hatColour = "#fdd835", pose = "wave" },
	orderD = { skin = "#e0ac69", shirt = "#fff59d", pants = "#5d4037", top = "tee", hair = "long", hairColour = "#6d4c41", apron = "#66bb6a", pose = "wave" },
	crates = { skin = "#c68642", shirt = "#ff6f00", pants = "#263238", top = "jacket", coat = "#ff8f00", hair = "short", hairColour = "#3e2723", hat = "hard", hatColour = "#fdd835", beard = "#3e2723", hold = "clipboard", pose = "wave" },
	deckhand1 = { skin = "#ffdbac", shirt = "#1565c0", pants = "#263238", top = "stripe", hair = "beanie", hat = "beanie", hatColour = "#c62828", beard = "#8d6e63", pose = "wave" },
	deckhand2 = { skin = "#8d5524", shirt = "#fafafa", pants = "#1f2a44", top = "stripe", hair = "beanie", hat = "beanie", hatColour = "#1f2a44", pose = "wave" },
	deckhand3 = { skin = "#e0ac69", shirt = "#f9a825", pants = "#37474f", top = "jacket", coat = "#f9a825", hair = "curly", hairColour = "#4e342e", pose = "wave" },
	biscuit = { skin = "#ffdbac", shirt = "#80deea", pants = "#3f51b5", top = "hoodie", coat = "#ff7043", hair = "ponytail", hairColour = "#d84315", hold = "lead", pose = "wave" },
	busker = { skin = "#8d5524", shirt = "#5d4037", pants = "#263238", top = "jacket", coat = "#4e342e", hair = "short", hairColour = "#1b1b1b", hat = "flat", hatColour = "#3e2723", beard = "#9e9e9e", glasses = true, pose = "wave" },
	paint = { skin = "#c68642", shirt = "#fafafa", pants = "#5c6bc0", top = "tee", hair = "curly", hairColour = "#6a1b9a", hat = "beret", hatColour = "#ff7043", apron = "#e0d6c2", hold = "brush", pose = "wave" },
	cats = { skin = "#a1665e", shirt = "#c62828", pants = "#212121", top = "jacket", coat = "#b71c1c", hair = "short", hairColour = "#1b1b1b", hat = "hard", hatColour = "#c62828", beard = "#1b1b1b", hold = "clipboard", pose = "wave" },
	firefighter = { skin = "#ffdbac", shirt = "#f9a825", pants = "#263238", top = "jacket", coat = "#f9a825", hair = "ponytail", hairColour = "#6d4c41", hat = "hard", hatColour = "#fdd835", pose = "hold" },
	hikers = { skin = "#c68642", shirt = "#6d8b3a", pants = "#5d4e37", top = "jacket", coat = "#556b2f", hair = "short", hairColour = "#4e342e", hat = "sun", hatColour = "#8d7350", beard = "#4e342e", hold = "clipboard", pose = "wave" },
	birds = { skin = "#ffdbac", shirt = "#a1887f", pants = "#6d4c41", top = "jacket", coat = "#8d6e63", hair = "curly", hairColour = "#bdbdbd", hat = "sun", hatColour = "#d7ccc8", glasses = true, hold = "binoculars", pose = "hold" },
	survey = { skin = "#8d5524", shirt = "#3949ab", pants = "#263238", top = "jacket", coat = "#1a237e", hair = "ponytail", hairColour = "#1b1b1b", glasses = true, hold = "clipboard", pose = "wave" },
	hiker1 = { skin = "#ffdbac", shirt = "#ff7043", pants = "#455a64", top = "hoodie", coat = "#f4511e", hair = "ponytail", hairColour = "#e0a96d", hat = "beanie", hatColour = "#26a69a", hold = "map", pose = "hold" },
	hiker2 = { skin = "#c68642", shirt = "#1e88e5", pants = "#37474f", top = "jacket", coat = "#1565c0", hair = "short", hairColour = "#2b1d17", hat = "flat", hatColour = "#455a64", beard = "#2b1d17", pose = "wave" },
	hiker3 = { skin = "#e0ac69", shirt = "#8e24aa", pants = "#5d4037", top = "hoodie", coat = "#7b1fa2", hair = "long", hairColour = "#212121", hold = "camera", pose = "hold" },
	clerk = { skin = "#a1665e", shirt = "#fafafa", pants = "#212121", top = "jacket", coat = "#4a148c", hair = "short", hairColour = "#1b1b1b", hat = "flat", hatColour = "#4a148c", pose = "hold" },
	-- The Midnight Museum's guards: Old Mo on the steps after dark, and the one asleep in the
	-- heist wing's gallery (QuestFolk pose "sleep": sat in his chair, chin on his chest).
	nightguard = { skin = "#8d5524", shirt = "#cfd8dc", pants = "#1f2a44", top = "jacket", coat = "#26324d", hair = "short", hairColour = "#bdbdbd", hat = "flat", hatColour = "#1f2a44", beard = "#e0e0e0", glasses = true, pose = "wave" },
	sleeper = { skin = "#ffdbac", shirt = "#cfd8dc", pants = "#1f2a44", top = "jacket", coat = "#26324d", hair = "short", hairColour = "#6d4c41", hat = "flat", hatColour = "#1f2a44", beard = "#6d4c41", pose = "sleep" },
	-- Detective Nora Quill by her case board in Velora Square (shared/LineZero).
	noraquill = { skin = "#c68642", shirt = "#f3ead8", pants = "#3a3230", top = "jacket", coat = "#b08d5b", hair = "long", hairColour = "#2b1d17", hat = "fedora", hatColour = "#6b4f34", hold = "lens", pose = "hold" },
	-- Marge, Old Mo's sister, on the Velora Motor Museum's ticket desk (shared/MotorMuseum).
	marge = { skin = "#8d5524", shirt = "#f3ead8", pants = "#4a3558", top = "jacket", coat = "#7a4f9a", hair = "bun", hairColour = "#d6d3d0", glasses = true, pose = "wave" },
	mascot = { skin = "#e0ac69", shirt = "#1e3a8a", pants = "#1e3a8a", top = "hoodie", coat = "#1565c0", hair = "short", hairColour = "#3e2723", pose = "wave" },
	-- Mango Key (shared/IslandQuests): summer clothes, shorts.
	coconuts = { skin = "#c68642", shirt = "#ff9800", pants = "#5d4037", top = "tee", shorts = true, hair = "bun", hairColour = "#2b1d17", apron = "#2e7d32", hold = "smoothie", pose = "wave" },
	surfboard = { skin = "#e0ac69", shirt = "#26c6da", pants = "#1565c0", top = "tee", shorts = true, hair = "curly", hairColour = "#f2c14e", pose = "wave" },
	turtles = { skin = "#8d5524", shirt = "#43a047", pants = "#d7ccc8", top = "polo", shorts = true, hair = "ponytail", hairColour = "#1b1b1b", hat = "sun", hatColour = "#e8cf8a", hold = "clipboard", pose = "wave" },
	lani = { skin = "#f1c27d", shirt = "#e53935", pants = "#e53935", top = "tee", shorts = true, hair = "ponytail", hairColour = "#ffd54f", hold = "binoculars", pose = "hold" },
	bo = { skin = "#a1665e", shirt = "#f5f0e1", pants = "#455a64", top = "stripe", shorts = true, hair = "short", hairColour = "#e0e0e0", hat = "bucket", hatColour = "#6d8b3a", beard = "#e0e0e0", hold = "rod", pose = "hold" },
	iris = { skin = "#ffdbac", shirt = "#f5f0e1", pants = "#37474f", top = "jacket", coat = "#1f3a5f", hair = "bun", hairColour = "#bdbdbd", glasses = true, pose = "wave" },
	-- The Sundown Badlands (shared/DesertQuests): Dr. Flint, Cookie Bea, Ranger Reyes and the hiker.
	fossils = { skin = "#e0ac69", shirt = "#d8c39a", pants = "#7a6446", top = "jacket", coat = "#a8875a", hair = "bun", hairColour = "#cfcfcf", hat = "sun", hatColour = "#cdb27c", glasses = true, hold = "clipboard", pose = "wave" },
	water = { skin = "#8d5524", shirt = "#f3e6d0", pants = "#3e4a5a", top = "tee", hair = "bun", hairColour = "#2b1d17", hat = "cowboy", hatColour = "#7a4a2a", apron = "#b5382a", hold = "pail", pose = "wave" },
	losthiker = { skin = "#c68642", shirt = "#cbb888", pants = "#4d5a3a", top = "jacket", coat = "#8a7a4c", hair = "ponytail", hairColour = "#2b1d17", hat = "cowboy", hatColour = "#a98a58", hold = "map", pose = "wave" },
	deserthiker = { skin = "#ffdbac", shirt = "#26a69a", pants = "#5d4e37", top = "hoodie", coat = "#ef6c00", hair = "curly", hairColour = "#6d4c41", hat = "beanie", hatColour = "#fdd835", hold = "flashlight", pose = "wave" },
	-- Snowcrest Peaks (shared/SnowQuests): Ranger Kari, the lost skier, Greta, Ivo of the patrol, Moe.
	lostskier = { skin = "#ffdbac", shirt = "#f5f5f5", pants = "#1f2933", top = "jacket", coat = "#d32f2f", hair = "ponytail", hairColour = "#d8a657", hat = "beanie", hatColour = "#f5f5f5", hold = "map", pose = "wave" },
	snowskier = { skin = "#c68642", shirt = "#ffca28", pants = "#37474f", top = "jacket", coat = "#00acc1", hair = "curly", hairColour = "#3b2416", hat = "beanie", hatColour = "#ff7043", hold = "flare", pose = "wave" },
	cocoarun = { skin = "#f1c9a5", shirt = "#ffffff", pants = "#4e342e", top = "jacket", coat = "#8e2f3c", hair = "bun", hairColour = "#c98a4b", apron = "#fdf3e0", hold = "cocoa", pose = "wave" },
	ivo = { skin = "#a1665e", shirt = "#f5f5f5", pants = "#1f2933", top = "jacket", coat = "#d32f2f", hair = "short", hairColour = "#1b1b1b", hat = "beanie", hatColour = "#1f2933", beard = "#1b1b1b", pose = "wave" },
	ploughpass = { skin = "#e0ac69", shirt = "#b0bec5", pants = "#37474f", top = "jacket", coat = "#ef8a17", hair = "short", hairColour = "#8d8d8d", hat = "flat", hatColour = "#4e342e", beard = "#bdbdbd", hold = "clipboard", pose = "wave" },
	-- Old Kimo, fishing off Port Sol's pier (the Temple of the Sun's first clue).
	-- Dusty Mae, the old prospector at the Rusty Spur (Sandglass City's first clue).
	mae = { skin = "#c98f66", shirt = "#b5643c", pants = "#5a4a3a", top = "jacket", coat = "#8a6a44", hair = "bun", hairColour = "#dcd6cc", hat = "cowboy", hatColour = "#6d4c30", hold = "map", pose = "hold" },
	-- Old Mortimer, Grimsworth Manor's groundskeeper, by its chained gates with his lantern.
	mortimer = { skin = "#e2b898", shirt = "#d8ccb0", pants = "#4a3e34", top = "jacket", coat = "#5e4a36", glasses = true, hair = "short", hairColour = "#d8d8d8", hat = "flat", hatColour = "#2a2622", beard = "#e0e0e0", hold = "lantern", pose = "hold" },
	-- Old Bertil at Hollowmere Lodge's front desk since 1931 (the Comet Vault's first clue).
	bertil = { skin = "#e9c3a3", shirt = "#f5f0e1", pants = "#2b2b2b", top = "jacket", coat = "#6e2323", glasses = true, hair = "short", hairColour = "#e6e6e6", beard = "#efefef", pose = "hold" },
	-- Wendell, caretaker of Halloran's Lab for forty years, in its canteen by the kettle.
	wendell = { skin = "#d9a47c", shirt = "#c9b48a", pants = "#3c4652", top = "jacket", coat = "#4f6375", glasses = true, hair = "short", hairColour = "#e4e4e4", hat = "flat", hatColour = "#39434f", beard = "#eaeaea", pose = "hold" },
	-- Pilar Sorrel, the mapmaker camped in the Lost Valley (client/Serpent).
	quill = { skin = "#b97a56", shirt = "#e9dcc0", pants = "#6b5a3e", top = "jacket", coat = "#4f7a5a", glasses = true, hair = "short", hairColour = "#5b3a24", hat = "sun", hatColour = "#c9a86a", pose = "hold" },
	kimo = { skin = "#8d5524", shirt = "#5c7c8a", pants = "#d7ccc8", top = "tee", shorts = true, hair = "short", hairColour = "#eeeeee", hat = "sun", hatColour = "#d8c27a", beard = "#eeeeee", hold = "rod", pose = "hold" },
}
-- The story cast's looks (shared/Story).
for id, look in Story.LOOKS do
	SideQuests.LOOKS[id] = look
end
SideQuests.byId = {} :: { [string]: Quest }
for _, q in SideQuests.LIST do
	SideQuests.byId[q.id] = q
end

-- What a quest pays at a level.
-- The night a moment belongs to (for steps one a night: Step.needs "NewNight:<quest id>"): the
-- shared town clock's day is 20 minutes (game/clock DAY_MS), and its night opens just past 0.25 of
-- the way through (game/clock isNight, warped), so the count goes up at 0.2: a step reached by day
-- counts toward the night before, and that day's own night is a new one.
SideQuests.DAY_MS = 20 * 60000
function SideQuests.nightId(ms: number): number
	return math.floor(ms / SideQuests.DAY_MS - 0.2)
end

-- Whether (x, z) is by the Star Circle's crater (in the south woods' hills, short of the farmland:
-- server/SideQuests checks quests there too).
function SideQuests.nearCrater(x: number, z: number): boolean
	local c = Landscape.STAR_CRATER
	return (x - c.x) ^ 2 + (z - c.z) ^ 2 < 300 * 300
end

-- Every quest's spots and givers in the countryside, short of the farmland (Birdwatch's lake shore,
-- Bunker 9's island and masts, the Shipwreck Cove's beach: server/SideQuests checks quests near them
-- too, as it does by the crater; tests/walkthrough checks every spot is watched).
SideQuests.INLAND = {} :: { { number } }
for _, q in SideQuests.LIST do
	do
		local g = q.giver :: any
		if g and not g.city and math.max(math.abs(g.x), math.abs(g.z)) < 4600 then
			table.insert(SideQuests.INLAND, { g.x, g.z })
		end
		for _, st in q.steps do
			if math.max(math.abs(st.x), math.abs(st.z)) < 4600 and not (q.giver and (q.giver :: any).city) then
				table.insert(SideQuests.INLAND, { st.x, st.z })
			end
		end
	end
end
function SideQuests.nearInland(x: number, z: number): boolean
	for _, p in SideQuests.INLAND do
		if (x - p[1]) ^ 2 + (z - p[2]) ^ 2 < 120 * 120 then
			return true
		end
	end
	return false
end

-- The quests with a step that needs a new night (the server stamps the night each step is reached).
SideQuests.NIGHTLY = {} :: { string }
for _, q in SideQuests.LIST do
	for _, st in q.steps do
		if st.needs == `NewNight:{q.id}` then
			table.insert(SideQuests.NIGHTLY, q.id)
			break
		end
	end
end

-- A timed step needs its run's clock still going (server/SideQuests: "Leg:<quest id>").
for _, q in SideQuests.LIST do
	for _, st in q.steps do
		if st.timed and not st.needs then
			st.needs = `Leg:{q.id}`
		end
	end
end

-- Where a run to step p starts again once its time's run out (and where the server starts its
-- clock): the giver ("restart" = "giver", or the first step), or the step before.
function SideQuests.restartAt(q: Quest, p: number): (number?, number?, number?)
	local s = q.steps[p]
	if not s then
		return nil
	end
	if (s.restart == "giver" or p == 1) and q.giver then
		return q.giver.x, q.giver.y, q.giver.z
	end
	local b = q.steps[p - 1]
	if b then
		return b.x, b.y, b.z
	end
	return nil
end

function SideQuests.reward(q: Quest, level: number): { coins: number, bucks: number? }
	local own = q.pay
	if own then
		return { coins = own.coins + own.coinsPerLevel * math.max(1, math.floor(level)), bucks = own.bucks }
	end
	return {
		coins = SideQuests.PAY.coins + SideQuests.PAY.coinsPerLevel * math.max(1, math.floor(level)),
		bucks = if q.secret then SideQuests.PAY.secretBucks else nil,
	}
end

local function near(x: number, z: number, px: number, pz: number, reach: number?): boolean
	local r = reach or SideQuests.REACH
	return (x - px) ^ 2 + (z - pz) ^ 2 <= r * r
end

-- Whether a player at (px, py, pz) is at step s (py: their middle's height; a step with a band
-- needs it, so the spot under the street can't be reached from the street over it, or back; a step
-- that needs a flag needs it in flags).
local function at(s: Step, px: number, pz: number, py: number?, flags: { [string]: boolean }?): boolean
	if s.needs and not (flags and flags[s.needs]) then
		return false
	end
	if s.anywhere and s.needs then
		-- Done by its flag alone, wherever you are and at any height (a story race won:
		-- shared/Story; play-test 4 won on the highway and drove on down into Highvale).
		return true
	end
	if s.band then
		if py == nil or py < s.band[1] or py > s.band[2] then
			return false
		end
	end
	return near(s.x, s.z, px, pz, s.reach)
end
SideQuests.at = at

-- Whether a giver offers their quest yet (Quest.after: once another's come that far).
function SideQuests.offered(q: Quest, progress: { [string]: number }): boolean
	local after = q.after
	return after == nil or (progress[after.id] or 0) >= after.step
end

-- One move: a player at (x, z) (their middle at height y) with progress (quest id -> step: 0 not begun, 1..n reaching step n,
-- n + 1 heading back to the giver, DONE finished). Returns what changed: a list of
-- { id, step (the new step), event ("start" | "step" | "back" | "finish") }. Doesn't change progress.
-- y (the player's middle's height) and flags (set by the server) only matter for banded or flagged steps.
export type Change = { id: string, step: number, event: string }
function SideQuests.move(progress: { [string]: number }, x: number, z: number, y: number?, flags: { [string]: boolean }?): { Change }
	local out: { Change } = {}
	-- (A story mission's giver standing in for a townsperson (shared/Story covers): talking to them
	-- then is the story's, not their own quest's; client/SideQuests hides theirs meanwhile.)
	local covered: { [string]: boolean } = {}
	for _, q in SideQuests.LIST do
		if q.covers and (progress[q.id] or 0) < SideQuests.DONE and SideQuests.offered(q, progress) then
			covered[q.covers] = true
		end
	end
	for _, q in SideQuests.LIST do
		local step = progress[q.id] or 0
		if step >= SideQuests.DONE then
			continue
		end
		local n = #q.steps
		if step == 0 then
			if q.giver and not covered[q.id] and (not q.driving or (flags ~= nil and flags.Driving == true)) and SideQuests.offered(q, progress) and near(q.giver.x, q.giver.z, x, z, q.giver.reach) then
				table.insert(out, { id = q.id, step = 1, event = "start" })
			end
			-- (A secret whose later steps can be done before its first clue's found: Sandglass City's
			-- shards without ever meeting Dusty Mae. It starts from the furthest one done.)
			local from = 0
			for i, s in q.steps do
				if s.early and at(s, x, z, y, flags) then
					from = i
				end
			end
			if from > 0 then
				table.insert(out, { id = q.id, step = if from == n then SideQuests.DONE else from + 1, event = if from == n then "finish" else "step" })
			elseif not q.giver and at(q.steps[1], x, z, y, flags) then
				-- A secret one starts at its first clue, already reached.
				table.insert(out, { id = q.id, step = if n == 1 then SideQuests.DONE else 2, event = if n == 1 then "finish" else "step" })
			end
		elseif step <= n then
			local s = q.steps[step]
			if at(s, x, z, y, flags) then
				if step < n then
					table.insert(out, { id = q.id, step = step + 1, event = "step" })
				elseif q.giver and not q.stay then
					table.insert(out, { id = q.id, step = n + 1, event = "back" })
				else
					table.insert(out, { id = q.id, step = SideQuests.DONE, event = "finish" })
				end
			end
		elseif q.giver and near(q.giver.x, q.giver.z, x, z) then
			table.insert(out, { id = q.id, step = SideQuests.DONE, event = "finish" })
		end
	end
	return out
end

-- The player's progress as text for their "SideQuests" attribute ("cows=2,pie=99"), and back.
function SideQuests.encode(progress: { [string]: number }): string
	local parts = {}
	for _, q in SideQuests.LIST do
		local s = progress[q.id]
		if s and s > 0 then
			table.insert(parts, `{q.id}={s}`)
		end
	end
	return table.concat(parts, ",")
end

function SideQuests.decode(text: string?): { [string]: number }
	local out: { [string]: number } = {}
	for id, s in string.gmatch(text or "", "([%w_]+)=(%d+)") do
		if SideQuests.byId[id] then
			out[id] = tonumber(s) :: number
		end
	end
	return out
end

-- What a player should do next on a quest (for the tracker), or nil.
function SideQuests.hint(q: Quest, step: number): string?
	if step <= 0 or step >= SideQuests.DONE then
		return nil
	end
	if q.secret then
		-- What the last spot reached said: the clue to the next (at the first, the giver's riddle).
		if step == 1 and q.giver then
			return q.giver.say
		end
		return q.steps[math.max(1, step - 1)].text
	end
	if step <= #q.steps then
		return q.steps[step].text
	end
	return if q.giver then `Head back to {q.giver.name}.` else nil
end

-- Where the next marker goes, or nil.
function SideQuests.target(q: Quest, step: number): (number?, number?, number?)
	if step <= 0 or step >= SideQuests.DONE then
		return nil
	end
	if step <= #q.steps then
		local s = q.steps[step]
		return s.x, s.y, s.z
	end
	if q.giver then
		return q.giver.x, q.giver.y, q.giver.z
	end
	return nil
end

-- The map's search circle for a secret (Kegan 2026-12-18: "giving hints to location of next quest via a
-- visual queue in the map", "this queue only appears after they start the initial quest or find the
-- secret"): once a secret's under way, a circle SEARCH_R across round where its next spot is, its middle
-- set off from the spot (the same way every time for that step) so it says roughly where, not exactly.
-- A secret that carries on from another (the Catacombs' deeper levels, the Sky Climb: its first step
-- needs the other done) counts as under way once that one's done. Returns x, z, r or nil.
SideQuests.SEARCH_R = 270
-- The middle of a circle r across round (x, z), set off from it (the same way every time for a name
-- and a number), so the spot's somewhere inside but never in the middle.
function SideQuests.around(name: string, n: number, x: number, z: number, r: number): (number, number)
	local h = 0
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 100003
	end
	h = (h + n * 7919) % 100003
	local a = (h % 360) / 180 * math.pi
	local d = r * (0.2 + (h // 360) % 100 / 100 * 0.35)
	return x + math.cos(a) * d, z + math.sin(a) * d
end
function SideQuests.searchArea(q: Quest, step: number, progress: { [string]: number }?): (number?, number?, number?)
	if not q.secret or q.roams or step >= SideQuests.DONE then
		return nil
	end
	if step <= 0 then
		local n = q.steps[1] and q.steps[1].needs
		local before = n and SideQuests.byId[string.lower(string.sub(n, 1, 1)) .. string.sub(n, 2)]
		if q.giver or not before or ((progress or {})[before.id] or 0) < SideQuests.DONE then
			return nil
		end
		step = 1
	end
	local x, _, z = SideQuests.target(q, step)
	if not x or not z then
		return nil
	end
	local cx, cz = SideQuests.around(q.id, step, x, z, SideQuests.SEARCH_R)
	return cx, cz, SideQuests.SEARCH_R
end

return SideQuests
