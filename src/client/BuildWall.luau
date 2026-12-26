--!strict
-- The Build Wall's turntables at Sparkplug Customs turn their cars slowly (server/BuildVotes puts
-- each car under an anchor with the "Spin" attribute). Turned here on each screen, only while the
-- camera is near, about once a frame at a gentle pace. Seen from the side, the cards over the cars
-- line up behind one another: the nearest stays and the ones it would cover step aside.

local RunService = game:GetService("RunService")

local BuildWall = {}

local RATE = math.rad(14) -- degrees a second
local NEAR = 220 -- studs from the camera
local CARD_HALF = 6.5 -- half a card's width, in studs (server/BuildVotes)

-- Which cards to show, given each one's place: nearest first, leaving out any that would run into
-- one already shown. shown: what was on last time (a little slack, so a card doesn't flicker).
function BuildWall.clear(eye: Vector3, spots: { Vector3 }, shown: { boolean }): { boolean }
	local order = {}
	for i in spots do
		table.insert(order, i)
	end
	local function far(i: number): number
		return math.max((spots[i] - eye).Magnitude, 0.1)
	end
	table.sort(order, function(a, b)
		return far(a) < far(b)
	end)
	local out: { boolean } = {}
	local kept: { number } = {}
	for _, i in order do
		local ok = true
		for _, k in kept do
			local apart = (spots[i] - eye).Unit:Angle((spots[k] - eye).Unit)
			local need = math.atan(CARD_HALF / far(i)) + math.atan(CARD_HALF / far(k))
			if apart < need * (if shown[i] then 0.98 else 1.06) then
				ok = false
				break
			end
		end
		out[i] = ok
		if ok then
			table.insert(kept, i)
		end
	end
	return out
end

function BuildWall.start()
	local folder = workspace:WaitForChild("BuildShow", 120)
	if not folder then
		return
	end
	local turn = 0
	local shown: { [BasePart]: boolean } = {}
	RunService.Heartbeat:Connect(function(dt: number)
		turn = (turn + RATE * math.min(dt, 0.1)) % (2 * math.pi)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local anchors: { BasePart }, spots: { Vector3 }, was: { boolean } = {}, {}, {}
		for _, anchor in folder:GetChildren() do
			local card = anchor:FindFirstChild("BuildCard")
			if anchor:IsA("BasePart") and card and (anchor.Position - cam.CFrame.Position).Magnitude < NEAR then
				table.insert(anchors, anchor)
				table.insert(spots, anchor.Position + (card :: any).StudsOffsetWorldSpace)
				table.insert(was, shown[anchor] ~= false)
			end
		end
		if #anchors > 0 then
			for i, on in BuildWall.clear(cam.CFrame.Position, spots, was) do
				local anchor = anchors[i]
				if shown[anchor] ~= on then
					shown[anchor] = on
					;(anchor:FindFirstChild("BuildCard") :: any).Enabled = on
				end
			end
		end
		for _, anchor in folder:GetChildren() do
			if anchor:IsA("BasePart") and anchor:GetAttribute("Spin") == true then
				local car = anchor:FindFirstChildOfClass("Model")
				if car and (anchor.Position - cam.CFrame.Position).Magnitude < NEAR then
					car:PivotTo(anchor.CFrame * CFrame.Angles(0, turn, 0))
				end
			end
		end
	end)
end

return BuildWall
