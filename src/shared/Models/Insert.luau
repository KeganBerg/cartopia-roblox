--!strict
-- Every InsertService:LoadAsset the server makes goes through here (server only): a few at a time
-- and each tried again when it fails, since Roblox turns away a burst of loads, and a pack turned
-- away for good left boxes in the town. Urgent loads (the loading screen's pictures) go ahead of
-- the towns' 3D shapes, which players are waiting for, then come the several hundred textures and
-- pictures (they went ahead of the shapes, and with slow files no shape came in at all, Studio
-- 2026-12-26), and the far land waits behind everything. Pictures players' screens ask for as they
-- join ("asked") take one place in four beside the shapes, and go right after them: all ahead,
-- some 50 at once, they stopped the shapes for 8 of a new server's first 18 s (Studio 2026-12-27,
-- 2.5 s a file).

local Insert = {}

export type Priority = "first" | "shapes" | "asked" | "normal" | "last"

local AT_ONCE = 16 -- loads in flight together
local TRIES = 4
local SLOW = 4 -- seconds before a load that hasn't answered gives its place to the next one
local LIMIT = 10 -- seconds before it's asked for again

local ORDER = { "first", "shapes", "asked", "normal", "last" }
local ASKED_EVERY = 4 -- one load in this many is an asked-for picture while shapes are waiting
type Job = { id: number, run: () -> () }
local queues: { [string]: { Job } } = { first = {}, shapes = {}, asked = {}, normal = {}, last = {} }
local running = 0
local sinceAsked = 0

local function nextJob(): (() -> ())?
	sinceAsked += 1
	if sinceAsked >= ASKED_EVERY and #queues.asked > 0 then
		sinceAsked = 0
		return (table.remove(queues.asked, 1) :: Job).run
	end
	for _, p in ORDER do
		local q = queues[p]
		if #q > 0 then
			local job = table.remove(q, 1) :: Job
			return job.run
		end
	end
	return nil
end

local function pump()
	while running < AT_ONCE do
		local job = nextJob()
		if not job then
			return
		end
		running += 1
		task.spawn(function()
			job()
			running -= 1
			pump()
		end)
	end
end

-- Once players' towns can be drawn, what's left of the shapes is for places they can't see yet: from
-- then on the pictures their screens ask for go ahead of them.
function Insert.picturesFirst()
	ORDER = { "first", "asked", "shapes", "normal", "last" }
end

-- Moves the loads of these assets that are still waiting in line to the front of it, keeping their
-- order. Ones already asked for, or not asked for at all, are left alone.
function Insert.hurry(ids: { [number]: boolean })
	for _, p in ORDER do
		if p == "first" then
			continue
		end
		local rest: { Job } = {}
		for _, job in queues[p] do
			table.insert(if ids[job.id] then queues.first else rest, job)
		end
		queues[p] = rest
	end
end

-- Loads asset id (yielding), trying a few times. Returns the model, or nil and the last error.
-- A load that doesn't answer keeps its place only for SLOW seconds: sixteen slow files at once held
-- up every other one for as long as they took (Studio 2026-12-26: not one shape in after 44 s).
-- Its answer still counts whenever it comes, and after LIMIT it's asked for again, behind the rest.
function Insert.load(id: number, priority: Priority?): (Model?, string?)
	local InsertService = game:GetService("InsertService")
	local thread = coroutine.running()
	local result: Model?, err: string? = nil, nil
	local done, waiting = false, false
	local line = priority or "normal"

	local function finish()
		if done then
			return
		end
		done = true
		if waiting then
			task.spawn(thread)
		end
	end

	local ask: (attempt: number) -> ()
	-- The next try, after a wait, in line again; or that's all of them.
	local function again(attempt: number, wait: number)
		if done then
			return
		elseif attempt >= TRIES then
			finish()
			return
		end
		task.delay(wait, function()
			if not done then
				table.insert(queues[line], {
					id = id,
					run = function()
						ask(attempt + 1)
					end,
				})
				pump()
			end
		end)
	end
	-- One try, holding a place in line until it answers or SLOW seconds have gone.
	function ask(attempt: number)
		if done then
			return
		end
		local answered = false
		task.spawn(function()
			local ok, model = pcall(InsertService.LoadAsset, InsertService, id)
			local late = answered
			answered = true
			if ok and model then
				if done then
					model:Destroy()
				else
					result = model
					finish()
				end
				return
			end
			err = tostring(model)
			if not late then
				again(attempt, attempt)
			end
		end)
		local since = os.clock()
		while not answered and os.clock() - since < SLOW do
			task.wait()
		end
		if not answered then
			task.delay(LIMIT - SLOW, function()
				if not answered then
					answered = true -- (its error, if it ever comes, isn't tried again for)
					err = `no answer in {LIMIT} s`
					again(attempt, 0)
				end
			end)
		end
	end

	table.insert(queues[line], {
		id = id,
		run = function()
			ask(1)
		end,
	})
	pump()
	if not done then
		waiting = true
		coroutine.yield()
	end
	return result, err
end

return Insert
