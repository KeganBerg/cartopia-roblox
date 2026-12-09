-- One-off: watches a real server sharpen the far land (Builder.sharpenHorizon).
local RS = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local out = {}
local function say(s) table.insert(out, s) end
local t0 = os.clock()
local Scenery = require(RS:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Scenery"))
local keys = {}
for _, p in Scenery.MODELS["horizon:land"] do
	if p[1] == "m" then keys[p[13]] = true end
end
local n = 0 for _ in keys do n += 1 end
say(`horizon mesh keys {n}`)
local lib = RS:WaitForChild("MeshLibrary", 120)
say(`library {lib ~= nil} at {math.floor(os.clock()-t0)}s`)
local function count()
	local have, precise, other = 0, 0, {}
	for k in keys do
		local d = lib and lib:FindFirstChild(k)
		if d then
			have += 1
			local ok, f = pcall(function() return d.RenderFidelity end)
			if ok and f == Enum.RenderFidelity.Precise then precise += 1 else other[tostring(f)] = (other[tostring(f)] or 0) + 1 end
		end
	end
	local o = {} for k, v in other do table.insert(o, `{k}={v}`) end
	return `have {have} precise {precise} other {table.concat(o, ",")} sharp={lib and lib:GetAttribute("HorizonSharp")}`
end
while os.clock() - t0 < 240 do
	say(`{math.floor(os.clock()-t0)}s {count()}`)
	if lib and lib:GetAttribute("HorizonSharp") then break end
	task.wait(20)
end
-- Try a few swaps ourselves to see any error.
local errs = {}
local tried = 0
for k in keys do
	local d = lib and lib:FindFirstChild(k)
	if d and tried < 8 then
		tried += 1
		local ok, e = pcall(function()
			return AssetService:CreateMeshPartAsync(d.MeshId, { RenderFidelity = Enum.RenderFidelity.Precise })
		end)
		table.insert(errs, ok and "ok" or tostring(e):sub(1, 120))
	end
end
say("own tries: " .. table.concat(errs, " | "))
return table.concat(out, "\n")
