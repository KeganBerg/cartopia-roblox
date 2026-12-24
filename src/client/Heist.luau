--!strict
-- Team heists in the world, on this player's own screen (shared/Heists has the rules, server/Heists
-- runs the crew, server/HeistProps builds the props; client/Popups/Heist is the cards):
--   - the crew as the server tells it (the "Heist" attribute), for the cards;
--   - a bag on your back slows your walk (GetIn.speedScale);
--   - the bank's own vault door hidden while a heist's vault door stands in for it (the shop's
--     inside is built on each screen, client/Interiors);
--   - each prompt only when it's yours to press: GRAB BAG with free hands, LOAD BAG with a bag, GET
--     IN without one, COOL once the drill's red; another crew's prompts not at all;
--   - the WANTED bar's coins: the heist's take for the bags in the van (client/Police.take).
--
--   Heist.view()       -> the crew (server/Heists.view) or nil
--   Heist.send(op, x)  -> the remote ("plan", "join", "start", "leave", "hack", "cool")
--   Heist.onTable      <- set by the cards: the planning table's info arrived
--   Heist.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heists = require(Shared:WaitForChild("Heists")) :: any
local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any

local Heist = {}

local player = Players.LocalPlayer
local view: any = nil
local rawSeen: any = nil

Heist.onTable = nil :: ((info: any) -> ())?

function Heist.view(): any
	return view
end

local function remote(): RemoteEvent?
	local folder = ReplicatedStorage:FindFirstChild("Cartopia")
	return folder and folder:FindFirstChild("Heist") :: RemoteEvent?
end

function Heist.send(op: string, arg: any?)
	local r = remote()
	if r then
		r:FireServer(op, arg)
	end
end

function Heist.level(): number
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	return if ok and s then tonumber(s.level) or 1 else 1
end

local function read()
	local raw = player:GetAttribute("Heist")
	if raw == rawSeen then
		return
	end
	rawSeen = raw
	if type(raw) ~= "string" then
		view = nil
		return
	end
	local ok, v = pcall(HttpService.JSONDecode, HttpService, raw)
	view = if ok and type(v) == "table" then v else nil
end

-- The heist folders in the world (server/HeistProps: "Heist_<crew>").
local function folders(): { Instance }
	local out = {}
	for _, root in { workspace:FindFirstChild("World"), workspace } do
		if root then
			for _, c in root:GetChildren() do
				if c:IsA("Folder") and string.sub(c.Name, 1, 6) == "Heist_" then
					table.insert(out, c)
				end
			end
		end
	end
	return out
end

local VAULT_PARTS = { Vault = true, VaultHub = true, Spoke = true }

-- Every half second: the shop vaults to hide, the prompts to show.
local function tidy()
	local seeds: { [number]: boolean } = {}
	local mine = if view then `Heist_{view.id}` else nil
	for _, f in folders() do
		local seed = f:GetAttribute("BankSeed")
		if type(seed) == "number" then
			seeds[seed] = true
		end
		local own = f.Name == mine and view ~= nil and view.out == nil
		for _, d in f:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				local on = own
				if own then
					if d.Name == "Grab" then
						on = not view.carrying and view.vault == "open"
					elseif d.Name == "Load" then
						on = view.carrying == true
					elseif d.Name == "GetIn" then
						on = not view.carrying
					elseif d.Name == "Hack" then
						on = not view.hacked
					elseif d.Name == "Loop" then
						on = not view.alarm
					elseif d.Name == "Key" then
						on = view.hacked == true and view.vault ~= "open"
					end
				end
				-- (The server turns COOL / DRILL on and off; this only ever turns one off.)
				if d.Name == "Vault" then
					if not own then
						d.Enabled = false
					end
				elseif d.Enabled ~= on then
					d.Enabled = on
				end
			end
		end
	end
	-- The shop's own vault door under the heist's (client/Interiors names its parts).
	local insides = workspace:FindFirstChild("ShopInsides")
	if insides then
		for _, m in insides:GetChildren() do
			if m.Name == "bank" then
				local hide = seeds[m:GetAttribute("Seed") :: any] == true
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and VAULT_PARTS[p.Name] then
						p.LocalTransparencyModifier = if hide then 1 else 0
					end
				end
			end
		end
	end
end

local carryingNow = false
local function step()
	read()
	-- A bag on your back: slower.
	local carrying = player:GetAttribute("HeistBag") == true
	if carrying ~= carryingNow then
		carryingNow = carrying
		local GetIn = require(script.Parent.GetIn) :: any
		GetIn.speedScale = if carrying then Heists.SLOW else 1
		pcall(GetIn.applySpeed)
	end
	-- The WANTED bar's coins in a getaway: the take for the bags in the van.
	local Police = require(script.Parent.Police) :: any
	if view and view.wanted then
		local d = Heists.BY_ID[view.heist]
		Police.take = if d then Heists.pay(d, view.loaded or 0, Heist.level()).coins else 0
	else
		Police.take = nil
	end
end

function Heist.start()
	player:GetAttributeChangedSignal("Heist"):Connect(read)
	read()
	task.spawn(function()
		local r = ReplicatedStorage:WaitForChild("Cartopia"):WaitForChild("Heist", math.huge) :: RemoteEvent
		r.OnClientEvent:Connect(function(op: any, info: any)
			if op == "table" and type(info) == "table" then
				local f = Heist.onTable
				if f then
					f(info)
				end
			end
		end)
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn(`[Cartopia] heist: {err}`)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(tidy)
			if not ok then
				warn(`[Cartopia] heist props: {err}`)
			end
		end
	end)
end

-- (Previews.)
function Heist._setView(v: any)
	view = v
	rawSeen = "_preview"
end

return Heist
