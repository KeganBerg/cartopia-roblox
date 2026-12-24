--!strict
-- The story's own paints (shared/Story.PAINTS: Cruz Orange, Chapter 1's prize) at the paint shop.
-- The web game's paintCar only knows its own chart (game/data PAINTS), so a paint job in a story
-- colour comes here instead: open once its chapter's done (the player's Side Quests progress, which
-- the server keeps), and priced like any other repaint (the web's paintPrice: the colour's base
-- cost, the finish's, a free first colour), so nothing about the paint shop's prices changes.
--
--   StoryPaint.ours(job)                         whether the job's colour is a story paint
--   StoryPaint.check(s, uid, job, progress)      nil (fine) or why not: "car", "locked", "finish",
--                                                "stripe", "same", "coins", "bucks"; and the price
--   StoryPaint.paint(towns, userId, uid, job, progress)  ok, why

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/{name}`)
end
local Story = shared("Story")

local StoryPaint = {}

local function paintOf(color: any): any
	if type(color) ~= "string" then
		return nil
	end
	for _, p in Story.PAINTS do
		if string.lower(p.color) == string.lower(color) then
			return p
		end
	end
	return nil
end

function StoryPaint.ours(job: any): boolean
	return type(job) == "table" and paintOf(job.color) ~= nil
end

-- data: the web game's data (FINISHES, STRIPES); price(s, car, job): the web's paintPrice.
function StoryPaint.check(s: any, uid: any, job: any, progress: { [string]: number }, data: any, price: (any, any, any) -> any, rank: number?): (string?, any)
	local p = paintOf(job and job.color)
	if not p then
		return "locked", nil
	end
	local car = nil
	for _, c in s.cars or {} do
		if c.uid == uid then
			car = c
		end
	end
	if not car then
		return "car", nil
	end
	if not Story.paintOpen(p, progress, rank) and string.lower(car.color or "") ~= string.lower(p.color) then
		return "locked", nil
	end
	local fin = nil
	for _, f in data.FINISHES do
		if f.id == job.finish then
			fin = f
		end
	end
	if not fin then
		return "finish", nil
	end
	-- (A finish the car hasn't earned yet: the paint shop locks it the same as any colour.)
	if (fin.unlockLevel or 0) > (s.level or 1) and fin.id ~= (car.finish or "gloss") then
		return "finish", nil
	end
	if fin.mastery and fin.id ~= (car.finish or "gloss") then
		return "finish", nil
	end
	local stripeOk = job.stripe == false or job.stripe == nil
	for _, st in data.STRIPES do
		if st == job.stripe then
			stripeOk = true
		end
	end
	if not stripeOk then
		return "stripe", nil
	end
	local cost = price(s, car, { color = p.color, finish = job.finish, stripe = job.stripe })
	local recolour = string.lower(car.color or "") ~= string.lower(p.color) or job.finish ~= (car.finish or "gloss")
	if not recolour and (job.stripe or false) == (car.stripe or false) then
		return "same", nil
	end
	if (s.coins or 0) < cost.coins then
		return "coins", cost
	end
	if (s.bucks or 0) < cost.bucks then
		return "bucks", cost
	end
	return nil, cost
end

function StoryPaint.paint(towns: any, userId: number, uid: any, job: any, progress: { [string]: number }, rank: number?): (boolean, string?)
	local Game = env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Game")
	local data = require(Game:WaitForChild("data")) :: any
	local store = require(Game:WaitForChild("store")) :: any
	return towns:_with(userId, function(s: any): (boolean, string?)
		local why, cost = StoryPaint.check(s, uid, job, progress, data, store.paintPrice, rank)
		if why == "coins" then
			s.showNeed("coins", cost.coins - s.coins, "a paint job")
		elseif why == "bucks" then
			s.showNeed("bucks", cost.bucks - s.bucks, `{paintOf(job.color).name} paint`)
		end
		if why then
			return false, why
		end
		local p = paintOf(job.color)
		local cars = {}
		for _, c in s.cars do
			if c.uid == uid then
				local n = table.clone(c)
				n.color = p.color
				n.finish = if job.finish == "gloss" then nil else job.finish
				n.stripe = job.stripe
				table.insert(cars, n)
			else
				table.insert(cars, c)
			end
		end
		local change: { [string]: any } = { cars = cars, coins = s.coins - cost.coins, bucks = s.bucks - cost.bucks, updatedAt = DateTime.now().UnixTimestampMillis }
		if cost.free then
			change.freePaint = false
		end
		store.useGame.setState(change)
		return true, nil
	end)
end

return StoryPaint
