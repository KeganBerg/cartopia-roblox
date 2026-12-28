--!nocheck
-- The townspeople's moves baked from Blender (tools/anim/people.py -> shared/PeopleMoves): every
-- clip is whole, loops without a jump, joins the clips it's played beside, and keeps a walker's feet
-- on the ground and still while they're down.
local Moves = require("../src/shared/PeopleMoves") :: any
local Shapes = require("../src/shared/AvatarShapes") :: any

local SIZE = {
	blocky = { thigh = 0.115, shin = 0.1, ankle = 0.025 },
	human = { thigh = Shapes.THIGH, shin = Shapes.SHIN, ankle = Shapes.ANKLE },
}
local STRIDE = { walk = 2 * math.pi / 14, jog = 2 * math.pi / 10 } -- (client/PeopleMotion STEPS)
local JOINS = { { "shift", "folded", "hips", "watch", "think", "talk", "wave" }, { "sit", "sitForward", "sitTalk" } }

local count = 0
local function at(clip: any, c: number, i: number): number
	local v = clip.ch[c]
	return if type(v) == "table" then v[i % clip.n + 1] else v
end

return function(test)
	test("peoplemoves: every clip is whole, loops, joins the others, and walkers' feet stay put", function()
		for style, clips in Moves do
			for name, clip in clips do
				count += 1
				assert(#clip.ch == 24, `{style} {name}: {#clip.ch} channels, not 24`)
				for c = 1, 24 do
					local v = clip.ch[c]
					if type(v) == "table" then
						assert(#v == clip.n, `{style} {name}: channel {c} has {#v} samples, not {clip.n}`)
						for i = 0, clip.n - 1 do
							local d = math.abs(at(clip, c, i + 1) - at(clip, c, i))
							assert(d < 0.6, `{style} {name}: channel {c} jumps {d} at sample {i}`)
						end
					end
				end
			end
			for _, list in JOINS do
				for c = 1, 24 do
					for _, name in list do
						local d = math.abs(at(clips[name], c, 0) - at(clips[list[1]], c, 0))
						assert(d < 0.03, `{style} {name}: channel {c} starts {d} from where {list[1]} does`)
					end
				end
			end
			local s = SIZE[style]
			for name, stride in STRIDE do
				local clip = clips[name]
				for _, leg in { 9, 13 } do
					local flat = 0
					local function ankle(i: number): (number, number)
						local a, k = at(clip, leg, i), at(clip, leg + 1, i)
						local out = math.cos(at(clip, leg + 2, i))
						return at(clip, 2, i) - (s.thigh * math.cos(a) + s.shin * math.cos(a + k)) * out, -(s.thigh * math.sin(a) + s.shin * math.sin(a + k))
					end
					for i = 0, clip.n - 1 do
						local y, z = ankle(i)
						assert(y > s.ankle - 0.004, `{style} {name}: an ankle is {s.ankle - y} into the ground at {i}`)
						-- (Flat on the ground now and next: it goes back exactly as fast as they go forward.)
						if math.abs(at(clip, leg + 3, i)) < 0.001 and math.abs(at(clip, leg + 3, i + 1)) < 0.001 then
							local _, z2 = ankle(i + 1)
							flat += 1
							assert(math.abs(z - z2 - stride / clip.n) < 0.0012, `{style} {name}: a planted foot slides at {i}`)
						end
					end
					assert(flat >= 3, `{style} {name}: a foot is never flat on the ground`)
				end
			end
		end
		assert(count == 24, `{count} clips, not 24`)
	end)
end
