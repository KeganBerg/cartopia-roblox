--!nocheck
-- The five landmark businesses for levels 35 to 50 (tools/townbuildings, Roblox only). Their rows
-- are added to the web game just before it's converted (publish.yml), so a checkout whose Game
-- files are older than that has none of them yet: then only the hand-written lists are tested.
return function(test)
	local data = require("../src/shared/Game/data")
	local Social = require("../src/server/Social")

	-- Kegan's approved numbers (2026-12-28): level, price, coins for a one-hour job.
	local WANT = {
		grandhotel = { 35, 320000, 11600 },
		aquarium = { 39, 420000, 12300 },
		planetarium = { 43, 540000, 13000 },
		symphony = { 47, 680000, 13800 },
		spacecenter = { 50, 850000, 15000 },
	}
	local rows = {}
	for _, d in data.BUILDINGS do
		if WANT[d.id] then
			rows[d.id] = d
		end
	end

	test("town buildings: the five landmarks cost and pay what Kegan approved", function()
		if next(rows) == nil then
			return
		end
		for id, w in WANT do
			local d = rows[id]
			assert(d, `{id} is missing`)
			assert(d.unlockLevel == w[1] and d.price == w[2] and d.payout == w[3] and d.jobSeconds == 3600, `{id}'s numbers`)
			assert((d.unique == true) == (id == "spacecenter"), `{id}: only the Space Center is one per town`)
		end
	end)

	test("town buildings: every landmark has its own way to help", function()
		for id in WANT do
			assert(Social.helpAct(id).did ~= "tidied up", `{id} has no way to help`)
		end
	end)
end
