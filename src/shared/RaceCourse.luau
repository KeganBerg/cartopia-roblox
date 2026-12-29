--!strict
-- Which streets a race runs down (Kegan, 2026-12-28: "traffic stop at traffic lights throughout the
-- race course so it's always clear of NPC traffic"): the stretches of road along its line, and the
-- crossings on it with the way the racer comes into each. While a race is on, client/WorldLife keeps
-- its traffic off those stretches, and the lights at those crossings (shared/CityStreets.show) stay
-- green for the racer and red for the streets across.
--
-- A road network here is client/WorldLife's Net: straight roads on a grid in its own frame, the ones
-- along x on z = zs[j], the ones along z on x = xs[i]. Plain arithmetic, so the tests can use it.

local RaceCourse = {}

RaceCourse.STEP = 8 -- studs between looks along the line
RaceCourse.SLACK = 4 -- studs past a road's own half width that still count as on it
RaceCourse.SHORT = 60 -- a stretch shorter than this is only a corner being cut, not a road raced down
RaceCourse.REACH = 320 -- a stretch runs on to the crossing it's short of, if that's within this
RaceCourse.PAST = 200 -- else this far past its ends (a highway)

export type Net = { name: string, width: number, xs: { number }, zs: { number } }
-- roads: "x<line>" / "z<line>" -> { { from, to } } along it. crossings: "<x>,<z>" -> the axes the
-- racer comes into it along.
export type Course = { roads: { [string]: { { number } } }, crossings: { [string]: { x: boolean, z: boolean } } }

local function nearest(list: { number }, v: number): (number, number)
	local best, d = list[1], math.huge
	for _, l in list do
		if math.abs(l - v) < d then
			best, d = l, math.abs(l - v)
		end
	end
	return best, d
end

-- The course along `line` ({ { x, z, off } }, in the net's own frame), or nil if it's not on its
-- roads. off = true: that point's nowhere near them after all (on a bridge over, say).
function RaceCourse.build(net: Net, line: { { number } }): Course?
	local found: { [string]: { { number } } } = {}
	local entered: { [string]: { x: boolean, z: boolean } } = {}
	local reach = net.width / 2 + RaceCourse.SLACK
	local open: { key: string, from: number, to: number }? = nil
	local function close()
		local o = open
		open = nil
		if o and math.abs(o.to - o.from) >= RaceCourse.SHORT then
			local list = found[o.key] or {}
			found[o.key] = list
			table.insert(list, { math.min(o.from, o.to), math.max(o.from, o.to), if o.to >= o.from then 1 else -1 })
		end
	end
	for k = 2, #line do
		local a, b = line[k - 1], line[k]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		if (a :: any)[3] or (b :: any)[3] then
			close()
			continue
		elseif len < 1e-6 then
			continue
		end
		local along = if math.abs(dx) >= math.abs(dz) then "x" else "z"
		local n = math.max(1, math.ceil(len / RaceCourse.STEP))
		for i = 0, n do
			local x, z = a[1] + dx * i / n, a[2] + dz * i / n
			local s, across = if along == "x" then x else z, if along == "x" then z else x
			local road, off = nearest(if along == "x" then net.zs else net.xs, across)
			if off > reach then
				close()
				continue
			end
			local key = `{along}{road}`
			if open and (open :: any).key ~= key then
				close()
			end
			if open then
				(open :: any).to = s
			else
				open = { key = key, from = s, to = s }
			end
		end
	end
	close()
	if next(found) == nil then
		return nil
	end
	local roads: { [string]: { { number } } } = {}
	for key, list in found do
		local along = string.sub(key, 1, 1)
		local road = tonumber(string.sub(key, 2)) :: number
		local crosses = if along == "x" then net.xs else net.zs
		for _, r in list do
			-- (On to the crossings at its ends, so nobody's left in a stretch the race starts in.)
			local lo, hi = r[1], r[2]
			local before, after = -math.huge, math.huge
			for _, l in crosses do
				if l <= lo + net.width / 2 then
					before = math.max(before, l)
				end
				if l >= hi - net.width / 2 then
					after = math.min(after, l)
				end
			end
			lo = if lo - before <= RaceCourse.REACH then before else lo - RaceCourse.PAST
			hi = if after - hi <= RaceCourse.REACH then after else hi + RaceCourse.PAST
			for _, l in crosses do
				if l > lo - 1 and l < hi + 1 then
					local at = if along == "x" then `{l},{road}` else `{road},{l}`
					local e = entered[at] or { x = false, z = false }
					entered[at] = e
					-- (Come into along this road, unless it's the crossing the racer pulls away from.)
					local start = if r[3] > 0 then math.abs(l - lo) < 1 else math.abs(l - hi) < 1
					if not start then
						(e :: any)[along] = true
					end
				end
			end
			local out = roads[key] or {}
			roads[key] = out
			table.insert(out, { lo, hi })
		end
	end
	return { roads = roads, crossings = entered }
end

-- Whether s along the road along `along` on `road` is on the course (within `margin` of it).
function RaceCourse.on(course: Course, along: string, road: number, s: number, margin: number?): boolean
	local list = course.roads[`{along}{road}`]
	if not list then
		return false
	end
	local m = margin or 0
	for _, r in list do
		if s > r[1] - m and s < r[2] + m then
			return true
		end
	end
	return false
end

return RaceCourse
