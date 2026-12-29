-- Works out the Coast to Coast's way across the map (shared/CoastRace) along the roads there are, and
-- prints src/shared/CoastRoute.luau. Run it again after a road on the way moves (tests/coastrace.luau
-- says so when it has):
--   luau tools/coast/route.luau > /tmp/r && mv /tmp/r src/shared/CoastRoute.luau
local Way = require("./way")
local pts = Way.simple(Way.points())
local out = {}
local function n(v: number): string
	return (string.format("%.1f", v):gsub("%.0$", ""))
end
local line = {}
for i, p in pts do
	table.insert(line, `{n(p[1])},{n(p[2])},{n(p[3])}`)
	if #line == 12 or i == #pts then
		table.insert(out, table.concat(line, " "))
		line = {}
	end
end
print("--!strict")
print("-- The Coast to Coast's way across the map (shared/CoastRace): x,y,z in the right-hand lane, start to")
print("-- finish. Made by tools/coast/route.luau from the roads themselves (shared/WorldRoute): don't edit it.")
print("return [[")
for _, l in out do
	print(l)
end
print("]]")
