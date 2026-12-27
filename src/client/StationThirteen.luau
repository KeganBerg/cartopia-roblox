--!strict
-- Station 13, "Ashgate", on the player's screen: the end of the Citywide Mystery's first case (shared/
-- StationThirteen has the rules, shared/StationRooms the rooms, client/StationTraps what moves in each,
-- server/StationThirteen keeps what they've done).
--
--   - the way in from any subway station's card (client/Popups/Subway), and out again the same way;
--   - each room built as you're about to step in, its light and its name, and cleared once you've gone.
--
-- Nothing at all before the opening (shared/LineZero.OPENING).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LineZero = require(Shared:WaitForChild("LineZero")) :: any
local Station = require(Shared:WaitForChild("StationThirteen")) :: any
local Rooms = require(Shared:WaitForChild("StationRooms")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local PlaceSounds = require(script.Parent.PlaceSounds) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Traps = require(script.Parent.StationTraps) :: any

local StationThirteen = {}

local player = Players.LocalPlayer
local BUDGET = 150 -- parts built a frame
local DARK = "#07090a"

-- Lamplight on old tiles, and the tunnels lost in the dark.
local function look(ambient: string, exposure: number, fog: string, from: number, to: number): any
	return {
		ambient = Color3.fromHex(ambient),
		brightness = 0,
		exposure = exposure,
		bloom = 0.35,
		threshold = 1.4,
		saturation = 0.08,
		contrast = 0.08,
		fog = Color3.fromHex(fog),
		fogStart = from,
		fogEnd = to,
	}
end
local LIGHT = {
	hall = look("#747160", -0.24, "#23261f", 110, 420),
	tunnel = look("#6c746f", 0.05, "#0e1211", 50, 210),
	train = look("#646660", -0.05, "#0f1211", 60, 190),
	cab = look("#64635c", -0.05, "#0f1211", 70, 230),
	depot = look("#7b725f", -0.05, "#231f18", 110, 420),
} :: { [string]: any }

local function now(): number
	local shift = workspace:GetAttribute("LineZeroShift")
	return workspace:GetServerTimeNow() + (if type(shift) == "number" then shift else 0)
end
function StationThirteen.isOpen(): boolean
	return LineZero.opened(now())
end
function StationThirteen.done(): number
	return tonumber(player:GetAttribute("Station13")) or 0
end

-- Which way the camera looks: on into the room, over the shoulder.
local function face(id: string)
	local cam = workspace.CurrentCamera
	local _, root = SandKit.body()
	if cam and root and cam.CameraType ~= Enum.CameraType.Scriptable then
		local I, q = Rooms.IN[id], Rooms.ROOMS[id]
		local at = CFrame.new(q.x, q.y, q.z) * CFrame.new(I.u, I.y + 1.5, I.v)
		cam.CFrame = CFrame.lookAt((at * CFrame.new(0, 2.5, -10)).Position, at.Position)
	end
end
-- Your own titles stay off your own screen in here: the rooms' names and Leroy's words go there.
local function titles(hide: boolean)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if character and head then
		for _, d in character:GetDescendants() do
			if d:IsA("BillboardGui") and (hide or d.PlayerToHideFrom == player) then
				d.PlayerToHideFrom = if hide then player else nil
			end
		end
	end
end

type Room = { id: string, model: Model, frame: CFrame, ready: boolean }
local room: Room? = nil
local leaving = false
local ask: (string, any) -> () = function() end
local banner: any = nil

local function clear()
	local r = room
	if r then
		room = nil
		pcall(Traps[r.id].clear)
		r.model:Destroy()
	end
end

local go: (string?, any?) -> ()

local function build(id: string)
	clear()
	local q = Rooms.ROOMS[id]
	local m = Instance.new("Model")
	m.Name = `Station13_{id}`
	local r: Room = { id = id, model = m, frame = CFrame.new(q.x, q.y, q.z), ready = false }
	room = r
	m.Parent = workspace
	SandKit.parts(Rooms.pieces(id), r.frame, m, BUDGET)
	if room ~= r then
		return
	end
	-- The way back: the subway from the hall and the depot, the hall from the rooms between.
	local I = Rooms.BACK[id]
	local p = r.frame * CFrame.new(I.u, I.y, I.v)
	local rides = id == "hall" or id == "depot"
	SandKit.prompt(SandKit.anchor(m, "WayBack", p.X, p.Y, p.Z), if rides then "Ride the subway" else "Go back", if rides then "Ashgate" else "The Ticket Hall", if rides then 8 else 4).Triggered:Connect(function()
		if SandKit.moving or leaving then
			return
		end
		if rides then
			local subway = require(script.Parent.Popups.Subway) :: any
			if subway.pick then
				subway.pick(0)
			end
		else
			go("hall")
		end
	end)
	local ok, err = pcall(Traps[id].dress, {
		model = m,
		frame = r.frame,
		done = StationThirteen.done(),
		ask = function(action: string, arg: any)
			ask(action, arg)
		end,
		busy = function(): boolean
			return SandKit.moving or leaving
		end,
		back = function(at: any, words: string)
			local to = r.frame * CFrame.new(at.u, at.y, at.v)
			if SandKit.move({ x = to.X, y = to.Y, z = to.Z, yaw = math.pi }, { colour = DARK, fade = 0.25, words = words }) then
				SandKit.play("arcade-bump", 0.8, 0.3)
			end
		end,
		on = function(to: string)
			go(to)
		end,
	})
	if not ok then
		warn(`Station 13: {id}: {err}`)
	end
	r.ready = true
end

-- Into room `id`, behind a fade; nil: back up to a station of the city's (Metro.stations' shape).
go = function(id: string?, st: any?)
	if leaving or SandKit.moving or not SandKit.afoot() then
		return
	end
	leaving = true
	local to: any
	if id then
		local I = Rooms.IN[id]
		-- (SandKit.move sets them down from three studs over a floor.)
		to = Rooms.at(id, I.u, I.y - 3, I.v)
		to.yaw = math.pi
	else
		to = { x = st.exitX, y = st.exitY, z = st.exitZ, yaw = st.exitYaw }
	end
	local started = SandKit.move(to, {
		colour = DARK,
		fade = 0.45,
		words = if id then nil else `🚇 {st.name}`,
		ensure = function()
			if id then
				build(id)
				face(id)
			else
				clear()
			end
		end,
		after = function()
			leaving = false
			if id then
				face(id)
				local r = Station.ROOMS[Station.INDEX[id]]
				if banner and type(banner.show) == "function" then
					pcall(banner.show, r.name, r.sub, "🚇", true)
				end
			end
		end,
	})
	if not started then
		leaving = false
	end
end

-- From a subway card: to Station 13 (st nil), or from it up to a station.
function StationThirteen.ride(st: any?)
	if st == nil and not StationThirteen.isOpen() then
		return
	end
	SandKit.play("rescue-rumble", 0.7, 0.4)
	go(if st then nil else "hall", st)
end

function StationThirteen.start()
	pcall(function()
		banner = require(script.Parent:FindFirstChild("PlaceBanner") :: any)
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("Station13", 60) :: RemoteEvent?
		if not event then
			return
		end
		ask = function(action: string, arg: any)
			event:FireServer(action, arg)
		end
		event.OnClientEvent:Connect(function(action: string, arg: any, result: string)
			local r = room
			if r and r.ready then
				local ok, err = pcall(Traps[r.id].answer, action, arg, result)
				if not ok then
					warn("Station 13:", err)
				end
			end
		end)
	end)
	player.CharacterAdded:Connect(function()
		if room then
			leaving = false
			SandKit.moving = false
			clear()
		end
	end)
	pcall(function()
		-- (The hall and tunnel's own hush, the train's roll, Leroy's guitar in the depot.)
		for preset, ids in { station13 = { hall = true, tunnel = true }, station13Train = { train = true, cab = true }, station13Depot = { depot = true } } :: { [string]: { [string]: boolean } } do
			PlaceSounds.place(preset, function(): number
				return if room and ids[room.id] and player:GetAttribute("ExploringStation") == true then 1 else 0
			end)
		end
	end)
	local where: string? = nil
	local wait = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local r = room
		wait -= dt
		if not r and wait > 0 then
			return
		end
		local _, root = SandKit.body()
		if not root then
			return
		end
		local p = root.Position
		if wait <= 0 then
			wait = 0.25
			local at = Rooms.where(p.X, p.Y, p.Z)
			if at or where then
				titles(at ~= nil)
			end
			if at ~= where then
				where = at
				DayNight.setIndoor(if at then LIGHT[at] else nil)
				player:SetAttribute("ExploringStation", if at then true else nil)
			end
			if not SandKit.moving and not leaving then
				if at == nil and r then
					-- (Out of it some other way, or fallen through: only the last is ours to mend.)
					local l = r.frame:PointToObjectSpace(p)
					if math.abs(l.X) < 90 and l.Y < 0 and l.Y > -400 and math.abs(l.Z) < 420 then
						go(r.id)
					else
						clear()
						return
					end
				elseif at and not r and StationThirteen.isOpen() then
					-- (Put here some other way, such as a rejoin where they stood.)
					go("hall")
				end
			end
		end
		if r and r.ready then
			local l = r.frame:PointToObjectSpace(p)
			local ok, err = pcall(Traps[r.id].step, dt, l.X, l.Y, l.Z, workspace:GetServerTimeNow())
			if not ok then
				warn("Station 13:", err)
			end
		end
	end)
end

return StationThirteen
