--!strict
-- Blackgull Prison's challenges on this player's client (shared/Prison has the rules, server/Prison the
-- word on what's done): what's drawn only while they're on the island, which part of it they're in, and
-- the light inside. The Yard is client/PrisonYard's, Cell Block C and Vane's cell client/PrisonBlock's.
-- The hidden rooms under it are client/PrisonDeep's and the way out client/PrisonDrive's.
-- The island itself, its sea and its gate are client/Blackgull's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Prison = require(Shared:WaitForChild("Prison")) :: any
local Island = require(script.Parent.Blackgull) :: any
local DayNight = require(script.Parent.DayNight) :: any
local SandKit = require(script.Parent.SandKit) :: any

local ClientPrison = {}

local player = Players.LocalPlayer
local YARD_NEAR = 520 -- studs from the island's middle the yard's own things are up within
local BLOCK_NEAR = 170 -- and from the cell block's

local function state(): any
	return Prison.decode(player:GetAttribute("Blackgull") :: string?)
end

local INSIDE = {
	ambient = Color3.fromHex("#66717a"),
	brightness = 0,
	exposure = 0,
	bloom = 0.3,
	threshold = 1.4,
	saturation = 0.02,
	contrast = 0.08,
	fog = Color3.fromHex("#1c252d"),
	fogStart = 140,
	fogEnd = 520,
}

function ClientPrison.start()
	if not Gull.OPEN then
		return
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local event = remotes:WaitForChild("Prison", 60) :: RemoteEvent?
		local function ask(action: string, arg: string?)
			if event then
				event:FireServer(action, arg or "")
			end
		end
		Island.wire(ask)
		local Yard: any, Block: any, Rooms: any, Insides: any, Deep: any, Drive: any, Life: any = nil, nil, nil, nil, nil, nil, nil
		-- Indoors: the sea, the birds and the town's music shut out, dripping stone and a slow tune
		-- instead; in Cell 313 no tune, so the knocks can be counted.
		pcall(function()
			local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
			local function listening(): boolean
				return Block ~= nil and Block.listening()
			end
			PlaceSounds.place("blackgullIn", function()
				return if player:GetAttribute("InPrison") == true and not listening() then 1 else 0
			end)
			PlaceSounds.place("blackgullCell", function()
				return if player:GetAttribute("InPrison") == true and listening() then 1 else 0
			end)
		end)
		local banner: any = nil
		pcall(function()
			banner = require(script.Parent:FindFirstChild("PlaceBanner") :: any)
		end)
		local folder: Folder? = nil
		local yard, block, doors = false, false, false
		local api = {
			ask = ask,
			state = state,
			into = function()
				if Deep then
					Deep.enter("walls")
				end
			end,
			begin = function() end,
		}
		local said: { [string]: boolean } = {}
		-- (A challenge's name and its hint, the first time they come to it.)
		local function announce(id: string)
			local s = Prison.STAGES[Prison.INDEX[id]]
			if said[id] or state().done >= Prison.INDEX[id] then
				return
			end
			said[id] = true
			if banner and type(banner.show) == "function" then
				pcall(banner.show, s.name, s.sub, "🔦", false, function(): boolean
					return state().done < Prison.INDEX[id]
				end)
			end
			task.delay(4, function()
				SandKit.toast(s.hint)
			end)
		end
		-- (In one of the hidden rooms now: its name, or the garage's own few words.)
		api.begin = function()
			local id = Deep and Deep.room()
			local k = id and Prison.INDEX[id]
			if k and state().done == k - 1 then
				announce(id)
			elseif id == "garage" and not state().car and not said.garage then
				said.garage = true
				if banner and type(banner.show) == "function" then
					pcall(banner.show, Prison.GARAGE.name, Prison.GARAGE.sub, "🔧", false)
				end
				task.delay(4, function()
					SandKit.toast("All six parts are here. Bolt each one onto the car")
				end)
			end
		end
		if event then
			event.OnClientEvent:Connect(function(action: string, arg: string, result: string)
				local ok, err = pcall(function()
					if action == "yard" and Yard then
						Yard.opened()
					elseif action == "drive" and Drive then
						if result == "go" then
							Deep.drop()
							if banner and type(banner.show) == "function" then
								pcall(banner.show, Prison.DRIVE.name, Prison.DRIVE.sub, "🌙", false)
							end
						end
						Drive.answer(result, ask)
					elseif Deep and (action == "walls" or action == "plate" or action == "lockdown" or action == "car") then
						Deep.answer(action, arg, result)
					elseif Block then
						Block.answer(action, arg, result)
					end
				end)
				if not ok then
					warn("Prison:", err)
				end
				-- A challenge done: what it gave them.
				local id = if action == "cell" then "block" elseif action == "word" then "cell" elseif action == "plate" then "plates" else action
				local k = Prison.INDEX[id]
				if result == "open" and k then
					local s = Prison.STAGES[k]
					SandKit.sfx("sparkle")
					SandKit.toast(`You found Vane's {string.lower(s.partName)}! {k} of {#Prison.STAGES} parts 🔧`)
				end
			end)
		end
		local indoors: any = nil -- the light they're in
		local acc = 1
		local horn = false
		RunService.Heartbeat:Connect(function(dt)
			local _, root, humanoid = SandKit.body()
			if not root or not humanoid then
				return
			end
			local p = root.Position
			local u, v = Gull.toIsland(p.X, p.Z)
			local feet = p.Y - root.Size.Y / 2 - humanoid.HipHeight
			acc += dt
			if acc >= 0.4 then
				acc = 0
				local on = Gull.onIsland(p.X, p.Z, 60) and p.Y > -60 and player:GetAttribute("Blackgull") ~= nil
				if on and not Rooms then
					Rooms = require(Shared:WaitForChild("PrisonRooms")) :: any
					Yard = require(script.Parent.PrisonYard) :: any
					Block = require(script.Parent.PrisonBlock) :: any
					Insides = require(Shared:WaitForChild("PrisonInsides")) :: any
					Deep = require(script.Parent.PrisonDeep) :: any
					Drive = require(script.Parent.PrisonDrive) :: any
					Life = require(script.Parent.PrisonLife) :: any
				end
				local far = math.sqrt(u * u + v * v)
				if on and far < YARD_NEAR and not yard then
					yard = true
					local f = folder or Instance.new("Folder")
					f.Name = "BlackgullPrison"
					f.Parent = workspace
					folder = f
					Yard.build(f, api)
					Life.build(f)
				elseif not on and yard then
					yard = false
					Yard.clear()
					Life.clear()
				end
				local close = on and math.max(math.abs(u - 62) - 102, math.abs(v + 8) - 36, 0) < (if block then BLOCK_NEAR + 60 else BLOCK_NEAR)
				if close and not block then
					block = true
					task.spawn(function()
						local ok, err = pcall(Block.build, folder, api)
						if not ok then
							warn("Prison: the cell block:", err)
						end
					end)
				elseif not close and block then
					block = false
					Block.clear()
				end
				if on and not doors then
					doors = true
					Deep.build(folder or workspace, api)
				elseif doors and not on and not Deep.room() and not SandKit.moving then
					-- (Not on the way into a hidden room: it's built a moment after they're put there, and
					-- let go here it stood still, its lever dead, Studio 2026-12-28.)
					doors = false
					Deep.clear()
				end
				local deep = Deep and Deep.room()
				local inside = on and Rooms ~= nil and Rooms.inBlock(u, feet + 1, v)
				local look = if deep then Deep.LOOKS[deep] elseif inside or (on and Insides ~= nil and Insides.inside(u, feet + 1, v)) then INSIDE else nil
				if look ~= indoors then
					indoors = look
					DayNight.setIndoor(look)
					player:SetAttribute("InPrison", if look then true else nil)
				end
				if on and state().done == 4 and look and u > -12 and u < 120 and v < -90 then
					announce("plates")
				end
				if on and state().done == 0 and Gull.inPrison(u, v) > 4 and not look then
					announce("yard")
				elseif inside and state().done >= 1 then
					announce("block")
					if state().done == 2 then
						local C = Rooms.cell(Prison.block(player.UserId).cell)
						if math.abs(u - C.u) < 11 and math.abs(v - C.v) < 9 and math.abs(feet - C.y) < 6 then
							announce("cell")
						end
					end
				end
			end
			local now = workspace:GetServerTimeNow()
			-- The foghorn, all over the island: far off, but for between the walls, where it's what matters.
			local deep = Deep and Deep.room()
			local on = Prison.horn(now)
			if on ~= horn then
				horn = on
				if on and Rooms and (deep or Gull.onIsland(p.X, p.Z, 60)) then
					SandKit.play("foghorn", 1, if deep == "walls" or deep == "horn" then 1 elseif deep or indoors then 0.25 else 0.4)
				end
			end
			local ok, err = pcall(function()
				if yard then
					Yard.step(dt, now, p, u, v, feet)
					Life.step(dt, now, p)
				end
				if block then
					Block.step(dt, now, u, feet, v)
				end
				if doors then
					Deep.step(dt, now, p)
				end
				if Drive then
					Drive.step(dt, now, p, u, v)
				end
			end)
			if not ok then
				warn("Prison:", err)
			end
		end)
		player.CharacterAdded:Connect(function()
			if Deep then
				Deep.drop()
			end
			if block then
				block = false
				Block.clear()
			end
			if yard then
				yard = false
				Yard.clear()
				Life.clear()
			end
		end)
	end)
end

return ClientPrison
