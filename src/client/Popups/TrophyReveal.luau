--!strict
-- Shows each event trophy just won (Panels/TrophyReveal), one after another, once the player's
-- town is up and nothing else is open. Then tells the server they've been seen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Remote = require(Client.Remote)
local Placement = require(Client.Placement)
local Picking = require(Client.Picking)
local Events = require(Client.Panels.Events) :: any
local store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("store")) :: any

local TrophyReveal = {}

local me = Players.LocalPlayer

local function busy(ctx: any): boolean
	if Picking.active() or Placement.active() then
		return true
	end
	if ctx.gui:FindFirstChild("Panel") then
		return true
	end
	local race = me:FindFirstChild("PlayerGui") and (me :: any).PlayerGui:FindFirstChild("Race")
	return race ~= nil and race:FindFirstChild("RaceScreen") ~= nil
end

function TrophyReveal.start(ctx: any)
	task.spawn(function()
		if not Remote.last then
			Remote.changed:Wait()
		end
		-- The server pays last week's places a little after joining (server/Events.claimPlaces).
		task.wait(8)
		for _ = 1, 60 do
			local s = store.useGame.getState()
			if (s.tutorial or 99) >= 99 and not busy(ctx) then
				break
			end
			task.wait(5)
		end
		local ok, data = Remote.social("events", nil, true)
		if not ok or type(data) ~= "table" then
			return
		end
		Events.data = data
		local list = data.reveal or {}
		if #list == 0 then
			return
		end
		for _, index in list do
			while busy(ctx) do
				task.wait(2)
			end
			ctx.open("trophyReveal", { data = data, index = index })
			task.wait(1)
			while ctx.gui:FindFirstChild("Panel") do
				task.wait(0.5)
			end
		end
		Remote.social("eventSeen", nil, true)
		data.reveal = {}
	end)
end

return TrophyReveal
