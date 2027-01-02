--!strict
-- CREW SHOWDOWN on the Crew tab (server/Showdown): the other crews on this server, each with a button to
-- race them at the Raceway, and what the winners get.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Showdown")) :: any
local Icons = require(script.Parent.Parent.Icons) :: any
local Remote = require(script.Parent.Parent.Remote) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Ui = require(script.Parent.Parent.Ui) :: any

local Duel = {}

local ROW = 74

-- o: { look, crest, rivals, kit, next }
function Duel.card(list: Instance, o: any)
	local L = o.look
	local n = math.min(#o.rivals, 4)
	local c = L.card(list, o.next(), if n > 0 then 62 + n * ROW + 8 else 106, "Showdown", if n > 0 then L.RED else nil)
	L.words(c, "🏁 CREW SHOWDOWN", 26, { Position = UDim2.fromOffset(18, 14) })
	local amt = `{Ui.commas(Rules.PAY.won)} EACH TO WIN`
	local aw = math.ceil(Ui.textWidth(amt, 20)) + 4
	local pays = Ui.new("Frame", { Name = "Pays", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 14), Size = UDim2.fromOffset(aw + 32, 32), BackgroundTransparency = 1, Parent = c })
	local pic = Icons.picture("coin", pays, 26)
	pic.AnchorPoint, pic.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	L.words(pays, amt, 20, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(0, aw, 1, 0) })
	if n == 0 then
		L.words(c, "No other crew is on this server. Race the next one that joins!", 20, { Name = "None", Position = UDim2.fromOffset(18, 58), Size = UDim2.new(1, -36, 0, 32) })
		return
	end
	local busy = false
	for i = 1, n do
		local r = o.rivals[i]
		local y = 60 + (i - 1) * ROW
		o.crest(c, r, 54, UDim2.fromOffset(18, y + 6))
		L.words(c, r.name, 22, { Name = "Rival", Position = UDim2.fromOffset(84, y), Size = UDim2.new(1, -84 - 390, 0, 66) }):SetAttribute("NoI18n", true)
		L.chip(c, "👥", `{r.n} HERE`, 16, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -226, 0, y + 33) })
		L.button(c, `Race{i}`, "RACE THEM", "red", UDim2.fromOffset(190, 54), UDim2.new(1, -18, 0, y + 35), Vector2.new(1, 0.5), function()
			Sfx.click()
			if busy then
				return
			end
			busy = true
			task.spawn(function()
				local ok = Remote.social("showdownAsk", r.id)
				busy = false
				if ok then
					o.kit.ctx.close()
				end
			end)
		end, 22)
	end
end

return Duel
