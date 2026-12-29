--!nocheck
-- What real players earn an hour at each level (server/PayStats). Run in Studio's command bar on
-- the PUBLISHED place with Game Settings > Security > Enable Studio Access to API Services on (only
-- while no publish is pending: an open place blocks publishing). _G.PAY_DAYS days back (7), added
-- together. Prints one line per level: hours played, busy hours, coins per busy hour (all, then
-- town jobs, races, everything else) and coins spent per coin earned.
local DataStoreService = game:GetService("DataStoreService")
local PaySample = require(game:GetService("ReplicatedStorage").Shared.PaySample)
local store = DataStoreService:GetDataStore("PayStats_v1")
local days = tonumber(_G.PAY_DAYS) or 7
local all = {}
for d = 0, days - 1 do
	local ok, t = pcall(store.GetAsync, store, PaySample.day(os.time() - d * 86400))
	if ok then
		all = PaySample.merge(all, if type(t) == "table" then t else {})
	end
end
local keys = {}
for k in all do
	table.insert(keys, k)
end
table.sort(keys, function(a, b)
	return tonumber(string.sub(a, 2)) < tonumber(string.sub(b, 2))
end)
local function k(v)
	return if v then string.format("%.1fk", v / 1000) else "-"
end
for _, key in keys do
	local r = all[key]
	local earned = (r.jobs or 0) + (r.races or 0) + (r.other or 0)
	print(string.format("PAYSTATS %s played %.1fh busy %.1fh | an hour %s (jobs %s, races %s, other %s) | spent %.0f%% | jobs done %d",
		key, (r.seconds or 0) / 3600, (r.busy or 0) / 3600, k(PaySample.hourly(r)), k(PaySample.hourly(r, "jobs")),
		k(PaySample.hourly(r, "races")), k(PaySample.hourly(r, "other")), if earned > 0 then (r.spent or 0) / earned * 100 else 0, r.done or 0))
end
print("PAYSTATS done")
