--!strict
-- Which of a player's other cars are parked along the kerb on their loading screen (first/LoadingScreen),
-- as one string the server puts on the player: "model=#paint" each, commas between.

local KerbCars = {}

-- How many there's room for: three rows, both sides of the road.
KerbCars.MOST = 6

-- The dearest first, one of each model, never the one in the middle of the road (`hero`), and only
-- those that have a picture there.
function KerbCars.pick(cars: { any }, hero: string, price: (string) -> number, pictured: (string) -> boolean): string
	local seen: { [string]: boolean } = { [hero] = true }
	local list: { { model: string, paint: string, price: number } } = {}
	for _, c in cars do
		local id = c.model
		if type(id) == "string" and not seen[id] and pictured(id) then
			seen[id] = true
			table.insert(list, { model = id, paint = if type(c.color) == "string" then c.color else "", price = price(id) })
		end
	end
	table.sort(list, function(a, b)
		return if a.price ~= b.price then a.price > b.price else a.model < b.model
	end)
	local out = {}
	for i = 1, math.min(#list, KerbCars.MOST) do
		table.insert(out, `{list[i].model}={list[i].paint}`)
	end
	return table.concat(out, ",")
end

return KerbCars
