--!strict
-- The phone speed check's plan and its rules (Kegan, 2026-12-29): where the tour stops, and what one
-- of its readings may hold. The tour itself is SpeedTour, on the admin's own screen; the readings go
-- through the admin remote to SpeedReports. Plain Luau, so tests/speedcheck can run it.

local SpeedCheck = {}

-- Asks for the check again on the admins' phones: change it when there's something new to time
-- (the start card comes up once a round; the Admin menu's tile runs it any time).
SpeedCheck.ROUND = "2027-01-02 my town"

export type Stop = {
	id: string,
	name: string,
	icon: string,
	-- "town": the view from above; "street": down on one of its roads, looking all the way round; "foot": the Hub on foot; "car": parked, looking all the way round;
	-- "drive": driving straight on.
	how: string,
	-- The server's place for it (server/Admin "place"); none for the town, its streets and the Hub.
	place: string?,
}

SpeedCheck.STOPS = {
	{ id = "town", name = "Your town", icon = "🏡", how = "town" },
	{ id = "street", name = "Your town's streets", icon = "🏘️", how = "street" },
	{ id = "hub", name = "The Hub", icon = "⛲", how = "foot" },
	{ id = "farms", name = "The farms", icon = "🚜", how = "car", place = "stormcenter" },
	{ id = "highway", name = "Highway to Velora", icon = "🛣️", how = "drive", place = "speed:highway" },
	{ id = "financial", name = "Velora's towers", icon = "🏙️", how = "car", place = "financial" },
	{ id = "chinatown", name = "Chinatown", icon = "🏮", how = "car", place = "chinatown" },
	{ id = "highvale", name = "Downtown Highvale", icon = "🏬", how = "car", place = "highvale" },
	{ id = "snowcrest", name = "Snowcrest Peaks", icon = "⛷️", how = "car", place = "snowcrest" },
	{ id = "sundown", name = "Sundown Badlands", icon = "🌵", how = "car", place = "sundown" },
	{ id = "mangokey", name = "Mango Key", icon = "🏝️", how = "car", place = "mangokey" },
	-- (Where it began, once more: slower than the first time means the phone got hot or something piled up.)
	{ id = "townagain", name = "Your town again", icon = "🏡", how = "town" },
} :: { Stop }

-- The highway's drive: how far back along it that starts, from where the city begins (the highway is
-- 646 studs long), for how many seconds and how fast (studs a second).
SpeedCheck.RUN_UP = 625
SpeedCheck.DRIVE = 6
SpeedCheck.DRIVE_SPEED = 95

-- Spots only the tour uses, as Places.spot gives them; nil for anything else.
function SpeedCheck.spot(id: string, Metro: any): { [string]: number }?
	if id ~= "speed:highway" then
		return nil
	end
	local v = Metro.V0 - SpeedCheck.RUN_UP
	local x, z = Metro.toWorld(-8, v)
	local x2, z2 = Metro.toWorld(-8, v + 10)
	return { x = x, y = Metro.highwayY(v), z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
end

-- ---- What a reading may hold ---------------------------------------------------------------------
SpeedCheck.MAX_KEYS = 399
SpeedCheck.MAX_ROWS = 40 -- a run

-- A copy with only plain numbers, true/false and short plain words in it, or nil when it's no reading.
function SpeedCheck.clean(row: any): { [string]: any }?
	if type(row) ~= "table" then
		return nil
	end
	local left = SpeedCheck.MAX_KEYS
	local function copy(v: any, depth: number): any
		local t = type(v)
		if t == "number" then
			return if v == v and math.abs(v) < 1e12 then v else 0
		elseif t == "boolean" then
			return v
		elseif t == "string" then
			return string.sub(string.gsub(v, "[^%w %-_%.:']", ""), 1, 40)
		elseif t == "table" and depth < 5 then
			local out = {}
			for k, x in v do
				left -= 1
				if left < 0 then
					break
				end
				if type(k) == "number" or (type(k) == "string" and #k <= 24 and string.match(k, "^[%w_]+$")) then
					out[k] = copy(x, depth + 1)
				end
			end
			return out
		end
		return nil
	end
	if type(row.stop) ~= "string" then
		return nil
	end
	local out = copy(row, 0)
	out.stop = copy(row.stop, 1) -- (whatever a reading too big left out)
	return out
end

-- ---- Frame times into numbers --------------------------------------------------------------------
-- times: seconds each frame took. fps: frames a second over all of it; mid and slow: the middle and
-- the 95th-percentile frame, worst the longest, in milliseconds; long: frames over 50 ms.
function SpeedCheck.sum(times: { number }): { [string]: number }
	local n = #times
	if n == 0 then
		return { fps = 0, mid = 0, slow = 0, worst = 0, long = 0, n = 0 }
	end
	local sorted, total, long = table.clone(times), 0, 0
	table.sort(sorted)
	for _, t in times do
		total += t
		if t > 0.05 then
			long += 1
		end
	end
	local function ms(i: number): number
		return math.floor(sorted[math.clamp(i, 1, n)] * 10000 + 0.5) / 10
	end
	return {
		fps = math.floor(n / total * 10 + 0.5) / 10,
		mid = ms(math.ceil(n / 2)),
		slow = ms(math.ceil(n * 0.95)),
		worst = ms(n),
		long = long,
		n = n,
	}
end

return SpeedCheck
