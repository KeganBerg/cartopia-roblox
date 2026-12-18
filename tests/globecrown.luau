-- The Globe Tower's globe (shared/Models/GlobeCrown): its land hugs the sea, its band goes all the
-- way round, and the lettering reads on round it.
return function(test)
	local G = require("../src/shared/Models/GlobeCrown")

	local function len(v)
		return math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
	end
	local function dot(a, b)
		return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
	end

	test("globecrown: every blob of the web's map is land, plus the ice", function()
		assert(#G.lands() == #G.MAP + 1, "count")
	end)

	test("globecrown: land stands RELIEF proud of the sea, no more, and sinks in at its rim", function()
		for i, l in G.lands() do
			local apex = len(l.at) + l.size[3] / 2
			assert(math.abs(apex - (G.R + G.RELIEF)) < 1e-3, `land {i} apex {apex}`)
			-- (Its middle is inside the globe, so its rim dips under the sea.)
			assert(len(l.at) < G.R, `land {i} sits outside the globe`)
			-- Square axes along the sphere's surface.
			assert(math.abs(dot(l.east, l.out)) < 1e-6 and math.abs(dot(l.north, l.out)) < 1e-3, `land {i} axes`)
			assert(l.size[1] > 0.5 and l.size[2] > 0.5 and l.size[1] < G.R * 2.2 and l.size[2] < G.R * 2.2, `land {i} size`)
		end
	end)

	test("globecrown: the band's panels close the ring at its radius, reading round it", function()
		local b = G.band()
		assert(#b == G.SEGMENTS, "segments")
		assert(G.SEGMENTS % G.REPEAT == 0, "the words run a whole number of panels")
		local covered = 0
		for k, p in b do
			assert(math.abs(len(p.at) - G.BAND) < 1e-6 and math.abs(p.at[2]) < 1e-9, `panel {k} off the band`)
			covered += p.w
			-- Each next panel is on the reader's right seen from outside: clockwise from above.
			local q = b[k % #b + 1]
			local cross = p.at[3] * q.at[1] - p.at[1] * q.at[3]
			assert(cross > 0, `panel {k} runs the wrong way round`)
		end
		local round = 2 * math.pi * G.BAND
		assert(covered >= round and covered < round * 1.05, `band covers {covered} of {round}`)
	end)
end
