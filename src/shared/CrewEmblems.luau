--!strict
-- Every emblem a crew can wear: the twelve to start with (data.CLAN_EMBLEMS) and the ones a crew's
-- level opens (shared/CrewLevels), with each one's round door badge (tools/models/props/emblems.mjs,
-- uploaded with the model build: Catalog.TEXTURES "emblem_<n>", in this order).

local CrewEmblems = {}

CrewEmblems.FIRST = { "🏁", "🔥", "⚡", "🦅", "🐺", "💀", "👑", "🚀", "🐉", "⭐", "🏎️", "🛞" }
CrewEmblems.MORE = { "🦁", "🦈", "🐍", "💎", "🦂", "🌪️", "🔱", "🦍" }

local N: { [string]: number } = {}
for _, list in { CrewEmblems.FIRST, CrewEmblems.MORE } do
	for _, e in list do
		local n = 0
		for _ in N do
			n += 1
		end
		N[e] = n + 1
	end
end

-- Its number in the pictures, or nil for an emblem there isn't one of.
function CrewEmblems.number(emblem: string?): number?
	return if emblem then N[emblem] else nil
end

-- Its badge ({ image, name, span }), or nil before the model build that has it.
function CrewEmblems.picture(emblem: string?): any?
	local n = CrewEmblems.number(emblem)
	if not n then
		return nil
	end
	local textures = (require(script.Parent.Models.Catalog) :: any).TEXTURES
	local t = textures and textures[`emblem_{n}`]
	return if t and t.image ~= 0 then t else nil
end

return CrewEmblems
