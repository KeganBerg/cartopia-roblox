--!strict
-- The trip to Velora in 1955 and back (shared/Route55 is the road, shared/Past the town): where you
-- step out, where your own car's left to cool, the three cars you can borrow and where they stand,
-- the road home, and how the server tells a real run at the line from someone just saying so.
-- client/Past plays it, server/Past checks it. Plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Past = shared("Past")
local Places = shared("PastPlaces")
local Route55 = shared("Route55")

local Trip = {}

local HALF_PI = math.pi / 2

-- Yaws here are a model's (its front along +z, turned about y): a character facing the same way
-- looks along -z, so client/Past turns it half round.

-- In the barn (shared/PastPlaces): your own car nose out, ticking as it cools, and you beside the
-- doors looking down the road at the town's lights.
Trip.COOL = { a = Places.BARN.a, b = Places.BARN.b - 21, y = 0.2, yaw = 0 }
Trip.ARRIVE = { a = Places.BARN.a + 9, b = Places.BARN.b + 7, y = 0.12, yaw = HALF_PI }

-- The cars you can borrow, stood along the verge past the barn, noses to the road.
export type Loan = { id: string, model: string, name: string, color: string?, pi: number, a: number, b: number, yaw: number }
Trip.LOANS = {
	{ id = "past1", model = "svc:hardtop55", name = "TAILFIN", color = "#2a9d9b", pi = 62, a = Places.BARN.a + 38, b = -27, yaw = 0 },
	{ id = "past2", model = "svc:pickup55", name = "FARMHAND", color = "#a8332a", pi = 56, a = Places.BARN.a + 50, b = -27, yaw = 0 },
	{ id = "past3", model = "svc:wagon55", name = "WOODY WAGON", color = "#e3c65b", pi = 58, a = Places.BARN.a + 62, b = -27, yaw = 0 },
} :: { Loan }
-- The Tomorrow herself, once she's found (server/PastCase lends her).
Trip.TOMORROW = { id = "past55", model = "tomorrow", name = "THE TOMORROW", color = "#2fb5ae", pi = 143 }
Trip.LOAN_REACH = 16 -- how close to one you have to be

function Trip.loan(id: any): Loan?
	for _, l in Trip.LOANS do
		if l.id == id then
			return l
		end
	end
	return nil
end

-- Whether a rental's one of 1955's.
function Trip.lent(id: any): boolean
	return id == Trip.TOMORROW.id or Trip.loan(id) ~= nil
end

-- Where a borrowed car's set down: on the road before its spot, facing the town.
function Trip.start(l: Loan): (number, number, number)
	return l.a + 6, 6, HALF_PI
end

-- The road home: the east end of Main Street's road, under BACK TO TODAY.
Trip.GATE = { a = Past.EAST - 48, b = 0 }
function Trip.atGate(a: number, b: number): boolean
	return a > Trip.GATE.a and a < Past.EAST + 20 and math.abs(b) < 24
end

-- Where you're set down in today's Velora: on Route 55 just inside the broken fence, facing out.
Trip.HOME = Route55.HOUSE_WALL + 70

-- ---- Whether they really did it -------------------------------------------------------------------

-- Samples of someone on Route 55, a few a second: when (seconds), how far along (studs).
export type Sample = { t: number, s: number }
Trip.KEEP = 4 -- seconds of them kept
local SPAN = 0.6 -- measured over this long, so one jump of a lagging position doesn't count
local ALLOW = 0.9 -- the share of the speed asked for that the server has to have seen
local LONGEST = 260 -- studs a second nothing in the game goes past

-- Adds one, dropping those too old.
function Trip.sample(list: { Sample }, t: number, s: number)
	table.insert(list, { t = t, s = s })
	while list[1] and t - list[1].t > Trip.KEEP do
		table.remove(list, 1)
	end
end

-- The fastest those samples show, over SPAN (studs a second), and how far along they got.
local function fastest(list: { Sample }): (number, number)
	local best, far = 0, 0
	local j = 1
	for i, p in list do
		far = math.max(far, p.s)
		while j < i and p.t - list[j + 1].t >= SPAN do
			j += 1
		end
		local q = list[j]
		if p.t - q.t >= SPAN * 0.9 then
			local v = (p.s - q.s) / (p.t - q.t)
			if v < LONGEST then
				best = math.max(best, v)
			end
		end
	end
	return best, far
end

-- Whether those samples show a run at the line fast enough to open the wall.
function Trip.fast(list: { Sample }): boolean
	local best, far = fastest(list)
	return best >= Route55.NEED / Route55.MPH * ALLOW and far > Route55.LINE - 60
end
-- ... and whether a run down Main Street (how far east they were) was fast enough to get home on.
function Trip.homeward(list: { Sample }): boolean
	return (fastest(list)) >= Route55.NEED / Route55.MPH * ALLOW
end

-- What someone's told who comes to the road home too slowly in the Tomorrow.
function Trip.slow(mph: number): string
	return `{mph} MPH. She only takes you home at {Route55.NEED}. Turn round and take the whole of Main Street`
end

-- What the board by the wall tells someone who came up short.
function Trip.short(mph: number): string
	local left = Route55.NEED - mph
	if left <= 5 then
		return `{mph} MPH. So close! The wall opens at {Route55.NEED}`
	elseif left <= 30 then
		return `{mph} MPH. Turn round, take a longer run and hold the boost. The wall opens at {Route55.NEED}`
	end
	return `{mph} MPH. The wall only opens at {Route55.NEED}. Hold the boost all the way down the straight`
end

return Trip
