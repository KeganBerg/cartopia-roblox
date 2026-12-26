--!nocheck
-- Real players' join times by device (server/JoinStats). Run in Studio's command bar on the
-- PUBLISHED place with Game Settings > Security > Enable Studio Access to API Services on (only
-- while no publish is pending: an open place blocks publishing). _G.JOIN_DAYS days back (7).
-- Prints one line per device per day: joins, average seconds per step, and the whole wait's spread.
local DataStoreService = game:GetService("DataStoreService")
local JoinSample = require(game:GetService("ReplicatedStorage").Shared.JoinSample)
local store = DataStoreService:GetDataStore("JoinStats_v1")
local days = tonumber(_G.JOIN_DAYS) or 7
for d = 0, days - 1 do
	for device in JoinSample.DEVICES do
		local key = JoinSample.key(device, os.time() - d * 86400)
		local ok, t = pcall(store.GetAsync, store, key)
		if ok and type(t) == "table" and (t.n or 0) > 0 then
			local parts = {}
			for _, k in JoinSample.STEPS do
				table.insert(parts, string.format("%s %.1f", k, (t.sum[k] or 0) / t.n))
			end
			local bars = {}
			for i, c in t.hist do
				if c > 0 then
					table.insert(bars, string.format("%s:%d", if i == JoinSample.BINS then "60+" else tostring((i - 1) * JoinSample.BIN), c))
				end
			end
			print(string.format("JOINSTATS %s n=%d avg %s | total spread %s", key, t.n, table.concat(parts, " "), table.concat(bars, " ")))
		end
	end
end
print("JOINSTATS done")
