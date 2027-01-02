--!strict
-- GUIDE ME (Kegan, 2026-12-28), the button on the maps' quest and clue cards (client/Popups/ClueCard):
-- the violet line and arrow Velora's GPS draws (client/CityGps), but anywhere in the world, along the
-- roads (shared/WorldRoute) to that quest's next spot or to the edge of that clue's circle. Finding the
-- exact spot inside is still the player's.
--
-- It keeps up with the quest: when its next step begins, it goes on to that. It ends when they get
-- there, when the quest's done or against the clock, or with STOP on the card. One guide at a time, and
-- it shares the one line with Velora's own pins, taxi fares and the story: whoever asked last has it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityGps = require(script.Parent.CityGps) :: any
local TownCamera = require(script.Parent.TownCamera) :: any

local GuideMe = {}

GuideMe.THERE = 26 -- this close to a spot: they're there

local player = Players.LocalPlayer
local PREFIX = "guide:"

type Hint = { id: string, icon: string, name: string, x: number, z: number, y: number?, r: number?, timed: boolean? }

local function shared(name: string): any
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild(name)) :: any
end

local hint: Hint? = nil
local live = false -- whether it's one of the maps' hints (looked up again), not a sight that stays put
local cliff = false -- the way stops short, at a cliff
local toast: (string) -> () = function() end

local function rootPos(): Vector3?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return r and r.CFrame.Position
end

-- Whether the guide's the line on screen now (nobody's asked for another since).
local function ours(): boolean
	local t = CityGps.target()
	return t ~= nil and type(t.id) == "string" and string.sub(t.id, 1, #PREFIX) == PREFIX
end

-- The quest or clue being guided to (its hint's id), or nil.
function GuideMe.id(): string?
	return if hint and ours() then hint.id else nil
end

-- All of it, or nil: the maps pin a place found with their search while it's being guided to
-- (client/Popups/MapFind), as nothing else marks it.
function GuideMe.spot(): any
	return if hint and ours() then hint else nil
end

-- Where a hint's guide goes. Somewhere underground they've been to already: its way in.
local function goal(h: Hint): { x: number, z: number, r: number?, door: boolean? }
	if h.y then
		local ok, door = pcall(function(): any
			local P = shared("Places")
			local Warp = require(script.Parent.Popups.Warp) :: any
			local at = (h :: any).at or h
			for _, sec in P.SECRETS do
				if Warp.found(sec.id) and P.underground(at.x, h.y, at.z) and P.entered(sec.id, at.x, h.y, at.z) then
					local s = P.secretSpot(sec.id)
					return if s and not s.deep then s else nil
				end
			end
			return nil
		end)
		if ok and door then
			return { x = door.x, z = door.z, door = true }
		end
	end
	return { x = h.x, z = h.z, r = h.r }
end

-- Whether the line belongs where they are: out in the open, not down a secret or up a tower.
local function open(at: Vector3): boolean
	local P = shared("Places")
	if P.underground(at.X, at.Y, at.Z) then
		return false
	end
	return at.Y < shared("WorldRoute").ground(at.X, at.Z) + 40
end

-- Tells the roads' net about the streets of the town they're in (what server/TownView publishes for
-- its traffic, client/AwayLife): its own, and the lane out to the world's roads.
local HttpService = game:GetService("HttpService")
local streets: { life: any, link: any, roads: { string } } = { life = nil, link = nil, roads = {} }
local function town(px: number, pz: number)
	local Route = shared("WorldRoute")
	local ox, oz = Route.plot(px, pz)
	local towns = workspace:FindFirstChild("Towns")
	if not ox or not towns then
		return
	end
	for _, f in towns:GetChildren() do
		local o = f:GetAttribute("Origin")
		local life, link = f:GetAttribute("Life"), f:GetAttribute("Link")
		if typeof(o) == "Vector3" and math.abs(o.X - ox) < 1 and math.abs(o.Z - oz) < 1 and type(life) == "string" then
			if streets.life ~= life or streets.link ~= link then
				local ok, info = pcall(HttpService.JSONDecode, HttpService, life)
				local roads: { string } = if ok and type(info) == "table" and type(info.roads) == "table" then table.clone(info.roads) else {}
				if type(link) == "string" and link ~= "" then
					for _, k in string.split(link, ";") do
						table.insert(roads, k)
					end
				end
				streets = { life = life, link = link, roads = roads }
			end
			Route.town(px, pz, streets.roads)
			return
		end
	end
end

-- Where the line was last laid to, so it's only laid again when that changes (a storm drifts: once
-- it's MOVED off).
GuideMe.MOVED = 120
GuideMe.WARM = 20 -- seconds in that the roads are readied
local laid: { id: string, x: number, z: number }? = nil
local function lay()
	local h = hint
	local at = rootPos()
	if not h or not at then
		return
	end
	local Route = shared("WorldRoute")
	local g = goal(h)
	local to, ferry = Route.stop(at.X, at.Z, g)
	local was = laid
	if was and was.id == h.id and ours() and (was.x - to.x) ^ 2 + (was.z - to.z) ^ 2 < (if h.id == "storm" then GuideMe.MOVED ^ 2 else 1) then
		return
	end
	laid = { id = h.id, x = to.x, z = to.z }
	CityGps.setWay({
		id = `{PREFIX}{h.id}:{math.floor(to.x)},{math.floor(to.z)}`,
		name = if ferry then "Ferry" else h.name,
		icon = if ferry then "⛴️" else h.icon,
		kind = "guide",
		x = to.x,
		y = Route.ground(to.x, to.z),
		z = to.z,
		bare = to.r ~= nil,
		way = function(px: number, pz: number): { { number } }
			town(px, pz)
			local pts, short = Route.find(px, pz, to)
			cliff = short
			return pts
		end,
		near = open,
	})
end

-- (The story's own line, client/Story, comes back after the guide if its step hasn't moved on.)
local before: { way: any, quests: any }? = nil

function GuideMe.stop()
	if ours() then
		local b = before
		CityGps.setWay(if b and b.quests == player:GetAttribute("SideQuests") then b.way else nil)
	end
	before = nil
	hint, laid, cliff = nil, nil, false
end

-- The maps' hint with this id as it stands now, or nil.
local function again(id: string): Hint?
	local Warp = require(script.Parent.Popups.Warp) :: any
	for _, h in Warp.hints() do
		if h.id == id then
			return h
		end
	end
	return nil
end

-- Guides them to a hint (shared/MapHints) or a sight off the maps.
function GuideMe.go(h: Hint)
	GuideMe.stop()
	local t = CityGps.target()
	if t and t.kind == "story" then
		before = { way = t, quests = player:GetAttribute("SideQuests") }
	end
	hint = h
	live = again(h.id) ~= nil
	lay()
	toast(if TownCamera.isWalking() then "🧭 Follow the purple arrow!" else "🧭 Hop in your car and follow the purple arrow!")
end

-- Whether there's anywhere to guide them: not while they're inside the circle, or right there.
function GuideMe.can(h: Hint): boolean
	if h.timed then
		return false
	end
	local at = rootPos()
	if not at then
		return false
	end
	local g = goal(h)
	return math.sqrt((g.x - at.X) ^ 2 + (g.z - at.Z) ^ 2) > (g.r or GuideMe.THERE)
end

local function tick()
	local h = hint
	if not h then
		return
	end
	if not ours() then
		-- (A pin, a fare or the story has the line now.)
		hint, laid, before = nil, nil, nil
		return
	end
	if live then
		local now = again(h.id)
		if not now or now.timed then
			GuideMe.stop()
			return
		end
		hint, h = now, now
	end
	lay()
	local at = rootPos()
	if not at or not TownCamera.isWalking() or not open(at) then
		return
	end
	local g = goal(h)
	local Route = shared("WorldRoute")
	local to, ferry = Route.stop(at.X, at.Z, g)
	local d = math.sqrt((to.x - at.X) ^ 2 + (to.z - at.Z) ^ 2)
	if ferry then
		-- (Across on the ferry, it carries on from the other side.)
		return
	end
	local there = d <= (to.r or GuideMe.THERE)
	if not there and cliff then
		local rest = CityGps.remaining()
		local e = rest[#rest]
		there = e ~= nil and (e[1] - at.X) ^ 2 + (e[2] - at.Z) ^ 2 < GuideMe.THERE ^ 2
	end
	if there then
		GuideMe.stop()
		toast(if to.r then "🔍 You're close! Search round here." elseif g.door then "🔍 This is the way in!" else "📍 Here it is!")
	end
end
GuideMe._tick = tick

function GuideMe.start(say: (string) -> ())
	toast = say
	-- (The roads' net, 2 ms a frame, once the game has settled.)
	task.delay(GuideMe.WARM, function()
		local from = os.clock()
		shared("WorldRoute").warm(function()
			if os.clock() - from > 0.002 then
				task.wait()
				from = os.clock()
			end
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[Cartopia] guide: {err}`)
				GuideMe.stop()
			end
		end
	end)
end

return GuideMe
