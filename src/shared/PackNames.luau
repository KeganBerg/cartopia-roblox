--!strict
-- Roblox-only names for packs whose web name doesn't say what you get (Kegan, 2026-12-11: "Rename all
-- 5"). Game.bucksPacks is generated from the web game, so the new names live here and PackNames.apply
-- puts them on the packs table when a script requires it. tools/products/sync.mjs reads this file
-- too (one `["id"] = { "New name", "Old name" },` per line), renames the Roblox product or pass that
-- still has the old name, and Purchases matches a product by either name, so buys keep working while
-- Roblox and the game catch up with each other.
local PackNames = {}

PackNames.RENAMES = {
	["tanker"] = { "Tanker of Gems", "Golden Tanker" },
	["car-firebolt"] = { "Firebolt Pack", "Hot Rod Pack" },
	["car-kaze"] = { "Kaze Pack", "Time Attack Pack" },
	["car-sturm"] = { "Sturm Pack", "Rally Legend Pack" },
	["car-vanta"] = { "Vanta Pack", "Hypercar Pack" },
} :: { [string]: { string } }

-- Gives every renamed pack in the bucksPacks module its new name (safe to call more than once).
function PackNames.apply(packs: any): any
	for _, key in { "ALL_PACKS", "RETIRED_PACKS", "BUCKS_PACKS", "CAR_PACKS" } do
		local list = packs[key]
		if type(list) == "table" then
			for _, p in list do
				local r = type(p) == "table" and PackNames.RENAMES[p.id]
				if r then
					p.name = r[1]
				end
			end
		end
	end
	return packs
end

-- The name a pack's Roblox product may still have from before its rename, or nil.
function PackNames.old(id: string): string?
	local r = PackNames.RENAMES[id]
	return r and r[2]
end

return PackNames
