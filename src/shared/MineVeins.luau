--!strict
-- Canary Deep's twelve gem veins as a set of finds (shared/Finds), for their prize: dig all twelve for
-- 75,000 coins, 750 gems and the Geode paint (Kegan's approved numbers). server/Mine counts and pays
-- them; there's no counter or tracker of their own: the mine's map shows each gallery's three.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Mine = shared("Mine")
local Track = shared("MineTrack")

local Veins: any = {}
Veins.PRIZE = { coins = Mine.ALL_VEINS.coins, gems = Mine.ALL_VEINS.gems, skin = "geode", skinName = "Geode" }
Veins.KEY = "mine.vein_"
Veins.PRIZE_KEY = Mine.ALL_KEY
Veins.PAINT_KEY = "mine.veinpaint"
Veins.REACH = 40
Veins.LIST = {}
for _, q in Mine.VEINS do
	local g = Track.GALLERIES[q.gallery]
	for _, name in g.order do
		for _, t in g.edges[name].things do
			if t.k == "vein" and t.id == q.id then
				local u, y, v = Track.at(g.edges[name], (t.s + t.e) / 2)
				local at = Mine.at(q.gallery, u, y, v)
				table.insert(Veins.LIST, { id = q.id, area = q.gallery, hint = "", kind = "vein", x = at.x, y = at.y, z = at.z })
			end
		end
	end
end
return shared("Finds").dress(Veins)
