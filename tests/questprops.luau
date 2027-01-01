--!nocheck
-- The things at the Side Quests' spots (shared/QuestProps): something to see at every step,
-- nothing standing in a farm's buildings or the rim's rock, and each kept small for phones.
local SideQuests = require("../src/shared/SideQuests")
local QuestProps = require("../src/shared/QuestProps")
local Landscape = require("../src/shared/Landscape")
local Metro = require("../src/shared/Metro")

return function(test)
	local groups = QuestProps.build("winter")

	test("questprops: every step of the farm, Highvale and first three secret quests has something there", function()
		-- (The Rooftop Run's and the Sky Climb's steps are on the course itself: shared/SkyRun.)
		local SKIP = { sewer = true, icecave = true, cata1 = true, cata2 = true, cata3 = true, cata4 = true, rooftop = true, skyclimb = true, skyframe = true, funland = true, cove = true } -- (Funland: the park itself, tests/themepark)
		for _, q in SideQuests.LIST do
			-- (The story's missions: their people are client/Story's, their spots the streets: tests/story.)
			if SKIP[q.id] or q.story then
				continue
			end
			for k, s in q.steps do
				-- (Stargazer Point's telescope is the camp's own: FarmProps.camp.)
				if q.id == "circle" and q.steps[k].needs == "star.scope" then
					continue
				end
				-- (The Midnight Museum's frame, side door and heist rooms are the museum itself:
				-- shared/Museum, tests/museum.)
				if q.id == "museum" and (k == 1 or k >= 8) then
					continue
				end
				-- (The Phantom's sighting, races and car are client/Phantom's: tests/phantom.)
				if q.id == "phantom" and (k == 1 or k >= 6) then
					continue
				end
				-- (Bunker 9's boathouse, masts and levels are client/Bunker's: tests/bunker.)
				-- (The Keeper's Pipes' vent, valves and chest are client/GusPipes': tests/guspipes.)
				-- (The Temple of the Sun's Kimo, cave, altar, door and vault are client/IslandTemple's and
				-- shared/IslandTemple's: tests/temple. Grimsworth Manor's Mortimer, graves, crypt and
				-- rooms are client/Mansion's and shared/Mansion*'s: tests/mansion.
				-- Sandglass City's Dusty Mae, dial and rooms are client/Sandglass's: tests/sandglass. The
				-- Comet Vault's are client/Vale's and shared/Vale*'s: tests/valeserver. The Stone
				-- Serpent's are client/Serpent's and shared/Valley*'s and Serpent*'s: tests/serpent. Halloran's
				-- Lab's truck, rock, hall and chambers are client/CliffLab's: tests/clifflab, tests/labrooms. Velora
				-- 1955's are client/OldTown's and shared/Past*'s: tests/pastmarks, tests/past. Fathom's
				-- are client/Fathom*'s: tests/fathom, tests/fathomend. Blackgull
				-- Prison's are client/Blackgull's and client/Prison*'s: tests/blackgull, tests/prison.
				-- Canary Deep's are shared/Mine*'s: tests/mine. The Motor Museum's night is client/Motor*'s:
				-- tests/motornight. The Ember Forge's are client/Forge*'s: tests/forge.)
				if q.id == "bunker" or q.id == "gus" or q.id == "temple" or q.id == "manor" or q.id == "sandglass" or q.id == "cometvault" or q.id == "stoneserpent" or q.id == "emberforge" or q.id == "station13" or q.id == "clifflab" or q.id == "past55" or q.id == "fathom" or q.id == "blackgull" or q.id == "canarydeep" or q.id == "nightmuseum" or q.id == "breakaway" then
					continue
				end
				-- (Plough the Pass's snowdrifts are client/SnowQuests': tests/snowquests.)
				if q.id == "ploughpass" and k == 2 then
					continue
				end
				-- (Turtle Night's shallows: the hatchlings following you there are client/IslandQuests'.)
				if q.id == "turtles" and k % 2 == 0 then
					continue
				end
				local found = false
				for _, g in groups do
					if g.quest == q.id and (g.x - s.x) ^ 2 + (g.z - s.z) ^ 2 < (SideQuests.REACH + 14) ^ 2 then
						found = true
						break
					end
				end
				assert(found, `{q.id} step {k} has nothing at it`)
			end
			-- (Old Silas is drawn by client/Catacombs: tests/catacombs.)
			if q.giver and not q.secret and not q.giver.drawn then
				local who = false
				for _, g in groups do
					if g.id == `giver:{q.id}` then
						who = g.folk ~= nil
					end
				end
				assert(who, `{q.id}'s giver isn't drawn`)
				assert(q.giver.thanks, `{q.id}'s giver has no thanks`)
			end
		end
	end)

	test("questprops: givers and their things stand clear of farm buildings, machines and fences", function()
		for _, q in SideQuests.LIST do
			local g = q.giver
			if g and g.farm then
				local u, v = SideQuests.clearNear(g, 0, 0, 7.5)
				assert(u == 0 and v == 0, `{q.id}'s giver stands too close to something in the yard`)
			end
		end
	end)

	test("questprops: nothing out in the fields is in the rim's rock", function()
		for _, g in groups do
			-- (Velora City's are on its streets: tests/cityquests.)
			-- (The Sundown Badlands' are past the rim: tests/desertquests. So are Snowcrest Peaks': tests/snowquests.)
			local quest = SideQuests.byId[g.quest]
			-- (The Breakaway's stand along its own way, over there too: tests/breakaway.)
			if g.quest == "breakaway" or Metro.inside(g.x, g.z) or (quest and quest.giver and (quest.giver.desert or quest.giver.snow)) then
				continue
			end
			assert(not Landscape.inRock(g.x, g.z, 4), `{g.id} is in the rock at {g.x}, {g.z}`)
		end
	end)

	test("questprops: each group is small (phones) and shows over a sensible range", function()
		local total = 0
		for _, g in groups do
			assert(#g.pieces <= 140, `{g.id} has {#g.pieces} pieces`)
			assert(g.lo >= 0 and g.hi <= SideQuests.DONE and g.lo <= g.hi, `{g.id} shows {g.lo}..{g.hi}`)
			assert(SideQuests.byId[g.quest], `{g.id}'s quest {g.quest}`)
			total += #g.pieces
		end
		-- (Only groups within PROP_DRAW of the camera are built; the Midnight Run's arches and board
		-- along the Old Road took it past 2,500 in 2026-12; Mango Key's quests, 3,100;
		-- the Sundown Badlands' three, 3,250; Snowcrest Peaks' three, 3,400; the Breakaway's ditches,
		-- bridge and posters all round the map, 4,800.)
		assert(total < 4900, `{total} pieces in all`)
	end)

	-- (A sign's words go on its Front face, w by h: on a board turned edge on they'd sit on a sliver,
	-- as the taxi rank's TAXI and the City Key's weathervane 9 did.)
	test("quest props: every sign's words have a face wide enough to read", function()
		local bad = {}
		for _, g in QuestProps.build() do
			for _, p in g.pieces do
				if p.text and (p.w < 0.5 or p.h < 0.3) then
					table.insert(bad, `{g.id} {p.n} '{p.text}' {p.w}x{p.h}`)
				end
			end
		end
		assert(#bad == 0, table.concat(bad, ", "))
	end)
end
