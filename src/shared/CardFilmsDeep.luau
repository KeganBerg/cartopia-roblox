--!strict
-- The prize cards' films (shared/CardFilms) that are driven under the ground, in the rooms the secrets
-- themselves are played in: the Stone Serpent's shaft, Canary Deep's climb, the Motor Museum's ring, the
-- cliff lab, Fathom. Each gives its film when it's asked for.

return function(Films: any): { [string]: () -> any }
	local shared = Films.shared
	local CardDrive = shared("CardDrive")
	local worth = Films.worth
	local OUT = {} :: { [string]: () -> any }

	local function indoor(ambient: string, fog: string, from: number, to: number, more: { [string]: any }?): any
		local l: { [string]: any } = { ambient = ambient, brightness = 0, exposure = 0, bloom = 0.4, threshold = 1.3, saturation = 0.1, contrast = 0.12, fog = fog, fogStart = from, fogEnd = to }
		for k, v in more or {} do
			l[k] = v
		end
		return l
	end

	-- The Basilisk, up the shaft along the jade serpent's back.
	function OUT.stoneserpent()
		local Rooms = shared("SerpentRooms")
		local C = Rooms.COIL
		local pts = {}
		for k = 0, 96 do
			local u, y, v = Rooms.coilRoad(k + 22)
			table.insert(pts, { u, y, v })
		end
		local PATH = CardDrive.path(pts)
		-- (Round the fallen columns: which side each lies on is Rooms.COIL.FALLEN's.)
		local line = { { 0, 0 } }
		for _, f in C.FALLEN do
			local s = (f[1] - 22) * C.STEP
			if s > 20 and s < PATH.len - 20 then
				table.insert(line, { s, f[2] * 4 })
			end
		end
		return {
			id = "stoneserpent",
			car = "basilisk",
			smoke = "#cfc4a4",
			beam = "#ffe9bd",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.7), from = 30, time = 12.4, speed = { { 0, 56 }, { 300, 57 }, { 600, 56 } }, line = line, grip = 1.8, power = 50, bumps = 0.05 },
			shots = {
				{ kind = "orbit", time = 3, from = -20, till = -44, at = { 13, 5.5, 0 }, to = { 12.35, 5.06, 0 }, look = { 0, 2, 0 }, fov = 52, shake = 0.4 },
				{ kind = "orbit", time = 3.4, from = -104, till = -128, at = { 13, 12, 0 }, to = { 12.35, 11.04, 0 }, look = { 0, 1, -1 }, fov = 50, shake = 0.6 },
				{ kind = "orbit", time = 3, from = -140, till = -164, at = { 13, 5.5, 0 }, to = { 12.35, 5.06, 0 }, look = { 0, 2, -1 }, fov = 58, shake = 0.8 },
				{ kind = "orbit", time = 3, from = -20, till = -44, at = { 13, 3.2, 0 }, to = { 12.35, 3.5, 0 }, look = { 0, 2.2, 0 }, fov = 52, shake = 0.5 },
			},
			set = function()
				local list = {}
				-- (Not its fallen columns: they'd sweep by between the camera and the car.)
				Films.real(list, Rooms.pieces("coil"), nil, function(p: any): boolean
					return p.n ~= "FallenDrum" and p.n ~= "FallenBand" and p.n ~= "FallenGlow" and worth(p)
				end)
				return list
			end,
			look = indoor("#7a6f52", "#2c2616", 90, 380, { exposure = 0.1, early = 0.6 }),
		}
	end

	-- The Caldera, up the lava tube out of the Ember Forge.
	function OUT.emberforge()
		local Rooms = shared("ForgeRooms")
		local T = Rooms.TUBE
		local pts = {}
		for v = T.HALL + 6, T.LONG - 40, 10 do
			local u, y = Rooms.tube(v)
			table.insert(pts, { u, y + 0.1, v })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "emberforge",
			car = "caldera",
			smoke = "#5a4a42",
			beam = "#ffc890",
			sparks = true,
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.7), from = 210, time = 12.4, speed = { { 0, 56 }, { 300, 57 }, { 900, 56 } }, grip = 1.8, power = 50, bumps = 0.05 },
			shots = {
				{ kind = "orbit", time = 3, from = -20, till = -44, at = { 12, 5.5, 0 }, to = { 11.4, 5.06, 0 }, look = { 0, 2, 0 }, fov = 52, shake = 0.4 },
				{ kind = "orbit", time = 3.4, from = -150, till = -168, at = { 13, 8, 0 }, to = { 12.35, 7, 0 }, look = { 0, 1, -1 }, fov = 52, shake = 0.6 },
				{ kind = "orbit", time = 3, from = -140, till = -160, at = { 12, 4.5, 0 }, to = { 11.6, 4.2, 0 }, look = { 0, 2, -1 }, fov = 58, shake = 0.8 },
				{ kind = "orbit", time = 3, from = -20, till = -44, at = { 12, 3.2, 0 }, to = { 11.6, 3.5, 0 }, look = { 0, 2.2, 0 }, fov = 52, shake = 0.5 },
			},
			set = function()
				local list = {}
				-- (Not the rockfalls and coal tubs: they'd sweep by between the camera and the car.)
				Films.real(list, Rooms.pieces("splash"), nil, function(p: any): boolean
					return p.v > T.HALL and p.n ~= "FallenRock" and p.n ~= "CoalTub" and p.n ~= "CoalLump" and not string.find(p.n, "^Tub%u") and worth(p)
				end)
				return list
			end,
			look = indoor("#5e4a42", "#38190e", 90, 340, { exposure = -0.1, early = 0.6 }),
		}
	end

	-- The Motherlode, up out of Canary Deep through every seam it cuts.
	function OUT.canarydeep()
		local Track, Deep = shared("MineTrack"), shared("MineDeep")
		local C = Track.CLIMB.edges.up
		local pts = {}
		for s = 0, C.len, 14 do
			local u, y, v = Track.at(C, s)
			table.insert(pts, { u, y + 0.35, v })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "canarydeep",
			car = "motherlode",
			beam = "#ffdca0",
			sparks = true,
			-- (Between the forks and the stamps: up through the blue rock, then the violet.)
			drive = { kind = "road", path = PATH, from = 1036, time = 6.1, speed = CardDrive.pace(PATH, 74, 1.5), grip = 1.6, power = 60, bumps = 0.09, joints = 24 },
			shots = {
				{ kind = "arm", time = 2.8, at = { -4.5, 3.4, 21 }, to = { -6, 2.6, 15 }, look = { 0, 2.4, 0 }, fov = 34, shake = 1 },
				{ kind = "arm", time = 3, at = { -5, 8, -20 }, to = { -6, 5.5, -16.5 }, look = { 0, 2.4, 3 }, fov = 37, shake = 1.1 },
			},
			more = {
				{
					drive = { kind = "road", path = PATH, from = 2566, time = 6.3, speed = CardDrive.pace(PATH, 74, 1.5), grip = 1.6, power = 60, bumps = 0.09, joints = 24 },
					shots = {
						{ kind = "arm", time = 3, at = { -4.6, 6, 17 }, to = { -5, 6.8, 12 }, look = { 0, 2.2, 0 }, fov = 56, shake = 1 },
						{ kind = "arm", time = 3.1, at = { -3, 3, 23 }, to = { -5.5, 3.4, 15.5 }, look = { 0, 2.6, 0 }, fov = 32, shake = 0.9 },
					},
				},
			},
			set = function()
				local list = {}
				for k = 1, Deep.CHUNKS do
					-- (Not the marker boards at the gaps nor the crystals that lean in over the track: the camera flies
					-- past them, right in its view.)
					Films.real(list, Deep.chunk(k), nil, function(p: any): boolean
						if string.find(p.n, "^Crystal") and p.n ~= "CrystalGlow" then
							local x, z = p.u or p.x, p.v or p.z
							local q = CardDrive.on(PATH, CardDrive.near(PATH, x, z))
							if (q.x - x) ^ 2 + (q.z - z) ^ 2 < 10 * 10 then
								return false
							end
						end
						return p.n ~= "GapPost" and p.n ~= "GapMarker" and worth(p)
					end)
				end
				return list
			end,
			look = indoor("#a08672", "#1b120d", 80, 330, { exposure = 0.5, early = 1 }),
		}
	end

	-- The Masquerade, a lap of the Ring Gallery after closing.
	function OUT.nightmuseum()
		local Mo, Halls, Ring = shared("MotorMuseum"), shared("MotorHalls"), shared("MotorRing")
		local NightKit = shared("MotorNightKit")
		local pts = {}
		for s = 150, 150 + Ring.LEN * 1.15, 11 do
			local a, l = Ring.at(s)
			table.insert(pts, { a, Mo.P, l })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "nightmuseum",
			car = "masquerade",
			key = 0.4,
			smoke = "#d8cfe8",
			beam = "#ffe6c0",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.5), from = 10, time = 12.4, speed = CardDrive.pace(PATH, 78, 1.7, 60), grip = 1.7, power = 60, brake = 60 },
			shots = {
				{ kind = "orbit", time = 3, from = 142, till = 166, at = { 16.5, 12.5, 0 }, to = { 15.67, 10.62, 0 }, look = { 0, 1, -1 }, fov = 44, shake = 0.4 },
				{ kind = "orbit", time = 3.2, from = 70, till = 46, at = { 13.5, 2.1, 0 }, to = { 12.82, 2.21, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 3.2, from = 160, till = 130, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 45, shake = 0.6 },
				{ kind = "orbit", time = 3, from = 58, till = 16, at = { 13.5, 3.2, 0 }, to = { 11.61, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 54, shake = 0.5 },
			},
			set = function()
				local list = {}
				local day = {}
				for _, p in Halls.building() do
					if p.tag ~= "bigsix:shut" and p.tag ~= "pipstand" then
						table.insert(day, p)
					end
				end
				local function still(p: any): boolean
					return worth(p) and not string.find(p.n, "^MotorPip")
				end
				for _, l in { day, Halls.exhibits(20815), NightKit.doors(), NightKit.eyes(20815), NightKit.lights() } do
					Films.real(list, l, nil, still)
				end
				return list
			end,
			look = indoor("#a296d2", "#1c1238", 180, 700, { exposure = 0.02 }),
		}
	end

	-- The Upside: up the hall's steel road, over the ceiling, then the lab's last great leap.
	function OUT.clifflab()
		local Hall, Rooms = shared("CliffHall"), shared("LabRooms")
		local AWAY = 1200 -- (the run stands this far off from the hall)
		local T = Rooms.RUN_TOP
		local A = 0.5 -- its ramp's slope
		local lip = Rooms.RUN_RAMP + 24 * math.cos(A)
		local high = T + 24 * math.sin(A)
		local pts: { { number } } = {}
		for v = 400, Rooms.RUN_RAMP - 8, 14 do
			table.insert(pts, { AWAY, T, v })
		end
		for _, q in { { -2, 0.1 }, { 3, 1.9 }, { 10, 5.6 }, { 17, 9.3 }, { 22, 12.05 } } do
			table.insert(pts, { AWAY, T + q[2], Rooms.RUN_RAMP + q[1] })
		end
		table.insert(pts, { AWAY, high - 6, lip + 2 })
		table.insert(pts, { AWAY, T - 14, lip + 12 })
		for v = lip + 30, Rooms.RUN_LAND[1] - 14, 20 do
			table.insert(pts, { AWAY, T - 20, v })
		end
		for v = Rooms.RUN_LAND[1], Rooms.RUN_LAND[2] - 4, 16 do
			table.insert(pts, { AWAY, T, v })
		end
		local LEAP = CardDrive.path(pts)
		-- (Hall.ROAD: in along the floor, up the wall, over onto the ceiling.)
		local R = Hall.ROAD
		local up: { { number } } = {}
		for u = -56, R.side - R.r - 6, 8 do
			table.insert(up, { u, 0.3, R.v })
		end
		for k = 0, 6 do
			local an = k / 6 * math.pi / 2
			table.insert(up, { R.side - R.r + math.sin(an) * (R.r - 0.3), 0.3 + (R.r - 0.3) * (1 - math.cos(an)), R.v })
		end
		for y = R.r + 9, R.top - R.r - 7, 8 do
			table.insert(up, { R.side - 0.3, y, R.v })
		end
		for k = 0, 6 do
			local an = k / 6 * math.pi / 2
			table.insert(up, { R.side - R.r + math.cos(an) * (R.r - 0.3), R.top - R.r + math.sin(an) * (R.r - 0.3), R.v })
		end
		for u = R.side - R.r - 8, R.to, -8 do
			table.insert(up, { u, R.top - 0.3, R.v })
		end
		return {
			id = "clifflab",
			car = "upside",
			key = 0.5,
			drive = { kind = "cling", side = vector.create(0, 0, -1), path = CardDrive.path(up), from = 20, time = 6.1, speed = { { 0, 46 }, { 300, 40 } }, bumps = 0.02 },
			shots = {
				{ kind = "arm", time = 2.6, at = { 13, 3, 12 }, to = { 15, 5, 2 }, look = { 0, 2.2, 0 }, fov = 44, shake = 0.8, heel = 0.4 },
				{ kind = "arm", time = 3.4, at = { 22, 5, 4 }, to = { 24, 9, -8 }, look = { 0, 2.2, 0 }, fov = 40, shake = 0.6, heel = 0.35 },
			},
			more = {
				{
					drive = { kind = "road", path = LEAP, from = 20, time = 6.4, speed = { { 0, 89 } }, power = 60, grip = 1.4 },
					shots = {
						{ kind = "orbit", time = 1.9, from = 70, till = 100, at = { 13.5, 3.2, 0 }, to = { 12.82, 3.36, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
						{ kind = "orbit", time = 2.5, from = 148, till = 112, at = { 19, 12.5, 0 }, to = { 18.05, 10.62, 0 }, look = { 0, 1, -1 }, fov = 42, shake = 0.4 },
						{ kind = "orbit", time = 1.8, from = 28, till = 58, at = { 16.5, 3.2, 0 }, to = { 14.19, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 45, shake = 0.5 },
					},
				},
			},
			set = function()
				local list = {}
				Films.real(list, Hall.all(), nil, worth)
				Films.real(list, Rooms.pieces("run"), { x = AWAY }, function(p)
					return worth(p) and not string.find(p.n, "^Phase") and not (string.find(p.n, "^Arch") and p.v > 700 and p.v < 1000)
				end)
				return list
			end,
			look = indoor("#8b93a3", "#2a303c", 160, 640),
		}
	end

	-- The Maelstrom, over the Crack, round the square and up Lantern Street.
	function OUT.fathom()
		local F, Town = shared("Fathom"), shared("FathomTown")
		local pts = {}
		for a = -470, -76, 24 do
			table.insert(pts, { a, 0.6, 0 })
		end
		for k = 0, 5 do
			local an = k / 5 * math.pi / 2
			table.insert(pts, { -62 + math.sin(an) * 62, 0.6, -62 + math.cos(an) * 62 })
		end
		for b = -84, -360, -24 do
			table.insert(pts, { 0, 0.6, b })
		end
		local PATH = CardDrive.path(pts)
		return {
			id = "fathom",
			car = "maelstrom",
			key = 0.8,
			beam = "#bff4ff",
			drive = { kind = "road", path = PATH, drift = CardDrive.drifts(PATH, 0.75), from = 24, time = 11.8, speed = { { 0, 64 }, { 300, 66 }, { 360, 50 }, { 480, 54 }, { 560, 68 } }, grip = 1.4, power = 44 },
			shots = {
				{ kind = "orbit", time = 2.8, from = 28, till = 58, at = { 13.5, 3.2, 0 }, to = { 12.82, 3.36, 0 }, look = { 0, 2, 0 }, fov = 54, shake = 0.8 },
				{ kind = "orbit", time = 3, from = 106, till = 130, at = { 16.5, 3.2, 0 }, to = { 15.67, 2.72, 0 }, look = { 0, 2, -1 }, fov = 42, shake = 0.6 },
				{ kind = "orbit", time = 3, from = 112, till = 154, at = { 16.5, 12.5, 0 }, to = { 15.67, 10.62, 0 }, look = { 0, 1, -1 }, fov = 45, shake = 0.4 },
				{ kind = "orbit", time = 3, from = 28, till = 58, at = { 13.5, 3.2, 0 }, to = { 11.61, 3.52, 0 }, look = { 0, 2.2, 0 }, fov = 54, shake = 0.5 },
			},
			set = function()
				local list = {}
				Films.spots(list, Town.spots(), F.X, F.Y, F.Z, function(a, b, s)
					return s.kind == "floor" or s.kind == "ground" or a > -560 and a < 210 and b > -460 and b < 160
				end, function(p: any): boolean
					-- (Not the square sea rocks: down at the road they look like plain boxes.)
					return p.n ~= "SeaRock" and worth(p)
				end)
				return list
			end,
			look = indoor("#4f8fa0", "#0f3e52", 70, 420, { exposure = 0.1 }),
		}
	end

	return OUT
end
