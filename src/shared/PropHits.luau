--!strict
-- The hitboxes of the game's own models along the city's sidewalks, in its parks and on the
-- suburbs' lawns (client/CityProps): what a player on foot bumps into and what a car stops at
-- (client/Crashes reads each solid part as its own box).
--
-- The models' meshes themselves never collide. A mesh collides as its whole box (or a hull round
-- it), so the street lamp's pole, whose mesh curves out 3.6 studs to the lantern, stood an
-- invisible wall out over the sidewalk and the kerb; and the trees, bins and mailboxes didn't
-- collide at all, so cars drove straight through their trunks. Each kind here gets plain invisible
-- shapes fitted to what you see instead: a lamp's pole, a tree's trunk, a hydrant's body.
--
-- A shape: { kind, x, y0, y1, z, width, depth } in the model's own frame (Catalog's studs, before
-- the prop's scale), from y0 up to y1. kind "cyl" is an upright cylinder width across (depth is
-- ignored), "box" a box width along x and depth along z.
--
-- Kinds left out on purpose (WALK): the parks' big play models (playground, skate park, mini golf,
-- gardens, pond, court, picnic tables, gazebo: walked into and through, shared/MetroEdge gives the
-- solid ones a box), flower beds and bushes. Parked cars keep their own parts: client/Crashes
-- shoves them by their body and wheels.

local PropHits = {}

local HITS: { [string]: { { any } } } = {
	-- Pole up to where its arm starts to curve out (the lantern overhead is out of reach), and
	-- the round foot it stands on.
	["prop:lamp"] = { { "cyl", 0, 0, 15.5, 0, 1.1, 0 }, { "cyl", 0, 0, 0.3, 0, 1.7, 0 } },
	-- Body and caps.
	["prop:hydrant"] = { { "cyl", 0, 0.8, 3.6, 0, 1.6, 0 } },
	["prop:bin"] = { { "cyl", 0, 0.8, 3.9, 0, 1.68, 0 } },
	-- The rack and the bikes in it.
	["prop:bikes"] = { { "box", 0, 0.8, 2.75, 0, 4.4, 3.5 } },
	["prop:news"] = { { "box", 0, 0.8, 3.35, 0.07, 3.2, 1.38 } },
	["prop:planter"] = { { "box", 0, 0.75, 2.42, 0, 3.36, 1.86 } },
	-- The twin meters' post and heads.
	["prop:meter"] = { { "box", 0, 0.8, 4.45, -0.04, 3.6, 0.58 } },
	["prop:mail"] = { { "box", 0, 0.8, 4.3, -0.11, 1.64, 1.66 } },
	-- The trunks (the crowns are overhead; a car passes under the low boughs' tips).
	["tree@1"] = { { "cyl", 0, 0, 8, 0, 2.6, 0 } },
	["pine@1"] = { { "cyl", 0, 0, 5.5, 0, 2, 0 } },
	-- The park bench (seat and back) and the bin beside it.
	["bench@1"] = { { "box", 0, 0, 6.6, 0.14, 10.6, 4.2 }, { "cyl", 7.4, 0, 3.75, 0.8, 2, 0 } },
}

PropHits.HITS = HITS

-- How far each model's lowest point stands above its own origin. The web game's street props are
-- drawn standing on its 0.8-stud lot slab, so on the city's sidewalks (which they're placed on, at
-- the origin) they floated 0.8 studs up; client/CityProps sets them down by this much.
-- (tests/prophits checks these against the models.)
PropHits.FOOT = {
	["prop:hydrant"] = 0.8,
	["prop:bin"] = 0.8,
	["prop:bikes"] = 0.8,
	["prop:news"] = 0.8,
	["prop:planter"] = 0.75,
	["prop:meter"] = 0.8,
	["prop:mail"] = 0.8,
}

-- Walked (and driven) through on purpose: see above.
PropHits.WALK = {
	["playground@1"] = true,
	["skatepark@1"] = true,
	["minigolf@1"] = true,
	["garden@1"] = true,
	["pond@1"] = true,
	["court@1"] = true,
	["picnic@1"] = true,
	["gazebo@1"] = true,
	["flowers@1"] = true,
	["bush@1"] = true,
}

-- Each shape of a kind at scale: its middle (x, y, z) in the model's frame and its size along x,
-- y, z, and whether it's round. Nil when the kind has no shapes.
function PropHits.shapes(name: string, scale: number?): { { at: { number }, size: { number }, round: boolean } }?
	local list = HITS[name]
	if not list then
		return nil
	end
	local s = scale or 1
	local out = {}
	for _, h in list do
		local y0, y1 = h[3] * s, h[4] * s
		table.insert(out, {
			at = { h[2] * s, (y0 + y1) / 2, h[5] * s },
			size = { h[6] * s, y1 - y0, (if h[1] == "cyl" then h[6] else h[7]) * s },
			round = h[1] == "cyl",
		})
	end
	return out
end

return PropHits
