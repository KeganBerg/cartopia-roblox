--!strict
-- Looks up the image inside each uploaded decal (see Shared.Pictures). The loads go through
-- Shared.Models.Insert, which paces them and tries each again; ids asked for with `first` go ahead
-- of the 3D shapes (the loading screen's pictures, the town's ground).
--
-- No picture may stay blank for the server's life (a Daily Spin paint slice did, 2026-12-17): a
-- lookup that fails is tried again later, and a client showing a picture that isn't in yet asks for
-- it (Pictures.hurry), which moves it up beside the 3D shapes, or tries a failed one again at once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Insert = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Insert")) :: any
local SkyPick = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkyPick")) :: any

local PictureIds = require(ReplicatedStorage.Shared:WaitForChild("PictureIds")) :: { [number]: number }

local Pictures = {}

local TRIES = 8
-- After a lookup's tries all fail, it starts again this many seconds later, a few times over.
local AGAIN_AFTER = { 30, 90, 240, 600 }

-- Each id's lookup: "waiting" (offered, not asked for yet), "pending" (queued or loading), "done", or "failed" (between rounds).
local state: { [number]: string } = {}
-- Ids already moved to the front once while pending (a second "first" lookup runs beside it).
local hurried: { [number]: boolean } = {}
local rounds: { [number]: number } = {}
-- How many asks a player may send a minute (more are ignored).
local ASKS_PER_MINUTE = 60
local asks: { [Player]: { t: number, n: number } } = {}

-- Looks up id once (up to TRIES loads). True when the image was found (or the id holds none).
local function lookUp(id: number, priority: string): boolean
	local model, tries = nil, 0
	-- Roblox turns away part of a burst of loads at server start: ask again, more slowly each time.
	while not model and tries < TRIES and state[id] ~= "done" do
		tries += 1
		model = Insert.load(id, priority)
		if not model and tries < TRIES then
			task.wait(SkyPick.retryAfter(tries))
		end
	end
	if state[id] == "done" then
		-- The other lookup (Pictures.hurry's) found it first.
		if model then
			model:Destroy()
		end
		return true
	end
	if not model then
		return false
	end
	local decal = model:FindFirstChildWhichIsA("Decal", true)
	local texture = decal and decal.Texture
	model:Destroy()
	state[id] = "done"
	if texture and texture ~= "" then
		workspace:SetAttribute(`Splash{id}`, texture)
	end
	return true
end

local function run(id: number, priority: string)
	if lookUp(id, priority) or state[id] == "done" then
		return
	end
	-- Not a decal (already an image's own id) or not loadable now: try again later, rather than
	-- leave it blank for good.
	state[id] = "failed"
	local round = (rounds[id] or 0) + 1
	rounds[id] = round
	warn(`[Cartopia] Couldn't look up picture {id} (round {round})`)
	local wait = AGAIN_AFTER[round]
	if wait then
		task.delay(wait, function()
			if state[id] == "failed" then
				state[id] = "pending"
				run(id, "normal")
			end
		end)
	end
end

-- An image the game already knows (Shared.PictureIds): shared at once, with nothing to load. (A new
-- server has some 400 to look up behind its 3D shapes, and the Race menu's cards were blank until
-- theirs came in: Kegan's phone, 2026-12-28.)
local function known(id: number): boolean
	local image = PictureIds[id]
	if not image then
		return false
	end
	state[id] = "done"
	workspace:SetAttribute(`Splash{id}`, `rbxassetid://{image}`)
	return true
end

function Pictures.resolve(id: number?, first: boolean?)
	if not id or id == 0 or state[id] ~= nil or known(id) then
		return
	end
	state[id] = "pending"
	task.spawn(run, id, if first then "first" else "normal")
end

-- Pictures looked up only once a client shows one (Pictures.hurry), so many big, seldom seen ones
-- (the trophies) don't load at every server's start.
function Pictures.offer(id: number?)
	if id and id ~= 0 and state[id] == nil and not PictureIds[id] then
		state[id] = "waiting"
	end
end

-- A client is showing picture `id` and it isn't in yet: move it up the queue, or try
-- a failed one again now. Only ids the server already looks up (the game's own pictures).
function Pictures.hurry(id: number)
	local s = state[id]
	if s == "pending" and not hurried[id] then
		hurried[id] = true
		task.spawn(lookUp, id, "asked")
	elseif s == "failed" or s == "waiting" then
		state[id] = "pending"
		task.spawn(run, id, "asked")
	end
end

-- The "Picture" remote: clients ask for pictures they're showing (Shared.Pictures.set).
function Pictures.start(remote: RemoteEvent)
	remote.OnServerEvent:Connect(function(player: Player, id: any)
		if type(id) ~= "number" or id ~= id or id <= 0 or id % 1 ~= 0 or state[id] == nil then
			return
		end
		local now = os.clock()
		local a = asks[player]
		if not a or now - a.t > 60 then
			a = { t = now, n = 0 }
			asks[player] = a
		end
		a.n += 1
		if a.n > ASKS_PER_MINUTE then
			return
		end
		Pictures.hurry(id)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		asks[player] = nil
	end)
end

return Pictures
