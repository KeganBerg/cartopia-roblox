--!strict
-- Story missions, "Meridian Nights" (Kegan's approved plan, 2026-12-24: "Build it as shown").
--
-- You roll into Meridian with a starter car. A street crew, the Chrome Kings, run the city's roads
-- and are squeezing out everyone you meet. Chapter by chapter you make friends, find out what their
-- boss is up to and beat him in a midnight race to become King of Meridian.
--
-- Each mission is a quest like a Side Quest (shared/SideQuests: the server moves it on and pays it,
-- 600 coins + 200 a level), with:
--   story = { ch, m }       its chapter and its place in it (missions open one after another)
--   talk = { start, finish } what the cast say as it starts and as it ends, a line at a time, on
--                           client/Popups/Story's talk card (a face, a name, one short line)
--   giver.drawn             the cast are drawn by client/Story (a gold star over whoever has the next
--                           mission), not by shared/QuestProps
-- The last mission of each chapter carries the chapter's prize (Kegan's numbers): its pay plus
-- the chapter's coins, gems and item, on the chapter card.
--
-- Plain arithmetic: shared/SideQuests, the server, the client and the tests share it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Harbour = shared("Harbour")
local CityQuests = shared("CityQuests")
local CityRoute = shared("CityRoute")
local StoryRace = shared("StoryRace")

local Story = {}

Story.NAME = "Meridian Nights"
Story.STAR = "#ffd23f" -- the star over the cast, the story's cards
Story.KINGS = "#8e44ff" -- the Chrome Kings' purple

-- ---- The cast ----------------------------------------------------------------------------------
-- Who's who: their name on the talk card, the colour behind their face, and how they look (the
-- Side Quests' townsfolk: client/QuestFolk). Sal, Mei, Gus and Captain Reyes are the townsfolk
-- players already know (their quests' looks in shared/SideQuests.LOOKS).
export type Cast = { name: string, colour: string, look: string }
Story.CAST = {
	maya = { name = "Maya Cruz", colour = "#ff6a13", look = "maya" },
	jett = { name = "Jett", colour = "#8e44ff", look = "jett" },
	steele = { name = "Victor Steele", colour = "#3a3f4a", look = "steele" },
	sal = { name = "Sal the Cabbie", colour = "#fdd835", look = "fares" },
	mei = { name = "Auntie Mei", colour = "#c62828", look = "dumplings" },
	reyes = { name = "Captain Reyes", colour = "#b71c1c", look = "cats" },
} :: { [string]: Cast }

-- Their looks (shared/SideQuests merges these into LOOKS for client/QuestFolk).
Story.LOOKS = {
	-- Maya: a young mechanic in orange overalls, a bandana, a spanner in hand.
	maya = { skin = "#c68642", shirt = "#ff6a13", pants = "#ff6a13", top = "jacket", coat = "#e65100", hair = "ponytail", hairColour = "#2b1d17", hat = "beanie", hatColour = "#1c2733", hold = "clipboard", pose = "wave" },
	-- Jett: the Chrome Kings' cocky rookie, purple jacket, shades, slicked hair.
	jett = { skin = "#f1c27d", shirt = "#212121", pants = "#1c1c24", top = "jacket", coat = "#8e44ff", hair = "short", hairColour = "#1b1b22", glasses = true, pose = "hold" },
	-- Victor Steele: the Kings' boss, a charcoal suit and silver hair.
	steele = { skin = "#e0ac69", shirt = "#cfd8dc", pants = "#263238", top = "jacket", coat = "#2b2f38", hair = "short", hairColour = "#cfd8dc", glasses = true, beard = "#9e9e9e", pose = "hold" },
}

-- ---- The chapters ------------------------------------------------------------------------------
-- Their names and prizes (Kegan's, 2026-12-24). paint: a colour only the story gives (Story.PAINTS).
export type Chapter = { n: number, name: string, prize: { coins: number, gems: number, paint: string?, title: string?, aura: string?, car: string? } }
Story.CHAPTERS = {
	{ n = 1, name = "New in Town", prize = { coins = 25000, gems = 250, paint = "cruzorange" } },
	{ n = 2, name = "Friends in Low Places", prize = { coins = 50000, gems = 500, title = "Street Name" } },
	{ n = 3, name = "Under the City", prize = { coins = 100000, gems = 1000, aura = "sewerglow" } },
	{ n = 4, name = "The Big Fire", prize = { coins = 150000, gems = 1500, title = "Hero of Meridian" } },
	{ n = 5, name = "King of Meridian", prize = { coins = 500000, gems = 5000, car = "kingsway", aura = "crown", title = "King of Meridian" } },
} :: { Chapter }

-- The story's own paints: a colour for any car, open once its chapter's done (client/PaintShop,
-- server "storyPaint").
export type Paint = { id: string, name: string, color: string, chapter: number }
Story.PAINTS = {
	{ id = "cruzorange", name = "Cruz Orange", color = "#ff6a13", chapter = 1 },
} :: { Paint }
function Story.paintById(id: string): Paint?
	for _, p in Story.PAINTS do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- ---- Places ------------------------------------------------------------------------------------

export type Stand = { x: number, y: number, z: number, yaw: number, u: number, v: number, name: string? }

-- A stand in the harbour block's frame (shared/Harbour: u, v from its middle), facing `face`
-- (a turn in the city's frame from +v: -pi/2 faces -u).
local function harbour(u: number, v: number, face: number): Stand
	return CityQuests.harbourStand(u, v, face)
end

-- A stand on the street at city (u, v) (the road's top), facing along (du, dv).
local function street(u: number, v: number, du: number, dv: number, name: string?): Stand
	local x, z = Metro.toWorld(u, v)
	local wx, wz = Metro.toWorld(u + du, v + dv)
	return { x = x, y = Metro.Y, z = z, yaw = math.atan2(wx - x, wz - z), u = u, v = v, name = name }
end

-- Maya's garage, Cruz Customs (shared/Harbour.CRUZ): she stands on the apron by the open bay,
-- facing Laurel Ave.
local C = Harbour.CRUZ
local mayaCache: Stand? = nil
function Story.maya(): Stand
	if not mayaCache then
		mayaCache = harbour(C.u - C.w / 2 - 3.5, C.v + C.bay + C.door / 2 + 2.2, -math.pi / 2)
	end
	return mayaCache :: Stand
end
-- The open bay's middle, inside (where a car pulls in).
function Story.bay(): Stand
	return harbour(C.u - 2, C.v + C.bay, -math.pi / 2)
end

-- Every business Meridian's quests can send you to, picked by kind and street distance
-- (shared/CityQuests.pick); a stop at its kerb.
local function shopStop(from: Stand, kind: string, district: string?, want: number, used: { [string]: boolean }): Stand
	local b = CityQuests.pick(from, kind, district, want, used)
	local s = CityQuests.atShop(b, CityQuests.STOP, 0)
	return s
end

-- ---- Chapter 1: New in Town --------------------------------------------------------------------

export type Talk = { who: string, line: string }

local ch1: any = nil
function Story.chapter1(): any
	if ch1 then
		return ch1
	end
	local maya = Story.maya()
	local U, V = Metro.U_LINES, Metro.V_LINES
	-- 1. The tour: the ferry dock, the Raceway's wall on Mill St, Park Street's start arch.
	local ferry = harbour(Harbour.ARRIVE.u, Harbour.ARRIVE.v, 0)
	local raceway = street((U[10] + U[13]) / 2, V[2], -1, 0, "the Raceway")
	local arch = street(Metro.RACE.u0 + 140, Metro.RACE.v, 1, 0, "Park Street")
	-- 2. The parts: three shops a courier left them at, each before it shuts.
	local used: { [string]: boolean } = {}
	local parts = {
		shopStop(maya, "fish", "seaport", 700, used),
		nil :: any,
		nil :: any,
	}
	parts[2] = shopStop(parts[1], "books", nil, 900, used)
	parts[3] = shopStop(parts[2], "tea", nil, 900, used)
	-- 3. The tail: a car park across town to duck into.
	local hide: Stand? = nil
	do
		local best, bd = nil, math.huge
		for _, p in CityRoute.places() do
			if p.kind == "garage" then
				local d = math.abs(math.abs(p.u - maya.u) + math.abs(p.v - maya.v) - 3000)
				if d < bd then
					best, bd = p, d
				end
			end
		end
		assert(best, "no car park in Meridian")
		local x, z = Metro.toWorld(best.u, best.v)
		hide = { x = x, y = Metro.Y, z = z, yaw = 0, u = best.u, v = best.v, name = best.name }
	end
	-- 4. Jett's race (shared/StoryRace "jett1"): he waits on the sidewalk by the start box.
	local race = StoryRace.byId.jett1
	ch1 = { maya = maya, ferry = ferry, raceway = raceway, arch = arch, parts = parts, hide = hide :: Stand, jett = race.giver, race = race }
	return ch1
end

-- ---- The quests --------------------------------------------------------------------------------

-- A step at a stand in Meridian (on its streets: not the sewer under them).
local function step(st: Stand, text: string, extra: { [string]: any }?): any
	local out: { [string]: any } = { x = st.x, y = st.y, z = st.z, text = text, band = CityQuests.BAND }
	if extra then
		for k, v in extra do
			out[k] = v
		end
	end
	return out
end

local function giver(who: string, st: Stand, say: string, thanks: string): any
	return { name = Story.CAST[who].name, x = st.x, y = st.y, z = st.z, yaw = st.yaw, say = say, thanks = thanks, city = true, drawn = true, star = true, cast = who }
end

-- The missions in order (shared/SideQuests adds them to its list). Ids are saved: never rename.
local list: { any }? = nil
function Story.quests(): { any }
	if list then
		return list
	end
	local out = {}
	local c = Story.chapter1()
	local function add(q: any)
		local prev = out[#out]
		if prev then
			q.after = { id = prev.id, step = 99 }
		end
		table.insert(out, q)
	end
	-- 1.1 New in Town: Maya sends you round the city to see what you've got.
	add({
		id = "story1a",
		name = "New in Town",
		secret = false,
		story = { ch = 1, m = 1 },
		giver = giver("maya", c.maya, "New in town? Let's see you drive. Lap the city and come back.", "Not bad at all. Welcome to Cruz Customs!"),
		steps = {
			step(c.ferry, "Drive to the ferry dock at the end of the Seaport."),
			step(c.raceway, "Cruise past the Cartopia Raceway on Mill St."),
			step(c.arch, "Hit the half-mile arch on Park Street."),
		},
		finish = "Maya's impressed.",
		talk = {
			start = {
				{ who = "maya", line = "New in town? Nice ride." },
				{ who = "maya", line = "Lap the city for me: the ferry, the Raceway, Park Street." },
			},
			finish = {
				{ who = "maya", line = "Not bad! I'm Maya. This is my garage." },
			},
		},
	})
	-- 1.2 Parts Run: three parts left at the wrong shops, each before it shuts.
	do
		local steps = {}
		local from = c.maya
		for k, st in c.parts do
			table.insert(steps, step(st, `Part {k} of 3: grab it at {st.name} before it shuts!`, {
				timed = CityQuests.driveTime(from, st) + 10,
				restart = "giver",
				late = "Too late, it shut! Back to Maya's to try again.",
			}))
			from = st
		end
		add({
			id = "story1b",
			name = "Parts Run",
			secret = false,
			story = { ch = 1, m = 2 },
			giver = giver("maya", c.maya, "A courier dropped my parts all over town! Grab all three.", "Every part! Now I can fix the lift."),
			steps = steps,
			finish = "Maya's lift is working again.",
			talk = {
				start = {
					{ who = "maya", line = "A courier dropped my parts all over town!" },
					{ who = "maya", line = "Grab all three before the shops shut." },
				},
				finish = {
					{ who = "maya", line = "Every part! You're quick." },
				},
			},
		})
	end
	-- 1.3 Shake the Tail: the Chrome Kings follow you out; lose them in a car park.
	add({
		id = "story1c",
		name = "Shake the Tail",
		secret = false,
		story = { ch = 1, m = 3 },
		giver = giver("maya", c.maya, "Purple cars outside. That's the Chrome Kings. Lose them!", "You lost them! Jett won't like that."),
		steps = {
			step(c.hide, `Lose the Chrome Kings: duck into {c.hide.name}!`, {
				timed = CityQuests.driveTime(c.maya, c.hide),
				restart = "giver",
				reach = 22,
				late = "They boxed you in! Back to Maya's to shake them again.",
				chase = true,
			}),
		},
		finish = "The Chrome Kings lost you.",
		talk = {
			start = {
				{ who = "maya", line = "Uh oh. Purple cars. That's the Chrome Kings." },
				{ who = "maya", line = "They run these streets. Lose them!" },
			},
			finish = {
				{ who = "maya", line = "You lost them! Their rookie Jett won't like that." },
				{ who = "maya", line = "He wants a race. He's waiting by the Seaport." },
			},
		},
	})
	-- 1.4 Jett's Challenge: two laps round the Seaport against the Kings' rookie (shared/StoryRace).
	add({
		id = "story1d",
		name = "Jett's Challenge",
		secret = false,
		story = { ch = 1, m = 4, chapter = 1 },
		giver = giver("jett", c.jett, "So you're the one who lost my crew. Race me. Two laps.", "...Lucky. Steele will hear about this."),
		steps = {
			step(c.race.boxStand, "Stop in the box by Jett's car and press RACE. Beat him!", { needs = StoryRace.key(c.race), anywhere = true }),
		},
		stay = true,
		finish = "You beat Jett!",
		race = "jett1",
		prize = Story.CHAPTERS[1].prize,
		talk = {
			start = {
				{ who = "jett", line = "So you're the one who lost my crew." },
				{ who = "jett", line = "Race me. Two laps. Loser leaves town." },
			},
			finish = {
				{ who = "jett", line = "...Lucky. Steele will hear about this." },
				{ who = "maya", line = "You beat Jett! Take my own paint: Cruz Orange." },
			},
		},
	})
	list = out
	return out
end

-- Every mission by id.
Story.byId = {} :: { [string]: any }
for _, q in Story.quests() do
	Story.byId[q.id] = q
end

-- The chapter a mission ends, or nil.
function Story.chapterOf(q: any): Chapter?
	local s = q and q.story
	return if s and s.chapter then Story.CHAPTERS[s.chapter] else nil
end

-- Whether a chapter is done for this progress (quest id -> step).
function Story.chapterDone(n: number, progress: { [string]: number }): boolean
	for _, q in Story.quests() do
		if q.story.chapter == n then
			return (progress[q.id] or 0) >= 99
		end
	end
	return false
end

-- The mission to do next (the first not done), or nil once the story's done so far.
function Story.next(progress: { [string]: number }): any
	for _, q in Story.quests() do
		if (progress[q.id] or 0) < 99 then
			return q
		end
	end
	return nil
end

return Story
